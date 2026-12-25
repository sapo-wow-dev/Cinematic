# Teleport Vision menu: plan (nothing built)

Status: plan + mock, 2026-12-24. Mock: `Tools/teleport-vision-menu-mock.html` (built by
`teleport-vision-menu-mock-build.py` from the `.src.html`; the portal is our own textures, with
TeleportVision.lua's sums). No `.lua` changed.

## The ask

Redo the page after Craft Vision's. The camera lives in Teleport Vision: no separate automatic Tele
camera. Keep the teleport events for now, but move away from them.

## What is confusing today (read in the code, not tested in game)

- A real cast shows the portal only if the **camera's scene** would play: `Cast()` needs `cast.scene`,
  set from `ns.IsDepartEvent()`. So the portal silently stays away with the scene's camera on None, the
  scene ticked off or deleted, Scenes / Auto Cams / Enable Cameras off, or Cameras not loaded
  (`ns.TriggerRowNow`). The Test button skips that check. This is the lead for bug B63 (test works, real
  Hearthstone doesn't).
- The camera's settings are on its script's page, its switch on Scenes, the portal's on this page.

## The page

A picture, one card of four rows, `+ More`. One row open at a time.

| Row | Switch | Opens to |
|---|---|---|
| Portal | new `teleportVisionPortal` | Color, Strength, Darkness, Swirling clouds, Motes |
| Screen edge | `teleportVisionEdges` (was Black edges) | Edge reach, Edge darkness, Blackout |
| Camera | new `teleportVisionCamera` | Zoom in to about, Top speed, Bring the camera down, Turn back if you cancel |
| Hidden while teleporting | - | the frame hider's list: Cast bar, Tooltip |

- `+ More`: Music and CineMode (the scene's two ticks; Subtle has CineMode on).
- The eye on the picture plays the 8-second cast in the picture; the eye on Camera (on hover, as Craft
  Vision's rows) plays the real camera. They replace Test.
- Every look setting keeps its key and value.
- The camera's other three settings (how fast it speeds up, zoom on or off, zoom-back time) keep working
  and stay on the Tele camera's script page.

## The camera and the events

Keep the engine, drop the listing. The cast watcher and the Hearth and Teleport triggers stay inside: they
make the camera take over from Vista or AFK, turn back on a cancel, and end as you leave, and the camera
simulator already tests that. What changes is who answers "which camera?": the page's Camera switch, not a
Scenes row.

- `cast.scene` goes; the portal asks only its own page. (The B63 lead.)
- The Departing scene comes off Scenes and Triggers, the Tele Cam section off Camera Settings
  (`ns.UnregisterCameraTrigger` already takes rows off).
- "You cast your Hearthstone" and "You cast a teleport" stay in the trigger library, for players' own
  scenes. A scene of theirs on it wins over the page's camera.
- The camera wheel's and the key binding's Tele camera stay.
- Still respected: Enable Cameras, Stop camera, another addon's claim (DynamicCam's Hearth situation).

## Existing players

Once per profile, reset points too:

| They have | They get |
|---|---|
| Vision on, camera on | Everything on. Same on screen |
| Vision off, camera on | Page on, only Camera on. Same on screen |
| Vision on, camera off | Camera off. **The portal now plays on real casts** (decision 1) |
| Both off | Page off, Camera off |
| A changed Departing scene (own script, a When, a copy), Visions off or not loaded, or different Outside CineMode ticks | The scene stays listed as it is, the page's Camera off |

Fade out your cast bar and Fade out the tooltip, where turned off, come off the hidden list.

The last row is the "keep the events for now" part. Once few profiles need it, it can go.

## Work

1. `TeleportVision.lua`: the page; drawing split so the picture and the screen share it. In the picture the
   clouds must cover the whole card and the ring needs a round mask (its square's edge shows when small).
2. `FrameHider.lua`: a Tooltip entry, and a fade (the bar fades over 3 s today; the hider cuts to 0).
3. `Camera.lua`, `CameraRows.lua`: the triggers answer to the page; rows off Scenes and Triggers.
4. `Migrations.lua`: the table above. `ProfileModules.lua`, `ProfileChoices.lua`, `Welcome.lua`: profiles
   that set the scene's camera, music or CineMode set the page's.
5. Words: WhyFeatures, DynamicCam support, Shoulder Cam's "Tele camera", guides (visions, cameras),
   What's new. Translations at the release.

## Performance

No new loop. The portal's loop still runs only with a cast or the picture playing; the paused picture is
drawn once. Per cast: a few setting reads in place of a scene lookup. The hider replaces the cast bar's own
fader with the same work per frame, only during a cast. The page is still built when first opened.

## Tests

- Offline: a matrix of the table above (old code against new); `teleportcastmatrix`, `housetripmatrix`,
  `inertatmospherematrix`, `safetyoverlaymatrix` and the camera simulator's Tele scenarios stay green;
  `upgrade-check.py`; Menu Lab on both clients, then `--menu-changed`; `rulewalk.py`.
- In game: one run, one real Hearthstone cast with the old scene's camera on None (the B63 case) and the new
  page, with a shot of the page beside the mock.

## To decide

1. Vision on but camera None: show the portal on real casts? Recommended: yes. It is what the switch says,
   and players reported its absence as a bug. It does change what they see.
