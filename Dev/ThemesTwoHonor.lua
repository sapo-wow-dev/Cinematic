-- Themes 2.0, Honor (Crimson made new; the user's pick, 2026-12-26): your, your target's, your pet's and your party's
-- frames in the game's own painted art. A cloth panel with a band for the name, a thin red rim; the laurel ring round
-- your portrait only, a plain steel ring round the others'.
-- The pictures it follows: Tools/style-lab/out/honor-1.png ("After"), honor-screen-2.png, honor-pet-close.png; the art
-- checked in game: Tools/tests/honor-art.md.
--
-- Its bars are its own, not the game's: the game's begin under the ring, where the first fifth of your health would
-- be hidden by the laurel. The game's art, bars and texts are see-through while it's on, and back as they were after;
-- its icons, buffs and debuffs stay. Raid-style party frames, target of target and focus are left alone.
-- Action bar 1 goes in steel with them; the other bars, menu buttons and bags stay the game's.
-- Health and power are secret in the game's hands, so they go from its calls straight into the bars, never read.
--
-- Cost: nothing until picked. Then unit events of the units shown only (a few a second each in a fight), each a call
-- or two and no table; no OnUpdate. Off: every event let go.
-- Dev copy only (CinematicDev.toc) until the release it goes in.
local _, ns = ...

local HONOR = { "Interface\\PVPFrame\\PvPHonorSystem", 1024, 1024 }
local STEEL = { "Interface\\FrameGeneral\\UIFrameVenthyr", 1024, 1024 }
local BANDS = { "Interface\\QuestFrame\\QuestLogCampaignHeaders", 2048, 1024 }
local HALL = { "Interface\\CovenantSanctum\\CovenantSanctumVenthyr", 2048, 1024 }
-- (By atlas: its file is laid out its own way on each client, rule any.texture.unitframe-sheet-differs.)
local FILL = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Status"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local CLAMP = "CLAMPTOBLACKADDITIVE"

local HEALTH = { 1, 0.17, 0.2 }
local MANA = { 0.5, 0.6, 0.88 }
local OFFLINE = { 0.5, 0.5, 0.5 }
local RED, GREEN, GRAY = { 1290, 284, 1660, 398 }, { 646, 144, 1016, 258 }, { 646, 8, 1016, 122 }
local SECOND_H = 7.5 -- (a third bar, for a druid's mana in a form: the panel grows by it and a gap)

-- The rows of a panel, down from its top: the name's middle, then each bar's top and height.
local BIG = { h = 50, band = 19.5, name = 9, percent = 30, health = { 20, 20 }, power = { 41.5, 8.5 },
	font = "GameFontHighlight", rim = 0.27 }
local SMALL = { h = 31, band = 12.5, name = 6, health = { 12.5, 11 }, power = { 25, 6 }, font = "GameFontHighlightSmall", rim = 0.2 }

-- A frame's numbers: points from its top left, down and right. cx, cy: the portrait's middle, the game's own.
-- r: the portrait. The panel (left, w) runs in under the ring, the bars (barLeft, barW) end or begin outside it.
-- up: levels over the game's frame, so its icons stay over ours. edge: how far the rim is outside the panel.
-- insets: the game's own click area; reach: ours, where it's wider.
local function Steel(spec, wide, right)
	local r = spec.r
	spec.top, spec.w, spec.edge = spec.cy - spec.rows.h / 2, wide + r * 0.45, 4
	if right then
		spec.left = spec.cx - r * 0.8 - spec.w
		spec.barLeft, spec.barW = spec.left, spec.cx - r * 1.25 - spec.left
	else
		spec.left, spec.barLeft = spec.cx + r * 0.8, spec.cx + r * 1.25
		spec.barW = spec.left + spec.w - spec.barLeft
	end
	spec.nameX = 6
	return spec
end
local SPECS = {
	player = { rows = BIG, cx = 54, cy = 49, r = 29.5, left = 80.5, top = 25, w = 171.5, barLeft = 112, barW = 140, nameX = 16,
		edge = 5, up = 1, band = RED, laurel = true, insets = { 6, 0, 4, 9 }, reach = { -6, 232 - 257, 0, 0 } },
	target = Steel({ rows = BIG, cx = 177, cy = 48, r = 26, up = 1, band = RED, mirror = true, level = true }, 132, true),
	pet = Steel({ rows = SMALL, cx = 23.5, cy = 23.5, r = 15, up = 0, band = GREEN, insets = { 7, 66, 6, 7 }, reach = { 0, -18, 0, 4 } }, 92),
	party = Steel({ rows = SMALL, cx = 25.5, cy = 24.5, r = 15, up = 0, band = GREEN, insets = { 0, 0, 0, 0 }, reach = { 0, -18, 0, 0 },
		role = true }, 92),
}

local Honor = { SPECS = SPECS }
ns.ThemesTwoHonor = Honor

local function Plain(value) return value ~= nil and not (issecretvalue and issecretvalue(value)) end

local function Cut(on, file, l, t, r, b, x, y, w, h, layer, sub)
	local tex = on:CreateTexture(nil, layer, nil, sub or 0)
	if file[4] then tex:SetTexture(file[1], file[4], file[5]) else tex:SetTexture(file[1]) end -- (4, 5: how it repeats)
	tex:SetTexCoord(l / file[2], r / file[2], t / file[3], b / file[3])
	tex:SetSize(w, h)
	tex:SetPoint("TOPLEFT", x, -y)
	return tex
end

-- The same, smooth. The game draws a big picture small by reading one spot of it a pixel, so thin lines break up into
-- dots (run qcbb5), and its files hold no smaller ones. So nx by ny copies, each reading a bit to the side, each weaker
-- (1, 1/2, 1/3...) so they come out as their average. The top one is at sub, the others in the layer's levels under it.
-- (Not SetTexture's filter: that crashes the game, see the rule in Tools/engine.)
local function Dots(on) -- (screen pixels to a point)
	local _, tall = GetPhysicalScreenSize()
	local scale = on:GetEffectiveScale()
	return Plain(scale) and type(tall) == "number" and math.max(scale * tall / 768, 0.1) or 1
end
local function Coords(tex, l, t, r, b)
	local file = tex.file
	local x = tex.dx * (r - l) / tex.w
	local y = tex.dy * (b - t) / tex.h
	tex:SetTexCoord((l + x) / file[2], (r + x) / file[2], (t + y) / file[3], (b + y) / file[3])
end
local function Soft(on, file, l, t, r, b, x, y, w, h, layer, sub, nx, ny)
	local list, dots, count = {}, Dots(on), nx * ny
	for j = 1, ny do
		for i = 1, nx do
			local n = #list + 1
			local tex = Cut(on, file, l, t, r, b, x, y, w, h, layer, sub - count + n)
			tex:SetAlpha(1 / n)
			-- (How far to the side it reads, in points; w and h: the size it was cut for.)
			tex.file, tex.w, tex.h, tex.dx, tex.dy = file, w, h, ((i - 0.5) / nx - 0.5) / dots, ((j - 0.5) / ny - 0.5) / dots
			Coords(tex, l, t, r, b)
			list[n] = tex
		end
	end
	return list
end

-- The red rim (2..205 x 240..347 in its file) round a box, cut in nine with its middle left out. Its corners are round.
local function MakeRim(on, scale, layer, sub)
	local rim, c = {}, 30 * scale
	local sx, sy = { 2, 32, 175, 205 }, { 240, 270, 317, 347 }
	for j = 1, 3 do
		for i = 1, 3 do
			if i ~= 2 or j ~= 2 then
				-- (Smooth across the line only: along it the picture is plain.)
				for _, tex in ipairs(Soft(on, STEEL, sx[i], sy[j], sx[i + 1], sy[j + 1], 0, 0, c, c, layer or "ARTWORK", sub or 5, i == 2 and 1 or 2, j == 2 and 1 or 2)) do
					tex.i, tex.j = i, j
					rim[#rim + 1] = tex
				end
			end
		end
	end
	return rim
end
local function PlaceRim(rim, x, y, w, h, scale)
	local c = 30 * scale
	for _, tex in ipairs(rim) do
		local i, j = tex.i, tex.j
		tex:SetSize(i == 2 and w - 2 * c or c, j == 2 and h - 2 * c or c)
		tex:SetPoint("TOPLEFT", x + (i == 1 and 0 or i == 2 and c or w - c), -(y + (j == 1 and 0 or j == 2 and c or h - c)))
	end
end

local function MakeBar(on, spec, y, h, color)
	local bar = CreateFrame("StatusBar", nil, on)
	-- (On the panel's own level, so the ring's layer is over it and the game's icons, a level up, over them all.)
	bar:SetFrameLevel(on:GetFrameLevel())
	bar:SetSize(spec.barW, h)
	bar:SetPoint("TOPLEFT", spec.barLeft, -y)
	bar:EnableMouse(false)
	bar.ground = bar:CreateTexture(nil, "BORDER", nil, 2)
	bar.ground:SetAllPoints()
	bar.ground:SetColorTexture(0.05, 0.04, 0.05, 0.94)
	bar:SetStatusBarTexture(FILL)
	bar:GetStatusBarTexture():SetDrawLayer("ARTWORK", 0)
	bar:SetStatusBarColor(color[1], color[2], color[3])
	return bar
end

-- A name's band: red, green or gray; the target's is mirrored, its portrait being on the right.
local function Band(f, band)
	if f.worn == band then return end
	f.worn = band
	local l, r = band[1], band[3]
	if f.spec.mirror then l, r = r, l end
	for _, tex in ipairs(f.band) do Coords(tex, l, band[2], r, band[4]) end
end

Honor.Band, Honor.RED, Honor.GREEN, Honor.GRAY = Band, RED, GREEN, GRAY -- (a test's board)

-- The whole look on any frame of the game's size for that kind (the real one, or a small one of the page's).
function Honor.Draw(on, spec)
	spec = spec or SPECS.player
	local rows, cx, cy, r = spec.rows, spec.cx, spec.cy, spec.r
	local f = CreateFrame("Frame", nil, on)
	f.spec = spec
	f:SetAllPoints(on)
	f:SetFrameLevel(on:GetFrameLevel() + spec.up)
	f:EnableMouse(false)
	local out = spec.edge - 2
	f.cloth = Cut(f, HONOR, 20, 20, 20 + (spec.w + 2 * out) * 2, 20 + (rows.h + 2 * out) * 2, spec.left - out, spec.top - out,
		spec.w + 2 * out, rows.h + 2 * out, "BACKGROUND")
	f.band = Soft(f, BANDS, 0, 0, 1, 1, spec.left, spec.top - 1, spec.w, rows.band, "BORDER", 0, 2, 2)
	Band(f, spec.band)
	f.health = MakeBar(f, spec, spec.top + rows.health[1], rows.health[2], HEALTH)
	f.power = MakeBar(f, spec, spec.top + rows.power[1], rows.power[2], MANA)
	f.rim = MakeRim(f, rows.rim)
	-- (The steel ring's hole is a gray glass in its picture: the face goes over it. The laurel's is a hole, face under.)
	local k
	if spec.laurel then
		k = r / 53
		f.ring = Cut(f, HONOR, 650, 10, 888, 208, cx + (650 - 769) * k, cy + (10 - 108.5) * k, 238 * k, 198 * k, "OVERLAY", 1)
	else
		k = r / 89.5
		f.ring = Soft(f, HALL, 55, 638, 291, 873, cx + (55 - 173.3) * k, cy + (638 - 755) * k, 236 * k, 235 * k, "OVERLAY", 0, 3, 3)[9]
	end
	f.face = f:CreateTexture(nil, "OVERLAY", nil, spec.laurel and 0 or 1)
	f.face:SetSize(2.04 * r, 2.04 * r)
	f.face:SetPoint("CENTER", f, "TOPLEFT", cx, -cy)
	local mask = f:CreateMaskTexture()
	mask:SetTexture(CIRCLE, CLAMP, CLAMP)
	mask:SetAllPoints(f.face)
	f.face:AddMaskTexture(mask)
	local function Text(font, point, x, y)
		local text = f:CreateFontString(nil, "OVERLAY", font, 2)
		text:SetPoint(point, f, "TOPLEFT", x, -y)
		text:SetTextColor(1, 0.92, 0.8)
		return text
	end
	f.name = Text(rows.font, "LEFT", spec.barLeft + spec.nameX, spec.top + rows.name)
	f.name:SetWidth(spec.barW - spec.nameX - (spec.level and 34 or spec.role and 20 or 4))
	f.name:SetJustifyH("LEFT")
	f.name:SetWordWrap(false)
	if rows.percent then f.percent = Text("GameFontHighlightSmall", "LEFT", spec.barLeft + spec.nameX, spec.top + rows.percent) end
	if spec.laurel then f.level = Text("GameFontNormalSmall", "CENTER", cx + 0.5, cy + 68.5 * k)
	elseif spec.level then f.level = Text("GameFontNormalSmall", "RIGHT", spec.barLeft + spec.barW - 4, spec.top + rows.name) end
	if f.level then f.level:SetTextColor(1, 0.82, 0) end
	Honor.Grow(f, false)
	return f
end

-- The panel with or without the third bar.
function Honor.Grow(f, second)
	if f.grown == second then return end
	f.grown = second
	local spec = f.spec
	local more = second and SECOND_H + 1.5 or 0
	if second and not f.second then f.second = MakeBar(f, spec, spec.top + 51.5, SECOND_H, MANA) end
	if f.second then f.second:SetShown(second) end
	f.cloth:SetHeight(spec.rows.h + 2 * (spec.edge - 2) + more)
	PlaceRim(f.rim, spec.left - spec.edge, spec.top - spec.edge, spec.w + 2 * spec.edge, spec.rows.h + 2 * spec.edge + more, spec.rows.rim)
end

-- The page's small one: numbers that never change, your face.
function Honor.Preview(on)
	local f = Honor.Draw(on)
	f.health:SetMinMaxValues(0, 1)
	f.health:SetValue(0.82)
	f.power:SetMinMaxValues(0, 1)
	f.power:SetValue(0.55)
	f.name:SetText((UnitName("player")))
	f.level:SetText(UnitLevel("player"))
	return f
end

-- The real ones: one record for each of the game's frames, { key, host, f, events, fixed }.
local worn, wearing = {}, false -- (worn: host -> its record)

local function Unit(o) return o.fixed or o.host.unit or o.host.unitToken or o.key end -- (the vehicle driven, while driving one)

local function Flow(bar, value, snap)
	local ease = not snap and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
	if ease then bar:SetValue(value, ease) else bar:SetValue(value) end
end
local function Fill(bar, value, most, snap)
	-- (No power at all, as most beasts: a bar from 0 to 0 would be drawn full.)
	if Plain(most) and most <= 0 then value, most = 0, 1 end
	bar:SetMinMaxValues(0, most)
	Flow(bar, value, snap)
end
local function Health(o, snap)
	local unit, f = Unit(o), o.f
	Fill(f.health, UnitHealth(unit), UnitHealthMax(unit), snap)
	if f.percent and UnitHealthPercent and CurveConstants then
		f.percent:SetFormattedText("%d%%", UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
	end
end
local function Power(o, snap)
	local unit, f = Unit(o), o.f
	Fill(f.power, UnitPower(unit), UnitPowerMax(unit), snap)
	if f.grown then Fill(f.second, UnitPower(unit, o.secondType), UnitPowerMax(unit, o.secondType), snap) end
end
local function Tint(bar, token)
	local color = Plain(token) and token ~= "MANA" and _G.PowerBarColor and _G.PowerBarColor[token]
	if color and color.r then bar:SetStatusBarColor(color.r, color.g, color.b) else bar:SetStatusBarColor(MANA[1], MANA[2], MANA[3]) end
end
local function Kind(o)
	local _, token = UnitPowerType(Unit(o))
	Tint(o.f.power, token)
	if o.key == "player" then
		-- (The game's own second bar says whether you have one, and of what.)
		local second = _G.AlternatePowerBar
		local on = second and second:IsShown() and type(second.powerType) == "number" or false
		Honor.Grow(o.f, on)
		if on then
			o.secondType = second.powerType
			Tint(o.f.second, second.powerName)
		end
	end
	Power(o, true)
end
local function Level(o, now)
	local text, unit = o.f.level, Unit(o)
	if not text then return end
	local level = now or UnitLevel(unit)
	if not o.f.spec.level then return text:SetText(level) end
	-- (The target's: the game's own skull and dragon are see-through, so ?? for a skull and + for an elite.)
	local rank = UnitClassification(unit)
	if Plain(level) and level <= 0 then text:SetText("??")
	else text:SetFormattedText(Plain(rank) and rank:find("elite") and "%d+" or "%d", level) end
	local foe = UnitCanAttack("player", unit)
	local color = Plain(foe) and foe and Plain(level) and _G.GetCreatureDifficultyColor and _G.GetCreatureDifficultyColor(level)
	if color then text:SetTextColor(color.r, color.g, color.b) else text:SetTextColor(1, 0.82, 0) end
end
-- The target's band: red for an enemy, green for a friend, gray for neither or someone else's kill.
local function Side(o)
	if o.key ~= "target" then return end
	local unit = Unit(o)
	local taken, how = UnitIsTapDenied and UnitIsTapDenied(unit), UnitReaction(unit, "player")
	if Plain(taken) and taken then Band(o.f, GRAY)
	elseif Plain(how) then Band(o.f, how >= 5 and GREEN or how == 4 and GRAY or RED)
	else Band(o.f, RED) end
end
local function Online(o)
	if o.key ~= "party" then return end
	local on = UnitIsConnected(Unit(o))
	local gone = Plain(on) and not on
	local color = gone and OFFLINE or HEALTH
	o.f.health:SetStatusBarColor(color[1], color[2], color[3])
	o.f.face:SetDesaturated(gone)
end
local function Who(o)
	local unit = Unit(o)
	local name, last = UnitName(unit)
	-- (Forever's players have two names; retail's second is the realm.)
	if last and not ns.isRetail then o.f.name:SetFormattedText("%s %s", name, last) else o.f.name:SetText(name) end
	Level(o)
	Side(o)
	Online(o)
	SetPortraitTexture(o.f.face, unit)
end
local function Refresh(o)
	if not UnitExists(Unit(o)) then return end
	Who(o)
	Health(o, true)
	Kind(o)
end
Honor.Refresh = Refresh

-- The game's own parts, see-through while ours is on. The boxes stay at the alpha set; a texture's or a name's comes
-- back with a color or a blink of the game's, so those are held.
local held, holding = setmetatable({}, { __mode = "k" }), false
local function Hold(region)
	if holding or not held[region] then return end
	holding = true
	region:SetAlpha(0)
	holding = false
end
local function Clear(region, clear)
	if not region then return end
	if region.SetVertexColor then
		if clear and held[region] == nil then
			hooksecurefunc(region, "SetAlpha", Hold)
			hooksecurefunc(region, "SetVertexColor", Hold)
		end
		held[region] = clear
	end
	region:SetAlpha(clear and 0 or 1)
end
local PARTS = {
	player = function(host, clear)
		local content = host.PlayerFrameContent
		Clear(host.PlayerFrameContainer, clear)
		Clear(content.PlayerFrameContentMain, clear)
		Clear(content.PlayerFrameContentContextual and content.PlayerFrameContentContextual.PlayerPortraitCornerIcon, clear)
	end,
	target = function(host, clear)
		local content = host.TargetFrameContent
		Clear(host.TargetFrameContainer, clear)
		Clear(content.TargetFrameContentMain, clear)
		Clear(content.TargetFrameContentContextual and content.TargetFrameContentContextual.HighLevelTexture, clear)
	end,
	pet = function(_, clear)
		for _, name in ipairs({ "PetPortrait", "PetFrameTexture", "PetFrameFlash", "PetAttackModeTexture", "PetName", "PetFrameHealthBar",
			"PetFrameManaBar" }) do Clear(_G[name], clear) end
	end,
	party = function(host, clear)
		for _, key in ipairs({ "Portrait", "Texture", "VehicleTexture", "Flash", "Name", "HealthBarContainer", "ManaBar" }) do
			Clear(host[key], clear)
		end
		Clear(host.PartyMemberOverlay and host.PartyMemberOverlay.Status, clear)
	end,
}

-- The game's icons at a small frame's right end, where our panel is 18 points longer: out of its way, or back.
local function Aside(o)
	local more = wearing and 18 or 0
	if o.key == "pet" and _G.PetFrameHappiness then
		_G.PetFrameHappiness:ClearAllPoints()
		_G.PetFrameHappiness:SetPoint("LEFT", o.host, "RIGHT", more, 0)
	elseif o.key == "party" then
		local away, over = o.host.NotPresentIcon, o.host.PartyMemberOverlay
		if away then
			away:ClearAllPoints()
			away:SetPoint("LEFT", o.host, "RIGHT", 2 + more, -2)
		end
		if over and over.RoleIcon then -- (into the name's band)
			over.RoleIcon:ClearAllPoints()
			over.RoleIcon:SetPoint("TOPRIGHT", over, "TOPRIGHT", wearing and 12 or -5, wearing and -9 or ns.isRetail and -5 or -7)
		end
	end
end

-- Action bar 1 in steel, a red rim round each button (its picture: Tools/style-lab/out/honor-bar.png). The steel goes
-- where the game's own border is: under the XP line, beside the menu buttons, there's no more room. The game's border,
-- dividers, button frames and griffins are see-through meanwhile. The other bars are left alone.
-- Our panel hangs on the first button's holder, never on the bar: the bar measures all it holds, in fights too, and a
-- frame of ours among them could get it blocked.
local RAIL = { STEEL[1], 1024, 1024, "REPEAT", "CLAMP" }
local SIDE = { "Interface\\FrameGeneral\\UIFrameVenthyrVertical", 64, 256, "CLAMP", "REPEAT" }
local STEEL_SCALE, BUTTON_RIM = 0.2, 0.24
local CORNER, THICK = 166, 30 -- (the steel's corners and straight parts, in its file's pixels)

-- The straight parts repeat, so how much of the picture they read goes with the panel's length.
local function StretchSteel(steel)
	local wide, tall = steel:GetSize()
	if not (Plain(wide) and Plain(tall)) then return end
	local across, down = wide - 2 * CORNER, tall - 2 * CORNER
	for _, rail in ipairs(steel.rails) do
		local length = rail.down and down or across
		for _, tex in ipairs(rail) do
			tex:SetShown(length > 0)
			if length > 0 then
				if rail.down then
					tex.h = length
					Coords(tex, rail.from, 0, rail.from + THICK, length)
				else
					tex.w = length
					Coords(tex, 0, rail.from, length, rail.from + THICK)
				end
			end
		end
	end
end
local function MakeSteel(on)
	local steel = CreateFrame("Frame", nil, on) -- (its lengths are the art's pixels)
	steel:SetScale(STEEL_SCALE)
	steel:SetAllPoints(on)
	steel:SetFrameLevel(on:GetFrameLevel())
	steel:EnableMouse(false)
	-- (One mask cut in nine rounds the four square corners, run qddf0.)
	local mask = steel:CreateMaskTexture()
	mask:SetTexture(ns.TEXTURES .. "ActionRoundedMask", CLAMP, CLAMP)
	mask:SetTextureSliceMargins(40, 40, 40, 40)
	mask:SetAllPoints(steel)
	for _, corner in ipairs({ { "TOPLEFT", 518 }, { "TOPRIGHT", 854 }, { "BOTTOMLEFT", 350 }, { "BOTTOMRIGHT", 686 } }) do
		for _, tex in ipairs(Soft(steel, STEEL, 1, corner[2], 1 + CORNER, corner[2] + CORNER, 0, 0, CORNER, CORNER, "ARTWORK", 7, 3, 3)) do
			tex:ClearAllPoints()
			tex:SetPoint(corner[1])
			tex:AddMaskTexture(mask)
		end
	end
	steel.rails = {}
	for _, r in ipairs({ { "TOP", 1 }, { "BOTTOM", 33 }, { "LEFT", 1, true }, { "RIGHT", 33, true } }) do
		local side, from, down = r[1], r[2], r[3]
		local rail = Soft(steel, down and SIDE or RAIL, 0, 0, 1, 1, 0, 0, THICK, THICK, "BORDER", 7, down and 3 or 1, down and 1 or 3)
		rail.from, rail.down = from, down
		for _, tex in ipairs(rail) do
			tex:ClearAllPoints()
			if down then
				tex:SetPoint("TOP" .. side, 0, -CORNER)
				tex:SetPoint("BOTTOM" .. side, 0, CORNER)
			else
				tex:SetPoint(side .. "LEFT", CORNER, 0)
				tex:SetPoint(side .. "RIGHT", -CORNER, 0)
			end
		end
		steel.rails[#steel.rails + 1] = rail
	end
	steel:SetScript("OnSizeChanged", StretchSteel)
	return steel
end

-- The game's own parts of it. What they're set to meanwhile (CineMode fades the border and griffins) is kept, not shown,
-- and is what they go back to.
local veiled, asked, veiling = {}, {}, false
local function Veil(region)
	if not region or veiled[region] then return end
	if asked[region] == nil then
		local function Again(self)
			if veiling or not veiled[self] then return end
			veiling = true
			self:SetAlpha(0)
			veiling = false
		end
		hooksecurefunc(region, "SetAlpha", function(self, alpha)
			if veiling then return end
			asked[self] = Plain(alpha) and alpha or 1
			Again(self)
		end)
		if region.SetVertexColor then hooksecurefunc(region, "SetVertexColor", Again) end
	end
	local now = region:GetAlpha()
	asked[region] = Plain(now) and now or 1
	veiled[region] = true
	veiling = true
	region:SetAlpha(0)
	veiling = false
end
local function Unveil()
	veiling = true
	for region in pairs(veiled) do
		veiled[region] = nil
		region:SetAlpha(asked[region])
	end
	veiling = false
end

local bar -- { host, panel, rims, grounds, on }
local function Dividers()
	if not (bar and bar.on) then return end
	for _, key in ipairs({ "HorizontalDividersPool", "VerticalDividersPool" }) do
		local pool = bar.host[key]
		if pool then for divider in pool:EnumerateActive() do Veil(divider) end end
	end
end
-- Whose bar 1 is it? Nil: the game's own, ours to dress. Else why not.
function Honor.BarTaken()
	local host, first = _G.MainActionBar, _G.ActionButton1
	local holder = first and first:GetParent()
	if not (host and host.BorderArt and holder and holder ~= host and holder:GetParent() == host) then return "not the game's own bar 1" end
	local other = ns.ActionBarsSkinnedBy and ns.ActionBarsSkinnedBy()
	if other then return other .. " dresses the buttons" end
	if ns.StyleOn and ns.StyleOn("abStyle") then return "Action Bars Style is on" end
end
local function MakeBar1()
	local host, holder = _G.MainActionBar, _G.ActionButton1:GetParent()
	local panel = CreateFrame("Frame", nil, holder)
	panel:SetFrameLevel(host:GetFrameLevel())
	panel:SetPoint("TOPLEFT", host, "TOPLEFT", -6, 6) -- (the game's border's own place)
	panel:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 4, -5)
	panel:EnableMouse(false)
	local cloth = Cut(panel, HONOR, 20, 20, 620, 132, 0, 0, 1, 1, "BACKGROUND")
	cloth:ClearAllPoints()
	cloth:SetPoint("TOPLEFT", 2, -2)
	cloth:SetPoint("BOTTOMRIGHT", -2, 2)
	bar = { host = host, panel = panel, steel = MakeSteel(panel), rims = {}, grounds = {} }
	for i = 1, 12 do
		local button = _G["ActionButton" .. i]
		if button then
			-- (Where the game's frame for it was drawn, so its texts, sweeps and glows stay over it.)
			local rim = MakeRim(button, BUTTON_RIM, "OVERLAY", 0)
			PlaceRim(rim, 0, 0, button:GetWidth(), button:GetHeight(), BUTTON_RIM)
			local ground = button:CreateTexture(nil, "BACKGROUND", nil, -8)
			ground:SetPoint("TOPLEFT", 2, -2)
			ground:SetPoint("BOTTOMRIGHT", -2, 2)
			ground:SetColorTexture(0.05, 0.04, 0.05, 0.8)
			bar.rims[i], bar.grounds[i] = rim, ground
		end
	end
	if host.UpdateDividers then hooksecurefunc(host, "UpdateDividers", Dividers) end
end
local function WearBar(on)
	on = on and not Honor.BarTaken() or false
	if on == (bar ~= nil and bar.on or false) then return end
	if on and not bar then MakeBar1() end
	bar.on = on
	bar.panel:SetShown(on)
	for i, rim in pairs(bar.rims) do
		for _, tex in ipairs(rim) do tex:SetShown(on) end
		bar.grounds[i]:SetShown(on)
	end
	if not on then return Unveil() end
	Veil(bar.host.BorderArt)
	Veil(bar.host.EndCaps)
	for i in pairs(bar.rims) do
		local button = _G["ActionButton" .. i]
		Veil(button:GetNormalTexture())
		Veil(button.SlotArt)
		Veil(button.SlotBackground)
	end
	Dividers()
	StretchSteel(bar.steel)
end
function Honor.Bar() return bar end -- (what a test reads)

-- Our panels reach past the game's frames: clicks there too. Locked in fights, so then it waits for the end; the action
-- bar with it.
local after = CreateFrame("Frame")
local function Clicks()
	if InCombatLockdown() then
		after:RegisterEvent("PLAYER_REGEN_ENABLED")
		return
	end
	after:UnregisterEvent("PLAYER_REGEN_ENABLED")
	for host, o in pairs(worn) do
		local spec = o.f.spec
		if spec.reach then
			local area = wearing and spec.reach or spec.insets
			host:SetHitRectInsets(area[1], area[2], area[3], area[4])
		end
	end
	WearBar(wearing)
end

local function OnEvent(events, event, arg)
	local o = events.o
	if not (wearing and o.host:IsVisible()) then return end -- (shown again: OnShow brings it up to date)
	if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
		if arg == Unit(o) then Health(o) end
	elseif event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
		if arg == Unit(o) then Power(o) end
	elseif event == "PLAYER_LEVEL_UP" then Level(o, arg)
	elseif event == "UNIT_PORTRAIT_UPDATE" or event == "PORTRAITS_UPDATED" then SetPortraitTexture(o.f.face, Unit(o))
	elseif event == "UNIT_FACTION" then Side(o)
	elseif event == "UNIT_CONNECTION" then Online(o)
	else -- (a new target or pet, a form, a vehicle, a new zone: the game's own frame first, then ours by it)
		Refresh(o)
		if event ~= "PLAYER_TARGET_CHANGED" then C_Timer.After(0, o.Soon) end
	end
end

-- Events every frame listens to, for its own units; then what only one kind needs.
Honor.EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
	"UNIT_PORTRAIT_UPDATE", "PORTRAITS_UPDATED", "UNIT_NAME_UPDATE", "PLAYER_ENTERING_WORLD" }
Honor.MORE = {
	player = { "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "PLAYER_LEVEL_UP" },
	target = { "PLAYER_TARGET_CHANGED", "UNIT_FACTION", "UNIT_LEVEL" },
	pet = { "UNIT_PET", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" },
	party = { "UNIT_CONNECTION", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" },
}
local function Listen(o)
	local one, two = o.key, nil
	if o.key == "player" then two = "vehicle"
	elseif o.key == "pet" then two = "player"
	elseif o.key == "party" then one, two = o.host.unitToken, o.host.petUnitToken end
	if not one or o.listens == one then return end
	o.listens = one
	for _, list in ipairs({ Honor.EVENTS, Honor.MORE[o.key] }) do
		for _, event in ipairs(list) do
			if not event:find("^UNIT_") then o.events:RegisterEvent(event)
			elseif two then o.events:RegisterUnitEvent(event, one, two)
			else o.events:RegisterUnitEvent(event, one) end
		end
	end
end

-- A frame of the game's (or a test's stand-in, with the unit it shows) in Honor.
function Honor.Make(key, host, fixed)
	local o = { key = key, host = host, fixed = fixed, f = Honor.Draw(host, SPECS[key]) }
	o.Soon = function() if wearing and host:IsVisible() then Refresh(o) end end
	return o
end
local function PutOn(key, host)
	local o = worn[host]
	if not o then
		o = Honor.Make(key, host)
		worn[host] = o
		o.events = CreateFrame("Frame")
		o.events.o = o
		o.events:SetScript("OnEvent", OnEvent)
		host:HookScript("OnShow", o.Soon)
		-- (The game deals its party frames out anew, and sets their icons back, here.)
		if key == "party" and host.UpdateArt then
			hooksecurefunc(host, "UpdateArt", function()
				if not wearing then return end
				Listen(o)
				Aside(o)
				o.Soon()
			end)
		end
	end
	if o.on then return end
	o.on = true
	o.f:Show()
	PARTS[key](host, true)
	Aside(o)
	Listen(o)
	Refresh(o)
end

local function Members()
	local pool = _G.PartyFrame and _G.PartyFrame.PartyMemberFramePool
	if not pool or ns.RaidStyleParty and ns.RaidStyleParty() then return end
	for host in pool:EnumerateActive() do PutOn("party", host) end
end
after:SetScript("OnEvent", function(_, event)
	if event == "GROUP_ROSTER_UPDATE" and wearing then Members() end
	Clicks()
end)

-- All its files on this client? (An id is nil for a file the game doesn't have.)
function Honor.HasArt()
	if not GetFileIDFromPath then return true end
	for _, file in ipairs({ HONOR, STEEL, BANDS, HALL, SIDE }) do
		if not GetFileIDFromPath(file[1]) then return false end
	end
	return true
end

function Honor.Wear(on)
	on = on and true or false
	if on == wearing then return true end
	if on and not Honor.HasArt() then return false, "this client has no Honor art" end
	wearing = on
	if on then
		after:RegisterEvent("GROUP_ROSTER_UPDATE")
		PutOn("player", _G.PlayerFrame)
		if _G.TargetFrame and _G.TargetFrame.TargetFrameContainer then PutOn("target", _G.TargetFrame) end
		if _G.PetFrame and _G.PetPortrait then PutOn("pet", _G.PetFrame) end
		Members()
	else
		after:UnregisterEvent("GROUP_ROSTER_UPDATE")
		for host, o in pairs(worn) do
			o.on, o.listens = false, nil
			o.events:UnregisterAllEvents()
			o.f:Hide()
			PARTS[o.key](host, false)
			Aside(o)
		end
	end
	Clicks()
	return true
end

-- What a test reads: a frame's own (yours without a key; a party frame by its host), whether it's worn, its record.
function Honor.State(key, host)
	for on, o in pairs(worn) do
		if o.key == (key or "player") and (not host or host == on) then return o.f, wearing, o end
	end
	return nil, wearing
end
