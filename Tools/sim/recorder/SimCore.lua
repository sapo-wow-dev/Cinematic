-- The simulation recorder's core (Tools/sim-plan.md): hearing every event,
-- counting them in windows, weighing what a recording would hold, snapshots
-- of the units and you (only what changed), and the game settings set, read
-- back and watched. Free of Cinematic (it only puts itself on ns): one file
-- loaded by two addons, the recorder (Tools/sim/recorder, CinematicRecorder)
-- and the dev copy's probe (CinematicDev.toc, Dev/SimProbeTest.lua,
-- /cine debug simprobe). Core.onEvent and Core.onChange hand each event and
-- each changed fact to the recorder.
local _, ns = ...

local Core = {}
ns.SimCore = Core

local select, type, tostring = select, type, tostring
local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value) or false
end
-- Text that can be a table key: a string, not a secret one. On retail an
-- event's unit argument can come secret (type() still "string"), and
-- indexing a table with it errors "cannot be indexed with secret keys"
-- (rule retail.events.secret-unit-arg; CinematicRecorder, a dungeon pull,
-- 2026-12-01).
local function Plain(value)
	return type(value) == "string" and not Secret(value)
end
Core.Secret, Core.Plain = Secret, Plain
local function Clock()
	return debugprofilestop and debugprofilestop() or 0
end

