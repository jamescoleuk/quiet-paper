;;; quiet-paper-test.el --- Tests for quiet-paper -*- lexical-binding: t; no-byte-compile: t; -*-

;; Run with test/run.sh, which installs the themes into a clean profile.

;;; Code:

(require 'ert)
(require 'quiet-paper)
(require 'quiet-paper-action-row)

(defvar modus-flexoki-light-palette-overrides)

(defun quiet-paper-test--fg (face)
  "The foreground of FACE, following inheritance."
  (face-attribute face :foreground nil t))

(defun quiet-paper-test--theme-fg (face)
  "The foreground that `modus-flexoki-light' gives FACE.
A batch frame has no colours, so Modus's own specs (which ask for 256
colours) do not apply to it.  Read the theme's spec instead."
  (let ((spec (cadr (assq 'modus-flexoki-light (get face 'theme-face)))))
    (plist-get (cdar spec) :foreground)))

(defmacro quiet-paper-test--with-theme (&rest body)
  "Run BODY with `modus-flexoki-light' loaded and the mode off afterwards."
  (declare (indent 0))
  `(let ((modus-themes-headings nil))
     (setq modus-flexoki-light-palette-overrides nil)
     (unwind-protect
         (progn (load-theme 'modus-flexoki-light t) ,@body)
       (quiet-paper-mode -1)
       (setq modus-flexoki-light-palette-overrides nil))))

(ert-deftest quiet-paper-merge-keeps-your-entries ()
  (should (equal (quiet-paper--merge '((fg-dim "#111111"))
                                     '((fg-dim "#222222") (fg-alt "#333333")))
                 '((fg-dim "#111111") (fg-alt "#333333")))))

(ert-deftest quiet-paper-mode-applies-palette-and-faces ()
  (quiet-paper-test--with-theme
    (let ((comment-before (quiet-paper-test--theme-fg 'font-lock-comment-face)))
      (quiet-paper-mode 1)
      ;; The palette override reached a face Modus owns.
      (should (equal (quiet-paper-test--theme-fg 'font-lock-comment-face) "#6F6E69"))
      ;; A face Quiet Paper sets itself: the surface tone.
      (should (equal (face-attribute 'tooltip :background) "#F2F0E5"))
      (should (equal (alist-get 1 modus-themes-headings) '(variable-pitch regular 1.3)))
      (quiet-paper-mode -1)
      (should (equal (quiet-paper-test--theme-fg 'font-lock-comment-face) comment-before))
      (should (null modus-themes-headings))
      (should (null modus-flexoki-light-palette-overrides)))))

(ert-deftest quiet-paper-your-overrides-win ()
  (quiet-paper-test--with-theme
    (setq modus-flexoki-light-palette-overrides '((comment "#000000")))
    (quiet-paper-mode 1)
    (should (equal (quiet-paper-test--theme-fg 'font-lock-comment-face) "#000000"))
    (should (equal (car modus-flexoki-light-palette-overrides) '(comment "#000000")))))

(ert-deftest quiet-paper-overrides-set-after-the-mode-are-merged ()
  (quiet-paper-test--with-theme
    (quiet-paper-mode 1)
    ;; An init file that sets the option after the mode came on.
    (setq modus-flexoki-light-palette-overrides '((fg-main "#000000")))
    (load-theme 'modus-flexoki-light t)
    (should (equal (quiet-paper-test--theme-fg 'font-lock-comment-face) "#6F6E69"))
    (should (equal (quiet-paper-test--theme-fg 'default) "#000000"))))

(ert-deftest quiet-paper-sets-a-package-face-after-it-loads ()
  (skip-unless (not (featurep 'dired)))
  (quiet-paper-test--with-theme
    (quiet-paper-mode 1)
    (require 'dired)
    (should (eq (face-attribute 'dired-directory :weight) 'bold))
    (should (equal (quiet-paper-test--fg 'dired-directory)
                   (quiet-paper-colour 'fg-main)))))

(ert-deftest quiet-paper-works-over-modus-operandi ()
  (let ((modus-themes-headings nil))
    (unwind-protect
        (progn
          (load-theme 'modus-operandi t)
          (quiet-paper-mode 1)
          (should (equal (face-attribute 'tooltip :background)
                         (quiet-paper-colour 'bg-dim))))
      (quiet-paper-mode -1)
      (disable-theme 'modus-operandi))))

(ert-deftest quiet-paper-action-row-leaves-out-undefined-commands ()
  (let ((quiet-paper-action-row-items
         '((here "Here" find-file "Open a file" quiet-paper-action-row-icon-file)
           (gone "Gone" quiet-paper-test--no-such-command "Missing"
                 quiet-paper-action-row-icon-file)))
        (quiet-paper-action-row-status-function (lambda (key) (when (eq key 'here) "3"))))
    (let ((items (quiet-paper-action-row-format)))
      (should (equal (mapcar #'car items) '(lead here)))
      (should (string-match-p "Here 3" (nth 2 (nth 1 items)))))))

(provide 'quiet-paper-test)
;;; quiet-paper-test.el ends here
