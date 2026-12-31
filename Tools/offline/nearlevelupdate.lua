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

-- The Profiles page's "(changed)" on a built-in: what the updates kept off for a player from before isn't a change of theirs,
-- anything else is (the audit kit's cells; card Tools/audits/2026-12-31-changed-on-for-new-only.md).
do
	local active, saved = ns.ActiveProfile, {}
	local function Put(key, value)
		if saved[key] == nil then saved[key] = { db[key] } end
		db[key] = value
	end
	local lists = { ns.CARDS_ON_NEW, ns.NEW_ZONE_ON_NEW, ns.BOAT_CARDS_ON_NEW, ns.GAINS_CARD_ON_NEW, ns.PET_CARD_ON_NEW,
		ns.POWER_LINES_ON_NEW, ns.NEAR_LEVEL_ON_NEW }
	K.Is("every list is there", #lists, 7)
	K.Is("marked as from before", db.startsFromBefore, true)
	K.fails = K.fails + (dofile("Tools/offline/matrix.lua").Run({
		name = "changed-on-for-new",
		fixed = { client = client },
		dims = { { "profile", { "Blank Slate", "Balanced" } }, { "player", { "before", "new" } },
			{ "has", { "untouched", "kept-off", "near-level-off", "own-change", "level-up-off" } } },
		cell = function(c)
			ns.ActiveProfile = function() return c.profile end
			for key, value in pairs(ns.ProfileBase(c.profile)) do Put(key, value) end
			Put("startsFromBefore", c.player == "before" or nil)
			if c.has == "kept-off" or c.has == "own-change" then
				local old = {}
				for _, list in ipairs(lists) do
					for _, key in ipairs(list) do if ns.DEFAULTS[key] ~= nil then old[key] = false end end
				end
				local raw = ns.RawProfileBase(c.profile, old)
				for key in pairs(old) do if raw[key] == false then Put(key, false) end end
				if db[KEY] ~= false then return KEY .. " not kept off" end
				if c.has == "own-change" then Put("letterbox", not db.letterbox) end
			elseif c.has == "near-level-off" then Put(KEY, false)
			elseif c.has == "level-up-off" then Put("cardLevelUpOn", false) end
			return ns.ProfileChanged() and "(changed)" or "as it came"
		end,
		-- (One card off, the others of its list on: no update leaves that, so it's the player's.)
		expect = function(c)
			if c.has == "untouched" then return "as it came" end
			if c.player == "new" or c.has == "own-change" then return "(changed)" end
			return c.has == "level-up-off" and "(changed)" or "as it came"
		end,
	}).fails or 0)
	ns.ActiveProfile = active
	for key, was in pairs(saved) do db[key] = was[1] end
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
