-- The rule editor's "..." menu (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-28-rule-editor-menu.md, B259 and B260):
--   python -I Tools/offline/run.py Tools/offline/rulemenuescapematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rulemenuescapematrix.lua forever --base <ref>
-- act=escape: Escape with a menu up or not, pressed with the rule, Find a word or neither typed in. The rule: a menu up is
-- what closes, the editor stays; none up, as before (the rule's box and no box: the editor; Find a word: only its focus).
-- act=follow: a row picked in Follow a row, with what's in the editor (untouched, a whole rule, one half typed, nothing).
-- The rule: the row's own rule is what closing the editor would have left, and it follows the row picked.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	for _, name in ipairs({ "MainMenuBar", "MultiBarBottomLeft" }) do
		if not rawget(_G, name) then CreateFrame("Frame", name, UIParent) end
	end
end)
local menuUp = false
local manager = { IsAnyMenuOpen = function() return menuUp end, CloseMenus = function() menuUp = false end }
Menu = setmetatable({ GetManager = function() return manager end }, { __index = Menu })
InCombatLockdown = function() return false end
local hide, show = wow.Methods.Hide, wow.Methods.Show
wow.Methods.Hide = function(self)
	local was = self._shown ~= false
	hide(self)
	local fn = was and self._scripts and self._scripts.OnHide
	if fn then fn(self) end
end
wow.Methods.Show = function(self)
	local was = self._shown ~= false
	show(self)
	local fn = not was and self._scripts and self._scripts.OnShow
	if fn then fn(self) end
end
-- luacheck: pop
local db, KEY, LEADER = ns.GetDB(), "bottomleft", "mainbar"
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
ns.BumpSettings()
ns.BuildManagedList()
local HAD, WHOLE, HALF = "combat and calm", "combat and rain", "combat and"
local kit = { controls = {}, Tooltip = function() end, Refresh = function() end }
local function Key() return KEY end
local row = ns.GridRow(kit, UIParent, 0, { always = false, groups = { 1 }, edit = true }, {
	menus = { { { "World", function() return true end, function() end } } },
	follow = { key = Key, choices = function() return { { LEADER, "Action bar 1" } } end },
	rule = { key = Key, label = function() return "Action bar 2" end, grid = { world = true },
		words = function() return { "world" } end, apply = function() end },
})
local function Open()
	db.rowFollow, db.frameRules = {}, { [KEY] = HAD }
	ns.BumpSettings()
	ns.CloseRuleEditor()
	ns.OpenRuleEditor(row.RuleTarget())
	return _G.CinematicRuleEditor
end
-- The menu's Follow a row, its first row picked.
local function PickLeader(editor)
	local pick
	local Real = ns.ContextMenu
	ns.ContextMenu = function(_, build)
		local stub
		stub = setmetatable({}, { __index = function() return function() return stub end end })
		local inside = setmetatable({ CreateRadio = function(_, label, _, fn)
			if label:find("^Action bar 1") then pick = fn end
			return stub
		end }, { __index = stub })
		build(nil, setmetatable({ CreateButton = function(_, label) return label == ns.L["Follow a row"] and inside or stub end },
			{ __index = stub }))
	end
	editor.menuButton:GetScript("OnClick")(editor.menuButton)
	ns.ContextMenu = Real
	assert(pick, "Follow a row's Action bar 1")
	pick()
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "rule-menu",
	fixed = { client = client },
	dims = {
		{ "act", { "escape-menu", "escape-none", "follow" } },
		{ "with", { "rule", "find", "neither", "untouched", "whole", "half", "nothing" } },
	},
	cell = function(c)
		local keys = c.with == "rule" or c.with == "find" or c.with == "neither"
		if keys == (c.act == "follow") then return "-" end
		local editor = Open()
		if c.act == "follow" then
			if c.with ~= "untouched" then editor.SetRuleText(({ whole = WHOLE, half = HALF, nothing = "" })[c.with]) end
			PickLeader(editor)
			local out = ("rule=%s follows=%s editor=%s"):format(tostring(db.frameRules[KEY]), tostring(ns.RowLeader(KEY)),
				editor:IsShown() and "up" or "closed")
			ns.CloseRuleEditor()
			return out
		end
		menuUp = c.act == "escape-menu"
		editor.SetTyping(c.with == "rule")
		if c.with == "rule" then editor.box:GetScript("OnEscapePressed")(editor.box)
		elseif c.with == "find" then editor.find:GetScript("OnEscapePressed")(editor.find)
		else editor:GetScript("OnKeyDown")(editor, "ESCAPE") end
		local out = ("menu=%s editor=%s"):format(menuUp and "up" or "closed", editor:IsShown() and "up" or "closed")
		menuUp = false
		editor.SetTyping(false)
		ns.CloseRuleEditor()
		return out
	end,
	pins = {
		{ "", "-" },
		{ "act=escape-menu with=rule", "menu=closed editor=up" },
		{ "act=escape-menu with=find", "menu=closed editor=up" },
		{ "act=escape-menu with=neither", "menu=closed editor=up" },
		{ "act=escape-none with=rule", "menu=closed editor=closed" },
		{ "act=escape-none with=find", "menu=closed editor=up" },
		{ "act=escape-none with=neither", "menu=closed editor=closed" },
		{ "act=follow with=untouched", "rule=combat and calm follows=mainbar editor=closed" },
		{ "act=follow with=whole", "rule=combat and rain follows=mainbar editor=closed" },
		{ "act=follow with=half", "rule=combat and calm follows=mainbar editor=closed" },
		{ "act=follow with=nothing", "rule=nil follows=mainbar editor=closed" },
	},
})
