# Wheel Zoom: plan

Ask: Discord "Final Dynamic-Cam Port: Reactive Zoom!" (Kiddo, 2026-12-12), Tools/features/requests.md.
A smooth mouse wheel zoom: you set how far each notch goes, it glides there, and a fast scroll goes
further. Set once for the account. Status: BUILT 2026-12-17 (uncommitted): defaults as in the table, a notch the other way drops the
rest (user OK). Offline: Tools/offline/wheelzoom.lua; in game: /cine debug shoulderpage wheeltab (q05b1).

## What's there today (checked 2026-12-16)

- Core.lua `zoomKeys` (search `local zoomKeys =`): while the Shoulder Cam's Vertical offset is on
  (ns.WantSmoothZoom, ShoulderCam.lua), the keys bound to Zoom In / Zoom Out that are a mouse wheel
  go to override buttons (CinematicZoomKeyIn/Out) that spread each 1-yard notch over 10 frames.
  Fast scrolls keep up (a step a frame per notch still to go). Out +, in - added up as the game does.
- It stands aside for DynamicCam (ns.zoomBypass, Support/DynamicCam.lua).
- Bindings are locked in fights: SyncZoomKeys waits for PLAYER_REGEN_ENABLED.

## The tab

USER DECISION 2026-12-17: a **Wheel Zoom** tab on the Shoulder Cam page, after Mouse Look
(ShoulderCam.lua tabList, its own switchId "wheelzoom", like Mouse Look's). It works only while the
Shoulder Cam is on: the page switch gates it like every other tab (rule page-switch-gates-all; the
user chose this over an exception or a page of its own, "for now"). Mock: in the session.

| Control | Key | Range | Default |
|---|---|---|---|
| Wheel Zoom (the tab's switch) | wheelZoom | on / off | off |
| Each notch | wheelZoomStep | 0.5 - 5 yards, steps of 0.5 | 1 (the game's) |
| Glide | wheelZoomGlide | 0 - 0.5 s, steps of 0.05 | 0.15 |
| Faster when you scroll fast | wheelZoomFast | tick | on |
| Extra each notch | wheelZoomFastStep | 0.5 - 5 yards, steps of 0.5 | 2 (greyed with the tick off) |

No Show in row of its own: it follows the Shoulder Cam's (where the Shoulder Cam is on). Off = as
today: the game's wheel, or the Vertical offset's 1-yard 10-frame smoothing while that's on.
No DynamicCam note on the tab (the user found it confusing): with DynamicCam's zoom on, ours stands
aside, said in /cine log.
Account-wide like every setting (CinematicDB, the profile). New settings, all off or the game's
value: no migration, nothing changes for anyone who doesn't turn it on.

## How it works (Core.lua, the zoomKeys block)

- WantSmoothZoom becomes "wheel smooth if the page is on OR the Shoulder Cam's offset wants it". The
  Shoulder Cam alone keeps today's 1 yard, 10 frames.
- A notch: amount = Each notch, + Extra if what's still to go is over 1.2 yards (fast) and the tick's
  on. Added to `pending` (out +, in -). A notch the other way first drops what's left (as DynamicCam
  does; today's Shoulder path keeps the game's add-up: decide which one, see Questions).
- Capped: never past 0 in, never past 15 x cameraDistanceMaxZoomFactor out (rule
  forever.zoom.out-past-farthest-snaps-in), GetCameraZoom read once per notch.
- The slide by time, not frames: each frame it asks pending x elapsed / time left of the glide, so it
  takes the same time at 30, 60 or 144 fps. Asked in whole fiftieths (ns.ZoomAsk, rule
  forever.camera.zoom-ask-fiftieths), the rest carried to the next frame. Glide 0 = one ask a notch.
- DynamicCam's zoom on: stands aside (ns.zoomBypass), as now.

Performance: per notch a few sums and one GetCameraZoom; per frame only while a glide runs, one or
two CameraZoomIn/Out calls and a floor, no tables, strings or closures. Nothing at all while you
don't scroll (the slider frame hidden).

## Risks

- Bindings in fights: turning it on mid-fight waits till the fight ends (as the Shoulder path).
- The game's own zoom speed (cameraZoomSpeed) still glides big asks (rule
  forever.camera.small-zoom-lands-at-once): asks are small, so they land; the glide is ours.
- Other addons that override the wheel (DynamicCam handled; others: a later override binding wins).
- Core.lua's 200-local cap: the code stays in the zoomKeys table.

## Tests

- Offline: Tools/offline/wheelzoom.lua on the stand-in: notch distance per setting, fast scroll adds
  the extra, a reversal, both caps, 30/60/144 fps the same time, every ask a fiftieth, page off = the
  game's binding, Shoulder Cam alone unchanged, DynamicCam bypass.
- Menu Lab: `build.py forever --menu` for the new page; findings checked.
- In game (one run per client, gamepad = false): extend the Shoulder Cam kit test's wheelzoom mode
  with a page pass (no bubble needed): the binding taken, a scripted fast and slow scroll measured
  against the settings, the page's r:Overlaps and a shot, then one real scroll from you.

## Questions for the user

1. (Settled 2026-12-17: a Shoulder Cam tab, only with the Shoulder Cam on.)
2. (Settled 2026-12-17: drop the rest and turn.)
3. (Settled 2026-12-17: the defaults above.)
4. Kiddo's "0.5": half a yard a notch, or steps of 0.5? Each notch's slider covers both.
