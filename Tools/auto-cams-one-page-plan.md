# Auto Cams, one page: plan (built)

Status: built 2026-12-25, passed in game on Forever (q69c8), not committed. Page: `Camera/AutoCamsPage.lua`; check:
`Tools/offline/autocamspage.lua`; in game: test favstars, step cameraview. Mock: `Tools/style-lab/out/auto-cams-one-page-mock.html` (git-ignored), built by
`python -I Tools/auto-cams-one-page-mock-build.py` from `Tools/auto-cams-one-page-mock.src.html`.

## The ask

Redo Auto Cams, Scenes, Triggers and Scripts in Craft Vision's style, think Apple. Take the Tele and Death
cameras out where their Vision pages have them.

## The page

Four pages list the same nine cameras today. One page, one row per camera; the left list keeps only Auto Cams.

| Today | Goes to |
|---|---|
| Auto Cams' list | The page: picture, nine rows, your own cameras after them |
| Scenes: triggers, When, Music, CineMode | A camera's page: Starts when, Where, + More |
| Scenes: New scene, Import, Pause in windows | + More: New camera, Add a shared camera, Pause while a window is open |
| Triggers: list, Trigger Settings | Starts when: a switch each, `>` for its wait, words and own places, + Add a trigger |
| Triggers: Priority, Log | + More: Which goes first, What started lately |
| Scripts: settings, steps, stop rules | Movement (the main sliders); + More > Steps, What stops it |

A camera's CineMode row shows only while Start in CineMode is off (the user, 2026-12-25), by the rule Death Vision and
Teleport Vision already use: `ns.PlaceCineRow` (`Camera/CameraRows.lua`). Hidden, the switch does
nothing (`ns.SceneHeldToCine`), but for a scene of yours that starts as you ride, fly or swim: its switch still keeps
CineMode on as you move, so that scene keeps the row.

The picture is the Scripts page's preview (its lines and dots), wider.

## Tele and Death: what their Vision pages lack (read in the code)

- Teleport Vision: Then speeds up by (`teleSpinAccel`), Zoom in over the cast (`teleZoom`), zoom back time
  (`teleZoomBackTime`). The scene is off Scenes already; the camera still shows on Auto Cams, as "Not used", and on
  Scripts, and its two triggers on Triggers.
- Death Vision: Start after (`deathOrbitDelay`) and where it plays (the Die row's When: Open world, Cities).
- Both: editing their steps.

Add those five to the Vision pages first (the camera row's settings; Where in Death Vision's + More), then take the
two off Auto Cams, Scenes, Triggers and Scripts.

## Existing players

- Every key keeps its name and value; no camera changes how it plays.
- A changed Departing or Die scene (own script, copy, edited steps) stays listed as a row, as Teleport Vision's
  `teleportVisionScene` does now.
- A scene playing No camera (Stand still) is a switched-off line in AFK's Starts when. One scene of your own that
  shares a camera keeps its own When inside its trigger's `>`.
- The Scenes, Triggers, Scripts and My Shots pages stay, by their ids (search, `/cine find`, Steps, a trigger's Only if
  and timing); no line in the left list, Auto Cams' is lit while they show.
- A player who had switched one of them off: its switch shows at the top of Auto Cams until it's on again. No migration.

## Performance

No new per-frame work outside the open page: the picture runs one OnUpdate while shown, as the preview does. The page
and each camera's page are built when first opened.
