-- The recorder, end to end (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/simrecorder.lua
-- The recorder addon (Tools/sim/recorder, CinematicRecorder.toc) alone on the
-- stand-in game (Forever) with a small pretend world: it records a city half
-- minute with /simrec, then Tools/sim/convert.py turns the saved recording
-- into a scenario (names hidden), and the replay bench plays it through
-- Cinematic. Checks: every setting held and put back, a setting changed by
-- something else held again and flagged, a unit's changes written before the
-- event about it, secrets kept as "?", the cut-off recording at login, names
-- gone from the scenario, and the bench playing it with no errors. The
-- pretend world proves the tools' logic, not one game fact.
-- luacheck: push ignore 111 112 113 121 122 142 143 212 431
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(lines, pattern)
	for _, line in ipairs(lines or {}) do
		if line:find(pattern) then return line end
	end
end
local function IndexOf(lines, pattern)
	for i, line in ipairs(lines or {}) do
		if line:find(pattern) then return i end
	end
end

package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install("forever")
-- (A secret unit argument, as retail sent in a dungeon fight 2026-12-01: in
-- the game a secret string still has type "string". The stand-in can't make
-- one, so this word stands in for it.)
local SECRET_UNIT = "party1-secret"
issecretvalue = function(v) return v == SECRET or v == SECRET_UNIT end
local M = wow.Methods
M.RegisterAllEvents = function(self) self._events = setmetatable({}, { __index = function() return true end }) end

local now = 100
GetTime = function() return now end
local timers = {}
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end

-- The world: game settings that hold their values (CVAR_UPDATE on a change,
-- rule forever.cvar.cvar-update-on-change), names in any case.
local cvars = {}
local said = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) said[#said + 1] = text end }
local function Get(name) return cvars[name:lower()] end
local function Set(name, value)
	local key = name:lower()
	if cvars[key] == nil then return false end
	if cvars[key] ~= tostring(value) then
		cvars[key] = tostring(value)
		wow.Fire("CVAR_UPDATE", name, tostring(value))
	end
	return true
end
GetCVar, SetCVar = Get, Set
C_CVar = { GetCVar = Get, SetCVar = Set }
local fight = false
InCombatLockdown = function() return fight end
local plates, targetHp = 0, 100
-- (Each plate's unit frame at 0.354 alpha, faded: written to 0.01.)
-- (plateFor: a plate given its own frame, as a test step sets it.)
local plateFor = {}
C_NamePlate = { GetNamePlateForUnit = function(unit)
	if plateFor[unit] then return plateFor[unit] end
	local n = tonumber((unit or ""):match("^nameplate(%d+)$") or "")
	if n and n <= plates then return { UnitFrame = { GetAlpha = function() return 0.354 end } } end
end }
-- (Your bars: Wrath in slot 1, 30 yd, harmful; in range of your target only;
-- plates within the interact distances, a call that errors in a fight.)
C_Spell = { GetSpellInfo = function(id) return id == 5176 and { minRange = 0, maxRange = 30 } or nil end,
	IsSpellHarmful = function(id) return id == 5176 end, IsSpellInRange = function(_, unit) return unit == "target" end }
GetActionInfo = function(slot) if slot == 1 then return "spell", 5176 end end
local interactInFight = 0
CheckInteractDistance = function()
	if fight then
		interactInFight = interactInFight + 1
		error("blocked")
	end
	return true
end
-- (Every frame: an up plate's unit frame Cinematic fades, two released ones it
-- still holds faded, one plain frame.)
local upFrame = { cinematicAlpha = 0.5 }
C_NamePlate.GetNamePlates = function() return { { UnitFrame = upFrame } } end
local allFrames = { upFrame, { cinematicAlpha = 0 }, {}, { cinematicAlpha = 0.354 } }
EnumerateFrames = function(after)
	if after == nil then return allFrames[1] end
	for i, f in ipairs(allFrames) do if f == after then return allFrames[i + 1] end end
end
UnitExists = function(unit)
	if unit == "player" or unit == "target" then return true end
	local n = tonumber((unit or ""):match("^nameplate(%d+)$") or "")
	return n ~= nil and n <= plates
end
UnitGUID = function(unit)
	if unit == "player" then return "Player-4395-0ABCDEF0" end
	if unit == "target" then return "Creature-0-4395-0-1-1234-0000ABCD" end
	return "Player-4395-0" .. (tonumber(unit:match("%d+")) or 0)
end
UnitName = function(unit)
	if unit == "player" then return "Sapo" end
	if unit == "target" then return "Training Dummy" end
	return "Aldren" .. unit:match("%d+")
end
UnitIsPlayer = function(unit) return unit ~= "target" end
UnitHealth = function(unit) return unit == "target" and (fight and SECRET or targetHp) or 100 end
GetCursorPosition = function() return 512.4, 300.7 end
GetRealZoneText = function() return "Stormwind City" end
GetSubZoneText = function() return "Trade District" end
C_AddOns = { GetNumAddOns = function() return 1 end, GetAddOnInfo = function() return "CinematicRecorder" end,
	IsAddOnLoaded = function() return true, true end }

-- The recorder, loaded from its own .toc (its folder: the addon).
local dir = "Tools/sim/recorder/"
local ns = {}
for line in io.lines(dir .. "CinematicRecorder.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		assert(loadfile(dir .. line))("CinematicRecorder", ns)
	end
end
-- Every setting in the list there, at 0, but two this client doesn't have.
for _, s in ipairs(ns.SIM_CVARS.forever) do cvars[s.name:lower()] = "0" end
cvars["nameplateshowfriends"] = nil
cvars["floatingcombattextcombatdamage"] = nil
local yours = {}
for k, v in pairs(cvars) do yours[k] = v end
-- (No saved table yet. The stand-in answers an unknown global with a stub
-- table, so "nil" is set as false: the game's nil, as far as "or {}" goes.)
rawset(_G, "CinematicRecorderDB", false)
wow.Fire("ADDON_LOADED", "CinematicRecorder")
wow.Fire("PLAYER_LOGIN")
Check("saved table made at login", type(CinematicRecorderDB) == "table")

local function Step(dt)
	now = now + dt
	for _, frame in ipairs(wow.frames) do
		local fn = frame._scripts and frame._scripts.OnUpdate
		if fn and frame._shown ~= false then fn(frame, dt) end
	end
	for i = #timers, 1, -1 do
		if timers[i].at <= now then table.remove(timers, i).fn() end
	end
end
local function Run(seconds, each)
	local stop = now + seconds
	while now < stop do
		Step(1 / 30)
		if each then each() end
	end
end

-- Not in a fight.
fight = true
SlashCmdList.SIMREC("start city in a fight")
Check("refuses to start in a fight", CinematicRecorderDB.active == nil and Has(said, "not in a fight") ~= nil)
fight = false

-- (A quest log with one tracked quest, its count moving on mid-recording.)
local questCount = 1
C_QuestLog = { GetNumQuestLogEntries = function() return 1, 1 end,
	GetInfo = function(i) return i == 1 and { questID = 101, title = "Wolves", isHeader = false } or nil end,
	GetQuestObjectives = function(id) return id == 101 and { { numFulfilled = questCount, numRequired = 5 } } or {} end,
	GetQuestWatchType = function() return 0 end,
	GetActivePreyQuest = function() return nil end }
-- (The target marked with a skull (8); its tooltip's line 2 a title, read
-- once per GUID; one widget set with a prey widget shown and another widget.)
GetRaidTargetIndex = function(unit) return unit == "target" and 8 or nil end
UnitPlayerControlled = function() return false end
local tipReads = 0
C_TooltipInfo = { GetUnit = function(unit)
	if unit ~= "target" then return nil end
	tipReads = tipReads + 1
	return { lines = { { leftText = "Training Dummy" }, { leftText = "Dummy\tKeeper" } } }
end }
rawset(_G, "Enum", { UIWidgetVisualizationType = { IconAndText = 0, PreyHuntProgress = 31 },
	WidgetShownState = { Hidden = 0, Shown = 1 } })
C_UIWidgetManager = { GetTopCenterWidgetSetID = function() return 1 end,
	GetPowerBarWidgetSetID = function() return nil end,
	GetAllWidgetsBySetID = function(setID)
		if setID ~= 1 then return {} end
		return { { widgetID = 5001, widgetType = 31 }, { widgetID = 5002, widgetType = 0 } }
	end,
	GetPreyHuntProgressWidgetVisualizationInfo = function(id) return id == 5001 and { shownState = 1 } or nil end }
SlashCmdList.SIMREC("start city standing by the bank with Aldren1")
Check("recording", CinematicRecorderDB.active == "city", said[#said])
Check("every setting at the recorder's value", Get("nameplateShowFriendlyPlayers") == "1" and Get("SoftTargetInteract") == "3")
local t = 0
Run(2, function()
	t = t + 1
	if t % 10 == 0 then
		plates = math.min(plates + 1, 5)
		wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. plates)
	end
	if t % 15 == 0 then
		targetHp = targetHp - 5
		wow.Fire("UNIT_HEALTH", "target")
	end
end)
Check("on screen while recording: REC, its name, the time counting", ns.Recorder.badge:IsShown()
	and tostring(ns.Recorder.badgeText:GetText()):find("^REC  city %(forever%)  0:02$") ~= nil, ns.Recorder.badgeText:GetText())
wow.Fire("CHAT_MSG_SAY", "hello Sapo", "Aldren1-Stormrage", "Common", "", "Aldren1", "", 0, 0, "", 0, 1, "Player-4395-01")
SlashCmdList.SIMREC("mark Aldren1 waves")
questCount = 2
wow.Fire("QUEST_LOG_UPDATE")
-- (Plates up taking released frames from the game's pool: nameplate9 the 2nd
-- faded one, given before our handler; nameplate10 the 1st, given only a
-- moment after the event, as when the game's handler runs after ours.)
plateFor.nameplate9 = { UnitFrame = allFrames[4] }
wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate9")
plateFor.nameplate10 = {}
wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate10")
plateFor.nameplate10.UnitFrame = allFrames[2]
Run(0.1)
-- (A Cooldown Manager icon refreshed: its cooldown written, its start from now.)
ns.SimCore.IconCooldown({ isOnActualCooldown = true, cooldownStartTime = GetTime() - 2, cooldownDuration = 8 },
	"EssentialCooldownViewer.abc")
-- Something else switches a held setting: held again, noted.
Set("nameplateShowFriendlyPlayers", "0")
Check("a setting changed by something else is held again", Get("nameplateShowFriendlyPlayers") == "1")
fight = true
wow.Fire("UNIT_HEALTH", "target")
wow.Fire("UNIT_HEALTH", SECRET_UNIT)
wow.Fire("NAME_PLATE_UNIT_ADDED", SECRET_UNIT)
Run(0.5)
fight = false
SlashCmdList.SIMREC("stop")
local rec = CinematicRecorderDB.recordings and CinematicRecorderDB.recordings.city
Check("a secret unit argument: the event recorded with ?, the unit never looked at or kept",
	Has(rec and rec.lines, "\te\tUNIT_HEALTH\t%?$") ~= nil and Has(rec and rec.lines, SECRET_UNIT) == nil)
Check("saved", rec ~= nil and CinematicRecorderDB.active == nil)
Check("the REC sign gone at the stop", not ns.Recorder.badge:IsShown())
-- A plan scenario: the sign shows its target, and says done once reached.
SlashCmdList.SIMREC("start city-walk")
Run(1.1)
Check("a plan scenario's sign shows its target", tostring(ns.Recorder.badgeText:GetText()) == "REC  city-walk (forever)  0:01 / 1:00",
	ns.Recorder.badgeText:GetText())
Run(59.5)
Check("at the target: done, stop it", tostring(ns.Recorder.badgeText:GetText()):find("^REC  city%-walk %(forever%)  1:00 / 1:00  done") ~= nil,
	ns.Recorder.badgeText:GetText())
SlashCmdList.SIMREC("stop")
CinematicRecorderDB.recordings["city-walk"] = nil
local back = true
for k, v in pairs(yours) do if cvars[k] ~= v then back = false end end
Check("your settings put back", back and CinematicRecorderDB.yours == nil)
local h = rec.header
Check("header: client, zone, length", h.client == "forever" and h.zone == "Stormwind City" and tonumber(h.length) > 2, h.length)
-- (When the UI loaded: the bench marks a job whose file was saved after it,
-- Tools/sim/codechange.lua; no later than the recording's start.)
Check("header: when the UI loaded, no later than the recording's date",
	type(h.uiLoaded) == "string" and h.uiLoaded:match("^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d$") ~= nil
	and h.uiLoaded <= h.date, tostring(h.uiLoaded) .. " / " .. tostring(h.date))
Check("header: settings not on this client listed", h.absent:find("nameplateShowFriends", 1, true) ~= nil
	and h.absent:find("floatingCombatTextCombatDamage", 1, true) ~= nil, h.absent)
Check("header: the outside change named and flagged", h.changedByOthers:find("nameplateShowFriendlyPlayers x1", 1, true) ~= nil
	and h.flags:find("changed by something else", 1, true) ~= nil, h.changedByOthers .. " | " .. h.flags)
Check("frames: one length a frame", #rec.frames > 60, #rec.frames)
local lines = rec.lines
Check("events recorded with their arguments", Has(lines, "\te\tNAME_PLATE_UNIT_ADDED\ts:nameplate1$") ~= nil)
Check("the recorder's own writes left out of the stream", Has(lines, "\te\tCVAR_UPDATE\t") == nil
	or not Has(lines, "\te\tCVAR_UPDATE\ts:nameplateShowFriendlyPlayers\ts:1"), Has(lines, "CVAR_UPDATE"))
local hpAt = IndexOf(lines, "\ts\ttarget\thp\t95$")
local eventAt = hpAt and IndexOf({ select(hpAt, unpack(lines)) }, "\te\tUNIT_HEALTH\ts:target$")
Check("a unit's change written just before the event about it", hpAt ~= nil and eventAt == 2,
	tostring(hpAt) .. " " .. tostring(eventAt))
Check("a secret read kept as ?", Has(lines, "\ts\ttarget\thp\t%?$") ~= nil)
local startAt = IndexOf(lines, "\ts\tquest:101\tobjectives\t1$")
local movedAt = IndexOf(lines, "\ts\tquest:101\tobjectives\t2$")
Check("a quest's progress: as it starts, then its count moving on written just before the quest log update",
	startAt ~= nil and movedAt ~= nil and movedAt > startAt
	and (lines[movedAt + 1] or ""):find("\te\tQUEST_LOG_UPDATE$") ~= nil, tostring(startAt) .. " " .. tostring(movedAt))
C_QuestLog = nil
Check("a unit's raid marker; no marker, nil", Has(lines, "\ts\ttarget\traidTarget\t8$") ~= nil
	and Has(lines, "\ts\tnameplate1\traidTarget\tnil$") ~= nil, Has(lines, "raidTarget"))
Check("an NPC's tooltip line 2, its tab made a space, read once for its GUID; none asked for players",
	Has(lines, "\ts\ttarget\ttipLine2\tDummy Keeper$") ~= nil and tipReads == 1
	and Has(lines, "\ts\tnameplate1\ttipLine2\tnil$") ~= nil, ("%s; %d reads"):format(tostring(Has(lines, "tipLine2")),
	tipReads))
Check("the widget sets (a prey widget's shown state with it), the prey quest and the prey types",
	Has(lines, "\ts\twidgets\tGetTopCenterWidgetSetID\t1:5001/31/1,5002/0$") ~= nil
	and Has(lines, "\ts\twidgets\tGetPowerBarWidgetSetID\tnil$") ~= nil
	and Has(lines, "\ts\twidgets\tpreyQuest\tnil$") ~= nil
	and Has(lines, "\ts\twidgets\tpreyTypes\tPreyHuntProgress=31$") ~= nil, Has(lines, "\ts\twidgets\t"))
C_UIWidgetManager, C_TooltipInfo, GetRaidTargetIndex = nil, nil, nil
Check("an icon's refresh: whether it's a real cooldown, its start from now (the bench's clock isn't the game's), "
	.. "its length", Has(lines, "\ts\tframe:EssentialCooldownViewer%.abc\ticon_isOnActualCooldown\ttrue$") ~= nil
	and Has(lines, "\ts\tframe:EssentialCooldownViewer%.abc\ticon_cooldownStartIn\t%-2$") ~= nil
	and Has(lines, "\ts\tframe:EssentialCooldownViewer%.abc\ticon_cooldownDuration\t8$") ~= nil,
	Has(lines, "icon_cooldownStartIn"))
Check("a plate's alpha as shown, to 0.01 (which plates were faded); you with no personal plate, nil",
	Has(lines, "\ts\tnameplate1\tplateAlpha\t0%.35$") ~= nil and Has(lines, "\ts\tplayer\tplateAlpha\tnil$") ~= nil,
	Has(lines, "\ts\tnameplate%d\tplateAlpha"))
Check("the game's released plate frames Cinematic still holds faded, at the start: how many, their alphas "
	.. "(an up plate's left out)", Has(lines, "^0%.000\ts\tplatePool\tfaded\t2$") ~= nil
	and Has(lines, "^0%.000\ts\tplatePool\talphas\t0|0%.35$") ~= nil, Has(lines, "platePool"))
Check("a plate up that took one of those frames: which one, at once or a moment after the event (the game's "
	.. "handler first or ours)", Has(lines, "\ts\tplatePool\ttook\tnameplate9:2$") ~= nil
	and Has(lines, "\ts\tplatePool\ttook\tnameplate10:1$") ~= nil, Has(lines, "\ttook\t"))
local wrath = rec.spells and rec.spells[5176]
Check("your bars' spells kept with their slots, ranges and kind; each unit's range answers for them; interact "
	.. "distances out of fights only (never asked in one)", wrath and wrath.slots == "1" and wrath.maxRange == 30
	and wrath.harmful == true and Has(lines, "\ts\ttarget\tinRange\t5176:1$") ~= nil
	and Has(lines, "\ts\tnameplate1\tinRange\t5176:0$") ~= nil and Has(lines, "\ts\tnameplate1\tinteract4\ttrue$") ~= nil
	and Has(lines, "\ts\ttarget\tinteract4\tnil$") ~= nil and interactInFight == 0,
	("slots %s, range %s, target %s, asked in a fight %d"):format(tostring(wrath and wrath.slots),
	tostring(wrath and wrath.maxRange), tostring(Has(lines, "\ttarget\tinRange")), interactInFight))
Check("the mark", Has(lines, "\tm\tAldren1 waves$") ~= nil)
Check("the cursor in whole pixels", Has(lines, "\ts\tcursor\txy\t512,300$") ~= nil)
Check("you: zone and speed", Has(lines, "\ts\tplayer\tzone\tStormwind City$") ~= nil)

-- A /reload mid-recording (no /simrec stop): what was recorded is kept,
-- closed as cut off at the next login, and your settings put back.
SlashCmdList.SIMREC("start cut")
Run(1, function() if math.random() < 0.3 then wow.Fire("UNIT_HEALTH", "target") end end)
SlashCmdList.SIMREC("list")
Check("/simrec list while recording says so", Has(said, "cut: recording now") ~= nil)
ns.Recorder.Forget() -- (the session ends: only the saved table is left)
Check("the cut-off one's lines were in the saved table already", CinematicRecorderDB.active == "cut"
	and CinematicRecorderDB.recordings.cut and #CinematicRecorderDB.recordings.cut.lines > 5
	and Get("nameplateShowFriendlyPlayers") == "1")
wow.Fire("PLAYER_LOGIN")
local cut = CinematicRecorderDB.recordings.cut
Check("login after a cut-off recording: kept up to there, closed, said, settings back", CinematicRecorderDB.active == nil
	and cut and cut.header.stopped:find("cut off", 1, true) ~= nil and tonumber(cut.header.length) > 0.5
	and tonumber(cut.header.events) > 0 and cut.header.changedCounts == nil and Has(said, "kept up to there") ~= nil
	and Get("nameplateShowFriendlyPlayers") == "0", cut and cut.header.stopped)
CinematicRecorderDB.recordings.cut = nil

-- Into a scenario: saved as the game would, converted, played on the bench.
local function Serialize(v, indent)
	indent = indent or ""
	if type(v) == "table" then
		local out = { "{\n" }
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for _, k in ipairs(keys) do
			local key = type(k) == "number" and ("[" .. k .. "]") or ("[%q]"):format(k)
			out[#out + 1] = indent .. "\t" .. key .. " = " .. Serialize(v[k], indent .. "\t") .. ",\n"
		end
		out[#out + 1] = indent .. "}"
		return table.concat(out)
	elseif type(v) == "number" or type(v) == "boolean" then
		return tostring(v)
	end
	assert(type(v) == "string", "the saved table holds a " .. type(v) .. ": the game wouldn't save it")
	return ("%q"):format(v)
end
local tmp = os.getenv("TEMP") or os.getenv("TMP") or "."
local sv = tmp .. "/CinematicRecorder-offline.lua"
local outDir = tmp .. "/simrecorder-offline"
local f = assert(io.open(sv, "w"))
f:write("CinematicRecorderDB = " .. Serialize(CinematicRecorderDB) .. "\n")
f:close()
local cmd = ('python -I Tools/sim/convert.py --file "%s" --out "%s" city'):format(sv, outDir)
local refused = io.popen(cmd .. " 2>&1"):read("*a")
Check("the converter refuses the flagged recording", refused:find("REFUSED city", 1, true) ~= nil, refused)
local out = io.popen(cmd .. " --force 2>&1"):read("*a")
Check("converted with --force", out:find("-> ", 1, true) ~= nil, out)
local path = outDir .. "/city-forever.lua"
local text = io.open(path, "r") and io.open(path, "r"):read("*a") or ""
for _, leak in ipairs({ "Sapo", "Aldren", "0ABCDEF0", "4395" }) do
	Check("no " .. leak .. " in the scenario", text ~= "" and not text:find(leak, 1, true))
end
local scenario = dofile(path)
Check("the scenario loads, its stream whole", scenario and #scenario.stream > 20 and scenario.header.client == "forever",
	scenario and #scenario.stream)

local Bench = dofile("Tools/sim/bench.lua")
local bench = Bench.New({ client = "forever", fps = 30 })
bench:Play(scenario, { profile = "Balanced" })
local errors = {}
for e, n in pairs(bench.count.errors) do errors[#errors + 1] = n .. "x " .. e end
Check("the bench plays it with no errors", #errors == 0, table.concat(errors, "; "))
Check("the bench got its plate events", (bench.count.events.NAME_PLATE_UNIT_ADDED or 0) >= 5,
	bench.count.events.NAME_PLATE_UNIT_ADDED)
Check("the bench's report doesn't say synthetic", not bench:Report():find("SYNTHETIC", 1, true))
Check("the report has the engine map", bench:Report():find("-- engine map:", 1, true) ~= nil)
-- (The bench answers from the recording: the marker, the title, the widget
-- sets, the prey check through them.)
local tip = C_TooltipInfo.GetUnit("target")
local set = C_UIWidgetManager.GetAllWidgetsBySetID(C_UIWidgetManager.GetTopCenterWidgetSetID())
Check("the bench: the target's raid marker, its title, the widget set (a new table each call), hunting prey",
	GetRaidTargetIndex("target") == 8 and GetRaidTargetIndex("nameplate1") == nil
	and tip and tip.lines[2] and tip.lines[2].leftText == "Dummy Keeper"
	and #set == 2 and set[1].widgetType == 31 and set ~= C_UIWidgetManager.GetAllWidgetsBySetID(1)
	and C_UIWidgetManager.GetPreyHuntProgressWidgetVisualizationInfo(5001).shownState == 1
	and bench.ns.IsHuntingPrey(bench.now, true) == true,
	("marker %s, title %s, %d widgets, prey %s"):format(tostring(GetRaidTargetIndex("target")),
	tostring(tip and tip.lines[2] and tip.lines[2].leftText), #set, tostring(bench.ns.IsHuntingPrey(bench.now, true))))
-- (A client with no API docs here (retail): Enum the stub, the prey types
-- put in from the recording, the rest of Enum still the stub.)
rawset(_G, "Enum", bench.wow.Stub)
local put = bench:WidgetEnum(scenario)
Check("the bench: with Enum the stub, the recording's prey types put in, the rest still the stub", put == 1
	and Enum.UIWidgetVisualizationType.PreyHuntProgress == 31 and Enum.WidgetShownState.Hidden == 0
	and Enum.PlayerInteractionType == bench.wow.Stub, put)
-- Tools/sim/report.lua over it: a report per profile.
local reportOut = outDir .. "/baselines"
local reportSaid = io.popen(('python -I Tools/offline/run.py Tools/sim/report.lua --dir "%s" --out "%s" --profiles Balanced,Subtle city-forever 2>&1')
	:format(outDir, reportOut)):read("*a")
local balanced = io.open(reportOut .. "/city-forever-Balanced.txt", "r")
local text2 = balanced and balanced:read("*a") or ""
if balanced then balanced:close() end
Check("report.lua: a report per profile, with the map", text2:find("-- engine map:", 1, true) ~= nil
	and io.open(reportOut .. "/city-forever-Subtle.txt", "r") ~= nil, reportSaid)
os.remove(reportOut .. "/city-forever-Balanced.txt")
os.remove(reportOut .. "/city-forever-Subtle.txt")
os.remove(sv)
os.remove(path)

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
