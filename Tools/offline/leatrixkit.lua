-- /cine debug leatrix 3 4 5 6 8 rehearsed (offline, Lua 5.1 via
-- Tools/offline/run.py), through the kit with pretend time:
--   python -I Tools/offline/run.py Tools/offline/leatrixkit.lua [log] < /dev/null
-- Dev/LeatrixPlusSupportTest.lua on a stand-in of Leatrix Plus (its XP bar,
-- its header, LibDBIcon with a copied button, its bag) and Cinematic's real
-- frames pass; the stand-in mouse moves where the box asks. The steps must
-- reach DONE with no Lua error of the test's own, and the player's rows and
-- CineMode must be back. PASS or FAIL per check; the test's verdicts printed.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local F = dofile("Tools/style-lab/frames.lua")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local now, timers, mouse, cine = 100, {}, false, false
local bag, bagOpen, copy
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(w)
	F.Install(w)
	w.Methods.IsIgnoringParentAlpha = function(self) return self._ignore or false end
	-- (Our minimap parts ignore the map's fade while a row fades them apart.)
	w.Methods.SetIgnoreParentAlpha = function(self, on) self._ignore = on and true or false end
	w.Methods.GetEffectiveAlpha = function(self)
		local alpha, frame = self:GetAlpha(), self
		while frame and not frame._ignore do
			frame = frame:GetParent()
			if frame then alpha = alpha * frame:GetAlpha() end
		end
		return alpha
	end
	w.Methods.IsMouseOver = function(self) return mouse and self == Minimap end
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
	for _, name in ipairs({ "IsMouseButtonDown", "IsMouselooking", "UnitIsDeadOrGhost", "UnitIsDead", "UnitIsGhost",
		"UnitExists", "MouseIsOver", "InCombatLockdown", "UnitAffectingCombat" }) do
		_G[name] = function() return false end
	end
	GetMouseFoci = function() return mouse and { Minimap } or {} end
	-- (On the map where it is or was, a hidden one moved off the screen too.)
	GetCursorPosition = function()
		if mouse then return 1200, 900 end
		return 900, 100
	end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	GetUIPanel = GetUIPanel or function() return nil end
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "Leatrix_Plus" end)
	rawset(_G, "LeaPlusDB", { EnhanceXPBar = "On", XPBarShowBar = "On", MinimapModder = "On", SquareMinimap = "On",
		HideMiniAddonButtons = "On", MinimapButtonBag = "On", MiniHeaderTheme = 2, MiniHeaderOnHover = "On" })
	MinimapCluster = CreateFrame("Frame", "MinimapCluster", UIParent)
	MinimapCluster.ZoneTextButton = CreateFrame("Button", "MinimapZoneTextButton", MinimapCluster)
	MinimapCluster.Tracking = CreateFrame("Frame", nil, MinimapCluster)
	GameTimeFrame = CreateFrame("Button", "GameTimeFrame", MinimapCluster)
	TimeManagerClockButton = CreateFrame("Button", "TimeManagerClockButton", MinimapCluster)
end)
Minimap.GetZoom, Minimap.SetZoom = function() return 0 end, function() end
Minimap.GetZoomLevels = function() return 3 end
Minimap:SetSize(200, 200)
Minimap:ClearAllPoints()
Minimap:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 1200, 900)
StatusTrackingBarManager = CreateFrame("Frame", "StatusTrackingBarManager", UIParent)
StatusTrackingBarManager:SetAlpha(0)
-- Its XP bar.
local xp = CreateFrame("Frame", nil, UIParent)
xp:SetSize(260, 24)
xp:SetPoint("CENTER")
for i = 1, 2 do
	local row = CreateFrame("Frame", nil, xp)
	row.pct, row.segments, row.skin, row.bar = {}, {}, {}, {}
	if i == 2 then row:Hide() end
