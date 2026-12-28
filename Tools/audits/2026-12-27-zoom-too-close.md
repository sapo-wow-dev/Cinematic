# Camera zooms: never left closer than where they were headed (fix card)
Fix: a camera script's, the quest cam's or the Chat Cam's zoom in that ran in past its goal left you there, inside your character (B249).
Found by: player case (two crafts with Craft Vision, Forever, v2.1.77)
Code: Camera/ZoomGuard.lua: ns.CatchZoomIn, ns.WatchZoomIn; Camera/CameraScripts.lua: StepZoom, StopZoom, BeginZoom; Camera/QuestCam.lua: StepZoom, StopZoom, ZoomTo, Send; Camera/Camera.lua: OnPlayerCameraInput (ns.lastPlayerViewAt)
Clients: both
Base: b890e7bc

## Before / after
- Before: a zoom in that ended more than about a yard too close stayed there till the scene ended. Only Quick Cams looked again, 2 and 3.5 s after.
- After: more than half a yard past its goal it stops asking inward and is brought back out, while it zooms and 2 and 3.5 s after it stops. Your own scroll, a zoom to first person and every zoom out are left alone.
- Before: camera scripts asked for their zoom ten times a second, 0.25 s ahead of the path, unless the Shoulder Cam's height tilt was on.
- After: always the path's own small step each frame, as with the tilt on. The game loses 6 to 8 in a hundred of those (runs qcb4b, q7deb), so each tenth of a second what's missing is asked again, up to 15 in a hundred; more is a camera lagging behind and is left alone.
- A saved view of yours (SetView, ResetView), your scroll past a quest zoom's goal and Cinematic turned off mid-scene: the safeguard leaves them alone (release audit, 2026-12-27).

## Who relies on the old behavior
- Players: no setting, default or profile changes. Scripts' zooms run their path as made, no longer up to 0.25 s ahead of it.
- Other features: every camera script (Craft Vision, Quick Cams, Skyriding, the Cameras page's own), quest cam, Chat Cam (borrows the quest cam's zoom). The idle cameras and Show Me have their own zoom: untouched.
- Other addons: DynamicCam's bypass sits under ns.CallCameraFunction: untouched.
- Tests that encode it: zoomhandovermatrix (smooth on, off, flipped), zoomland, scriptstopzoom, speedwrites, quickcams, the camera sim. Scripts no longer read ns.SmoothZoomOn; the quest cam does.
- Engine rules: forever.camera.zoom-ask-fiftieths and small-zoom-lands-at-once are what the small steps rest on (Forever only). forever.zoom.walls-unseen: a wall never shows in GetCameraZoom, so it can't set this off.

## States (the matrix)
Which camera, which way, what goes wrong and when, your scroll.
Test: Tools/offline/zoomclosematrix.lua forever
Test: Tools/offline/zoomclosematrix.lua retail
Test: Tools/offline/zoomhandovermatrix.lua forever
Test: Tools/offline/zoomhandovermatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| zoom-too-close | cam=craft way=in what=mid | past | goal |
| zoom-too-close | cam=craft way=in what=end | past | goal |
| zoom-too-close | cam=craft way=in what=twice | past | goal |
| zoom-too-close | cam=quest way=in what=twice | past | goal |
| zoom-too-close | cam=craft way=in what=after | past | goal |
| zoom-too-close | cam=craft way=in what=glide | past | goal |
| zoom-too-close | cam=quest way=in what=mid | past | goal |
| zoom-too-close | cam=quest way=in what=end | past | goal |
| zoom-too-close | cam=quest way=in what=after | past | goal |
| zoom-too-close | cam=quest way=in what=glide | past | goal |
| zoom-too-close | cam=quick way=in what=viewafter | * | yours |
| zoom-too-close | cam=craft way=in what=scrollmid | * | yours |
| zoom-too-close | cam=craft way=first what=scrollmid | * | yours |
| zoom-too-close | cam=quick way=in what=scrollmid | * | yours |
| zoom-too-close | cam=quick way=first what=scrollmid | * | yours |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: every scripted camera zoom is asked in a new rhythm. In game on Forever: brought back out, no stop, back where it began (runs qcb4b, qdc1b). Not proven: the small steps on retail with the tilt off; the saved view, Cinematic off mid-scene and scroll past a quest zoom's goal (offline only).
