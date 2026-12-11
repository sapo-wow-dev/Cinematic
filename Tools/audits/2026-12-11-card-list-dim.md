# Card Vision: a greyed Events row's situation words (fix card)
Fix: a card row greyed (its card off) dimmed its name and chips but not its new "· situation" words (6f72f48d)
Found by: release review 2026-12-11 (v2.1.51)
Code: UI/GridRows.lua: the list rows' chips.Refresh (item.dim)
Clients: both
Base: 1f18860e

## Before / after
- Before: on Card Vision's Events list, a card switched off showed its name half dimmed and "· Player vs. player" after it at full grey.
- After: the situation words dim with the name.

## Who relies on the old behavior
(`python -I Tools/audit.py refs row.suffix item.dim`)
- Players: none.
- Other features: only Card Vision's Events list passes item.suffix (6f72f48d); other GridRows lists have no suffix (the line is skipped).
- Other addons: none.
- Tests that encode it: none.
The review's other GridRows finding (rows left out of the pick not found by Settings search) did not hold: card-list-search finds every card, its type picked or not, on both clients (pinned here, no code change).

## States (the matrix)
card-list-search: the card (Duel, Reputation, Boss) x the pick (its type, another, All card types). card-list-dim: the card on or off.
Test: Tools/offline/cardsearchmatrix.lua forever
Test: Tools/offline/cardsearchmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| card-list-dim | card=off | suffix=1 | suffix=0.5 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one alpha on a list row's words, only on Card Vision's Events list.
