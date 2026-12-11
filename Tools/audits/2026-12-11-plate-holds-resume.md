# Nameplate Style tabs' game settings: held again at /cine resume (fix card)
Fix: after /cine stop (or a safety stop) and /cine resume, the game settings picked on Nameplate Style's tabs stayed the player's own till a settings change or loading screen
Found by: checkup 2026-12-11 (the Nameplate Style holds, c5331d43)
Code: Core.lua: ns.Resume (the refresh list)
Clients: both
Base: e619d939

## Before / after
- Before: with Plate size, an aura tick or scale, a Cast Bars, Smart, Quick or Layout tick picked, /cine stop gave yours back (right), but /cine resume left them yours till you changed a setting, crossed a loading screen or ended a fight. The nameplate Style itself came back at once (RefreshPlateHealthStyle was in the list).
- After: /cine resume holds them again at once, as it does the nameplate Style, combat text and Text on You.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ApplyStyleHolds Resume`)
- Players: none: a resume is meant to put everything back on.
- Other features: ns.ApplyStyleHolds runs on settings changes, login, PLAYER_ENTERING_WORLD and a fight's end already; one more caller. While stopped it lets go (Wanted is nil while suspended), so the order in Resume (suspended cleared first) matters and is kept.
- Other addons: none (Support/: no hits).
- Tests that encode it: Tools/offline/plategameholds.lua step 6b calls ns.ApplyStyleHolds itself after ns.Resume (still passes: the call is now a no-op); Tools/offline/resumematrix.lua (extended here, the old styles' cells unchanged).

## States (the matrix)
Which style (combat text, Text on You, nameplate Style, and now Plate size and creatures' Buffs tick); ours or the game's; running, stopped, stopped with a refresh, resumed, resumed with a refresh.
Test: Tools/offline/resumematrix.lua forever
Test: Tools/offline/resumematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| resume-styles | style=size setting=ours step=resumed | game | ours |
| resume-styles | style=tick setting=ours step=resumed | game | ours |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only after /cine stop or an error stop, then /cine resume, with a Nameplate Style tab's game setting picked. Cost: one ns.ApplyStyleHolds per /cine resume (26 settings looked at, a write only where one is picked; no garbage). Not proven offline: a resume in a fight (the holds wait for its end, as at login: pending, PLAYER_REGEN_ENABLED).
