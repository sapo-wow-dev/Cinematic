# Party & Raid cards: test ledger
Goal: In a party / In a raid cards that name who draws the frames and set them with one Show pick.
Code: UI/GroupFrames.lua, Options.lua (the party, rsparty and raid sections), Support/*.lua stand-ins

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | (old) Picks write, read back and Undo | offline | dropped 2026-12-20: the card has no picks now, the default Show in rows | redesign |
| Q2 | Cards name the drawer; buttons fit in the real window | forever | open | run 1 step 1 |
| Q3 | Frames found on screen in a group (IsVisible + unit) | forever | open | run 1 step 3 |
| Q4 | Always shows and Never fades the frames found | forever | open | run 1 step 4 |
| Q5 | Why line reads well in a group | retail | yes | run 4 (q612f) step 3, shots 160410 / 160422 |
| Q6 | ElvUI / EllesmereUI header frames found | forever | open | run 1 with that addon on; offline can't |
| Q7 | Can an addon write Edit Mode's Use Raid-Style Party Frames in a custom layout (SaveLayouts + SetActiveLayout), and does it apply at once? | retail | YES, applies at once (custom layout CINE_RETAIL_FOREVER_LAYOUT) | run 5 qf4f4 step 3; rule retail.editmode.raidstyleparty-writable |
| Q8 | A preset layout refuses without writing, and the card says so | retail | OPEN: the active layout was a custom one, so the preset refusal only ran against the fake Edit Mode (partytagmatrix.lua). Needs a run on a preset layout | run 5 |
| Q9 | The card's tick: warning names the setting, Cancel changes nothing, Accept writes and the card follows | retail | yes | run 5 qf4f4 step 4, shots 165756 / 165802 |
| Q10 | Heal Vision's line only with its page switch on (and a box ticked) | retail | yes (off: gone with boxes ticked; on: shown) | run 5 step 2, shots 165743 / 165749 |
| Q11 | The page's ? says why the frames are showing (CineMode on, rows Always) | retail | yes, both Use-the-In-a-raid-rows cases | run 5 step 5, shots 165915 / 165927 |
| Q12 | The new card's rows, game option and Heal Vision line lay out with nothing over them in the real window | retail | yes (Overlaps clear, all 9 shots opened) | run 5 steps 1, 2, 4 |

## Plan tree
Q3 no -> log which holder was visible with no unit, widen HasMember. Q6 no -> per-addon frame names.

## Runs
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|
| 1 | 2026-12-20 | groupcards (forever, q73e2) | never ran: removed from the queue on 2026-12-20 (the user chose retail for Q5; Forever stays untested) | Q2, Q3, Q4, Q5, Q6 on Forever |
| 2 | 2026-12-20 | groupcards (retail, q9275): 12 pass, 4 fail | Q2 raid card draws and fits; Q3 yes (follower dungeon, CompactPartyFrameMember1, "on screen now", tab dot) | Q2 party picks, Q4, Q5: the test never unticked Same as raid frames (the default: no picks on the party card) and read a member frame's alpha, secret there (rule retail.compactpartyframe.game-sets-alpha-in-fights). Both fixed in the test; the card now says "Showing now" with Same ticked too |
| 3 | 2026-12-20 | groupcards (retail, qe5c1): 20 pass, 0 fail | Q2 party picks and Undo, Q4 yes (alpha 1 / 0, shots) | Q5: step 3 ran with CineMode off, so its reason check passed with nothing to check. Reading the code after: the card asked ns.why.Explain once, which answers "Checking..." on a first ask, so the line would not show. Fixed with ns.WhyLater; step 3 now turns CineMode on and requires the line. The queued forever run q73e2 checks it |
| 4 | 2026-12-20 | groupcards solo group (retail, q612f): 6 pass, 0 fail, errors +0, on the OLD card (picks, Showing now line) | Q5 yes on retail: with CineMode on the card shows "Showing now: Always is ticked" with Same as raid unticked (Always button lit, Hide them) and ticked (line only); all 5 shots opened | Forever (Q2-Q4, Q6) and ElvUI / EllesmereUI detection: untested by choice |
| 5 | 2026-12-20 | groupcards (retail, qf4f4): 28 pass, 0 fail, errors +0 | Q7, Q9, Q10, Q11, Q12 | Q8 (a preset layout's refusal in the real game); Forever; ElvUI / EllesmereUI |

## Reevaluation before run 4
- Broke: the card was redrawn after the user's screenshots (too much; Heal Vision link shown while off; the default Show in rows wanted; the game's raid-style value said and changeable). The old picks, Undo and Showing now line are gone, so run 4's proofs of them no longer stand.
- Unknown: Q7-Q12 above. Whether an addon can write the Edit Mode setting at all is the one that can change the design (Tools/group-frames-plan.md says what then). Forever and ElvUI / EllesmereUI detection stay untested by choice.
- Covers: step 3 writes it in the active layout (a preset: expects a refusal) and reads it back after 2 s, then puts it back; step 4 does it through the card's tick and popup (Cancel, then Accept); step 2 the Heal Vision line with its switch off and on; step 5 the ? tooltip in a group. Nothing here answers Forever or an addon's frames.
