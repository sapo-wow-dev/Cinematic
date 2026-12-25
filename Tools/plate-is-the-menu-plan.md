# Nameplates > Style: one plate, one page (build plan, nothing built)

Status: plan, 2026-12-24, rewritten for the simpler mock: `Tools/plate-is-the-menu-simple-mock.html`. No `.lua` changed.
(The first mock, `Tools/plate-is-the-menu-mock.html`, with its three sections, is dropped.)
Read from code, not run in game: everything about how the addon works today. Marked **check** where the build has to prove it.

## The ask

Six tabs (Quick, Default, Layout, Auras, Cast Bars, Smart) become **one page**: the plate on top, ten rows under it.
Nothing scrolls. Existing players' plates look the same after the update.

## The main rule: a new page over the same settings

The engine keeps its rows and its saved keys. The new page reads and writes those, so there is no
conversion that could go wrong, shared profile codes keep working, and going back a version is safe.
New saved settings are few:

| New setting | What | Existing players | New installs |
|---|---|---|---|
| `plateSmartCombine` | What overlapping Smart rules do (below) | off | on |
| `plateTypes` | A type's own values: `{ player = { plateStyleHeight = 1.2 } }`, a hidden part included: `{ player = { hide = { Buffs = true } } }` | empty | empty |
| `plateThemeYours` | Your own plate, kept while you try a theme | empty | empty |
| `styleOver_platePartCrowd` | Crowd control's own switch | "row": goes with Debuffs, as now | the same |

## Today: what stands in the way

1. **The first fitting rule takes the whole plate.** Mark, size, opacity and look come from the first rule
   that fits; only color falls through to the next (`PlateLook`, Plates/PlateParts.lua). So with Target
   above Far away, your far target does not fade, though both lines are on.
2. **Target colors the bar too**: `targetColorBar` starts on, so turning Target on tints the bar purple. The mock's
   Target line starts with no bar color.
3. **Aggro on you ships with no mark and no color**, so "Cinematic's" has to give it one.
4. **Five switches, not one**, under the page's own: `plateLayout`, `plateAuras`, `plateCastStyle`, `plateMarks`
   beside `handlePlateStyle`. A player can have saved values under a switch that's off.
5. **Per type exists in three shapes**: Layout has four types, each a whole copy of All plates; colors have
   six kinds; the game's aura settings have three groups. The rest (height, texture, font, cast bar) has none.
6. **Retail has no Layout.** Position, name in bar, alignment and hanging parts are Forever only.
7. **Two settings are called Theme.** Quick's (`plateQuickTheme`: The game's, Cinematic) is a whole plate. Default's
   (`plateTheme`: Follow main theme, one per main theme, Clean, Minimal) is only the bar's texture and border.
8. **Parts hide in different ways**, and four of the fourteen have no plain on and off (table under Parts).

## The page

The plate stays on top, always. The space under it is either the rows or the one thing you opened, with a Back arrow.

| Row | Shows | Opens |
|---|---|---|
| Theme | the one in use | Preview cards |
| Parts | | Every part, with a switch each |
| Size and spacing | the size | Size, Balanced, Stack enemies |
| Target, Mouseover, Focus, Aggro, Far away, Not your kill | what it does, and a switch | Its settings |
| Your own rules | how many | Today's rule editor |

- **Click a part of the plate** to open its settings, drag it to move it. The click layer is `Plates/PlateStagePicker.lua`, as now.
- **Back** goes where you came from: a part opened from Parts goes back to Parts, one clicked on the plate to the rows. Esc does the same.
- **A page has six rows at most.** The common ones come first, the rest under **More**, bar and cast colors under **Colors**.
- **Ten rows fit** (trial, 2026-12-24, offline). In the real settings window, with the addon's own fonts and switches: 310 of 314 px
  used, 4 spare, a 184 px plate stage over ten rows of 30 px. The same in English, German, French, Russian, Chinese and Korean, nothing
  cut; Parts has 40 px spare, Target and Cast bar 88. New words were translated by hand for the trial, and text widths offline
  are about 6% out. An eleventh row doesn't fit: Smart would then go behind one row.
