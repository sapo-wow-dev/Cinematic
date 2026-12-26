-- The picture over an Interface page's list (UI/ShowKit.lua): the frames it's about where they are on the screen, in the
-- moment picked under it. One that shows then is there, one that's hidden is faint; a click opens its line, and the line
-- under the mouse or open has a gold edge. What shows is S.Up's answer (UI/ShowRow.lua), the game code's own rules.
-- Drawn from the game's art only, as Style can be left out. Places as in Tools/show-one-page-mock.src.html (611 wide).
-- Cost: made with its page. A moment, a click or a line pointed at: one alpha and one edge a frame, about 10. No loop.
local _, ns = ...
local L, S = ns.L, ns.ShowRow
if not (S and ns.ShowPage) then return end

local WIDTH, HEIGHT = ns.CARD_WIDTH, 178
local SCALE = WIDTH / 611 -- (the mock's own coordinates)
local LOW = 0.3

-- Each moment: its name, what's true then (ns.CompileRule's facts), the place behind.
local MOMENTS = {
	world = { L["Open world"], { "world", "outdoors" }, "forest" },
	city = { L["Cities"], { "city", "resting" }, "monastery" },
	instance = { L["Instances"], { "instance", "dungeon", "group" }, "dungeon" },
	enemy = { L["Enemy targeted"], { "world", "enemy" }, "forest" },
	combat = { L["In combat"], { "world", "enemy", "combat" }, "arathi" },
	low = { L["Low health"], { "world", "low" }, "forest" },
	res = { "", { "world" }, "forest" }, -- (one of your resources in play: P.resNow, its words LayBar's)
	friendly = { L["Friend targeted"], { "world", "friendly" }, "forest" },
	bg = { L["BGs & arenas"], { "bg", "group" }, "arathi" },
	group = { L["Grouped"], { "world", "group" }, "forest" },
	pvpfight = { L["In PvP combat"], { "world", "enemy", "combat", "pvpfight", "flagged" }, "arathi" },
	flagged = { L["PvP"], { "world", "flagged" }, "forest" },
	infriend = { L["With a friendly target"], { "instance", "dungeon", "group", "friendly" }, "dungeon" },
	camera = { L["In a camera mode"], { "world", "camera", "cam_flight" }, "forest" },
	event = { "", { "world" }, "forest" },
}
ns.SHOW_MOMENTS = MOMENTS
ns.OnLanguage(function() for _, how in pairs(MOMENTS) do how[1] = L[how[1]] end end)
local FIRST = { "world", "city", "instance", "enemy", "combat" }

-- The art, by the game's own names for it (both clients').
local ART = {
	artPlayer = "UI-HUD-UnitFrame-Player-PortraitOn", artTarget = "UI-HUD-UnitFrame-Target-PortraitOn",
	artSmall = "UI-HUD-UnitFrame-TargetofTarget-PortraitOn", health = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health",
	mana = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana", strip = "UI-HUD-UnitFrame-Target-PortraitOn-Type",
	castFill = "ui-castingbar-filling-standard", castFrame = "ui-castingbar-frame", castBack = "ui-castingbar-background",
}
ns.SHOW_ART = ART
local FACES = { PLAYER = "TemporaryPortrait-Male-Orc", TARGET = "TemporaryPortrait-Monster", FOCUS = "TemporaryPortrait-Female-Human",
	PET = "TemporaryPortrait-Pet", PARTY = "TemporaryPortrait-Male-Human", FOE1 = "TemporaryPortrait-Male-Orc",
	FOE2 = "TemporaryPortrait-Male-KulTiran", NEUT = "TemporaryPortrait-Male-Goblin", ELF = "TemporaryPortrait-Female-NightElf",
	DWARF = "TemporaryPortrait-Male-Dwarf" }
