# Hover a row, see its frame (plan, v2, 2026-12-18)

PARKED. The code is on branch `parked/hover-row-reveal` (0f9bebc7, on 6ef806f6), off main since
08f29d77. Mockup: `Tools/hover-reveal-mockup.html` (v2: row highlight and per-row checks).
Ledger line: Tools/features/requests.md, 2026-12-16.

## What it is

The mouse on a row of a frames table in the settings (Unit Frames, Standard Frames, Gamepad, Chat):

1. **The row lights up** (new in v2): a gold band behind the whole row, a gold bar on its left edge,
   the name goes white. Every row of these tables does it, whether or not it has a frame.
2. **Its frames come up on the screen** with a gold pulsing outline, for as long as the mouse is on
   the row (CineMode's fade lets go of them). Nothing is saved.
3. **A row checks first whether there is anything to show** (new in v2, below).

## Per-row checks (new in v2)

Not every row has something on screen right now: no pet, no totem, no target, no focus. A row finds
one of four states, and the screen follows:

| State | What the row finds | On the screen |
| --- | --- | --- |
| real | its frame is there (or the unit exists and the frame can be brought up) | the frame up, outline on it |
| ghost | it could be there but isn't now | a dashed outline where it will be, with a row-specific word ("No pet right now") |
| can't | the character can never have it (checked by the game's own test, not a class table) | nothing drawn; the row still lights up, its tag says why ("your class has no pet") |
| row only | the row has no frame (Target circle, Self highlight, Action bar art) | the row lights up, nothing else |

The state is also written on the row (a small tag at its right, the dot's neighbor): "pet out",
"no pet now", "no target"... so the row says it before the mouse is even on it. The tag is read when
the page opens and when the unit events below fire, not each frame.

| Row | Live check ("is it there now") | Can-it-ever check | Word when it isn't |
| --- | --- | --- | --- |
| Player frame | always | n/a | none |
| Pet frame | `UnitExists("pet")` | the game's pet test: **not known which call**, probe (HasPetSpell, HasPetUI) on a hunter, a warlock and a class with no pet | No pet right now |
| Totem timers | a slot of `GetTotemInfo(1..MAX_TOTEMS)` has a totem | **none claimed**: Blizzard's TotemFrame loads for every class and shows only while `activeTotems > 0` (TotemFrame.lua:17-46, only the order of slots is class-specific), so the row can only say "no totem down" | No totem down |
| Target | `UnitExists("target")` | n/a | No target right now |
| Target of target | `UnitExists("targettarget")` | n/a | No target right now |
| Focus | `UnitExists("focus")` | n/a | No focus right now |
| Focus target of target | `UnitExists("focustarget")` | n/a | No focus right now |
| Personal bars (health, resource, mana) | our own stand-ins always exist; the resource bar by `personalPower.displayOn` | the game's own switch for the personal display | Personal display is off |
| Cast bar | a cast bar is showing now | **hidden cast bars have no place** (q1010, 2026-12-17: TOPLEFT 0 0 and CENTER 0 0, default anchors) so no ghost: the row lights up, the tag says "shows while you cast" | none |
| Gamepad frames, Buffs, Cooldown Manager... | the managed frame is shown | none yet | row only until a check is written |
| Names, plates | see below | | |

Rule for any row with no check written: **the frame's own shown state**, as built. A row's check is
a small entry in one table (`ns.PEEK_CHECKS[key] = { alive, ever, word }`), so a new row costs one entry.

Not assumed (to settle by probes, never by a class list in our code): which call tells "this
character can never have a pet" on Forever and on retail; whether a druid, monk or death knight
ever has the totem frame on Forever (the frame is class-agnostic, so the live check is enough).

## Hidden frames have no place (found, 2026-12-17)

A hidden frame the game hasn't placed yet sits at its default anchor (one point on UIParent at
0, 0): a ghost drawn there is in the screen's corner. Rule, already on the branch: a hidden frame
at that anchor, or hung on one, gets no ghost. The Target frame's ghost sat in a plausible spot
(run 2026-12-16), but it is **not yet run under the new rule** (queued q8dd9 was removed).

## Names and plates (a different way)

A nameplate needs a unit, and the frame is the game's own, per unit. Plan:
- A row for names or plates, with a target: the real plate of the target, outlined.
- With no target: a labeled chip ("Shows over your target") where a plate would be, as the mockup shows.
- Mouseover rows: nothing to reveal (they follow the mouse already); the row lights up.
Not built, not probed.

## Cost

- Row highlight: one shared texture frame moved onto the hovered row; nothing per frame.
- Poll: 0.1 s, one `IsMouseOver` per registered row, only while such a page is on screen (as built).
- Checks: run on enter and on a row change, one table lookup and one API call each; the tags are
  refreshed on the page's opening and by `UNIT_PET`, `PLAYER_TARGET_CHANGED`, `PLAYER_FOCUS_CHANGED`
  and `PLAYER_TOTEM_UPDATE`, registered only while a frames-table page is shown. No garbage in the poll.

## Build order (when it's picked up)

1. Row highlight for every registered row (register all rows, not only rows with frames).
2. `ns.PEEK_CHECKS` and the four states; the tag on each row; ghost words per row.
3. Probes in ONE run (kit test `rowpeek`): the pet "can it ever" calls on three classes; the
   totem live check with a totem down and none; the Target ghost under the unplaced rule; the
   personal bars rows. Needs: a character with a pet, one with none (the user's), a totem if one is to hand.
4. Names and plates.
5. Parts under the "+" (Portrait, Health bar): outline just that part.
6. What's new: judged "a behavior of existing rows", no entry (2026-12-17); revisit when the rows' tags land.

## Tests

- Offline `Tools/offline/rowpeek.lua` (on the branch, 22 checks) grows a case per state and per row check.
- In game `/cine debug rowpeek` (steps player, ghost, cast on the branch) grows a step per row check;
  the class-dependent ones say where they need you ("start where the user is").
