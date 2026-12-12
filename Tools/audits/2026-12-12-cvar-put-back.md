# Logging out mid-run puts a run's own game settings back (fix card)
Fix: logging out partway through a Shoulder Cam calibration, a skyriding camera probe or the theme shots saved the run's game settings as the player's own
Found by: audit 2026-12-12 (every game setting we write, after the nameplates left on at logout)
Code: Diagnostics.lua: ns.OnLogout, ns.RunLogoutGiveBacks, ns.GiveBackNoted; Core.lua: the PLAYER_LOGOUT handler; Camera/ShoulderCalibrate.lua, Camera/SkyrideCam.lua, Style/ThemeShots.lua: their ns.OnLogout
Clients: both (the skyriding probe: retail)
Base: 4ff0d999

## Before / after
- Before: each run notes the player's values and puts them back as it ends, or at Cinematic's next login. Logged out mid-run with Cinematic removed before that login, they stayed: after a calibration chat bubbles on, Keep Character Centered and the motion sickness option off; after a probe the field of view or camera follow; after theme shots all nameplates on.
- After: back as they log out. One the game won't take then (a fight) stays noted for the next login, as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs shoulderCalibrateHeld skyrideProbeRestore themeShotsCVars`, every hit read.)
- Players: nobody; with Cinematic installed the next login put the same values back.
- Other features: run first at logout, so a setting another part held before the run goes back to that part's value, then that part gives back yours (chat bubbles, the nameplate rows). What the Shoulder Cam had written before a calibration goes to its own note of yours (shoulderCamYours). The theme shots' looks still come back at the login.
- Other addons: none.
- Tests that encode it: skyrideproberesetmatrix.lua (the reset keeps the probe's note): still passes.

## States (the matrix)
Every writer of its own (outside ns.CVarSet and ns.SaveCVar), yours 0 or 1. The three fixed, and the eight that were right already, so they stay so.
Test: Tools/offline/cvarputbackmatrix.lua forever
Test: Tools/offline/cvarputbackmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cvar-put-back | writer=calibrate | * | all yours |
| cvar-put-back | client=retail writer=probefov | * | all yours |
| cvar-put-back | client=retail writer=probefollow | * | all yours |
| cvar-put-back | writer=themeshots yours=0 | * | all yours |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: once a logout, and nothing unless a run was cut short. Not proven in game: a logout mid-run; that a setting written at logout is saved is (rule forever.cvar.logout-write-saved, Forever; retail not tested). Not pinned: a calibration over a Shoulder Cam already on, or chat bubbles the Chat bubbles page holds (read in the code only).
Performance: three calls at a logout or /reload, nothing while you play.
