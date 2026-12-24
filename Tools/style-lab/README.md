# Style Lab

Every frame the Style pages can preview, drawn by the addon's own code in every style theme, on one web page. Use it
to look at a theme or compare one frame across all of them without starting the game.

From the repo root:

```bash
python Tools/style-lab/build.py retail
```

That writes `Tools/style-lab/out/style-lab.html` (not committed). `forever` in place of `retail` draws that client's
version. To look at it, start the `style-lab` server from `.claude/launch.json`.

## How it works

- `frames.lua` puts real layout on the offline stand-in (`Tools/offline/wow.lua`): anchors, sizes, scale, alpha, draw
  layers, status bars, fonts and colors. `Dump` reads back everything a frame drew.
- `dump.lua` loads the addon, and for each theme in `ns.StyleThemeList()` calls `ns.ApplyStyleTheme`, runs each preview
  maker and settings page, and writes the results as JSON. Nothing is drawn by hand, so a change to a preview, a page
  or a theme shows at the next build.
- `build.py` turns the addon's own textures into images and fills `lab_template.html`, which paints the drawn items on
  canvases.

## Adding things

- A frame: add a line to `FRAMES` in `dump.lua` (a preview maker on `ns`), or to `PAGES` (a whole settings page, by its
  `pageName`).
- A theme: add it to `THEMES` in `StyleThemes.lua`, and its art to `Media/make_theme_art.py`. `check.lua` tests that a
  pick and Undo work and that every setting it writes is real.

## The game's template parts (opt-in)

`python Tools/style-lab/build.py forever --game-parts` builds a frame made from a game template on that template's
real parts, read from the game's own XML (`Tools/engine/templates.py`, then `Tools/offline/templateparts.lua`). The
parts are its textures, font strings and child frames, with their atlases, sizes and anchors. Without the flag, such a
frame takes the code's fallback, such as the cast samples' drawn bar.
- It needs the client's code export and `python -I Tools/engine/templates.py` run once.
- It changes many shots: plates, cast bars, check boxes and edit boxes.
- The art is still the stand-ins: the atlas names are the game's, the pictures are not.

## What it can't show

- The game's own art isn't ours to copy, so it's a stand-in (`standin()` in `build.py`): icons, portraits, bars and
  the parts of the game's frames. Art with no stand-in is left out, and the build lists it.
- The fonts we bundle are the real ones here. The game's four are web fonts near them, so their widths differ a little.
- Colors and layout come from the real code, but only the game can show the final result. Check a new look there
  before trusting it.
- Only frames with a preview or a settings page are here. The wheels, the old Welcome window and What's new aren't.
  The settings window around the pages, and the new welcome window, are in the Menu Lab, below.

## The CDM lab

The Cooldown Manager page's grid (UI/CooldownGrid.lua) in 13 states, drawn by its own code, each with a look audit:
text cut short, gold text in the grid, text on text, and buttons overlapping. For checking the page's look without the
game.

```bash
python Tools/style-lab/build.py forever --cdm
```

That writes `out/cdm-lab.html` and prints each state's audit. `cdm-lab.html#big=s2` shows one state alone, window
wide, for a close look. A new state: a line in `STATES` in `cdm_dump.lua`. What it can't show: the game's checkbox
and edit box art and text typed into a box (left empty), and spell icons (stand-ins). Check those in the game.

## The Menu Lab

Every settings page, and every folder tab on it (tabs in tabs too), in a stand-in of the game's settings window with
the left list, each state checked for layout problems. Last in the list: the Welcome window
(the new one, every Forever and retail player's; retail's has no Cinematic layout row), opened as a new install's login opens it, its page 1 and page 2 each checked
the same way and drawn alone. For looking the menu over, and catching what a change broke, without the game.

```bash
python Tools/style-lab/build.py forever --menu              # one state
python Tools/style-lab/build.py forever "lang=deDE" --menu  # a state: lang=xxXX, gamepad, cine, only=<page words>
python Tools/style-lab/build.py --menu-all                  # Forever, retail, gamepad UI, every language, long English
python Tools/style-lab/build.py --menu-changed              # only the pages this work touched, in 6 languages (~5 s each)
```

