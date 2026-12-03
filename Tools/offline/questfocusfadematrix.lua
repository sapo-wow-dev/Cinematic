-- The quest tracker's focus fade and the frames pass (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-03-quest-focus-fade.md):
--   python -I Tools/offline/run.py Tools/offline/questfocusfadematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/questfocusfadematrix.lua forever --base <ref>
-- Show just that quest (Quest tracker page) fades the other quests out and back
-- in (ns.QuestFocusTick, Frames.lua: focus.othersAlpha). With the tracker itself
-- at its alpha the frames pass counted as settled, so the tick slowed and the
-- others stepped at the pass's quiet 0.25 s. Now the focus says it's fading
-- (ns.questFocusFading) and the pass isn't settled while it is. Each cell: what
-- the focus tells the pass on a tick part way ("fading" or "settled").
-- focus: a quest revealed alone (the tracker hidden first: a reveal with it
-- up already shows it all, Focus), then the focus ending (shown for something
-- else: hovered, a fight) with the others fading back in, or still on (the
-- others at 0, settled). tracker: up, or hidden at that tick (the others then
-- jump, no fade). (The pass's own read of it, ns.UpdateFrames' settled: one
-- line, not run here: the run in game.)
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
-- (Loaded each file on its own, a load error warned, as settleholdmatrix.lua:
-- a file another session is half way through editing doesn't stop it. Inline:
-- audit.py copies only its own harness into the old code's tree.)
local T = { now = 1000, fight = false }
package.path = "Tools/offline/?.lua;" .. package.path
T.wow = dofile("Tools/offline/wow.lua")
T.wow.Install(client)
T.ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk, err = loadfile((line:gsub("\\", "/")))
		local ok, runErr = chunk ~= nil, err
		if chunk then ok, runErr = pcall(chunk, "Cinematic", T.ns) end
		if not ok then T.wow.Warn(line .. ": " .. tostring(runErr)) end
	end
end
T.wow.Fire("ADDON_LOADED", "Cinematic")
T.wow.Fire("PLAYER_LOGIN")
GetTime = function() return T.now end
InCombatLockdown = function() return T.fight end
UnitAffectingCombat = function() return T.fight end
function T.Advance(seconds) T.now = T.now + seconds end
local ns = T.ns
-- A stand-in tracker, as questwalkskip.lua's: one module, two quest blocks.
local function Part()
	local p = { alpha = 1 }
	p.GetAlpha = function(self) return self.alpha end
	p.SetAlpha = function(self, a) self.alpha = a end
	p.GetChildren = function() end
	return p
end
ns.Reachable = function(frame) return type(frame) == "table" end
local tracker = Part()
local section = Part()
section.usedBlocks = { quests = { [4242] = Part(), [4343] = Part() } }
tracker.modules = { section }
_G.ObjectiveTrackerFrame = tracker
-- luacheck: pop
local entry = { frame = tracker, alpha = 1, group = "quests", name = "ObjectiveTrackerFrame" }
ns.db.questRevealOnProgress, ns.db.questRevealOnlyThat, ns.db.handleQuests = true, true, true
ns.db.questRevealTime = 600

local function Tick(showAll, seconds)
	local stop = T.now + seconds
	while T.now < stop - 1e-6 do
		T.Advance(0.1)
		ns.questFocusFading = nil -- (as each frames pass starts)
		ns.QuestFocusTick(entry, showAll, 0.1, false)
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "quest-focus-fade",
	fixed = { client = client },
	dims = {
		{ "focus", { "ending", "on" } },
		{ "tracker", { "up", "hidden" } },
	},
	cell = function(c)
		entry.alpha = 1
		Tick(true, 3) -- (the focus off, others full: a clean start)
		entry.alpha = 0
		Tick(true, 1)
		ns.QuestFocusTick(entry, false, 0.1, false)
		ns.PerfQuestReveal()
		entry.alpha = 1 -- (the tracker up for the reveal, just that quest)
		Tick(false, 3)
		if not ns.PerfQuestFocusState() then return "no focus (stand-in)" end
		entry.alpha = c.tracker == "up" and 1 or 0
		-- (A tick: the focus ending (shown for something else), or still on.)
		ns.questFocusFading = nil
		ns.QuestFocusTick(entry, c.focus == "ending", 0.1, false)
		local out = ns.questFocusFading and "fading" or "settled"
		entry.alpha = 1
		Tick(true, 3)
		return out
	end,
	pins = {
		{ "", "settled" },
		-- (The others fading back in with the tracker up: the pass isn't settled.)
		{ "focus=ending tracker=up", "fading" },
	},
})
