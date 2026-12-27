# Names > Style: every name, one page (build plan, nothing built)

Status: plan, 2026-12-25. No `.lua` changed. Mock: `Tools/names-one-page-mock.src.html`, built by
`Tools/names-one-page-mock-build.py` into `Tools/style-lab/out/`; https://claude.ai/artifact/GTVWgupBWyHwLX5ByLdZhn
How the addon works today is read from the code, not run in game. **Check** marks what the build has to prove.

## The ask

- The Look and Size tabs become **one page**, the way Nameplate Style did: names on top, a few rows under them, nothing scrolls.
- **Two themes for names: Game and Cinematic.** The other name themes go. The 16 main themes stay for the rest of the interface.
- **Cinematic** is the "Quiet" look, with service NPC icons in front of names.
- **New players start on Game.** Existing players' names look the same after the update.

## The main rule: a new page over the same settings

The page reads and writes the keys names have now (`plateName...`, `nameLook<kind>...`, `nameService...`), through the same
fields (`Style/Studio/Frames/Names.lua`). No key is renamed or moved, so shared profile codes keep working.

| New saved setting | What | Starts as |
|---|---|---|
| `nameServiceTextOwn` | You picked Text for titles while the theme gives icons | off |
| `nameThemeKept` | The dropped theme you had, so its card stays after you try another | none |
| `nameServiceShowKept` | Service NPCs were on Titles only before Cinematic turned their names on | none |

One default changes: `nameTheme`, from "main" (follow the main theme) to "game".

## What stands in the way today

1. **Service NPCs show their title without their name by default** (`nameServiceShow = "title"`, set on the Show tab). So on a
   fresh setup Cinematic would show an icon alone, with no name beside it. Picking it turns their names on (Themes, below).
2. **Icons only exist for the kinds ticked on the Show tab**, and Flight masters, Innkeepers, Bankers and Stable masters start
   unticked (`ServiceIcon` asks `KindOn`). The mock's innkeeper would have no icon.
3. **A theme can't turn icons on.** They're a plain on/off (`nameServiceIcons`), not part of a look. Saved settings hold every
   default, so "off" can't be told from "never touched".
4. **A theme can't color enemy players.** Its Hostile color is for NPCs only (`PaintName`); enemy players get the game's red.
5. **Recent allies ignore the theme**: their row has its own light blue (`ally`).
6. **The icon is drawn as the line under the name** (`Plates/PlateGuild.lua`, `Refresh`). In front is new.

## The page

Sizes, colors and parts are `Plates/PlatePage.lua`'s: 611 wide, names on a stage 140 high, one bordered box of two columns.

| Look | Change it for |
|---|---|
| Theme, Name, Second line, Shadow & glow, Size and distance | Your target, Group members, Friendly players, Recent allies, Enemy players, Hostile NPCs, Neutral NPCs, Friendly NPCs, Service NPCs |

- **The stage** shows one name of each kind at its real pixel size. Click one to open that kind. An opened page shows one name, with a
  corner list to pick which where the page is for all names. The drawing is today's `DrawSample`.
- **A dot** at the right of each kind is the color its name comes out as (`NameResolved`). A gold dot at the left means it has
  settings of its own; a click clears them, with Undo.
- **Back** and Esc go one step up. **Undo** sits on the stage after a change.
- **Nine rows need 338 px** under the stage: 488 with it. Nameplate Style's trial had 498. **Check first**, in Menu Lab, in all six languages.
- Shared pieces (`Line`, `Box`, `Column`, `Head`, `Segments`, `Swatches`, the row controls) are local to PlatePage.lua. They move
  to one shared file used by both pages, with Nameplate Style's own checks proving it didn't change.

### What each line opens

| Page | Rows | Under More |
|---|---|---|
| Theme | Game, Cinematic, and **Yours** for a player on a dropped theme | |
| Name | Size, Font, Outline, Colors | Color by, Class colors for friendly names, Opacity, Outline color |
| Second line | Size, Color, NPC titles (Show as, Icon size, Brackets) | Opacity, Match the name's letters, and its own Font, Outline, Outline color, Shadow |
| Shadow & glow | A switch each: Shadow, Glow, Band | Shadow: Strength, Across, Down. Glow: Color, Strength, Size, Around. Band: Color, Opacity, Around, Border |
| Size and distance | Names are, Far names, Never smaller than, Never bigger than | Close raise, Far raise, Hide delay, Fade time |
| A kind | Color, Size, Font, Outline, Second line, Shadow & glow, and its Minions or Kinds | Opacity, Outline color |

Rows the mock left out, given a place here:

