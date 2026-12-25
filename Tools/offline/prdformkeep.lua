-- The update that leaves a druid's second mana bar the game's for who had Personal Resources' Style on already
-- (Migrations.lua's personalFormV1, ns.PersonalFormForImport): the live settings, saved profiles, reset points, backups,
-- deleted profiles' backups, a built-in's own copy, an older shared code; a new install untouched. PASS or FAIL.
--   python -I Tools/offline/run.py Tools/offline/prdformkeep.lua [forever|retail] [new] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client, new = arg and arg[1] or "forever", arg and arg[2] == "new"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. (new and ", new install: " or ": ") .. name .. (ok and "" or " (" .. tostring(detail) .. ")"))
end
if not new then
	local function On() return { prdStyle = true, prdTexture = "smooth" } end
	CinematicDB = { profile = "Live", liveProfile = "Live", profileChosen = true, prdStyle = true, prdTexture = "smooth",
		profiles = { Live = On(), Styled = On(), Plain = { prdStyle = false }, Silent = { prdTexture = "smooth" },
			Chose = { prdStyle = true, prdFormMana = true } },
		profileResetPoints = { Styled = { settings = On() } },
		profileBackups = { Styled = { { settings = On() }, { settings = { prdStyle = false } } } },
		deletedProfiles = { Gone = { backups = { { settings = On() } } } } }
	-- (Saved by the version right before this one: every older once-only step done, ours not.)
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("ns%.db%.([%a]+V%d+) = true") do
		if key ~= "personalFormV1" then CinematicDB[key] = true end
	end
	steps:close()
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
Check("the update ran", db.personalFormV1 == true, db.personalFormV1)
if new then
	Check("nothing set aside", db.prdFormMana ~= false, db.prdFormMana)
else
	local p = db.profiles
	Check("loaded as an existing player", not ns.newInstall)
	Check("the page on now: kept the game's", db.prdFormMana == false, db.prdFormMana)
	Check("a saved profile with it on: kept", p.Styled.prdFormMana == false, p.Styled.prdFormMana)
	Check("one with it off: untouched", p.Plain.prdFormMana == nil, p.Plain.prdFormMana)
	Check("one that doesn't say (off to start with): untouched", p.Silent.prdFormMana == nil, p.Silent.prdFormMana)
	Check("one that chose already: its choice", p.Chose.prdFormMana == true, p.Chose.prdFormMana)
	Check("a reset point: kept", db.profileResetPoints.Styled.settings.prdFormMana == false)
	local backups = db.profileBackups.Styled
	Check("backups: kept where it was on", backups[1].settings.prdFormMana == false and backups[2].settings.prdFormMana == nil)
	Check("a deleted profile's backup: kept", db.deletedProfiles.Gone.backups[1].settings.prdFormMana == false)
	Check("nothing else of theirs moved", db.prdStyle == true and db.prdTexture == "smooth" and p.Styled.prdTexture == "smooth")
end
-- (A shared code: its own settings, whoever imports it.)
local code = { prdStyle = true }
ns.PersonalFormForImport(code)
Check("an older code with it on: kept", code.prdFormMana == false)
local share = assert(io.open("Profiles/Share.lua", "rb"))
local text = share:read("*a")
share:close()
local since, stamp = text:match("< (%d+) and ns%.PersonalFormForImport"), text:match("defaultsSince = (%d+)")
Check("codes made now aren't taken for older ones", since and tonumber(stamp) >= tonumber(since), tostring(since) .. " " .. tostring(stamp))
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
if fails > 0 then os.exit(1) end
