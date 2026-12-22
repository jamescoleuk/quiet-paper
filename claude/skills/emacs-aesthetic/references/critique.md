# Critique

A pass from `inspect.sh` means only that it measured nothing banned or broken. It says nothing about whether the surface is good. This file is how you find out.

Judge `frame.png`, never the init file. You wrote the code, so you will read your intent into it. The picture shows only what is there.

## Contents

1. How to look
2. The score
3. Caps
4. Writing the critique
5. What to fix first
6. When to stop

## 1. How to look

Open `frame.png` with the Read tool. Make each pass on its own.

1. One second, then five. Glance and look away. What did you see? There must be one answer: the candidate list, today's items, the diff. If the answer is "an Emacs", nothing leads. Then look for five seconds as a stranger. Can you name the buffer, see what is selected and see what needs doing?
2. Squint. Blur the picture until text becomes grey bars. The frame must reduce to the ground, two or three masses of text and one or two marks of colour. Many small coloured words mean hue is on the chrome or on every row.
3. Colour share. Name the shares of the ground, the ink, the muted greys, the accent and status colour. Count the hues in each window. More than four in a window that is not code is the problem. So is the accent in more than two kinds of place.
4. Edges. Follow the left edge of every block of text down each window. Each window has one edge, with an indent only where the content is nested. Then follow the right edge of the figures: sizes, dates and annotations end on one line.
5. Chrome. Are the dividers gaps or lines? Do the fringes and borders match the ground? Is the mode line a flat band, or does a box surround it? Does brightness alone tell the active window? Does the action row carry colour anywhere but after a label?
6. Type. Is the heading visibly larger than the body, and under 1.5 times it? Can you count more than five sizes? Is anything bold that is not the one thing that needs it? Are the annotations and the mode line easy to read, at 11px or more?
7. Rows. In a list, is the selected row a neutral fill across the full width? Is the identity column the widest and in ink, with the secondary columns muted on one right edge? Is a column coloured only because it is that column?
8. Sameness and substance. Does the surface look like every stock Modus screenshot, or like this user's setup: the serif prose, the gaps between windows, the action row? Restraint that reads as unfinished, with grey everywhere and one thin column, is a hole, not a rest.
9. Collisions. Does a popup cover the thing it annotates? Does the Marginalia column collide with long candidates? Does a two-line row touch the next row? Is anything cut off at the frame edge?

## 2. The score

Score four criteria from 1 to 10. The weights are design 40%, usability 30%, creativity 20% and content 10%. Creativity means the frame's own face: does it look like this setup and no one else's?

| Criterion | 9 to 10 | 7 | 6 or less |
| --- | --- | --- | --- |
| Design | Every window holds as a composed sheet, and nothing can go. | Clean, with a clear system and little tension. | Tidy but anonymous, or speckled colour, accidental sizes, lines and boxes. |
| Usability | You know the buffer, the selection and the next action without reading. Text is easy at arm's length. | It works, with one real problem: a grey under the floor or a cramped list. | You hunt. |
| Creativity | A face only this setup has, carried through every surface. | A tasteful Modus. | Defaults. |
| Content | The surface shows exactly what its question needs, at full density. | One segment or column that answers nothing. | Many segments that answer nothing, or information hidden to look clean. |

The overall score is `0.4 × design + 0.3 × usability + 0.2 × creativity + 0.1 × content`. An honest 8.5 is rare.

## 3. Caps

These caps override the arithmetic.

| Seen in the screenshot | Cap |
| --- | --- |
| Any `FAIL` still in the inspector's report | Overall 6.0 at most. |
| A third font family, or a divider drawn as a line | Overall 6.5 at most. |
| A boxed mode line, a coloured bar on it, or match faces in several colours | Overall 6.5 at most. |
| The selected row or the current candidate shown as a hue, not a fill | Usability 7 at most. |
| Any text under 4.5:1 on its ground, or under 11px | Usability 6 at most. |
| Headings coloured by level in prose, or icons coloured by type in a list | Design 6.5 at most. |
| A surface that nobody can name from the screenshot: no buffer name, no date line, no title | Usability 6 at most. |
| Grey where ink belongs: read mail, body text, candidates | Design 6.5 at most. |
| A popup over what it annotates, or one column over another | Usability 5 at most. |

## 4. Writing the critique

Write each round in this shape, so that you can compare rounds:

```
ROUND n: <surface>
Seen in one second: ...
Question answered by: ...
Hues seen (per window): ...
Edges: ...
Scores: design _ · usability _ · creativity _ · content _ → overall _._
Caps applied: ...
Top three problems (most visible first), each with where it shows in frame.png and the fix:
1. ...
2. ...
3. ...
```

Name each problem as a designer names it to a colleague. "The Marginalia column starts 12 characters left of the longest candidate, and the doc strings overlap it" is a finding. "The inactive mode line is darker than the active one" is a finding. A vague wish for a cleaner look is not a finding.

## 5. What to fix first

1. Hues on the chrome: dividers, the mode line, icons, headings by level. Nothing else reads until these are neutral.
2. Hierarchy: the one thing the surface's question asks for is the most visible thing. Everything else steps back to muted.
3. Edges and rows: one left edge, one right edge for figures, and the selected row as a fill.
4. Type: the families, the count of sizes, the heading step and the greys at the floor.
5. States: the cursor, the region, matches and popups.
6. Detail: pitch, padding, glyphs and truncation.

When you remove something and leave a gap, give the space to the remaining content or to the ground. Set the content larger or with more room. An ornament in the gap adds noise.

## 6. When to stop

Do three rounds at most: critique, fix the top three, inspect and look again. When a round finds nothing that a stranger notices, stop. If round three still scores under 7.5, say so in the report and list the remaining problems. Report the score as it is.
