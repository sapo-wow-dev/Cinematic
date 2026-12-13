-- /cine debug cttest [steps]: which way of moving the game's floating combat
-- text works (Shoulder Cam's "Floating combat text" row, 2026-11-18). Its
-- messages have a secret text and place on Forever, and hanging them on a
-- stand-in hid them. So one run tries each way in turn, each step just "heal
-- yourself": the text is pushed 300 UI units right of the middle (Shoulder
-- Cam not needed), a screenshot is taken 0.5 s after each of the first two
-- heals or hits on you, and the step's own numbers go in the log (SetPoint
-- calls the hook saw, how many it moved, secret places, errors, what the
-- texts hang on).
--
-- A kit test (Dev/TestKit.lua); the setup logs what the game's combat text
-- has to work with. Steps (numbers as before: /cine debug cttest 3 5):
--   1 game     nothing moved: the text where the game puts it (to compare with)
--   2 sum      put again with the push added to the game's x, y (skipped when secret)
--   3 adjust   AdjustPointsOffset by the push (the game sums it)
--   4 stand    hung on a stand-in frame over the game's, pushed
--   5 frame    the CombatText frame itself pushed (moves them if they hang on it)
--   6 table    the game's start and end places (COMBAT_TEXT_LOCATIONS) pushed
-- Each: PASS when it ran (the screenshot says where the text went), FAIL on
-- an error or when the hook moved none. Everything put back after each step.
-- Into CinematicDB.combatTextTestLog. Dev copy only.
local _, ns = ...

local PUSH = 300  -- UI units right of where the game puts it
local SECOND = 8  -- seconds a step waits for a second heal or hit

local STEPS = {
	{ key = "game", say = "the game's own place: the text should be in the MIDDLE" },
	{ key = "sum", say = "way 2 of 6: the text should be far RIGHT of the middle" },
	{ key = "adjust", say = "way 3 of 6: the text should be far RIGHT of the middle" },
	{ key = "stand", say = "way 4 of 6: the text should be far RIGHT of the middle" },
	{ key = "frame", say = "way 5 of 6: the text should be far RIGHT of the middle" },
	{ key = "table", say = "way 6 of 6: the text should be far RIGHT of the middle" },
}

local cur -- the kit's run, while it goes
local kept = {} -- { ct = points, places = { startX, endX } }: what a step moved
local note -- { hits, combat }: the step's heals and hits

local function Say(text)
	if cur then cur:Log(text) end
end
local function Secret(v) return issecretvalue and issecretvalue(v) end
local function T(v)
	if Secret(v) then return "secret" end
	if type(v) == "number" then return ("%.1f"):format(v) end
	if type(v) == "table" then
		local ok, name = pcall(function() return v.GetName and v:GetName() end)
		return ok and name and not Secret(name) and tostring(name) or "table"
	end
	return tostring(v)
end

-- The texts showing now: words, place, what they hang on (each value plain or "secret").
local function Showing()
	local frame = _G.CombatText
	if type(frame) ~= "table" then return end
	for i, r in ipairs({ frame:GetRegions() }) do
		local shown = r.IsShown and r:IsShown()
		if Secret(shown) or shown then
			local okText, text = pcall(r.GetText, r)
			local ok, point, to, relPoint, x, y = pcall(r.GetPoint, r, 1)
			local okLeft, left = pcall(r.GetLeft, r)
			Say(("  text %d: %s at %s %s %s %s %s left %s alpha %s hooked %s"):format(i, okText and T(text) or "error",
				ok and T(point) or "error", T(to), T(relPoint), T(x), T(y), okLeft and T(left) or "error",
				T(r:GetAlpha()), tostring(ns.CombatTextFollow.Hooked(r))))
		end
	end
end

