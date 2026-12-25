-- Combat Text's "Your damage", gone 2026-12-25 (Migrations.lua's combatTextDamageV1): every number looks the same after
-- the update as before it. Every mix of a look set or not on Damage, Swings, Spells and abilities, Fire, Your pet and a
-- crit, for each setting, for every hit the game can send (each text with the hit it crits or misses with); then where
-- settings are kept: the live ones, a saved profile, a reset point, a backup, a deleted profile's, an older shared code.
--   python -I Tools/offline/run.py Tools/offline/combattextdamagematrix.lua [forever|retail] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. name .. (ok and "" or " (" .. tostring(detail) .. ")"))
end
local function Old() return { combatTextStyle = true, ct_damage_Size = 1.5, ct_damage_Move = "down", ct_swing_Move = "fan", ct_damage_Pop = false, ct_damage_R = 0.5 } end
CinematicDB = Old()
CinematicDB.profile, CinematicDB.liveProfile, CinematicDB.profileChosen = "Live", "Live", true
CinematicDB.profiles = { Live = Old(), Other = Old(), Plain = { combatTextStyle = true, ct_spell_Size = 1.2 } }
CinematicDB.profileResetPoints = { Other = { settings = Old() } }
CinematicDB.profileBackups = { Other = { { settings = Old() } } }
CinematicDB.deletedProfiles = { Gone = { backups = { { settings = Old() } } } }
local steps = assert(io.open("Migrations.lua", "rb"))
for key in steps:read("*a"):gmatch("ns%.db%.([%a]+V%d+) = true") do CinematicDB[key] = true end
steps:close()
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db, CT = ns.db, ns.CombatTexts
local function Kept(name, s)
	Check(name, s.ct_swing_Size == 1.5 and s.ct_spell_Size == 1.5 and s.ct_swing_Move == "fan" and s.ct_spell_Move == "down"
		and s.ct_swing_Pop == false and s.ct_spell_Pop == false and s.ct_swing_R == nil and s.ct_spell_R == nil
		and s.ct_damage_Size == nil and s.ct_damage_Move == nil and s.ct_damage_Pop == nil and s.ct_damage_R == nil,
		tostring(s.ct_swing_Size) .. " " .. tostring(s.ct_swing_Move) .. " " .. tostring(s.ct_spell_Move) .. " " .. tostring(s.ct_damage_Size))
end
Check("the update ran", db.combatTextDamageV1 == true and not ns.newInstall)
Kept("live", db)
Kept("a saved profile", db.profiles.Other)
Kept("a reset point", db.profileResetPoints.Other.settings)
Kept("a backup", db.profileBackups.Other[1].settings)
Kept("a deleted profile's backup", db.deletedProfiles.Gone.backups[1].settings)
Check("one with none set: untouched", db.profiles.Plain.ct_spell_Size == 1.2 and db.profiles.Plain.ct_swing_Size == nil)
local code = Old()
ns.CombatTextDamageForImport(code)
Kept("an older shared code", code)
ns.CombatTextDamageForImport(code)
Kept("...twice, the same", code)
local share = assert(io.open("Profiles/Share.lua", "rb"))
local text = share:read("*a")
share:close()
local since, stamp = text:match("< (%d+) and ns%.CombatTextDamageForImport"), text:match("defaultsSince = (%d+)")
Check("codes made now aren't taken for older ones", since and tonumber(stamp) >= tonumber(since), tostring(since) .. " " .. tostring(stamp))

-- Every number, as Spawn asks for it: the text, and the hit it comes from.
local HITS = { "swing", "swingGlance", "ability", "spell" }
for _, node in ipairs(CT.NODES) do if node.school then HITS[#HITS + 1] = node.id end end
local DRAWN = {}
for _, hit in ipairs(HITS) do
	for _, id in ipairs({ hit, CT.CritOf(hit), "pet", "petCrit" }) do DRAWN[#DRAWN + 1] = { id, hit } end
end
for _, node in ipairs(CT.NODES) do
	if node.word then DRAWN[#DRAWN + 1] = { node.id, node.parent == "spellMiss" and "spell" or "swing" } end
end
for _, id in ipairs({ "heal", "healCrit" }) do DRAWN[#DRAWN + 1] = { id, "heal" } end
local VALUES = { Font = { "a", "b", "c" }, Edge = { "none", "edge", "both" }, Start = { "bar", "name", "bar" }, Move = { "down", "fan", "stay" },
	Pop = { true, false, true } }
local AT = { "all", "damage", "swing", "spell", "spellFire", "pet", "swingCrit", "spellCrit" }
local cells, wrong = 0, {}
for _, setting in ipairs({ "R", "Font", "Size", "CritScale", "CastSize", "Edge", "Y", "X", "Start", "Move", "Climb", "Time", "CastTime", "Fade", "Pop" }) do
	local values = VALUES[setting]
	for mix = 0, 2 ^ #AT - 1 do
		for i, id in ipairs(AT) do
			local on = math.floor(mix / 2 ^ (i - 1)) % 2 == 1
			local key = CT.Key(id, setting)
			db[key] = on and (values and values[(i - 1) % 3 + 1] or 0.11 * i) or ns.DEFAULTS[key]
			if not on and id ~= "all" then db[key] = nil end
		end
		do
			local before = {}
			local function Look(each)
				if setting == "R" then return CT.Color(each[1], each[2])[1] end
				return (CT.Get(each[1], setting, each[2]))
			end
			for i, each in ipairs(DRAWN) do before[i] = Look(each) end
			ns.CombatTextDamageForImport(db)
			for i, each in ipairs(DRAWN) do
				cells = cells + 1
				local now = Look(each)
				if now ~= before[i] and #wrong < 8 then
					wrong[#wrong + 1] = ("%s mix %d: %s from %s was %s, is %s"):format(setting, mix, each[1], each[2], tostring(before[i]), tostring(now))
				end
			end
		end
	end
	for _, id in ipairs(AT) do db[CT.Key(id, setting)] = id == "all" and ns.DEFAULTS[CT.Key(id, setting)] or nil end
end
Check(("%d numbers look as before"):format(cells), #wrong == 0 and cells > 100000, table.concat(wrong, " | "))
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
if fails > 0 then os.exit(1) end
