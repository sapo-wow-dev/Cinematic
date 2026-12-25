# Visuals and Audio pages: test ledger
Goal: Letterbox, Weather, Screen Effects, Graphics Boost and Audio are one simple page each, a live picture on top, like Craft Vision.
Code: UI/CardKit.lua, Atmosphere/VisualsPages.lua, Atmosphere/Letterbox.lua, UI/GridRows.lua, Migrations.lua (effectPagesV1), Profiles/Share.lua
Test: Dev/VisualsPagesTest.lua, /cine debug visualspages (hands off). Plan: Tools/visuals-audio-menu-plan.md

## Known, not tested again
- Bars, their key, looks, weather and graphics are the same before and after the update over 128 saves and old shared codes: Tools/offline/effectpagesmatrix.lua, HEAD against the new code, both clients, 775 cells, 0 changed.
- Every control changes its setting and shows it: Tools/offline/effectpages.lua, both clients. Its `kit` argument rehearses the in-game test.
- The bars' height is a share of the screen plus the notch strip (UpdateLetterbox): the test measures against both.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | In real letters, does every view fit, nothing cut or overlapping? | forever, retail | Forever YES: 26 views, 0 wrong. Retail open | run 1 views |
| Q2 | Do the pages look like the mock (cards, slider tracks, pictures)? | forever, retail | Forever YES, all 21 shots looked at. Slider handles stop 12 short of each end, as on every page (Skin.lua SkinSlider) | run 1 shots |
| Q3 | Does the page's own switch bring the real bars and take them out, in CineMode? | forever | YES, and its key follows | run 1 bars |
| Q4 | Does a Graphics Boost slider move the game's setting, and its x put it back? | forever | YES, 48 > 16 > 48 | run 1 graphics |
| Q5 | Do the pictures play from their eye and stop? | forever | YES, all four | run 1 pictures |
| Q6 | What does a page cost to lay out again? | forever | 0.04 to 0.18 ms, under 1 KB, only on a change | run 1 cost |
| Q7 | Did the update run on the user's own save with nothing left off? | forever | YES | run 1 update |
| Q8 | Is every graphics setting the game has the same after the run, and does a grass density of 256 come back as 256? | both | YES, run 3 (offline too: each Graphics Boost setting at, past and under its most; fails on the old code) | run 2 controls, graphics, putback |
| Q9 | Are the six loading-screen paintings behind the previews (ns.PREVIEW_SCENES) in the client, and do all five previews show them whole: no frame, no logo, not stretched, the effects still easy to see? | forever, retail | YES on both: all 16 shots looked at. The cuts are right offline: Tools/offline/previewscenes.lua, 270 cuts | run 4 shots |
| Q10 | The user's own picks (2026-12-25; Letterbox Molten Core, Clear Scarlet Monastery, Rain Wailing Caverns, Snow Arathi in winter, Sandstorm Zul'Farrak, Screen Effects Ragefire Chasm, Vitals Scholomance, Style the dungeon): in both clients, whole, and rain, frost and Vitals' edges easy to see over them? | forever, retail | YES on both: all 16 shots looked at. Frost is faint over the snow's middle, clear at the edges. Not judged: Screen Effects' orange Glow over the chasm's fire (at 2% in the run) | run 5 shots |

## Plan tree
Q1 no -> the lines name what collides: fix the kit's row, not the page. Q2 no -> fix from the shots. Q3 no -> the log says page, row and bars each. All yes -> one retail run, then done.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | q60c3, visualspages, both clients | Forever: 56 pass, 0 fail, no errors: Q1 to Q7. Its log also showed the game says "true" for the HDR brightness modes, read as off (turning HDR on wrote Peak needlessly): fixed, pinned in effectpages.lua | Retail, 13:45: 56 pass, 0 fail, no errors, all 21 shots looked at. But it left one game setting changed: groundEffectDensity was 256, and Graphics.lua's leftover rule (at the slider's most) noted 48 and put that back. 48 is Forever's menu most; retail's isn't known (its RAIDgroundEffectDensity is 80). The test took 48 for the player's own, so it passed. Open: retail's real menu most, and a check of every game setting before and after. Also seen, not from this run: horizonStart and farclip at 400 with graphicsViewDistance 9, already so in the log archived 2026-11-29; cause unknown |
| 2 | 2026-12-25 | q221a, visualspages controls graphics putback, both clients | Q8, grass: YES on both, 256 back as 256. Every setting: Forever 197 compared, 0 not back; retail 199, only the screenshot format and quality, which the kit itself sets and puts back after | The test's faults: it used Opacity and Line in a line never opened, so not showing the setting yet (run 1's views step had opened them); and it counted the kit's screenshot settings. Both fixed |
| 3 | 2026-12-25 | qfa3f, visualspages full, both clients | Q1 to Q8 YES on both: 58 pass, 0 fail, no errors; every shot looked at; every graphics setting as before (Forever 194, retail 196) | nothing |
| 4 | 2026-12-25 | q2288, visualspages scenes putback, both clients | Q9 YES on both, from the shots: 18 pass, 0 fail, no errors | nothing. The test's faults: SetTexture doesn't answer false for a file that isn't there, so its file lines proved nothing (taken out); it set the weather past the buttons, so Rain stayed lit in every weather's shot (it clicks them now) |
| 5 | 2026-12-25 | qd2ec, visualspages scenes putback, both clients | Q10 YES on both, from the shots: 12 pass, 0 fail, no errors; every graphics setting back (Forever 194, retail 196) | nothing |
