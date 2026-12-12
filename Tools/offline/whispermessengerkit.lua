-- /cine debug wmsupport 2 3 4 5 6 7 8 rehearsed (offline, Lua 5.1 via
-- Tools/offline/run.py), through the kit with pretend time:
--   python -I Tools/offline/run.py Tools/offline/whispermessengerkit.lua [log] < /dev/null
-- Dev/WhisperMessengerSupportTest.lua on a stand-in of the addon (its icon,
-- badge, window, slash command, own alpha) and Cinematic's real frames pass;
-- the stand-in mouse goes where the box asks. Every step must pass, whether
-- your own whisper counts as unread or not, with the player's settings put
-- back; with the support's keep-up taken out it must FAIL. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local F = dofile("Tools/style-lab/frames.lua")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local function RunCase(label, client, counts, broken)
	print("== " .. client .. ": " .. label)
	local now, over, timers = 100, nil, {}
	local icon, badge, window, text, chat, hovered
	local settings = {}
	local function Own() icon:SetAlpha((hovered or badge:IsShown()) and 1 or 1 - (settings.widgetTransparency or 0)) end
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
		F.Install(w)
		w.Methods.IsIgnoringParentAlpha = function(self) return self._ignore or false end
		w.Methods.IsMouseOver = function(self) return self == over end
		local hide = w.Methods.Hide
		w.Methods.Hide = function(self, ...)
			local was = self:IsShown()
			hide(self, ...)
			local fn = was and self:GetScript("OnHide")
			if fn then fn(self) end
		end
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
		for _, name in ipairs({ "InCombatLockdown", "UnitAffectingCombat", "IsMouseButtonDown", "IsMouselooking",
			"UnitIsDeadOrGhost", "UnitIsDead", "UnitIsGhost", "UnitExists" }) do
			_G[name] = function() return false end
		end
		MouseIsOver = function(frame) return frame == over end
		GetMouseFoci = function() return { over } end
		GetCursorPosition = function() return over == nil and 900 or over == icon and 200 or 100, 100 end
		ChatEdit_GetActiveWindow = function() return nil end
		C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
			{ __index = function() return function() end end })
		GetUIPanel = GetUIPanel or function() return nil end
		rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "WhisperMessenger" end)
		rawset(_G, "WhisperMessengerWindow", false)
		rawset(_G, "WhisperMessengerMinimapIcon", false)
		rawset(_G, "WhisperMessengerDB", { settings = settings })
		chat = CreateFrame("Frame", "ChatFrame1", UIParent)
		chat:SetSize(400, 200)
		chat:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 30, 30)
		chat:EnableMouse(true)
		icon = CreateFrame("Button", "WhisperMessengerToggleIcon", UIParent)
		icon:SetSize(42, 42)
		icon:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
		icon:EnableMouse(true)
		badge = CreateFrame("Frame", nil, icon)
		badge:CreateTexture()
		text = badge:CreateFontString()
		badge:Hide()
		icon:SetScript("OnLeave", function() hovered = false Own() end)
		UnitName = function() return "Sapo", client == "forever" and "Corto" or nil end
		UnitNameUnmodified = UnitName
		NameUtil = { GetUnmodifiedUnitFullName = function()
			local name, last = UnitNameUnmodified("player")
			return last and name .. " " .. last or name
		end }
		-- (A first name alone is nobody on Forever, as in game: q0266.)
		local function Whisper(_, _, _, to)
			if not counts or to ~= NameUtil.GetUnmodifiedUnitFullName() then return end
			text:SetText("1")
			badge:Show()
			Own()
		end
		SendChatMessage = Whisper
		C_ChatInfo = C_ChatInfo or {}
		rawset(C_ChatInfo, "SendChatMessage", Whisper)
		SlashCmdList.WHISPERMESSENGER = function()
			if not window then
				window = CreateFrame("Frame", "WhisperMessengerWindow", UIParent)
				window:Hide()
			end
			if window:IsShown() then window:Hide() else window:Show() end
			icon:SetFrameStrata("HIGH")
		end
	end)
	Minimap.GetZoom, Minimap.SetZoom = function() return 0 end, function() end
	Minimap.GetZoomLevels = function() return 3 end
	local db = ns.db
	ns.MarkChatHolders = function() end
	ns.IsChatActive = function() return false end
	ns.EditModeActive = function() return false end
	ns.ChatCamImmersive = function() return false end
	ns.OnTaxi = function() return false end
	for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
	db.hiddenAlpha, db.mouseover, db.chatUntilWhisperRead = 0, true, true
	db.addonFrames.wmIcon = false
	if broken then ns.KEEP_UP.WhisperMessengerToggleIcon = function() end end
	local on = false
	ns.IsCineModeOn = function() return on end
	Cinematic_ToggleCineMode = function() on = not on ns.lastCinematic = on end
	Screenshot = function() end
	ns.PadTestBoxHide = function() end
	ns.PadTestBox = function(words)
		words = tostring(words)
		if words:find("Click to whisper yourself", 1, true) then
			C_Timer.After(1, function()
				over, hovered = nil, false
				ns.TestKit.Running().waiting.answer("button", "Whisper myself")
			end)
			return
		end
		if words:find("Shift-click", 1, true) then
			C_Timer.After(1, function() badge:Hide() Own() end)
		elseif words:find("onto your chat", 1, true) then C_Timer.After(1, function() over = chat end)
		elseif words:find("onto Whisper Messenger's icon", 1, true) then C_Timer.After(1, function() over = icon hovered = true end)
		elseif words:find("away from chat", 1, true) then over, hovered = nil, false end
	end
	ns.BuildManagedList()
	ns.HandleSlash("debug wmsupport 2 3 4 5 6 7 8")
	local log
	for _ = 1, 400 / 0.05 do
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, timer in ipairs(due) do pcall(timer.fn) end
		ns.UpdateFrames(on, 0.05)
		log = CinematicDB.wmSupportTestLog
		if log and tostring(log[#log]):find("DONE", 1, true) then break end
	end
	local done, bad = nil, {}
	for _, line in ipairs(log or {}) do
		if line:find("DONE: ", 1, true) then done = line end
		if line:find("verdict FAIL", 1, true) then bad[#bad + 1] = line end
	end
	local read = 0
	for _, line in ipairs(log or {}) do
		if line:find("verdict PASS unread: read: the icon goes", 1, true) then read = read + 1 end
	end
	if not broken then
		Check(counts and "the whisper arrived, and reading it was checked" or "no real whisper: said so, not passed",
			read == (counts and 1 or 0), read)
	end
	if broken then
		Check("without the keep-up it FAILs", #bad >= 3, #bad)
	else
		Check("finished, no FAIL", done ~= nil and #bad == 0, done)
	end
	if arg and arg[1] == "log" or (not broken and (not done or #bad > 0)) then
		for _, line in ipairs(log or {}) do print("   | " .. line) end
	end
	Check("the player's row, CineMode, setting and transparency are back", db.addonFrames.wmIcon == false and not on
		and db.chatUntilWhisperRead == true and (settings.widgetTransparency or 0) == 0)
end

for _, client in ipairs({ "forever", "retail" }) do
	RunCase("your own whisper counts", client, true)
	RunCase("it doesn't", client, false)
end
RunCase("the keep-up taken out", "forever", true, true)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