end
-- Its header.
local header = CreateFrame("Frame", nil, Minimap)
header:SetSize(200, 26)
header.GetBackdrop = function()
	return { bgFile = "Interface\\ChatFrame\\ChatFrameBackground", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark" }
end
MinimapCluster.Tracking:SetPoint("CENTER", header, "LEFT", 12, 0)
-- Its Show header on hover: their alpha set only as it fades in or out.
local headerAt = 1
local function HeaderFade()
	local want = mouse and 1 or 0
	if headerAt == want then return end
	headerAt = want > headerAt and math.min(1, headerAt + 0.25) or math.max(0, headerAt - 0.2)
	for _, frame in ipairs({ MinimapCluster.ZoneTextButton, MinimapCluster.Tracking, GameTimeFrame, TimeManagerClockButton,
		header }) do frame:SetAlpha(headerAt) end
end
-- LibDBIcon with one copied button.
local lib = { objects = {} }
function lib:GetButtonList() local t = {} for name in pairs(self.objects) do t[#t + 1] = name end return t end
function lib:GetMinimapButton(name) return self.objects[name] end
function lib:ShowOnEnter(name, value)
	local button = self.objects[name]
	button.showOnMouseover = value and true or false
	button.fadeOut:Stop()
	button:SetAlpha(value and 0 or 1)
end
LibStub = setmetatable({}, { __call = function(_, major) return major == "LibDBIcon-1.0" and lib or nil end })
copy = CreateFrame("Button", "LibDBIcon10_LeaPlusCustomIcon_JourneyTrackerMinimapButton", Minimap)
copy:SetSize(31, 31)
copy.fadeOut = { Play = function() end, Stop = function() end, IsPlaying = function() return false end }
lib.objects["LeaPlusCustomIcon_JourneyTrackerMinimapButton"] = copy
lib:ShowOnEnter("LeaPlusCustomIcon_JourneyTrackerMinimapButton", true)
bag = CreateFrame("Frame", "LeaPlusGlobalMinimapCombinedButtonFrame", UIParent)
bag:SetSize(44, 44)
bag:Hide()

local db = ns.db
ns.MarkChatHolders = function() end
for _, name in ipairs({ "IsChatActive", "EditModeActive", "ChatCamImmersive", "OnTaxi" }) do
	ns[name] = function() return false end
end
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.hiddenAlpha = 0
db.mouseover = true
Screenshot = function() end
ns.PadTestBoxHide = function() end
ns.PadTestBox = function(words)
	words = tostring(words)
	if words:find("Move your mouse over", 1, true) or words:find("Right-click the minimap", 1, true) then
		local open = words:find("Right-click", 1, true) and not bagOpen
		if words:find("Right-click", 1, true) then bagOpen = true end
		C_Timer.After(1, function()
			mouse = true
			-- (Shown, then the hidden button taken into it, as it does.)
			if open then
				lib:ShowOnEnter("LeaPlusCustomIcon_JourneyTrackerMinimapButton", false)
				ns.BuildManagedList()
				copy:Hide()
				bag:SetAlpha(0)
				bag:Show()
				copy:Show()
				copy:SetParent(bag)
				for step = 1, 10 do C_Timer.After(step * 0.1, function() bag:SetAlpha(step / 10) end) end
			end
		end)
		C_Timer.After(5, function() mouse = false end)
		C_Timer.After(6.5, function() bag:Hide() end)
	end
end
ns.BumpSettings()
ns.BuildManagedList()
ns.HandleSlash("debug leatrix 3 4 5 6 8")
local log
for _ = 1, 300 / 0.05 do
	now = now + 0.05
	local due = {}
	for i = #timers, 1, -1 do
		if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
	end
	table.sort(due, function(a, b) return a.at < b.at end)
	for _, timer in ipairs(due) do pcall(timer.fn) end
	HeaderFade()
	ns.UpdateFrames(cine, 0.05)
	local watch = ns.TestKit.leatrixWatch
	if watch:IsShown() then watch:GetScript("OnUpdate")(watch, 0.05) end
	log = CinematicDB.leatrixSupportTestLog
	if log and tostring(log[#log]):find("DONE", 1, true) then break end
end
local done, broke
for _, line in ipairs(log or {}) do
	if line:find("DONE: ", 1, true) then done = line end
	if line:find("error", 1, true) and line:find("LeatrixPlusSupportTest.lua:", 1, true) then broke = broke or line end
	if line:find("verdict", 1, true) and not (arg and arg[1] == "log") then print("   | " .. line) end
end
if (arg and arg[1] == "log") or not done or broke then
	for _, line in ipairs(log or {}) do print("   | " .. line) end
end
Check("the test reaches DONE", done ~= nil, done)
Check("no error of its own", broke == nil, broke)
Check("every verdict passes", done ~= nil and done:find(" 0 fail", 1, true) ~= nil, done)
Check("CineMode is back off", cine == false)
local left
for key in pairs(db.frameForce or {}) do left = key end
Check("the player's rows are back", left == nil, left)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
