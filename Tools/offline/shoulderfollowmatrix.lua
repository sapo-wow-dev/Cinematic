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

-- Text on You's row (2026-12-13, WoW Forever): where its copy of the game's text goes
-- (ns.ShoulderTextSpot), with no frame of its own: the body's slide (180 toward you), its
-- own Left/right +50 and Up/down +30, All frames' +20 and +10, mirrored as the frames'.
if client == "forever" then Matrix.Run({
	name = "text-spot",
	fixed = { client = client },
	dims = { { "side", { "right", "left" } }, { "row", { "on", "off" } }, { "cam", { "over", "behind" } } },
	cell = function(c)
		local db = ns.db
		db.shoulderCam, db.shoulderCamFrames, db.shoulderCamSide = true, true, c.side
		db.shoulderCamFollowSelfText = c.row == "on"
		db.shoulderCamFollowSelfTextAcross, db.shoulderCamFollowSelfTextHeight = 50, 30
		db.shoulderCamFramesAcross, db.shoulderCamFramesHeight = 20, 10
		cvars.test_cameraOverShoulder = c.cam == "behind" and "0" or c.side == "left" and "-1.5" or "1.5"
		local self = { Hide = function() end }
		for _ = 1, 300 do
			clock = clock + 1 / 60
			follow(self, 1 / 60)
		end
		local x, y = ns.ShoulderTextSpot()
		local follows = ns.ShoulderTextFollows()
		db.shoulderCamFollowSelfText, db.shoulderCamFollowSelfTextAcross, db.shoulderCamFollowSelfTextHeight = false, 0, 0
		db.shoulderCamFramesAcross, db.shoulderCamFramesHeight, db.shoulderCamSide = 0, 0, "right"
		return follows and ("%.0f up %.0f"):format(x + 0, y) or "the game's"
	end,
	pins = {
		{ "row=off", "the game's" },
		{ "side=right row=on cam=over", "-110 up 40" },
		{ "side=left row=on cam=over", "110 up 40" },
		{ "row=on cam=behind", "0 up 0" },
	},
}) end

-- Craft Vision's row (2026-12-23, dev only): the same spot for its hands and rings, no frame
-- (ns.ShoulderCraftSpot), with the same settings as Text on You above.
Matrix.Run({
	name = "craft-spot",
	fixed = { client = client },
	dims = { { "side", { "right", "left" } }, { "row", { "on", "off" } }, { "cam", { "over", "behind" } } },
	cell = function(c)
		local db = ns.db
		db.shoulderCam, db.shoulderCamFrames, db.shoulderCamSide = true, true, c.side
		db.shoulderCamFollowCraftVision = c.row == "on"
		db.shoulderCamFollowCraftVisionAcross, db.shoulderCamFollowCraftVisionHeight = 50, 30
		db.shoulderCamFramesAcross, db.shoulderCamFramesHeight = 20, 10
		cvars.test_cameraOverShoulder = c.cam == "behind" and "0" or c.side == "left" and "-1.5" or "1.5"
		local self = { Hide = function() end }
		for _ = 1, 300 do
			clock = clock + 1 / 60
			follow(self, 1 / 60)
		end
		local x, y = ns.ShoulderCraftSpot()
		local follows = ns.ShoulderCraftFollows()
		db.shoulderCamFollowCraftVision, db.shoulderCamFollowCraftVisionAcross, db.shoulderCamFollowCraftVisionHeight = false, 0, 0
		db.shoulderCamFramesAcross, db.shoulderCamFramesHeight, db.shoulderCamSide = 0, 0, "right"
		return follows and ("%.0f up %.0f"):format(x + 0, y) or "stays"
	end,
	pins = {
		{ "row=off", "stays" },
		{ "side=right row=on cam=over", "-110 up 40" },
		{ "side=left row=on cam=over", "110 up 40" },
		{ "row=on cam=behind", "0 up 0" },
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
--     swing timer stops 4 short of it, the row above goes on (till 2026-12-13 the whole
--     HUD stopped with the first: the row 96 then);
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
	local unsaid = c.mine == "unsaid" or c.mine == "unsaid up" or c.mine == "unsaid game"
	db.combatShow.player = not (c.mine == "down" or unsaid)
	-- (unsaid: it has faded by your secret health, so the game gives no effective alpha
	-- (nil, run q0e47): our own fade's says whether it's hidden or up.)
	ns.managed = {}
	-- (unsaid game: kept up by your secret health or mana, the game sets its alpha: ours
	-- is 0 and it may be up, so it counts. Run q6e45, a shaman.)
	if unsaid then
		mine.GetEffectiveAlpha = function() return nil end
		ns.managed = { { frame = main, alpha = 1 }, { frame = mine, alpha = c.mine == "unsaid up" and 1 or 0,
			manaSecret = c.mine == "unsaid game" and { powerType = 0, share = 0.5 } or nil } }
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
		{ "mine", { "shown", "faded", "addon", "down", "none", "low", "far", "box", "over", "unsaid", "unsaid up", "unsaid game" } },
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
		{ "mine=shown", STOPPED .. ", the row 180, the alerts 180; yours gone, the row 180; garbage none" },
		{ "mine=faded", STOPPED .. ", the row 180, the alerts 180; yours gone, the row 180; garbage none" },
		{ "mine=addon", STOPPED .. ", the row 180, the alerts 180; yours gone, the row 180; garbage none" },
		{ "mine=unsaid game", STOPPED .. ", the row 180, the alerts 180; yours gone, the row 180; garbage none" },
		{ "mine=unsaid up", STOPPED .. ", the row 180, the alerts 180; yours gone, the row 180; garbage none" },
	},
})

