-- /cine debug campbar: the Camp Benefits bar by a fire (Discord 2026-12-19,
-- bug B105; ledger Tools/tests/campbar.md). One sit, under two minutes:
--   1 setup  hands off: the Camp Benefits card and its timer on (put back
--            after), CineMode on, what's on you now
--   2 sit    YOUR TURN: stand, the cursor on a Welcoming Campfire, sit
--   3 watch  hands off, 100 s: Camp Benefits' and Boosted Rest's ends, rested
--            XP, resting, the fire's signals and the bar. The bar fades in
--            once and fills as the buff or the debuff arrives; with Boosted
--            Rest already on, 20 s and no bar
--   nohover  YOUR TURN: /sit with the cursor never on the fire (B303), then
--            hands off, about 70 s: the bar starts from the Welcoming Campfire
--            buff and is full as Camp Benefits (or Boosted Rest) comes
-- Standing up mid-watch doesn't end it: it asks you back down and goes on.
-- (A second sit was cut 2026-12-20: it waited on the fire's card, which comes
-- once a minute, and then showed nothing. Run q304e: "seems broken".)
-- Into CinematicDB.campBarTestLog. Dev copy only.
local _, ns = ...

local CAMP_BENEFITS = 1229741
local jumpedAt -- GetTime() of the last jump (campaura asks you to stand by one)
if JumpOrAscendStart then hooksecurefunc("JumpOrAscendStart", function() jumpedAt = GetTime() end) end
local WELCOMING = 1229739 -- the buff while you sit by a Welcoming Campfire, 60 s (run q7d01, 2026-12-24; run qa4a7 in December read it as 1289723)
local WELCOMING_OLD = 1289723
local BOOSTED_REST = 1229451 -- the debuff that came with it (run qa4a7)
local WATCH = 100 -- seated seconds: the buff at about 60, then full 5 s and gone
local NONE = 20   -- ...with Boosted Rest already on: no bar to wait for

local live  -- the run watching (the signals below go in its log)
local start -- GetTime() the first sit step began

local function Stamp() return ("+%.1f s"):format(GetTime() - (start or GetTime())) end

local signals = {}
for _, name in ipairs({ "CAMPFIRE_REST", "CAMPFIRE_LEFT", "CAMPFIRE_SEATED", "CAMP_BENEFITS", "CAMP_BENEFITS_DONE" }) do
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
-- (the buff alone starts it too: step nohover).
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

-- The probe (steps probe-sit, probe-watch): what the stand-up read sees.
local THANK_AFTER = 20 -- seconds watched after the thank you (the flicker shows in 3)
local PROBE_WATCH = 190 -- seated seconds: the buff at about 60, then renewals
local probe -- { r, ring, flips, last } while probe-watch runs
local probeHooked

