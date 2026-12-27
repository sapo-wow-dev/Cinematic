# Shoulder Cam and Mouse Look: one saved value for the soft target (fix card)
Fix: your own soft target settings could be lost for good with Mouse Look's aim help and the Shoulder Cam's turn to your target both on
Found by: release review of v2.1.77, 2026-12-27 (new since v2.1.76: de675913)
Code: Camera/ShoulderCam.lua: SoftHold, ns.ShoulderSoftBack (new); Camera/MouseLook.lua: ClickApply
Clients: both
Base: 9599f010

## Before / after
- Before: whichever came second saved the first one's value as yours, and wrote it back as it ended: enemy soft targeting stayed on, or its arc changed, for good.
- After: the Shoulder Cam gives yours back before aim help takes the settings, and leaves them alone while aim help has them.

## Who relies on the old behavior
- Players: none. With both on, the glide back uses aim help's arc (1) in place of 2.
- Other features: the Shoulder Cam's own hold, without Mouse Look, is unchanged (shoulderlogoutmatrix, shoulderoffmatrix, shoulderfightoff).
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
Which takes hold first, which lets go first, how the last goes (off, a logout), a fight as the first lets go, what yours are.
Test: Tools/offline/softholdmatrix.lua forever
Test: Tools/offline/softholdmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| soft-target-holds | own=usual | * | 1/1/20 |
| soft-target-holds | own=narrow | * | 0/0/20 |
| soft-target-holds | own=wide | * | 1/2/45 |
| soft-target-holds | own=on | * | 3/2/45 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with both features on. Not run in game: the glide back with aim help on, at arc 1.
