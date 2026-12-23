# Frames faded: anything left drawn (B139): test ledger
Goal: after the player and target frames fade in CineMode, nothing of them stays on screen (a player's report, 2026-12-22, bug list B139: "ghost shadowing remains after fade", a dark rectangle where the frames were, the bronze frame looking shadowed on its left side; she had been changing shadow settings. Version, client and addons unknown.)
Code: Style/UnitStyle.lua (row shadow 1555-1566, FramePlate 1568-1606, ns.UnitThemeArt 1610, DressShape 2487, RefreshUnitStyle 3266, inert.ViewChanged 2729), Style/StylePages.lua (ns.SetTextShadow 3724), Frames.lua (claim of theme art 20983-20993, SetHidden 20620, ns.DetachWhileFading 1152), FadeDetached.lua
Test: Dev/FrameShadowTest.lua, `/cine debug frameshadow`

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does anything of the game's player frame stay drawn after it fades, as the game's look or Crimson Vanguard (no FlareUI)? | forever | NO: shots clean (fade only, no shadow sweep) | run 1 (q3fb2); counts were wrong (secret alpha), the shots are the proof |
| Q2 | Does anything of FlareUI's player and target frames (its own round-ring style) stay drawn after the fade? | forever | NO: 4 shots clean; 41 regions of FlareUI_UF_Player read a secret alpha, so only the shots say | runs 2, 3 (q7484, q2623) |
| Q3 | Does changing ufShadow (on, none, soft, game, general) or styleShadow (on, none) with the frames faded leave anything drawn? | forever | NO on FlareUI's frames; NOT TESTED on a visible Cinematic-dressed frame (FlareUI parks the game's) | run 3 (q2623) |
| Q4 | Is a part of ours over the frames' spot but not under them? | forever | NO: 0 over both spots in all 17.5k frames, as the game's look and as Crimson Vanguard | run 4 (q3c39); run 3's scan was capped |
| Q5 | Same as Q3 with FlareUI off, as the game's look and as Crimson Vanguard | forever | NO: 21 pass; all 18 shots clean (frames up in the first shot of each look, nothing in the 16 after) | run 4 (q3c39) |
| Q7 | Does the PRD's dark backdrop stay after the bars fade (bbdeb76e, 2026-12-10)? | forever | YES, SEEN: with prdGradient/prdPowerGradient = Darker (shade), a dark gradient bar stays on the screen after the bars fade (shots 122326_060655 to _060711 against _060651); every count said 0 drawn, so the cause is a layer that ignores alpha. Suspect: UnitStyle.lua Layer/Paint, a MOD-blended texture (MOD ignores alpha). Not yet proven | run 6 (q27ed) |
| Q8 | Is it the fade layer: does gradient off remove the leftover, does gradient On (BLEND) fade away with the bars, and do the unit frames' bars with Darker leave the same bar? | forever | YES, SEEN: gradient off = clean, On (BLEND) = fades with the bars, Darker (MOD) = a dark bar stays on the PRD and on BOTH unit frames after the fade; the layer reads shown, visible, alpha 1.0 while its bar's alpha is 0 | run 7 (q5ded): shots 122326_061038/_061047 (PRD), _061057/_061106 (frames) |
| Q10 | Do the party and raid frames, with Darker, leave a bar after they fade (the fixed layer)? | forever | NO, SEEN: in a party of 2 (CompactPartyFrame), the up shot (073206) shows the green bars and all 4 faded shots are clean: Darker (073240), off (073243), On (073246), Darker again (073249). The run's one FAIL is the test: it waits for the holder CompactPartyFrame to fade (eff 1.00 for 30 s), but the game's holder is never faded, its members are (Frames.lua ~20358) | run 12 (q3a2f); run 11 (qd0f1) had groupShow ticked |
| Q6 | FlareUI on its Forever Style plate (the bronze plate of the report) | forever | NOT TESTED: FlareUI was on its FlareUI Style; it can only be switched in FlareUI's own window | runs 2, 3 |