`--menu-changed` is for a new or changed page, before it's translated or committed. It reads the work since the last
commit (`git diff HEAD` and new files, line endings ignored), picks the pages whose key or label is in a changed Lua
line (quoted) or whose name is in a changed file's name, and draws just those in `long` (English 40% longer, the
stand-in for a language that isn't written yet), German, French, Russian, Chinese and Korean. A finding counts as new
when the full state's baseline has no such line for that page (a page that's new has no lines, so all its findings
show). It never writes a baseline: a meant finding goes in with `--menu-all --update` (or `forever "lang=xx" --menu
--update`). A change to `menu_dump.lua`, `frames.lua` or `PageShots` runs every page. `langs=deDE,ruRU` picks the
languages (`python Tools/style-lab/build.py --menu-changed langs=deDE`); `only=a|b` in a state is the same page filter.

Each writes `out/menu-lab-<state>.html` (not committed; open it through the `style-lab` server). The left column lists
the pages with their number of findings, a page's buttons its tab states; Window draws the window as it shows (the page
cut at its scroll box), Whole page the page down to its last row. `#page=<n>&state=<i>&view=window|full` links one
state.

How it works:

- `menu_dump.lua` loads the addon on `frames.lua`'s real layout, with a stand-in `SettingsPanel` at the game's own
  sizes (920 x 724, its list 199 wide, its page area 665 x 601: Forever's `Blizzard_SettingsPanel.xml`) and a
  `Settings` that records the categories the addon registers. Pages open through `ns.OpenOptions`, as the search and
  `/cine debug pageshots` open them; the window swaps pages as the game's does (the old one `SetParent(nil)` and hidden,
  the new one on `SettingsCanvas`, its `OnRefresh`). Tabs are clicked as `Style/PageShots.lua` clicks them.
- Show and Hide fire `OnShow` and `OnHide` down every shown frame under them, as the game does; `C_Timer` calls wait
  and run before each look; `OnUpdate`s run 0.6 s after each click.
- Each state is measured by the addon's own check, `ns.PageLayoutFindings` (what pageshots reports in game): words
  cut off, text over text, parts past the page's right edge, text under a bar, text under a preview.
- `build.py --menu` compares the findings with `menu-baseline-<state>.txt` and exits 1 on any new one. When a change
  is meant (or a finding fixed), run it with `--update` and commit the baseline with the change.
- `MENU_PROBE=<words>` prints every shown text with those words: its box, scale, anchors up its parents, and what set
  its scale. `MENU_DEBUG=1` prints the style previews shown and what's in the window, with where each was shown from.

What it can't show:

