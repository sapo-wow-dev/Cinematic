-- Text on You's 2026-12-09 defaults and the settings a player saved before,
-- every state (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-09-self-text-old-defaults.md):
--   python -I Tools/offline/run.py Tools/offline/selftextoldmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/selftextoldmatrix.lua forever --base <ref>
-- 53e3ccfd made Side, Motion and Merge repeats start as Over you, The game's
-- and off (before: Free, Up, on). Each cell: a player (from before, or a new
-- install), one place their settings are kept (the live settings, their own
-- profile's saved copy, a built-in's copy, a reset point, a backup), that
-- place leaving the three out or holding their pick (Split, Arc, off), Style
-- loaded or left out (a stand-in: its three defaults taken away for the
-- login, then back for the next). After the logins' once-only updates
-- (ns.RunMigrations): what the place gives, Side/Motion/Merge (its own, else
-- the defaults: no built-in's modules set these).
-- The rule (the user, 2026-12-09, "Keep old for existing"): a player from
-- before keeps the old ones in their settings and saved copies; reset points,
-- backups (a Reset or restore brings the new ones) and a new install get the
-- new ones.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local Matrix = dofile("Tools/offline/matrix.lua")
local KEYS = { "selfTextSide", "selfTextMotion", "selfTextMerge" }
local PICK = { selfTextSide = "split", selfTextMotion = "arc", selfTextMerge = false }
local OLD = { selfTextSide = "free", selfTextMotion = "up", selfTextMerge = true }

-- (The other once-only updates' done marks, so only this one's left to run.)
local DONE = {}
for key, value in pairs(ns.db) do
	if value == true and type(key) == "string" and key:find("V%d+$") and key ~= "selfTextOldV1" then DONE[key] = true end
end

local function Place(db, store)
	if store == "live" then return db end
	if store == "own" then return db.profiles.Mine end
	if store == "builtin" then return db.profiles.Subtle end
	if store == "resetpoint" then return db.profileResetPoints.Mine end
	return db.profileBackups.Mine[1].settings
end

local function Cell(c)
	local db = { profile = "Mine", liveProfile = "Mine",
		profiles = { Mine = {}, Subtle = {} }, profileResetPoints = { Mine = {} },
		profileBackups = { Mine = { { time = 1, why = "save", settings = {} } } } }
	for key in pairs(DONE) do db[key] = true end
	-- (The live settings from before hold the old ones, unless the cell's about them.)
	if c.store ~= "live" then
		for key, old in pairs(OLD) do db[key] = old end
	end
	if c.saved == "picked" then
		local place = Place(db, c.store)
		for key, value in pairs(PICK) do place[key] = value end
	end
	local realDb, realNew = ns.db, ns.newInstall
	ns.db, ns.newInstall = db, c.player == "new"
	local kept = {}
	if c.style == "out" then
		for _, key in ipairs(KEYS) do kept[key], ns.DEFAULTS[key] = ns.DEFAULTS[key], nil end
	end
	local ok, err = pcall(ns.RunMigrations)
	for key, value in pairs(kept) do ns.DEFAULTS[key] = value end
	-- (Style back at the next login: no longer a new install.)
	if ok and c.style == "out" then
		ns.newInstall = false
		ok, err = pcall(ns.RunMigrations)
	end
	ns.db, ns.newInstall = realDb, realNew
	if not ok then error(err, 0) end
	local place, shown = Place(db, c.store), {}
	for _, key in ipairs(KEYS) do
		local value = place[key]
		if value == nil then value = ns.DEFAULTS[key] end
		shown[#shown + 1] = tostring(value)
	end
	return table.concat(shown, "/")
end

Matrix.Run({
	name = "self-text-old-defaults",
	fixed = { client = client },
	dims = {
		{ "player", { "before", "new" } },
		{ "store", { "live", "own", "builtin", "resetpoint", "backup" } },
		{ "saved", { "out", "picked" } },
		{ "style", { "in", "out" } },
	},
	cell = Cell,
	pins = {
		-- (Left out: the new ones; picked: the pick, everywhere.)
		{ "", "over/game/false" },
		{ "saved=picked", "split/arc/false" },
		-- (From before: their settings and saved copies keep the old ones.)
		{ "player=before store=live saved=out", "free/up/true" },
		{ "player=before store=own saved=out", "free/up/true" },
		{ "player=before store=builtin saved=out", "free/up/true" },
	},
})
-- luacheck: pop
