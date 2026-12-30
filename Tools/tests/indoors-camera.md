# Indoors camera: test ledger
Goal: walking into a building zooms in to about 4 yards, walking out zooms back to the distance you had (the user, 2026-12-28).
Code: Camera/IndoorCam.lua, Dev/IndoorCamTest.lua, Tools/offline/indoorcam.lua (95 checks, both clients)
Status: every question answered in run 1 (Forever). Not run in game on retail or in a cave. B317 (a flight from an indoor flight master stayed zoomed in): fixed 2026-12-29, passed on Forever (run 2).

Known before any run: IsIndoors flips at a building's door and is plain in fights on Forever (rules forever.player-state.*);
GetCameraZoom never shows a wall's pull-in; zooms are asked in whole fiftieths of a yard.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does it zoom in once you're through the door, and land on 4, one way? | forever | yes: 11.99 to 4.01, 0.00 back | run 1 step 2 |
| Q2 | Does it land on your own distance once you're out, one way? | forever | yes: 4.02 to 11.98 of 11.99, 0.00 back | run 1 step 4 |
| Q3 | How often does IsIndoors flip on one walk through a door (is the 0.5 sec wait enough)? | forever | once each way (Stormwind Trade District inn) | run 1 "indoors:" lines |
| Q4 | Its slider moved and a scene played inside: does it end on the indoors distance? | forever | yes: 6.01, 4.01, and 4.02 after a scene at 8 | run 1 step 3 |
| Q5 | Do its page and its row look right? | forever | yes; its "+ More" would have opened an empty card: hidden after the run, checked offline | run 1 step 1 shots |
| Q6 | Taking a flight from Stormwind's indoor flight master: back at your distance within 5 s in the air, one way (flight's slow zoom off)? | forever | yes: 3.99 to 11.98 of 11.99 by about 3 s, 0.00 back (offline, the old code stays at 4) | run 2 step 5 |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-28 | q1417 (/cine debug indoorcam) | Q1-Q5, 16 pass, 0 errors | nothing |
| 2 | 2026-12-29 | /cine debug indoorcam flight (q08bc) | Q6, 5 pass, 0 errors | nothing |