-- Listening ------------------------------------------------------------------
-- mode "all": RegisterAllEvents (way A). mode "list": each name of `list`
-- registered on its own under pcall (way B); `skip(name)` true leaves one out
-- (the combat log by name on Forever: rule forever.combatlog.cleu-forbidden).
local listener = CreateFrame("Frame")
Core.listener = listener
Core.mode = nil
Core.unknown = 0 -- (way B: names the game didn't take)
Core.readCombatLog = false -- (call the combat log's reader in its handler)
Core.onCombatLog = nil -- (function(n, info, event) for the first payloads: the probe logs them)
-- The combat log's events and the call that reads each one's payload. Forever
-- 1.60.1 (71139) has no CombatLogGetCurrentEventInfo (simprobe run 1); its
-- docs list COMBAT_LOG_EVENT_INTERNAL_UNFILTERED and
-- C_CombatLogInternal.GetCurrentEventInfo, neither marked restricted
-- (Tools/engine/api/forever.txt). C_CombatLogSecure's is HasRestrictions: not called.
local function Fn(value)
	return type(value) == "function" and value or nil
end
Core.COMBAT_LOG = {
	COMBAT_LOG_EVENT_UNFILTERED = function() return Fn(rawget(_G, "CombatLogGetCurrentEventInfo")) end,
	COMBAT_LOG_EVENT_INTERNAL_UNFILTERED = function()
		local api = rawget(_G, "C_CombatLogInternal")
		return type(api) == "table" and Fn(api.GetCurrentEventInfo) or nil
	end,
}
-- Settings written by something other than Core.Write while watching (a
-- feature of Cinematic's still running while it's paused: simprobe run 1's
-- AFK camera). name (lower) -> count.
Core.foreign = {}
Core.watchForeign = false
local ownWrites = {} -- name (lower) -> GetTime of our last write
-- The plates up now, by their unit tokens (from NAME_PLATE_UNIT_ADDED and
-- _REMOVED, so a token past nameplate40 counts too).
local plateTokens = {}

local window -- the window events count into now
local settleUntil = -1 -- (events till then count as the switch's burst)
local cvarUpdates = {} -- name (lower) -> GetTime of its last CVAR_UPDATE

local function NewWindow(name)
	return { name = name, started = GetTime(), counts = {}, burst = {}, total = 0, burstTotal = 0, bytes = 0,
		secretArgs = {}, cost = 0, combatLog = 0, combatLogSecret = 0, combatLogBy = {} }
end

-- Roughly what one event takes in a recording: its time, its name, each
-- argument as text (a secret one as one mark), separators.
local function EventBytes(event, ...)
	local bytes = 8 + #event
	local secrets = 0
	for i = 1, select("#", ...) do
		local value = select(i, ...)
		if Secret(value) then
			bytes, secrets = bytes + 2, secrets + 1
		elseif value == nil then
			bytes = bytes + 2
		else
			bytes = bytes + #tostring(value) + 1
		end
	end
	return bytes, secrets
end

local combatLogSeen = 0
listener:SetScript("OnEvent", function(_, event, ...)
	local started = Clock()
	if event == "CVAR_UPDATE" then
		local name = ...
		if Plain(name) then
			local key = name:lower()
			cvarUpdates[key] = GetTime()
			if Core.watchForeign and not (ownWrites[key] and GetTime() - ownWrites[key] < 1) then
				Core.foreign[key] = (Core.foreign[key] or 0) + 1
			end
		end
	elseif event == "NAME_PLATE_UNIT_ADDED" then
		local unit = ...
		if Plain(unit) then
			plateTokens[unit] = true
			if next(Core.poolFrames) then Core.PoolTook(unit) end
		end
	elseif event == "NAME_PLATE_UNIT_REMOVED" then
		local unit = ...
		if Plain(unit) then plateTokens[unit] = nil end
	end
	-- The combat log's payload, read in its own handler (the only time the
	-- reader answers): { ok, fields... }.
	local info
	local reader = Core.COMBAT_LOG[event] and Core.COMBAT_LOG[event]()
	if reader and Core.readCombatLog then
		info = { pcall(reader) }
		combatLogSeen = combatLogSeen + 1
		if Core.onCombatLog and combatLogSeen <= 5 then Core.onCombatLog(combatLogSeen, info, event) end
	end
	local w = window
	if w then
		local bytes, secrets = EventBytes(event, ...)
		if GetTime() < settleUntil then
			w.burst[event] = (w.burst[event] or 0) + 1
			w.burstTotal = w.burstTotal + 1
		else
			w.counts[event] = (w.counts[event] or 0) + 1
			w.total = w.total + 1
		end
		w.bytes = w.bytes + bytes
		if secrets > 0 then w.secretArgs[event] = (w.secretArgs[event] or 0) + 1 end
		if info then
			w.combatLog = w.combatLog + 1
			w.combatLogBy[event] = (w.combatLogBy[event] or 0) + 1
			local anySecret = false
			for i = 2, #info do
				if Secret(info[i]) then anySecret = true break end
			end
			if anySecret then w.combatLogSecret = w.combatLogSecret + 1 end
			w.bytes = w.bytes + 12 * (#info - 1) -- (about a dozen bytes a field)
		end
	end
	if Core.onEvent then Core.onEvent(event, info, ...) end
	if w then w.cost = w.cost + (Clock() - started) end
end)

function Core.Listen(mode, list, skip)
	listener:UnregisterAllEvents()
	Core.mode, Core.unknown, Core.registered = mode, 0, 0
	if mode == "all" then
		listener:RegisterAllEvents()
		return true
	end
	for _, name in ipairs(list or {}) do
		if not (skip and skip(name)) then
			if pcall(listener.RegisterEvent, listener, name) then
				Core.registered = Core.registered + 1
			else
				Core.unknown = Core.unknown + 1
			end
		end
	end
	-- (CVAR_UPDATE always: the settings watch reads it.)
	pcall(listener.RegisterEvent, listener, "CVAR_UPDATE")
	return true
end

function Core.Stop()
	listener:UnregisterAllEvents()
	Core.mode = nil
	window = nil
end

-- A new counting window; gives back the one it ends (with ended and seconds).
function Core.Window(name, settle)
	local was = window
	if was then
		was.ended = GetTime()
		was.seconds = was.ended - was.started
	end
	window = name and NewWindow(name) or nil
	settleUntil = settle and GetTime() + settle or -1
	return was
end

-- Was this setting's last write ours (Core.Write, within a second)?
function Core.OwnWrite(name)
	local at = ownWrites[tostring(name):lower()]
	return at ~= nil and GetTime() - at < 1
end

function Core.CVarUpdatedSince(name, since)
	local at = cvarUpdates[name:lower()]
	return at ~= nil and at >= since
end

-- Game settings ---------------------------------------------------------------
local function GetValue(name)
	local get = C_CVar and C_CVar.GetCVar or GetCVar
	local ok, value = pcall(get, name)
	if ok then return value end
end
Core.Read = GetValue

-- Writes one; gives back whether the call went, its error, and what reads back.
function Core.Write(name, value)
	local set = C_CVar and C_CVar.SetCVar or SetCVar
	ownWrites[name:lower()] = GetTime()
	local ok, err = pcall(set, name, tostring(value))
	return ok, (not ok) and err or nil, GetValue(name)
end

-- Same value? (the game hands numbers back as text, "1.000" for "1")
function Core.Same(a, b)
	if a == nil or b == nil then return a == b end
	a, b = tostring(a), tostring(b)
	if a == b then return true end
	local x, y = tonumber(a), tonumber(b)
	return x ~= nil and y ~= nil and math.abs(x - y) < 1e-4
end

-- Snapshots --------------------------------------------------------------------
-- What a recording's snapshots hold: each unit's facts as text ("?" a
-- secret, "!" a read that errored, "nil"), only the ones changed since the
-- last look; each change goes to Core.onChange(unit, field, text). The field
-- names are the replay bench's (Tools/sim/bench.lua: guid, name, hp...).
-- Gives the bytes this look adds.
local seen = {}
local READS = {
	{ "guid", "UnitGUID" }, { "name", "UnitName" }, { "level", "UnitLevel" },
	{ "hp", "UnitHealth" }, { "hpmax", "UnitHealthMax" }, { "power", "UnitPower" }, { "powermax", "UnitPowerMax" },
	{ "combat", "UnitAffectingCombat" }, { "dead", "UnitIsDeadOrGhost" }, { "isplayer", "UnitIsPlayer" },
	{ "cast", "UnitCastingInfo" }, { "chan", "UnitChannelInfo" },
	-- (How Cinematic sorts a plate, Effects.lua PlateKind and the plate rows:
	-- without them the bench's stub said yes to both of the first two, and a
	-- hostile mob read as a friendly player's minion, qc9ec.)
	{ "friend", function(unit) return UnitIsFriend("player", unit) end },
	{ "controlled", "UnitPlayerControlled" },
	{ "canattack", function(unit) return UnitCanAttack("player", unit) end },
	{ "classification", "UnitClassification" }, { "tapdenied", "UnitIsTapDenied" },
	-- (Its cursor, the quest giver look: Visions/QuestGlow.lua reads it from
	-- every NPC plate, and the bench, with none, never did that work: 9.4 KB
	-- a second of the game's garbage standing still, q3bc7.)
	{ "cursorAtlas", function(unit) return Core.UnitCursor(unit, "atlas") end },
	{ "cursorFile", function(unit) return Core.UnitCursor(unit, "file") end },
	-- (Its plate's alpha as shown, to 0.01: which plates the game had faded,
	-- Cinematic's or the game's own fade; for "player", the personal plate's,
	-- nil with none. q219d's game kept faded plates every frame while the
	-- bench faded none, and nothing recorded said which.)
	{ "plateAlpha", function(unit) return Core.PlateAlpha(unit) end },
	-- (Its range answers for your ranged spells, and its interact distances
	-- out of fights: Cinematic's Nearby enemies row and range looks read
	-- them. Before, the bench answered none: qe972's Enemies in yd fade.)
	{ "inRange", function(unit) return Core.UnitInRange(unit) end },
	{ "interact2", function(unit) return Core.UnitInteract(unit, 2) end },
	{ "interact4", function(unit) return Core.UnitInteract(unit, 4) end },
	-- (Its raid marker, 1-8, nil with none: Effects.lua's KeepRaidMarker
	-- builds a kept marker on a marked plate. The bench, with none written,
	-- had to assume no unit was marked, here-1203-0524.)
	{ "raidTarget", "GetRaidTargetIndex" },
	-- (Its tooltip's second line, an NPC's title as Plates/PlateGuild.lua
	-- NPCTitle reads it: read once per GUID, Core.TipLine2. The bench's
	-- C_TooltipInfo was a stub: no NPC had a title.)
	{ "tipLine2", function(unit) return Core.TipLine2(unit) end },
}
-- A unit's tooltip line 2 (C_TooltipInfo.GetUnit's lines[2].leftText), read
-- once per GUID (a table each read, and a title doesn't change): "" with no
-- second line, nil with no tooltip data or for players and the units players
-- control (NPCTitle never asks for theirs; a pet's line 2 is its owner's
-- name). Tabs and line breaks made spaces (the stream's line is tab-split).
local tipLines = {}
function Core.TipLine2(unit)
	if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return nil end
	local okPlayer, player = pcall(UnitIsPlayer, unit)
	local okControlled, controlled = pcall(UnitPlayerControlled, unit)
	if not okPlayer or Secret(player) or player or not okControlled or Secret(controlled) or controlled then return nil end
	local guid = UnitGUID(unit)
	if not Plain(guid) or guid == nil then return nil end
	local kept = tipLines[guid]
	if kept ~= nil then return kept end
	local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end -- (not ready: asked again)
	local line = data.lines[2]
	local text = type(line) == "table" and line.leftText or nil
	if Secret(text) then return text end -- (written "?", asked again)
	text = type(text) == "string" and text:gsub("[\t\r\n]", " ") or ""
	tipLines[guid] = text
	return text
end

function Core.PlateAlpha(unit)
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
	local frame = plate and plate.UnitFrame
	if not (frame and frame.GetAlpha) then return nil end
	local alpha = frame:GetAlpha()
	if Secret(alpha) or type(alpha) ~= "number" then return alpha end
	return math.floor(alpha * 100 + 0.5) / 100
end
-- What SetUnitCursorTexture puts on a texture for a unit: its atlas or its
-- file (which), nil with no cursor.
local cursorProbe
function Core.UnitCursor(unit, which)
	if not SetUnitCursorTexture then return nil end
	if not cursorProbe then cursorProbe = CreateFrame("Frame"):CreateTexture() end
	cursorProbe:SetTexture(nil)
	if not SetUnitCursorTexture(cursorProbe, unit, nil, true) then return nil end
	if which == "atlas" then
		return cursorProbe.GetAtlas and cursorProbe:GetAtlas() or nil
	end
	return cursorProbe:GetTexture()
end
-- You (unit "player"), the bench's player fields.
local YOU = {
	{ "speed", function() return GetUnitSpeed and math.floor(GetUnitSpeed("player") * 10 + 0.5) / 10 end },
	{ "mounted", "IsMounted" }, { "mouselook", "IsMouselooking" }, { "falling", "IsFalling" },
	{ "flying", "IsFlying" }, { "swimming", "IsSwimming" }, { "resting", "IsResting" }, { "indoors", "IsIndoors" },
	{ "stealthed", "IsStealthed" }, { "taxi", function() return UnitOnTaxi and UnitOnTaxi("player") end },
	{ "facing", function() return GetPlayerFacing and GetPlayerFacing() and math.floor(GetPlayerFacing() * 100) / 100 end },
	{ "zone", "GetRealZoneText" }, { "subzone", "GetSubZoneText" },
	-- (The chat input box open: Cinematic runs its frames pass every other
	-- tick then. The calibration's city minute had it open for most of it,
	-- 709 of the game's passes, and the bench, not knowing, ran 1.5 a second
	-- against 13.4, 2026-12-01.)
	{ "chat", function() return ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() ~= nil end },
}
local function Text(value)
	if Secret(value) then return "?" end
	return tostring(value)
end
local function Call(fn, ...)
	if type(fn) == "string" then fn = _G[fn] end
	if type(fn) ~= "function" then return true, nil end
	return pcall(fn, ...)
end
local function Change(was, unit, field, text)
	if was[field] == text then return 0 end
	was[field] = text
	if Core.onChange then Core.onChange(unit, field, text) end
	return #unit + #field + #text + 3
end
local function LookUnit(unit)
	if not Plain(unit) then return 0 end -- (a secret unit token: can't be a key, can't be looked at)
	local bytes = 0
	local was = seen[unit] or {}
	seen[unit] = was
	if not UnitExists(unit) then
		if was.exists == "true" then
			wipe(was)
			bytes = Change(was, unit, "exists", "false")
		end
		return bytes
	end
	bytes = bytes + Change(was, unit, "exists", "true")
	for _, read in ipairs(READS) do
		local ok, value = Call(read[2], unit)
		bytes = bytes + Change(was, unit, read[1], ok and Text(value) or "!")
	end
	if unit ~= "player" then
		local ok, value = Call("UnitReaction", "player", unit)
		bytes = bytes + Change(was, unit, "reaction", ok and Text(value) or "!")
	else
		for _, read in ipairs(YOU) do
			local ok, value = Call(read[2], "player")
			bytes = bytes + Change(was, unit, read[1], ok and Text(value) or "!")
		end
	end
	return bytes
end
-- One unit looked at now (the recorder, before an event about it is written).
Core.LookUnit = LookUnit

-- The game's widget sets as UI/Tracking.lua's prey check walks them (its
-- WIDGET_SETS), as "widgets" facts, looked at once a second (that check's
-- pace): each set's field (named after its call) "<setID>:<widgetID>/<type>
-- [/<shown>],..." ("?" a secret; shown, the widget's shownState, only for a
-- prey type's widget, from its own info call); preyQuest,
-- C_QuestLog.GetActivePreyQuest's answer; preyTypes,
-- Enum.UIWidgetVisualizationType's entries whose names say Prey,
-- "Name=31,...". The bench's C_UIWidgetManager was its stub: the frames
-- pass's death and minimap part made no garbage on the bench, 5.07 KB a call
-- in the game (here-1203-0524).
Core.WIDGET_SETS = { "GetTopCenterWidgetSetID", "GetPowerBarWidgetSetID", "GetBelowMinimapWidgetSetID",
	"GetObjectiveTrackerWidgetSetID" }
local widgetsWas, widgetsAt = {}, -10
local function PreyTypes()
	local kinds = Enum and Enum.UIWidgetVisualizationType
	local out, names = {}, {}
	if type(kinds) ~= "table" then return out, "" end
	for name, value in pairs(kinds) do
		if type(name) == "string" and name:lower():find("prey") then
			out[value] = name
			names[#names + 1] = name .. "=" .. tostring(value)
		end
	end
	table.sort(names)
	return out, table.concat(names, ",")
end
function Core.LookWidgets(force)
	local now = GetTime()
	if not force and now - widgetsAt < 1 then return 0 end
	widgetsAt = now
	local manager = C_UIWidgetManager
	if type(manager) ~= "table" or not manager.GetAllWidgetsBySetID then return 0 end
	local prey, names = PreyTypes()
	local bytes = Change(widgetsWas, "widgets", "preyTypes", names)
	local okQuest, quest = Call(C_QuestLog and C_QuestLog.GetActivePreyQuest)
	bytes = bytes + Change(widgetsWas, "widgets", "preyQuest", okQuest and Text(quest) or "!")
	for _, setCall in ipairs(Core.WIDGET_SETS) do
		local okSet, setID = Call(manager[setCall])
		local text
		if not okSet then
			text = "!"
		elseif Secret(setID) then
			text = "?"
		elseif type(setID) ~= "number" then
			text = "nil"
		else
			local list = {}
			local ok, widgets = pcall(manager.GetAllWidgetsBySetID, setID)
			for _, widget in ipairs(ok and type(widgets) == "table" and widgets or {}) do
				local id, kind = widget.widgetID, widget.widgetType
				local entry = Text(id) .. "/" .. Text(kind)
				local typeName = not Secret(kind) and prey[kind]
				local info = typeName and manager["Get" .. typeName .. "WidgetVisualizationInfo"]
				if info then
					local okInfo, got = pcall(info, id)
					local state = okInfo and type(got) == "table" and got.shownState
					entry = entry .. "/" .. (Secret(state) and "?" or state == nil and "nil" or tostring(state))
				end
				list[#list + 1] = entry
			end
			text = tostring(setID) .. ":" .. table.concat(list, ",")
		end
		bytes = bytes + Change(widgetsWas, "widgets", setCall, text)
	end
	if window then window.bytes = window.bytes + bytes end
	return bytes
end

-- Each quest's progress, as "quest:<id>" facts: objectives, each objective's
-- count (numFulfilled) joined "2,0,5"; percent, its progress bar's where the
-- client has one. Written as they change, before a quest event (the bench's
-- quest log moves on with them: Tools/sim/questsauras.lua). Cinematic's "Show
-- just that quest" reveals a quest whose counts went up after a quest log
-- update; with the start's snapshot alone the bench never saw one move on
-- (the game's fight minute: 3.7 quest focus walks a second, none on the
-- bench, qfa46, 2026-12-02).
Core.QUEST_EVENTS = { QUEST_LOG_UPDATE = true, QUEST_WATCH_UPDATE = true, UNIT_QUEST_LOG_CHANGED = true }
function Core.LookQuests()
	local Q = C_QuestLog
	if type(Q) ~= "table" or not (Q.GetNumQuestLogEntries and Q.GetInfo and Q.GetQuestObjectives) then return 0 end
	local ok, n = pcall(Q.GetNumQuestLogEntries)
	if not ok or type(n) ~= "number" or Secret(n) then return 0 end
	local bytes = 0
	for i = 1, math.min(n, 120) do
		local okInfo, info = pcall(Q.GetInfo, i)
		local id = okInfo and type(info) == "table" and not info.isHeader and info.questID
		if type(id) == "number" and not Secret(id) then
			local unit = "quest:" .. id
			local was = seen[unit] or {}
			seen[unit] = was
			local okList, list = pcall(Q.GetQuestObjectives, id)
			if okList and type(list) == "table" then
				local counts = {}
				for k, objective in ipairs(list) do
					local count = type(objective) == "table" and objective.numFulfilled
					counts[k] = (type(count) == "number" and not Secret(count)) and tostring(count) or "?"
				end
				bytes = bytes + Change(was, unit, "objectives", table.concat(counts, ","))
			end
			if GetQuestProgressBarPercent then
				local okPct, pct = pcall(GetQuestProgressBarPercent, id)
				if okPct and type(pct) == "number" then bytes = bytes + Change(was, unit, "percent", Text(pct)) end
			end
		end
	end
	return bytes
end

-- The cursor, in whole pixels ("x,y"): the bench's state.cursor.
local cursorWas = {}
function Core.LookCursor()
	if not GetCursorPosition then return 0 end
	local x, y = GetCursorPosition()
	local bytes = Change(cursorWas, "cursor", "xy", ("%d,%d"):format(tonumber(x) or 0, tonumber(y) or 0))
	-- What the mouse is over: "none", "world" (WorldFrame) or a frame's path
	-- ("?" one with none): the bench's mouse focus.
	local focus
	if GetMouseFoci then
		local ok, foci = pcall(GetMouseFoci)
		focus = ok and type(foci) == "table" and foci[1] or nil
	elseif GetMouseFocus then
		focus = GetMouseFocus()
	end
	local text
	if focus == nil then
		text = "none"
	elseif Secret(focus) then
		text = "?"
	elseif focus == WorldFrame then
		text = "world"
	else
		-- (Core's, set further down this file.)
		local s = Core.Streaming and Core.Streaming()
		text = (s and s.paths and s.paths[focus]) or Core.FramePath(focus) or "?"
	end
	return bytes + Change(cursorWas, "cursor", "focus", text)
end
-- Gives the bytes this look adds, the plates looked at (by token), the
-- game's own plate count (C_NamePlate.GetNamePlates) and the highest
-- nameplateN seen.
function Core.Snapshot()
	local started = Clock()
	local bytes, units, highest = 0, 0, 0
	for _, unit in ipairs({ "player", "target", "focus", "mouseover", "pet" }) do
		bytes = bytes + LookUnit(unit)
	end
	-- (Tokens up before listening started: nameplate1-40 looked at once.)
	for i = 1, 40 do
		if UnitExists("nameplate" .. i) then plateTokens["nameplate" .. i] = true end
	end
	for unit in pairs(plateTokens) do
		if UnitExists(unit) then
			units = units + 1
			local n = tonumber(unit:match("^nameplate(%d+)$"))
			if n and n > highest then highest = n end
		else
			plateTokens[unit] = nil
		end
		bytes = bytes + LookUnit(unit)
	end
	for unit in pairs(seen) do
		if unit:find("^nameplate") and not plateTokens[unit] then bytes = bytes + LookUnit(unit) end
	end
	local game
	if C_NamePlate and C_NamePlate.GetNamePlates then
		local ok, list = pcall(C_NamePlate.GetNamePlates)
		if ok and type(list) == "table" then game = #list end
	end
	if window then
		window.bytes = window.bytes + bytes
		window.cost = window.cost + (Clock() - started)
	end
	return bytes, units, game, highest
end
function Core.ForgetSnapshots()
	wipe(seen)
	wipe(cursorWas)
	wipe(widgetsWas)
	widgetsAt = -10
end

-- The game's frames ------------------------------------------------------------
-- What the replay bench stands in for the game's own UI (Tools/sim-plan.md
-- part 6): the frames Cinematic fades (and their parents, and the status
-- bars inside them), mapped once at a stream's start, and the game's own
-- calls on them, and on the global functions Cinematic hooks, written as the
-- stream goes. A frame's path is its GetDebugName(true) (parent keys:
-- "PlayerFrame.healthbar"); an unnamed one's carries its address, unique for
-- the session.
local function FramePath(frame)
	if type(frame) ~= "table" or Secret(frame) or type(frame.GetDebugName) ~= "function" then return nil end
	local ok, path = pcall(frame.GetDebugName, frame, true)
	if ok and Plain(path) and path ~= "" then return path end
end
Core.FramePath = FramePath

-- A path back to its frame: the global, then each parent key ("PlayerFrame.
-- healthbar"). nil when a step isn't there (an unnamed frame's address).
function Core.FindFrame(path)
	local frame
	for key in tostring(path):gmatch("[^.]+") do
		if frame == nil then
			frame = rawget(_G, key)
		elseif type(frame) == "table" then
			frame = rawget(frame, key)
		end
		if type(frame) ~= "table" then return nil end
	end
	return frame
end

-- Who called the hooked method or function: true when it's Cinematic's own
-- code (the dev copy's or the release's, not the recorder), which the bench
-- runs itself on the replay. Only the direct caller counts: the game's code
-- that Cinematic started (a fade it asked for) is the game's, the bench
-- doesn't run it. nil when the game won't say: debugstack() comes back
-- secret inside the game's secret work (engine rule
-- forever.debugstack.secret-in-hook; known error debugstack-secret,
-- simcalibrate step 2, 2026-12-01), and a secret string can't be read.
local function OwnCall()
	if not debugstack then return false end
	local stack = debugstack(3, 6, 0)
	if Secret(stack) then return nil end
	if type(stack) ~= "string" then return false end
	for line in stack:gmatch("[^\n]+") do
		if not line:find("SimCore%.lua") and not line:find("^%[C%]") and not line:find("%[C%]:") then
			local own = line:find("AddOns[/\\]Cinematic[/\\]") or line:find("AddOns[/\\]CinematicDev[/\\]")
			return own ~= nil
		end
	end
	return false
end
Core.OwnCall = OwnCall

local function Number(value)
	if Secret(value) then return "?" end
	value = tonumber(value)
	return value and ("%.1f"):format(value) or "x"
end

-- The map: each frame's kind, name, parent (its path), shown, alpha, rect
-- ("left,bottom,width,height", the frame's own units), effective scale, and
-- whether it has an OnUpdate. paths[frame] = path. Roots and their parents up
-- to UIParent; under a root, its status bars (depth 4).
local MAP_DEPTH = 4
-- A game table's plain values (a table field left out), a secret one "?":
-- what the bench answers the game's questions with (quest info, auras, a
-- cooldown icon's info, a spell's cooldown).
local function Plainly(t)
	local out = {}
	for k, v in pairs(t) do
		local kind = type(v)
		if Plain(k) and (kind == "number" or kind == "string" or kind == "boolean") then
			out[k] = Secret(v) and "?" or v
		end
	end
	return out
end
-- (shortcutDepth: how far shortcut fields are followed, 2 by default; a
-- nameplate's parts sit one deeper, plate.UnitFrame.healthBar.)
function Core.MapFrames(roots, shortcutDepth)
	local map, paths = {}, {}
	local function Add(frame)
		if type(frame) ~= "table" or paths[frame] then return paths[frame] end
		local path = FramePath(frame)
		if not path then return nil end
		paths[frame] = path
		local info = { path = path }
		map[path] = info
		local function Get(method, ...)
			local fn = frame[method]
			if type(fn) ~= "function" then return nil end
			local ok, a, b, c, d = pcall(fn, frame, ...)
			if ok then return a, b, c, d end
		end
		info.kind = Text(Get("GetObjectType"))
		local name = Get("GetName")
		info.name = Plain(name) and name or nil
		info.shown = Text(Get("IsShown"))
		info.alpha = Number(Get("GetAlpha"))
		info.scale = Number(Get("GetEffectiveScale"))
		local l, b, w, h = Get("GetRect")
		info.rect = ("%s,%s,%s,%s"):format(Number(l), Number(b), Number(w), Number(h))
		info.onUpdate = Get("GetScript", "OnUpdate") ~= nil and "true" or "false"
		info.onEvent = Get("GetScript", "OnEvent") ~= nil and "true" or "false"
		info.mouse = Text(Get("IsMouseEnabled"))
		-- (The unit a unit frame shows, its .unit: Cinematic reads it, and
		-- without it every bar set re-dressed the frame on the bench, qb238.)
		local okUnit, unit = pcall(function() return rawget(frame, "unit") end)
		if okUnit and Plain(unit) and unit ~= "" then info.unit = unit end
		-- (A status bar's color, value and range as it starts: the bench's
		-- stand-in starts from them. "?" a secret one.)
		if info.kind == "StatusBar" then
			local function Fine(v) -- (colors to 3 places: 0.55 isn't 0.6)
				if Secret(v) then return "?" end
				v = tonumber(v)
				return v and ("%.3f"):format(v) or "x"
			end
			local r, g, b, a = Get("GetStatusBarColor")
			info.color = ("%s,%s,%s,%s"):format(Fine(r), Fine(g), Fine(b), Fine(a))
			info.value = Number(Get("GetValue"))
			local low, high = Get("GetMinMaxValues")
			info.range = ("%s,%s"):format(Number(low), Number(high))
		end
		local parent = Get("GetParent")
		if parent and parent ~= UIParent and parent ~= WorldFrame then info.parent = Add(parent) end
		return path
	end
	local function Bars(frame, depth)
		if depth > MAP_DEPTH or type(frame.GetChildren) ~= "function" then return end
		local ok, kids = pcall(function() return { frame:GetChildren() } end)
		if not ok then return end
		for _, kid in ipairs(kids) do
			local okKind, kind = pcall(kid.GetObjectType, kid)
			if okKind and kind == "StatusBar" then Add(kid) end
			Bars(kid, depth + 1)
		end
	end
	-- A frame's shortcut fields: its own keys whose value is another of the
	-- game's objects (PlayerFrame.healthbar, .manabar, .name, .portrait: the
	-- game sets them, and Cinematic finds a frame's parts by them,
	-- Style/UnitStyle.lua Parts). Each target mapped too (textures and texts
	-- as well), and written "key=path|key=path"; a frame found by one has its
	-- own read in turn (TargetFrame.totFrame's bars), to SHORTCUT_DEPTH.
	local SHORTCUT_DEPTH, SHORTCUT_MAX = shortcutDepth or 2, 60
	-- (Not a field pointing up, at its parent or the screen's frames: those
	-- aren't its parts, and UIParent mapped made the bench parent it to itself.)
	local function Shortcuts(frame, depth)
		local path = paths[frame]
		if not path or depth > SHORTCUT_DEPTH or map[path].keys then return end
		local list, found = {}, {}
		local okParent, parent = pcall(frame.GetParent, frame)
		if not okParent then parent = nil end
		local ok = pcall(function()
			for key, value in pairs(frame) do
				if #list >= SHORTCUT_MAX then break end
				if type(key) == "string" and not Secret(key) and key:find("^[%a][%w_]*$") and type(value) == "table"
					and not Secret(value) and value ~= frame and value ~= parent and value ~= UIParent
					and value ~= WorldFrame and type(value.GetObjectType) == "function"
					and type(value.GetDebugName) == "function" then
					local target = Add(value)
					if target then
						list[#list + 1] = key .. "=" .. target
						found[#found + 1] = value
					end
				end
			end
		end)
		if not ok then return end
		table.sort(list)
		map[path].keys = table.concat(list, "|")
		for _, value in ipairs(found) do
			local okKind, kind = pcall(value.GetObjectType, value)
			if okKind and kind ~= "Texture" and kind ~= "FontString" then Shortcuts(value, depth + 1) end
		end
	end
	-- The Cooldown Manager's icons under its bars (to ICON_DEPTH): each one
	-- with what Cinematic reads from it (its cooldown ID, spell, whether its
	-- spell is the buff's, the Cooldown Manager's info for it), and its
	-- cooldown swipes. Cinematic walks them several times a second (Frames.lua
	-- EachCooldownIcon); the map held the bars only, and that work, a quarter
	-- of the game's garbage standing still, never ran on the bench (qdb57).
	local ICON_DEPTH, ICONS_MAX = 3, 120
	local icons = 0
	-- (Each icon's plain fields Cinematic reads too: its buff's aura, its
	-- place in the bar, whether its cooldown is a real one, and the aura data
	-- the game keeps on it. The drain ring skipped every icon with no
	-- auraInstanceID: q4f46's bench did none of its work.)
	local ICON_FIELDS = { "auraInstanceID", "auraDataUnit", "layoutIndex", "isOnActualCooldown", "hideWhenInactive" }
	-- (The bars' active icons, as their pools list them: Cinematic's walk of
	-- every icon goes by the pool, itemFramePool:EnumerateActive.)
	local active = {}
	local function Pool(viewer, path)
		local ok = pcall(function()
			local pool = viewer.itemFramePool
			if type(pool) == "table" and type(pool.EnumerateActive) == "function" then
				for item in pool:EnumerateActive() do active[item] = path end
			end
		end)
		return ok
	end
	-- (One icon, or its swipe, kind "Cooldown": mapped; an icon's facts once.)
	local function Icon(kid, kind, cooldownID)
		local path = Add(kid)
		local info = path and map[path]
		if not info or kind == "Cooldown" or info.cooldownID then return end
		icons = icons + 1
		info.cooldownID = cooldownID
		local okSpell, spellID = pcall(function() return kid.GetSpellID and kid:GetSpellID() end)
		if okSpell and type(spellID) == "number" and not Secret(spellID) then info.spellID = spellID end
		local okAura, fromAura = pcall(function() return rawget(kid, "wasSetFromAura") end)
		if okAura and fromAura ~= nil then info.fromAura = Secret(fromAura) and "?" or tostring(fromAura) end
		local okInfo, cooldownInfo = pcall(function() return kid.GetCooldownInfo and kid:GetCooldownInfo() end)
		if okInfo and type(cooldownInfo) == "table" and not Secret(cooldownInfo) then
			info.cooldownInfo = Plainly(cooldownInfo)
		end
		for _, field in ipairs(ICON_FIELDS) do
			local okField, value = pcall(rawget, kid, field)
			local kindOf = okField and type(value)
			if kindOf == "number" or kindOf == "string" or kindOf == "boolean" then
				info["icon_" .. field] = Secret(value) and "?" or value
			end
		end
		local okData, data = pcall(rawget, kid, "auraDataCached")
		if okData and type(data) == "table" and not Secret(data) then info.auraDataCached = Plainly(data) end
		if active[kid] then info.activeIn = active[kid] end
	end
	local function IconID(kid)
		local okID, cooldownID = pcall(function() return rawget(kid, "cooldownID") end)
		cooldownID = okID and cooldownID or nil
		if type(cooldownID) == "number" and not Secret(cooldownID) then return cooldownID end
	end
	local function Icons(frame, depth)
		if depth > ICON_DEPTH or icons >= ICONS_MAX or type(frame.GetChildren) ~= "function" then return end
		local ok, kids = pcall(function() return { frame:GetChildren() } end)
		if not ok then return end
		for _, kid in ipairs(kids) do
			local okKind, kind = pcall(kid.GetObjectType, kid)
			local cooldownID = IconID(kid)
			if okKind and (kind == "Cooldown" or cooldownID) then Icon(kid, kind, cooldownID) end
			if okKind and kind ~= "Cooldown" then Icons(kid, depth + 1) end
		end
	end
	for _, frame in ipairs(roots) do
		local path = Add(frame)
		if path then
			map[path].root = "true"
			Bars(frame, 1)
			Shortcuts(frame, 1)
			local okName, name = pcall(frame.GetName, frame)
			if okName and Plain(name) and Core.COOLDOWN_VIEWERS[name] then
				Pool(frame, path)
				Icons(frame, 1)
				-- (A pooled icon the walk didn't reach: recorded too, with its swipe.)
				for item, bar in pairs(active) do
					local cooldownID = bar == path and icons < ICONS_MAX and IconID(item)
					if cooldownID then
						Icon(item, "Frame", cooldownID)
						pcall(function()
							local swipe = rawget(item, "Cooldown")
							if type(swipe) == "table" then Add(swipe) end
						end)
					end
				end
			end
		end
	end
	return map, paths
end
-- UIParent's children: total, how many it has in all (Cinematic's own among
-- them), and frames, the ones the map doesn't have, each { name (nil
-- unnamed), kind, shown, kids, regions }. The bench pads UIParent's children
-- up to the total from them, so a walk of UIParent's children (Cinematic's
-- frame scan, twice a round) is as long as the game's. With the map's frames
-- alone it was a quarter: 2.2 KB a round against the game's 8.6 (perf step
-- 14 partsplit, q844a, 2026-12-02).
function Core.TopLevel(paths)
	local out = { total = 0, frames = {} }
	if not (UIParent and UIParent.GetChildren) then return out end
	local ok, kids = pcall(function() return { UIParent:GetChildren() } end)
	if not ok then return out end
	out.total = #kids
	for _, kid in ipairs(kids) do
		if not (paths and paths[kid]) and not Secret(kid) then
			local entry = {}
			local function Get(method)
				local fn = kid[method]
				if type(fn) ~= "function" then return nil end
				local okGet, value = pcall(fn, kid)
				if okGet and not Secret(value) then return value end
			end
			local name = Get("GetName")
			entry.name = Plain(name) and name or nil
			entry.kind = Get("GetObjectType")
			entry.shown = Get("IsShown") and true or false
			entry.kids = Get("GetNumChildren") or 0
			entry.regions = Get("GetNumRegions") or 0
			out.frames[#out.frames + 1] = entry
		end
	end
	return out
end
Core.COOLDOWN_VIEWERS = { EssentialCooldownViewer = true, UtilityCooldownViewer = true, BuffIconCooldownViewer = true,
	BuffBarCooldownViewer = true }

-- Each spell the Cooldown Manager's icons show (map entries' spellID and
-- their info's spellID and overrideSpellID), with the game's answers about
-- it: its cooldown (startIn: seconds from now it started, the bench's clock
-- puts it back), charges, power costs, usable, name, base cooldown.
-- { [spell ID] = facts }.
-- Your spellbook's active spells in order, and your action bars' spells by
-- slot: Frames.lua Spells() and FindRangeSpells' ways of reading them.
Core.RANGE_IDS_MAX = 40
function Core.PlayerSpells()
	local book, slots = {}, {}
	pcall(function()
		if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
			local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
			for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
				local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
				if info then
					for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
						local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
						local id = item and not item.isPassive and (item.spellID or item.actionID)
						if type(id) == "number" and not Secret(id) then book[#book + 1] = id end
					end
				end
			end
		end
	end)
	if GetActionInfo then
		for slot = 1, 180 do
			local ok, kind, id = pcall(GetActionInfo, slot)
			if ok and kind == "spell" and type(id) == "number" and not Secret(id) then slots[slot] = id end
		end
	end
	return book, slots
end
-- A unit's range answers for your ranged spells (Core.rangeIds, set by
-- Core.Spells): "id:1|id:0|id:?" (in range, not, can't say). The game's
-- C_Spell.IsSpellInRange; Cinematic's range rings ask it of each plate.
function Core.UnitInRange(unit)
	local ids = Core.rangeIds
	local check = C_Spell and C_Spell.IsSpellInRange
	if not (ids and ids[1] and check) then return nil end
	local parts = {}
	for i, id in ipairs(ids) do
		local ok, answer = pcall(check, id, unit)
		local text = "?"
		if ok and not Secret(answer) then
			if answer == true or answer == 1 then text = "1" elseif answer == false or answer == 0 then text = "0" end
		end
		parts[i] = id .. ":" .. text
	end
	return table.concat(parts, "|")
end
-- A unit's interact distances (2: about 11 yd, 4: about 28), out of fights
-- only: the game blocks the call on plate tokens in one on Forever (rule
-- forever.range.plates-in-combat), and Cinematic doesn't ask then.
function Core.UnitInteract(unit, index)
	if not CheckInteractDistance or (InCombatLockdown and InCombatLockdown()) then return nil end
	local ok, near = pcall(CheckInteractDistance, unit, index)
	if ok and type(near) == "boolean" then return near end
	return nil
end
function Core.Spells(map)
	local spells = {}
	local function Want(id)
		if type(id) == "number" and not Secret(id) and id > 0 then spells[id] = spells[id] or {} end
	end
	for _, info in pairs(map or {}) do
		Want(info.spellID)
		if type(info.cooldownInfo) == "table" then
			Want(info.cooldownInfo.spellID)
			Want(info.cooldownInfo.overrideSpellID)
		end
	end
	local S = C_Spell or {}
	-- (Your spellbook's spells and your action bars' (Cinematic's range rings
	-- and its 40 yd check pick from them, Frames.lua FindRings and
	-- FindRangeSpells): each with book (its place in the spellbook, 1 up),
	-- slots ("1,13"), minRange, maxRange, harmful, helpful. The bench had no
	-- spellbook and no bars: Cinematic found no range spell, and its Enemies
	-- in yd fade never saw a plate cross (5 looks a second, the game's 10,
	-- qe972).)
	local book, slots = Core.PlayerSpells()
	for i, id in ipairs(book) do
		spells[id] = spells[id] or {}
		spells[id].book = i
	end
	for slot, id in pairs(slots) do
		spells[id] = spells[id] or {}
		spells[id].slots = spells[id].slots and (spells[id].slots .. "," .. slot) or tostring(slot)
	end
	Core.rangeIds = {}
	for id, facts in pairs(spells) do
		if facts.book or facts.slots then
			if S.GetSpellInfo then
				local ok, info = pcall(S.GetSpellInfo, id)
				if ok and type(info) == "table" and not Secret(info) then
					if type(info.minRange) == "number" and not Secret(info.minRange) then facts.minRange = info.minRange end
					if type(info.maxRange) == "number" and not Secret(info.maxRange) then facts.maxRange = info.maxRange end
				end
			end
			for key, test in pairs({ harmful = S.IsSpellHarmful or IsHarmfulSpell, helpful = S.IsSpellHelpful or IsHelpfulSpell }) do
				local ok, is = pcall(test, id)
				if ok and type(is) == "boolean" then facts[key] = is end
			end
			if type(facts.maxRange) == "number" and facts.maxRange > 0 and #Core.rangeIds < Core.RANGE_IDS_MAX then
				Core.rangeIds[#Core.rangeIds + 1] = id
			end
		end
	end
	table.sort(Core.rangeIds)
	local now = GetTime()
	for id, facts in pairs(spells) do
		if S.GetSpellCooldown then
			local ok, cd = pcall(S.GetSpellCooldown, id)
			if ok and type(cd) == "table" and not Secret(cd) then
				facts.cooldown = Plainly(cd)
				local start = cd.startTime
				if type(start) == "number" and not Secret(start) and start > 0 then
					facts.cooldown.startIn = math.floor((start - now) * 100 + 0.5) / 100
					facts.cooldown.startTime = nil
				end
			end
		end
		if S.GetSpellCharges then
			local ok, charges = pcall(S.GetSpellCharges, id)
			if ok and type(charges) == "table" and not Secret(charges) then facts.charges = Plainly(charges) end
		end
		if S.GetSpellPowerCost then
			local ok, costs = pcall(S.GetSpellPowerCost, id)
			if ok and type(costs) == "table" and not Secret(costs) then
				facts.costs = {}
				for k, cost in ipairs(costs) do
					if type(cost) == "table" then facts.costs[k] = Plainly(cost) end
				end
			end
		end
		if S.IsSpellUsable then
			local ok, usable, noPower = pcall(S.IsSpellUsable, id)
			if ok and not Secret(usable) and not Secret(noPower) then facts.usable, facts.noPower = usable, noPower end
		end
		if S.GetSpellName then
			local ok, name = pcall(S.GetSpellName, id)
			if ok and Plain(name) then facts.name = name end
		end
		if GetSpellBaseCooldown then
			local ok, ms = pcall(GetSpellBaseCooldown, id)
			if ok and type(ms) == "number" and not Secret(ms) then facts.baseCooldown = ms end
		end
	end
	return spells
end

-- The chat windows as GetChatWindowInfo has them: "id=name,shown,docked|..."
-- (shown and docked 1 or 0). Cinematic finds its live log's tab by name
-- (Diagnostics.lua): 812 of its own lines a minute into the "cinematic" tab
-- in the game, none on the bench, which answered no window (qb5c4).
function Core.ChatWindows()
	local list = {}
	if not GetChatWindowInfo then return "" end
	for id = 1, NUM_CHAT_WINDOWS or 10 do
		local ok, name, _, _, _, _, _, shown, _, docked = pcall(GetChatWindowInfo, id)
		if ok and Plain(name) and name ~= "" then
			list[#list + 1] = ("%d=%s,%d,%d"):format(id, (name:gsub("[|,=\t\r\n]", " ")), shown and 1 or 0,
				docked and 1 or 0)
		end
	end
	return table.concat(list, "|")
end

-- A nameplate's parts as a template the bench builds each plate from: the
-- plate's map with its own path cut off ("." the plate, "UnitFrame.healthBar"
-- a part), parents the same way. Taken from the first plate a stream sees:
-- the game's plates are all built alike (one pool of one template).
function Core.MapPlate(plate)
	local platePath = FramePath(plate)
	if not platePath then return nil end
	local map = Core.MapFrames({ plate }, 3)
	local prefix = platePath .. "."
	local function Rel(path)
		if path == platePath then return "." end
		if path and path:sub(1, #prefix) == prefix then return path:sub(#prefix + 1) end
	end
	local template = {}
	for path, info in pairs(map) do
		local rel = Rel(path)
		if rel then
			local copy = {}
			for k, v in pairs(info) do copy[k] = v end
			copy.path, copy.root, copy.name = rel, nil, nil
			copy.parent = info.parent and Rel(info.parent) or nil
			if info.keys then
				local list = {}
				for pair in info.keys:gmatch("[^|]+") do
					local key, target = pair:match("^([^=]+)=(.+)$")
					local relTarget = target and Rel(target)
					if relTarget then list[#list + 1] = key .. "=" .. relTarget end
				end
				copy.keys = table.concat(list, "|")
			end
			template[rel] = copy -- ("." the plate itself)
		end
	end
	return template
end

-- Which of the stream's events each mapped frame is registered for (with its
-- units: "UNIT_HEALTH:player,vehicle"): the bench sends it those, so a hook
-- on its OnEvent runs as often as the game's did. Read at the stream's end,
-- for the events it saw. The game can answer secret (seen 2026-12-01 at a
-- questing minute's end, Forever: "a secret boolean value"): not readable,
-- so those are counted in the frame's eventsNotSaid instead.
function Core.MapEvents(map, paths, events)
	for frame, path in pairs(paths) do
		local list, notSaid = {}, 0
		if type(frame.IsEventRegistered) == "function" then
			for event in pairs(events) do
				local ok, on, a, b = pcall(frame.IsEventRegistered, frame, event)
				if ok and Secret(on) then
					notSaid = notSaid + 1
				elseif ok and on then
					local units = {}
					if Plain(a) then units[#units + 1] = a end
					if Plain(b) then units[#units + 1] = b end
					list[#list + 1] = #units > 0 and (event .. ":" .. table.concat(units, ",")) or event
				end
			end
		end
		table.sort(list)
		map[path].events = table.concat(list, " ")
		if notSaid > 0 then map[path].eventsNotSaid = tostring(notSaid) end
	end
end

-- The global functions Cinematic hooks that the game's code calls (the
-- replay calls each, so Cinematic's hook runs). Not SetCVar or ConsoleExec:
-- the bench writes settings itself. Not ReloadUI or the test helpers. Hooked
-- by name in the code, and through a list in a loop (Camera, ChatCam,
-- QuestCam, ShoulderCam, SkyrideCam, Frames, CenterPanels, ActionBarStyle,
-- QuestTrackerStyle, TooltipStyle, RaidStyle, HealVisionFrames, Slash): those
-- were missing, and Raid frame dress ran 61 times a second in the game, never
-- on the bench (qb238).
Core.HOOKED_FUNCTIONS = { "MultiCastActionBarFrame_Update", "TakeTaxiNode", "SetItemRef", "JumpOrAscendStart", "UpdateUIPanelPositions",
	"UpdateContainerFrameAnchors", "UnitFramePortrait_Update", "ToggleSheath", "ToggleAutoRun",
	"TargetFrame_UpdateAuras", "StaticPopup_Show", "StartDuel", "SortBags", "SitStandOrDescendStart", "SendWho",
	"PlaySound", "MerchantFrame_Update", "LootFrame_Show", "InspectUnit", "FadingFrame_Show", "FCF_StopAlertFlash",
	"FCF_StartAlertFlash", "FCF_OpenTemporaryWindow", "DoEmote", "DisplayInterfaceActionBlockedMessage",
	"ConfirmSummon", "CompactUnitFrame_UpdateCenterStatusIcon", "AcceptDuel",
	-- (Hooked through lists.)
	"CameraZoomIn", "CameraZoomOut", "MoveViewLeftStart", "MoveViewLeftStop", "MoveViewRightStart",
	"MoveViewRightStop", "MoveViewUpStart", "MoveViewUpStop", "MoveViewDownStart", "MoveViewDownStop", "SetView",
	"ResetView", "CameraOrSelectOrMoveStart", "CameraOrSelectOrMoveStop", "TurnOrActionStart", "TurnOrActionStop",
	"TurnLeftStart", "TurnRightStart", "PitchUpStart", "PitchUpStop", "PitchDownStart", "PitchDownStop",
	"MoveForwardStart", "MoveForwardStop", "MoveBackwardStart", "MoveBackwardStop", "AscendStop", "DescendStop",
	"AcceptQuest", "AcknowledgeAutoAcceptQuest", "CompleteQuest", "GetQuestReward", "SelectAvailableQuest",
	"SelectActiveQuest", "SelectGossipAvailableQuest", "SelectGossipActiveQuest", "SelectGossipOption",
	"OpenAllBags", "ToggleAllBags", "OpenBag", "ToggleBag", "ToggleBackpack", "OpenBackpack",
	"TargetNearestEnemy", "TargetNearestEnemyPlayer", "TargetNearest", "TargetNearestFriend",
	"TargetNearestPartyMember", "TargetNearestRaidMember", "TargetLastTarget", "TargetLastEnemy", "TargetUnit",
	"FCF_DockFrame", "FCF_UnDockFrame", "PlayerFrame_UpdateLevel", "PlayerFrame_ToPlayerArt",
	"PlayerFrame_ToVehicleArt", "TargetFrame_CheckLevel", "ShowUIPanel", "HideUIPanel",
	"ActionButton_ShowOverlayGlow", "ActionButton_HideOverlayGlow", "ObjectiveTracker_Update", "QuestWatch_Update",
	"WatchFrame_Update", "SharedTooltip_SetBackdropStyle", "GameTooltip_SetBackdropStyle",
	"CompactUnitFrame_UpdateInRange", "CompactUnitFrame_UpdateAll", "DefaultCompactUnitFrameSetup",
	"DefaultCompactMiniFrameSetup", "CompactUnitFrame_UpdateHealthColor", "CompactUnitFrame_UpdateName",
	-- (Hooked by Core.lua's movement keys and the tooltip's anchor, never
	-- recorded: the bench couldn't say what walking or strafing set off.
	-- Tools/sim/coverage.lua found them; Tools/offline/simcoverage.lua holds
	-- this list to every game function Cinematic hooks, 2026-12-02.)
	"MoveAndSteerStart", "MoveAndSteerStop", "StrafeLeftStart", "StrafeLeftStop", "StrafeRightStart",
	"StrafeRightStop", "TurnLeftStop", "TurnRightStop", "StartAutoRun", "StopAutoRun", "ToggleRun",
	"GameTooltip_SetDefaultAnchor",
	-- (Turning with no button held: Camera/CameraFollower.lua, Camera/Director.lua, 2026-12-26.)
	"MouselookStart", "MouselookStop" }
-- The methods on a mapped frame whose calls are written (status bars' values
-- and colors: Cinematic's unit frame hooks; alpha: its fades put back).
-- (AddMessage: a chat window's lines, from chat and from loot, XP and the
-- system: Cinematic's chat history and line copies run on them, 18 and 59 a
-- second in the game's fight minute, next to none on the bench, qc9ec. The
-- converter hides the text.)
-- (The game moving a mapped frame too, SetPoint and its kin: Cinematic's hooks
-- on them (the Shoulder Cam follower's, 2026-12-02) never ran on the bench,
-- which couldn't say how often the game moves what it follows.)
-- (RefreshData: a Cooldown Manager icon's, the game's call as its cooldown or
-- aura changes; Cinematic hooks it for the flash on ready. Without it the
-- bench's icons were unhookable and the flash polled every icon all the
-- fight: CooldownFlash 96 a second on the bench against the game's 4, qfa46.)
-- (SetUnit: the tooltip over a unit, Cinematic's hook on it (Core.lua) never
-- ran on the bench, Tools/sim/coverage.lua, 2026-12-02.)
Core.HOOKED_METHODS = { "SetAlpha", "AddMessage", "SetPoint", "ClearAllPoints", "SetAllPoints", "RefreshData",
	"SetUnit" }
-- (SetStatusBarTexture too: half of Cinematic's "Unit frame game set" runs
-- from the game's texture sets, missing on the bench, qb238.)
Core.HOOKED_BAR_METHODS = { "SetValue", "SetMinMaxValues", "SetStatusBarColor", "SetStatusBarTexture" }

-- Recording a stream ---------------------------------------------------------------
-- The game's events and what changed, into target.lines, each frame's length
-- into target.frames: the recorder addon's (/simrec) and the calibration
-- test's (Dev/SimCalibrateTest.lua) one way of recording. Lines:
--   <t> e <EVENT> <arg>...        an event, each argument Encoded
--   <t> c <EVENT> ok|err:<msg> <field>...   the combat log's payload, if read
--   <t> s <unit> <field> <text>   a fact that changed (unit "cursor": field xy)
--   <t> m <text>                  a mark
-- Each event's unit is looked at first, so its changes come before it (the
-- replay's handler sees what the game's did).

-- One value as text, typed for the converter: s:text, n:12, b:true, x (nil),
-- ? (secret), j:<JSON> (a plain table, UNIT_AURA's updateInfo: a secret in it
-- as "?"), t (a table it couldn't write), f (a function). Tabs and line
-- breaks in text become spaces (the line's separators).
-- (The table: without it the bench's UNIT_AURA came with none, and
-- Cinematic peeked the buffs at every aura change the game's didn't, qb238.)
local JSON_DEPTH, JSON_MAX = 4, 60
local function Json(value, depth, budget)
	if Secret(value) then return '"?"' end
	local kind = type(value)
	if kind == "string" then
		return '"' .. value:gsub('[%c"\\]', function(c)
			if c == '"' or c == "\\" then return "\\" .. c end
			return " "
		end) .. '"'
	elseif kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then return "null" end
		return tostring(value)
	elseif kind == "boolean" then
		return tostring(value)
	elseif kind ~= "table" or depth > JSON_DEPTH then
		return "null"
	end
	budget.n = budget.n + 1
	if budget.n > JSON_MAX then return "null" end
	local n = #value
	local parts = {}
	if n > 0 then
		for i = 1, n do parts[i] = Json(value[i], depth + 1, budget) end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	for k, v in pairs(value) do
		if type(k) == "string" and not Secret(k) and type(v) ~= "function" then
			parts[#parts + 1] = Json(k, depth + 1, budget) .. ":" .. Json(v, depth + 1, budget)
		end
	end
	return "{" .. table.concat(parts, ",") .. "}"
end
function Core.Encode(value)
	if Secret(value) then return "?" end
	local kind = type(value)
	if kind == "nil" then return "x" end
	if kind == "string" then return "s:" .. value:gsub("[\t\r\n]", " ") end
	if kind == "number" then return "n:" .. tostring(value) end
	if kind == "boolean" then return "b:" .. tostring(value) end
	if kind == "table" and type(rawget(value, 0)) ~= "userdata" then
		local ok, text = pcall(Json, value, 1, { n = 0 })
		if ok then return "j:" .. text end
	end
	return kind:sub(1, 1)
end
local Encode = Core.Encode

local UNIT_EVENTS = { PLAYER_TARGET_CHANGED = "target", PLAYER_FOCUS_CHANGED = "focus",
	UPDATE_MOUSEOVER_UNIT = "mouseover", UNIT_PET = "pet" }
local stream -- { target, opts, started, since, events, bytes }
local streamTicker = CreateFrame("Frame") -- (shown, no parent: rule all.frame.onupdate-visible-only)

local function Now()
	return ("%.3f"):format(GetTime() - stream.started)
end
local function AddLine(line)
	local lines = stream.target.lines
	lines[#lines + 1] = line
	stream.bytes = stream.bytes + #line + 4
end

local function StreamEvent(event, info, ...)
	local s = stream
	if not s then return end
	if s.opts.skip and s.opts.skip[event] then return end
	-- (before: the caller's own say first; false leaves the event out.)
	if s.opts.before and s.opts.before(event, ...) == false then return end
	local unit = UNIT_EVENTS[event]
	local first = ...
	-- (A secret unit argument, retail in a fight: recorded as "?", not looked at.)
	if not unit and Plain(first) and (event:find("^UNIT_") or event:find("^NAME_PLATE_UNIT_")) then unit = first end
	if unit and event ~= "NAME_PLATE_UNIT_REMOVED" then Core.LookUnit(unit) end
	if Core.QUEST_EVENTS[event] then Core.LookQuests() end
	local parts = { Now(), "e", event }
	for i = 1, select("#", ...) do parts[#parts + 1] = Encode((select(i, ...))) end
	AddLine(table.concat(parts, "\t"))
	if event == "NAME_PLATE_UNIT_REMOVED" and Plain(first) then Core.LookUnit(first) end
	if info then
		local c = { Now(), "c", event, info[1] and "ok" or ("err:" .. tostring(info[2]):gsub("[\t\r\n]", " ")) }
		if info[1] then
			for i = 2, #info do c[#c + 1] = Encode(info[i]) end
		end
		AddLine(table.concat(c, "\t"))
	end
	s.events = s.events + 1
	s.seen[event] = true
	if s.opts.after then s.opts.after(s) end
end

-- The game's calls: "<t> h <target> <arg>...", target a global function's
-- name or "F:<path>:<method>" on a mapped frame; a frame argument as
-- "F:<path>". Cinematic's own calls left out (Core.OwnCall), counted in
-- stream.own. Calls whose caller the game wouldn't say (a secret stack) are
-- written as "<t> u <target> <arg>..." and counted in stream.unsure: the
-- bench replays them as the game's and its report says how many (the user,
-- 2026-12-01: replay them, marked). Returns "own", "unsure" or nil (the game's).
local function Caller(s, target)
	-- (A key the calibration test presses for you, the camera's turning:
	-- written as the game's, so the bench runs Cinematic's hooks on it as the
	-- game did. Left out as Cinematic's own, the turning minute had none of
	-- its MoveView hooks run, 2026-12-02.)
	if Core.asPlayer then return end
	local own = OwnCall()
	if own == nil then
		s.unsure[target] = (s.unsure[target] or 0) + 1
		return "unsure"
	end
	if own then
		s.own[target] = (s.own[target] or 0) + 1
		return "own"
	end
end
local function FrameArg(s, value)
	if type(value) ~= "table" or Secret(value) then return nil end
	local path = s.paths and s.paths[value] or FramePath(value)
	return path and ("F:" .. path) or nil
end
local function WriteCall(target, ...)
	local s = stream
	if not s or not s.opts.calls then return end
	local who = Caller(s, target)
	if who == "own" then return end
	local parts = { Now(), who == "unsure" and "u" or "h", target }
	for i = 1, select("#", ...) do
		local value = select(i, ...)
		parts[#parts + 1] = FrameArg(s, value) or Encode(value)
	end
	AddLine(table.concat(parts, "\t"))
	s.calls = s.calls + 1
end
Core.WriteCall = WriteCall

-- Hooks are for good (hooksecurefunc can't be undone): each set once a
-- session, doing nothing outside a stream.
local hookedFunctions = {}
local hookedObjects = setmetatable({}, { __mode = "k" })
local function HookFunctions()
	for _, name in ipairs(Core.HOOKED_FUNCTIONS) do
		if not hookedFunctions[name] and type(_G[name]) == "function" then
			hookedFunctions[name] = true
			hooksecurefunc(name, function(...) WriteCall(name, ...) end)
		end
	end
end
-- A mapped frame shown or hidden by the game: "s frame:<path> shown <bool>".
local function ShownCheck(frame)
	local s = stream
	local path = s and s.paths and s.paths[frame]
	if not path then return end
	local ok, shown = pcall(frame.IsShown, frame)
	if not ok or Secret(shown) then return end
	local text = shown and "true" or "false"
	if s.shown[path] == text then return end
	-- (Caller not said: written still, counted. Show and Hide twice are the
	-- same as once, so a replay of Cinematic's own is harmless here.)
	-- (Cinematic's own: not noted either, so the next look (the 0.2 s one)
	-- writes it as the game's. Noted, a change the game made from its C code
	-- just before our call was lost: GameTooltip's show was noted under a
	-- call taken for ours (which one, not known; TooltipParts.lua's CutLines
	-- shows it again to resize it, one candidate), and
	-- here-1203-0524 had 6 "GameTooltip hidden" lines and no "shown":
	-- UpdateTooltip 0 KB on the bench, 0.31 a call in the game, 2026-12-03.)
	if Caller(s, "shown") == "own" then return end
	s.shown[path] = text
	AddLine(table.concat({ Now(), "s", "frame:" .. path, "shown", text }, "\t"))
end
-- A Cooldown Manager icon's cooldown as the game's refresh left it, before
-- the refresh's call line: whether it's a real cooldown, its start (seconds
-- from now: the bench's clock isn't the game's) and length. Cinematic's flash
-- on ready reads them in its hook on RefreshData (Frames.lua ready.Read);
-- recorded once at the start only, the bench's hook read a stale cooldown and
-- never timed a flash (CooldownFlash 6.9 a second in qfaf4, 0 on the bench).
-- A secret one as "?".
function Core.IconCooldown(icon, path)
	if not stream then return end
	local unit = "frame:" .. path
	local function Put(field, value)
		local text
		if Secret(value) then
			text = "?"
		elseif value == nil then
			text = "nil"
		else
			text = tostring(value)
		end
		AddLine(table.concat({ Now(), "s", unit, field, text }, "\t"))
	end
	local okActive, active = pcall(rawget, icon, "isOnActualCooldown")
	local okStart, start = pcall(rawget, icon, "cooldownStartTime")
	local okLength, length = pcall(rawget, icon, "cooldownDuration")
	if okActive then Put("icon_isOnActualCooldown", active) end
	if okStart then
		if type(start) == "number" and not Secret(start) then
			start = math.floor((start - GetTime()) * 1000 + 0.5) / 1000
		end
		Put("icon_cooldownStartIn", start)
	end
	if okLength then Put("icon_cooldownDuration", length) end
end
local function HookFrame(frame, kind)
	if hookedObjects[frame] then return end
	hookedObjects[frame] = true
	local function Hook(method, fn)
		if type(frame[method]) == "function" then pcall(hooksecurefunc, frame, method, fn) end
	end
	for _, method in ipairs({ "Show", "Hide", "SetShown" }) do Hook(method, ShownCheck) end
	local methods = { Core.HOOKED_METHODS }
	if kind == "StatusBar" then methods[2] = Core.HOOKED_BAR_METHODS end
	for _, list in ipairs(methods) do
		for _, method in ipairs(list) do
			Hook(method, function(self, ...)
				local s = stream
				local path = s and s.paths and s.paths[self]
				if not path then return end
				if method == "RefreshData" then Core.IconCooldown(self, path) end
				WriteCall("F:" .. path .. ":" .. method, ...)
			end)
		end
	end
end

local function StreamChange(unit, field, text)
	if stream then AddLine(table.concat({ Now(), "s", unit, field, text }, "\t")) end
end

streamTicker:SetScript("OnUpdate", function(_, elapsed)
	local s = stream
	if not s then return end
	local frames = s.target.frames
	frames[#frames + 1] = math.floor(elapsed * 10000 + 0.5) / 10 -- (ms, 0.1)
	s.since = s.since + elapsed
	if s.since >= (s.opts.every or 0.2) then
		s.since = 0
		Core.Snapshot()
		pcall(Core.LookWidgets) -- (once a second)
		-- (Each mapped frame's shown state looked at too: the game shows some
		-- from its C code, no Show call for the hook, GameTooltip over a unit:
		-- the city minute's "tooltip shown" ticks were 12 a second in the
		-- game, 1 on the bench, qb238. What the hooks missed is the game's.)
		if s.paths then
			for frame in pairs(s.paths) do ShownCheck(frame) end
		end
		-- (The first nameplate seen: its parts as the template for the
		-- bench's plates, target.plateMap. Only with the frame map asked for.)
		if s.opts.roots and not s.target.plateMap and C_NamePlate and C_NamePlate.GetNamePlates then
			local ok, list = pcall(C_NamePlate.GetNamePlates)
			local plate = ok and type(list) == "table" and list[1] or nil
			if plate and not Secret(plate) then
				local okMap, template = pcall(Core.MapPlate, plate)
				if okMap and template and next(template) then s.target.plateMap = template end
			end
		end
	end
	-- (The cursor every frame, written only when it moved: at 0.2 s the bench
	-- saw a fifth of the mouse moves Cinematic's tick saw, qb238 "tick busy:
	-- mouse moved" 0.18 a second against the game's 0.98.)
	Core.LookCursor()
	if s.opts.frame then s.opts.frame(s, GetTime() - s.started) end
end)

-- The quest log and auras at a stream's start --------------------------------
-- What the replay bench answers the quest log and aura questions from
-- (Tools/sim/questsauras.lua): before, its quest log was empty and nobody had
-- auras, and the quest features' work never ran offline (the player standing
-- still in game had 24 tracked quests, q3bc7, 2026-12-02). Taken once, at
-- the start: changes during a recording aren't written. Plain values only
-- (a table field left out), a secret one "?" (Plainly, above).
local QUEST_LOG_MAX, AURAS_MAX = 120, 40

-- Each entry of the quest log as C_QuestLog.GetInfo has it, a quest's own
-- with its watch type (watchType, nil untracked) and objectives.
function Core.QuestLog()
	local log = {}
	local Q = C_QuestLog
	if type(Q) ~= "table" or not Q.GetNumQuestLogEntries or not Q.GetInfo then return log end
	local ok, n = pcall(Q.GetNumQuestLogEntries)
	if not ok or type(n) ~= "number" or Secret(n) then return log end
	for i = 1, math.min(n, QUEST_LOG_MAX) do
		local okInfo, info = pcall(Q.GetInfo, i)
		if okInfo and type(info) == "table" and not Secret(info) then
			local entry = Plainly(info)
			local id = entry.questID
			if type(id) == "number" and not entry.isHeader then
				if Q.GetQuestWatchType then
					local okWatch, watch = pcall(Q.GetQuestWatchType, id)
					if okWatch and watch ~= nil then entry.watchType = Secret(watch) and "?" or watch end
				end
				if Q.GetQuestObjectives then
					local okList, list = pcall(Q.GetQuestObjectives, id)
					if okList and type(list) == "table" and not Secret(list) then
						entry.objectives = {}
						for k, objective in ipairs(list) do
							if type(objective) == "table" then entry.objectives[k] = Plainly(objective) end
						end
					end
				end
			end
			log[#log + 1] = entry
		end
	end
	return log
end

-- The auras on each unit as C_UnitAuras.GetAuraDataByIndex has them, helpful
-- then harmful, each with isHelpful / isHarmful and expiresIn (seconds left
-- now; the bench puts the end on its own clock). { [unit] = { aura, ... } }.
function Core.Auras(units)
	local out = {}
	local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
	if not get then return out end
	for _, unit in ipairs(units) do
		if UnitExists(unit) then
			local list = {}
			for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
				for i = 1, AURAS_MAX do
					local ok, aura = pcall(get, unit, i, filter)
					if not ok or type(aura) ~= "table" or Secret(aura) then break end
					local entry = Plainly(aura)
					entry.isHelpful, entry.isHarmful = filter == "HELPFUL", filter == "HARMFUL"
					local ends = aura.expirationTime
					if type(ends) == "number" and not Secret(ends) and ends > 0 then
						entry.expiresIn = math.floor((ends - GetTime()) * 10 + 0.5) / 10
					end
					entry.expirationTime = nil
					list[#list + 1] = entry
				end
			end
			out[unit] = list
		end
	end
	return out
end
Core.AURA_UNITS = { "player", "target", "focus", "pet" }

-- Where you are on the map, for the bench's C_Map: the map, your place on it,
-- the world place of three of its corners (map 0,0, 1,0 and 0,1: the bench
-- works out any other point from them), its info, the minimap's view radius
-- and the quests on it (C_QuestLog.GetQuestsOnMap). The minimap's quest-area
-- look reads these: ~21 KB of the game's tables a look standing still, none
-- on the bench without them (run qdb57, 2026-12-02).
function Core.MapFacts()
	local facts = {}
	if not (C_Map and C_Map.GetBestMapForUnit) then return facts end
	local okMap, mapID = pcall(C_Map.GetBestMapForUnit, "player")
	if not okMap or type(mapID) ~= "number" or Secret(mapID) then return facts end
	facts.mapID = mapID
	local okPos, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
	if okPos and type(pos) == "table" and type(pos.x) == "number" and not Secret(pos.x) then
		facts.x, facts.y = pos.x, pos.y
	end
	if C_Map.GetWorldPosFromMapPos and CreateVector2D then
		for _, corner in ipairs({ { "00", 0, 0 }, { "10", 1, 0 }, { "01", 0, 1 } }) do
			local ok, continent, world = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(corner[2], corner[3]))
			if ok and type(world) == "table" and type(world.x) == "number" and not Secret(world.x) then
				facts["world" .. corner[1]] = { world.x, world.y }
				facts.continentID = Secret(continent) and "?" or continent
			end
		end
	end
	if C_Map.GetMapInfo then
		local ok, info = pcall(C_Map.GetMapInfo, mapID)
		if ok and type(info) == "table" and not Secret(info) then facts.mapInfo = Plainly(info) end
	end
	if C_Minimap and C_Minimap.GetViewRadius then
		local ok, radius = pcall(C_Minimap.GetViewRadius)
		if ok and type(radius) == "number" and not Secret(radius) then facts.viewRadius = radius end
	end
	-- (The minimap's tracking menu, each entry as GetTrackingInfo gives it:
	-- the quest giver look reads it for its low-level entry, a new table an
	-- entry in the game, ~1.6 KB a look standing still, qdb57.)
	if C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo then
		local ok, n = pcall(C_Minimap.GetNumTrackingTypes)
		if ok and type(n) == "number" and not Secret(n) then
			facts.tracking = {}
			for i = 1, math.min(n, 60) do
				local okInfo, info = pcall(C_Minimap.GetTrackingInfo, i)
				facts.tracking[i] = okInfo and type(info) == "table" and not Secret(info) and Plainly(info) or {}
			end
		end
	end
	if C_QuestLog and C_QuestLog.GetQuestsOnMap then
		local ok, quests = pcall(C_QuestLog.GetQuestsOnMap, mapID)
		if ok and type(quests) == "table" and not Secret(quests) then
			facts.questsOnMap = {}
			for i, quest in ipairs(quests) do
				if type(quest) == "table" then facts.questsOnMap[i] = Plainly(quest) end
			end
		end
	end
	return facts
end

-- Starts recording into target ({ lines = {}, frames = {} }, kept by the
-- caller: a saved table, so a /reload keeps what's there). opts: every
-- (snapshot seconds, 0.2), skip ({ [event] = true } left out), before(event,
-- ...) (false: left out), after(stream) (each event written), frame(stream,
-- seconds) (each frame), roots (the game's frames to map: target.frameMap,
-- their shown changes and calls written), calls (write the game's calls:
-- Core.HOOKED_FUNCTIONS and the mapped frames'). Gives the stream ({ events,
-- bytes, started, calls, own }).
-- The game's frames Cinematic hooks (scripts, methods) that aren't among the
-- frames it fades: mapped too, so their shown changes, bars and calls are
-- written and the bench stands them in (Tools/sim/coverage.lua found their
-- hooks never ran on the bench: the cast bars, the extra action buttons, the
-- tooltip's health bar, the XP bars, 2026-12-02). A path is a global and its
-- keys, "TargetFrame.spellbar"; one the client hasn't is passed over.
Core.EXTRA_ROOTS = { "PlayerCastingBarFrame", "CastingBarFrame", "TargetFrame.spellbar", "FocusFrame.spellbar",
	"ExtraActionBarFrame", "ZoneAbilityFrame", "GameTooltip", "GameTooltip.StatusBar", "StatusTrackingBarManager",
	"MainMenuExpBar", "ReputationWatchBar", "UIErrorsFrame" }
function Core.Resolve(path)
	local f = _G
	for key in tostring(path):gmatch("[^%.]+") do
		if type(f) ~= "table" or Secret(f) then return nil end
		local ok, v = pcall(function() return f[key] end)
		f = ok and v or nil
	end
	if type(f) ~= "table" or Secret(f) or f == _G then return nil end
	return f
end

function Core.StartStream(target, opts)
	Core.StopStream()
	stream = { target = target, opts = opts or {}, started = GetTime(), since = 0, events = 0, bytes = 0,
		seen = {}, calls = 0, own = {}, unsure = {}, shown = {} }
	Core.ForgetSnapshots()
	Core.Listen("all")
	Core.onEvent, Core.onChange = StreamEvent, StreamChange
	if stream.opts.roots then
		local roots = {}
		for i, frame in ipairs(stream.opts.roots) do roots[i] = frame end
		for _, path in ipairs(Core.EXTRA_ROOTS) do
			local frame = Core.Resolve(path)
			if frame then roots[#roots + 1] = frame end
		end
		local map, paths = Core.MapFrames(roots)
		stream.map, stream.paths = map, paths
		target.frameMap = map
		for frame, path in pairs(paths) do
			stream.shown[path] = map[path].shown
			HookFrame(frame, map[path].kind)
		end
	end
	if stream.opts.calls then HookFunctions() end
	-- (The quest log and auras as they are now: target.questLog, target.auras.)
	local okLog, log = pcall(Core.QuestLog)
	target.questLog = okLog and log or nil
	local okAuras, auras = pcall(Core.Auras, Core.AURA_UNITS)
	target.auras = okAuras and auras or nil
	local okMap, mapFacts = pcall(Core.MapFacts)
	target.mapFacts = okMap and mapFacts or nil
	-- (The Cooldown Manager's icons' spells: their cooldowns and costs.)
	local okSpells, spells = pcall(Core.Spells, stream.map)
	target.spells = okSpells and spells or nil
	-- (UIParent's other children: the bench's stand-ins for them.)
	local okTop, topLevel = pcall(Core.TopLevel, stream.paths)
	target.topLevel = okTop and topLevel or nil
	Core.Snapshot()
	pcall(Core.LookPlatePool)
	pcall(Core.LookQuests) -- (each quest's progress as it starts)
	pcall(Core.LookWidgets, true) -- (the widget sets as they start)
	Core.LookCursor()
	return stream
end

-- The game's plate unit frames let go of (released to its pool as a plate
-- goes: Blizzard_NamePlates.lua OnNamePlateRemoved) that Cinematic still holds
-- faded (their cinematicAlpha), as "platePool" facts at the start: faded, how
-- many; alphas, theirs joined "0|0.35". Cinematic's plate keeper checks each
-- one every frame in a fight (Effects.lua fadedPlates): the game's held about
-- 8 a frame with 5 plates up at most (qff5e), its pool filled by the play
-- before the minute; the bench's started empty. One walk of every frame, once.
-- Each one's place in alphas kept (Core.poolFrames) for Core.PoolTook.
Core.poolFrames = {}
-- A plate up took one of those frames from the game's pool: "platePool" took
-- "nameplate3:2" (the 2nd in alphas), so the bench hands that plate the same
-- frame then. The game's pool is a secure stack no addon can list
-- (Blizzard_SharedXMLBase/Pools.lua), so its order can't be recorded; this
-- is when each came out (q77f9: the keeper ran on 58% of frames in game,
-- held until a plate took them). The plate's frame is there once the game's
-- handler ran (Blizzard_NamePlates.lua OnNamePlateAdded): if ours ran first,
-- asked again next frame.
function Core.PoolTook(unit, again)
	if not (stream and next(Core.poolFrames)) then return end
	local frame
	if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
		local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
		if ok and type(plate) == "table" then
			local okFrame, unitFrame = pcall(rawget, plate, "UnitFrame")
			frame = okFrame and unitFrame or nil
		end
	end
	local k = frame and Core.poolFrames[frame]
	if k then
		Core.poolFrames[frame] = nil
		AddLine(table.concat({ Now(), "s", "platePool", "took", unit .. ":" .. k }, "\t"))
	elseif not frame and not again and C_Timer then
		C_Timer.After(0, function() Core.PoolTook(unit, true) end)
	end
end
function Core.LookPlatePool()
	Core.poolFrames = {}
	if not (stream and EnumerateFrames) then return end
	local active = {}
	if C_NamePlate and C_NamePlate.GetNamePlates then
		local ok, list = pcall(C_NamePlate.GetNamePlates)
		for _, plate in ipairs(ok and type(list) == "table" and list or {}) do
			local okFrame, frame = pcall(rawget, plate, "UnitFrame")
			if okFrame and frame then active[frame] = true end
		end
	end
	local alphas = {}
	-- (Ends at a frame seen before or past FRAMES_MAX: a stand-in whose
	-- EnumerateFrames gives the same stub each call never ended, hanging the
	-- offline calibration test.)
	local FRAMES_MAX, walked, seen = 200000, 0, {}
	local okFirst, frame = pcall(EnumerateFrames)
	frame = okFirst and frame or nil
	while type(frame) == "table" and not seen[frame] and walked < FRAMES_MAX do
		seen[frame], walked = true, walked + 1
		local ok, alpha = pcall(rawget, frame, "cinematicAlpha")
		if ok and type(alpha) == "number" and not Secret(alpha) and not active[frame] then
			alphas[#alphas + 1] = tostring(math.floor(alpha * 100 + 0.5) / 100)
			Core.poolFrames[frame] = #alphas
		end
		local okNext, nextFrame = pcall(EnumerateFrames, frame)
		frame = okNext and nextFrame or nil
	end
	AddLine(table.concat({ Now(), "s", "platePool", "faded", tostring(#alphas) }, "\t"))
	AddLine(table.concat({ Now(), "s", "platePool", "alphas", #alphas > 0 and table.concat(alphas, "|") or "nil" }, "\t"))
end

function Core.StreamMark(text)
	if stream then AddLine(table.concat({ Now(), "m", (tostring(text):gsub("[\t\r\n]", " ")) }, "\t")) end
end

-- Stops it; gives the stream it was (nil if none) with its length.
function Core.StopStream()
	local s = stream
	if not s then return nil end
	stream = nil
	Core.onEvent, Core.onChange = nil, nil
	Core.Stop()
	if s.map then Core.MapEvents(s.map, s.paths, s.seen) end
	s.length = GetTime() - s.started
	return s
end

function Core.Streaming()
	return stream
end

-- The Lua speed probe: a fixed piece of plain Lua (tables made, fields read,
-- a method call, a format, an ipairs walk: the kinds of work Cinematic's
-- jobs do), run in the game (Dev/SimCalibrateTest.lua simcalturn, ms by
-- debugprofilestop) and on the replay bench (Tools/sim/bench.lua LuaScale,
-- os.clock), the very same text: the game's ms over the bench's is how much
-- slower or faster the game's Lua runs, so the bench's Lua time becomes the
-- game's milliseconds (Tools/sim/callcost.lua luaProbeMs). Its text is read
-- out of this file by the bench: keep it between the brackets, plain Lua 5.1.
Core.LUA_PROBE = [==[
local n = ...
local t, s, acc = {}, 0, 0
local obj = { x = 1, y = 2 }
function obj.Get(self) return self.x + self.y end
for i = 1, n do
	local row = { i, i * 2, name = "row" }
	t[(i % 64) + 1] = row
	s = s + obj:Get() + row[2] % 7
	if i % 16 == 0 then acc = acc + #(("%d:%s"):format(i, row.name)) end
	for k, v in ipairs(t) do
		if k > 8 then break end
		if type(v) == "table" then s = s + 1 end
	end
end
return s + acc
]==]
Core.LUA_PROBE_N = 20000 -- (one run's size)

-- (A second probe making nothing was tried, q79b7 2026-12-03: the game ran
-- it x2.4 to x2.6 the bench's, further off than this one's x1.9, so the
-- table this one makes a turn isn't why the bench's rows came out heavy.)

-- One run of the probe: its milliseconds (the collector paused around it).
function Core.LuaProbe()
	local fn = loadstring(Core.LUA_PROBE)
	collectgarbage("stop")
	local t0 = debugprofilestop()
	fn(Core.LUA_PROBE_N)
	local ms = debugprofilestop() - t0
	collectgarbage("restart")
	return ms
end
