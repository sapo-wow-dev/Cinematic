-- Shoulder Cam's Turning tab after an update, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-shoulder-turning-tab.md):
--   python -I Tools/offline/run.py Tools/offline/shoulderturningmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/shoulderturningmatrix.lua forever --base <ref>
-- Turning (to NPCs, to your enemy) moved off the first tab onto a Turning
-- tab inserted second, with its own switch (20c59257). Each cell: the saved
-- settings a player brings (a new install or not, the first tab's switch on,
-- off or never saved, the Turning switch never saved or already off, the
-- page's open tab saved or not), loaded and logged in. Outcome: the Turning
-- switch (unset reads on, its default then) and the open tab, in the settings and
-- a saved profile copy. Right: a player whose first tab was off keeps turning
-- off; the open tab stays on the same tab (the ones after the first moved
-- one on); a Turning switch already saved is left alone.

local client = arg and arg[1] or "forever"
local TURN, FIRST, PAGE = "tabOn:Shoulder Cam/page:turning", "tabOn:Shoulder Cam/page:1", "Shoulder Cam/page"

local function Store(c)
	local store = { sectionsOpen = {} }
	if c.first ~= "unset" then store[FIRST] = c.first == "on" end
	if c.turning == "off" then store[TURN] = false end
	if c.tab ~= "unset" then store.sectionsOpen[PAGE] = tonumber(c.tab) end
	return store
end

local function Read(store)
	local turning = store[TURN]
	local open = type(store.sectionsOpen) == "table" and store.sectionsOpen[PAGE]
	return ("turning=%s tab=%s"):format(turning == false and "off" or "on", tostring(open or "unset"))
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "shoulder-turning",
	fixed = { client = client },
	dims = {
		{ "install", { "old", "new" } },
		{ "first", { "on", "off", "unset" } },
		{ "turning", { "unset", "off" } },
		{ "tab", { "unset", "1", "2", "4" } },
	},
	cell = function(c)
		local copy = Store(c)
		local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
			-- luacheck: push ignore 111
			CinematicDB = nil -- (one Lua for every cell: the last cell's settings gone)
			if c.install == "old" then
				CinematicDB = Store(c)
				CinematicDB.profiles = { Mine = { settings = copy } }
				CinematicDB.shoulderPageV1 = true -- (the later update that puts this page's open tab away: shoulderpagekeep.lua)
				CinematicDB.controlsPageV1, CinematicDB.controlsPageV2 = true, true -- (the later move to the Controls page: controlsmatrix.lua)
			end
			-- luacheck: pop
		end)
		local db = ns.db
		if c.install == "new" then
			-- (A new install brings nothing: what it starts with.)
			return Read(db)
		end
		return Read(db) .. "; copy " .. Read(copy)
	end,
	pins = {
		-- Nothing changes but what moved: the open tab past the first, one on.
		{ "install=old", "turning=on tab=unset; copy turning=on tab=unset" },
		{ "install=old tab=1", "turning=on tab=1; copy turning=on tab=1" },
		{ "install=old tab=2", "turning=on tab=3; copy turning=on tab=3" },
		{ "install=old tab=4", "turning=on tab=5; copy turning=on tab=5" },
		-- The first tab off: Turning off too.
		{ "install=old first=off tab=unset", "turning=off tab=unset; copy turning=off tab=unset" },
		{ "install=old first=off tab=1", "turning=off tab=1; copy turning=off tab=1" },
		{ "install=old first=off tab=2", "turning=off tab=3; copy turning=off tab=3" },
		{ "install=old first=off tab=4", "turning=off tab=5; copy turning=off tab=5" },
		-- A Turning switch already saved: the new page made it; left alone.
		{ "install=old turning=off tab=unset", "turning=off tab=unset; copy turning=off tab=unset" },
		{ "install=old turning=off tab=1", "turning=off tab=1; copy turning=off tab=1" },
		{ "install=old turning=off tab=2", "turning=off tab=2; copy turning=off tab=2" },
		{ "install=old turning=off tab=4", "turning=off tab=4; copy turning=off tab=4" },
		-- A new install: the defaults (Turning off since 2026-12-25; controlsstart.lua).
		{ "install=new", "turning=off tab=unset" },
	},
})
