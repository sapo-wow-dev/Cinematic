# Respect Blizzard setting: plate on / name on / both off (plan, 2026-12-15)

Status: PLAN ONLY, nothing built. Asked by the user after seeing the Names page's Target tab dimmed (Names row) on a
character whose game Names options are on (NPC Names: All NPCs, Friendly Players on).
Code today: Plates/FollowGame.lua (follow.PLATES, follow.NAMES, follow.HoldsPlate / HoldsName / HoldsTarget /
NameForBar). Earlier plan: Tools/plate-own-settings-plan.md. Fix card to write: Tools/audits/2026-12-15-follow-game-names.md.

## The rule the user wants (every kind of unit, boxes ticked)

| The game's plate option | The game's name option | We show |
|---|---|---|
| on  | any | the plate (bar and name, as our rows say) |
| off | on  | the NAME alone, no bar |
| off | off | nothing |

"As our rows say": the row's own ticks (Always / Combat / Target / Location) still decide WHEN. The game's options
decide the most that can show. Not 1:1: one option can stand for several of our rows, and a row can need two options
(see the mapping below). Unticked box: the rows alone, as now.

## What the code does today, and where it breaks the rule (read, not all seen in game)

1. Two tables that never meet. follow.PLATES (nameplateShow*) holds bars; follow.NAMES (UnitName*) holds Names-page
   rows. Only follow.NameForBar joins them, and only for ENEMY kinds, and only IN A FIGHT ("a held back enemy needs its
   name"). So plate off + name on, out of a fight: nothing shows (seen: Forever runs q8566 and q21dc, own plates off,
   target's name read 0.00 out of a fight; the name showed only in the fight).
2. The target's Names row (YourTarget) is gated on ONE option, UnitNameFocused ("Target's name"). That option is 0 by
   default (test logs, recorder) and the game's Options page has NO checkbox for it (retail's Names section, the user's
   screenshot: My Name, NPC Names, Critters and Companions, Friendly Players, Minions, Enemy Players, Minions). So the
   row is dimmed with no way for the player to undo it. The old plan said "all on as Forever ships": wrong.
3. Which box governs which side is implicit: Enemy/Friendly tab boxes govern bars, the Names box governs name rows.
   A held-back plate with the Names box UNticked has no stated answer.
