# Buff running out: a buff in two groups (fix card)
Fix: a buff in two groups never showed when one of the two was switched off
Found by: release review (v2.1.83's, 2026-12-31)
Code: UI/BuffEnding.lua: Times; UI/ShowPages.lua: TakeOut, AddBuff
Clients: both
Base: 1d4309b4

## Before / after
- Before: a buff in a group that's off never showed, though another group with it, or its own row, was on. Adding an armor put one already in another row's group into its own too, and taking a buff out took it out of one group only.
- After: on wins over a group that's off; a buff's own row switched off still hides it. An armor added comes with only the others no row has, and a buff taken out leaves every group.

## Who relies on the old behavior
- Players: who has such a list sees that buff run out again. The one list is new in v2.1.83; nothing saved is rewritten.
- Other features: BuffEndingSuggest still leaves out what's in any group. TakeOut and AddBuff are the page's own.
- Other addons: none (Support/: 0).
- Tests that encode it: buffending's "a group switched off: all of it" and showpagesmatrix's group clicks: kept.

## States (the matrix)
Times: each of two groups holding the buff (none, on, off), its own row (none, on, off), long or short. The page: Frost Armor's row on or off, what its group holds, another row's group with Mage Armor, which one is added.
Test: Tools/offline/buffending.lua forever
Test: Tools/offline/buffending.lua retail
Test: Tools/offline/buffgroupsmatrix.lua forever
Test: Tools/offline/buffgroupsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| buff-two-groups | groupA=on groupB=off own=none | none | shows |
| buff-two-groups | groupA=off groupB=on own=none | none | shows |
| buff-two-groups | groupA=off own=on | none | shows |
| buff-two-groups | groupB=off own=on | none | shows |
| buff-groups | holds=mage add=ice | still in 0 groups; comes with mage | still in 0 groups; comes with none |
| buff-groups | holds=both add=ice | still in 0 groups; comes with mage | still in 0 groups; comes with none |
| buff-groups | holds=none second=on add=ice | still in 0 groups; comes with mage | still in 0 groups; comes with none |
| buff-groups | holds=none second=off add=ice | still in 0 groups; comes with mage | still in 0 groups; comes with none |
| buff-groups | holds=both add=mage | * | still in 0 groups; comes with none |
| buff-groups | holds=mage second=on add=mage | still in 1 groups; comes with ice | still in 0 groups; comes with ice |
| buff-groups | holds=mage second=off add=mage | still in 1 groups; comes with ice | still in 0 groups; comes with ice |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a buff in two groups, or in one with a row of its own (a shared code, or two armors added). Not seen in game.
Cost: the same lookups a buff, one fewer for those on Always; the page's, one small table as a buff is added.