- **The stage has to drop today's strips.** Today's is 274 px and keeps about 128 for its Preview list, guides and margins. At 184 with those
  strips the plate is drawn at 0.63, against 1.64 today. Without them it's 1.55 to 1.82, so today's size. So the unit picker is
  one small corner button, with no row of its own under the plate.
- No sentences on the page, rounded corners, gold only on what's picked and on Back.

## Theme

- A row, then a page of cards: today's Quick themes (`THEMES`, `ThemeWrites` in Plates/PlateQuickPage.lua). A theme is a list of
  choices, measured for the player's own plate size, so it isn't raw numbers.
- `platequick` keeps its writing code; only its page goes. The welcome window's `PlateQuickPickTheme` keeps working.
- **Yours** shows once something is changed. Picking a theme first saves everything any theme writes, plus `plateTypes`, to
  `plateThemeYours`, then clears `plateTypes`. Yours puts it all back. Smart is never touched by a theme.
- A player whose plates differ from their theme starts on **Yours**, with nothing written.
- **The other "Theme"** (`plateTheme`, texture and border) stops being called that. It becomes **Bar style** under Health bar, More, same
  setting, Follow main theme first. Its Clean and Minimal stay there: they aren't whole plates.
- Slim and Bold are drafts. They need a texture, border and font, which today's themes don't set, so `raw` lines are added for those.
- On retail a theme skips what retail can't do, and one that would then match another isn't offered.
- **Five previews at once work** (trial, 2026-12-24, offline, Forever). A theme's values are put on, one small plate is dressed by the real
  drawing code, and the settings are put back, all in one go. Each came out the same, piece for piece, as the theme really saved;
  the settings were unchanged after; no game setting was touched. What the page has to do for that:
  - Put `plateLayoutData` back whole. Putting back value by value leaves empty tables in the player's settings (`ThemeWrites` does today).
  - Dress a preview again only through the same steps. A plain redraw, or the pretend cast starting over, brings the saved look back:
    the small plates hold one still cast.
  - Hold the layout's switch check while the values are on. It wasn't set off in the trial, but it could redraw live plates.
  - One theme a frame, then kept. Offline: about 25 ms to work out Cinematic, about 5 each for the rest, 2 to 4 to dress each,
    and about 2 MB of garbage in all, once. The game's own drawing isn't in that.
- **Width and Height don't show on any preview today**, only on real plates (`SetPlateSize`, Plates/PlateParts.lua). Slim and Bold would look
  like The game's, and Size and spacing would move nothing on the big plate. The preview has to size its bar too: new work, step 4.
- **Retail can't show them:** its previews are drawn by hand, not the game's plate. There the page is a list of names.
- **Fixed 2026-12-24:** the name stayed in the bar after Cinematic, and stayed over it going from a Name width to Name in bar
  (`SpanName`, Plates/PlateLayout.lua). `Tools/offline/platelayout.lua` checks every name setup to every other. Not seen in game.

## Parts

Two columns, bars left, icons around them right. Pointing at a row lights that part up on the plate, the ones a plate rarely has included.

| Part | What its switch writes | Notes |
|---|---|---|
| Health bar, Name, Level box, Cast bar, Debuffs, Buffs, Raid marker, Elite mark | `styleOver_platePart...`: Off is "hide", On is "row" | Level box: Forever only |
| Spell name, Spell icon, Can't interrupt | `plateCastText`, `plateCastIcon`, `plateCastShield` | Dimmed while Cast bar is off |
| Crowd control | `styleOver_platePartCrowd`, new | Today it hides with Debuffs, and can't on its own |
| Class icon, Soft target icon | No switch, only the > | Class icons belong to the Icons tab, the soft target icon to the game |

- **The mock is wrong on the last row:** it draws a switch on both. A second switch for class icons would fight the Icons tab, and the author
  took Class icon out of Quick on 2026-12-04.