local ICONS = { "Ability_Warrior_Charge", "Ability_Warrior_Sunder", "Ability_ThunderClap", "Ability_Warrior_BattleShout",
	"Spell_Nature_Lightning", "Spell_Fire_FlameBolt", "Spell_Holy_PowerWordShield", "Spell_Nature_HealingTouch",
	"Ability_Rogue_Sprint", "INV_Misc_Bandage_08", "INV_Potion_54", "Ability_Mount_RidingHorse" }
local CLASS = { "WARRIOR", "DRUID", "MAGE", "PALADIN", "ROGUE", "HUNTER", "SHAMAN", "WARLOCK", "WARRIOR", "PRIEST" }

-- The pieces a picture is made of, on any frame of it. Places from its top left.
local Draw = {}
ns.ShowDraw = Draw
function Draw.Tex(on, x, y, w, h, layer, sub)
	local tex = on:CreateTexture(nil, layer or "ARTWORK", nil, sub)
	tex:SetSize(w, h)
	tex:SetPoint("TOPLEFT", x, -y)
	return tex
end
function Draw.Fill(on, x, y, w, h, r, g, b, a, layer, sub)
	local tex = Draw.Tex(on, x, y, w, h, layer, sub)
	tex:SetColorTexture(r, g, b, a or 1)
	return tex
end
-- One of ART's pieces. share: only that much of its width (a bar's fill).
function Draw.Art(on, name, x, y, w, h, layer, sub, share)
	local tex = Draw.Tex(on, x, y, w * (share or 1), h, layer, sub)
	tex:SetAtlas(ART[name])
	return tex
end
-- A piece by the game's own name for it; nothing where this client hasn't it.
function Draw.Atlas(on, atlas, x, y, w, h, layer, sub)
	if not (C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)) then return nil end
	local tex = Draw.Tex(on, x, y, w, h, layer, sub)
	tex:SetAtlas(atlas)
	return tex
end
function Draw.File(on, file, x, y, w, h, layer, sub, l, r, t, b)
	local tex = Draw.Tex(on, x, y, w, h, layer, sub)
	tex:SetTexture("Interface\\" .. file)
	if l then tex:SetTexCoord(l, r, t, b) end
	return tex
end
-- A picture cut to a circle.
local function Round(on, tex)
	local round = on.CreateMaskTexture and on:CreateMaskTexture()
	if round then
		round:SetAllPoints(tex)
		round:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		tex:AddMaskTexture(round)
	end
	return tex
end
function Draw.Face(on, who, x, y, size, layer, sub)
	local tex = Draw.File(on, "CharacterFrame\\" .. FACES[who], x, y, size, size, layer or "BACKGROUND", sub)
	return Round(on, tex)
end
-- The minimap's ground: a piece of the game's own Elwynn map, or plain green where this client hasn't that file.
function Draw.Ground(on, x, y, size)
	local file = "Interface\\WorldMap\\Elwynn\\RidgepointTower1"
	local tex = Draw.Tex(on, x, y, size, size, "BACKGROUND", 0)
	if GetFileIDFromPath and GetFileIDFromPath(file) then
		tex:SetTexture(file)
		tex:SetTexCoord(0.27, 0.74, 0.17, 0.64)
		tex:SetVertexColor(0.75, 0.8, 0.75)
	else
		tex:SetColorTexture(0.2, 0.28, 0.14)
	end
	return Round(on, tex)
