# Range Vision follows the Theme tick (fix card)
Fix: with the Theme tick off for Visions (Style > Pages), a style theme still changed Range Vision's colors
Found by: audit 2026-12-12 (checkup e6893d10.., Range Vision before its first release)
Code: Style/StyleThemes.lua: PART_PATTERNS, ns.ThemeFillNew; Style/GeneralStyle.lua: PAGES (its card's tick)
Clients: both
Base: b09bb26c

## Before / after
- Before: a theme you picked, and the update that gives Range Vision your theme's colors, both took no notice of the tick; a color of yours was replaced, and the theme read "(changed)". Its card on Style > Pages had no tick.
- After: with the tick off its colors are left as they are, and its card has the tick, the one for all the Visions. On (as it comes): as before.

## Who relies on the old behavior
- Players: the tick is in released versions; Range Vision's settings aren't, so nobody's colors change.
- Other features: Migrations.lua ns.RangeThemeFill (the once-only update, settings and saved profiles).
- Tests that encode it: rangethemematrix.lua (tick on: unchanged).

## States (the matrix)
The tick on or off, the theme picked with Range Vision there or before it came, a color of yours or none.
Test: Tools/offline/rangethemereachmatrix.lua forever
Test: Tools/offline/rangethemereachmatrix.lua retail
Test: Tools/offline/rangethemematrix.lua forever
Test: Tools/offline/rangethemematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-theme-reach | tick=off how=picked own=none | as picked, color the theme's | as picked, color default |
| range-theme-reach | tick=off how=picked own=red | as picked, color the theme's | as picked, color yours |
| range-theme-reach | tick=off how=update own=none | as picked, color the theme's | as picked, color default |
| range-theme-reach | tick=off how=update own=red | changed, color yours | as picked, color yours |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/hubcards.lua | Style General: a card a page | Range Hint Style left out | its card too | the user, 2026-12-12 |
| Tools/offline/hubcards.lua | Style Pages: a Theme tick on each card of a theme part | none on Range Hint Style | one | the user, 2026-12-12 |

## Risk
low: only with the tick off.
Cost: when a theme is picked and once at login after the update: one kept lookup a key.
