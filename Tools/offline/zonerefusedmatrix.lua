-- A Zone or Subzone card that can't show here, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-zone-card-refused.md):
--   python -I Tools/offline/run.py Tools/offline/zonerefusedmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/zonerefusedmatrix.lua forever --base <ref>
-- The game shows a place's name (a zone's, or a subzone's), the Zone and
-- Subzone rows ticked. Its card can show (none), or its Show in row says not
-- here (row), or its look sits in the letterbox's bar with No letterbox:
-- Don't show and no letterbox is up (letterbox), or Cinematic is stopped for
-- the session (stopped: /cine stop, a safety stop). The Discovered card off;
-- on with the place known (its card waits 0.5 s for a line, none comes); or
-- on with the place new, the game's "Discovered:" line 0.3 s on.
-- Each cell: the card that played (zone/subzone, discover, none), and the
-- game's line for the place, shown or hidden, 0.2 s on and 7 s on.
-- The rule (the user, 2026-12-11, audit finding 4): a card kept away here by
-- its Show in row or the letterbox ("off here, like off") or by a stop: the
-- game's own name shows. (Not again within, Not on flights and the Subzone
-- row off stay none at all: zonecardmatrix.lua, 2026-11-23.) A Discovered
-- card on screen for the place still has it: the game's goes then.

local client = arg and arg[1] or "forever"
local now = 100
local timers = {}
local lines = {}
local zone, subzone = "Elwynn Forest", ""

local function Install(wow)
	-- luacheck: push ignore 111 112 113 121 122 212
	GetTime = function() return now end
	FadingFrame_Show = false -- (the frames' OnShow instead)
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
	UnitIsDeadOrGhost = function() return false end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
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
db.enabled, db.cards, db.storyZoneCard, db.storyZoneSubzones = true, true, true, true
db.cardNewZoneOn = false
db.storyZoneNotFlying, db.storyZoneGap = true, 0
ns.OnTaxi = function() return false end
ns.PlayCardCueSound = function() end
-- (The game's Exploration achievements say nothing: the wait for its line.)
ns.PlaceExplored = function() return nil end

local why = "none"
local CardAllowed = ns.CardAllowed
ns.CardAllowed = function(id, ...)
	if why == "row" and (id == "zone" or id == "subzone") then return false, "Its Show in row says not here and now" end
	return CardAllowed(id, ...)
end
local CardLook = ns.CardLook
ns.CardLook = function(id, ...)
	local look = CardLook(id, ...)
	if why == "letterbox" and (id == "zone" or id == "subzone") then
		return setmetatable({ combatPlace = "top", combatBarFallback = "none" }, { __index = look })
	end
	return look
end
ns.LetterboxUp = function() return false end
local IsSuspended = ns.IsSuspended
ns.IsSuspended = function() return why == "stopped" or IsSuspended() end

local played = {}
local Fire = ns.Cards.Fire
ns.Cards.Fire = function(id, card, ...)
	local shows = Fire(id, card, ...)
	if shows then played[#played + 1] = id end
	return shows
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
		for _, slot in pairs(ns.Cards.Spots()) do
			local update = slot.frame and slot.frame._scripts and slot.frame._scripts.OnUpdate
			if update then pcall(update, slot.frame, 0.1) end
		end
	end
end

local n = 0
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "zone-refused",
	fixed = { client = client },
	dims = {
		{ "why", { "none", "row", "letterbox", "stopped" } },
		{ "kind", { "zone", "subzone" } },
		{ "discover", { "off", "known", "new" } },
	},
	cell = function(c)
		n = n + 1
		why = "none"
		for _, id in ipairs({ "discover", "newZone", "zone", "subzone" }) do pcall(ns.Cards.Cut, id) end
		Advance(30)
		db.cardDiscoverOn = c.discover ~= "off"
		local area = "Vale " .. n
		local place = c.kind == "zone" and area or ("Hollow " .. n)
		zone, subzone = area, c.kind == "subzone" and place or ""
		local seen = { zones = { [area] = true }, instances = {}, found = {}, places = {} }
		if c.discover == "known" then seen.places[area .. "|" .. place] = true end
		ns.chardb.cardSeen = seen
		errors.lines = {}
		for _, line in pairs(lines) do line._alpha = 1 end
		played = {}
		why = c.why
		lines.ZoneTextString:SetText(area)
		lines.SubZoneTextString:SetText(subzone)
		lines.PVPInfoTextString:SetText("")
		local frame = c.kind == "zone" and _G.ZoneTextFrame or _G.SubZoneTextFrame
		frame:Show()
		local script = frame:GetScript("OnShow")
		if script then script(frame) end
		local line = c.kind == "zone" and lines.ZoneTextString or lines.SubZoneTextString
		Advance(0.2)
		local early = line._alpha == 0 and "hidden" or "shown"
		if c.discover == "new" then
			Advance(0.1)
			errors:AddMessage("Discovered: " .. place, 1, 1, 0)
			wow.Fire("UI_INFO_MESSAGE", 372, "Discovered: " .. place)
		end
		Advance(7)
		local late = line._alpha == 0 and "hidden" or "shown"
		why = "none"
		local card = #played == 0 and "none" or table.concat(played, "+")
		return ("card=%s early=%s late=%s"):format(card, early, late)
	end,
	pins = {
		-- (Its card shows: the game's name hidden throughout.)
		{ "why=none kind=zone", "card=zone early=hidden late=hidden" },
		{ "why=none kind=subzone", "card=subzone early=hidden late=hidden" },
		-- (A place new to you: Discovered's card has it, not Zone's.)
		{ "why=none discover=new", "card=discover early=hidden late=hidden" },
		-- (Off here, by its Show in row or the letterbox: the game's own name.)
		{ "why=row", "card=none early=shown late=shown" },
		{ "why=letterbox", "card=none early=shown late=shown" },
		-- (...unless Discovered's card comes for the place: the game's goes then.)
		{ "why=row discover=new", "card=discover early=shown late=hidden" },
		{ "why=letterbox discover=new", "card=discover early=shown late=hidden" },
		-- (Stopped for the session: no card at all, the game's own name.)
		{ "why=stopped", "card=none early=shown late=shown" },
	},
})
