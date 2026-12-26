# Interface Recolor: a piece goes back to the game's own color (fix card)
Fix: turned off, Interface Recolor put white on every piece, whatever color or grey the game had on it.
Found by: a look at how other skinning addons guard themselves, 2026-12-26; the user: "build all four, including the masque change"
Code: Style/InterfaceRecolor.lua: Tint, Again
Clients: both
Base: b39bd657

## Before / after
- Before: a piece the game colors or greys itself came back white until the game drew it again or a /reload.
- After: it comes back in the game's color, the newest one the game asked for.

## Who relies on the old behavior
- Players: nobody wants the white
- Other features: anything calling Tint(texture, nil)
- Other addons: none
- Tests that encode it: none

## States (the matrix)
The color before (white, gold, grey, secret), what the game does to it while tinted, tinted once or twice.
Test: Tools/offline/recolorbackmatrix.lua forever
Test: Tools/offline/recolorbackmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| recolor-put-back | had=gold | * | * |
| recolor-put-back | had=grey | * | * |
| recolor-put-back | had=white during=red | * | * |
| recolor-put-back | had=white during=greyed | * | * |
| recolor-put-back | had=secret during=red | * | * |
| recolor-put-back | had=secret during=greyed | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the tint itself is unchanged in every cell. A secret color can't be kept: white, as before. Seen in game (run q7929): 260 pieces tinted, all back.
