;;; quiet-paper-action-row.el --- A flat row of one-click actions -*- lexical-binding: t; -*-

;; Copyright (C) 2026 James Cole

;; Author: James Cole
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

;; A row of actions drawn by Emacs on the tab bar, in place of the tool
;; bar.  On macOS the native tool bar puts every icon in a round bezel,
;; stands about 70px tall with labels and spaces items by label width,
;; and none of that is reachable from Lisp.  This row is flat on the
;; ground, about 32px tall, evenly spaced, with a 20px grey outline icon
;; and a muted label per item.
;;
;; The icons are SVG fragments drawn in the theme's muted grey, and drawn
;; again whenever the theme changes.  `currentColor' in a fragment stands
;; for that grey (librsvg does not resolve it, so it is replaced here).
;;
;; `quiet-paper-action-row-items' is the whole configuration.  An item
;; whose command is not defined (Magit not installed, say) is left out.
;; The tab bar shows this row only, so tabs are not available while the
;; mode is on.
;;
;;   (quiet-paper-action-row-mode 1)

;;; Code:

(require 'tab-bar)
(require 'seq)

(defvar quiet-paper-action-row-mode)

(defgroup quiet-paper-action-row nil
  "A flat row of one-click actions on the tab bar."
  :group 'quiet-paper
  :prefix "quiet-paper-action-row-")

(defconst quiet-paper-action-row-icon-file
  (concat "<path d='M6 2.65h7.5L19 8.15v12a1.5 1.5 0 0 1-1.5 1.5h-11A1.5 1.5 0 0 1 5 20.15V4.15A1.5 1.5 0 0 1 6.5 2.65z'/>"
          "<path d='M13.4 2.65v5.5h5.5'/><path d='M8.5 13.5h7M8.5 17h4.5'/>")
  "A page with a folded corner.")

(defconst quiet-paper-action-row-icon-buffers
  "<rect x='7.25' y='3.25' width='13.5' height='13.5' rx='2'/><path d='M16.75 20.75H5.25a2 2 0 0 1-2-2V7.25'/>"
  "Two stacked sheets.")

(defconst quiet-paper-action-row-icon-project
  "<path d='M3.25 7.25a2 2 0 0 1 2-2h3.6l2 2.25h7.9a2 2 0 0 1 2 2v8.25a2 2 0 0 1-2 2H5.25a2 2 0 0 1-2-2z'/>"
  "A folder.")

(defconst quiet-paper-action-row-icon-agenda
  (concat "<circle cx='5' cy='6.5' r='1.1' fill='currentColor' stroke='none'/>"
          "<circle cx='5' cy='12' r='1.1' fill='currentColor' stroke='none'/>"
          "<circle cx='5' cy='17.5' r='1.1' fill='currentColor' stroke='none'/>"
          "<path d='M9 6.5h11M9 12h11M9 17.5h7'/>")
  "A list with three bullets.")

(defconst quiet-paper-action-row-icon-git
  (concat "<circle cx='7' cy='5.5' r='2.25'/><circle cx='7' cy='18.5' r='2.25'/>"
          "<circle cx='17' cy='7.5' r='2.25'/><path d='M7 7.75v8.5'/>"
          "<path d='M17 9.75c0 4.5-6.5 3.5-9.4 6.9'/>")
  "A branch.")

(defconst quiet-paper-action-row-icon-terminal
  "<rect x='3' y='4.5' width='18' height='15' rx='2'/><path d='M7 9.5l3 2.5-3 2.5'/><path d='M12.5 15h4.5'/>"
  "A terminal window with a prompt.")

(defcustom quiet-paper-action-row-items
  '((files "Files" find-file "Open a file (C-x C-f)" quiet-paper-action-row-icon-file)
    (buffers "Buffers" switch-to-buffer "Switch to a buffer (C-x b)"
             quiet-paper-action-row-icon-buffers)
    (project "Project" project-find-file "Find a file in this project (C-x p f)"
             quiet-paper-action-row-icon-project)
    (agenda "Agenda" org-agenda "The Org agenda (choose a view)"
            quiet-paper-action-row-icon-agenda)
    (git "Git" magit-status "Magit status for this repository (C-x g)"
         quiet-paper-action-row-icon-git)
    (terminal "Terminal" eshell "Eshell, the shell written in Emacs Lisp"
              quiet-paper-action-row-icon-terminal))
  "The items on the action row, in order: (KEY LABEL COMMAND TOOLTIP ICON).
KEY is a symbol that names the item.  LABEL is the text after the icon.
COMMAND runs on a click, and an item whose COMMAND is not defined is left
out.  TOOLTIP is a string, or a function called on each redraw that
returns one.  ICON is an SVG fragment on a 24x24 grid, drawn with a
1.5 stroke and no fill, or a variable that holds one."
  :type '(repeat (list symbol string function
                       (choice string function)
                       (choice string variable))))

