# Offhand game screen: test ledger
Goal: with Offhand's two-monitor span, no effect of ours reaches the second monitor (player, 2026-12-18, bug list B95).
Code: Support/Offhand.lua, Effects.lua (ns.CoverSize, ns.FitWorldCover), Visions/Cards.lua, Dev/OffhandScreenTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Do all ns.CoverWorld frames sit on a stand-in game screen? | both | open (offline: yes) | Tools/offline/offhandscreen.lua |
| Q2 | Which Cinematic frames stay anchored to the whole window (UIParent)? | both | open | run 1 step 2 |
| Q3 | Do cards (zone, combat) draw past the game screen's right edge? | both | open | run 1 step 3 |
| Q4 | Which other visible named frames of ours reach past the edge? | both | open | run 1 step 4 |

## Plan tree
Q3 spill -> anchor the card frames to ns.CoverSize / ns.GameScreen (Cards.lua:663 and its UIParent:GetWidth reads), then the same for each Q4 frame. No spill -> the player's effect is something this test doesn't show: ask for the shot and /cine log.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qd492 | 2026-12-18 | offhandscreen | Q1 PASS (8 covers on the stand-in) | step 2 hit a restricted StatusBar (test fault) |
| q33d1 | 2026-12-18 | offhandscreen | Q2: CinematicCameraWheel, SelfText, SelfTextMirror whole-window (hidden); Q3 YES: CinematicCard 0-2866, combat card centered on the whole window, band across; Q4: StatusSlot1, MinimapButton past the edge | card text scan and line 194 (test faults) |
| q59bd | 2026-12-18 | offhandscreen | Q3 fixed after Cards.lua change: shot shows the band stopping at the edge, "Combat" text 673-760 of 0-1433 (centered) | step 3 ended on an unguarded IsShown (test fault, fixed); Q4's list not reached |
