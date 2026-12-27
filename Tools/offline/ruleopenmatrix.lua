-- A row's rule clicked again while its editor is open (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-27-rule-editor-reopened.md, B232):
--   python -I Tools/offline/run.py Tools/offline/ruleopenmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/ruleopenmatrix.lua forever --base <ref>
-- A row (a grid's, a grid's without dropdowns, an Interface page's line), with a rule of its own or none, its editor open
-- with something typed (whole, or not finished), then the rule or the pen clicked again and the editor closed untouched.
-- Each cell: the row's saved rule after. The rule: what closing the first editor would have left.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local hide = wow.Methods.Hide
wow.Methods.Hide = function(self)
	local was = self._shown ~= false
	hide(self)
	local fn = was and self._scripts and self._scripts.OnHide
	if fn then fn(self) end
end
local db, KEY = ns.GetDB(), "bottomleft"
local HAD, WHOLE, HALF = "combat and calm", "combat and rain", "combat and"
local kit = { controls = {}, Tooltip = function() end, Refresh = function() end }
local function Make(grid)
	return ns.GridRow(kit, UIParent, 0, { always = false, groups = { 1 }, edit = true }, {
		menus = { { { "World", function() return true end, function() end } } },
		liveRule = function() return "world" end,
		rule = { key = function() return KEY end, label = function() return "Row" end, grid = grid,
			words = function() return { "world" } end, apply = function() end },
	})
end
local rows = { grid = Make({ world = true }), ticks = Make(nil) }
local function Clicks(row)
	local rule, pen, opened
	local Open = ns.OpenRuleEditor
	ns.OpenRuleEditor = function() opened = true end
	for _, child in ipairs({ row:GetChildren() }) do
		local click = child.GetScript and child:GetScript("OnClick")
		if click and child.icon then pen = pen or child end
		if click and not child.icon and not rule then
			opened = nil
			pcall(click, child)
			if opened then rule = child end
		end
	end
	ns.OpenRuleEditor = Open
	return rule, pen
end
local clicks = { grid = { Clicks(rows.grid) }, ticks = { Clicks(rows.ticks) } }
local line = { key = KEY, label = "Row", alone = true, page = { rows = {} } }
local P = { asked = {}, Touched = function() end, kit = kit }
-- luacheck: pop

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "rule-reopened",
	fixed = { client = client },
	dims = {
		{ "row", { "grid", "ticks", "line" } },
		{ "had", { "none", "rule" } },
		{ "typed", { "whole", "half" } },
		{ "click", { "rule", "pen" } },
	},
	cell = function(c)
		local editor = _G.CinematicRuleEditor
		if editor then editor:Hide() end
		db.frameRules = db.frameRules or {}
		db.frameRules[KEY] = c.had == "rule" and HAD or nil
		local Rule, Pen
		if c.row == "line" then
			if c.click == "pen" then return "no pen" end
			Rule = function() ns.EditShowRule(P, line, "Row") end
		else
			local rule, pen = unpack(clicks[c.row])
			Rule = function() rule:GetScript("OnClick")(rule) end
			Pen = function() pen:GetScript("OnClick")(pen) end
		end
		Rule()
		editor = _G.CinematicRuleEditor
		editor.SetRuleText(c.typed == "whole" and WHOLE or HALF)
		if c.click == "pen" then Pen() else Rule() end
		editor:Hide()
		local now = db.frameRules[KEY]
		return now == nil and "none" or now == "" and "blank" or now
	end,
	pins = {
		{ "typed=whole", WHOLE },
		{ "typed=half had=rule", HAD },
		{ "typed=half had=none", "none" },
		-- (The pen on a row without dropdowns: back to its ticks, no rule.)
		{ "row=ticks click=pen", "none" },
		{ "row=line click=pen", "no pen" },
	},
})
