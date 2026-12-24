# Follow camera: the plan (2026-12-24)

Written to be picked up by another session or model with no other context. Read `AGENTS.md` first.
Status: "Follow while moving" is built in `Camera/Camera.lua`, but it swings too late. Nothing here is built yet.

## What the user wants

1. You move the camera, then walk: the view comes round behind you **as you start moving**, not after you stop.
2. It uses the game's Camera Following Style plus your heading.
3. The game's follow and our own camera moves **never run at the same time**.
4. It looks smooth and professional: no snap, no wrong-way motion, no fight with the mouse.

## Hard limits

- **An addon can't read where the camera points.** `GetPlayerFacing()` is your character's heading, not the camera's.
  So after a mouse drag the view's angle is unknown. Heading alone can't tell us how far to turn.
- The game's follow does nothing while you stand still (engine rule `forever.camera.follow-standing-noop`).
- `SetView` blends or snaps with its own timing, so it's no use as a glide.
- Nameplate positions are refused in Ironforge. Don't try to read the angle from them again.

## What the film of run qab26 shows

Eight walks, Forever, Ironforge, one walk per row. Read by eye from the frames, about 0.1 s accuracy.
Times are from the first step. "On" is when our code switched the style.

| Style, speed, view | On | Off = stop | Swing starts | Behind you | While walking? |
|---|---|---|---|---|---|
| 1, 180, turned 90 | 0.26 | 2.49 | about 1.6 | about 2.3 | **Yes, all of it** |
| 2, 180, turned 180 | 0.25 | 2.41 | stop +0.1 | stop +0.6 | No |
| 2, 180, turned 90 | 2.09 | 2.14 | stop +0.1 | stop +0.7 | No |
| 2, 90, turned 90 | 0.26 | 2.28 | stop +0.2 | about stop +1.2 | No |
| 2, 180, mouse drag | 0.25 | 3.10 | stop +0.1 | stop +0.4 | No |
| 4, 180, turned 90 | 0.51 | 2.39 | never | never | No |
| 2, 45, turned 90 | 0.26 | 2.44 | unclear (crowd) | still turning at stop +1.2 | Unclear |

What follows from it:

- **The style matters more than the speed.** Style 2, which we ship now, waited for the stop even at 180. An earlier
  conclusion that 45 deg/s was simply too slow is wrong, or at best a small part of it.
- **Style 1 (Only horizontal when moving) is the best candidate.** It's one walk, so it needs repeating.
- **The swing goes on after the style is put back**: 0.4 to 0.7 s at 180, about 1.2 s at 90, longer still at the 45 we ship.
  `MOVE_FOLLOW_WAIT` is 0.6 s, so our camera can start inside the game's swing today. That is the overlap the user is worried about.
- In every walk the style went off at the same moment as the stop. So we don't know which of the two sets off style 2's
  swing. One walk had style 2 on for only 0.05 s and still swung fully. **If switching it off is the trigger, a short pulse
  could start the swing at once while walking.** This is a guess, and the most valuable thing to test.

Doesn't fit yet: run q1e69's screenshots looked behind you at 1.5 s of walking with style 2 at 180. Also unexplained: why
the follow came on at 2.09 s in one walk and 0.51 s in another, instead of 0.25 s.

## Step 1 is done: run q9f10 (2026-12-24). This replaces the guesses above

Eight walks of 5 s with our feature off, read by eye from the film (`Tools/viewturn/q9f10.mkv`).

| Walk | What the view did |
|---|---|
| **Style 1 on before the first step** | **Swung from about 0.1 s, behind you by about 0.8 s** |
| Style 1 on 0.25 s after the first step (two at 180, one at 90, one cut at 1.9 s) | No swing in 5 s of walking, none at the stop |
| Style 2 pulsed for 0.05 s while walking | No swing, not at the stop either. The pulse idea is dead |
| Style 2 on at 0.25 s, kept on past the stop | Swung at stop +0.2, behind you by stop +0.8, with the style still on |
| Style 1 on at 0.25 s, mouse drag | Can't say: the view was already nearly behind you |

**Working explanation:** the game decides to swing at the moment you start or stop, using the style set at that moment. Our code
switches it on 0.25 s after the first step, so it always misses the start. Style 2 then catches the stop, which is what the
user sees. Styles 1 and 4 don't swing at a stop.

**So the fix: have the style on before the first step**, held while you stand (it does nothing there), not switched on as you walk.
Hold it whenever the owner is NONE or GAME, and take it off only for PLAYER or OURS.

Still open:
- The good result is one walk. Style 1 on before the step after a **mouse drag** isn't proven; the confirm run must do it.
- One style 1 walk in qab26 swung mid-walk from 1.6 s although the style came late. Not explained.
- The swing's tail after a cut wasn't measured: the cut walk never swung.
- A mouse drag **while already walking**: by this explanation, no swing till the next start or stop.
- 90 degrees in about 0.7 s at speed 180 may feel brisk. Try 90 to 120 in the confirm run.

## The design

### One owner of the view

Replace the separate flags (`moveFollow.swinging`, `quietUntil`, `turnOffset ~= 0`...) with one owner that everything asks.

| Owner | When | Who moves the camera |
|---|---|---|
| PLAYER | a mouse button is on the camera, and a short grace after | only the player |
| GAME | the game's follow is swinging, **and its tail** | only the game |
| OURS | our glide, or a camera of ours (`ns.activeCam`), a flight | only us |
| NONE | everything at rest | nobody |

Rules:

