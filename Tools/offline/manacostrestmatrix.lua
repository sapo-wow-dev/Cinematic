-- Mana text's cost of the cast going on (Style/PersonalManaCost.lua) at rest
-- (the rest sleep, 2026-12-03), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/manacostrestmatrix.lua [forever|retail] < /dev/null
-- Each run in its own process: "old" (ns.perfOld.manaCostWindow: your
-- mana's changes heard all the time) and "new" (heard from a cast's key
-- press, UNIT_SPELLCAST_SENT, or start till 2 s after its last event). The
-- cost each Update hands Mana text (ns.UpdateManaAfter) must read the same
-- in both after: a cast that pays at its end; one whose cost comes after
-- the key press but before its start (heard as paid: the "changes" list);
-- one whose cost comes after its start; regen ticks between casts. Then
-- 20 s of regen ticks with no cast: the new hears none. PASS or FAIL.
local client = arg and arg[1] or "forever"
local which = arg and arg[2]
local clock = dofile("Tools/offline/restclock.lua")

if which ~= "old" and which ~= "new" then
	local oldRuns, newRuns = clock.Compare("Tools/offline/manacostrestmatrix.lua", client)
	clock.RestCheck("rest mana reads", oldRuns, newRuns, 0, 10)
	clock.Done()
	return
end

local mana, reads = 1000, 0
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(stand)
	clock.Install()
	UnitPower = function()
		-- (The cost watcher's own reads: retail's mana bar, PersonalMana.lua, reads it on each tick too.)
		if debug.getinfo(2, "S").source:find("PersonalManaCost", 1, true) then reads = reads + 1 end
		return mana
	end
	UnitPowerType = function() return 0 end
	local function Fallback() return stand.Stub end
	Enum = setmetatable({ PowerType = setmetatable({ Mana = 0 }, { __index = Fallback }) }, { __index = Fallback })
	UnitCastingInfo = function() return nil end
	C_Spell = setmetatable({
		GetSpellPowerCost = function() return { { type = 0, cost = 50 } } end,
		GetSpellName = function(id) return "Spell " .. id end,
	}, { __index = function() return stand.Stub end })
end)
-- luacheck: pop
if which == "old" then ns.perfOld = { manaCostWindow = true } end
clock.Watch(wow, { "Style/PersonalManaCost.lua" })
local shown = "none"
ns.UpdateManaAfter = function(cost) shown = cost and tostring(cost) or "none" end
-- (Mana text on, as manacosttrace.lua sets it.)
ns.db.manaAfterCast, ns.db.personalResources, ns.db.prdKeepUp = true, true, true
ns.db.handleFrames, ns.db.showInPrd, ns.db.showInUnits = true, true, true
ns.BumpSettings()
clock.Check("Mana text's events heard", ns.ManaCostHearing())
wow.Fire("PLAYER_ENTERING_WORLD")
clock.Advance(3)

local function Tick(to)
	mana = to
	wow.Fire("UNIT_POWER_FREQUENT", "player", "MANA")
end
local guid = 0
local function Cast(spell, how)
	guid = guid + 1
	local id = "Cast-" .. guid
	wow.Fire("UNIT_SPELLCAST_SENT", "player", "", id, spell)
	clock.Advance(0.05)
	if how == "before start" then Tick(mana - 50) clock.Advance(0.05) end
	wow.Fire("UNIT_SPELLCAST_START", "player", id, spell)
	clock.Obs(spell .. " " .. how .. ": at its start", shown)
	if how == "after start" then
		clock.Advance(0.1)
		Tick(mana - 50)
		clock.Obs(spell .. " " .. how .. ": its cost taken", shown)
	end
	clock.Advance(1.5)
	wow.Fire("UNIT_SPELLCAST_STOP", "player", id, spell)
	wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", id, spell)
	-- (Its cost taken as it ends: the drop just after its last events.)
	if how == "at its end" then Tick(mana - 50) end
	clock.Obs(spell .. " " .. how .. ": done", shown)
end

-- Regen ticks first, then each kind of cast, with ticks and rests between.
for _ = 1, 3 do clock.Advance(2) Tick(mana + 10) end
Cast(101, "at its end")
clock.Advance(0.5)
Tick(mana + 10)
clock.Advance(4)
Cast(102, "before start")
clock.Advance(4)
Cast(102, "before start") -- (learned: paid at its start from now)
clock.Advance(4)
Cast(103, "after start")
clock.Advance(4)
Cast(104, "at its end")
clock.Obs("spells learned paying at their start", (function()
	local list = {}
	for name in pairs(ns.chardb.manaAtStart or {}) do list[#list + 1] = name end
	table.sort(list)
	return table.concat(list, ",")
end)())

-- Regen ticks with no cast.
clock.Advance(3)
reads = 0
for _ = 1, 10 do
	clock.Advance(2)
	Tick(mana + 10)
end
print(("RUNS rest mana reads %d"):format(reads))
clock.Done()
