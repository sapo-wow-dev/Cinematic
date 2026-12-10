# Settings list: other addons' lines keep their own color (fix card)
Fix: GuideTint set every line of the game's settings list to its font's color, Blizzard's and other addons' too, so a color another addon gave its line was lost
Found by: audit 2026-12-09 (checkup, 10514891)
Code: Options.lua: menu.GuideTint
Clients: both
Base: 6c3a3ed1

## Before / after
- Before: with Cinematic's list painted, a line of another addon (or Blizzard's) that had a color of its own went back to its font's color at each hover, pick or reuse.
- After: only Cinematic's lines are colored (gold on the path to the page shown, else their font's). A line not ours is left as it is, unless its pooled button still holds a color Cinematic set: that one goes back to its font's color (Forever's font set keeps the old color).

## Who relies on the old behavior
(`python -I Tools/audit.py refs GuideTint cineTinted cineLastGold`.)
- Players: none saved.
- Other features: PaintGuides (every line) and the UpdateStateInternal / OnEnter hooks call it; ours unchanged.
- Other addons: their own lines in the shared list: now untouched.
- Tests that encode it: Tools/offline/listguides.lua (another addon's line in Interface's old button: no gold, no cineTinted; gold only on the lit path, both font ways): kept.

## States (the matrix)
The line the button shows now (ours on the path, ours off it, another addon's) x what it showed before (the same three, the other addon with its own red) x the game's font set setting the color or keeping it.
Test: Tools/offline/guidetintmatrix.lua forever
Test: Tools/offline/guidetintmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| guide-tint-others | now=other before=othercustom font=keeps | white | red |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the settings list's labels only. A button that held our color and goes to another addon's line still gets its font's color (pinned, both font ways). Not proven in game: a real addon line with its own color (none known; the stand-in models one).
