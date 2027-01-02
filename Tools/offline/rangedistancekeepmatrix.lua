-- Range Vision's Distance: a range you picked is never dropped by another edit, its attack on your bars or not, however many
-- there are (Visions/RangeDistance.lua's D.Read, D.Write; card Tools/audits/2027-01-02-range-distance-keep.md):
--   python -I Tools/offline/run.py Tools/offline/rangedistancekeepmatrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, db = env.ns, env.ns.db
local Y, D = ns.RangeYards, ns.RangeDistance
local CLAW = 1822
local clawed = true
local spellOf, of = Y.SpellOf, Y.Of
Y.SpellOf = function(ask) if ask == "melee" then return clawed and CLAW or nil end return spellOf(ask) end
Y.Of = function(spell) if spell == CLAW then return 5 end return of(spell) end
-- As the page writes: every range with its color, one changed.
local function Edit(family)
	local list = D.Read(family, family)
	for _, step in ipairs(list) do step.r, step.g, step.b = step.r or 1, step.g or 1, step.b or 1 end
	list[1].r, list[1].g, list[1].b = 0, 1, 0
	D.Write(family, family, list)
end
-- And + with room for it: a plain distance more.
local function Plus(family, yards)
	local list = D.Read(family, family)
	if #list >= D.MOST then return end
	for _, step in ipairs(list) do step.r, step.g, step.b = step.r or 1, step.g or 1, step.b or 1 end
	list[#list + 1] = { ask = -yards, spell = -yards, yards = yards, r = 0, g = 0, b = 1 }
	D.Write(family, family, list)
end
Matrix.Run({
	name = "range-distance-keep", fixed = { client = client },
	dims = { { "place", { "You", "Plate", "Frame" } }, { "others", { "0", "1", "2", "3" } }, { "melee", { "first", "last" } },
		{ "away", { "never", "at an edit", "at a plus" } }, { "after", { "nothing", "edit", "edit twice" } } },
	cell = function(c)
		db["rangeLook" .. c.place] = "yards"
		ns.SetRangeRowSpell(c.place, -40)
		local words = {}
		for i = 1, tonumber(c.others) do words[i] = ("-%d:ff8800"):format(5 + i * 5) end
		table.insert(words, c.melee == "first" and 1 or #words + 1, "melee:ff0000")
		db[D.Key(c.place)] = table.concat(words, ",")
		clawed = c.away == "never"
		if c.away == "at an edit" then Edit(c.place) elseif c.away == "at a plus" then Plus(c.place, 25) end
		clawed = true
		if c.after ~= "nothing" then Edit(c.place) end
		if c.after == "edit twice" then Edit(c.place) end
		local text = db[D.Key(c.place)]
		local _, saved = text:gsub("%w+:%x%x%x%x%x%x", "")
		return ("%d saved, %s, %d shown"):format(saved, text:find("melee:", 1, true) and "melee kept" or "MELEE LOST", #D.Read(c.place, c.place))
	end,
	expect = function(c)
		local saved = tonumber(c.others) + 1 + (c.away == "at a plus" and 1 or 0)
		return ("%d saved, melee kept, %d shown"):format(saved, math.min(D.MOST, saved + 1))
	end,
})
