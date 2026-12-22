;;; quiet-paper.el --- A quiet layer over the Modus Flexoki light theme -*- lexical-binding: t; -*-

;; Copyright (C) 2026 James Cole

;; Author: James Cole
;; Version: 0.1.0
;; Package-Requires: ((emacs "29.1") (modus-themes "5.0.0"))
;; Keywords: faces
;; URL: https://github.com/jamescoleuk/quiet-paper

;; This file is not part of GNU Emacs.

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; Quiet Paper makes an Emacs frame calm enough to work in all day.  It
;; sits on top of the `modus-flexoki-light' theme and does two things:
;;
;; 1. It tunes the theme's palette.  Every word reaches 4.5:1 contrast,
;;    headings are in the ink, completion matches are one hue, and there
;;    are two greys that read apart.
;; 2. It gives the packages around the theme one ink, one muted grey and
;;    one accent: popups, the mode line, Marginalia, Dired, Org prose, the
;;    agenda, Magit and mu4e.  Colour stays on things that need action.
;;
;; The face settings read colours by their Modus role names (`fg-main',
;; `fg-dim', `bg-dim' and so on), so they also work over plain
;; `modus-operandi'.  Only the palette overrides are Flexoki colours.
;;
;; Every face is set only once its package has loaded, and set again
;; whenever a theme is enabled, so a theme reload keeps the look.
;;
;; Usage, with `modus-flexoki' installed:
;;
;;   (use-package quiet-paper
;;     :vc (:url "https://github.com/jamescoleuk/quiet-paper")
;;     :config (quiet-paper-mode 1))
;;
;; See the README for the theme install and the recommended settings.
;; `quiet-paper-action-row' adds an optional row of one-click actions.

;;; Code:

(require 'modus-themes)
(require 'cl-lib)
(require 'seq)

(declare-function doom-modeline-refresh-bars "ext:doom-modeline-core")
(declare-function kind-icon-reset-cache "ext:kind-icon")
(defvar kind-icon-mapping)
(defvar quiet-paper-mode)

;;;; Options

(defgroup quiet-paper nil
  "A quiet layer over the Modus Flexoki light theme."
  :group 'faces
  :prefix "quiet-paper-")

(defcustom quiet-paper-flexoki-light-overrides
  '(;; Muted text: base-700 instead of base-600, so secondary text still
    ;; reaches 4.5:1 on the raised fill (`vertico-current', the inactive
    ;; mode line, #E6E4D9), not only on the page ground.
    (fg-dim "#575653")
    ;; Matches are one hue.  Orderless gives each word of a query its own
    ;; colour; the words are one query, so they share the accent.
    (fg-completion-match-1 "#205EA6")
    (fg-completion-match-2 "#205EA6")
    (fg-completion-match-3 "#205EA6")
    ;; The prompt is a label; the input is the data.
    (fg-prompt fg-dim)
    ;; Inactive mode line text: the theme's own grey sits at 4.0:1 on the
    ;; inactive band; the muted role holds 5.6:1 there.
    (fg-mode-line-inactive fg-dim)
    ;; The second grey.  Flexoki's base-400 (#B7B5AC) sits at 2.0:1 and the
    ;; theme used it for comments, Org tables and metadata; base-600 holds
    ;; 5.0:1 on the ground.  Two greys that read apart: `fg-dim' for
    ;; secondary text, `fg-alt' for the quietest notes.
    (fg-alt "#6F6E69")
    (comment fg-alt)
    ;; Org prose: table text is data, so it is ink; metadata, tags, dates
    ;; and DONE are muted; headings are the ink at every level.
    (prose-table fg-main)
    (prose-metadata fg-dim)
    (prose-metadata-value fg-dim)
    (prose-tag fg-dim)
    (prose-done fg-dim)
    (date-common fg-dim)
    (fg-heading-0 fg-main) (fg-heading-1 fg-main) (fg-heading-2 fg-main)
    (fg-heading-3 fg-main) (fg-heading-4 fg-main) (fg-heading-5 fg-main)
    (fg-heading-6 fg-main) (fg-heading-7 fg-main) (fg-heading-8 fg-main)
    (fg-prose-block-delimiter fg-dim)
    ;; Syntax keeps its hues, but every word reaches 4.5:1 on the block
    ;; ground too: doc strings cyan-700 (5.5:1), keywords green-700
    ;; (5.4:1), one Flexoki step darker than the theme's 600s.
    (docstring "#1C6C66")
    (keyword "#536907")
    ;; Diff text one Flexoki step darker than the theme's, so added and
    ;; removed lines hold 4.5:1 on their tints and on the highlighted tints
    ;; too (green-700 5.5:1, red-700 5.7:1).
    (fg-added "#536907")
    (fg-removed "#942822")
    ;; Code keeps its hues, one Flexoki step darker where the 600 sat under
    ;; 4.5:1 on the ground: strings and types cyan-intense (5.5:1),
    ;; constants yellow-intense (4.6:1).
    (string "#1C6C66")
    (type "#1C6C66")
    (constant "#8E6B01"))
  "Palette overrides that `quiet-paper-mode' adds for `modus-flexoki-light'.
