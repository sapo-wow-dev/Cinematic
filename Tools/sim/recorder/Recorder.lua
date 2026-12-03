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
-- When the UI loaded (this file runs at each login or /reload): the game runs
-- the code it loaded then, so the bench marks a job whose file changed after
-- it (header.uiLoaded; Tools/sim/codechange.lua). The recording's own date
-- isn't enough: a file saved between the /reload and the recording was never
-- run by the game.
local LOADED_AT = GetTime()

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

-- The recording under way (the lines, frames and snapshots: SimCore's stream,
-- Core.StartStream) ------------------------------------------------------------------
local rec -- { name, client, lines, frames, held = {name -> value}, changed, stream, header }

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

local Stop -- (below)

-- The plate setup a recording is made with (2026-12-03): the crowd one, as
-- Dev/TestKit.lua's r:PlateSetup("crowd"): every kind of plate on, friendly
-- players too and whole, both max distances asked for 100 (the game caps
-- them: what it kept is in the header's plateSettings). The game keeps these
-- per account and per character, so a recording carried whatever the
-- character had. Held with Cinematic's, below; the header names the setup.
local CROWD = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyPlayers", "nameplateShowEnemyMinions",
	"nameplateShowEnemyPets", "nameplateShowEnemyGuardians", "nameplateShowEnemyTotems", "nameplateShowEnemyMinus",
	"nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs", "nameplateShowFriendlyMinions",
	"nameplateShowFriendlyPets", "nameplateShowFriendlyGuardians", "nameplateShowFriendlyTotems",
	"nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyPlayerPets", "nameplateShowFriendlyPlayerGuardians",
	"nameplateShowFriendlyPlayerTotems" }
local CROWD_ALSO = { nameplateShowOnlyNameForFriendlyPlayerUnits = "0", nameplateMaxDistance = "100",
	nameplatePlayerMaxDistance = "100" }
local PLATE_LOGGED = { "nameplateShowOnlyNameForFriendlyPlayerUnits", "nameplateMaxDistance",
	"nameplatePlayerMaxDistance", "nameplateShowOffscreen" }
