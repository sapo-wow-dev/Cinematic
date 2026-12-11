# Controller Forever: Quest talk and Shoulder Cam rows on Addons > Conflicts (fix card)
Fix: the questTalk and shoulderCam feature yields (ns.AddFeatureYield) had no row: Quest talk stood aside whenever its talk box was on, the Shoulder Cam stopped while one of its camera views was picked, with no way to pick ours; Quest talk's "Fade if another addon competes" box was passed over (QuestTalk.lua:320 asks FeatureYieldedTo first)
Found by: checkup 2026-12-11 (commit e7e11971's Controller Forever support); the user chose a row each, Theirs to start with
Code: Support/ControllerForever.lua: the two ns.AddFeatureYield calls (now with rows); Camera/ShoulderCam.lua: ns.ShoulderCamDemoBlocked's line names the addon
Clients: both (Controller Forever is Forever only; the code runs on both)
Base: e619d939

## Before / after
- Before: no row; its talk box on (Cinematic style to start with) = Quest talk off, its camera view not "game" = Shoulder Cam off, always. The welcome window's Shoulder Cam try-out said "Another addon (DynamicCam)..." for Controller Forever too.
- After: "Quest talk" (Quest Vision group) and "Shoulder Cam" (Cards and scenes group) rows, Controller Forever. No pick or Theirs: as before. Ours: Quest talk plays (its "Fade if another addon competes" box asked again) and Controller Forever's talk box frames (ControllerForeverTalkBox, ...DialogueBand, ...DialogueBanner) are held at 0 while Quest talk is on; the Shoulder Cam plays (ApplyShoulderCam on the pick). The login window never asks about them: their ours check reads off while standing aside (QuestVisionSetting, and the Shoulder Cam's own), so an unpicked row stays Theirs quietly. The try-out line names Controller Forever and points to Addons > Conflicts (DynamicCam's line kept, translated).

## Who relies on the old behavior
(`python -I Tools/audit.py refs FollowOwnAlpha LetGo frameYieldStamp AddFeatureYield`, read every hit.)
- Players: Controller Forever users keep Theirs till they pick (saved picks: none exist for these ids yet).
- Other features: ns.FeatureYieldedTo("questTalk") (QuestTalk.lua:320 Competing, Core.lua QuestVisionSetting), ("shoulderCam") (ShoulderCam.lua ShoulderOn, ShoulderCamDemoBlocked): with a row, they also check the pick (one table read, only while its version is on). DynamicCam's shoulderCam yield has no row: unchanged.
- Other addons: Controller Forever only.
- Tests that encode it: Tools/offline/controllerforever.lua check 5 (unpicked: stands aside, unchanged: run below); Dev/ControllerForeverSupportTest.lua setup and talk steps (unpicked: unchanged; a "rows" step added).

## States (the matrix)
Feature (Quest talk, Shoulder Cam), its version on or off (talk box style cinematic/off, camera view right/game), the row's pick (none, Theirs, Ours), ours on or off (the questTalk / shoulderCam tick). Outcome: whose plays (the yield), the row listed, the login window asking, its talk box held hidden.
Test: Tools/offline/cfrowsmatrix.lua forever
Test: Tools/offline/cfrowsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cf-conflict-rows | feature=questTalk theirs=off | yield=no row=none asked=- box=shown | yield=no row=listed asked=no box=shown |
| cf-conflict-rows | feature=questTalk theirs=on pick=none | yield=Controller Forever row=none asked=- box=shown | yield=Controller Forever row=listed asked=no box=shown |
| cf-conflict-rows | feature=questTalk theirs=on pick=theirs | yield=Controller Forever row=none asked=- box=shown | yield=Controller Forever row=listed asked=no box=shown |
| cf-conflict-rows | feature=questTalk theirs=on pick=ours ours=on | yield=Controller Forever row=none asked=- box=shown | yield=no row=listed asked=no box=hidden |
| cf-conflict-rows | feature=questTalk theirs=on pick=ours ours=off | yield=Controller Forever row=none asked=- box=shown | yield=no row=listed asked=no box=shown |
| cf-conflict-rows | feature=shoulderCam theirs=off | yield=no row=none asked=- | yield=no row=listed asked=no |
| cf-conflict-rows | feature=shoulderCam theirs=on pick=none | yield=Controller Forever row=none asked=- | yield=Controller Forever row=listed asked=no |
| cf-conflict-rows | feature=shoulderCam theirs=on pick=theirs | yield=Controller Forever row=none asked=- | yield=Controller Forever row=listed asked=no |
| cf-conflict-rows | feature=shoulderCam theirs=on pick=ours | yield=Controller Forever row=none asked=- | yield=no row=listed asked=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium (Ours only; no pick and Theirs are as before): Controller Forever users who pick Ours. Cost: FeatureYieldedTo reads the pick (one table lookup) only while its version is on; the rows' hold loop (Conflicts.lua, 0.5 s) runs only while a row with frames to hide has Ours picked; no per-frame work added.
Not proven, user's call before release:
- Quest talk Ours with its talk box style Cinematic or Banner (Cinematic is its default): its talk box fades UIParent itself while you talk (TalkBox.lua:78-136, fadeUI :1574, from talkBox.shown on GossipFrame/QuestFrame showing; Quest talk keeps them shown, parked off screen), and Quest talk's bubble is on UIParent (QuestTalk.lua:1154), so Ours would most likely show neither box (read in code, not seen in game). Ours works as meant with its Box style. Its talk box's secure pick/close buttons (ControllerForeverTalkBoxPick, ...Choose, ...Close, :2199-2232) and their gamepad binds are not hidden by the hold.
- Shoulder Cam Ours with one of its camera views on: it rewrites the shoulder CVars at login, controller change, fight end, indoors and after NPC talk (addon-kit facts, Camera.lua:1076-1093, 996-1008), so the two may fight at those moments.
- Addons > Conflicts isn't made with Controller Forever alone: Conflicts.lua's ADDONS list (line 31) doesn't have "ControllerForever" (the existing Loot roll window row has the same gap); /cine conflicts lists the rows. Conflicts.lua was outside this fix's files.
