-- A stand-in for the game, enough for the addon's files to load outside WoW
-- (Lua 5.1): every frame is a table that keeps its parent, scripts, events
-- and text, and any other API call or global hands back a do-nothing stub.
-- For the offline tools (Tools/offline/run.lua), not the addon.
--
-- client: "forever" or "retail" (which client the files think they're on).

local M = {}

-- strsplit(sep, text[, limit]): the pieces of text between any of sep's
-- characters, the last piece holding the rest once limit is reached.
local find, sub = string.find, string.sub
local function SplitFrom(text, set, plain, from, left)
	if left == 1 then return sub(text, from) end
	local at, stop = find(text, set, from, plain)
	if not at then return sub(text, from) end
	return sub(text, from, at - 1), SplitFrom(text, set, plain, stop + 1, left and left - 1)
end
function M.Split(sep, text, limit)
	text = tostring(text)
	local plain = #sep == 1
	-- (Several characters: any one of them, as a set; interned after the first call.)
	local set = plain and sep or ("[" .. sep:gsub("[%]%%%^%-]", "%%%0") .. "]")
	return SplitFrom(text, set, plain, 1, tonumber(limit) and limit > 0 and limit or nil)
end

-- The do-anything stub: indexing or calling it gives it back, arithmetic
-- gives 0, joining gives "".
local Stub = {}
local stubMeta = {}
stubMeta.__index = function() return Stub end
stubMeta.__call = function() return Stub end
for _, op in ipairs({ "__add", "__sub", "__mul", "__div", "__mod", "__pow", "__unm" }) do
	stubMeta[op] = function() return 0 end
end
stubMeta.__concat = function(a, b)
	return (type(a) == "string" and a or "") .. (type(b) == "string" and b or "")
end
stubMeta.__len = function() return 0 end
stubMeta.__lt = function() return false end
stubMeta.__le = function() return true end
stubMeta.__tostring = function() return "stub" end
setmetatable(Stub, stubMeta)
-- (A window the stand-in has no frame for isn't open: as the stub, every
-- window the camera code waits for - the Escape menu, the map, a quest
-- giver's - counted as shown, and no camera script ever started in the
-- Skyriding sim.)
rawset(Stub, "IsShown", function() return false end)
rawset(Stub, "IsVisible", function() return false end)
-- (Nor has it children: a count, as the game's. The stub's table answer broke
-- StatusBars.lua's loop over the XP bars' slots (782bda93), "'for' limit must
-- be a number" wherever no slot frame is stood in.)
rawset(Stub, "GetNumChildren", function() return 0 end)
-- (A frame pool's list ends: the stand-in's own never did, and every check that loads the dev copy's saved settings
-- hung while a theme that walks the party frames was on, 2026-12-26.)
rawset(Stub, "EnumerateActive", function() return function() end end)
M.Stub = Stub

-- Touch mode (Tools/addon-kit/touchmap.lua, off for every other tool): which
-- of the game's frames and globals the addon's own code reaches, and how.
-- M.StartTouches() before the files load; then each unknown global hands out
-- a recorder of its own instead of the shared stub. A recorder acts as the
-- stub does (indexing gives a recorder of the field, calling gives the stub,
-- IsShown false...), and each method call on it from the addon's code
-- (not Dev/, Tools/ or Libs/) is noted in M.touches:
--   M.touches[path][method][file][setting] = true
-- path: "ChatFrame1" or "ChatFrame1.Background"; method: "SetAlpha", or
-- "(hook) AddMessage" for hooksecurefunc; setting: M.touchSetting() (the
-- sweep's setting being changed then), "(load)" outside one. The stand-in's
-- own game frames (UIParent, WorldFrame, Minimap, GameTooltip) are noted too.
M.touches = {}
M.touchOn = false
M.touchSetting = nil
local MAX_DEPTH = 4
-- The profiler's timed wrappers (Modules.lua's ns.TimedFile, since 2a418e08):
-- a file's CreateFrame, hooksecurefunc and C_Timer go through Modules.lua, and
-- the handler a frame keeps or a hook runs is a wrapper made there, holding
-- the file's own function as its upvalue fn. M.Unwrap gives that function
-- (anything else as it is). debug.getinfo(fn) is given the function's own
-- source through it, so the checks that find a handler, hook or ticker by
-- its file (Hunter.lua's watcher, Music.lua's SetCVar hooks...) find it as
-- before; debug.getinfo(level) is untouched.
-- (The game's own kept: a second load of this file patches it once more, never twice over.)
local getinfo = rawget(debug, "getinfoRaw") or debug.getinfo
rawset(debug, "getinfoRaw", getinfo)
local function IsWrapper(fn)
	local info = getinfo(fn, "S")
	local source = info and info.source
	return type(source) == "string" and (source:find("^@Modules%.lua$") or source:find("[/\\]Modules%.lua$")) ~= nil
end
function M.Unwrap(fn)
	for _ = 1, 4 do
		if type(fn) ~= "function" or not IsWrapper(fn) then return fn end
		local inner
		for i = 1, 20 do
			local name, value = debug.getupvalue(fn, i)
			if not name then break end
			if name == "fn" and type(value) == "function" then inner = value break end
		end
		if not inner then return fn end
		fn = inner
	end
	return fn
end
-- A level's function one of those helpers (defined in Modules.lua's timing
-- block: from its "-- Every event, script, hook and ticker" comment to the
-- block's end) is left out of debug.getinfo(level)'s count, so a check's
-- CreateFrame stand-in asking debug.getinfo(2) who made a frame hears the
-- player file, as before 2a418e08.
local helperLines = {}
local function HelperRange(source)
	local range = helperLines[source]
	if range == nil then
		range = false
		local f = io.open((source:gsub("^@", "")), "r")
		if f then
			local n, from = 0, nil
			for line in f:lines() do
				n = n + 1
				if not from and line:find("^%-%- Every event, script, hook and ticker") then from = n end
				if from and n > from and line:find("^end%s*$") then range = { from, n } break end
			end
			f:close()
		end
		helperLines[source] = range
	end
	return range
end
local function IsHelperLevel(level) -- (level as the caller counts it)
	local info = getinfo(level + 1, "S")
	local source = info and info.source
	if type(source) ~= "string" or not (source:find("^@Modules%.lua$") or source:find("[/\\]Modules%.lua$")) then
		return false
	end
	local range = HelperRange(source)
	return range and info.linedefined >= range[1] and info.linedefined <= range[2] or false
end
-- (Results kept in a local, never a tail call: a level counts this function.)
rawset(debug, "getinfo", function(a, ...)
	local info
	if type(a) == "function" then
		info = getinfo(M.Unwrap(a), ...)
	elseif type(a) == "number" and a >= 1 then
		-- (Level 1 is the caller: real level 2 here. Helpers' levels skipped.)
		local real, left = 1, a
		while left > 0 do
			real = real + 1
			if not getinfo(real, "S") then real = nil break end
			if not IsHelperLevel(real) then left = left - 1 end
		end
		info = real and getinfo(real, ...)
	elseif type(a) == "number" then
		info = getinfo(a + 1, ...)
	else
		info = getinfo(a, ...)
	end
	return info
end)
-- (A level in Modules.lua's timed helpers is the file that called them: a
-- hook or frame made through ns.TimedFile is that file's touch. Its TimedHook
-- ends in `return hooksecurefunc(...)`, a tail call: Lua 5.1 shows the level
-- it left as "=(tail call)", passed over too, and the file is the next one up.
-- Without it every hook a file made through ns.TimedFile was nobody's: the
-- addon kit's touch points lost them all, 2026-12-03.)
local function SourceFile(level)
	local info, file
	for up = 1, 5 do
		info = debug.getinfo(level + up, "S")
		local source = info and info.source
		if source ~= "=(tail call)" then
			if type(source) ~= "string" or source:sub(1, 1) ~= "@" then return nil end
			file = source:sub(2):gsub("\\", "/"):gsub("^%./", "")
			if file ~= "Modules.lua" then break end
		end
	end
	if not file then return nil end
	if file:find("^Tools/") or file:find("^Dev/") or file:find("^Libs/") or file:find("/Libs/") then return nil end
	return file
end
local function Record(path, method, level)
	local file = SourceFile(level + 1)
	if not file then return end
	local setting = M.touchSetting and M.touchSetting() or nil
	setting = type(setting) == "string" and setting or "(load)"
	local byMethod = M.touches[path]
	if not byMethod then byMethod = {} M.touches[path] = byMethod end
	local byFile = byMethod[method]
	if not byFile then byFile = {} byMethod[method] = byFile end
	local settings = byFile[file]
	if not settings then settings = {} byFile[file] = settings end
	settings[setting] = true
end
M.Record = Record
local recorders, recorderPath = {}, setmetatable({}, { __mode = "k" })
M.recorderPath = recorderPath
local function Recorder(path, parent, key, depth)
	local recorder = recorders[path]
	if recorder then return recorder end
	local meta = {}
	for k, v in pairs(stubMeta) do meta[k] = v end
	meta.__index = function(_, field)
		if type(field) ~= "string" or depth >= MAX_DEPTH then return Stub end
		return Recorder(path .. "." .. field, path, field, depth + 1)
	end
	meta.__call = function(_, ...)
		-- (A method or a field called: noted on what it's called on. The
		-- global itself called, UnitName(), is an API call: not noted.)
		if parent then Record(parent, key, 2) end
		local real = key and rawget(Stub, key)
		if real then return real(...) end
		return Stub
	end
	meta.__tostring = function() return "stub" end
	recorder = setmetatable({}, meta)
	recorders[path] = recorder
	recorderPath[recorder] = path
	return recorder
end
function M.StartTouches()
	M.touchOn = true
	-- (After Install: its hooksecurefunc does nothing; this one notes the hook
	-- and still does nothing, so hooks never run offline, as before.)
	rawset(_G, "hooksecurefunc", function(a, b)
		if type(a) == "string" then
			Record(a, "(hook)", 2)
		elseif type(a) == "table" and type(b) == "string" then
			local path = recorderPath[a] or rawget(a, "_game") and rawget(a, "_name")
			if path then Record(path, "(hook) " .. b, 2) end
		end
	end)
end

-- Frames: methods named in Methods work; any other Capitalised one is a
-- stub; other fields are the frame's own (nil until set).
local frames = {}
M.frames = frames
local Methods = {}
M.Methods = Methods -- (Tools/style-lab/frames.lua puts real layout on these)
local frameMeta = {
	__index = function(self, key)
		if Methods[key] then
			if M.touchOn and rawget(self, "_game") then Record(rawget(self, "_name"), key, 2) end
			return Methods[key]
		end
		-- (a template's own regions, made by the code when missing)
		if key == "Text" then return nil end
		-- (Refresh is ours, put on each control by the page: no game frame we
		-- make has one. Answered with the stub, a control without one passed
		-- here and stopped the page in game: Range Vision's speaker, q6433,
		-- 2026-12-12.)
		if key == "Refresh" then return nil end
		-- (Keys a frame hasn't, for who loaded us to name: the replay bench's.)
		if M.absent and M.absent[key] then return nil end
		if type(key) == "string" and key:find("^%u") then return Stub end
		return nil
	end,
}
local function NewObject(kind, name, parent)
	local object = setmetatable({ _kind = kind, _name = name, _parent = parent, _scripts = {}, _events = {},
		_children = {}, _regions = {}, _shown = true }, frameMeta)
	if parent and type(parent) == "table" and rawget(parent, "_children") then
		table.insert(parent._children, object)
	end
	return object
end
M.NewObject = NewObject
function Methods:GetParent() return self._parent end
-- (Moved to the new parent's lists too, as in the game: pages that move
-- what they made onto a tab are walked from there.)
function Methods:SetParent(parent)
	local old = self._parent
	if old == parent then return end
	local wasRegion = false
	if type(old) == "table" then
		for _, list in ipairs({ rawget(old, "_children") or {}, rawget(old, "_regions") or {} }) do
			for i = #list, 1, -1 do
				if list[i] == self then
					table.remove(list, i)
					if list == rawget(old, "_regions") then wasRegion = true end
				end
			end
		end
	end
	self._parent = parent
	if type(parent) == "table" and rawget(parent, "_children") then
		table.insert(parent._children, self)
		if wasRegion then table.insert(parent._regions, self) end
	end
end
function Methods:GetName() return self._name end
function Methods:SetScript(script, fn) self._scripts[script] = fn end
function Methods:GetScript(script) return self._scripts[script] end
function Methods:HookScript(script, fn)
	local old = self._scripts[script]
	self._scripts[script] = function(...)
		if old then old(...) end
		return fn(...)
	end
end
function Methods:HasScript() return true end
function Methods:RegisterEvent(event) self._events[event] = true end
function Methods:RegisterUnitEvent(event) self._events[event] = true end
function Methods:UnregisterEvent(event) self._events[event] = nil end
function Methods:UnregisterAllEvents() self._events = {} end
function Methods:IsEventRegistered(event) return self._events[event] == true end
-- (A button's text is its label's, as in the game: once GetFontString has made
-- the label, the button's SetText writes it and its GetText reads it. Before,
-- the label stayed empty and the search, which reads a button's font strings,
-- found no Import or Export on the Profiles page: findrank, 2026-12-03.)
function Methods:SetText(text)
	self._text = text
	local label = self._fontString
	if label and label ~= self then label._text = text end
end
-- (A font string set to "" reads nil, as in the game: engine rule
-- all.fontstring.empty-text-nil. An edit box gives "".)
function Methods:GetText()
	local label = self._fontString
	if label and label ~= self then return label._text end
	if self._text == "" and self._kind == "FontString" then return nil end
	-- (An edit box never given a text reads "" in the game, not nil: Emote Vision's search, kitbatch2 emotefit, 2026-12-22.)
	if self._text == nil and self._kind == "EditBox" then return "" end
	return self._text
end
function Methods:SetFormattedText(fmt, ...) self._text = fmt:format(...) end
function Methods:CreateTexture() local r = NewObject("Texture", nil, self) table.insert(self._regions, r) return r end
function Methods:CreateFontString() local r = NewObject("FontString", nil, self) table.insert(self._regions, r) return r end
-- (A button's label, as the game's buttons have (UIPanelButtonTemplate's Text): made when first asked.
-- The catch-all stub answered before, and Emote Vision's math.ceil(GetStringWidth()) failed on its table:
-- the replay bench's error at EmoteVision.lua:1616, 2026-12-03. Other kinds keep the stub's answer.)
function Methods:GetFontString()
	if self._kind ~= "Button" and self._kind ~= "CheckButton" then return Stub end
	if not self._fontString then
		local label = self:CreateFontString()
		label._text = self._text
		self._fontString = label
	end
	return self._fontString
end
function Methods:SetFontString(fontString)
	if fontString and fontString._text == nil then fontString._text = self._text end
	self._fontString = fontString
end
function Methods:CreateMaskTexture() return self:CreateTexture() end
function Methods:CreateLine() return self:CreateTexture() end
function Methods:CreateAnimationGroup() return NewObject("AnimationGroup", nil, self) end
function Methods:CreateAnimation() return NewObject("Animation", nil, self) end
function Methods:GetChildren() return unpack(self._children) end
function Methods:GetRegions() return unpack(self._regions) end
function Methods:GetNumChildren() return #self._children end
function Methods:IsShown() return self._shown end
function Methods:IsVisible() return self._shown end
function Methods:Show() self._shown = true end
function Methods:Hide() self._shown = false end
function Methods:SetShown(shown) self._shown = shown and true or false end
function Methods:GetObjectType() return self._kind end
function Methods:IsObjectType(kind) return self._kind == kind end
function Methods:IsForbidden() return false end
function Methods:IsProtected() return false end
function Methods:GetAlpha() return 1 end
function Methods:GetEffectiveAlpha() return 1 end
function Methods:GetScale() return 1 end
function Methods:GetEffectiveScale() return 1 end
function Methods:GetWidth() return 100 end
function Methods:GetHeight() return 20 end
function Methods:GetSize() return 100, 20 end
function Methods:GetLeft() return 0 end
function Methods:GetRight() return 100 end
function Methods:GetTop() return 20 end
function Methods:GetBottom() return 0 end
function Methods:GetCenter() return 50, 10 end
-- (Nothing, as the game for a region it hasn't placed. The stub's table broke the parked minimap's hover
-- box (Frames.lua BoxAdd, "compare number with table", 5a76e9bb); numbers made platematch.lua try places.)
function Methods:GetRect() end
function Methods:GetNumPoints() return 0 end
function Methods:GetFrameLevel() return 1 end
function Methods:GetFrameStrata() return "MEDIUM" end
function Methods:GetID() return 0 end
-- (An AuraContainer's, a number always: Blizzard_CustomAuraContainer.lua's own starts from 0. The stub's
-- table before broke UI/FightBuffs.lua's count on the replay bench, 2026-12-13.)
function Methods:GetAuraGroupFrameCount() return 0 end
function Methods:GetChecked() return self._checked end
function Methods:SetChecked(on) self._checked = on end
function Methods:GetValue() return self._value or 0 end
function Methods:SetValue(value) self._value = value end
function Methods:GetMinMaxValues() return 0, 1 end
function Methods:GetStringWidth() return 50 end
-- (A button's label width, as the game's Button:GetTextWidth; the stub's
-- table before broke the Cinematic page's Reset addon sizing, 2026-12-10.)
function Methods:GetTextWidth() return 50 end
-- (The stub's table before: Style General's theme strip's name fitting compared it
-- to a number, StyleThemes.lua:1843, on Style > Pages' offline check 2026-12-06.)
function Methods:GetUnboundedStringWidth() return 50 end
function Methods:GetStringHeight() return 12 end
function Methods:GetLineHeight() return 12 end
function Methods:GetNumLines() return 1 end
function Methods:NumLines() return self:GetNumLines() end -- (a tooltip's: Effects.lua's NoteLines)
function Methods:IsMouseOver() return false end
function Methods:IsMouseEnabled() return false end
function Methods:GetAttribute() return nil end
function Methods:GetFont() return "font", 12, "" end
function Methods:GetTextColor() return 1, 1, 1, 1 end
function Methods:GetVertexColor() return 1, 1, 1, 1 end
function Methods:GetTexture() return nil end
function Methods:GetCursorPosition() return 0 end
function Methods:GetVerticalScroll() return 0 end
function Methods:GetVerticalScrollRange() return 0 end
function Methods:IsEnabled() return true end
function Methods:IsPlaying() return false end
function Methods:GetDuration() return 0 end
function Methods:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end

function M.CreateFrame(kind, name, parent, template)
	local frame = NewObject(kind or "Frame", name, parent)
	if type(template) == "string" and template:find("Check") then frame.Text = frame:CreateFontString() end
	frames[#frames + 1] = frame
	frame._idx = #frames -- (EnumerateFrames: creation order, as the game's list)
	if type(name) == "string" then _G[name] = frame end
	return frame
end

-- Sends an event to every frame registered for it.
function M.Fire(event, ...)
	for _, frame in ipairs(frames) do
		local handler = frame._events[event] and frame._scripts.OnEvent
		if handler then
			local ok, err = pcall(handler, frame, event, ...)
			if not ok then M.Warn(event .. ": " .. tostring(err)) end
		end
	end
end

M.warnings = {}
function M.Warn(text)
	M.warnings[#M.warnings + 1] = text
end

-- Puts the game's globals in place (unknown ones: the stub).
function M.Install(client)
	local env = {
		CreateFrame = M.CreateFrame,
		EnumerateFrames = function(prev)
			local nextFrame = frames[(prev and prev._idx or 0) + 1]
			return nextFrame
		end,
		UIParent = M.CreateFrame("Frame", "UIParent"),
		WorldFrame = M.CreateFrame("Frame", "WorldFrame"),
		-- (A real frame: the minimap button reads its scale and size as numbers.)
		Minimap = M.CreateFrame("Frame", "Minimap"),
		GameTooltip = M.CreateFrame("GameTooltip", "GameTooltip"),
		WOW_PROJECT_MAINLINE = 1,
		WOW_PROJECT_ID = client == "retail" and 1 or 2,
		GetTime = function() return 0 end,
		time = os.time, date = os.date,
		GetServerTime = os.time,
		debugprofilestop = function() return 0 end,
		GetLocale = function() return "enUS" end,
		GetCVar = function(name) return type(name) == "string" and (name:find("^nameplateShow") or name:find("^UnitName")) and "1" or "0" end, -- (the game ships its nameplate show and unit name options on; Respect Blizzard setting, on for everyone, holds a plate or name its option hides)
		geterrorhandler = function() return function() end end,
		seterrorhandler = function() end,
		GetCVarBool = function() return false end,
		SetCVar = function() end,
		-- (No key bound: nothing, as the game. The stub's table broke QoL/Reload.lua's concat.)
		GetBindingKey = function() end,
		InCombatLockdown = function() return false end,
		IsInInstance = function() return false, "none" end,
		IsInGroup = function() return false end,
		IsInRaid = function() return false end,
		UnitClass = function() return "Warrior", "WARRIOR", 1 end,
		UnitRace = function() return "Human", "Human", 1 end,
		UnitName = function() return "Player", nil end,
		-- (The zone's names: text, as the game gives. A stub here made Card
		-- Styles' preview split a stub into letters for ever, 16 GB and the
		-- user's PC frozen, 2026-12-03.)
		GetRealZoneText = function() return "Elwynn Forest" end,
		GetZoneText = function() return "Elwynn Forest" end,
		GetSubZoneText = function() return "Goldshire" end,
		GetMinimapZoneText = function() return "Goldshire" end,
		UnitLevel = function() return 60 end,
		UnitFactionGroup = function() return "Alliance", "Alliance" end,
		UnitGUID = function() return nil end,
		UnitExists = function() return false end,
		GetBuildInfo = function() return client == "retail" and "11.2.0" or "1.60.1", "0", "", client == "retail" and 110200 or 16001 end,
		GetRealmName = function() return "Realm" end,
		GetNumClasses = function() return 2 end,
		GetClassInfo = function(id)
			if id == 1 then return "Warrior", "WARRIOR", 1 end
			if id == 2 then return "Mage", "MAGE", 8 end
		end,
		GetAddOnMetadata = function() return nil end,
		IsAddOnLoaded = function() return false end,
		hooksecurefunc = function() end,
		issecretvalue = nil,
		tinsert = table.insert, tremove = table.remove, wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
		-- (As the game's, in C: each character of sep splits, limit pieces at
		-- most, and no garbage past the pieces. A table, a pattern and a
		-- joined copy a call before: PlateGuild.lua's NpcID splits a GUID for
		-- every plate, 0.2 KB a call the game never makes, 2026-12-03.)
		strsplit = M.Split,
		strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end,
		strjoin = function(sep, ...) return table.concat({ ... }, sep) end,
		strlower = string.lower, strupper = string.upper, strfind = string.find, strsub = string.sub,
		format = string.format, gsub = string.gsub, strlen = string.len, strmatch = string.match,
		floor = math.floor, ceil = math.ceil, abs = math.abs, max = math.max, min = math.min, sqrt = math.sqrt,
		random = math.random, fastrandom = math.random,
		C_Timer = { After = function() end, NewTicker = function() return Stub end, NewTimer = function() return Stub end },
		-- (The game's calendar with no events today, shaped as the game's:
		-- Holidays.lua compares GetNumDayEvents' count, and the catch-all stub's
		-- answer errored the sweep's Holiday moods line, 2026-12-10. Tests with
		-- holidays put their own in, Tools/offline/holidaymoods.lua.)
		C_Calendar = {
			OpenCalendar = function() end,
			GetMonthInfo = function() return { year = 2026, month = 12, numDays = 31, firstWeekday = 3 } end,
			GetNumDayEvents = function() return 0 end,
			GetDayEvent = function() return nil end,
		},
		C_DateAndTime = { GetCurrentCalendarTime = function()
			return { year = 2026, month = 12, monthDay = 15, weekday = 3, hour = 12, minute = 0 }
		end },
		C_AddOns = {
			IsAddOnLoaded = function() return false end,
			GetAddOnEnableState = function() return 0 end,
			GetAddOnInfo = function() return nil end,
			DoesAddOnExist = function() return false end,
			GetAddOnMetadata = function() return nil end,
		},
		StaticPopupDialogs = {},
		SlashCmdList = {},
		Settings = Stub,
		C_GamePad = client ~= "retail" and Stub or nil,
		-- (Keyboard and mouse, as the game without Forever's gamepad UI: 0,
		-- Enum.InputDeviceInterfaceType.Mkb. The catch-all stub's answer
		-- equaled the stub Enum's Gamepad, so every Forever check ran in the
		-- gamepad UI, and since 231e1733 the Shoulder Cam's centering went
		-- through a temp the stand-in doesn't keep: shoulderoffmatrix and
		-- suspendcamsmatrix failed 16 cells, 2026-12-10. A test of the gamepad
		-- UI puts its own in, Tools/offline/shoulderpad.lua.)
		C_InputInterfaceStyle = { GetCurrentStyle = function() return 0 end },
		MenuUtil = Stub,
		BackdropTemplateMixin = Stub,
		CinematicPersonalPower = nil,
	}
	for k, v in pairs(env) do _G[k] = v end
	-- (The game's own frames, for touch mode.)
	for _, name in ipairs({ "UIParent", "WorldFrame", "Minimap", "GameTooltip" }) do rawset(env[name], "_game", true) end
	-- (The tooltip's owner, as the game keeps it: SetOwner sets it, Hide clears
	-- it, IsOwned asks for one frame. The stub's IsOwned said yes for every
	-- frame, so "whose tooltip is it" checks passed for any frame, 2026-12-08.)
	local tip, TipHide = env.GameTooltip, env.GameTooltip.Hide
	rawset(tip, "SetOwner", function(self, owner) rawset(self, "_owner", owner) end)
	rawset(tip, "GetOwner", function(self) return rawget(self, "_owner") end)
	rawset(tip, "IsOwned", function(self, frame) return frame ~= nil and rawget(self, "_owner") == frame end)
	rawset(tip, "Hide", function(self, ...)
		rawset(self, "_owner", nil)
		return TipHide(self, ...)
	end)
	-- (the saved settings: none yet, a fresh install)
	local unset = { CinematicDB = true, CinematicCharDB = true }
	-- (The game's font objects, GameFontNormal: a file and size from GetFont,
	-- as the game gives. The stub gave no size, and a Refresh that sizes a
	-- preview's name by it errored: /cine find letterbox, 2026-11-23.)
	local fontObject = setmetatable({ GetFont = function() return "font", 12, "" end }, stubMeta)
	setmetatable(_G, { __index = function(_, key)
		if unset[key] then return nil end
		if type(key) == "string" and (key:find("^GameFont") or key:find("^SystemFont")) then return fontObject end
		-- (CamelCase: the API's functions and frames; ALL_CAPS constants: none.)
		if type(key) == "string" and key:find("^%u") and key:find("%l") then
			if M.touchOn then return Recorder(key, nil, nil, 1) end
			return Stub
		end
		return nil
	end })
end

return M
