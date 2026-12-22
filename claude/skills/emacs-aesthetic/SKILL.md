---
name: emacs-aesthetic
description: >-
  Emacs aesthetic: art direction for an Emacs frame in the Quiet Paper look, Modus Flexoki with one
  ink, two greys and one accent. Its inspector measures the running Emacs and photographs the frame.
  Triggers: the user wants Emacs, a face, a font or the mode line to look better or calmer.
  A new package looks out of place. The user asks for a review of the Emacs UI. Any edit to face,
  font or theme code.
---

# Emacs aesthetic

An Emacs frame is an app screen. People work in it all day, so it must be calm and easy to read. These rules come from a study of good app screens. Colour goes on data, not on chrome (the fringes, bars and borders around the text). Surfaces are flat and differ by one tone step. Lists are rules and alignment, not colour.

The `quiet-paper` package already applies these rules to the theme and to about twenty packages. Your job is to keep each new package, face and font in the same look.

## Three fixed decisions

1. The palette is Modus Flexoki under Quiet Paper. Take every colour from the palette by its Modus role name, for example `fg-main` or `bg-dim`. Never add a hex colour that is not in the palette.
2. Code keeps the theme's syntax colours. The inspector does not count hues in code buffers.
3. Org headings are restrained: the ink at every level, three sizes at most, weight instead of colour.

## Words in this skill

| Word | Meaning |
| --- | --- |
| surface | One view as the user sees it: an Org file, the agenda, `M-x` with Vertico, a Magit status. |
| ground | The page background, `bg-main`. |
| ink | The text colour for content, `fg-main`. |
| muted | The secondary grey `fg-dim`, and the quieter grey `fg-alt`. |
| accent | The one hue for focus and selection, `blue`. |
| chrome | Everything around the text: fringes, dividers, the mode line, the tab bar. |

## Before you start

1. Make sure that a GUI Emacs answers: `emacsclient -s server --eval t`.
2. If nothing answers, ask the user to run `M-x server-start` in the GUI Emacs.
3. Find the init file with `emacsclient -s server --eval user-init-file`.
4. Read the `use-package` forms for `quiet-paper` and for the package you change.

## The run

Work on one surface at a time. Do these steps in order.

### 1. Record the before

Run the inspector on the surface. In the command, `<skill-dir>` is the folder of this file.

```bash
bash <skill-dir>/scripts/inspect.sh --stage <surface> --out "$TMPDIR/emacs-aesthetic/before/<surface>"
```

The stages are `none`, `vertico`, `agenda`, `org`, `dired`, `magit`, `mu4e`, `corfu`, `scratch` and `file PATH`. The script writes `report.txt` and `frame.png`. Read both.

On macOS, the screenshot needs Screen Recording permission for the terminal app. On other systems, add `--no-shot` and ask the user for a screenshot.

### 2. Name the surface's question

Write one line: what must the eye find first on this surface? In `M-x` it is the matching command. In the agenda it is today's first item. In Magit it is the unstaged change. The answer decides what is in ink, what is muted and where the accent goes. Then list what the surface shows that carries no information.

### 3. Map the palette onto the roles

Give each face on the surface one role before you change it. A face with no role becomes ink or muted.

| Role | Emacs faces | Rule |
| --- | --- | --- |
| ground | `default` background, `fringe`, `internal-border`, `window-divider`, `vertical-border` | One colour. Everything that frames a window is the ground. |
| surface tone | `bg-dim`: `mode-line-inactive`, `header-line`, Org blocks, `corfu-default`, `tooltip` | One tone step from the ground. |
| raised | `bg-active`: `hl-line`, the active `mode-line`, `vertico-current` | A second neutral step. |
| rule | table rules, diff rules | 1px, one faint tone from its surface, or none. |
| ink | `default` foreground | All content. |
| muted | `shadow`, comments, Marginalia, `org-meta-line`, dates and sizes in lists | At least 4.5:1 on its ground. Two greys per frame at most. |
| accent | `cursor`, `isearch`, links, completion matches, today in the agenda | The one hue for focus and selection, about 3% of the pixels. |
| status | `diff-added`, `diff-removed`, errors, overdue items, an unread count | Colour says good or bad. Done items are grey. |

### 4. Build

Make the biggest change for the least risk first. When the earlier items hold in the screenshot, go on to the next.

1. Type: two families, each with one job. One mono for code, lists and tables. One serif for prose. Five pixel sizes per frame at most.
2. Colour: the role table, then one accent for the cursor, the region, matches and links.
3. The frame: fringes, dividers and borders in the ground, and a flat mode line.
4. States: the cursor, the region, `hl-line`, `isearch`, the selected row and popups.
5. The surface's blueprint in `references/surfaces.md`.

Put each change where it belongs.

| Change | Where |
| --- | --- |
| A palette colour | An entry in `modus-flexoki-light-palette-overrides`. |
| Heading sizes | An entry in `modus-themes-headings`. |
| A package's layout: columns, counts, alignment | That package's own options, in its `use-package` form. |
| Any other face | A face function, as below. |

