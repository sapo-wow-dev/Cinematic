# Follow Turns: the view comes back only after a turn key (plan)

Status: BUILT 2026-12-28, after v2.1.79 (the user: "build"), committed; in game run q9807 passed (forever, on foot, forward on UP). No separate matrix: the
simulator's 20 "keys:" scenes ran on the old code and the new instead.

## The wish

The user, Forever, 2026-12-28: "sometimes i like to use the mouse to turn and sometimes i use this [...] i will turn with
the mouse and the walk forward with the mouse and it will realign my camera. Could we add a setting to only work with
keyboard input? on by default?"

Their keys: forward is mouse button 5, back is button 4. Follow while moving on, Camera Following Style on Never adjust
camera, Camera comes back on When you stop.

## The cause (from the code and their save; not reproduced in game)

Not the turn key's glide (CameraFollower.lua) but Follow while moving (Camera.lua, READY): the game's follow is held on
(cameraSmoothStyle 1) while you stand, so a view dragged with the left button is swung behind you from the first step.
Nothing asks whether a key or the mouse moved the view. followMoveHold covers only a drag in mid run, and only till the stop.

## What it does

A third pick on Controls > Follow Turns > Camera comes back, the default:

| Pick | A view you dragged comes back |
|------|-------------------------------|
| Right away | as you let go in mid run, or with your first step |
| When you stop | on the run after the stop (today's default) |
| **When you turn** (new) | on the first run you start after a turn by key; till then it stays, for any number of runs |

- It doesn't matter how you walk off: button 5, W, auto-run by hand.
- A turn key in mid run: its turn is glided as today; the rest comes round on the next run (the game decides at the first
  step: rule forever.camera.follow-decided-at-start).
- Steering with the right button: as today, it leaves the view behind you.
- Follow Turns' own glide, Smoothness, Show in: untouched.

Draft tip: "The view stays where you put it until you turn with a key, then swings back behind you as you set off."

## Existing players

- New setting `followMoveKeys = true`, read only while followMoveHold is on. Right away stays followMoveHold = false and
  wins, so a player who picked it keeps it: no migration, no old value rewritten.
- Everyone on When you stop goes to When you turn. It can't be told apart from a pick: the default is saved as true too.
- TO CONFIRM before building: that change for existing players. Proposed with the plan on 2026-12-28; the user said to make
  the plan, not a yes to this point by name. If no: a step in Migrations.lua saves followMoveKeys = false for old installs.
- `Tools/upgrade-declared.txt`: a `NEW ON followMoveKeys` line, beside followMoveHold's (needs the user's OK).

## Build

1. `Camera/FollowTurns.lua`
   - The default and its comment.
   - The picks get `get` / `set` of their own over the two keys: "now" = hold false; "stop" = hold true, keys false;
     "turn" = both true. `kit.RecordKey(host, "followMoveKeys")` for Reset page and search.
   - Check three picks fit the line in every language (Menu Lab). Too wide: shorter words, asked of the user.
2. `LazyPageDefaults.lua`: followMoveKeys beside followMoveHold, in both lists (made by a tool: rerun it, don't type it in).
3. `Camera/Camera.lua`, the Follow while moving block (`m`)
   - `m.byMouse`: the view was last moved by a drag, no turn key since.
     - Set: the left button let go after CAMERA_CLICK_SECS or longer, standing or running, and in m.HoldNow / m.Hold.
     - Cleared: a turn key down; ns.MoveFollowSteered; a loading screen.
   - `m.Rest()` replaces the three `m.Style("1")` calls (started, stopped, the check's safety net): "0" while byMouse and the
     pick is When you turn, else "1". Called as byMouse changes while you stand, so the style is right before the first step.
   - The turn key's hook calls it BEFORE ns.FollowTurnsKey: MoveFollowKeepsReady must find the follow ready.
   - PLAYER_STARTED_MOVING: swingEnds, quietUntil and FollowTurnsHandOver only when m.swings. Without that every turn key in
     the first 2.5 s of a run goes 1:1 with you, waiting for a swing that never comes.
   - MoveFollowCheck: its "held, not moving" net must not undo a hold that is meant.
   - The pick changed on the page: m.Rest() at once.
   - Mind the file's 200 locals: all of it stays on `m`.
4. `Changelog.lua`: by the whats-new skill, at the commit. No locale edits till that release.

Cost: nothing by the frame. A compare or two per mouse press, turn key and walk start; the setting is written only as the
state flips (a drag, then a turn key), never by a click. No garbage but a log line.

## To watch

- A flick shorter than a click (0.25 s) turns the view but isn't counted as a drag, so it would still swing back. The
  simulator has the scene for mid run ("a flick shorter than a click"); add one standing. Counting every left click instead
  would cost: drag, turn key, click a mob, run = the view stays off. Decide on what the scene shows.
- The view moved by camera keys or a gamepad's stick: byMouse isn't set, so it comes back as today. Meant ("only the mouse").
- Mouse Look and both buttons held to run: end behind you, as today.
- Auto-run and RP Walk Cams: READY is let go while they have the view; the state must outlive that.
- A turn of ours left in the view (f.sent) with no swing coming: stays till a swing or steering (Steer) takes it back.

## Tests

1. Simulator (`Tools/camera-sim/sim.lua`), both clients, "keys:" scenes. Each must fail on the old code or be a "same as
   before" scene that passes on both:
   - drag standing, run: stays; three runs in a row: stays
   - drag standing, a turn key, run: comes round in 2.7 s
   - drag in mid run, stop, run: stays; then a turn key, run: comes round
   - turn key in mid run after a drag: glided at once (not 1:1), the rest on the next run
   - turn key, then a drag, run: stays
   - drag, right button steering, run: behind you
   - a click standing, then run: nothing written, nothing moves
   - set off with the left button still down; a flick standing; a fight in the middle; Follow Turns off and on; a loading screen
   - Right away and When you stop: every "hold:" scene as it is (they set followMoveKeys = false)
2. `Tools/offline/shoulderpage.lua`: three picks, what each saves, a save with followMoveHold = false shows Right away.
   Its line "When you stop to start" changes to When you turn: show the user.
3. A fix card and matrix (audit skill: a default's behavior changes): pick x dragged standing / running x turn key or not x
   how you set off. Declared as changed: When you stop's old cells for players on the default.
4. Before the commit: `Tools/upgrade-check.py`; `Tools/style-lab/build.py --menu forever`, `--menu retail`, then `--menu-changed`.
5. In game, ONE run on Forever: kit test followturns, a new step `keys` made from LiveHold (LostWatch, KeyOf; it names the
   user's real forward key, button 5). Offline tryout first (drystep.lua).
   - Drag to the side standing, run 4 s: still from the side, style 0. Tap a turn key standing, run 3 s: from behind.
   - One question: "Did the view stay until you tapped the turn key, then come round behind you?"
   - LiveHoldRow: the third pick on screen, lit, saved by its click.
   - Questions: K1 does a drag stay through a run started with button 5? K2 does it come round after the turn key?
   - Tree: K1 no and style 1 in the log at the step -> what gave it back. K1 no and style 0 -> not the game's follow; read who
     moved it. K2 no and style 1 before the step -> the known.
   - Not covered: retail (offline only), mounted, a fight.

## Done when

Simulator, page and matrix pass on both clients, the in-game run passes, the request line, `Tools/tests/followturns.md` and
the memory note say so.
