# Quest waypoint row (WoW Forever): test ledger

**Outcome 2026-12-11: CAN'T BE DONE, taken out on the user's OK.** Forever has no showInGameNavigation setting (not in its console variable list, every read nil, /console says "Unknown console command") and draws no in-world waypoint marker with a quest super tracked. Rule forever.navigation.no-showingamenavigation-cvar. Every code change below was removed; the row is retail only again, as before. The runs' steps (navcvar, navconsole, waypoint) were in Dev/QuestAreaTest.lua and are gone with it.

Goal: on Forever the quest waypoint is a Menus & Info Show in row, off to start with; ticking it (any tick or rule) also turns the game's showInGameNavigation on, the player's own value back when it goes off.
Code: Frames.lua (row, ROW_SECTIONS), Core.lua (alwaysShowWaypoint default), Effects.lua (ns.waypointCVars, row watcher), Migrations.lua (waypointRowV1), UI/Why.lua (block line)
Offline: Tools/offline/waypointrow.lua (forever + retail, ALL PASS 2026-12-11). In game: /cine debug questarea waypoint (Dev/QuestAreaTest.lua).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the game draw the marker only with showInGameNavigation on? | forever | code says yes: SuperTrackedFrame alpha from C_Navigation's state; ShortestPathForever notes the frame stays at no alpha with it off. Not seen in game | Blizzard_QuestNavigation/SuperTrackedFrame.lua; run 1 A/B |
| Q2 | Row ticked: our hold writes the setting to 1 in game (the watcher runs in the real tick)? | forever | open | run 1 step waypoint B |
| Q3 | CineMode on, Always ticked: marker up; only In combat ticked, out of a fight: faded with the setting still held? | forever | open | run 1 C |
| Q4 | Row off: the setting back to the player's value? | forever | offline yes; in game open | run 1 D |
| Q5 | The row shows on Menus & Info, nothing over its name? | forever | Menu Lab draws it (offline); in game open | run 1 E |
| Q6 | The Why line says the game's setting is off when it is? | forever | open | run 1 A |
| Q7 | Is showInGameNavigation saved per character or per account? | forever | open, not asked by this run (needs a second character) | - |
| Q8 | The setting's default on Forever | forever | NO SUCH SETTING on 1.60.1 (71346): every read and default nil, info empty, a write reads back nil; rotateMinimap reads fine alongside | runs qe059, qd2b5 navcvar |
| Q9 | Does Forever draw the marker at all with a quest super tracked? | forever | NO: Jasperlode Mine super tracked, nav frame given, state 0 (Invalid), alpha 0, nothing in 4 shots | run q2918 waypoint |
| Q10 | Does /console showInGameNavigation 1 (the user's way) set it, though our code reads nil and can't write it? | forever | NO: the game's console error "Unknown console command (showInGameNavigation 1)" | run q2918 navconsole |

## Plan tree
Q1/Q3 yes -> done; confirm run only. Q1 no (marker drawn with 0) -> the row's hold isn't needed: report. Q3 faded fails (the game's OnUpdate alpha beats our fade) -> look at how Frames.lua fades OWN_ALPHA groups; the log's alpha lines say which. Q2 no -> the watcher isn't asked on Forever: the before/B lines show held and wanted.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-11 | questarea waypoint (qe059) | Q8: the setting doesn't exist on Forever (nil) | Q1-Q6, Q9: skipped, no unfinished quest on the map (level 6 mage, Elwynn: setup, not preflighted). The hold rests on a setting Forever doesn't have: re-plan with the user before any run 2 |
| 2 | 2026-12-11 | questarea navcvar waypoint (qd2b5) | Q8 settled: Forever has no showInGameNavigation | Q1-Q6, Q9: skipped again, no quest on the map (the --needs line asked for one; not picked up). The row's hold has nothing to hold on Forever: re-plan with the user |
| 3 | 2026-12-11 | questarea navconsole waypoint (q2918) | Q9, Q10: Forever has no such setting and draws no in-world marker. Q5: the row shows on Menus & Info, clear (shot). Q1-Q4, Q6 moot (no setting) | none: the feature can't work on Forever; re-plan with the user |
