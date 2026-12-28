-- A limit's slider at 100% saved as Always from v2.1.75 to v2.1.77 (B247), mended once (Migrations.lua's limitFullV1) only
-- where it's known to be the slider's: a backup from v2.1.74 or older says something else, or it's one resource's own.
-- Everything unclear stays Always. The third word: "old" comes straight from v2.1.74, "new" is a new install. PASS or FAIL.
--   python -I Tools/offline/many.py "limitfullkeep forever" "limitfullkeep retail" "limitfullkeep forever old" "limitfullkeep retail old" "limitfullkeep forever new"
-- luacheck: ignore 111 112 113 121 122
local client, how = arg and arg[1] or "forever", arg and arg[2] or "since"
local fails, checks = 0, 0
local function Is(name, now, want)
	checks = checks + 1
	if now == want then return end
	fails = fails + 1
	print(("FAIL %s, %s: %s (%s, not %s)"):format(client, how, name, tostring(now), tostring(want)))
end
local FULL = 0.99
-- What the slider at 100% left: its row's columns their own, out of fights 1.
local function Row(t, key, fight, after, out, linkAfter, linkOut)
	t[key], t[key .. "Calm"], t[key .. "Always"] = fight, after, out
	t[key .. "LinkCalm"], t[key .. "LinkAlways"] = linkAfter or false, linkOut or false
	return t
end
local function Slid(key) return Row({ combatFadeDelay = 3 }, key or "prHealthPlayer", 1, FULL, 1) end
local function Backup(version, settings, why) return { time = 1, version = version, why = why or "daily", settings = settings } end
-- (A backup says only what differs from the defaults: nothing here is 95%, the start.)
local function Unsaid() return { combatFadeDelay = 3 } end

local profiles, backups, want = {}, {}, {}
local function Case(name, saved, list, key, out)
	profiles[name], backups[name], want[name] = saved, list, { key, out }
end
local H = "prHealthPlayer"
Case("Live", Slid(), { Backup("v2.1.77", Slid()), Backup("v2.1.74", Unsaid()) }, H, FULL)
Case("Said 80%", Slid(), { Backup("v2.1.70", Row({}, H, 1, FULL, 0.8)) }, H, FULL)
Case("Was off", Slid(), { Backup("v2.0.9", Row({}, H, 0, 0, 0)) }, H, FULL)
Case("Pet", Slid("prPetHealth"), { Backup("v2.1.74", Unsaid()) }, "prPetHealth", FULL)
Case("PRD", Slid("prHealthPrd"), { Backup("v2.1.74", Unsaid()) }, "prHealthPrd", FULL)
Case("Mana bar", Slid("prPowerMana"), { Backup("v2.1.74", Unsaid()) }, "prPowerMana", FULL)
Case("Wrapped", { settings = Slid() }, { Backup("v2.1.74", Unsaid()) }, H, FULL)
-- Unclear, or theirs: stays.
Case("Chose Always", Slid(), { Backup("v2.1.74", Slid()) }, H, 1)
Case("Always by its links", Slid(), { Backup("v2.1.74", Row({}, H, 1, 0.5, 0.5, true, true)) }, H, 1)
Case("Always, newest old one", Slid(), { Backup("v2.1.74", Slid()), Backup("v2.1.73", Unsaid()) }, H, 1)
Case("No backup", Slid(), nil, H, 1)
Case("Only newer", Slid(), { Backup("v2.1.77", Unsaid()), Backup("v2.1.75", Unsaid()) }, H, 1)
Case("Odd versions", Slid(), { Backup("dev", Unsaid()), Backup("?", Unsaid()), Backup(nil, Unsaid()) }, H, 1)
Case("Only Save's", Slid(), { Backup("v2.1.74", Unsaid(), "save") }, H, 1)
Case("Linked", Row({}, H, 1, 1, 1, true, true), { Backup("v2.1.74", Unsaid()) }, H, 1)
Case("Another number", Row({}, H, 1, FULL, 0.6), { Backup("v2.1.74", Unsaid()) }, H, 0.6)
Case("Another row", Slid(), { Backup("v2.1.74", Row({}, H, 1, FULL, 1)) }, H, 1)
-- The gamepad UI's: its side against the backup's same side.
local function Pad(mouse, pad) return { padValuesMode = "pad", prHealthPlayerAlways = pad, prHealthPlayerLinkAlways = false,
	prHealthPlayerLinkCalm = false, padStash = { mouse = { rows = {}, keys = Row({}, H, 1, FULL, mouse) } } } end
