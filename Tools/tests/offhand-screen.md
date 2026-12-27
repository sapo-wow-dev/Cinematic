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
| Q5 | Does a full-screen Vision's own art (near death in Fire, teleport, low breath) draw past the game screen, its cover sitting right on it? (player's shot, 2026-12-27) | both | YES on Forever, all three; retail by the code (LowHealth.lua's ArtScale, ScreenEffects.lua's Place, TeleportVision.lua's clouds and arms; nothing cuts it) | qd7e5 |
| Q6 | Does SetClipsChildren(true) on the cover cut it: own textures, masked ones, a child frame's, two frames down? | forever | YES, all of it (rule forever.frame.clipschildren-textures) | qd7e5 |

## Plan tree
Q3 spill -> anchor the card frames to ns.CoverSize / ns.GameScreen (Cards.lua:663 and its UIParent:GetWidth reads), then the same for each Q4 frame. No spill -> the player's effect is something this test doesn't show: ask for the shot and /cine log.

Q5 yes, Q6 yes -> ns.FitWorldCover sets the clip only while there is a game screen. Q6 no for a child's textures -> clip each drawer's frame too, or a ScrollFrame around it.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qd492 | 2026-12-18 | offhandscreen | Q1 PASS (8 covers on the stand-in) | step 2 hit a restricted StatusBar (test fault) |
| q33d1 | 2026-12-18 | offhandscreen | Q2: CinematicCameraWheel, SelfText, SelfTextMirror whole-window (hidden); Q3 YES: CinematicCard 0-2866, combat card centered on the whole window, band across; Q4: StatusSlot1, MinimapButton past the edge | card text scan and line 194 (test faults) |
| q59bd | 2026-12-18 | offhandscreen | Q3 fixed after Cards.lua change: shot shows the band stopping at the edge, "Combat" text 673-760 of 0-1433 (centered) | step 3 ended on an unguarded IsShown (test fault, fixed); Q4's list not reached |
| qd7e5 | 2026-12-27 | offhandscreen overflow | Q5 YES, Q6 YES: 3 shots spill left and above, the 3 cut ones stop at the gold lines; 0 errors | the fix itself wasn't built yet |
| qf8a9 | 2026-12-27 | offhandscreen overflow | The built fix (Effects.lua ns.FitWorldCover): 9 of 9 covers cut while spanned, 3 shots with nothing outside the gold lines, none cut after the span; 0 errors | real Offhand and retail not run in game |
