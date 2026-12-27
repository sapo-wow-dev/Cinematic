# Card Vision Events tab (rebuilt 2026-11-23)

Test: `/cine debug cardevents` (Dev/CardEventsTest.lua). Mockups: Option B with tabs, picked by the user.

| run | client | result | notes |
| --- | --- | --- | --- |
| 1 | forever | 19/19 | tiles, picks, tabs, tab off, find, page off all pass; shots never showed the tab row (below the window): test now scrolls to it |
| queue qcb80 | forever | 23/23 | compact layout: preview 300x150, type settings beside it (x 1538 vs preview right 1522), tabs and first 4 rows on the first screen |

Open: retail not run yet. Offline sweep: the known Card Vision stack overflow (stand-in sizes never settle) now reports from wow.lua; added to both baselines.

| question | status | how |
| --- | --- | --- |
| A bar type picked (Top bar, Danger): the panel shows Letterbox scale, then Size, then Font, each row clear of the next, and Size changes the type's cards with no letterbox up (fix card Tools/audits/2026-12-11-card-panel-size.md; offline: cardpanelmatrix.lua, the stand-in keeps no points) | Forever YES: the Top bar group and Danger each show Letterbox scale, then Size, then Font (tops 680/650/616 and 658/628/594), every part clear and in view, the 3 shots match; retail open | run q234a (cardevents 3, 14/14, no errors) |
| A top bar card too wide for either side of a Mac's camera notch: smaller, clear of it, still readable, with the game's own font widths (fix card Tools/audits/2026-12-12-notch-long-cards.md; offline: notchfitmatrix.lua) | Forever YES: clear of it, on the screen and readable in all 6 cards, shots match; 55 letters fit full size at a 5% letterbox, 43 of 59.5 at 8%; 160 letters at 5%: 16 of 37.2. Its 3 FAILs were the test's guess of the sizes, now worked out from the widths (replayed: notchfitwant.lua). Run 2: 21/21, 240 letters stay full size, under the notch and off both sides. Not seen: a real Mac; retail | queue q0b3c, qee95, 2026-12-12 |
| A Mac with a camera notch: after a UI scale change, two top center cards up re-lay beside the notch at the new size, not under it (fix card Tools/audits/2026-12-11-notch-row-fallback.md; offline: cardrows.lua 12e2, no real notch) | open: needs a Mac with a camera notch (none run here, 2026-12-11; whether the user has one not known) | a Mac player's /cine log notch: line after a UI scale change, or the user's Mac |
| Error messages card with Hide error messages ticked for now's state: the game's red line stays hidden and no card shows (fix card Tools/audits/2026-12-09-error-card-hidden.md; offline: errorcardmatrix.lua) | Forever YES: Out of combat box ticked, our hide on (the game's error frame at alpha 0), the red line written, no card; retail open | run qc115 (cardevents 8, 8/8; qfe27, q2a2a, q6591 had Visions or Quality of Life left out) |

## One screen (2026-12-21)

Goal: the tabs and tiles replaced by one page: cards listed on the left, the picked card on the right, "Only this
card / All <Look> cards". Mock: Tools/card-vision-simple-mock.html. Offline: Tools/offline/cardpage.lua. The Menu
Lab draws no dropdowns or number boxes, so those are only seen in game.

| question | status | how |
| --- | --- | --- |
| Q1. The page's parts shown, in view, nothing over them; how it looks | Forever YES | q1794 screen, shot |
| Q2. Every row's click picks its card | Forever YES, 40 of 40 | q4848 rowclicks |
| Q3. All cards of a look writes the look's setting; Fine-tune's rows | Forever YES (q1794's blank Font box was the test writing a font the list hasn't: fixed) | q1794 scopes, shots |
| Q4. The All cards and Gains rows | Forever YES, both shots right | q4848 extras |
| Q5. /cine find on a card picks it | Forever YES | q1794 findrow |
| Q6. No card's settings reach past the column's edge | Forever YES: 5314 parts over 40 rows, none past; shot shows every button. (q1794: the sound rules, built for a 520 column, were cut off; narrowed to 386) | q3de6 fit |

## Search, groups and pop-up pickers (2026-12-21, the user: "filter and search by card type or group", "show one position, color and animation, a click opens a popup")

Mock: https://claude.ai/artifact/1wbHuhtuf8uefkgQBYhYv1 (Tools/card-vision-simple-mock.html). Offline: Tools/offline/cardpage.lua (both clients, 36+ checks: search, filter, groups, pickers' picks) PASS.

| Question | Status | How |
| --- | --- | --- |
| Q7. The search box and the filter button in view, the list narrowed by name, group and card type; the filter's picker on the screen and a tile click filters | Forever YES, 14 of 14, shots right | qd5b3 search |
| Q8. A group's name clicked opens its page: Next, its switch, Position Mixed, a change on every card of it, each group opens | Forever YES, 13 of 13, shots right (the Color row showed a red swatch beside "Mixed": now neutral) | qd5b3 group |
| Q9. Position, Color, Animation, Style, Look: one value, a click opens the picker on the screen, pointing at a tile shows it on the preview and away puts it back, Esc closes with nothing saved, a click saves; the Animation tiles play | Forever YES, 32 of 32 except: the Color tile "More colors" was cut off to "More col..." (tiles 64 -> 78 wide) and the Color hover test pointed at Red, the card's own color, so the shot showed no change (now Blue, and the trial's color is checked) | qd5b3 pickers; the fixes proved in q723a: "More colors" whole, the hover shows Blue (trial r 0.35 b 1) |
| Q10. Every row's settings, Fine-tune open, still inside the column (the new rows too) | Forever YES after the fix: qd5b3 had the sound rules' remove button 3 past the edge (rules box 386 -> 376 wide); q723a 4310 parts, 0 past, shot right | qd5b3, q723a fit |

