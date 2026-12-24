# Follow Turns anywhere: plan

Mock: `Tools/follow-turns-anywhere-mock.html` (open it, click the pickers).
Status: plan only, nothing built. The user, 2026-12-23: "the idea was to allow
this anywhere ... a show in for each tab ... update the look too, think apple."

## DECISION (the user, 2026-12-23, latest: this one wins)

"Keep them as they are in the Auto-run Cam and the RP Walk Cam; add this as a
standalone feature; decoupling them is too confusing." And: the Follow tab is
just one tab.

- Auto-run Cam and RP Walk Cam keep their own Follow your turns, settings and
  Show in, where they were (the cameras' pages). Nothing migrates; existing
  players see no change.
- The Follow tab on Controls is only the standalone feature: its switch, one
  Show in row (off to start: Always unticked, no rule), one Glide back set
  (Wait, Speed, the two switches), the preview with its chip. No inner tabs.
  The Auto-run and RP Walk glide sets built on it earlier today come off it.
- While the Auto-run Cam or the RP Walk Cam is in charge, the standalone stays
  out (the chip says "Auto-run Cam in charge"); otherwise it follows where its
  Show in row says.
- Mock: `Tools/follow-turns-anywhere-mock.html` (the standalone only).
- To check first in code: that the director can start a follow-only built-in
  script, and what to do with the Speed / corners / steer settings added today
  for the two cameras (keep on the camera pages, or drop).

## Merged version, SUPERSEDED (the user, 2026-12-23: "draw merged"; the mock shows this one)

This replaces the three-segment menu below. The two cameras differ only in
starting numbers (Auto-run: wait 0.5 s, firm, top 70, corners on; RP Walk: wait
1.5 s, soft, top 40, corners off), and each camera already has its own Show in
on the Cameras page. So:

- **One Show in row** ("Follow Turns"): its rule starts `cam_run or cam_walk`
  (what it does today). Tick **Always**, or edit the rule, and it follows
  anywhere. That is what "anywhere" is: the same row, widened.
- **One Glide back set**: Wait and Speed as steps (Sooner/Later,
  Slower/Faster, 0 = Default), the two switches. Each camera keeps its own
  starting numbers behind Default (Auto-run quick and corner-boosted, RP Walk
  slow); anywhere with neither camera uses a middle set (wait 1.0 s, softness
  1.3, top 55).
- The preview's chip says what is driving ("Following · Auto-run / RP Walk /
  anywhere", "Idle", "Off"), and a try-it picker shows each case.
- Costs of merging: Wait becomes steps, no longer seconds; a player's own
  `runGlideDelay` / `walkGlideDelay` stay as each camera's Default (no value
  moves), the slider adds steps on top. The old per-camera Speed and switch
  values are migrated to the one set only where both cameras agree; where they
  differ they stay in force as that camera's Default (`upgrade-check.py` must
  pass; existing players see no change).

(What follows was the three-segment draft; the engine, gates, performance and
test sections still hold, with "Anywhere" meaning the one row ticked Always.)

## The gap today

