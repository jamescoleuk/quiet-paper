#!/usr/bin/env bash
# Run the tests in a clean profile: package.el only, no init file of yours.
#
#   bash test/run.sh            # a new temporary profile each time
#   QP_PROFILE=DIR bash test/run.sh   # reuse DIR, to skip the downloads
#
# The profile gets modus-themes from GNU ELPA and modus-flexoki from
# GitHub, the same way the README installs them.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
profile="${QP_PROFILE:-$(mktemp -d)}"

emacs --batch --init-directory "$profile" \
  --eval "(progn
  (require 'package)
  (setq package-user-dir (expand-file-name \"elpa\" \"$profile\"))
  (package-initialize)
  (unless (package-installed-p 'modus-themes '(5 0 0))
    (package-refresh-contents)
    (package-install (cadr (assq 'modus-themes package-archive-contents))))
  (unless (package-installed-p 'modus-flexoki)
    (package-vc-install \"https://github.com/dpassen/modus-flexoki\")))" 2>&1 | grep -v '^Loading\|^Contacting\|^Package refresh' || true

# Loading after the packages it styles runs their after-load callbacks at once.
emacs --batch --init-directory "$profile" \
  --eval "(progn
  (require 'package)
  (setq package-user-dir (expand-file-name \"elpa\" \"$profile\"))
  (package-initialize)
  (require 'dired) (require 'org) (require 'shr))" \
  -L "$repo" --eval "(require 'quiet-paper)" --eval '(message "Loads after dired, org and shr: ok")'

emacs --batch --init-directory "$profile" \
  --eval "(progn
  (require 'package)
  (setq package-user-dir (expand-file-name \"elpa\" \"$profile\"))
  (package-initialize))" \
  -L "$repo" -l "$repo/test/quiet-paper-test.el" -f ert-run-tests-batch-and-exit
