# Frames kept up by a state of their own: up and gone at once (fix card)
Fix: the stopwatch and Whisper Messenger's icon came up, or went, 2 to 5 s late in CineMode: the pass their change woke walked only some frames, not them.
Found by: audit 2026-12-28 (Frames.lua)
Code: Frames.lua: tickTables.WalkAlways
Clients: both
Base: 21a3f6f1

## Before / after
- Before: with its row faded, a stopwatch started from a macro, or Whisper Messenger's window closed, showed (or hid) its frame at the next whole walk.
- After: on the pass the change wakes, then the usual fade.

## Who relies on the old behavior
- Players: nobody; nothing saved.
- Other features: the frames with a keep-up: StopwatchFrame (GameTimers.lua), WhisperMessengerToggleIcon (Support/WhisperMessenger.lua), CinematicMinimapButton (Support/EllesmereUI.lua). Minimap was always walked.
- Tests: Tools/tests/gametimers.md notes "a faded stopwatch takes ~3 to 4 s to appear after Play (cause not found)": likely this.

## States (the matrix)
a keep-up or none, its state on or off, the last whole walk just before or long ago, CineMode on or off, the row never or Always.
Test: Tools/offline/keepupwalkmatrix.lua forever
Test: Tools/offline/keepupwalkmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| keepup-walk | kind=keepup change=on whole=justbefore cine=on row=never | down>down | down>up |
| keepup-walk | kind=keepup change=off whole=justbefore cine=on row=never | up>up | up>down |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: at most three frames walked on every pass, one table read a named frame on a partial one. Not proven offline: the stopwatch's time to appear in game.