They are merged into `modus-flexoki-light-palette-overrides'.  An entry
you set there yourself, for the same colour name, wins over the one here.
Every colour is from the Flexoki palette the theme already uses."
  :type '(repeat (list symbol (choice symbol string))))

(defcustom quiet-paper-headings
  '((0 . (variable-pitch bold 1.5))
    (1 . (variable-pitch regular 1.3))
    (t . (variable-pitch bold 1.0)))
  "Heading styles that `quiet-paper-mode' adds to `modus-themes-headings'.
Three sizes in prose: the document title at 1.5x, level 1 at 1.3x, every
other level at the body size, told apart by weight.  Nothing on a frame
is larger than 1.5x the body.  An entry you set in `modus-themes-headings'
yourself, for the same level, wins over the one here."
  :type '(alist :key-type (choice integer (const t)) :value-type (repeat sexp)))

(defcustom quiet-paper-prose-family nil
  "Font family for prose (the `variable-pitch' face), or nil to leave it alone.
The screenshots use Palatino on macOS.  TeX Gyre Pagella is the same
design on Linux."
  :type '(choice (const :tag "Leave alone" nil) string))

(defcustom quiet-paper-prose-height 1.3
  "Height of the `variable-pitch' face relative to `default', or nil.
1.3 sets 18px prose beside a 14px mono.  Keep it a float: Olivetti reads
an integer here as a percentage and then finds no room for margins."
  :type '(choice (const :tag "Leave alone" nil) float))

(defcustom quiet-paper-mono-family nil
  "Font family for the `fixed-pitch' face, or nil to leave it alone.
Set it to the family of your `default' face, so code in prose buffers is
the same mono as everywhere else.  The screenshots use Menlo."
  :type '(choice (const :tag "Leave alone" nil) string))

(defcustom quiet-paper-mono-height nil
  "Absolute height of the `fixed-pitch' face in 1/10 pt, or nil to leave it.
Set it to the height of your `default' face (140 for 14pt) to keep code,
tables and dates at the body size of the mono inside prose buffers,
where `mixed-pitch-mode' makes the default face larger."
  :type '(choice (const :tag "Leave alone" nil) integer))

;;;; The palette

(defun quiet-paper--palette ()
  "The current Modus theme's palette with overrides, or nil without one."
  (when-let* ((theme (modus-themes-get-current-theme)))
    (modus-themes-get-theme-palette theme t t)))

(defun quiet-paper-colour (name &optional palette)
  "The colour of NAME in PALETTE, or in the current Modus theme's palette.
NAME is a Modus role such as `fg-main' or `bg-dim'.  The result is a hex
string, or `unspecified' when NAME has no colour."
  (if-let* ((palette (or palette (quiet-paper--palette))))
      (modus-themes-retrieve-palette-value name palette)
    'unspecified))

;;;; The face settings

(defun quiet-paper--settings (palette flexoki)
  "Face settings for PALETTE, as a list of (FACES . ATTRIBUTES).
FACES is a face, a list of faces, or (:prefix STRING) for every face
whose name starts with STRING.  FLEXOKI is non-nil under
`modus-flexoki-light', which takes a few Flexoki colours of its own.
Later entries win over earlier ones for the same face."
  (let* ((c (lambda (name) (quiet-paper-colour name palette)))
         (surface (funcall c 'bg-dim))
         (raised (funcall c 'bg-active))
         (ink (funcall c 'fg-main))
         (muted (funcall c 'fg-dim))
         (quiet (funcall c 'fg-alt))
         (accent (funcall c 'blue))
         (negative (funcall c 'red)))
    `(;;; Popups.  Tooltips are drawn by Emacs (see the README), so they
      ;; and every popup take the surface tone in the ink at body size.
      (tooltip :background ,surface :foreground ,ink
               :family unspecified :height unspecified)
      (corfu-annotations :foreground ,muted :inherit unspecified)
      (corfu-default :foreground ,ink :background ,surface :inherit quiet-paper-popup)
      (corfu-current :foreground ,ink :background ,raised
                     :inherit (quiet-paper-popup highlight))
      (corfu-border :inherit quiet-paper-popup)
      ((lsp-ui-doc-background lsp-ui-doc-border) :inherit quiet-paper-popup)
      (lsp-ui-doc-header :inherit (quiet-paper-popup bold))

      ;;; The mode line.  No hue on the chrome: the doom-modeline bar takes
      ;; the mode line's own ground, so the active window is told by
      ;; brightness alone.  Scope labels (project, branch, perspective) are
      ;; muted.  Colour stays on states that need action: a modified buffer
      ;; and flymake errors.
      (doom-modeline-bar :background ,(funcall c 'bg-mode-line-active))
      (doom-modeline-bar-inactive :background ,(funcall c 'bg-mode-line-inactive))
      (persp-selected-face :foreground unspecified :weight unspecified :inherit shadow)
      ;; A modified buffer's name: Flexoki red-800, 7.7:1 on the active
      ;; band where red-600 sat at 4.5.
      ,@(when flexoki
          '((doom-modeline-buffer-modified :foreground "#6C201C")))
      ((doom-modeline-project-name doom-modeline-project-dir
        doom-modeline-project-parent-dir doom-modeline-vcs-default)
       :foreground ,muted :weight unspecified)

      ;;; Marginalia.  Annotations are labels and candidates are data: two
      ;; tiers only, ink and the muted grey.  A colour per kind of
      ;; annotation carries no information in a completion list.
      ((:prefix "marginalia-")
       :foreground unspecified :background unspecified
       :weight unspecified :slant unspecified :inherit shadow)

      ;;; Dired as a list: names in ink, directories by weight, everything
      ;; else muted; the accent for a mark.  Icons are one grey set.
      ((diredfl-file-name diredfl-file-suffix diredfl-compressed-file-name
        diredfl-compressed-file-suffix diredfl-autofile-name diredfl-tagged-autofile-name)
       :foreground ,ink :weight unspecified)
      ((diredfl-dir-name dired-directory) :foreground ,ink :weight bold)
      ((diredfl-symlink dired-symlink diredfl-executable-tag diredfl-exec-priv
        diredfl-read-priv diredfl-write-priv diredfl-dir-priv diredfl-link-priv
        diredfl-other-priv diredfl-rare-priv diredfl-no-priv diredfl-number
        diredfl-date-time diredfl-ignored-file-name dired-ignored dired-special
        dired-perm-write)
       :foreground ,muted :weight unspecified)
      ((diredfl-flag-mark diredfl-flag-mark-line dired-marked)
       :foreground ,accent :weight bold)
      ((:prefix "nerd-icons-") :foreground ,muted)

      ;;; Prose.  Headings are Modus's job (`quiet-paper-headings'); these
      ;; are the faces Modus does not size or that read better quieter.
      ;; #+author and #+date are metadata: body size, muted.
      (org-document-info :inherit variable-pitch :height 1.0
                         :foreground ,muted :weight unspecified)
      (org-document-info-keyword :inherit fixed-pitch :height 1.0 :foreground ,muted)
      (org-checkbox :foreground ,ink)
      (org-priority :foreground ,muted)
      ;; Inline code and verbatim: the mono on the surface step, no hue.
      ((org-code org-verbatim) :inherit fixed-pitch :foreground ,ink :background ,surface)
      ;; The header-line breadcrumb: the path muted, the current item in ink.
      ((breadcrumb-project-base-face breadcrumb-project-crumbs-face
        breadcrumb-imenu-crumbs-face)
       :foreground ,muted)
      ((breadcrumb-project-leaf-face breadcrumb-imenu-leaf-face)
       :foreground ,ink :weight unspecified)
      ;; A TODO keyword is a pale tint with dark text of the one status hue,
      ;; not a solid block with white text.  Under Flexoki the tint is
      ;; red-100 (5.3:1 under red-600); the theme's nuanced tint is 4.4.
      (org-modern-todo :inverse-video nil :weight bold :foreground ,negative
                       :background ,(if flexoki "#FFE1D5" (funcall c 'bg-red-nuanced)))
      (org-modern-priority :inverse-video nil :foreground ,muted :background ,surface)

      ;;; The agenda as a timeline: dates are headings in the ink, today in
      ;; the accent; items are data, so they are ink; red only on what needs
      ;; action (overdue, a deadline coming); the time grid is faint.
      ((org-agenda-date org-agenda-date-weekend org-agenda-structure) :foreground ,ink)
      ((org-agenda-date-today org-agenda-date-weekend-today) :foreground ,accent :underline t)
      ((org-agenda-calendar-event org-agenda-calendar-sexp org-agenda-diary
        org-agenda-calendar-daterange org-scheduled org-scheduled-today
        org-upcoming-distant-deadline)
       :foreground ,ink :slant unspecified)
      (org-time-grid :foreground ,quiet)
      (org-agenda-current-time :foreground ,accent)
      ((org-scheduled-previously org-upcoming-deadline) :foreground ,negative)

      ;;; Magit as a list of changes: headings and file names in the ink; a
      ;; hunk header is metadata, so it is muted, in the mono, on the
      ;; surface tone; the current branch is the accent.
      ((magit-section-heading magit-diff-file-heading magit-filename magit-branch-local)
       :foreground ,ink)
      (magit-diff-hunk-heading :inherit fixed-pitch :weight normal
                               :foreground ,muted :background ,surface)
      (magit-branch-current :foreground ,accent)
      ((magit-branch-remote magit-tag magit-hash magit-log-author) :foreground ,muted)

      ;;; mu4e headers as an inbox: sender and subject in the ink, unread in
      ;; bold, dates and flags muted, the accent only on a flagged message.
      ;; mu4e-column-faces gives each column its own hue; every one is reset.
      ((:prefix "mu4e-column-faces-")
       :inherit unspecified :foreground ,muted :weight unspecified)
      ((mu4e-column-faces-to-from mu4e-column-faces-thread-subject) :foreground ,ink)
      (mu4e-header-face :foreground ,ink)
      (mu4e-unread-face :foreground ,ink :weight bold)
      (mu4e-flagged-face :foreground ,accent)
      ((mu4e-replied-face mu4e-forwarded-face mu4e-trashed-face mu4e-draft-face
        mu4e-related-face mu4e-header-title-face)
       :foreground ,muted :slant unspecified)

      ;;; The message view: header labels muted, values in ink, quotes
      ;; muted, code on the surface tone.
      ((gnus-header-name message-header-name)
       :foreground ,muted :weight normal :inherit unspecified)
      ((gnus-header-content gnus-header-newsgroups mu4e-header-value-face message-header-other)
       :foreground ,ink :slant unspecified)
      ((gnus-header-from mu4e-contact-face message-header-to
        gnus-header-subject mu4e-special-header-value-face message-header-subject)
       :foreground ,ink)
      (shr-code :foreground ,ink :background ,surface)
      ((gnus-cite-1 gnus-cite-2 gnus-cite-3 gnus-cite-4
        message-cited-text-1 message-cited-text-2)
       :foreground ,muted)
      ;; Body text at the prose size, not 1.1x of it: one body size per frame.
      (variable-pitch-text :height 1.0))))

(defun quiet-paper--font-settings ()
  "Settings for the prose and mono faces from the font options."
  (delq nil
        (list (when (or quiet-paper-prose-family quiet-paper-prose-height)
                `(variable-pitch
                  ,@(when quiet-paper-prose-family (list :family quiet-paper-prose-family))
                  ,@(when quiet-paper-prose-height (list :height quiet-paper-prose-height))))
              (when (or quiet-paper-mono-family quiet-paper-mono-height)
                `(fixed-pitch
                  ,@(when quiet-paper-mono-family (list :family quiet-paper-mono-family))
                  ,@(when quiet-paper-mono-height (list :height quiet-paper-mono-height)))))))

;;;; Applying the faces

(defface quiet-paper-popup
  '((t :inherit tooltip))
  "Base face for popups: Corfu, lsp-ui-doc and the like."
  :group 'quiet-paper)

(defvar quiet-paper--touched nil
  "Faces `quiet-paper-apply' has set, so turning the mode off can reset them.")

(defvar quiet-paper--kind-icon-mapping nil
  "The value of `kind-icon-mapping' before its faces were made grey.")

(defun quiet-paper--faces-of (spec)
  "The faces SPEC names: a face, a list of faces, or (:prefix STRING)."
  (cond ((and (consp spec) (eq (car spec) :prefix))
         (seq-filter (lambda (face) (string-prefix-p (cadr spec) (symbol-name face)))
                     (face-list)))
        ((listp spec) spec)
        (t (list spec))))

(defun quiet-paper--quiet-kind-icons ()
  "Draw kind-icon's icons as one grey set, not a hue per kind."
  (when (boundp 'kind-icon-mapping)
    (unless quiet-paper--kind-icon-mapping
      (setq quiet-paper--kind-icon-mapping (copy-tree kind-icon-mapping)))
    (dolist (entry kind-icon-mapping)
      (plist-put (cddr entry) :face 'shadow))
    (when (fboundp 'kind-icon-reset-cache) (kind-icon-reset-cache))))

(defun quiet-paper-apply ()
  "Set the quiet faces from the current Modus theme's palette.
Each face is set only if its package has loaded.  Without a Modus theme
this does nothing."
  (interactive)
  (when-let* ((palette (quiet-paper--palette)))
    (let ((flexoki (eq (modus-themes-get-current-theme) 'modus-flexoki-light)))
      (dolist (setting (append (quiet-paper--settings palette flexoki)
                               (quiet-paper--font-settings)))
        (dolist (face (quiet-paper--faces-of (car setting)))
          (when (facep face)
            (apply #'set-face-attribute face nil (cdr setting))
            (cl-pushnew face quiet-paper--touched)))))
    (quiet-paper--quiet-kind-icons)
    (when (fboundp 'doom-modeline-refresh-bars) (doom-modeline-refresh-bars))
    (force-mode-line-update t)))

(defun quiet-paper--reset-faces ()
  "Put every face `quiet-paper-apply' set back to its theme or default spec."
  (dolist (face quiet-paper--touched)
    (when (facep face)
      (dolist (frame (frame-list))
        (face-spec-recalc face frame))))
  (setq quiet-paper--touched nil)
  (when (and quiet-paper--kind-icon-mapping (boundp 'kind-icon-mapping))
    (setq kind-icon-mapping quiet-paper--kind-icon-mapping
          quiet-paper--kind-icon-mapping nil)
    (when (fboundp 'kind-icon-reset-cache) (kind-icon-reset-cache))))

;;;; The palette and heading options

(defconst quiet-paper--merged-variables
  '((modus-flexoki-light-palette-overrides . quiet-paper-flexoki-light-overrides)
    (modus-themes-headings . quiet-paper-headings))
  "Each Modus option and the Quiet Paper option merged into it.")

(defun quiet-paper--merge (yours ours)
  "YOURS, then each entry of OURS whose key YOURS does not set."
  (append yours (seq-remove (lambda (entry) (assq (car entry) yours)) ours)))

(defun quiet-paper--merge-variables ()
  "Merge the Quiet Paper entries into the Modus options.
Return non-nil if an option changed, which means the theme must load
again to show it."
  (let (changed)
    (pcase-dolist (`(,var . ,option) quiet-paper--merged-variables)
      (let* ((yours (and (boundp var) (symbol-value var)))
             (merged (quiet-paper--merge yours (symbol-value option))))
        (unless (equal merged yours)
          (set var merged)
          (setq changed t))))
    changed))

(defun quiet-paper--unmerge-variables ()
  "Take the Quiet Paper entries back out of the Modus options."
  (pcase-dolist (`(,var . ,option) quiet-paper--merged-variables)
    (when (boundp var)
      (let ((ours (symbol-value option)))
        (set var (seq-remove (lambda (entry) (member entry ours)) (symbol-value var)))))))

;;;; The mode

(defvar quiet-paper--reloading nil
  "Non-nil while `quiet-paper-mode' loads the theme again.")

(defun quiet-paper--reload-theme ()
  "Load the current Modus theme again, so palette and heading changes show."
  (when-let* ((theme (modus-themes-get-current-theme)))
    (let ((quiet-paper--reloading t))
      (load-theme theme t))))

(defun quiet-paper--on-enable-theme (&rest _)
  "Keep the look across theme loads.
If the Modus options lost the Quiet Paper entries, because your init file
set them after the mode came on, merge them again and load the theme
again.  Then set the faces."
  (when (and quiet-paper-mode (not quiet-paper--reloading)
             (modus-themes-get-current-theme))
    (when (quiet-paper--merge-variables)
      (quiet-paper--reload-theme))
    (quiet-paper-apply)))

(defconst quiet-paper--packages
  '(org org-agenda org-modern corfu kind-icon lsp-ui doom-modeline perspective
    breadcrumb marginalia dired diredfl nerd-icons magit mu4e mu4e-view
    mu4e-column-faces shr gnus-art message)
  "Packages whose faces Quiet Paper sets once they load.")

(defun quiet-paper--after-package-load ()
  "Set the faces of a package that has just loaded."
  (when (bound-and-true-p quiet-paper-mode) (quiet-paper-apply)))

;;;###autoload
(define-minor-mode quiet-paper-mode
  "Toggle the Quiet Paper look over the current Modus theme.
When on, the palette overrides and heading styles are merged into the
Modus options, and the quiet faces are set now, after each package
loads, and after each theme load."
  :global t
  :group 'quiet-paper
  (if quiet-paper-mode
      (progn
        ;; Late, so these faces win over packages that also set faces on
        ;; this hook, such as `spacious-padding'.
        (add-hook 'enable-theme-functions #'quiet-paper--on-enable-theme 90)
        (if (and (quiet-paper--merge-variables) (modus-themes-get-current-theme))
            (quiet-paper--reload-theme))
        (quiet-paper-apply))
    (remove-hook 'enable-theme-functions #'quiet-paper--on-enable-theme)
    (quiet-paper--unmerge-variables)
    (quiet-paper--reset-faces)
    (quiet-paper--reload-theme)
    (force-mode-line-update t)))

;; After the mode is defined: a package that is already loaded runs its
;; callback at once.
(dolist (feature quiet-paper--packages)
  (with-eval-after-load feature (quiet-paper--after-package-load)))

(provide 'quiet-paper)
;;; quiet-paper.el ends here
