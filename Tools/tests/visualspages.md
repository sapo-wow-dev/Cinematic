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
| Q11 | Do the Weather picture's drawn rain, snow and sand (lines and discs) show in game, inside the picture, and is Rain's Throne of Thunder whole? | forever | YES, all 7 shots looked at; one sand line showed about 2 px past the rounded corner (lines have no mask) | run 6 shots |
| Q12 | With every effect off, does each weather button play its demo, end by itself, and still show its weather; does a changed setting stop it? | forever | YES, all three | run 6 weatherdemo |
| Q13 | What does a frame of a weather demo cost (up to 60 parts moved)? | forever | 0.12 to 0.20 ms, 1 to 1.6 KB, only while it plays | run 6 weatherdemo |
| Q14 | The Weather page as three rows (2026-12-26): turned on from all off, does each open, play, end by itself and start at 50%; does its last effect off turn it off; do the rows, the color dot beside its slider and More fit in real letters? | forever | YES, all shots looked at; a demo frame 0.11 to 0.19 ms | run 7 weatherrows, views |
| Q15 | In CineMode with the weather made up (ns.WeatherNow): frost only in snow and rain on the lens only in rain, at the strength set in the heaviest, half in half as heavy, gone in clear skies; the game's density held in rain and put back? | forever | YES, gone in clear skies too (run 8) | run 7 atmosphere weatherfx |
| Q16 | Did the user's own save come through the update (weatherRowsV1) as it was? | forever | YES: every effect at 50% and Heavy, as on their screenshot of the old page | run 7 update |

## Plan tree
Q15 no -> the log says the row wanted or not: not wanted: the rule words don't follow (ns.WeatherNow read elsewhere); wanted: WeatherFX.lua's Look. Hide in fights is proven offline only (effectask.lua, rainviewpagematrix.lua): the run can't start a fight.
Q11 no -> the shots say which: lines past the picture's edge: clip them by length; lines not drawn: thin textures. Q13 over 1 ms -> fewer parts.
Q1 no -> the lines name what collides: fix the kit's row, not the page. Q2 no -> fix from the shots. Q3 no -> the log says page, row and bars each. All yes -> one retail run, then done.

## Reevaluation before run 4
- Broke: that a fail seen in the offline rehearsal and on HEAD was the lab's; four of run 3's were real test faults. And that steps queued together don't touch each other: colors left the old Weather Style switch off for weatherfx.
- Unknown: do frost and rain on the lens go fully in clear skies at the Fade in set? Do Letterbox's Shape, Line and Come in change their setting? Does Hide in fights hold in a real fight? Does the page fit on retail?
- Covers: atmosphere weatherfx (after colors, as in run 3) the first; visualspages controls the second. Hide in fights: offline only (effectask.lua, rainviewpagematrix.lua), the run starts no fight. Retail: Menu Lab only, 0 findings, a run there only if the user asks.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | q60c3, visualspages, both clients | Forever: 56 pass, 0 fail, no errors: Q1 to Q7. Its log also showed the game says "true" for the HDR brightness modes, read as off (turning HDR on wrote Peak needlessly): fixed, pinned in effectpages.lua | Retail, 13:45: 56 pass, 0 fail, no errors, all 21 shots looked at. But it left one game setting changed: groundEffectDensity was 256, and Graphics.lua's leftover rule (at the slider's most) noted 48 and put that back. 48 is Forever's menu most; retail's isn't known (its RAIDgroundEffectDensity is 80). The test took 48 for the player's own, so it passed. Open: retail's real menu most, and a check of every game setting before and after. Also seen, not from this run: horizonStart and farclip at 400 with graphicsViewDistance 9, already so in the log archived 2026-11-29; cause unknown |
| 2 | 2026-12-25 | q221a, visualspages controls graphics putback, both clients | Q8, grass: YES on both, 256 back as 256. Every setting: Forever 197 compared, 0 not back; retail 199, only the screenshot format and quality, which the kit itself sets and puts back after | The test's faults: it used Opacity and Line in a line never opened, so not showing the setting yet (run 1's views step had opened them); and it counted the kit's screenshot settings. Both fixed |
| 3 | 2026-12-25 | qfa3f, visualspages full, both clients | Q1 to Q8 YES on both: 58 pass, 0 fail, no errors; every shot looked at; every graphics setting as before (Forever 194, retail 196) | nothing |
| 4 | 2026-12-25 | q2288, visualspages scenes putback, both clients | Q9 YES on both, from the shots: 18 pass, 0 fail, no errors | nothing. The test's faults: SetTexture doesn't answer false for a file that isn't there, so its file lines proved nothing (taken out); it set the weather past the buttons, so Rain stayed lit in every weather's shot (it clicks them now) |
| 5 | 2026-12-25 | qd2ec, visualspages scenes putback, both clients | Q10 YES on both, from the shots: 12 pass, 0 fail, no errors; every graphics setting back (Forever 194, retail 196) | nothing |
| 6 | 2026-12-26 | qf824, visualspages weatherdemo putback, forever | Q12, Q13: 13 pass, 0 fail, no errors; 194 graphics settings back | nothing (Q11 YES, from the shots). Retail not run |
| 7 | 2026-12-26 | q5c53, visualspages update views controls weatherrows putback; qfd23, atmosphere weatherpage stylepage weather viewdist colors weatherfx, forever | Q14, Q16 YES; Q15 but clear skies. 42 pass 4 fail, 22 pass 4 fail, no errors, 194 graphics settings back | All 8 fails the test's: the colors step left weatherStyle off, so fades took 8 seconds, not the 1 set; Fade in checked with Rain open, past the window's edge; Letterbox's picks told apart by gold, gray since 3ead0848 (4 fails, seen in the offline rehearsal and wrongly taken as offline only). Fixed |
| 8 | 2026-12-26 | q831b, atmosphere stylepage colors weatherfx; q71ee, visualspages controls putback, forever | Q15 YES, all of it; Letterbox's 12 controls all change something. 22 pass and 11 pass, 0 fail, no errors, 194 graphics settings back | nothing. Not run: retail, Hide in fights in a real fight |
