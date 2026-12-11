-- A Zone or Subzone card waiting on the game's "Discovered:" line, every
-- state (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-zone-card-line-came.md):
--   python -I Tools/offline/run.py Tools/offline/zonecardholdmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/zonecardholdmatrix.lua forever --base <ref>
-- The game shows a place's name (a zone's, or a subzone's), with the Zone and
-- Discovered cards on. Its card waits for a "Discovered:" line (5 s for a
-- place new here, 0.5 s for a known one). The place was had before (its
-- Discovered card shown, or kept with none) or never; the game's line comes
-- 0.3 s on, or not at all. Each cell: when the Zone/Subzone card played
-- (seconds after the name, or none), the Discovered card if one played, and
-- whether the game's line is still on its frame.
-- The rule (the user, 2026-12-11, audit finding 5): a line for a place had
-- before ends the wait: its card plays then, not at the wait's end (Dun
-- Morogh: the line at 0.4 s, its Zone card 5 s on).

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
db.cardDiscoverOn, db.cardNewZoneOn = true, false
db.storyZoneNotFlying, db.storyZoneGap = true, 0
ns.OnTaxi = function() return false end
-- (The game's Exploration achievements say nothing: the wait for its line.)
ns.PlaceExplored = function() return nil end

local fired = {}
local Fire = ns.Cards.Fire
ns.Cards.Fire = function(id, card, ...)
	fired[#fired + 1] = { id = id, at = now }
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
	end
end

local n = 0
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "zonecard-hold",
	fixed = { client = client },
	dims = {
		{ "kind", { "zone", "subzone" } },
		{ "here", { "new", "known" } },
		{ "had", { "shown", "kept", "never" } },
		{ "line", { "comes", "none" } },
	},
	cell = function(c)
		n = n + 1
		for _, id in ipairs({ "discover", "newZone", "zone", "subzone" }) do pcall(ns.Cards.Cut, id) end
		Advance(30)
		local area = "Vale " .. n
		local place = c.kind == "zone" and area or ("Hollow " .. n)
		zone, subzone = area, c.kind == "subzone" and place or ""
		local seen = { zones = { [area] = true }, instances = {}, found = {}, places = {} }
		if c.had == "shown" then seen.found[place] = "shown" elseif c.had == "kept" then seen.found[place] = true end
		if c.here == "known" then seen.places[area .. "|" .. place] = true end
		ns.chardb.cardSeen = seen
		errors.lines = {}
		fired = {}
		local start = now
		lines.ZoneTextString:SetText(area)
		lines.SubZoneTextString:SetText(subzone)
		lines.PVPInfoTextString:SetText("")
		local frame = c.kind == "zone" and _G.ZoneTextFrame or _G.SubZoneTextFrame
		frame:Show()
		local script = frame:GetScript("OnShow")
		if script then script(frame) end
		if c.line == "comes" then
			Advance(0.3)
			errors:AddMessage("Discovered: " .. place, 1, 1, 0)
			wow.Fire("UI_INFO_MESSAGE", 372, "Discovered: " .. place)
		end
		Advance(8)
		local zoneAt, discover = "none", "none"
		for _, f in ipairs(fired) do
			if (f.id == "zone" or f.id == "subzone") and zoneAt == "none" then
				zoneAt = ("%.1f"):format(f.at - start)
			elseif f.id == "discover" or f.id == "newZone" then
				discover = f.id
			end
		end
		return ("zonecard=%s discover=%s line=%s"):format(zoneAt, discover, #errors.lines == 0 and "gone" or "shown")
	end,
	pins = {
		-- (No line: the card at its wait's end, 5 s new here, 0.5 s known; +0.1:
		-- the name's read a frame after it shows, this clock's frame.)
		{ "line=none here=new", "zonecard=5.1 discover=none line=gone" },
		{ "line=none here=known", "zonecard=0.6 discover=none line=gone" },
		-- (A line for a place never had: Discovered's card has it, none of Zone's.)
		{ "line=comes had=never", "zonecard=none discover=discover line=gone" },
		-- (A line for a place had before: the wait ends with it, its card now.
		-- Its card shown then: the line goes; kept with none: the line stays.)
		{ "line=comes had=shown", "zonecard=0.3 discover=none line=gone" },
		{ "line=comes had=kept", "zonecard=0.3 discover=none line=shown" },
	},
})
