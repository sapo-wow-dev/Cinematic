
-- Switch against reload: a change made while playing must leave everything as
-- a fresh login with the same settings would (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/switchreload.py               PASS or FAIL: both clients, the release check's share
--   python -I Tools/offline/switchreload.py --full        everything below but profiles (see there)
-- One part of it by hand (run by itself a long one dies at random, so switchreload.py runs it in pieces):
--   python -I Tools/offline/run.py Tools/offline/switchreload.lua <forever|retail> profiles [from [to]]
--   python -I Tools/offline/run.py Tools/offline/switchreload.lua <forever|retail> settings <profile> [from-to] [words]
--   python -I Tools/offline/run.py Tools/offline/switchreload.lua <forever|retail> values <profile> [from-to] [words]
--   python -I Tools/offline/run.py Tools/offline/switchreload.lua <forever|retail> plant|plantvalues <profile> [from-to] [words]
--   python -I Tools/offline/run.py Tools/offline/switchreload.lua <forever|retail> broken|brokenvalues <profile> [from-to] [words]
--   python -I Tools/offline/run.py Tools/offline/switchreload.lua <forever|retail> follows <page> [1/3]
-- follows: the one-page Style pages (page: raidPage, unitPage...): each choice must show on the game's frames, and
-- Undo put them back; one login, no reload. What nothing here follows is listed as STILL (no group, fight or tooltip
-- on the bench): the in-game run looks at those.
-- settings: the checkboxes. values: the sliders, dropdowns, number boxes and round picks, two
-- values each (a slider's and a box's lowest and highest; a list's Off, None or The game's, and
-- the last other one), moved as a player does. Their items read "slider:key=high".
-- <profile> can have a theme put on it, every Style page on: "Blank Slate+codex" (most Style
-- settings show nothing at the game's look; Blank Slate hides nothing, so what they dress shows). [words]: in the setting's id or its page's name;
-- several with a comma ("nameplate style,tint").
-- On the replay bench (Tools/sim/bench.lua: the game's frames from the last
-- calibration, alpha, points, colors and game settings kept). Each case:
--   1. log in on the starting settings, play a few seconds, make the change as
--      a player does (a profile picked, a setting's control clicked), play on;
--   2. look at everything: in the open, walking (CineMode), in a fight, after it;
--   3. log out, and log in again with what was saved (CinematicDB, the
--      character's, the game's settings), play the same, look the same way;
--   4. every difference is printed: the game's frames (by path), the game's
--      settings, Cinematic's own frames in view, and errors on one side only.
-- The same steps with no change made first (the control): what differs there
-- is the login itself or the bench, and is left out of every case.
-- settings and values: a difference, or a change that errors, is a FIND and fails, unless KNOWN below
-- lists it (the change AND what differs). New one: read the code, then fix the bug, or list it with why.
-- profiles has no list: its differences are leads only.
-- "plant": a known break put in (settings written with nothing refreshed), which must
-- be found, or a clean run means nothing. (One that needs no refresh shows nothing, rightly.)
-- "broken": the same break, judged as settings and values are: its run must FAIL.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client, mode, argA, argB, argC = arg[1] or "forever", arg[2] or "profiles", arg[3], arg[4], arg[5]
if mode == "follows" then argA, argB, argC = "Blank Slate+codex", arg[4], arg[3] or "raidPage" end
local FPS = 20
local BATCH = 30 -- settings clicked at once (settings mode)
-- (SETTLE after the login, CHANGED after the change: a switch keeps the UI up a while before it fades.)
local SETTLE, CHANGED, WALK, FIGHT, AFTER = 6, 40, 10, 4, 45 -- seconds played before each look
local realDofile = dofile
local Bench = realDofile("Tools/sim/bench.lua")
local TMP = (os.getenv("TEMP") or os.getenv("TMPDIR") or "."):gsub("\\", "/")
local RUN = tostring(os.time()) .. tostring(math.floor((os.clock() * 1000) % 100000)) .. tostring({}):gsub("%W", "")

-- Every setter's last values kept on the frame (_set[name] = text), from before
-- Cinematic loads: the bench keeps only some.
local function Text(v)
	local kind = type(v)
	if v == Bench.SECRET then return "secret" end
	if kind == "number" then return ("%.3g"):format(v) end
	if kind == "table" then
		return rawget(v, "_gamePath") or rawget(v, "_name") or rawget(v, "_simMade") and "frame:" .. rawget(v, "_simMade")
			or "table"
	end
	if kind == "function" then return "function" end
	return tostring(v)
end
-- (Not a look: what runs, data, or a setter whose value moves by itself.)
local SKIP = { SetScript = true, SetParent = true, SetValue = true, SetMinMaxValues = true, SetCooldown = true,
	SetAttribute = true, SetID = true, SetPropagateKeyboardInput = true, SetPoint = true, SetAllPoints = true,
	SetShown = true, SetAlpha = true, SetHitRectInsets = true, SetOwner = true, SetFormattedText = true,
	SetChecked = true, SetUserPlaced = true, SetPassThroughButtons = true, SetFrameRef = true }
dofile = function(path)
	if path ~= "Tools/offline/load.lua" then return realDofile(path) end
	local load = realDofile(path)
	return function(who, toc, onInstall)
		return load(who, toc, function(wow, ns)
			onInstall(wow, ns)
			-- (The one-page Style pages' rows, Style/RowKit.lua: each made with its page's own reading and writing (api),
			-- kept on the row. Without it all eleven pages were left out here from 2026-12-25, and nothing said so.)
			local meta = getmetatable(ns) or {}
			local set = meta.__newindex
			meta.__newindex = function(t, key, value)
				if key == "RowKit" and type(value) == "table" then
					setmetatable(value, { __newindex = function(K, name, fn)
						if name == "Rows" then
							local rows = fn
							fn = function(api)
								local make = rows(api)
								return function(...)
									local box = make(...)
									for _, frame in ipairs(box.rows or {}) do rawset(frame, "_srApi", api) end
									return box
								end
							end
						end
						rawset(K, name, fn)
					end })
				end
				if type(set) == "function" then set(t, key, value) else rawset(t, key, value) end
			end
			setmetatable(ns, meta)
			local M = wow.Methods
			-- (A game bar's fill: a file to start with, read back as last set. With none, Cinematic had
			-- nothing to put back and every look switched off read as left on, 2026-12-12.)
			local getFill = M.GetStatusBarTexture
			local function Fill(f)
				local fill = rawget(f, "_barTexture")
				if not fill then
					fill = M.CreateTexture(f)
					rawset(f, "_barTexture", fill)
					rawset(fill, "_srMade", nil) -- (the game's, not art of ours)
					if rawget(f, "_gamePath") then rawset(fill, "_texture", "the game's fill") end
				end
				return fill
			end
			-- (A slider of ours moved: kept in its range, and its script told, as the game does.)
			local setValue = M.SetValue
			M.SetValue = function(f, value, ...)
				if rawget(f, "_kind") ~= "Slider" or type(value) ~= "number" then return setValue(f, value, ...) end
				local range = rawget(f, "_range")
				if range then value = math.max(range[1], math.min(range[2], value)) end
				if rawget(f, "_slid") == value then return end
				rawset(f, "_slid", value)
				local told = f:GetScript("OnValueChanged")
				if told then told(f, value, true) end
			end
			local getValue = M.GetValue
			M.GetValue = function(f, ...)
				if rawget(f, "_kind") == "Slider" then return rawget(f, "_slid") or 0 end
				return getValue(f, ...)
			end
			M.GetStatusBarTexture = function(f)
				if rawget(f, "_kind") == "StatusBar" and rawget(f, "_gamePath") then return Fill(f) end
				return getFill(f)
			end
			M.SetStatusBarTexture = function(f, file)
				local fill = Fill(f)
				if type(file) ~= "table" then rawset(fill, "_texture", file) rawset(fill, "_atlas", nil) end
			end
			-- (No list of addons: the stand-in's stub for their number stopped the Profiler page's pass.)
			if type(rawget(_G, "C_AddOns")) == "table" then rawset(_G.C_AddOns, "GetNumAddOns", function() return 0 end) end
			-- (And its stand-in for a game part the recording lacks, the rested XP fill say.)
			rawset(wow.Stub, "GetParent", function() return rawget(_G, "UIParent") end)
			-- (A game region the recording gives no parent: one all the same, as every region has.)
			local getParent = M.GetParent
			M.GetParent = function(f)
				local parent = getParent(f)
				if parent == nil and rawget(f, "_gamePath") and f ~= rawget(_G, "UIParent") then return rawget(_G, "UIParent") end
				return parent
			end
			-- (A game text's shadow, read back as last set. With none Cinematic put back a number of its own, and there was
			-- nothing to compare it with. No text of the game's has this one: a fixed number put back still shows.)
			for name, first in pairs({ ShadowColor = { 0, 0, 0, 0.9 }, ShadowOffset = { 2, -2 } }) do
				local key, get, set = "_sr" .. name, M["Get" .. name], M["Set" .. name]
				M["Get" .. name] = function(f, ...)
					if not rawget(f, key) and not rawget(f, "_gamePath") then return get and get(f, ...) end
					return unpack(rawget(f, key) or first)
				end
				M["Set" .. name] = function(f, ...)
					rawset(f, key, { ... })
					if set then return set(f, ...) end
				end
			end
			-- (And its font object: every text of the game's has one, and without it Cinematic leaves a name as it is.)
			local fontObject, getObject, setObject = nil, M.GetFontObject, M.SetFontObject
			M.GetFontObject = function(f, ...)
				local on = rawget(f, "_srFontObject")
				if type(on) == "table" then return on end
				if not rawget(f, "_gamePath") then return getObject and getObject(f, ...) end
				if not fontObject then
					fontObject = wow.CreateFrame("Frame"):CreateFontString()
					rawset(fontObject, "GetFont", M.GetFont) -- (as every text here reads)
				end
				return fontObject
			end
			M.SetFontObject = function(f, object, ...)
				rawset(f, "_srFontObject", object)
				if setObject then return setObject(f, object, ...) end
			end
			-- (A text is no bar: with a bar's method, as every stand-in has, a name's own font was never kept. These are the
			-- game's, made already; the later ones below.)
			local function TextsAreNoBars(f, depth)
				if depth > 60 then return end
				for _, region in ipairs(rawget(f, "_regions") or {}) do
					if rawget(region, "_kind") == "FontString" then rawset(region, "GetStatusBarTexture", false) end
				end
				for _, child in ipairs(rawget(f, "_children") or {}) do TextsAreNoBars(child, depth + 1) end
			end
			TextsAreNoBars(_G.UIParent, 0)
			-- (No other addon's shared fonts: the catch-all stub's list of them held no names.)
			rawset(_G, "LibStub", function() end)
			-- (A game setting as a number, as the game answers: a table here, the nameplates' Balanced failed on it at the
			-- login, and their layout stayed off.)
			local registry = rawget(_G, "CVarCallbackRegistry") or wow.Stub
			rawset(_G, "CVarCallbackRegistry", setmetatable({ GetCVarNumberOrDefault = function(_, name)
				return type(name) == "string" and tonumber((GetCVar(name))) or 0
			end }, { __index = function(_, key) return registry[key] end }))
			-- (Each takes the other's place.)
			local INSTEAD = { SetFont = "SetFontObject", SetFontObject = "SetFont", SetTexture = "SetAtlas", SetAtlas = "SetTexture",
				SetStatusBarTexture = "SetStatusBarAtlas", SetStatusBarAtlas = "SetStatusBarTexture" }
			local function Keep(name, was)
				local get = M["Get" .. name:sub(4)]
				return function(f, ...)
					local set = rawget(f, "_set")
					if not set then
						set = {}
						rawset(f, "_set", set)
						rawset(f, "_start", {})
					end
					-- (What it read before its first change: put back to that, it's as if never set.)
					local start = rawget(f, "_start")
					if start[name] == nil then
						start[name] = false
						if name == "SetStatusBarTexture" then
							start[name] = "the game's fill"
						elseif get and rawget(f, "_gamePath") then
							local read = { pcall(get, f) }
							if read[1] then
								local parts = {}
								for i = 2, #read do parts[#parts + 1] = Text(read[i]) end
								start[name] = table.concat(parts, ",")
							end
						end
					end
					if INSTEAD[name] then set[INSTEAD[name]] = nil end
					local parts = {}
					for i = 1, select("#", ...) do parts[i] = Text((select(i, ...))) end
					set[name] = table.concat(parts, ",")
					if was then return was(f, ...) end
				end
			end
			for name, fn in pairs(M) do
				if type(fn) == "function" and name:find("^Set%u") and not SKIP[name] then M[name] = Keep(name, fn) end
			end
			-- (Where each texture and text is made: the style pages draw on the game's own frames.)
			for _, name in ipairs({ "CreateTexture", "CreateFontString", "CreateMaskTexture" }) do
				local was = rawget(M, name)
				if was then
					M[name] = function(f, ...)
						local made = was(f, ...)
						if name == "CreateFontString" and type(made) == "table" then rawset(made, "GetStatusBarTexture", false) end
						local info
						for level = 2, 8 do
							info = debug.getinfo(level, "Sl")
							if not info or (info.currentline > 0 and not info.source:find("Tools/")) then break end
						end
						if type(made) == "table" and info then
							rawset(made, "_srMade", info.short_src:gsub("\\", "/") .. ":" .. info.currentline)
							if name == "CreateMaskTexture" then rawset(made, "_srCuts", {}) end
						end
						return made
					end
				end
			end
			-- (What each mask cuts: one on nothing is no look. A shape taken off leaves its mask object.)
			for name, on in pairs({ AddMaskTexture = true, RemoveMaskTexture = false }) do
				local was = rawget(M, name)
				M[name] = function(f, mask, ...)
					local cuts = type(mask) == "table" and rawget(mask, "_srCuts")
					if cuts then cuts[f] = on or nil end
					if was then return was(f, mask, ...) end
				end
			end
			-- (The ones the stand-in has no method for: kept, answering as its stub did.)
			for _, name in ipairs({ "SetScale", "SetSize", "SetWidth", "SetHeight", "SetFont", "SetTextColor",
				"SetDesaturated", "SetTexCoord", "SetFrameStrata", "SetFrameLevel", "SetShadowOffset", "SetShadowColor",
				"SetBlendMode", "SetColorTexture", "SetClampedToScreen", "SetMouseClickEnabled", "SetDrawLayer",
				"SetMaskTexture" }) do
				if not rawget(M, name) then M[name] = Keep(name, nil) end
			end
		end)
	end
end

-- (A stand-in's stub or a frame in the settings, or a table holding itself: not saved, and said.)
local unsaved = {}
local function Serialize(value, out, indent)
	local kind = type(value)
	if kind == "table" and (tostring(value) == "stub" or rawget(value, "_scripts") or #indent > 14) then
		local at = table.concat(out, "", math.max(1, #out - 6)):gsub("%s+", " ")
		if not unsaved[at] then
			unsaved[at] = true
			print("NOTE not saved, a frame or stub in the settings: " .. at:sub(-120))
		end
		out[#out + 1] = "nil"
	elseif kind == "table" then
		out[#out + 1] = "{\n"
		for k, v in pairs(value) do
			local tv = type(v)
			if (type(k) == "string" or type(k) == "number" or type(k) == "boolean")
				and (tv == "table" or tv == "string" or tv == "number" or tv == "boolean") and getmetatable(v) ~= getmetatable(Bench.SECRET) then
				out[#out + 1] = indent .. "[" .. (type(k) == "string" and ("%q"):format(k) or tostring(k)) .. "] = "
				Serialize(v, out, indent .. " ")
				out[#out + 1] = ",\n"
			end
		end
		out[#out + 1] = indent .. "}"
	elseif kind == "string" then out[#out + 1] = ("%q"):format(value)
	elseif kind == "number" then out[#out + 1] = value == math.huge and "math.huge" or value == -math.huge and "-math.huge"
		or value ~= value and "0" or ("%.17g"):format(value)
	else out[#out + 1] = tostring(value) end
end
local function Write(path, name, value)
	assert(name ~= "CinematicDB" or type(value) == "table" and tostring(value) ~= "stub" and next(value),
		"no settings to save: every case would start from a fresh install")
	local out = { name .. " = " }
	Serialize(value or {}, out, "")
	local f = assert(io.open(path, "w"))
	f:write((table.concat(out):gsub("math%.huge", "1e308")))
	f:close()
end

-- Known false alarms ------------------------------------------------------------------
-- Each read in the code first. change: the items (patterns, whole); differs: what may differ with
-- them (patterns, whole; { what, what it read after the change }); reloaded: what the fresh login must read, "-" = never set there (any other
-- answer is a new find). client: that one only. A listed change is tried in a batch apart, so its
-- alarm hides nothing of the others'. switchreload.py says which ones stopped showing: take those out.
local KNOWN = {
	{ change = { "dropdown:Links/%?#%d+=find" }, reloaded = "-",
		differs = { "art UI/FrameLinks%.lua:%d+ | in view", "ours UI/FrameLinks%.lua:%d+ | in view",
			"art Options%.lua:%d+ | in view", "art Skin%.lua:%d+ | in view", "ours Skin%.lua:%d+ | in view" },
		why = "the pick opens the Find a frame box, which isn't open after a login" },
	{ change = { "slider:Tint_Style/Strength=low" },
		differs = { "error: .*Atmosphere/Tint%.lua:%d+: table index is nil" },
		why = "the slider stays hidden until a time of day is picked: no player can move it then" },
	{ change = { "tiles:Look_Unit_Frame_Style_Unit_frames:_Default/ufShape=game",
			"tiles:Look_Unit_Frame_Style_Unit_frames:_Default/ufShape=none", "ufStyle", "handleFrames", "styleGeneral",
			"showInUnits", "slide:unitPage/portrait/ufPortraitSize=.*" }, reloaded = "-",
		differs = { "game UIParent, .*Portrait | points", "game UIParent, .*Text | points",
			"game UIParent, .*TextString | points" },
		why = "portraits and bar numbers put back where they were, places the recording doesn't hold" },
	{ change = { "buttons:Look_Your_Cast_Bar_Cast_bars:_You/These_bars=own",
			"buttons:Look_Your_Cast_Bar_Cast_bars:_You/plateCastOutline=game",
			"buttons:Look_Your_Cast_Bar_Cast_bars:_You/plateCastShadow=game", "unitCastStyle", "ufStyle",
			"handleFrames", "styleGeneral", "showInUnits" }, reloaded = "-",
		differs = { "game UIParent, .*CastingBarFrame%.Text | SetShadowColor",
			"game UIParent, .*CastingBarFrame%.Text | SetShadowOffset",
			"game UIParent, .*%.spellbar%.Text | SetShadowColor", "game UIParent, .*%.spellbar%.Text | SetShadowOffset" },
		why = "the cast bar text's shadow put back, where the recording has none: this check CAN'T TELL whether"
			.. " what's put back is the game's own" },
	{ change = { "buttons:tooltipBarColor=game", "col:tooltipPage/bar/tooltipBarColor=game", "tooltipStyle", "handleFrames", "styleGeneral", "mouseover" }, reloaded = "-",
		differs = { "game UIParent, GameTooltip%.StatusBar | SetStatusBarColor" },
		why = "the game colors a tooltip's bar itself at each value" },
	{ change = { "dropdown:Themes/%?#%d+=game", "tiles:Look_Cast_Style_Cast_bars:_Default/plateCastFill=game",
			"handlePlateStyle", "plateCastStyle", "handleFrames", "styleGeneral", "handlePlates" }, reloaded = "-",
		differs = { "game nameplate%d plate:UnitFrame%.CastBarsContainer%.castBar | SetStatusBarColor",
			"game nameplate%d plate:UnitFrame%.CastBarsContainer%.castBar | SetStatusBarTexture",
			"game UIParent, .*CastingBarFrame | SetStatusBarColor", "game UIParent, .*CastingBarFrame | SetStatusBarTexture" },
		why = "the game sets a cast bar's fill and color itself at each cast" },
	{ change = { "row:plate:Friends" }, reloaded = "1",
		differs = { "setting savedCVars%.nameplateShowFriendlyPlayers" },
		why = "Cinematic's note of your own value, the same as the one in use: the game setting itself is the same" },
	{ change = { "row:plate:GroupMembers", "row:plate:FriendlyMinions" }, reloaded = "-",
		differs = { "cvar nameplate[Ss]how[Ff]riendly[Pp]layers", "setting cvarsBefore%.nameplateShowFriendlyPlayers",
			"setting cvarsOursChars%.nameplateShowFriendlyPlayers%..*" },
		why = "a nameplate row unticked leaves the game setting it had switched on, and the next login puts yours back:"
			.. " meant, says Effects.lua (PLATE_KIND_CVARS, RowsStillWant)" },
	{ change = { "profilerPage", "profilerReadout" }, reloaded = "-",
		differs = { "art ProfilerPage%.lua:%d+ | in view", "ours ProfilerPage%.lua:%d+ | in view" },
		why = "the CPU readout shows after a login with the game's first figure, which the bench never gives" },
	{ change = { "handleGamepad" }, client = "forever", reloaded = "true", -- (on a plate already up)
		differs = { "game nameplate%d plate:UnitFrame%.SoftTargetFrame | SetIgnoreParentAlpha" },
		why = "the interact prompt kept as its plate fades: set as the plate is next faded, when it first matters" },
	{ change = { "musicInCinematic", "visualEffects" }, reloaded = "-",
		differs = { "setting musicVolume" },
		why = "Cinematic's note of your music volume: with the page off the next login forgets it (ns.RestoreMusicVolume)" },
	{ change = { "seg:combatTextPage/shown/XP_and_other_floating_text=none" }, reloaded = "true",
		differs = { "setting worldTextLive" },
		why = "a note of the font the game took at its start, written at a first login only: the page says restart till then" },
	{ change = { "row:bubble:Say" }, reloaded = "0",
		differs = { "game bubble%.inside | alpha" },
		why = "a kind's bubbles are hidden as a line comes: the one here came before the change, and again after the login" },
	{ change = { "storyZoneCard" },
		differs = { { "art Visions/TimeOfDay%.lua:%d+ | in view", "-" }, { "ours Visions/TimeOfDay%.lua:%d+ | in view", "-" } },
		why = "the time of day's title under the game's zone name, which only a login shows" },
}
-- (Switches over so much that nothing else shows beside them: each tried by itself.)
local ALONE = { handlePlates = true, handleFrames = true, styleGeneral = true, mouseover = true, showInUnits = true,
	["row:plate:Friends"] = true }
local knownSeen = {}
local function Any(patterns, text)
	for _, pattern in ipairs(patterns) do if text:find("^" .. pattern .. "$") then return true end end
	return false
end
local function Listed(id, n)
	local entry = KNOWN[n]
	return (not entry.client or entry.client == client) and Any(entry.change, id)
end
-- (Is what differs one of the list's, for a change that was made? d: what each look read, none for an error.)
local function Fits(entry, key, d)
	for _, each in ipairs(entry.differs) do
		local what, switched = each, nil
		if type(each) == "table" then what, switched = each[1], each[2] end
		if Any({ what }, key) then
			for _, value in pairs(d or {}) do
				if entry.reloaded and value[2] ~= entry.reloaded or switched and not Any({ switched }, value[1]) then
					return false
				end
			end
			return true
		end
	end
	return false
end
local function IsKnown(list, key, d)
	for n, entry in ipairs(KNOWN) do
		local fits = Fits(entry, key, d)
		if fits then
			for _, id in ipairs(list) do
				if Listed(id, n) then
					if not knownSeen[n] then
						knownSeen[n] = true
						print(("KNOWN %d seen"):format(n))
					end
					return true
				end
			end
		end
	end
	return false
end

-- Playing -------------------------------------------------------------------------
local frameMap = Bench.FrameMap(nil, client)
assert(frameMap, "no frame map: Tools/sim/blizzard/" .. client .. ".lua")
-- (The map was taken with Cinematic fading the UI: its alphas are ours, not the game's. A login starts with
-- every frame drawn; left as they were, a faded frame nobody brings back read as a bug on the fresh side.)
-- (A color the recording couldn't read: white, as a bar never colored. With none, Cinematic had none to put back.)
for _, info in pairs(frameMap) do
	info.alpha = "1"
	if info.color and info.color:find("?", 1, true) then info.color = nil end
end
local function Play(bench, seconds)
	for _ = 1, math.floor(seconds * FPS) do bench:Step(1 / FPS) end
end
-- (An enemy's and a friendly player's nameplate, built as the game's were in a recording, and a speech
-- bubble: with none on screen the Nameplate, Name and Bubble Style pages showed nothing, 2026-12-12.)
local plateMap = (realDofile("Tools/sim/scenarios/" .. (client == "retail" and "calibrate-here-1203-0629-retail"
	or client == "forever" and "calibrate-city-forever" or "none") .. ".lua") or {}).plateMap
assert(plateMap, "no nameplate parts in the recording")
for _, info in pairs(plateMap) do info.alpha = "1" end
-- (Recorded asleep, hidden: never woken, every nameplate look was out of view here, 2026-12-13.)
plateMap.UnitFrame.shown = "true"
collectgarbage("collect")
-- (Our preview's copy of a plate empties the game's aura pool, which the recording's parts don't have.)
local buildPlate = Bench.BuildPlate
function Bench:BuildPlate(plate, ...)
	local built = buildPlate(self, plate, ...)
	for _, f in ipairs({ plate, rawget(plate, "UnitFrame") }) do
		local auras = rawget(f, "AurasFrame")
		if type(auras) == "table" and not rawget(auras, "auraItemFramePool") then
			rawset(auras, "auraItemFramePool", { ReleaseAll = function() end })
		end
	end
	return built
end
local function OnScreen(bench)
	local units = bench.state.units
	units.nameplate1 = { exists = true, guid = "Creature-0-0-0-0-99-1", name = "Plate Mob", reaction = 2, hp = 80 }
	units.nameplate2 = { exists = true, guid = "Player-1-00000098", name = "Plate Friend", reaction = 5, hp = 90, isplayer = true }
	bench:PlateAdded("nameplate1")
	bench:PlateAdded("nameplate2")
	-- (The quest tracker's header, its words and gold not in the recording: without words nothing's put back on it.)
	for path, f in pairs(bench.gameFrames or {}) do
		if path:find("ObjectiveTrackerFrame%.Header%.Text$") then
			f:SetText("Objectives")
			f:SetTextColor(1, 0.82, 0)
			f:SetVertexColor(1, 0.82, 0)
		end
		-- (Your bars' numbers, their places not in the recording: the game's own, Blizzard_UnitFrame/Mainline/PlayerFrame.xml.)
		local side = path:find("PlayerFrame%.") and (path:find("%.LeftText$") and "LEFT" or path:find("%.RightText$") and "RIGHT"
			or (path:find("%.HealthBarText$") or path:find("%.ManaBarText$")) and "CENTER")
		if side and not (rawget(f, "_simPoints") or {})[1] then
			local bar = bench.gameFrames[(path:gsub("%.[^.]+$", ""))]
			bar = path:find("%.HealthBarsContainer%.") and bar and rawget(bar, "HealthBar") or bar
			if bar then f:SetPoint(side, bar, side, side == "LEFT" and 2 or side == "RIGHT" and -2 or 0, 0) end
		end
	end
	local make = bench.wow.CreateFrame or CreateFrame
	local bubble = make("Frame", nil, WorldFrame)
	local inside = make("Frame", nil, bubble)
	local words = inside:CreateFontString()
	words:SetText("Hello there")
	inside.String = words
	rawset(bubble, "_gamePath", "bubble")
	rawset(inside, "_gamePath", "bubble.inside")
	rawset(words, "_gamePath", "bubble.words")
	bench.bubbleParts = { bubble, inside, words }
	rawset(bubble, "GetChildren", function() return inside end)
	rawset(_G, "C_ChatBubbles", { GetAllChatBubbles = function() return { bubble } end })
	bench:Fire("CHAT_MSG_SAY", "Hello there", "Plate Friend", "", "", "Plate Friend", "", 0, 0, "", 0, 1, "Player-1-00000098")
end
local function Login(state)
	local opts = { client = client, fps = FPS, frameMap = frameMap, plateMap = plateMap,
		-- (The game's personal resource display on: off, Cinematic leaves its frame as it is.)
		cvars = state and state.cvars or { nameplateShowSelf = "1" },
		saved = state and state.account, savedChar = state and state.char }
	local bench = Bench.New(opts)
	bench.seenErrors = {}
	bench:Fire("PLAYER_ENTERING_WORLD", true, false)
	bench:Fire("LOADING_SCREEN_DISABLED")
	OnScreen(bench)
	return bench
end
local made = 0
-- Logs out: the game saves both files and its settings, as Cinematic left them.
local function Logout(bench)
	bench:Fire("PLAYER_LOGOUT")
	made = made + 1
	local state = { account = ("%s/cine-sr-%s-%d.lua"):format(TMP, RUN, made),
		char = ("%s/cine-sr-%s-%dc.lua"):format(TMP, RUN, made), cvars = {} }
	Write(state.account, "CinematicDB", rawget(_G, "CinematicDB"))
	Write(state.char, "CinematicCharDB", rawget(_G, "CinematicCharDB"))
	for k, v in pairs(bench.cvars) do state.cvars[k] = v end
	return state
end
local function Forget(state)
	if state then os.remove(state.account) os.remove(state.char) end
end

-- Looking -------------------------------------------------------------------------
-- A setter never called reads as the one it starts from.
local UNSET = { SetScale = { ["1"] = true }, SetIgnoreParentAlpha = { ["false"] = true, ["nil"] = true },
	SetDesaturated = { ["false"] = true, ["nil"] = true, ["0"] = true }, SetVertexColor = { ["1,1,1"] = true, ["1,1,1,1"] = true },
	SetTexCoord = { ["0,1,0,1"] = true }, SetColorTexture = { ["0,0,0,0"] = true },
	SetTexture = { ["nil"] = true }, SetMaskTexture = { ["ui-hud-minimap-frame-generic-mask"] = true }, -- (the game's own mask)
	SetText = { [""] = true, ["nil"] = true } }
local function AsStarted(f, name, value)
	if UNSET[name] and UNSET[name][value] then return true end
	-- (A getter the bench has no answer for, put back as it was read: its stand-in.)
	if value:find("^table") and (name == "SetFontObject" or name:find("^SetShadow") or name == "SetDrawLayer") then return true end
	local start = rawget(f, "_start") and rawget(f, "_start")[name]
	if not start or start == "" then return false end
	local function Plain(text) return (text:gsub(",nil", ""):gsub(",$", "")) end
	local a, b = Plain(start), Plain(value)
	return a == b or a == b .. ",1" or b == a .. ",1"
end
-- (The dirt on a plate is a patch picked at random each login, ScatterGrit in Style/UnitStyle.lua.)
local function Random(set, name)
	return name == "SetTexCoord" and type(set.SetTexture) == "string" and set.SetTexture:find("Shapes\\Grit", 1, true)
end
local function InView(f)
	local n = 0
	while type(f) == "table" and rawget(f, "_children") and n < 60 do
		if rawget(f, "_shown") == false then return false end
		local a = rawget(f, "_alpha")
		if type(a) == "number" and a < 0.01 then return false end
		f, n = rawget(f, "_parent"), n + 1
	end
	return true
end
local function Points(f)
	local list, out = rawget(f, "_simPoints"), {}
	for i, p in ipairs(list or {}) do
		out[i] = ("%s>%s.%s %s,%s"):format(Text(p[1]), p[2] and Text(p[2]) or "?", Text(p[3]), Text(p[4]), Text(p[5]))
	end
	table.sort(out)
	return table.concat(out, "; ")
end
local function Look(bench)
	local look = {}
	local function Put(key, value) look[key] = value end
	local game = {}
	for path, f in pairs(bench.gameFrames or {}) do game[path] = f end
	for unit, plate in pairs(bench.plates) do
		for _, f in ipairs(rawget(plate, "_simParts") or {}) do
			game[unit .. " " .. tostring(rawget(f, "_gamePath") or "plate")] = f
		end
	end
	for _, f in ipairs(bench.bubbleParts) do game[rawget(f, "_gamePath")] = f end
	for path, f in pairs(game) do
		local at = "game " .. path .. " | "
		Put(at .. "shown", tostring(rawget(f, "_shown") ~= false))
		Put(at .. "alpha", Text(rawget(f, "_alpha") or 1))
		local points = Points(f)
		if points ~= "" then Put(at .. "points", points) end
		for name, value in pairs(rawget(f, "_set") or {}) do
			-- (A shadow right behind its text isn't seen, whatever its color.)
			local unseen = name == "SetShadowColor" and rawget(f, "_set").SetShadowOffset == "0,0"
			if not unseen and not AsStarted(f, name, value) then Put(at .. name, value) end
		end
	end
	for name, value in pairs(bench.cvars) do
		local default = bench.data.CVarDefault(name)
		if value ~= (default or "0") then Put("cvar " .. name, value) end
	end
	-- Cinematic's own, in view: how many of them by where they're made (the order they're made in differs).
	local own = {}
	for _, f in ipairs(bench.wow.frames) do
		local at = rawget(f, "_simMade")
		if at and not at:find("^Dev/") and not at:find("^Tools/") and not rawget(f, "_gamePath") and InView(f) then
			local regions = 0
			for _, r in ipairs(rawget(f, "_regions") or {}) do if InView(r) then regions = regions + 1 end end
			if regions > 0 or (rawget(f, "_kind") or "Frame") ~= "Frame" then own[at] = (own[at] or 0) + 1 end
		end
	end
	for at, n in pairs(own) do Put("ours " .. at .. " | in view", tostring(n)) end
	-- (Its textures and texts in view, the same way, with what was set on them.)
	local function Cuts(mask)
		local cuts = rawget(mask, "_srCuts")
		for f in pairs(cuts or {}) do if InView(f) then return true end end
		return not cuts
	end
	local art, many = {}, {}
	local function Art(f)
		if not InView(f) then return end
		for _, region in ipairs(rawget(f, "_regions") or {}) do
			local at = rawget(region, "_srMade")
			if at and not at:find("Dev/") and InView(region) and Cuts(region) then
				local parts = { "a" .. Text(rawget(region, "_alpha") or 1) }
				local set = rawget(region, "_set") or {}
				for name, value in pairs(set) do
					if not (UNSET[name] and UNSET[name][value]) and not Random(set, name) then parts[#parts + 1] = name .. " " .. value end
				end
				table.sort(parts)
				art[at], many[at] = art[at] or {}, (many[at] or 0) + 1
				art[at][table.concat(parts, " ")] = true
			end
		end
	end
	for _, f in pairs(game) do Art(f) end
	for _, f in ipairs(bench.wow.frames) do if not rawget(f, "_gamePath") then Art(f) end end
	for at, kinds in pairs(art) do
		local list = {}
		for kind in pairs(kinds) do list[#list + 1] = kind end
		table.sort(list)
		Put("art " .. at .. " | in view", many[at] .. "x " .. table.concat(list, " / "))
	end
	Put("cinemode", tostring(bench.ns.lastCinematic))
	Put("cinemode off why", tostring(bench.ns.cineOffWhy))
	-- The settings in use: one a login changes by itself isn't what you had.
	local function Settings(at, t, depth)
		for k, v in pairs(t) do
			local key = at .. tostring(k)
			if not (depth == 0 and (k == "profiles" or k == "log" or k == "profiler" or k == "npcTitles")) then -- (kept data)
				if type(v) == "table" and depth < 3 then Settings(key .. ".", v, depth + 1) else Put("setting " .. key, Text(v)) end
			end
		end
	end
	if bench.ns.db then Settings("", bench.ns.db, 0) end
	-- (None of its own reads as its default, which the next login writes in: the same. Name Style's
	-- opacity put back on 100% read as a setting lost, 2026-12-12.)
	for k, v in pairs(bench.ns.db and bench.ns.DEFAULTS or {}) do
		if bench.ns.db[k] == nil and type(v) ~= "table" then Put("setting " .. tostring(k), Text(v)) end
	end
	for text in pairs(bench.count.errors) do Put("error " .. text, "yes") end
	for text in pairs(bench.count.stops) do Put("stopped " .. text, "yes") end
	return look
end
local function LookAround(bench)
	local looks, S = {}, bench.state
	looks.open = Look(bench)
	-- (Walking: CineMode comes on, what fades is gone. Standing only, no fade setting showed.)
	S.player.speed = 7
	bench:Fire("PLAYER_STARTED_MOVING")
	Play(bench, WALK)
	looks.walk = Look(bench)
	S.player.speed = 0
	bench:Fire("PLAYER_STOPPED_MOVING")
	Play(bench, 3)
	S.units.target = { exists = true, guid = "Creature-0-0-0-0-99-1", name = "Plate Mob", reaction = 2, hp = 60, combat = true }
	bench:Fire("PLAYER_TARGET_CHANGED")
	S.player.combat = true
	bench:Fire("PLAYER_REGEN_DISABLED")
	Play(bench, FIGHT)
	looks.fight = Look(bench)
	S.player.combat = false
	S.units.target = nil
	bench:Fire("PLAYER_REGEN_ENABLED")
	bench:Fire("PLAYER_TARGET_CHANGED")
	Play(bench, AFTER)
	looks.after = Look(bench)
	return looks
end

-- (A slow fade caught partway, a frame sooner or later: 0.40 against 0.42, 2026-12-12.)
local FADE = 0.03
-- (The same but for a number's last digit: the letterbox's 0.616 high against 0.615, 2026-12-13.)
local ROUNDED = 0.0015
local function Rounded(a, b)
	local NUMBER = "%-?%d+%.?%d*"
	if a:gsub(NUMBER, "#") ~= b:gsub(NUMBER, "#") then return false end
	local next_ = b:gmatch(NUMBER)
	for x in a:gmatch(NUMBER) do
		if math.abs(tonumber(x) - tonumber(next_())) > ROUNDED then return false end
	end
	return true
end
local function Same(key, a, b)
	if a == b then return true end
	if key:find("^art ") and a and b then return Rounded(a, b) end
	if not key:find("^game .* | alpha$") then return false end
	local x, y = tonumber(a), tonumber(b)
	return x and y and x > 0 and y > 0 and math.abs(x - y) <= FADE or false
end

-- One case: state -> change -> looks; saved -> fresh -> looks.
local WHEN = { "open", "walk", "fight", "after" }
local function Case(state, change)
	local bench = Login(state)
	Play(bench, SETTLE)
	local ok, note = true, nil
	if change then ok, note = pcall(change, bench) end
	Play(bench, CHANGED)
	local live = LookAround(bench)
	local saved = Logout(bench)
	bench = nil -- luacheck: ignore 311
	collectgarbage("collect")
	local again = Login(saved)
	Play(again, SETTLE + CHANGED)
	local fresh = LookAround(again)
	Forget(saved)
	again = nil -- luacheck: ignore 311
	collectgarbage("collect")
	local diffs = {}
	for _, when in ipairs(WHEN) do
		local keys = {}
		for k in pairs(live[when]) do keys[k] = true end
		for k in pairs(fresh[when]) do keys[k] = true end
		for k in pairs(keys) do
			local a, b = live[when][k], fresh[when][k]
			if not Same(k, a, b) then
				diffs[k] = diffs[k] or {}
				diffs[k][when] = { tostring(a or "-"), tostring(b or "-") }
			end
		end
	end
	return diffs, ok, note
end

-- The first look each difference shows in, its values, and which looks have it.
local function Print(label, diffs, control, most)
	-- (Frames with no name, a bar's icons, as one line: "ViewerX.* (29)".)
	local keys, hidden, grouped, many = {}, 0, {}, {}
	for k, d in pairs(diffs) do
		if control and control[k] then
			hidden = hidden + 1
		else
			local short = k:gsub("%.%x%x%x%x%x%x%x%x+", ".*")
			many[short] = (many[short] or 0) + 1
			if not grouped[short] then keys[#keys + 1] = short end
			grouped[short] = d
		end
	end
	diffs = grouped
	table.sort(keys)
	print(("CASE %s: %d differ (%d more as with no change)"):format(label, #keys, hidden))
	for i, k in ipairs(keys) do
		if i > (most or 400) then print(("  ... %d more"):format(#keys - i + 1)) break end
		local whens, value = {}, nil
		for _, when in ipairs(WHEN) do
			if diffs[k][when] then
				whens[#whens + 1] = when
				value = value or diffs[k][when]
			end
		end
		-- (Long ones that start the same: from just before they part.)
		local one, two, part = value[1], value[2], 1
		while part <= #one and one:byte(part) == two:byte(part) do part = part + 1 end
		if part > 100 then one, two = "..." .. one:sub(part - 40), "..." .. two:sub(part - 40) end
		print(("DIFF %s | %s%s | switched %s | reloaded %s | %s"):format(label, k,
			many[k] > 1 and (" (%d of them)"):format(many[k]) or "", one:sub(1, 120), two:sub(1, 120),
			table.concat(whens, " ")))
	end
	io.stdout:flush()
	return #keys
end

local LOOKS = { "ufStyle", "rfStyle", "prdStyle", "abStyle", "cdmStyle", "tooltipStyle",
	"minimapStyle", "chatStyle", "combatTextStyle", "handlePlateStyle", "plateCastStyle", "plateNameStyle", "selfTextStyle",
	"irStyle", "tintStyle", "unitCastStyle", "questTalkStyled", "questItemStyle", "rollStyle", "emoteStyle",
	"visionsStyle", "rangeHintStyle" }
-- A player on a profile: a fresh install, the profile picked, logged out.
local function Base(from)
	local profile, theme = from:match("^(.-)%+(.+)$")
	profile = profile or from
	local bench = Login(nil)
	Play(bench, 2)
	assert(bench.ns.SetProfile(profile), "no profile " .. tostring(profile))
	if theme then
		local ns = bench.ns
		assert(ns.StyleThemeByKey(theme), "no theme " .. theme)
		for _, switch in ipairs(ns.STYLE_GAME_OFF) do ns.db[switch] = true end
		-- (A look is off with the features it's under: every one of those on.)
		for _, look in ipairs(LOOKS) do
			if ns.DEFAULTS[look] ~= nil then
				ns.db[look] = true
				local feature = ns.LOOK_FEATURE[look]
				for _, key in ipairs(type(feature) == "table" and feature or { feature }) do ns.db[key] = true end
			end
		end
		assert(ns.ApplyStyleTheme(theme), "the theme wasn't put on")
		ns.BumpSettings()
	end
	Play(bench, SETTLE)
	local names = {}
	for _, p in ipairs(bench.ns.BUILTIN_PROFILES) do names[#names + 1] = p.name end
	local state = Logout(bench)
	-- (What was saved, read back: the login on it must be on this profile, its settings there.)
	local was = 0
	for _ in pairs(bench.ns.db) do was = was + 1 end
	local again = Login(state)
	local now = 0
	for _ in pairs(again.ns.db) do now = now + 1 end
	if theme then
		local on, off = {}, {}
		-- (In effect, not only ticked: a look is off with the feature it's under.)
		for _, switch in ipairs(LOOKS) do
			if again.ns.DEFAULTS[switch] ~= nil then
				local list = again.ns.StyleOn(switch) and on or off
				list[#list + 1] = switch
			end
		end
		assert(again.ns.db.styleTheme == theme, "the theme wasn't kept over the login")
		print(("THEME %s: on %s; off %s"):format(theme, table.concat(on, " "), table.concat(off, " ")))
	end
	assert(now >= was * 0.9, ("the settings weren't kept over a login: %d of %d"):format(now, was))
	print(("BASE %s: %d settings saved, %d after the login"):format(from, was, now))
	return state, names
end

if mode == "profiles" then
	local first, names = Base("Cinema")
	Forget(first)
	local found = 0
	for _, from in ipairs(names) do
		if not argA or from:lower() == argA:lower() then
			local state = Base(from)
			local control = Case(state, nil)
			Print(from .. " (no change)", control, nil, 40)
			for _, to in ipairs(names) do
				if to ~= from and (not argB or to:lower() == argB:lower()) then
					local diffs, ok, note = Case(state, function(bench)
						assert(bench.ns.SetProfile(to), "not switched")
					end)
					if not ok then print("FAIL " .. from .. " > " .. to .. ": " .. tostring(note)) end
					found = found + Print(from .. " > " .. to, diffs, control)
				end
			end
			Forget(state)
		end
	end
	print(("done: %d differences"):format(found))
elseif mode == "settings" or mode == "values" or mode == "follows" or mode == "plant" or mode == "plantvalues"
	or mode == "broken" or mode == "brokenvalues" then
	-- The settings' controls, as the sweep finds them (Dev/Sweep.lua Collect); each
	-- changed as a click would, a batch at a time: argB "1-60" does those only.
	local profile = argA or "Cinema"
	local values = mode == "values" or mode == "follows" or mode == "plantvalues" or mode == "brokenvalues"
	local broken = mode == "broken" or mode == "brokenvalues"
	local function Fire(f, script, ...)
		local fn = f:GetScript(script)
		if fn then fn(f, ...) end
	end
	local function Show(v)
		if type(v) == "table" then return "table" end
		return tostring(v)
	end
	-- (Of the values there are, the two to try: one that reads as off or the
	-- game's own, where a look lets go, and the last other one.)
	local OFF = { game = true, none = true, off = true, never = true, ["false"] = true, ["0"] = true, [""] = true }
	local function Two(list, now)
		local off, last
		for _, v in ipairs(list) do
			if v ~= now then
				if off == nil and OFF[Show(v):lower()] then off = v end
				last = v
			end
		end
		if off == last then
			last = nil
			for _, v in ipairs(list) do if v ~= now and v ~= off then last = v end end
		end
		return { off, last }
	end
	-- A control's kind: how it's read, the values to try ({ name, value }), and how one is picked.
	local KINDS = {
		check = { read = function(c) return c.frame:GetChecked() and true or false end },
		slider = {
			read = function(c) return c.frame:GetValue() end,
			tries = function(c)
				local low, high = c.frame:GetMinMaxValues()
				return { { "low", low }, { "high", high } }
			end,
			set = function(c, value) c.frame:SetValue(value) end,
		},
		box = {
			read = function(c) return c.frame:GetText() end,
			tries = function() return { { "low", -1 }, { "high", 1 } } end,
			set = function(c, delta)
				for _ = 1, 60 do -- (the wheel, till it stops at its end)
					local was = c.frame:GetText()
					Fire(c.frame, "OnMouseWheel", delta)
					if c.frame:GetText() == was then break end
				end
			end,
		},
		dropdown = {
			read = function(c) return c.frame.sweepGet() end,
			tries = function(c)
				local list, all = c.frame.sweepChoices, {}
				if type(list) == "function" then list = list() end
				for _, each in ipairs(list or {}) do if each.value ~= nil then all[#all + 1] = each.value end end
				local two = Two(all, c.frame.sweepGet())
				local out = {}
				for n = 1, 2 do if two[n] ~= nil then out[#out + 1] = { Show(two[n]), two[n] } end end
				return out
			end,
			set = function(c, value) c.frame.sweepPick(value) end,
		},
		radio = {
			read = function(c)
				for _, f in ipairs(c.frames) do f:Refresh() if f:GetChecked() then return f.sweepValue end end
			end,
			tries = function(c)
				local all = {}
				for _, f in ipairs(c.frames) do all[#all + 1] = f.sweepValue end
				local two = Two(all, c.kind.read(c))
				local out = {}
				for n = 1, 2 do if two[n] ~= nil then out[#out + 1] = { Show(two[n]), two[n] } end end
				return out
			end,
			set = function(c, value)
				for _, f in ipairs(c.frames) do
					if f.sweepValue == value then f:SetChecked(true) Fire(f, "OnClick", "LeftButton") return end
				end
			end,
		},
	}
	-- (The Style pages' own rows (tiles, buttons, sliders, ticks, colors): no handle on them for
	-- a test, so each is given one as its row is made: _sr = how it's read, its choices, a pick
	-- as its click does. Without it the Border picks weren't on the list at all, 2026-12-12.)
	KINDS.styled = {
		read = function(c) return c.frame._sr.get() end,
		tries = function(c)
			local sr = c.frame._sr
			if sr.tries then return sr.tries(sr.get()) end
			local list, all = sr.list, {}
			if type(list) == "function" then list = list() end
			for _, each in ipairs(list or {}) do
				if each.value ~= nil and not (each.enabled and not each.enabled()) then all[#all + 1] = each.value end
			end
			local two, out = Two(all, sr.get()), {}
			for n = 1, 2 do if two[n] ~= nil then out[#out + 1] = { Show(two[n]), two[n] } end end
			return out
		end,
		set = function(c, value) c.frame._sr.pick(value) end,
	}
	local function Handles(ns)
		if ns.srStyleRows then return end
		ns.srStyleRows = ns.StyleRows
		ns.StyleRows = function(kit, content, stack, changed, ...)
			local rows = ns.srStyleRows(kit, content, stack, changed, ...)
			local function Give(f, kind, key, label, sr)
				if type(f) ~= "table" then return f end
				local own = type(key) == "string" and rows.K(key)
				sr.kind, sr.label = kind, tostring(label)
				sr.key = type(own) == "string" and own or nil
				sr.part = type(key) == "string" and key or nil -- (a row's field of its own: told by its page)
				sr.get = sr.get or function() return rows.Get(key) end
				sr.pick = sr.pick or function(value)
					rows.Put(key, value)
					changed(value)
					kit.Refresh()
				end
				rawset(f, "_sr", sr)
				return f
			end
			local tiles, segments, slide, toggle = rows.Tiles, rows.Segments, rows.Slide, rows.Toggle
			rows.Tiles = function(label, key, list, ...)
				return Give(tiles(label, key, list, ...), "tiles", key, label, { list = list })
			end
			rows.Segments = function(label, key, list, ...)
				local all = {}
				for i, info in ipairs(list) do all[i] = { value = info[1] } end
				return Give(segments(label, key, list, ...), "buttons", key, label, { list = all })
			end
			rows.Slide = function(key, label, low, high, step, fmt, scale, ...)
				local by = scale or 1
				return Give(slide(key, label, low, high, step, fmt, scale, ...), "slide", key, label,
					{ tries = function() return { { "low", low / by }, { "high", high / by } } end })
			end
			rows.Toggle = function(key, label, ...)
				return Give(toggle(key, label, ...), "tick", key, label,
					{ tries = function(now) return { { now and "off" or "on", not now } } end })
			end
			local function Color(key, keys)
				return { get = function() return Show(rows.Get(keys[1])) .. Show(rows.Get(keys[2])) .. Show(rows.Get(keys[3])) end,
					tries = function() return { { "pink", { 1, 0.2, 0.6 } } } end,
					pick = function(c)
						for i = 1, 3 do rows.Put(keys[i], c[i]) end
						if key then rows.Put(key, "custom") end
						changed()
						kit.Refresh()
					end }
			end
			local swatch, chips = rows.Swatch, rows.Chips
			rows.Swatch = function(after, key, keys, ...)
				return Give(swatch(after, key, keys, ...), "color", keys[1], keys[1], Color(key, keys))
			end
			rows.Chips = function(label, keys, ...)
				return Give(chips(label, keys, ...), "color", keys[1], label, Color(nil, keys))
			end
			return rows
		end
	end
	-- The one-page Style pages: every view opened by its buttons' clicks, each row given a handle as above. (A page
	-- with the same rows for each of several frames, Target's, Raid's: All's, and the first one's own.)
	local ONE_PAGES = { "actionPage", "unitPage", "castPage", "raidPage", "personalPage", "tooltipPage", "minimapPage", "namePage",
		"platePage", "combatTextPage", "selfTextMenu", "chatPage" }
	local function PageRows(ns, P, name, give)
		local function At()
			local view = P.View and P.View() or P.view
			if type(view) ~= "table" then return tostring(view), nil end
			local own = view.r ~= "all" and view.r or nil
			return tostring(view.t) .. (view.part and "." .. tostring(view.part) or "") .. (own and ":" .. tostring(own) or ""), own
		end
		local function Home()
			if P.Home then P.Home() else P.Go("home") end
			if P.scope then P.scope = "all" P.Draw() end
		end
		local function Doors()
			local list = {}
			local function Walk(f, depth)
				if depth > 20 or rawget(f, "_shown") == false then return end
				if rawget(f, "_srApi") then
					if f:GetObjectType() == "Button" and f:GetScript("OnClick") then list[#list + 1] = f end
					return
				end
				-- (K.Line's: a name, a summary and an arrow. Not a theme's or a tile's button: those change settings.)
				if f:GetObjectType() == "Button" and rawget(f, "SetSummary") and f:GetScript("OnClick") then list[#list + 1] = f end
				for _, child in ipairs({ f:GetChildren() }) do Walk(child, depth + 1) end
			end
			Walk(P.under, 0)
			return list
		end
		local first
		Home()
		local met, list, i = { [(At())] = true }, { {} }, 1
		while list[i] do
			local path = list[i]
			i = i + 1
			local function Follow()
				Home()
				for _, f in ipairs(path) do f:GetScript("OnClick")(f, "LeftButton") end
			end
			Follow()
			local at = At()
			local function Walk(f, depth)
				if depth > 20 or rawget(f, "_shown") == false then return end
				local api = rawget(f, "_srApi")
				if api then return give(f, api, name .. "/" .. at) end
				for _, child in ipairs({ f:GetChildren() }) do Walk(child, depth + 1) end
			end
			Walk(P.under, 0)
			for _, f in ipairs(Doors()) do
				local open = ns.OpenOptions
				ns.OpenOptions = function() end -- (a line to another page)
				local ok = pcall(f:GetScript("OnClick"), f, "LeftButton")
				ns.OpenOptions = open
				local new, own = At()
				if ok and own then first = first or own end
				if ok and not met[new] and (not own or own == first) then
					met[new] = true
					local on = {}
					for n, each in ipairs(path) do on[n] = each end
					on[#on + 1] = f
					list[#list + 1] = on
				end
				Follow()
			end
		end
		Home()
	end
	local function OneRow(f, api)
		local row = rawget(f, "row")
		local kind = row.t
		local sr = { kind = kind, label = tostring(row.l), get = function() return Show(api.Now(row)) end }
		if kind == "slide" then
			sr.tries = function() return { { "low", row.min }, { "high", row.max } } end
			sr.pick = function(value) api.Pick(row, value) end
		elseif kind == "sw" then
			sr.tries = function() if api.Now(row) == row.yes then return { { "off", row.no } } end return { { "on", row.yes } } end
			sr.pick = function(value) api.Pick(row, value) end
		elseif kind == "col" then
			sr.get = function()
				local c = api.Now(row)
				return type(c) == "table" and ("%.2f %.2f %.2f"):format(c[1] or 0, c[2] or 0, c[3] or 0) or Show(c)
			end
			sr.tries = function()
				local out = row.only and {} or { { "pink", { 1, 0.2, 0.6 } } }
				local now = api.Now(row)
				for _, lead in ipairs(row.lead or {}) do if lead ~= now then out[#out + 1] = { Show(lead), lead } break end end
				return out
			end
			sr.pick = function(value) api.Pick(row, value) end
		elseif row.options then
			local function All()
				local all = {}
				for _, option in ipairs(row.options()) do
					local value = option.value
					if value == nil then value = option[1] end
					if value ~= nil and not option.title then all[#all + 1] = value end
				end
				return all
			end
			sr.tries = function()
				local two, out = Two(All(), api.Now(row)), {}
				for n = 1, 2 do if two[n] ~= nil then out[#out + 1] = { Show(two[n]), two[n] } end end
				return out
			end
			sr.pick = function(value) api.Pick(row, value, Show(value)) end
		else
			return nil
		end
		return sr
	end
	local function KindOf(f)
		if values and rawget(f, "_sr") then return "styled" end
		if type(f.Refresh) ~= "function" or not f.GetObjectType then return nil end
		local what = f:GetObjectType()
		if not values then
			return what == "CheckButton" and f:GetScript("OnClick") and f.sweepValue == nil and "check" or nil
		end
		if f.sweepPick then return "dropdown" end
		if what == "CheckButton" then return f.sweepValue ~= nil and f:GetScript("OnClick") and "radio" or nil end
		if what == "Slider" then return f:GetScript("OnValueChanged") and "slider" or nil end
		if what == "EditBox" and f:GetScript("OnMouseWheel") then return "box" end
	end
	local unnamed
	local function Controls(ns)
		Handles(ns)
		ns.MakeLazyPages("switch against reload")
		if ns.MapTabContainers then ns.MapTabContainers() end
		if ns.RefreshOptions then ns.RefreshOptions() end
		local list, seen, had = {}, {}, {}
		unnamed = 0
		local pages = {}
		for _, page in ipairs(ns.SettingsPages()) do pages[#pages + 1] = { page.canvas, tostring(page.name or "Cinematic") } end
		-- (A row's Look box is made as its button's first clicked: the first one a page, its other
		-- rows' are the same code. Shut again after.)
		if values then
			for n = 1, #pages do
				local made
				local function Open(f, depth)
					if made or depth > 40 then return end
					if rawget(f, "opensLook") and f:GetScript("OnClick") then
						local had_ = #(ns.LOOK_PANELS or {})
						f:GetScript("OnClick")(f, "LeftButton")
						made = #(ns.LOOK_PANELS or {}) > had_
						for i = had_ + 1, #(ns.LOOK_PANELS or {}) do
							ns.LOOK_PANELS[i].title = pages[n][2] .. " " .. tostring(ns.LOOK_PANELS[i].title)
						end
						f:GetScript("OnClick")(f, "LeftButton")
					end
					for _, child in ipairs({ f:GetChildren() }) do Open(child, depth + 1) end
				end
				Open(pages[n][1], 0)
			end
		end
		-- (The boxes a Look button opens are no page's children.)
		for _, look in ipairs(values and ns.LOOK_PANELS or {}) do pages[#pages + 1] = { look.pop, "Look " .. tostring(look.title) } end
		for _, page in ipairs(pages) do
			local name = page[2]
			local function Walk(f, depth)
				if depth > 40 or seen[f] then return end
				seen[f] = true
				local kind = KindOf(f)
				if kind then
					local sr = kind == "styled" and rawget(f, "_sr")
					local id
					if sr then id = sr.key else id = ns.SettingIdOf(f) end
					-- (One with no id of its own: its page and label, told apart by their order.)
					if not id and values then
						unnamed = unnamed + 1
						id = (name .. "/" .. tostring(sr and (sr.part or sr.label) or f.searchLabel or "?")):gsub("[%s,=]+", "_")
						local n = 1
						while had[(sr and sr.kind or kind) .. ":" .. id .. (n > 1 and "#" .. n or "")] do n = n + 1 end
						if n > 1 then id = id .. "#" .. n end
					end
					if id and values then id = (sr and sr.kind or kind) .. ":" .. id end
					if id and not had[id] then
						had[id] = { id = id, frame = f, kind = KINDS[kind], page = name, frames = { f } }
						list[#list + 1] = had[id]
					elseif id and kind == "radio" then
						had[id].frames[#had[id].frames + 1] = f
					end
				end
				for _, child in ipairs({ f:GetChildren() }) do Walk(child, depth + 1) end
			end
			Walk(page[1], 0)
		end
		for _, name in ipairs(values and ONE_PAGES or {}) do
			local P = ns[name]
			if P and P.under and (not argC or argC:lower():find("style", 1, true) or argC:find(name, 1, true)) then
				-- (Drawn with no window: only its stage's picture is left out, which nobody looks at here.)
				rawset(P.under, "IsVisible", function() return true end)
				PageRows(ns, P, name, function(f, api, at)
					if rawget(f, "_sr") then return end
					local sr = OneRow(f, api)
					if not sr or (api.Has and not api.Has(f.row)) then return end
					rawset(f, "_sr", sr)
					local id = (sr.kind .. ":" .. at .. "/" .. (type(f.row.k) == "string" and f.row.k or sr.label)):gsub("[%s,=]+", "_")
					local whole, n = id, 1
					while had[whole] do n = n + 1 whole = id .. "#" .. n end
					had[whole] = { id = whole, frame = f, kind = KINDS.styled, page = name .. " style page", frames = { f } }
					list[#list + 1] = had[whole]
				end)
			end
		end
		table.sort(list, function(x, y) return x.id < y.id end)
		return list
	end
	local function Again(f) if type(rawget(f, "Refresh")) == "function" then f:Refresh() end end
	-- (The items a control makes: a checkbox itself, the others one a value.)
	local function Items(c)
		if c.kind == KINDS.check then return { { c.id } } end
		Again(c.frame)
		local out = {}
		for _, try in ipairs(c.kind.tries(c)) do out[#out + 1] = { c.id .. "=" .. try[1], try[2] } end
		return out
	end
	-- The change itself, as a player makes it. Says what went wrong, and whether it took.
	local function Change(bench, c, item)
		local popup = bench.ns.ShowPopup
		Again(c.frame)
		local was = c.kind.read(c)
		local good, err
		if c.kind == KINDS.check then
			c.frame:SetChecked(not was)
			good, err = pcall(c.frame:GetScript("OnClick"), c.frame, "LeftButton")
		else
			good, err = pcall(c.kind.set, c, item[2])
		end
		bench.ns.ShowPopup = popup
		Again(c.frame)
		return good, err, c.kind.read(c) ~= was
	end
	local state = Base(profile)
	local probe = Login(state)
	Play(probe, 1)
	local ids, pages = {}, {}
	local function Wanted(c)
		if not argC then return true end
		local text = (c.id .. " " .. c.page):lower()
		for word in argC:lower():gmatch("[^,]+") do if text:find(word, 1, true) then return true end end
		return false
	end
	-- (Every control's first value, then the seconds: never both in one batch. Then the changes with a known
	-- false alarm the same way, and those by themselves.)
	local parts, counts, has = { {}, {}, {}, {}, {} }, {}, {}
	for _, c in ipairs(Controls(probe.ns)) do
		if Wanted(c) then
			for n, item in ipairs(Items(c)) do
				local part = n == 1 and 1 or 2
				for k in ipairs(KNOWN) do if Listed(item[1], k) then part, has[k] = n == 1 and 3 or 4, true end end
				if ALONE[item[1]] then part = 5 end
				table.insert(parts[part], { item[1], c.page })
			end
			local kind = values and c.id:match("^%a+") or "checkbox"
			counts[kind] = (counts[kind] or 0) + 1
		end
	end
	local cuts = {}
	for n, part in ipairs(parts) do
		for _, each in ipairs(part) do ids[#ids + 1], pages[#pages + 1] = each[1], each[2] end
		cuts[n] = #ids
	end
	for kind, n in pairs(counts) do print(("  %s: %d"):format(kind, n)) end
	if values then print(("  (%d with no setting id, named by page and label)"):format(unnamed)) end
	if argB == "list" then
		for n, id in ipairs(ids) do print(("%d\t%s\t%s"):format(n, id, pages[n])) end
		Forget(state)
		return
	end
	probe = nil -- luacheck: ignore 311
	collectgarbage("collect")
	local from, to = (argB or ""):match("^(%d+)%-(%d+)$")
	from, to = tonumber(from) or 1, math.min(tonumber(to) or #ids, #ids)
	print(("%d changes to try; doing %d to %d"):format(#ids, from, to))
	for n, entry in ipairs(KNOWN) do
		if not entry.client or entry.client == client then
			print(("KNOWN %d %s | %s"):format(n, has[n] and "here" or "not here", table.concat(entry.change, " ")))
		end
	end
	local control = mode ~= "follows" and Case(state, function(bench) Controls(bench.ns) end) or {}
	if mode ~= "follows" then Print(profile .. " (pages opened, nothing changed)", control, nil, 40) end
	-- What a change writes in the settings, for the planted breaks ({ key = { value } }).
	local function Writes(id)
		local function Copy(v)
			if type(v) ~= "table" then return v end
			local out = {}
			for k, x in pairs(v) do out[k] = Copy(x) end
			return out
		end
		local function Alike(a, b)
			if type(a) ~= "table" or type(b) ~= "table" then return a == b end
			for k, v in pairs(a) do if not Alike(v, b[k]) then return false end end
			for k in pairs(b) do if a[k] == nil then return false end end
			return true
		end
		local bench, set = Login(state), {}
		Play(bench, 1)
		local list, before = Controls(bench.ns), {}
		for k, v in pairs(bench.ns.db) do if k ~= "profiles" and k ~= "log" then before[k] = Copy(v) end end
		for _, c in ipairs(list) do
			for _, item in ipairs(Items(c)) do
				if item[1] == id then Change(bench, c, item) end
			end
		end
		for k, v in pairs(bench.ns.db) do
			if k ~= "profiles" and k ~= "log" and not Alike(before[k], v) then set[k] = { Copy(v) } end
		end
		for k in pairs(before) do if bench.ns.db[k] == nil then set[k] = {} end end
		return set
	end
	-- (The planted break: each setting written as its click would, with nothing
	-- refreshed, the mistake this looks for. Found, or the check sees nothing.)
	if mode == "plant" or mode == "plantvalues" then
		local tried, caught = 0, 0
		for n = from, to do
			local set = Writes(ids[n])
			local diffs = Case(state, function(b)
				Controls(b.ns)
				for k, v in pairs(set) do b.ns.db[k] = v[1] end
			end)
			for k in pairs(diffs) do if control[k] or k:find("^setting ") then diffs[k] = nil end end
			tried = tried + 1
			if next(diffs) then caught = caught + 1 end
			Print("planted " .. ids[n], diffs, nil, 3)
		end
		print(("done: %d of %d settings written with no refresh were found"):format(caught, tried))
		Forget(state)
		return
	end
	-- Does the real thing follow? (mode follows: the one-page Style pages' choices alone, one login.) Each choice made:
	-- something of the game's, or drawn by Cinematic on it, must look otherwise; then Undo, and it must look as before.
	-- A choice that shows nothing here isn't always a bug: the bench has no tooltip up, no fight and no numbers flying.
	-- Those are listed (STILL), not counted: /cine debug stylepages looks at them in the game.
	if mode == "follows" then
		local bench = Login(state)
		Play(bench, SETTLE)
		local controls = Controls(bench.ns)
		Play(bench, 2)
		local function Seen()
			local look = Look(bench)
			for k in pairs(look) do if not (k:find("^game ") or k:find("^art ") or k:find("^ours ") or k:find("^cvar ")) then look[k] = nil end end
			return look
		end
		local function Apart(a, b, but)
			local list = {}
			-- (A text's shadow said black in words where nothing was said: black either way.)
			local function Black(k) return k:find("SetShadowColor$") and (a[k] == nil or a[k] == "0,0,0,1") and (b[k] == nil or b[k] == "0,0,0,1") end
			-- (-0 is 0. The game's font's own shadow, said where nothing was. A cast bar's width, its border's, height: measured off the stand-in, 100 by 20 whatever it was set to, so never back.)
			local function Lab(k)
				if a[k] and b[k] and a[k]:gsub("%-0%f[^%d.]", "0") == b[k]:gsub("%-0%f[^%d.]", "0") then return true end
				return (k:find("[Cc]astBar | Set[WH]") or k:find("CastingBarFrame%.Background | Set[WH]")
					or k:find("CastingBarFrame%.Border | SetWidth") or (a[k] == nil and b[k] == "1,-1" and k:find("SetShadowOffset$"))) ~= nil
			end
			for k in pairs(a) do if not Same(k, a[k], b[k]) and not (but and but[k]) and not Black(k) and not Lab(k) then list[#list + 1] = k end end
			for k in pairs(b) do if a[k] == nil and not (but and but[k]) and not Black(k) and not Lab(k) then list[#list + 1] = k end end
			table.sort(list)
			return list
		end
		-- (What moves by itself: looked at twice with nothing changed.)
		local moves, still = {}, Seen()
		for _ = 1, 2 do
			Play(bench, 1)
			local now = Seen()
			for _, k in ipairs(Apart(still, now)) do moves[k] = true end
			still = now
		end
		local tried, quiet, finds = 0, {}, 0
		-- (argB "2/3": the second third of them, so a page's can run side by side.)
		local nth, of = (argB or ""):match("^(%d+)/(%d+)$")
		nth, of = tonumber(nth) or 1, tonumber(of) or 1
		local at, before = 0, Seen()
		for _, c in ipairs(controls) do
			local mine = Wanted(c) and rawget(c.frame, "_srApi") ~= nil
			if mine then
				at = at + 1
				mine = (at - 1) % of == nth - 1
			end
			if mine then
				local shows, any = 0, 0
				for _, item in ipairs(Items(c)) do
					local good, err, took = Change(bench, c, item)
					Play(bench, 0.5)
					tried, any = tried + 1, any + 1
					if not good then
						finds = finds + 1
						print("FIND errors | " .. item[1] .. " | " .. tostring(err))
					elseif took then
						if #Apart(before, Seen(), moves) > 0 then shows = shows + 1 end
						bench.ns.Studio.Undo()
						Play(bench, 0.5)
						local now = Seen()
						local left = Apart(before, now, moves)
						local was = before
						before = now
						if #left > 0 then
							finds = finds + 1
							print(("FIND doesn't go back | %s | %d: %s: %s > %s"):format(item[1], #left, left[1],
								tostring(was[left[1]]):sub(1, 160), tostring(now[left[1]]):sub(1, 160)))
						end
					end
				end
				if any > 0 and shows == 0 then quiet[#quiet + 1] = c.id end
			end
		end
		for _, id in ipairs(quiet) do print("STILL " .. id) end
		-- (PlateCopy.lua's soft target icon: the bench's own answer to a game setting is a table.)
		for text in pairs(bench.count.errors) do
			if not text:find("PlateCopy.lua:%d+: attempt to compare number with table") then finds = finds + 1 print("FIND error | " .. text:sub(1, 300)) end
		end
		print(("%s %s follows %s %d/%d: %d choices, %d finds, %d settings nothing here follows"):format(finds == 0 and tried > 0 and "PASS" or "FAIL",
			client, tostring(argC), nth, of, tried, finds, #quiet))
		Forget(state)
		os.exit(finds == 0 and tried > 0 and 0 or 1)
	end
	-- (A batch clicked at once; what differs is narrowed to the one setting it
	-- takes by halves. A difference that needs two is said so.)
	local found, told, taken, untaken, errors, writes = 0, {}, {}, {}, {}, {}
	local function Try(list)
		local want = {}
		for _, id in ipairs(list) do want[id] = true end
		if broken then for _, id in ipairs(list) do writes[id] = writes[id] or Writes(id) end end
		local diffs, ok, note = Case(state, function(bench)
			local controls = Controls(bench.ns)
			if broken then
				for _, id in ipairs(list) do
					for k, v in pairs(writes[id]) do bench.ns.db[k] = v[1] taken[id] = true end
				end
				return
			end
			-- (The settings window open while it's clicked and a moment after, as a player has it: kept
			-- answers ask again only then, ns.SettingsGate. Closed, the vignette read as a bug, 2026-12-12.)
			local open = bench.ns.shownSettingsCanvases
			open.switchreload = true
			Play(bench, 1)
			for _, c in ipairs(controls) do
				for _, item in ipairs(Items(c)) do
					local id = item[1]
					if want[id] then
						local good, err, took = Change(bench, c, item)
						if not good and not errors[id] then
							errors[id] = true
							if not IsKnown({ id }, "error: " .. tostring(err)) then
								found = found + 1
								print("FIND the change " .. id .. " errors: " .. tostring(err))
							end
						end
						-- (One that took reads back changed: one that didn't tests nothing, and is said.)
						if good and took then taken[id] = true else untaken[id] = true end
					end
				end
			end
			Play(bench, 2)
			-- (Shut as the game shuts it: every kept answer asks again, ns.WatchSettingsCanvas. Left out,
			-- the combat numbers' hold read as staying till a /reload, 2026-12-12.)
			open.switchreload = nil
			bench.ns.BumpSettings()
		end)
		if not ok then
			found = found + 1
			print("FIND couldn't make the changes " .. table.concat(list, " ", 1, math.min(#list, 4)) .. ": " .. tostring(note))
		end
		local again = 0
		for k, d in pairs(diffs) do
			if control[k] or (broken and k:find("^setting ")) or IsKnown(list, k, d) then
				diffs[k] = nil
			elseif told[k] then
				again = again + 1
				diffs[k] = nil
			end
		end
		return diffs, again
	end
	local function Narrow(list, key)
		while #list > 1 do
			local half = math.floor(#list / 2)
			local a, b = {}, {}
			for i, id in ipairs(list) do if i <= half then a[#a + 1] = id else b[#b + 1] = id end end
			if Try(a)[key] then list = a elseif Try(b)[key] then list = b else return nil, list end
		end
		return list[1]
	end
	local i = from
	while i <= to do
		local batch = {}
		local stop = math.min(i + BATCH - 1, to)
		for _, cut in ipairs(cuts) do if i <= cut then stop = math.min(stop, cut) break end end
		if i > cuts[4] then stop = i end
		for k = i, stop do batch[#batch + 1] = ids[k] end
		for _ = 1, 12 do -- (so many finds a batch at most)
			local diffs, again = Try(batch)
			local key
			for k in pairs(diffs) do if not key or k < key then key = k end end
			if not key then
				-- (Told under an earlier setting: said, or a second cause of the same looks clean.)
				if again > 0 then print(("AGAIN %d-%d: %d differences told before, with what's left of these"):format(i, stop, again)) end
				break
			end
			local one, few = Narrow(batch, key)
			local alone = one and Try({ one }) or diffs
			local label = one and ("setting " .. one) or ("settings together (" .. #few .. "): "
				.. table.concat(few, " ", 1, math.min(#few, 3)) .. " ...")
			if not one then print("TOGETHER " .. table.concat(few, " ")) end
			found = found + 1
			print("FIND " .. label .. " | " .. key)
			Print(label, alone, nil, 8)
			for k in pairs(alone) do told[k] = true end
			told[key] = true
			if one then
				for n = #batch, 1, -1 do if batch[n] == one then table.remove(batch, n) end end
			end
		end
		print(("%d-%d done"):format(i, stop)) -- (switchreload.py counts a batch only by this line)
		io.stdout:flush()
		i = stop + 1
	end
	Forget(state)
	local yes, no = 0, {}
	for _ in pairs(taken) do yes = yes + 1 end
	for id in pairs(untaken) do if not taken[id] then no[#no + 1] = id end end
	table.sort(no)
	print(("changes: %d changed their setting, %d didn't: %s"):format(yes, #no, table.concat(no, " ")))
	print(("%s %s %s %s: %d finds"):format((found > 0 or yes == 0) and "FAIL" or "PASS", client, mode, profile, found))
else
	print("usage: switchreload.lua <forever|retail> profiles|settings|values|plant|plantvalues|broken|brokenvalues ...")
	os.exit(1)
end
-- luacheck: pop