The user's entries in the two Modus options win over the entries of Quiet Paper. A face function sets the faces that Modus does not own. It runs after each theme load and once its package loads. Its hook depth of 95 puts it after Quiet Paper, which runs at 90.

```elisp
(defun my/PACKAGE-faces (&rest _)
  "PACKAGE faces in the Quiet Paper roles."
  (when (facep 'PACKAGE-date-face)
    (set-face-attribute 'PACKAGE-date-face nil :foreground (quiet-paper-colour 'fg-dim))))
(add-hook 'enable-theme-functions #'my/PACKAGE-faces 95)
(with-eval-after-load 'PACKAGE (my/PACKAGE-faces))
```

`quiet-paper-colour` gives the colour of a Modus role in the current theme. Use it in place of a hex value.

Set the package's options before you change its faces. Options decide the layout. Faces decide only the ink.

Apply each change to the running Emacs first, with `emacsclient -s server --eval '(progn ...)'`. After a palette change, load the theme again with `(load-theme 'modus-flexoki-light t)`. Then write the same form into the init file. Never restart the user's Emacs. If a change needs a restart to show, say so in the report.

The user is learning Emacs. Show each form you add, and say in one line what it does.

### 5. Gate

Run the inspector again with `--out "$TMPDIR/emacs-aesthetic/after/<surface>"`. Fix every `FAIL`. Defend each `WARN` to a designer in one sentence, or fix it.

The inspector measures the frame as Emacs draws it. It cannot see icons, glyphs from `display` properties or colour that only shows in a picture. Step 6 covers those.

### 6. Look

Open `frame.png` with the Read tool. Judge it with `references/critique.md`: its passes, its score and its caps, in its format. Fix the top three problems, then inspect and look again. Do three rounds at most. A problem in the screenshot is real, whatever the code says.

### 7. Report

1. Give the before and after measurements side by side: families, sizes, hues, the lowest contrast and the chrome.
2. List the forms you added or changed, each with what it does.
3. Add the critique of the last round and what still falls short.
4. Name each step you did not run, for example the screenshot on Linux.

## House rules

The inspector measures the rules marked (m).

| Rule | Instead |
| --- | --- |
| Two families at most (m). Icon fonts are a glyph set, not a family. | Figures, labels and the UI stay in the mono. |
| Five pixel sizes at most (m), nothing over 1.5 times the body. | The body, one small size (never under 11px), one heading step and the document title. |
| Every word reaches 4.5:1 on its ground (m), comments and annotations too. | Modus reaches 7:1 by design. A tint you add must hold the floor. |
| Four hues at most per window (m), code buffers excepted. | One accent, status colours for status, and the rest in ink and two greys. |
| The chrome is the ground (m). A divider is a gap, not a line. | Space between windows comes from `spacious-padding`. |
| The mode line is flat (m): no box and no coloured bar. | The active mode line is one tone step brighter than the inactive one. |
| One hue on the mode line at most (m), on a state that needs action. | The buffer name in ink, the rest muted, errors in red. |
| The selected thing is a neutral fill (m). | The raised tone. The accent marks focus, not position. |
| Matches are one hue (m). | Every `orderless-match-face-*`, `isearch` and `lazy-highlight` in the accent. |
| Headings are ink, with no colour per level. | Size and weight by level. |
| Icons are one grey set, 14 to 20px, in outline. | No colour per file type and no emoji. |
| Labels are in sentence case. | The buffer's own words. |
| A shadow or a border goes only on what floats: Corfu, tooltips, child frames. | Tone steps for everything at rest. |
| Rows are rules and alignment. | The identity column widest and in ink, figures right-aligned, dates muted. |
| Status colour says good or bad. | Overdue and failing in red, done in grey, never green on a zero. |
| No gradients and no transparency. | Flat, opaque surfaces. |

## Laws

Type:

- Sizes on a frame stay far apart. The steps 14, 16, 20 and 24 read as steps. Sizes from 14 to 18 by ones read as noise.
- A frame has three weights at most. Bold has one job: the current match, the unread row or the title.
- Leading (the space between lines) is 1.45 to 1.6 for lists and code, and 1.5 to 1.7 for prose.
- A line of prose holds 45 to 75 characters.

Colour:

- The ground covers 70 to 90% of the frame. The accent covers less than 5% of any screen.
- The two greys read apart, and both reach 4.5:1.

Space:

- A frame has one pair of equal margins: equal fringes, an equal border, Olivetti in the centre.
- The gaps between windows are larger than any gap inside one.
- Each surface has a heading that names it: the buffer name, the agenda's date line or the Org title.
- Each window has one left edge.

Lists:

- Row pitch (the height of one row) is 1.4 to 2 times the line height.
- The identity column is the widest, and it is never cut off.
- Annotations are muted and end on one right edge.

## Files

| File | Read it |
| --- | --- |
| `references/surfaces.md` | Before you build any one surface: its question, its blueprint and the options that carry it. |
| `references/critique.md` | At step 6: how to look at the screenshot, the score, the caps and the format. |
| `scripts/inspect.sh` | The gate. `inspect.sh --help` lists the stages and options. |
| `assets/sample.org` | The default document for the `org` stage. Nothing in it is private. |
