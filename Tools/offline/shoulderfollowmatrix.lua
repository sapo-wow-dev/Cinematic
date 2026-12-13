-- The Shoulder Cam's "Frames follow you" loop, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-11-30-shoulder-follow-garbage.md):
--   python -I Tools/offline/run.py Tools/offline/shoulderfollowmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/shoulderfollowmatrix.lua --base <ref>
-- The addon loaded offline; the follower's own function taken as it's given
-- to ns.Profiled ("Shoulder Cam follower"), run as its OnUpdate would be.
-- Stand-in frames with real anchor points under the followed names: the cast
-- bar, the PRD (410 to the left, on its own place: no longer lined up under
-- the bar since 2026-12-11), the swing timers (the off hand chained
-- under the main hand) and the Cooldown Manager's essential row. The game
-- leaves them still, or moves the essential row every frame (moving); the
-- camera is behind you or over your shoulder (1.5 yards); the frames' height 0
-- or 20 (lifted while over); then nothing changes, the swing timers are
-- unpicked, or Frames follow you is turned off (60 ticks more).
-- Each cell: every frame's first point at the end (where the player sees
-- it), and the garbage the loop made over 1000 ticks, settled (2026-11-30:
-- ~7 KB a tick in game, its point reads).
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local cvars = { test_cameraOverShoulder = "0", cameraFov = "90" }
GetCVar = function(name) return cvars[name] or "0" end
GetCameraZoom = function() return 8 end
UnitIsUnit = function() return false end
rawset(UIParent, "GetWidth", function() return 1920 end)
rawset(UIParent, "GetHeight", function() return 1080 end)
rawset(WorldFrame, "GetWidth", function() return 1920 end)
rawset(WorldFrame, "GetHeight", function() return 1080 end)
local follow
local ns = setmetatable({}, { __newindex = function(t, k, v)
	if k == "Profiled" then
		rawset(t, k, function(name, fn)
			if name == "Shoulder Cam follower" then follow = fn end
			return v(name, fn)
		end)
	else
		rawset(t, k, v)
	end
end })
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk = loadfile((line:gsub("\\", "/")))
		if chunk then pcall(chunk, "Cinematic", ns) end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
