# Name Style page rework: test ledger
Goal: the rebuilt Name Style page draws right: stage, four tabs, color bars, ruler, pixel sizes, class-color warning, migration, and nothing colliding.
Code: Options.lua (Look tab), Style/Studio/Frames/Names.lua, Plates/NameRowLook.lua, Migrations.lua

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 q0a7 | 2026-12-18 | namestylepage | page builds, sizes, ruler, warning | color bar and migration checks were the test's fault |
| 2 q7bf2 | 2026-12-18 | namestylepage | color bar, migration | passed 13 while shots showed touching/overlapping names: the test never measured geometry |
| 3 q73bb | 2026-12-18 | namestylepage | collision audit found: 20 px names fit only at 0.87 in 4 columns; tab "collisions" were an invisible row-wide hit button; scale check read a stale scale | test bugs (hit area, stale scale), stage layout |

## Reevaluation before run 4
- Broke: "a count of names proves the page draws right" (run 2), then "every Button is something drawn" (run 3: row-wide hit areas).
- Unknown: whether 3 columns fit true-size 20 px names at this screen and at scale x0.6/x1.5; whether any real collision exists on the tabs once hit areas are ignored; the shots of the other tabs and kinds; Retail (not asked).
- Covers: step stage (sizes 6/20/50/80, second line 60, two scales, Steps.Collisions + true-pixel check); step tabs (every tab of Default, Friends, Hostile); ruler and popup audited; all shots opened by hand after the run.
| 4 qc69b | 2026-12-18 | namestylepage | tabs: 0 collisions on all 10 tab states; ruler/popup clear; scale x1.5 true 20 px | 20 px still fit 0.87 in 3 columns (cause unknown: fitInfo now logged); a larger Size did not grow the stage (fit shrank them: design flaw, stage now makes room instead); color-bar check hit a frame with no name; ruler audit root was the hidden Look host |

## Reevaluation before run 5
- Broke: "shrink to fit" as the answer for wide names (it hides Size changes); "any sibling frame counts" for the color bar.
- Unknown: why 20 px needs fit 0.87 in 3 columns (stage width? widest name?): fitInfo logs wide/stage/cols/cell; whether the taller stage reflows the settings card under it without overlap at 50/80 px; what the bar sat on.
- Covers: step stage (fitInfo + Collisions at 6/20/50/80/second 60/two scales: the tall stage must not collide with the Applies-to row below, so the audit root there is the whole page); step size (stage grows); colorbars (rects logged).
| 5 qc3f1 | 2026-12-18 | namestylepage | 45 pass 0 fail: names true size at every size (20/50/80 px), 3/2/1 to a line, the page under follows, no collisions on any tab; color bar clear | shots (opened by hand) showed the stage card narrower after the scale sweep: the page's FitPreview re-fits width on a scale move and the test never re-fit it; the stage's own height was fought by FitPreview's fixedHeight 230 |

## Run 6 (confirm, not a reevaluation: the last build change is fixedHeight)
- stage.fixedHeight set to the height it needs; test re-fits after the scale sweep and checks width stays the same at every size.
| 6 qd582 | 2026-12-18 | namestylepage | 49 pass 1 fail: the stage keeps 607 wide at 6/20/50/80 px | the scale sweep scaled the STAGE alone: the page's own fit left it 480 wide afterwards (not what a player can do) |

