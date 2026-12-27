# Gains card: test ledger
Goal: one small card at the bottom that shows what you gain, one thing at a time.
Code: Visions/GainsCard.lua (CardsPage.lua's Gains tab); offline Tools/offline/gainscard.lua;
in game Dev/GainsCardTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | The game's own loot / reputation / skill formats read by our patterns? | forever | YES | run 1 step 2 |
| Q2 | Beside the default bars: the card in the right corner, clear of them? With CineMode on? | forever | YES | run 2 |
| Q3 | The tooltip in its place: card out of sight, turn waiting? | forever | YES | run 2 |
| Q4 | A real loot comes up on the card? | forever | YES | run 2 |
| Q5 | Are loot lines secret in a dungeon fight (nothing read then)? | both | open: needs a dungeon; not asked of run 1 | - |

Batching (Tools/gains-batching-plan.md), for /cine debug gainsflow:

| Q | Question | Client | Status | Proof |
| --- | --- | --- | --- | --- |
| Q6 | Does a vein's every tap come from the same node, and is its end told? | forever | yes, same GameObject all 4 taps; no end event seen | q93dd |
| Q7 | Is GetRemainingRecasts right through a craft run and after a stop? | forever | open: nothing crafted | - |
| Q8 | Do mailed items print a loot line, or only change the bags? | forever | open: no mail opened; the build counts bags, either way works | - |
| Q9 | Time from a fight's end to its loot, and between two veins? | forever | loot from 0.25 s before the fight ends to 9 s after, never 3 s apart; only one vein | q93dd |
| Q10 | Is one line said after the quiet time, not before? | forever | yes | qcaed |
| Q11 | Does a real loot or gather come up on the line? | forever | yes | qcaed |

Lanes (2026-12-21, after run 8): each kind its own piece and color, newer tallies to the left.

| Q | Question | Client | Status | Proof |
| --- | --- | --- | --- | --- |
| Q12 | With the game's real text widths, do the lanes sit side by side, none over another, all on the screen, in their colors? | forever | colors yes; q494b: three pieces shared one lane 552 wide in 516 of room, its word off the screen. Now a piece with no room waits: open | q494b |
| Q13 | Does a line fade out over its last 0.25 s (part way faded seen, near invisible at the end), and is the lane back at full alpha when reused? | forever | YES: alpha 0.83, 0.62, 0.40, 0.18 over the last 0.25 s, then hidden at alpha 1 | q3759 |

Mail (2026-12-25, the user: "can the gains card show when you get money from mail?", the game's own "You gained" line in the shot, no card seen). Built to since run 6, never seen in game.

| Q | Question | Client | Status | Proof |
| --- | --- | --- | --- | --- |
| Q14 | Does mail money come up on the card once the mailbox closes, and if not, which part fails: MAIL_SHOW / MAIL_CLOSED not sent or in another order, the money late, or something in the card's place? | forever | NO: MAIL_CLOSED never came, only PLAYER_INTERACTION_MANAGER_FRAME_HIDE 17. The card waits for MAIL_CLOSED, so it thinks the mailbox is open ("window" in the way 12 s later) and every later gain is held until a loading screen. Fixed 2026-12-25 (uncommitted): the card also closes a window on PLAYER_INTERACTION_MANAGER_FRAME_HIDE (mail, merchant, trade, banks); YES with the fix: the line came 1.8 s after the close, nothing held after | qf441, q96e4 |

Long lines and the picture (2026-12-27, a player: five French goblin factions at once ran off the screen, B252; the Gains tab's picture showed the line bottom right, B253). Both fixed, uncommitted; offline: gainscard.lua, cardpage.lua.

| Q | Question | Client | Status | Proof |
| --- | --- | --- | --- | --- |
| Q15 | With the game's text widths, do five reputations stay on the screen, at the starting spot and dragged left, the rest as "+N more"? | forever | YES: one name and +4 more (left edge 142), two and +3 more (left edge 58) | qd4ee |
| Q16 | Does the Gains tab's picture have its line where the real one comes up, at the starting spot and dragged? | forever | YES: 0.27 across in both, 0.60 in both | qd4ee |

## Reevaluation before run 10
- Broke: the lanes plan assumed a shared lane would be short enough; with the game's widths it was wider than the room left of the bars, and the offline stand-in's widths never showed it. Its second shot also came after the lanes had gone.
- Unknown: with waiting instead of sharing, does items + money sit beside each other on screen and does the skill piece come on the next turn?
- Covers: the bars and cine steps only (tooltip and tally passed in q494b). Offline now checks that nothing is off the screen and every piece gets a turn.

## Reevaluation before run 7
- Broke: run 6 judged two things with a bare PASS / FAIL and logged nothing about why: the Gains tab not up 1 s after opening it by name, and the card not out of sight with the tooltip in its place. Both passed in q1e5f.
- Unknown: what settings page is up when the open by name misses (and whether 1 s more shows it); what InTheWay, the tooltip's shown, alpha and edges say while the card should be hidden.
- Covers: both, in the tab and tooltip steps alone, each with its readings logged. Nothing else is asked again: Q10 and Q11 passed. Not covered: crafting and mail (no way to make them here without the user's materials and mail).

qcaed (2026-12-21): 20 pass, 2 fail. Q10 yes (four gains 1.5 s apart, one line after 3 s quiet). Q11 yes (Silk Cloth, 2s 83c, 342 XP on one line). The Roll Vision errors at 11:01:20 were before the run; its own session fixed them at 11:02.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-21 | /cine debug gainscard (q46a7) | Q1 yes: all five formats read | Stopped in step 3: the test's own log line (InTheWay returned no value). The tab opened by name showed Events in the shot. |
| 2 | 2026-12-21 | /cine debug gainscard (q3216) | Q2, Q3, Q4 yes: 13 pass; the tab opens by name | Shots: Items dropdown blank, card over the letterbox bar's edge, '1 other items'. All fixed offline; steps 1 and 4 confirm the first two |
| 3 | 2026-12-21 | /cine debug gainscard tab cine (qbcb3) | Dropdown reads All; the card sits inside the letterbox bar: 3 pass | None. '1 other items' is pinned offline (gainscard.lua), not asked again in game |

2026-12-21, after run 3: the user turned the boxed card down (not our card style, and it must sit left of
bottom-center bars). Redrawn as one line with no box, left of the bars. Run 4 (q1e5f) asks only that.
| 4 | 2026-12-21 | /cine debug gainscard full (q1e5f) | 15 pass; the line ends left of bar 1 (997 of 1011), in the bottom bar with CineMode | With the gryphons showing: none were up (offline only). A real loot (Iron Ore) showed |
| 5 | 2026-12-21 | /cine debug gainsflow (q93dd) | Q6, Q9 (one vein, two fights with loot and skinning; chat lines plain outdoors) | Q7, Q8: no crafting or mail in the run |
| 6 | 2026-12-21 | /cine debug gainscard (qcaed) | Q10, Q11: 20 pass | 2 FAILs with nothing logged about why (Gains tab by name; card under the tooltip) |
| 7 | 2026-12-21 | /cine debug gainscard tab tooltip (qffde) | 5 pass, tab by name up at 1 s | The tooltip passed with CineMode off; the fail was with CineMode on, which this step didn't turn on. The tab miss didn't recur |
| 8 | 2026-12-21 | /cine debug gainscard tooltip (qd756) | 3 pass with CineMode ON: the tooltip is visible there and the card gets out of its way (shot) | Why runs 6's two checks failed: neither recurred, cause unknown (CineMode alone is not it) |
| 9 | 2026-12-22 | /cine debug gainscard fadeout (q3759) | Q13: 6 pass | None |
| 10 | 2026-12-25 | /cine debug gainscard mail (qf441) | Q14: no, and why | Whether trade, merchant and bank closes come on Forever (MERCHANT_CLOSED seen 2026-12-09): the fix covers all of them |
| 11 | 2026-12-25 | /cine debug gainscard mail (q96e4) | Q14 yes with the fix: 2 pass | Merchant, trade, bank and retail: offline only |
| 12 | 2026-12-27 | /cine debug gainscard long (qd4ee) | Q15, Q16 yes: 6 pass, all four shots looked at | Retail: offline only |
