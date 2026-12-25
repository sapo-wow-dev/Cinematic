-- /cine debug nameprobe (Dev/NameProbeTest.lua) run through offline: every step to DONE with no fail on plates that
-- scale by distance as the game's help says, the settings and zoom back after it and after a Stop mid-step; and on
-- plates that don't scale, the distance verdicts FAIL (they can't pass by accident).
--   python -I Tools/offline/run.py Tools/offline/nameprobekit.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122
-- (retail as the argument: only the retail step, which Forever hasn't.)
local CLIENT = arg and arg[1] == "retail" and "retail" or "forever"
local ns = dofile("Tools/offline/load.lua")(CLIENT, "CinematicDev.toc")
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
local cine, shots, box = false, 0, ""
Screenshot = function() shots = shots + 1 end
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox, ns.PadTestBoxHide = function(text) box = tostring(text) end, function() end
InCombatLockdown = function() return false end
GetPhysicalScreenSize = function() return 2560, 1440 end

-- The settings, the camera and four NPCs' plates.
local START = { nameplateshowfriendlynpcs = "0", nameplateshowfriendlyplayers = "0", nameplateshowfriends = "0", nameplatesize = "1", nameplateminscale = "0.8", nameplatemaxscale = "1",
	nameplatemaxdistance = "45", nameplatestyle = "0", nameplatedebuffpadding = "0", nameplateotheratbase = "0",
	unitnamenpc = "0", nameplatestackingtypes = "A" }
local cvars = {}
for name, value in pairs(START) do cvars[name] = value end
local gameGet = GetCVar
local function Get(name)
	local value = cvars[tostring(name):lower()]
	if value ~= nil then return value end
	return gameGet(name)
end
local function Write(name, value) cvars[tostring(name):lower()] = tostring(value) return true end
GetCVar, SetCVar = Get, Write
C_CVar = C_CVar or {}
C_CVar.GetCVar, C_CVar.SetCVar = Get, Write
local zoom, scales = 6, true
GetCameraZoom = function() return zoom end
ns.GAME_ZOOM = { CameraZoomIn = function(by) zoom = math.max(0, zoom - by) end,
	CameraZoomOut = function(by) zoom = math.min(15, zoom + by) end }
local NPCS = { { "Gothor Brumn", 4, "<Armorer>" }, { "Guard", 9 }, { "Innkeeper Farley", 16, "<Innkeeper>" }, { "Child", 30 },
	{ "Pat", 6, nil, "<A Guild>" }, { "Sam", 12, nil, "<A Guild>" }, { "Alex", 20, player = true } }
for _, npc in ipairs(NPCS) do npc.player = npc.player or npc[4] ~= nil end
local plates, byUnit = {}, {}
for i, npc in ipairs(NPCS) do
	local plate, unit = CreateFrame("Frame"), "nameplate" .. i
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	plate.UnitFrame.unit = unit
	plate.UnitFrame.name = plate.UnitFrame:CreateFontString()
	plate.GetScale = function()
		-- (The UI scale is in a plate's own scale, and it stops shrinking at ~46 yards: q9aa7.)
		local far = math.min(1, (zoom + npc[2]) / (CLIENT == "retail" and tonumber(Get("nameplateMaxDistance")) + 3 or 46))
		return UIParent:GetEffectiveScale() * (scales and 1 - (1 - tonumber(Get("nameplateMinScale"))) * far or 1)
	end
	plate.GetEffectiveScale = function(self) return self:GetScale() end
	plates[i], byUnit[unit] = plate, npc
end
-- (Players' plates come with their own setting.)
C_NamePlate.GetNamePlates = function()
	local up = {}
	for i, npc in ipairs(NPCS) do
		if Get(npc.player and "nameplateShowFriendlyPlayers" or "nameplateShowFriendlyNPCs") == "1" then up[#up + 1] = plates[i] end
	end
	return up
end
C_NamePlate.GetNamePlateSize = function()
	return 190, 40 * (0.6 + 0.2 * tonumber(Get("nameplateSize"))) + tonumber(Get("nameplateDebuffPadding"))
end
local target = false
UnitExists = function(unit) return byUnit[unit] ~= nil or unit == "player" or unit == "target" and target end
UnitName = function(unit) return byUnit[unit] and byUnit[unit][1] or "Player" end
UnitGUID = function(unit) return byUnit[unit] and "Creature-0-" .. unit .. "abcdef" .. unit:sub(-1) or "Player-1" end
UnitIsPlayer = function(unit)
	if unit == "target" then unit = "nameplate1" end
	return byUnit[unit] == nil or byUnit[unit].player == true
end
UnitIsUnit = function(a, b) return a == b end
UnitPlayerControlled = function() return false end
UnitReaction = function() return 5 end
ns.DescribePlateTitle = function(_, unit) return "title=" .. tostring((byUnit[unit] or NPCS[1])[3] or false) .. " kinds=x" end
ConsoleGetAllCommands = function() return { { command = "nameplateSize", help = "size" }, { command = "other" } } end

-- Our names on them (the real placement: Tools/offline/nameplacematrix.lua), lifted over a title; sunk: a wrong one.
local sunk, hidden = false, false
local ours, under = {}, {}
for i, npc in ipairs(NPCS) do
	ours[plates[i]] = { y = 0, px = 20, drawn = true }
	under[plates[i]] = (npc[3] or npc[4]) and {} or nil
end
-- (Their two sizes as the camera moves: near and far at 18 yards, sized while faded out. inView: one that isn't;
-- oneSize: never far.)
local inView, oneSize = false, false
local lateAt, wrongTill -- (a name out of view, then up far while near till wrongTill)
local ramp -- (when the camera began a slow way out, 15 yards a second)
local function Sizes()
	if ramp then zoom = math.min(15, (now - ramp) * 15) if zoom == 15 then ramp = nil end end
	for i, npc in ipairs(NPCS) do
		local text, far = ours[plates[i]], not oneSize and zoom + npc[2] > 18
		if i == 1 and wrongTill and now < wrongTill then far = true end
		text.alpha = text.far ~= nil and text.far ~= far and not inView and 0.05 or 1
		text.far, text.size = far, far and 0.67 or 1
		text.GetAlpha = text.GetAlpha or function(self) return self.alpha end
		ns.plateSightNear.out[plates[i]] = far
	end
end
Sizes()
ns.PlateNameText = function(plate)
	local text = cine and not hidden and ours[plate] or nil
	if lateAt and plate == plates[1] and now < lateAt then text = nil end
	if text then text.rise = under[plate] and not sunk and 21 or 0 end
	return text
end
ns.PlateLine2Text = function(plate) return cine and under[plate] or nil end
-- (A vendor's name's words: gone under Titles only, unless the test left an NPC row on, as the game's plate pass does.)
ns.PlateServiceMatch = function(_, unit) return byUnit[unit] ~= nil and byUnit[unit][3] ~= nil end
ns.PlateNameLevel = function()
	return cine and not hidden and 1 or 0, ns.db.nameServiceShow == "title" and not ns.db.nameAlwaysFriendlyNPCs and 0 or 1
end
ns.PlateNameEach = function(f) for plate, text in pairs(ours) do f(plate, text) end end
ns.RefreshAllPlates = function() end
C_NamePlate.GetNamePlateForUnit = function(unit) return unit == "target" and target and plates[1] or nil end
Cinematic_ToggleCineMode = function()
	cine = not cine
	ns.lastCinematic = cine
	ns.ApplyCVarSet(ns.plates.FAR_NAME_CVARS, cine)
	cvars.nameplateshowfriendlynpcs = cine and "1" or START.nameplateshowfriendlynpcs
end

-- Answers a waiting box's button as you would.
local function Press(label)
	local run = ns.TestKit.Running()
	if run and run.waiting and run.waiting.answer then
		run.waiting.answer("button", label)
		return true
	end
	return false
end
local function Step(seconds)
	local till = now + seconds
	while now < till and ns.TestKit.Running() do
		now = now + 0.05
		Sizes()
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
		if box:find("click Ready", 1, true) then Press("Ready") box = "" end
		if box:find("looks smoother", 1, true) then Press("B") box = "" end
		if box:find("with a title (a vendor", 1, true) then target = true box = "" end
		if box:find("with no target. It goes", 1, true) then target = false box = "" end -- (Escape)
	end
end
local function Lines(pattern)
	local found = {}
	for _, line in ipairs(CinematicDB.nameProbeTestLog or {}) do if line:find(pattern) then found[#found + 1] = line end end
	return found
end
local function Back(when)
	local off = {}
	for name, value in pairs(START) do if cvars[name] ~= value then off[#off + 1] = name .. " " .. cvars[name] end end
	Check(#off == 0, when .. ": the settings are back" .. (#off > 0 and ": " .. table.concat(off, ", ") or ""))
	Check(zoom == 6, when .. ": the zoom is back (" .. zoom .. ")")
end

UIParent.GetEffectiveScale = function() return 0.64 end
-- The near and far step, on both clients: clean, and each thing that could be wrong fails.
do
	local function Sizing(what, fail)
		shots = 0
		ns.HandleSlash("debug nameprobe sizes")
		Step(200)
		local bad = Lines("verdict FAIL")
		Check(#Lines("DONE: ") == 1 and #bad == fail, ("sizes, %s: %d FAIL (%d)"):format(what, fail, #bad))
		if #bad ~= fail then for _, line in ipairs(CinematicDB.nameProbeTestLog) do print("    " .. line) end end
		Back("sizes, " .. what)
	end
	Sizing("as built", 0)
	Check(shots == 5, "sizes: 5 screenshots (" .. shots .. ")")
	for _, line in ipairs(Lines("verdict")) do print("  " .. line) end
	inView = true
	Sizing("a name sized in view", 1)
	-- (One comes up as the camera is near, small first: q1ddc's chest.)
	local In = ns.GAME_ZOOM.CameraZoomIn
	local outs = 0
	ns.GAME_ZOOM.CameraZoomIn = function(by)
		outs = outs + 1
		if outs == 5 then lateAt, wrongTill = now + 1, now + 2 end
		In(by)
	end
	inView = false
	Sizing("a name up at the wrong size", 1)
	-- (One comes up near while the camera is on its way out, far a moment later: right both times, qf0b4.)
	local Out = ns.GAME_ZOOM.CameraZoomOut
	outs, wrongTill = 0, nil
	ns.GAME_ZOOM.CameraZoomIn = function(by) outs = outs + 1 In(by) end
	ns.GAME_ZOOM.CameraZoomOut = function(by)
		if outs == 6 and by == 20 then ramp, lateAt = now, now + 0.8 else Out(by) end
	end
	Sizing("a name up as the camera moves out", 0)
	Check(#Lines("right as it came up") == 1, "sizes: told from one at the wrong size")
	ns.GAME_ZOOM.CameraZoomIn, ns.GAME_ZOOM.CameraZoomOut, lateAt, wrongTill = In, Out, nil, nil
	inView, oneSize = false, true
	Sizing("never a far one", 3)
	oneSize, sunk = false, true
	Sizing("on their titles", 2)
	sunk, shots = false, 0
end
if CLIENT == "retail" then
	ns.HandleSlash("debug nameprobe retail")
	Step(200)
	for _, line in ipairs(Lines("verdict")) do print("  " .. line) end
	for _, line in ipairs(Lines("ANSWER")) do print("  " .. line) end
	Check(#Lines("verdict PASS") == 4 and #Lines("verdict FAIL") == 0 and #Lines("DONE: ") == 1, "retail: the step ends clean")
	Check(shots == 16, "retail: 16 screenshots: 4 looks, 3 zooms x 3, 3 of ours today (" .. shots .. ")")
	Check(#Lines("dressing a plate failed") == 0, "retail: every plate dressed")
	Check(#Lines("grew with the camera's distance on 7 of 7") == 1, "retail: a scale that follows distance is told")
	Back("retail, after the run")
	scales = false
	ns.HandleSlash("debug nameprobe retail")
	Step(200)
	Check(#Lines("grew with the camera's distance on 0 of 7") == 1, "retail: a scale that doesn't is told too")
	Back("retail, after the second run")
	hidden = true
	ns.HandleSlash("debug nameprobe retail")
	Step(200)
	Check(#Lines("verdict FAIL") == 1 and #Lines("DONE: ") == 1, "retail: none of our names up: FAIL, and it still ends")
	ns.HandleSlash("debug nameprobe retail")
	Step(20)
	ns.HandleSlash("debug nameprobe")
	Back("retail, after a Stop")
	if fails > 0 then os.exit(1) end
	return
end
Check(#Lines("retail") == 0, "Forever: no retail step")
ns.HandleSlash("debug nameprobe full")
Step(400)
local done = Lines("DONE: ")[1]
Check(done ~= nil and done:find(" 0 fail", 1, true) ~= nil and done:find(" 0 skip", 1, true) ~= nil,
	"the whole run ends clean: " .. tostring(done or (CinematicDB.nameProbeTestLog or {})[#(CinematicDB.nameProbeTestLog or {})]))
for _, pattern in ipairs({ "verdict FAIL", "dressing a plate failed", "can't be made" }) do
	for _, line in ipairs(Lines(pattern)) do Check(false, line) end
end
Check(shots == 37, "37 screenshots: 6 looks, 3 zooms x 3, the grid, 7 of the built names, 5 of players', 4 of titles, 5 of sizes (" .. shots .. ")")
Check(#Lines("  cell ") == 55, "55 cells logged for the measure (" .. #Lines("  cell ") .. ")")
Check(#Lines("glide 3 to 15") == 1 and #Lines("ANSWER feel: B") == 1, "the glide and your answer are logged")
Back("after the run")

-- Plates that don't scale: the distance step must fail, not pass.
scales = false
ns.HandleSlash("debug nameprobe distance")
Step(200)
Check(#Lines("verdict FAIL") >= 1, "no scaling: the distance step fails (" .. #Lines("verdict FAIL") .. ")")
Back("after the failed step")

-- The titles alone; a name not lifted over its title fails.
target, shots = false, 0
ns.HandleSlash("debug nameprobe titles")
Step(200)
Check(shots == 4 and #Lines("DONE: ") == 1 and #Lines("verdict FAIL") == 0 and #Lines("verdict PASS") == 2 and #Lines("nameProbeService: already") == 1,
	"a plain run: titles alone, clean, nothing asked by a vendor (" .. shots .. " shots)")
Back("after a plain run")
sunk, target = true, false
ns.HandleSlash("debug nameprobe built")
Step(200)
Check(#Lines("verdict FAIL") == 2, "names left on their titles: FAIL (" .. #Lines("verdict FAIL") .. ")")
ns.HandleSlash("debug nameprobe players")
Step(200)
Check(#Lines("verdict FAIL") == 1, "names left on their guilds: FAIL (" .. #Lines("verdict FAIL") .. ")")
target = false
ns.HandleSlash("debug nameprobe titles")
Step(200)
Check(#Lines("verdict FAIL") == 2, "titles off the plate's edge: FAIL (" .. #Lines("verdict FAIL") .. ")")
sunk = false
ns.nameProbeTitleRows.nameAlwaysFriendlyNPCs = true
ns.HandleSlash("debug nameprobe titles")
Step(200)
Check(#Lines("verdict FAIL") == 2, "the names' words left up: FAIL (" .. #Lines("verdict FAIL") .. ")")
ns.nameProbeTitleRows.nameAlwaysFriendlyNPCs = false
Back("after the players step")
sunk = false

-- No name comes up: each step says why and ends by itself, asking nothing more.
hidden, target = true, false
ns.HandleSlash("debug nameprobe 8 9")
Step(120)
Check(#Lines("DONE: ") == 1 and #Lines("verdict FAIL") == 2 and #Lines("NOT UP") == 7, "no names drawn: it ends by itself, saying why")
Back("after no names")
hidden = false

-- Stopped in the middle of the pin step.
scales = true
ns.HandleSlash("debug nameprobe pin")
Step(9)
Check(ns.TestKit.Running() ~= nil and cvars.nameplateshowfriendlynpcs == "1", "the pin step is under way")
ns.HandleSlash("debug nameprobe")
Back("after a Stop")
if fails > 0 then os.exit(1) end
-- luacheck: pop
