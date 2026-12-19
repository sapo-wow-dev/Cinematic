# v2.1.67: the matrix cells that changed since v2.1.66 on purpose (fix card, declaration only: no code fix)
Fix: none. The release's matrices found changes no card declared; each comes from a commit the user asked for.
Found by: release v2.1.67 (prerelease, "audit matrices vs v2.1.66"); the user 2026-12-19, "Yes, declare them".
Code: none
Clients: both
Base: v2.1.66

## Before / after
- Camera page's Cameras switches sit under cameraAuto (31409ac6).
- Overview's Allow outside CineMode is a pill, not a dropdown; it reads the same (809d6b81, 9b6be427, f4f7681e).
- Nameplates: the marks and the kind colors follow Nameplate Style's own switches, always (b8c60777).
- Search: "hide nameplates" finds Name Style's Hide delay first (eea405c8).
- Name Style: the guild or title line draws at the new size (eea405c8).
- Tint: Night starts at 40% on a new install (0.675 -> 0.8 drawn); existing players keep 65% (Migrations.lua NightKeepForOld).
- Sleeping ticks: the quest minute now settles on the same states as awake ones (commit not traced).

## Who relies on the old behavior
- Players: the changes above are what they see; each is flagged in the release review.
- Other features: none known.
- Tests that encode it: the matrices below.

## States (the matrix)
Each matrix's own states.
Test: Tools/offline/gatetreematrix.lua forever
Test: Tools/offline/gatetreematrix.lua retail
Test: Tools/offline/overviewoutsidematrix.lua forever
Test: Tools/offline/overviewoutsidematrix.lua retail
Test: Tools/offline/platecolorsshowmatrix.lua forever
Test: Tools/offline/platecolorsshowmatrix.lua retail
Test: Tools/offline/platepartsidlematrix.lua forever
Test: Tools/offline/platepartsidlematrix.lua retail
Test: Tools/offline/stylegameplatemarksmatrix.lua forever
Test: Tools/offline/stylegameplatemarksmatrix.lua retail
Test: Tools/offline/stylethemeundomatrix.lua forever
Test: Tools/offline/stylethemeundomatrix.lua retail
Test: Tools/offline/targetmarksgatematrix.lua forever
Test: Tools/offline/targetmarksgatematrix.lua retail
Test: Tools/offline/findrankmatrix.lua forever
Test: Tools/offline/findrankmatrix.lua retail
Test: Tools/offline/guildlinestylematrix.lua forever
Test: Tools/offline/guildlinestylematrix.lua retail
Test: Tools/offline/tintzonesoffmatrix.lua forever
Test: Tools/offline/tintzonesoffmatrix.lua retail
Test: Tools/offline/tickrestmatrix.lua

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| gate-tree-shape |  | cameraModes | cameraAuto |
| overview-outside-cinemode | switch=on tick=on | control=dropdown reads=Always | control=pill reads=Always |
| overview-outside-cinemode | switch=on tick=off | control=dropdown reads=CineMode | control=pill reads=CineMode |
| overview-outside-cinemode | switch=off | control=dropdown reads=Off | control=pill reads=Off |
| plate-colors-show | default=set style=on | bar=- | bar=kind@1.00 |
| plate-parts-idle | cine=off page=on arrow=off | health=0.00 arrow=0.00 calls=18 | health=0.00 arrow=1.00 calls=18 |
| plate-parts-idle | cine=off page=on arrow=off | health=1.00 arrow=0.00 calls=18 | health=1.00 arrow=1.00 calls=18 |
| style-game-off-plate-marks |  | switch=off | switch=on |
| style-theme-undo | page=handlePlateStyle from=reel pick=game | pick=off undo=on | pick=on undo=on |
| target-marks-gate | style=on smart=on always=off | not wanted | wanted |
| findrank-top | query=hide_nameplates | Nameplates [Nameplates] (page) | Hide delay [Name Style] |
| guild-line-name-style | style=on page=on icons=off tab=off | line=<Baker> alpha=half size=usual kept=no | line=<Baker> alpha=half size=big kept=no |
| guild-line-name-style | style=on page=on icons=off tab=on | line=<Baker> alpha=half size=usual kept=yes | line=<Baker> alpha=half size=big kept=yes |
| guild-line-name-style | style=on page=on icons=on tab=on | line=icon alpha=half size=usual kept=yes | line=icon alpha=half size=big kept=yes |
| tint-zones-off-time | own=none | night=0.675,0.727,0.922 | night=0.800,0.832,0.952 |
| tint-zones-off-time | zones=off own=strength | night=0.675,0.727,0.922 | night=0.750,0.790,0.940 |
| tint-zones-off-time | zones=off own=color | night=0.675,0.727,0.922 | night=1.000,0.600,0.600 |
| tint-zones-off-time | zones=on own=color | night=1.000,0.350,0.350 | night=1.000,0.600,0.600 |
| tick-sleep-states | minute=quest | settled states differ | same settled states |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: declarations only, no code. Not proven here: anything drawn in game.
