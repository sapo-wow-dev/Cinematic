# Damage Vision menu and types: plan

Status: BUILT and committed 2026-12-25; passed offline and in game on both clients (ledger: Tools/tests/damagetypes.md).
The user picked layout B (gallery) and Medal as the new installs' default. Mock: `Tools/style-lab/out/damage-vision-menu-mock.html`
(gitignored, it holds the game's art), built by `damage-vision-menu-mock-build.py` from the `.src.html`.

Built as: `Visions/DamageTypes.lua` (six types, the frames, the medals), `Visions/DamagePage.lua` (the page, on
UI/CardKit.lua), `ns.NewDamageDisplay` in `DamageVision.lua` (a copy of the display for the picture, tiles and Studio).

Changed from the plan: `damageVisionLook` is under Enable Visions, not Enable Style, as Range Vision's, Letterbox's
and Weather's looks: a new install can have Style off, and + More would have been empty. Who had Style off keeps the
plain look (the update turns that switch off for them; More then shows it alone).

Left: nothing. The translations wait for the release.

## The page

One page, no Vision / Style tabs. A live picture (560 x 164, the eye pauses it), eight live type tiles (4 x 2), one card
of rows, `+ More`. One row open at a time.

| Row | Opens to |
|---|---|
| (the type's name) | that type's own settings (below), Your place, Out of how many, Crown |
| When | Show in, Show during, Stays after a fight, Only while the damage meter is faded out |
| Counts | Count, Starts over (was Count from) |
| Recap | After a boss, After a dungeon, Full report. No switch of its own: the row reads Off with both off |
| More: Bar | Texture, Colors + swatches, Border + swatch, Height, Width, Smooth, Spark |
| More: Words | Font, Size, Outline, Shadow, Color + swatch |
| More: See-through | Opacity, Behind the bar, Panel |
| More: Position | Sits, X / Y / Move (own spot only), Scale |

- Test and New fight go: the picture plays by itself. Test recap moves into Recap as an eye. The game's Damage Meter
  box stays (it shows only when needed). The paragraph on the picture goes.
- The mock leaves out, and the build keeps: the color swatches, Outline, Shadow, Out of how many, and the race's
  plain circles / class icons.
- `damageVisionLook` (the Style tab's switch) has no place on the page. Kept and still read, so a player with it off
  keeps the plain look; for them More opens with that one switch on top.

## Types

Saved in `damageVisionStyle`. In a fight totals are secret, so each uses only what stays plain (order, which row is
you, class, count) plus StatusBars fed the secret totals (engine rule `retail.damagemeter.combat-secrets`).

| Value | Drawn with | Own settings |
|---|---|---|
| `gap` | today's bar; optional game frame round it | Frame, Their name, Your total |
| `race` | runners: a clear StatusBar each (max = top), the face pinned to its fill's edge | Runners, Dots |
| `duel` | two bars to the middle, the right one reversed; max = top for both | Frame, Their name |
| `medal` | a medal by place, a slim gap bar | Their name |
| `orb` | a vertical StatusBar with a round fill, max = top; the laurel ring over it | - |
| `podium` | three vertical bars; you in the third if you're lower | Names |
| `call` | nothing until your place changes: strip, two lines, medal, number | Stays |
| `ladder` | today's rows; optional medals | Rows, Names, Medals |

Never a sum of two totals (a real tug of war can't be drawn), so Duel is two bars, each against the top.

### Art

All loaded from the client by path, nothing copied into the repo. Sheets are cut with SetTexCoord; the cuts are in
the mock's build script. `Challenges\challenges-gold/silver/bronze` are named in the game's own Constants.lua
(Forever). The race flags have the panel baked in, so the whole panel is the race's ground.

A type whose file is missing on a client (`SetTexture` gives false) falls back: medal -> the number, frame -> thin
border, race -> no panel. Asked once, when first drawn.

## Existing players see no change

| Setting | New installs | Existing players (migration, reset points too) |
|---|---|---|
| `damageVisionStyle` | `medal` | an unsaved value is written down as `gap` |
| `damageVisionFrame` (new) | `gold` | `none`: today's border |
| `damageVisionRunners` (new) | `group` | `pair`: today's track, no flags |
| `damageVisionLadderMedals` (new) | on | off |
| `damageVisionCallHold` (new) | 3 s | the same (nobody has the type yet) |

Every other key keeps its name and value.

## Touches

- `Visions/DamageVision.lua` (2,087 lines): types into a new `Visions/DamageTypes.lua`, the page into
  `Visions/DamagePage.lua`; both .toc files, and a game restart for new files.
- "Damage Vision Look" is named in Options, StylePages, VisionsStyle, GeneralStyle and Studio/Frames/Visions: the page id
  stays as a way in and opens Damage Vision, so old links, search and favorites work.
- Studio's Damage frame and ShowMe / Welcome use `MakeDamageVisionPreview`, `TestDamageVision`: kept.
- Tests that name the old page or preview: GatingTest, HealAurasTest (DAMAGE), LoadPartsTest, StyleLinksTest; offline hubcards,
  modules, stylebacklinks, stylepagegatematrix, styletabs, unloadedtab, visionpreviewgatematrix. A changed expectation
  needs the user's OK.
- Guide (visions), What's new. Translations at the release.

## Performance

In a fight: the meter is still read once a second and redrawn only then; race and podium set up to 5 and 3 bars per
read instead of 1. Runners past 5 are not drawn. Parts of a type are made when it's first picked, not all eight. Medal and call
touch their art only when your place changes. On the page: nine drawings from one made-up fight, once a second, only while
the page is open; tiles don't glide. Measure the page open with Tools/perf.

## Checks

1. Offline: a new `damagetypes` matrix (each type x places 1, 2, 3, 5, alone, not on the meter; secret stand-ins, so any
   math on a total fails); the migration matrix, old code against new; upgrade-check; Menu Lab both clients, then
   `--menu-changed`; rulewalk; the page beside the mock.
2. In game, one Forever run on the test kit: the art files load, all eight types shot with made-up totals, the page shot, then one real
   fight for secret totals through reversed and vertical bars.
3. Retail, one run: the same art step. Not known until then: whether retail has every file (only Forever's art is exported).

Unproven until step 2: a vertical StatusBar cuts the round fill rather than squashing it (Orb).

## Order

Art and fill probe in game first (it decides Orb and the frames), then types, page, migration, tests.
