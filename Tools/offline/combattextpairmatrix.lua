-- Combat Text Style: a hit's combat log line, paired (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix cards Tools/audits/2026-12-01-combat-text-late-line.md
-- and Tools/audits/2026-12-01-combat-text-swing-line.md):
--   python -I Tools/offline/run.py Tools/offline/combattextpairmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/combattextpairmatrix.lua forever --base <ref>
-- Solo, the Combat Log on My actions (every line one grey: no kinds). Your
-- hit comes with a line; a stranger's with none. Hits and lines driven as the
-- game sends them (the plate's UNIT_COMBAT, COMBAT_LOG_MESSAGE), frames run
-- (the holder's per-frame loop too) unless a cell has a long frame (a hitch:
-- time jumps with no frame between). Each cell: how many hits were drawn as
-- yours and how many left out, once everything has settled.
-- The rule (the user, 2026-12-01): only ever your own damage and heals; and
-- none of yours left out if it can be helped.
-- Timings from the game (2026-12-01 trace, Forever druid): a swing's line came
-- 0-0.07 s before its hit, sometimes 0.4-0.5 s; a spell's in the same instant;
-- lines also came late in a burst after a long frame (42826.788: 1.26 s).
local client = arg and arg[1] or "forever"
local now = 1000
local mobOnYou = false -- (the mob targets you: a damage shield of yours answers its swing)
local fighting = false -- (InCombatLockdown)
local petOut = false -- (an imp out)
local myClass = "SOMEONE"
local myAuras = {} -- (your buffs: { name, sourceUnit })
local timers = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stub)
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	issecretvalue = function() return false end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
	C_CombatLog = { AreFilteredEventsEnabled = function() return true end, SetFilteredEventsEnabled = function() end }
	UnitClass = function() return myClass, myClass end -- (SOMEONE: a class not in off.CLASS, every school its)
	-- (WoW's bit library, for a real class's schools (small masks).)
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
		[2947] = "Fire Shield", [1292573] = "Wound", [12294] = "Mortal Strike", [1822] = "Rake",
		[3110] = "Firebolt", [5019] = "Shoot" }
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
-- A long frame: time jumps, nothing runs between.
local function Hitch(seconds) now = now + seconds end
Frames(5) -- (what login left waiting)

