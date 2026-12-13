# Player Frame fade at its Keep up share: test ledger
Goal: the Player Frame fades in and out over the normal fade times when your health crosses its Keep up share, though the game keeps your health secret (WoW Forever). No new setting. Bug B35.
Code: UI/PersonalResources.lua (ns.BeginSecretEase and around), Frames.lua (DrawSecretCurve, SetEntryAlpha, the pass)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Is player health secret out of combat? | forever | yes | rules forever.unithealth.group-secret, forever.unitpower.update-kind-readable |
| Q2 | Can SetAlpha take the curve's secret answer? | forever | yes | rule forever.secret-health.drives-visuals |
| Q3 | Does a hidden StatusBar keep its value between min and max, read back at once? | forever | yes | run 1 step 5, 4 plain cases |
| Q4 | With min, max and value all secret too, and is GetValue's answer good for SetMinMaxValues / SetValue / SetAlpha again? | forever | yes, no error | run 1 step 5; rule forever.statusbar.clamps-secrets |
| Q5 | Is that answer the right number? | forever | yes, each secret swatch matches its plain twin | run 1 shot 062849 |
| Q6 | How long is the game's own bar easing, and does a hidden bar glide? | forever | GetInterpolatedValue read 0.00 from the first look (0.1 s) on, shown or hidden: of no use for a long fade. Way B dropped | run 1 step 5 |
| Q7 | Does the real player frame fade so through the frames pass, and rest after? | forever | yes: hidden, half, up, half, hidden; rests after each | run 1 step 6 shots |
| Q8 | Do real health events drive it (fade in, then out at full)? | forever | yes: up after the fight while hurt (the shot), out at full (the user: smoothly) | run 2 |
| Q9 | Cost of a frame's step, garbage | forever | 4.9 us one fading, 25.1 us with 8, 0 KB | run 1 step 5 |
| Q10 | Can a secret alpha break an addon's player frame, as on 2026-11-13 (ElvUI's hook does math on it: errors, Cinematic stopped) and 2026-11-16 (EllesmereUI: put back to 0 every frame, flicker)? | forever | ElvUI's frame is never given one (NO_SECRET_ALPHA), so it doesn't get this fade. The installed EllesmereUI, DaylightUI and FlareUI don't hook their player frame's SetAlpha, and the reads found cope with a secret. Followed every frame (EllesmereUI, FlareUI) the fade dipped at a fight's start and end, at CineMode's switch and under the mouse, and a frame the addon hid was drawn: HEAD does the same; fixed in ApplyAlpha / DrawSecretCurve | code read; offline secretease.lua own |
| Q11 | ...and on EllesmereUI's real frame? | forever | yes: its own frame, 0 of 438 frames showed only our own fade, out smoothly at full. Hurt by a fall, not a fight, so our own fade and the health one at once is offline only there | run 4 |
| Q12 | The first fall after a /reload shows your health? (the user, 2026-12-13: it didn't) | forever | the code: no, since v2.1.52 (492e605c), the first UNIT_HEALTH after a load was passed over as a max health change; HEAD fails the same without the fade. Fixed, FirstMaxHealth. In game: yes, on the first health change after the reload, the health bar up | offline fallafterreload.lua; run 5 |
| Q13 | Do the Personal Resource Display's power bars, held up by their Keep up share, stay up as a fight starts and as it ends (fix 51ac8120, card 2026-12-13-power-bars-dip)? | forever | YES: our own fade part way in 7 frames as it started and 354 as it ended, the bars down with it in 0; shots half way and after show the bar fully up | run 6; offline powerbarskit.lua |

## Plan tree
Q3-Q5 yes -> the build stands: finish. Any no -> way B, the game's easing (Q6 gives its speed; chained bars if it's too short). Q7 / Q8 no with Q3-Q5 yes -> our wiring: the step's "fade / eased / changes fading" lines say which part.
Not in this run: a fight's end while hurt, hit again halfway, regen ticks, CineMode off: offline secretease.lua covers them with strict secrets. Retail: health readable out of fights, this code isn't reached there.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-13 | hrtest 5 6 7 (q3697) | Q3-Q7, Q9 | Q8: armor off and on left health full, so nothing to see (the test's fault). ISSUE "mouseover isn't working": step 6's Fade in time of 6 s was still set in step 7, so every mouseover took 6 s; offline secretease.lua: 6.2 s at that setting, the same speed with the ease as without at the normal one. Step 6 now puts the times back itself |
| 2 | 2026-12-13 | hrtest 7 (q6834) | Q8 | nothing open |
| 3 | 2026-12-13 | hrtest 7 (q41dc) | the game's frame again after the ApplyAlpha fix: up while hurt (2,702 / 3,103), out smoothly, 0 errors | Q11: EllesmereUI wasn't loaded (addons: CinematicDev only), so step 7 took PlayerFrame and passed. The test's fault: it relied on a --needs note. Steps 8-11 now load it themselves and fail at once on any other frame |
| 4 | 2026-12-13 | hrtest 8 9 10 11 (q13c2; put off once, the first try) | Q11 | Q12 is new: the user's report during it |
| 5 | 2026-12-13 | hrtest 12 13 (q21a5) | Q12 | nothing open in game; not run there: FlareUI's, DaylightUI's and FramesForever's frames, a fight's end while hurt on EllesmereUI's |
| 6 | 2026-12-13 | hrtest powerbars (q71b4) | Q13 | nothing open. The share's answer was forced to "under"; Sapo-Druid, a mob, 13 s of fight, 0 errors |

## Reevaluation before run 4
- Broke: that a --needs note gets an addon loaded, and that a PASS means the frame meant was tested. The step took whichever player frame was drawn.
- Unknown: whether EllesmereUI's real player frame stays up while hurt, with no flicker, and fades out at full (Q11). FlareUI's goes through the same every-frame path, offline only; DaylightUI's and FramesForever's are unproven in game.
- Covers: step 8 loads EllesmereUI alone, step 9 checks its frame is the one drawn, counts every frame for 4 s after the fight that shows only our own fade (the flicker, no eye needed) and asks about the fade out, step 10 puts the list back. Not FlareUI or DaylightUI: each needs its own reload and fight; the offline own mode covers their path.
