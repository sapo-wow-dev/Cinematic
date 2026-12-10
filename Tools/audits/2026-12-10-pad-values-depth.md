# Profiles: the gamepad's own values swap after a write that errored (fix card)
Fix: an error in a profile choice's, a module's or the welcome window's writes (between ns.PadValuesBegin and its End) left the nesting count up for the session; from then on the gamepad UI going on or off no longer swapped the portrait, PRD and Frames follow you values
Found by: checkup 2026-12-10 (Profiles/Profiles.lua:1040, from 45a891a4)
Code: Profiles/Profiles.lua: ns.PadValuesBegin, ns.PadValuesSync (DropStale)
Clients: forever (retail has no gamepad UI: the values never swap there)
Base: 03c235e1

## Before / after
- Before: after one such error, the gamepad UI kept the mouse's values (or the other way round) till a /reload.
- After: a count left from an earlier frame is dropped at the next Begin or sync (logged once); the switch swaps as without the error.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PadValuesBegin PadValuesEnd PadValuesSync padValuesMode`.)
- Players: none saved (padValuesMode is the same value either way once swapped).
- Other features: ApplyPart, ApplyModulesLive, the welcome window's layout flip (Begin and End in one call, one frame: unchanged); OnGamepadUIChecked's sync.
- Other addons: none.
- Tests that encode it: welcomeforever.lua's padvalues steps (no error there: unchanged).

## States (the matrix)
The write fine or errored x the gamepad UI going on or off a frame later.
Test: Tools/offline/padvaluesdepthmatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| pad-values-depth | write=errored switch=on | from mouse's: mouse's live | from mouse's: pad's live |
| pad-values-depth | write=errored switch=off | from mouse's: mouse's live | from pad's: mouse's live |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a Begin and its End in one frame are untouched (GetTime is the frame's time). A Begin in one frame whose End came a frame later would be dropped: none of the three callers does that. Cost: one GetTime per Begin and sync. Not proven in game (no real error made there).
