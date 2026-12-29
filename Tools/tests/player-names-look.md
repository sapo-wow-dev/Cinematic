# Players' names, color and size: test ledger
Goal: why some players keep the game's name look in CineMode, and why sizes still change with distance after a reset or with Name Style off
Code: Plates/NamePage.lua (ROWS.size, Record, ColorWrites), Plates/NameRowLook.lua (Resolve, KindRow), Plates/PlateParts.lua (Solve, DrawName), Effects.lua (ns.plates.FarStep, FarWanted)
Report (2026-12-28, client and version not given): distance and size can't be turned off; they stay after Reset page, the page off and a reload; colors reach some players, others look like Blizzard's.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does a color on Friendly players reach all their names we draw? | both | by code YES, but recent allies keep their own light blue | NameRowLook.lua Resolve, ROW_DEFAULTS |
| Q2 | In a crowd, is any name of ours another color? Who has the game's name? | forever | No name of ours was another color (39 of 39, 40 of 40). Players without a plate have the game's blue name, close ones too, huge near and tiny far; who has a plate changes | q2a54, all 5 shots |
| Q3 | Does a longer nameplate distance bring more players under our look, with the 40 plate cap? | forever | NO in a crowd: 40 plates at 60 yd and at 100. Fewer yards should help near players (25 yd took a crowd to 27 plates, q38a9): not tested with colors | q2a54 reach |
| Q4 | What does Reset page give for Far names? | both | 67% (far names still smaller) | Core.lua DEFAULTS.plateNameFarStep, NamePage.lua Record |
| Q5 | At Far names 100%, are near and far names one size? | forever | YES: 20 and 20 px; at 67%: 20 and 14 px | q2a54 sizes |
| Q6 | With Name Style off, do names still change size with distance? | forever | not seen here: 19 to 21 px, near and far, but this character's own nameplateMinScale is 1 (the game's default is 0.8). Players with no plate still change with distance | q2a54 sizes |
| Q7 | Hide Blizzard's player names on: are the game's names gone, ours still drawn, and yours back with CineMode or the switch off? | forever | YES; every state offline: nevernamesmatrix, 864 a client | run 5 (qf6d4) |
| Q8 | Does each control on Size and distance do what it says? | forever | NO, five don't (offline, below) | Tools/offline/namesizeuse.lua, 2026-12-29 |
| Q9 | With Name Style off, is anything of ours still sizing names? | forever | by code and offline NO: the plate settings we hold are let go in every such state (farnamesmatrix, 32 cells). What's left is the game's own (Q6) | farnamesmatrix |

