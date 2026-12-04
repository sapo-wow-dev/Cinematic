# Resource Style: our mana bar's Mana height works with every other look the game's (fix card)
Fix: with the Personal Resource Style page on, our mana bar on and its Mana height moved, but every other look the game's, the page counted as "the game's" (LookChanged) and stood aside, so the bar stayed at 65% of the power bar's height
Found by: release review 2026-12-03 (v2.1.40); the user picked "fix findings first"
Code: Style/PersonalStyle.lua: LookChanged
Clients: retail (our mana bar is retail's)
Base: 0ab670e0

## Before / after
- Before: Mana height moved alone did nothing: the bar kept 65%.
- After: Mana height moved dresses the page (its hooks set), so the bar takes the height. Left at 65%, the page still costs what off does.

## Who relies on the old behavior
- Players: nobody chose it: the slider showed a height the bar didn't take.
- Other features: the inert-unit-styles matrix (on at the game's = no hooks) unchanged: 65% is the bar's own default, still not asked.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
Our mana bar on, its Mana height at 65% or moved, every other look the game's.
Test: Tools/offline/inertunitstylematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| mana-height | height=moved | game | dressed |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more number compare in a kept answer (asked again only on a settings change). Not proven offline: the bar's drawn height in game.