- Priority: PLAYER, then a camera of ours or a flight, then GAME, then our glide.
- OURS to GAME: stop our yaw move and zero `turnOffset`, `turnGlide` and `turnRate` first, then switch the style.
- GAME to OURS: put the style back, wait out the tail (below), then allow ours, starting from an offset of 0.
- A fight, a flight, a mouse press or turning the feature off always puts the player's CVars back.
- Only the owner may call `MoveView*` or write `cameraSmoothStyle`. Check this in the sim on every tick.

### Which one brings the view back: is the angle known?

- **Known** (we caused the offset, such as a turn with a key): our own glide. It eases in and out and starts at once.
- **Unknown** (mouse drag, a view key, `SetView`): the game's follow, the only thing that knows the way back.
- Known again, at 0: after a full swing and its tail, or while you steer with the right mouse button.

### What your heading is for

- **When is the swing over?** The most it can need is `180 / speed` s plus the start delay. Restart that clock if
  `GetPlayerFacing()` changes while it runs. Then the angle is known to be 0 and the style can go back.
- **Turning during a swing:** don't cut it. The game carries the view behind the new heading itself. (Sim: 0 of 48 scenes
  went the wrong way, against 33 of 48 when cut.)
- `GetPlayerFacing()` can be missing in some places. Then use the longest time.

### Making it feel good

- **Start:** the style must already be on when you take the first step (run q9f10). `PLAYER_STARTED_MOVING` may be too late.
- **Intent:** after a mouse drag, wait about 0.5 s before swinging, so a quick look round while running isn't yanked back.
  A tap of a movement key (under about 0.2 s) shouldn't start a swing.
- **Speed:** begin around 120 to 180 deg/s and choose from the film. Offer one Speed slider, not raw CVars.
- **Ease in:** `ns.ScriptCenterCamera` already takes a ramp. Whether the game reads a speed change mid-swing is untested.
- **Ease out:** we can't time a slow-down for an unknown angle. Use the game's own ending, and judge it on film.
- **Pitch:** style 1 is horizontal only by name, so it should leave the player's tilt alone. Check it on film.

### Settings

Keep `ns.FollowMovingState()`: it runs only with Camera Following Style on Never adjust camera, unless Respect Blizzard
setting is off. The player's style and both follow speeds must always come back, also after a /reload mid-swing.

## Steps

### 1. One filmed probe run (DONE, q9f10: see above; start at step 2)

Reuse `Dev/FollowTurnsTest.lua` step `moveReal`, `Tools/viewturn/record.py` and `Tools/viewturn/sheet.py`. Use an open spot
without a crowd. Each walk is 5 s, long enough to separate "late" from "only at the stop". Warn the user about the white
flashes. The style must be switchable at its own times, apart from the stop.

| Walk | Asks |
|---|---|
| Style 1, 180, twice | Does it repeat? Same delay? |
| Style 1, already on before the first step | Does the delay count from the style or from the step? |
| Style 1, 90 | Does speed change the delay or only the turn? |
| Style 1, mouse drag | Same as for our own turn? |
| Style 2 pulsed for 0.05 s at 0.3 s, then keep walking | Does switching off set off the swing? |
| Style 2, still on for 2 s after the stop | Is it the stop that sets it off? |
| Style 1, switched off mid-swing while walking | How long is the tail? |

**Choose:** the pulse if it swings within about 0.3 s. Otherwise style 1. If style 1 always starts after 1 s or more and the
pulse does nothing, tell the user that a mouse-turned view can't start sooner, and let them decide before more is built.

Don't spend time on `Tools/viewturn/analyze.py`: its numbers for qab26 are invalid. The fixed UI, the crowd and the wide
field of view beat the shift estimate. Its flash matching is good (21 ms), and `sheet.py` uses it.

**Steps 2 and 3 are built (2026-12-24, uncommitted), step 4's sim half too: follow moving 15/15 and swingturn 48/48 on both
clients. What was built: the style (1, at 180) is held ready while nothing of ours has the view (`ns.MoveFollowCheck`), not
switched on per walk; ours waits out a swing (`ns.MoveFollowQuiet`) only when the angle isn't known. Left: the filmed confirm
run (step `moveShip`, ledger run 19).**

### 2. Put the measured game in the sim

`Tools/camera-sim/world.lua` models a swing that starts at once, the same for styles 1, 2 and 4. Give each style its measured
delay, trigger and tail (`W.gameFollow`, `W.followTail`). The current sim should then reproduce the user's complaint. If it
doesn't, the model is wrong.

### 3. Build the owner in `Camera/Camera.lua`

In the Follow while moving block and `UpdateTurnFollow`. The file is at Lua's limit of 200 local variables, so use a
`do ... end` block or a new file. WoW runs Lua 5.1, so there is no `//`. `ns.RECENTER_CVARS` is shared with flights and
camera scripts: give this feature its own CVar set, or theirs change too.

### 4. Prove it in the sim, then one confirm run

- Never two owners in one tick, in every scene.
- No wrong-way motion after a key turn, a drag, a stop, a fight, mounting, or a flight starting mid-swing.
- The player's CVars are back after every way out.
- The confirm run is filmed too: the swing starts while walking, ends behind you, and nothing jumps in a single frame.

## Performance

No per-frame work for this. Two movement events per walk, a check four times a second only while walking with the feature on,
and two or three CVar writes per swing. No tables made per tick.

## Loose ends

- Nothing is committed: the feature, its tests and `Tools/viewturn/` are in the working tree with other sessions' files.
  Commit by path, and only when the user says so.
- `ns.moveFollowYaw` is a test hook. Remove it once the speed is decided.
- An aborted test leaves its style and speed set until a /reload. Fix that in the probe step.
- The session is at 17 runs on a budget of 3. A post-mortem is owed (`Tools/testqueue.py postmortem`).
