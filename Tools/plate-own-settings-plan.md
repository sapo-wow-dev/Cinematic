# Defaults that follow the player's own nameplate and name settings

Status: built 2026-12-13 on branch feature/plates-follow-game, reworked the same day (below), offline tests pass, merged into main (dba49147), run in game once on Forever 2026-12-14 (step follow, 38 pass; retail not run). The table that
counts is Plates/FollowGame.lua (checked by Tools/offline/followgametable.lua); the tables below are the plan's, kept as
they were. Fix card: Tools/audits/2026-12-13-follow-game-settings.md. The plan: Asked by the user: "some users dont even use nameplates and then our addon just
turns it on for them". Earlier ask of the same kind: Papyrus, 2026-12-11 ("if allied NPC plates are on, use those").

**Built in the end (the user, 2026-12-13), where it differs from the plan below:** no row is "yours" or "following". A
box "Respect Blizzard setting" on the Enemy tab, the Friendly tab and the Names page, with what the game's options have
beside it, live. Ticked: the game's option says whether the tab's rows can show at all, the rows when. Unticked: the
rows alone. The tab is never disabled: rows held back are dimmed, their ticks still there. Your target goes by the side
it's on, with no box of its own. The game's nameplate keys, in CineMode, turn the player's own setting over while the
box is ticked (review point 12 no longer holds). New players: ticked; everyone from before: unticked.

## What happens today (proved offline, real plate code)

Scratch checks: Tools/offline/_scratch/owndefaults.lua (every built-in profile, 4 player setups, solo / grouped) and
ownnames.lua, both clients. Simulated, not seen in game. WoW Forever ships with every nameplate kind off
(Tools/engine/api/forever-cvars.txt: nameplateShowEnemies, ...FriendlyPlayers, ...FriendlyNpcs, minions, minor: 0).
Retail's shipped values: not on disk, not known.

A player with every nameplate off in the game gets:

| # | Where it comes from | What they see |
|---|---------------------|---------------|
| 1 | Default rows over the CineMode hold (FORCED_PLATE_CVARS) | Target, enemies in ~30 yd: bars, all through CineMode. Every hostile and neutral mob: bars in fights. Enemy players: out of fights (in fights for Cinema, Shoulder Cam) |
| 2 | Group members row (Always) holds FRIEND_PLAYER_CVARS out of CineMode too (FriendPlayersHere) | In a group, CineMode OFF: every friendly player's bar, strangers too. Not with Cinema or Shoulder Cam (row off there) |
| 3 | EnsurePlateRows, as the Nameplates page is switched on by hand | All their game settings written on: every kind's bars, CineMode OFF too, till logout, and again at each login |
| 4 | ns.plates.ENEMY_CVARS in dungeons and raids (2026-12-12) | As 1, in dungeons |
| 5 | Service NPCs, Group members, Recent allies name rows (Always) | Titles and names even with all the game's name options off |
| 6 | FRIEND_BODY_CVARS | "Only names on friendly players" ticked in the game: group members get whole bars in CineMode |
| 7 | CineMode switched off in the middle of a fight: the hold can't be let go till it ends | Every held plate whole, vendors' too, till the fight ends |

Seen in five setups of seven: the defaults (welcome), Balanced, Cinema, Shoulder Cam, Auto-Hide UI. Subtle and Blank
Slate have both pages off.

## The rule

**A row you haven't changed follows your game settings. A row you change is yours.**

