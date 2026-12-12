# Head sway plan (2026-12-11)

Decided by the user, 2026-12-11: its own Head sway tab on the Shoulder Cam
page (after Turning); its own switch (the tab's), under the Shoulder Cam
page's switch (see "Tied to the Shoulder Cam?"); all the sliders for now,
trimmed before release.

A player asked for head tracking / head sway (CurseForge comment). The user
wants it built so they can play with it, then trim it for players.

## What we know (tested, Forever)

- The game's eight `test_cameraHeadMovement*` settings do it. Rule
  `forever.camera.head-movement-at-load` (runs qf975, qf711, q6901, qa6f5):
  - written while playing: no effect, even at the strongest;
  - written as the addon loads (ADDON_LOADED), then running: it sways
    (subtle, the user: "very subtle");
  - the game resets them to their defaults at every reload, so we write them
    at every load.
- DynamicCam (MIT, read only) does the same: it sets these eight, nothing of
  its own; its options say Range Scale is "camera distance beyond which head
  tracking is reduced or disabled" (default 5 yards: zoomed out past 5 it's
  weaker, maybe why it's subtle).
- Retail: works written at load (run q4292, 2026-12-11; rule
  `retail.camera.head-movement-at-load`).

## Not known (the build's test run answers them)

1. Does strength above 2 sway more (the game's own `heavyHeadMove` is 2)?
2. Does writing 0 while playing turn it off at once, or only after a reload?
3. Does it work on retail (q4292)? Yes.
4. Which values feel good (the user plays with the sliders).

## Where it goes (decided: A)

Option A (recommended): its own **Head sway** tab on the Shoulder Cam page,
after Turning. A header switch (Head sway on/off) and its sliders.
Option B: a "Head sway" section on the Shoulder Cam tab, under Position.

## Tied to the Shoulder Cam? (decided: yes, its page switch)

Planned as its own switch, not tied. As built it's a tab of the Shoulder Cam
page, and a page switch gates all: written at load only while the Shoulder Cam
page and the tab are both on. The user, 2026-12-11, on the review: "i dont
mind it in shoulder cam. i think it makes sense there". It still can't follow
the Shoulder Cam's pauses (indoors, mounted, Show in): it changes only at a
reload. And it's written only once our Shoulder Cam notice is accepted
(shoulderCamNoticed), with the game's experimental warning quieted first, as
the Shoulder Cam's own writes are.

## Settings (ns.DEFAULTS in Core.lua, default off)

| Key | Label | CVar | Range | Default |
| --- | --- | --- | --- | --- |
| headSway | Head sway (switch) | (writes the rest at load) | on/off | off |
| headSwayStrength | Strength | test_cameraHeadMovementStrength | 0-5 | 2 |
| headSwayMoving | While moving | ...MovingStrength | 0-1 | 1 |
| headSwayStanding | Standing still | ...StandingStrength | 0-1 | 0.3 (game's) |
| headSwayRange | Up to (yards) | ...RangeScale | 0-50 | 20 |
| headSwayDeadZone | Dead zone | ...DeadZone | 0-0.5 | 0 |
| headSwayMovingDamp | Smoothing moving | ...MovingDampRate | 1-20 | 10 (game's) |
| headSwayStandingDamp | Smoothing standing | ...StandingDampRate | 1-20 | 10 (game's) |
| headSwayFirstDamp | Smoothing first person | ...FirstPersonDampRate | 1-20 | 20 (game's) |

All of them for now, so you can play; we trim to two or three before release.
Labels and ranges are placeholders for the review.

## How it works

- Camera/HeadSway.lua? No: **in Camera/ShoulderCam.lua** (new files need a
  game restart, not a /reload; and the page is built there). A small block:
  at Core's ADDON_LOADED (after ns.db is ready), if `headSway` is on, write the
  eight CVars from ns.db. Off: write nothing (the game's own defaults come
  back by themselves at the reload).
- The page: each slider saves; a **Reload to apply** line under them shows
  once anything changed since load (ns.ReloadOrAsk: Forever sometimes blocks a
  reload from a click, it asks then).
- DynamicCam loaded (ns.AddonUp("DynamicCam")): we write nothing and the tab
  says DynamicCam's Head Tracking is in charge.
- Retail: the same tab and settings since 2026-12-12 (hidden till then).

## Cost

Eight SetCVar calls once per load when on, nothing per frame, no tables. The
page: a slider drag saves one value (no CVar writes: they'd do nothing).

## Tests

- Offline (Tools/offline/headsway.lua): load with a fake SetCVar; on = the
  eight writes at ADDON_LOADED with the saved values; off = none; DynamicCam up
  = none. Run for each client.
- In game: extend `/cine debug headsway`: set the switch and strength 4 from
  the page's settings, Reload button, then read the CVars (written from the
  settings), the dance bubble (against qa6f5's 0.0010 at 2: answers Q1), then
  write 0 live and read the dance again (Q2). One reload, at most one action
  (the Reload click; the dance needs a Say click, as now).
- Menu: Menu Lab layout check of the new tab (build.py --menu-all), and
  r:Overlaps for the new controls.

## Size

Medium: one session. What's new entry at the commit (whats-new skill). No
locale edits till release.