- Any language works (`lang=` takes the addon's codes). Chinese, Japanese and Korean characters count as wide as the
  font is high and break anywhere; that's from how those fonts are drawn, not measured in the game. The page draws
  Cyrillic and Chinese in the browser's own fonts.
- Text widths are `frames.lua`'s guess, made ~6% wide on purpose so a cut shows here first: a "cut" on the edge may
  fit in the game. The baseline is there for those; check a new one in game (`/cine debug pageshots <page words>`).
- The welcome window's eye buttons are the game's art: left out (no stand-in).
- The window's art is a plain stand-in, and the left list is drawn from the categories, not the game's list.
- Clicks, scrolling, drop-downs, hover and anything in a fight are the game's. Card Settings doesn't open by its own
  name (it's a tab of Card Vision, drawn there).

## The Craft Vision lab

Craft Vision's looks drawn offline by `Dev/CraftVision.lua` itself: its own `Stamp` calls land on a recording canvas
(the page's `hero` canvas), 20 frames a second, and a player page draws each piece with the game's own textures,
tinted and added as the game does. Three cases for each of the ten looks: the world (1920 x 1080, a good craft), the
world with a cancel at 60%, and the page's picture (555 x 190, scaled 1.7 times).

```bash
python -I Tools/style-lab/build.py forever --craft            # every look
python -I Tools/style-lab/build.py forever --craft cooking     # only the looks whose id has "cooking"
```

That writes `Tools/style-lab/out/craft-lab.html` (2.6 MB: serve it with the `style-lab` server). The textures are read
from the art export into `out/` only (never into the repo; memory no-unlicensed-data). "The hands, at 1:1 pixels" shows
the world at the pixels a player sees, which is where a soft texture shows.

The check: **pool near full** (60 of 64 pieces), **drawn off the canvas**, **left drawn after the end**, **never ended**,
and **soft art**: a piece drawn over 2 times the size of its crop in the file (a UI unit counted as a pixel). The table
at the bottom lists each texture's crop, its largest drawn size and its blow-up. Baseline: `craft-baseline-<client>.txt`
(exit 1 on a new finding; `--update` saves). The first run found `ping4`, `star4` and `starburst` (128 px) drawn up to
8 times their size, and the dust strip up to 3.4 times; `star4` doubles as the big soft Glow, which shows as an X.

Not here: the character, the scene, the camera, the cast bar, and the game's own blend (additive on black is the same
sum). To try a different texture, change `KINDS` in `Dev/CraftVision.lua` and rebuild.

## The Range Vision lab

Range Vision's looks played over time, offline: every look, and each of its art choices, run by its own preview code
(`ns.RangeLookPreview`, the same draws as the live looks) through scenes, 60 frames a second, with their animation
groups played. A player page shows each scene (play, slow motion, frame steps, a motion trail, each piece's place,
size, opacity and turn over time), and a check reports what's hard to see by eye.

```bash
python Tools/style-lab/build.py forever --range            # every look
python Tools/style-lab/build.py forever --range beacon     # only the looks whose id has "beacon"
```

That writes `Tools/style-lab/out/range-lab.html` (~17 MB: serve it with the `style-lab` server; a one-look build is
small enough to open as a file). `#look=<id>&scene=<id>&t=<seconds>` links a moment.

Scenes: Walk in (3, 2, 1 steps, in range), Leave and come back, Flicker at the edge (in and out within 0.2 s, as the
range answer does at the edge), and for the click looks One click, Three quick clicks, Click then in range. The nameplate
beacon also runs on a live plate's layout (lifted by its name's height + 3, as Hang reads a real plate's name).

The check, per piece, frame to frame:

- **pop**: opacity jumps over 0.3 in one frame (pops in, cuts out).
- **jump**: moves far more in one frame than it was moving.
- **size**, **turn**: grows or shrinks over 20%, or turns over 25 degrees, in one frame.
- **restart**: goes back the way it came; at a later click, the one in flight started over.
- **overlap**: a nameplate look over the bar or the name.
- **seam**: a looping animation that doesn't end where it starts (it jumps each time round).
- **bounce**: a move, size or turn on the game's BOUNCE looping, which jumps for a frame as it turns (in game only).
- **Coming into range**: what each piece does from the moment you come in (cut at once, a fade, motion).

`build.py --range` compares the findings (look, scene, kind, part: no times) with `range-baseline-<client>.txt` and
exits 1 on a new one; `--update` saves this run's.

How it works: `frames.lua` plays animation groups on the lab's clock (`F.StepAnimations`, order, delays, smoothing,
REPEAT and BOUNCE; drawn over the piece's own place, as the game does) and draws Lines; only with
`F.playAnimations` on, so the Style and Menu Labs are as before. `range_dump.lua` drives the preview through
`stage:LabDrive(walk)` and `stage:LabClick()`, tags the rig's pieces by name and runs the check.

What it can't show: the game's art is a drawn stand-in (`range_art` in `build.py`), its shape and rough color, not
its padding or exact size (atlases read 64 x 64 here), so overlaps of the game's art are near, not exact. Smoothing
curves are near the game's. The camera's looks (Breathe, Lean) and Self highlight are the game's own drawing.

## The Emote Vision lab

Every Emote Vision card look (the twelve in `LOOK_ORDER`), laid out by the addon's own code in seven cases (text 100%
and 150% with 3 short and with 6 long emotes, a long line, a name with its realm, no portrait), each card measured by
the same checks as the in-game test (`Dev/EmoteCardChecks.lua`, shared with `Dev/EmoteFitTest.lua`).

```bash
python Tools/style-lab/build.py forever --emote [part of a look id]
```

Writes `out/emote-lab.html` (start the `style-lab` server, open `/emote-lab.html`). Findings are checked against
`emote-baseline-<client>.txt`: a new one exits 1, `--update` accepts this run's. Any change to a card look goes through it
before a game run.

- The game's art for the six game-art looks is read from the client's art export at build time into `out/` only
  (not committed). Without the export they fall back to stand-ins.
- Text widths are the stand-in's, checked against the game's own (the test's `texts:` line per card, run q6936): the
  names and lines in the game's main font come within -14% to +9%, so no factor; the buttons' narrow font runs wide
  (99 against 72), so `F.fontFit = { arialn = 0.75 }` in `emote_dump.lua` (frames.lua applies it only when a lab sets
  it). Heights: not compared yet.
- The portrait is a stand-in icon and the fonts are web fonts near the game's.
