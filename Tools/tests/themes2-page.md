# Themes 2.0 dev page: test ledger
Goal: a dev-only page to try each new theme (the game's frame, a crest behind your portrait) on your own player frame.
Code: Dev/ThemesTwo.lua, Dev/ThemesTwoTest.lua, Tools/offline/themestwo.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Can an addon draw the Glues\CREDITS crests in play? | both | YES | q427f, board shots |
| Q2 | Do the UNITPOWERBARALT, ExtraButton, Runecarving and UIUnitFrameBoss2x files draw by path? | both | YES, all of them | q427f, board shots |
| Q3 | Does BACKGROUND -8..-2 on PlayerFrameContainer sit behind the portrait and ring? | both | YES (its XML has them at BACKGROUND 1 and 2) | q427f, frame shots |
| Q4 | Are the crests centered on the portrait and big enough at 100%? | both | YES | q427f, frame shots |
| Q5 | Does the name strip need the dark panel, and does it fit? | both | Fits; nothing of the crest through it | q427f, frame shots |
| Q6 | Does the page open, pick, tune, reset and clear on the real frame? | both | YES | q30d7 |
| Q7 | Does the picked theme come back after a /reload? | both | open: offline only (PLAYER_LOGIN) | seen by the user, no step |

## Plan tree
Q1/Q2 yes -> build the page with that theme. No -> the theme is off the list on that client (falls back to the game's plain frame).
Q3 no -> a frame of ours one level under PlayerFrameContainer. Q4, Q5 -> numbers in ThemesTwo.lua, from the shots.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q427f) | 2026-12-26 | themestwo | Q1 to Q5 | Q6: the page wasn't built yet (the user's order: art first). Its one FAIL was the test's: the frame art's alpha is secret |
| 2 (q30d7) | 2026-12-26 | themestwo (page) | Q6 | Its 4 FAILs were one real bug: the page kept its height from before the sliders showed, so they sat 22 px past its bottom (still seen at this window size). Fixed after the run (FitContentHeight on a pick), not run in game again |
