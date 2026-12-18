# Wheel Zoom: Camera speed (plan, 2026-12-18, nothing built)

Why: B89. A player (Discord "Final Dynamic-Cam Port: Reactive Zoom!", Baelgron) says Wheel Zoom feels
slow, "no speed increase". Runs q0612, qbb01, qa299 (Tools/tests/wheel-zoom-speed.md) found:

- Wheel Zoom's own glide is short (a notch's goal arrives in 0.17 s; Glide 0.05 in 0.06 s). The slow part
  is the game's camera, which eases to every zoom goal: 1 yard stops at 0.31-0.40 s, 7 yards at 0.6 s
  (rules forever.camera.wheel-glide-getcamerazoom-is-goal, forever.zoom.rate-mult-halves-camera-arrival).
- `cameraDistanceRateMult` 3 makes that ease about twice as fast (1 yard: 0.31-0.40 s to 0.16-0.21 s).
- DynamicCam's way (MoveViewOutStart each frame) did not stop where asked in our tests: not usable now.
- DynamicCam's defaults are 2 yards a notch in 0.1 s; ours 1 yard, 0.15 s.

## What to build

A **Camera speed** slider on the Wheel Zoom tab (ShoulderCam.lua, BuildShoulderWheelZoomTab, under Glide):

| Control | Key | Range | Default |
|---|---|---|---|
| Camera speed | wheelZoomRate | 1 - 4, steps of 0.5, shown "x%.1f" | 1 (the game's: nothing changes) |

Tip (short): "How fast the camera follows each notch. 1 is the game's own." Greyed with the tab's switch off,
as the other sliders. Label capitalization and "Each notch / Glide / Extra" words kept (one name per thing).

## How it works

Only the player's own scroll should speed up, not our cameras (Quest, Chat, Hearthstone, Flight zooms are
timed at the game's rate; rate 3 would shorten them). So not held all the time:

- On a notch with `wheelZoomRate` over 1: note yours (`GetCVar`), `SetCVar("cameraDistanceRateMult", rate)`.
- Put yours back `HOLD` seconds after the glide's last ask (a glide ends in Core.lua zoomKeys.Timed; the camera
  needs about 0.3 s more at the rate, so HOLD about 0.5 s, from the run). A timer by the slider frame's own
  OnUpdate (it already runs while a glide does), no new frame, no C_Timer closure.
- Yours is `ns.db.savedCVars`-style (rule: a held game setting is yours put back; a change you make while it's
  held becomes yours): use ns.ApplyCVarSet's pattern ([[no-mirror-blizzard-settings]] exception: a game setting a
  feature of ours needs, held and put back). The CVar is account-wide and saved by the game, so a crash while
  held must put yours back at the next login (savedCVars does that).
- DynamicCam's zoom on (ns.zoomBypass): nothing, as the rest of Wheel Zoom.
- Other addons holding the rate (none known; Tools/addon-kit scan to do): ours stands aside if the value isn't
  the one we wrote when we go to put it back.

Performance: per notch one GetCVar and one SetCVar (only when the slider is over 1); one compare a frame
only while a glide runs (the slider frame, already shown then); nothing while you don't scroll; no garbage
(numbers only, no closure or table).

## Existing players

New key `wheelZoomRate`, default 1 = no write at all: nothing changes for anyone, no migration. The key is
not in profile defaults that change; a saved profile without it reads 1.

## Tests (one run, Forever; retail after)

- Offline: Tools/offline/wheelzoom.lua extended: rate 1 writes nothing; rate 3 writes on the first notch, once
  while notches keep coming, puts yours back HOLD s after the last ask; your own change during the hold stays
  yours; the tab off or the Shoulder Cam paused puts it back; a login with it left held puts it back; DynamicCam
  bypass writes nothing; a fiftieth rule unchanged.
- In game, shoulderpage wheeltab extended (reuse; the bubble from wheelspeed's Trace): the camera's 90% and stop
  time for one notch and 3 quick notches at Camera speed 1, 2, 3, then the CVar back to yours. ONE click for the
  say. Also answers what's still unknown: does a rate changed mid-ease change that ease (set on the notch, put
  back mid-ease), and the right HOLD.
- Retail: the CVar exists there? (rule so far tested on Forever only) one trace pair in the same step, `--client both`.
- Menu Lab: `build.py forever --menu` for the tab with the new slider; r:Overlaps in game.
- Also the defaults question below.

## Questions for the user

1. Slider range 1 - 4 and name "Camera speed": OK? (Rate 3 halved the ease; 4 is untested: the run covers 1-4.)
2. DynamicCam players found 2 yards a notch in 0.1 s the normal: change the Wheel Zoom defaults (1 yd, 0.15 s) for
   NEW installs only (existing players keep theirs, migrated on purpose)? Not part of this build unless you say.
3. Reply to the player first (their scroll gaps and Each notch / Glide), or build first?
