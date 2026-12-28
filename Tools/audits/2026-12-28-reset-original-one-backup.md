# Reset > Original: the save it lets go, with 1 backup kept (fix card)
Fix: with Backups set to keep 1, Reset > Original lost your last save for good
Found by: release review of v2.1.78 (B258), 2026-12-28
Code: Profiles/Backups.lua: ns.BackupProfile, TrimAll; Profiles/Profiles.lua: ns.ResetProfile
Clients: both
Base: a10b62b3

## Before / after
- Before: two copies were made, the save let go and what was on just before; with 1 kept the second pushed the first out.
- After: both stay till the next backup of that profile, then 1 again.

## Who relies on the old behavior
- Players: with 1 kept, two lines are listed after such a Reset.
- Other features: the Backups window lists what's there. The mark (pair) is one more field on that backup; an older version ignores it.
- Other addons: none.
- Tests that encode it: none (resetoriginal, backupswindow, backupsplacematrix run as before).

## States (the matrix)
How many are kept, which Reset, changed since the save or not, what comes after.
Test: Tools/offline/resetbackupsmatrix.lua forever
Test: Tools/offline/resetbackupsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| reset-backups | kept=1 to=original since=changed then=nothing | now | now save |
| reset-backups | kept=1 to=original since=changed then=login | now | now save |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one backup more, only after that Reset with 1 kept.
