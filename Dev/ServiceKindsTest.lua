-- /cine debug servicekinds: Service NPCs' Kinds as one dropdown of ticks, in game
-- (2026-12-18; offline: Tools/offline/servicekindsmenu.lua). Hands off, nothing to do.
--   1 names   Names > Friendly NPCs: the dropdown is there and shown, beside its Kinds label,
--             covers nothing on the page, shows the ticked kinds; a tick set through it saves
--             the kind's key; a shot of the page
--   2 plates  the same on Nameplates > Friendly's Service NPCs row (its own copy)
--   3 menu    the menu opened: its rows read (headings, ticks, indented sub-ticks); a shot
-- Into CinematicDB.serviceKindsTestLog. Dev copy only.
local _, ns = ...

local KEYS = { "Vendor", "Trainer", "ClassOnly" }

-- One copy: its page opened by one of its settings' keys, the dropdown found, checked.
local function Copy(r, prefix, where)
	local opened = ns.OpenSettingByKey(prefix .. "Vendor")
	r:Verdict(opened and true or false, where .. ": /cine find lands on the kinds (" .. tostring(opened) .. ")")
	r:Sleep(1)
	local menu = ns.serviceKindsMenus and ns.serviceKindsMenus[prefix]
	r:Verdict(menu ~= nil and menu.TickSet ~= nil, where .. ": Kinds is a dropdown of ticks")
	if not (menu and menu.TickSet) then return end
	r:Verdict(menu:IsVisible(), where .. ": the dropdown is on screen")
	local panel = _G.SettingsPanel or UIParent
	local hits = r:Overlaps(menu, panel)
	r:Log(where .. " overlaps: " .. (#hits == 0 and "none" or table.concat(hits, ", ")))
	r:Verdict(#hits == 0, where .. ": nothing over the dropdown")
	local width = menu:GetWidth()
	r:Verdict(width and width >= 150, where .. ": it is wide enough to read (" .. tostring(width) .. ")")
	-- (The kinds' own settings, put back as they were after.)
	local was = {}
	for _, key in ipairs(KEYS) do was[key] = ns.db[prefix .. key] end
	local labels = menu.TickLabels()
	r:Log(where .. " ticks: " .. table.concat(labels, " | "))
	for i, label in ipairs(labels) do
		if label == ns.L["Trainers"] then
			menu.TickSet(i, true)
			r:Verdict(ns.db[prefix .. "Trainer"] == true, where .. ": ticking Trainers saves " .. prefix .. "Trainer")
		end
	end
	-- All / None: every kind ticked, then none (its menu button runs the same call).
	-- (From none ticked, whatever the player had: a copy with every kind ticked would clear.)
	for _, key in ipairs(KEYS) do ns.db[prefix .. key] = false end
	menu.ToggleAll()
	local ticked = menu.TickShown()
	r:Verdict(ticked:find(ns.L["Vendors"], 1, true) and ticked:find(ns.L["Professions"], 1, true) and true or false,
		where .. ": All / None ticks every kind (" .. ticked .. ")")
	menu.ToggleAll()
	r:Verdict(menu.TickShown() == ns.L["None"], where .. ": All / None again clears them (" .. menu.TickShown() .. ")")
	for i, label in ipairs(labels) do
		if label == ns.L["Trainers"] then menu.TickSet(i, true) end
	end
	r:Log(where .. " shows: " .. menu.TickShown())
	r:Shot(where .. ": the Kinds dropdown", { behind = menu })
	for _, key in ipairs(KEYS) do ns.db[prefix .. key] = was[key] end
	if ns.ServiceKindsChanged then ns.ServiceKindsChanged() end
	if ns.RefreshAllPlates then ns.RefreshAllPlates() end
	return menu
end

ns.TestKit.Define({
	name = "servicekinds",
	key = "serviceKindsTest",
	title = "Service NPCs Kinds dropdown",
	about = "Names > Friendly NPCs and Nameplates > Friendly's Service NPCs row: Kinds as one dropdown of ticks, grouped, sub-ticks indented",
	gamepad = false,
	files = { "Options.lua" },
	context = function() return "service kinds dropdown, both copies" end,
	steps = {
		{ key = "names", title = "Names > Friendly NPCs", handsOff = true, run = function(r)
			Copy(r, "nameService", "Names")
		end },
		{ key = "plates", title = "Nameplates > Friendly, Service NPCs row", handsOff = true, run = function(r)
			Copy(r, "plateService", "Nameplates")
		end },
		{ key = "menu", title = "the menu opened", handsOff = true, run = function(r)
			ns.OpenSettingByKey("nameServiceVendor")
			r:Sleep(1)
			local menu = ns.serviceKindsMenus and ns.serviceKindsMenus.nameService
			if not menu then return r:Skip("no dropdown on this client") end
			if menu.OpenMenu then menu:OpenMenu() end
			r:Sleep(1)
			r:Shot("the Kinds menu open: headings, ticks, Your class only indented under Trainers")
			if menu.CloseMenu then menu:CloseMenu() end
			ns.TestKit.CloseSettings()
		end },
	},
})
