# Follow HUD: on to start with for new installs again (fix card)
Fix: v2.1.56 shipped Frames follow you (shoulderCamFrames) off by default; new installs get it on again
Found by: the user, 2026-12-13 ("turn on follow hud by default for new installs")
Code: Core.lua DEFAULTS; Migrations.lua: followHudOffV1 (ns.FollowHudOffKeep, ns.FollowHudOffForImport); Profiles/Share.lua (defaultsSince 20261216)
Clients: both
Base: a7b12d25

## Before / after
- Before: off by default. After: on by default (new installs, a profile Reset, a built-in with no saved copy).
- Players of v2.1.56 keep off: a saved profile, reset point, backup or v2.1.56 shared code without the setting gets false written, once. Players from v2.1.55 or older keep on (followHudKeepV1 marks them done).

## Who relies on the old behavior
- v2.1.56 players: kept by followHudOffV1 (followhudkeep.lua, upgrade-check v2.1.55 and v2.1.56: nothing of theirs changes).
- Tests that encode it: followhudkeep, shoulderpage, selftextstyle, welcomeforever, welcomeprdmatrix, Dev/FollowHudTest: changed to on (the user's request).

## Risk
low: a default and a once-only update. Offline only, not seen in game.
