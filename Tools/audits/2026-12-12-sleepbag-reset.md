# Sleeping bag line: a reset of its Style tab puts it back in the middle (fix card)
Fix: Reset all on the Sleeping bag's Style tab, or the gold dot beside its Align, sent its line to the left of the top bar, not back to the middle where it starts
Found by: checkup 2026-12-12
Code: Visions/CardsPage.lua: Follow
Clients: forever (the bag's a Forever item; retail has no such tab)
Base: a71f3304

## Before / after
- Before: a reset made each setting follow the card type. The line comes with Align Center of its own (061ad933, not released), and its type's is Left: with only the Font changed, Reset all moved the line to the left, and the tab then said "None of its own".
- After: its settings go back to what they come with: Align Center, the rest following the type.

## Who relies on the old behavior
(`python -I Tools/audit.py refs CardIsOwn cardAlign_sleepBag CardKey`, read.)
- Players: nobody yet, the line's Align did nothing in v2.1.54. Someone who wants it on the left picks Left.
- Other features: the other cards that come with settings of their own (Rested, Kill streak, Entering and Leaving combat) still go to their type's on Reset all, as now: the user's pick, 2026-12-12 ("that line only").
- Tests that encode it: none. The card 2026-12-11-sleepbag-align.md's Risk notes the old dot.

## States (the matrix)
The card (the bag, Rested, Zone), its Align and Font as they come or changed, and each way to reset.
Test: Tools/offline/cardresetownmatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| card-reset-own | client=forever card=sleepBag way=all | align=default font=default | align=center font=default |
| card-reset-own | client=forever card=sleepBag align=picked way=dots | align=default font=default | align=center font=default |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one card's reset. Performance: nothing but at a click.
