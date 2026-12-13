-- The Follow HUD's height as the game puts its frames back on their own places
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-13-follow-hud-dips.md):
--   python -I Tools/offline/run.py Tools/offline/followdropmatrix.lua [forever|retail] < /dev/null
-- The game's stack above the action bars is laid out again on every cast, buff
-- and timer (46 times in 15 s of a fight, run q9ecf): each frame in it back on
-- its own place, before the follower's step in the same frame. Two followed
-- frames: one in the stack, one of the player's own place (the Tracked Bars in
-- the user's video, 2026-12-13, dipping 2 to 4 pixels and easing back each time).
-- Vertical offset's drop on them: stopped by the floor (the action bars' top), or
-- with room to spare, or none; which of the two is the lower one; the stack laid
-- out never, once or every 20 frames, on the same place or 20 higher from then on.
-- Each cell: how far the one the game never touched went from its place and the
-- most it did in 120 frames, then where both ended, under their own places.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local W, H = 2000, 1000
local now = 1000
GetTime = function() return now end
InCombatLockdown = function() return false end
GetCameraZoom = function() return 8 end
UnitIsUnit = function() return false end
GetCVar = function(name) return name == "test_cameraOverShoulder" and "1.7" or name == "cameraFov" and "90" or "0" end
EditModeManagerFrame = { IsEditModeActive = function() return false end, IsShown = function() return false end }
ns.ShoulderCamUnlocked = function() return true end
ns.FeatureYieldedTo = function() return false end
local Setting = ns.Setting
ns.Setting = function(key, ...) if key == "shoulderCam" then return true end return Setting(key, ...) end
hooksecurefunc = function(a, b, c)
	if type(a) ~= "table" or type(a[b]) ~= "function" then return end
	local orig = a[b]
	a[b] = function(...) orig(...) c(...) end
end
for _, parent in ipairs({ UIParent, WorldFrame }) do
	rawset(parent, "GetWidth", function() return W end)
	rawset(parent, "GetHeight", function() return H end)
	rawset(parent, "GetEffectiveScale", function() return 1 end)
end
for name in pairs({ PlayerCastingBarFrame = 1, CastingBarFrame = 1, GamepadPlayerCastingBarFrame = 1,
	PersonalResourceDisplayFrame = 1, CinematicPersonalResource = 1, SwingTimerOffHandFrame = 1, SwingTimerRangedFrame = 1,
	EssentialCooldownViewer = 1, UtilityCooldownViewer = 1, BuffIconCooldownViewer = 1, SpellActivationOverlayFrame = 1,
	SpellActivationOverlayContainerFrame = 1, LossOfControlFrame = 1, CinematicRangeHint = 1, PlayerFrame = 1, PetFrame = 1,
	MainMenuBar = 1, MultiBarBottomLeft = 1, MultiBarBottomRight = 1, OverrideActionBar = 1, PetActionBar = 1, StanceBar = 1 }) do
	rawset(_G, name, false)
end

-- A frame on the screen's bottom edge, its one point's y its bottom.
local function Frame(name, shared)
	local f = shared or {}
	f.pts = {}
	function f.GetName() return name end
	function f.ClearAllPoints(self) self.pts = {} end
	function f.SetPoint(self, point, to, toPoint, x, y) self.pts[#self.pts + 1] = { point, to, toPoint, x, y } end
	function f.GetNumPoints(self) return #self.pts end
	function f.GetPoint(self, i) return unpack(self.pts[i or 1] or {}) end
	function f.GetBottom(self) return self.pts[1] and self.pts[1][5] end
	function f.GetTop(self) return self.pts[1] and self.pts[1][5] + 20 end
	function f.GetLeft(self) return self.pts[1] and W / 2 + self.pts[1][4] - 50 end
	function f.GetRight(self) return self.pts[1] and W / 2 + self.pts[1][4] + 50 end
	function f.GetCenter(self) if self.pts[1] then return W / 2 + self.pts[1][4], self.pts[1][5] + 10 end end
	function f.GetRect(self) if self.pts[1] then return W / 2 + self.pts[1][4] - 50, self.pts[1][5], 100, 20 end end
	function f.GetWidth() return 100 end
	function f.GetHeight() return 20 end
	function f.IsVisible() return true end
	function f.IsShown() return true end
	function f.IsProtected() return false end
	function f.GetAlpha() return 1 end
	function f.GetEffectiveAlpha() return 1 end
	function f.GetEffectiveScale() return 1 end
	function f.GetParent() return UIParent end
	return f
end
rawset(_G, "MainActionBar", Frame("MainActionBar"))
MainActionBar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 80) -- (its top, the floor: 100)
ns.rowStandIns = {}

