# Range Vision: pickers in the rows (2026-12-11)

The user, 2026-12-11, on the Alerts tab being too long (a card per place, then
the picked card's editor: 16 look tiles, Range icons, When buttons, tick, Test,
palette): mocked up in chat, the user chose pickers in the rows over the
compact tile layout. "they are still easily visible you just have to click a
button and you see them all vs having to go to another page" / "i like this".

Builds on Tools/range-vision-alerts-plan.md (committed 069a88a9). Page only:
no setting, engine or look changes, no migration.

Audited 2026-12-11 (fresh read of the code); its findings are folded in below,
marked (audit).

## The page (Options.lua CreateRangeHintPanel, Alerts tab)

- Column heads over the rows: Look, Range, When (translated strings), and at
  the right of the heads the one Test button (see Test).
- A row per place (PLACES, Self only where findYourselfAnywhere exists):
  name | Look picker | Range picker | When picker | palette.
  - Name: a Button frame with its words as a region (not a bare FontString:
    Dev/HealAurasTest.lua's vispreview reads the watched row's words through
    row:GetRegions(), :1586-1598) (audit). Pointed at, lights its place in
    the preview (preview:Watch). New tip: what the row is for.
  - Look picker: the look's picture + its text ("March: Gold chevrons"), cut
    with "..." when long; the full text its tooltip.
  - Range picker: the spell's icon + "Auto (Faerie Fire)" / "Melee" / name.
  - When picker: the short words (While out, While in, Coming in, Going out).
  - Look None: Range and When pickers greyed and say "-".
  - Click: no Range or When (it plays on click): its Range cell says "As you
    click a nameplate", its When cell holds the Click ring tick WITH its own
    palette (rangeLookPalettes.rangeLookClickRing, the Palette test's) and
    Click's own Test (one pretend click) (audit).
  - Self highlight: its Look picker opens its parts (SELF_LIST, words only);
    Range and When as the others' (it has its own today: Options.lua:20437,
    rangePlaceWhenSelf).
  - Palette: the existing StyleIcon per row (none on Self), greyed when no look.
  - Under you's "Move it in Edit Mode.": the Look popup's footer for Under you.
- Gone: the cards' summary lines and their "Off..." strings, the editor hosts
  under them, Select, ns.rangePlacePicked (nothing outside the page reads it).