## Reevaluation before run 7
- Broke: "SetScale on the stage stands in for another UI scale" (it breaks the page's own layout; no player can do it).
- Unknown: the zoom math at other UI scales (named 20 px = 20 px on screen at window scale x0.6 and x1.5); the stage back to its width after the window is scaled and restored; the shots of the stage at both scales (read by hand).
- Covers: step stage scales SettingsPanel (the whole window, as a UI scale does) and checks true size, collisions and the width afterwards; nothing else changed since run 6 (49 pass), so the other steps repeat as proof of the full set.
| 7 q? | 2026-12-18 | namestylepage | 49 pass 1 fail: true 20 px at window scale x0.6/x1.5, no collisions; stage stays 480 wide after the window scale is put back | the page's own fit gives 480 (not 607) afterwards: cause unknown; geometry now logged, plus a close/open recovery check |
| 8 q? | 2026-12-18 | namestylepage | 48 pass 2 fail: the stage stays 480 wide after a window scale and after close/open: the page's FitPreview takes width from a 1-unit-wide parent | build 3x3 (user: "too tall"): fixedWidth 590, fixed 3 rows, cell height from the screen (76 px), shrink + chip |
| 9 | 2026-12-18 | namestylepage | the 3x3 build: 590 wide at every size and after the window scale / close-open, 3 columns, 3 cells tall, chip only while shrunk, no name on its label | |
| 9 q? | 2026-12-18 | namestylepage | 17 pass 2 fail: 20 px true size in the new cell (wide 145 of 172, block 34 of 35) | Lua error at the chip (tonumber of a two-value return: my bug, a run lost mid-step); stage 607 not 590: StyleEditorPage's own LookCStage cleared fixedWidth after mine (now set again after it) |
| 9 q? | 2026-12-18 | namestylepage | 17 pass 2 fail: 20 px true size in the new cell (wide 145 of 172, block 34 of 35); 3 columns, 3 cells tall at 20 and 6 px | Lua error at the chip (tonumber of a two-value return: my bug, stopped the step); stage 607 not 590: StyleEditorPage's own LookCStage cleared fixedWidth after mine (set again after it now) |

## Reevaluation before run 10
- Broke: "a run that errors mid-step still tells me the rest" (it stopped at 6 px, so 50/80 px, both window scales, the tabs, color bar, ruler and migration did not run); and "fixedWidth set at creation sticks" (the editor clears it).
- Unknown: stage width 590 at every size and after the window scale and close/open; 3 columns and 3 cells at 30/50/80 px and both window scales; the chip text and place while names are shrunk; every shot of the new stage by eye; and all the steps after the stage (tabs, color bar, size, ruler, class-color, migration) on the new build.
- Covers: step stage answers width, grid and chip at 20/6/50/80, second line 60 and both window scales; the later steps repeat unchanged as the full set on the new build; shots read by hand.
| 10 q834f | 2026-12-18 | namestylepage | 66 pass: stage 590 at every size, chip only while shrunk | the chip's verdict for the second line not in the run (the game had loaded the test before my edit) |
| 10 qcab4 | 2026-12-18 | namestylepage | 62 pass 4 fail: stage 607 on first open (fixed: width held in stage:Refresh), a test bug at 30 px, ruler label slack | |
| 11 q9396 | 2026-12-18 | namestylepage | 67 pass 0 fail: chip says "Second line ... shown smaller" when the line is what is shrunk; all seven steps marked proven | |
| 12 q5a0d | 2026-12-18 | namestylepage | scroll step: held stage pins at 160 px down; settings card 590 wide at x 1222 unheld, 618 wide at x 1208 held (14 out each side, 2 px from the view's edge): host:StageEdges returns the margin once the stage is off its spot | the fix (keep the last measured edges) |

## Reevaluation before run 13
- Broke: "the pinned stage only covers the card's top left"; it also changes the card (28 wider, 14 out each side).
- Unknown: that the card keeps its width and sides at every scroll after the fix; that the other Look C pages that pin (Nameplate Style and others using lookC) do not change; the shots by eye.
- Covers: step scroll checks the card's left and right against the top at five scrolls and the Size tab, with a shot each; other lookC pages by the offline stylestudio check (8211 pass) only, in game not covered.

## Audit before run 13 (the user: "re audit tests")
- Missed: every earlier step looked at the page unscrolled; none scrolled, so the pinned stage's card change (q5a0d) was never seen, and nothing checked the card's sides at all, only text on text.
- Added to step scroll (run 13): the card's sides 6+ inside the view, the rows 6+ inside the card, the card's sides the stage's when not held, the card's sides unchanged when held; swept on Default's Name tab, its last tab and Friendly players, at the top, 40/160/400 down and the bottom, a shot each.
- Not covered: the Position tab's own scroll length, other lookC pages that pin (Nameplate Style), a gamepad, retail.
| 13 q2af6 | 2026-12-18 | namestylepage | 9 pass 0 fail: the card's sides 1222.3 to 1812.3 at every scroll, held or not (the fix works); shots read: Look tab clean | Size tab after the stage was held: shot 135210 shows the whole stage drawn over the ruler and Size rows, and the game's "preview staying over the rows" line; cause not known |
| 14 q7e79 | 2026-12-18 | namestylepage | 52 pass 4 fail: the stage is visible on the Size tab (held or not, at the top and 120 down), parent a shown Frame | whether it is visible on the Size tab before any scroll (could be the design, or run 10's clean Size shot hid it); which frame holds it: now logged |
| 15 q7676 | 2026-12-18 | namestylepage | 53 pass 3 fail: unscrolled, the Size tab is clean (stage parent = the Look tab's frame, not visible; shot 135906 clean); after the stage was held then dropped it is visible on the Size tab (shot 135952: the stage over the ruler and rows) | cause: Drop put the stage back on pin.home (the page, captured before the tab adopt), not on the Look tab's frame; fixed in StylePages.lua (pin.back, hooked OnHide/OnShow) |

## Reevaluation before run 16
- Broke: "the stage shows on the Size tab by design or from the start"; it is only after a hold/drop (Drop's parent was the page).
- Unknown: that the stage is hidden on the Size tab after a hold, picked while held, at the top and 120 down; that picking Look again brings it back (held if scrolled); that other Look C pages with tabs are unchanged (offline only; no sticky offline test).
- Covers: step scroll's Size tab checks (picked while held, at the top, 120 down, Look again) with shots; other pages not covered in game.
| 16 q6369 | 2026-12-18 | namestylepage | 30 pass 13 fail: Size tab clean unscrolled, picked while held, at the top and 120 down (the fix reads right), but the run was on the Names SHOW tab (shot 140523), so no stage, never held, and 11 card checks read the wrong page | test bug (setup): OpenOptions opens the tab last picked; Page() now calls ns.ShowHubPage("Name Style") |
| 17 qbb6b | 2026-12-18 | namestylepage | 55 pass 0 fail: held band inside the view at every scroll, card sides constant, Size tab clean unscrolled / picked while held / 120 down, Look tab again back; shots 140927, 140958, 141001 read clean (the rest not opened one by one). scroll step marked proven | not covered: Nameplate Style and other lookC pages that pin, gamepad, retail |
| 18 qb3f6 | 2026-12-18 | namestylepage | FULL run: 122 pass 0 fail, all 8 steps, errors +0, blocked +0, console 0 errors | shots (33) not all opened; other lookC pages, gamepad, retail not covered |

## Reevaluation before run 19 (the Size tab rework: the user's "Size by changes nothing you can see", full version built)
- Broke: nothing in runs 1-18; this is a new build on the same page (Names are: Follow zoom / One size / Exact pixels; Never smaller / bigger than moved to the Size tab; a live line; Letter height gone; Flat players migrated).
- Unknown: that each choice, when clicked, greys exactly Never smaller / bigger than and Far names under Exact pixels and leaves them live under the other two; that the line under them is right (Exact: Default's px; otherwise near / far px and "Max size holds them" when it does, or says no nameplate is up); that a number typed in Never bigger than is Default's saved Max size; that nothing on the Size tab collides (new rows, new line); that Exact pixels draws what the page says on a real plate (Tools/offline/namesizing.lua and the dev page's flat step cover it offline and in the sizing page test, not this run); that the Look / Name tab now has no Min or Max size box on Default (a kind with its own keeps it: offline only, not in game).
- Covers: step sizemode clicks each choice (zoom, fixed, flat, fixed), reads which controls are live, the line, an audit and a shot each, then types a Max; the full run reruns the other 8 steps because their pages changed. Offline: nameexactpx (90: the migration, every saved table), namesizing (Exact pixels), stylestudio (8211), luacheck. Not covered: Retail (no Size tab there), gamepad, the sizing page's flat step in game (Dev/NameSizingPageTest), the migration on a real saved Flat profile (offline cases only), a plate with its own Min or Max.
| 19 q56c2 | 2026-12-18 | namestylepage full | 148 pass 1 fail, errors +0, blocked +0: every Names are choice clicked (zoom, fixed, flat): Never smaller / bigger than and Far names live under the first two, greyed under flat; the line says Default's 20 px under flat; no collisions on the Size tab; shots 151135 (Follow zoom) and 151139 (Exact pixels) opened, read right. The fail: Never bigger than typed 30 stayed 24 (test bug: SetText is not typed input to the box, only the wheel or real typing sets .edited). | the near / far / held line was never measured (no nameplate in view): added a made-up measure to ns.NameSizeNow and checks in the step and in namesizing.lua |
| 20 qdbdb | 2026-12-18 | namestylepage sizemode | 29 pass 0 fail, errors +0, blocked +0: the wheel on Never bigger than saves Default's Max (24 -> 25); the line measures near 20 / far 16, and with Max 12 says "Names are 12 px high. Max size holds them (they would be 20 px)."; flat greys all three, the other two keep them live; 0 collisions; 4 shots not opened | with a real nameplate in view the line was not read (made-up measure only) |
| 21 qcebe | 2026-12-18 | namestylepage kindtree | 12 pass 0 fail, errors +0, blocked +0: the Applies to list shows 23 kinds, each one step in under the kind it goes by (Group members under Friendly players, its minions one more), branch lines carried down past a kind with kinds after it, a gold dot and count on Your target (1) and none on Default; typed words list flat; picking Group members and Default again works; shot 153035 opened and read right (the list scrolls: 14 of 23 rows show, Service NPCs and Vendors at the foot) | Retail, gamepad, other Studio dropdowns in game (offline stylestudio 8211 pass) |
