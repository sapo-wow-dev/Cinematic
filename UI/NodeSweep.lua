-- Cinematic minimap sweep: what's on the minimap, for its Reveal boxes
-- (Minimap page: nearby ore, herbs and treasure, quests, other icons).
local ADDON_NAME, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("UI/NodeSweep.lua")

-- The game doesn't tell addons where the tracking dots are, but it answers a
-- pretend mouse on the minimap (Minimap:UpdateMouseoverAtPoint, in screen
-- pixels) with what its tooltip would say there
-- (C_TooltipInfo.GetMinimapMouseover): the names of the dots under it. So a
-- grid of points is tried, and each name heard is sorted (ns.NodeKind). The
-- minimap has to be full size and on the screen for that, faded or not: see
-- ns.KeepMinimapFullSize. (Shrunk, it can be grown for the sweep only and
-- put back in the same call, before the screen is drawn again, but the game
-- adds no new dots to it while it's shrunk: grow is for /cine debug nodes.)

local STEP = 12          -- minimap units between two points of the grid (each sweep sets it: SweepStep)
local RIM_BAND = 24      -- minimap units in from the rim: a quest name heard only there is its rim arrow
local RIM_PROBE_IN = 4   -- minimap units in from the rim: the full sweep's ring of points (Probe)
local hearRadius         -- (set with the dot hearing, further down: OnlyAtRim reads it)
local SWEEP_EVERY = 1.5  -- seconds between two sweeps
local HOLD = 3           -- seconds the answer stays yes after the last sweep that found one

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value) == true
end

