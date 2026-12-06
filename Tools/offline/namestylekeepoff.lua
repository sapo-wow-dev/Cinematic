-- Name Style kept off where Style was off (Migrations.lua's
-- ns.NameStyleKeepOff, 2026-12-06): before Name Style was its own feature
-- (14157717), Load Style off or Enable Style off meant the game's names over
-- heads in CineMode. The update turns Name Style off in exactly those
-- settings tables, so nobody's names change; everyone else is left alone.
--   python -I Tools/offline/run.py Tools/offline/namestylekeepoff.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)

local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end

Check(type(ns.NameStyleKeepOff) == "function", "ns.NameStyleKeepOff there")

-- The built-in Auto-Hide UI's base turns Enable Style off (a saved copy of it
-- holds only its changes, so styleGeneral isn't in it).
local autoBase = ns.ProfileBase("Auto-Hide UI")
Check(autoBase.styleGeneral == false, "Auto-Hide UI's base: Enable Style off", autoBase.styleGeneral)
Check(autoBase.plateNameStyle ~= false, "Auto-Hide UI's base: Name Style on (since 14157717)", autoBase.plateNameStyle)

local function Run(db)
	ns.NameStyleKeepOff(db)
	return db
end

-- 1 Live settings (a saved db has every default written in).
Check(Run({ styleGeneral = false, plateNameStyle = true }).plateNameStyle == false, "Enable Style off: Name Style off")
Check(Run({ loadStyle = false, styleGeneral = true, plateNameStyle = true }).plateNameStyle == false,
	"Load Style off: Name Style off")
Check(Run({ styleGeneral = true, plateNameStyle = true }).plateNameStyle == true, "Style on: Name Style left on")
Check(Run({ styleGeneral = true, plateNameStyle = false }).plateNameStyle == false, "Style on, Name Style off: stays off")
Check(Run({}).plateNameStyle == nil, "nothing saved (Style on by default): untouched")

-- 2 Saved profiles and reset points: their own value, else their base's.
local db = Run({ styleGeneral = true, plateNameStyle = true,
	profiles = { Mine = { styleGeneral = false }, Yours = { plateNameStyle = true }, ["Auto-Hide UI"] = {} },
	profileResetPoints = { ["Auto-Hide UI"] = { bubblesStyle = false }, Cinema = {} } })
Check(db.plateNameStyle == true, "live, Style on: left on")
Check(db.profiles.Mine.plateNameStyle == false, "profile with Enable Style off: Name Style off")
Check(db.profiles.Yours.plateNameStyle == true, "profile with Style on: left as saved")
Check(db.profiles["Auto-Hide UI"].plateNameStyle == false, "Auto-Hide UI saved copy: off by its base")
Check(db.profileResetPoints["Auto-Hide UI"].plateNameStyle == false, "Auto-Hide UI reset point: off by its base")
Check(db.profileResetPoints.Cinema.plateNameStyle == nil, "Cinema reset point: untouched")

-- 3 Load Style off (account-wide): every profile and backup.
db = Run({ loadStyle = false, profiles = { Yours = { plateNameStyle = true } },
	profileBackups = { Yours = { { settings = { styleGeneral = true, plateNameStyle = true } } } } })
Check(db.profiles.Yours.plateNameStyle == false, "Load Style off: a profile with Style on gets Name Style off")
Check(db.profileBackups.Yours[1].settings.plateNameStyle == false, "Load Style off: backups too")
db = Run({ profileBackups = { Yours = { { settings = { styleGeneral = false } }, { settings = { styleGeneral = true } } } } })
Check(db.profileBackups.Yours[1].settings.plateNameStyle == false, "backup with Enable Style off: Name Style off")
Check(db.profileBackups.Yours[2].settings.plateNameStyle == nil, "backup with Style on: untouched")

-- 4 Run twice: nothing more; a player who turns it back on afterwards keeps it
-- (the step's done flag, nameStyleKeepOffV1).
db = Run({ styleGeneral = false, plateNameStyle = true })
Run(db)
Check(db.plateNameStyle == false, "run twice: still off")
Check(ns.db.nameStyleKeepOffV1 == true, "the step marks itself done (fresh install too)")

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
