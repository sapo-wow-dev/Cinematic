# Follow Turns: its own tab on the Camera Controls page

Mock: `Tools/follow-turns-menu-mock.html` (the build differs: see "Differences"). Status: built, not run in game.

## What it is

- The Auto-run Cam and the RP Walk Cam follow your key turns: the view holds its
  direction while you turn, then glides round behind your new facing.
  Two places run it: `UpdateTurnFollow` (Camera.lua) and the built-in cameras'
  Follow step (CameraScripts.lua `MovingCamera`, `STEP.follow`).
- Before: no menu row. `runSwingBehind` / `walkSwingBehind` and
  `runGlideDelay` / `walkGlideDelay` were set on the cameras' script pages.

## Built (Camera/FollowTurns.lua, in both TOCs)

A fifth tab on Controls: **Follow** (title "Follow Turns"), after Wheel.

| Row | Control | Saved as | Default |
|---|---|---|---|
| Tab switch | On / Off | `tabOn:Shoulder Cam/page:followturns` | on (= today) |
| Show in | the standard row; rule starts `cam_run or cam_walk`; Always; Edit | row `camera:followturns`, Always `followTurnAlways` | rule above |
| Wait | slider -5..+5, 1.25x a step | `followTurnWait` | 0 (each camera's own delay) |
| Speed | slider -5..+5, 1.25x a step | `followTurnSpeed` | 0 |
| Quicker while steering a lot | check | `followTurnSteer` | on |
| Key: On and off | binding `CINEMATIC_FOLLOWTURNS`, also on the Keybinds page | game bindings | not bound |

- Gates: the tab switch (and the Controls page's), then the Show in row
  (`ns.FollowTurnsOn`, row read at most 4 times a second). The old
  `runSwingBehind` / `walkSwingBehind` still gate it too (no value moves, so no
  migration; a player's own off there stays off).
- Wait and Speed scale each camera's own numbers (auto-run quick, RP walk
  gentle); 0 changes nothing.
- A copy of the built-in script with your own numbers has its own id: it
  follows as you set it, not by the tab.
- The key flips the tab's switch and prints "Follow Turns on / off" in chat, as
  the Shoulder Cam's key does.

## Differences from the mock

- Wait is steps (Default, +1, -1...), not seconds: one slider for two cameras
  with different delays.
- "Quicker after a big turn" left out (RP walk has it off today, auto-run on).
- No preview picture yet.
- Show in is the standard row (Always, Fights/Places, Edit for the CQL rule).

## Checks done

- `Tools/offline/followturns.lua` (forever, retail): all pass.
- luacheck clean; `check-toc`; `lazyaudit --write` (it also added `mouseLookMark`,
  already missing from the list); `rulewalk`; Menu Lab forever + retail
  (0 new findings); neighbors mouselook, headsway, controlsmove, drunkcam.
- `upgrade-check`: passes with two NEW ON lines declared in
  `Tools/upgrade-declared.txt` (the user's OK, 2026-12-23): the new switch and
  tick are on, which is what the cameras did before.

## Open

- In-game run: the tab opens and looks right, the Show in row edits, the key
  flips it, the glide at both ends of Wait and Speed.
- Simulations of the glide (smooth, no overshoot, settles): next.

## Performance

- `ns.FollowTurnsOn` runs only while a travel camera follows a turn; the row
  is asked at most 4 times a second (rules aren't cheap). The factors are two
  powers a tick, no tables or strings. The tab is built once with the page.

## Simulations (plan, nothing run)

Tools: Tools/camera-sim (the real Camera.lua / CameraScripts.lua on a stand-in
game: a player with a facing, TurnLeft/Right commands, a camera moved only by
the commands sent). It checks no whip, nothing left turning, settings put back.
New scenario file, same world, measuring the glide itself:

- Cases: Auto-run Cam and RP Walk Cam; a small turn (10 deg), a corner (90),
  a U-turn (180), a quick weave (steering); Wait and Speed at -5, 0, +5; the
  tab off; the Show in rule false (e.g. `not combat` while in a fight).
- Per case, every frame: view offset from behind you, its speed and
  acceleration. Measures: held through the turn (offset follows the turn, within
  a degree), the wait before gliding (= the camera's delay x 1.25^Wait),
  overshoot past behind you (must be 0), peak speed (<= top x 1.25^Speed),
  peak acceleration (no jerk: speed changes eased), time to settle within
  0.5 deg, and nothing still moving after.
- Passing lines: no overshoot, no speed reversal mid-glide, settle time
  monotonic in Speed, delay monotonic in Wait, tab off or rule false: zero
  turning commands from us.
- Both the camera tick path and the script path (they run apart).
- First: read what world.lua does with a turn key (it moves `me.facing`; check
  it also feeds the camera) before writing the scenarios.

## Next: the two "Quicker" settings as switches (plan, nothing built)

Mock updated (`Tools/follow-turns-menu-mock.html`): both rows end in the addon's
switch (`ns.MakeSwitchLook`, 36 x 18, as Craft Vision's rows), not a checkbox.
The build's "Quicker while steering a lot" is a checkbox today; it becomes a switch too.

| Row | Saved as | Default | What it does |
|---|---|---|---|
| Quicker after a big turn | `followTurnCorners` | on | the bigger the turn, the quicker the glide round (Auto-run Cam does this today: corners "yes"; Camera.lua `sizeBoost`) |
| Quicker while steering a lot | `followTurnSteer` | on (as built) | several turns in a few seconds: glides back sooner and 1.5x quicker |

Both grey out with the tab's switch, like Wait and Speed.

### The one question: RP Walk Cam and big turns

RP Walk Cam has corners OFF today (gentle on purpose); Auto-run Cam has them on.
One switch for both cameras needs a choice:

- **A (recommended): the switch is for the Auto-run Cam's corners only**, RP Walk
  keeps its one gentle pace. Nothing changes for anyone; no new declared line.
  Cost: the switch does nothing for RP Walk (tip says "Auto-run Cam").
- **B: the switch drives both.** On = RP Walk gains the big-turn boost too (a
  visible change for existing RP walkers; needs a NEW-behavior line in
  `upgrade-declared.txt` and your OK).
- **C: no stored value for RP Walk**: a second switch only RP Walk uses. More
  controls; against "think apple".

### Build (A)

1. `FollowTurns.lua`: a `SwitchRow` helper (label left, switch right, greyed by
   `On`), used for both rows; `ns.FollowTurnsCorners()` (on unless `followTurnCorners == false`);
   defaults `followTurnCorners = true`; both added to `LazyPageDefaults.lua` (lazyaudit `--write`).
2. `Camera.lua` `UpdateTurnFollow`: `if T and T.sizeBoost and (not ns.FollowTurnsCorners or ns.FollowTurnsCorners())`.
3. `CameraScripts.lua` `MovingCamera`: for the run camera, `corners = (glide.corners == "yes" and corners switch on) and "yes" or "no"`;
   the walk camera unchanged.
4. Upgrade check: new ON default, same behavior as today: one NEW ON line to declare (needs your OK).
5. Tests: `followturns.lua` (default, switch off turns corners off for run, walk unaffected);
   camera-sim: `follow run corner 90` with the switch off must glide at a flat pace
   (peak <= top, no boost), walk unchanged; the 28 glide scenarios stay green.
6. Checks: luacheck, check-toc, lazyaudit, rulewalk, Menu Lab forever + retail, upgrade-check, camera-sim both clients.

Performance: one saved-value read per frame, only while a glide runs; no tables or strings.
