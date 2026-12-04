# Plate keeper: its net a timer every 0.25 s on WoW Forever, a rounded alpha left (fix card)
Fix: the plate keeper read faded plates' alpha every frame at rest (0.019 ms a frame, Westfall, run qa976) for a game that, on WoW Forever, sets that alpha only where it's hooked; and a plate holding a mid-fade alpha that reads back rounded was "put back" at every check
Found by: perf review of the loops still polling at rest, 2026-12-03 (/perf forever-2026-12-03-2013: plates checked 0.625 a frame, put back at once by the hook 0.001, put back late 0.003)
Code: Effects.lua: plateKeeper.Check (STEP), plateKeeper.Arm / Hold / Net (new), EveryFrame (the old OnUpdate), OldPace, ns.SetPlateAlpha (Hold)
Clients: forever (retail keeps every frame; the rounding change on both)
Base: 8567fd92

## Before / after
- Before: while CineMode held any nameplate faded, Cinematic looked at those plates every frame (8 a frame in turn out of a fight, all in one). A plate the game moved where no hook sees came back within a few frames (5 with 40 plates out of a fight, 1 in a fight). A plate held at an alpha the game reads back rounded was set again at every look (no change on screen).
- After (WoW Forever): it looks at every held plate 4 times a second, fights too. The game's own range fade is put back at once as before (hooked). A plate moved where no hook sees comes back within 0.25 s. A rounded read within 0.005 of ours is left alone. Retail: every frame as before (its game sets 0.5 where the hooks don't see), the rounded read left.

## Who relies on the old behavior
(`python -I Tools/audit.py refs plateKeeper platesKeeper plateKeeperGone`.)
- Players: nothing saved. A plate that WoW Forever moves where no hook sees (none known in its UI code: its Lua sets a plate unit frame's alpha only in CompactUnitFrame_UpdateCenterStatusIcon, hooked) would show up to 0.25 s instead of up to ~5 frames.
- Other features: ns.SetPlateAlpha's callers (Effects.lua plate fades) call plateKeeper.Hold instead of :Show; plateKeeper:IsShown() still means "holding a plate" (Tools/sim bench reads it). ns.plateWatch.PutBack gets byHook as a 4th argument; Near is new (Dev/KeepSourceTest.lua, /cine debug platewatch ignore it if absent).
- Other addons: none (Support/ files keep their own alpha; EllesmereUI's sets ours).
- Tests that encode it: Tools/offline/platekeeperroll.lua (rewritten: the old per-frame checks kept under the old pace, see Expectations changed); Tools/offline/simbench.lua's two faded-pool checks (fail on Base already, since 6a938b40's let-go; unchanged by this fix); Dev/PerfTest.lua turn step (ns.perfOld.plateKeeper: every frame, kept); Dev/PerfTest.lua platekeep (new).

## States (the matrix)
move (none, unhooked, the hooked range fade, a rounded read), fight or not, 1 or 40 plates, look (what shows on the moved plate) or work (reads and sets in the next second), after 0 / 0.1 s / 0.3 s, client.
Test: Tools/offline/platekeepermatrix.lua forever
Test: Tools/offline/platekeepermatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-keeper-net | client=forever measure=look move=unhooked after=0.1s | ours | game's |
| plate-keeper-net | client=forever measure=work after=0 | * | * |
| plate-keeper-net | client=retail measure=work after=0 move=rounded | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/platekeeperroll.lua | out of a fight: one frame reads 8 plates; all 40 read in 5 frames; in a fight: one frame puts all 40 back; every plate the game set to 1 is back within 5 frames | the keeper's OnUpdate every frame | under ns.perfOld.plateKeeperPace only; the new pace: one look every 0.25 s reads all 40 and puts all back | the user, 2026-12-04: "Yes, change them" |

## Risk
medium on WoW Forever: if something the source reading missed (the engine, an animation, another addon) moves a faded plate's alpha, it now shows up to 0.25 s, in fights too (2026-12-03 fight recordings: 0 put back late; at rest 0.003 a frame, cause being probed: run q81b5's SetAlpha stacks and the platekeep step's rounding read-back). Retail unchanged but for the rounded read (a step of 0.005 alpha: under one 8-bit step, nothing on screen). Cost: a C_Timer.After every 0.25 s while a plate is held (one function, nothing made per look). In game (run qb379, Hillsbrad, CineMode on, 2026-12-04): a frame's alpha reads back at the nearest 1/255 (7 of 8 values unequal: 0.94 -> 0.9412, 0.37 -> 0.3686); in the new window 12 reads within a step were left (all 0.0016 off at most, mid-fade), 1 put back at once by the hook (a plate just come up), 0 put back late; Plate keeper 1.5 runs a second, 0.0011 ms a frame. The old window held no plate (none fading then), so old against new wasn't measured in that run; the old cost is qa976's 0.019 ms a frame.
