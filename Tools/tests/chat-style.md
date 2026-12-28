# Chat > Style: test ledger
Goal: the game's chat windows with short channel names, another background, plain tabs and another font, each on its own, and the game's look back whole.
Code: Style/ChatStyle.lua, Style/ChatPage.lua, Style/StyleFonts.lua (FontFamilyMembers), UI/Chat.lua (DressCopy). Plan: Tools/chat-style-plan.md. Mock: Tools/chat-style-mock.src.html

## Known offline
- chatstyle.lua (both clients; kit = the in-game test's window steps rehearsed): every name choice on every kind of line and back; locked lines, the combat log and lines something else wrote left alone; background, tabs, letters on and back; another chat addon: ours stands aside; about 0.003 ms a line.
- chatstylepage.lua (views, use, cost, kit): both views fit, every control changes a setting and Undo puts it back, pointing saves nothing.

## Questions for the game (Forever)
| # | Question | Answer | From |
|---|----------|--------|------|
| Q1 | A stored line changed from the AddMessage hook: no blocked action or error, whispers' own windows and a fight included? | yes: out of a fight, in a whisper's window, in a fight, and put back to Full after it | runs 1 to 3 |
| Q2 | Which lines are locked (secret), and where? | none in the open world, none in a fight; a dungeon open | runs 1, 2 |
| Q3 | Which zoneChannelID has each channel? | General 1, LocalDefense 22; Trade, Services, TradeLocal none outside a city (Trade gets its T by name; the other two show their number) | run 1 step 3 |
| Q4 | Does a right-click on the short link still run? | yes, a menu opens | run 1 step 3 |
| Q5 | Does a font of ours stay after a size change and a /reload, with Russian, Chinese and its shadow drawn? | stays after both; Russian draws; lines were centered in run 1, start at the left in run 2; a Russian line and a Chinese line each draw, one with both shows boxes for the Chinese | runs 1, 2 |
| Q6 | Does the background follow the mouse's fade and CineMode, and come back whole? | yes: the mouse's fade, back whole, and gone with chat in CineMode | runs 1, 3 |
| Q7 | Plain tabs: the line follows the picked tab, a whisper's keeps its color? | yes, and yes (pink words, its icon) | runs 1, 2 |
| Q8 | Does the page look like the mock, nothing over anything? | yes, eight shots | run 1 steps 1, 2 |
| Q9 | Show just those messages: the short name too? | yes, in the picked font | run 3 |

## Plan tree
Q1 blocked: put the short name in as the line is drawn instead of in the store. Q5 Russian missing: the game's font for those alphabets by hand; not kept: apply again at the event the log shows. Q3 other numbers: fix ZONE_LETTERS.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qba4f) | 2026-12-28 | chatstyle, all | Q3, Q4, Q8; most of Q1, Q5, Q6, Q7 | Whisper step: sent to the first name only (Forever wants first and last). CineMode step: the test called GetEffectiveAlpha on a texture (none there; the stand-in had one), which ended the run before the fight. Both fixed, the stand-in too. The centered lines passed every verdict: only the shots showed them, so the test now checks each drawn line's alignment. |
| 2 (q8417) | 2026-12-28 | chatstyle whisper text cine fight | Q1 (but Full after a fight), Q5, Q7 | Q6 in CineMode and Q9: step 4's own whisper stayed unread, and Unread whispers (chatUntilWhisperRead) keeps chat up till its tab is clicked. After the fight: the check read the newest line in a busy window, not its own. Both fixed in the test. |
| 3 (q4c47) | 2026-12-28 | chatstyle cine fight | Q1, Q6, Q9 | Only Q2 in a dungeon. Retail not run in game. |
