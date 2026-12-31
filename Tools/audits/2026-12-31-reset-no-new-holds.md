# Reset: no game setting taken again before the reload (fix card)
Fix: between Reset Settings or Reset Everything and a reload that comes later, Graphics Boost, the held game settings (CineMode's names and nameplates...) the Nameplates and Names pages' rows, and the Cooldown Manager and personal resource display a profile turns on could write ours again, and they stayed for good
Found by: audit 2026-12-31 (the user: any other settings like this)
Code: Graphics.lua: ns.ApplyGraphicsPlus; Core.lua: ns.ApplyCVarSet; Effects.lua: SetOwnValue; Profiles/Profiles.lua: ApplyProfileSwitches
Clients: both
Base: 35f0674b

## Before / after
- Before: a reset gave the game's settings back, but where the reload waits ("Type /reload to finish": Forever, the reset confirmed with Enter or the gamepad) the features went on. Graphics Boost wrote its own again as any fight ended, or at its next look, and the reload kept them for good, in a fight or not. A held setting or a row's taken again came back at a calm reload, but not at one in a fight if the game refuses it there (nameplates, names); the two switches a profile turns on, at any reload in a fight (the logout gives none back then).
- After: nothing of these is written between a reset and its reload.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ApplyCVarSet ApplyGraphicsPlus GraphicsPlusPutBack SetOwnValue ApplyProfileSwitches`)
- Players: none. After the reload each feature starts from what the reset left, as before.
- Other features: letting go still works (only taking is refused), so the logout and /cine stop do as before. ns.resetUnderWay is set only by ns.ResetAddon, after its own put-backs, and goes with the reload.
- Other addons: none (Support/ only calls the rows' own functions).
- Tests that encode it: none. cvarresetmatrix, plateresetmatrix and graphicsleavematrix cover the reset itself and leaving the page.

## States (the matrix)
Reset Settings or Everything; the setting (Graphics Boost's grass, its nameplate distance, a held set's the game refuses in a fight and one it doesn't, a Nameplates row's, a Names row's, the Cooldown Manager, the personal resource display); ours before the reset or not yet; nothing, a fight's end, or the feature's next look before the reload; read in the same frame, after a calm reload's logout, after one in a fight.
Test: Tools/offline/resetholdsmatrix.lua forever
Test: Tools/offline/resetholdsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| reset-no-new-holds | setting=grass between=fightends | ours | yours |
| reset-no-new-holds | setting=grass between=look | ours | yours |
| reset-no-new-holds | setting=distance between=fightends | ours | yours |
| reset-no-new-holds | setting=distance between=look | ours | yours |
| reset-no-new-holds | setting=secureset between=look read=sameframe | ours | yours |
| reset-no-new-holds | setting=secureset between=look read=fightlogout | ours | yours |
| reset-no-new-holds | setting=plainset between=look read=sameframe | ours | yours |
| reset-no-new-holds | setting=platerow between=look read=sameframe | ours | yours |
| reset-no-new-holds | setting=platerow between=look read=fightlogout | ours | yours |
| reset-no-new-holds | setting=namerow between=look read=sameframe | ours | yours |
| reset-no-new-holds | setting=namerow between=look read=fightlogout | ours | yours |
| reset-no-new-holds | setting=cooldowns between=look read=sameframe | ours | yours |
| reset-no-new-holds | setting=cooldowns between=look read=fightlogout | ours | yours |
| reset-no-new-holds | setting=resource between=look read=sameframe | ours | yours |
| reset-no-new-holds | setting=resource between=look read=fightlogout | ours | yours |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a reset, between it and its reload. Cost: one table read when a set is taken, Graphics Boost is applied, a row writes or a profile's switches are looked at, none of them every frame; no garbage. Not proven offline: the real reload (stubbed).
