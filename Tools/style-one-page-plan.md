# Style: one page, its switch on the Interface heading, names on their own (build plan, nothing built)

**2026-12-26: the page below was "too much" (the user). Now: a first view, Customize, Fonts, bars, shapes, as
`Tools/style-simple-mock.src.html`; Cast Bars, Text on You and each Vision have no row of their own. "The page" below is the old one.**

**2026-12-26, later: "mostly just previewer": built as `Tools/style-picture-mock.src.html`: name and choice under each
sample, and one More page (Customize and Fonts, bars, shapes in one).**

Status: 2026-12-25: step 1 (the rule) built, uncommitted (card `Tools/audits/2026-12-25-style-only-the-games-frames.md`); step 3 (the page, `Style/StylePage.lua`) built 2026-12-26, uncommitted, not seen in game (`Tools/tests/style-one-page.md`); Unload Style (step 2) not built. Mock: `Tools/style-one-page-mock.src.html`, built by
`Tools/style-one-page-mock-build.py` into `Tools/style-lab/out/`; https://claude.ai/artifact/EFvh68w3uRzZgdd5WkyPVa
How the addon works today is read from the code, not run in game. **Check** marks what the build has to prove.

## The ask

- Style > General's Pages tab goes ("i hate what we did with style general"). One **Style** page, its own line in the left
  list, right after Visions.
- One control per part, in place of the Theme tick, the dot and the turn-back arrow.
- Turning it off must not break what people don't expect it to: names over heads first of all.
- **Style itself has no switch** (user, 2026-12-25): it sits on the Interface heading, and Names has a box of its own.

## The rule

**The Interface switch, and Unload Style, only change how the game's own frames look. What Cinematic draws itself keeps working
and keeps its look, by its own page's switch.**

