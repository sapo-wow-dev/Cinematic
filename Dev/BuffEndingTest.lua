-- /cine debug buffending: Buff running out (UI/BuffEnding.lua), on the test
-- kit, with a real long buff of yours. Waiting for one to run low would take
-- half an hour, so its time is counted as if less were left
-- (ns.buffEndingTest); everything after that is the player's path: the
-- frames pass's own wake, the fade, the icon, the game's word of a recast.
--   1 buff    a buff of 5 minutes or more on you (asks for one if there's none)
--   2 off     the switch off: low, and nothing shows
--   3 due     on: faded with time to go, up at the moment it's due, alone
--   4 lists   only my list: not up; on Always: up; on Never: gone (what the page suggests, too)
--   5 recast  the ONE real action: cast it again, and it goes
-- Log: CinematicDB.buffEndingTestLog. Dev copy only (CinematicDev.toc).
local _, ns = ...
local Steps = ns.TestSteps

local UNDER = 120 -- seconds: the slider's start
local LEAD = 6 -- seconds the buff is faded with time to go before it's due

local function Alpha(name)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.name == name then return Steps.Num(entry.alpha) or 0, true end
	end
	return 0, false
end

-- The buff to use: Thorns (10 minutes, no cooldown) if you know it, else any long one in your spellbook. (The first
-- run took the one with the most left, Well-Rested: a sleeping bag's, an hour's cooldown. The user, 2026-12-28.)
-- (By name the game finds only spells you know.)
local function Castable(name)
	local ok, info = pcall(C_Spell.GetSpellInfo, name)
	return ok and info ~= nil
end
local function Thorns()
	local name = C_Spell.GetSpellName(467)
	return name and Castable(name) and name or nil
end
-- Your buff of 5 minutes or more with a timer that you can cast: the one with the most left.
local function LongBuff(name)
	local best
	name = name or Thorns()
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not ok or not aura then break end
		local lasts, ends = Steps.Num(aura.duration), Steps.Num(aura.expirationTime)
		if lasts and ends and lasts >= 300 and ends - GetTime() > 30 and (name and aura.name == name or not name and Castable(aura.name))
			and (not best or ends > best.ends) then
			best = { name = aura.name, icon = aura.icon, lasts = lasts, ends = ends }
		end
	end
	return best
end

-- The icons drawn now, by picture: the copies with Close the gaps, else the game's own not faded.
local function Drawn()
	local out = {}
	if Alpha("BuffFrame") < 0.05 then return out end
	local holder = ns.buffMirrorHolder
	if holder and holder:IsShown() then
		for _, mirror in ipairs(ns.buffMirrors) do
			if mirror:IsShown() and mirror.source then out[#out + 1] = ns.BuffIconOf(mirror.source) end
		end
		return out
	end
	ns.ForEachBuffIcon(function(button)
		if ns.Flag(button:IsShown()) and (ns.newBuffFadeLevel[button] or 1) > 0 then out[#out + 1] = ns.BuffIconOf(button) end
	end)
	return out
end
local function DrawnLine()
	local out = {}
	for _, icon in ipairs(Drawn()) do out[#out + 1] = Steps.Show(icon) end
	return ("BuffFrame %.2f, DebuffFrame %.2f, held up %s, drawn: %s"):format((Alpha("BuffFrame")), (Alpha("DebuffFrame")),
		tostring(ns.buffEnding.up), #out > 0 and table.concat(out, " ") or "none")
end

-- As if the buff had this many seconds left.
local function LeftIs(buff, seconds)
	ns.buffEndingTest = { icon = buff.icon, shift = buff.ends - GetTime() - seconds }
	ns.BuffEndingAgain()
end

local function Faded(r)
	return r:WaitStable(function() return Alpha("BuffFrame") < 0.02 end, 1, 15)
end

ns.TestKit.Define({
	name = "buffending",
	key = "buffEndingTest",
	cineMode = true,
	title = "Buff running out",
	about = "a long buff comes back alone when it's about to end, and goes when you cast it again",
	needs = "Out of a fight, on a druid (Thorns), or with another buff you can cast on yourself that lasts 5 minutes or more",
	files = { "UI/BuffEnding.lua" },
	settings = { "handleFrames", "handleBuffs", "mouseover", "buffPeek", "debuffPeek", "buffPeekCollapse", "buffEnding",
		"buffEndingSeconds", "buffEndingLongMinutes", "buffEndingAlways", "buffEndingNever" },
	context = function()
		local _, stale, nextAt, upUntil, watching = ns.BuffEndingState()
		return ("watching %s, stale %s, next in %.0f s, up for %.0f s, Always '%s', Never '%s'"):format(tostring(watching), tostring(stale),
			nextAt - GetTime(), upUntil - GetTime(), tostring(ns.db.buffEndingAlways), tostring(ns.db.buffEndingNever))
	end,
	putBack = function(extra)
		ns.buffEndingTest = nil
		ns.BuffEndingAgain()
		if extra.cineOff == "true" and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
			Cinematic_ToggleCineMode()
			return "buff times as they are, CineMode turned off again"
		end
		return "buff times as they are"
	end,
	setup = function(r)
		-- (New buff off: the recast's own peek would hide whether the reminder went.)
		for key, value in pairs({ handleFrames = true, handleBuffs = true, mouseover = true, buffPeek = false,
			debuffPeek = false, buffPeekCollapse = true, buffEnding = false, buffEndingSeconds = UNDER,
			buffEndingLongMinutes = 5, buffEndingAlways = "", buffEndingNever = "" }) do
			r:Set(key, value)
		end
		if ns.IsCineModeOn and not ns.IsCineModeOn() and Cinematic_ToggleCineMode then
			r:Keep("cineOff", "true")
			Cinematic_ToggleCineMode()
		end
	end,
	steps = {
		{ key = "buff", title = "a long buff on you", run = function(r)
			if not Steps.Need(r, "outOfFight") then r:Skip("in a fight") return end
			local buff = LongBuff()
			if not buff then
				r:WaitFor(("Cast %s on yourself"):format(Thorns() or "a buff that lasts 5 minutes or more"), { buttons = { "Can't do it" },
					check = function() return LongBuff() ~= nil end })
				buff = LongBuff()
			end
			r.longBuff = buff
			r:Verdict(buff ~= nil, buff and ("%s: lasts %.0f s, %.0f s left, picture %s"):format(tostring(buff.name), buff.lasts,
				buff.ends - GetTime(), tostring(buff.icon)) or "no long buff found")
		end },
		{ key = "off", title = "switched off: nothing shows",
			proven = "buffending run 1 (q7ee8): faded, nothing watched", run = function(r)
			local buff = r.longBuff
			if not buff then r:Skip("no long buff") return end
			r:Prompt("Hands off: the switch is off, your buffs stay faded (keep the mouse off them)", nil, 6, nil, true)
			if not Faded(r) then r:Fail("the buffs never faded, something else holds them up: " .. DrawnLine()) return end
			LeftIs(buff, 60)
			r:Sleep(3)
			local _, _, _, _, watching = ns.BuffEndingState()
			r:Verdict(Alpha("BuffFrame") < 0.02 and not watching, ("off, 60 s left: %s, watching %s"):format(DrawnLine(),
				tostring(watching)))
		end },
		{ key = "due", title = "on: up when it's due, alone",
			proven = "buffending run 1 (q7ee8): up 0.05 s after it was due, that icon alone (shot)", run = function(r)
			local buff = r.longBuff
			if not buff then r:Skip("no long buff") return end
			r:Prompt("Hands off: " .. tostring(buff.name) .. " comes up on its own in a few seconds", nil, 12, nil, true)
			LeftIs(buff, UNDER + LEAD)
			local due = GetTime() + LEAD
			r:Set("buffEnding", true)
			r:Sleep(LEAD - 2)
			local entries, stale = ns.BuffEndingState()
			local kept = 0
			for _ in pairs(entries) do kept = kept + 1 end
			r:Log(("2 s before: %s; long buffs kept %d, stale %s"):format(DrawnLine(), kept, tostring(stale)))
			r:Verdict(Alpha("BuffFrame") < 0.02, "faded with time to go")
			local held, seen
			local stop = due + 8
			while GetTime() < stop and not seen do
				if ns.buffEnding.up and not held then held = GetTime() end
				if Alpha("BuffFrame") > 0.9 then seen = GetTime() end
				r:Sleep(0.05)
			end
			r:Verdict(held ~= nil and math.abs(held - due) < 0.5, held and ("held up %.2f s after it was due"):format(held - due)
				or "never held up: " .. DrawnLine())
			r:Verdict(seen ~= nil, seen and ("fully up %.2f s after it was due"):format(seen - due) or "never fully up: " .. DrawnLine())
			local drawn = Drawn()
			r:Verdict(#drawn == 1 and drawn[1] == buff.icon and Alpha("DebuffFrame") < 0.05, "just that one: " .. DrawnLine())
			r:Shot("the buff running out", _G.BuffFrame and { behind = _G.BuffFrame } or nil)
		end },
		{ key = "lists", title = "Always and Never", run = function(r)
			local buff = r.longBuff
			if not buff then r:Skip("no long buff") return end
			local function Suggested(always)
				for _, name in ipairs(ns.BuffEndingSuggest(always)) do if name == buff.name then return true end end
				return false
			end
			local function Names(always) return table.concat(ns.BuffEndingSuggest(always), ", ") end
			r:Prompt("Hands off: " .. tostring(buff.name) .. " comes up and goes on its own", nil, 14, nil, true)
			LeftIs(buff, 60)
			r:Set("buffEndingLongMinutes", ns.BUFF_ENDING_ONLY_LIST)
			r:Set("buffEnding", true)
			r:Sleep(3)
			r:Verdict(not ns.buffEnding.up, "only my list, on neither: not up: " .. DrawnLine())
			r:Verdict(Suggested(true) and not Suggested(false), ("suggested for Always (%s), not for Never (%s)"):format(Names(true), Names(false)))
			r:Set("buffEndingAlways", buff.name)
			r:Sleep(2.5)
			r:Verdict(ns.buffEnding.up and Alpha("BuffFrame") > 0.9, "on Always: up: " .. DrawnLine())
			r:Verdict(not Suggested(true), "on Always: not suggested any more")
			r:Set("buffEndingAlways", "")
			r:Set("buffEndingLongMinutes", 5)
			r:Sleep(1)
			r:Verdict(ns.buffEnding.up and Suggested(false), ("counted by its length: up, suggested for Never (%s)"):format(Names(false)))
			r:Set("buffEndingNever", buff.name)
			r:Sleep(3)
			r:Verdict(not ns.buffEnding.up and Alpha("BuffFrame") < 0.05, "on Never: gone: " .. DrawnLine())
			r:Set("buffEndingNever", "")
		end },
		{ key = "recast", title = "cast it again: it goes",
			proven = "buffending run 3 (q5b24): let go at once, faded 1.45 s after the cast", run = function(r)
			local buff = r.longBuff
			if not buff then r:Skip("no long buff") return end
			-- A recast adds the time gone by since the last cast, so that must be more than the 3 s it's put under by.
			-- (q543b, 2026-12-28: a silent wait here left "Cast Thorns" on screen, the user cast it then, and the ask
			-- after it took that for the answer. So: hands off, and the buff read again after every wait.)
			r:Set("buffEnding", true)
			local till, ready = GetTime() + 90, false
			while GetTime() < till and not ready do
				buff = LongBuff(buff.name) or buff
				local wait = 12 - (buff.lasts - (buff.ends - GetTime()))
				if wait > 0 then
					r:Prompt("Hands off, don't cast yet: it asks in a moment", nil, wait + 0.5, nil, true)
					r:Sleep(wait + 0.1)
				else
					LeftIs(buff, UNDER - 3)
					r:Prompt("Hands off, don't cast yet: " .. tostring(buff.name) .. " comes up", nil, 3, nil, true)
					r:Sleep(2.5)
					local now = LongBuff(buff.name)
					ready = now ~= nil and now.ends <= buff.ends + 1
					if not ready then r:Log("cast before it was asked for: waiting again") end
				end
			end
			if not ready then r:Skip("cast again and again before it was asked for") return end
			r:Verdict(ns.buffEnding.up and Alpha("BuffFrame") > 0.9, "up before the recast: " .. DrawnLine())
			local was = buff.ends
			local function Again()
				local again = LongBuff(buff.name)
				return again and again.ends > was + 1 and again or nil
			end
			r:WaitFor("Now cast " .. tostring(buff.name) .. " on yourself again", { buttons = { "Can't do it" },
				check = function() return Again() ~= nil end })
			local again = Again()
			if not again then r:Skip("not cast again: " .. DrawnLine()) return end
			local at, down = GetTime(), nil
			while GetTime() < at + 6 and not down do
				if Alpha("BuffFrame") < 0.05 then down = GetTime() end
				r:Sleep(0.05)
			end
			r:Verdict(not ns.buffEnding.up, ("let go after the recast (%.0f s more on it)"):format(again.ends - was))
			r:Verdict(down ~= nil, down and ("faded %.2f s after the recast"):format(down - at) or "still up: " .. DrawnLine())
		end },
	},
})
