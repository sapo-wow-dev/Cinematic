# Darker in caves (the Vignette's Caves): test ledger
Goal: the screen's edges go darker in a cave, back to your strength outside (the user picked "Darker in caves", 2026-12-28).
Code: Atmosphere/Caves.lua, Atmosphere/Tint.lua, Atmosphere/VisualsPages.lua (Screen Effects), UI/ShowKit.lua (ns.CardShowIn)
Offline: Tools/offline/caves.lua (both clients), Tools/offline/cavestest.lua (the game test, rehearsed)

Known before any run: IsIndoors flips at a building's door, plain in fights (rules forever.player-state.*); a subzone change
always has a zone event (forever.player-state.change-events); Forever's maps have no kind for caves (tintZoneDump 2026-12-18).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Is IsIndoors true in a cave, and false on the hill at its mouth? | forever | yes, both, at the mouth: one flip each way (Skulk Rock) | run 1 step in |
| Q2 | Does the cave's name (GetSubZoneText) show inside, and is it the minimap's too? | forever | yes, minimap the same; the hill outside has it too, so the roof is needed | run 1 step in |
| Q3 | Which area names are caves (our own list of ids)? | forever | picked from 1421 names: caves.IDS (names in Tools/tests/logs/2026-12-28-forever-area-names.txt) | run 1 step names |
| Q4 | Does the strength fade in and back out on a real walk? | forever | yes: 0.25 to 0.66 in 2 s, back in 2 s, in a fight too | run 1 steps in, out |
| Q5 | Does the page look as the mock does, every choice in its place? | forever | yes (the Always shot); When...'s choices by their places only, no shot | run 1 step page |

## Plan tree
Q1 yes, Q2 yes -> fill caves.IDS from Q3, one offline check, done. Q1 no (outdoors in there) -> the name alone, the hill
around it too: the "in" lines show where the name starts. Q2 no name inside -> the zone event lines show what does change.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-28 | q3e8e (/cine debug caves) | Q1-Q5, 13 pass, 0 errors | Not seen in game: the filled list (picked after the run; Skulk Rock is on it), Retail |
