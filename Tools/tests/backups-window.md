# Backups window: test ledger
Goal: the Backups window in the settings pages' look, as the mock Tools/backups-window-mock.src.html; its slider deletes nothing till the window closes.
Code: Profiles/Backups.lua (on UI/WhyList.lua's shell). Test: Dev/KeybindSwitchTest.lua (backups), rehearsed by Tools/offline/settingskit.lua. Offline: Tools/offline/backupswindow.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Every line, click, both restores, themes, the slider's safety? | both | yes | offline backupswindow |
| Q2 | Real layout: nothing cut or colliding, each state on screen, beside the settings? | forever | yes, 6 shots seen | run 1 |
| Q3 | 20 backups: clipped to the list, the bar in the margin? | forever | yes | run 1 |
| Q4 | The game's slider: SetValue, closing with x trims? | forever | yes | run 1 |

## Plan tree
Q2 or Q3 no -> move the part the log and shots name, the same step again. Q4 no -> trim from the x and Escape both.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-27 | keybindswitch backups (q1472, Forever) | 20 of 20, no errors: Q2 to Q4 | nothing; retail and a real Restore click are offline only |
