# Controller Forever: a hidden part stays hidden as its login fade ends (fix card)
Fix: a part that set its own alpha during the login fade showed, with CineMode hiding it, till the next frames pass (B299).
Found by: release audit v2.1.80
Code: Support/ControllerForever.lua: VeilOver
Clients: both (Controller Forever itself is Forever's only)
Base: 21aee042

## Before / after
- Before: a part (a radar, a list) could flash as the login fade ended.
- After: it stays hidden; its own alpha is known the same moment.

## Who relies on the old behavior
- Players: Controller Forever's only. Nothing saved.
- Other features: ns.SyncFrameAlpha, as Support/FlareUI.lua uses it. Its Layout-fade pieces keep their own step after.
- Tests that encode it: controllerforever.lua 10 and 11 (kept).

## States (the matrix)
Ours hiding the part or not; its own code setting its alpha under the fade or not.
Test: Tools/offline/controllerforever.lua

## Meant to change
Only these cells may change.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cf-veil-end | ours=hides its=sets its own | ends 0.9, its own 0.9 | ends 0.0, its own 0.9 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: once per login, one read per veiled part (about 30). Not proven in the game: which of its parts set their own alpha in those 5 s.