## Reevaluation before run 4

Broke: nothing; runs 1-3 settled the one screen. Run 4 is the user's next ask on top of it (search and filter, group pages, pop-up pickers): new code, new steps.
Unknown: all of Q7-Q10, in game only: the picker's place and strata over the settings window, its tiles' animation, a real click on a tile, the preview showing a pointed-at choice, the group page's shots. (Offline cardpage.lua proves the writes on both clients; the stand-in has no layout and no clicks on a real frame.)
Covers: search (Q7), group (Q8), pickers (Q9), fit (Q10, already a step: every row's right edge), screen (the page still clear). The gamepad isn't covered: the test sets gamepad = false and the picker is for the mouse.

## Card rows (side by side in the letterbox bars, 2026-12-10)

| run | client | result | notes |
| --- | --- | --- | --- |
| qa6a2 | forever | 20/5 | rows measured cards off the screen in the frame they were set (stale: long name read 56 wide); errorcine's checks still assumed one card per place; shot taken after the cards had gone |
| q8312 | forever | 23/2 | widths summed from the words (matched the game's boxes exactly); cards already up never slid (slide sat inside the lower third's chat check) |
| q9f75 | forever | 12/1 | slide fixed: combat moved -69, apart from the error, Sleeping bag + Rested apart; "long name" fit on the user's 2867-wide screen (the row was right: log says fits, 692-2175 + 1361-1506) |
| qd9bf | forever | 13/13 | Combat and Out of range. side by side in the shot; combat back to the middle after the error; a name wider than the screen left the error to the game; Sleeping bag 1/3 + Trade District Rested side by side |

## Reevaluation before run 4

Broke: qa6a2 a real bug (stale screen reads) and test assumptions; q8312 a real bug (slide never ran) the offline check didn't see because it checked the target, not the move (now checks cue.shiftNow); q9f75 a test bug: the "too long" name was sized for a 1920 screen, not the user's ultrawide (2867 UI units), and the Entering combat card (user's hold under 1 s) was gone by the shot.
Unknown: none about the rows; the shot timing on the user's hold settings (fixed by a test card with holdExtra 4).
Covers: combat + error side by side and apart, centered, the first on the left, slide back after; a newer error and combat together; another addon's title; no room (a name wider than the screen, whatever its size); Sleeping bag line + Rested side by side and back.

## Spot groups, panel and one list (the mockup, 2026-12-11)

| run | client | result | notes |
| --- | --- | --- | --- |
| q3370 | forever | 0/3 | login error from another session's half-saved Options.lua: no page built |
| q4dcc | forever | 17/17 | spot groups worked; shots: tabs jumped 27 between a spot and a type, Font dropdown cut at 160 |
| q88cf | forever | 11/11 | fixed both; the user then: "this doesnt really look like your mock up" |

## Reevaluation before run 4 (spot groups)

Broke: the plan, not the runs. All three runs passed what they checked, but they checked my build against my own description, never against the mockup. The user saw a narrow settings column beside a preview and the six situation tabs kept, where the mockup had a full-width panel and one list. Rebuilt to the mockup ("Drop the preview"; the situation switches dropped, cards of a switched-off tab unticked by Migrations.lua).
Unknown: do the groups sit in the mockup's rows in the game's fonts (offline: 590 of 600)? Does the panel's header, chips and slider row lay out clear in game? Does the list hold only the scope's cards, each row's situation clear of its chips? Does Show which cut the list to Kill streak? Does a row of another type, flashed or found by /cine find, pick its type?
Covers: layout (rows, tiles in groups, panel as wide as the groups, list under it, overlaps), pick (each type: panel words and list rows; row situations clear of chips), spots (top bar chips, count, list, Mixed to 70%, screen center Size, back to Danger, part overlaps), which (own count, Show which and Show all, the Own: chip), find (flash and /cine find pick its type). Shots of each are checked against the mockup this time.
| q7d6c | forever | 25/26 | layout, pick, spots, find all pass; 8 shots match the mockup. FAIL: Kill streak's row chip read "Ticker" alone: the test set its own Letterbox scale with the page open and never refreshed the rows (a player sets it on the Card Style tab; coming back refreshes). Test now calls the kit's Refresh first |
| q3240 | forever | 5/5 | which step: Kill streak's row chip "Own: Letterbox scale" once the kit's Refresh reads the rows again |
| q04e3 | forever | 1/1 | arrowhover: the type arrow's hover is its own texture added (the game's round glow showed a blue box under it); shot: the arrow brighter, no box |

## Reevaluation before run 7

Broke: nothing in the page's working; runs 5 and 6 each settled one small thing the user saw (a stale test read, the arrow's hover box), and run 7 is the user's look change: the panel's brown fill and gold edge ("i dont like this background color") now no fill and a thin grey edge.
Unknown: does the panel read well with no fill on the game's window, its parts still clear and the list under it?
Covers: layout step (no BACKGROUND texture on the panel, the panel's place, overlaps) and its shot, read against the user's screenshot.
| qff0e | forever | 7/7 | layout: the panel no fill, a thin grey edge (the user: "i dont like this background color"); shot matches |

## Reevaluation before run 8

Broke: nothing; run 8 is the user's new ask: an All card types pick with Font alone ("if anything just to change font").
Unknown: the All group placed clear after Banner, the panel Font-only and clear, one font reaching all 10 types in game.
Covers: the all step (group in view and clear, every tile lit, the list every card, Font alone, one font written to all 10, back to one type) and its shot. Offline cardspots.lua proved the scope, chips and header on both clients.
| q14e2 | forever | 7/7 | all: All card types after Banner, every tile lit, 35 rows, Font alone, one font set on all 10 types, a tile after: one type, Size back; shot matches |
| q234a | forever | 14/14 | spots: a bar type's panel (Top bar group, Danger): Letterbox scale, then Size, then Font, in order (new PanelOrder check) and clear; Danger now checked for Size too. Step marked proven |

## Error card with no letterbox (2026-12-20)

| question | status | how |
| --- | --- | --- |
| Q-nobar1: CineMode, letterbox off, No letterbox "Same spot, no bar": the words alone at the top, where they sit in the bar, no bar drawn, the red line gone; out of CineMode the red line stays | Forever YES: words at the top with no bar, same spot as in the bar, red line kept outside CineMode; the one FAIL was the test reading a real game error that replaced its own (card log 08:31:12.44), check fixed since | run q49c3 (errornobar, 6/1, no errors) |

## Rounded page, the mock drawn as the game can (2026-12-21)

The user: "i hate sharp corners", "the mock looks a lot better than the game and it shouldnt, its very misleading". The mock was redrawn at the game's size with only what the game draws; the page is built to it.

| question | status | how |
| --- | --- | --- |
| Q11: every box (list panels, pick, scope bar, buttons, value chips, picker and tiles, preview, look panel) is a rounded box in game, not flat | Forever YES (q96ee: 6 of 7 round verdicts, every shot read) | run q96ee |
| Q12: each group's rows sit inside its panel, one pick box on the picked row, one panel left on a search | Forever YES | run q96ee |
| Q13: the card rests in the preview (its words still there after 7 s) | Forever YES by shot 171612; the verdict FAILed on the test's walk (the lens sits on a scroll clip, not in page.preview), walk fixed; q481e PASS (1 word, Combat) | runs q96ee, q481e |
| Q14: nothing overlaps or runs past the column after the row and panel changes (list rows 8 narrower, look panel, number wells) | Forever YES (4310 parts over 40 rows, 0 past the column) | run q96ee |
| Q15: the number boxes' round wells sit right round the kit's boxes (shot) | Forever YES in q481e (zoomed shot 173033: 62 % and 1.5 s boxes rounded); q96ee had them square | run q481e |

## Reevaluation before run 7 (rounded page)

- Broke: the test's rest walk started at page.preview, the lens lives on a scroll clip (test bug); the number boxes' own square art covered the round well.
- Unknown: do the number boxes now read rounded; does the rest verdict count the card's words.
- Covers: step round (rest verdict, shots); screen and fit unchanged, rerun as a guard.


## Fine-tune, Show in and Sounds as cards (2026-12-21)

Goal: Fine-tune is a card of its own that opens without overlapping; Show in is the Tint page's pill; Sounds starts shut.

| Question | Answer | From |
|----------|--------|------|
| Q16: Fine-tune opens as a card under the look's: the cards under it move down, nothing overlaps | YES: Order verdicts in every state, shots 183639/183641 | q0c81 folds |
| Q17: Show in's pill says Always or Set below and opens its row inside its rounded card | YES: pill covers nothing, row inside, shot 183643 | q0c81 folds |
| Q18: Sounds starts shut on every card; its head says its rule count or Off; open, its rules sit inside the card, each rule in a rounded card | YES: "2 rules" shut, rules inside and nothing past the right edge, shot 183646 | q0c81 folds |
| Q19: every new card and button reads rounded in the shots; the rule buttons fit the card (no cut-off x or play) | YES: all five shots read rounded, buttons fit | q0c81 shots |
| Q20: another card picked: Show in and Sounds are shut again | YES: verdict PASS | q0c81 folds |

Plan tree: all five YES: done. Overlap NO: the Layout order or a measure (Depth of a hidden holder) is wrong: the second Layout pass (C_Timer 0) is the first suspect. Rule buttons cut: RULE_W in Visions/CombatSoundRules.lua.

## Reevaluation before run 10 (folds)
- Broke: the test passed r:Overlaps a name where it wants a frame (test bug), so the run stopped after Show in open; the other app's PathLab setup window sat over the first shot.
- Unknown: Sounds open (its rules inside the card, the rule buttons fit, each rule rounded), another card picked shuts Show in and Sounds, the Show in pill covers nothing, the +8 under Fine-tune's last row.
- Covers: step folds (all of it; Q16, Q17 and the Fine-tune half of Q19 already read YES in q92b0: Order verdicts, shots 182558 and 182600).

## Layout inspection and the All cards filter (2026-12-21)
Goal: "visual inspect layout issues like overlap, placements"; "clicking All Victory cards should filter the list on the left to those".
| Question | Answer | From |
|----------|--------|------|
| Q21: in every state (each look as the card and as all its type, folds open, bag line, group, search, filter) no two things overlap, rows keep one step, no hole, a lone label sits in the middle of its card | YES after the grid re-anchor: 59 PASS, 0 FAIL, shots 185943-190011 opened | qf1bb inspect (q90e1 found the faults) |
| Q22: All <Look> cards narrows the list to that look's cards; Only this card opens it again | YES for all 10 card types, shot 185946 | q90e1, qf1bb inspect |
| Q23: the Look row of "all its type" shows the type's name, not a blank | YES: "Danger" in the Look row, shot 185946 | qf1bb shots |

Plan tree: Q21 lines name each fault with its state: fix at its source (Fine-tune's label sits ~5 low in its card: measure first, the code puts it in the middle). Q22 NO: Relayout not run by the segment click.

## Reevaluation before run 13 (inspect)
- Broke: q90e1 (run 12) found the faults but the page code was not fixed yet. The grid sat 6 under its holder's top, so the look's card ended 6 short (the Stays number box on the card's edge), Fine-tune sat 6 low, and Look -> Position was 35 against 28. The test also read the preview's animated letters and Sounds' loose rule rows as faults, and could not see a number box's well.
- Unknown: whether the grid re-anchor fixes Look -> Position, the Stays box and Fine-tune in every state; whether the number box's well sits inside its card (now measured); Show in's drawer step (34.6 -> about 28); Q22 and Q23 already read YES (filter, Look row) in q90e1.
- Covers: step inspect again, now with the number-box wells, the preview's letters skipped and Sounds judged only for holes (50). Every state, 7 shots opened.

## Type as its own card (2026-12-21)
| Question | Answer | From |
|----------|--------|------|
| Q24: the Type card sits under the scope bar and over the settings' card, rounded, with the picker in it; the layout stays clear in every state | YES: 62 PASS, 0 FAIL, 7 shots opened (192441-192508) | q3d3f inspect |

## Gains' page as the others' (2026-12-21, the user: "this new card is not like the rest")
| Question | Answer | From |
|----------|--------|------|
| Q25: Gains' page has its parts in rounded cards (Shows, Items, Position) one under the other, the shared Test plays it, nothing overlaps or is cut | YES: 66 PASS, 0 FAIL, 8 shots opened (193657-193727) | qbfc2 inspect |

## Reevaluation before run 16 (Gains' page, second try)
- Broke: run 15 passed its layout checks, but the check only judged boxes, rows and overlaps; it could not see that Gains' page still used the old check boxes, the game's drop-down and no stage, so it passed while looking unlike the other cards. The user's shot showed it. The test judged geometry, not "the same pieces as the other cards".
- Unknown: Q26 does Gains' page now use the cards' own pieces (a rounded stage with a sample, switches, a one-value quality row that opens the picker); Q27 does the quality picker open under its row and pick; Q28 does a switch write its setting; Q29 does layout stay clear with the stage; Q30 does the page still end a Move when left. Not covered here: retail in game, gamepad, the chat filter live.
- Covers: step inspect covers Q26 and Q29 (stage shown, two rounded cards, one under the other, layout clear, shot); Q27, Q28 and Q30 are added to the same step as clicks (quality tile pick, one switch click and back, Move then pick another card). Retail and gamepad are not run.

Run 16 (qfe6d, Gains' page second try): 71 PASS, 0 FAIL, 8 shots opened (194718-194749). Q26 YES (stage, two rounded cards, one under the other, layout clear), Q27 YES (the quality row opens its picker, a pick writes), Q28 YES (a switch writes and back), Q29 YES, Q30 YES (Move ends as another card is picked). Not run: retail, gamepad, the chat filter live.

## Top bar cards with no letterbox (2026-12-27, a player: Quest progress low on the left)
Which cards move and for whom: offline, Tools/offline/cardnobarmatrix.lua (fix card Tools/audits/2026-12-27-card-no-letterbox-spot.md).
| Question | Answer | From |
|----------|--------|------|
| Q-nobar2: in CineMode with no letterbox and nothing picked, the game's quest line comes up top left with no bar, where it sits in the letterbox | Forever YES (left 0.011, top 0.993, the same in the letterbox), shots opened; retail offline only | run q9fd8 |
| Q-nobar3: the same for a boss down, top middle | Forever YES, shot opened; retail offline only | run q9fd8 |
