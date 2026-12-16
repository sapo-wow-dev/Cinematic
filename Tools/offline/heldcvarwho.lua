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
-- (The keys by Core.lua's own handling: Respect Blizzard setting off; its section below ticks them.)
ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs, ns.db.followEnemyNames, ns.db.followFriendlyNames,
	ns.db.followFriendlyNPCNames = false, false, false, false, false, false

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

-- Later changes, the set still on and theirs standing: a line for each with
-- who did it (before 2026-12-12: none), who wins unchanged, never our own
-- writes, five lines then one last for a setting written over and over.
local function Lines(from, pattern)
	local n, last = 0, nil
	for i = from + 1, #ns.db.log do
		local by = ns.db.log[i]:match(pattern)
		if by then n, last = n + 1, by end
	end
	return n, last
end
local AGAIN = "changed again to 1 outside the addon %(by (.*)%)$"
local function Later(write)
	cvars[CVAR] = "0"
	ns.ApplyCVarSet(hold, true)
	CASES[1][2]("0")
	local from = #ns.db.log
	write("1")
	local n, who = Lines(from, AGAIN)
	local all = Lines(from, "(" .. CVAR .. " changed)")
	local state = ("held %s, value %s, saved %s"):format(tostring(ns.IsCVarHeld(CVAR)), cvars[CVAR], tostring(ns.db.savedCVars[CVAR]))
	ns.ApplyCVarSet(hold, false)
	return n, who, all, state .. ", after " .. cvars[CVAR]
end
local OURS = {
	{ "our own plain SetCVar", Chunk("@Interface/AddOns/CinematicDev/Effects.lua", global, 298) },
	{ "our own C_CVar.SetCVar", Chunk("@Interface/AddOns/CinematicDev/Effects.lua", direct, 299) },
	{ "our Core.lua's plain SetCVar", Chunk("@Interface/AddOns/CinematicDev/Core.lua", global, 4284) },
	{ "ours through the game's Settings code", function(v)
		Chunk("@Interface/AddOns/CinematicDev/Options.lua", viaGame, 30)(SettingsSetValue, v)
	end },
}
for _, inside in ipairs({ true, false }) do
	eventInside = inside
	local way = "later, " .. (inside and "event" or "hook")
	for _, case in ipairs(CASES) do
		local n, who, all, state = Later(case[2])
		Check(way .. ": " .. case[1], n == 1 and all == 1 and who == case[3], who or "nothing logged")
		Check(way .. ": " .. case[1] .. ": theirs stands", state == "held false, value 1, saved nil, after 1", state)
	end
	for _, case in ipairs(OURS) do
		local _, _, all, state = Later(case[2])
		Check(way .. ": " .. case[1] .. ": no line", all == 0 and state == "held false, value 1, saved nil, after 1", state)
	end
	-- (The same value again, and a change once no set is on: no line.)
	cvars[CVAR] = "0"
	ns.ApplyCVarSet(hold, true)
	CASES[1][2]("0")
	local from = #ns.db.log
	CASES[1][2]("0")
	Check(way .. ": the same value again: no line", #ns.db.log == from, #ns.db.log - from)
	-- (An addon writing it over and over.)
	-- (Only WhoWroteCVar's reads, 40 levels and 10: another hook's are its own.)
	local stacks, others, realStack = 0, {}, debugstack
	-- luacheck: push ignore 121
	debugstack = function(start, top, bottom)
		local stack = realStack((start or 1) + 1, top, bottom)
		if top == 40 and bottom == 10 then stacks = stacks + 1 else others[stack:match("CinematicDev/[^\n]-:%d+") or "?"] = true end
		return stack
	end
	for i = 1, 500 do CASES[1][2](i % 2 == 1 and "1" or "0") end
	debugstack = realStack
	-- luacheck: pop
	for file in pairs(others) do print("  (call stacks read by another hook too: " .. file .. ")") end
	Check(way .. ": 500 changes: 6 lines", #ns.db.log - from == 6 and Lines(from, "keeps (changing) outside") == 1,
		#ns.db.log - from)
	Check(way .. ": 500 changes: 6 call stacks read", stacks == 6, stacks)
	ns.ApplyCVarSet(hold, false)
	from = #ns.db.log
	CASES[1][2]("1")
	Check(way .. ": no set on: no line", #ns.db.log == from, #ns.db.log - from)
	-- (Held afresh: the count starts again.)
	cvars[CVAR] = "0"
	local n = Later(CASES[1][2])
	Check(way .. ": held afresh: a line again", n == 1, n)
end
eventInside = true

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

-- In CineMode, a setting it needs on (a cineHold set's; fix card
-- Tools/audits/2026-12-12-friend-plates-retake.md): held through every
-- writer, ours back a frame later, one line who and one that it's back; yours
-- at its end is the new value; a nameplate key turns yours over.
local needs = { playerWins = true, cineHold = true, values = { [CVAR] = "1", nameplateShowFriendlyPlayers = "1" } }
ns.CVarSet("CineMode needs it (stand-in)", "offline", needs)
local timers, clock, fighting, refuse = {}, 5000, false, false
local FRIENDS = "nameplateShowFriendlyPlayers"
-- luacheck: push ignore 121 122
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
GetTime = function() return clock end
InCombatLockdown = function() return fighting end
local flags = { nameplateShowEnemies = false, nameplateShowFriendlyPlayers = false } -- (as Forever's)
C_CVar.GetCVarInfo = function(name) return GetCVar(name), "0", true, false, false, flags[name] end
local gameWrite = C_CVar.SetCVar
local writes = 0
C_CVar.SetCVar = function(name, value, ...)
	if name == CVAR or name == FRIENDS then writes = writes + 1 end
	if refuse and tostring(value) == "1" then return end -- (the game doesn't take ours)
	return gameWrite(name, value, ...)
end
-- luacheck: pop
local function NextFrame()
	clock = clock + 0.03
	local due = timers
	timers = {}
	for _, fn in ipairs(due) do fn() end
	return #due
end
local function Hold(own)
	cvars[CVAR], cvars[FRIENDS] = own or "1", own or "1"
	ns.lastCinematic = true
	ns.CineHolds(true)
	ns.ApplyCVarSet(needs, true)
	timers = {}
	return #ns.db.log
end
local function LetGo()
	ns.lastCinematic = false
	ns.CineHolds(false)
	ns.ApplyCVarSet(needs, false)
	return cvars[CVAR]
end
for _, inside in ipairs({ true, false }) do
	eventInside = inside
	local way = "CineMode, " .. (inside and "event" or "hook") .. ": "
	for _, case in ipairs(CASES) do
		local from = Hold()
		case[2]("0")
		local held = ns.IsCVarHeld(CVAR) and cvars[CVAR] == "0" -- (never let go, nothing written inside the hook)
		local frames = NextFrame()
		local n, by = Lines(from, "changed to 0 outside the addon in CineMode %(by (.*)%): ours goes back")
		local back = Lines(from, "(put back to 1: CineMode needs it on)")
		local key = case[1] == "the game's nameplate key binding"
		Check(way .. case[1], held and frames == 1 and n == 1 and by == case[3] and back == 1 and cvars[CVAR] == "1"
			and ns.IsCVarHeld(CVAR), ("lines %d and %d, value %s, by %s"):format(n, back, cvars[CVAR], tostring(by)))
		local after = LetGo()
		-- (A key turns yours over, on till now: off too. Since 2026-12-13: 2026-12-13-nameplate-keys.md.)
		Check(way .. case[1] .. (key and ": yours turned over after" or ": yours after"), after == "0", after)
		if key then
			Hold()
			ns.db.savedCVars[CVAR], ns.db.savedCVars[FRIENDS] = "0", "0"
			case[2]("0")
			NextFrame()
			after = LetGo()
			Check(way .. case[1] .. ": yours off, turned on", after == "1", after)
		end
	end
end
eventInside = true

-- One press of the game's "all nameplates" key: one timer, two writes of ours,
-- no frame work left behind.
Hold()
writes = 0
local pressed = Chunk("ALLNAMEPLATES", "local a, b = ... a('0') b('0') return 1", 14)
pressed(SettingsSetValue, Chunk(SETTING, "SetCVar('" .. FRIENDS .. "', ...) return 1", 286))
Check("one key press: one timer", #timers == 1, #timers)
local gameWrites = writes
NextFrame()
Check("one key press: two writes of ours", gameWrites == 2 and writes == 4 and cvars[CVAR] == "1" and cvars[FRIENDS] == "1",
	("%d, then %d"):format(gameWrites, writes))
Check("one key press: nothing waiting after", #timers == 0, #timers)

-- All nameplates changing only a setting nobody holds: the key known from the
-- event's own stack (Core.lua PlateKeyUnheld, then Plates/FollowGame.lua), and an addon's write not taken for it.
if ns.PlateKeyUnheld then
	local told = {}
	local real = ns.follow.KeyPressed
	-- (A write is looked at twice, its event and the hook: the real one takes the second as the same press.)
	local last
	ns.follow.KeyPressed = function(key, cvar, now, held)
		local line = ("%s %s %s %s"):format(key, cvar, now, tostring(held))
		if line ~= last then told[#told + 1], last = line, line end
		return true
	end
	local unheld = "nameplateShowFriends"
	local was, cine = { ns.db.followEnemyPlates, ns.db.followFriendlyPlates }, ns.lastCinematic
	ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.lastCinematic = true, true, true
	for _, how in ipairs({ "brackets", "plain", "string" }) do
		spelling = how
		last = nil
		cvars[unheld] = "0"
		Chunk("ALLNAMEPLATES", "local a = ... a('1') return 1", 14)(Chunk(SETTING, "SetCVar('" .. unheld .. "', ...) return 1", 286))
		cvars[unheld] = "0"
		Chunk("@Interface/AddOns/SomePlates/Plates.lua", "SetCVar('" .. unheld .. "', ...) return 1", 12)("1")
	end
	spelling = "brackets"
	local want = "ALLNAMEPLATES nameplateShowFriends 1 false"
	Check("all nameplates changing an unheld setting alone: known, an addon's isn't",
		#told == 3 and told[1] == want and told[2] == want and told[3] == want, table.concat(told, "; "))
	ns.follow.KeyPressed = real
	-- A fight that keeps ours from going back: yours goes the way the key said.
	local stops, page = ns.CVarFightStops, ns.db.handlePlates
	ns.db.handlePlates = true
	for _, inFight in ipairs({ false, true }) do
		ns.CVarFightStops = function() return inFight end
		Hold()
		ns.db.savedCVars[CVAR] = "0"
		ns.follow.KeyPressed("NAMEPLATES", CVAR, "0", true)
		NextFrame()
		Check(inFight and "a fight that keeps ours out: yours off, as the key says" or "your own off, the key pressed: yours on",
			ns.db.savedCVars[CVAR] == (inFight and "0" or "1"), ns.db.savedCVars[CVAR])
	end
	ns.CVarFightStops, ns.db.handlePlates, ns.lastCinematic = stops, page, cine
	Hold()
	ns.db.followEnemyPlates, ns.db.followFriendlyPlates = was[1], was[2]
end

-- What it costs when nothing matches: Lua steps and call stacks for 500
-- writes of settings nobody holds, and of a held one at the value it has.
local function Steps(fn)
	local steps, stacks, realStack = 0, 0, debugstack
	debugstack = function(...) stacks = stacks + 1 return realStack(...) end -- luacheck: ignore 121
	debug.sethook(function() steps = steps + 1 end, "", 1)
	fn()
	debug.sethook()
	debugstack = realStack -- luacheck: ignore 121
	return steps, stacks
end
local check = ns.heldCVarCheck
if check then
	local steps, stacks = Steps(function() for _ = 1, 500 do check("Sound_MusicVolume") end end)
	print(("  500 unrelated settings checked: %d Lua steps, %d call stacks"):format(steps, stacks))
	Check("500 unrelated settings: no call stack, no timer", stacks == 0 and #timers == 0, stacks)
	-- (Before 2026-12-12: 16 each.)
	-- (18 till 2026-12-13: one look in a table, for the nameplate keys' settings.)
	Check("500 unrelated settings: at most 19 steps each", steps <= 9600, steps / 500)
	steps, stacks = Steps(function() for _ = 1, 500 do check(CVAR) end end)
	print(("  500 writes of ours' own value: %d Lua steps, %d call stacks"):format(steps, stacks))
	Check("500 writes of the value it has: no call stack, no timer", stacks == 0 and #timers == 0, stacks)
end
LetGo()

-- The loop guard: another addon switching it off over and over.
local function Addon() CASES[1][2]("0") end
local from = Hold()
for _ = 1, 20 do
	Addon()
	NextFrame()
end
local lines = Lines(from, "(left as it is till CineMode next turns on)")
local backs = Lines(from, "(put back to 1: CineMode needs it on)")
Check("an addon over and over: put back 5 times, then left, one line", backs == 5 and lines == 1 and cvars[CVAR] == "0"
	and ns.IsCVarHeld(CVAR), ("back %d, lines %d, value %s"):format(backs, lines, cvars[CVAR]))
Check("an addon over and over: its value after CineMode", LetGo() == "0", cvars[CVAR])
from = Hold()
Addon()
NextFrame()
Check("an addon over and over: held again next CineMode", cvars[CVAR] == "1"
	and Lines(from, "(put back to 1: CineMode needs it on)") == 1, cvars[CVAR])
LetGo()
from = Hold()
for _ = 1, 12 do
	Addon()
	NextFrame()
	clock = clock + 3
end
Check("an addon every 3 s: always put back", cvars[CVAR] == "1" and Lines(from, "(left as it is)") == 0, cvars[CVAR])
LetGo()
-- (The player isn't counted: 12 presses in a second.)
from = Hold()
for _ = 1, 12 do
	CASES[9][2]("0")
	NextFrame()
end
Check("a key over and over: always put back", cvars[CVAR] == "1" and Lines(from, "(put back to 1: CineMode needs it on)") == 12, cvars[CVAR])
LetGo()

-- A fight: one not flagged put back at once; one the game doesn't take after
-- all, or one flagged, put back as the fight ends. No tries between.
Hold()
fighting = true
CASES[9][2]("0")
NextFrame()
Check("in a fight, not flagged: put back at once", cvars[CVAR] == "1", cvars[CVAR])
refuse = true
from = #ns.db.log
CASES[9][2]("0")
NextFrame()
Check("in a fight, the game refuses it: said once, nothing waiting", cvars[CVAR] == "0" and #timers == 0
	and Lines(from, "(again after it)") == 1, cvars[CVAR])
refuse, fighting = false, false
wow.Fire("PLAYER_REGEN_ENABLED")
Check("then put back as the fight ends", cvars[CVAR] == "1", cvars[CVAR])
Check("yours unchanged after it", LetGo() == "1", cvars[CVAR])

-- A stack the game won't let us read (Checks.lua: "").
secret = true
local who = Who(CASES[1][2])
Check("a secret stack: unknown", who == "unknown: the call stack names no file", who)
secret = false

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
