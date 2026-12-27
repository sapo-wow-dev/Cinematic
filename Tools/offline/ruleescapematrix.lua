-- Escape with the rule editor open (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-27-rule-editor-escape.md, B236):
--   python -I Tools/offline/run.py Tools/offline/ruleescapematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/ruleescapematrix.lua forever --base <ref>
-- Escape or another key, with the editor opened and the key pressed in a fight or out of one, the first opening or one
-- after an Escape. Each cell: whether the editor's still up, whether the key goes on to the game (its Escape closes the
-- settings), and whether the hidden editor still takes keys. The rule: out of fights Escape closes only the editor; every
-- other key goes on; nothing is asked of the keyboard in a fight (the game refuses it there).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local fight = false
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
InCombatLockdown = function() return fight end
local asked = false
for _, name in ipairs({ "EnableKeyboard", "SetPropagateKeyboardInput" }) do
	wow.Methods[name] = function(self, on)
		if fight then asked = true return end
		self["_" .. name] = on
	end
end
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
local function Open()
	ns.OpenRuleEditor({ key = "minimap", label = "Row", Text = function() return "combat" end, SetText = function() end,
		Close = function() end })
	return _G.CinematicRuleEditor
end
-- (A key pressed: the editor's if it takes them, on to the game as it says. Escape there closes the settings.)
local function Press(editor, key)
	local takes = editor:IsShown() and editor._EnableKeyboard and editor:GetScript("OnKeyDown")
	if takes then takes(editor, key) end
	return not takes or editor._SetPropagateKeyboardInput ~= false
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "rule-escape",
	fixed = { client = client },
	dims = {
		{ "key", { "ESCAPE", "W" } },
		{ "opened", { "peace", "fight" } },
		{ "pressed", { "peace", "fight" } },
		{ "before", { "first", "again" } },
	},
	cell = function(c)
		fight, asked = false, false
		local editor = _G.CinematicRuleEditor
		if editor then editor:Hide() end
		if c.before == "again" then
			editor = Open()
			Press(editor, "ESCAPE")
			editor:Hide()
		end
		fight = c.opened == "fight"
		editor = Open()
		fight = c.pressed == "fight"
		local on = Press(editor, c.key)
		local up = editor:IsShown()
		fight = false
		editor:Hide()
		return ("editor=%s game=%s%s"):format(up and "up" or "closed", on and "gets it" or "no", asked and " asked in a fight" or "")
	end,
	pins = {
		{ "", "editor=up game=gets it" },
		{ "key=ESCAPE opened=peace pressed=peace", "editor=closed game=no" },
	},
})
