# BlizzThreatPlates-Forever

Version read: 1.4.17.7 (_forever_; the latest on CurseForge, 2026-12-12), 2026-12-12 (code read); proven in game 2026-12-16 (q192f, a level 6 mage in Stormwind, one fight): target names, its three own bar styles, threat numbers, sleeping plates waking. Not proven: combo points (needs a druid or rogue), quest icons, guild name and hurt bar, the Legacy threat text

Not Threat Plates (`TidyPlates_ThreatPlates`, Support/ThreatPlates.lua): another addon, by another author. All Rights Reserved: name its frames, copy nothing.

## What it is
Threat and extras on the game's own nameplates ("BTP"). With its two Blizzard styles the game keeps drawing the plate; with its three own styles it draws the bar itself over a game plate it makes see-through.
- Target of Target: the name of who a unit targets, under the right end of its bar (TargetNames.lua).
- Threat numbers by the bar (ThreatPercentage.lua, ThreatDifferential.lua).
- Quest icon left of the bar (QuestMarkers.lua; in dungeons DungeonQuestDisplayTrial.lua).
- Own styles: Blizzard Gradient, AQ40 Enjoyer (`ATD`), M+ Enjoyer (`JUNDIES`) (NameplateStyles.lua:29): bar, name, health text, cast bar, auras (ATDStyle.lua, ATDCastbar.lua).
- Combo points on the target's plate (ComboPoints.lua).
- Friendly players shown as names only: guild name and a health bar when hurt (FriendlyGuild.lua, FriendlyInjured.lua).
- Elite marks, level, borders, raid mark place, colors, text sizes: on the game's unit frame or inside its own bar.

## How a player starts it
- Loaded, it works at once. A welcome window (`BTPThreatWelcome`) comes up at login until it's closed: `ForeverNameplatesSettings.threatWelcomeRevision` under 6 (Welcome.lua:6-19). It hides in fights and comes back after.
- `/btp` opens its settings, `/btpwelcome` the welcome window. Minimap button.
- Global table `ForeverNameplates`: its methods are reachable. Settings: `ForeverNameplatesSettings` (the account's `ForeverNameplatesDB` or the character's, as its profile says).

## Where each part sits
On the plate itself, beside `plate.UnitFrame`, so a fade of the unit frame misses them:
- Target of Target: `plate.btpTargetNameFront` (TargetNames.lua:219). Made the first time a unit on that plate has a target, then kept on that plate. Nothing of its own sets that frame's alpha, only its labels'.
- Own styles: `plate.UnitFrame.btpATDOverlay.anchor` (ATDStyle.lua, GetDecor): bar, name, texts, cast bar and auras are its children.
- Threat numbers: a frame per unit, moved to the plate it's on (ThreatPercentage.lua:165), TOOLTIP strata. Marked `btpThreatPriorityApplied`.
- Quest icon: a frame per unit, moved to the plate it's on (QuestMarkers.lua:141). Dungeon one: DungeonQuestDisplayTrial.lua:232.
- Combo points: one frame, moved to the target's plate (ComboPoints.lua:410). Sets its own alpha from its Opacity setting.
- Guild name and hurt bar: a root frame per plate (FriendlyGuild.lua:61, FriendlyInjured.lua:108).
- Friendly NPC names: text made straight on the plate (FriendlyNameplateDisplay.lua:385). Off in 1.4.17.7, says its changelog.
On the unit frame or inside the bar (a unit frame fade takes them): elite marks, raid mark, borders, level.

## Calls that see each part
Its own methods, called as `addon:Method(...)`, so a hooksecurefunc on `ForeverNameplates` sees them:
- `ApplyNameplatePresentationScale(region, unit)`: the Target of Target frame, the own-style bar, combo points. About 10 times a second per plate with a target (TargetNames.lua's update).
- `ApplyNameplatePresentationAlpha(region, unit)`: the own-style bar, guild root, hurt bar root, NPC name, and the Target of Target labels (children of their frame: not to be faded twice).
- `ApplyThreatDisplayPriority(frame)`: the threat numbers' frame, as it's made or moved.
- `SetQuestObjectiveIcon(texture, state)`: the quest icons, the part being the texture's parent.

## What each part needs before it shows
- Target of Target: on by default for enemies and friendly players (Core.lua:52); a plate whose unit has a target. Not on a friendly plate the game shows as a name only.
- Threat numbers: an enemy in a fight. Percentage mode by default; Always Show (Solo) on.
- Quest icon: a quest mob.
- Own styles: picked in its settings (`appearance.customStyle`).
- Guild name, hurt bar: friendly players shown as names only. In CineMode we hold `nameplateShowOnlyNameForFriendlyPlayerUnits` at 0 when a row wants their plates, so they can't show then.
- Combo points: a druid or rogue with points and a target.

## How we follow them
Support/BlizzThreatPlates.lua meets each part once, in the calls above, then follows its `SetParent`. All go with the bar's fade, not the name's. Checked offline (Tools/offline/blizzthreatplates.lua, Tools/offline/blizzthreatplateskit.lua) and in game (`/cine debug btpsupport`, ledger Tools/tests/blizzthreatplates.md).

## Set up for a test
- by code: `ForeverNameplatesSettings.threatWelcomeRevision = 6` keeps the welcome window away (from the next login; hide `BTPThreatWelcome` now).
- by code: `ForeverNameplates:SetFriendlyTargetNamesEnabled(true)`, `:SetTargetNamesEnabled(true)`; not in a fight.
- by code: `ForeverNameplates:SetNameplateStyle("GRADIENT" | "ATD" | "JUNDIES" | a game style's number)`; not in a fight. Read `appearance.customStyle` first, put it back after.
- by hand: stand in a busy city. Players with a target are what the Target of Target needs; a target of yours on yourself won't do.
- by hand: a fight for the threat numbers; a quest mob for the quest icon.

## Surprises
- It sets `plate.UnitFrame`'s alpha itself only with its Tagged or Other players fade on (both off to start, NameplatePresentation.lua:515).
- It keeps the game's nameplate look settings (not which plates show) and puts them back at logout (NativeSettings.lua:5). A change by anyone else while it runs is taken as the player's own: with `nameplateShowOnlyNameForFriendlyPlayerUnits` picked in its settings, CineMode's held 0 goes into its saved choice until ours goes back (NativeSettings.lua:162).
- Its own styles set the game's bar and name text to alpha 0 (ATDStyle.lua, SuppressNativeVisuals), so the game's name can't stand in for theirs.
- A ForeverNameplates plate's `namePlateUnitToken` read nil in our wait (q0863, 40 plates, 0 players): take a plate's unit from `plate.UnitFrame.unit` too (Steps.UnitOf). With CineMode off it draws a target name under friendly players' full bars (q9138: 34 of 37 players).
