# Mouse button 4 goes back a settings page: test ledger
Goal: the back thumb button over the settings shows the Cinematic page you were on before, as in a browser.
Code: UI/PageBack.lua; Options.lua (HearPageBack, HubPageNow, KeybindListening, NotePage calls); UI/SettingsPage.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Every page goes back to the right one; nothing in a fight, with a modifier, off the window | both | yes | Tools/offline/pageback.lua |
| Q2 | A binding on the button stays quiet over a frame, GLOBAL_MOUSE_DOWN fires | forever | yes over the minimap | rule forever.binding.mouse-button-over-frame |
| Q3 | The same over the Options window, and the bottom thumb button is Button4 | forever | yes: Button4, MOVEBACKWARD did not run | run 1 step press |
| Q4 | Going back by our code lands in the real window, nothing blocked | forever | yes, 25 to 37 ms a step back, 0 errors, 0 blocked | run 1 step walk |
| Q5 | In a view of a Style page: one view back, as its Esc, then the page before | both | yes offline, 13 pages | Tools/offline/pageback.lua (style-pages-back) |
| Q6 | The same press with a list open on the page: the list shut and one view back | both | open: the game's order of the press between the two; the code gives the same either way | |

## Plan tree
Q3 another button or your key runs too -> the log has the button and whether you moved. Q4 bounces -> the log has the page shown and the pages kept.
Known limit: with Forever's gamepad UI on a page opened from code can bounce back (rule forever.gamepad.opentocategory-bounces-back).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q620b) | 2026-12-29 | pageback | Q3 Q4: 12 pass, 0 fail | nothing on Forever; Retail and the gamepad UI not run in game |
