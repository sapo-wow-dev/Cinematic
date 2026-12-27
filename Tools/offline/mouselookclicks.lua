-- Mouse Look's clicks are one pick (2026-12-27, Migrations.lua's mouseLookClicksV1, ns.MouseLookClicksForImport): a player
-- from before with Left-click what you point at on has Clicks on Left, any other Off, as it was; the mark's setting is gone.
--   python -I Tools/offline/many.py "mouselookclicks forever" "mouselookclicks retail" "mouselookclicks forever new" "mouselookclicks retail new"
-- luacheck: ignore 111 112 113 121 122
local client, new = arg and arg[1] or "forever", arg and arg[2] == "new"
local fails = 0
local function Is(name, now, want)
	if now ~= want then fails = fails + 1 end
	print((now == want and "PASS " or "FAIL ") .. client .. (new and ", new" or "") .. ": " .. name
		.. (now == want and "" or (" (%s, not %s)"):format(tostring(now), tostring(want))))
end
local function Store(click, mark) return { combatFadeDelay = 3, mouseLookClick = click, mouseLookMark = mark } end
if not new then
	CinematicDB = Store(true, true)
	for key, value in pairs({ profile = "Live", liveProfile = "Live", profileChosen = true,
		profiles = { Live = Store(true, true), Unset = Store(), Off = Store(false, true), Wrapped = { settings = Store(true) } },
		profileResetPoints = { Unset = Store(true) }, profileBackups = { Unset = { { settings = Store(true) } } } }) do
		CinematicDB[key] = value
	end
	-- (Saved by the version right before this one: every older once-only step done, ours not.)
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("%f[%w]db%.([%a]+V%d+) = true") do
		if key ~= "mouseLookClicksV1" then CinematicDB[key] = true end
	end
	steps:close()
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
Is("the update marked done", db.mouseLookClicksV1, true)
Is("no update failed", ns.migrationErrors and table.concat(ns.migrationErrors, "; "), nil)
if new then
	Is("a new install starts Off", db.mouseLookClicks, "off")
else
	Is("live, its box on: Left", db.mouseLookClicks, "left")
	Is("...the old settings gone", db.mouseLookClick == nil and db.mouseLookMark == nil, true)
	Is("a profile that says nothing", db.profiles.Unset.mouseLookClicks, nil)
	Is("the mark alone: nothing", db.profiles.Off.mouseLookClicks == nil and db.profiles.Off.mouseLookMark == nil, true)
	Is("...in a wrapped copy", db.profiles.Wrapped.settings.mouseLookClicks, "left")
	Is("a reset point", db.profileResetPoints.Unset.mouseLookClicks, "left")
	Is("a backup", db.profileBackups.Unset[1].settings.mouseLookClicks, "left")
	db.mouseLookClicks = "off"
	ns.RunMigrations()
	Is("Off picked after the update: stays", db.mouseLookClicks, "off")
end
local function Read(since, settings)
	settings.styleFont = "x"
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings
end
Is("a code from before, its box on: Left", Read(20270122, Store(true, true)).mouseLookClicks, "left")
Is("...nothing said", Read(20270122, Store()).mouseLookClicks, nil)
Is("a code from now", Read(20270123, { mouseLookClicks = "pad" }).mouseLookClicks, "pad")
print(fails == 0 and "ALL PASS" or fails .. " FAIL")
os.exit(fails == 0 and 0 or 1)
