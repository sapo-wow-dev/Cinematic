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
| Q20 | Distance's button in the picture: do the 3D bodies get smaller in place when only their height is set, and what does a click cost? | forever | NO with the height alone: heads cut off (rule forever.playermodel.sized-by-diagonal). Both sides by the same number: YES, whole at 20 and 40 yd. A click costs 1.12 ms at most | runs 9, 10 |
| Q21 | The gnoll standing up at rest: whole, as big as its place, its feet on its ring? | forever | SetCamDistanceScale(2) in a frame twice as big: whole, but 1.3 times as big and off its ring. Measured: 105 high crouched and 117 standing at the size 130 x 86 gave, so that frame always cut its mane and feet. A taller, narrower frame (77 x 106, the diagonal 0.84 of it): YES, whole crouched and standing, feet on its ring at every distance; standing up, its ears just touch its name | runs 11, 12 |
| Q22 | A Horde character's own friend and innkeeper (2026-12-27, the user: a human there doesn't read as friendly): who loads, by number or by display, how big, clear of their name; the same innkeeper in Controls? | forever | All 11 load, but an NPC the game hasn't met shows nothing till asked for a second time (rule forever.playermodel.setcreature-asks-twice); by display they load too. On the page and in Controls whole, names clear. Who is shown for whom: YES offline on both (hordepeople.lua) | run 13, shots |
| Q23 | Asked again (ns.AskForModel), does a never met NPC come by itself on the page? The troll's hair whole in 120 x 104 (cut flat at 130 x 91)? | forever | YES, 7 of 7 after 0.52 s. The troll NO: her mohawk and feet are longer than 104, and whole she'd reach her nameplate. The tauren (3032) instead, 82 high and 65 wide in run 13's shots; not seen on the page yet | run 14, shots |
| Q24 | The list beside each person (2026-12-27, Tools/names-preview-pick-mock.src.html): are the 18 NPCs who we say they are (name, title), whole and standing on their ring at 130 x 87? | forever | All 18 load, whole, on their ring, the names right. Titles: 3518 is a Baker, 1444 has none, 3356 is a Blacksmithing Supplier. None found with "repair" in its title: weapon sellers 5509 and 3361 wear Name Style's sample "Repair Vendor" | run 15 who, shots |
| Q25 | Its words whole and inside the picture, its arrow in place, the list opens on a click, as at first once the page closes? | forever | List opens, as at first once closed: YES. Words: all but "Professions", cut beside a broad orc (one long word can't wrap in 69.5). Now smaller letters, a break after a hyphen (ns.FitWords). Run 16: "Professions" whole on both sides, the French and German longest too; "Estalajadeiros" still cut at 0.80 (smaller letters aren't narrower by just as much), now measured at each size: YES, all whole | run 15 who, run 16 whofit, run 17 whofit |

## Plan tree
Q24 no -> that NPC's number in CAST (ShowHeads.lua) from the spares' names in the log; cut or too wide -> its width there, from the shot.
Q25 no -> the words' width or the arrow's place, from the shot.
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
| 9 | 2026-12-27 | showpages distance (q596f, Forever) | Q20: 14 pass, 0 fail, 0 errors, but its 3 shots at a distance show every head cut off: the test only read the frame's height. Also a title drawn over its NPC's face when the name shows too | The fix (both sides, two-line names higher): run 10. The test now compares the frame's shape |
| 10 | 2026-12-27 | showpages distance (q00a9, Forever) | Q20: 14 pass, 0 fail, 0 errors; all 4 shots opened: bodies whole at 20 and 40 yd, the title clear of the face | At Any the gnoll's idle move, standing up tall, reaches past its frame's top (its size there is as it was before); retail not run in game |
| 11 | 2026-12-27 | showpages distance gnoll (qe3bf, Forever) | Q21: 26 pass, 0 fail, 0 errors; all 7 shots opened: heads whole, but the gnoll too big and beside its ring. The poses side by side gave its real measures | The size and place: run 12, no camera call |
| 12 | 2026-12-27 | showpages distance gnoll (q13e7, Forever) | Q21: 26 pass, 0 fail, 0 errors; all 7 shots opened | nothing; in one passing move a paw's edge is still cut; retail not run in game |
| 13 | 2026-12-27 | showpages horde (q602f, Forever, an Alliance paladin) | Q22: 14 pass, 0 fail, 0 errors; all 8 shots opened | Q23: the fix came from this run's log |
| 14 | 2026-12-27 | showpages nevermet (q31e7, Forever) | Q23: 9 pass, 0 fail, 0 errors; both shots opened. Doras, Gornek and Orgrimmar Grunt are the game's names | the tauren on the page: chosen from this run's shots |

## Reevaluation before run 4
(Run 4 of the session "Distance preview option", run 12 here.)
- Broke: run 9's test read the frame's height and not the body in it, so it passed with every head cut off. Run 11 took Follow Turns' SetCamDistanceScale(2), proven for your own body only, as true of a gnoll: it came out 1.3 times as big and beside its ring. Both are in the engine rules now.
- Unknown: is the gnoll whole, crouched and standing, in a 77 x 106 frame? Are its feet on its ring at each distance? Is it clear of its name while crouched, and how far into it does it reach standing up? Nothing else about the distance button is open on Forever; retail is not run in game.
- Covers: all of it. Step gnoll shows its moves in the old frame and the new one, on a line where the ground is and under its name's real height. Step distance shows the page itself at Any, 20 and 40 yd. The numbers come from run 11's measured shots and the diagonal rule run 10 confirmed, with no new game call.

After run 5 (2026-12-26): Hyjal was blurry in game (a 512 pixel file), so the user put Dark forest (LoadScreenEnviroment) back behind the open world. Not run again in game: run 4's Low health shot shows that picture behind the same buttons.
