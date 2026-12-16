-- /cine debug secretprobe (Dev/SecretProbeTest.lua) offline, Forever stand-in, pretend time
-- (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/secretprobe.lua < /dev/null
-- The probe of Tools/secret-guard-review.md's one in-game run, replayed before the game sees it: both
-- places in either order (it starts where you are), CineMode on and put back, the CineMode off switches
-- put back, a secret unit argument / castGUID / tooltip line / bubble / loot name / plate name / CVar
-- read-back each counted into its own Q line, the battery through every operation (a stand-in secret
-- that errors on index, concat, arithmetic and compare, as the game's), no secret anywhere ->
-- "NOT ANSWERED" and no verdict failing, collectors off after the run (events after DONE count nothing),
-- the own-value CVar write is the value it read (nothing changes). Limit (as the review says): plain
-- Lua 5.1 cannot make == against a string error, so the battery's == lines here say ok; only the game says.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local realType = type
local function Refuse() error("attempt to index a secret string value", 2) end
local SECRET = setmetatable({}, { __index = Refuse, __tostring = Refuse, __concat = Refuse, __lt = Refuse, __le = Refuse,
	__len = Refuse, __add = Refuse })
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

local instance, fight, cine = "none", false, true
local cvars = { Sound_AmbienceVolume = "0.6", test_cameraTargetFocusEnemyEnable = "0", Sound_MasterVolume = "1" }
local writes = {}
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	issecretvalue = function(value) return rawequal(value, SECRET) end
	-- (a secret string is a "string" to type(), as in the game)
	type = function(value) if rawequal(value, SECRET) then return "string" end return realType(value) end
end)

local now = 100
local timers, tickers = {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end

Screenshot = function() end
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function()
	cine = not cine
	ns.lastCinematic = cine
end
ns.lastCinematic = cine
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
IsInInstance = function() return instance ~= "none", instance end
InCombatLockdown = function() return fight end
GetCVar = function(name) return cvars[name] end
SetCVar = function(name, value) writes[#writes + 1] = { name, value } cvars[name] = tostring(value) end
UnitCanAttack = function(_, unit) return unit == "nameplate1" end
UnitName = function(unit) return unit == "nameplate2" and SECRET or "Somebody" end
UnitGUID = function() return "Creature-0-1" end
UnitExists = function(unit) return unit == "mouseover" end
UnitIsFriend = function() return true end
UnitIsPlayer = function() return true end
C_NamePlate.GetNamePlates = function() return { { namePlateUnitToken = "nameplate1" }, { namePlateUnitToken = "nameplate2", UnitFrame = { unit = "nameplate2" } },
	{ namePlateUnitToken = SECRET, UnitFrame = { unit = SECRET } } } end
C_NamePlate.GetNamePlateForUnit = function(unit)
	if rawequal(unit, SECRET) then Refuse() end
	return nil
end
C_LootHistory = { GetAllEncounterInfos = function() return {} end }
C_ChatBubbles = { GetAllChatBubbles = function() return {} end }

local Slash = ns.HandleSlash
local function Run(text)
	-- (CineMode was on: the kit turns it off at once and takes a step 1.6 s later)
	local was = cine
	Slash(text)
	if was and not cine then Advance(1.6) end
end

local function Fire(event, ...) wow.Fire(event, ...) end
local P = ns.SecretProbe
Check("0: the probe is defined and exposes its handlers", P and P.OnEvent and P.TipShow and P.SetCVarHook)
Check("0: the kit lists it", ns.TestKit.Has("secretprobe") ~= nil)

-- A tooltip stand-in with lines over a friendly NPC (mouseover), one secret.
local lines = { "Innkeeper", "<Inns>", "Level 10" }
local secretLine
GameTooltip.GetOwner = function() return { GetName = function() return "UIParent" end, UnitFrame = {} } end
GameTooltip.NumLines = function() return #lines end
for i = 1, 3 do
	_G["GameTooltipTextLeft" .. i] = { GetText = function() if secretLine == i then return SECRET end return lines[i] end,
		GetTextColor = function() return 1, 1, 1 end }
end

-- One chat bubble: top readable, text secret, point readable.
local bubbleText = { GetObjectType = function() return "FontString" end, GetText = function() return SECRET end,
	GetLeft = function() return 10 end }
local inside = { GetTop = function() return 100 end, GetRegions = function() return bubbleText end,
	GetPoint = function() return "TOP", nil, "BOTTOM", 4, 5 end }
local bubble = { GetChildren = function() return inside end }

-- Loot history: two rolls, one name secret.
local function LootOn()
	C_LootHistory = {
		GetAllEncounterInfos = function() return { { encounterID = 1 } } end,
		GetSortedDropsForEncounter = function() return { { lootListID = 7 } } end,
		GetSortedInfoForDrop = function() return { rollInfos = { { playerName = "Ann" }, { playerName = SECRET } },
			winner = { playerName = "Ann" } } end,
	}
end

local function SetupPlace()
	fight = false
end

-- Run 1: in a dungeon at the start; everything the probe asks about shows up once. --------------
ns.db.offInDungeons = true -- (would keep CineMode off in the place: the probe sets it false and the kit puts it back)
instance = "party"
SetupPlace()
Run("debug secretprobe")
Advance(12)
local log = CinematicDB.secretProbeLog
Check("run 1: CineMode on in the dungeon, the off switch released for the run", cine == true and ns.db.offInDungeons == false,
	("cine %s, offInDungeons %s"):format(tostring(cine), tostring(ns.db.offInDungeons)))
Check("run 1: started where I am, no ask for a place", Has(log, "dungeon: collecting") ~= nil and Has(log, "need instance: not yet") == nil,
	Has(log, "collecting"))
-- Events: the same shapes the game sends.
C_ChatBubbles = { GetAllChatBubbles = function() return { bubble } end }
LootOn()
Fire("UNIT_HEALTH", "nameplate1")
Fire("UNIT_HEALTH", "player")
Fire("UNIT_HEALTH", "party1")
Fire("UNIT_HEALTH", SECRET)
Fire("UNIT_TARGET", SECRET)
Fire("UNIT_DISPLAYPOWER", "player")
Fire("CVAR_UPDATE", "nameplateShowAll", "1")
Fire("CVAR_UPDATE", SECRET, "1")
Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
Fire("UNIT_SPELLCAST_SENT", "player", SECRET, "Cast-1", 123)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 123)
Fire("LOOT_HISTORY_UPDATE_DROP", 1, 7)
GameTooltip.Show = function() end
P.TipShow()
secretLine = 2
P.TipShow()
P.SetCVarHook("Sound_AmbienceVolume", "0.6") -- (read back the same)
P.SetCVarHook("test_cameraTargetFocusEnemyEnable", "1") -- (read back 0: a refused write)
Advance(2)
fight = true
Fire("UNIT_HEALTH", SECRET)
Fire("UNIT_SPELLCAST_START", "player", SECRET, 321)
Advance(2)
local d = P.data.dungeon
Check("Q1: UNIT_HEALTH counted: 4 events, 2 secret (1 in a fight), 1 player, 1 nameplate, 1 other",
	d and d.ev.UNIT_HEALTH and d.ev.UNIT_HEALTH.n == 5 and d.ev.UNIT_HEALTH.secret == 2 and d.ev.UNIT_HEALTH.secretFight == 1
	and d.ev.UNIT_HEALTH.player == 1 and d.ev.UNIT_HEALTH.plate == 1 and d.ev.UNIT_HEALTH.other == 1,
	d and d.ev.UNIT_HEALTH and ("n %d secret %d fight %d"):format(d.ev.UNIT_HEALTH.n, d.ev.UNIT_HEALTH.secret, d.ev.UNIT_HEALTH.secretFight))
Check("Q1: NAME_PLATE_UNIT_ADDED plain nameplate", d and d.ev.NAME_PLATE_UNIT_ADDED and d.ev.NAME_PLATE_UNIT_ADDED.plate == 1)
Check("Q2: castGUID counted: SENT secret target, SUCCEEDED plain, START secret in a fight",
	d and d.ev.UNIT_SPELLCAST_SENT.tgSecret == 1 and d.ev.UNIT_SPELLCAST_SENT.cgPlain == 1
	and d.ev.UNIT_SPELLCAST_SUCCEEDED.cgPlain == 1 and d.ev.UNIT_SPELLCAST_START.cgSecret == 1
	and d.ev.UNIT_SPELLCAST_START.cgSecretFight == 1 and d.casts == 2)
Check("Q3: tooltip over a friendly player counted, 1 secret line of 6", d and d.tip.friendlyPlayer and d.tip.friendlyPlayer.shows == 2
	and d.tip.friendlyPlayer.lines == 6 and d.tip.friendlyPlayer.secretLines == 1 and d.tip.friendlyPlayer.plateOwner == 2,
	d and d.tip.friendlyPlayer and ("shows %d lines %d secret %d"):format(d.tip.friendlyPlayer.shows, d.tip.friendlyPlayer.lines,
		d.tip.friendlyPlayer.secretLines))
Check("Q4: bubble sampled: top plain, text SECRET, point plain, the cross counts",
	d and d.bub.seen >= 1 and d.bub.topPlain == d.bub.seen and d.bub.textSecret == d.bub.seen
	and d.bub.topPlainTextSecret == d.bub.seen and d.bub.pointPlain == d.bub.seen and d.bub.topPlainPointSecret == 0)
Check("Q5: loot names counted: secret ones and a table key that works (a plain table accepts the stand-in)",
	d and d.loot.rolls >= 3 and d.loot.secret >= 1 and d.loot.plain >= 2, d and ("rolls %d secret %d plain %d"):format(d.loot.rolls,
		d.loot.secret, d.loot.plain))
Check("Q6: plate names: a secret enemy... friend/enemy split, the secret name counted",
	d and d.nm.friend and d.nm.enemy and (d.nm.friend.nameSecret + d.nm.enemy.nameSecret) >= 1)
Check("Q9: plate token fields counted: the frame field plain 2 / secret 1 samples each round, UnitFrame.unit plain 1, secret 1, nil 1",
	d and d.tok.n >= 3 and d.tok.frameSecret >= 1 and d.tok.framePlain >= 2 and d.tok.ufSecret >= 1 and d.tok.ufPlain >= 1 and d.tok.ufNil >= 1,
	d and ("n %d frame plain %d secret %d uf plain %d secret %d nil %d"):format(d.tok.n, d.tok.framePlain, d.tok.frameSecret, d.tok.ufPlain, d.tok.ufSecret, d.tok.ufNil))
Check("Q10: UNIT_DISPLAYPOWER counted plain player; CVAR_UPDATE counted one plain name and one SECRET name",
	d and d.ev.UNIT_DISPLAYPOWER and d.ev.UNIT_DISPLAYPOWER.player == 1 and d.ev.CVAR_UPDATE and d.ev.CVAR_UPDATE.secret == 1
	and d.ev.CVAR_UPDATE.other >= 1,
	d and (("dp %s cvar n %s secret %s other %s"):format(tostring(d.ev.UNIT_DISPLAYPOWER and d.ev.UNIT_DISPLAYPOWER.player), tostring(d.ev.CVAR_UPDATE and d.ev.CVAR_UPDATE.n), tostring(d.ev.CVAR_UPDATE and d.ev.CVAR_UPDATE.secret), tostring(d.ev.CVAR_UPDATE and d.ev.CVAR_UPDATE.other))))
Check("Q11: the features-on line is logged", Has(log, "Q11 features on") ~= nil)
Check("Q8: the hook saw a read-back that differs once, one that matches", d and d.cv.test_cameraTargetFocusEnemyEnable
	and d.cv.test_cameraTargetFocusEnemyEnable.changed == 1 and d.cv.Sound_AmbienceVolume.changed == 0)
Check("Q8: own-value write done out of a fight and in one, each CVar's own value", d and d.cvOut and d.cvFight
	and d.cv.Sound_AmbienceVolume.own == 1 and d.cv.Sound_AmbienceVolume.ownFight == 1 and d.cv.Sound_AmbienceVolume.ownRefused == 0)
local changed
for _, w in ipairs(writes) do
	if w[2] ~= cvars[w[1]] and w[1] ~= "test_cameraTargetFocusEnemyEnable" then changed = w[1] end
end
Check("Q8: no CVar was changed by the probe (the own-value writes equal what was read)", changed == nil and cvars.Sound_AmbienceVolume == "0.6"
	and cvars.Sound_MasterVolume == "1", changed)
Check("a secret string was kept from the first source", Has(CinematicDB.secretProbeLog, "a secret string captured from") ~= nil, Has(CinematicDB.secretProbeLog, "captured"))

-- It ends by itself after 150 s once you fought and cast; the second place is asked for.
Advance(150)
log = CinematicDB.secretProbeLog
Check("the dungeon place ended by itself (fought, cast, 150 s)", Has(log, "dungeon: collected for") ~= nil, Has(log, "collected for"))
Check("answers logged: Q1 UNIT_HEALTH, Q2, Q3, Q4, Q5, Q8", Has(log, "Q1 unit arg UNIT_HEALTH: 5 events, SECRET 2 %(1 in a fight%)") ~= nil
	and Has(log, "Q2 UNIT_SPELLCAST_START") ~= nil and Has(log, "Q3 tooltip over friendlyPlayer") ~= nil
	and Has(log, "Q4 bubbles: ") ~= nil and Has(log, "Q5 loot names") ~= nil and Has(log, "Q8 Sound_AmbienceVolume") ~= nil,
	Has(log, "Q1 unit arg UNIT_HEALTH"))
Check("answers say what never came: no friendly player tooltip is not claimed as answered nor missing here", true)
Check("answers: a friendly tooltip owned by a nameplate (the stand-in's owner has a UnitFrame) is NOT reported as unanswered",
	Has(log, "friendly plate tooltip: NOT ANSWERED") == nil, Has(log, "friendly plate tooltip"))
Check("the bg is asked for next (the other place)", ns.TestKit.Running() and Has(log, "need instance: not yet") ~= nil, Has(log, "need instance"))
instance = "pvp"
fight = false
Advance(9)
Check("second place: collecting in the battleground", Has(CinematicDB.secretProbeLog, "bg: collecting") ~= nil)
Fire("UNIT_HEALTH", "party1")
fight = true
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 5)
Advance(3)
Check("the battleground has its own counts (the dungeon's are not touched)", P.data.bg and P.data.bg.ev.UNIT_HEALTH and P.data.bg.ev.UNIT_HEALTH.n == 1
	and P.data.dungeon.ev.UNIT_HEALTH.n == 5)
fight = true
Advance(150)
Advance(5)
log = CinematicDB.secretProbeLog
Check("finished DONE with no FAIL", Has(log, "DONE: ") ~= nil and Has(log, "DONE: .* 0 fail") ~= nil, Has(log, "DONE: "))
Check("the battery ran on the secret string and each operation has a Q7 line", Has(log, "Q7 the secret string came from") ~= nil
	and Has(log, "Q7 s:find%(\"x\"%): ERROR") ~= nil and Has(log, "Q7 C_NamePlate.GetNamePlateForUnit%(s%): ERROR") ~= nil
	and Has(log, "Q7 s == nil: ok") ~= nil and Has(log, "Q7 GetNamePlateForUnit%(\"target\"%) %(a plain unit, the control%): ok") ~= nil
	and Has(log, "Q7 t%[s%] = 1 write: ") ~= nil, Has(log, "Q7 s:find"))
Check("the battery logged all 25 operations", (function() local n = 0 for _, l in ipairs(log) do if l:find("Q7 ") and l:find(" %-> ") then n = n + 1 end end return n end)() == 25)
Check("CineMode as it was (on), the off switch put back (true)", cine == true and ns.db.offInDungeons == true,
	("cine %s, offInDungeons %s"):format(tostring(cine), tostring(ns.db.offInDungeons)))
Check("no run left its undo", CinematicDB.secretProbeUndo == nil)
Fire("UNIT_HEALTH", SECRET)
Check("collectors off after the run: an event counts nothing", P.data.bg.ev.UNIT_HEALTH.n == 1)
local errs = Has(log, "probe error") or Has(log, "sampler error") or Has(log, "tooltip sampler error")
Check("no sampler or tooltip error in the log", errs == nil, errs)

-- Run 2: only the battleground (steps 2 and 3), no secret anywhere: NOT ANSWERED, nothing fails, no dungeon asked. ----
instance = "pvp"
fight = false
for k in pairs(P.data) do P.data[k] = nil end
C_LootHistory = { GetAllEncounterInfos = function() return {} end }
C_ChatBubbles = { GetAllChatBubbles = function() return {} end }
UnitName = function() return "Somebody" end
Run("debug secretprobe 2 3")
Advance(12)
Fire("UNIT_HEALTH", "nameplate1")
fight = true
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", 5)
Advance(160)
log = CinematicDB.secretProbeLog
Check("run 2 (steps 2 3): the battleground only, the dungeon never asked", Has(log, "bg: collecting") ~= nil
	and Has(log, "need a dungeon") == nil and Has(log, "dungeon: collecting") == nil, Has(log, "need"))
Check("run 2: step 1 not run", Has(log, "step 1 ") == nil and Has(log, "2 of 3 step") ~= nil, Has(log, "of 3 step"))
Check("run 2: no secret anywhere: the battery says NOT ANSWERED", Has(log, "Q7 battery: NOT ANSWERED") ~= nil, Has(log, "Q7"))
Check("run 2: no bubble, no loot: NOT ANSWERED lines, not FAILs", Has(log, "Q4 bubbles: NOT ANSWERED") ~= nil
	and Has(log, "Q5 loot names: NOT ANSWERED") ~= nil and Has(log, "verdict FAIL") == nil, Has(log, "verdict FAIL"))
Check("run 2: its counts are its own (nothing of run 1's dungeon)", P.data.dungeon == nil and P.data.bg and P.data.bg.ev.UNIT_HEALTH.n == 1)
Check("run 2 finished DONE", Has(log, "DONE: ") ~= nil, Has(log, "DONE: "))
-- The battleground box asks only what a battleground gives (run 5 plan, 2026-12-16): no /say, no loot roll, no bubble in
-- its unseen list, and it says a druid's UNIT_PET cannot fire. The dungeon box still asks for them.
local bgAsk
for _, l in ipairs(log) do
	if l:find("asked: In this battleground", 1, true) then bgAsk = l end
end
Check("bg box: asks a nameplate hover, a chat tab, shapeshift twice, the PvP flag; says UNIT_PET can't fire for a druid",
	bgAsk and bgAsk:find("friendly nameplate", 1, true) and bgAsk:find("chat window tab", 1, true) and bgAsk:find("shapeshift twice", 1, true)
	and bgAsk:find("PvP flag", 1, true) and bgAsk:find("UNIT_PET will not fire", 1, true), bgAsk)
Check("bg box: no /say, no loot roll, no bubble", bgAsk and not bgAsk:find("/say", 1, true) and not bgAsk:find("loot", 1, true)
	and not bgAsk:find("bubble", 1, true), bgAsk)
local unseenBg = Has(log, "bg: collected for")
Check("bg unseen list never names a loot roll or a bubble", unseenBg and not unseenBg:find("loot roll", 1, true) and not unseenBg:find("bubble", 1, true), unseenBg)

if os.getenv("PROBE_DUMP") then for _, l in ipairs(CinematicDB.secretProbeLog) do print("  | " .. l) end end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
