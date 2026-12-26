-- Quest Sense's objects (Visions/QuestGlow.lua), the user at Forever's Fishing Traps, 2026-12-25: nothing lit beside one.
--   python -I Tools/offline/run.py Tools/offline/questobjectkinds.lua [forever|retail] < /dev/null
-- A kind learned (the game's tooltip once, or one looted or used that moved an objective) lights every one of it, till
-- its objective's done or the quest is gone; a mob's loot teaches nothing. While Quest Sense is lit: a usable object
-- nothing tells about lights too, a mailbox doesn't, and soft targeting looks all around and further, and goes back.
local client = arg and arg[1] or "forever"
local clock = dofile("Tools/offline/restclock.lua")
local pad = dofile("Tools/offline/gamepadmode.lua")
local failed = 0
local function Check(name, ok, got)
	if not ok then failed = failed + 1 end
	print(("%s %s%s"):format(ok and "PASS" or "FAIL", name, ok and "" or "  (got " .. tostring(got) .. ")"))
end
local tip, guid, name, cursor, have, need, kindOf, loot = false, nil, "Fishing Trap", "UnableInteract", 4, 7, "item", {}
local quests, junk = { 99143 }, 0
local function Trap(n, kind) return "GameObject-0-1-2-3-" .. (kind or 694772) .. "-" .. n end
local plate = { UnitFrame = { unit = "nameplate1" }, IsShown = function() return true end }
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(w)
	clock.Install()
	pad.Install(w)
	-- luacheck: push ignore 111 112 113 121 122
	GetGameTime = function() return 12, 0 end
	UnitGUID = function(unit) if unit == "softinteract" or unit == "nameplate1" then return guid end end
	UnitName = function(unit) if unit == "softinteract" and guid then return name end end
	UnitExists = function() return false end
	UnitIsGameObject = function() return guid ~= nil end
	SetUnitCursorTexture = function(texture) texture.GetAtlas = function() return "Crosshair_" .. cursor .. "_64" end
		texture:SetTexture(nil) return true end
	C_TooltipInfo = { GetUnit = function() return nil end, GetHyperlink = function() return nil end }
	C_QuestLog = {
		GetNumQuestLogEntries = function() return #quests end,
		GetQuestIDForLogIndex = function(i) return quests[i] end,
		GetQuestObjectives = function(id)
			if id == 99127 then return { { type = "item", finished = false, text = junk .. "/6 Shiny Junk", numFulfilled = junk } } end
			return { { type = "monster", finished = false, text = "0/9 Murloc slain", numFulfilled = 0 },
			{ type = kindOf, finished = have >= need, text = have .. "/7 Half-Eaten Fish", numFulfilled = have } }
		end,
		UnitIsRelatedToActiveQuest = function() return false end,
	}
	C_NamePlate = {
		GetNamePlates = function() return guid and { plate } or {} end,
		GetNamePlateForUnit = function(unit) return unit == "softinteract" and guid and plate or nil end,
	}
	GetNumLootItems = function() return #loot end
	GetLootSourceInfo = function(slot) return loot[slot], 1 end
	GameTooltip = setmetatable({ IsShown = function() return tip end }, { __index = function() return function() end end })
	for i = 1, 6 do
		_G["GameTooltipTextLeft" .. i] = { GetText = function() return ({ name, "A Net Disaster", have .. "/7 Half-Eaten Fish" })[i] end }
	end
	-- luacheck: pop
end)
-- Under a nameplate nothing can be measured (run q4053: the light asked for its own point, and Cinematic stopped).
do
	local light = ns.QuestGlowLight()
	local Point = light.GetPoint
	light.GetPoint = function(self, ...)
		local up = self
		while type(up) == "table" do
			if up == plate then error("Can't measure restricted regions") end
			up = up.GetParent and up:GetParent()
		end
		return Point(self, ...)
	end
end
clock.Watch(wow, { "Visions/QuestGlow.lua", "Visions/QuestSense.lua" })
pad.Pad(false)
ns.IsCineModeOn = function() return false end
ns.Reachable = function() return true end
local db, stored = ns.db, pad.stored
stored.SoftTargetInteractRange, stored.SoftTargetInteractArc = "15", "0"
ns.questSenseParked = nil -- (hidden for now: checked as it is unhidden)
db.questVision, db.questObjectGlow, db.questSense, db.hideObjectIcons = true, true, true, false
ns.BumpSettings()
local function Tick(seconds)
	ns.UpdateQuestGlow()
	clock.Advance(seconds or 0.5)
	ns.UpdateQuestGlow()
end
-- (Looking at another object: the lock let go first.)
local function At(g)
	guid = nil
	Tick(3)
	guid = g
	Tick()
	return ns.QuestGlowShown()
end
local function Changed() wow.Fire("QUEST_LOG_UPDATE") Tick() end
local function Forget() ns.chardb.questObjectKinds = nil wow.Fire("QUEST_LOG_UPDATE") end

