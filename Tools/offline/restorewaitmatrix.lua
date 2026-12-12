-- Game settings left over from a session that ended in CineMode, the UI loaded
-- in a fight: what comes back at the login and what at the fight's end (the
-- audit kit's matrix; fix card Tools/audits/2026-12-12-restore-wait.md):
--   python -I Tools/offline/run.py Tools/offline/restorewaitmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/restorewaitmatrix.lua forever --base <ref>
-- Found by the checkup of 2026-12-12: nameplate and name settings can't be
-- written in a fight, so they're tried again at its end; that second go took
-- every other saved setting too, the fight music's mute in use by then.
-- setting: a plate's, a name's, soft targeting's (known error
-- softtarget-held-in-fight: yours was lost), the music's. plate: a plate setting waits too
-- or not. since: the setting left alone after the login, or saved and changed
-- again in the fight. Each cell: its value after the login, after the fight,
-- and whether yours is still kept for later.

local client = arg and arg[1] or "forever"
local store, fight = {}, false
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	InCombatLockdown = function() return fight end -- luacheck: ignore 121
	GetCVar = function(name) return store[name] end -- luacheck: ignore 121
	SetCVar = function(name, value) -- luacheck: ignore 121
		if fight and (name:find("^nameplate") or name:find("^UnitName") or name == "SoftTargetInteract") then return end
		store[name] = tostring(value)
	end
end)
local db = ns.db
-- The function itself: the one way in is a login or a safety stop, with the
-- whole addon's other work. Found by name among Core.lua's own.
local Restore
do
	local seen = {}
	local function Walk(fn, depth)
		if type(fn) ~= "function" or seen[fn] or depth > 3 or Restore then return end
		seen[fn] = true
		for i = 1, 60 do
			local name, value = debug.getupvalue(fn, i)
			if not name then break end
			if name == "RestoreSavedCVars" and type(value) == "function" then Restore = value return end
			Walk(value, depth + 1)
		end
	end
	for _, value in pairs(ns) do Walk(value, 0) end
end
assert(Restore, "RestoreSavedCVars not found")

local NAMES = { plate = "nameplateShowEnemies", name = "UnitNameNPC", soft = "SoftTargetInteract", music = "Sound_EnableMusic" }
local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "restore-wait",
	fixed = { client = client },
	dims = { { "setting", { "plate", "name", "soft", "music" } }, { "login", { "fight", "calm" } },
		{ "waits", { "alone", "withPlate" } }, { "since", { "left", "usedAgain" } } },
	cell = function(c)
		local name = NAMES[c.setting]
		fight = false
		db.savedCVars = { [name] = "1" }
		store[name] = "0" -- (CineMode's, left in the game)
		if c.waits == "withPlate" then
			db.savedCVars.nameplateShowFriends, store.nameplateShowFriends = "1", "0"
		end
		fight = c.login == "fight"
		Restore()
		local login = store[name]
		fight = true
		if c.since == "usedAgain" and c.setting == "music" then
			ns.SaveCVar(name)
			SetCVar(name, "0")
		end
		fight = false
		wow.Fire("PLAYER_REGEN_ENABLED")
		return ("login %s, after %s, %s"):format(login, store[name], db.savedCVars[name] and "kept" or "done")
	end,
	pins = {
		{ "", "login 1, after 1, done" },
		{ "setting=plate login=fight", "login 0, after 1, done" },
		{ "setting=name login=fight", "login 0, after 1, done" },
		{ "setting=soft login=fight", "login 0, after 1, done" },
		{ "setting=music since=usedAgain", "login 1, after 0, kept" },
	},
})
if (cells.fails or 0) > 0 then os.exit(1) end
