# Minimap > Style, one page: test ledger
Goal: the one-page Minimap Style draws right with real letters and art, every control works and undoes, the drawn minimap sits like the real one, the real one follows.
Code: Style/MinimapPage.lua, Style/RowKit.lua, Style/MinimapStyle.lua. Mock (OK'd by the user 2026-12-25): Tools/minimap-one-page-mock.src.html

## Known offline
- minimappage.lua (views, use, cost, kit; both clients): every view fits in English, long words, German, French and Russian; every control changes a setting and Undo puts it back; opening a view changes nothing.
- No saved setting renamed, no default changed: an existing minimap stays as it is (a size of ours from before stays, growing from its corner; a Hidden from before hides the name only, till picked again).
- The minimap on the stage is drawn (the game has one Minimap: forever.minimap.no-second-minimap); the map picture is the game's tile 204454.

## Questions for the game
1. Do the letters and the art show (ring, row, dial, map picture)? views, its shots
2. Does the drawn one sit where the real one does? match
3. Does each control work and undo there? controls
4. Does the real minimap follow, and come back? live
5. What does it cost? cost

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q2bd8) | 2026-12-25 | minimapstylepage, both | 1, 3, 5 yes; 4 yes (size, zone bar, shape); 2: WoW Forever within 4, retail's row 9 too far right. 20 shots opened | The shots showed what no verdict checked: the round ring over the real square map when Square is clicked on a theme (an older bug, MinimapStyle.lua: the ring's color put back after it was hidden); Inside's layers; retail's zone bar never takes the theme (ZoneTextButton.BorderTop, not cluster.BorderTop). Page: positions, layers, no Look row on retail. Test: limit 2.5, the ring's alpha on a theme |
| 2 (q2fd8) | 2026-12-25 | views match live, retail (WoW Forever's half taken into run 3) | 2 on retail: every part within 2.5 | The user said yes to themes dressing retail's zone bar (ZoneBarArt: ZoneTextButton.BorderTop, ours hung on the button). Run 3: barfade on both, match and live on WoW Forever |
| 3 (qfe60) | 2026-12-25 | views match live barfade, both | Retail all 21: the zone bar in the theme, faded with its button, gone when hidden. WoW Forever: the round ring gone on Square, the row exact | Found: the round Zone bar view scrolls by 1.8 (clipped art counts in the scroll's length: the drawing now hangs on the page, not in what scrolls); the dial over the zone bar Inside (levels from a stale base). The clock's FAIL was the test's (left edges of centered words). Run 4: views (with Size 200%) and match |
| 4 (qf336) | 2026-12-25 | views match, both | All pass (WoW Forever 20, retail 15), 26 shots opened: no view scrolls, Size 200% too; the dial under the zone bar Inside; every part within 2.5 of the real one | Nothing on the page. Seen: at Size 200% on retail the map's own things cover the zone's name (Size grows the map only) |
| 5 (q57f2) | 2026-12-25 | views match controls live editmode, both | The game takes Size and Header Underneath at once on both; the map clear of its row and on the screen at 50, 100, 200%, 200% under; Hidden clears all six parts, Undo brings them back; retail drawn exact. 53 shots opened | WoW Forever: the drawn row up to 14 off away from 100% (its box is 250 x 250, not 215 x 226); a size from before with Under ran off the top (now picking Under makes it the game's); seen in the shots only: a size from before left the dial off its ring (now moved with it). Run 6: match and editmode |
| 6 (q0b6e) | 2026-12-25 | match editmode, both | All pass (WoW Forever 83, retail 79), no errors, 20 shots opened: every drawn part like the real one in all four states; Under on an older size clear and on the screen; the dial on its ring | Not seen in game: the copy made of one of the game's own layouts, and the rows grey in a fight (both pass offline) |

## Reevaluation before run 4
- Broke: the user's report after run 4: a big map lies over its row and off the screen, in game and drawn; Hidden left the clock, tracking, calendar and count. Our tests passed as they read the map's width and the zone button's alpha only.
- Unknown: whether the game takes a write of the minimap's Size and Header Underneath at once, on both clients (proven for the raid-style party switch only: retail.editmode.raidstyleparty-writable).
- Offline: minimappage.lua with a stand-in Edit Mode (one write a change, Undo, a preset copied when asked, a fight, Edit Mode open, none at all), the drawn row clear of the map on its side at every size; squaremap.lua the older size from its corner, all six parts of the row hidden and back.
- Covers: views and match at 100%, 200%, Under and a size from before; controls; live; editmode where the real map and its row sit and every part of Hidden, with shots; both clients.
- Why the game: only it applies an Edit Mode layout and lays the cluster out again.

## Reevaluation before run 5
- Broke: the box round the map taken from retail's xml for both clients; WoW Forever's measures 250 x 250. The dial off its ring had no check.
- Unknown: whether the drawn row now sits like the real one on WoW Forever at 200%, Under and a size from before; whether the dial follows the bigger map.
- Offline: minimappage.lua (Under folds an older size into Edit Mode's, Undo), squaremap.lua (the dial moved with the map and put back).
- Covers: match reads every drawn part against the real one, the dial too, in all four states; editmode does Under on a size from before, with shots; both clients.