Follow Turns runs only while the Auto-run Cam or the RP Walk Cam plays
(`UpdateTurnFollow` in Camera.lua, and the Follow step of the built-in
cameras' scripts, CameraScripts.lua `STEP.follow`). Standing, walking by hand,
mounted, in a town: nothing follows a turn, whatever the Show in row says,
because no travel camera is running. (Run q6a70 also showed the two cameras
play as scripts, so the live engine is the script follower.)

## What the player gets

- Follow tab, three folder-less segments under the preview: **Auto-run**,
  **RP Walk**, **Anywhere**. Each has its own **Show in** row (Always, Combat,
  Location, the pencil) and its own Glide back set (Wait, Speed, the two
  switches). Row names are the grid's: Auto-run Cam, RP Walk Cam, Anywhere.
- One of them drives at a time, the most specific first: Auto-run, then RP
  Walk, then Anywhere. Anywhere is "every other moment its row allows"
  (standing, on foot, mounted, in a vehicle...). A green dot on the segment
  that is driving now, and the same words in the preview's chip: the page
  answers "why isn't it working" without a log.
- The preview comes back (top-down, the real glide numbers of the segment
  shown), with an "On foot / Auto-run / RP Walk" picker to see which segment
  would drive. No sentences on the page: tips on hover.
- The master switch stays the tab's switch. No key (the user, 2026-12-23).

## Look (think Apple)

- One rounded surface per group, hairline dividers, no boxes inside boxes:
  preview stage, a segmented picker, three small inset cards (Show in, Glide back).
- Gold only for the thing you can act on and for values; green only for
  "running now"; Show in columns keep their colors (Combat red, Location blue).
- All drawable in the game: `ns.RoundBox` on the three cards and the stage (not
  per row), the house switch and sliders, the grid's own Show in row
  (`ns.ShowTable`). The segmented picker is `ns.PageTabsBelow` re-skinned as
  one track with a moving thumb (one texture). The preview: a circle, a line,
  two dots and an arrow, a handful of textures moved from one OnUpdate that
  exists only while the page is open.
- Differences from the mock to expect in the build: the blurred chip, the glow
  on the green dot, the soft inner shadow on the selected segment.

## How it works anywhere

1. **One engine.** Today there are three copies of the glide (Camera.lua's
   orbit one, the script follower, the corners/steer numbers in both).
   Anywhere must not be a fourth: it plays the script follower as a built-in
   script with only a `follow` step (id `anywhere`), started by the camera
   director when nothing else owns the view and the Anywhere row says yes. It
   gets the script machinery for free: `ClaimCamera`, pausing on your camera
   input, stopping in a fight, putting your settings back. **To verify first**
   (offline, `Tools/camera-sim`): that the Director can start a script with no
   sway or zoom, that it yields to Shoulder Cam, quest, Chat Cam, flight, and
   that it leaves your own zoom and tilt alone.
2. **Waking.** The orbit sleeps when nothing moves; a turn key already wakes
   it (`ns.WakeOrbit`, `turnKeys`). With the Anywhere row on, a turn key
   starts the script; when the view is back behind you and no key is down, the
   script ends and the orbit can sleep again.
3. **Gates.** `ns.FollowTurnsOn(cam)` gets `cam == "any"`: the tab switch, the
   Controls page, then that segment's row (read at most 4 times a second, only
   while a turn is happening). `runSwingBehind` / `walkSwingBehind` keep gating
   the two old ones (a player's own off stays off).
4. **Not when the game already turns you with the mouse**: mouse on the
   camera, mouselook, mouse steering: as today.

## Settings and existing players

| Key | Meaning | Default |
|---|---|---|
| `camera:followturns` (row) | split into `camera:followturns:run`, `:walk`, `:any` | run and walk = the old row's rule (`cam_run` / `cam_walk` halves) |
| `followTurnAlways` | the old Always | copied to the run and walk Always, new `followAnyAlways` = **off** |
| `followAnySpeed`, `followAnyCorners`, `followAnySteer`, `anyGlideDelay` | Anywhere's glide set | 0, off, on, 1.0 sec |
| `tabOn:Shoulder Cam/followtabs:any` | its segment's switch | on |

- Existing players see **no change**: Auto-run and RP Walk behave as before,
  Anywhere ships **off** (the row's Always unticked, rule empty), so a turn in
  town does what it did. A migration in `Migrations.lua` copies the old row
  and Always to the two new ones; `Tools/upgrade-check.py` must pass, and the
  new off defaults are declared in `Tools/upgrade-declared.txt` (with the
  user's OK).
- New installs: also off. The page is where you find it.

## Performance

- Nothing runs per frame while no turn key is down and the glide is over:
  the Anywhere script exists only from the first key down to the view being
  back. While it runs it is the script follower already used by the two
  cameras (one `GetPlayerFacing`, one move command on a change).
- The Show in row is read at most 4 times a second, only during a turn.
- The preview's OnUpdate runs only while the Follow tab is open.
- Measure: Tools/perf over a 60 s walk-and-turn with Anywhere on vs off.

## Tests

- Offline (Tools/camera-sim): the three segments' precedence, Anywhere on
  foot/mounted/standing, ends and puts back, yields to the other cameras,
  nothing left turning; Tools/offline/followturns.lua extended (gates for
  `any`, the migration).
- Page: `Tools/style-lab/build.py --menu forever` and `--menu retail`;
  `Tools/addon-kit/rulewalk.py` (three rows); `upgrade-check.py`. Compare the
  rendered page with the mock before any game run.
- Game: extend `/cine debug followturns` (Dev/FollowTurnsTest.lua): one real
  turn on foot with Anywhere on; reads the follower the same way.

## Before this: the glide itself

Run q6a70 didn't settle why the Auto-run Cam's glide did nothing for the user
(the test read the wrong state). Run 2 is queued with the script follower read
directly. Anywhere rests on that engine, so if the engine has a bug, it is
fixed first and the plan above is unchanged.

## Open

- Are three segments right (Auto-run, RP Walk, Anywhere), or should Anywhere
  split further (On foot / Mounted)? Mock and plan assume three.
- Anywhere's default Wait (1.0 sec) and Speed (-1) are guesses until it's felt.
