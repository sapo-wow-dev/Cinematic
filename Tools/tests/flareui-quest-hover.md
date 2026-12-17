# FlareUI quest tracker under the mouse (Support/FlareUI.lua, Dev/FlareUIQuestHoverTest.lua)

Follows the Questie and EllesmereUI fixes (Tools/tests/questie-quest-hover.md, eui-quest-hover.md): a frame that takes the mouse but isn't inside the faded tracker.

## By code (2026-12-17)
| Frame | What it is | Verdict |
| --- | --- | --- |
| FlareUI.ObjectiveTracker.secureClick | unnamed secure Button on UIParent, laid over the quest line the mouse enters (OT.ShowSecureClick, from the line's OnEnter and a 3059 re-check); takes the mouse, not a child of FlareUI_ObjectiveTracker | AFFECTED (test below) |
| FlareUIQuestPick | named secure Button on UIParent, no size or points set, only clicked by macro from the overlay (/click FlareUIQuestPick) | fine by code: never placed, never takes the mouse |
| FlareUI_TrackerItemN | quest item buttons on UIParent, each its own managed entry on the Quests row (Support/FlareUI.lua scanner) | fine by code |
FlareUI's tracker is on in the saved profile (objectivetracker.enabled = true, WTF/Account/LORDZEPPELIN/SavedVariables/FlareUI.lua). Its namespace is the global FlareUI, so the overlay is FlareUI.ObjectiveTracker.secureClick.

## Questions
| # | Question | Client | Answer | From |
| --- | --- | --- | --- | --- |
| Q1 | Does FlareUI's click button take the mouse over a quest line so our hover for FlareUI_ObjectiveTracker drops and it fades? | forever | YES in game: the button (unnamed, a child of UIParent) had the mouse 16 of 24 samples, hovered false, tracker alpha 1.00 to 0.00 in 3 s (B82) | run q1bc2 |
| Q2 | With the button standing in for FlareUI_ObjectiveTracker (ns.hoverStandIn, set by a hook on OT.ShowSecureClick), does the tracker stay hovered and up under it? | forever | YES in game: the button had the mouse 23 of 24 samples, hovered true from the first, tracker alpha 0.17 to 1.00 in 1.5 s, then 1.00; 0 errors (B82) | run q62f7 |
