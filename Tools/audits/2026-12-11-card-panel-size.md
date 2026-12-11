# Card Vision: the Events panel's Size for bar types, and Reset page (fix card)
Fix: a bar card type's Size (what it uses with no letterbox up) couldn't be changed on the Events tab, and Card Vision's Reset page no longer put back the types' Size (6f72f48d)
Found by: release review 2026-12-11 (v2.1.51); the user picked "Fix it" for the Reset flag
Code: Visions/CardsPage.lua: the Events tab's panel (RefreshPanel, PanelSlider rows), its RecordKey list
Clients: both
Base: 1f18860e

## Before / after
- Before: a Top bar or Bottom bar type (or spot) picked showed Letterbox scale and Font only; outside CineMode those cards play in the lower third, screen center or a bar of their own at their Size, which only the Card Types tab could change. Reset page on Card Vision left every type's Size, Letterbox scale and Font as they were.
- After: a bar's types show Letterbox scale, then Size (its tooltip says a bar's cards use it with no letterbox up), then Font; the "keep their own" line counts all three. Reset page on Card Vision puts back each type's Size, Letterbox scale and Font (the panel's three), as it put back Size before 6f72f48d. The tile tooltip says "Click to show its cards below and change its look." (no preview any more), and the notch box's tooltip is one string, so it's translated. The panel reads the card list once per repaint, not once per field.

## Who relies on the old behavior
(`python -I Tools/audit.py refs cardLookSize CardStyleKey RecordKey sizeName`)
- Players: none rely on Size missing; Reset page now also resets type looks the panel shows (Font and Letterbox scale were never reset there).
- Other features: the Card Types tab (Card Styles page) records the same keys for its own Reset (unchanged). /cine find for a type's Size still goes to the Card Types tab, where the type's own Size slider is (the panel's slider covers several types, no one key).
- Other addons: none.
- Tests that encode it: Tools/offline/cardspots.lua (panel rows), Dev/CardEventsTest.lua (in game: panel steps).

## States (the matrix)
The pick (a type, a spot, All card types) x where (a bar or not); the panel's three fields x where for Reset.
Test: Tools/offline/cardpanelmatrix.lua forever
Test: Tools/offline/cardpanelmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| card-panel-rows | pick=type where=bar | scale=shown size=hidden font=shown | scale=shown size=shown font=shown |
| card-panel-rows | pick=spot where=bar | scale=shown size=hidden font=shown | scale=shown size=shown font=shown |
| card-panel-reset | field=Size | kept | reset |
| card-panel-reset | field=BarScale | kept | reset |
| card-panel-reset | field=Font | kept | reset |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/cardspots.lua | Danger (top bar): Letterbox scale, not Size | Size hidden | Letterbox scale, then Size | the user, 2026-12-11: "Yes, change them" |
| Tools/offline/cardspots.lua | top bar: Letterbox scale shown, Size hidden | Size hidden | Size shown | the user, 2026-12-11: "Yes, change them" |
| Dev/CardEventsTest.lua | the Top bar spot's panel verdict (and its clear-of-each-other list) | no Size in a bar | Letterbox scale and Size | the user, 2026-12-11: "Yes, change them" |

## Risk
low: players who open Card Vision's Events tab with a bar type picked (one more slider) or press Reset page there (type looks put back too). Not proven offline: the panel's second row placed clear of Font in game (the stand-in keeps no points); a question for the card-events-tab ledger.
