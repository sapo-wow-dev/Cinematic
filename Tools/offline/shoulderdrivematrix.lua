-- The Shoulder Cam's update loop(s) through every change that moves it (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-02-shoulder-driver.md):
--   python -I Tools/offline/run.py Tools/offline/shoulderdrivematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/shoulderdrivematrix.lua forever --base 9348222
-- The addon loaded offline; its Shoulder Cam loops (the poller and the
-- follower before 2026-12-02, the one driver since) run each frame as the
-- game would, while shown, at 60 frames a second. Settled over your
-- shoulder for 2 s, then one change: none, a zoom, a shoulder swap, yourself
-- targeted (a pause) and cleared, the offset set by someone else (with the
-- game's CVAR_UPDATE, or with none), an NPC's window open and closed (the
-- talk turn), an enemy targeted (the turn to it), Edit Mode opened; with
-- Frames follow you on (a cast bar) or off. Each cell: the offset, the talk
-- turn's and the target turn's strength and the cast bar's place across at
-- set frames after the change (1, 2, 5, 15, 30, 60, 120, 240, 480). The
-- driver resting must change none of them, but where nothing tells it: the
-- offset set from outside with no event is caught at its next look (POLL,
-- 0.2 s; at rest its RestLook, 0.5 s, since 2026-12-03) rather than the next frame.
-- Then (the driver only): what it reads and writes a second standing still.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local cvars, reads, formats = {}, 0, 0
local clock, zoom, target = 1000, 8, nil
-- (The game's GetTime is in whole milliseconds (every time in run q16a4's DRIVE lines);
-- its timers run on the finer clock. inMs: the same here. Cut down, not rounded: a guess.)
local frameTime, inMs = 1 / 60, false
local earlyBy = 0 -- (a timer this much before its time, seconds)
local named, loopFrames = {}, {}
local timers, timerSeq = {}, 0
local function Install(_, ns)
	-- (Real timers and hooks, as camerarestmatrix.lua's: the driver rests on a
	-- timer between looks since 2026-12-03, and a zoom (CameraZoomOut, hooked)
	-- wakes it. Timers run in time order by Tick, below.)
	-- (Only the Camera/ files' timers: the others did nothing here before,
	-- and some need what this test doesn't set up.)
	local function Timer(delay, fn, every, times)
		local info = type(fn) == "function" and debug.getinfo(fn, "S")
		if not (info and info.source and info.source:find("Camera[/\\]")) then
			return { Cancel = function() end, IsCancelled = function() return true end }
		end
		timerSeq = timerSeq + 1
		local t = { at = clock + math.max((delay or 0) - earlyBy, 0), fn = fn, every = every, times = times, seq = timerSeq }
		function t.Cancel(self) self.cancelled = true end
		function t.IsCancelled(self) return self.cancelled == true end
		timers[#timers + 1] = t
		return t
	end
	C_Timer = {
		After = function(delay, fn) Timer(delay, fn) end,
		NewTimer = function(delay, fn) return Timer(delay, fn) end,
		NewTicker = function(every, fn, times) return Timer(every, fn, every, times) end,
	}
	hooksecurefunc = function(a, b, c)
		local tbl, key, fn = _G, a, b
		if c ~= nil then tbl, key, fn = a, b, c end
		local orig = tbl[key]
		if type(orig) ~= "function" then return end
		rawset(tbl, key, function(...)
			local r1, r2, r3 = orig(...)
			fn(...)
			return r1, r2, r3
		end)
	end
	rawset(_G, "CameraZoomIn", function(n) zoom = math.max(0, zoom - (n or 1)) end)
	rawset(_G, "CameraZoomOut", function(n) zoom = zoom + (n or 1) end)
	GetCVar = function(name) reads = reads + 1 return cvars[name] or "0" end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	GetTime = function() return inMs and math.floor(clock * 1000) / 1000 or clock end
	GetCameraZoom = function() return zoom end
	UnitExists = function(unit)
		if unit == "target" then return target ~= nil end
		return unit == "npc" or unit == "player"
	end
	UnitCanAttack = function() return target == "enemy" end
	UnitIsUnit = function(a, b)
		if target ~= "self" then return a == b end
		return a == b or (a == "target" and b == "player") or (a == "player" and b == "target")
	end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitGUID = function(unit) return unit == "npc" and "Creature-0-0-0-0-1234-0" or nil end
	UnitOnTaxi = function() return false end
	IsMounted = function() return false end
	IsIndoors = function() return false end
	GetShapeshiftFormID = function() return nil end
	UnitCastingInfo = function() return nil end
	GetUnitSpeed = function() return 0 end
	IsMouseButtonDown = function() return false end
	GetCursorPosition = function() return 960, 540 end
	EditModeManagerFrame = nil
	-- (Each Shoulder Cam loop and the frame it's on.)
	setmetatable(ns, { __newindex = function(t, k, v)
		if k == "Profiled" then
			rawset(t, k, function(name, fn)
				local wrapped = v(name, fn)
				named[wrapped] = name
				return wrapped
			end)
		elseif k == "SetOnUpdate" then
			rawset(t, k, function(frame, fn, ...)
				local name = fn and named[fn]
				if name == "Shoulder Cam poller" or name == "Shoulder Cam follower" or name == "Shoulder Cam driver" then
					local seen = false
					for _, f in ipairs(loopFrames) do if f == frame then seen = true end end
					if not seen then loopFrames[#loopFrames + 1] = frame end
				end
				return v(frame, fn, ...)
			end)
		else
			rawset(t, k, v)
		end
	end })
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
-- luacheck: pop
assert(#loopFrames > 0, "no Shoulder Cam loop found")
local editOpen = false
rawset(_G, "EditModeManagerFrame", { IsEditModeActive = function() return editOpen end,
	IsShown = function() return editOpen end, IsVisible = function() return editOpen end,
	HookScript = function(self, script, fn) self[script] = fn end })
wow.Fire("PLAYER_ENTERING_WORLD")
-- (Every Show in row on here: the Shoulder Cam's, the talk turn's and the target turn's.)
ns.RowOnNow = function() return true end
-- (No mouse on the camera, no camera input: the way back in doesn't wait for you.)
ns.IsMouseOnCamera = function() return false end
ns.GetLastCameraInput = function() return -1000 end

-- A stand-in cast bar with real points (as shoulderfollowmatrix.lua's).
local cast = { name = "PlayerCastingBarFrame", n = 0, pts = {} }
function cast.GetName(self) return self.name end
function cast.GetNumPoints(self) return self.n end
function cast.GetPoint(self, i)
	local p = i <= self.n and self.pts[i]
	if p then return p[1], p[2], p[3], p[4], p[5] end
end
function cast.ClearAllPoints(self) self.n = 0 end
function cast.SetPoint(self, point, to, toPoint, x, y)
	self.n = self.n + 1
	local p = self.pts[self.n] or {}
	self.pts[self.n] = p
	p[1], p[2], p[3], p[4], p[5] = point, to, toPoint, x or 0, y or 0
end
function cast.IsProtected() return false end
function cast.IsShown() return true end
function cast.IsVisible() return true end
function cast.GetEffectiveScale() return 1 end
function cast.GetCenter(self) return 960 + (self.pts[1] and self.pts[1][4] or 0), 300 end
ns.castPlain = { ClearAllPoints = cast.ClearAllPoints, SetPoint = cast.SetPoint } -- (before any hook of ours)
rawset(_G, "PlayerCastingBarFrame", cast)
for _, name in ipairs({ "CastingBarFrame", "GamepadPlayerCastingBarFrame", "PersonalResourceDisplayFrame",
	"CinematicPersonalResource", "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame",
	"CinematicRangeHint", "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer",
	"BuffBarCooldownViewer", "SpellActivationOverlayFrame", "SpellActivationOverlayContainerFrame", "DaylightUIProcs",
	"LossOfControlFrame", "GossipFrame", "QuestFrame" }) do
	rawset(_G, name, false)
end
rawset(UIParent, "GetWidth", function() return 1920 end)
rawset(UIParent, "GetHeight", function() return 1080 end)
rawset(WorldFrame, "GetWidth", function() return 1920 end)
rawset(WorldFrame, "GetHeight", function() return 1080 end)

local function Tick()
	clock = clock + frameTime
	local due = {}
	for i = #timers, 1, -1 do
		local t = timers[i]
		if t.cancelled then
			table.remove(timers, i)
		elseif t.at <= clock + 1e-9 then
			due[#due + 1] = t
		end
	end
	table.sort(due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.seq < b.seq end)
	for _, t in ipairs(due) do
		if not t.cancelled then
			t.fn(t)
			if t.every and not t.cancelled and (t.times == nil or t.times > 1) then
				t.at, t.times = t.at + t.every, t.times and t.times - 1
			else
				t.cancelled = true
			end
		end
	end
	for _, frame in ipairs(loopFrames) do
		local run = frame:IsShown() and frame:GetScript("OnUpdate")
		if run then run(frame, frameTime) end
	end
end

local db = ns.db
local function Setup(follow)
	clock, zoom, target, editOpen = clock + 100, 8, nil, false
	for k in pairs(cvars) do cvars[k] = nil end
	cvars.cameraFov, cvars.CameraKeepCharacterCentered = "90", "1"
	db.shoulderCamNoticed, db.cameraModes, db.shoulderCam = true, true, true
	-- (The Cameras heading's tick on, as a player from before has it: it starts off since 5bfd869d and holds the camera
	-- to CineMode, which this stand-in has none of. The gate has its own test, shouldercinegate.lua.)
	db.outsideCineCameras = true
	db.shoulderCamAlways, db.shoulderCamSide, db.shoulderCamSwapTime = true, "right", 1.5
	db[ns.TURNING_TAB_KEY] = true -- (its tab is off to start since 2026-12-25)
	db.shoulderCamTalkTurn, db.shoulderCamTalkTurnAlways = true, true
	db.shoulderCamTargetTurn, db.shoulderCamTargetTurnAlways = true, true
	db.shoulderCamFrames, db.shoulderCamFollowCast, db.shoulderCamFramesHeight = follow, true, 0
	db.shoulderCamFramesStrength, db.shoulderCamBackAfter = 1, 0
	db.shoulderCamFollowCastAcross = 0
	cast:ClearAllPoints()
	cast:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
	wow.Fire("PLAYER_TARGET_CHANGED")
	ns.ApplyShoulderCam()
end

local CHANGES = {
	still = function() end,
	zoom = function() CameraZoomOut(4) end, -- (8 to 12, the mouse wheel's call)
	swap = function() ns.ShoulderSwapButton:GetScript("OnClick")(ns.ShoulderSwapButton) end,
	self = function()
		target = "self"
		wow.Fire("PLAYER_TARGET_CHANGED")
	end,
	outsideevent = function()
		cvars.test_cameraOverShoulder = "0"
		wow.Fire("CVAR_UPDATE", "test_cameraOverShoulder", "0")
	end,
	outsidesilent = function() cvars.test_cameraOverShoulder = "0" end,
	talk = function() wow.Fire("GOSSIP_SHOW") end,
	enemy = function()
		target = "enemy"
		wow.Fire("PLAYER_TARGET_CHANGED")
	end,
	-- (A Follow HUD row's own Left/right changed, as its slider or a test's r:Set does:
	-- no event, the driver resting. Run qcba4, 2026-12-11: nothing moved in 4 s.)
	setting = function() db.shoulderCamFollowCastAcross = 50 end,
	-- (The same through the row's slider, which wakes the follower: ns.ShoulderFollowWake.)
	slider = function()
		db.shoulderCamFollowCastAcross = 50
		ns.ShoulderFollowWake()
	end,
	editmode = function()
		editOpen = true
		local editMode = rawget(_G, "EditModeManagerFrame")
		if editMode.OnShow then editMode.OnShow(editMode) end
	end,
}
-- (Later on in the same cell: the window closed, yourself or the enemy cleared, Edit Mode closed.)
local AFTER = {
	self = { 120, function() target = nil wow.Fire("PLAYER_TARGET_CHANGED") end },
	talk = { 120, function() wow.Fire("GOSSIP_CLOSED") end },
	enemy = { 240, function() target = nil wow.Fire("PLAYER_TARGET_CHANGED") end },
	editmode = { 60, function() editOpen = false end },
}
local SAMPLES = { [1] = true, [2] = true, [5] = true, [15] = true, [30] = true, [60] = true, [120] = true,
	[240] = true, [480] = true }

local function Num(name) return ("%.2f"):format(tonumber(cvars[name]) or 0) end
local function Cell(c)
	Setup(c.frames == "follow")
	for _ = 1, 300 do Tick() end
	CHANGES[c.change]()
	local after = AFTER[c.change]
	local out = {}
	for i = 1, 480 do
		if after and i == after[1] then after[2]() end
		Tick()
		if SAMPLES[i] then
			out[#out + 1] = ("%d:%s/%s/%s/%.0f"):format(i, Num("test_cameraOverShoulder"),
				Num("test_cameraTargetFocusInteractStrengthYaw"), Num("test_cameraTargetFocusEnemyStrengthYaw"),
				cast.pts[1] and cast.pts[1][4] or 0)
		end
	end
	return table.concat(out, " ")
end

local Matrix = dofile("Tools/offline/matrix.lua")
-- (Matrix names after the client, commas between: those alone, seconds instead of minutes; the plain checks run always.)
local only = arg and arg[2]
if only then
	local run = Matrix.Run
	Matrix = setmetatable({ Run = function(spec) if ("," .. only .. ","):find("," .. spec.name .. ",", 1, true) then return run(spec) end end }, { __index = Matrix })
end
Matrix.Run({
	name = "shoulder-drive",
	fixed = { client = client },
	dims = { { "change", { "still", "zoom", "swap", "self", "outsideevent", "outsidesilent", "talk", "enemy",
		"editmode", "setting", "slider" } }, { "frames", { "follow", "none" } } },
	cell = Cell,
	-- (Every cell as the two loops before 2026-12-02 gave it, read and found
	-- right: the offset holds or glides, the turns glide in and back, the cast
	-- bar slides with you and home in Edit Mode. But the offset set from
	-- outside with no event and no frames following: put back within the
	-- driver's look (POLL), not the next frame.)
	pins = {
		{ "change=still frames=follow", "1:1.50/0.00/0.00/-180 2:1.50/0.00/0.00/-180 5:1.50/0.00/0.00/-180 15:1.50/0.00/0.00/-180 30:1.50/0.00/0.00/-180 60:1.50/0.00/0.00/-180 120:1.50/0.00/0.00/-180 240:1.50/0.00/0.00/-180 480:1.50/0.00/0.00/-180" },
		{ "change=still frames=none", "1:1.50/0.00/0.00/0 2:1.50/0.00/0.00/0 5:1.50/0.00/0.00/0 15:1.50/0.00/0.00/0 30:1.50/0.00/0.00/0 60:1.50/0.00/0.00/0 120:1.50/0.00/0.00/0 240:1.50/0.00/0.00/0 480:1.50/0.00/0.00/0" },
		{ "change=zoom frames=follow", "1:1.50/0.00/0.00/-178 2:1.50/0.00/0.00/-175 5:1.50/0.00/0.00/-164 15:1.50/0.00/0.00/-135 30:1.50/0.00/0.00/-123 60:1.50/0.00/0.00/-120 120:1.50/0.00/0.00/-120 240:1.50/0.00/0.00/-120 480:1.50/0.00/0.00/-120" },
		{ "change=zoom frames=none", "1:1.50/0.00/0.00/0 2:1.50/0.00/0.00/0 5:1.50/0.00/0.00/0 15:1.50/0.00/0.00/0 30:1.50/0.00/0.00/0 60:1.50/0.00/0.00/0 120:1.50/0.00/0.00/0 240:1.50/0.00/0.00/0 480:1.50/0.00/0.00/0" },
		{ "change=swap frames=follow", "1:1.50/0.00/0.00/-180 2:1.50/0.00/0.00/-180 5:1.48/0.00/0.00/-179 15:1.28/0.00/0.00/-163 30:0.72/0.00/0.00/-106 60:-0.72/0.00/0.00/64 120:-1.50/0.00/0.00/180 240:-1.50/0.00/0.00/180 480:-1.50/0.00/0.00/180" },
		{ "change=swap frames=none", "1:1.50/0.00/0.00/0 2:1.50/0.00/0.00/0 5:1.48/0.00/0.00/0 15:1.28/0.00/0.00/0 30:0.72/0.00/0.00/0 60:-0.72/0.00/0.00/0 120:-1.50/0.00/0.00/0 240:-1.50/0.00/0.00/0 480:-1.50/0.00/0.00/0" },
		{ "change=self frames=follow", "1:1.50/0.00/0.00/-144 2:1.50/0.00/0.00/-115 5:1.48/0.00/0.00/-59 15:1.27/0.00/0.00/-6 30:0.75/0.00/0.00/0 60:0.00/0.00/0.00/0 120:0.00/0.00/0.00/0 240:1.50/0.00/0.00/-180 480:1.50/0.00/0.00/-180" },
		{ "change=self frames=none", "1:1.50/0.00/0.00/0 2:1.50/0.00/0.00/0 5:1.48/0.00/0.00/0 15:1.27/0.00/0.00/0 30:0.75/0.00/0.00/0 60:0.00/0.00/0.00/0 120:0.00/0.00/0.00/0 240:1.50/0.00/0.00/0 480:1.50/0.00/0.00/0" },
		{ "change=outsideevent frames=follow", "1:1.50/0.00/0.00/-180 2:1.50/0.00/0.00/-180 5:1.50/0.00/0.00/-180 15:1.50/0.00/0.00/-180 30:1.50/0.00/0.00/-180 60:1.50/0.00/0.00/-180 120:1.50/0.00/0.00/-180 240:1.50/0.00/0.00/-180 480:1.50/0.00/0.00/-180" },
		{ "change=outsideevent frames=none", "1:1.50/0.00/0.00/0 2:1.50/0.00/0.00/0 5:1.50/0.00/0.00/0 15:1.50/0.00/0.00/0 30:1.50/0.00/0.00/0 60:1.50/0.00/0.00/0 120:1.50/0.00/0.00/0 240:1.50/0.00/0.00/0 480:1.50/0.00/0.00/0" },
		-- (The offset set from outside with no event: since 2026-12-03 the
		-- driver at rest sleeps between its looks (RestLook, 0.5 s) and puts it
		-- back there, by frame 30; was 1 with frames following, 15 without.)
		{ "change=outsidesilent frames=follow", "1:0.00/0.00/0.00/-180 2:0.00/0.00/0.00/-180 5:0.00/0.00/0.00/-180 15:0.00/0.00/0.00/-180 30:1.50/0.00/0.00/-180 60:1.50/0.00/0.00/-180 120:1.50/0.00/0.00/-180 240:1.50/0.00/0.00/-180 480:1.50/0.00/0.00/-180" },
		{ "change=outsidesilent frames=none", "1:0.00/0.00/0.00/0 2:0.00/0.00/0.00/0 5:0.00/0.00/0.00/0 15:0.00/0.00/0.00/0 30:1.50/0.00/0.00/0 60:1.50/0.00/0.00/0 120:1.50/0.00/0.00/0 240:1.50/0.00/0.00/0 480:1.50/0.00/0.00/0" },
		-- (The talk and target turns' strengths on their smooth curve. 20 steps
		-- 0.05 apart (2026-12-06, /perf) made both turns stutter in game: the
		-- focus follows the strength, so each step was a snap (a player's report,
		-- 2026-12-09). Back to the curve, re-pinned with the user's OK.)
		{ "change=talk frames=follow", "1:1.50/0.00/0.00/-180 2:1.50/0.00/0.00/-180 5:1.50/0.00/0.00/-180 15:1.50/0.02/0.00/-180 30:1.50/0.07/0.00/-180 60:1.50/0.26/0.00/-180 120:1.50/0.74/0.00/-180 240:1.50/0.32/0.00/-180 480:1.50/0.00/0.00/-180" },
		{ "change=talk frames=none", "1:1.50/0.00/0.00/0 2:1.50/0.00/0.00/0 5:1.50/0.00/0.00/0 15:1.50/0.02/0.00/0 30:1.50/0.07/0.00/0 60:1.50/0.26/0.00/0 120:1.50/0.74/0.00/0 240:1.50/0.32/0.00/0 480:1.50/0.00/0.00/0" },
		{ "change=enemy frames=follow", "1:1.50/0.00/0.00/-180 2:1.50/0.00/0.00/-180 5:1.50/0.00/0.00/-180 15:1.50/0.00/0.01/-180 30:1.50/0.00/0.04/-180 60:1.50/0.00/0.13/-180 120:1.50/0.00/0.37/-180 240:1.50/0.00/0.50/-180 480:1.50/0.00/0.00/-180" },
		{ "change=enemy frames=none", "1:1.50/0.00/0.00/0 2:1.50/0.00/0.00/0 5:1.50/0.00/0.00/0 15:1.50/0.00/0.01/0 30:1.50/0.00/0.04/0 60:1.50/0.00/0.13/0 120:1.50/0.00/0.37/0 240:1.50/0.00/0.50/0 480:1.50/0.00/0.00/0" },
		{ "change=editmode frames=follow", "1:1.50/0.00/0.00/0 2:1.50/0.00/0.00/0 5:1.50/0.00/0.00/0 15:1.50/0.00/0.00/0 30:1.50/0.00/0.00/0 60:1.50/0.00/0.00/-36 120:1.50/0.00/0.00/-180 240:1.50/0.00/0.00/-180 480:1.50/0.00/0.00/-180" },
		{ "change=editmode frames=none", "1:1.50/0.00/0.00/0 2:1.50/0.00/0.00/0 5:1.50/0.00/0.00/0 15:1.50/0.00/0.00/0 30:1.50/0.00/0.00/0 60:1.50/0.00/0.00/0 120:1.50/0.00/0.00/0 240:1.50/0.00/0.00/0 480:1.50/0.00/0.00/0" },
		-- (2026-12-11: a row's Left/right +50 set with no wake is taken up at the resting
		-- driver's next look (by frame 60 here; in game run qcba4 saw none in 4 s, not
		-- known why: its DRIVE lines next run); through the slider, the next frame.)
		{ "change=setting frames=follow", "1:1.50/0.00/0.00/-180 2:1.50/0.00/0.00/-180 5:1.50/0.00/0.00/-180 15:1.50/0.00/0.00/-180 30:1.50/0.00/0.00/-180 60:1.50/0.00/0.00/-130 120:1.50/0.00/0.00/-130 240:1.50/0.00/0.00/-130 480:1.50/0.00/0.00/-130" },
		{ "change=setting frames=none", "1:1.50/0.00/0.00/0 2:1.50/0.00/0.00/0 5:1.50/0.00/0.00/0 15:1.50/0.00/0.00/0 30:1.50/0.00/0.00/0 60:1.50/0.00/0.00/0 120:1.50/0.00/0.00/0 240:1.50/0.00/0.00/0 480:1.50/0.00/0.00/0" },
		{ "change=slider frames=follow", "1:1.50/0.00/0.00/-130 2:1.50/0.00/0.00/-130 5:1.50/0.00/0.00/-130 15:1.50/0.00/0.00/-130 30:1.50/0.00/0.00/-130 60:1.50/0.00/0.00/-130 120:1.50/0.00/0.00/-130 240:1.50/0.00/0.00/-130 480:1.50/0.00/0.00/-130" },
		{ "change=slider frames=none", "1:1.50/0.00/0.00/0 2:1.50/0.00/0.00/0 5:1.50/0.00/0.00/0 15:1.50/0.00/0.00/0 30:1.50/0.00/0.00/0 60:1.50/0.00/0.00/0 120:1.50/0.00/0.00/0 240:1.50/0.00/0.00/0 480:1.50/0.00/0.00/0" },
	},
})

-- What the driver asks a second standing still, settled over your shoulder
-- (the poller asked ~12 settings and made ~5 strings a frame: 0.08 ms, runs
-- q3bc7, qdb57). Only the driver: the old loops have none of this.
if ns.ShoulderDriveState then
	local format = string.format
	-- luacheck: push ignore 122
	string.format = function(...) formats = formats + 1 return format(...) end
	-- luacheck: pop
	for _, follow in ipairs({ true, false }) do
		Setup(follow)
		for _ = 1, 240 do Tick() end
		reads, formats = 0, 0
		local restFrames = 0
		for _ = 1, 60 do
			Tick()
			if ns.ShoulderDriveState().resting then restFrames = restFrames + 1 end
		end
		local ok = restFrames >= 58 and reads <= 100
		print(("%s shoulder-drive rest (frames follow %s): resting %d of 60 frames; %d setting reads and %d strings "
			.. "in the second (5 full looks; every frame before: ~720 reads)"):format(ok and "PASS" or "FAIL",
			follow and "on" or "off", restFrames, reads, formats))
	end
	-- luacheck: push ignore 122
	string.format = format
	-- luacheck: pop
	-- The way back in while you turn the camera (a mouse button on it and
	-- camera input every frame): after indoors (the Show in row off) and after
	-- one of our cameras (the quest camera) alike it comes all the way in, no
	-- stop on the way (the user, 2026-12-10, "Fix 1": a door's way back in
	-- stopped and went on three times, log 11:44:31-37; then "if a camera is
	-- fully done we should bring back shoulder cam all the way"). A stop of any
	-- length under a turn that never lets go is "never". Each: the offset
	-- paused, the frame it got all the way, the offset while turning and after.
	local alwaysTick, rowOn = ns.AlwaysTickOn, ns.RowOnNow
	ns.AlwaysTickOn = function() return false end
	local function BackIn(pause, unpause)
		Setup(false)
		for _ = 1, 240 do Tick() end
		pause()
		for _ = 1, 240 do Tick() end
		local paused = Num("test_cameraOverShoulder")
		unpause()
		local onCamera = ns.IsMouseOnCamera
		ns.IsMouseOnCamera = function() return true end
		ns.GetLastCameraInput = function() return clock end
		-- (stall: the longest run of frames at one offset once it's moving and
		-- before it's all the way in; the old hold sat there the whole turn.)
		local inAt, last, flat, stall = nil, nil, 0, 0
		for i = 1, 240 do
			Tick()
			local now = Num("test_cameraOverShoulder")
			if not inAt and now == "1.50" then inAt = i end
			if not inAt and now ~= "0.00" then
				flat = now == last and flat + 1 or 0
				stall = math.max(stall, flat)
			end
			last = now
		end
		local whileTurning = Num("test_cameraOverShoulder")
		ns.IsMouseOnCamera = onCamera
		ns.GetLastCameraInput = function() return -1000 end
		for _ = 1, 240 do Tick() end
		return paused, inAt or "never", stall, whileTurning, Num("test_cameraOverShoulder")
	end
	-- (By 180 frames: indoors' Pause time 1.5 s is ~90, the quest camera's own
	-- back-in time ~125 here.)
	local function Line(what, p, inAt, stall, turning, done)
		print(("%s shoulder-drive back in after %s, turning the camera: out %s, all the way in at frame %s "
			.. "(180 or less), longest stop on the way %d frames (10 or less), %s while turning, %s after"):format((p
			== "0.00" and type(inAt) == "number" and inAt <= 180 and stall <= 10 and turning == "1.50"
			and done == "1.50") and "PASS" or "FAIL", what, p, tostring(inAt), stall, turning, done))
	end
	Line("indoors", BackIn(function() ns.RowOnNow = function() return false end end,
		function() ns.RowOnNow = rowOn end))
	db.shoulderCamAllowQuest = false
	Line("the quest camera", BackIn(function() ns.activeCam = "quest" end, function() ns.activeCam = nil end))
	-- CineMode ending and coming back with the Cameras heading on CineMode (B165, a player's report,
	-- 2026-12-25: "every time I enter combat my screen aggressively snaps to centered"): out and in over
	-- Off and on again takes, no jump, then all of yours given back and the loop at rest. The switch
	-- itself, a stop and Always stay as they were. biggest: the largest change of the offset in a frame.
	local function Cine(on)
		ns.lastCinematic = on
		ns.RefreshOutsideCine()
	end
	local function Run(frames, stopAt)
		local biggest, last, doneAt = 0, tonumber(cvars.test_cameraOverShoulder) or 0, nil
		for i = 1, frames do
			Tick()
			local now = tonumber(cvars.test_cameraOverShoulder) or 0
			biggest, last = math.max(biggest, math.abs(now - last)), now
			if not doneAt and ("%.2f"):format(now) == stopAt then doneAt = i end
		end
		return biggest, doneAt
	end
	local function CineSay(what, ok, ...)
		print(("%s shoulder-drive CineMode, %s: %s"):format(ok and "PASS" or "FAIL", what, (...)))
	end
	local function Start(always, seconds, follow)
		Setup(follow or false)
		db.shoulderCamTalkTurn, db.shoulderCamTargetTurn = false, false
		db.shoulderCamPauseTime = seconds or 1.5
		db.outsideCineCameras = always or false
		Cine(true)
		ns.ApplyShoulderCam()
		for _ = 1, 300 do Tick() end
	end
	local function Yours()
		return db.shoulderCamYours == nil and cvars.CameraKeepCharacterCentered == "1"
			and (tonumber(cvars.test_cameraDynamicPitch) or 0) == 0 and Num("test_cameraOverShoulder") == "0.00"
	end
	for _, follow in ipairs({ false, true }) do
		local with = follow and " (frames following)" or ""
		Start(false, 1.5, follow)
		Cine(false)
		local jump = math.abs(1.5 - (tonumber(cvars.test_cameraOverShoulder) or 0))
		local step, at = Run(240, "0.00")
		CineSay("it ends, eased out" .. with, math.max(jump, step) <= 0.08 and at and at >= 75 and at <= 110,
			("biggest step %.2f, in the middle at frame %s (75 to 110)"):format(math.max(jump, step), tostring(at)))
		local home = not follow or math.abs(cast.pts[1][4]) < 1
		CineSay("...then all given back" .. with, Yours() and home and not loopFrames[1]:IsShown(),
			("yours back %s, cast bar home %s, loop %s"):format(tostring(Yours()), tostring(home),
				loopFrames[1]:IsShown() and "running" or "stopped"))
		Cine(true)
		jump = math.abs(tonumber(cvars.test_cameraOverShoulder) or 0)
		step, at = Run(240, "1.50")
		CineSay("it comes back, eased in" .. with, math.max(jump, step) <= 0.08 and at and at <= 110,
			("biggest step %.2f, over your shoulder at frame %s"):format(math.max(jump, step), tostring(at)))
	end
	Start()
	Cine(false)
	local out = Run(45)
	local mid = tonumber(cvars.test_cameraOverShoulder) or 0
	Cine(true)
	local back, backAt = Run(240, "1.50")
	CineSay("back halfway out", mid > 0.3 and mid < 1.2 and math.max(out, back) <= 0.08 and backAt ~= nil,
		("at %.2f as it came back, biggest step %.2f, all the way in %s"):format(mid, math.max(out, back), tostring(backAt)))
	Start(false, 0)
	Cine(false)
	local _, zeroAt = Run(40, "0.00") -- (the rest given back at the driver's next look, at rest: REST_POLL, 30 frames)
	CineSay("Off and on again takes at 0: at once", Yours() and zeroAt ~= nil and zeroAt <= 2, "frame " .. tostring(zeroAt))
	Start(true)
	Cine(false)
	Run(240)
	CineSay("the heading on Always: it stays", Num("test_cameraOverShoulder") == "1.50", Num("test_cameraOverShoulder"))
	Start()
	Cine(false)
	Run(20)
	db.shoulderCam = false
	ns.ApplyShoulderCam()
	CineSay("turned off on its way out: at once", Yours(), Num("test_cameraOverShoulder"))
	db.shoulderCam = true
	Start()
	Cine(false)
	Run(20)
	local suspended = ns.IsSuspended
	ns.IsSuspended = function() return true end
	ns.ApplyShoulderCam()
	CineSay("Cinematic stopped on its way out: at once", Yours(), Num("test_cameraOverShoulder"))
	ns.IsSuspended = suspended
	ns.lastCinematic, db.shoulderCamPauseTime = false, 1.5
	ns.AlwaysTickOn, ns.RowOnNow = alwaysTick, rowOn
	-- Your first cast (the user, 2026-12-13): left in the game's own place, the cast bar has
	-- no anchor at all till it's first shown (CastingBarFrame.xml; ManagedFrameSystem.lua then
	-- clears it and centers it). It stood mid-screen till the resting driver's next look, up to
	-- 1 s. At every point of that rest: slid over on its first frame, and on the next cast.
	local late, worst = 0, 0
	for rest = 0, 60, 5 do
		rawset(_G, "PlayerCastingBarFrame", false) -- (a login: a bar no hook has seen)
		local bar = {}
		for key, value in pairs(cast) do bar[key] = value end
		for _, method in ipairs({ "ClearAllPoints", "SetPoint" }) do bar[method] = ns.castPlain[method] end
		bar.n, bar.pts = 0, {}
		Setup(true)
		rawset(_G, "PlayerCastingBarFrame", bar)
		for _ = 1, 600 + rest do Tick() end
		for _ = 1, 2 do
			bar:ClearAllPoints()
			bar:SetPoint("TOP", UIParent, "TOP", 0, 0)
			local frames = 0
			for i = 1, 90 do
				Tick()
				if math.abs(bar.pts[1][4]) < 100 then frames = i end
			end
			if frames > 0 then late, worst = late + 1, math.max(worst, frames) end
			for _ = 1, 200 + rest do Tick() end
		end
	end
	rawset(_G, "PlayerCastingBarFrame", cast)
	print(("%s shoulder-drive first cast: the bar slid over on its first frame (%d of 26 late, %d frames at worst)"):format(
		late == 0 and "PASS" or "FAIL", late, worst))
	-- Its looks never stop coming while it rests, at uneven frames and GetTime in
	-- milliseconds, its timers 8 ms before their time (how early isn't known; they do come early, run q34a1; run q8ceb, 2026-12-13: the frames still slid 2 s after Frames
	-- follow you was turned off; qcba4, 2026-12-11: no look in 4 s). One more than half
	-- a millisecond early was taken for an old one, and no other was asked: no look till a wake.
	inMs, earlyBy = true, 0.008
	Setup(true)
	local lost, longest, since, dueAt = 0, 0, 0, nil
	local seed = 7
	for i = 1, 36000 do
		seed = (seed * 1103515245 + 12345) % 2147483648
		frameTime = 0.006 + 0.014 * seed / 2147483648
		Tick()
		local state = ns.ShoulderDriveState()
		if state.dueAt ~= dueAt or not state.asleep then dueAt, since = state.dueAt, 0 else since = since + frameTime end
		longest = math.max(longest, since)
		if since > 1.5 then lost, since = lost + 1, 0 ns.ShoulderFollowWake() end
		-- (Woken every 3 s or so: it's the first rest after a wake that has odd waits.)
		if i % 230 == 0 then ns.ShoulderFollowWake() end
	end
	frameTime, inMs, earlyBy = 1 / 60, false, 0
	local early = ns.ShoulderDriveState().early
	print(("%s shoulder-drive looks at rest: %d stalls in about 8 minutes, %.2f s at most with no look (under 0.6), %s timers came early (some)"):format(
		lost == 0 and longest < 0.6 and (early or 0) > 0 and "PASS" or "FAIL", lost, longest, tostring(early)))
	-- Frames follow you turned off and on while it rests, as the tab's tick does: they
	-- set off on the next frame, not at the resting driver's next look.
	local slow = 0
	for rest = 0, 60, 5 do
		Setup(true)
		for _ = 1, 600 + rest do Tick() end
		local from = cast.pts[1][4]
		db.shoulderCamFrames = false
		ns.ShoulderUpdateFollow()
		Tick()
		Tick()
		if math.abs(cast.pts[1][4]) >= math.abs(from) then slow = slow + 1 end
		for _ = 1, 120 do Tick() end
		if math.abs(cast.pts[1][4]) > 0.5 then slow = slow + 1 end
		db.shoulderCamFrames = true
		ns.ShoulderUpdateFollow()
		Tick()
		Tick()
		if math.abs(cast.pts[1][4]) < 1 then slow = slow + 1 end
	end
	print(("%s shoulder-drive ticked off and on at rest: the frames set off at once (%d of 39 late)"):format(
		slow == 0 and "PASS" or "FAIL", slow))
	-- Whether it rests on its timer 10 s after one of these, the frames following you or not: their look
	-- asked for (going back to the mouse from the gamepad UI does), their tick taken off, a frame of
	-- theirs moved by the game. Not following, nothing looked and took the mark away: it ran every frame
	-- till a /reload (checkup 2026-12-13, fix card 2026-12-13-shoulder-rest-follow-off.md).
	Matrix.Run({
		name = "shoulder-rest",
		fixed = { client = client },
		dims = { { "frames", { "follow", "off" } }, { "after", { "nothing", "asked", "unticked", "moved" } } },
		cell = function(c)
			Setup(c.frames == "follow" or c.after ~= "asked" and c.after ~= "nothing")
			for _ = 1, 600 do Tick() end
			if c.frames == "off" then
				db.shoulderCamFrames = false
				ns.ShoulderUpdateFollow()
				for _ = 1, 120 do Tick() end
			elseif c.after == "unticked" then
				return "(off's)"
			end
			if c.after == "asked" then ns.ShoulderUpdateFollow() end
			if c.after == "moved" then
				_G.PlayerCastingBarFrame:ClearAllPoints()
				_G.PlayerCastingBarFrame:SetPoint("CENTER", UIParent, "CENTER", 0, -210)
			end
			for _ = 1, 600 do Tick() end
			local rests = 0
			for _ = 1, 120 do
				Tick()
				if ns.ShoulderDriveState().asleep then rests = rests + 1 end
			end
			return rests > 100 and "rests" or rests == 0 and "every frame" or "in between: " .. rests
		end,
		pins = { { "", "rests" }, { "frames=follow after=unticked", "(off's)" } },
	})
	-- (Off: no loop at all. Turning off too: on the Controls page it has its own switch, on here, and
	-- runs on the same loop. The user, 2026-12-24.)
	db.shoulderCam, db.shoulderCamFrames, db["tabOn:Shoulder Cam/page:turning"] = false, false, false
	ns.ApplyShoulderCam()
	for _ = 1, 120 do Tick() end
	local state = ns.ShoulderDriveState()
	print(("%s shoulder-drive off: the driver's frame hidden (%s)"):format(state.shown and "FAIL" or "PASS",
		tostring(state.shown)))
end

-- The game's stack laid out again (2026-12-13, fix card Tools/audits/2026-12-13-follow-hud-sleep-flicker.md),
-- the cast bar back on the game's place by it: with our loop asleep or awake; in the game's own update, where a
-- loop woken by it first runs on the next frame (run q76ea), or before every update (an event's). Each cell: how
-- many of 10 layouts had the bar drawn off its slid place, the frame itself and the two after. And in Edit Mode: home.
local laidOut = { name = "BottomManagedFrameContainer", Layout = function()
	cast:ClearAllPoints()
	cast:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
end }
rawset(_G, "BottomManagedFrameContainer", laidOut)
Matrix.Run({
	name = "stack-laid",
	fixed = { client = client },
	dims = { { "loop", { "asleep", "awake" } }, { "laid", { "in an update", "before" } }, { "editmode", { "no", "yes" } } },
	cell = function(c)
		-- (A bar no hook has seen, as at a login with the stack there.)
		local plain = cast
		cast = {}
		for key, value in pairs(plain) do cast[key] = value end
		cast.ClearAllPoints, cast.SetPoint, cast.n, cast.pts = ns.castPlain.ClearAllPoints, ns.castPlain.SetPoint, 0, {}
		rawset(_G, "PlayerCastingBarFrame", cast)
		Setup(true)
		ns.perfOld = c.loop == "awake" and { shoulderSleep = true } or nil
		for _ = 1, 400 do Tick() end
		if c.editmode == "yes" then
			CHANGES.editmode()
			for _ = 1, 30 do Tick() end
		end
		local slid, off, slept, times = cast.pts[1][4], 0, 0, 0
		for _ = 1, 10 do
			for _ = 1, 90 do
				if c.loop == "awake" or ns.ShoulderDriveState().asleep then break end
				Tick()
			end
			local asleep = ns.ShoulderDriveState().asleep
			if asleep then slept = slept + 1 end
			-- (Awake, the loop runs after the layout, so the same either way.)
			if c.laid == "in an update" and asleep then
				Tick() -- (our timers and updates first, then the game's)
				laidOut:Layout()
			else
				laidOut:Layout()
				Tick()
			end
			local bad = math.abs(cast.pts[1][4] - slid) > 1
			for _ = 1, 2 do
				Tick()
				bad = bad or math.abs(cast.pts[1][4] - slid) > 1
			end
			off, times = off + (bad and 1 or 0), times + 1
			for _ = 1, 20 do Tick() end
		end
		ns.perfOld = nil
		cast = plain
		rawset(_G, "PlayerCastingBarFrame", cast)
		return ("slid %.0f, off it %d of %d; asleep %s"):format(slid, off, times, slept == 10 and "each time" or tostring(slept))
	end,
	pins = {
		{ "loop=asleep", "slid -180, off it 0 of 10; asleep each time" },
		{ "loop=awake", "slid -180, off it 0 of 10; asleep 0" },
		{ "editmode=yes", "slid 0, off it 0 of 10; asleep 0" }, -- (it doesn't sleep there)
	},
})
-- The stack laid out many times in one frame, as at a pull (/perf 2026-12-29, fix card
-- Tools/audits/2026-12-29-stack-one-look.md): two frames in it, the loop asleep, eight layouts, one thing changed
-- before the fifth. Each cell: both frames' places as that frame and the two after are drawn, then settled.
-- Then how many whole looks it took (new code only).
local swing
local roundsLaid = {}
local stackY, stackMore = 100, 0
local function Stacked(name)
	local f = {}
	for key, value in pairs(cast) do f[key] = value end
	f.name, f.n, f.pts, f.up, f.locked = name, 0, {}, true, false
	f.ClearAllPoints, f.SetPoint = ns.castPlain.ClearAllPoints, ns.castPlain.SetPoint
	function f.IsShown(self) return self.up end
	function f.IsVisible(self) return self.up end
	function f.IsProtected(self) return self.locked end
	rawset(_G, name, f)
	return f
end
local ROUND_CHANGES = {
	nothing = function() end,
	shown = function() swing.up = true end, -- (a swing timer coming up)
	hidden = function() swing.up = false swing:ClearAllPoints() end,
	moved = function() stackMore = 30 end, -- (the game stacks them higher)
	stack = function() stackY = 140 end, -- (the stack itself moved)
	zoom = function() zoom = 12 end, -- (with no wake)
	unticked = function() end, -- (the swing timer unticked before: the game still moves it)
	self = function() target = "self" wow.Fire("PLAYER_TARGET_CHANGED") end,
	locked = function() swing.locked = true InCombatLockdown = function() return true end end, -- luacheck: ignore 121 122
}
Matrix.Run({
	name = "stack-rounds",
	fixed = { client = client },
	dims = { { "change", { "nothing", "shown", "hidden", "moved", "stack", "zoom", "self", "locked", "unticked" } } },
	cell = function(c)
		local plain, lockdown = cast, InCombatLockdown
		stackY, stackMore = 100, 0
		local stack = { name = "BottomManagedFrameContainer" }
		function stack.GetPoint() return "BOTTOM", UIParent, "BOTTOM", 0, stackY end
		function stack.GetHeight() return swing.up and 60 or 30 end
		function stack.Layout()
			cast:ClearAllPoints()
			cast:SetPoint("CENTER", UIParent, "CENTER", 0, -200 + stackMore)
			if swing.up then
				swing:ClearAllPoints()
				swing:SetPoint("CENTER", UIParent, "CENTER", 0, -240 + stackMore)
			end
		end
		rawset(_G, "BottomManagedFrameContainer", stack)
		cast, swing = Stacked("PlayerCastingBarFrame"), Stacked("SwingTimerMainHandFrame")
		db.shoulderCamFollowSwing, db.shoulderCamFollowSwingAcross = true, 0
		swing.up = true
		Setup(true)
		stack.Layout()
		if c.change == "shown" then swing.up = false swing:ClearAllPoints() end
		for _ = 1, 400 do Tick() end
		if c.change == "unticked" then
			db.shoulderCamFollowSwing = false
			ns.ShoulderUpdateFollow()
			for _ = 1, 400 do Tick() end
			swing:SetPoint("CENTER", UIParent, "CENTER", 0, -240)
			for _ = 1, 100 do Tick() end
		end
		for _ = 1, 90 do
			if ns.ShoulderDriveState().asleep then break end
			Tick()
		end
		local slept = ns.ShoulderDriveState().asleep
		Tick()
		local wholes, again = 0, 0
		if ns.ShoulderLaidCounts then wholes, again = ns.ShoulderLaidCounts() end
		for i = 1, 8 do
			if i == 5 then ROUND_CHANGES[c.change]() end
			stack:Layout()
		end
		if ns.ShoulderLaidCounts then
			local w, a = ns.ShoulderLaidCounts()
			roundsLaid[c.change] = { w - wholes, a - again }
		end
		local out = { slept and "asleep" or "awake" }
		local function Look(label)
			local function At(f) return f.n > 0 and ("%.0f,%.0f"):format(f.pts[1][4], f.pts[1][5]) or "none" end
			out[#out + 1] = label .. ":" .. At(cast) .. "/" .. At(swing)
		end
		Look("0")
		Tick() Look("1")
		Tick() Look("2")
		for _ = 1, 400 do Tick() end
		Look("end")
		InCombatLockdown = lockdown -- luacheck: ignore 121 122
		cast = plain
		rawset(_G, "PlayerCastingBarFrame", cast)
		rawset(_G, "SwingTimerMainHandFrame", false)
		rawset(_G, "BottomManagedFrameContainer", false)
		return table.concat(out, " ")
	end,
	pins = {
		{ "change=nothing", "asleep 0:-180,-200/-180,-240 1:-180,-200/-180,-240 2:-180,-200/-180,-240 end:-180,-200/-180,-240" },
		{ "change=shown", "asleep 0:-180,-200/-180,-240 1:-180,-200/-180,-240 2:-180,-200/-180,-240 end:-180,-200/-180,-240" },
		{ "change=hidden", "asleep 0:-180,-200/none 1:-180,-200/none 2:-180,-200/none end:-180,-200/none" },
		{ "change=moved", "asleep 0:-180,-170/-180,-210 1:-180,-170/-180,-210 2:-180,-170/-180,-210 end:-180,-170/-180,-210" },
		{ "change=stack", "asleep 0:-180,-200/-180,-240 1:-180,-200/-180,-240 2:-180,-200/-180,-240 end:-180,-200/-180,-240" },
		{ "change=zoom", "asleep 0:-180,-200/-180,-240 1:-178,-200/-178,-240 2:-175,-200/-175,-240 end:-120,-200/-120,-240" },
		-- (Yourself targeted: the glide home at its own pace, as in shoulder-drive. Till 2026-12-29 each layout of the
		-- frame moved it on by a frame: -74, -59, -47.)
		{ "change=self", "asleep 0:-144,-200/-144,-240 1:-115,-200/-115,-240 2:-92,-200/-92,-240 end:0,-200/0,-240" },
		{ "change=locked", "asleep 0:-180,-200/0,-240 1:-180,-200/0,-240 2:-180,-200/0,-240 end:-180,-200/0,-240" },
		{ "change=unticked", "asleep 0:-180,-200/0,-240 1:-180,-200/0,-240 2:-180,-200/0,-240 end:-180,-200/0,-240" },
	},
})
if ns.ShoulderLaidCounts and (not only or only:find("stack-rounds", 1, true)) then
	local function Laid(change, wholes)
		local got = roundsLaid[change]
		print(("%s stack-rounds %s: %d whole looks for 8 layouts, %d put back (at most %d)"):format(
			got[1] >= 1 and got[1] <= wholes and "PASS" or "FAIL", change, got[1], got[2], wholes))
	end
	Laid("nothing", 1)
	Laid("unticked", 1)
	for _, change in ipairs({ "shown", "hidden", "moved", "stack", "zoom" }) do Laid(change, 2) end
end
rawset(_G, "BottomManagedFrameContainer", false)