## Every size control, by its own click (offline, 2026-12-29: letters measured on a stand-in plate at 5 and 40 yards; not yet in game)
Screen 1440, UI scale 0.64 unless said. Start: Size 20, Far names 67%, Never smaller 14 (holds only what distance takes off), Never bigger 24.
| Control (saved key) | One size (`fixed`) | Follow zoom (`zoom`) | Exact pixels (`flat`) |
|---|---|---|---|
| Names are (plateNameSizeBy) | 20 near, 14 FAR: not one size | 24 zoomed in to 12 at zoom 15; far smaller too | 20 and 20 at zoom 4, 1440, UI 0.64 (every screen and scale since: namesizeuse) |
| Size (plateNameSizePx, on Name) | 40 draws 24: held by Never bigger, unsaid. UI scale 1: 33 | the same | right: 40 draws 40 |
| Far names (plateNameFarStep) | 80% and 100% right; under ~70% nothing more: held by Never smaller. UI scale 1: nothing under 82% (REACH.FLOOR isn't corrected for the UI scale) | the same; zoomed out nothing at all (12 and 12) | grey |
| Never smaller (plateNameMinPx) | right (25 lifts all to 25) | right | grey |
| Never bigger (plateNameMaxPx) | right, but it also caps Size | right | grey |
| Close raise / Far raise (plateNameCloseY / FarY) | BOTH move every name, near and far (0: 30 px and 13 px up); their start reads -45 and -38 for no raise | by the zoom, near and far alike | as One size |
| Hide delay, Fade time | not sizes: when a name out of sight goes, how fast | | |
Preview: right at 1440 for near and far; wrong on other screens (says 20 where a 1080 screen draws 15, a 2160 one 24), and it moves Close raise and Far raise apart.
Mock, OK'd by the user 2026-12-29 ("build it"): Tools/names-size-mock-build.py > Tools/style-lab/out/names-size-mock.html.

## Built 2026-12-29, proven offline
- Names are: One size (`flat`; the old One size with Far names 100% reads so too), Smaller far away (`fixed`, the default), Follow zoom. Size and Far names under it; Never smaller, Never bigger, one Raise, the fades in More.
- The control moved last wins, in one Undo step (Never bigger goes up with Size, and so on). Size says the pixels drawn on this screen (ns.NamePxShown).
- `plateNameSizeFree`, off till a size control is moved: then FLOOR no longer stops Far names at UI scale 1 or on 4K. Nobody's names change with the update: namesizekept.lua, 82,944 mixes the same in HEAD 6f6f07b7 and here.
- Preview: four people at 5, 14, 24, 40 yards, a Camera slider, each name as the plates' own Solve gives it (ns.NameDrawnAt).
- Offline: namesizeuse forever (every control by its own click, five screen and UI scale pairs, preview against the plate).
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q10 | Does every size control draw what the preview says on real names, near and far? | forever | NOT at first (qe65e): a name already on screen kept its old letters' measure when Size changed by under 2x, and drew wrong till its plate went (8.4 px, not 12). Fixed in DrawName (rebased); shown and proven offline by namesizeuse's live moves (169 wrong before, 0 after). In game after the fix (qaec5): YES, 13 cases, 31 to 40 names each, one name off (7.5 px, not 12, in one case, as the count went up by one: likely a plate growing in; not proven) | namestylepage sizes |
| Q11 | After Reset page, Name Style off and a /reload: is anything of ours held, and what do the game's own names do at its default plate scale (Q6)? | forever | nothing of ours is held (qe65e, before and after the reload). The game's own names are 16.8 to 21.0 px at its defaults, 18.9 to 21.0 at this character's: theirs do shrink far away. Reset page put every setting back, but names on screen kept wrong sizes: Q10's bug | namestylepage reset, reloaded |
| Q12 | Does the built page fit and look like the mock in game? | forever | YES (qe65e: 91 views, 0 wrong; 22 shots opened) | namestylepage views, controls |
| Q13 | How big are the game's own names by the camera's distance? (The preview draws 350 / yards px on 1440: 36 px where a body was 305 px high, 56 px close, about 8 px far, off shots 122926_085201 and _085205) | forever | YES, measured: 325 / camera yards px on 1440, 11 of 13 names 3 to 30 yd off within 5% (313 to 332; two read 370) | run 8 (q77b1), heads |
| Q14 | Do the Distance and Crowd views, and the switch on this page, look right in the game's own letters? | forever | offline YES: namesizeuse (every kind, 6 ranges, the game's names on and off, the switch, 3 cameras), six languages. Run 8: letters, words, buttons and the switch right; NO figures and no dashed line: their frame was on the stage's own level, under its backdrop. Moved up one: run 9, figures drawn in both views | runs 8, 9, crowd |
| Q15 | Do nameplates really come up past 45 to 60 yards when the setting says so, to 100? | forever | NOT to 100: 4 NPC plates at 20 yd, 13 at 45, and the same 13 at 60, 80 and 100, with two NPCs ~75 yd off (by their name size) on none. It stops near 45: with the range at 100 an NPC's plate gone at 42 yd, back at 38 (run 10); players' at 60: none past 44.4 yd from the camera (run 8). Slider and line end at 45 on Forever; a higher setting stays and shows as 45. Rule forever.plate.range-stops-at-45 | runs 8, 9 (far), 10 (qcb1d, reach) |
| Q16 | Does the range line, its ground, words and lock look right, and does Nameplate range write once and Undo? | forever | offline YES: namesizeuse (every kind and range, the line dragged from end to end, fights, Reset page, closed mid-drag). In game YES: 60 while dragged, 25 let go, 60 after Undo; looks as the mock. Fixed after: the line 1 px or none by its place (run 10: whole everywhere), the lock too dark (run 10: still dim; laid on twice since, not seen) | runs 9, 10, crowd |
| Q17 | Blizzard's names in CineMode, a switch a kind (2026-12-29, in place of Hide Blizzard's player names): each switch holds its own kind's names off and no other's, yours back with CineMode or the switch? | both | YES offline, 2592 states a client (nevernamesmatrix.lua); Name Style's switch goes by the kind in its picture (namesizeuse.lua). In game on Forever: YES, all 5, each alone and together, and yours back with CineMode off; Retail not run in game | q62af (66 pass), its shot opened |