-- What the game's combat text has to work with, once at the start.
local function Survey()
	local frame = _G.CombatText
	Say(("CombatText %s, loaded %s, enableFloatingCombatText %s, texts %s"):format(type(frame),
		tostring(C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Blizzard_CombatText")),
		T(GetCVar("enableFloatingCombatText")), tostring(ns.CombatTextFollow.HookTexts())))
	if type(frame) == "table" then
		local okPoint, point, to, relPoint, x, y = pcall(frame.GetPoint, frame, 1)
		Say(("  frame at %s %s %s %s %s, %s points, size %s x %s, OnUpdate %s, protected %s"):format(
			okPoint and T(point) or "error", T(to), T(relPoint), T(x), T(y), T(frame:GetNumPoints()),
			T(frame:GetWidth()), T(frame:GetHeight()), tostring(frame:GetScript("OnUpdate") ~= nil),
			T(frame:IsProtected())))
		local region = select(1, frame:GetRegions())
		Say("  AdjustPointsOffset on its texts: " .. tostring(region and region.AdjustPointsOffset ~= nil))
	end
	for _, name in ipairs({ "COMBAT_TEXT_LOCATIONS", "CombatText_StandardScroll", "CombatText_AddMessage",
		"CombatText_OnUpdate", "COMBAT_TEXT_SCROLLSPEED", "COMBAT_TEXT_X_ADJUSTMENT", "COMBAT_TEXT_Y_SCALE",
		"COMBAT_TEXT_TO_ANIMATE", "COMBAT_TEXT_FLOAT_MODE" }) do
		Say(("  %s: %s"):format(name, type(_G[name]) == "table" and "table" or T(_G[name])))
	end
	if type(_G.COMBAT_TEXT_LOCATIONS) == "table" then
		for key, value in pairs(_G.COMBAT_TEXT_LOCATIONS) do Say(("    COMBAT_TEXT_LOCATIONS.%s = %s"):format(T(key), T(value))) end
	end
end

-- A step's own setup and putting it back (frame, table); the hook's way for the rest.
local function Begin(key)
	local follow = ns.CombatTextFollow
	follow.ResetStats()
	follow.testShift = PUSH
	follow.method = (key == "sum" or key == "adjust" or key == "stand") and key or nil
	if key == "frame" then
		local frame = _G.CombatText
		local points = {}
		for i = 1, frame:GetNumPoints() do points[i] = { frame:GetPoint(i) } end
		kept.ct = points
		frame:ClearAllPoints()
		for _, p in ipairs(points) do frame:SetPoint(p[1], p[2], p[3], (p[4] or 0) + PUSH, p[5] or 0) end
		return ("pushed the frame (%d points)"):format(#points)
	elseif key == "table" then
		local places = _G.COMBAT_TEXT_LOCATIONS
		if type(places) ~= "table" then return "no COMBAT_TEXT_LOCATIONS on this client" end
		kept.places = { startX = places.startX, endX = places.endX }
		for _, field in ipairs({ "startX", "endX" }) do
			if type(places[field]) == "number" and not Secret(places[field]) then places[field] = places[field] + PUSH end
		end
		return ("pushed startX %s -> %s, endX %s -> %s"):format(T(kept.places.startX), T(places.startX),
			T(kept.places.endX), T(places.endX))
	end
	return "hook way: " .. tostring(follow.method)
end

local function PutBack()
	local follow = ns.CombatTextFollow
	if not follow then return end
	follow.testShift, follow.method = nil, follow.normal
	if kept.ct then
		local frame = _G.CombatText
		frame:ClearAllPoints()
		for _, p in ipairs(kept.ct) do frame:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
		kept.ct = nil
	end
	if kept.places then
		local places = _G.COMBAT_TEXT_LOCATIONS
		places.startX, places.endX = kept.places.startX, kept.places.endX
		kept.places = nil
	end
end

-- (Every heal or hit on you while a step waits: counted.)
local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function()
	if not note then return end
	note.hits = note.hits + 1
	note.combat = note.combat or InCombatLockdown()
	-- (Texts the game has made since: ours listens for hits only while the row moves
	-- them, never on Forever.)
	if ns.CombatTextFollow then ns.CombatTextFollow.HookTexts() end
end)

local function Way(index)
	local step = STEPS[index]
	return function(r)
		if not ns.CombatTextFollow then return r:Skip("Shoulder Cam isn't loaded") end
		cur = r
		note = { hits = 0 }
		watcher:RegisterUnitEvent("UNIT_COMBAT", "player")
		local ok, setup = pcall(Begin, step.key)
		setup = ok and setup or ("setup error: " .. tostring(setup))
		r:Log(("in combat %s; %s"):format(tostring(InCombatLockdown()), setup))
		local seen = note.hits
		r:WaitFor(("Heal yourself (or take a hit): %s."):format(step.say), { check = function() return note.hits > seen end })
		for hit = 1, 2 do
			if hit == 2 then
				local deadline = GetTime() + SECOND
				seen = note.hits
				local why = r:WaitFor(("Once more: heal yourself (or take a hit), %d s. %s."):format(SECOND, step.say),
					{ seconds = SECOND, check = function()
						if note.hits > seen then return "hit" end
						return GetTime() >= deadline and "time"
					end })
				if why ~= "hit" then break end
			end
			r:Sleep(0.5)
			Say(("heal/hit %d:"):format(hit))
			pcall(Showing)
			r:Shot(("step %d %s hit %d"):format(index, step.key, hit))
		end
		watcher:UnregisterAllEvents()
		local stats = ns.CombatTextFollow.stats
		local line = ("heals/hits %d, in combat %s, SetPoint seen %d, moved %d, secret places %d, skipped %d, hang on %s; %s"):format(
			note.hits, tostring(note.combat), stats.seen, stats.slid, stats.secret, stats.skipped, tostring(stats.anchor), setup)
		if stats.err then
			r:Fail(("%s: ERROR %s | %s"):format(step.key, tostring(stats.err), line))
		elseif ns.CombatTextFollow.method and stats.slid == 0 then
			r:Fail(("%s: NOT MOVED (%s) | %s"):format(step.key,
				stats.skipped > 0 and "every place was secret" or "the hook never moved one", line))
		else
			r:Pass(("%s: ran; see the screenshot | %s"):format(step.key, line))
		end
		note = nil
		PutBack()
	end
end

local steps = {}
for i, step in ipairs(STEPS) do steps[i] = { key = step.key, title = step.say, run = Way(i) } end

ns.TestKit.Define({
	name = "cttest",
	key = "combatTextTest",
	title = "Combat text test",
	about = "which way of moving the game's floating combat text works (steps 1-6: game, sum, adjust, stand, frame, table)",
	needs = "A heal of your own, or a mob to hit you",
	cvars = { "enableFloatingCombatText" },
	files = { "Camera/ShoulderCam.lua" },
	setup = function(r)
		cur = r
		if ns.CombatTextFollow then pcall(Survey) else r:Log("Shoulder Cam isn't loaded: every step skips") end
	end,
	finish = function()
		watcher:UnregisterAllEvents()
		note = nil
		PutBack()
		cur = nil
	end,
	steps = steps,
})
