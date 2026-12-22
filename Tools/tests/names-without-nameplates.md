# Names without nameplates: test ledger
Goal: with the Nameplates page off and Names on, names show in CineMode as the Names page says, and no bar shows that your own game options have off.
Code: Effects.lua (ns.NamesAlone, ns.plates.AloneNow, ns.PlateTabOff, ns.UpdatePlates), Migrations.lua (ns.NamesAloneKeep), Options.lua (the Names page's switch)
Card: Tools/audits/2026-12-12-names-without-nameplates.md
Test: /cine debug namesalone (Dev/NamesAloneTest.lua); offline: Tools/offline/namesalonekit.lua, namesalonematrix.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Can the game's plate settings be changed in a fight? | forever | NO: held from before the fight, let go after it | rule forever.cvar.secure-flag, protected reads |
| Q2 | On real plates held on only for names: does the target's name show and its bar stay hidden, others' plates too? | forever | YES: name 1.00, its bar and the 2 other plates 0.00, the mob in sight (plate alpha 1.00) | run 2 (qa929) step 2, read and shots |
| Q3 | With your own enemy plates on: name and bar both? | forever | YES | run 1 (q4ea1) step 3, read and shot |
| Q4 | As a fight starts and goes on: name still up, no bar? | forever | YES, at 0.3 s and 1.8 s | run 1 (q4ea1) step 4, read and shot |
| Q5 | After it, CineMode off: your own plate settings back, nothing left up? | forever | YES | run 1 (q4ea1) step 5 |
| Q6 | Dungeons and raids | both | not this feature: it stays off there, as before | namesalonematrix |
| Q8 | Names switched off, or its row, in a fight: no bars flash up | both | offline: held till the fight ends | namesalonematrix, ways namesofffight and rowofffight |
| Q9 | The Names page's line for names held back ("Yes, add it", 2026-12-12): up, clear of the rest, its button lets names go and the line leaves? | forever | YES: the page stays open, the line goes, the plates are held 0.5 s after the press | run 1 step 1 (its place), run 2 (qa929) step 1 |
| Q7 | Retail | retail | the same code, offline only; asked in game when the user brings it up | namesalonematrix, namesalonekit |

## Plan tree
Q2 bar seen: the hide misses real plates on this path: the shot and the log's alone/levels lines say which part. Q4 bar flashes at 0.3 s: the hand over at the fight's start (ns.ShowPlatesNow) needs the alone check. Q5 setting still on: what FORCED_PLATE_CVARS held, in the log's yours line.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q4ea1) | 2026-12-12 | namesalone | Q3, Q4, Q5, the line's place; 13 pass, 1 fail | Q2's name: one read 2 s after the target, with no word on whether the mob was in sight (a name alone hides out of sight): the test's fault. Q9's press: the "line gone" check also passed with the window closed, nothing logged what closed it, no check that plates were held, and no hands-off box was up (the player was running): the test's fault. Not reproduced offline: Tools/offline/namesalonewake.lua, the real tick, saved settings too, holds the plates within 0.2 s. |
| 2 (qa929) | 2026-12-12 | namesalone (2 of 5 steps) | Q2, Q9; 8 pass, 0 fail, 0 errors | Not known: what closed the window in run 1, and why no plates were held in the 4 s after its press; why its name read 0. Neither came back here nor offline; since run 1 the button also bumps the settings itself. |

## Step follow (2026-12-13): Respect Blizzard setting, and the game's nameplate keys
Run in game 2026-12-14 (q4df6, Forever, merged dba49147): 38 pass, 0 fail, errors +0, blocked +0; all four shots match their verdicts. The keys (enemy, friendly, all) turn your own over, out of a fight and in one, and the last message is the right one. Not known: click-through of a held back plate in a fight (the test doesn't read it), retail (not run). Plain run = this step alone. The three keys are pressed by the test, out of a fight and in one; rehearsed offline (namesalonekit.lua, 54 pass). Open too: do the keys' messages end up right over the game's own. Open: does a held back plate stay click-through in a fight; does the name show on it (offline: yes).

Run in game 2026-12-15 (q8566, Forever, after a900ff14: Respect Blizzard setting on for everyone): 39 pass, 0 fail, 1 skip; errors +0, blocked +0; all 4 shots match their verdicts (own off: no bar; enemy key: bar; fight: the name alone; own on: bar). Answered: a held back plate takes no clicks in a fight (1 plate read, 0 of 1 take clicks); plate settings are OPEN in a fight on Forever per ns.CVarFightStops (enemies false, friendly false). Not known: why that sits beside Q1 (held from before the fight); the friendly key hiding and showing a group member bar: SKIPPED, nobody in a group (offline only, namesalonekit 65 pass); only one held plate was read for clicks; retail (not run, no retail settings export on disk).

Run 3 (q21dc, same code): 39 pass, 0 fail, 1 skip again: the state line said group 0, so the friendly key group-member part skipped a second time (shots reviewed, all match). Skip text now names the cause (this commit).

## Reevaluation before run 4
- Broke: runs 2 and 3 both skipped the friendly key group-member part: the state line said group 0 both times, and run 3 was queued without checking the group first (the skip text could not tell not-grouped from no-plate-in-view; it can now). Run 1 (38 pass) and the offline kit already settle the enemy side on Forever.
- Unknown: (1) does the friendly key hide/show a group member bar on Forever with the box ticked, and leave it with the box unticked (needs a real grouped player in view; not asked in this run); (2) in a retail follower dungeon (NPC group, friendly plates locked), is the enemy target bar held back with the boxes ticked and yours off, and shown with them unticked; (3) do plate settings change in a fight on retail; (4) do held plates take no clicks there; (5) what retail key code does a nameplate key run (no retail export on disk), so the keys are not pressed there; (6) why Forever reports plate settings open in a fight while Q1 says held.
- Covers: run 4 (dungeonplates realfollow, retail) answers 2, 3 and 4 only where the unticked bar shows (else it skips the bar and clicks verdicts and says so); it logs the group roster and open/locked plate counts. It does NOT answer 1 (a group, Forever), 5 (keys not pressed) or 6.

Run 4 (q75d0, retail 12.1.7, a follower dungeon, dungeonplates realfollow): 2 pass, 1 FAIL that was the test's fault (it read "no plate" as not held back); errors +0, blocked +0; both shots reviewed. Answered: ticked with yours off = 0 plates (nameplateShowEnemies 0, EnemyNPCs held); unticked = 5 open plates (and 5 with the locked ones), the target bar 1.00, enemy bars in the shot. The group: 5 members, party1-4 NPC (GUID type Vehicle). Plate settings are OPEN in a fight on retail (CVarFightStops false, both). The game key messages exist on retail (NAMEPLATES_MESSAGE_ENEMY_ON). Not known: held plate clicks (no plate to read ticked); the retail key code (keys not pressed); the friendly side (locked plates) not read. Verdict fixed (no plate counts as held); not rerun.

## Reevaluation before run 5
- Broke: nothing in runs 1 to 4 was wrong about what they read; they never asked the new question. The user found the Names page's Target "Names" row dimmed with the game's name options on (it goes by UnitNameFocused, 0 by default, no checkbox in the game's Options). Plan: Tools/follow-game-logic-plan.md.
- Unknown (the probe's questions): (1) with plate OFF and name ON, CineMode off, out of a fight: what does the game draw over the target (shots; no plate frame to read)? (2) the same four combos (plate on/off x name on/off) with CineMode on: bar and name levels we give the target's plate, boxes ticked and unticked; (3) UnitNameFocused 0 vs 1 with plates and names off: does the game or we draw the target's name. Not asked: friendly kinds (need a second player), retail (the user says the day), a fight.
- Covers: the new step "truth", read only (no changes to what players see); the plain run is this step alone (follow marked proven). It does NOT answer friendly kinds, retail, or in a fight.

Run 5 (qce15, Forever, step truth, Elwynn, a Forest Spider far off): 0 pass, 1 FAIL that was the test's fault (it counted a missing plate as an unread setup: 9 of 10; fixed to count setups with the mob still targeted); errors +0, blocked +0; shots reviewed (zoomed on the mob). Answered: (1) plate off + name on, CineMode off: the GAME draws the mob's name alone over it (red "Forest Spider", no bar); both off: no name over the mob. (2) CineMode on, plate off + name on, boxes ticked: our target plate is up, bar 0.00, name 0.00: the name is NOT drawn out of a fight (the user's bug, shot 130042 shows none). Plate on: bar 1.00 and name 1.00 in every state. (3) UnitNameFocused 1 with plates and names off: no name over the target (CineMode off and on): it is not the target's option. Not known: the focus unit with it on (not tested); boxes unticked rows (no plate for 3 of 4 reads: the mob left sight, mid-run); friendly kinds, retail, a fight.

## Reevaluation before run 6
- Broke: run 5 (qce15) read right but had two weak points: its own count verdict failed on a missing plate (test fault, fixed), and the mob was ~35 yd off so no name in the shots was readable without zooming (the step now asks for a mob within 20 yd).
- Unknown (this run's questions): on the BUILT code (Plates/FollowGame.lua follow.Shows, Effects.lua target name by kind), boxes ticked, a close hostile mob out of a fight: plate on -> bar; plate off + name on -> the name alone, no bar (was 0.00 in run 5); both off -> nothing; UnitNameFocused 1 with both off -> still nothing. Not asked: friendly kinds (second player), retail, a fight (the fight name path is the old one for enemies), the unticked reads (no verdicts).
- Covers: step truth now has verdicts for the ticked combos (7 total). Offline: followgametruth.lua (214 cells, both clients), namesalonekit (72 pass). It does NOT answer friendly kinds, retail, or in a fight.

Run 6 (q211c) stopped by the user at the ask: a boar ~8 yd off, targeted, in plain view, and the step still waited: the TEST's fault (its distance check ns.UnitWithinYards("target", 20) answered false: that function asks the nearest spell's range ring, not a gauge). Check removed; the prompt alone asks for a close mob.

Run 7 (q7cea, Forever, step truth on the BUILT code, a Stonetusk Boar ~8 yd off): 4 pass, 1 FAIL that was the test's fault (the boar was killed by another player after 4 setups, so the target was gone; the verdict now skips then); errors +0, blocked +0; shots reviewed. Answered, boxes ticked, out of a fight: plate on -> bar 1.00 (both name states); plate off + name on -> CineMode off: the game draws "Stonetusk Boar" over it, CineMode on: ours name 1.00, bar 0.00 (it was name 0.00 in run 5: the bug, fixed); both off -> name 0.00, bar 0.00, no name in the shot. Not known: the unticked boxes and UnitNameFocused 1 on the built code (the target was gone for those; offline cells cover them, followgametruth), friendly kinds, retail, a fight.

## Friendly key report (2026-12-20)
A player: "I cannot turn off friendly player nameplates with Shift-V again" (version, client not given).
| Q10 | With Respect Blizzard ticked, the friendly key takes a friendly player's bar off and back, CineMode on and off? | forever | YES on a test setup: bar gone and back, CineMode on, off and on again; 8 pass, 0 errors (retail not run; box unticked not this step) | run q5fd6 step 8, log and shots |
The follow step's friendly-key bar part was skipped in every run (no group), so this was never seen in game.
Plan tree: all pass: not reproduced on defaults here, ask for /cine log. CineMode-on fail: the log's held / yours line says which hold kept it.

Run q5fd6 (2026-12-20, Forever 71542): the player's report not reproduced here yet; asked for /cine log.
