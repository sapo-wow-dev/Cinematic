-- followtest's steps beside, chain and combattext (Dev/FollowHudTest.lua), run whole
-- before they're queued (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/followhudsteps.lua [forever|retail] < /dev/null
-- The addon and its dev tests loaded, the real follower run every frame, on stand-in
-- frames that have places: the game's stack (its frames on top of each other, the cast bar
-- topmost, put there as it's shown), two game layouts and the player's own, a cast started
-- as the step asks for one, and the game's combat text as the source has it.
-- Checked: every step ends with no Lua error and no FAIL, the scratch layout gone and the
-- player's back; and each step says so when what it's for is broken (the bar's place not
-- worked out from the stack, the hidden bar left out of its chain, the text not followed).
-- luacheck: push ignore 111 112 113 121 122 142 143 212 431
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local follow = ns.ShoulderFollowStep
local W, H = 2867, 1200
local now, fails = 1000, 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local timers, tickers, watch = {}, {}, nil
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
InCombatLockdown = function() return false end
ns.IsCineModeOn = function() return false end
Cinematic_ToggleCineMode = function() end
ns.PadTestBox, ns.PadTestBoxHide, Screenshot = function() end, function() end, function() end
ns.ShoulderCamUnlocked = function() return true end
ns.FeatureYieldedTo = function() return false end
local Setting = ns.Setting
ns.Setting = function(key, ...) if key == "shoulderCam" then return true end return Setting(key, ...) end
ns.SettingsChanged, ns.SaveProfile, ns.ApplyShoulderCam, ns.ShoulderUpdateFollow = function() end, function() end, function() end,
	function() ns.CombatTextFollow.Update() end
ns.SetOnUpdate = function(_, fn) watch = fn end
EditModeManagerFrame = { IsEditModeActive = function() return false end, IsShown = function() return false end }
GetCameraZoom = function() return 8 end
UnitIsUnit = function() return false end
rawset(UIParent, "GetWidth", function() return W end)
rawset(UIParent, "GetHeight", function() return H end)
rawset(WorldFrame, "GetWidth", function() return W end)
rawset(WorldFrame, "GetHeight", function() return H end)
for _, parent in ipairs({ UIParent, WorldFrame }) do
	rawset(parent, "GetEffectiveScale", function() return 1 end)
	rawset(parent, "Edges", function() return 0, 0, W, H end)
end
local cvars = { cameraFov = "90", nameplateShowSelf = "0", enableFloatingCombatText = "0" }
GetCVar = function(name)
	if name == "test_cameraOverShoulder" then return ns.db.shoulderCamSide == "left" and "-1.7" or "1.7" end
	return cvars[name] or "0"
end
SetCVar = function(name, value) cvars[name] = tostring(value) end
hooksecurefunc = function(a, b, c)
	if type(a) ~= "table" or type(a[b]) ~= "function" then return end
	local orig = a[b]
	a[b] = function(...) orig(...) c(...) end
end

