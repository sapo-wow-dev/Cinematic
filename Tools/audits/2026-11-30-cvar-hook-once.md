# SetCVar hooks: one check per write, not two (fix card)
Fix: the game's SetCVar calls C_CVar.SetCVar, and both were hooked: every SetCVar write ran the held-setting check and the nameplate addon check twice (two calls in the profiler)
Found by: audit 2026-11-28 (profiler audit, item D: "SetCVar hook" / "Nameplate addon SetCVar hook")
Code: Core.lua: the SetCVar hooks (cvarHook); AddonSupport.lua: ns.FollowOthersPlateWrites's hooks
Clients: both (forwarding read in Forever's Blizzard_SharedXMLBase CvarUtil.lua; retail not exported here)
Base: HEAD

## Before / after
- Before: SetCVar(name, value) -> C_CVar.SetCVar -> its hook checked it; then SetCVar's own hook checked it again.
  Each check is the same (the setting's value now, the caller's stack), so a write did the work twice, and the
  profiler counted two calls of "SetCVar hook" (and of "Nameplate addon SetCVar hook" with a nameplate addon followed).
- After: SetCVar's hook skips the write when the hook just before it was C_CVar.SetCVar's for the same setting in
  the same frame (the call inside this one). Every other write is checked once by each hook: a direct C_CVar.SetCVar
  write, and on a client whose SetCVar doesn't forward, every SetCVar write. A second write of the same setting
  and value is checked again (it can come from another addon, whose name the plate hook reads from the stack).
- Players: nothing they see: the held settings and the plate addon rows behave as before, a check less per write.

## Who relies on the old behavior
- Support/EllesmereUI.lua, Platynator.lua, ThreatPlates.lua: ns.FollowOthersPlateWrites (unchanged API).
- Tests: platewritesmatrix.lua (calls the caught hooks itself, C_CVar's first), plateaddonwrite.lua, musicvolume.lua,
  musicstackmatrix.lua: PASS. (A first try that skipped any same write in a frame broke 3 platewritesmatrix cells:
  a plate addon's write after the game's, both "same frame" offline; caught, not committed.)
- Dev/CVarTraceTest.lua hooks C_CVar.SetCVar itself (unchanged).

## States (the matrix)
SetCVar forwards to C_CVar.SetCVar or not; the writes: one by SetCVar, one by C_CVar.SetCVar, the same write twice
in a frame, in two frames, two values in a frame.
Test: Tools/offline/cvarhookmatrix.lua forever
Test: Tools/offline/cvarhookmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cvar-hook | forwards=yes writes=global | held check 2, plate addon check 2 | held check 1, plate addon check 1 |
| cvar-hook | forwards=yes writes=twice | held check 4, plate addon check 4 | held check 2, plate addon check 2 |
| cvar-hook | forwards=yes writes=frames | held check 4, plate addon check 4 | held check 2, plate addon check 2 |
| cvar-hook | forwards=yes writes=values | held check 4, plate addon check 4 | held check 2, plate addon check 2 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a client whose SetCVar doesn't forward, where code writes C_CVar.SetCVar(X) and then SetCVar(X) in the same
frame with nothing between: the second isn't checked (the hook before it was C_CVar's for X). Not proven offline:
retail's SetCVar (not exported); in game, /cine debug cvarcost or the next normal run's "SetCVar hook" calls.
