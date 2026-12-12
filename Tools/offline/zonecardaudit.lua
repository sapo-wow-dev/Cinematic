-- /cine debug zonecard 12 13 14 15 16 on the stand-in (dev tool, offline,
-- Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/zonecardaudit.lua < /dev/null
-- The 2026-12-11 audit's five fixes as the in-game test checks them, run
-- through the kit with pretend time, hooks and the game's line frame, on
-- Forever then retail: every step runs (none skipped), every verdict passes,
-- and the Zone card's Show in row, the cards' settings and Cinematic running
-- are put back. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern, 1, true) then return line end
	end
end
local function All(log, pattern)
	local out = {}
	for _, line in ipairs(log or {}) do
		if line:find(pattern, 1, true) then out[#out + 1] = line end
	end
	return out
end

local function RunClient(client)
	print("== " .. client)
	local now = 100
	local timers = {}
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow)
		GetTime = function() return now end
		C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + (delay or 0), fn = fn } end
		InCombatLockdown = function() return false end
		UnitAffectingCombat = function() return false end
		UnitIsDeadOrGhost = function() return false end
		ERR_ZONE_EXPLORED = "Discovered: %s"
		LE_GAME_ERR_ZONE_EXPLORED = nil
		GetZoneText = function() return "Elwynn Forest" end
		GetRealZoneText = function() return "Elwynn Forest" end
		GetSubZoneText = function() return "" end
		IsInInstance = function() return false, "none" end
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
		FadingFrame_Show = function(frame) frame:Show() end
		-- (The game's line frame: a line a shown font string, Clear hides them all.)
		local errors = CreateFrame("Frame", "UIErrorsFrame", UIParent)
		errors.texts = {}
		rawset(errors, "AddMessage", function(self, text)
			local line = self:CreateFontString()
			line:SetText(text)
			line:Show()
			self.texts[#self.texts + 1] = line
		end)
		rawset(errors, "Clear", function(self) for _, line in ipairs(self.texts) do line:Hide() end end)
		rawset(errors, "GetRegions", function(self) return unpack(self.texts) end)
		for _, name in ipairs({ "ZoneTextFrame", "SubZoneTextFrame" }) do wow.CreateFrame("Frame", name, UIParent) end
		for _, name in ipairs({ "ZoneTextString", "PVPInfoTextString", "PVPArenaTextString", "SubZoneTextString" }) do
			local line = UIParent:CreateFontString()
			line._alpha = 1
			rawset(line, "SetAlpha", function(self, alpha) self._alpha = alpha end)
			rawset(line, "GetAlpha", function(self) return self._alpha end)
			_G[name] = line
		end
	end)
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.1
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			table.sort(due, function(a, b) return a.at < b.at end)
			for _, timer in ipairs(due) do pcall(timer.fn) end
			local looker = ns.cardLineLooker -- (the look for a line a card took)
			if looker and looker:IsShown() then looker._scripts.OnUpdate(looker, 0.1) end
			for _, slot in pairs(ns.Cards.Spots()) do
				local update = slot.frame and slot.frame._scripts and slot.frame._scripts.OnUpdate
				if update then pcall(update, slot.frame, 0.1) end
			end
		end
	end
	local shots = 0
	Screenshot = function() shots = shots + 1 end
	ns.PadTestBox = function() end
	ns.PadTestBoxHide = function() end
	ns.PlaceExplored = function() return nil end
	ns.OnTaxi = function() return false end
	ns.PlayCardCueSound = function() end
	ns.LetterboxUp = function() return false end
	ns.chardb.cardSeen = { zones = { ["Elwynn Forest"] = true }, instances = {}, found = { Goldshire = "shown" }, places = {} }
	ns.db.cardAlways_zone, ns.db.cardAlways_subzone = true, true
	ns.db.cardDiscoverOn = nil

	CinematicDB.zoneCardTestLog = nil
	ns.HandleSlash("debug zonecard 12 13 14 15 16")
	Advance(150)
	local log = CinematicDB.zoneCardTestLog
	local done = Has(log, "DONE: ")
	print("   " .. tostring(done))
	Check("finished", done ~= nil, done)
	Check("no FAIL", done and done:find(" 0 fail", 1, true) ~= nil, done)
	for _, line in ipairs(All(log, "verdict FAIL")) do print("   " .. line) end
	for _, line in ipairs(All(log, "SKIP")) do print("   " .. line) end
	Check("no step skipped", #All(log, "SKIP") == 0, #All(log, "SKIP"))
	Check("every step's checks", #All(log, "verdict PASS") >= 20, #All(log, "verdict PASS"))
	Check("six shots taken", shots == 6, shots)
	Check("the Zone card's Show in row put back", ns.db.cardAlways_zone == true and ns.db.cardAlways_subzone == true, tostring(ns.db.cardAlways_zone))
	Check("Discovered put back (was unset)", ns.db.cardDiscoverOn == nil, tostring(ns.db.cardDiscoverOn))
	Check("Cinematic running after", not ns.IsSuspended())
	Check("the player's own places kept", ns.chardb.cardSeen.found.Goldshire == "shown")
	Check("made-up places not left kept", not ns.chardb.cardSeen.found["Cinematic Test Glade 1"])
	if fails > 0 then
		for _, line in ipairs(log or {}) do print("   | " .. line) end
	end
end

RunClient("forever")
RunClient("retail")
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
