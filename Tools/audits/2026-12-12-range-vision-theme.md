# Style themes read "(changed)" once Range Vision comes (fix card)
Fix: one who picked a style theme before Range Vision would get its colors at the defaults, not the theme's, and the theme marked "(changed)"
Found by: audit 2026-12-12 (Range Vision, before its first release)
Code: Style/StyleThemes.lua: ns.ThemeFillNew; Migrations.lua: ns.RangeThemeFill, rangeThemeFillV1
Clients: both
Base: 5baa509c

## Before / after
- Before: "(changed)" on a theme you hadn't touched, Range Vision in its first orange. After: the theme as picked, Range Vision in its colors. One you'd changed yourself stays yours.

## Who relies on the old behavior
- Players: none yet. Done once, at the first login with both Style and Range Vision loaded; a new install has nothing to fill.
- Saved profiles: the same for each with a theme of its own.

## States (the matrix)
The theme (the game's, two of ours), live or in a saved profile, a color of your own or none.
Test: Tools/offline/rangethemematrix.lua forever
Test: Tools/offline/rangethemematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-theme | theme=reel own=none | changed, color default | as picked, color the theme's |
| range-theme | theme=last own=none | changed, color default | as picked, color the theme's |
| range-theme-reach | tick=on how=update own=none | changed, color default | as picked, color the theme's |
| range-theme-reach | tick=off how=update own=none | changed, color default | as picked, color default |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: writes only settings that start with rangeHint and are unset.
