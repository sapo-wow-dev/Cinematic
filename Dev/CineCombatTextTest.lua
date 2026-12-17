-- /cine debug cinetext: what CineMode does to the game's floating combat text
-- and Damage Meter settings (support case 2026-12-17: a player says combat
-- text and the Damage Meter "turn themselves off in CineMode, on when it's
-- off, sometimes the other way around"). Hands off, about 1 minute; out of a
-- fight. A kit test (Dev/TestKit.lua), its steps:
--   1 hide      Hide combat text on, Text on You's page off: the game's combat
--               text setting 0 in CineMode once the Calm Timer is past, back
--               to its start value out of it; the Damage Meter setting never
--               changes (PASS/FAIL)
--   2 both      the same with Text on You's page on (it keeps the game's text
--               on): what the setting does over 6 s of CineMode, every change
--               logged; back to its start value out of CineMode (PASS/FAIL)
--   3 back      your settings and game values put back (PASS/FAIL)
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
	r:Log(("start: %s (game %s), in a fight %s, hideCombatText %s, selfTextBy %s"):format(
		ns.isRetail and "retail" or "Forever", tostring((select(4, GetBuildInfo()))), tostring(InCombatLockdown()),
		tostring(ns.db.hideCombatText), tostring(ns.db.selfTextBy)))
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

-- Why the text setting is or isn't held: every gate the write goes through
-- (run q0c9f, 2026-12-17: Hide combat text on, its page on, CineMode on, and the
-- setting stayed 1).
local function Why(r, label)
	local function Safe(fn, ...)
		local ok, a1 = pcall(fn, ...)
		return ok and tostring(a1) or ("error " .. tostring(a1))
	end
	local db = ns.db
	r:Log(("%s why: Setting(hideCombatText)=%s handleQuality=%s hideCombatText(db)=%s CineMode=%s lastCinematic=%s lingering=%s fight=%s suspended=%s"):format(
		label, Safe(ns.Setting, "hideCombatText"), tostring(db.handleQuality), tostring(db.hideCombatText),
		Safe(ns.IsCineModeOn), tostring(ns.lastCinematic), Safe(ns.FightLingering or function() return "none" end),
		tostring(InCombatLockdown()), Safe(ns.IsSuspended or function() return "none" end)))
	-- (ns.Setting says false for a key whose part is left out, a page switch off,
	-- or Allow outside CineMode: each asked on its own, run qae30: Setting false
	-- with handleQuality and hideCombatText true.)
	r:Log(("%s why: qol loaded=%s loadQoL(db)=%s Setting(handleQuality)=%s Setting(xpLeft)=%s Setting(reloadButton)=%s PageSetting(hideCombatText)=%s left out line=%s"):format(
		label, Safe(ns.ModuleLoaded, "qol"), tostring(db.loadQoL), Safe(ns.Setting, "handleQuality"), Safe(ns.Setting, "xpLeft"),
		Safe(ns.Setting, "reloadButton"), Safe(ns.PageSetting, "hideCombatText"),
		Safe(ns.ModuleLeftOutLine or function() return "none" end, "qol")))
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

