-- The Profiler page (Help hub, off to start with): what the addon costs.
-- On top, a graph of the game's own figure for this addon (its share of each
-- frame's time, sampled once a second, the last five minutes, kept over a reload),
-- each bar colored by what was going on then, with averages for each. Below,
-- a recording with Profiler.lua's timers (/cine debug cpu): it starts once the
-- settings close, and its sections show here as bars, biggest first. Copy
-- report gives it all as English text, for players to send us.
local ADDON_NAME, ns = ...
local L = ns.L

ns.DEFAULTS.profilerPage = false -- its page's switch: off, nothing's sampled or saved

local function PageOn()
	return ns.db and ns.db.profilerPage
end

local HISTORY = 300 -- samples kept, one a second
local GRAPH_HEIGHT = 110
local CHILD_ROWS = 4 -- parts listed under each recorded section
local DEEP_CHILD_ROWS = 12 -- ...in a detailed (deep) one

-- What was going on at a sample, most telling first. (English names: the
-- saved digest and the report keep them; the page shows them translated.)
local STATE_NORMAL, STATE_CINE, STATE_FIGHT, STATE_SETTINGS = 1, 2, 3, 4
local STATES = {
	[STATE_NORMAL] = { "normal UI", 0.5, 0.6, 0.75 },
	[STATE_CINE] = { "CineMode", 0.65, 0.45, 0.9 },
	[STATE_FIGHT] = { "in a fight", 0.85, 0.3, 0.25 },
	[STATE_SETTINGS] = { "settings open", 0.8, 0.7, 0.4 },
}

-- The samples: parallel rings (no table a sample), head the newest.
local addonMs, appMs, allMs, sampleState, sampleCam, sampleAt = {}, {}, {}, {}, {}, {}
-- What you did in each second (sampleDoing): moved 1, turned the camera 2,
-- jumped 4, added up; 0 standing. The CPU read by it, /perf 2026-12-06 ("why
-- does it jump moving and turning in a city?": the recording couldn't say
-- what was standing and what moving). Marked by the game's events and hooks
-- as they come (a boolean set each), read once a second by the sampler.
local sampleDoing = {}
-- Where each second was (sampleZone): an index into zoneNames, so a saved
-- second says Stormwind City and Tools/perf/analyze.py can line up "standing
-- in Stormwind" day by day (2026-12-07, "standing in stormwind cpu usage used
-- to be really low": the samples couldn't say where). The zone is read on the
-- game's zone events, not each second: a sample copies a number.
local sampleZone, zoneNames, zoneIndex = {}, {}, {}
-- A saved zone name's index here (restored samples: the saved list's order
-- is the old session's).
local function ZoneIndexOf(name)
	if type(name) ~= "string" or name == "" then return 0 end
	local index = zoneIndex[name]
	if not index then
		index = #zoneNames + 1
		zoneNames[index], zoneIndex[name] = name, index
	end
	return index
end
local zoneNow = 0
do
	local function ReadZone()
		zoneNow = ZoneIndexOf(GetRealZoneText and GetRealZoneText())
	end
	local watch = CreateFrame("Frame")
	watch:RegisterEvent("PLAYER_ENTERING_WORLD")
	watch:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	watch:SetScript("OnEvent", ReadZone)
end
local DOING_MOVED, DOING_TURNED, DOING_JUMPED = 1, 2, 4
local doingSince = { moved = false, jumped = false, turned = false, turnHeld = false, at = 0 }
local head, count = 0, 0

local function SettingsOpen()
	local panel = SettingsPanel or InterfaceOptionsFrame
	if not panel then
		return false
	end
	local ok, shown = pcall(panel.IsShown, panel)
	return ok and type(shown) == "boolean" and shown -- (secret on Forever: say closed)
end

local function CurrentState()
	if SettingsOpen() then
		return STATE_SETTINGS
	elseif InCombatLockdown() then
		return STATE_FIGHT
	elseif ns.lastCinematic then
		return STATE_CINE
	end
	return STATE_NORMAL
end

local onSample -- (the page's redraw while it's shown)
-- (ns.profilerPagePaused: the perf test's still page, nothing redrawn.)

-- A font string's text, set only when it changed (the page redraws each
-- second, mostly the same figures). Only for strings set through it.
-- (ns.perfOld.profilerPage: set every time, as before.)
local function SetIf(text, value)
	if text.cineText ~= value or (ns.perfOld and ns.perfOld.profilerPage) then
		text.cineText = value
		text:SetText(value)
	end
end

local function Push(addon, app, all, state, cam, at, doing, zone)
	head = head % HISTORY + 1
	count = math.min(count + 1, HISTORY)
	addonMs[head], appMs[head], allMs[head] = addon, app, all
	sampleState[head], sampleCam[head], sampleAt[head], sampleDoing[head] = state, cam, at, doing or 0
	sampleZone[head] = zone or 0
end
-- What you did since the last sample (DOING_*), marks cleared for the next.
-- Turning: the camera turned since (a view key or a camera's MoveViewLeft or
-- Right held: their start and stop hooked; any camera input, ns.GetLastCameraInput)
-- or now (mouselook, the mouse held on the camera, ns.IsMouseOnCamera).
local function DoingNow()
	local now = GetTime()
	local moved = doingSince.moved or ns.playerMoving
	local last = ns.GetLastCameraInput and ns.GetLastCameraInput()
	local turned = doingSince.turned or doingSince.turnHeld or (IsMouselooking and IsMouselooking())
		or (ns.IsMouseOnCamera and ns.IsMouseOnCamera()) or (type(last) == "number" and last > doingSince.at)
	-- (> not >=: an input noted at the last sample's own time was that sample's,
	-- already counted; the second after you stop turning read "turning", 2026-12-10.)
	local doing = (moved and DOING_MOVED or 0) + (turned and DOING_TURNED or 0) + (doingSince.jumped and DOING_JUMPED or 0)
	doingSince.moved, doingSince.jumped, doingSince.turned, doingSince.at = false, false, false, now
	return doing
end
do
	local watch = CreateFrame("Frame")
	watch:RegisterEvent("PLAYER_STARTED_MOVING")
	watch:SetScript("OnEvent", function() doingSince.moved = true end)
	if JumpOrAscendStart then
		hooksecurefunc("JumpOrAscendStart", function() doingSince.jumped = true end)
	end
	local function TurnOn() doingSince.turned, doingSince.turnHeld = true, true end
	local function TurnOff() doingSince.turnHeld = false end
	for _, name in ipairs({ "MoveViewLeftStart", "MoveViewRightStart" }) do
		if _G[name] then hooksecurefunc(name, TurnOn) end
	end
	for _, name in ipairs({ "MoveViewLeftStop", "MoveViewRightStop" }) do
		if _G[name] then hooksecurefunc(name, TurnOff) end
	end
end
-- A second's doing as one word, the busiest first: jumping, turning, moving, standing.
local DOING_WORDS = { "standing", "moving", "turning", "jumping" }
local function DoingWord(doing)
	doing = doing or 0
	if doing >= DOING_JUMPED then return 4 end
	if doing >= DOING_TURNED then return 3 end
	if doing >= DOING_MOVED then return 2 end
	return 1
end

-- The i-th newest sample's ring slot (1 = the newest).
local function Slot(i)
	return (head - i) % HISTORY + 1
