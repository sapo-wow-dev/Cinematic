-- Emote Vision's "Someone nearby levels up", on for new installs and Resets only (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/nearlevelupdate.lua [forever|retail] < /dev/null
-- A player from before keeps it off (Migrations.lua's nearLevelOnNewV1): live settings, saved profiles, backups, older
-- shared codes. A copy that had it on keeps it, a reset point is left alone (a Reset brings it on), and it runs once.
local K = dofile("Tools/offline/checkkit.lua")
local KEY = "emoteVisionNearLevel"
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113
CinematicDB = {
	profile = "Mine", liveProfile = "Mine", emoteVision = true,
	profiles = { Mine = { emoteVision = true }, On = { [KEY] = true }, Wrapped = { settings = { emoteVision = true } } },
	profileResetPoints = { Mine = { emoteVision = true } },
	profileBackups = { Mine = { { settings = { emoteVision = true } } } },
}
local ns = dofile("Tools/offline/load.lua")(client)
local db = ns.db
K.Check("not taken for a new install", ns.newInstall ~= true)
K.Is("player from before: off", db[KEY], false)
K.Is("...in a saved profile", db.profiles.Mine[KEY], false)
K.Is("...in a wrapped one", db.profiles.Wrapped.settings[KEY], false)
K.Is("...in a backup", db.profileBackups.Mine[1].settings[KEY], false)
K.Is("a profile that had it on keeps it", db.profiles.On[KEY], true)
K.Is("a reset point left alone", db.profileResetPoints.Mine[KEY], nil)
K.Is("marked done", db.nearLevelOnNewV1, true)
db[KEY] = true
ns.RunMigrations()
K.Is("ticked after the update: stays on", db[KEY], true)

for _, since in ipairs({ 20270131, 20270201 }) do
	local read = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = { emoteVision = true } }))
	K.Check("a shared code of " .. since .. " reads", read and read.settings)
	if since < 20270201 then K.Is("...from before: off", read.settings[KEY], false)
	else K.Check("...from now: not turned off", read.settings[KEY] ~= false) end
end

-- (Their reset point is from before the update.)
db[KEY] = false
ns.SwitchProfileLayout = function() end
ns.SaveProfile()
ns.ResetProfile()
K.Is("a Reset: on", ns.Setting(KEY), true)

CinematicDB = nil
local fresh = dofile("Tools/offline/load.lua")(client)
K.Check("a new install is taken as one", fresh.newInstall == true)
K.Is("...has it on", fresh.db[KEY], true)
K.Is("...marked done", fresh.db.nearLevelOnNewV1, true)
-- luacheck: pop
K.Done()
