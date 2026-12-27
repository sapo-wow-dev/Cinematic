-- The Backups window (Profiles/Backups.lua), offline (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/backupswindow.lua < /dev/null
-- Every state's lines, the clicks, both restores, and the keep slider: dragged down and back up it
-- loses nothing; left down, the oldest go as the window closes (before 2026-12-27 they went mid-drag).
-- luacheck: ignore 111 112 113 121 122 212 431
local fails, checks = 0, 0
local function Is(what, got, want)
	checks = checks + 1
	if got ~= want then
		fails = fails + 1
		print(("FAIL %s: %s, not %s"):format(what, tostring(got), tostring(want)))
	end
end
for _, client in ipairs({ "forever", "retail" }) do
	_G.CinematicBackupsWindow, _G.CinematicDB = nil, nil
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	local db = ns.db
	local function Copies(n, why)
		local list = {}
		for i = 1, n do list[i] = { time = time() - i * 90000, version = "1", why = i == 1 and why or "daily", settings = {} } end
		return list
	end
	local names, active = { "Alpha", "Beta", "Gamma" }, "Beta"
	ns.ProfileNames = function() return names end
	ns.ActiveProfile = function() return active end
	local added
	ns.AddSharedProfile = function(name) added = name return true end
	db.profileBackups = { Alpha = Copies(12, "save"), Beta = Copies(3, "reset") }
	db.deletedProfiles = { { name = "Gone", time = time() - 29.5 * 86400, backups = Copies(2) } }
	db.profileBackupsKeep, db.profileBackupsDaily = nil, nil

	local menu
	ns.ContextMenu = function(_, build)
		menu = {}
		build(nil, { CreateButton = function(_, words, click) menu[words] = click end })
	end
	local window
	local function Shown(pool)
		local n = 0
		for _, each in ipairs(pool) do if each:IsShown() then n = n + 1 end end
		return n
	end
	local function Click(what, frame)
		local click = frame and frame:GetScript("OnClick")
		if not click then return Is(client .. " " .. what .. ": clickable", false, true) end
		click(frame, "LeftButton")
	end
	-- (The stand-in's Hide may not run OnHide, as the game does.)
	local function Close()
		if window:IsShown() then window:Hide() end
		window:GetScript("OnHide")(window)
	end
	local function T(what) return client .. " " .. what end

	ns.ShowBackups()
	window = _G.CinematicBackupsWindow
	Is(T("up"), window:IsShown(), true)
	Is(T("lines: only those with backups"), Shown(window.card.lines), 2)
	Is(T("the active one open"), window.open, "Beta")
	Is(T("its backups"), Shown(window.rows), 3)
	Is(T("before reset said"), window.rows[1].value:GetText(), ns.L["Before reset"])
	Is(T("a daily one says nothing"), window.rows[2].value:GetText() or "", "")
	Is(T("deleted"), Shown(window.gone.lines), 1)
	Is(T("one day left"), window.gone.lines[1].value:GetText(), ns.L["1 day left"])
	Is(T("+ More closed"), window.set:IsShown(), false)
	Click("Alpha", window.card.lines[1])
	Is(T("one open at a time"), window.open .. Shown(window.rows), "Alpha12")
	Click("Alpha again", window.card.lines[1])
	Is(T("closed again"), Shown(window.rows), 0)
	Click("+ More", window.more)
	Is(T("+ More open"), window.set:IsShown(), true)
	Click("daily", window.daily)
	Is(T("daily off"), db.profileBackupsDaily, false)
	Click("daily", window.daily)
	Is(T("daily on"), db.profileBackupsDaily, true)
	Click("dots", window.dots)
	Is(T("Pop out in the menu"), menu and next(menu) ~= nil, true)

	-- The slider.
	local Slide = window.keep:GetScript("OnValueChanged")
	Slide(window.keep, 1)
	Is(T("dragged to 1: none lost"), #db.profileBackups.Alpha, 12)
	ns.ProfileExists = function() return true end
	ns.ProfileForSharing = function() return { x = 1 } end
	ns.BackupProfile("Beta", "save")
	Is(T("nor by a backup taken meanwhile"), #db.profileBackups.Alpha .. "/" .. #db.profileBackups.Beta, "12/4")
	Slide(window.keep, 12)
	Close()
	Is(T("back up to 12, closed: none lost"), #db.profileBackups.Alpha, 12)
	ns.ShowBackups()
	Slide(window.keep, 5)
	Close()
	Is(T("left at 5, closed: 5 kept"), #db.profileBackups.Alpha .. "/" .. #db.profileBackups.Beta, "5/4")
	Is(T("the newest kept"), db.profileBackups.Alpha[1].why, "save")

	-- Restoring.
	ns.ShowBackups("Alpha")
	Is(T("asked for: open"), window.open, "Alpha")
	Click("a backup", window.rows[2])
	Is(T("restored with its day"), added, "Alpha (" .. date("%Y-%m-%d", db.profileBackups.Alpha[2].time) .. ")")
	Is(T("then closed"), window:IsShown(), false)
	ns.ShowBackups()
	Click("a deleted one", window.gone.lines[1])
	Is(T("deleted one back"), added .. #db.deletedProfiles .. #(db.profileBackups.Gone or {}), "Gone02")

	-- Asked for one with none yet; none at all; only one.
	ns.ShowBackups("Gamma")
	Is(T("none yet: listed"), Shown(window.card.lines), 3)
	Is(T("none yet: said, not clickable"), window.card.lines[3].value:GetText() .. tostring(window.card.lines[3].click),
		ns.L["No backups yet"] .. "nil")
	Is(T("none yet: why on its tooltip"), type(window.card.lines[3].tip), "string")
	db.profileBackups = {}
	ns.ShowBackups()
	Is(T("none at all"), tostring(window.empty:IsShown()) .. Shown(window.card.lines) .. Shown(window.rows), "true00")
	db.profileBackups = { Alpha = Copies(2) }
	ns.ShowBackups()
	Is(T("only one: open"), window.open .. Shown(window.rows), "Alpha2")

	-- Themes, in the same window.
	local restored, told
	ns.StyleThemeBackups = function()
		return { { key = "a", name = "Ember", backups = Copies(2, "save") }, { key = "b", name = "Frost", backups = Copies(1) },
			{ key = "c", name = "New", backups = {} } }, { { name = "Gone theme", time = time() } }
	end
	ns.RestoreStyleThemeBackup = function(key, i) restored = key .. i return "new" end
	ns.RestoreDeletedStyleTheme = function() return nil, "full" end
	ns.ShowStyleThemeBackups("a", function(key) told = key end)
	Is(T("themes: lines, rows, deleted"), Shown(window.card.lines) .. Shown(window.rows) .. Shown(window.gone.lines), "221")
	Is(T("themes: no + More"), tostring(window.more:IsShown()) .. tostring(window.set:IsShown()), "falsefalse")
	Is(T("themes: no icon left over"), window.card.lines[1].icon:IsShown(), false)
	Click("a deleted theme that can't come back", window.gone.lines[1])
	Is(T("themes: refused, stays up"), tostring(window:IsShown()) .. tostring(told), "truenil")
	Click("a theme's backup", window.rows[2])
	Is(T("themes: restored and used"), tostring(restored) .. tostring(told) .. tostring(window:IsShown()), "a2newfalse")
	ns.ShowBackups()
	Is(T("profiles again: + More and icons back"), tostring(window.more:IsShown()) .. tostring(window.card.lines[1].icon:IsShown()), "truetrue")
end
print(fails == 0 and ("ALL PASS (%d checks)"):format(checks) or fails .. " FAILED")
if fails > 0 then os.exit(1) end
