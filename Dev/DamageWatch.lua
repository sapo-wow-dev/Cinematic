-- Who changes the game's Damage tick (Options > Combat > Text on Target)?
-- The user, 2026-12-26: "i swear this happens all the time". The game keeps
-- it in Config.wtf, shared by every account on the PC, so another account's
-- addon can turn it off (MikScrollingBattleText does as it loads, and never
-- puts it back). Always on, dev copy only; it changes nothing itself.
--   login   a chat line when Damage isn't as this account last left it, with
--           the combat text addons loaded now
--   change  each change while you play: old and new value and who made it,
--           in the log (cvar:) and in CinematicDB.damageWatch.history, the
--           last KEEP of them (the log itself is trimmed after some hours)
-- Loaded near the top of CinematicDev.toc, before anything of ours holds it.
-- Cost: one name compared per setting written; the stack is read only when
-- Damage itself changed. Test: Tools/offline/damagewatch.lua.
local ADDON_NAME, ns = ...

local KEEP = 100
-- (Every installed addon found writing it, 2026-12-26.)
local WRITERS = { "MikScrollingBattleText_Forever", "MikScrollingBattleText", "BattleTextForever", "ForeverCombatStyle",
	"DaylightUI", "EnhanceQoL", "EllesmereUI" }

local function Read(name)
	local ok, value = pcall(GetCVar, name)
	return ok and value or nil
end
local DAMAGE = Read("floatingCombatTextCombatDamage_v2") ~= nil and "floatingCombatTextCombatDamage_v2"
	or "floatingCombatTextCombatDamage"
local LOWER, LENGTH = DAMAGE:lower(), #DAMAGE
local last = Read(DAMAGE)
if last == nil then return end -- (a client without it)
local atLoad = last

local function Word(value) return tonumber(value) == 0 and "off" or "on" end
local function Store()
	local db = ns.db or _G.CinematicDB
	if type(db) ~= "table" then return nil end
	if type(db.damageWatch) ~= "table" then db.damageWatch = {} end
	local store = db.damageWatch
	store.history = store.history or {}
	return store
end
local function Note(text)
	ns.Log("cvar", "Damage watch: " .. text)
	local store = Store()
	if not store then return end
	local history = store.history
	history[#history + 1] = date("%Y-%m-%d %H:%M:%S") .. " " .. (UnitName("player") or "?") .. ": " .. text
	while #history > KEEP do table.remove(history, 1) end
end

-- The first addon file in the stack, else the game's own file, else code run
-- as text (a /run, a macro).
local function Who()
	local games
	for line in (ns.Stack or debugstack)(3, 40, 10):gmatch("[^\n]+") do
		local file, at = line:gsub("\\", "/"):match("AddOns/([^%]\":]+%.%a+)[%]\"]*:(%d+)")
		if file and file ~= ADDON_NAME .. "/Dev/DamageWatch.lua" and not file:find("/CvarUtil%.lua$") then
			if not file:find("^Blizzard_") then return file .. ":" .. at end
			games = games or ("the game's " .. file .. ":" .. at)
		end
	end
	return games or "a /run, a macro or other code with no file"
end

local function Changed(who)
	local now = Read(DAMAGE)
	if now == nil or now == last then return end
	local was = last
	last = now
	Note(("%s -> %s by %s"):format(Word(was), Word(now), who or Who()))
end
local function Ours(name)
	return name == DAMAGE or (type(name) == "string" and #name == LENGTH and name:lower() == LOWER)
end
local function OnSet(name)
	if Ours(name) then Changed() end
end
if C_CVar and C_CVar.SetCVar then hooksecurefunc(C_CVar, "SetCVar", OnSet) end
hooksecurefunc("SetCVar", OnSet)

-- At login: against what this account last left.
local function AtLogin()
	local store = Store()
	if not store then return end
	-- (Ours still held it as the last session was cut short: yours is the saved one.)
	local saved = ns.db and ns.db.savedCVars and ns.db.savedCVars[DAMAGE]
	local start = saved or atLoad
	if store.value == nil or Word(store.value) == Word(start) then return end
	local loaded = {}
	for _, name in ipairs(WRITERS) do
		if ns.AddonUp(name) then loaded[#loaded + 1] = name end
	end
	local text = ("Damage (Text on Target) is %s, it was %s when this account last logged out (%s). Combat text addons loaded: %s."):format(
		Word(start), Word(store.value), store.at or "?", #loaded > 0 and table.concat(loaded, ", ") or "none")
	Note(text)
	ns.Print(text)
end

local function Late() Changed("no addon seen (the console or the game itself)") end
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("CVAR_UPDATE")
events:SetScript("OnEvent", function(_, event, name)
	if event == "CVAR_UPDATE" then
		-- (It can come inside SetCVar, before the hook that knows who: a frame
		-- later, only what no hook saw is left.)
		if Ours(name) and Read(DAMAGE) ~= last then C_Timer.After(0, Late) end
	elseif event == "PLAYER_LOGIN" then
		ns.Guard(AtLogin)
	else
		-- (Before Core.lua's own logout: held by ours, yours is still the saved one.)
		local store = Store()
		if not store then return end
		store.value = ns.db and ns.db.savedCVars and ns.db.savedCVars[DAMAGE] or Read(DAMAGE)
		store.at = date("%Y-%m-%d %H:%M")
	end
end)