## Run 5 reevaluation (the PRD step)
- Broke: the plan only looked at the unit frames; Blu's dark rectangle (about 100x50) could be a PRD bar backdrop, the case of bbdeb76e, whose proof shots were never of the game.
- Unknown: Q7 only (does the PRD's skin stay drawn after the bars fade, with the custom border and each border value). Blu's setup stays unknown (needs her /cine log); Q6 stays untested.
- Covers: step prd (setup, prd): the report's look, bars up then faded, drawn counts, rectangle scan, shots, then prdBorder through game/none/thin/thick/custom faded.

## Reevaluation before run 7
- Broke: the counts. Run 6 saw a leftover in the shots that every count (alpha, drawn, rectangle) called 0: a MOD-blended layer draws at alpha 0, so "effective alpha" says nothing about it. Only the shots can show it.
- Unknown: Q8 (is it the fade layer, with each gradient way on the PRD and on the unit frames), and Blu's setup (does she have a Darker gradient).
- Covers: steps prd (faded, gradient off / on / Darker, each repainted and shot, plus the layers' own report) and gradient (unit frames with Darker, off / on / Darker). A leftover with off clean = the layer.

## Plan tree
- Q5 something drawn: the line names the region and its parent chain; check whether ns.UnitThemeArt lists it and whether it ignores its parent's alpha (FadeDetached); fix at its root.
- Q5 nothing drawn: Cinematic's own look is not it with these settings; the answer is in Blu's /cine log (theme, shape, addons) or FlareUI's Forever Style plate (Q6, needs the user to switch it).

## Runs
- Run 1, q3fb2: no FlareUI, no target; counts 0 even up (effective alpha secret), shots clean.
- Run 2, q7484: FlareUI loaded (its own style), target; two false FAILs (Edit Mode Selection highlight counted: fixed with IsVisible).
- Run 3, q2623: shadow sweep and rectangle scan added; 26 pass; sweep ran on hidden game frames, scan capped.
- Run 4, q3c39: FlareUI off, one rectangle pass; 21 pass, 18 shots clean. Unit frames are not reproduced with any shadow value. Next suspect: the PRD (Q7), not covered by this test.

## Reevaluation before run 4
- Broke: the setup. Runs 2 and 3 enabled FlareUI, which hides the game's player and target frames, so Cinematic's own dressing (Crimson Vanguard, the row shadow, the shadow sweep) ran on frames nobody could see; and the rectangle scan used one cap of 6000 frames for all roots, so after the first it looked at nothing.
- Unknown: Q4 (any part over the frames' spot, outside them), Q5 (the shadow sweep on a visible Cinematic frame), Q6 (FlareUI's Forever Style plate), and what Blu's setup is (version, client, theme, shape, the shadow setting she changed).
- Covers: run 4 answers Q4 and Q5 (FlareUI off: step asis the game's look, step vanguard the theme; one rectangle pass for all frames). It cannot answer Q6 (FlareUI's style is picked in its own window by the user) or Blu's setup (needs her /cine log).

## Reevaluation before run 8
- Broke: nothing in the test; run 7 settled the cause (Q8). Run 8 checks the fix (Style/UnitStyle.lua Paint: Darker is a black BLEND layer, 2026-12-23).
- Unknown: does the Darker layer now fade with its bar on the PRD and both unit frames (Q9), and does Darker up look as dark as before (compare q5ded's up shots 061034 PRD, 061053 frames)? Retail not tested; raid frames and the tooltip not run here (Dev/GradientTest.lua shows them).
- Covers: steps prd and gradient again, the same shots; the up and faded shots answer both. Retail and raid/tooltip need their own run.

## Run 8 (q33ff): the fix
- Q9 YES, SEEN: with Darker as a black BLEND layer, every faded shot is clean on the PRD (062456, 062506) and on both unit frames (062515, 062525), as gradient off and On were.
- Not settled: whether Darker looks as dark up as before. The character changed between runs 7 and 8 (a warlock now, a different place), so the up shots can't be compared by number; read them by eye (PRD 062452, frames 062511).

## Reevaluation before run 9
- Broke: nothing in the test or the fix. Run 8 left raid frames unrun: they use the same fade layer (ns.UnitStyleSetFade), but were never faded in a shot.
- Unknown: Q10, do the party and raid frames leave a bar after the fade with Darker, as off / On / Darker (the fix, Style/UnitStyle.lua Paint)? Tooltip bar and retail are not in this run (not covered here; retail needs a retail client).
- Covers: step raid (new, RaidStep: rfGradient shade, party and raidplayers rows unticked, CineMode off then on, rectangle scan, shots, then off / On / Darker repainted). Needs a party or raid; skips if solo.

## Reevaluation before run 10
- Broke: the setup. Run 9 (q34a2) was solo, so step raid skipped: the group precondition was a --needs line the queue does not enforce, and the step skipped instead of asking.
- Unknown: Q10 (party and raid frames with Darker), still not run.
- Covers: step raid now waits (r:WaitFor) for a group before it starts, and is not hands-off; then as in run 9's plan.

## Reevaluation before run 12
- Broke: the setup. Run 11 (qd0f1) was in a group of 2 in Ironforge, but CineMode never faded the party frames: KeepRows only cleared combat/quiet/cam/enemy/friendly, and Frames.lua (PLACE_SHOW_DEFAULTS) ticks party and raidplayers in groupShow by default. The FAIL was the test, not the fix.
- Unknown: Q10 still.
- Covers: LISTS now includes groupShow, cityShow, worldShow, so the rows are unticked there too; same raid step.