- **Shadow Across and Down**, for all names, on Shadow.
- **A kind's own smallest and biggest size:** on its More, only while one is saved, as now.
- **A kind's own "Color by"** (The game's, The plate's): on its More for players, only while one is saved. Otherwise Color's dots cover it.
- **The page switched off:** the rows go gray, and today's note stays (`ns.NameStyleOffNote`).
- **The game's class color option** keeps its warning (`ns.AskGameSetting`).

Leaving: the two tabs, the ruler, the live size line and the camera note.

### Color's dots on a kind

| Dot | Writes |
|---|---|
| Default | clears the kind's color settings |
| Class (players only) | `Colour = "class"` |
| A color, on players or Your target | `Colour = "one"` and its color |
| A color, on NPCs | `Hostile`, `Neutral` or `Friendly = "custom"` and its color |

### Retail

No Recent allies (eight kinds). Size and distance has just Same size and Raise, with Hide delay and Fade time under More. The
three-distance stage picture is Forever's only.

## Themes

- **`Plates/NameThemes.lua` keeps every look it has.** Only the list offered shrinks (`ns.NameThemeList`), so anyone on a dropped theme
  is still drawn by it. `ns.NameThemeByKey` finds them all.
- **Yours** is a third card, for a player on a dropped theme or following a main theme that styles names. It shows their look. Picking
  Game or Cinematic keeps the old choice in `nameThemeKept`, so the card stays and they can go back.
- **Picking a theme changes `nameTheme`,** and Cinematic one more thing, next. Changes you made yourself stay on top, and the cards are
  drawn with them, so a card shows what you'd get.
- **Picking a theme leaves service NPCs' names as they are** (decided 2026-12-27, in place of the next line): NPC titles has a Name row,
  Show or Hide, the same setting as Service NPCs' Show. With Hide the preview shows the icon or title alone. Brackets only with Text.
- **Until 2026-12-27, picking Cinematic turned service NPCs' names on** (decided 2026-12-25): Titles only on the Show tab becomes Names and titles
  (`nameServiceShow = "name"`), so the icon has its name beside it.
  - It happens only on a pick on this page, never from an update, a profile or a shared code.
  - One Undo puts back the theme and Titles only together.
  - Picking Game or Yours later puts Titles only back too, unless you changed Show yourself in between: then yours stays.
  - The Show tab's list shows Names and titles, and you can set it back there. Then the icon stands alone.
  - It changes only whether a name shows with its title, not which NPCs show or when: those stay the Show tab's.
- **Picking Cinematic always brings its icons** (decided 2026-12-27): Text picked for NPC titles (`nameServiceTextOwn`) is cleared, also
  by clicking its card while on it. The same Undo puts it back. Nobody's saved Text changes until they pick the card.
- **Main themes stop restyling names** for everyone on Game or Cinematic. A player who follows one today keeps following it until they pick.
- The main theme cards show a sample name in that theme's name look (`StyleThemes.lua`, about line 2003). It would promise something
  a pick no longer does, so it's drawn in the player's own name look unless they follow.

### Cinematic's look

| | |
|---|---|
| Friendly NPCs | cream `#f1ead9` |
| Friendly players, group members, recent allies | pale blue `#c9d6ff` |
| Enemy players and hostile NPCs | soft red `#ff6b5e` |
| Neutral NPCs | soft yellow `#ffd977` |
| Name | the usual font, 20 px, thin black outline |
| Second line | 15 px, gray `#c4c4c4` |
| Service NPCs | an icon in front, 26 px |

- **Enemy players:** the theme's own setting (`Enemies = "custom"`), read in `PaintName` and the preview. Only a theme can give it.
- **Recent allies:** a theme that names a color for them comes before the row's light blue. A color the player picked still wins.
- **Lost with fixed colors:** friendly players flagged for PvP aren't green, and group members no longer have a color of their own.
  Themes with custom colors already work that way.
- **Other alphabets:** the usual font keeps the game's own letters for Russian, Korean and Chinese.

## The icon in front

- **Its own text beside the name**, as today's line is its own text under it: the icon's right edge is held to the name's left
  edge, 5 px away. Nothing measures the name, so it works in fights, where the game hides a name's width.
- **The name doesn't move.** It stays centered over the head and the icon hangs off its left. The mock centers the two together, about
  15 px different. A title can arrive a moment after the name, and a name that moved then would jump.
- **Name hidden, title only** (Show set back to Titles only on Cinematic): the icon stands alone, centered where the title would be. When the name comes up (your target), the
  icon fades out there and in at the name's side; it doesn't slide.
- **Which icon:** today's table (`SERVICE_ICONS`, the profession icons), for every kind, ticked or not. A title with no icon shows only the
  name. Quest givers and Other titles have none.
