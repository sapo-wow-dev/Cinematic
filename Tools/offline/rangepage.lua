-- Range Vision's page (Visions/RangePage.lua) in the Menu Lab's window, used as a player would: each place's switch, its
-- looks, a spell added and removed, the spell's page, the range slider, When and the attacks, the colors, the sounds,
-- + More's every line; with the page off nothing changes; Reset page takes it all back; the picture's walk ends by itself.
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
	local function Line(label, more)
		for _, card in ipairs(P.cards) do
			if (card.more ~= nil) == (more or false) then
				for _, row in ipairs(card.lines) do if row.label == L[label] and row:IsShown() and card.frame:IsShown() then return row end end
			end
		end
	end
	local function Slide(s, value) s:SetValue(value) s:GetScript("OnValueChanged")(s, value) end
	local function Tile(look) for _, tile in ipairs(R.tiles.buttons) do if tile:IsShown() and tile.look == look then return tile end end end
	local function Chips() local n = 0 for _, chip in ipairs(R.chips.buttons) do if chip:IsShown() then n = n + 1 end end return n end
	local function Has(list, value) for _, each in ipairs(list) do if each.value == value then return each end end end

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

	-- Home: the spell, a card per place, each switch on brings its first look, off keeps it.
	Check(R.View() == "home" and R.spellRow:IsShown(), "opens at home")
	Check((R.spellRow.now:GetText() or ""):find("Auto", 1, true) ~= nil and (R.spellRow.now:GetText() or ""):find("yd", 1, true) ~= nil,
		"the spell: Auto, its name, its yards", R.spellRow.now:GetText())
	for type, cell in pairs(R.cells) do
		if type ~= "You" then
			cell.switch:Click()
			local on = type == "Self" and Value("rangeLookSelfHighlight") or type == "Sound" and Value("rangeSoundIn") ~= 0
				or ns.RANGE_ROW_CHOICE[type] and Value(ns.RANGE_ROW_CHOICE[type]) ~= "none"
			Check(on and not ns.RangePlaceOff(type), type .. ": switched on, it has a look")
			local look = ns.RANGE_ROW_CHOICE[type] and Value(ns.RANGE_ROW_CHOICE[type])
			cell.switch:Click()
			Check(ns.RangePlaceOff(type) and (not look or Value(ns.RANGE_ROW_CHOICE[type]) == look), type .. ": off, its look kept")
			cell.switch:Click()
			Check(not ns.RangePlaceOff(type), type .. ": and on again")
		end
	end

	-- The spell's page: a pick goes back home; its range set, the picture's too, and Auto takes it back.
	R.spellRow:Click()
	Check(R.View() == "spell" and R.head:IsShown(), "the spell row opens its page")
	local rows = {}
	for _, row in ipairs(R.spells.rows) do if row:IsShown() then rows[row.value] = row end end
	Check(rows.talents and rows.melee and rows[133] and rows[116], "Auto, Melee range and your attacks listed")
	rows[116]:Click()
	Check(R.View() == "home" and Value(Y.PageKey()) == 116 and ns.RangeHintChosenSpell("You") == 116, "Frostbolt picked: home, and every place asks it")
	R.Go("spell")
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
			local name, s = own .. " yd", Line("Range").slider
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
		Check(R.View() == type and R.chips:IsShown() and Chips() == 1, type .. ": one spell")
		local looks = {}
		for _, tile in ipairs(R.tiles.buttons) do if tile:IsShown() then looks[#looks + 1] = tile.look end end
		Check(#looks >= 2, type .. ": its looks", #looks)
		for _, look in ipairs(looks) do
			Tile(look):Click()
			Check(Value(ns.RANGE_ROW_CHOICE[type]) == look, type .. " " .. look .. ": picked", Value(ns.RANGE_ROW_CHOICE[type]))
			Check(ns.RangeRowStatus(type) == nil, type .. " " .. look .. ": runs", ns.RangeRowStatus(type))
			local when = Line("When")
			Check(when ~= nil, type .. " " .. look .. ": When")
			for _, each in ipairs(when.button.List()) do
				Check(each.text ~= nil, type .. " " .. look .. ": When " .. tostring(each.value) .. " has words")
				when.button.Pick(each.value)
				Check(Value("rangePlaceWhen" .. type) == each.value, type .. " " .. look .. ": When " .. each.value)
				local both = each.value == "always" or each.value == "any"
				local one, two = Line("Color"), Line("Out of range color")
				Check(not (one and two) and not (both and one) and not (not both and two), type .. " " .. look .. " " .. each.value .. ": one color, or both")
				local press = each.value == "pressout" or each.value == "pressin"
				Check((Line("Attacks") ~= nil) == press and R.presses:IsShown() == press, type .. " " .. look .. " " .. each.value .. ": its attacks only on a press")
				R.stage.At(40, 0.5)
				R.stage.At(10, 0.5)
			end
			local dots = Line("Color") or Line("Out of range color")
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
			-- + More: each line there works (a slider to both ends, a switch, a list).
			if not P.moreOpen then P.moreButton:Click() end
			Check(P.moreCard.frame:IsShown(), type .. " " .. look .. ": + More opens")
			local shown = 0
			local function Use(list, under)
				for _, row in ipairs(list.lines) do
					if row:IsShown() and row.label then
						shown = shown + 1
						local name = type .. " " .. look .. " > More > " .. under .. row.label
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
						if row.button and row.button.List then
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
			Use(P.moreCard, "")
			Check(shown > 0, type .. " " .. look .. ": + More has lines", shown)
			R.stage.At(40, 0.5)
			R.stage.At(10, 0.5)
			P.moreButton:Click()
		end
	end
	Check(not Has((function() R.Go("Camera") Tile("breathe"):Click() return Line("When").button.List() end)(), "always"), "Breathes: no Always")

	-- Where an icon or a distance sits: the Position row, and dragged in the picture. (Their other looks sit on the bar itself.)
	for _, place in ipairs({ "Plate", "Frame" }) do
		local key = "rangeSpot" .. place
		R.Go(place)
		Tile(place == "Plate" and "brackets" or "fade"):Click()
		Check(not Line("Position"), place .. ": no Position for a look on the bar or portrait itself")
		for _, look in ipairs({ "spell", "yards" }) do
			Tile(look):Click()
			Line("When").button.Pick("always")
			local name, position = place .. " " .. look, Line("Position")
			Check(position ~= nil, name .. ": Position")
			Check(position.button.Get() == ns.DEFAULTS[key], name .. ": starts " .. ns.DEFAULTS[key], position.button.Get())
			Check(not Has(position.button.List(), "free"), name .. ": your own spot is only listed once you have one")
			local box = R.stage.boxes[place]
			for _, each in ipairs(position.button.List()) do
				position.button.Pick(each.value)
				R.stage.At(30, 1)
				Check(Value(key) == each.value and box.side == each.value and each.text ~= nil, name .. ": " .. each.value .. ", the picture too", box.side)
				Check(box.grab:IsShown(), name .. " " .. each.value .. ": can be dragged")
			end
			-- (Dragged: picked up, moved, dropped; the spot follows the cursor, a side takes it when near.)
			position.button.Pick("right")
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
			Check(Line("Position").button.Get() == "free" and Has(Line("Position").button.List(), "free") ~= nil, name .. ": Position says so")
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
			db[key], db[key .. "X"], db[key .. "Y"] = nil, nil, nil
			P.Layout()
		end
		R.Go("home")
		R.stage.At(30, 1)
		Check(not R.stage.boxes[place].grab:IsShown(), place .. ": not dragged by accident from home")
	end
	-- Under you's spot, two sliders: the mark goes there, Edit Mode's box and they agree, a dragged spot isn't rounded by the page.
	do
		local RH = ns.RangeHint
		local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.001 end
		local at = {}
		local point = RH.frame.SetPoint
		RH.frame.SetPoint = function(self, a, to, b, x, y, ...) at.x, at.y = x, y return point(self, a, to, b, x, y, ...) end
		R.Go("Plate")
		if not P.moreOpen then P.moreButton:Click() end
		Check(Line("Show for at least", true) and Line("Left / right", true) == nil and Line("Up / down", true) == nil, "the nameplate's + More: no spot sliders")
		R.Go("You")
		R.PickLook("spell")
		P.Layout()
		if not P.moreOpen then P.moreButton:Click() end
		kit.Refresh()
		local across, up = Line("Left / right", true), Line("Up / down", true)
		Check(across and up, "Under you's + More: Left / right and Up / down")
		if across and up then
			local W, H = UIParent:GetWidth(), UIParent:GetHeight()
			local mine, first = R.stage.youBox, R.stage.youMark
			Check(mine:GetScale() == first:GetParent():GetScale(), "the picture: Under you's icons all at one scale", mine:GetScale())
			Check(across.slider:GetValue() == 50 and up.slider:GetValue() == 40, "they start at 50 and 40", across.slider:GetValue())
			Slide(across.slider, 30)
			Check(Near(db.rangeHintX, 0.3) and Near(db.rangeHintY, 0.4), "Left / right 30: across only", tostring(db.rangeHintX) .. " " .. tostring(db.rangeHintY))
			Slide(up.slider, 70)
			Check(Near(db.rangeHintX, 0.3) and Near(db.rangeHintY, 0.7), "Up / down 70: up only", tostring(db.rangeHintX) .. " " .. tostring(db.rangeHintY))
			Check(at.x and math.abs(at.x - 0.3 * W) < 1 and math.abs(at.y - 0.7 * H) < 1, "the mark is there", tostring(at.x) .. " " .. tostring(at.y))
			RH.EditEnter()
			local mover = RH.Mover()
			mover.GetCenter = function() return 0.253 * W, 0.618 * H end
			mover:GetScript("OnDragStop")(mover)
			mover.GetCenter = nil
			RH.EditExit()
			Check(math.abs(across.slider:GetValue() - 25) <= 0.5 and math.abs(up.slider:GetValue() - 62) <= 0.5, "dragged in Edit Mode: the sliders follow",
				across.slider:GetValue())
			kit.Refresh()
			Check(Near(db.rangeHintX, 0.253) and Near(db.rangeHintY, 0.618), "the page shown: the dragged spot kept as it was", db.rangeHintX)
			Slide(across.slider, 50)
			Slide(up.slider, 40)
			Check(db.rangeHintX == ns.DEFAULTS.rangeHintX and db.rangeHintY == ns.DEFAULTS.rangeHintY, "back at 50 and 40: the first spot itself")
			-- (A window over several screens, the game on the middle one: a step from the first spot moves it a step.)
			local rect = ns.ScreenRect
			ns.ScreenRect = function() return W / 4, 0, W / 2, H end
			ns.RangeHintRefresh()
			Check(math.abs(at.x - W / 2) < 1, "several screens: the first spot on the game's", at.x)
			Slide(across.slider, 51)
			Check(math.abs(at.x - (W / 4 + 0.51 * W / 2)) < 1 and math.abs(at.y - 0.4 * H) < 1, "several screens: one step, no jump", at.x)
			kit.Refresh()
			Check(math.abs(across.slider:GetValue() - 51) < 0.1, "several screens: the slider says the same", across.slider:GetValue())
			ns.ScreenRect = rect
			db.rangeHintX, db.rangeHintY = 0.3, 0.7 -- (left moved, for Reset page)
			kit.Refresh()
		end
		RH.frame.SetPoint = nil
		P.moreButton:Click()
	end
	-- (Left set, to see Reset page take it back.)
	db.rangeSpotFrame, db.rangeSpotFrameX, db.rangeSpotFrameY = "free", 44, 12

	-- Which attacks: the groups, then ones of your own.
	R.Go("Plate")
	Tile("brackets"):Click()
	Line("When").button.Pick("pressout")
	Line("Attacks").button.Pick("ranged")
	Check(ns.RangePressCounts("Plate", 116) and not ns.RangePressCounts("Plate", 1822), "Ranged attacks: Frostbolt counts, Claw doesn't")
	local claw
	for _, b in ipairs(R.presses.buttons) do if b:IsShown() and b.name == "Claw" then claw = b end end
	claw:Click()
	Check(ns.RangePressCounts("Plate", 1822), "Claw's icon: it counts too")
	Check(Line("Attacks").button.Get() == "own", "your own pick, said so", Line("Attacks").button.Get())
	Line("When").button.Pick("out")

	-- Another spell on the plate: its icon, on a spell no row has; its look held by another is dimmed and does nothing.
	Check(R.plus:IsShown(), "+ to add one")
	R.plus:Click()
	Check(db.rangeCopyPlate2 == true and Value("rangeLookPlate2") == "spell" and Value("rangePlaceWhenPlate2") == "always", "+: Nameplate's second row, a spell icon, Always")
	Check(ns.RangeHintChosenSpell("Plate2") ~= ns.RangeHintChosenSpell("Plate"), "on another spell")
	Check(Chips() == 2, "two chips", Chips())
	Check(Tile("brackets").other == "Plate" and (Tile("brackets").tip or "") ~= "", "Brackets is Nameplate's first: dimmed, its tip says whose")
	Tile("brackets"):Click()
	Check(Value("rangeLookPlate2") == "spell", "clicked: nothing changes")
	R.chips.buttons[2].x:Click()
	Check(db.rangeCopyPlate2 == nil and Chips() == 1, "x: gone")
	for _ = 1, 8 do if R.plus:IsShown() then R.plus:Click() end end
	Check(Chips() == 6 and not R.plus:IsShown() or #ns.RangeRowList() == ns.RANGE_MAX_ROWS and not R.plus:IsShown(), "six at most, twelve rows in all", Chips())
	while Chips() > 1 do R.chips.buttons[Chips()].x:Click() end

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
	R.Go("spell")
	for _, row in ipairs(R.spells.rows) do if row:IsShown() then row:Click() end end
	R.Go("home")
	for _, cell in pairs(R.cells) do cell.switch:Click() end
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
