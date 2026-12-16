# Names page: Respect Blizzard setting per tab (plan, 2026-12-15)

Asked: the Names page has one general box; make it look and work as on Nameplates (a box per tab, the game's own
state beside it), matching the game's Names options, the NPC Names dropdown included.
Status: plan, reviewed against the code, nothing built. followGameNames is in no release tag: it can be replaced
with no migration.

## The game's Names options and our rows
(Blizzard_SettingsDefinitions_Frame/Nameplates.lua, Forever export.)

| Game option | Setting | Our tab | Our rows |
|---|---|---|---|
| My Name | UnitNameOwn | Friendly | My name |
| Friendly Players | UnitNameFriendlyPlayerName | Friendly | Friendly players, Group members, Recent allies, TRP3 players |
| its Minions | UnitNameFriendlyMinionName | Friendly | both Minions rows |
| Enemy Players | UnitNameEnemyPlayerName | Enemy | Enemy players |
| its Minions | UnitNameEnemyMinionName | Enemy | Minions |
| Critters and Companions | UnitNameNonCombatCreatureName | Enemy | Critters and pets |
| NPC Names (dropdown) | four settings, below | Enemy + Friendly NPCs | Hostile, Neutral / Friendly, Service |
| My Secondary Name | UnitSurnameOwn | none | no row: left alone |
| (no option) | UnitNamePlayerGuild | Extras | Guild names |

NPC Names: what each choice lets show.

| Choice | Hostile | Neutral | Friendly | Service |
|---|---|---|---|---|
| Quest NPCs | no | no | some | no |
| Hostile and Quest NPCs | yes | no | some | no |
| Hostile, Quest, and Interactive NPCs | yes | no | some | yes |
| All NPCs | yes | yes | yes | yes |
| None | no | no | no | no |

follow.NAMES already answers these as in the table. Only the box and the words are missing.

## What it looks like
The box over the tabs goes; All names and the tabs move up 30. Each tab's own box, under its heading:

    Friendly      [x] Respect Blizzard setting   Friendly players: On    Minions: Off    My name: Off
    Enemy         [x] Respect Blizzard setting   Enemy players: On    Minions: Off    Critters and pets: Off
                                                 NPC names: Hostile and Quest NPCs
    Friendly NPCs [x] Respect Blizzard setting   NPC names: Hostile and Quest NPCs

- The players' state is always said; Minions, My name and Critters only when off (as Nameplates' Minions and Minor).
- NPC names always says the dropdown's choice, in the game's own translated words (its NPC_NAMES_DROPDOWN_ strings).
  Green: all of that tab's NPC rows can show. Yellow: some. Red: none. So "Hostile and Quest NPCs" is yellow on both.
- Settings matching none of the five choices (set by console or another addon): "Custom", not the game's "None".
- Target and Extras: no box, as Nameplates' Target tab. Your target's name goes by its own side's box.

## Build
1. Core.lua, Profiles.lua: followEnemyNames, followFriendlyNames, followFriendlyNPCNames, on to start; followGameNames out.
2. Plates/FollowGame.lua:
   - a names row -> its box, a kind -> its names box; follow.Names(row) in place of follow.Names(). HoldsName, Shows
     (so NameForBar, TargetNameHeld) go by it.
   - Minions rows and their heads go by the game's Minions box alone (as 76afdd89 did for plates).
   - Guild names: never held back (UnitNamePlayerGuild to LOOKS).
   - NameState, NameOff and NPCChoice for the lines, read only when a line refreshes.
   - SetBox: ticked gives back that tab's settings; unticked writes that tab's ticked rows, as Nameplates does. Only
     ever on, never off. In a fight: once it ends.
3. Effects.lua: SyncNameRow and plates.NoRowWrites go by the setting's own box.
   UnitNameNPC (All NPCs) belongs to both NPC tabs: written only while both their boxes are unticked.
4. Options.lua: RespectBox takes a names line (two lines on Enemy); the three sections use it; followNames and
   FOLLOW_HEIGHT out.
5. LazyPageDefaults.lua again by lazyaudit.lua --write; the test files that set followGameNames.

## Tests
- followgametable: every Names row goes by its own tab's box alone; Guild by none.
- followgametruth: the five dropdown choices + a custom mix x each names box x every NPC kind, from its own table.
- followgameupdate: each tab's line for all five choices and Custom; each box alone; Reset; a shared code.
- New, namesboxwrites.lua: the two NPC boxes x the five choices x rows ticked or not: nothing a ticked box covers is
  ever written; ticking gives back.
- Menu Lab: the three tabs, longest choice, both clients. Then one in-game run (findtabs, its mirror step): the lines
  against the game's dropdown, a shot per tab.
- Fix card in Tools/audits. Expectations that change, to OK: one Names box -> three; Minions by the Minions box alone;
  Guild names not held back.

Performance: one more table read per name row asked (answers already kept per frame); no game call or garbage in any
pass. The lines read about ten settings, only with the page open and a setting changed.

## Review: what reading the code changed
1. Minions would have lied. The Names rows count pets, guardians and totems; the game's box is Minions alone. Unticked
   there, the line would say Off with the row still up. Build 2.
2. Guild names is held back by a setting the game's window has no box for, so nobody can undo it from there. With the
   general box gone nothing would explain it. Build 2.
3. All NPCs is one setting for two tabs. With Enemy ticked and Friendly NPCs not, unticking a friendly row would have
   turned it off and taken the neutral names with it. Build 3, and its own test.
4. All NPCs turns the other three settings off, so a line reading them one by one would call hostile names Off.
   The line goes by the choice.
5. Long choices don't fit beside three other states: the Enemy tab gets a second line.

## Limits, left as they are
- Quest / Interactive choices let only some friendly NPCs show. On nameplates our Friendly NPCs row shows them all:
  telling them apart needs a per-unit check. The yellow line is what says so.
- All NPCs with the Hostile row kept up but not Neutral: past nameplate range CineMode shows no hostile names (read
  in the code, not tested). As before this plan.
- Neutral names past nameplate range need All NPCs, so not while either NPC box is ticked and the game has it off.

## Not known
- Whether retail's options window has the same five choices: only Forever's is exported. The in-game run on retail says.
