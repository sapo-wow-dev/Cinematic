# EllesmereUI's cooldown bars in fights: test ledger
Goal: with EllesmereUI's cooldown manager, its cooldown bars come up in fights in CineMode with nothing set (B346)
Code: Support/EllesmereUI.lua (FollowItsRow), Frames.lua (FallbackTurns, ADDON_LEADERS); card Tools/audits/2026-12-31-eui-cooldown-rows.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | The rows' answers in every state (its row, own settings, circles) | both | as the card says, 160 cells | offline euicdrowsmatrix |
| Q2 | The bars hidden out of a fight, up in one, with nothing saved | forever | YES: 0.00 out of a fight, 1.00 in it, icons on its bar (shot) | q4027 |
| Q3 | Hidden in the fight with the following off (the player's case) | both | YES: the viewers aren't in the fight's list without the following; the icons are the viewers' children (3 and 2 there, 0 on its bar, q4027) | offline euicdfight |
| Q4 | Essential's show/hide key takes the other three along (B347) | both | YES, 48 cells | offline euicdkeysmatrix; not in game |
| Q5 | A bar brought back to the rest follows; Follow a row > None starts from EllesmereUI's row's ticks and stays None (B348, B349) | both | YES, 52 cells | offline euicdfollowmatrix; not in game |

## Plan tree
Q2 up, Q3 hidden: cause and fix proven, done. Q2 hidden: the log has each viewer's alpha, our fade and its row. Q3 up: another cause for the player's case; their /cine log.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-31 | queue q4027 euicd rowsout rowsfight | Q2 | Q3 in game: the test's fault. It switched the following off mid-fight, but a fight keeps the ticks it started with (tickTables.fightTicks). Settled offline instead |
