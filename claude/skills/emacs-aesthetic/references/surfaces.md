# Surfaces

This file gives one section per surface. Each section gives the surface's question, its blueprint and the options that carry it. "Quiet Paper sets" lists what the package already does, so you build only the rest.

The `examples/init.el` file of Quiet Paper holds a tested set of these options. It is in the package folder, which `(file-name-directory (locate-library "quiet-paper"))` returns.

## Contents

1. The frame and its chrome
2. The mode line
3. The action row and the tab bar
4. The minibuffer: Vertico, Marginalia, Consult, Orderless
5. Corfu and other popups
6. Org prose: Olivetti, org-modern, mixed-pitch
7. The agenda
8. Dired
9. Magit
10. mu4e
11. Code buffers

## 1. The frame and its chrome

Question: which window is active, and where does one window end?

- The chrome is the ground. `fringe`, `internal-border`, `window-divider`, `vertical-border` and the scroll bar track take the `default` background.
- A divider is a gap of 16 to 30px, not a line.
- The margins are equal: the same fringe width on both sides, the same border all round.
- Brightness tells the active window. Its mode line is one tone step up, with ink text. An inactive mode line sits on the ground, in muted text.
- The cursor is the accent. The region is a pale tint of the accent, with the ink unchanged.
- Line numbers are muted, with the current line in ink.

Options: `spacious-padding-widths`, the divider widths in `default-frame-alist`, and the palette roles `bg-region`, `cursor`, `bg-hl-line` and `fringe`.

## 2. The mode line

Question: which buffer is this, did it change, and is anything wrong?

- The mode line is a noun, not a dashboard. The buffer name is in ink. The major mode and the position are muted.
- Cut each segment that answers no question the user asks every day.
- One hue at most, on a state that needs action: errors in red, a failing process.
- Icons are grey and from one set (`nerd-icons`), or there are no icons.
- The mode line is the body size or one step smaller.

Quiet Paper sets: the `doom-modeline` bar in the mode line's own ground, and project and branch names muted.

Options: the `doom-modeline-*` toggles. The example init file turns off encoding, the position bar, the percentage and the colour icons.

## 3. The action row and the tab bar

- The tool bar stays off. `quiet-paper-action-row-mode` draws a flat row of actions on the tab bar: 20px grey outline icons and muted labels, on the ground.
- Colour on the row goes only after a label, on a queue that needs action: an unread count or a failure dot. `quiet-paper-action-row-status-function` supplies that text.
- New items go in `quiet-paper-action-row-items`. An icon is an SVG fragment on a 24 by 24 grid, with a 1.5 stroke and no fill.
- The inspector does not read the tab bar. Judge it in the screenshot.
- Tabs, in place of the row: the current tab in the raised fill with ink text, the others muted, no box.

## 4. The minibuffer: Vertico, Marginalia, Consult, Orderless

Question: which candidate matches what I typed, and which one is selected?

- The prompt is muted and the typed text is in ink. The prompt is a label, and the input is data.
- Candidates are in ink, one per row. Row pitch is 1.4 to 2 times the line height (`line-spacing` 0.3 in the minibuffer).
- Show 10 to 15 rows (`vertico-count`), with `vertico-resize` off so the frame does not jump.
- The selected candidate is the raised fill across the full row. It is never the accent and never bold.
- Matches are the accent: every `orderless-match-face-*` in the same colour.
- Marginalia annotations are muted, at the size of the candidate, on one right edge (`marginalia-align` set to `right`).
- Group titles are muted labels with no rule under them.
- Nothing floats: no posframe and no border.

Quiet Paper sets: one match colour, the muted prompt, and every Marginalia face muted.

Options: `vertico-count`, `vertico-resize`, `marginalia-align` and `marginalia-field-width`.

## 5. Corfu and other popups

A popup floats, so it is the one place for a 1px border.

- `corfu-default` is on the surface tone. `corfu-current` is the raised fill. `corfu-border` is the Modus `border` colour.
- Candidates are in ink, annotations are muted, and `kind-icon` glyphs are one grey set.
- `corfu-popupinfo`, `lsp-ui-doc` and tooltips share `quiet-paper-popup`: the surface tone at the body size.

Quiet Paper sets: all of these faces. Set `kind-icon-default-face` to `quiet-paper-popup`. Set `use-system-tooltips` to nil, so Emacs draws tooltips in the theme.

