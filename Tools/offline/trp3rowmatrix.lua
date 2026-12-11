-- The Names grid's TRP3 players row and its Addon Support box (fix card
-- Tools/audits/2026-12-10-trp3-row-box-off.md): the row is there only when
-- Total RP 3 will load this session and its support is on (the Addons
-- page's box); else no row at all (hidden, not greyed). The audit kit's
-- matrix (Tools/offline/matrix.lua), one load per run (the row is made as
-- our files load):
--   python -I Tools/offline/run.py Tools/offline/trp3rowmatrix.lua forever <on|off> <ticked|unticked> < /dev/null
-- on/off: Total RP 3 on for this character (it loads after us). ticked /
-- unticked: its box on the Addons page (db.addonSupportOff.totalRP3), in the
-- saved settings as the game gives them: not there as our files load, in
-- at our ADDON_LOADED.
-- Each cell: the row in the Names grid (ns.NAME_GROUPS), in the unit rows
-- (ns.UNIT_NAME_ROWS), ns.TRP3_NAMES_ON: "listed" / "none", "true" / "false".

local client = arg and arg[1] or "forever"
local enabled = not (arg and arg[2] == "off")
local ticked = not (arg and arg[3] == "unticked")

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow)
	rawset(C_AddOns, "GetAddOnEnableState", function(name, character)
		if character ~= nil then return 0 end
		return (enabled and name == "totalRP3") and 2 or 0
	end)
	rawset(C_AddOns, "IsAddOnLoadable", function(name) return enabled and name == "totalRP3" end)
	rawset(C_AddOns, "IsAddOnLoaded", function() return false end)
	-- (The saved settings come in just before our ADDON_LOADED, as the game's:
	-- a frame made first is told first.)
	local saved = wow.CreateFrame("Frame")
	saved:RegisterEvent("ADDON_LOADED")
	saved:SetScript("OnEvent", function()
		if rawget(_G, "CinematicDB") == nil then
			rawset(_G, "CinematicDB", { addonSupportOff = { totalRP3 = not ticked or nil } })
		end
	end)
end)

local function Has(list, key)
	for _, each in ipairs(list or {}) do
		if each == key or (type(each) == "table" and each.key == key) then return "listed" end
	end
	return "none"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "trp3-row",
	fixed = { client = client, trp3 = enabled and "on" or "off", box = ticked and "ticked" or "unticked" },
	dims = { { "part", { "names-grid", "unit-rows", "on" } } },
	cell = function(c)
		if c.part == "names-grid" then return Has(ns.NAME_GROUPS, "TRP3Players") end
		if c.part == "unit-rows" then return Has(ns.UNIT_NAME_ROWS, "TRP3Players") end
		return tostring(ns.TRP3_NAMES_ON)
	end,
	pins = {
		-- (Off, or its box unticked: no row.)
		{ "", "none" },
		{ "part=on", "false" },
		-- (On for this character and its box ticked: the row.)
		{ "trp3=on box=ticked", "listed" },
		{ "trp3=on box=ticked part=on", "true" },
	},
})
