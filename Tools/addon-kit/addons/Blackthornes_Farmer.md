# Blackthornes_Farmer

Version read: v1.64.5 (forever), 2026-12-28

## What it is
A farming helper: search a material, see the mobs, zones and levels for it:
- lights ("sparkles" or a beacon) over the herb, ore, chest or quest object you face (UI/NodeSparkle.lua)
- loot beacons over a body you can loot, off to start with (UI/NodeSparkle.lua)
- your kill count and quest count beside mobs' nameplates (UI/KillPlates.lua, UI/QuestMobs.lua): frames of its own on UIParent, anchored to the plate, so a plate fading doesn't take them (seen in qd876's CineMode shot: "0/20" beside each name)
- windows that stay up as you play, a row each (the author, 2026-12-28): Kills & Loot (BlackthornesFarmerTracker), Goals, Grind to 60's small window (LevelUpMini), the gather route (RouteWindow), the goal arrow with its travel steps (Arrow, TravelCard), XP bar, loot feed, Farm HUD
- a window folds into a round button (UI/FoldWindow.lua): unnamed, FoldWindow.rounds["Blackthornes_Farmer:<key>"].button, made again when its look changes
- windows you open, short notices, the lights, the trash can: left alone (Tools/offline/addon-frames/BlackthornesFarmer.txt)

## How a player starts it
Works from the first login. `/farm` opens its window; its saved table is BlackthornesFarmerDB (Core/Init.lua:569).

## What each part needs before it shows
- lights over nodes: nodeSparkle, on to start with (Core/Init.lua:454). It turns on SoftTargetInteract, SoftTargetNameplateInteract, the interact range (15) and arc (2) and the interact icons, out of fights (NodeSparkle.lua, NodeSparkle.CVARS), and puts them back at logout
- an interact plate on a body: only with loot beacons (lootBeacon) or corpse sparkles (nodeSparkleCorpses) on (NodeSparkle:FitPlateToTarget)

## Set up for a test
- by code: SlashCmdList.BLACKTHORNESFARMER("sparkle on") and ("lootbeacon on") (worked in qd876; a killed mob's plate came up as the interact pick)
- by hand: type /farm sparkle on, then /farm lootbeacon on
- its whole table is public: `_G.BlackthornesFarmer` (Goals, GoalsUI, TrackerUI, LevelUp, Arrow, GatherRoute, XPBarUI, FarmHUD, LootFeed, FoldWindow, KillPlates, QuestMobs, NodeSparkle), its settings in BlackthornesFarmerDB
- all eight windows by code: the ready recipe in Dev/BlackthornesFarmerSupportTest.lua. Goals:Set(item, n); LevelUp:SetMini(true); XPBarUI:SetOn(true); FarmHUD:SetOn(true, true); LootFeed:SetMoving(true) keeps a sample line up; the arrow needs a goal with a known place, or Arrow:Grind(camp); the route's window needs GatherRoute.page and .run
- Arrow:SetOn(false) as the player marks arrowTurnedOff and forgets arrowFollow; SetOn(false, true) doesn't mark it
- put its settings back while it's loaded, before the reload that turns it off: afterwards its saved table isn't there

## Surprises
- It makes every part of the interact plate see-through except a creature's name, and puts back the alpha it read before (NodeSparkle:VeilIcon). Read while we hold the part at 0, it puts back 0: a living mob with a name and no bar (Support/BlackthornesFarmer.lua). It lets go as a fight starts, and hides nothing in one.
- Quest Vision's object glow holds the same interact settings at other values (range 20, arc 1): each can write over the other (from both codes, not seen in game).
- 3D faces (PlayerModel, UI/MobFaces.lua MobFaces:Model) in the small Grind to 60 window and the Zone Board: a model doesn't take its window's alpha, so the small window's is followed by ns.FollowModelAlpha (seen left on screen in qe48b).
- Kills & Loot and Goals fade themselves in, and the loot feed goes back to full alpha with each new line (hookAlpha rows).
- Any interact setting found lower than it set (arc 1 under its 2, with Quest Vision's glow playing) is noted at logout as the player's choice (nodeSparkleCVarsLeft). Picking its lights on Addon Conflicts runs NodeSparkle:SettingsLoaded, then its own box's SetEnabled if some were noted.
- A SoftTargetInteract found lower than it set, at a login or reload, is taken as the player's choice and never set again (nodeSparkleCVarsLeft): a test puts it back before any reload.
