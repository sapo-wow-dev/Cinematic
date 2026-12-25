# Visuals and Audio menus: plan (nothing built)

Status: plan + mock, 2026-12-25. Mock: `Tools/visuals-audio-menu-mock.html` (built by `visuals-audio-menu-mock-build.py`
from the `.src.html`, with our own textures). No `.lua` changed. The user OK'd the plan being written, with "Starts with".

## The ask

Redo Letterbox, Weather, Screen Effects, Graphics Boost and Audio after Craft Vision's simple page. Think Apple.

## What is confusing today (read in the code; new-install values read offline on both clients)

- **An effect's settings are in up to three places:** a Show in grid, a "How strong" list, a Style tab.
- **Letterbox can be on and show nothing.** A hidden switch (`letterbox`) starts off since 2026-12-18, while its Show in row
  still looks ticked. Turning on Enable Page shows no bars; only clicking a Show in tick sets the hidden switch.
- **Weather** starts "on" with every strength at 0, so all of it is off.
- **Graphics Boost:** a tick and a slider for each of 28 settings, over five tabs.
- **Audio** never says which cameras start music. That's a tick inside each scene.

## Every page

- One page. The left list stays as it is. The Style tabs of Letterbox and Weather go.
- The head and the picture stay put; the rest scrolls.
- A line per effect: name, slider, switch, `>`. Off, only the name and the switch show. One line open at a time.
- `+ More` for the rest. No sentences on the page; explanations are tooltips.
- Reset page stays in the `...` menu.

| Page | Lines | Under `>` | `+ More` |
|---|---|---|---|
| Letterbox | Shape, Height, Look, New places | Height: Same top and bottom, Bottom bar. Look: Color, Opacity, Soft edge, Line | Show in, Come in, How long, Draw the world between the bars |
| Weather | Color, Frost, Rain on the lens, Lightning, Heavier weather, Shorter view | Each its Show in (not Shorter view). Color also: three colors, Comes in over | - |
| Screen Effects | Vignette, Glow, Haze | Show in | - |
| Graphics Boost | Ground clutter, Distance, Shadows, Sky and water | Their sliders | Effects, HDR, Camera and nameplates |
| Audio | Fade time, Starts with | The cameras that start music, each with an x, and + Add | Show in, Wait to play again, Stop music leaving a camera mode |

Pictures: the lake scene (`LetterboxScene`) with the same drawing code as the real effect. Letterbox's is the screen's
own shape, and its bars can be dragged. Weather's has Clear / Rain / Snow / Sandstorm, and turns to the weather of the
setting you touch. Audio's shows the fade. Graphics Boost has none.

What the pictures can't show: the game's own thicker rain, and the shorter view. Shorter view keeps today's live preview
in the world as its slider moves.

## How the controls map to today's settings

No setting is renamed or removed, so shared profiles, `/cine find` ids and the Why window keep working.

| Control | Settings |
|---|---|
| An effect's switch | On = its switch is on **and** its strength is over 0. Off writes only the switch, the strength is kept. On at strength 0 starts it at 50% (Heavier weather: Heavy; Glow: 2%). On with its Show in row off everywhere ticks Always |
| Shorter view's switch | New `rainViewOn`, on by default (`rainViewScale` has no switch) |
| Shape | `letterboxSizeBy`, `letterboxAspect` |
| Soft edge | `letterboxEdge`, `letterboxFeather`: 0 = hard |
| A graphics slider | Moving it writes the value and ticks `<key>On`. The x clears the value |
| Brightness by | The two HDR mode settings. Turning HDR on with neither picks Peak, as with neither the picture goes dark |
| Starts with | Each camera row's own Music tick, through `ns.CameraRowValue` / `ns.SetCameraRowValue` |

**Starts with** lists what the Scenes page has: built-in scenes, copies, your own scenes. New installs start with three:
/sit, Take a flight, Die. A row whose camera is None is greyed, as its tick is on Scenes today. Without Cameras loaded the
line is hidden. Its settings are not recorded as Audio's own: Reset page here leaves the cameras' ticks alone, and the
profile parts keep counting them under Cameras. A camera started by its key always plays music; the tooltip says so.

## Existing players: the same on screen

One migration, over live settings, profiles, reset points, backups and older shared codes.

| They have | What happens |
|---|---|
| Letterbox Style or Weather Style off | They see the plain look now. Its settings go to the defaults, the switch on |
| Enable Style off (Style loaded) | The same. From then on these looks no longer hang on Enable Style, as already with Style not loaded |
| Letterbox on, hidden switch off | No bars today. The page goes off and the hidden switch on, so the page's switch works. With bars on for new places: left as it is |
| An effect at strength 0 | Shows as off. Nothing written |
| A graphics setting unticked, with a value | Shows the game's own value. Nothing written; moving the slider ticks it |
| A Graphics Boost tab turned off (`tabOn:Graphics+/tab:n`) | Those settings unticked, then the tab's key cleared. The tab is per profile, the settings are for the whole computer: only the profile in use counts |

