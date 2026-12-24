# Camera scripts: a Stop puts the zoom back (unless you zoomed)

Asked: Discord #help 2026-12-23 (Gunmetal Kitten: auto-run zooms out far, a
fight should zoom it back in), 2026-12-24 (Papyrus: returning to where it began
should be the default when something interrupts a camera). The user, 2026-12-24:
zoom back on top, unless they zoom; zooming means they want control back;
otherwise restore the zoom. Default for new AND existing players.

## What it does now (read 2026-12-24)

- Rule actions: Stop = Finish(event); Run When it ends = BeginEnding(event)
  (the ending's zoom back to yours, 2 s). CameraScripts.lua Act ~3176.
- Auto-run camera: fight = "stop" (CameraScripts.lua:634). Same on walk,
  Skyriding-less flight (taxi), Cozy/Vista/Fish, Fly-by, Tele (camera).
- Finish("fight" / "camera") hands the zoom to ns.QuestCamHoldZoomOut at the
  quest cam's zoom out speed (0.5 yd/s), HELD till you've walked off from the
  spot (QuestCam.lua:1814). Stand still in a fight: it never comes back.
  That is the report.
- Your own zoom: run.startZoom is rebased to it once it settles (3820), and the
  held zoom drops if you zoomed since (QuestCam.lua:1501).

## Plan

One change in Finish (CameraScripts.lua ~3114), no new setting, no new row:

1. A Stop by camera, fight or walk, where the ending zooms back
   (zoomer.GoesBack) and the camera is more than 0.5 yd from run.startZoom,
   and `not ns.PlayerZoomedSince(run.startedAt)`: zoom back to run.startZoom
   NOW, over about 2 s (the ending's own time), not held till you walk off.
   Turn and tilt stay where they are (Stop still stops them).
2. You zoomed (any scroll since it started, or Stop by the zoom rule): nothing
   is touched, as now.
3. Chat Cam and quest cam scenes (run.trigger Quest/QuestGossip/Chat/
   ChatNearby) keep their held zoom out: the zoom there stays close while you
   talk and comes back as you walk off, by design.
4. "Pause, then carry on" and Ignore are unchanged: it carries on, nothing to
   put back.
5. Existing players: the behavior changes for everyone, as asked; no saved
   value changes, so no Migrations.lua step. Run Tools/upgrade-check.py; if it
   flags anything, the user's OK for a line in Tools/upgrade-declared.txt.

## Open questions for the user

- The label "Stop, leave it there" is now wrong for the zoom. New text, say:
  "Stop, zoom goes back". (No translations till release.)
- Should "You walk" Stop also put the zoom back? (Plan says yes: same rule.)

## Clients

Both; no gate (zoom and the scripts are on Forever and retail).

## Performance

Runs once per Stop (a fight, a camera input, a walk), not per frame. Allocates
nothing beyond the zoom move the ending already makes. No game API beyond
GetCameraZoom / CameraZoomIn that Finish already uses.

## Risks

- A player who relied on Stop leaving the zoom out: they zoom themselves (that
  wins) or pick Ignore.
- Fight starting mid-ending: Act's guard at 3192 stays (no second restart).
- The 200-local cap: the change lives inside Finish, no new locals.

## Test

- Offline: extend the camera scripts matrix (Tools/offline, near
  scriptreplacematrix.lua / camerarestmatrix.lua): each built-in script x each
  Stop event x zoomed-or-not -> goal is startZoom (not zoomed), none (zoomed),
  held (quest/chat).
- In game: extend an existing kit test (CameraInputLogTest or a camera script
  one), ONE self-running run: auto-run camera plays, zooms out, a fight starts
  (the dummy/target hit, one real action at most), read the zoom is back in
  2 s; then once with a scripted scroll first, zoom untouched.

Size: small.
