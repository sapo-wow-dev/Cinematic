-- A Discovered card that can't show at once, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-discover-wait-line.md):
--   python -I Tools/offline/run.py Tools/offline/discoverwaitmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/discoverwaitmatrix.lua forever --base <ref>
-- A subzone new to you is discovered, by the game's "Discovered:" line or by
-- its name showing (the game's count says not discovered yet: Discovered's
-- card at once, its line 0.3 s on). Its card shows at once (free), waits
-- behind a bigger card (Level up's), is held through a fight (In a fight:
-- Wait till after), shows in the fight (In a fight: Show), or waits for
-- another addon's title. The Zone card on or off.
-- Each cell, 1 s on: the game's yellow line on its frame or gone, the game's
-- subzone text shown or hidden, the Zone card played or not, the place kept
-- as "shown" (a repeat line goes) or kept with no card (true); then, once
-- what held it is over, what came of the Discovered card.
-- The rule (the user, 2026-12-11, audit finding 2): a card only waiting
-- leaves the game's line and zone text, and the place isn't kept as shown;
-- held through a fight, they go now and the card plays after the fight
-- (dropped if the fight runs over 5 min).

local client = arg and arg[1] or "forever"
local now = 100
local timers = {}
local lines = {}
local zone, subzone = "Elwynn Forest", ""
local fight = false

