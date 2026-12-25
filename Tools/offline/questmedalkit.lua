-- /cine debug questmedal (Dev/QuestMedalTest.lua) run through offline on a made-up quest mob: every step to DONE with
-- no fail; with the fight's quest lines secret, and with a count that never moves, it says so (can't pass by accident).
--   python -I Tools/offline/run.py Tools/offline/questmedalkit.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
local fails, now = 0, 100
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
local shots, box, fighting, have, hide, stuck = 0, "", false, 4, false, false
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

local function Step(seconds)
	local till = now + seconds
	while now < till and ns.TestKit.Running() do
		now = now + 0.05
		local due = timers
		timers = {}
		for _, t in ipairs(due) do
			if t.at <= now then
				local ok, err = pcall(t.fn)
				if not ok then print("timer: " .. tostring(err)) fails = fails + 1 end
			else
				timers[#timers + 1] = t
			end
		end
		if box:find("Target a quest mob", 1, true) then fighting, box = true, "" end
		if box:find("Kill it", 1, true) then
			box = ""
			if stuck then
				ns.TestKit.Running().waiting.answer("button", "Its count won't move")
			else
				have = have + 1
			end
			C_Timer.After(2, function() fighting = false end)
		end
	end
end
local function Lines(pattern)
	local found = {}
	for _, line in ipairs(CinematicDB.questMedalTestLog or {}) do if line:find(pattern) then found[#found + 1] = line end end
	return found
end
-- ("full": the proven steps too.)
local function Go(what, wantFails)
	shots, box, fighting = 0, "", false
	local was = ns.db.questVision
	ns.HandleSlash("debug questmedal full")
	Step(400)
	local bad = Lines("verdict FAIL")
	Check(#Lines("DONE: ") == 1 and #bad == wantFails, ("%s: DONE with %d fail(s) (%d)"):format(what, wantFails, #bad))
	if #bad ~= wantFails or #Lines("DONE: ") ~= 1 then for _, line in ipairs(CinematicDB.questMedalTestLog or {}) do print("    " .. line) end end
	Check(shots == 8, what .. ": 8 screenshots (" .. shots .. ")")
	Check(ns.db.questVision == was, what .. ": Quest Vision's switch back")
end
Go("as it should be", 0)
Check(#Lines("quest log's number moved") == 1, "the count's move is logged once")
Check(#Lines("most objectives on one mob 2") == 1, "a mob on two quests is counted")
hide = true
Go("quest lines secret in the fight", 1)
hide, stuck = false, true
Go("a count that never moves", 1)
print(fails == 0 and "PASS all" or ("FAIL " .. fails))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
