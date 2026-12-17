# FlareUI plates fade in CineMode (Support/FlareUI.lua, Dev/FlareUIPlateFadeTest.lua)

Bug B84: with FlareUI's Nameplates module on (Forever), CineMode doesn't touch its plates or names.

## By code (2026-12-17)
FlareUI 7.3.12 Modules/Nameplates.lua keeps the game's plate frame hidden (KeepHidden, :4234) and draws its own plate in `p.holder`, parented to the game plate (:4540). `FlareUI.Nameplates.byUnit[unit]` holds `p` (`p.gamePlate`, `p.holder`). It leaves a plate type to the game when that type's `plate` is "blizzard" (NP.WantsPlate, :4374).
The module is on in the saved profile (nameplates.enabled = true, read with lupa, WTF/Account/LORDZEPPELIN/SavedVariables/FlareUI.lua).

## Questions
| # | Question | Client | Answer | From |
| --- | --- | --- | --- | --- |
| Q1 | Do FlareUI's plate holders fade in CineMode and come back? | forever | not known | q7a2d (0 holders) |
| Q2 | Does our holder lookup (byUnit[plate.namePlateUnitToken], gamePlate match) find a claimed plate? | forever | not known | q7a2d (0 holders) |
| Q3 | Is the plate q7a2d saw (friendly NPC, Stormwind) one FlareUI leaves to the game? | forever | not known | q7a2d |

## Runs
| Run | Result |
| --- | --- |
| q5ddf | wasted: FlareUI off for the character, 0 holders |
| q7590 | wasted: Nameplates switch off, stopped at step 1 |
| q7a2d | module on and ready, 1 friendly NPC plate, 0 holders |
| q2d9a | Elwynn Forest, 0 game plates at the pick-up second, stopped at step 1 |

## Reevaluation before run 4
- Broke: the plan assumed any plate near us would be a FlareUI plate; the one up was a friendly NPC in a city.
- Unknown: whether the holder lookup works (Q2); whether a hostile plate is claimed by FlareUI on this profile (Q3); whether the holders fade and come back (Q1).
- Covers: run 4 stands next to hostile mobs; step 1 logs each plate's unit, attackable, held by FlareUI, gamePlate match (Q2, Q3); steps 2 and 3 answer Q1. If step 1 still shows 0 holders on a hostile plate, the lookup is wrong or the profile leaves hostile plates to the game, and the log says which.

## Reevaluation before run 5
- Broke: the test assumed plates are up the second the reload picks it up, and never said what it needed or looked at the screen (no shots).
- Unknown: Q1 holders fade and come back; Q2 our holder lookup finds a claimed hostile plate; Q3 a hostile plate is claimed by FlareUI; whether the game's enemy-plate settings were on in Elwynn (q2d9a: 0 plates).
- Covers: step 1 now waits up to 90 s with an on-screen prompt for a hostile plate, logs the plate CVars and each plate's unit/attackable/held (Q2, Q3), shots at each step; steps 2 and 3 answer Q1. Not covered: names (FlareUI's name text inside the holder is judged from the shots only).

## Reevaluation before run 6
- Broke: q8167 sat on its "stand next to hostile mobs" prompt with two hostile plates (Forest Spider, Mangy Wolf) on screen: the test read the plate's unit from namePlateUnitToken alone, and the check said none. (The same gap may have hidden the plate in q2d9a and q7a2d; not known.) Run 5 was stopped by the user.
- Unknown: which unit field is set on a Forever game plate; Q1 holders fade and come back; Q2 our holder lookup finds a claimed hostile plate (Support/FlareUI.lua now reads namePlateUnitToken, unitToken, UnitFrame.unit); Q3 a hostile plate claimed by FlareUI.
- Covers: step 1 reads the unit from all three fields, logs each plate's fields and what FlareUI holds (Q2, Q3), shots at each step; steps 2 and 3 answer Q1.