-- What a name on the minimap is (ns.NodeKind): "group" (you, someone in
-- your group, or a pet), "turnin" (a quest of yours that's done), "objective" (one of yours
-- that isn't: its area), "line" (one of that area's objectives), "herb", "ore",
-- "treasure", "mappin" (the game's map pin), "target" (your target's or soft
-- target's mark: reveals nothing), or "other" (quest givers among
-- them: their mark's name is just the NPC's, tested). A herb's dot has the name of
-- the herb it gives, so the client names them (item IDs, Classic's herbs); a
-- vein's or chest's name has a word for vein, deposit or chest in the client's
-- language. (Forever's new ore in the night elf starting zone is "Large
-- chunks of Amber": "chunk" too, in English.)
local HERB_ITEMS = {
	2447, 765, 2449, 785, 2450, 3820, 2453, 3355, 3369, 3356, 3357, 3818, 3821, 3358,
	3819, 4625, 8831, 8836, 8838, 8839, 8845, 8846, 13464, 13463, 13465, 13466, 13467, 13468,
}
local WORDS = {
	enUS = { ore = { "Vein", "Deposit", "Chunk", "chunk" }, treasure = { "Chest", "Trunk", "Strongbox" } },
	esES = { ore = { "Filón", "Depósito", "filón" }, treasure = { "Cofre", "cofre", "Baúl", "baúl" } },
	deDE = { ore = { "ader", "vorkommen", "Ader", "Vorkommen" }, treasure = { "truhe", "Truhe", "kiste", "Kiste" } },
	frFR = { ore = { "Filon", "Gisement", "filon" }, treasure = { "Coffre", "coffre", "Malle", "malle" } },
	itIT = { ore = { "Vena", "Deposito", "vena" }, treasure = { "Forziere", "forziere", "Baule", "baule" } },
	ptBR = { ore = { "Veio", "Depósito", "veio" }, treasure = { "Baú", "baú", "Arca", "arca" } },
	ruRU = { ore = { "жила", "Жила", "залежи", "Залежи" }, treasure = { "сундук", "Сундук" } },
	koKR = { ore = { "광맥", "광상" }, treasure = { "상자", "궤짝" } },
	zhCN = { ore = { "矿" }, treasure = { "箱" } },
	zhTW = { ore = { "礦" }, treasure = { "箱" } },
}
WORDS.enGB, WORDS.esMX = WORDS.enUS, WORDS.esES
local words = WORDS[GetLocale and GetLocale()] or WORDS.enUS
local herbNames, herbsMissing = {}, true

-- (Item names come from the server: ones not loaded yet are asked for, and
-- read again on a later call.)
local function LoadHerbNames()
	herbsMissing = false
	for _, id in ipairs(HERB_ITEMS) do
		local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
			or GetItemInfo and GetItemInfo(id)
		if type(name) == "string" and not Secret(name) then
			herbNames[name] = id -- (its item: the mark's icon, NodeIcon)
		else
			herbsMissing = true
			if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
		end
	end
end

-- Group members' names and your quests (title -> done), read again once
-- something changed.
local groupNames, questTitles = {}, {}
-- (Each quest's id by its title, where the log gives one: its objectives for
-- cursor.QuestWidths. questLogReads counts the reads, so what's worked out
-- from the log is worked out again only after a new one.)
local questIDs, questLogReads = {}, 0
local listsChanged = true
local function Plain(value)
	return type(value) == "string" and not Secret(value) and value or nil
end

local function ReadQuestLog()
	questLogReads = questLogReads + 1
	wipe(questIDs)
	if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
		local ok, count = pcall(C_QuestLog.GetNumQuestLogEntries)
		for i = 1, ok and type(count) == "number" and count or 0 do
			local okInfo, info = pcall(C_QuestLog.GetInfo, i)
			if okInfo and type(info) == "table" and not info.isHeader and Plain(info.title) then
				local done = C_QuestLog.IsComplete and info.questID and C_QuestLog.IsComplete(info.questID)
				questTitles[info.title] = done == true
				if type(info.questID) == "number" and not Secret(info.questID) then questIDs[info.title] = info.questID end
			end
		end
	elseif GetNumQuestLogEntries and GetQuestLogTitle then
		for i = 1, GetNumQuestLogEntries() do
			local title, _, _, isHeader, _, isComplete = GetQuestLogTitle(i)
			if not isHeader and Plain(title) then questTitles[title] = isComplete == 1 end
		end
	end
end

local function ReadLists()
	listsChanged = false
	wipe(groupNames)
	wipe(questTitles)
	-- (Pets too: a warlock's demon is on the minimap the whole time; and you:
	-- your arrow's tooltip has your name, tested.)
	local raid = IsInRaid and IsInRaid()
	local units = { "player", "pet" }
	for i = 1, GetNumGroupMembers and GetNumGroupMembers() or 0 do
		units[#units + 1] = raid and ("raid" .. i) or ("party" .. i)
		units[#units + 1] = raid and ("raidpet" .. i) or ("partypet" .. i)
	end
	-- (By the whole name, ns.NameKey: Forever's "Sapo Corto", as the minimap
	-- writes it. "Sapo" alone made any "Sapo Anything" a group dot.)
	for _, unit in ipairs(units) do
		local name = ns.UnitNameKey(unit)
		if name then groupNames[name] = true end
	end
	-- (The raid roster too, in case a unit's name comes back secret.)
	if raid and GetRaidRosterInfo then
		for i = 1, GetNumGroupMembers() do
			local ok, name = pcall(GetRaidRosterInfo, i)
			name = ok and ns.NameKey(Plain(name))
			if name then groupNames[name] = true end
		end
	end
	pcall(ReadQuestLog)
end

-- Your target's names: the game's own minimap tracking has a Target entry,
-- on and hidden from its menu, that marks your target and your soft enemy
-- target (forever.minimap.target-filter-marks-soft-target). The sweep heard
-- that mark as an icon and brought the faded minimap up for it (the user
-- 2026-12-05). Its name is "target" (NodeKind), which reveals nothing.
-- Kept apart from the group and quest lists: the soft target changes every
-- second or two, and those re-read the whole quest log.
local targetNames, targetsChanged = {}, true
local TARGET_UNITS = { "target", "softenemy", "softfriend" }
local function ReadTargets()
	targetsChanged = false
	wipe(targetNames)
	-- (The first name as before, for the mark's width; on Forever the whole
	-- "First Last" too, which NodeKind matches a dot's name on.)
	for _, unit in ipairs(TARGET_UNITS) do
		local name = Plain(UnitName(unit))
		if name then targetNames[name] = true end
		local whole = ns.SURNAMES and ns.UnitNameKey(unit)
		if whole and whole ~= name then targetNames[whole] = true end
	end
end
-- (A secret dot whose width is your target's name: the cursor sweep's name
-- for it, cursor.TargetDot. Here, not on cursor: NodeKind reads it.)
local TARGET_DOT = "your target's mark (not a node)"
-- Your target's names now (name -> true; read only): cursor.TargetDot.
local function TargetNames()
	if targetsChanged then ReadTargets() end
	return targetNames
end

local TARGET_EVENTS = { PLAYER_TARGET_CHANGED = true, PLAYER_SOFT_ENEMY_CHANGED = true, PLAYER_SOFT_FRIEND_CHANGED = true }
local listWatcher = CreateFrame("Frame")
-- (PLAYER_REGEN_ENABLED: a fight over, the quest widths held through it built
-- ahead, WarmQuestWidths below.)
for _, event in ipairs({ "QUEST_LOG_UPDATE", "GROUP_ROSTER_UPDATE", "ZONE_CHANGED_NEW_AREA",
	"PLAYER_ENTERING_WORLD", "UNIT_PET", "PLAYER_TARGET_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED",
	"PLAYER_SOFT_FRIEND_CHANGED", "PLAYER_REGEN_ENABLED" }) do
	pcall(listWatcher.RegisterEvent, listWatcher, event)
end
local WarmQuestWidths -- (the quest widths built ahead: below, with cursor.QuestWidths)
listWatcher:SetScript("OnEvent", function(_, event)
	if TARGET_EVENTS[event] then
		targetsChanged = true
		return
	end
	if event ~= "PLAYER_REGEN_ENABLED" then
		listsChanged = true
		if event == "PLAYER_ENTERING_WORLD" then targetsChanged = true end
	end
	if WarmQuestWidths then WarmQuestWidths() end
end)

local function HasWord(name, list)
	for _, word in ipairs(list) do
		if name:find(word, 1, true) then return true end
	end
	return false
end

-- The icon on a node's mark (Mark where it is): a herb's own item; a vein's
-- ore, the ore item whose name shares the most of its words' starts with the
-- vein's (Copper Vein: Copper Ore; Dark Iron Deposit: Dark Iron Ore, not Iron
-- Ore; Kupferader: Kupfererz), in any language; a chest's a chest. The trade's
-- icon when nothing fits.
local ORE_ITEMS = {
	2770, 2771, 2772, 2775, 2776, 3858, 7911, 10620, 11370, -- copper, tin, iron, silver, gold, mithril, truesilver, thorium, dark iron
	3340, 4278, 5833, -- incendicite, lesser bloodstone, indurium
}
local ICONS = {
	herb = "Interface\\Icons\\Trade_Herbalism", ore = "Interface\\Icons\\Trade_Mining",
	treasure = "Interface\\Icons\\INV_Box_01",
}
local function ItemIcon(id)
	local get = C_Item and C_Item.GetItemIconByID or GetItemIcon
	local ok, icon = pcall(get or error, id)
	return ok and (type(icon) == "number" or type(icon) == "string") and not Secret(icon) and icon or nil
end
local function SharedStart(a, b)
	local i = 0
	while i < #a and i < #b and a:byte(i + 1) == b:byte(i + 1) do i = i + 1 end
	return i
end
local function OreIcon(vein)
	local best, bestScore = nil, 0
	for _, id in ipairs(ORE_ITEMS) do
		local ore = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) or GetItemInfo and GetItemInfo(id)
		if type(ore) == "string" and not Secret(ore) then
			local score = 0
			for veinWord in vein:lower():gmatch("%S+") do
				local most, whole = 0, false
				for oreWord in ore:lower():gmatch("%S+") do
					local shared = SharedStart(veinWord, oreWord)
					most = math.max(most, shared)
					whole = whole or (shared == #veinWord and shared == #oreWord)
				end
				-- (Not "de", "of"...; a whole short word does: Tin Vein, Tin Ore.)
				if most >= 4 or (whole and most >= 3) then score = score + most end
			end
			if score > bestScore then best, bestScore = id, score end
		elseif C_Item and C_Item.RequestLoadItemDataByID then
			pcall(C_Item.RequestLoadItemDataByID, id)
		end
	end
	return best and ItemIcon(best)
end
local function NodeIcon(name, kind)
	local icon
	if kind == "herb" and type(herbNames[name]) == "number" then icon = ItemIcon(herbNames[name]) end
	if kind == "ore" then icon = OreIcon(name) end
	return icon or ICONS[kind] or ICONS.treasure
end

function ns.NodeKind(name)
	if listsChanged then ReadLists() end
	if herbsMissing then LoadHerbNames() end
	-- (Forever's players have a surname: "Sapo Corto" on the minimap, and the
	-- lists keep it (ns.NameKey), so only the whole name matches: a stranger
	-- sharing a first name isn't your group or your target.)
	if groupNames[name] then return "group" end
	-- (Under a quest area's title, its objectives: "- 0/12 Kobold Laborer slain", tested.)
	if name:sub(1, 2) == "- " then return "line" end -- utf8: ascii (a prefix test)
	local done = questTitles[name]
	if done ~= nil then return done and "turnin" or "objective" end
	-- (The game's own map pin, the one you put on the world map, by its
	-- name in the client's language: Shortest Path Forever's journeys put it
	-- on each hop too. Reveal's Map pin box, not Other icons.)
	if name == _G.MAP_PIN then return "mappin" end
	if herbNames[name] then return "herb" end
	if HasWord(name, words.ore) then return "ore" end
	if HasWord(name, words.treasure) then return "treasure" end
	-- (Your target's mark: only a name that would be "other", so a herb or
	-- quest you face stays what it is.)
	if name == TARGET_DOT then return "target" end
	-- (ns.devTargetKindOff: /cine debug minimaptarget's "before" watch, as
	-- it was without the target kind. Dev only, never saved.)
	if ns.devTargetKindOff then return "other" end
	local targets = TargetNames()
	if targets[name] then return "target" end
	return "other"
end

local function MinimapEntry()
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == Minimap then return entry end
	end
end

-- The faded minimap's size and place back (see the top). Returns what puts it
-- back as it was, or nil when it isn't shrunk or moved off the screen.
-- (Kept full size, it's moved off the screen while faded with a quest area on it, Frames.lua
-- ns.ParkFullSize: the sweep hears nothing out there, tested, so it's put
-- back in its place for the sweep too.)
local function Grow()
	local entry = MinimapEntry()
	if not (entry and (entry.shrunk or entry.parkedFullSize)) then return nil end
	local scale, points = Minimap:GetScale(), {}
	for i = 1, ns.NumPoints(Minimap) do points[i] = { Minimap:GetPoint(i) } end
	if entry.shrunk then ns.FrameCall(Minimap, "SetScale", entry.savedScale or 1) end
	if entry.savedPoints then
		ns.FrameCall(Minimap, "ClearAllPoints")
		for _, p in ipairs(entry.savedPoints) do ns.FrameCall(Minimap, "SetPoint", p[1], p[2], p[3], p[4], p[5]) end
	end
	return function()
		ns.FrameCall(Minimap, "SetScale", scale)
		-- (Its anchors unread (a secret count): left on the ones it has, not
		-- cleared to none. Audit 2026-11-22.)
		if not points[1] then return end
		ns.FrameCall(Minimap, "ClearAllPoints")
		for _, p in ipairs(points) do ns.FrameCall(Minimap, "SetPoint", unpack(p)) end
	end
end

-- Whether this client lets the minimap be swept at all (retail doesn't,
-- tested: its Reveal boxes that need a sweep are hidden, Options.lua).
local function HasSweepApi()
	return Minimap.UpdateMouseoverAtPoint ~= nil and Minimap.SetUsingSoftCursor ~= nil
		and C_TooltipInfo ~= nil and C_TooltipInfo.GetMinimapMouseover ~= nil
end

-- Whether the game answers the pretend mouse at all (answer.state: nil not
-- known yet, "yes", "no"). WoW Forever's game 70862 has the functions but
-- answers only for where the real mouse is (tested: every point heard what the
-- real mouse was on, and nothing with it off the minimap, whatever the point's
-- units). Asked again each login, at your arrow in the minimap's middle while
-- it's shown (AnswerCheck, further down); a sweep that hears anything is a yes.
local answer = { state = nil, fails = 0 }
local ANSWER_TRIES = 3
-- (Known up front from WoW Forever's game 70862 on, so the Minimap page never
-- offers what can't work, even opened in the first seconds: no tries. If a
-- later patch answers again, /cine debug nodes spaces shows it: then raise
-- this to the build that broke it for good, or drop it.)
local NO_ANSWER_FROM = 70862
do
	local build = GetBuildInfo and tonumber((select(2, GetBuildInfo())))
	if not ns.isRetail and not ns.isClassicEra and build and build >= NO_ANSWER_FROM then
		answer.state = "no"
	end
end

-- One more try that heard nothing; enough of them and it's a no.
function ns.CountNoAnswer()
	answer.fails = answer.fails + 1
	if answer.fails >= ANSWER_TRIES and not answer.state then
		answer.state = "no"
		ns.Log("nodes", "the game doesn't answer the pretend mouse: minimap Reveal is off this login")
	end
end

-- Whether the minimap can be swept here: the functions, and the game answering
-- (retail has no such functions, tested: Reveal boxes that need a sweep are
-- hidden there, Options.lua; nor once the game doesn't answer).
function ns.CanSweepMinimap()
	return HasSweepApi() and answer.state ~= "no"
end

-- The cursor sweep, for nearby ore, herbs and treasure once the game doesn't
-- answer the pretend mouse: the minimap moved under the REAL mouse instead
-- (filled in further down, after the Reveal sweep).
local cursor = {}
-- (While profiling: a piece of a sweep timed as a part of "Minimap sweep".
-- One sweep frame reached 18.5 ms, unnamed, recording qeb73 2026-12-04.
-- started: debugprofilestop() taken only while ns.profiling, else nil.)
function cursor.Part(name, started)
	if started then ns.ProfileAdd(name, debugprofilestop() - started, 0, started) end
end
-- (A dot whose name the game keeps secret: Probe, below.)
cursor.DOT = "a dot on the minimap"
-- (A secret dot on a spot known not to be a node: cursor.Known.)
cursor.KNOWN = "a known dot (quest giver, town icon, your group or the map pin)"
-- (A secret dot whose width is one of your quests': cursor.QuestDot.)
cursor.QUEST = "a quest of yours (its area or where it's handed in)"
-- Minimap units around a grid point a dot answers from (12 measured), and
-- a little more for where the known spot's dot really sits.
cursor.KNOWN_REACH = 15
-- (The names those get, for /cine debug mappin's verdicts.)
ns.CURSOR_DOT_NAMES = { dot = cursor.DOT, known = cursor.KNOWN, quest = cursor.QUEST }
-- Where it looks: Nearby Dots' Show in row (Minimap page: Combat and
-- Location), Open world ticked to start with (not in cities, instances or
-- BGs, as its old Except in had it).
cursor.ROW = "minimap:dots"
ns.LIST_DEFAULTS.worldShow[cursor.ROW] = true
ns.MINIMAP_DOTS_ROW = cursor.ROW
-- Whether that row shows anywhere at all: its rule (but "never"), or any of
-- its Combat and Location ticks. With nothing ticked, what's under it on the
-- Minimap page greys, and Switch Find Herbs and Find Minerals stops, as with
-- Nearby Dots' own tick off (minimapNodesByCursor, in Reveal for since
-- 2026-12-01). (db: the settings, or a copy of them.)
local DOTS_LISTS = { "combatShow", "worldShow", "cityShow", "groupShow", "instanceShow", "bgShow" }
function ns.DotsRowAnywhere(db)
	db = db or ns.db
	if not db then return false end
	local rule = type(db.frameRules) == "table" and db.frameRules[cursor.ROW]
	if type(rule) == "string" and rule:find("%S") then return not rule:match("^%s*never%s*$") end
	for _, list in ipairs(DOTS_LISTS) do
		local on
		if type(db[list]) == "table" then on = db[list][cursor.ROW] end
		if on == nil then on = ns.LIST_DEFAULTS[list][cursor.ROW] end
		if on then return true end
	end
	return false
end

-- The pretend mouse's turn on the minimap (OnMinimap): the faded minimap
-- grown or back on the screen for it (Grow) and the soft cursor on, then
-- both put back. The Reveal sweep runs as a job over several frames
-- (sweepJob, a coroutine: PER_FRAME points a frame, not ~400 at once, a
-- stutter every sweep): between frames the minimap is put back and the
-- cursor off, and the turn ends if a fight starts or your mouse comes onto
-- the minimap meanwhile.
local PER_FRAME = 60
local session -- the turn going on: { grow, putBack, chunk (in the job) }
local framePoints = 0 -- points the job has tried this frame (all its turns)
local sweepJob -- the Reveal sweep's coroutine while it runs

-- Why the pretend mouse can't have the minimap now, or nil.
local function NotReady()
	-- (Not ns.CanSweepMinimap: /cine debug nodes still tries once the game stopped answering.)
	if not HasSweepApi() then return "this client can't move a pretend mouse over the minimap" end
	-- (Not in combat; nor with your own mouse there, whose tooltip it would change.)
	-- (A fight as soon as you're in one, UnitAffectingCombat, as cursor.NotReady
	-- asks it: InCombatLockdown comes a moment later, and a point started in
	-- that moment ran in the fight. /perf forever-2026-12-07-1233: one point's
	-- quest widths, 26.5 ms in a fight. ns.perfOld.sweepLockdownOnly: as before.)
	if InCombatLockdown() then return "in combat" end
	if not (ns.perfOld and ns.perfOld.sweepLockdownOnly) and ns.Flag(UnitAffectingCombat("player")) then
		return "in combat"
	end
	-- (/cine debug nodes mouse: tried with your mouse there anyway.)
	if ns.Flag(Minimap:IsMouseOver()) and not ns.sweepWithMouse then return "your mouse is over the minimap" end
	local entry = MinimapEntry()
	if entry and entry.parkedFullSize and ns.IsEntryHovered(entry) then return "your mouse is over the minimap" end
end

ns.DotSweepNotReady = function() return NotReady() end -- (Tools/offline/dotquest.lua)

local function Enter(turn)
	local entry = MinimapEntry()
	turn.parked = entry and entry.parkedFullSize
	if turn.grow or turn.parked then
		local ok, result = pcall(Grow)
		if not ok then return "couldn't grow the minimap: " .. tostring(result) end
		turn.putBack = result
		turn.grown = turn.grown or (result ~= nil and not turn.parked)
	end
	pcall(Minimap.SetUsingSoftCursor, Minimap, true)
end

local function Leave(turn)
	pcall(Minimap.SetUsingSoftCursor, Minimap, false)
	if turn.putBack then
		local ok, err = pcall(turn.putBack)
		if not ok then ns.Log("nodes", "couldn't put the minimap back: " .. tostring(err)) end
		turn.putBack = nil
	end
end

-- After each point: in the job, once PER_FRAME are done, the rest waits for
-- the next frame. (An error ends the job: it's not a pcall's, which can't
-- wait across frames in Lua 5.1.)
local function Pause()
	local turn = session
	if not (turn and turn.chunk and sweepJob and coroutine.running() == sweepJob) then return end
	framePoints = framePoints + 1
	if framePoints < PER_FRAME then return end
	framePoints = 0
	Leave(turn)
	coroutine.yield()
	local why = NotReady() or Enter(turn)
	if why then error({ stopped = why }) end
end

-- The names the pretend mouse hears at px, py (minimap units from the middle),
-- as the tooltip lines; nil and why if the game refused.
local NO_LINES = {} -- (read only)
local function MouseoverAt(x, y)
	Minimap:UpdateMouseoverAtPoint(x, y)
	return C_TooltipInfo.GetMinimapMouseover()
end
local function Listen(px, py)
	if cursor.s then return cursor.Look(px, py) end
	local left, bottom = Minimap:GetLeft(), Minimap:GetBottom()
	local scale, width = Minimap:GetEffectiveScale(), Minimap:GetWidth()
	if not (left and bottom and scale and width) or width <= 0 then return nil, "the minimap has no place" end
	local half = width / 2
	if ns.profiling then ns.ProfileCount("minimap points") end
	local ok, data = pcall(MouseoverAt, (left + half + px) * scale, (bottom + half + py) * scale)
	Pause()
	if not ok then return nil, "the game refused: " .. tostring(data) end
	local lines = not Secret(data) and type(data) == "table" and data.lines
	return type(lines) == "table" and not Secret(lines) and lines or NO_LINES
end

-- Whether the game wrote a tooltip line gray: a dot on the other side of
-- indoors and outdoors from you (in a cave while you're out, or the other way
-- round), drawn grayed on the minimap too.
local function GrayLine(text, color)
	if type(color) == "table" and not Secret(color) and type(color.r) == "number"
		and math.abs(color.r - color.g) < 0.05 and math.abs(color.g - color.b) < 0.05 and color.r < 0.8 then
		return true
	end
	return type(text) == "string" and text:find("|cff7f7f7f") ~= nil
end

-- Tries a grid of points over the minimap as it is now. Each name heard goes
-- to found[name] = { points, gray, list } (gray: a dot in a cave; list: the
-- points' offsets from the minimap's centre, x, y pairs); stop(name), when
-- given, ends the sweep at the first name it says yes to. radius, when given:
-- only that far from the middle (minimap units).
-- (cx, cy, when given: the grid's middle instead of the minimap's, its
-- points still only on the minimap.)
local function Probe(step, found, stop, radius, cx, cy, phaseX, phaseY)
	local width = Minimap:GetWidth()
	if not width or width <= 0 then return nil, "the minimap has no place" end
	local probes = 0
	local half = width / 2
	local reach = math.min(radius or half, half)
	-- One point: what it hears goes into found. Returns true to stop (stop
	-- said yes), or nil and why the game refused.
	local function Hear(dx, dy)
		probes = probes + 1
		local lines, why = Listen(dx, dy)
		if not lines then return nil, why end
		if ns.devSweepProbed then ns.devSweepProbed(dx, dy) end -- (dev: Dev/MinimapCopy.lua, every point tried, heard or not)
		-- (Secret lines at this point that a known spot explains: a quest
		-- giver, town icon or group member within a dot's reach, cursor.Known.)
		local explained = cursor.s and cursor.known and cursor.KnownNear(dx, dy) or 0
		local asked, pointResult, pointHow, pointQuest, pointTarget -- (the dot's measure, once a point)
		for _, line in ipairs(lines) do
			local text, color = line.leftText, line.leftColor
			-- (Forever since its 2026-11-12 patch: every minimap name is secret,
			-- even with your own mouse on the dot (tested). In the cursor sweep
			-- such a line counts as a dot, nameless: any dot brings the minimap
			-- up, the user's choice 2026-11-13; one a known spot explains doesn't.)
			if Secret(text) and cursor.s then
				if explained > 0 then
					explained = explained - 1
					text = cursor.KNOWN
				else
					text = cursor.DOT
					-- (Show ore and herb names by the minimap: in this frame the dot is under the
					-- pointer, so its tooltip can be measured now. Each dot
					-- heard: one your filters leave out isn't a node, and the
					-- sweep goes on past it.)
					local s = cursor.s
					local names = s and ns.db and ns.db.minimapDotNames
					-- (Once a point: its other secret lines are the same tooltip,
					-- the same measure.)
					if not asked then
						asked = true
						if names then
							s.named = true
							local ok
							local at = ns.profiling and debugprofilestop()
							ok, pointResult, pointHow = pcall(cursor.NameDot)
							cursor.Part("Minimap sweep: name a dot", at)
							if not ok then pointResult, pointHow = nil, "error " .. tostring(pointResult) end
						end
						-- (A dot no ore or herb name fits: one of your quests? Then
						-- not a node, names or not: cursor.QuestDot.)
						if s and (pointResult or not names) then
							local questAt = ns.profiling and debugprofilestop()
							local okQuest, quest, w = pcall(cursor.QuestDot, pointResult)
							cursor.Part("Minimap sweep: a dot a quest's?", questAt)
							pointQuest = okQuest and quest or nil
							-- (No quest's width: your target's mark? cursor.TargetDot.
							-- Else heard far around, an area. Not in a pcall: it
							-- waits frames, cursor.AreaDot.)
							if okQuest and not quest and w then
								local okTarget, target = pcall(cursor.TargetDot, w)
								if okTarget and target then
									pointTarget = target
								elseif cursor.AreaDot(dx, dy, w) then
									pointQuest = cursor.AREA
								end
							end
						end
					end
					local result, how, quest = pointResult, pointHow, pointQuest
					if quest then
						text = quest == cursor.AREA and cursor.AREA or cursor.QUEST
						s.quests = (s.quests or 0) + 1
						s.questTitle = quest
					elseif pointTarget then
						text = cursor.TARGET
						s.targets = (s.targets or 0) + 1
						s.targetName = pointTarget
					elseif names then
						local reveal, label = cursor.Judge(result)
						if reveal then
							s.dotLabel, s.dotHow, s.dotResult = label, how, result
						else
							text = cursor.SKIP
							s.skipped = (s.skipped or 0) + 1
							s.skipHow = how
						end
					end
				end
				-- (dotsweep's shots near a real node: every dot passed over, for a while.)
				if ns.devSkipDotsTill and GetTime() < ns.devSkipDotsTill then text = cursor.SKIP end
					-- (dev: Dev/MinimapCopy.lua's pings: what this point turned out to be, a node or not, and its name read.)
					if ns.devSweepClass then ns.devSweepClass(dx, dy, text == cursor.DOT, text, pointResult) end
				color = nil
			end
			if type(text) == "string" and not Secret(text) then
				local gray = GrayLine(text, color)
				-- (Colour codes and icons out, one name a line.)
				local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
					:gsub("|T.-|t", ""):gsub("|A.-|a", "")
				for name in plain:gmatch("[^\n]+") do
					name = name:match("^%s*(.-)%s*$")
					if name ~= "" then
						local entry = found[name] or { points = 0 }
						entry.points = entry.points + 1
						-- (Each point, offset from the minimap's centre: where its dots are.)
						entry.list = entry.list or {}
						entry.list[#entry.list + 1], entry.list[#entry.list + 2] = dx, dy
						entry.gray = entry.gray or gray
						-- (The line as the game wrote it, and its colour: for /cine debug nodes raw.)
						entry.raw = entry.raw or text
						entry.color = entry.color or (type(color) == "table" and not Secret(color)
							and type(color.r) == "number" and ("%02x%02x%02x"):format(color.r * 255,
							color.g * 255, color.b * 255)) or nil
						found[name] = entry
						if stop and stop(name, entry) then return true end
					end
				end
			end
		end
		return false
	end
	local full = not radius and not cx
	cx, cy = cx or 0, cy or 0
	-- (phaseX, phaseY: the lattice moved that far, the disc it fills not: points a step further out are in the
	-- loop for the side it moves away from. Without them it's the same grid as ever.)
	local phx, phy = phaseX or 0, phaseY or 0
	for gx = -reach - step, reach, step do
		for gy = -reach - step, reach, step do
			local dx, dy = cx + gx + phx, cy + gy + phy
			if (gx + phx) ^ 2 + (gy + phy) ^ 2 <= reach * reach and dx * dx + dy * dy <= half * half then
				local done, why = Hear(dx, dy)
				if done == nil then return nil, why end
				if done then return found, probes end
			end
		end
	end
	-- (The whole minimap: a ring just inside its rim too. A quest's area that
	-- only just reaches over the rim is a thin sliver the grid can miss, and
	-- its outline still shows on a faded full-size minimap.)
	if full then
		local r = half - RIM_PROBE_IN
		local count = math.max(8, math.ceil(2 * math.pi * r / step))
		for i = 0, count - 1 do
			local angle = 2 * math.pi * i / count
			local done, why = Hear(r * math.cos(angle), r * math.sin(angle))
			if done == nil then return nil, why end
			if done then return found, probes end
		end
	end
	return found, probes
end

-- The minimap made ready for the pretend mouse, fn() run on it, and the
-- minimap put back. Returns fn's two results and whether it was grown, or
-- nil and why not. (grow: a shrunk faded minimap is grown for it; refresh:
-- the game places its dots first, Minimap:UpdateBlips.)
local function OnMinimap(grow, refresh, fn)
	local why = NotReady()
	if why then return nil, why end
	local turn = { grow = grow, chunk = sweepJob ~= nil and coroutine.running() == sweepJob }
	why = Enter(turn)
	if why then return nil, why end
	local before = session
	session = turn
	if refresh and Minimap.UpdateBlips then pcall(Minimap.UpdateBlips, Minimap) end
	local ok, first, second
	if turn.chunk then
		ok, first, second = true, fn() -- (an error here ends the job, which puts the minimap back)
	else
		ok, first, second = pcall(fn)
	end
	Leave(turn)
	session = before
	if not ok then return nil, "the game refused: " .. tostring(first) end
	return first, second, turn.grown == true
end

-- One sweep: found (name -> { points, gray }), points tried, and whether the
-- faded minimap was grown for it (grow); or nil and why not. (refresh: has
-- the game place its dots first, Minimap:UpdateBlips, for /cine debug nodes
-- update; radius: only that far from the middle, as Probe.)
function ns.SweepMinimap(step, grow, stop, refresh, radius, cx, cy)
	return OnMinimap(grow, refresh, function() return Probe(step or STEP, {}, stop, radius, cx, cy) end)
end

-- /cine debug nodes spaces: the grid tried in each way the game might want
-- Minimap:UpdateMouseoverAtPoint's point (game 70862 stopped hearing screen
-- pixels: every point heard what the real mouse was on). Returns a line each.
function ns.NodeSpacesTest()
	local why = NotReady()
	if why then return { "can't: " .. why } end
	local turn = { grow = true }
	why = Enter(turn)
	if why then return { "can't: " .. why } end
	local lines = {}
	local ok, err = pcall(function()
		local w, left, bottom = Minimap:GetWidth(), Minimap:GetLeft(), Minimap:GetBottom()
		local s, half = Minimap:GetEffectiveScale(), Minimap:GetWidth() / 2
		local spaces = {
			{ "screen pixels", function(x, y) return (left + half + x) * s, (bottom + half + y) * s end },
			{ "UI units", function(x, y) return left + half + x, bottom + half + y end },
			{ "from the middle", function(x, y) return x, y end },
			{ "from the middle, y down", function(x, y) return x, -y end },
			{ "from bottom-left", function(x, y) return half + x, half + y end },
			{ "from top-left", function(x, y) return half + x, half - y end },
			{ "0 to 1", function(x, y) return (half + x) / w, (half + y) / w end },
			{ "0 to 1, y down", function(x, y) return (half + x) / w, (half - y) / w end },
			{ "-1 to 1", function(x, y) return x / half, y / half end },
		}
		for _, space in ipairs(spaces) do
			local heard, points = {}, 0
			for x = -half, half, 12 do
				for y = -half, half, 12 do
					if x * x + y * y <= half * half then
						points = points + 1
						local px, py = space[2](x, y)
						local data = select(2, pcall(MouseoverAt, px, py))
						local got = not Secret(data) and type(data) == "table" and data.lines
						if type(got) == "table" and not Secret(got) then
							for _, line in ipairs(got) do
								local text = line.leftText
								if type(text) == "string" and not Secret(text) then
									text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
									for name in text:gmatch("[^\n]+") do heard[name] = (heard[name] or 0) + 1 end
								end
							end
						end
					end
				end
			end
			local names = {}
			for name, count in pairs(heard) do names[#names + 1] = ("%s (%d)"):format(name, count) end
			table.sort(names)
			lines[#lines + 1] = ("%s: %s of %d points"):format(space[1],
				#names > 0 and table.concat(names, ", ") or "nothing", points)
		end
	end)
	Leave(turn)
	if not ok then lines[#lines + 1] = "stopped: " .. tostring(err) end
	-- (Without the soft cursor too, at your arrow in the middle.)
	local left, bottom, half = Minimap:GetLeft(), Minimap:GetBottom(), Minimap:GetWidth() / 2
	local s = Minimap:GetEffectiveScale()
	local data = select(2, pcall(MouseoverAt, (left + half) * s, (bottom + half) * s))
	local got = not Secret(data) and type(data) == "table" and data.lines
	lines[#lines + 1] = ("no soft cursor, middle: %s line(s)"):format(type(got) == "table" and #got or 0)
	-- (What else this build has to ask the minimap with.)
	local found = {}
	for key, value in pairs(getmetatable(Minimap).__index) do
		if type(value) == "function" and (key:find("Mouse") or key:find("Cursor") or key:find("Blip")
			or key:find("Point") or key:find("Tooltip") or key:find("Track") or key:find("Ping")) then
			found[#found + 1] = key
		end
	end
	table.sort(found)
	lines[#lines + 1] = "Minimap functions: " .. table.concat(found, ", ")
	found = {}
	for key in pairs(C_Minimap or {}) do found[#found + 1] = key end
	table.sort(found)
	lines[#lines + 1] = "C_Minimap: " .. (#found > 0 and table.concat(found, ", ") or "none")
	local vignettes = _G.C_VignetteInfo and _G.C_VignetteInfo.GetVignettes and _G.C_VignetteInfo.GetVignettes()
	lines[#lines + 1] = ("vignettes now: %s"):format(type(vignettes) == "table" and #vignettes or "no such function")
	return lines
end

-- Reveal (Minimap page): which kinds of name bring the minimap up. (Group
-- members and a quest area's objective lines count as nothing: the first are
-- on the minimap all the time, the second come with their quest's title.)
local REVEAL = {
	herb = "minimapRevealNodes", ore = "minimapRevealNodes", treasure = "minimapRevealNodes",
	turnin = "minimapRevealTurnIns",
	objective = "minimapRevealAreas", other = "minimapRevealIcons",
	mappin = "minimapRevealMapPin",
}
-- Shortest Path Forever (SPF) puts the map pin on each hop of a journey it
-- guides, the whole way: its public API says when (ShortestPathForever.API
-- .Active, true while a journey is guided, the player's own included). With
-- Not for Shortest Path ticked, the pin counts as SPF's then, not yours.
function ns.SPFLoaded()
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
	return loaded ~= nil and ns.Flag(loaded("ShortestPathForever")) == true
end
function ns.MapPinIsSPF()
	local api = type(_G.ShortestPathForever) == "table" and _G.ShortestPathForever.API
	if type(api) ~= "table" or type(api.Active) ~= "function" then return false end
	local ok, active = pcall(api.Active)
	return ok and active == true
end
local function MapPinSkipped()
	return ns.db.minimapRevealMapPinSkipSPF ~= false and ns.SPFLoaded() and ns.MapPinIsSPF()
end
-- Whether the cursor sweep leaves the map pin's dot out (cursor.Known).
function ns.MapPinIsKnownDot()
	return ns.db ~= nil and (not ns.db.minimapRevealMapPin or MapPinSkipped())
end
-- Where the game's map pin is from you, in yards north and west (the cursor
-- sweep's known spots: its name is secret there, cursor.Known), or nil when
-- there's none or it's on another continent. Both places go through the same
-- world position function (C_Map.GetWorldPosFromMapPos: x north, y west).
function ns.MapPinSpot()
	if not (C_Map and C_Map.GetUserWaypoint and C_Map.GetWorldPosFromMapPos and C_Map.GetBestMapForUnit
		and C_Map.GetPlayerMapPosition) then return nil end
	local okPin, pin = pcall(C_Map.GetUserWaypoint)
	if not okPin or type(pin) ~= "table" or Secret(pin) or type(pin.uiMapID) ~= "number" or Secret(pin.uiMapID)
		or not pin.position then return nil end
	local okThere, continent, there = pcall(C_Map.GetWorldPosFromMapPos, pin.uiMapID, pin.position)
	local mapID = C_Map.GetBestMapForUnit("player")
	if not okThere or not there or type(mapID) ~= "number" or Secret(mapID) then return nil end
	local pos = C_Map.GetPlayerMapPosition(mapID, "player")
	if not pos then return nil end
	local okHere, hereContinent, here = pcall(C_Map.GetWorldPosFromMapPos, mapID, pos)
	if not (okHere and here and hereContinent == continent) then return nil end
	local tx, ty, hx, hy = there.x, there.y, here.x, here.y
	local function Number(value) return type(value) == "number" and not Secret(value) end
	if not (Number(tx) and Number(ty) and Number(hx) and Number(hy)) then return nil end
	return { north = tx - hx, west = ty - hy, kind = "map pin" }
end
-- Your corpse while you're dead or a ghost: the game's corpse marker, from
-- you, like MapPinSpot. Its minimap arrow is a secret line like a node's: the
-- sweep heard it as a dot (dotname step corpse, run qbb1e 2026-12-02), so it's
-- a known spot, never a find.
function ns.CorpseSpot()
	if not ns.Flag(UnitIsDeadOrGhost("player")) then return nil end
	if not (C_DeathInfo and C_DeathInfo.GetCorpseMapPosition and C_Map and C_Map.GetBestMapForUnit
		and C_Map.GetPlayerMapPosition and C_Map.GetWorldPosFromMapPos) then return nil end
	local mapID = C_Map.GetBestMapForUnit("player")
	if type(mapID) ~= "number" or Secret(mapID) then return nil end
	local okBody, body = pcall(C_DeathInfo.GetCorpseMapPosition, mapID)
	local pos = C_Map.GetPlayerMapPosition(mapID, "player")
	if not (okBody and body and pos) then return nil end
	local okThere, continent, there = pcall(C_Map.GetWorldPosFromMapPos, mapID, body)
	local okHere, hereContinent, here = pcall(C_Map.GetWorldPosFromMapPos, mapID, pos)
	if not (okThere and okHere and there and here and continent == hereContinent) then return nil end
	local tx, ty, hx, hy = there.x, there.y, here.x, here.y
	local function Number(value) return type(value) == "number" and not Secret(value) end
	if not (Number(tx) and Number(ty) and Number(hx) and Number(hy)) then return nil end
	return { north = tx - hx, west = ty - hy, kind = "corpse" }
end
-- (A quest's area off the minimap has an arrow on its rim pointing to it,
-- named like the quest, there the whole time (Track Quest POIs): a quest name
-- heard only near the rim is that arrow, and counts as nothing. The area
-- counts once it reaches further in.)
local QUEST_KINDS = { objective = true, turnin = true }
local function OnlyAtRim(entry)
	local half = (Minimap:GetWidth() or 0) / 2
	local list = entry and entry.list
	if not list or half <= 0 then return false end
	local inner = (half - RIM_BAND) ^ 2
	for i = 1, #list, 2 do
		if list[i] ^ 2 + list[i + 1] ^ 2 < inner then return false end
	end
	-- (Heard along more of the rim than one arrow can be, every point being
	-- within hearRadius of it: the edge of an area reaching over the rim.)
	local span = (2 * (hearRadius or 15) + 10) ^ 2
	for i = 1, #list, 2 do
		for j = i + 2, #list, 2 do
			if (list[i] - list[j]) ^ 2 + (list[i + 1] - list[j + 1]) ^ 2 > span then return false end
		end
	end
	return true
end

local function Wanted(name, entry)
	local kind = ns.NodeKind(name)
	local option = REVEAL[kind]
	if not (option ~= nil and ns.db[option] == true) then return false end
	if kind == "mappin" and MapPinSkipped() then return false end
	return not (QUEST_KINDS[kind] and OnlyAtRim(entry))
end
-- (Whether a name heard brings the minimap up: /cine debug mappin and the
-- offline check, Tools/offline/mappin.lua.)
ns.NameRevealsMinimap = Wanted

local function AnyReveal()
	if cursor.On and cursor.On() then return true end
	local db = ns.db
	-- (With the switches the Minimap page is under too. Audit 2026-11-25.)
	return db and ns.PageOn("handleMinimap") and ns.CanSweepMinimap() and (db.minimapRevealNodes
		or db.minimapRevealTurnIns or db.minimapRevealAreas or db.minimapRevealIcons
		or db.minimapRevealMapPin) or false
end

-- While a reveal is ticked, the faded minimap isn't shrunk and moved off the
-- screen as usual (the game stops adding dots to it then, tested): it stays
-- full size in its place at alpha 0, with its icons shrunk to nothing
-- (Minimap:SetIconScale), which hides its player arrow and dots too. They get
-- their size back as soon as it fades in. (Frames.lua, ns.SetEntryAlpha.)
-- (0.01 still left the arrow as one pixel in the middle: 0, or as near it as
-- the client takes.)
local ICON_TINY = { 0, 0.0001 }
local iconScale, iconsHidden, settingIcons, tinyUsed = 1, false, false, nil
if Minimap.SetIconScale then
	-- (Another addon's own icon scale is what's put back.)
	hooksecurefunc(Minimap, "SetIconScale", function(_, scale)
		if not settingIcons and type(scale) == "number" then iconScale = scale end
	end)
end

-- (In combat the minimap can't be shrunk: the answer from before the fight
-- stands, so its arrow doesn't show meanwhile.)
local keep = false
function ns.KeepMinimapFullSize()
	if not (InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))) then
		keep = ns.minimapStayFullSize -- (/cine debug nodes stay)
			or (Minimap.SetIconScale ~= nil and AnyReveal())
	end
	return keep or false
end

function ns.SetMinimapIconsHidden(hidden)
	if hidden == iconsHidden or not Minimap.SetIconScale then return end
	iconsHidden = hidden
	settingIcons = true
	if hidden then
		tinyUsed = nil
		for _, scale in ipairs(ICON_TINY) do
			if pcall(Minimap.SetIconScale, Minimap, scale) then
				tinyUsed = scale
				break
			end
		end
	else
		pcall(Minimap.SetIconScale, Minimap, iconScale)
	end
	settingIcons = false
end

-- For /cine debug minimap.
function ns.MinimapIconState()
	local methods = {}
	-- (With the value put back to: a 0 there, kept from something that set it, would
	-- leave the areas gone with the map up, B75.)
	for method, value in pairs(ns.BLOB_ALPHAS) do
		methods[#methods + 1] = method:gsub("^Set", ""):gsub("Alpha$", "") .. "=" .. tostring(value)
	end
	table.sort(methods)
	return ("icons hidden %s (scale %s, put back to %s), kept full size %s; quest areas hidden %s (%s)"):format(
		tostring(iconsHidden), tostring(iconsHidden and tinyUsed or iconScale), tostring(iconScale),
		tostring(ns.KeepMinimapFullSize()), tostring(ns.minimapBlobsHidden or false),
		#methods > 0 and table.concat(methods, ", ") or "none on this client")
end

-- The game's own settings that decide whether the minimap draws quest areas and
-- the ? marks (B75), for /cine debug minimap and the /cine log summary. Read-only,
-- typed-command cost: a few GetCVar calls and one pass over the tracking list.
local GAME_CVARS = { "questPOI", "minimapTrackedInfov4", "autoQuestWatch", "autoQuestProgress", "rotateMinimap",
	"minimapZoom", "minimapInsideZoom", "minimapTrackingClosestOnly", "minimapTrackingShowAll" }
local function CVarText(name)
	if not GetCVar then return "no GetCVar" end
	local ok, value = pcall(GetCVar, name)
	if not ok then return "error" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	return value == nil and "missing" or tostring(value)
end
-- (The tracking menu's entries: name=on/off(filter id), and whether a QuestPOIs one exists.)
local function TrackingText()
	local C = C_Minimap
	if not (C and C.GetNumTrackingTypes and C.GetTrackingInfo) then return "no tracking API", false end
	local okCount, count = pcall(C.GetNumTrackingTypes)
	if not (okCount and type(count) == "number") then return "tracking count unreadable", false end
	local questFilter = Enum and Enum.MinimapTrackingFilter and Enum.MinimapTrackingFilter.QuestPOIs
	local list, questEntry = {}, nil
	for i = 1, count do
		local okInfo, info = pcall(C.GetTrackingInfo, i)
		local filterID
		if C.GetTrackingFilter then
			local okFilter, filter = pcall(C.GetTrackingFilter, i)
			if okFilter and type(filter) == "table" then filterID = filter.filterID end
		end
		local name = okInfo and type(info) == "table" and type(info.name) == "string" and info.name or "?"
		local active = okInfo and type(info) == "table" and info.active == true
		if questFilter and filterID == questFilter then questEntry = active and "on" or "off" end
		list[#list + 1] = ("%s=%s%s"):format(name, active and "on" or "off", filterID and ("(" .. filterID .. ")") or "")
	end
	return ("%d entries: %s"):format(count, #list > 0 and table.concat(list, ", ") or "none"), questEntry
end
-- (The saved tracking bitmask by the game's own filter names; its default,
-- 2162728, decodes as TaxiNode, Innkeeper, QuestPOIs, AccountCompletedQuests.)
local function MaskText(raw)
	local n = tonumber(raw)
	local filters = Enum and Enum.MinimapTrackingFilter
	if not (n and filters) then return "" end
	local names = {}
	for name, id in pairs(filters) do
		-- (Each id is one bit, a power of two: that bit set = the quotient is odd.)
		if type(id) == "number" and id > 0 and math.floor(n / id) % 2 == 1 then names[#names + 1] = name end
	end
	table.sort(names)
	return " = " .. (#names > 0 and table.concat(names, "+") or "nothing")
end
function ns.MinimapGameSettings()
	local lines = {}
	local parts = {}
	for _, name in ipairs(GAME_CVARS) do
		parts[#parts + 1] = name .. "=" .. CVarText(name) .. (name == "minimapTrackedInfov4" and MaskText(CVarText(name)) or "")
	end
	lines[1] = "game settings for quest areas and ? marks: " .. table.concat(parts, ", ")
	local text, questEntry = TrackingText()
	lines[2] = "minimap tracking menu, " .. text
	lines[3] = "tracking menu QuestPOIs entry: " .. (questEntry and ("yes, " .. questEntry) or "NONE in the list")
	return lines
end

-- The quest, task and dig site areas (the blue shapes) ignore the minimap's
-- alpha as well: their own alphas and ring sizes go to 0 while it's faded
-- full size. The game can't say what they were, and Blizzard's UI never sets
-- them (so 1), unless another addon did: its value is what's put back.
-- On WoW Forever none of that hides the outline alone, nor a blank mask
-- alone, but all of them together do (tested 2026-11-10), and the cursor
-- sweep still hears the minimap so (it found ore with them on, tested): so
-- its mask goes blank too meanwhile (the map's ground goes with it, unseen
-- at alpha 0). The mask another addon set (a square minimap) is put back.
local BLOB_ALPHAS = {}
ns.BLOB_ALPHAS = BLOB_ALPHAS -- (for /cine debug minimap)
for _, kind in ipairs({ "Quest", "Task", "Arch" }) do
	for _, part in ipairs({ "InsideAlpha", "OutsideAlpha", "RingAlpha", "RingScalar" }) do
		local method = "Set" .. kind .. "Blob" .. part
		if Minimap[method] then BLOB_ALPHAS[method] = 1 end
	end
end
local blobsHidden, settingBlobs = false, false
for method in pairs(BLOB_ALPHAS) do
	hooksecurefunc(Minimap, method, function(_, alpha)
		if settingBlobs or type(alpha) ~= "number" or Secret(alpha) then return end
		BLOB_ALPHAS[method] = alpha
		-- (Set while hidden: back to 0, the value kept for later.)
		if blobsHidden then
			settingBlobs = true
			pcall(Minimap[method], Minimap, 0)
			settingBlobs = false
		end
	end)
end
local BLANK_MASK = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\BlipBlank"
local maskSet -- (the mask another addon set, once one did)
local FOREVER_MASK = "ui-hud-minimap-frame-generic-mask"
-- (Not retail: its mask is never blanked, SetMinimapBlobsHidden below, so nothing put
-- it back once blanked here.)
if Minimap.SetMaskTexture and not ns.isRetail then
	-- (Our blank one answered with another addon's own, inside our write: Leatrix Plus's
	-- square map does, so that one's blanked too, once: B39. Its mask is the one put back.)
	local answering = false
	hooksecurefunc(Minimap, "SetMaskTexture", function(_, texture)
		if Secret(texture) or answering or settingBlobs and (not blobsHidden or texture == BLANK_MASK) then return end
		maskSet = texture
		if blobsHidden then
			answering = true
			pcall(Minimap.SetMaskTexture, Minimap, BLANK_MASK)
			answering = false
		end
	end)
end
-- (No mask set by an addon since we loaded: the game's round one, or the
-- usual square one where an addon says the minimap is square.)
local function MaskBack()
	if maskSet ~= nil then return maskSet end
	local ok, shape = pcall(GetMinimapShape or error)
	if ok and shape == "SQUARE" then return "Interface\\ChatFrame\\ChatFrameBackground" end
	-- (WoW Forever's own round minimap is this atlas, set before we load;
	-- "Textures\\MinimapMask" there left the map blank, seen 2026-11-10.)
	if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(FOREVER_MASK) then return FOREVER_MASK end
	return "Textures\\MinimapMask"
end
-- (For /cine debug questarea: the two mask values, to try them one at a time, B75.)
ns.MinimapMaskValues = function() return BLANK_MASK, MaskBack() end

-- parked: the faded map is off the screen (Frames.lua ParkFullSize), which hides the areas by itself. Any
-- write of the quest blob's outside alpha, 0 or 1 or anything between, takes the areas of quests you have
-- not super tracked until a /reload (B75, tested on WoW Forever, q8438), so the alphas are written only
-- where the map can't be parked (a protected map in a fight) and on retail (not tested there).
local alphasWritten = false
function ns.SetMinimapBlobsHidden(hidden, parked)
	if hidden == blobsHidden then return end
	blobsHidden = hidden
	ns.minimapBlobsHidden = hidden
	settingBlobs = true
	if hidden and (ns.isRetail or not parked) then
		alphasWritten = true
		for method in pairs(BLOB_ALPHAS) do pcall(Minimap[method], Minimap, 0) end
	elseif not hidden and alphasWritten then
		alphasWritten = false
		for method, alpha in pairs(BLOB_ALPHAS) do pcall(Minimap[method], Minimap, alpha) end
	end
	if Minimap.SetMaskTexture and not ns.isRetail then
		pcall(Minimap.SetMaskTexture, Minimap, hidden and BLANK_MASK or MaskBack())
	end
	settingBlobs = false
end

-- From the Frames.lua tick: whether something ticked under Reveal is on the
-- minimap. Swept every SWEEP_EVERY seconds while the minimap is faded (or
-- fading), or up for what the last sweep found; between sweeps, and while one
-- can't run (in combat, the mouse on the minimap), the last answer stands.
local sweptAt, seenAt = -math.huge, -math.huge
local revealedBy -- the names that last revealed it, for /cine why (Why.lua)
local last = {} -- the last sweep, for /cine debug tracking
-- Whether the last sweep heard a quest's area on the minimap (not just its
-- arrow on the rim): the faded minimap waits off the screen meanwhile
-- (Frames.lua), since its blue outline shows through alpha 0. Elsewhere it
-- stays in its place: off the screen the game adds no new dots, tested.
local areaShown = false
function ns.MinimapAreaShown()
	return areaShown
end

-- Nearby ore, herbs and treasure's Mark where it is (minimapNodeMark): our
-- ring where a node shows up (MarkNode below), or a minimap ping, the same as
-- clicking the minimap (so your group sees it too). A node is the middle of the points that heard
-- its name next to each other: two dots of the same name are two nodes,
-- unless they touch. One counts as new unless a node of its name was close by
-- in the sweep before, in world yards where the client says where you are (so
-- walking past one doesn't ping it again).
local NODE_KINDS = { herb = true, ore = true, treasure = true }
-- The nodes the last sweep found: { name, x, y (offset from the minimap's
-- centre, its units), n, w (yards north and west in the world, when known) }.
local nodes = {}
local MATCH_YARDS, MATCH_UNITS = 30, 20 -- this close to one found before, of the same name: the same node
-- Nodes pinged lately, the same way (and when): one a sweep missed (its dot at
-- the minimap's edge, or hardly heard) isn't pinged again when it's back.
local pinged, PING_MEMORY = {}, 60 -- seconds

-- Yards per minimap unit and the minimap's turn (radians, 0 unless it
-- rotates), or nil where they can't be read.
local function View()
	local ok, radius = pcall(C_Minimap and C_Minimap.GetViewRadius or error)
	local width = Minimap:GetWidth()
	if not ok or type(radius) ~= "number" or Secret(radius) or radius <= 0 or not width or width <= 0 then return nil end
	local facing = 0
	if GetCVar("rotateMinimap") == "1" then
		facing = GetPlayerFacing and GetPlayerFacing()
		if type(facing) ~= "number" or Secret(facing) then return nil end
	end
	return radius / (width / 2), facing
end

-- Where you are: yards north and west (nil in instances, where it's hidden).
local function Here()
	local n, w = UnitPosition("player")
	if type(n) ~= "number" or Secret(n) or type(w) ~= "number" or Secret(w) then return nil end
	return n, w
end

-- One name's points (x, y pairs) split into nodes: points next to each
-- other on the grid are one dot's; each group's middle is where it is.
local function Groups(points, step)
	local count, group, list = #points / 2, {}, {}
	local reach = (step * 1.5) ^ 2
	for i = 1, count do
		if not group[i] then
			local sx, sy, size, queue, members = 0, 0, 0, { i }, {}
			group[i] = true
			while #queue > 0 do
				local j = table.remove(queue)
				local jx, jy = points[j * 2 - 1], points[j * 2]
				sx, sy, size = sx + jx, sy + jy, size + 1
				members[#members + 1] = j
				for k = 1, count do
					if not group[k] and (points[k * 2 - 1] - jx) ^ 2 + (points[k * 2] - jy) ^ 2 <= reach then
						group[k] = true
						queue[#queue + 1] = k
					end
				end
			end
			-- (Its third: how far its furthest point is from the middle.)
			local mx, my, far = sx / size, sy / size, 0
			for _, j in ipairs(members) do
				far = math.max(far, ((points[j * 2 - 1] - mx) ^ 2 + (points[j * 2] - my) ^ 2) ^ 0.5)
			end
			-- (Its fourth: the points' numbers.)
			list[#list + 1] = { mx, my, far, members }
		end
	end
	return list
end

-- Where the dots of one name really are, near x, y (minimap units from the
-- middle). The pretend mouse hears a dot over a disc some 15 units around it
-- (twice the real mouse's), so the middle of what heard it is only right
-- for a dot on its own, whole; two veins side by side are one patch whose
-- middle is the gap between them (marks sat there, tested). So, on a grid
-- LOOK apart:
-- - a patch one dot's size: its four edges are found (halving the step each
--   time), and the dot is halfway between each pair, to about a unit;
-- - a bigger patch: discs of the dot's size are fitted to its outline, each
--   where the most of the outline lies one radius off, as few as explain
--   it; two dots leave two arcs, however close.
-- The disc's radius is learned from the dots found whole (hearRadius).
-- Returns { { x, y }, ... }, or nil and why.
local LOOK = 3 -- minimap units between points
hearRadius = 15 -- minimap units a dot is heard around it (11 to 24; declared at the top)
local EDGE_STEPS = 5 -- halvings when finding an edge (to under a unit)
local ARC = 2 -- minimap units an outline point may be off a fitted disc
local MIN_ARC = 6 -- outline points a fitted disc has to explain
local ENOUGH = 0.85 -- of the best fit's explained outline: the fewest discs that reach it win
local MOST_DOTS = 6
local lastLocate -- (for /cine debug tracking)

local function Locate(name, x, y, reach)
	return OnMinimap(true, true, function()
		local width = Minimap:GetWidth()
		if not width or width <= 0 then return nil, "the minimap has no place" end
		local rim = (width / 2 - 1) ^ 2
		local probes = 0
		-- (Whether the pretend mouse hears the name at px, py; nil off the minimap.
		-- Second: whether the game wrote it gray, GrayLine.)
		local function Hears(px, py)
			if px * px + py * py > rim then return nil end
			probes = probes + 1
			local lines = Listen(px, py)
			if not lines then error("the game refused the pretend mouse") end
			for _, line in ipairs(lines) do
				local text = line.leftText
				if type(text) == "string" and not Secret(text) then
					local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
					for each in plain:gmatch("[^\n]+") do
						if each:match("^%s*(.-)%s*$") == name then return true, GrayLine(text, line.leftColor) end
					end
				end
			end
			return false
		end
		local spots = (function()
			-- The grid: cells i, j (LOOK apart round x, y) heard (true), not (false),
			-- or off the minimap (nil).
			local cells, grays, n = {}, {}, math.ceil(reach / LOOK)
			local function Key(i, j) return (i + 500) * 1000 + j + 500 end
			for i = -n, n do
				for j = -n, n do
					if i * i + j * j <= n * n then
						local key = Key(i, j)
						cells[key], grays[key] = Hears(x + i * LOOK, y + j * LOOK)
					end
				end
			end
			-- Patches: heard cells touching (sides or corners).
			local seen, patches = {}, {}
			for key, heard in pairs(cells) do
				if heard and not seen[key] then
					seen[key] = true
					local stack, patch = { key }, {}
					while #stack > 0 do
						local k = table.remove(stack)
						patch[#patch + 1] = k
						for _, d in ipairs({ -1001, -1000, -999, -1, 1, 999, 1000, 1001 }) do
							if cells[k + d] and not seen[k + d] then
								seen[k + d] = true
								stack[#stack + 1] = k + d
							end
						end
					end
					patches[#patches + 1] = patch
				end
			end
			local function Place(k) return x + (math.floor(k / 1000) - 500) * LOOK, y + (k % 1000 - 500) * LOOK end
			local found = {}
			for _, patch in ipairs(patches) do
				local first = #found + 1
				local area = #patch * LOOK * LOOK
				local sx, sy = 0, 0
				for _, k in ipairs(patch) do
					local px, py = Place(k)
					sx, sy = sx + px, sy + py
				end
				local mx, my = sx / #patch, sy / #patch
				local several = area > 1.35 * math.pi * hearRadius ^ 2
				local single
				if not several then
					-- One dot: its edges either way from the middle, halfway between.
					local function Edge(dx, dy)
						local inside, outside = 0, hearRadius * 1.7
						local at = Hears(mx + dx * outside, my + dy * outside)
						if at ~= false then return nil end -- (still heard, or off the minimap: no edge to trust)
						if not Hears(mx, my) then return nil end
						for _ = 1, EDGE_STEPS do
							local mid = (inside + outside) / 2
							if Hears(mx + dx * mid, my + dy * mid) then inside = mid else outside = mid end
						end
						return (inside + outside) / 2
					end
					local west, east = Edge(-1, 0), Edge(1, 0)
					if west and east then mx = mx + (east - west) / 2 end
					local south, north = Edge(0, -1), Edge(0, 1)
					if south and north then my = my + (north - south) / 2 end
					local whole = (west and east and south and north) ~= nil
					single = { mx, my, whole = whole, area = area }
					-- (Wider one way than the other, or than a dot: two close together,
					-- heard as one patch, tested; else what it's heard over teaches the
					-- radius, slowly.)
					if whole then
						local across, up = (west + east) / 2, (south + north) / 2
						if math.abs(across - up) > 2.5 or math.max(across, up) > hearRadius + 3 then
							several = true
						else
							hearRadius = math.max(11, math.min(24, hearRadius + ((across + up) / 2 - hearRadius) / 4))
						end
					end
				end
				if not several then
					found[#found + 1] = single
				else
					-- Several: the outline (heard cells next to one not heard),
					-- each point half a cell out; and each heard cell's room to
					-- the nearest one not heard (a disc's middle has a radius of it).
					local outline, misses = {}, {}
					for _, k in ipairs(patch) do
						local px, py = Place(k)
						for _, d in ipairs({ { -1000, -1, 0 }, { 1000, 1, 0 }, { -1, 0, -1 }, { 1, 0, 1 } }) do
							if cells[k + d[1]] == false then
								outline[#outline + 1] = { px + d[2] * LOOK / 2, py + d[3] * LOOK / 2 }
								misses[#misses + 1] = { px + d[2] * LOOK, py + d[3] * LOOK }
							end
						end
					end
					local centers = {}
					for _, k in ipairs(patch) do
						local px, py = Place(k)
						local room = math.huge
						for _, m in ipairs(misses) do room = math.min(room, (px - m[1]) ^ 2 + (py - m[2]) ^ 2) end
						centers[#centers + 1] = { px, py, room ^ 0.5 }
					end
					local most = math.min(MOST_DOTS, math.max(2, math.floor(area / (math.pi * hearRadius ^ 2) + 1)))
					local function Fit(r)
						local open, discs, explained = outline, {}, 0
						local function Votes(cx, cy)
							local votes = 0
							for _, o in ipairs(open) do
								if math.abs(((cx - o[1]) ^ 2 + (cy - o[2]) ^ 2) ^ 0.5 - r) <= ARC then votes = votes + 1 end
							end
							return votes
						end
						for _ = 1, most do
							local best, bx, by = 0, 0, 0
							for _, c in ipairs(centers) do
								if c[3] >= r - ARC - LOOK then
									local votes = Votes(c[1], c[2])
									if votes > best then best, bx, by = votes, c[1], c[2] end
								end
							end
							if best < MIN_ARC then break end
							-- (A unit either way, in case it fits better between cells.)
							local cx, cy = bx, by
							for ox = -1, 1 do
								for oy = -1, 1 do
									local votes = Votes(bx + ox, by + oy)
									if votes > best then best, cx, cy = votes, bx + ox, by + oy end
								end
							end
							discs[#discs + 1] = { cx, cy }
							explained = explained + best
							local rest = {}
							for _, o in ipairs(open) do
								if math.abs(((cx - o[1]) ^ 2 + (cy - o[2]) ^ 2) ^ 0.5 - r) > ARC then rest[#rest + 1] = o end
							end
							open = rest
						end
						return discs, explained
					end
					local fits, top = {}, 0
					for _, r in ipairs({ hearRadius, hearRadius - 1.5, hearRadius + 1.5, hearRadius - 3, hearRadius + 3 }) do
						local discs, explained = Fit(r)
						fits[#fits + 1] = { discs = discs, explained = explained }
						top = math.max(top, explained)
					end
					local pick
					for _, fit in ipairs(fits) do
						if #fit.discs > 0 and fit.explained >= ENOUGH * top and (not pick or #fit.discs < #pick.discs
							or (#fit.discs == #pick.discs and fit.explained > pick.explained)) then
							pick = fit
						end
					end
					if pick and not (single and #pick.discs < 2) then
						for _, disc in ipairs(pick.discs) do found[#found + 1] = { disc[1], disc[2], fitted = true, area = area } end
					else
						-- (Nothing fitted, or one disc where the edges had one: those.)
						found[#found + 1] = single or { mx, my, area = area }
					end
				end
				-- (Gray where most of its patch was heard gray: indoors from you or
				-- outdoors, as the game's own dot.)
				local grayCells = 0
				for _, k in ipairs(patch) do
					if grays[k] then grayCells = grayCells + 1 end
				end
				for i = first, #found do found[i].gray = grayCells * 2 > #patch end
			end
			return found
		end)()
		local parts = {}
		for _, spot in ipairs(spots) do
			parts[#parts + 1] = ("%.1f, %.1f (%s, %.0f units sq)"):format(spot[1], spot[2],
				spot.fitted and "fitted" or spot.whole and "edges" or "middle", spot.area)
		end
		lastLocate = ("%s: from %.1f, %.1f (reach %.0f, %d probes): %s; heard %.1f around a dot"):format(name, x, y,
			reach, probes, #parts > 0 and table.concat(parts, " / ") or "nothing", hearRadius)
		return spots
	end)
end

local function Near(node, before)
	if before.name ~= node.name then return false end
	if node.n and before.n then
		return (node.n - before.n) ^ 2 + (node.w - before.w) ^ 2 <= MATCH_YARDS ^ 2
	end
	return (node.x - before.x) ^ 2 + (node.y - before.y) ^ 2 <= MATCH_UNITS ^ 2
end

-- The node pinged or marked lately that this one is (pinged's: the nearest
-- not claimed yet this sweep, so two veins side by side don't both take one
-- mark), or true for one only in the sweep before, or nil for a new one.
local function SeenBefore(node, now, claimed)
	local best, bestD
	for i = #pinged, 1, -1 do
		local record = pinged[i]
		if now - (record.seenAt or record.at) > PING_MEMORY then
			table.remove(pinged, i)
		elseif not (claimed and claimed[record]) and Near(node, record) then
			local d = (node.x - record.x) ^ 2 + (node.y - record.y) ^ 2
			if not bestD or d < bestD then best, bestD = record, d end
		end
	end
	if best then
		if claimed then claimed[best] = true end
		return best
	end
	for _, before in ipairs(nodes) do
		if Near(node, before) then return true end
	end
	return nil
end

-- Where a node is on the minimap now: from its place in the world, where you
-- are and the minimap's turn (PingNodes' sums the other way round), else where
-- it was seen.
local function ToMinimap(node, yards, facing, n, w)
	if node.n and yards and n then
		local cos, sin = math.cos(facing), math.sin(facing)
		local dn, dw = node.n - n, node.w - w
		return (sin * dn - cos * dw) / yards, (cos * dn + sin * dw) / yards
	end
	local scale = (node.yards and yards) and node.yards / yards or 1
	return node.x * scale, node.y * scale
end

-- Mark where it is's own mark ("mark"): a ring on the minimap, tinted by
-- kind, pulsing for MARK_TIME and then fading. It's ours (no sound, nobody
-- else sees it), and kept on the node each frame from its place in the world
-- as you walk and turn (where that's known: else where it was seen).
-- Node icons (minimapNodeIcons): the kinds ticked there get their icon on
-- the node itself, kept there for as long as the sweep still finds it.
local MarkNode, IconNode, IconWanted
local lastIcon -- (the last icon put on a node, for /cine debug tracking)
local lastSweepAt = -math.huge -- (the last sweep that heard anything: PingNodes)
do
	local RING = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\NodeRing" -- (Media/make_node_ring.py)
	local DISC = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\HelpDisc" -- (a round, soft-edged disc)
	local TINT = { herb = { 0.45, 0.95, 0.3 }, ore = { 1, 0.55, 0.25 }, treasure = { 1, 0.82, 0.1 } }
	local MARK_TIME, FADE, PULSE = 5, 1.2, 0.9 -- seconds: shown, its fade at the end, one pulse
	local SIZE, GROW = 13, 16 -- the ring's size and how much a pulse grows past it (minimap units)
	local ICON = 15 -- a node icon's disc (minimap units; the picture is most of it)
	local GONE = 4 -- seconds of sweeps not finding a node before its icon goes (gathered, or gone)
	local marks, icons, pool, driver = {}, {}, {}, nil

	function IconWanted(kind)
		local list = ns.db and ns.db.minimapNodeIcons
		return type(list) == "string" and kind ~= nil and (list .. ","):find(kind .. ",", 1, true) ~= nil
	end

	local function Place(pin, yards, facing, n, w)
		local x, y = ToMinimap(pin.node, yards, facing, n, w)
		local frame = pin.frame
		local edge = (Minimap:GetWidth() or 0) / 2 - 4
		if x * x + y * y > edge * edge then
			frame:Hide()
			return
		end
		frame:ClearAllPoints()
		frame:SetPoint("CENTER", Minimap, "CENTER", x, y)
		frame:Show()
	end

	-- (An icon grayed, as the game's own dot, while its node is on the other side
	-- of indoors and outdoors from you: PingNodes' close looks tell, GrayLine.)
	local GRAY = { 0.6, 0.6, 0.6 }
	local function Shade(pin)
		local gray = pin.node.gray == true
		if pin.gray == gray then return end
		pin.gray = gray
		local frame, tint = pin.frame, gray and GRAY or pin.tint
		frame.icon:SetDesaturated(gray)
		frame.icon:SetVertexColor(gray and 0.75 or 1, gray and 0.75 or 1, gray and 0.75 or 1, 1)
		frame.edge:SetVertexColor(tint[1], tint[2], tint[3], 1)
	end

	local function Free(list, i)
		local frame = list[i].frame
		frame:Hide()
		pool[#pool + 1] = frame
		table.remove(list, i)
	end

	local function Update()
		local now = GetTime()
		local yards, facing = View()
		local n, w = Here()
		for i = #marks, 1, -1 do
			local mark = marks[i]
			local age = now - mark.at
			if age >= MARK_TIME or not (ns.db and ns.db.minimapNodeMark == "mark") then
				Free(marks, i)
			else
				local fade = age > MARK_TIME - FADE and (MARK_TIME - age) / FADE or 1
				local frame = mark.frame
				frame.ring:SetAlpha(fade)
				for k, pulse in ipairs(frame.pulses) do
					local p = (age / PULSE + (k - 1) / #frame.pulses) % 1
					pulse:SetSize(SIZE + p * GROW, SIZE + p * GROW)
					pulse:SetAlpha(fade * (1 - p) * 0.9)
				end
				Place(mark, yards, facing, n, w)
			end
		end
		for i = #icons, 1, -1 do
			local pin = icons[i]
			-- (Gone once sweeps have gone on without it: with none running, the
			-- minimap shown, it stays.)
			if not IconWanted(pin.kind) or not (ns.db and ns.db.minimapRevealNodes)
				or lastSweepAt - (pin.node.seenAt or pin.at) > GONE then
				pin.node.icon = nil
				Free(icons, i)
			else
				Shade(pin)
				Place(pin, yards, facing, n, w)
			end
		end
		if #marks == 0 and #icons == 0 then driver:Hide() end
	end

	-- (One frame for either: a ring with its pulses, or an icon on a dark disc
	-- edged with the kind's tint; the parts the other uses hidden.)
	local function NewFrame(icon)
		local frame = table.remove(pool)
		if not frame then
			frame = CreateFrame("Frame", nil, Minimap)
			frame:SetSize(SIZE + GROW, SIZE + GROW)
			frame:SetFrameLevel(Minimap:GetFrameLevel() + 6) -- (over the dots and blips)
			frame.ring = frame:CreateTexture(nil, "OVERLAY")
			frame.ring:SetTexture(RING)
			frame.ring:SetSize(SIZE, SIZE)
			frame.ring:SetPoint("CENTER")
			frame.pulses = {}
			for k = 1, 2 do
				local pulse = frame:CreateTexture(nil, "OVERLAY")
				pulse:SetTexture(RING)
				pulse:SetPoint("CENTER")
				frame.pulses[k] = pulse
			end
			frame.disc = frame:CreateTexture(nil, "OVERLAY", nil, 1)
			frame.disc:SetTexture(DISC)
			frame.disc:SetVertexColor(0, 0, 0, 0.85)
			frame.disc:SetSize(ICON, ICON)
			frame.disc:SetPoint("CENTER")
			-- (Square, inside the round edge: masked round with the disc it came out
			-- in orange and black bands, tested on Forever.)
			frame.icon = frame:CreateTexture(nil, "OVERLAY", nil, 2)
			frame.icon:SetSize(ICON * 0.72, ICON * 0.72)
			frame.icon:SetPoint("CENTER")
			frame.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			frame.edge = frame:CreateTexture(nil, "OVERLAY", nil, 3)
			frame.edge:SetTexture(RING)
			frame.edge:SetSize(ICON + 2, ICON + 2)
			frame.edge:SetPoint("CENTER")
		end
		frame.ring:SetShown(not icon)
		for _, pulse in ipairs(frame.pulses) do pulse:SetShown(not icon) end
		frame.disc:SetShown(icon)
		frame.icon:SetShown(icon)
		frame.edge:SetShown(icon)
		-- (An icon over a ring, where both are on one node.)
		frame:SetFrameLevel(Minimap:GetFrameLevel() + (icon and 7 or 6))
		frame:SetAlpha(1)
		return frame
	end

	local function Start()
		if not driver then
			driver = CreateFrame("Frame")
			ns.SetOnUpdate(driver, Update)
		end
		driver:Show()
		Update()
	end

	function MarkNode(node)
		local frame = NewFrame(false)
		local tint = TINT[ns.NodeKind(node.name)] or TINT.treasure
		frame.ring:SetVertexColor(tint[1], tint[2], tint[3], 1)
		for _, pulse in ipairs(frame.pulses) do pulse:SetVertexColor(tint[1], tint[2], tint[3], 1) end
		marks[#marks + 1] = { frame = frame, node = node, at = GetTime() }
		node.markedUntil = GetTime() + MARK_TIME -- (PingNodes keeps it on its dot till then)
		Start()
	end

	-- (node.icon: it has one, so PingNodes keeps the node and its place.)
	function IconNode(node)
		if node.icon then return end
		local kind = ns.NodeKind(node.name)
		local frame = NewFrame(true)
		local tint = TINT[kind] or TINT.treasure
		local icon = NodeIcon(node.name, kind)
		frame.icon:SetTexture(icon)
		lastIcon = { name = node.name, kind = kind, icon = icon, gray = node.gray }
		node.icon = true
		local pin = { frame = frame, node = node, kind = kind, tint = tint, at = GetTime() }
		Shade(pin)
		icons[#icons + 1] = pin
		Start()
	end
end

-- Where the dots of a patch the sweep heard really are (Locate, over the
-- whole of it): the sweep's points are STEP apart, so its middle can be most
-- of a step off a dot, or the gap between two. nil when it hears nothing.
local lastAnchor -- (for /cine debug tracking)
local function CloseLook(name, x, y, far)
	if ns.profiling then ns.ProfileCount("minimap close looks") end
	local spots = Locate(name, x, y, math.min(48, far + hearRadius + LOOK))
	return type(spots) == "table" and #spots > 0 and spots or nil
end

local ICON_LOOK = 6 -- seconds between close looks at a node with an icon on it
local function PingNodes(found)
	local db, now, claimed, at = ns.db, {}, {}, GetTime()
	lastSweepAt = at
	local style = db.minimapNodeMark
	local marking = style == "mark" or (style == "ping" and Minimap.PingLocation)
	local yards, facing = View()
	local n, w = Here()
	local function InWorld(record)
		record.yards = yards
		if yards and n then
			-- (Turned back from the minimap's turn into yards east and north.)
			local cos, sin = math.cos(facing), math.sin(facing)
			local sx, sy = record.x * yards, record.y * yards
			record.n, record.w = n + sx * sin + sy * cos, w - (sx * cos - sy * sin)
		end
	end
	-- (x, y: where the pretend mouse heard it; the node: where it's drawn.)
	local function Node(name, x, y)
		local node = { name = name, x = x, y = y }
		InWorld(node)
		return node
	end
	-- (Its dot looked at again near there: a mark still showing, put back on it
	-- each sweep, not left to drift (the yards per minimap unit aren't exact);
	-- an icon now and then; a node to get an icon now.)
	local function LookNear(node, far, iconWanted)
		for _, record in ipairs(pinged) do
			if record.name == node.name and (node.x - record.x) ^ 2 + (node.y - record.y) ^ 2 <= (far + MATCH_UNITS) ^ 2
				and ((record.markedUntil or 0) > at or (record.icon and at - (record.lookedAt or 0) > ICON_LOOK)
				or (iconWanted and not record.icon)) then
				return true
			end
		end
	end
	for name, entry in pairs(found or {}) do
		local kind = ns.NodeKind(name)
		if NODE_KINDS[kind] and db.minimapRevealNodes and entry.list then
			local iconWanted = IconWanted(kind)
			local tracking = marking or iconWanted
			for _, group in ipairs(Groups(entry.list, STEP)) do
				local coarse = Node(name, group[1], group[2])
				-- (A close look only where something's new, or a mark or icon's to
				-- be kept on its dot; else the sweep's middle does, to know it again.)
				local spots, looked = { group }, false
				-- (Heard over more than one dot's worth: likely two veins, one maybe new.)
				if tracking and (not SeenBefore(coarse, at) or LookNear(coarse, group[3], iconWanted) or group[3] > STEP) then
					local close = CloseLook(name, group[1], group[2], group[3])
					if close then spots, looked = close, true end
				end
				for _, spot in ipairs(spots) do
					local node = Node(name, spot[1], spot[2])
					node.gray = looked and spot.gray or nil
					local before = SeenBefore(node, at, claimed)
					if type(before) == "table" then
						-- (One pinged, marked or with an icon: still there, and its place
						-- from now on; one with an icon only from a close look, the
						-- sweep's middle being up to a step off.)
						before.seenAt = at
						if looked or not before.icon then
							if looked and (before.markedUntil or 0) > at then
								local px, py = ToMinimap(before, yards, facing, n, w)
								lastAnchor = ("%s: mark was at %.1f, %.1f, dot at %.1f, %.1f (%.1f off)"):format(name,
									px, py, node.x, node.y, ((px - node.x) ^ 2 + (py - node.y) ^ 2) ^ 0.5)
							end
							before.x, before.y = node.x, node.y
							InWorld(before)
							if looked then before.lookedAt, before.gray = at, node.gray end
						end
						if iconWanted and looked then IconNode(before) end
					-- (A new one only from a close look: the sweep's middle of two
					-- veins close together is the gap between them, where a mark or
					-- icon sat, tested; no close look, it waits for the next sweep.)
					elseif tracking and not before and looked then
						if style == "mark" then
							MarkNode(node)
						elseif style == "ping" and Minimap.PingLocation then
							ns.nodePingAt = at -- (not a ping of yours for Pings, Minimap page)
							pcall(Minimap.PingLocation, Minimap, node.x, node.y)
						end
						node.at, node.seenAt = at, at
						if looked then node.lookedAt = at end
						if iconWanted then IconNode(node) end
						pinged[#pinged + 1] = node
						claimed[node] = true
					end
					now[#now + 1] = node
				end
			end
		end
	end
	nodes = now
end

-- Quest cam (QuestCam.lua): whether a quest giver's mark (or a quest of yours
-- to hand in) is on the minimap within yards of you, not counting one named
-- skip; nil when it can't tell (retail, in combat, the mouse on the minimap,
-- no scale). Only the points that near the middle are tried, close together:
-- a mark heard there is near enough (one just beyond, heard at its edge, keeps
-- the old wait, nothing worse).
local NEAR_STEP = 3 -- minimap units between points
-- (target: a quest giver you've targeted is still one. Kept as before the
-- target kind, 2026-12-05.)
local GIVER_KINDS = { other = true, turnin = true, target = true }
function ns.QuestGiverNear(yards, skip)
	local perUnit = View()
	if not perUnit then return nil end
	local found = ns.SweepMinimap(NEAR_STEP, true, function(name)
		return name ~= skip and GIVER_KINDS[ns.NodeKind(name)] == true
	end, nil, yards / perUnit)
	if not found then return nil end
	for name in pairs(found) do
		if name ~= skip and GIVER_KINDS[ns.NodeKind(name)] then return true end
	end
	return false
end

-- The sweep's grid: points as far apart as can't miss a dot (each is
-- heard hearRadius around it: no spot further than step / sqrt 2 from a
-- point), 2 to spare; 12 to 20 units.
local function SweepStep()
	return math.max(12, math.min(20, math.floor((hearRadius - 2) * math.sqrt(2))))
end

-- The Reveal sweep, run as sweepJob (OnMinimap's turns wait across frames
-- in it): the grid, what's on it, then PingNodes' marks and close looks.
local function Sweep()
	local now = GetTime()
	STEP = SweepStep()
	-- (The ping needs every point that hears a node: no stopping at the first.)
	local marking = ns.db.minimapRevealNodes and ((ns.db.minimapNodeMark or "off") ~= "off"
		or (ns.db.minimapNodeIcons or "") ~= "")
	local found, probes, grown = ns.SweepMinimap(STEP, true, not marking and Wanted or nil)
	if ns.profiling then ns.ProfileCount("minimap sweeps") end
	last.at, last.why, last.grown, last.names = now, nil, grown, nil
	if not found then
		last.why = probes
		return
	end
	-- (A whole sweep hearing nothing, not even your arrow in the middle, counts as
	-- a try of the answer check too: the minimap may be faded the whole time.)
	if next(found) then
		answer.state = "yes"
	elseif not answer.state then
		ns.CountNoAnswer()
	end
	local names, wantedNames = {}, {}
	areaShown = false
	for name, entry in pairs(found) do
		local wanted = Wanted(name, entry)
		local kind = ns.NodeKind(name)
		if kind == "objective" and not OnlyAtRim(entry) then areaShown = true end
		names[#names + 1] = ("%s (%s%s%s)"):format(name, kind,
			QUEST_KINDS[kind] and OnlyAtRim(entry) and ", at the rim" or "", wanted and ", reveals" or "")
		if wanted then
			-- (A hold starting: the frames' pass at once, Core.lua.)
			if GetTime() - seenAt >= HOLD then ns.framesWake = "minimap sweep found" end
			seenAt = GetTime()
			wantedNames[#wantedNames + 1] = name
		end
	end
	if #wantedNames > 0 then
		table.sort(wantedNames)
		revealedBy, cursor.revealKind = table.concat(wantedNames, ", "), "map"
	end
	last.names, last.probes, last.step = table.concat(names, ", "), probes, STEP
	PingNodes(found)
end

-- One frame of the job; done or failed, it's dropped (a turn left half way
-- is put back: the minimap where it was, the cursor off).
local function RunSweep()
	if not sweepJob then return end
	framePoints = 0
	local ok, err = coroutine.resume(sweepJob)
	if coroutine.status(sweepJob) == "dead" then
		sweepJob = nil
		if cursor.s then cursor.End() end
		if session then
			Leave(session)
			session = nil
		end
		if not ok then
			if type(err) == "table" and err.stopped then
				last.why = err.stopped
			else
				last.why = "error: " .. tostring(err)
				ns.Log("nodes", "the minimap sweep failed: " .. tostring(err))
			end
		end
	end
end
RunSweep = ns.Profiled("Minimap sweep", RunSweep)
local sweepDriver = CreateFrame("Frame")
sweepDriver:Hide()
ns.SetOnUpdate(sweepDriver, function(self)
	RunSweep()
	if not sweepJob then self:Hide() end
end)

-- The cursor sweep (cursor, declared at the top). From game 70862 on the
-- game answers only for where the real mouse is, so the minimap goes to the
-- mouse: faded (alpha 0), it's moved each frame so the point to hear sits
-- under your pointer, and on the next frame the game says what's there. One
-- point a frame: the grid is about a second, and it stops at the first herb,
-- vein or chest. (Moving the minimap under the pointer is NodeSight's and
-- Lueur's idea; this code is ours.) Meanwhile the minimap and what's on it
-- take no clicks (a click would land on it instead of the world), its
-- tooltip is hidden, and it stops as soon as a fight starts, you turn the
-- camera with the mouse, the mouse goes onto a window, or the minimap starts
-- to come up. Then it's put back where it was.
-- (/cine debug offers on 2026-11-07 moved it under the mouse and heard
-- nothing, with the soft cursor on: here it stays off, and the game hears it,
-- tested 2026-11-10 with /cine debug cursorsweep test.)
-- A node found keeps the minimap up while you're within its view of that spot
-- (its place in the world: a minimap that's up can't be swept), at most FOR.
cursor.EVERY = 4    -- seconds between two cursor sweeps
cursor.seenKept, cursor.mutedKept, cursor.mutedPool = {}, {}, {} -- (cursor.Begin's, kept between sweeps)
cursor.MISS = 1.5   -- minimap units: a point the pointer missed by more is tried again
cursor.TRIES = 3
-- The game's icon scale while it runs: 0, nothing of them shows under the
-- pointer, and they're heard just the same (tested 2026-11-10: 0, 0.05 and 1
-- hear the same; at 1 the dots fly about around the pointer, seen).
cursor.ICONS = 0
-- Minimap units between grid points: a dot answers about 12 units around it
-- (measured: 24 across, both ways, on a 198-wide minimap), so 16 can't miss one.
cursor.STEP = 16
cursor.FOR = 120    -- seconds a node keeps the minimap up at most
cursor.DEPTH = 4    -- generations of the minimap's children whose mouse is turned off
cursor.LOOTED = 12  -- yards: looting this near a node's spot drops it
cursor.SETTLE = 5   -- seconds after a login or /reload before the first one (10 was a guess; 5 on trial 2026-11-10)
cursor.KEEP = 0.85  -- of the minimap's view radius: a node further than this from you lets it go
cursor.HEARD = 16   -- minimap units around a dot that hear it (12 measured, and some)
-- Frames between two looks at the world: the minimap back off the pointer
-- for a frame, and the sweep stops if the mouse is on someone or something
-- then (under the minimap the game can't see them: one that came under the
-- pointer mid-sweep had its cursor flick to the arrow and back, seen
-- 2026-11-10). At most this many frames of that before it stops.
cursor.PEEK = 6
-- ms of muting the minimap's children a frame as a sweep begins (the rest
-- next frame): all at once it was 4.3-4.7 ms, recording qd592 2026-12-04.
cursor.BEGIN_MS = 1.5

function cursor.Can()
	return Minimap.AdjustPointsOffset ~= nil and Minimap.SetIconScale ~= nil and GetCursorPosition ~= nil
end

-- Whether this client needs (and has) the cursor sweep: the Minimap page's
-- Nearby ore, herbs and treasure box then sets minimapNodesByCursor.
function ns.CanCursorSweepMinimap()
	return HasSweepApi() and answer.state == "no" and cursor.Can()
end

function cursor.On()
	local db = ns.db
	return db ~= nil and ns.PageOn("handleMinimap") and db.minimapNodesByCursor == true -- (Audit 2026-11-25)
		and ns.CanCursorSweepMinimap()
end

local MouseFocus = ns.MouseFocus

local function InMinimap(frame)
	for _ = 1, 20 do
		if frame == nil then return false end
		if frame == Minimap then return true end
		local ok, parent = pcall(frame.GetParent, frame)
		if not ok then return false end
		frame = parent
	end
	return false
end

-- Whether the mouse is on a unit or a thing in the world (a chest, a herb:
-- the game's world tooltip), as a reason, or nil.
-- (Only units whose cursor isn't the arrow: anything you can attack, or an
-- NPC. You, your pet and other players keep the arrow, and in CineMode the
-- pointer often rests on you: counting every unit kept the sweep waiting for
-- good, seen in the log 2026-11-10.)
-- (And only while the game's unit tooltip is up for it: "mouseover" alone
-- said an enemy for 25 s on end with the pointer over open ground, the log
-- 2026-11-10, and the sweep never ran.)
local function CursorUnit()
	if not ns.Flag(UnitExists("mouseover")) then return nil end
	local shown = GameTooltip and ns.Flag(GameTooltip:IsShown())
	local ok, _, tipUnit = false, nil, nil
	if shown then ok, _, tipUnit = pcall(GameTooltip.GetUnit, GameTooltip) end
	if not (ok and tipUnit ~= nil) then return nil end
	if ns.Flag(UnitIsUnit("mouseover", "player")) then return nil end
	local name = UnitName("mouseover")
	name = (name ~= nil and not Secret(name)) and (" (" .. name .. ")") or ""
	if ns.Flag(UnitCanAttack("player", "mouseover")) then return "an enemy" .. name end
	if ns.Flag(UnitPlayerControlled("mouseover")) then return nil end
	return "an NPC" .. name
end

function cursor.OnWorldThing()
	local unit = CursorUnit()
	if unit then return "your mouse is on " .. unit end
	local owner = GameTooltip and ns.Flag(GameTooltip:IsShown()) and GameTooltip:GetOwner()
	if owner ~= nil and (owner == UIParent or owner == WorldFrame) then
		-- (A unit's tooltip: decided above. Else a chest, herb or the like.)
		local ok, _, tipUnit = pcall(GameTooltip.GetUnit, GameTooltip)
		if ok and tipUnit ~= nil then return nil end
		return "your mouse is on something in the world"
	end
end
ns.CursorOnWorldThing = cursor.OnWorldThing -- (dev: Dev/MinimapCopy.lua waits on it)

-- Whether your mouse is where the minimap is, or would be: parked off the screen, the spot it left
-- (ns.IsEntryHovered, which says no while the sweep has it under the pointer, so that's set aside).
function cursor.MouseOnSpot()
	if ns.Flag(Minimap:IsMouseOver()) then return true end
	local entry = MinimapEntry()
	if not (entry and entry.parkedFullSize) then return false end
	local before = ns.minimapUnderTest
	ns.minimapUnderTest = false
	local hovered = ns.IsEntryHovered(entry)
	ns.minimapUnderTest = before
	return hovered and true or false
end

-- Why the cursor sweep can't run (or go on, started) now, or nil.
function cursor.NotReady(started, test)
	-- (In fights with In combat too ticked, or /cine debug cursorsweep combat
	-- for this session; never with the minimap itself protected. Tested
	-- 2026-11-10: sweeps in fights, nothing blocked.)
	-- (Its Show in row says where and whether in fights: In combat its fights,
	-- the rest out of them. Asked before a sweep starts, or in a fight.)
	local fighting = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
	local here
	if fighting or not started then
		local ok, on = pcall(ns.RowOnNow, cursor.ROW, nil, true)
		here = ok and on and true or false
	end
	if fighting and not ((cursor.combat or here) and not (Minimap.IsProtected and Minimap:IsProtected())) then
		return "in combat"
	end
	if not ns.Flag(Minimap:IsVisible()) then return "the minimap is hidden" end
	-- (Nothing to find without ore, herb or treasure tracking on, and not in
	-- the places ticked under its Except in, Minimap page. Only before a
	-- sweep starts: one going on finishes. Nor for /cine debug cursorsweep
	-- test, which hears every name anywhere: it was refused in Darnassus,
	-- 2026-11-11.)
	if not started and not test and not cursor.diag then
		if ns.IsGatheringTrackingOn and not ns.IsGatheringTrackingOn() then
			return "no ore, herb or treasure tracking is on"
		end
		if not here then return "not here (its Show in row, Minimap page)" end
	end
	if Minimap:GetEffectiveAlpha() > 0.01 then return "the minimap is up" end
	-- (Not in the first seconds after a login or /reload: the game is still
	-- laying the minimap out and puts its icons' size back, and they flashed
	-- around the pointer, seen 2026-11-10. Nor before our fade has it.)
	if GetTime() < (cursor.loadedAt or 0) + cursor.SETTLE then return "the game is still loading in" end
	local entry = MinimapEntry()
	if not entry or (entry.alpha or 1) > 0 then return "Cinematic hasn't faded the minimap" end
	-- (Parked full size off the screen is fine: the sweep moves it under the pointer from there. Refused, the
	-- sweep never ran on WoW Forever, which parks at every fade since v2.1.61, B96.)
	if entry.shrunk then return "the minimap is shrunk" end
	if (IsMouselooking and IsMouselooking())
		or (IsMouseButtonDown and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton"))) then
		return "you're turning the camera"
	end
	if not started and cursor.MouseOnSpot() then return "your mouse is over the minimap" end
	-- (The minimap under the pointer takes it off the world: a unit's or a
	-- chest's cursor (sword, hand, gear) would flick to the arrow and back
	-- all through the sweep, seen 2026-11-10. Not while the mouse is on one.)
	if not started then
		local why = cursor.OnWorldThing()
		if why then return why end
	end
	local focus = MouseFocus()
	if focus and focus ~= WorldFrame and not InMinimap(focus) then
		-- (Which one, for the log: a gamepad test stopped here with no way to
		-- tell what the pointer had come onto, 2026-11-11.)
		return "your mouse is on a window (" .. ns.FrameName(focus) .. ")"
	end
end

-- The Tracking menu's Track Quest POIs, off while the sweep has the map: a quest area's edge ignores
-- alpha and drew an arc at the pointer (dotsweep run q5565). Off, the game drops the area (run q2ad2).
-- Its place in the list is kept and checked: each look at an entry is a table.
function cursor.QuestTracking()
	local want = Enum and Enum.MinimapTrackingFilter and Enum.MinimapTrackingFilter.QuestPOIs
	if not (want and C_Minimap and C_Minimap.SetTracking and C_Minimap.GetTrackingFilter and C_Minimap.GetNumTrackingTypes) then
		return nil
	end
	local function Is(i)
		local ok, filter = pcall(C_Minimap.GetTrackingFilter, i)
		return ok and type(filter) == "table" and filter.filterID == want
	end
	local index = cursor.questIndex
	if not (index and Is(index)) then
		index = nil
		for i = 1, tonumber(C_Minimap.GetNumTrackingTypes()) or 0 do
			if Is(i) then index = i break end
		end
		cursor.questIndex = index
	end
	if not index then return nil end
	local ok, info = pcall(C_Minimap.GetTrackingInfo, index)
	return index, ok and type(info) == "table" and info.active == true
end

-- Back on, if the sweep turned it off. Read back: still off, tried again shortly. That it's owed is
-- saved for the character too (chardb.trackQuestOwed) until it reads on again, and past a logout:
-- whether the game keeps what's set then isn't known, so the next login looks.
function cursor.QuestTrackingBack()
	if not cursor.questOwed or cursor.s then return end
	local index, on = cursor.QuestTracking()
	if index and not on then
		pcall(C_Minimap.SetTracking, index, true)
		index, on = cursor.QuestTracking()
		if index and not on then return C_Timer.After(2, cursor.QuestTrackingBack) end
	end
	-- (No entry to read: still owed, the next login tries.)
	if index and ns.chardb and cursor.endedBy ~= "logging out" then ns.chardb.trackQuestOwed = nil end
	cursor.questOwed = nil
	cursor.areaQuietTill = GetTime() + 0.5 -- (the game's area answer back before it's asked: questLook.Due)
end

-- WoW Forever's tracking menu leaves Track Quest POIs out and keeps it on (Camelot's
-- MinimapConstants: always on), so one found off can't be ticked back by hand. Once per
-- character it's turned back on: an older search of ours could leave it off. Not for a game
-- set to list every tracking option (its menu has the box: off may be your choice).
function cursor.QuestRepair()
	local char = ns.chardb
	if not (ns.isForever and char) or char.questPOIsRepaired then return end
	if GetCVar("minimapTrackingShowAll") ~= "1" then
		if cursor.s then return C_Timer.After(2, cursor.QuestRepair) end -- (off for this search)
		local index, on = cursor.QuestTracking()
		if not index then return end -- (the list not there yet: the next loading screen looks)
		if not on then
			pcall(C_Minimap.SetTracking, index, true)
			if not select(2, cursor.QuestTracking()) then return end
			ns.Log("nodes", "Track Quest POIs was off: turned back on, once for this character")
		end
	end
	char.questPOIsRepaired = true
end

-- The Minimap page's Your game options box (Options.lua, ns.QuestPOIFrame): the game's own
-- setting and the name it gives it. Off only for a search's moment counts as on. nil: not here.
function ns.QuestPOIs()
	if not ns.isForever then return nil end
	local index, on = cursor.QuestTracking()
	if not index then return nil end
	local ok, info = pcall(C_Minimap.GetTrackingInfo, index)
	return on or cursor.questOwed == true, ok and type(info) == "table" and info.name or nil
end

-- ...and set from that box: your choice, so a search owes nothing and the once-only repair is done.
function ns.SetQuestPOIs(want)
	local index = ns.isForever and cursor.QuestTracking()
	if not index then return false end
	local char = ns.chardb
	if char then char.questPOIsRepaired = true end
	-- (A search has it off right now: on is given back as it ends.)
	cursor.questOwed = cursor.s and want or nil
	if char then char.trackQuestOwed = cursor.questOwed end
	if cursor.s then return true end
	pcall(C_Minimap.SetTracking, index, want)
	local _, on = cursor.QuestTracking()
	return on == want
end

-- The minimap ready to go under the mouse: where it is, its mouse off (and
-- its children's), the game's icons at ICONS.
function cursor.Begin()
	local s = { points = {}, muted = {}, ox = 0, oy = 0, frames = 0, again = 0, heard = 0 }
	for i = 1, ns.NumPoints(Minimap) do s.points[i] = { Minimap:GetPoint(i) } end
	s.left, s.bottom = Minimap:GetLeft(), Minimap:GetBottom()
	s.scale, s.width = Minimap:GetEffectiveScale(), Minimap:GetWidth()
	if not (s.left and s.bottom and s.scale and s.width and s.width > 0 and #s.points > 0) then
		return nil, "the minimap has no place"
	end
	-- (Kept between sweeps, the seen set and the muted entries: each sweep's
	-- were new, ~880 children with Questie's pins, half our garbage with Find
	-- Minerals on, druid run qa815 2026-12-04; Tools/offline/sweepbegin.lua.)
	s.seen = wipe(cursor.seenKept)
	s.muted = wipe(cursor.mutedKept)
	-- (Put back by End from here on, even if it's cut off while muting: the
	-- muting is spread over frames below.)
	s.underTestBefore = ns.minimapUnderTest
	cursor.s = s
	-- (In fights too: left on there, the arc showed, 2026-12-19.)
	-- (ns.devKeepQuestTrackingTill: dotsweep's control shots.)
	if not (ns.devKeepQuestTrackingTill and GetTime() < ns.devKeepQuestTrackingTill) then
		local index, on = cursor.QuestTracking()
		if index and on and pcall(C_Minimap.SetTracking, index, false) then
			cursor.questOwed = true
			if ns.chardb then ns.chardb.trackQuestOwed = true end
		end
	end
	-- (In the sweep's own job, the muting goes on next frame once a frame's
	-- share (BEGIN_MS) is used: all at once it was 4.3-4.7 ms every sweep,
	-- with the known spots a 5.5-7.1 ms frame each 4 s, recording qd592
	-- 2026-12-04. Only while beginning: s.Mute later (pins added meanwhile)
	-- runs between a point's move and its read, never waits there.)
	local job = sweepJob and coroutine.running() == sweepJob
	local shareAt = job and debugprofilestop()
	local function Mute(frame, depth)
		if Secret(frame) or not ns.Reachable(frame) then return end
		if s.seen[frame] then return end
		s.seen[frame] = true
		if shareAt and s.beginning and debugprofilestop() - shareAt > cursor.BEGIN_MS then
			s.beginFrames = (s.beginFrames or 1) + 1
			coroutine.yield()
			if cursor.s ~= s then error({ stopped = cursor.endedBy or "the minimap came up" }) end
			shareAt = debugprofilestop()
		end
		-- (A protected frame can't be changed in a fight: left as it is.)
		local locked = InCombatLockdown() and frame.IsProtected and frame:IsProtected()
		if locked then s.skipped = (s.skipped or 0) + 1 end
		if not locked and frame.IsMouseClickEnabled and frame.SetMouseClickEnabled and frame.IsMouseMotionEnabled then
			local click, motion = frame:IsMouseClickEnabled(), frame:IsMouseMotionEnabled()
			if not (Secret(click) or Secret(motion)) then
				-- (The minimap keeps its own motion: its tooltip needs the mouse on it.)
				motion = motion and frame ~= Minimap
				local n = #s.muted + 1
				local entry = cursor.mutedPool[n] or {}
				cursor.mutedPool[n] = entry
				entry[1], entry[2], entry[3] = frame, click, motion
				s.muted[n] = entry
				if click then pcall(frame.SetMouseClickEnabled, frame, false) end
				if motion then pcall(frame.SetMouseMotionEnabled, frame, false) end
			end
		end
		-- (A child with none of its own makes no table: most pins.)
		if depth < cursor.DEPTH and frame:GetNumChildren() > 0 then
			for _, child in ipairs({ frame:GetChildren() }) do Mute(child, depth + 1) end
		end
	end
	s.beginning = true
	Mute(Minimap, 0)
	s.beginning = nil
	s.Mute, s.children = Mute, Minimap:GetNumChildren()
	if ns.profiling then
		local looked = 0
		for _ in pairs(s.seen) do looked = looked + 1 end
		ns.ProfileCount("minimap sweep: frames looked at", looked)
		ns.ProfileCount("minimap sweep: frames muted", #s.muted)
		ns.ProfileCount("minimap sweep: begin frames", s.beginFrames or 1)
	end
	if Minimap.IsMouseWheelEnabled then
		s.wheel = Minimap:IsMouseWheelEnabled()
		pcall(Minimap.EnableMouseWheel, Minimap, false)
	end
	settingIcons = true
	pcall(Minimap.SetIconScale, Minimap, cursor.iconsFor or cursor.ICONS)
	settingIcons = false
	-- (Frames.lua: the minimap under your mouse isn't you hovering it, which
	-- would bring it up and stop the sweep after a frame, tested.)
	-- (s.underTestBefore and cursor.s: taken before the muting, above.)
	ns.minimapUnderTest = true
	if ns.mmRec then ns.mmRec.Line("SWEEP START (minimap moved under the pointer, hover ignored)") end
	return s
end

-- Put back as it was. (Its anchors only if nothing else set them meanwhile:
-- its first one where ours left it.)
function cursor.End()
	local s = cursor.s
	if not s then return end
	cursor.s = nil
	cursor.quietUntil = GetTime() + 0.3
	-- (Hover ignored a moment longer: the game may still see the mouse on it
	-- for the frame it's put back in.)
	C_Timer.After(0.2, function()
		if not cursor.s then ns.minimapUnderTest = s.underTestBefore end
		if ns.mmRec then ns.mmRec.Line("hover counts again (0.2 s after the sweep)") end
	end)
	if ns.mmRec then
		ns.mmRec.Line(("SWEEP END after %d frames, %d points heard something, %d read again"):format(
			s.frames or 0, s.heard or 0, s.again or 0))
	end
	last.frames, last.again, last.heard = s.frames, s.again, s.heard
	local ok, _, _, _, x, y = pcall(Minimap.GetPoint, Minimap, 1)
	local first = s.points[1]
	if ok and type(x) == "number" and not Secret(x) and math.abs(x - (first[4] or 0) - s.ox) < 0.5
		and math.abs(y - (first[5] or 0) - s.oy) < 0.5 then
		pcall(Minimap.AdjustPointsOffset, Minimap, -s.ox, -s.oy)
	end
	-- (After the map is back off the pointer, so the area isn't drawn there.)
	cursor.QuestTrackingBack()
	for _, muted in ipairs(s.muted) do
		local frame, click, motion = muted[1], muted[2], muted[3]
		if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then
			-- (Muted before a fight began, protected: given back after it.)
			cursor.later = cursor.later or {}
			cursor.later[#cursor.later + 1] = { frame, click, motion } -- (its own: the entry is kept for the next sweep)
		else
			if click then pcall(frame.SetMouseClickEnabled, frame, true) end
			if motion then pcall(frame.SetMouseMotionEnabled, frame, true) end
		end
	end
	if InCombatLockdown() then cursor.fightSweeps = (cursor.fightSweeps or 0) + 1 end
	if s.wheel ~= nil then pcall(Minimap.EnableMouseWheel, Minimap, s.wheel) end
	settingIcons = true
	pcall(Minimap.SetIconScale, Minimap, iconsHidden and (tinyUsed or 0) or iconScale)
	settingIcons = false
end
-- (Frames.lua, as the faded minimap starts to come up: put back at once.)
function ns.EndCursorSweep(alpha)
	if not cursor.s then return end
	cursor.endedBy = type(alpha) == "string" and alpha
		or ("the minimap came up (alpha %.2f)"):format(tonumber(alpha) or -1)
	cursor.End()
end

-- What the game hears at px, py (minimap units from its middle): the minimap
-- moved so that point is where the pointer will be on the next frame (it
-- moves as much again as it just did), and read then. A point the pointer
-- missed is tried again, TRIES times. Only from the sweep's job.
function cursor.Look(px, py)
	for _ = 1, cursor.TRIES do
		local s = cursor.s
		if not (s and sweepJob and coroutine.running() == sweepJob) then error({ stopped = "the minimap came up" }) end
		if s.frames - (s.peeked or 0) >= cursor.PEEK and not cursor.diag and not ns.devSweepNoPeek then
			s.peeked = s.frames
			Minimap:AdjustPointsOffset(-s.ox, -s.oy)
			s.ox, s.oy = 0, 0
			coroutine.yield()
			if cursor.s ~= s then error({ stopped = cursor.endedBy or "the minimap came up" }) end
			local why = cursor.OnWorldThing() or cursor.NotReady(true)
			-- (The minimap back in its place for this frame: your mouse on it
			-- there is you hovering it. The sweep went on and the faded
			-- minimap wouldn't come up till it ended, 2026-11-13.)
			if not why and cursor.MouseOnSpot() then why = "your mouse came onto the minimap" end
			if why then error({ stopped = why }) end
			s.cx, s.cy = GetCursorPosition()
		end
		local cx, cy = GetCursorPosition()
		local ex, ey = 2 * cx - (s.cx or cx), 2 * cy - (s.cy or cy)
		s.cx, s.cy = cx, cy
		local half = s.width / 2
		local ox = ex / s.scale - s.left - half - px
		local oy = ey / s.scale - s.bottom - half - py
		Minimap:AdjustPointsOffset(ox - s.ox, oy - s.oy)
		-- (Each frame: something else may have put the icons' size back.)
		settingIcons = true
		pcall(Minimap.SetIconScale, Minimap, cursor.iconsFor or cursor.ICONS)
		settingIcons = false
		s.ox, s.oy, s.frames = ox, oy, s.frames + 1
		if ns.profiling then ns.ProfileCount("minimap points") end
		coroutine.yield()
		if cursor.s ~= s then error({ stopped = cursor.endedBy or "the minimap came up" }) end
		local why = cursor.NotReady(true)
		local diag = cursor.diag
		-- (/cine debug cursorsweep test: turning the camera is counted, not a stop.)
		if why and not (diag and why == "you're turning the camera") then error({ stopped = why }) end
		-- (Pins put on the minimap since it began (Questie adds its quest icons
		-- any time) take the mouse too: their tooltips flashed by the pointer,
		-- seen 2026-11-10. Muted as they come, and one that got the mouse
		-- anyway is muted then and its tooltip put away.)
		local count = Minimap:GetNumChildren()
		if count ~= s.children then
			s.children = count
			for _, child in ipairs({ Minimap:GetChildren() }) do s.Mute(child, 1) end
		end
		local focus = MouseFocus()
		if focus and focus ~= Minimap and InMinimap(focus) then
			s.seen[focus] = nil
			s.Mute(focus, cursor.DEPTH)
			if GameTooltip and GameTooltip:GetOwner() == focus then GameTooltip:Hide() end
		end
		local nx, ny = GetCursorPosition()
		if diag then
			diag.reads = diag.reads + 1
			if why then diag.camera = diag.camera + 1 end
			if ns.Flag(Minimap:IsMouseOver()) then diag.over = diag.over + 1 end
			local focus = MouseFocus()
			local name = focus == nil and "nothing" or focus == Minimap and "Minimap" or focus == WorldFrame and "WorldFrame"
				or ns.FrameName(focus)
			diag.focus[name] = (diag.focus[name] or 0) + 1
			-- (How far the point landed from the pointer, minimap units.)
			local left, bottom = Minimap:GetLeft(), Minimap:GetBottom()
			if left and bottom then
				local off = math.sqrt((left + half + px - nx / s.scale) ^ 2 + (bottom + half + py - ny / s.scale) ^ 2)
				diag.offSum, diag.offMax = diag.offSum + off, math.max(diag.offMax, off)
			end
			local ok, data = pcall(C_TooltipInfo.GetMinimapMouseover)
			local lines = ok and not Secret(data) and type(data) == "table" and data.lines
			if type(lines) == "table" and not Secret(lines) and #lines > 0 then diag.anyLines = diag.anyLines + 1 end
			if GameTooltip and ns.Flag(GameTooltip:IsShown()) then diag.tooltip = diag.tooltip + 1 end
		end
		if math.abs(nx - ex) <= cursor.MISS * s.scale and math.abs(ny - ey) <= cursor.MISS * s.scale then
			local ok, data = pcall(C_TooltipInfo.GetMinimapMouseover)
			local lines = ok and not Secret(data) and type(data) == "table" and data.lines
			if type(lines) == "table" and not Secret(lines) then
				if #lines > 0 then
					s.heard = s.heard + 1
						if ns.devSweepHeard then ns.devSweepHeard(px, py) end -- (dev: Dev/MinimapCopy.lua's dots)
					-- (/cine debug minimappulse: what an answer held. A sweep heard
					-- something at 4 points yet no name came out, 2026-11-13.)
					if ns.mmRec and #(cursor.lineInfo or {}) < 6 then
						cursor.lineInfo = cursor.lineInfo or {}
						for i, line in ipairs(lines) do
							local text = line.leftText
							local keys = {}
							for key, value in pairs(type(line) == "table" and line or {}) do
								keys[#keys + 1] = key .. "=" .. (Secret(value) and "SECRET" or type(value) == "string"
									and ("%q"):format(value:sub(1, 40)) or type(value) == "table" and "table" or tostring(value))
							end
							table.sort(keys)
							cursor.lineInfo[#cursor.lineInfo + 1] = ("at %.0f,%.0f line %d of %d: leftText %s; %s"):format(px, py,
								i, #lines, Secret(text) and "SECRET" or type(text), table.concat(keys, " "))
						end
					end
				end
				return lines
			end
			return NO_LINES
		end
		s.again = s.again + 1
	end
	return NO_LINES
end

-- What can't be a gathering node, on the minimap now, for the sweep to
-- leave out (its names are secret, so a dot is only known by where it is):
-- Questie's quest givers and town icons (Support/QuestieMinimap.lua) and
-- your group, as minimap units from the middle (Keep, turned round).
-- Made once a sweep, in cursor.known; nil when where you are isn't known.
function cursor.Known(half)
	cursor.known = nil
	local perUnit, facing = View()
	local n0, w0 = Here()
	if not (perUnit and n0) then return end
	local reach = half * perUnit * 1.5
	local spots = {}
	if ns.QuestieKnownSpots then pcall(ns.QuestieKnownSpots, reach, spots) end
	-- (The game's map pin, unless it's to bring the minimap up: Map pin box,
	-- and Not for Shortest Path while SPF guides a journey with it.)
	if ns.MapPinIsKnownDot() then
		local pin = ns.MapPinSpot()
		if pin then spots[#spots + 1] = pin end
	end
	local okCorpse, corpse = pcall(ns.CorpseSpot)
	if okCorpse and corpse then spots[#spots + 1] = corpse end
	local group = IsInRaid() and "raid" or "party"
	for i = 1, IsInRaid() and 40 or 4 do
		local unit = group .. i
		if UnitExists(unit) and not ns.Flag(UnitIsUnit(unit, "player")) then
			local n, w = UnitPosition(unit)
			if type(n) == "number" and not Secret(n) and type(w) == "number" and not Secret(w) then
				spots[#spots + 1] = { north = n - n0, west = w - w0, kind = "group" }
			end
		end
	end
	local cos, sin = math.cos(facing), math.sin(facing)
	local known = {}
	for _, spot in ipairs(spots) do
		known[#known + 1] = { x = (sin * spot.north - cos * spot.west) / perUnit,
			y = (cos * spot.north + sin * spot.west) / perUnit, kind = spot.kind }
	end
	cursor.known = known
	return known
end

-- How many known spots a grid point at x, y hears a dot of.
function cursor.KnownNear(x, y)
	local count, reach = 0, cursor.KNOWN_REACH * cursor.KNOWN_REACH
	for _, spot in ipairs(cursor.known) do
		if (spot.x - x) ^ 2 + (spot.y - y) ^ 2 <= reach then count = count + 1 end
	end
	return count
end

-- Where a node heard at x, y (minimap units from the middle) is in the
-- world: yards north and west (ToMinimap the other way round), or nil.
function cursor.Keep(name, list)
	local x, y, count = 0, 0, #list / 2
	for i = 1, #list, 2 do x, y = x + list[i], y + list[i + 1] end
	x, y = x / count, y / count -- (the middle of the points that heard it)
	local perUnit, facing = View()
	local n, w = Here()
	if not (perUnit and n) then
		cursor.spot = nil
		ns.Log("nodes", ("cursor sweep found %s (where you are isn't known: held %d s)"):format(name, HOLD))
		return
	end
	local cos, sin = math.cos(facing), math.sin(facing)
	cursor.spot = { name = name, n = n + (sin * x + cos * y) * perUnit, w = w + (-cos * x + sin * y) * perUnit,
		at = GetTime(), x = x, y = y, yards = perUnit }
	ns.Log("nodes", ("cursor sweep found %s, %.0f yd away"):format(name,
		math.sqrt(x * x + y * y) * perUnit))
end

-- Ping the dot it finds (minimapDotPing, kinds comma-separated: "ore",
-- "herb", "treasure", "unknown") on a find: the game's ping where it was
-- heard, the middle of the grid points that heard it (a few yards off the dot
-- at most), if the dot is one of the ticked kinds (cursor.DotKinds). (Our
-- ring was tried too; the user wanted just the ping. Kinds since 2026-12-01,
-- the user: "make the ping only on certain things".)
ns.DOT_PING_KINDS = { "ore", "herb", "treasure", "unknown" }
function cursor.PingWanted(kinds)
	local list = "," .. ((ns.db and ns.db.minimapDotPing) or "") .. ","
	for kind in pairs(kinds) do
		if list:find("," .. kind .. ",", 1, true) then return true end
	end
	return false
end
ns.DotPingWanted = function(kinds) return cursor.PingWanted(kinds) end
-- (/cine debug dotname: Mark for a made-up find in the minimap's middle,
-- where you stand; gives what it decided, ns.dotPingLast.)
function ns.DotMarkTry(name, result)
	local saved = cursor.spot
	cursor.spot = { name = name, dot = result, x = 0, y = 0 }
	local ok, err = pcall(cursor.Mark)
	cursor.spot = saved
	if not ok then error(err, 0) end
	return ns.dotPingLast
end
function cursor.Mark()
	local spot = cursor.spot
	if not spot then return end
	local kinds = cursor.DotKinds(spot.name, spot.dot)
	local wanted = cursor.PingWanted(kinds)
	local said = {}
	for kind in pairs(kinds) do said[#said + 1] = kind end
	table.sort(said)
	ns.dotPingLast = { kinds = table.concat(said, ","), pinged = wanted, at = GetTime() } -- (for /cine debug dotname)
	if wanted and Minimap.PingLocation then
		ns.nodePingAt = GetTime() -- (not a ping of yours for Pings, Minimap page)
		pcall(Minimap.PingLocation, Minimap, spot.x, spot.y)
	end
end

-- Show ore and herb names by the minimap (minimapDotNames, under Nearby Dots): which ore or herb a
-- found dot is, though the game keeps minimap names secret. The dot's own
-- tooltip is drawn in a hidden tooltip of ours at the tallest font, and its
-- width, which stays plain, matched against known names drawn the same way.
-- Tested on Forever 71139 (engine rule forever.minimap.dot-tooltip-width-plain,
-- /cine debug dotname, 2026-11-30): the up/down arrow before a node above or
-- below you adds the font size; two nodes on one dot = the two names joined by
-- a line break (+ the arrow); the height says how many lines. At 120 the 14
-- classic ores all have their own width.
cursor.NAME_SIZE = 120 -- (the tallest font the game draws, memory font-max-120)
cursor.NAME_FIT = 0.5  -- how close a width has to be to count
-- Built-in names: { name, kind, skill to gather }. Veins, deposits and chests
-- aren't items, so English only (an English client's names); herbs come from
-- their items (HERB_ITEMS, any language) with HERB_SKILL. The skill numbers are
-- Classic's as remembered, not checked in game: Only nodes you can gather uses
-- them, and an unread skill never filters (cursor.CanGather).
cursor.ORES = {
	{ "Copper Vein", 1 }, { "Tin Vein", 65 }, { "Incendicite Mineral Vein", 65 }, { "Silver Vein", 75 },
	{ "Lesser Bloodstone Deposit", 75 }, { "Iron Deposit", 125 }, { "Indurium Mineral Vein", 150 },
	{ "Gold Vein", 155 }, { "Mithril Deposit", 175 }, { "Truesilver Deposit", 230 }, { "Dark Iron Deposit", 230 },
	{ "Small Thorium Vein", 245 }, { "Rich Thorium Vein", 275 }, { "Large chunks of Amber", 1 },
}
cursor.CHESTS = { "Battered Chest", "Tattered Chest", "Solid Chest", "Large Battered Chest",
	"Large Iron Bound Chest", "Large Solid Chest", "Large Mithril Bound Chest" }
cursor.HERB_SKILL = { [2447] = 1, [765] = 1, [2449] = 15, [785] = 50, [2450] = 70, [3820] = 85, [2453] = 100,
	[3355] = 115, [3369] = 120, [3356] = 125, [3357] = 150, [3818] = 160, [3821] = 170, [3358] = 185, [3819] = 195,
	[4625] = 205, [8831] = 210, [8836] = 220, [8838] = 230, [8839] = 235, [8845] = 245, [8846] = 250, [13464] = 260,
	[13463] = 270, [13465] = 280, [13466] = 285, [13467] = 290, [13468] = 300 }
cursor.SKILL_LINE = { ore = 186, herb = 182 } -- Mining, Herbalism (C_SkillInfo)
cursor.TRACK_KIND = { [2580] = "ore", [2383] = "herb", [2481] = "treasure" } -- Find Minerals, Herbs, Treasure
cursor.SKIP = "a dot you left out" -- (a named dot your filters leave out: not a node to the sweep)
local nameTip, nameWidths, nameHeights
local function NameTip()
	if not nameTip then
		nameTip = CreateFrame("GameTooltip", "CinematicDotNameMeasure", UIParent, "GameTooltipTemplate")
		nameTip:SetAlpha(0)
	end
	return nameTip
end
-- Its width and height once filled (fill(tip)), at NAME_SIZE, out of sight.
local function NameMeasure(fill)
	local t = NameTip()
	t:SetOwner(UIParent, "ANCHOR_NONE")
	t:ClearAllPoints()
	t:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -50, -50)
	if not pcall(fill, t) then return nil end
	local line = _G.CinematicDotNameMeasureTextLeft1
	local header = _G.GameTooltipHeaderText
	if not (line and header) then return nil end
	local font, _, flags = header:GetFont()
	if not font or Secret(font) then return nil end
	line:SetFont(font, cursor.NAME_SIZE, flags)
	t:Show()
	t:SetAlpha(0) -- (set once at creation didn't hold: dotname run 3 showed it)
	local okW, w = pcall(t.GetWidth, t)
	local okH, h = pcall(t.GetHeight, t)
	t:Hide()
	if not (okW and okH) or Secret(w) or Secret(h) or type(w) ~= "number" or type(h) ~= "number" then return nil end
	return w, h
end
-- What you track of Find Minerals, Herbs and Treasure: a set ({ ore = true,
-- ... }) and how many.
function cursor.TrackedKinds()
	local kinds, count = {}, 0
	if C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo then
		for i = 1, C_Minimap.GetNumTrackingTypes() do
			local ok, info = pcall(C_Minimap.GetTrackingInfo, i)
			local kind = ok and type(info) == "table" and info.active and cursor.TRACK_KIND[info.spellID]
			if kind and not kinds[kind] then kinds[kind], count = true, count + 1 end
		end
	end
	return kinds, count
end
-- Which kinds to look for: what you track; none of them = all.
function cursor.NameKinds()
	local kinds, count = cursor.TrackedKinds()
	if count == 0 then kinds = { ore = true, herb = true, treasure = true } end
	return kinds
end
-- The kinds a found dot may be, for Ping the dot it finds: a set of "ore",
-- "herb", "treasure", or { unknown = true }. name: what the sweep heard
-- (cursor.DOT for a secret dot); result: Show ore and herb names by the minimap's (NameDot), nil
-- when it's off or couldn't read the dot. A named dot: its names' kinds
-- (two that fit, both kinds). Read but no name fits, or three or more lines:
-- "unknown" (a quest giver's "!" is heard so, its NPC's name fitting no node:
-- it was pinged as the herb you track, the user 2026-12-07). Not read (names
-- off, or the measure failed): the one kind you track; none or more, "unknown".
function cursor.DotKinds(name, result)
	if name ~= cursor.DOT then
		local kind = ns.NodeKind(name)
		if kind == "ore" or kind == "herb" or kind == "treasure" then return { [kind] = true } end
		return { unknown = true }
	end
	if result then
		local kinds, any = {}, false
		if not result.many then
			for _, fit in ipairs(result.fits or {}) do
				for _, entry in ipairs(fit) do
					if entry.kind then kinds[entry.kind], any = true, true end
				end
			end
		end
		if any then return kinds end
		return { unknown = true }
	end
	local tracked, count = cursor.TrackedKinds()
	if count == 1 then return tracked end
	return { unknown = true }
end
ns.DotKinds = function(name, result) return cursor.DotKinds(name, result) end

-- A comma list setting as a set (minimapDotNameOff, minimapDotRevealOff).
-- (The Dot names tab's switch is Show ore and herb names by the minimap itself: off, nothing here is
-- read at all. The settings audit, 2026-11-30.)
local function NameSet(key)
	local set = {}
	for name in ((ns.db and ns.db[key]) or ""):gmatch("[^,]+") do
		name = name:match("^%s*(.-)%s*$")
		if name ~= "" then set[name] = true end
	end
	return set
end
-- Names you added (minimapDotAdded: "kind~name" entries, ";" between).
function cursor.Added()
	local list = {}
	for entry in ((ns.db and ns.db.minimapDotAdded) or ""):gmatch("[^;]+") do
		local kind, name = entry:match("^(%a+)~(.+)$")
		if kind and name then list[#list + 1] = { name = name, kind = kind, from = "added" } end
	end
	return list
end
-- Names learned from gathering (minimapDotLearned: "kind~label~width~font"
-- entries, ";" between): the dot's own width, so they match only with that font.
function cursor.Learned()
	local list = {}
	for entry in ((ns.db and ns.db.minimapDotLearned) or ""):gmatch("[^;]+") do
		local kind, label, width, font = entry:match("^(%a+)~(.-)~([%d%.]+)~(.*)$")
		if kind and tonumber(width) then
			list[#list + 1] = { name = label, kind = kind, width = tonumber(width), font = font, from = "learned" }
		end
	end
	return list
end
-- Every name known: built in, added and learned. (The Dot names list's rows;
-- and what the sweep matches against.)
function cursor.AllNames()
	local list = {}
	local english = GetLocale() == "enUS" or GetLocale() == "enGB"
	if english then
		for _, ore in ipairs(cursor.ORES) do list[#list + 1] = { name = ore[1], kind = "ore", skill = ore[2], from = "builtin" } end
	end
	if herbsMissing then LoadHerbNames() end
	for name, id in pairs(herbNames) do
		list[#list + 1] = { name = name, kind = "herb", skill = cursor.HERB_SKILL[id], from = "builtin" }
	end
	if english then
		for _, chest in ipairs(cursor.CHESTS) do list[#list + 1] = { name = chest, kind = "treasure", from = "builtin" } end
	end
	for _, each in ipairs(cursor.Added()) do list[#list + 1] = each end
	for _, each in ipairs(cursor.Learned()) do list[#list + 1] = each end
	return list
end
ns.DotNamesAll = function() return cursor.AllNames() end

-- Your skill in a kind's profession, or nil if it can't be read (no filter then).
function cursor.Skill(kind)
	local line = cursor.SKILL_LINE[kind]
	if not (line and C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID) then return nil end
	local ok, info = pcall(C_SkillInfo.GetSkillLineInfoByID, line)
	if not ok or Secret(info) then return nil end
	-- (No info: read as not known, not as no skill. Without the profession
	-- there's no tracking for its dots anyway; a skill line ID this client
	-- numbers differently would otherwise leave every node out.)
	if type(info) ~= "table" then return nil end
	local rank = info.rank
	if type(rank) ~= "number" or Secret(rank) then return nil end
	return rank
end
ns.DotSkill = function(kind) return cursor.Skill(kind) end
-- Whether you can gather it (Only nodes you can gather).
function cursor.CanGather(entry)
	if entry.kind == "treasure" then return true end
	local rank = cursor.Skill(entry.kind)
	if rank == nil then return true end
	if rank <= 0 then return false end
	return rank >= (entry.skill or 1)
end

-- The names to match now: the kinds you track, the font in use.
-- (Kept till one of what it's made from changes: the kinds tracked, the font,
-- the names you added or learned, or herb names still loading. Made afresh
-- for every dot heard, every name a new table: ~5-13 KB a dot, 106 KB a
-- second walking, run q6853 2026-12-05. Its entries are only read.)
local function SameKinds(a, b)
	for kind, on in pairs(a) do if b[kind] ~= on then return false end end
	for kind, on in pairs(b) do if a[kind] ~= on then return false end end
	return true
end
local function Candidates(kinds, font)
	local kept, db = cursor.candidates, ns.db
	local added, learned = db and db.minimapDotAdded, db and db.minimapDotLearned
	if kept and not herbsMissing and kept.font == font and kept.added == added and kept.learned == learned
		and SameKinds(kept.kinds, kinds) and not (ns.perfOld and ns.perfOld.dotCandidates) then
		return kept.list
	end
	local list = {}
	for _, entry in ipairs(cursor.AllNames()) do
		if kinds[entry.kind] and (entry.from ~= "learned" or entry.font == font) then list[#list + 1] = entry end
	end
	local keptKinds = {}
	for kind, on in pairs(kinds) do keptKinds[kind] = on end
	cursor.candidates = { list = list, font = font, added = added, learned = learned, kinds = keptKinds }
	return list
end
ns.DotCandidates = function(kinds, font) return Candidates(kinds, font) end -- (Tools/offline/dotnames.lua)
local function HeaderFont()
	local header = _G.GameTooltipHeaderText
	local font = header and header:GetFont()
	return type(font) == "string" and not Secret(font) and font or nil
end
-- A known name's (or text's) width and height, worked out once per font
-- (another font, or the UI scale changed: worked out again).
local sizedFor
local function NameSize(text)
	local key = tostring(HeaderFont()) .. "@" .. tostring(UIParent:GetEffectiveScale())
	if sizedFor ~= key then sizedFor, nameWidths, nameHeights = key, {}, {} end
	if nameWidths[text] == nil then
		local w, h = NameMeasure(function(t) t:SetText(text) end)
		nameWidths[text], nameHeights[text] = w or false, h or false
	end
	return nameWidths[text] or nil, nameHeights[text] or nil
end
ns.DotNameSize = function(text) return NameSize(text) end
-- The dot under the pointer right now (in the sweep's Look: the faded minimap
-- under the real mouse this frame): its name(s) as text, or nil if none fits.
-- Returns { w, h, font, kinds, fits = { { entries } ... }, many = n } or nil
-- and why. Each fit is one or two entries (two nodes on one dot).
function cursor.NameDot()
	local w, h = NameMeasure(function(t) t:SetMinimapMouseover() end)
	if not w then return nil, "no plain width" end
	local font = HeaderFont()
	local kinds = cursor.NameKinds()
	local result = { w = w, h = h, font = font, kinds = kinds, fits = {} }
	local list = Candidates(kinds, font)
	local probe = list[1] and list[1].name or "Copper Vein"
	local _, one = NameSize(probe)
	local _, two = NameSize(probe .. "\n" .. probe)
	if not (one and two) then return nil, "couldn't measure" end
	local arrow, fit = cursor.NAME_SIZE, cursor.NAME_FIT
	local function Near(tw) return tw and (math.abs(tw - w) <= fit or math.abs(tw + arrow - w) <= fit) end
	if math.abs(h - one) <= 1 then
		for _, entry in ipairs(list) do
			local tw = entry.from == "learned" and entry.width or NameSize(entry.name)
			if Near(tw) or (entry.from == "learned" and math.abs(tw - arrow - w) <= fit) then
				result.fits[#result.fits + 1] = { entry }
			end
		end
	elseif math.abs(h - two) <= 1 then
		-- (Two nodes: the names joined by a line break. Joined text is at least
		-- as wide as its widest name: pairs past the width aren't drawn. The
		-- same name twice counts: two Copper Veins on one dot.)
		local seen = {}
		for i, a in ipairs(list) do
			local wa = a.from ~= "learned" and NameSize(a.name)
			if wa and wa <= w + fit then
				for j, b in ipairs(list) do
					local wb = b.from ~= "learned" and NameSize(b.name)
					local key = math.min(i, j) .. ":" .. math.max(i, j)
					if wb and wb <= w + fit and not seen[key] and Near(NameSize(a.name .. "\n" .. b.name)) then
						seen[key] = true
						result.fits[#result.fits + 1] = { a, b }
					end
				end
			end
		end
	else
		result.many = math.floor(h / one + 0.5)
	end
	return result, ("width %.2f, height %.2f, %d fit(s)%s"):format(w, h, #result.fits,
		result.many and (", " .. result.many .. " lines") or "")
end

-- What a named dot does, by your filters: whether it brings the minimap up,
-- and the text beside the minimap (nil: none). result from NameDot (nil: the
-- width couldn't be read, so it's a dot like before).
function cursor.Judge(result)
	local db = ns.db or {}
	if not result then return true, nil end
	-- (Three or more lines: a dot no name fits, like none fitting. The lines
	-- aren't all nodes: "3 nodes" showed with no ore near, the user 2026-12-02.)
	if result.many or #result.fits == 0 then return db.minimapDotUnknown ~= "skip", nil end
	local nameOff, revealOff = NameSet("minimapDotNameOff"), NameSet("minimapDotRevealOff")
	local reveal, shown = false, {}
	for _, fit in ipairs(result.fits) do
		local names = {}
		for _, entry in ipairs(fit) do
			if not revealOff[entry.name] and (not db.minimapDotGatherOnly or cursor.CanGather(entry)) then reveal = true end
			if not nameOff[entry.name] then names[#names + 1] = entry.name end
		end
		if #names > 0 then shown[#shown + 1] = table.concat(names, " + ") end
	end
	return reveal, #shown > 0 and table.concat(shown, ns.L[" or "]) or nil
end
ns.DotJudge = function(result) return cursor.Judge(result) end

-- A quest of yours heard as a dot: its area (the blue shape) or where it's
-- handed in. Their names are secret like every minimap name, but your quests'
-- titles aren't, so each is drawn in the hidden tooltip the same way and its
-- width matched (the user 2026-12-03: an ore ping on a quest objective; a
-- dot no name fits counted as the kind you track). An area's tooltip is one
-- line in two rows: its title, then its own objective (cursor.QuestLines);
-- where it's handed in, the title alone. Both are tried.
-- Worked out once per quest log read (and font), a few texts at a time and
-- built ahead (cursor.QuestWidths): a list of { width, title } (kept, reused).
local questWidths = {}
-- The objectives as the minimap writes them: a list of lines, "- " and the
-- log's own text ("- 0/10 Daggerspine Shorehunter slain": Forever's log text
-- already starts with the count; matched to the pixel, run qb4f6
-- 2026-12-03). A log that writes "Kobold Laborer slain: 0/12" (the count
-- after) is turned round. Each of a quest's areas shows its title and ONE
-- objective, its own (two areas of Stormwind Ho!, one per objective, same
-- run). (Kept list, reused: QuestWidths only.)
local questLineList = {}
function cursor.QuestLines(id)
	wipe(questLineList)
	if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return questLineList end
	local ok, objectives = pcall(C_QuestLog.GetQuestObjectives, id)
	if not ok or type(objectives) ~= "table" then return questLineList end
	for _, objective in ipairs(objectives) do
		local text = type(objective) == "table" and Plain(objective.text)
		if text and text ~= "" then
			local name, count = text:match("^(.-):%s*(%d+%s*/%s*%d+)%s*$")
			if name and not text:match("^%d+%s*/%s*%d+") then text = count .. " " .. name end
			questLineList[#questLineList + 1] = "- " .. text
		end
	end
	return questLineList
end
-- Built a few texts at a time (2026-12-08, /perf forever-2026-12-07-1233: one
-- call 26.5 ms in a fight, every quest's title and objective lines measured
-- after a kill moved the log; a text not measured yet is a tooltip drawn,
-- ~0.4 ms): the texts gathered once per log read, then at most QUEST_MEASURES
-- new ones measured a call, the list in use kept till the new one is whole
-- (a changed objective's area not matched meanwhile, the rest as before).
-- In a fight none at all: the list as the fight found it, built again after
-- (WarmQuestWidths). ns.perfOld.questWidths: whole each time, fights too, as
-- before.
cursor.QUEST_MEASURES = 3
local questWidthsReads, questWidthsFont -- (what questWidths was built for)
local questBuild = { texts = {}, titles = {}, n = 0, at = 1, list = {}, count = 0 } -- (the one being built)
local questWidthsAsked = false -- (a dot asked once this session: built ahead from then on)
-- (warming: the build ahead's own call, not a dot's ask. questTimes: when a dot
-- first asked and when the list was first whole, GetTime, for the questarrow
-- step: whole before the first ask is the login build working.)
local warming = false
local questTimes = { loaded = GetTime() }
local function Fighting()
	return InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
end
local function FontKey()
	return tostring(HeaderFont()) .. "@" .. tostring(UIParent:GetEffectiveScale())
end
-- Whether questWidths is up to date (the log and the font as built).
local function QuestWidthsCurrent(font)
	return not listsChanged and questWidthsReads == questLogReads and questWidthsFont == font
end
-- all: the whole list now, whatever it costs (/cine debug dotname's step).
function cursor.QuestWidths(all)
	local old = ns.perfOld and ns.perfOld.questWidths
	if not (all or warming) and not questWidthsAsked then
		questWidthsAsked = true
		questTimes.asked = GetTime()
	end
	if not (old or all) and Fighting() then
		if not QuestWidthsCurrent(questWidthsFont) and ns.profiling and ns.ProfileCount then
			ns.ProfileCount("Minimap sweep: quest widths held (fight)")
		end
		return questWidths
	end
	if listsChanged then ReadLists() end
	local font = FontKey()
	if QuestWidthsCurrent(font) then return questWidths end
	local build = questBuild
	-- (The texts, once per log read and font: titles, then each title with one
	-- objective line, as the minimap draws a quest's area.)
	if build.reads ~= questLogReads or build.font ~= font then
		build.reads, build.font, build.n, build.at, build.count = questLogReads, font, 0, 1, 0
		local texts, titles = build.texts, build.titles
		for title in pairs(questTitles) do
			build.n = build.n + 1
			texts[build.n], titles[build.n] = title, title
			local id = questIDs[title]
			if id then
				for _, line in ipairs(cursor.QuestLines(id)) do
					build.n = build.n + 1
					texts[build.n], titles[build.n] = title .. "\n" .. line, title
				end
			end
		end
	end
	local budget = (old or all) and math.huge or cursor.QUEST_MEASURES
	local spent, list = 0, build.list
	while build.at <= build.n do
		local text = build.texts[build.at]
		if not (sizedFor == font and nameWidths[text] ~= nil) then
			if spent >= budget then break end
			spent = spent + 1
		end
		local w = NameSize(text)
		if w then
			build.count = build.count + 1
			local entry = list[build.count] or {}
			list[build.count] = entry
			entry.w, entry.title = w, build.titles[build.at]
		end
		build.at = build.at + 1
	end
	if ns.profiling and ns.ProfileCount and spent > 0 then
		ns.ProfileCount("Minimap sweep: quest texts measured", spent)
	end
	if build.at <= build.n then
		-- (Not whole yet: the list in use, and the rest built ahead from now, not
		-- at the next quest or group event: after login a dot's ask found it
		-- partly built and nothing went on, 2026-12-10.)
		if not (old or all) and WarmQuestWidths then WarmQuestWidths() end
		return questWidths
	end
	-- (Whole: it becomes the list in use; the old one's tables kept for the next build.)
	for i = build.count + 1, #list do list[i] = nil end
	questWidths, build.list = list, questWidths
	-- (After the sizes: NameSize may have just started over for a new font.)
	questWidthsReads, questWidthsFont = questLogReads, FontKey()
	build.reads = nil
	questTimes.whole = questTimes.whole or GetTime()
	return questWidths
end
-- Built ahead, a few texts a frame: a second after the log or group changed
-- (or a fight ended, or you logged in) and out of fights, where this client
-- sweeps with the cursor or once a dot has asked this session. One timer at a time.
-- (Till 2026-12-11 only once a dot had asked: after a login the list was
-- empty for that first dot and the ones after it while it was built, so a
-- quest's arrow on the minimap was "a dot on the minimap" and brought it up,
-- the user's Why window; run q48af: "quest widths in use 0" at the start.)
-- (Only while the sweep's settings are on: the Minimap page and Nearby Dots' own
-- tick. Till 2026-12-10 one ask was enough, then built on every quest, group
-- and zone event with the sweep off. The settings alone, not cursor.On's API
-- reads: cheap on every event.)
local warmPending = false
local function SweepWanted()
	local db = ns.db
	return db ~= nil and db.minimapNodesByCursor == true and ns.PageOn("handleMinimap") and true or false
end
local function WarmWanted()
	-- (The settings first: the sweep off skips the client's API check on every listed event.)
	return SweepWanted() and (questWidthsAsked or ns.CanCursorSweepMinimap())
end
local function WarmStep()
	warmPending = false
	if not WarmWanted() or (ns.perfOld and ns.perfOld.questWidths) then return end
	if Fighting() then return end -- (PLAYER_REGEN_ENABLED brings it back)
	-- (Pending while it asks: the ask, the list not whole yet, would queue a
	-- second timer beside this one's next step, one more chain a step: up to
	-- 20 waiting on a 60-text log, checkup 2026-12-10, questwarmtimersmatrix.)
	warmPending = true
	warming = true
	local ok, err = pcall(cursor.QuestWidths)
	warming = false
	if not ok then
		warmPending = false
		return ns.Log("nodes", "quest widths build ahead: " .. tostring(err))
	end
	if QuestWidthsCurrent(questWidthsFont) then
		warmPending = false
	else
		C_Timer.After(0, WarmStep)
	end
end
cursor.WARM_WAIT = 1 -- (seconds after the change: a kill's log updates come in a burst)
WarmQuestWidths = function()
	if warmPending or not WarmWanted() then return end
	warmPending = true
	C_Timer.After(cursor.WARM_WAIT, WarmStep)
end
-- Whether a secret dot is a quest of yours: its title then, else nil.
-- result: NameDot's (nil when Show ore and herb names by the minimap is off:
-- the dot's width is measured here then). A dot an ore or herb name fits
-- isn't asked. (Only for a dot no node name fits: one tooltip drawn, a
-- compare per quest.)
function cursor.QuestDot(result)
	if result and not result.many and #(result.fits or {}) > 0 then return nil end
	local w = result and result.w
	if not w then w = NameMeasure(function(t) t:SetMinimapMouseover() end) end
	if not w then return nil end
	local fit, arrow = cursor.NAME_FIT, cursor.NAME_SIZE
	local match
	for _, quest in ipairs(cursor.QuestWidths()) do
		local tw = quest.w
		if math.abs(tw - w) <= fit or math.abs(tw + arrow - w) <= fit then match = quest.title break end
	end
	-- (/cine debug dotname questarea: each width heard once, how it's drawn.)
	local probe = ns.dotQuestProbe
	if probe and not probe[w] and #probe < 8 then
		probe[w] = true
		local ok, lines = pcall(ns.DotTipLines)
		probe[#probe + 1] = ("%s: %s"):format(match and ("quest " .. match) or "no quest fits",
			ok and tostring(lines) or ("error " .. tostring(lines)))
		probe.widths = probe.widths or {}
		probe.widths[#probe.widths + 1] = w
	end
	return match, w
end

-- Your target's mark heard as a dot (the game's hidden Target tracking
-- entry, TargetNames): its name is secret like every minimap name, but
-- UnitName isn't, so it's drawn in the hidden tooltip and its width matched,
-- as QuestDot does. Only for a dot no node name and no quest fits (w: its
-- width, QuestDot's). Returns the name, or nil. (Up to three widths, each
-- measured once per name and font, NameSize.)
cursor.TARGET = TARGET_DOT
ns.CURSOR_DOT_NAMES.target = cursor.TARGET
function cursor.TargetDot(w)
	if not w or ns.devTargetKindOff then return nil end
	local fit, arrow = cursor.NAME_FIT, cursor.NAME_SIZE
	for name in pairs(TargetNames()) do
		local tw = NameSize(name)
		if tw and (math.abs(tw - w) <= fit or math.abs(tw + arrow - w) <= fit) then return name end
	end
	return nil
end
ns.DotTarget = function(w) return cursor.TargetDot(w) end -- (Tools/offline/dotquest.lua)

-- An area on the minimap, not a node: the same tooltip heard well past
-- where a dot answers. A node's dot answers ~12 minimap units around it
-- (measured 2026-11-10); a quest's area (the blue shape) answers all over it
-- (run qb175 2026-12-03: one tooltip at 61 of the grid's points, its width
-- no quest text tried fit, so the width match alone can't be trusted).
-- Four points AREA_STEP away, each way: the same width at two of them is an
-- area. (In the sweep's job only: each point is a frame, Listen; not in a
-- pcall, which can't wait across frames in Lua 5.1. Only for a dot no node
-- name and no quest fits: four more frames at such a find.)
cursor.AREA = "an area on the minimap (a quest's, not a node)"
ns.CURSOR_DOT_NAMES.area = cursor.AREA
cursor.AREA_STEP = 28 -- (past a dot's 12 units and its known reach, KNOWN_REACH 15)
function cursor.AreaDot(dx, dy, w)
	local s = cursor.s
	if not (s and w and s.width) then return false end
	local half, d, same = s.width / 2, cursor.AREA_STEP, 0
	-- (A width already found an area this sweep: the rest of that area costs
	-- no more frames. Inside a big one ~60 points hear it.)
	s.areaWidths = s.areaWidths or {}
	for _, aw in ipairs(s.areaWidths) do
		if math.abs(aw - w) <= cursor.NAME_FIT then return true end
	end
	for i = 1, 4 do
		local ox = dx + (i == 1 and d or i == 2 and -d or 0)
		local oy = dy + (i == 3 and d or i == 4 and -d or 0)
		if ox * ox + oy * oy <= half * half then
			local lines = Listen(ox, oy)
			local first = lines and lines[1]
			if first and Secret(first.leftText) then
				local w2 = NameMeasure(function(t) t:SetMinimapMouseover() end)
				if w2 and math.abs(w2 - w) <= cursor.NAME_FIT then
					same = same + 1
					if same >= 2 then
						s.areaWidths[#s.areaWidths + 1] = w
						return true
					end
				end
			end
		end
	end
	return false
end
ns.DotQuest = function(result) return cursor.QuestDot(result) end
-- (Tools/offline/dotquest.lua: the lines, and the log read again.)
ns.DotQuestLines = function(id) return table.concat(cursor.QuestLines(id), "|") end
ns.DotQuestReset = function() listsChanged = true end
ns.DotQuestWidths = function() return cursor.QuestWidths(true) end -- (whole, now: Dev/DotNameTest.lua)
-- (Dev/DotNameTest.lua questarrow: the list in use, up to date, and whether a
-- dot has asked yet, read without asking; and when (questTimes: loaded,
-- asked, whole, GetTime).)
ns.DotQuestWidthsState = function()
	return #questWidths, QuestWidthsCurrent(questWidthsFont), questWidthsAsked, questTimes
end
-- (Tools/offline/dotquest.lua: the list in use, as a dot would get it now, and
-- whether it's up to date.)
ns.DotQuestWidthsNow = function()
	local list = cursor.QuestWidths()
	return list, QuestWidthsCurrent(questWidthsFont)
end
-- (/cine debug dotname quest: the dot under the pointer now, line by line,
-- as our hidden tooltip draws it: how many lines, each one's width and
-- whether its text is secret. Test only.)
function ns.DotTipLines()
	-- (NameMeasure's steps, read before the hide.)
	local t = NameTip()
	t:SetOwner(UIParent, "ANCHOR_NONE")
	t:ClearAllPoints()
	t:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -50, -50)
	if not pcall(t.SetMinimapMouseover, t) then return "SetMinimapMouseover failed" end
	local header, first = _G.GameTooltipHeaderText, _G.CinematicDotNameMeasureTextLeft1
	local font, _, flags = header:GetFont()
	if first and font and not Secret(font) then first:SetFont(font, cursor.NAME_SIZE, flags) end
	t:Show()
	t:SetAlpha(0)
	local w, h = t:GetWidth(), t:GetHeight()
	local count = t:NumLines()
	local parts = { ("width %s, height %s, lines %s"):format(Secret(w) and "secret" or tostring(w),
		Secret(h) and "secret" or tostring(h), Secret(count) and "secret" or tostring(count)) }
	for i = 1, math.min(not Secret(count) and tonumber(count) or 0, 8) do
		local line = _G["CinematicDotNameMeasureTextLeft" .. i]
		if line then
			local okW, lw = pcall(line.GetStringWidth, line)
			local text = line:GetText()
			local _, size = line:GetFont()
			parts[#parts + 1] = ("line %d: width %s, font size %s, text %s"):format(i,
				okW and not Secret(lw) and ("%.2f"):format(lw) or "secret", Secret(size) and "secret" or tostring(size),
				Secret(text) and "SECRET" or ("%q"):format(tostring(text)))
		end
	end
	t:Hide()
	return table.concat(parts, "; ")
end

-- Learn names from gathering (always, with Show ore and herb names by the minimap on: no box of its
-- own since the settings audit, 2026-11-30): looting by a dot no name
-- fitted, its loot names it. An herb's node has its herb's name; an ore's
-- node is called by what it gives ("Dot that gives Copper Ore"). Saved with
-- the dot's width and the font (minimapDotLearned), matched by that width.
-- (Item class 7 = trade goods: subclass 7 metal and stone, 9 herb.)
function cursor.Learn(spot)
	local db = ns.db
	local dot = spot and spot.dot
	if not (db and db.minimapDotNames and dot and dot.font) then return end
	if dot.many or #dot.fits > 0 then return end
	if not (GetNumLootItems and GetLootSlotLink and C_Item and C_Item.GetItemInfoInstant) then return end
	for slot = 1, GetNumLootItems() do
		local okLink, link = pcall(GetLootSlotLink, slot)
		-- (From a node only: a mob's ore or herb drop opened by the dot taught
		-- a wrong name for good. The release review, 2026-11-30. Where the
		-- game won't say, as before.)
		local okSource, source = false, nil
		if GetLootSourceInfo then okSource, source = pcall(GetLootSourceInfo, slot) end
		local fromMob = okSource and type(source) == "string" and not Secret(source)
			and not source:find("^GameObject")
		if okLink and type(link) == "string" and not Secret(link) and not fromMob then
			local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(link)
			local kind = classID == 7 and (subclassID == 7 and "ore" or subclassID == 9 and "herb") or nil
			local name = link:match("%[(.-)%]")
			if kind and name and dot.kinds[kind] then
				local label = kind == "herb" and name or ns.L["Dot that gives %s"]:format(name)
				for _, known in ipairs(cursor.Learned()) do
					if known.font == dot.font and math.abs(known.width - dot.w) <= cursor.NAME_FIT then return end
				end
				label = (label:gsub("[~;,]", ""))
				local entry = ("%s~%s~%.2f~%s"):format(kind, label, dot.w, dot.font)
				db.minimapDotLearned = (db.minimapDotLearned or "") ~= "" and (db.minimapDotLearned .. ";" .. entry) or entry
				spot.label = label
				ns.Log("nodes", ("learned a dot from its loot: %s (%s, width %.2f)"):format(label, kind, dot.w))
				ns.dotLearnedLast = { label = label, kind = kind, w = dot.w }
				return
			end
		end
	end
end
ns.DotLearn = function(spot) return cursor.Learn(spot) end

-- Switch Find Herbs and Find Minerals (minimapDotSwitch, off to start with:
-- it changes your tracking): with both, the game shows one kind's dots at a
-- time, so each time you've moved SWITCH_YARDS since the last switch, the
-- other is turned on. Not in fights, while looting or casting, while a sweep
-- runs or a found node holds the minimap up, nor when neither is on (you
-- turned tracking off yourself).
cursor.SWITCH_YARDS = 15
do
	local switcher, lastN, lastW, looting = CreateFrame("Frame"), nil, nil, false
	switcher:RegisterEvent("LOOT_OPENED")
	switcher:RegisterEvent("LOOT_CLOSED")
	switcher:SetScript("OnEvent", function(_, event) looting = event == "LOOT_OPENED" end)
	local function Indexes()
		local herb, ore, active
		for i = 1, C_Minimap.GetNumTrackingTypes() do
			local ok, info = pcall(C_Minimap.GetTrackingInfo, i)
			if ok and type(info) == "table" then
				if info.spellID == 2383 then herb = i end
				if info.spellID == 2580 then ore = i end
				if info.active and (info.spellID == 2383 or info.spellID == 2580) then active = info.spellID end
			end
		end
		return herb, ore, active
	end
	function cursor.SwitchTick()
		local db = ns.db
		if not (db and db.minimapDotSwitch and cursor.On()) then lastN = nil return end
		if not (C_Minimap and C_Minimap.SetTracking and C_Minimap.GetNumTrackingTypes) then return end
		local n, w = Here()
		if not n then return end
		if not lastN then lastN, lastW = n, w return end
		if (n - lastN) ^ 2 + (w - lastW) ^ 2 < cursor.SWITCH_YARDS ^ 2 then return end
		if InCombatLockdown() or looting or sweepJob or cursor.spot then return end
		if UnitCastingInfo("player") or UnitChannelInfo("player") then return end
		local herb, ore, active = Indexes()
		if not (herb and ore and active) then return end
		local other = active == 2383 and ore or herb
		if pcall(C_Minimap.SetTracking, other, true) then
			lastN, lastW = n, w
			ns.switchedAt = GetTime() -- (for /cine debug dotname)
			ns.Log("nodes", ("tracking switched to %s after %d yards"):format(active == 2383 and "Find Minerals" or "Find Herbs",
				cursor.SWITCH_YARDS))
		end
	end
	-- (Only while the box is ticked: a feature loop on a game timer, not a
	-- ticker running for everyone.)
	ns.FeatureLoop(switcher, function() cursor.SwitchTick() end, function()
		local db = ns.db
		return db ~= nil and db.minimapDotSwitch == true and db.minimapNodesByCursor == true
			and ns.DotsRowAnywhere(db)
	end, 0.5)
end

-- The found dot's name by the minimap: for Stays after mouseover from the
-- find (3 s by default), not the whole hold (up to cursor.FOR, 2 minutes;
-- the user 2026-12-02: "make it default like 3 seconds", the name only).
local shownTip
function cursor.ShowName(spot)
	local db = ns.db
	local on = db and db.minimapDotNames and spot and spot.label and spot.at
		and GetTime() - spot.at < (tonumber(ns.HoldTime("mouseoverHold")) or 3)
		and ns.Flag(Minimap:IsVisible()) and (Minimap:GetEffectiveAlpha() or 0) > 0.3
	if not on then
		if shownTip and shownTip:IsShown() then shownTip:Hide() end
		return
	end
	if not shownTip then
		shownTip = CreateFrame("GameTooltip", "CinematicDotNameTip", UIParent, "GameTooltipTemplate")
	end
	if shownTip:IsShown() and shownTip.label == spot.label then return end
	shownTip:SetOwner(Minimap, "ANCHOR_NONE")
	shownTip:ClearAllPoints()
	shownTip:SetPoint("RIGHT", Minimap, "LEFT", -8, 0)
	shownTip:SetText(spot.label)
	shownTip.label = spot.label
	shownTip:Show()
end
-- (The name shown now, or nil: for /cine debug dotname.)
function ns.DotNameShown()
	return shownTip and shownTip:IsShown() and shownTip.label or nil
end
-- (Why the cursor sweep is or isn't sweeping now, as last noted.)
function ns.CursorSweepNoted() return cursor.noted end
-- (For /cine debug dotname's wiggle step: whether the cursor sweep has the
-- minimap under the pointer now, and whether any sweep job is running.)
function ns.MinimapSweepBusy() return cursor.s ~= nil, sweepJob ~= nil end
-- (The disc a dot is heard over, minimap units, as learned: the minimap copy splits merged dots by it.)
function ns.NodeHearRadius() return hearRadius or 15 end
function ns.NodeGridStep() return cursor.STEP end

-- Whether the last node found is still on the minimap: you within its view
-- of the spot, for FOR at most. (Where you are isn't known: HOLD after it.)
function cursor.Held(now)
	local spot = cursor.spot
	if not spot then return false end
	if now - spot.at > cursor.FOR or (ns.devSkipDotsTill and now < ns.devSkipDotsTill) then
		cursor.spot = nil
		return false
	end
	-- (A named dot by your filters as they are now, once a second: one you've
	-- since left out lets go at once, and its name follows Name it. Judged
	-- only when found, a Reveal unticked mid-hold kept the minimap up, dotname
	-- q530f filter step, 2026-12-02.)
	if spot.dot and now - (spot.judgedAt or -math.huge) >= 1 then
		spot.judgedAt = now
		local reveal, label = cursor.Judge(spot.dot)
		spot.label = label
		if not reveal then
			ns.Log("nodes", ("cursor sweep: %s is left out by your filters now: let go"):format(tostring(spot.name)))
			cursor.spot, seenAt = nil, -math.huge
			return false
		end
	end
	local n, w = Here()
	local ok, radius = pcall(C_Minimap.GetViewRadius)
	if not (n and ok and type(radius) == "number" and not Secret(radius)) then return now - spot.at < HOLD end
	-- (The spot is only as good as the grid: a dot answers some 12 units
	-- around it, so a node near the rim may already be off it. KEEP of the
	-- radius: it's let go a little early rather than held up after it's gone,
	-- seen 2026-11-10.)
	local yards = math.sqrt((n - spot.n) ^ 2 + (w - spot.w) ^ 2)
	if yards <= radius * cursor.KEEP then return true end
	ns.Log("nodes", ("cursor sweep: %s is %.0f yd away, the minimap shows %.0f: let go"):format(
		tostring(spot.name), yards, radius))
	cursor.spot = nil
	return false
end

-- Looted near it (gathered): it's gone. (And when the game last loaded in.)
cursor.loadedAt = GetTime()
do
	local loot = CreateFrame("Frame")
	loot:RegisterEvent("LOOT_CLOSED")
	loot:RegisterEvent("LOOT_OPENED")
	loot:RegisterEvent("PLAYER_ENTERING_WORLD")
	loot:RegisterEvent("PLAYER_REGEN_ENABLED")
	loot:RegisterEvent("ADDON_ACTION_BLOCKED")
	loot:RegisterEvent("ADDON_ACTION_FORBIDDEN")
	loot:SetScript("OnEvent", function(_, event, addon, fn)
		if event == "PLAYER_ENTERING_WORLD" then
			cursor.loadedAt = GetTime()
			-- (A search cut off last time may have left your quest tracking off: a moment for the
			-- game's own list first.)
			if ns.chardb and ns.chardb.trackQuestOwed then
				cursor.questOwed = true
				C_Timer.After(2, cursor.QuestTrackingBack)
			end
			if ns.isForever and ns.chardb and not ns.chardb.questPOIsRepaired then
				C_Timer.After(2, cursor.QuestRepair)
			end
			return
		end
		if event == "PLAYER_REGEN_ENABLED" then
			for _, muted in ipairs(cursor.later or {}) do
				if muted[2] then pcall(muted[1].SetMouseClickEnabled, muted[1], true) end
				if muted[3] then pcall(muted[1].SetMouseMotionEnabled, muted[1], true) end
			end
			cursor.later = nil
			return
		end
		if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
			-- (For the combat test: anything the game refused while a sweep ran.)
			if cursor.s or GetTime() < (cursor.quietUntil or 0) then
				local text = ("cursor sweep: %s %s by %s, in combat %s"):format(event, tostring(fn), tostring(addon),
					tostring(InCombatLockdown()))
				ns.Log("nodes", text)
				if cursor.combat then ns.Print(text) end
			end
			return
		end
		local spot, n, w = cursor.spot, Here()
		local near = spot and n and (n - spot.n) ^ 2 + (w - spot.w) ^ 2 <= cursor.LOOTED ^ 2
		if event == "LOOT_OPENED" then
			if near then pcall(cursor.Learn, spot) end
			return
		end
		if near then cursor.spot = nil end
	end)
end

-- One cursor sweep, run as sweepJob. (all: the whole grid, every name, for
-- /cine debug cursorsweep; else it stops at the first node.)
local function CursorSweep(all)
	STEP = cursor.STEP
	cursor.endedBy = nil
	local beginAt = ns.profiling and debugprofilestop()
	local s, why = cursor.Begin()
	-- (Timed only when it took one frame: spread over frames, its time
	-- would count the frames between.)
	if s and not s.beginFrames then cursor.Part("Minimap sweep: begin (children muted)", beginAt) end
	last.at, last.why, last.names, last.cursor = GetTime(), nil, nil, true
	if not s then
		last.why = why
		return
	end
	-- (The known spots on a frame of their own: 1.1-1.4 ms, with Begin's
	-- last share they made one frame again, qd592.)
	coroutine.yield()
	if cursor.s ~= s then error({ stopped = cursor.endedBy or "the minimap came up" }) end
	local function IsNode(name) return name == cursor.DOT or NODE_KINDS[ns.NodeKind(name)] == true end
	-- (What's known not to be a node, placed before the first point is heard.)
	local knownAt = ns.profiling and debugprofilestop()
	if not pcall(cursor.Known, s.width / 2) then cursor.known = nil end
	cursor.Part("Minimap sweep: known spots (Questie's too)", knownAt)
	-- (Not out to the rim: a dot heard there, past KEEP of the view, was let
	-- go at once (Held), the minimap faded after HOLD, and the next sweep
	-- found it again, every 4 s, the log 2026-11-13. The grid stops short so
	-- whatever it hears, a dot answering HEARD units around, is within KEEP.
	-- The test sweeps it all.)
	local reach = all and s.width / 2 or (s.width / 2 * cursor.KEEP - cursor.HEARD)
	-- (dev: Dev/MinimapCopy.lua moves the grid half a step some passes, so four passes read a finer one.)
	local shiftX, shiftY
	if ns.devSweepShift then shiftX, shiftY = ns.devSweepShift() end
	local found, probes = Probe(STEP, {}, not all and IsNode or nil, reach, nil, nil, shiftX, shiftY)
	-- (The test: how far from where each name was heard it still answers,
	-- out along the four ways, a unit at a time: the size of a dot's answer.)
	if all and not ns.devSweepHeard and type(found) == "table" then
		cursor.reach = {}
		local done = 0
		for name, entry in pairs(found) do
			if done >= 4 or not entry.list then break end
			done = done + 1
			local x0, y0, ways = entry.list[1], entry.list[2], {}
			for _, way in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
				local far = 0
				for d = 1, 30 do
					local heard = false
					for _, line in ipairs(cursor.Look(x0 + way[1] * d, y0 + way[2] * d)) do
						local text = line.leftText
						if type(text) == "string" and not Secret(text) and text:find(name, 1, true) then heard = true end
					end
					if not heard then break end
					far = d
				end
				ways[#ways + 1] = far
			end
			cursor.reach[name] = ("right %d, left %d, up %d, down %d"):format(ways[1], ways[2], ways[3], ways[4])
		end
	end
	local endAt = ns.profiling and debugprofilestop()
	cursor.End()
	cursor.Part("Minimap sweep: end (children back)", endAt)
	last.probes, last.step, last.found = probes, STEP, type(found) == "table" and found or nil
	if ns.mmRec and not all then
		-- (/cine debug minimappulse: what each sweep heard, every name with its
		-- kind, so a node it hears but doesn't count shows up, 2026-11-13.)
		local heard = {}
		for name in pairs(type(found) == "table" and found or {}) do
			heard[#heard + 1] = ("%s (%s)"):format(name, tostring(ns.NodeKind(name)))
		end
		table.sort(heard)
		ns.mmRec.Line(("SWEEP RESULT: %s; heard: %s"):format(found and "done" or ("stopped: " .. tostring(probes)),
			#heard > 0 and table.concat(heard, ", ") or "nothing"))
		for _, info in ipairs(cursor.lineInfo or {}) do ns.mmRec.Line("  ANSWER " .. info) end
		cursor.lineInfo = nil
		ns.mmRec.results = (ns.mmRec.results or 0) + 1
		if #heard > 0 then ns.mmRec.heardAny = table.concat(heard, ", ") end
	end
	if not found then
		last.why = probes
		if not all then cursor.Note("sweep stopped: " .. tostring(probes)) end
		return
	end
	if not all then
		local any = false
		for name in pairs(found) do
			if IsNode(name) then any = true end
		end
		if not any then
			cursor.Note((s.skipped and ("swept: %d dot(s) your filters leave out (%s), no other node"):format(s.skipped,
				tostring(s.skipHow)) or "swept, no node on the minimap")
				.. (s.quests and (", left out a quest of yours (%s)"):format(tostring(s.questTitle)) or "")
				.. (s.targets and (", left out your target's mark (%s)"):format(tostring(s.targetName)) or ""))
			if s.skipped then ns.dotNameLast = { skipped = s.skipped, how = s.skipHow, at = GetTime() } end
		end
	end
	local names = {}
	for name, entry in pairs(found) do
		names[#names + 1] = ("%s (%s)"):format(name, ns.NodeKind(name))
		if IsNode(name) and not all then
			-- (A hold starting: the frames' pass at once, Core.lua.)
			if GetTime() - seenAt >= HOLD then ns.framesWake = "minimap sweep found" end
			seenAt = GetTime()
			revealedBy, cursor.revealKind = name, "map"
			cursor.Keep(name, entry.list)
			if cursor.spot and name == cursor.DOT and s.named then
				cursor.spot.label = s.dotLabel
				-- (What Learn names from gathering needs if it's looted: its width.)
				cursor.spot.dot = s.dotResult
				ns.dotNameLast = { label = s.dotLabel, how = s.dotHow, at = GetTime(), skipped = s.skipped } -- (for /cine debug dotname)
				ns.Log("nodes", ("cursor sweep: the dot is %s (%s; %d left out by your filters this sweep)"):format(
					tostring(s.dotLabel or "not known"), tostring(s.dotHow), s.skipped or 0))
			end
			local markAt = ns.profiling and debugprofilestop()
			cursor.Mark()
			cursor.Part("Minimap sweep: found dot marked", markAt)
		end
	end
	table.sort(names)
	last.names = table.concat(names, ", ")
end

-- (Its first step next frame, from its own driver: run here, inside the
-- frames' pass (ns.IsMinimapRevealed), cursor.Begin going over every minimap
-- child (Questie's pins too) stacked with the pass into 4 ms frames, /cine
-- debug framepass 2026-11-11. The debug test's sweep likewise.)
local function StartCursorSweep(all)
	sweepJob = coroutine.create(function() CursorSweep(all) end)
	sweepDriver:Show()
end
-- (Offline, Tools/offline/sweepbegin.lua: a sweep started and run a frame at a time.)
ns.StartCursorSweepForTest = StartCursorSweep
ns.cursorSweepDriver = sweepDriver

-- From ns.IsMinimapRevealed while cursor.On(): up while a node found is
-- still on it, else swept every EVERY seconds while it's faded.
-- (Why it isn't sweeping, logged each time the reason changes: a sweep that
-- never starts leaves no other trace, 2026-11-10.)
function cursor.Note(why)
	if why == cursor.noted then return end
	cursor.noted = why
	ns.Log("nodes", "cursor sweep: " .. (why or "ready"))
end

-- (The name beside the minimap, hidden on a pass that didn't ask the reveals:
-- a flight path, the Minimap page off, Keep open, a test. Left up there, it
-- stood by a hidden or faded minimap. The release review, 2026-11-30; called
-- by Frames.lua's pass after its ask.)
function ns.DotNameUnasked(now)
	if cursor.askedAt ~= now then
		if shownTip and shownTip:IsShown() then shownTip:Hide() end
		cursor.dueSweep, cursor.dueQuest = false, false -- (not asked: nothing for cursor.RunDue)
		cursor.dueSpot = false -- (nor for cursor.SpotCheck)
	end
end

-- (The hold's end, a wake for the frames' pass (Core.lua's ns.WakeFramesAt),
-- only when no reveal renewed it at this pass: one that did is asked again
-- at every pass and renews it again, so its end never comes while it holds.
-- A wake at it ran a pass every 3 s, 0.30 a second standing still, runs
-- q665d and q5703, 2026-12-03. Nor while a spot holds it: cursor.SpotCheck
-- renews the hold between passes, and wakes the pass as it lets go.)
function cursor.HoldEnd(now)
	if cursor.dueSpot then return end
	if ns.WakeFramesAt and seenAt < now then ns.WakeFramesAt(seenAt + HOLD, "end: minimap hold") end
end

-- Held by where you stand: asked again every half second from a timer of its
-- own. It woke the whole frames' pass only to ask cursor.Held: 103 of the 203
-- passes in a city, 3.4 ms each (forever-1798485725, 2026-12-28). Held still,
-- it does what that pass did for it (the hold renewed, the dot's name shown
-- and hidden on time); let go, it wakes the pass. One timer out at most, and
-- none past a pass that didn't ask (ns.DotNameUnasked). ns.perfOld.spotHold:
-- the pass woken each time. Fix card Tools/audits/2026-12-28-minimap-spot-check.md.
cursor.SPOT_EVERY = 0.5
function cursor.ArmSpot()
	cursor.dueSpot = true
	if cursor.spotOut then return end
	cursor.spotOut = true
	C_Timer.After(cursor.SPOT_EVERY, cursor.SpotCheck)
end
function cursor.SpotCheck()
	cursor.spotOut = false
	if not cursor.dueSpot then return end
	local now = GetTime()
	if cursor.On() and cursor.Held(now) then
		seenAt = now
		cursor.ShowName(cursor.spot)
		cursor.ArmSpot()
	else
		cursor.dueSpot = false
		ns.framesWake = ns.framesWake or "minimap spot let go"
	end
end

function cursor.Reveal(now)
	if cursor.Held(now) then
		seenAt = now
		cursor.Note("holding the minimap up for " .. tostring(cursor.spot and cursor.spot.name))
		cursor.ShowName(cursor.spot)
		if not (ns.perfOld and ns.perfOld.spotHold) then
			cursor.ArmSpot()
		else
			cursor.dueSpot = false
			if ns.WakeFramesAt then ns.WakeFramesAt(now + 0.5, "end: minimap spot held") end
		end
		return true
	end
	cursor.dueSpot = false -- (not held: the hold's end is the pass's again, cursor.HoldEnd)
	cursor.ShowName(nil)
	if not sweepJob and now - sweptAt >= cursor.EVERY then
		local why = cursor.NotReady()
		cursor.Note(why and ("waits: " .. why) or nil)
		if not why then
			sweptAt = now
			StartCursorSweep(false)
		end
	end
	-- (The next sweep: from the minimap's own timer, cursor.ArmDue. The hold's end: the frames' pass again then.)
	if ns.WakeFramesAt then
		if ns.perfOld and ns.perfOld.minimapWake then
			ns.WakeFramesAt(sweptAt + cursor.EVERY, "end: minimap cursor sweep due")
		else
			cursor.ArmDue(sweptAt + cursor.EVERY)
		end
		cursor.HoldEnd(now)
	end
	return now - seenAt < HOLD
end

-- The next cursor sweep's start and the quest areas' next look, from the
-- minimap's own timer. Each woke a whole frames pass (3.1-3.2 ms a frame)
-- only to start a sweep (every 4 s) or look again (every 1.5 s moving):
-- three passes in four standing still with Find Minerals on, druid run qa815
-- 2026-12-04. What the last pass asked (ns.IsMinimapRevealed: cursor.dueSweep,
-- cursor.dueQuest; ns.DotNameUnasked clears both) says which is wanted; the
-- timer does only that, and wakes the pass only for an answer it must show
-- (a sweep that finds a node already does, ns.framesWake). ns.perfOld.minimapWake:
-- the old way, the pass woken for each.
function cursor.ArmDue(t)
	local now = GetTime()
	if not t or t <= now then return end -- (past: the pass's own next run asks again)
	if cursor.dueAt and cursor.dueAt > now and cursor.dueAt <= t + 0.01 then return end -- (a sooner one set)
	cursor.dueAt, cursor.timers = t, (cursor.timers or 0) + 1
	C_Timer.After(t - now, cursor.FireDue)
end
function cursor.FireDue()
	-- (A later one replaced by a sooner one fires too: only the one wanted now runs.)
	-- (The last one out and still too soon: it came early by GetTime (the engine rule
	-- forever.c_timer.early-by-gettime), asked again for what's left. Let go, no sweep came till a pass
	-- asked. With a later one out too, that one runs it, EVERY on at most. 2026-12-13.)
	cursor.timers = (cursor.timers or 1) - 1
	local left = cursor.dueAt and cursor.dueAt - GetTime() or 0
	if left > 0.01 then
		if cursor.timers <= 0 then
			cursor.timers = 1
			C_Timer.After(left, cursor.FireDue)
		end
		return
	end
	cursor.dueAt = nil
	cursor.RunDue()
end

-- /cine debug cursorsweep [test]: one whole cursor sweep now (the minimap
-- has to be faded), and everything it heard, to the chat tab named
-- Cinematic (the main chat window when there's none).
local function CinematicTab()
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		local name = GetChatWindowInfo and GetChatWindowInfo(i)
		local frame = _G["ChatFrame" .. i]
		if type(name) == "string" and not Secret(name) and name:lower() == "cinematic" and frame then return frame end
	end
	return DEFAULT_CHAT_FRAME
end

local COMPASS = { "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest" }
-- Where one name was heard: its points' middle, as yards and a compass way
-- from you, or minimap units where yards can't be known.
local function Where(entry)
	local list, x, y = entry.list or {}, 0, 0
	local count = #list / 2
	if count == 0 then return "?" end
	for i = 1, #list, 2 do x, y = x + list[i], y + list[i + 1] end
	x, y = x / count, y / count
	local perUnit, facing = View()
	if not perUnit then return ("%.0f, %.0f minimap units from the middle"):format(x, y) end
	local cos, sin = math.cos(facing), math.sin(facing)
	local north, west = (sin * x + cos * y) * perUnit, (-cos * x + sin * y) * perUnit
	local yards = math.sqrt(north * north + west * west)
	if yards < 5 then return ("%.0f yd (on you)"):format(yards) end
	local angle = math.deg(math.atan2(-west, north)) % 360
	return ("%.0f yd %s"):format(yards, COMPASS[math.floor((angle + 22.5) / 45) % 8 + 1])
end

-- For /cine debug minimappulse (Diagnostics.lua): the sweep's and the
-- reveal's state now, one line.
function ns.MinimapSweepState()
	local entry = MinimapEntry()
	local now = GetTime()
	return ("sweep %s (on %s, next in %.1fs, waits: %s), reveal held %s, last find %s, spot %s; " ..
		"our fade alpha %s, shrunk %s, parked %s"):format(cursor.s and "RUNNING" or "idle", tostring(cursor.On()),
		math.max(0, cursor.EVERY - (now - sweptAt)), tostring(cursor.NotReady() or "nothing"),
		now - seenAt < HOLD and ("%.1fs more"):format(HOLD - (now - seenAt)) or "no",
		tostring(revealedBy), tostring(cursor.spot and cursor.spot.name),
		entry and tostring(entry.alpha) or "?", tostring(entry and entry.shrunk or false),
		tostring(entry and entry.parkedFullSize or false))
end

-- (For /cine debug minimaptarget: the last sweep's names with their kinds,
-- when it ran, what last brought the minimap up and why a sweep couldn't
-- run. Read only.)
function ns.MinimapSweepLast()
	return last.names, last.at, revealedBy, last.why
end

-- (For /cine debug minimaptarget: the found dot let go and its hold ended, so
-- the minimap fades between its two watches. Standing by the dot, Nearby
-- Dots held it up past the test's 10 s wait, run q8376.)
function ns.CursorSweepLetGo()
	cursor.spot, seenAt = nil, -math.huge
end

-- /cine debug cursorsweep combat: sweeps in fights too, this session (a test).
function ns.CursorSweepCombat()
	cursor.combat = not cursor.combat
	ns.Print(("cursorsweep: in fights %s for this session (%d swept in fights so far)"):format(
		cursor.combat and "ON" or "off", cursor.fightSweeps or 0))
end

-- (questnodes' end, whatever ended it: reveals back on.)
function ns.CursorTestingOff() cursor.testing = nil end

function ns.CursorSweepTest(arg)
	-- (test <size>: the game's icon scale during this sweep, to see if
	-- bigger icons are heard from further away.)
	local size = tonumber((arg or ""):match("test%s+([%d%.]+)"))
	-- (questie: /cine debug questnodes, its lines kept in questNodesLog too.)
	local questie = (arg or ""):find("questie") ~= nil
	-- (mappin: /cine debug mappin, Dev/MapPinTest.lua: the dots in yards from
	-- you like questnodes, handed to ns.MapPinSweepDone; its lines go to
	-- mapPinLog, kept by the test.)
	local mappin = not questie and (arg or ""):find("mappin") ~= nil
	local detail = questie or mappin
	if questie then ns.db.questNodesLog = {} end
	local tab = CinematicTab()
	local function Say(text)
		tab:AddMessage("|cffe0b050Cinematic cursorsweep:|r " .. text)
		ns.Log("nodes", "cursorsweep: " .. text)
		if questie and #ns.db.questNodesLog < 300 then ns.db.questNodesLog[#ns.db.questNodesLog + 1] = text end
		if mappin and type(ns.db.mapPinLog) == "table" and #ns.db.mapPinLog < 600 then
			ns.db.mapPinLog[#ns.db.mapPinLog + 1] = "cursorsweep: " .. text
		end
	end
	-- (The end of a questnodes run: its verdict, for the box.)
	local function Finish(verdict, dots)
		if not detail then return end
		cursor.testing = nil
		if questie and ns.QuestNodesDone then ns.QuestNodesDone(verdict) end
		if mappin and ns.MapPinSweepDone then ns.MapPinSweepDone(verdict, dots) end
	end
	local function Stop(text)
		Say(text)
		Finish(text)
	end
	if not ns.CanCursorSweepMinimap() then
		return Stop("this client doesn't need it, or can't (no AdjustPointsOffset)")
	end
	if sweepJob then return Stop("a sweep is running, try again in a second") end
	-- (questnodes: standing by a node, Nearby Dots holds the minimap up. Its
	-- find let go and every reveal paused (ns.IsMinimapRevealed) till the
	-- test ends; the waiter below gives it time to fade.)
	if detail then
		cursor.testing = true
		cursor.spot = nil
		seenAt = -math.huge
		Say("minimap was " .. (Minimap:GetEffectiveAlpha() > 0.01 and "UP" or "faded") .. " at the start: "
			.. ns.MinimapSweepState())
	elseif Minimap:GetEffectiveAlpha() > 0.01 then
		return Stop("the minimap has to be faded first (CineMode), then run it again")
	end
	-- (The faded minimap is shrunk away unless the ore box is ticked: kept full
	-- size in its place for the test, /cine debug nodes stay's flag, and given
	-- a moment for the game to put its dots back on.)
	local stayBefore = ns.minimapStayFullSize
	ns.minimapStayFullSize = true
	Say("getting ready, keep the mouse over the world (not on a window) for a few seconds")
	local waiter, startedAt, readyAt, swept = CreateFrame("Frame"), GetTime(), nil, false
	local function Done(self)
		self:Hide()
		ns.minimapStayFullSize = stayBefore
		cursor.iconsFor = nil
		cursor.fadedAt = nil
	end
	ns.SetOnUpdate(waiter, function(self)
		if not swept then
			-- (questnodes: up to 10 s for the minimap to fade, reveals paused.)
			if detail and Minimap:GetEffectiveAlpha() > 0.01 then
				if GetTime() - startedAt > 10 then
					Done(self)
					return Stop("the minimap stayed up 10 s with every reveal paused (hovered? Keep open?): "
						.. ns.MinimapSweepState())
				end
				return
			end
			-- (The shrunk wait counts from the fade, not the start.)
			cursor.fadedAt = cursor.fadedAt or GetTime()
			local entry = MinimapEntry()
			local shrunk = entry and (entry.shrunk or entry.parkedFullSize)
			if shrunk then
				if GetTime() - cursor.fadedAt > 3 then
					Done(self)
					return Stop("the minimap stayed shrunk, couldn't sweep")
				end
				return
			end
			readyAt = readyAt or GetTime()
			if GetTime() - readyAt < 0.5 then return end
			local why = cursor.NotReady(false, true)
			-- (Typed right after a /reload: it waits those seconds out, where it
			-- used to refuse, 2026-11-11.)
			if why == "the game is still loading in" then return end
			if why then
				Done(self)
				return Stop("can't now: " .. why)
			end
			swept = true
			last.found, cursor.reach = nil, nil
			cursor.iconsFor = size
			cursor.diag = { reads = 0, over = 0, camera = 0, focus = {}, offSum = 0, offMax = 0, anyLines = 0, tooltip = 0 }
			-- (What the pointer is under a gamepad: asked 2026-11-11.)
			local cx, cy = GetCursorPosition()
			Say(("gamepad on %s, mouselook %s, pointer at %.0f, %.0f of %.0f x %.0f"):format(
				tostring(ns.IsGamePadOn and ns.IsGamePadOn() or false), tostring(IsMouselooking and IsMouselooking() or false),
				cx or -1, cy or -1, UIParent:GetWidth() * UIParent:GetEffectiveScale(), UIParent:GetHeight() * UIParent:GetEffectiveScale()))
			StartCursorSweep(true)
			return
		end
		if sweepJob then return end
		Done(self)
		local diag = cursor.diag
		cursor.diag = nil
		Say(("icon scale during the sweep: %s"):format(tostring(size or cursor.ICONS)))
		if diag then
			local foci = {}
			for name, count in pairs(diag.focus) do foci[#foci + 1] = ("%s x%d"):format(name, count) end
			table.sort(foci)
			Say(("reads %d: game saw the mouse over the minimap %d, any tooltip lines %d, GameTooltip shown %d, " ..
				"camera turning %d; point off the pointer by %.1f on average, %.1f at most (minimap units); " ..
				"mouse on: %s"):format(diag.reads, diag.over, diag.anyLines, diag.tooltip, diag.camera,
				diag.reads > 0 and diag.offSum / diag.reads or 0, diag.offMax,
				#foci > 0 and table.concat(foci, ", ") or "nothing read"))
			Say(("CineMode %s, HardwareCursor %s, minimap scale %.2f, width %.0f, icon scale now %s"):format(
				tostring(ns.IsCineModeOn and ns.IsCineModeOn() or false), tostring(GetCVar("HardwareCursor")),
				Minimap:GetEffectiveScale(), Minimap:GetWidth() or 0, tostring(iconsHidden and tinyUsed or iconScale)))
		end
		Say(("%s: %s points, %s frames, %s tried again, %s heard something, step %s"):format(
			last.why and ("stopped (" .. tostring(last.why) .. ")") or "done", tostring(last.probes),
			tostring(last.frames), tostring(last.again), tostring(last.heard), tostring(last.step)))
		local found, names = last.found or {}, {}
		for name in pairs(found) do names[#names + 1] = name end
		table.sort(names)
		-- (Stopped part way: the names it had are lost with it, but not that it
		-- heard some. It said NOTHING after hearing 17, 2026-11-11.)
		if #names == 0 and last.why and (last.heard or 0) > 0 then
			return Stop(("stopped before the end, names lost: it had heard something at %d points"):format(last.heard))
		end
		if #names == 0 then return Stop("heard NOTHING on the minimap") end
		for _, name in ipairs(names) do
			local entry = found[name]
			Say(("%s - %s, heard at %d points, %s%s; still heard (minimap units) %s"):format(name, ns.NodeKind(name),
				entry.points, Where(entry), entry.gray and ", gray (other side of a cave)" or "",
				cursor.reach and cursor.reach[name] or "?"))
		end
		-- (questnodes: each dot apart (every secret one shares a name), placed
		-- in yards from you, next to Questie's icons.)
		if not detail then return end
		local dots = {}
		local perUnit, facing = View()
		for _, name in ipairs(names) do
			for _, group in ipairs(Groups(found[name].list or {}, last.step or cursor.STEP)) do
				local x, y = group[1], group[2]
				local dot = { name = name, units = ("%.0f, %.0f"):format(x, y) }
				if perUnit then
					local cos, sin = math.cos(facing), math.sin(facing)
					dot.north, dot.west = (sin * x + cos * y) * perUnit, (-cos * x + sin * y) * perUnit
				end
				dots[#dots + 1] = dot
			end
		end
		Say(("%d dots, %.2f yards a minimap unit, rotating minimap %s"):format(#dots, perUnit or -1,
			tostring(GetCVar("rotateMinimap"))))
		local kinds = {}
		for _, spot in ipairs(cursor.known or {}) do kinds[spot.kind] = (kinds[spot.kind] or 0) + 1 end
		local list = {}
		for kind, count in pairs(kinds) do list[#list + 1] = ("%s %d"):format(kind, count) end
		table.sort(list)
		Say(("known spots left out (not nodes): %s%s"):format(#list > 0 and table.concat(list, ", ") or "none",
			cursor.known and "" or " (where you are isn't known)"))
		-- (mappin: each point's own name too, in yards from you, and how far a
		-- point hears a dot: secret dots near each other share a name and merge.)
		if mappin then
			local points = { reach = perUnit and cursor.KNOWN_REACH * perUnit }
			if perUnit then
				local cos, sin = math.cos(facing), math.sin(facing)
				for _, name in ipairs(names) do
					local list = found[name].list or {}
					for i = 1, #list, 2 do
						local x, y = list[i], list[i + 1]
						-- (x, y: minimap units from the middle, for the questarrow step's rim.)
						points[#points + 1] = { name = name, x = x, y = y,
							north = (sin * x + cos * y) * perUnit, west = (-cos * x + sin * y) * perUnit }
					end
				end
			end
			return Finish(("%d dots heard"):format(#dots), points)
		end
		if not ns.QuestieNodeCompare then return Stop("QUESTIE: its support file isn't loaded") end
		local n0, w0 = Here()
		local ok, lines, matched = pcall(ns.QuestieNodeCompare, dots, n0, w0)
		if not ok then return Stop("QUESTIE: compare failed: " .. tostring(lines)) end
		for _, line in ipairs(lines) do Say(line) end
		Finish(("%d dots heard, %d of them within a few yards of a Questie icon"):format(#dots, matched or 0))
	end)
end

-- No minimap tooltip while it's under the mouse for the sweep (Blizzard's
-- shows the names there), nor just after.
do
	local function Quiet()
		return cursor.s ~= nil or GetTime() < (cursor.quietUntil or 0)
	end
	if GameTooltip and GameTooltip.SetMinimapMouseover then
		hooksecurefunc(GameTooltip, "SetMinimapMouseover", function(tip)
			if Quiet() then tip:Hide() end
		end)
	end
	if GameTooltip then
		ns.TimedHookScript("UI/NodeSweep.lua", GameTooltip, "OnShow", function(tip)
			if not Quiet() then return end
			local owner = tip:GetOwner()
			if owner ~= nil and (InMinimap(owner) or (owner == UIParent and ns.Flag(Minimap:IsMouseOver()))) then
				tip:Hide()
			end
		end)
	end
end

-- Does the game answer the pretend mouse (answer, at the top)? Every few
-- seconds after login until it's known: with the minimap shown, its icons at
-- their size and your mouse off it, a few points on your arrow in its middle,
-- which always has your name. Three tries hearing nothing and it's a no for
-- this login: Reveal stops (the faded minimap shrinks away as usual, nothing
-- shows through it) and its boxes are hidden.
local ANSWER_EVERY = 4
local answerCheck = CreateFrame("Frame")
local answerWait = ANSWER_EVERY
ns.SetOnUpdate(answerCheck, function(self, elapsed)
	if answer.state or not HasSweepApi() then
		self:Hide()
		return
	end
	answerWait = answerWait - elapsed
	if answerWait > 0 then return end
	answerWait = ANSWER_EVERY
	if sweepJob or iconsHidden or InCombatLockdown() or not ns.Flag(Minimap:IsVisible())
		or Minimap:GetEffectiveAlpha() < 0.9 or ns.Flag(Minimap:IsMouseOver()) or not Minimap:GetLeft() then
		return
	end
	local heard = false
	local turn = {}
	if Enter(turn) then return end
	pcall(function()
		for _, point in ipairs({ { 0, 0 }, { 1.5, 1.5 }, { -1.5, -1.5 }, { 0, 2.5 }, { 0, -2.5 } }) do
			local lines = Listen(point[1], point[2])
			if lines and #lines > 0 then
				heard = true
				return
			end
		end
	end)
	Leave(turn)
	if heard then
		answer.state = "yes"
	else
		ns.CountNoAnswer()
	end
end)

-- Without the sweep (the game not answering it, above): Quest areas and Quest
-- turn-ins from the quest log instead. Each quest's spot on the zone map
-- (C_QuestLog.GetQuestsOnMap: the middle of its area, or where it's handed in
-- once done), how far it is from you in yards, and the minimap's view radius:
-- within it, it's on the minimap. (An area reaches a little past its middle:
-- QUEST_AREA_REACH yards more for those.)
local QUEST_AREA_REACH = 25
local questLook = { at = -math.huge, report = "hasn't looked yet" }

function ns.CanRevealQuestsOnly()
	return HasSweepApi() and answer.state == "no" and C_QuestLog ~= nil and C_QuestLog.GetQuestsOnMap ~= nil
		and C_Map ~= nil and C_Map.GetWorldPosFromMapPos ~= nil
end

local function QuestReveal()
	local db = ns.db
	return db and ns.PageOn("handleMinimap") and ns.CanRevealQuestsOnly() -- (Audit 2026-11-25)
		and (db.minimapRevealAreas or db.minimapRevealTurnIns) or false
end

local function Known(value)
	return value ~= nil and not Secret(value)
end

-- The quests on the minimap now: names that reveal it, and (report: for
-- /cine debug tracking only) a report line. (Each quest's title and line
-- were made every look: 0.5 ms looks, /cine debug framepass 2026-11-11.)
local spotVector -- (one, reused: a new vector per quest each look was garbage)
-- A map spot's world place (yards): the map's corners read once per map
-- (questLook.corners), then plain sums, no game call. Each
-- GetWorldPosFromMapPos answer is a new vector of the game's (~2.5 KB:
-- CreateVector2D copies its mixin), 2 + one a quest each look: ~85% of a
-- look's 17.7 KB (12-04 run). A corner unreadable (secret, nil): no corners
-- kept, the game asked for each spot as before. ns.perfOld.questCorners: as
-- before. (Fields of questLook: this file is near Lua's 200 locals.)
function questLook.Corners(mapID)
	if ns.perfOld and ns.perfOld.questCorners then return nil end
	local c = questLook.corners
	if c and c.map == mapID then return c end
	questLook.corners = nil
	local pts = {}
	for i, at in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 } }) do
		if spotVector then spotVector:SetXY(at[1], at[2]) else spotVector = CreateVector2D(at[1], at[2]) end
		local _, world = C_Map.GetWorldPosFromMapPos(mapID, spotVector)
		if not (world and Known(world.x) and Known(world.y)) then return nil end
		pts[i] = { world.x, world.y }
	end
	questLook.cornerReads = (questLook.cornerReads or 0) + 1 -- (Tools/offline/questlookidle.lua)
	c = { map = mapID, ax = pts[1][1], ay = pts[1][2], ux = pts[2][1] - pts[1][1], uy = pts[2][2] - pts[1][2],
		vx = pts[3][1] - pts[1][1], vy = pts[3][2] - pts[1][2] }
	questLook.corners = c
	return c
end
-- (x, y: where on the map. Gives the world place's two numbers, or nil.)
function questLook.World(mapID, x, y, c)
	if c then return c.ax + c.ux * x + c.vx * y, c.ay + c.uy * x + c.vy * y end
	if spotVector then spotVector:SetXY(x, y) else spotVector = CreateVector2D(x, y) end
	local _, there = C_Map.GetWorldPosFromMapPos(mapID, spotVector)
	if there and Known(there.x) and Known(there.y) then return there.x, there.y end
end
local function QuestsOnMinimap(report)
	local db = ns.db
	local mapID = C_Map.GetBestMapForUnit("player")
	if not Known(mapID) or not mapID then return nil, "no map here" end
	local pos = C_Map.GetPlayerMapPosition(mapID, "player")
	if not pos then return nil, "no position on the map here" end
	local corners, hx, hy = questLook.Corners(mapID), nil, nil
	if Known(pos.x) and Known(pos.y) then hx, hy = questLook.World(mapID, pos.x, pos.y, corners) end
	local ok, radius = pcall(C_Minimap.GetViewRadius)
	if not (hx and ok and type(radius) == "number") then return nil, "no world position" end
	local quests = C_QuestLog.GetQuestsOnMap(mapID)
	if type(quests) ~= "table" then return nil, "no quests on the map" end
	local wanted, parts = {}, report and {}
	-- (Forever's minimap draws an unfinished quest's area only for the super
	-- tracked quest, and off the minimap the gold arrow on its rim points to it
	-- instead; finished quests' turn-ins show either way. Its area reaches far
	-- past its spot (drawn around you with the spot 346 yd off, view 233): so
	-- also while you're inside it. Rule forever.minimap.supertrack-rim-arrow,
	-- runs q7525, q6808, q183a; before, every quest near you counted, and the
	-- minimap stayed up showing nothing but the arrow.)
	local tracked = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID
		and C_SuperTrack.GetSuperTrackedQuestID() or nil
	if not Known(tracked) then tracked = nil end
	for _, quest in ipairs(quests) do
		local id, x, y = quest.questID, quest.x, quest.y
		if Known(id) and Known(x) and Known(y) then
			local tx, ty = questLook.World(mapID, x, y, corners)
			if tx then
				local yards = math.sqrt((hx - tx) ^ 2 + (hy - ty) ^ 2)
				local done = C_QuestLog.IsComplete and C_QuestLog.IsComplete(id) == true
				local reach = done and radius or radius + QUEST_AREA_REACH
				local drawn = done or id == tracked
				local inside = false
				if not done and id == tracked and C_Minimap.IsInsideQuestBlob then
					local okIn, isIn = pcall(C_Minimap.IsInsideQuestBlob, id)
					inside = okIn and isIn == true
				end
				local on = drawn and (yards <= reach or inside)
				local reveals = on and (done and db.minimapRevealTurnIns or not done and db.minimapRevealAreas)
				if reveals or parts then
					local title = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id) or tostring(id)
					if reveals then wanted[#wanted + 1] = title end
					if parts then
						parts[#parts + 1] = ("%s (%s, %.0f yd%s%s%s)"):format(title, done and "done" or "area", yards,
							id == tracked and ", super tracked" or "", inside and ", inside" or "",
							reveals and ", reveals" or on and ", on it" or not drawn and yards <= reach and ", not drawn" or "")
					end
				end
			end
		end
	end
	if not parts then return wanted end
	return wanted, ("view radius %.0f yd: %s"):format(radius, #parts > 0 and table.concat(parts, "; ") or "no quests")
end
questLook.Look = QuestsOnMinimap -- (/cine debug perf garbage2's bench)

-- (reveal false: only to know whether a quest's area is on the minimap, for
-- the cursor sweep: its outline shows through alpha 0 on Forever, so the
-- faded minimap waits off the screen meanwhile (Frames.lua), and the sweep,
-- which needs it in its place, waits too. Seen at the pointer 2026-11-10.)
-- (Not looked at all with reveal false: only the debug report read it then,
-- and that looks for itself.)
-- Looked at again only when something it goes by may have changed: you
-- moving (or on a flight path), the quest log, the zone, the minimap's zoom,
-- its two Reveal boxes; else every QUEST_LOOK_STILL seconds, for what no
-- event tells (a boat). Standing still, each look was ~21 KB of the game's
-- tables (the quests on the map, a world position each) every 1.5 s, a
-- quarter of our garbage (run qdb57, 2026-12-02). Found ones keep the
-- minimap up between looks, as each look did.
local QUEST_LOOK_STILL = 10
do
	local events = CreateFrame("Frame")
	for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS",
		"ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "MINIMAP_UPDATE_ZOOM", "SUPER_TRACKING_CHANGED" }) do
		pcall(events.RegisterEvent, events, event)
	end
	events:SetScript("OnEvent", function() questLook.dirty = true end)
end
-- Moving, looked at again only once you're MOVE yards from where it last
-- looked: in a fight you move all the time in a few yards, and each look was
-- 23 KB (11.6 KB a second, the 12-03 fight run). Where your place can't be
-- read (an instance, a secret one), as before: every 1.5 s while moving.
questLook.MOVE = 20
function questLook.Due(now)
	local db = ns.db
	local moving = ns.playerMoving or ns.stopWhileGliding or ns.Flag(ns.OnTaxi())
	local near = false
	if moving then
		local n, w = Here()
		local ln, lw = questLook.n, questLook.w
		near = n ~= nil and ln ~= nil and (n - ln) ^ 2 + (w - lw) ^ 2 < questLook.MOVE ^ 2
		questLook.stirred = true
	elseif questLook.stirred then
		questLook.stirred, questLook.dirty = nil, true -- (once more after you stop)
	end
	local boxes = db and ((db.minimapRevealAreas and "a" or "") .. (db.minimapRevealTurnIns and "t" or "")) or ""
	if boxes ~= questLook.boxes then questLook.boxes, questLook.dirty = boxes, true end
	if now - questLook.at < SWEEP_EVERY then return false end
	-- (A dot sweep has Track Quest POIs off: the game says you're in no area then, IsInsideQuestBlob, and
	-- that answer would stand till the next look. The last one stands meanwhile; asked again after.)
	if cursor.questOwed or now < (cursor.areaQuietTill or 0) then return false end
	return (moving and not near) or questLook.dirty or now - questLook.at >= QUEST_LOOK_STILL
end
ns.questLook = questLook -- (Tools/offline/questlookidle.lua)
local function QuestReveals(now, reveal, timer)
	if reveal and questLook.Due(now) then
		questLook.at, questLook.dirty = now, false
		questLook.n, questLook.w = Here() -- (where it looked: see questLook.MOVE)
		local kb = ns.profiling and collectgarbage("count")
		local ok, wanted, why = pcall(QuestsOnMinimap)
		if kb then ns.ProfileAdd("minimap reveal: quest areas look", 0, collectgarbage("count") - kb) end
		questLook.failed = not ok and ("failed: " .. tostring(wanted)) or (ok and not wanted and why) or nil
		questLook.found = nil
		if ok and wanted and #wanted > 0 then
			table.sort(wanted)
			seenAt = now
			questLook.found = table.concat(wanted, ", ")
			revealedBy, cursor.revealKind = questLook.found, "quest"
		end
	elseif reveal and questLook.found then
		-- (Still there: nothing it goes by changed since the look that found them.)
		seenAt = now
		revealedBy, cursor.revealKind = questLook.found, "quest"
	elseif not reveal then
		questLook.found, questLook.dirty = nil, true -- (a fresh look once it's wanted again)
	end
	-- (The next look (questLook.Due: every SWEEP_EVERY while moving, QUEST_LOOK_STILL
	-- standing) and the hold's end: the frames' pass again then, Core.lua's ns.WakeFramesAt.)
	if reveal and ns.WakeFramesAt then
		local moving = ns.playerMoving or ns.stopWhileGliding or ns.Flag(ns.OnTaxi())
		local nextAt = questLook.at + (moving and SWEEP_EVERY or QUEST_LOOK_STILL)
		if ns.perfOld and ns.perfOld.minimapWake then
			ns.WakeFramesAt(nextAt, "end: minimap quest look due")
		else
			-- (From the minimap's own timer, cursor.ArmDue. Moving within MOVE
			-- yards of the last look, none was due: asked again SWEEP_EVERY on.)
			cursor.ArmDue(nextAt > now and nextAt or (moving or cursor.questOwed or now < (cursor.areaQuietTill or 0))
				and now + SWEEP_EVERY or nil)
		end
		-- (From the timer the pass didn't run: its hold's end is the pass's to ask.)
		if timer then return reveal and now - seenAt < HOLD or false end
		-- (Held by the last look's answer, renewed at every pass above: it ends
		-- only after a look that finds none, whose own wake is just above. A
		-- wake at its end here ran a pass every 3 s that renewed it again, 0.30
		-- a second, run q665d. Any reveal that held it this pass (a quest
		-- giver too: still 0.30 a second, run q5703) is asked again at the
		-- next pass, so no wake at its end: cursor.HoldEnd.)
		cursor.HoldEnd(now)
	end
	return reveal and now - seenAt < HOLD or false
end

-- (cursor.ArmDue's timer come: the sweep started and the quest areas looked
-- at as the last pass would have, the pass woken only when the look's
-- answer changed.)
function cursor.RunDue()
	local now = GetTime()
	if cursor.dueSweep and not cursor.spot and cursor.On() then
		if sweepJob then
			cursor.ArmDue(math.max(sweptAt + cursor.EVERY, now + 1)) -- (one still going: after it)
		elseif now - sweptAt >= cursor.EVERY then
			local why = cursor.NotReady()
			cursor.Note(why and ("waits: " .. why) or nil)
			if not why then
				sweptAt = now
				StartCursorSweep(false)
				if ns.profiling then ns.ProfileCount("minimap sweep: started by its timer") end
			end
			-- (Not ready (a fight, a window under the mouse...): tried again a sweep's wait on.)
			cursor.ArmDue(now + cursor.EVERY)
		else
			cursor.ArmDue(sweptAt + cursor.EVERY)
		end
	end
	if cursor.dueQuest and QuestReveal() then
		local before = questLook.found
		QuestReveals(now, true, true)
		if questLook.found ~= before then
			ns.framesWake = ns.framesWake or "minimap quest look changed"
			if ns.profiling then ns.ProfileCount("minimap quest look: changed, pass woken") end
		end
	end
end
cursor.RunDue = ns.Profiled("Minimap sweep: due", cursor.RunDue)

-- For /cine debug tracking: what a quest log look sees now (made here, not
-- every look), when the last one ran, and why it failed if it did.
function ns.QuestRevealReport()
	if not ns.CanRevealQuestsOnly() then return nil end
	local ok, wanted, report = pcall(QuestsOnMinimap, true)
	report = ok and (report or tostring(wanted)) or ("failed: " .. tostring(wanted))
	return ("minimap quests (no sweep): now %s; last look %s%s; last reveal %s"):format(report,
		questLook.at > -math.huge and ("%.1fs ago"):format(GetTime() - questLook.at) or "never",
		questLook.failed and (" (" .. questLook.failed .. ")") or "",
		seenAt > -math.huge and ("%.1fs ago"):format(GetTime() - seenAt) or "never")
end

-- (A fight stops the sweep, SweepMinimap: a minimap revealed as it started
-- stays up through it, rather than fading once the hold runs out and coming
-- back as it ends. nil out of fights; true or false, latched at its start.)
local heldIntoFight
-- (Quest givers nearby, QuestGlow.lua: an NPC nameplate with a quest cursor;
-- Use Questie DB, Support/QuestieMinimap.lua: Questie's own "!" and "?"
-- icons near you. Each counts as found, on top of the rest; guarded there too.)
local GIVER_CHECKS = { "QuestGiversRevealed", "QuestieMinimapRevealed" }
-- (Which kind of reveal each is, for /cine why's line: cursor.revealKind.)
cursor.GIVER_KIND = { QuestGiversRevealed = "giver", QuestieMinimapRevealed = "questie" }
-- (/cine debug framepass: each minimap job's slowest call, Slash.lua.
-- A field of cursor's: this file is near Lua's local limit.)
function cursor.TimeNote(name, started)
	ns.NoteSlowCall("minimap " .. name, started)
end
local function GiversFound(now)
	local any = false
	for _, key in ipairs(GIVER_CHECKS) do
		local ok, shown, names = false, nil, nil
		local started = ns.framePassTimes and debugprofilestop()
		-- (Questie's only with it in: ns.AddonUp, Tools/offline/noaddons.lua.)
		if ns[key] and (key ~= "QuestieMinimapRevealed" or ns.AddonUp("Questie")) then
			local kb = ns.profiling and collectgarbage("count") -- (its garbage, recordings only: run qdb57)
			ok, shown, names = pcall(ns[key], now)
			if kb then ns.ProfileAdd("minimap reveal: " .. key, 0, collectgarbage("count") - kb) end
		end
		cursor.TimeNote(key, started)
		if ok and shown then
			seenAt = now
			revealedBy, cursor.revealKind = names, cursor.GIVER_KIND[key]
			any = true
		end
	end
	return any
end
function ns.IsMinimapRevealed(now)
	-- (/cine debug questnodes: nothing reveals it meanwhile, so it can fade
	-- for the test's sweep. A node found had held it up, 2026-11-13.)
	if cursor.testing then return false end
	cursor.askedAt = now -- (ns.DotNameUnasked)
	-- (What the minimap's own timer may do till the next pass, cursor.RunDue.)
	cursor.dueSweep, cursor.dueQuest = cursor.On(), QuestReveal() and true or false
	local questie = GiversFound(now)
	-- (Nodes by the cursor sweep, quests from the quest log: both can be on.)
	if not cursor.On() and ns.db and ns.db.minimapNodesByCursor then
		cursor.Note(("off: Minimap page %s, game answers %s, client can %s"):format(tostring(ns.db.handleMinimap),
			tostring(answer.state), tostring(cursor.Can())))
	end
	if not cursor.On() then
		cursor.dueSpot = false
		cursor.ShowName(nil)
	end
	if cursor.On() then
		local started = ns.framePassTimes and debugprofilestop()
		local quests = QuestReveals(now, QuestReveal())
		cursor.TimeNote("quest areas", started)
		started = ns.framePassTimes and debugprofilestop()
		local nodesUp = cursor.Reveal(now)
		cursor.TimeNote("cursor sweep", started)
		if ns.mmRec then ns.mmRec.Reveal(questie, quests, nodesUp, revealedBy) end
		return quests or nodesUp or questie
	end
	if QuestReveal() then
		local started = ns.framePassTimes and debugprofilestop()
		local quests = QuestReveals(now, true)
		cursor.TimeNote("quest areas", started)
		if ns.mmRec then ns.mmRec.Reveal(questie, quests, nil, revealedBy) end
		return quests or questie
	end
	if not AnyReveal() then
		nodes = {}
		heldIntoFight = nil
		return questie
	end
	local fighting = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
	if fighting then
		if heldIntoFight == nil then heldIntoFight = now - seenAt < HOLD end
		if heldIntoFight then
			seenAt = now
			return true
		end
	else
		heldIntoFight = nil
	end
	-- (No new sweep in a fight: the minimap stays as the fight found it, swept
	-- again once it's over (the frames' pass comes as the fight ends). In a
	-- fight a sweep cost 0.05 ms a frame, 331 KB a second and frames of up to
	-- 17.7 ms, 30 times its garbage standing still: bench perf otherloops,
	-- run qa69e 2026-12-03. One already going finishes. ns.perfOld.fightSweep:
	-- the old way, for the bench.)
	local sweepNow = not fighting or (ns.perfOld and ns.perfOld.fightSweep)
	-- (A sweep due: started as a job, its first points next frame from its own
	-- driver, not inside the frames' pass, the rest over the frames after;
	-- what it finds counts once it's done.)
	if sweepNow and not sweepJob and now - sweptAt >= SWEEP_EVERY
		and (Minimap:GetEffectiveAlpha() < 0.99 or now - seenAt < HOLD) then
		sweptAt = now
		sweepJob = coroutine.create(Sweep)
		sweepDriver:Show()
	end
	-- (The frames' pass starts the sweeps and reads the hold: it comes again
	-- for the next sweep and the hold's end, Core.lua's ns.WakeFramesAt, not
	-- only at its safety timer. 2026-12-03.)
	if ns.WakeFramesAt then
		if sweepNow and (Minimap:GetEffectiveAlpha() < 0.99 or now - seenAt < HOLD) then
			ns.WakeFramesAt(sweptAt + SWEEP_EVERY, "end: minimap sweep due")
		end
		cursor.HoldEnd(now)
	end
	return now - seenAt < HOLD
end

-- For /cine why: whether a reveal holds the minimap up now, what the sweep
-- last found that revealed it (names, or nil), and whether it's held up
-- through a fight it was up at the start of; last, which kind of reveal
-- found them ("map" a sweep, "quest" the quest log, "giver" a nameplate's
-- quest cursor, "questie" Questie's icons).
function ns.MinimapRevealWhy(now)
	local givers = ns.QuestieMinimapOn and ns.QuestieMinimapOn()
		or ns.db and ns.db.minimapQuestGivers == true and ns.QuestGiversPossible and ns.QuestGiversPossible()
	if not (AnyReveal() or QuestReveal() or givers) or now - seenAt >= HOLD then return false end
	return true, revealedBy, heldIntoFight == true, cursor.revealKind
end

-- /cine debug nodeoffset: how far what the pretend mouse hears sits from
-- what's drawn (marks sat up and left of the veins, tested). For 20 seconds,
-- the real mouse resting on a dot: each name its tooltip gives, at the
-- middle of where it gave it. Once the mouse is off the minimap, the pretend
-- mouse's close look around each of those, and how far off what it hears is.
do
	local watcher, untilAt, heard
	local function Report()
		local any = false
		for name, list in pairs(heard) do
			any = true
			local rx, ry = 0, 0
			for i = 1, #list, 2 do rx, ry = rx + list[i], ry + list[i + 1] end
			rx, ry = rx / (#list / 2), ry / (#list / 2)
			local found, why = Locate(name, rx, ry, 40)
			local spots = type(found) == "table" and found or {}
			local best, bestD
			for _, spot in ipairs(spots) do
				local d = (spot[1] - rx) ^ 2 + (spot[2] - ry) ^ 2
				if not bestD or d < bestD then best, bestD = spot, d end
			end
			-- (Kept, to fit what's heard against what's drawn: nodeOffsetSamples; the
			-- first ones, nodeOffsets, came before Locate split pairs and aren't read.)
			if best and ns.db then
				ns.db.nodeOffsetSamples = ns.db.nodeOffsetSamples or {}
				table.insert(ns.db.nodeOffsetSamples, { drawn = { rx, ry }, heard = { best[1], best[2] },
					width = Minimap:GetWidth(), scale = Minimap:GetEffectiveScale(),
					left = Minimap:GetLeft(), bottom = Minimap:GetBottom(), height = Minimap:GetHeight() })
			end
			ns.Print(("nodeoffset: %s: your mouse got it around %.1f, %.1f (%d spots); pretend mouse %s"):format(name,
				rx, ry, #list / 2, best and ("around %.1f, %.1f: off by %.1f across, %.1f up"):format(best[1], best[2],
				best[1] - rx, best[2] - ry) or ("hears nothing there (" .. tostring(why or "no answer") .. ")")))
		end
		if not any then ns.Print("nodeoffset: your mouse got no tooltip on the minimap") end
		-- (Each axis on its own, drawn = a * heard + b, by least squares over all kept.)
		local kept = ns.db and ns.db.nodeOffsetSamples or {}
		local fits = {}
		for axis = 1, 2 do
			local n, sh, sd, shh, shd = #kept, 0, 0, 0, 0
			for _, s in ipairs(kept) do
				local h, d = s.heard[axis], s.drawn[axis]
				sh, sd, shh, shd = sh + h, sd + d, shh + h * h, shd + h * d
			end
			local den = n * shh - sh * sh
			if n >= 2 and math.abs(den) > 1e-6 then
				local a = (n * shd - sh * sd) / den
				fits[axis] = ("%.2f x heard %+.1f"):format(a, (sd - a * sh) / n)
			else
				fits[axis] = "needs samples further apart"
			end
		end
		ns.Print(("nodeoffset: %d kept; drawn across = %s, drawn up = %s; Minimap %.0f x %.0f"):format(#kept, fits[1],
			fits[2], Minimap:GetWidth() or 0, Minimap:GetHeight() or 0))
		heard = {}
	end
	function ns.NodeOffsetWatch()
		if not watcher then
			watcher = CreateFrame("Frame")
			ns.SetOnUpdate(watcher, function(self)
				local over = ns.Flag(Minimap:IsMouseOver())
				if not over and (next(heard) or GetTime() > untilAt) then
					self:Hide()
					Report()
					return
				end
				if not over then return end
				local cx, cy = GetCursorPosition()
				local scale, left, bottom = Minimap:GetEffectiveScale(), Minimap:GetLeft(), Minimap:GetBottom()
				if not (cx and scale and left and bottom) then return end
				local half = (Minimap:GetWidth() or 0) / 2
				local ux, uy = cx / scale - left - half, cy / scale - bottom - half
				local data = C_TooltipInfo and C_TooltipInfo.GetMinimapMouseover and C_TooltipInfo.GetMinimapMouseover()
				local lines = type(data) == "table" and not Secret(data) and data.lines
				for _, line in ipairs(type(lines) == "table" and not Secret(lines) and lines or {}) do
					local text = line.leftText
					if type(text) == "string" and not Secret(text) then
						local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
						for name in plain:gmatch("[^\n]+") do
							name = name:match("^%s*(.-)%s*$")
							if NODE_KINDS[ns.NodeKind(name)] then
								heard[name] = heard[name] or {}
								local list = heard[name]
								list[#list + 1], list[#list + 2] = ux, uy
							end
						end
					end
				end
			end)
		end
		untilAt, heard = GetTime() + 20, {}
		watcher:Show()
		local entry = MinimapEntry()
		ns.Print(("nodeoffset: 20 seconds: stand still, rest your mouse on a vein's dot, then move it off the minimap. " ..
			"Minimap %.0f wide, scale %.2f; faded: shrunk %s, off the screen %s"):format(Minimap:GetWidth() or 0,
			Minimap:GetEffectiveScale() or 0, tostring(entry and entry.shrunk or false),
			tostring(entry and entry.parkedFullSize or false)))
	end
end

function ns.NodeSweepReport()
	if not HasSweepApi() then return "minimap sweep: this client can't move a pretend mouse over the minimap" end
	if answer.state == "no" then
		return answer.fails >= ANSWER_TRIES
			and "minimap sweep: off this login, the game doesn't answer the pretend mouse (nothing at your arrow, 3 tries)"
			or ("minimap sweep: off, game %d and later don't answer the pretend mouse (tested)"):format(NO_ANSWER_FROM)
	end
	if not answer.state then
		ns.Print(("minimap sweep: does the game answer it? not known yet, %d of %d tries heard nothing"):format(
			answer.fails, ANSWER_TRIES))
	end
	if not last.at then return "minimap sweep: hasn't run (needs a Reveal box ticked, Minimap page)" end
	-- (Each node's place in the world should stay put as you move: if it drifts,
	-- the sums turning minimap offsets into yards are off.)
	local places = {}
	for _, node in ipairs(nodes) do
		places[#places + 1] = node.n and ("%s at %.0f N %.0f W"):format(node.name, node.n, node.w)
			or ("%s at %.0f, %.0f on the minimap (no world place)"):format(node.name, node.x, node.y)
	end
	if #places > 0 then ns.Print("nodes: " .. table.concat(places, "; ")) end
	if lastLocate then ns.Print("last close look, minimap units from the middle: " .. lastLocate) end
	if lastIcon then
		-- (The icon itself, big in the chat line, to see what the mark's badge shows.)
		ns.Print(("last mark's icon: |T%s:40:40|t %s (%s%s): %s"):format(tostring(lastIcon.icon), lastIcon.name,
			lastIcon.kind, lastIcon.gray and ", gray: other side of indoors/outdoors" or "", tostring(lastIcon.icon)))
	end
	if lastAnchor then ns.Print("last mark put back on its dot, minimap units: " .. lastAnchor) end
	local ok, radius = pcall(C_Minimap and C_Minimap.GetViewRadius or error)
	ns.Print(("minimap: view radius %s yards, width %.1f, so %s yards a unit; zoom %s"):format(tostring(ok and radius),
		Minimap:GetWidth() or 0, tostring(View()), tostring(Minimap:GetZoom())))
	return ("minimap sweep: %.1fs ago%s%s: %s; last reveal %s"):format(GetTime() - last.at,
		last.grown and ", minimap grown for it" or "",
		areaShown and ", a quest area on it (waits off the screen while faded)" or "",
		last.why and ("couldn't sweep (" .. tostring(last.why) .. ")")
			or (("%d points %d apart (over a few frames), heard %s"):format(last.probes or 0, last.step or STEP,
				last.names ~= "" and last.names or "nothing")),
		seenAt > -math.huge and ("%.1fs ago"):format(GetTime() - seenAt) or "never")
end

-- /cine debug offers: tests for finding quests on offer near you (the "!" on
-- the minimap) on WoW Forever, whose game 70862 answers the pretend mouse only
-- for where the REAL mouse is (NodeSpacesTest). So: move the faded minimap so
-- each grid point sits under your real mouse, and ask then. Tried two ways: all
-- points in one call ("same frame"), and one point a frame ("frame by frame",
-- in case the game only sees the move on the next frame), each with and
-- without the soft cursor. Then a scan of the game's functions for any that
-- name quests on offer, and what NPC nameplates say. All to the log.
do
	local OFFER_STEP = 16 -- minimap units between grid points
	local job -- the frame-by-frame run while it goes
	local function Log(text) ns.Log("offers", text) end

	-- The heard lines (text -> count, how it was heard, the line's fields), into found.
	local function Note(found, data, how)
		if Secret(data) or type(data) ~= "table" then return end
		local lines = data.lines
		if type(lines) ~= "table" or Secret(lines) then return end
		for _, line in ipairs(lines) do
			local text = line.leftText
			if type(text) == "string" and not Secret(text) then
				local entry = found[text]
				if not entry then
					local keys = {}
					for key, value in pairs(line) do
						keys[#keys + 1] = ("%s=%s"):format(tostring(key),
							Secret(value) and "secret" or type(value) == "table" and "table" or tostring(value))
					end
					table.sort(keys)
					entry = { count = 0, how = {}, fields = table.concat(keys, " ") }
					found[text] = entry
				end
				entry.count = entry.count + 1
				entry.how[how] = true
			end
		end
	end

	local function Report(label, found, points)
		local names = {}
		for text, entry in pairs(found) do
			local hows = {}
			for how in pairs(entry.how) do hows[#hows + 1] = how end
			table.sort(hows)
			names[#names + 1] = ("\"%s\" x%d [%s] {%s}"):format((text:gsub("|", "||")), entry.count,
				table.concat(hows, ","), entry.fields)
		end
		table.sort(names)
		Log(("%s: %d points, heard %s"):format(label, points, #names > 0 and table.concat(names, "; ") or "NOTHING"))
	end

	-- The grid's points (minimap units from the middle).
	local function Grid()
		local half = (Minimap:GetWidth() or 0) / 2
		local points = {}
		for x = -half, half, OFFER_STEP do
			for y = -half, half, OFFER_STEP do
				if x * x + y * y <= half * half then points[#points + 1] = { x, y } end
			end
		end
		return points
	end

	-- Puts the minimap's point dx, dy right under the real mouse; returns the
	-- mouse's screen pixels.
	local function UnderMouse(dx, dy)
		local cx, cy = GetCursorPosition()
		local s = Minimap:GetEffectiveScale()
		ns.FrameCall(Minimap, "ClearAllPoints")
		ns.FrameCall(Minimap, "SetPoint", "CENTER", UIParent, "BOTTOMLEFT", cx / s - dx, cy / s - dy)
		return cx, cy
	end

	local function Ask(found, cx, cy)
		pcall(Minimap.SetUsingSoftCursor, Minimap, true)
		Note(found, select(2, pcall(MouseoverAt, cx, cy)), "soft")
		pcall(Minimap.SetUsingSoftCursor, Minimap, false)
		Note(found, select(2, pcall(C_TooltipInfo.GetMinimapMouseover)), "plain")
	end

	-- The minimap as it is (grown to full size if faded), to put back after.
	local function Save()
		local saved = { scale = Minimap:GetScale(), points = {} }
		for i = 1, ns.NumPoints(Minimap) do saved.points[i] = { Minimap:GetPoint(i) } end
		local ok, putBack = pcall(Grow)
		saved.putBack = ok and putBack or nil
		saved.grownScale = Minimap:GetScale()
		return saved
	end
	local function Restore(saved)
		pcall(Minimap.SetUsingSoftCursor, Minimap, false)
		if saved.putBack then
			pcall(saved.putBack)
			return
		end
		ns.FrameCall(Minimap, "SetScale", saved.scale)
		if not saved.points[1] then return end -- (none read: left on its own, audit 2026-11-22)
		ns.FrameCall(Minimap, "ClearAllPoints")
		for _, p in ipairs(saved.points) do ns.FrameCall(Minimap, "SetPoint", unpack(p)) end
	end

	local function Show(v)
		if Secret(v) then return "secret" end
		if type(v) == "table" then
			local n = 0
			for _ in pairs(v) do n = n + 1 end
			return ("table of %d"):format(n)
		end
		return tostring(v)
	end

	-- What else could name quests on offer: the game's functions, and NPCs.
	local function Scan()
		local hits = {}
		for space, api in pairs(_G) do
			if type(space) == "string" and space:find("^C_") and type(api) == "table" then
				for name, fn in pairs(api) do
					if type(name) == "string" and type(fn) == "function"
						and (name:find("Avail") or name:find("Offer") or name:find("Giver") or name:find("Hub")
							or (space:find("Quest") and (name:find("Near") or name:find("POI") or name:find("Map")))) then
						hits[#hits + 1] = space .. "." .. name
					end
				end
			end
		end
		table.sort(hits)
		Log("functions: " .. (#hits > 0 and table.concat(hits, ", ") or "none"))
		local mapID = C_Map and C_Map.GetBestMapForUnit("player")
		for _, path in ipairs(hits) do
			local space, name = path:match("^(.-)%.(.+)$")
			-- (Only the ones that look like they list things for a map, and only
			-- ones that just read: Get, Is, Has, Does. Called with it.)
			if (name:find("Avail") or name:find("Offer") or name:find("Hub"))
				and (name:find("^Get") or name:find("^Is") or name:find("^Has") or name:find("^Does")) then
				local ok, a, b = pcall(_G[space][name], mapID)
				Log(("  %s(map %s): %s"):format(path, tostring(mapID),
					ok and (Show(a) .. ", " .. Show(b)) or ("error " .. tostring(a))))
			end
		end
		local npcs = 0
		for i = 1, 40 do
			local unit = "nameplate" .. i
			if UnitExists(unit) and not ns.Flag(UnitIsPlayer(unit)) then
				npcs = npcs + 1
				local related = C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest
					and select(2, pcall(C_QuestLog.UnitIsRelatedToActiveQuest, unit))
				local texts = {}
				local ok, data = pcall(C_TooltipInfo and C_TooltipInfo.GetUnit or error, unit)
				if ok and type(data) == "table" and not Secret(data) and type(data.lines) == "table" then
					for _, line in ipairs(data.lines) do
						texts[#texts + 1] = Show(line.leftText) .. "/" .. Show(line.type)
					end
				end
				Log(("  npc %s: %s, related %s, tooltip [%s]"):format(unit, Show(UnitName(unit)), Show(related),
					table.concat(texts, " | ")))
			end
		end
		if npcs == 0 then Log("  no NPC nameplates up (friendly nameplates off?)") end
	end

	local function Finish(found, points)
		Report("under the mouse, frame by frame" .. (InCombatLockdown() and " (cut short by a fight)" or ""),
			found, points)
		pcall(Scan)
		-- (Not ReloadUI here: from a timer the game blocks it, tested.)
		ns.Print("offers: done, /reload to save the log")
	end

	function ns.OffersTest()
		if job then return ns.Print("offers: already running") end
		if InCombatLockdown() then return ns.Print("offers: not in a fight") end
		if not HasSweepApi() then
			Log("this client has no pretend mouse for the minimap")
			pcall(Scan)
			return
		end
		Log(("game %s, minimap alpha %.2f, mouse %s it"):format(tostring(select(2, GetBuildInfo())),
			Minimap:GetEffectiveAlpha(), ns.Flag(Minimap:IsMouseOver()) and "on" or "off"))
		ns.minimapUnderTest = true -- (Frames.lua: the minimap under your mouse isn't hovered)
		local grid = Grid()
		-- 1. The old way, as a check: each point asked where it is (should hear nothing now).
		local saved = Save()
		local found = {}
		local ok, err = pcall(function()
			local left, bottom = Minimap:GetLeft(), Minimap:GetBottom()
			local s, half = Minimap:GetEffectiveScale(), Minimap:GetWidth() / 2
			pcall(Minimap.SetUsingSoftCursor, Minimap, true)
			for _, p in ipairs(grid) do
				Note(found, select(2, pcall(MouseoverAt, (left + half + p[1]) * s, (bottom + half + p[2]) * s)), "soft")
			end
		end)
		if not ok then Log("old way stopped: " .. tostring(err)) end
		Report("old way (point asked)", found, #grid)
		-- 2. Same frame: the minimap moved under the mouse for each point.
		found = {}
		ok, err = pcall(function()
			for _, p in ipairs(grid) do Ask(found, UnderMouse(p[1], p[2])) end
		end)
		if not ok then Log("same frame stopped: " .. tostring(err)) end
		Report("under the mouse, same frame", found, #grid)
		Restore(saved)
		-- 3. Frame by frame: moved on one frame, asked on the next.
		found = {}
		saved = Save()
		local i, moved = 0, false
		job = CreateFrame("Frame")
		local function Stop(self, why)
			self:Hide()
			job = nil
			pcall(Restore, saved)
			ns.minimapUnderTest = nil
			if why then Log("frame by frame stopped: " .. tostring(why)) end
			Finish(found, i)
		end
		ns.SetOnUpdate(job, function(self)
			-- (Any error puts the minimap back first.)
			local okStep, why = pcall(function()
				if moved then
					Ask(found, GetCursorPosition())
					moved = false
				end
			end)
			if not okStep then return Stop(self, why) end
			if i >= #grid or InCombatLockdown() then return Stop(self) end
			i = i + 1
			local okMove
			okMove, why = pcall(function()
				ns.FrameCall(Minimap, "SetScale", saved.grownScale) -- (in case the fade shrank it again)
				UnderMouse(grid[i][1], grid[i][2])
			end)
			moved = okMove
			if not okMove then return Stop(self, why) end
		end)
		ns.Print(("offers: testing %d points, about %d seconds; keep the mouse still"):format(#grid,
			math.ceil(#grid / 30) + 1))
	end
end

-- /cine debug blips [16|8|blank|off]: can the minimap's dots be drawn from a
-- picture of ours (Minimap:SetBlipTexture)? All its dots come from one grid of
-- little icons; ours is a numbered grid (Textures/BlipGrid16: 16 by 16 cells,
-- BlipGrid8: 8 by 8; our own art), so the number on the "!" says which cell
-- the game uses for quests on offer. Then only that cell could be left in, and
-- a faded minimap (its dots ignore its alpha) would show just the "!" marks.
-- 15 seconds as is, icons bigger; 15 seconds with the minimap at alpha 0; then
-- everything goes back. Run it with the minimap up (out of CineMode).
do
	local PICS = { ["16"] = "BlipGrid16", ["8"] = "BlipGrid8", blank = "BlipBlank" }
	local DEFAULT_BLIPS = "Interface\\Minimap\\ObjectIconsAtlas"
	local SHOWN, FADED = 15, 15 -- seconds of each part
	local BIG = 2 -- icon scale while it runs (the numbers are small)
	local run -- { frame, started, before } while it runs
	local function Log(text) ns.Log("blips", text) end
	local MinimapCluster = _G.MinimapCluster

	local function PutBack()
		if not run then return end
		local before = run.before
		run.frame:Hide()
		pcall(Minimap.SetBlipTexture, Minimap, before.blips)
		if Minimap.SetIconScale then
			settingIcons = true
			pcall(Minimap.SetIconScale, Minimap, iconScale)
			settingIcons = false
		end
		Minimap:SetAlpha(before.alpha)
		if MinimapCluster then MinimapCluster:SetAlpha(before.cluster) end
		run = nil
		ns.Print("blips: put back")
	end

	function ns.BlipsTest(arg)
		arg = arg or ""
		if arg:find("off") then
			if run then PutBack() else ns.Print("blips: not running") end
			return
		end
		if run then return ns.Print("blips: already running (/cine debug blips off)") end
		local methods = {}
		local index = getmetatable(Minimap) and getmetatable(Minimap).__index
		for name in pairs(type(index) == "table" and index or {}) do
			if type(name) == "string" and (name:find("Blip") or name:find("IconScale")) then methods[#methods + 1] = name end
		end
		table.sort(methods)
		local current = Minimap.GetBlipTexture and select(2, pcall(Minimap.GetBlipTexture, Minimap))
		Log(("game %s, minimap methods: %s; blip picture now %s"):format(tostring(select(2, GetBuildInfo())),
			#methods > 0 and table.concat(methods, ", ") or "none", tostring(current)))
		if not Minimap.SetBlipTexture then
			ns.Print("blips: this client has no Minimap:SetBlipTexture (in the log)")
			return
		end
		local pic = PICS[arg:match("%S+") or "16"] or PICS["16"]
		local path = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\" .. pic
		local before = {
			blips = type(current) == "string" and current ~= "" and current or DEFAULT_BLIPS,
			alpha = Minimap:GetAlpha(),
			cluster = MinimapCluster and MinimapCluster:GetAlpha() or 1,
		}
		local ok, err = pcall(Minimap.SetBlipTexture, Minimap, path)
		Log(("SetBlipTexture(%s): %s"):format(pic, ok and "ok" or ("error " .. tostring(err))))
		if not ok then return ns.Print("blips: the game refused the picture (in the log)") end
		if Minimap.SetIconScale then
			settingIcons = true
			pcall(Minimap.SetIconScale, Minimap, BIG)
			settingIcons = false
		end
		run = { frame = CreateFrame("Frame"), started = GetTime(), before = before }
		local faded = false
		ns.SetOnUpdate(run.frame, function()
			local t = GetTime() - run.started
			if t >= SHOWN + FADED then return PutBack() end
			if t >= SHOWN then
				if not faded then
					faded = true
					ns.Print("blips: minimap at alpha 0 now: do only the dots and your arrow show?")
				end
				-- (Every frame: CineMode's fade would set its own alpha back.)
				Minimap:SetAlpha(0)
				if MinimapCluster then MinimapCluster:SetAlpha(0) end
			end
		end)
		ns.Print(("blips: the minimap's dots are %s for %d seconds: what number is on the \"!\"?"):format(
			pic, SHOWN))
	end
end
