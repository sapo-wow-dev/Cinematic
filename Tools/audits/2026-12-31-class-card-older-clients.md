# The Class card only where a class can be worn (fix card)
Fix: the Style page offered Class on the older Classic clients, where nothing can go on
Found by: release review (v2.1.82's, 2026-12-30)
Code: Style/Class/StyleBuilder.lua
Clients: both
Base: c30b1389

## Before / after
- Before: The game's, Class and Basic; Class switched pages off and put nothing on.
- After: the strip of themes, as before the sets.

## Who relies on the old behavior
- Players: on the older clients Basic's page goes too: its themes are all in the strip. No setting is written.
- Other features: StylePage.lua handles no sets throughout.
- Other addons: none found.
- Tests that encode it: none.

## States (the matrix)
The client's own number.
Test: Tools/offline/classsetclients.lua

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| class-card-clients | client=11508 | The game's, Class and Basic | the strip of themes |
| class-card-clients | client=11509 | The game's, Class and Basic | the strip of themes |
| class-card-clients | client=20506 | The game's, Class and Basic | the strip of themes |
| class-card-clients | client=38000 | The game's, Class and Basic | the strip of themes |
| class-card-clients | client=40402 | The game's, Class and Basic | the strip of themes |
| class-card-clients | client=50504 | The game's, Class and Basic | the strip of themes |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: nothing changes on WoW Forever or Retail. Not run on an older client.
Cost: two flags read once at load.
