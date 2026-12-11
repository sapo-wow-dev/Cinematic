# Graphics Boost Restart graphics button: test ledger
Goal: keep the Restart graphics button only if a Graphics Boost setting needs it to show. Outcome: removed 2026-12-11 (the user's OK), none tested needs it.
Code: Options.lua (the button, "Restart graphics"), Graphics.lua (ns.GRAPHICS_PLUS), Dev/ResetCvarsTest.lua (/cine debug gfxlive)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the game's own Graphics menu ask for a graphics restart for any of our CVars? | forever | NO: GxRestart commit flag only on triple buffering, graphics API, GPU adapter, compatibility switches | Blizzard_SettingsDefinitions_Shared/Graphics.lua:1269/1398/1455/1643 (export, Wow.exe newer than it) |
| Q2 | Does each Graphics Boost setting show on screen as soon as it's written (no gxRestart)? | forever | horizonStart YES (13.9% of pixels), groundEffectDensity YES (grass, 3.2%); no-change pair 0.3%. Every one reads back at once. Shadows YES (road's shadow edge soft at 512, crisp at 4096, same after a restart); sharpening YES (all-high shots crisper before the restart already). The rest 0.4-1.5%: too close to the no-change pair to call from that spot (no water in view) | q9519, qcde3 |
| Q3 | Does a gxRestart change the picture further with all settings at their ends? | forever | The light SHIFTS: outdoors all low, road 137 -> 157, sky the same; all high 139 -> 132; in the inn all high 46 -> 55, all low 54 -> 49 (first read as "no change", wrong). Values the same. Why: Q7 | q9519, qcde3 step 3 |
| Q4 | Does writing one restart graphics by itself (GX_RESTARTED)? | forever | NO, 0 in 227 CVAR_UPDATEs | q9519 |
| Q5 | HDR settings live? | forever | not tested: needs an HDR display | left out of gfxlive |
| Q6 | Plate distance, zoom max, death grey, violence live? | forever | read back only: no still shot shows them | gfxlive step 2 |
| Q7 | Is that shift a setting that waited for the restart, or the restart itself (or time passing)? | forever | THE RESTART ITSELF: yours untouched 56.5 -> 66.9 at 3 s, 63.0 at 12 s, 61.2 at 15 s; again 67.5, 63.3; all low the same, 57.8 -> 65.8, 61.3 | q7443 step 4 |
| Q8 | If a setting: which? | forever | None: shadows, fog, reflections, particles, glow low 65.3-67.5 after a restart, yours 66.9-67.5. Clouds and sharpening were already at their low end (no change tested there) | q7443 step 4 |

## Plan tree
Q7 the light shifts as much with yours untouched -> the restart itself: button not needed for it, remove. Yours steady, all low shifts -> Q8 names the setting(s): keep the button on their tabs only, named in the tooltip. Only some shift -> same, those only.
Q2 all differ and Q3 pairs match -> remove the button and its 9 locale lines. Q2 some same but Q3 differs -> keep the button, only on those tabs, tooltip names them. Q2 some same and Q3 matches -> not visible from that spot (note which), button still not needed for the rest.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q9519) | 2026-12-11 | /cine debug gfxlive | Q4, horizonStart live, gxRestart reads back the same | Q2 per setting, Q3 outdoors: the player moved at 7.1 yd/s through 5 pairs (entityLodDist..reflectionMode) and step 3 ran in an inn; no no-change shot to say how big noise is. Test fixed since: Still() waits for standing still outdoors before each pair, setup takes a noise-floor pair |
| 2 (qcde3, requeued from qd4e6, no result saved) | 2026-12-11 | /cine debug gfxlive | Q2 grass density; Q3 the light shifts | Q7: no restart with nothing changed, and no shot for time alone, to compare with. Shadow pair had a jump in it. Step 4 added, shots retaken after a jump |
| 3 | 2026-12-11 | /cine debug gfxlive (q7443; steps 1, 4; 2 and 3 proven) | Q7, Q8 | HDR (no HDR display), clouds and reflections by eye (none in view) |
