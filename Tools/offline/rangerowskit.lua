-- /cine debug rangehint rows tworows (Dev/RangeHintTest.lua) run on the
-- stand-in with pretend time, before it goes in game (offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/rangerowskit.lua [forever|retail] < /dev/null
--   (a second word, nomelee: a low mage's bars, two ranged spells)
-- Range Vision's rows page (2026-12-11, Tools/range-vision-alerts-plan.md):
-- the two steps written for it must reach DONE with no Lua error and put
-- their settings back. The stand-in has no real layout, so the page's
-- overlap verdicts aren't judged here (Menu Lab checks the layout); the
-- tworows step's own verdicts are, on a stand-in enemy with stand-in spells.
-- Its log is printed with KIT_LOG=1.
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local now = 100
local timers, tickers = {}, {}
-- (Range Vision's frames run a frame each tick, only while shown, as in the
-- game: its check, its motion and the looks' drawing.)
local pumped = {}
local function Pump(dt)
	for _, frame in ipairs(pumped) do
		local fn = frame:IsShown() and frame:GetScript("OnUpdate")
		if fn then fn(frame, dt) end
	end
end
GetTime = function() return now end
-- (The game's settings keep what's written, as in the game: the shared
-- stand-in's always say "0", and tworows reads Self highlight's ring back.)
local cvars = {}
local function GetCVarKept(name) return cvars[name] or "0" end
local function SetCVarKept(name, value) cvars[name] = tostring(value) return true end
GetCVar, SetCVar = GetCVarKept, SetCVarKept
if C_CVar then C_CVar.GetCVar, C_CVar.SetCVar = GetCVarKept, SetCVarKept end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local tick = 0.1 -- (seconds a pretend frame)
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + tick
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		Pump(tick)
		for i = #tickers, 1, -1 do
			local t = tickers[i]
			if t.cancelled then
				table.remove(tickers, i)
			elseif t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
InCombatLockdown = function() return false end
Screenshot = function() end
ns.IsCineModeOn = function() return false end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
ns.noRealLayout = true -- (the stand-in's frames all sit alike: r:Overlaps can't judge them)
-- An enemy targeted (any distance: the step's answers are stand-ins).
UnitExists = function(unit) return unit == "target" or unit == "player" end
UnitCanAttack = function(_, unit) return unit == "target" end
UnitIsDeadOrGhost = function() return false end
UnitIsFriend = function(_, unit) return unit ~= "target" end
-- (Range Vision's spells: a warrior's melee attack and a ranged one, as the
-- tworows step needs. The game's answers stood in by the step itself.)
local SPELLS = { [78] = { name = "Heroic Strike", range = 5 }, [57755] = { name = "Heroic Throw", range = 30 },
	[133] = { name = "Fireball", range = 35 }, [2136] = { name = "Fire Blast", range = 20 } }
local bars = { [1] = 78, [2] = 57755 }
-- (nomelee: a low mage's bars, no melee attack: tworows on its two ranged
-- spells, q23a9's case.)
local noMelee = arg and arg[2] == "nomelee"
if noMelee then bars = { [1] = 133, [2] = 2136 } end
GetActionInfo = function(slot) if bars[slot] then return "spell", bars[slot] end end
C_Spell = C_Spell or {}
C_Spell.GetSpellInfo = function(id)
	local spell = SPELLS[id]
	if spell then return { name = spell.name, maxRange = spell.range, minRange = 0 } end
end
C_Spell.GetSpellName = function(id) return SPELLS[id] and SPELLS[id].name end
C_Spell.IsSpellHarmful = function(id) return SPELLS[id] ~= nil end
C_Spell.IsSpellInRange = function() return nil end
C_Spell.EnableSpellRangeCheck = function() end
local RH = ns.RangeHint
Check("Range Vision loaded", RH ~= nil and ns.RANGE_PLACES ~= nil)
if not RH then os.exit(1) end
-- (The looks' driver too: without it a look drawn from a place's answer, the
-- game's ring of Self highlight's row, never caught up, 2026-12-11.)
pumped = { RH.frame, RH.motionFrame, ns.RangeLooks and ns.RangeLooks.driver or nil }
if ns.RangeLooks and ns.RangeLooks.frames then
	for _, frame in pairs(ns.RangeLooks.frames) do
		if type(frame) == "table" and frame.GetScript and frame.IsShown then pumped[#pumped + 1] = frame end
	end
end
wow.Fire("ACTIONBAR_SLOT_CHANGED") -- (the bars looked at again: the two spells)
wow.Fire("PLAYER_TARGET_CHANGED")
-- (The page made, as on first open: the stand-in's OpenOptions makes none.)
if ns.MakeLazyPages and ns.SettingsPageCanvas then
	ns.MakeLazyPages("rangerowskit", { { canvas = ns.SettingsPageCanvas("Range Vision") } })
end
Check("the page made", ns.rangePlaceRows ~= nil)
-- (The stand-in's Click runs no OnClick: the page's buttons given the game's
-- Click, an enabled button's OnClick.)
local function RealClick(self)
	local fn = self:GetScript("OnClick")
	if fn and (not self.IsEnabled or self:IsEnabled()) then fn(self, "LeftButton") end
end
-- (Since 2026-12-11's pickers: each row's pickers, and their popups' tiles,
-- swatches, spell icons and When buttons, made on a popup's first open: each
-- opened once here first, then closed.)
-- (An atlas with a size, as the game's: the look scenes keep its proportions.)
C_Texture.GetAtlasInfo = function(atlas) -- luacheck: ignore 122
	return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7,
		width = 40, height = 60 }
end
ns.db.handleRangeHint = true
for _, place in ipairs(ns.RANGE_PLACES or {}) do
	for _, part in ipairs({ "look", "range", "when" }) do
		if ns.rangePlaceOpen and ns.rangePlaceOpen(place, part) then
			local strip = ns.rangePlaceSpells and ns.rangePlaceSpells[place]
			if part == "range" and strip and strip.Refresh then strip:Refresh() end
		end
		if ns.rangePlaceClose then ns.rangePlaceClose() end
	end
end
for _, row in pairs(ns.rangePlaceRows or {}) do
	for _, part in ipairs({ "name", "look", "range", "when", "copy" }) do
		local control = row[part]
		if control then
			control.Click = RealClick
			-- (Greyed or not kept, as the game's: the stand-in always says enabled.)
			local on = true
			control.SetEnabled = function(_, value) on = value and true or false end
			control.IsEnabled = function() return on end
		end
	end
end
-- (Rows, 2026-12-18: the Show in pills and the Add row button and its menu's types too.)
for _, sub in pairs(ns.rangePlaceSubs or {}) do if sub.pill then sub.pill.Click = RealClick end end
if ns.rangeAddRow then ns.rangeAddRow.Click = RealClick end
for _, item in pairs(ns.rangeAddItems or {}) do
	item.Click = RealClick
	local on = true
	item.SetEnabled = function(_, value) on = value and true or false end
	item.IsEnabled = function() return on end
end
for _, test in ipairs(ns.rangeLookTests or {}) do test.Click = RealClick end
for _, list in pairs(ns.rangePlaceTiles or {}) do for _, tile in ipairs(list) do tile.Click = RealClick end end
for _, byLook in pairs(ns.rangePlaceSwatches or {}) do
	for _, list in pairs(byLook) do for _, swatch in ipairs(list) do swatch.Click = RealClick end end
end
for _, strip in pairs(ns.rangePlaceSpells or {}) do
	for _, b in ipairs(rawget(strip, "buttons") or {}) do b.Click = RealClick end
end
for _, pills in pairs(ns.rangePlaceWhens or {}) do for _, pill in ipairs(pills) do pill.Click = RealClick end end

local before = { handleRangeHint = ns.db.handleRangeHint, rangeLookYou = ns.db.rangeLookYou,
	rangeLookPlate = ns.db.rangeLookPlate, whenPlate = ns.db.rangePlaceWhenPlate }
Check("a kit test", ns.TestKit.Has("rangehint") ~= nil)
ns.TestKitRun("rangehint rows tworows")
Advance(90)
local log = CinematicDB.rangeHintTestLog
local lua = Has(log, "Lua error")
Check("no Lua error", lua == nil, lua)
local done = Has(log, "DONE: ")
Check("DONE", done ~= nil and not ns.TestKit.Running(), done or (log and log[#log]))
Check("undo cleared", CinematicDB.rangeHintTestUndo == nil)
Check("settings put back", ns.db.handleRangeHint == before.handleRangeHint and ns.db.rangeLookYou == before.rangeLookYou
	and ns.db.rangeLookPlate == before.rangeLookPlate and ns.db.rangePlaceWhenPlate == before.whenPlate)
-- (Each step ran, not skipped as unloaded: its own lines in the log.)
Check("rows ran", Has(log, "row") ~= nil and Has(log, "Range Vision's rows not loaded") == nil
	and Has(log, "RangeLooks.lua not loaded") == nil)
Check("tworows ran, not skipped", Has(log, "each row asks its own spell") ~= nil and Has(log, "SKIP tworows") == nil,
	Has(log, "tworows"))
if noMelee then
	Check("no melee: the shorter spell under you", Has(log, "under you: Fire Blast") ~= nil, Has(log, "under you:"))
end
-- Every verdict passed but those the stand-in can't judge: where a control
-- sits (no layout), and the tiles' pictures (a stand-in texture keeps no file).
-- Judged in game.
-- (Since 2026-12-11's pickers: search opening its popup waits for the page to
-- show, which the stand-in's never does; the popup closing with its picker's
-- tab is its OnUpdate asking IsVisible, which the stand-in answers without
-- the parents.)
local NOT_HERE = { "pictures drawn", "search: ", "closed by the Show in tab" }
local missed = {}
for _, line in ipairs(log or {}) do
	if line:find("verdict FAIL") then
		local known = false
		for _, words in ipairs(NOT_HERE) do if line:find(words, 1, true) then known = true end end
		if not known then missed[#missed + 1] = line:match("verdict FAIL (.*)$") end
	end
end
Check("every verdict the stand-in can judge passed", #missed == 0, table.concat(missed, " | "))
local passes = 0
for _, line in ipairs(log or {}) do if line:find("verdict PASS") then passes = passes + 1 end end
Check("enough judged", passes >= 20, passes .. " passed")
if os.getenv("KIT_LOG") or fails > 0 then
	for _, line in ipairs(log or {}) do print("  log: " .. line) end
end
-- The copies step (2026-12-18, Tools/range-copies-plan.md): three nameplate rows, a look each,
-- the page's Duplicate row and Remove. DONE, no Lua error, every verdict the stand-in can judge,
-- every setting of it put back (the copies not added, their looks None).
do
	local was = { copy = ns.db.rangeCopyPlate2, look = ns.db.rangeLookPlate2, look3 = ns.db.rangeLookPlate3,
		copy3 = ns.db.rangeCopyPlate3, plate = ns.db.rangeLookPlate }
	-- (The looks' pieces keep their alpha, as in game: the stand-in's always say 1.)
	local F = ns.RangeLooks.frames
	local pieces = { F.beacon }
	for _, t in ipairs(F.corners) do pieces[#pieces + 1] = t end
	for _, t in ipairs(F.ends) do pieces[#pieces + 1] = t end
	for _, t in ipairs(pieces) do
		t.SetAlpha = function(self, a) self._a = a end
		t.GetAlpha = function(self) return self._a or 1 end
		t._a = 0
	end
	ns.TestKitRun("rangehint copies")
	Advance(90)
	local copyLog = CinematicDB.rangeHintTestLog
	local bad = {}
	for _, line in ipairs(copyLog or {}) do
		if line:find("verdict FAIL") then
			local known = false
			for _, words in ipairs(NOT_HERE) do if line:find(words, 1, true) then known = true end end
			if not known then bad[#bad + 1] = line:match("verdict FAIL (.*)$") end
		end
	end
	Check("copies: no Lua error", Has(copyLog, "Lua error") == nil, Has(copyLog, "Lua error"))
	Check("copies: DONE, ran (not skipped)", Has(copyLog, "DONE: ") ~= nil and not ns.TestKit.Running() and Has(copyLog, "SKIP copies") == nil
		and Has(copyLog, "each row asks its own spell") ~= nil, Has(copyLog, "SKIP") or (copyLog and copyLog[#copyLog]))
	Check("copies: every verdict the stand-in can judge passed", #bad == 0, table.concat(bad, " | "))
	Check("copies: settings put back", ns.db.rangeCopyPlate2 == was.copy and ns.db.rangeLookPlate2 == was.look
		and ns.db.rangeCopyPlate3 == was.copy3 and ns.db.rangeLookPlate3 == was.look3 and ns.db.rangeLookPlate == was.plate,
		("copy2 %s look2 %s copy3 %s look3 %s plate %s"):format(tostring(ns.db.rangeCopyPlate2), tostring(ns.db.rangeLookPlate2),
		tostring(ns.db.rangeCopyPlate3), tostring(ns.db.rangeLookPlate3), tostring(ns.db.rangeLookPlate)))
	if os.getenv("KIT_LOG") or fails > 0 then
		for _, line in ipairs(copyLog or {}) do print("  copylog: " .. line) end
	end
end
-- The clickwhen step (2026-12-12): its one action, a click on a new enemy, made
-- here: the press, then the target change, the game answering at once, or only
-- after (late): the real answer's timing isn't known till it's run in game.
do -- (its ring keeps its color and alpha, as in game)
	local ring = ns.RangeLooks.frames.clickRing
	ring.SetAlpha = function(self, a) self._a = a end
	ring.GetAlpha = function(self) return self._a or 1 end
	ring.SetVertexColor = function(self, red, green, blue) self._c = { red, green, blue } end
	ring.GetVertexColor = function(self) return unpack(self._c or { 1, 1, 1 }) end
	-- (A screen's height and you on it: the line's flight goes by them.)
	local F = ns.RangeLooks.frames
	F.clickLayer.GetHeight = function() return 1000 end
	F.clickLayer.GetLeft, F.clickLayer.GetBottom = function() return 0 end, function() return 0 end
	F.you.GetCenter = function() return 600, 300 end
end
for _, case in ipairs({ { "out, at once", false, false }, { "in, at once", true, false }, { "out, late", false, true } }) do
	bars = { [1] = 133, [2] = 2136 } -- (a warrior's Auto is Charge only: none on the bars above)
	local answer = nil
	if not case[3] then answer = case[2] end
	C_Spell.IsSpellInRange = function() return answer end
	UnitIsUnit = function(a, b) return a == b end
	GetCursorPosition = function() return 900, 700 end
	wow.Fire("ACTIONBAR_SLOT_CHANGED")
	ns.TestKitRun("rangehint clickwhen")
	for _ = 1, 400 do
		Advance(0.1)
		if Has(CinematicDB.rangeHintTestLog, "Click's spell: ") then break end
	end
	Advance(1)
	wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	Advance(0.1)
	wow.Fire("PLAYER_TARGET_CHANGED")
	local now0 = ns.rangeClickProbe.asks
	answer = case[2]
	Advance(40)
	log = CinematicDB.rangeHintTestLog
	local bad = {}
	for _, line in ipairs(log or {}) do
		-- (No layout or art here: its popup's and style page's places are in game's to judge.)
		if line:find("verdict FAIL") and not line:find("its palette opens", 1, true) then bad[#bad + 1] = line:match("verdict FAIL (.*)$") end
	end
	Check("clickwhen, " .. case[1] .. ": DONE, every verdict", Has(log, "DONE: ") ~= nil and Has(log, "Lua error") == nil and #bad == 0,
		table.concat(bad, " | ") .. " " .. tostring(Has(log, "at the click: ") or "no click seen") .. " first ask " .. tostring(now0))
end
-- The lightmarks step (2026-12-12): hands off, each redrawn look held for its
-- shot. (Alpha, size and texture kept, as in game: the stand-in's answer 1 and nothing.)
do
	local F = ns.RangeLooks.frames
	local function Real(t)
		if t._realMark then return end
		t._realMark = true
		local setAlpha, setSize = t.SetAlpha, t.SetSize
		t.SetAlpha = function(self, a) self._a = a return setAlpha(self, a) end
		t.GetAlpha = function(self) return self._a or 1 end
		t.SetSize = function(self, w, h) self._w, self._h = w, h return setSize(self, w, h) end
		t.GetWidth, t.GetHeight = function(self) return self._w or 1 end, function(self) return self._h or 1 end
		t.GetTexture = function(self) return self.rimPath end
		t.IsVisible = function() return true end
		t.rim.GetTexture = function() return t.rimPath end
	end
	for _, list in ipairs({ F.pips, F.retHooks, F.retRows, { F.retDot, F.clickRing, F.clickHit } }) do
		for _, t in ipairs(list) do Real(t) end
	end
	-- (The frames the step makes, its pin, ticked too.)
	local make, kept = CreateFrame, #pumped
	CreateFrame = function(...) -- luacheck: ignore 121
		local frame = make(...)
		pumped[#pumped + 1] = frame
		return frame
	end
	ns.TestKitRun("rangehint lightmarks")
	Advance(60)
	CreateFrame = make -- luacheck: ignore 121
	for i = #pumped, kept + 1, -1 do pumped[i] = nil end
	log = CinematicDB.rangeHintTestLog
	local bad, passed = {}, 0
	for _, line in ipairs(log or {}) do
		if line:find("verdict FAIL") then bad[#bad + 1] = line:match("verdict FAIL (.*)$") end
		if line:find("verdict PASS") then passed = passed + 1 end
	end
	Check("lightmarks: DONE, every verdict", Has(log, "DONE: ") ~= nil and Has(log, "Lua error") == nil and #bad == 0 and passed >= 7,
		passed .. " passed; " .. table.concat(bad, " | ") .. " " .. tostring(Has(log, "Lua error") or ""))
end
-- The clickin step: a click out of reach first (only logged), then one in reach.
do
	local answer = false
	C_Spell.IsSpellInRange = function() return answer end
	wow.Fire("ACTIONBAR_SLOT_CHANGED")
	ns.TestKitRun("rangehint clickin")
	for _ = 1, 400 do
		Advance(0.1)
		if Has(CinematicDB.rangeHintTestLog, "Click's spell: ") then break end
	end
	for _, reach in ipairs({ false, true }) do
		answer = reach
		Advance(1)
		wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
		Advance(0.1)
		wow.Fire("PLAYER_TARGET_CHANGED")
		Advance(1)
	end
	Advance(20)
	log = CinematicDB.rangeHintTestLog
	Check("clickin: the far click only logged, the near one proves it", Has(log, "a click: answer false") ~= nil
		and Has(log, "DONE: 2 pass, 0 fail") ~= nil and Has(log, "Lua error") == nil,
		tostring(Has(log, "verdict FAIL") or Has(log, "DONE: ") or "never done"))
end
-- The press step (2026-12-12): its popups, then a press too far and one that went off.
do
	local answer = false
	C_Spell.IsSpellInRange = function() return answer end
	GetBindingKey = function(command) return command == "ACTIONBUTTON1" and "2" or nil end
	GetBindingText = function(key) return key end
	wow.Fire("ACTIONBAR_SLOT_CHANGED")
	ns.TestKitRun("rangehint press full")
	-- (The page's buttons, made on their popup's first open, given the game's Click.)
	for _ = 1, 600 do
		Advance(0.1)
		for _, pill in ipairs(ns.rangePlaceWhens and ns.rangePlaceWhens.Plate or {}) do pill.Click = RealClick end
		if Has(CinematicDB.rangeHintTestLog, "asked: Target an enemy too far") then break end
	end
	Advance(1)
	tick = 0.02 -- (frames as in game: the step reads 0.1 s after a press)
	wow.Fire("UNIT_SPELLCAST_FAILED", "player", "cast", 133)
	Advance(4)
	answer = true
	wow.Fire("UNIT_SPELLCAST_FAILED", "player", "cast", 2136) -- (its cooldown: nothing)
	Advance(1)
	wow.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "cast", 133)
	Advance(25)
	Check("press, full: presses out of a fight don't end it", Has(CinematicDB.rangeHintTestLog, "DONE: ") == nil)
	local lockdown = InCombatLockdown
	InCombatLockdown = function() return true end
	wow.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "cast", 133)
	Advance(2)
	answer = false
	wow.Fire("UNIT_SPELLCAST_FAILED", "player", "cast", 133)
	Advance(25)
	InCombatLockdown = lockdown
	tick = 0.1
	log = CinematicDB.rangeHintTestLog
	local bad = {}
	for _, line in ipairs(log or {}) do if line:find("verdict FAIL") then bad[#bad + 1] = line:match("verdict FAIL (.*)$") end end
	Check("press: DONE, every verdict", Has(log, "DONE: ") ~= nil and Has(log, "Lua error") == nil and #bad == 0
		and Has(log, "UNIT_SPELLCAST_FAILED Fireball") ~= nil and Has(log, "UNIT_SPELLCAST_SENT Fireball") ~= nil,
		#bad > 0 and table.concat(bad, " | ") or Has(log, "Lua error") or Has(log, "DONE: ") or (log and log[#log]))
	if os.getenv("KIT_LOG") then for _, line in ipairs(log or {}) do print("  log: " .. line) end end
end
-- The press step as queued (2026-12-12): only the fight's two presses, the
-- spell named, then hidden as the game may on retail (each a FAIL that says so).
for _, hidden in ipairs({ false, true }) do
	local answer, lockdown, secret = true, InCombatLockdown, issecretvalue
	C_Spell.IsSpellInRange = function() return answer end
	ns.TestKitRun("rangehint press")
	for _ = 1, 400 do
		Advance(0.1)
		if Has(CinematicDB.rangeHintTestLog, "asked: Attack a training dummy") then break end
	end
	Advance(1)
	tick = 0.02
	wow.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "cast", 133) -- (out of a fight: doesn't count)
	Advance(2)
	local early = Has(CinematicDB.rangeHintTestLog, "step out of the attack's range") ~= nil
	InCombatLockdown = function() return true end
	if hidden then issecretvalue = function(value) return value == 133 end end -- luacheck: ignore 121
	wow.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "cast", 133)
	Advance(2)
	local second = Has(CinematicDB.rangeHintTestLog, "step out of the attack's range") ~= nil
	answer = false
	wow.Fire("UNIT_SPELLCAST_FAILED", "player", "cast", 133)
	Advance(25)
	InCombatLockdown, issecretvalue = lockdown, secret -- luacheck: ignore 121
	tick = 0.1
	log = CinematicDB.rangeHintTestLog
	Check("press in a fight, the spell " .. (hidden and "hidden: two FAILs that say so" or "named: every verdict passes"),
		not early and second and Has(log, "Lua error") == nil
		and Has(log, hidden and "DONE: 1 pass, 2 fail" or "DONE: 3 pass, 0 fail") ~= nil
		and (Has(log, "the game hid the spell") ~= nil) == hidden,
		tostring(early) .. " " .. tostring(second) .. " " .. tostring(Has(log, "Lua error") or Has(log, "verdict FAIL") or Has(log, "DONE: ") or (log and log[#log])))
end
-- The pressfix step: one press too far, its nameplate up.
do
	local plateFor = C_NamePlate.GetNamePlateForUnit
	local plate = CreateFrame("Frame")
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	plate.UnitFrame.healthBar = CreateFrame("Frame", nil, plate.UnitFrame)
	C_NamePlate.GetNamePlateForUnit = function(unit) return unit == "target" and plate or nil end
	C_Spell.IsSpellInRange = function() return false end
	ns.TestKitRun("rangehint pressfix")
	for _ = 1, 400 do
		Advance(0.1)
		if Has(CinematicDB.rangeHintTestLog, "asked: Target an enemy whose") then break end
	end
	Advance(1)
	tick = 0.02
	wow.Fire("UNIT_SPELLCAST_FAILED", "player", "cast", 133)
	Advance(15)
	tick = 0.1
	log = CinematicDB.rangeHintTestLog
	local bad = {}
	for _, line in ipairs(log or {}) do if line:find("verdict FAIL") then bad[#bad + 1] = line:match("verdict FAIL (.*)$") end end
	Check("pressfix: DONE, every verdict", Has(log, "DONE: ") ~= nil and Has(log, "Lua error") == nil and #bad == 0,
		#bad > 0 and table.concat(bad, " | ") or Has(log, "Lua error") or Has(log, "DONE: ") or (log and log[#log]))
	C_NamePlate.GetNamePlateForUnit = plateFor
end
-- The keep step: the slider, then an enemy targeted and the range crossed 0.3 s after.
do
	local zoom = 10
	local zoomWas, outWas, inWas = GetCameraZoom, CameraZoomOut, CameraZoomIn
	GetCameraZoom = function() return zoom end
	CameraZoomOut = function(n) zoom = zoom + n end
	CameraZoomIn = function(n) zoom = zoom - n end
	tick = 0.02
	-- (The step's own frame-by-frame watcher runs too, as in the game.)
	local make, pumpedWas = CreateFrame, #pumped
	CreateFrame = function(...)
		local frame = make(...)
		pumped[#pumped + 1] = frame
		return frame
	end
	ns.TestKitRun("rangehint keep")
	Advance(30)
	local keepLog = CinematicDB.rangeHintTestLog
	-- The keepzoom step: the game's own limit, then a game that ignores the fix.
	SetCVarKept("cameraDistanceMaxZoomFactor", "1")
	local function Most() return math.max(15 * (tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1), 1) end
	CameraZoomOut = function(n) zoom = math.min(Most(), zoom + n) end
	for _, broken in ipairs({ false, true }) do
		zoom = 12
		if broken then -- (the camera snapped in from past the limit as the look comes up: it must fail)
			CreateFrame("Frame"):SetScript("OnUpdate", function()
				if ns.db.rangeLookCamera == "breathe" and zoom > Most() then zoom = Most() end
			end)
		end
		ns.TestKitRun("rangehint keepzoom")
		Advance(40)
		local zoomLog = CinematicDB.rangeHintTestLog
		local failed = Has(zoomLog, "verdict FAIL")
		Check("keepzoom" .. (broken and ", a camera snapped in from past the limit: told" or ": DONE, every verdict"),
			Has(zoomLog, "Lua error") == nil and (broken and failed and failed:find("past the farthest") ~= nil
			or not broken and Has(zoomLog, "DONE: 3 pass, 0 fail") ~= nil), tostring(failed or Has(zoomLog, "DONE: ")))
	end
	CreateFrame = make
	for i = #pumped, pumpedWas + 1, -1 do pumped[i] = nil end
	log = keepLog
	local bad = {}
	for _, line in ipairs(log or {}) do if line:find("verdict FAIL") then bad[#bad + 1] = line:match("verdict FAIL (.*)$") end end
	Check("keep: DONE, every verdict", Has(log, "DONE: 3 pass, 0 fail") ~= nil and Has(log, "Lua error") == nil and #bad == 0,
		#bad > 0 and table.concat(bad, " | ") or Has(log, "Lua error") or Has(log, "DONE: ") or (log and log[#log]))
	if os.getenv("KIT_LOG") then for _, line in ipairs(log or {}) do print("  log: " .. line) end end
	tick = 0.1
	GetCameraZoom, CameraZoomOut, CameraZoomIn = zoomWas, outWas, inWas
end
-- The release step: an enemy targeted 2 s in, a camera that zooms and a
-- click line held; then a game that silences a shared range check, told so.
do
	local zoom = 10
	local was = { GetCameraZoom, CameraZoomOut, CameraZoomIn, UnitExists, C_Spell.EnableSpellRangeCheck, C_SpellBook, C_Spell.IsSpellHarmful,
		C_Spell.SpellHasRange, C_Spell.GetSpellName, UnitGUID, StaticPopup_Visible }
	StaticPopup_Visible = function() end
	UnitGUID = function(unit) return unit == "target" and "Creature-1" or "Player-1" end
	GetCameraZoom = function() return zoom end
	CameraZoomOut = function(n) zoom = math.min(39, zoom + n) end
	CameraZoomIn = function(n) zoom = math.max(0, zoom - n) if ns.OnPlayerZoom then ns.OnPlayerZoom() end end
	SetCVarKept("cameraDistanceMaxZoomFactor", "2.6")
	local M = wow.Methods
	local setAlpha, getAlpha = M.SetAlpha, M.GetAlpha
	M.SetAlpha = function(self, a) rawset(self, "_kitAlpha", a) if setAlpha then setAlpha(self, a) end end
	M.GetAlpha = function(self) return rawget(self, "_kitAlpha") or 1 end
	C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end,
		GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 4 } end,
		GetSpellBookItemInfo = function(i) return { spellID = 9000 + i, isPassive = i == 1 } end }
	C_Spell.IsSpellHarmful = function() return true end
	C_Spell.SpellHasRange = function() return true end
	tick = 0.02
	for _, counted in ipairs({ true, false }) do
		local users, targeted, ears = {}, false, {}
		C_Spell.EnableSpellRangeCheck = function(id, on)
			users[id] = counted and math.max(0, (users[id] or 0) + (on and 1 or -1)) or not counted and (on and 1 or 0) or 0
		end
		UnitExists = function(unit) return unit == "player" or unit == "target" and targeted end
		local make, pumpedWas = CreateFrame, #pumped
		CreateFrame = function(...)
			local frame = make(...)
			pumped[#pumped + 1] = frame
			ears[#ears + 1] = frame
			return frame
		end
		zoom = 10
		ns.TestKitRun("rangehint sharedcheck release")
		Advance(5)
		targeted = true
		for _, frame in ipairs(ears) do
			local fn = frame:GetScript("OnEvent")
			for id, n in pairs(users) do
				if n > 0 and id > 9000 and fn then pcall(fn, frame, "SPELL_RANGE_CHECK_UPDATE", id, true, true) end
			end
		end
		Advance(60)
		CreateFrame = make
		for i = #pumped, pumpedWas + 1, -1 do pumped[i] = nil end
		log = CinematicDB.rangeHintTestLog
		Check("release" .. (counted and ": DONE, every verdict" or ": a game that silences a shared check, told"),
			Has(log, "DONE: 7 pass, 0 fail") ~= nil and Has(log, "Lua error") == nil
			and Has(log, counted and "leaves it on for another" or "SILENCES it for another") ~= nil,
			Has(log, "Lua error") or Has(log, "verdict FAIL") or Has(log, "ANSWER") or Has(log, "DONE: ") or (log and log[#log]))
		if os.getenv("KIT_LOG") then for _, line in ipairs(log or {}) do print("  log: " .. line) end end
	end
	tick = 0.1
	M.SetAlpha, M.GetAlpha = setAlpha, getAlpha
	GetCameraZoom, CameraZoomOut, CameraZoomIn, UnitExists, C_Spell.EnableSpellRangeCheck, C_SpellBook, C_Spell.IsSpellHarmful,
		C_Spell.SpellHasRange, C_Spell.GetSpellName, UnitGUID, StaticPopup_Visible = unpack(was, 1, 11)
end
-- The targetframe step: a target frame whose portrait keeps what's written on it.
do
	local wasFrame, wasClass = rawget(_G, "TargetFrame"), UnitClassification
	local frame = CreateFrame("Frame", "TargetFrame", UIParent)
	_G.TargetFrame = frame
	UnitClassification = function() return "elite" end
	frame.TargetFrameContainer = CreateFrame("Frame", nil, frame)
	local p = frame.TargetFrameContainer:CreateTexture()
	frame.TargetFrameContainer.Portrait = p
	local c, gray, alpha = { 1, 1, 1 }, 0, 1
	p.SetVertexColor = function(_, r, g, b) c = { r, g, b } end
	p.GetVertexColor = function() return c[1], c[2], c[3], 1 end
	p.SetDesaturation = function(_, v) gray = v end
	p.GetDesaturation = function() return gray end
	p.SetAlpha = function(_, a) alpha = a end
	p.GetAlpha = function() return alpha end
	p.GetWidth = function() return 58 end
	p.GetParent = function() return frame.TargetFrameContainer end
	local shapeOf = ns.UnitPortraitShape
	ns.UnitPortraitShape = function()
		local shape = ns.StyleOn("ufStyle") and ns.db.ufShape or "game"
		if shape == "game" then return shape end
		return shape, frame.TargetFrameContainer, 3, ns.ThemePortraitRing(shape, 1)
	end
	-- (A piece's alpha kept, as in the game: the stand-in always says 1.)
	local M = wow.Methods
	local setAlpha, getAlpha, ignoring = M.SetAlpha, M.GetAlpha, M.IsIgnoringParentAlpha
	M.SetAlpha = function(self, a) rawset(self, "_kitAlpha", a) if setAlpha then setAlpha(self, a) end end
	M.GetAlpha = function(self) return rawget(self, "_kitAlpha") or 1 end
	M.IsIgnoringParentAlpha = function() return false end
	tick = 0.02
	local make, pumpedWas = CreateFrame, #pumped
	CreateFrame = function(...)
		local made = make(...)
		pumped[#pumped + 1] = made
		return made
	end
	ns.TestKitRun("rangehint targetframe")
	Advance(80)
	CreateFrame = make
	for i = #pumped, pumpedWas + 1, -1 do pumped[i] = nil end
	log = CinematicDB.rangeHintTestLog
	local bad = {}
	for _, line in ipairs(log or {}) do if line:find("verdict FAIL") then bad[#bad + 1] = line:match("verdict FAIL (.*)$") end end
	Check("targetframe: DONE, every verdict", Has(log, "DONE: ") ~= nil and Has(log, "Lua error") == nil and #bad == 0
		and Has(log, "hex portrait: the ring in it") ~= nil,
		#bad > 0 and table.concat(bad, " | ") or Has(log, "Lua error") or Has(log, "DONE: ") or (log and log[#log]))
	-- (The ring's animations, on groups that say they play; what they move is
	-- the Range Vision lab's. Textures made from here on only.)
	local group = M.CreateAnimationGroup
	M.CreateAnimationGroup = function()
		local anim = setmetatable({}, { __index = function() return function() end end })
		return { SetLooping = function() end, CreateAnimation = function() return anim end,
			Play = function(self) self.on = true end, Stop = function(self) self.on = false end,
			IsPlaying = function(self) return self.on == true end }
	end
	local ring = ns.RangeLooks.Frame()
	if ring then ring.motions, ring.moving = nil, nil end
	local pumpedAt = #pumped
	CreateFrame = function(...)
		local made = make(...)
		pumped[#pumped + 1] = made
		return made
	end
	ns.TestKitRun("rangehint ringanims")
	Advance(60)
	CreateFrame = make
	for i = #pumped, pumpedAt + 1, -1 do pumped[i] = nil end
	M.CreateAnimationGroup = group
	log = CinematicDB.rangeHintTestLog
	Check("ringanims: every verdict", Has(log, "verdict FAIL") == nil, Has(log, "verdict FAIL"))
	Check("ringanims: DONE, its settings back", Has(log, "DONE: ") ~= nil and Has(log, "Lua error") == nil
		and Has(log, "Chase clicked: picked") ~= nil and CinematicDB.rangeLookFrameRingAnim ~= "chase",
		Has(log, "Lua error") or Has(log, "DONE: ") or (log and log[#log]))
	if os.getenv("KIT_LOG") then for _, line in ipairs(log or {}) do print("  log: " .. line) end end
	-- (q58b2's two left, on their own.)
	ns.TestKitRun("rangehint targetfade")
	Advance(30)
	log = CinematicDB.rangeHintTestLog
	Check("targetfade: DONE, every verdict", Has(log, "DONE: 2 pass, 0 fail") ~= nil and Has(log, "Lua error") == nil,
		Has(log, "Lua error") or Has(log, "verdict FAIL") or Has(log, "DONE: "))
	if os.getenv("KIT_LOG") then for _, line in ipairs(log or {}) do print("  log: " .. line) end end
	tick = 0.1
	M.SetAlpha, M.GetAlpha, M.IsIgnoringParentAlpha = setAlpha, getAlpha, ignoring
	_G.TargetFrame, UnitClassification, ns.UnitPortraitShape = wasFrame, wasClass, shapeOf
end
-- The pressmacros step, hands off: one macro button, two forms' attacks in it.
do
	local info, action, spellInfo = GetMacroInfo, GetActionInfo, C_Spell.GetSpellInfo
	GetMacroInfo = function(i) if i == 121 then return " ", 1, "/cast [stance:3, harm] Heroic Strike; [harm] Fireball" end end
	GetActionText = function() return " " end
	GetActionInfo = function(slot) if slot == 9 then return "macro", 78, "spell" end return action(slot) end
	C_Spell.GetSpellInfo = function(id)
		if type(id) ~= "string" then return spellInfo(id) end
		for spell, each in pairs(SPELLS) do if each.name == id then return { name = id, spellID = spell } end end
	end
	ns.TestKitRun("rangehint pressmacros")
	Advance(20)
	log = CinematicDB.rangeHintTestLog
	Check("pressmacros: DONE, every verdict", Has(log, "DONE: 2 pass, 0 fail") ~= nil and Has(log, "Lua error") == nil,
		Has(log, "Lua error") or Has(log, "verdict FAIL") or Has(log, "DONE: ") or (log and log[#log]))
	GetMacroInfo, GetActionInfo, C_Spell.GetSpellInfo = info, action, spellInfo
end
-- The fartarget step, in CineMode: a target with its nameplate asks for
-- another, one without goes on by itself. A target past 60 yards (a plate at 100 only): Range Vision makes no
-- difference. Then one whose plate goes with Range Vision on: it must fail.
for _, broken in ipairs({ false, true }) do
	local plateFor, cineOn, toggle = C_NamePlate.GetNamePlateForUnit, ns.IsCineModeOn, Cinematic_ToggleCineMode
	local cine, plate = false, CreateFrame("Frame")
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	plate.UnitFrame.healthBar = CreateFrame("Frame", nil, plate.UnitFrame)
	plate.UnitFrame.name = plate.UnitFrame:CreateFontString()
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	C_NamePlate.GetNamePlateForUnit = function(unit)
		if unit ~= "target" or (broken and ns.RangeHintOn()) then return nil end
		return (broken or GetCVar("nameplateMaxDistance") == "100") and plate or nil
	end
	SetCVar("nameplateMaxDistance", "60")
	local near = true -- (the first target: its nameplate up, so another is asked for)
	local real = C_NamePlate.GetNamePlateForUnit
	C_NamePlate.GetNamePlateForUnit = function(unit)
		if near and unit == "target" then return plate end
		return real(unit)
	end
	ns.TestKitRun("rangehint fartarget")
	Advance(8)
	local asked = Has(CinematicDB.rangeHintTestLog, "asked: That one has its nameplate")
	local again = asked ~= nil
	near = false
	wow.Fire("PLAYER_TARGET_CHANGED")
	Advance(4)
	Advance(60)
	log = CinematicDB.rangeHintTestLog
	local same, differ = 0, 0
	for _, line in ipairs(log or {}) do
		if line:find("verdict PASS") and line:find("the same with Range Vision", 1, true) then same = same + 1 end
		if line:find("verdict FAIL") and line:find("the same with Range Vision", 1, true) then differ = differ + 1 end
	end
	Check("fartarget" .. (broken and ", a plate Range Vision takes away: told" or ": DONE, every state alike"),
		asked and Has(log, "DONE: ") and not Has(log, "Lua error") and again and Has(log, "found one without its nameplate") and (broken and differ == 1 or not broken and same == 1
				and Has(log, "plates at 100 yards: plate, bar up") ~= nil)
			and GetCVar("nameplateMaxDistance") == "60" and cine,
		("same %d, differ %d, distance %s, %s"):format(same, differ, tostring(GetCVar("nameplateMaxDistance")),
			tostring(Has(log, "Lua error") or Has(log, "DONE: ") or (log and log[#log]))))
	if os.getenv("KIT_LOG") then for _, line in ipairs(log or {}) do print("  log: " .. line) end end
	C_NamePlate.GetNamePlateForUnit, ns.IsCineModeOn, Cinematic_ToggleCineMode = plateFor, cineOn, toggle
end
-- The name-only watch, no test going: a target with its plate up says nothing,
-- one without is a line and one chat line, its plate going is a line.
do
	local plateFor, cineOn, logFn, printFn = C_NamePlate.GetNamePlateForUnit, ns.IsCineModeOn, ns.Log, ns.Print
	local plate, up, lines, chat = CreateFrame("Frame"), true, {}, 0
	plate.namePlateUnitToken = "nameplate7"
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	plate.UnitFrame.healthBar = CreateFrame("Frame", nil, plate.UnitFrame)
	ns.IsCineModeOn = function() return true end
	C_NamePlate.GetNamePlateForUnit = function(unit) return unit == "target" and up and plate or nil end
	ns.Log = function(kind, text) if kind == "nameonly" then lines[#lines + 1] = text end end
	ns.Print = function(text) if text:find("no nameplate", 1, true) then chat = chat + 1 end end
	wow.Fire("PLAYER_TARGET_CHANGED") Advance(3)
	local quiet = #lines == 0
	wow.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate3") Advance(3)
	quiet = quiet and #lines == 0
	up = false
	wow.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate7") Advance(3)
	local went = #lines == 1 and chat == 0 and lines[1]:find("its plate went", 1, true)
	wow.Fire("PLAYER_TARGET_CHANGED") Advance(3)
	wow.Fire("PLAYER_TARGET_CHANGED") Advance(3)
	Check("the name-only watch: quiet with a plate, a line as it goes, a line and one chat line without",
		quiet and went and #lines == 3 and chat == 1 and lines[2]:find("^targeted: plate NONE"),
		("%s, %d lines, %d chat: %s"):format(tostring(quiet), #lines, chat, tostring(lines[#lines])))
	C_NamePlate.GetNamePlateForUnit, ns.IsCineModeOn, ns.Log, ns.Print = plateFor, cineOn, logFn, printFn
end
-- The sound step (2026-12-12): its crossings and lengths, the game's sounds
-- and their end stood in; then one a client lacks, which it must tell.
for _, broken in ipairs({ false, true }) do
	local play, cineOn, toggle = PlaySound, ns.IsCineModeOn, Cinematic_ToggleCineMode
	local cine, handle = false, 0
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	SetCVar("Sound_EnableAllSound", "1")
	SetCVar("Sound_EnableSFX", "1")
	PlaySound = function(id, _, _, tells)
		if broken and id == 218229 then return false end
		handle = handle + 1
		local mine = handle
		if tells then timers[#timers + 1] = { at = now + 0.8, fn = function() wow.Fire("SOUNDKIT_FINISHED", mine) end } end
		return true, mine
	end
	for _, part in ipairs({ "look", "range" }) do
		if ns.rangePlaceOpen then ns.db.rangeSoundIn = 206593 ns.rangePlaceRows.Sound[part]:Refresh() ns.rangePlaceOpen("Sound", part) ns.rangePlaceClose() end
	end
	ns.db.rangeSoundIn = nil
	for _, line in ipairs(ns.rangeSoundLines or {}) do line.change.Click, line.none.Click = RealClick, RealClick end
	ns.OpenSoundPicker(0, function() end)
	local picker = _G.CinematicCombatSoundPicker
	for _, each in ipairs(picker.rows) do each.pick.Click = RealClick end
	picker:Hide()
	ns.TestKitRun("rangehint sound")
	Advance(60)
	log = CinematicDB.rangeHintTestLog
	local bad = {}
	for _, line in ipairs(log or {}) do
		-- (Where the panel sits: no layout here, judged in game.)
		if line:find("verdict FAIL") and not line:find("beside the popup", 1, true) then bad[#bad + 1] = line:match("verdict FAIL (.*)$") end
	end
	Check("sound" .. (broken and ", one the client lacks: told, nothing else" or ": DONE, every verdict"),
		Has(log, "Lua error") == nil and Has(log, "DONE: ") ~= nil and Has(log, "into range: 206593 played") ~= nil
		and (broken and #bad == 1 and bad[1]:find("218229", 1, true) ~= nil or not broken and #bad == 0),
		Has(log, "Lua error") or #bad > 0 and table.concat(bad, " | ") or Has(log, "DONE: ") or (log and log[#log]))
	Check("sound: settings and player put back", ns.db.rangeSoundIn == nil or ns.db.rangeSoundIn == 0)
	if os.getenv("KIT_LOG") then for _, line in ipairs(log or {}) do print("  log: " .. line) end end
	PlaySound, ns.IsCineModeOn, Cinematic_ToggleCineMode = play, cineOn, toggle
end
-- The clickspeed step (2026-12-12): its flights measured, then its one question.
-- (Its own watcher frame runs too, at 100 frames a second: a near flight's 28 ms.)
do
	local pumpedWas, makeFrame = #pumped, CreateFrame
	CreateFrame = function(...)
		local frame = makeFrame(...)
		pumped[#pumped + 1] = frame
		return frame
	end
	tick = 0.01
	local F = ns.RangeLooks.frames
	for _, t in ipairs({ F.clickHit, F.clickHead }) do
		t.SetAlpha = function(self, a) self._a = a end
		t.GetAlpha = function(self) return self._a or 0 end
		t.SetPoint = function(self, _, _, _, x, y) self._x, self._y = x, y end
		t.GetPoint = function(self) return "CENTER", nil, "BOTTOMLEFT", self._x, self._y end
	end
	ns.TestKitRun("rangehint clickspeed")
	for n = 1, 900 do
		-- (Other clicks on enemies meanwhile, as in run q0d03: not read as its own.)
		if n % 13 == 0 then ns.RangeLooks.Click(1100, 700, false) end
		Advance(0.1)
		local run = ns.TestKit.Running()
		-- (Waiting, not just asked: the log has the question a moment sooner.)
		if run and run.waiting and Has(CinematicDB.rangeHintTestLog, "How's its speed") then break end
	end
	local run = ns.TestKit.Running()
	if run and run.waiting then run.waiting.answer("button", "Right") end
	Advance(5)
	log = CinematicDB.rangeHintTestLog
	Check("clickspeed: nine flights and the answer", Has(log, "DONE: 10 pass, 0 fail") ~= nil and Has(log, "Lua error") == nil,
		Has(log, "Lua error") or Has(log, "verdict FAIL") or Has(log, "DONE: ") or (log and log[#log]))
	if os.getenv("KIT_LOG") then for _, line in ipairs(log or {}) do print("  log: " .. line) end end
	CreateFrame = makeFrame
	for i = #pumped, pumpedWas + 1, -1 do pumped[i] = nil end
	tick = 0.1
end
-- The beaconturn step: hands off to its one question, answered here each way.
for _, case in ipairs({ { "Row A", "DONE: 2 pass, 0 fail" }, { "Row B", "DONE: 1 pass, 1 fail" } }) do
	-- (The stand-in's groups: playing once played, their moves kept.)
	wow.Methods.Play = function(self) self._plays = true end
	wow.Methods.Stop = function(self) self._plays = false end
	wow.Methods.IsPlaying = function(self) return self._plays or false end
	wow.Methods.GetAnimations = function(self) return self end
	wow.Methods.GetSmoothProgress = function() return 0.5 end
	ns.TestKitRun("rangehint beaconturn")
	for _ = 1, 200 do
		Advance(0.1)
		local run = ns.TestKit.Running()
		if run and run.waiting and tostring(run.asked or ""):find("Which one glitches") or Has(CinematicDB.rangeHintTestLog, "Which one glitches") then break end
	end
	local run = ns.TestKit.Running()
	if run and run.waiting then run.waiting.answer("button", case[1]) end
	Advance(5)
	log = CinematicDB.rangeHintTestLog
	Check("beaconturn, answer " .. case[1], Has(log, case[2]) ~= nil and Has(log, "Lua error") == nil
		and Has(log, "row B circle: ") ~= nil and not _G.CinematicBeaconTurn:IsShown(),
		Has(log, "Lua error") or Has(log, "verdict FAIL") or Has(log, "DONE: ") or "never done")
end
-- The beaconcenter step: a plate with the game's parts, its level box as the
-- setting says, the bar's shift 18 left with Layout on (the real geometry:
-- platelayout.lua).
do
	local kept = { C_NamePlate, ns.PlateLayoutBarShift, ns.PlateLayoutChanged, ns.RangeTargetWhyNot, ns.Reachable,
		UnitIsPlayer, UnitGUID, UnitExists }
	local plate = CreateFrame("Frame")
	local uf = CreateFrame("Frame", nil, plate)
	plate.UnitFrame = uf
	uf.HealthBarsContainer = CreateFrame("Frame", nil, uf)
	uf.healthBar = CreateFrame("Frame", nil, uf.HealthBarsContainer)
	uf.name = uf:CreateFontString()
	local box = CreateFrame("Frame", nil, uf)
	uf.PlayerLevelDiffFrame = box
	rawset(box, "GetAlpha", function() return ns.db.styleOver_platePartLevel == "hide" and 0 or 1 end)
	-- (No plate till the game's enemy nameplates are on, then a moment later:
	-- run qb2f0 waited on for good with them off. And the box says what's missing.)
	local plateAt = now + 6
	local function PlateUp() return GetCVar("nameplateShowEnemies") == "1" and now >= plateAt end
	SetCVar("nameplateShowEnemies", "0")
	C_NamePlate = { GetNamePlateForUnit = function(unit) return unit == "target" and PlateUp() and plate or nil end,
		GetNamePlates = function() return PlateUp() and { plate } or {} end }
	ns.PlateLayoutBarShift = function() return ns.db.plateLayout and -18 or 0 end
	ns.PlateLayoutChanged = function() end
	ns.RangeTargetWhyNot = function() return nil end
	ns.Reachable = function() return true end
	UnitIsPlayer = function(unit) return unit == "player" end
	UnitGUID = function(unit) return "Creature-" .. tostring(unit) end
	UnitExists = function(unit) return unit == "target" or unit == "player" end
	local level, layout = ns.db.styleOver_platePartLevel, ns.db.plateLayout
	ns.TestKitRun("rangehint beaconcenter")
	Advance(40)
	log = CinematicDB.rangeHintTestLog
	Check("beaconcenter: three cases, every verdict", Has(log, "DONE: 10 pass, 0 fail") ~= nil and Has(log, "Lua error") == nil
		and not (_G.CinematicBeaconGuide and _G.CinematicBeaconGuide:IsShown()),
		Has(log, "Lua error") or Has(log, "verdict FAIL") or Has(log, "DONE: ") or (log and log[#log]))
	Check("beaconcenter: nameplates off at the start: turned on, the wait says what's missing, off again after",
		Has(log, "waiting on: that mob has no nameplate up") ~= nil and Has(log, "waiting on: nothing") ~= nil
		and GetCVar("nameplateShowEnemies") == "0", GetCVar("nameplateShowEnemies"))
	Check("beaconcenter: the level box setting put back", ns.db.styleOver_platePartLevel == level and ns.db.plateLayout == layout,
		tostring(ns.db.styleOver_platePartLevel) .. ", " .. tostring(ns.db.plateLayout))
	if os.getenv("KIT_LOG") then for _, line in ipairs(log or {}) do print("  log: " .. line) end end
	C_NamePlate, ns.PlateLayoutBarShift, ns.PlateLayoutChanged, ns.RangeTargetWhyNot, ns.Reachable =
		kept[1], kept[2], kept[3], kept[4], kept[5]
	UnitIsPlayer, UnitGUID, UnitExists = kept[6], kept[7], kept[8]
end
-- The release's two hands-off steps: every look through /cine prerelease's
-- check, and the click's landing with Shoulder Cam on, Frames follow you off.
do
	local keys = { "handleRangeHint", "rangeLookYou", "rangeLookPlate", "rangeLookClick", "shoulderCam", "shoulderCamFrames" }
	local before = {}
	for _, key in ipairs(keys) do before[key] = ns.db[key] end
	local fromSpot, getZoom = ns.ShoulderYouFromSpot, GetCameraZoom
	ns.ShoulderYouFromSpot = function() return -70, 130 end
	GetCameraZoom = function() return 6 end
	local chosen = ns.ProfileChosen
	ns.ProfileChosen = function() return true end
	for _, step in ipairs({ "everylook", "landing" }) do
		ns.TestKitRun("rangehint " .. step)
		Advance(60)
		log = CinematicDB.rangeHintTestLog
		Check(step .. ": runs through, no fail", Has(log, "DONE: 1 pass, 0 fail") ~= nil and Has(log, "Lua error") == nil,
			Has(log, "Lua error") or Has(log, "verdict FAIL") or Has(log, "SKIP") or Has(log, "DONE: ") or (log and log[#log]))
		for _, key in ipairs(keys) do
			if ns.db[key] ~= before[key] then Check(step .. ": put back", false, key .. " " .. tostring(ns.db[key])) end
		end
		if os.getenv("KIT_LOG") then for _, line in ipairs(log or {}) do print("  log: " .. line) end end
	end
	ns.ShoulderYouFromSpot, GetCameraZoom = fromSpot, getZoom
	ns.ProfileChosen = chosen
end
print(fails == 0 and "ALL PASS" or ("FAILED " .. fails))
-- luacheck: pop
if fails > 0 then os.exit(1) end