Check("a trap nothing tells about: no light", not At(Trap(1)))
tip = true
Check("the game's tooltip once: lit", At(Trap(1)))
tip = false
Check("another trap, no tooltip: lit", At(Trap(2)))
Check("an object of another kind: not", not At(Trap(3, 111)))
Changed()
Check("the quest log changed: still known", At(Trap(4)))
have = 7
Changed()
Check("its objective done: no light", not At(Trap(5)))
have = 4
Changed()
Check("not done again: lit", At(Trap(5)))
wow.Fire("QUEST_REMOVED", 99143)
Check("the quest gone: forgotten", ns.chardb.questObjectKinds[99143] == nil and not At(Trap(5)))

local function Loot(from, moves, cast)
	Forget()
	Tick(11) -- (the last one's time up)
	guid = Trap(9)
	if cast then wow.Fire("UNIT_SPELLCAST_SENT", "player", "", "Cast-1", 1) end
	loot = from
	wow.Fire("LOOT_READY", true)
	wow.Fire("LOOT_OPENED", true)
	if moves then have = have + 1 end
	Changed()
	local known = At(Trap(10))
	have = 4
	Changed()
	return known
end
Check("one looted, the count moved: the next one lit", Loot({ Trap(9) }, true))
Check("cast on, then looted: the same", Loot({ Trap(9), Trap(9) }, true, true))
Check("looted, nothing moved: not", not Loot({ Trap(9) }, false))
Check("a mob's loot moved it: not", not Loot({ "Creature-0-1-1-1-95-1" }, true))
Check("a mob's loot with an object's in it: not", not Loot({ Trap(9), "Creature-0-1-1-1-95-1" }, true))
Check("a cast by it alone, a thing to collect: not", not Loot({}, true, true))
-- One trap with two quests' things in it, their counts one after the other.
quests[2] = 99127
Forget()
Tick(11)
guid, loot = Trap(9), { Trap(9) }
wow.Fire("LOOT_READY", true)
junk = 1
wow.Fire("QUEST_LOG_UPDATE")
have = 5
wow.Fire("QUEST_LOG_UPDATE")
local both = ns.chardb.questObjectKinds or {}
Check("two quests' things in one trap: both remembered", both[99127] and both[99127][694772] == 1 and both[99143]
	and both[99143][694772] == 2)
quests[2], have = nil, 4
kindOf = "object"
Forget()
Tick(11)
guid = Trap(9)
wow.Fire("UNIT_SPELLCAST_SENT", "player", "", "Cast-1", 1)
have = 5
Changed()
Check("one used (an objective to use things): the next one lit", At(Trap(10)))
kindOf, have = "item", 4
Forget()

-- Quest Sense: what nothing tells about, all around, further.
Check("held as ever", stored.SoftTargetInteractRange == "20" and stored.SoftTargetInteractArc == "1", stored.SoftTargetInteractRange)
Check("unknown, not lit without Quest Sense", not At(Trap(20)))
Cinematic_QuestSense()
Tick()
Check("Quest Sense: the unknown trap lit", ns.QuestGlowShown())
Check("and looks further, all around", stored.SoftTargetInteractRange == "40" and stored.SoftTargetInteractArc == "2",
	stored.SoftTargetInteractRange .. " " .. stored.SoftTargetInteractArc)
cursor = "Mail"
Check("a mailbox: not lit", not At(Trap(21, 5)))
cursor = "UnableInteract"
Cinematic_QuestSense()
Tick()
Check("Quest Sense over: the guess gone, the settings back", not ns.QuestGlowShown() and stored.SoftTargetInteractRange == "20"
	and stored.SoftTargetInteractArc == "1", stored.SoftTargetInteractRange)
-- A guess makes way for a known one at once.
ns.chardb.questObjectKinds = { [99143] = { [694772] = 2 } }
Changed()
Cinematic_QuestSense()
At(Trap(30, 111))
Check("a guess lit", ns.QuestGlowShown() and ns.QuestGlowLockProbe() == Trap(30, 111))
guid = Trap(31)
ns.UpdateQuestGlow()
Check("a known one picked: the light on it at once", ns.QuestGlowShown() and ns.QuestGlowLockProbe() == Trap(31), ns.QuestGlowLockProbe())
-- Ended in a fight: nothing blocked, back after it.
pad.Reset()
pad.Fight(true)
Cinematic_QuestSense()
Tick(3)
Check("over in a fight: nothing blocked", #pad.blocked == 0, #pad.blocked)
pad.Fight(false)
Tick(3)
Check("and the range back after it", stored.SoftTargetInteractRange == "20", stored.SoftTargetInteractRange)
Cinematic_QuestSense()
Tick(8)
Check("run out by itself: back", stored.SoftTargetInteractRange == "20" and stored.SoftTargetInteractArc == "1", stored.SoftTargetInteractRange)
db.questObjectGlow, db.questSense, db.questVision = false, false, false
ns.BumpSettings()
Tick(2)
Check("all off: yours back", stored.SoftTargetInteractRange == "15" and stored.SoftTargetInteractArc == "0", stored.SoftTargetInteractRange)
Check("no Lua error", not clock.errors, clock.lastError)
print(failed == 0 and "PASS questobjectkinds" or ("FAIL questobjectkinds: " .. failed))
if failed > 0 then os.exit(1) end