end
-- (For /cine debug perf city1206: the marks so far, and the i-th newest
-- sample's doing (1 = the newest), nil past the samples kept.)
function ns.ProfilerDoing(i)
	i = i or 1
	return doingSince, i <= count and (sampleDoing[Slot(i)] or 0) or nil
end

local function Share(addon, app)
	return app and app > 0 and addon * 100 / app or 0
end

-- A sample that makes sense: the addon took no more than the whole frame.
-- (Just after a reload or a loading screen the game's averages can be out of
-- step: the addon's still counting the load, the frame's started over.)
local function Sensible(addon, app)
	return type(addon) == "number" and type(app) == "number" and app > 0 and addon <= app
end

-- Kept over a reload or logout: the samples (oldest first) and the last
-- recording in CinematicDB.profiler, with a digest to read in the file (the
-- averages for each state and each minute).
local restored
local function Restore()
	restored = true
	local saved = CinematicDB and CinematicDB.profiler
	if type(saved) ~= "table" then
		return
	end
	local samples = saved.samples
	if type(samples) == "table" and type(samples.addon) == "table" then
		local zones, names = type(samples.zone) == "table" and samples.zone, type(saved.zones) == "table" and saved.zones
		for i = 1, #samples.addon do
			if Sensible(samples.addon[i], samples.app[i]) then
				Push(samples.addon[i], samples.app[i], samples.all[i] or 0, samples.state[i] or STATE_NORMAL,
					samples.cam[i] ~= "none" and samples.cam[i] or nil, samples.at[i] or 0,
					type(samples.doing) == "table" and samples.doing[i] or 0,
					zones and names and ZoneIndexOf(names[zones[i]]) or 0)
			end
		end
	end
	if type(saved.last) == "table" and not ns.lastProfile then
		ns.lastProfile = saved.last
	end
end

local function Digest()
	local lines = {}
	local function Add(text, ...)
		lines[#lines + 1] = text:format(...)
	end
	local addon, app, all = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
	local seconds = { 0, 0, 0, 0 }
	-- (By what you did, in CineMode and out of fights only: the city's walk
	-- and turn against standing, fights and the settings apart.)
	local doAddon, doApp, doSeconds, doPeak = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
	local minute, minuteAddon, minuteApp, minuteStates
	local minutes = {}
	local function EndMinute()
		if minute then
			minutes[#minutes + 1] = ("%s: %.1f%% (%s)"):format(date("%H:%M", minute * 60),
				Share(minuteAddon, minuteApp), table.concat(minuteStates, "/"))
		end
	end
	for i = count, 1, -1 do
		local slot = Slot(i)
		local state = sampleState[slot]
		addon[state], app[state] = addon[state] + addonMs[slot], app[state] + appMs[slot]
		all[state], seconds[state] = all[state] + allMs[slot], seconds[state] + 1
		if state == STATE_CINE then
			local word = DoingWord(sampleDoing[slot])
			doAddon[word], doApp[word], doSeconds[word] = doAddon[word] + addonMs[slot], doApp[word] + appMs[slot],
				doSeconds[word] + 1
			if addonMs[slot] > doPeak[word] then doPeak[word] = addonMs[slot] end
		end
		local at = math.floor((sampleAt[slot] or 0) / 60)
		if at ~= minute then
			EndMinute()
			minute, minuteAddon, minuteApp, minuteStates = at, 0, 0, {}
		end
		minuteAddon, minuteApp = minuteAddon + addonMs[slot], minuteApp + appMs[slot]
		local name, listed = STATES[state][1], false
		for _, each in ipairs(minuteStates) do
			listed = listed or each == name
		end
		if not listed then
			minuteStates[#minuteStates + 1] = name
		end
	end
	EndMinute()
	local totalAddon, totalApp, totalAll = 0, 0, 0
	for state = 1, #STATES do
		totalAddon, totalApp, totalAll = totalAddon + addon[state], totalApp + app[state], totalAll + all[state]
	end
	Add("saved %s, %d samples (one a second): Cinematic %.1f%% of the frame (%.3f ms), all addons %.1f%%",
		date("%Y-%m-%d %H:%M:%S"), count, Share(totalAddon, totalApp), count > 0 and totalAddon / count or 0,
		Share(totalAll, totalApp))
	for state = 1, #STATES do
		if seconds[state] > 0 then
			Add("%s: %.1f%% (%.3f ms a frame, %.1f fps), %d s", STATES[state][1], Share(addon[state], app[state]),
				addon[state] / seconds[state], app[state] > 0 and seconds[state] * 1000 / app[state] or 0,
				seconds[state])
		end
	end
	for word = 1, #DOING_WORDS do
		if doSeconds[word] > 0 then
			Add("CineMode %s: %.1f%% (%.3f ms a frame, worst second %.3f, %.1f fps), %d s", DOING_WORDS[word],
				Share(doAddon[word], doApp[word]), doAddon[word] / doSeconds[word], doPeak[word],
				doApp[word] > 0 and doSeconds[word] * 1000 / doApp[word] or 0, doSeconds[word])
		end
	end
	for _, line in ipairs(minutes) do
		lines[#lines + 1] = "minute " .. line
	end
	return lines
end

-- Every loaded addon by the game's own figures (retail's profiler), in ms a
-- frame: now (its recent average), on average since login, and its worst
-- frame. Read only while the page shows or for a report: nothing's sampled.
local function AddonMetric(name, metric)
	local profiler = C_AddOnProfiler
	local id = Enum and Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric[metric]
	if not (profiler and profiler.GetAddOnMetric and id) then
		return nil
	end
	local ok, value = pcall(profiler.GetAddOnMetric, name, id)
	if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
		return value
	end
	return nil
end

local addonList = {} -- { name, now, average, peak } each, reused
local function ReadAddons()
	local GetNum = C_AddOns and C_AddOns.GetNumAddOns or _G.GetNumAddOns
	local GetInfo = C_AddOns and C_AddOns.GetAddOnInfo or _G.GetAddOnInfo
	local IsLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
	local found = 0
	if GetNum and GetInfo and IsLoaded then
		for i = 1, GetNum() do
			local name = GetInfo(i)
			local now = name and IsLoaded(i) and AddonMetric(name, "RecentAverageTime")
			if now then
				found = found + 1
				local entry = addonList[found] or {}
				addonList[found] = entry
				entry.name, entry.now = name, now
				entry.average = AddonMetric(name, "SessionAverageTime") or 0
				entry.peak = AddonMetric(name, "PeakTime") or 0
			end
		end
	end
	for i = found + 1, #addonList do
		addonList[i] = nil
	end
	return addonList
end

-- How the list is sorted: by one of the figures, biggest first, or by name.
local ADDON_ORDER = {}
for _, key in ipairs({ "now", "average", "peak" }) do
	ADDON_ORDER[key] = function(a, b)
		if a[key] ~= b[key] then
			return a[key] > b[key]
		end
		return a.name < b.name
	end
end
ADDON_ORDER.name = function(a, b)
	return a.name:lower() < b.name:lower()
end

local function SortedAddons(by)
	local list = ReadAddons()
	table.sort(list, ADDON_ORDER[by] or ADDON_ORDER.average)
	return list
end

local function AddonLines()
	local lines = {}
	for _, addon in ipairs(SortedAddons("average")) do
		lines[#lines + 1] = ("%s: now %.3f, average %.3f, worst %.2f"):format(addon.name, addon.now, addon.average,
			addon.peak)
	end
	return lines
end

-- Everything as text to send us (Copy report): what it ran on, the graph's
-- digest, every addon's figures and the last recording, in English for us to read.
local function ShareText()
	local lines = {
		("Cinematic %s profiler report, %s"):format(ns.Version(), date("%Y-%m-%d %H:%M")),
		"",
		"[the setup: profile, changed settings, other addons and their versions]",
	}
	local ok, setup = pcall(ns.SetupSummary)
	lines[#lines + 1] = ok and setup or ("setup unreadable: " .. tostring(setup))
	lines[#lines + 1] = ""
	lines[#lines + 1] = "[the graph: the game's figure, one sample a second]"
	if count > 0 then
		for _, line in ipairs(Digest()) do
			lines[#lines + 1] = line
		end
	else
		lines[#lines + 1] = "no samples"
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "[every loaded addon, the game's figures in ms a frame, biggest average first]"
	local addons = AddonLines()
	for _, line in ipairs(#addons > 0 and addons or { "not on this client" }) do
		lines[#lines + 1] = line
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "[the last recording]"
	local last = ns.lastProfile
	for _, line in ipairs(last and last.lines or { "none" }) do
		lines[#lines + 1] = line
	end
	return table.concat(lines, "\n")
end

local function Save()
	if not (CinematicDB and PageOn()) then
		return -- (off: what was saved last stays)
	end
	if not restored then
		Restore() -- (a reload within a second of logging in: keep what was there)
	end
	local samples = { addon = {}, app = {}, all = {}, state = {}, cam = {}, at = {}, doing = {}, zone = {} }
	for i = count, 1, -1 do
		local slot = Slot(i)
		local n = #samples.addon + 1
		samples.addon[n], samples.app[n], samples.all[n] = addonMs[slot], appMs[slot], allMs[slot]
		samples.state[n], samples.cam[n] = sampleState[slot], tostring(sampleCam[slot] or "none")
		samples.at[n], samples.doing[n] = sampleAt[slot], sampleDoing[slot] or 0
		samples.zone[n] = sampleZone[slot] or 0
	end
	-- (zones: samples.zone's names; savedAt and version: which save and which
	-- code, for analyze.py's day-by-day standing line.)
	CinematicDB.profiler = { samples = samples, zones = zoneNames, savedAt = time(),
		version = ns.Version and ns.Version() or nil, digest = Digest(), addons = AddonLines(), last = ns.lastProfile,
		states = { STATES[1][1], STATES[2][1], STATES[3][1], STATES[4][1] },
		doings = { "moved", "turned the camera", "jumped", bits = { DOING_MOVED, DOING_TURNED, DOING_JUMPED } } }
end

local saver = CreateFrame("Frame")
saver:RegisterEvent("PLAYER_LOGOUT")
saver:SetScript("OnEvent", Save)

-- The readout: the newest sample as one line of text on screen, so it's seen
-- without the settings open (the game's AddOn list shows its figure only while
-- open). Its switch is on the page, which gates it. All addons is the game's
-- own "Current CPU" (overall / app, Blizzard_AddOnList GetOverallMetric);
-- Cinematic is the page's Now (addon / app). Made the first time it's turned on;
-- written by the sampler once a second: one SetText, no work a frame.
ns.DEFAULTS.profilerReadout = false   -- the readout's switch
ns.DEFAULTS.profilerReadoutAt = false -- where it was dragged { x, y } (its top left), else false: top middle
local readout
local function ReadoutOn()
	return PageOn() and ns.db.profilerReadout and true or false
end
local function PlaceReadout()
	readout:ClearAllPoints()
	local at = ns.db.profilerReadoutAt
	if type(at) == "table" and type(at.x) == "number" and type(at.y) == "number" then
		readout:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at.x, at.y)
	else
		readout:SetPoint("TOP", UIParent, "TOP", 0, -40)
	end
end
local function MakeReadout()
	readout = CreateFrame("Frame", "CinematicCPUReadout", UIParent)
	readout:SetSize(220, 22)
	readout:SetFrameStrata("HIGH")
	readout:SetClampedToScreen(true)
	readout:SetMovable(true)
	readout:EnableMouse(true)
	readout:RegisterForDrag("LeftButton")
	readout:Hide()
	local back = readout:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0, 0, 0, 0.5)
	readout.text = readout:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	readout.text:SetPoint("CENTER")
	readout.text:SetText(L["CPU: waiting for the first sample"])
	readout:SetScript("OnDragStart", readout.StartMoving)
	readout:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
		ns.GetDB().profilerReadoutAt = { x = (self:GetLeft() or 0) * scale, y = (self:GetTop() or 0) * scale }
		PlaceReadout()
	end)
	readout:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText(L["CPU use"], 1, 0.82, 0)
		GameTooltip:AddLine(L["All addons: the game's Current CPU, as in its AddOn list. Cinematic: its own " ..
			"share, as on the Profiler page. Updated once a second."], 1, 1, 1, true)
		GameTooltip:AddLine(L["Drag to move."], 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	readout:SetScript("OnLeave", GameTooltip_Hide)
	PlaceReadout()
end
-- Shown or hidden as its switch and the page's say (the switches call it too).
local function ShowReadout()
	local on = ReadoutOn()
	if on and not readout then
		MakeReadout()
	end
	if readout then
		readout:SetShown(on)
	end
	return on
end
ns.ProfilerReadoutShow = ShowReadout
local function WriteReadout(addon, all, app)
	readout.text:SetText(L["All addons |cffffd100%.1f%%|r   Cinematic |cffffd100%.1f%%|r"]:format(Share(all, app),
		Share(addon, app)))
	readout:SetWidth(readout.text:GetStringWidth() + 16)
end

local function Sample()
	if not restored then
		Restore()
	end
	if not PageOn() then
		if readout and readout:IsShown() then readout:Hide() end
		return
	end
	local metric = ns.ProfileGameMetric
	local addon = metric and metric("addon", "RecentAverageTime")
	local app = metric and metric("app", "RecentAverageTime")
	if not Sensible(addon, app) then
		return
	end
	local all = metric("overall", "RecentAverageTime") or 0
	Push(addon, app, all, CurrentState(), ns.activeCam, time(), DoingNow(), zoneNow)
	if ShowReadout() then
		WriteReadout(addon, all, app)
	end
	if onSample and not ns.profilerPagePaused then
		onSample()
	end
end

C_Timer.NewTicker(1, Sample)

-- A countdown at the top of the screen while a profile runs (from the page or
-- /cine debug cpu), then a while saying it's done. Our own frame: it stays up
-- through CineMode.
local DONE_SHOWN = 20 -- seconds the "done" line stays
local timer = CreateFrame("Frame", nil, UIParent)
timer:SetSize(380, 50)
timer:SetPoint("TOP", 0, -110)
timer:SetFrameStrata("HIGH")
timer:Hide()
local timerBack = timer:CreateTexture(nil, "BACKGROUND")
timerBack:SetAllPoints()
timerBack:SetColorTexture(0, 0, 0, 0.6)
local timerText = timer:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
timerText:SetPoint("TOP", 0, -6)
local timerNote = timer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
timerNote:SetPoint("TOP", timerText, "BOTTOM", 0, -3)
local doneAt, shownSecond
local waiting = false -- the settings pages are being made before the recording starts
timerNote:SetWidth(360)
-- (once done, a click opens the Profiler page; it takes the mouse only then)
timer:SetScript("OnMouseUp", function(self)
	self:Hide()
	ns.OpenOptions("Profiler")
end)
hooksecurefunc("SetItemRef", function(link) -- (the chat line's link, Profiler.lua)
	if link == "garrmission:cinematic:profiler" then ns.OpenOptions("Profiler") end
end)
ns.SetOnUpdate(timer, function(self)
	local left, deep = ns.ProfileTimeLeft()
	if waiting and not left then return end -- (text set once by ShowProfileWaiting)
	if left then
		if waiting then waiting = false; self:SetHeight(50) end
		if doneAt then self:EnableMouse(false) end
		doneAt = nil
		local second = math.ceil(left)
		if second ~= shownSecond then -- (new text once a second, not every frame)
			shownSecond = second
			timerText:SetText((deep and L["Detailed CPU recording  %d:%02d"] or L["Recording CPU  %d:%02d"]):format(
				math.floor(second / 60), second % 60))
			timerNote:SetText(L["Play as usual. Stop on the Profiler page ends it."])
		end
		return
	end
	local now = GetTime()
	if not doneAt then
		doneAt, shownSecond = now, nil
		timerText:SetText("|cff40ff40" .. L["CPU recording done"] .. "|r")
		timerNote:SetText(L["Click here for the Profiler page, or Copy report there to share it."])
		self:EnableMouse(true)
	elseif now - doneAt > DONE_SHOWN then
		self:Hide()
	end
end)
function ns.ShowProfileTimer()
	doneAt, shownSecond, waiting = nil, nil, false
	timer:SetHeight(50)
	timer:EnableMouse(false)
	timer:Show()
end
-- The same box while the pages still waiting are made first (so a start from
-- /cine profiler doesn't look like nothing happened). One call, no per-frame text.
function ns.ShowProfileWaiting()
	doneAt, shownSecond, waiting = nil, nil, true
	timerText:SetText(L["Getting ready to record"])
	timerNote:SetText(L["Making the settings pages still waiting first, a little a frame: the recording starts once they're made."])
	timer:SetHeight(76)
	timer:EnableMouse(false)
	timer:Show()
end
function ns.ProfileTimerParts() return timer, timerText, timerNote end -- (the in-game test reads the box)
function ns.HideProfileWaiting()
	if waiting then waiting = false; timer:SetHeight(50); timer:Hide() end
end

-- A recording: the page's Record button, with its options (how long,
-- detailed, start now). Without Start now it waits for the settings to close.
ns.DEFAULTS.profilerSeconds = 120   -- how long a recording runs
ns.DEFAULTS.profilerDetailed = false -- every ns function timed too (deep)
ns.DEFAULTS.profilerNow = false     -- start right away, with the settings open (to measure them)
local armedSeconds, armedDeep
local armer = CreateFrame("Frame")
armer:Hide()
-- (The settings pages still waiting to be made, made first: after a /reload
-- they're built in the background a step a frame, and a recording counted
-- them; the user, 2026-11-30. A few ms a frame, the recording starting once
-- they're made: all at once was a ~1 s freeze, 11 pages, 975 ms, 15:30.)
-- (turn: which wait this is. One stopped leaves its callback queued with the
-- page builder: it finds another turn and starts nothing. 2026-12-27.)
local pagesFirst = { pending = false, turn = 0 }
local function StopWaiting()
	if not pagesFirst.pending then return false end
	pagesFirst.pending, pagesFirst.turn = false, pagesFirst.turn + 1
	ns.HideProfileWaiting()
	return true
end
-- (A recording running, or asked for and not started yet: Stop ends any of them.)
local function Busy()
	return ns.IsProfiling() or armedSeconds ~= nil or pagesFirst.pending
end
local function WaitingPages()
	local waiting = 0
	for _, entry in ipairs(ns.lazySettingsPages or {}) do
		if not entry.made then waiting = waiting + 1 end
	end
	return waiting
end
local function StartRecording(seconds, deep)
	if (ns.IsProfiling and ns.IsProfiling()) or pagesFirst.pending then return end
	local waiting = WaitingPages()
	if waiting > 0 and ns.MakeLazyPagesSoon then
		pagesFirst.pending, pagesFirst.turn = true, pagesFirst.turn + 1
		local turn = pagesFirst.turn
		local queued = ns.MakeLazyPagesSoon("a CPU recording", nil, function()
			if turn ~= pagesFirst.turn then return end
			pagesFirst.pending = false
			ns.HideProfileWaiting()
			ns.Log("cpu", ("%d settings pages made before the recording (made ahead in the background after a reload)")
				:format(waiting))
			StartRecording(seconds, deep)
		end)
		if queued then
			ns.ShowProfileWaiting()
			ns.Print(L["Making the settings pages still waiting first, a little a frame: the recording starts once they're made."])
			return
		end
		pagesFirst.pending = false
	end
	if ns.StartProfile(seconds, true, deep) then
		ns.Print((deep and L["Detailed CPU recording for %d seconds: play as usual."]
			or L["CPU recording for %d seconds: play as usual."]):format(seconds))
	end
end
ns.SetOnUpdate(armer, function(self)
	if SettingsOpen() then
		return
	end
	self:Hide()
	local seconds, deep = armedSeconds, armedDeep
	armedSeconds, armedDeep = nil, nil
	StartRecording(seconds, deep)
end)

-- /cine profiler login [seconds] [deep]: a recording of the next /reload or login, from its
-- first frame, so what we cost then has timers on it (2026-12-27: ~128 ms a second for 10 s,
-- seen only by the page's seconds). Kept in the saved file for that one load, taken out before
-- it starts. The settings pages aren't made first, as StartRecording does: that's
-- ~2 s of work a login doesn't do (they're made as they're opened).
-- (Cost: one event a load, then let go.)
local LOGIN_SECONDS = 60
local function ArmLogin(arg)
	CinematicDB.profilerLogin = { seconds = tonumber(arg:match("%d+")) or LOGIN_SECONDS,
		deep = arg:find("deep") and true or nil }
	ns.Print(L["Ready: your next /reload or login is recorded for %d seconds. /cine profiler stop cancels it."]
		:format(CinematicDB.profilerLogin.seconds))
end
local function DisarmLogin()
	if not (CinematicDB and CinematicDB.profilerLogin) then return false end
	CinematicDB.profilerLogin = nil
	ns.Print(L["The login recording is canceled."])
	return true
end
local loginStart = CreateFrame("Frame")
loginStart:RegisterEvent("PLAYER_ENTERING_WORLD")
loginStart:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_ENTERING_WORLD")
	local armed = CinematicDB and CinematicDB.profilerLogin
	if not armed then return end
	CinematicDB.profilerLogin = nil
	if type(armed) ~= "table" then return end
	ns.GetDB().profilerPage = true -- (this character's: off, nothing would be saved)
	local seconds = tonumber(armed.seconds) or LOGIN_SECONDS
	if ns.StartProfile(seconds, true, armed.deep, true) then
		ns.Log("cpu", ("login recording: %d settings pages still waiting to be made"):format(WaitingPages()))
		ns.Print((armed.deep and L["Detailed CPU recording for %d seconds: play as usual."]
			or L["CPU recording for %d seconds: play as usual."]):format(seconds))
	end
end)

-- /cine profiler [seconds] [deep], or stop: the Record button from chat, starting
-- at once. Length and Detailed as picked on the page unless typed. (The page
-- turns on: its results are where the recording ends up.)
function ns.ProfilerCommand(arg)
	arg = arg or ""
	if arg == "stop" then
		local armed = armedSeconds
		armedSeconds, armedDeep = nil, nil
		armer:Hide()
		local waited = StopWaiting()
		local login = DisarmLogin()
		if not ns.StopProfile() and not armed and not waited and not login then
			ns.Print(L["No recording is running."])
		end
		return
	end
	if arg:find("^login") then return ArmLogin(arg) end
	if ns.IsProfiling() then
		ns.Print(L["Already recording: /cine profiler stop ends it early."])
		return
	end
	local db = ns.GetDB()
	db.profilerPage = true
	armedSeconds, armedDeep = nil, nil
	armer:Hide()
	StartRecording(tonumber(arg:match("%d+")) or db.profilerSeconds or 120,
		(db.profilerDetailed or arg:find("deep")) and true or false)
end

-- Clear all data: the graph's samples, the last recording and what's saved.
-- (The game's own figures for each addon are its own: they start again only
-- when it does.)
local function ClearData()
	for _, list in ipairs({ addonMs, appMs, allMs, sampleState, sampleCam, sampleAt, sampleDoing, sampleZone }) do
		wipe(list)
	end
	head, count = 0, 0
	ns.lastProfile = nil
	if CinematicDB then
		CinematicDB.profiler = nil
	end
end

local ROW_HEIGHT = 18
local SORT_ARROW = " |TInterface\\Buttons\\Arrow-Down-Up:12:12:0:-2|t"

function ns.CreateProfilerPanel(kit)
	local canvas, content = kit.CreateScrollPage(true)
	local title = kit.Label(content, "GameFontNormalLarge", L["Profiler"])
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title,
		L["Shows how much of your computer's time Cinematic uses."])
	-- The switch (Clear all data beside it: below).
	local Refresh -- (made with the body, below)
	local switch = kit.PageSwitch(content, "profilerPage", L["Enable Page"],
		L["Turn on to track and record the addon's CPU use."], intro,
		function()
			ShowReadout()
			if Refresh then Refresh() end
		end)

	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-12-03, Tools/lazy-pages-plan.md. Not indented a
	-- step more, to keep the change small.)
	local function MakeBody()
	local function Text(parent, font, anchor, x, y)
		local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
		fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x or 0, y or -6)
		fs:SetJustifyH("LEFT")
		return fs
	end
	local function Button(text, width, tip, onClick)
		local button = ns.PanelButton(content)
		button:SetSize(width, 22)
		button:SetText(text)
		if tip then kit.Tooltip(button, tip) end
		button:SetScript("OnClick", onClick)
		return button
	end

	-- A table: a header row of column names (click one to sort by it, the one
	-- in use gold with an arrow), then rows, every other one shaded. columns:
	-- { key, label, width } each, the first the name (as wide as is left,
	-- with a bar behind it of the sorted figure); cell(row, key) gives a
	-- cell's text. onSort(key) when a header's clicked.
	-- (parent: where the table lives when it isn't the page itself: a tab's frame.)
	local function Table(anchor, columns, onSort, onEnter, parent)
		local tableFrame = CreateFrame("Frame", nil, parent or content)
		tableFrame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -8)
		tableFrame:SetPoint("RIGHT", content, "RIGHT", -16, 0)
		tableFrame:SetHeight(ROW_HEIGHT)
		tableFrame.headers, tableFrame.rows = {}, {}
		local right = 0
		for i = #columns, 1, -1 do
			local column = columns[i]
			local header = CreateFrame("Button", nil, tableFrame)
			header:SetHeight(ROW_HEIGHT)
			header.text = header:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
			header.text:SetAllPoints()
			if i == 1 then
				header:SetPoint("TOPLEFT")
				header:SetPoint("RIGHT", tableFrame, "RIGHT", -right, 0)
				header.text:SetJustifyH("LEFT")
			else
				header:SetPoint("TOPRIGHT", tableFrame, "TOPRIGHT", -right, 0)
				header:SetWidth(column[3])
				header.text:SetJustifyH("RIGHT")
				right = right + column[3]
			end
			header.key, header.label = column[1], column[2]
			header:SetScript("OnClick", function() onSort(column[1]) end)
			header:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
			header:SetScript("OnLeave", function(self) self.text:SetTextColor(self.color[1], self.color[2],
				self.color[3]) end)
			header.color = { 1, 0.82, 0 }
			tableFrame.headers[i] = header
		end
		local line = tableFrame:CreateTexture(nil, "ARTWORK")
		line:SetColorTexture(1, 0.82, 0, 0.35)
		line:SetHeight(1)
		line:SetPoint("TOPLEFT", 0, -ROW_HEIGHT)
		line:SetPoint("TOPRIGHT", 0, -ROW_HEIGHT)
		local SORTED, UNSORTED = { 1, 0.82, 0 }, { 0.75, 0.75, 0.75 }
		function tableFrame:ShowSort(key)
			-- (Each second's redraw asks again: only a new sort redraws the headers.)
			if self.sortShown == key and not (ns.perfOld and ns.perfOld.profilerPage) then return end
			self.sortShown = key
			for _, header in ipairs(self.headers) do
				local on = header.key == key
				header.color = on and SORTED or UNSORTED
				header.text:SetText(on and header.label .. SORT_ARROW or header.label)
				header.text:SetTextColor(header.color[1], header.color[2], header.color[3])
			end
		end
		function tableFrame:Row(i)
			local row = self.rows[i]
			if row then
				return row
			end
			row = CreateFrame("Frame", nil, self)
			row:SetHeight(ROW_HEIGHT)
			row:SetPoint("TOPLEFT", 0, -i * ROW_HEIGHT - 2)
			row:SetPoint("RIGHT")
			local shade = row:CreateTexture(nil, "BACKGROUND")
			shade:SetAllPoints()
			shade:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.04 or 0)
			row.bar = row:CreateTexture(nil, "BORDER")
			row.bar:SetPoint("LEFT", 2, 0)
			row.bar:SetHeight(ROW_HEIGHT - 4)
			row.bar:SetColorTexture(1, 1, 1, 1)
			row.cells = {}
			local cellRight = 0
			for c = #columns, 1, -1 do
				local cell = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
				cell:SetHeight(ROW_HEIGHT)
				cell:SetWordWrap(false)
				if c == 1 then
					cell:SetPoint("LEFT", 6, 0)
					cell:SetPoint("RIGHT", row, "RIGHT", -cellRight - 8, 0)
					cell:SetJustifyH("LEFT")
				else
					cell:SetPoint("RIGHT", row, "RIGHT", -cellRight, 0)
					cell:SetWidth(columns[c][3])
					cell:SetJustifyH("RIGHT")
					cellRight = cellRight + columns[c][3]
				end
				row.cells[c] = cell
			end
			row.nameWidth = function()
				return (row:GetWidth() or 0) - cellRight
			end
			if onEnter then
				row:EnableMouse(true)
				row:SetScript("OnEnter", onEnter)
				row:SetScript("OnLeave", GameTooltip_Hide)
			end
			self.rows[i] = row
			return row
		end
		-- Shows n rows (fill(row, i) sets each) and hides the rest.
		function tableFrame:Fill(n, fill)
			for i = 1, n do
				local row = self:Row(i)
				fill(row, i)
				row:Show()
			end
			for i = n + 1, #self.rows do
				self.rows[i]:Hide()
			end
			self:SetHeight((n + 1) * ROW_HEIGHT + 4)
		end
		-- A row's bar: share (0 to 1) of the name column, in a color.
		function tableFrame.Bar(row, share, r, g, b, a)
			local width = row.nameWidth()
			if width <= 0 then width = 200 end
			-- (Whole pixels, set only when they or the color changed.)
			local w = math.floor(math.max(width * math.min(share, 1), 1) + 0.5)
			local old = ns.perfOld and ns.perfOld.profilerPage
			if row.barW ~= w or old then row.bar:SetWidth(w) row.barW = w end
			a = a or 0.35
			if row.barR ~= r or row.barG ~= g or row.barB ~= b or row.barA ~= a or old then
				row.bar:SetVertexColor(r, g, b, a)
				row.barR, row.barG, row.barB, row.barA = r, g, b, a
			end
		end
		return tableFrame
	end

	-- Two folder tabs under the switch: the page as it was (Recording, adopted
	-- below, at the end) and By feature (ProfilerFeatures.lua's roll-up of the last
	-- recording). Made before anything else is put on the page: Adopt takes what's
	-- made on content after this onto the first tab.
	local DrawFeatures, DrawPerf -- (below)
	local tabHosts, PickTab, TabsShown, Adopt, _, tabPanel, tabFrames = ns.PageTabsBelow(content, switch, {
		{ L["Recording"], L["The graph, every addon's figure and the recording of Cinematic's own parts."] },
		{ L["By feature"], L["The last recording by feature: what each part of Cinematic costs."] },
		{ L["Performance mode"], L["Slows the three costliest loops of Cinematic: what each saves and what you'd see."] },
	}, "Profiler/tab", nil, nil, 1, function(i)
		if i == 2 and DrawFeatures then DrawFeatures() end
		if i == 3 and DrawPerf then DrawPerf() end
	end)

	-- Clear all data, beside the switch.
	StaticPopupDialogs.CINEMATIC_PROFILER_CLEAR = {
		text = L["Clear the Profiler's graph and its last recording, here and in what's saved? (The game's own " ..
			"figures for each addon start again only when the game does.)"],
		button1 = L["Clear"], button2 = CANCEL or L["Cancel"],
		OnAccept = function()
			ClearData()
			Refresh()
		end,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
	local clear = Button(L["Clear all data"], 130, L["Clears the graph's samples and the last recording, " ..
		"here and in what's saved."], function() ns.ShowPopup("CINEMATIC_PROFILER_CLEAR") end)
	clear:SetPoint("TOPRIGHT", content, "TOPRIGHT", -16, -14)
	clear.noAdopt = true -- (stays on the page beside the title, whichever tab is open)
	-- Show on screen, on the title's row left of Clear all data: the readout
	-- (above). (Beside the switch it sat alone under the title: the page switch
	-- moves up beside the title, its label hidden. The user's shot, 2026-12-05.)
	local onScreen = kit.Check(content, "profilerReadout", L["Show on screen"],
		L["Shows the CPU use on screen as you play: all addons, and Cinematic. Drag it to move it."],
		function(value)
			ns.GetDB().profilerReadout = value
			ShowReadout()
		end)
	local onScreenText = onScreen.Text or onScreen.text
	onScreen:SetPoint("RIGHT", clear, "LEFT", -((onScreenText and onScreenText:GetStringWidth() or 90) + 20), 0)
	onScreen.noAdopt = true
	-- (The tabs' tops reach up beside those two: in a long language, German's or Russian's, the last tab ran
	-- under Show on screen. There the tabs sit a little lower. 48: the picked tab's switch.)
	local tabsW, base = 48, select(2, tabPanel:GetPoint(1))
	for _, tab in ipairs(tabFrames) do tabsW = tabsW + tab:GetWidth() + 3 end
	local taken = clear:GetWidth() + (onScreenText and onScreenText:GetStringWidth() or 90) + 20 + 26 + 16
	if base and tabsW + taken > 610 then
		base:SetPoint("TOPLEFT", switch, "BOTTOMLEFT", -8, -(ns.FOLDER_TAB_HEIGHT + 14 + 18))
	end

	-- The graph, and its figures under it in tiles.
	local graphHeader = kit.Header(content, L["The game's figure, the last five minutes"], switch, -16)
	local graph = CreateFrame("Frame", nil, content)
	graph:SetPoint("TOPLEFT", graphHeader, "BOTTOMLEFT", 0, -8)
	graph:SetPoint("RIGHT", content, "RIGHT", -60, 0)
	graph:SetHeight(GRAPH_HEIGHT)
	local back = graph:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0, 0, 0, 0.35)
	local bars = {}
	for i = 1, HISTORY do
		local bar = graph:CreateTexture(nil, "ARTWORK")
		bar:SetColorTexture(1, 1, 1, 1)
		bar:Hide()
		bars[i] = bar
	end
	local averageLine = graph:CreateTexture(nil, "OVERLAY")
	averageLine:SetColorTexture(1, 0.82, 0, 0.8)
	averageLine:SetHeight(1)
	local topLabel = graph:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	topLabel:SetPoint("TOPLEFT", graph, "TOPRIGHT", 4, 0)
	local averageLabel = graph:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	local zeroLabel = graph:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	zeroLabel:SetPoint("BOTTOMLEFT", graph, "BOTTOMRIGHT", 4, 0)
	zeroLabel:SetText("0%")
	local empty = graph:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	empty:SetPoint("CENTER")

	local legend = Text(content, "GameFontHighlightSmall", graph, 0, -6)
	local legendParts = {}
	for i = 1, #STATES do
		local state = STATES[i]
		-- (a square of its color: the font has no square character)
		legendParts[i] = ("|TInterface\\Buttons\\WHITE8X8:10:10:0:0:8:8:0:8:0:8:%d:%d:%d|t %s"):format(
			state[2] * 255, state[3] * 255, state[4] * 255, L[state[1]])
	end
	legend:SetText(table.concat(legendParts, "    ") .. "    |cffffd100--|r " .. L["average"])

	local TILE_FONTS = { "GameFontHighlightLarge", "GameFontHighlight", "GameFontHighlightSmall" }
	-- Tiles: a big figure with its name under it, in a row.
	-- (beside: the tile before it in its row; else under below, the row's first)
	local function Tile(label, beside, below, tip, width)
		local tile = CreateFrame("Frame", nil, content)
		tile:SetSize(width or 150, 44)
		if beside then
			tile:SetPoint("LEFT", beside, "RIGHT", 8, 0)
		else
			tile:SetPoint("TOPLEFT", below or legend, "BOTTOMLEFT", 0, -10)
		end
		if tip then
			tile:EnableMouse(true)
			kit.Tooltip(tile, tip)
		end
		local shade = tile:CreateTexture(nil, "BACKGROUND")
		shade:SetAllPoints()
		shade:SetColorTexture(1, 1, 1, 0.05)
		tile.value = tile:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
		tile.value:SetPoint("TOPLEFT", 8, -5)
		tile.label = tile:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		tile.label:SetPoint("BOTTOMLEFT", 8, 5)
		tile.label:SetText(label)
		-- (A figure too wide for its tile steps down a font size till it fits;
		-- the text set again after, as a new font object alone shows boxes in Russian.)
		-- (Since 2026-12-07 only for new text or a new width (force, FitTiles):
		-- each second's same figure stepped through up to three fonts.)
		local fitting, fitted
		function tile.Fit(force)
			if fitting then return end
			local text = tile.value:GetText()
			if not force and text == fitted and not (ns.perfOld and ns.perfOld.profilerPage) then return end
			fitted = text
			fitting = true
			for _, font in ipairs(TILE_FONTS) do
				tile.value:SetFontObject(font)
				tile.value:SetText(text)
				if tile.value:GetStringWidth() <= tile:GetWidth() - 16 then break end
			end
			fitting = false
		end
		hooksecurefunc(tile.value, "SetText", function() tile.Fit() end)
		return tile
	end
	local nowTile = Tile(L["Now"])
	local averageTile = Tile(L["Average"], nowTile)
	local peakTile = Tile(L["Peak"], averageTile)
	local allTile = Tile(L["All addons"], peakTile)
	local tiles = { nowTile, averageTile, peakTile, allTile }
	local stateText = Text(content, "GameFontHighlightSmall", nowTile, 0, -10)
	stateText:SetPoint("RIGHT", content, "RIGHT", -16, 0)
	stateText:SetJustifyV("TOP")

	local scaleMax = 5
	local placedWidth -- (the width the bars were placed for: DrawGraph)
	local function DrawGraph()
		if count == 0 then
			empty:SetText(ns.ProfileGameMetric and ns.ProfileGameMetric("addon", "RecentAverageTime") == nil
				and L["The game's profiler isn't on this client: use a recording below."]
				or (PageOn() and L["No samples yet (one a second)."] or L["It's off. Right-click the Profiler icon to start sampling."]))
			empty:Show()
		else
			empty:Hide()
		end
		local width = graph:GetWidth()
		if not width or width <= 0 then
			return
		end
		local barWidth = width / HISTORY
		-- Totals over the window, for each state too.
		local peak, sumAddon, sumApp, sumAll = 0, 0, 0, 0
		local byAddon, byApp, bySeconds = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
		for i = 1, count do
			local slot = Slot(i)
			local share = Share(addonMs[slot], appMs[slot])
			if share > peak then peak = share end
			sumAddon, sumApp, sumAll = sumAddon + addonMs[slot], sumApp + appMs[slot], sumAll + allMs[slot]
			local state = sampleState[slot]
			byAddon[state] = byAddon[state] + addonMs[slot]
			byApp[state] = byApp[state] + appMs[slot]
			bySeconds[state] = bySeconds[state] + 1
		end
		scaleMax = math.max(5, math.ceil(peak / 5) * 5)
		SetIf(topLabel, scaleMax .. "%")
		-- (Newest on the right.)
		if ns.perfOld and ns.perfOld.profilerPage then
			-- (The old way, every bar anchored and sized again each second: the
			-- perf test's "before".)
			placedWidth = nil
			for i = 1, HISTORY do
				local bar = bars[i]
				bar.h, bar.state, bar.on = nil, nil, i <= count
				if i > count then
					bar:Hide()
				else
					local slot = Slot(i)
					local share = Share(addonMs[slot], appMs[slot])
					local state = STATES[sampleState[slot]]
					bar:ClearAllPoints()
					bar:SetPoint("BOTTOMLEFT", graph, "BOTTOMLEFT", width - i * barWidth, 0)
					bar:SetSize(math.max(barWidth - (barWidth > 2 and 0.5 or 0), 0.5),
						math.max(GRAPH_HEIGHT * math.min(share, scaleMax) / scaleMax, 0.5))
					bar:SetVertexColor(state[2], state[3], state[4], 0.9)
					bar:Show()
				end
			end
		else
			-- (2026-12-07, the user's "why is the addon so much when settings are
			-- open?": the bars placed once for the graph's width, then each second
			-- only a height or color that changed, to the half pixel. Before,
			-- all 300 anchored and sized again every second.)
			if placedWidth ~= width then
				placedWidth = width
				local barW = math.max(barWidth - (barWidth > 2 and 0.5 or 0), 0.5)
				for i = 1, HISTORY do
					local bar = bars[i]
					bar:ClearAllPoints()
					bar:SetPoint("BOTTOMLEFT", graph, "BOTTOMLEFT", width - i * barWidth, 0)
					bar:SetWidth(barW)
				end
			end
			for i = 1, HISTORY do
				local bar = bars[i]
				if i > count then
					if bar.on then bar:Hide() bar.on = false end
				else
					local slot = Slot(i)
					local share = Share(addonMs[slot], appMs[slot])
					local h = math.floor(GRAPH_HEIGHT * math.min(share, scaleMax) / scaleMax * 2 + 0.5) / 2
					if h < 0.5 then h = 0.5 end
					if bar.h ~= h then bar:SetHeight(h) bar.h = h end
					local index = sampleState[slot]
					if bar.state ~= index then
						local state = STATES[index]
						bar:SetVertexColor(state[2], state[3], state[4], 0.9)
						bar.state = index
					end
					if not bar.on then bar:Show() bar.on = true end
				end
			end
		end
		local average = Share(sumAddon, sumApp)
		if count > 0 then
			averageLine:ClearAllPoints()
			averageLine:SetPoint("BOTTOMLEFT", graph, "BOTTOMLEFT", 0, GRAPH_HEIGHT * average / scaleMax)
			averageLine:SetPoint("BOTTOMRIGHT", graph, "BOTTOMRIGHT", 0, GRAPH_HEIGHT * average / scaleMax)
			averageLine:Show()
			averageLabel:ClearAllPoints()
			averageLabel:SetPoint("LEFT", graph, "BOTTOMRIGHT", 4, GRAPH_HEIGHT * average / scaleMax)
			SetIf(averageLabel, ("%.1f%%"):format(average))
			averageLabel:Show()
		else
			averageLine:Hide()
			averageLabel:Hide()
		end
		if count == 0 then
			for _, tile in ipairs(tiles) do
				SetIf(tile.value, "-")
			end
			SetIf(stateText, "")
			return
		end
		local newest = Slot(1)
		SetIf(nowTile.value, ("|cffffd100%.1f%%|r  %.2f ms"):format(Share(addonMs[newest], appMs[newest]),
			addonMs[newest]))
		SetIf(averageTile.value, ("%.1f%%  %.2f ms"):format(average, sumAddon / count))
		SetIf(peakTile.value, ("%.1f%%"):format(peak))
		SetIf(allTile.value, ("%.1f%%"):format(Share(sumAll, sumApp)))
		local parts = {}
		for state = 1, #STATES do
			if bySeconds[state] > 0 then
				parts[#parts + 1] = L["%s |cffffd100%.1f%%|r (%.3f ms a frame, %d s)"]:format(L[STATES[state][1]],
					Share(byAddon[state], byApp[state]), byAddon[state] / bySeconds[state], bySeconds[state])
			end
		end
		SetIf(stateText, table.concat(parts, "     "))
	end

	-- Mouse over the graph: that second's figures.
	local hovered
	local function ShowHovered()
		local left, width = graph:GetLeft(), graph:GetWidth()
		if not (left and width and width > 0) then
			return
		end
		local x = GetCursorPosition() / graph:GetEffectiveScale() - left
		local i = math.floor((width - x) / (width / HISTORY)) + 1
		if i < 1 or i > count then
			GameTooltip:Hide()
			hovered = nil
			return
		end
		if i == hovered and GameTooltip:IsOwned(graph) then
			return
		end
		hovered = i
		local slot = Slot(i)
		GameTooltip:SetOwner(graph, "ANCHOR_CURSOR")
		GameTooltip:SetText(L["%s, %d s ago"]:format(date("%H:%M:%S", sampleAt[slot]), time() - sampleAt[slot]),
			1, 0.82, 0)
		GameTooltip:AddLine(L["Cinematic %.1f%% of the frame: %.3f ms of %.2f ms (%.0f fps)"]:format(
			Share(addonMs[slot], appMs[slot]), addonMs[slot], appMs[slot],
			appMs[slot] > 0 and 1000 / appMs[slot] or 0), 1, 1, 1)
		GameTooltip:AddLine(L["All addons %.1f%% (%.3f ms)"]:format(Share(allMs[slot], appMs[slot]), allMs[slot]),
			0.8, 0.8, 0.8)
		local state = STATES[sampleState[slot]]
		GameTooltip:AddLine(L["%s, camera %s"]:format(L[state[1]], tostring(sampleCam[slot] or L["none"])),
			state[2], state[3], state[4])
		GameTooltip:Show()
	end
	graph:EnableMouse(true)
	graph:SetScript("OnEnter", function(self)
		hovered = nil
		ns.SetOnUpdate(self, ShowHovered)
	end)
	graph:SetScript("OnLeave", function(self)
		ns.SetOnUpdate(self, nil)
		GameTooltip:Hide()
	end)

	-- Every addon, the game's figures: a table sorted by a header, the first
	-- few unless Show all.
	local ADDON_ROWS = 12
	local addonSort, addonAll = "average", false
	local DrawAddons -- (below)
	local addonHeader = kit.Header(content, L["All addons (the game's figures, ms a frame)"], stateText, -24)
	local addonTable = Table(addonHeader, {
		{ "name", L["Addon"] }, { "now", L["Now"], 80 }, { "average", L["Average"], 80 },
		{ "peak", L["Worst"], 80 }, { "share", L["Share now"], 90 },
	}, function(key)
		addonSort = key == "share" and "now" or key
		DrawAddons()
	end)
	local addonEmpty = Text(content, "GameFontDisable", addonTable, 6, -2)
	addonEmpty:SetText(L["The game's profiler isn't on this client."])
	local showAll = Button(L["Show all"], 110, nil, function()
		addonAll = not addonAll
		DrawAddons()
		kit.FitContentHeight(content)
	end)
	showAll:SetPoint("TOPLEFT", addonTable, "BOTTOMLEFT", 0, -6)
	-- Which addons the table shows: a menu of every loaded one to tick (none
	-- ticked: all). Kept until a reload.
	local addonFilter, filtered = {}, {}
	local function FilterCount()
		local ticked = 0
		for _ in pairs(addonFilter) do ticked = ticked + 1 end
		return ticked
	end
	local filterMenu
	local function FilterText()
		local ticked = FilterCount()
		return ticked == 0 and L["All addons"] or L["%d addons"]:format(ticked)
	end
	local okMenu, menu = ns.MenuDropdown(content)
	if okMenu and menu and menu.SetupMenu then
		filterMenu = menu
		filterMenu:SetWidth(170)
		filterMenu:SetPoint("RIGHT", content, "RIGHT", -16, 0)
		filterMenu:SetPoint("BOTTOM", addonHeader, "BOTTOM", 0, -4)
		kit.Tooltip(filterMenu, L["Which addons the table shows: tick the ones to compare, or All addons for " ..
			"every one."])
		filterMenu:SetupMenu(function(_, root)
			root:CreateButton(L["All addons"], function()
				wipe(addonFilter)
				DrawAddons()
			end)
			ns.MenuDivider(root)
			local names = {}
			for _, addon in ipairs(ReadAddons()) do
				names[#names + 1] = addon.name
			end
			table.sort(names, function(a, b) return a:lower() < b:lower() end)
			for _, name in ipairs(names) do
				root:CreateCheckbox(name, function() return addonFilter[name] == true end, function()
					addonFilter[name] = not addonFilter[name] or nil
					DrawAddons()
				end)
			end
		end)
	end
	function DrawAddons()
		addonTable:ShowSort(addonSort)
		-- (Off: the game's figures aren't read or shown either.)
		local on = PageOn()
		local list = on and SortedAddons(addonSort) or filtered
		if not on then
			wipe(filtered)
		end
		addonEmpty:SetText(on and L["The game's profiler isn't on this client."]
			or L["It's off. Right-click the Profiler icon to start sampling."])
		if on and next(addonFilter) then
			wipe(filtered)
			for _, addon in ipairs(list) do
				if addonFilter[addon.name] then
					filtered[#filtered + 1] = addon
				end
			end
			list = filtered
		end
		if filterMenu then
			local text = FilterText()
			if filterMenu.cineText ~= text or (ns.perfOld and ns.perfOld.profilerPage) then
				filterMenu.cineText = text
				if filterMenu.OverrideText then
					filterMenu:OverrideText(text)
				elseif filterMenu.SetDefaultText then
					filterMenu:SetDefaultText(text)
				end
			end
		end
		local app = ns.ProfileGameMetric and ns.ProfileGameMetric("app", "RecentAverageTime") or 0
		local figure = addonSort == "name" and "average" or addonSort
		local biggest = 0.0001
		for _, addon in ipairs(list) do
			biggest = math.max(biggest, addon[figure])
		end
		addonTable:Fill(addonAll and #list or math.min(#list, ADDON_ROWS), function(row, i)
			local addon = list[i]
			local ours = addon.name == ADDON_NAME
			if row.cells[1].cineText ~= addon.name or (ns.perfOld and ns.perfOld.profilerPage) then
				row.cells[1]:SetTextColor(ours and 1 or 1, ours and 0.82 or 1, ours and 0 or 1)
			end
			SetIf(row.cells[1], addon.name)
			SetIf(row.cells[2], ("%.3f"):format(addon.now))
			SetIf(row.cells[3], ("%.3f"):format(addon.average))
			SetIf(row.cells[4], ("%.2f"):format(addon.peak))
			SetIf(row.cells[5], ("%.1f%%"):format(Share(addon.now, app)))
			if ours then
				addonTable.Bar(row, addon[figure] / biggest, 1, 0.82, 0)
			else
				addonTable.Bar(row, addon[figure] / biggest, 0.45, 0.6, 0.85)
			end
		end)
		addonEmpty:SetShown(#list == 0)
		showAll:SetShown(#list > ADDON_ROWS)
		showAll:SetText(addonAll and L["Show fewer"] or L["Show all"])
	end

	-- The recording: one Record button (Stop while one runs or waits), its
	-- options beside it, then the results as a table.
	local recordHeader = kit.Header(content, L["Recording (the addon's own timers)"], showAll, -24)
	local LENGTHS = { { value = 30, text = L["30 seconds"] }, { value = 60, text = L["1 minute"] },
		{ value = 120, text = L["2 minutes"] }, { value = 300, text = L["5 minutes"] } }
	local function LengthText(seconds)
		for _, length in ipairs(LENGTHS) do
			if length.value == seconds then return length.text end
		end
		return ("%d s"):format(seconds)
	end
	local status
	local record = Button(L["Record"], 110, nil, function()
		if Busy() then
			armedSeconds, armedDeep = nil, nil
			armer:Hide()
			StopWaiting()
			ns.StopProfile()
		elseif PageOn() then
			local db = ns.GetDB()
			local seconds, deep = db.profilerSeconds or 120, db.profilerDetailed and true or false
			if db.profilerNow then
				StartRecording(seconds, deep)
			else
				armedSeconds, armedDeep = seconds, deep
				armer:Show()
			end
		end
		Refresh()
	end)
	record:SetPoint("TOPLEFT", recordHeader, "BOTTOMLEFT", 0, -10)
	kit.Tooltip(record, L["Records the addon's CPU use while you play; click again to stop."])
	local length = kit.Dropdown and kit.Dropdown(content, "profilerSeconds", LENGTHS, 120, function() Refresh() end)
	if not length then
		-- (No dropdowns on this client: a button that steps through them.)
		length = Button("", 120, nil, function(self)
			local db = ns.GetDB()
			local following = LENGTHS[1].value
			for i, choice in ipairs(LENGTHS) do
				if choice.value == db.profilerSeconds then
					following = LENGTHS[i % #LENGTHS + 1].value
					break
				end
			end
			db.profilerSeconds = following
			self:Refresh()
		end)
		length.Refresh = function(self) self:SetText(LengthText(ns.GetDB().profilerSeconds)) end
		kit.AddControl(length)
	end
	kit.Tooltip(length, L["How long a recording runs."])
	length:SetPoint("LEFT", record, "RIGHT", 10, 0)
	local detailed = kit.Check(content, "profilerDetailed", L["Detailed"], L["Times nearly every function too, which makes everything read a bit higher."])
	detailed:SetPoint("LEFT", length, "RIGHT", 12, 0)
	local startNow = kit.Check(content, "profilerNow", L["Start now"], L["Starts recording right away instead of when you close the settings."])
	startNow:SetPoint("LEFT", detailed.Text or detailed, "RIGHT", 16, 0)
	local copy = Button(L["Copy report"], 120, L["Copies a text report to send us."], function()
			ns.ShowText(L["Profiler: press Ctrl+C to copy"], ShareText())
		end)
	copy:SetPoint("RIGHT", content, "RIGHT", -16, 0)
	copy:SetPoint("TOP", record, "TOP")
	status = Text(content, "GameFontHighlight", record, 0, -12)
	status:SetPoint("RIGHT", content, "RIGHT", -16, 0)
	-- (The row too wide for the page, French's "Démarrer maintenant" running
	-- under Copy report (the Menu Lab, 2026-12-11): Start now under Detailed,
	-- the status under them. Its words measured once, as the page is made.)
	local function Words(check) return (check.Text or check.text) and (check.Text or check.text):GetStringWidth() or 0 end
	local row = record:GetWidth() + 10 + length:GetWidth() + 12 + detailed:GetWidth() + 2 + Words(detailed)
		+ 16 + startNow:GetWidth() + 2 + Words(startNow) + 12 + copy:GetWidth()
	local pageWidth = content:GetWidth() or 0
	if pageWidth > 0 and row > pageWidth - 32 then
		startNow:ClearAllPoints()
		startNow:SetPoint("TOPLEFT", detailed, "BOTTOMLEFT", 0, 4)
		status:ClearAllPoints()
		status:SetPoint("TOPLEFT", record, "BOTTOMLEFT", 0, -12 - 22)
		status:SetPoint("RIGHT", content, "RIGHT", -16, 0)
	end
	-- The recording's figures in tiles, like the graph's.
	local RECORD_TILE = 138
	local measuredTile = Tile(L["Cinematic, timed"], nil, status, L["What the addon's timers measured: ms a " ..
		"frame, and its share of the frame."], RECORD_TILE)
	local gameTile = Tile(L["The game's figure"], measuredTile, nil, L["What the game measured for Cinematic over the same time, including what the timers don't cover."], RECORD_TILE)
	local garbageTile = Tile(L["Garbage"], gameTile, nil, L["Memory used and thrown away each second. The game spends time cleaning it up."], RECORD_TILE)
	local slowTile = Tile(L["Slow frames"], garbageTile, nil, L["Frames where the addon took over 5 ms, and " ..
		"their share of all frames."], RECORD_TILE)
	local worstTile = Tile(L["Worst frame"], slowTile, nil, L["The most the addon took in one frame."], RECORD_TILE)
	local recordTiles = { measuredTile, gameTile, garbageTile, slowTile, worstTile }
	-- Each row of tiles shares the page's width (16 in from each side, 8
	-- between), however wide the settings window is.
	local function FitTiles(row)
		local width = (content:GetWidth() or 0) - 32 - 8 * (#row - 1)
		if width > 0 then
			for _, tile in ipairs(row) do
				tile:SetWidth(width / #row)
				tile.Fit(true)
			end
		end
	end
	content:HookScript("OnSizeChanged", function()
		FitTiles(tiles)
		FitTiles(recordTiles)
	end)
	FitTiles(tiles)
	FitTiles(recordTiles)
	-- (Whose code the parts are: only Cinematic's own can be timed. Other
	-- addons show only as a whole, in All addons above.)
	local partsNote = Text(content, "GameFontDisableSmall", measuredTile, 0, -12)
	partsNote:SetPoint("RIGHT", content, "RIGHT", -16, 0)
	partsNote:SetText(L["Every part below is Cinematic's own code: an addon can only time its own. For other " ..
		"addons, see All addons above."])

	-- The recorded parts: a table sorted by a header (parts called by a
	-- section stay under it). (Their names are the code's own, in English.)
	local partSort = "ms"
	local DrawRecording -- (below)
	local function RowTip(row)
		local data = row.data
		if not data then return end
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(data.name, 1, 0.82, 0)
		GameTooltip:AddLine(L["%.4f ms a frame, %.2f calls a frame"]:format(data.ms, data.calls), 1, 1, 1)
		GameTooltip:AddLine(L["average %.4f ms a call, worst %.2f ms"]:format(data.average, data.worst), 1, 1, 1)
		GameTooltip:AddLine(L["%.1f KB of garbage a second"]:format(data.kb), 1, 1, 1)
		if row.child then
			GameTooltip:AddLine(L["(Called by the part above, so its time is counted in that one.)"], 0.7, 0.7, 0.7, true)
		end
		GameTooltip:Show()
	end
	local partTable = Table(partsNote, {
		{ "name", L["Part"] }, { "ms", L["ms a frame"], 80 }, { "share", L["Share"], 60 },
		{ "calls", L["Calls a frame"], 90 }, { "worst", L["Worst ms"], 70 }, { "kb", L["Garbage KB/s"], 90 },
	}, function(key)
		partSort = key == "share" and "ms" or key
		DrawRecording()
	end, RowTip)
	local PART_ORDER = {}
	for _, key in ipairs({ "ms", "calls", "worst", "kb" }) do
		PART_ORDER[key] = function(a, b)
			if a[key] ~= b[key] then return a[key] > b[key] end
			return a.name < b.name
		end
	end
	PART_ORDER.name = function(a, b) return a.name:lower() < b.name:lower() end
	local partRows = {} -- { data, child } each, reused
	function DrawRecording()
		partTable:ShowSort(partSort)
		local last = ns.lastProfile
		local left = ns.ProfileTimeLeft()
		if left then
			status:SetText(L["Recording: %d:%02d left."]:format(math.floor(math.ceil(left) / 60),
				math.ceil(left) % 60))
		elseif pagesFirst.pending then
			status:SetText(L["Getting ready to record"])
		elseif armedSeconds then
			status:SetText((armedDeep and L["Starts when you close the settings: %d seconds, detailed."]
				or L["Starts when you close the settings: %d seconds."]):format(armedSeconds))
		elseif last then
			status:SetText((last.deep and L["Last recording: %s, %s, detailed"] or L["Last recording: %s, %s"]):format(
				date("%H:%M", last.finished), LengthText(math.floor(last.seconds + 0.5))))
		elseif PageOn() then
			status:SetText(L["No recording yet."])
		else
			status:SetText(L["Right-click the Profiler icon to turn it on and record."])
		end
		local used = 0
		for _, tile in ipairs(recordTiles) do
			tile:SetShown(last ~= nil)
		end
		partsNote:SetShown(last ~= nil)
		if last then
			local frames = math.max(last.fps * last.seconds, 1)
			measuredTile.value:SetText(("|cffffd100%.2f ms|r  %.1f%%"):format(last.total,
				last.total * 100 / last.frameMs))
			gameTile.value:SetText(last.game and ("%.2f ms  %.1f%%"):format(last.game.addon,
				Share(last.game.addon, last.game.app)) or "-")
			garbageTile.value:SetText(("%.0f KB/s"):format(last.kb))
			slowTile.value:SetText(("%d  %.1f%%"):format(last.spikes[5], last.spikes[5] * 100 / frames))
			worstTile.value:SetText(("%.1f ms"):format(last.worst))
			local sections = {}
			for i, section in ipairs(last.sections) do sections[i] = section end
			table.sort(sections, PART_ORDER[partSort] or PART_ORDER.ms)
			local limit = last.deep and DEEP_CHILD_ROWS or CHILD_ROWS
			for _, section in ipairs(sections) do
				used = used + 1
				partRows[used] = partRows[used] or {}
				partRows[used].data, partRows[used].child = section, false
				-- (A detailed recording times a part twice when it's both one of
				-- the timed parts and a function on ns: "UpdateFrames" and
				-- "ns.UpdateFrames", the same time. Only the first shows.)
				local named = { [section.name] = true }
				for _, child in ipairs(section.children) do
					named[child.name] = true
				end
				local shown = 0
				for _, child in ipairs(section.children) do
					local own = child.name:match("^ns%.(.+)")
					if not (own and named[own]) then
						shown = shown + 1
						if shown > limit then break end
						used = used + 1
						partRows[used] = partRows[used] or {}
						partRows[used].data, partRows[used].child = child, true
					end
				end
			end
		end
		local biggest = math.max(last and last.sections[1] and last.sections[1].ms or 0, 0.0001)
		for _, section in ipairs(last and last.sections or {}) do
			biggest = math.max(biggest, section.ms)
		end
		local total = last and last.total or 0
		partTable:SetShown(used > 0)
		partTable:Fill(used, function(row, i)
			local data, child = partRows[i].data, partRows[i].child
			row.data, row.child = data, child
			row.cells[1]:SetText(child and "    > " .. data.name or data.name)
			row.cells[1]:SetTextColor(child and 0.7 or 1, child and 0.7 or 1, child and 0.7 or 1)
			row.cells[2]:SetText(("%.3f"):format(data.ms))
			row.cells[3]:SetText(child and "" or ("%.0f%%"):format(total > 0 and data.ms * 100 / total or 0))
			row.cells[4]:SetText(("%.2f"):format(data.calls))
			row.cells[5]:SetText(("%.2f"):format(data.worst))
			row.cells[6]:SetText(("%.1f"):format(data.kb))
			if child then
				partTable.Bar(row, data.ms / biggest, 0.45, 0.6, 0.85, 0.25)
			elseif data.kb > 5 then
				partTable.Bar(row, data.ms / biggest, 1, 0.5, 0.15) -- (orange: a lot of garbage)
			else
				partTable.Bar(row, data.ms / biggest, 1, 0.82, 0)
			end
		end)
		if used == 0 then partTable:Hide() end
	end

	-- By feature: the last recording's parts filed under the feature each belongs to
	-- (ns.ProfileRollup), one row a feature, the shared engine and what no rule
	-- names last. Worked out when the tab is picked or the recording changes, not
	-- every second (the recording is one saved table, so the same table is the same
	-- answer).
	local featureHost = tabHosts[2]
	local featureNote = featureHost:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	featureNote:SetPoint("TOPLEFT", featureHost, "TOPLEFT", 0, 0)
	featureNote:SetPoint("RIGHT", content, "RIGHT", -16, 0)
	featureNote:SetJustifyH("LEFT")
	local featureSort, featuresFor, featuresSort, featuresApprox = "ms", nil, nil, nil
	local featureRows = nil -- (the roll-up's list, kept while the recording and the sort are the same)
	local function FeatureTip(row)
		local data = row.data
		if not data then return end
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(data.name, 1, 0.82, 0)
		GameTooltip:AddLine(L["%.4f ms a frame"]:format(data.ms), 1, 1, 1)
		if data.shared then
			GameTooltip:AddLine(L["The update tick and the rules every feature goes through: not split between features."], 0.7, 0.7, 0.7, true)
		elseif data.unmapped then
			GameTooltip:AddLine(L["Timers no feature claims yet."], 0.7, 0.7, 0.7, true)
		end
		for i, part in ipairs(data.parts) do
			if i > 10 then break end
			GameTooltip:AddDoubleLine(part.name, ("%.4f"):format(part.ms), 0.8, 0.8, 0.8, 1, 1, 1)
		end
		GameTooltip:Show()
	end
	local featureTable = Table(featureNote, {
		{ "name", L["Feature"] }, { "ms", L["ms a frame"], 80 }, { "share", L["Share"], 60 },
		{ "top", L["Biggest part"], 230 },
	}, function(key)
		featureSort = key == "name" and "name" or "ms"
		DrawFeatures()
	end, FeatureTip, featureHost)
	function DrawFeatures()
		if not featureHost:IsShown() then return end
		featureTable:ShowSort(featureSort)
		local last = ns.lastProfile
		featureNote:SetText(last and L["The last recording by feature. Each part's time is filed under the feature whose code it is; " ..
			"the shared engine (the update tick and the rules every feature asks) stays apart. Hover a row for its parts."]
			or L["No recording yet. Record one on the Recording tab."])
		if not (last and ns.ProfileRollup) then
			featureTable:Hide()
			return
		end
		if featuresFor ~= last or featuresSort ~= featureSort then
			local rows, _, approx = ns.ProfileRollup(last)
			featureRows, featuresFor, featuresSort, featuresApprox = rows, last, featureSort, approx
			if featureSort == "name" then
				table.sort(featureRows, function(a, b)
					local ra, rb = ns.ProfileFeatureRank(a), ns.ProfileFeatureRank(b)
					if ra ~= rb then return ra < rb end
					return a.name:lower() < b.name:lower()
				end)
			end
		end
		if featuresApprox then
			featureNote:SetText(featureNote:GetText() .. " " .. L["(An older recording: its parts overlap, so these add up to " ..
				"more than the total. Record again.)"])
		end
		local biggest, total = 0.0001, math.max(last.total, 0.0001)
		for _, feature in ipairs(featureRows) do biggest = math.max(biggest, feature.ms) end
		featureTable:Show()
		featureTable:Fill(#featureRows, function(row, i)
			local feature = featureRows[i]
			row.data = feature
			row.cells[1]:SetText(feature.name)
			row.cells[1]:SetTextColor(feature.shared and 0.7 or 1, feature.shared and 0.7 or 1, feature.shared and 0.7 or 1)
			row.cells[2]:SetText(("%.3f"):format(feature.ms))
			row.cells[3]:SetText(("%.0f%%"):format(feature.ms * 100 / total))
			local part = feature.parts[1]
			row.cells[4]:SetText(part and ("%s %.3f"):format(part.name, part.ms) or "")
			if feature.unmapped then
				featureTable.Bar(row, feature.ms / biggest, 0.9, 0.35, 0.25)
			elseif feature.shared then
				featureTable.Bar(row, feature.ms / biggest, 0.6, 0.6, 0.6, 0.3)
			else
				featureTable.Bar(row, feature.ms / biggest, 1, 0.82, 0)
			end
		end)
	end

	-- Performance mode: the three levers (PerfMode.lua), each a card: its name, the
	-- pace switch (Lighter), what it costs in the last recording and what Lighter
	-- would leave (Tools/perf-mode-tab-mock.html, 2026-12-17: "does turning it on make
	-- it faster or slower?"). The cost is read from the recording (ns.ProfilePartCost)
	-- when the tab is picked or the recording changes, like By feature's.
	local perfHost = tabHosts[3]
	local perfNote = perfHost:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	perfNote:SetPoint("TOPLEFT", perfHost, "TOPLEFT", 0, 0)
	perfNote:SetPoint("RIGHT", content, "RIGHT", -16, 0)
	perfNote:SetJustifyH("LEFT")
	perfNote:SetText(L["Lighter checks a feature half as often. |cffffd100That uses less CPU and gives you more frames.|r " ..
		"What you see stays the same, apart from the catch under each one. All start at Full pace, as the game always ran. " ..
		"The figures are from your last recording (the Recording tab)."])
	local perfTotal = perfHost:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	perfTotal:SetPoint("TOPLEFT", perfNote, "BOTTOMLEFT", 0, -10)
	perfTotal:SetJustifyH("LEFT")
	local perfCosts, perfFor, perfCards = {}, nil, {}
	local LIGHTER = 0.5 -- (a lighter loop runs half as often: about half its cost)
	do
		-- One card a lever, every card hung from the one before at the same left edge.
		local previous = perfTotal
		for i, lever in ipairs(ns.PERF_LEVERS) do
			local card = CreateFrame("Frame", nil, perfHost)
			card:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, i == 1 and -10 or -6)
			card:SetPoint("RIGHT", content, "RIGHT", -16, 0)
			card:SetHeight(110)
			local fill = card:CreateTexture(nil, "BACKGROUND")
			fill:SetAllPoints()
			fill:SetColorTexture(0.14, 0.13, 0.11, 0.7)
			for _, edge in ipairs({ "TOP", "BOTTOM" }) do
				local line = card:CreateTexture(nil, "BORDER")
				line:SetColorTexture(0.29, 0.29, 0.27, 1)
				line:SetHeight(1)
				line:SetPoint(edge .. "LEFT")
				line:SetPoint(edge .. "RIGHT")
			end
			for _, edge in ipairs({ "LEFT", "RIGHT" }) do
				local line = card:CreateTexture(nil, "BORDER")
				line:SetColorTexture(0.29, 0.29, 0.27, 1)
				line:SetWidth(1)
				line:SetPoint("TOP" .. edge)
				line:SetPoint("BOTTOM" .. edge)
			end
			local name = card:CreateFontString(nil, "ARTWORK", "GameFontNormal")
			name:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -10)
			name:SetText(lever.name)
			local cost = card:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			cost:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -12)
			cost:SetJustifyH("RIGHT")
			-- (The switch says the pace, so "on" is never a guess: Lighter ticked = half as often.)
			local check = kit.Check(card, lever.key, L["Lighter: half as often"], lever.what .. " " .. lever.effect)
			check:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -28)
			check:HookScript("OnClick", function() DrawPerf() end)
			local text = card:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			text:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -58)
			text:SetPoint("RIGHT", card, "RIGHT", -12, 0)
			text:SetJustifyH("LEFT")
			perfCards[i] = { card = card, cost = cost, text = text, check = check }
			previous = card
		end
	end
	function DrawPerf()
		if not perfHost:IsShown() then return end
		local last = ns.lastProfile
		if perfFor ~= last then
			perfFor = last
			wipe(perfCosts)
			if last then
				for _, lever in ipairs(ns.PERF_LEVERS) do perfCosts[lever.key] = ns.ProfilePartCost(last, lever.part) end
			end
		end
		local sum, saved, known = 0, 0, false
		for i, lever in ipairs(ns.PERF_LEVERS) do
			local ms = perfCosts[lever.key]
			local one = perfCards[i]
			local lighter = one.check:GetChecked()
			-- (Lighter while it recorded: that is what Lighter costs, not to be halved again.
			-- nil: a recording from before it was kept, read as Full pace. Switched on the way:
			-- a figure for neither pace, so none.)
			local was = last and last.lighter and last.lighter[lever.key]
			if ms and was ~= "changed" then
				known = true
				local now = ms
				if lighter and not was then now = ms * LIGHTER elseif was and not lighter then now = ms / LIGHTER end
				sum = sum + now
				if lighter then saved = saved + now / LIGHTER - now end
				local color = lighter and "|cff5fd35f" or "|cffffd100"
				if now ~= ms then
					one.cost:SetText(("|cff9a9a9a%.3f|r  >  %s%s|r"):format(ms, color, L["about %.3f ms a frame"]:format(now)))
				else
					one.cost:SetText(color .. L["%.3f ms a frame"]:format(ms) .. "|r")
				end
			else
				one.cost:SetText("|cff9a9a9a" .. L["Record on the Recording tab to see what it costs."] .. "|r")
			end
			one.text:SetText(("%s\n|cffe58b72%s|r |cff9a9a9a%s|r"):format(lever.what, L["The catch:"], lever.effect))
			one.card:SetHeight(math.max(80, 58 + one.text:GetStringHeight() + 10))
		end
		if not known then
			perfTotal:SetText("|cff9a9a9a" .. L["Record on the Recording tab to see what these three cost."] .. "|r")
		elseif saved > 0 then
			perfTotal:SetText(("%s  |cff5fd35f%s|r"):format(L["These three: %.3f ms a frame"]:format(sum),
				L["(about %.3f ms saved)"]:format(saved)))
		else
			perfTotal:SetText(L["These three: %.3f ms a frame"]:format(sum))
		end
	end

	function Refresh()
		DrawGraph()
		DrawAddons()
		DrawRecording()
		DrawFeatures()
		DrawPerf()
		local on = PageOn() and true or false
		local busy = Busy()
		record:SetText(busy and L["Stop"] or L["Record"])
		record:SetEnabled(on or busy)
	end
	-- (One OnShow, not a HookScript for the graph's samples: lazyPages runs the
	-- script the body set on its first show, not hooks on it.)
	local pageShown = kit.PageShown(Refresh, content)
	canvas:SetScript("OnShow", function(...)
		pageShown(...)
		TabsShown()
		onSample = DrawGraph
	end)
	canvas:SetScript("OnHide", function() onSample = nil end)
	-- (The addons' figures, and whether a recording's running, read again
	-- every second while the page shows and is on: reading them costs
	-- nothing while it's closed or off.)
	local shownAt, wasBusy = 0, false
	ns.SetOnUpdate(canvas, function()
		local now = GetTime()
		if now - shownAt >= 1 then
			shownAt = now
			if PageOn() and not ns.profilerPagePaused then
				DrawAddons()
			end
			local busy = Busy()
			if busy ~= wasBusy then
				wasBusy = busy
				Refresh()
				-- (Ended with the page open: its rows made the page longer, so its height is
				-- fitted again, and once more when they're laid out, as a tab pick does.)
				if not busy then
					kit.FitContentHeight(content)
					C_Timer.After(0, function() kit.FitContentHeight(content) end)
				end
			elseif busy then
				DrawRecording() -- (the time left)
			end
		end
	end)
	-- (The graph's width is only known once laid out.)
	graph:SetScript("OnSizeChanged", DrawGraph)
	-- (The page's parts, for the perf test's Profiler page windows and timings:
	-- Dev/PerfTest.lua profilerpage.)
	Adopt(switch) -- (the page as it was: onto the Recording tab)
	ns.profilerPageParts = { graph = graph, addonTable = addonTable, partTable = partTable, featureTable = featureTable,
		DrawFeatures = DrawFeatures, PickTab = PickTab, tabHosts = tabHosts, perfCards = perfCards,
		DrawGraph = DrawGraph, DrawAddons = DrawAddons, DrawRecording = DrawRecording, ReadAddons = ReadAddons }
	end
	ns.LazyPageBody(canvas, "Profiler", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Profiler")
end
