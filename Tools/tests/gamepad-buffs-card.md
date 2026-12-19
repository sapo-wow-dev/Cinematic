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

Fix (2026-12-19): Frames.lua ns.PadFocusFrame counts the focused frame as hovered.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-19 | q99b2 | Q1 yes (opens and moves with a card up). Q2 no: cards take no focus or buttons (both FAILs were the test's: it counted the card's own grab button, now left out). Q3 works with it off too. Found: buffs stay faded, alpha 0.00, in every state (B98) | Which Y the player means. Why the first card seen showed 1 3 4 and this run's showed A X Y: not known |
