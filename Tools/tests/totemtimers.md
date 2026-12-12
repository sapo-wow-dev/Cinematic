# Totem timers' own Show in row: test ledger
Goal: the totem timers (the small icons under the portrait) get a Show in row of their own, looking as they did till it's edited
Code: Frames.lua (ns.FOLLOW_DEFAULTS, ns.SetRowLeader, ns.TotemTimersDetach, ns.StartTotemTimers), UI/GridRows.lua; card Tools/audits/2026-12-12-totem-timers-row.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Where does the game put the timers? | forever | in PlayerFrame, or an unnamed holder in it while shown | 47 kit logs (addonKit frame.totems), the game's TotemFrame.xml |
| Q2 | Which addons move them? | forever | DaylightUI onto UIParent; EllesmereUI and FlareUI into frames of their own | their code, kit logs |
| Q3 | What's drawn for every state of the rows? | both | as pinned | Tools/offline/totemtimersmatrix.lua |
| Q4 | Do the real timers fade apart from the real portrait, both ways? | forever | YES | run 1 (qdb43) shots of steps 2 and 3 |
| Q5 | Following, do they still come and go with it? | forever | YES | run 1 (qdb43) shots of steps 1 and 4 |
| Q6 | The same on retail? | retail | open: the same code and offline result, no shaman run | not planned |

## Plan tree (step 3)
Q4 no -> the log says whether they were apart (IsIgnoringParentAlpha) and what they sit in: the detach, or a holder in between. Q5 no -> the same line says which row they start as.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-12 | totemtimers (qdb43), Forever 71346, level 25 shaman | Q4 Q5 by its four shots; its verdicts read nil (1 pass, 8 fail, 0 errors): the test's fault | Q6. The test read GetEffectiveAlpha, secret on the portrait (rule forever.alpha.secret-sticks, known before: not looked up). Fixed: our own fade level; not run again in game |
