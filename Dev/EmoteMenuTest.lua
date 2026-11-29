-- /cine debug emotemenu: Emote Vision's Emote rows on the game's unit
-- right-click menu go to other players only (a player, 2026-11-29: right-
-- clicking an escort NPC's nameplate in a dungeon showed a jumbled menu, no
-- background, every row on one spot). In instances the GUID is secret even
-- out of fights, so the "^Player-" check was skipped and NPCs got the rows;
-- a locked (forbidden) plate's menu now gets none either. One right-click
-- (step 2), the rest runs itself. Steps:
--   1 who     your target (a friendly NPC in a dungeon): its GUID, UnitIsPlayer,
--             UnitPlayerControlled logged; the menu's player check says no
--             (PASS/FAIL); yourself says "you" (PASS/FAIL)
--   2 plate   you right-click the NPC's nameplate: what the hook decided
--             (no Emote rows: PASS/FAIL), the menu's shot
-- Into CinematicDB.emoteMenuTestLog. Dev copy only.
local _, ns = ...

local function Clean(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

ns.TestKit.Define({
	name = "emotemenu",
	key = "emoteMenuTest",
	title = "Emote rows on NPC menus",
	about = "Emote Vision's right-click menu rows skip NPCs in dungeons (secret GUIDs) and locked plates; one right-click",
	needs = "in a dungeon, a friendly NPC targeted (an escort or any friendly NPC), its nameplate on screen",
	settings = { "emoteVision", "emoteVisionPlayerMenu" },
	context = function()
		return ("target %s, in instance %s, menu hook: %s"):format(tostring(Clean(UnitName("target"))),
			tostring(IsInInstance()), ns.EmotePlayerMenuDebug and ns.EmotePlayerMenuDebug() or "none")
	end,
	steps = {
		{ key = "who", title = "the menu's player check", handsOff = true, run = function(r)
			r:Set("emoteVision", true)
			r:Set("emoteVisionPlayerMenu", true)
			-- (Run 1, q8303: run in Duskwood with no target, so the dungeon
			-- case (secret GUID) never came up: it waits for it now.)
			-- (Not a follower or anyone in your group: the menu leaves them out
			-- before the GUID check, so they'd pass for the wrong reason.)
			local function Ready()
				return IsInInstance() and UnitExists("target") and not ns.Flag(UnitCanAttack("player", "target"))
					and not ns.Flag(UnitIsUnit("target", "player"))
					and not ns.Flag(UnitInParty("target")) and not ns.Flag(UnitInRaid("target"))
			end
			if not Ready() then
				r:WaitFor("In a dungeon, target a friendly NPC that isn't in your group (not a follower).",
					{ check = Ready })
			end
			r:Log(("in instance %s, target %s"):format(tostring(IsInInstance()), tostring(Clean(UnitName("target")))))
			r:Probe("UnitGUID(target)", UnitGUID, "target")
			r:Probe("UnitIsPlayer(target)", UnitIsPlayer, "target")
			r:Probe("UnitPlayerControlled(target)", UnitPlayerControlled, "target")
			r:Probe("UnitCanAttack(player,target)", UnitCanAttack, "player", "target")
			if not UnitExists("target") then
				r:Skip("no target: target the friendly NPC first")
				return
			end
			local who, why = ns.EmoteMenuPlayer({ unit = "target", which = "TARGET" })
			r:Verdict(who == nil, ("target: %s (%s)"):format(who and "Emote rows" or "no Emote rows", tostring(why)))
			local self, selfWhy = ns.EmoteMenuPlayer({ unit = "player", which = "SELF" })
			r:Verdict(self == nil and selfWhy == "you", "yourself: " .. tostring(selfWhy))
		end },
		{ key = "plate", title = "the plate's right-click menu", run = function(r)
			local before = ns.EmotePlayerMenuDebug()
			local manager = Menu and Menu.GetManager and Menu.GetManager()
			r:WaitFor("Right-click the friendly NPC's nameplate (not its target frame).", { check = function()
				return ns.EmotePlayerMenuDebug() ~= before or (manager and manager:GetOpenMenu() ~= nil)
			end })
			r:Sleep(0.5)
			local now = ns.EmotePlayerMenuDebug()
			r:Log("menu hook: " .. tostring(now) .. (now == before and " (hook not called for this menu)" or ""))
			r:Verdict(not tostring(now):find("added for", 1, true), "no Emote rows on the NPC's menu")
			r:Shot("the plate's menu")
		end },
	},
})
