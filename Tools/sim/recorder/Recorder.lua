-- CinematicRecorder (Tools/sim-plan.md part 1): records what the game sends
-- while you play, for Cinematic's replay bench. Run it alone (no other
-- addons): the recording is then the game itself.
--   /simrec start <name> [note]   every game setting Cinematic can turn on, on
--                                 (CVars.lua), held; then every event and what
--                                 changed, till stop
--   /simrec mark <text>           a line in the recording ("pull starts")
--   /simrec stop                  your settings back; /reload or log out to save it
--   /simrec status | list | delete <name> | every <seconds> | combatlog on|off
-- Tools/sim/convert.py turns a saved recording into a scenario file (names
-- hidden there, so a raw recording never leaves this PC).
--
-- Only watches: RegisterAllEvents (rule forever.events.registerallevents) and
-- reads; it never replaces or hooks a game function.
-- luacheck: globals CinematicRecorderDB SLASH_SIMREC1
local _, ns = ...
local Core = ns.SimCore

local MAX_SECONDS, MAX_BYTES = 300, 4 * 1024 * 1024 -- (stops itself past either, and says so)
local SNAPSHOT_EVERY = 0.2 -- (seconds; /simrec every)

local function Say(text)
	DEFAULT_CHAT_FRAME:AddMessage("|cffe0b050Recorder:|r " .. text)
end

local function ClientName()
	local toc = select(4, GetBuildInfo()) or 0
	if toc >= 110000 then return "retail" end
	if toc >= 16000 and toc < 17000 then return "forever" end
	if toc < 20000 then return "classic_era" end
	return "classic"
end

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value) or false
end