-- One line of everything that could end "resting" (Camera.lua's emote state).
local function ProbeSample(resting)
	local Num = ns.TestSteps.Num
	local okFacing, facing = pcall(GetPlayerFacing)
	facing = okFacing and Num(facing) or nil
	local emote = ns.lastEmote
	local casting = select(1, UnitCastingInfo and UnitCastingInfo("player"))
	return ("resting %s, sitting %s, moving %s, facing %s (as sat %s), last emote %s (%s, %.1f s ago), casting %s, combat %s, mounted %s")
		:format(tostring(resting), tostring(ns.IsSitting and ns.IsSitting() and true or false),
			tostring(ns.playerMoving == true), facing and ("%.3f"):format(facing) or "?",
			ns.sitFacing and ("%.3f"):format(ns.sitFacing) or "-",
			emote and tostring(emote.token) or "-", emote and tostring(emote.via) or "-",
			emote and GetTime() - emote.at or 0,
			tostring(casting ~= nil), tostring(UnitAffectingCombat("player") and true or false),
			tostring(IsMounted and IsMounted() and true or false))
end

-- Every call that can end a sit, logged with who made it (hooks can't be
-- taken off: they do nothing once the probe is over).
local function ProbeHooks()
	if probeHooked then return end
	probeHooked = true
	local function Note(name, ...)
		if not probe then return end
		local args = {}
		for i = 1, select("#", ...) do args[i] = tostring((select(i, ...))) end
		local ok, where = pcall(debugstack, 3, 3, 0)
		probe.r:Log(("  %s: CALL %s(%s) from %s"):format(Stamp(), name, table.concat(args, ", "),
			ok and tostring(where):gsub("\n", " < "):sub(1, 300) or "?"))
	end
	for _, name in ipairs({ "DoEmote", "CancelEmote", "SitStandOrDescendStart", "JumpOrAscendStart" }) do
		if type(_G[name]) == "function" then hooksecurefunc(name, function(...) Note(name, ...) end) end
	end
	if C_ChatInfo and C_ChatInfo.PerformEmote then
		hooksecurefunc(C_ChatInfo, "PerformEmote", function(...) Note("PerformEmote", ...) end)
	end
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
		-- B303 (Discord 2026-12-28): sat with /sit, the fire never hovered, no bar.
		{ key = "nohover", title = "/sit, the cursor never on the fire",
			on = { "visions", "emoteVision", "emoteVisionCampBenefits", "emoteVisionCampTimer", "cine" }, run = function(r)
			live, start = r, GetTime()
			local function Up()
				return not ns.IsResting() and not ns.SeatedAtCampfire() and not ns.SleepBagState().campByFire
			end
			if not Up() then
				r:WaitFor("Keep your cursor off the campfire, take a few steps and stop beside the fire again.", { check = Up })
			end
			wipe(signals)
			local boosted = Aura(BOOSTED_REST) == true
			LogOnYou(r, "standing")
			r:WaitFor("Type /sit beside the Welcoming Campfire, cursor OFF the fire (at the edge of the screen). Stay sitting.",
				{ check = function() return ns.IsResting() or ns.SeatedAtCampfire() end })
			local satAt = GetTime()
			r:Prompt("Stay sitting, about 70 seconds.", "Keep the cursor off the fire.", nil, nil, true)
			-- (The buff is on within 1 to 6 s of sitting, runs q1e40, q23c3.)
			while not ns.SeatedAtCampfire() and GetTime() - satAt < 10 do r:Sleep(0.1) end
			if not ns.SeatedAtCampfire() then
				r:Fail("setup: no Welcoming Campfire buff 10 s after sitting: not a Welcoming Campfire, or too far from it")
				live = nil
				return
			end
			r:Log(("  %s: the buff is on, %.1f s after sitting; %s"):format(Stamp(), GetTime() - satAt, AuraLine("Welcoming Campfire", WELCOMING)))
			r:Sleep(1)
			local s = ns.SleepBagState()
			r:Log("  " .. Stamp() .. ": " .. Line(s))
			r:Verdict((signals.CAMPFIRE_REST or 0) == 0, ("the fire was never hovered: CAMPFIRE_REST %d"):format(signals.CAMPFIRE_REST or 0))
			r:Verdict(s.campByFire == true and s.campByBuff == true, "the buff alone started the watch")
			if boosted then
				r:Sleep(5)
				s = ns.SleepBagState()
				r:Verdict(not s.wanted and not s.campSince, "Boosted Rest already on: no bar, as meant")
				r:Skip("the bar itself: Boosted Rest was on you, it can't show now")
				live = nil
				return
			end
			-- (Until it came and went: the share as it comes says whether the minute is right.)
			local ins, up, shot, before, came = 0, false, false, 0, nil
			local from = GetTime()
			while GetTime() - from < 80 and ns.SeatedAtCampfire() do
				s = ns.SleepBagState()
				local alpha = s.shown and s.alpha or 0
				if not up and alpha > 0.05 then
					up, ins = true, ins + 1
					r:Log(("  %s: bar FADES IN (number %d), %.1f s after sitting"):format(Stamp(), ins, GetTime() - satAt))
				elseif up and alpha <= 0.05 then
					up = false
					r:Log(("  %s: bar GONE"):format(Stamp()))
					if came then break end
				end
				if s.campGotAt and not came then
					came = GetTime()
					r:Log(("  %s: it came, %.1f s after sitting, the bar at %.2f just before"):format(Stamp(), came - satAt, before))
				elseif not came then
					before = s.share or 0
				end
				if not shot and alpha > 0.95 and GetTime() - from > 15 then
					shot = true
					r:Shot("the bar, sat without hovering the fire", { behind = s.frame })
				end
				r:Sleep(0.1)
			end
			r:Verdict(ins == 1, ("the bar came once: %d fade in(s)"):format(ins))
			if came then
				r:Verdict(before >= 0.93, ("nearly full as the buff came: %.2f"):format(before))
			else
				r:Skip("Camp Benefits or Boosted Rest never came (the game doesn't always give it), or you stood up")
			end
			LogOnYou(r, "at the end")
			live = nil
		end },
		-- B105 came back on v2.1.72 (player log 2026-12-24): each Camp Benefits
		-- gain was followed 2-3 s later by CAMP_BENEFITS_DONE "stood up", while
		-- they were sitting, and they sit without the fire's card button. These
		-- two steps sit the player's way and log what the stand-up read sees.
		{ key = "probe-sit", title = "sit your own way near the fire", run = function(r)
			live, start = r, GetTime()
			wipe(signals)
			ProbeHooks()
			if ns.IsResting() then
				r:WaitFor("Stand up first (jump), then sit again the way you always do: the sit key or /sit, NOT the card's button.",
					{ check = function() return not ns.IsResting() end })
			end
			r:WaitFor("Now sit down by the Welcoming Campfire with the sit key or /sit, and stay sitting. Turn the camera with the mouse as you normally would.",
				{ check = function() return ns.IsResting() end })
			r:Verdict(ns.IsResting() and true or false, "sitting")
		end },
		{ key = "probe-watch", title = "sitting: what clears resting after Camp Benefits comes", handsOff = true,
			say = "Hands off: stay sitting, about 3 minutes. Turn the camera as you normally would.", run = function(r)
			if not live then live, start = r, GetTime() end
			probe = { r = r, ring = {}, flips = 0, last = ns.IsResting() and true or false }
			LogOnYou(r, "as you sit")
			local had, lastEnds = Aura(CAMP_BENEFITS)
			local grants = 0
			local stamp0 = GetTime()
			while GetTime() - stamp0 < PROBE_WATCH do
				local resting = ns.IsResting() and true or false
				local sample = ProbeSample(resting)
				probe.ring[#probe.ring + 1] = ("%s %s"):format(Stamp(), sample)
				if #probe.ring > 16 then table.remove(probe.ring, 1) end
				if resting ~= probe.last then
					probe.last = resting
					probe.flips = probe.flips + 1
					r:Log(("  %s: RESTING %s. Samples before it:"):format(Stamp(), resting and "TRUE" or "FALSE"))
					for _, line in ipairs(probe.ring) do r:Log("      " .. line) end
				end
				local has, ends = Aura(CAMP_BENEFITS)
				local moved = ends and lastEnds and ends - lastEnds
				if has ~= had or (moved and math.abs(moved) > 0.5) then
					if (has and had == false) or (moved and moved > 5) then
						grants = grants + 1
					end
					r:Log(("  %s: %s (was on %s, end moved %s); resting %s"):format(Stamp(),
						AuraLine("Camp Benefits", CAMP_BENEFITS), tostring(had),
						moved and ("%.1f s"):format(moved) or "-", tostring(resting)))
				end
				had, lastEnds = has, ends
				r:Sleep(0.2)
			end
			r:Log(("probe: %d resting flip(s), Camp Benefits came or renewed %d time(s); CAMP_BENEFITS %d, DONE %d"):format(
				probe.flips, grants, signals.CAMP_BENEFITS or 0, signals.CAMP_BENEFITS_DONE or 0))
			r:Verdict(grants >= 1, "Camp Benefits came or renewed at least once")
			r:Verdict(probe.flips == 0, ("resting never flipped while sitting (%d flips)"):format(probe.flips))
			probe, live = nil, nil
		end },
		-- Hypothesis from the player (2026-12-24): an addon that thanks you when
		-- you get buffed would call DoEmote("THANK") a moment after the gain, and
		-- Camera.lua's OnEmote sets emoteEvent to nil for any emote that isn't a
		-- sit, so IsResting goes false while you still sit. This does it by hand:
		-- the emote 3 s after the gain, then watches whether the game keeps you
		-- seated (the buff renews at +60 s only while you sit) and what the card does.
		{ key = "thank-watch", title = "a thank you emote 3 s after Camp Benefits comes", handsOff = true,
			say = "Hands off: stay sitting, about 90 seconds. A /thank is sent for you after the buff arrives.", run = function(r)
			if not live then live, start = r, GetTime() end
			probe = { r = r, ring = {}, flips = 0, last = ns.IsResting() and true or false }
			ProbeHooks()
			LogOnYou(r, "as you sit")
			local had, lastEnds = Aura(CAMP_BENEFITS)
			local grants, thankAt, thanked, restedAfter = 0, nil, false, nil
			local welcomeWas

			local signalsFrom = { signals.CAMP_BENEFITS or 0, signals.CAMP_BENEFITS_DONE or 0 }
			local stamp0 = GetTime()
			while GetTime() - stamp0 < PROBE_WATCH and not (thanked and GetTime() > thankAt + THANK_AFTER) do
				local resting = ns.IsResting() and true or false
				if resting ~= probe.last then
					probe.last = resting
					probe.flips = probe.flips + 1
					r:Log(("  %s: RESTING %s (%s)"):format(Stamp(), resting and "TRUE" or "FALSE", ProbeSample(resting)))
				end
				local has, ends = Aura(CAMP_BENEFITS)
				local moved = ends and lastEnds and ends - lastEnds
				if has ~= had or (moved and math.abs(moved) > 0.5) then
					if (has and had == false) or (moved and moved > 5) then
						grants = grants + 1
						if not thankAt then thankAt = GetTime() + 3 end
						if thanked then restedAfter = GetTime() end
					end
					r:Log(("  %s: %s (end moved %s); resting %s"):format(Stamp(), AuraLine("Camp Benefits", CAMP_BENEFITS),
						moved and ("%.1f s"):format(moved) or "-", tostring(resting)))
				end
				had, lastEnds = has, ends
				-- (The Welcoming Campfire buff: what keeps the card up through the thank, B105 fix.)
				local welcomeOn = Aura(WELCOMING) == true or Aura(WELCOMING_OLD) == true
				if welcomeOn ~= welcomeWas then
					welcomeWas = welcomeOn
					r:Log(("  %s: Welcoming Campfire buff %s (SeatedAtCampfire %s)"):format(Stamp(),
						welcomeOn and "ON" or "OFF", tostring(ns.SeatedAtCampfire and ns.SeatedAtCampfire())))
				end
				if thankAt and not thanked and GetTime() >= thankAt then
					thanked = true
					r:Log(("  %s: sending /thank now (resting %s)"):format(Stamp(), tostring(resting)))
					pcall(DoEmote, "THANK", "none")
				end
				r:Sleep(0.2)
			end
			local gained = (signals.CAMP_BENEFITS or 0) - signalsFrom[1]
			local done = (signals.CAMP_BENEFITS_DONE or 0) - signalsFrom[2]
			r:Log(("thank probe: thanked %s, %d flip(s), Camp Benefits came or renewed %d time(s) (renewed again after the emote: %s); CAMP_BENEFITS %d, DONE %d"):format(
				tostring(thanked), probe.flips, grants, tostring(restedAfter ~= nil), gained, done))
			r:Verdict(thanked, "the emote was sent after Camp Benefits came")
			-- (The fix, 2026-12-24: the buff keeps the card up, the flip alone no longer ends it.)
			r:Verdict(thanked and done == 0, ("the card stayed after the /thank: CAMP_BENEFITS_DONE %d time(s)"):format(done))
			r:Verdict(gained <= 1, ("and did not reopen: CAMP_BENEFITS %d time(s)"):format(gained))
			probe, live = nil, nil
		end },
		-- The player's idea (2026-12-24): read "still seated" from the Welcoming
		-- Campfire buff (1289723, 60 s; on within 1 s of sitting, run qa4a7).
		-- Does its time left stay near 60 while you sit (renewed), including
		-- after a /thank, and run down once you stand? Then it can tell
		-- "up" within seconds, whatever emote is done.
		{ key = "campaura", title = "the Welcoming Campfire buff while seated, after a /thank, and after standing", handsOff = true,
			say = "Hands off while seated (about 20 s), then it asks you to stand (jump) and watches 20 s more.", run = function(r)
			if not live then live, start = r, GetTime() end
			local function Left()
				local has, ends, _, instance = Aura(WELCOMING)
				if not has then has, ends, _, instance = Aura(WELCOMING_OLD) end
				if not has then return has == false and "off" or "unreadable", nil, instance end
				return ends and ("%.1f"):format(ends - GetTime()) or "?", ends and ends - GetTime() or nil, instance
			end
			local function Phase(label, seconds, thankAfter)
				local t0, thanked, last = GetTime(), false, nil
				while GetTime() - t0 < seconds do
					local text, left, instance = Left()
					if thankAfter and not thanked and GetTime() - t0 >= thankAfter then
						thanked = true
						r:Log(("  %s: sending /thank now"):format(Stamp()))
						pcall(DoEmote, "THANK", "none")
					end
					local key = (instance or "-") .. (left and left > 50 and "+" or text)
					if (GetTime() - t0) % 2 < 0.25 or key ~= last then
						r:Log(("  %s: %s: Welcoming Campfire left %s s, instance %s, resting %s"):format(Stamp(), label,
							text, tostring(instance), tostring(ns.IsResting() and true or false)))
					end
					last = key
					r:Sleep(0.25)
				end
			end
			if not ns.IsResting() then
				r:WaitFor("Sit down by the Welcoming Campfire (sit key or /sit) and stay sitting.", { check = function() return ns.IsResting() end })
			end
			LogOnYou(r, "seated")
			-- (Run qbd59 sat at a fire with no such buff and read "off" for 20 s: the
			-- run would test nothing. Say so at once.)
			local waited = 0
			local function WelcomeOn() return Aura(WELCOMING) == true or Aura(WELCOMING_OLD) == true end
			while not WelcomeOn() and waited < 10 do
				r:Sleep(0.5)
				waited = waited + 0.5
			end
			if not WelcomeOn() then
				-- (The user says the buff is on his bar at this fire, 2026-12-24: so look at
				-- EVERY aura one by one, a bad one no longer ends the list, and by name.)
				for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
					for i = 1, 60 do
						local okAura, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, filter)
						if not okAura then r:Log(("  dump %s %d: call failed"):format(filter, i)) break end
						if not aura then break end
						local okRead, text = pcall(function()
							return ("%s (%s) dur %s ends %s"):format(tostring(aura.name), tostring(aura.spellId),
								tostring(aura.duration), tostring(aura.expirationTime))
						end)
						r:Log(("  dump %s %d: %s"):format(filter, i, okRead and text or "unreadable (secret?)"))
					end
				end
				local okName, found = pcall(function() return AuraUtil and AuraUtil.FindAuraByName("Welcoming Campfire", "player", "HELPFUL") end)
				r:Log(("  by name: ok %s, found %s"):format(tostring(okName), tostring(found)))
				local okId, byId = pcall(C_UnitAuras.GetPlayerAuraBySpellID, WELCOMING)
				r:Log(("  by id %d: ok %s, got %s"):format(WELCOMING, tostring(okId), type(byId)))
				r:Fail("no Welcoming Campfire buff on you after 10 s seated: sit by a Welcoming Campfire (its tooltip says 'Welcoming Campfire'), not another fire")
				return
			end
			Phase("seated", 20, 8)
			local _, leftSeated = Left()
			r:Verdict(leftSeated ~= nil and leftSeated > 40, ("seated after the /thank: the buff has %s s left (renewed, near 60)"):format(
				leftSeated and ("%.0f"):format(leftSeated) or "-"))
			-- (A jump or a step, not IsResting: the /thank already made that false, run qbd59.)
			local askedAt = GetTime()
			r:WaitFor("Now stand up (jump) and stay still.", { check = function()
				return (jumpedAt and jumpedAt > askedAt) or ns.playerMoving == true
			end })
			Phase("standing", 20)
			local _, leftUp = Left()
			r:Log(("standing, 20 s on: the buff has %s s left"):format(leftUp and ("%.0f"):format(leftUp) or "off"))
			r:Verdict(leftUp == nil or leftUp < 50, "standing: the buff runs down or is gone")
			live = nil
		end },
	},
})