-- Each frame's own stop (2026-12-13, the user: the cast bar seemed late on the game's
-- Modern layout). You're 200 to the side; your player frame's art is 317 from the middle,
-- 264.5-335.5 up (Modern's on Forever, 2867 x 1200). Frames, each: across, up, wide, high.
--   modern: the Modern stack, the swing timer 426 wide, shown at alpha 0: it stops at 100,
--     the rest go all the way (one stop for all held every one at 100);
--   chain: the cast bar (400 wide) riding on the PRD (300 wide), hidden: they stop together
--     where the bar would touch, as with it shown (chain cast), so no cast moves the PRD;
--     chain gone: the bar put away by another addon (its events taken): the PRD's own stop;
--     chain other: a hidden swing timer in the bar's place: it may never show, the same;
--   beside: three at one height, 20 and 10 apart: the first stops at your frame, the next
--     4 short of it, the third 4 short of that one; near: 2 apart already, so kept 2 apart;
--     hidden: the one that stops is hidden (a cast bar between casts): the same;
--   rows: the same three on rows of their own: only the first, by your frame, stops;
--   over: the second over the first on its own place (the player's own layout): all the way.
-- Each cell: each frame's slide; whether one ever touched your frame or another it's clear
-- of, over the whole time: sliding in, zoomed in and out again, the other shoulder and back.
do
	local LAYOUTS = {
		modern = { { "UtilityCooldownViewer", 0, 181, 198, 58 }, { "EssentialCooldownViewer", 0, 245, 98, 50 },
			{ "SwingTimerMainHandFrame", 0, 295, 426, 30, alpha = 0 }, { "PlayerCastingBarFrame", 0, 325.5, 208, 11, hidden = true } },
		chain = { { "PersonalResourceDisplayFrame", 0, 300, 300, 20 },
			{ "PlayerCastingBarFrame", 0, 280, 400, 11, hidden = true, on = 1 } },
		["chain cast"] = { { "PersonalResourceDisplayFrame", 0, 300, 300, 20 }, { "PlayerCastingBarFrame", 0, 280, 400, 11, on = 1 } },
		["chain gone"] = { { "PersonalResourceDisplayFrame", 0, 300, 300, 20 },
			{ "PlayerCastingBarFrame", 0, 280, 400, 11, hidden = true, on = 1, gone = true } },
		["chain other"] = { { "PersonalResourceDisplayFrame", 0, 300, 300, 20 },
			{ "SwingTimerMainHandFrame", 0, 280, 400, 11, hidden = true, on = 1 } },
		beside = { { "SwingTimerMainHandFrame", -100, 300, 120, 30 }, { "EssentialCooldownViewer", 30, 300, 100, 30 },
			{ "UtilityCooldownViewer", 110, 300, 40, 30 } },
		["beside near"] = { { "SwingTimerMainHandFrame", -100, 300, 120, 30 }, { "EssentialCooldownViewer", 12, 300, 100, 30 } },
		["beside hidden"] = { { "PlayerCastingBarFrame", -100, 300, 120, 30, hidden = true }, { "EssentialCooldownViewer", 30, 300, 100, 30 } },
		rows = { { "SwingTimerMainHandFrame", -100, 300, 120, 30 }, { "EssentialCooldownViewer", 30, 360, 100, 30 },
			{ "UtilityCooldownViewer", 110, 400, 40, 30 } },
		-- (The bar's hidden place clear above your frame, the cast's beside it: run qe0e0
		-- had them 29 apart, the game stacks it afresh as it shows.)
		["hidden higher"] = { { "PlayerCastingBarFrame", -100, 380, 120, 30, hidden = true, castAt = 300 },
			{ "EssentialCooldownViewer", 30, 420, 100, 30 } },
		-- (All frames' Up/down -33, as Vertical offset's drop: on its own place the bar is
		-- above your frame, dropped it's beside it. Run qbccb: it glided to its stop.)
		dropped = { { "PlayerCastingBarFrame", -100, 357.5, 120, 11, hidden = true }, drop = -33 },
		-- (The bar in the game's stack, wide enough to reach your frame from the middle, a
		-- frame of the player's right beside it. Till the first cast it has only the stand-in
		-- place, after one an old one, 29 lower (run qe0e0); the stack says where it'll be.)
		stack = { { "PlayerCastingBarFrame", 0, 300, 300, 12, hidden = true, stack = 276 },
			{ "EssentialCooldownViewer", 180, 300, 40, 20 } },
		["stack alone"] = { { "PlayerCastingBarFrame", 0, 300, 300, 12, hidden = true, stack = 286, empty = true },
			{ "EssentialCooldownViewer", 180, 300, 40, 20 } },
		["stack gone"] = { { "PlayerCastingBarFrame", 0, 300, 300, 12, hidden = true, stack = 276, gone = true },
			{ "EssentialCooldownViewer", 180, 300, 40, 20 } },
		over = { { "SwingTimerMainHandFrame", -100, 300, 120, 30 }, { "EssentialCooldownViewer", -45, 300, 100, 30 } },
	}
	local NAMES = { "PlayerCastingBarFrame", "PersonalResourceDisplayFrame", "SwingTimerMainHandFrame",
		"SwingTimerOffHandFrame", "EssentialCooldownViewer", "UtilityCooldownViewer", "SpellActivationOverlayFrame" }
	local self = { Hide = function() end }
	local zoom = 8
	local function Layout(name, side)
		local db, sign = ns.db, side == "left" and -1 or 1
		db.shoulderCam, db.shoulderCamFrames, db.shoulderCamFramesHeight, db.shoulderCamSide = true, true, 0, side
		for _, key in ipairs({ "Cast", "PRD", "Swing", "Essential", "Utility" }) do
			db["shoulderCamFollow" .. key] = true
			db["shoulderCamFollow" .. key .. "Across"], db["shoulderCamFollow" .. key .. "Height"] = 0, 0
		end
		db.shoulderCamFramesHeight = LAYOUTS[name].drop or 0
		db.combatShow.player = true
		ns.managed = {}
		cvars.test_cameraOverShoulder = tostring(sign * 200 / 120) -- (120 a yard at zoom 8)
		for _, each in ipairs(NAMES) do _G[each] = false end
		_G.BottomManagedFrameContainer = false
		local frames = {}
		for i, each in ipairs(LAYOUTS[name]) do
			local frame = Sized(each[1], sign * each[2], each[3], each[4], each[5])
			frame.shown, frame.alpha = not each.hidden, each.alpha
			-- (Its height as it's placed: off, where the game put it.)
			frame.off = frame.pts[1][5]
			if each[1] == "PlayerCastingBarFrame" then
				frame.unit = "player"
				function frame.IsEventRegistered() return not each.gone end
				function frame.GetParent() return UIParent end
				function frame.IsInDefaultPosition() return each.stack ~= nil end
				frame.isBottomManagedFrame, frame.bottomPadding = true, 8
			end
			if each.stack then
				local container = Sized("BottomManagedFrameContainer", 0, 0, 573, 0)
				container.height = each.empty and 0 or 240
				container.y = each.stack - container.height / 2
				container.spacing = 10
			end
			function frame.GetRect(f)
				return f:GetCenter() - f.width / 2, f.y - f.height / 2 + (each.on and 0 or f.pts[1][5] - f.off), f.width, f.height
			end
			if each.on then
				frame:ClearAllPoints()
				frame:SetPoint("TOP", frames[each.on], "BOTTOM", 0, -4)
			end
			frames[i] = frame
		end
		local mine = Sized("PlayerFrame", -sign * 416.2, 300, 232, 100)
		mine.PlayerFrameContainer = Sized("FakeArtHolder", -sign * 416.2, 300, 232, 100)
		mine.PlayerFrameContainer.FrameTexture = Sized("FakeArt", -sign * 416.2, 300, 198, 71)
		return frames, mine.PlayerFrameContainer.FrameTexture, sign
	end
	local function Gap(a, b) -- (how far apart across, nil: not at one height)
		local l, t, w, h = a:GetRect()
		local l2, t2, w2, h2 = b:GetRect()
		if t >= t2 + h2 or t2 >= t + h then return nil end
		return math.max(l2 - (l + w), l - (l2 + w2))
	end
	local function Tick(frames, art, clear, worst)
		clock = clock + 1 / 60
		follow(self, 1 / 60)
		for i, a in ipairs(frames) do
			-- (Riding and hidden: it doesn't count, by the rule.)
			if clear[i].counts then
				for j = 0, i - 1 do
					local gap = clear[i][j] and (j == 0 or clear[j].seen) and Gap(a, j == 0 and art or frames[j])
					if gap then worst = math.min(worst, gap) end
				end
			end
		end
		return worst
	end
	-- (Which are clear of each other on their own places: 0 is your frame.)
	local function Clear(frames, art, layout)
		local clear = {}
		for i, a in ipairs(frames) do
			local each = LAYOUTS[layout][i]
			clear[i] = { counts = not (each.hidden and (each.on or each.gone)), seen = not each.gone }
			for j = 0, i - 1 do
				local gap = Gap(a, j == 0 and art or frames[j])
				clear[i][j] = gap ~= nil and gap >= 0
			end
		end
		return clear
	end
	rawset(_G, "GetCameraZoom", function() return zoom end)
	Matrix.Run({
		name = "own-stop",
		fixed = { client = client },
		dims = {
			{ "side", { "right", "left" } },
			{ "layout", { "modern", "chain", "chain cast", "chain gone", "chain other", "stack", "stack gone", "beside", "beside near", "beside hidden", "rows", "over" } },
		},
		cell = function(c)
			zoom = 8
			local frames, art, sign = Layout(c.layout, c.side)
			local clear, worst = Clear(frames, art, c.layout), math.huge
			local home = {}
			for i, frame in ipairs(frames) do home[i] = frame:GetCenter() end
			for _ = 1, 300 do worst = Tick(frames, art, clear, worst) end
			local out = {}
			for i, frame in ipairs(frames) do out[i] = ("%.0f"):format(-sign * (frame:GetCenter() - home[i])) end
			local slid = table.concat(out, " ")
			-- (Zoomed right in and out, the other shoulder, and back here: the same.)
			for _, step in ipairs({ { 4, sign }, { 15, sign }, { 8, -sign }, { 8, sign } }) do
				zoom = step[1]
				cvars.test_cameraOverShoulder = tostring(step[2] * 200 / 120)
				ns.db.shoulderCamSide = step[2] < 0 and "left" or "right"
				for _ = 1, 240 do worst = Tick(frames, art, clear, worst) end
			end
			for i, frame in ipairs(frames) do out[i] = ("%.0f"):format(-sign * (frame:GetCenter() - home[i])) end
			zoom = 8
			return ("%s; nearest %s%s"):format(slid, worst == math.huge and "none" or ("%.0f"):format(worst),
				table.concat(out, " ") == slid and "" or ("; after zooms and swaps " .. table.concat(out, " ")))
		end,
		pins = {
			{ "layout=modern", "200 200 100 200; nearest 4" },
			{ "layout=chain", "113 113; nearest 54" },
			{ "layout=stack", "163 169; nearest 4" },
			{ "layout=stack gone", "200 200; nearest 77" },
			{ "layout=chain gone", "163 163; nearest 4" },
			{ "layout=chain other", "163 163; nearest 4" },
			{ "layout=chain cast", "113 113; nearest 4" },
			{ "layout=beside", "153 169 175; nearest 4" },
			{ "layout=beside near", "153 153; nearest 2" },
			{ "layout=beside hidden", "153 169; nearest 4" },
			{ "layout=rows", "153 200 200; nearest 4" },
			{ "layout=over", "153 200; nearest 4" },
		},
	})
	-- A cast starting while settled: the bar shown on the game's own place, put there again
	-- by the game (first: it had no place at all before, Forever's first cast). From the
	-- next look on it's at its own stop, and nothing else moves. (none: not even the
	-- stand-in place the game gives it on Forever, TOPLEFT of the screen.)
	Matrix.Run({
		name = "own-stop-cast",
		fixed = { client = client },
		dims = { { "side", { "right", "left" } }, { "layout", { "modern", "beside hidden", "hidden higher", "dropped", "chain",
			"stack", "stack alone" } }, { "cast", { "none", "first", "later" } } },
		cell = function(c)
			local frames, _, sign = Layout(c.layout, c.side)
			local bar = _G.PlayerCastingBarFrame
			local x = bar.pts[1][4]
			local rect = bar.GetRect
			local each
			for _, line in ipairs(LAYOUTS[c.layout]) do if line[1] == "PlayerCastingBarFrame" then each = line end end
			local chained = each.on -- (on another: its place is there all along)
			if chained then -- (nothing to set up)
			elseif c.cast == "none" then
				bar:ClearAllPoints()
				bar.GetRect = function(f) if f.n == 0 then return nil end return rect(f) end
			elseif c.cast == "first" then
				bar:ClearAllPoints()
				bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
				bar.GetRect = function(f)
					if f.pts[1][1] == "TOPLEFT" then return f.pts[1][4], 1080 + f.pts[1][5] - f.height, f.width, f.height end
					return rect(f)
				end
			elseif each.stack then
				bar.y = bar.y - 29
			end
			for _ = 1, 300 do clock = clock + 1 / 60 follow(self, 1 / 60) end
			local others, was = {}, {}
			for _, frame in ipairs(frames) do
				if frame ~= bar then others[#others + 1] = frame was[#others] = frame:GetCenter() end
			end
			bar.shown = true
			if not chained then
				bar.y = each.castAt or each[3]
				bar:ClearAllPoints()
				bar.off = -300
				bar:SetPoint("CENTER", UIParent, "CENTER", x, -300)
			end
			local from, least, most, moved = bar:GetCenter(), math.huge, -math.huge, 0
			for _ = 1, 120 do
				clock = clock + 1 / 60
				follow(self, 1 / 60)
				local slid = -sign * (bar:GetCenter() - from)
				least, most = math.min(least, slid), math.max(most, slid)
				for i, frame in ipairs(others) do moved = math.max(moved, math.abs(frame:GetCenter() - was[i])) end
			end
			return ("the bar %s, the others moved %.0f"):format(most - least < 0.5 and ("at %.0f"):format(most)
				or ("glides %.0f to %.0f"):format(least, most), moved):gsub("%-0,", "0,")
		end,
		pins = {
			{ "layout=modern", "the bar at 200, the others moved 0" },
			{ "layout=dropped", "the bar at 153, the others moved 0" },
			{ "layout=hidden higher","the bar at 153, the others moved 0" },
			{ "layout=beside hidden cast=later","the bar at 153, the others moved 0" },
			-- (Not a real one: a bar the player moved has its place at once, hidden or not.)
			{ "layout=beside hidden cast=first", "the bar at 153, the others moved 31" },
			{ "layout=beside hidden cast=none", "the bar at 153, the others moved 31" },
			{ "layout=chain", "the bar at 0, the others moved 0" },
			{ "layout=stack", "the bar at 163, the others moved 0" },
			{ "layout=stack alone", "the bar at 163, the others moved 0" },
			{ "layout=stack cast=none", "the bar at 163, the others moved 31" },
			{ "layout=stack alone cast=none", "the bar at 163, the others moved 31" },
		},
	})
	-- What a full look costs with a frame stopped, the Modern stack and three side by side.
	for _, layout in ipairs({ "modern", "beside", "stack" }) do
		local rects, frames = 0, Layout(layout, "right")
		frames[#frames + 1] = _G.PlayerFrame.PlayerFrameContainer.FrameTexture
		frames[#frames + 1] = _G.BottomManagedFrameContainer or nil
		for _, frame in ipairs(frames) do
			local GetRect = frame.GetRect
			frame.GetRect = function(...) rects = rects + 1 return GetRect(...) end
		end
		local function Looks(n)
			local from = os.clock()
			for _ = 1, n do
				clock = clock + 0.26
				follow(self, 1 / 60)
			end
			return (os.clock() - from) / n * 1000
		end
		Looks(300)
		rects = 0
		Looks(100)
		local reads = rects / 100
		collectgarbage("collect")
		collectgarbage("stop")
		local before = collectgarbage("count")
		Looks(1000)
		local kb = collectgarbage("count") - before
		collectgarbage("restart")
		local ms = math.min(Looks(4000), Looks(4000), Looks(4000))
		print(("%s own-stop cost: %s, a full look %.4f ms (offline), %.1f places read, garbage %.1f KB in 1000"):format(
			reads <= 5 and kb < 1 and "PASS" or "FAIL", layout, ms, reads, kb))
	end
	ns.db.shoulderCamSide = "right"
end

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