Case("Pad live", Pad(1, 1), { Backup("v2.1.74", Pad(0.95, 1)) }, H, 1)
Case("Pad only old", Pad(1, 1), { Backup("v2.1.74", Unsaid()) }, H, 1)

local OWN = "prPowerPlayer:"
local function Own()
	return { [OWN .. "MANA"] = "1.0000/0.9900/1.0000@1.0000/0.9900/0.5000", [OWN .. "ENERGY"] = "1.0000/0.9900/0.5000@1.0000/0.9900/0.5000",
		[OWN .. "FOCUS"] = "1.0000/0.9900/1.0000@1.0000/0.9900/1.0000", [OWN .. "RAGE"] = "1.0000/0.9900/1.0000@1.0000/0.9900/0.5000",
		["prPowerPrd:MANA"] = "odd" }
end
Case("Mana", { prOwn = Own(), padStash = { pad = { rows = { prOwn = Own() }, keys = {} } } }, nil, H, nil)
profiles.Broken, backups.Broken = { prOwn = 5, padStash = { mouse = 3 } }, { 4, { version = "v2.1.74" } }

if how ~= "new" then
	CinematicDB = Slid()
	CinematicDB.prOwn = Own()
	for key, value in pairs({ profile = "Live", liveProfile = "Live", profileChosen = true, profiles = profiles, profileBackups = backups,
		profileResetPoints = { Live = Slid() }, deletedProfiles = { { name = "Gone", backups = { Backup("v2.1.77", { prOwn = Own() }) } } } }) do
		CinematicDB[key] = value
	end
	-- (Every older once-only step done, ours not. "old": v2.1.75's marks aren't there yet either.)
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("%f[%w]db%.([%a]+V%d+) = true") do
		if key ~= "limitFullV1" and not (how == "old" and key == "personalManaGradV1") then CinematicDB[key] = true end
	end
	steps:close()
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
Is("the update marked done", db.limitFullV1, true)
Is("no update failed", ns.migrationErrors and table.concat(ns.migrationErrors, "; "), nil)
local function CheckOwn(label, own)
	Is(label .. ": Mana at 100%", own[OWN .. "MANA"], "1.0000/0.9900/0.9900@1.0000/0.9900/0.5000")
	for _, id in ipairs({ OWN .. "ENERGY", OWN .. "FOCUS", OWN .. "RAGE", "prPowerPrd:MANA" }) do
		Is(label .. ": " .. id .. " as it was", own[id], Own()[id])
	end
end
if how == "new" then
	Is("a new install's start", db.prHealthPlayerAlways, 0.95)
else
	local mended = how == "since"
	for name, case in pairs(want) do
		local saved = db.profiles[name]
		saved = saved.settings or saved
		Is(name, saved[case[1] .. "Always"], not mended and case[2] == FULL and 1 or case[2])
	end
	Is("the live settings", db.prHealthPlayerAlways, mended and FULL or 1)
	Is("...in fights still always", db.prHealthPlayer, 1)
	Is("the gamepad's mouse side, 95% in the backup", db.profiles["Pad live"].padStash.mouse.keys.prHealthPlayerAlways, mended and FULL or 1)
	Is("a reset point stays", db.profileResetPoints.Live.prHealthPlayerAlways, 1)
	Is("a backup stays", db.profileBackups.Live[1].settings.prHealthPlayerAlways, 1)
	CheckOwn("live", db.prOwn)
	CheckOwn("a profile", db.profiles.Mana.prOwn)
	CheckOwn("its gamepad side", db.profiles.Mana.padStash.pad.rows.prOwn)
	CheckOwn("a deleted one's backup", db.deletedProfiles[1].backups[1].settings.prOwn)
	Is("Mana's own number still counts", ns.PowerLineShare({ prOwn = db.prOwn, prPowerPlayer = 1, prPowerPlayerCalm = 0.99,
		prPowerPlayerAlways = 0.5, prPowerPlayerLinkCalm = false, prPowerPlayerLinkAlways = false }, "prPowerPlayer", "MANA", 3), FULL)
	-- Once only: an Always from after it stays.
	db.prHealthPlayerAlways = 1
	ns.RunMigrations()
	Is("once only", db.prHealthPlayerAlways, 1)
end
local read = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v2.1.77", name = "M", npcWord = "target",
	defaultsSince = 20270124, settings = { prOwn = Own(), prHealthPlayerAlways = 1 } })).settings
CheckOwn("a shared code", read.prOwn)
Is("...its health Always stays", read.prHealthPlayerAlways, 1)
print(("%s, %s: %d checks, %d fail"):format(client, how, checks, fails))
print(fails == 0 and "ALL PASS" or "FAIL")
os.exit(fails == 0 and 0 or 1)
