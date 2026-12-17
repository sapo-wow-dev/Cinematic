# Names: a flat size option (plan + menu mock, 2026-12-17)

Asked: "a way to toggle between using this system and a static flat amount." BUILT 2026-12-17 with the plan's defaults (the user: "use your defaults"): Name Style > Size tab, row Size multiplies, Min/Max clamp, Fixed's Raise, 6 to 60 px default 16, Fixed stays. Not yet run in game.
Mock: Tools/name-flat-size-mock.html. Menu rule (memory ask-where-settings-go): WHERE it goes is the author's call; the mock puts it on Name Style > Size, the one tab that has Size by today.

## What "flat" means here
Every name is drawn at one letter height in screen pixels (the page's last row, "On screen"), at any camera zoom, any distance, any UI scale. You type the number; no 0.96, no perspective, no floor.
Today's two choices (Name Style > Size > Size by):
- Zoom: the perspective curve (Close 1.3 to Far 0.27, 8 yd per unit, floored at 0.5; at this client's reachable zooms 0 to 15 it gives 1.30 to 0.57).
- Fixed: the same curve pinned at zoom 4 = size 0.96 of the game's name font, 20 px on the author's screen (3440x1440, UI 0.64). Not a number you choose, and it moves with resolution.
Flat adds a third: "Flat pixels" with a Letter height box.

## Menu (see mock)
Name Style > Size tab:
1. Size by: [ Zoom ] [ Fixed ] [ Flat pixels ]  (joined buttons, as now; Flat pixels is new)
2. Letter height: slider/box 6 to 60 px, shown only with Flat pixels (hidden, not greyed: memory hide-unclickable). Default 16.
3. Far names row: stays, but under Flat it reads "Same size (Flat pixels)" greyed with a tooltip, because the 28 yd step does not apply.
4. A live line under the controls: "Names are 16 px high (your Min and Max px: 8 and 24)."
5. Min size / Max size (Text tab) still apply: the line shows a warning if Letter height is outside them ("Max size 24 px holds it to 24").
Labels sentence case, short tooltips: "Every name is this many pixels high at any zoom or distance."

## Behavior (code, when built)
- PlateParts.lua, `ns.PlateNameSolve` (the hook built today): `if sizeBy == "flat"` then size = flatPx x row Size / pxPer, skipping Look's perspective, UI scale correction, floor and the Far step. Raise: Fixed's Raise (so names sit where Fixed puts them). The pixel hold keeps the whole pixel. No pxPer yet: Fixed's size until it is measured (the first frames).
- Row Size still multiplies (a Friendly NPCs row at 80% draws 80% of the flat height); Min and Max px still clamp.
- farWatch: while Flat, a zoom change does not run UpdateLook on every name (nothing there depends on zoom). Saves N UpdateLook per camera frame while zooming.
- Dev page Name Sizing: Flat is a Size by choice in What if, and the waterfall shows "Flat: 16 px x row 1".
- Retail: no Size tab, nothing changes.

## Settings and existing players
- `plateNameSizeBy` gains the value "flat"; default stays "fixed". New `plateNameFlatPx`, default 16, read only when Flat is on. No migration, no saved profile touched; a profile or save with neither key behaves as today. Declare both in the upgrade check (additive keys). Reset gives "fixed".
- Core.lua DEFAULTS next to plateNameSizeBy (1533). Options.lua Size tab (15816), the Segments row gets a third choice and a Box row.

## Tests (written first, one run)
- Offline Tools/offline/namesizing.lua: Flat cases across zoom, UI scale 0.5 to 1, Far out or not, row Size, Min/Max: final px == Letter height x row Size within the clamps; zoom and Far never change it; the existing golden matrix unchanged (Flat off = same numbers as before); Solve == UpdateLook.
- Offline namescale.lua still ALL PASS. A setting-sweep/upgrade check shows only the two new keys.
- In game, extend `sizingpage` (kit): Flat at 12, 16, 24 px on two zooms: measured px within 1 px of the box, no change on zoom, Far step no effect; one shot of the Size tab in each Size by (menu as shown, memory test-menu-as-shown).

## Performance
Solve in Flat is cheaper (no Look). Two setting reads. Zoom-triggered UpdateLook skipped while Flat. No timers, no new garbage. Menu row built once with the page. Not measured in game.

## Decisions for the author
1. Place: Name Style > Size tab OK, or elsewhere?
2. Does the row Size multiply the flat height (my default) or should Flat ignore it?
3. Do Min and Max px still clamp a flat height (my default), or does Flat ignore them?
4. Raise under Flat: Fixed's (my default), or its own Raise box?
5. Range 6 to 60 px and default 16 (the game's own plate name at your resolution is not known; Fixed is 20 px on your screen).
6. Keep Fixed, or is Flat meant to replace it (then Fixed becomes a migration, with the rule that existing saves are left alone)?

## Built (2026-12-17)
Core.lua plateNameFlatPx = 16; PlateParts.lua Look (flat takes Fixed's size and Raise), ns.PlateNameSolve (flat branch, no Far step or floor, Min/Max inside), farWatch (no zoom pass while flat), PlateNameWhyLines; Options.lua Size tab (third choice, Letter height slider, live note, Far names greyed under Flat); Dev/NameSizingPage.lua (Flat row, What-if Size by flat); Dev/NameSizingPageTest.lua step flat; Tools/offline/namesizing.lua (Flat matrix). Differences from the mock: Letter height is greyed, not hidden, when Flat is off (the StyleRows test greys; another setting turns it on). Not done: a shot of the Size tab per Size by, and Spanish text (no translations till release).
