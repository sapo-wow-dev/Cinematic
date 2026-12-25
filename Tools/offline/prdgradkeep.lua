-- The update that gives Personal Resources' mana bar its own gradient, and the power bar its own direction, as what each
-- went by before (Migrations.lua's personalManaGradV1, ns.PersonalGradForImport): the live settings, saved profiles,
-- reset points, backups, deleted profiles' backups, an older shared code; a new install untouched. PASS or FAIL.
--   python -I Tools/offline/run.py Tools/offline/prdgradkeep.lua [forever|retail] [new] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client, new = arg and arg[1] or "forever", arg and arg[2] == "new"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. (new and ", new install: " or ": ") .. name .. (ok and "" or " (" .. tostring(detail) .. ")"))
end
local function On()
	return { prdStyle = true, prdGradient = "shade", prdPowerGradient = "on", prdPowerGradR = 0.9, prdPowerGradG = 0.2, prdPowerGradB = 0.3, prdGradDir = "down" }
end
if not new then
	CinematicDB = On()
	for key, value in pairs({ profile = "Live", liveProfile = "Live", profileChosen = true,
		profiles = { Live = On(), Faded = On(), Part = { prdPowerGradient = "shade" }, Plain = { prdStyle = true },
			Chose = { prdPowerGradient = "on", prdManaGradient = "off" } },
		profileResetPoints = { Faded = { settings = On() } }, profileBackups = { Faded = { { settings = On() } } },
		deletedProfiles = { Gone = { backups = { { settings = On() } } } } }) do CinematicDB[key] = value end
	-- (Saved by the version right before this one: every older once-only step done, ours not.)
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("ns%.db%.([%a]+V%d+) = true") do
		if key ~= "personalManaGradV1" then CinematicDB[key] = true end
	end
	steps:close()
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
Check("the update ran", db.personalManaGradV1 == true, db.personalManaGradV1)
local D = ns.DEFAULTS
Check("the mana bar starts as the power bar's did", D.prdManaGradient == D.prdPowerGradient and D.prdManaGradR == D.prdPowerGradR
	and D.prdManaGradG == D.prdPowerGradG and D.prdManaGradB == D.prdPowerGradB and D.prdManaGradDir == D.prdGradDir and D.prdPowerGradDir == D.prdGradDir)
local function Same(name, s)
	Check(name .. ": mana as the power bar's, both its direction", s.prdManaGradient == "on" and s.prdManaGradR == 0.9 and s.prdManaGradG == 0.2
		and s.prdManaGradB == 0.3 and s.prdManaGradDir == "down" and s.prdPowerGradDir == "down", tostring(s.prdManaGradient) .. " " .. tostring(s.prdPowerGradDir))
	Check(name .. ": its own three as they were", s.prdGradient == "shade" and s.prdPowerGradient == "on" and s.prdGradDir == "down")
end
if new then
	Check("nothing set", db.prdManaGradient == nil or db.prdManaGradient == "off", db.prdManaGradient)
else
	Check("loaded as an existing player", not ns.newInstall)
	Same("live", db)
	Same("a saved profile", db.profiles.Faded)
	Same("a reset point", db.profileResetPoints.Faded.settings)
	Same("a backup", db.profileBackups.Faded[1].settings)
	Same("a deleted profile's backup", db.deletedProfiles.Gone.backups[1].settings)
	local p = db.profiles
	Check("one that says part of it: that part", p.Part.prdManaGradient == "shade" and p.Part.prdManaGradDir == nil and p.Part.prdManaGradR == nil)
	Check("one with none: nothing written", p.Plain.prdManaGradient == nil and p.Plain.prdPowerGradDir == nil)
	Check("one that chose already: its choice", p.Chose.prdManaGradient == "off", p.Chose.prdManaGradient)
	-- (Drawn the same: what each bar fades to now, by its own settings.)
	local power, mana = ns.UnitStyleFade(db, "prdPower", "prdPowerGradDir"), ns.UnitStyleFade(db, "prdMana", "prdManaGradDir")
	Check("the power and mana bars fade the same, as before", power and mana and power[1] == mana[1] and power[3] == mana[3] and power.dir == "down" and mana.dir == "down")
end
local code = On()
ns.PersonalGradForImport(code)
Same("an older code", code)
local share = assert(io.open("Profiles/Share.lua", "rb"))
local text = share:read("*a")
share:close()
local since, stamp = text:match("< (%d+) and ns%.PersonalGradForImport"), text:match("defaultsSince = (%d+)")
Check("codes made now aren't taken for older ones", since and tonumber(stamp) >= tonumber(since), tostring(since) .. " " .. tostring(stamp))
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
if fails > 0 then os.exit(1) end
