-- /cine debug platestack (Dev/PlateClickTest.lua) on the test kit, offline:
--   python -I Tools/offline/run.py Tools/offline/platestackkit.lua < /dev/null
-- Six enemy plates on a stand-in game, one targeted, each with a text of ours
-- and a game one. A whole run passes with its 10 shots, each state really on
-- the plates as it is shot; everything put back at the end and on a stop half
-- way; and a box the game refuses FAILs its line. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122 212
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, text)
	for _, line in ipairs(log or {}) do
		if line:find(text, 1, true) then return line end
	end
end

local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
local now, refuse, locked = 100, false, false
local timers, tickers = {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
InCombatLockdown = function() return locked end
GetUnitSpeed = function() return 0 end
ns.Reachable = function(frame) return frame ~= nil end
local cine = true
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
ns.lastCinematic = true
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end

-- The plates: each remembers its stacking box (itself: the game's own).
local plates, byUnit = {}, {}
for i = 1, 6 do
	local plate = wow.CreateFrame("Frame", nil, UIParent)
	local frame = wow.CreateFrame("Button", nil, plate)
	local alpha, shown = 1, true
	frame.SetAlpha = function(_, value) alpha = value end
	frame.GetAlpha = function() return alpha end
	frame.Show = function() shown = true end
	frame.Hide = function() shown = false end
	frame.IsShown = function() return shown end
	frame.SetShown = function(_, on) shown = on and true or false end
	frame.unit = "nameplate" .. i
	frame.name = frame:CreateFontString()
	plate.ours = frame:CreateFontString()
	for _, text in ipairs({ frame.name, plate.ours }) do
		local up = true
		text.Show = function() up = true end
		text.Hide = function() up = false end
		text.IsShown = function() return up end
	end
	plate.UnitFrame, plate.namePlateUnitToken, plate.box = frame, false, plate
	plate.SetStackingBoundsFrame = function(self, box)
		if refuse and box ~= self then error("refused") end
		self.box = box
	end
	plates[i], byUnit[frame.unit] = plate, plate
end
byUnit.target = plates[3]
C_NamePlate.GetNamePlates = function() return plates end
C_NamePlate.GetNamePlateForUnit = function(unit) return byUnit[unit] end
UnitCanAttack = function() return true end
UnitIsDead = function() return false end
UnitExists = function() return true end
local stacking = "A"
local GameCVar, GameSet = GetCVar, C_CVar.SetCVar
GetCVar = function(name) if name == "nameplateStackingTypes" then return stacking end return GameCVar(name) end
C_CVar.SetCVar = function(name, value, ...)
	if name == "nameplateStackingTypes" then stacking = value return true end
	return GameSet(name, value, ...)
end
C_CVar.SetCVarBitfield = function(_, _, on) stacking = on and "A" or "" return true end

-- A quest mark a plate, as QuestMarks.lua's.
local marksUp, answered = {}, 0
for i, plate in ipairs(plates) do
	local flash = CreateFrame("Frame")
	local wide, up = 1, false
	flash.SetSize = function(_, w) wide = w end
	flash.GetSize = function() return wide, wide end
	flash.SetShown = function(_, on) up = on end
	plate.old = function() return up and wide == 0 end
	marksUp[{ IsVisible = function() return true end, plate = plate, flash = flash }] = { unit = "nameplate" .. i, size = 28 }
end
ns.QuestMarkShows = function() return marksUp end
ns.QuestMarkArt = function(texture) return texture end
ns.DrawQuestAnswer = function(texture, s)
	texture.answer = s >= 0
	answered = 0
	for each in pairs(marksUp) do answered = answered + (each.answer and 1 or 0) end
end
local function Seen()
	local c = { faded = 0, hidden = 0, boxed = 0, ours = 0, game = 0, old = 0 }
	for _, plate in ipairs(plates) do
		local frame = plate.UnitFrame
		if not frame:IsShown() then c.hidden = c.hidden + 1 elseif frame:GetAlpha() == 0 then c.faded = c.faded + 1 end
		if plate.box ~= plate then c.boxed = c.boxed + 1 end
		if plate.ours:IsShown() then c.ours = c.ours + 1 end
		if frame.name:IsShown() then c.game = c.game + 1 end
		if plate.old() then c.old = c.old + 1 end
	end
	return ("faded %d hidden %d boxed %d ours %d game %d old %d answer %d stacking %s"):format(c.faded, c.hidden, c.boxed,
		c.ours, c.game, c.old, answered, stacking == "" and "off" or "on")
end
local shots = {}
Screenshot = function() shots[#shots + 1] = Seen() end
-- luacheck: pop

local function Advance(seconds, each)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		-- (The test's own per-frame hold: no frames run here.)
		if ns.plateStackHold then ns.plateStackHold() end
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
		if each then each() end
	end
end
local function State(faded, hidden, boxed, ours, old, answer, stack)
	return ("faded %d hidden %d boxed %d ours %d game 6 old %d answer %d stacking %s"):format(faded, hidden, boxed, ours,
		old or 0, answer or 0, stack or "on")
end
local CLEAN = State(0, 0, 0, 6)
local function Log() return CinematicDB.plateStackTestLog end

ns.HandleSlash("debug platestack 1")
Advance(90)
local done = Has(Log(), "DONE: ")
Check("a whole run, nothing failed", done and done:find(" 0 fail", 1, true) ~= nil, done)
if os.getenv("SHOWLOG") then for _, line in ipairs(Log()) do print(line) end end
local want = { CLEAN, State(0, 0, 0, 6, 6), State(0, 0, 6, 6, 6), CLEAN, State(0, 0, 0, 6, 0, 6), State(0, 0, 6, 6, 0, 6),
	State(0, 0, 0, 0), State(1, 0, 0, 6), State(0, 1, 0, 6), State(0, 0, 0, 6, 0, 0, "off") }
Check("10 shots", #shots == 10, #shots)
for i, state in ipairs(want) do Check("shot " .. i, shots[i] == state, shots[i]) end
Check("all put back", Seen() == CLEAN, Seen())

refuse = true
ns.HandleSlash("debug platestack 1")
Advance(90)
Check("a box refused FAILs its line", Has(Log(), "FAIL cause: one box size taken on 0 of 6") ~= nil, Has(Log(), "one box size"))
refuse = false

for _, seconds in ipairs({ 11, 15, 28 }) do
	ns.HandleSlash("debug platestack 1")
	Advance(seconds)
	local mid = Seen()
	ns.HandleSlash("debug platestack 1")
	Advance(1)
	Check("stopped after " .. seconds .. " s: all put back", Seen() == CLEAN, mid .. " -> " .. Seen())
end
-- The start's wait (run qd2af stood there): faint plates count, it says what it sees, and its button starts it.
for _, plate in ipairs(plates) do plate.UnitFrame:SetAlpha(0.5) end
ns.HandleSlash("debug platestack 1")
Advance(12)
Check("faint plates and a target: it starts by itself", Has(Log(), "marked: magenta nameplate3") ~= nil)
ns.HandleSlash("debug platestack 1")
Advance(1)
byUnit.target = nil
ns.HandleSlash("debug platestack 1")
Advance(12)
Check("no target: it waits, and the log says why", Has(Log(), "no target with a nameplate") ~= nil
	and Has(Log(), "marked:") == nil, Has(Log(), "at the start"))
byUnit.target = plates[3]
Advance(6)
Check("a target taken: it goes on", Has(Log(), "marked: magenta nameplate3") ~= nil)
ns.HandleSlash("debug platestack 1")
Advance(1)
local kept = marksUp
marksUp = {}
ns.HandleSlash("debug platestack 1")
Advance(12)
Check("no quest icon: it waits, and the log says why", Has(Log(), "0 with a quest icon") ~= nil
	and Has(Log(), "marked:") == nil, Has(Log(), "at the start"))
marksUp = kept
ns.HandleSlash("debug platestack 1")
Advance(1)
-- The fix's steps: calm, then a fight at a third enemy. Each shot: how each plate is, and what the game was told.
CLEAN = Seen()
shots = {}
local detail = {}
local function Plates()
	local words = {}
	for i, plate in ipairs(plates) do
		local frame = plate.UnitFrame
		words[i] = (not frame:IsShown() and "hidden" or frame:GetAlpha() == 0 and "faded" or "up")
			.. (plate.box == plate and "" or "+" .. tostring(ns.PlateStack.Told(plate)))
	end
	return table.concat(words, " ")
end
local RealSeen = Seen
Seen = function() detail[#detail + 1] = Plates() return RealSeen() end
ns.HandleSlash("debug platestack")
Advance(30)
Check("the plain run leaves steps 1 and 2 out", Has(Log(), "1 as it is:") == nil and Has(Log(), "the first faded") == nil)
ns.HandleSlash("debug platestack")
Advance(1)
detail = {}
ns.HandleSlash("debug platestack 2 3")
Advance(30)
Check("it waits for another target", #detail == 5 and Has(Log(), "asked: Stay where you are") ~= nil, #detail)
byUnit.target = plates[6]
Advance(8)
wow.Fire("PLAYER_REGEN_DISABLED")
locked = true
Advance(25)
if os.getenv("SHOWLOG") then for _, line in ipairs(Log()) do print(line) end end
done = Has(Log(), "DONE: ")
Check("the fix's run, nothing failed", done and done:find(" 0 fail", 1, true) ~= nil, done)
local ALL, UP = "+unseen", "up up up up up up"
want = { "up up faded up up up", "up up faded" .. ALL .. " up up up", "up up faded" .. ALL .. " up up up", UP,
	"up+light up+light up+light up+light up+light up+light", "up up hidden" .. ALL .. " up up up", "up up faded" .. ALL .. " up up up",
	"up up faded" .. ALL .. " up up up", "up up faded up up up", "faded faded up faded faded faded",
	"faded+unseen faded+unseen up faded+unseen faded+unseen faded+unseen" }
for i, state in ipairs(want) do Check("the fix's shot " .. i, detail[i] == state, detail[i]) end
Check("the fix's run: all put back", Plates() == UP and RealSeen() == CLEAN, Plates())
-- A name alone: the old way and no room in turn, your target's plate whole all along.
locked = false
wow.Fire("PLAYER_REGEN_ENABLED")
byUnit.target = plates[3]
ns.PlateBodyLevel = function(_, plate) return plate == plates[3] and 1 or 0 end
ns.PlateNameLevel = function(_, plate) return plate == plates[3] and 0 or 1 end
detail = {}
local function Ready()
	local run = ns.TestKit.Running()
	local button = run and run.buttons and run.buttons.Ready
	if button then button:GetScript("OnClick")(button, "LeftButton") end
	return button ~= nil
end
ns.HandleSlash("debug platestack name")
Advance(8)
byUnit.target = nil
Check("the name step asks with a Ready button", Ready())
Advance(2)
Check("Ready with no target: it asks again", #detail == 0 and Has(Log(), "no target with its nameplate up") ~= nil)
byUnit.target = plates[3]
Ready()
Advance(5)
byUnit.target = plates[4] -- (another target half way: the round is dropped, the plates let go, and it asks again)
Advance(2)
Check("another target mid-way: dropped, asked again", Has(Log(), "round dropped: your target changed") ~= nil
	and ns.PlateStack.off == nil and ns.TestKit.Running().buttons.Ready ~= nil)
byUnit.target = plates[3]
detail = {}
Ready()
Advance(30)
if os.getenv("SHOWLOG") then for _, line in ipairs(Log()) do print(line) end end
done = Has(Log(), "DONE: ")
Check("the name step, nothing failed", done and done:find(" 0 fail", 1, true) ~= nil, done)
local NONE = "up+unseen up+unseen up up+unseen up+unseen up+unseen"
want = { UP, NONE, UP, NONE }
Check("the name step: 4 shots", #detail == 4, #detail)
for i, state in ipairs(want) do Check("the name step's shot " .. i, detail[i] == state, detail[i]) end
ns.HandleSlash("debug platestack name")
Advance(8)
Ready()
Advance(3)
Check("mid-way in the old way", ns.PlateStack.off == true)
ns.HandleSlash("debug platestack name")
Advance(1)
Check("stopped in the name step: the old way let go", ns.PlateStack.off == nil, Plates())
print(fails == 0 and "all passed" or fails .. " FAILED")
