# Other frame name reads: a secret name is skipped (fix card)
Fix: the frame guesser, DBM's row, raid frame grouping and the Shoulder Cam's click compared or searched names that can be secret.
Found by: audit 2026-12-20 (Tools/audits/2026-12-19-secret-names.md, N4-N7)
Code: FrameGuess.lua: FrameOwner, NamedInside, Collect, NamedFrameAddon; Support/DBM.lua match; Style/RaidStyle.lua GroupOf; Camera/ShoulderCam.lua aim.OverWorld
Clients: both
Base: HEAD

## Before / after
- Before: a frame with a secret name under one of these errored it.
- After: it is skipped: not listed, not a DBM bar, not grouped as a raid frame, a click on it not counted as on the world.

## Who relies on the old behavior
- Players: none; a plain name takes the same path as before.
- Other features: ns.FrameOwner answers nil ("nothing tells") for a secret name, as for an unknown frame.
- Other addons: DBM's bar holder is not matched by a secret-named first child.
- Tests that encode it: none found.

## States (the matrix)
site (guesser look, owner asked, DBM row) x name (plain, secret, none).
Test: Tools/offline/secretnamesmatrix.lua forever
Test: Tools/offline/secretnamesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| secret-names | site=guess name=secret | * | checked |
| secret-names | site=owner name=secret | * | checked |
| secret-names | site=dbm name=secret | error | no match |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a frame whose name is secret behaves differently. Not proven offline: GroupOf and aim.OverWorld
(nothing offline reaches them), and which real frames answer secret.