local db, T = ns.db, ns.ShoulderTilt
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "follow-drop",
	fixed = { client = client },
	dims = { { "drop", { "floored", "free", "none" } }, { "lower", { "stacked", "own" } },
		{ "laid", { "never", "once", "every 20" } }, { "place", { "same", "higher" } } },
	cell = function(c)
		-- (New frames each time: nothing followed before.)
		local stacked, own = Frame("SwingTimerMainHandFrame"), Frame("BuffBarCooldownViewer")
		rawset(_G, "SwingTimerMainHandFrame", stacked)
		rawset(_G, "BuffBarCooldownViewer", own)
		local stackY, ownY = 120, 300
		if c.lower == "own" then stackY, ownY = 300, 120 end
		local function Lay()
			stacked:ClearAllPoints()
			stacked:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, stackY)
		end
		Lay()
		own:SetPoint("BOTTOM", UIParent, "BOTTOM", 400, ownY)
		db.shoulderCam, db.shoulderCamFrames, db.shoulderCamSide = true, true, "right"
		db.shoulderCamFollowSwing, db.shoulderCamFollowBuffBars = true, true
		for _, key in ipairs({ "shoulderCamFramesHeight", "shoulderCamFramesAcross", "shoulderCamFramesFloor" }) do db[key] = 0 end
		db.shoulderCamFramesStrength = 1
		T.k, T.height = 1, c.drop == "none" and 0 or 1
		T.Drop = function() return c.drop == "floored" and 10 or 1 end -- (50 and 5 down, of 20 room)
		local function Step()
			now = now + 1 / 60
			ns.ShoulderFollowStep(UIParent, 1 / 60)
		end
		for _ = 1, 300 do Step() end
		local from, low, high = own:GetBottom(), 0, 0
		if c.place == "higher" and c.laid ~= "never" then stackY = stackY + 20 end
		for i = 0, 119 do
			if c.laid == "once" and i == 0 or c.laid == "every 20" and i % 20 == 0 then Lay() end
			Step()
			low, high = math.min(low, own:GetBottom() - from), math.max(high, own:GetBottom() - from)
		end
		for _ = 1, 120 do Step() end
		local out = ("went %.0f to %.0f; ended %.0f and %.0f under"):format(low + 0.0001, high, stackY - stacked:GetBottom(), ownY - own:GetBottom())
		-- (Let go of, or these two would count in the next cell's floor.)
		db.shoulderCamFrames = false
		for _ = 1, 300 do Step() end
		rawset(_G, "SwingTimerMainHandFrame", false)
		rawset(_G, "BuffBarCooldownViewer", false)
		return out
	end,
	-- (How far it's down: 20 to the floor, 5 with room to spare. Where the stack's is the
	-- lower one and really goes 20 higher, there's 20 more room, and both go down by it.)
	pins = {
		{ "drop=floored", "went 0 to 0; ended 20 and 20 under" },
		{ "drop=free", "went 0 to 0; ended 5 and 5 under" },
		{ "drop=none", "went 0 to 0; ended 0 and 0 under" },
		{ "drop=floored lower=stacked place=higher laid=once", "went -20 to 0; ended 40 and 40 under" },
		{ "drop=floored lower=stacked place=higher laid=every 20", "went -20 to 0; ended 40 and 40 under" },
	},
})
-- luacheck: pop
