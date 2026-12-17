# Name Sizing dev page (plan, 2026-12-17)

Asked: a dev-only page that shows, live and in numbers, how Cinematic sizes a name over a head on WoW Forever,
because the author does not fully understand the sizing and is unhappy with it.
Status: PLAN + MOCK only, nothing built, no addon source edited. Mock: Tools/name-sizing-dev-page-mock.html
(interactive, formulas copied for the mock only; the real page calls the game code).
Scope: SIZE and HEIGHT of a name. Not look (color, font, shadow, tabs).
Forever only (ns.isRetail: Look returns 1 and the Raise; plates size themselves). All line numbers read 2026-12-17.

## 1. How a name is sized today (read in the code, in the order the code does it)

Where it runs: `Look(away, smooth)` (PlateParts.lua 968), then `UpdateLook(text)` (1473), then `DrawName` (1176).
`farWatch` (4884) reads `GetCameraZoom()` every frame and, when it changed, runs UpdateLook on every drawn name.

| # | Stage | Code | Default values |
|---|-------|------|----------------|
| 1 | Camera zoom used | `Look` 973: Fixed uses `FIXED_ZOOM` 4, Zoom uses the live zoom | Size by = Fixed |
| 2 | Camera to unit | 974: `max(1, zoom + 8) + PAD 3.4` (every unit counts as UNIT_YARDS 8; never its real distance) | 15.4 at zoom 4 |
| 3 | Perspective t | 978: `(1/camera - 1/(50+PAD)) / (1/(8+PAD) - 1/(50+PAD))`, capped at 1 | 0.67 at zoom 4 |
| 4 | Close/Far size and Raise | 979-980: Far 0.27 + t x (Close 1.3 - 0.27); Raise -38 + t x (-45 + 38) | 0.96, -41.3 |
| 5 | UI scale correction | 982-985: size and Raise x `REF_SCALE 0.64 / UIParent effective scale` | x1 at UI 0.64 |
| 6 | Floor and cap | 989: `min(3, max(FLOOR 0.5, size))`; Raise clamped +-150 and rounded (992) | |
| 7 | 4% steps | 991: only when NOT smooth (`ns.plateNameSteps`); Forever default is smooth: skipped | skipped |
| 8 | Far step | UpdateLook 1478: past 28 yd from you (`plateSightNear.out`, CheckInteractDistance 4, out of fights, OUT_HOLD 1 s): `max(size x FarStep, FLOOR)` | x0.8 |
| 9 | Plate scale floor on screen | 1488: `size x text.scaleRatio` never under FLOOR | ratio 1 |
| 10 | Max px | 1495: size x pxPer over MaxPx: `max(FLOOR, MaxPx / pxPer)` | 24 px |
| 11 | Min px | 1502: under MinPx: `min(3, MinPx / pxPer)` (Min wins if the two cross) | 8 px |
| 12 | Whole pixel and hold | 1512-1529: px = size x pxPer, held until PIXEL_HOLD 0.35 px past the half way; size = held / pxPer; a measure off by more than 25% is dropped | |
| 13 | Row Size | DrawName 1228: `scale = text.size x row Size x Look size`; the font is set at `size x scale`. It is already inside pxPer (pxBase carries it, 1231), so stages 10-12 see it | row Size 1 |
| 14 | On screen | pxPer = `pxBase x text effective scale x screenHigh / 768` (1585); the game draws whole-pixel heights only | |

Differences from the order in the ask, to keep in the page: the 4% step is skipped by default; the Far step comes AFTER
the floor (it has its own floor); the row Size is not a separate multiply before the clamps, it is inside the px
numbers; Raise is not touched by stages 7 to 13 (only by UI scale, clamp and rounding). A name's Raise is applied in
DrawName with `SetPoint("BOTTOM", name, "BOTTOM", 0, text.y)`.

### What the numbers say (computed from the constants, not measured in game)
- With the defaults (Fixed, UI 0.64) every name, any camera zoom, any unit distance, is 0.96 (0.768 past 28 yd).
  A unit walking away changes nothing except the Far step flipping once past 28 yd.
  So "live while the unit moves" shows one change only: the Far step.
