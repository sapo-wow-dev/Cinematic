-- The minimap held up by a spot you stand near (UI/NodeSweep.lua cursor.Held), looked at again every half
-- second by a light timer (cursor.SpotCheck), not by waking the whole frames pass (ns.perfOld.spotHold).
-- Fix card Tools/audits/2026-12-28-minimap-spot-check.md. The real update tick on pretend time:
--   python -I Tools/offline/run.py Tools/offline/spothold.lua [forever|retail] < /dev/null
-- Each case is played the old way and the new, and sampled every tick: when the minimap is let go and when
-- the dot's name goes must be the same within a second, with far fewer whole passes. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local now, north = 100, 0
local timers, known = {}, true
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	IsModifierKeyDown = function() return false end
	IsFalling = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	UnitPosition = function() if known then return north, 0 end end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end, GetViewRadius = function() return 100 end },
		{ __index = function() return function() end end })
end)
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
rawset(Minimap, "IsVisible", function() return true end)
rawset(Minimap, "GetEffectiveAlpha", function() return 1 end)
-- luacheck: pop
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
ns.IsChatActive = function() return false end
ns.ChatCamImmersive = function() return false end
ns.CursorPosition = function() return 100, 100 end
ns.AnyUnitPartHidden = function() return false end
ns.EditModeActive = function() return false end
ns.OnTaxi = function() return false end
local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES or {}) do db[key] = true end
db.minimapDotNames, db.minimapNodesByCursor, db.mouseoverHold = true, true, 3
db.minimapDotNameOff, db.minimapDotRevealOff, db.minimapDotAdded, db.minimapDotLearned = "", "", "", ""
db.minimapDotGatherOnly, db.minimapDotUnknown = false, "reveal"
ns.BumpSettings()

local function Up(fn, wanted)
	for i = 1, 200 do
		local n, v = debug.getupvalue(fn, i)
		if not n then return nil end
		if n == wanted then return v end
	end
end
local cursor = Up(ns.DotNameUnasked, "cursor")
cursor.On = function() return db.minimapNodesByCursor == true end
cursor.NotReady = function() return "the test: no sweep" end
local revealHere = true
ns.IsMinimapRevealHere = function() return revealHere end

local ticker
for _, frame in ipairs(wow.frames) do
	if frame._events and frame._events.PLAYER_STARTED_MOVING and frame._events.PLAYER_LEVEL_UP
		and frame._events.NAME_PLATE_UNIT_ADDED then ticker = frame end
end
if ticker and not ticker._scripts.OnUpdate then wow.Fire("PLAYER_ENTERING_WORLD", true, false) end
local Tick = ticker and ticker._scripts.OnUpdate
Check("the tick found", Tick ~= nil)
if not Tick then os.exit(1) end
local passes, checks, answer, errors = 0, 0, false, 0
local update, asked, held = ns.UpdateFrames, ns.IsMinimapRevealed, cursor.Held
ns.UpdateFrames = function(...) passes = passes + 1 return update(...) end
ns.IsMinimapRevealed = function(...) answer = asked(...) return answer end
cursor.Held = function(...) checks = checks + 1 return held(...) end

