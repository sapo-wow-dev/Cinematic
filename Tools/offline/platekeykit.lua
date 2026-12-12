-- /cine debug cvartrace 6 (Dev/CVarTraceTest.lua: the game's "all nameplates"
-- key pressed in CineMode) on the test kit, offline: the real plate pass
-- (ns.UpdatePlates) and held settings, a key press as the game's binding runs.
--   python -I Tools/offline/run.py Tools/offline/platekeykit.lua < /dev/null
-- Passes alone and in a group; fails when the key does nothing, when CineMode
-- doesn't hold both, and when another addon writes them; all put back each time.
-- luacheck: push ignore 111 112 113 121 122 212
local getinfo = debug.getinfo
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local E, F = "nameplateShowEnemies", "nameplateShowFriendlyPlayers"
local cvars = { [E] = "0", [F] = "0", nameplateShowAll = "1", nameplateShowFriendlyNPCs = "0" }
local fire, cleared, override
local group = false
local now = 1000
-- (Lua's own call stack, spelled as the game does: heldcvarwho.lua's, shorter.)
local function GameStack(start, top)
	local lines, level = {}, (start or 1) + 1
	while #lines < (top or 12) do
		local info = getinfo(level, "Sln")
		if not info then break end
		local path = info.source:match("^@(.*)$")
		if path then
			path = path:gsub("\\", "/"):gsub("^%./", "")
			if path:find("^Tools/") then lines[#lines + 1] = "[C]: ?" else
				if not path:find("^Interface/") then path = "Interface/AddOns/CinematicDev/" .. path end
				lines[#lines + 1] = ("[%s]:%d: in function <%s:%d>"):format(path, info.currentline, path, info.linedefined)
			end
		elseif info.source == "=(tail call)" then lines[#lines + 1] = "[tail call]: ?"
		elseif info.what == "C" then lines[#lines + 1] = "[C]: ?"
		else
			lines[#lines + 1] = ('[%s]:%d: in function <[string "%s"]:%d>'):format(info.source, info.currentline,
				info.source, info.linedefined)
		end
		level = level + 1
	end
	return table.concat(lines, "\n") .. "\n"
end
local ns, W = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	local gameGet = GetCVar
	C_CVar.GetCVar = function(name)
		if cvars[name] ~= nil then return cvars[name] end
		return gameGet(name)
	end
	C_CVar.SetCVar = function(name, value)
		value = tostring(value)
		local was = cvars[name]
		cvars[name] = value
		if fire and was ~= value then fire("CVAR_UPDATE", name, value) end
	end
	GetCVar = C_CVar.GetCVar
	assert(loadstring("function SetCVar(name, value)\n\tlocal done = C_CVar.SetCVar(name, value)\n\treturn done\nend",
		"@Interface/AddOns/Blizzard_SharedXMLBase/CvarUtil.lua"))()
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		local orig = tbl and tbl[name]
		if type(orig) ~= "function" then return end
		tbl[name] = function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end
	end
	debugstack = function(start, top) return GameStack(type(start) == "number" and start + 1 or 2, top) end
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	IsInGroup = function() return group end
	UnitIsPVP = function() return false end
	IsInInstance = function() return false, "none" end
	GetBindingKey = function() end
	GetBindingAction = function(_, over) return over and override or "FRIENDNAMEPLATES" end
	SetOverrideBinding = function(_, _, _, action) override = action end
	ClearOverrideBindings = function() override, cleared = nil, true end
end)
fire = W.Fire
local timers, tickers = {}, {}
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.GetPlaceType = function() return nil end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
ns.db.handlePlates = true

local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
		ns.UpdatePlates(cine, 0.1)
	end
end
-- (Bindings_Camelot.xml's ALLNAMEPLATES, by its effect: both on, both off, else both on.)
local settings = assert(loadstring("local set, name, value = ... set(name, value) return 1",
	"@Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Setting.lua"))
local writer = [[local settings, set, get, e, f = ...
local to = (get(e) == "1" and get(f) == "1") and "0" or "1"
settings(set, e, to)
settings(set, f, to)
return 1]]
local function Press(source) assert(loadstring(writer, source or "ALLNAMEPLATES"))(settings, SetCVar, GetCVar, E, F) end

-- (Yours: enemy plates off, friendly players' on, so told apart when put back.)
cvars[F] = "1"
Advance(12)
local function Yours(cvar) return ns.db.savedCVars[cvar] or cvars[cvar] end
local function Run(label, press, want)
	Advance(12)
	cleared, override = nil, nil
	ns.db.nameAlwaysFriends, ns.db.plateAlwaysFriends = nil, nil
	ns.HandleSlash("debug cvartrace 6")
	-- (the gamepad gate, the hold, two seconds, the shot)
	local waited = 0
	repeat
		Advance(1)
		waited = waited + 1
		local log = CinematicDB.cvarTraceTestLog
		local last = table.concat(log or {}, "\n")
	until waited >= 30 or last:find("the key now does", 1, true) or last:find("DONE: ", 1, true)
	if press then press() end
	Advance(60)
	local log = table.concat(CinematicDB.cvarTraceTestLog or {}, "\n")
	local done = log:match("DONE: [^\n]+") or "not done"
	Check(label .. ": " .. want, done:find(want, 1, true) ~= nil, done)
	if not done:find(want, 1, true) or arg[1] == "log" then print(log) end
	if not log:find("DONE: ", 1, true) then ns.HandleSlash("debug cvartrace") Advance(5) end
	Advance(12)
	Check(label .. ": put back", Yours(E) == "0" and Yours(F) == "1" and not cine and ns.db.nameAlwaysFriends == nil
		and ns.db.plateAlwaysFriends == nil and override == nil and cvars[E] == "0"
		and (not ns.CVarHolder(F) or ns.IsCVarHeld(F)), ("%s %s cine %s key %s"):format(cvars[E], cvars[F],
		tostring(cine), tostring(override)))
	return log
end
-- (No players near in the stand-in: that check is the 1 skip.)
local log = Run("alone", Press, "8 pass, 0 fail, 1 skip")
Check("the key's line in the log", log:find('nameplateShowEnemies changed to 0 outside the addon: left as is (by "ALLNAMEPLATES"',
	1, true) ~= nil)
Check("the override cleared", cleared == true)
group = true
Run("in a group", Press, "8 pass, 0 fail, 1 skip")
group = false
Run("another addon writes them", function() Press("@Interface/AddOns/SomePlates/Plates.lua") end, "7 pass, 1 fail")
Run("nothing pressed, stopped", nil, "not done")
Check("stopped, not stuck", CinematicDB.cvarTraceTestUndo == nil)
-- (CineMode was on and the run is stopped after the press: the hold is taken again.)
cine = true
Advance(3)
ns.HandleSlash("debug cvartrace 6")
Advance(12)
Press()
Advance(2)
ns.HandleSlash("debug cvartrace")
Advance(15)
Check("stopped with CineMode on: on, and enemy plates held on again", cine and ns.IsCVarHeld(E) and cvars[E] == "1",
	("cine %s held %s value %s"):format(tostring(cine), tostring(ns.IsCVarHeld(E)), tostring(cvars[E])))
ns.db.cvarsLeftAlone = { [E] = true }
cine = false
Advance(5)
ns.HandleSlash("debug cvartrace 6")
Advance(40)
log = table.concat(CinematicDB.cvarTraceTestLog or {}, "\n")
Check("not held: a FAIL before the key is asked for", log:find("FAIL the setup", 1, true) or log:find("the setup: CineMode doesn't", 1, true) and true,
	log:match("DONE: [^\n]+"))
-- luacheck: pop
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
