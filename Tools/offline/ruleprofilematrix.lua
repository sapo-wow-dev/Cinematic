-- The rule editor left open while the profile changes under it (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-27-rule-editor-profile.md):
--   python -I Tools/offline/run.py Tools/offline/ruleprofilematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/ruleprofilematrix.lua forever --base <ref>
-- A row's rule open on profile A (one of its own or none; untouched, a whole one typed, one not finished), then B picked, the
-- account's B back (this character's own let go), or A reset, and the editor closed after. Each cell: the row's rule where
-- you are now; A's, once you're back on it. The rule: B's stays B's, A gets what closing the editor there would have left.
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
InCombatLockdown = function() return false end
ns.SwitchProfileLayout = function() end -- (no Edit Mode here)
local KEY, HAD, WHOLE, HALF, OTHER = "bottomleft", "combat and calm", "combat and rain", "combat and", "resting"
local P = { asked = {}, Touched = function() end, kit = { controls = {}, Tooltip = function() end, Refresh = function() end } }
local line = { key = KEY, label = "Row", alone = true, page = { rows = {} } }
-- luacheck: pop

local function Rule() return type(ns.db.frameRules) == "table" and ns.db.frameRules[KEY] or "none" end
local function Put(rule)
	ns.db.frameRules = type(ns.db.frameRules) == "table" and ns.db.frameRules or {}
	ns.db.frameRules[KEY] = rule ~= "none" and rule or nil
	ns.SaveProfile()
end
ns.db.profiles = ns.db.profiles or {}
ns.db.profiles.A, ns.db.profiles.B = { combatFadeDelay = 3 }, { combatFadeDelay = 3 }

dofile("Tools/offline/matrix.lua").Run({
	name = "rule-profile",
	fixed = { client = client },
	dims = {
		{ "way", { "pick", "account", "reset" } },
		{ "had", { "none", "rule" } },
		{ "other", { "none", "rule" } },
		{ "typed", { "nothing", "whole", "half" } },
	},
	cell = function(c)
		local editor = _G.CinematicRuleEditor
		if editor then editor:Hide() end
		ns.chardb.profile = nil
		ns.SetProfile("B")
		Put(c.other == "rule" and OTHER or "none")
		if c.way == "account" then ns.SetCharacterProfile(true) end
		ns.SetProfile("A")
		Put(c.had == "rule" and HAD or "none")
		ns.EditShowRule(P, line, "Row")
		editor = _G.CinematicRuleEditor
		if c.typed ~= "nothing" then editor.SetRuleText(c.typed == "whole" and WHOLE or HALF) end
		if c.way == "pick" then ns.SetProfile("B") elseif c.way == "account" then ns.SetCharacterProfile(false) else ns.ResetProfile() end
		editor:Hide()
		local here = Rule()
		if c.way == "reset" then return here end
		ns.chardb.profile = nil
		ns.SetProfile("A")
		return here .. "; A: " .. Rule()
	end,
	pins = {
		{ "other=none", "none; A: none" },
		{ "other=rule", OTHER .. "; A: none" },
		{ "other=none had=rule", "none; A: " .. HAD },
		{ "other=rule had=rule", OTHER .. "; A: " .. HAD },
		{ "other=none typed=whole", "none; A: " .. WHOLE },
		{ "other=rule typed=whole", OTHER .. "; A: " .. WHOLE },
		{ "way=reset", "none" },
	},
})
