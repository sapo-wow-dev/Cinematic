-- The dark squares behind the minimap header's buttons go with their button's
-- row, not the "Minimap header" row (offline, Lua 5.1), from the repo root:
--   python -I Tools/offline/run.py Tools/offline/headersquare.lua < /dev/null
-- 2026-12-19, a player: header row kept, tracking button hidden, and an empty
-- square stayed beside the minimap. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local F = dofile("Tools/style-lab/frames.lua")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local now, timers, cine = 100, {}, false
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(w)
	F.Install(w)
	w.Methods.IsIgnoringParentAlpha = function(self) return self._ignore or false end
	w.Methods.SetIgnoreParentAlpha = function(self, on) self._ignore = on and true or false end
	w.Methods.GetEffectiveAlpha = function(self)
		local alpha, frame = self:GetAlpha(), self
		while frame and not frame._ignore do
			frame = frame:GetParent()
			if frame then alpha = alpha * frame:GetAlpha() end
		end
		return alpha
	end
	w.Methods.IsMouseOver = function() return false end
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
	-- (The game's header: the zone's bar, the tracking button and the calendar, each with its dark square.)
	MinimapCluster = CreateFrame("Frame", "MinimapCluster", UIParent)
	MinimapCluster.ZoneTextButton = CreateFrame("Button", "MinimapZoneTextButton", MinimapCluster)
	MinimapCluster.ZoneTextButton.StateTexture = MinimapCluster.ZoneTextButton:CreateTexture()
	MinimapCluster.Tracking = CreateFrame("Frame", nil, MinimapCluster)
	MinimapCluster.Tracking.Background = MinimapCluster.Tracking:CreateTexture()
	GameTimeFrame = CreateFrame("Button", "GameTimeFrame", MinimapCluster)
	GameTimeFrame.Background = GameTimeFrame:CreateTexture()
	TimeManagerClockButton = CreateFrame("Button", "TimeManagerClockButton", MinimapCluster)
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
local function Run(seconds)
	for _ = 1, seconds / 0.05 do
		now = now + 0.05
		for i = #timers, 1, -1 do
			if timers[i].at <= now then pcall(table.remove(timers, i).fn) end
		end
		ns.UpdateFrames(cine, 0.05)
	end
end
local squares = { tracking = MinimapCluster.Tracking.Background, calendar = GameTimeFrame.Background }
local ROWS = { tracking = "minimaptracking", calendar = "minimapcalendar" }
-- header, buttons: that row stays up in CineMode (true) or hides (false).
local function Case(label, header, buttons)
	cine = false
	Run(4)
	db.cineShow = db.cineShow or {}
	db.frameRules, db.rowFollow = {}, {}
	db.cineShow.minimap, db.cineShow.minimapzone = true, true
	db.cineShow.minimapheader = header
	db.cineShow.minimaptracking, db.cineShow.minimapcalendar = buttons, buttons
	ns.BumpSettings()
	ns.BuildManagedList()
	cine = true
	Run(6)
	local want = buttons and 1 or 0
	for name, square in pairs(squares) do
		local button = name == "tracking" and MinimapCluster.Tracking or GameTimeFrame
		Check(label .. ": the " .. name .. " button " .. (buttons and "stays" or "is gone"),
			math.abs(button:GetAlpha() - want) < 0.02, ("%s %.2f"):format(ROWS[name], button:GetAlpha()))
		local alpha = square:GetEffectiveAlpha()
		Check(label .. ": its square with it", math.abs(alpha - want) < 0.02,
			("%s effective %.2f, wanted %d"):format(name, alpha, want))
	end
	local bar = MinimapCluster.ZoneTextButton.StateTexture:GetAlpha()
	Check(label .. ": the zone's bar by the header row", math.abs(bar - (header and 1 or 0)) < 0.02, ("%.2f"):format(bar))
end
Case("header kept, buttons hidden", true, false)
Case("header hidden, buttons kept", false, true)
Case("all hidden", false, false)
Case("all kept", true, true)

