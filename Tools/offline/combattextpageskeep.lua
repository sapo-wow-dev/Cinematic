-- The update to the one-page Combat Text and Text on You (Migrations.lua's combatTextPagesV1), wherever settings are
-- kept: the live ones, saved profiles, reset points, backups, deleted profiles' backups, an older shared code; a new
-- install untouched. (Every mix of switches: combattextpagesmatrix.lua.) PASS or FAIL.
--   python -I Tools/offline/run.py Tools/offline/combattextpageskeep.lua [forever|retail] [new] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client, new = arg and arg[1] or "forever", arg and arg[2] == "new"
local fails = 0
local CTAB, YOU = "tabOn:Combat Text Style/page:", "tabOn:Self Text Style/page:"
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. (new and ", new install: " or ": ") .. name .. (ok and "" or " (" .. tostring(detail) .. ")"))
end
local function Old()
	return { styleGeneral = true, combatTextStyle = true, selfTextStyle = true, [CTAB .. 2] = false, combatTextPetBy = "group",
		[YOU .. 2] = false, [YOU .. 3] = false, selfTextSize = 2, selfText_damageShow = false, selfText_healSize = 1.5, ct_all_Size = 1.4 }
end
if not new then
	CinematicDB = Old()
	CinematicDB.profile, CinematicDB.liveProfile, CinematicDB.profileChosen = "Live", "Live", true
	CinematicDB.profiles = { Live = Old(), Styled = Old(), Plain = { combatTextStyle = true, ct_all_Size = 1.4 },
		General = { combatTextStyle = true, selfTextStyle = true, [CTAB .. 1] = false, [YOU .. 1] = false } }
	CinematicDB.profileResetPoints = { Styled = { settings = Old() } }
	CinematicDB.profileBackups = { Styled = { { settings = Old() } } }
	CinematicDB.deletedProfiles = { Gone = { backups = { { settings = Old() } } } }
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("ns%.db%.([%a]+V%d+) = true") do
		if key ~= "combatTextPagesV1" then CinematicDB[key] = true end
	end
	steps:close()
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
Check("the update ran", db.combatTextPagesV1 == true, db.combatTextPagesV1)
local function Kept(name, s, live)
	local size = live and ns.DEFAULTS.selfTextSize or nil
	Check(name .. ": Texts off is None each", s.combatTextDamageBy == "none" and s.combatTextHealBy == "none", s.combatTextDamageBy)
	Check(name .. ": your pet's still the game's in groups", s.combatTextPetBy == "group" and s.ct_pet_Show == false, s.ct_pet_Show)
	Check(name .. ": Look and Kinds off: as they start", s.selfTextSize == size and (s.selfText_damageShow or true) == true
		and s.selfText_healSize == (live and ns.DEFAULTS.selfText_healSize or nil), s.selfTextSize)
	Check(name .. ": no old tab left", s[CTAB .. 2] ~= false and s[YOU .. 2] ~= false and s[YOU .. 3] ~= false)
	Check(name .. ": the rest stays", s.combatTextStyle == true and s.selfTextStyle == true and s.ct_all_Size == 1.4)
end
if new then
	Check("nothing changed", db.combatTextDamageBy == ns.DEFAULTS.combatTextDamageBy and db.combatTextStyle == ns.DEFAULTS.combatTextStyle)
else
	Check("loaded as an existing player", not ns.newInstall)
	Kept("live", db, true)
	Kept("a saved profile", db.profiles.Styled)
	Kept("a reset point", db.profileResetPoints.Styled.settings)
	Kept("a backup", db.profileBackups.Styled[1].settings)
	Kept("a deleted profile's backup", db.deletedProfiles.Gone.backups[1].settings)
	local p = db.profiles
	Check("General off: the page off", p.General.combatTextStyle == false and p.General.selfTextStyle == false, p.General.combatTextStyle)
	Check("one with no tab off: untouched", p.Plain.combatTextStyle == true and p.Plain.ct_all_Size == 1.4 and p.Plain.combatTextDamageBy == nil)
end
local code = Old()
ns.CombatTextPagesForImport(code)
Kept("an older shared code", code)
local share = assert(io.open("Profiles/Share.lua", "rb"))
local text = share:read("*a")
share:close()
local since, stamp = text:match("< (%d+) and ns%.CombatTextPagesForImport"), text:match("defaultsSince = (%d+)")
Check("codes made now aren't taken for older ones", since and tonumber(stamp) >= tonumber(since), tostring(since) .. " " .. tostring(stamp))
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
if fails > 0 then os.exit(1) end
