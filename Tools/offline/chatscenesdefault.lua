-- The chat camera's two scenes on for new installs and Resets only (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/chatscenesdefault.lua [forever|retail] < /dev/null
-- 2026-12-12, the user: "by default we should make all scenes on", "this
-- should be for new installs or resets only". Before: NPCs you talk to and
-- NPCs chatting nearby off. Migrations.lua (chatScenesOffV1) writes off where
-- unset into a player's settings, saved copies and backups (not where the
-- profile's base had them on, Cinema), not reset points, not a new install,
-- and with Cameras left out only once it's back. A share code from before
-- 20261213 gets off where it has none. The built-ins and camera choices with
-- only some cameras keep them off. Once. Says PASS or FAIL per check.
-- (A new player's start in the welcome window: welcomeforever.lua.)

-- luacheck: push ignore 111 112 113 121 122 212
-- (A player from before: their live settings hold the old ones, written at login.)
local A, B = "sceneOffChat", "sceneOffChatNearby"
local function Backup(settings) return { { time = 1, why = "save", settings = settings } } end
CinematicDB = {
	profile = "Mine", liveProfile = "Mine", combatOnEnter = true, plateNameFriendsV2 = true,
	[A] = true, [B] = true,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { [A] = false },
		Subtle = { combatOnEnter = true }, Cinema = { combatOnEnter = true } },
	profileResetPoints = { Theirs = { combatOnEnter = true } },
	profileBackups = { Mine = Backup({ combatOnEnter = true }), Cinema = Backup({ [A] = false, [B] = false }) },
	deletedProfiles = { { name = "Gone", time = 1, backups = Backup({ combatOnEnter = true }) } },
}
local ns = dofile("Tools/offline/load.lua")(arg and arg[1] or "forever")
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local db = ns.db
local function Is(name, t, a, b)
	Check(name, t[A] == a and t[B] == b, tostring(t[A]) .. "/" .. tostring(t[B]))
end

ns.SwitchProfileLayout = function() end -- (no Edit Mode here)

-- 1: every scene on to start with, but Indoors (off, the user 2026-12-28).
local off = {}
Check("Indoors is off in the defaults", ns.DEFAULTS.sceneOffIndoors == true)
for _, scene in ipairs(ns.BUILTIN_SCENES) do
	if ns.DEFAULTS[scene.sceneOff] and scene.key ~= "Indoors" then off[#off + 1] = scene.key end
end
Check("no scene off in the defaults", #off == 0 and ns.DEFAULTS[A] == false, table.concat(off, " "))

-- 2: the built-ins and choices with only some cameras, as before.
for _, name in ipairs({ "Subtle", "Balanced", "Auto-Hide UI" }) do Is(name .. ": both off", ns.ProfileBase(name), true, true) end
for _, name in ipairs({ "Cinema", "Shoulder Cam" }) do Is(name .. ": both on", ns.ProfileBase(name), false, false) end
for _, case in ipairs({ { "lite", true }, { "immersive", true }, { "off", true }, { "pure", false }, { "all", false } }) do
	ns.ApplyPart("camera", case[1])
	Is("the camera choice " .. case[1], db, case[2], case[2])
	Check("...matches itself", ns.SlotPartMatches("camera", case[1]))
end

-- 3: the update, on a player from before.
Check("not taken for a new install", ns.newInstall ~= true)
Check("the update marked done", db.chatScenesOffV1 == true)
local pretend = { profile = "Mine", liveProfile = "Mine", profiles = { Mine = {}, Theirs = { [A] = false }, Subtle = {},
	Cinema = {} }, profileResetPoints = { Theirs = {} }, profileBackups = { Mine = Backup({}),
	Cinema = Backup({ [A] = false, [B] = false }) }, deletedProfiles = { { backups = Backup({}) } } }
ns.ChatScenesOffForOld(pretend)
Is("their settings where unset", pretend, true, true)
Is("...their own profile's copy", pretend.profiles.Mine, true, true)
Is("...a copy with NPCs you talk to on keeps it", pretend.profiles.Theirs, false, true)
Is("...Cinema's copy left to its base (on)", pretend.profiles.Cinema, nil, nil)
Is("...not a reset point", pretend.profileResetPoints.Theirs, nil, nil)
Is("...a backup", pretend.profileBackups.Mine[1].settings, true, true)
Is("...a backup that had them on", pretend.profileBackups.Cinema[1].settings, false, false)
Is("...a deleted profile's backup", pretend.deletedProfiles[1].backups[1].settings, true, true)

-- (The same through the login itself.)
Is("at login: Theirs, loaded, as it was", ns.ProfileSettings("Theirs"), false, true)
Is("at login: Subtle, loaded, as it was", ns.ProfileSettings("Subtle"), true, true)
Is("at login: Cinema, loaded, as it was", ns.ProfileSettings("Cinema"), false, false)

-- 4: turned on after the update: stays.
db[A], db[B] = false, false
ns.RunMigrations()
Is("changed after the update: stays", db, false, false)

-- 5: a Reset brings both on.
db[A], db[B] = true, true
ns.SaveProfile()
Is("saved off: Mine, loaded, is off", ns.ProfileSettings("Mine"), true, true)
Is("what a page's Reset puts back", ns.ResetBase(), false, false)
ns.ResetProfile()
Is("Reset: both on", db, false, false)

-- 6: Cameras left out (a stand-in: not loaded, the kept copy's old defaults):
-- waits; a new install: never.
db.chatScenesOffV1, db.profiles.Later = nil, {}
local a, b = ns.DEFAULTS[A], ns.DEFAULTS[B]
local isLoaded = ns.ModuleLoaded
ns.ModuleLoaded = function(name) return name ~= "cameras" and isLoaded(name) end
ns.DEFAULTS[A], ns.DEFAULTS[B] = true, true
ns.RunMigrations()
Check("Cameras left out: not done, nothing written", db.chatScenesOffV1 == nil and db.profiles.Later[A] == nil)
ns.ModuleLoaded = isLoaded
ns.DEFAULTS[A], ns.DEFAULTS[B] = a, b
ns.RunMigrations()
Check("Cameras back: done", db.chatScenesOffV1 == true)
Is("...the copy from before is off", db.profiles.Later, true, true)
db.chatScenesOffV1, db.profiles.Fresh = nil, {}
ns.newInstall = true
ns.RunMigrations()
ns.newInstall = false
Check("a new install: done", db.chatScenesOffV1 == true)
Is("...nothing written", db.profiles.Fresh, nil, nil)

-- 7: a share code from before left them out as off; one from now, as on.
local function Read(since, settings)
	settings.styleFont = "x"
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings
end
Is("a code from before: off", Read(20261212, {}), true, true)
Is("...its own picks kept", Read(20261212, { [A] = false }), false, true)
Is("a code from now: as the defaults", Read(20261213, {}), nil, nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
