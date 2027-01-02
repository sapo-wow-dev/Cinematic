-- Range Vision's Distance with no attack on your bars (Visions/RangeHint.lua's Evaluate, RangeDistance.lua's D.Farthest): up by its
-- Show and in its ranges' colors by the plain distances you gave it (card Tools/audits/2027-01-02-range-distance-bare.md):
--   python -I Tools/offline/run.py Tools/offline/rangedistancebarematrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122
RANGE_ENV_RECORD = true
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, wow, Run, db = env.ns, env.wow, env.Run, env.ns.db
local Y, D = ns.RangeYards, ns.RangeDistance
env.EventMode()
ns.IsCineModeOn = function() return false end
db.handleRangeHint = true
local away = 42
Y.Within = function(yards) return away <= yards end
local full = {}
for slot, id in pairs(env.bars) do full[slot] = id end
local NAMES = { ["1.000 0.000 0.000"] = "red", ["1.000 1.000 0.000"] = "yellow", ["0.000 0.000 1.000"] = "blue", ["1.000 1.000 1.000"] = "white" }
local function Away(yards)
	away = yards
	for id, spell in pairs(env.SPELLS) do env.Answer(id, yards <= spell.range) end
end
Matrix.Run({
	name = "range-distance-bare", fixed = { client = client },
	dims = { { "place", { "You", "Plate" } }, { "bars", { "full", "empty" } }, { "look", { "distance", "icon" } }, { "ranges", { "none", "5 and 20" } },
		{ "show", { "always", "out", "in" } }, { "at", { "42", "28", "18", "4" } }, { "target", { "enemy", "friend" } } },
	cell = function(c)
		env.Target(false)
		Run(0.3)
		for slot in pairs(full) do env.bars[slot] = c.bars == "full" and full[slot] or nil end
		wow.Fire("ACTIONBAR_SLOT_CHANGED")
		wow.Fire("SPELLS_CHANGED")
		env.Only()
		for _, key in pairs(ns.RANGE_KEEP_KEY) do db[key] = 0 end
		local keys = ns.RANGE_MARK_KEYS[c.place]
		db[ns.RANGE_ROW_CHOICE[c.place]] = c.look == "distance" and "yards" or "spell"
		db["rangePlaceWhen" .. c.place] = c.show
		-- (With attacks: Frostbolt, 30. None: your main attack, which there isn't.)
		ns.SetRangeRowSpell(c.place, c.bars == "full" and 116 or "talents")
		db[D.Key(c.place)] = c.ranges == "none" and "" or "-5:ff0000,-20:ffff00"
		db[keys.own], db[keys.r], db[keys.g], db[keys.b] = true, 0, 0, 1
		db[keys.inOwn], db[keys.inR], db[keys.inG], db[keys.inB] = true, 1, 1, 1
		ns.RangeHintRefresh() ns.RangeLooksRefresh() ns.RangeMarksRefresh()
		Away(tonumber(c.at))
		env.Target(true, false, c.target == "friend")
		Run(1)
		local pl = ns.RangeState.places[c.place]
		local box = ns.rangeMarkBoxes[c.place]
		local line = box and box.words[1]
		if c.look == "icon" then return pl.show and "icon" or "nothing" end
		if not (line and line.on) then return "nothing" end
		return NAMES[rawget(line.text, "_color")] or tostring(rawget(line.text, "_color"))
	end,
	expect = function(c)
		local at, ranges = tonumber(c.at), c.ranges ~= "none"
		if c.target == "friend" then return "nothing" end
		-- (The farthest range it has: the attack's, or with none the 20 yd given; an icon has only its attack.)
		local far = c.bars == "full" and 30 or c.look == "distance" and ranges and 20 or nil
		if not far then return "nothing" end
		local inside = at <= far
		if c.show == "out" and inside or c.show == "in" and not inside then return "nothing" end
		if c.look == "icon" then return "icon" end
		return not inside and "blue" or ranges and (at <= 5 and "red" or at <= 20 and "yellow") or "white"
	end,
})
