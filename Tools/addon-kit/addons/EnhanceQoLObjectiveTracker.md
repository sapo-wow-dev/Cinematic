# Enhance QoL: Objective Tracker (EnhanceQoLObjectiveTracker)

Read in 13.31.0 (Forever), 2026-12-21. Proven in game: eqoltracker runs qa746 and q95c3 (13/0 each), addon kit
qbc2c (rows and frames covered).

## What it is
A part of EnhanceQoL, loaded on demand by it (EnhanceQoL_Camelot.lua:7419).
Its own objective tracker, per category (quests, campaign, scenario...).

## How a player starts it
EnhanceQoL's options, Objective Tracker: "Default for all categories"
(Blizzard by default; Enhance QoL; Hidden), each category able to override
(Settings.lua:13-49). Takes a reload. Saved in `_G.EnhanceQoL.db`:
`objectiveTrackerGlobalMode` and `objectiveTracker<Category>` ("inherit").

## Frames
- `EQOLObjectiveTrackerPanel` (Tracker.lua:704): the tracker. `.scroll`'s
  scroll child is a container built as the game's (`.modules`, each with
  `usedBlocks[template][questID]`, `Header`, `ContentsFrame`); `.backdrop`,
  `.scrollbar`, a capped category's `.categoryBar`.
- Views are named `EQOL` .. the game module's name (Tracker.lua:810).
- `EQOLTrackerHeaderPopup` (a menu), `EQOLTrackerQuestDetails` (a window),
  `EQOLTrackerQuestAction` (invisible secure key button): left alone.
- With `eqolOnly` the game's modules move to a hidden container
  (Tracker.lua:750): `ObjectiveTrackerFrame` is empty.

## For a test
Ready recipe in Dev/EnhanceQoLTrackerSupportTest.lua: global mode
`eqolOnly`, sorted again by `addon.ObjectiveTracker.Apply()` (no reload; not
yet proven, qa746 used a reload), up to three quests tracked (the game's watch list).
