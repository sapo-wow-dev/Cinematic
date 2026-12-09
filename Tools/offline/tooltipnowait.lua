-- The Tooltips page's No wait for list (Quest objective mobs) with the
-- tooltip's unit secret (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/tooltipnowait.lua < /dev/null
-- In a fight on WoW Forever a mob's tooltip gives its unit secret: the list
-- gave up and a quest mob's tooltip waited like any other (2026-11-23). Now
-- it goes by the unit frame's unit, else the mouseover token and the target
-- or plate that is the same unit. Old code: cases 3-5 and 7 said no.
-- PASS or FAIL per check.

local SECRET = setmetatable({}, { __tostring = function() return "SECRET" end })
-- luacheck: push ignore 111 112 113 121 122
local postCalls = {} -- the tooltip fill hooks (case 12 runs the unit one)
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	issecretvalue = function(value) return value == SECRET end
	Enum = Enum or {}
	rawset(Enum, "TooltipDataType", { Item = 0, Spell = 1, Unit = 2 })
	TooltipDataProcessor = { AllTypes = "ALL", AddTooltipPostCall = function(kind, fn)
		postCalls[kind] = fn
	end }
end)
-- luacheck: pop
local db = ns.db

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- The world as each case has it.
local world
local quest = {} -- [token] = true: a quest mob
-- luacheck: push ignore 111 112 113 121 122
UnitExists = function(unit) return world.exists[unit] == true end
UnitIsUnit = function(a, b)
	if world.sameSecret then return SECRET end
	return a == b or (world.same[a] == b) or (world.same[b] == a)
