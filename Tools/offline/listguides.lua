-- Left list guide lines and lit path (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/listguides.lua < /dev/null
-- 2026-12-06, the user: "lines + lit path" (then Discord's thread lines: a
-- rounded turn into each line). menu.PaintGuides (Options.lua) on a stand-in
-- of the game's list built to its source (Blizzard_CategoryList.xml/.lua:
-- lines 175 x 20, 2 apart, 10 in per level, the toggle 22 wide 9 in, the
-- label 36 in; hover sets the label's font again), on real layout
-- (Tools/style-lab/frames.lua), so where each bar lands is measured.
-- Since 2026-12-26 our areas have no lines under them: groups and pages of the
-- test's own hang under Interface and Visions here (as listclick.lua does), so
-- the drawing stays checked at any depth.
-- Checked: the real list has no guides and no gold; then Interface open, its group open, a page under the group shown:
-- every bar lines up with its arrow, the lines join across the 2 px gaps,
-- a last line's bar stops at its middle, the path to the page shown is the
-- bright one, the labels above it gold (back to white as the page moves,
-- and after hover); another addon's line in the same pooled button gets
-- none (the control: what's drawn comes from our lines only). Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 432
local F = dofile("Tools/style-lab/frames.lua")
local panel, list, roots, pool, drawn = nil, nil, {}, {}, {}
local NewLine -- (a line of the stand-in's: name, the line it's under)
fontKeepsColor = false -- (the stand-in's SetFontObject leaves the color, as the real one may)

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(wow)
	F.Install(wow)
	InCombatLockdown = function() return false end
	local gameHook = hooksecurefunc
	hooksecurefunc = function(t, name, after)
		if type(t) ~= "table" then return gameHook(t, name, after) end
		local old = t[name]
		t[name] = function(...) local a, b, c = old(...) after(...) return a, b, c end
	end
	local Cat = {}
	function Cat:GetName() return self.name end
	function Cat:GetID() return self.id end
	function Cat:GetParentCategory() return self.parent end
	function Cat:HasParentCategory() return self.parent ~= nil end
	function Cat:GetSubcategories() return self.subcategories end
	function Cat:HasSubcategories() return #self.subcategories > 0 end
	function Cat:SetExpanded(open) self.expanded = open end
	function Cat:IsExpanded() return self.expanded end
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
	Settings = setmetatable({
		RegisterCanvasLayoutCategory = function(_, name) local c = New(name) roots[#roots + 1] = c return c end,
		RegisterCanvasLayoutSubcategory = function(parent, _, name) return New(name, parent) end,
		RegisterAddOnCategory = function() end,
	}, { __index = wow.Stub })
	EventRegistry = { RegisterCallback = function() end }
	panel = CreateFrame("Frame", "SettingsPanel", UIParent)
	panel:SetSize(920, 724)
	panel:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	panel:Show()
	list = { ScrollBox = CreateFrame("Frame", nil, panel) }
	list.ScrollBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -76)
	list.ScrollBox:SetSize(199, 600)
	-- (The game's CreateSection: a line, then its lines if it's open, 10 in.
	-- Layout: the game's own work, reusing buttons; CreateCategories, which
	-- our hook paints after, calls it. Layout alone: lines reused before our
	-- next paint.)
	function list:CreateCategories() self:Layout() end
	function list:Layout()
		drawn = {}
		local function Walk(c, indent)
			drawn[#drawn + 1] = { category = c, indent = indent }
			if c.expanded then for _, kid in ipairs(c.subcategories) do Walk(kid, indent + 10) end end
		end
		for _, c in ipairs(roots) do Walk(c, 0) end
		for i, line in ipairs(drawn) do
			local b = pool[i]
			if not b then
				b = CreateFrame("Button", nil, list.ScrollBox)
				b:SetSize(175, 20)
				b.Toggle = CreateFrame("Button", nil, b)
				b.Toggle:SetSize(22, 22)
				b.Toggle:SetPoint("LEFT", b, "LEFT", 9, 0)
				b.Label = b:CreateFontString(nil, "ARTWORK", "GameFontNormal")
				b.Label:SetPoint("TOPLEFT", b, "TOPLEFT", 36, 1)
				b.Label:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 1)
				-- (SetFontObject: whether it also sets the color on the real
				-- client isn't known; fontKeepsColor runs each check both ways.)
				local setFont = b.Label.SetFontObject
				b.Label.SetFontObject = function(self, font)
					local r, g, bl, a = self:GetTextColor()
					setFont(self, font)
					if fontKeepsColor then self:SetTextColor(r, g, bl, a) end
				end
				-- (The game's UpdateStateInternal, Blizzard_CategoryList.lua: the
				-- line picked white, else a top line gold, a line under one white.)
				b.UpdateStateInternal = function(self)
					local c = self.elementData.data.category
					self.Label:SetFontObject((panel.current == c or c.parent) and "GameFontHighlight" or "GameFontNormal")
				end
				-- (Hover: the game's OnButtonStateChanged, UpdateStateInternal again.)
				b:SetScript("OnEnter", function(self) self:UpdateStateInternal() end)
				pool[i] = b
			end
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", list.ScrollBox, "TOPLEFT", line.indent, -(i - 1) * 22)
			b.elementData = { data = { category = line.category, indent = line.indent } }
			b.GetElementData = function(self) return self.elementData end
			b.Label:SetText(line.category.name)
			b:UpdateStateInternal() -- (the game's Init: SetSelected)
			if line.category:HasSubcategories() then b.Toggle:Show() else b.Toggle:Hide() end
			b:Show()
		end
		for i = #drawn + 1, #pool do pool[i]:Hide() end
	end
	function list.ScrollBox:ForEachFrame(fn)
		for i = 1, #drawn do fn(pool[i]) end
	end
	panel.GetCategoryList = function() return list end
	panel.GetCurrentCategory = function(self) return self.current end
end)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Named(parent, name)
	for _, c in ipairs(parent and parent.subcategories or {}) do if c.name == name then return c end end
end
local function ButtonOf(category)
	for i, line in ipairs(drawn) do if line.category == category then return pool[i] end end
end
-- (A button's guides shown, as rects from the list's top left: x, y down, w, h, alpha.)
local function Bars(b)
	local out = {}
	local lx, _, _, _ = F.Rect(list.ScrollBox)
	local _, lb, _, lh = F.Rect(list.ScrollBox)
	local top = lb + lh
	local function Add(tex, kind)
		if tex and tex:IsShown() then
			local x, y, w, h = F.Rect(tex)
			out[#out + 1] = { kind = kind, x = x - lx, y = top - (y + h), w = w, h = h, a = tex:GetAlpha() }
		end
	end
	for _, tex in ipairs(b.cineGuides or {}) do Add(tex, "bar") end
	Add(b.cineElbow, "elbow")
	return out
end
local function Gold(b)
	local r, g, bl = b.Label:GetTextColor()
	return math.abs(r - 1) < 0.01 and math.abs(g - 0.82) < 0.01 and bl < 0.01
end

local root = roots[1]
local ui = Named(root, ns.L["Interface"])
local visionsLine = Named(root, ns.L["Visions"])
-- (2026-12-26: one line an area since 6bf7f5a8; were groups and pages under Interface and Visions.)
local under, marked = 0, 0
for _, top in ipairs(root.subcategories) do under = under + #top.subcategories end
root.expanded, panel.current = true, ui
list:CreateCategories()
for i, line in ipairs(drawn) do
	local end_ = pool[i].cineEnd
	if #Bars(pool[i]) > 0 or (end_ and end_:IsShown()) or (Gold(pool[i]) and line.category ~= root) then marked = marked + 1 end
end
Check("our areas are plain lines, none under them", ui and visionsLine and under == 0, under)
Check("plain lines: no guide, end mark or gold on any with Interface shown", #drawn > 3 and marked == 0, marked .. " of " .. #drawn)
do
	local function Upvalue(fn, want)
		for i = 1, 60 do
			local name, value = debug.getupvalue(fn, i)
			if name == want then return value end
		end
	end
	-- (Among ours: Options.lua's own tables of its lines, as its painting asks them.)
	local subpages, menu = Upvalue(ns.TestLineCategory, "subpages"), Upvalue(ns.TestHubPath, "menu")
	Check("Options.lua's tables of lines found", subpages and menu and menu.fold and menu.parentOf)
	local function Add(name, parent, parentKey)
		local line = NewLine(name, parent)
		subpages[name], menu.parentOf[name], menu.fold[parentKey] = line, parentKey, true
		return line
	end
	Add("Test page 1", ui, "UI Manager")
	local testGroup = Add("Test group", ui, "UI Manager")
	for i = 1, 3 do Add("Test group page " .. i, testGroup, "Test group") end
	Add("Test last page", ui, "UI Manager")
	for i = 1, 2 do Add("Test vision " .. i, visionsLine, "Visions") end
end
local group
for _, c in ipairs(ui and ui.subcategories or {}) do
	if not group and c:HasSubcategories() and #c.subcategories >= 2 then group = c end
end
Check("Interface has a group line with 2+ lines under it", group ~= nil, group and group.name)
if not group then print(fails .. " FAILED") return end
local page = group.subcategories[1]
local lastPage = group.subcategories[#group.subcategories]
local lastUi = ui.subcategories[#ui.subcategories]
root.expanded, ui.expanded, group.expanded = true, true, true
panel.current = page
list:CreateCategories() -- (the hook paints at once, menu.PaintSoon)

-- Arrows: the group's line has its open arrow (the tick stops at it).
local gb, pb, lb, ub = ButtonOf(group), ButtonOf(page), ButtonOf(lastPage), ButtonOf(ui)
Check("Interface and its group lines show their open arrow", ub.cineArrow and ub.cineArrow:IsShown()
	and gb.cineArrow and gb.cineArrow:IsShown())

-- Arrow middles from the list's left: Interface 10 + 20, the group 20 + 20.
local uiX, groupX = 30, 40
local function Find(bars, fn) for _, bar in ipairs(bars) do if fn(bar) then return bar end end end
local function Vertical(bars, x) return Find(bars, function(b) return b.kind == "bar" and b.w <= 1.01 and math.abs(b.x - x) < 0.01 end) end
-- The page line (first under the group, not its last): the group's line runs
-- through, Interface's passes by (the group isn't Interface's last), a turn.
local pBars = Bars(pb)
local pTurn = Find(pBars, function(b) return b.kind == "elbow" end)
Check("page line: a rounded turn at the group's line", pTurn and math.abs(pTurn.x - groupX) < 0.01, pTurn and pTurn.x)
Check("page line: Interface's line passes by", Vertical(pBars, uiX) ~= nil)
-- Every vertical of the group's line on the page line: top above the line
-- (-1, into the gap) and on through its bottom (+1).
local rowTop = (function() for i, l in ipairs(drawn) do if l.category == page then return (i - 1) * 22 end end end)()
local minY, maxY = 1e9, -1e9
for _, bar in ipairs(pBars) do
	if bar.kind == "bar" and math.abs(bar.x - groupX) < 0.01 then
		minY, maxY = math.min(minY, bar.y), math.max(maxY, bar.y + bar.h)
	end
end
Check("page line: the group's line spans the gap above and below", minY <= rowTop - 1 + 0.01 and maxY >= rowTop + 21 - 0.01,
	("%.1f..%.1f, line %d..%d"):format(minY, maxY, rowTop, rowTop + 20))
-- Lit: the page shown is the group's first line, so its turn and tick bright,
-- the group's line below its middle dim (nothing shown further down).
Check("page shown: its turn bright", pTurn and pTurn.a > 0.4, pTurn and pTurn.a)
local tick = Find(pBars, function(b) return b.kind == "bar" and b.h <= 1.01 and b.w > 2 end)
-- (The page line sits 30 in: Interface 10, its group 20, the page 30; its
-- label 36 further, the tick ending 4 before it.)
Check("page shown: its tick bright, ending 4 before its label", tick and tick.a > 0.4
	and math.abs((tick.x + tick.w) - (30 + 32)) < 0.01, tick and ("a %.2f ends %.1f"):format(tick.a, tick.x + tick.w))
-- The last page: the group's line stops at its middle (no bar below it).
local lBars = Bars(lb)
local lTop = (function() for i, l in ipairs(drawn) do if l.category == lastPage then return (i - 1) * 22 end end end)()
local lowest = -1e9
for _, bar in ipairs(lBars) do
	if math.abs(bar.x - groupX) < 0.01 then lowest = math.max(lowest, bar.y + bar.h) end
end
Check("last page under the group: its line stops at the middle", lowest <= lTop + 11 + 0.01 and lowest > lTop,
	("bottom %.1f, line %d"):format(lowest, lTop))
-- The group's own line: a short square tick to its arrow (no turn), its
-- line down from its arrow bright (the page shown is under it), Interface's
-- line bright down to it.
local gBars = Bars(gb)
Check("group line: no rounded turn (its arrow is where the turn would go)", Find(gBars, function(b) return b.kind == "elbow" end) == nil)
local drop = Find(gBars, function(b) return b.kind == "bar" and math.abs(b.x - groupX) < 0.01 end)
Check("group line: its own line down from its arrow, bright", drop and drop.a > 0.4, drop and drop.a)
local uiTop = Find(gBars, function(b) return b.kind == "bar" and math.abs(b.x - uiX) < 0.01 and b.y < (b.y + b.h) - 5 end)
Check("group line: Interface's line above its middle bright", uiTop and uiTop.a > 0.4, uiTop and uiTop.a)
-- Interface's last line (past the group): its bar dim (past the path).
local lastBars = Bars(ButtonOf(lastUi))
local lastBar = Find(lastBars, function(b) return math.abs(b.x - uiX) < 0.01 end)
-- (Dim 0.12 since 2026-12-06, the user: "a little bit more faded"; was 0.22.)
Check("Interface's last line: its line dim, 0.12 (past the page shown)", lastBar and math.abs(lastBar.a - 0.12) < 0.001,
	lastBar and lastBar.a)
-- Every line off the path the same dim, the turns too: the group's last page.
local dimAll = true
for _, bar in ipairs(Bars(lb)) do
	if math.abs(bar.a - 0.12) > 0.001 then dimAll = false end
end
Check("the group's last page (off the path): every bar and turn at 0.12", dimAll and #Bars(lb) > 0, #Bars(lb))
-- Labels: Interface and the group gold, the page itself and Cinematic not.
Check("lit path: Interface and the group labels gold", Gold(ub) and Gold(gb))
Check("lit path: the page shown's own label not gold", not Gold(pb))
-- Hover sets the font again: gold put back by the hook.
ub:GetScript("OnEnter")(ub)
Check("hover: Interface's label still gold", Gold(ub))
-- The page moves out from under the group: the group's label white again.
panel.current = lastUi
list:CreateCategories()
Check("page moved to Interface's last line: the group's label white again", not Gold(ButtonOf(group)))
Check("page moved: Interface still gold", Gold(ButtonOf(ui)))
-- Another addon's line in a pooled button: no guides, no gold. Drawn second,
-- in the button Interface (gold, with guides) had; a line under another
-- addon's top line, so its own font is white, not the game's gold.
local other = setmetatable({ name = "OtherAddon", id = 999, subcategories = {}, expanded = true },
	getmetatable(root))
local otherLine = setmetatable({ name = "OtherPage", id = 1000, subcategories = {}, expanded = false, parent = other },
	getmetatable(root))
other.subcategories[1] = otherLine
local before = ButtonOf(ui)
table.insert(roots, 1, other)
list:CreateCategories()
local ob = ButtonOf(otherLine)
Check("another addon's line in Interface's old button: no guides, no gold", ob == before and #Bars(ob) == 0
	and not Gold(ob) and not ob.cineTinted, ("same button %s, bars %d"):format(tostring(ob == before), #Bars(ob)))
table.remove(roots, 1)
list:CreateCategories()

-- No line stays gold (2026-12-07, the user's shot: Visions and Addons gold
-- with Profiles shown, now and then, never reproduced). Each way the game's
-- font set may go (color set with it, or left), a page under Visions, then
-- one under Addons, then Profiles: hover on every line, and lines reused by
-- the game before our next paint (Layout alone). Only the lit path gold, and
-- the top line (the game's own gold).
-- (Addons: Interface > Addons since 2026-12-09; the second hub with pages
-- now Interface, still called addons below.)
local visions, addons = Named(root, ns.L["Visions"]), Named(root, ns.L["Interface"])
-- (A top line with no lines under it: Profiles' till 2026-12-08, a Settings
-- tab since; the first such line now. Still called profiles below.)
local profiles
for _, top in ipairs(root.subcategories or {}) do
	if not profiles and not (top.subcategories and top.subcategories[1]) then profiles = top end
end
Check("Visions, Addons (each with pages) and a top line with none", visions and addons and profiles
	and visions.subcategories[1] and addons.subcategories[1])
local oddLogs = 0
local oldLog = ns.Log
ns.Log = function(kind, text, ...)
	if type(text) == "string" and text:find("not by us", 1, true) then oddLogs = oddLogs + 1 end
	if oldLog then return oldLog(kind, text, ...) end
end
-- (Every drawn line: gold only if it should be; the lines that aren't, named.)
local function WrongGold()
	local shown, wrong = panel.current, {}
	for i, l in ipairs(drawn) do
		local c = l.category
		local want
		if not c.parent then
			want = shown ~= c
		else
			local up = shown
			while up and up ~= c do up = up.parent end
			want = up == c and shown ~= c
		end
		if Gold(pool[i]) ~= want then wrong[#wrong + 1] = c.name .. (want and " (white)" or " (gold)") end
	end
	return #wrong == 0, table.concat(wrong, ", ")
end
local function HoverAll()
	for i = 1, #drawn do pool[i]:GetScript("OnEnter")(pool[i]) end
end
local function Go(c, open)
	for _, top in ipairs(root.subcategories) do top.expanded = false end
	ui.expanded, group.expanded = false, false
	if open then open.expanded = true end
	panel.current = c
end
if visions and addons and profiles and visions.subcategories[1] and addons.subcategories[1] then
	for _, keeps in ipairs({ false, true }) do
		fontKeepsColor = keeps
		local how = keeps and "font keeps color" or "font sets color"
		Go(visions.subcategories[1], visions)
		list:CreateCategories()
		HoverAll()
		local ok, wrong = WrongGold()
		Check(how .. ": a Visions page shown: only Visions gold", ok and Gold(ButtonOf(visions)), wrong)
		Go(addons.subcategories[1], addons)
		list:Layout() -- (reused by the game, not painted yet)
		_, wrong = WrongGold()
		Check(how .. ": an Addons page, lines reused before our paint: Visions not gold", not Gold(ButtonOf(visions)), wrong)
		list:CreateCategories()
		HoverAll()
		ok, wrong = WrongGold()
		Check(how .. ": an Addons page shown, after hover: only Addons gold", ok and Gold(ButtonOf(addons)), wrong)
		Go(profiles)
		list:Layout()
		ok, wrong = WrongGold()
		Check(how .. ": " .. profiles.name .. ", lines reused before our paint: nothing gold but the top line", ok, wrong)
		list:CreateCategories()
		HoverAll()
		list:Layout()
		HoverAll()
		ok, wrong = WrongGold()
		Check(how .. ": " .. profiles.name .. ", after paint, hover and reuse: nothing gold but the top line", ok, wrong)
	end
	fontKeepsColor = false
	Check("no line logged as gold not by us in all that", oddLogs == 0, oddLogs)
	-- Control: a line turned gold by someone else is logged (once), and painted
	-- back (the font set leaving the color, so the gold is still there for us).
	fontKeepsColor = true
	local pb2 = ButtonOf(profiles)
	pb2.Label:SetTextColor(1, 0.82, 0, 1)
	list:CreateCategories()
	Check("control: a line gold not by us is logged, and white again", oddLogs == 1 and not Gold(pb2), oddLogs)
	ButtonOf(visions).Label:SetTextColor(1, 0.82, 0, 1)
	list:CreateCategories()
	Check("control: logged once only", oddLogs == 1, oddLogs)
	fontKeepsColor = false
end
ns.Log = oldLog

-- The mark where the section you are in ends (2026-12-18, look A, only the
-- one you're in): a hairline under the last drawn line of the top group the
-- page shown is in; one mark in all, none with the group folded.
local function Marks()
	local out = {}
	for i, l in ipairs(drawn) do
		local t = pool[i].cineEnd
		if t and t:IsShown() then out[#out + 1] = l.category end
	end
	return out
end
local function Show(c)
	for _, top in ipairs(root.subcategories) do top.expanded = false end
	root.expanded = true
	return c
end
Show()
ui.expanded, group.expanded = true, true
panel.current = page
list:CreateCategories()
local marks = Marks()
local lastDrawnUi = lastUi
while lastDrawnUi.expanded and #lastDrawnUi.subcategories > 0 do
	lastDrawnUi = lastDrawnUi.subcategories[#lastDrawnUi.subcategories]
end
Check("section end: one mark, under the section's last drawn line", #marks == 1 and marks[1] == lastDrawnUi,
	#marks .. " " .. tostring(marks[1] and marks[1].name))
local eb = ButtonOf(lastDrawnUi)
local ex, ey, ew, eh = F.Rect(eb.cineEnd)
local bx, by = F.Rect(eb)
-- (From the group's spine, 10 in per level the line is under the top group, to
-- 6 past the longest name drawn under it: 2026-12-18, look E.)
local depth, up = 0, lastDrawnUi
while up and up ~= ui do depth = depth + 1 up = up.parent end
local longest = 0
for i, l in ipairs(drawn) do
	local c, under = l.category, false
	while c do if c == ui then under = true break end c = c.parent end
	if under and l.category ~= ui and pool[i].Label:GetLeft() then
		longest = math.max(longest, pool[i].Label:GetLeft() + pool[i].Label:GetStringWidth())
	end
end
Check("section end: on the line's bottom edge, 1 unit under it, from the spine to 6 past the longest name",
	math.abs((by - (ey + eh)) - 1) < 0.01 and math.abs(ex - (bx + 20 - 10 * depth)) < 0.01
		and longest > 0 and math.abs((ex + ew) - (longest + 6)) < 0.5,
	("gap %.2f, x %.1f (want %d), right %.1f (want %.1f)"):format(by - (ey + eh), ex - bx, 20 - 10 * depth, ex + ew, longest + 6))
Check("section end: as faint as the other guides (alpha 0.12)", math.abs(eb.cineEnd:GetAlpha() - 0.12) < 0.001, eb.cineEnd:GetAlpha())
-- The mark's line is the page shown (2026-12-18, "should overlap nicely"): the mark sits
-- ON that line's bottom edge (inside it, above its gold bar), not 1 below it.
local unselGap = by - (ey + eh)
panel.current = lastDrawnUi
list:CreateCategories()
marks = Marks()
local sb = ButtonOf(lastDrawnUi)
local _, sy, _, sh = F.Rect(sb.cineEnd)
local _, by2 = F.Rect(sb)
local selGap = by2 - (sy + sh)
local layer = sb.cineEnd.GetDrawLayer and sb.cineEnd:GetDrawLayer()
Check("section end: the last line shown, the mark overlaps its bottom edge (2 units nearer than under it)",
	#marks == 1 and marks[1] == lastDrawnUi and math.abs((unselGap - selGap) - 2) < 0.01,
	("gap %.2f, was %.2f, marks %d"):format(selGap, unselGap, #marks))
Check("section end: the last line shown, the mark is in the OVERLAY layer", layer == nil or layer == "OVERLAY", tostring(layer))
panel.current = page
list:CreateCategories()
local backTex = ButtonOf(lastDrawnUi).cineEnd
local _, backY, _, backH = F.Rect(backTex)
local _, backBy = F.Rect(ButtonOf(lastDrawnUi))
Check("section end: another page shown again, the mark is back 1 under the line", math.abs((backBy - (backY + backH)) - unselGap) < 0.01)
-- The mouse on the line (2026-12-18, a shot of a hovered last line showed two lines): the game's
-- hover bar ends at the line's bottom too, so the mark overlaps it as when picked; off again, back under.
local hb = ButtonOf(lastDrawnUi)
hb.IsMouseOver = function() return true end
hb:UpdateStateInternal()
local _, hy, _, hh = F.Rect(hb.cineEnd)
local _, hby = F.Rect(hb)
Check("section end: the mouse on the last line, the mark overlaps its bottom edge",
	math.abs((unselGap - (hby - (hy + hh))) - 2) < 0.01, ("gap %.2f, was %.2f"):format(hby - (hy + hh), unselGap))
hb.IsMouseOver = function() return false end
hb:UpdateStateInternal()
local _, hy2, _, hh2 = F.Rect(hb.cineEnd)
Check("section end: the mouse off again, the mark is back 1 under the line", math.abs((hby - (hy2 + hh2)) - unselGap) < 0.01)
-- The last page of the group shown: the group's own last line is not the end.
panel.current = lastPage
list:CreateCategories()
marks = Marks()
Check("section end: a page in the open group still marks the section's last line", #marks == 1 and marks[1] == lastDrawnUi)
-- Folded: no mark.
ui.expanded = false
list:CreateCategories()
Check("section end: the group folded, no mark", #Marks() == 0, #Marks())
-- Another top group: its own last line only, none left on the old one (pooled lines).
local vis = Named(root, ns.L["Visions"])
if vis and vis.subcategories[1] then
	vis.expanded = true
	panel.current = vis.subcategories[1]
	list:CreateCategories()
	marks = Marks()
	local want = vis.subcategories[#vis.subcategories]
	while want.expanded and #want.subcategories > 0 do want = want.subcategories[#want.subcategories] end
	Check("section end: another section shown, one mark under its last line only", #marks == 1 and marks[1] == want,
		#marks .. " " .. tostring(marks[1] and marks[1].name))
	-- A page that is Cinematic's own top line, or no page: none.
	panel.current = root
	list:CreateCategories()
	Check("section end: Cinematic's own line shown, no mark", #Marks() == 0, #Marks())
end
-- Another addon's line in a pooled button: no mark.
panel.current = page
ui.expanded, group.expanded = true, true
table.insert(roots, 1, other)
list:CreateCategories()
Check("section end: another addon's line has no mark", ButtonOf(otherLine).cineEnd == nil or not ButtonOf(otherLine).cineEnd:IsShown())
table.remove(roots, 1)
list:CreateCategories()
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
