-- Debuff peeks on an aura change, every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-04-debuff-peek-unnamed.md):
--   python -I Tools/offline/run.py Tools/offline/debuffpeekmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/debuffpeekmatrix.lua --base <ref>
-- A debuff gained or lost, told by the game by name (addedAuras /
-- removedAuraInstanceIDs), in a full refresh, or with no update info; the
-- debuff one that counts, on the ignore list, or long; another counting one
-- already on you or not; in a fight or out; on a flight path or not; "Only
-- after combat" (no fight lately); "Keep them up until the debuff is gone".
-- Each cell: whether a debuff peek started and whether the hold is on.
-- The rule: out of a fight and off a flight path a new debuff that counts
-- brings the debuffs up however the game tells it (Hunter's Mark on a druid
-- never came up, 2026-12-03); an ignored or long one doesn't; in a fight any
-- new one does (what it is is secret there); losing one never does.

local client = arg and arg[1] or "forever"
local now = 1000
local fighting = false
local auras, order = {}, {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122 142 143
	GetTime = function() return now end
	InCombatLockdown = function() return fighting end
	UnitAffectingCombat = function() return fighting end
	UnitOnTaxi = function() return false end
	C_UnitAuras = C_UnitAuras or {}
	C_UnitAuras.GetAuraDataByAuraInstanceID = function(_, id) return auras[id] end
	C_UnitAuras.GetAuraDataByIndex = function(_, i, filter)
		if filter == "HARMFUL" then return auras[order[i] or -1] end
	end
	C_UnitAuras.GetAuraSlots = function(_, filter)
		if filter ~= "HARMFUL" then return nil end
		local slots = { nil }
		for i = 1, #order do slots[i + 1] = i end
		return unpack(slots, 1, #order + 1)
	end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, Install)
local db = ns.db
db.handleFrames, db.handleBuffs, db.showInBuffs, db.debuffPeek = true, true, true, true
db.buffPeekIgnore, db.buffPeekIgnoreLong, db.buffPeekLongMinutes = "1953", true, 30
local OnTaxi = ns.OnTaxi

local nextID = 1
local function Debuff(kind)
	local aura = { name = "Hunter's Mark", spellId = 14325, isHarmful = true, isHelpful = false, duration = 120,
		expirationTime = now + 120, applications = 0, dispelName = "Magic", icon = 132212, auraInstanceID = nextID }
	if kind == "ignored" then aura.spellId, aura.name = 1953, "Ignored Debuff" end
	if kind == "long" then aura.duration, aura.expirationTime, aura.name = 3600, now + 3600, "Long Debuff" end
	nextID = nextID + 1
	return aura
end
local function Add(aura)
	auras[aura.auraInstanceID] = aura
	order[#order + 1] = aura.auraInstanceID
end
local function Remove(aura)
	auras[aura.auraInstanceID] = nil
	for i, id in ipairs(order) do
		if id == aura.auraInstanceID then table.remove(order, i) break end
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "debuffpeek-change",
	fixed = { client = client },
	dims = {
		{ "how", { "named", "full", "noinfo" } },
		{ "kind", { "counting", "ignored", "long" } },
		{ "other", { "none", "counting" } },
		{ "change", { "gain", "loss" } },
		{ "fight", { "out", "in" } },
		{ "taxi", { "off", "on" } },
		{ "after", { "off", "on" } },
		{ "gone", { "on", "off" } },
	},
	cell = function(c)
		-- (Fresh: no debuffs, no peek, no hold, long past any fight.)
		wipe(auras); wipe(order)
		now = now + 1000
		fighting = false
		ns.OnTaxi = function() return false end
		db.debuffPeekAfterCombat, db.debuffPeekUntilGone = c.after == "on", c.gone == "on"
		db.debuffPeekTime = 3
		ns.debuffPeekUntil = 0
		ns.debuffHoldTestHas = nil
		local aura = Debuff(c.kind)
		if c.other == "counting" then Add(Debuff("counting")) end
		if c.change == "loss" then Add(aura) end
		-- (The count noted, nothing named: no peek.)
		wow.Fire("UNIT_AURA", "player", { isFullUpdate = false })
		ns.debuffPeekUntil = 0
		ns.RecheckDebuffHold()
		if ns.DebuffHeld() then return "error: held before the change" end
		now = now + 5
		-- (The change.)
		fighting = c.fight == "in"
		ns.OnTaxi = function() return c.taxi == "on" end
		local info
		if c.change == "gain" then
			Add(aura)
			info = c.how == "named" and { addedAuras = { aura } } or c.how == "full" and { isFullUpdate = true } or nil
		else
			Remove(aura)
			info = c.how == "named" and { removedAuraInstanceIDs = { aura.auraInstanceID } }
				or c.how == "full" and { isFullUpdate = true } or nil
		end
		wow.Fire("UNIT_AURA", "player", info)
		local out = ("peek=%s held=%s"):format(ns.debuffPeekUntil > now and "yes" or "no", ns.DebuffHeld() and "yes" or "no")
		fighting = false
		ns.OnTaxi = OnTaxi
		return out
	end,
	pins = {
		-- (Nothing brings them up but a new debuff, below.)
		{ "", "peek=no held=no" },
		-- (Out of a fight, off a flight path, any time: a new counting one,
		-- however the game tells it. Held with "until gone".)
		{ "change=gain fight=out taxi=off after=off kind=counting gone=on", "peek=yes held=yes" },
		{ "change=gain fight=out taxi=off after=off kind=counting gone=off", "peek=yes held=no" },
		-- (Told without a name, an ignored or long one beside one that counts:
		-- only the count going up is known, so up too. The user's call,
		-- 2026-12-04: "Bring them up" (scanning on every aura change to tell
		-- them apart would cost every buff tick).)
		{ "change=gain fight=out taxi=off after=off kind=ignored other=counting how=full gone=on", "peek=yes held=yes" },
		{ "change=gain fight=out taxi=off after=off kind=ignored other=counting how=noinfo gone=on", "peek=yes held=yes" },
		{ "change=gain fight=out taxi=off after=off kind=long other=counting how=full gone=on", "peek=yes held=yes" },
		{ "change=gain fight=out taxi=off after=off kind=long other=counting how=noinfo gone=on", "peek=yes held=yes" },
		{ "change=gain fight=out taxi=off after=off kind=ignored other=counting how=full gone=off", "peek=yes held=no" },
		{ "change=gain fight=out taxi=off after=off kind=ignored other=counting how=noinfo gone=off", "peek=yes held=no" },
		{ "change=gain fight=out taxi=off after=off kind=long other=counting how=full gone=off", "peek=yes held=no" },
		{ "change=gain fight=out taxi=off after=off kind=long other=counting how=noinfo gone=off", "peek=yes held=no" },
		-- (In a fight: any new one, ignore list and all (secret there), off a
		-- flight path, not with "Only after combat".)
		{ "change=gain fight=in taxi=off after=off gone=on", "peek=yes held=yes" },
		{ "change=gain fight=in taxi=off after=off gone=off", "peek=yes held=no" },
	},
})
