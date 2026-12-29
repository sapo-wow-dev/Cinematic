-- Cinematic: Range Vision's settings page (Tools/range-vision-menu-plan.md, the mock Tools/range-vision-menu-mock.html). A
-- picture that stays put (Visions/RangeStage.lua) over one of three views: home (the spell, then the places as a card), a
-- place (its rows as spell icons, its looks as tiles, what the picked row needs, + More), the spell (its range, your
-- attacks). The lines, cards and + More: UI/CardKit.lua's. One set of controls serves every row: each reads and writes the
-- picked one's settings.
-- Cost: made the first time the page opens; a look's fine settings the first time its + More does. A change lays the lines
-- out again and lets the picture settle; nothing per frame here.
local _, ns = ...
ns.Module("visions", function()
if not (ns.RangeLooks and ns.RangeYards and ns.MakeRangeStage and ns.CardPage) then return end
local Y = ns.RangeYards
local HEIGHT, HEAD = 140, 38 -- (the picture, and a view's name under it)
local AT, INNER = 200, 552 -- (where a line's control starts, a card's inside: UI/CardKit.lua's)

local TILES = {
	You = { "spell", "yards", "trail:chevrons", "trail:dots", "reticle", "ripple", "march", "halo", "cone" },
	Self = { "Circle", "Outline", "Icon" },
	Plate = { "spell", "yards", "brackets", "arrows", "beacon", "claws" },
	Frame = { "spell", "yards", "fade", "portraitring" },
	Edge = { "vignette", "letterbox" },
	Camera = { "breathe", "lean" },
	Click = { "ring", "tracer", "bolt", "lightning", "beam" },
}
local FIRST = { You = "trail:chevrons", Plate = "brackets", Frame = "portraitring", Edge = "vignette", Camera = "breathe",
	Click = "tracer", Self = "Circle", Sound = "sound" }
local STYLE_ID = { ["trail:dots"] = "Trail", ["trail:chevrons"] = "Trail", reticle = "Reticle", ripple = "RippleYou",
	march = "March", halo = "Halo", cone = "Cone", brackets = "Brackets", arrows = "Arrows", beacon = "Beacon", claws = "Claws",
	fade = "FrameFade", portraitring = "FrameRing", vignette = "Vignette", letterbox = "Letterbox", breathe = "Breathe",
	lean = "Lean", ring = "ClickRing", tracer = "Click", bolt = "Click", lightning = "Click", beam = "Click" }
-- (Shown the whole time these say nothing: gray, eased back or turned for good. The slash plays once.)
local NO_ALWAYS = { fade = true, breathe = true, lean = true, claws = true }
local MARKS = ns.RANGE_MARK_LOOKS
local SELF = "rangeLookSelfHighlight"
local CHOICE = ns.RANGE_ROW_CHOICE
local SOUND_FIRST = 206593 -- ("Soft chime in", Visions/CombatSounds.lua)
local COLORS = { { "Gold", 1, 0.82, 0 }, { "White", 0.94, 0.94, 0.94 }, { "Red", 1, 0.27, 0.2 }, { "Blue", 0.36, 0.72, 1 },
	{ "Mage", 0.25, 0.78, 0.92 }, { "Black", 0, 0, 0 } }

local function DB() return ns.GetDB() end
local function Saved(key)
	local value = DB()[key]
	if value == nil then value = ns.DEFAULTS[key] end
	return value
end
local function TypeOf(slot) return ns.RANGE_BASE_OF_SLOT[slot] or slot end
-- A row's look: its choice, or "self" and "sound".
local function Look(slot)
	local type = TypeOf(slot)
	if type == "Self" then return "self" elseif type == "Sound" then return "sound" end
	return tostring(Saved(CHOICE[slot]))
end
-- (Looks only one row can have: any trail, any of the click's lines, count as one.)
local function Kind(type, look)
	if look:sub(1, 6) == "trail:" then return "trail" end
	-- (A line brings the ring along while its own Ring is on: the one ring.)
	if type == "Click" and look ~= "none" and (look ~= "ring" or Saved("rangeLookClickRing")) then return "line" end
	return look
end
local function StyleOf(slot)
	if TypeOf(slot) == "Self" then return "SelfHighlight" end
	return STYLE_ID[Look(slot)]
end
local function ArtKey(id)
	local key = id and "rangeLook" .. id .. "Art"
	return key and ns.DEFAULTS[key] ~= nil and key or nil
end
-- A place's rows on the page (none: its first).
local function Rows(type)
	local list = {}
	for _, slot in ipairs(ns.RANGE_SLOTS_OF[type]) do
		if type ~= "Self" and ns.RangeRowListed(slot) then list[#list + 1] = slot end
	end
	if #list == 0 then list[1] = type end
	return list
end
local function Used(type)
	if type == "Self" then return Saved(SELF) and true or false end
	for _, slot in ipairs(ns.RANGE_SLOTS_OF[type]) do
		if type == "Sound" then
			if ns.RangeSoundOn(slot, true) then return true end
		elseif ns.RangeSlotAdded(slot) and Look(slot) ~= "none" then
			return true
		end
	end
	return false
end
local function PlaceIsOn(type) return Used(type) and not ns.RangePlaceOff(type) end
local function SetPlace(type, on)
	local db = DB()
	db[ns.RANGE_OFF_KEY[type]] = not on
	if not on or Used(type) then return end
	if type == "Self" then db[SELF] = true
	elseif type == "Sound" then db[ns.RANGE_SOUND_KEYS.into.Sound] = SOUND_FIRST
	else db[CHOICE[type]] = FIRST[type] end
end

-- The settings a row's color is in: { own, r, g, b, inOwn, inR, inG, inB, tint, starts }, nil: its look has none.
local colorKeys = {}
local function ColorKeys(slot)
	local type, look = TypeOf(slot), Look(slot)
	if look == "yards" then return ns.RANGE_MARK_KEYS[type] end
	local id = STYLE_ID[look]
	local def = id and ns.RANGE_LOOK_STYLE[id]
	if not def or def[1] == false then return nil end
	local art = id == "Brackets" and Saved("rangeLookBracketsArt")
	if art == "ornate" or art == "gold" then return nil end -- (drawn in its own colors)
	local keys = colorKeys[id]
	if not keys then
		local p = "rangeLook" .. id
		local function Has(name) return ns.DEFAULTS[p .. name] ~= nil and p .. name or nil end
		keys = { own = p .. "Own", r = p .. "R", g = p .. "G", b = p .. "B", inOwn = Has("InOwn"), inR = Has("InR"), inG = Has("InG"),
			inB = Has("InB"), tint = Has("Tint"), starts = def[1] ~= nil }
		colorKeys[id] = keys
	end
	return keys
end
-- Out of range's color (inside: in range's): r, g, b, or "art" (the art's own colors).
local function ColorOf(slot, keys, inside)
	if inside then
		if keys.inR and (not keys.inOwn or Saved(keys.inOwn)) then return Saved(keys.inR), Saved(keys.inG), Saved(keys.inB) end
	else
		if keys.tint and not Saved(keys.tint) then return "art" end
		if Saved(keys.own) then return Saved(keys.r), Saved(keys.g), Saved(keys.b) end
	end
	return ns.RangeHintMarkColor(ns.RangeHintChosenSpell(slot), inside and true or false)
end
local function Same(r, g, b, r2, g2, b2)
	return type(r) == "number" and type(r2) == "number" and math.abs(r - r2) + math.abs(g - g2) + math.abs(b - b2) < 0.02
end
local function SetColor(slot, keys, inside, r, g, b)
	local db = DB()
	-- (The page's own color picked: it follows the page's again.)
	local pr, pg, pb = ns.RangeHintMarkColor(ns.RangeHintChosenSpell(slot), inside and true or false)
	local page = Same(r, g, b, pr, pg, pb)
	if inside then
		if keys.inOwn then db[keys.inOwn] = not page end
		if not (page and keys.inOwn) then db[keys.inR], db[keys.inG], db[keys.inB] = r, g, b end
		return
	end
	if keys.tint then db[keys.tint] = r ~= "art" end
	if r == "art" then return end
	page = page and not keys.starts
	db[keys.own] = not page
	if not page then db[keys.r], db[keys.g], db[keys.b] = r, g, b end
end

-- A row's look on a small picture (Visions/RangeLooks.lua's scenes), in its color.
local function DrawScene(scene, slot, look)
	local r, g, b
	local type = TypeOf(slot)
	if type == "Self" then return scene:Draw(look:lower()) end
	if look == "spell" then return scene:Draw("spell", ns.RangeSpellTexture(ns.RangeHintChosenSpell(slot))) end
	if look == Look(slot) then
		local keys = ColorKeys(slot)
		if keys then r, g, b = ColorOf(slot, keys) end
	else
		local id = STYLE_ID[look]
		local def = id and ns.RANGE_LOOK_STYLE[id]
		local tint = id and ns.DEFAULTS["rangeLook" .. id .. "Tint"]
		if tint == nil and not (def and def[1]) then r, g, b = ns.RangeHintMarkColor(ns.RangeHintChosenSpell(slot), false) end
		if def and def[1] then r, g, b = def[1][1], def[1][2], def[1][3] end
	end
	if r == "art" then r, g, b = nil, nil, nil end
	local art = ArtKey(STYLE_ID[look])
	return scene:Draw(look, art and Saved(art) or nil, r, g, b)
end

function ns.CreateRangePage(kit)
	local L, C = ns.L, ns.CardColors()
	local NAME = { You = L["Under you"], Self = L["Self highlight"], Plate = L["Nameplate"], Frame = L["Target frame"],
		Edge = L["Screen edge"], Camera = L["Camera"], Click = L["Click"], Sound = L["Sound"] }
	local LOOKS = { spell = L["Spell icon"], yards = L["Distance"], ["trail:chevrons"] = L["Chevrons"], ["trail:dots"] = L["Dots"],
		reticle = L["Reticle"], ripple = L["Ripple"], march = L["March"], halo = L["Halo"], cone = L["Cone"], brackets = L["Brackets"],
		arrows = L["Arrows"], beacon = L["Beacon"], claws = L["Claws"], fade = L["Faded portrait"], portraitring = L["Portrait ring"],
		vignette = L["Vignette"], letterbox = L["Letterbox"], breathe = L["Breathes"], lean = L["Leans"], ring = L["Ring"],
		tracer = L["Tracer"], bolt = L["Bolt"], lightning = L["Lightning"], beam = L["Beam"], Circle = L["Circle"],
		Outline = L["Outline"], Icon = L["Icon"] }
	local WHEN = { always = L["Always"], out = L["Out of range"], ["in"] = L["In range"], arrive = L["Coming into range"],
		leave = L["Going out of range"], pressout = L["An attack is too far"], pressin = L["An attack goes off"], any = L["Every click"] }

	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Range Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = spot, title
	local function Woken()
		if ns.RangeHintRefresh then ns.RangeHintRefresh() end
		if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
	end
	kit.PageSwitch(content, "handleRangeHint", L["Enable Page"], L["Turns Range Vision on or off."], title, Woken)

	ns.LazyPageBody(canvas, "Range hint", function()
		local view, slot = "home", "You" -- ("home", "spell" or a place; the row picked in it)
		local stage
		local P = ns.CardPage(kit, canvas, content, { key = "handleRangeHint", changed = function()
			Woken()
			if stage then stage.Changed(view ~= "home" and view ~= "spell" and slot or nil) end
		end })
		kit.OnReset(content, function()
			Woken()
			if stage then stage.Changed() end
		end)
		local function Home() return view == "home" end
		local function InSpell() return view == "spell" end
		local function InPlace() return view ~= "home" and view ~= "spell" end
		local function Touched()
			P.Touched()
			kit.Refresh()
		end
		local places = {}
		for _, type in ipairs({ "You", "Plate", "Frame", "Edge", "Camera", "Click", "Self", "Sound" }) do
			if type ~= "Self" or GetCVar("findYourselfAnywhere") ~= nil then places[#places + 1] = type end
		end

		-- Small pieces ---------------------------------------------------------------------------------------------------
		local function Words(parent, font, point, x, y)
			local text = parent:CreateFontString(nil, "OVERLAY", font)
			text:SetPoint(point, parent, point, x or 0, y or 0)
			text:SetWordWrap(false)
			text.searchSkip = true
			return text
		end
		local function Spell(parent, size)
			local icon = parent:CreateTexture(nil, "ARTWORK")
			icon:SetSize(size, size)
			icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			return icon
		end
		local function Lit(frame)
			local over = frame:CreateTexture(nil, "HIGHLIGHT")
			over:SetPoint("TOPLEFT", 2, -2)
			over:SetPoint("BOTTOMRIGHT", -2, 2)
			over:SetColorTexture(1, 1, 1, 0.05)
			return over
		end
		-- (A switch that isn't a line's: a place's.)
		local function Switch(parent, get, set, name, w, h)
			local sw = CreateFrame("Button", nil, parent)
			ns.MakeSwitchLook(sw, w or 36, h or 18)
			sw.searchLabel = name
			function sw:Refresh() ns.PaintSwitchLook(self, get()) end
			sw:SetScript("OnClick", function()
				if not P.On() then return end
				set(not get())
				Touched()
			end)
			kit.AddControl(sw)
			return sw
		end
		-- A line's dropdown, as Line's button = . list: function giving { { value, text, tip }... }.
		local function Drop(get, set, list, tip)
			return function(row)
				local drop = kit.Dropdown(content, { get = get, set = set }, list, 230, function() P.Touched() end)
				if not drop then
					drop = CreateFrame("Frame", nil, row)
					drop.Wanted = function() return false end
					return drop
				end
				drop:SetParent(row)
				drop:ClearAllPoints()
				drop:SetPoint("LEFT", row, "LEFT", AT, 0)
				drop:SetFrameLevel(row:GetFrameLevel() + 2)
				if tip then kit.Tooltip(drop, tip) end
				drop.Wanted = function() return true end
				drop.Get, drop.Pick, drop.List = get, function(value) set(value) Touched() end, list -- (the tests')
				return drop
			end
		end
		local function TextButton(parent, width, onClick)
			local button = CreateFrame("Button", nil, parent)
			button:SetSize(width, 22)
			button:SetFrameLevel(parent:GetFrameLevel() + 3)
			ns.CardBox(button, C.HOVER, C.HOVER_EDGE, 6)
			button.words = Words(button, "GameFontHighlightSmall", "CENTER")
			Lit(button)
			button:SetScript("OnClick", onClick)
			return button
		end

		-- (The icon or the distance picked, by the bar or the portrait: it has a spot of its own.)
		local function HasSpot() return (view == "Plate" or view == "Frame") and (Look(slot) == "spell" or Look(slot) == "yards") end

		-- The picture ----------------------------------------------------------------------------------------------------
		local eyeWalks = false
		local picture = P.Picture({ height = HEIGHT, key = "rangePage", name = L["Range Vision"],
			tip = L["An enemy walks in to you and back out."], seconds = function() return (stage and stage.seconds or 13) + 0.5 end,
			made = function(pic)
				stage = ns.MakeRangeStage(pic, {
					also = function() return InSpell() and ns.RangeHintChosenSpell("page") or nil end,
					drag = function(spell, yards)
						Y.Set(spell, yards ~= ns.RangeSpellReach(spell) and yards or nil)
						Touched()
					end,
					place = function() return HasSpot() and view or nil end,
					spot = function(place, side, x, y)
						if not P.On() then return end
						local keys, db = ns.RANGE_MARK_KEYS[place], DB()
						db[keys.spot], db[keys.spotX], db[keys.spotY] = side, x, y
						Touched()
					end })
			end,
			draw = function(_, t)
				if t then
					if not eyeWalks then
						eyeWalks = true
						stage.Walk()
					elseif not stage.Walking() then
						return true
					end
				elseif eyeWalks then
					eyeWalks = false
					stage.Walk(true)
				else
					stage.Changed()
				end
			end })
		picture:HookScript("OnShow", function() if not eyeWalks then stage.Walk() end end) -- (once as the page opens)

		-- A view's name, under the picture: back, the place, its switch.
		local head = CreateFrame("Frame", nil, canvas)
		head:SetSize(ns.CARD_WIDTH, HEAD - 6)
		head:SetPoint("TOPLEFT", canvas, "TOPLEFT", 16, -(10 + HEIGHT + 6))
		local back = CreateFrame("Button", nil, head)
		back:SetSize(30, 26)
		back:SetPoint("LEFT", 0, 0)
		ns.CardBox(back, C.RAISED, C.EDGE, 7)
		Lit(back)
		Words(back, "GameFontNormal", "CENTER"):SetText("<")
		kit.Tooltip(back, L["Back"])
		local headName = Words(head, "GameFontNormalLarge", "LEFT", 42)
		local headSwitch = Switch(head, function() return InPlace() and PlaceIsOn(view) end, function(on) SetPlace(view, on) end, nil)
		headSwitch:SetPoint("RIGHT", head, "RIGHT", -14, 0)
		head:Hide()

		local EnsureMore -- (below: a place's Show in, a look's fine settings)
		local function Pick(which)
			slot = which
			if P.moreOpen then EnsureMore() end
			P.Layout()
			if stage then stage.Changed(slot) end
			kit.Refresh()
		end
		local function Go(where, which, more)
			view = where
			P.moreOpen = more and true or false
			canvas.PinTop(picture, HEIGHT + (Home() and 0 or HEAD), 16)
			head:SetShown(not Home())
			headName:SetText(InSpell() and L["Spell"] or NAME[where] or "")
			headSwitch:SetShown(InPlace())
			canvas.scroll:SetVerticalScroll(0)
			if InPlace() then return Pick(which or Rows(where)[1]) end
			P.Layout()
			if stage then stage.Changed() end
			kit.Refresh()
		end
		back:SetScript("OnClick", function() Go("home") end)

		-- Home -----------------------------------------------------------------------------------------------------------
		local spellRow = P.Card({ when = Home }):Part(CreateFrame("Button", nil, content))
		do
			local row = spellRow
			row:SetParent(row.list.host)
			row:SetHeight(36)
			local name = kit.Label(row, "GameFontHighlight", L["Spell"])
			name:SetPoint("LEFT", 12, 0)
			row.chev = Words(row, "GameFontNormal", "RIGHT", -14)
			row.chev:SetText(">")
			row.now = Words(row, "GameFontHighlightSmall", "RIGHT", -36)
			row.icon = Spell(row, 20)
			row.icon:SetPoint("RIGHT", row.now, "LEFT", -8, 0)
			Lit(row)
			row:SetScript("OnClick", function() Go("spell") end)
			function row.fit()
				local spell = ns.RangeHintChosenSpell("page")
				local named = spell and ns.RangeSpellName(spell) or L["None"]
				if Saved(Y.PageKey()) == "talents" then named = L["Auto: %s"]:format(named) end
				row.now:SetText(spell and ("%s  |cff909096%s|r"):format(named, L["%d yd"]:format(ns.RangeStageYards(spell))) or named)
				row.icon:SetTexture(ns.RangeSpellTexture(spell))
				return 36
			end
		end
		local caption = P.Card({ when = Home, bare = true, gap = 8 }):Part(CreateFrame("Frame", nil, content))
		caption:SetParent(caption.list.host)
		caption:SetHeight(18)
		kit.Label(caption, "GameFontNormal", L["Where it shows"]):SetPoint("LEFT", 2, 0)
		local grid = P.Card({ when = Home }):Part(CreateFrame("Frame", nil, content))
		grid:SetParent(grid.list.host)
		local cells = {}
		local CELL_H = 42
		for i, type in ipairs(places) do
			local cell = CreateFrame("Button", nil, grid)
			cell:SetSize(INNER / 2 - 2, CELL_H)
			cell:SetPoint("TOPLEFT", grid, "TOPLEFT", ((i - 1) % 2) * (INNER / 2 + 2), -math.floor((i - 1) / 2) * CELL_H)
			Lit(cell)
			if i > 2 then
				local line = cell:CreateTexture(nil, "ARTWORK")
				line:SetColorTexture(1, 1, 1, 0.07)
				line:SetHeight(1)
				line:SetPoint("TOPLEFT", 10, 0)
				line:SetPoint("TOPRIGHT", -10, 0)
			end
			cell.scene = ns.MakeRangeLookScene(cell)
			cell.scene:SetScale(0.72)
			cell.scene:SetPoint("LEFT", cell, "LEFT", 8 / 0.72, 0)
			local name = kit.Label(cell, "GameFontHighlight", NAME[type])
			name:SetPoint("LEFT", 64, 0)
			name:SetWordWrap(false)
			name:SetJustifyH("LEFT")
			name:SetWidth(INNER / 2 - 64 - 70)
			cell.name = name
			cell.chev = Words(cell, "GameFontNormal", "RIGHT", -12)
			cell.chev:SetText(">")
			cell.switch = Switch(cell, function() return PlaceIsOn(type) end, function(on) SetPlace(type, on) end, NAME[type], 32, 16)
			cell.switch:SetPoint("RIGHT", cell, "RIGHT", -28, 0)
			cell.switch:SetFrameLevel(cell:GetFrameLevel() + 2)
			cell:SetScript("OnClick", function() Go(type) end)
			cells[type] = cell
		end
		grid:SetHeight(math.ceil(#places / 2) * CELL_H)
		function grid.fit()
			for type, cell in pairs(cells) do
				local on, first = PlaceIsOn(type), Rows(type)[1]
				local look = Look(first)
				if type == "Self" then
					look = FIRST.Self
					for _, part in ipairs(TILES.Self) do if Saved(SELF .. part) then look = part break end end
				elseif look == "none" then
					look = FIRST[type]
				end
				DrawScene(cell.scene, first, look)
				cell.scene:SetAlpha(on and 1 or 0.45)
				cell.name:SetTextColor(on and 1 or 0.62, on and 1 or 0.62, on and 1 or 0.64)
			end
			return math.ceil(#places / 2) * CELL_H
		end

		-- A place: its rows as chips -------------------------------------------------------------------------------------
		local function HasChips() return InPlace() and view ~= "Self" and (view ~= "Sound" or #Rows("Sound") > 1) end
		local chips = P.Card({ when = HasChips, bare = true }):Part(CreateFrame("Frame", nil, content))
		chips:SetParent(chips.list.host)
		chips.buttons = {}
		-- The first look a new row can have: the icon where there is one, else one no row has.
		local function FreeLook(type)
			if type ~= "Click" and TILES[type] and TILES[type][1] == "spell" then return "spell" end
			local held = {}
			for _, each in ipairs(Rows(type)) do held[Kind(type, Look(each))] = true end
			for _, look in ipairs(TILES[type] or {}) do if not held[Kind(type, look)] then return look end end
		end
		local function CanAdd()
			if view == "Self" or view == "Sound" or not FreeLook(view) or Look(slot) == "none" then return false end
			return #Rows(view) < math.min(6, #ns.RANGE_SLOTS_OF[view]) and #ns.RangeRowList() < ns.RANGE_MAX_ROWS
		end
		local function Add()
			if not P.On() then return end
			local type, look = view, FreeLook(view)
			local taken, spell = {}, nil
			for _, each in ipairs(Rows(type)) do taken[ns.RangeHintChosenSpell(each) or 0] = true end
			for _, each in ipairs(ns.RangeHintChoices("page")) do
				if not spell and _G.type(each.value) == "number" and not taken[each.value] then spell = each.value end
			end
			local new = ns.RangeRowAdd(type)
			if not new then return end
			local db = DB()
			db[CHOICE[new]] = look
			db[ns.RangeHintSpellKey(new)] = spell or "page"
			db["rangePlaceWhen" .. new] = type == "Click" and "any" or look == "spell" and "always" or "out"
			db[ns.RANGE_OFF_KEY[type]] = false
			slot = new
			P.Touched()
			Pick(new)
		end
		local function Remove(which)
			if not P.On() then return end
			ns.RangeRowRemove(which)
			slot = Rows(view)[1]
			P.Touched()
			Pick(slot)
		end
		local plus = CreateFrame("Button", nil, chips)
		plus:SetSize(34, 34)
		ns.CardBox(plus, C.GROUND, C.EDGE, 7)
		Words(plus, "GameFontNormalLarge", "CENTER"):SetText("+")
		Lit(plus)
		plus:SetScript("OnClick", Add)
		kit.Tooltip(plus, L["Add another spell here."])
		function chips.fit()
			local x, list = 0, Rows(view)
			for i, each in ipairs(list) do
				local chip = chips.buttons[i]
				if not chip then
					chip = CreateFrame("Button", nil, chips)
					chip:SetHeight(34)
					chip.icon = Spell(chip, 24)
					chip.icon:SetPoint("LEFT", 5, 0)
					chip.words = Words(chip, "GameFontHighlightSmall", "LEFT", 36)
					Lit(chip)
					chip.x = CreateFrame("Button", nil, chip)
					chip.x:SetSize(20, 24)
					chip.x:SetPoint("RIGHT", -3, 0)
					local cross = Words(chip.x, "GameFontNormal", "CENTER")
					cross:SetText("x")
					cross:SetTextColor(0.7, 0.7, 0.72)
					chip.x:SetScript("OnClick", function() Remove(chip.slot) end)
					kit.Tooltip(chip.x, L["Remove"])
					chip:SetScript("OnClick", function() Pick(chip.slot) end)
					chip:SetScript("OnEnter", function()
						GameTooltip:SetOwner(chip, "ANCHOR_TOP")
						GameTooltip:SetText(chip.tip, 1, 0.82, 0)
						GameTooltip:Show()
					end)
					chip:SetScript("OnLeave", function() GameTooltip:Hide() end)
					chips.buttons[i] = chip
				end
				chip.slot = each
				local spell, picked = ns.RangeHintChosenSpell(each), each == slot
				local name = spell and ns.RangeSpellName(spell) or L["None"]
				local look = LOOKS[Look(each)]
				chip.tip = look and ("%s, %s"):format(name, look) or name
				chip.icon:SetTexture(ns.RangeSpellTexture(spell))
				chip.icon:SetAlpha(picked and 1 or 0.7)
				chip.words:SetText(picked and name or "")
				chip.x:SetShown(picked and #list > 1)
				chip:SetWidth(picked and 36 + math.min(180, math.ceil(chip.words:GetStringWidth())) + (#list > 1 and 28 or 12) or 34)
				ns.CardBox(chip, picked and C.PICK or C.RAISED, picked and C.PICK_EDGE or C.EDGE, 7)
				chip:ClearAllPoints()
				chip:SetPoint("TOPLEFT", x, 0)
				chip:Show()
				x = x + chip:GetWidth() + 6
			end
			for i = #list + 1, #chips.buttons do chips.buttons[i]:Hide() end
			plus:SetShown(CanAdd())
			plus:ClearAllPoints()
			plus:SetPoint("TOPLEFT", x, 0)
			return 36
		end

		-- Its looks as tiles ---------------------------------------------------------------------------------------------
		local tiles = P.Card({ when = function() return InPlace() and view ~= "Sound" end, bare = true }):Part(CreateFrame("Frame", nil, content))
		tiles:SetParent(tiles.list.host)
		tiles.buttons = {}
		-- (Why a look can't show for you now, or nil.)
		local function Cant(type, look)
			if look == "lean" and ns.ShoulderTurnsToTarget and ns.ShoulderTurnsToTarget() then
				return L["Camera leans does nothing while Shoulder Cam's Turn to enemy is on: that one turns the camera."]
			elseif type == "Frame" then
				local parent = _G.TargetFrame and _G.TargetFrame:GetParent()
				if ns.IsLeftAlone("TargetFrame") or not parent or (parent ~= UIParent and not parent:IsShown()) then
					return L["Target frame's looks can't show: another addon replaced the game's target frame."]
				end
			end
		end
		local function PickLook(look)
			if not P.On() then return end
			local db = DB()
			db[ns.RANGE_OFF_KEY[view]] = false
			if view == "Self" then
				local others = false
				for _, part in ipairs(TILES.Self) do others = others or (part ~= look and Saved(SELF .. part) and true or false) end
				-- (The last one stays: the place's switch turns it off.)
				db[SELF .. look] = not (Saved(SELF) and Saved(SELF .. look)) or not others
				db[SELF] = true
			else
				db[CHOICE[slot]] = look
				local whenKey = "rangePlaceWhen" .. slot
				if look == "claws" then db[whenKey] = "pressin"
				elseif NO_ALWAYS[look] and Saved(whenKey) == "always" then db[whenKey] = "out" end
			end
			P.Touched()
			Pick(slot)
		end
		local TILE_H, TILE_GAP = 74, 6
		function tiles.fit()
			local list = TILES[view]
			local cols = #list == 5 and 5 or (#list == 6 or #list == 9) and 3 or 4
			local width = (INNER - (cols - 1) * TILE_GAP) / cols
			local n, now = 0, Look(slot)
			for _, look in ipairs(list) do
				if look ~= "yards" or Y.Can() then
					n = n + 1
					local tile = tiles.buttons[n]
					if not tile then
						tile = CreateFrame("Button", nil, tiles)
						tile.scene = ns.MakeRangeLookScene(tile)
						tile.scene:SetScale(1.15)
						tile.scene:SetPoint("TOP", tile, "TOP", 0, -7 / 1.15)
						tile.words = Words(tile, "GameFontHighlightSmall", "BOTTOM", 0, 7)
						tile.held = Spell(tile, 16)
						tile.held:SetPoint("TOPRIGHT", -6, -6)
						Lit(tile)
						tile:SetScript("OnClick", function() if not tile.other then PickLook(tile.look) end end)
						tile:SetScript("OnEnter", function()
							if not tile.tip then return end
							GameTooltip:SetOwner(tile, "ANCHOR_TOP")
							GameTooltip:SetText(LOOKS[tile.look], 1, 0.82, 0)
							GameTooltip:AddLine(tile.tip, 1, 1, 1, true)
							GameTooltip:Show()
						end)
						tile:SetScript("OnLeave", function() GameTooltip:Hide() end)
						tiles.buttons[n] = tile
					end
					tile.look, tile.other = look, nil
					if view ~= "Self" and not MARKS[look] then
						for _, each in ipairs(Rows(view)) do
							if each ~= slot and Kind(view, Look(each)) == Kind(view, look) then tile.other = each break end
						end
					end
					local picked = look == now
					if view == "Self" then picked = Saved(SELF) and Saved(SELF .. look) and true or false end
					local cant = Cant(view, look)
					tile.tip = tile.other and L["%s has it already."]:format(ns.RangeSpellName(ns.RangeHintChosenSpell(tile.other)) or "?") or cant
					tile:SetSize(width, TILE_H)
					tile:ClearAllPoints()
					tile:SetPoint("TOPLEFT", ((n - 1) % cols) * (width + TILE_GAP), -math.floor((n - 1) / cols) * (TILE_H + TILE_GAP))
					ns.CardBox(tile, picked and C.PICK or C.RAISED, picked and C.PICK_EDGE or C.EDGE, 8)
					tile.words:SetText(LOOKS[look])
					tile.words:SetWidth(width - 8)
					tile.words:SetTextColor(picked and 1 or 0.78, picked and 0.82 or 0.78, picked and 0 or 0.78)
					local drew = DrawScene(tile.scene, slot, look)
					tile.scene:SetShown(drew ~= false)
					tile.scene:SetAlpha((tile.other or cant) and 0.35 or 1)
					tile.held:SetShown(tile.other ~= nil)
					if tile.other then tile.held:SetTexture(ns.RangeSpellTexture(ns.RangeHintChosenSpell(tile.other))) end
					tile:Show()
				end
			end
			for i = n + 1, #tiles.buttons do tiles.buttons[i]:Hide() end
			return math.ceil(n / cols) * (TILE_H + TILE_GAP) + 2
		end

		-- What the picked row needs --------------------------------------------------------------------------------------
		local function Picked() return InPlace() and (view == "Self" or view == "Sound" or Look(slot) ~= "none") end
		local function Placed() return Picked() and view ~= "Sound" end
		local card = P.Card({ when = Picked })
		local function WhenKey() return "rangePlaceWhen" .. slot end
		local function Both()
			local when = Saved(WhenKey())
			return when == "always" or when == "any"
		end
		local spellLine = card:Line(L["Spell"], { at = true, button = Drop(
			function() return Saved(ns.RangeHintSpellKey(slot)) end,
			function(value) DB()[ns.RangeHintSpellKey(slot)] = value end,
			function()
				local list = ns.RangeHintChoices(slot)
				for _, each in ipairs(list) do
					if each.yards then each.text = ("%s, %s"):format(each.text, L["%d yd"]:format(each.yards)) end
				end
				return list
			end) })
		-- The range of the spell asked: the distances the game can check and its own, and back to its own.
		local function RangeLine(where, Asked)
			local function Spell_() return ns.RangeHintChosenSpell(Asked()) end
			local line = where:Line(L["Range"], { when = function() return Y.Can() and Spell_() ~= nil end,
				slider = { min = 1, max = #Y.STOPS, step = 1, tip = L["How close counts as in range. Used wherever this spell is."],
					get = function()
						local spell = Spell_()
						local near = Y.Nearest(ns.RangeStageYards(spell), spell)
						for i, stop in ipairs(Y.StopsFor(spell)) do if stop == near then return i end end
						return 1
					end,
					set = function(value)
						local spell = Spell_()
						local stop = Y.StopsFor(spell)[math.floor(value + 0.5)]
						if spell and stop then Y.Set(spell, stop ~= ns.RangeSpellReach(spell) and stop or nil) end
					end,
					fmt = function(value)
						local stops = Y.StopsFor(Spell_())
						return L["%d yd"]:format(stops[math.floor(value + 0.5)] or stops[1])
					end,
					changed = function() kit.Refresh() end },
				button = function(row)
					local auto = TextButton(row, 60, function()
						Y.Set(Spell_(), nil)
						Touched()
					end)
					auto.words:SetText(L["Auto"])
					auto:SetPoint("RIGHT", -12, 0)
					kit.Tooltip(auto, L["Back to the spell's own range."])
					auto.Wanted = function() return Y.Of(Spell_()) ~= nil end
					return auto
				end })
			line.slider.noSettingId = true -- (a spell's own distance: no one setting for /cine find)
			-- (One stop more for a spell whose own range isn't a stop already: the slider's end moves with the spell.)
			local refresh, ends = line.slider.Refresh, #Y.STOPS
			function line.slider:Refresh()
				local count = #Y.StopsFor(Spell_())
				if count ~= ends then
					ends = count
					self.refreshing = true -- (a value past the new end is moved by the game: not a pick)
					self:SetMinMaxValues(1, count)
					self.refreshing = false
				end
				refresh(self)
			end
			return line
		end
		local rangeLine = RangeLine(card, function() return slot end)
		local whenLine = card:Line(L["When"], { at = true, when = Placed, button = Drop(
			function() return Saved(WhenKey()) end,
			function(value) DB()[WhenKey()] = value end,
			function()
				local list = {}
				for _, value in ipairs(view == "Click" and ns.RANGE_CLICK_WHEN or ns.RANGE_WHEN) do
					if value ~= "always" or not (NO_ALWAYS[Look(slot)] or view == "Self") then
						list[#list + 1] = { value = value, text = WHEN[value] }
					end
				end
				return list
			end) })
		-- Which attacks count, for the two presses: a group, or the ones you light.
		local function Presses() return Placed() and view ~= "Click" and ns.RANGE_PRESS_WHEN[Saved(WhenKey())] and true or false end
		card:Line(L["Attacks"], { at = true, when = Presses, button = Drop(
			function()
				local picked = ns.RangePressPick(slot)
				return picked:find("%d") and "own" or picked
			end,
			function(value) if value ~= "own" then DB()[ns.RangePressKey(slot)] = value end end,
			function()
				local list = { { value = "any", text = L["Any attack"] }, { value = "ranged", text = L["Ranged attacks"] },
					{ value = "melee", text = L["Melee attacks"] } }
				if ns.RangePressPick(slot):find("%d") then list[4] = { value = "own", text = L["The ones you picked"] } end
				return list
			end) })
		local presses = card:Part(CreateFrame("Frame", nil, card.frame))
		presses.when, presses.buttons = Presses, {}
		function presses.fit()
			local list = ns.RangePressChoices(slot)
			local keys, slotKeys
			if ns.ReadSpellKeys then keys, slotKeys = ns.ReadSpellKeys() end
			for i, entry in ipairs(list) do
				-- (Its key: its own button's, else its macro's.)
				local key = keys and keys[entry.id]
				for _, at in ipairs(not key and slotKeys and entry.slots or {}) do key = key or slotKeys[at] end
				local b = presses.buttons[i]
				if not b then
					b = CreateFrame("Button", nil, presses)
					b:SetSize(30, 30)
					b:SetPoint("TOPLEFT", AT + ((i - 1) % 9) * 36, -2 - math.floor((i - 1) / 9) * 36)
					b.edge = b:CreateTexture(nil, "BACKGROUND")
					b.edge:SetPoint("TOPLEFT", -2, 2)
					b.edge:SetPoint("BOTTOMRIGHT", 2, -2)
					b.icon = Spell(b, 30)
					b.icon:SetPoint("CENTER")
					b.tag = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
					b.tag:SetPoint("TOPRIGHT", 0, -1)
					b.tag:SetPoint("TOPLEFT", 1, -1)
					b.tag:SetJustifyH("RIGHT")
					b.tag:SetWordWrap(false)
					b:SetScript("OnClick", function()
						if not P.On() then return end
						ns.RangePressToggle(slot, b.id)
						Touched()
					end)
					b:SetScript("OnEnter", function()
						GameTooltip:SetOwner(b, "ANCHOR_TOP")
						GameTooltip:SetText(b.name, 1, 0.82, 0)
						GameTooltip:Show()
					end)
					b:SetScript("OnLeave", function() GameTooltip:Hide() end)
					presses.buttons[i] = b
				end
				local counts = ns.RangePressCounts(slot, entry.id)
				b.id, b.name = entry.id, entry.name
				b.tag:SetText(key or "")
				b.icon:SetTexture(ns.RangeSpellTexture(entry.id))
				b.icon:SetDesaturated(not counts)
				b.icon:SetAlpha(counts and 1 or 0.5)
				b.edge:SetColorTexture(counts and 1 or 0.3, counts and 0.82 or 0.3, counts and 0 or 0.3, 1)
				b:Show()
			end
			for i = #list + 1, #presses.buttons do presses.buttons[i]:Hide() end
			return math.max(1, math.ceil(#list / 9)) * 36 + 4
		end

		-- Colors: dots, then any color. get: gives r, g, b or "art"; set(r, g, b); art: whether it has colors of its own.
		local function Dots(get, set, hasArt)
			return function(row)
				local line = CreateFrame("Frame", nil, row)
				line:SetSize(10, 24)
				line:SetPoint("LEFT", row, "LEFT", AT, 0)
				line:SetFrameLevel(row:GetFrameLevel() + 2)
				line.Wanted = function() return true end
				line.dots = {}
				local function Dot(i, tip)
					local dot = CreateFrame("Button", nil, line)
					dot:SetSize(24, 24)
					local function Disc(size, layer)
						local disc = dot:CreateTexture(nil, layer)
						disc:SetTexture(ns.HELP_DISC)
						disc:SetSize(size, size)
						disc:SetPoint("CENTER")
						return disc
					end
					dot.ring, dot.color = Disc(24, "BACKGROUND"), Disc(18, "ARTWORK")
					dot.gap = Disc(20, "BORDER")
					dot.gap:SetVertexColor(0.11, 0.11, 0.12)
					kit.Tooltip(dot, tip)
					line.dots[i] = dot
					return dot
				end
				local function Choose(r, g, b)
					if not P.On() then return end
					set(r, g, b)
					Touched()
				end
				local art = Dot(0, L["Its own colors"])
				art.color:SetVertexColor(1, 0.82, 0)
				art.heart = art:CreateTexture(nil, "OVERLAY")
				art.heart:SetTexture(ns.HELP_DISC)
				art.heart:SetSize(8, 8)
				art.heart:SetPoint("CENTER")
				art.heart:SetVertexColor(1, 0.97, 0.8)
				art:SetScript("OnClick", function() Choose("art") end)
				for i, color in ipairs(COLORS) do
					local dot = Dot(i, L[color[1]])
					dot.color:SetVertexColor(color[2], color[3], color[4])
					dot:SetScript("OnClick", function() Choose(color[2], color[3], color[4]) end)
				end
				local any = Dot(#COLORS + 1, L["Any color"])
				local plusSign = Words(any, "GameFontHighlightSmall", "CENTER")
				plusSign:SetText("+")
				any:SetScript("OnClick", function()
					if not P.On() then return end
					local r, g, b = get()
					if _G.type(r) ~= "number" then r, g, b = 1, 0.82, 0 end
					kit.OpenColorPicker(r, g, b, function(nr, ng, nb)
						set(nr, ng, nb)
						line:Refresh()
						P.Touched()
					end)
				end)
				function line:Refresh()
					local r, g, b = get()
					local shown, found, x = hasArt and hasArt() or false, false, 0
					for i = 0, #COLORS + 1 do
						local dot, color = self.dots[i], COLORS[i]
						local lit
						if i == 0 then lit = r == "art"
						elseif color then lit = not found and Same(r, g, b, color[2], color[3], color[4])
						else lit = r ~= nil and not found end
						if lit then found = true end
						if not color and i > 0 then
							if lit then dot.color:SetVertexColor(r, g, b) else dot.color:SetVertexColor(0.28, 0.28, 0.3) end
						end
						dot.ring:SetVertexColor(lit and 1 or 0.4, lit and 0.82 or 0.4, lit and 0 or 0.42)
						dot:SetShown(i > 0 or shown)
						if i > 0 or shown then
							dot:ClearAllPoints()
							dot:SetPoint("LEFT", x, 0)
							x = x + 30
						end
					end
				end
				kit.AddControl(line)
				return line
			end
		end
		local function RowDots(inside)
			return Dots(function()
				local keys = ColorKeys(slot)
				if keys then return ColorOf(slot, keys, inside) end
			end, function(r, g, b)
				local keys = ColorKeys(slot)
				if keys then SetColor(slot, keys, inside, r, g, b) end
			end, function()
				local keys = not inside and ColorKeys(slot)
				return keys and keys.tint ~= nil or false
			end)
		end
		local function Colored() return Placed() and view ~= "Self" and ColorKeys(slot) ~= nil end
		card:Line(L["Color"], { at = true, when = function() return Colored() and not Both() end, button = RowDots(false) })
		card:Line(L["Out of range color"], { at = true, when = function() return Colored() and Both() end, button = RowDots(false) })
		card:Line(L["In range color"], { at = true, when = function() return Colored() and Both() and ColorKeys(slot).inR ~= nil end,
			button = RowDots(true) })

		-- Where they sit: one spot for a place's icons and distance. (A spot of your own: dragged in the picture.)
		local SIDE = { right = L["Right"], left = L["Left"], above = L["Above"], below = L["Below"], free = L["Where you put it"] }
		card:Line(L["Position"], { at = true, when = HasSpot, button = Drop(
			function() return HasSpot() and ns.RangeSpot(view) or nil end,
			function(value) if HasSpot() then DB()[ns.RANGE_MARK_KEYS[view].spot] = value end end,
			function()
				local list = {}
				for _, side in ipairs(ns.RANGE_SPOT_SIDES) do
					list[#list + 1] = { value = side, text = SIDE[side] or view == "Frame" and L["On the portrait"] or L["On the bar"] }
				end
				if HasSpot() and ns.RangeSpot(view) == "free" then list[#list + 1] = { value = "free", text = SIDE.free } end
				return list
			end, L["Or drag it in the picture above."]) })

		-- The spell icon's two, each place its own.
		local MARK_ON = "tabOn:" .. ns.RANGE_STYLE_TABS .. ":1"
		local function IconIs() return Placed() and view ~= "Self" and Look(slot) == "spell" end
		local function MarkSwitch(name, tip)
			return { tip = tip, get = function() return InPlace() and ns.RANGE_MARK_KEYS[view] and Saved(ns.RANGE_MARK_KEYS[view][name]) end,
				set = function(value) DB()[ns.RANGE_MARK_KEYS[view][name]] = value end }
		end
		-- (Its icon switched off on the old Look page, only its words left: the way back on. There for those players only.)
		local markOff
		card:Line(L["Icon"], { when = function()
				if ns.db and ns.db[MARK_ON] == false then markOff = true end
				return markOff and view == "You" and IconIs() and ns.RangeLookHolder("rangeLookSpell") == slot or false
			end, switch = { get = function() return DB()[MARK_ON] ~= false end,
				set = function(value) if value then DB()[MARK_ON] = nil else DB()[MARK_ON] = false end end } })
		card:Line(L["Red out of range"], { when = IconIs, switch = MarkSwitch("red", L["The icon turns red while your target is out of range, as your action bars' do."]) })
		card:Line(L["Cooldown"], { when = IconIs, switch = MarkSwitch("cooldown", L["The spell's cooldown on the icon."]) })
		card:Line(L["Flash in range"], { when = IconIs, switch = MarkSwitch("flash", L["The icon glows for a moment as your target comes into range."]) })
		-- (There with two icons or more in the place.)
		card:Line(L["Close the gaps"], { when = function()
				if not IconIs() then return false end
				local count = 0
				for _, each in ipairs(ns.RANGE_SLOTS_OF[view]) do
					if ns.RangeSlotAdded(each) and Look(each) == "spell" then count = count + 1 end
				end
				return count > 1
			end, switch = MarkSwitch("close", L["Closes the gaps so the shown icons sit centered."]) })

		-- A look's art, from its fine settings' list.
		local function PropsOf(id)
			local frame = ns.Studio and ns.Studio.frames["range:" .. (id == "ClickRing" and "Click" or id)]
			local list = {}
			for _, part in ipairs(frame and frame.parts or {}) do
				if id ~= "Click" and id ~= "ClickRing" or (part.id == "ring") == (id == "ClickRing") then
					for _, group in ipairs(part.groups) do
						for _, prop in ipairs(group.props) do list[#list + 1] = prop end
					end
				end
			end
			return list
		end
		local function Options(prop)
			local list = {}
			for _, each in ipairs(_G.type(prop.options) == "function" and prop.options() or prop.options or {}) do
				if each.title then list[#list + 1] = { title = each.title }
				else
					list[#list + 1] = { value = each.value == nil and each[1] or each.value, text = each.text or each[2], tip = each.tip or each[3],
						font = each.font }
				end
			end
			return list
		end
		card:Line(L["Art"], { at = true, when = function() return Placed() and ArtKey(StyleOf(slot)) ~= nil end, button = Drop(
			function() local key = ArtKey(StyleOf(slot)) return key and Saved(key) end,
			function(value) local key = ArtKey(StyleOf(slot)) if key then DB()[key] = value end end,
			function()
				local key = ArtKey(StyleOf(slot))
				for _, prop in ipairs(key and PropsOf(StyleOf(slot)) or {}) do if prop.key == key then return Options(prop) end end
				return {}
			end) })

		-- Sound: one coming in, one going out.
		for _, each in ipairs({ { "into", L["Coming in"] }, { "out", L["Going out"] } }) do
			local which = each[1]
			card:Line(each[2], { at = true, when = function() return view == "Sound" end, button = function(row)
				local pick
				local function Key() return ns.RANGE_SOUND_KEYS[which][slot] or ns.RANGE_SOUND_KEYS[which].Sound end
				pick = TextButton(row, 230, function()
					if not P.On() then return end
					ns.OpenSoundPicker(tonumber(Saved(Key())) or 0, function(id)
						DB()[Key()] = id
						if id ~= 0 then DB()[ns.RANGE_OFF_KEY.Sound] = false end
						Touched()
					end, each[2], { "Alerts", "Chimes", "Bells" })
				end)
				pick:SetPoint("LEFT", row, "LEFT", AT, 0)
				pick.Wanted = function() return true end
				function pick:Refresh()
					local id = tonumber(Saved(Key())) or 0
					self.words:SetText(id == 0 and L["None"] or ns.CombatSoundName(id))
				end
				kit.AddControl(pick)
				return pick
			end })
		end

		-- The spell --------------------------------------------------------------------------------------------------------
		RangeLine(P.Card({ when = InSpell }), function() return "page" end)
		local spells = P.Card({ when = InSpell, gap = 10 }):Part(CreateFrame("Frame", nil, content))
		spells:SetParent(spells.list.host)
		spells.rows = {}
		function spells.fit()
			local list, now = ns.RangeHintChoices("page"), Saved(Y.PageKey())
			for i, each in ipairs(list) do
				local row = spells.rows[i]
				if not row then
					row = CreateFrame("Button", nil, spells)
					row:SetSize(INNER, 34)
					row:SetPoint("TOPLEFT", 0, -(i - 1) * 34)
					if i > 1 then
						local line = row:CreateTexture(nil, "ARTWORK")
						line:SetColorTexture(1, 1, 1, 0.07)
						line:SetHeight(1)
						line:SetPoint("TOPLEFT", 10, 0)
						line:SetPoint("TOPRIGHT", -10, 0)
					end
					row.icon = Spell(row, 22)
					row.icon:SetPoint("LEFT", 12, 0)
					row.name = Words(row, "GameFontHighlight", "LEFT", 44)
					row.note = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
					row.note:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
					row.note.searchSkip = true
					row.yards = Words(row, "GameFontHighlightSmall", "RIGHT", -40)
					row.yards:SetTextColor(0.565, 0.565, 0.585)
					row.check = row:CreateTexture(nil, "OVERLAY")
					row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
					row.check:SetSize(20, 20)
					row.check:SetPoint("RIGHT", -10, 0)
					Lit(row)
					row:SetScript("OnClick", function()
						if not P.On() then return end
						DB()[Y.PageKey()] = row.value
						P.Touched()
						Go("home")
					end)
					spells.rows[i] = row
				end
				row.value = each.value
				local picked = each.value == now
				local name = each.spell and ns.RangeSpellName(each.spell)
				row.icon:SetTexture(ns.RangeSpellTexture(each.spell))
				if each.value == "talents" then
					row.name:SetText(L["Auto"])
					row.note:SetText(name and L["%s, from your talents"]:format(name) or L["No attack spell on your bars"])
				elseif each.value == "melee" or each.value == "auto" then
					row.name:SetText(each.value == "melee" and L["Melee range"] or L["Longest range"])
					row.note:SetText(name or "")
				else
					row.name:SetText(name or each.text)
					row.note:SetText("")
				end
				row.name:SetTextColor(1, picked and 0.82 or 1, picked and 0 or 1)
				row.yards:SetText(each.spell and L["%d yd"]:format(ns.RangeStageYards(each.spell)) or "")
				row.check:SetShown(picked)
				row:Show()
			end
			for i = #list + 1, #spells.rows do spells.rows[i]:Hide() end
			return #list * 34
		end

		-- + More ----------------------------------------------------------------------------------------------------------
		local more = P.More({ when = function() return Home() or Picked() end })
		local function ShowRow(which, name, when)
			local always = which == "All" and "rangeAllAlways" or "rangePlaceAlways" .. which
			local host = more:ShowIn({ { key = which == "All" and ns.RANGE_ALL_ROW or ns.RANGE_PLACE_ROW[which], label = name, shownAs = L["Show in"],
				alwaysKey = always, alwaysOn = function() return Saved(always) ~= false end,
				setAlways = function(value) DB()[always] = value end,
				alwaysTip = L["Shows the whole time in CineMode, including fights and the Calm Timer after them."], apply = function() P.Touched() end } }, name)
			host.when = when
			-- (First in the card, over what's already there.)
			table.insert(more.lines, 1, table.remove(more.lines))
			return host
		end
		ShowRow("All", L["Range Vision"], Home)
		more:Line(L["Out of range color"], { at = true, when = Home, button = Dots(
			function() return ns.RangeHintMarkColor(ns.RangeHintChosenSpell("page"), false) end,
			function(r, g, b)
				local db = DB()
				db.rangeHintColorBy, db.rangeHintR, db.rangeHintG, db.rangeHintB = "custom", r, g, b
			end) })
		more:Line(L["In range color"], { at = true, when = Home, button = Dots(
			function() return ns.RangeHintMarkColor(ns.RangeHintChosenSpell("page"), true) end,
			function(r, g, b)
				local db = DB()
				db.rangeHintInR, db.rangeHintInG, db.rangeHintInB = r, g, b
			end) })
		more:Line(L["Color by"], { at = true, when = Home, button = Drop(
			function() return Saved("rangeHintColorBy") end, function(value) DB().rangeHintColorBy = value end,
			function()
				return { { value = "custom", text = L["Custom"], tip = L["The color you pick above."] },
					{ value = "theme", text = L["Theme"], tip = L["Your Style theme's accent color."] },
					{ value = "class", text = L["Class"], tip = L["Your class's color."] },
					{ value = "school", text = L["Spell school"], tip = L["Fire orange, frost blue and so on; a spell it doesn't know keeps your custom color."] } }
			end) })
		local function MarkSize()
			local keys = InPlace() and ns.RANGE_MARK_KEYS[view]
			return keys and (Look(slot) == "yards" and keys.ySize or keys.size) or "rangeHintScale"
		end
		more:Line(L["Size"], { when = function() return Placed() and view ~= "Self" and MARKS[Look(slot)] and true or false end,
			slider = { key = "rangeHintScale", min = 50, max = 300, step = 10, scale = 100, get = function() return Saved(MarkSize()) end,
				set = function(value) DB()[MarkSize()] = value end } })
		-- (Under you's spot, every look of it: the same one its Edit Mode box is dragged to.)
		local function Spot(label, key, get, set)
			more:Line(label, { when = function() return view == "You" and Placed() end,
				slider = { key = key, min = 0, max = 100, step = 0.1, scale = 100, get = get, set = set,
					fmt = "%.1f%%", box = "%.1f%%",
					tip = L["Where it is on your screen. In Edit Mode you can drag it too."] } })
		end
		Spot(L["Left / right"], "rangeHintX", function() return (ns.RangeHintSpot()) end, function(value) ns.SetRangeHintSpot(value) end)
		Spot(L["Up / down"], "rangeHintY", function() return (select(2, ns.RangeHintSpot())) end, function(value) ns.SetRangeHintSpot(nil, value) end)
		more:Line(L["Show for at least"], { when = function() return Placed() and ns.RANGE_KEEP_KEY[slot] ~= nil end,
			slider = { key = "rangePlaceKeepYou", min = 0, max = 5, step = 0.5, get = function() return tonumber(Saved(ns.RANGE_KEEP_KEY[slot] or "rangePlaceKeepYou")) end,
				set = function(value) DB()[ns.RANGE_KEEP_KEY[slot]] = value end,
				fmt = function(value) return ("%.1f %s"):format(value, L["sec"]) end,
				tip = L["Once it's up, it stays up at least this long, so crossing the range right after you target an enemy doesn't snap it back. Coming in, going out and a press: how long it shows."] } })

		-- A fine setting as a line. (Made the first time its look's + More opens.)
		local UNIT = { ["%"] = "%d%%", px = "%d px", ms = "%d ms", s = "%d " .. L["sec"] }
		local function Fine(list, prop, here)
			local kind = prop.kind
			local function When()
				local db = DB()
				return (not here or here()) and (not prop.test or prop.test(db)) and (not prop.shown or prop.shown(db)) and true or false
			end
			if kind == "slider" then
				local scale = prop.scale or 1
				local step = tonumber(("%.3f"):format(prop.step * scale))
				list:Line(prop.label, { when = When, slider = { key = prop.key, min = tonumber(("%.3f"):format(prop.min * scale)),
					max = tonumber(("%.3f"):format(prop.max * scale)), step = step, scale = scale ~= 1 and scale or nil, tip = prop.tip,
					fmt = step % 1 ~= 0 and (prop.unit == "%" and "%.1f%%" or "%.1f") or UNIT[prop.unit] or "%d" } })
			elseif kind == "switch" then
				list:Line(prop.label, { when = When, switch = { key = prop.key, tip = prop.tip } })
			elseif kind == "swatch" then
				list:Line(prop.label, { when = When, colors = { { keys = prop.rgb, tip = prop.tip } } })
			elseif prop.options then
				list:Line(prop.label, { at = true, when = When, button = Drop(function() return Saved(prop.key) end,
					function(value) DB()[prop.key] = value end, function() return Options(prop) end, prop.tip) })
				if prop.rgb then
					list:Line(L["Custom color"], { when = function() return When() and Saved(prop.key) == prop.custom end,
						colors = { { keys = prop.rgb } } })
				end
			end
		end
		local shows, fine = {}, {}
		function EnsureMore()
			if not Picked() then return end
			local which = slot
			if not shows[which] then
				shows[which] = true
				ShowRow(which, NAME[TypeOf(which)], function() return Picked() and slot == which end)
			end
			local look = view ~= "Self" and Look(slot) or nil
			local id = look == "spell" and view == "You" and "spell" or look and STYLE_ID[look]
			if not id or fine[id] then return end
			fine[id] = true
			local function Here()
				if not Placed() or view == "Self" then return false end
				if id == "spell" then return view == "You" and Look(slot) == "spell" and ns.RangeLookHolder("rangeLookSpell") == slot end
				return STYLE_ID[Look(slot)] == id
			end
			if id == "spell" then
				-- (Under you's first icon is Range Hint's own mark: words, a background and motion too. The other places' are the plain icon.)
				local frame = ns.Studio and ns.Studio.frames.range
				for _, part in ipairs(frame and frame.parts or {}) do
					local list, here = more, Here
					if part.id ~= "mark" then list, here = more:Line(part.label, { opens = true, when = Here }).sub, nil end
					for _, group in ipairs(part.groups) do
						for _, prop in ipairs(group.props) do
							local key = prop.key
							local ours = key == "rangeHintScale" or key == "rangeHintColorBy" or prop.kind == "swatch" and prop.rgb[1] == "rangeHintR"
							if not ours and not (_G.type(key) == "string" and key:find("^tabOn:")) then Fine(list, prop, here) end
						end
					end
				end
				return
			end
			local p = "rangeLook" .. id
			local function Add_(list, props, here, all)
				for _, prop in ipairs(props) do
					local key = prop.key
					local ours = not all and (key == p .. "Own" or key == p .. "Art" or key == p .. "Tint" or prop.kind == "swatch")
						or id == "ClickRing" and key == "rangeLookClickRing"
					if not ours then Fine(list, prop, here) end
				end
			end
			Add_(more, PropsOf(id), Here)
			-- (A line comes with a ring at the click: its settings under a name of their own.)
			if id == "Click" then Add_(more:Line(L["Ring"], { opens = true, when = Here }).sub, PropsOf("ClickRing"), nil, true) end
		end
		local moreClick = more.more:GetScript("OnClick")
		more.more:SetScript("OnClick", function(...)
			EnsureMore() -- (made before it's laid out)
			moreClick(...)
		end)

		-- Every setting is this page's: Reset page, the profiles' lists. ----------------------------------------------------
		local _, class = UnitClass("player")
		for key in pairs(ns.DEFAULTS) do
			if key:find("^range%u") and key ~= "rangeVisionAlways" then
				local spells_ = key:match("^rangeHintSpell(%u+)$") or key:match("^rangePlaceSpell.-(%u%u%u+)$")
					or key:match("^rangePlacePress.-(%u%u%u+)$")
				if not spells_ or spells_:sub(-#(class or "?")) == class then kit.RecordKey(content, key) end
			end
		end
		do
			local rows = { ns.RANGE_ALL_ROW }
			for _, type in ipairs(ns.RANGE_TYPES) do
				for _, each in ipairs(ns.RANGE_SLOTS_OF[type]) do rows[#rows + 1] = ns.RANGE_PLACE_ROW[each] end
			end
			local lists = { "calmShow", "quietShow", "camShow", "rowFollow", "frameRules", "rowHiddenAlpha" }
			for _, column in ipairs(ns.FRAME_COLUMNS) do if column[3] ~= "cineShow" then lists[#lists + 1] = column[3] end end
			for _, each in ipairs(ns.RANGE_SLOTS_OF.Sound) do kit.RecordKey(content, "rangePlaceWhen" .. each) end -- (no control of its own: Reset's alone)
			for _, name in ipairs(lists) do
				kit.RecordKey(content, name)
				for _, row in ipairs(rows) do ns.GRID_KIT.RecordRow(content, name, row) end
			end
		end

		-- Search and /cine find: a place's words, hidden over its line on home; a match opens it.
		for _, type in ipairs(places) do
			local stand = CreateFrame("Frame", nil, cells[type])
			stand:SetAllPoints()
			stand:Hide()
			stand.searchAlways = true
			local seen = {}
			local function Word(text)
				if not text or seen[text] then return end
				seen[text] = true
				local words = stand:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				words:SetAllPoints(stand)
				words:SetText(text)
			end
			local ids = {}
			for _, look in ipairs(TILES[type] or {}) do
				Word(LOOKS[look])
				if STYLE_ID[look] and not ids[STYLE_ID[look]] then
					ids[STYLE_ID[look]] = true
					for _, prop in ipairs(PropsOf(STYLE_ID[look])) do Word(prop.label) end
				end
			end
			if type == "Sound" then
				Word(L["Coming in"])
				Word(L["Going out"])
			else
				for _, value in ipairs(type == "Click" and ns.RANGE_CLICK_WHEN or ns.RANGE_WHEN) do Word(WHEN[value]) end
				if ns.RANGE_MARK_KEYS[type] and type ~= "You" then Word(L["Position"]) end
			end
			stand.openSection = function() Go(type, nil, true) end
		end

		ns.rangePage = { P = P, stage = stage, picture = picture, head = head, cells = cells, chips = chips, plus = plus, tiles = tiles,
			spells = spells, presses = presses, spellLine = spellLine, rangeLine = rangeLine, whenLine = whenLine, spellRow = spellRow, back = back,
			Go = Go, Pick = Pick, Add = Add, Remove = Remove, PickLook = PickLook, View = function() return view, slot end }
		P.Done("Range Vision")
		canvas:HookScript("OnHide", function() if view ~= "home" then Go("home") end end) -- (opens at home the next time)
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Range Vision", L["Range Vision"])
end

-- The page opened at a look's place (a look's name, or none: home).
function ns.OpenRangeLookStyle(look)
	if ns.OpenOptions then ns.OpenOptions("Range Vision") end
	local page = ns.rangePage
	if not page then return end
	local slot = look and look ~= "spell" and look ~= "chevron" and ns.RangeLookHolder and ns.RangeLookHolder(look)
	if slot or look then page.Go(slot and TypeOf(slot) or "You", slot or nil, true) end
end
end) -- (ns.Module "visions")
