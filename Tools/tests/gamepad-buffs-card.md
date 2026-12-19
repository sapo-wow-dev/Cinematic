# Emote Vision card and the gamepad buff view: test ledger
Goal: a gamepad player can view and move through their buffs with Emote Vision cards on.
Code: Visions/EmoteVision.lua (nameLink.pad), Dev/PadBuffsCardTest.lua

Report (2026-12-19): "the GameUI control key Y loses focus and I'm unable to select/navigate
through the items inside it" with Emote Vision cards on. Which Y is meant: not known.
Read as LB + RB + Y (view buffs).

From the code: the card binds only its grab button (right stick click) while up; A, X, Y, B
only after that press (nameLink.pad.Grab), given back on move, 6 s, the card going, a fight.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the buff view open and move with a card up, CineMode on? | forever | open | run 1 step 1 |
| Q2 | Does a card going, coming or fading take the view's focus or buttons? | forever | open | run 1 step 2 |
| Q3 | If either fails, does it also fail with Emote Vision off? | forever | open | run 1 step 3 |

## Plan tree
Q1 and Q2 pass -> not reproduced; ask the player what Y opens. Fail with Q3 passing -> ours,
fix from the logged focus / bindings. Fail with Q3 failing too -> not Emote Vision (the faded
buff frame or the game): the alpha line says whether CineMode had faded the buffs.

| Q4 | With the fix, do buffs, quest tracker and chat show while the controller is in them, and fade after B? | forever | YES (frame alpha 1, then 0). Chat: tabs up, no message lines in the shot, why not known | run q242d, 6 pass |
| Q5 | With the card's face buttons taken (after the grab button), do LB+RB+Y and Y in the view still work? | forever | NO: LB+RB+Y pressed the card's Y button (Pad press CinematicEmotePad3), no view; with the view open, A went to the card (CinematicEmotePad1) and closed it | run qa0e7 steps 7, 8 (step 8's Y press was never made) |
| Q6 | With a card up, do the bags move and take Y? | forever | YES, grab button not pressed (user: all worked) | run qa0e7 step 9 |
| Q7 | Grab set to D-pad down: does LB+RB+D-pad down still open chat? | forever | NO: every press went to the card's grab button | run qa0e7 step 10 (the test's Grabbed() read PAD4, unbound on a 2-emote card) |
| Q8 | With the card yielding, do LB+RB chords open with a card up, and does it hold nothing in a view or bags? | forever | YES: buffs and chat opened (grab pressed first; D-pad grab), bags focus ContainerFrameCombinedBags with nothing of ours. In the buff view: "buttons given to the game" 07:37:37 to 07:37:48 and the right stick did nothing, as meant (step 8 skipped: its words asked for something to happen) | run qba53, 5 pass, three shots opened |
| Q9 | Real mouse on the quest tracker, gamepad UI on, CineMode on: does it come up, and if not which link breaks (cursor, mouse focus, IsMouseOver, hover row, alpha)? (2026-12-19 report) | forever | open | run 4 step 11 |

## Reevaluation before run 4
- Broke: run 1 and 2 never pressed the card's grab button, so its bindings looked harmless.
- Unknown: Do the shoulders and triggers show as held in the pad's state in time for the chord? Do the bags count
  as a view (SmartNavigation frame)? Does the card take anything with a view open?
- Covers: grabopen and dpad = the shoulders, in time; grabview = a view; window = the bags. A fight is not
  covered: bindings are cleared as it starts, unchanged.

Fix (2026-12-19): Frames.lua ns.PadFocusFrame counts the focused frame as hovered.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-19 | q99b2 | Q1 yes (opens and moves with a card up). Q2 no: cards take no focus or buttons (both FAILs were the test's: it counted the card's own grab button, now left out). Q3 works with it off too. Found: buffs stay faded, alpha 0.00, in every state (B98) | Which Y the player means. Why the first card seen showed 1 3 4 and this run's showed A X Y: not known |

## Reevaluation before run 4
- Broke: nothing in the runs before; a new report: the real mouse does not bring the tracker up.
- Unknown: which link from cursor to alpha fails with the gamepad UI on; whether it fails at all here.
- Covers: step 11 logs every link each second (cursor, focus chain, rects, IsMouseOver, hover answers, row, fade, alpha). Not covered: a fight, Retail.

- qc9a8 (2026-12-19): cursor over the tracker's area 20 s, but the tracker had no shown child (no section, no header): nothing to hover. Why empty not logged (the test's gap). Next run logs contents and asks for a tracked quest.