(defcustom quiet-paper-action-row-status-function nil
  "Function called with an item's KEY, or nil.
A string it returns is shown after that item's label: a count on a
queue that needs action, or a dot on something that failed.  Call
`quiet-paper-action-row-refresh' when that status changes."
  :type '(choice (const :tag "None" nil) function))

(defvar quiet-paper-action-row--icons (make-hash-table :test 'equal)
  "Icon images by (FRAGMENT . COLOUR), cleared on every redraw.")

(defun quiet-paper-action-row--icon (fragment colour)
  "A 20px image of SVG FRAGMENT stroked in COLOUR, cached."
  (or (gethash (cons fragment colour) quiet-paper-action-row--icons)
      (puthash (cons fragment colour)
               (create-image
                (concat "<svg xmlns='http://www.w3.org/2000/svg' width='20' height='20'"
                        " viewBox='0 0 24 24' fill='none' stroke='" colour "'"
                        " stroke-width='1.5' stroke-linecap='round' stroke-linejoin='round'>"
                        (string-replace "currentColor" colour fragment)
                        "</svg>")
                'svg t :scale 1 :ascent 'center)
               quiet-paper-action-row--icons)))

(defun quiet-paper-action-row--ink ()
  "The colour the icons are drawn in: the muted grey, else the ink.
On a text terminal the face colours are \"unspecified-fg\", which librsvg
cannot parse, so fall back to an ink that reads on either ground."
  (let ((muted (face-attribute 'shadow :foreground nil t))
        (ink (face-attribute 'default :foreground nil t)))
    (cond ((and (stringp muted) (color-defined-p muted)) muted)
          ((and (stringp ink) (color-defined-p ink)) ink)
          (t "#3a3a3a"))))

(defun quiet-paper-action-row--space (pixels)
  "A space PIXELS wide."
  (propertize " " 'display `(space :width (,pixels))))

(defun quiet-paper-action-row-format ()
  "The action row for `tab-bar-format': one item per action."
  (let ((colour (quiet-paper-action-row--ink)) items)
    (pcase-dolist (`(,key ,label ,command ,help ,icon) quiet-paper-action-row-items)
      (when (fboundp command)
        (let* ((help (if (functionp help) (funcall help) help))
               (fragment (if (symbolp icon) (symbol-value icon) icon))
               (status (and quiet-paper-action-row-status-function
                            (funcall quiet-paper-action-row-status-function key)))
               (name (concat (quiet-paper-action-row--space 8)
                             (propertize " " 'display (quiet-paper-action-row--icon fragment colour))
                             (quiet-paper-action-row--space 6)
                             label
                             (if status (concat " " status) "")
                             (quiet-paper-action-row--space 8))))
          (push `(,key menu-item ,name ,command :help ,help) items))))
    ;; A leading space, so the first icon starts on the content's 16px edge.
    (cons `(lead menu-item ,(quiet-paper-action-row--space 8) ignore)
          (nreverse items))))

(defun quiet-paper-action-row--face ()
  "Put the tab bar on the ground, labels muted, with padding of its own."
  (let ((ground (face-attribute 'default :background nil t))
        (muted (face-attribute 'shadow :foreground nil t)))
    (when (and (stringp ground) (color-defined-p ground))
      (set-face-attribute 'tab-bar nil :background ground
                          :foreground (if (and (stringp muted) (color-defined-p muted))
                                          muted 'unspecified)
                          :box `(:line-width 6 :color ,ground) :inherit 'unspecified))))

(defun quiet-paper-action-row-refresh (&rest _)
  "Draw the action row again, in the current theme's colours.
It takes and ignores the arguments of `enable-theme-functions' and
`after-make-frame-functions', so it can sit on either hook."
  (interactive)
  (when quiet-paper-action-row-mode
    (clrhash quiet-paper-action-row--icons)
    (quiet-paper-action-row--face)
    (setq tab-bar-format '(quiet-paper-action-row-format))
    (force-mode-line-update t)))

(defvar quiet-paper-action-row--saved nil
  "The tab bar and tool bar settings from before the mode came on.")

(defconst quiet-paper-action-row--variables
  '(tab-bar-format tab-bar-show tab-bar-close-button-show tab-bar-auto-width)
  "The tab bar options the mode sets, and puts back when it goes off.")

;;;###autoload
(define-minor-mode quiet-paper-action-row-mode
  "Toggle a flat row of one-click actions on the tab bar.
It takes the place of the tool bar, which it turns off.  The items are
`quiet-paper-action-row-items'."
  :global t
  :group 'quiet-paper-action-row
  (if quiet-paper-action-row-mode
      (progn
        (setq quiet-paper-action-row--saved
              (append (mapcar (lambda (var) (cons var (symbol-value var)))
                              quiet-paper-action-row--variables)
                      `((tab-bar-mode . ,(bound-and-true-p tab-bar-mode))
                        (tool-bar-mode . ,(bound-and-true-p tool-bar-mode)))))
        (setq tab-bar-show t
              tab-bar-close-button-show nil
              tab-bar-auto-width nil)
        (tool-bar-mode -1)
        (quiet-paper-action-row-refresh)
        (tab-bar-mode 1)
        ;; Late, after `spacious-padding', which also sets the tab bar face.
        (add-hook 'enable-theme-functions #'quiet-paper-action-row-refresh 90)
        (add-hook 'after-make-frame-functions #'quiet-paper-action-row-refresh))
    (remove-hook 'enable-theme-functions #'quiet-paper-action-row-refresh)
    (remove-hook 'after-make-frame-functions #'quiet-paper-action-row-refresh)
    (dolist (var quiet-paper-action-row--variables)
      (when-let* ((saved (assq var quiet-paper-action-row--saved)))
        (set var (cdr saved))))
    (dolist (frame (frame-list)) (face-spec-recalc 'tab-bar frame))
    (tab-bar-mode (if (alist-get 'tab-bar-mode quiet-paper-action-row--saved) 1 -1))
    (when (alist-get 'tool-bar-mode quiet-paper-action-row--saved) (tool-bar-mode 1))
    (setq quiet-paper-action-row--saved nil)
    (force-mode-line-update t)))

(provide 'quiet-paper-action-row)
;;; quiet-paper-action-row.el ends here
