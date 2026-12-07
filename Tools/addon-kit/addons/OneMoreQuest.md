# OneMoreQuest

Version read: 0.21.0 (_forever_ only, interface 16001, needs QuestieDB), 2026-12-07.
Proven in game (Forever, runs q4ad9, q9b3b, q865f, q98ed; Dev/OneMoreQuestSupportTest.lua):
- its tracker fades with the Quest tracker row and comes back at its own
  `trackerOpacity` (0.5 read back), the game's tracker stays hidden (q98ed);
- the addon kit: every frame of its on screen covered, its post-hooks on
  GetQuestReward / TakeTaxiNode / ToggleQuestLog / UpdateUIPanelPositions
  declared (q4ad9);
- Show just that quest: only that quest's rows stay; its bands fade with the
  others and come back at full after CineMode (q98ed);
- Quest marks on nameplates: theirs / ours / both each work (q98ed);
- its quest lines in the tooltip go with the Quest lines row unticked (q98ed).
Not proven: its item buttons (no tracked quest had an item).

## What it is
A quest helper for WoW Forever built on QuestieDB (README.md).
- Tracker (`OneMoreQuestTracker`): tracked quests grouped by zone, a filter
  band on hover, quest item buttons beside it. Hides the game's tracker.
- Quest window (`OneMoreQuestLog`) docked beside the world map: My quests /
  Available / Dungeons tabs, quest pages, its settings (cog), Chronicle.
- Map marks on the world map ("!", "?", areas); the game's quest pins hidden.
- Minimap marks, and its own copy of the player arrow drawn over them
  (Map/MinimapPins.lua:2047-2054).
- Nameplate lines/icons: what your quests want of a mob (UI/Nameplates.lua:144).
- Tooltip lines on creatures and items; the game's own quest lines dropped
  where it has its own (UI/UnitTooltip.lua:303-321).
- Gamepad mode (only with the game's gamepad UI on: Gamepad/Gamepad.lua:42-46).
- Auto accept / turn-in (off by default, Core/Core.lua:95-96).

## How a player starts it
No installer: everything is on at first login. `/omq` toggles the tracker,
`/omq log` the window, `/omq settings` its settings (Core/Core.lua:947-1018).
About 5 s after login, with Questie also loaded, a popup asks to turn Questie
off (Integrations/Questie.lua:29-60; flag `hasAnsweredQuestie`; Escape asks
again next login). Same for MapUtils / OpenMap (`hasAnsweredMapUtils`,
`hasAnsweredOpenMap`).

## What each part needs before it shows
- Tracker: `isShown` and at least one TRACKED (watched) quest, or another
  addon's section; `trackerInCombat` / `trackerInDungeons` not "hide"
  (Tracker/TrackerFrame.lua:2377). Hidden with nothing tracked.
- Item buttons: a tracked quest with a usable item; made lazily, placed
  beside the tracker (not anchored to it), out of combat only
  (Tracker/ItemButtons.lua:90-129).
- Resize frame: only after clicking the band's resize button (:1673).
- Nameplate lines: a mob a quest in your log wants; `shouldShowNameplateIcons`.
- Minimap marks: `shouldShowMapPins` and `shouldShowMinimapPins` (MinimapPins.lua:825).
- Gamepad pointer/strip on the tracker: gamepad UI on, d-pad up while the
  game's tracker is hidden, out of combat (GamepadTracker.lua:208-264).

## Set up for a test
- by code: settings are `OneMoreQuestDB.*` (account-wide, live: the same
  table as its `ns.settings`, Core/Core.lua:729). No public apply: a change
  shows at its next redraw (quest log / zone / bag events, Core.lua:182-196).
- by code: `hasAnsweredQuestie/MapUtils/OpenMap = true` -> no popups.
- by code: a tracked quest: `C_QuestLog.AddQuestWatch(id)` of a quest in the
  log (its QUEST_WATCH_LIST_CHANGED redraws the tracker).
- by code: `SlashCmdList.ONEMOREQUEST("log")` toggles its window;
  `OneMoreQuestAPI.GetInterface(1)` (dot calls only) has OpenQuest(id),
  ShowQuestOnMap(id), GetCreatureWants(npcId), GetTrackedQuests(), On(event).
- by hand: having any quest in the log (none: pick one up).
- out of reach: its private `ns` (Tracker.refresh, SettingsPage.apply).

## Surprises
- Caches its own Show/Hide/SetAlpha/SetPoint per region ("remembered",
  UI/Widgets.lua:649-679): it won't set a value again that it thinks it set.
  The tracker frame itself isn't remembered; its rows are.
- Tracker alpha = `trackerOpacity` (0.2-1), written only when the setting
  changes (TrackerFrame.lua:2313-2317) and on its first refresh.
- Game tracker: Hide + an OnShow hook; skipped in a fight when protected
  (Tracker/BlizzardTracker.lua:8-36).
- Minimap quest blobs set to alpha 0 and never put back till /reload
  (MinimapPins.lua:407-424).
- Soft bands behind each quest/zone: 3 textures each on the scroll child
  itself, not on a row (TrackerFrame.lua:1122-1145); their look is set by
  color alpha only, never SetAlpha. Read back through GetAlpha after we
  faded them, they came out short of full (q865f, why not known): set
  them, don't read them back. CVars: questPOI (MapPins.lua:325/334),
  questLogOpen (MapDock.lua:509); it moves/resizes WorldMapFrame (MapDock.lua).
- Focus moves by itself: a quest just taken gets focus, the nearest after a
  hand-in (Quests/Focus.lua:130,159).
