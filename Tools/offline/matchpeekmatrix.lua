-- Buff and debuff peeks where auras are hidden from addons with no fight (a
-- battleground's match: engine rule forever.pvpmatch.auras-secret). Fix card
-- Tools/audits/2026-12-28-match-aura-peeks.md; the audit kit's matrix:
--   python -I Tools/offline/run.py Tools/offline/matchpeekmatrix.lua [forever|retail] < /dev/null
-- Each cell: what one aura change does: a debuff peek (and its hold), a buff
-- peek ("new": just the new one; "all": the whole bar). auras: plain, or
-- hidden. fight: in one or not. what: a buff or a debuff. change: gained, lost,
-- or updated with none more. onlyNew: Just the new one. after: Only after
-- combat (both kinds; the last fight long over). fly: on a flight path.
-- (The game's own display for a fight's new buffs, UI/FightBuffs.lua, is off
-- here: the places in the row tell, as where a client lacks it.)
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local now, fighting, hidden = 1000, false, false
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
local buffs, debuffs, byID, timers = {}, {}, {}, {}
local function List(filter) return filter == "HARMFUL" and debuffs or buffs end
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function()
	GetTime = function() return now end
	InCombatLockdown = function() return fighting end
	UnitAffectingCombat = function() return fighting end
	UnitOnTaxi = function() return false end
	issecretvalue = function(v) return v == SECRET end
	C_Secrets = { ShouldAurasBeSecret = function() return hidden or fighting end,
		ShouldSpellCooldownBeSecret = function() return false end }
	local function Guard() if hidden or fighting then error("Auras cannot be accessed when secret while tainted") end end
	C_UnitAuras = { GetAuraDataByAuraInstanceID = function(_, id) Guard() return byID[id] end,
		GetAuraDataByIndex = function(_, i, filter) Guard() return List(filter)[i] end,
		GetAuraSlots = function(_, filter)
			Guard()
			local slots = {}
			for i = 1, #List(filter) do slots[i + 1] = i end
			return unpack(slots, 1, #List(filter) + 1)
		end }
end)
rawset(C_Timer, "After", function(_, fn) timers[#timers + 1] = fn end)
ns.TimedAfter = function(_, _, fn) timers[#timers + 1] = fn end
local function RunTimers()
	local due = timers
	timers = {}
	for _, fn in ipairs(due) do pcall(fn) end
end
local db = ns.db
db.handleFrames, db.handleBuffs, db.showInBuffs, db.debuffPeek, db.buffPeek = true, true, true, true, true
db.debuffPeekUntilGone, db.buffPeekIgnoreSelf, db.buffPeekNotSkyriding = true, false, false
db.buffPeekTime, db.debuffPeekTime = 3, 3
ns.FightBuffChange, ns.wasOnTaxi = nil, nil
rawset(_G, "DebuffFrame", { auraInfo = debuffs })
-- (The buff row: a button a buff, its picture hidden with the auras, its place plain.)
ns.ForEachBuffIcon = function(fn, extra)
	for i, aura in ipairs(buffs) do
		local dark = hidden or fighting
		fn({ IsShown = function() return true end, buttonInfo = { auraType = "Buff", index = i,
			icon = dark and SECRET or aura.icon, expirationTime = dark and SECRET or aura.expirationTime,
			duration = dark and SECRET or aura.duration } }, extra)
	end
end
ns.BuffIconOf = function(button) return button.buttonInfo.icon end

local nextID = 1
local function Aura(harmful)
	nextID = nextID + 1
	local aura = { name = "Aura" .. nextID, spellId = 90000 + nextID, isHarmful = harmful, isHelpful = not harmful,
		duration = 60, expirationTime = now + 60, applications = 0, icon = 1000 + nextID, auraInstanceID = nextID,
		sourceUnit = "player" }
	byID[nextID] = aura
	return aura
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "matchpeek-change",
	fixed = { client = client },
	dims = {
		{ "auras", { "plain", "hidden" } },
		{ "fight", { "out", "in" } },
		{ "what", { "buff", "debuff" } },
		{ "change", { "gain", "loss", "update" } },
		{ "onlyNew", { "on", "off" } },
		{ "after", { "off", "on" } },
		{ "fly", { "no", "yes" } },
	},
	cell = function(c)
		now = now + 1000
		fighting, hidden = false, false
		wipe(buffs) wipe(debuffs) wipe(byID)
		ns.OnTaxi = function() return false end
		db.buffPeekOnlyNew = c.onlyNew == "on"
		db.buffPeekAfterCombat, db.debuffPeekAfterCombat = c.after == "on", c.after == "on"
		buffs[1] = Aura(false)
		local list = c.what == "buff" and buffs or debuffs
		local aura = Aura(c.what == "debuff")
		if c.change ~= "gain" then list[#list + 1] = aura end
		-- (As things stood, noted with nothing said; the last peek over.)
		wow.Fire("UNIT_AURA", "player", { isFullUpdate = false })
		RunTimers()
		hidden, fighting = c.auras == "hidden", c.fight == "in"
		wow.Fire("UNIT_AURA", "player", { isFullUpdate = (hidden or fighting) and SECRET or false })
		RunTimers()
		now = now + 100
		ns.debuffPeekUntil, ns.buffPeekStartedAt = 0, nil
		debuffs.n = nil
		ns.debuffHoldTestHas = false
		ns.RecheckDebuffHold()
		ns.debuffHoldTestHas = nil
		-- (The change.)
		ns.OnTaxi = function() return c.fly == "yes" end
		local info = { isFullUpdate = false }
		if c.change == "gain" then
			list[#list + 1] = aura
			info.addedAuras = { aura }
		elseif c.change == "loss" then
			table.remove(list)
			byID[aura.auraInstanceID] = nil
			info.removedAuraInstanceIDs = { aura.auraInstanceID }
		else
			info.updatedAuraInstanceIDs = { aura.auraInstanceID }
			aura.expirationTime = now + 30 -- (time left moved, not a refresh)
			aura.applications = 0
		end
		if hidden or fighting then
			for key in pairs({ addedAuras = 1, removedAuraInstanceIDs = 1, updatedAuraInstanceIDs = 1 }) do
				if info[key] then info[key] = SECRET end
			end
			info.isFullUpdate = SECRET
		end
		wow.Fire("UNIT_AURA", "player", info)
		RunTimers()
		local buff = ns.buffPeekStartedAt == now and ((ns.newBuffUnknown or not db.buffPeekOnlyNew) and "all" or "new") or "no"
		local out = ("debuff=%s held=%s buff=%s"):format(ns.debuffPeekUntil > now and "yes" or "no",
			ns.DebuffHeld() and "yes" or "no", buff)
		fighting, hidden = false, false
		return out
	end,
	-- (A new one that counts brings its own kind up, however the game tells it;
	-- one lost or only updated brings nothing.)
	expect = function(c)
		local none = "debuff=no held=no buff=no"
		-- (On a flight, or with Only after combat and none lately: nothing.)
		if c.change ~= "gain" or c.fly == "yes" or c.after == "on" then return none end
		if c.what == "debuff" then return "debuff=yes held=yes buff=no" end
		if c.onlyNew == "on" then return "debuff=no held=no buff=new" end
		-- (Just the new one unticked: all, but never over a fight.)
		return c.fight == "in" and none or "debuff=no held=no buff=all"
	end,
})
-- luacheck: pop
