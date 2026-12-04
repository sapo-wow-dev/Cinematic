-- Debuff peeks offline: Hunter's Mark-shaped aura changes on the player fed to
-- the real UNIT_AURA watcher (Frames.lua), each saying whether a debuff peek
-- and its "until gone" hold started. Hunter's Mark on a druid never brought the
-- debuffs up (2026-12-03) while a mob's poison did (run q75f5), and a hunter is
-- hard to come by for an in-game run.
-- python -I Tools/offline/run.py Tools/offline/debuffpeek.lua [forever|retail]
-- Prints what each case did; PASS/FAIL where the answer is known.
local client = arg and arg[1] or "forever"
local now = 1000
local fighting = false
local auras = {} -- instance ID -> aura data (the player's harmful ones)
local order = {} -- index -> instance ID

-- luacheck: push ignore 111 112 113 121 122 142 143
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function()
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
end)
-- luacheck: pop

local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. (detail and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end
local function Report(text)
	print(("     %s: peek %s, held %s"):format(text, tostring(ns.debuffPeekUntil > now), tostring(ns.DebuffHeld())))
end

ns.db.debuffPeek, ns.db.debuffPeekAfterCombat, ns.db.debuffPeekUntilGone = true, false, true
ns.db.handleFrames, ns.db.handleBuffs, ns.db.showInBuffs = true, true, true -- (a fresh install's are off)
print(("setup: page on %s, debuffPeek %s, ignore '%s'"):format(tostring(ns.PageOn("handleBuffs")),
	tostring(ns.db.debuffPeek), tostring(ns.db.buffPeekIgnore)))

local nextID = 1
local function Mark(fields)
	local aura = { name = "Hunter's Mark", spellId = 14325, isHarmful = true, isHelpful = false, duration = 120,
		expirationTime = now + 120, applications = 0, dispelName = "Magic", icon = 132212, sourceUnit = nil }
	for k, v in pairs(fields or {}) do aura[k] = v end
	aura.auraInstanceID = nextID
	nextID = nextID + 1
	return aura
end
local function Reset()
	wipe(auras); wipe(order)
	now = now + 400 -- (past any peek and the Calm Timer)
	fighting = false
	ns.debuffPeekUntil = 0
	ns.RecheckDebuffHold()
	ns.debuffCount, ns.debuffIcons = 0, 0
	wow.Fire("UNIT_AURA", "player", { isFullUpdate = false })
	now = now + 5
end
local function Gain(aura)
	auras[aura.auraInstanceID] = aura
	order[#order + 1] = aura.auraInstanceID
end

-- (PEEKDEBUG=1: the peeks' own lines, /cine debug peeks, printed too.)
ns.auraDebug = os.getenv("PEEKDEBUG") and true or nil
ns.AuraSay = function(t) print("     peeks: " .. t) end
-- 1 A fresh mark, out of a fight (a far hunter: no fight for you).
Reset()
local m = Mark()
Gain(m)
wow.Fire("UNIT_AURA", "player", { addedAuras = { m } })
Report("1 added, out of a fight")
Check(ns.debuffPeekUntil > now and ns.DebuffHeld(), "1 a fresh Hunter's Mark out of a fight peeks and holds")

-- 2 The same, no caster known (sourceUnit nil: out of range).
Reset()
m = Mark({ sourceUnit = nil, sourceGUID = nil })
Gain(m)
wow.Fire("UNIT_AURA", "player", { addedAuras = { m } })
Report("2 added, no caster")
Check(ns.debuffPeekUntil > now and ns.DebuffHeld(), "2 no caster known: peeks and holds")

-- 3 Recast on you: the game updates it, time back to full.
Reset()
m = Mark()
Gain(m)
ns.debuffCount = 1
now = now + 30
m.expirationTime = now + 120
wow.Fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { m.auraInstanceID } })
Report("3 recast (update, full time)")
Check(ns.debuffPeekUntil > now, "3 a recast mark peeks")

-- 4 Already on you, the game sends it as an update only (time running).
Reset()
m = Mark()
Gain(m)
now = now + 1
wow.Fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { m.auraInstanceID } })
Report("4 first seen as an update, 1 s in")
print("     (4: the debuff count went 0 -> 1 with only an update: " .. tostring(ns.debuffCount) .. ")")
Check(ns.debuffPeekUntil > now, "4 a new mark sent as an update only still peeks")

-- 5 In a fight: details secret-like (nil lists), count goes up.
Reset()
fighting = true
m = Mark()
Gain(m)
wow.Fire("UNIT_AURA", "player", { addedAuras = { m } })
Report("5 added, in a fight")
Check(ns.debuffPeekUntil > now and ns.DebuffHeld(), "5 in a fight: peeks and holds")
fighting = false

-- 6 Out of a fight, a full refresh brings it (isFullUpdate).
Reset()
m = Mark()
Gain(m)
wow.Fire("UNIT_AURA", "player", { isFullUpdate = true })
Report("6 full update with the mark new")
Check(ns.debuffPeekUntil > now, "6 a mark arriving in a full update peeks")

-- 7 No updateInfo at all.
Reset()
m = Mark()
Gain(m)
wow.Fire("UNIT_AURA", "player")
Report("7 no updateInfo")
Check(ns.debuffPeekUntil > now, "7 a mark with no update info peeks")

-- 8 The other way round: an ignored debuff (its ID on the list) arriving the
-- same unnamed way still brings nothing up.
Reset()
m = Mark({ spellId = 1953, name = "Ignored Test Debuff" })
Gain(m)
wow.Fire("UNIT_AURA", "player", { isFullUpdate = true })
Report("8 ignored one in a full update")
Check(ns.debuffPeekUntil <= now and not ns.DebuffHeld(), "8 an ignored debuff, unnamed: no peek")

-- 9 A debuff going away (count down) brings nothing up.
Reset()
m = Mark()
Gain(m)
ns.debuffCount = 2
wow.Fire("UNIT_AURA", "player", { isFullUpdate = true })
Report("9 count down in a full update")
Check(ns.debuffPeekUntil <= now, "9 fewer debuffs: no peek")

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
for _, w in ipairs(wow.warnings) do if w:find("UNIT_AURA") then print("warning: " .. w) break end end
