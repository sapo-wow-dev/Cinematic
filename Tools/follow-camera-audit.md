# Follow Turns: audit and plan (2026-12-24)

Follows `Tools/follow-camera-plan.md` (Follow while moving) and `Tools/tests/followturns.md` (the ledger).

**Where it stands (2026-12-24):** steps 1 to 4 are done: the follower is `Camera/CameraFollower.lua`, proven in the simulator on
both clients and felt in game by the user ("feels great"). The page has one slider, Smoothness (mock:
`Tools/follow-turns-smooth-mock.html`): the saved Speed (`followAnySpeed`) shown as the seconds a 180 takes to come round, 0.7 to
4, 1.5 at the default. The same saved number, so no migration: nobody's feel moves. The other settings below lost their controls;
a value saved before still counts, and Reset page puts it back. The findings below are the follow before it. Left: step 5's
filmed run (retail, mounted, a mouse button down). What the follower does with each setting:

| Setting | In the follower |
|---|---|
| Speed (40) | the spring's softness (0.7 at 40) and its top (55 deg/s) |
| Quicker after a big turn | a top of 75 with the key down, 140 once it's up |
| Follow while turning (30) | holds until the view is that far off, then follows; Off holds till you stop |
| Quicker while steering a lot | the spring 1.4 times tighter |
| Wait, Drift back | as before; Drift back now also works while walking or after a turn |

| Simulator, 60 fps | Before | Follower |
|---|---|---|
| Within 10 deg after a 90 / a 180 | 2.0 s / 2.5 s | 1.15 s / 1.5 s |
| Biggest change of speed in one frame (90) | 22 deg/s | 4 |
| Ends | 1.5 deg off | 0 |
| Fastest in a 180, key down / up | 37 / 120 deg/s | 73 / 130 |

A press on the world under 0.25 s is a click and keeps the count; longer is a drag (a guess until the confirm run). In a fight
it runs too, since 2026-12-24 (the Show in row decides). Cost: nothing at rest; 0.014 ms a frame while turning or gliding (offline) plus one FlipCameraYaw, 0.021 ms.

The filmed run (qed1d) settled the way:
`FlipCameraYaw(-what you turned)` each frame holds the picture still, 0.0 degrees in 3 taps and a held turn. It also showed our
orders take effect in the same frame, not one late, so finding 1's numbers below are too high: today's tap nudges the view 0.7 to
1.9 degrees, stops, then glides. Findings 2 to 4 don't depend on that. The tab shipped as it was in v2.1.73.

What the user wants: turning with a key shouldn't drag the view 1:1. The view should glide after you, end up behind you every
time, and look right for a tap, a corner and a 180.

## How it was measured

