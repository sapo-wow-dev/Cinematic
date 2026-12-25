# Cooldown Manager on one page (plan)

The user, 2026-12-25: "C, scenes first", then "Looks great, build". The mock is the spec:
`Tools/cooldowns-three-ways-mock.src.html` (built by `cooldowns-three-ways-mock-build.py`).
One page takes the place of the section's Show, CDM, Settings and Style tabs.

## Where it lives

- `Style/CooldownPage.lua` (part Style, on `Style/RowKit.lua`), page id "Cooldown Manager" as before.
- Style left out (Modules.lua): no RowKit, so the old grid page and its tabs stay.
- The old names lead to the matching place (`ns.CooldownOldPage`): "HUD:cdm", "Cooldown Settings",
  "Cooldown Manager Style".

## Existing players

- No saved setting changes by itself: same keys, same defaults, nothing migrated.
- The looks still count only while `cdmStyle` and that look's tab switch are on (`ns.StyleLook`). The page shows
  what's in effect: a look that's off shows the default.
- Changing a look while it's off turns it on, in ONE undo step: the other looks that were off get their defaults
  written, so nothing else on the bars changes.
- `styleGeneral` off: the look lines are greyed.
- `handleCooldowns` off with the section on: kept; a "Spell icons" switch shows in More only then, Show in stays usable.
- A bar's switch is its old tab switch (`ns.CDM_TABS`).
- Old scenes (city, inn, CQL) stay as they are.

## Undo

One step per click, through `Studio.Apply`, over copies of the Cooldown Manager's tables.

## Checks

- `Tools/offline/cooldownpage.lua`: every view, every control changes what it says and Undo puts it back, old
  page names, off states, looks turned on without changing the others.
- Existing cdm checks, `upgrade-check.py`, Menu Lab on both clients beside the mock.
- One game run: extend `Dev/CdmGridTest.lua`.
