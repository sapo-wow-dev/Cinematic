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

## The split: You start a group / You join a group (asked 2026-12-13)
Yours: you lead it (UnitIsGroupLeader) and it isn't a queued one
(IsInGroup(LE_PARTY_CATEGORY_INSTANCE)), asked as the group forms. While you're
alone in it, whoever comes first is still part of it forming, however long
they take (this took the place of the loading screen events). Offline:
grouprevealmatrix 352 cells a client, grouprevealkit steps 8 to 10.

- Q7: a queued dungeon: is the queued-group answer true at both steps (1 and 5)?
- Q8: you invite: are you counted in alone as the invite goes out, or only as
  it's taken? Do you read as leader by then?
- Q9: you're invited: do you read as not leader at that first event?

Run 3: step 8 on retail (Q7). Run 4: step 10, a second player (Q8, Q9).

## Reevaluation before run 4
- Broke: that everyone in a group is counted in at once (qe944), and that one tick
  for starting and joining was enough: the split was asked for after run 2.
- Known: a queued dungeon counts you in alone, then the rest after the loading
  screen (qe944, qc691); the ticks, the page's switch and the set time work on
  the real frames (qe944); the page's layout (qe944, its fourth tick in q93f6).
- Unknown: do you read as leader at the first event after your own invite is
  taken? Are you counted in alone while it's pending? Do you read as not leader
  at the first event after taking someone's invite? Does a queued dungeon read
  as a queued group at both steps (q93f6 answers that one)?
- Covers: step 10 answers the first three in one run, its two halves; every
  GROUP_FORMED, GROUP_JOINED and PARTY_LEADER_CHANGED is logged with who leads,
  so if the leader comes late the log says which event to go by instead. It's
  the one thing that needs a second player. Raids and battlegrounds aren't covered.

### Runs of the split
- q93f6 (retail, follower dungeon): 6 PASS, 0 FAIL, 0 errors. Q7: YES, a queued
  group at both steps, and you lead it at both: without that check it would have
  counted as yours. The page with four ticks: clear, greys right (shots looked at).
- qfa67 (retail): skipped, no second player. An invite that wasn't taken still
  answered Q8: counted in alone as it goes out, leading, not a queued group
  (You start a group); 1 s later back to 0, taken for someone leaving. Fixed: in
  a group of one an invite going out, or declined, brings nothing up (matrix:
  invite, declined; not rerun in game).
- Open: Q9, being invited (no second player). You read as not leading with no
  group (qfa67), and a group of someone else's shouldn't change that.
- Open: the pet tile. Up 8 to 10 s after landing in qe944 and qc691, hidden in
  q93f6. The saved setting had the Pets row unticked for Instances at 08:09, so
  "ticked by default" (Run 2's note) doesn't hold up. Cause not known.
