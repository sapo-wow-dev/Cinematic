-- /cine debug foldertabs: the folder tabs' picked card and the switch inside it
-- (Options.lua ns.FolderTabs, 2026-12-16). Hands off: it opens pages, picks tabs
-- and clicks the switch itself, and puts every tab back as it was. Steps:
--   1 pages   per page: the tab a click picks is drawn as a card (clip + round
--             shape, flat lines gone); a tab with a switch of its own shows it
--             only while picked, inside the tab and clear of the name; the
--             switch's click flips the tab's state like a right-click and a
--             second click puts it back; picked height 24; a tab no longer
--             picked is flat again with no switch. A shot per switch tab.
-- Into CinematicDB.folderTabsTestLog. Dev copy only.
local _, ns = ...

local PAGES = { "Nameplates", "Heal Vision", "Camera Settings" }
local MAX_ROWS, MAX_TABS = 3, 4 -- (per page: enough to cover the flip tabs, short)

-- One picked tab's checks (its page decides which tab a click picks: Show may open Advanced).
local function CheckTab(r, tabs, i, name, panel)
	local tab = tabs[i]
	local switches = 0
	r:Verdict(tab.clip ~= nil and tab.clip:IsShown() and tab.shape ~= nil and not tab.left:IsShown(),
		name .. ": picked, drawn as a card")
	if not ns.noRealLayout then
		r:Verdict(math.abs(tab:GetHeight() - (ns.FOLDER_TAB_HEIGHT + 4)) < 0.5,
			name .. ": picked height " .. (ns.FOLDER_TAB_HEIGHT + 4) .. " (is " .. tab:GetHeight() .. ")")
	end
	if tab.IsOff then
		switches = 1
		local sw = tab.switch
		r:Verdict(sw ~= nil and sw:IsShown(), name .. ": its switch is shown while picked")
		if sw and sw:IsShown() then
			-- (Offline stand-ins have no layout: the geometry is judged in game only.)
			if not ns.noRealLayout then
				local inside = sw:GetLeft() >= tab:GetLeft() and sw:GetRight() <= tab:GetRight()
					and sw:GetTop() <= tab:GetTop() and sw:GetBottom() >= tab:GetBottom()
				local text = tab.label
				local clear = text:GetStringWidth() > 0 and text:GetLeft() + text:GetStringWidth() <= sw:GetLeft() + 0.5
				r:Verdict(inside, name .. ": the switch is inside the tab")
				r:Verdict(clear, name .. ": the name ends before the switch")
			end
			-- (The switch does what a right-click does: whatever the right-click does here, the
			-- switch does too, and a tab the game won't flip (its setting greyed) stays as it is.)
			local before = tab.IsOff()
			tab:Flip()
			r:Sleep(0.2)
			local viaRight = tab.IsOff()
			if viaRight ~= before then tab:Flip() end
			r:Sleep(0.2)
			r:Verdict(tab.IsOff() == before, name .. ": the right-click's flip put back")
			sw:Click()
			r:Sleep(0.2)
			r:Verdict(tab.IsOff() == viaRight, name .. ": the switch's click did what the right-click did ("
				.. (viaRight ~= before and "flipped it" or "it can't flip here") .. ", off was " .. tostring(before) .. ")")
			if tab.IsOff() ~= before then sw:Click() end
			r:Sleep(0.2)
			r:Verdict(tab.IsOff() == before, name .. ": and put back")
			r:Shot(name, { behind = panel })
		end
	else
		r:Verdict(not (tab.switch and tab.switch:IsShown()), name .. ": no switch of its own, none shown")
	end
	return switches
end

ns.TestKit.Define({
	name = "foldertabs",
	key = "folderTabsTest",
	title = "Folder tabs: card and switch",
	about = "the picked folder tab as a card with its on/off switch inside: shown, placed, flips and puts back",
	cineMode = false,
	files = { "Options.lua" },
	context = function() return "pages: " .. table.concat(PAGES, ", ") end,
	steps = {
		{ key = "pages", title = "each page's folder tabs", run = function(r)
			local panel = _G.SettingsPanel or UIParent
			local pages, switches = 0, 0
			for _, page in ipairs(PAGES) do
				local ok, err = pcall(ns.OpenOptions, page)
				r:Sleep(1)
				if not ok then
					r:Log(page .. ": would not open: " .. tostring(err))
				else
					pages = pages + 1
					local rows = 0
					for _, row in ipairs(ns.tabRows or {}) do
						local tabs = row.tabs
						if tabs and row.parent and row.parent:IsVisible() and rows < MAX_ROWS then
							rows = rows + 1
							local was = tabs.picked
							local done, checked = {}, 0
							for _, clicked in ipairs(tabs) do
								if checked < MAX_TABS and clicked:IsShown() then
									clicked:Click("LeftButton") -- (a pick, as a player's click)
									r:Sleep(0.2)
									local i = tabs.picked
									if i and tabs[i] and not done[i] then
										done[i] = true
										checked = checked + 1
										local name = ("%s row %d tab %q"):format(page, rows, tostring(row.labels[i]))
										switches = switches + CheckTab(r, tabs, i, name, panel)
										-- another tab picked: this one is flat again, its switch gone
										for j, other in ipairs(tabs) do
											if j ~= i and other:IsShown() and not done[j] then
												other:Click("LeftButton")
												r:Sleep(0.1)
												if tabs.picked ~= i then
													local tab = tabs[i]
													r:Verdict(not (tab.switch and tab.switch:IsShown()) and tab.left:IsShown()
														and not (tab.clip and tab.clip:IsShown()),
														name .. ": not picked any more, flat with no switch")
												end
												break
											end
										end
									end
								end
							end
							if was and tabs[was] then tabs[was]:Click("LeftButton") end
						end
					end
					r:Log(("%s: %d row(s) of folder tabs checked"):format(page, rows))
				end
			end
			r:Verdict(pages > 0, pages .. " of " .. #PAGES .. " pages opened")
			if switches == 0 then r:Skip("no folder tab with a switch of its own was on those pages") end
		end },
		-- A tab's switch and an in-page switch for the same key shown together, and the style palette
		-- by a HUD heading (the user 2026-12-16): the same scan as Tools/offline/tabswitchdupes.lua, on
		-- what is on screen. The HUD page at each sub-tab (Unit frames, Cast bar, Highlight) and the
		-- Cameras page, where the twins were; a shot of each, behind the Settings window.
		{ key = "twins", title = "no second switch next to a tab's, no palette by a heading", run = function(r)
			if ns.noRealLayout then return r:Skip("offline the stand-in shows everything: Tools/offline/tabswitchdupes.lua scans it there") end
			local panel = _G.SettingsPanel or UIParent
			local function Twins()
				local keys = {}
				for _, row in ipairs(ns.tabRows or {}) do
					if row.parent and row.parent:IsVisible() then
						for _, tab in ipairs(row.tabs or {}) do
							local key = tab.IsOff and ns.TabSwitchKey(tab)
							if tab:IsVisible() and key then keys[key] = true end
						end
					end
				end
				local twins, tabSwitches = {}, 0
				for _ in pairs(keys) do tabSwitches = tabSwitches + 1 end
				for _, switch in pairs(ns.pageSwitches or {}) do
					if switch.header and switch.header:IsVisible() and keys[switch.key] then twins[#twins + 1] = tostring(switch.key) end
				end
				local palettes = {}
				for _, icon in ipairs(ns.allLinkIcons or {}) do
					if icon.linkKind == "style" and icon:IsVisible() and type(icon.linkPage) == "string" then
						palettes[#palettes + 1] = icon.linkPage
					end
				end
				return twins, palettes, tabSwitches
			end
			-- (Every HUD section, each opened as its own icon's page does, and the Cameras page.)
			local places = { { "Cameras" } }
			for _, key in ipairs({ "units", "playercast", "highlight", "prd", "bars", "buffs", "combat", "cdm", "swingtimer",
				"chat", "interface", "minimap", "quests", "party", "raid", "rsparty", "other" }) do
				places[#places + 1] = { "HUD:units", key }
			end
			for _, place in ipairs(places) do
				local ok = pcall(ns.OpenOptions, place[1])
				r:Sleep(0.8)
				if ok and place[2] and ns.OpenFramesSection then
					pcall(ns.OpenFramesSection, place[2])
					r:Sleep(0.8)
				end
				local name = place[1] .. (place[2] and (" > " .. place[2]) or "")
				if not ok then
					r:Skip(name .. ": would not open")
				else
					local twins, palettes, tabSwitches = Twins()
					r:Verdict(#twins == 0 and #palettes == 0,
						("%s: %d tab switch(es) on screen, in-page twins: %s, style palettes: %s"):format(name, tabSwitches,
						#twins > 0 and table.concat(twins, ", ") or "none", #palettes > 0 and table.concat(palettes, ", ") or "none"))
					r:Shot(name, { behind = panel })
				end
			end
		end },
		-- The Cooldown Manager's bar tabs (the user 2026-12-16: the picked tab "Utility" read "U" under its
		-- switch): each pick lists the spells again, which runs the tab warning; every picked tab must keep
		-- its switch's room and its name left of the switch. A shot of each.
		{ key = "cdmbars", title = "Cooldown Manager bar tabs: name clear of the switch", run = function(r)
			if ns.noRealLayout then return r:Skip("offline the stand-in has no layout: Tools/offline/foldertabwidth.lua checks the width there") end
			local panel = _G.SettingsPanel or UIParent
			local ok = pcall(ns.OpenOptions, "Cooldown Manager")
			r:Sleep(1)
			if not ok then return r:Skip("Cooldown Manager page would not open") end
			local row
			for _, each in ipairs(ns.tabRows or {}) do
				if each.parent and each.parent:IsVisible() and each.tabs and each.labels then
					for _, label in ipairs(each.labels) do
						if label == "Utility" then row = each end
					end
				end
			end
			if not row then return r:Skip("no bar tabs on screen (the Cooldown Manager lists no spells here)") end
			local tabs, checked = row.tabs, 0
			for i, tab in ipairs(tabs) do
				if tab:IsShown() then
					tab:Click("LeftButton")
					r:Sleep(0.4)
					local name = ("bar tab %q"):format(tostring(row.labels[i]))
					local sw = tab.switch
					r:Verdict(tabs.picked == i and sw ~= nil and sw:IsShown(), name .. ": picked, its switch is shown")
					if sw and sw:IsShown() then
						checked = checked + 1
						local text = tab.label
						local textEnd = text:GetLeft() + text:GetStringWidth()
						r:Verdict(text:GetStringWidth() > 0 and textEnd <= sw:GetLeft() + 0.5,
							("%s: the name ends before the switch (name ends %.0f, switch starts %.0f)"):format(name, textEnd, sw:GetLeft()))
						r:Verdict(sw:GetLeft() >= tab:GetLeft() and sw:GetRight() <= tab:GetRight(), name .. ": the switch is inside the tab")
						r:Shot("cdm " .. tostring(row.labels[i]), { behind = panel })
					end
				end
			end
			r:Verdict(checked > 0, checked .. " bar tab(s) checked")
		end },
	},
})
