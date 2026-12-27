-- Undo and Redo in the rule editor (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-27-rule-editor-undo.md, B235):
--   python -I Tools/offline/run.py Tools/offline/ruleundomatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/ruleundomatrix.lua forever --base <ref>
-- A rule changed by typing or by a click, once or twice, then undone, or undone and done again. Each cell: the rule after,
-- and whether the "..." menu offers Redo. The rule: Undo gives what was there before the change, Redo the change.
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
wow.Methods.SetText = function(self, text)
	self._text = text
	self._cur = #tostring(text or "")
end
wow.Methods.GetText = function(self) return self._text end
wow.Methods.SetCursorPosition = function(self, at) self._cur = at end
wow.Methods.GetCursorPosition = function(self) return self._cur or 0 end
local now = 100
GetTime = function() return now end
IsShiftKeyDown = function() return false end
-- luacheck: pop

local START, ONE, TWO = "combat", "combat and rain", "combat and rain and calm"
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "rule-undo",
	fixed = { client = client },
	dims = {
		{ "how", { "typed", "clicked" } },
		{ "changes", { "1", "2" } },
		{ "back", { "undo", "undo-all", "undo-redo" } },
	},
	cell = function(c)
		ns.OpenRuleEditor({ key = "minimap", label = "Row", Text = function() return START end, SetText = function() end,
			Close = function() end })
		local editor = _G.CinematicRuleEditor
		local box = editor.box
		editor.SetTyping(c.how == "typed")
		for n = 1, tonumber(c.changes) do
			now = now + 5
			if c.how == "typed" then
				box:SetText(n == 1 and ONE or TWO)
				box:GetScript("OnTextChanged")(box, true)
			else
				editor.Insert(n == 1 and "rain" or "calm")
			end
		end
		editor.Undo()
		if c.back == "undo-all" then for _ = 1, 3 do editor.Undo() end end
		if c.back == "undo-redo" then editor.Redo() end
		local redo = "no"
		local Menu = ns.ContextMenu
		ns.ContextMenu = function(_, build)
			local stub
			stub = setmetatable({}, { __index = function() return function() return stub end end })
			build(nil, setmetatable({ CreateButton = function(_, label)
				if label == ns.L["Redo"] then redo = "yes" end
				return stub
			end }, { __index = stub }))
		end
		editor.menuButton:GetScript("OnClick")(editor.menuButton)
		ns.ContextMenu = Menu
		local text = box:GetText()
		editor:Hide()
		return ("%s, redo=%s"):format(text, redo)
	end,
	pins = {
		{ "back=undo changes=1", START .. ", redo=yes" },
		{ "back=undo changes=2", ONE .. ", redo=yes" },
		{ "back=undo-all", START .. ", redo=yes" },
		{ "back=undo-redo changes=1", ONE .. ", redo=no" },
		{ "back=undo-redo changes=2", TWO .. ", redo=no" },
	},
})
