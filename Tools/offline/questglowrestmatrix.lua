-- Quest givers nearby (the Minimap page's Reveal, Visions/QuestGlow.lua) at
-- rest (the rest sleep, 2026-12-03), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/questglowrestmatrix.lua [forever|retail] < /dev/null
-- Each run in its own process: "old" (ns.perfOld.glowEvents: every plate
-- looked at each second, as before) and "new" (a plate's look as it's added
-- and once more a second later, all of them as quests, the level, a talk,
-- the tracking menu or a setting change). The frames' pass asks once a
-- second (ns.QuestGiversRevealed), as it would. After each wake path (a
-- giver's plate added, one removed, a quest taken that ends an offer, a
-- name that comes late, Quest turn-ins ticked, the pass not asking for a
-- while and asking again), what it says (revealed, the givers' names) must
-- read the same in both (FAIL: the new asleep where the old acted). Then
-- 20 s standing still with plates up: the new looks at none. PASS or FAIL.
local client = arg and arg[1] or "forever"
local which = arg and arg[2]
local clock = dofile("Tools/offline/restclock.lua")

if which ~= "old" and which ~= "new" then
	local oldRuns, newRuns = clock.Compare("Tools/offline/questglowrestmatrix.lua", client)
	-- (Old: a look of every plate each second or two, 4 plates up each.)
	clock.RestCheck("rest plate looks", oldRuns, newRuns, 0, 20)
	clock.RestCheck("rest loop runs", oldRuns, newRuns, 0, 20)
	clock.Done()
	return
end

local units = {} -- nameplateN -> { name, cursor (an atlas), id }
local looks = 0  -- plates looked at (their cursor asked)
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	clock.Install()
	SetUnitCursorTexture = function(texture, unit)
		looks = looks + 1
		local u = units[unit]
		texture._atlas = u and u.cursor or nil
		if not rawget(texture, "GetAtlas") then texture.GetAtlas = function(self) return self._atlas end end
		return u ~= nil and u.cursor ~= nil
	end
	UnitExists = function(unit) return units[unit] ~= nil end
	UnitIsPlayer = function() return false end
	UnitName = function(unit) return units[unit] and units[unit].name end
	UnitGUID = function(unit) return units[unit] and ("Creature-0-1-2-3-%d-0"):format(units[unit].id) end
	InCombatLockdown = function() return false end
end)
-- luacheck: pop
if which == "old" then ns.perfOld = { glowEvents = true } end
clock.Watch(wow, { "Visions/QuestGlow.lua" })

local db = ns.db
db.handleMinimap, db.minimapQuestGivers, db.minimapRevealTurnIns = true, true, false
ns.BumpSettings()

-- The frames' pass, asking once a second, while time goes on.
local asking = true
local function Ask() return ns.QuestGiversRevealed(clock.now) end
local function Wait(seconds)
	while seconds > 0 do
		if asking then Ask() end
		local step = math.min(1, seconds)
		clock.Advance(step)
		seconds = seconds - step
	end
end
local function Says(name)
	local shown, names = Ask()
	clock.Obs(name, ("%s %s"):format(shown and "revealed" or "not revealed", shown and tostring(names) or ""))
end
local function Add(unit, name, cursor, id)
	units[unit] = { name = name, cursor = cursor, id = id }
	wow.Fire("NAME_PLATE_UNIT_ADDED", unit)
end
local function Remove(unit)
	units[unit] = nil
	wow.Fire("NAME_PLATE_UNIT_REMOVED", unit)
end

Add("nameplate1", "Marshal Dughan", "Cursor Quest", 240)
Add("nameplate2", "Stormwind Guard", nil, 68)
Wait(2)
Says("start")
Add("nameplate3", "Smith Argus", "Cursor Quest", 514)
Wait(1.5)
Says("a giver's plate added")
Remove("nameplate1")
Wait(1.5)
Says("a giver's plate removed")
-- Taking his quest: his offer ends (the game's cursor over him with it).
units.nameplate3.cursor = nil
wow.Fire("QUEST_ACCEPTED", 1, 123)
wow.Fire("QUEST_LOG_UPDATE")
Wait(5)
Says("his quest taken, 5 s on")
-- A name the game gives a moment after the plate.
Add("nameplate4", nil, "Cursor Quest", 300)
Wait(0.4)
units.nameplate4.name = "Brother Paxton"
Wait(1.6)
Says("a name that came late")
-- A turn-in, counted once Quest turn-ins is ticked.
Add("nameplate5", "Goodman", "Cursor QuestTurnIn", 301)
Wait(1.5)
Says("a turn-in, turn-ins off")
db.minimapRevealTurnIns = true
ns.BumpSettings()
Wait(1.5)
Says("a turn-in, turn-ins ticked")

-- Standing still with the plates up, the pass asking each second.
clock.Reset()
looks = 0
Wait(20)
print(("RUNS rest plate looks %d"):format(looks))
clock.Runs("rest loop runs", "Visions/QuestGlow.lua")
Says("after standing still")

-- The pass not asking for a while (the reveal not in use), a plate meanwhile; then asking again.
asking = false
clock.Advance(12)
Remove("nameplate4")
Add("nameplate6", "Innkeeper Farley", "Cursor Quest", 295)
clock.Advance(1)
asking = true
Wait(1.5)
Says("asked again after a while")
clock.Done()
