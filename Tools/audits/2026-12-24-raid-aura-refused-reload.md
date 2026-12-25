# Raid aura switches: work again after a refused reload (fix card)
Fix: on WoW Forever, a reload that was asked for and didn't happen left the raid Buffs and Debuffs rows doing nothing for the rest of the session.
Found by: v2.1.73 release review (B149)
Code: Frames.lua: ns.RaidAuraReload
Clients: forever (the stand-in only exists there)
Base: a2b63c4b

## Before / after
- Before: the reload call set a flag that only a new UI cleared.
- After: ten seconds later, if the UI is still here, the flag goes and each row's switch is set as its row says.

## Who relies on the old behavior
- Players: Forever, in a group, raid aura rows faded, a reload refused.
- Other features: the reload itself is as in 2026-12-23-frames-raid-aura-reload.md: let go at the call, kept off till the UI is gone.
- Other addons: none.
- Tests that encode it: raidaurareloadmatrix.lua, its pins unchanged, an exit added (refused).

## States (the matrix)
The row held or free; in a fight or not; logout, reload, a refused reload.
Test: Tools/offline/raidaurareloadmatrix.lua forever
Test: Tools/offline/raidaurareloadmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| raid-aura-reload | client=forever world=held exit=refused | * | later=0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one timer per reload call. A reload slower than ten seconds after its call would switch the auras off again before the teardown (the known login error); the call and the teardown are a frame apart in the runs of 2026-12-23.
