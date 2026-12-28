# The old welcome window: Quality of Life's links come and go with it, no reload (fix card)
Fix: turned on after a login without it, its links were missing from the shelf till a reload (B286).
Found by: release v2.1.79's audit, 2026-12-28
Code: Profiles/Welcome.lua: the parts left out, Recount
Clients: Classic Era's window only (Forever and retail have the new one, with no shelf)
Base: f51b2fc9

## Before / after
- Before: the links were taken out at login for good. Quality of Life can be switched without a reload since v2.1.79.
- After: they're left out as the shelf is drawn (ns.HasOptionsPage), and drawn again when it's switched.

## Who relies on the old behavior
- Players: none.
- Other features: the other parts still need a reload, so they're taken out at login as before.
- Other addons: none.
- Tests that encode it: none; shelfswitches.lua passes as before.

## States (the matrix)
Logged in with it out or in; switched since never, once or twice, the shelf open.
Test: Tools/offline/welcomeqolmatrix.lua

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| welcome-qol-links | login=out switched=1 | none of its, others there | its links, others there |
| welcome-qol-links | login=in switched=1 | its links, others there | none of its, others there |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Classic Era only; one more word in a string made as the shelf updates.
