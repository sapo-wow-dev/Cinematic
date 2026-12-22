# Camera menu as a folder, and a Controls page (plan, 2026-12-22, nothing built)

Mock: `Tools/camera-menu-folder-mock.html` (left list, General, Controls page).
Why it started: B123 (a mount turned Wheel Zoom off) and the question "are any
of these tabs really Shoulder Cam?".

## The idea (the user)

The menu is a file directory. The left list is the tree. The Camera hub's
General page is that folder's listing: every entry of the tree shows on it, in
the same order, grouped the same way. What is on the left is on General.

## What the code does today (checked)

- The left list is built from the Camera hub's page list (`Options.lua:5325`).
  A page's `section` is its folder. A folder of one page gets no folder line,
  only the page (`ns.AddBandShortcuts`, `Options.lua:6743`). That is why Forever
  shows "Shoulder Cam" alone, and retail would show "Special Cams" over Skyriding
  Cam and Shoulder Cam. "Cameras" is shown as "Auto Cams" (`BAND_LABELS`).
- General is `ns.SpecialCamsPage` = `ns.CameraManager(..., withSpecials)`
  (`CameraManager.lua:322`). Its Special Cams rows come from one walk of the hub's
  pages with `section == "Special Cams"` (`CameraManager.lua:513`). Nothing walks
  Quick Cams. The Automatic cameras and Your cams rows are the Auto Cams page's.
- Quick Cams: `Cinematic.toc:187`, so players have it. Its page switch is
  `quickCams`, held by Enable Cameras (`QuickCams.lua:59`, `:927`).
- The four tabs live in `Camera/ShoulderCam.lua` (Turning about 6918, Sway 7039,
  Mouse in `MouseLook.lua`, Wheel 6253). Keys: `tabOn:Shoulder Cam/page:turning`,
  `:headsway`, `:mouselook`, `:wheelzoom`, all held by the `shoulderCam` page switch.

## What each of the four is (checked)

| Tab | What it really is | Needs the Shoulder Cam today |
|---|---|---|
| Wheel | Core.lua's zoom keys, Camera speed. B123 already took its pause off | its on switch only (`ApplyShoulderCam`, `On()` reads `PageSetting("shoulderCam")`) |
| Mouse | the game's mouselook (`MouseLook.lua`) | `ns.ShoulderCamOn()` in `Blocked()` |
| Sway | 8 game head-movement settings written at load (`HEAD_SWAY_CVARS`) | the page switch, and the Shoulder Cam's one-time notice (`shoulderCamNoticed`) |
| Turning | the game's own target-focus settings (`test_cameraTargetFocusInteract...`, `...Enemy...`), eased by our code | `ShoulderOn()`, the camera's Show in pause, and the Shoulder Cam's driver runs it (`TalkOn`/`AimOn`, `talk.share`, `aim.share`); two of its tips say "over your shoulder" |

So Turning is the one that is really inside the Shoulder Cam's engine.

## The new tree

```
Camera              (General)
  Shoulder Cam
  Auto Cams         (Scenes, Triggers, Scripts)
  Quick Cams
  Controls          <- new, last: tabs Turning, Sway, Mouse, Wheel
```
Nothing else in it changes. Quick Cams stays out of Controls.

## General, as the listing

Bands in the left list's order. Rows are the page's switch, as Shoulder Cam's:

