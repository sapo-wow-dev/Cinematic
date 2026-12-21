# Click-through nameplates (/cine debug plateclick)

A player's wish (2026-12-20): hidden plates get in the way of clicking the
auction house in a city. Faded UI frames already take no clicks
(Frames.lua ns.UpdateEntryClicks); faded plates do.

Game API (Forever): FrameAPINamePlate SetHitTestPoints / ClearAllHitTestPoints /
GetHitTestPoints / CanChangeHitTestPoints (blocked for tainted code in combat).
Blizzard_NamePlateUnitFrame.lua:589 UpdateHitTestArea clears them for a plate
shown as its name alone, else sets them from the bar and name.

## Questions
- Q1 can an addon clear a plate's hit points out of combat
- Q2 does the game put them back by itself (how often it calls UpdateHitTestArea)
- Q3 does a cleared plate stop taking the mouse (mouseover) with the mob there
- Q4 are friendly city plates already name-only with no hit area

## Runs
- qbea9 (run 1, 2026-12-20, Forever 71542, Stormwind): steps api, clear, mouse.
  Q1 yes (ClearAllHitTestPoints ran, no error, no BLOCKED). Q3 yes: the mouse
  held on a plate read its unit 15/15, cleared 1/15 (the first 0.1 s), then
  0/15, falling through to another unit. GetHitTestPoints errors for an addon
  ("restricted regions"), so step clear skipped and nothing was put back.
  Q4: the two plates there were not name-only. Game called UpdateHitTestArea 0
  times in 3 s. Retail untested.
- run 2 (queued 2026-12-20): step mouse only. Q5 does the game's own
  UpdateHitTestArea, called by the addon, give the hit area back.

- Built 2026-12-20 (Plates/PlateClicks.lua; offline
  Tools/offline/plateclicks.lua, 26 checks pass). q55de dropped unrun: the next
  run proves the give-back and the fades together.

- qa8d7 (run 2, Tanaris): inconclusive, the test's fault. CineMode came back
  0.2 s into the fade (cause not logged); the walking mob left the mouse. Seen:
  a cleared plate later read its unit again (give-back), 0 errors, 0 blocked.
  Run 3 queued: standing NPC, logs why CineMode leaves.

- qe0fa (run 3, standing NPC): hidden PASSES: unit not found 10/10, bar through,
  CineMode held, 0 errors. Fade in: given back at 0.2 s, mouseover patchy
  till 1 s (Shoulder Cam moving the plate, test_cameraOverShoulder in the log).
  Turned round: the plate was removed (no UnitFrame), so the old plate stayed
  "cleared". Fight: 2 cleared, removed plates kept on our list: fixed (dropped
  at removal; the game sets the hit area for each new unit).

## Reevaluation before run 4
- Broke: that the plate stays under the mouse while CineMode toggles (Shoulder
  Cam moves the camera), and that a plate object outlives a CineMode toggle.
- Unknown: whether hidden "not found" was the clearing or the camera (control:
  give back by hand while hidden); whether every plate is given back in a
  fight with removed plates dropped.
- Covers: Shoulder Cam off; step fade has the control, then fade in and the
  reversal judged on the cleared flag; step fight counts cleared plates. Not
  covered: retail, a plate added during a fight.

- q6376 (run 4): the unit moved and the mouse finds its body too; the control
  was undone at once by the module's next update. Mouse measure dropped: an
  empty GetHitTestPoints = cleared, "restricted" = has a hit area (qbea9).
  Q3 stands from qbea9 (15/15 as made, 0/15 cleared, no camera move). Run 5 is
  hands off but for one attack.

- q36c9 (run 5, Riverglades): the read works (shown plate: has a hit area;
  0.5 s into a fade out: none; 0.3 s into the fade back: has one). Q5 yes, 0
  errors. Nothing stayed hidden there (CineMode keeps that plate up), so the
  fight started with nothing cleared. Run 6: fight step only, waits for a
  cleared plate first.

- q9adb (run 6, fight step): 4/4, 0 errors, 0 blocked. A cleared plate had its
  hit area back in the fight (Q6 yes). Not seen in game: a hidden plate cleared
  again after the fight (the mob was gone, nothing hidden then; offline only).
  Also untested: retail, a plate added during a fight.

## Replan (2026-12-20)
B93 lesson: the UI click-through was checked hidden and shown, not while
fading. Every state below gets a check, mid-fade ones included.

Decided (user, 2026-12-20): automatic, no setting. Nobody clicks a plate they
can't see on purpose.

Decision point: Effects.lua SetPlateAlphas / LetGoOfPlate (whole alpha x
body/name/mark). One "clicks off" flag a plate, calls only when it flips.

| State | Clicks | Bug it stops |
|---|---|---|
| hidden | through | the wish |
| fading out to hidden | through | blocks while nearly gone |
| fading in, from the first step | plate's | B93 again |
| fade reversed half way | follows direction | stuck either way |
| resting partly faded (opacity) | plate's | visible but dead |
| falling to a faint floor, then still | plate's | stuck through: needs the target, not only old/new alpha |
| name alone shown | plate's | visible name not clickable |
| name faded by distance / walls (sight) with no body | through | invisible blocker |
| raid / quest mark alone shown | plate's | visible mark dead |
| your target, Heal Vision held, Peek | plate's | |
| Mouseover row on | plate's | hover over the plate area would never fire |
| combat start (PLAYER_REGEN_DISABLED) | all given back | enemy bars unclickable all fight |
| in combat | never touched, new plates included | can't be given back |
| combat end | cleared again by state | stays blocking |
| plate removed / reused | flag reset, game's area | next unit dead |
| game calls UpdateHitTestArea (setup, CVar, name-only) | cleared again (hook) | blocks again |
| CineMode off, Nameplates page off, leaving the world | all given back | |
| another nameplate addon owns plates | never touched | |
| client without the API | off | errors |

Unverified: the give-back (run 2); SetAllHitTestPoints; anything on retail; a
tainted give-back causing BLOCKED in a later fight.

Tests, in order:
1. Offline check beside Tools/offline/clickthrough.lua: every row above as a
   step sequence, mid-fade and reversal included.
2. One game run, mouse held on one plate: sample mouseover every 0.1 s through
   CineMode fade out, fade in, and a reversal; same run, a faded action bar's
   IsMouseClickEnabled through its fade (the UI side, in game).
3. One short fight: given back at the start, 0 BLOCKED, cleared after.

Cost: one flag compare per plate alpha update; no allocations; a game call only
when a plate flips.
