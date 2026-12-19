# Leatrix Plus flight times: test ledger
Goal: on a route you haven't timed, the Flight departure card and its line use the time on Leatrix Plus's flight bar.
Code: Support/LeatrixPlus.lua (ns.LeatrixFlightDuration), Camera/Camera.lua (ns.FlightDuration), Visions/CardsPage.lua (the setting), Dev/LeatrixPlusSupportTest.lua (leatrixflight). Offline: Tools/offline/leatrixflight.lua, leatrixflightkit.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Can their flight table be used? | - | NO: All Rights Reserved and private to the addon; only the bar on screen is read | CurseForge project 94855, 2026-12-19 |
| Q2 | Does the bar show "m:ss" left at takeoff? | forever | YES, and it answers mouse=true in flight: that was why run 1 read nothing. The read checks the place it names instead | q0986 |
| Q3 | How close is it to the real landing? | forever | Darkshire to Lakeshire: bar said 60 s, landed after 60 s (one route) | q0986 |
| Q4 | Does the setting fit Card Vision > Settings? | forever | YES: shown, not greyed, covers nothing | q9975 |
| Q5 | Hide its flight bar: out of sight from takeoff, time still read, back when unticked, nothing covered on the page? | forever | YES: parts at 0 and no mouse from takeoff, time still read, parts back when unticked, both boxes cover nothing. Its bar didn't show on screen after unticking: the whole bar was at 0.04 alpha, its Addon Frames row's fade in CineMode | q1ea5 |

Hiding it sets its parts' alpha to 0, never the bar's (our row fades own that), so no fade can undo it. Its code never sets alpha on them (read 2026-12-19).

## Plan tree
Q2 yes -> done. Q2 no -> the run logs the bar's text and what the card got: fix the finder from that.
Retail: its copy has no flight data files. Classic Era: not checked.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-19 | leatrixflight (q9975) | Q4 | Q2 Q3: our read returned nothing and the test did not log why (test gap, now logged) |
| 2 | 2026-12-19 | leatrixflight (q0986) | Q2 Q3 | nothing: 11 pass, 0 fail |
| 3 | 2026-12-19 | leatrixflight (q1ea5) | Q5 | nothing: 20 pass, 0 fail |