-- A frame with a place, by its first point.
local function Placed(name, width, height)
	local f = CreateFrame("Frame")
	f.w, f.h, f.up, f.points = width, height, true, {}
	f.UnitFrame, f.namePlateUnitToken = false, false -- (not a nameplate: the stand-in's stub says yes)
	function f.GetName() return name end
	function f.ClearAllPoints(self) self.points = {} end
	function f.SetPoint(self, point, to, toPoint, x, y)
		-- (The game's layout gives no frame: SetPoint("BOTTOM", x, y), on its parent.)
		if type(to) == "number" then to, toPoint, x, y = self:GetParent(), point, to, toPoint end
		self.points[#self.points + 1] = { point, to or UIParent, toPoint or point, x or 0, y or 0 }
	end
	function f.GetNumPoints(self) return #self.points end
	function f.GetPoint(self, i) return unpack(self.points[i or 1] or {}) end
	function f.Edges(self)
		local p = self.points[1]
		if not p then return nil end
		local l, b, r, t = p[2]:Edges()
		if not l then return nil end
		local function At(where, left, bottom, right, top)
			return where:find("LEFT") and left or where:find("RIGHT") and right or (left + right) / 2,
				where:find("TOP") and top or where:find("BOTTOM") and bottom or (bottom + top) / 2
		end
		local x, y = At(p[3], l, b, r, t)
		local ox, oy = At(p[1], 0, 0, self.w, self.h)
		x, y = x + p[4] - ox, y + p[5] - oy
		return x, y, x + self.w, y + self.h
	end
	function f.GetRect(self)
		local l, b = self:Edges()
		if l then return l, b, self.w, self.h end
	end
	function f.GetCenter(self)
		local l, b, r, t = self:Edges()
		if l then return (l + r) / 2, (b + t) / 2 end
	end
	function f.IsVisible(self) return self.up end
	function f.IsShown(self) return self.up end
	function f.Show(self) self.up = true if self.Shown then self:Shown() end end
	function f.Hide(self) self.up = false end
	function f.GetAlpha() return 1 end
	function f.GetEffectiveAlpha() return 1 end
	function f.GetEffectiveScale() return 1 end
	function f.IsProtected() return false end
	function f.GetParent() return UIParent end
	_G[name] = f
	return f
end
for _, name in ipairs({ "CastingBarFrame", "GamepadPlayerCastingBarFrame", "CinematicPersonalResource", "SwingTimerOffHandFrame",
	"SwingTimerRangedFrame", "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer",
	"SpellActivationOverlayFrame", "SpellActivationOverlayContainerFrame", "LossOfControlFrame", "CinematicRangeHint" }) do
	rawset(_G, name, false)
end
local container = Placed("BottomManagedFrameContainer", 573, 202)
container.spacing = 10
container:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 35)
local swing = Placed("SwingTimerMainHandFrame", 426, 30)
local bar, prd, mine = Placed("PlayerCastingBarFrame", 208, 11), Placed("PersonalResourceDisplayFrame", 200, 40), Placed("PlayerFrame", 232, 100)
local art = Placed("FakeArtHolder", 232, 100)
art:SetPoint("CENTER", mine, "CENTER", 0, 0)
art.FrameTexture = Placed("FakeArt", 198, 71)
art.FrameTexture:SetPoint("CENTER", mine, "CENTER", 0, 0)
mine.PlayerFrameContainer = art
bar.up, bar.unit, bar.isBottomManagedFrame, bar.bottomPadding = false, "player", true, 8
function bar.IsEventRegistered() return true end
function bar.IsInDefaultPosition(self) return self.default end
-- (The game's stack: its bottom 18 over what's shown, as it comes up.)
local stackGap = 18
function bar.Shown(self)
	if not self.default then return end
	self:ClearAllPoints()
	self:SetPoint("BOTTOM", container, "TOP", 0, stackGap)
end

-- Two game layouts, and the player's own, which is on.
Constants = { EditModeConsts = { EditModeMaxLayoutsPerType = 5 } }
Enum.EditModeLayoutType = { Account = 1 }
Enum.EditModeSystem = { CastBar = 1, UnitFrame = 3, PersonalResourceDisplay = 25 }
Enum.EditModeCastBarSetting = { BarSize = 0 }
Enum.EditModePersonalResourceDisplaySetting = { BarWidth = 12 }
local function Preset(name)
	return { layoutName = name, layoutType = 0, systems = {
		{ system = 1, isInDefaultPosition = true, settings = { { setting = 0, value = 0 } }, anchorInfo = {} },
		{ system = 25, isInDefaultPosition = true, settings = { { setting = 12, value = 5 } },
			anchorInfo = { point = "BOTTOM", relativeTo = "UIParent", relativePoint = "BOTTOM", offsetX = -410, offsetY = 380 } } } }
end
EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function() return { Preset("Modern"), Preset("Classic") } end }
local info = { activeLayout = 3, layouts = { { layoutName = "Mine", layoutType = 1, systems = Preset("").systems } } }
local function CopyOf(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, each in pairs(v) do out[k] = CopyOf(each) end
	return out
end
local function Active()
	return info.activeLayout <= 2 and Preset(info.activeLayout == 1 and "Modern" or "Classic") or info.layouts[info.activeLayout - 2]
end
C_EditMode = { GetLayouts = function() return CopyOf(info) end, SaveLayouts = function(new) info.layouts = CopyOf(new.layouts) end,
	SetActiveLayout = function(index)
		info.activeLayout = index
		for _, system in ipairs(Active().systems) do
			local a = system.anchorInfo
			if system.system == 25 then
				prd.w = 100 + system.settings[1].value * 20
				prd:ClearAllPoints()
				prd:SetPoint(a.point, UIParent, a.relativePoint, a.offsetX, a.offsetY)
			else
				bar.default = system.isInDefaultPosition
				bar.w = 208 * (1 + system.settings[1].value / 10)
				bar:ClearAllPoints()
				if bar.default then bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
				else bar:SetPoint(a.point, _G[a.relativeTo], a.relativePoint, a.offsetX, a.offsetY) end
			end
		end
		mine:ClearAllPoints()
		mine:SetPoint("BOTTOM", UIParent, "BOTTOM", -416, 250)
		swing:ClearAllPoints()
		swing:SetPoint("TOP", container, "TOP", 0, 0)
	end }
ns.ActiveLayoutName = function() return Active().layoutName end
ns.UnshrinkForLayout = nil

-- The game's combat text (CombatText.lua: a pool, each text put again every frame).
CombatTextUtil = { StandardScroll = function(_, value) return value.startX, value.yPos + 1 end }
CombatText = { activeFontStrings = {}, all = {} }
function CombatText.GetRegions(self) return unpack(self.all) end
-- (A frame has an alpha: Style/SelfTextStyle.lua hides the game's while ours draw, on by default since v2.1.57.)
function CombatText.GetAlpha(self) return self.alpha or 1 end
function CombatText.SetAlpha(self, alpha) self.alpha = alpha end
function CombatText.AddMessage(self, _, scroll)
	local text
	for _, each in ipairs(self.all) do if each.free then text = each end end
	if not text then
		text = Placed("CombatTextLine" .. #self.all, 100, 20)
		function text.GetObjectType() return "FontString" end
		function text.AdjustPointsOffset(t, x, y) t.points[1][4], t.points[1][5] = t.points[1][4] + x, t.points[1][5] + y end
		self.all[#self.all + 1] = text
	end
	text.free, text.scrollFunction, text.scrollTime, text.startX, text.yPos = false, scroll, 0, W / 2, 400
	text:ClearAllPoints()
	text:SetPoint("TOP", WorldFrame, "BOTTOMLEFT", text.startX, text.yPos)
	table.insert(self.activeFontStrings, text)
end
local function TextTick(dt)
	for i = #CombatText.activeFontStrings, 1, -1 do
		local text = CombatText.activeFontStrings[i]
		text.scrollTime = text.scrollTime + dt
		if text.scrollTime > 1.9 then
			text.free = true
			table.remove(CombatText.activeFontStrings, i)
		else
			local x, y = text.scrollFunction(CombatText, text)
			text.yPos = y
			text:ClearAllPoints()
			text:SetPoint("TOP", WorldFrame, "BOTTOMLEFT", x, y)
		end
	end
end

-- (The stack laid out in its own update, after MarkDirty: what's in it back on its own place.)
local layDirty, layJust, late = false, false, false
function swing.GetParent() return container end
function swing.IsInDefaultPosition() return true end
function container.Layout()
	swing:ClearAllPoints()
	swing:SetPoint("TOP", 0, 0)
end
function container.MarkDirty() layDirty = true end
-- (stuck: the bar stays up once the cast is over.)
local casting, stuck = false, false
UnitCastingInfo = function() return casting and "Heal" or nil end
UnitChannelInfo = function() return nil end
local self, hideAt = { Hide = function() end }, nil
local function Advance(seconds)
	for _ = 1, math.floor(seconds * 60) do
		now = now + 1 / 60
		if hideAt and now >= hideAt then
			hideAt, casting = nil, false
			if not stuck then bar:Hide() end
		end
		TextTick(1 / 60)
		layJust = layDirty
		if layDirty then layDirty = false container:Layout() end
		-- (late: our loop, asleep, comes back a frame after the one that woke it.)
		if not (late and layJust and not (ns.perfOld and ns.perfOld.shoulderSleep)) then follow(self, 1 / 60) end
		if watch then watch() end
		for i = #timers, 1, -1 do
			if timers[i] and timers[i].at <= now then table.remove(timers, i).fn() end
		end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
	end
end
local function Find(pattern)
	for _, line in ipairs(CinematicDB.followTestLog or {}) do if line:find(pattern) then return line end end
end
-- One step, run whole; broken: a word each of its FAILs must have one of, else none may fail.
local function Step(name, label, broken)
	C_EditMode.SetActiveLayout(3)
	bar.up, stackGap = false, 18
	local side, cast = ns.db.shoulderCamSide, false
	ns.TestKitRun("followtest " .. name)
	for _ = 1, 60 do
		Advance(1)
		local run = ns.TestKit.Running()
		if not run or run.stopped then break end
		if name:find("beside") and not cast and not bar.up and not hideAt and watch then
			if broken == "came up" then stackGap = 30 end
			cast = true
			bar:Show()
			hideAt = now + 10 -- (Hearthstone's: still up as the next step begins, run q0329)
			casting = true
			wow.Fire("UNIT_SPELLCAST_START", "player")
		end
	end
	local done, failed = Find("DONE: "), Find("verdict FAIL")
	local ok = done ~= nil and not Find("Lua error") and #info.layouts == 1 and info.activeLayout == 3
		and not Find("SKIP") and (cvars.nameplateShowSelf == "0") and ns.db.shoulderCamSide == side
	if broken then ok = ok and failed ~= nil and failed:find(broken) ~= nil else ok = ok and not failed end
	if not ok and arg and arg[2] == "log" then for _, line in ipairs(CinematicDB.followTestLog) do print(line) end end
	Check(("followtest %s, %s"):format(name, label), ok, Find("Lua error") or failed or Find("SKIP") or done or "never ended")
	local run = ns.TestKit.Running()
	if run and not run.stopped then ns.TestKitRun("followtest") Advance(1) end
	for _, each in ipairs(tickers) do each.cancelled = true end
	tickers, timers, watch, hideAt = {}, {}, nil, nil
end
Step("beside", "as built")
Step("beside", "the game puts the bar elsewhere", "came up")
Step("chain", "as built")
Step("beside chain", "one after the other, the cast still going")
stuck = true
Step("beside chain", "the bar left up after the cast")
stuck = false
local Comes = ns.ShoulderSide.Comes
ns.ShoulderSide.Comes = function() return false end
Step("beside", "the hidden bar left out", "didn't move")
Step("chain", "the hidden bar left out", "with the bar hidden")
ns.ShoulderSide.Comes = Comes
Step("combattext", "as built")
if client == "retail" then
	local Update = ns.CombatTextFollow.Update
	ns.CombatTextFollow.Update = function() end
	Step("combattext", "never turned on", "ticked mid%-session")
	ns.CombatTextFollow.Update = Update
end
-- The stack laid out again, its swing timer the lowest and the drop stopped by the bars: no frame
-- moves; and the step says so if one dips (the floor worked out before it's back over, as it was).
swing.isBottomManagedFrame = true
local tilt = ns.ShoulderTilt
local Edge = { GetLeft = function(f) return (f:Edges()) end, GetBottom = function(f) return (select(2, f:Edges())) end,
	GetRight = function(f) return (select(3, f:Edges())) end, GetTop = function(f) return (select(4, f:Edges())) end }
for _, f in ipairs({ swing, bar, prd }) do for k, fn in pairs(Edge) do f[k] = fn end end
tilt.BarsTop = function() return 180 end
tilt.k, tilt.height, tilt.Drop = 1, 1, function() return 20 end
function CombatText.GetAlpha() return 1 end
function CombatText.SetAlpha() end
local State = ns.ShoulderDriveState -- (asleep whenever it may be: no driver in this stand-in)
ns.ShoulderDriveState = function()
	local state = State()
	state.asleep = not (ns.perfOld and ns.perfOld.shoulderSleep)
	return state
end
Step("dips", "as built")
late = true
Step("dips", "woken a frame late", "our loop asleep: no frame drawn off")
late = false
local Room = tilt.Room
tilt.Room = function(frames, applied, gap) return Room(frames, applied, gap) + (layJust and 10 or 0) end
Step("dips", "a frame that dips", "our loop awake, as in a fight: no frame drawn off")
tilt.Room = Room
print(fails == 0 and "followhudsteps: all passed" or ("followhudsteps: %d FAILED"):format(fails))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
