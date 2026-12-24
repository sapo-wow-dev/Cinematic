# Craft Vision: swing the camera to the front

The wish (2026-12-23): while you craft, the camera turns round to face you and
zooms in ("cozy cam"), one plain on/off switch, on by default. Mock:
`Tools/craft-front-cam-mock.html` (three paths, A cozy swing, B slow reveal,
C quick turn; craft length and scrub sliders).

## What is already there

- The cozy camera swings round in front of you and sways (Camera.lua,
  `cozyOrbit`, `ARC_CENTER`). The Tele camera (Hearthstone cast) is the same
  camera with a quicker swing and a zoom in over the cast (`teleZoomClose` 4 yd,
  `teleLevel` 15 degrees lower, `teleReturn`, `teleZoomBackTime` 0.5 s).
- Camera scripts have the steps we need: `rotate` (deg, secs, ease), `zoom`
  (yards, secs), `tilt`, `putback` (undoes turn, tilt and zoom). The camera
  keeps the turn count itself, since the game gives no read of where the camera
  points (rule `retail.moveview.yaw-sign`, `forever.camera.follow-standing-noop`).
- Not there: a craft as a camera trigger. Hearthstone paces its spin by
  `DepartCastLeft()`, which a craft does not set.

## Why not just reuse Tele as it is

Tele speeds up at 14 degrees a second, each second: 180 degrees takes about
5 s. A craft is about 3 s, so it would never get round. A craft needs its own
path: in front by about 1.4 s, whatever the cast length.

## Plan

1. **Switch**: `craftVisionFront` (default true), one checkbox on the Craft
   Vision page's General card, "Face you while crafting". Nothing else on the
   page (no sliders). Dev only, like the rest, so no What's new entry.
2. **Path (mock A)**: on CRAFT_BEGIN, turn 180 degrees over 1.4 s on a smooth
   ease, zoom in to 4.2 yd (only if you are further out), lower 8 degrees, then
   a slow sway of about 5 degrees. On the finish ping or a cancel: back over
   0.8 s to where you were (turn, tilt and zoom undone by the running totals).
3. **How**: Craft Vision asks Camera for a "craft" scene made of those steps
   (rotate, zoom, tilt, then putback), using the camera script runner. The
   runner already restores your speed settings, backs off when you hold the
   mouse, and puts everything back. No new camera loop.
4. **Look spot**: the looks sit where the hands are with the camera behind
   (`HX, HY = 0.5, 0.57`). From the front at 4.2 yd the character is bigger and
   its hands sit elsewhere, so each look gets a second spot and a size factor.
   Measured from one screenshot per look (the `looks` step already takes them).
5. **Skips**: no swing while mounted or on a taxi, in a fight, indoors with
   walls (the camera stops short), when the camera is already in first person,
   or while you hold the camera. Moving cancels the craft, so it ends and goes back.
6. **Hide-cast switch and held items** stay as they are.

## Risks

- Front spot of each look is unknown until a shot of the front view exists
  (the first run of the build doubles as that measure).
- Camera collision indoors and in houses (rule `forever.zoom.walls-unseen`:
  pull-ins cannot be read), so the zoom may end short of 4.2 yd there.
- A turn count that drifts if the player drags the camera mid-craft; the
  runner already forgets its turns when you do.
- Zoom ask: asks land in fiftieths of a yard and a big ask glides, so the
  zoom runs as the script runner's own `ZoomTo` over its seconds.
- Forever and retail: the same steps work on both (the camera rules above are
  both clients); Classic Era not checked.

## Performance

The swing runs only while a craft is on (a few seconds): the existing script
runner's per-frame step, nothing at rest, no new frame, no new events beyond
the craft events Craft Vision already listens to.

## Test

- Offline: `Tools/camera-sim/sim.lua` gets a craft scenario (swing, hold,
  restore; the end checks: zoom, turn, tilt and speed settings back) and
  `Tools/offline/craftvision.lua` checks the switch off means no scene.
- In game: extend `/cine debug craftcast looks` with the swing on, one shot per
  look from the front, and one cancel part way (back to the start spot).
- Size: medium.
