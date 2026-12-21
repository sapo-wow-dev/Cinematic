# Minimap Hide "Day and night dial" comes back: test ledger
Goal: a ticked Hide box on the Minimap page keeps the part hidden
Code: Frames.lua (ns.SetFrameAlpha), Style/MinimapStyle.lua (HidePart)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does CineMode on/off show a ticked-hidden dial (our SetAlpha hook taken for a swapped no-op, the game's raw method used)? | forever | YES after a login; no in the session the box was ticked (the first write after the tick matched, so the hook was kept) | q875b |
| Q2 | Same for the zone button with "Zone bar" ticked? | forever | YES, the same as the dial | q875b |
| Q3 | Is it hidden after a login, and after CineMode on/off then? | forever | hidden at login, SHOWN after CineMode on and off (shot 131128) | q875b |

## Plan tree
Q1 yes: ns.SetFrameAlpha must not go round a frame MinimapStyle holds hidden; confirm with the same steps.
Q1 no: the dial is shown by something else; the log's entry lines (applied, base, own SetAlpha) say what wrote it.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-21 | minimapsquare dialfade dialreload diallogin | Q1 Q2 Q3: reproduced; 2 FAILs "before the tick" were the test's (fixed since) | the fix, not made yet |
| 2 | 2026-12-21 | minimapsquare hide dialfade dialreload diallogin (q342f) | Q4: yes, hidden through CineMode and a reload (shots 132212, 132257, 132305) | Q5: the hide step never turned the page on (test bug, fixed) |
| 3 | 2026-12-21 | minimapsquare hide (q84e6) | Q5: yes, unticked they come back | none: all answered |
