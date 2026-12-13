-- /cine debug linecolors (Dev/LineColorProbe.lua, a kit test), offline (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/linecolors.lua < /dev/null
-- On a stand-in fight under a filter shaped as MSBT's (you and your pet,
-- every event its own color): the command starts it, CineMode goes off (the
-- kit's), filtered events go on if off, the filter is read, lines and hits
-- are recorded (one per instant, old replayed lines skipped), a swing's line
-- pairs with its hit landing later, colors are named by the filter, the
-- fight's end goes on to the verdicts (the kit's PASS / FAIL / SKIP), and
-- everything comes back. A run cut off by a /reload is put back at the next
-- login (the kit's undo); typed again with no fight, it stops. Says PASS or
-- FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 213
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local now = 100
GetTime = function() return now end
local timers = {}
C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
local tickers = {}
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local cine = true
ns.IsCineModeOn = function() return cine end
_G.Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
Screenshot = function() end
local filtered = false
C_CombatLog = { AreFilteredEventsEnabled = function() return filtered end,
	SetFilteredEventsEnabled = function(on) filtered = on end }
Enum = Enum or {}
Enum.CombatLogMessageOrder = { Newest = 0, Oldest = 1 }
UnitIsUnit = function(a, b) return b == "target" and (a == "target" or a == "nameplate1") end
UnitExists = function() return false end
InCombatLockdown = function() return false end
local function C(r, g, b) return { a = 1, r = r, g = g, b = b } end
Blizzard_CombatLog_Filters = {
	currentFilter = 2,
	filters = {
		{ name = "My actions", colors = {}, settings = {} },
		{ name = "MSBT combat",
			filters = { { sourceFlags = { [17681] = true, [12561] = true } } },
			settings = { lineColoring = true, lineColorPriority = 3, unitColoring = false },
			colors = { eventColoring = { SWING_DAMAGE = C(1, 1, 1), SPELL_DAMAGE = C(1, 1, 0),
				SPELL_PERIODIC_DAMAGE = C(0.8, 0.6, 1) }, unitColoring = { [17681] = C(0.7, 0.7, 0.7) } } },
	},
}
-- luacheck: pop

local function Tick(seconds)
	for _ = 1, math.floor(seconds / 0.05 + 0.5) do
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
-- (A run that turns CineMode off waits 1.5 s before its first step, for your
-- game settings to come back, Dev/TestKit.lua since 48cec31c: passed here.)
do
	local Slash = ns.HandleSlash
	ns.HandleSlash = function(text)
		local was = cine
		Slash(text)
		if was and not cine then Tick(1.6) end
	end
end
local function Has(want)
	for _, line in ipairs(CinematicDB.lineColorLog or {}) do if line:find(want, 1, true) then return line end end
end
local function Line(r, g, b, order) wow.Fire("COMBAT_LOG_MESSAGE", "|Ky1|k", r, g, b, order or 0) end
local function Hit(unit, action, school) wow.Fire("UNIT_COMBAT", unit, action, "", 12, school) end
-- (The kit's branch in Slash.lua; an old branch still there takes it first.)
local function Command()
	ns.HandleSlash("debug linecolors")
end

Check("a kit test, the old start gone", ns.TestKit.Has("linecolors") ~= nil and ns.LineColorProbe == nil)

ns.db.combatTextStyle, ns.db.combatTextDamageBy = false, "game"
Command()
Tick(0.5)
Check("/cine debug linecolors starts it", Has("start: /cine debug linecolors") ~= nil)
Check("CineMode off", cine == false)
Check("page on for the run, yours in the kit's undo", ns.db.combatTextStyle == true and ns.db.combatTextDamageBy == "ours"
	and CinematicDB.lineColorUndo and CinematicDB.lineColorUndo.settings.combatTextStyle == false)
Check("filtered events turned on", filtered == true)
Check("filter read", Has("filters: plain table, current 2.000 of [1=My actions, 2=MSBT combat]") ~= nil)
Check("filter's sources and coloring", Has("current \"MSBT combat\": sources [12561 17681]") ~= nil
	and Has("lineColorPriority 3.000") ~= nil)
Check("event colors listed", Has("SWING_DAMAGE=255/255/255") ~= nil and Has("SPELL_DAMAGE=255/255/0") ~= nil)
Check("box: kill one mob", Has("asked: Kill one mob") ~= nil)
Tick(5)
Check("no time limit before the fight", Has("DONE: ") == nil)

wow.Fire("PLAYER_REGEN_DISABLED")
Tick(0.3)
Check("box: fighting", Has("asked: Fighting: kill it.") ~= nil)
-- A swing: its line, then its hit 0.5 s later (plate and target: one hit).
wow.Fire("PLAYER_SWING", 2.4, 0)
Line(1, 1, 1)
Tick(0.5)
Hit("nameplate1", "WOUND", 1)
Hit("target", "WOUND", 1)
Tick(0.5)
-- A spell: its line and hit in one instant.
Line(1, 1, 0)
Hit("nameplate1", "WOUND", 4)
Tick(0.5)
-- A tick, the same.
Line(0.8, 0.6, 1)
Hit("nameplate1", "WOUND", 32)
Tick(0.5)
-- A line with no hit (your pet's?), and an old replayed line (skipped).
Line(0.7, 0.7, 0.7)
Line(1, 1, 1, 1)
Tick(0.5)
-- A hit on you: not counted.
Hit("player", "WOUND", 1)
Tick(3) -- (the shot 3 s in)
wow.Fire("PLAYER_REGEN_ENABLED")
Tick(3)

Check("verdict: filter", Has("PASS verdict: VERDICT filter: readable, current \"MSBT combat\", sources 12561 17681") ~= nil,
	Has("VERDICT filter"))
Check("verdict: colors", Has("VERDICT colors: 4 colors over 4 lines; 3 of them came with one kind of hit only") ~= nil)
Check("swing line paired with its later hit", Has("color 255/255/255: 1 lines | hits with it: swing x1") ~= nil)
Check("spell line named by the filter", Has("color 255/255/0: 1 lines | hits with it: spell x1 | no hit near: 0 | the filter's events of this color: SPELL_DAMAGE") ~= nil)
Check("filter match count", Has("VERDICT filter match: 3 lines' colors are colors the filter gives events, 1 not") ~= nil)
Check("line with no hit", Has("VERDICT lines with no hit near: 1 of 4") ~= nil)
Check("hits deduplicated (per school)", Has("hits with no line: 0 of 3") ~= nil)
Check("swings counted", Has("VERDICT swings: 1 PLAYER_SWING, 1 hits marked a swing of yours") ~= nil)
Check("a screenshot in the fight", Has("screenshot fight, 3 s in") ~= nil)
Check("done", Has("done: 4 colors over 4 lines") ~= nil and Has("DONE: ") ~= nil, Has("DONE: "))
Check("CineMode back", cine == true)
Check("page settings back", ns.db.combatTextStyle == false and ns.db.combatTextDamageBy == "game"
	and CinematicDB.lineColorUndo == nil)
Check("page counts logged", Has("page counts: lines swing") ~= nil)
Check("page verdict written", Has("VERDICT page step 1: ") ~= nil, Has("VERDICT page step 1: "))
Check("pet verdict a SKIP", Has("VERDICT pet: SKIP: your pet cast nothing") ~= nil and Has("SKIP verdict: pet") ~= nil)
Check("gaps per hit", Has("gaps: hit ") ~= nil)
Check("filtered events back off", filtered == false)
Check("no Lua error", not Has("Lua error"), Has("Lua error"))

-- A /reload mid-run: your page settings put back at the next login.
ns.db.combatTextStyle = false
Command()
Tick(0.5)
Check("mid-run: page on", ns.db.combatTextStyle == true)
-- (The run's gone with the /reload; its undo stays, as SavedVariables keep
-- it, and the kit's login puts it back: Kit.PutBack, what that runs.)
ns.TestKit.Running().stopped = true
ns.TestKit.PutBack("linecolors")
Check("after a /reload: put back at login", ns.db.combatTextStyle == false and CinematicDB.lineColorUndo == nil)

-- No fight, typed again: stops.
cine = true
Command()
Tick(1)
Command()
Tick(1)
Check("stopped with no fight", Has("STOPPED: ") ~= nil)
Check("CineMode back after a stop", cine == true)

for _, warning in ipairs(wow.warnings) do
	if warning:find("LineColor", 1, true) then Check("load: " .. warning, false) end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
