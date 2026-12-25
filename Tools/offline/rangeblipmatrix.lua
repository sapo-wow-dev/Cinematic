-- Range Vision's false "out of range" (Papyrus 2026-12-19: the mark showed out of range
-- for about half a second while in range, then fixed itself; no /cine log, as the
-- range lines are only logged in detail mode):
--   python -I Tools/offline/run.py Tools/offline/rangeblipmatrix.lua [forever|retail]
-- Two parts.
--  1. The ring /cine log lists (RangeHint.lua's NoteChange, BlipLines): a real
--     crossing is written with its spell, the game's answer, its event and what led
--     to it; a click on a friend, no target, a place turned off write nothing; the ring
--     keeps the last 40 and its lines are as they should read.
--  2. Which sequences can show the mark for a moment while you're in range, measured:
--     BLIP lines say how long the mark was up (INFO, not PASS/FAIL: they are what the
--     fix has to change). The one thing pinned: Show after longer than the blip keeps
--     the mark down (the workaround for a player today).
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, RH, Check, Run, Answer = env.ns, env.RH, env.Check, env.Run, env.Answer
-- (A setting written: the player's own, and what it starts as.)
local D = setmetatable({}, { __index = ns.DEFAULTS, __newindex = function(_, key, value) ns.DEFAULTS[key], ns.db[key] = value, value end })

local function S() return RH.State() end
local function Up() return (rawget(RH.mark, "_a") or 0) > 0 end

env.EventMode()
Check(S().eventMode, "the game's range event used")
ns.IsCineModeOn = function() return false end
ns.RowOnNow = function(key) return key:sub(1, 6) == "range:" end
ns.db.handleRangeHint = true
env.Only("rangeLookSpell")
D.rangeHintDelay = 0

-- A sequence played in 50 ms frames: how long the mark was up, and its states.
-- steps: list of { seconds, function() ... end } run in order.
local function Play(steps)
	local up, frames = 0, 0
	for _, step in ipairs(steps) do
		if step[2] then step[2]() end
		local t = 0
		while t < step[1] - 1e-9 do
			Run(0.05)
			t = t + 0.05
			frames = frames + 1
			if Up() then up = up + 0.05 end
		end
	end
	return up, frames
end
local function Settle()
	Answer(116, true)
	env.Target(false)
	env.Target(true)
	Answer(116, true)
	Run(1)
end

-- ---------------------------------------------------------------------------
-- 1. The ring.
-- ---------------------------------------------------------------------------
local before = RH.Blips()
Check(before == 0, "nothing written before anything's been seen (" .. before .. ")")

-- A friend, then nothing: no write.
env.Target(true, false, true)
Answer(116, false)
Run(0.5)
env.Target(false)
Run(0.5)
Check(RH.Blips() == before, "a friend, then no target: nothing written (" .. RH.Blips() .. ")")

-- An enemy in range, then out, then in: a line for each side.
Answer(116, true)
env.Target(true)
Run(0.5)
local n0 = RH.Blips()
Answer(116, false)
Run(0.6) -- (out shows after its 0.25 s confirm)
Answer(116, true)
Run(0.3)
local lines = RH.BlipLines()
Check(RH.Blips() >= n0 + 2, ("a crossing out and back: lines written (%d new)"):format(RH.Blips() - n0))
local out, back
for _, line in ipairs(lines) do
	if line:find("out of range", 1, true) then out = line end
	if line:find(": in range", 1, true) then back = line end
end
Check(out and out:find("Frostbolt", 1, true) and out:find("game says out", 1, true), "its out line names the spell and the game's answer: "
	.. tostring(out))
Check(out and out:find("its event: out", 1, true) and out:find("by ", 1, true) and out:find("out for 0.25s before it showed", 1, true),
	"... the event's own claim, what led to it, and that it was asked again first")
Check(out and out:find("target +", 1, true), "... seconds since the target changed")
Check(back and back:find("game says in", 1, true) and back:find("its event: in", 1, true), "its in line: " .. tostring(back))

-- Another target: its first answer is a line too, with the target's age.
env.Target(true)
Run(0.3)
local last = RH.BlipLines()
Check(#last >= #lines, "a new target keeps the ring")

-- The ring keeps 40: the oldest go, newest last.
for _ = 1, 30 do
	Answer(116, false)
	Run(0.4) -- (past the confirm: it shows)
	Answer(116, true)
	Run(0.1)
end
lines = RH.BlipLines()
Check(#lines == 40, "the ring keeps the last 40 (" .. #lines .. ")")
Check(lines[#lines]:find("in range", 1, true) ~= nil, "newest last: " .. lines[#lines])

-- A place switched off writes nothing.
n0 = RH.Blips()
ns.db.handleRangeHint = false
ns.RangeHintRefresh()
Answer(116, false)
Run(0.5)
Check(RH.Blips() == n0, "Range Vision off: nothing written")
ns.db.handleRangeHint = true
ns.RangeHintRefresh()
Settle()

-- Written in the log: the section is registered, and shows the lines.
Check(ns.AddLogSection ~= nil, "ns.AddLogSection exists (Diagnostics.lua)")

-- ---------------------------------------------------------------------------
-- 2. Sequences that could show the mark while you're in range.
-- ---------------------------------------------------------------------------
local function Report(name, seconds)
	print(("INFO %s: BLIP %s (the mark up %.2f s)"):format(env.client, name, seconds))
end

-- (a) The game answers false for one frame, then true. Fixed 2026-12-22 (the confirm,
-- RangeHint.lua's Blip.Wait): an in-range place told out is asked again 0.25 s later.
Settle()
local up = Play({ { 0.05, function() Answer(116, false) end }, { 1, function() Answer(116, true) end } })
Check(up == 0, ("one false answer, then in range: the mark never shows (up %.2f s)"):format(up))
Settle()
up = Play({
	{ 0.1, function() Answer(116, false) end }, { 0.1, function() Answer(116, true) end },
	{ 0.1, function() Answer(116, false) end }, { 0.1, function() Answer(116, true) end },
	{ 0.2, function() Answer(116, false) end }, { 1, function() Answer(116, true) end },
})
Check(up == 0, ("false, true, false, true, false 0.2 s, true: never shows (up %.2f s)"):format(up))
-- Really out of range: shown, 0.25 s late and no later.
Settle()
local first
do
	local t = 0
	Answer(116, false)
	while t < 1 and not first do
		Run(0.05)
		t = t + 0.05
		if Up() then first = t end
	end
	Answer(116, true)
	Run(1)
end
Check(first and first >= 0.25 and first <= 0.45, ("really out of range: shown after %s s (0.25 to 0.45)"):format(
	first and ("%.2f"):format(first) or "never"))
-- A new target out of range: at once, not after the confirm (nothing was in range before).
Settle()
env.Target(false)
Run(0.5)
Answer(116, false, true)
env.Target(true)
first = nil
do
	local t = 0
	while t < 0.5 and not first do
		Run(0.05)
		t = t + 0.05
		if Up() then first = t end
	end
end
Check(first and first <= 0.15, ("a new target already out of range: shown after %s s (at once)"):format(
	first and ("%.2f"):format(first) or "never"))
-- The same, when the last target was in range (its answer must not be waited on).
Settle()
Answer(116, false, true)
env.Target(true)
first = nil
do
	local t = 0
	while t < 0.5 and not first do
		Run(0.05)
		t = t + 0.05
		if Up() then first = t end
	end
end
Check(first and first <= 0.15, ("another target, out of range, after one in range: shown after %s s (at once)"):format(
	first and ("%.2f"):format(first) or "never"))
Answer(116, true)
Run(1)

-- (b) A new target whose first answer is false and settles to true 0.2 s later
-- (quiet: the first answer came with the target, not as an event).
Settle()
up = Play({
	{ 0.2, function() Answer(116, false, true) env.Target(true) end },
	{ 1, function() Answer(116, true) end },
})
Report("a new target's first answer false, in range 0.2 s later", up)

-- (c) Auto's spell swaps: Fireball (35 yd) leaves your bars for a moment (a form,
-- a bar page, a spell swapped out), so Auto falls to Frostbolt (30), which says out.
-- (The environment picks Frostbolt; this one is Auto's own.)
ns.RangeHintPickSpell("auto")
Settle()
env.Answer(133, true)
env.Answer(116, false)
ns.RangeHintRefresh()
Run(1)
local autoWas = RH.Chosen()
Check(autoWas == 133 and not S().out, ("Auto is Fireball (35 yd), which reaches: in range (Auto %s, out %s)"):format(
	tostring(autoWas), tostring(S().out)))
up = Play({
	{ 0.5, function() env.bars[2] = nil env.wow.Fire("ACTIONBAR_SLOT_CHANGED") end },
	{ 1, function() env.bars[2] = 133 env.wow.Fire("ACTIONBAR_SLOT_CHANGED") end },
})
Report(("Auto: Fireball (35 yd) off your bars for 0.5 s, Frostbolt (30) says out (Auto was %s)"):format(tostring(autoWas)), up)
Check(RH.Chosen() == 133 and not S().out, "... Auto goes back to Fireball when it's back on your bars: in range")
ns.RangeHintPickSpell(116)
env.Answer(116, true)

-- (d) Really out of range, 2 s: the reference. Not a blip.
Settle()
up = Play({ { 2, function() Answer(116, false) end } })
Report("really out of range for 2 s (not a blip: the reference)", up)
Answer(116, true)
Run(1)

-- (e) Show after 0.6 s: the same blips as (a) and (b) never show. Pinned.
D.rangeHintDelay = 0.6
Settle()
up = Play({ { 0.05, function() Answer(116, false) end }, { 1.5, function() Answer(116, true) end } })
Check(up == 0, ("Show after 0.6 s: one false answer never shows the mark (up %.2f s)"):format(up))
Settle()
up = Play({
	{ 0.4, function() Answer(116, false, true) env.Target(true) end },
	{ 1.5, function() Answer(116, true) end },
})
Check(up == 0, ("Show after 0.6 s: a first answer false for 0.4 s never shows the mark (up %.2f s)"):format(up))
Settle()
up = Play({ { 1.5, function() Answer(116, false) end } })
Check(up > 0, ("Show after 0.6 s: really out of range still shows it, 0.6 s late (up %.2f s)"):format(up))
D.rangeHintDelay = 0

env.Done("rangeblipmatrix")
