-- A player from before keeps First one wins on the nameplates wherever their settings are kept, backups
-- and deleted profiles too (Migrations.lua's PlateCombineOffForOld, v2.1.74 release review; the audit
-- kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/platecombineoldmatrix.lua [forever|retail] < /dev/null
-- Each cell: what overlapping Smart rules do once those settings are loaded.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
dofile("Tools/offline/matrix.lua").Run({
	name = "plate-combine-old",
	fixed = { client = client },
	dims = {
		{ "store", { "live", "profile", "reset point", "backup", "deleted" } },
		{ "saved", { "nothing", "first wins" } },
	},
	cell = function(c)
		local mine = { plateMarks = true }
		if c.saved == "first wins" then mine.plateSmartCombine = false end
		local db = { profiles = {}, profileResetPoints = {}, profileBackups = {}, deletedProfiles = {} }
		if c.store == "live" then for k, v in pairs(mine) do db[k] = v end mine = db
		elseif c.store == "profile" then db.profiles.Mine = mine
		elseif c.store == "reset point" then db.profileResetPoints.Mine = { settings = mine }
		elseif c.store == "backup" then db.profileBackups.Mine = { { settings = mine }, "broken" }
		else db.deletedProfiles[1] = { name = "Mine", backups = { { settings = mine } } } end
		if ns.PlateCombineOffForOld then ns.PlateCombineOffForOld(db) end
		local value = mine.plateSmartCombine
		if value == nil then value = ns.DEFAULTS.plateSmartCombine end
		return value and "combine" or "first wins"
	end,
	expect = function() return "first wins" end,
})
