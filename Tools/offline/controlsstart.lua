-- The Controls page's start (2026-12-25, the user): the Turning and Mouse tabs off and Turning's two lines on, for new
-- installs and Resets only. A player from before keeps the old start wherever nothing's said (Migrations.lua's
-- controlsStartV1, ns.ControlsStartForImport), and their own picks. PASS or FAIL.
--   python -I Tools/offline/run.py Tools/offline/controlsstart.lua [forever|retail] [new] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client, new = arg and arg[1] or "forever", arg and arg[2] == "new"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. (new and ", new" or "") .. ": " .. name .. (ok and "" or " (" .. tostring(detail) .. ")"))
end
local KEYS = { "tabOn:Shoulder Cam/page:turning", "tabOn:Shoulder Cam/page:mouselook", "shoulderCamTalkTurn", "shoulderCamTargetTurn" }
local OLD, START = { true, true, false, false }, { false, false, true, true }
local PICKED = { false, true, true, false } -- (a player's own: one of each against the old start and the new)
local function Store(values)
	local store = { shoulderCam = true }
	for i, key in ipairs(KEYS) do store[key] = values and values[i] end
	return store
end
if not new then
	CinematicDB = Store(OLD) -- (every default is written into the live settings at login)
	for key, value in pairs({ profile = "Live", liveProfile = "Live", profileChosen = true,
		profiles = { Live = Store(), Unset = Store(), Picked = Store(PICKED) },
		profileResetPoints = { Unset = Store() }, profileBackups = { Unset = { { settings = Store() } } },
		deletedProfiles = { Gone = { backups = { { settings = Store() } } } } }) do CinematicDB[key] = value end
	-- (Saved by the version right before this one: every older once-only step done, ours not.)
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("%f[%w]db%.([%a]+V%d+) = true") do
		if key ~= "controlsStartV1" then CinematicDB[key] = true end
	end
	steps:close()
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
local function Is(name, store, want)
	local wrong = {}
	for i, key in ipairs(KEYS) do
		if store[key] ~= (want and want[i]) then wrong[#wrong + 1] = key .. " " .. tostring(store[key]) end
	end
	Check(name, #wrong == 0, table.concat(wrong, ", "))
end
Is("the defaults: both tabs off, both lines on", ns.DEFAULTS, START)
Check("the update marked done", db.controlsStartV1 == true)
if new then
	Check("taken for a new install", ns.newInstall == true)
	Is("a new install starts so", db, START)
	Check("Mouse Look's key: not till its tab's on", ns.MouseLookBlocked() ~= nil)
else
	Check("loaded as an existing player", not ns.newInstall)
	Is("live: as it was", db, OLD)
	Is("a profile that says nothing: the old start", db.profiles.Unset, OLD)
	Is("...loaded, the same", ns.ProfileSettings("Unset"), OLD)
	Is("a profile with picks of its own: kept", db.profiles.Picked, PICKED)
	Is("a reset point: what they saved", db.profileResetPoints.Unset, OLD)
	Is("a backup", db.profileBackups.Unset[1].settings, OLD)
	Is("a deleted profile's backup", db.deletedProfiles.Gone.backups[1].settings, OLD)
	for i, key in ipairs(KEYS) do db[key] = START[i] end
	ns.RunMigrations()
	Is("changed after the update: stays", db, START)
	for i, key in ipairs(KEYS) do db[key] = OLD[i] end
	ns.SwitchProfileLayout = function() end -- (no Edit Mode here)
	ns.ResetProfile()
	Is("a Reset brings the new start", db, START)
end
local function Read(since, values)
	local settings = Store(values)
	settings.styleFont = "x"
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings
end
Is("a code from before: the old start", Read(20270113), OLD)
Is("...its own picks kept", Read(20270113, PICKED), PICKED)
Is("a code from now: nothing filled in", Read(20270114), nil)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
