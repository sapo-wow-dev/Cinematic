# EllesmereUI 3D portraits: test ledger
Goal: 3D portraits fade with their unit frames in CineMode.
Code: Support/EllesmereUI.lua (ns.WhenAddonLoads "EllesmereUIUnitFrames"), Frames.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does a PlayerModel take its parents' alpha? | forever | NO | rule forever.playermodel.ignores-parent-alpha |
| Q2 | Does EllesmereUI give the model our fade's alpha? | forever | NO, reproduced: the face stays with the player frame faded | q480f shot 135014 |
| Q3 | Does model:SetAlpha from us hide it, and does EllesmereUI write it back? | forever | YES it hides (player face gone, secret frame alpha passed on); EllesmereUI writes the model back to 1 on a target change | q480f shots 135034, log |
| Q4 | Does mirroring the frame's alpha onto the model hold through fade, retarget, back up? | forever | YES on the player frame (gone when faded and after a retarget, back with CineMode off). Target frame stayed up because it was targeted (test fault), so not proven there | q480f shots 135055-135144 |
| Q5 | Does a model's SetAlpha take a secret number (low-health curve)? | forever | YES, ok=true, the face hidden by the curve 0 at full health | q480f shot 135146 |

## Plan tree
Q3/Q4 yes -> Support/EllesmereUI.lua mirrors the frame's alpha onto the model (hooks on frame and model SetAlpha; per write, no per-frame work).
Q4 no -> from the logged writes: resync from EUI's visibility updater list, or hide the model while its frame is at 0 (probed: it reloads its model on re-show).
Q5 no -> hide the model while its frame's alpha is secret.
Also to check in code after: other addons' 3D portraits (FlareUI, DaylightUI, Frames Forever; ElvUI has its own SetAlpha fix).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qe3f0) | 2026-12-19 | /cine debug euiportrait | nothing | test bug: stopped at step 1, it asked EllesmereUI's addon object for the settings (their db is a local). Now read from EllesmereUIDB, dry-run offline |
| 2 (q480f) | 2026-12-19 | /cine debug euiportrait | Q2 to Q5 on the player frame | target frame faded with its model: the test left "show when targeted" on (fixed in the test); the confirm run covers it with the built fix |
| 3 | 2026-12-19 | /cine debug euiportrait | | confirm run of the built fix (FollowPortraits), queued. Offline: Tools/offline/euiportraits.lua 17 PASS |
| 3 (q75db) | 2026-12-19 | /cine debug euiportrait | Q6: face alpha = frame alpha in every read; player and focus faded with faces gone (shots) and back; focus held across a retarget | the target and ToT frames never faded: an empty friendlyShow falls back to target and tot shown (fixed in the test). Same code path as focus, and offline covers it, so no run 4 |
