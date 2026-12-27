# Rule editor: Escape closes only the editor (fix card)
Fix: Escape in the editor closed the settings window behind it too
Found by: release review of v2.1.77, 2026-12-27 (B236); in v2.1.76 too, since 57f43d4c
Code: UI/RuleEditor.lua: OnKeyDown, OnShow, OnHide
Clients: both (reported from the code, Forever)
Base: 1c419994

## Before / after
- Before: with no box typed in, Escape went to the game, which closed its settings window and the editor with it.
- After: out of fights the editor takes Escape and closes alone. Every other key goes on to the game. In a fight, as before: the game locks keys there.

## Who relies on the old behavior
- Players: none.
- Other features: the same way as Style/ColorPalette.lua's picker and Skin.lua's gamepad menu.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
Escape or another key; opened, and pressed, in a fight or not; the first opening or one after an Escape. The matrix also says if the keyboard is asked for anything in a fight (it never is).
Test: Tools/offline/ruleescapematrix.lua forever
Test: Tools/offline/ruleescapematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| rule-escape | key=ESCAPE opened=peace pressed=peace | editor=up game=gets it | editor=closed game=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a key handler only while the editor's open. Not proven offline: the real keyboard, and the editor popped out of the settings; the same calls work in the two windows named above.
