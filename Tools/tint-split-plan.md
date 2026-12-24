# Tint split plan (decided 2026-12-18)

Mock: Tools/tint-simplify-mock.html (user: "simple enough"). Nothing built yet.

## Why
The four Tint tabs (Tint, Time of day, Zones, Style) confused: Style is the
`tintPreset` look picker and decides whether the other tabs do anything, yet it
came last; Strength appeared five times; the preview repeated on every tab; each
tab had its own Enable Page switch (all one setting, `tintStyle`).

## Decisions
- Two pages under Atmosphere > Visuals, kept SEPARATE (not a Tint folder):
  **Time of day** and **Zones**. Each has its own switch.
- The look picker is gone. Its four main looks are the two switches:
  zonetime = both on, timeofday = time only, zone = zones only, none = both off.
- Fixed colour looks (Warm, Cool, Night, Dusk, Sepia, Dreamy) and New tint
  (`tintCustomR/G/B`) move to **Screen Effects** as a "Color tint" card with its
  own switch and Strength.
- The Color tint STACKS with time of day and zones (before, a fixed look replaced
  them). Preview strip: Zone mood x Time of day x Color tint = what you see.
- No help strings, no Subtle/Medium/Strong buttons, soft rounded cards.
- Time of day: phase cards, Game time / My clock, one Strength. Night darkness
  slider dropped (the Night card carries it, same setting). "More" (collapsed):
  Never darker than, Drift amount, Dim the world map, Match the tint.
- Zones: preview, place card (Whole zone / Just area), mood chips. "More"
  (collapsed): Strength here, Look here, zone-border fade and pauses, Holidays,
  Places you've changed.

## Existing players (must look identical)
- tintPreset zonetime/timeofday/zone/none -> the two switches.
- tintPreset warm/cool/night/dusk/sepia/dreamy/custom -> both switches off, Color
  tint on with that colour. Needs a migration + a test that old saves draw the same.
- Old overall Strength and Time of day strength keep working; only their sliders
  change place. No saved value is reset.

## Open
- Preview strip on Screen Effects too? (asked, not answered)
- Whether the Strength of the old preset and the Color tint Strength start equal.

## Build list
Atmosphere/Tint.lua (stacked colour layer), Style/TintStyle.lua (two pages, More
rows), Screen Effects page (Color tint card), Migrations.lua, tests: tintpages,
tintfloor, tintholidaylinematrix, atmopreview, stylepagegatematrix, Menu Lab, plus
an old-save-looks-the-same matrix. Cost: nothing per frame; More rows build on
first open.
