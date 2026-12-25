# Class and role icons beside names: build plan

Asked 2026-12-25: do the nameplate icons work on names too, then "Plan both". **Built 2026-12-25, not committed**; ledger Tools/tests/name-icons.md.
It shares `Plates/PlateParts.lua`, `PlateGuild.lua`, `NameRowLook.lua`, `NamePage.lua`.

**Goal:** a player's class and role icon beside their name while the name shows alone, as beside the health bar. Off until turned on.

## What there is today (read in the code, not tried in game)

- Class and role icons hang on the health bar and fade with the rest of the nameplate (`PlateParts.lua` `RefreshClass`, `RefreshRoleIcon`:
  level times `bodyShare`). Name alone: that share is 0, so they're hidden.
- A service NPC's icon in front of its name is text of its own, held to the name's left edge (`PlateGuild.lua` `Refresh`,
  `NameServiceIcons`). It needs no measuring, which Forever refuses on plates (`forever.plate.region-restricted`).
- That text is also the guild line, one per plate. A player can have a guild under the name and icons in front, so icons need their own.

## What the player gets

```
[role] [class] Thandril
              <Guild>
```

- **Order:** role, class, name, as beside the bar.
- **The name never moves.** The icons hang off its left.
- **They come and go with the name.** The Names page's Show rows already say when; no second Show in table.
- **Players only.** Role icons for group members only: the game gives roles for nobody else.
- **Filling in to the full nameplate** (you target them): the name's icons go out in the first half, the bar's come in during the second,
  as the name does. The bar's icons keep today's fade for everyone without name icons.
- **Not possible:** names past nameplate range are drawn by the game, so no icons there. Same for plates the game locks (friendly players
  in retail dungeons).

## Settings

On Names > Style, open Friendly players, Group members, Recent allies or Enemy players: one new row, **Icons**, with what's on at its right.
It opens:

| Row | Choices | For |
|---|---|---|
| Class | on / off | all four |
| Role | Off / Tanks and healers / All | Group members |
| Size | 50 to 200%, there while one is on | all four |

- That's nine rows for Friendly players: 27 px too many at the usual height, so nine-row pages use the home page's slimmer rows.
- The Nameplates > Icons page stays as it is: the bar's icons. The two are separate, so turning one on doesn't change the other.
- Group members and Recent allies follow Friendly players until they have their own, like every setting there.
- Page switch off: names are the game's, no icons. No theme turns them on.
- Size 100% is 20 px beside a 20 px name, and grows with the kind's name size.

Saved as three more name settings in `NameRowLook.lua`'s `GAME`: `ClassIcon = false`, `RoleIcon = "none"`, `IconScale = 1`. Following,
the own-value dot, Undo, Reset, profiles and sharing come with that list. No upgrade step: nobody has the keys, and unset means off.

## How it's drawn

- New file `Plates/NameIcons.lua`, one text per plate, made the first time that plate needs it. Both icons in one text
  (`|T...|t|T...|t`, the art of `PlateIcons.lua`'s `IconText`), right edge held to the name's left, 5 px gap.
- Scale from `guildLine.Dress`, shared rather than copied, so icons and name stay the same size on screen, near and far.
- Icons keep their own colors: no name color, outline or shadow.
- **Glow and band** go round icons, name and guild together. `DressNameParts` takes a side or a line under today, not both: it learns both.
- **Preview:** `NameSample.lua` draws them on Elandra (healer), Thandril and Varek.
- Moved off the plate's unit frame with the plate, as the guild line (Forever hands frames round a pool).

## A gap to fix on the way

`ReadClass` and `ReadRole` keep "no icon" when the game hides the answer (secret), until that plate gets a new unit. So a player
first seen while it's hidden has no icon afterwards either, beside the bar too. Plan: keep only real answers, and ask the missing ones again
when a fight ends. Bar icons change only in that case: they show up where they were missing.

## Open, for the game run

| # | Question | Known so far |
|---|---|---|
| Q1 | Class of an enemy player, first seen in a fight, Forever | the docs say hidden only when identity is restricted; not tried |
| Q2 | Class and role of group members in a dungeon, Forever | open: only mobs were tried, theirs is hidden |
| Q3 | Do the icons sit right beside a real name, near, far and zooming | the service icon does it the same way |
| Q4 | Does a retail friendly player outside a dungeon work the same | open |

Hidden answer: no icon, never an error.

## Performance

- **Off (everyone at first):** one flag worked out when a setting changes, one check a plate drawn. No text made, no game call.
- **On:** class read once per player, role once per group change (both already kept). The icon text kept by class, role and size, so nothing
  new is made after the first. While fading, only the alpha is set; words, font and place only on a change.
- Nothing runs every frame of its own.
- Measure in `Tools/sim`: 40 nameplates, all players in a group, off against today's code (has to be within noise) and on against off.

## Build order (one build, one game run, one commit)

1. Before-and-after check on today's code: names, guild lines, service icons, glow, band and bar icons, both clients, with the saved
   settings `namesaftermatrix.lua` uses. Must pass against itself.
2. The nine-row fit in Menu Lab, six languages.
3. The three settings, off. Check: nothing differs.
4. `NameIcons.lua`, then the glow and band round all three.
5. The hidden-answer fix, with its own check.
6. The Icons row, its view, the preview, search words.
7. `upgrade-check.py`, `rulewalk.py`, Menu Lab on both clients then `--menu-changed`, the speed bench.
8. One Forever run, one short retail one. Extends `/cine debug namestylepage`. Needs other players in sight, and a group for roles.
9. What's new entry, then the commit when asked.

## For you to decide

1. **Where the settings go.** Decided 2026-12-25: an Icons row in each player kind on Names > Style. Build OK'd, once the Names page is
   committed.
2. **Damage role icons.** Planned: Role offers Tanks and healers, or All, since most of a group is damage.
