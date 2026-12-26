-- A page of several sections (Unit Frames, Party & Raid) and its one switch, from its icon before the page was ever opened (a
-- right-click) and after: on while any section is, off turns them all off and on brings back just those that were on. The
-- audit kit's matrix, 2026-12-26 checkup:
--   python -I Tools/offline/run.py Tools/offline/sectionswitchmatrix.lua [forever|retail] < /dev/null
-- Each cell: what the icon says, the sections on after one flip, and after two (1 on, 0 off).
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function() InCombatLockdown = function() return false end end)
local db = ns.db
local PAGES = { units = "HUD:units", party = "HUD:party" }
local function Sections(name) return ns.SHOW_PAGES[name][2] end
-- (The switches the pages are under, all on.)
for _, name in pairs(PAGES) do
	local over = ns.PageSwitchOf(Sections(name)[1])
	while over do
		db[over] = true
		over = ns.PageSwitchOf(over)
	end
end
local function Says(name)
	local out = {}
	for i, key in ipairs(Sections(name)) do out[i] = db[key] ~= false and "1" or "0" end
	return table.concat(out)
end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "section-switch-" .. client,
	fixed = { client = client },
	-- (opened: the page shown first. The cells run in this order, so no is before it ever was.)
	dims = { { "opened", { "no", "yes" } }, { "page", { "units", "party" } }, { "on", { "all", "first", "second", "none" } } },
	cell = function(c)
		local name = PAGES[c.page]
		for i, key in ipairs(Sections(name)) do
			db[key] = c.on == "all" or c.on == "first" and i == 1 or c.on == "second" and i == 2 or false
		end
		db.groupKept = nil
		ns.BumpSettings()
		if c.opened == "yes" then ns.OpenOptions(name) end
		local icon = ns.PageSwitchOff(name) and "off" or "on"
		ns.FlipPageSwitch(name)
		local once = Says(name)
		ns.FlipPageSwitch(name)
		return ("%s %s %s"):format(icon, once, Says(name))
	end,
	expect = function(c)
		local n = #Sections(PAGES[c.page])
		local all, none = ("1"):rep(n), ("0"):rep(n)
		if c.on == "none" then return ("off %s %s"):format(all, none) end
		local was = c.on == "all" and all or c.on == "first" and "1" .. ("0"):rep(n - 1) or "01" .. ("0"):rep(n - 2)
		return ("on %s %s"):format(none, was)
	end,
})