- Following: the row may show a unit only where the game itself would (the kind's option on, and "Always show
  nameplates" off = fights only). CineMode can still hide more. It never adds.
- Yours: as today, whatever the game says. Any tick, dropdown or rule edited on a row makes it yours; the row's and the
  page's reset make it follow again.
- Worked out live from the player's own values, not copied once at install. Reasons: six profiles, resets, shared
  codes and the welcome window all write rows, and a copy would be lost or wrong at each; a player who turns
  nameplates on later gets them in CineMode at once.
- The hold stays: plates are still kept on, faded to nothing, as other features need (USER RULE, no-game-head-names).
- Off never needs a guess about intent: "never touched" and "switched off" players both have no plates today.

Not a mirrored game setting (no-mirror rule): nothing of the game's is switched, ours reads it.

## Every game setting and what it means for us

Own = the player's value: what we kept from before our first write (db.cvarsBefore) while ours still stands
(chardb.cvarsOurs), else savedCVars while held, else the game's. Not OwnValue alone: after one ticked row it reads our
own 1 (proved, Tools/offline/_scratch/ownleave.lua). F = Forever's shipped value.

### Which nameplates show

| Game setting (F) | Off | On |
|---|---|---|
| Always show nameplates, nameplateShowAll (1) | Following rows show in fights (and their Calm Timer) only | Rows as they are |
| Enemy units, nameplateShowEnemies (0) | No Enemies in ~30 yd, Enemy players, Hostile, Neutral, their Minor and Minions; no enemy target | Rows as they are: near ones, your target, fights |
| nameplateShowEnemyPlayers (retail name; absent on F) | Enemy players row off | As is |
| Enemy minions / pets / guardians / totems (0) | Enemy Minions row off with all four off | As is with any on (OwnKindShown asks for all four: not reused as is) |
| Minor enemies, nameplateShowEnemyMinus (0) | Both Minor rows off | As is |
| Friendly players, nameplateShowFriendlyPlayers (0) | No Group members or Friendly players; no friendly player target; nothing held on out of CineMode | Group members as now; strangers hidden in CineMode (decision 2) |
| Friendly player minions / pets / guardians / totems (0) | Friendly, group minions rows off | As is |
| Only names on friendly players, ...OnlyNameForFriendlyPlayerUnits (0) | Whole plates | Group members' plate is the name alone: FRIEND_BODY not held for a following row |
| Friendly NPCs, nameplateShowFriendlyNpcs (0) | No friendly NPC plates, no friendly NPC target | Hidden in CineMode as now (decision 2) |
| In dungeons and raids | The same own values; friendly plates there only ever get switched off (LOCKED_PLATE_SETS), unchanged | |

### Names over heads

| Game setting (F) | Off | On |
|---|---|---|
| NPC names: None | Service NPCs titles off, every NPC names row off | |
| NPC names: Quest / + Hostile | Service NPCs titles off (the game shows no vendors then) | |
| NPC names: + Interactive (F) / All | | Titles as now |
| Friendly player names (1) | Group members', Recent allies' names off | As now |
| Friendly minion names (1) | Group minions' names off | As now |
| Enemy player (1), enemy minion names | Their rows off | As now |
| Guild names (1) | Guild line off | As now |
| Target's name, UnitNameFocused (1) | Target names row off | As now |
| My name (0), critters (0) | Hidden anyway | Hidden in CineMode, as now |

**In fights, a held back enemy needs its name.** Plates stay on (faded), and a unit with a plate gets no name over its
head from the game, faded or not. Today the bar covers for it. So where a row is held back, the unit's name shows on
its plate in fights if the player's own name option for it is on (hostile, enemy player, target: all on as Forever
ships). Without this, a player with no nameplates would fight mobs with neither bar nor name.

On means little for names otherwise: the game ships most of them on, so CineMode keeps hiding them as it does.

### Read by nobody, left alone

nameplateStyle, Size, colors, auras, cast bar, info, threat, stacking, simplified, realm name, offscreen, distances,
overlap and insets, alphas: looks, the player's own unless a Style page changes them. nameplateShowSelf: the personal
resource display, its own rows. nameplateMinScale / MaxScale: held at one size in CineMode on Forever while names are
styled; unchanged.

### Kinds of player

| Player | Today | After |
|---|---|---|
| No nameplates (Forever as shipped) | Bars on target, near mobs, every fight; a crowd of bars when grouped | No bars. Enemies' names in fights, as plain WoW shows them; other names and titles as the Names page says |
| Enemy only | Near mobs, target, fights; friendly bars when grouped | Same enemies, no friendly bars |
| Enemy, fights only | Target and near mobs out of fights too | Fights only |
| Everything on | CineMode calms it | The same as today |
| A nameplate addon (Plater, Platynator, ElvUI, Threat Plates) | By its settings | The same: those have the game's options on |

## Not held back

