-- The Addons page's word for an addon that is ticked on and loads when needed (fix card
-- Tools/audits/2026-12-26-addons-on-demand.md):
--   python -I Tools/offline/run.py Tools/offline/addonsondemandmatrix.lua [forever|retail] < /dev/null
-- reason: what GetAddOnInfo gives (DEMAND_LOADED: on, loads when asked; DISABLED: unticked; DEP_DISABLED: what
-- it needs is off; none: loadable, so ticked since login and waiting for a reload when it isn't loaded).
-- Each cell: the tab it lists under, its status, the line under its name (a module: its card's), and its page:
-- a Scan button, the frames as a grid or read only.
local client = arg and arg[1] or "forever"
local stage = dofile("Tools/offline/addonspagestage.lua")(client)
local AP = stage.AP
stage.Open()
local Matrix = dofile("Tools/offline/matrix.lua")
local WHO = { single = "Solo", unread = "Unread", suite = "Sue", module = "SueA" }
Matrix.Run({
	name = "addons-on-demand",
	fixed = { client = client },
	dims = {
		{ "who", { "single", "unread", "suite", "module" } },
		{ "reason", { "loaded", "DEMAND_LOADED", "DEP_DEMAND_LOADED", "DISABLED", "DEP_DISABLED", "INTERFACE_VERSION", "none" } },
	},
	cell = function(c)
		local name = WHO[c.who]
		stage.info = { [name] = { loaded = c.reason == "loaded", reason = c.reason ~= "loaded" and c.reason ~= "none" and c.reason or nil } }
		local out
		if c.who == "module" then
			AP.Open("Sue")
			for _, card in ipairs(AP.detailView.cards) do
				if card:IsShown() and card.addon == name then out = card.sub:GetText() end
			end
		else
			for _, tab in ipairs({ "loaded", "off" }) do
				for _, row in ipairs(AP.List(AP.Installed(), tab, "all", "").rows) do
					if row.addon == name then out = (out and out .. " + " or "") .. tab .. ": " .. row.state .. ", " .. row.sub end
				end
			end
		end
		AP.Open(name)
		local detail = AP.detailView
		return ("%s | scan %s, %s"):format(tostring(out), detail.scanBtn:IsShown() and "yes" or "no",
			detail.heads:IsShown() and "grid" or "no grid")
	end,
	pins = {
		{ "who=single", "off: off, Off | scan no, no grid" },
		{ "who=unread", "off: off, Off | scan no, no grid" },
		{ "who=suite", "off: off, Suite · 2 modules · off | scan no, no grid" },
		{ "who=module", "Off | scan no, no grid" },
		{ "who=single reason=loaded", "loaded: ok, 1 row | scan no, grid" },
		{ "who=unread reason=loaded", "loaded: nodata, No frames yet | scan yes, no grid" },
		{ "who=suite reason=loaded", "loaded: ok, Suite · 2 modules · 2 loaded | scan no, grid" },
		{ "who=module reason=loaded", "1 row | scan no, grid" },
		{ "who=single reason=DEMAND_LOADED", "loaded: later, Loads when needed | scan no, no grid" },
		{ "who=single reason=DEP_DEMAND_LOADED", "loaded: later, Loads when needed | scan no, no grid" },
		{ "who=unread reason=DEMAND_LOADED", "loaded: later, Loads when needed | scan no, no grid" },
		{ "who=unread reason=DEP_DEMAND_LOADED", "loaded: later, Loads when needed | scan no, no grid" },
		{ "who=suite reason=DEMAND_LOADED", "loaded: later, Suite · 2 modules · 2 loaded | scan no, no grid" },
		{ "who=suite reason=DEP_DEMAND_LOADED", "loaded: later, Suite · 2 modules · 2 loaded | scan no, no grid" },
		{ "who=module reason=DEMAND_LOADED", "Loads when needed | scan no, no grid" },
		{ "who=module reason=DEP_DEMAND_LOADED", "Loads when needed | scan no, no grid" },
	},
})

-- The tab the list opens on: Off only when every addon is off.
Matrix.Run({
	name = "addons-opens-on",
	fixed = { client = client },
	dims = { { "one", { "loaded", "DEMAND_LOADED", "DISABLED" } } }, -- (the others are off)
	cell = function(c)
		stage.info = {}
		for _, name in ipairs({ "Unread", "Sue", "SueA", "SueB" }) do stage.info[name] = { loaded = false, reason = "DISABLED" } end
		stage.info.Solo = { loaded = c.one == "loaded", reason = c.one ~= "loaded" and c.one or nil }
		AP.SetFilter("loaded", "all", "")
		AP.state.chosen = false
		AP.Home()
		return AP.state.where
	end,
	pins = { { "", "loaded" }, { "one=DISABLED", "off" } },
})