| Under the Interface switch (off: the game's look) | Not under it |
|---|---|
| Unit Frames, their Cast Bars, Personal Resources, Raid Frames, Action Bars, Cooldown Manager, Nameplates (bars, cast bars, marks), Chat Bubbles, Tooltips, Minimap, Combat Text, Text on You, Interface Recolor, Overrides | Names over heads, with their class, role and service icons |
| | Zones (`tintStyle`: zone moods, holiday moods) |
| | All Visions, Vitals, Roll and Emote Vision's looks |
| | Already out: Damage, Range and Quest Vision, Letterbox, Weather |

Combat Text and Text on You stay under it: off gives the game's own numbers back.

It is today's saved setting, `styleGeneral`, shown on the heading, so nobody's on or off is lost and turning it back on
brings back every part's Theme, My own or Off. "Style off" below means this switch off.

## What Style off breaks today

- `ns.NameStyleOn` (Core.lua) asks `ns.StyleOn(nil)`. Off: the game's plate text, no `NameIcons`, no service icons
  (`ns.NameServiceIcons`), and on Forever names shrink with distance (`ns.plates.FarWanted`).
- `tintStyle` is under `styleGeneral`, so Tint.lua's zone moods and Holidays.lua go with it.
- Visions' looks go too with Enable Style off, but stay with Style unloaded (`KEPT_LOOKS`). The two should agree.

History: Name Style left Style's switch 2026-12-06 and went back 2026-12-10, because the user couldn't find it under Style
(`Tools/audits/2026-12-10-name-style-back-in-style.md`). Now it stays on the Style page, in its own box, and only the switch lets go.

## The page

- Top line: no switch, only **Unload Style** at its right end.
- The stage, the strip of 17 themes, Fonts, bars, shapes (Interface Recolor and Overrides at its end).
- **Names** in its own box, always in view. Under it the list: **Interface** with the switch beside its heading, then
  **Visions** with none.
- Interface off: its rows grey out. Names, Visions, the themes and Fonts, bars, shapes still work, and the picked theme stays
  marked, since the Visions follow it. Picking a theme turns Interface on, as `ns.ApplyStyleTheme` does now.

| Part | Choices |
|---|---|
| Unit Frames, Personal Resources, Raid Frames, Action Bars, Nameplates, Chat Bubbles, Tooltips | Theme, My own, Off |
| Unit Frame Cast Bars, Cooldown Manager, Combat Text, Text on You, Minimap | On, Off |
| Names | Game, Cinematic: their own two themes (`nameTheme`), the same pick as the Names page's |
| All Visions, Damage, Range, Quest, Roll, Emote, Card Vision | Theme, My own |

- Names: a player on a dropped name theme, or on "main", gets a third choice, Yours, as on the Names page. With `plateNameStyle` off
  neither is picked, and picking one turns it on.
- Vitals has no row: it has no Theme choice today and its look isn't Style's to turn off. Its Style tab keeps its switch.
- Nameplate cast bars go with Nameplates.

## What to change

- **The words**: "Enable Style" becomes the Interface heading's switch. **Check** what else names it or links to it: search,
   `/cine find`, right-click switches, the left list's own switch marks, Welcome, profiles, translations.

1. **The switches** (Core.lua `PAGE_SWITCH`): `plateNameStyle` under `handleNames` only; `tintStyle` under `visualEffects`;
   `visionsStyle`, `lowHealthStyle`, `rollStyle`, `emoteStyle` under `visionsAll`, with Style loaded or not. `ns.StyleOn`'s
   list of exceptions and `KEPT_LOOKS` then become one rule.
2. **`ns.NameStyleOn`**: no longer asks `ns.StyleOn(nil)`. Its own switch and the Names icon's stay.
3. **General's font and sizes**: names (PlateParts.lua, PlateGuild.lua) and Visions (`FromGeneral`, `ns.VisionTextScale`)
   read them only with Style on. They must read the saved values whatever the switch says, or their text changes with it.
4. **One tick per part**: `styleThemeReach*` is shared today (Unit, Personal and Raid: Frames; Tooltips and Bubbles: Panels;
   all Visions: Visions). Each part gets its own, started from the shared one's value.

### Unload Style

These load only with Style today and names need them, so they move out of `ns.Module("style")`:

| File | Why |
|---|---|
| `Plates/NameThemes.lua` | Game, Cinematic, service icons |
| `Plates/NamePage.lua`, `Plates/NameSample.lua` | The Names page, which must still be there |
| `Style/RowKit.lua` | The Names page is built on it |

- `NameThemes.lua` makes the dropped themes from `Style/StyleThemes.lua`'s table. Players still on one need its colors with
  Style unloaded: move the name colors out to a small table. **Check** each of the 16.
- `ns.LOOK_C` and `ns.RoundBox` (the page's boxes) are in StyleThemes.lua too: move them to a file that always loads.
- The Names page's own link to Style, and the Visions' Theme rows, hide while Style is unloaded.

## Existing players: nothing they see changes

- Style off or unloaded, names on: they see the game's names now. `plateNameStyle` is written off for them, in every profile
  and backup, as `ns.NameStyleKeepOff` (Migrations.lua) did on 2026-12-06. Under the new rule they turn Names on once.
- As built, `tintStyle`, `visionsStyle`, `lowHealthStyle`, `rollStyle` and `emoteStyle` are **not** written off (that would change
  looks: Tint off isn't the same as Style off). A marker, `styleOffOld`, keeps the old reach for who had Style off, till they turn it on.
- A Vision's look switched off by hand stays off on its own page; the Style page shows it as My own.
- Known cost: someone who broke their names by accident stays that way until they turn Names on.
- **Check** the Auto-Hide UI profile, which turns Enable Style off: names went the game's with it. A player who already uses
  it must keep that; the user decides what a new pick of it does.
- **Check** picking the theme "The game's" (`ns.STYLE_GAME_OFF`, `ns.SettleStyleToGame`): it must not touch names.
- Anything the upgrade check still flags is shown to the user before it goes into `Tools/upgrade-declared.txt`.

## Tests

- A fix card and matrix per gate that moves (`/audit`). `namestylegatematrix`, `farnamesgatematrix`, `guildlinestylematrix`,
  `visionlooksgatematrix`, `holidaygatematrix`, `gateleftoutmatrix`, `stylepagegatematrix`, `modules.lua` and
  `stylebacklinks.lua` pin today's gates: every changed expectation needs the user's OK.
- New matrix: Style on, off and unloaded, against names, icons, far names, zone moods and each Vision's look. The right
  column of the rule's table must read the same in all three.
- `Tools/upgrade-check.py`; the Menu Lab's `--menu` on both clients and `--menu-changed`; the built page beside the mock.
- One game run per client: names, Style off, names again; then Unload, reload, names again.

## Performance

- `ns.NameStyleOn` runs per name-only plate as it's laid out: it loses one check, nothing added.
- The switch table is read as now, no garbage.
- With Style unloaded, four files load that didn't: **measure** their memory and load time. The page itself is made on first
  open, so it should cost little until then.
- The Style page paints as it shows and on a change, never per frame.

## Order

1. The rule: switches, names, migration, matrices. It stands on its own and fixes the breakage without the new page.
2. Unload Style: the files moved out.
3. The page, the per-part ticks, the left list.
