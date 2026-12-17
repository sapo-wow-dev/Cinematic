-- /cine debug overview: the Overview page (UI/OverviewPage.lua, 2026-12-17,
-- Tools/menu-simplify-plan.md): the Cinematic page's first tab, a CineMode card
-- and a tile each for Interface, Camera, Atmosphere and Visions. Nothing to do:
-- it opens the page and says DONE. Steps:
--   1 page   Overview tab picked (ns.OpenCineModeOverview): shown, no line in the
--            left list, the CineMode card and a tile each (Interface, Camera,
--            Atmosphere, Visions) made; each row's Off/On painted as its page's
--            switch is (ns.PageSwitchOff); a shot (PASS/FAIL)
--   2 flip   a row of a free page (one not held by its hub's General switch)
--            pressed: its page's switch follows and nothing else saved changes;
--            pressed back; a shot of each
--   3 open   "Open »" on a tile and a row's name: each opens its page and the
--            Overview goes (PASS/FAIL)
-- Offline twin: Tools/offline/overview.lua. Ledger: Tools/tests/overview-page.md.
-- Into CinematicDB.overviewTest. Dev copy only.
local _, ns = ...

local function Snapshot()
	local copy = {}
	for key, value in pairs(ns.GetDB()) do copy[key] = value end
	return copy
end
local function Changed(a, b)
	local list = {}
	for key, value in pairs(b) do
		if a[key] ~= value then list[#list + 1] = key end
	end
	for key in pairs(a) do
		if b[key] == nil then list[#list + 1] = key end
	end
	table.sort(list)
	return list
end

-- The Overview tab's body, once the Cinematic page has made it (nil before).
local function OverviewBody()
	local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
	return main and main.hubLists and main.hubLists[1]
end

-- The tiles' first row of a page nobody holds (nil: none this client has).
local function FreeRow(canvas)
	for _, tile in ipairs(canvas.overviewTiles or {}) do
		for _, row in ipairs(tile.rows) do
			local state = row.state
			if state and not state.held and not state.fixed and state.hasSwitch then return tile, row end
		end
	end
end

ns.TestKit.Define({
	name = "overview",
	key = "overviewTest",
	title = "Overview page",
	about = "Opens Cinematic > Overview: its card and tiles, a row flipped and put back, Open » and a name. Nothing to do",
	gamepad = false, -- (the mouse's settings window)
	steps = {
		{ key = "page", title = "Overview opened: first line, card, four tiles", run = function(r)
			local L = ns.L
			if not (ns.OpenOptions and ns.MakeOverviewInto and ns.OpenCineModeOverview) then return r:Fail("no ns.OpenOptions or Overview tab") end
			pcall(ns.OpenCineModeOverview)
			r:Sleep(1)
			local canvas = OverviewBody()
			r:Verdict(canvas ~= nil and canvas:IsVisible(), ("the page is %s"):format(canvas and (canvas:IsVisible() and "shown" or "NOT SHOWN") or "NOT MADE"))
			if not canvas then return end
			local root = ns.settingsCategory
			local first
			for _, c in ipairs(root and root.GetSubcategories and root:GetSubcategories() or {}) do
				first = first or (c.GetName and c:GetName() or c.name)
			end
			r:Verdict(first ~= L["Overview"], ("no Overview line under Cinematic: the first is %s"):format(tostring(first)))
			local tiles = canvas.overviewTiles or {}
			r:Verdict(#tiles >= 3 and canvas.overviewCard ~= nil, ("the card and %d tiles made (3 or more wanted)"):format(#tiles))
			local wrong = {}
			for _, tile in ipairs(tiles) do
				for _, row in ipairs(tile.rows) do
					local state = row.state
					local want = state and state.on and not state.held and not ns.PageSwitchOff(row.name) or false
					if not state or row.segment.painted ~= want then wrong[#wrong + 1] = row.name end
				end
			end
			r:Verdict(#wrong == 0, ("every row painted as its page's switch is: %s"):format(#wrong == 0 and "yes" or table.concat(wrong, ", ")))
			r:Shot("the Overview page", { behind = SettingsPanel })
		end },
		{ key = "flip", title = "A row flipped and put back", run = function(r)
			pcall(ns.OpenCineModeOverview) -- (alone, step 1 hasn't opened it)
			r:Sleep(1)
			local canvas = OverviewBody()
			if not canvas then return r:Fail("no Overview page") end
			local _, row = FreeRow(canvas)
			if not row then return r:Skip("no row of a free page here (all held)") end
			local was = ns.PageSwitchOff(row.name)
			-- (The page's own switch first, for the saved keys it moves; a page's
			-- switch may be several keys, so the row must move the same set.)
			local snap = Snapshot()
			ns.FlipPageSwitch(row.name)
			r:Sleep(0.3)
			local want = Changed(snap, Snapshot())
			ns.FlipPageSwitch(row.name)
			r:Sleep(0.3)
			r:Verdict(ns.PageSwitchOff(row.name) == was, ("%s: its own switch flipped and put back"):format(row.name))
			snap = Snapshot()
			row.segment:GetScript("OnClick")(row.segment) -- (its switch: a click flips it)
			r:Sleep(0.5)
			local changed = Changed(snap, Snapshot())
			r:Verdict(ns.PageSwitchOff(row.name) == not was and table.concat(changed, ",") == table.concat(want, ","),
				("%s's row: the page's switch %s, saved changes %s (the page's own switch: %s)"):format(row.name,
				ns.PageSwitchOff(row.name) == not was and "followed" or "DID NOT FOLLOW",
				#changed == 0 and "none" or table.concat(changed, ","), #want == 0 and "none" or table.concat(want, ",")))
			r:Shot(("%s flipped"):format(row.name), { behind = SettingsPanel })
			row.segment:GetScript("OnClick")(row.segment)
			r:Sleep(0.5)
			r:Verdict(ns.PageSwitchOff(row.name) == was, ("%s put back"):format(row.name))
			local cine = canvas.overviewCine
			r:Verdict(cine ~= nil and cine.switch.painted == (ns.IsCineModeOn() and true or false),
				("the CineMode card's switch painted for CineMode %s"):format(ns.IsCineModeOn() and "on" or "off"))
		end },
		{ key = "open", title = "Open » and a row's name", run = function(r)
			pcall(ns.OpenCineModeOverview)
			r:Sleep(1)
			local canvas = OverviewBody()
			if not canvas then return r:Fail("no Overview page") end
			local tile = canvas.overviewTiles and canvas.overviewTiles[2] or canvas.overviewTiles and canvas.overviewTiles[1]
			if not tile then return r:Fail("no tile") end
			tile.open:GetScript("OnClick")(tile.open)
			r:Sleep(1)
			r:Verdict(not canvas:IsVisible(), ("%s's Open »: the Overview went, its hub opened (%s)"):format(tile.def.label,
				canvas:IsVisible() and "STILL SHOWN" or "gone"))
			r:Shot(("%s opened from Open »"):format(tile.def.label), { behind = SettingsPanel })
			pcall(ns.OpenCineModeOverview)
			r:Sleep(1)
			local row = tile.rows[1]
			if row then
				row.goes:GetScript("OnClick")(row.goes)
				r:Sleep(1)
				r:Verdict(not canvas:IsVisible(), ("%s's name: its page opened, the Overview went"):format(row.name))
			end
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
	},
})