## The range as a line, built 2026-12-29 (the user: "Build it")
Mock: Tools/names-range-mock-build.py. Distance: people stand at 5, 15, 30, 50 and 80 yards; the line is the range, dragged (P.range, the picture alone; one write let go), the ground past it brown with a lock and "Blizzard's names", or "Hidden". Row: Nameplate range, players' or NPCs' by the kind picked (nameplatePlayerMaxDistance, nameplateMaxDistance; ns.PlateWithin's SetRender, so its notes, Graphics Boost and Reset page hold). Nameplates & Names' two "Render" sliders are "Nameplate range: ..." now. Retail: only that name.

## People with no nameplate, built 2026-12-29 (the user: "Build it")
Mock: Tools/names-beyond-mock-build.py. Distance has one more past the player's own nameplate range and a line at its end; Crowd has 12, six of them without. Theirs are brown, with the game's name or none. Hide Blizzard's player names is on Size and distance too (the same setting, still off to start; Reset page puts it back). /cine find still opens + More. Retail has the switch alone.
nevernamesmatrix fails 6 a client in this checkout: another session's Effects.lua (HEAD with these files: 864 pass).

## Reevaluation before run 8
- Broke: "the preview shows every name you see": it left out everyone without a nameplate.
- Unknown: Q13 (the shots gave no distances); Q14's real letters, the redrawn figure's tint, clipping over the slider.
- Covers: heads logs each unit's camera distance by its plate's scale, then shoots the same units with the plates off at zoom 2 and 8; crowd clicks both views and the switch, a shot each, and the camera at 0 and 15.

## Reevaluation before run 9
- Broke: run 8 passed every check with no figure on screen: the checks asked IsShown and counts, never what is drawn over them.
- Known now: Q13's size; the page 0.75 ms a view; the letters.
- Covers: crowd: a verdict on the figures' level, the same shots, the range line at 20, 70 and 100, the slider let go and undone; far: NPC nameplates counted at 20 to 100 yards and back.

## Reevaluation before run 10
- Broke: "nameplates come up as far as the setting says": nothing more past 45.
- Unknown: where they stop (Q15), so where the slider and the line should end.
- Covers: reach: one NPC's plate lost and back as you run 80 yards out and back, by your own place; crowd again for the line's and the lock's look.

## Plan tree
Q2 none in another color -> the rest are players with no nameplate (past 40 yd, over the ~40 cap, unflagged enemies): the game's own names. Some in another color -> the log names the row: a bug, fix there.
Q3 more -> Render: Players up is the workaround for color. No change (the cap) -> say it's a game limit.
Q5 same -> Far names 100% is the answer for sizes. Not the same -> a bug in Solve or the measure.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q2a54) | 2026-12-28 | /cine debug playernames | Q2, Q3, Q5 (3 pass, no errors) | Q6 at the game's default plate scale: the test kept this character's own. Retail: not run |
| 2 (qf0d9) | 2026-12-28 | /cine debug playernames | nothing: stopped after 11 s | the test's fault: it waited for a city crowd before any check, and the character was in Elwynn. Now split: "hide" runs anywhere, "street" alone needs the crowd |
| 4 (q51d1) | 2026-12-28 | /cine debug playernames | Q7 in part: switch off, the game's setting is 1; the switch is there with + More open | the test's fault: r:Overlaps got the label's words, not its frame, a Lua error in game that offline skipped. The kit now refuses words offline too, and "hide" plays whole offline (it was marked gameOnly without need) |
| 5 (qf6d4) | 2026-12-28 | /cine debug playernames | Q7 YES (16 pass, no errors, 3 shots opened): Stormwind, 31 of our names before and after, no blue name left | Retail: only offline. Q6 at the default plate scale |
| 6 (qe65e) | 2026-12-29 | /cine debug namestylepage views size controls sizes reset reloaded cost | Q11, Q12; Q10 found a bug of ours (29 pass, 7 fail, no errors) | the fix has to be seen in game. Offline missed it: every check took the name down and up between changes |
| 7 (qaec5) | 2026-12-29 | /cine debug namestylepage sizes reset reloaded | Q10, Q11: sizes right on names on screen and after Reset page (21 pass, 1 fail, no errors; 10 shots opened) | nothing. The much bigger names in the shots are the game's own, on players with no nameplate: hidePlayerHeadNames |

## Reevaluation before run 4
- Broke: run qf0d9 assumed the player stands in a city; every check sat behind the crowd wait, though the setting, the page and CineMode on and off need no players.
- Unknown: Q7 in three parts: the game's setting goes to 0 and back in the real game; the switch shows on + More, covers nothing and answers a click; in a crowd the blue names go and ours stay. Not asked: retail, Q6 at the default plate scale.
- Covers: hide answers the first two anywhere; street the third, only in a crowd (skipped elsewhere, then it stays open and is said so).