- In Zoom mode (unit 8 yd, UI 0.64): zoom 0 -> 1.30, 4 -> 0.96, 10 -> 0.69, then it reaches the 0.5 floor at about
  zoom 18 and stays 0.5 to the end. Everything zoomed out further than that is the same size. The Far point (0.27) is
  never reached: the floor cuts it.
- Close 1.3 is reached only at zoom 0 (camera 8 + 3.4 = the close point). Zoom 1 is already 1.24.
- At UI scale other than 0.64 the size and Raise are scaled by 0.64/ui BEFORE the floor, so the floor and the 3 cap
  act on the scaled size.
- Not known whether any of this is what looks wrong in game (see section 7).

## 2. The smallest read-only trace hook (PlateParts.lua, one place)

Rule: the page must not copy a formula. Today the maths lives in `Look` (pure) and `UpdateLook` (mixes maths and
writes to `text`). Smallest change, no behavior change:

1. `Look(away, smooth, what, trace)`: two optional extra parameters.
   - `what` (table or nil): overrides `zoom`, `ui`, `sizeBy`, `close/far` for a what-if (the curve plot, the sliders).
   - `trace` (table or nil): when given, each stage writes its value into it (`trace.cam`, `t`, `s0`, `y0`, `s1`, `uiFactor`, `s2`, `floored`, `capped`, `s3`).
   Each is one `if trace then` line; nil in the game: nothing allocated.
2. Split `UpdateLook(text)` into `Solve(text, smooth, trace, what)` + the writer. `Solve` does stages 8 to 12 from the
   text's fields (`plate`, `scaleRatio`, `minPx`, `maxPx`, `pxPer`, `px`), WRITES NOTHING, returns `size, y, held px`
   (or nil px to clear). `UpdateLook` calls `Solve`, then does the writes it does today (`text.px`, `text.size`,
   `text.y`, `text.dirty`). The trace gets the stage values and the reasons (`farOut`, `farStep`, `ratioHeld`,
   `maxHeld`, `minHeld`, `pxRaw`, `pxHeldBefore`, `pxKept`).
3. Export on `ns` (the file is at Lua's 200-locals cap, so no new local): `ns.PlateNameSolve = Solve`.
   Already exported and reused as they are: `ns.PlateNameState(plate)` (size, y, text), `ns.PlateNameSizeAt = Look`,
   `ns.plateSightNear.out/outAt/OUT_HOLD`, `ns.PLATE_NAME_REACH`, `ns.plates.FarStep()`, `ns.NameRowOf`,
   `ns.NameLookValue`. The page reads `text.rowMul`, `text.pxBase`, `text.pxPer`, `text.px`, `text.scaleRatio`.
4. The page also reads the REAL result: `text:GetFont()` height x `text:GetEffectiveScale()` x screenHigh / 768 = measured
   px. A column "solved vs measured" is the drift detector: if the game draws something other than the maths says,
   the page shows it (a red row). It also shows `text.size`/`text.y` the code last stored; if `Solve` live differs from
   them, a plate has a stale name (shown as "stale").

Performance of the hook (house rule): `UpdateLook` runs per drawn name when the camera zoom changes (every frame while
zooming, N drawn names, usually 10-40), when a plate's Far state flips, and per draw. Extra cost in the game: one more
Lua call per UpdateLook (Solve) and a few `trace` nil checks; no table, no string, no game API. Garbage: none.
The offline bench (section 5) counts calls and garbage before and after. Not measured in game: stated as
"expected to be in the noise, proven offline only".

## 3. The page (mock: Tools/name-sizing-dev-page-mock.html)

Registered like the other Dev pages (read: PlateSwitchesPage.lua, Options.lua 5080-5081 and 28837-28839):
- New file `Dev/NameSizingPage.lua` (`ns.CreateNameSizingPage(kit)`), listed in `CinematicDev.toc` only, NOT in Cinematic.toc.
- `Options.lua`: `{ "Name Sizing", "Interface\\Icons\\INV_Misc_Ruler_01", dev = true }` in the Dev hub's list (red X, "(dev only)",
  memory dev-only-x-mark) and one `if ns.isDev and ns.CreateNameSizingPage then ... end` block next to the others.
  (Icon name: not checked to exist; pick one already used elsewhere before building.)
