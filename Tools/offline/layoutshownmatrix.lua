-- A part's own switch on Nameplates > Style (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-11-26-layout-shown-rows.md):
--   python -I Tools/offline/run.py Tools/offline/layoutshownmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/layoutshownmatrix.lua forever --base <ref>
-- A part's switch (the level box here) is styleOver_platePart*, the Style hub's Overrides tab's setting, read
-- by ns.StyleOverride only while its own gate is open (the addon, Style, the Overrides tab and its Nameplates
-- tab on). It was the Layout tab's Shown row (All plates only) till the plate became the menu (2026-12); now
-- each kind of plate has its own too (db.plateTypes). The states: the kind (All plates, or Hostile), Layout's
-- switch (nothing to do with it), the Overrides' gate; the action: the switch as drawn, a click, Reset page
-- with the part off.
-- The rule: greyed while the Overrides won't use it, whatever Layout's switch says; a click on Hostile leaves
-- All plates' alone; Reset page puts every part back.

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local page = dofile("Tools/offline/platepage_drive.lua")(ns)
local db = ns.db
local KEY = "styleOver_platePartLevel"
local TAB = "tabOn:Style Overrides:4"
local SWITCHES = { "enabled", "styleGeneral", "handlePlateStyle", "plateLayout", "styleOverrides", TAB }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "layout-shown-" .. client,
	fixed = { client = client },
	dims = {
		{ "variant", { "all", "hostile" } },
		{ "layout", { "on", "off" } },
		{ "gate", { "open", "taboff", "pageoff", "styleoff", "addonoff" } },
		{ "action", { "row", "click", "resetpage" } },
	},
	cell = function(c)
		if not page then error("no page in this code") end
		local was = {}
		for _, k in ipairs(SWITCHES) do was[k] = db[k] end
		db.enabled, db.styleGeneral, db.handlePlateStyle, db.styleOverrides, db[TAB] = true, true, true, true, true
		db.plateLayout = c.layout == "on"
		if c.gate == "taboff" then db[TAB] = false
		elseif c.gate == "pageoff" then db.styleOverrides = false
		elseif c.gate == "styleoff" then db.styleGeneral = false
		elseif c.gate == "addonoff" then db.enabled = false end
		db[KEY], db.plateTypes = nil, nil
		local out
		local ok, err = pcall(function()
			page.Edit(c.variant)
			page.Select("level")
			local switch = page.P.pages.level.head.switch
			if c.action == "row" then
				local enabled
				rawset(switch, "SetEnabled", function(_, on) enabled = on end)
				page.P.Draw()
				rawset(switch, "SetEnabled", nil)
				out = ("shown=%s greyed=%s"):format(switch:IsShown() and "yes" or "no", enabled == false and "yes" or "no")
			elseif c.action == "click" then
				page.P.TurnPart("level", c.variant)
				local own = db.plateTypes and db.plateTypes.hostile and db.plateTypes.hostile[KEY]
				out = ("all=%s hostile=%s"):format(tostring(db[KEY]), tostring(own))
			else
				db[KEY] = "hide"
				local data
				local show = _G.StaticPopup_Show
				rawset(_G, "StaticPopup_Show", function(_, _, _, d) data = d end)
				local click = page.P.canvas.resetButton and page.P.canvas.resetButton:GetScript("OnClick")
				if click then click(page.P.canvas.resetButton) end
				rawset(_G, "StaticPopup_Show", show)
				if not data then out = "no-reset-page" return end
				StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, data)
				out = db[KEY] == "hide" and "kept" or "reset"
			end
		end)
		for _, k in ipairs(SWITCHES) do db[k] = was[k] end
		db[KEY], db.plateTypes = nil, nil
		if not ok then return "error: " .. tostring(err) end
		return out
	end,
	pins = {
		{ "action=row", "shown=yes greyed=yes" },
		{ "action=row gate=open", "shown=yes greyed=no" },
		{ "action=click variant=all", "all=hide hostile=nil" },
		{ "action=click variant=hostile", "all=nil hostile=hide" },
		{ "action=resetpage", "reset" },
	},
})
