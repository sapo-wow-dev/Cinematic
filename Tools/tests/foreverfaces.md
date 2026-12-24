# ForeverFaces support: 3D portraits that stay up when the unit frame fades

Player report 2026-12-24 (Discord): with Forever 3D Portraits on, the portraits don't fade when the unit frames fade.
Installed 1.0.13 = latest on CurseForge (checked 2026-12-24). The Addons page scan says "Found nothing": its portrait models are unnamed children inside the game's unit frames.

## Reevaluation before run 1: reproduce, and read the chain
- Broke: the player's report; no test of ours has run with this addon.
- Changed: new Dev/ForeverFacesSupportTest.lua (ready recipe + step "chain").
- Unknown: whether the 3D model fades with PlayerFrame when its row hides it; if not, which parent in its chain keeps it up (alpha, ignore-parent-alpha).
- Covers: step chain: the model's alpha up every parent, hidden and back, two shots.

## Run 48 (q14bc): reproduced, but every alpha read nil
- Shots: frame up, then hidden; the bars and names go, two small 3D portraits (player, pet) stay on screen.
- Verdicts: ready PASS, a 3D model shows PASS, three alpha verdicts FAIL because GetAlpha read nil on the frame, the model and its parents (read as secret or not a number; not yet known which).

## Reevaluation before run 49
- Broke: run 49's alpha reads were all nil, so the cause is still open; the shots show the bug.
- Changed: each read says secret / error / number; adds IsVisible, the game's flat portrait, whether we fade PlayerFrame; sets the model's own alpha to 0 by hand while the frame is hidden (then back).
- Unknown: are the alpha reads secret, or something else? Does setting the model's alpha by hand hide it (so nothing above it reaches it), or does something else draw it? Which parent keeps it up?
- Covers: all three: step chain dumps each read's kind up, hidden, after the hand alpha and back up (first two), and the hand-alpha shot answers the third as far as a log can; four shots.

## Run 49 (q5c00): the model obeys its own alpha; the chain alphas are secret
- Verdicts 3 pass (ready, a model shows, PlayerFrame is on our fade list). Shots all opened.
- Hidden by its row: bars and names gone, the player's and the pet's 3D portraits stay (second reproduction).
- Setting the player model's alpha to 0 by hand: the player's portrait went, the pet's stayed (only the player's was touched). Back up: both there.
- PlayerFrame, its container, the model and the game's flat portrait read "secret" for alpha; nothing in the chain ignores parent alpha; all shown and visible. UIParent reads 1.
- Open: why PlayerFrame's fade doesn't reach the model, though it is a plain child of it.

## Reevaluation before run 50
- Broke: the plan to read the fade as numbers; the chain's alphas are secret in Forever, so run 49 showed the bug (twice) and that the model obeys its own alpha, but not why PlayerFrame's fade doesn't reach it.
- Changed: hooks on SetAlpha of the model, its parent, PlayerFrame and the flat portrait, noted while the row hides and shows the frame (value if readable, file and line of the caller).
- Unknown: does Cinematic set an alpha on PlayerFrame at all when its row hides it (or fade it another way)? Does ForeverFaces set the model's alpha itself during the hide? Does anything set the model's alpha back up?
- Covers: all three: each SetAlpha call is listed with who made it, for the hide and for the show; no call on PlayerFrame means our fade doesn't use alpha there, a call on the model from ForeverFaces answers the second and third.

## Run 50 (q980f): the cause
- Our fade is SetAlpha steps on PlayerFrame (34 hiding, 20 showing, plain numbers 0.83 to 0); the model and its parent got none; ForeverFaces writes only SetAlpha(0) on the game's flat portrait. Nothing sets the model's alpha, and a model doesn't take its parents' (engine rule).

## Reevaluation before run 51
- Broke: nothing; run 50 settled the cause. The fix is built (PortraitModels.lua, shared with EllesmereUI's); this run proves it on the real addon.
- Changed: PortraitModels.lua, Support/ForeverFaces.lua, EllesmereUI moved onto the helper; the test dropped the hand-alpha step and adds verdicts: the model is followed, written to 0 with the frame (a readable number, as it is our write), and back up.
- Unknown: does the real 3D portrait go with the frame in Forever (the shots), and does it come back with the frame; does the scan find the model on its own (no hand help in the test but BuildManagedList).
- Covers: all: the three new verdicts and the four shots (up, hidden, back).

## Run 51 (q2d29): skipped, wrong setup
- Ran on a level 10 Paladin with only CinematicDev loaded: "ForeverFaces isn't loaded", SKIP, no shots. Nothing about the fix was tested.

## Reevaluation before run 52
- Broke: the setup, not the code: run 51 was on a character and addon set without ForeverFaces. The user is back on the Warlock with it loaded.
- Changed: nothing since run 51.
- Unknown: does the real 3D portrait go with the player frame's row and come back; does the scan find the model by itself.
- Covers: all: the model-followed, written-to-0 and back-up verdicts and the three shots.

## Run 52 (q646a): skipped, wrong setup again
- Same Paladin, one addon, SKIP. Found after: every Sapo character's AddOns.txt (rewritten 2026-12-24 12:08) has ForeverFaces disabled, so no character would have loaded it. Cause of the 12:08 write not established.

## Reevaluation before run 53
- Broke: the setup, twice: the test relied on the user's addon list, and that list has ForeverFaces off.
- Changed: the test switches ForeverFaces on itself (solo, one Reload) when it isn't loaded and puts the list back at the end; the skip now names the character; one verdict checks every 3D portrait in the unit frames is followed; a second step does the same on the target frame (one click, Target yourself). PortraitModels.lua also searches party and boss frames (offline, 25 checks; party can't be reached alone in game, so the count in the first verdict shows them if the user is grouped).
- Unknown: does the real 3D portrait go with the player frame's row and come back; same on the target frame; does the scan find the models by itself; does the solo load work on this character.
- Covers: all: load, every-portrait-followed, model-followed, written-to-0 and back-up verdicts for player and target, six shots, the list back.

## Run 53 (q1f61): the fix works; 12 pass, 2 fail (both test thresholds)
- The solo load worked (one Reload, ForeverFaces loaded alone), 4 of 4 portraits followed, the player's face written 0.83 down to 0 with the frame, the target's to 0.054 (its frame's floor is 0.05), both back; all six shots opened: hidden frames show no floating face.
- FAIL "back up" (player): waited 1.5 s, the fade in was at 0.53 (shot 3 shows it part-way). Now 4 s.
- FAIL "written to 0" (target): the target frame fades to 0.05, not 0; the face got 0.054. Now "under 0.1".
- Not covered: party and boss frames in game (solo; offline only), raid-style frames (no portraits).

## Reevaluation before run 54
- Broke: two verdicts, both test thresholds (player back-up wait too short, target floor 0.05 not 0). The fix itself held in run 53.
- Changed: back-up wait 1.5 s to 4 s; "written down" is under 0.1 instead of under 0.05.
- Unknown: do all 14 verdicts pass on the same run (player back up at the end of a 4 s wait; target written under 0.1).
- Covers: the two changed verdicts; the rest as run 53.

## Run 54 (q4208): all green, 14 pass, 0 fail
- Player face written to 0 and back up, target face to 0.057 and back, 4 of 4 followed; six shots opened: hidden frames show no face, back shows both. 0 errors.
- Left: party and boss frames in game (offline only).
