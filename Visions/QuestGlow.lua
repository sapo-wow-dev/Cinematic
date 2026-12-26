-- Cinematic: Quest Vision's glow on quest objects (questObjectGlow, Vision
-- page): the thing on the ground you pick up or use for a quest objective
-- glows gold, with the quest mark over it. The game's soft targeting picks
-- one object to interact with at a time (the "softinteract" unit, the
-- nearest in front of you) and, with the settings below, gives it a
-- nameplate: the glow goes on that plate. So it's one object at a time, the
-- one your interact key would use.
-- A quest object: the game shows its quest cursor over it, or says it's
-- related to a quest you're on, or its name is in an objective you haven't
-- finished, or it's of a kind that gave you one before (KINDS below).
-- Unreadable (secret) counts as no. While Quest Sense is lit (QuestSense.lua)
-- it looks behind you and further out too, and lights a usable object nothing
-- tells about, while a quest near needs one (Guessed).
local _, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Visions/QuestGlow.lua")
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)

local SOFT = "softinteract"
local CHECK_EVERY = 0.15

-- The game settings held while it's on (the player's own come back after):
-- soft targeting of things to interact with, keyboard and mouse too, out to
-- 20 yards in front of you (out of reach too), with a plate and icon for
-- objects (the game gives objects no plate without their icon). The icons
-- it brings are hidden bar the ones you'd see anyway (see UpdateIcon).
-- (Secure: nameplate settings wait for the end of a fight.) Not playerWins:
-- the game changes some of these itself (the object icon as you log in,
-- soft targeting with gamepad mode), which would have let go of them and
-- lost your own values. Held instead: written again (KeepHeld) and put back
-- as they were when you untick it.
local CVARS = ns.CVarSet("Quest soft targeting", "Quest Vision: interact soft targeting and object icons",
	{ secure = true, values = {
		SoftTargetInteract = "3", SoftTargetInteractRange = "20", SoftTargetInteractArc = "1",
		SoftTargetInteractOnlyInRange = "0", SoftTargetNameplateInteract = "1",
		SoftTargetIconGameObject = "1", nameplateGameObjectMaxDistance = "60",
	} })

-- What Quest Sense has soft targeting look for, and what it goes back to (KeepHeld writes them, the range not in a
-- fight). The game holds each object to its own range too, whatever's asked here: a Fishing Trap from 10 yards in
-- front, never behind you (run qf245).
local REACH = { [false] = { range = "20", arc = "1" }, [true] = { range = "40", arc = "2" } } -- (arc 2: all around you)

-- Quest Vision's Hide object icons (hideObjectIcons): the game's icon and name
-- over the object soft targeting picks (a gear on a gate...) kept off while
-- the glow isn't holding the settings above. The game turns them on again as
-- you log in (a player's retail, gamepad mode), so it's held, not set once;
-- yours comes back when you untick it. (padTemps: with WoW Forever's gamepad
-- UI on the game lays its own 1 over it, so ours is laid over that.)
local ICON_CVARS = ns.CVarSet("Object icons hidden", "Quest Vision: Hide object icons",
	{ padTemps = true, values = { SoftTargetIconGameObject = "0" } })

local function Known(value)
	return not (issecretvalue and issecretvalue(value))
end

local function Ask(fn, ...)
	if not fn then
		return false
	end
	local ok, value = pcall(fn, ...)
	return ok and Known(value) and value and true or false
end

-- The game's quest cursors (Interface\Cursor, and retail's newer ones in its
-- Crosshair folder), by file number as a texture reads them back: made once,
-- from their names.
local QUEST_CURSORS = { "Quest", "QuestRepeatable", "QuestTurnIn", "QuestInteract", "CampaignQuest",
	"CampaignQuestTurnIn", "LegendaryQuest", "LegendaryQuestTurnIn", "Important", "ImportantTurnIn", "Recurring",
	"RecurringTurnIn", "Wrapper", "WrapperTurnIn" }
local CURSOR_FOLDERS = { "Interface\\Cursor\\", "Interface\\Cursor\\Crosshair\\" }
local probe = CreateFrame("Frame"):CreateTexture()
-- (And those over a thing to use or open, in reach or not. A mailbox, a vein, a herb have their own.)
local USE_CURSORS = { "Interact", "UnableInteract", "PickUp", "UnablePickUp", "LootAll", "UnableLootAll" }
local cursorFiles = {}

local function CursorFiles(names)
	local files = cursorFiles[names]
	if not files then
		files = {}
		cursorFiles[names] = files
		for _, folder in ipairs(CURSOR_FOLDERS) do
			for _, name in ipairs(names) do
				probe:SetTexture(nil)
				pcall(probe.SetTexture, probe, folder .. name)
				local file = probe:GetTexture()
				if type(file) == "number" and Known(file) then
					files[file] = true
				end
			end
		end
	end
	return files
end

-- The cursor the game would show over the unit: its file (number or path)
-- or atlas, or nil.
local function CursorOf(unit)
	if not SetUnitCursorTexture then
		return nil
	end
	probe:SetTexture(nil)
	if not pcall(SetUnitCursorTexture, probe, unit, nil, true) then
		return nil
	end
	local file = probe:GetTexture()
	local atlas = probe.GetAtlas and probe:GetAtlas()
	if file ~= nil and Known(file) then
		return file
	end
	if atlas ~= nil and Known(atlas) then
		return atlas
	end
	return nil
end

local function QuestCursor(cursor)
	if type(cursor) == "number" then
		return CursorFiles(QUEST_CURSORS)[cursor] or false
	end
	if type(cursor) == "string" then
		local name = cursor:lower()
		return (name:find("quest", 1, true) or name:find("important", 1, true) or name:find("recurring", 1, true)
			or name:find("wrapper", 1, true)) and not name:find("unable", 1, true) and true or false
	end
	return false
end

local function UseCursor(cursor)
	if type(cursor) == "number" then
		return CursorFiles(USE_CURSORS)[cursor] or false
	end
	local name = type(cursor) == "string" and cursor:lower() or ""
	return (name:find("interact", 1, true) or name:find("pickup", 1, true) or name:find("lootall", 1, true)) and true or false
end

-- The objectives you haven't finished, in lower case (made as needed, again
-- when the quest log changes). objectiveQuest, objectiveIndex: whose each is.
local objectives
local objectiveQuest, objectiveIndex = {}, {}

