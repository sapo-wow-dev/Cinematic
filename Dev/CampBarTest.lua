-- /cine debug campbar: why the Camp Benefits bar flashes in and out while
-- you sit by a fire (Discord 2026-12-19, bug B105; ledger
-- Tools/tests/campbar.md). One thing to do: rest the cursor on a Welcoming
-- Campfire, sit, and stay sitting till DONE (a bit over 3 minutes). Steps:
--   1 setup  hands off: the Camp Benefits card and its timer on (put back
--            after), CineMode on, the buff as it is now
--   2 sit    YOUR TURN: the cursor on the fire, then sit
--   3 watch  hands off, 200 s: every change of the buff's end, resting, the
--            fire's signals, the bar (wanted, shown, faded in or out, put
--            away for a card) and the cards up. The bar should fade in once
--            (PASS/FAIL: a FAIL is the bug seen, its lines say why)
-- Into CinematicDB.campBarTestLog. Dev copy only.
local _, ns = ...

local CAMP_BENEFITS = 1229741
local WATCH = 200 -- seconds: the buff at about 60, then renewals at 120 and 180 if it comes each minute

local rested -- your rested XP as setup read it, when it stops the run
local live   -- the run watching (the signals below go in its log)
local start  -- GetTime() the sit step began

local function Stamp() return ("+%.1f s"):format(GetTime() - (start or GetTime())) end

local signals = {}
for _, name in ipairs({ "CAMPFIRE_REST", "CAMPFIRE_LEFT", "CAMP_BENEFITS", "CAMP_BENEFITS_DONE" }) do
	ns.Listen(name, function()
		if not live or live.stopped then return end
		signals[name] = (signals[name] or 0) + 1
		live:Log(("  %s: signal %s (number %d)"):format(Stamp(), name, signals[name]))
	end, function() return live ~= nil and not live.stopped end)
end

-- Camp Benefits now: has it, seconds left, its whole length, when it ends.
local function Buff()
	local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, CAMP_BENEFITS)
	if not ok then return nil end
	if type(aura) ~= "table" then return false end
	local okRead, ends, duration = pcall(function() return aura.expirationTime, aura.duration end)
	if not okRead then return true end
	ends, duration = ns.TestSteps.Num(ends), ns.TestSteps.Num(duration)
	return true, ends and ends - GetTime(), duration, ends
end

local function BuffLine()
	local has, left, duration, ends = Buff()
	if not has then return "Camp Benefits " .. (has == false and "not on you" or "unreadable") end
	return ("Camp Benefits on, %s s left of %s, ends %s"):format(left and ("%.0f"):format(left) or "?",
		tostring(duration), tostring(ends))
end