- **Icon size** is times the theme's: 100% is 26 px on Cinematic, 20 px elsewhere.
- **Show as > Text** on Cinematic writes `nameServiceTextOwn` and brings the title back under the name.
- **Icons turned on without Cinematic** stay under the name, for the ticked kinds, at their size: nothing changes for those players.
- **Glow and band** go around the name and the icon. `ns.PlateLine2Box` learns the side it's on.
- All five places that read `nameServiceIcons` go through one function, so names, matches and the preview can't disagree.

## Existing players

One upgrade step, once per save, the way `ns.NamesAloneKeep` does it (`Migrations.lua`): where `nameTheme` isn't saved, write "main", which is
what it meant. It covers the live settings, saved profiles, reset points, backups, deleted profiles' backups, and older shared
codes as they're imported. A new install is only marked done.

| Player has | They see |
|---|---|
| Never touched themes | The same names, Game picked |
| A main theme, names following it | The same names, Yours picked |
| Bold, Subtle, Storybook, Subtitle, Lantern, or a main theme's names picked by hand | The same names, Yours picked |
| Service icons on | The same icons, under the name |
| Own settings on any kind | The same, with gold dots |
| An older shared code | As it looked when it was made |

**Proof before it ships:** an offline check loads the old code and the new on the same save and compares every kind's name: font, size,
outline, shadow, color, glow, band, second line, icon and its place. Saves: the author's own on each client, every built-in
profile, one per dropped theme, one following each main theme, icons on, each Show as and Brackets choice. Any difference fails.

**And for the names Cinematic turns on**, its own check: from Titles only and from Names and titles, pick Cinematic, then Undo, or Game, or
Yours, or change Show by hand first. Each ends with the Show setting the rules above say, and the update alone never changes it.

## Pages, links and words

- The page keeps the id `Name Style`. Search, favorites, `/cine find` and links from other pages still land on it, and the ones that opened
  the Size tab open Size and distance (`LazyPageDefaults.lua`).
- "Name theme", "Position" and "Distance" stay as search words.
- The words are the mock's. "Follow main theme" leaves the page.
- What's new gets one entry: the page, and the Cinematic theme.

## Performance

- **Names in the world:** one more yes/no per line drawn (in front or under) and the same number of frames and texts as today. The line
  already sets its place each time it's drawn, which during a fade is every frame, so nothing is added there. No new tables or
  text: icons are kept by title, as now.
- **Icons for unticked kinds:** worked out once per title, then kept.
- **Theme lookups** keep their steps. The theme's icon choice is worked out when a setting changes, not per nameplate.
- **The page:** each view is made the first time it opens, then kept. The live size line, which looked twice a second, is gone. Nothing runs while closed.
- Measure in `Tools/sim` with 40 nameplates, half of them service NPCs, Game against Cinematic and against today's code. It has to stay within
  today's noise.

## Build order (one build, one test run, one commit)

1. The before and after check, on today's code. It has to pass against itself.
2. The nine-row fit trial in Menu Lab, both clients, six languages. If it doesn't fit, the stage loses the height, not the text.
3. Themes: the shorter list, Cinematic, enemy players' and recent allies' colors, service NPCs' names on with it, the upgrade step. Run both checks.
4. The icon in front, alone and beside a name. Run the check and the speed bench.
5. The shared page pieces moved out of PlatePage.lua. Run Nameplate Style's checks.
6. The page: stage, rows, then each opened page, then Theme and Yours.
7. Links, search words, What's new.
8. `upgrade-check.py`, `rulewalk.py`, Menu Lab on both clients, then `--menu-changed`.
9. One game run on Forever, extending `/cine debug namestylepage`. A short one on retail.

**The game run answers:** does every view fit in the game's letters; does the icon sit right beside a real name, near and far, zoomed in
and out; does it stay put as a name fades in; does an innkeeper's icon come up on first sight; do a fight and leaving it change anything.

**Checks that pin today's page** and need new expectations, each listed for your OK: `check.lua` (themes), `themestripfit`, `styletabs`,
`stylebacklinks`, `namesoffwarning`, `guildlinestylematrix`, `auctioneernames`; in game, `NameStylePageTest`, `NameScaleTest` (its Size tab steps), `StyleStudioTest`.

## For you to decide

1. **Names of service NPCs on Cinematic.** Decided 2026-12-25: picking Cinematic turns them on, with Undo.
2. **The name stays centered, the icon hangs left.** Planned, so names never jump.
3. **PvP green is lost on Cinematic.** Planned: accept it, as Quiet's point is one calm color for friends.
