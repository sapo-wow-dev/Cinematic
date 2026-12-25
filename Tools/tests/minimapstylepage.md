# Minimap > Style, one page: test ledger
Goal: the one-page Minimap Style draws right with real letters and art, every control works and undoes, the drawn minimap sits like the real one, the real one follows.
Code: Style/MinimapPage.lua, Style/RowKit.lua, Style/MinimapStyle.lua. Mock (OK'd by the user 2026-12-25): Tools/minimap-one-page-mock.src.html

## Known offline
- minimappage.lua (views, use, cost, kit; both clients): every view fits in English, long words, German, French and Russian; every control changes a setting and Undo puts it back; opening a view changes nothing.
- No saved setting renamed, no default changed: an existing minimap stays as it is.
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
