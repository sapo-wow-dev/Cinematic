# Cards: a card takes only its own line off the game's, never shown twice (fix card)
Fix: with another line on the game's line frame, the line a card had just taken stayed up beside the card (a quest's "3/8" twice, nearly every count in a fight)
Found by: player case 2026-12-11 (v2.1.52: 14 of the 17 quest lines in the log came within 2 s of a red error)
Code: Visions/CardMoments.lua: Take (BlankOwn, BlankIn, BlankLine, Look: new), the UIErrorsFrame AddMessage hook
Clients: both
Base: c33d4d40

## Before / after
- Before (since 4a3eba95 and eda6cd10, v2.1.50): "Not enough energy" shows in red; a second later a wolf dies: our Quest progress card shows 3/8 and the game's yellow "3/8" stays under it for up to 2.5 s. The same for Discovered's and Error messages' cards.
- After: the card's own line is blanked as the game puts it up (a moment after it's written: looked for each frame till 0.1 s after it's found, 1 s at most), the other line stays. Nothing else showing: the frame cleared, as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs OtherShowing Take UIErrorsFrame`.)
- Players: none want the line twice; the 2026-12-10 cards took it as the price of never losing the other line. That part is kept.
- Other features: ErrorText.lua (the frame's alpha, kinds switched off before AddMessage) untouched. The game's TryFlashingExistingMessage compares a line's text: a blanked one isn't flashed, the line is written again and its card takes it, as after a Clear.
- Other addons: none known hook the lines' SetText.
- Tests that encode it: cardlineclearmatrix.lua's pins (below); Dev/ZoneCardTest.lua step keeps only logged it, now a verdict. No ledger answer, no engine rule.

## States (the matrix)
The card taking a line (error, quest count, Discovered) x the line before it (none, yellow info, quest count, red error: new) x 1 s or 10 s before x the Quest progress row x letterbox up or down (new: down, red errors get no card and stay on the frame): 96 cells a client.
Test: Tools/offline/cardlineclearmatrix.lua forever
Test: Tools/offline/cardlineclearmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| card-line-clear | taker=quest other=error age=1s questRow=on bars=down | error+count | error |
| card-line-clear | taker=quest other=info age=1s questRow=on | info+count | info |
| card-line-clear | taker=discover other=error age=1s bars=down | error+discover | error |
| card-line-clear | taker=discover other=info age=1s | info+discover | info |
| card-line-clear | taker=discover other=count age=1s questRow=off | count+discover | count |
| card-line-clear | taker=error other=info age=1s bars=up | info+error | info |
| card-line-clear | taker=error other=count age=1s questRow=off bars=up | count+error | count |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/cardlineclearmatrix.lua | another line 1 s before, a card takes its line | both lines stay | only the other line stays | the user 2026-12-11: "Yes, that's OK" |

## Risk
low: the line frame's own text is blanked from our code, only while another line shows. A line may show for one frame before it's blanked. Proven in game on Forever (runs q91d1, qa603; ledger Tools/tests/card-line-own.md): each card's own line gone, the other kept. Not run in game: a real kill in a fight, and retail. A line not found stays as before and the log says so.
