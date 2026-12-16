-- BG rules test, offline (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/bgrules.lua < /dev/null
-- /cine debug bgrules (Dev/BgRulesTest.lua) on a stand-in game where the
-- PvPMatch restriction (forced by its CVar, or a real battleground) makes
-- every aura read secret, as the Emote Vision log showed in a real one.
-- Run 1, the open world: steps 1 and 2 run, the forced PvPMatch lines say
-- ShouldAurasBeSecret changed, the CVar is put back, step 4 SKIPs saying why.
-- Run 2, inside a battleground: step 4 records the matrix on arrival and at
-- the match state change, and the secret UNIT_AURA payload.
-- luacheck: push ignore 111 112 113 121 122 212 431
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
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
local function Line(name, log, pattern)
	local line = Has(log, pattern)
	Check(name, line ~= nil, line or ("no line like: " .. pattern))
end

local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	issecretvalue = function(value) return value == SECRET end
	InCombatLockdown = function() return false end
	debugprofilestop = function() return os.clock() * 1000 end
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
ns.IsCineModeOn = function() return true end
Cinematic_ToggleCineMode = function() end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
Screenshot = function() end

-- The stand-in game.
local cvars = { addonPvPMatchRestrictionsForced = "0", addonEncounterRestrictionsForced = "0",
	addonChallengeModeRestrictionsForced = "0", addonMapRestrictionsForced = "0", addonCombatRestrictionsForced = "0" }
local inBG = false
local function PvP() return inBG or cvars.addonPvPMatchRestrictionsForced == "1" end
C_CVar = { GetCVar = function(name) return cvars[name] end, SetCVar = function(name, value) cvars[name] = value return true end }
GetCVar, SetCVar = C_CVar.GetCVar, C_CVar.SetCVar
Enum = Enum or {}
Enum.AddOnRestrictionType = { Combat = 0, Encounter = 1, ChallengeMode = 2, PvPMatch = 3, Map = 4, Chat = 5 }
C_RestrictedActions = { IsAddOnRestrictionActive = function(kind)
	if kind == 3 then return PvP() end
	if kind == 4 then return cvars.addonMapRestrictionsForced == "1" end
	return false
end }
C_Secrets = {
	ShouldAurasBeSecret = function() return PvP() end,
	ShouldCooldownsBeSecret = function() return false end,
	-- (As the real ones: a missing or wrong argument is an error.)
	ShouldUnitIdentityBeSecret = function(unit)
		if type(unit) ~= "string" then error("bad argument: unit") end
		return unit ~= "player" and (PvP() or cvars.addonMapRestrictionsForced == "1")
	end,
	ShouldUnitAuraIndexBeSecret = function(unit, index)
		if type(unit) ~= "string" then error("bad argument: unit") end
		return PvP()
	end,
	GetPowerTypeSecrecy = function(kind) if type(kind) ~= "number" then error("bad argument: kind") end return 0 end,
}
UnitExists = function(unit) return unit == "player" or unit == "target" end
C_PvP = { GetActiveMatchState = function() return inBG and 2 or 0 end }
IsInInstance = function() return inBG, inBG and "pvp" or "none" end
C_UnitAuras = {
	GetAuraDataByIndex = function() if PvP() then error("Auras cannot be accessed when secret while tainted") end return { name = "Buff", spellId = 5 } end,
	GetAuraSlots = function() return nil end,
	GetUnitAuraInstanceIDs = function() return PvP() and SECRET or { 1 } end,
}
UnitAura = function() return PvP() and SECRET or "Buff" end

local function Run(args)
	ns.HandleSlash("debug bgrules" .. (args or ""))
	Advance(8)
	return CinematicDB.bgRulesTestLog
end

-- Run 1: the open world, steps 1, 2 and 4.
local log = Run(" 1 2 4")
Line("1: the matrix has answers", log, "C_Secrets now: %d+ answers")
Line("1: plain world says auras are not secret", log, "ShouldAurasBeSecret=false")
Line("2: PvPMatch forced changed the aura answer", log, "PvPMatch forced: %d+ changed from the plain world: .*ShouldAurasBeSecret=true %(was false%)")
Line("2: PvPMatch forced changed the identity of others", log, "ShouldUnitIdentityBeSecret%[target%]=true %(was false%)")
Line("2: Map forced changed identity but not auras", log, "Map forced: %d+ changed .*ShouldUnitIdentityBeSecret%[target%]=true")
Check("2: Map forced left auras alone", Has(log, "Map forced: .*ShouldAurasBeSecret") == nil)
Line("2: the player's aura read errors while forced", log, "PvPMatch forced, aura reads: GetAuraDataByIndex: ERR")
Line("2: a function needing an argument is asked with one", log, "GetPowerTypeSecrecy%[1%]=0")
Check("2: every CVar put back", cvars.addonPvPMatchRestrictionsForced == "0" and cvars.addonMapRestrictionsForced == "0"
	and cvars.addonCombatRestrictionsForced == "0")
Line("4: skipped with what was checked", log, "IsInInstance says false, kind none: not a battleground or arena")

-- Run 2: inside a battleground, step 4: the match state changes mid-watch.
inBG = true
cvars.addonPvPMatchRestrictionsForced = "0"
ns.HandleSlash("debug bgrules 4")
Advance(3)
wow.Fire("PVP_MATCH_STATE_CHANGED")
Advance(2)
wow.Fire("UNIT_AURA", "player", { isFullUpdate = SECRET, addedAuras = SECRET, updatedAuraInstanceIDs = SECRET })
Advance(2)
wow.Fire("PVP_MATCH_COMPLETE")
Advance(5)
log = CinematicDB.bgRulesTestLog
Line("4: the matrix on arrival", log, "C_Secrets on arrival: %d+ answers")
Line("4: ShouldAurasBeSecret true inside", log, "ShouldAurasBeSecret=true")
Line("4: the match state change took its own matrix", log, "C_Secrets PVP_MATCH_STATE_CHANGED: 0 changed")
Line("4: the secret payload recorded", log, "UNIT_AURA #1: isFullUpdate secret, added secret, updated secret")
Line("4: ended on the match ending", log, "verdict PASS inbg")
inBG = false

-- luacheck: pop
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
