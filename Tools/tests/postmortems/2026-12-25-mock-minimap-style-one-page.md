# Post-mortem: Mock: Minimap Style, one page
Date: 2026-12-25. Runs: 5 (budget 3), 0 wasted. Ledger: Tools/tests/minimapstylepage.md

## Runs (from the queue's history)
  run 1 q2bd8 minimapstylepage  | why first | answers: real letters and art show; the drawn minimap sits like the real one; every control works and undoes; the real minimap follows; cost | forever DONE pass=39 fail=0 skip=0; retail DONE pass=21 fail=5 skip=0
  run 2 qfe60 minimapstylepage views match live barfade | why next-build | answers: retail's zone bar in the theme, faded in CineMode, gone when hidden; WoW Forever: the round ring gone on Square, the row's place, Inside's layers | forever DONE pass=26 fail=5 skip=0; retail DONE pass=21 fail=0 skip=0
  run 3 qf336 minimapstylepage views match | why next-build | answers: no view scrolls, Size 200% too; the dial under the zone bar Inside; the drawing clean now that it hangs outside the scroll | forever DONE pass=20 fail=0 skip=0; retail DONE pass=15 fail=0 skip=0
  run 4 q57f2 minimapstylepage views match controls live editmode | why next-build | answers: whether the game takes Size and Header Underneath from us on both clients; the real map clear of its row and on the screen at 50, 100, 200% and Under; every part of the row gone on Hidden and back; the drawn one like the real one in each | forever DONE pass=95 fail=20 skip=0; retail DONE pass=98 fail=1 skip=0
  run 5 q0b6e minimapstylepage match editmode | why next-build | answers: every drawn part like the real one on WoW Forever at 100%, 200%, Under and a size from before; Under with a size from before clear and on the screen; the dial on its ring | forever DONE pass=83 fail=0 skip=0; retail DONE pass=79 fail=0 skip=0

## What went wrong
- Runs 1 to 3 passed Size and Hidden while both were wrong for the user: they read the map's width and the zone button's alpha, not where the big map sits nor the rest of the row. Runs 4 and 5 redid what run 1 should have settled.
- Run 4: WoW Forever's map box was taken from retail's xml (215 x 226; it is 250 x 250).

## What would have caught it before the run
- Looking at run 3's own Size 200% shot as a player would: the map lay over its row in it. It was noted as retail's layers, not as the size being wrong.
- Logging MinimapContainer's size in run 1.

## Changes made because of it
- Dev/MinimapStylePageTest.lua:275 editmode: where the real map sits against its row and the screen's edges at each size, and every part of the row on Hidden, by alpha and mouse; match in four states, not one.
- Tools/offline/minimappage.lua:189 the drawn row clear of the map, on its side, in every state.
- Tools/engine/rules/ui-frames.lua:1768 both.editmode.minimap-size-writable, with the box's size on each client.

## Cause
cause: missed-state
