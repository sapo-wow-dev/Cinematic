# Buff running out: groups, any one of them counts (plan)

Status: PLANNED and mocked 2026-12-29, OK'd by the user as mocked (Or, Icon, the weapon hands), BUILT and committed 2026-12-29; passed in game on Forever (q49c6, q0736). On top of Tools/buff-own-times-plan.md, whose
entry (buffEndingOwn) it adds to. Mock: Tools/buff-groups-mock.src.html (+ Tools/buff-own-times-mock-build.py).
Asked by the user: "the ability to group buffs ... a shaman with different shields but you can only have one shield on. or
rogues with poisons, or shaman weapon imbue. the icon that shows should default to the last one or allow for an override."

## What the player gets

Click a buff on Always. Under When under and When missing, two more lines:

| Line | What it does | To start |
|------|--------------|----------|
| Or | the other buffs that count as this one, a chip each with an x, and "+ Add" (your buffs, or a name typed) | none |
| Icon | Last used, or one of the group's pictures | Last used. The line is only there with two or more |

- The group is one chip: "Lightning Shield +2  2 min". Its time and When missing are the group's. Any one on you: not
  missing. The one that's on you is the one that runs out, with its own real icon: Icon only picks the gray one.
- A buff is in one place: added to a group, it leaves its own chip, Never, or the group it was in.
- Taken off a group with its first buff's x: the whole group goes, as a chip's x does.

## Weapons: a group already

"Main hand" and "Off hand" are offered under Always' "+ Add" while you hold a weapon there. Any poison, oil, stone or imbue
on that weapon counts, so there's nothing to group: no Or line. Icon: Last used, or one it has seen on that weapon (the
last four). Each hand on its own: a rogue with one poison gone sees that one.
Names can't be asked for (the game gives an enchant's number and picture, not its name), so the pictures are the choice.

## Existing sets

ns.COOLDOWN_BUFF_ALTERNATIVES (UI/CooldownMissing.lua) stays silent for the same buff cast on a group (Prayer of Fortitude).
Its choices (armors, shields) are not: adding one of those starts the group with the others this client has, to see and
take off. (That list found no Water Shield on Forever, 2026-11-23: a name typed or a buff on you covers what's not in it.)

## Build

1. buffEndingOwn[name] gets `any = { names }`, `show = name or picture` (nil: last used), `last = picture` (kept as one is
   seen on you or your weapon). Weapons: "@main" and "@off" on Always. Nothing for existing players to migrate.
2. UI/BuffEnding.lua: a map from each member's name to its group, built as the lists change; TrackEnchant reads the
   picture and number from C_Item.GetWeaponEnchantInfo (Forever; else the weapon's own picture, as today).
3. UI/ShowKit.lua, ShowPages.lua: the two lines; the add box serves one list at a time.
4. Offline: buffending.lua (any one on, last used, override, both hands), showpagesmatrix.lua (moves between lists).

Cost: one table look-up per buff as your buffs change. Nothing per frame.

## Open, goes into the confirm run of the first part

- Q13: C_Item.GetWeaponEnchantInfo on Forever: enchantIconID a real picture (the poison's, not the weapon's), enchantID
  plain, out of fights? The game's code uses the picture for its own option displayTemporaryEnchantIcon, so it should be.
  Needs a poison, oil, stone or imbue on a weapon. No -> the weapon's own picture, and no Icon line for weapons.
