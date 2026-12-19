# ForeverDungeonJournal

Version read: 3.0.13 (WoW Forever), 2026-12-19. Title "DungeonJournal", by Exehn.

## What it is
A boss, loot and quest journal for Classic dungeons. On screen during play:
- Quest tracker windows, one per tracked dungeon: ForeverDungeonJournalQuestTracker, ...2, ...3 (Systems/QuestText.lua:2672). Both up and unfaded in CineMode before support (proven q4335).
- Run tracker: ForeverDungeonJournalRunTracker (Systems/RunLogUI.lua:3242), with secure target buttons on UIParent over its portraits (ForeverDungeonJournalBossTarget%d, RareTarget%d, :4165-4290).
- Waypoint arrow: ForeverDungeonJournalArrow (Systems/MapMarkers.lua:7764), sets its own alpha (0 inside its target, :7095).
- Journal, maps, menus, popups and toasts: opened by the player or shown to be read.

## How a player starts it
No installer. /dj, its minimap button. "Track" on a dungeon's quest page tracks it.

## What each part needs before it shows
- Quest tracker window: a tracked dungeon (made on first need, :2670).
- Run tracker: a dungeon run, or FDJ.testRun (RunLogUI.lua:2727, :4303).
- Arrow: a waypoint; SetWaypointArrow does nothing without FDJ.ARROW_MANUAL (MapMarkers.lua:8256).

## Set up for a test
- by code: global ForeverDungeonJournal_NS (Core/Bootstrap.lua:7): ToggleQuestTracking(name); testRun = {...} + UpdateRunTracker(); ARROW_MANUAL = true + SetWaypointArrow({ mapID, x, y }) (x, y 0 to 1).
- by hand: nothing.
- out of reach: its local tables (tracker windows are by global name).

## Proven (Forever, 3.0.13, 2026-12-19)
- Addon kit q1146: every row hides, stays hidden and comes back; 45 frames covered, 0 NOT COVERED.
- djsupport q3766: all four frames hidden in CineMode; the 5 click buttons stand in for the run tracker.

## Surprises
Tracked dungeons are kept per character (ForeverDungeonJournalCharacterDB.trackedDungeons).