local function OneRound(r, label, expectOff)
	if not ns.TestSteps.Cine(r, true) then return end
	r:Log(label .. " CineMode on, settled: " .. State())
	Why(r, label)
	-- (The game's text off for good within the Calm Timer's wait.)
	local changes = Watch(r, label .. " in CineMode", 6)
	r:Log(label .. ": text setting changed " .. changes .. " time(s) in CineMode")
	local inCine = CVar("enableFloatingCombatText")
	r:Verdict(MeterSame(), label .. ": the Damage Meter setting never changed in CineMode (" .. tostring(CVar(METER)) .. ")")
	r:Log(label .. ": enableFloatingCombatText in CineMode = " .. tostring(inCine) .. " (hide combat text asks 0)")
	if expectOff then
		r:Verdict(inCine == "0", label .. ": the game's text off in CineMode (is " .. tostring(inCine) .. ")")
	end
	if not ns.TestSteps.Cine(r, false) then return end
	r:Log(label .. " CineMode off, settled: " .. State())
	Watch(r, label .. " out of CineMode", 4)
	r:Verdict(CVar("enableFloatingCombatText") == "1", label .. ": the game's text back on out of CineMode (is "
		.. tostring(CVar("enableFloatingCombatText")) .. ")")
	r:Verdict(MeterSame(), label .. ": the Damage Meter setting unchanged out of CineMode (" .. tostring(CVar(METER)) .. ")")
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
	about = "CineMode with Hide combat text: the game's combat text and Damage Meter settings, in and out, with Text on You's page off and on",
	gamepad = false,
	cineMode = true, -- (the steps turn it on and off themselves)
	settings = { "handleQuality", "hideCombatText", "styleGeneral", "selfTextStyle", "selfTextBy", "selfTextAlways", "loadQoL" },
	cvars = { "enableFloatingCombatText", "floatingCombatTextCombatDamage", "floatingCombatTextCombatDamage_v2", "damageMeterEnabled" },
	files = { "Effects.lua", "Style/SelfTextStyle.lua", "Core.lua" },
	putBack = function(extra)
		started = nil
		return ("%d game setting(s) put back"):format(PutBackCVars(extra))
	end,
	finish = function() started = nil end,
	steps = {
		{ key = "hide", title = "Hide combat text on, Text on You off: in CineMode and out", handsOff = true, seconds = 25, run = function(r)
			if not Start(r) then return end
			-- (CineMode off first: the settings are read as CineMode comes on, run q8337's
			-- first step set them with it already on and nothing was written.)
			if not ns.TestSteps.Cine(r, false) then return end
			r:Set("handleQuality", true) -- (its page switch: off, the row reads false, q5486)
			r:Set("hideCombatText", true)
			r:Set("selfTextStyle", false)
			-- (A part left out reads every one of its settings false: say so here, once, not as a
			-- FAIL of CineMode. Runs q8337 to q7ecf lost five runs to it.)
			if not ns.Setting("hideCombatText") then
				r:Log("hide only: ns.Setting(hideCombatText) is false: " .. tostring(ns.ModuleLeftOutLine and ns.ModuleLeftOutLine("qol")))
				return r:Skip("Hide combat text reads off here (Quality of Life not loaded, or its page off): CineMode never writes the game's text")
			end
			OneRound(r, "hide only", true)
		end },
		{ key = "both", title = "Hide combat text on, Text on You on: in CineMode and out", handsOff = true, seconds = 25, run = function(r)
			if not Start(r) then return end
			if not ns.TestSteps.Cine(r, false) then return end
			local switch = "selfTextStyle"
			while switch do
				r:Set(switch, true)
				switch = ns.PageSwitchOf(switch)
			end
			r:Set("handleQuality", true) -- (its page switch: off, the row reads false, q5486)
			r:Set("hideCombatText", true)
			r:Set("selfTextBy", "ours")
			r:Sleep(2.5)
			OneRound(r, "hide + Text on You")
		end },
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
			r:Set("hideCombatText", false)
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
		{ key = "load", title = "Quality of Life loaded (a Reload if it isn't)", handsOff = false, seconds = 5, run = function(r)
			if ns.ModuleLoaded("qol") then return r:Log("load: Quality of Life already loaded") end
			r:Log("load: Quality of Life not loaded (loadQoL " .. tostring(ns.db.loadQoL) .. "): turned on for this run, the Reload below loads it")
			r:Set("loadQoL", true)
			r:WaitFor("Reload to load Quality of Life for this test. It goes back to as it was at the end.",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "twohold", title = "Hide combat text + Text on You both on, Quality of Life loaded: CineMode in and out, an outside writer", handsOff = true, seconds = 70, run = function(r)
			if not ns.ModuleLoaded("qol") then
				return r:Skip("Quality of Life still not loaded: " .. tostring(ns.ModuleLeftOutLine and ns.ModuleLeftOutLine("qol")))
			end
			if not Start(r) then return end
			if not ns.TestSteps.Cine(r, false) then return end
			local switch = "selfTextStyle"
			while switch do
				r:Set(switch, true)
				switch = ns.PageSwitchOf(switch)
			end
			r:Set("selfTextBy", "ours")
			r:Set("selfTextAlways", true)
			r:Set("handleQuality", true)
			r:Set("hideCombatText", true)
			r:Sleep(3)
			if not ns.Setting("hideCombatText") then
				return r:Skip("ns.Setting(hideCombatText) still false with Quality of Life loaded")
			end
			r:Log("twohold: out of CineMode, both on: " .. State())
			if not ns.TestSteps.Cine(r, true) then return end
			Why(r, "twohold")
			local fromA = #(ns.db.log or {})
			local changes = Watch(r, "twohold in CineMode, no outside writer", 12)
			local quiet = CVar("enableFloatingCombatText")
			r:Verdict(changes == 0, ("twohold: no outside writer: the text setting stayed put in CineMode (%d change(s), now %s, %d put-back line(s))")
				:format(changes, tostring(quiet), PutBacks(fromA)))
			local n = OutsideWriter(r, "twohold in CineMode", 8)
			local after = CVar("enableFloatingCombatText")
			r:Verdict(after == quiet, ("twohold: after 8 outside writes of 0 the setting is what it was (%s, was %s, %d put-back line(s))")
				:format(tostring(after), tostring(quiet), n))
			if not ns.TestSteps.Cine(r, false) then return end
			Watch(r, "twohold out of CineMode", 6)
			local out = CVar("enableFloatingCombatText")
			r:Log("twohold: out of CineMode: " .. State())
			local m = OutsideWriter(r, "twohold out of CineMode", 8)
			local after2 = CVar("enableFloatingCombatText")
			r:Verdict(after2 == out, ("twohold: out of CineMode, after 8 outside writes of 0 the setting is what it was (%s, was %s, %d put-back line(s))")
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
