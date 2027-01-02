-- Cinematic: Range Vision's settings page (the mock Tools/range-vision-select-mock.src.html, 2026-12-29; before it,
-- Tools/range-vision-menu-plan.md). A picture that stays put (Visions/RangeStage.lua) over home, the places that are on and a
-- button for each other one, or over a place: its icons in a strip, all of them picked or the few you click, then three tabs,
-- Look, Spell and Position. One set of controls serves every row: each reads and writes all the picked ones, and says Mixed
-- where they differ. The lines and cards: UI/CardKit.lua's.
-- Cost: made the first time the page opens; a look's fine settings and a row's Show in the first time each shows. A change lays
-- the lines out again and lets the picture settle; nothing per frame here.
local _, ns = ...
ns.Module("visions", function()
if not (ns.RangeLooks and ns.RangeYards and ns.MakeRangeStage and ns.CardPage) then return end
local Y = ns.RangeYards
local HEIGHT, HEAD = 140, 34 -- (the picture, and a view's name under it)
local AT, INNER = 200, 552 -- (where a line's control starts, a card's inside: UI/CardKit.lua's)

local TILES = {
	You = { "spell", "trail:chevrons", "trail:dots", "reticle", "ripple", "march", "halo", "cone" },
	Self = { "Circle", "Outline", "Icon" },
	Plate = { "spell", "brackets", "arrows", "beacon", "claws" },
	Frame = { "spell", "fade", "portraitring" },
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
-- Its Distance's row, the group of its own on the page (Visions/RangeDistance.lua), or nil; and the rest of its rows, none
-- with only a distance there.
local Group = ns.RangeDistance
local function DistanceSlot(type)
	for _, slot in ipairs(ns.RANGE_MARK_KEYS[type] and ns.RANGE_SLOTS_OF[type] or {}) do
		if ns.RangeRowListed(slot) and Look(slot) == "yards" then return slot end
	end
end
-- Every Distance row of it: a player from before the group can have several, all in the one text. Its Show, Show in and least
-- time are given to them all (only the first had them: the rest kept showing, with no control to reach them).
local function DistanceRows(type)
	local list = {}
	for _, slot in ipairs(ns.RANGE_MARK_KEYS[type] and ns.RANGE_SLOTS_OF[type] or {}) do
		if ns.RangeRowListed(slot) and Look(slot) == "yards" then list[#list + 1] = slot end
	end
	return list
end
local function LookRows(type)
	local list = Rows(type)
	if ns.RANGE_MARK_KEYS[type] then
		for i = #list, 1, -1 do if Look(list[i]) == "yards" then table.remove(list, i) end end
	end
	return list
end
local function Used(type)
	if type == "Self" then return Saved(SELF) and true or false end
	for _, slot in ipairs(ns.RANGE_SLOTS_OF[type]) do
		if type == "Sound" then
			if ns.RangeSoundOn(slot, true) then return true end
		elseif ns.RangeSlotAdded(slot) and Look(slot) ~= "none" and not (Look(slot) == "yards" and Group.Off(slot)) then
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
	elseif DistanceSlot(type) then db[Group.OFF_KEY[type]] = false -- (only its distance, its Show on Off)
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

-- Whether a row's look draws in its in range color alone: a Click's or the Distance's, up only in range. (Every other
-- look up only in range draws in its one color.)
local IN_ONLY = { ["in"] = true, arrive = true, pressin = true }
local function InsideOnly(slot)
	return (TypeOf(slot) == "Click" or Look(slot) == "yards") and IN_ONLY[Saved("rangePlaceWhen" .. slot)] or false
end

-- A row's look on a small picture (Visions/RangeLooks.lua's scenes), in its color.
local function DrawScene(scene, slot, look)
	local r, g, b
	local type = TypeOf(slot)
	if type == "Self" then return scene:Draw(look:lower()) end
	if look == "spell" then
		local spell = ns.RangeHintChosenSpell(slot)
		if spell and spell < 0 then spell = ns.RangeHintChosenSpell("page") end -- (the distance's row, on a plain one: no icon of its own)
		return scene:Draw("spell", ns.RangeSpellTexture(spell))
	end
	if look == Look(slot) then
		local keys = ColorKeys(slot)
		if keys then r, g, b = ColorOf(slot, keys, InsideOnly(slot)) end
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
	local SHORT = { spell = L["Icon"], fade = L["Fade"], portraitring = L["Ring"] } -- (on a tile, its place said over it)
	local WHEN = { always = L["Always"], out = L["Out of range"], ["in"] = L["In range"], arrive = L["Coming into range"],
		leave = L["Going out of range"], pressout = L["An attack is too far"], pressin = L["An attack goes off"], any = L["Every click"] }

	local canvas, content = kit.CreateScrollPage()
	content.fitTail = 4 -- (the Look tab fits without a scroll bar, run q69cc: 16 put it a little past)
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
		local view, tab, deep = "home", "Look", false -- ("home" or a place; its tab; Fine tuning open, or Distance's More)
		local group = "Looks" -- (a place's two: its looks, or "Distance")
		local picks = {} -- (the rows picked in it, in the page's order; never none in a place)
		local stage, screen
		local Clean -- (below)
		local P
		P = ns.CardPage(kit, canvas, content, { key = "handleRangeHint", changed = function()
			Clean()
			Woken()
			if stage then stage.Changed(view ~= "home" and #picks == 1 and picks[1] or nil) end
		end, paint = function() if screen and screen:IsShown() then screen.Draw() end end })
		kit.OnReset(content, function()
			Clean()
			Woken()
			if stage then stage.Changed() end
		end)
		local function Home() return view == "home" end
		local function InPlace() return view ~= "home" end
		local function InDistance() return InPlace() and group == "Distance" end
		local function InLooks() return InPlace() and group == "Looks" end
		local function HasGroups() return InPlace() and ns.RANGE_MARK_KEYS[view] ~= nil and Y.Can() end
		-- (The rows its controls are about: the looks', or the distance's.)
		local function Here(where)
			if group ~= "Distance" then return LookRows(where) end
			return DistanceRows(where)
		end
		local function Touched()
			P.Touched()
			kit.Refresh()
		end
		local places = {}
		for _, type in ipairs({ "You", "Plate", "Frame", "Edge", "Camera", "Click", "Self", "Sound" }) do
			if type ~= "Self" or GetCVar("findYourselfAnywhere") ~= nil then places[#places + 1] = type end
		end

		-- What's picked ----------------------------------------------------------------------------------------------------
		local function IsPicked(slot)
			for i = 1, #picks do if picks[i] == slot then return true end end
			return false
		end
		-- (Rows gone since, by a reset or another profile: let go; none left, all of them.)
		function Clean()
			if Home() then return end
			if not HasGroups() then group = "Looks" end
			local list, kept = Here(view), {}
			for _, slot in ipairs(list) do if IsPicked(slot) then kept[#kept + 1] = slot end end
			picks = #kept > 0 and kept or list
		end
		-- One answer for all the picked: it, and whether they differ (then the first's).
		local function Common(get)
			local first, mixed = nil, false
			for i = 1, #picks do
				local value = get(picks[i])
				if i == 1 then first = value elseif value ~= first then mixed = true end
			end
			return first, mixed
		end
		local function PickedLook()
			local look, mixed = Common(Look)
			return not mixed and look or nil
		end
		local function Icons() return InPlace() and PickedLook() == "spell" end
		-- (Every icon of the place picked: a setting is then the place's own.)
		local function AllIcons()
			local count = 0
			for _, slot in ipairs(LookRows(view)) do if Look(slot) == "spell" then count = count + 1 end end
			return count == #picks
		end
		local function Icon(name) return Common(function(slot) return ns.RangeIconSetting(slot, name) end) end
		local function SetIcon(name, value) ns.SetRangeIconSetting(picks, name, value, AllIcons()) end
		local function MixedWord(get) return function() return select(2, get()) and L["Mixed"] or "" end end

		-- Small pieces ---------------------------------------------------------------------------------------------------
		local Words, Lit = P.Words, P.Lit
		local function Spell(parent, size)
			local icon = parent:CreateTexture(nil, "ARTWORK")
			icon:SetSize(size, size)
			icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			return icon
		end
		local function Tip(frame, Text)
			frame:SetScript("OnEnter", function()
				local head, more = Text()
				if not head then return end
				GameTooltip:SetOwner(frame, "ANCHOR_TOP")
				GameTooltip:SetText(head, 1, 0.82, 0)
				if more then GameTooltip:AddLine(more, 1, 1, 1, true) end
				GameTooltip:Show()
			end)
			frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
		end
		-- A line's dropdown, for its button. get: gives the value and whether the picked differ; list: gives { { value, text, tip }... }.
		local function Drop(get, set, list, tip, key, width)
			local function Now()
				local value, mixed = get()
				if mixed then return "mixed" end
				return value
			end
			local function List()
				local all = list()
				if Now() == "mixed" then table.insert(all, 1, { value = "mixed", text = L["Mixed"] }) end
				return all
			end
			local function Set(value) if value ~= "mixed" and P.On() then set(value) end end
			return function(row)
				local drop = kit.Dropdown(content, { get = Now, set = Set }, List, width or 230, function() P.Touched() end)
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
				if key then drop.settingKey, drop.searchLabel, drop.searchSkip = key, row.label, nil end
				drop.Wanted = function() return true end
				drop.Get, drop.Pick, drop.List = Now, function(value) Set(value) Touched() end, List -- (the tests')
				return drop
			end
		end
		-- (A page's setting, not the picked rows'.)
		local function One(get) return function() return get(), false end end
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
		-- A line's slider for the picked: gray at the middle and Mixed while they differ. o: as a line's slider; get gives the value
		-- and whether they differ.
		local function MixedSlider(list, label, o, when)
			local get, middle = o.get, (o.min + o.max) / 2 / (o.scale or 1)
			o.get = function()
				local value, mixed = get()
				if mixed then return middle end
				return value
			end
			local line = list:Line(label, { when = when, slider = o })
			local slider, was = line.slider, nil
			local refresh = slider.Refresh
			local function Paint(self)
				local mixed = select(2, get()) or false
				if mixed then self.title:SetText("|cff909096" .. L["Mixed"] .. "|r") end
				if was == mixed then return end
				was = mixed
				local thumb = self:GetThumbTexture()
				if thumb then thumb:SetAlpha(mixed and 0.4 or 1) end
			end
			function slider:Refresh()
				refresh(self)
				Paint(self)
			end
			slider:HookScript("OnValueChanged", function(self) if not self.refreshing then Paint(self) end end)
			return line
		end
		local function MixedSwitch(list, label, name, tip, when)
			local function Get() return Icon(name) end
			return list:Line(label, { when = when, wide = true, value = MixedWord(Get), switch = { tip = tip,
				get = function() local on, mixed = Get() return on and not mixed end,
				set = function(value) SetIcon(name, value) end } })
		end

		-- The picture ----------------------------------------------------------------------------------------------------
		local function HasMark(type)
			for _, slot in ipairs(Here(type)) do if MARKS[Look(slot)] then return true end end
			return false
		end
		-- (A place whose icons or distance can stand elsewhere. Under you: every look of it.)
		local function HasPosition()
			if view == "You" then return Used("You") and #Here("You") > 0 end
			return (view == "Plate" or view == "Frame") and HasMark(view)
		end
		-- (The distance's. Closed by itself with no distance on any more, a reset's or a profile's: nothing was left to show.)
		local function DistanceDeep()
			local slot = deep and DistanceSlot(view)
			if deep and not (slot and not Group.Off(slot)) then deep = false end
			return deep
		end
		local function MoreOpen() return InDistance() and DistanceDeep() and #picks > 0 end
		local function OnPosition() return (MoreOpen() or InLooks() and tab == "Position") and HasPosition() end
		local Pick, distance -- (below)
		local eyeWalks = false
		local picture = P.Picture({ height = HEIGHT, key = "rangePage", name = L["Range Vision"],
			tip = L["An enemy walks in to you and back out."], seconds = function() return (stage and stage.seconds or 13) + 0.5 end,
			made = function(pic)
				stage = ns.MakeRangeStage(pic, {
					drag = function(spell, yards)
						Y.Set(spell, yards ~= ns.RangeSpellReach(spell) and yards or nil)
						Touched()
					end,
					place = function() return view ~= "You" and HasPosition() and view or nil end,
					spot = function(place, side, x, y)
						if not P.On() then return end
						local keys, db = ns.RANGE_MARK_KEYS[place], DB()
						local free = side == "free"
						db[keys.spot] = side
						db[keys.spotX], db[keys.spotY] = free and x or 0, free and y or 0
						db[keys.offX], db[keys.offY] = 0, 0
						Touched()
					end,
					pick = function(slot, add) if InLooks() and not OnPosition() and TypeOf(slot) == view then Pick(slot, add) end end,
					picked = function(slot) return InLooks() and not OnPosition() and #LookRows(view) > 1 and IsPicked(slot) end,
					moved = function(yards) if distance then distance.Moved(yards) end end })
				screen = ns.MakeRangeScreen(pic, { get = ns.RangeHintPixels,
					set = function(x, y)
						if not P.On() then return end
						ns.SetRangeHintPixels(x, y)
						Touched()
					end,
					spells = function(list)
						for _, slot in ipairs(Rows("You")) do
							if Look(slot) == "spell" then list[#list + 1] = ns.RangeHintChosenSpell(slot) end
						end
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

		-- A place's name, under the picture: back, the name, its switch.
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
		local headSwitch = CreateFrame("Button", nil, head)
		ns.MakeSwitchLook(headSwitch, 36, 18)
		headSwitch:SetPoint("RIGHT", head, "RIGHT", -14, 0)
		function headSwitch:Refresh() ns.PaintSwitchLook(self, InPlace() and PlaceIsOn(view)) end
		headSwitch:SetScript("OnClick", function()
			if not (P.On() and InPlace()) then return end
			SetPlace(view, not PlaceIsOn(view))
			Touched()
		end)
		kit.AddControl(headSwitch)
		head:Hide()

		local EnsureLines -- (below: a row's Show in, a look's own settings, made as they're first needed)
		local function Settle()
			Clean()
			EnsureLines()
			local small = view == "You" and OnPosition()
			screen:SetShown(small)
			if picture.eye then picture.eye:SetShown(not small) end
			P.Layout()
			if stage then stage.Changed(#picks == 1 and picks[1] or nil) end
			kit.Refresh()
		end
		-- (add: it joins the picked, or leaves them; the last one stays.)
		function Pick(which, add)
			if add then
				local list = {}
				for _, slot in ipairs(LookRows(view)) do
					if IsPicked(slot) ~= (slot == which) then list[#list + 1] = slot end
				end
				if #list > 0 then picks = list end
			else
				picks = { which }
			end
			Settle()
		end
		local function PickAll()
			picks = LookRows(view)
			Settle()
		end
		local function Tabs()
			if view == "Sound" or #picks == 0 then return {} end
			return HasPosition() and { "Look", "Spell", "Position" } or { "Look", "Spell" }
		end
		local function SetTab(which)
			tab, deep = which, false
			canvas.scroll:SetVerticalScroll(0)
			Settle()
		end
		local function SetDeep(on)
			deep = on
			canvas.scroll:SetVerticalScroll(0)
			Settle()
		end
		-- A place opened with every row of it picked (which: that one), or home.
		-- (It opens at its looks; one with only a distance, at that.)
		local groups
		local function Go(where, which, onTab, onGroup)
			view, tab, deep = where, onTab or "Look", false
			group = onGroup or which and Look(which) == "yards" and "Distance" or "Looks"
			if not onGroup and not which and not Home() and #LookRows(where) == 0 then group = "Distance" end
			if not HasGroups() then group = "Looks" end
			if distance then distance.sel = 1 end
			if group == "Distance" and onTab == "Position" then deep = true end -- (its side: in its More)
			canvas.PinTop(picture, HEIGHT + (Home() and 0 or HEAD), 16)
			head:SetShown(not Home())
			headName:SetText(NAME[where] or "")
			groups:SetShown(HasGroups())
			groups:ClearAllPoints()
			groups:SetPoint("LEFT", head, "LEFT", 42 + math.ceil(headName:GetStringWidth()) + 14, 0)
			canvas.scroll:SetVerticalScroll(0)
			picks = Home() and {} or which and group == "Looks" and { which } or Here(where)
			Settle()
		end
		head.edges = { top = head, bottom = head, left = head, right = head }
		groups = P.Picks(head, { label = L["Distance"], get = function() return group end, set = function(value)
			group, deep, tab = value, false, "Look"
			canvas.scroll:SetVerticalScroll(0)
			picks = Here(view)
			Settle()
		end, choices = { { "Looks", L["Looks"] }, { "Distance", L["Distance"], L["How far your target is, in a color for each range."] } } }, 42)
		groups.searchSkip = true
		back:SetScript("OnClick", function() if deep then SetDeep(false) else Go("home") end end)

		-- Home: the places that are on, then a button for each other one -----------------------------------------------------
		local home = P.Card({ when = function()
			if not Home() then return false end
			for _, type in ipairs(places) do if PlaceIsOn(type) then return true end end
			return false
		end }):Part(CreateFrame("Frame", nil, content))
		home:SetParent(home.list.host)
		local cells, stands = {}, {}
		local CELL_H = 40
		for _, type in ipairs(places) do
			local cell = CreateFrame("Button", nil, home)
			cell:SetSize(INNER, CELL_H)
			Lit(cell)
			cell.line = P.Hair(cell, 10)
			cell.name = kit.Label(cell, "GameFontHighlight", NAME[type])
			cell.name:SetPoint("LEFT", 12, 0)
			Words(cell, "GameFontNormal", "RIGHT", -14):SetText(">")
			cell.now = Words(cell, "GameFontHighlightSmall", "RIGHT", -36)
			cell.now:SetTextColor(0.78, 0.78, 0.8)
			cell.icons = {}
			cell:SetScript("OnClick", function() Go(type) end)
			cells[type] = cell
		end
		local function DrawCell(type, cell)
			local names, count = {}, 0
			local said = false
			for _, slot in ipairs(Rows(type)) do
				local look = Look(slot)
				if look == "yards" and (said or Group.Off(slot)) then -- (one line of words, however many rows have it)
				elseif look == "spell" then
					count = count + 1
					local icon = cell.icons[count] or Spell(cell, 24)
					cell.icons[count] = icon
					icon:SetTexture(ns.RangeSpellTexture(ns.RangeHintChosenSpell(slot)))
					icon:Show()
				elseif type == "Sound" then
					local id = tonumber(Saved(ns.RANGE_SOUND_KEYS.into[slot])) or 0
					if id == 0 then id = tonumber(Saved(ns.RANGE_SOUND_KEYS.out[slot])) or 0 end
					if id ~= 0 and #names == 0 then names[1] = ns.CombatSoundName(id) end
				elseif LOOKS[look] then
					said = said or look == "yards"
					names[#names + 1] = LOOKS[look]
				end
			end
			if type == "Self" then
				for _, part in ipairs(TILES.Self) do if Saved(SELF .. part) then names[#names + 1] = LOOKS[part] end end
			end
			cell.now:SetText(table.concat(names, ", "))
			local x = -36 - (#names > 0 and math.ceil(cell.now:GetStringWidth()) + 8 or 0)
			for i = count, 1, -1 do
				cell.icons[i]:ClearAllPoints()
				cell.icons[i]:SetPoint("RIGHT", cell, "RIGHT", x, 0)
				x = x - 30
			end
			for i = count + 1, #cell.icons do cell.icons[i]:Hide() end
		end
		function home.fit()
			local n = 0
			for _, type in ipairs(places) do
				local cell = cells[type]
				local on = PlaceIsOn(type)
				cell:SetShown(on)
				if on then
					cell:ClearAllPoints()
					cell:SetPoint("TOPLEFT", 0, -n * CELL_H)
					cell.line:SetShown(n > 0)
					DrawCell(type, cell)
					n = n + 1
				end
			end
			return math.max(1, n) * CELL_H
		end
		local adds = P.Card({ when = Home, bare = true, gap = 10 }):Part(CreateFrame("Frame", nil, content))
		adds:SetParent(adds.list.host)
		adds.buttons = {}
		for _, type in ipairs(places) do
			local button = TextButton(adds, 60, function()
				if not P.On() then return end
				SetPlace(type, true)
				P.Touched()
				Go(type)
			end)
			button.words:SetText("+ " .. NAME[type])
			button:SetSize(math.ceil(button.words:GetStringWidth()) + 24, 28)
			adds.buttons[type] = button
		end
		function adds.fit()
			local x, y = 0, 0
			for _, type in ipairs(places) do
				local button, on = adds.buttons[type], PlaceIsOn(type)
				button:SetShown(not on)
				if not on then
					if x > 0 and x + button:GetWidth() > INNER then x, y = 0, y + 34 end
					button:ClearAllPoints()
					button:SetPoint("TOPLEFT", x, -y)
					x = x + button:GetWidth() + 6
				end
				for _, stand in ipairs(stands[type] or {}) do stand:SetAllPoints(on and cells[type] or button) end
			end
			return y + 34
		end

		-- A place: its rows in a strip ----------------------------------------------------------------------------------------
		local function HasStrip() return InLooks() and #picks > 0 and view ~= "Self" and (view ~= "Sound" or #Rows("Sound") > 1) end
		local strip = P.Card({ when = HasStrip, bare = true, gap = 0 }):Part(CreateFrame("Frame", nil, content))
		strip:SetParent(strip.list.host)
		strip.buttons = {}
		-- The first look a new row can have: the icon where there is one, else one no row has.
		local function FreeLook(type)
			if type ~= "Click" and TILES[type] and TILES[type][1] == "spell" then return "spell" end
			local held = {}
			for _, each in ipairs(LookRows(type)) do held[Kind(type, Look(each))] = true end
			for _, look in ipairs(TILES[type] or {}) do if not held[Kind(type, look)] then return look end end
		end
		local function CanAdd()
			if view == "Self" or view == "Sound" or not picks[1] or not FreeLook(view) or Look(picks[1]) == "none" then return false end
			return #Rows(view) < math.min(6, #ns.RANGE_SLOTS_OF[view]) and #ns.RangeRowList() < ns.RANGE_MAX_ROWS
		end
		-- A row's Show in, its ticks, rule and Always, given to another.
		local SHOW_LISTS = { "calmShow", "quietShow", "camShow", "rowFollow", "frameRules", "rowHiddenAlpha" }
		for _, column in ipairs(ns.FRAME_COLUMNS) do if column[3] ~= "cineShow" then SHOW_LISTS[#SHOW_LISTS + 1] = column[3] end end
		local function SameShow(a, b)
			local db, rowA, rowB = DB(), ns.RANGE_PLACE_ROW[a], ns.RANGE_PLACE_ROW[b]
			if Saved("rangePlaceAlways" .. a) ~= Saved("rangePlaceAlways" .. b) then return false end
			for _, name in ipairs(SHOW_LISTS) do
				local list = db[name]
				if _G.type(list) == "table" and (list[rowA] or false) ~= (list[rowB] or false) then return false end
			end
			return true
		end
		local function CopyShow(from, to)
			local db, rowA, rowB = DB(), ns.RANGE_PLACE_ROW[from], ns.RANGE_PLACE_ROW[to]
			db["rangePlaceAlways" .. to] = Saved("rangePlaceAlways" .. from)
			for _, name in ipairs(SHOW_LISTS) do
				local list = db[name]
				if _G.type(list) == "table" and list[rowA] ~= list[rowB] then list[rowB] = list[rowA] end
			end
		end
		-- (A new icon: another spell, all else as the first picked icon.)
		local function Add()
			if not (P.On() and CanAdd()) then return end
			local type, look, like = view, FreeLook(view), nil
			for _, each in ipairs(picks) do if not like and Look(each) == "spell" then like = each end end
			local taken, spell = {}, nil
			for _, each in ipairs(LookRows(type)) do taken[ns.RangeHintChosenSpell(each) or 0] = true end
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
			if like and look == "spell" then
				db["rangePlaceWhen" .. new] = Saved("rangePlaceWhen" .. like)
				local keep = ns.RANGE_KEEP_KEY
				if keep[new] and keep[like] then db[keep[new]] = Saved(keep[like]) end
				db[ns.RANGE_ICON_LOOK_KEY[new]] = Saved(ns.RANGE_ICON_LOOK_KEY[like])
				db[ns.RangePressKey(new)] = Saved(ns.RangePressKey(like))
				CopyShow(like, new)
			end
			picks = { new }
			P.Touched()
			Settle()
		end
		local function Remove(which)
			if not P.On() then return end
			local gone = which and { which } or picks
			if #gone >= #LookRows(view) then return end
			for _, slot in ipairs(gone) do ns.RangeRowRemove(slot) end
			picks = { LookRows(view)[1] }
			P.Touched()
			Settle()
		end
		local all = CreateFrame("Button", nil, strip)
		all:SetHeight(38)
		all.words = Words(all, "GameFontHighlightSmall", "CENTER")
		all.words:SetText(L["All"])
		all:SetWidth(math.max(40, math.ceil(all.words:GetStringWidth()) + 24))
		all:SetPoint("LEFT", 0, 0)
		Lit(all)
		all:SetScript("OnClick", PickAll)
		local plus = CreateFrame("Button", nil, strip)
		plus:SetSize(38, 38)
		ns.CardBox(plus, C.GROUND, C.EDGE, 8)
		Words(plus, "GameFontNormalLarge", "CENTER"):SetText("+")
		Lit(plus)
		plus:SetScript("OnClick", Add)
		kit.Tooltip(plus, L["Add another spell here."])
		local remove = CreateFrame("Button", nil, strip)
		remove.words = Words(remove, "GameFontHighlightSmall", "CENTER")
		remove.words:SetText(L["Remove"])
		remove.words:SetTextColor(0.62, 0.62, 0.65)
		remove:SetSize(math.ceil(remove.words:GetStringWidth()) + 16, 26)
		remove:SetPoint("RIGHT", 0, 0)
		Lit(remove)
		remove:SetScript("OnClick", function() Remove() end)
		local who = Words(strip, "GameFontNormal", "LEFT")
		who:SetJustifyH("LEFT")
		strip.all, strip.remove, strip.who = all, remove, who
		local function NameOf(slot)
			local spell = ns.RangeHintChosenSpell(slot)
			return spell and ns.RangeSpellName(spell) or L["None"]
		end
		local function StripButton(i)
			local button = CreateFrame("Button", nil, strip)
			button:SetSize(38, 38)
			button.icon = Spell(button, 30)
			button.icon:SetPoint("CENTER")
			Lit(button)
			button:SetScript("OnClick", function()
				if not OnPosition() then Pick(button.slot, IsControlKeyDown() or IsShiftKeyDown()) end
			end)
			Tip(button, function()
				local look = LOOKS[Look(button.slot)]
				return NameOf(button.slot), look
			end)
			-- (Its corner: joins the picked, or leaves them.)
			local tick = CreateFrame("Button", nil, button)
			tick:SetSize(18, 18)
			tick:SetPoint("CENTER", button, "TOPRIGHT", -2, -2)
			tick:SetFrameLevel(button:GetFrameLevel() + 3)
			tick.edge, tick.fill = tick:CreateTexture(nil, "BACKGROUND"), tick:CreateTexture(nil, "BORDER")
			tick.edge:SetTexture(ns.HELP_DISC)
			tick.edge:SetSize(16, 16)
			tick.edge:SetPoint("CENTER")
			tick.fill:SetTexture(ns.HELP_DISC)
			tick.fill:SetSize(14, 14)
			tick.fill:SetPoint("CENTER")
			tick.check = tick:CreateTexture(nil, "ARTWORK")
			tick.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
			tick.check:SetDesaturated(true)
			tick.check:SetVertexColor(0, 0, 0)
			tick.check:SetSize(16, 16)
			tick.check:SetPoint("CENTER")
			tick:SetScript("OnClick", function() Pick(button.slot, true) end)
			Tip(tick, function() return IsPicked(button.slot) and L["Leave it out"] or L["Pick it too"] end)
			button.tick = tick
			strip.buttons[i] = button
			return button
		end
		function strip.fit()
			local list = LookRows(view)
			local several, position = #list > 1, OnPosition()
			local every = position or #picks == #list
			all:SetShown(several)
			ns.CardBox(all, every and C.PICK or C.RAISED, every and C.PICK_EDGE or C.EDGE, 8)
			all.words:SetTextColor(every and 1 or 0.74, every and 0.82 or 0.74, every and 0 or 0.76)
			local x = several and all:GetWidth() + 8 or 0
			for i, slot in ipairs(list) do
				local button = strip.buttons[i] or StripButton(i)
				local on = position or IsPicked(slot)
				button.slot = slot
				button.icon:SetTexture(ns.RangeSpellTexture(ns.RangeHintChosenSpell(slot)))
				button.icon:SetAlpha(on and 1 or 0.5)
				ns.CardBox(button, on and C.PICK or C.RAISED, on and C.PICK_EDGE or C.EDGE, 8)
				button.tick:SetShown(several and not position)
				button.tick.edge:SetVertexColor(on and 1 or 0.45, on and 0.82 or 0.45, on and 0 or 0.48)
				button.tick.fill:SetVertexColor(on and 1 or 0.16, on and 0.82 or 0.16, on and 0 or 0.18)
				button.tick.check:SetShown(on)
				button:ClearAllPoints()
				button:SetPoint("LEFT", x, 0)
				button:Show()
				x = x + 46
			end
			for i = #list + 1, #strip.buttons do strip.buttons[i]:Hide() end
			local can = CanAdd()
			plus:SetShown(can)
			plus:ClearAllPoints()
			plus:SetPoint("LEFT", x, 0)
			if can then x = x + 46 end
			local fewer = several and not every
			remove:SetShown(fewer)
			who:SetText(position and "" or #picks == 1 and NameOf(picks[1]) or (Icons() and L["%d icons"] or L["%d picked"]):format(#picks))
			who:ClearAllPoints()
			who:SetPoint("LEFT", strip, "LEFT", x + 4, 0)
			who:SetWidth(math.max(1, INNER - x - 8 - (fewer and remove:GetWidth() + 6 or 0)))
			return 39
		end

		-- Its tabs -------------------------------------------------------------------------------------------------------------
		local TAB = { Look = L["Look"], Spell = L["Spell"], Position = L["Position"] }
		local tabs = P.Card({ when = function() return InLooks() and #Tabs() > 1 end, bare = true, gap = 0 }):Part(CreateFrame("Frame", nil, content))
		tabs:SetParent(tabs.list.host)
		tabs.buttons = {}
		local well = CreateFrame("Frame", nil, tabs)
		well:SetPoint("TOPLEFT")
		well:SetPoint("TOPRIGHT")
		well:SetHeight(30)
		ns.CardBox(well, C.GROUND, C.EDGE, 8)
		for _, id in ipairs({ "Look", "Spell", "Position" }) do
			local button = CreateFrame("Button", nil, well)
			button:SetHeight(26)
			button:SetFrameLevel(well:GetFrameLevel() + 2)
			button.words = Words(button, "GameFontHighlight", "CENTER")
			button.words:SetText(TAB[id])
			Lit(button)
			button:SetScript("OnClick", function() SetTab(id) end)
			tabs.buttons[id] = button
		end
		function tabs.fit()
			local list = Tabs()
			local now = tab == "Position" and not OnPosition() and "Look" or tab
			for _, button in pairs(tabs.buttons) do button:Hide() end
			local width = (INNER - 4) / #list
			for i, id in ipairs(list) do
				local button, on = tabs.buttons[id], id == now
				button:SetWidth(width)
				button:ClearAllPoints()
				button:SetPoint("LEFT", well, "LEFT", 2 + (i - 1) * width, 0)
				ns.CardBox(button, on and C.PICK or { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, 7)
				button.words:SetTextColor(on and 1 or 0.62, on and 0.82 or 0.62, on and 0 or 0.64)
				button:Show()
			end
			return 30
		end
		local function OnLook() return InLooks() and view ~= "Sound" and (tab == "Look" or tab == "Position" and not HasPosition()) end
		local function OnSpell() return view == "Sound" or MoreOpen() or InLooks() and tab == "Spell" and #picks > 0 end
		-- A card of one tab: a search's match opens it (a place that's open and has it, else Under you).
		local function TabCard(id, when)
			local card = P.Card({ when = when, gap = 4 })
			card.frame.searchAlways = true
			function card.frame.openSection()
				if not InPlace() or view == "Sound" and id ~= "Spell" or id == "Position" and not HasPosition() then return Go("You", nil, id) end
				if MoreOpen() and id ~= "Look" then return end -- (the distance's has it)
				if group ~= "Looks" and #LookRows(view) > 0 then
					group = "Looks"
					picks = LookRows(view)
				end
				if tab ~= id or not InLooks() then SetTab(id) end
			end
			return card
		end

		-- Look: the looks as small tiles, then what the picked one has -----------------------------------------------------------
		local card = TabCard("Look", function() return OnLook() and not deep end)
		local tiles = card:Part(CreateFrame("Frame", nil, card.frame))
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
				if #picks == 0 then -- (the first, beside a distance)
					local new = ns.RangeRowAdd(view)
					if not new then return end
					picks = { new }
				end
				for _, slot in ipairs(picks) do
					db[CHOICE[slot]] = look
					local whenKey = "rangePlaceWhen" .. slot
					if look == "claws" then db[whenKey] = "pressin"
					elseif NO_ALWAYS[look] and Saved(whenKey) == "always" then db[whenKey] = "out" end
				end
			end
			P.Touched()
			Settle()
		end
		local TILE_H, TILE_GAP = 50, 5
		local function Tile(n)
			local tile = CreateFrame("Button", nil, tiles)
			tile.scene = ns.MakeRangeLookScene(tile)
			tile.scene:SetScale(0.78)
			tile.scene:SetPoint("TOP", tile, "TOP", 0, -3 / 0.78)
			tile.words = Words(tile, "GameFontHighlightSmall", "BOTTOM", 0)
			tile.words:ClearAllPoints()
			tile.words:SetPoint("BOTTOM", 0, 5)
			tile.font = { tile.words:GetFont() }
			Lit(tile)
			tile:SetScript("OnClick", function() if not tile.other then PickLook(tile.look) end end)
			Tip(tile, function() return LOOKS[tile.look], tile.tip end)
			tiles.buttons[n] = tile
			return tile
		end
		function tiles.fit()
			local list = {}
			for _, look in ipairs(TILES[view] or {}) do list[#list + 1] = look end
			-- One row of them; two where a name wouldn't fit under its picture, even in smaller letters (Russian's Distance).
			local function Wide(count) return math.min(104, (INNER - 16 - (count - 1) * TILE_GAP) / math.max(1, count)) end
			local across, rows = #list, 1
			local measure = tiles.measure or Words(tiles, "GameFontHighlightSmall", "BOTTOM", 0)
			tiles.measure = measure
			local font, size, flags = measure:GetFont()
			if not tiles.small then tiles.small = size and size - 2 end
			if font and tiles.small then measure:SetFont(font, tiles.small, flags or "") end
			for _, look in ipairs(list) do
				measure:SetText(SHORT[look] or LOOKS[look])
				if measure:GetStringWidth() > Wide(#list) - 2 then across, rows = math.ceil(#list / 2), 2 end
			end
			measure:Hide()
			local width = Wide(across)
			local now, slot = PickedLook(), picks[1] or view
			for n, look in ipairs(list) do
				local tile = tiles.buttons[n] or Tile(n)
				tile.look, tile.other = look, nil
				if view ~= "Self" then
					if #picks > 1 and look ~= "spell" then tile.other = "several" end
					for _, each in ipairs(not MARKS[look] and not tile.other and LookRows(view) or {}) do
						if not IsPicked(each) and Kind(view, Look(each)) == Kind(view, look) then tile.other = each break end
					end
				end
				local picked = look == now
				if view == "Self" then picked = Saved(SELF) and Saved(SELF .. look) and true or false end
				local cant = Cant(view, look)
				tile.tip = tile.other == "several" and L["One icon at a time can have this look."]
					or tile.other and L["%s has it already."]:format(NameOf(tile.other)) or cant
				tile:SetSize(width, TILE_H)
				tile:ClearAllPoints()
				tile:SetPoint("TOPLEFT", 8 + (n - 1) % across * (width + TILE_GAP), -8 - math.floor((n - 1) / across) * (TILE_H + TILE_GAP))
				ns.CardBox(tile, picked and C.PICK or C.GROUND, picked and C.PICK_EDGE or { 0, 0, 0, 0 }, 8)
				-- (A long name in smaller letters, then cut: the tooltip has it whole.)
				tile.words:SetWidth(0)
				if tile.font[1] then tile.words:SetFont(tile.font[1], tile.font[2], tile.font[3] or "") end
				tile.words:SetText(SHORT[look] or LOOKS[look])
				if tile.font[1] and tile.words:GetStringWidth() > width - 4 then tile.words:SetFont(tile.font[1], tile.font[2] - 2, tile.font[3] or "") end
				if tile.words:GetStringWidth() > width - 2 then tile.words:SetWidth(width - 2) end
				tile.words:SetTextColor(picked and 1 or 0.72, picked and 0.82 or 0.72, picked and 0 or 0.74)
				tile.scene:SetShown(DrawScene(tile.scene, slot, look) ~= false)
				tile:SetAlpha((tile.other or cant) and 0.35 or 1)
				tile:Show()
			end
			for i = #list + 1, #tiles.buttons do tiles.buttons[i]:Hide() end
			return rows * (TILE_H + TILE_GAP) - TILE_GAP + 16
		end

		-- (Its icon switched off on the old Look page, only its words left: the way back on. There for those players only.)
		local MARK_ON = "tabOn:" .. ns.RANGE_STYLE_TABS .. ":1"
		local markOff
		local function HasMarkRow() return view == "You" and Icons() and IsPicked(ns.RangeLookHolder("rangeLookSpell") or "") end
		card:Line(L["Icon"], { when = function()
				if ns.db and ns.db[MARK_ON] == false then markOff = true end
				return markOff and HasMarkRow() or false
			end, switch = { get = function() return DB()[MARK_ON] ~= false end,
				set = function(value) if value then DB()[MARK_ON] = nil else DB()[MARK_ON] = false end end } })

		-- A look's own settings, from its fine settings' list (Style/Studio/Frames/RangeLooks.lua).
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
		local function StyleNow() -- (the one style of the picked, or nil)
			if not InPlace() or view == "Sound" then return nil end
			local id, mixed = Common(StyleOf)
			return not mixed and id or nil
		end
		card:Line(L["Art"], { at = true, when = function() return ArtKey(StyleNow()) ~= nil end, button = Drop(
			One(function() local key = ArtKey(StyleNow()) return key and Saved(key) end),
			function(value) local key = ArtKey(StyleNow()) if key then DB()[key] = value end end,
			function()
				local key = ArtKey(StyleNow())
				for _, prop in ipairs(key and PropsOf(StyleNow()) or {}) do if prop.key == key then return Options(prop) end end
				return {}
			end) })

		-- An icon's.
		MixedSlider(card, L["Size"], { key = "rangeHintScale", min = 50, max = 300, step = 5, scale = 100,
			get = function() if Icons() then return Icon("scale") end return 1, false end,
			set = function(value) if Icons() then SetIcon("scale", value) end end }, Icons)
		local function Seg(label, name, key, choices)
			local function Now()
				if not Icons() then return nil end
				local value, mixed = Icon(name)
				if mixed then return nil end
				return value
			end
			card:Line(label, { when = Icons, value = function() return Icons() and Now() == nil and L["Mixed"] or "" end,
				picks = { key = key, get = Now, set = function(value) if P.On() then SetIcon(name, value) end end, choices = choices } })
		end
		Seg(L["Border"], "border", "rangeHintBorder", { { "none", L["None"] }, { "thin", L["Thin"], L["A thin dark line round it."] },
			{ "mark", L["Color"], L["A line in its range color."] } })
		Seg(L["Background"], "back", "rangeHintBack", { { "none", L["None"] }, { "panel", L["Panel"], L["A flat panel in your theme's color."] },
			{ "pill", L["Shadow"], L["A soft dark shape behind it."] } })
		-- What the icon shows, each on or off by a click.
		local shows = card:Line(L["Shows"], { at = true, when = Icons, value = function()
			for _, chip in ipairs(card.shows and card.shows.chips or {}) do
				if Icons() and chip.Fits() and select(2, chip.Get()) then return L["Mixed"] end
			end
			return ""
		end })
		shows.chips = {}
		card.shows = shows
		for i, each in ipairs({ { "cooldown", L["Cooldown"], L["The spell's cooldown on the icon."], "rangeHintCooldown" },
			{ "red", L["Red when far"], L["The icon turns red while your target is out of range, as your action bars' do."], "rangeHintRed" },
			{ "flash", L["Flash in range"], L["The icon glows for a moment as your target comes into range."], "rangeIconYouFlash" } }) do
			local name = each[1]
			local chip = CreateFrame("Button", nil, shows)
			chip.words = Words(chip, "GameFontHighlightSmall", "CENTER")
			chip.words:SetText(each[2])
			chip:SetSize(math.ceil(chip.words:GetStringWidth()) + 20, 24)
			chip:SetFrameLevel(shows:GetFrameLevel() + 2)
			Lit(chip)
			kit.Tooltip(chip, each[3])
			chip.settingKey, chip.searchLabel, chip.searchEdges = each[4], each[2], shows.edges
			function chip.Get() return Icon(name) end
			-- (The glow: only with an icon picked that shows in range. The rest never glow, Visions/RangeMarks.lua.)
			function chip.Fits()
				if name ~= "flash" then return true end
				for _, slot in ipairs(picks) do if ns.RangeIconGlows(Saved("rangePlaceWhen" .. slot)) then return true end end
				return false
			end
			function chip:Refresh()
				if not Icons() then return end
				local on, mixed = Icon(name)
				on = on and not mixed
				ns.CardBox(self, on and C.PICK or C.GROUND, (on or mixed) and C.PICK_EDGE or C.EDGE, 7)
				self.words:SetTextColor(on and 1 or 0.62, on and 0.82 or 0.62, on and 0 or 0.64)
			end
			chip:SetScript("OnClick", function()
				if not (P.On() and Icons()) then return end
				local on, mixed = Icon(name)
				SetIcon(name, mixed or not on)
				Touched()
			end)
			kit.AddControl(chip)
			shows.chips[i] = chip
		end
		function shows.fit()
			local x, y = AT, 0
			for _, chip in ipairs(shows.chips) do
				chip:Refresh()
				chip:SetShown(chip.Fits())
				if chip:IsShown() then
					if x > AT and x + chip:GetWidth() > INNER - 70 then x, y = AT, y + 28 end
					chip:ClearAllPoints()
					chip:SetPoint("TOPLEFT", x, -6 - y)
					x = x + chip:GetWidth() + 6
				end
			end
			return 36 + y
		end

		-- Colors: dots, then any color. get: gives r, g, b, "art" or nil (they differ); set(r, g, b); art: whether it has its own.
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
				Words(any, "GameFontHighlightSmall", "CENTER"):SetText("+")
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
		-- (Shown the whole time, both colors count; else only the one it's up in.)
		local function Both()
			for _, slot in ipairs(picks) do
				local when = Saved("rangePlaceWhen" .. slot)
				if when == "always" or when == "any" then return true end
			end
			return false
		end
		-- (inside: true, false, or nil: the one its look is up in.)
		local function RowDots(inside)
			local function Inside()
				if inside == nil then return InsideOnly(picks[1]) end
				return inside
			end
			return Dots(function()
				local keys = #picks == 1 and ColorKeys(picks[1])
				if keys then return ColorOf(picks[1], keys, Inside()) end
			end, function(r, g, b)
				local keys = #picks == 1 and ColorKeys(picks[1])
				if keys then SetColor(picks[1], keys, Inside(), r, g, b) end
			end, function()
				local keys = #picks == 1 and not Inside() and ColorKeys(picks[1])
				return keys and keys.tint ~= nil or false
			end)
		end
		local function Colored() return InPlace() and view ~= "Self" and view ~= "Sound" and #picks == 1 and ColorKeys(picks[1]) ~= nil end
		card:Line(L["Color"], { at = true, when = function() return Colored() and not Both() end, button = RowDots() })
		card:Line(L["Out of range color"], { at = true, when = function() return Colored() and Both() end, button = RowDots(false) })
		card:Line(L["In range color"], { at = true, when = function() return Colored() and Both() and ColorKeys(picks[1]).inR ~= nil end,
			button = RowDots(true) })

		-- Fine tuning: the rest of a look, a page of its own --------------------------------------------------------------------
		local fine = {} -- ([look] = its lines are made)
		local function FineCount(id) -- (whether a look has any)
			local p = "rangeLook" .. id
			for _, prop in ipairs(PropsOf(id)) do
				local key = prop.key
				if key ~= p .. "Own" and key ~= p .. "Art" and key ~= p .. "Tint" and key ~= p .. "Size" and prop.kind ~= "swatch" then return true end
			end
			return false
		end
		local function HasFine()
			if Icons() then return true end
			local id = StyleNow()
			return id ~= nil and (FineCount(id) or Colored())
		end
		local fineLine = card:Line(L["Fine tuning"], { go = function() SetDeep(true) end, when = HasFine })
		local deepCard = TabCard("Look", function() return OnLook() and deep end)
		function deepCard.frame.openSection()
			if not (OnLook() and HasFine()) then Go("You") end
			if not deep then SetDeep(true) end
		end
		local up = deepCard:Part(CreateFrame("Button", nil, deepCard.frame))
		Lit(up)
		Words(up, "GameFontNormal", "LEFT", 12):SetText("<")
		Words(up, "GameFontNormal", "LEFT", 28):SetText(L["Fine tuning"])
		up:SetScript("OnClick", function() SetDeep(false) end)
		function up.fit() return 34 end
		local function FineSlider(label, name, key, min, max, step, scale, fmt, tip, when)
			MixedSlider(deepCard, label, { key = key, min = min, max = max, step = step, scale = scale, fmt = fmt, tip = tip,
				get = function() if Icons() then return Icon(name) end return min / (scale or 1), false end,
				set = function(value) if Icons() then SetIcon(name, value) end end }, when or Icons)
		end
		local function AnyIcon(test)
			if not Icons() then return false end
			for _, slot in ipairs(picks) do if test(slot) then return true end end
			return false
		end
		local function Backed() return AnyIcon(function(slot) return ns.RangeIconSetting(slot, "back") ~= "none" end) end
		local function IconColored()
			return AnyIcon(function(slot)
				return ns.RangeIconSetting(slot, "border") == "mark" or ns.RangeIconSetting(slot, "tint")
					or (tonumber(ns.RangeIconSetting(slot, "glow")) or 0) > 0
			end)
		end
		FineSlider(L["Opacity"], "alpha", "rangeHintAlpha", 10, 100, 5, 100, nil, L["How solid the mark is once it's up."])
		FineSlider(L["Glow"], "glow", "rangeHintGlow", 0, 100, 5, 100, nil, L["A soft halo behind the mark; 0 is none."])
		MixedSwitch(deepCard, L["Round icon"], "round", L["Cuts the spell's icon round."], Icons)
		MixedSwitch(deepCard, L["Tint the icon"], "tint", L["The spell's icon in gray, colored like the mark."], Icons)
		FineSlider(L["Background opacity"], "backAlpha", "rangeHintBackAlpha", 10, 100, 5, 100, nil, L["How dark it is behind the mark."], Backed)
		FineSlider(L["Padding"], "pad", "rangeHintPad", 0, 20, 1, nil, "%d px", L["Space round the mark and its words."], Backed)
		local function IconDots(inside)
			return Dots(function()
				local r, g, b
				for i, slot in ipairs(picks) do
					local nr, ng, nb = ns.RangeHintMarkColor(ns.RangeHintChosenSpell(slot), inside, slot)
					if i == 1 then r, g, b = nr, ng, nb elseif not Same(r, g, b, nr, ng, nb) then return nil end
				end
				return r, g, b
			end, function(r, g, b)
				local pr, pg, pb = ns.RangeHintMarkColor(ns.RangeHintChosenSpell(picks[1]), inside)
				if Same(r, g, b, pr, pg, pb) then r, g, b = nil, nil, nil end -- (the page's own: it follows it again)
				ns.SetRangeIconColor(picks, inside, r, g, b)
			end)
		end
		deepCard:Line(L["Out of range color"], { at = true, when = IconColored, button = IconDots(false) })
		deepCard:Line(L["In range color"], { at = true, when = IconColored, button = IconDots(true) })
		local function ColorBy(list, shown)
		list:Line(L["Color by"], { at = true, when = shown, button = Drop(
			One(function() return Saved("rangeHintColorBy") end), function(value) DB().rangeHintColorBy = value end,
			function()
				return { { value = "custom", text = L["Custom"], tip = L["The color you pick."] },
					{ value = "theme", text = L["Theme"], tip = L["Your Style theme's accent color."] },
					{ value = "class", text = L["Class"], tip = L["Your class's color."] },
					{ value = "school", text = L["Spell school"], tip = L["Fire orange, frost blue and so on; a spell it doesn't know keeps your custom color."] } }
			end, L["Every out of range color you haven't picked yourself."], "rangeHintColorBy") })
		list:Line(L["Custom color"], { when = function()
			local by = Saved("rangeHintColorBy")
			return shown() and (by == "custom" or by == "school")
		end, colors = { { keys = { "rangeHintR", "rangeHintG", "rangeHintB" }, tip = L["Click to choose the mark's custom color."] } } })
		end
		ColorBy(deepCard, function() return IconColored() or Colored() end)
		-- A fine setting as a line.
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
				list:Line(prop.label, { at = true, when = When, button = Drop(One(function() return Saved(prop.key) end),
					function(value) DB()[prop.key] = value end, function() return Options(prop) end, prop.tip, prop.key) })
				if prop.rgb then
					list:Line(L["Custom color"], { when = function() return When() and Saved(prop.key) == prop.custom end,
						colors = { { keys = prop.rgb } } })
				end
			end
		end
		-- (Under you's first icon can have words, and moves its own way: the row's, not one icon's.)
		for _, part in ipairs(ns.Studio and ns.Studio.frames.range and ns.Studio.frames.range.parts or {}) do
			if part.id == "text" or part.id == "motion" then
				local list = deepCard:Line(part.label, { opens = true, when = HasMarkRow }).sub
				for _, group in ipairs(part.groups) do
					for _, prop in ipairs(group.props) do
						if not (_G.type(prop.key) == "string" and prop.key:find("^tabOn:")) then Fine(list, prop) end
					end
				end
			end
		end

		-- Distance, the place's other group; its More goes on with Spell's and Position's lines that are its own too. ------------
		distance = Group.MakePage({ P = P, kit = kit, content = content, at = AT, when = WHEN, colors = COLORS, same = Same, saved = Saved,
			view = function() return view end, open = InDistance, deep = DistanceDeep, slot = DistanceSlot, slots = DistanceRows,
			distance = function() return stage and stage.Distance() or 0 end, setDeep = SetDeep, settle = Settle, touched = Touched,
			tip = Tip, button = TextButton, drop = Drop, dots = Dots, colorOf = ColorOf, setColor = SetColor, colorBy = ColorBy,
			newRow = function(type)
				local new = ns.RangeRowAdd(type)
				if new then DB()[CHOICE[new]] = "yards" end
				return new
			end,
			-- (A place's other Distance rows that show when its first does: taken into it one by one.)
			others = function(type)
				local first, rest = DistanceSlot(type), {}
				for _, slot in ipairs(Rows(type)) do
					if slot ~= first and Look(slot) == "yards" and Saved("rangePlaceWhen" .. slot) == Saved("rangePlaceWhen" .. first)
						and SameShow(slot, first) then rest[#rest + 1] = slot end
				end
				return rest
			end,
			dropRow = ns.RangeRowRemove })

		-- Spell: which one, how far, when, where ------------------------------------------------------------------------------
		local spellCard = TabCard("Spell", OnSpell)
		-- (Sound: one coming in, one going out.)
		for _, each in ipairs({ { "into", L["Coming in"] }, { "out", L["Going out"] } }) do
			local which = each[1]
			spellCard:Line(each[2], { at = true, when = function() return view == "Sound" end, button = function(row)
				local pick
				local function Key(slot) return ns.RANGE_SOUND_KEYS[which][slot] or ns.RANGE_SOUND_KEYS[which].Sound end
				local function Now() return Common(function(slot) return tonumber(Saved(Key(slot))) or 0 end) end
				pick = TextButton(row, 230, function()
					if not P.On() then return end
					ns.OpenSoundPicker(Now() or 0, function(id)
						for _, slot in ipairs(picks) do DB()[Key(slot)] = id end
						if id ~= 0 then DB()[ns.RANGE_OFF_KEY.Sound] = false end
						Touched()
					end, each[2], { "Alerts", "Chimes", "Bells" })
				end)
				pick:SetPoint("LEFT", row, "LEFT", AT, 0)
				pick.Wanted = function() return true end
				function pick:Refresh()
					local id, mixed = Now()
					self.words:SetText(mixed and L["Mixed"] or (id or 0) == 0 and L["None"] or ns.CombatSoundName(id))
				end
				kit.AddControl(pick)
				return pick
			end })
		end
		local spellLine = spellCard:Line(L["Spell"], { at = true, when = function() return not InDistance() end, button = Drop(
			function() return Common(ns.RangeRowSpell) end,
			function(value) for _, slot in ipairs(picks) do ns.SetRangeRowSpell(slot, value) end end,
			function()
				local list = ns.RangeHintChoices(picks[1] or "You")
				for _, each in ipairs(list) do
					if each.yards then each.text = ("%s, %s"):format(each.text, L["%d yd"]:format(each.yards)) end
				end
				return list
			end, nil, nil, 340) })
		-- The range of the spells asked: the distances the game can check and, for one spell, its own; and back to their own.
		local function Spells()
			local list, seen = {}, {}
			for _, slot in ipairs(picks) do
				local spell = ns.RangeHintChosenSpell(slot)
				if spell and not seen[spell] then
					seen[spell] = true
					list[#list + 1] = spell
				end
			end
			return list
		end
		local function Stops(list) return #list == 1 and Y.StopsFor(list[1]) or Y.STOPS end
		local rangeLine = MixedSlider(spellCard, L["Range"], { min = 1, max = #Y.STOPS, step = 1,
			tip = L["How close counts as in range. Used wherever this spell is."],
			get = function()
				local list = Spells()
				local yards, mixed
				for i, spell in ipairs(list) do
					local each = ns.RangeStageYards(spell)
					if i == 1 then yards = each elseif each ~= yards then mixed = true end
				end
				if not yards or mixed then return 1, mixed end
				local near = Y.Nearest(yards, #list == 1 and list[1] or nil)
				for i, stop in ipairs(Stops(list)) do if stop == near then return i, false end end
				return 1, false
			end,
			set = function(value)
				local list = Spells()
				local stop = Stops(list)[math.floor(value + 0.5)]
				if not (stop and P.On()) then return end
				for _, spell in ipairs(list) do Y.Set(spell, stop ~= ns.RangeSpellReach(spell) and stop or nil) end
			end,
			fmt = function(value)
				local stops = Stops(Spells())
				return L["%d yd"]:format(stops[math.floor(value + 0.5)] or stops[1])
			end,
			changed = function() kit.Refresh() end }, function() return InLooks() and Y.Can() and #Spells() > 0 end)
		do
			local slider = rangeLine.slider
			slider.noSettingId = true -- (a spell's own distance: no one setting for /cine find)
			local auto = TextButton(rangeLine, 60, function()
				if not P.On() then return end
				for _, spell in ipairs(Spells()) do Y.Set(spell, nil) end
				Touched()
			end)
			auto.words:SetText(L["Auto"])
			auto:SetPoint("RIGHT", -12, 0)
			kit.Tooltip(auto, L["Back to the spell's own range."])
			function auto.Wanted()
				for _, spell in ipairs(Spells()) do if Y.Of(spell) ~= nil then return true end end
				return false
			end
			rangeLine.button = auto
			-- (One stop more for a spell whose own range isn't a stop already: the slider's end moves with the spell.)
			local refresh, ends = slider.Refresh, #Y.STOPS
			function slider:Refresh()
				local count = #Stops(Spells())
				if count ~= ends then
					ends = count
					self.refreshing = true -- (a value past the new end is moved by the game: not a pick)
					self:SetMinMaxValues(1, count)
					self.refreshing = false
				end
				refresh(self)
			end
		end
		local function Placed() return InPlace() and view ~= "Sound" end
		local function When() return Common(function(slot) return Saved("rangePlaceWhen" .. slot) end) end
		local whenLine = spellCard:Line(L["When"], { at = true, when = function() return Placed() and not InDistance() end, button = Drop(When,
			function(value) for _, slot in ipairs(picks) do DB()["rangePlaceWhen" .. slot] = value end end,
			function()
				local always = view ~= "Self"
				for _, slot in ipairs(picks) do always = always and not NO_ALWAYS[Look(slot)] end
				local list = {}
				for _, value in ipairs(view == "Click" and ns.RANGE_CLICK_WHEN or ns.RANGE_WHEN) do
					if value ~= "always" or always then list[#list + 1] = { value = value, text = WHEN[value] } end
				end
				return list
			end) })
		-- Which attacks count, for the two presses: a group, or the ones you light.
		local function Presses()
			if not Placed() or view == "Click" then return false end
			for _, slot in ipairs(picks) do if not ns.RANGE_PRESS_WHEN[Saved("rangePlaceWhen" .. slot)] then return false end end
			return true
		end
		spellCard:Line(L["Attacks"], { at = true, when = Presses, button = Drop(
			function()
				local picked, mixed = Common(ns.RangePressPick)
				return picked and picked:find("%d") and "own" or picked, mixed
			end,
			function(value)
				if value ~= "own" then for _, slot in ipairs(picks) do DB()[ns.RangePressKey(slot)] = value end end
			end,
			function()
				local list = { { value = "any", text = L["Any attack"] }, { value = "ranged", text = L["Ranged attacks"] },
					{ value = "melee", text = L["Melee attacks"] } }
				if picks[1] and ns.RangePressPick(picks[1]):find("%d") then list[4] = { value = "own", text = L["The ones you picked"] } end
				return list
			end) })
		local presses = spellCard:Part(CreateFrame("Frame", nil, spellCard.frame))
		presses.when, presses.buttons = Presses, {}
		function presses.fit()
			local slot = picks[1]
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
						ns.RangePressToggle(picks[1], b.id)
						for n = 2, #picks do DB()[ns.RangePressKey(picks[n])] = Saved(ns.RangePressKey(picks[1])) end
						Touched()
					end)
					Tip(b, function() return b.name end)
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
		local function Keeps()
			if not Placed() then return false end
			for _, slot in ipairs(picks) do if not ns.RANGE_KEEP_KEY[slot] then return false end end
			return true
		end
		MixedSlider(spellCard, L["Show for at least"], { key = "rangePlaceKeepYou", min = 0, max = 5, step = 0.5,
			get = function() if not Keeps() then return 0, false end return Common(function(slot) return tonumber(Saved(ns.RANGE_KEEP_KEY[slot])) or 0 end) end,
			set = function(value) if Keeps() then for _, slot in ipairs(picks) do DB()[ns.RANGE_KEEP_KEY[slot]] = value end end end,
			fmt = function(value) return ("%.1f %s"):format(value, L["sec"]) end,
			tip = L["Once it's up, it stays up at least this long, so crossing the range right after you target an enemy doesn't snap it back. Coming in, going out and a press: how long it shows."] },
			Keeps)
		-- Show in: the first picked row's; a change to it is given to the others.
		local function ShowRow(list, which, name, when, Changed)
			local always = which == "All" and "rangeAllAlways" or "rangePlaceAlways" .. which
			local host = list:ShowIn({ { key = which == "All" and ns.RANGE_ALL_ROW or ns.RANGE_PLACE_ROW[which], label = name, shownAs = L["Show in"],
				alwaysKey = always, alwaysOn = function() return Saved(always) ~= false end,
				setAlways = function(value) DB()[always] = value end,
				alwaysTip = L["Shows the whole time in CineMode, including fights and the Calm Timer after them."],
				apply = function() if Changed then Changed() end P.Touched() end } }, name)
			host.when = when
			return host
		end
		local showRows = {}
		local function EnsureShow()
			local which = picks[1]
			if not OnSpell() or not which or showRows[which] then return end
			local host
			host = ShowRow(spellCard, which, NAME[TypeOf(which)], function()
				if not OnSpell() or picks[1] ~= which then return false end
				local mixed = false
				for i = 2, #picks do mixed = mixed or not SameShow(which, picks[i]) end
				if host.mixed then host.mixed:SetShown(mixed) end
				return true
			end, function() for i = 2, #picks do CopyShow(which, picks[i]) end end)
			host.mixed = Words(host, "GameFontHighlightSmall", "TOPLEFT", 12, L["Mixed"])
			host.mixed:SetPoint("TOPLEFT", 12, -6)
			host.mixed:SetTextColor(0.565, 0.565, 0.585)
			host.mixed:Hide()
			showRows[which] = host
		end

		-- Position: the whole row's ---------------------------------------------------------------------------------------------
		local spotCard = TabCard("Position", OnPosition)
		local function Marks() return (view == "Plate" or view == "Frame") and OnPosition() end
		spotCard:Line(L["Side"], { when = Marks, picks = { get = function() return Marks() and ns.RangeSpot(view) or nil end,
			set = function(value) if P.On() and Marks() then DB()[ns.RANGE_MARK_KEYS[view].spot] = value end end,
			choices = { { "above", L["Above"] }, { "below", L["Below"] }, { "left", L["Left"] }, { "right", L["Right"] },
				{ "on", L["On it"], L["On the health bar, or on the target frame's portrait."] } } } })
		-- Pixels: a slider centered on 0, and a box with - and + (Shift: ten).
		local function Pixels(label, key, most, get, set, when)
			local line = spotCard:Line(label, { when = when, slider = { key = key, min = -most, max = most, step = 1, get = get,
				set = function(value) if P.On() then set(math.floor(value + 0.5)) end end, fmt = "%d px", box = "%d px", own = function() return 0 end,
				tip = L["Drag it in the picture too."] } })
			local slider = line.slider
			local box = slider.box
			local function Step(by)
				if not P.On() then return end
				set(math.max(-most, math.min(most, get() + by * (IsShiftKeyDown() and 10 or 1))))
				Touched()
			end
			box:SetScript("OnMouseWheel", function(_, delta) Step(delta) end)
			local function StepButton(words, by, tip)
				local button = TextButton(line, 24, function() Step(by) end)
				button.words:SetFontObject("GameFontNormal")
				button.words:SetText(words)
				kit.Tooltip(button, tip)
				return button
			end
			local less = StepButton("-", -1, L["One pixel less, ten with Shift."])
			less:SetPoint("LEFT", slider, "RIGHT", 10, 0)
			local host = box:GetParent()
			host:ClearAllPoints()
			host:SetPoint("LEFT", less, "RIGHT", 12, 0)
			local more = StepButton("+", 1, L["One pixel more, ten with Shift."])
			more:SetPoint("LEFT", box.unitLabel or box, "RIGHT", 8, 0)
			line.less, line.plus, line.box = less, more, box
			return line
		end
		local function OnYou() return view == "You" and OnPosition() end
		local _, _, halfW, halfH = ns.RangeHintPixels()
		local acrossLine = Pixels(L["Left / right"], "rangeHintX", math.max(1, math.floor(halfW)), function() return (ns.RangeHintPixels()) end,
			function(value) ns.SetRangeHintPixels(value) end, OnYou)
		local upLine = Pixels(L["Up / down"], "rangeHintY", math.max(1, math.floor(halfH)), function() return (select(2, ns.RangeHintPixels())) end,
			function(value) ns.SetRangeHintPixels(nil, value) end, OnYou)
		-- (By a side: off it. A spot of their own, dropped anywhere: off the bar's or the portrait's middle.)
		local function Off(axis)
			return function()
				if not Marks() then return 0 end
				local _, x, y = ns.RangeSpot(view)
				return axis == "X" and x or y
			end, function(value)
				if not Marks() then return end
				local keys = ns.RANGE_MARK_KEYS[view]
				DB()[keys[(ns.RangeSpot(view) == "free" and "spot" or "off") .. axis]] = value
			end
		end
		local getX, setX = Off("X")
		local offAcross = Pixels(L["Left / right"], nil, 250, getX, setX, Marks)
		local getY, setY = Off("Y")
		local offUp = Pixels(L["Up / down"], nil, 250, getY, setY, Marks)
		-- (The end of the distance that stays put as it gets longer; beside the icons it's the one by them.)
		spotCard:Line(L["Align text"], { when = function()
			if not Marks() then return false end
			local side = ns.RangeSpot(view)
			if side == "left" or side == "right" then return false end
			return InDistance()
		end, picks = { get = function() return Marks() and Saved(ns.RANGE_MARK_KEYS[view].yAlign) or nil end,
			set = function(value) if P.On() and Marks() then DB()[ns.RANGE_MARK_KEYS[view].yAlign] = value end end,
			choices = { { "left", L["Left"], L["The distance's left end stays put as it changes."] }, { "center", L["Center"] },
				{ "right", L["Right"], L["The distance's right end stays put as it changes."] } } } })
		offAcross.slider.noSettingId, offUp.slider.noSettingId = true, true -- (the open place's own setting)
		-- (These two with two icons or more in the place.)
		local function InRow()
			if not OnPosition() or InDistance() then return false end
			local count = 0
			for _, slot in ipairs(Rows(view)) do if Look(slot) == "spell" then count = count + 1 end end
			return count > 1
		end
		spotCard:Line(L["Gap"], { when = InRow, slider = { min = 0, max = 20, step = 1, fmt = "%d px",
			get = function() local keys = ns.RANGE_MARK_KEYS[view] return keys and Saved(keys.gap) or 1 end,
			set = function(value) if InRow() then DB()[ns.RANGE_MARK_KEYS[view].gap] = math.floor(value + 0.5) end end,
			tip = L["Space between two icons."] } }).slider.noSettingId = true -- (the open place's own setting)
		spotCard:Line(L["Close the gaps"], { when = InRow, switch = { tip = L["Closes the gaps so the shown icons sit centered."],
				get = function() return InPlace() and ns.RANGE_MARK_KEYS[view] and Saved(ns.RANGE_MARK_KEYS[view].close) end,
				set = function(value) DB()[ns.RANGE_MARK_KEYS[view].close] = value end } })
		local foot = spotCard:Part(CreateFrame("Frame", nil, spotCard.frame))
		foot.hair = P.Hair(foot, 10)
		local center = TextButton(foot, 60, function()
			if not P.On() then return end
			if view == "You" then ns.SetRangeHintPixels(0) else setX(0) end
			Touched()
		end)
		center.words:SetText(L["Center"])
		center:SetWidth(math.ceil(center.words:GetStringWidth()) + 24)
		center:SetPoint("LEFT", AT, 0)
		local reset = TextButton(foot, 60, function()
			if not P.On() then return end
			local db = DB()
			if view == "You" then
				db.rangeHintX, db.rangeHintY, db.rangeHintNudge = ns.DEFAULTS.rangeHintX, ns.DEFAULTS.rangeHintY, 0
			else
				local keys = ns.RANGE_MARK_KEYS[view]
				for _, name in ipairs({ "spot", "spotX", "spotY", "offX", "offY", "yAlign" }) do db[keys[name]] = ns.DEFAULTS[keys[name]] end
			end
			Touched()
		end)
		reset.words:SetText(L["Reset"])
		reset:SetWidth(math.ceil(reset.words:GetStringWidth()) + 24)
		reset:SetPoint("LEFT", center, "RIGHT", 8, 0)
		function foot.fit() return 38 end

		-- The whole page's Show in, from when it had one: there while it hides anything, for those who set it.
		local allSet = false
		ShowRow(P.Card({ when = function()
			local db = DB()
			if db and (db.rangeAllAlways == false or _G.type(db.frameRules) == "table" and db.frameRules[ns.RANGE_ALL_ROW]) then allSet = true end
			return Home() and allSet
		end, gap = 8 }), "All", L["Range Vision"])

		-- A row's Show in, a look's own settings: made the first time each is needed.
		function EnsureLines()
			if Home() then return end
			EnsureShow()
			if not OnLook() then return end
			local id = StyleNow()
			if not id or id == "SelfHighlight" or fine[id] then return end
			fine[id] = true
			local function Here() return OnLook() and StyleNow() == id end
			local p = "rangeLook" .. id
			local function Lines(list, props, here, everything)
				for _, prop in ipairs(props) do
					local key = prop.key
					local ours = not everything and (key == p .. "Own" or key == p .. "Art" or key == p .. "Tint" or prop.kind == "swatch")
						or id == "ClickRing" and key == "rangeLookClickRing"
					if not ours then
						if key == p .. "Size" and not everything then
							-- (Its size with its look, over Fine tuning.)
							Fine(card, prop, here)
							for i, line in ipairs(card.lines) do
								if line == shows then table.insert(card.lines, i + 1, table.remove(card.lines)) break end
							end
						else
							Fine(list, prop, here)
						end
					end
				end
			end
			Lines(deepCard, PropsOf(id), Here)
			-- (A line comes with a ring at the click: its settings under a name of their own.)
			if id == "Click" then Lines(deepCard:Line(L["Ring"], { opens = true, when = Here }).sub, PropsOf("ClickRing"), nil, true) end
		end

		-- Every setting is this page's: Reset page, the profiles' lists. ----------------------------------------------------
		local _, class = UnitClass("player")
		for key in pairs(ns.DEFAULTS) do
			if key:find("^range%u") and key ~= "rangeVisionAlways" then
				local spells_ = key:match("^rangeYards%a-Ranges(%u+)$") or key:match("^rangeHintSpell(%u+)$") or key:match("^rangePlaceSpell.-(%u%u%u+)$")
					or key:match("^rangePlacePress.-(%u%u%u+)$")
				-- (A Demon Hunter's end in HUNTER too: not a hunter's.)
				if not spells_ or spells_:sub(-#(class or "?")) == class and not (class == "HUNTER" and spells_:find("DEMONHUNTER$")) then kit.RecordKey(content, key) end
			end
		end
		do
			local rows = { ns.RANGE_ALL_ROW }
			for _, type in ipairs(ns.RANGE_TYPES) do
				for _, each in ipairs(ns.RANGE_SLOTS_OF[type]) do rows[#rows + 1] = ns.RANGE_PLACE_ROW[each] end
			end
			for _, each in ipairs(ns.RANGE_SLOTS_OF.Sound) do kit.RecordKey(content, "rangePlaceWhen" .. each) end -- (no control of its own: Reset's alone)
			for _, name in ipairs(SHOW_LISTS) do
				kit.RecordKey(content, name)
				for _, row in ipairs(rows) do ns.GRID_KIT.RecordRow(content, name, row) end
			end
		end

		-- Search and /cine find: each place's words by their tab, hidden over its line on home (or its button); a match opens it.
		for _, type in ipairs(places) do
			stands[type] = {}
			for _, id in ipairs({ "Look", "Spell", "Position", ns.RANGE_MARK_KEYS[type] and Y.Can() and "Distance" or nil }) do
				local stand = CreateFrame("Frame", nil, home)
				stand:SetAllPoints(cells[type])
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
				if id == "Look" then
					Word(NAME[type])
					local ids = {}
					for _, look in ipairs(TILES[type] or {}) do
						Word(LOOKS[look])
						if STYLE_ID[look] and not ids[STYLE_ID[look]] then
							ids[STYLE_ID[look]] = true
							for _, prop in ipairs(PropsOf(STYLE_ID[look])) do Word(prop.label) end
						end
					end
				elseif id == "Distance" then
					Word(L["Distance"])
				elseif id == "Spell" then
					if type == "Sound" then
						Word(L["Coming in"])
						Word(L["Going out"])
					else
						for _, value in ipairs(type == "Click" and ns.RANGE_CLICK_WHEN or ns.RANGE_WHEN) do Word(WHEN[value]) end
					end
				elseif ns.RANGE_MARK_KEYS[type] then
					Word(L["Position"])
				end
				stand.openSection = function()
					if id == "Distance" then return Go(type, nil, nil, id) end
					Go(type, nil, id, ns.RANGE_MARK_KEYS[type] and #LookRows(type) == 0 and "Distance" or nil)
				end
				stands[type][#stands[type] + 1] = stand
			end
		end
		home.list.frame.searchAlways = true

		ns.rangePage = { P = P, stage = stage, screen = screen, picture = picture, head = head, headSwitch = headSwitch, home = home, cells = cells,
			adds = adds, strip = strip, plus = plus, tabs = tabs, tiles = tiles, card = card, deepCard = deepCard, spellCard = spellCard, spotCard = spotCard,
			shows = shows, fineLine = fineLine, presses = presses, spellLine = spellLine, rangeLine = rangeLine, whenLine = whenLine,
			distance = distance, groups = groups, Group = function() return group end, acrossLine = acrossLine, upLine = upLine, offAcross = offAcross, offUp = offUp, center = center, reset = reset, back = back,
			Go = Go, Pick = Pick, PickAll = PickAll, Add = Add, Remove = Remove, PickLook = PickLook, SetTab = SetTab, SetDeep = SetDeep,
			Picks = function() return picks end, View = function() return view, picks[1], tab, deep end }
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
	if slot or look then page.Go(slot and TypeOf(slot) or "You", slot or nil) end
end
end) -- (ns.Module "visions")
