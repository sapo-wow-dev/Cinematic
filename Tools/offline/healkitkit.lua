-- /cine debug healkit 2 3 4 5 6 8 9 rehearsed (offline, Lua 5.1 via
-- Tools/offline/run.py), through the kit with pretend time:
--   python -I Tools/offline/run.py Tools/offline/healkitkit.lua [log] < /dev/null
-- Dev/HealKitSupportTest.lua on a stand-in of HealKit (its holders, a cooldown
-- icon that sets its own alpha every frame, its saved settings and its slash
-- command) and Cinematic's real frames pass; the stand-in fight starts where
-- the box asks for one. Every step must pass, with HealKit's settings and the
-- player's rows put back; with the support's raid frames and Heal Vision rule
-- taken out it must FAIL. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local F = dofile("Tools/style-lab/frames.lua")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local NAMES = { "HealKitParty", "HealKitPets", "HealKitRaid", "HealKitRaidPets", "HealKitTarget", "HealKitTot",
	"HealKitFocus", "HealKitFocusTot", "HealKitSpot" }

local function RunCase(label, broken)
	print("== forever: " .. label)
	local now, fight, timers, toggles = 100, false, {}, 0
	local icon
	local saved = { showFrames = "group", targetFrame = "off", keepBlizzard = false }
	local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(w)
		F.Install(w)
		w.Methods.IsIgnoringParentAlpha = function(self) return self._ignore or false end
		w.Methods.IsMouseOver = function() return false end
		GetTime = function() return now end
		debugstack = function() return "" end -- (the test's icon hook reads the caller's stack)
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
		for _, name in ipairs({ "IsMouseButtonDown", "IsMouselooking", "UnitIsDeadOrGhost", "UnitIsDead", "UnitIsGhost",
			"UnitExists", "MouseIsOver" }) do
			_G[name] = function() return false end
		end
		UnitExists = function(unit) return unit == "player" or unit == "target" end -- (you: the cell's unit, so Heal Vision reads its health)
		UnitCanAttack = function() return true end
		InCombatLockdown = function() return fight end
		UnitAffectingCombat = function() return fight end
		GetMouseFoci = function() return {} end
		GetCursorPosition = function() return 900, 100 end
		ChatEdit_GetActiveWindow = function() return nil end
		C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
			{ __index = function() return function() end end })
		GetUIPanel = GetUIPanel or function() return nil end
		rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "HealKit" end)
		rawset(_G, "HealKitDB", saved)
		rawset(_G, "HealKitCharDB", {})
		for _, name in ipairs(NAMES) do
			local holder = CreateFrame("Frame", name, UIParent)
			holder:SetSize(1, 1)
			holder:SetPoint("CENTER")
			if name ~= "HealKitParty" then holder:Hide() end
			if name == "HealKitParty" then -- (its cell for you: a unit, and a content part HealKit dims for range)
				local cell = CreateFrame("Button", "HealKitParty1", holder)
				cell:SetSize(110, 54)
				cell.unit = "player"
				cell:Show()
				cell.content = CreateFrame("Frame", nil, cell)
				cell.content:SetAlpha(0.6)
			end
		end
		CreateFrame("Button", "HealKitBuffButton", UIParent):Hide()
		icon = CreateFrame("Frame", nil, UIParent)
		icon:SetSize(15, 15)
		icon.hkRow, icon.hkCell = 1, _G.HealKitParty
		SlashCmdList.HEALKIT = function(words) if words == "toggle" then toggles = toggles + 1 end end
	end)
	Minimap.GetZoom, Minimap.SetZoom = function() return 0 end, function() end
	Minimap.GetZoomLevels = function() return 3 end
	local db = ns.db
	ns.MarkChatHolders = function() end
	for _, name in ipairs({ "IsChatActive", "EditModeActive", "ChatCamImmersive", "OnTaxi", "IsCineModeOn" }) do
		ns[name] = function() return false end
	end
	for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
	db.hiddenAlpha = 0
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if known.addon == "HealKit" then db.addonFrames[known.key] = false end
	end
	if broken then
		ns.LeaveAlone({ "HealKitParty" })
		wipe(ns.FEATURE_YIELDS.healVisionFrames or {})
	end
	Screenshot = function() end
	ns.PadTestBoxHide = function() end
	ns.PadTestBox = function(words)
		words = tostring(words)
		if words:find("Hit any easy mob", 1, true) then
			C_Timer.After(1, function()
				fight = true
				local running = ns.TestKit.Running()
				if running and running.waiting then running.waiting.answer("PLAYER_REGEN_DISABLED") end
			end)
		elseif words:find("Finish the fight", 1, true) then
			C_Timer.After(1, function() fight = false end)
		end
	end
	ns.BumpSettings()
	ns.BuildManagedList()
	-- (CineMode for step 8: the stand-in has no tick to switch it, so the toggle does.)
	local cine = false
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
	ns.HandleSlash("debug healkit 2 3 4 5 6 8 9")
	local log
	for _ = 1, 400 / 0.05 do
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, timer in ipairs(due) do pcall(timer.fn) end
		icon:SetAlpha(0.7)
		ns.UpdateFrames(cine, 0.05)
		log = CinematicDB.healkitSupportTestLog
		if log and tostring(log[#log]):find("DONE", 1, true) then break end
	end
	local done, bad = nil, {}
	for _, line in ipairs(log or {}) do
		if line:find("DONE: ", 1, true) then done = line end
		if line:find("verdict FAIL", 1, true) then bad[#bad + 1] = line end
	end
	if broken then
		Check("with the support broken it FAILs", #bad >= 3, #bad)
	else
		Check("finished, no FAIL", done ~= nil and #bad == 0, done)
		Check("its settings laid out again by its own command", toggles >= 2 and toggles % 2 == 0, toggles)
	end
	if arg and arg[1] == "log" or (not broken and (not done or #bad > 0)) then
		for _, line in ipairs(log or {}) do print("   | " .. line) end
	end
	Check("HealKit's settings are back", saved.showFrames == "group" and saved.targetFrame == "off"
		and saved.cooldowns == nil and saved.spotFrame == nil and saved.keepBlizzard == false, saved.showFrames)
	local left
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if known.addon == "HealKit" and db.addonFrames[known.key] ~= false then left = known.key end
	end
	for key in pairs(db.frameForce or {}) do left = "forced " .. key end
	Check("the player's rows are back", left == nil, left)
end

RunCase("as built")
RunCase("the support broken", true)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
