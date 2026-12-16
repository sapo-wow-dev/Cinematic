# Who changes it log: test ledger
Goal: a player sees which addon changes or fights over a frame, beside the Why window.
Code: UI/WhyChanges.lua, UI/WhyPanel.lua, UI/Why.lua, Diagnostics.lua (NoteBlocked)
Kit test: /cine debug whychanges (Dev/WhyChangesTest.lua). Offline: Tools/offline/whychanges.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | hooksecurefunc on an action bar's SetAlpha/Show/Hide/SetShown/SetPoint/SetScale/SetParent clean through a fight (no BLOCKED, no error)? | forever | YES, errors +0, blocked +0 in a 23 s fight (CineMode's own fades ran) | q56a1 |
| Q2 | the game, Cinematic and an addon named right from real stacks? | forever | YES (q4e38): the stand-in named in 3.0 s from a real stack, Cinematic and the game told apart | q4e38 |
| Q3 | docked level with the window, as tall, covering nothing; stays up with the window shut? | forever | YES (q4e38): scrolled to the row, button inside the window, nothing covered | q4e38 |
| Q4 | a stand-in undoing CineMode's fade called a fight and its row marked? | forever | YES (q4e38): fight named, row marked 1 addon | q4e38 |
| Q5 | cost of a change's caller and of making the list? | forever | 4.7 us, 0.009 ms | q56a1 |

## Plan tree
Q1 no -> leave out the hook the BLOCKED line names on protected frames (SetPoint/Show/Hide first), keep SetAlpha (known clean, q3b44) and the refused calls, which need no hook.
Q2 unknown for the game's -> say Unknown, as now.

## Not covered
A real addon's refused calls: SimpleSpellEfficiency 0.3.0-beta was loaded in q56a1 and nothing was blocked in that one fight; pretend ones are in the offline check. Retail in game.

## Runs
- q56a1 (Forever, 13/3): hooks clean in a fight, docking right, cost measured. Found: callers all read as Cinematic, the list not scrolled to the row; also found GetAlpha secret for good on PlayerFrame, so the alpha asked for is judged now. Missed offline because its made-up stacks had no brackets.
- q4e38 (Forever, steps 1-2, 15/0): Q2, Q3, Q4 answered. All five questions closed; the full run (`/cine debug whychanges full`) is the confirm run before a commit.
