# Backups window: a line restores the one it says (fix card)
Fix: a backup made or a profile deleted with the window open made a line restore its neighbor
Found by: release review of v2.1.77, 2026-12-27 (B237); in v2.1.76 too
Code: Profiles/Backups.lua: Restore, Row, Fill, Profiles, Themes
Clients: both
Base: 1c419994

## Before / after
- Before: each line kept its place in the list, which moves as one is added or taken away.
- After: a line looks for its own backup as it's clicked; if it's gone, nothing happens.

## Who relies on the old behavior
- Players: none; a restore only ever adds a profile or theme.
- Other features: ns.RestoreBackup and the other three still take a place in the list.
- Other addons: none.
- Tests that encode it: none (backupswindow.lua as before).

## States (the matrix)
A profile's or a theme's, a backup or a deleted one, and what happened since the window was drawn: nothing, one more above it, or itself gone. (A deleted one gone was the last here: none, before and after.)
Test: Tools/offline/backupsplacematrix.lua forever
Test: Tools/offline/backupsplacematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| backups-place | since=one-above | restored A | restored B |
| backups-place | since=gone line=backup | restored C | restored none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a look through at most a few dozen lines, per click.
