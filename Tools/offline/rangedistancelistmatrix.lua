-- Range Vision's Distance, its Range list (Visions/RangeDistance.lua's Choices, RangeHint.lua's RangeHintChoices): what the row is
-- on is in it once, in words, whatever it is; and the Icon tile beside it asks for no picture of a plain distance (card
-- Tools/audits/2027-01-02-range-distance-list.md):
--   python -I Tools/offline/run.py Tools/offline/rangedistancelistmatrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/rangedistancelistmatrix-" .. client .. ".json"
local Matrix = dofile("Tools/offline/matrix.lua")
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db = ns.GetDB()
	local BAR = { { 116, "Frostbolt", 30 }, { 133, "Fireball", 35 }, { 1822, "Claw", 5 } }
	local byId, count = { [2136] = { 2136, "Fire Blast", 20 } }, 0
	for _, spell in ipairs(BAR) do byId[spell[1]] = spell end
	local asked = {}
	GetActionInfo = function(n) if n <= count then return "spell", BAR[n][1] end end
	C_Spell = setmetatable({ GetSpellInfo = function(id) local s = byId[id] return s and { name = s[2], maxRange = s[3], minRange = 0 } end,
		GetSpellName = function(id) return byId[id] and byId[id][2] end, IsSpellHarmful = function(id) return byId[id] ~= nil end,
		IsSpellHelpful = function() return false end, GetSpellTexture = function(id) asked[id] = true return 1000 + id end }, { __index = C_Spell })
	UnitClass = function() return "Mage", "MAGE" end
	db.handleRangeHint = true
	ns.OpenOptions("Range Vision")
	Flush(SettingsPanel, 0.6)
	local R = ns.rangePage
	local G = R.distance
	Matrix.Run({
		name = "range-distance-list", fixed = { client = client },
		dims = { { "place", { "You", "Plate", "Frame" } }, { "on", { "-20", "-40", "116", "2136", "melee", "talents", "auto" } }, { "bars", { "full", "empty" } },
			{ "closer", { "none", "-5" } }, { "picked", { "farthest", "closest" } } },
		cell = function(c)
			count = c.bars == "full" and #BAR or 0
			wow.Fire("ACTIONBAR_SLOT_CHANGED")
			wow.Fire("SPELLS_CHANGED")
			for key in pairs(db) do if type(key) == "string" and key:find("^range") then db[key] = nil end end
			db.handleRangeHint, db["rangeOff" .. c.place] = true, false
			db[ns.RANGE_ROW_CHOICE[c.place]], db["rangePlaceWhen" .. c.place] = "yards", "always"
			ns.SetRangeRowSpell(c.place, tonumber(c.on) or c.on)
			db[ns.RangeDistance.Key(c.place)] = c.closer == "none" and "" or "-5:ff0000"
			R.Go(c.place, nil, nil, "Distance")
			G.Choose(c.picked == "closest" and 1 or #G.Steps())
			local now, lit, bare = (G.range.button.Get()), 0, false
			for _, each in ipairs(G.range.button.List()) do
				if each.value == now then lit = lit + 1 end
				bare = bare or type(each.text) == "string" and each.text:find("^%-?%d+,") ~= nil or each.text == tostring(each.value)
			end
			for id in pairs(asked) do asked[id] = nil end
			R.Go(c.place, nil, nil, "Looks")
			Flush(SettingsPanel, 0.1)
			local picture = false
			for id in pairs(asked) do picture = picture or id < 0 end
			return ("%d in the list"):format(lit) .. (bare and ", A BARE NUMBER" or "") .. (picture and ", A PICTURE OF A DISTANCE" or "")
		end,
		expect = function() return "1 in the list" end,
	})
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "list,only=range vision")
os.remove(out)
