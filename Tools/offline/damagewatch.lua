-- The dev copy's watch on the game's Damage tick (Dev/DamageWatch.lua),
-- offline, Lua 5.1 via Tools/offline/run.py:
--   python -I Tools/offline/run.py Tools/offline/damagewatch.lua [forever|retail] < /dev/null
-- Logs in with Damage off where this account left it on (another account's
-- addon), then changes it as an addon, the game's options, a /run, the
-- console and Cinematic itself do, and logs out held and not held.
-- Says PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local DAMAGE = "floatingCombatTextCombatDamage_v2"
local cvars = { [DAMAGE] = "0", Sound_MusicVolume = "1", Sound_EnableMusic = "1", someOtherSetting = "1" }
local ADDON = 'Interface/AddOns/Blizzard_SharedXMLBase/CvarUtil.lua:13: in function <x>\n'
	.. '[string "@Interface/AddOns/MikScrollingBattleText_Forever/Configuration/MSBTProfiles.lua"]:208: in function <y>'
local OPTIONS = 'Interface/AddOns/Blizzard_SharedXMLBase/CvarUtil.lua:13: in function <x>\n'
	.. 'Interface/AddOns/Blizzard_SettingsDefinitions_Frame/Mainline/CombatOverrides.lua:160: in function <y>'
local OURS = "Interface/AddOns/CinematicDev/Core.lua:4746: in function 'WriteCVar'"
local stack, stacksRead, timers, printed = OURS, 0, {}, {}
local handler

local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	CinematicDB = { damageWatch = { value = "1", at = "2026-12-26 11:36" } }
	C_CVar = {
		SetCVar = function(name, value)
			for key in pairs(cvars) do if key:lower() == name:lower() then cvars[key] = tostring(value) end end
		end,
		GetCVar = function(name) return cvars[name] end,
	}
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetCVar = function(name) return cvars[name] end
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
	debugstack = function() stacksRead = stacksRead + 1 return stack end
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	local print0 = print
	print = function(text, ...)
		if tostring(text):find("Cinematic:|r Damage (Text on Target)", 1, true) then printed[#printed + 1] = text return end
		return print0(text, ...)
	end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
for _, frame in ipairs(wow.frames) do
	local fn = frame._scripts and frame._scripts.OnEvent
	if fn and debug.getinfo(fn, "S").source:find("DamageWatch", 1, true) then handler = fn end
end
local function RunTimers()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do fn() end
end
local store = CinematicDB.damageWatch
local function Last() return store.history[#store.history] or "" end
local function Has(text) return Last():find(text, 1, true) ~= nil end

Check("login: one chat line", #printed == 1, #printed)
Check("login: says off, was on, when, none loaded", printed[1] and printed[1]:find("is off, it was on", 1, true)
	and printed[1]:find("2026-12-26 11:36", 1, true) and printed[1]:find("loaded: none", 1, true))
Check("login: in the history", store.history[1] and store.history[1]:find("is off", 1, true))

RunTimers()
local count, stacks = #store.history, stacksRead
SetCVar(DAMAGE, "0")
handler(nil, "CVAR_UPDATE", "someOtherSetting")
Check("the same value written again: nothing noted", #store.history == count and #timers == 0)
Check("... and no stack of ours read", stacksRead - stacks <= 2, stacksRead - stacks)

stack = OPTIONS
SetCVar(DAMAGE, "1")
Check("your tick: one line, the game's options", #store.history == count + 1 and Has("off -> on by the game's")
	and Has("CombatOverrides.lua:160"), Last())
stack = ADDON
C_CVar.SetCVar(DAMAGE:lower(), "0")
Check("an addon, lower-case name: named", #store.history == count + 2
	and Has("on -> off by MikScrollingBattleText_Forever/Configuration/MSBTProfiles.lua:208"), Last())
stack = '[string "/run SetCVar()"]:1: in main chunk'
SetCVar(DAMAGE, "1")
Check("a /run: said so", Has("off -> on by a /run"), Last())
stack = OURS
SetCVar(DAMAGE, "0")
Check("Cinematic: named", Has("on -> off by CinematicDev/Core.lua:4746"), Last())
count = #store.history
cvars[DAMAGE] = "1"
handler(nil, "CVAR_UPDATE", DAMAGE)
Check("the console: waits a frame", #store.history == count)
RunTimers()
Check("the console: then noted", #store.history == count + 1 and Has("no addon seen"), Last())
-- The event inside SetCVar, before the hook: the hook's name wins, once.
count, stack = #store.history, ADDON
cvars[DAMAGE] = "0"
handler(nil, "CVAR_UPDATE", DAMAGE)
SetCVar(DAMAGE, "0")
RunTimers()
Check("event before the hook: one line, the addon's", #store.history == count + 1 and Has("MSBTProfiles"), Last())

handler(nil, "PLAYER_LOGOUT")
Check("logout, not held: the live value", store.value == "0" and store.at ~= "2026-12-26 11:36", store.value)
ns.db.savedCVars[DAMAGE] = "1"
handler(nil, "PLAYER_LOGOUT")
Check("logout, held by ours: yours", store.value == "1", store.value)
-- Next login, as it was left: silent. (atLoad 0, yours saved 1, left 1.)
count = #store.history
handler(nil, "PLAYER_LOGIN")
Check("login as it was left: silent", #printed == 1 and #store.history == count)
ns.db.savedCVars[DAMAGE] = nil
store.value = nil
handler(nil, "PLAYER_LOGIN")
Check("first login ever: silent", #printed == 1)
for i = 1, 130 do SetCVar(DAMAGE, i % 2) end
Check("the history stops at 100", #store.history == 100, #store.history)
print(fails == 0 and "all passed" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
