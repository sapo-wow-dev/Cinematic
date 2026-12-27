-- /cine debug cvartrace 6 (Dev/CVarTraceTest.lua: the game's "all nameplates"
-- key pressed in CineMode) on the test kit, offline: the real plate pass
-- (ns.UpdatePlates) and held settings, a key press as the game's binding runs.
--   python -I Tools/offline/run.py Tools/offline/platekeykit.lua < /dev/null
-- The key's code run in CineMode, again, and in a fight, the real key once,
-- then a /run: passes
-- alone and in a group, a friendly player near or not; fails when CineMode
-- doesn't put the settings back (the bug till 2026-12-12), when plates blink,
-- when another addon wrote them, when the game doesn't take ours in a fight;
-- everything put back each time.
-- luacheck: push ignore 111 112 113 121 122 212
local getinfo = debug.getinfo
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local E, F = "nameplateShowEnemies", "nameplateShowFriendlyPlayers"
local cvars = { [E] = "0", [F] = "0", nameplateShowAll = "1", nameplateShowFriendlyNPCs = "0",
	UnitNameFriendlyPlayerName = "1" }
local fire, cleared, override
local heard = {} -- (the game's settings window events: [event][owner] = fn)
local search = { text = "", focus = false } -- (the window's search box, and what hooked it: [script] = fns)
local group = false
local friendNear = true
local now = 1000
local fight, refuse, slow = false, false, nil
local wentAt -- (when friendly players' plates were last off: slow has them back that much later)
-- (Lua's own call stack, spelled as the game does: heldcvarwho.lua's, shorter.)
-- (In an event a write inside a coroutine sends, the game gives the stack of
-- whoever resumed it, not the coroutine's: run q0240 named TestKit.lua:1566.)
local eventCo
local function GameStack(start, top)
	if eventCo then
		local kit = "Interface/AddOns/CinematicDev/Dev/TestKit.lua"
		return ("[%s]:1566: in function <%s:1564>\n"):format(kit, kit)
	end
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
		if refuse and fight and value == "1" and (name == E or name == F) then return end
		if name == F and value == "0" then wentAt = now end
		local was = cvars[name]
		cvars[name] = value
		if fire and was ~= value then
			eventCo = coroutine.running()
			fire("CVAR_UPDATE", name, value)
			eventCo = nil
		end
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
	InCombatLockdown = function() return fight end
	C_CVar.GetCVarInfo = function(name) return C_CVar.GetCVar(name), "0", true, false, false, name ~= E and name ~= F, false end
	IsInGroup = function() return group end
	UnitIsPVP = function() return false end
	IsInInstance = function() return false, "none" end
	-- (One friendly player near, for the test's own count only: the addon's
	-- passes see no plates, as before. Their plate up while the setting is on.)
	local near = { namePlateUnitToken = "nameplate1" }
	C_NamePlate = C_NamePlate or {}
	local gamePlates = C_NamePlate.GetNamePlates
	C_NamePlate.GetNamePlates = function(...)
		if getinfo(2, "S").source:find("CVarTraceTest.lua", 1, true) then
			return friendNear and cvars[F] == "1" and not (slow and wentAt and now - wentAt < slow) and { near } or {}
		end
		return gamePlates and gamePlates(...) or {}
	end
	local isPlayer, isFriend, isUnit = UnitIsPlayer, UnitIsFriend, UnitIsUnit
	UnitIsUnit = function(a, b) if a == "nameplate1" then return false end return isUnit and isUnit(a, b) end
	UnitIsPlayer = function(unit) if unit == "nameplate1" then return true end return isPlayer and isPlayer(unit) end
	UnitIsFriend = function(a, b) if b == "nameplate1" then return true end return isFriend and isFriend(a, b) end
	GetBindingKey = function() end
	-- (Forbidden to addons: run q7ac0 stopped on it.)
	RunBinding = function() error("ADDON_ACTION_FORBIDDEN: RunBinding()", 0) end
	EnumerateFrames = function() end
	Settings = Settings or {}
	Settings.NAMEPLATE_OPTIONS_CATEGORY_ID = 77
	Settings.GetValue = function(name) return GetCVar(name) == "1" end
	Settings.SetValue = assert(loadstring("local name, on = ... SetCVar(name, on and '1' or '0') return 1",
		"@Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Setting.lua"))
	EventRegistry = { RegisterCallback = function(_, event, fn, owner)
		heard[event] = heard[event] or {}
		heard[event][owner] = fn
	end, UnregisterCallback = function(_, event, owner) heard[event][owner] = nil end }
	SettingsPanel = SettingsPanel or CreateFrame("Frame")
	SettingsPanel:Hide()
	SettingsPanel.SearchBox = { GetText = function() return search.text end, HasFocus = function() return search.focus end,
		HookScript = function(_, script, fn) search[script] = search[script] or {} table.insert(search[script], fn) end }
	SettingsPanel.Close = function() for _, each in pairs(heard["SettingsPanel.OnHide"]) do each() end end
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
-- (The step's own per-frame watch.)
local loops, realLoop = {}, ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, ...)
	if getinfo(2, "S").source:find("CVarTraceTest.lua", 1, true) then loops[frame] = fn else return realLoop(frame, fn, ...) end
end
local cine, holds = false, true
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.GetPlaceType = function() return nil end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
ns.db.handlePlates, ns.db.handleNames = true, true
-- (The keys by Core.lua's own handling: Respect Blizzard setting off. Plates/FollowGame.lua's keys: followgamematrix, friendretakematrix.)
ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs, ns.db.followEnemyNames, ns.db.followFriendlyNames,
	ns.db.followFriendlyNPCNames = false, false, false, false, false, false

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
		ns.UpdateCVars(cine) -- (the game's own names: on with a Friends row, off with the group's)
		ns.UpdatePlates(cine, 0.1)
		if holds and cine ~= ns.lastCinematic then
			ns.lastCinematic = cine
			ns.plates.FriendsYours(cine)
		end
		for frame, fn in pairs(loops) do if frame:IsShown() then fn(frame, 0.1) end end
	end
end
local function Fight(on)
	fight = on
	W.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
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
local function Log() return table.concat(CinematicDB.cvarTraceTestLog or {}, "\n") end
-- A run, each ask answered as the player would (press: the key's writes).
local function Start(step)
	Advance(12)
	cleared, override = nil, nil
	ns.db.nameAlwaysFriends, ns.db.plateAlwaysFriends = nil, nil
	ns.HandleSlash("debug cvartrace " .. (step or 6))
end
local function Run(label, want, press, step, deadKey)
	press = press or Press
	Start(step)
	local answered, waited = 0, 0
	repeat
		Advance(1)
		waited = waited + 1
		local asks = {}
		for ask in Log():gmatch("[^\n]+") do
			if ask:find("asked: ", 1, true) or ask:find("hands off: Finish the fight", 1, true) then asks[#asks + 1] = ask end
		end
		if #asks > answered then
			answered = #asks
			local ask = asks[answered]
			if ask:find("Get into a fight", 1, true) then Fight(true)
			elseif ask:find("Finish the fight", 1, true) then Fight(false)
			elseif deadKey and ask:find("ress Ctrl", 1, true) then ns.TestKit.Running().waiting.answer("button")
			elseif ask:find("ress Ctrl", 1, true) or ask:find("Open the game menu", 1, true) then press() end
		end
	until waited > 400 or Log():find("DONE: ", 1, true)
	local log = Log()
	local done = log:match("DONE: [^\n]+") or "not done"
	local right = done:find(want, 1, true) ~= nil
	Check(label .. ": " .. want, right, done)
	if not right or arg[1] == "log" then print(log) end
	fight = false
	if not log:find("DONE: ", 1, true) then ns.HandleSlash("debug cvartrace") Advance(5) end
	Advance(12)
	Check(label .. ": put back", Yours(E) == "0" and Yours(F) == "1" and not cine and ns.db.nameAlwaysFriends == nil
		and ns.db.plateAlwaysFriends == nil and ns.db.stayInCombat ~= true and override == nil and cvars[E] == "0"
		and (not ns.CVarHolder(F) or ns.IsCVarHeld(F)), ("%s %s cine %s key %s"):format(cvars[E], cvars[F],
		tostring(cine), tostring(override)))
	return log
end
ns.db.stayInCombat = false
local log = Run("alone", "27 pass, 0 fail, 0 skip")
Check("the key's line in the log", log:find('nameplateShowEnemies changed to 0 outside the addon in CineMode (by "ALLNAMEPLATES"',
	1, true) ~= nil)
Check("the override cleared", cleared == true)
friendNear = false
Run("nobody near", "21 pass, 0 fail, 5 skip")
friendNear, group = true, true
Run("in a group", "27 pass, 0 fail, 0 skip")
-- (What must fail it.)
log = Run("the real key does nothing (run q63c9)", "23 pass, 1 fail, 0 skip", nil, nil, true)
Check("and says what the game handed on", log:find("keys the game handed on: none", 1, true) ~= nil
	and log:find("FAIL platekey: the real key: Ctrl-V changed nothing", 1, true) ~= nil)
slow = 0.3
log = Run("plates blinking", "22 pass, 5 fail, 0 skip")
Check("the blink named", log:find("FAIL[^\n]*no blink, [^\n]*%([23] and") ~= nil)
slow = nil
refuse = true
Run("the game refuses ours in a fight", "fail, 0 skip")
Check("and says so", Log():find("FAIL platekey: the key in a fight: both plate settings on again", 1, true) ~= nil)
refuse = false
Run("another addon writes them", "fail, 0 skip", function() Press("@Interface/AddOns/SomePlates/Plates.lua") end)
Check("and says so", Log():match("DONE: (%d+) pass") ~= "27", Log():match("DONE: [^\n]+"))
holds, ns.lastCinematic = false, false
Run("not put back (the bug)", "fail")
Check("and says so", Log():find("FAIL", 1, true) ~= nil)
holds = true
group = false
-- Step 7, the game's Nameplates options page: the line clicked, the page drawn.
local PLATES = { GetID = function() return 77 end }
local function OpenPage(noClick)
	if not noClick then ns.PlatesPageClick(PLATES) end
	for _, each in pairs(heard["Settings.CategoryChanged"]) do each(nil, PLATES) end
end
Run("the options page", "6 pass, 0 fail, 0 skip", OpenPage, 7)
group = true
Run("the options page, in a group", "6 pass, 0 fail, 0 skip", OpenPage, 7)
group = false
Run("the options page, opened with no line clicked", "5 pass, 1 fail, 0 skip", function() OpenPage(true) end, 7)
-- Step 9, the same settings found with the window's search box.
local function Script(script) for _, fn in ipairs(search[script] or {}) do fn(SettingsPanel.SearchBox) end end
local function Search()
	for _, each in pairs(heard["Settings.CategoryChanged"]) do each(nil, { GetID = function() return 5 end }) end
	search.focus = true
	Script("OnEditFocusGained")
	search.text = "nameplate"
	Script("OnTextChanged")
end
Run("the options searched", "6 pass, 0 fail, 0 skip", Search, 9)
search.text, search.focus = "", false
search.OnEditFocusGained, search.OnTextChanged = nil, nil
Run("the options searched, not told (the bug)", "fail", Search, 9)
Check("and says so", Log():find("FAIL optionssearch: the page open in CineMode", 1, true) ~= nil)
search.text, search.focus = "", false
-- Step 8, what each key says: the real one pressed once, then each key's code.
for _, side in ipairs({ "ENEMY", "FRIENDLY", "ALL" }) do
	for _, way in ipairs({ "ON", "OFF", "ON_AUTO" }) do
		_G["NAMEPLATES_MESSAGE_" .. side .. "_" .. way] = side .. " " .. way
	end
end
UIErrorsFrame.AddMessage, UIErrorsFrame.Clear = function() end, function() end -- (real ones, so they can be hooked)
local function EnemyKey()
	assert(loadstring([[local on = not Settings.GetValue("nameplateShowEnemies") Settings.SetValue("nameplateShowEnemies", on)
		UIErrorsFrame:AddMessage(on and NAMEPLATES_MESSAGE_ENEMY_ON or NAMEPLATES_MESSAGE_ENEMY_OFF) return 1]], "NAMEPLATES"))()
end
for _, grouped in ipairs({ false, true }) do
	group = grouped
	log = Run("what the keys say" .. (grouped and ", in a group" or ""), "22 pass, 0 fail, 0 skip", EnemyKey, 8)
	Check("the real key: yours off, so it says on", log:find("the real key: it says ENEMY ON (wanted ENEMY ON)", 1, true) ~= nil)
end
group = false
local realPressed = ns.PlateKeyPressed
ns.PlateKeyPressed = function() end
Run("what the keys say, yours not turned over (the bug)", "fail", EnemyKey, 8)
Check("and says so", Log():find("FAIL keyssay: the real key: it says ENEMY OFF (wanted ENEMY ON)", 1, true) ~= nil)
ns.PlateKeyPressed = realPressed
local events = heard
heard = { ["Settings.CategoryChanged"] = {}, ["SettingsPanel.OnHide"] = {} }
Run("the options page, not told (the bug)", "fail", function() OpenPage(true) end, 7)
Check("and says so", Log():find("FAIL optionspage: the page open in CineMode", 1, true) ~= nil)
heard = events
-- (Stopped while it asks, CineMode on before it: on again, both still held.)
Advance(12)
cine = true
Advance(3)
Start()
Advance(20)
ns.HandleSlash("debug cvartrace")
Advance(15)
Check("stopped, not stuck", CinematicDB.cvarTraceTestUndo == nil)
Check("stopped with CineMode on: on, and enemy plates held on", cine and ns.IsCVarHeld(E) and cvars[E] == "1",
	("cine %s held %s value %s"):format(tostring(cine), tostring(ns.IsCVarHeld(E)), tostring(cvars[E])))
ns.db.cvarsLeftAlone = { [E] = true }
cine = false
Advance(5)
ns.HandleSlash("debug cvartrace 6")
Advance(40)
Check("not held: a FAIL before the key is asked for", Log():find("the setup: CineMode doesn't", 1, true) ~= nil
	and not Log():find("Press Ctrl-V once", 1, true), Log():match("DONE: [^\n]+"))
-- luacheck: pop
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
