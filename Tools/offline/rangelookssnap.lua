-- Range Vision's looks as they look, pinned (Range Vision's cost work,
-- 2026-12-02, the user: "keep every look exactly as it looks now"):
--   python -I Tools/offline/run.py Tools/offline/rangelookssnap.lua [forever|retail]
-- Each look alone (and the chevron alone), a walk in: two steps out, one,
-- coming into range, in range, the target gone. At each moment every frame
-- of the looks that's on screen, with its texture, color, gradient, size,
-- points and alpha, is compared with Tools/offline/rangelooks-snapshot.txt
-- (made from the code before the cost work: a change here is a change on
-- screen). Played twice: as the old per-frame watch runs (a client without
-- the game's range event, the Test, Edit Mode), every moment; then by the
-- game's range events, the settled moments (a one-shot's moment comes a
-- frame or two sooner with events: the answer isn't waited for).
-- RANGE_SNAP_WRITE=<file> writes the moments instead of comparing.
RANGE_ENV_RECORD = true -- luacheck: ignore 111
local env = dofile("Tools/offline/rangevisionenv.lua")
env.AsBefore()
local Check, Run, Answer, RL = env.Check, env.Run, env.Answer, env.RL

-- (Trimmed 2026-12-05, the user's notes: the Mark, Arc of dots, Warm edge,
-- Focus pull, Top edge, One edge flash and the Streak / Comet line gone;
-- the ripple a choice that pulses while out; the vignette new; the line's
-- shape a list. most = 4: the trail as it was, its Most marks then 4.)
local SETUPS = {
	{ "spell icon", "rangeLookSpell" },
	{ "trail dots", "rangeLookTrail:dots", most = 4 },
	{ "trail chevrons", "rangeLookTrail:chevrons", most = 4 },
	{ "trail one chevron", "rangeLookTrail:chevrons" },
	{ "ripple", "rangeLookRippleYou", pulses = true },
	{ "brackets", "rangeLookBrackets" },
	{ "vignette", "rangeLookVignette" },
	{ "letterbox", "rangeLookLetterbox" },
	{ "letterbox feathered", "rangeLookLetterbox", feather = 6 },
	{ "breathe", "rangeLookBreathe" },
	{ "lean", "rangeLookLean" },
	{ "click tracer", "rangeLookClickLine:tracer", click = true },
	{ "click bolt", "rangeLookClickLine:bolt", click = true },
	{ "click lightning", "rangeLookClickLine:lightning", click = true },
	{ "brackets, vignette, trail", "rangeLookBrackets", "rangeLookVignette", "rangeLookTrail:dots", most = 4 },
}
-- (Moments a one-shot is mid-play: compared in the per-frame watch only.)
local MOVING = { arrive = true, click = true }

local function Play(setup, out, settledOnly)
	local name = setup[1]
	-- (Its default: the Style page is off here, so looks read their defaults.)
	env.ns.db.rangeLookLetterboxFeather = setup.feather or 0
	env.ns.db.rangeLookTrailMost = setup.most or 1
	-- (The lightning's path is random: the same each play.)
	math.randomseed(7)
	env.Only(unpack(setup, 2))
	env.Target(false)
	Run(1.5)
	Answer(133, false)
	Answer(116, false)
	Answer(2136, false)
	env.Target(true)
	local function Moment(label)
		if settledOnly and MOVING[label] then return end
		-- (The ripple's rings while out: where one is in its play hangs on the
		-- frame the answer came, a frame sooner by events. Per-frame only.)
		if settledOnly and setup.pulses and label:find("out$") then return end
		out[#out + 1] = ("== %s @ %s"):format(name, label)
		for _, line in ipairs(env.Snapshot()) do out[#out + 1] = line end
	end
	if setup.click then
		-- (A screen as tall as this click's way to you, 50, 10 here: its Speed
		-- is seconds a screen height since 2026-12-12.)
		RL.frames.clickLayer.GetHeight = function() return math.sqrt(550 ^ 2 + 490 ^ 2) end
		RL.frames.clickLayer.GetWidth = function() return 1920 end -- (100 wide, it moved the click's place)
		RL.Click(600, 500)
		Run(0.2)
		Moment("click")
	end
	Run(1.0)
	Moment("two steps out")
	Answer(133, true) -- (Fireball reaches: one step)
	Run(1.0)
	Moment("one step out")
	Answer(116, true) -- (Frostbolt too: in range)
	Answer(2136, true)
	Run(0.15)
	Moment("arrive")
	Run(1.5)
	Moment("in range")
	env.Target(false)
	Run(1.5)
	Moment("gone")
end

local function Moments(settledOnly)
	local out = {}
	for _, setup in ipairs(SETUPS) do Play(setup, out, settledOnly) end
	return out
end

local write = os.getenv("RANGE_SNAP_WRITE")
local perFrame = Moments(false)
if write then
	local f = assert(io.open(write, "w"))
	f:write(table.concat(perFrame, "\n"), "\n")
	f:close()
	print("written: " .. write .. " (" .. #perFrame .. " lines)")
	return
end

local SNAP = "Tools/offline/rangelooks-snapshot.txt"
local want, wantSettled = {}, {}
do
	local skip = false
	local pulses = {}
	for _, setup in ipairs(SETUPS) do if setup.pulses then pulses[setup[1]] = true end end
	for line in io.lines(SNAP) do
		line = line:gsub("\r", "")
		want[#want + 1] = line
		local name, label = line:match("^== (.-) @ (.+)$")
		if label then skip = MOVING[label] or (pulses[name] and label:find("out$") ~= nil) or false end
		if not skip then wantSettled[#wantSettled + 1] = line end
	end
end
-- The first line that differs, and the moment it's in.
local function Compare(got, expected, what)
	local moment = "?"
	for i = 1, math.max(#got, #expected) do
		local a, b = got[i], expected[i]
		if a and a:find("^== ") then moment = a end
		if a ~= b then
			Check(false, ("%s: as before (first change in %s, line %d)\n    now:    %s\n    before: %s"):format(what,
				moment, i, tostring(a), tostring(b)))
			return
		end
	end
	Check(true, ("%s: every look as before (%d lines)"):format(what, #got))
end
Compare(perFrame, want, "the per-frame watch")
env.EventMode()
Compare(Moments(true), wantSettled, "by the game's range events, settled")
env.Done("rangelookssnap")
