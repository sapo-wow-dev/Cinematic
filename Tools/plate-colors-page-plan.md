# Nameplate Style > Colors tab redesign (plan, 2026-12-17)

Mock: Tools/plate-colors-page-mock.html (A table, B Players/NPCs cards). Nothing built.

## Problems today (Style/Studio/Frames/Nameplates.lua, id "colors")
1. Long: `defaultColors` (6 rows) + `defaultFades` (6 rows) + Plate color group = 12+ rows, the Fade rows far from their color.
2. The game's Nameplate Class Color (CVars nameplateShowClassColor = enemy players, nameplateShowFriendlyClassColor = friendly players) is nowhere on the page, yet "The game's" on Enemy/Friendly players follows it. The swatch shows red/blue even when the game paints class colors.

## Design A (recommended)
- One table, six rows (PLATE_KINDS): Unit | Color | Fade | Result bar. Fade moves beside its color; the Fade group is gone.
- Strip above it: "Game setting: Nameplate Class Color" with Friendly players / Enemy players ticks, read live from the two CVars (CVAR_UPDATE), changing them writes the CVar, same as the game's own options.
- "The game's" on a player row: swatch and note say what it is right now (class color, or red/blue).
- Name color: one line under the table (plateNameColor).
- Clicking a row (or changing its dropdown) sets the preview above to that kind. No clickable lineup (user rule 2026-12-11).
- Rows on Smart pages ("Plate color", "Bar in it"...) are untouched; they only show on rows, not Default.

## Design B
Same, split into a Players card and an NPCs card; the game's tick sits inside each player row ("Game: class color"), no strip.

## DECIDED 2026-12-17 (user)
The ticks change the game's setting (no show-only mode). Each tick opens a small confirm popup first: "Change your game setting?" (names the setting, which players, the new state, "for all your characters", we keep no copy), Cancel / Turn on|off. Esc and clicking outside cancel. LAYOUT: A, one table (user, 2026-12-17); B dropped. Still open: whether a "don't ask again" box is wanted (not in the mock).

## Decisions for the user (before the above)
1. Writing the game's CVars from the tick (like the game's options) vs. show-only. The "no mirroring Blizzard settings" rule says we don't add options that just flip a game setting; you asked to see them, so the mock lets you flip them. Show-only is the safe fallback.
2. A or B.

## Build notes
- Settings and saved keys unchanged (plateKindColor_*, plateKindFade_*, plateNameColor*): existing players keep every value; layout only.
- Needs a Studio row type for a table row (Color + Fade + Result in one line) and a CVar tick prop; the Menu Lab (`build.py --menu-all`) and a kit test to pin the player rows' "now" text for CVar on/off, both clients (Retail has nameplateShowClassColor too).
- Performance: page-only code, nothing per frame. The CVar read once and kept, re-read on CVAR_UPDATE for these two names; the Result bars reuse the preview's PlateKinds.Colour/PlateKindFade, no new garbage on plates.
