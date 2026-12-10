-- Show while the spellbook is open (Action bars tab, barsWithSpellbook)
-- brings up the action bars' whole Mouseover group, not just the buttons
-- (the audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/spellbookgroupmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/spellbookgroupmatrix.lua forever --base <ref>
-- The default groups, a frames pass in CineMode with the macros window open
-- or not, the setting on or off, the Mouseover groups page on or off. Each
-- cell: the groups the pass brought up (presets) and whether /cine why says
-- the micro menu (a member, not a bar row) is up for the window.
-- The rule (the user, 2026-12-10): with the window open, all of the action
-- bars' group, art, micro menu, bags, XP bar, as on hovering the bars; on any
-- Edit Mode layout. Page off = no groups at all (the buttons alone, as before).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	MouseIsOver = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
end)
local macros = CreateFrame("Frame", "MacroFrame", UIParent)
local db = ns.db
db.handleFrames = true
db.hoverGroups = nil -- (the default groups)
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
local upList
local partsOff = ns.SetUnitPartsOff
ns.SetUnitPartsOff = function(groups, groupsUp, ...)
	upList = {}
	for group in pairs(groupsUp or {}) do upList[#upList + 1] = group.preset or group.name or "?" end
	table.sort(upList)
	return partsOff(groups, groupsUp, ...)
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "spellbook-group",
	fixed = { client = client },
	dims = {
		{ "window", { "macros", "none" } },
		{ "setting", { "on", "off" } },
		{ "page", { "on", "off" } },
	},
	cell = function(c)
		db.mouseover = c.page == "on"
		db.barsWithSpellbook = c.setting == "on"
		if c.window == "macros" then macros:Show() else macros:Hide() end
		now = now + 30
		upList = nil
		local ok, err = pcall(ns.UpdateFrames, true, 0.05)
		local why = ns.SpellbookRowUp("micro", false)
		macros:Hide()
		db.mouseover, db.barsWithSpellbook = true, true
		if not ok then return "pass: " .. tostring(err) end
		return ("up=%s micro=%s"):format(upList and (#upList > 0 and table.concat(upList, ",") or "none") or "unasked",
			tostring(why))
	end,
	pins = {
		{ "window=none", "up=none micro=false" },
		{ "setting=off", "up=none micro=false" },
		-- (Page off: the pass hands no groups on at all.)
		{ "page=off", "up=none micro=false" },
		-- (Every group holding a bar row: the side bars' and bars 6-8's hold
		-- only those bars, which came up before too.)
		{ "window=macros setting=on page=on", "up=bars,bars68,side micro=true" },
	},
})
-- luacheck: pop
