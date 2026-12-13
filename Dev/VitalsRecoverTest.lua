-- /cine debug vitalsrecover: what keeps "still recovering" going after you
-- change form or fight on WoW Forever, where your health and power are secret
-- out of fights too (Frames.lua's IsPlayerRecovering goes by the change
-- events instead: any UNIT_HEALTH or UNIT_POWER_UPDATE in the last 3 s, 6 s
-- after a cast). That check holds your player frame up after a fight
-- ("when not full") and the Calm Timer's early end ("Exit Calm Timer when
-- healthy"). Support case 2026-12-07 (Daylight UI, druid in Cat Form): the
-- UI stayed up about 60 s after each fight, "healthy 58.2 sec after the
-- fight". Question: does a power event for a power you aren't showing (a cat
-- druid's mana coming back, its combo points) count, and for how long?
--
-- The test listens to the same events and works out both ways side by side,
-- the old way (every power event counts) and filtered (only the power you're
-- showing, UnitPowerType), each second, against the game's check. Run qfd23
-- (before the fix): MANA events held it 42 s, filtered 15 s. Since the fix
-- (Frames.lua's PowerCounts(kind), 2026-12-07) the game's check must match
-- "filtered".
--   1 form   (a druid) you shift into Cat Form once; then hands off for 45 s:
--            every health and power event with its power kind (secret or
--            not), and each second the game's check (ns.IsPlayerRecovering),
--            the "as now" and "filtered" answers. Says when each went quiet.
-- Into CinematicDB.vitalsRecoverTestLog. Dev copy only.
local _, ns = ...

local RECORD = 45 -- seconds after the shift
local TICK_WINDOW, RECOVERY_WINDOW, CAST_PAUSE = 3, 6, 5 -- (as Frames.lua's)

local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end

ns.TestKit.Define({
	name = "vitalsrecover",
	key = "vitalsRecoverTest",
	title = "After-fight recovery events",
	about = "which health and power events keep the player frame and Calm Timer up after a form change",
	needs = "A druid out of a fight, full health, in caster form",
	gamepad = false,
	files = { "Frames.lua" },
	context = function()
		local _, class = UnitClass("player")
		local _, token = UnitPowerType("player")
		return ("class %s, power %s (secret %s), calmTime %s, calmEndsAtFull %s, calmFullAfter %s"):format(
			tostring(class), tostring(token), tostring(Secret(token)), tostring(ns.db.calmTime),
			tostring(ns.db.calmEndsAtFull), tostring(ns.db.calmFullAfter))
	end,
	steps = {
		{ key = "form", title = "Cat Form, then 45 s of events",
			-- (Run qfd23, 2026-12-07: MANA 23, ENERGY 14, kind readable; as now 42 s,
			-- filtered 15 s. Run qd66f with the fix: game 14 s = filtered 14 s.)
			proven = "vitalsrecover run qd66f: the game's check matched energy only, 14 s (old way 30 s)",
			run = function(r)
			local _, class = UnitClass("player")
			if class ~= "DRUID" then return r:Skip("not a druid: " .. tostring(class)) end
			r:Fields("reads before", {
				health = function() return UnitHealth("player") end,
				mana = function() return UnitPower("player", 0) end,
				powerType = function() return select(2, UnitPowerType("player")) end,
				form = function() return GetShapeshiftForm() end,
			})
			-- (Our own listener, the same events as Frames.lua's vitals watcher.)
			local seen = { health = 0, counted = 0, other = 0, secretKind = 0 }
			local kinds = {}
			local lastAny, lastShown, lastCast = -math.huge, -math.huge, -math.huge
			local started
			local listen = CreateFrame("Frame")
			listen:RegisterUnitEvent("UNIT_HEALTH", "player")
			listen:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
			listen:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
			listen:SetScript("OnEvent", function(_, event, _, kind)
				local now = GetTime()
				if event == "UNIT_SPELLCAST_SUCCEEDED" then lastCast = now return end
				lastAny = now
				if event == "UNIT_HEALTH" then
					seen.health = seen.health + 1
					lastShown = now
					if started then r:Log(("%5.1f s UNIT_HEALTH"):format(now - started)) end
					return
				end
				local _, showing = UnitPowerType("player")
				local secretKind = Secret(kind) or Secret(showing)
				local name = secretKind and "<secret>" or tostring(kind)
				kinds[name] = (kinds[name] or 0) + 1
				if secretKind then seen.secretKind = seen.secretKind + 1 end
				if secretKind or kind == showing then
					seen.counted = seen.counted + 1
					lastShown = now
				else
					seen.other = seen.other + 1
				end
				if started then
					r:Log(("%5.1f s UNIT_POWER_UPDATE %s (showing %s)%s"):format(now - started, name,
						Secret(showing) and "<secret>" or tostring(showing),
						(secretKind or kind == showing) and "" or ": filtered out"))
				end
			end)
			local function Window(now)
				return now - lastCast < CAST_PAUSE + TICK_WINDOW and RECOVERY_WINDOW or TICK_WINDOW
			end
			r:WaitFor("Shift into Cat Form (once), then stand still: 45 s, hands off after", {
				events = { "UPDATE_SHAPESHIFT_FORM" },
				filter = function() return GetShapeshiftForm() ~= 0 end,
			})
			started = GetTime()
			r:Prompt("HANDS OFF: recording 45 s, stand still", nil, RECORD, nil, true)
			local quiet = { game = nil, asNow = nil, filtered = nil }
			for second = 1, RECORD do
				r:Sleep(1)
				local now = GetTime()
				local okGame, game = pcall(ns.IsPlayerRecovering)
				local asNow = now - lastAny < Window(now)
				local filtered = now - lastShown < Window(now)
				r:Log(("t=%2d game %s, as now %s, filtered %s"):format(second,
					okGame and tostring(game) or "err", tostring(asNow), tostring(filtered)))
				if okGame and game == false and not quiet.game then quiet.game = second end
				if not asNow and not quiet.asNow then quiet.asNow = second end
				if not filtered and not quiet.filtered then quiet.filtered = second end
				if asNow then quiet.asNow = nil end
				if filtered then quiet.filtered = nil end
				if okGame and game then quiet.game = nil end
			end
			listen:UnregisterAllEvents()
			local list = {}
			for name, n in pairs(kinds) do list[#list + 1] = name .. " " .. n end
			table.sort(list)
			r:Log(("events: health %d, power counted %d, power filtered out %d, kind secret %d; kinds: %s"):format(
				seen.health, seen.counted, seen.other, seen.secretKind, #list > 0 and table.concat(list, ", ") or "none"))
			r:Log(("quiet for good from: game's check %s s, as now %s s, filtered %s s (of %d)"):format(
				tostring(quiet.game or "never"), tostring(quiet.asNow or "never"), tostring(quiet.filtered or "never"), RECORD))
			r:Verdict(seen.health + seen.counted + seen.other > 0, "events heard after the shift")
			-- (Within a second: each is read once a second, a tick apart. Run qfd23,
			-- before the fix: the game's check matched "as now", 42 s. Fixed
			-- 2026-12-07, Frames.lua's PowerCounts(kind): it must match "filtered".)
			r:Verdict(seen.other > 0, ("hidden power events came (%d): the case the fix is for"):format(seen.other))
			r:Verdict(math.abs((quiet.game or RECORD + 1) - (quiet.filtered or RECORD + 1)) <= 1
				and (quiet.game or RECORD + 1) < (quiet.asNow or RECORD + 1),
				("the game's check goes quiet with the shown power only: game %s s, filtered %s s, the old way %s s"):format(
				tostring(quiet.game or "never"), tostring(quiet.filtered or "never"), tostring(quiet.asNow or "never")))
		end },
	},
})

-- /cine debug calmend: a fight's end, seen at the end, by the Calm Timer's
-- "Exit Calm Timer when healthy" and by the camera director asleep. Two fixes
-- from the checkup 2026-12-09, one fight:
--   Q6 (Tools/tests/vitals-recover.md; fix card
--     Tools/audits/2026-12-09-calm-fight-end.md): with no frame fading (the
--     frames pass resting) the tick's second half ran in a fight only at its
--     start, and the Calm Timer's "since the fight" counted from there; a
--     fight longer than the Calm Timer was never cut at full health. Now the
--     first run out of the fight stamps it.
--   Q1 (Tools/tests/camera-director.md; fix card
--     Tools/audits/2026-12-09-director-fight-end.md): the director asleep
--     after a decision in the fight heard nothing of its end and stamped it
--     whenever it next woke. Now it hears PLAYER_REGEN_ENABLED asleep.
--   1 fight  you start a fight and keep it going 8 s or more, then hands off.
--            Set for it: Calm Timer 4 s, Exit Calm Timer when healthy on, back
--            to full at once; the frames pass resting (Frames.lua's
--            ns.FramesPassWanted answering false, as with no row fading); your
--            health read as full (ns.IsPlayerRecovering false: this checks
--            the fight's end, not your health). Enable Cameras on as the fight
--            starts (the director awake, its decisions seeing the fight), off
--            2 s in (asleep, as a camera started by hand ending would leave it).
--            Checks: the Calm Timer cut within 1 s of the fight's end; the
--            asleep director's fight mark (ns.decideFightSeen) let go within
--            1 s of it.
--   2 timer  hands off, about 25 s (Q2, Q3 of Tools/tests/camera-director.md): a
--            C_Timer callback can come before its time by GetTime (the engine rule
--            forever.c_timer.early-by-gettime), and the resting director let its
--            step go then. 12 known moments stood in (ns.ScriptChatLeft: the
--            director's alone), each decided within 0.15 s; the director's own
--            count of early timers and by how much; and 120 timers of the test's
--            own, how many come early and by how much at most.
-- Into CinematicDB.calmEndTestLog. Dev copy only.
-- (In this file, not its own: a new .toc line needs a game restart.)

local FIGHT = 8 -- seconds asked for: twice the Calm Timer below
local CALM = 4

local saved = {}

ns.TestKit.Define({
	name = "calmend",
	key = "calmEndTest",
	title = "A fight's end: Calm Timer and the asleep camera director",
	about = "Exit Calm Timer when healthy after a long fight with nothing fading, and the director asleep through the end",
	needs = "Out of a fight, a mob you can fight for 8 s or more",
	gamepad = false,
	files = { "Core.lua", "Camera/Director.lua", "Camera/Camera.lua" },
	settings = { "calmTime", "calmEndsAtFull", "calmEndsAtFullPet", "calmFullAfter", "cameraModes" },
	context = function()
		return ("calmTime %s, calmEndsAtFull %s, calmFullAfter %s, cameraModes %s, director live %s"):format(
			tostring(ns.db.calmTime), tostring(ns.db.calmEndsAtFull), tostring(ns.db.calmFullAfter),
			tostring(ns.db.cameraModes), tostring(ns.DirectorLive and ns.DirectorLive()))
	end,
	putBack = function()
		if saved.wanted then ns.FramesPassWanted = saved.wanted end
		if saved.recovering then ns.IsPlayerRecovering = saved.recovering end
		if saved.endCalm then ns.EndCalm = saved.endCalm end
		if saved.chatLeft then ns.ScriptChatLeft = saved.chatLeft end
		if saved.watch then saved.watch:SetScript("OnUpdate", nil) end
		saved.wanted, saved.recovering, saved.endCalm, saved.chatLeft = nil, nil, nil, nil
	end,
	steps = {
		{ key = "fight", title = "one fight of 8 s or more, then hands off",
			proven = "q8589: a 26.6 s fight, cut 0.10 s after its end, the asleep director 0.21 s", run = function(r)
			r:Require(not InCombatLockdown(), "out of a fight to start")
			r:Set("calmTime", CALM)
			r:Set("calmEndsAtFull", true)
			r:Set("calmEndsAtFullPet", false)
			r:Set("calmFullAfter", 0)
			r:Set("cameraModes", true)
			-- (Nothing fading: the frames pass rests. Your health read as full.)
			saved.wanted, saved.recovering, saved.endCalm = ns.FramesPassWanted, ns.IsPlayerRecovering, ns.EndCalm
			ns.FramesPassWanted = function() return false end
			ns.IsPlayerRecovering = function() return false end
			local cutAt
			ns.EndCalm = function(...)
				cutAt = cutAt or GetTime()
				return saved.endCalm(...)
			end
			r:Sleep(1)
			local directorAwake = ns.DirectorLive and ns.DirectorLive()
			r:Log(("before the fight: director awake %s, frames resting %s"):format(tostring(directorAwake),
				tostring(ns.framesRested)))
			r:WaitFor(("Start a fight and keep it going for %d seconds or more, then finish it."):format(FIGHT),
				{ events = { "PLAYER_REGEN_DISABLED" } })
			local startAt = GetTime()
			r:Log(("fight started; director awake %s, its fight mark %s"):format(
				tostring(ns.DirectorLive and ns.DirectorLive()), tostring(ns.decideFightSeen)))
			-- (2 s in: Enable Cameras off, the director to sleep with the fight seen.)
			r:Sleep(2)
			local markBefore = ns.decideFightSeen
			r:Set("cameraModes", false)
			local t = GetTime()
			r:WaitFor(nil, { handsOff = true, check = function()
				return not (ns.DirectorLive and ns.DirectorLive()) or GetTime() - t > 2
			end })
			local asleep = not (ns.DirectorLive and ns.DirectorLive())
			local marked = ns.decideFightSeen
			r:Log(("2 s in: fight mark before %s; Enable Cameras off: director asleep %s, fight mark %s"):format(
				tostring(markBefore), tostring(asleep), tostring(marked)))
			r:WaitFor(("Keep fighting: at least %d s in all, then finish it (hands off after)."):format(FIGHT),
				{ events = { "PLAYER_REGEN_ENABLED" } })
			local endedAt = GetTime()
			local length = endedAt - startAt
			local markGoneAt
			r:WaitFor(nil, { handsOff = true, check = function()
				if not markGoneAt and not ns.decideFightSeen then markGoneAt = GetTime() end
				return (cutAt and markGoneAt) or GetTime() - endedAt > 3
			end })
			r:Log(("fight %.1f s (Calm Timer %d s); cut %s; director's fight mark let go %s"):format(length, CALM,
				cutAt and ("%.2f s after its end"):format(cutAt - endedAt) or "not in 3 s",
				markGoneAt and ("%.2f s after its end"):format(markGoneAt - endedAt) or "not in 3 s (still " .. tostring(ns.decideFightSeen) .. ")"))
			if length < CALM + 1 then
				r:Skip(("the fight was %.1f s, not longer than the Calm Timer (%d s): the long-fight case wasn't reached")
					:format(length, CALM))
			else
				r:Verdict(cutAt ~= nil and cutAt - endedAt < 1,
					"Exit Calm Timer when healthy: cut within 1 s of a fight longer than the Calm Timer, nothing fading")
			end
			if not (asleep and marked) then
				r:Skip("the director wasn't asleep with the fight seen (awake before: " .. tostring(directorAwake)
					.. "): its check left out")
			else
				r:Verdict(markGoneAt ~= nil and markGoneAt - endedAt < 1,
					"the director asleep: the fight's end seen within 1 s, not at its next wake")
			end
		end },
		{ key = "timer", title = "the resting director's timer coming early: no known moment missed", seconds = 25,
			proven = "qa2da: 11 of 11 moments within 0.018 s, one timer 0.9 ms early",
			handsOff = true, say = "Stand still out of a fight, hands off; about 25 s.", run = function(r)
			r:Require(not InCombatLockdown(), "out of a fight")
			r:Set("cameraModes", true)
			r:Sleep(1)
			r:Require(ns.DirectorLive() and ns.directorStats ~= nil, "the camera director on")
			-- (Timers of the test's own: how many come early, and by how much.)
			local own = { asked = 0, came = 0, early = 0, most = 0 }
			local function Ask(wait)
				local due = GetTime() + wait
				own.asked = own.asked + 1
				C_Timer.After(wait, function()
					local by = due - GetTime()
					own.came = own.came + 1
					if by > 0.0005 then own.early = own.early + 1 end
					own.most = math.max(own.most, by)
				end)
			end
			local stats = ns.directorStats
			local moment, decidedAt, last = 0, nil, stats.decides
			saved.chatLeft = ns.ScriptChatLeft
			ns.ScriptChatLeft = function()
				local left = moment - GetTime()
				return left > 0 and left or nil
			end
			saved.watch = saved.watch or CreateFrame("Frame")
			saved.watch:SetScript("OnUpdate", function()
				if stats.decides ~= last then
					last = stats.decides
					if not decidedAt and GetTime() >= moment then decidedAt = GetTime() end
				end
			end)
			local early0, rested, met, worst = stats.rest.early or 0, 0, 0, 0
			stats.rest.earliest = 0
			for i = 1, 12 do
				for j = 1, 10 do Ask(0.2 + 0.1 * j + 0.0037 * i) end
				moment, decidedAt = GetTime() + 1 + 0.0137 * i, nil
				ns.WakeDirector("test: a known moment")
				r:Sleep(0.3)
				local resting, _, why = ns.DirectorResting()
				r:Sleep(moment + 0.5 - GetTime())
				local late = decidedAt and decidedAt - moment
				if resting and why == "chat over" then
					rested = rested + 1
					if late and late <= 0.15 then met = met + 1 end
					worst = math.max(worst, late or 99)
				end
				r:Log(("moment %d: resting %s for %s; decided %s (for %s)"):format(i, tostring(resting), tostring(why),
					late and ("%.3f s after it"):format(late) or "NOT in 0.5 s", tostring(stats.lastWhy)))
			end
			local early = (stats.rest.early or 0) - early0
			r:Log(("ANSWER the director's timers early %d, by %.2f ms at most; the latest decision %.3f s"):format(early,
				(stats.rest.earliest or 0) * 1000, worst))
			r:Log(("ANSWER the test's own timers: %d of %d came, %d early by GetTime, by %.2f ms at most; fps %.0f"):format(
				own.came, own.asked, own.early, own.most * 1000, GetFramerate()))
			if rested == 0 then return r:Skip("the director never rested for the moment stood in: nothing checked") end
			r:Verdict(met == rested, ("every known moment decided within 0.15 s: %d of %d"):format(met, rested))
			if early == 0 then r:Log("(none of the director's came early this time: the fix's path not run)") end
		end },
	},
})
