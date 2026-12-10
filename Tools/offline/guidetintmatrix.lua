-- The settings list's label colors on a pooled line (Options.lua: menu.GuideTint), by
-- which line the button shows now and what it showed before (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-guide-tint-others.md):
--   python -I Tools/offline/run.py Tools/offline/guidetintmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/guidetintmatrix.lua forever --base <ref>
-- The game reuses its list's buttons for every addon's lines. Each cell: one button
-- showing a line (before), then shown again (now) on our line on the lit path, our
-- line off it, or another addon's; the game's font set either sets the color too or
-- keeps it (Forever keeps it: rule forever.fontstring.setfontobject-keeps-textcolor).
-- What's right: our lines gold on the path, their font's color off it; another
-- addon's line keeps the color it gave itself, and loses only a color we set on that
-- button (checkup 2026-12-09: GuideTint recolored every line to its font's color).
-- The list's stand-in: as Tools/offline/listguides.lua (copied, it changes on its own).
-- luacheck: push ignore 111 112 113 121 122 212 432
local client = arg and arg[1] or "forever"
local F = dofile("Tools/style-lab/frames.lua")
local panel, list, roots, pool, drawn = nil, nil, {}, {}, {}
fontKeepsColor = false -- (the stand-in's SetFontObject leaves the color, as the real one may)

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow)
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

local function Named(parent, name)
	for _, c in ipairs(parent and parent.subcategories or {}) do if c.name == name then return c end end
end

local root = roots[1]
local ui = Named(root, ns.L["Interface"])
local group
for _, c in ipairs(ui and ui.subcategories or {}) do
	if not group and c:HasSubcategories() and #c.subcategories >= 2 then group = c end
end
local page, lastPage = group.subcategories[1], group.subcategories[#group.subcategories]
local other = setmetatable({ name = "OtherAddon", id = 999, subcategories = {}, expanded = true }, getmetatable(root))
local otherLine = setmetatable({ name = "OtherPage", id = 1000, subcategories = {}, expanded = false, parent = other },
	getmetatable(root))
other.subcategories[1] = otherLine
table.insert(roots, 1, other)
root.expanded, ui.expanded, group.expanded = true, true, true
panel.current = page
list:CreateCategories() -- (painted: menu.ours, every button hooked)
local b = pool[1]
local lines = { ourspath = group, oursoff = lastPage, other = otherLine }
local function Show(c)
	b.elementData = { data = { category = c, indent = 10 } }
	b:UpdateStateInternal() -- (the game's, then our hook)
end
local function Name()
	local r, g, bl = b.Label:GetTextColor()
	local function Near(x, y) return math.abs(x - y) < 0.01 end
	if Near(r, 1) and Near(g, 0.82) and bl < 0.01 then return "gold" end
	if Near(r, 1) and Near(g, 1) and Near(bl, 1) then return "white" end
	if Near(r, 1) and g < 0.01 and bl < 0.01 then return "red" end
	return ("%.2f,%.2f,%.2f"):format(r, g, bl)
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "guide-tint-others",
	fixed = { client = client },
	dims = {
		{ "now", { "ourspath", "oursoff", "other" } },
		{ "before", { "ourspath", "oursoff", "othercustom" } },
		{ "font", { "sets", "keeps" } },
	},
	cell = function(c)
		fontKeepsColor = c.font == "keeps"
		if c.before == "othercustom" then
			Show(otherLine)
			b.Label:SetTextColor(1, 0, 0, 1) -- (the other addon's own color on its line)
		else
			Show(lines[c.before])
		end
		Show(lines[c.now]) -- (reused, or hovered: the game's font set and our hook)
		local got = Name()
		fontKeepsColor = false
		return got
	end,
	pins = {
		{ "now=ourspath", "gold" },
		{ "now=oursoff", "white" },
		{ "now=other", "white" },
		{ "now=other before=othercustom font=keeps", "red" },
	},
})
-- luacheck: pop
