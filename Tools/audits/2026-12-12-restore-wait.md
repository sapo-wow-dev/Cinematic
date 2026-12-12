# Game settings left over, the UI loaded in a fight: only what waited is tried again (fix card)
Fix: after a /reload in a fight, the fight's end put back every game setting Cinematic was holding, not only the nameplate and name ones that had to wait
Found by: checkup 2026-12-12
Code: Core.lua: RestoreSavedCVars
Clients: both
Base: 18d8c572

## Before / after
- Before: with music muted in fights and a nameplate setting left over, a /reload in the fight, then its end: the music's mute was dropped at once, not as your fight music setting says. Since 436d3031 (not released).
- After: at the fight's end only nameplate and name settings are put back; the rest were at the login.

## Who relies on the old behavior
(`python -I Tools/audit.py refs RestoreSavedCVars savedCVars SaveCVar`, read.)
- Players: nobody.
- Other features: the login and the safety stop still put back everything that can be written. Each part that keeps a setting through ns.SaveCVar gives it back itself.
- Tests that encode it: none.

## States (the matrix)
The setting (a plate's, a name's, the music's), loaded in a fight or not, a plate setting waiting beside it or not, left alone or in use again by the fight's end.
Test: Tools/offline/restorewaitmatrix.lua forever
Test: Tools/offline/restorewaitmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| restore-wait | setting=music login=fight waits=withPlate since=usedAgain | login 1, after 1, done | login 1, after 0, kept |
| restore-wait | setting=soft login=fight | login 0, after 0, done | login 0, after 1, done |

(The soft row: soft targeting's settings are locked in fights too, and yours was dropped as refused. They wait for the fight's end since 2026-12-12: Tools/errors/known.lua, softtarget-held-in-fight.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: rare, and narrower than before. On WoW Forever the game says "no fight" at a login in one (rule forever.combat.lockdown-late-after-reload), so it seldom waits at all there.
Performance: one compare a saved setting, at a login and that fight's end.
