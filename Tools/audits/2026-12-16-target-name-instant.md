# Names: your target's name comes in at once, and parked texts (fix card)
Fix: your target's name (and a titled NPC's name next to its title) was drawn late and at a wrong first-frame size; the name text and title line are now parked (shown at alpha 0), the Target names row rises at once, and the target's and old target's plates are set again on the target event
Found by: the user's video 2026-12-16 and runs q3ee8, q4f11, q7b74, qf9e7, q65b3, q6e19, q5539, q17cc (Tools/tests/name-reshow.md)
Code: Plates/PlateParts.lua (HidePlateOwnName, OwnName, ApplyPlate, the NAME_PLATE_UNIT_ADDED and target-change sight), Plates/PlateGuild.lua (Hide, Refresh), Effects.lua (the Target row's rise, ns.plates.RefreshTargetNow)
Clients: forever (retail: the offline matrix is unchanged; the Effects.lua parts are shared and not run in game on retail)
Base: HEAD

## Before / after
- Before: a hidden name text was Shown again later, and the game drew that first frame at 1.56x; holds hid it for 1-3 frames. The Target names row faded in over the fade-in time. A plate was set again only when a row level or a fade moved, so a target's name-text share changed 0.15-1.6 s after the click (q5539).
- After: texts are parked (alpha 0) and drawn by an alpha change, measured again on each reveal; your target's name skips the sight fade and the Target row's fade-in; the target change sets the new and old target plates at once. q17cc: our name and its line visible by frame 2, no size or place jump.

## Who relies on the old behavior
- Players: the Target names row's fade-in time (Fade in) no longer applies to your target's name: it appears at once. Fading out is unchanged. DECLARED, USER OK 2026-12-16 ("Keep instant rise"). No saved setting changes; no profile migration.
- Other features: ns.PlateNameText, ns.PlateLine2Text, ns.PlateLine2Box and ns.PlateNameOurs read the drawn flag in place of IsShown. Dev tests that read IsShown of our text see a shown text at alpha 0.
- Other addons: none.
- Tests that encode it: Tools/offline/platepool.lua, namereshowjudge.lua, namemeasurematrix.lua (all updated).

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| name-measure | when=parked (new) | n/a | pxPer 1.00 of drawn |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/namereshowjudge.lua | settle mocks | text without drawn | drawn = true | yes (mock only) |
| Tools/offline/platepool.lua | ours drawn | IsVisible and alpha | and not parked (drawn false) | yes (code, ns.PlateNameOurs) |

## Risk
medium: a text per plate parked (one object); the Target row's fade-in skipped for everyone with that row on; hostile, untitled and retail not run in game (q17cc: Kurran Steele 15 of 16 events). Old ways kept for tests: ns.plateNameParkOff, ns.plateTargetFadeOld.
