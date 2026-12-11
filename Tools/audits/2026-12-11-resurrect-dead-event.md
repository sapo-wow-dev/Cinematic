# Frames: PLAYER_DEAD counts as a death without reading the dead state (fix card)
Fix: 492e605c set "died" at PLAYER_DEAD only if UnitIsDeadOrGhost read true: a secret or lagging read left the Calm Timer shut after the resurrect
Found by: checkup 2026-12-11 (landed after the read point)
Code: Frames.lua: the resurrect watcher's OnEvent
Clients: both
Base: c3a12ff4

## Before / after
- Before: if the game's dead read was secret (ns.Flag reads a secret as false) or still said alive at PLAYER_DEAD, coming back to life opened no Calm Timer: the PRD's In Calm Timer rows stayed hidden while health and power came back.
- After: PLAYER_DEAD always counts; coming back opens "resurrect" as before 492e605c. PLAYER_ENTERING_WORLD still reads the state (a login while dead), and the login's PLAYER_ALIVE while alive still opens nothing.

## Who relies on the old behavior
- Players: 492e605c is unreleased.
- Other features: ns.AfterFightCause ("resurrect"), the Frames pass's after-fight window, the PRD's In Calm Timer rows.
- Other addons: none.
- Tests that encode it: Tools/offline/loginresurrect.lua (another session's, uncommitted): a login opens nothing, a death and coming back opens "resurrect": both kept.

## States (the matrix)
The dead read at PLAYER_DEAD (dead, alive, secret), how you come back (PLAYER_ALIVE, PLAYER_UNGHOST); client.
Test: Tools/offline/resurrectdeadmatrix.lua forever
Test: Tools/offline/resurrectdeadmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| resurrect-dead | read=alive | shut | resurrect |
| resurrect-dead | read=secret | shut | resurrect |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one event, no read. Not proven offline: whether the game's own read is ever secret or late at PLAYER_DEAD (not known); the fix doesn't depend on it.
