# Mouseover: deleting a group with its name box open no longer renames the next group (fix card)
Fix: Delete clicked while a group's name box had the cursor gave that name to the group after it
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: UI/ShowMouse.lua: the Delete button
Clients: both
Base: 1d39775cc36b76f241f5b22bf592d848a6288cb4

## Before / after
- Before: the box let go of its words after the group was gone, so the next group in its place took the name.
- After: the words go with the group; the others keep their names.

## Who relies on the old behavior
- Players, other features, tests: none.

## States (the matrix)
The first or last group, nothing, the same, a new or an empty name typed, then Delete or Enter.
Test: Tools/offline/hoverdeletematrix.lua forever
Test: Tools/offline/hoverdeletematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| hover-delete-forever | group=first leave=delete typed=new | * | * |
| hover-delete-retail | group=first leave=delete typed=new | * | * |
| hover-delete-forever | group=first leave=delete typed=same | * | * |
| hover-delete-retail | group=first leave=delete typed=same | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one button.