local function Frame()
	now = now + 1 / 30
	local due = timers
	timers = {}
	for _, timer in ipairs(due) do
		if timer.at <= now then
			if not pcall(timer.fn) then errors = errors + 1 end
		else timers[#timers + 1] = timer end
	end
	pcall(Tick, ticker, 1 / 30)
end
local function Run(seconds, each)
	for i = 1, math.floor(seconds * 30 + 0.5) do
		if each then each(i / 30) end
		Frame()
	end
end
local dot = { w = 100, h = 34, font = "F", kinds = { ore = true },
	fits = { { { name = "Copper Vein", kind = "ore", skill = 1, from = "builtin" } } } }

ns.fadeDemo = true -- (frames as in CineMode)
Run(5)
-- One case: a spot found, then each(t) every tick. When it was let go, when the name went, the passes.
local function Play(old, seconds, each)
	ns.perfOld = old and { spotHold = true } or nil
	north, known, revealHere = 0, true, true
	db.minimapDotRevealOff, db.minimapNodesByCursor = "", true
	ns.CursorSweepLetGo()
	ns.framesWake = "test"
	Run(6)
	cursor.spot = { name = "a dot on the minimap", dot = dot, label = "Copper Vein", n = 0, w = 0, at = now }
	ns.framesWake = "minimap sweep found"
	Run(0.2)
	local out = { up = answer, letGo = nil, nameGone = nil, named = false }
	passes, checks = 0, 0
	Run(seconds, function(t)
		if not answer and not out.letGo then out.letGo = t end
		local tip = Up(ns.DotNameUnasked, "shownTip")
		local shown = tip and tip:IsShown() == true
		if shown then out.named = true elseif out.named and not out.nameGone then out.nameGone = t end
		if each then each(t) end
	end)
	out.passes, out.checks = passes, checks
	return out
end
local function Close(a, b) return a == b or (a and b and math.abs(a - b) <= 1) end
local function Say(t) return t and ("%.1f s"):format(t) or "never" end
local function Case(name, seconds, letGo, each)
	local was, is = Play(true, seconds, each), Play(false, seconds, each)
	print(("  %s: let go old %s new %s; name gone old %s new %s; whole passes old %d new %d"):format(name,
		Say(was.letGo), Say(is.letGo), Say(was.nameGone), Say(is.nameGone), was.passes, is.passes))
	Check(name .. ": up at first, both ways", was.up and is.up)
	Check(name .. ": let go as before", Close(was.letGo, is.letGo) and (is.letGo ~= nil) == letGo, Say(is.letGo))
	Check(name .. ": the name goes as before", was.named and is.named and Close(was.nameGone, is.nameGone), Say(is.nameGone))
	return was, is
end

-- The audit kit's matrix: when the minimap and the dot's name go, each within a second of its time.
local function At(t, about) return t == nil and "never" or math.abs(t - about) <= 1 and ("about %g s"):format(about) or Say(t) end
local STATES = {
	standing = { 30 },
	away = { 20, 13, function(t) if t > 10 then north = 200 end end },
	unticked = { 15, 5.6, function(t) if t > 5 then db.minimapDotRevealOff = "Copper Vein" end end },
	gathered = { 15, 7.8, function(t) if t > 5 then cursor.spot = nil end end },
	unknown = { 15, 7.8, function(t) if t > 5 then known = false end end },
	off = { 15, 7.8, function(t) if t > 5 then db.minimapNodesByCursor = false end end },
}
local cells = dofile("Tools/offline/matrix.lua").Run({
	name = "minimap-spot-check",
	fixed = { client = client },
	dims = { { "state", { "standing", "away", "unticked", "gathered", "unknown", "off" } } },
	cell = function(c)
		local state = STATES[c.state]
		local out = Play(false, state[1], state[3])
		return ("up=%s let go %s, name gone %s"):format(tostring(out.up), At(out.letGo, state[2] or 0), At(out.nameGone, 3))
	end,
	pins = {
		{ "", "up=true let go about 7.8 s, name gone about 3 s" },
		{ "state=standing", "up=true let go never, name gone about 3 s" },
		{ "state=away", "up=true let go about 13 s, name gone about 3 s" },
		{ "state=unticked", "up=true let go about 5.6 s, name gone about 3 s" },
	},
})
if os.getenv("MATRIX_NOPINS") == "1" then return end
fails = fails + (cells and cells.fails or 0)

local was, is = Case("standing by it 30 s", 30, false)
Check("standing: the old way ran a pass each half second", was.passes >= 50, was.passes)
Check("standing: now only the safety timer's", is.passes <= 10, is.passes)
Check("standing: still looked at each half second", is.checks >= 50, is.checks)
Case("walking away at 10 s", 20, true, function(t) if t > 10 then north = 200 end end)
Case("two minutes by it", 130, true)
Case("Reveal unticked at 5 s", 15, true, function(t) if t > 5 then db.minimapDotRevealOff = "Copper Vein" end end)
Case("the spot gathered at 5 s", 15, true, function(t) if t > 5 then cursor.spot = nil end end)
Case("your place unknown from 5 s", 15, true, function(t) if t > 5 then known = false end end)
Case("the sweep switched off at 5 s", 15, true, function(t) if t > 5 then db.minimapNodesByCursor = false end end)
-- (A pass that doesn't ask: the light look stops, no timer left going round.)
Play(false, 3)
answer, revealHere = false, false
ns.framesWake = "test"
Run(2)
checks = 0
Run(5)
Check("the reveal not asked for: the light look stops", checks == 0 and not cursor.spotOut, checks)
revealHere = true
ns.framesWake = "test"
Run(3)
Check("asked again, the spot still there: up, and looked at again", answer and checks >= 4, checks)
local out = 0
for _, timer in ipairs(timers) do if timer.fn == cursor.SpotCheck then out = out + 1 end end
Check("one timer out at most", out <= 1, out)
Check("no errors from the timers", errors == 0, errors)
print(fails == 0 and "OK" or ("FAILED " .. fails))
if fails > 0 then os.exit(1) end
