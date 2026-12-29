-- /cine debug cinetext: what CineMode does to the game's floating combat text
-- and Damage Meter settings (support case 2026-12-17: a player says combat
-- text and the Damage Meter "turn themselves off in CineMode, on when it's
-- off, sometimes the other way around"). Hands off, about 1 minute; out of a
-- fight. (Till 2026-12-28 CineMode's own Hide combat text wrote it too; that's
-- gone, and its steps.) A kit test (Dev/TestKit.lua), its steps:
--   row         Text on You on, its Show in row not Always: whether the game's
--               text setting flips with CineMode (logged); the Damage Meter
--               setting never changes (PASS/FAIL)
--   hold        Text on You on, Always: the setting stays put in CineMode and
--               out, an outside writer too (PASS/FAIL)
--   back        your settings and game values put back (PASS/FAIL)
-- Every step logs the values of enableFloatingCombatText, the damage numbers,
-- damageMeterEnabled and the DamageMeter frame's shown / alpha at each point.
-- Into CinematicDB.cineTextLog (the kit's). Dev copy only.
local _, ns = ...

local TEXT = { "enableFloatingCombatText", "floatingCombatTextCombatDamage", "floatingCombatTextCombatDamage_v2" }
local METER = "damageMeterEnabled"
local NIL = "<nil>"
local started -- { cvar = value } at the start of the run
local keptCVars = {} -- ["cvar:name"] = value, the same the kit keeps

local function CVar(name)
	local ok, value = pcall(GetCVar, name)
	return ok and value or nil
end

local function Frame()
	local f = rawget(_G, "DamageMeter")
	if not f then return "no DamageMeter frame" end
	local ok, shown, alpha = pcall(function() return f:IsShown(), f:GetAlpha() end)
	if not ok then return "frame unreadable" end
	return ("frame shown %s alpha %s"):format(tostring(shown), ns.TestSteps.Show(alpha))
end

local function State()
	local parts = {}
	for _, cvar in ipairs(TEXT) do
		if CVar(cvar) ~= nil then parts[#parts + 1] = cvar .. "=" .. tostring(CVar(cvar)) end
	end
	parts[#parts + 1] = METER .. "=" .. tostring(CVar(METER))
	parts[#parts + 1] = Frame()
	return table.concat(parts, " ")
end

local function Start(r)
	if started then return true end
	started = {}
	for _, cvar in ipairs(TEXT) do started[cvar] = CVar(cvar) end
	started[METER] = CVar(METER)
	r:Log(("start: %s (game %s), in a fight %s, selfTextBy %s"):format(
		ns.isRetail and "retail" or "Forever", tostring((select(4, GetBuildInfo()))), tostring(InCombatLockdown()),
		tostring(ns.db.selfTextBy)))
	if InCombatLockdown() then
		r:Skip("in a fight: the combat text setting is the fight's")
		started = nil
		return false
	end
	-- (The game's text on to begin with: with it off CineMode has nothing to turn off.)
	for _, cvar in ipairs(TEXT) do
		if started[cvar] ~= nil then keptCVars["cvar:" .. cvar] = started[cvar]; r:Keep("cvar:" .. cvar, started[cvar]) end
	end
	keptCVars["cvar:" .. METER] = started[METER] or NIL
	r:Keep("cvar:" .. METER, started[METER] or NIL)
	SetCVar("enableFloatingCombatText", "1")
	r:Log("as it was: " .. State())
	return true
end

-- The text setting over secs, every change logged. Returns its last value and
-- how many times it changed.
local function Watch(r, label, secs)
	local last, changes = State(), 0
	r:Log(label .. " at once: " .. last)
	for _ = 1, secs * 2 do
		r:Sleep(0.5)
		local now = State()
		if now ~= last then
			changes = changes + 1
			r:Log(label .. " changed: " .. now)
			last = now
		end
	end
	return changes
end

local function MeterSame()
	return CVar(METER) == started[METER]
end

-- Why the text setting is or isn't held: every gate the write goes through.
local function Why(r, label)
	local function Safe(fn, ...)
		local ok, a1 = pcall(fn, ...)
		return ok and tostring(a1) or ("error " .. tostring(a1))
	end
	local db = ns.db
	r:Log(("%s why: CineMode=%s lastCinematic=%s lingering=%s fight=%s suspended=%s"):format(
		label, Safe(ns.IsCineModeOn), tostring(ns.lastCinematic), Safe(ns.FightLingering or function() return "none" end),
		tostring(InCombatLockdown()), Safe(ns.IsSuspended or function() return "none" end)))
	for _, cvar in ipairs(TEXT) do
		if CVar(cvar) ~= nil then
			local holder = ns.CVarHolder and ns.CVarHolder(cvar)
			r:Log(("%s why: %s leftAlone=%s saved=%s held=%s holder=%s holds=%s active=%s"):format(label, cvar,
				tostring((db.cvarsLeftAlone or {})[cvar]), tostring((db.savedCVars or {})[cvar]),
				Safe(ns.IsCVarHeld, cvar), holder and tostring(holder.label) or "none",
				holder and tostring(holder.holds) or "-", holder and tostring(holder.active) or "-"))
		end
	end
end

-- How many put-back lines the log gained since index from.
local function PutBacks(from)
	local n = 0
	for i = from + 1, #(ns.db.log or {}) do
		local line = ns.db.log[i]
		if type(line) == "string" and line:find("enableFloatingCombatText", 1, true) and line:find("put back", 1, true) then n = n + 1 end
	end
	return n
end

-- An outside writer, as another addon or the game's own options make one: the
-- player's text setting written to "0" once a second for secs, each read logged.
local function OutsideWriter(r, label, secs)
	local from = #(ns.db.log or {})
	for i = 1, secs do
		pcall(SetCVar, "enableFloatingCombatText", "0")
		r:Sleep(0.5)
		r:Log(("%s writer %d/%d, 0.5 s after the write: enableFloatingCombatText=%s"):format(label, i, secs,
			tostring(CVar("enableFloatingCombatText"))))
		r:Sleep(0.5)
	end
	r:Sleep(3)
	local n = PutBacks(from)
	r:Log(("%s: %d put-back line(s) in the log, setting now %s"):format(label, n, tostring(CVar("enableFloatingCombatText"))))
	return n
end

local function PutBackCVars(kept)
	local n = 0
	for key, value in pairs(kept or {}) do
		local cvar = type(key) == "string" and key:match("^cvar:(.+)$")
		if cvar and value ~= NIL then
			pcall(SetCVar, cvar, value)
			n = n + 1
		end
	end
	return n
end

ns.TestKit.Define({
	name = "cinetext",
	key = "cineText",
	title = "CineMode and combat text",
	about = "the game's combat text and Damage Meter settings in CineMode and out, with Text on You on",
	gamepad = false,
	cineMode = true, -- (the steps turn it on and off themselves)
	settings = { "styleGeneral", "selfTextStyle", "selfTextBy", "selfTextAlways" },
	cvars = { "enableFloatingCombatText", "floatingCombatTextCombatDamage", "floatingCombatTextCombatDamage_v2", "damageMeterEnabled" },
	files = { "Effects.lua", "Style/SelfTextStyle.lua", "Core.lua" },
	putBack = function(extra)
		started = nil
		return ("%d game setting(s) put back"):format(PutBackCVars(extra))
	end,
	finish = function() started = nil end,
	steps = {
		{ key = "row", title = "Text on You on, its Show in row not Always: in CineMode and out", handsOff = true, seconds = 25, run = function(r)
			if not Start(r) then return end
			-- (The one other path that writes the game's text with CineMode: the page
			-- holds it on only while its Show in row shows it, Style/SelfTextStyle.lua:209.)
			if not ns.TestSteps.Cine(r, false) then return end
			local switch = "selfTextStyle"
			while switch do
				r:Set(switch, true)
				switch = ns.PageSwitchOf(switch)
			end
			r:Set("selfTextBy", "ours")
			r:Set("selfTextAlways", false)
			SetCVar("enableFloatingCombatText", "0") -- (the player's own: off, so a hold shows as 1)
			r:Sleep(3)
			r:Log("row: out of CineMode: " .. State() .. " (the row shows now: " .. tostring(ns.RowOnNow(ns.SELF_TEXT_ROW, false, true)) .. ")")
			if not ns.TestSteps.Cine(r, true) then return end
			r:Log("row: CineMode on: " .. State() .. " (the row shows now: " .. tostring(ns.RowOnNow(ns.SELF_TEXT_ROW, false, true)) .. ")")
			Watch(r, "row in CineMode", 4)
			local inCine = CVar("enableFloatingCombatText")
			if not ns.TestSteps.Cine(r, false) then return end
			Watch(r, "row out of CineMode", 4)
			local out = CVar("enableFloatingCombatText")
			r:Log(("row: enableFloatingCombatText out of CineMode %s, in CineMode %s: %s"):format(tostring(out), tostring(inCine),
				out ~= inCine and "IT FLIPS WITH CineMode" or "no flip"))
			r:Verdict(MeterSame(), "row: the Damage Meter setting unchanged (" .. tostring(CVar(METER)) .. ")")
		end },
		{ key = "hold", title = "Text on You on, Always: CineMode in and out, an outside writer", handsOff = true, seconds = 70, run = function(r)
			if not Start(r) then return end
			if not ns.TestSteps.Cine(r, false) then return end
			local switch = "selfTextStyle"
			while switch do
				r:Set(switch, true)
				switch = ns.PageSwitchOf(switch)
			end
			r:Set("selfTextBy", "ours")
			r:Set("selfTextAlways", true)
			r:Sleep(3)
			r:Log("hold: out of CineMode: " .. State())
			if not ns.TestSteps.Cine(r, true) then return end
			Why(r, "hold")
			local fromA = #(ns.db.log or {})
			local changes = Watch(r, "hold in CineMode, no outside writer", 12)
			local quiet = CVar("enableFloatingCombatText")
			r:Verdict(changes == 0, ("hold: no outside writer: the text setting stayed put in CineMode (%d change(s), now %s, %d put-back line(s))")
				:format(changes, tostring(quiet), PutBacks(fromA)))
			local n = OutsideWriter(r, "hold in CineMode", 8)
			local after = CVar("enableFloatingCombatText")
			r:Verdict(after == quiet, ("hold: after 8 outside writes of 0 the setting is what it was (%s, was %s, %d put-back line(s))")
				:format(tostring(after), tostring(quiet), n))
			if not ns.TestSteps.Cine(r, false) then return end
			Watch(r, "hold out of CineMode", 6)
			local out = CVar("enableFloatingCombatText")
			r:Log("hold: out of CineMode: " .. State())
			local m = OutsideWriter(r, "hold out of CineMode", 8)
			local after2 = CVar("enableFloatingCombatText")
			r:Verdict(after2 == out, ("hold: out of CineMode, after 8 outside writes of 0 the setting is what it was (%s, was %s, %d put-back line(s))")
				:format(tostring(after2), tostring(out), m))
		end },
		{ key = "back", title = "your settings back", handsOff = true, seconds = 3, run = function(r)
			if not started then return r:Skip("nothing started") end
			r:Log(("put back %d game setting(s)"):format(PutBackCVars(keptCVars)))
			r:Sleep(1.5)
			r:Log("after putting back: " .. State())
			for cvar, value in pairs(started) do
				if value ~= nil then
					r:Verdict(CVar(cvar) == value, cvar .. " as at the start (" .. tostring(value) .. ", is " .. tostring(CVar(cvar)) .. ")")
				end
			end
		end },
	},
})