- Column widths: name = max(124, longest name + 24), the card's rule as coded
  (Options.lua:20342) (audit); the page's width past 600 when the window gives
  it (it's ~740). Pickers share the rest; their text cut with "...", never
  over the next cell. Menu Lab checks every language.
- Height (audit: the preview is 220 px, not 130): tabs, title, intro, switch,
  preview 220, folder tabs, heads, 6 x 30 rows: ~600 px. About a fit at the
  Menu Lab's 724 px window; a smaller window still scrolls a little. Far less
  than today (~1000+ with Under you's editor). Not claimed: "no scrolling".
  StylePopout's preview pinning is shared with every Vision page and stays.

## The popup (one, shared)

- One named frame (CinematicRangePicker), parented to UIParent at
  FULLSCREEN_DIALOG, as ColorPalette and the Studio list are (audit: made
  inside the settings window, every CreateFrame sets off Forever's gamepad UI
  scan of the whole window, Options.lua:2033-2058; UIParent avoids it and the
  clipping at the scroll frame's edge). Look C's rounded box (ns.RoundBox;
  flat without Style).
- Opens under its picker, or above it when it would pass the options window's
  bottom (the window: OptionsWindow(), lifted out of the Cooldown page's
  locals to one shared helper) (audit).
- Contents by what was clicked, each made once per place on its first open
  and kept:
  - Look: one tile per look (Under you: None, Spell icon, Trail of dots, Trail
    of chevrons, Reticle, Ripple, March, Halo = 8, two rows of 4), the
    existing tile code. A look with arts (ARTS: March, Halo, Brackets, Arrows,
    Beacon) shows its tile with the SAVED art's picture, redrawn on Refresh
    when the art changes (today only Spell icon redraws) (audit); picked, a
    row of art swatches under the tiles, the picked one ringed, its name
    beside them. A tile pick: LookSet(place, look) (no art: the saved art
    stays, :20104) (audit).
  - Range: the existing spell strip (Auto, Melee, each attack on your bars),
    its said line under it.
  - When: the four existing buttons, long words in their tooltips.
- A pick saves at once (unchanged keys) and refreshes the page. Closes after
  a pick, except a Look tile with arts (stays so the art can be picked; a
  swatch then closes it).
- Closes: the same picker clicked again; a click elsewhere (GLOBAL_MOUSE_DOWN
  registered only while open); Esc kept from closing the options behind it,
  ColorPalette's way (OnKeyDown + SetPropagateKeyboardInput, Style/
  ColorPalette.lua:248-298) (audit); a fight starting (PLAYER_REGEN_DISABLED,
  as ColorPalette); its picker hidden; the page scrolled. Those last two in
  the popup's one OnUpdate, only while open: anchor:IsVisible() and
  canvas.scroll:GetVerticalScroll() against its value at open (the wheel
  glide sets the scroll from its own OnUpdate, Options.lua:1721-1748) (audit).
- Greyed and off: each popup control gets its picker's pageSwitch (SwitchOf),
  so the Enable Visions master greys it too (the popup isn't under the page:
  the parent walk can't find it, Options.lua:943-966) (audit). A greyed
  picker never opens the popup.
- Each popup tile / icon / button watched by the preview for its place.

## Test (audit: six buttons would all play the one walk)

RangeLooks.Test() takes no place and Testing() is one answer
(Visions/RangeLooks.lua:3455): every non-Click row's Test plays the same walk
in. So: ONE Test / Stop for the walk (by the column heads; its tip says it
plays every place's look), plus Click's own Test in its row. Two Tests, one
OnUpdate poll between them (one visible today).
ns.rangeLookTests = { walk, click } (offline check said 6: updated).

## Settings search (audit: it walks only the page)

Search walks page.canvas.content (Options.lua:2499); popup tiles would be
lost. Per row, a hidden searchAlways stand-in on the page carrying its look
names, art names, Auto / Melee, the When words (and Under you's "Move it in
Edit Mode."), its openSection opening that row's popup on the matching part.

## Kit hooks (the tests' handles)

- `ns.rangePlaceRows[place]` = { name, look, range, when }: the row's name
  and its three pickers; look keeps rangeLookChoice / rangeLookItems (items
  one per art, as now; the tiles one per look: a new item-to-tile map).
- `ns.rangePlaceOpen(place, "look" | "range" | "when")`: builds (first time)
  and opens that popup, returns it (nil for Click's range / when).
  `ns.rangePlacePopup` the frame.
- `ns.rangePlaceTiles[place]`, new `ns.rangePlaceSwatches[place]` = { [look]
  = swatches }, `ns.rangePlaceSpells[place]` (the strip), `ns.rangePlaceWhens
  [place]` (the four buttons): filled as rangePlaceOpen builds them (audit:
  rangerowskit.lua wires .Click before anything opens; it opens each first).
- `ns.rangePlaceSelect`, `ns.rangePlacePicked`: removed.
- `ns.rangeLookPalettes`, `ns.rangeVisionPickTab`: kept.

Users to update:
- Dev/RangeHintTest.lua: rangerows test (~1955-2214: strip via
  rangePlaceSpells, pills via rangePlaceWhens, Pointers via the Arrows tile +
  its swatch, ~2115), rangelooks menu part (~2268-2336), palettes (~2693),
  ~963, ~3331.
- Tools/offline/rangelooks.lua (~1739-1860: "a tile per Nameplate look"
  ~1792/1797 now tiles + swatches; Test count 2).
- Tools/offline/rangerowskit.lua (~118-135).
- Dev/HealAurasTest.lua vispreview (VP.range ~1147-1153, ~1664-1670): rows
  still frames with their words.
- Tools/style-lab (Menu Lab, menu_dump.lua ~595-610): opens each place's three
  popups and checks them inside the window (it clicks tabs only today).
- Dev/Sweep.lua (~394, ~783): walks the page only; popups opened for it or
  listed as not swept.

## Tests

- Offline, one at a time: rangelooks.lua, rangerowskit.lua, HealAurasTest's
  offline twin if any; Menu Lab `build.py --menu-all` every language (rows
  fit, no overlap, each popup inside the window).
- In game, ONE run, the rangerows kit test extended (gamepad = false): every
  row shown and clear; each picker opens its popup clear and inside the
  window; a tile pick saves and closes; March then an art swatch; Nameplate's
  Melee and Coming in, the row's pickers saying so; a click elsewhere, Esc
  (options stay open), a page switch and a scroll each close it; Click ring
  tick and Click Test; the walk Test reads Stop then Test; search finds
  "Pointers" and opens Nameplate's Look popup. Shots of the page and each
  popup kind, every shot reviewed.
- Not known (audit): whether Forever's gamepad cursor reaches a UIParent
  popup over the settings window. Not proven by this run (gamepad = false);
  the gamepad menu revisit is parked (gamepad-links-bounce).

## Performance

Built once (lazyPages for the page; each popup part on its first open, on
UIParent: no gamepad-UI rescan). Frames per opened place: Under you 8 tiles +
10 swatches vs 16 tiles today, Nameplate 4 + 9 vs 10 (audit): not fewer, but
only the opened places are built. Per frame: nothing while the popup is
closed except the one Test poll (as today); popup GLOBAL_MOUSE_DOWN and
OnUpdate only while open. Page refresh: 6 rows x 3 picker texts, the spell
name asked per row as the card lines do now; no new garbage.

## New strings

Tips for each picker and the row name (the card's tip goes), the walk Test's
tip. English only till release (translations at release).

## 2026-12-12: Click's row like the others

The user: "range vision Click needs an option for when. also i dont like the
click ring being in the row there. it should just be on and they can turn it
off in style". Over what's above: Click has Look, Range and When too.

- Look: None, Ring (the ring alone), Tracer, Bolt, Lightning.
- Range: its own spell (it read Under you's). Asked once, as you click.
- When: Every click (to start with), While out, While in.
- The ring: on with any line; its Show on Click's style page, now one page
  (Line and Ring parts). No tick and no Test in the row: the one Test plays
  a click out of range and one in, as Click's When says.
- Saved: Migrations.lua's ns.RangeClickRowMove.