-- Every buff on you with its length, to tell what the fire itself gives.
local function Buffs(filter)
	local list = {}
	for i = 1, 40 do
		local ok, text = pcall(function()
			local aura = C_UnitAuras.GetAuraDataByIndex("player", i, filter or "HELPFUL")
			return aura and ("%s (%d, %s s)"):format(aura.name, aura.spellId, tostring(aura.duration))
		end)
		if not (ok and text) then break end
		list[#list + 1] = text
	end
	return #list > 0 and table.concat(list, ", ") or "none"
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
	return ("resting %s, by fire %s, since %s, came %s, wait up %s; bar wanted %s, shown %s, %s, share %.2f, in bar %s, in row %s, put away %s; cards %s"):format(
		tostring(ns.IsResting() and true or false), tostring(s.campByFire == true),
		s.campSince and ("%.0f"):format(s.campSince - start) or "-",
		s.campGotAt and ("%.0f"):format(s.campGotAt - start) or "-",
		tostring(s.campWaitUp == true), tostring(s.wanted), tostring(s.shown), Faded(s.shown and s.alpha or 0),
		s.share or 0, tostring(s.inBar), tostring(s.inRow), tostring(s.blocked == true), CardsUp())
end

ns.TestKit.Define({
	name = "campbar",
	key = "campBarTest",
	title = "Camp Benefits bar: why it flashes",
	about = "rest the cursor on a Welcoming Campfire, sit, and stay sitting a bit over 3 minutes",
	needs = "A character with NO rested XP, by a Welcoming Campfire; out of combat",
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
			-- (Run qceb9, 2026-12-20: the user says the buff only comes with no
			-- rested XP, and a whole watch was lost waiting for it.)
			local Exhaustion = rawget(_G, "GetXPExhaustion")
			rested = ns.TestSteps.Num(Exhaustion and Exhaustion())
			r:Log(("rested XP %s; buffs: %s; debuffs: %s"):format(tostring(rested), Buffs(), Buffs("HARMFUL")))
			if rested and rested > 0 then
				r:Fail("setup not met: you have rested XP, so Camp Benefits won't come. Use a character with none")
				return
			end
			rested = nil
			for _, key in ipairs({ "visions", "emoteVision", "emoteVisionCampBenefits", "emoteVisionCampTimer" }) do
				r:Set(key, true)
			end
			ns.TestSteps.Cine(r, true, { keep = "cine" })
			r:Verdict(ns.CampTimerOn(), "the rest timer is on")
			r:Log(BuffLine())
		end },
		{ key = "sit", title = "the cursor on the fire, then sit", run = function(r)
			if rested then return r:Skip("you have rested XP") end
			live, start = r, GetTime()
			wipe(signals)
			local function Sat()
				return ns.IsResting() and ns.SleepBagState().campByFire == true
			end
			if not Sat() then
				r:WaitFor("Stand up. Rest your cursor on the campfire near the middle until the fire's card shows, "
					.. "then sit. Stay sitting till DONE (a bit over 3 minutes).", { check = Sat })
			end
			r:Verdict(Sat(), "sitting by the fire, its cursor rest seen")
		end },
		{ key = "watch", title = "sitting: what the bar does", handsOff = true,
			say = "Hands off: stay sitting till DONE.", run = function(r)
			if rested then return r:Skip("you have rested XP") end
			if not live then live, start = r, GetTime() end
			r:Log(("buffs as you sit: %s; debuffs: %s"):format(Buffs(), Buffs("HARMFUL")))
			local from, last, lastEnds = GetTime(), nil, nil
			local ins, outs, renewals, up, upAt = 0, 0, 0, 0, nil
			while GetTime() - from < WATCH do
				local s = ns.SleepBagState()
				local alpha = s.shown and s.alpha or 0
				if up == 0 and alpha > 0.05 then
					up, ins = 1, ins + 1
					r:Log(("  %s: bar FADES IN (number %d)"):format(Stamp(), ins))
				elseif up == 1 and alpha <= 0.05 then
					up, outs, upAt = 0, outs + 1, nil
					r:Log(("  %s: bar GONE (number %d)"):format(Stamp(), outs))
				end
				local line = Line(s)
				-- (The share fills all the way through: not a change of its own.)
				local key = line:gsub("share [%d.]+", "")
				if key ~= last then
					last = key
					r:Log(("  %s: %s"):format(Stamp(), line))
				end
				local _, _, _, ends = Buff()
				if ends and (not lastEnds or math.abs(ends - lastEnds) > 0.5) then
					if lastEnds then renewals = renewals + 1 end
					r:Log(("  %s: %s (end moved %s)"):format(Stamp(), BuffLine(),
						lastEnds and ("%.1f s"):format(ends - lastEnds) or "first read"))
					lastEnds = ends
				end
				if alpha > 0.95 and not upAt then
					upAt = GetTime()
					if ins <= 2 then r:Shot("the bar, appearance " .. ins, { behind = s.frame }) end
				end
				if not ns.IsResting() then
					r:Log(("  %s: not resting any more: watch ended"):format(Stamp()))
					break
				end
				r:Sleep(0.2)
			end
			r:Log(("%d fade in(s), %d gone, buff end moved %d time(s), CAMP_BENEFITS %d, watched %.0f s"):format(
				ins, outs, renewals, signals.CAMP_BENEFITS or 0, GetTime() - from))
			r:Verdict(GetTime() - from >= WATCH - 1, "stayed sitting the whole watch")
			r:Verdict(ins >= 1, "the bar was seen")
			r:Verdict(ins <= 1, ("the bar faded in once, not over and over: %d time(s)"):format(ins))
			live = nil
		end },
	},
})
