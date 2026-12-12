# Range Vision alerts (branch range-vision-alerts, 2026-12-11)

The user, 2026-12-11: Range Vision's page is confusing. Looks hide in Style
(Nameplate > Arrows > Pointers), one tab at a time, one Show in row, one spell.
Mocked up and agreed in chat:

- One row per place: Under you, Nameplate, Screen edge, Camera, Click.
  A place holds one look at a time (the user: "you cant have 2 under yous").
- Each row: Look, Range (Melee or ANY attack on your bars, per row: "one for
  frost shock and lightning bolt and melee"), When, and its own Show in row,
  Always ticked to start with.
- Clicking a row shows that place's looks as tiles below, every Art variant its
  own tile (Pointers, Beacon: diamond...). Style only fine-tunes (palette).
- Self highlight: a tick on Under you. Click ring: a tick on Click.
- Built on a branch, not main, till the user says (the user: "no code change on
  main yet").

## Settings (new)

Per place P in You, Plate, Edge, Camera, Click (the looks' own choice keys
stay: rangeLookYou, rangeLookPlate, rangeLookEdge, rangeLookCamera, rangeLookClick):

- `rangePlaceSpell<P><CLASS>`: "auto", "melee" or a spell id, per class as
  `rangeHintSpell<CLASS>` was. Not for Click.
- `rangePlaceWhen<P>`: "out" (while out of range), "in" (while in range),
  "arrive" (coming into range, held ARRIVE_HOLD s), "leave" (going out of range,
  held). Not for Click (it plays on click).
- Show in row `range:<p>`, its Always `rangePlaceAlways<P>` (true to start).
  Click's row too.

## Engine (Visions/RangeHint.lua)

- One answer per spell asked, not one state: `answers[spell]` = { reaches,
  steps, stepsMax, why }, tables kept and refilled (no garbage per check).
- Per place: `places[p]` = { spell, reaches, steps, stepsMax, why, want, show,
  heldUntil, wasIn }. `want` is what the looks ease toward (steps for "out", 1
  for the others while they show).
- The foe gate stays one answer (state.foe), asked once per check.
- The game's range checks (SyncChecks): the union of the active places' spells,
  plus the longer bar attacks only for a place whose look shows steps.
- A place is active when its look isn't None (or its tick is on). Inactive
  places ask nothing.
- `state` stays as the Under you place's view (the spell-icon mark and the
  tests read it).
- Arrive / leave holds: a C_Timer at the hold's end asks again (no per-frame).

Cost: at most four distinct spells asked per check (Click asks none), checks
on the game's range event or the 0.25 s watch as now; answers in kept tables.

## Looks (Visions/RangeLooks.lua)

- `live.targetOf[place]` per place; WantOf reads the look's place (previews keep
  `st.target`).
- Shown() per place: its own Show in row (ns.RangeVisionHere(place)).
- Breathe / Lean / Self highlight / the plate: their place's want.
- The in-range one-shots (ripple ring, reticle lock, brackets' flash): on their
  own place's arrival.

## Page (Options.lua CreateRangeHintPanel)

- Enable Page, then "Alerts": a row per place: name, Look dropdown, Range
  dropdown, When dropdown. Then "Show in": the Show in table, the same five rows
  (a row of both would be ~1100 px; the page is ~740).
- Below: the selected place's look tiles, its tick (Self highlight / Click
  ring), Test and its palette.
- The five folder tabs go.

## Saved settings (Migrations.lua)

- `rangeHintSpell<CLASS>` copied to each place's spell for that class.
- The old row `range:vision`: its Always and its Combat / Target / Location
  ticks copied to each place's row, so nothing a player sees changes.

## Status (2026-12-11, on the branch, not committed)

Built: the engine (per-place answers, Whens, holds), the looks (per-place
targets, Show in rows, arrivals), the page (Alerts rows, Show in rows, tiles),
the migration, offline test rangeplaces.lua, the old offline tests moved to
the new settings. Green: rangeplaces, rangehint, rangelooks, rangelookssnap,
rangevisionevents (forever and retail), the other range checks, check.lua,
Menu Lab (no Range Vision findings).

Left:
- Dev/RangeHintTest.lua moved to the rows (2026-12-11): RowsAsNew() starts
  each row as a new player's; the sections step is now "rows" (rows, Show in,
  each row's buttons, the Pointers button); new "tworows" (melee under you,
  a ranged spell on the plate, While in range, Coming into range). Dry run:
  Tools/offline/rangerowskit.lua (20+ verdicts judged; positions and the
  line's fade only in game). Not run in game yet.
- The tiles are words; pictures of each look's art would read faster.
- The click line's in/out color reads Under you's spell (Click has none).
- Art picks live under Range Look Style's page switch: that page off, the
  tiles' art falls back to each look's first.

## Tests

- Offline: rangehint.lua (per-place answers, two spells at once, union of
  checks, arrive / leave holds), rangelooks.lua (each place eases to its own
  target), migrations (old keys to new). Every existing Range check kept green.
- In game (once on main): one Dev/RangeHintTest.lua step: two places, two
  spells, a fake answer each, read both places' looks.

## Target frame row (2026-12-12, the user's OK on mockups)

Place "Frame" (tab 7), after Nameplate. rangeLookFrame: none, fade (Faded
portrait), portraitring (Portrait ring, inside the portrait's edge). No spell
badge on it. Drawn in RangeLooks.lua (YouArt.LiveFrame, DrawFrame), Style's
portrait shapes asked through ns.UnitPortraitShape, art from
Media/make_range_art.py --portrait-only. Tests: Tools/offline/rangeframe.lua,
/cine debug rangehint targetframe.
