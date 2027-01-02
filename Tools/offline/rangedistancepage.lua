-- Range Vision's page, a place's Distance group (Visions/RangeDistance.lua's MakePage) used as a player would in the Menu Lab's
-- window: on Under you, Nameplate and Target frame; opened, shown, ranges added, picked, changed and removed, their colors, its
-- Size, Text and side; the looks beside it left alone; the picture's words in the same colors; with the page off nothing changes.
--   python -I Tools/offline/many.py --clients rangedistancepage
-- luacheck: ignore 111 112 113 121 122 143 431
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/rangedistancepage-" .. client .. ".json"
local Kit = dofile("Tools/offline/checkkit.lua")
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, L, Y, D = ns.GetDB(), ns.L, ns.RangeYards, ns.RangeDistance
	local warned = #wow.warnings
	local BAR = { { 116, "Frostbolt", 30 }, { 133, "Fireball", 35 }, { 2136, "Fire Blast", 20 }, { 1822, "Claw", 5 } }
	local byId = {}
	for _, spell in ipairs(BAR) do byId[spell[1]] = spell end
	GetActionInfo = function(n) if BAR[n] then return "spell", BAR[n][1] end end
	C_Spell = setmetatable({ GetSpellInfo = function(id) local s = byId[id] return s and { name = s[2], maxRange = s[3], minRange = 0 } end,
		GetSpellName = function(id) return byId[id] and byId[id][2] end, IsSpellHarmful = function(id) return byId[id] ~= nil end,
		IsSpellHelpful = function() return false end, GetSpellTexture = function(id) return 1000 + id end }, { __index = C_Spell })
	UnitClass = function() return "Mage", "MAGE" end
	db.handleRangeHint = true
	wow.Fire("ACTIONBAR_SLOT_CHANGED")
	wow.Fire("SPELLS_CHANGED")
	ns.OpenOptions("Range Vision")
	Flush(SettingsPanel, 0.6)
	IsShiftKeyDown, IsControlKeyDown = function() return false end, function() return false end
	local R = ns.rangePage
	local G, P = R.distance, R.P
	local function Value(key) if db[key] == nil then return ns.DEFAULTS[key] end return db[key] end
	local function Shown(row) return row:IsShown() and row.list.frame:IsShown() end
	local function Line(label)
		for _, card in ipairs(P.cards) do
			for _, row in ipairs(card.lines) do if row.label == L[label] and row:IsShown() and card.frame:IsShown() then return row end end
		end
	end
	local function Said()
		local words = {}
		for i, step in ipairs(G.Steps()) do words[i] = tostring(step.ask) .. (step.base and "*" or "") end
		return table.concat(words, " ")
	end
	local function Tile(look) for _, tile in ipairs(R.tiles.buttons) do if tile:IsShown() and tile.look == look then return tile end end end
	for _, place in ipairs({ "You", "Plate", "Frame" }) do
		local function Is(name, got, want) Kit.Is(client .. " " .. place .. ": " .. name, got, want) end
		local function Check(name, ok, more) Kit.Check(client .. " " .. place .. ": " .. name, ok, more) end
		local keys = ns.RANGE_MARK_KEYS[place]
		db["rangeOff" .. place] = false
		R.Go(place)
		Check("Looks and Distance beside its name", R.groups:IsShown() and R.Group() == "Looks")
		R.PickLook("spell")
		R.groups.buttons[2]:Click()
		Is("Distance opens", R.Group(), "Distance")
		Check("no tiles, no tabs, no spells there", not Shown(R.tiles) and not Shown(R.tabs) and not Shown(R.strip),
			tostring(Shown(R.tiles)) .. " " .. tostring(Shown(R.tabs)) .. " " .. tostring(Shown(R.strip)))
		Is("Off to start with", G.When(), "off")
		Check("off: only Show", Line("Show") ~= nil and not Line("Size") and not Line("More") and not Line("Color"))
		-- Shown: a row of its own, the icon's kept.
		G.SetWhen("always")
		R.P.Touched()
		Is("Always", G.When(), "always")
		Is("the icon is still the icon's row", Value(ns.RANGE_ROW_CHOICE[place]), "spell")
		Is("one range", Said(), "talents*")
		Check("its range, color, size", Line("Range") ~= nil and Line("Color") ~= nil and Line("Size") ~= nil and Line("More") ~= nil)
		Check("one range can't be removed", not G.remove:IsShown())
		-- Ranges added, each a color none has.
		G.plus:Click()
		G.plus:Click()
		Is("three ranges", #G.Steps(), 3)
		local seen = {}
		for _, step in ipairs(G.Steps()) do
			local id = step.base and "base" or ("%.2f %.2f %.2f"):format(step.r, step.g, step.b)
			Check("its own color: " .. id, not seen[id])
			seen[id] = true
		end
		local near = 0
		for _, step in ipairs(G.Steps()) do Check("the closest first", step.yards > near, step.yards) near = step.yards end
		-- A range picked on the line, put on a plain distance, colored.
		G.Choose(1)
		G.range.button.Pick(-10)
		Check("10 yd picked", Said():find("-10", 1, true) ~= nil, Said())
		Is("it stays the picked one", G.range.button.Get(), -10)
		G.color.button.dots[3]:Click()
		local text = db[D.Key(place)]
		Check("its color saved with it", text:find("%-10:%x%x%x%x%x%x") ~= nil, text)
		local r, g, b = text:match("%-10:(%x%x)(%x%x)(%x%x)")
		-- The picture's words: that color inside 10 yd.
		R.stage.At(8, 1)
		local box = R.stage.boxes[place]
		local pr, pg, pb = box.words:GetTextColor()
		if type(pr) == "number" then
			Kit.Near(client .. " " .. place .. ": the picture's red", pr, tonumber(r, 16) / 255, 0.01)
			Kit.Near(client .. " " .. place .. ": the picture's green", pg, tonumber(g, 16) / 255, 0.01)
			Kit.Near(client .. " " .. place .. ": the picture's blue", pb, tonumber(b, 16) / 255, 0.01)
		end
		-- One already taken can't be picked twice.
		for _, each in ipairs(G.range.button.List()) do
			if each.value == -10 then Is("the picked one stays allowed", each.enabled(), true) end
			if each.yards == G.Steps()[2].yards and each.value ~= -10 then Is("taken: " .. tostring(each.value), each.enabled(), false) end
		end
		-- The farthest's color and the out of range one: the row's own.
		G.Choose(#G.Steps())
		G.color.button.dots[3]:Click()
		Kit.Near(client .. " " .. place .. ": the farthest's color is the row's in range", Value(keys.inG), 0.27)
		Is("and on", Value(keys.inOwn), true)
		G.Choose(#G.Steps() + 1)
		Check("past them all: Out of range, no list, no Remove", G.range.out:IsShown() and not G.range.button.Wanted() and not G.remove:IsShown())
		local was = db[D.Key(place)]
		G.color.button.dots[2]:Click()
		Check("its color is the row's out of range", Value(keys.own) == true and db[D.Key(place)] == was)
		-- A farther one in front of the last: it's the row's now, the last one's color kept.
		G.Choose(1)
		G.range.button.Pick(-40)
		Is("40 yd: the farthest, the row's own", ns.RangeRowSpell(ns.RangeRowListed(place .. "2") and place .. "2" or place) == -40 or Said():find("%-40%*") ~= nil, true)
		-- To the most, then back to one.
		-- (Two can have one color: picked so above. One + adds never has another's.)
		local function Twice()
			local count = 0
			for i, step in ipairs(G.Steps()) do
				for n, other in ipairs(G.Steps()) do
					if i < n and step.r and other.r and math.abs(step.r - other.r) + math.abs(step.g - other.g) + math.abs(step.b - other.b) < 0.02 then
						count = count + 1
					end
				end
			end
			return count
		end
		local twice = Twice()
		for _ = 1, 6 do G.plus:Click() end
		Is("five at most", #G.Steps(), D.MOST)
		Is("no color of another's added", Twice(), twice)
		Check("no + then", not G.plus:IsShown())
		for _ = 1, 6 do G.Choose(1) G.remove:Click() end
		Is("one left", #G.Steps(), 1)
		-- Size, More: text and side.
		G.size.slider:SetValue(150)
		G.size.slider:GetScript("OnValueChanged")(G.size.slider, 150)
		Kit.Near(client .. " " .. place .. ": its size", Value(keys.ySize), 1.5)
		G.more:GetScript("OnClick")(G.more)
		Check("More: the distance's own lines", Shown(G.text) and (Line("Align text") ~= nil) == (place == "Plate") and not Line("Spell") and not Line("When") and not Line("Range"))
		for _, button in ipairs(G.text.picks.buttons) do button:Click() end
		Is("its text, without the unit", Value(keys.yText), "bare")
		if place ~= "You" then Check("More: its side", Line("Side") ~= nil) end
		G.up:Click()
		Check("back: its ranges again", Line("Show") ~= nil and not Shown(G.text))
		-- Another When than the four: the whole list.
		G.SetWhen("arrive")
		P.Touched()
		Check("Coming into range: a list", Line("Show") == G.showAll)
		G.SetWhen("in")
		P.Touched()
		Check("In range: the four again", Line("Show") == G.show)
		-- Off: kept.
		G.SetWhen("off")
		P.Touched()
		Check("Off: its row kept", G.When() == "off" and Value("rangeYards" .. place .. "Off") == true)
		G.SetWhen("always")
		P.Touched()
		-- The looks beside it: another picked, the distance stays.
		R.groups.buttons[1]:Click()
		Check("Looks again: its tiles, no Distance among them", R.tiles:IsShown() and Tile("spell") ~= nil and not Tile("yards"))
		Is("one look picked", #R.Picks(), 1)
		for look in pairs({ trail = true, brackets = true, fade = true }) do
			local tile = Tile(look == "trail" and "trail:dots" or look)
			if tile then tile:Click() end
		end
		Check("its look changed, the distance still there", Value(ns.RANGE_ROW_CHOICE[place]) ~= "spell" and G.When() ~= nil)
		R.groups.buttons[2]:Click()
		Is("the distance as it was", G.When(), "always")
		-- The page off: nothing changes.
		local before = db[D.Key(place)]
		db.handleRangeHint = false
		G.plus:Click()
		G.color.button.dots[5]:Click()
		Is("page off: nothing added", db[D.Key(place)], before)
		db.handleRangeHint = true
		R.Go("home")
		Check("home: its line", R.cells[place]:IsShown())
	end

	-- A player from before: the Distance picked as Nameplate's one look, two more Distance rows for other spells.
	for key in pairs(db) do if type(key) == "string" and (key:find("^range")) then db[key] = nil end end
	db.rangeOffPlate = false
	db.rangeLookPlate, db.rangePlaceWhenPlate, db.rangePlaceSpellPlateMAGE = "yards", "always", 116
	local two = ns.RangeRowAdd("Plate")
	db[ns.RANGE_ROW_CHOICE[two]], db["rangePlaceWhen" .. two], db["rangePlaceSpell" .. two .. "MAGE"] = "yards", "always", 2136
	R.Go("Plate")
	Kit.Is("from before: opens at its distance", R.Group(), "Distance")
	Kit.Is("from before: one range till changed", #G.Steps(), 1)
	Kit.Is("from before: nothing written by looking", db[D.Key("Plate")], nil)
	Kit.Is("from before: its Show in is both rows'", #R.Picks(), 2)
	G.plus:Click()
	Kit.Is("+ takes the other row's attack first", Said(), "2136 116*")
	Kit.Check("and that row is gone", not ns.RangeRowListed(two))
	R.groups.buttons[1]:Click()
	Kit.Check("its looks: none picked, only the tiles", #R.Picks() == 0 and R.tiles:IsShown() and not Line("Color"))
	Tile("brackets"):Click()
	Kit.Check("a look picked beside it: a row of its own", #R.Picks() == 1 and Value("rangeLookPlate") == "yards" and Value(ns.RANGE_ROW_CHOICE[R.Picks()[1]]) == "brackets",
		tostring(R.Picks()[1]))
	Kit.Is("the distance kept", Said(), "2136 116*")
	-- No attack on your bars: the picture goes by the farthest range given, as the game does (Evaluate, Visions/RangeHint.lua).
	for key in pairs(db) do if type(key) == "string" and key:find("^range") then db[key] = nil end end
	for i = #BAR, 1, -1 do BAR[i] = nil end
	wow.Fire("ACTIONBAR_SLOT_CHANGED")
	wow.Fire("SPELLS_CHANGED")
	db.rangeOffPlate, db.rangeLookPlate, db.rangePlaceWhenPlate = false, "yards", "out"
	db[D.Key("Plate")] = "-20:ffff00"
	ns.RangeHintRefresh() ns.RangeLooksRefresh()
	R.Go("Plate")
	P.Touched()
	local function Words(yards)
		R.stage.At(yards, 1)
		local box = R.stage.boxes.Plate
		return box.words:GetAlpha() > 0.5
	end
	Kit.Is("no attack, 20 yd given, Out of range: nothing at 12 yd in the picture", Words(12), false)
	Kit.Is("and there at 30", Words(30), true)
	Flush(SettingsPanel, 0.3)
	for i = warned + 1, #wow.warnings do Kit.Check("no error", false, wow.warnings[i]) end
	Kit.Check("Y can", Y.Can())
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "list,only=range vision")
os.remove(out)
Kit.Done()