- **On isn't "always".** On leaves the part to the Show tab, which can still hide it in CineMode. Off beats the Show tab, as Overrides does now.
- **The Overrides tab stays** on the Style hub and shows the same values. If its switch is off, our switches would do nothing: they're
  grey then, with that switch in the page's head.
- **Threat glow, Target highlight and Quest/widget icons** have overrides too but no spot on the plate. They stay on the Overrides tab only.

## Inside a part

- **Type picker** in the head: All plates, Enemies, Neutral, Friendly NPCs, Players. Ids are Layout's: `hostile`, `neutral`, `friendly`, `player`.
  It goes back to All plates when you leave. A gold dot marks what's only that type's.
- **The switch in the head** is the Parts page's switch. With a type picked it hides the part on that type alone, which is new.
  The Parts page always changes all plates.
- **Reading a value:** the type's own, else All plates'. Set back to All plates' value, it's removed.
- **Layout's own copies:** left as saved. The first edit of a type that has one turns it into only what differs
  from All plates, with the same picture. After that a change to All plates reaches the type, which it didn't before.
- **All plates only** (one setting in the game, or one table): size, stacking, simplified plates, Balanced, cast colors, aura scale
  and padding, the important and at-you cast marks. With a type picked those rows are hidden.
- **Switched-off settings:** `plateLayout`, `plateAuras`, `plateCastStyle` are never turned on by opening a page or flipping something else. (Picking a
  theme may turn Layout on, as Quick's choices do now.) A part whose
  settings are under one that's off is grey, with that switch in the head in place of its own.

| Page | First | More |
|---|---|---|
| Health bar | Height, Width, Colors | Bar style, Texture, Border, Text (percent, value), Position |
| Health bar colors | Enemies, Neutral, Friendly NPCs, Players (enemy), Players (friendly), Fade | |
| Name | Size, In the bar, Bar's color | Alignment, Font, Outline, Width, Opacity, Position |
| Cast bar | Height, Width, Seconds left, Who it's cast at, Colors | Texture, Border, Spark, Important mark, Position |
| Cast bar colors | Casting, Channeling, Can't interrupt, Interrupted | |
| Spell name | Size, In the bar | Font, Outline, Color, Position |
| Debuffs | Size, Side, Numbers, Shows on, Position | |
| Buffs, Crowd control | Size, Side, Shows on, Position | |
| Raid marker, Class icon | Size, Side, Position | |
| Level box, Spell icon, Can't interrupt, Elite mark, Soft target icon | Size, Position (Spell icon: In the bar) | |
| Size and spacing | Size, Balanced, Stack enemies | Simplified plates, Stack friends, Aura scale and padding |

Not in the mock, given a place here:

- **Shows on** (Creatures, Enemy players, Friends): the Auras tab's ticks for which plates have them. Crowd control's are the game's crowd control
  tick for creatures and its "big" tick for players and friends.
- **Hang on, gap:** opens from Position. Position then reads as the gap. The mock's Side is Quick's list, a short way to the same thing.
- **Custom center:** two sliders under Balanced, only while a save has Center on Custom.
- **Custom border and fade colors:** a swatch on their own row, while Custom.
- **Cast background, shadow, rarity mark, mark height, whether a part counts for Balanced:** on their part's More. Anything that would make a page
  longer than six rows goes one step in, never to a scrollbar.
- "Not your kill" color shows with the colors only while a player has changed it; Smart has its own line for it.
- **Show in row** stays in the page's head.

## Smart

| Line | Rows it is | Notes |
|---|---|---|
| Target | `target`; Out of range = `targetOutOfRange` | Fade: opacity 50%. Fade and pale: as it ships today |
| Mouseover, Focus | `mouseover`, `focus` | |
| Aggro | Cinematic's: `aggro` + `aggroother`. The game's: `plateGameThreatBar`, `Progressive`, `Flash` | |
| Far away | `allPast30y` or `allOutOfRange` | Made when first turned on |
| Not your kill | `tapped` | |
| Your own rules | every other row | Today's rule editor, unchanged |

- **Target's Bar color** is in this mock, with "none". New installs start with none; existing players see the purple they have.
- **Aggro is a switch, and Cinematic's / The game's is inside.** It reads what's really on, the game's own option included. On starts with
  Cinematic's, Off turns off whichever was on. Cinematic's holds the game's bar color off; Off lets go of it. A player with both sees both
  picked until they choose. "On you" gets "none" too. Pink is written only if that row is still as it shipped.
- **Target's switch** turns both its rows off. Turned on again, Out of range comes back as it was in this session, else as it ships.
- **When** has three choices. Anything else (a rule, In cities) reads "Custom", and picking it opens the editor.
- **Extras:** a line whose row has more set than the line shows (size, opacity, a font) says "+2" and opens
  the editor. Nothing a player set is hidden.
- `plateMarks` off (Smart's own switch): the lines are grey, with that switch over them.

### Overlapping rules

`plateSmartCombine` on: each thing (mark, bar color, size, opacity) comes from the first rule that sets it.
So your far target keeps its arrow and fades. Off: as today, the first rule takes the plate.

It's one line on the Your own rules page, "When rules overlap: Combine / First one wins". It has to be a choice,
because Combine changes what an existing setup looks like.

New installs' order: `tapped, targetOutOfRange, target, mouseover, focus, aggro, aggroother, allPast30y, npc`.

## Carrying over players' rules

| Player has | They see |
|---|---|
| Never touched Smart | All lines off. The unticked Fade 40, 28, 11 and Fade non elite are in Your own rules |
| Target, Focus and the like on | The same lines on, with their colors |
| Fade 40, 28, 11 on | In Your own rules, still on. Far away is off |
| A changed order | Their order, still used. The lines on the page are always in the page's order |
| Second rows or a Who (`target2`, `targetEnemy`) | Your own rules |
| Ultra responsive nameplates, or a profile with it | As today: the module writes "First one wins" |
| Aggro on you with no mark or color | Cinematic's, On you: none |
| A part hidden, by Quick, Layout or Overrides | Its switch off on the Parts page |
| Debuffs hidden | Debuffs and Crowd control both off |
| A part set to always Shown | Its switch on, the saved value left alone |
| A plate theme (Default's) | The same one, under Health bar, More |

One upgrade step, once per save, that writes a single value: `plateSmartCombine = false` in the live settings, each
saved profile, each reset point and any shared code from before. New defaults (Target's bar, the order, Far
away) are pinned for old saves the way `SMART_OLD` does it now. No row is renamed, moved or deleted.

**Proof, before anything ships:** an offline check loads the old code and the new on the same save and compares
what each sample plate gets (mark, colors, opacity, size, look, place, cast bar). Saves: the author's own on each client,
every built-in profile, plus made-up ones for each table row above. Plates: target, focus, mouseover, attacking you,
attacking another, far, tagged, each type, with each part hidden and shown. Any difference fails.

## Pages, links and words

- One page keeps the id `Nameplate Style`. The other five ids still open it: Quick on Theme, Layout and Auras on Parts, Cast Bars on Cast bar,
  Smart and Default on the rows. Links, favorites, search and the last open tab keep working.
- Players used to "Quick" or "Layout" find them by search: old names stay as search words.
- The words are the mock's: Theme, Parts, Size and spacing. "Look" isn't used.
- Touches: `Options.lua` (page, hub entries), `Style/StylePages.lua` (sections, `styleChanges`), `Style/StyleOverrides.lua` (crowd control),
  `Style/Studio/Frames/Nameplates.lua`, `Style/Studio/Frames/CombatBand.lua` (the nameplate cast bar), `Plates/` (PlateQuickPage, PlateLayoutPage,
  PlateParts, PlateRowLook, PlateLayout, PlateThemes), `Style/PlateCastStyle.lua`, `Style/PlateHealthStyle.lua`, `Core.lua`, `Migrations.lua`,
  `Profiles/ProfileModules.lua`, `docs/guides/style.html`, What's new.
- The cast bar editor is shared with the unit frames. Only the nameplates' view of it moves.

## Performance

- **A type's own values:** nothing added while no type has any, by one kept yes/no. With some, each plate's type is worked
  out when its unit comes or changes side, and looks are kept per type and row, as they're kept per row now.
- **Hidden parts:** the overrides are already read once a tick for every part. Crowd control adds one. A part hidden on one type
  goes in the pass that already handles kinds with parts of their own, and only while a type has one.
- **Combine** asks further down the rules on each plate refresh, instead of stopping at the first. It stops as
  soon as mark, color, size and opacity are settled. Aggro and distance are the costly questions, so their
  answers are kept for that pass. Measure in `Tools/sim` with 40 plates, both settings; it has to stay within today's noise.
- **Previews:** up to five plates made once, when Theme first opens, one a frame, and drawn again only on a change. No
  replaying casts, so nothing runs per frame. What five plates cost the game itself is measured in the game run.
- **Pages:** each is built the first time it's opened, then kept. Nothing runs while the page is closed.

## Build order (one build, one test run, one commit)

1. The offline before/after check, on today's code. It has to pass against itself.
2. Done 2026-12-24: both trials passed (The page, Theme).
3. The drawing code, each run through the check: `plateTypes`, then crowd control's own switch, then Combine.
4. The page: the plate (its Width and Height drawn too, no strips), the rows, one opened page and Back.
5. The parts' own pages with More and Colors, then the Parts page, then Size and spacing.
6. Smart's lines.
7. Theme and Yours. Last, because it writes what all the others show.
8. Old page ids, search words, docs.
9. `upgrade-check.py`, `rulewalk.py`, Menu Lab on both clients and `--menu-changed` for long languages.
10. One game run on Forever, extending `Dev/PlateMatchTest.lua`: the six tasks, a theme and back to Yours, a part switched off and on, a
    part hidden on one type, a type's own value on a real plate, a far target with Combine. Retail gets its own short run: it lacks Layout.

Existing offline checks that pin today's page will need new expectations, among them `platequick`, `platelayoutpage`,
`styletabs`, `styletabsmatrix`, `stylequickpagesmatrix`, `smartdefaults`, `castquick`. Each changed expectation is listed for the author's OK.

## To check early

- The game's aggro bar color: which client versions have the setting, and whether holding it off works in a fight.
- What `plateLayout` and `plateAuras` start as for new installs (not found where the other defaults are).
- Changing cast bar settings per type: today's code keeps one look for all plates' cast bars.
- Crowd control hidden apart from Debuffs: both lists sit in the same auras frame.
- What retail's page keeps: no Position, In the bar, Side or Alignment, so some parts are left with Size only or nothing.

## For the author to decide

1. **Overlapping rules for existing players.** Planned: they stay on "First one wins" and can switch.
2. **Themes.** Planned: ship The game's, Cinematic and Yours, plus Slim and Bold if approved in Menu Lab.
3. **Default's "Theme" list.** Planned: renamed Bar style, under Health bar, More.
4. **Class icon and Soft target icon.** Planned: on the Parts page with no switch.

## Built 2026-12-24: where it differs from the plan

- Smart's shipped defaults didn't change. Target turned on for the first time keeps its row as shipped; with Combine on it leaves the
  bar's own color. Aggro turned on writes pink for "On you" only while that row is as shipped. The Far away row is made when it's first
  turned on.
- A part hidden on one kind of plate is kept in that kind's own values (`plateTypes`).
- "Edit rules" and a grid row's Customize still open the old grid and its editor, now with a Back button to this page. The game's own
  aggro display lists stay in the grid: the only place with a "The game's" choice.
- Raid marks and elite marks up or down: Size and spacing, More (retail's "All marks" line left the grid).
- An Undo button on the plate while the last change was made on this page.
- Reset page also turns hidden parts back on.
- Retail's themes are names without pictures.
- Slim and Bold aren't in: their look needs the author's OK first.
- `/cine debug platestyle` (Dev/PlateStylePageTest.lua) is the page's game run; offline, Tools/offline/platepage.lua (`kit` runs the same
  test in pretend time). The old tabs' steps left Dev/PlateMatchTest.lua and Dev/StyleStudioTest.lua.
