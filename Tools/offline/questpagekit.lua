-- /cine debug questpage (Dev/QuestPageTest.lua) run through offline on a made-up quest mob that dies: every step to DONE
-- with no fail, your settings back after it, and a test that can fail: a row off, a stray mark.
--   python -I Tools/offline/run.py Tools/offline/questpagekit.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
local fails, now = 0, 100
ns.noRealLayout = true
local function Check(ok, text)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
local timers = {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { Cancel = function(self) self.cancelled = true end }
	local function Tick()
		if t.cancelled then return end
		fn(t)
		C_Timer.After(every, Tick)
	end
	C_Timer.After(every, Tick)
	return t
end
local shots, box, fighting, have, hide = 0, "", false, 4, false
Screenshot = function() shots = shots + 1 end
ns.IsCineModeOn = function() return false end
ns.PadTestBox, ns.PadTestBoxHide = function(text) box = tostring(text) end, function() end
InCombatLockdown = function() return fighting end
debugprofilestop = function() return os.clock() * 1000 end
local HIDDEN = setmetatable({}, { __concat = function() error("a secret was joined", 2) end })
issecretvalue = function(v) return v == HIDDEN end
local plate = CreateFrame("Frame")
plate.UnitFrame = CreateFrame("Frame", nil, plate)
plate.UnitFrame.unit = "nameplate1"
plate.UnitFrame.healthBar = CreateFrame("Frame", nil, plate.UnitFrame)
C_NamePlate.GetNamePlates = function() return { plate } end
ns.Reachable = function() return true end
UnitExists = function(unit) return unit == "nameplate1" or unit == "player" end
UnitName = function() return "Defias Smuggler" end
UnitGUID = function(unit) return unit == "player" and "Player-1" or "Creature-0-1-1-1-95-1" end
UnitIsPlayer = function(unit) return unit == "player" end
UnitCanAttack = function() return true end
UnitIsUnit = function() return false end
UnitIsDead = function() return false end
Enum.TooltipDataLineType = { None = 0, QuestObjective = 8, QuestTitle = 17 }
C_TooltipInfo = { GetUnit = function()
	local function Words(text) return hide and fighting and HIDDEN or text end
	return { lines = { { type = 0, leftText = "Defias Smuggler" }, { type = 17, leftText = Words("The People's Militia") },
		{ type = 8, leftText = Words(have .. "/15 Defias Smuggler slain") }, { type = 17, leftText = Words("Red Leather Bandanas") },
		{ type = 8, leftText = Words("0/15 Red Leather Bandana") } } }
end }
C_QuestLog.GetNumQuestLogEntries = function() return 1 end
ns.LogQuestID = function() return 12 end
C_QuestLog.GetQuestObjectives = function()
	return { { type = "monster", text = have .. "/15 Defias Smuggler slain", numFulfilled = have, numRequired = 15, finished = false } }
end

-- (The stand-in's textures don't say what they hold.)
local MakeTexture = CreateFrame("Frame").CreateTexture
local function Named(self, ...)
	local texture, file = MakeTexture(self, ...), nil
	local Set = texture.SetTexture
	texture.SetTexture = function(t, path, ...) file = path return Set(t, path, ...) end
	texture.GetTexture = function() return file end
	return texture
end
local MakeFrame = CreateFrame
CreateFrame = function(...)
	local frame, paused = MakeFrame(...), false
	frame.Pause, frame.Resume = function() paused = true end, function() paused = false end
	frame.IsPaused = function() return paused end
	frame.CreateTexture = Named
	return frame
end

local dead, gone = false, false
UnitExists = function(unit) return unit == "nameplate1" and not gone or unit == "player" or unit == "target" and not gone end
UnitIsUnit = function(a, b) return a == b or (a == "nameplate1" and b == "target") end
UnitIsDead = function(unit) return unit == "target" and dead end
ns.HideUIPanel = nil
HideUIPanel = function(frame) frame:Hide() end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
local function Step(seconds, onBox)
	local till = now + seconds
	while now < till and ns.TestKit.Running() do
		now = now + 0.05
		local due = timers
		timers = {}
		for _, t in ipairs(due) do
			if t.at <= now then
				local ok, err = pcall(t.fn)
				if not ok and tostring(err):find("QuestPageTest") then print("timer: " .. tostring(err)) fails = fails + 1 end
			else
				timers[#timers + 1] = t
			end
		end
		local wave = select(5, ns.QuestSenseState())
		for _, loop in ipairs({ wave and wave:GetParent() or false, ns.QuestBurstPlaying() or false }) do
			local update = loop and loop:IsShown() and loop:GetScript("OnUpdate")
			if update then update(loop, 0.05) end
		end
		onBox()
	end
end
-- (The world's marks: one plate's, as PlateParts would set it, on its own while Quest Vision wants it.)
local holder = CreateFrame("Frame", nil, plate.UnitFrame)
local mark = holder:CreateTexture(nil, "OVERLAY")
mark.IsVisible = function() return not gone and ns.QuestMobsShow("mark") and ns.Setting("questVision") and true or false end
local function Lines(pattern)
	local found = {}
	for _, line in ipairs(CinematicDB.questPageTestLog or {}) do if line:find(pattern) then found[#found + 1] = line end end
	return found
end
local function Go(what, wantFails, steps)
	shots, box, dead, gone, have, cine, ns.lastCinematic = 0, "", false, false, 4, false, false
	local was = {}
	for key, value in pairs(ns.db) do if type(value) ~= "table" then was[key] = value end end
	ns.HandleSlash("debug questpage " .. (steps or "full"))
	Step(600, function()
		if not gone then ns.SetQuestMark(mark, "nameplate1") end
		if box:find("kill it", 1, true) then
			box, dead, gone, have = "", true, true, 5
			C_Timer.After(2, function() dead, gone = false, false end)
		end
	end)
	local bad = Lines("verdict FAIL")
	Check(#Lines("DONE: ") == 1 and #bad == wantFails, ("%s: DONE with %d fail(s) (%d), %d shots"):format(what, wantFails, #bad, shots))
	if #bad ~= wantFails or #Lines("DONE: ") ~= 1 then for _, line in ipairs(CinematicDB.questPageTestLog or {}) do print("    " .. line:sub(1, 230)) end end
	local lost = {}
	for key, value in pairs(was) do if ns.db[key] ~= value and (key:find("^quest") or key == "handlePlates" or key == "visionsAll") then lost[#lost + 1] = key end end
	Check(#lost == 0, what .. ": your settings back " .. table.concat(lost, " "))
end
ns.db.questMarkLook, ns.db.questSense, ns.db.questVision = "own", false, false -- (settings of your own, to find again)
Go("as it should be", 0)
-- (It can fail: a mark on someone who isn't a quest mob.)
local other = CreateFrame("Frame", nil, plate.UnitFrame):CreateTexture(nil, "OVERLAY")
ns.SetQuestMark(other, "nameplate1")
ns.QuestMarkShows()[other].unit = "player"
other.IsVisible = mark.IsVisible
Go("a mark on someone else", 2, "3") -- (the medal, and Quest Sense: the other looks are proven)
print(fails == 0 and "PASS all" or ("FAIL " .. fails))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
