# The Cinematic layout's swing timers, narrow in the game's stack: test ledger
Goal: a new or regenerated Cinematic layout (WoW Forever) has the weapon swing timers 213 wide, still stacked by the game.
Code: Profiles/Layouts.lua (DESIGN's untouched rows, Untouched, ApplyDesign)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Can a layout give a frame a setting and leave its place to the game? | forever | In the code YES: the place (isInDefaultPosition) and the settings are separate in a layout, and a swing timer's new width asks for the stack to be placed again if it's in it (EditModeSwingTimerSystemMixin:UpdateFramePositions). In game YES | rule forever.editmode.setting-without-place; game code: EditModeSystemTemplates.lua |
| Q2 | Was losing the width meant? | - | NO: 38c40d20 took the rows out for the place ("dont touch PRD, swing timer. cast bar", the user); neither it nor welcome-window.md Q21-Q30 says a word on the width. The user 2026-12-13 wants it back | git, ledgers |
| Q3 | Does the game keep the width in a saved layout, its own place still the game's, all three timers? | forever | YES: width 0 saved, 213 on screen, in the stack | qb0ec |
| Q4 | Is the stack where the lift wants it with them narrow, the Cooldown Manager on and off, nothing over a bar? | forever | YES, both: the stack 144, 10 over the bars; the main hand's timer 316-346 up, alone 138-168 | qb0ec |
| Q5 | Back on your layout: your own width back? | forever | YES, 426 all three | qb0ec |

## Plan tree
- Q3 no (the width lost, or a timer out of the stack): no row can do it; report, the choice is the game's width or our places. Q4 no: the lift reads a width from before; look again after the change.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-13 | welcomewin swingwidth (queue qb0ec) | Sapo-Druid, Stranglethorn, 3440x1440: 16 pass, 0 errors. Q1, Q3-Q5 | none. The shots show the stack clear of the bars, not the timer: it was faded out (alpha 0), no fight. Its box was read; a narrow one drawn in a fight not seen |
