-- Range Vision's page (Visions/RangePage.lua) in the Menu Lab's window, used as a player would: each place added and switched,
-- its looks, icons added, picked one, several or all, each setting given to the picked ones alone, Mixed where they differ;
-- the range slider, When and the attacks, the colors, the sounds, Fine tuning's every line, the position in pixels; with the
-- page off nothing changes; Reset page takes it all back; the picture's walk ends by itself.
--   python -I Tools/offline/many.py --clients rangepage
-- arg 2: cost (ms and garbage of the page laid out again, and of the picture's walk a frame).
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what = arg and arg[1] or "forever", arg and arg[2] or "use"
local out = "Tools/style-lab/out/rangepage-" .. client .. "-" .. what .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. client .. ": " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
local function Ser(v)
	if type(v) ~= "table" then return tostring(v) end
	local words = {}
	for key, value in pairs(v) do words[#words + 1] = tostring(key) .. "=" .. Ser(value) end
	table.sort(words)
	return "{" .. table.concat(words, ",") .. "}"
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, kit, L, Y = ns.GetDB(), ns.lowHealthKit, ns.L, ns.RangeYards
	local warned = #wow.warnings
	-- A mage's bars; a shoulder camera and a target frame to say why a look can't show.
	local BAR = { { 116, "Frostbolt", 30 }, { 133, "Fireball", 35 }, { 2136, "Fire Blast", 20 }, { 1822, "Claw", 5 } }
	local byId = {}
	for _, spell in ipairs(BAR) do byId[spell[1]] = spell end
	GetActionInfo = function(n) if BAR[n] then return "spell", BAR[n][1] end end
	C_Spell = setmetatable({ GetSpellInfo = function(id) local s = byId[id] return s and { name = s[2], maxRange = s[3], minRange = 0 } end,
		GetSpellName = function(id) return byId[id] and byId[id][2] end, IsSpellHarmful = function(id) return byId[id] ~= nil end,
		IsSpellHelpful = function() return false end, GetSpellTexture = function(id) return 1000 + id end }, { __index = C_Spell })
	UnitClass = function() return "Mage", "MAGE" end
	db.handleRangeHint = true
	wow.Fire("ACTIONBAR_SLOT_CHANGED") -- (the bars above: read again)
	wow.Fire("SPELLS_CHANGED")
	ns.RangeHintChoices("page")
	ns.OpenOptions("Range Vision")
	Flush(SettingsPanel, 0.6)
	IsShiftKeyDown, IsControlKeyDown = function() return false end, function() return false end -- (the stand-in's own: held)
	local R = ns.rangePage
	Check(R ~= nil, "the page is made")
	if not R then return end
	local P = R.P
	kit.Refresh() -- (as the page shown again: it was up already)
	local SKIP = { log = true, sectionsOpen = true }
	local function Snap()
		local made = {}
		for key, value in pairs(db) do if not SKIP[key] then made[key] = Ser(value) end end
		return made
	end
	local function Changed(was)
		local now, words = Snap(), {}
		for key, value in pairs(now) do if was[key] ~= value then words[#words + 1] = key end end
		for key in pairs(was) do if now[key] == nil then words[#words + 1] = key end end
		return words
	end
	local function Value(key) if db[key] == nil then return ns.DEFAULTS[key] end return db[key] end
	local function LineIn(card, label)
		for _, row in ipairs(card.lines) do if row.label == L[label] and row:IsShown() and card.frame:IsShown() then return row end end
	end
	local function Line(label)
		for _, card in ipairs(P.cards) do
			local row = LineIn(card, label)
			if row then return row end
		end
	end
	-- (On its tab: opened first.)
	local function On(tab, label)
		if select(3, R.View()) ~= tab or select(4, R.View()) then R.SetTab(tab) end
		return Line(label)
	end
	local function Slide(s, value) s:SetValue(value) s:GetScript("OnValueChanged")(s, value) end
	-- (A slider about 0: the game's own runs from 0, Options.lua's Slider.)
	local function Mid(s) return select(2, s:GetMinMaxValues()) / 2 end
	local function SlidePx(s, value) Slide(s, value + Mid(s)) end
	local function Px(s) return s:GetValue() - Mid(s) end
	local function Tile(look) for _, tile in ipairs(R.tiles.buttons) do if tile:IsShown() and tile.look == look then return tile end end end
	local function Strip() local n = 0 for _, b in ipairs(R.strip.buttons) do if b:IsShown() then n = n + 1 end end return n end
	local function Has(list, value) for _, each in ipairs(list) do if each.value == value then return each end end end
	local function Picked() return table.concat(R.Picks(), " ") end
	local function Near(a, b, by) return type(a) == "number" and math.abs(a - b) < (by or 0.001) end

	if what == "cost" then
		for _, view in ipairs({ "home", "You", "Plate" }) do
			R.Go(view)
			local N = 200
			collectgarbage() collectgarbage("stop")
			local kb, at = collectgarbage("count"), os.clock()
			for _ = 1, N do P.Layout() end
			local ms, each = (os.clock() - at) * 1000 / N, (collectgarbage("count") - kb) / N
			collectgarbage("restart")
			print(("%-6s laid out again: %.3f ms, %.2f KB"):format(view, ms, each))
			Check(ms < 5, view .. ": laid out again in under 5 ms", ms)
		end
		R.stage.Walk()
		local tick = R.stage.driver:GetScript("OnUpdate")
		collectgarbage() collectgarbage("stop")
		local kb, at = collectgarbage("count"), os.clock()
		for _ = 1, 600 do tick(R.stage.driver, 1 / 60) end
		local ms, each = (os.clock() - at) * 1000 / 600, (collectgarbage("count") - kb) / 600
		collectgarbage("restart")
		print(("the picture's walk, a frame: %.4f ms, %.3f KB"):format(ms, each))
		Check(ms < 0.5, "a frame of the walk under 0.5 ms", ms)
		return
	end

	-- Home: a line per place that's on, a button for each other one: it adds the place and opens it; its switch keeps its look.
	Check(R.View() == "home" and R.cells.You:IsShown(), "opens at home, Under you there")
	for type in pairs(R.cells) do
		if type ~= "You" then
			R.Go("home")
			Check(R.adds.buttons[type]:IsShown() and not R.cells[type]:IsShown(), type .. ": off, a button to add it")
			R.adds.buttons[type]:Click()
			local on = type == "Self" and Value("rangeLookSelfHighlight") or type == "Sound" and Value("rangeSoundIn") ~= 0
				or ns.RANGE_ROW_CHOICE[type] and Value(ns.RANGE_ROW_CHOICE[type]) ~= "none"
			Check(on and not ns.RangePlaceOff(type) and R.View() == type, type .. ": added and open, it has a look")
			local look = ns.RANGE_ROW_CHOICE[type] and Value(ns.RANGE_ROW_CHOICE[type])
			R.headSwitch:Click()
			Check(ns.RangePlaceOff(type) and (not look or Value(ns.RANGE_ROW_CHOICE[type]) == look), type .. ": off, its look kept")
			R.headSwitch:Click()
			Check(not ns.RangePlaceOff(type), type .. ": and on again")
			R.back:Click()
			Check(R.View() == "home" and R.cells[type]:IsShown() and not R.adds.buttons[type]:IsShown(), type .. ": its line on home")
			R.cells[type]:Click()
			Check(R.View() == type, type .. ": its line opens it")
		end
	end

	-- Its spell: Auto first; one picked is the row's; its range set, the picture's too, and Auto takes it back.
	R.Go("You")
	local spell = On("Spell", "Spell").button
	Check(spell.List()[1].value == "talents" and Has(spell.List(), "melee") and Has(spell.List(), 133) and Has(spell.List(), 116) and not Has(spell.List(), "page"),
		"Auto, Melee range and your attacks listed")
	Check(spell.Get() == "talents", "starts on Auto", spell.Get())
	spell.Pick(116)
	Check(ns.RangeHintChosenSpell("You") == 116 and spell.Get() == 116, "Frostbolt picked: under you asks it")
	spell.Pick("talents")
	Check(spell.Get() == "talents", "Auto again")
	spell.Pick(116)
	local range = Line("Range")
	Check(range and range.slider ~= nil, "its Range slider")
	Check(not range.button:IsShown(), "Auto only once it's set")
	local stop
	for i, each in ipairs(Y.STOPS) do if each == 20 then stop = i end end
	Slide(range.slider, stop)
	P.Layout()
	Check(Y.Of(116) == 20 and ns.RangeStageYards(116) == 20, "20 yd set for Frostbolt", Y.Of(116))
	Check((range.slider.title:GetText() or ""):find("20", 1, true) ~= nil, "the slider says 20", range.slider.title:GetText())
	Check(range.button:IsShown(), "Auto is offered")
	range.button:Click()
	Check(Y.Of(116) == nil and ns.RangeStageYards(116) == 30, "Auto: its own 30 again", Y.Of(116))
	-- (B231: 33 yd by a talent, 41 past the longest stop on Forever, 30 again. Its icon pressed and let go, or moved a hair:
	-- nothing set; its own range is a stop of the slider and the picture; every stop is reached, and the slider's end follows.)
	do
		local cursor, down = GetCursorPosition, IsMouseButtonDown
		local tick, icon = R.stage.driver:GetScript("OnUpdate"), R.stage.ground[116]
		for _, own in ipairs({ 33, 41, 30 }) do
			byId[116][3] = own
			wow.Fire("SPELLS_CHANGED")
			P.Layout()
			kit.Refresh()
			R.stage.At(30, 1)
			local name, s = own .. " yd", On("Spell", "Range").slider
			local top = select(2, s:GetMinMaxValues())
			Check(top == #Y.STOPS + (Y.ITEMS[own] and 0 or 1), name .. ": the slider's end", top)
			Check(Y.Of(116) == nil and (s.title:GetText() or ""):find(own .. " ", 1, true) ~= nil, name .. ": shown as it is, nothing set", s.title:GetText())
			local scale, x = R.stage:GetEffectiveScale(), 0
			local function At(yards) x = ((R.stage:GetLeft() or 0) + 74 + yards * 9.2) * scale end -- (RangeStage's X0 and PX)
			GetCursorPosition, IsMouseButtonDown = function() return x, 0 end, function() return true end
			for _, off in ipairs({ -1, 0, 1 }) do
				At(own + off)
				icon:GetScript("OnMouseDown")(icon)
				tick(R.stage.driver, 0.02)
				x = x + 1
				tick(R.stage.driver, 0.02)
				icon:GetScript("OnMouseUp")(icon)
				Check(Y.Of(116) == nil and Value("rangeSpellYards") == "", name .. ": pressed, not dragged: nothing set", Y.Of(116))
			end
			At(own)
			icon:GetScript("OnMouseDown")(icon)
			At(20)
			tick(R.stage.driver, 0.02)
			Check(Y.Of(116) == 20, name .. ": dragged to 20", Y.Of(116))
			At(own)
			tick(R.stage.driver, 0.02)
			Check(Y.Of(116) == nil and ns.RangeStageYards(116) == own, name .. ": dragged back to its own", Y.Of(116))
			icon:GetScript("OnMouseUp")(icon)
			local got = {}
			for i = 1, select(2, s:GetMinMaxValues()) do
				Slide(s, i)
				local yards = ns.RangeStageYards(116)
				got[yards] = true
				Check((s.title:GetText() or ""):find(yards .. " ", 1, true) ~= nil and s:GetValue() == i, name .. ": stop " .. i .. " says what it sets", s.title:GetText())
				Check((Y.Of(116) == nil) == (yards == own), name .. ": only its own range is Auto", yards)
			end
			for _, each in ipairs(Y.STOPS) do Check(got[each], name .. ": the slider reaches " .. each) end
			Check(got[own], name .. ": and its own")
			Y.Set(116, nil)
		end
		GetCursorPosition, IsMouseButtonDown = cursor, down
		P.Layout()
	end

	-- A place: every look picked is the row's, the picture draws it with no error, its lines are its own.
	for _, type in ipairs({ "You", "Plate", "Frame", "Edge", "Camera", "Click" }) do
		R.Go(type)
		Check(R.View() == type and R.strip:IsShown() and Strip() == 1, type .. ": one spell")
		local looks = {}
		for _, tile in ipairs(R.tiles.buttons) do if tile:IsShown() then looks[#looks + 1] = tile.look end end
		Check(#looks >= 2, type .. ": its looks", #looks)
		for _, look in ipairs(looks) do
			R.SetTab("Look")
			Tile(look):Click()
			Check(Value(ns.RANGE_ROW_CHOICE[type]) == look, type .. " " .. look .. ": picked", Value(ns.RANGE_ROW_CHOICE[type]))
			Check(ns.RangeRowStatus(type) == nil, type .. " " .. look .. ": runs", ns.RangeRowStatus(type))
			local when = On("Spell", "When")
			Check(when ~= nil, type .. " " .. look .. ": When")
			for _, each in ipairs(when.button.List()) do
				Check(each.text ~= nil, type .. " " .. look .. ": When " .. tostring(each.value) .. " has words")
				On("Spell", "When").button.Pick(each.value)
				Check(Value("rangePlaceWhen" .. type) == each.value, type .. " " .. look .. ": When " .. each.value)
				local press = each.value == "pressout" or each.value == "pressin"
				Check((Line("Attacks") ~= nil) == press and R.presses:IsShown() == press, type .. " " .. look .. " " .. each.value .. ": its attacks only on a press")
				local both = each.value == "always" or each.value == "any"
				local one, two = On("Look", "Color"), Line("Out of range color")
				Check(not (one and two) and not (both and one) and not (not both and two), type .. " " .. look .. " " .. each.value .. ": one color, or both")
				R.stage.At(40, 0.5)
				R.stage.At(10, 0.5)
			end
			local dots = On("Look", "Color") or Line("Out of range color")
			if dots then
				-- (Each dot picked is lit and saved; the page's own color follows the page.)
				local line = dots.button
				for i = 0, #line.dots do
					local dot = line.dots[i]
					if dot:IsShown() and i <= 6 then
						dot:Click()
						line:Refresh()
						local lit = select(3, dot.ring:GetVertexColor())
						Check(lit == 0, type .. " " .. look .. ": color " .. i .. " picked, lit", lit)
					end
				end
				local open = kit.OpenColorPicker
				kit.OpenColorPicker = function(_, _, _, set) set(0.11, 0.22, 0.33) end
				line.dots[#line.dots]:Click()
				kit.OpenColorPicker = open
				line:Refresh()
				Check(select(3, line.dots[#line.dots].ring:GetVertexColor()) == 0, type .. " " .. look .. ": any color, lit")
			end
			-- Each line of its tabs and of Fine tuning works (a slider to both ends, a switch, a segment, a list).
			local shown = 0
			local function Use(list, under)
				for _, row in ipairs(list.lines) do
					if row:IsShown() and row.label then
						shown = shown + 1
						local name = type .. " " .. look .. " > " .. under .. row.label
						if row.switch then
							local on = row.switch.On()
							row.switch:Click()
							Check(row.switch.On() == not on, name .. ": switches")
							row.switch:Click()
						end
						if row.slider and row.slider:IsShown() then
							local lo, hi = row.slider:GetMinMaxValues()
							local first = row.slider:GetValue()
							for _, value in ipairs({ lo, hi }) do
								local was = Snap()
								if row.slider:GetValue() ~= value then
									Slide(row.slider, value)
									kit.Refresh()
									Check(#Changed(was) > 0 and math.abs(row.slider:GetValue() - value) < 0.001, name .. " = " .. value, row.slider:GetValue())
								end
							end
							Slide(row.slider, first)
						end
						for _, chip in ipairs(row.chips or {}) do
							local on = chip.Get()
							chip:Click()
							Check(chip.Get() == not on, name .. " " .. chip.searchLabel .. ": switches")
							chip:Click()
						end
						if row.button and row.button.List and row.label ~= L["Spell"] and row.label ~= L["When"] and row.label ~= L["Attacks"] then
							for _, each in ipairs(row.button.List()) do
								if each.value ~= nil then
									row.button.Pick(each.value)
									Check(row.button.Get() == each.value, name .. " = " .. tostring(each.value), row.button.Get())
								end
							end
						end
						if row.sub then
							P.Open(row, true)
							Check(#row.sub.lines > 0, name .. ": opens")
							Use(row.sub, under .. row.label .. " > ")
							P.Open(row, false)
						end
					end
				end
			end
			Use(R.card, "Look > ")
			R.SetTab("Spell")
			Use(R.spellCard, "Spell > ")
			R.SetTab("Look")
			Check(shown > 0, type .. " " .. look .. ": has lines", shown)
			if R.fineLine:IsShown() then
				shown = 0
				R.SetDeep(true)
				Use(R.deepCard, "Fine tuning > ")
				Check(shown > 0, type .. " " .. look .. ": Fine tuning has lines", shown)
				-- (Color by's own color, right under it: there for the two that use it, B315.)
				for i, row in ipairs(R.deepCard.lines) do
					if row.label == L["Color by"] and row:IsShown() then
						local own = R.deepCard.lines[i + 1]
						for _, each in ipairs(row.button.List()) do
							row.button.Pick(each.value)
							P.Layout()
							Check((own.label == L["Custom color"] and own:IsShown()) == (each.value == "custom" or each.value == "school"),
								type .. " " .. look .. ": Color by " .. each.value .. ", its color to pick")
						end
						row.button.Pick("custom")
						P.Layout()
						local open = kit.OpenColorPicker
						kit.OpenColorPicker = function(_, _, _, set) set(0.11, 0.22, 0.33) end
						own.dots[#own.dots]:Click()
						kit.OpenColorPicker = open
						Check(Value("rangeHintR") == 0.11 and Value("rangeHintB") == 0.33, type .. " " .. look .. ": its own color saved", Value("rangeHintR"))
					end
				end
				R.stage.At(40, 0.5)
				R.stage.At(10, 0.5)
				R.back:Click()
				Check(R.View() == type and not select(4, R.View()), type .. " " .. look .. ": back is the look again")
			end
		end
	end
	Check(not Has((function() R.Go("Camera") Tile("breathe"):Click() return On("Spell", "When").button.List() end)(), "always"), "Breathes: no Always")

	-- Where an icon sits: its side and pixels off it, and dragged in the picture. (Their other looks sit on the bar. A distance:
	-- its own group's More, rangedistancepage.lua.)
	for _, place in ipairs({ "Plate", "Frame" }) do
		local key = "rangeSpot" .. place
		R.Go(place)
		Tile(place == "Plate" and "brackets" or "fade"):Click()
		Check(not R.tabs.buttons.Position:IsShown(), place .. ": no Position for a look on the bar or portrait itself")
		for _, look in ipairs({ "spell" }) do
			R.SetTab("Look")
			Tile(look):Click()
			On("Spell", "When").button.Pick("always")
			local name = place .. " " .. look
			R.SetTab("Position")
			local side = Line("Side")
			Check(side ~= nil and Line("Left / right") ~= nil and Line("Up / down") ~= nil, name .. ": Position's lines")
			local function Side(value) db[key], db[key .. "X"], db[key .. "Y"], db[key .. "OffX"], db[key .. "OffY"] = value, 0, 0, 0, 0 P.Layout() kit.Refresh() end
			local box = R.stage.boxes[place]
			for _, each in ipairs({ "above", "below", "left", "right", "on" }) do
				Side(each)
				R.stage.At(30, 1)
				Check(ns.RangeSpot(place) == each and box.side == each, name .. ": " .. each .. ", the picture too", box.side)
				Check(box.grab:IsShown(), name .. " " .. each .. ": can be dragged")
				SlidePx(Line("Left / right").slider, 12)
				SlidePx(Line("Up / down").slider, -7)
				R.stage.At(30, 1)
				Check(ns.RangeSpot(place) == each and Value(key .. "OffX") == 12 and Value(key .. "OffY") == -7 and Value(key .. "X") == 0 and box.sx == 12 and box.sy == -7,
					name .. " " .. each .. ": 12 across, 7 down off it, the picture too", tostring(Value(key .. "OffX")) .. " " .. tostring(Value(key .. "OffY")))
			end
			-- (Dragged: picked up, moved, dropped; the spot follows the cursor, a side takes it when near.)
			Side("right")
			R.stage.At(30, 1)
			local cursor, down = GetCursorPosition, IsMouseButtonDown
			local cx, cy = 400, 400
			local centers = box.on.GetCenter
			local ax, ay = 400, 400
			box.on.GetCenter = function(self) local s = self:GetEffectiveScale() return ax / s, ay / s end
			GetCursorPosition, IsMouseButtonDown = function() return cx, cy end, function() return true end
			local scale = R.stage:GetEffectiveScale()
			local tick = R.stage.driver:GetScript("OnUpdate")
			box.grab:GetScript("OnMouseDown")(box.grab)
			tick(R.stage.driver, 0.02)
			Check(Value(key) == "right", name .. ": picked up and not moved, it stays", Value(key))
			cx, cy = cx + 40 * scale, cy + 30 * scale
			tick(R.stage.driver, 0.02)
			Check(Value(key) == "free" and Value(key .. "X") > 40 and math.abs(Value(key .. "Y") - 30 / box.px) <= 1, name .. ": dragged up and right, it's there",
				Value(key) .. " " .. Value(key .. "X") .. " " .. Value(key .. "Y"))
			P.Layout()
			Check(ns.RangeSpot(place) == "free" and Near(Px(Line("Left / right").slider), Value(key .. "X"), 0.6), name .. ": the sliders say so")
			cx, cy = 403, 402 -- (back to within a few px of where it was picked up)
			tick(R.stage.driver, 0.02)
			Check(Value(key) == "right", name .. ": near a side, it goes there", Value(key))
			cx, cy = 403 + 9000, 402 - 9000
			tick(R.stage.driver, 0.02)
			Check(Value(key .. "X") == 250 and Value(key .. "Y") == -110, name .. ": never dragged out of reach", Value(key .. "X"))
			GetCursorPosition, IsMouseButtonDown, box.on.GetCenter = cursor, function() return false end, centers
			tick(R.stage.driver, 0.02)
			IsMouseButtonDown = down
			local free = Value(key .. "X")
			tick(R.stage.driver, 0.02)
			Check(Value(key .. "X") == free, name .. ": let go, it stays")
			db[key], db[key .. "X"], db[key .. "Y"] = "free", 40, 20
			P.Layout()
			Line("Left / right").plus:Click()
			Check(Value(key .. "X") == 41 and Value(key .. "OffX") == 0, name .. ": its own spot, a pixel more moves the spot", Value(key .. "X"))
			R.reset:Click()
			Check(ns.RangeSpot(place) == ns.DEFAULTS[key] and Value(key .. "X") == ns.DEFAULTS[key .. "X"], name .. ": Reset", ns.RangeSpot(place))
			db[key], db[key .. "X"], db[key .. "Y"] = nil, nil, nil
			P.Layout()
		end
		R.Go("home")
		R.stage.At(30, 1)
		Check(not R.stage.boxes[place].grab:IsShown(), place .. ": not dragged by accident from home")
	end

	-- Under you's spot in pixels from the screen's middle: the mark goes there, Edit Mode's box and the page agree, the small
	-- screen drags it, a dragged spot isn't rounded by the page.
	do
		local RH = ns.RangeHint
		local at = {}
		local point = RH.frame.SetPoint
		RH.frame.SetPoint = function(self, a, to, b, x, y, ...) at.x, at.y = x, y return point(self, a, to, b, x, y, ...) end
		R.Go("You")
		R.PickLook("spell")
		R.SetTab("Position")
		kit.Refresh()
		local across, up = Line("Left / right"), Line("Up / down")
		Check(across and up and R.screen:IsShown(), "Under you's Position: two sliders under a small screen")
		local W, H = UIParent:GetWidth(), UIParent:GetHeight()
		local x, y, halfW, halfH = ns.RangeHintPixels()
		local unit = H / (2 * halfH) -- (a pixel, in the game's units)
		Check(x == 0 and y == Px(across.slider) + math.floor(-0.2 * halfH + 0.5) and Px(up.slider) == y, "they start at 0 and a tenth of the screen down",
			Px(across.slider) .. " " .. Px(up.slider))
		SlidePx(across.slider, -100)
		Check(ns.RangeHintPixels() == -100 and Near(db.rangeHintY or ns.DEFAULTS.rangeHintY, ns.DEFAULTS.rangeHintY), "100 px left: across only", tostring(db.rangeHintX))
		SlidePx(up.slider, 37)
		Check(ns.RangeHintPixels() == -100 and select(2, ns.RangeHintPixels()) == 37, "37 px up: up only")
		Check(at.x and Near(at.x, W / 2 - 100 * unit, 0.6) and Near(at.y, H / 2 + 37 * unit, 0.6), "the mark is there", tostring(at.x) .. " " .. tostring(at.y))
		across.plus:Click()
		up.less:Click()
		Check(ns.RangeHintPixels() == -99 and select(2, ns.RangeHintPixels()) == 36, "+ and -: a pixel each")
		local shift = IsShiftKeyDown
		IsShiftKeyDown = function() return true end
		across.less:Click()
		IsShiftKeyDown = shift
		Check(ns.RangeHintPixels() == -109, "- with Shift: ten", (ns.RangeHintPixels()))
		across.box:GetScript("OnMouseWheel")(across.box, 1)
		Check(ns.RangeHintPixels() == -108, "the mouse wheel over its box: one", (ns.RangeHintPixels()))
		-- (Every pixel is reached, none skipped: a third of the screen of them.)
		local missed = 0
		for px = -300, 300 do ns.SetRangeHintPixels(px, px) local a, b = ns.RangeHintPixels() if a ~= px or b ~= px then missed = missed + 1 end end
		Check(missed == 0, "every pixel can be set", missed)
		-- (The small screen: dragged right and up; near the middle line, on it.)
		local cursor, down = GetCursorPosition, IsMouseButtonDown
		local cx, cy, held = 0, 0, true
		GetCursorPosition, IsMouseButtonDown = function() return cx, cy end, function() return held end
		local center = R.screen.GetCenter
		R.screen.GetCenter = function() return 500, 500 end
		local scale, tick = R.screen:GetEffectiveScale(), R.screen.driver:GetScript("OnUpdate")
		cx, cy = 520 * scale, 510 * scale
		R.screen:GetScript("OnMouseDown")(R.screen)
		local px, py = ns.RangeHintPixels()
		Check(px > 0 and py > 0 and Near(px, 2 * py, 2), "clicked right and up of its middle: the row goes there", px .. " " .. py)
		cx = 501 * scale
		tick(R.screen.driver, 0.02)
		Check(ns.RangeHintPixels() == 0 and select(2, ns.RangeHintPixels()) == py, "near the middle line: on it", (ns.RangeHintPixels()))
		cx = 9000 * scale
		tick(R.screen.driver, 0.02)
		Check(ns.RangeHintPixels() == math.floor(halfW + 0.5), "never off the screen", (ns.RangeHintPixels()))
		held = false
		tick(R.screen.driver, 0.02)
		Check(not R.screen.driver:IsShown(), "let go: nothing runs")
		GetCursorPosition, IsMouseButtonDown, R.screen.GetCenter = cursor, down, center
		R.center:Click()
		Check(ns.RangeHintPixels() == 0, "Center: across alone")
		RH.EditEnter()
		local mover = RH.Mover()
		mover.GetCenter = function() return 0.253 * W, 0.618 * H end
		mover:GetScript("OnDragStop")(mover)
		mover.GetCenter = nil
		RH.EditExit()
		px, py = ns.RangeHintPixels()
		Check(Px(across.slider) == px and Px(up.slider) == py, "dragged in Edit Mode: the sliders follow", Px(across.slider))
		kit.Refresh()
		Check(Near(db.rangeHintX, 0.253) and Near(db.rangeHintY, 0.618), "the page shown: the dragged spot kept as it was", db.rangeHintX)
		R.reset:Click()
		Check(db.rangeHintX == ns.DEFAULTS.rangeHintX and db.rangeHintY == ns.DEFAULTS.rangeHintY, "Reset: the first spot itself")
		-- (A window over several screens, the game on the middle one: a step from the first spot moves it a step.)
		local rect = ns.ScreenRect
		ns.ScreenRect = function() return W / 4, 0, W / 2, H end
		ns.RangeHintRefresh()
		Check(Near(at.x, W / 2, 1), "several screens: the first spot on the game's", at.x)
		across.plus:Click()
		Check(Near(at.x, W / 2 + unit, 0.6) and Near(at.y, 0.4 * H, 1), "several screens: one step, no jump", at.x)
		Check(Px(across.slider) == 1, "several screens: the slider says the same", Px(across.slider))
		ns.ScreenRect = rect
		db.rangeHintX, db.rangeHintY = 0.3, 0.7 -- (left moved, for Reset page)
		kit.Refresh()
		RH.frame.SetPoint = nil
		R.SetTab("Look")
		Check(not R.screen:IsShown(), "another tab: the picture again")
	end
	-- (Left set, to see Reset page take it back.)
	db.rangeSpotFrame, db.rangeSpotFrameX, db.rangeSpotFrameY = "free", 44, 12

	-- Which attacks: the groups, then ones of your own.
	R.Go("Plate")
	Tile("brackets"):Click()
	On("Spell", "When").button.Pick("pressout")
	Line("Attacks").button.Pick("ranged")
	Check(ns.RangePressCounts("Plate", 116) and not ns.RangePressCounts("Plate", 1822), "Ranged attacks: Frostbolt counts, Claw doesn't")
	local claw
	for _, b in ipairs(R.presses.buttons) do if b:IsShown() and b.name == "Claw" then claw = b end end
	claw:Click()
	Check(ns.RangePressCounts("Plate", 1822), "Claw's icon: it counts too")
	Check(Line("Attacks").button.Get() == "own", "your own pick, said so", Line("Attacks").button.Get())
	Line("When").button.Pick("out")

	-- Another spell on the plate: its icon, on a spell no row has; its look held by another is dimmed and does nothing.
	R.SetTab("Look")
	Check(R.plus:IsShown(), "+ to add one")
	R.plus:Click()
	Check(db.rangeCopyPlate2 == true and Value("rangeLookPlate2") == "spell" and Value("rangePlaceWhenPlate2") == "always", "+: Nameplate's second row, a spell icon, Always")
	Check(ns.RangeHintChosenSpell("Plate2") ~= ns.RangeHintChosenSpell("Plate"), "on another spell")
	Check(Strip() == 2 and Picked() == "Plate2", "two in the strip, the new one picked", Picked())
	Check(Tile("brackets").other == "Plate" and (Tile("brackets").tip or "") ~= "", "Brackets is Nameplate's first: dimmed, its tip says whose")
	Tile("brackets"):Click()
	Check(Value("rangeLookPlate2") == "spell", "clicked: nothing changes")
	R.strip.remove:Click()
	Check(db.rangeCopyPlate2 == nil and Strip() == 1 and Picked() == "Plate", "Remove: gone", Picked())
	Check(not R.strip.remove:IsShown(), "the last one: no Remove")
	for _ = 1, 8 do if R.plus:IsShown() then R.plus:Click() end end
	Check(Strip() == 6 and not R.plus:IsShown() or #ns.RangeRowList() == ns.RANGE_MAX_ROWS and not R.plus:IsShown(), "six at most, twelve rows in all", Strip())
	while Strip() > 1 do R.Pick(R.strip.buttons[Strip()].slot) R.strip.remove:Click() end

	-- (Run qc424: a big icon over the nameplate was cut by the picture's top; the Look tab was 21 px too tall, so it scrolled.)
	do
		local canvas = ns.SettingsPageCanvas("Range Vision")
		for _, place in ipairs({ "You", "Plate", "Frame" }) do
			R.Go(place)
			local look = Value(ns.RANGE_ROW_CHOICE[place])
			Tile("spell"):Click()
			On("Spell", "When").button.Pick("always")
			for _, tab in ipairs({ "Look", "Spell", "Position" }) do
				R.SetTab(tab)
				Flush(SettingsPanel, 0.2)
				local child = canvas.scroll:GetScrollChild()
				local spare = child and canvas.scroll:GetHeight() - child:GetHeight()
				Check(spare and spare >= 10, place .. ", " .. tab .. ": 10 to spare (the game's texts are a little taller, run q69cc)", spare)
				Check(canvas.scroll:GetVerticalScrollRange() < 1, place .. ", " .. tab .. ": no scrolling", canvas.scroll:GetVerticalScrollRange())
			end
			if place ~= "You" then
				db["rangeSpot" .. place] = "above"
				On("Spell", "When").button.Pick("always")
				for _, size in ipairs({ 50, 100, 300 }) do
					Slide(On("Look", "Size").slider, size)
					R.stage.At(30, 1)
					Flush(SettingsPanel, 0.2)
					local icon = R.stage.boxes[place].icons[1]
					local top = icon and icon:GetTop() and icon:GetTop() * icon:GetEffectiveScale()
					local edge = R.stage:GetTop() * R.stage:GetEffectiveScale()
					Check(top and top <= edge - 1, place .. " at " .. size .. "%: whole in the picture", top and top - edge)
				end
				db["rangeSpot" .. place] = nil
			end
			db[ns.RANGE_ROW_CHOICE[place]] = look
		end
	end

	-- Several icons at once: click for one, its corner or Ctrl for more, All; a setting goes to the picked ones alone.
	do
		local Set = ns.RangeIconSetting
		R.Go("You")
		Tile("spell"):Click()
		R.plus:Click() R.plus:Click()
		R.strip.all:Click()
		local buttons = R.strip.buttons
		Check(Strip() == 3 and Picked() == "You You2 You3" and R.strip.all:IsShown(), "three icons, All picks them", Picked())
		Check(not R.strip.remove:IsShown(), "all picked: no Remove")
		Check(Tile("ripple").other == "several", "several picked: the other looks dimmed")
		-- (All: the place's own setting, so a new icon has it too.)
		Slide(Line("Size").slider, 200)
		Check(Value("rangeHintScale") == 2 and Value("rangeIconLookYou2") == "" and Set("You3", "scale") == 2, "All, Size 200: the place's own", Value("rangeHintScale"))
		-- (One.)
		buttons[2]:Click()
		Check(Picked() == "You2" and Line("Size").slider:GetValue() == 200, "the second clicked: it alone, its size said", Picked())
		Slide(Line("Size").slider, 120)
		Check(Set("You2", "scale") == 1.2 and Set("You", "scale") == 2 and Set("You3", "scale") == 2, "Size 120: the second alone", Value("rangeIconLookYou2"))
		-- (Two: its corner, and Ctrl on the third.)
		buttons[1].tick:Click()
		Check(Picked() == "You You2", "the first's corner: both", Picked())
		Check((Line("Size").slider.title:GetText() or ""):find(L["Mixed"], 1, true) ~= nil, "their sizes differ: Mixed", Line("Size").slider.title:GetText())
		local was = Snap()
		kit.Refresh() P.Layout() kit.Refresh()
		Check(#Changed(was) == 0, "Mixed shown changes nothing", table.concat(Changed(was), " "))
		-- (Flash in range: on the page only with an icon picked that shows in range; the rest never glow.)
		do
			local chip, was = R.shows.chips[3], {}
			local list = R.Picks()
			for _, slot in ipairs(list) do was[slot] = db["rangePlaceWhen" .. slot] end
			for _, when in ipairs(ns.RANGE_WHEN) do
				for _, slot in ipairs(list) do db["rangePlaceWhen" .. slot] = when end
				kit.Refresh() P.Layout() kit.Refresh()
				local glows = when == "always" or when == "in" or when == "arrive"
				Check(chip:IsShown() == glows, "When " .. when .. ": Flash in range " .. (glows and "there" or "not there"))
				Check(R.shows.chips[1]:IsShown() and R.shows.chips[2]:IsShown(), "When " .. when .. ": Cooldown and Red when far there")
			end
			for _, slot in ipairs(list) do db["rangePlaceWhen" .. slot] = was[slot] end
			kit.Refresh() P.Layout() kit.Refresh()
		end
		local cooldown = R.shows.chips[1]
		local before = Set("You3", "cooldown") and true or false
		ns.SetRangeIconSetting({ "You2" }, "cooldown", not before, false)
		kit.Refresh()
		cooldown:Click()
		Check(Set("You", "cooldown") == true and Set("You2", "cooldown") == true and (Set("You3", "cooldown") and true or false) == before, "Cooldown, mixed, clicked: on for both, the third as it was")
		local ctrl = IsControlKeyDown
		IsControlKeyDown = function() return true end
		buttons[1]:Click() buttons[2]:Click()
		IsControlKeyDown = ctrl
		Check(Picked() == "You2", "Ctrl on both: the last one stays", Picked())
		buttons[3].tick:Click()
		for _, each in ipairs(R.card.lines) do
			if each.label == L["Border"] and each:IsShown() then
				for _, b in ipairs(each.picks.buttons) do if b.value == "mark" then b:Click() end end
				Check(each.picks.buttons[3].words:GetTextColor() == 1, "Border Color: lit as it's clicked")
				Check(Set("You2", "border") == "mark" and Set("You3", "border") == "mark" and Set("You", "border") ~= "mark", "Border Color: the two picked")
			end
		end
		-- (The spell tab: When, Show in and the least time, to the picked.)
		On("Spell", "When").button.Pick("in")
		Check(Value("rangePlaceWhenYou2") == "in" and Value("rangePlaceWhenYou3") == "in" and Value("rangePlaceWhenYou") ~= "in", "When: the two picked")
		Check(Line("Spell").button.Get() == "mixed" and Has(Line("Spell").button.List(), "mixed"), "two spells: Mixed")
		was = Snap()
		Line("Spell").button.Pick("mixed")
		Check(#Changed(was) == 0, "Mixed picked: nothing changes")
		Slide(Line("Show for at least").slider, 3)
		Check(Value(ns.RANGE_KEEP_KEY.You2) == 3 and Value(ns.RANGE_KEEP_KEY.You3) == 3 and Value(ns.RANGE_KEEP_KEY.You) ~= 3, "Show for at least: the two picked")
		-- (Clicked in the picture.)
		R.SetTab("Look")
		R.PickAll()
		R.stage.At(10, 1)
		local icon = R.stage.youBox.icons[3]
		Check(icon and icon.slot == "You3", "the picture has the third")
		if icon then icon.k = 1 icon:GetScript("OnMouseUp")(icon) Check(Picked() == "You3", "clicked in the picture: it alone", Picked()) end
		-- (Position is the whole row's: nothing picked changes there.)
		R.SetTab("Position")
		buttons[1]:Click()
		Check(Picked() == "You3" and not buttons[1].tick:IsShown() and Line("Close the gaps") ~= nil, "Position: the whole row's", Picked())
		local gap = Line("Gap")
		Check(gap and gap.slider:GetValue() == 1, "Gap: 1 pixel at first", gap and gap.slider:GetValue())
		if gap then
			local function Apart() -- (the small screen's icons: the gap shows there too, and all are even)
				local at = {}
				for _, icon in ipairs(R.screen.icons) do if icon:IsShown() then at[#at + 1] = select(4, icon:GetPoint(1)) end end
				local step = at[2] and at[2] - at[1] or 0
				for i = 3, #at do if math.abs(at[i] - at[i - 1] - step) > 0.01 then return "uneven" end end
				return step
			end
			local small = Apart()
			Slide(gap.slider, 7)
			Check(type(small) == "number" and small > 0 and type(Apart()) == "number" and Apart() > small,
				"Gap 7: the small screen's icons further apart, all even", tostring(small) .. " then " .. tostring(Apart()))
			Check(db.rangeIconYouGap == 7 and db.rangeIconPlateGap == ns.DEFAULTS.rangeIconPlateGap, "Gap 7: this place's alone", db.rangeIconYouGap)
			db.rangeIconYouGap = nil
		end
		R.SetTab("Look")
		-- (A new icon looks as the picked one; Remove takes the picked alone.)
		R.Pick("You2")
		R.plus:Click()
		Check(Picked() == "You4" and Set("You4", "scale") == 1.2 and Value("rangePlaceWhenYou4") == "in", "+ with the second picked: the new one as it", Set("You4", "scale"))
		buttons[2].tick:Click()
		R.strip.remove:Click()
		Check(Strip() == 2 and db.rangeCopyYou2 == nil and db.rangeCopyYou4 == nil and db.rangeCopyYou3 == true, "two picked, Remove: those two gone", Strip())
		-- (All again: Size to all, each its own no more.)
		R.PickAll()
		Slide(Line("Size").slider, 100)
		Check(Set("You", "scale") == 1 and Set("You3", "scale") == 1, "All, Size 100: every icon")
	end

	-- A look that can't show says why.
	local turns, alone = ns.ShoulderTurnsToTarget, ns.IsLeftAlone
	ns.ShoulderTurnsToTarget = function() return true end
	R.Go("Camera")
	Check((Tile("lean").tip or ""):find("Shoulder Cam", 1, true) ~= nil and not Tile("breathe").tip, "Leans says Shoulder Cam turns the camera; Breathes doesn't")
	ns.ShoulderTurnsToTarget = function() return false end
	R.Go("Camera")
	Check(Tile("lean").tip == nil, "not turning: nothing to say")
	ns.ShoulderTurnsToTarget = turns
	local frame = _G.TargetFrame
	_G.TargetFrame = CreateFrame("Frame", nil, UIParent)
	ns.IsLeftAlone = function() return false end
	R.Go("Frame")
	Check(Tile("fade").tip == nil, "the game's target frame there: nothing to say", Tile("fade").tip)
	ns.IsLeftAlone = function(name) return name == "TargetFrame" end
	R.Go("Frame")
	Check((Tile("fade").tip or ""):find("another addon", 1, true) ~= nil, "replaced: it says so")
	_G.TargetFrame, ns.IsLeftAlone = frame, alone

	-- Self highlight: its parts toggle, the last one stays.
	if R.cells.Self then
		R.Go("Self")
		local function Parts() return (Value("rangeLookSelfHighlightCircle") and "C" or "") .. (Value("rangeLookSelfHighlightOutline") and "O" or "") .. (Value("rangeLookSelfHighlightIcon") and "I" or "") end
		Check(Parts() == "C", "starts as the circle", Parts())
		Tile("Icon"):Click()
		Check(Parts() == "CI", "Icon too", Parts())
		Tile("Circle"):Click()
		Tile("Icon"):Click()
		Check(Parts() == "I", "the last one stays", Parts())
	end

	-- Sound: each line's picker saves its sound and says it.
	R.Go("Sound")
	local pick = ns.OpenSoundPicker
	ns.OpenSoundPicker = function(_, set) set(206823) end
	Line("Coming in").button:Click()
	Check(Value("rangeSoundIn") == 206823 and Line("Coming in").button.words:GetText() == ns.CombatSoundName(206823), "a sound for coming in, its name on the button")
	ns.OpenSoundPicker = function(_, set) set(0) end
	Line("Going out").button:Click()
	Check(Value("rangeSoundOut") == 0 and Line("Going out").button.words:GetText() == L["None"], "none for going out")
	ns.OpenSoundPicker = pick

	-- The page off: nothing on it changes a setting.
	R.Go("Plate")
	db.handleRangeHint = false
	kit.Refresh()
	P.Layout()
	local was = Snap()
	for _, tile in ipairs(R.tiles.buttons) do if tile:IsShown() then tile:Click() end end
	R.plus:Click()
	R.headSwitch:Click()
	R.Go("You")
	for _, chip in ipairs(R.shows.chips) do chip:Click() end
	R.SetTab("Position")
	Line("Left / right").plus:Click()
	R.center:Click() R.reset:Click()
	R.Go("home")
	for _, button in pairs(R.adds.buttons) do button:Click() end
	Check(#Changed(was) == 0, "the page off: nothing changes", table.concat(Changed(was), " "))
	db.handleRangeHint = true
	kit.Refresh()

	-- The walk ends by itself, and the picture rests (its driver hidden).
	R.Go("home")
	R.stage.Walk()
	Check(R.stage.Walking(), "it walks")
	local tick, n = R.stage.driver:GetScript("OnUpdate"), 0
	while R.stage.driver:IsShown() and n < 3000 do tick(R.stage.driver, 1 / 30) n = n + 1 end
	Check(not R.stage.Walking() and not R.stage.driver:IsShown(), "it ends and rests", n / 30)

	-- A link to a look opens its place.
	ns.OpenRangeLookStyle("rangeLookBrackets")
	Check(R.View() == "Plate", "a link to Brackets opens Nameplate", R.View())
	ns.OpenOptions("Range Hint Style")
	Flush(SettingsPanel, 0.3)
	Check(ns.PageOnScreen("Range Vision"), "the old Look page's links open this page")

	-- The icon switched off on the old Look page: its way back on, there only for those players.
	do
		local key = "tabOn:" .. ns.RANGE_STYLE_TABS .. ":1"
		R.Go("home")
		R.Go("You")
		R.PickLook("spell")
		P.Layout()
		Check(not Line("Icon"), "no Icon line for a player who never switched it off")
		db[key] = false
		P.Layout()
		local icon = Line("Icon")
		Check(icon ~= nil, "the icon off: its Icon line")
		if icon then
			icon.switch:Click()
			P.Layout()
			Check(db[key] == nil and Line("Icon") ~= nil, "switched on again, the line still there to switch it back")
		end
		db[key] = nil
	end

	-- Reset page: every setting of it back as it starts.
	StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, ns.SettingsPageCanvas("Range Vision").content)
	local left = {}
	for key, start in pairs(ns.DEFAULTS) do
		if type(key) == "string" and key:find("^range%u") and key ~= "rangeVisionAlways" and db[key] ~= nil and Ser(db[key]) ~= Ser(start) then left[#left + 1] = key end
	end
	Check(#left == 0, "Reset page: all as it starts", table.concat(left, " "))
	Check(Value("rangeSpellYards") == "", "its ranges too")
	for i = warned + 1, #wow.warnings do Check(false, "a warning", wow.warnings[i]) end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=range vision")
os.remove(out)
print(fails == 0 and ("ALL PASS %s rangepage: %d checks"):format(client, tried) or ("%d of %d FAILED %s"):format(fails, tried, client))
if fails > 0 then os.exit(1) end
