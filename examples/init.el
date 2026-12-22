;;; init.el --- The configuration behind the Quiet Paper screenshots -*- lexical-binding: t; no-byte-compile: t; -*-

;; Emacs 30 or later, package.el and use-package only.  Copy what you want
;; into your own init file.  Each block says what it is for.

;;;; Packages

(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(package-initialize)
(setq use-package-always-ensure t)

;;;; Fonts and frame

;; One mono for code, lists and the UI, one serif for prose.
(set-face-attribute 'default nil :family "Menlo" :height 140)

;; The chrome is the ground: no tool bar, thin dividers, room inside the frame.
(tool-bar-mode -1)
(setq use-system-tooltips nil)          ; tooltips drawn by Emacs, in the theme
(setq-default line-spacing 0.15)        ; leading for lists and code
(add-hook 'minibuffer-setup-hook (lambda () (setq-local line-spacing 0.3)))
(dolist (param '((right-divider-width . 1) (bottom-divider-width . 1)))
  (add-to-list 'default-frame-alist param))

;;;; Theme

;; Modus Flexoki needs Modus 5, which package.el fetches from GNU ELPA
;; (Emacs 30 ships Modus 4).
(use-package modus-flexoki
  :vc (:url "https://github.com/dpassen/modus-flexoki" :rev :newest))

(use-package quiet-paper
  :vc (:url "https://github.com/jamescoleuk/quiet-paper" :rev :newest)
  :custom
  (quiet-paper-prose-family (if (eq system-type 'darwin) "Palatino" "TeX Gyre Pagella"))
  (quiet-paper-mono-family "Menlo")
  (quiet-paper-mono-height 140)
  :config
  (quiet-paper-mode 1)
  (load-theme 'modus-flexoki-light t)
  ;; Optional: a flat row of one-click actions in place of the tool bar.
  (quiet-paper-action-row-mode 1))

(use-package spacious-padding
  :custom
  (spacious-padding-widths '(:internal-border-width 0 :header-line-width 4
                             :mode-line-width 6 :tab-width 4
                             :right-divider-width 30 :fringe-width 16))
  :config (spacious-padding-mode 1))

;;;; Mode line

(use-package nerd-icons)                ; run M-x nerd-icons-install-fonts once

(use-package doom-modeline
  :custom
  (doom-modeline-buffer-encoding nil)
  (doom-modeline-hud nil)
  (doom-modeline-percent-position nil)
  (doom-modeline-lsp nil)
  (doom-modeline-major-mode-color-icon nil) ; icons are one grey set
  (doom-modeline-buffer-state-icon nil)     ; the name's colour says modified
  (doom-modeline-check-simple-format t)
  :config (doom-modeline-mode 1))

;;;; Completion

(use-package vertico :config (vertico-mode 1))
(use-package orderless :custom (completion-styles '(orderless basic)))
(use-package marginalia :config (marginalia-mode 1))
(savehist-mode 1)

(use-package corfu
  :custom
  (corfu-auto t)
  (corfu-min-width 35)
  (corfu-max-width 80)
  (corfu-padding 2)
  :config
  (global-corfu-mode 1)
  (corfu-popupinfo-mode 1))

;;;; Dired

(add-hook 'dired-mode-hook #'dired-hide-details-mode)
(add-hook 'dired-mode-hook #'hl-line-mode)
(use-package diredfl :hook (dired-mode . diredfl-mode))
(use-package nerd-icons-dired
  :hook (dired-mode . nerd-icons-dired-mode)
  :config
  ;; Icons are one grey set.  Plain directories have no colour face of
  ;; their own, so both functions draw in the muted grey.
  (setq nerd-icons-dired-dir-icon-function
        (lambda (dir &rest args) (apply #'nerd-icons-icon-for-dir dir :face 'shadow args))
        nerd-icons-dired-file-icon-function
        (lambda (file &rest args) (apply #'nerd-icons-icon-for-file file :face 'shadow args))))

;;;; Org and prose

(setq org-hide-emphasis-markers t
      org-fontify-whole-heading-line t)
(add-hook 'org-mode-hook #'org-indent-mode)
(add-hook 'org-mode-hook (lambda () (setq-local line-spacing 0.3)))

(use-package org-modern
  :hook (org-mode . org-modern-mode)
  :custom
  (org-modern-star 'replace)
  (org-modern-replace-stars "◆◇◈▶▷●○")
  (org-modern-block-fringe nil)
  (org-modern-table-vertical 1))

;; Serif prose, with tables, code and dates kept in the mono.
(use-package mixed-pitch
  :hook (org-mode . mixed-pitch-mode)
  :custom (mixed-pitch-set-height t)
  :config (add-to-list 'mixed-pitch-fixed-pitch-faces 'org-special-keyword))

;; A centred reading column, toggled with F9.
(use-package olivetti
  :bind ("<f9>" . olivetti-mode)
  :custom (olivetti-body-width 62))

;;;; Git

(use-package magit :bind ("C-x g" . magit-status))

;;; init.el ends here
