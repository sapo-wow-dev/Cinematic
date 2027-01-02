-- Group B of Tools/secret-guard-review.md: event handlers that take the event's `unit` and use it with only a
-- type check, run with the unit secret (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/eventunitsecret.lua [forever|retail] < /dev/null
-- 2026-12-16 review (U-E1/E2/E3): rule retail.events.secret-unit-arg says an event's unit argument can come
-- secret on retail. WHICH events send one is NOT KNOWN. A type() check is no guard (a secret keeps its type), so
-- these handlers index it (unit:find), use it as a table key, or compare it. The guard is cheap insurance, not a
-- known cause: each handler returns early (or skips only the line that used the unit) when issecretvalue(unit).
-- The stand-in secret (Tools/offline/secretstandin.lua) raises on index, join, arithmetic and order compares.
-- LIMIT: plain Lua 5.1 cannot make == / ~= on a secret raise, and a plain table takes a secret as a key without
-- an error, so for those uses the tripwire is Secret.asked: issecretvalue must have been asked about the unit.
-- The game's own == and key behavior on a secret is an in-game question (NOT KNOWN).
--   FAIL = the failure we are after (old code). Plain cases (no error, same state as before) must PASS on both.
--   The once-only skip log is counted over the whole run.
local client = arg and arg[1] or "forever"
local Secret = dofile("Tools/offline/secretstandin.lua")
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	Secret.Install()
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- (Every 'safety' line of the whole run: a skip is logged once a session per handler file.)
local safetyLines = {}
do
	local realLog = ns.Log
	ns.Log = function(category, text)
		if category == "safety" then safetyLines[#safetyLines + 1] = tostring(text) end
		return realLog(category, text)
	end
end

local function Unwrapped(fn)
	for _ = 1, 4 do
		local wrapped = fn and ((ns.timedWrappers and ns.timedWrappers[fn]) or debug.getinfo(fn, "S").source:find("wow.lua", 1, true))
		if not wrapped then break end
		local inner
		for i = 1, 12 do
			local name, value = debug.getupvalue(fn, i)
			if not name then break end
			-- (A HookScript chain is wow.lua's wrapper of old then fn: the handler we want is old.)
			if name == "old" and type(value) == "function" then inner = value break end
			if name == "fn" and type(value) == "function" then inner = inner or value end
		end
		if not inner then break end
		fn = inner
	end
	return fn
end
-- An upvalue of a handler by name (the smallest hook: no code change; the test reads and sets file locals).
local function Upvalue(fn, wanted)
	for i = 1, 60 do
		local name, value = debug.getupvalue(fn, i)
		if not name then return nil end
		if name == wanted then return value end
	end
end

local fileLines = {}
local function LineOf(file, anchor, nth)
	local lines = fileLines[file]
	if not lines then
		lines = {}
		for line in io.lines(file) do lines[#lines + 1] = line end
		fileLines[file] = lines
	end
	local seen = 0
	for i, line in ipairs(lines) do
		if line:find(anchor, 1, true) then
			seen = seen + 1
			if seen == (nth or 1) then return i end
		end
	end
end
-- The OnEvent handler (unwrapped) of the frame whose function starts on the line of `anchor` in `file`.
local function HandlerAt(file, anchor, nth)
	local line = LineOf(file, anchor, nth)
	if not line then return nil, "no line '" .. anchor .. "' in " .. file end
	for _, frame in ipairs(wow.frames) do
		local onEvent = frame._scripts and frame._scripts.OnEvent
		local inner = Unwrapped(onEvent)
		local info = inner and debug.getinfo(inner, "S")
		if info and info.source:find(file, 1, true) and info.linedefined == line then return frame, inner, line end
	end
	return nil, "no frame whose OnEvent starts at " .. file .. ":" .. line
end

local SECRET = Secret.New("string")

-- One event with a unit; returns ok, the first Lua file:line of the error (from a traceback), asked, touches.
-- One CELL line per handler x event x unit kind (Tools/audit.py compares them old code vs new): secret units say
-- "error" (the old code), "used" (no error but issecretvalue never asked: a key or compare plain Lua cannot catch)
-- or "skipped" (asked about, nothing used it); every other unit says "ok" or "error".
local section, cellSeen = "", {}
local function Cell(event, unit, ok, asked)
	local kind = Secret.Is(unit) and "secret" or tostring(unit)
	local key = ("client=%s handler=%s event=%s unit=%s"):format(client, section, event, kind)
	if cellSeen[key] then return end
	cellSeen[key] = true
	local outcome = not ok and "error" or (Secret.Is(unit) and (asked > 0 and "skipped" or "used")) or "ok"
	print(("CELL eventunitsecret | %s: %s"):format(key, outcome))
end

local function Fire(frame, handler, event, unit, ...)
	Secret.Reset()
	local extra = { ... }
	local ok, err = xpcall(function() return handler(frame, event, unit, unpack(extra)) end, debug.traceback)
	local at = not ok and tostring(err):match("([%w_]+%.lua:%d+)") or nil
	local asked = Secret.Is(unit) and (Secret.asked[unit] or 0) or 0
	Cell(event, unit, ok, asked)
	return ok, at, asked, Secret.touches, err
end

-- A secret case: no error, nothing used the secret, issecretvalue asked about it.
local function SecretCase(label, frame, handler, event)
	-- (Section 12 sites: one CELL handler key per site, so the audit sees each guard alone.)
	local site = label:match("^1[23]%a secret (%S+)")
	if site then section = (label:sub(1, 2) == "13" and "13-" or "12-") .. site end
	local ok, at, asked, touches, err = Fire(frame, handler, event, SECRET)
	Check(label .. ": no error", ok, ok and nil or (at or tostring(err):match("^[^\n]*")))
	Check(label .. ": nothing used the secret", touches == 0, touches .. " uses")
	Check(label .. ": issecretvalue asked about the unit", asked > 0)
end

local function Section(name)
	section = name:match("^%S+") .. "-" .. (name:match("^%S+%s+(%S+)") or "")
	print("-- " .. name)
end
local function Missing(label, why)
	Check(label .. ": handler found", false, why)
end

local db = ns.db
db.enabled = true

-- 1. Effects.lua nearFrame (NAME_PLATE_UNIT_ADDED / REMOVED / UNIT_FACTION): the unit is compared with "player"
--    and keys nearKinds, nearLevels, nearPlates, nearEnemies, nearSeen. Partial work before the unit: none.
Section("1 Effects nearFrame")
do
	local frame, handler = HandlerAt("Effects.lua", 'ns.plates.nearFrame:SetScript("OnEvent"')
	if not frame then Missing("1 nearFrame", handler) else
		local p = ns.plates
		-- plain: a faction change of "player" clears every kept kind; a kept plate unit's own kind goes; a unit with no plate is left
		p.nearKinds = { nameplate1 = true, nameplate2 = false }
		local ok = Fire(frame, handler, "UNIT_FACTION", "player")
		Check("1 plain UNIT_FACTION player: no error, kinds cleared", ok and next(p.nearKinds) == nil)
		p.nearKinds = { nameplate1 = true, nameplate2 = false }
		ok = Fire(frame, handler, "UNIT_FACTION", "nameplate1")
		Check("1 plain UNIT_FACTION nameplate1: its kind goes, the other stays", ok and p.nearKinds.nameplate1 == nil and p.nearKinds.nameplate2 == false)
		p.nearKinds = { nameplate1 = true }
		ok = Fire(frame, handler, "UNIT_FACTION", "party1")
		Check("1 plain UNIT_FACTION party1 (no plate): nothing changed", ok and p.nearKinds.nameplate1 == true)
		p.nearLevels, p.nearPlates = { nameplate1 = 5 }, { nameplate1 = {} }
		ok = Fire(frame, handler, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
		Check("1 plain REMOVED nameplate1: kept data cleared", ok and p.nearLevels.nameplate1 == nil and p.nearPlates.nameplate1 == nil)
		ok = Fire(frame, handler, "UNIT_FACTION", nil)
		Check("1 plain UNIT_FACTION nil: no error", ok)
		for _, event in ipairs({ "UNIT_FACTION", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
			SecretCase("1 secret " .. event, frame, handler, event)
		end
	end
end


-- 2. PlateParts.lua plate counter (NAME_PLATE_UNIT_ADDED / REMOVED / PLAYER_ENTERING_WORLD): up counts, units[unit]
--    is the kept list. The count is done BEFORE the unit is used, so a skip keeps the count (the partial work that
--    ran before the failing line stays) and only leaves the secret out of the list.
Section("2 PlateParts counter")
do
	local frame, handler = HandlerAt("Plates/PlateParts.lua", 'ns.plateMarkCheck.counter:SetScript("OnEvent"')
	if not frame then Missing("2 counter", handler) else
		local mc = ns.plateMarkCheck
		mc.up, mc.units = 0, {}
		local ok = Fire(frame, handler, "NAME_PLATE_UNIT_ADDED", "nameplate1")
		Check("2 plain ADDED nameplate1: counted and listed", ok and mc.up == 1 and mc.units.nameplate1 == true)
		ok = Fire(frame, handler, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
		Check("2 plain REMOVED nameplate1: counted down and unlisted", ok and mc.up == 0 and mc.units.nameplate1 == nil)
		mc.up, mc.units = 0, {}
		SecretCase("2 secret ADDED", frame, handler, "NAME_PLATE_UNIT_ADDED")
		Check("2 secret ADDED: still counted (the work before the unit stays), not listed", mc.up == 1 and next(mc.units) == nil, mc.up)
		SecretCase("2 secret REMOVED", frame, handler, "NAME_PLATE_UNIT_REMOVED")
		Check("2 secret REMOVED: still counted down", mc.up == 0, mc.up)
	end
end

-- 3. PlateParts.lua main watcher (UNIT_FACTION, UNIT_THREAT_SITUATION_UPDATE, UNIT_TARGET, plate events ...): unit:find,
--    SELF_UNITS[unit], GetNamePlateForUnit(unit). The guard goes first (events with no unit pass nil).
Section("3 PlateParts watcher")
do
	local frame, handler = HandlerAt("Plates/PlateParts.lua", 'watcher:SetScript("OnEvent", ns.Profiled("Plate parts events"')
	if not frame then Missing("3 watcher", handler) else
		for _, event in ipairs({ "UNIT_FACTION", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
			local ok = Fire(frame, handler, event, "nameplate1")
			Check("3 plain " .. event .. " nameplate1: no error", ok)
		end
		local ok = Fire(frame, handler, "UNIT_FACTION", "party1")
		Check("3 plain UNIT_FACTION party1: no error", ok)
		ok = Fire(frame, handler, "GROUP_ROSTER_UPDATE", nil)
		Check("3 plain GROUP_ROSTER_UPDATE nil: no error", ok)
		-- (THREAT and TARGET reach the unit only with a Target Arrow level and an aggro row on: the levels table is
		-- shared for tests, AggroRowsOn is a file local set through the handler's own upvalue, no code change.
		-- ADDED / REMOVED hand the unit to GetNamePlateForUnit: section 12.)
		ns.plateMarkCheck.levels.TargetArrow = 1
		for i = 1, 60 do
			local name = debug.getupvalue(handler, i)
			if not name then break end
			if name == "AggroRowsOn" then debug.setupvalue(handler, i, function() return true end) end
		end
		for _, event in ipairs({ "UNIT_FACTION", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_TARGET" }) do
			SecretCase("3 secret " .. event, frame, handler, event)
		end
		ns.plateMarkCheck.levels.TargetArrow = nil
	end
end

-- 4. PlateParts.lua healthWatch (UNIT_HEALTH, UNIT_MAXHEALTH, UNIT_HEALTH_FREQUENT, every unit): the hottest. The Fill
--    tick off still unregisters first (that stays); only the unit line is guarded.
Section("4 PlateParts healthWatch")
do
	local frame, handler = HandlerAt("Plates/PlateParts.lua", 'healthWatch:SetScript("OnEvent"')
	if not frame then Missing("4 healthWatch", handler) else
		-- (The Fill tick is a setting behind a page switch; the handler asks Fill.On() first, a field of the
		-- handler's own Fill table: set here so the handler goes on to the unit, no code change.)
		local Fill = Upvalue(handler, "Fill")
		Check("4 setup: Fill is reachable as an upvalue", type(Fill) == "table")
		if type(Fill) == "table" then Fill.On = function() return true end end
		for _, unit in ipairs({ "nameplate1", "player", "party1" }) do
			local ok = Fire(frame, handler, "UNIT_HEALTH", unit)
			Check("4 plain UNIT_HEALTH " .. unit .. ": no error", ok)
		end
		local ok = Fire(frame, handler, "UNIT_HEALTH", nil)
		Check("4 plain UNIT_HEALTH nil: no error", ok)
		for _, event in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEALTH_FREQUENT" }) do
			SecretCase("4 secret " .. event, frame, handler, event)
		end
	end
end

-- 5. PlateGuild.lua watcher (NAME_PLATE_UNIT_ADDED / REMOVED, UNIT_NAME_UPDATE: every unit): unit:find.
Section("5 PlateGuild watcher")
do
	local frame, handler = HandlerAt("Plates/PlateGuild.lua", 'watcher:SetScript("OnEvent"')
	if not frame then Missing("5 watcher", handler) else
		for _, unit in ipairs({ "nameplate1", "party1" }) do
			local ok = Fire(frame, handler, "UNIT_NAME_UPDATE", unit)
			Check("5 plain UNIT_NAME_UPDATE " .. unit .. ": no error", ok)
		end
		local ok = Fire(frame, handler, "PLAYER_REGEN_ENABLED", nil)
		Check("5 plain PLAYER_REGEN_ENABLED: no error", ok)
		for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_NAME_UPDATE" }) do
			SecretCase("5 secret " .. event, frame, handler, event)
		end
	end
end

-- 6. Frames.lua durability and pet watchers: unit == "player" (unfiltered events, so other units arrive).
Section("6 Frames durability and pet")
do
	local frame, handler = HandlerAt("Frames.lua", 'durabilityWatcher:SetScript("OnEvent"')
	if not frame then Missing("6 durability", handler) else
		for _, unit in ipairs({ "player", "party1" }) do
			local ok = Fire(frame, handler, "UNIT_INVENTORY_CHANGED", unit)
			Check("6 plain durability UNIT_INVENTORY_CHANGED " .. unit .. ": no error", ok)
		end
		SecretCase("6 secret durability UNIT_INVENTORY_CHANGED", frame, handler, "UNIT_INVENTORY_CHANGED")
	end
	frame, handler = HandlerAt("Frames.lua", 'petWatcher:SetScript("OnEvent", function(_, event, unit)')
	if not frame then Missing("6 pet", handler) else
		for _, unit in ipairs({ "player", "party1" }) do
			local ok = Fire(frame, handler, "UNIT_PET", unit)
			Check("6 plain pet UNIT_PET " .. unit .. ": no error", ok)
		end
		SecretCase("6 secret pet UNIT_PET", frame, handler, "UNIT_PET")
	end
end

-- 7. QuestGlow.lua plate look events (NAME_PLATE_UNIT_ADDED / REMOVED / UNIT_QUEST_LOG_CHANGED): glow.plateIndex[unit],
--    recheck[unit], givers[unit], unit == "player". Reached only while listening; the gates (FeatureOn, OldWay, look.askedAt)
--    are file locals: the test sets them through the handler's own upvalues, no code change.
Section("7 QuestGlow events")
do
	local frame, handler = HandlerAt("Visions/QuestGlow.lua", 'events:SetScript("OnEvent", ns.Profiled("Quest givers plate look"')
	if not frame then Missing("7 QuestGlow", handler) else
		local glow, look = Upvalue(handler, "glow"), Upvalue(handler, "look")
		local setup = glow and look and Upvalue(handler, "FeatureOn") and Upvalue(handler, "OldWay")
		Check("7 setup: glow, look, FeatureOn and OldWay are reachable as upvalues", setup ~= nil and setup ~= false)
		if setup then
			local function Gates()
				glow.listening = true
				look.askedAt = GetTime()
				for i = 1, 60 do
					local name = debug.getupvalue(handler, i)
					if not name then break end
					if name == "FeatureOn" then debug.setupvalue(handler, i, function() return true end) end
					if name == "OldWay" then debug.setupvalue(handler, i, function() return false end) end
				end
			end
			Gates()
			glow.plateIndex, glow.recheck, glow.givers = { nameplate1 = true }, {}, { nameplate1 = true }
			local ok = Fire(frame, handler, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
			Check("7 plain REMOVED nameplate1: giver let go", ok and glow.givers.nameplate1 == nil)
			Gates()
			for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_QUEST_LOG_CHANGED" }) do
				Gates()
				SecretCase("7 secret " .. event, frame, handler, event)
			end
		end
	end
end

-- 8. QuestMobs.lua token watcher (plate events and the unit-token changes): tokenAnswers[token] = nil with the event's unit.
Section("8 QuestMobs token watcher")
do
	local frame, handler = HandlerAt("Visions/QuestMobs.lua", 'tokenWatcher:SetScript("OnEvent"')
	if not frame then Missing("8 tokenWatcher", handler) else
		local answers = Upvalue(handler, "tokenAnswers")
		Check("8 setup: tokenAnswers is reachable as an upvalue", type(answers) == "table")
		if type(answers) == "table" then
			answers.nameplate1, answers.targettarget, answers.keep = {}, {}, {}
			local ok = Fire(frame, handler, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
			Check("8 plain REMOVED nameplate1: its answer goes, others stay", ok and answers.nameplate1 == nil and answers.keep ~= nil)
			ok = Fire(frame, handler, "PLAYER_TARGET_CHANGED", nil)
			Check("8 plain PLAYER_TARGET_CHANGED: target and targettarget go", ok and answers.targettarget == nil and answers.keep ~= nil)
			for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
				SecretCase("8 secret " .. event, frame, handler, event)
			end
		end
	end
end

-- 9. HealVisionFrames.lua plate watcher (NAME_PLATE_UNIT_REMOVED): ReleasePlate(unit), plateParts/plateSeen/keptLevels[unit], hoverUnit == unit.
Section("9 HealVisionFrames plate watcher")
do
	-- (The file's own test hook, ns.HealVisionTestEvent, holds the frame as its upvalue.)
	local frame = Upvalue(ns.HealVisionTestEvent, "plateWatch")
	local handler = frame and Unwrapped(frame:GetScript("OnEvent"))
	if not (frame and handler) then Missing("9 plateWatch", "ns.HealVisionTestEvent has no plateWatch upvalue") else
		local parts = Upvalue(handler, "plateParts")
		Check("9 setup: plateParts is reachable as an upvalue", type(parts) == "table")
		if type(parts) == "table" then
			parts.nameplate1 = {}
			local ok = Fire(frame, handler, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
			Check("9 plain REMOVED nameplate1: its parts go", ok and parts.nameplate1 == nil)
			SecretCase("9 secret REMOVED", frame, handler, "NAME_PLATE_UNIT_REMOVED")
		end
	end
end

-- 10. EmoteVision.lua LevelChanged (UNIT_LEVEL, with the Level moment ticked): unit:find("^party%d").
Section("10 EmoteVision UNIT_LEVEL")
do
	local watcher
	for _, frame in ipairs(wow.frames) do
		local onEvent = Unwrapped(frame._scripts and frame._scripts.OnEvent)
		local info = onEvent and debug.getinfo(onEvent, "S")
		if info and info.source:find("EmoteVision.lua", 1, true) and frame._events.CHAT_MSG_TEXT_EMOTE then watcher = frame end
	end
	if not watcher then Missing("10 EmoteVision", "no watcher frame") else
		local handler = Unwrapped(watcher._scripts.OnEvent)
		local nameLink = Upvalue(handler, "nameLink")
		local MOMENT = nameLink and Upvalue(nameLink.Ticked, "MOMENT")
		Check("10 setup: the Level moment is reachable", MOMENT ~= nil and MOMENT.Level ~= nil)
		if MOMENT and MOMENT.Level then
			db[MOMENT.Level.on] = true
			db.enabled, db.visions, db.emoteVision = true, true, true
			ns.BumpSettings()
			Check("10 setup: the Level moment is ticked", nameLink.Ticked("Level") == true)
			for _, unit in ipairs({ "party1", "raid2", "player", "nameplate1" }) do
				local ok = Fire(watcher, handler, "UNIT_LEVEL", unit)
				Check("10 plain UNIT_LEVEL " .. unit .. ": no error", ok)
			end
			SecretCase("10 secret UNIT_LEVEL", watcher, handler, "UNIT_LEVEL")
		end
	end
end

-- 12. Group C (2026-12-16, user OK): plate EVENT units handed to C_NamePlate.GetNamePlateForUnit (and WakeFor's memo
--     compare) with no secret check. Event unit args were plain in the dungeon probes (0 of ~1,700); this is insurance
--     for a place where one comes secret (a battleground is untested). GetNamePlateForUnit is wrapped here to raise on
--     a secret as the game's does (rule forever.secrets.string-operations-tainted). Skip only, no substitute.
Section("12 Group C plate event units")
-- luacheck: push ignore 122
do
	local real = C_NamePlate.GetNamePlateForUnit
	C_NamePlate.GetNamePlateForUnit = function(unit)
		if Secret.Is(unit) then Secret.touches = Secret.touches + 1 error("GetNamePlateForUnit on a secret value", 2) end
		return real and real(unit) or nil
	end
	-- 12a WakeFor (Effects targetWatch and Core's tick wake both call it): a secret unit wakes (what WakeForNow answers when
	--     the game won't say); the memo is not touched with it. Plain answers are the old code's.
	do
		Secret.Reset()
		local ok, answer = pcall(ns.plates.WakeFor, "NAME_PLATE_UNIT_ADDED", SECRET)
		section = "12-WakeFor"
		Cell("NAME_PLATE_UNIT_ADDED", SECRET, ok, Secret.asked[SECRET] or 0)
		Check("12a WakeFor(secret): no error", ok, ok and nil or tostring(answer):match("^[^\n]*"))
		Check("12a WakeFor(secret): wakes (true)", ok and answer == true, tostring(answer))
		Check("12a WakeFor(secret): issecretvalue asked, nothing used it", (Secret.asked[SECRET] or 0) > 0 and Secret.touches == 0,
			(Secret.asked[SECRET] or 0) .. " asked, " .. Secret.touches .. " uses")
		Check("12a WakeFor(secret): the memo does not keep the secret", ns.plates.wakeMemo.unit ~= SECRET)
		local ok2, plain = pcall(ns.plates.WakeFor, "NAME_PLATE_UNIT_ADDED", "nameplate1")
		Check("12a WakeFor(plain): no error, a boolean", ok2 and type(plain) == "boolean")
	end
	-- 12b Effects targetWatch and markerWatcher, Core's tick event handler
	do
		local frame, handler = HandlerAt("Effects.lua", 'targetWatch:SetScript("OnEvent"')
		if not frame then Missing("12b targetWatch", handler) else
			SecretCase("12b secret targetWatch ADDED", frame, handler, "NAME_PLATE_UNIT_ADDED")
			SecretCase("12b secret targetWatch REMOVED", frame, handler, "NAME_PLATE_UNIT_REMOVED")
		end
		frame, handler = HandlerAt("Effects.lua", 'markerWatcher:SetScript("OnEvent"')
		if not frame then Missing("12b markerWatcher", handler) else
			frame.all = false
			SecretCase("12b secret markerWatcher ADDED", frame, handler, "NAME_PLATE_UNIT_ADDED")
			Check("12b secret markerWatcher ADDED: falls back to every plate (all = true)", frame.all == true)
		end
		frame, handler = HandlerAt("Core.lua", 'ticker:SetScript("OnEvent", ns.Profiled("Core events"')
		if not frame then Missing("12b Core ticker", handler) else
			SecretCase("12b secret Core ADDED", frame, handler, "NAME_PLATE_UNIT_ADDED")
		end
	end
	-- 12c Plates/PlateParts main watcher: the unit goes to GetNamePlateForUnit after the UNIT_FACTION filter
	do
		local frame, handler = HandlerAt("Plates/PlateParts.lua", 'watcher:SetScript("OnEvent", ns.Profiled("Plate parts events"')
		if not frame then Missing("12c PlateParts watcher", handler) else
			for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
				SecretCase("12c secret PlateParts " .. event, frame, handler, event)
			end
		end
	end
	-- 12d the per-feature plate watchers: each runs only while its feature is live (gates set through upvalues, no code change)
	do
		local frame, handler = HandlerAt("Plates/PlateSleep.lua", 'watcher:SetScript("OnEvent", function(_, event, unit)')
		if not frame then Missing("12d PlateSleep", handler) else
			SecretCase("12d secret PlateSleep REMOVED", frame, handler, "NAME_PLATE_UNIT_REMOVED")
		end
		frame, handler = HandlerAt("Plates/PlateRowLook.lua", 'watcher:SetScript("OnEvent", function(_, event, unit)')
		if not frame then Missing("12d PlateRowLook", handler) else
			local applied = Upvalue(handler, "applied")
			Check("12d setup: PlateRowLook applied is reachable", type(applied) == "table")
			if type(applied) == "table" then
				applied[{}] = true
				for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
					SecretCase("12d secret PlateRowLook " .. event, frame, handler, event)
				end
			end
		end
		frame, handler = HandlerAt("Plates/PlateLayout.lua", 'events:SetScript("OnEvent", function(self, event, name)')
		if not frame then Missing("12d PlateLayout", handler) else
			SecretCase("12d secret PlateLayout ADDED", frame, handler, "NAME_PLATE_UNIT_ADDED")
		end
		frame, handler = HandlerAt("Plates/NameRowLook.lua", 'watcher:SetScript("OnEvent", function(_, event, unit)')
		if not frame then Missing("12d NameRowLook", handler) else
			local rowOf = Upvalue(handler, "rowOf")
			Check("12d setup: NameRowLook rowOf is reachable", type(rowOf) == "table")
			if type(rowOf) == "table" then
				rowOf[{}] = true
				for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
					SecretCase("12d secret NameRowLook " .. event, frame, handler, event)
				end
			end
		end
		frame, handler = HandlerAt("Style/PlateCastStyle.lua", 'watcher:SetScript("OnEvent", function(self, event, unit)')
		if not frame then Missing("12d PlateCastStyle", handler) else
			SecretCase("12d secret PlateCastStyle ADDED", frame, handler, "NAME_PLATE_UNIT_ADDED")
		end
		frame, handler = HandlerAt("Style/PlateHealthStyle.lua", 'watcher:SetScript("OnEvent", function(self, event, unit)')
		if not frame then Missing("12d PlateHealthStyle", handler) else
			SecretCase("12d secret PlateHealthStyle ADDED", frame, handler, "NAME_PLATE_UNIT_ADDED")
		end
	end
	-- 12e AddonSupport.AfterPlateAdded (a watcher made per calling addon); the callback must not run for a secret unit
	do
		local ran = 0
		local before = #wow.frames
		ns.AfterPlateAdded(function() ran = ran + 1 end)
		local frame = wow.frames[#wow.frames]
		local handler = #wow.frames > before and Unwrapped(frame._scripts and frame._scripts.OnEvent)
		if not handler then Missing("12e AfterPlateAdded", "no new frame") else
			SecretCase("12e secret AfterPlateAdded ADDED", frame, handler, "NAME_PLATE_UNIT_ADDED")
			Check("12e secret AfterPlateAdded: the callback did not run", ran == 0, ran)
		end
	end
	-- 12f CardMoments Spot (the Rare spotted card, per plate added): the unit goes to UnitClassification, UnitExists, UnitName ...
	do
		local frame, handler = HandlerAt("Visions/CardMoments.lua", 'watcher:SetScript("OnEvent", ns.Profiled("Card moments events"')
		if not frame then Missing("12f CardMoments", handler) else
			local was = ns.CardOn
			ns.CardOn = function() return true end
			SecretCase("12f secret CardMoments ADDED", frame, handler, "NAME_PLATE_UNIT_ADDED")
			ns.CardOn = was
		end
	end
	-- 12g functions that take a plate's unit token (a plate field or an event arg): a secret answers "no" and touches nothing
	do
		for _, case in ipairs({ { "HealVisionPlateUnit", ns.HealVisionPlateUnit }, { "IsQuestMob", ns.IsQuestMob } }) do
			if type(case[2]) ~= "function" then Missing("12g " .. case[1], "not a function") else
				Secret.Reset()
				local ok, answer = pcall(case[2], SECRET)
				section = "12-" .. case[1]
				Cell("call", SECRET, ok, Secret.asked[SECRET] or 0)
				Check("12g " .. case[1] .. "(secret): no error", ok, ok and nil or tostring(answer):match("^[^\n]*"))
				Check("12g " .. case[1] .. "(secret): false", ok and not answer, tostring(answer))
				Check("12g " .. case[1] .. "(secret): issecretvalue asked, nothing used it", (Secret.asked[SECRET] or 0) > 0 and Secret.touches == 0,
					(Secret.asked[SECRET] or 0) .. " asked, " .. Secret.touches .. " uses")
			end
		end
	end
	C_NamePlate.GetNamePlateForUnit = real
end
-- luacheck: pop

-- 13. Group D hits (2026-12-16, Tools/offline/secretlint.py): two handlers that compared the event's unit with "player"
--     unguarded. A secret unit counts as "not the player's": skipped, as the old compare's error stopped them at the same line.
Section("13 Group D unit compares")
do
	local frame, handler = HandlerAt("UI/CooldownRing.lua", 'watcher:SetScript("OnEvent", function(_, event, unit, _, spellID)')
	if not frame then Missing("13a CooldownRing", handler) else
		local ok = Fire(frame, handler, "UNIT_AURA", "party1")
		Check("13a plain UNIT_AURA party1: no error", ok)
		for _, event in ipairs({ "UNIT_AURA", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_SPELLCAST_SUCCEEDED" }) do
			SecretCase("13a secret CooldownRing " .. event, frame, handler, event)
		end
	end
	frame, handler = HandlerAt("UI/Tracking.lua", 'changeWatcher:SetScript("OnEvent", function(_, event, unit)')
	if not frame then Missing("13b Tracking", handler) else
		local idx
		for i = 1, 20 do
			if debug.getupvalue(handler, i) == "trackingChanged" then idx = i break end
		end
		Check("13b setup: trackingChanged is an upvalue", idx ~= nil)
		if idx then
			local function Changed() return select(2, debug.getupvalue(handler, idx)) end
			debug.setupvalue(handler, idx, false)
			Fire(frame, handler, "UNIT_AURA", "party1")
			Check("13b plain UNIT_AURA party1: not marked changed", Changed() == false)
			Fire(frame, handler, "UNIT_AURA", "player")
			Check("13b plain UNIT_AURA player: marked changed", Changed() == true)
			debug.setupvalue(handler, idx, false)
			SecretCase("13b secret Tracking UNIT_AURA", frame, handler, "UNIT_AURA")
			Check("13b secret UNIT_AURA: not marked changed (skipped)", Changed() == false)
		end
	end
end

-- 14. Plate name / GUID values (Tools/secret-guard-review.md, Group C "plate name / GUID values", 2026-12-16). Not event units:
--     the VALUES a handler reads. A secret string's tostring/find/index errors; each site asks issecretvalue first and skips
--     (same outcome as the error it used to throw or swallow). LIMIT as above: == cannot raise in Lua 5.1, so for a compare the
--     tripwire is "issecretvalue asked" (CELL "used" = no error but never asked, the old code).
-- luacheck: push ignore 121 122
Section("14 plate name and GUID values")
do
	-- (a) CardMoments combat log (COMBAT_LOG_EVENT_UNFILTERED): sub, source and dest are plain or secret.
	local frame, handler = HandlerAt("Visions/CardMoments.lua", 'watcher:SetScript("OnEvent", ns.Profiled("Card moments events"')
	if not frame then Missing("14a CardMoments combat log", handler) else
		local realOn, realInfo = ns.CardOn, CombatLogGetCurrentEventInfo
		ns.CardOn = function(id) return id == "streak" end
		local mine, realGuid = "Player-1-A", UnitGUID
		UnitGUID = function() return mine end
		local function Streak()
			for i = 1, 60 do
				local name, value = debug.getupvalue(handler, i)
				if not name then break end
				if name == "streak" then return value end
			end
		end
		local function Cle(sub, source, dest)
			CombatLogGetCurrentEventInfo = function() return 0, sub, false, source, "", 0, 0, dest, nil end
			Secret.Reset()
			local ok, err = xpcall(function() return handler(frame, "COMBAT_LOG_EVENT_UNFILTERED") end, debug.traceback)
			local asked = 0
			for _, v in ipairs({ sub, source, dest }) do
				if Secret.Is(v) then asked = asked + (Secret.asked[v] or 0) end
			end
			return ok, err, asked, Secret.touches
		end
		local function Kind(_, event, kind, ok, asked)
			section = "14a-cardmoments-cleu"
			local key = ("client=%s handler=%s event=%s unit=%s"):format(client, section, event, kind)
			print(("CELL eventunitsecret | %s: %s"):format(key, not ok and "error" or (kind == "secret" and (asked > 0 and "skipped" or "used")) or "ok"))
		end
		local before = Streak()
		local ok, err = Cle("PARTY_KILL", mine, "Creature-0-1")
		Check("14a plain PARTY_KILL of a creature: no error, no kill counted", ok and Streak() == before, ok and nil or tostring(err):match("^[^\n]*"))
		Kind("14a", "PARTY_KILL-creature", "plain", ok, 0)
		ok, err = Cle("PARTY_KILL", mine, "Player-1-2B")
		Check("14a plain PARTY_KILL of a player: no error, kill counted (same as before)", ok and Streak() == before + 1, ok and nil or tostring(err):match("^[^\n]*"))
		Kind("14a", "PARTY_KILL-player", "plain", ok, 0)
		ok = Cle("SPELL_DAMAGE", "x", "y")
		Check("14a plain other event: no error", ok)
		for _, case in ipairs({ { "sub", SECRET, mine, "Player-1-2B" }, { "source", "PARTY_KILL", SECRET, "Player-1-2B" },
			{ "dest", "PARTY_KILL", mine, SECRET } }) do
			local streakBefore = Streak()
			local ok2, err2, asked, touches = Cle(case[2], case[3], case[4])
			Check("14a secret " .. case[1] .. ": no error", ok2, ok2 and nil or tostring(err2):match("^[^\n]*"))
			Check("14a secret " .. case[1] .. ": nothing used the secret", touches == 0, touches .. " uses")
			Check("14a secret " .. case[1] .. ": issecretvalue asked", asked > 0)
			Check("14a secret " .. case[1] .. ": no kill counted", Streak() == streakBefore)
			Kind("14a", "PARTY_KILL-" .. case[1], "secret", ok2, asked)
		end
		ns.CardOn, CombatLogGetCurrentEventInfo, UnitGUID = realOn, realInfo, realGuid
	end

	-- (b) TooltipParts IsPlayerUnit (upvalue of ns.TooltipLinesToCut): a secret GUID answers false, never an error.
	section = "14b-tooltipparts-isplayer"
	local isPlayer = ns.TooltipLinesToCut and Upvalue(ns.TooltipLinesToCut, "IsPlayerUnit")
	if type(isPlayer) ~= "function" then Missing("14b TooltipParts IsPlayerUnit", "no upvalue IsPlayerUnit of ns.TooltipLinesToCut") else
		local realGuid, realIsPlayer = UnitGUID, UnitIsPlayer
		local function Run(guid, flag)
			UnitGUID = function() return guid end
			UnitIsPlayer = function() return flag end
			Secret.Reset()
			local ok, res = pcall(isPlayer, "mouseover")
			return ok, res, (Secret.Is(guid) and (Secret.asked[guid] or 0) or 0), Secret.touches
		end
		local ok, res = Run("Player-1-2B", false)
		Check("14b plain player GUID (flag false): true as before", ok and res == true)
		ok, res = Run("Creature-0-1", false)
		Check("14b plain creature GUID: false as before", ok and res == false)
		ok, res = Run("Creature-0-1", true)
		Check("14b UnitIsPlayer true: true, GUID not needed", ok and res == true)
		local ok2, res2, asked, touches = Run(SECRET, false)
		Check("14b secret GUID: no error", ok2, ok2 and nil or tostring(res2):match("^[^\n]*"))
		Check("14b secret GUID: answers false (what the swallowed error gave)", ok2 and res2 == false)
		Check("14b secret GUID: nothing used the secret", touches == 0, touches .. " uses")
		Check("14b secret GUID: issecretvalue asked", asked > 0)
		print(("CELL eventunitsecret | client=%s handler=%s event=IsPlayerUnit unit=secret: %s"):format(client, section,
			not ok2 and "error" or (asked > 0 and "skipped" or "used")))
		-- (Said only when nothing tells, 2027-01-02, B363: a mob's hidden GUID with the rest readable is a plain no. playerunitmatrix.lua.)
		local realControlled = UnitPlayerControlled
		UnitPlayerControlled = function() return Secret.New("boolean") end
		ok2, res2, asked, touches = Run(Secret.New("string"), Secret.New("boolean"))
		Check("14b nothing readable: no error, answers false", ok2 and res2 == false, tostring(res2))
		Check("14b nothing readable: nothing used the secret", touches == 0 and asked > 0, touches .. " uses")
		UnitPlayerControlled = realControlled
		UnitGUID, UnitIsPlayer = realGuid, realIsPlayer
	end

	-- (c) Effects ShowsQuestObjective (test of the "tipquest" kind in HIDE_KINDS): a secret line answers false, never an error.
	section = "14c-effects-questobjective"
	local function FindUpvalue(root, wanted, seen, depth)
		seen = seen or {}
		if type(root) ~= "function" or seen[root] or depth > 5 then return nil end
		seen[root] = true
		for i = 1, 80 do
			local name, value = debug.getupvalue(root, i)
			if not name then break end
			if name == wanted then return value end
			local found = type(value) == "function" and FindUpvalue(value, wanted, seen, depth + 1)
			if found then return found end
		end
	end
	local kinds
	do
		local seen = {}
		for _, fn in pairs(ns) do
			if type(fn) == "function" then kinds = kinds or FindUpvalue(fn, "HIDE_KINDS", seen, 0) end
		end
	end
	local test
	for _, kind in ipairs(kinds or {}) do if kind.word == "tipquest" then test = kind.test end end
	if not test then Missing("14c Effects ShowsQuestObjective", "no HIDE_KINDS tipquest test reachable from an ns function") else
		local function Tip(lines)
			return { NumLines = function() return #lines end }
		end
		local realG = {}
		local function Set(texts)
			for i = 1, 4 do
				local key = "GameTooltipTextLeft" .. i
				realG[key] = realG[key] == nil and (_G[key] == nil and false or _G[key]) or realG[key]
				_G[key] = texts[i] ~= nil and { GetText = function() return texts[i] end } or nil
			end
		end
		local function Run(texts)
			Set(texts)
			Secret.Reset()
			local ok, res = pcall(test, Tip(texts))
			local asked = 0
			for _, v in ipairs(texts) do if Secret.Is(v) then asked = asked + (Secret.asked[v] or 0) end end
			return ok, res, asked, Secret.touches
		end
		-- (The harness's catch-all stubs make the quest log loop raise inside the code's own pcall: give it an empty log.)
		local realLog = C_QuestLog
		C_QuestLog = { GetNumQuestLogEntries = function() return 0 end, GetInfo = function() end }
		local ok, res = Run({ "Mob Name", "Level 3" })
		Check("14c plain lines, no quest line: false, no error", ok and not res)
		local ok2, res2, asked, touches = Run({ SECRET, " - 1/2 Boars slain" })
		Check("14c secret line: no error", ok2, ok2 and nil or tostring(res2):match("^[^\n]*"))
		Check("14c secret line: answers no", ok2 and not res2)
		Check("14c secret line: nothing used the secret", touches == 0, touches .. " uses")
		Check("14c secret line: issecretvalue asked", asked > 0)
		print(("CELL eventunitsecret | client=%s handler=%s event=ShowsQuestObjective unit=secret: %s"):format(client, section,
			not ok2 and "error" or (asked > 0 and "skipped" or "used")))
		for key, value in pairs(realG) do _G[key] = value or nil end
		C_QuestLog = realLog
	end
end

-- luacheck: pop
-- 11. The skip's log: one 'safety' line per place, once a session, counted over the whole run.
do
	local places = { "Enemies in yd fade plate events", "Plate marks counter", "Plate parts threat and target events",
		"Plate parts faction events", "Plate health fill events", "Plate guild events", "Durability watcher",
		"Pet happiness watcher", "Quest givers plate look events", "Quest mobs token watcher", "Heal Vision plate events",
		"Emote Vision level events",
		"Plate wake", "Plate parts plate events", "Plate sleep events", "Row look plate events", "Plate layout plate events",
		"Name row look plate events", "Plate cast style plate events", "Plate health style plate events",
		"Addon support plate added", "Rare spotted card plate added", "Heal Vision plate unit", "Quest mob read",
		"Marker watcher plate added", "Core plate added",
		"Drain ring events", "Tracking change events",
		"Kill streak combat log", "Tooltip player unit" }
	local seen = {}
	for _, line in ipairs(safetyLines) do
		for _, place in ipairs(places) do
			if line:find(place, 1, true) == 1 then seen[place] = (seen[place] or 0) + 1 end
		end
	end
	local missing, twice = {}, {}
	for _, place in ipairs(places) do
		if not seen[place] then missing[#missing + 1] = place elseif seen[place] > 1 then twice[#twice + 1] = place end
	end
	Check("11 every place logged its skip", #missing == 0, table.concat(missing, "; "))
	Check("11 each logged once (the cases fired each several times)", #twice == 0, table.concat(twice, "; "))
	Check("11 no other safety line", #safetyLines == #places, #safetyLines .. " lines")
end


print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
