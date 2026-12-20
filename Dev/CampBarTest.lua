-- /cine debug campbar: the Camp Benefits bar by a fire (Discord 2026-12-19,
-- bug B105; ledger Tools/tests/campbar.md). One sit, under two minutes:
--   1 setup  hands off: the Camp Benefits card and its timer on (put back
--            after), CineMode on, what's on you now
--   2 sit    YOUR TURN: stand, the cursor on a Welcoming Campfire, sit
--   3 watch  hands off, 100 s: Camp Benefits' and Boosted Rest's ends, rested
--            XP, resting, the fire's signals and the bar. The bar fades in
--            once and fills as the buff or the debuff arrives; with Boosted
--            Rest already on, 20 s and no bar
-- Standing up mid-watch doesn't end it: it asks you back down and goes on.
-- (A second sit was cut 2026-12-20: it waited on the fire's card, which comes
-- once a minute, and then showed nothing. Run q304e: "seems broken".)
-- Into CinematicDB.campBarTestLog. Dev copy only.
local _, ns = ...

local CAMP_BENEFITS = 1229741
local BOOSTED_REST = 1229451 -- the debuff that came with it (run qa4a7)
local WATCH = 100 -- seated seconds: the buff at about 60, then full 5 s and gone
local NONE = 20   -- ...with Boosted Rest already on: no bar to wait for

local live  -- the run watching (the signals below go in its log)
local start -- GetTime() the first sit step began

local function Stamp() return ("+%.1f s"):format(GetTime() - (start or GetTime())) end

local signals = {}
for _, name in ipairs({ "CAMPFIRE_REST", "CAMPFIRE_LEFT", "CAMP_BENEFITS", "CAMP_BENEFITS_DONE" }) do
	ns.Listen(name, function()
		if not live or live.stopped then return end
		signals[name] = (signals[name] or 0) + 1
		live:Log(("  %s: signal %s (number %d)"):format(Stamp(), name, signals[name]))
	end, function() return live ~= nil and not live.stopped end)
end

-- One of your auras by ID: true, its end, its length, its instance; false if
-- it isn't on you; nil if the game won't say.
local function Aura(id)
	local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
	if not ok then return nil end
	if type(aura) ~= "table" then return false end
	local okRead, ends, duration, instance = pcall(function()
		return aura.expirationTime, aura.duration, aura.auraInstanceID
	end)
	if not okRead then return true end
	local Num = ns.TestSteps.Num
	return true, Num(ends), Num(duration), Num(instance)
end

local function AuraLine(name, id)
	local has, ends, duration, instance = Aura(id)
	if not has then return name .. (has == false and " not on you" or " unreadable") end
	return ("%s on, %s s left of %s, ends %s, instance %s"):format(name,
		ends and ("%.0f"):format(ends - GetTime()) or "?", tostring(duration), tostring(ends), tostring(instance))
end

