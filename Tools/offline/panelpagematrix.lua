-- The game's Options > Nameplates page through CineMode on and off, as a
-- player does it (support 2026-12-12: "when i exit cinemode, all those
-- setting are back in effect"). Finds which settings come back, when, and the
-- line that wrote them. Beside panelresetmatrix.lua, which calls the plate
-- and name passes itself and takes every box for a plain one.
--   python -I Tools/offline/run.py Tools/offline/panelpagematrix.lua [forever|retail] [only=<text in the case>] [profile=Balanced] [trace] < /dev/null
-- Real here: the update tick, the login and logout, Cinematic_ToggleCineMode,
-- (the replay bench, Tools/sim/bench.lua: the game's settings with their
-- defaults, CVAR_UPDATE on a change only, secure ones refused in a fight),
-- and the options page itself: the game's own Nameplates.lua and
-- Blizzard_Setting.lua, run from its code export (never copied here). So a
-- click writes only if the box shows something else, and the NPC names are
-- one dropdown that writes five settings.
-- Stand-in: no plates, no other addon, a group or a fight is the game's answer
-- and its event only.
-- A cell: the case's steps; each "check" names the settings that aren't as the
-- player last set them. trace: each write after the last set, and who.
-- kit: the in-game test (/cine debug platepage, Dev/PlatePageTest.lua) run on
-- this bench instead, all its steps, the fight and the reload played; account=<a
-- CinematicDev.lua>: from that account's own settings. Fails if the test stops,
-- errors, or leaves an option other than it was. With only=new: its open steps
-- alone, as a plain run in game; only=nofight: the same, Reload clicked with no fight.
-- luacheck: push ignore 111 112 113 121 122 142 143 212 431
local client, only, trace, kit, account, lockedLogin = "forever", nil, false, false, nil, false
for _, a in ipairs({ arg and arg[1], arg and arg[2], arg and arg[3], arg and arg[4] }) do
	if a == "forever" or a == "retail" then client = a
	elseif a == "trace" then trace = true
	elseif a == "kit" then kit = true
	elseif a == "lockedlogin" then lockedLogin = true
	elseif a and a:find("^account=") then account = a:sub(9)
	elseif a and a:find("^only=") then only = a:sub(6) end
end
-- (Retail's code isn't exported on this PC: Forever's page stands in for it.)
local CODE = "C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceCode/Interface/AddOns/"
local Bench = dofile("Tools/sim/bench.lua")

-- Every change of a setting, with who made it ----------------------------------
local writes, by = {}, "not the page"
local realFire = Bench.Fire
function Bench:Fire(event, name, value, ...)
	if event == "CVAR_UPDATE" and type(name) == "string" and (name:lower():find("^nameplate") or name:find("^UnitName")
		or name:find("^UnitSurname") or name == "ShowQuestUnitCircles") then
		local lines = {}
		for line in debug.traceback("", 2):gmatch("[^\n]+") do
			local file, at = line:match("([%w_]+%.lua):(%d+):")
			if file and file ~= "bench.lua" and file ~= "wow.lua" and file ~= "panelpagematrix.lua" and file ~= "Profiler.lua"
				and file ~= "load.lua" then
				lines[#lines + 1] = file .. ":" .. at
			end
		end
		writes[#writes + 1] = { at = self.now, name = name, value = value, by = by,
			who = #lines > 0 and table.concat(lines, " < ", 1, math.min(5, #lines)) or "the page" }
	end
	return realFire(self, event, name, value, ...)
end

-- The game's page ----------------------------------------------------------------
local function Page()
	local settings, order = {}, {}
	local quiet = setmetatable({}, { __index = function(t) return t end, __call = function(t) return t end })
	local env = setmetatable({}, { __index = function(_, k)
		local v = _G[k]
		return v ~= nil and v or quiet
	end })
	env._G = env
	env.bit = bit
	env.CreateFromMixins = function(...)
		local o = {}
		for i = 1, select("#", ...) do for k, v in pairs((select(i, ...))) do o[k] = v end end
		return o
	end
	env.CreateAndInitFromMixin = function(mixin, ...)
		local o = env.CreateFromMixins(mixin)
		o:Init(...)
		return o
	end
	env.securecallfunction = function(fn, ...) return fn(...) end
	env.SettingsCallbackRegistry = { TriggerEvent = function() end }
	env.RegionalUniqueNamesEnabled = function() return false end
	env.InterfaceOverrides = { RunSettingsCallback = function(fn) fn() end }
	env.CUSTOM_GAMEPLAY_SETTINGS_ORDER = {}
	-- (Live lookups: each login has its own GetCVar and SetCVar.)
	for _, name in ipairs({ "GetCVar", "GetCVarBool", "GetCVarDefault" }) do
		env[name] = function(...) return _G[name](...) end
	end
	-- (The page writes true and false; the game keeps "1" and "0".)
	env.SetCVar = function(name, value)
		if type(value) == "boolean" then value = value and "1" or "0" end
		return _G.SetCVar(name, value)
	end
	env.CVarCallbackRegistry = quiet
	local registrant
	env.SettingsRegistrar = { AddRegistrant = function(_, fn) registrant = fn end }
	env.Settings = setmetatable({ CommitFlag = { None = 0, Apply = 1, IgnoreApply = 2, SaveBindings = 4 },
		VarType = { Boolean = "boolean", Number = "number", String = "string" },
		RegisterVerticalLayoutCategory = function() return quiet, quiet end,
		SetupCVarCheckbox = function(_, cvar)
			local s = env.CreateAndInitFromMixin(env.CVarSettingMixin, cvar, cvar, "boolean")
			settings[cvar], order[#order + 1] = s, cvar
			return s, quiet
		end,
		RegisterProxySetting = function(_, variable, varType, _, default, get, set)
			local s = env.CreateAndInitFromMixin(env.ProxySettingMixin, variable, variable, varType, 0, get, set)
			settings[variable] = s
			return s
		end,
	}, { __index = function() return quiet end })
	local function Run(path, from)
		local f = assert(io.open(CODE .. path, "rb"), "no code export: " .. CODE .. path)
		local text = f:read("*a")
		f:close()
		if from then -- (CvarUtil.lua: its accessor only, not its frames)
			local a = assert(text:find(from, 1, true), from)
			local b = assert(text:find("CVarCallbackRegistry = ", a, true))
			text = text:sub(a, b - 1)
		end
		local chunk = assert(loadstring(text, "@game/" .. path:match("[^/]+$")))
		setfenv(chunk, env)
		return chunk()
	end
	Run("Blizzard_SharedXMLBase/CvarUtil.lua", "CVarAccessorMixin = {}")
	Run("Blizzard_Settings_Shared/Blizzard_Setting.lua")
	Run("Blizzard_SettingsDefinitions_Frame/Camelot/NameplatesOverrides.lua")
	Run("Blizzard_SettingsDefinitions_Frame/Nameplates.lua")
	-- (The dropdowns after the boxes need the game's enums: not asked about here.)
	pcall(registrant)
	assert(#order == 16 and settings.PROXY_NPC_NAMES, "the page's boxes: " .. #order)
	return settings, order
end

-- The settings checked: every box, and the dropdown's five by their names.
local NPC = { "UnitNameNPC", "UnitNameHostleNPC", "UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName" }
local SHORT = { nameplateShowAll = "always", nameplateShowEnemies = "enemies", nameplateShowEnemyMinions = "enemyMinions",
	nameplateShowEnemyMinus = "enemyMinor", nameplateShowFriendlyPlayers = "friends",
	nameplateShowFriendlyPlayerMinions = "friendMinions", nameplateShowOnlyNameForFriendlyPlayerUnits = "friendNameOnly",
	nameplateUseClassColorForFriendlyPlayerUnitNames = "friendClassColor", nameplateShowFriendlyNpcs = "friendlyNPCs",
	nameplateShowOffscreen = "offscreen", UnitNameOwn = "myName", UnitNameNonCombatCreatureName = "critters",
	UnitNameFriendlyPlayerName = "friendNames", UnitNameFriendlyMinionName = "friendMinionNames",
	UnitNameEnemyPlayerName = "enemyNames", UnitNameEnemyMinionName = "enemyMinionNames", UnitNameNPC = "npcAll",
	UnitNameHostleNPC = "npcHostile", UnitNameInteractiveNPC = "npcInteractive", UnitNameFriendlySpecialNPCName = "npcSpecial" }

-- A session ----------------------------------------------------------------------
local bench, settings, order, want, lastSet, profile, vacuous
local inGroup, dungeon, inFight = false, false, false
-- A /reload in a fight, as the game does it (run 2, qb853): no fight said at the
-- logout, as the addon loads, nor at PLAYER_LOGIN; said moments later. lockedlogin:
-- said all through, which no log has shown (v2.1.54 loses yours then).
local function World()
	IsInGroup = function() return inGroup end
	IsInInstance = function() if dungeon then return true, "party" end return false, "none" end
	UnitIsPVP = function() return false end
	UnitIsPVPFreeForAll = function() return false end
end
local function Run(seconds) for _ = 1, seconds * 20 do bench:Step(1 / 20) end end
-- (Set once, before the first bench: each one puts the globals back as the
-- first found them.)
local saved = {}
local realLoad = loadfile
loadfile = function(path, ...)
	if path == "the saved account" then return function() CinematicDB = saved.db end end
	if path == "the saved character" then return function() CinematicCharDB = saved.char end end
	return realLoad(path, ...)
end
-- The options window's own events: the game's Nameplates page opened and closed
-- (Blizzard_SettingsPanel.lua triggers both), which newer Cinematic follows.
local callbacks, stays = {}, false
local PLATES, OTHER = { GetID = function() return 77 end }, { GetID = function() return 12 end }
local function Say(event, ...)
	for _, fn in ipairs(callbacks[event] or {}) do fn(nil, ...) end
end
local function PageOpen(on)
	Settings.NAMEPLATE_OPTIONS_CATEGORY_ID = 77
	if on then
		Say("Settings.CategoryChanged", OTHER)
		Say("Settings.CategoryChanged", PLATES)
	else
		Say("SettingsPanel.OnHide")
	end
	Run(0.5)
end
-- (A login in a fight: on before the addon loads and logs in, inside Install.)
local realInstall = Bench.Install
function Bench:Install()
	if inFight and lockedLogin then self.state.player.combat = true end
	callbacks = {}
	Settings = Settings or {}
	EventRegistry = { TriggerEvent = function() end, UnregisterCallback = function() end,
		RegisterCallback = function(_, event, fn)
			callbacks[event] = callbacks[event] or {}
			table.insert(callbacks[event], fn)
		end }
	return realInstall(self)
end
local Hook = function() end -- (kit: the in-game test's own needs, at each login)
local function Login(cvars, db, char, firstLogin)
	saved.db, saved.char = db, char
	bench = Bench.New({ client = client, fps = 20, cvars = cvars, saved = db and "the saved account",
		savedChar = char and "the saved character", toc = kit and "CinematicDev.toc" or nil })
	World()
	Hook()
	if inFight and not lockedLogin then -- (the fight said again, right after it)
		Run(0.3)
		bench.state.player.combat = true
		bench:Fire("PLAYER_REGEN_DISABLED")
	end
	if EditModeManagerFrame then EditModeManagerFrame:Hide() end -- (the stand-in's starts open)
	local ns = bench.ns
	if firstLogin then
		ns.SetProfile(profile)
		ns.db.profileChosen = true
	end
	bench:Fire("PLAYER_ENTERING_WORLD", firstLogin and true or false, not firstLogin)
	bench:Fire("LOADING_SCREEN_DISABLED")
	Run(5)
end
local function Copy(t, seen)
	if type(t) == "function" or type(t) == "userdata" then return nil end
	if type(t) ~= "table" then return t end -- (false too: a switch off must stay off over the reload)
	seen = seen or {}
	if seen[t] then return seen[t] end
	local o = {}
	seen[t] = o
	for k, v in pairs(t) do o[k] = Copy(v, seen) end
	return o
end
local function Cine(on)
	local ns = bench.ns
	if ns.IsCineModeOn() ~= on then Cinematic_ToggleCineMode() end
	for _ = 1, 200 do
		bench:Step(1 / 20)
		if (ns.lastCinematic and true or false) == on then break end
	end
	assert((ns.lastCinematic and true or false) == on, "CineMode " .. tostring(on) .. ": " .. tostring(ns.cineOffWhy))
	Run(3)
	-- (A profile with both pages off holds nothing: "kept" would say nothing. The
	-- bench's default, Blank Slate, is one.)
	if on and not vacuous and not next(ns.db.cvarsLeftAlone or {}) then
		assert(ns.CVarHolder("UnitNameOwn") or ns.CVarHolder("nameplateShowAll") or dungeon, "nothing held in CineMode")
	end
end
-- (A box clicked only if it shows something else, as a player would.)
local function Click(variable, value)
	local s = settings[variable]
	if s:GetValue() ~= value then s:SetValue(value) end
end
local noClick = {} -- [setting] = true: it was that already (held so in CineMode), so nothing changed
local function Set(on, npc)
	PageOpen(true)
	by = "player"
	local before = {}
	for _, list in ipairs({ order, NPC }) do for _, cvar in ipairs(list) do before[cvar] = GetCVar(cvar) end end
	for _, cvar in ipairs(order) do Click(cvar, on) end
	-- (NPC names: 5 none; 4 all, one setting; 1 quest givers and the like.)
	npc = npc or (on and 4 or 5)
	Click("PROXY_NPC_NAMES", npc)
	by = "not the page"
	want = {}
	for _, cvar in ipairs(order) do want[cvar] = on and "1" or "0" end
	for _, cvar in ipairs(NPC) do want[cvar] = "0" end
	if npc == 4 then want.UnitNameNPC = "1" elseif npc == 1 then want.UnitNameFriendlySpecialNPCName = "1" end
	noClick = {}
	for cvar, value in pairs(want) do noClick[cvar] = before[cvar] == value or nil end
	lastSet = #writes
	-- (The page shows what was asked for right after the clicks, or the test is at fault.)
	for cvar, value in pairs(want) do
		assert(GetCVar(cvar) == nil or GetCVar(cvar) == value, cvar .. " didn't take the click: " .. tostring(GetCVar(cvar)))
	end
	Run(1)
	if not stays then PageOpen(false) end
end
-- With CineMode off, out of a fight and alone, what comes back is only what the
-- click never changed (noClick: the box showed that already, or the NPC names
-- pick wrote a setting the value it had): anything else is UNEXPECTED, and fails the run.
-- (A Cinematic row ticked for friendly players writes its own at each login.)
local CALM = { off = true, off2 = true, alone = true, world = true, after = true, setagain = true }
local unexpected = 0
local function Check(name, case)
	local list, odd = {}, {}
	local function One(cvar)
		if GetCVar(cvar) ~= nil and GetCVar(cvar) ~= want[cvar] then
			list[#list + 1] = SHORT[cvar] or cvar
			if CALM[name] and not noClick[cvar] and not (case == "rows+out+reload" and cvar == "nameplateShowFriendlyPlayers") then
				odd[#odd + 1] = SHORT[cvar] or cvar
			end
		end
	end
	for _, cvar in ipairs(order) do One(cvar) end
	for _, cvar in ipairs(NPC) do One(cvar) end
	if #odd > 0 then
		unexpected = unexpected + 1
		print(("FAIL UNEXPECTED %s, %s: %s"):format(case, name, table.concat(odd, " ")))
	end
	if trace and #list > 0 then
		for i = lastSet + 1, #writes do
			local w = writes[i]
			print(("  write %s = %s by %s: %s"):format(w.name, tostring(w.value), w.by, w.who))
		end
	end
	return #list == 0 and "kept" or #list .. " back: " .. table.concat(list, " ")
end
local function Fight(on)
	bench.state.player.combat = on
	bench:Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
	Run(on and 3 or 2)
end
local function Group(on)
	inGroup = on
	bench:Fire("GROUP_ROSTER_UPDATE")
	Run(2)
end
local function Dungeon(on)
	dungeon = on
	bench:Fire("PLAYER_ENTERING_WORLD", false, false)
	bench:Fire("ZONE_CHANGED_NEW_AREA")
	Run(3)
end
local function Reload()
	local ns = bench.ns
	if inFight and not lockedLogin then bench.state.player.combat = false end
	bench:Fire("PLAYER_LOGOUT")
	local cvars = {}
	for k, v in pairs(bench.cvars) do cvars[k] = v end
	local db, char = Copy(CinematicDB), Copy(CinematicCharDB or ns.chardb)
	local was = {}
	for key, value in pairs(db) do if type(value) == "boolean" then was[key] = value end end
	Login(cvars, db, char)
	-- (The switches this test turns on, as they were saved.)
	for _, key in ipairs({ "fadeUI", "handlePlates", "handleNames", "outsideCinePlates", "stayInCombat", "stayWithWindows" }) do
		assert(kit or bench.ns.db[key] == was[key] or was[key] == nil, key .. " changed over the reload")
	end
	if inFight then
		assert(InCombatLockdown(), "the login wasn't in the fight")
		local left = 0
		for _ in pairs(bench.ns.db.savedCVars) do left = left + 1 end
		if trace then print("  after a login in a fight: " .. left .. " saved values of yours kept") end
	end
	assert(not profile or bench.ns.ActiveProfile() == profile, "the saved settings didn't load: " .. tostring(bench.ns.ActiveProfile()))
end

-- The cases: steps run in order, a check named where it's looked at ------------------
local CINE_ON, CINE_OFF = function() Cine(true) end, function() Cine(false) end
local function Db(key, value) return function() bench.ns.db[key] = value; bench.ns.BumpSettings() end end
local function ROWS()
	for _, kind in ipairs({ "Enemies", "EnemyNPCs", "FriendlyNPCs", "Friends" }) do
		bench.ns.db["plateAlways" .. kind] = true
		bench.ns.EnablePlateRow(kind)
	end
	bench.ns.BumpSettings()
end
local function KeyOnly()
	local ns = bench.ns
	assert(not ns.IsCineModeOn(), ("CineMode on after the login: Start in CineMode %s, a trigger %s, the key %s"):format(
		tostring(ns.db.fadeUI), tostring(ns.TriggerStartsCine()), tostring(ns.cineKeyOn)))
end
local CASES = {
	-- 1. Set with CineMode on.
	{ "in", { CINE_ON, "set", "check cine", CINE_OFF, "check off", CINE_ON, CINE_OFF, "check off2" } },
	{ "in+reload", { CINE_ON, "set", Reload, "check cine", CINE_OFF, "check off" } },
	-- 2. Set with CineMode off, two cycles.
	{ "out", { CINE_OFF, "set", CINE_ON, CINE_OFF, "check off", CINE_ON, CINE_OFF, "check off2" } },
	{ "out+reload", { CINE_OFF, "set", CINE_ON, Reload, CINE_OFF, "check off", CINE_ON, CINE_OFF, "check off2" } },
	{ "out+reloadoff", { CINE_OFF, "set", Reload, "check login", CINE_ON, CINE_OFF, "check off" } },
	{ "out+fight", { CINE_OFF, "set", CINE_ON, function() Fight(true) Fight(false) end, CINE_OFF, "check off" } },
	-- (A /reload, or a login, in a fight: the game takes no plate setting till its
	-- end, so yours, saved by CineMode, may wait past the next set.)
	{ "out+fightreload", { CINE_ON, function() Fight(true) inFight = true Reload() Fight(false) inFight = false end,
		CINE_OFF, "set", CINE_ON, CINE_OFF, "check off", CINE_ON, CINE_OFF, "check off2" } },
	{ "out+fightreloadoff", { CINE_ON, function() Fight(true) inFight = true Reload() Cine(false) Fight(false) inFight = false Run(2) end,
		"set", CINE_ON, CINE_OFF, "check off", "set", CINE_ON, CINE_OFF, "check setagain" } },
	-- (Start in CineMode off, CineMode by its key: a login finds it off.)
	{ "out+fightloginkey", { Db("fadeUI", false), CINE_ON, function() Fight(true) inFight = true Reload()
		KeyOnly() Fight(false) inFight = false Run(2) end,
		"set", CINE_ON, CINE_OFF, "check off", "set", CINE_ON, CINE_OFF, "check setagain" } },
	-- (The same login out of a fight, to compare.)
	{ "out+loginkey", { Db("fadeUI", false), CINE_ON, function() Reload()
		KeyOnly() end,
		"set", CINE_ON, CINE_OFF, "check off", "set", CINE_ON, CINE_OFF, "check setagain" } },
	-- (The toggle in the fight itself: the game takes no secure setting then.)
	{ "out+offinfight", { CINE_OFF, "set", CINE_ON, function() Fight(true) end, CINE_OFF, "check fight",
		function() Fight(false) end, "check after" } },
	{ "out+group", { CINE_OFF, "set", CINE_ON, function() Group(true) end, CINE_OFF, "check grouped",
		function() Group(false) end, "check alone" } },
	{ "out+dungeon", { CINE_OFF, "set", CINE_ON, function() Dungeon(true) end, CINE_OFF, "check dungeon",
		function() Dungeon(false) end, "check world" } },
	-- (The options window left open on the page all along: CineMode by its key.)
	{ "out+pagestays", { function() stays = true end, CINE_OFF, "set", CINE_ON, CINE_OFF, "check off", CINE_ON, CINE_OFF,
		"check off2", function() PageOpen(false) end, "check setagain" } },
	{ "in+pagestays", { function() stays = true end, CINE_ON, "set", "check cine", CINE_OFF, "check off",
		function() PageOpen(false) end, "check setagain" } },
	-- (CineMode > Allow outside CineMode > Nameplates ticked.)
	{ "out+outsideplates", { Db("outsideCinePlates", true), CINE_OFF, "set", "check set", CINE_ON, CINE_OFF, "check off" } },
	-- (CineMode > Exit CineMode > Opening windows ticked: the options open ends it.)
	{ "in+windowexit", { Db("stayWithWindows", false), CINE_ON, function()
		bench.settingsOpen = bench.settingsOpen or CreateFrame("Frame", "SettingsPanel", UIParent)
		SettingsPanel = bench.settingsOpen
		SettingsPanel:Show()
		Run(4)
		assert(not bench.ns.lastCinematic, "the options open didn't end CineMode")
	end, "set", function() SettingsPanel:Hide() Run(17) assert(bench.ns.lastCinematic, "CineMode not back: " .. tostring(bench.ns.cineOffWhy) .. ", " .. tostring(bench.ns.IsCineModeOn())) end,
		CINE_OFF, "check off" } },
	-- (Nameplates and Names rows ticked on Cinematic's own pages: those write
	-- the same settings for the account, again at each login.)
	{ "rows+out", { ROWS, CINE_OFF, "set", CINE_ON, CINE_OFF, "check off", CINE_ON, CINE_OFF, "check off2" } },
	{ "rows+out+reload", { ROWS, CINE_OFF, "set", CINE_ON, Reload, CINE_OFF, "check off" } },
	{ "rows+in", { ROWS, CINE_ON, "set", CINE_OFF, "check off" } },
	-- 5. Both pages off.
	{ "out+pagesoff", { Db("handlePlates", false), Db("handleNames", false), CINE_OFF, "set", CINE_ON, CINE_OFF,
		"check off", CINE_ON, CINE_OFF, "check off2" } },
	{ "in+pagesoff", { Db("handlePlates", false), Db("handleNames", false), CINE_ON, "set", CINE_OFF, "check off" } },
}

-- (The built-in profiles that turn the Nameplates and Names pages on.)
local profiles = { "Balanced", "Cinema", "Shoulder_Cam", "Auto-Hide_UI" }
for _, a in ipairs({ arg and arg[1], arg and arg[2], arg and arg[3], arg and arg[4] }) do
	if a:find("^profile=") then profiles = { a:sub(9) } end
end
local names, steps = {}, {}
for _, case in ipairs(CASES) do
	if not only or case[1]:find(only, 1, true) then names[#names + 1] = case[1] end
	steps[case[1]] = case[2]
end
local function Cell(c)
	stays = false
	inFight, inGroup, dungeon, writes, profile, vacuous = false, false, false, {}, c.profile:gsub("_", " "), c.case:find("pagesoff") ~= nil
	settings, order = Page()
	Login({}, nil, nil, true)
	-- (The player's own before: every box the other way, CineMode off.)
	Cine(false)
	Set(c.want ~= "on")
	Run(1)
	local out = {}
	for _, step in ipairs(steps[c.case]) do
		if step == "set" then Set(c.want == "on", c.want == "npcquest" and 1 or nil)
		elseif type(step) == "string" then out[#out + 1] = step:sub(7) .. ": " .. Check(step:sub(7), c.case)
		else step() end
	end
	return table.concat(out, " | ")
end
if kit then
	-- The kit test: its asks answered, its log printed, the options compared.
	profile = profiles[1]:gsub("_", " ")
	settings, order = Page()
	local db
	if account then
		realLoad(account)()
		db, CinematicDB = CinematicDB, nil
		profile = nil
	end
	Hook = function()
		Settings = Settings or {}
		Settings.GetSetting = function(variable) return settings[variable] end
		wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end return t end
		for _, step in ipairs(bench.ns.TestKit.Has("platepage").steps) do
			local real = step.run
			step.run = function(r) kit = r return real(r) end
		end
	end
	Login({}, db, nil, not db)
	local all = {}
	for _, cvar in ipairs(order) do all[cvar] = bench.ns.db.savedCVars[cvar] or GetCVar(cvar) end
	for _, cvar in ipairs(NPC) do all[cvar] = bench.ns.db.savedCVars[cvar] or GetCVar(cvar) end
	-- (only=leftover: logged out before the fight ended, so yours go back at the next login, once.)
	if only == "leftover" then
		local yours = { UnitNameOwn = "0", UnitNameNPC = "0", UnitNameInteractiveNPC = "1", nameplateShowFriendlyPlayers = "0",
			nameplateShowOffscreen = "0" }
		Cine(false)
		local extra = {}
		for cvar, value in pairs(yours) do
			extra["yours:" .. cvar] = value
			bench.ns.SetYourCVar(cvar, value == "1" and "0" or "1")
		end
		CinematicDB.platePageTestLater = extra
		for i = 1, 2 do
			Reload()
			Run(6)
			for cvar, value in pairs(yours) do
				local now = bench.ns.db.savedCVars[cvar] or GetCVar(cvar)
				print((now == value) == (i == 1) and "PASS" or "FAIL", "login " .. i, cvar, "yours " .. value, "now " .. tostring(now))
				-- (Changed by hand after it: the next login leaves them.)
				bench.ns.SetYourCVar(cvar, value == "1" and "0" or "1")
			end
		end
		return
	end
	bench.ns.HandleSlash(only and "debug platepage" or "debug platepage full")
	local read, fightAt, done, reload = 0, nil, false, false
	for _ = 1, 3000 do
		Run(0.5)
		local log = CinematicDB.platePageTestLog or {}
		for i = read + 1, #log do
			print(log[i])
			if (log[i]:find("click Reload.", 1, true) or log[i]:find("Click Reload once", 1, true)) then
				-- (only=nofight: the click comes with no fight on, as in run 1.)
				if only ~= "nofight" then Fight(true) inFight = true end
				reload = true
			elseif log[i]:find("Click Reload:", 1, true) then reload = true
			elseif log[i]:find("Attack an enemy and", 1, true) then Fight(true)
			elseif log[i]:find("Finish the fight", 1, true) then fightAt = bench.now end
			if log[i]:find("DONE: ", 1, true) or log[i]:find("STOPPED: ", 1, true) then done = true end
		end
		read = #log
		-- (only=stopinfight: stopped in the fight, so yours go back as it ends.)
		if fightAt and only == "stopinfight" then
			fightAt = nil
			bench.ns.HandleSlash("debug platepage")
			Run(1)
			print("kept for the fight's end: " .. tostring(CinematicDB.platePageTestLater ~= nil))
			inFight = false
			Fight(false)
			Run(2)
			print("said: " .. tostring(CinematicDB.platePageTestLaterSaid))
			done = true
		end
		if fightAt and bench.now > fightAt + 3 then
			fightAt, inFight = nil, false
			Fight(false)
		end
		if reload then
			reload = false
			kit:SaveResume()
			Reload()
		end
		if done then break end
	end
	Run(5)
	local wrong = {}
	for cvar, was in pairs(all) do
		local now = bench.ns.db.savedCVars[cvar] or GetCVar(cvar)
		if now ~= was then wrong[#wrong + 1] = cvar .. " " .. tostring(now) .. " was " .. tostring(was) end
	end
	print((done and "PASS" or "FAIL") .. " the kit test ran to its end")
	print((#wrong == 0 and "PASS" or "FAIL") .. " every option back as it was " .. table.concat(wrong, ", "))
	return
end
dofile("Tools/offline/matrix.lua").Run({ name = "panel-page", fixed = { client = client },
	dims = { { "profile", profiles }, { "want", { "off", "npcquest", "on" } }, { "case", names } }, cell = Cell })
print(unexpected == 0 and "PASS nothing comes back that the click changed" or ("FAIL " .. unexpected .. " checks with something back"))
if unexpected > 0 then os.exit(1) end
-- luacheck: pop