-- luacheck: pop
assert(follow, "no Shoulder Cam follower given to ns.Profiled")
-- (A hook on a frame's method runs after it, as in the game: the follower
-- looks on its hooks since 2026-12-02, so the game moving a frame must call
-- them here too. Hooks on the game's global functions stay off, as offline
-- everywhere. Setters only here: the method's own returns aren't passed on.)
rawset(_G, "hooksecurefunc", function(a, b, c)
	if type(a) == "table" and type(b) == "string" and type(c) == "function" then
		local orig = a[b]
		if type(orig) ~= "function" then error("no method " .. b) end
		a[b] = function(...)
			orig(...)
			c(...)
		end
	end
end)
ns.ShoulderCamUnlocked = function() return true end
ns.FeatureYieldedTo = function() return false end
-- (Shoulder Cam on, as for a player with it ticked; Edit Mode closed.)
local Setting = ns.Setting
ns.Setting = function(key, ...) if key == "shoulderCam" then return true end return Setting(key, ...) end
rawset(_G, "EditModeManagerFrame", { IsEditModeActive = function() return false end })
-- (The followed names no frame has here are absent, as in game: the
-- stand-in's stub for an unknown global is a new table each time.)
for _, name in ipairs({ "PlayerCastingBarFrame", "CastingBarFrame", "GamepadPlayerCastingBarFrame",
	"PersonalResourceDisplayFrame", "CinematicPersonalResource", "SwingTimerMainHandFrame", "SwingTimerOffHandFrame",
	"SwingTimerRangedFrame", "CinematicRangeHint", "EssentialCooldownViewer", "UtilityCooldownViewer",
	"BuffIconCooldownViewer", "BuffBarCooldownViewer", "SpellActivationOverlayFrame", "SpellActivationOverlayContainerFrame", "LossOfControlFrame" }) do
	if rawget(_G, name) == nil then rawset(_G, name, false) end
end

-- A stand-in frame: its points kept in tables it reuses (its own garbage none).
local function Fake(name)
	local f = { name = name, n = 0, pts = {} }
	function f.GetName(self) return self.name end
	function f.GetNumPoints(self) return self.n end
	function f.GetPoint(self, i)
		local p = i <= self.n and self.pts[i]
		if p then return p[1], p[2], p[3], p[4], p[5] end
	end
	function f.ClearAllPoints(self) self.n = 0 end
	function f.SetPoint(self, point, to, toPoint, x, y)
		self.n = self.n + 1
		local p = self.pts[self.n]
		if not p then p = {} self.pts[self.n] = p end
		p[1], p[2], p[3], p[4], p[5] = point, to, toPoint, x or 0, y or 0
	end
	function f.IsProtected() return false end
	-- (Shown: a cast bar's place counts for the PRD's line-up only once it's been shown.)
	f.shown = true
	function f.IsShown(self) return self.shown end
	function f.GetEffectiveScale() return 1 end
	function f.GetCenter(self)
		local p = self.pts[1]
		local base = (p and p[2] and p[2] ~= UIParent and p[2].GetCenter) and p[2]:GetCenter() or 960
		return base + (p and p[4] or 0), 500
	end
	_G[name] = f
	return f
end

local clock = 1000
rawset(_G, "GetTime", function() return clock end)
local function Cell(c)
	local db = ns.db
	db.shoulderCam, db.shoulderCamFrames = true, true
	db.shoulderCamFramesStrength, db.shoulderCamFramesHeight = 1, c.height
	db.shoulderCamFollowSwing = true
	cvars.test_cameraOverShoulder = c.camera == "over" and "1.5" or "0"
	local cast, prd = Fake("PlayerCastingBarFrame"), Fake("PersonalResourceDisplayFrame")
	local main, off = Fake("SwingTimerMainHandFrame"), Fake("SwingTimerOffHandFrame")
	local row = Fake("EssentialCooldownViewer")
	cast:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
	prd:SetPoint("CENTER", UIParent, "CENTER", -410, -250)
	main:SetPoint("CENTER", UIParent, "CENTER", 0, -300)
	off:SetPoint("TOP", main, "BOTTOM", 0, -4)
	row:SetPoint("CENTER", UIParent, "CENTER", 0, -350)
	local self = { Hide = function() end }
	-- (The clock runs a frame a tick, as in game: the follower rests between
	-- looks while steady, 2026-12-02, and would wait for ever on a still clock.)
	local function Tick(i)
		clock = clock + 1 / 60
		-- (The game puts the row back on its own place every frame: moving.)
		if c.game == "moving" then
			row:ClearAllPoints()
			row:SetPoint("CENTER", UIParent, "CENTER", i % 2 == 0 and 0 or 2, -350)
		end
		follow(self, 1 / 60)
	end
	for i = 1, 200 do Tick(i) end
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	for i = 201, 1200 do Tick(i) end
	local kb = collectgarbage("count") - before
	collectgarbage("restart")
	-- (Then: the swing timers no longer picked, or Frames follow you off:
	-- each back on its own place.)
	if c["then"] == "swing off" then db.shoulderCamFollowSwing = false end
	if c["then"] == "all off" then db.shoulderCamFrames = false end
	for i = 1201, 1260 do Tick(i) end
	local out = {}
	for _, f in ipairs({ cast, prd, main, off, row }) do
		local p, to = f.pts[1], f.pts[1] and f.pts[1][2]
		out[#out + 1] = ("%s %s %s %.0f %.0f"):format(f.name:gsub("Frame$", ""):gsub("CooldownViewer", "Row"),
			p and p[1] or "-", to == UIParent and "UI" or (to and to.name or "-"), p and p[4] or 0, p and p[5] or 0)
	end
	return ("%s; garbage %s"):format(table.concat(out, ", "),
		kb < 1 and "none" or ("%.0f KB per 1000 ticks"):format(kb))
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "shoulder-follow",
	fixed = { client = client },
	dims = { { "game", { "still", "moving" } }, { "camera", { "behind", "over" } }, { "height", { 0, 20 } },
		{ "then", { "none", "swing off", "all off" } } },
	cell = Cell,
	-- (Every frame where the code before 2026-11-30 put it, but the PRD on its own
	-- place, slid with you (2026-12-11, the user: each frame from its own place);
	-- no garbage.)
	pins = {
		{ "game=still camera=behind height=0 then=none", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=still camera=behind height=0 then=swing off", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=still camera=behind height=0 then=all off", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=still camera=behind height=20 then=none", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=still camera=behind height=20 then=swing off", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=still camera=behind height=20 then=all off", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=still camera=over height=0 then=none", "PlayerCastingBar CENTER UI -180 -200, PersonalResourceDisplay CENTER UI -590 -250, SwingTimerMainHand CENTER UI -180 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI -180 -350; garbage none" },
		{ "game=still camera=over height=0 then=swing off", "PlayerCastingBar CENTER UI -180 -200, PersonalResourceDisplay CENTER UI -590 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI -180 -350; garbage none" },
		{ "game=still camera=over height=0 then=all off", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=still camera=over height=20 then=none", "PlayerCastingBar CENTER UI -180 -180, PersonalResourceDisplay CENTER UI -590 -230, SwingTimerMainHand CENTER UI -180 -280, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI -180 -330; garbage none" },
		{ "game=still camera=over height=20 then=swing off", "PlayerCastingBar CENTER UI -180 -180, PersonalResourceDisplay CENTER UI -590 -230, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI -180 -330; garbage none" },
		{ "game=still camera=over height=20 then=all off", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=moving camera=behind height=0 then=none", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=moving camera=behind height=0 then=swing off", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=moving camera=behind height=0 then=all off", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=moving camera=behind height=20 then=none", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=moving camera=behind height=20 then=swing off", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=moving camera=behind height=20 then=all off", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=moving camera=over height=0 then=none", "PlayerCastingBar CENTER UI -180 -200, PersonalResourceDisplay CENTER UI -590 -250, SwingTimerMainHand CENTER UI -180 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI -180 -350; garbage none" },
		{ "game=moving camera=over height=0 then=swing off", "PlayerCastingBar CENTER UI -180 -200, PersonalResourceDisplay CENTER UI -590 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI -180 -350; garbage none" },
		{ "game=moving camera=over height=0 then=all off", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
		{ "game=moving camera=over height=20 then=none", "PlayerCastingBar CENTER UI -180 -180, PersonalResourceDisplay CENTER UI -590 -230, SwingTimerMainHand CENTER UI -180 -280, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI -180 -330; garbage none" },
		{ "game=moving camera=over height=20 then=swing off", "PlayerCastingBar CENTER UI -180 -180, PersonalResourceDisplay CENTER UI -590 -230, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI -180 -330; garbage none" },
		{ "game=moving camera=over height=20 then=all off", "PlayerCastingBar CENTER UI 0 -200, PersonalResourceDisplay CENTER UI -410 -250, SwingTimerMainHand CENTER UI 0 -300, SwingTimerOffHand TOP SwingTimerMainHandFrame 0 -4, EssentialRow CENTER UI 0 -350; garbage none" },
	},
})

-- Resting while steady (2026-12-02): standing still with nothing easing, the
-- follower looks in full only every quarter second (it read every frame's
-- anchors every frame: 0.167 ms a frame, run q335a); the game moving a followed
-- frame (its SetPoint, hooked) wakes it every frame it does; the camera's
-- offset changing moves the frames from the next frame on. Full looks counted
-- by ns.ShoulderModelScale, which a look over your shoulder asks once.
do
	local looks = 0
	local scale = ns.ShoulderModelScale
	ns.ShoulderModelScale = function(...) looks = looks + 1 return scale(...) end
	local db = ns.db
	db.shoulderCam, db.shoulderCamFrames, db.shoulderCamFramesHeight, db.shoulderCamFollowSwing = true, true, 0, true
	cvars.test_cameraOverShoulder = "1.5"
	local cast, row = Fake("PlayerCastingBarFrame"), Fake("EssentialCooldownViewer")
	cast:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
	row:SetPoint("CENTER", UIParent, "CENTER", 0, -350)
	local self = { Hide = function() end }
	local function Run(ticks, moving)
		looks = 0
		for i = 1, ticks do
			clock = clock + 1 / 60
			if moving then
				row:ClearAllPoints()
				row:SetPoint("CENTER", UIParent, "CENTER", i % 2 == 0 and 0 or 2, -350)
			end
			follow(self, 1 / 60)
		end
		return looks
	end
	Run(200) -- (settled over your shoulder)
	local still = Run(600)
	print(("%s shoulder-follow rest: standing still, %d full looks in 600 frames (a quarter second apart: about 40)")
		:format(still <= 60 and "PASS" or "FAIL", still))
	local moving = Run(600, true)
	print(("%s shoulder-follow rest: the game moving a followed frame every frame, %d full looks in 600 frames (every frame)")
		:format(moving >= 590 and "PASS" or "FAIL", moving))
	Run(200)
	local before = cast.pts[1][4]
	cvars.test_cameraOverShoulder = "0"
	Run(2)
	local after = cast.pts[1][4]
	print(("%s shoulder-follow rest: the camera back behind you, the cast bar starts back at once (%.1f to %.1f in 2 frames)")
		:format(after > before + 1 and "PASS" or "FAIL", before, after))
	ns.ShoulderModelScale = scale
end

-- Looking on hooks (2026-12-02): what each frame hangs on is kept from look
-- to look. The PRD on a holder of the game's that isn't followed moves by
-- itself; the game hangs that holder under the cast bar: the PRD now rides
-- along with the bar, back on its own place, within a look (REST_LOOK, 0.25 s).
-- Then the holder's taken off the bar again: the PRD moves by itself again.
do
	local db = ns.db
	db.shoulderCam, db.shoulderCamFrames, db.shoulderCamFramesHeight = true, true, 0
	db.shoulderCamFollowPRD, db.shoulderCamFollowCast = true, true
	cvars.test_cameraOverShoulder = "1.5"
	local cast, prd = Fake("PlayerCastingBarFrame"), Fake("PersonalResourceDisplayFrame")
	local holder = Fake("SomeGameHolder")
	cast:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
	holder:SetPoint("CENTER", UIParent, "CENTER", 0, -260)
	prd:SetPoint("TOP", holder, "TOP", 0, 0)
	local self = { Hide = function() end }
	local function Run(ticks)
		for _ = 1, ticks do
			clock = clock + 1 / 60
			follow(self, 1 / 60)
		end
	end
	Run(300)
	local alone = prd.pts[1][4]
	holder:ClearAllPoints()
	holder:SetPoint("TOP", cast, "BOTTOM", 0, -4)
	Run(20) -- (a third of a second: a look at most REST_LOOK on)
	local riding = prd.pts[1][4]
	holder:ClearAllPoints()
	holder:SetPoint("CENTER", UIParent, "CENTER", 0, -260)
	Run(60)
	local again = prd.pts[1][4]
	print(("%s shoulder-follow chain: the PRD on a holder of the game's moves by itself (%.0f), rides along once the "
		.. "holder's hung under the cast bar (%.0f, its own place), moves by itself again once it's off (%.0f)"):format(
		(alone < -100 and math.abs(riding) < 1 and again < -100) and "PASS" or "FAIL", alone, riding, again))
end

-- The PRD and a cast bar the game hasn't placed yet, by client (fix card
-- Tools/audits/2026-12-10-prd-cast-gate.md). The bar at the screen's top left till
-- the first cast (retail, run qe142), or where the game put it at load (placed); hidden
-- either way till that cast.
-- Each cell: the PRD before the first cast and after it. Since 2026-12-11 (the user:
-- "all elements should be based off a default anchor point not each other") the PRD
-- no longer lines up under the bar: its own place slid with you (-590) on every
-- client, before and after the cast. (Till then: retail waited for the cast and
-- went under the bar, elsewhere under the bar at once; -1036 before qe142's fix.)
Matrix.Run({
	name = "prd-cast-gate",
	fixed = { client = client },
	dims = {
		{ "bar", { "unplaced", "placed" } },
	},
	cell = function(c)
		local db = ns.db
		db.shoulderCam, db.shoulderCamFrames, db.shoulderCamFramesHeight = true, true, 0
		db.shoulderCamFollowPRD, db.shoulderCamFollowCast = true, true
		db.shoulderCamFollowSwing = false
		cvars.test_cameraOverShoulder = "1.5"
		local cast, prd = Fake("PlayerCastingBarFrame"), Fake("PersonalResourceDisplayFrame")
		local unplaced = c.bar == "unplaced"
		cast.shown, cast.placed = false, not unplaced
		cast.GetCenter = function(self) return (self.placed and 960 or 104) + (self.pts[1] and self.pts[1][4] or 0), 500 end
		if unplaced then
			cast:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
		else
			cast:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
		end
		prd:SetPoint("CENTER", UIParent, "CENTER", -410, -250)
		local self = { Hide = function() end }
		local function Run(ticks)
			for _ = 1, ticks do
				clock = clock + 1 / 60
				follow(self, 1 / 60)
			end
		end
		Run(300)
		local before = prd.pts[1][4]
		cast.placed, cast.shown = true, true
		cast:ClearAllPoints()
		cast:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
		Run(120)
		local after = prd.pts[1][4]
		local function Where(x)
			if math.abs(x + 590) < 2 then return "own place" end
			if math.abs(x + 180) < 2 then return "under the bar" end
			return ("%.0f"):format(x)
		end
		return ("before a cast %s, after %s"):format(Where(before), Where(after))
	end,
	pins = {
		{ "bar=placed", "before a cast own place, after own place" },
		{ "bar=unplaced", "before a cast own place, after own place" },
	},
})

-- Each frame's own place (2026-12-11, mock A): its Up/down (<key>Height) and
-- Left/right (<key>Across) move only that frame. Left/right is + right on the right
-- shoulder and mirrored on the left. A frame hung on another of ours (Forever's cast
-- bar under the PRD) gets that one's own values taken back off, so it sits from its
-- own place too. Settings: the cast bar Left/right +50, Up/down +30; the PRD
-- Left/right -40. The camera 1.5 yards over your shoulder slides all 180 toward you.
-- Each cell: where each frame's middle is across (from the screen's middle) and its
-- point's height, settled.
-- Right: cast -180 +50 = -130 up 30; PRD -410 -180 -40 = -630. Left (slide +180,
-- Left/right mirrored): cast 180 -50 = 130; PRD -410 +180 +40 = -190. Hung on the
-- PRD (its own place the PRD's, -410): right -410 -180 +50 = -540, left -280.
Matrix.Run({
	name = "own-place",
	fixed = { client = client },
	dims = {
		{ "side", { "right", "left" } },
		{ "cast", { "alone", "on PRD" } },
		-- (All frames' Left/right (shoulderCamFramesAcross), 2026-12-11: +20 on every frame
		-- that moves, mirrored; one hung on another gets it once, through that one.)
		{ "all", { 0, 20 } },
	},
	cell = function(c)
		local db = ns.db
		db.shoulderCam, db.shoulderCamFrames, db.shoulderCamFramesHeight = true, true, 0
		db.shoulderCamFollowPRD, db.shoulderCamFollowCast = true, true
		db.shoulderCamFollowSwing = false
		db.shoulderCamSide = c.side
		db.shoulderCamFollowCastAcross, db.shoulderCamFollowCastHeight = 50, 30
		db.shoulderCamFollowPRDAcross, db.shoulderCamFollowPRDHeight = -40, 0
		db.shoulderCamFramesAcross = c.all
		cvars.test_cameraOverShoulder = c.side == "left" and "-1.5" or "1.5"
		local cast, prd = Fake("PlayerCastingBarFrame"), Fake("PersonalResourceDisplayFrame")
		prd:SetPoint("CENTER", UIParent, "CENTER", -410, -250)
		if c.cast == "on PRD" then
			cast:SetPoint("TOP", prd, "BOTTOM", 0, -4)
		else
			cast:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
		end
		local self = { Hide = function() end }
		for _ = 1, 300 do
			clock = clock + 1 / 60
			follow(self, 1 / 60)
		end
		local castX, prdX = cast:GetCenter() - 960, prd:GetCenter() - 960
		db.shoulderCamFollowCastAcross, db.shoulderCamFollowCastHeight, db.shoulderCamFollowPRDAcross = 0, 0, 0
		db.shoulderCamFramesAcross, db.shoulderCamSide = 0, "right"
		return ("cast %.0f up %.0f, PRD %.0f"):format(castX, cast.pts[1][5] - (c.cast == "on PRD" and -4 or -200), prdX)
	end,
	pins = {
		{ "side=right cast=alone all=0", "cast -130 up 30, PRD -630" },
		{ "side=left cast=alone all=0", "cast 130 up 30, PRD -190" },
		{ "side=right cast=on PRD all=0", "cast -540 up 30, PRD -630" },
		{ "side=left cast=on PRD all=0", "cast -280 up 30, PRD -190" },
		-- (All frames +20: 20 more toward the right on the right shoulder, the left on the left.)
		{ "side=right cast=alone all=20", "cast -110 up 30, PRD -610" },
		{ "side=left cast=alone all=20", "cast 110 up 30, PRD -210" },
		{ "side=right cast=on PRD all=20", "cast -520 up 30, PRD -610" },
		{ "side=left cast=on PRD all=20", "cast -300 up 30, PRD -210" },
	},
})

-- The slide's stop beside your player frame (2026-12-13, the user: the Follow HUD's
-- on any layout now, and the player frame can't slide with it; drive.side). The swing
-- timer is 120 wide in the middle, its off hand under it, the essential row 300 wide
-- higher up; the alerts round you are on your body. The camera slides all 180. Your
-- player frame (mine), its drawn edge 100 from the swing timer unless it says so:
--   shown, faded (it comes up in fights), addon (another addon's in its place): the
--     whole HUD stops with the swing timer 4 short of it;
--   down (faded, and fights don't bring it up), none, low (under them), far (clear of
--     the whole slide), box (only its empty box is in the way, not its art), over
--     (over the swing timer to start with, the player's own layout): all the way.
-- own: the swing timer's own Left/right, mirrored: it counts, the rest slide the same.
-- Each cell: the swing timer's edge nearest yours, how far the row and the alerts slid,
-- and the garbage the settled looks made.
local function Sized(name, x, y, width, height)
	local f = Fake(name)
	f.y, f.width, f.height = y, width, height
	function f.IsVisible(self) return self.shown end
	function f.GetEffectiveAlpha(self) return self.alpha or 1 end
	function f.GetRect(self) return self:GetCenter() - self.width / 2, self.y - self.height / 2, self.width, self.height end
	f:SetPoint("CENTER", UIParent, "CENTER", x, y - 540)
	return f
end
local function SideScene(c)
	local db = ns.db
	local sign = c.side == "left" and -1 or 1
	db.shoulderCam, db.shoulderCamFrames, db.shoulderCamFramesHeight = true, true, 0
	for _, key in ipairs({ "Cast", "PRD", "Essential", "Swing", "SpellAlerts" }) do db["shoulderCamFollow" .. key] = true end
	db.shoulderCamSide, db.shoulderCamFollowSwingAcross = c.side, c.own
	cvars.test_cameraOverShoulder = c.side == "left" and "-1.5" or "1.5"
	_G.PlayerCastingBarFrame, _G.PersonalResourceDisplayFrame = false, false
	local main, off = Sized("SwingTimerMainHandFrame", 0, 300, 120, 12), Sized("SwingTimerOffHandFrame", 0, 284, 120, 12)
	off:ClearAllPoints()
	off:SetPoint("TOP", main, "BOTTOM", 0, -4)
	local row, alerts = Sized("EssentialCooldownViewer", 0, 400, 300, 40), Sized("SpellActivationOverlayFrame", 0, 500, 200, 200)
	-- (Yours: its box 16 wider than its art each side, as the game's.)
	-- (box: the whole slide ends between the two, the swing timer's own Left/right with it.)
	local edge = c.mine == "far" and 300 or c.mine == "over" and 20 or c.mine == "box" and 245 - c.own or 160
	local x, y = -sign * (edge + 100), c.mine == "low" and 100 or 300
	local mine = c.mine ~= "none" and Sized(c.mine == "addon" and "SomeAddonPlayer" or "PlayerFrame", x, y, 232, 100) or nil
	if c.mine ~= "addon" then
		_G.SomeAddonPlayer = false
		if mine then
			mine.PlayerFrameContainer = Sized("FakeArtHolder", x, y, 232, 100)
			mine.PlayerFrameContainer.FrameTexture = Sized("FakeArt", x, y, 200, 70)
		else
			_G.PlayerFrame = false
		end
	else
		mine.width = 200
		_G.PlayerFrame = false
	end
	if c.mine == "faded" or c.mine == "down" then mine.alpha = 0 end
	db.combatShow.player = not (c.mine == "down" or c.mine == "unsaid" or c.mine == "unsaid up")
	-- (unsaid: it has faded by your secret health, so the game gives no effective alpha
	-- (nil, run q0e47): our own fade's says whether it's hidden or up.)
	ns.managed = {}
	if c.mine == "unsaid" or c.mine == "unsaid up" then
		mine.GetEffectiveAlpha = function() return nil end
		ns.managed = { { frame = main, alpha = 1 }, { frame = mine, alpha = c.mine == "unsaid" and 0 or 1 } }
	end
	return main, off, row, alerts, sign
end
local standIns = ns.rowStandIns.player
local STOPPED, WHOLE = "swing timer 4 short", "swing timer all the way"
Matrix.Run({
	name = "player-stop",
	fixed = { client = client },
	dims = {
		{ "side", { "right", "left" } },
		{ "mine", { "shown", "faded", "addon", "down", "none", "low", "far", "box", "over", "unsaid", "unsaid up" } },
		{ "own", { 0, -20 } },
	},
	cell = function(c)
		local main, off, row, alerts, sign = SideScene(c)
		ns.rowStandIns.player = { "SomeAddonPlayer" }
		local self = { Hide = function() end }
		local function Run(ticks)
			for _ = 1, ticks do
				clock = clock + 1 / 60
				follow(self, 1 / 60)
			end
		end
		Run(300)
		collectgarbage("collect")
		collectgarbage("stop")
		local before = collectgarbage("count")
		Run(1000)
		local kb = collectgarbage("count") - before
		collectgarbage("restart")
		local at = -sign * (main:GetCenter() - 960) + 60 -- (its edge nearest yours, from the middle)
		local slid, free = -sign * (row:GetCenter() - 960), -sign * (alerts:GetCenter() - 960)
		local rides = math.abs(off:GetCenter() - main:GetCenter()) < 0.6
		-- (Wide open again: it goes on the rest of the way by itself.)
		if _G.PlayerFrame then _G.PlayerFrame.shown = false end
		if _G.SomeAddonPlayer then _G.SomeAddonPlayer.shown = false end
		Run(120)
		local after = -sign * (row:GetCenter() - 960)
		c.db = nil
		ns.db.shoulderCamFollowSwingAcross, ns.db.shoulderCamSide, ns.rowStandIns.player = 0, "right", standIns
		return ("%s, the row %.0f, the alerts %.0f%s; yours gone, the row %.0f; garbage %s"):format(
			math.abs(at - 156) < 0.6 and STOPPED or math.abs(at - (240 - c.own)) < 0.6 and WHOLE or ("swing timer at %.1f"):format(at),
			slid, free, rides and "" or ", the off hand left behind", after, kb < 1 and "none" or ("%.0f KB"):format(kb))
	end,
	pins = {
		{ "", WHOLE .. ", the row 180, the alerts 180; yours gone, the row 180; garbage none" },
		{ "mine=shown own=0", STOPPED .. ", the row 96, the alerts 180; yours gone, the row 180; garbage none" },
		{ "mine=faded own=0", STOPPED .. ", the row 96, the alerts 180; yours gone, the row 180; garbage none" },
		{ "mine=addon own=0", STOPPED .. ", the row 96, the alerts 180; yours gone, the row 180; garbage none" },
		{ "mine=shown own=-20", STOPPED .. ", the row 76, the alerts 180; yours gone, the row 180; garbage none" },
		{ "mine=faded own=-20", STOPPED .. ", the row 76, the alerts 180; yours gone, the row 180; garbage none" },
		{ "mine=unsaid up own=0", STOPPED .. ", the row 96, the alerts 180; yours gone, the row 180; garbage none" },
		{ "mine=unsaid up own=-20", STOPPED .. ", the row 76, the alerts 180; yours gone, the row 180; garbage none" },
		{ "mine=addon own=-20", STOPPED .. ", the row 76, the alerts 180; yours gone, the row 180; garbage none" },
	},
})

-- What the stop costs a full look (they come 4 a second standing still, every frame
-- as the camera moves): the same looks with it and without, and the calls it makes.
do
	local side, Stop = ns.ShoulderSide, ns.ShoulderSide and ns.ShoulderSide.Stop
	if side then
		SideScene({ side = "right", mine = "shown", own = 0 })
		local self = { Hide = function() end }
		local rects = 0
		for _, name in ipairs({ "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "EssentialCooldownViewer", "PlayerFrame" }) do
			local GetRect = _G[name].GetRect
			_G[name].GetRect = function(...) rects = rects + 1 return GetRect(...) end
		end
		local function Looks(n)
			local from = os.clock()
			for _ = 1, n do
				clock = clock + 0.26 -- (past the rest: each a full look)
				follow(self, 1 / 60)
			end
			return (os.clock() - from) / n * 1000
		end
		Looks(300)
		rects = 0
		Looks(100)
		local reads = rects / 100
		local with = math.min(Looks(4000), Looks(4000), Looks(4000))
		side.Stop = function(slide) return slide end
		Looks(300)
		local without = math.min(Looks(4000), Looks(4000), Looks(4000))
		side.Stop = Stop
		print(("%s player-stop cost: a full look %.4f ms with it, %.4f without (offline); %.1f places read a look")
			:format(reads <= 6 and "PASS" or "FAIL", with, without, reads))
		-- (Behind you: not a place read.)
		cvars.test_cameraOverShoulder = "0"
		Looks(200)
		rects = 0
		Looks(100)
		print(("%s player-stop cost: the camera behind you, %d places read"):format(rects == 0 and "PASS" or "FAIL", rects))
	end
end