- Cost when closed: nothing. The page is built lazily like the other Dev pages, its OnUpdate and events are only
  registered in OnShow and removed in OnHide.

Layout (top to bottom):
1. Pick a plate: Target, Mouseover, or List (the plates up now: click one). Mouseover = `ns.PlateNameState` on the plate
   of `UnitExists("mouseover")` (found by the plate-text table, no C_NamePlate scan per tick).
2. Inputs row (live, read-only): camera zoom (`GetCameraZoom`, and the `zoom` the code used), Size by, UI scale, plate
   scale ratio, Far state (`out`, `outAt` pending), FarStep, row, row Size, Min px, Max px, font height, screen height.
   What-if boxes beside them (zoom, unit yards, UI scale, Size by, row Size, Min, Max): they feed `what` into the same
   real functions. Nothing is saved or set in the game.
3. Waterfall table, one line per stage in section 1: In, Out, Frozen, Why. Held stages (floor, cap, Min, Max,
   pixel hold, Far step) light up. The last line is "On screen": solved px, measured px, Raise.
4. Curve plot: size against camera zoom 0 to 40 (Zoom curve, Fixed line, the 0.5 floor, both Close/Far points, a live
   marker at the plate's zoom and size; with the Far step on a second marker). Drawn from `Look` with `what` for 41
   points; redrawn only when an input changed, the marker moves each tick.
5. Stage "stage" preview: a name at the solved pixel height over a head silhouette, to scale on screen.
6. Snapshot: Freeze (keeps the whole trace in a second column; rows that differ light up), Log (appends it to
   `CinematicDB.nameSizingLog`, newest 40, dev copy only), Copy (the same text in a read-only edit box to paste into chat).
   A snapshot says what was picked (kind, name, row), plus zoom, UI scale, resolution, client build.
7. Sweep: a table zoom 0, 2, 4 ... 40 for the picked plate, Zoom and Fixed side by side with the px each gives
   (real `Solve`, 21 calls, built on a button press only).
8. "Not known" list (section 7) as a note at the bottom, so it stays in front of the author.

## 4. Data sources and cost per field

| Field | Source | When read |
|-------|--------|-----------|
| zoom, Size by, FarStep, ui | `GetCameraZoom()`, `ns.db.plateNameSizeBy`, `ns.plates.FarStep()`, `UIParent:GetEffectiveScale()` | tick, 4 cheap calls |
| every stage | `ns.PlateNameSolve(text, trace)`, trace table reused | tick, one call, no garbage |
| Far state and hold | `ns.plateSightNear.out[plate]`, `outAt[plate]`, `OUT_HOLD` | tick, table reads (no CheckInteractDistance: the plate code asks it every 0.25 s already) |
| row, row Size, Min, Max | `text.nameRow`, `ns.NameLookValue(row, "Size")`, `text.minPx/maxPx` | tick |
| measured px | `text:GetFont()`, `text:GetEffectiveScale()`, `GetPhysicalScreenSize()` | tick, three calls on one text |
| plate list | `ns.PlateNameState` over the plates up (an iterator on the existing `texts` table, `ns.PlateNameEach`, read only) | on show, on NAME_PLATE_UNIT_ADDED/REMOVED while the page is open, never per tick |
| curve, sweep | `Look(nil, smooth, what)` x 41 / `Solve` x 21 | when an input changed or on the button |

Update rate: every 0.1 s while the page is shown (a name's size changes at the earliest per frame, a number you read
does not need more). Text is set only when its string changed (one cached string per cell). Garbage per tick: none in
steady state; the strings are built only for cells that changed (formatting cost: a few `format` calls per change).
Costly APIs avoided: `C_NamePlate.GetNamePlates` (only on show and on add/remove), `C_TooltipInfo`, `CheckInteractDistance`.
Cost when the page is closed: zero (no frame running). Existing players: no setting is added, read for the first time,
changed or migrated; `nameSizingLog` is a dev-copy key, not in any profile.

Performance: page shown, per 0.1 s: one `Solve` + about 25 table and game reads, no allocation; the plot and sweep
only on input change. Closed: nothing. Hook in the game: one extra call per UpdateLook, no garbage.

## 5. Offline test (Tools/offline/namesizing.lua, run through run.py, forever)

Loads the toc like Tools/offline/namescale.lua (or `load.lua`), then:
1. Matrix, every combination of: zoom {0, 1, 2, 4, 8, 12, 18, 20, 30, 39}, Size by {fixed, zoom}, ui {0.5, 0.64, 0.8, 1.0},
   Far out {false, true}, FarStep {1, 0.9, 0.8, 0.65}, row Size {0.6, 1, 1.5}, (Min, Max) {(8, 24), (0, 0), (20, 12) crossed},
   pxPer {nil, 7.5, 18.75, 40}, held px {nil, 14}, smooth {true, false}. For each: a fake text, run the REAL
   `ns.PlateNameUpdateLook`; run `ns.PlateNameSolve` with a trace on the same inputs. PASS only if the trace's final
   size, y and px equal what UpdateLook wrote to text.size, text.y, text.px, and the trace chain is consistent
   (each stage's In equals the previous stage's Out).
2. The page's own functions (the table of rows it builds, the curve points, the sweep) are called with the same
   inputs and compared with the matrix result: page numbers == plate numbers.
3. No drift guard: Dev/NameSizingPage.lua has no copy of a sizing constant (a grep for `0.64`, `3.4`, `FLOOR`, `1.3`,
   `0.27`, `FIXED_ZOOM` literals; the page reads `ns.PLATE_NAME_REACH` and the defaults).
4. Hook cost: with `trace = nil`, `UpdateLook` for 40 texts x 200 zoom changes: result identical to a saved run of the
   old code (golden values from the matrix, taken BEFORE the refactor), `collectgarbage("count")` delta 0, game-call
   count (GetEffectiveScale, Style reads) not above the old count.
5. `Tools/offline/namescale.lua` must still say ALL PASS (it covers the walk, zoom, whole-pixel and migration cases).
6. The page drawn in the Menu Lab (`build.py --menu-all`) and layout-checked; page registered with `dev = true` and
   absent from Cinematic.toc (a toc diff check).
7. Retail: the page and `Solve` give "plates size themselves" and no error.
Also run: luacheck (baseline clean), `python -I Tools/kit-names.py` for the kit name below.

## 6. In-game test (ns.TestKit.Define, `Dev/NameSizingPageTest.lua`, name "sizingpage"; kit-names.py checked against Slash.lua)

Kit settings: gamepad = false (house rule: every kit test sets it), CineMode ON (memory), setting changes via `r:Set`
(undo saved). Uses `ns.TestSteps` (Cine, Need), no hand-made waits. Steps:
1. open: open the Name Sizing page by the Dev hub; PASS if it builds with no error and its tick runs; shot of the page
   (behind panel).
2. match: for the target and the mouseover plate and every plate in the list (up to 10): the page's solved size, y
   and px equal `text.size`, `text.y`, `text.px`; solved px equals measured px within 1 px. FAIL names the plate and stage.
3. zoom: the camera zoomed in a notch at a time (`ns.GAME_ZOOM`), Size by Fixed then Zoom: at each zoom the page and
   the plate agree; log the table.
4. far: a unit crossing 28 yd is not asked of the player (house rule: ONE real action max). If a far plate is up the
   test logs the Far step state both ways; else it skips with the reason.
5. freeze: Freeze, change zoom, PASS if the frozen column keeps and the live one changes; Log writes one entry.
6. closed: page closed, `ns.PlateNameSolve` never called by the page and no OnUpdate left (counter).
The batched probe run (section 8) is the same test with a "probe" step added; one run, one log.

## 7. Not known (must be probed, nothing here is assumed)

1. How the final px compares with the game's own head name at the same camera distance, UI scale and resolution. The ledger
   (Tools/tests/name-scale.md, 2026-11-23) has one screen: 3440x1440, UI 0.64, width about 3510 px / (camera to unit + 3.4).
2. Whether what looks wrong to the author is Fixed's single size (no perspective), the 0.5 floor, the Far step, the Min/Max px,
   or the plate scale ratio. Not known which; the page's "held" lights decide.
3. Effect of UI scale other than 0.64 on screen (the correction is proven at 0.64 and 1.0 in run 3; other values not).
4. Whether Fixed zoom 4 is the right constant: which zoom the author plays at and what size it gives there.
5. What the 0.5 floor does in practice: the share of plates and zooms sitting on it (maths says Zoom mode is on it from about zoom 18).
6. The real font height of the game's name font (pxBase) on this client, and how often measured px differs from solved px.
7. How far each plate's unit really is from the camera (the code uses 8 yd for all; unit positions are not readable).
8. The highest camera zoom on this client, and the zoom the Far label ("about 34 yards") meant.
9. Whether `scaleRatio` ever differs from 1 on an untargeted plate on this client and what it does to the size.
10. Whether the Far step flip (0.96 to 0.768, at least 1 px) shows as a visible pop at the 28 yd line (user rule: no pops).

### One batched probe run (house rule), logged by the page's own Log
Stand anywhere with 3+ plates up in CineMode, Forever, gamepad off. Hands off except one camera zoom the test does itself.
For zoom in {0, 2, 4, 8, 12, 16, 20, 30, max} and Size by {Fixed, Zoom} and (if the UI-scale step is allowed by
the user's rule) UI scale {0.64, 0.8, 1.0}: for the target, the mouseover plate and every plate up (cap 10) log
the full trace: all stages, `text.size/y/px/pxPer/pxBase/scaleRatio`, measured px, plate effective scale, plate alpha,
`plateSightNear.out/is`, row, row Size, Min/Max; game: UI scale, `GetPhysicalScreenSize`, `GetCameraZoom`, the
camera CVars (`CAMERA_CVARS`), highest reachable zoom (zoom out until it stops), `UnitName`, the target's interact
band (`CheckInteractDistance` 3 and 4, out of fights). One paced shot per zoom with the names (behind panel).
Answers 1 to 9 above in one log; item 1 needs one shot of the game's own head name, which the user rule forbids
suggesting for CineMode, so it is NOT taken: instead the shots are compared by eye with the ledger's. Item 10
needs a unit walking: left out (one real action max), stays unknown.

## 8. Build order: ONE build, ONE test run, ONE commit (no phases)

1. Golden values: record the matrix result of the CURRENT `UpdateLook` (offline) before touching anything.
2. PlateParts.lua: `what` and `trace` on `Look`, `Solve` split from `UpdateLook`, `ns.PlateNameSolve`, `ns.PlateNameEach`.
3. Dev/NameSizingPage.lua + toc (dev only) + Options.lua registration.
4. Tools/offline/namesizing.lua, Dev/NameSizingPageTest.lua (kit), a ledger Tools/tests/name-sizing.md.
5. Offline: the new test, namescale.lua, the Menu Lab, luacheck, kit-names.py, golden compare.
6. Queue the ONE in-game run (match + zoom + probe in the same run), read its log at once (check-log-automatically),
   fix what it shows, then ONE commit. What's new / release notes: none (dev only).

## 9. Decisions for the author

1. OK to touch PlateParts.lua (hot path) for the trace hook? Alternative with no change to the plates: the page
   copies the formulas, which can drift: not recommended.
2. Page name and icon ("Name Sizing", ruler icon), in the Dev hub?
3. Mouseover as a source: OK, or Target and List only?
4. Keep the "Log" key in CinematicDB (dev copy only) or only Copy to clipboard?
5. UI scale part of the probe run: it changes a game setting for the run (undone by the kit). Allowed in the one run?
6. Plot range 0 to 40 until the real highest zoom is known: OK?
7. Do you want the probe run to include a short "walk across 28 yd" (one real action), or leave the Far step pop (item 10) for later?

## 10. Performance (summary line)
Hook: one extra call per UpdateLook in the game, no allocation, no game API. Page open: one Solve and about 25 reads per
0.1 s, no garbage in steady state; plot and sweep only on a change or a click. Page closed: nothing runs.
No setting changes for existing players.
