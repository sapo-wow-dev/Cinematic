-- Who the log names when something outside the addon changes a game setting we
-- hold: "<setting> changed to <value> outside the addon: left as is (by <who>)"
-- (Core.lua's CheckHeldCVar). Offline, Lua 5.1 via Tools/offline/run.py:
--   python -I Tools/offline/run.py Tools/offline/heldcvarwho.lua [forever|retail] < /dev/null
-- 2026-12-12 (support, 2.1.53 on Forever): a player's log said "by tail call",
-- which is ns.Profiled's own `return fn(...)`, the first line past the check.
-- The stack here isn't typed in: the callers are real chunks named as the
-- game's and an addon's files, and debugstack is made from Lua's own call
-- stack, so our own levels, tail calls and depths are the real ones. Written
-- the way the game writes them (saved logs, Forever, 2026-11/12):
--   [Interface/AddOns/Foo/Bar.lua]:12: in function <Interface/AddOns/Foo/Bar.lua:9>
--   [CINEMATIC_SCREENSHOT]:1: in function <[string "CINEMATIC_SCREENSHOT"]:1>
--   [C]: in function 'SetCVar'      [C]: ?      [tail call]: ?
-- The game's SetCVar (CvarUtil.lua) shows as a level of its own: what it
-- tail-calls is a C function, which keeps its caller's level in Lua 5.1.
-- Each writer by two ways in: the CVAR_UPDATE event sent inside the write
-- (our check runs in its handler) and the SetCVar hooks alone (no event).
-- Which of the two a client does isn't proven in game: both must name it.

local getinfo = debug.getinfo -- (the real one: wow.lua's passes over our helpers' levels)
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local CVAR = "nameplateShowEnemies"
local cvars = { [CVAR] = "1", nameplateShowAll = "1" }
local eventInside = true -- (CVAR_UPDATE sent inside the write, or never)
local spelling = "brackets"
local secret = false
local wow

-- One level as the game writes it.
local function Line(info)
	local source, at = info.source, info.currentline
	if source == "=(tail call)" then return spelling == "plain" and "(tail call): ?" or "[tail call]: ?" end
	local path = source:match("^@(.*)$")
	if path then
		path = path:gsub("\\", "/"):gsub("^%./", "")
		-- (This file, the stand-in game and Python: the game's own C code.)
		if path:find("^Tools/") then return info.name and ("[C]: in function '%s'"):format(info.name) or "[C]: ?" end
		if not path:find("^Interface/") then path = "Interface/AddOns/CinematicDev/" .. path end
		local what = ("in function <%s:%d>"):format(path, info.linedefined)
		if spelling == "plain" then return ("%s:%d: %s"):format(path, at, what) end
		if spelling == "string" then return ('[string "@%s"]:%d: %s'):format(path, at, what) end
		return ("[%s]:%d: %s"):format(path, at, what)
	end
	if info.what == "C" then return "[C]: ?" end
	local text = spelling == "brackets" and source or ('string "%s"'):format(source)
	return ('[%s]:%d: in function <[string "%s"]:%d>'):format(text, at, source, info.linedefined)
end

-- (As the game's: the first `top` levels from `start` and the last `bottom`,
-- 12 and 10 unless asked, "..." for those between.)
local function GameStack(start, top, bottom)
	start, top, bottom = start or 1, top or 12, bottom or 10
	local lines, level = {}, start + 1
	while true do
		local info = getinfo(level, "Sln")
		if not info then break end
		lines[#lines + 1] = Line(info)
		level = level + 1
	end
	if #lines > top + bottom then
		local cut = {}
		for i = 1, top do cut[#cut + 1] = lines[i] end
		cut[#cut + 1] = "..."
		for i = #lines - bottom + 1, #lines do cut[#cut + 1] = lines[i] end
		lines = cut
	end
	return table.concat(lines, "\n") .. "\n"
end

local function Install(w)
	wow = w
	-- luacheck: push ignore 111 112 113 121 122
	local gameGet = GetCVar
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return gameGet(name) end
	C_CVar.SetCVar = function(name, value)
		local was = cvars[name]
		cvars[name] = tostring(value)
		if eventInside and was ~= cvars[name] then wow.Fire("CVAR_UPDATE", name, cvars[name]) end
	end
	GetCVar = C_CVar.GetCVar
	-- (The game's CvarUtil.lua, its level kept as in the game: see the top.)
	assert(loadstring([[
function SetCVar(name, value)
	local done = C_CVar.SetCVar(name, value)
	return done
end]], "@Interface/AddOns/Blizzard_SharedXMLBase/CvarUtil.lua"))()
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		local orig = tbl[name]
		if type(orig) ~= "function" then return end
		tbl[name] = function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end
	end
	debugstack = function(start, top, bottom)
		if secret then return nil end -- (ns.Stack: "", as for a secret string)
		local stack = GameStack((start or 1) + 1, top, bottom)
		return stack
	end
	InCombatLockdown = function() return false end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)

-- A chunk of code run as `source`: "@Interface/..." a file, else a string
-- chunk. padding: blank lines first, for a line number of its own.
local function Chunk(source, code, line)
	return assert(loadstring(("\n"):rep((line or 1) - 1) .. code, source))
end

-- The game's Settings code, as Settings.SetValue runs it (Blizzard_Settings_Shared).
local SETTING = "@Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Setting.lua"
local derived = Chunk(SETTING, "local v = ... SetCVar('" .. CVAR .. "', v) return 1", 286)
local apply = Chunk(SETTING, "local d, v = ... d(v) return 1", 132)
local settingsSetValue = Chunk("@Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua",
	"local a, d, v = ... a(d, v) return 1", 229)
local function SettingsSetValue(value) settingsSetValue(apply, derived, value) end
local function Deep(n, fn) -- (n more levels of the game's between)
	for _ = 1, n do
		local inner = fn
		local level = Chunk("@Interface/AddOns/Blizzard_SharedXML/CallbackRegistry.lua", "local f, v = ... f(v) return 1", 40)
		fn = function(value) level(inner, value) end
	end
	return fn
end

local global = "SetCVar('" .. CVAR .. "', ...) return 1"
local direct = "C_CVar.SetCVar('" .. CVAR .. "', ...) return 1"
local viaGame = "local set, v = ... set(v) return 1"
local control = "@Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua"
local slash = Chunk("@Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua", "local f, v = ... f(v) return 1", 1235)
local GAMESET = "Blizzard_Settings_Shared/Blizzard_Setting.lua:286"
local KIND = " (a key binding, /run or other code run as text)"

local CASES = {
	{ "addon, global SetCVar", Chunk("@Interface/AddOns/SomePlates/Plates.lua", global, 12), "SomePlates/Plates.lua:12" },
	{ "addon, C_CVar.SetCVar", Chunk("@Interface/AddOns/SomePlates/Plates.lua", direct, 14), "SomePlates/Plates.lua:14" },
	{ "addon's own Core.lua", Chunk("@Interface/AddOns/SomePlates/Core.lua", global, 16), "SomePlates/Core.lua:16" },
	{ "addon through the game's Settings code", function(v)
		Chunk("@Interface/AddOns/SomePlates/Plates.lua", viaGame, 18)(SettingsSetValue, v)
	end, "SomePlates/Plates.lua:18, through the game's " .. GAMESET },
	{ "a file of ours", Chunk("@Interface/AddOns/CinematicDev/Dev/SomeTest.lua", global, 20), "CinematicDev/Dev/SomeTest.lua:20" },
	{ "the Settings window", function(v) Chunk(control, viaGame, 652)(SettingsSetValue, v) end,
		"the game's " .. GAMESET .. ", from Blizzard_Settings_Shared/Blizzard_SettingControls.lua:652" },
	{ "the Settings window, 20 levels deep", function(v)
		Chunk(control, viaGame, 652)(Deep(20, SettingsSetValue), v)
	end, "the game's " .. GAMESET .. ", from Blizzard_Settings_Shared/Blizzard_SettingControls.lua:652" },
	{ "an addon behind 20 levels of the game's", function(v)
		Chunk("@Interface/AddOns/SomePlates/Plates.lua", viaGame, 22)(Deep(20, SettingsSetValue), v)
	end, "SomePlates/Plates.lua:22, through the game's " .. GAMESET },
	-- (The game's nameplate bindings call Settings.SetValue: Bindings_Camelot.xml.)
	{ "the game's nameplate key binding", function(v) Chunk("ALLNAMEPLATES", viaGame, 14)(SettingsSetValue, v) end,
		'"ALLNAMEPLATES":14' .. KIND .. ", through the game's " .. GAMESET },
	{ "a binding that writes it itself", Chunk("SOMEBINDING", global), '"SOMEBINDING":1' .. KIND },
	{ "a /run", function(v) slash(Chunk("SetCVar('" .. CVAR .. "', ...) local t = {} t[1] = 1", global:gsub("return 1", "local t = {}")), v) end,
		"\"SetCVar('" .. CVAR .. "', ...) local t = {} t[1] = 1\":1" .. KIND
			.. ", run by Blizzard_ChatFrameBase/Shared/SlashCommands.lua:1235" },
	{ "an addon's code run as text", function(v)
		Chunk("@Interface/AddOns/SomeAuras/Auras.lua", viaGame, 30)(Chunk("return function() end", global), v)
	end, '"return function() end":1' .. KIND .. ", run by SomeAuras/Auras.lua:30" },
	{ "no caller (the console)", function(v)
		cvars[CVAR] = v
		wow.Fire("CVAR_UPDATE", CVAR, v)
	end, "unknown: the call stack names no file" },
}

local hold = { playerWins = true, values = { [CVAR] = "1" } }
ns.CVarSet("A hold (stand-in)", "offline", hold)

-- Takes the hold, lets `write` change the setting, and returns who the log names.
local function Who(write)
	cvars[CVAR] = "0"
	ns.ApplyCVarSet(hold, true)
	assert(ns.IsCVarHeld(CVAR) and cvars[CVAR] == "1", "not held")
	local from = #ns.db.log
	write("0")
	local who, lines
	for i = from + 1, #ns.db.log do
		local by = ns.db.log[i]:match("changed to 0 outside the addon: left as is %(by (.*)%)$")
		if by then who, lines = by, (lines or 0) + 1 end
	end
	local state = ("held %s, value %s, saved %s"):format(tostring(ns.IsCVarHeld(CVAR)), cvars[CVAR], tostring(ns.db.savedCVars[CVAR]))
	ns.ApplyCVarSet(hold, false)
	return who, lines, state .. ", after " .. cvars[CVAR]
end

for _, inside in ipairs({ true, false }) do
	eventInside = inside
	local way = inside and "event" or "hook"
	for _, case in ipairs(CASES) do
		local who, lines, state = Who(case[2])
		Check(way .. ": " .. case[1], who == case[3] and lines == 1, who or "nothing logged")
		-- (What happens to the setting: let go, theirs stands, nothing saved.)
		Check(way .. ": " .. case[1] .. ": let go as before", state == "held false, value 0, saved nil, after 0", state)
	end
end

-- The other spellings of a level (looplabel.lua's [string "@file"], and plain
-- Lua's file:line and "(tail call)").
for _, way in ipairs({ "string", "plain" }) do
	spelling = way
	for _, inside in ipairs({ true, false }) do
		eventInside = inside
		for _, case in ipairs(CASES) do
			local who = Who(case[2])
			Check(("spelled %s, %s: %s"):format(way, inside and "event" or "hook", case[1]), who == case[3], who)
		end
	end
end
spelling, eventInside = "brackets", true

-- While profiling, our wrappers are levels of their own (Profiler.lua, Modules.lua).
ns.StartProfile(9999, true, false)
for _, inside in ipairs({ true, false }) do
	eventInside = inside
	local who = Who(CASES[1][2])
	Check(("profiling, %s: %s"):format(inside and "event" or "hook", CASES[1][1]), who == CASES[1][3], who)
end
ns.StopProfile()

-- A stack the game won't let us read (Checks.lua: "").
secret = true
local who = Who(CASES[1][2])
Check("a secret stack: unknown", who == "unknown: the call stack names no file", who)
secret = false

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
