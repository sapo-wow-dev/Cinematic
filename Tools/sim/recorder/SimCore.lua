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
		if Plain(unit) then plateTokens[unit] = true end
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
}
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

-- The cursor, in whole pixels ("x,y"): the bench's state.cursor.
local cursorWas = {}
function Core.LookCursor()
	if not GetCursorPosition then return 0 end
	local x, y = GetCursorPosition()
	return Change(cursorWas, "cursor", "xy", ("%d,%d"):format(tonumber(x) or 0, tonumber(y) or 0))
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
end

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
-- ? (secret), t (a table), f (a function). Tabs and line breaks in text
-- become spaces (the line's separators).
function Core.Encode(value)
	if Secret(value) then return "?" end
	local kind = type(value)
	if kind == "nil" then return "x" end
	if kind == "string" then return "s:" .. value:gsub("[\t\r\n]", " ") end
	if kind == "number" then return "n:" .. tostring(value) end
	if kind == "boolean" then return "b:" .. tostring(value) end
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
	if s.opts.after then s.opts.after(s) end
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
		Core.LookCursor()
	end
	if s.opts.frame then s.opts.frame(s, GetTime() - s.started) end
end)

-- Starts recording into target ({ lines = {}, frames = {} }, kept by the
-- caller: a saved table, so a /reload keeps what's there). opts: every
-- (snapshot seconds, 0.2), skip ({ [event] = true } left out), before(event,
-- ...) (false: left out), after(stream) (each event written), frame(stream,
-- seconds) (each frame). Gives the stream ({ events, bytes, started }).
function Core.StartStream(target, opts)
	Core.StopStream()
	stream = { target = target, opts = opts or {}, started = GetTime(), since = 0, events = 0, bytes = 0 }
	Core.ForgetSnapshots()
	Core.Listen("all")
	Core.onEvent, Core.onChange = StreamEvent, StreamChange
	Core.Snapshot()
	Core.LookCursor()
	return stream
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
	s.length = GetTime() - s.started
	return s
end

function Core.Streaming()
	return stream
end