## 6. Org prose: Olivetti, org-modern, mixed-pitch

Question: where am I in the document, and what is a heading?

- The measure is 66 to 72 characters of the serif. With prose at 1.3 times the mono, `olivetti-body-width` 62 gives that measure.
- The leading is 0.3: set `line-spacing` in `org-mode-hook`.
- There are three sizes: the body, the headings and the title. `quiet-paper-headings` sets the title at 1.5 and level 1 at 1.3. The other levels stay at the body size.
- Every heading level is in the ink. The accent goes on links or on NEXT, not on both. Done items are muted.
- The org-modern stars are one neutral glyph set. A TODO label is a pale pill with dark text. Tags are neutral grey.
- Blocks are on the surface tone, edge to edge, with no fringe line (`org-modern-block-fringe` nil).
- Metadata is muted: `org-meta-line`, drawers, properties and dates. Set `org-hide-emphasis-markers` to t.
- Tables stay in the mono with their rules. `mixed-pitch-fixed-pitch-faces` keeps tables, code and dates in the mono.
- Inline code and verbatim are in the mono on the surface tone, with no colour.

Quiet Paper sets: heading colours and sizes, metadata, inline code, the org-modern TODO and priority labels, and the breadcrumb.

Options: `olivetti-body-width`, `org-modern-star`, `org-modern-replace-stars`, `org-modern-block-fringe` and `mixed-pitch-set-height`.

## 7. The agenda

Question: what is on today, and what is overdue?

- Date lines are section headings in the ink. Today's date is the accent.
- Rows have a pitch of 1.4 to 2: set `line-spacing` 0.3 in `org-agenda-mode-hook`.
- The time column has a fixed width and is right-aligned. The category column has a fixed width (`%-12c` in `org-agenda-prefix-format`).
- Tags are muted on one right edge. A negative `org-agenda-tags-column` gives that edge.
- Overdue items and items due today are red, on the item only. Scheduled items are in ink. Done items are muted.
- The time grid is faint. The current time is the one accent line.
- `hl-line-mode` is on, in the raised fill.

Quiet Paper sets: the date, item, overdue, grid and current-time faces.

## 8. Dired

Question: which file, how big, how old?

- The name is the identity column: the widest, in ink. Directories are bold, in the same ink.
- Sizes are right-aligned (`-h` in `dired-listing-switches`). Dates are muted. `dired-hide-details-mode` hides permissions.
- Icons are one grey set. Plain directories have no colour face, so give the `nerd-icons-dired` icon functions the `shadow` face. The example init file shows how.
- The file at point is the raised fill (`hl-line-mode`). Marks are the accent.

Quiet Paper sets: the diredfl and Dired faces, and every nerd-icons colour face muted.

## 9. Magit

Question: what is unstaged, what is staged, and what will this commit do?

- Section headings are in ink. The selected section is the raised fill.
- Added and removed lines are pale status pairs, at 4.5:1 both ways.
- Hunk headers are muted, in the mono, on the surface tone.
- The current branch is the accent. Other refs, hashes, authors and dates are muted.
- The log graph has no colour.

Quiet Paper sets: headings, hunk headers, branches, hashes, and darker diff text in the palette.

## 10. mu4e

Question: who wrote, about what, and is it read?

- The columns are the date (ISO, right-aligned), the flags, the sender (22 to 28 characters) and the subject (the widest). Set them in `mu4e-headers-fields`.
- Unread mail is in ink and bold. Read mail is in ink at the normal weight, not in grey, because grey reads as disabled.
- Only the accent marks flagged mail.
- In the message view, header labels are muted and values are in ink. Quotes are muted.
- The body is in the prose face at a reading measure: `shr-max-width` 72 and `shr-use-colors` nil.

Quiet Paper sets: the header faces, the `mu4e-column-faces` faces and the message view faces.

## 11. Code buffers

Syntax keeps the theme's hues. These rules hold around the code:

- `hl-line` is the raised fill. The current `isearch` match is the accent.
- Comments and doc strings reach 4.5:1. The Quiet Paper palette sets both.
- Line numbers are muted, with the current one in ink.
- Flymake marks use only the status colours.
- Indent guides and whitespace marks are faint, or off.
- Extra hues stay off, for example `rainbow-delimiters`.
