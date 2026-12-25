-- EllesmereUI's raid buff overview (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/euiraidbuffs.lua [log] < /dev/null
-- /cine debug euiraidbuffs rehearsed through the kit with pretend time, on
-- Cinematic's real frames pass and a stand-in of the overview: a strip that
-- writes its own alpha on each refresh (0.45 in a fight), and its cast button,
-- a frame of its own in an unnamed holder. Every step must pass, with its
-- settings and the player's row put back. Then the row broken two ways, each
-- of which must FAIL: no row at all, and the cast button left out of it.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local F = dofile("Tools/style-lab/frames.lua")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local PARTS = { EllesmereUI = true, EllesmereUIAuraBuffReminders = true }
local KEY = "euiRaidBuffOverview"

local function RunCase(label, broken)
	print("== retail: " .. label)
	local now, fight, timers, over = 100, false, {}, nil
	local strip, cast
	local overview = { enabled = false, showIn = "group", showUnavailable = false, hideComplete = false, hideInCombat = false }
	local function Refresh()
		strip:SetShown(overview.enabled and overview.showIn == "always")
		cast:SetShown(strip:IsShown())
		strip:SetAlpha(fight and 0.45 or 1)
	end
	local ns = dofile("Tools/offline/load.lua")("retail", "CinematicDev.toc", function(w)
		F.Install(w)
		w.Methods.IsIgnoringParentAlpha = function(self) return self._ignore or false end
		w.Methods.IsMouseOver = function(self) return over ~= nil and self == over end
		-- (Kept per frame, as the game does: the stand-in's own answers say yes always.)
		w.Methods.EnableMouse = function(self, on) self._clicks = on and true or false end
		w.Methods.IsMouseClickEnabled = function(self) return self._clicks == true end
		w.Methods.SetMouseClickEnabled = function(self, on) self._clicks = on and true or false end
		GetTime = function() return now end
		debugstack = function() return "" end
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
		for _, name in ipairs({ "IsMouseButtonDown", "IsMouselooking", "UnitIsDeadOrGhost", "UnitIsDead", "UnitIsGhost" }) do
			_G[name] = function() return false end
		end
		UnitExists = function(unit) return unit == "player" end
		UnitClass = function() return "Mage", "MAGE", 8 end
		MouseIsOver = function(frame) return over ~= nil and frame == over end
		InCombatLockdown = function() return fight end
		UnitAffectingCombat = function() return fight end
		GetMouseFoci = function() return { over } end
		GetCursorPosition = function() return over and 100 or 900, 100 end
		ChatEdit_GetActiveWindow = function() return nil end
		C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
			{ __index = function() return function() end end })
		GetUIPanel = GetUIPanel or function() return nil end
		-- (The stand-in's own answer is yes: in Edit Mode no clicks are ever taken off.)
		EditModeManagerFrame.IsEditModeActive = function() return false end
		rawset(C_AddOns, "IsAddOnLoaded", function(name) return PARTS[name] or false end)
		rawset(_G, "EllesmereUI", { IS_FOREVER = false })
		rawset(_G, "EllesmereUIDB", { firstInstallPopupShown = true })
		rawset(_G, "_EABR_AceDB", { profile = { raidOverview = overview } })
		rawset(_G, "_EABR_RequestRefresh", Refresh)
		strip = CreateFrame("Frame", "EllesmereUIRaidBuffOverview", UIParent)
		strip:SetSize(212, 45)
		strip:SetPoint("CENTER", UIParent, "CENTER", 0, 260)
		strip:CreateTexture()
		local holder = CreateFrame("Frame", nil, UIParent)
		cast = CreateFrame("Button", "EllesmereUIRaidBuffOverviewCast", holder)
		cast:SetSize(32, 32)
		cast:SetPoint("CENTER", UIParent, "CENTER", -40, 266)
		cast:EnableMouse(true)
		Refresh()
	end)
	Minimap.GetZoom, Minimap.SetZoom = function() return 0 end, function() end
	Minimap.GetZoomLevels = function() return 3 end
	local db = ns.db
	ns.MarkChatHolders = function() end
	for _, name in ipairs({ "IsChatActive", "EditModeActive", "ChatCamImmersive", "OnTaxi" }) do
		ns[name] = function() return false end
	end
	for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
	db.hiddenAlpha = 0
	db.addonFrames[KEY] = false
	for i = #ns.ADDON_FRAMES, 1, -1 do
		local known = ns.ADDON_FRAMES[i]
		if known.key == KEY then
			if broken == "row" then
				table.remove(ns.ADDON_FRAMES, i)
			elseif broken == "cast" then
				known.names = { "EllesmereUIRaidBuffOverview" }
			end
		end
	end
	Screenshot = function() end
	ns.PadTestBoxHide = function() end
	ns.PadTestBox = function(words)
		words = tostring(words)
		if words:find("orange square", 1, true) then
			C_Timer.After(1, function() over = cast end)
		elseif words:find("keep fighting", 1, true) and not fight then
			over = nil
			C_Timer.After(1, function()
				fight = true
				Refresh() -- (its own dimming as the fight starts)
			end)
		end
	end
	local cine = false
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
	ns.BumpSettings()
	ns.BuildManagedList()
	ns.HandleSlash("debug euiraidbuffs")
	local log
	for _ = 1, 400 / 0.05 do
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, timer in ipairs(due) do pcall(timer.fn) end
		ns.UpdateFrames(cine, 0.05)
		log = CinematicDB.euiRaidBuffsTestLog
		if log and tostring(log[#log]):find("DONE", 1, true) then break end
	end
	local done, bad, good, clicksThrough = nil, 0, 0, nil
	for _, line in ipairs(log or {}) do
		if line:find("DONE: ", 1, true) then done = line end
		if line:find("verdict FAIL", 1, true) then bad = bad + 1 end
		if line:find("verdict PASS", 1, true) then good = good + 1 end
		if line:find("FAIL hide: hidden: the cast button takes no clicks", 1, true) then clicksThrough = true end
	end
	if broken then
		Check("broken so, it FAILs", bad >= 1, bad)
		Check("and says the hidden button still takes clicks", clicksThrough == true)
	else
		Check("finished, no FAIL, every check made", done ~= nil and bad == 0 and good >= 13, tostring(done) .. ", " .. good .. " pass")
	end
	if arg and arg[1] == "log" or (not broken and (not done or bad > 0 or good < 13)) then
		for _, line in ipairs(log or { "no log" }) do print("   | " .. line) end
	end
	Check("its settings are back", overview.enabled == false and overview.showIn == "group"
		and overview.showUnavailable == false, overview.showIn)
	Check("the player's row is back", db.addonFrames[KEY] == false and not (db.frameForce and db.frameForce["addon:" .. KEY]))
end

RunCase("as built")
RunCase("no row", "row")
RunCase("the cast button left out of the row", "cast")
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