end
function Draw.Icon(on, i, x, y, size, layer, sub)
	local back = Draw.Fill(on, x, y, size, size, 0, 0, 0, 1, layer or "ARTWORK", 0)
	return Draw.File(on, "Icons\\" .. ICONS[(i - 1) % #ICONS + 1], x + 1, y + 1, size - 2, size - 2, layer or "ARTWORK", sub or 1, 0.07, 0.93, 0.07, 0.93), back
end
function Draw.Words(on, words, x, y, size, r, g, b, w, justify)
	local text = on:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	local file = text:GetFont()
	if file then text:SetFont(file, size or 10, "") end
	text:SetShadowColor(0, 0, 0, 1)
	text:SetShadowOffset(1, -1)
	text:SetTextColor(r or 1, g or 1, b or 1)
	text:SetWordWrap(false)
	text:SetPoint("TOPLEFT", x, -y)
	if w then
		text:SetWidth(w)
		text:SetJustifyH(justify or "CENTER")
	end
	text:SetText(words)
	text.searchSkip = true
	return text
end
function Draw.Bar(on, x, y, w, h, share, r, g, b, words)
	Draw.Fill(on, x, y, w, h, 0.42, 0.38, 0.29, 1, "BACKGROUND", 0)
	Draw.Fill(on, x + 1, y + 1, w - 2, h - 2, 0.05, 0.05, 0.06, 1, "BACKGROUND", 1)
	local fill = Draw.Fill(on, x + 1, y + 1, (w - 2) * share, h - 2, r, g, b, 1, "BORDER", 0)
	Draw.Fill(on, x + 1, y + 1, (w - 2) * share, math.max(1, (h - 2) * 0.4), 1, 1, 1, 0.18, "BORDER", 1)
	if words then Draw.Words(on, words, x, y + (h - 10) / 2, 9, 1, 1, 1, w) end
	return fill
end
function Draw.Box(on, x, y, w, h, a)
	Draw.Fill(on, x, y, w, h, 0.55, 0.48, 0.29, 1, "BACKGROUND", 0)
	Draw.Fill(on, x + 1, y + 1, w - 2, h - 2, 0.06, 0.055, 0.05, a or 1, "BACKGROUND", 1)
end
function Draw.ClassColor(i)
	local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[CLASS[(i - 1) % #CLASS + 1]]
	if c then return c.r, c.g, c.b end
	return 0.5, 0.5, 0.6
end

-- The unit frames, as the game draws them. o: { scale, kind = "player" | "target" | "small", face, name, health, power, strip }.
-- Gives its pieces by the part they are (UNIT_PARTS' names), so a page can show each by its own When.
local SHAPE = {
	player = { w = 198, h = 71, art = "artPlayer", face = { 6.7, 5, 60 }, health = { 70, 29, 124, 20 }, power = { 70, 48, 124, 9 }, name = { 74, 16, 116 }, level = { 1, 45 }, size = 9.5 },
	target = { w = 194, h = 68, art = "artTarget", face = { 129.2, 3.3, 57.5 }, health = { 2, 25, 126, 20 }, power = { 2, 45, 126, 9 }, name = { 5, 12, 117 }, level = { 165, 45 }, size = 9.5 },
	small = { w = 120, h = 49, art = "artSmall", face = { 5, 5, 37 }, health = { 45, 17.5, 70, 11 }, power = { 45, 29.5, 70, 7 }, name = { 44, 6, 70 }, level = { 1, 30 }, size = 9 },
}
ns.SHOW_UNIT_SHAPES = SHAPE
function Draw.Unit(on, o)
	local shape, parts = SHAPE[o.kind], {}
	local f = CreateFrame("Frame", nil, on)
	f:SetScale(o.scale)
	f:SetSize(shape.w, shape.h)
	f:SetPoint("TOPLEFT")
	local big = o.kind ~= "small"
	parts.Portrait = { Draw.Face(f, o.face, shape.face[1], shape.face[2], shape.face[3], "BACKGROUND", 0) }
	parts.Art = { Draw.Art(f, shape.art, 0, 0, shape.w, shape.h, "BORDER", 0) }
	if o.strip then
		local strip = Draw.Art(f, "strip", -1, 10, 132, 15, "BORDER", 1)
		strip:SetVertexColor(o.strip[1], o.strip[2], o.strip[3], 0.8)
		parts.NameBack = { strip }
	end
	local h, p = shape.health, shape.power
	local health = Draw.Art(f, "health", h[1], h[2], h[3], h[4], "ARTWORK", 0, o.health)
	parts.Health = { health }
	parts.Power = { Draw.Art(f, "mana", p[1], p[2], p[3], p[4], "ARTWORK", 0, o.power or 0.65) }
	parts.Name = { Draw.Words(f, o.name, shape.name[1], shape.name[2], shape.size, 1, 0.82, 0, shape.name[3]) }
	parts.Numbers = { Draw.Words(f, big and "3130 / 3640" or "820", h[1], h[2] + (h[4] - 9) / 2, big and 9 or 8, 1, 1, 1, h[3]) }
	if big then
		local disc = Draw.Tex(f, shape.level[1] + 3, shape.level[2] + 3, 18, 18, "ARTWORK", 1)
		disc:SetTexture(ns.HELP_DISC)
		disc:SetVertexColor(0.06, 0.05, 0.04, 1)
		parts.LevelBack = { disc }
		parts.Level = { Draw.Words(f, o.kind == "target" and "12" or "60", shape.level[1], shape.level[2] + 7, 9, 1, 0.82, 0, 24) }
		parts.Auras = {}
		for i = 0, o.kind == "target" and 2 or -1 do
			local icon, back = Draw.Icon(f, i * 4 + 2, 3 + i * 15, 57, 13)
			parts.Auras[#parts.Auras + 1], parts.Auras[#parts.Auras + 2] = icon, back
		end
	end
	-- (The rest of a frame's parts, some only seen in a fight or while their own When is open: f.Parts.)
	local face, foe = shape.face, o.kind == "target"
	if big then
		parts.PvP = { Draw.File(f, "TargetingFrame\\UI-PVP-Horde", foe and 176 or -10, 14, 40, 40, "OVERLAY", 1) }
		parts.CastBar = foe and { Draw.Art(f, "castBack", 4, 76, 120, 9, "BACKGROUND", 0), Draw.Art(f, "castFill", 4, 76, 66, 9, "BORDER", 0),
			Draw.Art(f, "castFrame", 3, 75, 122, 11, "ARTWORK", 0) } or nil
		parts.Icons = { Draw.File(f, foe and "TargetingFrame\\UI-RaidTargetingIcon_8" or "GroupFrame\\UI-Group-LeaderIcon",
			face[1] + face[3] / 2 - 8, face[2] - 7, 16, 16, "OVERLAY", 2) }
		parts.ThreatPercent = { Draw.Words(f, "62%", 40, -9, 10, 1, 0.54, 0.19, 50) }
		parts.Threat = {}
		for _, each in ipairs({ { 0, 8, 134, 2 }, { 0, 54, 134, 2 }, { 0, 8, 2, 48 } }) do
			parts.Threat[#parts.Threat + 1] = Draw.Fill(f, each[1], each[2], each[3], each[4], 1, 0.16, 0.1, 0.9, "OVERLAY", 3)
		end
	end
	parts.CombatText = { Draw.Words(f, foe and "12" or "38", face[1], face[2] + face[3] / 2 - 7, big and 15 or 11, 1, 0.19, 0.13, face[3]) }
	parts.DeadText = { Draw.Words(f, L["Dead"], h[1], h[2] + (h[4] - 9) / 2, big and 10 or 8, 1, 0.82, 0, h[3]) }
	-- up: { [part] = it shows }; fight: a fight's; picked: the part whose own When is open (seen whatever the moment).
	local FIGHT = { CombatText = true, Threat = foe, ThreatPercent = foe }
	function f.Parts(up, fight, picked)
		for name, list in pairs(parts) do
			local shown = up == nil or up[name]
			if name == "DeadText" then shown = shown and picked == name
			elseif FIGHT[name] ~= nil then shown = shown and up ~= nil and (fight or picked == name)
			elseif name == "PvP" then shown = shown and up ~= nil and (not foe or picked == name) end
			if shown and picked == "DeadText" and (name == "Health" or name == "Numbers") then shown = false end
			for i = 1, #list do list[i]:SetShown(shown and true or false) end
		end
	end
	-- (Low on health: the bar short and red.)
	function f.Low(low)
		local share = low and LOW or o.health
		health:SetWidth(h[3] * share)
		health:SetDesaturated(low and true or false)
		health:SetVertexColor(1, low and 0.2 or 1, low and 0.15 or 1)
	end
	-- (Your power: which it is, and how much.)
	function f.Power(token, share)
		local power, color = parts.Power[1], ns.POWER_MARK_COLORS[token] or ns.POWER_MARK_COLORS.MANA
		power:SetWidth(math.max(0.01, p[3] * share))
		power:SetDesaturated(token ~= "MANA")
		if token == "MANA" then power:SetVertexColor(1, 1, 1) else power:SetVertexColor(color[1], color[2], color[3]) end
	end
	f.parts, f.shape = parts, shape
	return f
end

-- ns.ShowPicture(P, page): page.picture(stage) makes its frames with stage:Frame(id, x, y, w, h, draw). A frame may have
-- .Paint(facts, up), called when the moment or a setting changes. page.low, page.group: their moments too; page.moments: more.
function ns.ShowPicture(P, page)
	local kit, canvas = P.kit, P.canvas
	local LC = ns.CardColors()
	local picture = CreateFrame("Frame", nil, canvas)
	-- (page.demo: a list row's demo card, UI/InterfaceDemos.lua: no moments to pick under it, one place behind them all.)
	local height = page.demo and 150 or HEIGHT
	picture:SetSize(WIDTH, height)
	ns.CardBox(picture, { 0.047, 0.05, 0.06 }, { 1, 1, 1, 0.07 }, 14)
	if picture.SetClipsChildren then picture:SetClipsChildren(true) end
	local back = CreateFrame("Frame", nil, picture)
	back:SetAllPoints()
	local scene = back:CreateTexture(nil, "BACKGROUND", nil, -8)
	scene:SetAllPoints()
	local shade = back:CreateTexture(nil, "BACKGROUND", nil, -7)
	shade:SetAllPoints()
	shade:SetColorTexture(0, 0, 0, 0.28)
	local red = back:CreateTexture(nil, "BACKGROUND", nil, -6)
	red:SetAllPoints()
	red:SetColorTexture(0.54, 0.04, 0.04, 0.22)
	red:Hide()
	if back.CreateMaskTexture then
		local shape = back:CreateMaskTexture()
		shape:SetAllPoints(back)
		shape:SetTexture(ns.TEXTURES .. "PortalCard", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		for _, tex in ipairs({ scene, shade, red }) do tex:AddMaskTexture(shape) end
	end
	local stage = CreateFrame("Frame", nil, picture)
	stage:SetScale(SCALE)
	stage:SetSize(611, height / SCALE)
	stage:SetPoint("TOPLEFT")
	stage:SetFrameLevel(back:GetFrameLevel() + 2)
	stage.frames, stage.P = {}, P
	picture.width, picture.height, picture.stage, picture.fx = WIDTH, height, stage, stage

	-- One frame of the screen. id: its line's; a click opens that.
	function stage:Frame(id, x, y, w, h, draw)
		if not P.rowOf[id] and not page.anyFrame then
			local here = false
			for _, row in ipairs(page.all) do if row.key == id then here = true end end
			if not here then return nil end -- (no line for it on this client)
		end
		local f = CreateFrame("Button", nil, self)
		f:SetSize(w, h)
		f:SetPoint("TOPLEFT", x, -y)
		f.id = id
		local art = CreateFrame("Frame", nil, f)
		art:SetAllPoints()
		f.art = art
		if draw then draw(art, w, h) end
		f.edge = CreateFrame("Frame", nil, f)
		f.edge:SetPoint("TOPLEFT", -3, 3)
		f.edge:SetPoint("BOTTOMRIGHT", 3, -3)
		f.edge:SetFrameLevel(art:GetFrameLevel() + 6)
		for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
			local line = f.edge:CreateTexture(nil, "OVERLAY")
			line:SetColorTexture(1, 0.82, 0, 1)
			line:SetPoint(side[1])
			line:SetPoint(side[2])
			if side[1]:sub(1, 3) == side[2]:sub(1, 3) then line:SetHeight(1.5) else line:SetWidth(1.5) end
		end
		f.edge:Hide()
		f:SetScript("OnClick", function() if P.On() then (page.click or P.OpenLine)(id) end end)
		f:SetScript("OnEnter", function(this)
			P.hot = id
			P.Lit()
			local line = P.lineOf[id]
			if line then
				GameTooltip:SetOwner(this, "ANCHOR_TOP")
				GameTooltip:SetText(line.label, 1, 1, 1)
				GameTooltip:AddLine(line.value and line.value:GetText() or "", 1, 0.82, 0, true)
				GameTooltip:Show()
			end
		end)
		f:SetScript("OnLeave", function()
			if P.hot == id then P.hot = nil end
			GameTooltip:Hide()
			P.Lit()
		end)
		f.searchSkip = true
		self.frames[#self.frames + 1] = f
		return f
	end

	-- The moments, under it: a pick each.
	local bar = CreateFrame("Frame", nil, picture)
	bar:SetHeight(24)
	bar:SetPoint("BOTTOM", 0, 7)
	bar:SetFrameLevel(stage:GetFrameLevel() + 20)
	ns.CardBox(bar, { 0.05, 0.05, 0.06, 0.9 }, LC.EDGE, 8)
	bar.searchSkip = true
	local on = CreateFrame("Frame", nil, bar)
	on:SetFrameLevel(bar:GetFrameLevel() + 1)
	ns.CardBox(on, { 0.212, 0.212, 0.231 }, { 0, 0, 0, 0 }, 7) -- (as the picks: UI/CardKit.lua)
	local buttons = {}
	local list = {}
	for _, id in ipairs(FIRST) do list[#list + 1] = id end
	if page.low then list[#list + 1] = "low" end
	if page.res then list[#list + 1] = "res" end
	if page.group then list[#list + 1] = "group" end
	for _, id in ipairs(page.moments or {}) do list[#list + 1] = id end
	local function Button(id)
		local button = CreateFrame("Button", nil, bar)
		button:SetHeight(20)
		button:SetFrameLevel(bar:GetFrameLevel() + 2)
		button.id = id
		button.words = P.Text(button, "GameFontHighlightSmall", MOMENTS[id][1], "CENTER")
		button:SetScript("OnClick", function(self)
			P.SetMoment(self.id)
			P.Paint()
		end)
		return button
	end
	for i, id in ipairs(list) do buttons[i] = Button(id) end
	-- (One more while an event's line is open, or a chip asks for a moment that isn't there: its own.)
	local extra = Button("event")
	extra:Hide()
	-- (page.Phases: a line of its own that has the picture show something else while it's open: { id, words } each.)
	local phases = {}
	local function LayBar()
		local other = page.Phases and page.Phases()
		for i, each in ipairs(other or {}) do
			local button = phases[i] or Button("event")
			phases[i], button.id = button, each[1]
			button.words:SetText(each[2])
			button:SetScript("OnClick", function(self)
				page.phase = self.id
				P.Paint()
			end)
		end
		for _, button in ipairs(phases) do button:SetShown(other ~= nil) end
		for _, button in ipairs(buttons) do button:SetShown(other == nil) end
		local open = P.OpenNow and P.OpenNow()
		local event, there = open and open.event and not open.event.quiet and open.event, false
		for _, id in ipairs(list) do if id == P.moment then there = true end end
		-- (Its line closed: back to the moment before, the picture with it.)
		if P.moment == "event" and not event and P.pic then return P.SetMoment(P.lastMoment) end
		extra:SetShown(event ~= nil and event ~= false or not there)
		if other then extra:Hide() end
		if extra:IsShown() then
			extra.id = event and "event" or P.moment
			extra.words:SetText(event and event.label or MOMENTS[extra.id][1])
		end
		for _, button in ipairs(buttons) do
			if button.id == "res" then
				local token = P.resNow or ns.MainPower()
				button.words:SetText((token and ns.EMPTY_AT_REST[token] and L["Some %s"] or L["Low %s"]):format(ns.PowerName(token)))
			end
		end
		local all = {}
		for _, button in ipairs(other and phases or buttons) do all[#all + 1] = button end
		if extra:IsShown() then all[#all + 1] = extra end
		local words = 0
		for _, button in ipairs(all) do words = words + math.ceil(button.words:GetStringWidth()) end
		-- (As wide as its words, closer together where they're long; never past the picture.)
		local pad = math.max(4, math.min(20, (WIDTH - 24 - words) / #all))
		local x, found = 2, nil
		for _, button in ipairs(all) do
			button:SetWidth(math.ceil(button.words:GetStringWidth()) + pad)
			button:ClearAllPoints()
			button:SetPoint("LEFT", x, 0)
			x = x + button:GetWidth()
			local picked = button.id == (other and page.phase or not other and P.moment)
			if picked then found = button end
			button.words:SetTextColor(picked and 1 or 0.74, picked and 1 or 0.74, picked and 1 or 0.76)
		end
		bar:SetWidth(x + 2)
		bar:SetScale(math.min(1, (WIDTH - 12) / (x + 2)))
		on:SetShown(found ~= nil)
		if found then
			on:ClearAllPoints()
			on:SetAllPoints(found)
		end
	end

	local pic, shownScene = { frame = picture, stage = stage, bar = bar, buttons = buttons, extra = extra }, nil
	P.pic, P.pictureFrame = pic, picture
	function pic.Moment(moment)
		local how = MOMENTS[moment] or MOMENTS.world
		-- (One table for good: each fact there or not.)
		for fact in pairs(P.facts) do P.facts[fact] = nil end
		for _, fact in ipairs(how[2]) do P.facts[fact] = true end
		if not P.facts.combat then P.facts.nocombat = true end
		if moment == "res" then P.facts.res = P.resNow or ns.MainPower() or "MANA" end
		red:SetShown(moment == "low")
		local place = page.demo and "forest" or how[3]
		if shownScene ~= place then
			shownScene = place
			ns.PreviewScene(scene, place, WIDTH / height, 0.55)
		end
	end
	function pic.Up(id)
		local open = P.OpenNow()
		local event = P.moment == "event" and open and open.event
		if event and event.of then
			for _, each in ipairs(event.of) do if each == id then return true end end
		end
		local row = P.rowOf[id]
		return row ~= nil and S.Up(row, P.facts)
	end
	function pic.Lit()
		local open = P.OpenNow()
		local id = open and (open.row and open.row.key or open.event and open.event.id)
		for _, f in ipairs(stage.frames) do
			local lit = P.hot == f.id or id == f.id
			if page.IsLit then lit = page.IsLit(f, P.hot, id) end
			f.edge:SetShown(lit)
			f.edge:SetAlpha(f.up and 1 or 0.45)
			local alpha = f.up and 1 or lit and 0.45 or page.faint or 0.16
			if f.shownAt ~= alpha then
				f.shownAt = alpha
				f.art:SetAlpha(alpha)
			end
		end
	end
	function pic.Paint()
		if page.demo then bar:Hide() else LayBar() end
		if picture:IsVisible() or not pic.painted then
			pic.painted = true
			for _, f in ipairs(stage.frames) do
				f.up = (page.Up or pic.Up)(f.id, f) and true or false
				if f.Paint then f.Paint(P.facts, f.up, P.moment) end
			end
			pic.Lit()
		end
		picture:SetAlpha(P.On() and 1 or 0.35)
	end
	-- (The page's own Layout asks this one, as its other pictures.)
	picture.Paint = function() end
	canvas.PinTop(picture, height, 16)
	kit.AddControl({ Refresh = function() end })
	page.picture(stage, Draw)
	return pic
end
