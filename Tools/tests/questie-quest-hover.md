# Questie quest tracker under the mouse (Support/QuestieTracker.lua, Dev/QuestieQuestHoverTest.lua)

Follows the EllesmereUI fix (Tools/tests/eui-quest-hover.md): a frame that takes the mouse but isn't inside the faded tracker.

## By code (2026-12-17), the other quest trackers
| Addon | Frame taking the mouse outside the tracker | Verdict |
| --- | --- | --- |
| Questie (Forever) | Questie_QuestLogButton: secure button on UIParent laid over the quest title under the mouse (TrackerQuestLogButton.Attach, SetPropagateMouseMotion) | AFFECTED (test below) |
| Questie item buttons | Questie_ItemButtonN: UIParent child in a fight / when collapsed, the line's child otherwise; each is its own managed entry on the Quest tracker row | fine by code |
| OneMoreQuest | tracker, item buttons (own managed entries), tooltips owned by rows; Wowhead link popup and report open by click | fine by code |
| Polestar / Polestartrackerdock | guide window and dock frames are the tracker's children or fade by the tracker's alpha; its UIParent buttons are rows of their own | fine by code |
| Guidelime | main window children (target / item buttons); popups are centered modals opened by click | fine by code |
| RestedXP (RXPGuides) | RXPFrame children; item / target windows are rows of their own | fine by code |
| DaylightUI_Quests | item holder is a managed entry; the details card (UIParent button) opens by click, not hover | fine by code |
| HorizonSuite, ClassicUIForever | not installed | not tested |
| The game's ObjectiveTrackerFrame | block buttons and POIs are children; own case in IsEntryHovered | fine by code (retail not run) |

## Questions
| # | Question | Client | Answer | From |
| --- | --- | --- | --- | --- |
| Q1 | Does Questie's Questie_QuestLogButton take the mouse over a quest title so our hover for Questie_BaseFrame drops and it fades? | forever | YES in game: the button had the mouse 23 of 24 samples, hovered false, tracker alpha 1.00 to 0.00 in 3 s (B81) | run qe867 |
| Q2 | With the button standing in for Questie_BaseFrame (ns.hoverStandIn, set at its first Attach), does the tracker stay hovered and up under it? | forever | YES in game: the button had the mouse 24 of 24 samples, hovered true from the first, tracker alpha 0.37 to 1.00 in 1.25 s, then 1.00; 0 errors (B81) | run qca99 |
| (q1404 stopped on setup: Questie ran without QuestieDB and QuestieTrace, 6 load errors of its own, no tracker; the test now lists both) | | | |
| (q4ea9 stopped: Questie loaded fine but its tracker is off in your saved settings, trackerEnabled = false: no Questie_BaseFrame; the test now runs the Questie ready recipe, which turns it on, reloads and puts it back) | | | |

## Reevaluation before run 4
- Broke: run 1 (q1404) stopped on setup, QuestieDB and QuestieTrace off; run 2 (q4ea9) stopped on setup, the tracker off in the saved settings (trackerEnabled = false); run 3 (qf288) ended at the recipe's Reload because it sat in the LAST (only) step, so no hover step ran. Nothing yet about the bug itself.
- Unknown: Q1 only. Not known: whether the recipe's reload now resumes at the next step.
- Covers: two steps, ready (turns the tracker on, reload, tracks a quest) then hover (verdict: the click button had the mouse, and hovered/alpha stayed up).
