# Logging out puts every held game setting back (fix card)
Fix: logging out with CineMode on saved CineMode's nameplate settings as the player's own, so one who then deleted Cinematic kept them for good
Found by: player case (support 2026-12-12: Always Show Nameplates stayed on after deleting the addon and its settings)
Code: Core.lua: the PLAYER_LOGOUT handler, ns.SavedForLogout, ns.LetGoForLogout; Effects.lua: ns.GiveBackOwnCVars
Clients: both
Base: HEAD

## Before / after
- Before: logging out let go of names, music, cameras and the Style pages' holds, but not CineMode's nameplate settings, nor other held sets. Ours went into the game's files; the player's were only in savedCVars, for Cinematic's next login to put back. Cinematic gone: never.
- After: every held game setting goes back to the player's as they log out, CineMode on or not. The next login is as before: CineMode takes them again.
- In a fight: the settings the game still takes are given back; those it locks stay ours in the game's files, the player's kept for the next login, as before.

## Who relies on the old behavior
- Players: with Cinematic installed, no difference after the next login (the login put the same values back).
- Other features: the Nameplates rows' give-back (ns.GiveBackOwnCVars) runs after it and finds nothing held. In a fight it now gives back what the game takes.
- Other addons: none.
- Tests that encode it: friendretakematrix.lua (friend-retake-login), below.

## States (the matrix)
Yours on / off, world / dungeon, left in CineMode / out of it / in a fight, a Nameplates row ticked or not; every CVarSet there is, its writes taken or refused; a setting saved with no set.
Test: Tools/offline/logoutletgomatrix.lua forever
Test: Tools/offline/logoutletgomatrix.lua retail
Test: Tools/offline/friendretakematrix.lua forever
Test: Tools/offline/friendretakematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| logout-plates | yours=off leave=cine | * | * |
| logout-plates | yours=off leave=fight | * | * |
| logout-sets | write=taken | some left | none left |
| logout-sets | write=refused | some left | none left |
| logout-saved | cine=on | saved 0 | saved 1 |
| logout-saved | cine=off | saved 0 | saved 1 |
| friend-retake-login | leave=cine | * | * |
| friend-retake-login | leave=fight | * | * |
| friend-retake-login | leave=fightstill | * | * |
| friend-retake-login | change=none leave=out | * | * |
| friend-retake-login | change=key leave=out | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/friendretakematrix.lua | friend-retake-login, 17 cells: what the game has after the logout | left 11 (ours), left 01 out of CineMode | left 00 (the player's) | 2026-12-12, shown both and asked to OK them and commit: "Commit the working tree changes with a sensible message." |
| Tools/offline/friendretakematrix.lua | friend-retake-login, 2 of them: another addon turned plates off, then a /reload in a fight | login 11, out 11 (the row's on written over it) | login 01, out 01 (its off kept, as out of a fight) | 2026-12-12, shown both and asked to OK them and commit: "Commit the working tree changes with a sensible message." |

## Risk
low: once per logout or /reload, nothing while playing. Not proven in game: this logout itself; that the game saves a setting written at PLAYER_LOGOUT is (rule forever.cvar.logout-write-saved, Forever; retail not tested). Not covered: Graphics+ sliders, which the player sets and which stay after a logout as before.
