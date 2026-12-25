-- /cine debug rangeitems (Dev/RangeItemsTest.lua) run through offline: a clean
-- run where items answer as the plan hopes, and that it can't pass by accident:
-- items that answer nothing, answers secret in a fight, an item that always
-- says no, art that's missing; no icons left up after a Stop in the fight.
--   python -I Tools/offline/run.py Tools/offline/rangeitemskit.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	issecretvalue = function(value) return value == SECRET end
end)
local fails, now = 0, 100
local function Check(ok, text)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
local timers = {}
GetTime = function() return now end
debugprofilestop = function() return now * 1000 end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { Cancel = function(self) self.cancelled = true end }
	local function Tick()
		if t.cancelled then return end
		fn(t)
		C_Timer.After(every, Tick)
	end
	C_Timer.After(every, Tick)
	return t
end
local cine, shots, box = false, 0, ""
Screenshot = function() shots = shots + 1 end
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox, ns.PadTestBoxHide = function(text) box = tostring(text) end, function() end

-- The world: an enemy that comes closer once asked to walk, then a fight.
local world
local ITEM_YARDS = { 5, 8, 10, 15, 20, 25, 30, 35, 40, 45 }
local function ItemRange(id) -- (item 1000 + n * 10 + 0..3: ITEM_YARDS[n] yards)
	local n = math.floor((id - 1000) / 10)
	return id % 10 < 4 and ITEM_YARDS[n] or nil
end
InCombatLockdown = function() return world.fight end
UnitAffectingCombat = function() return world.fight end
UnitExists = function(unit) return unit == "player" or unit == "target" end
UnitCanAttack = function(_, unit) return unit == "target" end
UnitIsDead = function() return false end
C_Item = C_Item or {}
C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, ItemRange(id) and 0 or 4 end
C_Item.GetItemSpell = function(id)
	if ItemRange(id) and (world.loaded[id] or id % 2 == 0) then return "Use", 500000 + ItemRange(id) end
end
C_Item.RequestLoadItemDataByID = function(id) world.loaded[id], world.loadedAt = true, now end
C_Item.IsItemInRange = function(id)
	world.asked = world.asked + 1
	if world.silent then return nil end
	if world.late and world.loadedAt and now - world.loadedAt < 4 then return nil end -- (as q05f4: nothing at first, then plain)
	if world.fight and world.secret then return SECRET end
	if world.never then return false end
	return world.yards <= ItemRange(id)
end
C_Spell = C_Spell or {}
C_Spell.GetSpellInfo = function(id)
	if id > 500000 then return { name = "Use", minRange = 0, maxRange = id - 500000 } end
	return { name = "Bolt", minRange = 0, maxRange = 30 }
end
C_Spell.IsSpellHarmful = function() return true end
C_Spell.IsSpellInRange = function() return world.yards <= 30 end
C_Spell.GetSpellTexture = function() return 136 end
C_Spell.GetSpellCooldownDuration = function() return {} end
GetSpellBaseCooldown = function() return 8000 end
Enum.SpellBookSpellBank = Enum.SpellBookSpellBank or { Player = 0 }
C_SpellBook = C_SpellBook or {}
C_SpellBook.GetNumSpellBookSkillLines = function() return 1 end
C_SpellBook.GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 1 } end
C_SpellBook.GetSpellBookItemInfo = function() return { spellID = 686 } end

