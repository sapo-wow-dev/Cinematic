# Names Style page rework (plan with mockups, 2026-12-17)

Asked: "i just want a redesign of the style page." Use Nameplate Style's new look as the standard.
Status 2026-12-18: BUILT in the working tree, not committed, not run in game. Mockup: Tools/names-rework-mock.html (2 views, interactive).
Built: pixel Size and second-line Size with the login migration (Plates/NameRowLook.lua, Migrations.lua, declared in
Tools/upgrade-declared.txt, test Tools/offline/namepixels.lua); the Look tab as the standard page (stage of the kinds +
the Names editor's four tabs Name, Second line, Shadow & glow, Position on one card; Options.lua, Style/Studio/Frames/Names.lua);
the game's class-color switch behind AskGameSetting (test Tools/offline/namegameclass.lua).
Also built (later 2026-12-18): a color bar beside each Color by and Second line color showing what the kind comes out as (the
Studio's prop.result), the rule in words being the list's; a ruler on the Size tab (0-60 yd, Close / Far / the game's own,
28 yd step, edge read from nameplateMaxDistance, drawn only, Decision 1 = draw the edge).
NOT built (the mock shows them): the kind tree list (Applies to dropdown + click a name on the stage instead); the ruler's
sample names and the Hide delay / Fade time sliders there (they are on Position); Left / right; Decisions 1, 2 (Min and max stay on Name), 3, 6.
The old Name Style rows grid and popouts were removed from Options.lua (601 lines).
Standard it follows: Tools/audits/2026-11-25-nameplate-style-mock.md, memory style-page-standard-c (stage, folder tabs
joined to one settings card, part hover lights the plate, Plates/PlateStagePicker.lua click layer).
Out of scope here (set aside, see the end): the Show page, the game's name settings, the "why is this shown" panel.

## What exists now (read in code, 2026-12-17)
- "Name Style" page (Options.lua 14868-15893): a 480x150 scene with samples, a theme strip, a list of rows, each row
  opening a popout with Name / Second line / Behind / NPC titles tabs. Look + Size tabs on Forever.
- Style Studio's names frame (Style/Studio/Frames/Names.lua) already has Text, Color, Glow, Band, Second line, NPC
  titles and Distance parts.
- Inheritance is ns.NAME_ROWS: row -> parent -> Default -> name theme -> the game's.
- Size and distance settings are scattered: Far names (28 yd step), Size by, hide delay, fade time, min/max px,
  Service far dim.

## 1. Look (mock view 1)
(Plan updated 2026-12-17 for commit 8e764670: Flat pixels and the sizing page exist; see Size in whole pixels.)
- Stage (rounded, ns.LOOK_C): every kind of name drawn at once, the picked kind lit. Click a name on the stage to pick
  its kind (PlateStagePicker click layer). The stage redraws from the real settings as you change them.
- Variant list on the left, the same as today: Default, then each kind from ns.NAME_ROWS (Your target, Friendly
  players > Group members, Enemy players, Hostile NPCs, Neutral NPCs, Friendly NPCs, Service NPCs > Vendors, Trainers...).
  A gold "● n" says how many settings a kind sets itself.
- Four folder tabs joined to one settings card (2026-12-17; tabs back after a try without them, "More" dropped):
  Name (Font, Size, Opacity, Color as one swatch with chips for the real "Color by" choices (The game's, How they see you, Class; which ones show depends on the kind, see below), Outline), Second line (Show, Size, Color;
  the guild on players, the NPC title on NPCs; the kind decides which existing key it writes, so the old Second line and
  NPC titles keys stay), Shadow & glow (Shadow and its across/down offsets, Glow, Glow color, Band, Band opacity),
  Position (Raise, Left / right). A gold dot on a tab = something on it is set on this kind. Hovering a tab outlines
  that part on the lit name.
  Compact controls (2026-12-17, "make controls simpler"): a stepper (- value +) for numbers, a switch for on/off, joined
  buttons for 2-3 choices (Outline, Glow), a small dropdown for Font, and ONE swatch for a color that opens a small
  palette (with those chips) only when clicked. Controls sit in a grid of cells (label above, parent named or x
  at its right), so a block is one or two short rows, not a column of wide bars. A real slider can return later for
  Size if the stepper is too slow (step 5%).
  Hovering a block outlines that part on the lit name.
- The popout goes away: one place to edit a kind.
- No help text on the page (2026-12-18, user: "help texts hurt more than help"): no "Grey: follows its parent..." line, no
  notes under controls. The page speaks through its labels, the grey parent name, the gold x, and tooltips on hover. Nothing sits under the card.
- Inheritance shown in the settings, not hidden: a setting that follows its parent is grey and says "follows Default"
  (or the parent kind, or "follows theme"); one you set is gold with an "own - x" button that puts it back. There is no "Reset this kind" button (dropped 2026-12-18, user): the x on each setting is the only way back. The Default kind has nothing to follow ("the base").
- Position and shadow offsets (Shadow & glow and Position tabs; added 2026-12-17, user asked "no x y offset?"). What exists in code:
  Raise (up/down) = plateNameCloseY / plateNameFarY on Forever, plateNameY on retail; Shadow offset = plateNameShadowX /
  plateNameShadowY. Today these are ALL-names settings only (Style Studio's names frame: AllOnly; the Name Style page's
  Raise boxes are hidden behind SHOW_DISTANCE = false). Left/right does NOT exist: no name X offset in code. The mock
  shows Shadow across, Shadow down, Raise and Left / right (marked "new") per kind.
- Same keys, same defaults: each setting reads/writes the key it uses now. NO saved setting moves.

### Color by (read in Options.lua ~15598-15640, 2026-12-17; the mock's old "By kind" was my label, not the page's)
The Color control is the existing "Color by" (key Colour): The game's (follows the game's Use Class Color for Names for
friendly players; only on rows with friendly players), How they see you (red hostile, yellow neutral, green friendly;
only on Default and Your target), Class, One color (not on NPC rows; not on Default). The mock shows The game's / How they
see you / Class per kind: Default and Your target all three, Friendly players and Group members The game's + Class, Enemy
players Class only, NPC rows none. Not known: the real choices on Enemy players, and what "The game's" shows with the
game's option off. The game's option itself (nameplateUseClassColorForFriendlyPlayerUnitNames) is set on GameSettingsPage,
not here. DECIDED 2026-12-18 (user, replacing the earlier "keep as today, set elsewhere"): we respect that option AND show
it on this page, with a way to change it, behind a warning. On the Color tab, with "The game's" picked (the only choice
that follows it), a switch row "Class colors for friendly names" showing the game's current value
(nameplateUseClassColorForFriendlyPlayerUnitNames; the game's option is "Use Class Color for Names"), with a small tag
"the game's setting". Clicking it asks first through the existing ns.AskGameSetting (Options.lua 523, the same dialog
the Respect boxes' Your game options and the NPC Names dropdown use, ~13755 and 13790): "This turns the game's class
colors for friendly names on, in the game's own options, for all your characters. You can change it back here or there."
(the NPC names wording, so the words match), buttons Change it / Cancel, nothing changes on Cancel. Reference:
Nameplate section / Respect boxes. The switch writes the game's cvar through ns.CVarSet like the existing hold
(PlateParts.lua ~1975, playerWins), and reads it back when CVAR_UPDATE says it changed, so a change made in the game's
own Options shows here too. Our "Class" choice stays as is. Not known: whether the cvar can change in a fight (the NPC
names dropdown shows a FightNote when it can't, Options.lua ~13791; use the same), and the cvar's default. The mock
shows the row only under "The game's".

### Colors that follow a rule (2026-12-18, user: "one thing we don't do well is show how color follows a rule")
Every color control shows the color you actually get AND the rule in words beside the swatch; picking a plain swatch
says "Custom". The popup lists the rules first, then the swatches. Name tab Color: The game's / How they see you / Class
(above). Second line Color (Options.lua ~15745, key Line2Color): Name's (follows the name's color, the default), Gray,
Gold, Custom (Line2ColorR/G/B). On the stage a second line on Name's takes its name's color. Glow color has no rule to
follow, so it stays a swatch. Same keys, no saved value moves.
DECIDED 2026-12-18 (user: "own pixels"): the Second line Size is its own whole pixels, like the name's, not a share of the name.
Today it is a percentage of the NAME (Line2Size, 50-120%, Options.lua ~15738; Plates/PlateGuild.lua ~825 sizes the line
from the name's current font size x that %, so it moves with the name's own size, zoom and Far step). New key, migration at
login with the name's: each saved Line2Size % becomes round(% x that row's name px), where the name px is the migrated
one (Decision 5: % x 20); a row with no saved Line2Size follows its parent; the old key is cleared. Declared in the fix
card. The mock shows 20 px, the name's default (100% = the name's px, so the migration changes nothing at the default). Not known: whether the pixel second line should follow the name's zoom and Far step like the name's pixels do;
same answer as Decision 5's Fixed meaning.

## 2. Size and distance (mock view 2)
Today scattered. Proposal: a ruler 0 - 60 yd with three bands: Close (our names, hidden behind walls after the hide
delay, out of fights only), Far (past 28 yd: our names one step smaller, never hidden by walls), and Beyond the
Nameplate distance (the game's own head names). Sliders and dropdowns under it for Nameplate distance, Far names, Size
by, Min and max size, Hide delay, Fade time, Service NPCs far. Three sample names redraw as the sliders move.
- The right edge is the game's Nameplate distance (nameplateMaxDistance, Graphics+). Moving it on this page moves it in
  the game too, said in a line under the sliders. This is one control, not a mirror of a game setting in a second place
  (memory no-mirror-blizzard-settings): to confirm with you, see Decisions.
- The 28 yd line is fixed by the game (CheckInteractDistance 4); the page says so.
- Forever only (retail sizes names itself): on retail the page shows Look and Min/Max only, as Name Style does now.

## Size in whole pixels: now exists as Flat pixels (2026-12-17)
Commit 8e764670 added Name Style > Size > Size by > **Flat pixels** (plateNameSizeBy = "flat", plateNameFlatPx, 6 to 60,
default 16): every name is that many pixels high at any zoom, UI scale or distance, times its row's Size, held by Min
and Max size. Far names greys out under it. Size by stays Fixed for everyone. The same commit added the Name Sizing dev
page (a stage by stage trace). Why whole pixels: the game draws letters at whole-pixel heights only (SetFont at 0.1
steps, SetTextScale and frame SetScale all snapped; Tools/tests/name-scale.md Q9-Q10, Forever, 2026-11-23).
So the mock's Name and Second line Size steppers (20 px, 20 px) are the per-row Size. Today a row's Size is still a
percentage (50-400%, 10% steps, Options.lua ~15578); Decision 5 replaces it with pixels. Size and distance (view 2) now shows Size by as Zoom / Fixed / Flat pixels with Letter height, as in
the game's page. Not known: retail (not tested); what the old Far step basis is (28 yd from you vs ~40 yd from the camera).

## Build order (one build, one test run, one commit; no phases)
1. Names Style page on ns.LOOK_C: stage + folder tabs via StyleEditorPage opts.lookC, click layer via PlateStagePicker.
2. Variant list + part cards reading/writing the same keys; inherit/own display from ns.NAME_ROWS.
3. Size and distance ruler (new control, ns.RangeRuler), same keys.
4. Name Style's popout code retired; the Style Studio names frame stays as it is.
5. LazyPageDefaults regenerated (lazyaudit.lua --write). Page id "Name Style" kept so links, favorites and /cine find
   keep working (memory page-ids-vs-labels).

## Tests
- Menu Lab: every kind and part tab drawn and layout-checked, both clients, longest translations, gamepad.
- Offline: every setting on the new page writes the same key and value as the old popout did (matrix over kinds x parts);
  "follows" label equals the real inheritance chain from ns.NAME_ROWS; the second line writes the guild key on players and the title key on NPCs.
- Upgrade check (Tools/upgrade-check.py): zero changed settings for existing players.
- In game, one run: shots of each kind and tab; stage vs the real plate for one kind.

## Performance
Pages build lazily (already). The stage is a handful of FontStrings, drawn only with the page open and redrawn on a
click or a change, no timer, no per-frame work. The page changes nothing in the plate pass. Check with Tools/perf only
if the stage uses new per-frame code (it should not).

## Existing players
No saved key is renamed or moved. Defaults and look keys stay as they are. The page id stays. Declare in the fix card;
run the upgrade check.

## Not known
- Which kinds the real stage should draw on retail (retail has fewer parts); the retail look is not planned yet.
- Plates/NameRowLook.lua and plateNameCounter were not read in this pass; the stage reads the same look the plates use.
- The real in-game look of the current page was not seen in a screenshot, only read in code.

## Decisions for you
1. Nameplate distance on the Size and distance ruler (edits the game's setting in place): OK, or leave it out and draw
   the edge only?
2. Does Min and max size stay under Text on Look too, or only on Size and distance (the mock links to it)?
3. Anything on the current page you want kept that the mock drops (Behind tab = the walls/hide delay, now on the ruler)?

4. Raise and shadow offsets are Default-only today, and Raise is two values on Forever (close and far, set by camera
   zoom). Per kind (needs new keys, a plate-pass change) or Default only, shown on every kind as "from Default"?
5. DECIDED 2026-12-17 (user: "pixels only. forget %. it was never right"; then "this isn't that serious"): per-row Size is
   whole pixels only, no percentage anywhere. Migration, once, at login, declared in the fix card: every saved Size %
   becomes round(% x 20) px (Fixed's height at 100%, measured: Tools/tests/name-sizing.md Q2-Q4, q471e, 3440x1440,
   UI 0.64), then the old key is cleared. A row with no saved Size still follows its parent. No per-screen or per-Size-by
   conversion: a Zoom player's names may come out a bit bigger, and a smaller screen a few px off; they change the number.
   The mock now shows Default at 20 px (Fixed's measured height); its other sizes (kinds 22-24, second line 20 = the name's default) are made up.
   Test: offline, the migration over saved profiles (Tools/upgrade-check.py) lists who changes and by how many px.
   Separate bug from the same run, not part of this: names are not sized again after a UI scale change.
6. Left / right (name X offset) is new, not a setting we have. Add it (a plate-pass change, new key with a migration
   default 0), or leave it out?

## Set aside (not part of this ask)
Show page rework with the game's name settings as per-row chips; the "Why is this shown?" panel with a trace mode in
NameKeptHere; the threat-display note (nameplateThreatDisplay, Nameplate Style > Smart, not confirmed which part
pulses). Earlier drafts of these were in this file (2026-12-17); say if you want them back as their own plan.

## Previewer grid 3 x 3 (2026-12-18, the user: "too tall ... more like 3x3. plan and mock")
Mock: view 3 of Tools/names-rework-mock.html (left: the user's shot, 2 columns x 5 rows; right: 3 x 3; a Size picker shows 20 / 30 / 50 / 80 px).

What the shot showed: the stage 480 wide, so the built layout (3 columns at most, fewer as names widen) fell to 2 columns and 5 rows.
Cause, proven in run qd582 / q? (2026-12-18): the page's own fit (StylePages.lua FitPreview) takes the stage's width from its parent's right edge;
the Names page's parent frame is 1 unit wide, so the fit falls to PREVIEW_W (480). It is 607 only until the next fit, and
closing and opening the settings does not bring it back. So the stage must set its own width: `stage.fixedWidth` = the settings card's
width (590, the `width` already passed to StyleEditorPage), the same way it now sets `fixedHeight`.

Layout: always 3 columns x 3 rows: Target, Friendly players, Group members / Enemy players, Hostile NPCs, Neutral NPCs / Friendly NPCs, Service NPCs,
Recent allies (empty ninth cell where Recent allies is off). Cell 190 x 64: the kind's label at the top, the name under it (anchored TOP, no longer
centered), its line under that. Stage 3 x 64 + 24 = 216 tall, at every size (was 190 old, 264 with 3 x 80, 424 in the shot).
A name too big for its cell (over about 22 px high or 170 wide): every name is drawn smaller by the same step so the kinds still compare, and a chip
on the stage's top edge says the real size ("50 px - shown smaller"). Nothing is shown when every name is at its true size.

Decisions (defaults chosen, change on a word):
1. Big names shrink, the stage never grows (a taller stage is what you called too tall). The chip is the only text added.
2. Ninth cell empty when Recent allies is off.
3. Cell height fixed at 64.

Build (Options.lua stage block only): STAGE_COLS fixed 3, cellH 64, fixedWidth 590, text anchored TOP under the label, fit by width and height
(the height check from the first build returns), chip. Remove the 2-column and 1-column fallbacks and the growing cellH.
Tests: Dev/NameStylePageTest.lua already audits the stage at 6 / 20 / 50 / 80 px and two window scales with Steps.Collisions; it changes to:
always 3 columns and 216 tall, width 590 after the window is scaled and after close / open (the check that run q? FAILed for), true size at 20 px, the chip
present exactly when fit < 1, no name touching its label. Menu Lab and a look at every shot as before.
Performance: unchanged (nine names measured and redrawn once on a page open or setting change; no timer, no per-frame work).