local function Line() wow.Fire("COMBAT_LOG_MESSAGE", "|Ky1|k", 0.7, 0.7, 0.7, 0) end
-- (One line before the cells: on retail hits count as no-log till a first line comes.)
Line()
Frames(2)
local function Swing() Send("UNIT_COMBAT", "nameplate1", "WOUND", "", 120, 1) end
local function Spell() Send("UNIT_COMBAT", "nameplate1", "WOUND", "", 120, 64) end
-- (Thorns: Nature on the mob, no line under My actions; the mob's swing on you.)
local function Thorns() Send("UNIT_COMBAT", "nameplate1", "WOUND", "", 9, 8) end
local function OnYou() Send("UNIT_COMBAT", "player", "WOUND", "", 50, 1) end
local function PlayerSwing() wow.Fire("PLAYER_SWING", 1, 0) end
local function RangedSwing() wow.Fire("PLAYER_SWING", 1.3, 2) end
local function PetCast(spell) Send("UNIT_SPELLCAST_SUCCEEDED", "pet", "pet-" .. spell, spell) end
local function Fire() Send("UNIT_COMBAT", "nameplate1", "WOUND", "", 30, 4) end
local function Shadow() Send("UNIT_COMBAT", "nameplate1", "WOUND", "", 20, 32) end
local function Cast(spell) Send("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-" .. spell, spell) end
local function Miss(action) Send("UNIT_COMBAT", "nameplate1", action, "", 0, 1) end

-- (The Combat Log's My actions, as the user's saved file has it 2026-12-01:
-- your lines of these events, no DAMAGE_SHIELD.)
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
local L = ns.CombatTextLines
local whose = ns.combatTextWhose

-- Each sequence: your hits (with their line) and strangers' (none), timed.
local SEQ = {
	-- A spell of yours: its line in the same instant.
	spellInstant = function() Spell() Line() end,
	-- A swing of yours: its line just before, or 0.45 s before.
	swingInstant = function() Line() Frames(0.04) Swing() end,
	swingLead = function() Line() Frames(0.45) Swing() end,
	-- A stranger's swing and a stranger's spell: no line.
	strangerSwing = function() Swing() end,
	strangerSpell = function() Spell() end,
	-- Your spell, its line late after a long frame (fix 4).
	spellLateHitch = function() Spell() Hitch(0.5) Line() end,
	-- Three spells of yours, then their three lines in a burst, no frame loop
	-- run between (fix 4: 42825.5-42826.7 then 42826.788, 2026-12-01: hits up
	-- to 1.26 s old were still waiting when the lines came, so the loop hadn't
	-- let them go).
	burstAfterHitch = function()
		Spell() Hitch(0.1) Spell() Hitch(0.1) Spell()
		Hitch(1) Line() Line() Line()
	end,
	-- Your spell's line late with frames running: the loop has let it go by then.
	spellLateFrames = function() Spell() Frames(0.5) Line() end,
	-- A stranger's spell, a long frame, then your spell with its line: yours
	-- takes the line, never the stranger's.
	strangerThenYoursHitch = function() Spell() Hitch(0.5) Spell() Line() end,
	-- A line no hit of yours took (a kill's, a hit on a mob with no plate),
	-- then your swing with its own line, then a stranger's swing (fix 5: the
	-- leftover line must not go to the stranger).
	staleThenSwingThenStranger = function()
		Line() Frames(0.9) Line() Frames(0.02) Swing() Frames(0.28) Swing()
	end,
	-- Two swings of yours, each line just before its hit.
	twoSwings = function() Line() Frames(0.04) Swing() Frames(0.6) Line() Frames(0.04) Swing() end,
	-- Your swing whose line came 0.45 s early, a second line of yours (a spell
	-- with its hit) between.
	swingLeadSpellBetween = function() Line() Frames(0.2) Spell() Line() Frames(0.25) Swing() end,
	-- Your Thorns (fix: thorns): no line; the mob's swing on you 0.3 s after.
	thorns = function() mobOnYou = true Thorns() Frames(0.3) OnYou() end,
	-- The same with no hit on you, or the mob not targeting you: not yours.
	thornsNoHitOnYou = function() mobOnYou = true Thorns() end,
	thornsMobNotOnYou = function() mobOnYou = false Thorns() Frames(0.3) OnYou() end,
	-- run q6dce 5.520-6.092: Thorns, 0.13 s later a tick with its line and a
	-- swing's line in one frame (line, PLAYER_SWING, line), the hit on you,
	-- then the swing on the plate. All three yours.
	thornsTickSwingFrame = function()
		mobOnYou = true
		Thorns() Frames(0.12)
		Spell() Line() PlayerSwing() Line()
		Frames(0.2) OnYou() Frames(0.24) Swing()
	end,
	-- PLAYER_SWING before its line, the swing 0.8 s later; and after it.
	swingMarkFirst = function() PlayerSwing() Line() Frames(0.8) Swing() end,
	swingMarkAfter = function() Line() PlayerSwing() Frames(0.5) Swing() end,
	-- Your swing's line (PLAYER_SWING), a stranger's spell 0.05 s on, then
	-- your swing: the swing's line is the swing's, not the spell's.
	strangerSpellOnSwingLine = function() PlayerSwing() Line() Frames(0.04) Spell() Frames(0.6) Swing() end,
	-- run q0add 9.779: Thorns and a physical hit of yours (its line) in one
	-- instant, the hit on you 0.4 s on: both yours (the physical one is
	-- claimed a frame later and must still get its line).
	thornsInPhysicalInstant = function() mobOnYou = true Thorns() Line() Swing() Frames(0.4) OnYou() end,
	-- run q0add 15.738: the line first, then Thorns, then the physical hit, one instant.
	thornsAfterLineInInstant = function() mobOnYou = true Line() Thorns() Swing() Frames(0.4) OnYou() end,
	-- run q0add 13.021-14.469: a swing landing 1.05 s after its PLAYER_SWING,
	-- the next swing's PLAYER_SWING between: both yours.
	-- run q02f0 11.110: the hit on you +0.55 s after its Thorns.
	thornsSlowHitOnYou = function() mobOnYou = true Thorns() Frames(0.55) OnYou() end,
	-- run q02f0 16.971: a proc's cast (Wound) and its MISS, your PLAYER_SWING
	-- and its line in the same frame, the swing landing 0.43 s later: the
	-- proc's miss is yours by its cast (no line), the swing takes its line.
	procMissThenSwing = function() Cast(1292573) PlayerSwing() Line() Miss("MISS") Frames(0.43) Swing() end,
	-- A stranger's dodge in a frame with no cast or PLAYER_SWING of yours: not yours.
	strangerMissNoCast = function() Miss("PARRY") end,
	-- An ability of yours dodged, its line in its frame, no PLAYER_SWING: the ability's (as before).
	abilityDodged = function() Cast(12294) Line() Miss("DODGE") end,
	-- run q408d 20.514: PLAYER_SWING with no line, the swing's DODGE 0.76 s later: yours.
	swingDodgedNoLine = function() PlayerSwing() Frames(0.76) Miss("DODGE") end,
	-- A stranger's swing dodged, no PLAYER_SWING of yours: not yours.
	strangerDodge = function() Miss("DODGE") end,
	-- (Whose Thorns is on you, 2026-12-01: only yours counts. Another druid's
	-- on you (a druid), none on you, and yours recast in the fight.)
	thornsNotYours = function() mobOnYou = true Thorns() Frames(0.3) OnYou() end,
	thornsNoShieldOnYou = function() mobOnYou = true Thorns() Frames(0.3) OnYou() end,
	thornsCastInFight = function()
		fighting = true
		Cast(1075) Send("UNIT_AURA", "player")
		Frames(0.5)
		mobOnYou = true Thorns() Frames(0.3) OnYou()
	end,
	-- run q5436 26.606: PLAYER_SWING, your Rake cast, one line and Rake's hit in
	-- one instant (the swing missed: no line), the swing's MISS on the plate
	-- 1 s later: both yours.
	abilityInSwingFrame = function() PlayerSwing() Cast(1822) Line() Swing() Frames(1) Miss("MISS") end,
	-- run q7217 619.374 (a warlock): the imp's Firebolt cast finishing, your
	-- Corruption tick with its line in that instant, the Firebolt landing
	-- 0.4 s later (no line: My actions sends none for your pet). The tick is
	-- yours, the Firebolt your pet's: both drawn.
	petCastThenYourTick = function() petOut = true PetCast(3110) Shadow() Line() Frames(0.42) Fire() end,
	-- run q7217 613.781: your wand's Shoot (a ranged PLAYER_SWING), its hit
	-- and line 0.2 s on; then a stranger's swing on your target: not yours.
	wandThenStrangerSwing = function() RangedSwing() Frames(0.22) Spell() Line() Frames(0.3) Swing() end,
	-- (A warlock's wand, run q7217: Shoot, its hit 0.2 s on with its line.)
	wandShot = function() myClass = "WARLOCK" Cast(5019) Frames(0.2) Spell() Line() end,
	-- q7217 620.806: an off-class hit (Nature, a warlock's not) with no line
	-- 0.12 s before your Shoot: not your wand's.
	strangerBeforeWand = function() myClass = "WARLOCK" Thorns() Frames(0.12) Cast(5019) end,
	-- An Arcane hit after your Shoot with no line (a stranger's): not yours.
	wandNoLine = function() myClass = "WARLOCK" Cast(5019) Frames(0.2) Spell() end,
	slowSwings = function()
		PlayerSwing() Line() Frames(0.96) PlayerSwing() Line() Frames(0.1) Swing() Frames(0.4) Swing()
	end,
}
local ORDER = { "spellInstant", "swingInstant", "swingLead", "strangerSwing", "strangerSpell", "spellLateHitch",
	"burstAfterHitch", "spellLateFrames", "strangerThenYoursHitch", "staleThenSwingThenStranger", "twoSwings",
	"swingLeadSpellBetween", "thorns", "thornsNoHitOnYou", "thornsMobNotOnYou", "thornsTickSwingFrame", "swingMarkFirst",
	"swingMarkAfter", "strangerSpellOnSwingLine", "thornsInPhysicalInstant", "thornsAfterLineInInstant", "slowSwings",
	"thornsSlowHitOnYou", "procMissThenSwing", "strangerMissNoCast", "abilityDodged",
	"swingDodgedNoLine", "strangerDodge", "thornsNotYours", "thornsNoShieldOnYou", "thornsCastInFight",
	"abilityInSwingFrame", "petCastThenYourTick", "wandThenStrangerSwing", "wandShot", "strangerBeforeWand", "wandNoLine" }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "combat-text-pair",
	fixed = { client = client },
	dims = { { "seq", ORDER } },
	cell = function(c)
		ns.db.styleGeneral, ns.db.combatTextStyle, ns.db.combatTextNumbers = true, true, true
		ns.db.combatTextDamageBy = "ours"
		ns.combatTextBlocked = nil
		ns.BumpSettings() -- (settings set by hand: the page's kept "live" answer asks again, as the menu's change would)
		Frames(3) -- (the last cell's held hits and lines gone)
		wipe(L.lines) wipe(L.swingLines) wipe(L.pending) wipe(L.owed)
		mobOnYou, fighting, petOut = false, false, false
		myClass = "SOMEONE"
		ns.CombatTextOff.mask = nil
		-- (Your buffs, read as out of a fight: your own Thorns, unless the cell says.)
		local AURAS = { thornsNotYours = { { name = "Thorns", sourceUnit = "party1" } }, thornsNoShieldOnYou = {},
			thornsCastInFight = {} }
		myAuras = AURAS[c.seq] or { { name = "Thorns", sourceUnit = "player" } }
		Send("UNIT_AURA", "player")
		local mine, others = whose.mine, whose.others
		-- (What was drawn, in order: w a white swing, s anything else.)
		local drawn = {}
		local show = os.getenv("MATRIX_TRACE") == c.seq
		ns.combatTextRecord = function(text)
			if show and not tostring(text):find("^%d") then print("  trace: " .. tostring(text):sub(1, 120)) end
			local r, g, b = tostring(text):match("^DRAWN .- color=([%d%.]+),([%d%.]+),([%d%.]+)")
			if r then drawn[#drawn + 1] = (r == "1.00" and g == "1.00" and b == "1.00") and "w" or "s" end
		end
		ns.CombatTextOff.mask = nil -- (the cell's class: read again)
		SEQ[c.seq]()
		Frames(2)
		fighting = false
		ns.combatTextRecord = nil
		return ("mine=%d out=%d drawn=%s"):format(whose.mine - mine, whose.others - others,
			#drawn > 0 and table.concat(drawn, ",") or "none")
	end,
	pins = {
		-- (What's right: each hit of yours drawn, each stranger's left out.)
		{ "seq=spellInstant", "mine=1 out=0 drawn=s" },
		{ "seq=swingInstant", "mine=1 out=0 drawn=w" },
		{ "seq=swingLead", "mine=1 out=0 drawn=w" },
		{ "seq=strangerSwing", "mine=0 out=1 drawn=none" },
		{ "seq=strangerSpell", "mine=0 out=1 drawn=none" },
		{ "seq=spellLateHitch", "mine=1 out=0 drawn=s" },
		{ "seq=burstAfterHitch", "mine=3 out=0 drawn=s,s,s" },
		-- (Late with frames running: still lost. Finding 3 of the audit, not these fixes.)
		{ "seq=spellLateFrames", "mine=0 out=1 drawn=none" },
		{ "seq=strangerThenYoursHitch", "mine=1 out=1 drawn=s" },
		{ "seq=staleThenSwingThenStranger", "mine=1 out=1 drawn=w" },
		{ "seq=twoSwings", "mine=2 out=0 drawn=w,w" },
		{ "seq=swingLeadSpellBetween", "mine=2 out=0 drawn=s,w" },
		{ "seq=thorns", "mine=1 out=0 drawn=s" },
		{ "seq=thornsNoHitOnYou", "mine=0 out=1 drawn=none" },
		{ "seq=thornsMobNotOnYou", "mine=0 out=1 drawn=none" },
		{ "seq=thornsTickSwingFrame", "mine=3 out=0 drawn=s,s,w" },
		{ "seq=swingMarkFirst", "mine=1 out=0 drawn=w" },
		{ "seq=swingMarkAfter", "mine=1 out=0 drawn=w" },
		{ "seq=strangerSpellOnSwingLine", "mine=1 out=1 drawn=w" },
		{ "seq=thornsInPhysicalInstant", "mine=2 out=0 drawn=w,s" },
		{ "seq=thornsAfterLineInInstant", "mine=2 out=0 drawn=w,s" },
		{ "seq=slowSwings", "mine=2 out=0 drawn=w,w" },
		{ "seq=thornsSlowHitOnYou", "mine=1 out=0 drawn=s" },
		{ "seq=procMissThenSwing", "mine=2 out=0 drawn=s,w" },
		{ "seq=strangerMissNoCast", "mine=0 out=1 drawn=none" },
		{ "seq=abilityDodged", "mine=1 out=0 drawn=s" },
		{ "seq=swingDodgedNoLine", "mine=1 out=0 drawn=w" },
		{ "seq=thornsNotYours", "mine=0 out=1 drawn=none" },
		{ "seq=thornsNoShieldOnYou", "mine=0 out=1 drawn=none" },
		{ "seq=thornsCastInFight", "mine=1 out=0 drawn=s" },
		{ "seq=abilityInSwingFrame", "mine=2 out=0 drawn=s,w" },
		{ "seq=petCastThenYourTick", "mine=1 out=0 drawn=s,s" },
		{ "seq=wandThenStrangerSwing", "mine=1 out=1 drawn=s" },
		{ "seq=wandShot", "mine=1 out=0 drawn=s" },
		{ "seq=strangerBeforeWand", "mine=0 out=1 drawn=none" },
		{ "seq=wandNoLine", "mine=0 out=1 drawn=none" },
		{ "seq=strangerDodge", "mine=0 out=1 drawn=none" },
	},
})
