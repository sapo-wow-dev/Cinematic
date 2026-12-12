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
| Q7 | A player's report (2026-12-12): totems mess up the Leaf portrait, "sliding it partially upwards". Does any part of it move as a totem lands, or as the look's put on with one up? | forever | NO, out of fights with no other addon: nothing 0.3 px off as it lands, put on again or picked with it up | run 2 (qa1a8) |
| Q8 | Do the timers cover the Leaf's corner? By how much, over or under its ring, next to Circle and the game's own? | forever | NO: a small gap with the Leaf, Circle, Moonlit Glade and the game's. Only the border's empty box reaches 1.3 px into the Leaf's corner | run 2 log and shots |

## Plan tree (step 3)
Q7 yes -> the log names the part, how far and when: keep it in place. Q7 no, Q8 yes -> it's the timers over the ring: the log has the overlap, the levels and the shots to size a nudge from (the timers right or down by that much, with a shape of ours only). Both no -> ask the player for /cine log and a picture. Not in this run: a fight (a look put on in one waits for its end), retail.
Q4 no -> the log says whether they were apart (IsIgnoringParentAlpha) and what they sit in: the detach, or a holder in between. Q5 no -> the same line says which row they start as.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-12 | totemtimers (qdb43), Forever 71346, level 25 shaman | Q4 Q5 by its four shots; its verdicts read nil (1 pass, 8 fail, 0 errors): the test's fault | Q6. The test read GetEffectiveAlpha, secret on the portrait (rule forever.alpha.secret-sticks, known before: not looked up). Fixed: our own fade level; not run again in game |
| 2 | 2026-12-12 | totemtimers leaf (qa1a8), Forever 71346, level 25 shaman | Q7 Q8: not reproduced here (4 pass, 1 fail: the test judged the border's empty box; now the icon's) | The report itself: the player's client, version, addons and look unknown. Not tried: a fight, a look put on in one, retail, other addons |
