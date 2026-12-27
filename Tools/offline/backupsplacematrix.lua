-- A line of the Backups window restores the one it says (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-27-backups-place.md, B237):
--   python -I Tools/offline/run.py Tools/offline/backupsplacematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/backupsplacematrix.lua forever --base <ref>
-- A profile's or theme's backup, or a deleted one, clicked with the window as drawn, or after one more was made or deleted
-- above it, or after it went itself. Each cell: which one was brought back. The rule: the one on the line, or none.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
local function Copy1(mark)
	return { time = time() - 90000, version = "1", why = "daily", mark = mark, settings = { mark = mark },
		theme = { name = mark, settings = {} } }
end
local back
ns.ProfileNames = function() return { "Alpha" } end
ns.ActiveProfile = function() return "Alpha" end
ns.RestoreBackup = function(_, i) back = (db.profileBackups.Alpha[i] or {}).mark return true end
ns.RestoreDeleted = function(i) back = (db.deletedProfiles[i] or {}).name return true end
local themes, themesGone
ns.StyleThemeBackups = function() return { { key = "t", name = "Theme", backups = themes } }, themesGone end
ns.RestoreStyleThemeBackup = function(_, i) back = (themes[i] or {}).mark return "t" end
ns.RestoreDeletedStyleTheme = function(i) back = (themesGone[i] or {}).name return "t" end
-- luacheck: pop

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "backups-place",
	fixed = { client = client },
	dims = {
		{ "of", { "profile", "theme" } },
		{ "line", { "backup", "deleted" } },
		{ "since", { "nothing", "one-above", "gone" } },
	},
	cell = function(c)
		back = nil
		db.profileBackups = { Alpha = { Copy1("A"), Copy1("B"), Copy1("C") } }
		db.deletedProfiles = { { name = "A", time = time(), backups = { Copy1("x") } }, { name = "B", time = time(), backups = { Copy1("y") } } }
		themes = { Copy1("A"), Copy1("B"), Copy1("C") }
		themesGone = { { name = "A", time = time(), backups = {} }, { name = "B", time = time(), backups = {} } }
		if c.of == "theme" then ns.ShowStyleThemeBackups("t") else ns.ShowBackups("Alpha") end
		local window = _G.CinematicBackupsWindow
		local list = c.of == "theme" and (c.line == "backup" and themes or themesGone)
			or c.line == "backup" and db.profileBackups.Alpha or db.deletedProfiles
		local line = c.line == "backup" and window.rows[2] or window.gone.lines[2]
		if c.since == "one-above" then
			table.insert(list, 1, c.line == "backup" and Copy1("new") or { name = "new", time = time(), backups = {} })
		elseif c.since == "gone" then
			table.remove(list, 2)
		end
		line:GetScript("OnClick")(line, "LeftButton")
		window:Hide()
		return "restored " .. tostring(back or "none")
	end,
	pins = {
		{ "", "restored B" },
		{ "since=gone", "restored none" },
	},
})
