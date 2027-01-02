-- The Style page's sets (the user, 2026-12-29; Tools/theme-sets-plan.md, the mock: Tools/theme-sets-mock.src.html): in place of the strip
-- of themes, The game's, Class and Basic. The last two open the theme builder, one page for both: a live picture of the parts, the
-- themes, a switch a part (off: the game's own look), and for Class three rules. ClassSet.lua has the settings and puts them on.
-- Style/StylePage.lua draws the rest and asks P.sets here where a set matters; without this file it's as it was.
-- Every change is one step of Undo. Esc, mouse button 4 and the path on top go back to the first view.
-- Cost: made as each view is first opened, and kept; drawn on a change or a hover, nothing a frame. Only your own frame moves in the
-- picture, by the game's own animations, and only while it's shown.
local _, ns = ...
ns.Module("style", function()
local P, Set, K = ns.stylePage, ns.ClassSet, ns.RowKit
if not (P and P.kit and Set and ns.ClassSample) then return end
if not (ns.isForever or ns.isRetail) then return end -- (the older Classic clients' frames can't wear a class, ns.WearClass: the strip of themes there, as before the sets)
local L, C, X = ns.L, ns.Studio.C, P.kit
local LOOK, Kit = ns.LOOK_C, ns.ThemesTwoKit
local WIDTH, STRIP, CARD_W, SHOWN = X.WIDTH, X.STRIP, X.CARD_W, X.SHOWN
local ROW, ICON = 30, "Interface\\Icons\\"
local S = {}
P.sets = S

local PART = {} -- (the Style page's own parts by name)
for _, part in ipairs(P.PARTS) do PART[part.id] = part end

-- What the choices under the samples say while Class is on ------------------------------------------------------
function S.Takes(part) return part.kind == 3 and part.group == "Interface" and Set.Now() == "class" end
function S.Covers(part)
	for _, each in ipairs(Set.PARTS) do if each.row == part.id then return true end end
	return false
end
function S.State(part)
	if X.Get(part.switch) ~= false then return "own" end
	for _, each in ipairs(Set.PARTS) do if each.row == part.id and Set.Get(each.key) then return "theme" end end
	return "off"
end
function S.Choose(part, value, writes)
	local function Class(on) for _, each in ipairs(Set.PARTS) do if each.row == part.id then writes[#writes + 1] = { each.key, on } end end end
	if value == "off" then
		writes[#writes + 1] = { part.switch, false }
		if X.Differs(part) then writes[#writes + 1] = { X.REACH .. part.reach, false } end -- (settings of yours: a Basic theme leaves them)
		Class(false)
		return writes
	end
	X.Choose(part, value, writes, true)
	if value == "theme" then -- (the class dresses it: our own page of it off)
		for _, each in ipairs(writes) do if each[1] == part.switch then each[2] = false end end
		Class(true)
	end
	return writes
end

-- Picking a set, a theme ---------------------------------------------------------------------------------------------
-- (Basic's: ours without The game's, then your own.)
function S.List()
	local list = {}
	-- (Moonlit Glade first, Silver Screen after Void Whisper: the user, 2026-12-29.)
	local glade, reel
	for _, theme in ipairs(ns.StyleThemeList(true)) do
		if theme.key == "glade" then glade = theme elseif theme.key == "reel" then reel = theme
		elseif theme.key ~= "game" then
			list[#list + 1] = theme
			if theme.key == "void" then list[#list + 1] = reel end
		end
	end
	table.insert(list, 1, glade)
	for _, theme in ipairs(ns.MyStyleThemes()) do list[#list + 1] = { key = theme.key, name = ns.StyleThemeName(theme), swatch = theme.swatch } end
	return list
end
local function BasicTheme()
	local list = S.List()
	local want = Set.Now() == "basic" and ns.db.styleTheme or Set.Get("styleBasicTheme")
	for _, theme in ipairs(list) do if theme.key == want then return theme end end
	return list[1]
end
function S.Basic(key, writes) Set.Writes("basic", key, writes) end
function S.Use(set)
	local now = Set.Now()
	if not ns.StyleThemeOutOfFights() then return end
	if Set.ClearDev then Set.ClearDev() end -- (the dev copy's page)
	if now ~= set or set == "game" and X.Get("styleTheme") ~= "game" then
		if set == "basic" then P.PickTheme(BasicTheme().key)
		else X.Write(set == "class" and L["Class"] or L["The game's"], Set.Writes(set, nil, ns.StyleThemeWrites("game", X.Held()))) end
	else
		ns.ApplyClassSet(true)
	end
	if set == "game" then return S.DrawCards() end
	S.at = nil -- (its strip at the theme in use; Basic's the same)
	if set == "basic" then X.ToPicked() end
	P.Go(set)
end
function S.Reset(db, base) for key in pairs(Set.DEFAULTS) do db[key] = base[key] end end
function S.Title() return P.view == "class" and L["Class"] or P.view == "basic" and L["Basic"] or nil end
-- (An Undo, or a theme picked elsewhere, while the builder's open: the set on now has another one.)
function S.Check() if (P.view == "class" or P.view == "basic") and Set.Now() ~= P.view then P.view = "home" end end

-- Samples --------------------------------------------------------------------------------------------------------------
local function Host(parent, scale, w, h)
	local host = CreateFrame("Frame", nil, parent)
	host:SetScale(scale)
	host:SetSize(w or 232, h or 100)
	host:SetPoint("TOPLEFT")
	host:EnableMouse(false)
	return host
end
local function Picture(parent, layer, sub)
	local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
	t:SetSnapToPixelGrid(false)
	t:SetTexelSnappingBias(0)
	return t
end
-- A class's frame with someone in it.
local FOE = { 1, 0.36, 0.28 }
-- (Not every client has every icon: the first it has.)
local function Face(who)
	if type(who.icon) == "string" then return ICON .. who.icon end
	for _, icon in ipairs(who.icon) do if not GetFileIDFromPath or GetFileIDFromPath(ICON .. icon) then return ICON .. icon end end
	return ICON .. who.icon[#who.icon]
end
local function Fill(f, who, still)
	f.health:SetMinMaxValues(0, 1)
	f.health:SetValue(who.health or 1)
	f.power:SetMinMaxValues(0, 1)
	f.power:SetValue(who.power or 1)
	f.face:SetTexture(Face(who))
	f.face:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.name:SetText(who.name)
	f.FitName(f)
	if f.look.panel then f.Side(who.foe and "foe" or nil) -- (a class's target frame: its name panel in the side's color)
	else f.Named(f, who.foe and FOE or nil) end
	if f.level then f.level:SetText(who.level or "60") end
	if f.healthText then
		f.healthText:SetText(who.numbers or "2433 / 2433")
		f.powerText:SetText("1840 / 1840")
	end
	if f.coming then f.coming:Hide() end -- (no heal on its way here, no shield)
	if f.shield then f.shield:Hide() end
	if f.strip then f.strip:SetVertexColor(0.71, 0.08, 0.06) end
	if f.Still then f.Still(still) end
end
-- (The names the Unit Frames samples have.)
local YOU = { name = "Thrall", icon = "Achievement_Leader_ Thrall" }
local MAGE = { name = "Jaina", icon = { "Achievement_Character_Jaina_Proudmoore", "Achievement_Leader_Jaina_Proudmoore", "INV_Misc_Head_Human_02" }, class = "mage", health = 0.82, numbers = "2010 / 2433" }
local HUNTER = { name = "Sylvanas", icon = { "Achievement_Leader_Sylvanas", "INV_Misc_Head_Undead_02" }, class = "hunter", health = 0.82, numbers = "2010 / 2433" }
local MATE = { name = "Varian", icon = { "Achievement_Leader_King_Varian_Wrynn", "INV_Misc_Head_Human_01" }, class = "warrior", health = 0.9 }
local BEAST = { name = "Wolf", icon = "Ability_Hunter_Pet_Wolf", health = 0.9 }
local RARE = { name = "Hogger", icon = "INV_Misc_Head_Gnoll_01", level = "11", health = 0.82, numbers = "5120 / 6240", foe = true }

local function Class() return Set.ClassOf(S.try or Set.Get("styleClassTheme")) end -- (the one pointed at, or picked)

-- Action bar 1 with an ornament at each end: the class's, or the game's own as it has them on your screen.
local function MakeBar(parent, scale, count)
	local Parts = ns.ActionBarParts
	local bar = Host(parent, scale, count * 47 + 2, 49)
	bar.buttons = {}
	for i = 1, count do
		local b = Parts.MakeButton(bar, 45, "")
		b.icon:SetTexture(ICON .. X.ICONS[(i - 1) % #X.ICONS + 1])
		b:SetPoint("LEFT", 2 + (i - 1) * 47, 0)
		b:EnableMouse(false)
		bar.buttons[i] = b
	end
	bar.over = CreateFrame("Frame", nil, bar)
	bar.over:SetAllPoints()
	bar.over:EnableMouse(false)
	bar.left, bar.right = Picture(bar.over), Picture(bar.over)
	function bar:Draw(look)
		local plan = Parts.Plan()
		for _, b in ipairs(self.buttons) do
			Parts.Dress(b, plan)
			b:SetAlpha(plan.alpha)
		end
		local caps = _G.MainActionBar and _G.MainActionBar.EndCaps
		local own = not look and caps and caps.LeftEndCap and caps.LeftEndCap.Texture
		local atlas = own and own.GetAtlas and own:GetAtlas()
		local info = atlas and C_Texture.GetAtlasInfo(atlas)
		for key, art in pairs({ left = self.left, right = self.right }) do
			local left = key == "left"
			art:SetShown(look ~= nil or info ~= nil)
			art:ClearAllPoints()
			local box = look and look.bar or info and { info.width, info.height, 0 }
			if box then
				if look then
					art:SetTexture(Kit.Art(look, "BarEnd"))
					art:SetTexCoord(left and 0 or 1, left and 1 or 0, 0, 1)
				else
					art:SetTexCoord(0, 1, 0, 1)
					art:SetAtlas(atlas)
					if not left then
						local l, t, _, b, r = art:GetTexCoord()
						art:SetTexCoord(r, l, t, b)
					end
				end
				art:SetSize(box[1], box[2])
				local x = box[4] or 0
				art:SetPoint(left and "BOTTOMRIGHT" or "BOTTOMLEFT", self, left and "BOTTOMLEFT" or "BOTTOMRIGHT", left and x or -x, -box[3] - 2.5)
			end
		end
	end
	return bar
end

-- The first view's own samples, the class's: Unit Frames, Action Bars.
local pieces = {}
function S.Piece(id, box)
	local row = id == "unit" and PART["Unit Frames"] or id == "action" and PART["Action Bars"]
	local on = row and P.view == "home" and Set.On() and S.State(row) == "theme" and (id == "action" or Set.Get("styleClassPlayer"))
	local piece = pieces[id]
	if not on then
		if piece then piece:Hide() end
		return false
	end
	if id == "unit" then
		if not piece then
			piece = Host(box, 0.78)
			piece:ClearAllPoints()
			piece:SetPoint("CENTER")
			pieces[id] = piece
		end
		piece:Show()
		Fill(ns.ClassSample(piece, "own", Class()), YOU, true)
	else
		if not piece then
			piece = MakeBar(box, 1, 3)
			piece:ClearAllPoints()
			piece:SetPoint("CENTER", 0, -6)
			pieces[id] = piece
		end
		local look = Kit.LOOKS[Class()]
		piece:SetScale(188 / (143 + 2 * look.bar[1]))
		piece:Show()
		piece:Draw(look)
	end
	return true
end

-- The cards -----------------------------------------------------------------------------------------------------------------
-- (order, own: a file of the dev copy's adds a card of its own here before they're made, Dev/RaceCard.lua: its width, whether it's on, what draws it, what a click does.)
S.order, S.own = { "game", "class", "basic" }, {}
local cards
local function MakeCard(i, set)
	local room, shared, left = WIDTH - 8 * (#S.order - 1), #S.order, (i - 1) * 8
	for _, own in pairs(S.own) do room, shared = room - own.wide, shared - 1 end
	local each = math.floor(room / shared)
	for before = 1, i - 1 do left = left + (S.own[S.order[before]] and S.own[S.order[before]].wide or each) end
	local wide = S.own[set] and S.own[set].wide or each
	local card = CreateFrame("Button", nil, S.cards)
	card:SetPoint("TOPLEFT", left, 0)
	card:SetSize(wide, STRIP)
	card.set = set
	if set == "class" then
		card.sample = Host(card, 0.5)
		card.sample:ClearAllPoints()
		card.sample:SetPoint("CENTER", card, "TOP", 0, -76)
	elseif not S.own[set] then
		card.sample = ns.MakeUnitFrameSample(card, "PLAYER")
		card.sample:SetScript("OnShow", nil) -- (its own refresh would draw it in the theme in use)
	end
	card.over = CreateFrame("Frame", nil, card)
	card.over:SetAllPoints()
	card.over:SetFrameLevel(card:GetFrameLevel() + 40)
	card.over:EnableMouse(false)
	card.name = K.Text(card.over, K.WORD_FONT, "", "BOTTOM", 0)
	card.theme_ = K.Text(card.over, "GameFontHighlightSmall", "", "BOTTOM", 0, LOOK.SOFT)
	card.more = K.Text(card.over, K.WORD_FONT, set ~= "game" and ">" or "", "BOTTOM", 0, { 1, 0.82, 0 })
	function card:Paint(hover)
		local on = Set.Now() == self.set
		for key, own in pairs(S.own) do if own.On() then on = key == self.set end end
		ns.RoundBox(self, LOOK.RAISED, on and { 1, 0.82, 0 } or { 0.34, 0.34, 0.36 }, 10)
		local gold = on or hover
		self.name:SetTextColor(1, gold and 0.82 or 1, gold and 0 or 1)
	end
	-- (Its name, the theme it has, ">": the three of them in its middle.)
	function card:Say(name, theme)
		self.name:SetText(name)
		self.theme_:SetText(theme or "")
		X.FitName(self.name, wide * 0.5)
		local gap, more = theme and 7 or 0, theme and self.more:GetStringWidth() + 7 or 0
		X.FitName(self.theme_, wide - 20 - self.name:GetStringWidth() - gap - more)
		local full = self.name:GetStringWidth() + gap + (theme and self.theme_:GetWidth() or 0) + more
		self.name:ClearAllPoints()
		self.name:SetPoint("LEFT", self.over, "BOTTOM", -full / 2, 17)
		self.theme_:ClearAllPoints()
		self.theme_:SetPoint("LEFT", self.name, "RIGHT", gap, 0)
		self.more:ClearAllPoints()
		self.more:SetPoint("LEFT", self.theme_, "RIGHT", 7, 0)
	end
	card:SetScript("OnEnter", function(self) self:Paint(true) end)
	card:SetScript("OnLeave", function(self) self:Paint() end)
	card:SetScript("OnClick", function(self) (S.own[self.set] and S.own[self.set].Use or S.Use)(self.set) end)
	return card
end
function S.DrawCards()
	if not cards then
		cards = {}
		for i, set in ipairs(S.order) do
			cards[i] = MakeCard(i, set)
			cards[set] = cards[i]
		end
		S.list = cards
	end
	local basic = BasicTheme()
	cards.game:Say(L["The game's"])
	cards.class:Say(L["Class"], Set.NameOf(Set.Get("styleClassTheme")))
	cards.basic:Say(L["Basic"], basic.name)
	for _, card in ipairs(cards) do
		local key = card.set == "class" and Class() or card.set == "basic" and basic.key or "game"
		if S.own[card.set] then S.own[card.set].Draw(card)
		elseif card.drawn ~= key then
			card.drawn = key
			if card.set == "class" then
				Fill(ns.ClassSample(card.sample, "own", key), YOU, true)
			else
				card.theme = { key = key }
				ns.Guard(X.DrawCard, card)
			end
		end
		card:Paint(card:IsMouseOver())
	end
end

-- Class: its themes ----------------------------------------------------------------------------------------------------------
local tiles
local function MakeTile(i, key)
	local tile = CreateFrame("Button", nil, S.strip)
	tile:SetSize(CARD_W, 94)
	tile.key, tile.at = key, i
	tile.over = CreateFrame("Frame", nil, tile)
	tile.over:SetAllPoints()
	tile.over:SetFrameLevel(tile:GetFrameLevel() + 40)
	tile.over:EnableMouse(false)
	tile.name = K.Text(tile.over, K.WORD_FONT, Set.NameOf(key), "BOTTOM", 0)
	tile.name:SetPoint("BOTTOM", 0, 10)
	X.FitName(tile.name, CARD_W - 6)
	function tile:Paint()
		local on = Set.Get("styleClassTheme") == self.key
		ns.RoundBox(self.over, { 0, 0, 0, 0 }, on and { 1, 0.82, 0 } or { 0, 0, 0, 0 }, 10)
		if on or S.try == self.key then self.name:SetTextColor(1, 0.82, 0) else self.name:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end
	end
	-- (Its picture as it first comes by: all 14 at once would load every class's.)
	function tile:Draw()
		if self.sample then return end
		self.sample = Host(self, 0.42)
		self.sample:ClearAllPoints()
		self.sample:SetPoint("CENTER", self, "TOP", 0, -84)
		Fill(ns.ClassSample(self.sample, "own", Set.ClassOf(self.key)), YOU, true)
	end
	tile:SetScript("OnEnter", function(self)
		S.try, S.show = self.key, nil
		self:Paint()
		S.DrawStage()
	end)
	tile:SetScript("OnLeave", function(self)
		S.try = nil
		self:Paint()
		S.DrawStage()
	end)
	tile:SetScript("OnClick", function(self)
		S.try = nil
		if Set.Get("styleClassTheme") == self.key then return end
		X.Write(L["Class"] .. " > " .. Set.NameOf(self.key), { { "styleClassTheme", self.key } })
	end)
	return tile
end
local function DrawTiles()
	if not tiles then
		tiles = { MakeTile(1, "auto") }
		for i, key in ipairs(Set.CLASSES) do tiles[i + 1] = MakeTile(i + 1, key) end
		S.tiles = tiles
	end
	if not S.at then
		S.at = 1
		for i, tile in ipairs(tiles) do if tile.key == Set.Get("styleClassTheme") then S.at = i - SHOWN + 1 end end
	end
	local last = #tiles - SHOWN + 1
	S.at = math.max(1, math.min(S.at, last))
	for i, tile in ipairs(tiles) do
		local spot = i - S.at + 1
		tile:SetShown(spot >= 1 and spot <= SHOWN)
		if tile:IsShown() then
			tile:ClearAllPoints()
			tile:SetPoint("LEFT", 24 + (spot - 1) * CARD_W, 0)
			tile:Draw()
			tile:Paint()
		end
	end
	for b, on in pairs({ [S.back] = S.at > 1, [S.on] = S.at < last }) do
		b:SetAlpha(on and 1 or 0.2)
		b:SetEnabled(on)
	end
end
local function Along(by)
	S.at = (S.at or 1) + by
	DrawTiles()
end

-- Class: the picture ---------------------------------------------------------------------------------------------------------
-- (One of everything, at its place in the mock: from the left, from the top, how big.)
local SPOT = { player = { 22, 40, 0.9, 232, 100 }, target = { 243, 40, 0.88, 232, 100 }, minimap = { 457, 6, 0.64, 240, 272 }, pet = { 28, 160, 0.92, 120, 49 },
	party = { 28, 213, 0.92, 120, 49 }, cast = { 275, 143, 0.62, 250, 62 }, bar = { 254, 190, 0.56, 284, 100 } }
local cells = {}
local DRAW = {}
-- The game's own frame, or yours, where the class isn't: its sample, fitted in the same box.
local function Usual(cell, unit)
	if not cell.usual then
		cell.usual = ns.MakeUnitFrameSample(cell, unit)
	end
	local sample = cell.usual
	sample:Show()
	sample:SetScale(1)
	sample:Refresh()
	local w, h = math.max(1, sample:GetWidth()), math.max(1, sample:GetHeight())
	local fit = math.min(cell:GetWidth() / w, cell:GetHeight() / h, 0.95)
	sample:SetScale(fit)
	sample:ClearAllPoints()
	sample:SetPoint("CENTER")
end
local function Frame(cell, on, kind, class, who, unit)
	cell.host:SetShown(on)
	if cell.usual then cell.usual:Hide() end
	if on then Fill(ns.ClassSample(cell.host, kind, class), who, kind ~= "own" or not Set.Get("styleClassMoves")) else Usual(cell, unit) end
end
local function Theirs() return Set.Get("styleClassOthers") ~= "mine" end
function DRAW.player(cell, on, class) Frame(cell, on, "own", class, YOU, "PLAYER") end
function DRAW.target(cell, on, class)
	if S.show == "elite" and on then
		return Frame(cell, on, "target", Set.Get("styleClassRares") == "mine" and class or "elite", RARE, "FOCUS")
	end
	local who = class == "mage" and HUNTER or MAGE
	Frame(cell, on, "target", Theirs() and who.class or class, who, "FOCUS")
end
function DRAW.pet(cell, on, class) Frame(cell, on, "little", class, BEAST, "PET") end
function DRAW.party(cell, on, class) Frame(cell, on, "little", Theirs() and MATE.class or class, MATE, "PARTY") end
-- (The game's own art as your screen has it, by its name: nothing of it is ours.)
local function GameArt(texture, region, w, h)
	local atlas = region and region.GetAtlas and region:GetAtlas()
	local info = atlas and C_Texture.GetAtlasInfo(atlas)
	if not info then return texture:Hide() end
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetAtlas(atlas)
	texture:SetSize(w or info.width, h or info.height)
	texture:Show()
end
local MAP_TILE, MAP_CUT = 204454, { 0.4, 0.96, 0.34, 0.9 } -- (as our Minimap page's)
function DRAW.minimap(cell, on, class)
	local host, look = cell.host, on and Kit.LOOKS[class] or nil
	if not host.land then
		host.land = Picture(host, "BACKGROUND")
		host.land:SetPoint("CENTER", host, "TOPLEFT", 120, -146)
		host.land:SetTexture(MAP_TILE)
		host.land:SetTexCoord(unpack(MAP_CUT))
		local round = host:CreateMaskTexture()
		round:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		round:SetAllPoints(host.land)
		host.land:AddMaskTexture(round)
		host.you = Picture(host, "ARTWORK", 1)
		host.you:SetTexture("Interface\\Minimap\\MinimapArrow")
		host.you:SetSize(24, 24)
		host.you:SetPoint("CENTER", host.land)
		host.ring = Picture(host, "ARTWORK", 2)
		host.panel = Picture(host, "ARTWORK", 2)
		host.panel:SetPoint("CENTER", host, "TOPLEFT", 120, -15)
		host.zone = K.Text(host, "GameFontNormalSmall", "", "CENTER", 0)
		host.clock = K.Text(host, "GameFontHighlightSmall", "7:09", "CENTER", 0)
	end
	local button = _G.MinimapCluster and _G.MinimapCluster.ZoneTextButton
	local state = button and button.StateTexture -- (WoW Forever's zone bar: the class dresses that one only)
	local side = 68 - (look and state and look.inset or 0) -- (where the game has its words: 8 in, on a button of 152)
	host.land:SetSize(look and 192 or 198, look and 192 or 198)
	host.ring:ClearAllPoints()
	if look then
		host.ring:SetTexCoord(0, 1, 0, 1)
		host.ring:SetTexture(Kit.Art(look, "MapRing"))
		host.ring:SetSize(look.ring[3], look.ring[4])
		host.ring:SetPoint("TOPLEFT", host, "TOPLEFT", 120 + look.ring[1], -146 - look.ring[2])
		host.ring:Show()
	else
		host.ring:SetPoint("CENTER", host.land)
		GameArt(host.ring, _G.MinimapCompassTexture)
	end
	if look and state then
		host.panel:SetTexture(Kit.Art(look, "ZonePanel"))
		host.panel:SetTexCoord(0, 1, 0, 1)
		host.panel:SetSize(look.zone[1], look.zone[2])
		host.panel:Show()
	else
		GameArt(host.panel, state)
	end
	host.clock:ClearAllPoints()
	host.clock:SetPoint("RIGHT", host, "TOPLEFT", 120 + side, -15)
	host.zone:ClearAllPoints()
	host.zone:SetPoint("LEFT", host, "TOPLEFT", 120 - side, -15)
	host.zone:SetText(GetRealZoneText and GetRealZoneText() or "")
	X.FitName(host.zone, 2 * side - 6 - host.clock:GetStringWidth())
end
function DRAW.cast(cell, on, class)
	local host, look = cell.host, on and Kit.LOOKS[class] or nil
	if not host.bar then
		host.ground = Picture(host, "BACKGROUND")
		host.ground:SetPoint("CENTER", host, "TOPLEFT", 125, -26)
		host.ground:SetSize(208, 12)
		host.ground:SetColorTexture(0.075, 0.075, 0.08)
		host.bar = Picture(host, "BORDER")
		host.bar:SetPoint("LEFT", host.ground)
		host.bar:SetSize(131, 12)
		host.bar:SetTexture(ns.TEXTURES .. "ClassPowerFill")
		host.bar:SetVertexColor(1, 0.72, 0.12)
		host.frame = Picture(host, "ARTWORK", 2)
		host.name = K.Text(host, "GameFontHighlightSmall", "", "CENTER", 0)
		local spell = _G.C_Spell and _G.C_Spell.GetSpellName and _G.C_Spell.GetSpellName(403)
		host.name:SetText(spell or L["Lightning Bolt"])
	end
	host.frame:ClearAllPoints()
	if look then
		host.frame:SetTexCoord(0, 1, 0, 1)
		host.frame:SetTexture(Kit.Art(look, "CastBar"))
		host.frame:SetSize(look.cast[3], look.cast[4])
		host.frame:SetPoint("TOPLEFT", host, "TOPLEFT", 125 + look.cast[1], -26 - look.cast[2])
		host.frame:Show()
	else
		host.frame:SetPoint("CENTER", host.ground)
		GameArt(host.frame, _G.PlayerCastingBarFrame and _G.PlayerCastingBarFrame.Border, 212, 16)
	end
	host.name:ClearAllPoints()
	host.name:SetPoint("CENTER", host, "TOPLEFT", 125, -26 - (look and look.cast[5] + 5.5 or 16))
end
function DRAW.bar(cell, on, class) cell.host:Draw(on and Kit.LOOKS[class] or nil) end

-- A part you've styled yourself on its own page: the class leaves it alone.
local function Yours(part)
	if part.own then return X.Get(part.own) ~= false end
	-- (Asked now, not what the look last found: it goes on a moment after the settings do.)
	return part.id == "minimap" and Kit.MapTaken() == "our Minimap page dresses it" or part.id == "cast" and Kit.CastTaken() == "our cast bar page dresses it"
end
local function On(part) return Set.Get(part.key) and not Yours(part) end
local function FlipClass(part)
	local words, writes = L["Class"] .. " > " .. L[part.name], {}
	if Yours(part) then -- (the class again: yours is kept beside, as Theme's on the first view)
		if part.row then return P.Pick(PART[part.row], "theme") end
		-- (A cast bar with a width of its own: its page off, the width kept; the look alone off, the width would still make it yours.)
		writes[1] = { part.id == "minimap" and "minimapStyle" or ns.CastPlayerSized() and "playerCastStyle" or "plateCastOn_PLAYER", false }
		writes[2] = { part.key, true }
		return X.Write(words, writes)
	end
	local on = not Set.Get(part.key)
	X.Write(words .. " > " .. (on and L["On"] or L["Off"]), { { part.key, on } })
end
local function MakeCell(part)
	local spot = SPOT[part.id]
	local cell = CreateFrame("Button", nil, S.stage)
	cell:SetPoint("TOPLEFT", spot[1], -spot[2])
	cell:SetSize(spot[4] * spot[3], spot[5] * spot[3])
	if part.id == "bar" then
		cell.host = MakeBar(cell, spot[3], 6)
		cell.host:ClearAllPoints()
		cell.host:SetPoint("BOTTOM", 0, 26)
	else
		cell.host = Host(cell, spot[3], spot[4], spot[5])
	end
	cell.lit = CreateFrame("Frame", nil, cell)
	cell.lit:SetPoint("TOPLEFT", -3, 3)
	cell.lit:SetPoint("BOTTOMRIGHT", 3, -3)
	cell.lit:SetFrameLevel(cell:GetFrameLevel() + 40)
	cell.lit:EnableMouse(false)
	ns.RoundBox(cell.lit, { 0, 0, 0, 0 }, { 0.75, 0.75, 0.75 }, 6)
	cell.lit:Hide()
	cell:SetScript("OnEnter", function() S.Point(part.id, part.id == "target" and S.show or nil) end)
	cell:SetScript("OnLeave", function() S.Point() end)
	cell:SetScript("OnClick", function() FlipClass(part) end)
	C.Tip(cell, L[part.name])
	return cell
end
function S.DrawStage()
	if P.view ~= "class" or not S.stage:IsVisible() then return end
	local class = Class()
	for _, part in ipairs(Set.PARTS) do
		local cell = cells[part.id]
		if not cell then
			cell = MakeCell(part)
			cells[part.id] = cell
		end
		ns.Guard(DRAW[part.id], cell, On(part) and true or false, class)
	end
end

-- The switches ------------------------------------------------------------------------------------------------------------------
-- A part: its name, "My own" where it's yours, its switch; the whole line is the switch.
local function MakeRow(box, id, name, x, y, wide, onFlip)
	local row = CreateFrame("Button", nil, box)
	row:SetPoint("TOPLEFT", x, -4 - y)
	row:SetSize(wide, ROW)
	row.id, row.wide = id, wide
	row.back = row:CreateTexture(nil, "BACKGROUND")
	row.back:SetPoint("TOPLEFT", 3, 0)
	row.back:SetPoint("BOTTOMRIGHT", -3, 0)
	row.back:SetColorTexture(1, 1, 1, 0.05)
	row.back:Hide()
	row.name = K.Text(row, K.VALUE_FONT, L[name], "LEFT", 14)
	row.name:SetJustifyH("LEFT")
	row.mine = K.Text(row, "GameFontHighlightSmall", "", "RIGHT", -50, LOOK.SOFT)
	row:SetScript("OnEnter", function() S.Point(id) end)
	row:SetScript("OnLeave", function() S.Point() end)
	if onFlip then
		row.switch = K.Switch(row, onFlip)
		row.switch:SetPoint("RIGHT", -12, 0)
		row.switch:HookScript("OnEnter", function() S.Point(id) end)
		row.switch:HookScript("OnLeave", function() S.Point() end)
		row:SetScript("OnClick", onFlip)
	end
	function row:Say(on, own)
		if self.switch then self.switch:SetValue(on) end
		self.mine:SetText(own and L["My own"] or "")
		local side = self.pick and self.pick:GetWidth() + 12 or 46
		local room = self.wide - 14 - 5 - side
		X.FitName(self.name, room - (own and self.mine:GetStringWidth() + 8 or 0))
		if own and self.name:GetWidth() < (self.name.GetUnboundedStringWidth or self.name.GetStringWidth)(self.name) - 0.5 then -- (a long word: its name whole, first)
			self.mine:SetText("")
			X.FitName(self.name, room)
		end
	end
	function row:Grey(grey)
		self:SetAlpha(grey and 0.35 or 1)
		self:EnableMouse(not grey)
		local press = self.switch or self.pick
		press:EnableMouse(not grey)
	end
	return row
end
-- What's pointed at: its line lit, and its place in the picture.
-- show: whom the target is, "elite" for Rares & Elites' line; he stays till something else is pointed at (its choices are open beside it).
function S.Point(id, show)
	if id and S.show ~= show then
		S.show = show
		S.DrawStage()
	end
	local page = P.pages[P.view]
	for _, row in ipairs(page and page.rows or {}) do row.back:SetShown(id ~= nil and row.id == id) end
	for key, cell in pairs(cells) do cell.lit:SetShown(id ~= nil and key == id) end
	if P.view ~= "basic" then return end
	for _, piece in ipairs(P.pieces) do piece.over.lit:SetShown(id ~= nil and PART[id] ~= nil and PART[id].piece == piece.id) end
end

function X.PAGES.class()
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	page.rows = {}
	local high = 4 * ROW + 8
	local left, right = K.Box(page, 0, high, 0, 356), K.Box(page, 0, high, 364, WIDTH - 364)
	for i, part in ipairs(Set.PARTS) do
		local row = MakeRow(left, part.id, part.name, math.floor((i - 1) / 4) * 178, (i - 1) % 4 * ROW, 178, function() FlipClass(part) end)
		row.part = part
		page.rows[i] = row
	end
	local wide = WIDTH - 364
	-- (Auto, HD or SD, as Menu look's; grey for a class with no SD pictures yet.)
	local quality = MakeRow(right, nil, "Theme Look", 0, 0, wide)
	local LOOKS = { { "auto", L["Auto"] }, { "HD", "HD" }, { "SD", "SD" } }
	quality.pick = K.Segments(quality, function(value)
		if Set.Get("styleClassLook") == value then return end
		X.Write(L["Theme Look"] .. " > " .. (value == "auto" and L["Auto"] or value), { { "styleClassLook", value } })
	end, 12) -- (at 24 its name was cut: run qdc65)
	quality.pick:SetPoint("RIGHT", -12, 0)
	function quality:Paint()
		self.pick:SetOptions(LOOKS, Set.Get("styleClassLook"))
		self:Say()
		local grey = not Set.HasSD(Set.ClassOf(Set.Get("styleClassTheme")))
		self:Grey(grey)
		for _, b in ipairs(self.pick.buttons) do b:EnableMouse(not grey) end
	end
	local moves = MakeRow(right, "player", "Animation", 0, ROW, wide, function()
		local on = not Set.Get("styleClassMoves")
		X.Write(L["Animation"] .. " > " .. (on and L["On"] or L["Off"]), { { "styleClassMoves", on } })
	end)
	-- (Two of them a word that opens its choices; pointed at, the picture shows whom it's about.)
	local function Rule(name, y, key, options, show)
		local row = MakeRow(right, "target", name, 0, y, wide)
		row.pick = X.Word(row, function(self)
			X.OpenMenu(self, options, Set.Get(key), function(value)
				for _, option in ipairs(options) do
					if option[1] == value and Set.Get(key) ~= value then X.Write(L[name] .. " > " .. option[2], { { key, value } }) end
				end
			end)
			self:Tone()
		end)
		row.pick:SetPoint("RIGHT", -12, 0)
		local function Show()
			S.Point("target", show)
		end
		row:SetScript("OnEnter", Show)
		row.pick:HookScript("OnEnter", Show)
		row.pick:HookScript("OnLeave", function() S.Point() end)
		function row:Paint()
			for _, option in ipairs(options) do if option[1] == Set.Get(key) then self.pick:Say(option[2], option[1] == "mine", 118) end end
			self:Say()
		end
		return row
	end
	local others = Rule("Other Players", 2 * ROW, "styleClassOthers", { { "class", L["Their Class"] }, { "mine", L["Mine"] } })
	local rares = Rule("Rares & Elites", 3 * ROW, "styleClassRares", { { "dragon", L["Dragon"] }, { "mine", L["Mine"] } }, "elite")
	page.quality, page.moves, page.others, page.rares = quality, moves, others, rares
	function page:Refresh()
		local on = {}
		for _, row in ipairs(self.rows) do
			on[row.part.id] = On(row.part)
			row:Say(on[row.part.id], Yours(row.part))
		end
		ns.SetClassSD(Set.SD())
		quality:Paint()
		moves:Say(Set.Get("styleClassMoves"))
		moves:Grey(not on.player)
		others:Paint()
		others:Grey(not (on.target or on.party))
		rares:Paint()
		rares:Grey(not on.target)
		DrawTiles()
		S.DrawStage()
	end
	page:SetScript("OnHide", function() S.show, S.try = nil, nil end)
	return page
end

-- Basic: every part a theme dresses. Visions have no "off" (they're ours): Theme or My own, as on More.
local BASIC = { "Unit Frames", "Personal Resources", "Raid Frames", "Action Bars", "Cooldown Manager", "Nameplates", "Tooltips", "Minimap", "Chat", "Combat Text", "Visions" }
function S.Flip(part)
	local now = P.State(part)
	if part.kind == 2 then return P.Pick(part, now == "on" and "off" or "on") end
	if now ~= "off" then return P.Pick(part, "off") end
	P.Pick(part, X.Differs(part) and "own" or "theme") -- (settings of your own: back as they were)
end
function X.PAGES.basic()
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	page.rows = {}
	local box = K.Box(page, 0, 4 * ROW + 8)
	local across = { { 0, 198 }, { 198, 244 }, { 442, WIDTH - 442 } } -- (the middle one has the longest names)
	for _, id in ipairs(BASIC) do
		local part = PART[id]
		if part and X.Here(part) then
			local n = #page.rows
			local column = across[math.floor(n / 4) + 1]
			local row = MakeRow(box, id, id, column[1], n % 4 * ROW, column[2], not part.all and function() S.Flip(part) end or nil)
			row.part = part
			if part.all then
				local options = { { "theme", L["Theme"] }, { "own", L["My own"] } }
				row.pick = X.Word(row, function(self)
					X.OpenMenu(self, options, P.State(part), function(value) P.Pick(part, value) end)
					self:Tone()
				end)
				row.pick:SetPoint("RIGHT", -12, 0)
			end
			page.rows[n + 1] = row
		end
	end
	function page:Refresh()
		X.Edited()
		for _, row in ipairs(self.rows) do
			local state = X.State(row.part)
			if row.pick then
				row.pick:Say(state == "own" and L["My own"] or L["Theme"], state == "own", 110)
				row:Say()
			else
				row:Say(state ~= "off", state == "own")
			end
		end
	end
	return page
end

-- The page's own calls -------------------------------------------------------------------------------------------------------------
function S.Make()
	S.cards = CreateFrame("Frame", nil, P.root)
	S.cards:SetAllPoints(P.strip)
	S.cards.searchSkip = true
	S.strip = CreateFrame("Frame", nil, P.root)
	S.strip:SetAllPoints(P.strip)
	S.strip.searchSkip = true
	S.strip:EnableMouseWheel(true)
	S.strip:SetScript("OnMouseWheel", function(_, delta) Along(-delta) end)
	S.stage = CreateFrame("Frame", nil, P.stage)
	S.stage:SetAllPoints()
	S.stage:SetFrameLevel(P.stage:GetFrameLevel() + 2)
	local function Arrow(words, point, by)
		local b = CreateFrame("Button", nil, S.strip)
		b:SetSize(24, 80)
		b:SetPoint(point)
		b.words = K.Text(b, "GameFontNormalLarge", words, "CENTER", 0)
		b:SetScript("OnClick", function() Along(by) end)
		b:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 1, 1) end)
		b:SetScript("OnLeave", function(self) self.words:SetTextColor(1, 0.82, 0) end)
		return b
	end
	S.back, S.on = Arrow("<", "LEFT", -SHOWN), Arrow(">", "RIGHT", SHOWN)
end
function S.Layout()
	S.cards:SetShown(P.view == "home")
	S.strip:SetShown(P.view == "class")
	S.stage:SetShown(P.view == "class")
end
-- The search and /cine find: Class's parts and rules by their words. (Looking one up never puts the set on: while it's off, its card.)
function S.Stands(Stand)
	local function Open()
		P.Go(Set.Now() == "class" and "class" or "home")
		return P.view == "class" and P.pages.class or cards and cards.class
	end
	for _, part in ipairs(Set.PARTS) do Stand(L["Class"] .. " > " .. L[part.name], part.key, Open) end
	Stand(L["Class"] .. " > " .. L["Theme"], "styleClassTheme", Open)
	Stand(L["Class"] .. " > " .. L["Theme Look"], "styleClassLook", Open)
	Stand(L["Class"] .. " > " .. L["Animation"], "styleClassMoves", Open)
	Stand(L["Class"] .. " > " .. L["Other Players"], "styleClassOthers", Open)
	Stand(L["Class"] .. " > " .. L["Rares & Elites"], "styleClassRares", Open)
end
end) -- (ns.Module "style")
