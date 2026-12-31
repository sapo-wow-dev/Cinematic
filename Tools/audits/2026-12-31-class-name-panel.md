# Class themes: the color behind a creature's name goes with it (fix card)
Fix: with the target's or focus's Name row hidden, the name's colored panel stayed, empty
Found by: release review (v2.1.83's, 2026-12-31)
Code: Style/Class/ClassFrames.lua: Parts, Paneled
Clients: both
Base: 1d4309b4

## Before / after
- Before: Name hidden: the panel in the creature's side color stayed with nothing on it, on the target, the focus and the target's target; a dragon frame's strip too. Name background hidden: it stayed too.
- After: it goes with the name, by the Name background row, and with the art as before: as the game's own strip does.

## Who relies on the old behavior
- Players: who hid Name background with a Class theme on loses the color, as that row says. A Style theme's own override of that row goes back as Class is picked (checked, both clients).
- Other features: Dev/ThemesTwoTest.lua's "the panel goes with the frame's art" holds. LetGoClassParts and HideClassParts take a piece in several parts, as the shade and numbers were.
- Other addons: none found.
- Tests that encode it: none; class-parts-swap and class-dead-words kept.

## States (the matrix)
Whose frame (a class's, a dragon's, a target's target), the row hidden, before or after the panel is made.
Test: Tools/offline/themestwo.lua forever release
Test: Tools/offline/themestwo.lua retail release

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| class-name-panel | row=Name | name hidden, color shown, nothing held after | name hidden, color hidden, nothing held after |
| class-name-panel | on=class row=NameBack | name shown, color shown, nothing held after | name shown, color hidden, nothing held after |
| class-name-panel | on=dragon row=NameBack | name shown, color shown, nothing held after | name shown, color hidden, nothing held after |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with one of those two rows hidden. Not seen in game.
Cost: one small table a frame, once; two more lookups a pass for a worn target or focus.
