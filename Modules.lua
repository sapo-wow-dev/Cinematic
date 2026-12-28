-- Parts of the addon that can be left out, so their code never runs (no
-- frames, events, hooks or update loops): Visions, from its General page's
-- Load Visions switch (2026-11-21), and Cameras, from Camera > General's
-- Load Cameras, Style from Style > General's Load Style, and Atmosphere from
-- Atmosphere > General's Load Atmosphere. One addon in the game's AddOns
-- list, not one per part.
--
-- A part's files load as every file does, but only their settings and data
-- run then (ns.DEFAULTS and the like: profiles, sharing and Reset keep them
-- with the part left out). The rest of each file is a function handed to
-- ns.Module. The saved settings arrive only once every file has run
-- (ADDON_LOADED), so those functions wait till then: ns.RunModules runs them
-- in .toc order as ADDON_LOADED starts (Locales.lua calls it once it has set
-- the language, so the texts they read are translated; Core.lua's settings
-- aren't up yet), each part's unless it's switched off.
--
-- The choice is CinematicDB.load<Part> (loadVisions = false: left out),
-- outside the profiles: a profile can't take a part away, and it needs a
-- /reload either way, but for Quality of Life: switched at once, no reload
-- (ns.LivePart below). Tools/offline/modules.lua checks both ways.
local _, ns = ...

-- Every event, script, hook and ticker a file sets, timed by the profiler
-- (Profiler.lua) under a name that says where it is, so none of it lands in
-- the analyzer's "(not timed)" (2026-12-03: 0.07-2.0 ms a frame of the
-- game's figure no timer named). A file opens with
--   local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("Frames.lua")
-- (only the ones it uses) and the game's own are used as they were, except:
--   CreateFrame("Frame") with no template: the frame's OnEvent is timed as
--     "<file> <EVENT>", each event its own row; OnUpdate, OnShow, OnHide,
--     OnSizeChanged, OnValueChanged, OnAttributeChanged as "<file> <script>"
--     (SetScript and HookScript both). Other kinds and templates untouched.
--   hooksecurefunc: the hook timed as "<file> hook <function>".
--   C_Timer.NewTicker: "<file> ticker"; After and NewTimer: "<file> timer",
--     wrapped only while recording (no closure otherwise).
-- A handler that is timed already (ns.Profiled, ns.SetOnUpdate's loops) is
-- left as it is, under its own name. While not recording, a timed handler
-- costs one more function call and a check, as ns.Profiled's do.
-- Here, not in Profiler.lua: the first file, so every file can use it as it
-- loads. The timing itself is ns.ProfileRun (Profiler.lua), only reached
-- while recording.
do
	-- (Every function made to be timed, ns.Profiled's too: weak keys.)
	local timedWrappers = setmetatable({}, { __mode = "k" })
	ns.timedWrappers = timedWrappers
	-- ([wrapper] = the handler it times: a plain frame's GetScript hands back
	-- the handler that was set, so code comparing GetScript with its own
	-- function works as before. Run q82ba, 2026-12-03: a step re-wrapping the
	-- director whenever GetScript ~= its own froze the game; the check found
	-- ns.WakeOrbit's the same.)
	local originals = setmetatable({}, { __mode = "k" })
	-- ([wrapper] = its profiler row's name: /cine debug perf restloops lists
	-- every frame's OnUpdate by it. One write a wrapper made, nothing a call.)
	local timedNames = setmetatable({}, { __mode = "k" })
	ns.timedNames = timedNames
	local TIMED_SCRIPTS = { OnEvent = true, OnUpdate = true, OnShow = true, OnHide = true, OnSizeChanged = true,
		OnValueChanged = true, OnAttributeChanged = true }

	local function Timed(name, fn)
		local wrapped = function(...)
			if not ns.profiling then return fn(...) end
			return ns.ProfileRun(name, fn, ...)
		end
		timedWrappers[wrapped], originals[wrapped], timedNames[wrapped] = true, fn, name
		return wrapped
	end
	-- (An OnEvent: a row for each event, its name made once.)
	local function TimedEvents(prefix, fn)
		local names = {}
		local wrapped = function(self, event, ...)
			if not ns.profiling then return fn(self, event, ...) end
			local key = event == nil and false or event
			local name = names[key]
			if not name then
				name = prefix .. " " .. (type(event) == "string" and event or "(called)")
				names[key] = name
			end
			return ns.ProfileRun(name, fn, self, event, ...)
		end
		timedWrappers[wrapped], originals[wrapped] = true, fn
		return wrapped
	end

	-- The game's methods, whatever the frame's kind keeps them in.
	local function Method(frame, key)
		local meta = getmetatable(frame)
		local index = meta and meta.__index
		if type(index) == "table" then return index[key] end
		if type(index) == "function" then return index(frame, key) end
	end

	function ns.TimedFile(file)
		-- [script] = { [fn] = its timed wrapper }: one wrapper per handler,
		-- however often it's set (loops set and cleared each fight). Weak both
		-- ways: a handler made fresh each time goes with its wrapper.
		local caches = {}
		local function Wrap(script, fn)
			if type(fn) ~= "function" or timedWrappers[fn] then return fn end
			local cache = caches[script]
			if not cache then
				cache = setmetatable({}, { __mode = "kv" })
				caches[script] = cache
			end
			local wrapped = cache[fn]
			if not wrapped then
				wrapped = script == "OnEvent" and TimedEvents(file, fn) or Timed(file .. " " .. script, fn)
				cache[fn] = wrapped
			end
			return wrapped
		end
		local function SetScript(self, script, fn, ...)
			if fn and TIMED_SCRIPTS[script] then fn = Wrap(script, fn) end
			return Method(self, "SetScript")(self, script, fn, ...)
		end
		local function HookScript(self, script, fn, ...)
			if fn and TIMED_SCRIPTS[script] then fn = Wrap(script, fn) end
			return Method(self, "HookScript")(self, script, fn, ...)
		end
		local function GetScript(self, script, ...)
			local fn = Method(self, "GetScript")(self, script, ...)
			return originals[fn] or fn
		end
		local function TimedCreateFrame(kind, name, parent, template, ...)
			local frame = CreateFrame(kind, name, parent, template, ...)
			-- (Plain frames only: a template's frame may be the game's secure
			-- kind, where a field of ours could taint it.)
			if template == nil and type(kind) == "string" and kind:lower() == "frame" and type(frame) == "table" then
				frame.SetScript, frame.HookScript, frame.GetScript = SetScript, HookScript, GetScript
			end
			return frame
		end
		local function TimedHook(a, b, c)
			if c ~= nil then -- (hooksecurefunc(table, "name", fn))
				return hooksecurefunc(a, b, type(c) == "function" and not timedWrappers[c]
					and Timed(file .. " hook " .. tostring(b), c) or c)
			end
			return hooksecurefunc(a, type(b) == "function" and not timedWrappers[b]
				and Timed(file .. " hook " .. tostring(a), b) or b)
		end
		-- (C_Timer's own looked up at each call: offline tests replace them.)
		local timer = setmetatable({
			After = function(seconds, fn)
				if ns.profiling then fn = Wrap("timer", fn) end
				return C_Timer.After(seconds, fn)
			end,
			NewTimer = function(seconds, fn, ...)
				if ns.profiling then fn = Wrap("timer", fn) end
				return C_Timer.NewTimer(seconds, fn, ...)
			end,
			NewTicker = function(seconds, fn, ...)
				return C_Timer.NewTicker(seconds, Wrap("ticker", fn), ...)
			end,
		}, { __index = function(_, key) return C_Timer[key] end })
		return TimedCreateFrame, TimedHook, timer
	end

	-- The same, one call at a time, for a file with no room for three more
	-- locals (Lua's 200 a file: Frames.lua, PlateParts.lua):
	--   ns.TimedFrame("Frames.lua")              CreateFrame("Frame"), timed
	--   ns.TimedHook("Frames.lua", ...)          hooksecurefunc(...), timed
	--   ns.TimedTicker("Frames.lua", s, fn, n)   C_Timer.NewTicker, timed
	--   ns.TimedAfter("Frames.lua", s, fn)       C_Timer.After, timed while recording
	local perFile = {}
	local function For(file)
		local kit = perFile[file]
		if not kit then
			local frame, hook, timer = ns.TimedFile(file)
			kit = { frame = frame, hook = hook, timer = timer }
			perFile[file] = kit
		end
		return kit
	end
	function ns.TimedFrame(file, name, parent) return For(file).frame("Frame", name, parent) end
	function ns.TimedHook(file, ...) return For(file).hook(...) end
	function ns.TimedTicker(file, ...) return For(file).timer.NewTicker(...) end
	function ns.TimedAfter(file, ...) return For(file).timer.After(...) end
	-- frame:HookScript(script, fn) or SetScript on a frame that isn't one of
	-- ns.TimedFile's (the game's own: GameTooltip, a plate, a bar's alert),
	-- timed as "<file> <frame's name> <script>" (the name read once, here).
	local function Label(file, frame, script)
		local name = frame.GetName and frame:GetName()
		return file .. " " .. (type(name) == "string" and (name .. " ") or "") .. script
	end
	function ns.TimedHookScript(file, frame, script, fn, ...)
		if type(fn) == "function" and not timedWrappers[fn] then fn = Timed(Label(file, frame, script), fn) end
		return frame:HookScript(script, fn, ...)
	end
	function ns.TimedSetScript(file, frame, script, fn, ...)
		if type(fn) == "function" and not timedWrappers[fn] then fn = Timed(Label(file, frame, script), fn) end
		return frame:SetScript(script, fn, ...)
	end
end

-- name -> the CinematicDB key that leaves it out (false)
-- (Quality of Life too since 2026-12-05, the user: "make quality of life a
-- module": its pages and the Wheels under it, all their code.)
local PARTS = { visions = "loadVisions", cameras = "loadCameras", style = "loadStyle", atmosphere = "loadAtmosphere",
	qol = "loadQoL" }
ns.MODULE_KEYS = PARTS

-- What the rest of the addon asks a part as it plays, with that part left
-- out: "no", nothing done. (Every nameplate asks Quest Vision about its unit;
-- the panels tell Quest Talk where the game's window was.) Only ones called
-- without a check first: a check (if ns.X then) is left to find nothing.
local function No() return false end
local function Nothing() end
ns.MODULE_STAND_INS = {
	visions = { IsQuestMob = No, SoftPlateHidden = No, CardOn = No, SetQuestMark = Nothing, SizeQuestMark = Nothing,
		NoteTalkSpot = Nothing, ShowTimeOfDayTitle = Nothing },
	-- (Every camera off and why; no scene, script or camera running; the
	-- calls that move or stop one doing nothing.)
	cameras = {
		TriggerSetting = No, TriggerStartsCine = No, TriggerHasCamera = No, StillRunsAFK = No, CameraRowsScripted = No,
		CameraCall = No, TriggerRowNow = Nothing, PlayingCameraScript = Nothing, PlayingCameraKey = Nothing,
		FlightDuration = Nothing, FlightCardTime = Nothing, ActiveEvent = Nothing, FindCameraScript = Nothing,
		CameraRowsOff = function() return true end,
		CameraRowsOffWhy = function() return "Cameras aren't loaded (Load Cameras is off)" end,
		CameraWheelCant = function() return ns.L["Cameras aren't loaded"] end,
		PlayCameraScript = function() return false, ns.L["Cameras aren't loaded"] end,
		ToggleFlyBy = function() return false, ns.L["Cameras aren't loaded"] end,
		StopOrbitNow = Nothing, StopIdleZoomNow = Nothing, CancelDeathZoom = Nothing, UpdateOrbit = Nothing,
		UpdateTaxi = Nothing, HookCameraInput = Nothing, HookTaxiRoutes = Nothing, LoginZoom = Nothing,
		StandUpFromDeathTest = Nothing, LieDownForDeathTest = Nothing, CloseCameraWheel = Nothing,
		StopCameraScript = Nothing, CallCameraFunction = Nothing, OpenCameraWheel = Nothing, OnPlayerZoom = Nothing,
	},
	-- (No theme, override or row look: the game's look, as with every Style
	-- page off. The swipe texture the cooldown text uses either way.)
	style = {
		StyleOverride = Nothing, StyleOverrideText = Nothing, ThemePanel = Nothing, ThemeRing = Nothing, ThemeOrnament = Nothing,
		HideThemeSlice = Nothing, ThemeNoSnap = Nothing, DressThemeGrain = Nothing,
		DressThemeCorners = Nothing, RefreshQuestTrackerStyle = Nothing, RestoreStyleThemeBackup = Nothing,
		RestoreDeletedStyleTheme = Nothing, DressThemeSlice = No, PlateLooksOn = No, PlateLookNow = No,
		ActiveStyleTheme = function() return {} end, StyleThemeBackups = function() return {}, {} end,
		AddProfileStyleTheme = function() return nil, ns.ModuleLeftOutLine("style") end,
		SQUARE_SWIPE = "Interface\\Buttons\\WHITE8X8",
	},
	-- (No tint, letterbox, haze, Graphics+ or music: nothing drawn, written or
	-- faded. Death Vision's screen, a Vision, is made and run by the tint's
	-- calls: with the tint left out these make and run it alone. The music
	-- volume isn't remembered, as with the Audio page off.)
	atmosphere = {
		CreateTint = function() if ns.CreateDeathScreen then ns.CreateDeathScreen() end end,
		UpdateTint = function(_, elapsed) if ns.UpdateDeathVision then ns.UpdateDeathVision(elapsed or 0) end end,
		HideTintWash = Nothing, RefreshTint = Nothing, CreateLetterbox = Nothing, UpdateLetterbox = Nothing,
		LetterboxUp = No, LetterboxOnDiscover = Nothing, UpdateMusic = Nothing, StopMusicNow = Nothing,
		StopCombatMusicNow = Nothing, StopDeathSongNow = Nothing, MusicTrace = Nothing, PickDeathSong = Nothing,
		SetDeathSong = Nothing, EndSceneMusic = Nothing,
		RestoreMusicVolume = function() if ns.db then ns.db.musicVolume = nil end end,
		music = { managing = false, level = 0, volume = 1 },
	},
	-- (/cine keys and the chat debug commands: they say it's left out.)
	qol = {
		KeyboardMapSearch = function() ns.Print(ns.ModuleLeftOutLine("qol")) end,
		KeyboardMapToggle = function() ns.Print(ns.ModuleLeftOutLine("qol")) end,
		KeyboardMapDebug = function() ns.Print(ns.ModuleLeftOutLine("qol")) end,
		ChatHistoryReport = function() ns.Print(ns.ModuleLeftOutLine("qol")) end,
		ToggleChatCopyRaw = function() ns.Print(ns.ModuleLeftOutLine("qol")) return false end,
	},
}

-- The game's key bindings (Bindings.xml) call some of a part's functions by
-- name, and no addon can take a binding away: left out, each says so.
local KEY_STAND_INS = {
	cameras = { "Cinematic_CameraWheel", "Cinematic_CustomTrigger", "Cinematic_ToggleShoulderCam" },
	atmosphere = { "Cinematic_ToggleLetterbox" },
	qol = { "Cinematic_KeyboardMap" }, -- (the wheels' keys click buttons that aren't made: nothing happens)
}
-- (The line a left-out part's key or command prints.)
local LEFT_OUT_LINE = {
	visions = "Visions isn't loaded (Visions > General)",
	cameras = "Cameras aren't loaded (Camera > General > Load Cameras)",
	style = "Style isn't loaded (Style > General > Load Style)",
	atmosphere = "Atmosphere isn't loaded (Atmosphere > General > Load Atmosphere)",
	qol = "Quality of Life is off (Cinematic > Settings)",
}
function ns.ModuleLeftOutLine(name)
	local line = LEFT_OUT_LINE[name] or name
	return ns.L and ns.L[line] or line
end

-- The one Reload box of ours: every reason a reload is wanted in one box,
-- never two at once (the user, 2026-11-22: picking Shoulder Cam showed the
-- parts' box and Edit Mode's layout box together, "should be one popup").
-- The parts whose Load button differs from what's loaded now: from a Load
-- button (Options.lua ns.MakeLoadButton) and from picking a profile that leaves parts
-- out (Profiles.lua ns.ProfilePartsPicked), the same words either way ("keep
-- everything in sync"). Other reasons by key (ns.AskReload: Edit Mode's
-- layout and its bars, Profiles/Layouts.lua), kept by name for
-- ns.ReloadReasons; the box itself says one plain sentence. A reason stays till the reload (Later doesn't
-- make it untrue). Where the game puts its boxes, at the game's width (a
-- long list wraps; widened to one line it didn't match the game's other
-- boxes, the user 2026-11-22).
local ASK_ORDER = { "visions", "cameras", "style", "atmosphere", "qol" }
local ASK_NAMES = { visions = "Visions", cameras = "Cameras", style = "Style", atmosphere = "Atmosphere",
	qol = "Quality of Life" }
ns.MODULES_RELOAD_POPUP = "CINEMATIC_LOAD_PARTS"
local reasons, reasonOrder = {}, {} -- key -> { phrase, alone }; keys in the order asked
-- (A quiet reason filed since the box last showed: the box comes up as our
-- settings close, ns.SettingsClosedAsk. Head sway, the user 2026-12-11: "on
-- Reload or close", not a box at every slider step.)
local closeAsk = false
local function PartsPhrases(L)
	local load, unload = {}, {}
	for _, part in ipairs(ASK_ORDER) do
		if ASK_NAMES[part] and ns.ModuleWanted(part) ~= ns.ModuleLoaded(part) then
			local list = ns.ModuleWanted(part) and load or unload
			list[#list + 1] = L[ASK_NAMES[part]]
		end
	end
	local phrases = {}
	if #load > 0 then phrases[#phrases + 1] = L["load %s"]:format(table.concat(load, ", ")) end
	if #unload > 0 then phrases[#phrases + 1] = L["unload %s"]:format(table.concat(unload, ", ")) end
	return phrases
end
-- Why a reload is wanted now, each reason by name (nil: nothing to reload):
-- for tests and debugging, never shown. New players didn't know what
-- "Quality of Life" or "Edit Mode layouts" were (the user, 2026-12-08): the
-- box says one plain sentence, ns.ReloadBoxText.
function ns.ReloadReasons()
	local L = ns.L
	local phrases = PartsPhrases(L)
	local others = {}
	for _, key in ipairs(reasonOrder) do
		if reasons[key] then others[#others + 1] = reasons[key] end
	end
	if #phrases == 0 and #others == 1 and others[1].alone then return others[1].alone end
	for _, reason in ipairs(others) do phrases[#phrases + 1] = reason.phrase end
	if #phrases == 0 then return nil end
	local ask = #phrases < 2 and phrases[1]
		or table.concat(phrases, ", ", 1, #phrases - 1) .. L[" and "] .. phrases[#phrases]
	return L["Reload now to %s"]:format(ask)
end
-- The box's words now (nil: nothing to reload): the same plain sentence
-- whatever the reasons.
function ns.ReloadBoxText()
	if not ns.ReloadReasons() then return nil end
	return ns.L["Cinematic needs a reload for some changes to take effect."]
end
local function ShowReloadBox()
	local L = ns.L
	local which = ns.MODULES_RELOAD_POPUP
	ns.HidePopup(which) -- (its text anew, or gone)
	local text = ns.ReloadBoxText()
	if not text then return false end
	closeAsk = false -- (asked now: closing the settings doesn't ask again till another change)
	StaticPopupDialogs[which] = {
		text = "%s", button1 = RELOADUI or L["Reload"], button2 = L["Later"],
		OnAccept = function() ns.Reload() end,
		cineReload = 1, -- (Forever: a secure Reload over the button, QoL/Reload.lua)
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
	ns.ShowPopup(which, text)
	return true
end
-- The parts' reason, worked out anew (nothing to reload for them: only the
-- others ask, or the box goes). True: the box is up.
function ns.AskModulesReload()
	return ShowReloadBox()
end
-- Another reason to reload, into the one box: phrase for a list ("switch
-- Edit Mode layouts"), alone for its own words when it's the only one.
function ns.AskReload(key, phrase, alone)
	if not reasons[key] then reasonOrder[#reasonOrder + 1] = key end
	reasons[key] = { phrase = phrase, alone = alone }
	return ShowReloadBox()
end
-- The same, filed with no box now: the box comes up when our settings close
-- (ns.SettingsClosedAsk) or something asks (ns.AskModulesReload: a Reload
-- button). again: changed anew, so closing asks again even after a Later;
-- without it, a reason already filed doesn't ask twice.
function ns.NoteReload(key, phrase, alone, again)
	local old = reasons[key]
	if not old then reasonOrder[#reasonOrder + 1] = key end
	if again or not old then closeAsk = true end
	if old and old.phrase == phrase and old.alone == alone then return end
	reasons[key] = { phrase = phrase, alone = alone }
	-- (The box up already: its words anew.)
	if ns.PopupVisible and ns.PopupVisible(ns.MODULES_RELOAD_POPUP) then ShowReloadBox() end
end
-- Our settings closed (Options.lua's ns.WatchSettingsCanvas): the box, if a
-- quiet reason came since it last showed. hook: run first, to file one
-- (Head sway's settings changed by a page Reset). True: the box is up.
ns.settingsClosedHooks = {}
function ns.SettingsClosedAsk()
	for _, fn in ipairs(ns.settingsClosedHooks) do fn() end
	if not closeAsk then return false end
	if ns.PopupVisible and ns.PopupVisible(ns.MODULES_RELOAD_POPUP) then
		closeAsk = false
		return true
	end
	return ShowReloadBox()
end
-- A reason no longer true (a newer profile's layout needs no reload): out
-- of the box, its words anew if it's up (gone with nothing left), and not
-- counted by ns.ReloadBoxText (the welcome window came back after a reload
-- nothing needed). Audit 2026-11-22.
function ns.DropReloadReason(key)
	if not reasons[key] then return end
	reasons[key] = nil
	for i = #reasonOrder, 1, -1 do
		if reasonOrder[i] == key then table.remove(reasonOrder, i) end
	end
	if ns.PopupVisible and ns.PopupVisible(ns.MODULES_RELOAD_POPUP) then ShowReloadBox() end
end

local queue = {}
local ran = false
local loaded = {} -- name -> true: its code ran (false: left out, or a live part switched off)
-- A part switched with no reload (the user, 2026-12-28, of Quality of Life's: "make it so it doesnt require a reload").
-- fn(on): its switches read off or as saved, before its code runs and as it's switched. Off: its code is still there till
-- the next reload, idle, as with each of its switches off. On, left out at login: its code, kept waiting, runs then.
-- Cost: one login's kept functions while it's left out; nothing runs.
local live = {} -- name -> fn
local waiting = {} -- name -> its files' functions, not run yet
function ns.LivePart(name, fn) live[name] = fn end
-- frame:RegisterEvent(event) for PLAYER_LOGIN or PLAYER_ENTERING_WORLD in a live part's file: its code run later than
-- that, the frame's handler is called once in its place.
local late
function ns.AtLogin(frame, event)
	frame:RegisterEvent(event)
	if late then late[#late + 1] = { frame = frame, event = event } end
end

-- (ns.Guard isn't loaded yet: the error goes to the game's handler, as a
-- file's error as it loads would, and the other parts still run.)
local function Run(fn)
	xpcall(fn, function(err)
		local handler = geterrorhandler and geterrorhandler()
		if handler then handler(err) end
		return err
	end)
end

-- Parts a new install starts without (the user 2026-12-09: "i want QoL off
-- by default from now on", new installs only). A player who has Cinematic
-- keeps theirs: no saved choice still means wanted for them. A new install
-- is told by no saved settings as the parts start (RunModules, before Core
-- makes CinematicDB), and its choice saved by ns.NewInstallParts (Core.lua,
-- as it makes them), so it stays left out at the next login.
local OFF_FOR_NEW = { qol = true }
local freshStart = false

-- Whether the saved settings want this part (true before they arrive, but a
-- new install's OFF_FOR_NEW parts once RunModules has seen no settings).
function ns.ModuleWanted(name)
	local key = PARTS[name]
	local db = _G.CinematicDB
	if type(db) ~= "table" then return not (freshStart and OFF_FOR_NEW[name]) end
	if freshStart and OFF_FOR_NEW[name] and key and db[key] == nil then return false end
	return not (key and db[key] == false)
end

-- A new install's (or Reset addon's: Core.lua's ns.newInstall) parts left
-- out, saved: only where nothing's chosen yet. Once, at ADDON_LOADED.
function ns.NewInstallParts(db)
	for name in pairs(OFF_FOR_NEW) do
		local key = PARTS[name]
		if key and db[key] == nil then db[key] = false end
	end
end

-- Whether this part's code is running (false: left out, or not yet started).
function ns.ModuleLoaded(name)
	return loaded[name] == true
end

-- Each part's files, by name (Tint.lua), as their code was handed in: what
-- /cine debug loadparts checks the game's running loops against (a loop
-- from one of them with the part left out is a leak). A file of more than
-- one part (the Style Studio's core) only while none of them is loaded.
local partFiles = {}
local sharedFiles = {} -- file -> its parts' list
local function Loaded(name)
	if type(name) ~= "table" then return loaded[name] == true end
	for _, each in ipairs(name) do
		if loaded[each] then return true end
	end
	return false
end
function ns.ModuleFiles(name)
	local list = partFiles[name] or {}
	if not next(sharedFiles) then return list end
	local out = {}
	for file in pairs(list) do
		if not (sharedFiles[file] and Loaded(sharedFiles[file])) then out[file] = true end
	end
	return out
end

-- fn: the rest of a part's file. (Handed in after the start, it runs now.)
-- name: a part, or a list of parts: runs with any of them loaded (the Style
-- Studio's core: Style's pages and the Visions' looks, 2026-12-06).
function ns.Module(name, fn)
	local names = type(name) == "table" and name or { name }
	for _, each in ipairs(names) do assert(PARTS[each], "unknown module " .. tostring(each)) end
	-- (The game's stack text; offline, Lua's own.)
	local stack = (debugstack and debugstack(2, 1, 0)) or (debug and debug.traceback and debug.traceback("", 2)) or ""
	-- (Loads before Checks.lua, so no ns.Stack: a secret stack is skipped here.)
	local file = type(stack) == "string" and not (issecretvalue and issecretvalue(stack))
		and stack:match("([%w_]+%.lua)")
	if file then
		for _, each in ipairs(names) do
			partFiles[each] = partFiles[each] or {}
			partFiles[each][file] = true
		end
		if #names > 1 then sharedFiles[file] = names end
	end
	if ran then
		if Loaded(name) then Run(fn) end
		return
	end
	queue[#queue + 1] = { name = name, fn = fn }
end

-- fn: what another file does when this part is left out (takes away its
-- wheel slots, say), as the parts start. (Handed in after: runs now.)
local leftOut = {}
function ns.ModuleLeftOut(name, fn)
	assert(PARTS[name], "unknown module " .. tostring(name))
	if ran then
		if not loaded[name] then Run(fn) end
		return
	end
	leftOut[#leftOut + 1] = { name = name, fn = fn }
end

-- A part's settings: most of its files' DEFAULTS are set in the code that
-- waits, some deep in it (after frames and hooks). So the defaults a part
-- added are noted as it runs, written into the saved settings as it's
-- switched off (ns.SetModuleWanted: CinematicDB.moduleDefaults[name],
-- copies), and put back into ns.DEFAULTS while it's left out: the profiles
-- carry, save and reset every key in DEFAULTS, and would drop the part's
-- settings without them.
local function Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = Copy(v) end
	return out
end
local added = {} -- name -> { key = default } this load, from its code
local base = {} -- key -> true: in DEFAULTS as the files had loaded (before any part ran)
-- The defaults a part's code added this load (Tools/offline/modules.lua
-- checks them against a copy before and a walk after each part).
function ns.ModuleAdded(name) return added[name] end

function ns.RunModules()
	if ran then return end
	ran = true
	-- (How things stood as they started, for /cine debug loadparts: before
	-- Core.lua's ns.db, after the language.)
	ns.moduleStart = { db = ns.db ~= nil, locale = ns.locale, combat = InCombatLockdown and InCombatLockdown() or false,
		saved = type(_G.CinematicDB) == "table" }
	-- (A new install, or Reset addon's reload (its kept profiles marked
	-- resetKept, Core.lua's ns.newInstall): OFF_FOR_NEW's parts not started.)
	freshStart = not ns.moduleStart.saved or _G.CinematicDB.resetKept == true
	for name in pairs(PARTS) do loaded[name] = ns.ModuleWanted(name) end
	local list = queue
	queue = nil
	local DEFAULTS = ns.DEFAULTS
	for k in pairs(DEFAULTS) do base[k] = true end
	-- The keys each part adds, noted as it adds them: __newindex runs only
	-- for a key not in DEFAULTS yet. (Was a copy of every key before each
	-- part and a walk after: 8,229 keys x 118 parts, ~115 ms and ~44 MB at
	-- every load, Tools/offline/loadcost.lua 2026-12-04.) Copied once the
	-- part has run, as it left them (a table it filled in after adding it).
	local fresh, n = {}, 0
	local watch = { __newindex = function(t, k, v)
		rawset(t, k, v)
		n = n + 1
		fresh[n] = k
	end }
	for _, each in ipairs(list) do
		if live[each.name] and not loaded[each.name] then
			waiting[each.name] = waiting[each.name] or {}
			table.insert(waiting[each.name], each.fn)
		elseif Loaded(each.name) then
			setmetatable(DEFAULTS, watch)
			Run(each.fn)
			setmetatable(DEFAULTS, nil)
			-- (A file of more than one part: its defaults are the first loaded one's.)
			local owner = each.name
			if type(owner) == "table" then
				for _, part in ipairs(owner) do
					if loaded[part] then owner = part break end
				end
			end
			local mine = added[owner] or {}
			added[owner] = mine
			for i = 1, n do
				local k = fresh[i]
				local v = DEFAULTS[k]
				if v ~= nil and type(v) ~= "function" then mine[k] = Copy(v) end
				fresh[i] = nil
			end
			n = 0
		end
	end
	local db = _G.CinematicDB
	local kept = type(db) == "table" and type(db.moduleDefaults) == "table" and db.moduleDefaults or {}
	for name in pairs(PARTS) do
		if not loaded[name] and type(kept[name]) == "table" then
			for k, v in pairs(kept[name]) do
				if DEFAULTS[k] == nil then DEFAULTS[k] = Copy(v) end
			end
		end
	end
	for _, each in ipairs(leftOut) do
		if not loaded[each.name] then Run(each.fn) end
	end
	leftOut = nil
	for name, fn in pairs(live) do
		if not loaded[name] then fn(false) end
	end
	for name, list in pairs(ns.MODULE_STAND_INS) do
		if not loaded[name] then
			for key, fn in pairs(list) do
				if ns[key] == nil then ns[key] = fn end
			end
		end
	end
	for name, list in pairs(KEY_STAND_INS) do
		if not loaded[name] then
			for _, global in ipairs(list) do
				if rawget(_G, global) == nil then
					-- (Our own key binding's global, only while it doesn't exist.)
					_G[global] = function() if ns.Print then ns.Print(ns.ModuleLeftOutLine(name)) end end -- dont-ok: test-global-swap-taint
				end
			end
		end
	end
end

local ON_LEAVE = {
	atmosphere = function() if ns.GraphicsPlusPutBack then ns.GraphicsPlusPutBack() end end,
}

-- Leaves a part out from the next /reload (wanted false), or brings it back.
-- Its defaults are written down only now, while its code has run (2,000
-- and more for Visions: not kept in every player's saved settings), and
-- taken out again once it's loaded (below).
function ns.SetModuleWanted(name, wanted)
	local key = PARTS[name]
	local db = _G.CinematicDB
	if not key or type(db) ~= "table" then return end
	db[key] = wanted and true or false
	-- (What a part must undo as it's left out, now, while its code is here:
	-- Graphics+'s settings back to the game's, which keeps them between sessions.)
	if not wanted and loaded[name] and ON_LEAVE[name] then Run(ON_LEAVE[name]) end
	-- (Ticked again before a reload, still loaded: its code has its defaults, no copy.)
	if wanted and loaded[name] and type(db.moduleDefaults) == "table" then
		db.moduleDefaults[name] = nil
		if next(db.moduleDefaults) == nil then db.moduleDefaults = nil end
	end
	if wanted or not loaded[name] or not added[name] then return end
	local kept = {}
	for k, v in pairs(added[name]) do kept[k] = v end
	-- (And every default made since the files loaded that isn't another
	-- part's: its pages' as they were built (a tab's switch, tabOn:<page>:<n>;
	-- a camera's row), the Keybinds tabs'... Put back only where missing.)
	local others = {}
	for other, list in pairs(added) do
		if other ~= name then for k in pairs(list) do others[k] = true end end
	end
	for k, v in pairs(ns.DEFAULTS) do
		if not base[k] and not others[k] and kept[k] == nil and type(v) ~= "function" then kept[k] = Copy(v) end
	end
	if type(db.moduleDefaults) ~= "table" then db.moduleDefaults = {} end
	db.moduleDefaults[name] = kept
end

-- A live part (ns.LivePart) made as its switch says now, no reload: true. Another: false, it needs one. Its code's first
-- run makes secure buttons: in a fight, once it's over.
local afterFight = CreateFrame("Frame")
function ns.SyncPart(name)
	local on = ns.ModuleWanted(name)
	if not live[name] or not ran then return false end
	if on == loaded[name] then return true end
	local first = on and waiting[name]
	if first and InCombatLockdown() then
		afterFight:RegisterEvent("PLAYER_REGEN_ENABLED")
		return true
	end
	loaded[name] = on
	live[name](on)
	if first then
		waiting[name] = nil
		added[name] = added[name] or {}
		late = {}
		for _, fn in ipairs(first) do Run(fn) end
		local frames = late
		late = nil
		for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD" }) do
			for _, each in ipairs(frames) do
				if each.event == event then
					Run(function() each.frame:GetScript("OnEvent")(each.frame, event) end)
				end
			end
		end
	end
	local db = _G.CinematicDB
	if on and type(db.moduleDefaults) == "table" then
		db.moduleDefaults[name] = nil
		if next(db.moduleDefaults) == nil then db.moduleDefaults = nil end
	end
	if ns.PartSwitched then Run(function() ns.PartSwitched(name, on) end) end
	return true
end
afterFight:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_REGEN_ENABLED")
	for name in pairs(live) do ns.SyncPart(name) end
end)

-- (Loaded again: its code has its defaults, the copy goes. At login:
-- CinematicDB is made at ADDON_LOADED, after the parts ran.)
local cleaner = CreateFrame("Frame")
cleaner:RegisterEvent("PLAYER_LOGIN")
cleaner:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	local db = _G.CinematicDB
	if type(db) ~= "table" or type(db.moduleDefaults) ~= "table" then return end
	for name in pairs(PARTS) do
		if loaded[name] then db.moduleDefaults[name] = nil end
	end
	if next(db.moduleDefaults) == nil then db.moduleDefaults = nil end
end)
