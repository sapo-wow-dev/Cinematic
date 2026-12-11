-- The game's "Discovered:" line for a place already had, every state (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-discover-again-line.md):
--   python -I Tools/offline/run.py Tools/offline/discoveragainmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/discoveragainmatrix.lua forever --base <ref>
-- A place is had first (its zone entered, or the game's line), with its card
-- shown, its card off (the Letterbox tab's bars on a new place still on, so
-- the place is still kept), or its Show in row saying no; or never had. 57 s
-- on (past the 30 s repeat skip: as after a /reload) the game's line comes,
-- with the Discovered card on. Each cell: the card fired for that line, and
-- whether the game's line is still on its frame.
-- The rule (the user, 2026-12-11, audit finding 3): the line goes when a card
-- has it, now or before; kept with no card ever shown, the game's line stays.
-- (2026-12-11, Dun Morogh: its card on crossing in, a /reload, the game's
-- line 49 s on, skipped as had before and left on screen.)

local client = arg and arg[1] or "forever"
local now = 100
local timers = {}
local zone = "Elwynn Forest"

-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
	ERR_ZONE_EXPLORED = "Discovered: %s"
	ERR_ZONE_EXPLORED_XP = "Discovered %s: %d experience gained"
	GetRealZoneText = function() return zone end
	GetSubZoneText = function() return "" end
	IsInInstance = function() return false, "none" end
	GetInstanceInfo = function() return zone, "none", 0, "", 0, 0, false, 0 end
	C_Map = { GetBestMapForUnit = function() return 49 end }
	-- (One area explored: a zone entered counts as new to you.)
	C_MapExplorationInfo = { GetExploredMapTextures = function() return { 1 } end }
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
end)
-- luacheck: pop
local db = ns.db
local errors = _G.UIErrorsFrame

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

local fired = {}
local Fire = ns.Cards.Fire
ns.Cards.Fire = function(id, card, ...)
	fired[#fired + 1] = id
	return Fire(id, card, ...)
end
local CardAllowed = ns.CardAllowed
local refuse = false
ns.CardAllowed = function(id, ...)
	if refuse and (id == "discover" or id == "newZone") then return false, "its Show in row says not here" end
	return CardAllowed(id, ...)
end

-- (As the game does: the line written on its frame, and its event.)
local function Line(place)
	errors.lines = {}
	errors:AddMessage("Discovered: " .. place, 1, 1, 0)
	wow.Fire("UI_INFO_MESSAGE", 372, "Discovered: " .. place)
	Advance(2)
end

local n = 0
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "discover-again",
	fixed = { client = client },
	dims = {
		{ "had", { "never", "shown", "cardoff", "refused" } },
		{ "first", { "entered", "line" } },
		{ "newZone", { "on", "off" } },
	},
	cell = function(c)
		db.enabled, db.cards, db.cardDiscoverOn = true, true, true
		db.cardNewZoneOn = c.newZone == "on"
		db.letterboxOnDiscover = nil
		ns.chardb.cardSeen = { zones = { ["Elwynn Forest"] = true }, instances = {} }
		for _, id in ipairs({ "discover", "newZone", "zone", "subzone" }) do pcall(ns.Cards.Cut, id) end
		Advance(60)
		n = n + 1
		local place = "Hollow Vale " .. n
		if c.had ~= "never" then
			-- (Had first: its card shown, or kept with none.)
			if c.had == "cardoff" then db.cardDiscoverOn, db.letterboxOnDiscover = false, true end
			refuse = c.had == "refused"
			if c.first == "entered" then
				zone = place
				wow.Fire("ZONE_CHANGED_NEW_AREA")
				Advance(2)
			else
				zone = "Elwynn Forest"
				Line(place)
			end
			refuse = false
			db.cardDiscoverOn, db.letterboxOnDiscover = true, nil
			for _, id in ipairs({ "discover", "newZone" }) do pcall(ns.Cards.Cut, id) end
			Advance(55)
		else
			zone = c.first == "entered" and place or "Elwynn Forest"
		end
		-- (The game's line now, the Discovered card on.)
		fired = {}
		Line(place)
		local card = #fired == 0 and "none" or table.concat(fired, "+")
		return ("card=%s line=%s"):format(card, #errors.lines == 0 and "gone" or "shown")
	end,
	pins = {
		-- (Never had: its card now, the game's line gone. A whole zone's
		-- (the zone's own name, the "entered" cells) is New zone's where ticked.)
		{ "had=never", "card=discover line=gone" },
		{ "had=never first=entered newZone=on", "card=newZone line=gone" },
		-- (Its card shown before: none again, and the game's line goes too.
		-- 2026-12-11, Dun Morogh.)
		{ "had=shown", "card=none line=gone" },
		-- (Kept with no card shown: none now either (once a place), and the
		-- game's line stays: nothing on screen says it otherwise.)
		{ "had=cardoff", "card=none line=shown" },
		{ "had=refused", "card=none line=shown" },
	},
})
