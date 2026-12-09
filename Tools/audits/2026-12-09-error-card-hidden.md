# Cards: the Error messages card leaves hidden errors hidden (fix card)
Fix: with Hide error messages ticked for now's state (In combat / Out of combat), the Error messages card still took the game's red line and showed it in the letterbox, so the errors the player hid came back as cards
Found by: checkup 2026-12-09 (Tools/checkups.md, v2.1.45..9ec7bfbb; 8fb28efd)
Code: Visions/CardMoments.lua: ErrorLine
Clients: both
Base: 811984c5

## Before / after
- Before: Quality of life > Hide error messages > In combat ticked, Card Vision's Error messages row on, CineMode's letterbox up, in a fight: "Ability is not ready yet." shows as a card in the top bar.
- After: the line stays hidden, as the box says; nothing shows. Out of a fight with only In combat ticked (or the other way round), the card shows it as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ErrorLine hideErrorsInCombat hideErrorsOutOfCombat errorsHiddenByUs`, every hit read.)
- Players: only those with a hide box ticked and the Error messages row on (off for existing players, errorCardOffV1; on after a profile Reset or for new installs). None picked to see hidden errors as cards: the row reads "Hide error messages".
- Other features: Effects.lua's ns.UpdateCVars sets ns.errorsHiddenByUs as it hides the frame; the card now reads it (no write).
- Other addons: none.
- Tests that encode it: Tools/offline/errorsalphamatrix.lua (the frame's alpha, unchanged: the card reads its flag); Dev/CardEventsTest.lua step 8 errorline (runs with the hide boxes as they are: a player with them ticked sees it skip, the log says so); Dev/GatingTest.lua (the alpha). No ledger, no engine rule.

## States (the matrix)
The card's row on/off, the In combat and Out of combat boxes each on/off, in a fight or not, CineMode's letterbox up or not; both clients. 32 cells a client.
Test: Tools/offline/errorcardmatrix.lua forever
Test: Tools/offline/errorcardmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| error-card | card=on letterbox=up fight=yes boxIn=on | card | game alpha=0 |
| error-card | card=on letterbox=up fight=no boxOut=on | card | game alpha=0 |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with a hide box ticked and the Error messages row on; they now see what they picked (no red error). The card reads ns.errorsHiddenByUs, set by the same pass that hides the frame, so the card and the frame agree at every moment (the Calm Timer after a fight counts as the fight, as the frame does). Not proven offline: the game's own line arriving in a real fight with the box ticked (Dev/CardEventsTest.lua's errorline step with the box on would show it).
