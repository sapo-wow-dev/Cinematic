-- Range Vision's Distance, a color for each range (Visions/RangeDistance.lua) in play: the color of the closest range your
-- target is inside on each place, walking in and out; with no closer range, as it always was; a plain distance; no answer yet
-- keeps the color, a new target drops it; its Show on Off; an attack gone from your bars; what it costs.
--   python -I Tools/offline/many.py --clients rangedistance
-- luacheck: ignore 111 112 113 121 122
RANGE_ENV_RECORD = true
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Kit = dofile("Tools/offline/checkkit.lua")
local ns, Run, db = env.ns, env.Run, env.ns.db
local Y, D = ns.RangeYards, ns.RangeDistance
env.EventMode()
ns.IsCineModeOn = function() return false end
db.handleRangeHint = true
local away, known = 42, true
Y.Within = function(yards) if not known then return nil end return away <= yards end
local function Away(yards)
	away = yards
	for id, spell in pairs(env.SPELLS) do
		if known then env.Answer(id, yards <= spell.range) else env.Answer(id, nil) end
	end
end
local function Refresh() ns.RangeHintRefresh() ns.RangeLooksRefresh() ns.RangeMarksRefresh() end
local function Line(family) local box = ns.rangeMarkBoxes[family] return box and box.words[1] end
local function ColorNow(family) local line = Line(family) return line and rawget(line.text, "_color") end
local function Up(family) local line = Line(family) return line ~= nil and line.on == true end
local RED, YELLOW, BLUE, WHITE = "1.000 0.000 0.000", "1.000 1.000 0.000", "0.000 0.000 1.000", "1.000 1.000 1.000"
local function Setup(family, text, base, when)
	env.Target(false)
	Run(0.3)
	env.Only()
	local keys = ns.RANGE_MARK_KEYS[family]
	db["rangeLook" .. family], db["rangePlaceWhen" .. family], db["rangePlaceSpell" .. family .. "MAGE"] = "yards", when or "always", base
	db[D.Key(family)], db["rangeYards" .. family .. "Off"] = text, false
	-- (Out of range blue, the row's own in range white.)
	db[keys.own], db[keys.r], db[keys.g], db[keys.b] = true, 0, 0, 1
	db[keys.inOwn], db[keys.inR], db[keys.inG], db[keys.inB] = true, 1, 1, 1
	Refresh()
end

-- (The target frame's box needs the game's own frame, not stood in here: it draws by the same line.)
for _, family in ipairs({ "You", "Plate" }) do
	-- Papyrus's: blue out of range, yellow at 20 yards, red in melee; Frostbolt (30) the row's own, white.
	Setup(family, "-20:ffff00,-5:ff0000", 116)
	Away(42)
	env.Target(true)
	Run(0.5)
	for _, each in ipairs({ { 42, BLUE }, { 28, WHITE }, { 18, YELLOW }, { 12, YELLOW }, { 4, RED }, { 18, YELLOW }, { 28, WHITE }, { 33, BLUE } }) do
		Away(each[1])
		Run(1)
		Kit.Is(("%s %s: %d yd away"):format(client, family, each[1]), ColorNow(family), each[2])
	end
	-- (Two distances between the same two numbers of its words: the color still turns. Fire Blast 20, the words' 15-20.)
	Setup(family, "2136:ffff00", 133)
	Away(21)
	env.Target(true)
	Run(0.5)
	Kit.Is(family .. ": past Fire Blast", ColorNow(family), WHITE)
	local words = Y.Bracket
	Y.Bracket = function() return 20, 25, true end
	Away(20)
	Run(0.5)
	Kit.Is(family .. ": inside Fire Blast, the words the same", ColorNow(family), YELLOW)
	Y.Bracket = words

	-- No answer: as it was; a new target: not the last one's.
	known = false
	Away(20)
	Run(1)
	Kit.Is(family .. ": no answer keeps it", ColorNow(family), YELLOW)
	known = true
	Away(40)
	env.Target(true)
	Run(0.5)
	Kit.Is(family .. ": another target, past them all", ColorNow(family), BLUE)

	-- No closer range: its row's two colors, as before.
	Setup(family, "", 116)
	for _, each in ipairs({ { 42, BLUE }, { 28, WHITE }, { 4, WHITE } }) do
		Away(each[1])
		env.Target(true)
		Run(1)
		Kit.Is(("%s, one range: %d yd"):format(family, each[1]), ColorNow(family), each[2])
	end

	-- In range only, by a plain distance (25 yd, no spell): up inside it, gone past it.
	Setup(family, "-10:ff0000", -25, "in")
	for _, each in ipairs({ { 30, false }, { 22, true, WHITE }, { 8, true, RED }, { 30, false } }) do
		Away(each[1])
		env.Target(true)
		Run(1)
		Kit.Is(("%s, in range of 25 yd: %d yd"):format(family, each[1]), Up(family), each[2])
		if each[3] then Kit.Is(("%s, in range of 25 yd: %d yd, its color"):format(family, each[1]), ColorNow(family), each[3]) end
	end

	-- Show: Off and back, all kept.
	Setup(family, "-20:ffff00", 116)
	Away(18)
	env.Target(true)
	Run(0.5)
	db["rangeYards" .. family .. "Off"] = true
	Refresh()
	Run(0.6)
	Kit.Is(family .. ": Off, nothing up", Up(family), false)
	db["rangeYards" .. family .. "Off"] = false
	Refresh()
	Run(0.6)
	Kit.Is(family .. ": on again, as it was", ColorNow(family), YELLOW)
	env.Target(false)
	Run(0.5)
	db["rangeLook" .. family] = "none"
end

-- The list: the closest first; written back the same; the farthest the row's own; one with no attack now kept.
Setup("Plate", "-20:ffff00,-5:ff0000", 116)
local function Said(list)
	local words = {}
	for i, step in ipairs(list) do words[i] = tostring(step.ask) .. (step.base and "*" or "") end
	return table.concat(words, " ")
end
local list = D.Read("Plate", "Plate")
Kit.Is("the closest first", Said(list), "-5 -20 116*")
for _, step in ipairs(list) do if step.base then step.r, step.g, step.b = 1, 1, 1 end end
Kit.Is("written back: the row's own the same", D.Write("Plate", "Plate", list), nil)
Kit.Is("written back: the rest the same", db[D.Key("Plate")], "-5:ff0000,-20:ffff00")
list[#list + 1] = { ask = 133, spell = 133, yards = 35, r = 0, g = 1, b = 0 }
local last = D.Write("Plate", "Plate", list)
Kit.Check("a farther one: it's the row's own now", last ~= nil and last.ask == 133 and ns.RangeRowSpell("Plate") == 133)
Kit.Is("and the last one a closer range, its color kept", db[D.Key("Plate")], "-5:ff0000,-20:ffff00,116:ffffff")
db[D.Key("Plate")] = "melee:ff0000,-20:ffff00"
list = D.Read("Plate", "Plate")
Kit.Is("melee, none on your bars: left out", Said(list), "-20 133*")
D.Write("Plate", "Plate", list)
Kit.Check("and kept when another one is changed", db[D.Key("Plate")]:find("melee:ff0000", 1, true) ~= nil, db[D.Key("Plate")])
for _, junk in ipairs({ "x", ":", "116:zz", "-20:ffff00,,", ",,,", "116" }) do
	db[D.Key("Plate")] = junk
	Kit.Check("junk saved (" .. junk .. "): still its row", #D.Read("Plate", "Plate") >= 1)
end

-- What it costs: five ranges, a tick of the distance past them all (every one asked).
Setup("Plate", "-5:ff0000,-10:ff8800,-15:ffff00,2136:00ff00", 116)
Away(50)
env.Target(true)
Run(1)
env.record = false
ns.RangeMarksTick()
collectgarbage() collectgarbage("stop")
local N, kb, at = 2000, collectgarbage("count"), os.clock()
for _ = 1, N do env.now = env.now + 0.25 ns.RangeMarksTick() end
local ms, each = (os.clock() - at) * 1000 / N, (collectgarbage("count") - kb) * 1024 / N
collectgarbage("restart")
print(("a tick, five ranges: %.4f ms, %.1f bytes"):format(ms, each))
Kit.Check("a tick makes next to no garbage", each < 64, each)
Kit.Check("a tick under 0.1 ms", ms < 0.1, ms)
Kit.Done()
