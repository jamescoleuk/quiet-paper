;;; inspect.el --- Measure an Emacs frame against the emacs-aesthetic rules  -*- lexical-binding: t; no-byte-compile: t; -*-

;; Loaded into the GUI Emacs by scripts/inspect.sh over emacsclient.  Entry points:
;;
;;   (emacs-aesthetic-stage SURFACE &optional ARG)  open a surface on the GUI frame
;;   (emacs-aesthetic-unstage)                      close what `stage' opened
;;   (emacs-aesthetic-report FILE)                  measure the frame, write FILE, return FILE
;;   (emacs-aesthetic-frame-rect)                   "x,y,w,h" of the frame for `screencapture -R'
;;
;; What is measured, per visible window and for the minibuffer and the mode line: every run of
;; visible text (buffer text, overlay strings, the formatted mode line) with its merged foreground,
;; background, font family, pixel size and weight; from those, the families and sizes on the frame,
;; the hue buckets per window, the contrast of each run on its real ground, and the share of bold.
;; Then the chrome: fringes, dividers, borders, the mode line's box and bar, the selection fills and
;; the accent faces.  Findings are FAIL (fix) or WARN (defend in one sentence).  The thresholds are
;; the house rules in SKILL.md.

(require 'cl-lib)
(require 'color)
(require 'subr-x)

(defvar org-agenda-window-setup)        ; bound dynamically by the agenda stage

(defvar emacs-aesthetic-agenda-width nil
  "Columns to give the frame for the agenda stage, or nil to leave its width.
Set it to the width the agenda is read at, so tags and wraps land where
they really do.")

;;;; Thresholds

(defvar emacs-aesthetic-max-families 2 "Typefaces allowed on a frame; icon fonts do not count.")
(defvar emacs-aesthetic-max-sizes 5 "Distinct pixel sizes allowed on a frame.")
(defvar emacs-aesthetic-max-hues 4 "Hue buckets allowed in one window that is not a code buffer.")
(defvar emacs-aesthetic-contrast-floor 4.5 "Minimum contrast for a run of text on its ground.")
(defvar emacs-aesthetic-chrome-step 1.3 "Contrast above which a divider or border reads as a line.")
(defvar emacs-aesthetic-chroma-floor 0.12 "HSL chroma above which a colour counts as a hue.")
(defvar emacs-aesthetic-icon-font-regexp
  "Icons\\|Nerd\\|Symbols\\|Emoji\\|Material\\|Awesome\\|Weather\\|Devicon\\|Octicons\\|Powerline\\|Apple Color"
  "Families that are glyph sets rather than typefaces.")

(defconst emacs-aesthetic--dir (file-name-directory (or load-file-name buffer-file-name default-directory))
  "The directory this file was loaded from; the fixtures live beside it.
A constant, so loading the file from another folder updates it.")

;;;; Findings

(defvar emacs-aesthetic-hidden-faces '(org-hide org-indent)
  "Faces that hide text on purpose (foreground equal to the ground); not a contrast finding.")

(defvar emacs-aesthetic--findings nil)

(defun emacs-aesthetic--find (level id message fix)
  (push (list level id message fix) emacs-aesthetic--findings))

;;;; Frame

(defvar emacs-aesthetic--made-frame nil "A frame this file created, to delete on unstage.")

(defun emacs-aesthetic--frame ()
  "The GUI frame to measure: the selected one if graphical, else the first graphical one, else a new one."
  (cond
   ((frame-parameter (selected-frame) 'window-system) (selected-frame))
   ((cl-find-if (lambda (f) (and (frame-live-p f) (frame-parameter f 'window-system) (frame-visible-p f)))
                (frame-list)))
   (t (setq emacs-aesthetic--made-frame
            (make-frame '((window-system . ns) (name . "emacs-aesthetic") (width . 160) (height . 48)))))))

;;;; Colour

(defun emacs-aesthetic--rgb (color frame)
  (and (stringp color)
       (not (member color '("unspecified-fg" "unspecified-bg" "unspecified")))
       (color-name-to-rgb color frame)))

(defun emacs-aesthetic--hex (rgb)
  (if rgb (apply #'color-rgb-to-hex (append rgb '(2))) "none"))

(defun emacs-aesthetic--luminance (rgb)
  (cl-destructuring-bind (r g b) rgb
    (cl-flet ((lin (c) (if (<= c 0.03928) (/ c 12.92) (expt (/ (+ c 0.055) 1.055) 2.4))))
      (+ (* 0.2126 (lin r)) (* 0.7152 (lin g)) (* 0.0722 (lin b))))))

(defun emacs-aesthetic--contrast (a b)
  "WCAG contrast between two RGB lists; 1.0 when either is missing."
  (if (and a b)
      (let ((la (emacs-aesthetic--luminance a)) (lb (emacs-aesthetic--luminance b)))
        (/ (+ (max la lb) 0.05) (+ (min la lb) 0.05)))
    1.0))

(defun emacs-aesthetic--chroma (rgb)
  "HSL chroma: saturation scaled by how far lightness is from black and white."
  (cl-destructuring-bind (_h s l) (apply #'color-rgb-to-hsl rgb)
    (* s (- 1 (abs (- (* 2 l) 1))))))

(defun emacs-aesthetic--hue-bucket (rgb)
  "One of twelve 30-degree hue buckets, or nil for a neutral."
  (when (and rgb (> (emacs-aesthetic--chroma rgb) emacs-aesthetic-chroma-floor))
    (mod (round (* 12 (car (apply #'color-rgb-to-hsl rgb)))) 12)))

(defconst emacs-aesthetic--hue-names
  ["red" "orange" "yellow" "lime" "green" "teal" "cyan" "azure" "blue" "violet" "magenta" "pink"])

(defun emacs-aesthetic--hue-name (rgb)
  (let ((b (emacs-aesthetic--hue-bucket rgb)))
    (if b (aref emacs-aesthetic--hue-names b) "neutral")))

;;;; Faces

(defun emacs-aesthetic--normalise (spec)
  "Flatten face SPEC into face symbols and property lists, highest priority first."
  (cond ((null spec) nil)
        ((symbolp spec) (list spec))
        ((and (consp spec) (keywordp (car spec)))
         ;; An anonymous face: itself, then whatever it inherits from.
         (cons spec (emacs-aesthetic--normalise (plist-get spec :inherit))))
        ((and (consp spec) (memq (car spec) '(foreground-color background-color))) (list spec))
        ((consp spec) (apply #'append (mapcar #'emacs-aesthetic--normalise spec)))
        (t nil)))

(defun emacs-aesthetic--remap (faces)
  "Apply the current buffer's `face-remapping-alist' to FACES."
  (apply #'append
         (mapcar (lambda (f)
                   (let ((r (and (symbolp f) (boundp 'face-remapping-alist) (assq f face-remapping-alist))))
                     (if r (emacs-aesthetic--normalise (cdr r)) (list f))))
                 faces)))

(defun emacs-aesthetic--attr (face attr frame)
  "ATTR of one FACE element, resolved through inheritance; nil when unspecified."
  (cond ((and (symbolp face) (facep face))
         (let ((v (face-attribute face attr frame t)))
           (unless (eq v 'unspecified) v)))
        ((and (consp face) (keywordp (car face))) (plist-get face attr))
        ((and (consp face) (eq (car face) 'foreground-color) (eq attr :foreground)) (cdr face))
        ((and (consp face) (eq (car face) 'background-color) (eq attr :background)) (cdr face))))

(defun emacs-aesthetic--merged (faces attr frame default)
  (or (cl-some (lambda (f) (emacs-aesthetic--attr f attr frame)) faces) default))

(defun emacs-aesthetic--font-metrics (font frame)
  "(FAMILY . PIXEL-SIZE) for FONT, a font name string."
  (condition-case nil
      (let* ((info (font-info font frame))
             (attrs (font-face-attributes font frame))
             (family (plist-get attrs :family)))
        (cons (if (stringp family) family (format "%s" family))
              (aref info 2)))
    (error (cons "unknown" 0))))

(defun emacs-aesthetic--metrics-of (faces frame)
  "(FAMILY . PIXEL-SIZE) the first sizing face in FACES renders in, else the default face's.
A face symbol is measured from its font; an anonymous face (a buffer remap such as
mixed-pitch's) from its :family and :height, an integer height being tenths of a point
and a float a factor of the default."
  (let* ((default (emacs-aesthetic--font-metrics (face-font 'default frame) frame))
         (f (cl-find-if (lambda (f)
                          (or (and (symbolp f) (facep f)
                                   (or (emacs-aesthetic--attr f :height frame)
                                       (emacs-aesthetic--attr f :family frame)))
                              (and (consp f) (keywordp (car f))
                                   (or (plist-get f :height) (plist-get f :family)))))
                        faces)))
    (cond ((null f) default)
          ((symbolp f) (emacs-aesthetic--font-metrics (face-font f frame) frame))
          (t (let ((family (plist-get f :family)) (height (plist-get f :height)))
               (cons (if (stringp family) family (car default))
                     (cond ((integerp height) (round (/ height 10.0)))
                           ((floatp height) (round (* height (cdr default))))
                           (t (cdr default)))))))))

(defun emacs-aesthetic--bold-p (faces frame)
  (memq (emacs-aesthetic--merged faces :weight frame 'normal)
        '(semi-bold semibold demibold bold extra-bold extrabold ultra-bold ultrabold heavy black)))

(defun emacs-aesthetic--face-names (faces)
  (mapconcat (lambda (f) (if (symbolp f) (symbol-name f) "anon")) (seq-take faces 3) "+"))

;;;; Runs

;; A run is one stretch of visible text with one rendering.  Runs are keyed by their rendering and
;; summed, so a window's report is a short list of what the eye sees, weighted by characters.

(defun emacs-aesthetic--count-ink (text)
  (let ((n 0))
    (dotimes (i (length text)) (unless (memq (aref text i) '(?\s ?\t ?\n ?\r)) (cl-incf n)))
    n))

(defun emacs-aesthetic--record (runs faces n frame fg-default bg-default)
  "Add N characters rendered with FACES to RUNS (a hash table keyed by rendering)."
  (let* ((fg (emacs-aesthetic--rgb (emacs-aesthetic--merged faces :foreground frame fg-default) frame))
         (bg (emacs-aesthetic--rgb (emacs-aesthetic--merged faces :background frame bg-default) frame))
         (metrics (emacs-aesthetic--metrics-of faces frame))
         (bold (and (emacs-aesthetic--bold-p faces frame) t))
         (key (list (emacs-aesthetic--hex fg) (emacs-aesthetic--hex bg) (car metrics) (cdr metrics) bold))
         (cell (gethash key runs)))
    (if cell
        (setf (nth 0 cell) (+ (nth 0 cell) n))
      (puthash key (list n (emacs-aesthetic--face-names faces) fg bg) runs))))

(defun emacs-aesthetic--scan-string (str frame fg-default bg-default runs)
  (let ((pos 0) (len (length str)))
    (while (< pos len)
      (let* ((next (or (next-single-property-change pos 'face str) len))
             (faces (emacs-aesthetic--normalise (get-text-property pos 'face str)))
             (n (emacs-aesthetic--count-ink (substring-no-properties str pos next))))
        (when (> n 0) (emacs-aesthetic--record runs faces n frame fg-default bg-default))
        (setq pos next)))))

(defun emacs-aesthetic--faces-at (pos)
  "Faces at POS from overlays (highest priority first) then text, remapped."
  (let ((ov (sort (cl-remove-if-not (lambda (o) (overlay-get o 'face)) (overlays-at pos t))
                  (lambda (a b) (> (or (overlay-get a 'priority) 0) (or (overlay-get b 'priority) 0))))))
    (emacs-aesthetic--remap
     (append (apply #'append (mapcar (lambda (o) (emacs-aesthetic--normalise (overlay-get o 'face))) ov))
             (emacs-aesthetic--normalise (get-text-property pos 'face))))))

(defun emacs-aesthetic--scan-window (win frame)
  "Measure the visible text of WIN.  Returns a hash of runs."
  (let* ((runs (make-hash-table :test 'equal))
         (fg-default (face-attribute 'default :foreground frame))
         (bg-default (face-attribute 'default :background frame))
         (start (window-start win))
         (end (window-end win t)))
    (with-current-buffer (window-buffer win)
      (save-excursion
        (let ((pos start))
          (while (< pos end)
            (let ((next (min end (next-single-char-property-change pos 'face nil end))))
              (when (= next pos) (setq next (1+ pos)))
              (unless (invisible-p pos)
                (let ((n (emacs-aesthetic--count-ink (buffer-substring-no-properties pos next))))
                  (when (> n 0)
                    (emacs-aesthetic--record runs (emacs-aesthetic--faces-at pos) n frame fg-default bg-default))))
              (setq pos next))))
        ;; Overlay strings: Vertico's candidates, Corfu's annotations, org-modern's marks.
        (dolist (o (overlays-in start (max end (point-max))))
          (dolist (prop '(after-string before-string))
            (let ((s (overlay-get o prop)))
              (when (stringp s)
                (emacs-aesthetic--scan-string s frame fg-default bg-default runs)))))))
    runs))

(defun emacs-aesthetic--scan-line (win frame format face)
  "Measure the string that FORMAT (a mode or header line format) renders to in WIN."
  (let* ((fg (face-attribute face :foreground frame 'default))
         (bg (face-attribute face :background frame 'default))
         (runs (make-hash-table :test 'equal))
         (active (eq win (frame-selected-window frame)))
         (str (with-selected-window win
                ;; Rendered from the server, the window is never the "old selected window", so
                ;; every segment that asks would draw its inactive variant.  Tell them the truth.
                (when (fboundp 'doom-modeline-set-selected-window) (doom-modeline-set-selected-window))
                ;; No FACE argument: it would replace the faces of nested strings (persp, vc).
                (cl-letf (((symbol-function 'mode-line-window-selected-p) (lambda () active)))
                  (format-mode-line format nil win)))))
    (emacs-aesthetic--scan-string str frame fg bg runs)
    runs))

(defun emacs-aesthetic--line-face (win frame kind)
  (let ((active (eq win (frame-selected-window frame))))
    (if (eq kind 'header) 'header-line
      (if (and active (facep 'mode-line-active)) 'mode-line-active
        (if active 'mode-line 'mode-line-inactive)))))

;;;; Summaries

(defun emacs-aesthetic--runs-list (runs)
  "RUNS as a list of (chars names fg bg family px bold), most characters first."
  (let (out)
    (maphash (lambda (k v) (push (list (nth 0 v) (nth 1 v) (nth 2 v) (nth 3 v) (nth 2 k) (nth 3 k) (nth 4 k)) out)) runs)
    (sort out (lambda (a b) (> (car a) (car b))))))

(defun emacs-aesthetic--icon-font-p (family)
  (string-match-p emacs-aesthetic-icon-font-regexp family))

(defun emacs-aesthetic--families (runs-list)
  (cl-remove-duplicates (cl-remove-if #'emacs-aesthetic--icon-font-p (mapcar (lambda (r) (nth 4 r)) runs-list)) :test #'equal))

(defun emacs-aesthetic--sizes (runs-list)
  (sort (cl-remove-duplicates
         (mapcar (lambda (r) (nth 5 r)) (cl-remove-if (lambda (r) (emacs-aesthetic--icon-font-p (nth 4 r))) runs-list)))
        #'<))

(defun emacs-aesthetic--hues (runs-list)
  "Alist (bucket-name . chars) of hues in RUNS-LIST, foreground and background."
  (let (acc)
    (dolist (r runs-list)
      (dolist (rgb (list (nth 2 r) (nth 3 r)))
        (let ((b (emacs-aesthetic--hue-bucket rgb)))
          (when b
            (let* ((name (aref emacs-aesthetic--hue-names b)) (cell (assoc name acc)))
              (if cell (setcdr cell (+ (cdr cell) (car r))) (push (cons name (car r)) acc)))))))
    (sort acc (lambda (a b) (> (cdr a) (cdr b))))))

(defun emacs-aesthetic--bold-share (runs-list)
  (let ((all (apply #'+ 0 (mapcar #'car runs-list)))
        (bold (apply #'+ 0 (mapcar #'car (cl-remove-if-not (lambda (r) (nth 6 r)) runs-list)))))
    (if (> all 0) (/ (float bold) all) 0.0)))

(defun emacs-aesthetic--low-contrast (runs-list)
  (cl-remove-if-not
   (lambda (r)
     (let ((c (emacs-aesthetic--contrast (nth 2 r) (nth 3 r))))
       (and (not (cl-some (lambda (h) (string-match-p (concat "\\`" (symbol-name h) "\\'") (nth 1 r)))
                          emacs-aesthetic-hidden-faces))
            (or (and (< c emacs-aesthetic-contrast-floor) (>= (car r) 8))
                (and (< c 3.0) (>= (car r) 3))))))
   runs-list))

(defun emacs-aesthetic--describe-run (r)
  (format "%5d  %-38s %s on %s  %4.1f:1  %s %dpx%s"
          (nth 0 r) (truncate-string-to-width (nth 1 r) 38 nil nil "…")
          (emacs-aesthetic--hex (nth 2 r)) (emacs-aesthetic--hex (nth 3 r))
          (emacs-aesthetic--contrast (nth 2 r) (nth 3 r))
          (nth 4 r) (nth 5 r) (if (nth 6 r) " bold" "")))

;;;; Chrome

(defun emacs-aesthetic--face-rgb (face attr frame)
  (let ((v (and (facep face) (face-attribute face attr frame t))))
    (and v (not (eq v 'unspecified)) (emacs-aesthetic--rgb v frame))))

(defun emacs-aesthetic--check-chrome (frame bg lines)
  "Push chrome findings and append description LINES; return the lines."
  (cl-flet ((line (s) (push s lines))
            (hex (rgb) (emacs-aesthetic--hex rgb)))
    (let* ((fringe (emacs-aesthetic--face-rgb 'fringe :background frame))
           (border (emacs-aesthetic--face-rgb 'internal-border :background frame))
           (vborder (emacs-aesthetic--face-rgb 'vertical-border :foreground frame))
           (divider (emacs-aesthetic--face-rgb 'window-divider :foreground frame))
           (divider-first (emacs-aesthetic--face-rgb 'window-divider-first-pixel :foreground frame))
           (divider-last (emacs-aesthetic--face-rgb 'window-divider-last-pixel :foreground frame))
           (ml-face (if (facep 'mode-line-active) 'mode-line-active 'mode-line))
           (ml-bg (emacs-aesthetic--face-rgb ml-face :background frame))
           (ml-fg (emacs-aesthetic--face-rgb ml-face :foreground frame))
           (mli-bg (emacs-aesthetic--face-rgb 'mode-line-inactive :background frame))
           (mli-fg (emacs-aesthetic--face-rgb 'mode-line-inactive :foreground frame))
           (ml-box (face-attribute ml-face :box frame t))
           (hl (emacs-aesthetic--face-rgb 'hl-line :background frame))
           (region (emacs-aesthetic--face-rgb 'region :background frame))
           (cursor (emacs-aesthetic--rgb (frame-parameter frame 'cursor-color) frame))
           (isearch (emacs-aesthetic--face-rgb 'isearch :background frame))
           (lazy (emacs-aesthetic--face-rgb 'lazy-highlight :background frame))
           (link (emacs-aesthetic--face-rgb 'link :foreground frame))
           (vc (and (facep 'vertico-current) (emacs-aesthetic--face-rgb 'vertico-current :background frame)))
           (cc (and (facep 'corfu-current) (emacs-aesthetic--face-rgb 'corfu-current :background frame)))
           (bar (and (facep 'doom-modeline-bar) (emacs-aesthetic--face-rgb 'doom-modeline-bar :background frame)))
           (matches (cl-loop for i from 0 to 3
                             for f = (intern (format "orderless-match-face-%d" i))
                             when (facep f) collect (emacs-aesthetic--face-rgb f :foreground frame)))
           (divider-width (or (frame-parameter frame 'right-divider-width) 0)))
      (line (format "frame            %dx%d px, %s, scroll bars %s, tool bar %s, divider width %s, internal border %s"
                    (frame-pixel-width frame) (frame-pixel-height frame)
                    (or (frame-parameter frame 'window-system) "tty")
                    (or (frame-parameter frame 'vertical-scroll-bars) "off")
                    (if tool-bar-mode "on" "off") divider-width
                    (or (frame-parameter frame 'internal-border-width) 0)))
      (line (format "ground           %s" (hex bg)))
      (line (format "fringe           %s (%.2f:1 on ground)" (hex fringe) (emacs-aesthetic--contrast fringe bg)))
      (when (> (emacs-aesthetic--contrast fringe bg) 1.15)
        (emacs-aesthetic--find 'WARN "fringe-tint" (format "The fringe is %s on a %s ground." (hex fringe) (hex bg))
                               "The chrome is the ground: set the fringe face's background to the default background (Modus: fringe → bg-main in the palette overrides)."))
      (line (format "internal border  %s (%.2f:1)" (hex border) (emacs-aesthetic--contrast border bg)))
      (when (and border (> (emacs-aesthetic--contrast border bg) 1.15))
        (emacs-aesthetic--find 'WARN "border-tint" (format "The internal border is %s on a %s ground." (hex border) (hex bg))
                               "Set the internal-border face to the ground."))
      (line (format "window divider   %s / %s / %s (%.2f:1), vertical-border %s (%.2f:1)"
                    (hex divider) (hex divider-first) (hex divider-last) (emacs-aesthetic--contrast divider bg)
                    (hex vborder) (emacs-aesthetic--contrast vborder bg)))
      (when (and (> divider-width 0)
                 (cl-some (lambda (c) (and c (> (emacs-aesthetic--contrast c bg) emacs-aesthetic-chrome-step)))
                          (list divider divider-first divider-last)))
        (emacs-aesthetic--find 'FAIL "divider-line" "A window divider is drawn as a line darker than one tone step from the ground."
                               "A divider is a gap, not a line: set window-divider, window-divider-first-pixel and window-divider-last-pixel to the ground (spacious-padding does this when its faces are not overridden)."))
      (when (and (= divider-width 0) vborder (> (emacs-aesthetic--contrast vborder bg) emacs-aesthetic-chrome-step))
        (emacs-aesthetic--find 'WARN "vertical-border-line" "Side-by-side windows are split by a drawn vertical-border."
                               "Turn on a right-divider-width (spacious-padding) and keep the divider faces on the ground."))
      (line (format "mode line        active %s on %s (%.2f:1 vs ground), inactive %s on %s (%.2f:1 vs ground), box %s, bar %s"
                    (hex ml-fg) (hex ml-bg) (emacs-aesthetic--contrast ml-bg bg)
                    (hex mli-fg) (hex mli-bg) (emacs-aesthetic--contrast mli-bg bg)
                    (if (or (null ml-box) (eq ml-box 'unspecified)) "none" (format "%S" ml-box))
                    (if bar (format "%s (%s)" (hex bar) (emacs-aesthetic--hue-name bar)) "none")))
      (when (and ml-box (not (eq ml-box 'unspecified)))
        (let* ((col (cond ((and (listp ml-box) (plist-get ml-box :color)) (emacs-aesthetic--rgb (plist-get ml-box :color) frame))
                          (t ml-fg))))
          (when (and col ml-bg (> (emacs-aesthetic--contrast col ml-bg) emacs-aesthetic-chrome-step))
            (emacs-aesthetic--find 'WARN "mode-line-box" "The mode line has a box drawn around it in a colour that reads as a line."
                                   "A flat mode line: set border-mode-line-active and border-mode-line-inactive to the mode line's own background (Modus overrides), or :box to nil on the face."))))
      (when (> (emacs-aesthetic--contrast ml-bg bg) 1.8)
        (emacs-aesthetic--find 'WARN "loud-mode-line" (format "The active mode line (%s) sits %.1f:1 from the ground." (hex ml-bg) (emacs-aesthetic--contrast ml-bg bg))
                               "One tone step: the active mode line one step up from the ground with ink text, the inactive one on the ground with muted text."))
      (when (and bar (emacs-aesthetic--hue-bucket bar))
        (emacs-aesthetic--find 'WARN "mode-line-bar" (format "doom-modeline draws a %s bar on the mode line." (emacs-aesthetic--hue-name bar))
                               "A coloured left bar appears once in the study's 23 screens: set doom-modeline-bar-width to 1 and its face to the mode line's background, or to the raised neutral as the active mark."))
      (line (format "cursor           %s (%s)" (hex cursor) (emacs-aesthetic--hue-name cursor)))
      (line (format "region           %s (%s)" (hex region) (emacs-aesthetic--hue-name region)))
      (line (format "hl-line          %s (%s, %.2f:1 vs ground)" (hex hl) (emacs-aesthetic--hue-name hl) (emacs-aesthetic--contrast hl bg)))
      (when (and hl (emacs-aesthetic--hue-bucket hl))
        (emacs-aesthetic--find 'WARN "hl-line-tinted" (format "hl-line is a %s tint." (emacs-aesthetic--hue-name hl))
                               "The selected thing is a neutral fill: set bg-hl-line to a raised neutral (Modus: bg-dim or bg-alt)."))
      (when vc
        (line (format "vertico-current  %s (%s)" (hex vc) (emacs-aesthetic--hue-name vc)))
        (when (emacs-aesthetic--hue-bucket vc)
          (emacs-aesthetic--find 'WARN "selected-row-tinted" (format "vertico-current is a %s tint." (emacs-aesthetic--hue-name vc))
                                 "The current candidate is the raised neutral fill across the row; the accent marks the match, not the position.")))
      (when cc
        (line (format "corfu-current    %s (%s)" (hex cc) (emacs-aesthetic--hue-name cc)))
        (when (emacs-aesthetic--hue-bucket cc)
          (emacs-aesthetic--find 'WARN "selected-row-tinted" (format "corfu-current is a %s tint." (emacs-aesthetic--hue-name cc))
                                 "The current completion is the raised neutral fill.")))
      (line (format "isearch          %s (%s), lazy-highlight %s (%s)" (hex isearch) (emacs-aesthetic--hue-name isearch) (hex lazy) (emacs-aesthetic--hue-name lazy)))
      (line (format "link             %s (%s)" (hex link) (emacs-aesthetic--hue-name link)))
      (when matches
        (line (format "orderless match  %s" (mapconcat (lambda (c) (format "%s (%s)" (hex c) (emacs-aesthetic--hue-name c))) matches ", ")))
        (let ((buckets (cl-remove-duplicates (cl-remove nil (mapcar #'emacs-aesthetic--hue-bucket matches)))))
          (when (> (length buckets) 1)
            (emacs-aesthetic--find 'WARN "rainbow-matches" (format "orderless-match-face-0..3 use %d hues." (length buckets))
                                   "Matches are one hue: set fg-completion-match-1..3 to the colour of match-0 (Modus overrides), bold at most."))))
      (let ((accents (cl-remove-duplicates
                      (cl-remove nil (mapcar #'emacs-aesthetic--hue-bucket (list cursor region isearch link (car matches)))))))
        (line (format "accent hues      %s" (if accents (mapconcat (lambda (b) (aref emacs-aesthetic--hue-names b)) accents ", ") "none")))
        (when (> (length accents) 2)
          (emacs-aesthetic--find 'WARN "many-accents" (format "Cursor, region, isearch, link and matches use %d different hues." (length accents))
                                 "One accent for focus and selection: cursor and the current match in the hue, region and lazy-highlight as its pale tint, links in the same hue or in the ink.")))
      (line (format "line-spacing     default %s" (or (default-value 'line-spacing) "nil")))
      (nreverse lines))))

;;;; The report

(defun emacs-aesthetic--window-block (win frame)
  "Measure WIN; return (LINES . RUNS-LIST) and push findings."
  (let* ((buf (window-buffer win))
         (mode (buffer-local-value 'major-mode buf))
         (code (provided-mode-derived-p mode 'prog-mode))
         (runs (emacs-aesthetic--runs-list (emacs-aesthetic--scan-window win frame)))
         (mini (minibufferp buf))
         (label (if mini "minibuffer" (buffer-name buf)))
         (code-runs (cl-remove-if-not (lambda (r) (string-match-p "\\`\\(anon\\+\\)*font-lock-" (nth 1 r))) runs))
         ;; In a code buffer every hue is reported and none is capped; elsewhere the code
         ;; blocks' hues are listed apart and only the rest is capped.
         (hues (emacs-aesthetic--hues (if code runs (cl-set-difference runs code-runs))))
         (code-hues (and (not code) code-runs (emacs-aesthetic--hues code-runs)))
         (bold (emacs-aesthetic--bold-share runs))
         (low (emacs-aesthetic--low-contrast runs))
         lines)
    (push (format "--- %s (%s%s, %dx%d px, line-spacing %s)" label mode (if code ", code: hues not capped" "")
                  (window-pixel-width win) (window-pixel-height win)
                  (or (buffer-local-value 'line-spacing buf) "nil"))
          lines)
    (push (format "families %s · sizes %s px · hues %s%s · bold %d%%"
                  (string-join (emacs-aesthetic--families runs) ", ")
                  (mapconcat #'number-to-string (emacs-aesthetic--sizes runs) " ")
                  (if hues (mapconcat (lambda (h) (format "%s %d" (car h) (cdr h))) hues ", ") "none")
                  (if code-hues (format " (code blocks, not capped: %s)" (mapconcat #'car code-hues ", ")) "")
                  (round (* 100 bold)))
          lines)
    (dolist (r (seq-take runs 14)) (push (emacs-aesthetic--describe-run r) lines))
    (when low
      (emacs-aesthetic--find 'FAIL "contrast"
                             (format "%s: %d run(s) under %.1f:1: %s" label (length low) emacs-aesthetic-contrast-floor
                                     (mapconcat (lambda (r) (format "%s %s on %s %.1f:1 (%d chars)" (nth 1 r) (emacs-aesthetic--hex (nth 2 r)) (emacs-aesthetic--hex (nth 3 r)) (emacs-aesthetic--contrast (nth 2 r) (nth 3 r)) (car r)))
                                                (seq-take low 5) "; "))
                             "Everything that carries words reaches 4.5:1 on its ground, comments and annotations included. Darken the grey (Modus fg-dim/fg-alt) or take the tint off the ground."))
    (when (and (not code) (> (length hues) emacs-aesthetic-max-hues))
      (emacs-aesthetic--find (if (> (length hues) 6) 'FAIL 'WARN) "many-hues"
                             (format "%s: %d hues (%s)." label (length hues) (mapconcat #'car hues ", "))
                             "Four hues at most in a window that is not code: one accent for focus and selection, status colours for status, the rest in ink and two greys."))
    (when (and mini (> (length hues) 1))
      (emacs-aesthetic--find 'WARN "minibuffer-hues" (format "The minibuffer shows %d hues (%s)." (length hues) (mapconcat #'car hues ", "))
                             "In the minibuffer the accent marks the match and nothing else is coloured: prompt muted, candidates ink, annotations muted, the current row a neutral fill."))
    (when (> bold 0.3)
      (emacs-aesthetic--find 'WARN "everything-bold" (format "%s: %d%% of the visible text is bold." label (round (* 100 bold)))
                             "Bold has one job per surface. Emphasis by ink against muted, and by size, not weight."))
    (cons (nreverse lines) runs)))

(defun emacs-aesthetic--line-block (win frame kind)
  "Measure WIN's mode line (KIND `mode') or header line (KIND `header')."
  (let* ((face (emacs-aesthetic--line-face win frame kind))
         (format (buffer-local-value (if (eq kind 'header) 'header-line-format 'mode-line-format) (window-buffer win)))
         (runs (emacs-aesthetic--runs-list (emacs-aesthetic--scan-line win frame format face)))
         (ml-bg (emacs-aesthetic--face-rgb face :background frame))
         (hues (cl-remove-if (lambda (h) (equal (car h) (emacs-aesthetic--hue-name ml-bg))) (emacs-aesthetic--hues runs)))
         lines)
    (push (format "--- %s line of %s" kind (buffer-name (window-buffer win))) lines)
    (push (format "families %s · sizes %s px · hues %s"
                  (string-join (emacs-aesthetic--families runs) ", ")
                  (mapconcat #'number-to-string (emacs-aesthetic--sizes runs) " ")
                  (if hues (mapconcat (lambda (h) (format "%s %d" (car h) (cdr h))) hues ", ") "none"))
          lines)
    (dolist (r (seq-take runs 8)) (push (emacs-aesthetic--describe-run r) lines))
    (let ((low (emacs-aesthetic--low-contrast runs)))
      (when low
        (emacs-aesthetic--find 'FAIL "contrast"
                               (format "%s line of %s: %d run(s) under %.1f:1: %s" kind (buffer-name (window-buffer win)) (length low) emacs-aesthetic-contrast-floor
                                       (mapconcat (lambda (r) (format "%s %s on %s %.1f:1 (%d chars)" (nth 1 r) (emacs-aesthetic--hex (nth 2 r)) (emacs-aesthetic--hex (nth 3 r)) (emacs-aesthetic--contrast (nth 2 r) (nth 3 r)) (car r)))
                                                  (seq-take low 5) "; "))
                               "Everything that carries words reaches 4.5:1 on its ground, the mode and header lines included: muted text one step darker, or the line's ground lighter.")))
    (when (> (length hues) 1)
      (emacs-aesthetic--find 'WARN (format "%s-line-hues" kind) (format "The %s line carries %d hues (%s)." kind (length hues) (mapconcat #'car hues ", "))
                             "One hue on the mode line at most, on a state that needs action (flymake errors); buffer name in ink, the rest muted, icons grey."))
    (cons (nreverse lines) runs)))

(defun emacs-aesthetic-report (file)
  "Measure the GUI frame and write the report to FILE.  Returns FILE."
  (let* ((frame (emacs-aesthetic--frame))
         (bg (emacs-aesthetic--rgb (face-attribute 'default :background frame) frame))
         (windows (window-list frame 'no-minibuf))
         (mini (active-minibuffer-window))
         (all-runs nil)
         (body nil))
    (setq emacs-aesthetic--findings nil)
    (with-selected-frame frame
      (redisplay t)
      (dolist (w windows)
        (let ((blk (emacs-aesthetic--window-block w frame)))
          (setq body (append body (car blk) '("")))
          (setq all-runs (append all-runs (cdr blk))))
        (let ((blk (emacs-aesthetic--line-block w frame 'mode)))
          (setq body (append body (car blk) '("")))
          (setq all-runs (append all-runs (cdr blk))))
        (when (buffer-local-value 'header-line-format (window-buffer w))
          (let ((blk (emacs-aesthetic--line-block w frame 'header)))
            (setq body (append body (car blk) '("")))
            (setq all-runs (append all-runs (cdr blk))))))
      (when (and mini (eq (window-frame mini) frame))
        (let ((blk (emacs-aesthetic--window-block mini frame)))
          (setq body (append body (car blk) '("")))
          (setq all-runs (append all-runs (cdr blk)))))
      ;; Popups are child frames (Corfu, posframes): measure their windows as part of this frame.
      (dolist (child (frame-list))
        (when (and (eq (frame-parameter child 'parent-frame) frame) (frame-visible-p child))
          (dolist (w (window-list child 'no-minibuf))
            (let ((blk (emacs-aesthetic--window-block w child)))
              (setq body (append body (list (format "(child frame %dx%d px)" (frame-pixel-width child) (frame-pixel-height child))) (car blk) '("")))
              (setq all-runs (append all-runs (cdr blk)))))))
      ;; Frame-wide type checks.
      (let* ((families (emacs-aesthetic--families all-runs))
             (sizes (emacs-aesthetic--sizes all-runs))
             (body-size (let ((best nil) (best-n 0))
                          (dolist (r all-runs) (when (and (not (emacs-aesthetic--icon-font-p (nth 4 r))) (> (car r) best-n)) (setq best (nth 5 r) best-n (car r))))
                          (or best 0)))
             (largest (if sizes (car (last sizes)) 0))
             (type-lines (list (format "families         %s" (string-join families ", "))
                               (format "sizes            %s px (body %d, largest %d, ratio %.2f)"
                                       (mapconcat #'number-to-string sizes " ") body-size largest
                                       (if (> body-size 0) (/ (float largest) body-size) 0.0)))))
        (when (> (length families) emacs-aesthetic-max-families)
          (emacs-aesthetic--find 'FAIL "families" (format "%d typefaces on the frame: %s." (length families) (string-join families ", "))
                                 "Two families at most, one mono for UI and code and one prose face. Find the face that pulls in the third (the report lists the family per run) and point it at fixed-pitch or variable-pitch."))
        (when (> (length sizes) emacs-aesthetic-max-sizes)
          (emacs-aesthetic--find (if (> (length sizes) 7) 'FAIL 'WARN) "sizes" (format "%d distinct pixel sizes: %s." (length sizes) (mapconcat #'number-to-string sizes " "))
                                 "Five sizes at most, far apart: body, one small, one heading step, the title. Collapse the near-equal ones (set their :height to 1.0 or to the step they are closest to)."))
        (when (and (> body-size 0) (> (/ (float largest) body-size) 1.6))
          (emacs-aesthetic--find 'WARN "display-size" (format "The largest type is %.2fx the body (%d px on %d px)." (/ (float largest) body-size) largest body-size)
                                 "App type is not display type: headings at most 1.5x the body; the document title is the only thing at 1.5."))
        (setq body (append (list "MEASURED") (emacs-aesthetic--check-chrome frame bg nil) type-lines '("") body))))
    (let* ((fails (cl-remove-if-not (lambda (f) (eq (car f) 'FAIL)) emacs-aesthetic--findings))
           (warns (cl-remove-if-not (lambda (f) (eq (car f) 'WARN)) emacs-aesthetic--findings))
           (fmt (lambda (f) (format "  [%s] %s\n      fix: %s" (nth 1 f) (nth 2 f) (nth 3 f)))))
      (with-temp-file file
        (insert (format "emacs-aesthetic inspect — %s — frame %s\n\n" (format-time-string "%Y-%m-%d %H:%M") (frame-parameter frame 'name)))
        (insert "FAIL — fix every one of these\n")
        (insert (if fails (mapconcat fmt (reverse fails) "\n") "  none") "\n\n")
        (insert "WARN — fix, or be able to defend in one sentence\n")
        (insert (if warns (mapconcat fmt (reverse warns) "\n") "  none") "\n\n")
        (insert (string-join body "\n") "\n")
        (insert (format "\nRESULT: %d FAIL, %d WARN — %s\n" (length fails) (length warns)
                        (if fails "not done." "measurements pass. Passing the meter is the floor, not the grade: score frame.png with references/critique.md.")))))
    file))

;;;; Staging

(defvar emacs-aesthetic--staged nil "What `emacs-aesthetic-stage' opened: (KIND . DATA).")
(defvar emacs-aesthetic--winconf nil "The frame's window configuration before staging.")
(defvar emacs-aesthetic--frame-width nil "The frame's width in columns before staging resized it.")

(defun emacs-aesthetic-stage (surface &optional arg)
  "Open SURFACE (a string) on the GUI frame so the report and screenshot measure it."
  (let ((frame (emacs-aesthetic--frame)))
    (select-frame-set-input-focus frame)
    (raise-frame frame)
    (setq emacs-aesthetic--winconf (current-window-configuration frame))
    (with-selected-frame frame
      (pcase surface
        ("none" nil)
        ("vertico"
         (setq emacs-aesthetic--staged '(minibuffer))
         (run-at-time 0.1 nil
                      (lambda ()
                        (with-selected-frame frame
                          (minibuffer-with-setup-hook
                              (lambda () (insert (or arg "org agenda")))
                            (call-interactively #'execute-extended-command))))))
        ("agenda"
         ;; In the window of this frame, whatever `org-agenda-window-setup' says: a new frame made
         ;; from the server lands on an invisible terminal.
         ;; At the width the agenda is read at, when `emacs-aesthetic-agenda-width' says.
         (when emacs-aesthetic-agenda-width
           (setq emacs-aesthetic--frame-width (frame-width frame))
           (set-frame-width frame emacs-aesthetic-agenda-width))
         (let ((org-agenda-window-setup 'current-window)) (org-agenda-list))
         ;; Whatever the agenda did with frames, show its buffer here and drop any frame it
         ;; opened on a terminal (a frame made from the server has no display of its own).
         (dolist (f (frame-list))
           (when (and (not (frame-parameter f 'window-system)) (not (eq f frame)) (> (length (frame-list)) 1))
             (delete-frame f t)))
         (set-window-buffer (frame-selected-window frame) (get-buffer "*Org Agenda*"))
         (with-selected-window (frame-selected-window frame)
           (delete-other-windows) (goto-char (point-min)))
         (setq emacs-aesthetic--staged (list 'buffer (get-buffer "*Org Agenda*"))))
        ("org" (find-file (expand-file-name (or arg (expand-file-name "../assets/sample.org" emacs-aesthetic--dir))))
         (delete-other-windows) (goto-char (point-min))
         ;; The org prose surface is read at a measure: Olivetti on, when it is installed.
         (when (fboundp 'olivetti-mode) (olivetti-mode 1))
         (setq emacs-aesthetic--staged (list 'visited (current-buffer))))
        ("dired" (dired (expand-file-name (or arg "~")))
         ;; `dired' reuses a buffer it already has, overlays and all: rebuild it so the icons and
         ;; faces are the current ones.
         (revert-buffer)
         (delete-other-windows) (goto-char (point-min)) (forward-line 2)
         (setq emacs-aesthetic--staged (list 'buffer (current-buffer))))
        ("magit"
         (let ((default-directory (expand-file-name (or arg default-directory))))
           (magit-status-setup-buffer default-directory))
         (delete-other-windows)
         ;; Open every section so the diff faces are on screen too.
         (when (fboundp 'magit-section-show-level-4-all) (magit-section-show-level-4-all))
         (goto-char (point-min))
         (setq emacs-aesthetic--staged (list 'buffer (current-buffer))))
        ("mu4e"
         ;; The inbox headers view (ARG is a mu query); the search answers asynchronously, so
         ;; inspect.sh waits longer before measuring this stage.
         (mu4e)
         (mu4e-search (or arg "maildir:/INBOX"))
         (setq emacs-aesthetic--staged (list 'buffer (get-buffer "*mu4e-headers*"))))
        ("file"
         ;; Any file as it opens (code buffers), point at a line with content.
         (find-file (expand-file-name arg)) (delete-other-windows)
         (goto-char (point-min)) (forward-line 40)
         (setq emacs-aesthetic--staged (list 'visited (current-buffer))))
        ("corfu"
         ;; A completion popup over an elisp buffer: Corfu opens as a child frame, so the
         ;; report scans child frames and inspect.sh photographs the region, not the window id.
         (switch-to-buffer (get-buffer-create "*emacs-aesthetic-corfu*"))
         (delete-other-windows)
         (emacs-lisp-mode)
         (erase-buffer)
         (insert ";; Completion over an elisp buffer, for the popup surface.\n(defun demo (buffer)\n  (with-current-buffer buffer\n    (save-")
         (setq emacs-aesthetic--staged (list 'visited (current-buffer)))
         (redisplay t)
         ;; Corfu draws its popup from the post-command hook, which never runs for a server eval:
         ;; force the exhibit.  The popup then stays up until the next command.
         (completion-at-point)
         (when (fboundp 'corfu--exhibit) (corfu--exhibit))
         (redisplay t))
        ("scratch" (switch-to-buffer "*scratch*") (delete-other-windows))
        (_ (error "Unknown surface %s" surface))))
    surface))

(defun emacs-aesthetic-unstage ()
  "Close what `emacs-aesthetic-stage' opened."
  (when (and (fboundp 'corfu-quit) (bound-and-true-p corfu--frame)) (ignore-errors (corfu-quit)))
  (pcase emacs-aesthetic--staged
    (`(minibuffer) (when (active-minibuffer-window)
                     (run-at-time 0 nil (if (fboundp 'abort-minibuffers) #'abort-minibuffers #'abort-recursive-edit))))
    (`(visited ,buf) (when (buffer-live-p buf) (kill-buffer buf)))
    (`(buffer ,buf) (when (buffer-live-p buf) (bury-buffer buf))))
  (when emacs-aesthetic--frame-width
    (let ((f (emacs-aesthetic--frame))) (when (frame-live-p f) (set-frame-width f emacs-aesthetic--frame-width)))
    (setq emacs-aesthetic--frame-width nil))
  (when (and emacs-aesthetic--winconf (window-configuration-p emacs-aesthetic--winconf))
    (ignore-errors (set-window-configuration emacs-aesthetic--winconf))
    (setq emacs-aesthetic--winconf nil))
  (setq emacs-aesthetic--staged nil)
  (when (and emacs-aesthetic--made-frame (frame-live-p emacs-aesthetic--made-frame))
    (delete-frame emacs-aesthetic--made-frame)
    (setq emacs-aesthetic--made-frame nil))
  t)

(defun emacs-aesthetic-frame-rect ()
  "The GUI frame's outer rectangle as \"x,y,w,h\" in screen points, raised and focused."
  (let* ((frame (emacs-aesthetic--frame))
         (e (frame-edges frame 'outer-edges)))
    (raise-frame frame)
    (select-frame-set-input-focus frame)
    (redisplay t)
    (format "%d,%d,%d,%d" (nth 0 e) (nth 1 e) (- (nth 2 e) (nth 0 e)) (- (nth 3 e) (nth 1 e)))))

(provide 'emacs-aesthetic-inspect)
;;; inspect.el ends here