local function Objectives()
	if objectives then
		return objectives
	end
	objectives = {}
	wipe(objectiveQuest)
	wipe(objectiveIndex)
	local log = C_QuestLog
	if not (log and log.GetNumQuestLogEntries and log.GetQuestIDForLogIndex and log.GetQuestObjectives) then
		return objectives
	end
	pcall(function()
		for index = 1, log.GetNumQuestLogEntries() or 0 do
			local questID = log.GetQuestIDForLogIndex(index)
			local open = type(questID) == "number" and not ns.QuestDone(questID)
			for i, objective in ipairs(open and log.GetQuestObjectives(questID) or {}) do
				local text = objective.text
				if not objective.finished and type(text) == "string" and Known(text) then
					objectives[#objectives + 1] = text:lower()
					objectiveQuest[#objectives], objectiveIndex[#objectives] = questID, i
				end
			end
		end
	end)
	return objectives
end

-- Whether a quest you're on needs something picked up or used here: an
-- objective you haven't finished that's an object to use or an item to
-- collect, for a quest on the map you're in (any map where the game won't
-- say, or says no quest at all is here: quests without map data), and not
-- more than NEAR_YARDS from its area where the game says how far (a delve
-- quest's "complete the delve" is an object objective too). Soft targeting is
-- only held while one does: it picks every corpse and trainer you walk past
-- too, the game outlining each. Made as needed, again when the quest log or
-- zone changes and every RECHECK_EVERY seconds (as you move). The quest (for
-- the debug line) or nil.
local NEEDS_GLOW = { object = true, item = true }
local NEAR_YARDS, RECHECK_EVERY = 300, 5
local needed -- false: none
local neededAt = 0

local function Near(questID)
	local log = C_QuestLog
	if not log.GetDistanceSqToQuest then
		return true
	end
	local ok, distanceSq = pcall(log.GetDistanceSqToQuest, questID)
	return not (ok and type(distanceSq) == "number" and Known(distanceSq) and distanceSq > NEAR_YARDS * NEAR_YARDS)
end

-- Delve quests (retail's Delver's Call: "... delve completed" is an object
-- objective): by the quest's tag, or (where the game won't tag it) the word
-- in the objective's text.
local function DelveQuest(questID, objective)
	local log, tags = C_QuestLog, Enum and Enum.QuestTag
	if log.GetQuestTagInfo and tags and tags.Delve then
		local ok, info = pcall(log.GetQuestTagInfo, questID)
		if ok and type(info) == "table" and Known(info.tagID) and info.tagID == tags.Delve then
			return true
		end
	end
	local text = objective.text
	return type(text) == "string" and Known(text) and text:lower():find("delve", 1, true) ~= nil
end

local function NeededFor()
	if needed ~= nil and GetTime() - neededAt < RECHECK_EVERY then
		return needed or nil
	end
	needed = false
	neededAt = GetTime()
	local log = C_QuestLog
	if not (log and log.GetNumQuestLogEntries and log.GetQuestIDForLogIndex and log.GetQuestObjectives) then
		return nil
	end
	local elsewhere, anyHere
	pcall(function()
		for index = 1, log.GetNumQuestLogEntries() or 0 do
			local questID = log.GetQuestIDForLogIndex(index)
			if type(questID) == "number" and questID > 0 and not ns.QuestDone(questID) then
				local here = true
				if log.IsOnMap then
					local ok, onMap = pcall(log.IsOnMap, questID)
					here = not (ok and Known(onMap) and onMap == false)
				end
				anyHere = anyHere or here
				for _, objective in ipairs(log.GetQuestObjectives(questID) or {}) do
					if not objective.finished and NEEDS_GLOW[objective.type] and not DelveQuest(questID, objective) then
						if here and not Near(questID) then
							break
						elseif here then
							needed = questID
						else
							elsewhere = elsewhere or questID
						end
						break
					end
				end
			end
		end
	end)
	if not needed and not anyHere and elsewhere then
		needed = elsewhere
	end
	return needed or nil
end

local function NamedInObjective(unit)
	local ok, name = pcall(UnitName, unit)
	if not (ok and type(name) == "string" and Known(name) and #name > 2) then
		return false
	end
	name = name:lower()
	-- Or its last word, the thing it is ("Lightbloom-Infected Bitterbloom" for
	-- "Bitterblooms burned"), when that's long enough not to match by chance.
	local last = name:match("([%a']+)$")
	if last and #last < 5 then
		last = nil
	end
	for _, text in ipairs(Objectives()) do
		if text:find(name, 1, true) or (last and text:find(last, 1, true)) then
			return true
		end
	end
	return false
end

-- Whether the game's tooltip for it has a quest line (retail lists the
-- objective it counts for under the object's name).
local function QuestInTooltip(unit)
	local info, lineTypes = C_TooltipInfo, Enum and Enum.TooltipDataLineType
	if not (info and info.GetUnit and lineTypes) then
		return false
	end
	local ok, data = pcall(info.GetUnit, unit)
	if not (ok and type(data) == "table" and type(data.lines) == "table") then
		return false
	end
	for _, line in ipairs(data.lines) do
		local kind = line.type
		if Known(kind) and kind ~= nil and (kind == lineTypes.QuestObjective or kind == lineTypes.QuestTitle
			or kind == lineTypes.QuestPlayer) then
			return true
		end
	end
	return false
end

-- KINDS: objects known to count for an objective, by the kind's number in their GUID: one Fishing Trap known, all of
-- them light up. Learned from the game's tooltip (up only now and then: runs qcd40, q8275), and from one you looted or
-- used that moved an objective. ns.chardb.questObjectKinds[questID] = { [kind] = objective }, till the quest is gone.
local answers = {} -- by GUID, until the quest log changes

local function GUIDOf(unit)
	local ok, guid = pcall(UnitGUID, unit)
	return ok and type(guid) == "string" and Known(guid) and guid or nil
end

local function KindOf(guid)
	if not guid then return nil end
	local what, _, _, _, _, id = strsplit("-", guid)
	return what == "GameObject" and tonumber(id) or nil
end

local function Learn(kind, questID, index)
	local chardb = ns.chardb
	if not (chardb and kind and questID and index) then return end
	chardb.questObjectKinds = chardb.questObjectKinds or {}
	local kinds = chardb.questObjectKinds[questID] or {}
	chardb.questObjectKinds[questID] = kinds
	if kinds[kind] ~= index then
		kinds[kind] = index
		wipe(answers)
		ns.LogDetail("quest", ("objects of kind %d count for quest %d, objective %d"):format(kind, questID, index))
	end
end

local function KnownKind(unit)
	local all = ns.chardb and ns.chardb.questObjectKinds
	local kind = all and next(all) and KindOf(GUIDOf(unit))
	if not kind then return false end
	for i in ipairs(Objectives()) do
		local kinds = all[objectiveQuest[i]]
		if kinds and kinds[kind] == objectiveIndex[i] then return true end
	end
	return false
end

-- The object you just looted or used, and the counts then: { kind, at, loot, before }. Which one moved: Settle.
-- (Asked per cast and loot while a quest near needs an object, not otherwise: one small table.)
local USED_FOR = 10 -- seconds
local usedNow

local function ObjectCounts()
	local counts, log = {}, C_QuestLog
	pcall(function()
		for index = 1, log.GetNumQuestLogEntries() or 0 do
			local questID = log.GetQuestIDForLogIndex(index)
			if type(questID) == "number" and questID > 0 then
				for i, objective in ipairs(log.GetQuestObjectives(questID) or {}) do
					local have = objective.numFulfilled
					if NEEDS_GLOW[objective.type] and type(have) == "number" and Known(have) then
						counts[questID * 100 + i] = have + (objective.type == "object" and 0.5 or 0)
					end
				end
			end
		end
	end)
	return counts
end

local function Used(kind, loot)
	if not (kind and NeededFor()) then
		usedNow = nil
	elseif usedNow and usedNow.kind == kind and GetTime() - usedNow.at < USED_FOR then
		usedNow.loot = usedNow.loot or loot -- (cast on, then looted: the counts from before it)
	else
		usedNow = { kind = kind, at = GetTime(), loot = loot, before = ObjectCounts() }
	end
end

local function Settle()
	if not usedNow then return end
	if GetTime() - usedNow.at > USED_FOR then
		usedNow = nil
		return
	end
	-- (Every one that moved, kept till its time is up: one trap can hold two quests' things, their counts one after
	-- the other.)
	for key, have in pairs(ObjectCounts()) do
		local before = usedNow.before[key]
		-- (Something to collect: only if it was looted from the object, a mob can drop it meanwhile. .5: one to use.)
		if before and have > before and (usedNow.loot or have % 1 > 0) then
			Learn(usedNow.kind, math.floor(key / 100), key % 100)
			usedNow.before[key] = have
		end
	end
end

-- What the open loot is from: the one kind of object, or nil (a mob's in it, or two kinds).
local function LootKind()
	local found
	for slot = 1, GetNumLootItems and GetLootSourceInfo and GetNumLootItems() or 0 do
		local ok, guid = pcall(GetLootSourceInfo, slot)
		local kind = ok and type(guid) == "string" and Known(guid) and KindOf(guid)
		if not kind or found and found ~= kind then return nil end
		found = kind
	end
	return found
end

-- Whether the game's own tooltip, shown for this unit, lists one of your open objectives. A game object has no
-- unit tooltip data (C_TooltipInfo.GetUnit nil, GetHyperlink nil, a private SetUnit 0 lines), no quest cursor
-- (UnableInteract) and "related" false, yet the tooltip the game shows for it reads, for the Fishing Trap of A Net
-- Disaster: "Fishing Trap", "A Net Disaster", "4/7 Half-Eaten Fish" (run qcd40, 2026-12-16, Forever). Reads only the
-- tooltip's own lines, when it names this unit.
local function TipNames(unit)
	local tip = GameTooltip
	if not (tip and tip.IsShown and tip:IsShown()) then
		return false
	end
	local line = _G.GameTooltipTextLeft1
	local text = line and line.GetText and line:GetText()
	if not (type(text) == "string" and Known(text)) then
		return false
	end
	local ok, name = pcall(UnitName, unit)
	return ok and type(name) == "string" and Known(name) and name == text
end

local function QuestInGameTooltip(unit)
	if not TipNames(unit) then
		return false
	end
	local open = Objectives()
	for index = 2, 6 do
		local line = _G["GameTooltipTextLeft" .. index]
		local text = line and line.GetText and line:GetText()
		if type(text) ~= "string" then
			break
		end
		if Known(text) then
			text = text:lower()
			for i, objective in ipairs(open) do
				if objective == text then
					Learn(KindOf(GUIDOf(unit)), objectiveQuest[i], objectiveIndex[i])
					return true
				end
			end
		end
	end
	return false
end

-- Why an object counts (for the debug line), or nil.
local function QuestReason(unit)
	local cursor = CursorOf(unit)
	if QuestCursor(cursor) then
		return "cursor"
	end
	local log = C_QuestLog
	if Ask(log and log.UnitIsRelatedToActiveQuest, unit) then
		return "related"
	end
	if NamedInObjective(unit) then
		return "objective"
	end
	if QuestInTooltip(unit) then
		return "tooltip"
	end
	if KnownKind(unit) then
		return "known kind"
	end
	if QuestInGameTooltip(unit) then
		return "game tooltip"
	end
	return nil
end

local askedAt = {} -- guid -> when a "no" was last asked again (twice a second at most, not every frame)

local function IsQuestObject(unit)
	local guid = GUIDOf(unit)
	if not guid then
		return QuestReason(unit) ~= nil
	end
	-- (A "no" is asked again while the game's tooltip is up for this unit: it comes after the object is picked.)
	if answers[guid] == nil or (answers[guid] == false and (askedAt[guid] or 0) + 0.5 <= GetTime() and TipNames(unit)) then
		askedAt[guid] = GetTime()
		answers[guid] = QuestReason(unit) ~= nil
	end
	return answers[guid]
end

-- An object, not a creature: the game says so, or (older clients) it doesn't
-- "exist" as a unit.
local function IsObject(unit)
	if UnitIsGameObject then
		return Ask(UnitIsGameObject, unit)
	end
	return not Ask(UnitExists, unit)
end

-- Quest Sense lit: an object to use that nothing says is for a quest, lit all the same (a quest near needs one, or soft
-- targeting isn't held: Wanted). A chest or a door can be.
local function Guessed(unit)
	return ns.questSensing and IsObject(unit) and UseCursor(CursorOf(unit)) or false
end

-- An object's plate while the glow isn't holding its settings: the game's
-- own (retail turns object icons back on as you log in, tested in gamepad
-- mode), so the Name Style page leaves its name to the game (PlateParts).
function ns.GameOwnsObjectPlate(unit)
	return not CVARS.active and unit ~= nil and IsObject(unit)
end

-- The glow: a gold light round the object (below its plate), in one of three
-- looks (questObjectLook, QuestMarks.lua's ns.NewQuestLight), drawn whatever
-- the plate's own fade (CineMode fades it). Light and Ring stay while it's the
-- one you'd use. Flare: only for LIGHT_TIME seconds per object, then it fades
-- out over LIGHT_FADE (it hides a small object), a quest mark over it staying.
local LIGHT_TIME, LIGHT_FADE = 2.5, 1
local glow = CreateFrame("Frame")
glow:Hide()
glow:SetSize(110, 110)
glow:SetIgnoreParentAlpha(true)
do
	glow.light = ns.NewQuestLight(glow) -- (its place: GlowOn)
	local spot = CreateFrame("Frame", nil, glow)
	spot:SetSize(24, 24)
	spot:SetPoint("BOTTOM", glow, "TOP", 0, -30)
	local mark = spot:CreateTexture(nil, "OVERLAY")
	mark:SetAllPoints()
	glow.mark, glow.markSpot = mark, spot
end
ns.SetOnUpdate(glow, function(self)
	local light, since = self.light, GetTime() - (self.litAt or 0)
	-- (In over 0.3 s; Flare out again, and nothing drawn then.)
	local alpha = math.min(1, since / 0.3)
	if light.look == "flare" then alpha = math.min(1, (LIGHT_TIME + LIGHT_FADE - since) / LIGHT_FADE) end
	alpha = math.max(0, alpha)
	-- (Quest Sense: up as its wave gets there, with a flash.)
	if self.answerAt then
		local s = GetTime() - self.answerAt
		if s < 0 then
			if self.waits then alpha = 0 end
		elseif not light.Answer(s) then
			self.answerAt, self.waits = nil, nil
		end
	end
	if light:GetAlpha() ~= alpha then
		light:SetAlpha(alpha)
	end
	if alpha > 0 then light.Draw(since) end
end)

-- guid: the object's, so the light comes back only for another one (kept
-- after the glow goes: back on the same object, no light again).
local function GlowOn(plate, guid)
	local look = ns.Setting("questObjectLook")
	-- (placed: kept here, never read off it: under a nameplate GetPoint errors, run q4053.)
	if glow.light.look ~= look or glow.placed ~= look then
		glow.placed = look
		glow.light.Set(look)
		-- (Light and Ring end just above the object, by its plate: its size on the screen isn't told, and a ring at a
		-- fixed drop for its foot lay on the water behind a trap near you, the user 2026-12-25.)
		glow.light:ClearAllPoints()
		glow.light:SetPoint("CENTER", glow, "CENTER", 0, look == "flare" and -24 or -8)
	end
	glow.markSpot:SetShown(look == "flare")
	if look == "flare" then
		ns.SizeQuestMark(glow.mark, glow.markSpot, true)
		ns.SetQuestMark(glow.mark)
	end
	if glow.guid ~= guid or (not guid and glow.plate ~= plate) then
		glow.guid = guid
		glow.litAt = GetTime()
		if ns.questSensing then
			glow.answerAt, glow.waits = math.max(GetTime(), glow.senseAt or 0), true
			glow.litAt = glow.answerAt - 0.2
			glow.light.Answer(nil)
		end
	end
	if glow.plate ~= plate then
		glow.plate = plate
		glow:SetParent(plate)
		glow:SetIgnoreParentAlpha(true)
		glow:SetFrameLevel((plate.GetFrameLevel and plate:GetFrameLevel() or 0) + 10)
		glow:ClearAllPoints()
		glow:SetPoint("CENTER", plate, "CENTER", 0, -40)
		-- Retail gives objects' plates their name, where the mark would sit:
		-- the mark goes just above it (the name itself hidden: see UpdateIcon).
		local mark, name = glow.markSpot, plate.UnitFrame and plate.UnitFrame.name
		mark:ClearAllPoints()
		if not (ns.isRetail and type(name) == "table" and pcall(mark.SetPoint, mark, "BOTTOM", name, "TOP", 0, 2)) then
			mark:ClearAllPoints()
			mark:SetPoint("BOTTOM", glow, "TOP", 0, -30)
		end
	end
	if not glow:IsShown() then
		glow:Show()
	end
end

-- Quest Sense's key: its wave reaches the object then. (One lit already flashes then, one it lights comes up then.)
function ns.QuestGlowAnswer(at)
	glow.senseAt = at
	if glow:IsShown() then glow.answerAt, glow.waits = at, nil end
end

local function GlowOff()
	if glow.answerAt then
		glow.answerAt, glow.waits = nil, nil
		glow.light.Answer(nil)
	end
	if glow:IsShown() then
		glow:Hide()
		glow.goneAt = GetTime()
	end
	glow.plate = nil
	glow:SetParent(nil)
end

-- (For the offline checks and the test: the light, its look in .look.)
function ns.QuestGlowLight() return glow.light end

-- Whether an object glows now (Quest Vision's part of the minimap button's glow).
function ns.QuestGlowShown()
	return glow:IsShown() and true or false
end

-- The lit object's spot, or the one lit up to `seconds` ago (just picked up): where its burst goes.
function ns.QuestGlowSpot(seconds)
	if glow:IsShown() or glow.goneAt and GetTime() - glow.goneAt < seconds then return glow.light end
end

local function Wanted()
	return ns.db and ns.QuestVisionSetting("questObjectGlow") and NeededFor() and true or false
end

-- The object soft targeting picked and its plate, if it has one: plate, or nil.
local function SoftPlate()
	if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then
		return nil
	end
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, SOFT)
	return ok and plate or nil
end

-- Soft targeting switches between objects as you walk and turn, so the glow
-- stays on the object it lit up (lock) for at least LOCK_TIME seconds, and
-- after that until you've moved LOCK_YARDS from where it lit up (by time
-- alone where the game won't say where you are). It lets go sooner when that
-- object loses its plate (looted, out of range) or stops counting for a quest.
local LOCK_TIME, LOCK_YARDS = 2, 5
local lock -- { guid, at, x, y }

local function Position()
	if not UnitPosition then
		return nil
	end
	local ok, y, x = pcall(UnitPosition, "player")
	if ok and type(x) == "number" and type(y) == "number" and Known(x) and Known(y) then
		return x, y
	end
	return nil
end

-- A plate's unit (some clients only give it on the unit frame: Forever's
-- plates have no namePlateUnitToken, secret probe run q6b2f).
local function UnitOf(plate)
	return plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
end

-- The plate the locked object has now, and its unit, if any.
local function LockedPlate(viaPlates, guidAsked)
	local guid = guidAsked or lock.guid
	if not viaPlates and GUIDOf(SOFT) == guid then
		return SoftPlate(), SOFT
	end
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
		local unit = UnitOf(plate)
		if unit and GUIDOf(unit) == guid then
			return plate, unit
		end
	end
	return nil
end

-- For /cine debug softtargetkbm's lock step (Dev/SoftTargetTest.lua): the locked object's guid and the unit
-- its plate is found by in the plates' list alone (the way it is found once soft targeting has hopped on).
-- Nothing runs unless asked.
function ns.QuestGlowLockProbe(guid)
	if not (guid or lock) then return nil end
	local plate, unit = LockedPlate(true, guid)
	return guid or lock.guid, plate and unit or nil
end

-- Why the glow is or isn't on, as one line, for the same step's wait (asked only by it): the switch,
-- whether a quest of yours needs objects, what soft targeting picked and whether it counts.
function ns.QuestGlowWhy()
	local okName, name = pcall(UnitName, SOFT)
	local picked = okName and name ~= nil
	return ("wanted %s, switch %s, quest needs objects %s, settings held %s, soft target %s, object %s, counts %s, guessed %s, range %s, arc %s, glow shown %s"):format(
		tostring(Wanted()), tostring(ns.db and ns.QuestVisionSetting("questObjectGlow")), tostring(NeededFor()),
		tostring(CVARS.active), picked and (Known(name) and tostring(name) or "(secret)") or "none",
		picked and tostring(IsObject(SOFT)) or "-", picked and tostring(QuestReason(SOFT)) or "-",
		picked and tostring(Guessed(SOFT)) or "-",
		tostring(GetCVar("SoftTargetInteractRange")), tostring(GetCVar("SoftTargetInteractArc")),
		tostring(glow:IsShown()))
end

-- Every check that decides "a quest object", each answer as the game gave it, in lines, for the lock step when no
-- glow comes (q33db and qa75b, 2026-12-16: a Fishing Trap for A Net Disaster, an object, counts nil). Asked only by it.
function ns.QuestGlowFacts()
	local out = {}
	local function Add(text) out[#out + 1] = text end
	local function Show(value)
		if not Known(value) then return "(secret)" end
		return tostring(value)
	end
	local cursor = CursorOf(SOFT)
	Add(("cursor %s -> quest cursor %s"):format(Show(cursor), tostring(QuestCursor(cursor))))
	local log = C_QuestLog
	local okR, related = pcall(log and log.UnitIsRelatedToActiveQuest or function() return "no function" end, SOFT)
	Add(("UnitIsRelatedToActiveQuest: ok %s, answer %s"):format(tostring(okR), Show(related)))
	local okN, name = pcall(UnitName, SOFT)
	Add(("name %s (ok %s), named in an objective: %s"):format(Show(name), tostring(okN), tostring(NamedInObjective(SOFT))))
	for _, text in ipairs(Objectives()) do Add("open objective: " .. text) end
	local info = C_TooltipInfo
	if not (info and info.GetUnit) then
		Add("tooltip: no C_TooltipInfo.GetUnit")
	else
		local okT, data = pcall(info.GetUnit, SOFT)
		if not (okT and type(data) == "table") then
			Add(("tooltip: ok %s, data %s"):format(tostring(okT), type(data) == "table" and "table" or Show(data)))
		else
			local lines = type(data.lines) == "table" and data.lines or {}
			Add(("tooltip: %d lines, quest line found %s"):format(#lines, tostring(QuestInTooltip(SOFT))))
			for i, line in ipairs(lines) do
				if i > 8 then break end
				Add(("  line %d: type %s, text %s"):format(i, Show(line.type), Show(line.leftText)))
			end
		end
	end
	-- (More ways to read what the game says about the object, run qad88: C_TooltipInfo.GetUnit gave nothing for the
	-- Fishing Trap, its cursor said "UnableInteract", UnitIsRelatedToActiveQuest false, yet the game's own tooltip
	-- for it lists A Net Disaster. None of these is used by the glow: they are read here to see which one works.)
	local okMore, moreErr = pcall(function()
		local okG, guid = pcall(UnitGUID, SOFT)
		if okG and type(guid) == "string" and Known(guid) and info and info.GetHyperlink then
			local okH, data = pcall(info.GetHyperlink, "unit:" .. guid)
			local lines = okH and type(data) == "table" and type(data.lines) == "table" and data.lines or nil
			Add(("GetHyperlink(unit:guid): ok %s, %s"):format(tostring(okH), lines and (#lines .. " lines") or "no data"))
			for i, line in ipairs(lines or {}) do
				if i > 8 then break end
				Add(("  hyperlink line %d: type %s, text %s"):format(i, Show(line.type), Show(line.leftText)))
			end
		end
		local tip = ns.questFactsTip
		if not tip then
			tip = CreateFrame("GameTooltip", "CinematicQuestFactsTip", UIParent, "GameTooltipTemplate")
			ns.questFactsTip = tip
		end
		tip:SetOwner(UIParent, "ANCHOR_NONE")
		local okS, setErr = pcall(tip.SetUnit, tip, SOFT)
		local shown = okS and tip:NumLines() or 0
		Add(("private tooltip SetUnit: ok %s, %d lines%s"):format(tostring(okS), shown, okS and "" or (" (" .. tostring(setErr) .. ")")))
		for i = 1, math.min(shown, 8) do
			local left = _G["CinematicQuestFactsTipTextLeft" .. i]
			Add(("  private line %d: %s"):format(i, left and Show(left:GetText()) or "?"))
		end
		tip:Hide()
		local game = GameTooltip
		local gameLines = game and game:IsShown() and game:NumLines() or 0
		Add(("the game's own tooltip: shown %s, %d lines"):format(tostring(game and game:IsShown() or false), gameLines))
		for i = 1, math.min(gameLines, 8) do
			local left = _G["GameTooltipTextLeft" .. i]
			Add(("  game line %d: %s"):format(i, left and Show(left:GetText()) or "?"))
		end
	end)
	if not okMore then Add("more reads failed: " .. tostring(moreErr)) end
	Add(("reason %s, isObject %s"):format(tostring(QuestReason(SOFT)), tostring(IsObject(SOFT))))
	return out
end

local function LockReleased()
	if GetTime() - lock.at < LOCK_TIME then
		return false
	end
	local x, y = Position()
	if not (x and lock.x) then
		return true
	end
	local dx, dy = x - lock.x, y - lock.y
	return dx * dx + dy * dy >= LOCK_YARDS * LOCK_YARDS
end

local function Usable(plate)
	return plate and ns.Reachable(plate)
end

-- Your own value for a game setting (put back once the glow lets go).
local function Own(cvar)
	local saved = ns.db.savedCVars[cvar]
	if saved ~= nil then
		return saved
	end
	return GetCVar(cvar)
end

-- The soft targeting held above gives a plate to whatever it picks, a dead
-- mob you can loot included: that plate stays up until you loot it. While
-- the settings are ours, a dead unit's plate is hidden (Effects asks here),
-- and so is a living one's that only got its plate from us (an NPC you face,
-- with your own plates for its kind off): the glow only needs objects'.
function ns.SoftPlateHidden(unit)
	if not (CVARS.active and unit and Ask(UnitIsUnit, unit, SOFT)) then
		return false
	end
	if Ask(UnitIsDead, unit) then
		return true
	end
	return Own("SoftTargetNameplateInteract") ~= "1" and not IsObject(unit)
		and not (ns.PlateShownAnyway and ns.PlateShownAnyway(unit))
end

-- The soft plate hidden last tick: refreshed as one turns up or goes, so
-- Effects hides it (or gives it back) at once.
local hiddenSoftPlate

local function UpdateHiddenSoftPlate()
	local plate = SoftPlate()
	local unit = plate and UnitOf(plate)
	if not (unit and ns.SoftPlateHidden(unit)) then
		plate = nil
	end
	if plate == hiddenSoftPlate then
		return
	end
	local old = hiddenSoftPlate
	hiddenSoftPlate = plate
	for _, changed in ipairs({ old or false, plate or false }) do
		if changed and ns.RefreshPlate and ns.Reachable(changed) then
			ns.RefreshPlate(changed, UnitOf(changed))
		end
	end
end

-- The game's icon over what soft targeting picked, or your target when it's
-- something to interact with (the plate's SoftTargetFrame: a gear, a herb, a
-- hearthstone, a gamepad button...), on any plate.
-- While the settings are ours it shows only where your own settings would
-- have shown it: soft targeting on for the way you're playing (keyboard and
-- mouse, or gamepad) and the icon on for that kind of thing. Elsewhere it's
-- hidden (quest objects have our mark). [icon frame] = true while hidden by us.
-- Likewise the name retail gives an object's plate: hidden unless your own
-- settings give objects plates (kept in hiddenIcons too).
local hiddenIcons = {}

local function OwnIconShows(object)
	local mode = tonumber(Own("SoftTargetInteract")) or 0
	local pad = ns.IsGamePadOn and ns.IsGamePadOn() or false
	local covered = mode == 3 or (mode == 1 and pad) or (mode == 2 and not pad)
	if object and ns.QuestVisionSetting("hideObjectIcons") then
		return false
	end
	return covered and Own(object and "SoftTargetIconGameObject" or "SoftTargetIconInteract") == "1"
end

-- Hide object icons held while the glow isn't, and written again where the
-- game turned the icon back on.
local function UpdateIconHold()
	ns.ApplyCVarSet(ICON_CVARS, ns.db and ns.QuestVisionSetting("hideObjectIcons") and not CVARS.active or false)
	local now = ICON_CVARS.active and GetCVar("SoftTargetIconGameObject")
	if now and tonumber(now) ~= 0 then
		if ns.PadLays("SoftTargetIconGameObject") then
			ns.LayPadTemp("SoftTargetIconGameObject", "0")
			return
		end
		ns.Log("cvar", "SoftTargetIconGameObject turned on by the game: Hide object icons puts it back to 0")
		SetCVar("SoftTargetIconGameObject", "0")
	end
end
-- (Also for the fishing reel, Camera.lua, which turns soft targeting on too.)
ns.OwnSoftIconShows = OwnIconShows

local function IconOf(plate)
	local frame = plate and plate.UnitFrame and plate.UnitFrame.SoftTargetFrame
	if type(frame) == "table" and frame.SetAlpha and ns.Reachable(frame) then
		return frame
	end
	return nil
end

-- The game sets an icon's alpha back as it updates it (a dead mob's skinning
-- icon flashed when hidden only each check): the hidden ones every frame.
local iconKeeper = CreateFrame("Frame")
iconKeeper:Hide()
ns.SetOnUpdate(iconKeeper, function(self)
	if not next(hiddenIcons) then
		self:Hide()
		return
	end
	for frame in pairs(hiddenIcons) do
		frame:SetAlpha(0)
	end
end)

local hideNow = {}
local function UpdateIcon()
	wipe(hideNow)
	if CVARS.active then
		-- (Your own settings decide objects and creatures apart: each asked once.)
		local shows = {}
		local ownPlates = Own("SoftTargetNameplateInteract") == "1"
		for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
			local frame = IconOf(plate)
			local unit = UnitOf(plate)
			local object = unit and IsObject(unit)
			if frame and unit then
				if shows[object] == nil then
					shows[object] = OwnIconShows(object)
				end
				if not shows[object] then
					hideNow[frame] = true
				end
			end
			local name = object and not ownPlates and plate.UnitFrame and plate.UnitFrame.name
			if type(name) == "table" and name.SetAlpha and ns.Reachable(name) then
				hideNow[name] = true
			end
		end
	end
	for frame in pairs(hiddenIcons) do
		if not hideNow[frame] then
			hiddenIcons[frame] = nil
			frame:SetAlpha(1)
		end
	end
	for frame in pairs(hideNow) do
		hiddenIcons[frame] = true
		frame:SetAlpha(0)
	end
	iconKeeper:SetShown(next(hiddenIcons) ~= nil)
end

-- The held settings written again where the game changed them (once a
-- second). Not the ones a fight protects while one's on (a blocked action each
-- time: written again after it), nor the ones WoW Forever's gamepad UI
-- lays its own values over (ours could never show; Core.lua's PAD_LAID).
-- (Tools/errors/known.lua: softtarget-held-in-fight.)
local KEEP_EVERY = 1
local keepAt = 0
local function KeepHeld()
	local now = GetTime()
	if not CVARS.active or now < keepAt then
		return
	end
	keepAt = now + KEEP_EVERY
	for cvar, value in pairs(CVARS.values) do
		local current = GetCVar(cvar)
		if current ~= nil and current ~= value and tonumber(current) ~= tonumber(value)
			and not ns.CVarFightStops(cvar) and not ns.PadLays(cvar) then
			SetCVar(cvar, value)
		end
	end
end

-- "Your own" interact settings saved as exactly ours (lost to an earlier
-- build, or saved again after one): the game's defaults go back instead, or
-- unticking would leave soft targeting and its icons on.
local HEAL = { "SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc",
	"SoftTargetNameplateInteract", "SoftTargetIconGameObject" }
local healed = false

local function HealSaved()
	if healed or not CVARS.active or ns.questSensing then
		return
	end
	healed = true
	local saved = ns.db.savedCVars
	local Default = (C_CVar and C_CVar.GetCVarDefault) or GetCVarDefault
	if not Default then
		return
	end
	for _, cvar in ipairs(HEAL) do
		if saved[cvar] == nil or tonumber(saved[cvar]) ~= tonumber(CVARS.values[cvar]) then
			return
		end
	end
	for _, cvar in ipairs(HEAL) do
		local ok, value = pcall(Default, cvar)
		if ok and value ~= nil then
			ns.Log("cvar", ("%s: saved value was the glow's, the game's default (%s) goes back"):format(cvar,
				tostring(value)))
			saved[cvar] = value
		end
	end
end

local function Update()
	local on = Wanted()
	-- Retail draws the icon over a creature-like interact pick (a hand over the
	-- shears on a table) in the world, with no plate to hide it on: held as
	-- your own settings would show it (followed as gamepad mode changes).
	if ns.isRetail then
		CVARS.values.SoftTargetIconInteract = OwnIconShows(false) and "1" or "0"
	end
	local reach = REACH[ns.questSensing and true or false]
	if CVARS.values.SoftTargetInteractRange ~= reach.range then
		CVARS.values.SoftTargetInteractRange, CVARS.values.SoftTargetInteractArc = reach.range, reach.arc
		keepAt = 0
	end
	ns.ApplyCVarSet(CVARS, on)
	UpdateIconHold()
	HealSaved()
	KeepHeld()
	UpdateHiddenSoftPlate()
	UpdateIcon()
	if not on then
		lock = nil
		GlowOff()
		return
	end
	if lock then
		local plate, unit = LockedPlate()
		-- (A guessed one: no longer than LOCK_TIME, and not over one that counts.)
		local keep = Usable(plate) and (IsQuestObject(unit) and not LockReleased() or lock.guess and Guessed(unit)
			and GetTime() - lock.at < LOCK_TIME and not (IsObject(SOFT) and IsQuestObject(SOFT)))
		if keep then
			GlowOn(plate, lock.guid)
			return
		end
		lock = nil
	end
	local plate = SoftPlate()
	local counts = Usable(plate) and IsObject(SOFT) and IsQuestObject(SOFT)
	if counts or Usable(plate) and Guessed(SOFT) then
		local guid = GUIDOf(SOFT)
		GlowOn(plate, guid)
		if guid then
			local x, y = Position()
			lock = { guid = guid, at = GetTime(), x = x, y = y, guess = not counts }
		end
	else
		GlowOff()
	end
end
ns.UpdateQuestGlow = Update

-- What you loot and use, listened to while the light or Quest Sense is on (KINDS).
local learner = CreateFrame("Frame")
learner:SetScript("OnEvent", function(_, event)
	if event ~= "UNIT_SPELLCAST_SENT" then
		Used(LootKind(), true)
	elseif NeededFor() and IsObject(SOFT) then
		Used(KindOf(GUIDOf(SOFT)))
	end
end)
local function ListenForUse(want)
	if want == learner.listening then return end
	learner.listening = want
	learner:UnregisterAllEvents()
	if not want then return end
	learner:RegisterEvent("LOOT_READY")
	learner:RegisterEvent("LOOT_OPENED")
	learner:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
end

local ticker = CreateFrame("Frame")
-- (Runs only while the glow's switched on, or something of it is still on
-- or held: no loop at all otherwise.)
ns.FeatureLoop(ticker, function()
	if Wanted() or CVARS.active or glow:IsShown() or next(hiddenIcons) then
		Update()
	else
		UpdateIconHold()
	end
end, function()
	local want = (ns.db and ns.QuestVisionSetting("questObjectGlow")) or CVARS.active or glow:IsShown()
		or next(hiddenIcons) ~= nil
		-- (Hide object icons, its own switch, goes by this loop too.)
		or (ns.db and ns.QuestVisionSetting("hideObjectIcons")) or ICON_CVARS.active
	want = want and true or false
	ListenForUse(ns.db and ns.db.questVision and (ns.QuestVisionSetting("questObjectGlow") or ns.QuestVisionSetting("questSense")) and true or false)
	-- (A new plate or soft target listened to only while this loop runs: they
	-- came about 33 a second in a city for nothing with the glow off, each one
	-- asking this loop's question again. 2026-12-03, Tools/inert-plan.md.)
	if want ~= ticker.listening then
		ticker.listening = want
		for _, event in ipairs({ "PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED" }) do
			if want then pcall(ticker.RegisterEvent, ticker, event) else pcall(ticker.UnregisterEvent, ticker, event) end
		end
	end
	return want
end, CHECK_EVERY)
function ns.WakeQuestGlow() ns.WakeFeatureLoop(ticker) end -- (Quest Sense: its loop asked again at once)
-- At once: the game has just shown the icon on the new plate (its own
-- handler runs first), and soft targeting can hop between several
-- corpses a second, each hop a flash if left to the next frame.
ticker:SetScript("OnEvent", function()
	if Wanted() or CVARS.active then
		Update()
	end
	ns.RunFeatureLoopSoon(ticker) -- (and looked at again on the next frame)
end)

local watcher = CreateFrame("Frame")
for _, event in ipairs({ "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED",
	"QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS" }) do
	pcall(watcher.RegisterEvent, watcher, event)
end
watcher:SetScript("OnEvent", function(_, event, questID)
	Settle()
	if event == "QUEST_REMOVED" and ns.chardb and ns.chardb.questObjectKinds and Known(questID) and questID then
		ns.chardb.questObjectKinds[questID] = nil
	end
	wipe(answers)
	wipe(askedAt)
	objectives = nil
	needed = nil
end)

-- /cine debug iconwatch: for 30 seconds, logs each plate's game icon as it
-- changes (shown, alpha, hidden by us), checked every frame, with the plate
-- events, to see when an icon we hide still shows.
local function Text(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok then
		return "err"
	end
	if not Known(value) then
		return "secret"
	end
	return type(value) == "number" and ("%.2f"):format(value) or tostring(value)
end

local iconWatch
function ns.StartIconWatch()
	if iconWatch then
		iconWatch:Hide()
	end
	local watch = iconWatch or CreateFrame("Frame")
	iconWatch = watch
	watch.untilAt = GetTime() + 30
	watch.last = {}
	watch.lastSoft = nil
	local function Log(text)
		ns.Log("iconwatch", ("%.3f %s"):format(GetTime(), text))
	end
	watch:UnregisterAllEvents()
	for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_SOFT_INTERACT_CHANGED",
		"CVAR_UPDATE" }) do
		pcall(watch.RegisterEvent, watch, event)
	end
	watch:SetScript("OnEvent", function(_, event, arg1, arg2)
		if event == "CVAR_UPDATE" then
			Log(("CVAR_UPDATE %s = %s"):format(tostring(arg1), tostring(arg2)))
			return
		end
		local x, y = Position()
		Log(("%s %s %s (%s) facing=%s at=%s"):format(event, tostring(arg1), tostring(arg2), Text(UnitName, SOFT),
			GetPlayerFacing and Text(GetPlayerFacing) or "?",
			x and ("%.1f,%.1f"):format(x, y) or "?"))
	end)
	ns.SetOnUpdate(watch, function(self)
		if GetTime() > self.untilAt then
			self:Hide()
			self:UnregisterAllEvents()
			Log("done")
			ns.Print("icon watch: done (/reload to write the log)")
			return
		end
		-- What soft targeting has picked (plate or not) and the settings it goes by.
		local okPlate, softPlate = pcall(C_NamePlate.GetNamePlateForUnit, SOFT)
		local soft = ("soft target: %s dead=%s plate=%s glow=%s | SoftTargetInteract=%s"
			.. " SoftTargetNameplateInteract=%s SoftTargetIconInteract=%s"):format(Text(UnitName, SOFT),
			Text(UnitIsDead, SOFT), okPlate and softPlate and tostring(UnitOf(softPlate)) or "no",
			tostring(glow:IsShown()), tostring(GetCVar("SoftTargetInteract")),
			tostring(GetCVar("SoftTargetNameplateInteract")), tostring(GetCVar("SoftTargetIconInteract")))
		if self.lastSoft ~= soft then
			self.lastSoft = soft
			Log(soft)
		end
		local seen = {}
		for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
			local frame = IconOf(plate)
			local unit = UnitOf(plate)
			if frame then
				seen[frame] = true
				local icon = frame.Icon
				local state = ("%s %s dead=%s soft=%s object=%s | frame shown=%s alpha=%s effective=%s ignoreParent=%s"
					.. " ours=%s | icon shown=%s alpha=%s | plate alpha=%s"):format(tostring(unit),
					unit and Text(UnitName, unit) or "-", unit and Text(UnitIsDead, unit) or "-",
					unit and Text(UnitIsUnit, unit, SOFT) or "-", unit and tostring(IsObject(unit)) or "-",
					Text(frame.IsShown, frame), Text(frame.GetAlpha, frame), Text(frame.GetEffectiveAlpha, frame),
					frame.IsIgnoringParentAlpha and Text(frame.IsIgnoringParentAlpha, frame) or "?",
					tostring(hiddenIcons[frame] or false),
					icon and Text(icon.IsShown, icon) or "-", icon and Text(icon.GetAlpha, icon) or "-",
					plate.UnitFrame and Text(plate.UnitFrame.GetAlpha, plate.UnitFrame) or "-")
				if self.last[frame] ~= state then
					self.last[frame] = state
					Log(tostring(frame):sub(-6) .. " " .. state) -- utf8: ascii (a frame's address)
				end
			end
		end
		for frame in pairs(self.last) do
			if not seen[frame] then
				self.last[frame] = nil
				Log(tostring(frame):sub(-6) .. " gone") -- utf8: ascii (a frame's address)
			end
		end
	end)
	watch:Show()
	Log("start")
	ns.Print("icon watch: logging nameplate icons for 30 seconds (face a dead mob you can skin)")
end

-- /cine debug questmob: the unit under your mouse, to tell quest mobs you can
-- interact with (talk to) from ones you can't (a quest item used on them):
-- the cursor the game would give it, the quest checks, its tooltip's quest
-- lines and the item each of those quests gives you to use.
function ns.PrintQuestMobDebug()
	local unit = "mouseover"
	local okName, name = pcall(UnitName, unit)
	if not (okName and name ~= nil) then
		ns.Print("questmob: nothing under your mouse (hover a unit, then type the command)")
		return
	end
	local cursor = CursorOf(unit)
	local log = C_QuestLog
	ns.Print(("questmob: %s, cursor=%s (quest cursor: %s), related=%s, object=%s, dead=%s, can attack=%s"):format(
		Known(name) and tostring(name) or "(secret)", tostring(cursor), tostring(QuestCursor(cursor)),
		tostring(Ask(log and log.UnitIsRelatedToActiveQuest, unit)), tostring(IsObject(unit)),
		Text(UnitIsDead, unit), Text(UnitCanAttack, "player", unit)))
	ns.Print(("  quest mob=%s, can't interact (in progress mark)=%s, in progress atlas=%s"):format(
		tostring(ns.IsQuestMob(unit)), tostring(ns.IsPassiveQuestMob(unit)), tostring(ns.QuestProgressAtlas())))
	if ns.DescribeGameIcon then
		ns.Print("  " .. ns.DescribeGameIcon(unit))
	end
	if ns.DescribeQuestieIcon then
		local frame, why = ns.DescribeQuestieIcon(unit)
		ns.Print("  " .. frame)
		ns.Print("  " .. why)
	end
	if ns.DescribeEQoLMarker then
		for _, line in ipairs(ns.DescribeEQoLMarker(unit)) do ns.Print("  " .. line) end
	end
	if ns.LowLevelGiverReport then
		for _, line in ipairs(ns.LowLevelGiverReport(unit)) do ns.Print("  " .. line) end
	end
	ns.Print("  " .. ns.DescribeQuestSpent(unit))
	ns.Print("  " .. ns.DescribeQuestKills(unit))
	local info, lineTypes = C_TooltipInfo, Enum and Enum.TooltipDataLineType
	local ok, data = pcall(info and info.GetUnit or error, unit)
	if not (ok and type(data) == "table" and type(data.lines) == "table" and lineTypes) then
		ns.Print("  tooltip: unreadable")
		return
	end
	-- Quest titles in the log, to find each tooltip quest's log index and item.
	local byTitle = {}
	for index = 1, log.GetNumQuestLogEntries and log.GetNumQuestLogEntries() or 0 do
		local okInfo, quest = pcall(log.GetInfo, index)
		if okInfo and type(quest) == "table" and not quest.isHeader and type(quest.title) == "string" then
			byTitle[quest.title] = { index = index, questID = quest.questID }
		end
	end
	for _, line in ipairs(data.lines) do
		local kind, text = line.type, line.leftText
		if Known(kind) and (kind == lineTypes.QuestTitle or kind == lineTypes.QuestObjective
			or kind == lineTypes.QuestPlayer) then
			local readable = Known(text) and type(text) == "string"
			local extra = ""
			local quest = readable and byTitle[text]
			if quest then
				local item, texture
				local SpecialItem = _G.GetQuestLogSpecialItemInfo
				if SpecialItem then
					local okItem, link, icon = pcall(SpecialItem, quest.index)
					item, texture = okItem and link, okItem and icon
				end
				extra = (" | quest %s, its item: %s%s"):format(tostring(quest.questID), tostring(item or "none"),
					texture and (" (icon " .. tostring(texture) .. ")") or "")
			end
			ns.Print(("  tooltip line type %s: %s%s"):format(tostring(kind), readable and text or "(secret)", extra))
		end
	end
end

-- /cine debug questglow: what soft targeting has picked and why it glows or not.
function ns.PrintQuestGlowDebug()
	local cvars = {}
	for _, name in ipairs({ "SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetNameplateInteract",
		"SoftTargetIconGameObject" }) do
		cvars[#cvars + 1] = name .. "=" .. tostring(GetCVar(name))
	end
	ns.Print(("quest object glow: %s, settings held: %s (%s)"):format(Wanted() and "on" or "off",
		tostring(CVARS.active or false), table.concat(cvars, ", ")))
	local questID = NeededFor()
	local title = questID and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID)
	ns.Print(questID and ("needed for: %s (%s), an object or item objective on this map"):format(
		tostring(title), questID) or "not needed: no object or item objective left for a quest on this map")
	if questID then
		local okDistance, distanceSq, onContinent = pcall(C_QuestLog.GetDistanceSqToQuest or error, questID)
		ns.Print(("  distance to its area: %s (on this continent: %s)"):format(
			okDistance and type(distanceSq) == "number" and ("%.0f yards"):format(math.sqrt(distanceSq)) or "unknown",
			tostring(okDistance and onContinent)))
		local okTag, tag = pcall(C_QuestLog.GetQuestTagInfo or error, questID)
		ns.Print(("  tag: %s"):format(okTag and type(tag) == "table" and ("%s (%s)"):format(tostring(tag.tagName),
			tostring(tag.tagID)) or "none"))
		for _, objective in ipairs(C_QuestLog.GetQuestObjectives(questID) or {}) do
			ns.Print(("  objective: %s, type %s, finished %s"):format(tostring(objective.text), tostring(objective.type),
				tostring(objective.finished)))
		end
	end
	local x = Position()
	ns.Print(lock and ("locked for %.1fs (your position %s)"):format(GetTime() - lock.at,
		x and (lock.x and "known" or "unknown at lock") or "unknown: by time alone") or "not locked")
	local okTarget, targetPlate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
	local targetIcon = okTarget and IconOf(targetPlate)
	ns.Print(("your target's plate: %s (unit %s), its icon: %s"):format(okTarget and targetPlate and "yes" or "no",
		tostring(targetPlate and UnitOf(targetPlate)),
		not targetIcon and "none" or hiddenIcons[targetIcon] and "hidden by us" or "left alone"))
	ns.Print(("your own: SoftTargetInteract=%s, SoftTargetIconInteract=%s, SoftTargetIconGameObject=%s, " ..
		"gamepad mode=%s: creature icons %s, object icons %s"):format(tostring(Own("SoftTargetInteract")),
		tostring(Own("SoftTargetIconInteract")), tostring(Own("SoftTargetIconGameObject")),
		tostring(ns.IsGamePadOn and ns.IsGamePadOn() or false), OwnIconShows(false) and "shown" or "hidden",
		OwnIconShows(true) and "shown" or "hidden"))
	local okName, name = pcall(UnitName, SOFT)
	if not (okName and name ~= nil) then
		ns.Print("nothing soft targeted")
		return
	end
	local cursor = CursorOf(SOFT)
	local plate = SoftPlate()
	local okAlpha, alpha = pcall(function() return ("%.2f"):format(plate.UnitFrame:GetAlpha()) end)
	local icon = plate and plate.UnitFrame and plate.UnitFrame.SoftTargetFrame
	ns.Print(("soft target: %s, object=%s, plate=%s, cursor=%s, reason=%s, glowing=%s"):format(
		Known(name) and tostring(name) or "(secret)", tostring(IsObject(SOFT)),
		plate and ("yes, alpha " .. (okAlpha and alpha or "?")) or "no",
		tostring(cursor), tostring(QuestReason(SOFT)), tostring(glow:IsShown())))
	local known = 0
	for _ in pairs(CursorFiles(QUEST_CURSORS)) do
		known = known + 1
	end
	ns.Print(("  each check: cursor=%s (%d quest cursors known), related=%s, objective=%s, tooltip=%s"):format(
		tostring(QuestCursor(cursor)), known, tostring(Ask(C_QuestLog.UnitIsRelatedToActiveQuest, SOFT)),
		tostring(NamedInObjective(SOFT)), tostring(QuestInTooltip(SOFT))))
	-- The mark: where it is against the plate and its name, and what it shows.
	local mark = glow.mark
	local nameText = plate and plate.UnitFrame and plate.UnitFrame.name
	local function Rect(region)
		local ok, left, bottom, width, height = pcall(region.GetRect, region)
		return ok and Known(left) and left and ("%.0f,%.0f %.0fx%.0f"):format(left, bottom, width, height) or "?"
	end
	ns.Print(("mark: visible=%s alpha=%s atlas=%s texture=%s at %s | glow at %s level %s | plate at %s level %s"
		.. " | name at %s"):format(Text(mark.IsVisible, mark), Text(mark.GetEffectiveAlpha, mark),
		tostring(mark.GetAtlas and mark:GetAtlas()), tostring(mark:GetTexture()), Rect(mark), Rect(glow),
		Text(glow.GetFrameLevel, glow), plate and Rect(plate) or "-",
		plate and Text(plate.GetFrameLevel, plate) or "-", type(nameText) == "table" and nameText.GetRect and Rect(nameText) or "-"))
	ns.Print(("game's icon: %s, your own settings would show it: %s"):format(
		type(icon) ~= "table" and "none" or hiddenIcons[icon] and "hidden by us" or "left alone",
		tostring(OwnIconShows(IsObject(SOFT)))))
end

-- /cine debug questcursor: for a "Quest givers nearby" minimap reveal that
-- works without Questie. The game shows a quest cursor over an NPC with a
-- quest for you ("Quest" for one on offer, "QuestTurnIn" for a hand-in, and
-- "Unable..." ones, greyed, out of reach): asked for every NPC nameplate up
-- now (SetUnitCursorTexture, as CursorOf), each answer named by the cursor
-- file it is. Says how far each NPC is too, as the game will tell.
do
	local NAMES = { "Quest", "QuestRepeatable", "QuestTurnIn", "QuestInteract", "CampaignQuest",
		"CampaignQuestTurnIn", "LegendaryQuest", "LegendaryQuestTurnIn", "Important", "ImportantTurnIn",
		"Recurring", "RecurringTurnIn", "Wrapper", "WrapperTurnIn", "Point", "Speak", "Interact", "Buy",
		"Repair", "Taxi", "Innkeeper", "Mail", "Trainer", "Attack", "Inspect", "Pickup", "Gather",
		"Mine", "Herb", "LootAll", "Directions" }
	local fileNames
	local function FileNames()
		if fileNames then return fileNames end
		fileNames = {}
		local test = CreateFrame("Frame"):CreateTexture()
		for _, folder in ipairs(CURSOR_FOLDERS) do
			for _, name in ipairs(NAMES) do
				for _, variant in ipairs({ name, "Unable" .. name }) do
					test:SetTexture(nil)
					pcall(test.SetTexture, test, folder .. variant)
					local file = test:GetTexture()
					if type(file) == "number" and Known(file) and not fileNames[file] then
						fileNames[file] = variant .. (folder:find("Crosshair") and " (crosshair)" or "")
					end
				end
			end
		end
		return fileNames
	end

	function ns.QuestCursorDebug()
		local names = FileNames()
		local count, known = 0, 0
		for _ in pairs(names) do known = known + 1 end
		ns.Log("questcursor", ("game %s, %d cursor files known, SetUnitCursorTexture %s"):format(
			tostring(select(2, GetBuildInfo())), known, tostring(SetUnitCursorTexture ~= nil)))
		for i = 1, 40 do
			local unit = "nameplate" .. i
			if UnitExists(unit) and not ns.Flag(UnitIsPlayer(unit)) then
				count = count + 1
				local cursor = CursorOf(unit)
				local named = type(cursor) == "number" and names[cursor] or nil
				local inRange = CheckInteractDistance and select(2, pcall(CheckInteractDistance, unit, 4))
				ns.Log("questcursor", ("  %s %s: cursor %s (%s), within 28 yd %s, quest cursor %s"):format(unit,
					Known(UnitName(unit)) and tostring(UnitName(unit)) or "secret", tostring(cursor),
					named or (type(cursor) == "string" and "atlas" or "unknown"),
					Known(inRange) and tostring(inRange) or "secret", tostring(QuestCursor(cursor))))
			end
		end
		if count == 0 then ns.Log("questcursor", "  no NPC nameplates up (friendly NPC nameplates off?)") end
		ns.Print(("questcursor: %d NPC nameplates asked, /reload to save the log"):format(count))
	end
end

-- Quest givers nearby (Minimap page, Reveal): the minimap comes up while an
-- NPC with a quest for you has its nameplate up near you, by the cursor the
-- game would show over them (CursorOf): a quest one, greyed ("Unable...") or
-- not, for a quest on offer; a turn-in one with Quest turn-ins ticked. Works
-- without any other addon. (NodeSweep.lua's ns.IsMinimapRevealed asks.)
do
	local LOOK_EVERY = 1 -- seconds between two looks
	local HOLD = 3       -- seconds it stays up after the last look that found one
	local GIVER_CURSORS = { "Quest", "QuestRepeatable", "CampaignQuest", "LegendaryQuest", "Important",
		"Recurring", "Wrapper" }
	local giverFiles -- cursor file -> "offer" or "turnin"
	local function GiverFiles()
		if giverFiles then return giverFiles end
		giverFiles = {}
		local test = CreateFrame("Frame"):CreateTexture()
		for _, folder in ipairs(CURSOR_FOLDERS) do
			for _, name in ipairs(GIVER_CURSORS) do
				for _, variant in ipairs({ name, "Unable" .. name, name .. "TurnIn", "Unable" .. name .. "TurnIn" }) do
					test:SetTexture(nil)
					pcall(test.SetTexture, test, folder .. variant)
					local file = test:GetTexture()
					if type(file) == "number" and Known(file) and not giverFiles[file] then
						giverFiles[file] = variant:find("TurnIn") and "turnin" or "offer"
					end
				end
			end
		end
		return giverFiles
	end

	-- Low-level quest givers: the cursor is the same for a low-level ("trivial",
	-- grey) quest as for any other (tested 2026-11-15, Renato Gallina,
	-- Stormwind), and nothing else says what an NPC offers before you talk to
	-- them. So it's learned as you talk: an NPC whose quests on offer are all
	-- low level is kept (ns.db.lowLevelGivers, npc id -> name) and doesn't count
	-- for a quest on offer, until it offers one that isn't (then it's dropped).
	-- With the game's own low-level quests showing (minimap tracking), they
	-- all count as before.
	local low = {}

	-- (The GUID's first and sixth fields by one match: strsplit made all seven
	-- strings, each look's plate. /perf garbage 2026-12-03; ns.perfOld.questLook:
	-- strsplit as before.)
	local GUID_KIND_ID = "^([^%-]*)%-[^%-]*%-[^%-]*%-[^%-]*%-[^%-]*%-([^%-]*)"
	function low.NpcID(unit)
		local ok, guid = pcall(UnitGUID, unit)
		if not (ok and Known(guid) and type(guid) == "string") then return nil end
		local kind, id
		if ns.perfOld and ns.perfOld.questLook then
			local _
			kind, _, _, _, _, id = strsplit("-", guid)
		else
			kind, id = guid:match(GUID_KIND_ID)
		end
		if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
		return tonumber(id)
	end

	-- Every quest on offer in the open talk: a list of true (low level) or
	-- false, or nil when the game doesn't say.
	function low.OffersNow(event)
		local offers = {}
		if event == "GOSSIP_SHOW" then
			local info = C_GossipInfo
			if not (info and info.GetAvailableQuests) then return nil end
			for _, quest in ipairs(info.GetAvailableQuests() or {}) do
				offers[#offers + 1] = quest.isTrivial == true
			end
		elseif event == "QUEST_GREETING" then
			if not (GetNumAvailableQuests and GetAvailableQuestInfo) then return nil end
			for i = 1, GetNumAvailableQuests() or 0 do
				local isTrivial = GetAvailableQuestInfo(i)
				offers[#offers + 1] = isTrivial == true
			end
		end
		return offers
	end

	function low.Learn(event)
		local db = ns.db
		if not db then return end
		local id = low.NpcID("npc")
		local offers = id and low.OffersNow(event)
		-- (Nothing on offer: only quests to hand in, or none; left as it was.)
		if not (offers and #offers > 0) then return end
		local onlyLow = true
		for _, isLow in ipairs(offers) do
			if not isLow then onlyLow = false break end
		end
		if onlyLow then
			local name = UnitName("npc")
			db.lowLevelGivers = db.lowLevelGivers or {}
			db.lowLevelGivers[id] = Known(name) and type(name) == "string" and name or true
			ns.Log("questgivers", ("low level only, not counted from now: %s (%d)"):format(tostring(name), id))
		elseif db.lowLevelGivers and db.lowLevelGivers[id] then
			db.lowLevelGivers[id] = nil
			ns.Log("questgivers", ("offers a quest that isn't low level, counted again: npc %d"):format(id))
		end
	end

	low.events = CreateFrame("Frame")
	low.events:RegisterEvent("GOSSIP_SHOW")
	low.events:RegisterEvent("QUEST_GREETING")
	low.events:SetScript("OnEvent", function(_, event)
		-- (Learnt only for the quest givers' reveal (ns.QuestGiversRevealed's
		-- settings): off, no NPC's offers read. 2026-12-03, Tools/inert-plan.md.)
		local db = ns.db
		if not (db and db.handleMinimap ~= false and db.minimapQuestGivers == true) then return end
		local ok, err = pcall(low.Learn, event)
		if not ok then ns.Log("questgivers", "learning low-level givers failed: " .. tostring(err)) end
	end)

	-- Whether the game shows low-level quests now (its minimap tracking menu),
	-- and how that was read, for /cine debug questmob. (Each client names the
	-- entry; the game's own label for it first, then the English one.)
	local function LowMatches(name, label)
		if type(name) ~= "string" or not Known(name) then return false end
		if label and name == label then return true end
		local lower = name:lower()
		return lower:find("low level", 1, true) ~= nil or lower:find("low-level", 1, true) ~= nil
			or lower:find("trivial", 1, true) ~= nil
	end
	function low.Shown()
		local label = _G.MINIMAP_TRACKING_TRIVIAL_QUESTS
		local api = C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap
			or (_G.GetNumTrackingTypes and { GetNumTrackingTypes = _G.GetNumTrackingTypes,
				GetTrackingInfo = _G.GetTrackingInfo })
		if not (api and api.GetTrackingInfo) then return false, "no tracking menu" end
		for i = 1, api.GetNumTrackingTypes() or 0 do
			local first, _, active = api.GetTrackingInfo(i)
			local name = first
			if type(first) == "table" then name, active = first.name, first.active end
			if LowMatches(name, label) then
				return active == true, ("tracking menu: %s %s"):format(tostring(name), active and "on" or "off")
			end
		end
		return false, "no low-level entry in the tracking menu"
	end
	-- low.Shown's answer kept for the look (it read the tracking menu each
	-- look, a game table an entry: ~9 KB/s in a city; /perf garbage
	-- 2026-12-03). Read again when the menu changes or you enter the world;
	-- /cine debug questmob reads it live. ns.perfOld.questLook: read each look.
	low.kept = { valid = false, shown = false }
	function low.ShownKept()
		local kept = low.kept
		if ns.perfOld and ns.perfOld.questLook then
			return select(2, pcall(low.Shown)) == true
		end
		if not kept.valid then
			kept.valid, kept.shown = true, select(2, pcall(low.Shown)) == true
		end
		return kept.shown
	end
	low.menuWatch = CreateFrame("Frame")
	for _, event in ipairs({ "MINIMAP_UPDATE_TRACKING", "PLAYER_ENTERING_WORLD" }) do
		pcall(low.menuWatch.RegisterEvent, low.menuWatch, event)
	end
	low.menuWatch:SetScript("OnEvent", function() low.kept.valid = false end)

	-- For /cine debug questmob: the tracking menu's entries, the low-level
	-- read, and whether unit is kept as a low-level giver.
	function ns.LowLevelGiverReport(unit)
		local shown, how = false, nil
		local ok = pcall(function() shown, how = low.Shown() end)
		local entries = {}
		pcall(function()
			local api = C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap
				or { GetNumTrackingTypes = _G.GetNumTrackingTypes, GetTrackingInfo = _G.GetTrackingInfo }
			for i = 1, api.GetNumTrackingTypes() or 0 do
				local first, _, active = api.GetTrackingInfo(i)
				local name = first
				if type(first) == "table" then name, active = first.name, first.active end
				entries[#entries + 1] = ("%s=%s"):format(tostring(name), active and "on" or "off")
			end
		end)
		local id = low.NpcID(unit)
		local kept = id and ns.db and ns.db.lowLevelGivers and ns.db.lowLevelGivers[id]
		local count = 0
		for _ in pairs(ns.db and ns.db.lowLevelGivers or {}) do count = count + 1 end
		local questie = ns.QuestieGiverNames and ns.QuestieGiverNames() or nil
		local okName, name = pcall(UnitName, unit)
		local questieSays = not (ns.db and ns.db.minimapQuestie == true) and "not used (Use Questie DB off)"
			or not questie and "not used (Questie not loaded or unreadable)"
			or (okName and Known(name) and questie[name]) and "shows a ! or ? for it" or "no ! or ? for it: not counted"
		return {
			"questie filter: " .. questieSays,
			("low level: game shows them=%s (%s), this npc %s kept as low level only=%s, %d kept in all"):format(
				tostring(shown), ok and tostring(how) or "read failed", tostring(id), tostring(kept ~= nil and kept ~= false),
				count),
			"  tracking menu: " .. (#entries > 0 and table.concat(entries, ", ") or "none"),
		}
	end

	-- What the cursor over unit says: "offer", "turnin" or nil.
	local function GiverKind(unit)
		local cursor = CursorOf(unit)
		if type(cursor) == "number" then return GiverFiles()[cursor] end
		if type(cursor) == "string" then
			local name = cursor:lower()
			if not name:find("quest", 1, true) then return nil end
			return name:find("turnin", 1, true) and "turnin" or "offer"
		end
		return nil
	end

	-- (For the Names grid's Service NPCs row's Quest givers kind, PlateGuild:
	-- "offer", "turnin" or nil for a unit, by the same cursor.)
	function ns.UnitQuestGiver(unit)
		local ok, kind = pcall(GiverKind, unit)
		return ok and kind or nil
	end

	local look = { at = -math.huge, seenAt = -math.huge, names = nil, list = {} } -- (list: what names was joined from)

	function ns.QuestGiversPossible()
		return SetUnitCursorTexture ~= nil
	end

	-- One look goes over the nameplates a few a frame (PLATES_A_FRAME), on its
	-- own frame, not in the frames' pass: all 40 at once, with Questie's list
	-- read first, it cost up to 2.8 ms in that pass once a second walking in a
	-- city (/cine debug framepass 2026-11-15). The pass reads the last look.
	local PLATES_A_FRAME = 8
	local PLATE_UNITS = {}
	for i = 1, 40 do PLATE_UNITS[i] = "nameplate" .. i end
	local scan = { found = {}, i = 0, kept = nil, lowShown = false, questie = nil }
	-- (2026-12-03, the rest sleep: what each plate's look found, kept by its
	-- unit (nameplateN -> the giver's name, nil: none), so a plate's look comes
	-- as it's added and all of them only as something they go by changes,
	-- events below. ns.perfOld.glowEvents: every plate each second, as before.)
	local glow = { givers = {}, recheck = {}, listening = false, recheckDue = false, rescanDue = false,
		rescanAt = -math.huge }
	local function OldWay() return ns.perfOld and ns.perfOld.glowEvents or false end
	-- The lists a plate's look reads: the learned low-level givers, whether
	-- the game shows low-level quests, Questie's givers (each kept: the
	-- tracking menu till it changes, Questie's for 2 s, QuestieMinimap.lua).
	local function ReadLists()
		local db = ns.db
		local kept = db.lowLevelGivers
		scan.kept = kept
		scan.lowShown = kept and next(kept) ~= nil and low.ShownKept()
		-- (Use Questie DB ticked and Questie readable: only NPCs it shows a
		-- "!" or "?" for count, so its own low-level setting decides, no
		-- talking first. nil: not used, the learned list alone.)
		scan.questie = db.minimapQuestie == true and ns.QuestieGiverNames and ns.AddonUp("Questie")
			and ns.QuestieGiverNames() or nil
	end
	-- A plate's giver: its name (or "a quest giver"), nil when it isn't one.
	local function ScanPlate(unit)
		local db = ns.db
		if not (UnitExists(unit) and not ns.Flag(UnitIsPlayer(unit))) then return end
		local kind = GiverKind(unit)
		local kept = scan.kept
		-- (Only low-level quests on offer, by talking to them: not one.)
		if kind == "offer" and kept and not scan.lowShown then
			local id = low.NpcID(unit)
			if id and kept[id] then kind = nil end
		end
		local questie = scan.questie
		if kind == "offer" and questie then
			local name = UnitName(unit)
			if Known(name) and type(name) == "string" and not questie[name] then kind = nil end
		end
		if kind == "offer" or (kind == "turnin" and db.minimapRevealTurnIns == true) then
			local name = UnitName(unit)
			return Known(name) and type(name) == "string" and name or "a quest giver"
		end
	end
	-- (Its first frame reads the lists; then the plates, a few a frame. true: done.)
	local function ScanStep()
		if scan.i == 0 then
			wipe(scan.found)
			ReadLists()
			scan.i = 1
			return false
		end
		local last = math.min(scan.i + PLATES_A_FRAME - 1, 40)
		local found, givers, old = scan.found, glow.givers, OldWay()
		for i = scan.i, last do
			local unit = PLATE_UNITS[i]
			local name = ScanPlate(unit)
			if name then found[#found + 1] = name end
			if not old then givers[unit] = name end
		end
		scan.i = last + 1
		return last >= 40
	end
	local Finish
	local stepper = CreateFrame("Frame")
	stepper:Hide()
	ns.SetOnUpdate(stepper, function(self)
		local ok, done = pcall(ScanStep)
		if ok and not done then return end
		self:Hide()
		Finish(ok)
	end)
	-- (The bench and the offline check: one whole look now, every step in a
	-- row; its names and whether it found any. low: the learned list's reads.)
	function ns.QuestGiverLookOnce()
		scan.i = 0
		local ok, done
		repeat ok, done = pcall(ScanStep) until not ok or done
		Finish(ok)
		return look.names, look.seenAt
	end
	ns.questGiverLow = low
	function Finish(ok)
		scan.i, scan.kept, scan.questie = 0, nil, nil
		local names = scan.found
		-- (The new way: the names from every plate's kept look, a plate added
		-- or gone during a look of all of them too.)
		if ok and not OldWay() then
			wipe(names)
			local givers = glow.givers
			for i = 1, 40 do
				local name = givers[PLATE_UNITS[i]]
				if name then names[#names + 1] = name end
			end
		end
		if ok and #names > 0 then
			table.sort(names)
			local now = GetTime()
			local up = now - look.seenAt < HOLD
			look.seenAt = now
			-- (Joined again only when the names changed: the same givers found
			-- each second made the same text each second.)
			local same = look.names ~= nil and #names == #look.list and not (ns.perfOld and ns.perfOld.questLook)
			if same then
				for i = 1, #names do
					if names[i] ~= look.list[i] then same = false break end
				end
			end
			if not same then
				look.names = table.concat(names, ", ")
				wipe(look.list)
				for i = 1, #names do look.list[i] = names[i] end
			end
			-- (Newly found: the frames' pass at once, to bring the minimap up.)
			if not up then ns.framesWake = "quest giver plate" end
		end
	end

	-- (Asked last by the frames' pass (NodeSweep.lua's ns.IsMinimapRevealed): the look below runs only while
	-- the pass has asked lately, so the same gates as ever decide whether it's wanted.)
	look.askedAt = -math.huge
	local function FeatureOn()
		local db = ns.db
		return db and db.handleMinimap ~= false and db.minimapQuestGivers == true and SetUnitCursorTexture ~= nil or false
	end

	-- No look every second (2026-12-03, the rest sleep: it walked all 40
	-- plates each second, standing still too). A plate's look as it's added
	-- (NAME_PLATE_UNIT_ADDED), and once more RECHECK later (its name or the
	-- game's cursor for it may come a moment late); gone as it's removed.
	-- All the plates looked at again (the stepper, a few a frame, at most
	-- once a second) as what a look reads may have changed: your quests
	-- (QUEST_LOG_UPDATE, QUEST_ACCEPTED, QUEST_TURNED_IN, QUEST_REMOVED,
	-- UNIT_QUEST_LOG_CHANGED: the quest cursor over an NPC), your level
	-- (PLAYER_LEVEL_UP: quests on offer), a talk closed (GOSSIP_CLOSED,
	-- QUEST_FINISHED: the learned low-level givers, db.lowLevelGivers), the
	-- tracking menu (MINIMAP_UPDATE_TRACKING: low-level quests shown), a
	-- loading screen, a setting (Quest turn-ins, Use Questie DB). A look
	-- reads: UnitExists, UnitIsPlayer, the cursor (SetUnitCursorTexture),
	-- UnitGUID (the NPC's id), UnitName, those lists and Questie's givers
	-- (kept 2 s by QuestieMinimap.lua: read at each look, as before). Heard
	-- only while the frames' pass has asked within ASK_STALE (the minimap
	-- reveal in use): not asked, the next event lets them go, and the next
	-- ask takes them up with a look of every plate. A giver's plate up keeps
	-- it seen (HOLD after it goes, as after the last look that found one).
	local ASK_STALE, RECHECK = 10, 1
	glow.plateIndex = {}
	for i = 1, 40 do glow.plateIndex[PLATE_UNITS[i]] = true end
	local events = CreateFrame("Frame")
	local EVENTS = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED",
		"QUEST_TURNED_IN", "QUEST_REMOVED", "UNIT_QUEST_LOG_CHANGED", "PLAYER_LEVEL_UP", "MINIMAP_UPDATE_TRACKING",
		"GOSSIP_CLOSED", "QUEST_FINISHED", "PLAYER_ENTERING_WORLD" }
	function glow.Rescan()
		glow.rescanDue = false
		if not glow.listening or OldWay() then return end
		glow.rescanAt = GetTime()
		ns.NoteLoopWake("Quest givers look", "all plates")
		scan.i = 0 -- (one under way: started again, its lists read afresh)
		stepper:Show()
	end
	function glow.RescanSoon()
		if glow.rescanDue then return end
		glow.rescanDue = true
		-- (At most one a second: QUEST_LOG_UPDATE comes in runs.)
		C_Timer.After(math.max(0, glow.rescanAt + 1 - GetTime()), glow.Rescan)
	end
	function glow.Listen(on)
		if on == glow.listening then return end
		glow.listening = on
		for _, event in ipairs(EVENTS) do
			if on then pcall(events.RegisterEvent, events, event) else events:UnregisterEvent(event) end
		end
		wipe(glow.givers)
		wipe(glow.recheck)
		if on then
			glow.rescanAt = -math.huge
			glow.Rescan()
		end
	end
	-- One plate's look: true when what it found changed.
	function glow.LookAt(unit)
		ReadLists()
		local name = ScanPlate(unit)
		if name == glow.givers[unit] then return false end
		glow.givers[unit] = name
		return true
	end
	-- (Published at once, unless a look of every plate is under way: its end does.)
	function glow.Publish()
		if not stepper:IsShown() then Finish(true) end
	end
	function glow.RecheckRun()
		glow.recheckDue = false
		if not glow.listening or OldWay() then return end
		ns.NoteLoopWake("Quest givers look", "added plate again")
		local changed = false
		for unit in pairs(glow.recheck) do
			if glow.LookAt(unit) then changed = true end
			glow.recheck[unit] = nil
		end
		if changed then glow.Publish() end
	end
	events:SetScript("OnEvent", ns.Profiled("Quest givers plate look", function(_, event, unit)
		if not glow.listening then return end
		-- (Off, the old way, or not asked for a while: let go till asked again.)
		if OldWay() or not FeatureOn() or GetTime() - look.askedAt >= ASK_STALE then return glow.Listen(false) end
		-- (A secret unit can't key the tables or be compared: left out, as an error left it. 2026-12-16.)
		if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Quest givers plate look events") end
		if event == "NAME_PLATE_UNIT_ADDED" then
			if not glow.plateIndex[unit] then return end
			glow.recheck[unit] = true
			if not glow.recheckDue then
				glow.recheckDue = true
				C_Timer.After(RECHECK, glow.RecheckRun)
			end
			if glow.LookAt(unit) then glow.Publish() end
		elseif event == "NAME_PLATE_UNIT_REMOVED" then
			if not glow.plateIndex[unit] then return end
			glow.recheck[unit] = nil
			if glow.givers[unit] ~= nil then
				glow.givers[unit] = nil
				glow.Publish()
			end
		elseif event ~= "UNIT_QUEST_LOG_CHANGED" or unit == "player" then
			glow.RescanSoon()
		end
	end))
	-- (A setting the looks read changed: all looked at again; turned off, let go.)
	if ns.Listen then
		ns.Listen("SETTINGS_CHANGED", function()
			if not glow.listening then return end
			if not FeatureOn() then return glow.Listen(false) end
			glow.RescanSoon()
		end)
	end
	ns.questGiverGlow = glow -- (for the offline matrix)

	function ns.QuestGiversRevealed(now, ownLook)
		if not FeatureOn() then return false end
		if not ownLook then look.askedAt = now end
		if OldWay() then
			if now - look.at >= LOOK_EVERY and not stepper:IsShown() then
				look.at = now
				scan.i = 0
				stepper:Show()
			end
		else
			if not glow.listening then glow.Listen(true) end
			if next(glow.givers) ~= nil then look.seenAt = now end
		end
		if now - look.seenAt < HOLD then return true, look.names end
		return false
	end
	-- (A look every LOOK_EVERY of its own, not only when the frames' pass runs: in CineMode out of fights the
	-- pass can wait a second (CINE_SLOW_PASS), so looks came every one to two seconds, and turning, a giver's
	-- plate up for a moment was missed: the minimap came up seconds late or not at all. It had looked on time
	-- only because the mouse on a new unit woke the pass 3-5 times a second, which it no longer does
	-- (Frames.lua's wake). The replay bench's turning minute, 2026-12-03. A newly found giver still wakes
	-- the pass at once (the stepper).)
	-- (Now only with ns.perfOld.glowEvents, as before, for the bench. 2026-12-03.)
	ns.FeatureLoop(CreateFrame("Frame"), function()
		ns.QuestGiversRevealed(GetTime(), true)
	end, function()
		return OldWay() and GetTime() - look.askedAt < 3
	end, LOOK_EVERY)
end

-- For /cine debug questmob: EnhanceQoL's quest "!" on the unit's plate (a
-- texture of its own on the plate's unit frame, atlas QuestNormal, right of
-- the health bar by default), whether it shows, and which frames on the
-- plate cover its middle (a frame draws over its parent's textures).
function ns.DescribeEQoLMarker(unit)
	if not (ns.AddOnLoaded and ns.AddOnLoaded("EnhanceQoL")) then
		return { "eqol: not loaded" }
	end
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	if not (ok and plate) then
		return { "eqol: no plate for the unit" }
	end
	local unitFrame = plate.UnitFrame
	if not unitFrame or not ns.Reachable(unitFrame) then
		return { "eqol: plate's unit frame forbidden" }
	end
	local function N(fn, ...)
		local okN, a, b = pcall(fn, ...)
		if not okN then return "err" end
		if not Known(a) or not Known(b) then return "secret" end
		return b ~= nil and (tostring(a) .. "," .. tostring(b)) or tostring(a)
	end
	local function Num(fn, ...)
		local okN, a = pcall(fn, ...)
		return okN and Known(a) and type(a) == "number" and a or nil
	end
	local lines = {}
	-- (EQoL skips a unit whose identity the game makes secret: C_Secrets.)
	local secrets = _G.C_Secrets
	lines[1] = ("eqol: in instance=%s, plate fade=%s, unit frame alpha=%s, quest mob (ours)=%s, identity secret=%s"):format(
		tostring(IsInInstance()), tostring(unitFrame.cinematicAlpha or 1), N(unitFrame.GetAlpha, unitFrame),
		tostring(ns.IsQuestMob and ns.IsQuestMob(unit)),
		secrets and secrets.ShouldUnitIdentityBeSecret and N(secrets.ShouldUnitIdentityBeSecret, unit) or "no api")
	local okR, regions = pcall(function() return { unitFrame:GetRegions() } end)
	local found
	for _, region in ipairs(okR and regions or {}) do
		local okA, atlas = pcall(function() return region.GetAtlas and region:GetAtlas() end)
		if okA and Known(atlas) and atlas == "QuestNormal" and rawget(region, "progress") then
			found = region
		end
	end
	-- (Moved onto our frame on the plate: held by Plates/PlateQuestMarks.lua.)
	local held = ns.plateQuestMarks.Of("eqolMoveIcons", plate)
	found = found or held
	if not found then
		lines[2] = "eqol marker: none on this plate (EQoL hasn't made one: not a quest mob to it, or its option off)"
		return lines
	end
	local okP, point, rel, relPoint, x, y = pcall(found.GetPoint, found, 1)
	local relName = okP and rel and (rel == unitFrame.HealthBarsContainer and "HealthBarsContainer"
		or rel == unitFrame.healthBar and "healthBar" or rel == unitFrame and "unitFrame"
		or (rel.GetName and rel:GetName()) or tostring(rel)) or "?"
	local okL, layer, sub = pcall(found.GetDrawLayer, found)
	lines[2] = ("eqol marker: shown=%s visible=%s alpha=%s effective=%s size=%s layer=%s/%s point=%s %s %s %s,%s"):format(
		N(found.IsShown, found), N(found.IsVisible, found), N(found.GetAlpha, found),
		N(found.GetEffectiveAlpha, found), N(found.GetSize, found), tostring(okL and layer), tostring(okL and sub),
		tostring(okP and point), relName, tostring(okP and relPoint), tostring(okP and x), tostring(okP and y))
	lines[2] = lines[2] .. (" | moved=%s on our spot=%s hidden under ours=%s, its own anchor kept=%s, switch=%s"):format(
		tostring(held ~= nil and held == found), tostring(found.cineOn ~= nil), tostring(found.cineAlpha == 0),
		tostring(found.cineTheirs ~= nil), tostring(ns.Setting("eqolMoveIcons")))
	-- What covers its middle: frames on the unit frame (drawn over its textures).
	local cx, cy = Num(function() return (found:GetCenter()) end), Num(function() return select(2, found:GetCenter()) end)
	if not (cx and cy) then
		lines[3] = "eqol marker: its spot is unreadable"
		return lines
	end
	-- (And the plate's own: ours and other addons' that sit on it, unit frame apart.)
	local covers = {}
	local okK, kids = pcall(function()
		local list = { unitFrame:GetChildren() }
		for _, kid in ipairs({ plate:GetChildren() }) do
			if kid ~= unitFrame then list[#list + 1] = kid end
		end
		return list
	end)
	for _, kid in ipairs(okK and kids or {}) do
		if ns.Reachable(kid) and ns.Flag(kid:IsVisible()) then
			local l, r = Num(kid.GetLeft, kid), Num(kid.GetRight, kid)
			local b, t = Num(kid.GetBottom, kid), Num(kid.GetTop, kid)
			if l and r and b and t and cx >= l and cx <= r and cy >= b and cy <= t then
				local alpha = Num(kid.GetEffectiveAlpha, kid)
				covers[#covers + 1] = ("%s (level %s, alpha %s, %dx%d)"):format(
					(kid.GetName and kid:GetName()) or (kid == unitFrame.HealthBarsContainer and "HealthBarsContainer")
					or (kid == unitFrame.PlayerLevelDiffFrame and "PlayerLevelDiffFrame") or "unnamed",
					tostring(Num(kid.GetFrameLevel, kid)), alpha and ("%.2f"):format(alpha) or "?", r - l, t - b)
			end
		end
	end
	lines[3] = "eqol marker: frames over its middle: " .. (#covers > 0 and table.concat(covers, "; ") or "none")
	return lines
end
end) -- (ns.Module "visions")
