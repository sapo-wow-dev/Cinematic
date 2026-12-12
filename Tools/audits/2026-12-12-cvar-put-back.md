# Logging out mid-run puts a run's own game settings back (fix card)
Fix: logging out partway through a Shoulder Cam calibration, a skyriding camera probe or the theme shots saved the run's game settings as the player's own
Found by: audit 2026-12-12 (every game setting we write, after the nameplates left on at logout)
Code: Diagnostics.lua: ns.OnLogout, ns.RunLogoutGiveBacks, ns.GiveBackNoted; Core.lua: the PLAYER_LOGOUT handler; Camera/ShoulderCalibrate.lua, Camera/SkyrideCam.lua, Style/ThemeShots.lua: their ns.OnLogout
Clients: both (the skyriding probe: retail)
Base: 4ff0d999

## Before / after
- Before: each run notes the player's values and puts them back as it ends, or at Cinematic's next login. Logged out mid-run with Cinematic removed before that login, they stayed: after a calibration chat bubbles on, Keep Character Centered and the motion sickness option off; after a probe the field of view or camera follow; after theme shots all nameplates on.
- After: back as they log out. One the game won't take then stays noted for the next login, and the rest still go back (the calibration's since the review the same day: the first version, 23dad23f, dropped its note first, and one refused with an error stopped the rest).

## Who relies on the old behavior
(`python -I Tools/audit.py refs shoulderCalibrateHeld skyrideProbeRestore themeShotsCVars`, every hit read.)
- Players: nobody; with Cinematic installed the next login put the same values back.
- Other features: run first at logout, so a setting another part held before the run goes back to that part's value, then that part gives back yours (chat bubbles, the nameplate rows). What the Shoulder Cam had written before a calibration goes to its own note of yours (shoulderCamYours). The theme shots' looks still come back at the login.
- Other addons: none.
- Tests that encode it: skyrideproberesetmatrix.lua (the reset keeps the probe's note): still passes.

## States (the matrix)
Every writer of its own (outside ns.CVarSet and ns.SaveCVar), yours 0 or 1. The three fixed, and the eight that were right already, so they stay so. A calibration also with the Shoulder Cam on, with Load Cameras unticked since, with the Chat bubbles page holding chat bubbles, in a fight, and with one setting refused at the logout (an error, or a write that doesn't take).
Test: Tools/offline/cvarputbackmatrix.lua forever
Test: Tools/offline/cvarputbackmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cvar-put-back | writer=calibrate | * | all yours |
| cvar-put-back | writer=calibrate_cam | * | all yours |
| cvar-put-back | writer=calibrate_unticked | * | all yours |
| cvar-put-back | writer=calibrate_bubbles | * | all yours |
| cvar-put-back | writer=calibrate_fight | * | all yours |
| cvar-put-back | writer=calibrate_error yours=0 | * | left ours: chatBubbles; yours noted |
| cvar-put-back | writer=calibrate_error yours=1 | * | left ours: CameraKeepCharacterCentered; yours noted |
| cvar-put-back | writer=calibrate_blocked yours=0 | * | left ours: chatBubbles; yours noted |
| cvar-put-back | writer=calibrate_blocked yours=1 | * | left ours: CameraKeepCharacterCentered; yours noted |
| cvar-put-back | client=retail writer=probefov | * | all yours |
| cvar-put-back | client=retail writer=probefollow | * | all yours |
| cvar-put-back | writer=themeshots yours=0 | * | all yours |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: once a logout, and nothing unless a run was cut short. Not proven in game: a logout mid-run; that a setting written at logout is saved is (rule forever.cvar.logout-write-saved, Forever; retail not tested).
Performance: three calls at a logout or /reload, nothing while you play.
