# PathLab support (addon kit runs)

Runs: q6b52 (stuck: forbidden frame errored in PathlabFind), q0de8 (matchers read colors and texture paths that the game gives as 1 1 1 1 and a number; guide step wrong), qb8be (ready recipe works, all three frames found; the rows found none of them).

## Reevaluation before run 4
- Broke: I assumed ScanAddonFrames would take the three frames once match() found them. In qb8be the recipe's own lookup (same matchers) found all three and shown, yet the addon test listed no frame faded by our rows (3 x "has its frames: can't tell"). The services bar and its buttons were covered as "extra:@Pathlab" (a saved unnamed-addon group that ran first), so its row never got it. For the status box and arrow, nothing says why.
- Unknown: (1) which group each of the three is in after a few scans (managed entry or none); (2) whether the status box and arrow reach the row once the "@Pathlab" group no longer takes the bar (FrameGuess.lua ScanUnnamed now skips frames a supported row matches); (3) whether hide, stay hidden and come back pass for each; (4) whether the bar's hover works while faded (its frame takes no mouse); (5) the kit diff FAILs for CameraZoom/SetView hooks, PetFrameHappiness and SuperTrackedFrame (the last is the test's own pin showing the waypoint).
- Covers: the recipe now logs each frame's group after a 6 s wait (1, 2); the kit's rows stage answers 3; hover (4) is only logged (mouse enabled, faded) and the diff answers 5. If the rows still find nothing, the log's group lines say why without another probe.

qfc11 (run 4): all three rows find, hide, keep hidden and return their frame (13 pass); frames covered; the group lines showed each in its own row. Open: 8 camera-hook differences (CameraZoomIn/Out, SetView, ResetView: "replaced" in the baseline stage, "same" with Pathlab; PathLab hooks only TakeTaxiNode), and no arrow could be seen in the three screenshots although its frame reads shown at alpha 1.

## Reevaluation before run 5
- Broke: nothing in the plan broke; run 4 settled the rows. What it left is a question about the baseline (camera hooks) and one about the arrow's picture.
- Unknown: (1) whether the 8 camera-hook differences come from the baseline stage (Cinematic's camera active there, setting test_cameraOverShoulder after its reload, and not in the Pathlab stage) or from PathLab; (2) whether the free arrow draws on screen (its rect, scale, alpha, art and text now logged); (3) the hover on the faded bar (the addon test's mouse column only).
- Covers: a fresh baseline stage in the same run answers 1 (the diff shows whether the camera lines match again); the arrow log lines answer 2; 3 stays unanswered by design (the bar's frame never took the mouse, hidden or not; mouse false in both readings of qfc11).

qa8c9 (run 5): same as run 4, rows pass; arrow frame reads 48x48, alpha 1, shown, text "218 yd", yet no arrow in the screenshots. The test took one shot per stage only.

## Reevaluation before run 6
- Broke: the test took no shots of its own, so the arrow question rested on the kit's stage shots, which don't aim at the frame.
- Unknown: whether the free arrow draws on screen (a solid backing behind it shows its rect and whether art and text are inside).
- Covers: the test now shoots all three frames up on a backing, each frame hidden by its row (no backing) and each back on a backing. Nothing else changed.

q5609 (run 6): kit run, 12 pass, 0 fail, 0 errors; the rows pass again. The four screenshots are the kit's own row shots: status box and bar show and hide, no arrow anywhere though its frame reads shown, alpha 1, "271 yd". My test's own shots did not exist in it: the kit doesn't run Dev/PathlabSupportTest.lua's test.

## Reevaluation before run 7
- Broke: I assumed the addon kit ran my "pathlab" test. It runs only the generic rows test, so no shot was aimed at the arrow.
- Unknown: whether the arrow's art and text are drawn inside its rect (backing shot), or the frame is shown but empty or covered.
- Covers: queue the "pathlab" test itself (ready recipe, then the new shots: all three on a backing, each hidden, each back).

q802b (run 7): pathlab test, 16 pass, 0 fail, 0 errors. Shots of all three up, each hidden and back: the free arrow draws (cyan arrow, "271 yd", top center); run 6's kit shots missed it because the test's own box covers that spot. Support proven; addon-check baseline saved.

## Reevaluation before run 8
- Broke: nothing in PathLab; support is proven (run 7). This run is only for the kit's camera-hook difference (baseline stage "replaced", addon stage "same"), asked for by the user.
- Unknown: what wraps CameraZoomIn/Out, SetView, ResetView after login in the baseline stage, and when. By the code, every Cinematic hook on them is in place before PLAYER_LOGIN.
- Covers: new owned probe diag.camerahooks (Dev/AddonKitProbes.lua) logs per function whether it still is the login one, the first of login+0/2/10/30 s it differed, and its definition source if the game lets us ask. Nothing else changed.
