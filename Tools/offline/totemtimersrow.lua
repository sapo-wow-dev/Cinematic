-- The totem timers' Show in row (totemtimers, Unit Frames, 2026-12-12): split
-- off the Totem bar's, following the Player frame till it's given settings of
-- its own (ns.FOLLOW_DEFAULTS, ns.SetRowLeader), and what that means for
-- settings from before. What's drawn: totemtimersmatrix.lua.
--   python -I Tools/offline/run.py Tools/offline/totemtimersrow.lua [forever|retail] < /dev/null
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local playerFrame, timersParent
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	InCombatLockdown = function() return false end
	for _, name in ipairs({ "PlayerFrame", "TotemFrame", "MultiCastActionBarFrame" }) do
		CreateFrame("Frame", name, UIParent)
	end
	playerFrame = PlayerFrame
	timersParent = playerFrame -- (in the player frame, as the game has it)
	TotemFrame.GetParent = function() return timersParent end
end)
-- luacheck: pop
local db = ns.db
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local function Has(list, value)
	for _, each in ipairs(list or {}) do
		if each == value then return true end
	end
	return false
end

-- 1: the rows.
local rows, at, hoverRows = {}, {}, 0
for i, item in ipairs(ns.COMBAT_SHOW) do rows[item.key], at[item.key] = item, i end
for _, item in ipairs(ns.HOVER_ROWS) do
	if item.key == "totemtimers" then hoverRows = hoverRows + 1 end
end
Check(rows.totemtimers and rows.totemtimers.page == "units" and Has(rows.totemtimers.frames, "TotemFrame"),
	"a Show in row totemtimers in Unit Frames, over TotemFrame")
Check(at.totemtimers == at.petframe + 1, "right after the pet frame")
Check(not Has(rows.totems.frames, "TotemFrame") and rows.totems.page == "bars" and #rows.totems.frames == 11,
	"the Totem bar's row: the bar only, in Action Bars")
Check(hoverRows == 1 and ns.HoverRowFor({ name = "TotemFrame", group = "player" }) == "totemtimers",
	"one Mouseover row, the same key")

-- 2: every way to ask the row, as the Player frame's answer, for settings
-- from before: the player's own Totem bar ones change nothing of it.
local LISTS = { combatShow = ns.IsCombatShowOn, enemyShow = ns.IsEnemyShowOn, cineShow = ns.IsCineShowOn,
	cityShow = ns.IsCityShowOn, worldShow = ns.IsWorldShowOn, instanceShow = ns.IsInstanceShowOn }