- Visions: Quest mobs, Duel, Heal, Emote Vision. Their switch is the choice. (Duel Vision's own setting starts on; the
  welcome window lists it with the Visions, all off to start. A setup with Visions loaded and never asked still gets
  duelists' bars.)
- Your mouseover rows (off to start, so only ever on by choice).
- The Raid marker row: it gives back the marker the game draws without a plate.

## What changes in code

| Part | Change |
|---|---|
| Core.lua, Profiles.lua | followGamePlates, followGameNames = true in DEFAULTS; plateRowsYours, nameRowsYours in PROFILE_TABLES (a table in DEFAULTS would be shared by every profile and never save), cleared by Reset page. A profile part that writes a row (ApplyPart: pure-plates, fewer-group-plates) clears its mark |
| Effects.lua | One kept table, own shown per kind (out of fights, in fights), made again on CVAR_UPDATE for nameplateShow* / UnitName* and as a hold or profile changes, clearing the pass's and FriendWants' kept answers (10 s) with it. KeptHere, ShownInFights, InUnitRow, TargetKeptUp, the near fade and NameKeptHere ask it for following rows. OwnKindShown stays for tabs |
| Effects.lua | FriendWants, FriendPlayersHere, FriendPlayersOpenWorld, TickedPlateRows, RowsStillWant: a following row asks for nothing the player has off. An addon's own switch-off (AddonSupport, Plater: `only`) still put back |
| Effects.lua clicks | A side with every row held back stays unclickable in fights: see review 1 |
| Options.lua | Each page's "Follow my game settings" box; a held back row's ticks dimmed, its tooltip says why; a click makes it yours |
| Migrations.lua, Share.lua | Everyone from before: false everywhere namesAlone went (live, saved, reset points, backups, deleted, old codes), written always, not just in some setups, plus an account mark: a built-in they never used has nothing saved, so picking one would turn following on. With the mark, Load and Reset leave it off till they tick it. Share.lua's defaultsSince goes up |
| tools | upgrade-declared, cvars-owned, menu baselines, What's new |

Performance: the table is read, not worked out, each pass: no CVar reads per plate, no garbage. Groups out of CineMode
get cheaper (no friendly plates held on: the costliest plates in a city).

## Review of this plan against the code

Two reads: mine, then a second one told to break it. Each line is a problem and what the build does about it.

1. **Invisible plates would take clicks in fights.** clickWatcher makes every plate clickable as a fight starts. Today
   they show then; held back they'd be invisible and catch clicks near mobs. A side with every row held back stays
   unclickable into the fight. Needs one game check that the insets set before a fight hold through it.
2. **No bar and no name in fights.** See the names table: the name takes the bar's place.
3. **Our own writes would open the gate.** EnsurePlateRows and the login rewrite put the game's settings to 1.
   Following rows don't write at all, and own is read from before our writes. SyncNameRow writes 0 as a names row is
   emptied, which other rows would follow: the same answer covers it.
4. **CineMode leaving in a fight.** Held plates come up whole (row 7 above). Held back must last as long as the hold
   does, as ns.plates.AloneNow does for names. This fixes today's bug too, for following rows.
5. **Held back means "adds nothing", never "pushes down".** TargetHeldDown hides your target's plate when its row isn't
   wanted: a held back target row would hide a Hostile NPCs row that's yours, as you target one.
6. **A unit the game won't name a kind for** (hidden values in fights) goes by the shared fade, 1 in fights. Held back
   when every kind on either side is.
7. **Marks over invisible plates.** The target arrow ignores its plate's fade, and Range Vision's plate looks hang on
   your target's plate. The arrow goes with a held back plate; Range Vision stays (its own switch). Cinema's arrow is
   Always, so it changes for a new player with no nameplates.
8. **Calm Timer.** OwnKindShown goes by the fight alone: a fights-only player's plates would drop the moment it ends.
   The in-fight answer lasts through FightLingering.
9. **One enemy switch.** Forever has one setting for all enemies. A Hostile NPCs row made yours writes it on, so out of
   CineMode enemy players show too, as today. In CineMode they stay apart (own is from before our write).
10. **Gamepad.** Soft targeting gives its pick a plate with the kind off (SoftTargetNameplateEnemy ships on). Held back
    lets the softenemy unit through, as the game does.
11. **The dungeon fix of 2026-12-12** was made for this very setup (enemies off, nothing in a dungeon). New players
    would see no bars there again, the same as outside. Existing players keep the fix.
12. **The nameplate keys** (V) leave the player's own value alone in CineMode (2026-12-12), so they don't flip following
    rows there either. Out of CineMode they do, and CineMode follows.

## Tests

Offline: the two scratch checks become plateownmatrix.lua: profile x own settings x solo/group x world/dungeon x
CineMode x fight x following/yours, with today's code as the base (a following = false cell must not move), plus the
saved-settings part as namesalonematrix.lua has. One game run on the kit: own all off, enemies only, fights only, each
in CineMode and out; a fight for the clicks and names; own values back after.

Size: big. After the uncommitted names-without-nameplates work is in (same functions).

## The user's calls

1. The player with no nameplates: your target's bar too, or nothing (recommended: nothing, just its name in fights).
2. Friendly players or NPCs the player has on: hidden in CineMode as now (recommended), or kept up.
3. Players from before: left as they are with the box off (recommended, the standing rule), or told about it once.
4. Where "Follow my game settings" goes (recommended: top of the Nameplates and the Names page, under Enable Page).

## Not known

- Retail's shipped values, and whether its enemy player setting exists apart.
- Whether unclickable insets set just before a fight hold through it.
- A /reload in a fight with rows held back: not traced.
- Whether "only in fights" is the game's per unit or per player.
- How many players have nameplates off: nothing measures it.