1. Special Cams: Shoulder Cam (retail: Skyriding Cam too). As today.
2. Automatic cameras, Your cams. As today (the Auto Cams page's rows).
3. Quick Cams: one row, its page switch.
4. Controls: four rows, one per tab: Turning, Head Sway, Mouse Look, Wheel Zoom.
   Each row is that tab's own switch; clicking the name opens the Controls page
   on that tab, as Special Cams' tiles open their page.

Rule for what General lists: a thing with a switch of its own that is a feature.
Shoulder Cam's own tabs (Shoulder, Follow HUD, Cameras, Calibrate) aren't
listed: they aren't separate features. The four Controls tabs are.

## The Controls page

New page "Controls" in the Camera hub, last. Four tabs with the short names the
user chose on 2026-12-17: Turning, Sway, Mouse, Wheel (titles Head Sway, Mouse
Look, Wheel Zoom in their tips). Each tab keeps its right-click switch (a tab is
a container). The page has the usual Enable Page switch (`cameraControls`, held
by Enable Cameras), over the four. Bodies move as they are, no redesign.

The Shoulder Cam page keeps Shoulder, Follow HUD, Cameras, Calibrate.

## Saved settings

- Every setting under the tabs keeps its key. Profiles and `/cine find` ids
  unchanged.
- The four tab switches keep their keys too (`tabOn:Shoulder Cam/page:...`):
  `ns.PageTabsBelow` takes the prefix, so no copy of values, nothing in profiles
  moves. The names are odd for a Controls page; a comment says why.
- One migration, same pattern as `ShoulderTurningFromFirstTab`: they used to be
  off with the Shoulder Cam. Now their master is Enable Cameras. For each profile
  where `shoulderCam` is off, the four tab keys are saved off (Mouse Look's
  default is on), so nobody gets one switched on by the update. Shoulder Cam on:
  nothing. Also the saved open tab of the Shoulder Cam page (an index) is
  clamped. Offline matrix test and `Tools/upgrade-check.py`.

## What changes in behavior

- Wheel Zoom and Mouse Look work with the Shoulder Cam off (decided).
  `ApplyShoulderCam`'s off branch stops turning Wheel Zoom off
  (`ShoulderCam.lua:4327`), Wheel Zoom is armed from its own switch and at load,
  Mouse Look's `Blocked()` asks Enable Cameras and its tab. The tabs' greying
  (`PageSetting("shoulderCam")`, many places in `ShoulderCam.lua`) asks the new
  page switch instead.
- Sway: keeps the one-time experimental notice (`shoulderCamNoticed`); it was
  never about the shoulder, but it is the same kind of game setting. The notice
  would show when Sway is first turned on, and never twice.
- Turning: see the question.

## Decided: Turning is independent (T2, the user, 2026-12-22)

Turning's menu moves, and its engine runs without the Shoulder Cam, as Wheel Zoom
and Mouse Look do. Its Show in rows (`ns.SHOULDER_TALK_ROW`, `ns.SHOULDER_TURN_ROW`)
are the only rows it answers to: the Shoulder Cam's own row (its mount or roof
pause, `paused == "show in"`) no longer pauses it.
The work, test first:
- One in-game step before the change: with the Shoulder Cam off, offset 0, do the
  talk turn and the enemy turn run at all (the poll that drives `talk.share` and
  `aim.share` may be inside `ShoulderOn()`'s driver)? The step records what runs.
- Then `TalkOn`/`AimOn` ask Turning's own switch and rows, not `ShoulderOn()` or
  the pause; the poll that eases the shares runs for Turning alone, as a small
  driver of its own if the Shoulder Cam's is resting (its driver rests while off).
- Range Vision's lean shares the same game settings (`ns.ShoulderTurnsToTarget`):
  its hand-off rule must still hold with the Shoulder Cam off.
- Players who had the Shoulder Cam off keep Turning off (the migration above).

## Not checked yet

- Whether Wheel Zoom's Glide needs the Shoulder Cam's vertical offset
  (`WantSmoothZoom(height ~= 0 ...)`, `ShoulderCam.lua:4295`): one in-game step.
- The Show in rows of Turning (`ns.SHOULDER_TALK_ROW`, `ns.SHOULDER_TURN_ROW`)
  name their page ("Shoulder Cam"): `rulewalk.py` and the rows' page ids when
  they move.
- The page icon for Controls, and for the four General rows.

## Work (one build, one test run, one commit)

- `Camera/ShoulderCam.lua`: the Turning, Sway, Wheel bodies built onto a new page
  (the code stays in the file for now: Lua's 200-locals limit makes a move out
  risky); `ns.shoulderCamPage` loses four tabs, `ns.controlsPage` is new; the
  decoupling above.
- `Camera/MouseLook.lua`: `Blocked()`, its tab on the new page.
- `Options.lua`: the Controls page in the Camera list (last); General's bands for
  Quick Cams and Controls (`CameraManager.lua`, the walk generalized from
  "Special Cams" to the hub's sections).
- `Core.lua`: `PAGE_SWITCH` for the four keys and `cameraControls`, `DEFAULTS`.
- `Migrations.lua`: the one step. `LazyPageDefaults.lua`: the page's defaults.
- Tests: `Dev/ShoulderCamTest.lua` (`shoulderpage` and the wheel steps open
  the new page), offline `shoulderpage.lua`, `hublasttab.lua`, `wheelzoom.lua`,
  `mouselook.lua`, `headsway.lua`, a migration matrix; Menu Lab
  `build.py --menu forever` and `retail`; `rulewalk.py`; `upgrade-check.py`.
- Words that name the page for players: Help, `Tools/features`, the welcome shelf.

## Performance

No new per-frame work. The page is built on first open (lazy). Wheel Zoom and
Mouse Look stop being re-armed from the Shoulder Cam's poll (one read less each
poll). One migration pass at the update, a few keys per profile.
