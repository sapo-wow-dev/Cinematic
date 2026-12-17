-- Back from an in-page hub to the Cinematic page, every way there (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-17-hub-tab-back.md):
--   python -I Tools/offline/run.py Tools/offline/hubtabbackmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/hubtabbackmatrix.lua forever --base <ref>
-- Style's pages show inside the Cinematic page (menu.inPage). The hubs' own
-- tabs are hidden (the Overview is the one tab, 325e8c4b), but the path's
-- "Cinematic" crumb and /cine (ns.OpenOptions with no page) picked the hub's
-- own hidden tab: the old card list under no lit tab.
-- Dimensions: how the player gets there (crumb: the path's Cinematic step;
-- cine: /cine or the minimap button; hubpage: a Style page opened again) and
-- whether a Style page is in the Cinematic page first.
-- Each cell: what the Cinematic page shows after it: whether a Style page is
-- still in it, and which list is drawn (overview: the Overview tab; style cards:
-- the Style hub's old card list under its hidden tab).
-- The rule: the way back lands on the Overview, the one visible tab.

local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"

local function Cell(c)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	ns.RunMigrations()
	local db = ns.db
	db.visions, db.cards, db.styleGeneral = true, true, true
	local queue = {}
	C_Timer.After = function(_, fn) queue[#queue + 1] = fn end -- luacheck: ignore 122
	local function RunTimers()
		for _ = 1, 10 do
			local list = queue
			queue = {}
			for _, fn in ipairs(list) do pcall(fn) end
		end
	end
	ns.MakeLazyPages("hubtabback")
	ns.OpenOptions("CineMode")
	local canvas = ns.PageCanvas("CineMode")
	canvas:Show()
	canvas.PickTab(1) -- (the Overview drawn, as the page's OnShow does in the game)
	RunTimers()
	if c.hub == "in" then
		ns.ShowHubInPage("Style")
		RunTimers()
	end
	if c.path == "crumb" then
		if c.hub == "none" then return "n/a" end
		ns.ShowHubTab("Style")
	elseif c.path == "cine" then
		ns.OpenOptions(nil)
	else
		ns.ShowHubInPage("Style")
	end
	RunTimers()
	local drawn = {}
	for i, list in pairs(canvas.hubLists or {}) do
		if list and list:IsShown() then drawn[#drawn + 1] = i == 1 and "overview" or "hub" .. i end
	end
	table.sort(drawn)
	return ("in-page=%s drawn=%s"):format(tostring(ns.HubInPage()), table.concat(drawn, ","))
end

Matrix.Run({
	name = "hubtabback",
	fixed = { client = client },
	dims = {
		{ "path", { "crumb", "cine", "hubpage" } },
		{ "hub", { "in", "none" } },
	},
	cell = Cell,
	pins = {
		{ "path=crumb hub=in", "in-page=nil drawn=overview" },
		{ "path=crumb hub=none", "n/a" },
		{ "path=cine hub=in", "in-page=nil drawn=overview" },
		{ "path=cine hub=none", "in-page=nil drawn=overview" },
		{ "path=hubpage hub=in", "in-page=Style drawn=hub6" },
		{ "path=hubpage hub=none", "in-page=Style drawn=hub6" },
	},
})
