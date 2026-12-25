-- Range Vision by the game's range events (Range Vision's cost work,
-- 2026-12-02, the user: everything event based, nothing running when off,
-- only for a target it can answer for, only what's on):
--   python -I Tools/offline/run.py Tools/offline/rangevisionevents.lua [forever|retail]
-- Off: a click, a plate, a target change run none of it. A friend, a dead
-- target: nothing runs, no range check on. An enemy standing still: nothing
-- each frame, a slow watch, one range check on (the steps' spells only with a
-- look that shows steps). Walking in or out: the game's event; one missed:
-- caught by the once-a-second ask. Its Show in row, a setting (window open:
-- at once; closed: within a second), Show after's timer, a pulse, a death.
-- Each look's draw makes no garbage and touches only its own frames.
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, RH, RL, Check, Run, Answer = env.ns, env.RH, env.RL, env.Check, env.Run, env.Answer
-- (A setting written: the player's own, and what it starts as.)
local D = setmetatable({}, { __index = ns.DEFAULTS, __newindex = function(_, key, value) ns.DEFAULTS[key], ns.db[key] = value, value end })

local function Count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local function Ids(t)
	local list = {}
	for id in pairs(t) do list[#list + 1] = id end
	table.sort(list)
	return table.concat(list, ",")
end
local function S() return RH.State() end
local function Quiet()
	local s, l = S(), RL.State()
	return not s.perFrame and not l.watching
end

env.EventMode()
Check(S().eventMode, "the game's range event used")
local cineOn, rowSays = false, true
ns.IsCineModeOn = function() return cineOn end
ns.RowOnNow = function(key) return key:sub(1, 6) == "range:" and rowSays end -- (every place's row)
local settingsOpen = false
ns.OurSettingsShown = function() return settingsOpen end

-- Off: nothing of it runs.
ns.db.handleRangeHint = false
ns.RangeHintRefresh()
Run(0.5)
local checks, events, asked = RH.stats.checks, RH.stats.events, env.asked
env.wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
env.wow.Fire("NAME_PLATE_UNIT_ADDED", "target")
env.wow.Fire("NAME_PLATE_UNIT_REMOVED", "target")
Answer(116, false)
env.Target(true)
Run(1.5)
Check(RH.stats.checks == checks and RH.stats.events == events and env.asked == asked,
	("off: a click, a plate, a target: nothing asked (checks +%d, events +%d, game asked +%d)"):format(
	RH.stats.checks - checks, RH.stats.events - events, env.asked - asked))
Check(Quiet() and not S().slowWatch and env.LiveTickers() == 0, "off: no loop, no watch, no timer")
Check(Count(env.checksOn) == 0, "off: no range check on")
Check(not RL.State().made, "off: the looks' frames never made")
local heard = 0
for _, on in pairs(RL.State().listening) do if on then heard = heard + 1 end end
Check(heard == 0, "off: the looks listen to no event")

-- On, the mark under you (as the spell icon: the Mark choice gone
-- 2026-12-05; the ripple pulses while out now, its rest checked in
-- rangelooks.lua), an enemy two steps out.
ns.db.handleRangeHint = true
env.Only("rangeLookSpell")
env.Target(false)
Answer(116, false)
Answer(133, false)
Answer(2136, false)
env.Target(true)
Run(2)
local s = S()
Check(s.out and s.why == "out of range" and (rawget(RH.mark, "_a") or 0) == 1, "an enemy out of range: the chevron up")
Check(Quiet() and s.slowWatch, "standing still: nothing each frame, the slow watch on")
Check(Ids(env.checksOn) == "116", "one range check on: the spell (no look shows steps): " .. Ids(env.checksOn))
asked = env.asked
local ticks, drawn = env.ticks, RL.State().drawn
Run(4)
-- (Once a second at most: the settings read again, a setting changed by a /run shows.)
Check(RL.State().drawn - drawn <= 5, "4 s standing still: the looks drawn " .. RL.State().drawn - drawn
	.. " times (once a second, for a setting changed)")
Check(env.asked - asked <= 5, ("4 s standing still: the game asked %d times (once a second)"):format(env.asked - asked))
Check(env.ticks - ticks <= 17, ("4 s: %d slow watch ticks (4 a second)"):format(env.ticks - ticks))
-- (The replay bench, 2026-12-02: starting and stopping the loops with
-- ns.SetOnUpdate made 5 KB a second of wrappers. Standing still: none.)
collectgarbage("collect")
Run(1, 1 / 60) -- (a second first: what the steps before left settles)
collectgarbage("stop")
local kb0 = collectgarbage("count")
Run(2, 1 / 60)
local restBytes = (collectgarbage("count") - kb0) * 1024 / 2
collectgarbage("restart")
Check(restBytes < 64, ("standing still: %.0f bytes of garbage a second (watch ticks, the once-a-second ask and draw)"):format(
	restBytes))

-- Walking in: the game's event, then the fade out, then rest.
checks = RH.stats.checks
Answer(116, true)
Run(0.05)
Check(S().why == "in range" and RH.stats.checks == checks + 1, "walked in: the event, one check (" .. S().why .. ")")
Check(S().perFrame, "the chevron fades out each frame")
Run(1.2) -- (the mark's 0.35 s fade)
Check((rawget(RH.mark, "_a") or 0) == 0 and Quiet(), "faded out, then rests")
-- Another spell's event (the Cooldown Manager's): nothing asked.
checks = RH.stats.checks
env.wow.Fire("SPELL_RANGE_CHECK_UPDATE", 9999, false, true)
Run(0.05)
Check(RH.stats.checks == checks, "another spell's range event: nothing asked")
-- A missed event: the once-a-second ask catches it.
local caught = RH.stats.caught
Answer(116, false, true)
-- (1.25 s for the once-a-second ask, then the out answer's 0.25 s confirm, 2026-12-22: an in-range
-- place told "out" is asked again before it shows.)
Run(1.6)
Check(S().why == "out of range" and RH.stats.caught == caught + 1, "a change with no event: caught within 1.5 s (caught "
	.. (RH.stats.caught - caught) .. ")")
Run(1)

-- Its Show in row: hidden and back, no loop left running.
cineOn, rowSays = true, false
Run(0.6)
Check((rawget(RH.mark, "_a") or 1) == 0, "its row says not here: hidden")
rowSays = true
Run(0.6)
Check((rawget(RH.mark, "_a") or 0) == 1 and Quiet(), "its row says here: shown, then rests")
cineOn = false

-- A setting: with a settings window open, within a quarter second; closed, within a second.
settingsOpen = true
D.rangeHintAlpha = 0.5
Run(0.3)
Check(math.abs((rawget(RH.mark, "_a") or 0) - 0.5) < 0.01, "a setting, window open: shown within 0.3 s")
settingsOpen = false
D.rangeHintAlpha = 0.8
Run(1.3) -- (the once-a-second ask, on the watch's quarter-second tick: 1.25 s at most)
Check(math.abs((rawget(RH.mark, "_a") or 0) - 0.8) < 0.01, "a setting, window closed: shown within 1.25 s")
D.rangeHintAlpha = 1
Run(1.1)

-- Show after (a timer, nothing each frame while it waits).
D.rangeHintDelay = 0.5
Answer(116, true)
Run(1)
Answer(116, false)
Run(0.3)
Check((rawget(RH.mark, "_a") or 0) == 0 and not S().perFrame, "Show after 0.5: waiting, nothing each frame")
Run(0.6)
Check((rawget(RH.mark, "_a") or 0) > 0, "Show after 0.5: up on time")
D.rangeHintDelay = 0
-- A pulse runs each frame while it pulses.
D.rangeHintPulse = "always"
ns.RangeHintRefresh()
Run(1)
Check(S().perFrame, "Pulse always: drawn each frame")
D.rangeHintPulse = "off"
ns.RangeHintRefresh()
Run(1)
Check(Quiet(), "Pulse off: rests again")

-- Its death: the game's health event, then nothing.
env.target.dead = true
env.wow.Fire("UNIT_HEALTH", "target")
Run(0.1)
Check(S().why == "target dead", "the target died: seen at once (" .. S().why .. ")")
Run(1)
Check(Quiet() and not S().slowWatch and Count(env.checksOn) == 0, "dead: no loop, no watch, no range check")
-- A friend (no answer): the same.
env.Target(false)
Answer(116, nil)
Answer(133, nil)
Answer(2136, nil)
env.Target(true)
Run(1)
Check(S().why == "no answer" and Quiet() and not S().slowWatch and Count(env.checksOn) == 0,
	"a friend: no loop, no watch, no range check (" .. S().why .. ")")
-- A friend the spell answers for (one that also heals): still nothing.
env.Target(false)
Answer(116, false)
Answer(133, false)
Answer(2136, false)
local askedBefore = env.asked
env.Target(true, false, true)
Run(2)
Check(S().why == "not an enemy" and not S().out and Quiet() and not S().slowWatch and Count(env.checksOn) == 0
	and env.asked == askedBefore,
	("a friend the spell answers for: not an enemy, no mark, no loop, no watch, no range check, not asked (%s, asked %d)")
	:format(S().why, env.asked - askedBefore))
-- It turns hostile (a duel): the game's flags event, then watched.
env.target.friend = false
env.wow.Fire("UNIT_FLAGS", "target")
Run(0.2)
Check(S().why == "out of range" and S().out and Count(env.checksOn) > 0,
	"turned hostile: its flags event, out of range, checked (" .. S().why .. ")")
-- No spell on your bars: the same.
env.Target(false)

-- A look that shows steps: the longer spells' checks too, steps counted.
Answer(116, false)
Answer(133, false)
Answer(2136, false)
env.Only("rangeLookTrail:dots")
env.Target(true)
Run(1)
Check(Ids(env.checksOn) == "116,133" and S().steps == 2,
	("the trail: Frostbolt's and Fireball's checks (%s), two steps (%s)"):format(Ids(env.checksOn), tostring(S().steps)))
Answer(133, true)
Run(1)
Check(S().steps == 1 and Quiet(), "Fireball's event: one step, then rests")
env.Only("rangeLookSpell")
Run(0.1)
Check(Ids(env.checksOn) == "116", "back to the spell icon: Fireball's check off (" .. Ids(env.checksOn) .. ")")

-- Each look's draw: no garbage, and only its own frames touched.
-- (2026-12-05: the ripple a choice, the vignette new; arc, warm, haze, top gone.)
local LOOKS = { "rangeLookTrail:dots", "rangeLookTrail:chevrons", "rangeLookReticle", "rangeLookRippleYou",
	"rangeLookBrackets", "rangeLookVignette", "rangeLookLetterbox", "rangeLookBreathe", "rangeLookLean" }
local regions = env.Regions()
local function Touched()
	local list = {}
	for _, each in ipairs(regions) do
		if rawget(each.region, "_touched") then list[#list + 1] = each end
		rawset(each.region, "_touched", nil)
	end
	return list
end
for _, name in ipairs(LOOKS) do
	local look = name:match("^[^:]+")
	Answer(133, false)
	Answer(116, false)
	env.Only(name)
	Run(1)
	-- Garbage: 30 draws mid-fade (steps moving), the collection paused.
	Answer(133, true)
	Run(0.05)
	collectgarbage("collect")
	collectgarbage("stop")
	-- (The first draw's own is left out: 2176 bytes in the first look's first draw after a
	-- collection, 2026-12-22: not garbage of ours (a line hook put it at the call into DrawTrail, no
	-- table or string made there): the collection shrank Lua's stack and the first deep call grows it
	-- back, once. None in the 29 after it. A look that makes garbage
	-- does it in each draw, so the 29 show it. Cleanup v2.1.72: the same 2176 bytes came once in
	-- the 29 of rangeLookTrail:dots under load, the stack's regrowth landing on a later draw: three
	-- warm-up draws, not one. 2026-12-25: 2592 bytes on retail, every run, in no draw after: the stack grown back
	-- here first, so it can't land in the 29.)
	local function Deep(n) return n > 0 and 1 + Deep(n - 1) or 0 end
	Deep(60)
	for _ = 1, 3 do RL.Draw(0.002) end
	local before = collectgarbage("count")
	for _ = 1, 29 do RL.Draw(0.002) end
	local kb = collectgarbage("count") - before
	collectgarbage("restart")
	Check(kb <= 0, ("%s: no garbage drawing (%.0f bytes in 29 draws)"):format(name, kb * 1024))
	-- Frames touched while it moves: its own (and the holders) only.
	Run(1)
	Answer(133, false)
	Touched()
	env.record = true
	Run(0.5)
	env.record = false
	local strays = {}
	for _, each in ipairs(Touched()) do
		if each.look ~= look and each.look ~= "frame" then strays[#strays + 1] = each.name end
	end
	Check(#strays == 0, name .. ": only its own frames touched" .. (#strays > 0 and (" (also " .. table.concat(strays, ", ") .. ")") or ""))
end

-- The master gate (the user 2026-12-03, brackets on a Southshore Guard:
-- "nothing in range vision should work on friendly targets, only alive and
-- attackable enemy"). Each look out of range on an enemy (shown), then the
-- target swapped for a friend the spell answers for, then a corpse: nothing
-- of any look, at once. And the Settings Test on a friend: no plate look.
-- (Eased: the look's own, st.k is the most of every look's, the ones off too.)
local function Eased(name)
	local id = ns.RANGE_LOOK_STYLE_OF[name:match("^[^:]+")]
	return id and RL.State().kOf[id] or 0
end
local function NothingOn(name, label)
	local st, hint = RL.State(), S()
	local lit = 0
	for _, t in ipairs(RL.frames.pips) do if env.Visible(t) and (rawget(t, "_a") or 1) > 0.05 then lit = lit + 1 end end
	-- (The reticle's rows, hooks and dot: 2026-12-04.)
	for _, list in ipairs({ RL.frames.retRows, RL.frames.retHooks, { RL.frames.retDot } }) do
		for _, t in ipairs(list) do if env.Visible(t) and (rawget(t, "_a") or 1) > 0.05 then lit = lit + 1 end end
	end
	local k = Eased(name)
	return hint.foe == false and not st.plateShown and k == 0 and lit == 0 and not st.breathedOut and st.leanShare == 0,
		("%s: %s (foe %s, why %s, plate %s, eased %.2f, trail lit %d, breathed %s, lean %.2f)"):format(name, label,
		tostring(hint.foe), tostring(hint.why), tostring(st.plateShown), k, lit, tostring(st.breathedOut), st.leanShare)
end
for _, name in ipairs(LOOKS) do
	Answer(116, false)
	Answer(133, false)
	Answer(2136, false)
	env.Only(name)
	env.Target(true)
	Run(1.5)
	local live = RL.State()
	Check(S().foe == true and (Eased(name) > 0 or live.breathedOut or live.leanShare > 0),
		("%s: on an enemy out of range, shown (eased %.2f)"):format(name, Eased(name)))
	env.Target(true, false, true)
	Run(0.05)
	local plateAtOnce = RL.State().plateShown
	Run(1.5)
	local ok, text = NothingOn(name, "a friend the spell answers for")
	Check(ok and not plateAtOnce, text .. (plateAtOnce and ", plate still up a frame after" or ""))
	env.Target(true)
	Run(1.5)
	env.target.dead = true
	env.wow.Fire("UNIT_HEALTH", "target")
	Run(1.5)
	Check(NothingOn(name, "the enemy died"))
end
env.Only("rangeLookBrackets")
env.Target(true, false, true)
RL.Test(true)
Run(1)
Check(not RL.State().plateShown, "the Settings Test with a friend targeted: no brackets on its plate")
RL.Test(false)
Run(0.5)
env.Target(false)
env.Only("rangeLookSpell")
Run(0.5)

-- Off again, no refresh: it stops by itself, its checks off.
ns.db.handleRangeHint = false
Run(1.1)
Check(Quiet() and not S().slowWatch and Count(env.checksOn) == 0 and env.LiveTickers() == 0,
	"turned off with no refresh: everything stops, its checks off")
env.Done("rangevisionevents")
