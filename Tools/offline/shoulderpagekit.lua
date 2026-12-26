-- /cine debug shoulderpage's hands-off page steps on the stand-in (Dev/ShoulderCamTest.lua: setup, page, turning, controlstabs), with
-- pretend timers: each runs to its end with no Lua error, and the checks that need no real layout or camera pass.
--   python -I Tools/offline/run.py Tools/offline/shoulderpagekit.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	local No = function() return false end
	for _, name in ipairs({ "UnitAffectingCombat", "UnitIsAFK", "IsMounted", "UnitIsDeadOrGhost", "IsFlying", "IsSwimming",
		"UnitInVehicle", "UnitCastingInfo", "UnitChannelInfo", "IsMouselooking", "IsMouseButtonDown", "UnitExists", "IsResting", "IsFalling",
		"IsStealthed", "issecretvalue", "IsIndoors", "UnitOnTaxi", "UnitIsDead", "UnitIsUnit" }) do
		_G[name] = No
	end
end)
local now = 100
local timers, tickers = {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
InCombatLockdown = function() return false end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
Screenshot = function() end
-- (Edit Mode as a stand-in: no layouts to read.)
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {} } end
ns.ActiveLayoutName = function() return "Mine" end

local canClick = wow.Methods.Click
wow.Methods.Click = function(self, button)
	local fn = self:GetScript("OnClick")
	if fn then return fn(self, button or "LeftButton") end
	return canClick and canClick(self, button)
end
wow.Methods.GetModelFileID = function() return 1 end
-- (No layout here: each frame somewhere of its own, names as plain words.)
SettingsPanel = CreateFrame("Frame", "SettingsPanel", UIParent)
SettingsPanel:Show()
local spot = 0
wow.Methods.GetLeft = function(self) if not self._at then spot = spot + 200 self._at = spot end return self._at end
wow.Methods.GetRight = function(self) return self == (SettingsPanel or UIParent) and 1e9 or self:GetLeft() + 50 end
ns.MakeLazyPages("test", { { canvas = ns.settingsCanvases["Shoulder Cam"] } })
ns.MakeLazyPages("test", { { canvas = ns.settingsCanvases["Controls"] } })
-- (The game's own OnShow and frames: a Controls tab picked shows, and its picture's loop runs. None here.)
ns.settingsCanvases["Controls"]:Show()
local tabs = { ns.controlsPage.turning, ns.headSwayTab, ns.mouseLookTab, ns.wheelZoomTab }
local pickTab = ns.controlsPage.Pick
ns.controlsPage.Pick = function(tab)
	pickTab(tab)
	local host = ns.controlsPage.hosts[tab]
	host:Show()
	if tabs[tab] then host:GetScript("OnShow")(host) end
end
C_Timer.NewTicker(0.1, function()
	for _, T in ipairs(tabs) do
		for _, child in ipairs(T.picture.Playing() and { T.picture:GetChildren() } or {}) do
			if child:IsShown() and child:GetScript("OnUpdate") then child:GetScript("OnUpdate")(child, 0.1) end
		end
	end
end)
-- (The picture's own loop: a frame each tenth of a second while it's shown.)
local mover = ns.shoulderCamPage.view.mover
C_Timer.NewTicker(0.1, function()
	if mover:IsShown() then mover:GetScript("OnUpdate")(mover, 0.1) end
end)
-- (Popups an earlier test left open: ours closed as a run starts, the game's own kept.)
for i, which in ipairs({ "CINEMATIC_GAME_SETTING", "RESURRECT" }) do
	_G["StaticPopup" .. i] = CreateFrame("Frame", "StaticPopup" .. i, UIParent)
	_G["StaticPopup" .. i].which = which
	_G["StaticPopup" .. i]:Show()
end
ns.TestKitRun("shoulderpage 1 3 4 5")
Check("our popup closed, the game's kept", not StaticPopup1:IsShown() and StaticPopup2:IsShown())
Advance(120)
local log = CinematicDB.shoulderPageTestLog or ns.db.shoulderPageTestLog
Check("the run ended", Has(log, "DONE: ") ~= nil, log and log[#log])
Check("no Lua error", Has(log, "Lua error") == nil, Has(log, "Lua error"))
for _, words in ipairs({ "your character is drawn in the picture", "you stand left of the middle", "dragged past the middle and lower",
	"Turning's settings off with its own tab", "none on the Shoulder Cam's page",
	"models: innkeeper", "Mouse: on, its picture plays", "Wheel: on, its picture plays", "Mouse, %+ More open: nothing over",
	"Action picked: its places on a line" }) do
	Check(words, Has(log, "verdict PASS.*" .. words) ~= nil, Has(log, words))
end
print(fails == 0 and "ALL PASS" or (fails .. " failed"))
if arg and arg[2] == "log" then for _, line in ipairs(log or {}) do print(line) end end
if fails > 0 then os.exit(1) end
-- luacheck: pop