local function Same(text)
	local off = {}
	for list, Is in pairs(LISTS) do
		if (Is("totemtimers") and true or false) ~= (Is("player") and true or false) then off[#off + 1] = list end
	end
	Check(#off == 0 and ns.RuleTest("totemtimers") == ns.RuleTest("player")
		and ns.RowHiddenAlpha("totemtimers") == ns.RowHiddenAlpha("player"), text .. " " .. table.concat(off, " "))
end
Same("fresh settings: as the Player frame")
for list in pairs(LISTS) do db[list].totems, db[list].player = true, false end
db.frameRules.totems, db.rowHiddenAlpha.totems = "always", 0.7
Same("custom Totem bar, Player frame all off: as the Player frame")
Check(ns.IsCombatShowOn("totems") == true and ns.RuleTest("totems") ~= nil and ns.RowHiddenAlpha("totems") == 0.7,
	"the Totem bar keeps its custom settings")
db.frameRules.player, db.rowHiddenAlpha.player = "combat", 0.3
Same("a rule and an opacity on the Player frame: the timers' too")
Check(db.rowFollow.totemtimers == nil and db.combatShow.totemtimers == nil and db.frameRules.totemtimers == nil,
	"nothing saved for it")
local saved = ns.ProfileSettings and ns.ProfileSettings(ns.ActiveProfile())
Check(saved and saved.rowFollow.totemtimers == nil, "nor in the profile")

-- 3: its settings row, as the grid makes it.
local kit = { controls = {}, Tooltip = function() end, Refresh = function() end }
local COLUMNS = { { "Always", ns.IsCineShowOn, "cineShow" }, { "In combat", ns.IsCombatShowOn, "combatShow" } }
local function Parts(key) return ns.ListRowParts(function() return key end, COLUMNS, nil, nil, {}) end
local target
ns.OpenRuleEditor = function(t) target = t end
local parts = Parts("totemtimers")
local row = ns.GridRow(kit, UIParent, 0, { always = false, groups = { 1 }, edit = true }, {
	menus = parts.menus,
	follow = { key = function() return "totemtimers" end,
		choices = function() return { { "player", "Player frame" }, { "target", "Target frame" } } end },
	hiddenAlpha = { key = function() return "totemtimers" end },
	rule = { key = function() return "totemtimers" end, label = function() return "Totem timers" end,
		grid = parts.grid, words = parts.words, apply = parts.apply },
})
for _, child in ipairs({ row:GetChildren() }) do
	local click = child.GetScript and child:GetScript("OnClick")
	if click and not target and not child.icon then pcall(click, child) end
end
Check(target and target.follow and target.follow.leader() == "player", "its editor: follows the Player frame")
Check(target and target.opacity == nil, "no opacity of its own offered while it follows it")
-- A tick on the Player frame's row: the timers go on with it.
db.frameRules.player = nil
local entry = Parts("player").menus[1][1]
local before = ns.IsCombatShowOn("player")
entry[3]()
Check(ns.IsCombatShowOn("player") ~= before and db.combatShow.totemtimers == nil
	and ns.IsCombatShowOn("totemtimers") == ns.IsCombatShowOn("player"), "the Player frame ticked: the timers with it")
-- Its own settings: from the Player frame's, rule too, then apart.
db.frameRules.player = "combat"
if target then target.follow.set(nil) end
Check(db.rowFollow.totemtimers == false and ns.FollowKey("totemtimers") == "totemtimers" and ns.TotemTimersApart(),
	"None: its own settings, kept as such")
Check(db.frameRules.totemtimers == "combat" and ns.IsCombatShowOn("totemtimers") == ns.IsCombatShowOn("player"),
	"they start as the Player frame's, its rule too")
Check(ns.RowHiddenAlpha("totemtimers") == 0.3, "and its opacity while hidden")
db.frameRules.player = nil
local was = ns.IsCombatShowOn("totemtimers")
entry[3]()
Check(ns.IsCombatShowOn("totemtimers") == was and db.frameRules.totemtimers == "combat",
	"the Player frame edited then: the timers stay")

-- 4: a saved table and a profile code keep "its own settings"; a table from
-- before the row still follows.
db.offUntilPicked = nil -- (a profile picked: nothing's saved before that)
local copy = ns.ProfileForSharing and ns.ProfileForSharing(ns.ActiveProfile())
Check(type(copy) == "table" and copy.rowFollow and copy.rowFollow.totemtimers == false, "shared settings carry it")
local code = ns.ExportProfile(ns.ActiveProfile(), true)
local read, why = ns.ReadSharedProfile(code)
Check(read and read.settings.rowFollow.totemtimers == false and read.settings.combatShow.totems == true,
	"a profile code carries it, and the Totem bar's: " .. tostring(why or "ok"))
if target then target.follow.set("player") end
Check(db.rowFollow.totemtimers == "player" and not ns.TotemTimersApart(), "back to following it")
db.rowFollow = { totems = "mainbar" } -- (a list from before)
Check(ns.FollowKey("totemtimers") == "player" and ns.FollowKey("totems") == "mainbar",
	"a Follow list from before: the timers follow the Player frame, the Totem bar its own")
-- 5: an addon puts them on a spot of their own (DaylightUI's way): the Totem
-- bar decides to start with, as before they had a row. Their own settings hold.
db.rowFollow = {}
timersParent = UIParent
ns.StartTotemTimers()
Check(ns.FollowKey("totemtimers") == "totems" and ns.IsCombatShowOn("totemtimers") == ns.IsCombatShowOn("totems")
	and ns.RuleTest("totemtimers") == ns.RuleTest("totems"), "put elsewhere: they follow the Totem bar")
db.rowFollow.totemtimers = false
Check(ns.FollowKey("totemtimers") == "totemtimers", "with its own settings there: still its own")
db.rowFollow.totemtimers, timersParent = nil, playerFrame
ns.StartTotemTimers()
Check(ns.FollowKey("totemtimers") == "player", "back in the player frame: the Player frame again")

-- 6: the built-in profiles say nothing of it: it follows there too.
local said = {}
for _, profile in ipairs(ns.BUILTIN_PROFILES) do
	for key, value in pairs(ns.ProfileBase(profile.name)) do
		if type(value) == "table" and key ~= "hoverGroups" and value.totemtimers ~= nil then
			said[#said + 1] = profile.name .. "." .. key
		end
	end
end
Check(#said == 0, "no built-in profile sets it " .. table.concat(said, " "))
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
