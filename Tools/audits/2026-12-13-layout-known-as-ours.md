# Cinematic layout: known as ours with frames moved, and a layout list not read yet (fix card)
Fix: with the settings gone (a second PC, a reinstall) a Cinematic layout with 4 or more of its 18 frames moved was taken for the player's own, so they were switched to a new one; a layout list read as empty at login forgot ours and saved a list with only a new one
Found by: checkup 2026-12-13 (read in the code; an empty list at login is suspected only, from the note above Available)
Code: Profiles/Layouts.lua: LooksOurs, the login frame (Go)
Clients: forever makes the layout; the login wait is both's
Base: 0e218950

## Before / after
- Before: 80% of the places had to be ours (cf5f631d, never released). An empty list went on as if the player had no layouts: ours made, the list saved without theirs.
- After: a third of them, placed there (not the game's own places). A list with none while a saved one is on is asked again each second, 10 times, then goes on as before.

## Who relies on the old behavior
- Players: none. One whose own layout is named Cinematic stays theirs: their places aren't ours (a third would be 6 of 18 the same to the unit).
- Other features: RenameOld, ApplyProfileLayout: the same, later by the seconds waited.
- Other addons: none.
- Tests that encode it: layoutnamekit.lua (36, unchanged).

## States (the matrix)
Whose (ours with 0, 3, 4, 9, 12 moved; theirs with 0 or 3 places as ours) x the mark kept or gone x the list there or late.
Test: Tools/offline/layoutownedmatrix.lua

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| layout-owned | list=late | * | * |
| layout-owned | whose=ours-4 mark=gone | * | theirs as it was, 1 in all, on number 1 |
| layout-owned | whose=ours-9 mark=gone | * | theirs as it was, 1 in all, on number 1 |
| layout-owned | whose=ours-12 mark=gone | * | theirs as it was, 1 in all, on number 1 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: login only. Someone who copied our layout, named the copy Cinematic and deleted ours has the copy taken as ours. Not proven offline: whether the game's list is ever empty at login.
