# Shoulder Cam: Frames follow you without its ~7 KB of garbage a frame (fix card)
Fix: the follower read frames' points into new tables every frame (Mover's check, and a riding frame forgotten and found again every frame): 273-692 KB/s of garbage
Found by: /perf 2026-11-30, from the new "Shoulder Cam follower" timer (11:02 deep and 11:26 normal recordings, Forever)
Code: Camera/ShoulderCam.lua: HasPoints (new), ReadPoints (fills a given table), Mover, Place, the follower loop; Dev/PerfTest.lua: step shoulderfollow
Clients: both
Base: HEAD

## Before / after
- Before: every frame, with Frames follow you on (every follow group is on by default) and no camera running too:
  Mover read a whole points table just to ask "has points?" for each frame riding on another; a frame riding on another
  (the off-hand swing timer under the main hand) was forgotten at each frame's end and read afresh into a new entry;
  a frame the game moved got a new entry; each placement made a table and read back into another. ~7.3 KB a frame:
  273 KB/s (11:26 normal run, 72% of the addon's garbage), 692 KB/s (11:02 deep run).
- After: HasPoints answers without a table; a riding frame's entry is kept while it's home (PutBack lets it go when no
  longer picked, or all stop); a moved frame's points are read into its entry's own tables; placement reads back into
  its last read-back. Every frame lands where it did: no garbage in any settled state offline.

## Who relies on the old behavior
- Players: where the frames go (unchanged: every cell's placement equals the old code's), when they go back (unpicked,
  Frames follow you off: unchanged cells).
- `followed` now also holds riding frames at home while picked: its readers are the follower itself, PutBack, the
  cast bar lookup (cast bars, movers) and UpdateFollow (shows the follower while any is held; PutBack() at the stop
  still empties it first).
- Tests: the 17 offline Shoulder Cam / PRD / follow tests PASS; perftest.lua PASS (the new step skips offline).

## States (the matrix)
The game leaves the frames still or moves one every frame; camera behind you or over your shoulder; height 0 or 20;
then nothing, the swing timers unpicked, or Frames follow you off.
Test: Tools/offline/shoulderfollowmatrix.lua forever
Test: Tools/offline/shoulderfollowmatrix.lua retail

## Meant to change
Only the garbage figure: old 812-1844 KB per 1000 ticks, now none; every placement the same.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| shoulder-follow | game=still | * | * |
| shoulder-follow | game=moving | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: placement pinned equal to the old code in 24 states. A frame riding on another now stays in `followed` while
picked and home (nothing to put back); if the game re-anchors it elsewhere, StillAt sees it and it's read afresh as
before. Not proven offline: the real frames' anchors in game; `/cine debug perf` step shoulderfollow (KB a call), and
the next recording's "Shoulder Cam follower" row.
