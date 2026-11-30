-- /cine debug ctkeep: Combat Text Style keeps the game's damage numbers as
-- its Your damage row says (2026-11-20: a reset of the game's options turned
-- Text on Target > Damage back on, and Cinematic let it be). Hands off, about
-- 10 s; CineMode off meanwhile (the kit's); everything put back as it was at
-- the end. A kit test (Dev/TestKit.lua), its steps:
--   1 held     the page and its switches on, Your damage Cinematic's: the
--              game's damage settings 0 and held (PASS/FAIL)
--   2 reset    the game's own Damage setting turned on, as its options' reset
--              does (its settings object, else SetCVar): back to 0 within a
--              second, still held, logged (PASS/FAIL)
--   3 game's   Your damage set to Game's: on; turned off from outside, back on
--              (PASS/FAIL)
--   4 back     your settings back: the game's damage settings as they were at
--              the start (PASS/FAIL)
-- Into CinematicDB.combatTextKeepLog (the kit's). Dev copy only.
local _, ns = ...

local CVARS = { "floatingCombatTextCombatDamage", "floatingCombatTextCombatDamage_v2" }
local WAIT = 1.5
local NIL = "<nil>" -- (the kit's mark for a kept nil)
local run -- { cvars, kept, leftAlone, start, logFrom }

local function CVar(name)
	local ok, value = pcall(GetCVar, name)
	return ok and value or nil
end
local function Present()
	local list = {}
	for _, cvar in ipairs(CVARS) do
		if CVar(cvar) ~= nil then list[#list + 1] = cvar end
	end
	return list
end
local function State(r, label)
	local parts = {}
	for _, cvar in ipairs(run.cvars) do
		parts[#parts + 1] = ("%s=%s held %s saved %s leftAlone %s"):format(cvar, tostring(CVar(cvar)),
			tostring(ns.IsCVarHeld(cvar)), tostring(ns.db.savedCVars[cvar]), tostring(ns.db.cvarsLeftAlone[cvar]))
	end
	r:Log(("%s: page on %s, your damage by %s | %s"):format(label, tostring(ns.StyleOn("combatTextStyle")),
		tostring(ns.CombatTextBy and ns.CombatTextBy("damage")), table.concat(parts, " | ")))
end
local function All(value, held)
	for _, cvar in ipairs(run.cvars) do
		local now = CVar(cvar)
		if not (now == value or tonumber(now) == tonumber(value)) then return false end
		if held ~= nil and ns.IsCVarHeld(cvar) ~= held then return false end
	end
	return true
end
local function LogHas(text, from)
	for i = from + 1, #(ns.db.log or {}) do
		local line = ns.db.log[i]
		if type(line) == "string" and line:find(text, 1, true) then return true end
	end
	return false
end

-- An outside write, as the game's options make it: through the game's own
-- setting object where it has one for this setting (its reset's path), else
-- SetCVar. Says which.
local function OutsideWrite(cvar, on)
	local setting = Settings and Settings.GetSetting and select(2, pcall(Settings.GetSetting, cvar))
	if type(setting) == "table" and setting.SetValue then
		local current = setting.GetValue and select(2, pcall(setting.GetValue, setting))
		local value = on
		if type(current) == "number" or type(current) == "string" then value = on and 1 or 0 end
		if pcall(setting.SetValue, setting, value) then return "the game's setting object" end
	end
	SetCVar(cvar, on and "1" or "0")
	return "SetCVar"
end

-- Your settings back as they were (kept: { key = value or NIL }, leftAlone:
-- { cvar = true/false }), then the page's refresh. Step 4's, and the kit's
-- putBack for a run cut short.
local function PutBack(kept, leftAlone)
	local n = 0
	for key, value in pairs(kept or {}) do
		if value == NIL then value = nil end
		ns.db[key] = value
		n = n + 1
	end
	for cvar, value in pairs(leftAlone or {}) do
		if value == true then ns.KeepYourCVar(cvar) end
	end
	if ns.RefreshCombatTextStyle then ns.RefreshCombatTextStyle() end
	return n
end

-- Before a step that needs the run: the damage settings this client has,
-- their values at the start. Nil when the client has none.
local function Ready(r)
	if run ~= nil then return run end -- (false: tried this run, nothing to test)
	local cvars = Present()
	r:Log(("start: %s (game %s), in a fight %s"):format(ns.isRetail and "retail" or "Forever",
		tostring((select(4, GetBuildInfo()))), tostring(InCombatLockdown())))
	if #cvars == 0 then
		run = false
		r:Skip("this client has none of the damage number settings: nothing to test")
		return nil
	end
	run = { cvars = cvars, kept = {}, leftAlone = {}, start = {} }
	for _, cvar in ipairs(cvars) do run.start[cvar] = CVar(cvar) end
	State(r, "as it was")
	return run
end

local function Keep(r, key, value)
	if run.kept[key] == nil then
		-- (As the old run kept it: a setting with no value comes back false.)
		run.kept[key] = ns.db[key] == nil and false or ns.db[key]
		r:Keep("db:" .. key, run.kept[key])
	end
	ns.db[key] = value
end

local function Held(r)
	if not Ready(r) then return end
	-- (The page and every switch above it on: Style switch chain.)
	Keep(r, "styleGeneral", true)
	local switch = "combatTextStyle"
	while switch do
		Keep(r, switch, true)
		switch = ns.PageSwitchOf(switch)
	end
	Keep(r, "combatTextDamageBy", "ours")
	for _, cvar in ipairs(run.cvars) do
		run.leftAlone[cvar] = ns.db.cvarsLeftAlone[cvar] or false
		r:Keep("left:" .. cvar, run.leftAlone[cvar])
		if ns.db.cvarsLeftAlone[cvar] then ns.UseOurCVar(cvar) end
	end
	ns.RefreshCombatTextStyle()
	State(r, "page on, Cinematic's")
	r:Verdict(All("0", true), "the game's damage settings 0 and held")
end

local function Reset(r)
	if not Ready(r) then return end
	local logFrom = #(ns.db.log or {})
	for _, cvar in ipairs(run.cvars) do
		r:Log(("%s turned on through %s"):format(cvar, OutsideWrite(cvar, true)))
	end
	State(r, "right after")
	r:Sleep(WAIT)
	State(r, WAIT .. " s later")
	r:Verdict(All("0", true), "back to 0 and still held")
	r:Verdict(LogHas("(its page holds it): put back to 0", logFrom), "the put-back logged")
end

local function Games(r)
	if not Ready(r) then return end
	Keep(r, "combatTextDamageBy", "game")
	ns.RefreshCombatTextStyle()
	State(r, "Game's")
	r:Verdict(All("1", true), "the game's damage settings on and held")
	for _, cvar in ipairs(run.cvars) do
		r:Log(("%s turned off through %s"):format(cvar, OutsideWrite(cvar, false)))
	end
	r:Sleep(WAIT)
	State(r, WAIT .. " s later")
	r:Verdict(All("1", true), "back on and still held")
end

local function Back(r)
	if not Ready(r) then return end
	local n = PutBack(run.kept, run.leftAlone)
	r:Log(("%d setting(s) put back"):format(n))
	r:Sleep(WAIT)
	State(r, "after putting back")
	local same = true
	for cvar, value in pairs(run.start) do
		if CVar(cvar) ~= value then same = false end
	end
	r:Verdict(same, "the game's damage settings as they were at the start")
end

ns.TestKit.Define({
	name = "ctkeep",
	key = "combatTextKeep",
	title = "Combat text keep",
	about = "Combat Text Style keeps the game's damage numbers through a reset of the game's options",
	settings = { "styleGeneral", "combatTextStyle", "combatTextDamageBy" },
	cvars = CVARS,
	files = { "Style/CombatTextStyle.lua", "Core.lua" },
	-- (A run cut short: what it changed, from the kit's undo.)
	putBack = function(extra)
		local kept, leftAlone = {}, {}
		for key, value in pairs(extra or {}) do
			local setting = type(key) == "string" and key:match("^db:(.+)$")
			local cvar = type(key) == "string" and key:match("^left:(.+)$")
			if setting then kept[setting] = value elseif cvar then leftAlone[cvar] = value end
		end
		run = nil
		local n = PutBack(kept, leftAlone)
		return ("%d Combat Text setting(s) put back"):format(n)
	end,
	finish = function() run = nil end,
	steps = {
		{ key = "held", title = "the page on, Your damage Cinematic's: the game's damage numbers held off",
			handsOff = true, seconds = 1, run = Held },
		{ key = "reset", title = "the game's options reset Damage: put back off", handsOff = true, seconds = 2, run = Reset },
		{ key = "games", title = "Your damage: Game's: on and kept on", handsOff = true, seconds = 2, run = Games },
		{ key = "back", title = "your settings back as at the start", handsOff = true, seconds = 2, run = Back },
	},
})
