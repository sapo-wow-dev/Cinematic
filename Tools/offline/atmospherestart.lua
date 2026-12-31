-- Atmosphere's start (2026-12-26, the user): Weather off, Audio on CineMode and the Glow's rule just "inn", for new
-- installs and Resets only. A player from before keeps what they had wherever nothing's said (Migrations.lua's
-- atmosphereStartV1, ns.AtmosphereStartForImport), and their own picks. PASS or FAIL.
--   python -I Tools/offline/many.py "atmospherestart forever" "atmospherestart retail" "atmospherestart forever new" "atmospherestart retail new"
-- luacheck: ignore 111 112 113 121 122
local client, new = arg and arg[1] or "forever", arg and arg[2] == "new"
CINE_NEW_HEADER_TICKS = true -- (this check is about the new start: Tools/offline/load.lua leaves the ticks off)
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. (new and ", new" or "") .. ": " .. name .. (ok and "" or " (" .. tostring(detail) .. ")"))
end
local GLOW, OLD_RULE = "effect:inn", "inn and indoors"
local function Store(weather, music, rules)
	return { combatFadeDelay = 3, weatherPage = weather, outsideCineMusic = music, frameRules = rules }
end
if not new then
	CinematicDB = Store(true, true, { [GLOW] = OLD_RULE }) -- (every default is written into the live settings at login)
	for key, value in pairs({ profile = "Live", liveProfile = "Live", profileChosen = true,
		profiles = { Live = Store(), Unset = Store(), Picked = Store(false, false, { [GLOW] = "city" }),
			Cleared = Store(nil, nil, { [GLOW] = "" }), Others = Store(nil, nil, { player = "combat" }),
			Wrapped = { settings = Store() }, Balanced = Store(), ["Blank Slate"] = Store(), ["Auto-Hide UI"] = Store() },
		profileResetPoints = { Unset = Store() }, profileBackups = { Unset = { { settings = Store() } } },
		deletedProfiles = { Gone = { backups = { { settings = Store() } } } } }) do CinematicDB[key] = value end
	-- (Saved by the version right before this one: every older once-only step done, ours not.)
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("%f[%w]db%.([%a]+V%d+) = true") do
		if key ~= "atmosphereStartV1" then CinematicDB[key] = true end
	end
	steps:close()
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
local function Is(name, store, weather, music, rule)
	local now = type(store.frameRules) == "table" and store.frameRules[GLOW]
	Check(name, store.weatherPage == weather and store.outsideCineMusic == music and (now or nil) == rule,
		tostring(store.weatherPage) .. ", " .. tostring(store.outsideCineMusic) .. ", " .. tostring(now))
end
Check("the defaults", ns.DEFAULTS.weatherPage == false and ns.DEFAULTS.outsideCineMusic == false
	and ns.RULE_DEFAULTS[GLOW] == "inn" and ns.DEFAULTS.musicInCinematic == true)
Check("the update marked done", db.atmosphereStartV1 == true)
Check("no update failed", not ns.migrationErrors, ns.migrationErrors and table.concat(ns.migrationErrors, "; "))
for _, name in ipairs(ns.ProfileNames()) do
	if ns.IsBuiltinProfile(name) then Is("a built-in's start, " .. name, ns.ProfileBase(name), false, false, "inn") end
end
if new then
	Check("taken for a new install", ns.newInstall == true)
	Is("a new install starts so", db, false, false, "inn")
else
	Check("loaded as an existing player", not ns.newInstall)
	local all, saved = ns.RULE_DEFAULTS, db.profiles
	Is("live: as it was", db, true, true, OLD_RULE)
	Is("a profile that says nothing: the old start", saved.Unset, true, true, OLD_RULE)
	Is("...loaded, the same", ns.ProfileSettings("Unset"), true, true, OLD_RULE)
	local missing
	-- (The Shoulder Cam's start rule changed on 2026-12-31: theirs is the one before, shoulderdefaultrule.lua.)
	local was = { ["shoulder:cam"] = "not indoors or instance" }
	for key, rule in pairs(all) do if key ~= GLOW and saved.Unset.frameRules[key] ~= (was[key] or rule) then missing = key end end
	Check("...every other row's rule as it was", missing == nil, missing)
	Check("...the defaults' own list untouched", all[GLOW] == "inn")
	Is("...in a wrapped copy", saved.Wrapped.settings, true, true, OLD_RULE)
	Is("a profile with picks of its own: kept", saved.Picked, false, false, "city")
	Is("a rule they cleared: stays cleared", saved.Cleared, true, true, "")
	Is("rules, none for the Glow: the old one", saved.Others, true, true, OLD_RULE)
	Check("...its own rule kept", saved.Others.frameRules.player == "combat")
	Is("Balanced, saved: Weather on as it had it", saved.Balanced, true, true, OLD_RULE)
	Check("...its music rule too", saved.Balanced.frameRules.music == ns.ProfileBase("Balanced").frameRules.music
		and saved.Balanced.frameRules.music ~= nil, saved.Balanced.frameRules.music)
	Is("Blank Slate, saved: Weather off as it had it", saved["Blank Slate"], false, true, OLD_RULE)
	Is("Auto-Hide UI, saved: Weather off as it had it", saved["Auto-Hide UI"], false, true, OLD_RULE)
	Is("a reset point: what they saved", db.profileResetPoints.Unset, true, true, OLD_RULE)
	Is("a backup", db.profileBackups.Unset[1].settings, true, true, OLD_RULE)
	Is("a deleted profile's backup", db.deletedProfiles.Gone.backups[1].settings, true, true, OLD_RULE)
	db.weatherPage, db.outsideCineMusic, db.frameRules[GLOW] = false, false, "inn"
	ns.RunMigrations()
	Is("changed after the update: stays", db, false, false, "inn")
	db.weatherPage, db.outsideCineMusic, db.frameRules[GLOW] = true, true, OLD_RULE
	ns.SwitchProfileLayout = function() end -- (no Edit Mode here)
	ns.ResetProfile()
	Is("a Reset brings the new start", db, false, false, "inn")
end
local function Read(since, settings)
	settings.styleFont = "x"
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings
end
Is("a code from before: the old start", Read(20270119, Store()), true, true, "inn and not taxi and indoors")
Is("...its own picks kept", Read(20270119, Store(false, false, { [GLOW] = "city" })), false, false, "city and not taxi") -- (city: on a flight path too since 2026-12-29)
Is("a code from now: nothing filled in", Read(20270202, Store()), nil, nil, nil)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
