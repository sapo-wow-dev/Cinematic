# Dungeon cleared card: test ledger
Goal: the dungeon's name big, First clear or Best time over it, time, bosses and deaths under it, all of them right.
Code: Visions/CardMoments.lua (the run, ClearedCard), Visions/CombatVision.lua (ns.EncounterIndex), Visions/CardOptions.lua,
Migrations.lua (clearedWordsKeptV1), Dev/ClearedCardTest.lua, Tools/offline/clearedmatrix.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | The run through a death run back, /reload, disconnect, crash, reset, another dungeon | both | yes offline | clearedmatrix (50 checks) |
| Q2 | Does the Journal hold any dungeon's bosses, asked by the dungeon from anywhere? | forever | NO: 0 of 26, no tiers | run 1 step 1, rule forever.encounterjournal.empty |
| Q3 | The card on screen: 15% up, a long name fits, VICTORY ACHIEVED as before in the middle | forever | YES, all three | run 1 step 2, 5 shots |
| Q4 | Its rows on the page, clicked | forever | YES, 15 of 15 | run 1 step 3, 3 shots |
| Q5 | ENCOUNTER_END for a dungeon's every boss; LFG_COMPLETION_REWARD at its end | forever | open | needs a real dungeon: the user's next run, no trip asked: the dev copy logs it by itself ("cleared" lines) |
| Q6 | Another list of bosses: the group finder's dungeons (GetLFGDungeonEncounterInfo) or the instance's own (GetInstanceLockTimeRemainingEncounter)? | forever | the finder's NO: 76 entries, each one boss "No Longer in Use" (the run's PASS was the test's fault, fixed). The instance's own: open | run 2 step 4; in a dungeon: the dev copy's log |

## Plan tree
Q2 yes -> done but for Q5. Q2 no -> the card comes by the dungeon finder's reward only, or from a list of last bosses of our own (the
user's call): run 1 logs the maps asked.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-28 | /cine debug clearedcard (qde91) | Q2, Q3, Q4: 40 pass, 1 fail (Q2's no), errors +0 | Q6: the Journal's no raised it; it should have been probed beside it |
| 2 | 2026-12-28 | /cine debug clearedcard (qec38) | Q6's finder half: no, errors +0 | Q5, Q6's other half: need a real dungeon |

## Plan after run 1
Forever's own files leave the group finder out, so its reward is not expected there: as built, the card can't come on Forever.
Q6 finder yes -> the last boss is its list's last, by name. Only the instance's own -> the same, read in the dungeon. Neither -> a list
of last bosses of our own, by encounter ID, filled from the dev copy's log (the user's call).

## Forever's last bosses (2026-12-28, the user: "Add the list")
CardMoments.lua's LAST_BOSS: 25 old dungeons and raids by instance map and encounter ID (wiki DungeonEncounterID). Open, from the
dev copy's "cleared" log lines at a real dungeon (Q5): that Forever fires ENCOUNTER_END there and with these IDs. The wiki says Classic's
old clients fired them in raids only; Buffy's LibGroupBuffs notes ENCOUNTER_START in Lower Blackrock Spire on Forever (and no END for
Mor Grayhoof). To add when seen: the Stockade, Hall of Thanes, Ruins of Lordaeron, Excavation Site: Wetlands, City of Dalaran, The Drowned
City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold, The Shaper's Terrace.
Checks: Tools/offline/clearedmatrix.lua ("our list: ..."). Next run: none by command; read the log after a real dungeon.
