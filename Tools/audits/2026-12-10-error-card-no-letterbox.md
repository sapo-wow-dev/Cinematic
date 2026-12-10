# Cards: a red line with no letterbox up skips the Error messages card's gates (fix card)
Fix: with the card set to the letterbox's bar only and no letterbox up (out of CineMode), every red line still ran Fire and CardAllowed before being left to the game
Found by: audit 2026-12-09 (checkup, Visions/CardMoments.lua:441)
Code: Visions/CardMoments.lua: ErrorLine
Clients: both
Base: 8b6c0747

## Before / after
- Before: the game's line stayed (right), after the card's gates were asked each time.
- After: the same line stays, nothing asked. Every other case as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ErrorLine CardErrorLine CardAllowed`.)
- Players: none; what they see is the same.
- Other features: /cine why's cards line for an error left this way: the log line "left to the game: no letterbox up" as before (Fire's own skipped note isn't made for it now).
- Other addons: none.
- Tests that encode it: errorcardmatrix.lua, errorcard.lua: kept.

## States (the matrix)
The letterbox up or not x the card's place (top bar, the screen) x its no-letterbox choice (Don't show, a bar of its own).
Test: Tools/offline/errorcardcostmatrix.lua forever
Test: Tools/offline/errorcardcostmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| error-card-no-letterbox | letterbox=none place=top fallback=none | line, asked | line, not asked |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the early leave reads the same look fields Fire does. A look field read is a resolved setting each red line (cheaper than Fire and CardAllowed).
