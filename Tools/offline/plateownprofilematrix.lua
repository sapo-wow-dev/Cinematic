-- A kind of nameplate's own values and the look kept as Yours belong to their profile (Profiles.lua's
-- PROFILE_TABLES, v2.1.74 release review; the audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/plateownprofilematrix.lua [forever|retail] < /dev/null
-- Set on profile A, then: on B, back on A, on a backup of A restored, on A's share code imported.
-- Each cell: what the profile you're on then has.
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
end)
-- luacheck: pop
local db = ns.db
local function Must(ok, why) if not ok then error(why or "refused", 0) end return ok end
local run = 0
dofile("Tools/offline/matrix.lua").Run({
	name = "plate-own-profile",
	fixed = { client = client },
	dims = {
		{ "what", { "a kind's height", "yours" } },
		{ "on", { "B", "A again", "A's backup", "A's code" } },
	},
	cell = function(c)
		run = run + 1
		local a, b = "A" .. run, "B" .. run
		Must(ns.AddSharedProfile(b, {}, ""), "no profile B")
		db.plateTypes, db.plateThemeYours = nil, nil
		Must(ns.AddSharedProfile(a, {}, ""), "no profile A")
		if ns.ActiveProfile() ~= a then ns.SetProfile(a) end
		if c.what == "yours" then db.plateThemeYours = { values = { plateStyleHeight = 2 } }
		else db.plateTypes = { hostile = { plateStyleHeight = 1.5 } } end
		if c.on == "A's backup" then
			ns.SaveProfile()
			ns.BackupProfile(a, "save")
			Must(ns.RestoreBackup(a, 1), "not restored")
		elseif c.on == "A's code" then
			local settings = {}
			for key, value in pairs(ns.ProfileForSharing(a)) do
				if ns.KnownProfileSetting(key, value) then settings[key] = value end
			end
			Must(ns.AddSharedProfile("C" .. run, settings, ""), "not imported")
		else
			ns.SetProfile(b)
			if c.on == "A again" then ns.SetProfile(a) end
		end
		local got
		if c.what == "yours" then
			got = type(db.plateThemeYours) == "table" and db.plateThemeYours.values and db.plateThemeYours.values.plateStyleHeight
		else
			got = type(db.plateTypes) == "table" and db.plateTypes.hostile and db.plateTypes.hostile.plateStyleHeight
		end
		return got and tostring(got) or "none"
	end,
	-- (Yours isn't in a backup or a code: a way back on its own profile only.)
	expect = function(c)
		if c.on == "B" then return "none" end
		if c.what == "yours" then return c.on == "A again" and "2" or "none" end
		return "1.5"
	end,
})
