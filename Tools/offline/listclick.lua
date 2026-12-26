-- Left list group lines open on a click (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/listclick.lua < /dev/null
-- Bug (2026-11-21): clicking a line with lines under it (Style > Interface)
-- turned its arrow open but showed none of its lines, now and then. The
-- game's pick (SettingsCategoryListMixin:SetCurrentCategory, mirrored here
-- from its source) makes the list again only if the line picked is open or
-- a line above it was folded; our fold ran after that (Settings.CategoryChanged).
-- Now folded on the line's PreClick, before the game's click (menu.FoldBeforeClick).
-- Checked on the real menu (Options.lua's lines), the game's click stood in for:
-- a group line clicked shows its lines; another page clicked folds it again;
-- a control with our PreClick taken off shows the old bug; in a fight a click
-- never makes the list again; the in-game check (/cine debug listfold 1-4)
-- run through the kit here says 0 fail. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 432
local made = 0 -- (times the list was made)
local drawn = {}
local NewLine -- (a line of the stand-in's: name, the line it's under)
local combat = false
-- The list's headers and gaps: plain frames, no PreClick (the game's
-- Blizzard_CategoryList.xml), and hooking one errors. Asked, never hooked.
local header = { asked = 0, hooked = 0 }

local ns, wowStub = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(wow)
	InCombatLockdown = function() return combat end
	debugstack = function() return "" end
	local gameHook = hooksecurefunc
	hooksecurefunc = function(t, name, after)
		-- (Only hooks on a table: the list's CreateCategories.)
		if type(t) ~= "table" then return gameHook(t, name, after) end
		local old = t[name]
		t[name] = function(...) local a, b, c = old(...) after(...) return a, b, c end
	end
	-- Categories: SettingsCategoryMixin's parts (SetExpanded only sets expanded).
	local Cat = {}
	function Cat:GetName() return self.name end
	function Cat:GetID() return self.id end
	function Cat:GetParentCategory() return self.parent end
	function Cat:GetSubcategories() return self.subcategories end
	function Cat:HasSubcategories() return #self.subcategories > 0 end
	function Cat:SetExpanded(open) self.expanded = open end
	function Cat:IsExpanded() return self.expanded end
	function Cat:GetCategorySet() return 2 end
	local catMeta = { __index = function(_, k)
		if Cat[k] then return Cat[k] end
		if type(k) == "string" and k:find("^%u") then return function() end end
	end }
	local ids = 0
	local function New(name, parent)
		ids = ids + 1
		local c = setmetatable({ name = name, id = ids, subcategories = {}, parent = parent, expanded = false }, catMeta)
		if parent then table.insert(parent.subcategories, c) end
		return c
	end
	NewLine = New
	local roots = {}
	Settings = setmetatable({
		RegisterCanvasLayoutCategory = function(_, name) local c = New(name) roots[#roots + 1] = c return c end,
		RegisterCanvasLayoutSubcategory = function(parent, _, name) return New(name, parent) end,
		RegisterAddOnCategory = function() end,
	}, { __index = wow.Stub })
	EventRegistry = { callbacks = {} }
	function EventRegistry:RegisterCallback(event, fn, owner)
		self.callbacks[event] = self.callbacks[event] or {}
		table.insert(self.callbacks[event], { fn = fn, owner = owner })
	end
	function EventRegistry:TriggerEvent(event, ...)
		for _, each in ipairs(self.callbacks[event] or {}) do each.fn(each.owner, ...) end
	end
	-- The list: its lines from the tree (open lines' children drawn), a
	-- button a line, buttons kept and handed out again as the game's pool.
	local panel = CreateFrame("Frame", "SettingsPanel")
	panel:Show()
	local list = { ScrollBox = {} }
	local pool = {}
	function list:CreateCategories()
		made = made + 1
		drawn = {}
		local function Walk(c)
			drawn[#drawn + 1] = c
			if c.expanded then for _, kid in ipairs(c.subcategories) do Walk(kid) end end
		end
		for _, c in ipairs(roots) do Walk(c) end
		for i, c in ipairs(drawn) do
			local button = pool[i]
			if not button then
				button = CreateFrame("Button")
				button.Toggle = CreateFrame("Button", nil, button)
				-- (A click: PreClick, OnClick, then PostClick, as the game runs them.)
				button.Click = function(self)
					for _, script in ipairs({ "PreClick", "OnClick", "PostClick" }) do
						local fn = self:GetScript(script)
						if fn then fn(self, "LeftButton", false) end
					end
				end
				pool[i] = button
			end
			-- (OnClick set again each time the list lays its lines out, as the
			-- game's Initializer does (Blizzard_CategoryList.lua): a hook on it
			-- is gone after the next layout, run q4b73.)
			button:SetScript("OnClick", function(self)
				-- (the game's: OnCategorySelected > SettingsPanel:SelectCategory)
				panel:SelectCategory(self.elementData.data.category)
			end)
			button.elementData = { data = { category = c } }
			button.GetElementData = function(self) return self.elementData end
			if c:HasSubcategories() then button.Toggle:Show() else button.Toggle:Hide() end
		end
	end
	function list.ScrollBox:GetDataProvider()
		return { ForEach = function(_, fn) for i = 1, #drawn do fn(pool[i].elementData) end end }
	end
	local gap = CreateFrame("Frame")
	gap.elementData = { data = { label = "AddOns" } }
	gap.GetElementData = function(self) return self.elementData end
	gap.HasScript = function(_, script)
		header.asked = header.asked + 1
		return script ~= "PreClick" and script ~= "OnClick"
	end
	gap.HookScript = function(_, script)
		if script ~= "PreClick" and script ~= "OnClick" then return end
		header.hooked = header.hooked + 1
		error("HookScript: a Frame has no " .. script)
	end
	function list.ScrollBox:ForEachFrame(fn)
		fn(gap)
		for i = 1, #drawn do fn(pool[i]) end
	end
	-- SettingsCategoryListMixin:SetCurrentCategory, as in the game's source.
	function list:SetCurrentCategory(category)
		self.currentCategory = category
		local recreate = false
		local parent = category:GetParentCategory()
		while parent do
			if not parent:IsExpanded() then
				parent:SetExpanded(true)
				recreate = true
			end
			parent = parent:GetParentCategory()
		end
		if recreate or category:IsExpanded() then self:CreateCategories() end
	end
	panel.GetCategoryList = function() return list end
	panel.GetCurrentCategory = function(self) return self.current end
	-- SettingsPanelMixin:SelectCategory: pick, then Settings.CategoryChanged.
	function panel:SelectCategory(category)
		if self.current ~= category then
			self.current = category
			list:SetCurrentCategory(category)
			EventRegistry:TriggerEvent("Settings.CategoryChanged", category)
		end
	end
	_G.SettingsPanel = panel
	ns_list = list
end)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local list = ns_list
for _, w in ipairs(wowStub.warnings or {}) do print("WARN " .. w) end

-- A user's click on a drawn line: PreClick, OnClick, PostClick (as the game runs them).
local function ButtonOf(category)
	local found
	list.ScrollBox:ForEachFrame(function(b) if b.elementData.data.category == category then found = b end end)
	return found
end
local function Click(category)
	local b = ButtonOf(category)
	if not b then return false end
	b:Click()
	return true
end
local function Drawn(category)
	for _, c in ipairs(drawn) do if c == category then return true end end
	return false
end
local function FindNamed(parent, name)
	for _, c in ipairs(parent.subcategories) do if c.name == name then return c end end
end

list:CreateCategories()
local root = drawn[1]
if root then root.expanded = true list:CreateCategories() end -- (Cinematic's own line open)
Check("the addon's settings tree was made", root and #root.subcategories > 3, root and #root.subcategories)
-- (Ours have one line an area since 2026-12-26, only Cinematic's folding: two areas with a group each stand in here, so
-- the fold's rules stay checked for lines at any depth, as an area with lines under it would need them again.)
local folding = 0
for _, top in ipairs(root and root.subcategories or {}) do if top:HasSubcategories() then folding = folding + 1 end end
Check("our areas are plain lines, none under them", folding == 0, folding)
local style, other = NewLine("Test area", root), NewLine("Test area 2", root)
local group, otherGroup = NewLine("Test group", style), NewLine("Test group 2", other)
for i = 1, 3 do NewLine("Test page " .. i, group) NewLine("Test page 2." .. i, otherGroup) end
-- (Among ours: Options.lua's own tables of its lines, as its fold asks them.)
do
	local function Upvalue(fn, want)
		for i = 1, 60 do
			local name, value = debug.getupvalue(fn, i)
			if name == want then return value end
		end
	end
	local subpages, menu = Upvalue(ns.TestLineCategory, "subpages"), Upvalue(ns.TestHubPath, "menu")
	Check("Options.lua's tables of lines found", subpages and menu and menu.fold and menu.parentOf)
	local function Add(line, under)
		subpages[line.name], menu.parentOf[line.name] = line, under and under.name or nil
		if #line.subcategories > 0 then menu.fold[line.name] = true end
		for _, kid in ipairs(line.subcategories) do Add(kid, line) end
	end
	Add(style)
	Add(other)
end
-- (A plain page line to go to: Profiles once; Profiles left the top lines
-- (2026-12-08), so the first top line with none under it.)
local page = root and FindNamed(root, ns.L and ns.L["Profiles"] or "Profiles")
for _, top in ipairs(root and root.subcategories or {}) do
	if not page and not top:HasSubcategories() then page = top end
end
Check("a top line has a group line with lines under it", group ~= nil,
	style and group and (style.name .. " > " .. group.name))
Check("a plain page line to go to", page ~= nil, page and page.name)
if not (group and page and style) then print(fails .. " FAILED") return end

local function Scenario(label)
	-- (Style picked: open, its lines drawn, the group folded.)
	Check(label .. ": Style line clicked", Click(style))
	Check(label .. ": Style's lines drawn", Drawn(group))
	Check(label .. ": the group starts folded", not group.expanded and not Drawn(group.subcategories[1]))
	Click(group)
	return group.expanded, Drawn(group.subcategories[1])
end

-- Control: our PreClick off, the game's click alone shows the old bug.
local kept = {}
list.ScrollBox:ForEachFrame(function(b) kept[b] = b:GetScript("PreClick") b:SetScript("PreClick", nil) end)
Click(page)
Click(style)
local open, shown = style.expanded, Drawn(group)
Check("control (no PreClick): Style clicked, no lines under it (the bug)", not shown,
	("open %s, lines drawn %s"):format(tostring(open), tostring(shown)))
for b, fn in pairs(kept) do b:SetScript("PreClick", fn) end

-- The fix: the group line clicked shows its lines.
Click(page)
list:CreateCategories() -- (painted: every drawn line hooked)
open, shown = Scenario("fix")
Check("group line clicked: open and its lines drawn", open and shown,
	("open %s, lines drawn %s"):format(tostring(open), tostring(shown)))
-- Another page clicked: the group and Style fold, their lines gone.
Click(page)
Check("another page clicked: Style's lines folded away", not Drawn(group), ("style open %s"):format(tostring(style.expanded)))
-- Clicked again from there: it opens again (each time, not now and then).
Click(style)
Click(group)
Check("clicked a second time: its lines drawn again", Drawn(group.subcategories[1]))

-- Leaving a section folds it, both ways (2026-12-06, the user: Interface >
-- Camera folded Interface, Camera > Interface left Camera open).
local ui, cam = style, other
if ui and cam then
	Click(page)
	Click(ui)
	Click(cam)
	Check("Interface > Camera: Interface folded, Camera open", not ui.expanded and cam.expanded
		and not Drawn(ui.subcategories[1]) and Drawn(cam.subcategories[1]),
		("ui %s, camera %s"):format(tostring(ui.expanded), tostring(cam.expanded)))
	Click(ui)
	Check("Camera > Interface: Camera folded, Interface open", not cam.expanded and ui.expanded
		and not Drawn(cam.subcategories[1]) and Drawn(ui.subcategories[1]),
		("ui %s, camera %s"):format(tostring(ui.expanded), tostring(cam.expanded)))
end

-- A hub's line clicked again opens its first page (2026-12-06, the user:
-- Addons > Loaded, then Addons clicked, and Loaded stayed). Control: the
-- line's PostClick hook off (ns.testNoLinePage), the old bug (Loaded stays).
-- (Interface's own line since 2026-12-26; Loaded = Names, opened from the page's list.)
local addons = ns.TestLineCategory("UI Manager") or root and FindNamed(root, ns.L["Interface"])
Check("Interface's line", addons ~= nil)
local function Shown()
	local path = ns.TestHubPath("UI Manager") or {}
	return path[#path]
end
local general, loadedName = ns.L["Interface"], ns.L["Names"]
-- (A line under folded ones isn't drawn, so no click lands: each line over
-- it clicked open first, top down, as a player would. Missed clicks counted.)
local missed = 0
local function Reach(category)
	if Drawn(category) then return end
	local up = category.GetParentCategory and category:GetParentCategory()
	if up then
		Reach(up)
		if not up:IsExpanded() or not Drawn(category) then Click(up) end
	end
end
local Clicked = Click
Click = function(category)
	Reach(category)
	local ok = Clicked(category)
	if not ok then missed = missed + 1 end
	return ok
end
local function OpenNames()
	for _, item in ipairs(ns.TestHubMenuItems("UI Manager")) do if item.page == "Nameplate Names" then item[2]() end end
end
if addons then
	Click(page)
	Click(addons)
	Check("Addons clicked: General shown", Shown() == general, Shown())
	OpenNames()
	Check("Loaded clicked: Loaded shown", Shown() == loadedName, Shown())
	-- (Control: the game's click alone, as before.)
	ns.testNoLinePage = true
	Click(addons)
	Check("control (no line page pick): Addons clicked, Loaded stays (the bug)", Shown() == loadedName, Shown())
	ns.testNoLinePage = nil
	OpenNames()
	Click(addons)
	Check("Addons clicked again: General shown", Shown() == general, Shown())
	Click(addons)
	Check("Addons clicked while picked: General still", Shown() == general, Shown())
	OpenNames()
	Click(addons)
	OpenNames()
	Check("Loaded clicked after: Loaded shown", Shown() == loadedName, Shown())
	Check("every click on it landed on a drawn line", missed == 0, missed .. " missed")
end
Click = Clicked

-- Cinematic's own line clicked folds every group (2026-12-08, the user:
-- Interface > Combat stayed open under it). Control: its PreClick off, the bug.
Check("Cinematic's line is ns.settingsCategory", root == ns.settingsCategory)
local function OpenCombat()
	Click(page)
	Click(style)
	Click(group)
	return Drawn(group.subcategories[1])
end
Check("root: Combat's lines drawn to start", OpenCombat())
local rootButton = ButtonOf(root)
local rootPre = rootButton and rootButton:GetScript("PreClick")
Check("root: its line has our PreClick", rootPre ~= nil)
if rootButton then
	rootButton:SetScript("PreClick", nil)
	Click(root)
	Check("control (no PreClick): Cinematic clicked, Combat's lines still drawn (the bug)",
		Drawn(group.subcategories[1]) and Drawn(group))
	rootButton:SetScript("PreClick", rootPre)
	OpenCombat()
	Click(root)
	Check("Cinematic clicked: Interface and Combat folded, their lines gone",
		not style.expanded and not group.expanded and Drawn(style) and not Drawn(group),
		("top open %s, group open %s, group drawn %s"):format(tostring(style.expanded),
			tostring(group.expanded), tostring(Drawn(group))))
	Check("Cinematic clicked: its own line stays open", root.expanded and true or false)
	-- (Folded Cinematic clicked: stays folded, as the game's own click.)
	root.expanded = false
	list:CreateCategories()
	Click(root)
	Check("folded Cinematic clicked: stays folded", not root.expanded)
	root.expanded = true
	list:CreateCategories()
end

-- The controller's A opens a closed line (2026-12-19, menu.pad): stood in for
-- are the game's cursor, the override binding, the secure button's click and
-- the arrow's own click (flag flipped, list made again).
do
	local cursor, key, padOn = nil, nil, true
	-- (The stand-in sets no global for a named frame, nor keeps attributes.)
	local Create = CreateFrame
	CreateFrame = function(kind, name, ...)
		local f = Create(kind, name, ...)
		if name == "CinematicPadOpen" then
			local attrs = {}
			f.SetAttribute = function(_, k, v) attrs[k] = v end
			f.GetAttribute = function(_, k) return attrs[k] end
			_G[name] = f
		end
		return f
	end
	SmartNavigation = { GetCurrentButton = function() return cursor end }
	SetOverrideBindingClick = function(_, _, _, name) key = name end
	ClearOverrideBindings = function() key = nil end
	ns.GamepadUIOn = function() return padOn end
	local function PressA()
		if key ~= "CinematicPadOpen" then return false end
		_G.CinematicPadOpen:GetAttribute("clickbutton"):Click()
		return true
	end
	local function Arrows()
		list.ScrollBox:ForEachFrame(function(b)
			if not b.Toggle then return end
			b.Toggle:SetScript("OnClick", function()
				local c = b.elementData.data.category
				c:SetExpanded(not c:IsExpanded())
				list:CreateCategories()
			end)
			b.Toggle.Click = function(self) self:GetScript("OnClick")(self) end
		end)
	end
	local function Fresh()
		Click(page)
		Click(style)
		group.expanded = false
		list:CreateCategories()
		Arrows()
		local was = cursor
		cursor = nil
		ns.TestPadAim(false) -- (nothing under the cursor: gives a binding back)
		cursor = was and ButtonOf(group)
	end

	Fresh()
	cursor = ButtonOf(group)
	cursor:GetScript("OnEnter")(cursor)
	Check("pad: cursor on a closed line, A is ours (bound as it enters)", key == "CinematicPadOpen", key)
	Check("pad: one A opens it", PressA() and Drawn(group.subcategories[1]))
	ns.TestPadAim(true)
	Check("pad: on the open line A is the game's", key == nil, key)

	Fresh()
	group.expanded = true -- (marked open, nothing under it: what run qea2d saw)
	ns.TestPadAim(false)
	PressA()
	Check("pad control (flag left): the first A only closes it (the bug)", not Drawn(group.subcategories[1]))
	Fresh()
	group.expanded = true
	ns.TestPadAim(true)
	Check("pad: marked open with nothing drawn, one A opens it", PressA() and Drawn(group.subcategories[1]))

	Fresh()
	ns.TestPadAim(true)
	cursor = cursor.Toggle
	ns.TestPadAim(true)
	Check("pad: cursor on the arrow, A is the game's", key == nil, key)
	cursor = ButtonOf(group)
	ns.TestPadAim(true)
	cursor:GetScript("OnLeave")(cursor)
	Check("pad: cursor leaves, A given back", key == nil, key)
	ns.TestPadAim(true)
	cursor = ButtonOf(page)
	ns.TestPadAim(true)
	Check("pad: a plain page line, A is the game's", key == nil, key)
	cursor = ButtonOf(group)
	padOn = false
	ns.TestPadAim(true)
	Check("pad: gamepad UI off, nothing bound", key == nil, key)
	padOn = true
	combat = true
	ns.TestPadAim(true)
	Check("pad: in a fight nothing is bound", key == nil, key)
	combat = false
	cursor = nil
	ns.TestPadAim(true)

	-- With the gamepad UI on a closed line shows its arrow pointing right, to
	-- click with the mouse (2026-12-19).
	local function Arrow(category)
		local b = ButtonOf(category)
		return b and b.cineArrow, b
	end
	local function Watch(category)
		local arrow = Arrow(category)
		if not arrow then return end
		arrow.SetRotation = function(self, r) self.turn = r end
		arrow.SetShown = function(self, on) self.on = on end
	end
	Fresh()
	ns.TestPaintArrows(true)
	Watch(group)
	ns.TestPaintArrows(true)
	local arrow = Arrow(group)
	Check("arrow: gamepad UI on, a closed line shows one, pointing right",
		arrow and arrow.on == true and arrow.turn == 0)
	group.expanded = true -- (flagged open, nothing drawn: a mouse press's pick)
	ns.TestPaintArrows()
	Check("arrow: from inside a click the flag is left alone", group.expanded == true and arrow.turn == 0)
	ns.TestPaintArrows(true)
	Check("arrow: at the next look the stale flag is cleared", group.expanded == false)
	Arrows()
	local _, line = Arrow(group)
	line.Toggle:Click()
	Watch(group)
	ns.TestPaintArrows(true)
	arrow = Arrow(group)
	Check("arrow: one click on it opens the line, pointing down", Drawn(group.subcategories[1])
		and arrow.on == true and arrow.turn == -math.pi / 2)
	padOn = false
	Fresh()
	ns.TestPaintArrows(true)
	Watch(group)
	ns.TestPaintArrows(true)
	arrow = Arrow(group)
	Check("arrow: gamepad UI off, a closed line shows none", arrow and arrow.on == false)
	padOn = true
end

-- A page not built yet waits out a fight with the gamepad UI on (2026-12-19).
do
	local held = ns.HeldPages
	local padOn = true
	ns.GamepadUIOn = function() return padOn end
	local tile = ns.TestLineCategory and ns.OpenFirstTabs
	Check("held: the menu's parts are there", held ~= nil and tile ~= nil)
	local Create = CreateFrame
	local frames = 0
	CreateFrame = function(...) frames = frames + 1 return Create(...) end
	combat = true
	ns.ShowHubPage("HUD:units")
	local hub = next(held.hubs)
	Check("held: in a fight an unbuilt page waits", hub ~= nil and hub.held ~= nil, hub and hub.held and hub.held.english)
	Check("held: nothing made for it", frames == 0, frames .. " frames")
	Check("held: its line says so", hub ~= nil and hub.heldNote:IsShown() and true)
	combat = false
	held:GetScript("OnEvent")(held, "PLAYER_REGEN_ENABLED")
	Check("held: the fight over, nothing waits", next(held.hubs) == nil and hub ~= nil and not hub.heldNote:IsShown())
	if hub then
		local shown = hub.current
		combat = true
		if shown then ns.ShowHubPage(shown.english) end
		Check("held: a page shown before is not held in a fight", next(held.hubs) == nil)
		combat = false
	end
	padOn = false
	combat = true
	frames = 0
	ns.ShowHubPage("HUD:prd")
	Check("held: gamepad UI off, built in a fight as before", next(held.hubs) == nil)
	Check("held control: that page does make frames when built", frames > 0, frames .. " frames")
	combat, padOn = false, true
	CreateFrame = Create
end

-- In a fight: no list made by a click on a folded group (Fold waits for the end).
Click(page)
Click(style)
combat = true
local made0 = made
Click(group)
Check("in a fight: a group click makes no list", made == made0, ("made %d time(s)"):format(made - made0))
combat = false

-- The in-game check, /cine debug listfold 1 2 3 4 5 (Dev/ListFoldTest.lua),
-- through the kit on this stand-in with pretend time: it clicks the lines
-- itself and must say 0 fail, the control seeing the bug.
local now, timers, tickers = 100, {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
	end
end
Screenshot = function() end
HideUIPanel = function(p) p:Hide() end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
ns.IsCineModeOn = function() return false end
ns.HandleSlash("debug listfold 1 2 3 4 5")
Advance(60)
local kitLog = CinematicDB.listFoldTestLog or {}
local done
for _, line in ipairs(kitLog) do if line:find("DONE: ", 1, true) then done = line end end
Check("/cine debug listfold 1-5 offline: DONE, 0 fail", done ~= nil and done:find(" 0 fail", 1, true) ~= nil, done)
local controlLine
for _, line in ipairs(kitLog) do if line:find("the game's click alone", 1, true) then controlLine = line end end
Check("its control step saw the bug (PASS)", controlLine ~= nil and controlLine:find("PASS", 1, true) ~= nil, controlLine)
if not (done and done:find(" 0 fail", 1, true)) then
	for _, line in ipairs(kitLog) do if line:find("FAIL") then print("  " .. line) end end
end

Check("the list's headers asked for a PreClick, none hooked", header.asked > 0 and header.hooked == 0,
	("asked %d, hooked %d"):format(header.asked, header.hooked))

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
