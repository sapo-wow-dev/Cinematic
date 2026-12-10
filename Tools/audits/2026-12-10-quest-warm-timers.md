# Minimap sweep: the quest widths' build ahead keeps one timer (fix card)
Fix: while the quest widths were built ahead a few texts a frame, each step left a 1 s timer behind, each starting a step chain of its own; on a big log or a low frame rate the rest was measured in one frame (a hitch) with dozens of idle timers on top
Found by: checkup 2026-12-10 (UI/NodeSweep.lua:2700, from 8b6c0747)
Code: UI/NodeSweep.lua: WarmStep (with WarmQuestWidths, cursor.QuestWidths)
Clients: both
Base: 6d6e00ae

## Before / after
- Before: a 60-text quest log built ahead with up to 20 timers waiting at once; each 1 s later started another chain measuring 3 texts a frame, so several chains measured in the same frame.
- After: one timer at a time; the same texts measured, once each, 3 a frame.

## Who relies on the old behavior
(`python -I Tools/audit.py refs WarmStep WarmQuestWidths warmPending`.)
- Players: none saved.
- Other features: the sweep's quest dots only (cursor.QuestDot); the list ends the same.
- Other addons: none.
- Tests that encode it: Tools/offline/questwarmmatrix.lua and dotquest.lua count texts measured, unchanged.

## States (the matrix)
A small log or a big one x a dot's ask or the log changing; the sweep on (off builds nothing: questwarmmatrix).
Test: Tools/offline/questwarmtimersmatrix.lua forever
Test: Tools/offline/questwarmtimersmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quest-warm-timers | log=few then=ask | 8 measured, at most 2 waiting, 0 left | 8 measured, at most 1 waiting, 0 left |
| quest-warm-timers | log=few then=event | 8 measured, at most 3 waiting, 0 left | 8 measured, at most 1 waiting, 0 left |
| quest-warm-timers | log=many then=ask | 60 measured, at most 19 waiting, 0 left | 60 measured, at most 1 waiting, 0 left |
| quest-warm-timers | log=many then=event | 60 measured, at most 20 waiting, 0 left | 60 measured, at most 1 waiting, 0 left |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only the pending mark's timing changes; the texts measured and the list built are the same (questwarmmatrix, dotquest unchanged). Cost: fewer timers, no new work. Not proven in game (the stand-in's timers).
