-- /cine debug cardevents 20 (linetake) on the stand-in (dev tool, offline, Lua 5.1
-- via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cardlinestep.lua [log] < /dev/null
-- The in-game check that a card takes only its own line off the game's (card
-- Tools/audits/2026-12-11-card-line-own.md), run through the kit with pretend
-- time, hooks and the game's line frame, Forever then retail: it finishes,
-- every verdict passes, nothing skipped. PASS or FAIL per check.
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
		C_Timer.NewTicker = function(every, fn)
			local ticker = {}
			function ticker:Cancel() self.off = true end
			function ticker:IsCancelled() return self.off == true end
			local function Tick()
				if ticker.off then return end
				fn(ticker)
				C_Timer.After(every, Tick)
			end
			C_Timer.After(every, Tick)
			return ticker
		end
		InCombatLockdown = function() return false end
		UnitAffectingCombat = function() return false end
		UnitIsDeadOrGhost = function() return false end
		ERR_ZONE_EXPLORED = "Discovered: %s"
		LE_GAME_ERR_ZONE_EXPLORED = nil
		ERR_QUEST_ADD_ITEM_SII = "%s: %d/%d"
		ERR_QUEST_UNKNOWN_COMPLETE = "Objective Complete."
		ERR_OUT_OF_ENERGY = "Not enough energy"
		LE_GAME_ERR_QUEST_ADD_ITEM_SII, LE_GAME_ERR_OUT_OF_ENERGY = 290, 291
		RED_FONT_COLOR = { GetRGB = function() return 1, 0.1, 0.1 end }
		GetGameMessageInfo = function(kind) return kind == 290 and "ERR_QUEST_ADD_ITEM_SII" or kind == 291 and "ERR_OUT_OF_ENERGY" or nil end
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
		rawset(errors, "TryDisplayMessage", function(self, kind, text, red, g, b) self:AddMessage(text, red, g, b, 1, kind) end)
		rawset(errors, "GetFontStringByID", function(self, kind)
			for i = #self.texts, 1, -1 do
				if self.texts[i].kind == kind and self.texts[i].at < now and self.texts[i]:IsShown() then return self.texts[i] end
			end
		end)
		rawset(errors, "GetTimeVisible", function() return 2 end)
		rawset(errors, "GetFadeDuration", function() return 0.5 end)
		rawset(errors, "AddMessage", function(self, text, _, _, _, _, kind)
			local line = self:CreateFontString()
			line:SetText(text)
			line:Show()
			line.kind, line.at = kind, now
			C_Timer.After(2.5, function() line:Hide() end)
			self.texts[#self.texts + 1] = line
			-- (It holds 3, the oldest pushed out: run q91d1.)
			if #self.texts > 3 then table.remove(self.texts, 1) end
		end)
		rawset(errors, "Clear", function(self) for _, line in ipairs(self.texts) do line:Hide() end end)
		rawset(errors, "GetRegions", function(self)
			-- (Up from the frame after it's written, as in game: run q244d.)
			local up = {}
			for _, line in ipairs(self.texts) do if line.at < now then up[#up + 1] = line end end
			return unpack(up)
		end)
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
			now = now + 0.02
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			table.sort(due, function(a, b) return a.at < b.at end)
			for _, timer in ipairs(due) do pcall(timer.fn) end
			-- (The addon's look for a line it took, then the test's own watch.)
			local looker = ns.cardLineLooker
			if looker and looker:IsShown() then looker._scripts.OnUpdate(looker, 0.02) end
			local watch = ns.cardLineWatch
			local script = watch and watch._scripts and watch._scripts.OnUpdate
			if script then script(watch, 0.02) end
			for _, slot in pairs(ns.Cards.Spots()) do
				local update = slot.frame and slot.frame._scripts and slot.frame._scripts.OnUpdate
				if update then pcall(update, slot.frame, 0.02) end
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
	local bars = false
	ns.LetterboxUp = function() return bars end
	Cinematic_ToggleLetterbox = function() bars = not bars end
	ns.chardb.cardSeen = { zones = { ["Elwynn Forest"] = true }, instances = {}, found = { Goldshire = "shown" }, places = {} }
	ns.db.cardAlways_zone, ns.db.cardAlways_subzone = true, true
	ns.db.cardDiscoverOn = nil

	CinematicDB.cardEventsTestLog = nil
	ns.HandleSlash("debug cardevents linetake") -- (by name: a step added above moved its number, 2026-12-12)
	Advance(150)
	local log = CinematicDB.cardEventsTestLog
	local done = Has(log, "DONE: ")
	Check("finished, no FAIL", done and done:find(" 0 fail", 1, true) ~= nil, done)
	Check("every check ran", #All(log, "verdict PASS") >= 10, #All(log, "verdict PASS"))
	Check("no step skipped", #All(log, "SKIP") == 0)
	Check("two shots taken", shots == 2, shots)
	Check("the letterbox put back down", not bars)
	if fails > 0 or (arg and arg[1] == "log") then
		for _, line in ipairs(log or {}) do print("   | " .. line) end
	end
end

RunClient("forever")
RunClient("retail")
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
