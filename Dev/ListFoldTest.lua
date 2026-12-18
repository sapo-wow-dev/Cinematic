-- /cine debug listfold [steps]: our settings' left list (Options.lua Fold,
-- menu.FoldBeforeClick). On the test kit (Dev/TestKit.lua) since 2026-11-21.
-- Steps 1-4 need nothing from you: the test opens the settings and clicks the
-- lines itself (button:Click, which runs the line's PreClick and OnClick as a
-- mouse click does).
--   1 open      settings opened at Profiles (the game's OpenToCategory); Style
--               and a group line under it with lines of its own (Interface)
--               found; our lines' PreClick hooked (PASS/FAIL)
--   2 control   our PreClick off (ns.testNoFoldBeforeClick): the game's click
--               alone on folded Style marks it open and draws none of its
--               lines (the bug of 2026-11-21, rule
--               settings.categorylist.pick-redraws-only-if-open) (PASS/FAIL)
--   3 clicks    our PreClick on, three rounds: Profiles, Style (its lines
--               drawn), the group line (its lines drawn); then Profiles folds
--               both away (PASS/FAIL), a screenshot of the list
--   sections    Interface then Camera clicked: Interface folds; Camera then
--               Interface: Camera folds (2026-12-06) (PASS/FAIL)
--   5 hubline   Addons, Loaded, Addons clicked: Addons shows General again,
--               not Loaded (2026-12-06) (PASS/FAIL)
--   guides      Interface > its group > a page clicked: guide lines drawn, the
--               path to the page bright with a rounded turn, Interface and the
--               group labels gold (still after a hover), a shot (2026-12-06)
--   tint        Visions, Addons, Profiles clicked: every line's label gold only
--               on the lit path (or a top line), at once and after hover; whether
--               the game's SetFontObject keeps a set color (INFO) (2026-12-07)
--   close       the settings closed; the left list's tainted fields before and
--               after the clicks said (our clicks are addon code: INFO)
-- Then: the list never made again in a fight (2041 yellow "Interface
-- action failed" lines in one fight, 2026-11-20). You start a fight and end it:
--   7 calm      pages in three hubs picked out of a fight: nothing blocked
--   8 fight     waits for you to start a fight (no time limit)
--   9 made      the list made again once by hand in the fight: how many lines
--               it blocks, to show the trigger is live (INFO, blocks on purpose)
--  10 picks     the same pages picked 6 times in the fight: list never made
--               again, the fold waiting for the end (PASS/FAIL)
--  11 after     waits for the fight to end: the waiting fold done (PASS/FAIL)
-- Into CinematicDB.listFoldTestLog. Dev copy only.
local _, ns = ...

local L = ns.L or {}
-- (Interface, Visions and Style hubs in turn, two pages a hub: each pick a new page there.)
local PAGES = { "Chat", "Card Vision", "Style General", "Nameplates", "Death Vision", "Style Themes" }

local made = 0 -- (times the game's list was made)
local listFoldOldLog -- (the tint step: ns.Log before its hook, { fn }, put back by it or by finish)
local hooked
local function List()
	local panel = _G.SettingsPanel
	return panel and panel.GetCategoryList and panel:GetCategoryList()
end
local function Hook()
	local list = List()
	if hooked or not (list and list.CreateCategories) then return end
	hooked = true
	hooksecurefunc(list, "CreateCategories", function() made = made + 1 end)
end

local function CategoryOfData(data)
	local d = type(data) == "table" and data.data
	return type(d) == "table" and d.category or nil
end
-- (Is category a line in the list? Its data, from the data provider: all lines, scrolled to or not.)
local function DataOf(category)
	local list = List()
	local box = list and list.ScrollBox
	local provider = box and box.GetDataProvider and box:GetDataProvider()
	local found
	if provider and provider.ForEach then
		provider:ForEach(function(data) if CategoryOfData(data) == category then found = data end end)
	end
	return found
end
local function Drawn(category) return category ~= nil and DataOf(category) ~= nil end
local function ButtonOf(category)
	local box = List() and List().ScrollBox
	local found
	if box and box.ForEachFrame then
		box:ForEachFrame(function(button)
			local data = button.GetElementData and button:GetElementData()
			if CategoryOfData(data) == category then found = button end
		end)
	end
	return found
end
local function NameOf(category) return category and (category.GetName and category:GetName() or category.name) or "nil" end
local function Open(category) return category ~= nil and (category.IsExpanded and category:IsExpanded() or category.expanded) and true or false end
local function Child(parent, name)
	for _, c in ipairs(parent and parent.GetSubcategories and parent:GetSubcategories() or {}) do
		if NameOf(c) == name then return c end
	end
end
local function Kids(c) return c and c.GetSubcategories and c:GetSubcategories() or {} end

-- The lines the click steps use, found once.
local lines = {}
local function Find()
	local root = ns.settingsCategory
	lines.root = root
	lines.page = Child(root, L["Profiles"] or "Profiles")
	-- (Profiles left the top lines, 2026-12-08: else the first top line with
	-- none under it.)
	for _, top in ipairs(Kids(root)) do
		if not lines.page and #Kids(top) == 0 then lines.page = top end
	end
	-- (Style's once; Style left the top lines, 2026-12: the first top line
	-- with a group line that has lines of its own, Interface > Combat.)
	lines.style, lines.group = nil, nil
	for _, top in ipairs(Kids(root)) do
		for _, c in ipairs(Kids(top)) do
			if not lines.group and #Kids(c) > 0 then lines.style, lines.group = top, c end
		end
	end
	return lines.style and lines.page and lines.group
end

-- A click on a line, as a mouse click (PreClick, then OnClick). Scrolled to first if need be.
local function Click(r, category, label)
	local button = ButtonOf(category)
	if not button then
		local data = DataOf(category)
		local box = List() and List().ScrollBox
		if data and box and box.ScrollToElementData then pcall(box.ScrollToElementData, box, data) end
		r:Sleep(0.3)
		button = ButtonOf(category)
	end
	if not button then
		r:Log(("  click %s: no line drawn for it"):format(label))
		return false
	end
	local made0 = made
	button:Click("LeftButton")
	r:Sleep(0.4)
	r:Log(("  clicked %s (%s): open %s, list made %d time(s)"):format(label, NameOf(category), tostring(Open(category)),
		made - made0))
	return true
end

local function TaintCount()
	if not ns.SettingsTaintScan then return nil end
	-- (label, none shown, said nowhere: FavLinesTest.lua's call; with none it errored, run 1)
	local ok, total, places = pcall(ns.SettingsTaintScan, "listfold", 0, function() end)
	if not ok then return nil end
	return type(places) == "table" and places["SettingsPanel.CategoryList"] or total
end

local function Pick(r, times)
	for _ = 1, times do
		r.picked = (r.picked or 0) + 1
		local name = PAGES[(r.picked - 1) % #PAGES + 1]
		local ok, hub = pcall(ns.ShowHubPage, name)
		if not ok or not hub then r:Log(("  %s: not picked (%s)"):format(name, tostring(hub))) end
	end
end

ns.TestKit.Define({
	name = "listfold",
	key = "listFoldTest",
	title = "Left list test",
	about = "settings left list: group lines open on every click, a line clicked again opens its page (1-10, nothing to do; 7 the mark where the open section ends); never made again in a fight (11-14)",
	needs = "An enemy or training dummy to fight",
	gamepad = false,
	context = function()
		return ("left list: %s, gamepad UI %s"):format(List() and "found" or "NOT found",
			_G.SmartNavigation and "there" or "not there")
	end,
	finish = function()
		ns.testNoFoldBeforeClick = nil
		if listFoldOldLog then ns.Log, listFoldOldLog = listFoldOldLog[1], nil end -- (the tint step's log hook)
	end,
	steps = {
		{ key = "open", title = "settings opened, lines found", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: start it out of one") end
			Hook()
			r.taint0 = TaintCount()
			ns.OpenOptions("Profiles")
			r:Sleep(1)
			local found = Find()
			r:Fields("lines", {
				style = function() return NameOf(lines.style) end,
				group = function() return NameOf(lines.group) end,
				groupLines = function() return #Kids(lines.group) end,
				page = function() return NameOf(lines.page) end,
				shown = function() return _G.SettingsPanel and _G.SettingsPanel:IsShown() end,
			})
			r:Verdict(found ~= nil and List() ~= nil, "Style, a group line under it and Profiles found")
			-- (Our lines hooked as the arrows are painted, a few times a second.)
			local hookedLine = false
			local box = List() and List().ScrollBox
			if box and box.ForEachFrame then
				box:ForEachFrame(function(button) if button.cineFoldHooked then hookedLine = true end end)
			end
			r:Verdict(hookedLine, "our lines have the fold PreClick: " .. tostring(hookedLine))
		end },
		{ key = "control", title = "control: the game's click alone", run = function(r)
			if not lines.style then return r:Skip("lines not found (step 1)") end
			-- (Profiles clicked with the fix on: Style folded and its lines really gone first.)
			Click(r, lines.page, "Profiles")
			local wasOpen = Open(lines.style) or Drawn(lines.group)
			ns.testNoFoldBeforeClick = true
			Click(r, lines.style, "Style")
			local open, shown = Open(lines.style), Drawn(lines.group)
			ns.testNoFoldBeforeClick = nil
			r:Shot("control: Style clicked, no fold PreClick", { behind = _G.SettingsPanel })
			r:Verdict(not wasOpen and open and not shown,
				("the game's click alone: Style folded (lines gone) before %s, open after %s, its lines drawn %s (the bug: open, not drawn)")
					:format(tostring(not wasOpen), tostring(open), tostring(shown)))
		end },
		{ key = "clicks", title = "the lines clicked, three rounds", run = function(r)
			if not lines.style then return r:Skip("lines not found (step 1)") end
			local first = Kids(lines.group)[1]
			for round = 1, 3 do
				Click(r, lines.page, "Profiles")
				local folded = not Drawn(lines.group)
				Click(r, lines.style, "Style")
				local styleShown = Drawn(lines.group)
				Click(r, lines.group, NameOf(lines.group))
				local groupShown = Drawn(first)
				if round == 1 then r:Shot("Style > " .. NameOf(lines.group) .. " clicked", { behind = _G.SettingsPanel }) end
				r:Verdict(folded and styleShown and groupShown and Open(lines.group),
					("round %d: folded at Profiles %s, Style's lines drawn %s, %s's lines drawn %s"):format(round,
						tostring(folded), tostring(styleShown), NameOf(lines.group), tostring(groupShown)))
			end
			Click(r, lines.page, "Profiles")
			r:Verdict(not Drawn(lines.group) and not Drawn(first),
				("Profiles clicked after: Style's lines gone %s, the group's gone %s"):format(
					tostring(not Drawn(lines.group)), tostring(not Drawn(first))))
			-- (Cinematic's own line clicked folds them too, 2026-12-08: the user's
			-- Interface > Combat stayed open under it.)
			Click(r, lines.style, "Style")
			Click(r, lines.group, NameOf(lines.group))
			local wasShown = Drawn(first)
			Click(r, lines.root, "Cinematic")
			r:Verdict(wasShown and not Drawn(lines.group) and not Drawn(first) and Open(lines.root),
				("Cinematic clicked: %s's lines drawn before %s, gone after %s, Cinematic open %s"):format(
					NameOf(lines.group), tostring(wasShown), tostring(not Drawn(lines.group) and not Drawn(first)),
					tostring(Open(lines.root))))
		end },
		-- (2026-12-06, the user: Interface > Camera folded Interface, but Camera >
		-- Interface left Camera open: "leaving a section should close it". Every
		-- line with lines under it now folds, menu.Add.)
		{ key = "sections", title = "leaving a section folds it, both ways", run = function(r)
			local ui = Child(lines.root or ns.settingsCategory, L["Interface"] or "Interface")
			local cam = Child(lines.root or ns.settingsCategory, L["Camera"] or "Camera")
			if not (ui and cam) then return r:Skip(("Interface %s, Camera %s: not found"):format(NameOf(ui), NameOf(cam))) end
			if not (_G.SettingsPanel and _G.SettingsPanel:IsShown()) then ns.OpenOptions("Profiles"); r:Sleep(1) end
			local uiFirst, camFirst = Kids(ui)[1], Kids(cam)[1]
			Click(r, ui, "Interface")
			Click(r, cam, "Camera")
			local uiFolded, camOpen = not Open(ui) and not Drawn(uiFirst), Open(cam) and Drawn(camFirst)
			r:Verdict(uiFolded and camOpen, ("Interface > Camera: Interface folded %s, Camera open %s")
				:format(tostring(uiFolded), tostring(camOpen)))
			Click(r, ui, "Interface")
			local camFolded, uiOpen = not Open(cam) and not Drawn(camFirst), Open(ui) and Drawn(uiFirst)
			r:Shot("Camera > Interface clicked", { behind = _G.SettingsPanel })
			r:Verdict(camFolded and uiOpen, ("Camera > Interface: Camera folded %s, Interface open %s (the bug: Camera stayed open)")
				:format(tostring(camFolded), tostring(uiOpen)))
		end },
		-- (2026-12-06, the user: Addons > Loaded, then Addons clicked, and Loaded
		-- stayed: "reclicking something in the left nav should reload the page it
		-- defaults to". menu.OpenLineDefault after the game's click.)
		{ key = "hubline", title = "a hub's line clicked again opens its first page", run = function(r)
			-- (Interface > Addons since 2026-12-09: the band's line, opening the
			-- band's page, as the Addons hub's line opened General.)
			local addons = ns.TestLineCategory and ns.TestLineCategory("UI Manager/Addons")
			local loadedKey = ns.TestLineOf and ns.TestLineOf("UI Manager", "Advanced Frames")
			local loaded = loadedKey and ns.TestLineCategory(loadedKey)
			if not (addons and loaded) then return r:Skip(("Addons %s, its Loaded line %s: not found")
				:format(NameOf(addons), tostring(loadedKey))) end
			if not (_G.SettingsPanel and _G.SettingsPanel:IsShown()) then ns.OpenOptions("Profiles"); r:Sleep(1) end
			local function Shown()
				local path = ns.TestHubPath("UI Manager") or {}
				return tostring(path[#path])
			end
			local general, loadedName = L["Addons"] or "Addons", L["Loaded"] or "Loaded"
			-- (Under Interface now, folded: no line drawn to click, q83a5. Each line
			-- over it clicked open first, top down, as a player would; a click
			-- that lands on no line counted.)
			local missed = 0
			local function Down(category, label)
				local chain, up = {}, category.GetParentCategory and category:GetParentCategory()
				while up and not Drawn(category) and up ~= (lines.root or ns.settingsCategory) do
					table.insert(chain, 1, up)
					up = up.GetParentCategory and up:GetParentCategory()
				end
				for _, each in ipairs(chain) do
					if not Open(each) or not Drawn(category) then Click(r, each, NameOf(each)) end
				end
				if not Click(r, category, label) then missed = missed + 1 end
			end
			Down(addons, "Addons")
			local first = Shown()
			Down(loaded, "Loaded")
			local onLoaded = Shown()
			Down(addons, "Addons")
			local back = Shown()
			r:Verdict(missed == 0, ("every Addons and Loaded click landed on a drawn line (%d missed)"):format(missed))
			r:Shot("Addons > Loaded > Addons clicked", { behind = _G.SettingsPanel })
			r:Verdict(first == general and onLoaded == loadedName and back == general,
				("Addons shows %s, Loaded %s, Addons again %s (want %s, %s, %s; the bug: Loaded again)")
					:format(first, onLoaded, back, general, loadedName, general))
		end },
		-- (2026-12-06, the user: "lines + lit path", then Discord-style rounded
		-- turns. menu.PaintGuides; offline: Tools/offline/listguides.lua.)
		{ key = "guides", title = "guide lines and the lit path", handsOff = true, run = function(r)
			local ui = Child(lines.root or ns.settingsCategory, L["Interface"] or "Interface")
			local group
			for _, c in ipairs(Kids(ui)) do
				if not group and #Kids(c) >= 2 then group = c end
			end
			local page = group and Kids(group)[1]
			if not page then return r:Skip(("Interface %s, a group with 2+ lines under it %s: not found")
				:format(NameOf(ui), NameOf(group))) end
			if not (_G.SettingsPanel and _G.SettingsPanel:IsShown()) then ns.OpenOptions("Profiles"); r:Sleep(1) end
			Click(r, ui, "Interface")
			Click(r, group, NameOf(group))
			Click(r, page, NameOf(page))
			r:Sleep(0.5)
			local function Gold(button)
				local label = button and button.Label
				if not (label and label.GetTextColor) then return false end
				local red, green, blue = label:GetTextColor()
				return math.abs(red - 1) < 0.02 and math.abs(green - 0.82) < 0.02 and blue < 0.02
			end
			local function Guides(button)
				local count, bright = 0, 0
				for _, tex in ipairs(button and button.cineGuides or {}) do
					if tex:IsShown() then
						count = count + 1
						if tex:GetAlpha() > 0.4 then bright = bright + 1 end
					end
				end
				return count, bright
			end
			local ub, gb, pb = ButtonOf(ui), ButtonOf(group), ButtonOf(page)
			local pCount, pBright = Guides(pb)
			local gCount, gBright = Guides(gb)
			local elbow = pb and pb.cineElbow and pb.cineElbow:IsShown() and pb.cineElbow:GetAlpha() > 0.4
			r:Fields("guides", {
				page = function() return ("%d bars, %d bright, turn %s"):format(pCount, pBright, tostring(elbow)) end,
				group = function() return ("%d bars, %d bright"):format(gCount, gBright) end,
				elbowSize = function()
					local tex = pb and pb.cineElbow
					return tex and ("%.1f x %.1f, file %s"):format(tex:GetWidth(), tex:GetHeight(), tostring(tex:GetTexture())) or "none"
				end,
				scale = function() return pb and pb:GetEffectiveScale() end,
			})
			r:Shot("Interface > " .. NameOf(group) .. " > " .. NameOf(page) .. ": guide lines, path lit", { behind = _G.SettingsPanel })
			r:Verdict(pCount >= 2 and pBright >= 1 and elbow and gCount >= 2 and gBright >= 1,
				("guides drawn: the page line %d (%d bright, bright turn %s), the group line %d (%d bright)")
					:format(pCount, pBright, tostring(elbow), gCount, gBright))
			r:Verdict(Gold(ub) and Gold(gb) and not Gold(pb), ("labels: Interface gold %s, %s gold %s, the page not gold %s")
				:format(tostring(Gold(ub)), NameOf(group), tostring(Gold(gb)), tostring(not Gold(pb))))
			-- (Hover sets the label's font again, the game's: the gold put back.)
			local enter, leave = ub and ub:GetScript("OnEnter"), ub and ub:GetScript("OnLeave")
			if enter then pcall(enter, ub) end
			local hovered = Gold(ub)
			if leave then pcall(leave, ub) end
			r:Verdict(hovered and Gold(ub), ("Interface hovered: gold %s, after %s"):format(tostring(hovered), tostring(Gold(ub))))
		end },
		-- (2026-12-18, the user: "a subtle border after where the main section you are
		-- in cuts off", look A, only the one you're in. menu.PaintEnd / button.cineEnd;
		-- offline: Tools/offline/listguides.lua.)
		{ key = "sectionend", title = "a mark where the section you are in ends", handsOff = true, run = function(r)
			-- (Run alone, step 1 never found the lines: q1e90 skipped the Profiles half.)
			if not lines.page then Find() end
			local cam = Child(lines.root or ns.settingsCategory, L["Camera"] or "Camera")
			local last = cam and Kids(cam)[#Kids(cam)]
			if not last then return r:Skip(("Camera %s, a line under it %s: not found"):format(NameOf(cam), NameOf(last))) end
			if not (_G.SettingsPanel and _G.SettingsPanel:IsShown()) then ns.OpenOptions("Profiles"); r:Sleep(1) end
			local function Marks()
				local count, on = 0, nil
				local box = List() and List().ScrollBox
				if box and box.ForEachFrame then
					box:ForEachFrame(function(button)
						if button.cineEnd and button.cineEnd:IsShown() then
							count = count + 1
							on = on or button
						end
					end)
				end
				return count, on
			end
			Click(r, cam, "Camera")
			Click(r, last, NameOf(last))
			r:Sleep(0.6)
			-- (The last line DRAWN: Auto Cams opens its own lines, so the mark is under the
			-- last of those, Scripts; q c809 expected it under Auto Cams, a test bug.)
			local shownLast = last
			while Open(shownLast) and #Kids(shownLast) > 0 do shownLast = Kids(shownLast)[#Kids(shownLast)] end
			last = shownLast
			local count, on = Marks()
			local lb = ButtonOf(last)
			r:Fields("mark", {
				marks = function() return count end,
				onLastLine = function() return on ~= nil and on == lb end,
				size = function()
					local tex = lb and lb.cineEnd
					return tex and ("%.1f x %.2f, alpha %.2f, %d points"):format(tex:GetWidth(), tex:GetHeight(), tex:GetAlpha(), tex:GetNumPoints()) or "none"
				end,
				scale = function() return lb and lb:GetEffectiveScale() end,
			})
			r:Shot("Camera > " .. NameOf(last) .. ": a mark under the last line", { behind = _G.SettingsPanel })
			r:Verdict(count == 1 and on == lb and lb ~= nil, ("Camera open, %s shown: one mark, under %s (marks %d, on the last line %s)")
				:format(NameOf(last), NameOf(last), count, tostring(on ~= nil and on == lb)))
			-- (Look E, 2026-12-18, the user: "too long, disjointed": from the section's spine
			-- to 6 past the longest name drawn under Camera, not to the list's edge.)
			local tex = lb and lb.cineEnd
			local longest
			local box = List() and List().ScrollBox
			if box and box.ForEachFrame then
				box:ForEachFrame(function(button)
					local data = button.GetElementData and button:GetElementData()
					local c = type(data) == "table" and type(data.data) == "table" and data.data.category
					local up = c
					while up and up ~= cam do up = up.GetParentCategory and up:GetParentCategory() end
					if up == cam and c ~= cam and button.Label and button.Label:GetLeft() then
						local edge = button.Label:GetLeft() + button.Label:GetStringWidth()
						if not longest or edge > longest then longest = edge end
					end
				end)
			end
			local right = tex and tex:GetLeft() and (tex:GetLeft() + tex:GetWidth())
			r:Log(("  mark: left %s, right %s, longest name's edge %s, line %s .. %s"):format(tostring(tex and tex:GetLeft()),
				tostring(right), tostring(longest), tostring(lb and lb:GetLeft()), tostring(lb and lb:GetRight())))
			r:Verdict(tex ~= nil and math.abs(tex:GetAlpha() - 0.12) < 0.005, ("the mark is as faint as the other guides: alpha %s (want 0.12)")
				:format(tostring(tex and tex:GetAlpha())))
			r:Verdict(right ~= nil and longest ~= nil and math.abs(right - (longest + 6)) < 1.5 and right < (lb:GetRight() or 0),
				("the mark ends 6 past the longest name, short of the list's edge (right %s, want %s)"):format(tostring(right),
					tostring(longest and longest + 6)))
			-- (2026-12-18, "should overlap nicely": with the last line itself the page shown the
			-- mark sits on that line's bottom edge, inside it, 2 nearer than when it is under it.)
			local gapBefore = lb and tex and lb:GetBottom() and tex:GetTop() and (lb:GetBottom() - tex:GetTop())
			-- (The mouse on the last line: the game's hover bar ends at its bottom too, so the mark
			-- overlaps it. No real mouse here: IsMouseOver answers yes for the moment, the line's own
			-- state update runs, then no again and the mark is back under the line.)
			local hoverGap, leaveGap
			if lb and tex then
				local real = lb.IsMouseOver
				lb.IsMouseOver = function() return true end
				if lb.UpdateStateInternal then pcall(lb.UpdateStateInternal, lb) end
				hoverGap = lb:GetBottom() and tex:GetTop() and (lb:GetBottom() - tex:GetTop())
				lb.IsMouseOver = function() return false end
				if lb.UpdateStateInternal then pcall(lb.UpdateStateInternal, lb) end
				leaveGap = lb:GetBottom() and tex:GetTop() and (lb:GetBottom() - tex:GetTop())
				lb.IsMouseOver = real
			end
			r:Log(("  hover gaps: under %s, mouse on %s, mouse off %s"):format(tostring(gapBefore), tostring(hoverGap), tostring(leaveGap)))
			r:Verdict(gapBefore ~= nil and hoverGap ~= nil and leaveGap ~= nil and hoverGap < gapBefore - 0.5 and math.abs(leaveGap - gapBefore) < 0.01,
				("mouse on the last line: the mark overlaps its bottom edge, back under it after (under %s, on %s, off %s)")
					:format(tostring(gapBefore), tostring(hoverGap), tostring(leaveGap)))
			Click(r, last, NameOf(last))
			r:Sleep(0.6)
			local c2, on2 = Marks()
			local tex2 = on2 and on2.cineEnd
			local gapNow = tex2 and on2:GetBottom() and tex2:GetTop() and (on2:GetBottom() - tex2:GetTop())
			r:Shot("Camera > " .. NameOf(last) .. " picked: the mark overlaps its bottom edge", { behind = _G.SettingsPanel })
			r:Log(("  selected-last gap: before %s, now %s"):format(tostring(gapBefore), tostring(gapNow)))
			r:Verdict(c2 == 1 and on2 == lb and tex2 ~= nil and tex2:GetDrawLayer() == "OVERLAY"
				and gapBefore ~= nil and gapNow ~= nil and gapNow < gapBefore - 0.5 and tex2:GetBottom() >= lb:GetBottom() - 0.01,
				("last line picked: one mark, on its bottom edge, in OVERLAY (marks %d, gap %s was %s)"):format(c2, tostring(gapNow), tostring(gapBefore)))
			-- (A top line with none under it: nothing open, no mark.)
			if lines.page then
				Click(r, lines.page, NameOf(lines.page))
				r:Sleep(0.6)
				local after = Marks()
				r:Shot(NameOf(lines.page) .. " shown: no mark", { behind = _G.SettingsPanel })
				r:Verdict(after == 0, ("%s shown, Camera folded: %d marks"):format(NameOf(lines.page), after))
			end
		end },
		-- (2026-12-07, the user's shot: Visions and Addons labels gold with
		-- Profiles shown, now and then, never reproduced. GuideTint now works the
		-- color out each time, after every font set of the game's. Offline:
		-- Tools/offline/listguides.lua, both ways the font set may go.)
		{ key = "tint", title = "no label left gold: Visions, Addons, Profiles", handsOff = true, run = function(r)
			local root = lines.root or ns.settingsCategory
			-- (Addons: Interface > Addons since 2026-12-09; Interface in its place.)
			local visions, addons = Child(root, L["Visions"] or "Visions"), Child(root, L["Interface"] or "Interface")
			local profiles = Child(root, L["Profiles"] or "Profiles")
			if not (addons and profiles) then return r:Skip(("Addons %s, Profiles %s: not found")
				:format(NameOf(addons), NameOf(profiles))) end
			if not (_G.SettingsPanel and _G.SettingsPanel:IsShown()) then ns.OpenOptions("Profiles"); r:Sleep(1) end
			-- (The open question first: does the game's SetFontObject set the color,
			-- or leave one set before? On a label of our own, nothing else touching it.)
			local probe = _G.SettingsPanel:CreateFontString(nil, "ARTWORK")
			probe:SetFontObject("GameFontHighlight")
			probe:SetTextColor(1, 0, 1, 1)
			probe:SetFontObject("GameFontHighlight")
			local sr, sg, sb = probe:GetTextColor()
			probe:SetTextColor(1, 0, 1, 1)
			probe:SetFontObject("GameFontNormal")
			local or2, og, ob = probe:GetTextColor()
			probe:Hide()
			r:Log(("  INFO SetFontObject after SetTextColor(1,0,1): same font %.2f %.2f %.2f, another font %.2f %.2f %.2f (1 0 1 = kept)")
				:format(sr, sg, sb, or2, og, ob))
			-- (Ours: Cinematic's line and every line under it.)
			local function Ours(c)
				while c do
					if c == root then return true end
					c = c.GetParentCategory and c:GetParentCategory()
				end
				return false
			end
			-- (Every line drawn: gold only for a top line not picked, or one of
			-- ours the page shown is under.)
			local function Wrong()
				local shown = _G.SettingsPanel.GetCurrentCategory and _G.SettingsPanel:GetCurrentCategory()
				local wrong, seen = {}, 0
				local box = List() and List().ScrollBox
				if not (box and box.ForEachFrame) then return { "no list" }, 0 end
				box:ForEachFrame(function(button)
					local c = CategoryOfData(button.GetElementData and button:GetElementData())
					local label = button.Label
					if not (c and label and label.GetTextColor) then return end
					seen = seen + 1
					local want
					local parent = c.GetParentCategory and c:GetParentCategory()
					if not parent then
						want = c ~= shown
					else
						local up = shown
						while up and up ~= c do up = up.GetParentCategory and up:GetParentCategory() end
						want = Ours(c) and up == c and c ~= shown
					end
					local red, green, blue = label:GetTextColor()
					local gold = math.abs(red - 1) < 0.02 and math.abs(green - 0.82) < 0.02 and blue < 0.02
					if gold ~= want then wrong[#wrong + 1] = NameOf(c) .. (want and " white" or " GOLD") end
				end)
				return wrong, seen
			end
			local function HoverAll()
				local box = List() and List().ScrollBox
				if not (box and box.ForEachFrame) then return end
				local buttons = {}
				box:ForEachFrame(function(button) buttons[#buttons + 1] = button end)
				for _, button in ipairs(buttons) do
					local enter, leave = button:GetScript("OnEnter"), button:GetScript("OnLeave")
					if enter then pcall(enter, button) end
					if leave then pcall(leave, button) end
				end
			end
			-- (No pcall around the walk: its clicks wait (r:Sleep), and a wait can't
			-- yield out of a pcall in Lua 5.1, run qa32c. The log put back after,
			-- and by finish if the step stops part way.)
			local odd = 0
			listFoldOldLog = listFoldOldLog or { ns.Log }
			local oldLog = listFoldOldLog[1]
			ns.Log = function(kind, text, ...)
				if type(text) == "string" and text:find("not by us", 1, true) then odd = odd + 1 end
				if oldLog then return oldLog(kind, text, ...) end
			end
			for _, step in ipairs({ { visions, "Visions" }, { addons, "Addons" }, { profiles, "Profiles" } }) do
				if step[1] then
					Click(r, step[1], step[2])
					r:Sleep(0.3)
					-- (Checked at once, before our next paint as well as after hover.)
					local now, seen = Wrong()
					HoverAll()
					local after = Wrong()
					r:Verdict(#now == 0 and #after == 0 and seen > 0, ("%s clicked: %d lines, wrong now: %s; after hover: %s")
						:format(step[2], seen, #now > 0 and table.concat(now, ", ") or "none",
							#after > 0 and table.concat(after, ", ") or "none"))
				else
					r:Log(("  %s: no line (left out), skipped"):format(step[2]))
				end
			end
			ns.Log, listFoldOldLog = oldLog, nil
			r:Shot("Visions > Addons > Profiles clicked: only the top line gold", { behind = _G.SettingsPanel })
			r:Verdict(odd == 0, ("lines logged as gold not by us: %d (0 wanted)"):format(odd))
		end },
		{ key = "close", title = "settings closed, taint said", run = function(r)
			local after = TaintCount()
			r:Log(("  left list tainted fields: before %s, after the clicks %s (INFO: our clicks are addon code; a mouse click isn't)")
				:format(tostring(r.taint0), tostring(after)))
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel, _G.SettingsPanel) end
			r:Sleep(0.5)
			r:Verdict(not (_G.SettingsPanel and _G.SettingsPanel:IsShown()), "settings closed")
		end },
		{ key = "calm", title = "pages picked out of a fight", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight already") end
			Hook()
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel, _G.SettingsPanel) end
			local made0 = made
			Pick(r, 3)
			r:Sleep(1)
			r:Shot("pages picked out of a fight", { behind = _G.SettingsPanel })
			r:Log(("  list made again %d time(s) (by the game's OpenToCategory)"):format(made - made0))
			r:Pass("picked; the step's blocked count says if anything was blocked")
		end },
		{ key = "fight", title = "a fight started", run = function(r)
			r:WaitFor("Start a fight: attack any enemy or a training dummy. The test waits.",
				{ check = function() return InCombatLockdown() end })
			r:Pass("in a fight")
		end },
		{ key = "made", title = "control: list made again by hand in the fight", blockedOk = true, run = function(r)
			if not InCombatLockdown() then return r:Skip("not in a fight") end
			r:Prompt("Keep fighting, the test is working.", nil, 3)
			local list = List()
			if list and list.CreateCategories then pcall(list.CreateCategories, list) end
			r:Sleep(0.5)
			r:Log("  (the step end line says how many lines it blocked: the trigger is live if > 0)")
			r:Shot("list made again by hand in the fight", { behind = _G.SettingsPanel })
		end },
		{ key = "picks", title = "pages picked 6 times in the fight", run = function(r)
			if not InCombatLockdown() then return r:Skip("not in a fight") end
			r:Prompt("Keep fighting, the test is working.", nil, 3)
			local made0 = made
			Pick(r, 6)
			r:Sleep(1)
			r:Shot("pages picked in the fight", { behind = _G.SettingsPanel })
			local waiting = ns.LeftListFoldWaiting and ns.LeftListFoldWaiting()
			r:Verdict(made == made0 and waiting ~= nil and InCombatLockdown(),
				("list made again %d time(s) (0 wanted), fold waiting for the end: %s, still fighting %s")
					:format(made - made0, waiting and "yes" or "NO", tostring(InCombatLockdown())))
		end },
		{ key = "after", title = "the fight ended", run = function(r)
			r:WaitFor("End the fight now (win it or run off). The test waits.",
				{ check = function() return not InCombatLockdown() end })
			r:Sleep(1)
			local waiting = ns.LeftListFoldWaiting and ns.LeftListFoldWaiting()
			r:Verdict(waiting == nil, ("fold waiting: %s (none wanted)"):format(waiting and "still" or "none"))
		end },
	},
})
