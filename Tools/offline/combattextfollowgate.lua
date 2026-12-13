-- The Follow HUD's Floating combat text row costs nothing while it has nothing to move
-- (2026-12-13; Camera/ShoulderCam.lua's ns.CombatTextFollow): no event listened for and
-- no text hooked with the Shoulder Cam, Frames follow you or the row off, nor ever on
-- WoW Forever; ticked mid-session on retail it works with no reload; off again, the
-- events go and the hooks return at once.
--   python -I Tools/offline/run.py Tools/offline/combattextfollowgate.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
local retail = client == "retail"
local srcOf, hooks = setmetatable({}, { __mode = "k" }), 0

-- Two of the game's texts on its CombatText frame, adjusted by what the hook asks.
local function Text()
	local text = { x = 0, moved = 0 }
	function text.GetObjectType() return "FontString" end
	function text.GetEffectiveScale() return 1 end
	function text.GetParent() return _G.CombatText end
	function text.SetPoint(self, _, _, _, x) self.x = x or 0 end
	function text.AdjustPointsOffset(self, x) self.x, self.moved = self.x + x, self.moved + 1 end
	return text
end
local texts = { Text(), Text() }
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	local Create = CreateFrame
	CreateFrame = function(...)
		local frame = Create(...)
		for level = 2, 6 do
			local info = debug.getinfo(level, "S")
			if info and info.source:find("Camera/ShoulderCam.lua", 1, true) then srcOf[frame] = true break end
		end
		return frame
	end
	hooksecurefunc = function(a, b, c)
		if type(a) == "table" and type(b) == "string" and type(c) == "function" and (a == texts[1] or a == texts[2]) then
			hooks = hooks + 1
			local orig = a[b]
			a[b] = function(...) orig(...) c(...) end
		end
	end
	local game = Create("Frame")
	game.GetRegions = function() return texts[1], texts[2] end
	rawset(_G, "CombatText", game)
	rawset(_G, "EditModeManagerFrame", { IsEditModeActive = function() return false end })
	UnitIsUnit = function() return false end
	GetCameraZoom = function() return 8 end
	rawset(UIParent, "GetWidth", function() return 1920 end)
	for _, size in ipairs({ { "GetWidth", 1920 }, { "GetHeight", 1080 } }) do
		rawset(WorldFrame, size[1], function() return size[2] end)
	end
	-- luacheck: pop
end)
local follow, db = ns.CombatTextFollow, ns.db
db.shoulderCamFollowSelfText = false -- (Forever's own copy of the text, another part: selftextstyle.lua)

local failed = 0
local function Check(ok, what)
	if not ok then failed = failed + 1 end
	print(("%s combat text gate %s: %s"):format(ok and "PASS" or "FAIL", client, what))
end
-- (UNIT_COMBAT: only this part of the Shoulder Cam listens for it.)
local function Listening()
	for _, frame in ipairs(wow.frames) do if srcOf[frame] and frame._events.UNIT_COMBAT then return true end end
	return false
end
-- (The stand-in has no page switch on: the Shoulder Cam's setting is its tick.)
local Setting = ns.Setting
ns.Setting = function(key, ...) if key == "shoulderCam" then return db.shoulderCam end return Setting(key, ...) end
local function State(cam, frames, row)
	ns.ShoulderCamUnlocked = function() return true end
	db.shoulderCam, db.shoulderCamFrames, db.shoulderCamFollowCombatText = cam, frames, row
	ns.ApplyShoulderCam()
end

wow.Fire("PLAYER_ENTERING_WORLD")
wow.Fire("UNIT_COMBAT", "player")
Check(not Listening() and hooks == 0, "a fresh install, in the world and hit: no event, no text hooked")
for _, case in ipairs({ { false, true, true, "the Shoulder Cam off" }, { true, false, true, "Frames follow you off" },
	{ true, true, false, "the row unticked" } }) do
	State(case[1], case[2], case[3])
	-- (Turned off after being on: till the frames are home; here nothing is out.)
	for _ = 1, 3 do ns.ShoulderFollowStep(nil, 1) end
	wow.Fire("UNIT_COMBAT", "player")
	Check(not Listening() and hooks == 0, case[4] .. ": no event, no text hooked")
end
State(true, true, true)
if not retail then
	wow.Fire("PLAYER_ENTERING_WORLD")
	wow.Fire("UNIT_COMBAT", "player")
	Check(not Listening() and hooks == 0, "all three on: still none, WoW Forever's texts can't be moved")
	-- (/cine debug cttest hooks them itself and pushes by testShift.)
	follow.HookTexts()
	texts[1]:SetPoint("CENTER", nil, "CENTER", 10, 0)
	Check(texts[1].x == 10 and follow.stats.seen == 0, "hooked by the test, no push asked: the hook does nothing")
	follow.testShift = 300
	texts[1]:SetPoint("CENTER", nil, "CENTER", 10, 0)
	Check(texts[1].x == 310 and follow.stats.slid == 1, "the test's push moves it")
	follow.testShift = nil
else
	Check(Listening() and hooks == 2, "ticked mid-session, no reload: the events on, both texts hooked")
	follow.ResetStats()
	db.shoulderCamFollowCombatTextAcross = 40
	rawset(_G, "GetCVar", (function(was) return function(name)
		if name == "test_cameraOverShoulder" then return "1.5" end
		return was(name)
	end end)(GetCVar))
	for _ = 1, 60 do ns.ShoulderFollowStep(nil, 0.1) end
	texts[1]:SetPoint("CENTER", nil, "CENTER", 10, 0)
	Check(texts[1].moved == 1 and math.abs(texts[1].x - 10) > 1, ("a text is moved as it's placed (%.0f)"):format(texts[1].x - 10))
	wow.Fire("UNIT_COMBAT", "player")
	Check(hooks == 2, "hit again: no text hooked twice")
	db.shoulderCamFollowCombatText = false
	ns.ShoulderUpdateFollow()
	local seen = follow.stats.seen
	texts[1]:SetPoint("CENTER", nil, "CENTER", 10, 0)
	Check(not Listening() and texts[1].x == 10 and follow.stats.seen == seen, "unticked: the events gone, the hook returns at once")
	db.shoulderCamFollowCombatText = true
	ns.ShoulderUpdateFollow()
	texts[1]:SetPoint("CENTER", nil, "CENTER", 10, 0)
	Check(Listening() and hooks == 2 and texts[1].moved == 2, "ticked again: moved again, hooked once")
	db.shoulderCam = false
	ns.ApplyShoulderCam()
	Check(Listening(), "the Shoulder Cam off, the frames still on their way home: the text goes with them")
	rawset(_G, "GetCVar", (function(was) return function(name)
		if name == "test_cameraOverShoulder" then return "0" end
		return was(name)
	end end)(GetCVar))
	for _ = 1, 100 do ns.ShoulderFollowStep(nil, 0.1) end
	Check(not Listening(), "... home: the events gone")
end
-- What a tick of ApplyShoulderCam pays for it: nothing made.
collectgarbage("collect")
collectgarbage("stop")
local before = collectgarbage("count")
for _ = 1, 1000 do follow.Update() end
local kb = collectgarbage("count") - before
collectgarbage("restart")
Check(kb < 1, ("1000 checks of the settings make no garbage (%.1f KB)"):format(kb))
if failed > 0 then print(failed .. " FAILED") end
