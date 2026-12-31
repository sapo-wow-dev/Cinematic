# Style: Basic opens with your theme in view (fix card)
Fix: Basic opened with its strip where it was last left, your theme out of sight
Found by: release review (v2.1.82's, 2026-12-30)
Code: Style/Class/StyleBuilder.lua: S.Use; Style/StylePage.lua: P.kit
Clients: both
Base: c30b1389

## Before / after
- Before: the strip as last left.
- After: at the theme in use, as Class's does.

## Who relies on the old behavior
- Players: a strip scrolled by hand goes back as Basic is opened again from its card.
- Other features: none.
- Other addons: none found.
- Tests that encode it: none.

## States (the matrix)
The theme's place in the strip, where the strip was left, the set before.
Test: Tools/offline/stylepage.lua forever
Test: Tools/offline/stylepage.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| basic-strip | theme=first left=last | out of sight | in view |
| basic-strip | theme=last left=first | out of sight | in view |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one page's strip.
Cost: one walk of the theme list a click on the card.
