-- Combat Text Style: the recorded fights replayed (offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/combattextreplay.lua [forever|retail] < /dev/null
-- Each fight of Tools/offline/fixtures/combattext-fights/ (from ctspells step
-- 5's recordings, 2026-12-01, Forever druid level 27, solo, the Combat Log on
-- My actions, nobody else near): every event as the game sent it, in its
-- order and on its frame (casts of yours, hits and misses on your target,
-- hits on you, the log's lines, PLAYER_SWING), through the page's own code.
-- Alone, every hit on your target is yours: each fight must draw every one
-- and leave none out (the user, 2026-12-01: "this cant keep failing"; the
-- in-game runs found one case at a time, these replay all of them at once).
-- A new recording goes in the folder and its name in FIGHTS.
local client = arg and arg[1] or "forever"
local now = 1000
local base = 0
local mobOnYou = false -- (the mob targets you: a damage shield of yours answers its swing)
local fighting = false -- (InCombatLockdown)
local petOut = false -- (a pet out: a fight with your pet's casts in it)
local myClass = "DRUID"
local myAuras = {} -- (your buffs: { name, sourceUnit })
local timers = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stub)
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	issecretvalue = function() return false end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
	C_CombatLog = { AreFilteredEventsEnabled = function() return true end, SetFilteredEventsEnabled = function() end }
	UnitClass = function() return myClass, myClass end -- (each fight's own: SETUP below)
	-- (WoW's bit library, for the class's schools (small masks: 0-127).)
	bit = bit or {
		band = function(a, b)
			local r, p = 0, 1
			for _ = 1, 31 do
				if a % 2 == 1 and b % 2 == 1 then r = r + p end
				a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
			end
			return r
		end,
		bnot = function(a) return 4294967295 - a end,
	}
	UnitGUID = function(unit) if unit == "target" or unit == "nameplate1" then return "Creature-1" end end
	UnitCanAttack = function(_, unit) return unit == "target" or unit == "nameplate1" end
	UnitIsUnit = function(a, b)
		if a == b then return true end
		if a == "nameplate1target" and b == "player" then return mobOnYou end
		return (a == "nameplate1" and b == "target") or (a == "target" and b == "nameplate1")
	end
	UnitExists = function(unit) return unit == "target" or unit == "nameplate1" or (unit == "pet" and petOut) end
	IsInGroup, IsInRaid = function() return false end, function() return false end
	UnitIsTapDenied = function() return false end -- (your own mob, solo)
	InCombatLockdown = function() return fighting end
	-- (Your buffs and who cast them: a damage shield of yours, someone else's, or none.)
	C_Spell = C_Spell or {}
	local spellNames = { [467] = "Thorns", [1075] = "Thorns", [7294] = "Retribution Aura", [324] = "Lightning Shield",
		[2947] = "Fire Shield", [1292573] = "Wound", [12294] = "Mortal Strike", [1822] = "Rake" }
	local baseName = C_Spell.GetSpellName
	C_Spell.GetSpellName = function(id) return spellNames[id] or (baseName and baseName(id)) end
	C_UnitAuras = C_UnitAuras or {}
	C_UnitAuras.GetAuraDataByIndex = function(unit, i)
		if unit ~= "player" or fighting then return nil end
		return myAuras[i]
	end
	local plate = stub.CreateFrame("Frame", nil, UIParent)
	C_NamePlate = C_NamePlate or {}
	C_NamePlate.GetNamePlateForUnit = function(unit) if unit == "nameplate1" then return plate end end
	C_NamePlate.GetNamePlates = function() return { plate } end
	local methods = stub.Methods
	methods.RegisterUnitEvent = function(self, event, ...)
		self._events[event] = true
		self._units = self._units or {}
		self._units[event] = { ... }
	end
	-- luacheck: pop
end)

local function Send(event, unit, ...)
	for _, frame in ipairs(wow.frames) do
		local handler = frame._events[event] and frame._scripts.OnEvent
		local units = frame._units and frame._units[event]
		local wants = not units
		for _, each in ipairs(units or {}) do if each == unit then wants = true end end
		if handler and wants then
			local ok, err = pcall(handler, frame, event, unit, ...)
			if not ok then print("event error: " .. tostring(err)) end
		end
	end
end
-- Frames: time moves a frame at a time, due timers run, then the page's
-- holder's OnUpdate (its loop drops hits held past their wait there; the
-- holder is the frame on WorldFrame, CombatTextStyle.lua).
local FRAME = 0.02
local holders
local function Holders()
	if holders then return holders end
	holders = {}
	for _, frame in ipairs(wow.frames) do
		if frame._parent == WorldFrame then holders[#holders + 1] = frame end
	end
	return holders
end
local function Frames(seconds)
	local stop = now + seconds
	repeat
		now = now + FRAME
		local due, left = {}, {}
		for _, timer in ipairs(timers) do
			if timer.at <= now then due[#due + 1] = timer else left[#left + 1] = timer end
		end
		timers = left
		for _, timer in ipairs(due) do pcall(timer.fn) end
		for _, frame in ipairs(Holders()) do
			local update = frame._scripts and frame._scripts.OnUpdate
			if update then pcall(update, frame, FRAME) end
		end
	until now >= stop - 1e-9
end
-- One frame of a given length (the replay lands each event's frame exactly).
local function Step(dt)
	now = now + dt
	local due, left = {}, {}
	for _, timer in ipairs(timers) do
		if timer.at <= now then due[#due + 1] = timer else left[#left + 1] = timer end
	end
	timers = left
	for _, timer in ipairs(due) do pcall(timer.fn) end
	for _, frame in ipairs(Holders()) do
		local update = frame._scripts and frame._scripts.OnUpdate
		if update then pcall(update, frame, dt) end
	end
end
Frames(5) -- (what login left waiting)
local function Line(r, g, b, order) wow.Fire("COMBAT_LOG_MESSAGE", "|Ky1|k", r, g, b, order) end
Line(0.7, 0.7, 0.7, 0) -- (on retail hits count as no-log till a first line comes)
Frames(2)
-- (The Combat Log's My actions, as the user's saved file has it 2026-12-01.)
Blizzard_CombatLog_Filters = { currentFilter = 1, filters = { { name = "My actions", filters = { -- luacheck: ignore 111
	{ sourceFlags = { [17681] = true }, eventList = { SWING_DAMAGE = true, SPELL_DAMAGE = true, RANGE_DAMAGE = true,
		SPELL_PERIODIC_DAMAGE = true, SPELL_HEAL = true, SPELL_PERIODIC_HEAL = true, PARTY_KILL = true } },
	-- (Its second part, as saved: no sources, every destination flag false. In
	-- game it sends nothing: it lists the misses, and no miss ever came with a
	-- line (runs q408d, q02f0). Read as "any source", it made the pet rule
	-- think your pet's lines come: run q6b07, 2026-12-02.)
	{ destFlags = { [17681] = false, [12561] = false }, eventList = { SWING_MISSED = true, SPELL_MISSED = true,
		RANGE_MISSED = true, SWING_DAMAGE = true, SPELL_DAMAGE = true, SPELL_HEAL = true, SPELL_EXTRA_ATTACKS = true } },
} } } }
local whose = ns.combatTextWhose
local L = ns.CombatTextLines

local FIGHTS = { "q6dce", "q0add", "q02f0", "q408d", "q2c57", "q5436", "q5e22", "q7217", "q6b07", "qbeda", "qe230" }
-- (Hits nothing can prove yours, so left out by the rule (only ever your own),
-- each named: q5436 28.031, a RESIST on your target with no cast of yours in
-- its frame and no line (misses come with none).)
-- q7217 (a warlock, level 13): 5 Nature hits on your target every 2 s, each
-- 0.3 s before a hit on you (a damage shield's pattern); a warlock deals no
-- Nature and had no damage shield of its own (Blood Pact, Might of Stormwind
-- from no one in the group): not yours by the rule. 4 here: the fifth
-- (620.806) was still waiting when the recording ended (not judged).
local EXCUSED = { q5436 = 1, q7217 = 4 }
-- (Each fight's class and the buffs on you as it started, from its log: the
-- druid's own Thorns (q5e22 cast it in the fight), the warlock's Blood Pact
-- from its imp and Might of Stormwind from no one in the group.)
local SETUP = {
	q7217 = { class = "WARLOCK", pet = true, auras = { { name = "Blood Pact", sourceUnit = "pet" }, { name = "Might of Stormwind" } } },
	q6b07 = { class = "WARLOCK", pet = true, auras = { { name = "Blood Pact", sourceUnit = "pet" }, { name = "Demon Skin", sourceUnit = "player" },
		{ name = "Mark of the Wild" }, { name = "Might of Stormwind" } } },
	qe230 = { class = "HUNTER", auras = { { name = "Aspect of the Monkey", sourceUnit = "player" } } },
	qbeda = { class = "WARLOCK", pet = true, auras = { { name = "Demon Skin", sourceUnit = "player" }, { name = "Mark of the Wild" },
		{ name = "Might of Stormwind" } } },
}
local DEFAULT = { class = "DRUID", auras = { { name = "Thorns", sourceUnit = "player" } } }
local fails = 0
for _, name in ipairs(FIGHTS) do
	ns.db.styleGeneral, ns.db.combatTextStyle, ns.db.combatTextNumbers = true, true, true
	ns.db.combatTextDamageBy = "ours"
	ns.combatTextBlocked = nil
	ns.BumpSettings() -- (settings set by hand: the page's kept "live" answer asks again, as the menu's change would)
	Frames(3)
	wipe(L.lines) wipe(L.swingLines) wipe(L.pending) wipe(L.owed)
	mobOnYou = true -- (solo: the mob you fight targets you)
	-- (The fight's class and buffs as it started: SETUP.)
	fighting = false
	local setup = SETUP[name] or DEFAULT
	myClass, myAuras = setup.class, setup.auras
	ns.CombatTextOff.mask = nil
	Send("UNIT_AURA", "player")
	local mine, others, onTarget = whose.mine, whose.others, 0
	-- (A recording cut right after a hit (q2c57 stopped at a Thorns hit, the
	-- hit on you proving it came after): a hit still waiting when it ends,
	-- left out only after its last event, isn't judged.)
	local last = 0
	for row in io.lines("Tools/offline/fixtures/combattext-fights/" .. name .. ".txt") do
		last = math.max(last, tonumber(row:match("^([%d%.]+)")) or 0)
	end
	local cut = last
	local lost, petDrawn = {}, 0
	local show = os.getenv("REPLAY_TRACE") == name
	-- (A pet out, from the fight's log ("pet out true"): qbeda's pet only swung,
	-- no casts in the recording.)
	petOut = (SETUP[name] or DEFAULT).pet == true
	ns.combatTextRecord = function(text)
		if tostring(text):find("^PET'S") or tostring(text):find("^TOTEM'S") then petDrawn = petDrawn + 1 end
		if show and not tostring(text):find("^%d") then print(("  %.3f page: %s"):format(now - base, tostring(text):sub(1, 110))) end
		if text == "LEFT OUT" or tostring(text):find("LEFT OUT", 1, true) then lost[#lost + 1] = ("%.3f"):format(now - base) end
	end
	base = now
	for row in io.lines("Tools/offline/fixtures/combattext-fights/" .. name .. ".txt") do
		local t, rest = row:match("^([%d%.]+) (.+)$")
		t = tonumber(t)
		-- (Frames up to this event's own frame; events of one instant share it.)
		if base + t > now + 1e-6 then
			while base + t - now > FRAME + 1e-6 do Step(FRAME) end
			Step(base + t - now)
		end
		if show then print(("  %.3f %s"):format(t, rest)) end
		local id = rest:match("^CAST .- %(([%d%.]+)%)$")
		local petId = rest:match("^PET CAST .- %(([%d%.]+)%)$")
		local who, action, flag, school = rest:match("^(%u[%u ]-) UNIT_COMBAT (%u+) flag (%S*) school ([%d%.]+)$")
		local r, g, b, order = rest:match("^LOG line color ([%d%.]+),([%d%.]+),([%d%.]+) order ([%d%.]+)$")
		if petId then
			Send("UNIT_SPELLCAST_SUCCEEDED", "pet", "pet-" .. petId, math.floor(tonumber(petId)))
		elseif id then
			Send("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-" .. id, math.floor(tonumber(id)))
		elseif who == "TARGET" then
			onTarget = onTarget + 1
			Send("UNIT_COMBAT", "nameplate1", action, flag, 100, math.floor(tonumber(school)))
		elseif who == "ON PET" then
			Send("UNIT_COMBAT", "pet", action, flag, 50, math.floor(tonumber(school)))
		elseif who == "ON YOU" then
			Send("UNIT_COMBAT", "player", action, flag, 50, math.floor(tonumber(school)))
		elseif r then
			Line(tonumber(r), tonumber(g), tonumber(b), math.floor(tonumber(order)))
		elseif rest:find("^PLAYER_SWING") then
			wow.Fire("PLAYER_SWING", 1, 0)
		end
	end
	Frames(2)
	ns.combatTextRecord = nil
	Frames(2)
	-- (The unjudged ones: drawn or left out, they don't count either way.)
	local drawn, out = whose.mine - mine + petDrawn, whose.others - others
	local late = 0
	for _, at in ipairs(lost) do if tonumber(at) > cut then late = late + 1 end end
	out = out - late - (EXCUSED[name] or 0)
	onTarget = onTarget - late - (EXCUSED[name] or 0)
	local unjudged = late
	local ok = out == 0 and drawn == onTarget
	if not ok then fails = fails + 1 end
	print(("%s %s: %d hits on your target, %d drawn as yours, %d left out%s%s"):format(ok and "PASS" or "FAIL", name,
		onTarget, drawn, out, out > 0 and (" (at " .. table.concat(lost, ", ") .. " s)") or "",
		(unjudged > 0 and ("; %d still waiting when the recording ended, not judged"):format(unjudged) or "")
		.. (EXCUSED[name] and ("; %d nothing can prove yours, left out by the rule"):format(EXCUSED[name]) or "")))
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
