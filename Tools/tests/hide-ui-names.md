# Hide the UI: pet names: test ledger
Goal: the Hide the UI key leaves no pet names on screen.
Code: UI/HideUI.lua (ns.ToggleUI), Effects.lua (names and plates), Dev/PetPlateTest.lua (`petname hidden`)

Report (the user, 2026-12-14): the Hide the UI key doesn't hide pet names.
Known from code and log: the key only calls the game's SetUIVisibility, as
Alt+Z does, and changes no name setting. The friendly pet name settings were
already 0 at that day's login (yours) and 0 in CineMode.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Who draws the name left up: a nameplate (the game's text or ours), or the game over the head? | forever | open | run 1 |
| Q2 | Does SetInWorldUIVisibility(false) hide it? | forever | open | run 1 |
| Q3 | Do the pet plate settings off hide it? | forever | open | run 1 |
| Q4 | Do the pet name settings decide it with the UI hidden (CineMode off)? | forever | open | run 1 |

## Plan tree
Q2 yes -> call it with the key (one call per press). Q2 no, Q3 yes -> hold pet
plates off while hidden. Only Q4 yes -> hold the pet name settings off while
hidden. A text of ours up on a hidden plate -> fix where it's drawn.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| - | not run: taken off the queue 2026-12-14, the user "for now" | petname hidden | | Q1-Q4 |
