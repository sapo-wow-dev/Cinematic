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
| Q13 | Design D (Tools/group-frames-unused-mock.html): a party page following the raid rows says so (headline, sentence, link) and nothing overlaps; the two switches lay out in the real window | retail | yes (Overlaps clear, shots 184305 / 184310 / 184313 opened) | run 6 qdb80 steps 1, 5 |
| Q14 | The second switch (separate settings for the party) flips raidStylePartySame from the card and the page lays out again both ways | retail | yes, both ways | run 6 qdb80 step 5 |
| Q15 | Layout I (one box: the explanation and button are the list's first row) lays out in the real window with nothing over it, both ways of the second switch | retail | yes (Overlaps clear, all 5 shots opened) | run 7 qbc6e steps 1, 5 |

| Q16 | J (Tools/party-raid-quiet-mock.html): one "Party & Raid" tab while shared, Party and Raid otherwise, on the rows page and Show Advanced; the two pickers fit with nothing over them | forever | yes (retail untested by choice) | runs 9 and 10 (q4b6d, q0d3f) |
| Q17 | A pick takes the page along (Separate → Party tab, Shared → Party & Raid, Classic → Party tab) | forever | yes, all three (retail untested by choice) | runs 9 and 10 (q4b6d, q0d3f) |

| Q18 | A preset layout's refusal in the real game (was Q8) | forever | yes: Accept leaves the setting, chat says why. It only says so after the warning's Accept | run 8 q132d step 4, shot 203028 |

Run 8 (2026-12-20, q132d, forever, `groupcards solo ask own parts`): 18 pass, 0 fail, 1 skip, errors +0, all 4 shots opened. Classic party frames on the Modern preset: Party and Raid tabs, the party frames picker, the warning, Parts. Not seen on Forever: the one Party & Raid tab and the Shared/Separate picker (`own` skipped, raid-style off; needs a layout of the player's own).

| Q19 | On a built-in layout the picker says it can't be changed at the click, with no warning first | forever | open | run 9 |

Run 9 (2026-12-20, q4b6d, forever, `groupcards solo ask`): 28 pass, 0 fail, errors +0, all 4 shots opened, on a layout of the player's own with raid-style on. Q16 yes on Forever for the rows page (one Party & Raid tab, both pickers); Q17 yes for Classic (Accept goes to the Party tab). Q19 not run (no built-in layout): offline only, partytagmatrix.lua.

Run 10 (2026-12-20, q0d3f, forever, `groupcards solo own`): 30 pass, 0 fail, errors +0, all 5 shots opened: Party & Raid shared, Separate splits the tabs, Shared joins them, Show Advanced under the one tab.

## Reevaluation before run 7
- Broke: nothing in the code's facts; the user rejected layouts D to I (long text, clunky) and picked J, a new layout.
- Unknown: Q16 and Q17 in the real window (tab widths after a rename, the pickers' widths with the game's fonts, the popup from a picker). Q8, Forever and ElvUI / EllesmereUI stay untested by choice.
- Covers: solo (tabs and pickers on both cards), ask (the picker's popup, Cancel, Accept, where the page goes), own (Shared and Separate both ways, Show Advanced under the one tab), parts.

## Reevaluation before run 10
- Broke: nothing. Run 9 passed; the retail run qa97f was never run and the user chose Forever only (it's removed).
- Unknown: the Shared / Separate picker clicked in the real game (the tabs splitting and joining, Show Advanced under the one tab). J on retail stays untested by choice; Q19 (a built-in layout's refusal) offline only.
- Covers: step own, on a layout of the player's own with raid-style on (as run 9 had).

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
| 6 | 2026-12-20 | groupcards solo own parts (retail, qdb80): 23 pass, 0 fail, errors +0, design D | Q13, Q14 | Q8; Forever; ElvUI / EllesmereUI |
| 7 | 2026-12-20 | groupcards solo own parts (retail, qbc6e): 23 pass, 0 fail, errors +0, layout I | Q15 | Q8; Forever; ElvUI / EllesmereUI |

## Reevaluation before run 4
- Broke: the card was redrawn after the user's screenshots (too much; Heal Vision link shown while off; the default Show in rows wanted; the game's raid-style value said and changeable). The old picks, Undo and Showing now line are gone, so run 4's proofs of them no longer stand.
- Unknown: Q7-Q12 above. Whether an addon can write the Edit Mode setting at all is the one that can change the design (Tools/group-frames-plan.md says what then). Forever and ElvUI / EllesmereUI detection stay untested by choice.
- Covers: step 3 writes it in the active layout (a preset: expects a refusal) and reads it back after 2 s, then puts it back; step 4 does it through the card's tick and popup (Cancel, then Accept); step 2 the Heal Vision line with its switch off and on; step 5 the ? tooltip in a group. Nothing here answers Forever or an addon's frames.