-- One value as text, typed for the converter: s:text, n:12, b:true, x (nil),
-- ? (secret), t (a table), f (a function). Tabs and line breaks in text
-- become spaces (the line's separators).
local function Encode(value)
	if Secret(value) then return "?" end
	local kind = type(value)
	if kind == "nil" then return "x" end
	if kind == "string" then return "s:" .. value:gsub("[\t\r\n]", " ") end
	if kind == "number" then return "n:" .. tostring(value) end
	if kind == "boolean" then return "b:" .. tostring(value) end
	return kind:sub(1, 1)
end

-- The recording under way ----------------------------------------------------------
local rec -- { name, started, lines, bytes, frames, events, held = {name -> value}, ... }
local ticker = CreateFrame("Frame") -- (frame lengths and snapshots: shown, no parent: rule all.frame.onupdate-visible-only)
local since = 0

-- On screen while recording: a red "REC <name> 0:42" at the top, counting
-- up; gone at the stop.
local badge = CreateFrame("Frame", nil, UIParent)
badge:SetSize(260, 24)
badge:SetPoint("TOP", UIParent, "TOP", 0, -6)
badge:SetFrameStrata("TOOLTIP")
badge:Hide()
local badgeBack = badge:CreateTexture(nil, "BACKGROUND")
badgeBack:SetAllPoints()
badgeBack:SetColorTexture(0, 0, 0, 0.55)
local badgeText = badge:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
badgeText:SetPoint("CENTER")
badgeText:SetTextColor(1, 0.25, 0.25)
local badgeShown = -1
-- The plan's scenarios and how long each is recorded (Tools/sim/recording-guide.md):
-- the sign shows the target and turns green once it's reached.
local TARGETS = { ["city-still"] = 60, ["city-walk"] = 60, ["quest-solo"] = 120, ["flight"] = 90,
	["dungeon-pull"] = 60 }
local function Clock(s)
	return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end
local function Badge(name, seconds)
	local whole = math.floor(seconds)
	if whole == badgeShown then return end
	badgeShown = whole
	local target = TARGETS[name]
	-- (The client in the sign: a retail recording is its own scenario,
	-- name-retail, not comparable with Forever's.)
	local label = ("%s (%s)"):format(name, ClientName())
	if target and whole >= target then
		badgeText:SetTextColor(0.3, 1, 0.3)
		badgeText:SetText(("REC  %s  %s / %s  done: /simrec stop"):format(label, Clock(whole), Clock(target)))
	else
		badgeText:SetTextColor(1, 0.25, 0.25)
		badgeText:SetText(("REC  %s  %s%s"):format(label, Clock(whole), target and (" / " .. Clock(target)) or ""))
	end
	badge:SetWidth(math.max(160, (tonumber(badgeText:GetStringWidth()) or 0) + 24))
end

local function Now()
	return ("%.3f"):format(GetTime() - rec.started)
end

local function Add(line)
	rec.lines[#rec.lines + 1] = line
	rec.bytes = rec.bytes + #line + 4
end

local Stop -- (below)

-- The settings: Cinematic's (CVars.lua), held through the recording.
local function SetAll(r)
	local list = ns.SIM_CVARS and ns.SIM_CVARS[r.client] or {}
	r.held, r.absent, r.missed = {}, {}, {}
	CinematicRecorderDB.yours = CinematicRecorderDB.yours or {}
	for _, s in ipairs(list) do
		local now = Core.Read(s.name)
		if now == nil then
			r.absent[#r.absent + 1] = s.name
		else
			if CinematicRecorderDB.yours[s.name] == nil then CinematicRecorderDB.yours[s.name] = now end
			local _, err, back = Core.Write(s.name, s.value)
			if Core.Same(back, s.value) then
				r.held[s.name:lower()] = { name = s.name, value = s.value }
			else
				r.missed[#r.missed + 1] = ("%s=%s (want %s%s)"):format(s.name, tostring(back), s.value,
					err and (", " .. tostring(err)) or "")
			end
		end
	end
end

local function PutBack()
	local yours = CinematicRecorderDB.yours
	if not yours or not next(yours) then return 0 end
	if InCombatLockdown() then return nil end -- (secure ones: after the fight, PLAYER_REGEN_ENABLED)
	local n = 0
	for name, value in pairs(yours) do
		Core.Write(name, value)
		n = n + 1
	end
	CinematicRecorderDB.yours = nil
	return n
end

-- Each event: the units it's about looked at first (their changes written
-- before it, so the replay's handler sees what the game's did), then the
-- event, then the combat log's payload if it's read.
local UNIT_EVENTS = { PLAYER_TARGET_CHANGED = "target", PLAYER_FOCUS_CHANGED = "focus",
	UPDATE_MOUSEOVER_UNIT = "mouseover", UNIT_PET = "pet" }
local function OnEvent(event, info, ...)
	if not rec then return end
	if event == "CVAR_UPDATE" then
		local name, value = ...
		if Core.Plain(name) and Core.OwnWrite(name) then return end -- (ours: held again, or put back)
		local held = Core.Plain(name) and rec.held[name:lower()]
		if held then
			rec.changed[held.name] = (rec.changed[held.name] or 0) + 1
			if not Core.Same(value, held.value) and not InCombatLockdown() then Core.Write(held.name, held.value) end
		end
	end
	local unit = UNIT_EVENTS[event]
	local first = ...
	-- (A secret unit argument, retail in a fight: recorded as "?", not looked at.)
	if not unit and Core.Plain(first) and (event:find("^UNIT_") or event:find("^NAME_PLATE_UNIT_")) then unit = first end
	if unit and event ~= "NAME_PLATE_UNIT_REMOVED" then Core.LookUnit(unit) end
	local parts = { Now(), "e", event }
	for i = 1, select("#", ...) do parts[#parts + 1] = Encode((select(i, ...))) end
	Add(table.concat(parts, "\t"))
	if event == "NAME_PLATE_UNIT_REMOVED" and Core.Plain(first) then Core.LookUnit(first) end
	if info then
		local c = { Now(), "c", event, info[1] and "ok" or ("err:" .. tostring(info[2]):gsub("[\t\r\n]", " ")) }
		if info[1] then
			for i = 2, #info do c[#c + 1] = Encode(info[i]) end
		end
		Add(table.concat(c, "\t"))
	end
	rec.events = rec.events + 1
	if rec.bytes > MAX_BYTES then Stop("the size cap (" .. MAX_BYTES / 1024 .. " KB)") end
end

local function OnChange(unit, field, text)
	if rec then Add(table.concat({ Now(), "s", unit, field, text }, "\t")) end
end

ticker:SetScript("OnUpdate", function(_, elapsed)
	if not rec then return end
	rec.frames[#rec.frames + 1] = math.floor(elapsed * 10000 + 0.5) / 10 -- (ms, 0.1)
	since = since + elapsed
	if since >= (CinematicRecorderDB.every or SNAPSHOT_EVERY) then
		since = 0
		Core.Snapshot()
		Core.LookCursor()
	end
	Badge(rec.name, GetTime() - rec.started)
	if GetTime() - rec.started > MAX_SECONDS then Stop("the length cap (" .. MAX_SECONDS .. " s)") end
end)

local function Addons()
	local list = {}
	local num = (C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns)()
	local info = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	for i = 1, num do
		local name = info(i)
		if name and loaded(i) then list[#list + 1] = name end
	end
	table.sort(list)
	return list
end

local function Start(name, note)
	if rec then return Say("already recording " .. rec.name .. ": /simrec stop first") end
	if InCombatLockdown() then return Say("not in a fight: some of the settings can't change in one") end
	if not name or name == "" then return Say("/simrec start <name> [note]") end
	local version, build, _, toc = GetBuildInfo()
	local r = { name = name, client = ClientName(), lines = {}, bytes = 0, frames = {}, events = 0, changed = {},
		header = { name = name, note = note or "", client = ClientName(), version = tostring(version),
			build = tostring(build), toc = tostring(toc), date = date("%Y-%m-%d %H:%M:%S"),
			zone = tostring(GetRealZoneText() or ""), subzone = tostring(GetSubZoneText() or "") } }
	SetAll(r)
	Core.ForgetSnapshots()
	Core.readCombatLog = CinematicRecorderDB.readCombatLog == true
	Core.Listen("all")
	Core.onEvent, Core.onChange = OnEvent, OnChange
	r.started = GetTime()
	rec = r
	since = 0
	local addons = Addons()
	local h = r.header
	h.addons = table.concat(addons, ", ")
	h.absent = table.concat(r.absent, ", ")
	h.missed = table.concat(r.missed, ", ")
	h.combatlog = Core.readCombatLog and "payload read" or "events only (payload not read)"
	local held = {}
	for _, s in pairs(r.held) do held[#held + 1] = s.name .. "=" .. s.value end
	table.sort(held)
	h.held = table.concat(held, ", ")
	h.changedCounts = r.changed -- (closed into changedByOthers at the stop)
	-- Saved as it records: the game writes the saved table at a /reload or
	-- logout, so one cut off that way keeps what it had (closed at the next
	-- login). It used to be kept in memory till /simrec stop, and a /reload
	-- before it lost the whole recording (2026-12-01).
	CinematicRecorderDB.recordings = CinematicRecorderDB.recordings or {}
	CinematicRecorderDB.recordings[name] = { header = h, lines = r.lines, frames = r.frames }
	CinematicRecorderDB.active = name
	Core.Snapshot()
	Core.LookCursor()
	badgeShown = -1
	Badge(name, 0)
	badge:Show()
	Say(("recording %s (%s). %d settings held%s%s."):format(name, r.client, #ns.SIM_CVARS[r.client] - #r.absent - #r.missed,
		#r.absent > 0 and (", " .. #r.absent .. " not on this client") or "",
		#r.missed > 0 and (", |cffff4040" .. #r.missed .. " didn't take|r") or ""))
	if #addons > 1 then Say("|cffff4040other addons are loaded|r (" .. r.header.addons .. "): the recording is flagged") end
end

-- A saved recording's header filled in at its end: by /simrec stop (length
-- known), or at the login after it was cut off (length from its last line).
-- Gives the header and the length.
local function Close(saved, why, length)
	local h, lines, frames = saved.header, saved.lines or {}, saved.frames or {}
	if not length then
		local last = lines[#lines]
		length = last and tonumber(last:match("^([%d.]+)")) or 0
	end
	local ms, events, bytes = 0, 0, 0
	for _, f in ipairs(frames) do ms = ms + f end
	for _, line in ipairs(lines) do
		bytes = bytes + #line + 4
		if line:find("^[%d.]+\te\t") then events = events + 1 end
	end
	h.length = ("%.1f"):format(length)
	h.stopped = why
	h.events = tostring(events)
	h.bytes = tostring(bytes)
	h.fps = ("%.1f"):format(#frames > 0 and ms > 0 and #frames / (ms / 1000) or 0)
	local changed = {}
	for name, n in pairs(h.changedCounts or {}) do changed[#changed + 1] = name .. " x" .. n end
	table.sort(changed)
	h.changedCounts = nil
	h.changedByOthers = table.concat(changed, ", ")
	local flags = {}
	if (h.missed or "") ~= "" then flags[#flags + 1] = "settings didn't take" end
	if (h.addons or ""):find(",", 1, true) then flags[#flags + 1] = "other addons loaded" end
	if #changed > 0 then flags[#flags + 1] = "settings changed by something else" end
	h.flags = table.concat(flags, "; ")
	return h, length
end

function Stop(why)
	if not rec then return Say("not recording") end
	local r = rec
	rec = nil
	badge:Hide()
	Core.onEvent, Core.onChange = nil, nil
	Core.Stop()
	Core.readCombatLog = false
	local saved = CinematicRecorderDB.recordings[r.name]
	local h, length = Close(saved, why or "/simrec stop", GetTime() - r.started)
	CinematicRecorderDB.active = nil
	local back = PutBack()
	Say(("%s stopped (%s): %.0f s, %s events, %d KB%s. /reload or log out to save it.")
		:format(r.name, h.stopped, length, h.events, math.floor((tonumber(h.bytes) or 0) / 1024),
			back == nil and "; your settings go back when the fight ends" or ""))
	if h.flags ~= "" then Say("|cffff4040flagged|r: " .. h.flags) end
end

-- Login: a recording cut off (a /reload or a crash) is closed as such, and
-- your settings put back.
local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_REGEN_ENABLED")
boot:SetScript("OnEvent", function(_, event)
	CinematicRecorderDB = CinematicRecorderDB or {}
	if event == "PLAYER_LOGIN" and CinematicRecorderDB.active then
		local name = CinematicRecorderDB.active
		local saved = CinematicRecorderDB.recordings and CinematicRecorderDB.recordings[name]
		CinematicRecorderDB.active = nil
		if saved and saved.header then
			local h = Close(saved, "cut off (a /reload or a disconnect before /simrec stop): kept up to there")
			Say(("%s was cut off before /simrec stop: kept up to there (%s s, %s events)"):format(name, h.length, h.events))
		else
			Say(name .. " was cut off (a /reload or a disconnect): nothing of it was saved")
		end
	end
	if not rec and CinematicRecorderDB.yours then
		local n = PutBack()
		if n and n > 0 then Say(n .. " game settings put back as yours") end
	end
end)

SLASH_SIMREC1 = "/simrec"
SlashCmdList.SIMREC = function(msg)
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = (cmd or ""):lower()
	if cmd == "start" then
		local name, note = rest:match("^(%S+)%s*(.*)$")
		Start(name, note)
	elseif cmd == "stop" then
		Stop()
	elseif cmd == "mark" then
		if rec then
			Add(table.concat({ Now(), "m", (rest:gsub("[\t\r\n]", " ")) }, "\t"))
			Say("marked: " .. rest)
		else
			Say("not recording")
		end
	elseif cmd == "every" then
		local s = tonumber(rest)
		if s and s >= 0.05 and s <= 5 then
			CinematicRecorderDB.every = s
			Say(("snapshots every %.2f s"):format(s))
		else
			Say("/simrec every <seconds, 0.05 to 5> (now " .. (CinematicRecorderDB.every or SNAPSHOT_EVERY) .. ")")
		end
	elseif cmd == "combatlog" then
		CinematicRecorderDB.readCombatLog = rest == "on"
		-- (Forever sends addons no combat log at all: rule forever.combatlog.no-getcurrenteventinfo.)
		Say("combat log payload: " .. (rest == "on" and "read where the client has a reader"
			.. (ClientName() == "forever" and " (Forever has none: no combat log reaches addons there)" or "")
			or "not read (events only)"))
	elseif cmd == "list" then
		local any = false
		for name, r in pairs(CinematicRecorderDB.recordings or {}) do
			any = true
			local h = r.header or {}
			if rec and rec.name == name then
				Say(("%s: recording now"):format(name))
			else
				local flags = h.flags or ""
				Say(("%s: %s s, %s events, %d KB%s"):format(name, tostring(h.length), tostring(h.events),
					math.floor((tonumber(h.bytes) or 0) / 1024), flags ~= "" and (" |cffff4040(" .. flags .. ")|r") or ""))
			end
		end
		if not any then Say("no recordings saved") end
	elseif cmd == "delete" then
		if CinematicRecorderDB.recordings and CinematicRecorderDB.recordings[rest] then
			CinematicRecorderDB.recordings[rest] = nil
			Say("deleted " .. rest)
		else
			Say("no recording " .. rest)
		end
	elseif cmd == "status" then
		if rec then
			Say(("recording %s: %.0f s, %d events, %d KB"):format(rec.name, GetTime() - rec.started, rec.events,
				math.floor(rec.bytes / 1024)))
		else
			Say("not recording. /simrec start <name> [note]")
		end
	else
		Say("/simrec start <name> [note] | mark <text> | stop | status | list | delete <name> | every <s> | combatlog on|off")
	end
end

-- (Forget: the session ending mid-recording as a /reload does, for the
-- offline proof: nothing closed, what's saved left as the game would save it.)
ns.Recorder = { Start = Start, Stop = function(why) Stop(why) end, Active = function() return rec end,
	badge = badge, badgeText = badgeText,
	Forget = function()
		rec = nil
		badge:Hide()
		Core.onEvent, Core.onChange = nil, nil
		Core.Stop()
	end }
