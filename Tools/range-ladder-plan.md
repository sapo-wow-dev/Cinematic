# NOT CHOSEN (2026-12-18): the user chose A2, see Tools/range-copies-plan.md

# Range ladder (2026-12-18)

A player (Papyrus, Discord "Range vision improvements") wants several spell
ranges tracked at once, mostly on the nameplate and/or target frame, without
clutter. The user picked mock B (Tools/range-multi-mock.html): one new place,
"Range ladder", a pip per spell. (A, a Duplicate row button, was not chosen.)

## What it is
- A new place `Ladder` after Frame in PLACES (Visions/RangeHint.lua:63), RANGED.
- Up to 5 spells from the player's bars, per class: `rangeLadderSpell<n><CLASS>`
  (n 1-5, "" = empty). Order: shortest first (sort by the game's maxRange of
  the base spell; ties keep the pick order).
- Look: Pips (a thin bar per spell, lit while in range, dim while out). Shown
  on the nameplate and/or the target frame: `rangeLadderPlate`,
  `rangeLadderFrame` ticks. One When for the ladder (default "in").
- Its own Show in row `range:ladder` (Always ticked), default OFF for everyone:
  look = None, no spells picked.

## Engine
- Per spell: `answers[spell]` already exists (one IsSpellInRange per spell per
  check). The ladder adds up to 5 distinct spells to SyncChecks' union; inactive
  (look None) asks nothing.
- `places.Ladder.pips[i]` = in range true/false, kept table, refilled in place.
- Cone of Cold / Frost Nova (self-centered): no way found to check them; the
  picker lists only spells that answer IsSpellInRange; the page says so.
- Talents (+3/6 yd): IsSpellInRange is the game's own answer, so they should be
  included. NOT known: untested, no mage on the test side. Sorting by base
  maxRange could then be off by 3-6 yd; fall back to the pick order if so.

## Files
Visions/RangeHint.lua (place, answers), Visions/RangeLooks.lua (Pips look on the
plate rig and the target frame), Options.lua (row + spell chips), Core.lua
(ns.DEFAULTS via the PLACES loop), Frames.lua (Show in row), Migrations.lua
(none needed: new keys, default off), Dev/RangeHintTest.lua (extend), Tools/offline
(rangeladder.lua).

## Clients
Forever and retail: IsSpellInRange plain in fights on both (rules
forever.spellrange.plain-in-combat, retail.spellrange.plain-in-combat).
Retail target frame anchor to check.

## Performance
At most 5 extra IsSpellInRange per check (range event or 0.25 s watch); answers
in kept tables, no garbage per check; pips only redraw when a pip flips; off =
nothing asked, nothing drawn.

## Test
Offline: pip states per distance, ordering, empty list, off. In game: extend
`/cine debug rangehint` with a ladder step (2-3 ranged spells on the test class).

## Open (ask)
- Where the Range ladder row sits on the page (after Target frame, as mocked).
- Pip shape choices beyond Bars; "show yards" tick (needs the spell's range
  label; skip in v1?).
- Size: medium, one session.
