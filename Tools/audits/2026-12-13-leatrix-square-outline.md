# Leatrix Plus's square minimap: the quest area's outline stays hidden (fix card)
Fix: on WoW Forever, with Leatrix Plus's square minimap, the blue quest area outline could show while CineMode hides the map; on retail, another addon changing the map's shape while it was hidden left it blank once it was back
Found by: bug B39 (a player's picture seemed to show it, not confirmed); the retail half by this card's matrix
Code: UI/NodeSweep.lua: the Minimap SetMaskTexture hook
Clients: both
Base: 93d1517c

## Before / after
- Before, WoW Forever: Leatrix Plus answers every mask with its square one from a hook of its own (Leatrix_Plus.lua 19828), inside our blank one's write. Our hook skipped anything set during our own write, so the square one stayed on. Retail: our hook blanked a mask set while the map was hidden, though nothing there puts one back (ns.SetMinimapBlobsHidden leaves retail's alone).
- After: theirs is blanked again, once (its guard is up then, so it doesn't answer), and is the one put back as the map shows. Retail: no hook.

## Who relies on the old behavior
- Players: nobody. Other features: ns.SetMinimapBlobsHidden is called by Frames.lua's tick as the map fades or shows only. Style's square minimap sets its mask itself: kept as the one put back, as before.
- Other addons: any that sets a mask while the map is hidden gets it back as the map shows, as before.
- Tests that encode it: leatrixmask.lua, written failing for B39.

## States (the matrix)
No such addon, its hook after ours or before x hidden, hidden and its own refresh, shown, refreshed then shown, hidden twice.
Test: Tools/offline/leatrixmask.lua forever
Test: Tools/offline/leatrixmask.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| leatrix-mask | client=forever addon=after last=hidden | square | blank |
| leatrix-mask | client=forever addon=after last=hidden-twice | square | blank |
| leatrix-mask | client=forever addon=before last=hidden | square | blank |
| leatrix-mask | client=forever addon=before last=hidden-twice | square | blank |
| leatrix-mask | client=retail addon=after last=hidden-refreshed | blank | square |
| leatrix-mask | client=retail addon=before last=hidden-refreshed | blank | square |
| leatrix-mask | client=retail addon=after last=refreshed-shown | blank | square |
| leatrix-mask | client=retail addon=before last=refreshed-shown | blank | square |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the minimap's mask only. Not proven offline: the outline itself in the game with Leatrix Plus on (its ledger's run).