end
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlates = function()
	local list = {}
	for _, token in ipairs(world.plates or {}) do
		-- (Some plates carry their token only on UnitFrame.unit.)
		list[#list + 1] = world.frameTokens and { UnitFrame = { unit = token } } or { namePlateUnitToken = token }
	end
	return list
end
InCombatLockdown = function() return true end
-- luacheck: pop
local RealIsQuestMob = ns.IsQuestMob -- (case 11 asks the real one)
ns.IsQuestMob = function(unit) return quest[unit] == true end
ns.AddonUp = function() return false end

local tooltip = {
	GetUnit = function() return "Burly Rockjaw Trogg", world.unit end,
	GetOwner = function() return world.owner end,
	GetTooltipData = function() return { type = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit } end,
}

local function Case(name, setup, want, route)
	world = { exists = { mouseover = true }, same = {}, plates = {}, unit = SECRET, owner = UIParent }
	for k in pairs(quest) do quest[k] = nil end
	db.enabled, db.handleTooltips, db.tooltipNoWaitQuest, db.tooltipFullAfter = true, true, true, 2
	db.mouseover = true -- (the Tooltips page is under Mouseover's Show: Audit 2026-11-25, OK'd by the user)
	setup()
	local ok, yes = pcall(ns.TooltipSkipsWait, tooltip)
	local last = ns.tooltipNoWaitLast or {}
	Check(name, ok and yes == want and (route == nil or last.route == route),
		("got %s by %s, tried %s"):format(tostring(yes), tostring(last.route), tostring(last.tried)))
end

Check("0 the No wait check found", ns.TooltipSkipsWait ~= nil)
Case("1 readable unit, a quest mob: skips by the tooltip's unit", function()
	world.unit = "mouseover"
	quest.mouseover = true
end, true, "tooltip")
Case("2 readable unit, not a quest mob: waits (the target isn't asked)", function()
	world.unit = "mouseover"
	world.same.mouseover = "target"
	quest.target = true
end, false)
Case("3 secret unit, the mouseover a quest mob: skips (old: waited)", function()
	quest.mouseover = true
end, true, "mouseover")
Case("4 secret unit, mouseover unknown, it's the target, a quest mob: skips by the target (old: waited)", function()
	world.same.mouseover = "target"
	quest.target = true
end, true, "target")
Case("5 secret unit, it's a plate the quest check knows: skips by the plate (old: waited)", function()
	world.plates = { "nameplate1", "nameplate2" }
	world.same.mouseover = "nameplate2"
	quest.nameplate2 = true
end, true, "plate")
Case("5b the same, the plate's token only on its UnitFrame.unit", function()
	world.plates, world.frameTokens = { "nameplate3" }, true
	world.same.mouseover = "nameplate3"
	quest.nameplate3 = true
end, true, "plate")
Case("6 secret unit, nothing under the mouse: waits", function()
	world.exists.mouseover = false
	quest.mouseover = true
end, false)
Case("7 secret unit on a unit frame: its unit (old: waited)", function()
	world.owner = { unit = "target" }
	quest.target = true
end, true, "frame")
Case("8 secret UnitIsUnit: target and plates not taken as the mouseover", function()
	world.sameSecret = true
	world.plates = { "nameplate1" }
	quest.target, quest.nameplate1 = true, true
end, false)
Case("9 the row unticked: waits", function()
	db.tooltipNoWaitQuest = false
	quest.mouseover = true
end, false)
Case("10 After column at 0 (no wait anyway): no", function()
	db.tooltipFullAfter = 0
	quest.mouseover = true
end, false)

-- 11: the real quest check. A mob read twice with no quest line keeps that
-- no 30 s; its lines then say "1/10 slain" and the tooltip shows it. Old: the
-- kept no, the tooltip waited (log 2026-11-25: "quest mob=false (tooltip=true)"
-- 10 times; Torn Fin Tidehunter, user 2026-12-03). Now: read afresh, skips.
do
	local clock, lines = 100, {}
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return clock end
	UnitGUID = function(unit) return unit == "mouseover" and "Creature-0-1-2-3-4-555" or nil end
	UnitName = function(unit) return unit == "mouseover" and "Torn Fin Tidehunter" or nil end
	UnitIsPlayer = function() return false end
	UnitIsDead = function() return false end
	UnitCanAttack = function() return true end
	C_TooltipInfo = { GetUnit = function() return { lines = lines } end }
	-- luacheck: pop
	ns.IsQuestMob = RealIsQuestMob
	local first = RealIsQuestMob("mouseover")
	clock = clock + 3
	local second = RealIsQuestMob("mouseover")
	lines[1] = { leftText = "Torn Fin Tidehunter" }
	lines[2] = { leftText = " - 1/10 Torn Fin Tidehunter slain" }
	clock = clock + 3
	local kept = RealIsQuestMob("mouseover")
	Check("11a setup: two no reads, then the kept no (the old answer the tooltip got)",
		first == false and second == false and kept == false,
		("%s %s %s"):format(tostring(first), tostring(second), tostring(kept)))
	Case("11b a kept no, the lines now say quest mob: skips by a fresh read", function()
		world.unit = "mouseover"
	end, true, "tooltip")
	Check("11c the fresh read kept: the plates' answer is right now too", RealIsQuestMob("mouseover") == true)
	local okText, text = pcall(ns.DescribeQuestMob, "mouseover")
	Check("11d the dev log line says spent or not", okText and tostring(text):find("spent no", 1, true) ~= nil,
		tostring(text))
end

-- 12: the fill hook itself (OnUnitTooltip). It asked No wait once per name:
-- a "no" from the first fill held the whole wait when the next fill of that
-- name was a quest mob (hovered right after a corpse or another mob of the
-- name, or its quest lines came on a later fill). User 2026-12-09, Lashtail
-- Raptor waited. Old: 12b-12d waited. Now: asked again while waiting, when
-- the fill's line count changed; not on refills with the same lines (cost).
do
	local onUnit = postCalls[Enum.TooltipDataType.Unit]
	Check("12 setup: the unit fill hook found", type(onUnit) == "function")
	local left1 = UIParent:CreateFontString("GameTooltipTextLeft1")
	_G.GameTooltipTextLeft1 = left1
	local tip, lines, asks = GameTooltip, 2, 0
	rawset(tip, "NumLines", function() return lines end)
	rawset(tip, "GetUnit", function() return left1:GetText(), "mouseover" end)
	rawset(tip, "GetTooltipData", function() return { type = Enum.TooltipDataType.Unit } end)
	ns.IsQuestMob = function(unit)
		asks = asks + 1
		return quest[unit] == true
	end
	db.enabled, db.handleTooltips, db.tooltipNoWaitQuest, db.tooltipFullAfter = true, true, true, 2
	db.mouseover = true
	db.tooltipShowLevelFirst, db.tooltipShowLevelLater = false, true -- (the columns differ: a countdown)
	local function Fill(name, count, isQuest)
		for k in pairs(quest) do quest[k] = nil end
		quest.mouseover = isQuest or nil
		left1:SetText(name)
		lines = count
		onUnit(tip, { type = Enum.TooltipDataType.Unit })
	end
	local function Hover(name, count, isQuest)
		tip:Hide()
		local onHide = tip:GetScript("OnHide")
		if onHide then onHide(tip) end
		tip:SetOwner(UIParent)
		Fill(name, count, isQuest)
		tip:Show()
		local onShow = tip:GetScript("OnShow")
		if onShow then onShow(tip) end
	end
	local function State()
		local after, noWait, countdown = ns.TooltipWaitState()
		return ("After look %s, no wait %s, countdown %s"):format(tostring(after), tostring(noWait),
			tostring(countdown))
	end
	local function Wants(name, after, noWait, countdown)
		local a, n, c = ns.TooltipWaitState()
		Check(name, a == after and n == noWait and c == countdown, State())
	end

	Hover("Lashtail Raptor", 4, true)
	Wants("12a a quest mob's first fill: After look, no wait", true, true, false)
	Hover("Lashtail Raptor", 2, false) -- (a corpse: no quest lines)
	Wants("12a2 a corpse of the name: waits", false, false, true)
	Fill("Lashtail Raptor", 4, true) -- (the next one, no hide between)
	Wants("12b a quest mob after a corpse of its name, no hide: After look at once (old: waited)", true, true, false)
	Hover("Lashtail Raptor", 2, false)
	-- (OnHide with its owner still read: shown again at once by the same
	-- owner, the game carries it on.)
	tip:GetScript("OnHide")(tip)
	tip:Hide()
	tip:SetOwner(UIParent)
	Fill("Lashtail Raptor", 4, true)
	tip:Show()
	tip:GetScript("OnShow")(tip)
	Wants("12c the same, with a quick hide between (carried on): After look (old: waited)", true, true, false)
	Hover("Lashtail Raptor", 2, false) -- (filled before its quest lines came)
	Fill("Lashtail Raptor", 4, true)
	Wants("12d its quest lines on a later fill: After look (old: waited)", true, true, false)
	Hover("Kurzen Jungle Fighter", 3, false)
	asks = 0
	for _ = 1, 10 do Fill("Kurzen Jungle Fighter", 3, false) end
	Check("12e refills with the same lines while waiting: not asked again (cost)", asks == 0, asks .. " asks")
	Wants("12e2 still waiting, countdown kept", false, false, true)
	Fill("Kurzen Jungle Fighter", 4, false)
	Wants("12f lines changed, still not a quest mob: still waiting, countdown not restarted", false, false, true)
end

-- 13: Visions left out. ns.IsQuestMob is then the parts' stand-in, always no
-- (Modules.lua), and every quest mob waited: the user's report 2026-12-09
-- (q7595: loadVisions false; River Crocolisk's own line "0/2 Large River
-- Crocolisk Skin", type 8, completed false). Now the tooltip's own lines say.
-- Old: 13a waited.
do
	local realLoaded, realGetData = ns.ModuleLoaded, tooltip.GetTooltipData
	local data
	ns.ModuleLoaded = function(name) return name ~= "visions" and realLoaded(name) end
	ns.IsQuestMob = function() return false end -- (the stand-in)
	tooltip.GetTooltipData = function() return data end
	local OBJ = Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestObjective or 8
	local function Lines(objective)
		data = { type = Enum.TooltipDataType.Unit, lines = { { leftText = "River Crocolisk", type = 2 },
			{ leftText = "Level 31", type = 0 }, { leftText = "Supply and Demand", type = 17 }, objective } }
	end
	Lines({ leftText = "0/2 Large River Crocolisk Skin", type = OBJ, completed = false })
	Case("13a Visions left out, the tooltip's own open objective line: skips (old: waited)", function()
		world.unit = "mouseover"
	end, true, "own lines")
	Lines({ leftText = "2/2 Large River Crocolisk Skin", type = OBJ, completed = true })
	Case("13b Visions left out, its objective done: waits", function() world.unit = "mouseover" end, false)
	Lines({ leftText = "1/2 Large River Crocolisk Skin", type = OBJ })
	Case("13c Visions left out, no completed field, 1/2 by its text: skips", function()
		world.unit = "mouseover"
	end, true, "own lines")
	Lines({ leftText = "Beast", type = 0 })
	Case("13d Visions left out, no quest line: waits", function() world.unit = "mouseover" end, false)
	ns.ModuleLoaded, tooltip.GetTooltipData = realLoaded, realGetData
	Lines({ leftText = "0/2 Large River Crocolisk Skin", type = OBJ, completed = false })
	Case("13e Visions loaded: its quest check's answer stands (no own-line read)", function()
		world.unit = "mouseover"
	end, false)
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