-- "crowd" when every crowd setting is as asked (max distances: anything the
-- game kept), else "mixed" with what isn't; and the settings, "name value".
local function PlateSetupNow()
	local off, parts = {}, {}
	for _, name in ipairs(CROWD) do
		local now = Core.Read(name)
		if now ~= nil then
			parts[#parts + 1] = name .. " " .. tostring(now)
			if not Core.Same(now, "1") then off[#off + 1] = name .. " " .. tostring(now) end
		end
	end
	for _, name in ipairs(PLATE_LOGGED) do
		local now = Core.Read(name)
		if now ~= nil then
			parts[#parts + 1] = name .. " " .. tostring(now)
			if name == "nameplateShowOnlyNameForFriendlyPlayerUnits" and not Core.Same(now, "0") then
				off[#off + 1] = name .. " " .. tostring(now)
			end
		end
	end
	return #off == 0 and "crowd" or ("mixed: " .. table.concat(off, ", ")), table.concat(parts, ", ")
end

-- The settings: Cinematic's (CVars.lua) and the crowd plate setup, held through the recording.
local function SetAll(r)
	local list = {}
	for _, s in ipairs(ns.SIM_CVARS and ns.SIM_CVARS[r.client] or {}) do list[#list + 1] = s end
	-- (The crowd's own values win over a Cinematic set's for the same setting.)
	local crowd = {}
	for _, name in ipairs(CROWD) do crowd[name:lower()] = "1" end
	for name, value in pairs(CROWD_ALSO) do crowd[name:lower()] = value end
	for i = #list, 1, -1 do
		if crowd[list[i].name:lower()] then table.remove(list, i) end
	end
	for _, name in ipairs(CROWD) do list[#list + 1] = { name = name, value = "1" } end
	for name, value in pairs(CROWD_ALSO) do list[#list + 1] = { name = name, value = value } end
	r.held, r.absent, r.missed = {}, {}, {}
	CinematicRecorderDB.yours = CinematicRecorderDB.yours or {}
	for _, s in ipairs(list) do
		local now = Core.Read(s.name)
		if now == nil then
			r.absent[#r.absent + 1] = s.name
		else
			if CinematicRecorderDB.yours[s.name] == nil then CinematicRecorderDB.yours[s.name] = now end
			local _, err, back = Core.Write(s.name, s.value)
			if Core.Same(back, s.value) or (CROWD_ALSO[s.name] and s.name:find("Distance$") and back ~= nil) then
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

-- The stream's hooks: settings changes held (the recorder's own writes left
-- out of the recording), the caps, the sign.
local function Before(event, ...)
	if event ~= "CVAR_UPDATE" or not rec then return true end
	local name, value = ...
	if Core.Plain(name) and Core.OwnWrite(name) then return false end -- (ours: held again, or put back)
	local held = Core.Plain(name) and rec.held[name:lower()]
	if held then
		rec.changed[held.name] = (rec.changed[held.name] or 0) + 1
		if not Core.Same(value, held.value) and not InCombatLockdown() then Core.Write(held.name, held.value) end
	end
	return true
end
local function After(s)
	if s.bytes > MAX_BYTES then Stop("the size cap (" .. MAX_BYTES / 1024 .. " KB)") end
end
local function Frame(_, seconds)
	if not rec then return end
	Badge(rec.name, seconds)
	if seconds > MAX_SECONDS then Stop("the length cap (" .. MAX_SECONDS .. " s)") end
end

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
	local r = { name = name, client = ClientName(), lines = {}, frames = {}, changed = {},
		header = { name = name, note = note or "", client = ClientName(), version = tostring(version),
			build = tostring(build), toc = tostring(toc), date = date("%Y-%m-%d %H:%M:%S"),
			uiLoaded = date("%Y-%m-%d %H:%M:%S", time() - math.floor(GetTime() - LOADED_AT)),
			zone = tostring(GetRealZoneText() or ""), subzone = tostring(GetSubZoneText() or "") } }
	SetAll(r)
	Core.readCombatLog = CinematicRecorderDB.readCombatLog == true
	rec = r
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
	-- (Who and what plates: Dev/TestKit.lua's plate setup; frametime.lua and
	-- compare.py read plateSetup and never set unlike ones side by side.)
	h.plateSetup, h.plateSettings = PlateSetupNow()
	local _, class = UnitClass("player")
	h.character, h.class = tostring(UnitName("player") or ""), tostring(class or "")
	h.changedCounts = r.changed -- (closed into changedByOthers at the stop)
	-- Saved as it records: the game writes the saved table at a /reload or
	-- logout, so one cut off that way keeps what it had (closed at the next
	-- login). It used to be kept in memory till /simrec stop, and a /reload
	-- before it lost the whole recording (2026-12-01).
	CinematicRecorderDB.recordings = CinematicRecorderDB.recordings or {}
	CinematicRecorderDB.recordings[name] = { header = h, lines = r.lines, frames = r.frames }
	CinematicRecorderDB.active = name
	-- (The game's frames Cinematic fades, by the paths the last calibration
	-- found them at (Frames.lua, from Tools/sim/convert.py --calibration):
	-- mapped, their shown changes and the game's calls on them written.)
	local roots = {}
	for _, path in ipairs(ns.SIM_FRAME_ROOTS and ns.SIM_FRAME_ROOTS[r.client] or {}) do
		local frame = Core.FindFrame(path)
		if frame then roots[#roots + 1] = frame end
	end
	r.stream = Core.StartStream(r, { every = CinematicRecorderDB.every or SNAPSHOT_EVERY, before = Before,
		after = After, frame = Frame, roots = roots, calls = true })
	CinematicRecorderDB.recordings[name].frameMap = r.frameMap -- (the same table: its events filled in at the stop)
	-- (The quest log and auras at the start: the bench's, Tools/sim/questsauras.lua.)
	CinematicRecorderDB.recordings[name].questLog = r.questLog
	CinematicRecorderDB.recordings[name].auras = r.auras
	CinematicRecorderDB.recordings[name].mapFacts = r.mapFacts
	CinematicRecorderDB.recordings[name].spells = r.spells
	CinematicRecorderDB.recordings[name].topLevel = r.topLevel
	h.frameRoots = ("%d of %d found"):format(#roots, #(ns.SIM_FRAME_ROOTS and ns.SIM_FRAME_ROOTS[r.client] or {}))
	h.chatWindows = Core.ChatWindows() -- (the bench's GetChatWindowInfo)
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
	local s = Core.StopStream()
	Core.readCombatLog = false
	local saved = CinematicRecorderDB.recordings[r.name]
	-- (The nameplate template, taken when the first plate showed: SimCore.)
	if saved and r.plateMap then saved.plateMap = r.plateMap end
	local h, length = Close(saved, why or "/simrec stop", s and s.length)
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
			Core.StreamMark(rest)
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
			local s = rec.stream
			Say(("recording %s: %.0f s, %d events, %d KB"):format(rec.name, GetTime() - s.started, s.events,
				math.floor(s.bytes / 1024)))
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
		Core.StopStream()
	end }
