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
| Q5 | What stops it for the player? | ? | open: not seen here yet. Needs their /cine log (version, settings, other addons) | |

The user's own shot after a fresh reset shows numbers, but their Status Text is on (statusText 1), which keeps them up with no mouse: it doesn't answer Q2 or Q3.

## Plan tree (step 3)
Q2 or Q3 no -> the step's lines say why: lockShow 0 = the bar never got the mouse (the line names what did); visible but alpha 0 = ours clears it; off the bar = ours moved it. All yes -> the defaults are fine: the player's /cine log (Bar numbers, other addons). Q4 down -> that row can be their cause.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qc419) | 2026-12-12 | barnumbers | Q2 Q3 Q4, from the shots | Q5: the player's setup isn't known. The five FAILs were the test's: a text that held your (secret) health gives no alpha or place, and the check took that as a no. Fixed: unread isn't a no |
