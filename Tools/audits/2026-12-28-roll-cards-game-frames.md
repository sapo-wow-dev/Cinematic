# Roll Vision's cards: the game's roll frames beside them (fix card)
Fix: rolling on Roll Vision's cards, the game's own roll frame came back after a Need or sat over our cards, and buttons stayed up once the cards couldn't have the rolls
Found by: release review of v2.1.78 (B255, B256, B257), 2026-12-28
Code: Visions/RollButtons.lua: B.Cover, B.Start, B.GiveBack; Visions/RollWindow.lua: BesideShift, RollsTop, ns.RollPanelBottom, Layout, HookRollFrames
Clients: both
Base: a10b62b3

## Before / after
- Before: a Need picked and its card gone early (closed with its x, or an item the loot history never lists): the game's frame came back with the number, for up to 5 s. A roll the game won't say anything about kept its own frame, right over our cards. The gamepad UI on mid-roll and a new roll: our buttons stayed up next to the game's frames.
- After: a roll of ours that's picked stays off the game's frame till the game closes it. With one of the game's frames left up, our cards go beside or under it (Popup location), as without the setting. The cards off: our buttons go at once.

## Who relies on the old behavior
- Players: only with "roll on the cards" on (rollTakeOver, off by default, new in v2.1.78).
- Other features: QoL/CenterPanels.lua lifts the game's frames by ns.RollPanelBottom, which says the same place the cards use.
- Other addons: none.
- Tests that encode it: none (rolltakeover, rolldragmatrix, rolldockmatrix, rollliftmatrix, rolllooks and rollpage run as before).

## States (the matrix)
Where the roll is (still open, your Need just rolled, the game's frame used again, the cards off mid-roll, a second roll that can't be read), where its card came from and how it went, Popup location.
Test: Tools/offline/rollframesmatrix.lua forever
Test: Tools/offline/rollframesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| roll-frames | when=need card=own | first=there second=none buttons=0 over=no | first=hidden second=none buttons=0 over=no |
| roll-frames | when=need card=closed | first=there second=none buttons=0 over=no | first=hidden second=none buttons=0 over=no |
| roll-frames | when=gone card=listed | first=none second=there buttons=0 over=yes | first=none second=there buttons=0 over=no |
| roll-frames | when=off | * | first=there second=there buttons=0 over=no |
| roll-frames | when=unread | * | first=hidden second=there buttons=1 over=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: off by default. No roll is ever without buttons (rolltakeover checks it). Not proven offline: a real group roll, the game's 5 s after a Need in game (read in its source, Forever); ledger Q7.
