# Emote Vision's card spot with the Look tab's switch off: test ledger
Goal: the card stays where you drag it (Move, Edit Mode), with Style > General's Enable Style off or Emote Vision's Look tab Enable Page off; Edit Mode's right-click still puts it back above the speech lines (a player, 2026-11-28: "it keeps snapping back"). Fix card Tools/audits/2026-11-28-emote-spot-switch.md.
Code: Visions/EmoteVision.lua (ns.EmoteOpt's TAB, Place, the card's OnDragStop, the Edit Mode cover's OnMouseUp, ns.CreateEmoteVisionStylePanel's Position rows), Style/Studio/Frames/Visions.lua (emote Position part), Tools/offline/emotespotmatrix.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Enable Style off: the card dragged with Move stays where it's dropped, and after /reload? | forever | open | offline: ns.EmoteOpt gives the saved spot (emotespotmatrix); Place() on screen not run offline |
| Q2 | Only the Look tab's Enable Page off: the same? | forever | open | as Q1 |
| Q3 | Edit Mode's right-click with a switch off: back above the speech lines? | forever | open | writes the defaults (code read); not run offline |
| Q4 | With a switch off: the Look page's X, Y, Move, Reset and the Style Studio's Sits, Left/right, Down/up not greyed; the card's look, face and size still the defaults? | forever | open | Studio prop.free and pageSwitch = false (code read); look/size pinned in emotespotmatrix |

## Plan tree
All four in one run (the test skill decides the steps). Any NO: the card's Risk line names it; fix before v2.1.36.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
