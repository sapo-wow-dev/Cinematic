# DynamicCam (v2.22.1, Forever; not installed on retail here)

Audited 2026-12-20 for support case B108 (Camera speed 5 looks like Off). Nothing here is proven in game yet except where a run is named.

## What it is
A camera addon: Reactive Zoom (smooth, faster mouse wheel zoom), situations (zoom, turn, saved views for flight, hearth, AFK, fishing, NPC talk), shoulder offset, hide UI. No frames on screen to fade (three helper frames only: DynamicCamEscProxy, DynamicCamTooltipProbe, DynamicCamfadeUIEscapeHandlerFrame, none on screen).

## How a player starts it
`/dynamiccam` or `/dc` (Core.lua:611) opens its window. Reactive Zoom is on from the start (DefaultSettings.lua:120). Situations are off from the start.

## How its scroll zoom works (MouseZoom.lua)
- It swaps the game's CameraZoomIn / CameraZoomOut for its own (ReactiveZoomOn, line 252). With Reactive Zoom off (`reactiveZoomEnabled` false, DefaultSettings.lua:120) it swaps in a plain zoom that asks the game for the notch plus 1 yard (NonReactiveZoom, line 43).
- A notch asks 1 + 1 (reactiveZoomAddIncrementsAlways) yards, plus 2.5 more when its target is over 1.2 yards from the camera (DefaultSettings.lua:121-123). It arrives in at most 0.1 s (reactiveZoomMaxZoomTime, line 124), eased by LibCamera:SetZoom (MouseZoom.lua:208-223), not by the game's zoom rate.
- It never writes cameraDistanceRateMult. It reads cameraZoomSpeed (MouseZoom.lua:208) and writes it on a situation change (SituationManager.lua:993, default 20).

## What it does to Cinematic
- Support/DynamicCam.lua:68 sets ns.zoomBypass for good once DynamicCam loads, Reactive Zoom on or off.
- Shoulder Cam yields (ShoulderCam.lua:59), so ApplyShoulderCam takes its off branch and calls ns.WantWheelZoom(false) (ShoulderCam.lua:4325). Wheel Zoom is therefore never armed while DynamicCam is loaded, and its notches would go to DynamicCam's zoom anyway (Core.lua:5339).
- The Wheel Zoom tab's sliders stay enabled: On() asks ns.PageSetting("shoulderCam"), which looks only at our own switches (Core.lua:2238-2252), not at the yield. No note says why nothing happens.

## Test setup
Turn DynamicCam on for the character (AddOns list), `/reload`. Nothing else: Reactive Zoom is on by default. Proven by run q1e7e (2026-12-20, Forever): with it loaded Wheel Zoom is not armed, ns.zoomBypass is true, and Camera speed 5 changes nothing (the notches arrive as the game at rate 1). A real wheel through its Reactive Zoom not timed.
