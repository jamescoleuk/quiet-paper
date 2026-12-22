#!/usr/bin/env bash
# inspect.sh — measure the running GUI Emacs against the emacs-aesthetic rules and photograph it.
#
#   bash inspect.sh [--socket NAME] [--stage SURFACE [ARG]] [--out DIR] [--no-shot] [--keep]
#
#   --socket NAME   emacsclient server socket; default "server" (the GUI Emacs). The "cli" daemon
#                   has no GUI frame: a report against it makes one.
#   --stage S [A]   open a surface first: none (default) | vertico [typed text] | agenda |
#                   org [FILE] | file PATH | dired [DIR] | magit [DIR] | mu4e [query] | corfu | scratch
#   --out DIR       where report.txt and frame.png go; default $TMPDIR/emacs-aesthetic/<stamp>
#   --no-shot       skip the screenshot
#   --keep          leave the staged surface open
#   --region        photograph the screen region instead of the window (needed for child frames)
#
# Exit 0 when the report has no FAIL, 1 when it has one, 2 when Emacs was not reachable.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
socket="server"; stage="none"; stage_arg=""; out=""; shot=1; keep=0; region=0

while [ $# -gt 0 ]; do
  case "$1" in
    --socket) socket="$2"; shift 2 ;;
    --stage) stage="$2"; shift 2
             if [ $# -gt 0 ] && [[ "$1" != --* ]]; then stage_arg="$1"; shift; fi ;;
    --out) out="$2"; shift 2 ;;
    --no-shot) shot=0; shift ;;
    --keep) keep=1; shift ;;
    --region) region=1; shift ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
done

out="${out:-${TMPDIR:-/tmp}/emacs-aesthetic/$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"

ec() { emacsclient -s "$socket" --eval "$1" 2>&1; }

if ! ec 't' >/dev/null 2>&1; then
  echo "No Emacs answers on socket '$socket'. The GUI Emacs runs 'server'; the daemon runs 'cli'." >&2
  exit 2
fi

elisp_str() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }

load="$(ec "(progn (load \"$(elisp_str "$here/inspect.el")\" nil t) t)")"
case "$load" in *ERROR*) echo "$load" >&2; exit 2 ;; esac

if [ "$stage" != "none" ]; then
  r="$(ec "(emacs-aesthetic-stage \"$(elisp_str "$stage")\" $( [ -n "$stage_arg" ] && printf '"%s"' "$(elisp_str "$stage_arg")" || printf 'nil'))")"
  case "$r" in *ERROR*) echo "$r" >&2; exit 2 ;; esac
  if [ "$stage" = mu4e ]; then sleep 6; else sleep 1.5; fi
  if [ "$stage" = mu4e ]; then ec '(let ((b (get-buffer "*mu4e-headers*"))) (when b (set-window-buffer (frame-selected-window (emacs-aesthetic--frame)) b) (with-selected-window (frame-selected-window (emacs-aesthetic--frame)) (delete-other-windows) (goto-char (point-min)))))' >/dev/null; fi
fi

r="$(ec "(emacs-aesthetic-report \"$(elisp_str "$out/report.txt")\")")"
case "$r" in *ERROR*) echo "$r" >&2; exit 2 ;; esac

if [ "$shot" = 1 ]; then
  rect="$(ec '(emacs-aesthetic-frame-rect)' | tr -d '"')"
  sleep 0.4
  # Photograph the Emacs window by its id, so another app in front does not end up in the picture;
  # fall back to the screen region when the id cannot be found.
  wid="$(swift "$here/windowid.swift" Emacs 2>/dev/null || true)"
  # Child frames (Corfu, posframes) are separate windows: a capture by id leaves them out.
  if [ "$region" = 1 ] || [ "$stage" = corfu ]; then wid=""; fi
  # A capture by id sometimes comes back as a thumbnail (a frame mid-resize, or on another
  # display); anything under 400px wide is not the frame, so fall back to the region.
  if [ -n "$wid" ] && screencapture -x -o -l "$wid" "$out/frame.png" 2>/dev/null \
     && [ "$(sips -g pixelWidth "$out/frame.png" 2>/dev/null | awk '/pixelWidth/ {print $2}')" -ge 400 ]; then
    echo "frame.png: $out/frame.png (window $wid)"
  elif screencapture -x -R "$rect" "$out/frame.png" 2>/dev/null; then
    echo "frame.png: $out/frame.png (region $rect; the window id was not found, so check it is the Emacs frame)"
  else
    echo "screencapture failed (Screen Recording permission for the terminal app?)" >&2
  fi
fi

if [ "$keep" = 0 ]; then ec '(emacs-aesthetic-unstage)' >/dev/null; fi

cat "$out/report.txt"
echo "report.txt: $out/report.txt"
grep -q '^RESULT: 0 FAIL' "$out/report.txt"
