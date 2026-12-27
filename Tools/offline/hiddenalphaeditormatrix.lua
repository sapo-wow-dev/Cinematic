-- Opacity while hidden in a row's Rule editor, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-hidden-alpha-editor-follow.md):
--   python -I Tools/offline/run.py Tools/offline/hiddenalphaeditormatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/hiddenalphaeditormatrix.lua --base <ref>
-- A real grid row (UI/GridRows.lua) for action bar 2, its rule button
-- clicked open in the real editor (UI/RuleEditor.lua) and hovered: what the
-- editor's Opacity while hidden button says, its menu's "Same as CineMode"
-- choice, and the tooltip's opacity line.
-- States: the CineMode tab's 0% or 20%; the row's own value (none, 50%);
-- following action bar 1 or not, and action bar 1's own value (none, 30%).
-- Each cell also gives what the row draws at (ns.RowHiddenAlpha, Frames.lua).
-- The rule (fix card): "Same" is what the row gets without a value of its
-- own: the row it follows's own, else the CineMode tab's; the tooltip names
-- the row's opacity when it isn't the CineMode tab's.
-- (Before the fix "Same" always said the tab's: "Same (0%)" for a row
-- following one at 30%, drawn at 30%.)
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	for _, name in ipairs({ "MainMenuBar", "MultiBarBottomLeft" }) do
		if not rawget(_G, name) then CreateFrame("Frame", name, UIParent) end
	end
end)
local db = ns.GetDB()
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
ns.BumpSettings()
ns.BuildManagedList()

local KEY, LEADER = "bottomleft", "mainbar"
local function Key() return KEY end
local kit = { controls = {}, Tooltip = function() end, Refresh = function() end }
local row = ns.GridRow(kit, UIParent, 0, { always = false, groups = { 1 }, edit = true }, {
	menus = { { { "World", function() return true end, function() end } } },
	follow = { key = Key, choices = function() return { { LEADER, "Action bar 1" } } end },
	hiddenAlpha = { key = Key },
	rule = { key = Key, label = function() return "Action bar 2" end,
		grid = { world = true }, words = function() return { "world" } end },
})
-- Its rule button: the child whose OnClick opens the editor.
local opened
local Open = ns.OpenRuleEditor
ns.OpenRuleEditor = function(target, ...)
	opened = target
	return Open(target, ...)
end
local ruleButton
for _, child in ipairs({ row:GetChildren() }) do
	local click = child.GetScript and child:GetScript("OnClick")
	if click and not ruleButton and not child.icon then
		opened = nil
		pcall(click, child)
		if opened then ruleButton = child end
	end
end
assert(ruleButton, "the row's rule button")
local lines = {}
local addLine = GameTooltip.AddLine
GameTooltip.AddLine = function(self, text, ...)
	lines[#lines + 1] = text
	if addLine then return addLine(self, text, ...) end
end
-- luacheck: pop

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "hidden-alpha-editor",
	fixed = { client = client },
	dims = {
		{ "tab", { "0", "20" } },
		{ "own", { "none", "50" } },
		{ "follow", { "no", "yes" } },
		{ "leaderOwn", { "none", "30" } },
	},
	cell = function(c)
		db.hiddenAlpha = tonumber(c.tab) / 100
		db.rowHiddenAlpha = {}
		if c.own ~= "none" then db.rowHiddenAlpha[KEY] = tonumber(c.own) / 100 end
		if c.leaderOwn ~= "none" then db.rowHiddenAlpha[LEADER] = tonumber(c.leaderOwn) / 100 end
		db.rowFollow = c.follow == "yes" and { [KEY] = LEADER } or {}
		ns.BumpSettings()
		-- The editor, opened from the row as a click does.
		local editor = _G.CinematicRuleEditor
		if editor then editor:Hide() end
		ruleButton:GetScript("OnClick")(ruleButton)
		editor = _G.CinematicRuleEditor
		if editor and editor:GetScript("OnUpdate") then editor:GetScript("OnUpdate")(editor, 1) end
		-- Its line in the "..." menu, and that one's first choice, "Same as CineMode (x%)".
		local said, same = "no button", "none"
		local Menu = ns.ContextMenu
		ns.ContextMenu = function(_, build)
			-- (Any other call answers a stand-in that takes any call.)
			local stub
			stub = setmetatable({}, { __index = function() return function() return stub end end })
			local inside = setmetatable({ CreateRadio = function(_, label)
				if same == "none" then same = label end
				return stub
			end }, { __index = stub })
			build(nil, setmetatable({ CreateButton = function(_, label)
				if not label:find("Opacity while hidden") then return stub end
				said = label
				return inside
			end }, { __index = stub }))
		end
		local ok, err = pcall(editor.menuButton:GetScript("OnClick"), editor.menuButton)
		if not ok then same = "error " .. tostring(err) end
		ns.ContextMenu = Menu
		editor:Hide()
		-- Its tooltip.
		for i = #lines, 1, -1 do lines[i] = nil end
		ruleButton:GetScript("OnEnter")(ruleButton)
		local tip = "none"
		for _, line in ipairs(lines) do
			if type(line) == "string" and line:find("Opacity while hidden") then tip = line end
		end
		GameTooltip:Hide()
		return ("editor=%s menu=%s tip=%s drawn=%d%%"):format(said, same, tip,
			math.floor(ns.RowHiddenAlpha(KEY) * 100 + 0.5))
	end,
	pins = {
		-- No value of its own, following no one or one without its own: the tab's.
		{ "tab=0", "editor=Opacity while hidden: Same (0%) menu=Same as CineMode (0%) tip=none drawn=0%" },
		{ "tab=20", "editor=Opacity while hidden: Same (20%) menu=Same as CineMode (20%) tip=none drawn=20%" },
		-- Following one with its own: that one's, drawn and said.
		{ "tab=0 follow=yes leaderOwn=30",
			"editor=Opacity while hidden: Same (30%) menu=Same as CineMode (30%) tip=Opacity while hidden: 30% drawn=30%" },
		{ "tab=20 follow=yes leaderOwn=30",
			"editor=Opacity while hidden: Same (30%) menu=Same as CineMode (30%) tip=Opacity while hidden: 30% drawn=30%" },
		-- Its own 50%: its own, whatever it follows; "Same" isn't picked.
		{ "own=50 tab=0", "editor=Opacity while hidden: 50% menu=Same as CineMode (0%) tip=Opacity while hidden: 50% drawn=50%" },
		{ "own=50 tab=20", "editor=Opacity while hidden: 50% menu=Same as CineMode (20%) tip=Opacity while hidden: 50% drawn=50%" },
		-- (Its own, following one with its own: "Same" would give that one's.)
		{ "own=50 follow=yes leaderOwn=30",
			"editor=Opacity while hidden: 50% menu=Same as CineMode (30%) tip=Opacity while hidden: 50% drawn=50%" },
	},
})
