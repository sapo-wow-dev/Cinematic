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
--   6 own     hands off: a time of its own for one on Always, shorter and longer than the others'
--   7 gray    hands off: When missing, a gray icon alone, and after your buffs; none for one you have
--   8 group   hands off: none gray for one you have; a group, any one enough, its time, the icon picked
--   9 hand    ONE action if you can: a stone, oil, poison or imbue on your weapon; a gray one without, its picture with
--  10 page    hands off: the lines under Always, opened by clicks (three shots)
--  11 match   ONE action if nothing is on your weapon, then hands off: a battleground's rules forced on, no match needed: gone, what a weapon says then, back by itself;
--             New buff with what's on your weapon (the row's own picture)
--  12 hands   hands off, 15 seconds: a battleground's rules on: your weapon still shows, your buffs don't
--  13 fight   ONE fight and ONE cast in it: a buff due in it comes up, beside your weapon's; cast again it goes, and New
--             buff has it for 3 seconds, not twice. In both: a probe of our own (three pictures by the screen's middle),
--             whether a picture in the timer's text can hide by itself above a time (a friend's recast)
--  14 friend  ONE fight and ONE cast in it: your cast taken for a friend's; the game takes the icon off, and brings it back
--             8 s later, as its time is under what it's shown at. Your weapon's enchant beside it all along.
--  15 look    ONE hit on something: both icons the same size, your weapon with its enchant's own picture. No cast.
--  16 castable hands off, any class: a buff you can't cast, gray with the switch off, gone with it on; one of yours stays
--  17 castpage hands off: that switch on the page (two shots)
-- (The probe before it, run 5 q233b: Tools/tests/buff-ending.md.)
-- Log: CinematicDB.buffEndingTestLog. Dev copy only (CinematicDev.toc).
local _, ns = ...
local Steps = ns.TestSteps
-- The page's one list (UI/ShowKit.lua's rows), a buff's row in it, and the open one's Remove.
local function BuffList(P)
	local function Find(frame, depth)
		if frame.rows and frame.held then return frame end
		for _, child in ipairs(depth < 30 and { frame:GetChildren() } or {}) do
			local found = Find(child, depth + 1)
			if found then return found end
		end
	end
	return Find(P.content, 0)
end
local function BuffRow(list, name)
	for _, row in ipairs(list.rows) do if row:IsShown() and row.item.key == name:lower() then return row end end
end
local function ListLink(list)
	for _, part in ipairs(list.held.parts) do if part.frame.link then return part.frame.link end end
end

local function IsSecret(value) return issecretvalue and issecretvalue(value) or false end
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
local LongBuff
function LongBuff(name, charges)
	local best
	name = name or Thorns()
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not ok or not aura then break end
		local lasts, ends = Steps.Num(aura.duration), Steps.Num(aura.expirationTime)
		-- (Not one with charges: Lightning Shield is used up in a fight.)
		if lasts and ends and (charges or (Steps.Num(aura.applications) or 0) == 0) and lasts >= 300 and ends - GetTime() > 30 and (name and aura.name == name or not name and Castable(aura.name))
			and (not best or ends > best.ends) then
			best = { name = aura.name, icon = aura.icon, spell = aura.spellId, lasts = lasts, ends = ends }
		end
	end
	if not best and not charges then return LongBuff(name, true) end -- (a shield is better than none)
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

-- The probe: the game's display of our own, three pictures of this buff in its timer's text, by a rule each: "always", never
-- ("under 1 s"), and once it's a minute old. Made out of a fight.
local probe
local function Probe(r, spell, lasts)
	if probe or not ns.isForever then return probe end
	probe = { spell = spell, lasts = lasts, frames = {} }
	local ok, problem = pcall(function()
		local picture = ("|T%d:30:30|t"):format(C_Spell.GetSpellTexture(spell))
		for i, under in ipairs({ lasts + 60, 1, lasts - 60 }) do
			local holder = CreateFrame("Frame", nil, UIParent)
			holder:SetSize(60, 40)
			holder:SetPoint("CENTER", (i - 2) * 80, 120)
			local rule = _G.C_StringUtil.CreateNumericRuleFormatter()
			rule:SetBreakpoints({ { threshold = 0, format = picture }, { threshold = under, format = "" } })
			local box = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
			box:SetUnit("player")
			box:AddAuraGroup("one", "HELPFUL", { maxFrameCount = 1, candidateFilters = { includeSpellIDs = { [spell] = true } },
				initializeFrame = function(button)
					button:SetSize(40, 40)
					button:EnableMouse(false)
					local text = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
					text:SetPoint("CENTER")
					button:SetDurationText(text, { textFormatter = rule })
				end })
			box:SetPoint("CENTER", holder)
			box:SetEnabled(true)
			probe.frames[i] = holder
		end
	end)
	r:Log(("probe, the picture in the timer's text: %s"):format(ok and "made" or "ERRORS: " .. Steps.Show(problem)))
	probe.ok = ok
	return probe
end
local function ProbeShot(r, when, left)
	if not (probe and probe.ok) then return end
	r:Log(("probe %s: about %.0f of %.0f s left, so left picture shown, middle blank, right %s"):format(when, left, probe.lasts,
		left < probe.lasts - 60 and "shown" or "blank"))
	r:Shot("probe " .. when, { behind = probe.frames })
end
local function ProbeDone()
	for _, frame in ipairs(probe and probe.frames or {}) do frame:Hide() end
	probe = nil
end
-- A long buff on you and something on your weapon, asked for if they aren't there. The buff, or nil.
local function BuffAndWeapon(r)
	local function On() return select(2, pcall(ns.BuffEndingOnWeapon, 16)) == true end
	if not On() then
		r:WaitFor("Cast Rockbiter, or put an oil, stone or poison on your main hand weapon", { buttons = { "Can't do it" }, check = On })
	end
	if not LongBuff() then
		r:WaitFor(("Cast %s on yourself"):format(Thorns() or "a buff that lasts 5 minutes or more (Water Shield)"), { buttons = { "Can't do it" },
			check = function() return LongBuff() ~= nil end })
	end
	return LongBuff(), On()
end
-- What the game's display is asked for in a fight.
local function Asked()
	local s = ns.FightBuffsState and ns.FightBuffsState()
	if not s then return "no display" end
	return ("ending %s, main %s, off %s, new %d, shown %s, failed %s, weapons refused %s, row %.2f, up %s"):format(
		#s.ending > 0 and table.concat(s.ending, " ") or "none", tostring(s.weapons[1]), tostring(s.weapons[2]), #s.entries + #s.procs,
		tostring(s.holder and ns.Flag(s.holder:IsShown())), tostring(s.failed), tostring(s.weaponsOff), (Alpha("BuffFrame")), tostring(ns.buffEnding.up))
end
-- The buff row hidden in a fight whatever this character's Show in says (qe664: its default, In combat, had the whole row up).
local function RowOff(r)
	local rules = {}
	for key, rule in pairs(ns.db.frameRules or {}) do rules[key] = rule end
	rules.buffs = "never"
	r:Set("frameRules", rules)
