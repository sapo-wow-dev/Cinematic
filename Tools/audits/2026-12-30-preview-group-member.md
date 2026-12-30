# Nameplates & Names: a Group member in the picture means you're grouped (fix card)
Fix: with a Group member (or a minion of one) picked in the open world, the picture went by not being in a group
Found by: audit 2026-12-30 (from a player's word that the picture is wrong for group members; whether it's their case isn't known)
Code: UI/ShowHeads.lua: the picture's Over (TellGroup)
Clients: both
Base: ffb8c45b

## Before / after
- Before: a line set to Grouped, or a rule with group, stayed off in the picture (and "not group" on) with a Group member in it.
- After: Grouped holds for everyone in the picture while one stands there; someone else picked: as the place says again.

## Who relies on the old behavior
- Players: only who has Grouped or group / not group in a rule on this page; no Grouped tick is on by default. No setting is written.
- Other features: the picture only. The game code's own rows never read it.
- Other addons: none.
- Tests that encode it: headstargetmatrix.lua set the picture's group itself; it no longer does, and covers Grouped and group rules.

## States (the matrix)
Who stands there x who stood there before x whose nameplate or name x its row x the place.
Test: Tools/offline/groupstandmatrix.lua forever
Test: Tools/offline/groupstandmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| group-stand | stands=group place=world row=grouped | nothing | * |
| group-stand | stands=group place=world row=rule | nothing | * |
| group-stand | stands=group place=world row=rulenot | * | nothing |
| group-stand | stands=gminions place=world row=grouped | nothing | * |
| group-stand | stands=gminions place=world row=rule | nothing | * |
| group-stand | stands=gminions place=world row=rulenot | * | nothing |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/headstargetmatrix.lua | a group member in the open world | the test turned the picture's group on itself | the picture does; Grouped and group rules added | the user 2026-12-30 ("the matrix stops setting it itself") |

## Risk
low: a preview only, for who uses Grouped or a group rule here. Not run in game.
