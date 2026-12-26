-- Range Hint (Visions/RangeHint.lua), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/rangehint.lua
-- Off by default. On: no target, a dead target or no attack spell on your
-- bars shows nothing; a target out of the spell's range fades the mark in
-- with the spell's name, back in range fades it out; no answer (a friend, a
-- secret answer) shows nothing; Auto picks the longest-range attack on your
-- bars; a picked spell wins over Auto; the page turned off hides it; no
-- target stops the watching. Its row and icon are wired (Show in section,
-- Interface hub). Both clients. PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122 143
package.path = "Tools/offline/?.lua;" .. package.path
local client = arg and arg[1] or "forever"
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
-- (The dev copy. The player copy, which has it since v2.1.56:
-- Tools/offline/rangehintplayer.lua.)
for line in io.lines("CinematicDev.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk = loadfile((line:gsub("\\", "/")))
		if chunk then
			local ok, err = pcall(chunk, "CinematicDev", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "CinematicDev")
wow.Fire("PLAYER_LOGIN")

-- The game: your bars (slot -> spell), each spell's range and kind, the
-- target, and the range answer.
local SPELLS = {
	[116] = { name = "Frostbolt", range = 30, harmful = true },
	[2136] = { name = "Fire Blast", range = 20, harmful = true },
	[133] = { name = "Fireball", range = 35, harmful = true },
	[1459] = { name = "Arcane Intellect", range = 30, harmful = false },
	[6603] = { name = "Auto Attack", range = 0, harmful = true },
	[1082] = { name = "Claw", range = 0, harmful = true },
	[6795] = { name = "Growl", range = nil, harmful = true }, -- (no range given, as on a druid in run qa509)
}
local bars = { [1] = 116, [2] = 2136, [3] = 1459, [4] = 6603, [6] = 6795, [7] = 1082 }
local target = { exists = false, dead = false }
local answer = {} -- spell id -> true, false or nil
local asked = {}
GetActionInfo = function(slot)
	if bars[slot] then return "spell", bars[slot] end
end
C_Spell = C_Spell or {}
C_Spell.GetSpellInfo = function(id)
	local spell = SPELLS[id]
	if spell then return { name = spell.name, maxRange = spell.range, minRange = 0 } end
end
C_Spell.GetSpellName = function(id) return SPELLS[id] and SPELLS[id].name end
C_Spell.IsSpellHarmful = function(id) return SPELLS[id] and SPELLS[id].harmful or false end
C_Spell.IsSpellHelpful = function(id) return SPELLS[id] and not SPELLS[id].harmful or false end
C_Spell.IsSpellInRange = function(id, unit)
	asked[#asked + 1] = id
	if unit == "target" and target.exists then return answer[id] end
end
UnitExists = function(unit) return unit == "target" and target.exists or unit == "player" end
UnitIsDeadOrGhost = function(unit) return unit == "target" and target.dead or false end
UnitCanAttack = function(_, unit) return unit == "target" and target.exists and not target.friend or false end
UnitIsFriend = function(_, unit) return unit == "player" or (unit == "target" and target.friend == true) end
UnitClass = function() return "Mage", "MAGE" end
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. text)
	if not ok then failed = failed + 1 end
end

local RH = ns.RangeHint
Check(RH and ns.RangeHintChoices and ns.RangeHintRefresh, "the file loaded")
if not RH then print("FAIL stopping: no ns.RangeHint"); os.exit(1) end
local frame = RH.frame
Check(_G.CinematicRangeHint == frame, "its frame is CinematicRangeHint")
Check(ns.DEFAULTS.showInRange == nil and ns.DEFAULTS.handleRangeHint == false,
	"off by default: its icon's switch off, its page under it on (one switch turns it on)")
Check(not ns.RangeHintOn(), "a fresh profile: off")
-- No built-in profile turns it on: none writes its switches (check.lua's
-- snapshot of every built-in profile's settings, both clients), so each
-- has the defaults: off.
for _, c in ipairs({ "forever", "retail" }) do
	local file = io.open("Tools/offline/profile-settings-" .. c .. ".txt")
	local writes = {}
	if file then
		for line in file:lines() do
			if line:find("|showInRange=") or line:find("|handleRangeHint=") then writes[#writes + 1] = line end
		end
		file:close()
	end
	Check(file ~= nil and #writes == 0, ("%s: no built-in profile turns it on%s"):format(c,
		#writes > 0 and (": " .. table.concat(writes, ", ")) or ""))
end
Check(ns.DEFAULTS.rangePlaceSpellYouMAGE == "page" and ns.DEFAULTS.rangePlaceSpellPlateMAGE == "page"
	and ns.DEFAULTS.rangeHintSpellMAGE == "talents", "every place asks the page's spell to start with, the page's Auto")

-- Runs the frame's watcher for a while (as the game's frames would).
local function Run(seconds)
	local fn = frame:GetScript("OnUpdate")
	local t = 0
	while fn and t < seconds do
		fn(frame, 0.05)
		t = t + 0.05
		fn = frame:GetScript("OnUpdate")
	end
end
local function Target(exists, dead)
	target.exists, target.dead = exists, dead or false
	wow.Fire("PLAYER_TARGET_CHANGED")
end

-- Off: nothing runs. A target out of range shows nothing, nothing watches
-- (no per-frame work), no spell is asked, no Test, no Edit Mode box.
answer[116] = false
for i = #asked, 1, -1 do asked[i] = nil end
Target(true)
Run(1)
Check(RH.State().alpha == 0 and not RH.State().out, "off: a target out of range shows nothing")
Check(not RH.State().watching, "off: a new target starts no watching")
Check(#asked == 0, "off: no range asked of the game")
RH.Demo(3)
Check(not RH.Demoing() and not RH.State().watching, "off: the Test does nothing")
RH.EditEnter()
Check(not (RH.Mover() and RH.Mover():IsShown()), "off: no Edit Mode box")
RH.EditExit()

-- On. (Always, as a player from before: CineMode is off here.)
ns.db.outsideCineRange = true
ns.db.handleRangeHint = true
-- (These check the looks apart from Show for at least, 2026-12-12, which keeps
-- one up 1.5 s: at 0, gone as you cross, as before it. Its own: rangekeep.lua.)
for _, key in pairs(ns.RANGE_KEEP_KEY or {}) do ns.db[key] = 0 end
-- (Shows: Spell name, so the spell's name below reads back; the default,
-- None since 2026-12-03, draws the chevron alone: rangehintstyle.lua. A
-- look's setting reads only with Style on.)
ns.db.styleGeneral, ns.db.rangeHintText = true, "spell"
ns.db.showInRange = true
ns.db.handleFrames = true
ns.RangeHintRefresh()
Check(RH.Chosen() == 116, "Auto: the longest attack on your bars (Frostbolt 30 over Fire Blast 20; not the helpful 30)")
Run(0.15)
local s = RH.State()
Check(s.out and s.why == "out of range", "out of range: shown (" .. tostring(s.why) .. ")")
Check(s.alpha > 0 and s.alpha < 1, "it fades in, not at once (alpha " .. tostring(s.alpha) .. ")")
Run(1)
s = RH.State()
Check(s.alpha == 1, "faded fully in")
Check(s.name == "Frostbolt", "it says the spell's name (" .. tostring(s.name) .. ")")

answer[116] = true
Run(1)
s = RH.State()
Check(not s.out and s.why == "in range" and s.alpha == 0, "back in range: faded out, nothing shows")

answer[116] = nil
Run(0.5)
s = RH.State()
Check(not s.out and s.why == "no answer" and s.alpha == 0, "no answer (a friend, a secret): nothing shows")

answer[116] = false
target.friend = true
Target(true)
Run(1)
s = RH.State()
Check(not s.out and s.why == "not an enemy" and s.alpha == 0, "a friend the spell answers for: nothing shows (" ..
	tostring(s.why) .. ")")
target.friend = false

answer[116] = false
Target(true, true)
Run(1)
s = RH.State()
Check(not s.out and s.why == "target dead", "a dead target: nothing shows")

-- A picked spell wins over Auto.
target.dead = false
ns.RangeHintPickSpell(2136)
answer[2136] = false
ns.RangeHintRefresh()
Run(1)
s = RH.State()
Check(s.spell == 2136 and s.out and s.name == "Fire Blast", "a picked spell (Fire Blast) is the one asked")
ns.RangeHintPickSpell("auto")

-- The dropdown's list: Auto first, then the attacks by range.
local choices = ns.RangeHintChoices()
Check(choices[1].value == "page" and choices[1].text:find("Frostbolt"), "a place's list: the page's (Frostbolt) first")
Check(ns.RangeHintChoices("page")[1].value == "talents", "the page's own: Auto first")
ns.RangeHintPickSpell("page")
choices = ns.RangeHintChoices()
local ids = {}
for i = 2, #choices do ids[#ids + 1] = choices[i].value end
Check(table.concat(ids, ",") == "melee,116,2136", "then Melee range, then the attacks with a range, longest first, no helpful ("
	.. table.concat(ids, ",") .. ")")

-- A spell put on your bars counts after the bars change.
bars[5] = 133
wow.Fire("ACTIONBAR_SLOT_CHANGED")
Check(RH.Chosen() == 133, "a longer attack put on your bars becomes Auto's (Fireball 35)")
bars[5] = nil
wow.Fire("ACTIONBAR_SLOT_CHANGED")

-- Never Auto's (the user 2026-12-04): Hunter's Mark and Soothe Animal reach
-- past where anyone fights from. Still in the list to pick.
SPELLS[1130] = { name = "Hunter's Mark", range = 100, harmful = true }
SPELLS[2908] = { name = "Soothe Animal", range = 40, harmful = true }
bars[8], bars[9] = 1130, 2908
wow.Fire("ACTIONBAR_SLOT_CHANGED")
Check(RH.Chosen() == 116, "Hunter's Mark (100) and Soothe Animal (40) on your bars: Auto stays Frostbolt ("
	.. tostring(RH.Chosen()) .. ")")
local markIds = {}
for _, c in ipairs(ns.RangeHintChoices()) do markIds[#markIds + 1] = tostring(c.value) end
Check(table.concat(markIds, ","):find("1130,2908,116", 1, true) ~= nil
	and ns.RangeHintChoices()[1].text:find("Frostbolt"),
	"they're still in the list to pick, Auto says Frostbolt (" .. table.concat(markIds, ",") .. ")")
ns.RangeHintPickSpell(2908)
Check(RH.Chosen() == 2908, "picked, Soothe Animal is the one asked")
ns.RangeHintPickSpell("auto")
-- Nor are they steps (the user 2026-12-04): Frostbolt out of range with both
-- also out is 1 of 1, not 3 of 3; in range, 0 of 1.
local needSteps = ns.RangeLooksNeedSteps
ns.RangeLooksNeedSteps = function() return true end
target.exists, target.dead, target.friend = true, false, false
answer[116], answer[1130], answer[2908] = false, false, false
local out, most = RH.StepsOf(116, false)
Check(out == 1 and most == 1, ("out of range: Hunter's Mark and Soothe add no steps (%s of %s)"):format(
	tostring(out), tostring(most)))
out, most = RH.StepsOf(116, true)
Check(out == 0 and most == 1, ("in range: none counted either (%s of %s)"):format(tostring(out), tostring(most)))
out, most = RH.StepsOf(2908, false)
Check(out == 1 and most == 1, ("Soothe picked: it's its own step (%s of %s)"):format(tostring(out), tostring(most)))
ns.RangeLooksNeedSteps = needSteps
answer[1130], answer[2908] = nil, nil
bars[8], bars[9] = nil, nil

-- A warrior's Auto is Charge (the user 2026-12-04), not Throw; a rogue keeps
-- Throw. (Forever's ranges, run q4408: Throw 30, Charge 25.)
SPELLS[2764] = { name = "Throw", range = 30, harmful = true }
SPELLS[100] = { name = "Charge", range = 25, harmful = true }
local mageBars = bars
bars = { [1] = 2764, [2] = 100 }
UnitClass = function() return "Warrior", "WARRIOR" end -- luacheck: ignore 121
wow.Fire("ACTIONBAR_SLOT_CHANGED")
Check(RH.Chosen() == 100, "a warrior with Throw (30) and Charge (25): Auto is Charge (" .. tostring(RH.Chosen()) .. ")")
UnitClass = function() return "Rogue", "ROGUE" end -- luacheck: ignore 121
wow.Fire("ACTIONBAR_SLOT_CHANGED")
Check(RH.Chosen() == 2764, "a rogue with the same bars: Auto is Throw (" .. tostring(RH.Chosen()) .. ")")
UnitClass = function() return "Mage", "MAGE" end -- luacheck: ignore 121
bars = mageBars
wow.Fire("ACTIONBAR_SLOT_CHANGED")
Check(RH.Chosen() == 116, "back on the mage: Frostbolt again")
wow.Fire("ACTIONBAR_SLOT_CHANGED")

-- No attack on your bars.
local saved = bars
bars = { [1] = 1459 }
wow.Fire("ACTIONBAR_SLOT_CHANGED")
ns.RangeHintRefresh()
Run(1)
s = RH.State()
Check(not s.out and s.why == "no spell", "no attack on your bars: nothing shows")
bars = saved
wow.Fire("ACTIONBAR_SLOT_CHANGED")

-- The page off.
answer[116] = false
ns.RangeHintRefresh()
Run(1)
Check(RH.State().out, "(out of range again)")
ns.db.handleRangeHint = false
Run(1)
s = RH.State()
Check(not s.out and s.why == "off" and s.alpha == 0, "the page turned off: gone")
Check(not s.watching, "turned off with no refresh called: it stops watching by itself")
ns.db.visionsAll = false
ns.db.handleRangeHint = true
Run(1)
Check(not RH.State().out, "Enable Visions off (its parent): gone too")
ns.db.visionsAll = true

-- No target: it stops watching.
Target(false)
Run(1)
s = RH.State()
Check(not s.watching, "no target: it stops watching (no per-frame work)")
local before = #asked
Run(1)
Check(#asked == before, "and asks nothing more")

-- Edit Mode: the mark up as a sample with its box over it; a drag saves the
-- spot (shares of the screen) and moves the mark; right-click puts it back;
-- leaving Edit Mode hides the box and the sample. Page off: no box.
ns.db.handleRangeHint = false
RH.EditEnter()
Check(not (RH.Mover() and RH.Mover():IsShown()), "Edit Mode with the page off: no box")
RH.EditExit()
ns.db.handleRangeHint = true
RH.EditEnter()
Run(1)
local mover = RH.Mover()
s = RH.State()
Check(mover and mover:IsShown(), "Edit Mode: its box is shown")
Check(s.out and s.why == "edit mode" and s.alpha == 1, "Edit Mode: the mark shows as a sample, no target needed")
local w, h = UIParent:GetWidth(), UIParent:GetHeight()
mover.GetCenter = function() return 0.25 * w, 0.75 * h end -- (dropped there)
mover:GetScript("OnDragStop")(mover)
Check(ns.db.rangeHintX == 0.25 and ns.db.rangeHintY == 0.75, ("a drag saves the spot (%s, %s)"):format(
	tostring(ns.db.rangeHintX), tostring(ns.db.rangeHintY)))
mover.GetCenter = nil
mover:GetScript("OnClick")(mover, "RightButton")
Check(ns.db.rangeHintX == 0.25, "the right-click ending a drag doesn't reset it")
mover.draggedAt = nil
mover:GetScript("OnClick")(mover, "RightButton")
Check(ns.db.rangeHintX == ns.DEFAULTS.rangeHintX and ns.db.rangeHintY == ns.DEFAULTS.rangeHintY,
	"right-click puts it back to its first spot")
-- Its first spot where you stand (the user, 2026-12-02): the middle across,
-- 0.40 up, over the cast bar (0.33 sat on it, the user 2026-12-02), not 0.19
-- under the bars; a spot saved at an old first one (0.19, 0.33) moves there
-- once (Migrations.lua), one of your own stays.
Check(ns.DEFAULTS.rangeHintX == 0.5 and ns.DEFAULTS.rangeHintY == 0.40, ("its first spot is where you stand (%s, %s)"):format(
	tostring(ns.DEFAULTS.rangeHintX), tostring(ns.DEFAULTS.rangeHintY)))
do
	local old = { rangeHintX = 0.5, rangeHintY = 0.33,
		profiles = { A = { rangeHintX = 0.5, rangeHintY = 0.19 }, B = { rangeHintX = 0.3, rangeHintY = 0.19 } },
		profileResetPoints = { A = { settings = { rangeHintX = 0.5, rangeHintY = 0.33 } } } }
	ns.RangeHintSpotToYou(old)
	Check(old.rangeHintY == 0.40 and old.profiles.A.rangeHintY == 0.40
		and old.profileResetPoints.A.settings.rangeHintY == 0.40, "an old first spot saved (0.19, 0.33) moves over the cast bar")
	Check(old.profiles.B.rangeHintX == 0.3 and old.profiles.B.rangeHintY == 0.19, "a spot of your own stays")
end
-- The chevron alone by default (2026-12-03): Shows saved on the old default
-- (Spell name) goes back to None once; another pick stays.
Check(ns.DEFAULTS.rangeHintText == "none", "Shows: None by default (" .. tostring(ns.DEFAULTS.rangeHintText) .. ")")
do
	local old = { rangeHintText = "spell", profiles = { A = { rangeHintText = "spell" }, B = { rangeHintText = "words" } },
		profileResetPoints = { A = { settings = { rangeHintText = "spell" } } } }
	ns.RangeHintTextToNone(old)
	Check(old.rangeHintText == nil and old.profiles.A.rangeHintText == nil
		and old.profileResetPoints.A.settings.rangeHintText == nil, "Spell name saved (the old default) goes back to None")
	Check(old.profiles.B.rangeHintText == "words", "another Shows pick stays")
end
RH.EditExit()
Run(1)
s = RH.State()
Check(not mover:IsShown(), "leaving Edit Mode hides the box")
Check(not s.out and s.alpha == 0, "and the sample mark (no target)")

-- Wiring: a Vision since 2026-12-02 (Range Vision): no HUD row, its own
-- Show in row (In combat ticked), under Enable Visions, two tabs.
local row
for _, item in ipairs(ns.COMBAT_SHOW or {}) do if item.key == "rangehint" then row = item end end
Check(row == nil and ns.SHOW_IN_SWITCH.rangehint == nil, "no HUD row any more (a Vision's own row instead)")
-- (A Show in row per place since 2026-12-11, Tools/range-vision-alerts-plan.md:
-- Always ticked to start with, the user's "default show in row should just be always".)
local rowsOk = true
for _, place in ipairs(ns.RANGE_PLACES) do
	local key = "range:" .. place:lower()
	if ns.RANGE_PLACE_ROW[place] ~= key or ns.CINE_SHOW_SETTING[key] ~= "rangePlaceAlways" .. place
		or ns.DEFAULTS["rangePlaceAlways" .. place] ~= true then rowsOk = false end
end
Check(#ns.RANGE_PLACES == 7 and ns.RANGE_PLACE_ROW.Self == "range:self" and rowsOk,
	"a Show in row per place (Self highlight's too), Always ticked to start with")
Check(ns.PageSwitchOf and ns.PageSwitchOf("handleRangeHint") == "visionsAll", "its switch under Enable Visions ("
	.. tostring(ns.PageSwitchOf and ns.PageSwitchOf("handleRangeHint")) .. ")")
Check(ns.RangeVisionTabs == nil and ns.CreateRangePage ~= nil, "one page, no tabs")
-- Its row decides where: out of CineMode anywhere; in CineMode as Show in says.
-- (The mark shows as Under you's Spell icon only since 2026-12-05.)
ns.db.handleRangeHint = true
ns.db.rangeLookYou = "spell"
answer[116] = false
Target(true)
local cineOn = false
-- (The stand-in's frames keep no alpha: this one does, for the checks.)
RH.mark.SetAlpha = function(self, a) self._a = a end
RH.mark.GetAlpha = function(self) return self._a or 1 end
ns.IsCineModeOn = function() return cineOn end
-- (Its row is asked a few times a second, by the game's clock: one that moves here.)
local clock = 100
GetTime = function() clock = clock + 0.05 return clock end -- luacheck: ignore 121
local rowSays = false
ns.RowOnNow = function(key) return key == "range:you" and rowSays end
Run(1.5)
Check(RH.State().out and RH.mark:GetAlpha() > 0, "CineMode off: it shows wherever it's on")
cineOn = true
Run(1.5)
Check(RH.State().out and RH.mark:GetAlpha() == 0, "CineMode on, its row says not here: hidden")
rowSays = true
Run(1.5)
Check(RH.mark:GetAlpha() > 0, "CineMode on, its row says here: shown")
-- A fight's start (In combat): the row asked at once and the looks woken,
-- not on the next quarter-second tick (the user, 2026-12-05: "the letterbox
-- transition took a sec to start after clicking an enemy", in CineMode).
rowSays = false
Run(1.5)
Check(not ns.RangeVisionHere(), "out of a fight, its row says not here")
local kicks = 0
local kickWas = ns.RangeLooksKick
ns.RangeLooksKick = function() kicks = kicks + 1 end
rowSays = true
wow.Fire("PLAYER_REGEN_DISABLED")
Check(kicks == 1, ("a fight starts: the looks woken at once (%d)"):format(kicks))
Check(ns.RangeVisionHere(), "a fight starts: here at once")
wow.Fire("PLAYER_REGEN_DISABLED")
Check(kicks == 1, ("again with nothing changed: not woken again (%d)"):format(kicks))
ns.RangeLooksKick = kickWas

-- Melee range (the user 2026-12-02): your first melee attack on your bars
-- (Claw here), never Auto Attack (it answers nothing for range).
ns.RangeHintPickSpell("page")
local meleeChoices = ns.RangeHintChoices()
local meleeText
for _, c in ipairs(meleeChoices) do if c.value == "melee" then meleeText = c.text end end
Check(meleeText ~= nil and meleeText:find("Claw", 1, true) ~= nil, "the list has Melee range (" .. tostring(meleeText) .. ")")
Check(meleeChoices[2] and meleeChoices[2].value == "melee", "right after the page's")
ns.RangeHintPickSpell("melee")
Check(RH.Chosen() == 1082, "Melee range picked: it asks Claw (" .. tostring(RH.Chosen()) .. ")")
ns.RangeHintPickSpell(nil)
local _, _, melee = RH.Spells()
local auto = false
for _, id in ipairs(melee) do if id == 6603 then auto = true end end
Check(not auto, "Auto Attack isn't a melee choice")
Check(melee[1] == 1082, "a melee attack with a known range comes first, before one with none (Claw before Growl): "
	.. tostring(melee[1]))

print(failed == 0 and ("ALL PASS " .. client) or (failed .. " FAILED " .. client))
if failed > 0 then os.exit(1) end
