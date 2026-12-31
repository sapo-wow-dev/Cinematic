-- The Reload button on the screen and Hide combat text out of combat are gone (the user, 2026-12-28; Migrations.lua's
-- helpersGoneV1):
--   python -I Tools/offline/many.py --clients helpersgonematrix
-- A player who had both on, and moved the button: neither left in the live settings, a saved profile, one of the older kind
-- (settings inside), a reset point, a backup, a deleted profile's backup or a shared code (none of it counted as a newer
-- version's); everything else as it was; run once. No button, no set of the game's settings for the text, no row for
-- either. Talents button when inspecting too (2026-12-31, talentLinkGoneV1). The game's combat text left off by a session cut short comes back at the login. The Reload key and the windows
-- opened again are Tools/offline/reload.lua's.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local TEXT = "enableFloatingCombatText"
local GONE = { "reloadButton", "hideCombatText", "reloadPoint", "talentLink" }
local cvars = { [TEXT] = "0", Sound_MusicVolume = "1", Sound_EnableMusic = "1" }
local function Had()
	return { talentLink = true, reloadButton = true, hideCombatText = true, reloadPoint = { "TOP", "TOP", 300, -4 }, reloadKeepWindows = true,
		xpLeft = true, offUntilPicked = { talentLink = true, reloadButton = true, hideCombatText = true, handleFishing = true } }
end
local save = Had()
save.loadQoL, save.profile, save.liveProfile, save.qolPageV1 = true, "Cinema", "Cinema", true
save.combatOnEnter, save.plateNameFriendsV2 = true, true -- (a player from before, not a new install)
save.offUntilPicked = nil
save.savedCVars = { [TEXT] = "1" }
save.profiles = { Mine = Had(), Older = { settings = Had() } }
save.profileResetPoints = { Mine = Had() }
save.profileBackups = { Mine = { { settings = Had() } } }
save.deletedProfiles = { { name = "Gone", backups = { { settings = Had() } } } }
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	rawset(_G, "CinematicDB", save)
	C_CVar = {
		SetCVar = function(name, value) if cvars[name] ~= nil then cvars[name] = tostring(value) end end,
		GetCVar = function(name) return cvars[name] end,
	}
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetCVar = function(name) return cvars[name] end
end)
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
local function Clean(store, place)
	if type(store) ~= "table" then return Check(false, place .. ": the save is there") end
	for _, key in ipairs(GONE) do Check(rawget(store, key) == nil, place .. ": no " .. key, rawget(store, key)) end
	local held = rawget(store, "offUntilPicked")
	if held then
		Check(held.reloadButton == nil and held.hideCombatText == nil and held.talentLink == nil and held.handleFishing == true, place .. ": what's put aside too, the rest left")
	end
	Check(store.reloadKeepWindows == true and store.xpLeft == true, place .. ": the other helpers as they were")
end
-- (Each kind of save, by the update's own function: a login may move or trim some.)
local old = Had()
old.profiles = { Mine = Had(), Older = { settings = Had() } }
old.profileResetPoints = { Mine = Had() }
old.profileBackups = { Mine = { { settings = Had() } } }
old.deletedProfiles = { { name = "Gone", backups = { { settings = Had() } } } }
ns.HelpersGoneForOld(old)
ns.HelpersGoneForOld(old, ns.TalentLinkGoneForImport)
Clean(old, "live")
Clean(old.profiles.Mine, "a profile")
Clean(old.profiles.Older.settings, "an older profile")
Clean(old.profileResetPoints.Mine, "a reset point")
Clean(old.profileBackups.Mine[1].settings, "a backup")
Clean(old.deletedProfiles[1].backups[1].settings, "a deleted profile's backup")
ns.HelpersGoneForOld({ profiles = { Odd = false }, profileBackups = { Odd = { false } }, deletedProfiles = { false } }) -- (no error)

-- The login itself ran it.
for _, key in ipairs(GONE) do Check(rawget(ns.db, key) == nil and rawget(ns.db.profiles.Mine, key) == nil, "at the login: no " .. key) end
Check(ns.db.helpersGoneV1 == true and ns.db.talentLinkGoneV1 == true and ns.db.reloadKeepWindows == true, "marked done, Keep windows open left on")
Check(#(ns.migrationErrors or {}) == 0, "no update failed", (ns.migrationErrors or {})[1])

-- A code from a player who still has them.
local read = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
	defaultsSince = 20270126, settings = { talentLink = true, reloadButton = true, hideCombatText = true, xpLeft = true } }))
Check(read and read.settings.reloadButton == nil and read.settings.hideCombatText == nil and read.settings.talentLink == nil and read.settings.xpLeft == true, "a shared code: only what's still there")
Check(read and (read.skipped or 0) == 0, "...and nothing said to be a newer version's", read and read.skipped)

-- Nothing of either left in the game.
Check(ns.DEFAULTS.reloadButton == nil and ns.DEFAULTS.hideCombatText == nil and ns.DEFAULTS.talentLink == nil, "no defaults")
Check(rawget(_G, "CinematicReloadButton") == nil, "no button made")
for _, set in ipairs(ns.cvarSets) do Check(set.label ~= "Combat text off", "no set holding the game's combat text off") end

-- Their game's combat text was off when the last session was cut short: back at the login.
wow.Fire("PLAYER_ENTERING_WORLD", true, false)
Check(cvars[TEXT] == "1" and ns.db.savedCVars[TEXT] == nil, "the game's combat text back as they had it", cvars[TEXT])
print(fails == 0 and ("PASS helpersgonematrix: %d checks"):format(tried) or ("FAIL helpersgonematrix: %d of %d"):format(fails, tried))
-- luacheck: pop
if fails > 0 then os.exit(1) end