- The real `Camera.lua` in `Tools/camera-sim`, with the user's settings (Wait 0, Speed 40, Follow while turning 30, both
  Quicker switches on), 60 fps, a turn key at 180 deg/s (the game's `TurnSpeed`).
- The picture's own motion was measured (your heading plus the camera), with a camera order showing 0, 1 or 2 frames late.
  The real delay isn't known. 1 frame is the assumption used below.
- The film of run qb2bc, read frame by frame.

## Findings

### 1. A short tap glitches

- We only see a turn after the game has made it, then turn the camera back. So the first frames of a tap move the view 1:1,
  the view stops dead, and at the end our counter-turn runs a frame too long and jerks it the other way.
- `ns.WakeOrbit` also clears `lastFacing`, so the first frame of a turn from rest is always missed (3 degrees at 60 fps).

| Tap (1 frame late) | Fastest the picture moves | Biggest speed jump in one frame | Direction changes |
|---|---|---|---|
| 17 ms, 3 deg | 180 deg/s | 180 | 0 (all of it 1:1, no glide) |
| 33 ms, 6 deg | 180 | 360 | 1 |
| 67 ms, 12 deg | 180 | 181 | 2 |
| 100 ms, 18 deg | 180 | 181 | 2 |

- Film, game time 32210.28, standing: a jump over about 5 frames, then a slow creep. It fits a tap, but the log didn't note
  the key press, so it isn't proof.
- The simulator never caught this: `FollowGlitch` skips the 3 frames after each key change (`quiet`), and `world.lua` applies
  a camera order in the same frame.

### 2. The view isn't always brought back

Simulator, a 90 degree turn or drag:

| Moment | How it ends |
|---|---|
| A left or right click on the world while it glides, then you stand | 77 deg off, stays |
| The same click in mid walk | 77 off for the rest of the walk |
| A drag in mid walk | 90 off for the rest of the walk (whether the game swings it back isn't known) |
| A fight starts while it glides, and ends while you walk | 77 off |
| The click, then a new walk | 0: the game's swing works |

- Cause: any press on the world counts as you taking the camera, even a click that doesn't move it. Our count is thrown away.
- The user's own saved log shows "stopped N deg off: mouse on the camera" 12 times, up to 171 degrees off (one or more of
  them in our test run; the log doesn't say which were clicks and which drags).

### 3. Turns still go 1:1 at times

| When you turn | View dragged along, of 90 deg |
|---|---|
| Standing, or 4 s into a walk | 8 |
| 1 s into the first walk after login | 90 |
| 1 s into the 5th short walk of 2 s | 90 |
| In a fight | 90 |
| Left button held on the world | 90 |

- Cause: `ns.MoveFollowQuiet` keeps ours out for 2.5 s at the start of a walk when the angle counts as unknown. It counts as
  unknown at login and after any camera of ours or a fight, and only becomes known after a walk longer than 2.5 s. Changing
  the swing from 180 to 90 made this window longer (it was 1.5 s).

### 4. Recovery after a 180 is slow, then whips, then crawls

After the key is let go, today (Follow while turning 30):

| Turn | Off at release | Within 45 deg | Within 10 | Within 2 | Glide peak |
|---|---|---|---|---|---|
| 30 | 27 | 0 s | 1.3 s | 3.2 s | 21 deg/s |
| 90 | 85 | 0.8 | 1.9 | 3.8 | 74 |
| 180 | 163 | 1.4 | 2.5 | 4.3 | 118 |

- Follow while turning only wins back 17 degrees in a one second 180, because its glide starts from a standstill.
- The speed comes from nine rules on top of each other (laziness, top speed, acceleration, corner boost, gentle boost,
  steering boost, brake, tail clock, done limit). That's why a 30 and a 180 feel like two cameras.

### 5. The same follow exists twice

`UpdateTurnFollow` (Camera.lua) and `FollowFrame` (CameraScripts.lua, for Auto-run and RP Walk) are copies. Fixes go in twice.

## The better system: one follower

Keep one number, **where the view points in the world**. Every frame it eases towards your heading, starting and stopping
softly (a critically damped spring). No hold, chase, boost, brake or tail rules: a tap, a corner and a 180 are the same motion.

Plain math, same key presses, if the turn can be cancelled exactly:

| | Today | One follower, 0.5 | One follower, 0.7 |
|---|---|---|---|
| Tap 67 ms: biggest one-frame speed jump | 181 deg/s | 2 | 1 |
| Tap 67 ms: direction changes | 2 | 0 | 0 |
| 90: within 10 deg after release | 1.9 s | 0.7 s | 1.1 s |
| 180: within 10 deg after release | 2.5 s | 0.8 s | 1.2 s |
| 180: within 2 deg after release | 4.3 s | 1.2 s | 1.9 s |
| 180: fastest the picture moves (key down) | not compared | 164 deg/s | 142 deg/s |

The last row is the price: during a held 180 the view turns quickly with you. The user disliked 135 deg/s of "whirling" before,
so 0.7 or slower is the starting point, and a top speed is tried by feel.

**The follower alone does not fix the tap.** Measured a frame late, it has the same 181 to 185 jump. The turn has to be
cancelled in the frame it happens. Three ways, best first, none tested:

1. `FlipCameraYaw(degrees)`: a global game function; Blizzard's gamepad code calls it with 180. If it takes any angle, moves at
   once and lets an addon call it, each frame's turn can be cancelled exactly.
2. Start the counter-turn in the turn key's own hook, at the game's `TurnSpeed`, and stop it in the release hook, instead of
   waiting to see the turn.
3. Neither works: start softly, letting a tap under about 6 degrees go 1:1 without a counter-turn. No jerk back, but no glide.

### Ending behind you every time

- A click that doesn't move the camera keeps our count, and the glide carries on after it. A real drag is yours: it stays
  while you stand, and the game's swing brings it back on your next walk, as now.
- How to tell a click from a drag has to be found (press length, or the cursor's travel).
- Ours stays out at the start of a walk only after a real drag. Login, a finished camera of ours and short walks don't count.
- A fight: keep the count and glide on, if camera moves are fine there. Otherwise pick it up when the fight ends, also walking.

### The game's own follow, tuned

The game has hidden settings per state (`cameraSmoothSmartTurnFactor`, `...IdleFactor`, `...StopFactor`, each with a Delay) and
`cameraSmoothTimeMin` / `Max` (0.1 / 2 s). It is the only thing that knows the real angle. What they do isn't known. If
`TimeMin` slows a small swing, the swing after a drag can be made softer. A bonus: the plan doesn't lean on it.

## Steps

1. **Make the simulator honest.** Camera orders a frame late, key-change frames judged, a click without a drag, short walks. It
   must fail today's code for findings 1 to 3 before anything is changed.
2. **One filmed probe run**, all in one: `FlipCameraYaw` with 10 degrees and with small steps each frame; a counter-turn started
   in the key hook against today's, on taps (key times logged); two walks with `cameraSmoothTimeMin` at 0.1 and 1. It decides
   which way of cancelling is built. Look up the engine rules first.
3. **Build** the follower and the rules above for Follow Turns only, in a file of its own (Camera.lua is at Lua's local limit).
4. **Settings**: one Smoothness slider in place of Speed, Follow while turning, Quicker after a big turn and Quicker while
   steering. Wait and Drift back probably go too. The tab ships as it is in the release after v2.1.72 (the user, 2026-12-24), off by
   default: players' choices must be carried over by a migration. Mock first.
5. **Prove**: the simulator on both clients, then one filmed confirm run (taps, 90, 180, a click mid glide, a short walk).
6. **Later, by itself:** Auto-run and RP Walk onto the same follower. Players have those today, so their feel changes only with
   the user's OK.

Performance: the follower is a few sums a frame, only while a turn key is down or the view is gliding, as now, with less
work than the nine rules. No tables made per frame. `FlipCameraYaw` each frame would be one more game call: measure it in step 2.
