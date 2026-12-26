# Range Vision's update keeps the Alerts tab's off and every click row's look (fix card)
Fix: players who had Range Vision's old Alerts tab off would have seen it come on; a second to fourth click row's own look was reset with the Look page off
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: Migrations.lua: ns.RangePageForImport
Clients: both
Base: 133803c735e5cd7d7f3bd348b86afc5741d31673

## Before / after
- Before: the one page has no Alerts switch: Range Vision still ran as off, with no way to turn it on; an extra click row lost the look picked for it.
- After: the page's own switch is off for them, so turning it on works; every row keeps its look.

## Who relies on the old behavior
- Players: only those with either setting saved. The user, 2026-12-26: "Yes, page switch off".
- Other features: imported codes and saved profiles go through the same function.
- Tests that encode it: rangepagekeep, rangekeepmatrix (golden files): unchanged, they have neither state.

## States (the matrix)
The page on or off, its Alerts tab on or off, its looks on, off, or under Enable Style off, the second click row's look picked or not.
Test: Tools/offline/rangealertsoffmatrix.lua forever
Test: Tools/offline/rangealertsoffmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-alerts-off-forever | page=on alerts=off | * | * |
| range-alerts-off-retail | page=on alerts=off | * | * |
| range-alerts-off-forever | look=off click2=yours | * | * |
| range-alerts-off-retail | look=off click2=yours | * | * |
| range-alerts-off-forever | look=styleoff click2=yours | * | * |
| range-alerts-off-retail | look=styleoff click2=yours | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: once, at the update, for those two saved states only.