-- Minimap Style's Hide > Zone bar in CineMode (2026-12-25): the zone's name went
-- and its bar stayed, its art ignoring its hidden button's alpha while anything
-- is faded. Hidden whatever the header row says; the clock as without it.
local zone = MinimapCluster.ZoneTextButton
local art = zone.StateTexture
local function Bar(label, want)
	local alpha = art:GetEffectiveAlpha()
	Check(label, math.abs(alpha - want) < 0.02, ("bar effective %.2f, ignoring its button %s, wanted %d"):format(
		alpha, tostring(art:IsIgnoringParentAlpha()), want))
end
local function Tick(on)
	db.mmHideZoneBar = on
	ns.BumpSettings()
	ns.RefreshMinimapStyle()
end
db.styleGeneral, db.minimapStyle = true, true
for _, header in ipairs({ true, false }) do
	local row = header and "header row kept" or "header row hidden"
	Tick(false)
	db.cineShow.minimapclock = true
	Case("zone bar not ticked, " .. row, header, false)
	local clock = TimeManagerClockButton:GetEffectiveAlpha()
	Tick(true)
	Bar("zone bar ticked in CineMode, " .. row .. ": gone at once", 0)
	Run(3)
	Bar("...and still gone 3 s on", 0)
	Check("...the zone's name too", zone:GetAlpha() < 0.02, zone:GetAlpha())
	Check("...the clock as before", math.abs(TimeManagerClockButton:GetEffectiveAlpha() - clock) < 0.02, clock)
	cine = false
	Run(4)
	Bar("...gone out of CineMode", 0)
	Tick(false)
	Run(1)
	Bar("...unticked out of CineMode: back", 1)
	Tick(true)
	cine = true
	Run(6)
	Bar("ticked first, then CineMode, " .. row .. ": gone", 0)
	Tick(false)
	Run(1)
	Bar("...unticked in CineMode: as its row says", header and 1 or 0)
	cine = false
	Run(4)
	Bar("...and back out of CineMode", 1)
end
db.minimapStyle = false
ns.RefreshMinimapStyle()

-- The in-game step (uncoveredcheck squares) run here first, its textures as the
-- game's: no GetEffectiveAlpha (run q26ae stopped on that).
for _, square in pairs(squares) do
	square.GetEffectiveAlpha = false
	square.IsVisible = function() return true end
end
local step
for _, each in ipairs(ns.TestKit.Has("uncoveredcheck").steps) do
	if each.key == "squares" then step = each end
end
ns.TestSteps.Cine = function() cine = true Run(3) return true end -- (its settle, as in game)
local verdicts, bad = 0, 0
local ok, err = pcall(step.run, {
	Set = function(_, key, value)
		db[key] = value
		ns.BumpSettings()
		ns.BuildManagedList()
	end,
	Sleep = function(_, seconds) Run(seconds) end,
	Verdict = function(_, pass, text)
		verdicts = verdicts + 1
		if not pass then bad = bad + 1 print("  " .. text) end
	end,
	Log = function(_, text) print(text) end,
	Shot = function() end,
})
Check("the in-game step runs through", ok, err)
Check("...judging both squares both ways, all passing", verdicts == 4 and bad == 0, verdicts .. " verdicts, " .. bad .. " bad")

-- And the zone bar's (minimapsquare zonecine).
step, verdicts, bad = nil, 0, 0
for _, each in ipairs(ns.TestKit.Has("minimapsquare").steps) do
	if each.key == "zonecine" then step = each end
end
ok, err = pcall(step.run, {
	Set = function(_, key, value)
		db[key] = value
		ns.BumpSettings()
		ns.BuildManagedList()
	end,
	Sleep = function(_, seconds) Run(seconds) end,
	Verdict = function(_, pass, text)
		verdicts = verdicts + 1
		if not pass then bad = bad + 1 print("  " .. text) end
		return pass
	end,
	Log = function(_, text) print(text) end,
	Shot = function() end,
	Skip = function(_, why) print("  skipped: " .. why) end,
})
Check("the zone bar's in-game step runs through", ok, err)
Check("...all five verdicts passing", verdicts == 5 and bad == 0, verdicts .. " verdicts, " .. bad .. " bad")
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
