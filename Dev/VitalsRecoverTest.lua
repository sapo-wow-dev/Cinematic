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