## Answers so far (qf001, run 6, 2026-12-17)
- Q2 YES: on Forever a game plate has `namePlateUnitToken` nil and `unitToken` "nameplate1"; FlareUI's byUnit held it, gamePlate matched, holder present (one hostile plate).
- Q3 YES for that one plate.
- Q1 not answered: the player was walking (7 yd/s); the holder seen at step 1 was gone at step 2's check (0 holders), so the fade verdicts were 0 of 0.
- Shots: CineMode on, a FlareUI-style "Defias Bandit 100%" bar showed at full opacity (181845); CineMode off, only small red names over the mobs, HUD back (181850). Suggests the plate was not hidden in CineMode, but no holder was measured then. Not proven.

## Reevaluation before run 7
- Broke: the player walked, so plates came and went between the checks.
- Unknown: Q1 holders fade and come back with CineMode (measured, standing still); what CineMode should do to a hostile plate in that spot.
- Covers: step 1 now waits for the player to stand still with a hostile plate up; step 2 aborts if the holders are gone instead of passing 0 of 0; the shots show the same plates.

## Answers (q90ff, run 7, 2026-12-17: 5 pass, 0 fail)
- Q1 partly YES: standing in Elwynn, 2 hostile holders at step 1; at step 2's check one holder (nameplate2) had our fade 0.097, effective alpha 0.075, game frame counted hidden; after CineMode off it held none of our fade.
- Not settled: shot 182228 (CineMode on) shows a second Defias Bandit plate at near full opacity, on the left; the check had only 1 holder by then, so it isn't known if that plate was faded, or was leaving. The player was also walking in the shots (7 yd/s) despite the stand-still wait.

## Reevaluation before run 8
- Broke: run 7 counted one holder at the check; a second plate in shot 182228 looked unfaded and was never measured. The player kept walking.
- Unknown: whether every holder that is still shown at step 2 is faded (the left Defias Bandit in shot 182228); whether the player standing completely still keeps both plates for the check.
- Covers: step 2 logs every step-1 holder with shown, our fade, effective alpha and parent; the shot shows the same plates. Stand still for the whole run.

## Answers (qc184, run 8, 2026-12-17: 4 pass, 1 fail)
- Q1 NO for this plate: one holder (nameplate1) was shown, our fade nil, effective alpha 1 at step 2; shot 182432 shows its "Defias Bandit 100%" bar at full opacity with CineMode on. In q90ff nameplate2 was faded (0.097) while a second plate was not: so some plates miss the fade.
- Cause not known. Lead from FlareUI's code: NP.Claim also runs later than NAME_PLATE_UNIT_ADDED (retries :4384, reclaim :4705-4708, queued :4018/:4055), after our alpha went to no holder. Change: Support/FlareUI.lua hooks NP.Claim and refreshes that plate's alpha. Not yet run.

## Reevaluation before run 9
- Broke: run 7's fade passed on the one holder it measured; run 8 found a holder with no fade. The old test could not tell a missed plate from a plate Cinematic's rules keep up, and CineMode never changed (it started on).
- Unknown: whether the late-claim hook makes every shown holder carry exactly the alpha Cinematic asked; which plates miss it if not; whether FlareUI's name text fades (shots only).
- Covers: step 1 turns CineMode off and records each holder's baseline; step 2 turns it on and checks each holder against what Cinematic asked (ns.addonPlateAlpha wrapper); step 3 turns it off and needs each back at its baseline. Stand completely still.