-- Every buff (or debuff) on you with its length.
local function Auras(filter)
	local list = {}
	for i = 1, 40 do
		local ok, text = pcall(function()
			local aura = C_UnitAuras.GetAuraDataByIndex("player", i, filter)
			return aura and ("%s (%d, %s s)"):format(aura.name, aura.spellId, tostring(aura.duration))
		end)
		if not (ok and text) then break end
		list[#list + 1] = text
	end
	return #list > 0 and table.concat(list, ", ") or "none"
end

local function Rested()
	local Exhaustion = rawget(_G, "GetXPExhaustion")
	return ns.TestSteps.Num(Exhaustion and Exhaustion())
end

local function LogOnYou(r, when)
	r:Log(("%s: rested XP %s; buffs: %s; debuffs: %s"):format(when, tostring(Rested()), Auras("HELPFUL"), Auras("HARMFUL")))
	r:Log(("  %s; %s"):format(AuraLine("Camp Benefits", CAMP_BENEFITS), AuraLine("Boosted Rest", BOOSTED_REST)))
end

-- The cards up now, by id.
local function CardsUp()
	local ids = {}
	for spot, slot in pairs(ns.Cards and ns.Cards.Spots and ns.Cards.Spots() or {}) do
		if slot.current then ids[#ids + 1] = tostring(slot.current.id or slot.current.kind) .. "@" .. tostring(spot) end
	end
	table.sort(ids)
	return #ids > 0 and table.concat(ids, ",") or "none"
end

local function Faded(alpha)
	return alpha < 0.05 and "gone" or alpha > 0.95 and "full" or "fading"
end

local function Line(s)
	return ("resting %s, rested XP %s, by fire %s, since %s, came %s, wait up %s; bar wanted %s, shown %s, %s, share %.2f, in bar %s, in row %s, put away %s; cards %s"):format(
		tostring(ns.IsResting() and true or false), tostring(Rested()), tostring(s.campByFire == true),
		s.campSince and ("%.0f"):format(s.campSince - start) or "-",
		s.campGotAt and ("%.0f"):format(s.campGotAt - start) or "-",
		tostring(s.campWaitUp == true), tostring(s.wanted), tostring(s.shown), Faded(s.shown and s.alpha or 0),
		s.share or 0, tostring(s.inBar), tostring(s.inRow), tostring(s.blocked == true), CardsUp())
end

-- A fresh sit: seen standing, then seated with the fire's cursor rest taken
-- (the timer starts from nothing else).
local function FreshSit(r, words)
	local up = false
	local function Sat()
		if not ns.IsResting() then up = true return false end
		return up and ns.SleepBagState().campByFire == true
	end
	if not Sat() then r:WaitFor(words, { check = Sat }) end
	local sat = ns.IsResting() and ns.SleepBagState().campByFire == true
	r:Verdict(sat and true or false, "sitting by the fire, its cursor rest seen")
end

-- Watch `seconds` of sitting. Returns the sits it took, the bar's fade ins,
-- the times Camp Benefits came or renewed, CAMP_BENEFITS signals, and
-- Boosted Rest: on as the watch began, arrived during it, the bar full then.
local function Watch(r, seconds, label)
	local sits, ins, outs, grants, up, shot = 1, 0, 0, 0, false, 0
	local signalsFrom = signals.CAMP_BENEFITS or 0
	local had, lastEnds = Aura(CAMP_BENEFITS)
	local restOn, restEnds = Aura(BOOSTED_REST)
	local restCame, full = false, false
	local sat, last, tick = 0, nil, GetTime()
	while sat < seconds do
		if not ns.IsResting() then
			sits = sits + 1
			r:Log(("  %s: you stood up, %.0f s sat so far"):format(Stamp(), sat))
			r:WaitFor("You're up. Sit down by the fire again to go on.", { check = function() return ns.IsResting() end })
			tick = GetTime()
		end
		local s = ns.SleepBagState()
		local alpha = s.shown and s.alpha or 0
		if not up and alpha > 0.05 then
			up, ins = true, ins + 1
			r:Log(("  %s: bar FADES IN (number %d)"):format(Stamp(), ins))
		elseif up and alpha <= 0.05 then
			up, outs = false, outs + 1
			r:Log(("  %s: bar GONE (number %d)"):format(Stamp(), outs))
		end
		local line = Line(s)
		-- (The share fills all the way through: not a change of its own.)
		local key = line:gsub("share [%d.]+", "")
		if key ~= last then
			last = key
			r:Log(("  %s: %s"):format(Stamp(), line))
		end
		local has, ends = Aura(CAMP_BENEFITS)
		local moved = ends and lastEnds and ends - lastEnds
		if has ~= had or (moved and math.abs(moved) > 0.5) then
			if (has and had == false) or (moved and moved > 5) then grants = grants + 1 end
			r:Log(("  %s: %s (was on %s, end moved %s)"):format(Stamp(), AuraLine("Camp Benefits", CAMP_BENEFITS),
				tostring(had), moved and ("%.1f s"):format(moved) or "-"))
		end
		had, lastEnds = has, ends
		local debuff, debuffEnds = Aura(BOOSTED_REST)
		if debuff and not restOn then restCame = true end
		if s.campGotAt then full = true end
		if debuffEnds ~= restEnds and not (debuffEnds and restEnds and math.abs(debuffEnds - restEnds) <= 0.5) then
			restEnds = debuffEnds
			r:Log(("  %s: %s"):format(Stamp(), AuraLine("Boosted Rest", BOOSTED_REST)))
		end
		if alpha > 0.95 and shot < ins and shot < 2 then
			shot = ins
			r:Shot(("the bar, %s, appearance %d"):format(label, ins), { behind = s.frame })
		end
		r:Sleep(0.2)
		sat, tick = sat + (GetTime() - tick), GetTime()
	end
	local signaled = (signals.CAMP_BENEFITS or 0) - signalsFrom
	r:Log(("%s: %.0f s sat in %d sit(s); %d fade in(s), %d gone; Camp Benefits came or renewed %d time(s); CAMP_BENEFITS %d")
		:format(label, sat, sits, ins, outs, grants, signaled))
	LogOnYou(r, "at the end")
	return sits, ins, grants, signaled, restOn, restCame, full
end

ns.TestKit.Define({
	name = "campbar",
	key = "campBarTest",
	title = "Camp Benefits bar: once a sit, and when the buff comes",
	about = "sit by a Welcoming Campfire for under two minutes",
	needs = "By a Welcoming Campfire; out of combat. Any rested XP; with Boosted Rest still on if you have it",
	gamepad = false,
	cineMode = true,
	settings = { "visions", "emoteVision", "emoteVisionCampBenefits", "emoteVisionCampTimer" },
	files = { "Visions/SleepingBag.lua", "QoL/Campfire.lua", "Visions/Cards.lua", "Visions/EmoteVision.lua" },
	putBack = function(extra)
		if extra.cine == false and ns.IsCineModeOn() and Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end
	end,
	steps = {
		{ key = "setup", title = "the card and its timer on", handsOff = true, run = function(r)
			if not (ns.SleepBagState and ns.CampTimerOn and ns.HasCampBenefits()) then
				r:Fail("no Camp Benefits here, or Visions not loaded")
				return
			end
			LogOnYou(r, "as you start")
			for _, key in ipairs({ "visions", "emoteVision", "emoteVisionCampBenefits", "emoteVisionCampTimer" }) do
				r:Set(key, true)
			end
			ns.TestSteps.Cine(r, true, { keep = "cine" })
			r:Verdict(ns.CampTimerOn(), "the rest timer is on")
		end },
		{ key = "sit", title = "the cursor on the fire, then sit", run = function(r)
			live, start = r, GetTime()
			wipe(signals)
			FreshSit(r, "Stand up, keep your cursor on the campfire for 3 seconds, then sit and stay sitting. "
				.. "(This box moves on by itself; if it doesn't, stand and do it again.)")
		end },
		{ key = "watch", title = "sitting: what the bar and the buff do", handsOff = true,
			say = "Hands off: stay sitting, under two minutes.", run = function(r)
			if not live then live, start = r, GetTime() end
			LogOnYou(r, "as you sit")
			if Aura(BOOSTED_REST) then
				local _, ins = Watch(r, NONE, "Boosted Rest on")
				r:Verdict(ins == 0, ("Boosted Rest already on: no bar (%d fade in(s))"):format(ins))
			else
				local sits, ins, _, signaled, _, restCame, full = Watch(r, WATCH, "one sit")
				r:Verdict(ins >= 1 and ins <= sits, ("the bar came once a sit: %d fade in(s) in %d sit(s)"):format(ins, sits))
				r:Verdict(signaled <= sits, ("CAMP_BENEFITS at most once a sit: %d in %d"):format(signaled, sits))
				if restCame then r:Verdict(full, "the bar filled as Boosted Rest arrived") end
			end
			live = nil
		end },
	},
})
