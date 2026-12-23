# Bag click taint: test ledger
Goal: a right-click on a bag item (a potion) in a fight is never blocked as Cinematic's (player report, bug list B140, 2026-12-23: "blocked from performing an action only permitted by the Blizzard UI", fine from an action bar)
Code: Dev/BarTaintTest.lua step bagclick (/cine debug bartaint bagclick); suspects Camera/ShoulderCam.lua:1727-1741 (CloseAllBags, then again from a hook), QoL/Reload.lua:122 (the restore's OpenAllBags), QoL/MenuWheel.lua:616 (CloseAllWindows), QoL/CenterPanels.lua:1136
Related: Tools/tests/game-window-open-taint.md (Q3: OpenAllBags from the restore left the bars clean, q1e62)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the game's click path read any field Cinematic wrote? | forever | no write found in our code: only hooksecurefunc, HookScript, our own frames; Blizzard keeps bagID off taint (ContainerFrame.lua:1838) | code audit, 2026-12-23 |
| Q2 | Does CloseAllBags from our code (Shoulder Cam talk close) leave a bag-click field ours? | forever | open | run 1 bagclick, scenarios 1 and 3 |
| Q3 | Does the bags' open from our code (reload restore) leave one ours? | forever | open (q1e62 only scanned the bars, not the bag click path) | run 1 bagclick, scenario 2 |
| Q4 | Does OpenAllBags + CloseAllWindows (Menu Wheel's Game Menu slot) leave one ours? | forever | open | run 1 bagclick, scenario 4 |
| Q5 | After all of them, is a real right-click on a bag item blocked? | forever | open | run 1 bagclick, the click |
| Q6 | Retail: same | retail | open: no retail export of the game's UI code here; the player's client is unknown | waits for their /cine log |

## Plan tree
Q2-Q4 a field ours -> the culprit is that call: replace it (a secure close, or wait for the player's own close), then confirm with the same step. Q2-Q4 none, Q5 blocked -> the taint is not in a field we can scan: scan wider (EventRegistry, item button mixin), read the blocked line's stack. Q2-Q4 none, Q5 fine -> not reproduced with these features; the player's /cine log names theirs.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-23 | bartaint bagclick (qd144, Forever, 1/1) | Q1 refined: before any of our four calls, ContainerFrame1-5.size were already written under Cinematic's taint (the player's own bag open came after a session of tests, with reloadKeepWindows on, whose restore runs OpenAllBags, QoL/Reload.lua:127). The step aborted on that, so Q2-Q5 stayed open | The test's fault: a clean start was demanded, the finding itself was the start state. Next: continue, click once at this start state (A), run the four calls, click again (B) |
| 2 | 2026-12-23 | bartaint bagclick (q8e93, Forever, 6/2) | Q3 YES: ns.ReloadOpenWindows({ bags = true }) (the restore's OpenAllBags, QoL/Reload.lua:127) left 287 item button fields ours: Items, item.containerFrame, count, isExtended, itemContextMatchResult, matchesSearch (plus ContainerFrame1-6.size already ours at the start). Q2 NO: CloseAllBags from our code adds 0. Q4 NO: OpenAllBags + CloseAllWindows adds 0. Q5 (out of a fight): a right-click on a bag item was NOT blocked, at the tainted start (A) and after all four (B) | Q5 in a fight (the player's case). The clicks were out of combat, where Forever lets a tainted click through. Next: bagfight |
| 3 | 2026-12-23 | bartaint bagfight (q6603, Forever, 1/0) | Restore's bag open left 297 bag fields ours (incl. ContainerFrameSettingsManager.bagsShown). The step PASSED but proves nothing: it woke 1.2 s after the ask on UNIT_SPELLCAST_SUCCEEDED, spell 172 (the warlock's Corruption), not a bag click | The test's fault: the wake event could be any spell of the fight. Next: wake only on the game's ContainerFrameItemButton_OnClick (a post-hook) or a blocked action |
| 4 | 2026-12-23 | bartaint bagfight (q99bd, Forever, 1/0) | Q5 NO on Forever: bags opened by ns.ReloadOpenWindows (296 bag fields ours, incl. item count / itemContextMatchResult / ContainerFrameSettingsManager.bagsShown and ContainerFrame1-5.size), then one real bag right-click IN a fight (combat true at the click, 1 click seen by a post-hook on ContainerFrameItemButton_OnClick, 0 blocked). One dev line: safety x1 "Tooltip player unit: a secret value was skipped" (UI/TooltipParts.lua:382 via ns.NoteSecretSkip, a designed once-a-session note, not a fault, nothing to do with bags) | Q6 retail, and the player's own setup: not testable here (no retail UI export, player's client and features unknown). Next: the player's /cine log |

## Reevaluation before run 4
- Broke: the assumption that a spell event or cooldown event means a bag click (q6603 passed on the player's own Corruption); runs 1 to 3 never saw a counted bag click in a fight.
- Unknown: whether a bag click in a fight is blocked with the restore's fields ours (Q5, Forever); whether retail differs (Q6: no retail export, player's client unknown); whether the player has reloadKeepWindows on (their /cine log).
- Covers: bagfight now counts clicks through a post-hook on ContainerFrameItemButton_OnClick and blocked actions through the kit's counter, so a pass needs a seen click; it answers Q5 on Forever. It can't answer Q6 or the player's setup: those wait for their /cine log.
