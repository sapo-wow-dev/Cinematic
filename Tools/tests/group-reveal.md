# Party & Raid > Show Advanced: what in your group brings the frames up

Asked by the user 2026-12-13, from Papyrus's report (party frames up for a few
seconds as a group forms: the Hover Groups' "Group joins or leaves" event).
Three ticks (you join, someone joins, someone leaves) and a time; all on and
0 by default = as before.

## Known offline
- Tools/offline/grouprevealmatrix.lua, 168 cells a client, all pass; against
  HEAD no cell with every tick on and no time set changed.
- Tools/offline/grouprevealkit.lua: the in-game steps 8 and 9 run whole on the
  stand-in; with the group counted in 4 s apart the join step FAILs, as it must.
- The page in the Menu Lab's window: no layout findings, default, none ticked,
  event unticked, page off.

## Open
- Q1: how the game counts a group in as you join: at once or in steps, and
  over how long? (Steps within 2 s of the first count as you joining.)
- Q2: the page in game: clear of overlaps, greys right?
- Q3: the real frames come up or stay hidden by each tick, the page's switch
  and the set time?
- Q4: is this what Papyrus sees? (No /cine log from them.)

Run 1: /cine debug partyflicker 7 8 9 on retail, from outside a group, joining
a follower dungeon (Q1 to Q3).

## Runs
- qe944 (retail 12.1.7, Silvermoon to Windrunner Spire, follower dungeon): 12
  PASS, 1 FAIL, 0 errors.
  - Q1: in two steps, 10 s apart: 1 member before the loading screen, 5 as it
    ended. The join step FAILed: the second was taken for someone joining (with
    You join a group unticked, the frames would have come up as you land).
    Fixed: alone as a loading screen starts (PLAYER_LEAVING_WORLD), you're
    joining till 2 s after it ends. Matrix: queued, queuedlate, first.
  - Q2: YES, no overlaps, greys right (both shots looked at).
  - Q3: YES, all 7: up 4.2 s, 10.8 s with 8 s set, hidden when unticked or the
    page is off.
  - Seen: one tile, "Ash", up in the shot of the members hidden (074909). Not
    known whose; a follower's pet (the Pets row, which the test leaves) is a guess.

Run 2: step 8 only. Q5: both steps count as you joining? Q6: whose tile is Ash,
which row's?

- qc691 (retail, the same trip): 1 PASS, 0 FAIL, 0 errors.
  - Q5: YES. 1 member, PLAYER_LEAVING_WORLD, PLAYER_ENTERING_WORLD (07:56:58), 5
    members (07:56:59), both you joining. Close to the 2 s allowed, so 5 s after a
    loading screen since (matrix: queuedlate comes 4 s after; not rerun in game).
  - Q6: partypet3, the hunter follower's pet, the Pets row (raidpets), up as
    that row is ticked for Instances by default. Not a bug; members all hidden.
- Still open: Q4; Forever not run (same code, no follower dungeons).