-- Frames: art ids by path, swipes that take a length.
local swipes = 0
world = { yards = 50, loaded = {}, asked = 0 }
local MakeFrame = CreateFrame
local hidden = {} -- (each hide of the frame holding the swipes)
CreateFrame = function(kind, ...)
	local frame = MakeFrame(kind, ...)
	if kind == "Cooldown" then
		local holder = (select(2, ...)):GetParent()
		local Hide = holder.Hide
		holder.Hide = function(self) hidden[#hidden + 1] = now return Hide(self) end
	end
	if kind == "Cooldown" then frame.SetCooldownFromDurationObject = function() swipes = swipes + 1 end end
	local MakeTexture = frame.CreateTexture
	frame.CreateTexture = function(...)
		local texture = MakeTexture(...)
		local Set = texture.SetTexture
		texture.SetTexture = function(self, file, ...) self.fileSet = file return Set(self, file, ...) end
		texture.GetTextureFileID = function(self)
			local file = tostring(self.fileSet)
			if file:find("NoSuchFile") or (world.noArt and file:find("ChallengeModeRunes")) then return nil end
			return 1000 + #file
		end
		return texture
	end
	return frame
end
local function Step(seconds)
	local till = now + seconds
	while now < till and ns.TestKit.Running() do
		now = now + 0.05
		if box:find("Walk up to your target", 1, true) then
			world.walked = (world.walked or 0) + 0.05
			world.yards = math.max(2, 50 - world.walked * 6)
			world.fight = world.walked > 9
		end
		local due = timers
		timers = {}
		for _, t in ipairs(due) do
			if t.at <= now then
				local ok, err = pcall(t.fn)
				if not ok then print("timer: " .. tostring(err)) fails = fails + 1 end
			else
				timers[#timers + 1] = t
			end
		end
	end
end
local function Lines(pattern)
	local hits = {}
	for _, line in ipairs(CinematicDB.rangeItemsTestLog or {}) do if line:find(pattern) then hits[#hits + 1] = line end end
	return hits
end
local function Run(label, with)
	world = { yards = 50, loaded = {}, asked = 0 }
	for key, value in pairs(with or {}) do world[key] = value end
	box = ""
	ns.HandleSlash("debug rangeitems full")
	Step(400)
	Check(ns.TestKit.Running() == nil, label .. ": it ends")
	return Lines("DONE: ")[1] or "no DONE"
end

local done = Run("items answer")
Check(done:find(" 0 fail", 1, true) and done:find(" 0 skip", 1, true), "items answer: clean: " .. done)
for _, pattern in ipairs({ "RESULT Q1 rings that answer: 30, wanted yards with none: none", "RESULT Q3 .*secret 0",
	"RESULT Q3 .*nest broke 0 of [1-9]", "RESULT Q4 .*45 %(", "RESULT Q7 swipe: 1 of 1" }) do
	Check(#Lines(pattern) == 1, "logged: " .. pattern .. " -> " .. tostring(Lines(pattern:match("^RESULT Q%d"))[1]))
end
Check(#CinematicDB.rangeItemsProbe.forever == 30, "30 items kept for the build")
Check(shots == 2, "2 screenshots: the art, the swipes (" .. shots .. ")")

done = Run("items that answer late", { late = true })
Check(done:find(" 0 fail", 1, true) and #Lines("RESULT Q1 rings that answer: 30, wanted yards with none: none") == 1,
	"items that answer late are waited for: " .. done)

local function MustFail(label, with, pattern)
	local line = Run(label, with)
	Check(#Lines("FAIL.*" .. pattern) >= 1, label .. ": fails on it: " .. tostring(Lines("FAIL.*" .. pattern)[1] or line))
end
MustFail("items answer nothing", { silent = true }, "0 items answer")
MustFail("secret in a fight", { secret = true }, "in the fight: plain")
MustFail("an item that always says no", { never = true }, "0 items seen saying both")
MustFail("art missing", { noArt = true }, "Rune ring")

world = { yards = 50, loaded = {}, asked = 0 }
box = ""
local before = #hidden
ns.HandleSlash("debug rangeitems full")
for _ = 1, 400 do
	Step(0.5)
	if world.fight then break end
end
Check(world.fight and ns.TestKit.Running() ~= nil, "stopped in the middle of the fight")
ns.HandleSlash("debug rangeitems")
Check(ns.TestKit.Running() == nil and #hidden > before, "a Stop ends it and hides the icons")
if fails > 0 then os.exit(1) end
-- luacheck: pop
