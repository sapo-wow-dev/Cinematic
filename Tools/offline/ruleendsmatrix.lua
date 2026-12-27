-- How a rule being typed ends (the audit kit's matrix, Tools/offline/matrix.lua; fix cards
-- Tools/audits/2026-12-27-rule-editor-logout.md, B233, and 2026-12-27-rule-editor-unfinished.md, B234):
--   python -I Tools/offline/run.py Tools/offline/ruleendsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/ruleendsmatrix.lua forever --base <ref>
-- Whose rule (a row's, a trigger's Only if, a combat sound's), what's typed (a whole one, one not finished, nothing), and
-- how it ends: the editor closed, or a /reload with it open. Each cell: what's saved. The rule: a whole one or none is
-- saved, one not finished leaves the one it had, however it ends.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	rawset(_G, "CinematicDB", { resetKept = true })
end)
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
local row = ns.GridRow(kit, UIParent, 0, { always = false, groups = { 1 }, edit = true }, {
	menus = { { { "World", function() return true end, function() end } } },
	rule = { key = function() return KEY end, label = function() return "Row" end, grid = { world = true },
		words = function() return { "world" } end, apply = function() end },
})
-- A trigger's own page and the combat sounds' section, their rule buttons found by what they open.
ns.AddCustomTrigger("key:2", nil, nil, "Test scene")
local lib = ns.TriggerLibList()[1]
ns.OpenTriggerPage(lib)
if ns.MakeLazyPages then ns.MakeLazyPages("test") end
ns.OpenTriggerPage(lib)
local Open, opened = ns.OpenRuleEditor
local buttons = {}
local made = CreateFrame
local created = {}
CreateFrame = function(...)
	local frame = made(...)
	created[#created + 1] = frame
	return frame
end
local content = made("Frame", nil, UIParent)
db.combatSounds = ns.FormatCombatSounds({ { edge = "in", rule = HAD, sounds = {} } })
local stack = { Add = function(_, frame) return frame end }
ns.CombatSoundRulesSection(ns.lowHealthKit, content, stack, false, true)
ns.lowHealthKit.Refresh()
CreateFrame = made
ns.OpenRuleEditor = function(target) opened = target end
for _, frame in ipairs(created) do
	local click = frame.GetScript and frame:GetScript("OnClick")
	if click and not buttons.sound then
		opened = nil
		pcall(click, frame)
		if opened and tostring(opened.label):find("%d") then buttons.sound = opened end
	end
end
local rules = {}
for _, control in ipairs(ns.lowHealthKit.controls or {}) do
	if type(control) == "table" and control.GetScript then rules[#rules + 1] = control end
end
for _, frame in ipairs(wow.frames or {}) do rules[#rules + 1] = frame end
for _, frame in ipairs(rules) do
	local click = not buttons.trigger and frame.GetScript and frame:GetScript("OnClick")
	if click and debug.getinfo(click, "S").source:find("TriggersPage", 1, true) then
		opened = nil
		pcall(click, frame)
		if opened then buttons.trigger = opened end
	end
end
ns.OpenRuleEditor = Open
-- luacheck: pop

local Matrix = dofile("Tools/offline/matrix.lua")
local function Sound() return (ns.ParseCombatSounds(db.combatSounds)[1] or {}).rule end
Matrix.Run({
	name = "rule-ends",
	fixed = { client = client },
	dims = {
		{ "whose", { "row", "trigger", "sound" } },
		{ "typed", { "whole", "half", "nothing" } },
		{ "ends", { "closed", "reload" } },
	},
	cell = function(c)
		db.frameRules = db.frameRules or {}
		db.frameRules[KEY] = HAD
		local target
		if c.whose == "row" then
			target = row.RuleTarget()
		else
			target = assert(buttons[c.whose], "its rule button")
			target.Close(HAD)
		end
		ns.OpenRuleEditor(target)
		local editor = _G.CinematicRuleEditor
		editor.SetRuleText(c.typed == "whole" and WHOLE or c.typed == "half" and HALF or "")
		if c.ends == "reload" then wow.Fire("PLAYER_LOGOUT") else editor:Hide() end
		local now
		if c.whose == "row" then
			now = db.frameRules[KEY]
		elseif c.whose == "trigger" then
			now = target.Text()
		else
			now = Sound()
		end
		if editor:IsShown() then
			target.Close(HAD)
			editor:Hide()
		end
		return (now == nil or now == "") and "none" or now
	end,
	pins = {
		{ "typed=whole", WHOLE },
		{ "typed=half", HAD },
		{ "typed=nothing", "none" },
	},
})
