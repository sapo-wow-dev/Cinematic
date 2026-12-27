# A line for friendly players who are fighting (planned, built and committed 2026-12-27, passed on Forever)

Asked: rudy (Discord #help, 2026-12-18), friendly players' nameplates while they fight, in the open world.
Mock: Tools/fighting-friends-mock.src.html (its -build.py). Line numbers are of 2026-12-27: search the names.

## Decided (the user, 2026-12-27)

- A line on the page, not a rule word: a rule is answered once for all friendly players, not for each one.
- Its name is "Fighting", under Friendly players. "In combat" on that page is your own fight.
- It has both answers, Nameplate and Name only.

## What you get

- Interface > Nameplates & Names > Friendly > Friendly players > Fighting. Never and Never to start, for everyone.
- Up while a friendly player fights, 3 s longer, then it fades. Group members, recent allies and duelists count too.
- It only adds: a player another line already shows stays up.
- Distance (Friendly), All names, Respect Blizzard setting ("Off in game") and Parts work as for Recent allies.
- Dungeons & raids: as Friendly players there. The game has those plates all on or all off.
- Its choices work as on every other line, so Open world alone doesn't count in your own fights. The rule `world` does.

## Facts it stands on

| What | State |
|---|---|
| UnitAffectingCombat on a friendly player's plate reads plain | seen on Forever (q135d, q72e5) |
| It's true only while they really fight | not confirmed: 10 reads, all from one plate |
| The game sends UNIT_FLAGS for their plate as their fight starts and ends | not tested |
| It reads for a group member | seen on Retail's party frames, not on a plate |
| Any of it on Retail's plates | not tested |

## How

Row key: `FriendsFighting`. NOT `FightingFriends`: FriendWants' key list (ListKeys, Effects.lua) matches a row by the end of
the setting's name, so `plateAlwaysFightingFriends` would count as the Friendly players row and turn every plate on.

1. **Plates/PlateFighting.lua**, new, in both TOCs beside PlateWithin.lua and built like it.
   - `ns.PlateFighting.Level(unit)`: 0 to 1. Asks UnitAffectingCombat (pcall, secret or nil = not fighting).
   - Events only while a side of the line is on in CineMode: UNIT_FLAGS (its unit only), UNIT_FACTION,
     NAME_PLATE_UNIT_REMOVED. A plate that comes into view mid-fight starts whole.
   - Fight over: a time 3 s on, one C_Timer for the nearest. Fighting again clears it. Fades by Fade in / Fade out, at most
     30 steps a second, RefreshPlateAlpha on that plate alone.
   - If UNIT_FLAGS turns out not to come, the plates' own timed refresh asks again (up to 2 s late).
2. **Effects.lua**
   - unitRowLevel, UnitRowActive (true: who, is asked per plate), WITHIN_ROWS, UNIT_ROW_KIND (Friends).
   - UnitRowAlpha and the names loop in PlateAlphas: the row's level times `Level(unit)`, asked after `level > alpha`.
     InUnitRow: a friendly player with a level over 0 (for /cine why).
   - NAME_GROUPS (plateOnly, unitRow, ofKind Friends), UNIT_NAME_ROWS, SideShown, and the pass's nameTarget, which else
     wants you in a group for a unit row.
   - PlateTabOff and NameTabOff lists, and the label tables of the Why window (4).
   - FRIEND_ROWS and FriendWants, with the city gate below.
3. **Core.lua**: PLATE_UNIT_ROWS (makes its plate defaults), the two lists of name keys, nameKeepFriendsFighting = false.
4. **Plates/FollowGame.lua**: PLATES, NAMES and nameBoxOf, as Recent allies.
5. **UI/ShowHeads.lua**: People (kin "friends", before Minions), SHORT, INSIDE, NEEDS (both), PARTS_OF, CROWD, BY, GOES_BY, and
   `under` in Choices, so it's in the list beside the person too. This file has someone else's uncommitted work: that lands first.

## The cost, and the city gate

Any row that can show friendly players makes the game build all of their plates. In a city that took turning from 19 to
8 fps (turnlag, 2026-11-15). FriendRowWanted counts Open world, In combat and any rule in every place, cities too.

So for this row alone, in FriendWants:
- in a city (`ns.GetPlaceType() == "city"`): only if it's Always, the place you're in is picked (Cities, or PvP while
  you're flagged), Grouped is picked and you're in a group, or its rule is true right now;
- anywhere else: as the other rows.

FriendWants keeps its answer for 10 s or till the place's suffix or a tab changes. Being in a city goes into that key too:
flagged, the suffix can stay the same as you walk in. Plate settings can't change in a fight, so the answer holds till its end.

In combat alone therefore shows nobody in a city. The bars (FRIEND_BODY) are asked for by the Nameplate answer only; Name only
needs just the plates. Friendly players and the other rows are not changed.

- Off: one number compare a plate a pass, no events, no plates.
- On: one call a friendly player's plate a pass and one per UNIT_FLAGS of theirs. No tables or strings per pass.

## Existing players

Every new setting starts false, so nothing shows that didn't. No migration. Tools/upgrade-check.py must pass undeclared.

## Tests

Offline, Tools/offline/platefighting.lua, both clients:
- only the fighting player's plate and name; the 3 s; fighting again within them; the fades; a plate coming and going;
- an answer that is secret, nil or an error; an enemy player, an NPC and your own plate never;
- the city gate: each choice and three rules, by place, against the plates and bars asked for;
- **the key trap**: with the line on and Friendly players on Never, the Friends row isn't ticked;
- off: no event registered, UnitAffectingCombat never called.

Then the ones it touches: plateallyrow, platewithin, platetabsmatrix, followgametable, platesclearer, showrowmatrix, trp3support,
namesalonematrix, check.lua with no arguments; upgrade-check; Menu Lab for both clients and --menu-changed; rulewalk.

In game, ONE run on Forever, CineMode on, `platerange fighting` (built there, not in simprobe: it has the CineMode and plate setup;
ledger Tools/tests/fighting-friends.md):
- it starts by itself in the open world, and waits for a friendly player with a hostile target who reads true;
- logs their target, whether it's hostile, each UNIT_FLAGS of theirs, when it read true and false, the plate's alpha, and
  a player not fighting beside them; a group member if you're in a group (else said as not seen);
- shots: the page with the line open, one plate up;
- its cost: the line off and on in the same session (Steps.AB), then in a city with Open world picked: no plates asked for.

Retail: the same step, later, on its own. Until then the line is there on Retail too, marked untested in the ledger.

## At commit

Tools/features/requests.md and a ledger in Tools/tests; a What's new entry (ask first); translations wait for the release. The
old mock, Tools/cql-fighting-friends-mock.html, can go then (ask first). Draft the reply to rudy.

Size: medium, one session, one commit.