local function Install(wow)
	-- luacheck: push ignore 111 112 113 121 122 212
	GetTime = function() return now end
	FadingFrame_Show = false -- (the frames' OnShow instead)
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
	UnitIsDeadOrGhost = function() return false end
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
	ERR_ZONE_EXPLORED = "Discovered: %s"
	ERR_ZONE_EXPLORED_XP = "Discovered %s: %d experience gained"
	GetRealZoneText = function() return zone end
	GetSubZoneText = function() return subzone end
	IsInInstance = function() return false, "none" end
	GetInstanceInfo = function() return zone, "none", 0, "", 0, 0, false, 0 end
	C_Map = { GetBestMapForUnit = function() return 49 end }
	C_MapExplorationInfo = { GetExploredMapTextures = function() return { 1, 2, 3 } end }
	-- (Hooks run, as in the game: the stand-in's never do.)
	hooksecurefunc = function(target, name, post)
		if type(target) == "string" then target, name, post = _G, target, name end
		local old = target[name]
		rawset(target, name, function(...)
			local a, b, c, d = old(...)
			post(...)
			return a, b, c, d
		end)
	end
	local errors = CreateFrame("Frame", "UIErrorsFrame", UIParent)
	errors.lines = {}
	rawset(errors, "AddMessage", function(self, text) self.lines[#self.lines + 1] = text end)
	rawset(errors, "Clear", function(self) self.lines = {} end)
	for _, name in ipairs({ "ZoneTextFrame", "SubZoneTextFrame" }) do wow.CreateFrame("Frame", name, UIParent) end
	for _, name in ipairs({ "ZoneTextString", "PVPInfoTextString", "PVPArenaTextString", "SubZoneTextString" }) do
		local line = UIParent:CreateFontString()
		line._alpha = 1
		rawset(line, "SetAlpha", function(self, alpha) self._alpha = alpha end)
		_G[name] = line
		lines[name] = line
	end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
local errors = _G.UIErrorsFrame
db.enabled, db.cards, db.storyZoneSubzones = true, true, true
db.cardDiscoverOn, db.cardNewZoneOn, db.cardLevelUpOn = true, false, true
db.storyZoneNotFlying, db.storyZoneGap = true, 0
db.cardFight_zone = "show" -- (the Zone card's own fight row kept out of this)
ns.OnTaxi = function() return false end
ns.PlayCardCueSound = function() end
local explored -- (the game's count for the place: nil says nothing)
ns.PlaceExplored = function() return explored end
local addonTitle = false
ns.AddCardWait(function(id)
	if addonTitle and (id == "discover" or id == "newZone") then return "another addon's title is up" end
end)

local zoneFired, discoverCard = false, nil
local Fire = ns.Cards.Fire
ns.Cards.Fire = function(id, card, ...)
	if id == "zone" or id == "subzone" then zoneFired = true end
	if id == "discover" and not card.forced then discoverCard = card end
	return Fire(id, card, ...)
end

local function Advance(seconds)
	local stop = now + seconds
	while now < stop - 1e-9 do
		now = math.min(stop, now + 0.1)
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now + 1e-9 then
				due[#due + 1] = timers[i]
				table.remove(timers, i)
			end
		end
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, timer in ipairs(due) do pcall(timer.fn) end
		-- (The cards play out, as their frames' OnUpdate does in the game.)
		for _, slot in pairs(ns.Cards.Spots()) do
			local update = slot.frame and slot.frame._scripts and slot.frame._scripts.OnUpdate
			if update then pcall(update, slot.frame, 0.1) end
		end
	end
end
local function Line(place)
	errors:AddMessage("Discovered: " .. place, 1, 1, 0)
	wow.Fire("UI_INFO_MESSAGE", 372, "Discovered: " .. place)
end

local n = 0
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "discover-wait",
	fixed = { client = client },
	dims = {
		{ "state", { "free", "behind", "fightwait", "fightshow", "addonwait" } },
		{ "via", { "line", "shown" } },
		{ "zoneCard", { "on", "off" } },
	},
	cell = function(c)
		n = n + 1
		fight, addonTitle = false, false
		for _, id in ipairs({ "discover", "newZone", "zone", "subzone", "levelUp" }) do pcall(ns.Cards.Cut, id) end
		wow.Fire("PLAYER_REGEN_ENABLED")
		Advance(60)
		db.storyZoneCard = c.zoneCard == "on"
		db.cardFight_discover = c.state == "fightwait" and "wait" or "show"
		local area = "Vale " .. n
		local place = "Hollow " .. n
		zone, subzone = area, place
		ns.chardb.cardSeen = { zones = { [area] = true }, instances = {}, found = {}, places = {} }
		explored = nil
		errors.lines = {}
		for _, line in pairs(lines) do line._alpha = 1 end
		zoneFired, discoverCard = false, nil
		if c.state == "behind" then ns.Cards.Fire("levelUp", { name = "Level 10", sub = "" }, true) end
		if c.state == "fightwait" or c.state == "fightshow" then fight = true end
		if c.state == "addonwait" then addonTitle = true end
		Advance(0.2)
		if c.via == "line" then
			Line(place)
		else
			-- (Its name shows; the game's count says not discovered: its card
			-- at once, the game's line 0.3 s on.)
			explored = false
			lines.ZoneTextString:SetText(area)
			lines.SubZoneTextString:SetText(place)
			lines.PVPInfoTextString:SetText("")
			local frame = _G.SubZoneTextFrame
			frame:Show()
			local script = frame:GetScript("OnShow")
			if script then script(frame) end
			Advance(0.3)
			Line(place)
		end
		Advance(1)
		local kept = ns.chardb.cardSeen.found[place]
		local out = ("card=%s line=%s text=%s zone=%s kept=%s"):format(discoverCard and tostring(discoverCard.outcome) or "none",
			#errors.lines == 0 and "gone" or "shown",
			lines.SubZoneTextString._alpha == 0 and "hidden" or "shown", zoneFired and "played" or "none",
			tostring(kept))
		-- (What held it over: the fight ends, the bigger card or the addon's
		-- title goes.)
		fight, addonTitle = false, false
		wow.Fire("PLAYER_REGEN_ENABLED")
		Advance(20)
		local later = discoverCard and tostring(discoverCard.outcome) or "none"
		return out .. " later=" .. later
	end,
	pins = {
		-- (Shown at once: the game's line and text go, kept as shown.)
		{ "state=free", "card=shown line=gone text=hidden zone=none kept=shown later=shown" },
		{ "state=fightshow", "card=shown line=gone text=hidden zone=none kept=shown later=shown" },
		-- (Held through a fight: the same now (the user's pick, A), its card
		-- after the fight.)
		{ "state=fightwait", "card=held line=gone text=hidden zone=none kept=shown later=shown" },
		-- (Only waiting: the game's line and text stay, kept with no card; the
		-- card plays when its turn comes. The Zone card doesn't play: Discovered's
		-- has the place.)
		{ "state=behind", "card=waiting line=shown text=shown zone=none kept=true later=shown" },
		{ "state=addonwait", "card=waiting line=shown text=shown zone=none kept=true later=shown" },
	},
})
