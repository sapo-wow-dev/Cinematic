-- Leatrix Plus's Show header on hover beside our minimap header rows
-- (offline, Lua 5.1), from the worktree or the repo root:
--   python -I Tools/offline/run.py Tools/offline/leatrixheader.lua < /dev/null
-- With that option on it keeps the zone's name, tracking, calendar, clock and
-- its own header bar at alpha 0 till the mouse is on the map, setting them
-- only while its own fade runs. Our fade multiplies a frame's own alpha only
-- where it follows it: after CineMode they must be back at 0, not at full,
-- and stay hidden in CineMode. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local F = dofile("Tools/style-lab/frames.lua")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local now, timers, mouse, cine = 100, {}, false, false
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
	GetMouseFoci = function() return {} end
	GetCursorPosition = function() return 900, 100 end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	GetUIPanel = GetUIPanel or function() return nil end
	-- (The game's header, there before any addon.)
	MinimapCluster = CreateFrame("Frame", "MinimapCluster", UIParent)
	MinimapCluster.ZoneTextButton = CreateFrame("Button", "MinimapZoneTextButton", MinimapCluster)
	MinimapCluster.Tracking = CreateFrame("Frame", nil, MinimapCluster)
	GameTimeFrame = CreateFrame("Button", "GameTimeFrame", MinimapCluster)
	MinimapCluster.Tracking.Background = MinimapCluster.Tracking:CreateTexture()
	TimeManagerClockButton = CreateFrame("Button", "TimeManagerClockButton", MinimapCluster)
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "Leatrix_Plus" end)
	rawset(_G, "LeaPlusDB", { EnhanceXPBar = "On", XPBarShowBar = "On", MinimapModder = "On", SquareMinimap = "On",
		HideMiniAddonButtons = "On", MinimapButtonBag = "On", MiniHeaderTheme = 2, MiniHeaderOnHover = "On" })
end)
Minimap.GetZoom, Minimap.SetZoom = function() return 0 end, function() end
Minimap.GetZoomLevels = function() return 3 end
local db = ns.db
ns.MarkChatHolders = function() end
for _, name in ipairs({ "IsChatActive", "EditModeActive", "ChatCamImmersive", "OnTaxi" }) do
	ns[name] = function() return false end
end
ns.IsCineModeOn = function() return cine end
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.hiddenAlpha = 0
local bar = CreateFrame("Frame", nil, Minimap)
bar:SetSize(200, 26)
-- (Its Glass theme: no background. Told by the tracking button's anchor.)
bar.GetBackdrop = function() return { edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark" } end
MinimapCluster.Tracking:SetPoint("CENTER", bar, "LEFT", 12, 0)
local PARTS = { { "zone name", MinimapCluster.ZoneTextButton }, { "tracking", MinimapCluster.Tracking },
	{ "calendar", GameTimeFrame }, { "clock", TimeManagerClockButton }, { "its header bar", bar } }
local function Theirs(alpha) for _, part in ipairs(PARTS) do part[2]:SetAlpha(alpha) end end
local function Run(seconds)
	for _ = 1, seconds / 0.05 do
		now = now + 0.05
		for i = #timers, 1, -1 do
			if timers[i].at <= now then pcall(table.remove(timers, i).fn) end
		end
		ns.UpdateFrames(cine, 0.05)
	end
end
local function Each(label, want)
	for _, part in ipairs(PARTS) do
		local alpha = part[2]:GetAlpha()
		Check(label .. ": " .. part[1], math.abs(alpha - want) < 0.02, ("%.2f, wanted %.2f"):format(alpha, want))
	end
end
Theirs(0) -- (as it starts, at login)
ns.BumpSettings()
ns.BuildManagedList()
Run(2)
local faded = 0
for _, part in ipairs(PARTS) do if ns.IsFaded(part[2]) then faded = faded + 1 end end
Check("all five are on our rows", faded == #PARTS, faded)
Each("before CineMode, mouse away", 0)
Check("the square behind tracking goes with its button", not MinimapCluster.Tracking.Background._ignore)
cine = true
Run(4)
Each("in CineMode", 0)
cine = false
Run(6)
Each("after CineMode, mouse away", 0)
Theirs(1) -- (the mouse on the map: its fade ends at full)
Run(1)
Each("mouse on the map", 1)
-- Into CineMode as it's up; its own fade out runs while ours has them hidden.
cine = true
Run(4)
Each("in CineMode, the mouse just away", 0)
for step = 9, 0, -1 do Theirs(step / 10) end
Each("its fade out under ours", 0)
cine = false
Run(6)
Each("after CineMode, its fade out done meanwhile", 0)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