A look set up while its Style switch was off is lost by the first two rows: the page can't show both. Reset points and
backups go through the same table, so an old backup looks as it did.

## Work, in this order

1. **Shared pieces, `UI/CardKit.lua`:** the card, opening lines, slider and switch rows, `+ More` and the picture's frame, taken
   from Vitals Vision's page (`Atmosphere/LowHealth.lua`, about 3830-4410), which Teleport and Craft Vision have copies of.
   Not `Style/RowKit.lua`: it isn't loaded with Style left out, and these pages must be. The three finished pages
   stay on their own code for now.
2. **A picture that stays put** for `CreateScrollPage` (`Options.lua:2013`). Range Vision's plan needs the same piece: whoever
   builds first makes it for both.
3. **Screen Effects** first, the smallest: it proves the kit, the switch rule and Show in inside a line.
4. **Weather**, then **Letterbox** (`Style/LetterboxStyle.lua`), with the drag and `rainViewOn` in `Graphics.lua`.
5. **Graphics Boost** and **Audio** (`Options.lua:10350-10615`), moved out to `Atmosphere/VisualsPages.lua`.
6. **Migration**, `Core.lua` (the looks' master, the new default), `Profiles/Share.lua`.
7. **Old names and links:** "Letterbox Style" and "Weather Style" into `MOVED_PAGES`; their entries out of `Options.lua:5380`,
   `Style/GeneralStyle.lua:528`, `Style/StylePages.lua:578` and `:656`; `UI/Why.lua:566`; Style Studio's two frames point at the new pages;
   `Slash.lua:430`; `LazyPageDefaults.lua` rebuilt.
8. **Words:** guides, What's new. Translations at the release.

New files go in both `.toc` files. `Options.lua`, `Core.lua`, `Migrations.lua` and `Share.lua` have other uncommitted changes today, so
start once those are committed.

## Performance

- In play: one extra table read where the weather's view distance is worked out. Nothing else changes per frame.
- Effects themselves run as now, and only while shown. The migration runs once.
- Pages are still built when first opened. Two fewer pages, and no Preview button checking itself every frame (today
  each has its own loop while its page is open).
- A picture is drawn on a change. It has a loop only while its eye plays.
- A graphics slider writes the game's setting as it moves, as today.
- Measure: page build time and memory, before and after, in the Menu Lab.

## Tests

- **Offline, new:** a matrix of the migration table, old code against new, on both clients: the bars, weather color, screen
  effects and every graphics value must come out equal. A page check: every control writes what the table above says. Starts with
  against the Scenes page: a tick on one shows on the other, for a built-in, a copy and your own scene.
- **Offline, must stay green:** `letterbox*`, `weather*matrix`, `rainview*matrix`, `graphics*`, `music*`, `atmopreview`, `modules`,
  `inertatmospherematrix`.
- **Expectations that change** (they name the old tabs; each needs the user's OK): `stylebacklinks`, `styletabs`, `pagebynamematrix`,
  `unloadedtab`, `modules`, `findrank`, `findrankmatrix`, `boxwords`, `stylepagegatematrix`, `atmospherelooksgatematrix`, `gateleftoutmatrix`,
  `letterboxworld`, `worldview`, `lazytabs`, `lazytabsmatrix`; in game `AtmosphereTest`, `StyleLinksTest`, `WorldViewTest`, `GatingTest`, `LoadPartsTest`.
- **Before the commit:** `upgrade-check.py`; Menu Lab on both clients, then `--menu-changed`; `rulewalk.py`; each page beside the mock.
- **In game, one run on Forever, then retail:** a shot of each page as it opens and with a line open; dragging a bar; the letterbox
  switch from a new install's settings; one graphics slider moved and put back.

## Check while building

- Whether bars for new places and Chat Cam's bars need the Letterbox page on. The migration's third row depends on it.
- What the letterbox key binding flips, so it and the page's switch agree.
- That the Show in grid fits inside a line in the six long languages (it does on Vitals Vision, under More).
- Whether anything besides a Show in click works out an effect's hidden switch again, which would turn an effect back on.

## Decided (the user, 2026-12-25: all three as recommended; build all five once the other work is committed)

1. **Looks no longer hang on Enable Style.** Yes. Otherwise Height and Color would do nothing with it off.
2. **Names:** "Shorter view" (was Reduce view distance in bad weather), "Wait to play again" (was Music fatigue), "Color" (was Weather).
   These.
3. **Console names** (groundEffectDensity...) move from the line to its tooltip. Yes, and search still finds them.
