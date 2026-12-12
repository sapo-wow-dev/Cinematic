# Player frame numbers on mouseover: test ledger
Goal: with Cinematic on its defaults, the player frame's health number comes up on mouseover, as the game's does
Code: Frames.lua (unit frame parts: Numbers), Style/UnitStyle.lua (FitBars, DressSlab); test Dev/BarNumbersTest.lua
Report: a player, 2026-12-12 (Discord): "I also want to see my own health as number in my own frame when mousing over, like default. it no longer does"

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the game show it on mouseover with Status Text off? | forever | YES, in its code (TextStatusBar OnEnter: ShowStatusBarText) | game source |
| Q2 | Does it come up in CineMode? | forever | YES | run 1, shot 080726 |
| Q3 | Out of CineMode, with Unit Frame Style off, class colored health, a round portrait? | forever | YES, all four | run 1, shots 080730 080734 080738 080742 |
| Q4 | With Bar numbers (unitPartPlayerNumbers) off, does the mouse bring it up anyway? | forever | YES, 1.2 s after the row went off, with Hover Groups as the user has them | run 1, shot 080746 |
| Q5 | What stops it for the player? | forever | open. Their /cine log (2026-12-12, v2.1.54, warrior): Hover Groups off, Unit Frame Style on (shape and colors the game's), Nameplate Style's Cinematic quick theme, 22 other addons, "style: secret" three times at 14:10:45-49 (a style line holding a secret value; which one isn't known) | their log |
| Q6 | With their settings, CineMode off, is the number up on mouseover? | forever | YES, before any portrait shape goes off | run 2, shot 081849 |
| Q7 | Once the number has held your (secret) health, does taking a portrait shape off lose it? | forever | YES: up with the round portrait on, gone once it is off, still gone with Unit Frame Style off. Two "style: secret" lines, as in the player's log | run 2, shots 081853 081857 081901 |
| Q8 | Once lost, does its usual spot (CENTER on the bar) bring it back? | forever | NO | run 2, shot 081904 |
| Q9 | Which part of taking the shape off loses it: the place as read (a secret one), the font object, or the words set again? | forever | The place as read: every part of it secret, SetPoint refuses it (usage error) and the number is gone. The font object and the words set again lose nothing | run 3, shots 082318 082322 082326 |
| Q10 | Put on its usual spot without ever being given the place as read, is it kept (the fix)? | forever | YES | run 3, shot 082314 |
| Q11 | Once lost, does anything short of a /reload bring it back? | forever | open: the usual spot brought it back after the test's own refused place (shot 082329), not after the shape came off for real (run 2, shot 081904). Why they differ is not known | runs 2, 3 |
| Q12 | With the fix (PutBackNumber: one that can't be read goes to its usual spot), does the number stay after a portrait shape, and after a sleek theme, on and off? | forever | YES on the player frame in game; target, focus and pet offline only (barnumbersbackmatrix, card 2026-12-12-bar-numbers-put-back) | run 4: 7 PASS, shots 083425 to 083441 |

The user's own shot after a fresh reset shows numbers, but their Status Text is on (statusText 1), which keeps them up with no mouse: it doesn't answer Q2 or Q3.

## Plan tree (step 3)
Q2 or Q3 no -> the step's lines say why: lockShow 0 = the bar never got the mouse (the line names what did); visible but alpha 0 = ours clears it; off the bar = ours moved it. All yes -> the defaults are fine: the player's /cine log (Bar numbers, other addons). Q4 down -> that row can be their cause.

Run 2: Q7 gone and Q8 back -> PutBackNumber takes the usual spot on every client unless the place reads clean. Q7 still there -> not the cause: Q6 and their other addons (the bar's tan color isn't in their settings).
Run 3: gone first at shot 6 -> the place as read is the cause, shot 3 is the fix. Gone at 4 or 5 -> the font or words put back (DressBarText) is. Gone at 3 -> the usual spot isn't a fix. Back at 7, 8 or 9 -> that also brings back a number already lost.
Run 4: every PASS and the number in every shot -> done, commit. A FAIL names the look that lost it.

## Reevaluation before run 4
- Broke: run 1 looked for the loss with each look on, never as one came off; run 2 took the shape off all at once, so run 3 had to split it. Runs 2 and 3 settled the cause; nothing was built before them.
- Unknown: does the game draw the number on its usual spot with the fix in, after a portrait shape? After a sleek theme? The second time round? With Unit Frame Style turned off after? On the target, focus and pet frames? Can a number already lost come back without a /reload (Q11)? Did the player turn a shape off (Q5)?
- Covers: the first four, step back (a verdict on every number's place each time, and shots). Target, focus and pet: the same code, proven offline only (they need a unit of each up). Q11 no longer matters with the fix: nothing is lost. Q5 only the player can say.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qc419) | 2026-12-12 | barnumbers | Q2 Q3 Q4, from the shots | Q5: the player's setup isn't known. The five FAILs were the test's: a text that held your (secret) health gives no alpha or place, and the check took that as a no. Fixed: unread isn't a no |
| 2 (qd674) | 2026-12-12 | barnumbers 5 6 | Q6 Q7 Q8, from the shots | Q9 Q10: the shape came off all at once (place, font and words together), and the usual spot was only tried after the number was already lost |
| 3 (qadf1) | 2026-12-12 | barnumbers 7 | Q9 Q10, from the shots | Q11: the two runs disagree; the fix never gets there (no secret place is put back) |
| 4 (q3fd9) | 2026-12-12 | barnumbers 8 | Q12, 7 PASS and the shots | Q5 only the player can say |
