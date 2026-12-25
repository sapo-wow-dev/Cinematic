local _, ns = ...
local CreateFrame = ns.TimedFile("Style/ColorPalette.lua")

-- The named color palette (a Look panel's color rows, rows.Chips): families
-- of five shades, light to dark, each with a name of its own, and the quick
-- row's picks out of them. The families run as the rainbow does: the box
-- draws one to a column. Saved colors stay R, G, B: a color's name is found
-- by matching it here (NameOf), so an old save gets one too.
-- (2026-11-19. The quick row's first eight are the old row's colors, exactly,
-- so a color picked from it before keeps its name.)

local FAMILIES = {
	{ "Blood", { { "Rosethorn", "F4A3A3" }, { "Phoenix", "FF4D3B" }, { "Bloodfang", "C62828" },
		{ "Horde Crimson", "8E1B1B" }, { "Bloodmoon", "5A1010" } } },
	{ "Fire", { { "Sunfruit", "FFC48A" }, { "Firebloom", "FF9E1A" }, { "Ragefire", "E86A10" },
		{ "Molten Core", "A8480C" }, { "Searing Gorge", "6B2E08" } } },
	{ "Light", { { "Holy Light", "FFF1B8" }, { "Sunwell", "FFE04D" }, { "Alliance Gold", "E0A800" },
		{ "Goblin Gold", "A87A10" }, { "Bronzebeard", "6B4E0A" } } },
	{ "Fel", { { "Felspark", "D4FF7A" }, { "Felfire", "9EF01A" }, { "Fel", "5FC80A" },
		{ "Legion", "3A8A06" }, { "Shadowmoon", "1F4A04" } } },
	{ "Nature", { { "Nagrand", "C8EE9A" }, { "Elwynn", "5EE05E" }, { "Ashenvale", "4E9A2A" },
		{ "Feralas", "2E6B1C" }, { "Duskwood", "1B4012" } } },
	{ "Tide", { { "Sea Spray", "9EF0D8" }, { "Zangarmarsh", "3ECFA0" }, { "Murloc", "1A9E86" },
		{ "Vashj'ir", "0E6B66" }, { "Abyssal Maw", "08403F" } } },
	{ "Frost", { { "Winterspring", "C8EEFF" }, { "Frostbolt", "40C7EB" }, { "Northrend", "2A8AE0" },
		{ "Stormwind", "1A5AA8" }, { "Kul Tiras", "0E3566" } } },
	{ "Arcane", { { "Mana Pearl", "D5C8FF" }, { "Dalaran", "8F7DFF" }, { "Arcane", "6E48D8" },
		{ "Karazhan", "4A2C9A" }, { "Twisting Nether", "2A1858" } } },
	{ "Bloom", { { "Peacebloom", "FFC8E8" }, { "Kingsblood", "FF70D9" }, { "Netherbloom", "D63A9A" },
		{ "Bloodvine", "93216A" }, { "Nightmare Vine", "5A1240" } } },
	{ "Earth", { { "Westfall", "EAD9B0" }, { "Tanaris", "C8A86A" }, { "Kodo Hide", "8E6A3A" },
		{ "Durotar", "5E4224" }, { "Deepholm", "3A2814" } } },
	{ "Stone", { { "Elune", "FFFFFF" }, { "Mithril", "BDBDB8" }, { "Ironforge", "808080" },
		{ "Thorium", "4A4A4E" }, { "Blackrock", "1E1E22" } } },
}

local QUICK = { "Phoenix", "Firebloom", "Sunwell", "Elwynn", "Felfire", "Zangarmarsh", "Frostbolt", "Dalaran",
	"Kingsblood", "Elune" }

local palette = { families = {}, quick = {}, byName = {} }
for _, family in ipairs(FAMILIES) do
	local shades = {}
	for i, each in ipairs(family[2]) do
		local hex = each[2]
		local color = {
			name = each[1], hex = hex, darkest = i == #family[2],
			tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255,
		}
		shades[i] = color
		palette.byName[color.name] = color
	end
	palette.families[#palette.families + 1] = { name = family[1], shades = shades }
end
for i, name in ipairs(QUICK) do palette.quick[i] = palette.byName[name] end

local function Near(color, r, g, b)
	return math.abs(color[1] - r) < 0.01 and math.abs(color[2] - g) < 0.01 and math.abs(color[3] - b) < 0.01
end
palette.Near = Near

-- The palette color this is (within a hundredth each way), or nil.
function palette.Find(r, g, b)
	if not (r and g and b) then return nil end
	for _, family in ipairs(palette.families) do
		for _, color in ipairs(family.shades) do
			if Near(color, r, g, b) then return color end
		end
	end
end

-- Its name to show: the palette's (translated), else "Custom #RRGGBB".
function palette.NameOf(r, g, b)
	local color = palette.Find(r, g, b)
	if color then return ns.L[color.name] end
	local function Byte(v) return math.max(0, math.min(255, math.floor((v or 0) * 255 + 0.5))) end
	return ns.L["Custom %s"]:format(("#%02X%02X%02X"):format(Byte(r), Byte(g), Byte(b)))
end

-- The last colors picked on any color row (newest first, up to 8), kept in
-- the saved settings as { r, g, b } each.
local RECENT_MAX = 8
function palette.Recent()
	local db = ns.GetDB()
	local list = db and db.colorRecent
	return type(list) == "table" and list or {}
end
function palette.Remember(r, g, b)
	local db = ns.GetDB()
	if not (db and r and g and b) then return end
	local list = { { r, g, b } }
	for _, each in ipairs(palette.Recent()) do
		if type(each) == "table" and #list < RECENT_MAX and not Near(each, r, g, b) then list[#list + 1] = each end
	end
	db.colorRecent = list
end

-- The palette's frames (StylePages' edges and fonts, read when built).
local function Gold(edges, on) ns.DressStyleEdges(edges, on and 2 or 1, on and 1 or 0, on and 0.82 or 0, 0, 1) end
palette.Gold = Gold
local function TipOn(frame, text)
	if not text then return end
	GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
	GameTooltip:SetText(text, 1, 1, 1, 1, true)
	GameTooltip:Show()
end
palette.TipOn = TipOn

-- A chip: a square of a color, edged. hover(chip, color or nil) as it's
-- pointed at and left; pick(r, g, b) on a click.
function palette.Chip(parent, size, hover, pick)
	local chip = CreateFrame("Button", nil, parent)
	chip:SetSize(size, size)
	chip.swatch = chip:CreateTexture(nil, "ARTWORK")
	chip.swatch:SetPoint("TOPLEFT", 2, -2)
	chip.swatch:SetPoint("BOTTOMRIGHT", -2, 2)
	chip.edges = ns.MakeStyleEdges(chip)
	chip:SetScript("OnEnter", function(self) hover(self, self.color) end)
	chip:SetScript("OnLeave", function(self)
		hover(self, nil)
		GameTooltip:Hide()
	end)
	chip:SetScript("OnClick", function(self)
		local c = self.color
		if c then pick(c[1], c[2], c[3]) end
	end)
	return chip
end
function palette.Dress(chip, color)
	chip.color = color
	chip.swatch:SetColorTexture(color[1], color[2], color[3], 1)
end

-- A dot (the box's): a round button, its color a disc in a disc, the back one
-- a thin rim round the dark ones, so they stand off the box. Wider as it's
-- pointed at, unless it's the one ringed.
local DISC = "Interface\\CharacterFrame\\TempPortraitAlphaMask" -- (a white disc every client has)
local STEP, DOT, DOT_OVER, RING = 28, 20, 24, 28
local PAD, HEAD = 16, 24
local GROUND, EDGE, RIM = { 0.11, 0.11, 0.12 }, { 0.24, 0.24, 0.26 }, { 0.34, 0.34, 0.36 }
local function Disc(parent, layer, size, color)
	local disc = parent:CreateTexture(nil, layer)
	disc:SetTexture(DISC)
	disc:SetSize(size, size)
	disc:SetPoint("CENTER")
	if color then disc:SetVertexColor(color[1], color[2], color[3]) end
	return disc
end
local function SizeDot(dot, size)
	local inner = dot.rimmed and size - 2 or size
	dot.rim:SetSize(size, size)
	dot.swatch:SetSize(inner, inner)
end
local function DressDot(dot, color)
	dot.color = color
	dot.rimmed = 0.3 * color[1] + 0.59 * color[2] + 0.11 * color[3] < 0.2 or color.darkest or false
	dot.rim:SetShown(dot.rimmed)
	dot.swatch:SetVertexColor(color[1], color[2], color[3])
	SizeDot(dot, DOT)
end
local function Dot(parent, hover, pick)
	local dot = CreateFrame("Button", nil, parent)
	dot:SetSize(STEP, STEP)
	dot.rim = Disc(dot, "BORDER", DOT, RIM)
	dot.swatch = Disc(dot, "ARTWORK", DOT)
	dot:SetScript("OnEnter", function(self)
		if not self.ringed then SizeDot(self, DOT_OVER) end
		hover(self.color)
	end)
	dot:SetScript("OnLeave", function(self)
		SizeDot(self, DOT)
		hover(nil)
	end)
	dot:SetScript("OnClick", function(self)
		local c = self.color
		if c then pick(c[1], c[2], c[3]) end
	end)
	return dot
end

-- The box: the color pointed at (else the one now) as a big dot with its name
-- and code, every family's shades as dots, a column each, then your recent
-- colors and a + . now() gives the color now; pick(r, g, b) sets one; custom()
-- opens the color wheel. The one it is has a gold ring.
-- box:Refresh(), box:ShowName(color), box.buttons (to grey together).
-- (2026-12-25: was 480 wide, every color's name beside a square.)
palette.BOX_W = PAD * 2 + STEP * #palette.families
function palette.MakeBox(parent, now, pick, custom)
	local box = CreateFrame("Frame", nil, parent)
	box:SetWidth(palette.BOX_W)
	box.buttons = {}
	if ns.RoundBox then
		ns.RoundBox(box, GROUND, EDGE, 10)
	else -- (Style left out: its round art isn't loaded.)
		local back = box:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(GROUND[1], GROUND[2], GROUND[3], 1)
		ns.DressStyleEdges(ns.MakeStyleEdges(box), 1, EDGE[1], EDGE[2], EDGE[3], 1)
	end
	local head = CreateFrame("Frame", nil, box)
	head:SetSize(HEAD, HEAD)
	head:SetPoint("TOPLEFT", PAD, -14)
	Disc(head, "BORDER", HEAD, RIM)
	local big = Disc(head, "ARTWORK", HEAD - 2)
	local code = head:CreateFontString(nil, "OVERLAY", ns.LOOK_DIM)
	code:SetPoint("RIGHT", box, "TOPRIGHT", -PAD, -14 - HEAD / 2)
	local nameLine = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	nameLine:SetPoint("LEFT", head, "RIGHT", 10, 0)
	nameLine:SetPoint("RIGHT", code, "LEFT", -8, 0)
	nameLine:SetJustifyH("LEFT")
	nameLine:SetWordWrap(false)
	box.nameLine = nameLine
	function box.ShowName(_, color)
		local r, g, b
		if color then r, g, b = color[1], color[2], color[3] else r, g, b = now() end
		local named = palette.Find(r, g, b)
		big:SetVertexColor(r, g, b)
		nameLine:SetText(palette.NameOf(r, g, b)) -- (one of your own: its code's in its name)
		code:SetText(named and "#" .. named.hex or "")
	end
	local function Hover(color) box:ShowName(color) end
	local function AddDot()
		local dot = Dot(box, Hover, pick)
		box.buttons[#box.buttons + 1] = dot
		return dot
	end
	-- (A ring: one for the shades, one for the recent row, moved to the dot it's
	-- on. The box's own textures, so always under the dots, its children.)
	local function MakeRing()
		local ring = { gold = Disc(box, "ARTWORK", RING, { 1, 0.82, 0 }), gap = Disc(box, "OVERLAY", RING - 4, GROUND) }
		ring.gold:Hide()
		ring.gap:Hide()
		return ring
	end
	local function PutRing(ring, dot)
		if ring.dot == dot then return end
		if ring.dot then ring.dot.ringed = nil end
		ring.dot = dot
		ring.gold:SetShown(dot ~= nil)
		ring.gap:SetShown(dot ~= nil)
		if dot then
			dot.ringed = true
			SizeDot(dot, DOT)
			ring.gold:SetPoint("CENTER", dot)
			ring.gap:SetPoint("CENTER", dot)
		end
	end
	local shadeRing, recentRing = MakeRing(), MakeRing()
	box.shadeRing, box.recentRing, box.recent = shadeRing, recentRing, {}

	local y = -14 - HEAD - 12
	local cells = {} -- (by color)
	box.cells = cells
	local shades = #palette.families[1].shades
	for i = 1, shades do
		for column, family in ipairs(palette.families) do
			local color = family.shades[i]
			local cell = AddDot()
			cell:SetPoint("TOPLEFT", PAD + (column - 1) * STEP, y)
			DressDot(cell, color)
			cells[color] = cell
		end
		y = y - STEP
	end
	y = y - 10
	local line = box:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(0.2, 0.2, 0.22, 1)
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", PAD, y)
	line:SetPoint("TOPRIGHT", -PAD, y)
	y = y - 11
	local recent = box.recent
	for i = 1, RECENT_MAX do
		local dot = AddDot()
		dot:SetPoint("TOPLEFT", PAD + (i - 1) * STEP, y)
		dot:Hide()
		recent[i] = dot
	end
	-- (The +, under the last column: the game's color wheel.)
	local plus = CreateFrame("Button", nil, box)
	plus:SetSize(STEP, STEP)
	plus:SetPoint("TOPRIGHT", -PAD, y)
	local rim = Disc(plus, "BORDER", DOT, RIM)
	Disc(plus, "ARTWORK", DOT - 2, GROUND)
	local sign = plus:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	sign:SetPoint("CENTER", 0, 0)
	sign:SetText("+")
	plus:SetScript("OnClick", function() custom() end)
	plus:SetScript("OnEnter", function(self)
		rim:SetVertexColor(1, 0.82, 0)
		TipOn(self, ns.L["Pick any color."])
	end)
	plus:SetScript("OnLeave", function()
		rim:SetVertexColor(RIM[1], RIM[2], RIM[3])
		GameTooltip:Hide()
	end)
	box.plus = plus
	box.buttons[#box.buttons + 1] = plus
	box:SetHeight(-y + STEP + 12)

	function box.Refresh()
		local r, g, b = now()
		local named = palette.Find(r, g, b)
		PutRing(shadeRing, named and cells[named])
		local list = palette.Recent()
		local ringed
		for i, dot in ipairs(recent) do
			local each = list[i]
			if type(each) == "table" and tonumber(each[1]) and tonumber(each[2]) and tonumber(each[3]) then
				DressDot(dot, palette.Find(each[1], each[2], each[3]) or { each[1], each[2], each[3] })
				if r and Near(dot.color, r, g, b) then ringed = dot end
				dot:Show()
			else
				dot:Hide()
			end
		end
		PutRing(recentRing, ringed)
		box:ShowName(nil)
	end
	return box
end

-- The pop-up: the box on its own, at the cursor, for a single swatch
-- (ns.OpenColorPicker, so every swatch that opened the game's color wheel).
-- A pick applies at once; its + closes it and opens the wheel (wheel:
-- Options' OpenWheel). A click outside it or Esc closes it.
-- (2026-11-19.)
local pop
function palette.IsOpen() return pop and pop:IsShown() or false end
function palette.Close() if pop then pop:Hide() end end
function palette.Pop(r, g, b, onChange, wheel)
	if not pop then
		pop = CreateFrame("Frame", "CinematicColorPalette", UIParent)
		pop:SetFrameStrata("FULLSCREEN_DIALOG")
		pop:SetClampedToScreen(true)
		pop:EnableMouse(true)
		pop:Hide()
		pop.box = palette.MakeBox(pop, function() return pop.r, pop.g, pop.b end, function(nr, ng, nb)
			pop.r, pop.g, pop.b = nr, ng, nb
			palette.Remember(nr, ng, nb)
			pop.onChange(nr, ng, nb)
			pop.box:Refresh()
		end, function()
			local wr, wg, wb, done, open = pop.r, pop.g, pop.b, pop.onChange, pop.wheel
			pop:Hide()
			open(wr, wg, wb, function(nr, ng, nb)
				palette.Remember(nr, ng, nb)
				done(nr, ng, nb)
			end)
		end)
		pop.box:SetPoint("TOPLEFT", 0, 0)
		pop:SetSize(palette.BOX_W, pop.box:GetHeight())
		-- (A click anywhere else: closed. Down, so the click that opened it,
		-- whose OnClick comes on the way up, never closes it.)
		-- (A fight starting: closed, while the keyboard can still be let go.)
		pop:SetScript("OnEvent", function(self, event)
			if event == "PLAYER_REGEN_DISABLED" or not self:IsMouseOver() then self:Hide() end
		end)
		-- (Esc: closed, and kept from the options behind. Keyboard input is
		-- locked in fights: there, only a click closes it.)
		pop:SetScript("OnKeyDown", function(self, key)
			if InCombatLockdown() then return end
			local esc = key == "ESCAPE"
			pcall(self.SetPropagateKeyboardInput, self, not esc)
			if esc then self:Hide() end
		end)
		pop:SetScript("OnShow", function(self)
			self:RegisterEvent("GLOBAL_MOUSE_DOWN")
			self:RegisterEvent("PLAYER_REGEN_DISABLED")
			-- (Keys go on to the game from the start: only Esc is kept.)
			if not InCombatLockdown() then
				pcall(self.EnableKeyboard, self, true)
				pcall(self.SetPropagateKeyboardInput, self, true)
			end
		end)
		pop:SetScript("OnHide", function(self)
			self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
			self:UnregisterEvent("PLAYER_REGEN_DISABLED")
			if not InCombatLockdown() then pcall(self.EnableKeyboard, self, false) end
		end)
	end
	pop.r, pop.g, pop.b = tonumber(r) or 1, tonumber(g) or 1, tonumber(b) or 1
	pop.onChange, pop.wheel = onChange, wheel
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	pop:ClearAllPoints()
	pop:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 12, y / scale - 4)
	pop.box:Refresh()
	pop:Show()
	pop:Raise()
end

ns.ColorPalette = palette