end
-- Only the game's display on screen: it's up, and every icon of the row itself faded.
local function JustDisplay()
	local s = ns.FightBuffsState()
	local shown, level = 0, 0
	ns.ForEachBuffIcon(function(button)
		if ns.Flag(button:IsShown()) then
			shown = shown + 1
			if (ns.newBuffFadeLevel[button] or 1) > 0 then level = level + 1 end
		end
	end)
	local up = s.holder and ns.Flag(s.holder:IsShown()) and true or false
	return up and level == 0, ("display up %s, %d of the row's %d icons showing"):format(tostring(up), level, shown)
end
local function OnWeaponLine(when)
	local ok, has, left, icon = pcall(ns.BuffEndingOnWeapon, 16)
	return ("%s, your weapon: read %s, on %s, left %s, picture %s"):format(when, tostring(ok), Steps.Show(has), Steps.Show(left), Steps.Show(icon))
end

ns.TestKit.Define({
	name = "buffending",
	key = "buffEndingTest",
	cineMode = true,
	title = "Buff running out",
	about = "a long buff comes back alone when it's about to end, and goes when you cast it again",
	needs = "Out of a fight, near a weak enemy, on a druid (Thorns), or with another buff you can cast on yourself that lasts 5 minutes or more",
	files = { "UI/BuffEnding.lua", "UI/FightBuffs.lua" },
	cvars = { "addonPvPMatchRestrictionsForced", "displayTemporaryEnchantIcon" },
	settings = { "handleFrames", "handleBuffs", "mouseover", "buffPeek", "debuffPeek", "buffPeekCollapse", "buffEnding",
		"buffEndingInFights", "buffEndingCastable", "buffEndingSeconds", "buffEndingLongMinutes", "buffEndingAlways", "buffEndingNever", "buffEndingOwn",
		"buffPeekOnlyNew", "buffPeekTime", "frameRules" },
	context = function()
		local _, stale, nextAt, upUntil, watching = ns.BuffEndingState()
		return ("watching %s, stale %s, next in %.0f s, up for %.0f s, Always '%s', Never '%s'"):format(tostring(watching), tostring(stale),
			nextAt - GetTime(), upUntil - GetTime(), tostring(ns.db.buffEndingAlways), tostring(ns.db.buffEndingNever))
	end,
	putBack = function(extra)
		ns.buffEndingTest = nil
		ProbeDone()
		if extra.match then SetCVar("addonPvPMatchRestrictionsForced", extra.match) end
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
			buffEndingInFights = false, buffEndingCastable = false, buffEndingLongMinutes = 5, buffEndingAlways = "", buffEndingNever = "",
			buffEndingOwn = {} }) do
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
		{ key = "lists", title = "Always and Never",
			proven = "buffending run 4 (q5654): only the list, Always, Never, and what each suggests", run = function(r)
			local buff = r.longBuff
			if not buff then r:Skip("no long buff") return end
			local function Suggested()
				for _, name in ipairs(ns.BuffEndingSuggest()) do if name == buff.name then return true end end
				return false
			end
			r:Prompt("Hands off: " .. tostring(buff.name) .. " comes up and goes on its own", nil, 14, nil, true)
			LeftIs(buff, 60)
			r:Set("buffEndingLongMinutes", ns.BUFF_ENDING_ONLY_LIST)
			r:Set("buffEnding", true)
			r:Sleep(3)
			r:Verdict(not ns.buffEnding.up, "only my list, on neither: not up: " .. DrawnLine())
			r:Verdict(Suggested(), "suggested: " .. table.concat(ns.BuffEndingSuggest(), ", "))
			r:Set("buffEndingAlways", buff.name)
			r:Sleep(2.5)
			r:Verdict(ns.buffEnding.up and Alpha("BuffFrame") > 0.9, "on Always: up: " .. DrawnLine())
			r:Verdict(not Suggested(), "on Always: not suggested any more")
			r:Set("buffEndingAlways", "")
			r:Set("buffEndingLongMinutes", 5)
			r:Sleep(1)
			r:Verdict(ns.buffEnding.up, "counted by its length: up")
			r:Set("buffEndingNever", buff.name)
			r:Sleep(3)
			r:Verdict(not ns.buffEnding.up and Alpha("BuffFrame") < 0.05 and not Suggested(), "on Never: gone, and not suggested: " .. DrawnLine())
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
		{ key = "own", title = "a time of its own",
			proven = "buffending run 6 (qbb54): 80 s left, not up at its own 30 s, up at its own 90 s", run = function(r)
			local buff = r.longBuff and LongBuff(r.longBuff.name) -- (read again: cast since, its end moved)
			if not buff then r:Skip("no long buff") return end
			local key = buff.name:lower()
			r:Prompt("Hands off: " .. tostring(buff.name) .. " comes up and goes on its own", nil, 12, nil, true)
			r:Set("buffEndingLongMinutes", ns.BUFF_ENDING_ONLY_LIST) -- (see step gray)
			r:Set("buffEndingAlways", buff.name)
			r:Set("buffEndingOwn", { [key] = { under = 30 } })
			LeftIs(buff, 80)
			r:Set("buffEnding", true)
			r:Sleep(3)
			r:Verdict(not ns.buffEnding.up and Alpha("BuffFrame") < 0.05, "80 s left, its own 30 s: not up (the others' 2 min would be): " .. DrawnLine())
			r:Set("buffEndingOwn", { [key] = { under = 90 } })
			r:Sleep(2.5)
			r:Verdict(ns.buffEnding.up and Alpha("BuffFrame") > 0.9, "its own 90 s: up: " .. DrawnLine())
			ns.buffEndingTest = nil
			ns.BuffEndingAgain()
			r:Set("buffEndingAlways", "")
			r:Set("buffEndingOwn", {})
		end },
		{ key = "gray", title = "When missing: a gray icon",
			proven = "buffending run 6 (qbb54): alone, in its place with and without Close the gaps, after the whole row (two shots)", run = function(r)
			-- (Battle Shout, or Blessing of Might on a warrior: none of yours, so its picture comes by its spell ID.)
			local id = select(2, UnitClass("player")) == "WARRIOR" and 19740 or 6673
			local name = C_Spell.GetSpellName(id)
			if not name then r:Skip("no name for spell " .. id) return end
			for i = 1, 40 do
				local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
				if not ok or not aura then break end
				if aura.name == name then r:Skip(name .. " is on you") return end
			end
			local function Grays()
				local out = {}
				for _, gray in ipairs(ns.BuffMissingIcons()) do if gray:IsVisible() then out[#out + 1] = gray end end
				return out
			end
			local function PlaceOf(gray)
				for i, button in ipairs(_G.BuffFrame.auraFrames) do if gray and gray.place == button then return i end end
			end
			local function LastBuff()
				local last = 0
				for i, button in ipairs(_G.BuffFrame.auraFrames) do if ns.Flag(button:IsShown()) then last = i end end
				return last
			end
			-- (Only the list: qbb54, a Thorns of yours really ran low in the middle and rightly held the row up.)
			r:Set("buffEndingLongMinutes", ns.BUFF_ENDING_ONLY_LIST)
			r:Prompt("Hands off: a gray " .. name .. " comes up by itself", nil, 20, nil, true)
			r:Set("buffEndingOwn", { [name:lower()] = { missing = true } })
			r:Set("buffEndingAlways", tostring(id))
			r:Set("buffEnding", true)
			r:Sleep(3)
			local gray = Grays()[1]
			r:Verdict(#Grays() == 1 and Steps.Num(gray.picture) == C_Spell.GetSpellTexture(id), "one gray icon, its picture by the ID")
			r:Verdict(Alpha("BuffFrame") > 0.9 and #Drawn() == 0, "up alone, none of your buffs with it: " .. DrawnLine())
			r:Verdict(PlaceOf(gray) == 1, "Close the gaps: at the start of the row, place " .. tostring(PlaceOf(gray)))
			r:Shot("one gray icon at the start of the row", { behind = _G.BuffFrame })
			r:Set("buffPeekCollapse", false)
			r:Sleep(1)
			r:Verdict(PlaceOf(Grays()[1]) == LastBuff() + 1, ("no Close the gaps: place %s, your last buff %d"):format(
				tostring(PlaceOf(Grays()[1])), LastBuff()))
			local rules = {}
			for key, value in pairs(ns.db.frameRules or {}) do rules[key] = value end
			rules.buffs = "always"
			r:Set("frameRules", rules)
			r:Sleep(2)
			r:Verdict(Alpha("BuffFrame") > 0.9 and #Drawn() == LastBuff() and PlaceOf(Grays()[1]) == LastBuff() + 1,
				("the whole row up: %d buffs, then the gray one in place %s"):format(#Drawn(), tostring(PlaceOf(Grays()[1]))))
			r:Shot("your buffs, then the gray icon", { behind = _G.BuffFrame })
			rules = {}
			for key, value in pairs(ns.db.frameRules or {}) do if key ~= "buffs" then rules[key] = value end end
			r:Set("frameRules", rules)
			r:Set("buffPeekCollapse", true)
			local buff = r.longBuff
			if buff then
				r:Set("buffEndingOwn", { [buff.name:lower()] = { missing = true } })
				r:Set("buffEndingAlways", buff.name)
				r:Sleep(3)
				r:Verdict(#Grays() == 0 and not ns.buffEnding.up, ("%s is on you: %d gray icons, the row let go: %s"):format(buff.name, #Grays(), DrawnLine()))
			end
			r:Set("buffEndingAlways", "")
			r:Set("buffEndingOwn", {})
		end },
		{ key = "group", title = "a group: any one is enough",
			proven = "buffending run 7 (q49c6): none for one you have; any one enough, its time, last used, icon picked", run = function(r)
			local buff = r.longBuff and LongBuff(r.longBuff.name)
			if not buff then r:Skip("no long buff") return end
			-- (Two of other classes: none on you, or the step can't tell.)
			local shout, thorns = C_Spell.GetSpellName(6673), C_Spell.GetSpellName(467)
			for i = 1, 40 do
				local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
				if not ok or not aura then break end
				if aura.name == shout then r:Skip(shout .. " is on you") return end
			end
			local key = buff.name:lower()
			local function Grays()
				local out = {}
				for _, gray in ipairs(ns.BuffMissingIcons()) do if gray:IsVisible() then out[#out + 1] = Steps.Num(gray.picture) or "?" end end
				return out
			end
			local function Line() return ("gray: %s; %s"):format(#Grays() > 0 and table.concat(Grays(), " ") or "none", DrawnLine()) end
			r:Prompt("Hands off: gray icons come and go by themselves", nil, 25, nil, true)
			r:Set("buffEndingLongMinutes", ns.BUFF_ENDING_ONLY_LIST) -- (only the list: see step gray)
			r:Set("buffPeekCollapse", true)
			r:Set("buffEndingOwn", { [key] = { missing = true } })
			r:Set("buffEndingAlways", buff.name)
			r:Set("buffEnding", true)
			r:Sleep(3)
			r:Verdict(#Grays() == 0 and not ns.buffEnding.up and Alpha("BuffFrame") < 0.05, buff.name .. " is on you: nothing up, " .. Line())
			r:Set("buffEndingAlways", "6673")
			r:Set("buffEndingOwn", { [shout:lower()] = { missing = true } })
			r:Sleep(2)
			r:Verdict(#Grays() == 1 and Grays()[1] == C_Spell.GetSpellTexture(6673), shout .. " alone: gray, " .. Line())
			r:Set("buffEndingOwn", { [shout:lower()] = { missing = true, under = 90, any = { buff.name } } })
			r:Sleep(3)
			r:Verdict(#Grays() == 0 and not ns.buffEnding.up, shout .. " or " .. buff.name .. ": yours is enough, " .. Line())
			local own = ns.db.buffEndingOwn[shout:lower()]
			r:Verdict(own.last == key and own.icons and own.icons[key] == buff.icon, "the last used and its picture kept: " .. tostring(own.last))
			LeftIs(buff, 80)
			r:Sleep(2)
			r:Verdict(ns.buffEnding.up and Drawn()[1] == buff.icon, "80 s left, the group's 90 s: yours is up, " .. Line())
			ns.buffEndingTest = nil
			ns.BuffEndingAgain()
			r:Set("buffEndingOwn", { [shout:lower()] = { missing = true, any = { thorns }, show = thorns:lower(),
				icons = { [thorns:lower()] = C_Spell.GetSpellTexture(467) } } })
			r:Sleep(2)
			if C_UnitAuras.GetAuraDataBySpellName and C_UnitAuras.GetAuraDataBySpellName("player", thorns, "HELPFUL") then
				r:Log(thorns .. " is on you: the icon picked can't show")
			else
				r:Verdict(#Grays() == 1 and Grays()[1] == C_Spell.GetSpellTexture(467), thorns .. "'s icon picked: gray, " .. Line())
			end
			r:Set("buffEndingAlways", "")
			r:Set("buffEndingOwn", {})
		end },
		{ key = "hand", title = "a weapon on Always", proven = "buffending run 8 (q0736): Rockbiter seen, its picture kept, up at its own time",
			gameOnly = "what the game says is on your weapon", run = function(r)
			-- (q49c6: Rockbiter was on, the weapon glowed, and the first entry said nothing. All of them now, the older call,
			-- your buffs and the buff row's icons, so one look says where an imbue is.)
			local function Now()
				local has, left, icon = ns.BuffEndingOnWeapon(16)
				return has and { left = left, icon = icon } or nil
			end
			local function Say(when)
				local ok, list = pcall(C_Item.GetWeaponEnchantInfo, 0)
				for i, one in pairs(ok and type(list) == "table" and list or {}) do
					r:Log(("%s, entry %s: on %s, kind %s, picture %s, number %s, left %s, charges %s"):format(when, tostring(i),
						Steps.Show(one.hasEnchant), Steps.Show(one.enchantType), Steps.Show(one.enchantIconID), Steps.Show(one.enchantID),
						Steps.Show(one.timeLeft), Steps.Show(one.charges)))
				end
				local has, left, charges, id
				if GetWeaponEnchantInfo then has, left, charges, id = GetWeaponEnchantInfo() end
				r:Log(("%s, the older call: on %s, left %s, charges %s, number %s; the weapon's picture %s, the enchant's own icon %s"):format(when,
					Steps.Show(has), Steps.Show(left), Steps.Show(charges), Steps.Show(id), Steps.Show(GetInventoryItemTexture("player", 16)),
					tostring(GetCVarBool("displayTemporaryEnchantIcon"))))
				local names, row = {}, {}
				for i = 1, 40 do
					local good, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
					if not good or not aura then break end
					names[#names + 1] = Steps.Show(aura.name) .. " " .. Steps.Show(aura.icon)
				end
				ns.ForEachBuffIcon(function(button)
					if ns.Flag(button:IsShown()) then row[#row + 1] = Steps.Show(ns.BuffIconOf(button)) end
				end)
				r:Log(when .. ", your buffs: " .. table.concat(names, ", ") .. "; the row: " .. table.concat(row, " "))
			end
			local function Gray()
				for _, gray in ipairs(ns.BuffMissingIcons()) do if gray:IsVisible() then return Steps.Num(gray.picture) end end
			end
			local hand = ns.BUFF_HANDS[1][2]
			if ns.BuffEndingSuggest()[1] ~= hand then r:Skip("no weapon in your main hand") return end
			r:Pass(hand .. " is suggested")
			r:Set("buffEndingLongMinutes", ns.BUFF_ENDING_ONLY_LIST)
			r:Set("buffEndingAlways", "@main")
			r:Set("buffEndingOwn", { ["@main"] = { missing = true } })
			r:Set("buffEnding", true)
			r:Prompt("Hands off for a moment", nil, 3, nil, true)
			r:Sleep(2.5)
			Say("at the start")
			if not Now() then
				r:Verdict(Gray() == Steps.Num(GetInventoryItemTexture("player", 16)), "nothing on it: gray, the weapon's own picture " .. tostring(Gray()))
				r:Shot("your weapon, gray", { behind = _G.BuffFrame })
				local why, said = r:WaitFor("Cast Rockbiter, or put a stone, oil or poison on your main hand weapon", {
					buttons = { "It's on", "Can't do it" }, check = function() return Now() ~= nil end })
				r:Sleep(1.5)
				Say("after")
				if why == "button" and said == "Can't do it" then r:Skip("nothing to put on the weapon") return end
			end
			local one = Now()
			if not r:Verdict(one ~= nil, "seen on the weapon") then return end
			local own = ns.db.buffEndingOwn["@main"]
			r:Verdict(Gray() == nil, "something on it: no gray icon")
			r:Verdict(own.last ~= nil and own.last == one.icon and own.last ~= GetInventoryItemTexture("player", 16),
				("its own picture kept, not the weapon's: %s"):format(tostring(own.last)))
			-- Its time low, as if: up in color. Then gray with its own picture, as if it were gone.
			r:Set("buffEndingOwn", { ["@main"] = { missing = true, under = 300, last = own.last, seen = own.seen } })
			local entry = ns.BuffEndingState().main
			if r:Verdict(entry ~= nil, "its time is kept") then
				ns.buffEndingTest = { icon = entry.icon, shift = entry.ends - GetTime() - 200 }
				ns.BuffEndingAgain()
				r:Sleep(2)
				r:Verdict(ns.buffEnding.up and Drawn()[1] == entry.icon, "200 s left, its own 5 min: up, " .. DrawnLine())
				r:Shot("what's on your weapon, running out", { behind = _G.BuffFrame })
				ns.buffEndingTest = nil
				ns.BuffEndingAgain()
			end
			r:Verdict(ns.BuffEndingIcon("@main", true) == own.last, "missing, it would be gray with its own picture")
		end },
		{ key = "page", title = "their lines on the page",
			proven = "buffending run 7 (q49c6): three shots, Or and Icon, pictures by spell ID", gameOnly = "the settings window's own layout and pictures", run = function(r)
			r:Prompt("Hands off: the Buffs & Debuffs page opens and closes", nil, 15, nil, true)
			r:Set("buffEnding", true)
			r:Set("buffEndingAlways", "6673, 17")
			local shout, shield = C_Spell.GetSpellName(6673), C_Spell.GetSpellName(17)
			r:Set("buffEndingOwn", { [shout:lower()] = { missing = true }, [shield:lower()] = { under = 15 } })
			ns.OpenOptions("HUD:buffs")
			r:Sleep(1.2)
			local P = ns.showPages["HUD:buffs"]
			if not r:Verdict(ns.PageOnScreen("HUD:buffs") and P.pictureFrame:GetEffectiveAlpha() > 0.9, "the page is on screen, its picture bright") then return end
			local line = P.lineOf.buffending
			if line.list.open ~= line then P.OpenLine("buffending") end
			local list = BuffList(P)
			if not r:Verdict(list ~= nil and #list.rows >= 2, "Your buffs has its two rows") then return end
			for i, name in ipairs({ shout, shield }) do
				BuffRow(list, name).top:Click()
				r:Sleep(0.6)
				r:Verdict(select(1, ns.BuffEndingOpen()) == name:lower(), name .. " opened by a click on its row")
				r:Verdict(Steps.Num(ns.BuffEndingPicture(name)) == C_Spell.GetSpellTexture(i == 1 and 6673 or 17), name .. ": its own picture")
				r:Shot(name .. " opened", { behind = SettingsPanel })
				r:Sleep(0.5)
			end
			ListLink(list):Click()
			r:Sleep(0.4)
			r:Verdict(ns.db.buffEndingAlways == "6673" and ns.db.buffEndingOwn[shield:lower()] == nil, "Remove takes it off, with its time")
			local kept = {}
			for id, name in pairs({ [467] = C_Spell.GetSpellName(467), [17] = shield }) do kept[name:lower()] = C_Spell.GetSpellTexture(id) end
			r:Set("buffEndingOwn", { [shout:lower()] = { missing = true, under = 60, any = { C_Spell.GetSpellName(467), shield },
				show = shield:lower(), icons = kept } })
			BuffRow(list, shout).top:Click()
			P.kit.Refresh()
			P.Layout()
			r:Sleep(0.6)
			r:Verdict(ns.BuffEndingIcon(shout:lower(), true) == C_Spell.GetSpellTexture(17), "a group opened: its gray icon is the one picked")
			r:Shot("a group opened: Any one of, and Gray icon at the third picture", { behind = SettingsPanel })
			ns.TestKit.CloseSettings()
		end },
		{ key = "match", title = "a battleground's rules",
			proven = "buffending run 10 (qb5be): faded 1.24 s after the rules began, back 0.05 s after, New buff with Rockbiter's picture",
			gameOnly = "your buffs: the tryout is always in a fight and has none (buffending.lua kit plays this step)", run = function(r)
			local FORCE = "addonPvPMatchRestrictionsForced"
			local shout = C_Spell.GetSpellName(6673)
			local function Grays()
				local n = 0
				for _, gray in ipairs(ns.BuffMissingIcons()) do if gray:IsVisible() then n = n + 1 end end
				return n
			end
			local function Line() return ("%d gray, hidden %s, stale %s, %s"):format(Grays(), tostring(ns.AurasHidden()),
				tostring(select(2, ns.BuffEndingState())), DrawnLine()) end
			-- (Seconds till it's so, or nil in 8.)
			local function Till(fn)
				local from = GetTime()
				while GetTime() - from < 8 do
					if fn() then return GetTime() - from end
					r:Sleep(0.05)
				end
			end
			local function Weapon(when)
				local ok, list = pcall(C_Item.GetWeaponEnchantInfo, 0)
				if not ok then r:Log(when .. ": the weapon read ERRORS: " .. Steps.Show(list)) return end
				for i, one in pairs(type(list) == "table" and list or {}) do
					r:Log(("%s, entry %s: on %s, kind %s, picture %s, left %s"):format(when, tostring(i), Steps.Show(one.hasEnchant),
						Steps.Show(one.enchantType), Steps.Show(one.enchantIconID), Steps.Show(one.timeLeft)))
				end
				local good, has = pcall(ns.BuffEndingOnWeapon, 16)
				r:Log(("%s, ours: read %s, on %s"):format(when, tostring(good), tostring(has)))
			end
			if ns.AurasHidden() then r:Skip("the game hides your buffs here already") return end
			-- (q47f5: a druid with nothing on the weapon, and the half about weapons went by unasked.)
			if not select(2, pcall(ns.BuffEndingOnWeapon, 16)) then
				r:WaitFor("Put Rockbiter, or an oil, stone or poison, on your main hand weapon", { buttons = { "Can't do it" },
					check = function() return select(2, pcall(ns.BuffEndingOnWeapon, 16)) == true end })
			end
			r:Prompt("Hands off: about 20 seconds", nil, 20, nil, true)
			r:Set("buffEndingLongMinutes", ns.BUFF_ENDING_ONLY_LIST)
			r:Set("buffEndingAlways", "6673")
			r:Set("buffEndingOwn", { [shout:lower()] = { missing = true } })
			r:Set("buffEnding", true)
			r:Sleep(2)
			if not r:Verdict(ns.buffEnding.up and Grays() == 1, shout .. " missing: gray first, " .. Line()) then return end
			Weapon("before")
			r:Keep("match", GetCVar(FORCE) or "0")
			SetCVar(FORCE, "1")
			-- (Each part's own time: q47f5 took 4.0 s in all, with a 1.5 s fade.)
			local from, at = GetTime(), {}
			local function Mark(key, so) if so and not at[key] then at[key] = ("%s %.2f"):format(key, GetTime() - from) at[#at + 1] = at[key] end end
			local gone = Till(function()
				local stale = select(2, ns.BuffEndingState())
				Mark("the game hides", ns.AurasHidden())
				Mark("we know", stale)
				Mark("let go", not ns.buffEnding.up)
				Mark("fading", Alpha("BuffFrame") < 0.95)
				Mark("faded", Alpha("BuffFrame") < 0.02)
				return ns.AurasHidden() and not ns.buffEnding.up and Grays() == 0
			end)
			r:Log("seconds after the rules began: " .. table.concat(at, ", ") .. "; fade out " .. tostring(ns.FadeOutTime()))
			r:Verdict(gone ~= nil, ("the rules on: gone after %s s, "):format(tostring(gone and ("%.2f"):format(gone))) .. Line())
			Weapon("the rules on")
			r:Sleep(4)
			r:Verdict(not ns.buffEnding.up and Grays() == 0, "4 s on: still nothing, " .. Line())
			SetCVar(FORCE, "0")
			local back = Till(function() return ns.buffEnding.up and Grays() == 1 end)
			r:Verdict(back ~= nil and back < 2, ("the rules off: back by itself after %s s, "):format(tostring(back and ("%.2f"):format(back))) .. Line())
			-- New buff with what's on the weapon: started as its own watcher does, with the picture it now looks for.
			local _, has, _, own = pcall(ns.BuffEndingOnWeapon, 16)
			if not has then r:Log("nothing on your weapon: New buff's picture not looked at") return end
			r:Set("buffEnding", false)
			r:Set("buffPeek", true)
			r:Set("buffPeekOnlyNew", true)
			r:Sleep(2)
			local icon = ns.WeaponEnchantIcon(16, own)
			ns.StartBuffPeek(5, { icon }, true)
			r:Sleep(1.5)
			local drawn = Drawn()
			r:Verdict(#drawn == 1 and drawn[1] == icon, ("New buff: just what's on your weapon, %s (the weapon's own is %s), "):format(tostring(icon),
				tostring(GetInventoryItemTexture("player", 16))) .. DrawnLine())
			r:Shot("New buff: what's on your weapon", { behind = _G.BuffFrame })
		end },
		{ key = "hands", title = "a battleground's rules: your weapon shows, your buffs don't",
			proven = "buffending run 12 (qe664): Rockbiter alone 3 s after the rules came on, both back after",
			gameOnly = "your buffs and weapon: the tryout has none (buffending.lua kit plays this step)", run = function(r)
			local FORCE = "addonPvPMatchRestrictionsForced"
			if not ns.isForever then r:Skip("WoW Forever only") return end
			if ns.AurasHidden() then r:Skip("the game hides your buffs here already") return end
			local buff = BuffAndWeapon(r)
			if not buff then r:Skip("no long buff") return end
			r:Prompt("Hands off: about 15 seconds", nil, 15, nil, true)
			r:Set("buffPeekCollapse", true)
			-- (Any time left counts as low, for the weapon and the buff; nothing on the weapon: gray.)
			r:Set("buffEndingAlways", "@main, " .. buff.name)
			r:Set("buffEndingOwn", { ["@main"] = { missing = true, under = 7200 }, [buff.name:lower()] = { under = 7200 } })
			r:Set("buffEnding", true)
			r:Sleep(2.5)
			local has = select(2, pcall(ns.BuffEndingOnWeapon, 16))
			local function Weapon()
				for _, icon in ipairs(Drawn()) do if icon ~= buff.icon then return true end end
				return not has and #ns.buffEnding.missing == 1 and ns.BuffMissingIcons()[1] and ns.BuffMissingIcons()[1]:IsVisible() or false
			end
			local function Buff() for _, icon in ipairs(Drawn()) do if icon == buff.icon then return true end end return false end
			r:Verdict(Weapon() and Buff(), ("before: your weapon (%s) and %s, %s"):format(has and "enchanted" or "bare: gray", buff.name, DrawnLine()))
			r:Keep("match", GetCVar(FORCE) or "0")
			SetCVar(FORCE, "1")
			r:Sleep(3)
			r:Log(OnWeaponLine("the rules on"))
			r:Verdict(ns.AurasHidden() and ns.buffEnding.up and Weapon() and not Buff(), "the rules on: just your weapon, " .. DrawnLine())
			r:Shot("a battleground's rules: your weapon", { behind = _G.BuffFrame })
			SetCVar(FORCE, "0")
			r:Sleep(2.5)
			r:Verdict(Weapon() and Buff(), "the rules off: both again, " .. DrawnLine())
			r:Set("buffEnding", false)
			r:Set("buffEndingAlways", "")
			r:Set("buffEndingOwn", {})
		end },
		{ key = "fight", title = "a fight: up in it, and gone as you cast it again",
			proven = "buffending run 11 (qcc55): Thorns up 0.07 s after it was due, alone; cast again it went, shown once as a new buff",
			gameOnly = "a real fight and its hidden buffs (buffending.lua kit plays this step)", run = function(r)
			if not ns.FightEnding then r:Skip("not on this client") return end
			if not Steps.Need(r, "outOfFight") then r:Skip("in a fight") return end
			local buff = LongBuff()
			if not buff then
				r:WaitFor(("Cast %s on yourself"):format(Thorns() or "a buff that lasts 5 minutes or more"), { buttons = { "Can't do it" },
					check = function() return LongBuff() ~= nil end })
				buff = LongBuff()
			end
			if not buff then r:Skip("no long buff") return end
			ns.buffEndingTest = nil
			RowOff(r)
			r:Set("buffEndingLongMinutes", 5)
			r:Set("buffEndingAlways", "@main")
			r:Set("buffEndingOwn", { ["@main"] = { under = 5 } })
			r:Set("buffEndingInFights", true)
			r:Set("buffEnding", true)
			-- (New buff on as well, for the cast in the fight.)
			r:Set("buffPeek", true)
			r:Set("buffPeekOnlyNew", true)
			r:Set("buffPeekTime", 3)
			r:Sleep(1)
			Probe(r, buff.spell, buff.lasts)
			local s = ns.FightBuffsState()
			r:Verdict(s.container ~= nil and not s.failed and not s.weaponsOff, "the game's display made, weapons with it: " .. Asked())
			r:Log(OnWeaponLine("before the fight"))
			local function Fighting() return InCombatLockdown() end
			if not select(2, pcall(ns.BuffEndingOnWeapon, 16)) then
				r:WaitFor("Put a stone or an oil on your main hand weapon, if you have one", { buttons = { "Don't have one" },
					check = function() return select(2, pcall(ns.BuffEndingOnWeapon, 16)) == true end })
			end
			if not Steps.Need(r, "fight", { ask = ("Attack something weak and keep it alive for 20 seconds. You'll be asked to cast %s."):format(buff.name) }) then
				r:Skip("no fight")
				return
			end
			r:Prompt("Keep fighting: hands off the buff", nil, 12, nil, true)
			LeftIs(buff, UNDER + 3)
			r:Sleep(1.5)
			local due, carrying = ns.BuffEndingFight()
			r:Verdict(carrying and #due == 0 and not ns.buffEnding.up, "in the fight, not due yet: nothing, " .. Asked())
			r:Log(OnWeaponLine("in the fight"))
			local from = GetTime()
			while GetTime() - from < 5 and #due == 0 do r:Sleep(0.05) end
			r:Verdict(#due > 0 and due[1] == buff.spell, ("due %.2f s after it should be, %s"):format(GetTime() - from - 1.5, Asked()))
			r:Sleep(1.5)
			r:Verdict(Alpha("BuffFrame") > 0.9 and ns.Flag(s.holder:IsShown()), "the row up for it: " .. Asked())
			r:Shot("in a fight: " .. buff.name .. " alone", { behind = _G.BuffFrame })
			-- What's on your weapon beside it.
			local has = select(2, pcall(ns.BuffEndingOnWeapon, 16))
			if IsSecret(has) then has = nil end
			r:Set("buffEndingOwn", { ["@main"] = { under = 7200 } })
			r:Sleep(1)
			r:Log("your weapon due too: " .. Asked())
			r:Shot("in a fight: " .. buff.name .. " and your weapon", { behind = _G.BuffFrame })
			ProbeShot(r, "in the fight, before the cast", buff.ends - GetTime())
			r:WaitFor(("Cast %s on yourself now"):format(buff.name), { buttons = { "Can't do it" }, check = function() return #ns.BuffEndingFight() == 0 end })
			local again = GetTime()
			local inFight = Fighting()
			ns.buffEndingTest = nil
			r:Sleep(0.7)
			r:Verdict(inFight and #ns.BuffEndingFight() == 0, "cast again in the fight: let go, New buff has it, " .. Asked())
			r:Shot("cast again: once, as a new buff", { behind = _G.BuffFrame })
			ProbeShot(r, "after the cast", buff.lasts - (GetTime() - again))
			local wait = 5 - (GetTime() - again)
			if wait > 0 then r:Sleep(wait) end
			local new = 0 -- (asked for as a short one still, with its length not known: the game draws none for it)
			for _, entry in ipairs(s.entries) do if not entry.short then new = new + 1 end end
			r:Verdict(#ns.BuffEndingFight() == 0 and new == 0, "its 3 seconds over: " .. Asked())
			r:Log(("still fighting %s, enchant on your weapon %s"):format(tostring(Fighting()), tostring(has)))
			r:Shot("5 seconds after the cast: just your weapon, or nothing", { behind = _G.BuffFrame })
			ProbeDone()
			r:Verdict(not s.failed and not ns.FightBuffsState().weaponsOff, "no call refused: " .. Asked())
		end },
		{ key = "friend", title = "a fight: a friend's recast takes it off",
			proven = "buffending run 13 (qff76): gone 2.6 s after the cast at the latest, back by its own time, Rockbiter beside it",
			gameOnly = "a real fight and its hidden buffs (buffending.lua kit plays this step)", run = function(r)
			if not ns.FightEnding then r:Skip("not on this client") return end
			if not Steps.Need(r, "outOfFight") then r:Skip("in a fight") return end
			local buff, has = BuffAndWeapon(r)
			if not buff then r:Skip("no long buff") return end
			local SHORT = 8 -- seconds under its full time it's shown at
			ns.buffEndingTest = nil
			RowOff(r)
			r:Set("buffPeek", false)
			r:Set("buffEndingAlways", "@main, " .. buff.name)
			r:Set("buffEndingOwn", { ["@main"] = { under = 7200 }, [buff.name:lower()] = { under = buff.lasts - SHORT } })
			r:Set("buffEndingInFights", true)
			r:Set("buffEnding", true)
			r:Sleep(1)
			-- (The most it can cost: six groups made and dressed at once, then back to what's yours.)
			local s, six = ns.FightBuffsState(), {}
			for i = 1, 6 do six[i] = { spell = i, icon = buff.icon, under = 50 + i } end
			local made, from = #s.owns, debugprofilestop()
			ns.FightEndingKnown(six, 6)
			r:Log(("cost: %d groups made, six dressed: %.2f ms"):format(#s.owns - made, debugprofilestop() - from))
			ns.BumpSettings()
			r:Sleep(1)
			local function Own()
				for _, own in ipairs(s.owns) do if own.spell == buff.spell then return own end end
			end
			local function Line()
				local own = Own()
				return ("%s, own %s, shown under %s s, used %s"):format(Asked(), own and own.kind or "none", own and ("%.0f"):format(own.under) or "-",
					tostring(own and own.use))
			end
			r:Verdict(Own() ~= nil and math.abs(Own().under - (buff.lasts - SHORT)) < 1 and not ns.FightBuffsState().ownsOff,
				("%s (%.0f s) has a group of its own: "):format(buff.name, buff.lasts) .. Line())
			if not Steps.Need(r, "fight", { ask = ("Attack something weak and keep it alive for 30 seconds. You'll be asked to cast %s once."):format(buff.name) }) then
				r:Skip("no fight")
				return
			end
			r:Prompt("Keep fighting: hands off the buff", nil, 12, nil, true)
			local at = buff.ends - (buff.lasts - SHORT) + 1
			if GetTime() < at then r:Sleep(at - GetTime()) end
			r:Sleep(1.5)
			r:Log(OnWeaponLine("in the fight"))
			local just, seen = JustDisplay()
			r:Verdict(just and Own().use and ns.buffEnding.up and Alpha("BuffFrame") > 0.9, "up in the fight, in its own group: " .. seen .. ", " .. Line())
			if not just then return end -- (the rest would show nothing: no cast asked for)
			r:Shot("in a fight: " .. buff.name .. (has and " and your weapon" or " alone"), { behind = _G.BuffFrame })
			ns.buffEndingTest = { friend = true }
			r:WaitFor(("Cast %s on yourself now"):format(buff.name), { buttons = { "Can't do it" },
				check = function() return ns.buffEndingTest.heard end })
			local cast, inFight = GetTime(), InCombatLockdown()
			r:Prompt("Keep fighting: hands off", nil, 12, nil, true)
			r:Sleep(1)
			just, seen = JustDisplay()
			r:Verdict(just and inFight and Own().use and ns.buffEnding.up and #ns.BuffEndingFight() > 0,
				"cast as a friend's: we don't know, still asked for: " .. seen .. ", " .. Line())
			r:Shot(("after the cast: %s gone%s"):format(buff.name, has and ", your weapon still there" or ""), { behind = _G.BuffFrame })
			r:Log(("that shot %.1f s after the cast (gone till %d)"):format(GetTime() - cast, SHORT))
			local left = SHORT + 1.5 - (GetTime() - cast)
			if left > 0 then r:Sleep(left) end
			r:Shot(("%d seconds on: %s back, by the game's own time"):format(SHORT + 2, buff.name), { behind = _G.BuffFrame })
			r:Log(("that shot %.1f s after the cast, still fighting %s"):format(GetTime() - cast, tostring(InCombatLockdown())))
			ns.buffEndingTest = nil
			just, seen = JustDisplay()
			r:Verdict(just, "still just the display: " .. seen)
			r:Log("the picture asked for: " .. tostring(ns.FightBuffsState().pictureSize) .. ", your weapon's own: " .. tostring(ns.FightBuffsState().handShown[1]))
			r:Verdict(not s.failed and not ns.FightBuffsState().ownsOff and not ns.FightBuffsState().weaponsOff, "no call refused: " .. Line())
		end },
		{ key = "look", title = "a fight: both icons as the row has them",
			proven = "buffending run 14 (qc76b): the enchant's own picture; the other icon 33 pixels to the row's 35, its size asked for corrected since",
			gameOnly = "a real fight and its hidden buffs (buffending.lua kit plays this step)", run = function(r)
			if not ns.FightEnding then r:Skip("not on this client") return end
			if not Steps.Need(r, "outOfFight") then r:Skip("in a fight") return end
			local buff, has = BuffAndWeapon(r)
			if not buff then r:Skip("no long buff") return end
			ns.buffEndingTest = nil
			RowOff(r)
			r:Set("buffPeek", false)
			r:Set("buffEndingAlways", "@main, " .. buff.name)
			r:Set("buffEndingOwn", { ["@main"] = { under = 7200 }, [buff.name:lower()] = { under = buff.lasts } })
			r:Set("buffEndingInFights", true)
			r:Set("buffEnding", true)
			r:Sleep(2)
			r:Shot("before the fight, the row's own two", { behind = _G.BuffFrame })
			if not Steps.Need(r, "fight", { ask = "Hit something weak once. No cast needed." }) then r:Skip("no fight") return end
			r:Sleep(1.5)
			local just, seen = JustDisplay()
			local state = ns.FightBuffsState()
			r:Verdict(just, "just the display: " .. seen)
			local _, _, own = ns.BuffEndingOnWeapon(16)
			r:Verdict(not has or state.handShown[1] == ns.WeaponEnchantIcon(16, own), "your weapon's enchant with its own picture: " .. tostring(state.handShown[1]))
			r:Log("the picture asked for: " .. tostring(state.pictureSize) .. " to be 30")
			r:Shot("in the fight, the game's display: the same two", { behind = _G.BuffFrame })
			r:Verdict(not state.failed and not state.ownsOff and not state.weaponsOff, "no call refused")
		end },
		{ key = "castable", title = "only if you can cast it",
			proven = "buffending run 15 (qd785): a mage, Thorns gray with the switch off, gone with it on; one of theirs stays gray", run = function(r)
			if not Steps.Need(r, "outOfFight") then r:Skip("in a fight") return end
			-- (A buff of another class, whoever you are: Thorns, or Battle Shout on a druid.)
			local id = Thorns() and 6673 or 467
			local name = C_Spell.GetSpellName(id)
			if type(name) ~= "string" then r:Skip("no name for spell " .. id) return end
			local key = name:lower()
			local function On(what)
				for i = 1, 40 do
					local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
					if not ok or not aura then return false end
					if not IsSecret(aura.name) and aura.name == what then return true end
				end
				return false
			end
			if On(name) then r:Skip(name .. " is on you") return end
			-- One of yours, not on you: the first in your class's list you know. (Its name in small letters too, as typed.)
			local yours
			for _, each in ipairs({ 467, 1126, 6673, 1459, 168, 1243, 588, 687, 324, 19740, 465, 13163, 1066, 5171, 1784, 2580, 2383, 6603 }) do
				local other = each ~= id and C_Spell.GetSpellName(each)
				if not yours and other and Castable(other) and not On(other) then yours = other end
			end
			local function Line()
				local out = {}
				for _, gray in ipairs(ns.BuffMissingIcons()) do if gray:IsVisible() then out[#out + 1] = tostring(Steps.Num(gray.picture)) end end
				return ("gray: %s; %s"):format(#out > 0 and table.concat(out, " ") or "none", DrawnLine()), out
			end
			local function Grays() return select(2, Line()) end
			r:Prompt("Hands off: a gray " .. name .. " comes and goes", nil, 12, nil, true)
			r:Log(("by name: %s %s, %s (yours) %s, in small letters %s"):format(name, Steps.Show(C_Spell.GetSpellTexture(name)), tostring(yours),
				Steps.Show(yours and C_Spell.GetSpellTexture(yours)), Steps.Show(yours and C_Spell.GetSpellTexture(yours:lower()))))
			r:Set("buffEndingLongMinutes", ns.BUFF_ENDING_ONLY_LIST)
			r:Set("buffEndingAlways", tostring(id))
			r:Set("buffEndingOwn", { [key] = { missing = true } })
			r:Set("buffEnding", true)
			r:Sleep(3)
			r:Verdict(#Grays() == 1 and ns.buffEnding.up and Alpha("BuffFrame") > 0.9, name .. ", the switch off: gray, " .. Line())
			r:Set("buffEndingOwn", { [key] = { missing = true, mine = true } })
			r:Sleep(3)
			r:Verdict(#Grays() == 0 and not ns.buffEnding.up and Alpha("BuffFrame") < 0.05, "the switch on: gone, " .. Line())
			if yours then
				r:Set("buffEndingAlways", yours:lower())
				r:Set("buffEndingOwn", { [yours:lower()] = { missing = true, mine = true } })
				r:Sleep(3)
				r:Verdict(#Grays() == 1 and ns.buffEnding.up, yours .. ", yours to cast, the switch on: gray, " .. Line())
			else
				r:Log("no spell of yours to compare with")
			end
			r:Set("buffEndingAlways", "")
			r:Set("buffEndingOwn", {})
		end },
		{ key = "castpage", title = "its switch on the page",
			proven = "buffending run 15 (qd785): clicked, one line, the name gray, the picture empty (two shots)", gameOnly = "the settings window's own layout and pictures", run = function(r)
			local id = Thorns() and 6673 or 467
			local key = C_Spell.GetSpellName(id):lower()
			r:Prompt("Hands off: the Buffs & Debuffs page opens and closes", nil, 10, nil, true)
			r:Set("buffEnding", true)
			r:Set("buffEndingAlways", tostring(id))
			r:Set("buffEndingOwn", { [key] = { missing = true } })
			ns.OpenOptions("HUD:buffs")
			r:Sleep(1.2)
			local P = ns.showPages["HUD:buffs"]
			if not r:Verdict(ns.PageOnScreen("HUD:buffs") and P.pictureFrame:GetEffectiveAlpha() > 0.9, "the page is on screen, its picture bright") then return end
			local line = P.lineOf.buffending
			if line.list.open ~= line then P.OpenLine("buffending") end
			local list = BuffList(P)
			if not r:Verdict(list ~= nil and #list.rows > 0, "the list has its row") then return end
			if select(1, ns.BuffEndingOpen()) ~= key then list.rows[1].top:Click() end
			local mine
			for _, part in ipairs(list.held.parts) do
				if part.frame.switch and part.frame.label == ns.L["Only if castable"] then mine = part.frame end
			end
			if not r:Verdict(mine ~= nil, "its switch is there") then return end
			r:Sleep(0.6)
			r:Shot("the switch off", { behind = SettingsPanel })
			mine.switch:Click()
			r:Sleep(0.6)
			r:Verdict((ns.db.buffEndingOwn[key] or {}).mine == true and select(5, ns.BuffEndingOpen()) == true, "a click turns it on, and it's out of the picture")
			local over = r:Overlaps(mine.switch, P.content, { mine.text })
			r:Verdict(#over == 0, "the switch covers nothing: " .. table.concat(over, ", "))
			r:Shot("the switch on: a gray name, nothing in the picture", { behind = SettingsPanel })
			ns.TestKit.CloseSettings()
		end },
		{ key = "longcast", title = "long buffs only if castable", gameOnly = "your spells and buffs, by the game's own names", run = function(r)
			if not Steps.Need(r, "offFlight") then r:Skip("on a flight: nothing shows there") return end
			if not Steps.Need(r, "outOfFight") then r:Skip("in a fight") return end
			-- (Any long buff on you, yours to cast or not: whichever it is, the switch must say the same as the game does.)
			local yours, theirs
			for i = 1, 40 do
				local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
				if not ok or not aura then break end
				if not IsSecret(aura.name) and not IsSecret(aura.duration) and aura.duration >= 2 * UNDER and aura.expirationTime - GetTime() > 30 then
					local one = { name = aura.name, icon = aura.icon, lasts = aura.duration, ends = aura.expirationTime }
					if ns.BuffEndingCastable(aura.name) then yours = yours or one else theirs = theirs or one end
				end
			end
			r:Log(("yours to cast: %s; not yours: %s"):format(yours and yours.name or "none", theirs and theirs.name or "none"))
			if not (yours or theirs) then r:Skip("no long buff on you") return end
			r:Prompt("Hands off: a buff comes up and goes", nil, 16, nil, true)
			r:Set("buffEndingAlways", "")
			r:Set("buffEndingNever", "")
			r:Set("buffEndingOwn", {})
			r:Set("buffEndingLongMinutes", 1)
			r:Set("buffEnding", true)
			for _, each in ipairs({ yours or false, theirs or false }) do
				if each then
					LeftIs(each, 30)
					r:Set("buffEndingCastable", false)
					r:Sleep(2.5)
					-- (Not up with it off: the switch on would prove nothing.)
					if r:Verdict(ns.buffEnding.running and ns.buffEnding.icons[each.icon] ~= nil, each.name .. ", the switch off: up, " .. DrawnLine()) then
						r:Set("buffEndingCastable", true)
						r:Sleep(2.5)
						local up = (ns.buffEnding.icons[each.icon] or 0) > GetTime()
						r:Verdict(up == (each == yours), ("%s, the switch on: %s, %s"):format(each.name, up and "up" or "gone", DrawnLine()))
					end
				end
			end
			r:Set("buffEndingCastable", false)
		end },
		{ key = "listpage", title = "the page's one list", gameOnly = "the settings window's own layout and pictures", run = function(r)
			local names = {}
			for _, id in ipairs({ 467, 324, 6673, 17, 1126 }) do names[id] = C_Spell.GetSpellName(id) end
			r:Prompt("Hands off: the Buffs & Debuffs page opens and closes", nil, 14, nil, true)
			r:Set("buffEnding", true)
			r:Set("buffEndingLongMinutes", 10)
			r:Set("buffEndingAlways", "324, 467")
			r:Set("buffEndingNever", "6673")
			r:Set("buffEndingOwn", { [names[467]:lower()] = { missing = true, mine = true }, [names[324]:lower()] = { under = 60, missing = true,
				any = { names[17] }, icons = { [names[324]:lower()] = C_Spell.GetSpellTexture(324), [names[17]:lower()] = C_Spell.GetSpellTexture(17) } } })
			ns.OpenOptions("HUD:buffs")
			r:Sleep(1.2)
			local P = ns.showPages["HUD:buffs"]
			if not r:Verdict(ns.PageOnScreen("HUD:buffs") and P.pictureFrame:GetEffectiveAlpha() > 0.9, "the page is on screen, its picture bright") then return end
			local line = P.lineOf.buffending
			if line.list.open ~= line then P.OpenLine("buffending") end
			local list, open = BuffList(P), ns.BuffEndingOpen()
			if open then BuffRow(list, open).top:Click() end
			P.RevealLine(line)
			r:Sleep(0.6)
			local shown = 0
			for _, row in ipairs(list.rows) do if row:IsShown() then shown = shown + 1 end end
			r:Verdict(shown == 3, "a row for each, the one on Never too: " .. shown)
			local off = BuffRow(list, names[6673])
			r:Verdict(off ~= nil and not off.switch.On() and off.item.faint, "the one on Never: its switch off, pale")
			r:Shot("three rows, all closed", { behind = SettingsPanel })
			BuffRow(list, names[324]).top:Click()
			r:Sleep(0.6)
			local row = BuffRow(list, names[324])
			r:Verdict(row.item.open and list.held.frame:IsVisible(), "a click on a row opens it")
			local bottom = list.held.frame:GetTop() and row:GetBottom()
			local inside = bottom ~= nil
			for _, part in ipairs(list.held.parts) do
				if part.frame:IsVisible() and part.frame:GetBottom() < bottom - 1 then inside = false end
			end
			r:Verdict(inside, "all it holds is inside its box")
			local scroll = P.canvas.scroll
			r:Verdict(row:GetBottom() >= scroll:GetBottom() - 1 and row.top:GetTop() <= scroll:GetTop() + 1, ("the page went down to it: its end %.0f over the window's, its top %.0f under")
				:format(row:GetBottom() - scroll:GetBottom(), scroll:GetTop() - row.top:GetTop()))
			local over = r:Overlaps(row.switch, P.content, { row.says, row.name, row.more }) -- (all of its line: judged as one box)
			r:Verdict(#over == 0, "its switch covers nothing: " .. table.concat(over, ", "))
			r:Shot("a group opened in its row", { behind = SettingsPanel })
			row.switch:Click()
			r:Sleep(0.5)
			r:Verdict(ns.db.buffEndingNever:find("324", 1, true) ~= nil and not list.held.frame:IsVisible(), "switched off: on Never, and closed")
			BuffRow(list, names[324]).switch:Click()
			r:Sleep(0.5)
			r:Verdict(ns.db.buffEndingAlways:find("324", 1, true) ~= nil and (ns.db.buffEndingOwn[names[324]:lower()] or {}).under == 60,
				"switched on: back, with its own time")
			list.adder:Click()
			P.RevealLine(line)
			r:Sleep(0.6)
			r:Shot("open to adding", { behind = SettingsPanel })
			list.adder:Click()
			ns.TestKit.CloseSettings()
		end },
	},
})
