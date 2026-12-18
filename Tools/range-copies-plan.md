# Range Vision row copies, a look each (A2) (2026-12-18)

A player (Papyrus, Discord "Range vision improvements") wants several spell
ranges tracked at once on the nameplate and/or target frame. The user chose
mock A2 (Tools/range-multi-mock.html, tab A2): a "Duplicate row" button on the
Nameplate and Target frame rows; each copy has its own spell, When, Show in
and ITS OWN LOOK. (Not chosen: the one-row Range ladder, Tools/range-ladder-plan.md.)

## The rule that makes it work
A look can be used once per place (the user, 2026-12-11, extended): a look picked
by one row is greyed, tagged with that row, on the others. So every look has
exactly one row that holds it, and its spell, When, keep time and Show in come
from that row. The looks' own Style (Brackets, Arrows, Beacon...) stays one per look.
Caps follow: Nameplate 3 looks today (Brackets, Arrows, Beacon) so 3 rows,
Target frame 2 (Faded portrait, Portrait ring) so 2 rows. NOT checked in game:
two plate looks drawn together (Brackets + Arrows may overlap on a narrow plate).

## Settings (new; existing players' settings do not change)
- Fixed slots, not dynamic rows: copies Plate2, Plate3, Frame2 added to the place
  list (ranged), so the loops in Visions/RangeHint.lua:63-172 give each its
  rangePlaceSpell<Slot><CLASS>, rangePlaceWhen<Slot>, rangePlaceKeep<Slot>,
  rangePlaceAlways<Slot>, rangePlacePress<Slot><CLASS> and Show in row range:plate2...
- rangeLook<Slot>: the copy's pick, default "none". A copy is "added" by
  rangeCopies<Place> (0..cap), default 0; Remove clears that slot to defaults.
- ns.RANGE_PLACES stays the 7 base places (tests and menus count them); a new
  ns.RANGE_SLOTS lists the copies, and the engine loops read both.
- No migration: all new keys, default off/none/0. A look a player already picked on
  Plate or Frame still maps to Plate or Frame (the base row is the fallback).
  Declared undeclared-change risk: none intended; a matrix test proves it.

## Engine (Visions/RangeHint.lua)
- places[slot] like any place; answers[spell] already one game call per distinct spell.
- SyncChecks' union grows by the copies' spells: at most 3 more (Plate2, Plate3,
  Frame2) beyond today's. Inactive (look None) asks nothing.
- HereMask: 3 more bits, still one compare.

## Looks (Visions/RangeLooks.lua)
- Every `PLACE_OF_TAB[TAB_OF[look]]` lookup (lines ~166, 171, 375, 3048, 4141) and
  CHOICE_KEY/targetOf/Shown become "the row that holds this look": a small kept
  table look -> slot, rebuilt when a pick changes (not per frame).
- Per-row Shown(), WantOf, hold/arrive timing read that row.
- Breathe/Lean/Self highlight etc. unchanged (not copied).

## Page (Options.lua ~21168-22027)
- Duplicate row / Remove buttons on Nameplate and Target frame rows; Duplicate
  greys out at the cap.
- Each copy's Look list greys looks another row of the place holds (tag: that row).
- Show in table: a row per copy (right after its place), indented, in the same
  list as today (rows[] at ~22027).
- Hide unclickable: a copy not added is not shown at all.
- Menu Lab: --menu-all must draw the new rows; Style page tabs unchanged (a look's style is the look's).

## Clients
Forever and retail as the base rows: whatever the Plate and Frame rows do on
each, the copies do (ns.isRetail gates copied). IsSpellInRange is plain in fights
on both (rules forever/retail.spellrange.plain-in-combat).

## Performance
- Worst case a mage with all copies: up to 3 more IsSpellInRange per check (a
  check every 0.1 s at most, or on the range event): about 30 plain C calls a
  second extra, answers in kept tables, no garbage. Measure with Tools/perf
  (range check ms, before/after) before commit.
- Nothing runs for a copy that is off.

## Tests
- Offline (new Tools/offline/rangecopies.lua + extend rangerowskit/rangehint
  count checks): exclusive looks, caps, Duplicate/Remove, look -> row mapping,
  old picks unchanged (a matrix against the current code), off = nothing asked.
- The /audit kit applies: a fix card + matrix, because Plate/Frame code changes.
- In game: ONE step on /cine debug rangehint ("copies"): two plate copies with two
  ranged spells and two looks, at three distances; screenshot of the plate looks
  together (checks the overlap). Needs an enemy plate and the player's character
  (stacktest/no mage).

## Size and risk
Big (a plan file first: this). The risk is the look -> row lookups in a 4500-line
file and every hard-coded 7-place count (Tools/offline/rangehint.lua:360,
rangesound.lua:15, Dev/RangeHintTest.lua:3040, Options.lua, menu_dump.lua).

## Decided (the user, 2026-12-18)
- No Pip look in v1: caps stay Nameplate 3 rows, Target frame 2 rows.
- No copies for Under you.
- Cap raised later only if more looks are added or a look may be used by more than one row.

## Next
Waiting for the user's OK to build (phase 2: build, offline rangecopies.lua + audit matrix, perf measure, the one /cine debug rangehint copies step through the test queue, then What's new).
