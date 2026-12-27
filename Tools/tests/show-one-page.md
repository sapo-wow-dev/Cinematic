# Interface pages, one list: test ledger
Goal: each Interface page is one list of lines, each saying when its frame shows; a click opens it. Plan: Tools/show-one-page-plan.md.
Code: UI/ShowRow.lua, ShowKit.lua, ShowPicture.lua, ShowScenes.lua, ShowPages.lua, ShowPagesMore.lua, ShowHeads.lua, ShowMouse.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Each line reads, says and writes what the old switches did; an update writes nothing? | both | YES offline | showrowmatrix.lua, upgrade-check.py |
| Q2 | Every line opens, its controls write their own settings only? | both | YES offline | showpagesmatrix.lua |
| Q3 | In the real game: every page and line draws, nothing over anything? | both | YES, both; Tooltips and Cursor were off, so only their way to turn on was seen | run 1 pages, every shot opened |
| Q4 | How long does a page's first open take? (offline 2-23 ms) | both | Forever 12-44 ms, retail 11-64 ms, once per page a session | run 1 pages |
| Q5 | Opening everything saves nothing? | both | YES | run 1 nothing |
| Q6 | Never and Always on a line move its frame in CineMode? | both | YES, alpha 0 and 1 | run 1 answers |
| Q7 | Old page names and /cine find still land on the line, in sight? | both | YES; but the glow was behind the chips on Nameplates (level fixed at the page's + 10) | run 1 names, shots |
| Q8 | The game's two chat bubble options are the player's again? | both | YES | run 1 bubbles |
| Q9 | From run 1's shots: the minimap picture's ground, no bare spell numbers under Except, Tooltips and Cursor turned on, the glow over a found chip? | both | YES from the shots; the Cursor page itself was under its Experimental warning (not accepted on these accounts), seen offline only | run 2 fixes, all 12 shots |
| Q10 | "Over X%" by a number the game hides: does its turned-around curve answer right, two powers at once too? | both | YES: every square like its plain twin, Maelstrom at 0 (retail) and energy at 100% (Forever) | run 3 powers, shots |
| Q11 | The resource lines, gold side, "now" arrow and picture moment draw right; the arrow stands at a hidden number? | both | YES; the arrow stood right at 0% Maelstrom, 100% energy, 81% mana, all hidden | run 3 powers, shots |
| Q12 | A real fight: the player frame gone at rest, up while there's some Rage or Maelstrom, gone again at 0? | both | Retail shaman YES: gone at 0, up in the fight and 32 s after with Maelstrom left; the end at 0 again not waited for. Forever druid: up with mana under 95%, right, but mana never got back over it, so never seen gone | run 3 spend, shots |
| Q13 | The three buttons under the picture (2026-12-26): all 24 mixes right on every page, the words inside their button, nothing moves, nothing saved? | both | YES offline on both (showpicturebuttons.lua, Menu Lab in six languages) and in game on Forever; retail not run in game | run 4 buttons, shots |
| Q14 | The user's changes: no Cities button, a fight keeps the place behind, the open world is Hyjal's loading screen: does it load and look right? | both | YES in game on Forever and offline on both; retail not run in game | run 5 buttons, shots |
| Q15 | The Cursor page without its warning (2026-12-26): never turned on reads off, one click turns it on, chips, a rule, icons, More draw right in real letters and art; its picture keeps time and stops when shut? | both | YES offline (cursorpage.lua, Menu Lab); YES in game on Forever, all 5 shots opened; retail not run in game | run 6 cursor, shots |
| Q16 | Nameplates & Names rebuilt (2026-12-27, Tools/plates-names-clearer-mock.src.html): who shows on folded sections, one section open, one state per spot, Enemy distance Any? | both | YES offline (platesclearer.lua, enemyanydistance.lua, Menu Lab in six languages) | offline |
| Q17 | Its three bodies in game: all load, stand on their ring, nameplate and words clear of them, a click targets? | forever | All load, clicks target, nothing past the picture. The innkeeper's name was over her face, the friend's bar on her head, the cat's words over its face: sizes set from the shots, seen right | run 7, run 8, shots |
| Q18 | Which NPCs for the friend and the animal? | forever | 376 (priestess) and 6368 (cat) stay. 928, 5497, 5479, 4138 load nothing the first time; 5515, 721, 1412, 620, 69 load | run 7, last shot |
| Q19 | What do three 3D bodies cost while the page is open? | forever | 38.5 and 39.5 ms a frame with, 37.8 without (in Stormwind): about 1 ms at most, in the noise. A click paints in 0.58 ms | run 7 |

## Plan tree
Q17 no -> that body's h, high or facing in BODY (ShowHeads.lua), from the shot. Q18 -> the best of the 11 in the last shot, its height set from there.
Q19 over 1 ms -> the two you aren't pointing at stand still. All read from run 7.
Q3 no -> the line named in the log: its body's height or its cell's spot, from the shot. Q4 over 100 ms -> bodies in smaller steps
(ns.PageBuildStep). Q6 no -> /cine why on the frame, the row's fold. Q7 no -> ns.ShowPageOfOld's list. All in run 1.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-26 | showpages (q2241, both) | Q3-Q8: Forever 53 pass, retail 49 pass, 0 fail, 0 errors | Q9: the shots showed a black minimap picture, spell numbers Forever has no name for, a glow behind its chip; Tooltips and Cursor were off in the user's settings and the test didn't turn them on |
| 2 | 2026-12-26 | showpages fixes (qeed4, both) | Q9: 9 pass, 1 fail on each, 0 errors. The fail was the test's: it looked for the first find's glow at 1.5 s, before the page had settled; the shot a second later shows it over the chip | nothing to rerun: the test now waits for ns.findSettledAt |
| 3 | 2026-12-26 | showpages powers spend (q4420, both) | Q10-Q12: 3 pass on each, 0 errors | Forever's frame going away at the end: the test took a druid at 81% mana as "at rest"; it should wait for a full bar first. Not rerun: the squares show both answers there |
| 4 | 2026-12-26 | showpages buttons (qc7d8, Forever) | Q13: 21 pass, 0 fail, 0 errors; 16 pages, slowest click 2.6 ms, nothing saved; all 7 shots opened | Cursor's camera button drawn in game: the page was under its Experimental warning, so its checks passed but the shot shows only the warning. Offline only |
| 5 | 2026-12-26 | showpages buttons (q9074, Forever) | Q14: 21 pass, 0 fail, 0 errors during it; Hyjal loads, the same in a fight and out; slowest click 4.7 ms, nothing saved; all 8 shots opened | Cursor's camera button, as in run 4 |
| 6 | 2026-12-26 | showpages cursor (q725f, Forever) | Q15: 14 pass, 1 fail, 0 errors; the picture 0.0043 ms a frame, gone 3.3 s after it stops. The fail was the test's: it measured the tag against the page's canvas, and the tag is in the top line over it; the shots and an offline probe show nothing under or over it | nothing to rerun: the test now measures against the window and names what it finds |
| 7 | 2026-12-27 | showpages bodies (q37bf, Forever) | Q17-Q19: 25 pass, 1 fail, 0 errors; all 11 shots opened. The fail was the test's: two scales compared | The new sizes: run 8 |
| 8 | 2026-12-27 | showpages bodies (qf8b7, Forever) | Q17: 15 pass, 0 fail, 0 errors; all 5 shots opened: names and bars clear of every head, the cat clear of its words | nothing; retail not run in game |

After run 5 (2026-12-26): Hyjal was blurry in game (a 512 pixel file), so the user put Dark forest (LoadScreenEnviroment) back behind the open world. Not run again in game: run 4's Low health shot shows that picture behind the same buttons.
