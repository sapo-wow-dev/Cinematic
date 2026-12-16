# BlizzThreatPlates support: test ledger
Goal: BlizzThreatPlates-Forever's parts on the game's nameplates fade with their plate (bug B34: its Target of Target name stayed over everyone in CineMode, a player's report, Forever, 2026-12-12; the player confirmed the cause).
Code: Support/BlizzThreatPlates.lua, ns.AddPlateAlpha (AddonSupport.lua), ns.SetPlateAlpha (Effects.lua), CanSleep (Plates/PlateSleep.lua); Dev/BlizzThreatPlatesSupportTest.lua (the ready recipe and `/cine debug btpsupport`); offline: Tools/offline/blizzthreatplates.lua (the support, `without` = taken out: must FAIL), Tools/offline/blizzthreatplateskit.lua (the test itself). Forever only.
Notes on the addon: Tools/addon-kit/addons/BlizzThreatPlates-Forever.md
Branch: addon/blizzthreatplates, kept out of the release under way (the user, 2026-12-12). The game loads the main checkout, so the in-game runs wait for the branch to be there.

## Questions
| # | Question | Client | Answer |
|---|----------|--------|--------|
| Q1 | Does each target name go with a hidden plate, and come back? | forever | YES (q192f full run, all 26 PASS): default style hidden 2222 looks, shown with CineMode off 1047; the three own styles shown and hidden; every part at its bar's strength |
| Q2 | And with only the name kept? | forever | YES (q0b35 step name: 1550 looks, 1450 target names, all with their bar) |
| Q3 | Its three own bar styles, hidden and shown? | forever | YES (q0b35: GRADIENT, ATD, JUNDIES, 60 to 930 looks each way) |
| Q4 | Do the threat numbers follow their plates in a fight, nothing blocked? | forever | YES (q0b35: threat 120 looks, all with their bar, blocked +0). Mage: no combo points |
| Q5 | Do the player's plate settings, "names only" one too, come back exactly? | forever | YES (q192f): names-only setting back as it was (1) and the addon's saved copy of it exactly (1|1|nil|nil), in q0b35, q0863, q9138, q192f. The four plate settings that q0b35 and q9138 left wrong were Cinematic's own (writing a Minions setting moves that side's pets, guardians and totems in the game; ns.ApplyCVarSet saved the moved values as the player's): fixed in Core.lua by the session 'Kit plate setup puts 4 plate settings back wrong', and q192f's 'the player's own back exactly' PASSED with it |
| Q6 | Do plates that sleep wake with its parts right? | forever | YES (q192f): 39 plates asleep with the addon on, parts hidden while asleep (537 looks); the 30 friendly players' plates woke with the game's unit frame back, the other 9 (enemy and NPC) stayed asleep; woken 1200 looks, all with their bar |
| Q7 | Does any other Cinematic feature read differently with it loaded (addon kit)? | forever | NO (qc830, judged against the none stage of the same run, a level 6 mage: 643 probes, 0 differ, 0 FAIL, no row FAIL or NOT COVERED). The first judging used the 2026-12-12 baseline, stale for this character; baseline-forever.txt now saved from this run (2026-12-16, the user asked) |

## Plan tree
- Q1 no: the log names the part and both alphas; a part never met = another call makes it.
- Q4 no: a part that refuses our code in a fight (ns.Reachable) was met too late: meet it as its plate comes.
- Q5 no: our held write has to be told apart from the player's, or the setting left alone with this addon.
- Q6 no: ns.AddPlateAlpha without `sleeps`, as for the other nameplate addons.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-16 | btpsupport (q0b35) | Q2 Q3 Q4, Q1 for the styles, Q5 names-only | crowd wait never ended (UnitExists of the plate's target says no with target names up): hidden, sleep skipped; two plate settings not back |
| 2 | 2026-12-16 | addonkit (qc830) | Q7 (after saving the baseline from its own none stage) | nothing |
| 3 | 2026-12-16 | btpsupport (q0863) | queued: Q1 default style, Q5 cvars, Q6 | |
| 3 (q0863) | 2026-12-16 | btpsupport | nothing: the crowd wait again never ended ("40 plates, 0 players"); off, hidden, sleep, back skipped | the wait counted by plate.namePlateUnitToken, nil on these plates (not proven: Judge in q0b35 used the unit frame's unit); and the screenshot shows no target name under friendly bars with CineMode off |
| 4 (q9138) | 2026-12-16 | btpsupport | Q1, Q6 parts, Q5 for the addon | the wake count (test bug, fixed), four plate settings not back (kit/plate setup, see Q5) |

## Reevaluation before run 4
- Broke: the plan said a crowd could be waited for with CineMode off. Twice the wait sat for ever: first on UnitExists of the plate's target, then on a plate unit that was nil (40 plates, 0 players). Another session since moved the wait onto a shared Steps.Need (Dev/TestSteps.lua: the unit frame's unit as a fallback, live numbers in the box, a Can't do it button). I assumed too that BlizzThreatPlates draws a target name under a full friendly bar with CineMode off; the q0863 screenshot shows none.
- Unknown: (1) whether the shared wait sees players now; (2) whether it draws a target name on friendly plates with CineMode off at all (the off step now looks once and skips, never waits); (3) Q1 default style hidden; (4) Q6 sleep and wake; (5) Q5: EnemyTotems 0 to 1 and FriendlyPlayerPets 0 to 1 not back in q0b35; q0863's start line said EnemyTotems 0 and FriendlyPlayerPets 1, so the pet one was left at 1 by q0b35 (the player's own value is not known); (6) combo points, a mage can't.
- Covers: hidden and sleep now wait for the crowd AFTER CineMode is on (the state where q0b35's name step saw 1450 target names), so one place covers (3) and (4); back covers (5) with both settings logged at each step's start. (1) shows in the log's "need crowd" lines either way; (2) in the off step's count line.
| 5 (q192f) | 2026-12-16 | btpsupport full | everything: 26 PASS, 0 FAIL | not covered: quest icons, guild name, hurt bar, combo points (a druid or rogue with points), the Legacy threat text, friendly NPC names (not on in 1.4.17.7), and any dungeon (the city and one fight only) |

## Not proven by any run
- Combo points: this character is a level 6 mage.
- Quest icons (the dungeon one too), the guild name and hurt bar of friendly players shown as names only (CineMode holds that setting at 0 when a row wants their plates), the Legacy threat text, friendly NPC names (off in 1.4.17.7): met by hooks and pinned offline only (Tools/offline/blizzthreatplates.lua).
- Retail: the addon has no retail version here.

## Errors in the full run (q192f), each with its owner
- `CinematicDev.toc:550 Error loading Dev/UncoveredTest.lua` at the first login: another session's untracked file (Dev/UncoveredTest.lua, Dev/Uncovered.lua). Not ours.
- `Dev/Uncovered.lua:36: attempt to index local 'stack' (a secret string value ...)` once in step 11 (the fight): the same untracked Dev/Uncovered.lua, another session's. Not ours, and no Cinematic file in the stack.