## Test audit (2026-12-17, after qc184)
Holes found in Dev/FlareUIPlateFadeTest.lua and what each now does:
- CineMode is on from the start, so "CineMode on" was never a change: step 1 now turns it off and records each holder's baseline alpha; step 2 turns it on.
- "Faded" meant alpha under 1: it couldn't tell a plate our support missed from one Cinematic's own rules keep up. The test now wraps ns.addonPlateAlpha to record what Cinematic asked per plate, and the holder must carry exactly that (a fade when it asked, none when it didn't). Zero plates asked to fade = "nothing to judge", a fail.
- Step 3 passed with 0 holders and only checked our fade was gone: it now needs plates up and each back at its baseline alpha.
- Walking: the stand-still wait still passes at one instant of speed 0; the shots show it. Not fixed.
- Names: not tested (FlareUI's name text is judged from the shots only).
- The NP.Claim hook is covered only by a plate claimed late happening in the run.

## Answers (qfa06, run 9, 2026-12-17: 5 pass, 3 fail, all setup)
- Nothing about the fade was settled. Shot 183049: one Mangy Wolf plate, far off. Shot 183053 (CineMode off): no plate on screen, the camera had moved, so the baseline had 0 holders. Shot 183059 (CineMode on): the wolf was attacking, combat true, its plate full and targeted; Cinematic asked 1 (it keeps plates up in a fight), so "nothing to judge". Shot 183105: moving, 7 yd/s.
- Test fixes: step 1 aborts on combat or an empty baseline; step 2 aborts in combat. Not known: whether the camera move or the mob walking took the plate off screen.

## Reevaluation before run 10
- Broke: qfa06 (run 9) was setup only: a wolf attacked (combat, Cinematic keeps plates up), the camera moved when CineMode went off and the plate left the screen (0 holders at baseline), and the player moved.
- Unknown: whether every shown holder carries exactly what Cinematic asked out of a fight; whether the late-claim hook fades late-claimed plates; whether the plate left the screen from the camera or from the mob walking.
- Covers: steps 1 and 2 now abort with a reason on combat or an empty baseline instead of failing; shots at each step. Stand completely still near mobs that stay put and don't attack.

## Answers (q5a01, run 10, 2026-12-17: 5 pass, 3 fail, setup + bar)
- Level 43 druid, Eastwind Shore, 3 Eastsea pirates, out of a fight, 2-4 FlareUI holders. Shots 183708/183713/183718/183724 reviewed: FlareUI's bars show with CineMode on and off; the CineMode-off shots add the UI and small red bars on far mobs.
- Cinematic asked 1 (no fade) for every plate, out of a fight, CineMode on: its Nameplates rows keep these plates up for this character (not known which row; plate level and kind levels now logged). So no verdict about the fade was possible.
- "Holders at full with CineMode off" FAIL was the wrong bar: FlareUI's own look is 0.8 for a non-target plate. Now: no holder carries our fade with CineMode off. Step 3 holds only plates that had a baseline to it.
- Test fix: the run turns the keep-up ticks (plateCinematic/plateAlways/plateGroup per kind) off and restores them; step 2 logs the plate level and each kind's level.

## Reevaluation before run 11
- Broke: q5a01's verdicts were wrong or empty: the 0.95 bar, and asked 1 everywhere.
- Unknown: whether, with the keep-up ticks off, Cinematic asks a fade and every FlareUI holder carries it; whether a rule row (plate:<kind>) or a tab-off kind still keeps plates up.
- Covers: step 1 logs the ticks it turned off; step 2 logs plate level and kind levels, then compares each holder with what was asked.

## Answers (qd33e, run 11, 2026-12-17: 7 pass, 1 fail)
- Q1 YES for the plate Cinematic fades: 4 holders (nameplate1-4, all hostile, all found, 0 of the ticks were on). Plate level 0, every kind level 0, yet Cinematic asked 1 for three plates and 0 for one: nameplate1 carried our fade 0, effective alpha 0, exactly what was asked. The three kept plates carried none. Shots: baseline 183948 (CineMode off) shows three pirate plates and a Shore Crawler plate; 183953 (CineMode on) shows the pirate plates and no crawler plate, the left Buccaneer's looks dimmer (not explained: asked 1 for it). Which unit nameplate1 is was not logged. 
- Why three were asked 1 with every kind at 0 is not known. Lead: the Enemies in yd row (plateAlwaysNearbyEnemies defaults true, ~30 yd) keeps the near mobs up; distances were not logged.
- Step 3 FAIL was the bar again: nameplate1 came back at alpha 1, baseline 0.8, our fade nil (FlareUI's own look moved). Now only below baseline fails.
- Shots 183943, 183948, 183953, 183959 reviewed.

## Reevaluation before run 12
- Broke: runs 9-11 each failed on something readable from the code: combat, the camera, the 0.95 bar (FlareUI's own look is 0.8), the keep-up rows. Run 11 showed one holder faded exactly as asked and three kept (asked 1) with every kind at 0.
- Unknown: why three were kept (lead: the Enemies in yd row, plateAlwaysNearbyEnemies, default on); whether every holder fades when kinds AND unit rows are off; whether FlareUI's name text fades with the holder; whether the fade survives a later NP.Claim.
- Covers (one run, 4 steps): plates (kinds and every unit row off, CineMode off baseline); fade (CineMode on: all asked a fade, all carry it, names no brighter than the plate, then NP.Claim on each holder and the fade still there); kept (Enemies in yd row on: each holder carries exactly what was asked, distances logged per plate); back (no fade of ours, not below baseline).
- Offline first: Tools/offline/flareuiplatesupport.lua, 8 checks (unitToken-only plate, hidden, alpha 1, unheld plate, standing down, a later NP.Claim refresh, a non-string unit), all pass.

## Answers (qd3fc, run 12, 2026-12-17: 10 pass, 1 fail)
- Q1 YES, all four: with the kinds and the unit rows off, Cinematic asked 0 on 4 of 4 hostile holders (Eastsea Musketeer, 2 Eastsea Buccaneer, Shore Crawler), each carried our fade 0, effective alpha 0, counted hidden. Shot 184927 shows the mobs with no plate and no name text; baseline 184922 shows all four plates. Q2/Q3 yes as before.
- NP.Claim on each holder (4 called): all 4 still carry the fade. Back: our fade gone on all 3 left, at baseline 0.8.
- Shots 184917 (rows still on): the Musketeer inside 10 yd full, the far Buccaneer dim; consistent with the Enemies in yd row (not proven: asked/inside logged only after the row was off).
- FAIL "name text": my test bug, a FontString is userdata and the check read it as a table ("no name text found"); the shot shows the names gone. Fixed.
- Control not exercised: the Musketeer (the one mob inside 30 yd) walked off before the "kept" step, so 0 plates were kept. Fix: the kept step runs first with the row left on, the run waits for a hostile (reaction <= 2) within 20 yd, and 0 kept = a fail "no near enemy". Crawler was inside 10 yd with asked 0: neutral, the row covers enemies only (not proven, kind not logged).

## Reevaluation before run 13
- Broke: run 12's name check read a userdata as a table; the control ran after the near mob left.
- Unknown: whether the row keeps a near hostile up and fades the far ones in the same moment; whether the name text is faded by the holder's alpha (shot says yes).
- Covers: step 1 waits for a hostile within 20 yd; step 2 (kept) CineMode on, row left on; step 3 (fade) row off, all fade, names, NP.Claim; step 4 back.

## Answers (qa8d2, run 13, 2026-12-17: 11 pass, 1 fail)
- Q1 YES, and the control passed on one plate: an Eastsea Buccaneer inside 10 yd was asked 1 (kept, no fade of ours) with the Enemies in yd row on, and asked 0 (our fade 0, effective alpha 0) the moment the row was turned off, same plate, same place. So that row is what kept the near mobs in qd33e. NP.Claim kept the fade. Back: our fade gone, 0.8 again.
- Shots 185411-185443 reviewed: 185421 (row on) the Buccaneer's plate full; 185427 (row off) the Buccaneer standing there with no plate and no name text; 185434 plate back. The only extra is a faint ghost text bottom right in 185434 (chat/other), not a FlareUI plate (not looked into).
- FAIL "name text": FlareUI's p.name was not found as an alpha-readable region again ("no name text found"); the shot shows the name gone with the plate. The probe now walks GetAlpha up to the holder and says "not measured" without a verdict when it can't read it. Names are judged from the shot.
- Not proven: friendly plates held by FlareUI, names-only plates (FlareUI's nameOnlyFontV1), a plate claimed late happening on its own (NP.Claim called by the test instead).
