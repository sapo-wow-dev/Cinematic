-- /cine debug namesalone (Dev/NamesAloneTest.lua) on the stand-in, pretend
-- time, the real plate pass and held settings:
--   python -I Tools/offline/run.py Tools/offline/namesalonekit.lua [forever|retail] < /dev/null
-- Good: every verdict passes and your own settings come back. With names
-- never on their own (as before 2026-12-12): it must fail. KIT_LOG=1 prints its log.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ENEMIES = "nameplateShowEnemies"
-- (Lua's own call stack, spelled as the game does: platekeykit.lua's, for who wrote a setting.)
local getinfo = debug.getinfo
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
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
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
end)
-- (Its rows by their ticks alone, not by the game's own options: Respect Blizzard setting off.)
ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs, ns.db.followEnemyNames, ns.db.followFriendlyNames,
	ns.db.followFriendlyNPCNames = false, false, false, false, false, false
local now, timers, tickers, cvars, cine, fight = 100, {}, {}, {}, false, false
local fightEnds
GetTime = function() return now end
local function Get(name)
	if name == "nameplateShowFriends" then return nil end -- (no such setting on the clients the keys write: FollowGame.lua skips it)
	return cvars[name] or "0"
end
local function Set(name, value)
	-- (Forever flags neither enemy nor friendly players' plates: rule forever.cvar.secure-flag.)
	if fight and name:find("^nameplate") and name ~= ENEMIES and name ~= "nameplateShowFriendlyPlayers" then return end
	local was = Get(name)
	cvars[name] = tostring(value)
	if was ~= cvars[name] then wow.Fire("CVAR_UPDATE", name, cvars[name]) end
	return true
end
GetCVar, SetCVar = Get, Set
C_CVar.GetCVar, C_CVar.SetCVar = Get, Set
C_CVar.GetCVarInfo = function(name)
	return Get(name), "0", true, false, false, name ~= ENEMIES and name ~= "nameplateShowFriendlyPlayers", false
end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		if fight and now >= fightEnds then
			fight, fightEnds = false, nil -- (the next step's fight may start)
			wow.Fire("PLAYER_REGEN_ENABLED")
		end
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for i = #tickers, 1, -1 do
			local t = tickers[i]
			if t.cancelled then table.remove(tickers, i)
			elseif t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
		ns.UpdatePlates(cine, 0.1)
		if cine ~= ns.lastCinematic then
			ns.lastCinematic = cine
			ns.plates.FriendsYours(cine)
		end
	end
end
-- (The game's Settings, its messages, and code run as text: the nameplate keys.)
Settings = { GetValue = function(name) return Get(name) ~= "0" end,
	SetValue = assert(loadstring("local name, on = ... SetCVar(name, on and '1' or '0') return 1",
		"@Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Setting.lua")) }
UIErrorsFrame = { AddMessage = function() end, Clear = function() end }
for _, side in ipairs({ "ENEMY", "FRIENDLY", "ALL" }) do
	for _, way in ipairs({ "ON", "OFF", "ON_AUTO" }) do _G["NAMEPLATES_MESSAGE_" .. side .. "_" .. way] = side .. " " .. way end
end
InCombatLockdown = function() return fight end
UnitAffectingCombat = InCombatLockdown
Screenshot = function() end
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
ns.noRealLayout = true
SettingsPanel = CreateFrame("Frame") -- (shown: the Names page's line, step 1)
HideUIPanel = function() end
if ns.MakeLazyPages then ns.MakeLazyPages("names alone kit") end
if ns.namesHeldNote then -- (the stand-in's Click runs nothing)
	local row = ns.namesHeldNote.button:GetParent()
	rawset(row, "IsVisible", function(self) -- (the stand-in's doesn't look at the parents: hidden with its card since 2026-12-26)
		local up = self
		for _ = 1, 3 do
			if not up then break end
			if not up:IsShown() then return false end
			up = up:GetParent()
		end
		return true
	end)
	rawset(ns.namesHeldNote.button, "Click", function(self) self:GetScript("OnClick")(self) end)
end
IsInInstance = function() return false, "none" end
ns.PlateSuffix = function() return nil end
ns.GetPlaceType = function() return nil end
local MOBS = { target = true, nameplate1 = true, nameplate2 = true }
-- (nameplate3: a group member, for the friendly key's bars. WITH_GROUP=0 leaves it out: the step skips.)
local GROUP = os.getenv("WITH_GROUP") ~= "0" and "nameplate3" or "none"
UnitExists = function(unit) return MOBS[unit] or unit == "player" or unit == GROUP end
UnitIsPlayer = function(unit) return unit == "player" or unit == GROUP end
UnitIsFriend = function(_, unit) return unit == "player" or unit == GROUP end
UnitInParty = function(unit) return unit == GROUP end
UnitInRaid = function() return false end
if GROUP ~= "none" then ns.fakeGroup = "party" end -- (ns.InGroup: Core.lua)
UnitPlayerOrPetInParty = UnitInParty
UnitPlayerOrPetInRaid = UnitInRaid
UnitCanAttack = function(_, unit) return MOBS[unit] or false end
UnitIsEnemy = UnitCanAttack
UnitPlayerControlled = function(unit) return unit == "player" end
UnitIsDeadOrGhost = function() return false end
UnitReaction = function(unit) return MOBS[unit] and 2 or 5 end
UnitClassification = function() return "normal" end
UnitGUID = function(unit) return (unit == "player" or unit == GROUP) and "Player-1-" .. tostring(unit) or "Creature-0-0-0-0-" .. tostring(unit) end
UnitIsUnit = function(a, b)
	if a == "target" then a = "nameplate1" end
	if b == "target" then b = "nameplate1" end
	return a == b
end
-- What a plate draws: the levels the real pass gives it, read when asked.
local plates = {}
for i = 1, 3 do
	local unit = "nameplate" .. i
	local plate = CreateFrame("Frame")
	plate.UnitFrame = CreateFrame("Frame")
	-- (A held back plate takes no clicks: what the step reads in the fight. CLICKS=1: they do, the step must fail.)
	rawset(plate.UnitFrame, "IsMouseClickEnabled", function() return os.getenv("CLICKS") == "1" end)
	plate.UnitFrame.unit, plate.namePlateUnitToken = unit, unit
	local function Part(level)
		return { IsVisible = function() return true end, GetAlpha = function() return level() end,
			GetEffectiveAlpha = function() return (ns.db.handlePlates or ns.plates.alone) and level() or 1 end }
	end
	plates[unit] = { plate = plate, mock = { namePlateUnitToken = unit, UnitFrame = {
		IsMouseClickEnabled = plate.UnitFrame.IsMouseClickEnabled,
		healthBar = Part(function() return ns.PlateBodyLevel(unit, plate) end),
		name = Part(function() return ns.PlateNameLevel(unit, plate) end) } } }
end
-- (The test's own asks alone get plates: the pass has no real ones to work on.)
debugstack = function(start, top) return GameStack(type(start) == "number" and start + 1 or 2, top) end
local function Asked() return Get(ENEMIES) == "1" and debug.traceback():find("NamesAloneTest", 1, true) ~= nil end
C_NamePlate.GetNamePlates = function()
	return Asked() and { plates.nameplate1.mock, plates.nameplate2.mock, GROUP ~= "none" and (cine or Get("nameplateShowFriendlyPlayers") == "1") and plates.nameplate3.mock or nil } or {}
end
C_NamePlate.GetNamePlateForUnit = function(unit)
	local p = plates[unit == "target" and "nameplate1" or unit]
	return p and Asked() and p.mock or nil
end
ns.PlateNameText = nil

-- (The Calm Timer as a player from before 2026-12-17 has it, 60 s: the truth step reads the target's
-- bar while the earlier steps' fights are still calming; the new default 30 s has run out by then.)
ns.db.calmTime = 60
local fails = 0
for _, broken in ipairs({ false, true }) do
	if broken then
		ns.NamesAlone = function() return false end
		ns.follow.HoldsTarget = function() return false end -- (and nothing held back, as before 2026-12-13)
	end
	cine, fight = false, false
	Advance(10)
	ns.db.savedCVars = {}
	for key in pairs(ns.db) do
		if type(key) == "string" and (key:find("^plate%u") or key:find("^name%u")) and ns.db[key] == true then ns.db[key] = false end
	end
	ns.db.handlePlates, ns.db.handleNames = false, false
	Set(ENEMIES, "1")
	Set("nameplateShowAll", "0")
	cine = true
	Advance(10)
	ns.TestKitRun("namesalone full") -- (every step, the proven ones too)
	for _ = 1, 600 do
		Advance(1)
		-- (You attacking, when its box asks; 20 s of fight.)
		local log = CinematicDB.namesAloneTestLog or {}
		if not fight and not fightEnds and tostring(log[#log] or ""):find("ATTACK", 1, true) then
			ns.ShowPlatesNow()
			-- (60 s: the follow step's keys take longer than 20 s of pretend time, and the kit's
			-- "Finish the fight" wait, since 2026-12-10, waits for a fight that is still on.)
			fight, fightEnds = true, now + 60
			wow.Fire("PLAYER_REGEN_DISABLED")
		end
	end
	fightEnds = nil
	if broken then ns.TestKitRun("namesalone full") Advance(5) end -- (typed again: stopped, yours put back)
	local pass, fail, done = 0, 0, nil
	for _, line in ipairs(CinematicDB.namesAloneTestLog or {}) do
		if line:find("  verdict PASS", 1, true) then pass = pass + 1 end
		if line:find("  verdict FAIL", 1, true) then fail = fail + 1 end
		done = line:match("DONE: .*") or done
		if os.getenv("KIT_LOG") then print("  log: " .. line) end
	end
	cine = false
	Advance(10)
	local back = Get(ENEMIES) == "1" and Get("nameplateShowAll") == "0" and ns.db.handleNames == false
	local ok = back and (broken and fail > 0 or not broken and done ~= nil and fail == 0 and pass == 80)
	if not ok then fails = fails + 1 end
	print(("%s %s (%d pass, %d fail, own back %s; %s)"):format(ok and "PASS" or "FAIL",
		broken and "names never on their own: told" or "every verdict passes", pass, fail, tostring(back), tostring(done)))
end
print(fails == 0 and "ALL PASS" or fails .. " FAIL")
-- luacheck: pop
os.exit(fails == 0 and 0 or 1) -- luacheck: ignore 122
