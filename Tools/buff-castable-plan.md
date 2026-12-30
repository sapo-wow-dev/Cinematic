# Buff running out: only if you can cast it (plan)

Status: PLANNED and mocked 2026-12-29, OK'd as mocked, BUILT the same day; passed in game on Forever (qd785). The label is "Only if castable": the longer one wrapped in the game's font. On top of Tools/buff-own-times-plan.md and Tools/buff-groups-plan.md.
Mock: Tools/buff-castable-mock.src.html (+ Tools/buff-own-times-mock-build.py).
Asked by the user: "an option for self castable. i dont want to see thorns on alts that arent druids."

## What the player gets

Click a buff on Always. One more switch, under When missing:

| Line | What it does | To start |
|------|--------------|----------|
| Only if you can cast it | "Never shows on a character who can't cast it." Neither gray nor running out | on for a buff added by a character who knows it, else off |

- On a character who can't: its name on the chip is gray, and the picture above shows nothing for it.
- A group: knowing any one of its buffs is enough (a shaman's shields).
- A druid too low for Thorns can't cast it yet: nothing, until it's learned.
- Weapons (Main hand, Off hand): no such line, there's no spell to know.
- Buffs already on Always keep what they do: off, one click to turn on. No migration.

## Knowing it

C_Spell.GetSpellTexture(name) answers only for a spell you know (rule forever.spell.texture-by-name; q233b, on a mage:
Arcane Intellect yes, Thorns, Battle Shout and Mark of the Wild nil). By name, so any rank. Always by the name, also for
one put on the list by its ID: by ID it answers for every spell. Retail: not tested; the offline check covers only our side.

## Build

1. `Core.lua`: the comment on buffEndingOwn: `mine = true`.
2. `UI/BuffEnding.lua`: which of these you can't cast, worked out in ReadWanted into a kept table. Those are left out of
   `wanted` (gray) and Times() gives nil for them (running out, by length too, and in fights). SPELLS_CHANGED, registered
   only while a buff has the switch on, reads them again: spells can come late at login, or be learned.
3. `UI/ShowPages.lua`: the switch; SaveOwn keeps an entry that has only `mine`; Add sets it when you know the spell; the
   chip's name gray.
4. `UI/ShowScenes.lua`: the picture leaves out the ones you can't cast.
5. Offline: buffending.lua (known, not known, group, by ID, learned later, by length, in a fight), showpagesmatrix.lua
   (the switch, added knowing it and not). Then upgrade-check, Menu Lab (forever, retail, --menu-changed: the label is
   112 of 124 wide in English, so long languages need a look).
6. One confirm run on Forever, on any character but a druid: Thorns with the switch off (gray), then on (gone).

## Cost

Nobody has it on: nothing. On: one name look-up per such buff as a setting or your spells change, one table look-up per
buff as your buffs change. Nothing per frame.