4. Not known (must be read before building, see Probes): what UnitNameFocused does in game (names over the target even
   with the kind's name option off?), and whether the game writes a name itself for a unit with no plate when CineMode
   is not holding plates on.

## Design

One answer per kind, from both options, kept in the existing Work() pass (no new pass, no new setting):

  follow.Shows(kind) -> "plate" | "name" | "none"
    plate  = plates[kind]  (all/any nameplate options on, as today)
    name   = names of that kind (the mapping below), counted ON when the Names box is unticked (rows alone)
    "plate" if plate; else "name" if name; else "none".

Users of it:
- Bars: held back when Shows ~= "plate" (same as HoldsPlate false-path today; "fight" / Always-show logic unchanged).
- Names over a held-back plate: drawn by OUR name row (the NamesAlone path, ns.plates.alone) whenever Shows == "name",
  not only in fights. In a fight the same, so NameForBar goes away or becomes this.
- Nothing: Shows == "none": the row is held, its name too, in and out of a fight.
- Your target: by the target's own kind (HoldsTarget already maps kind; extend to names). UnitNameFocused becomes an
  "or": the target's name shows if its kind's name option is on OR UnitNameFocused is on. It is never the only gate.
  The Names page's Target "Names" row then dims only when both are off (as the rule says).
- The row dimming on the pages (follow.RowOff) reads Shows, so a Names row dims only when its kind shows "none" or, for
  a bar-only row, when Shows ~= "plate".

Mapping (kind -> plate options, name options; to be checked against Tools/engine/api/forever-cvars.txt and, for retail,
the retail Options page; the NPC Names dropdown is several options at once):

| Kind | Plate (all) | Name (any) |
|---|---|---|
| Enemy NPCs | nameplateShowEnemies | UnitNameHostleNPC or UnitNameNPC |
| Neutral NPCs | nameplateShowEnemies | UnitNameNPC |
| Enemy players | nameplateShowEnemies + EnemyPlayers | UnitNameEnemyPlayerName |
| Enemy minions | enemies + one minion option | the four UnitNameEnemy*Name |
| Friendly players (group members, recent allies, TRP3) | nameplateShowFriendlyPlayers | UnitNameFriendlyPlayerName |
| Friendly minions (my pet, group minions) | friendly players + one minion option | the four UnitNameFriendly*Name |
| Friendly NPCs / Service NPCs | nameplateShowFriendlyNPCs | UnitNameInteractiveNPC, FriendlySpecialNPCName or UnitNameNPC |
| Critters | none (no plate option) | UnitNameNonCombatCreatureName |
| Self | none | UnitNameOwn |
| Your target | by the target's kind | by the target's kind, or UnitNameFocused |
| Mouseover, All names | never held back (unchanged) | |

"Not 1:1" cases the tests must carry: the NPC Names dropdown (None / Quest / Hostile / Interactive / All) lighting
different options; minions needing two options; Always Show Nameplates off (plates only in fights) leaving the name
rule as it is; nameplateShowOnlyNameForFriendlyPlayerUnits (a friendly plate drawn as its name: counts as "plate").

## Probes first (one batched in-game run, Forever; retail where the user is there that day)

Read, change nothing: with a hostile NPC targeted and the game's own options set by the test (yours back after), in
CineMode on and off, out of a fight: the four combos plate on/off x name on/off, each with the boxes ticked and
unticked: what the GAME draws (name over head? plate?) with CineMode off, and what we draw with it on (bar level, name
level, who wrote the name). Plus UnitNameFocused 0 vs 1 on the same target: does the game draw a name for it. This
settles open item 4 before the design is final. Extend Dev/NamesAloneTest.lua step follow (a new step "truth") rather
than a new test; rehearse in Tools/offline/namesalonekit.lua first.

## Tests (the logic in the tables above, written as the truth table, independent of FollowGame's own tables)

1. Offline oracle: Tools/offline/followgametruth.lua (new): its OWN small table (kind -> plate options, name options,
   written out by hand from the mapping above, not read from follow.PLATES), and for every kind x plate on/off x name
   on/off x Always Show on/off x boxes ticked/unticked x in/out of a fight x CineMode on: expected "plate"/"name"/"none"
   vs the real plate pass's bar level and name level (the stand-in plate that gives levels is namesalonekit.lua's).
   Both clients. Must FAIL with Shows() broken (told, as the other kits do). Includes the three user-given lines
   verbatim as named cells: "nameplate on -> nameplate", "nameplate off, name on -> name", "both off -> nothing".
2. Offline: followgametable.lua gets the mapping check (every kind has both sides, no option twice with different
   meaning); followgameupdate.lua: the Target row is not dimmed with UnitNameFocused 0 and the kind's name on.
3. The Names/Nameplates pages: the Target tab's Names row not dimmed in that case (Menu Lab shot).
4. In game: step "truth" (above): the four combos on a real mob, read as numbers, shots. Friendly kinds need a second
   player: asked for by name, skipped (and said why) without one; the retail follower dungeon (dungeonplates realfollow)
   gets the same four combos on its enemy target.

## Existing players

Settings saved: unchanged (no new key). Behavior: with the box ticked (on for everyone since 2026-12-15) a held-back
kind whose name option is on now shows its name where it showed nothing, and the Target row stops dimming. That is the
fix, not a new setting; declare it in the fix card and run Tools/upgrade-check.py (expect no changed values).

## Performance

How often: Work() already runs on a game-option change or every 5 s; Shows adds one table write per kind (about 12) and
no game calls. Per plate pass: HoldsPlate / HoldsName stay table reads; Shows is read, not computed, per plate. No new
allocation per frame (the answer strings are three constants). Measure with Tools/perf after, plate pass in a crowd.

## Decisions for the user

1. Names box UNticked while the Enemy tab box is ticked: count the name side as ON (rows alone) as drafted? Or as OFF?
2. The name over a held-back plate OUT of a fight: always (the rule as given), or only when the row's own ticks say?
   (Drafted: the row's ticks decide when, the game's options only whether.)
3. UnitNameFocused as an extra "on" for the target only (drafted), or ignored entirely.
