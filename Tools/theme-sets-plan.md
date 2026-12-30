# Style: The game's, Class, Basic

Mock: `Tools/theme-sets-mock.src.html` + `Tools/theme-sets-mock-build.py` -> `Tools/style-lab/out/theme-sets-mock.html` (git-ignored: game art).
Clickable: https://claude.ai/artifact/QuGkGnoRHHt2ENg6MCCa61
Status: 2026-12-29, mock and plan only. Nothing built. The user's own words are marked (user); the rest is a proposal.

## What it is
- (user) The class themes are the **Class** set; all the others are the **Basic** set.
- (user) The Style page shows The game's, Class and Basic in place of the strip of themes.
- (user) Class and Basic open a theme builder: pick a theme, turn its parts on or off.
- (user) Class has rules of its own: other players in their own class's art, animation on or off.
- One set at a time. A click on Class or Basic puts it on with the theme it last had (first time: Auto; Moonlit Glade stands in for Basic's in
  the mock) and opens its builder. The game's just puts the game's look on. Each set remembers its theme, parts and rules. Each click is one Undo.
- The rest of the Style page stays: the six samples with Theme / My own / Off, and More.

## The builder (one page, both sets)
- Top: a live picture of the parts. A click on a part turns it off or on; a hover lights its switch, and the other way round.
- Middle: the strip of themes. Hover previews, click picks. Your own saved themes go at the end of Basic's.
- Bottom: a switch per part. Off = the game's own look there.

| | Class | Basic |
|---|---|---|
| Themes | Auto, then the 13 | today's 16, then your own |
| Parts | Player, Target & Focus, Pet, Party, Minimap, Cast Bar, Action Bars | Unit Frames, Personal Resources, Raid Frames, Action Bars, Cooldown Manager, Nameplates, Tooltips, Minimap, Chat, Combat Text, Visions |
| Rules | Animation, Other Players, Rares & Elites | none |

- **Auto** (user, 2026-12-29: always the first option, and the default) wears the class of the character you log in to, so one profile fits all your
  characters. The setting saves "auto" itself, never the class it found; the class is read once at login.
- A part you've styled yourself says My own by its switch, and a picked theme leaves it alone, as today.

## Class rules
- **Animation**: on, off. Only your own frame moves. Off needs a still picture of every moving piece: they were cut out of the art. In the mock
  they stand at their first picture; the Rogue's drips and the Monk's feathers need a look in game.
- **Other Players**: Their Class, Mine. Covers target, focus, party and target's target. A player whose class the game keeps secret has the game's frame.
- **Rares & Elites**: Dragon, Mine. My addition. A normal creature always wears yours, as now. A boss counts as an elite.
- A rule is grey while the parts it needs are off.

## Decisions for the user
1. DECIDED (user, 2026-12-29: "default to the game's till we add more parts"): what Class has no art for wears the game's look, unless it's
   My own. Class gets more parts later, so its parts are one list: a new part = one row (its switch, its sample, what dresses it), on by default.
2. All 13 classes on both clients, or only the client's own. Mock and my pick: all 13.
3. Rares & Elites: keep the rule, or always the dragon.

## Before it can ship
**Marked for release (the user, 2026-12-29: "mark this for release"): all 13 classes, once the Priest is committed.** In this order:
1. The Priest committed; then `python Media/pack_textures.py <Class>...`, last, after anything that draws a picture. The other 12 packed 2026-12-29:
   181 MB to 30 MB on disk, 33.5 to 13 MB zipped: colors in steps of 4, the 1024 pictures out (the user: "Do both steps"). The Priest's `pictures` line
   in `Dev/ThemesTwoWarrior.lua` and its `.pkgmeta` lines lose the largest size then too.
2. The code out of `Dev/` into `Style/`, both .toc files, the art and code off the `.pkgmeta` ignore list.
3. The choice out of `CinematicDB.devThemesTwo` into the settings, with a migration: nobody's look changes, no one is put on Class. `Tools/upgrade-check.py`.
4. Menu Lab on both clients, long languages; one game run on Forever and one on Retail, with a fight, a pet and a party.
5. What's new and the translations, at the release.

- **Size**: the class art is 174 MB on disk, 33 MB zipped (all our other textures: 18 MB on disk, 2 MB zipped). Find a smaller form first: smaller
  pictures of what moves, no 1024 picture where the 512 one looks the same, a compressed file type. Then check it in game.
- The class code is in `Dev/`, left out by `CinematicDev.toc` and `.pkgmeta`: it moves to `Style/`, its art comes off the ignore list, its choice out of
  `CinematicDB.devThemesTwo` into the profile.
- Not seen yet: Retail, a real party, a falling health bar in a fight, a druid's third bar, a vehicle.
- In the game's Classic layout some art is cut at the screen's top (ledger `Tools/tests/themes2-page.md`).

## Build
1. **Settings.** `styleSet` (game, class, basic), the class theme, a switch per class part, the three rules. `styleTheme` stays Basic's theme and its meaning.
2. **Migration.** A theme picked -> Basic with it; The game's -> The game's. Nobody's look changes, no one is put on Class. Old share codes and
   saved themes read as Basic. `Tools/upgrade-check.py`.
3. **Class parts apart.** `ApplyThemesTwo`, `ThemesTwoTargets.Wear` and `ThemesTwoKit.Wear` take a list of parts, not all or nothing. Target & Focus, Pet
   and Party each on their own. Kit already dresses its four parts one by one; Minimap covers its ring and the zone panel.
4. **Rules.** `LookOf` asks Other Players and Rares & Elites. `Burn` gets a still state.
5. **Who dresses a part.** One place answers it: My own, then the picked set, then the game. Today a class look can lie over a live theme.
6. **The page.** `Style/StylePage.lua`: three cards for the strip; the builder as a view of its own, its strip and switches shared by both sets.
7. **Honor and the crest themes** stay on the Dev page, in neither set.

## Tests
- Offline: a matrix of set x part x rule, My own kept through each change of set, Undo back to the start.
- Menu Lab on both clients, then `--menu-changed`: "Personal Resources" and "Rares & Elites" are the tight ones in long languages. Built page beside the mock.
- One run in game per client: each set on, each part off and on, each rule, None gives the game's back. No `/reload` needed for any of it.

## Performance
- Nothing runs unless Class is picked. Then as now: your own unit events, and a look at the target's target 5 times a second while one is up.
- A part that's off lets go of its events. Animation off stops every animation group.
- The builder's picture is made on first open. Only your frame moves in it; the tiles are still.
- Only the picked class's art is loaded, plus the class of each player you target. **Measure** the memory with a party of five classes.
