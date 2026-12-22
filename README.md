# Quiet Paper

Quiet Paper is a layer over the [Modus Flexoki](https://github.com/dpassen/modus-flexoki) light theme for GNU Emacs. It makes a frame calm enough to work in all day: one paper ground, one ink, two greys and one blue accent. Colour stays on the things that need action, such as a failing check or an overdue task.

You install it beside the theme and turn on one mode. This README covers the install, the configuration behind the screenshots, the optional action row and the options.

![An Org document in Quiet Paper: a serif body at a reading measure, headings in the ink, a ruled table in the mono](screenshots/org.png)

## What it does

Quiet Paper changes two things.

1. It tunes the theme's palette. Every word reaches a contrast of 4.5:1 on its background. Headings are in the ink, completion matches are one hue, and the two greys read apart.
2. It gives the packages around the theme the same few colours. These are popups (tooltips, Corfu, lsp-ui), the Doom mode line, Marginalia, Dired with Nerd Icons, Org prose and org-modern, the agenda, Magit and mu4e.

Each face is set only after its package loads, and again after every theme load. A package that you do not use is left alone.

The faces take their colours from Modus role names, for example `fg-main` for the ink and `bg-dim` for the surface tone. They therefore also work over the plain `modus-operandi` theme. Only the palette changes are Flexoki colours.

## Requirements

- Emacs 30 or later. The install below uses the `:vc` keyword of `use-package`, which Emacs 30 added.
- Modus 5. Emacs 30 ships Modus 4. When `package.el` installs Quiet Paper, it fetches Modus 5 from GNU ELPA.
- Modus Flexoki. It is not in a package archive, so `use-package` gets it from GitHub.
- Two fonts. The screenshots use Menlo for the mono and Palatino for prose. Both ship with macOS. On Linux, use a mono of your choice and TeX Gyre Pagella for prose.
- For icons, the Symbols Nerd Font. Run `M-x nerd-icons-install-fonts` once after you install `nerd-icons`.

## Install

Put this in your `init.el`:

```elisp
(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(package-initialize)

(use-package modus-flexoki
  :ensure t
  :vc (:url "https://github.com/dpassen/modus-flexoki" :rev :newest))

(use-package quiet-paper
  :ensure t
  :vc (:url "https://github.com/jamescoleuk/quiet-paper" :rev :newest)
  :custom
  (quiet-paper-prose-family "Palatino")
  (quiet-paper-mono-family "Menlo")
  (quiet-paper-mono-height 140)
  :config
  (quiet-paper-mode 1)
  (load-theme 'modus-flexoki-light t))
```

Then restart Emacs. The first start downloads the packages.

The order of `quiet-paper-mode` and `load-theme` does not matter. If the theme is already on, the mode loads it again with the new palette.

## The configuration behind the screenshots

[`examples/init.el`](examples/init.el) is the init file that made the screenshots, tested in a clean profile. It sets these things:

- the fonts and the frame padding (`spacious-padding`)
- the mode line (`doom-modeline`)
- completion (Vertico, Orderless, Marginalia, Corfu)
- Dired with Nerd Icons
- Org with org-modern, mixed-pitch and Olivetti
- Magit

Quiet Paper sets faces only. The configuration of other packages stays in your own init file, where you can see and change each part. Copy one block at a time and restart Emacs to see what it does.

## The action row

The action row is a flat row of one-click actions at the top of the frame. It takes the place of the tool bar. On macOS, the tool bar of Emacs has a round button behind every icon and is about 70 pixels tall. Emacs draws the action row itself, so the row follows the theme.

![The action row above a completion list: grey outline icons with muted labels, the selected candidate in a neutral fill, matches in blue](screenshots/completion.png)

To turn it on, add this after `(quiet-paper-mode 1)`:

```elisp
(quiet-paper-action-row-mode 1)
```

The default items are Files, Buffers, Project, Agenda, Git and Terminal. An item whose command is not installed, for example Git without Magit, does not show.

To change the items, set `quiet-paper-action-row-items`. Each item is a list of a key, a label, a command, a tooltip and an icon:

```elisp
(setq quiet-paper-action-row-items
      '((files "Files" find-file "Open a file" quiet-paper-action-row-icon-file)
        (mail "Mail" mu4e "Read mail"
              "<rect x='3' y='5.5' width='18' height='13' rx='2'/><path d='M3.6 7.2l8.4 6 8.4-6'/>")))
```

An icon is an SVG fragment on a 24 by 24 grid, drawn with a 1.5 stroke and no fill. Write `currentColor` where a fragment needs the icon colour as a fill.

A tooltip can also be a function that returns a string. To show a count or a dot after a label, set `quiet-paper-action-row-status-function` to a function that takes an item's key. When that status changes, call `quiet-paper-action-row-refresh`.

For a native Mac toolbar in place of the row, see [Emacs Widgets](https://github.com/jamescoleuk/emacs-widgets). Turn on only one of the two.

## Your own changes

Your own palette overrides and heading styles win over the ones in Quiet Paper. Set them in the usual Modus options, before or after the mode comes on:

```elisp
(setq modus-flexoki-light-palette-overrides '((cursor "#AF3029")))
(setq modus-themes-headings '((1 . (variable-pitch bold 1.4))))
```

Quiet Paper keeps your entries and adds its own for every colour name or heading level that you did not set.

## Options

| Option | Default | What it does |
| --- | --- | --- |
| `quiet-paper-flexoki-light-overrides` | the tuned palette | Colour changes merged into `modus-flexoki-light-palette-overrides`. |
| `quiet-paper-headings` | title 1.5, level 1 at 1.3, the rest 1.0 | Heading styles merged into `modus-themes-headings`. |
| `quiet-paper-prose-family` | nil | Font family of the `variable-pitch` face. Nil leaves it alone. |
| `quiet-paper-prose-height` | 1.3 | Height of `variable-pitch` relative to the default face. |
| `quiet-paper-mono-family` | nil | Font family of the `fixed-pitch` face. |
| `quiet-paper-mono-height` | nil | Height of `fixed-pitch` in tenths of a point, for example 140. |
| `quiet-paper-action-row-items` | six items | The actions on the action row. |
| `quiet-paper-action-row-status-function` | nil | Text after a label, such as a count. |

## Commands

| Command | What it does |
| --- | --- |
| `quiet-paper-mode` | Turns the look on or off. Off puts the palette and the faces back. |
| `quiet-paper-apply` | Sets the faces again from the current palette. |
| `quiet-paper-action-row-mode` | Turns the action row on or off. Off puts the tab bar and tool bar back. |
| `quiet-paper-action-row-refresh` | Draws the action row again. |

## More screenshots

Dired with one grey icon set, names in the ink and compiled files muted:

![Dired listing Org's source files](screenshots/dired.png)

Magit with headings in the ink, the current branch in the accent and hashes muted:

![Magit status of a repository with recent commits](screenshots/magit.png)

## A skill for Claude Code

The repo includes a skill for Claude Code in `claude/skills/emacs-aesthetic`. A skill is a set of instructions that Claude loads for one kind of task. With this one, Claude styles each package you add in the same look, and it explains each line it adds. Its inspector measures your running Emacs and photographs the frame.

To install the skill, link it into your skills folder:

```bash
ln -s ~/.emacs.d/elpa/quiet-paper/claude/skills/emacs-aesthetic ~/.claude/skills/emacs-aesthetic
```

The path is for a `:vc` install, which puts Quiet Paper in a `quiet-paper` folder inside `package-user-dir`. Because it is a link, the skill updates with the package.

The inspector talks to Emacs through its server. Add `(server-start)` to your init file, or run `M-x server-start` once per session. The screenshot works on macOS only, and it needs Screen Recording permission for your terminal app.

## Tests

The tests run in a clean profile with `package.el` only. They download Modus and Modus Flexoki the first time:

```bash
bash test/run.sh
```

## Credits

- [Modus themes](https://protesilaos.com/emacs/modus-themes) by Protesilaos Stavrou.
- [Modus Flexoki](https://github.com/dpassen/modus-flexoki) by Derek Passen.
- [Flexoki](https://stephango.com/flexoki), the palette, by Steph Ango.

## Licence

GPL-3.0 or later. See [LICENSE](LICENSE).
