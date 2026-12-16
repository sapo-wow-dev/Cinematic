# Quest glow lock on Forever: test ledger
Goal: the quest object glow's lock finds its plate on Forever (plates have no namePlateUnitToken), and a quest object like the Fishing Trap for A Net Disaster gets a glow.
Code: Visions/QuestGlow.lua (LockedPlate, UnitOf, QuestReason, ns.QuestGlowLockProbe/Why/Facts), Dev/SoftTargetTest.lua step lock (/cine debug softtargetkbm lock), Tools/offline/questglowunitof.lua, questglowlockkit.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does LockedPlate find the locked plate by plate.UnitFrame.unit? | forever | offline yes (fails on the old read); in game NOT seen: no glow ever came | questglowunitof.lua, questglowlockkit.lua |
| Q2 | Why does no glow come for the Fishing Trap (A Net Disaster, 4/7 Half-Eaten Fish)? | forever | open: soft target "Fishing Trap", object true, quest needs objects, switch on, reason nil (counts nil) | q33db skipped, qa75b 10 lines |
| Q3 | Which of cursor, UnitIsRelatedToActiveQuest, name vs objective, tooltip says it is a quest object, as the game answers while it is soft targeted? | forever | NONE of our four: cursor Crosshair_UnableInteract_64, UnitIsRelatedToActiveQuest false, name not in the objectives ("4/7 half-eaten fish"), C_TooltipInfo.GetUnit data nil | qad88 |
| Q4 | Which way of reading the game's own tooltip for the object works? | forever | ONLY the shown GameTooltip's lines (Fishing Trap / A Net Disaster / 4/7 Half-Eaten Fish); GetHyperlink(unit:guid) no data, private SetUnit 0 lines, GetUnit nil | qcd40 |
| Q5 | With QuestInGameTooltip, does the glow come in game and does the lock find the plate? | forever | open: built e029d04f, offline questglowtooltip.lua | run 6 |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q33db | 2026-12-16 | softtargetkbm lock | nothing (skipped by hand after 43 s) | no reason logged for the missing glow |
| qa75b | 2026-12-16 | softtargetkbm lock | the soft target is "Fishing Trap", an object, quests need objects, counts nil | not which check should say yes: only a summary line |
| q7e60 | 2026-12-16 | softtargetkbm lock | nothing new: the facts were asked at the end of a 12 s wait when nothing was soft targeted | the facts must be read while the trap is soft targeted |
| qad88 | 2026-12-16 | softtargetkbm lock | Q3: none of our four checks sees the trap as a quest object | how to read what the game's tooltip says about an object (Q4) |
| qcd40 | 2026-12-16 | softtargetkbm lock | Q4: only the shown game tooltip's lines carry the quest line | the fix itself (Q5) |
| q1396 | 2026-12-16 | softtargetkbm lock | nothing: soft target none and 0 plates up for the whole 12 s, so the fix was not exercised | the 12 s clock ran from the prompt, not from a soft target (fixed: 12 s from the first pick, up to 45 s to get one) |
| q8275 | 2026-12-16 | softtargetkbm lock | the Fishing Trap picked, cursor Interact (in range), the game's tooltip NOT shown this time (it was in qcd40), so no glow: QuestInGameTooltip needs the tooltip up, which is not always | the lock read was tied to the glow coming: split (run 8 reads the lock for any picked object with a plate; glow only logged) |

## Reevaluation before run 4
- Broke: the plan assumed the lock step would see a glow come and then test the lock. The glow never came: the trap is not recognized as a quest object, a gap older than the plate-unit fix. And the facts dump came too late, after the soft target had gone.
- Unknown: (1) the game's answers for the trap while soft targeted: cursor, UnitIsRelatedToActiveQuest, name against objectives, tooltip lines (Q3); (2) whether the lock then works with a glow (Q1); (3) whether the trap is a quest object by any check we have at all.
- Covers: run 4 logs the facts at the 5 s lines while a soft target exists (twice), so Q3 and unknown 3 are answered by the log; Q1 only if the trap then counts, which it cannot until a fix exists, so Q1 stays offline-proven.

## Reevaluation before run 7
- Broke: run 6 (q1396) tested the fix with no soft target at all: the 12 s clock started at the prompt, and nothing was picked in it (0 plates up). The fix itself was not exercised, so it is neither shown working nor failing in game. Offline it passes (questglowtooltip.lua).
- Unknown: (1) whether the glow comes for the Fishing Trap with the game tooltip fix (Q5); (2) whether the lock then finds its plate by the frame's unit in game (Q1); (3) whether a different object's tooltip with the same objective line could match (not tested).
- Covers: run 7's step waits up to 45 s for a pick and then 12 s of glow, so Q5 and Q1 are answered by one pass or by the facts of a fail; (3) is not covered: it needs a second object, not near.

- Run 8 (2026-12-16): the lock read no longer needs the glow. The glow for the Fishing Trap is a separate open question (Q6): the game's tooltip was shown in qcd40 and not in q8275, same soft target; why is not known (a mouse over the object in qcd40 is a guess, not checked).

## Answers since (2026-12-16, appended: the rows above are the questions as asked)
- Q1: YES in game. q69e8 PASS: a real Forever plate has namePlateUnitToken nil and UnitFrame.unit nameplate1, and the lock's plates-list search found it as nameplate1. (Offline: the old read fails, the new one passes.)
- Q5: YES when the game's tooltip is up for the object: q69e8 glow shown true, counts "game tooltip". Not when it is not up (q8275).
- Q6 (new, open): why the game's tooltip is up for the Fishing Trap in qcd40 and q69e8 but not in q8275: NOT KNOWN. A mouse over the object is a guess, unchecked.
- q69e8 (run 8): Q1 yes, Q5 yes with the tooltip up; 1 PASS, glow shown.
