# Quick Cams: test ledger
Goal: one-off camera moves on a key each or one wheel (dev copy only).
Code: Dev/QuickCams.lua, Camera/CameraScripts.lua (PlayCameraScript carry, EndCameraScript). Offline: Tools/offline/quickcams.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A key on a plain button sends down and up (hold to peek) | forever | YES, by an override binding | run 1 hold, rule forever.input.override-click-down-and-up |
| Q2 | Each move plays, returns, zoom back where it was; the turn looks right | forever | YES: back to the starting view, zoom within 0.1 | run 1 moves (shots) |
| Q3 | A move over another still returns the zoom | forever | YES, 7.1 -> 7.3 | run 1 over |
| Q4 | Wheel and page draw right (icons, ticks, slider, dropdown) | forever | YES | run 1 shots |
| Q5 | Keys set on the page (saved CLICK bindings) work after a /reload | forever | open | seen in use |

## Plan tree
Q1 no up: hold goes by an OnUpdate on IsKeyDown, or "Hold or tap" is dropped. Q2 a move wrong: fix its steps from the shots and the camera script log lines.

## Runs
| Run | Date | Command | Answered | Still open, and why |
|-----|------|---------|----------|---------------------|
| 1 (q603d) | 2026-12-19 | quickcams, Forever | Q1-Q4, 14 pass | Q5: in use. After the run: zoom speed capped at 50 (spin over zoom out asked about 60, refused), offline only so far |
| 2 (q2b43) | 2026-12-19 | quickcams moves, over | 9 pass: 50 is the zoom speed top; moves still return with the cap | Zoom creeps out after long zooms: 7.3 -> 7.4 (Zoom out), 7.4 -> 7.6 (Reveal), 7.6 -> 7.7 (over); cause not looked into |

Zoom creep, root (2026-12-19): the game rounds each zoom ask short; with smooth zoom off, StepZoom counted the asks and never asked for what was left. Fixed after the path's end (Camera/CameraScripts.lua); Tools/offline/zoomland.lua failed by 0.14 before and passes. Run 3 checks each move returns within 0.05.

Run 3 (q646d, 2026-12-19, Forever): 9 pass. Each move back within 0.01 (7.75 -> 7.78 over three long zooms). Screenshots match. Still open: Q5 only.
