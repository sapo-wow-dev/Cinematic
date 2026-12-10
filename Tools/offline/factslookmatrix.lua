-- The facts watch's look after an event (Frames.lua: tickTables.FactsLookDue,
-- ns.FramesWatch; the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-facts-look.md):
--   python -I Tools/offline/run.py Tools/offline/factslookmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/factslookmatrix.lua forever --base <ref>
-- A rule names one evented word, standing still out of a fight; the watch runs
-- every framesPass.WATCH (0.25 s). Its event comes just after a watch run; the
-- game's answer is there with the event, 0.125 s after (before the watch's
-- first look) or 0.3125 s after (after it, within the event's 0.5 s settle),
-- or nothing changes. The word: an event fact asked again on its event
-- (resting), one that waits for the facts' hold (dnd: polledBefore), or a
-- place word (dungeon: ZONE_CHANGED_NEW_AREA, ns.placeWatch's settle), or an
-- answer said changed with no game event (ns.EventFactChanged: /cine debug
-- commands, Dev/EventFactsTest.lua; fix card 2026-12-10-event-fact-changed.md). The
-- facts' hold short (0.1 s) or long (0.5 s, ns.SlowChecks); other code
-- working the facts out every frame (the nameplates) or only the watch.
-- Each cell: whether the watch woke the pass for the word (seen), or not
-- (missed); with nothing changed, whether it stayed quiet.
-- What's right: every change the facts take within the settle is seen; no
-- change, no wake. Before (b091cb5f) the watch looked once after the event:
-- an answer after that look, or facts held from before the event, went unseen
-- until the word's next event. Checkup 2026-12-09.
-- Time steps of 1/16 s: every sum exact.
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local now = 1000
local answers = { resting = false, dnd = false, dungeon = false }
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsAFK = function() return false end
	IsFalling = function() return false end
	UnitExists = function() return false end
	IsResting = function() return answers.resting end
	UnitIsDND = function() return answers.dnd end
	IsInInstance = function()
		if answers.dungeon then return true, "party" end
		return false, "none"
	end
end)
ns.OnTaxi = function() return false end
ns.InCalm = function() return false end
local slow = false
ns.SlowChecks = function() return slow end
local Matrix = dofile("Tools/offline/matrix.lua")

local KIND = {
	eventfact = { word = "resting", event = "PLAYER_UPDATE_RESTING" },
	heldfact = { word = "dnd", event = "PLAYER_FLAGS_CHANGED", unit = "player" },
	zone = { word = "dungeon", event = "ZONE_CHANGED_NEW_AREA" },
	-- (No game event: ns.EventFactChanged, as a debug command or the kit's test says an answer changed.)
	changed = { word = "resting", changed = "resting" },
}
local STEP, WATCH_STEPS = 1 / 16, 4
-- Only these words named (a rule each): the cell's state, nothing else asking for looks.
for key in pairs(ns.factsUsed) do ns.factsUsed[key] = nil end
for _, kind in pairs(KIND) do ns.CompileRule(kind.word) end

local step, woke = 0, {}
local others = false
-- One frame: the answer set by its time, other code's facts, the watch on its beat.
local function Frame(changeAt, kind)
	now = now + STEP
	step = step + 1
	if changeAt and now >= changeAt and not answers[kind.word] then answers[kind.word] = true end
	if others then ns.RuleFactsNow() end
	if step % WATCH_STEPS == 0 then
		local wake = ns.FramesWatch(nil, true)
		if wake then woke[#woke + 1] = wake end
	end
end
local function Fire(kind)
	if kind.changed then return ns.EventFactChanged(kind.changed) end
	wow.Fire(kind.event, kind.unit)
end
local function Frames(n, changeAt, kind)
	for _ = 1, n do Frame(changeAt, kind) end
end

Matrix.Run({
	name = "facts-look",
	fixed = { client = client },
	dims = {
		{ "kind", { "eventfact", "heldfact", "zone", "changed" } },
		{ "answer", { "with", "soon", "settling", "none" } },
		{ "hold", { "short", "long" } },
		{ "others", { "frame", "none" } },
	},
	cell = function(c)
		local kind = KIND[c.kind]
		-- (Settled: every answer false, every event long past, the watch's last values false.)
		slow, others = c.hold == "long", c.others == "frame"
		for word in pairs(answers) do answers[word] = false end
		for _, k in pairs(KIND) do Fire(k) end
		Frames(48)
		while step % WATCH_STEPS ~= 0 do Frames(1) end
		-- (Quiet now: a few more watch runs, none must wake.)
		woke = {}
		Frames(WATCH_STEPS * 4)
		if #woke > 0 then return "woke before the event: " .. woke[1] end
		-- (The event one frame after a watch run.)
		Frames(1)
		local at = now
		local changeAt
		if c.answer == "with" then
			answers[kind.word] = true
		elseif c.answer == "soon" then
			changeAt = at + 2 * STEP -- (0.125 s: before the watch's first look)
		elseif c.answer == "settling" then
			changeAt = at + 5 * STEP -- (0.3125 s: after it, within the 0.5 s settle)
		end
		Fire(kind)
		Frames(48, changeAt, kind) -- (3 s)
		local saw = false
		for _, word in ipairs(woke) do
			if word == kind.word then saw = true end
		end
		if c.answer == "none" then return #woke == 0 and "quiet" or ("woke: " .. woke[1]) end
		return saw and "seen" or "missed"
	end,
	pins = {
		{ "", "seen" },
		{ "answer=none", "quiet" },
	},
})
-- luacheck: pop
