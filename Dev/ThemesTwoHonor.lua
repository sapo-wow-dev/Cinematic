-- Themes 2.0, Honor (Crimson made new; the user's pick, 2026-12-26): your, your target's, your pet's and your party's
-- frames in the game's own painted art: the game's own frames, gray and tinted to steel, a painted band behind the name
-- and bars in their boxes. Yours has the laurel's leaves out from behind its ring (the picture:
-- Tools/style-lab/out/honor-guide.png, A). The others hang on the game's own parts, so a rare's frame, an elite's
-- dragon, a small mob's or a vehicle's shape come with them. The art checked in game: Tools/tests/honor-art.md.
--
-- Its bars are its own, not the game's. The game's art, bars and texts are see-through while it's on, and back as they were after;
-- its icons, buffs and debuffs stay. Raid-style party frames are left alone.
-- Action bar 1 goes in steel with them; the rest of the screen: Dev/ThemesTwoPanels.lua.
-- Health and power are secret in the game's hands, so they go from its calls straight into the bars, never read.
--
-- Cost: nothing until picked. Then unit events of the units shown only (a few a second each in a fight), each a call
-- or two and no table; no OnUpdate. A target of target: 5 looks a second while it's up. Off: every event let go.
-- Dev copy only (CinematicDev.toc) until the release it goes in.
local _, ns = ...

local HONOR = { "Interface\\PVPFrame\\PvPHonorSystem", 1024, 1024 }
local STEEL = { "Interface\\FrameGeneral\\UIFrameVenthyr", 1024, 1024 }
local BANDS = { "Interface\\QuestFrame\\QuestLogCampaignHeaders", 2048, 1024 }
-- (By atlas: its file is laid out its own way on each client, rule any.texture.unitframe-sheet-differs.)
local FILL = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Status"
local HEALTH_CUT, POWER_CUT = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Mask", "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Mask"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local CLAMP = "CLAMPTOBLACKADDITIVE"

local HEALTH = { 1, 0.17, 0.2 }
local MANA = { 0.5, 0.6, 0.88 }
local OFFLINE = { 0.5, 0.5, 0.5 }
-- (The game's own frame, by atlas: another shape on each client. The second for a druid's third bar.)
local FRAME, FRAME_MORE = "UI-HUD-UnitFrame-Player-PortraitOn", "UI-HUD-UnitFrame-Player-PortraitOn-ClassResource"
local STEEL_TINT = { 1, 0.92, 0.98 }
local RED, GREEN, GRAY = { 1290, 284, 1660, 398 }, { 646, 144, 1016, 258 }, { 646, 8, 1016, 122 }

-- A frame's numbers. band: the name's color at first. up: levels over the game's frame, so its icons stay over ours.
-- name: the name's cell in the game's art, from the frame's top left: x, y, wide, high. The others' from the top left of
-- the game's picture, measured in screenshots of Forever's; retail's from its code.
local SPECS = {
	-- (Its boxes are the game's own, x, y, wide, high: the bars from its code, bigger than what shows: the game's mask cuts them.)
	player = { own = true, cx = 54, cy = 49, r = 29.4, up = 1, band = RED, box = ns.isRetail and
		{ name = { 86, 28, 123, 12 }, health = { 85, 41, 124, 19 }, power = { 85, 61, 124, 10 }, second = { 85, 73, 124, 9 } } or
		{ name = { 89.5, 27.5, 121, 14.5 }, health = { 87, 43, 124, 20 }, power = { 87, 61, 124, 10 }, second = { 87, 73, 124, 9 } } },
	-- (more: how much wider than the game's a bar is, left and right: the fill's picture has an empty edge. small: a small
	-- mob's cell.)
	target = { up = 1, band = RED, mirror = true, fill = "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health-Status",
		name = ns.isRetail and { 4, 10, 125, 12 } or { 4.5, 10.5, 121, 15.5 }, small = { 4, 9.5, 104, 13 }, health = { 0, 0 }, power = { 0, 0 } },
	-- (The party's fill: the pet's own is green, not gray.)
	pet = { up = 0, band = GREEN, fill = "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Status", name = { 45.5, 6, 69, 10.5 },
		health = { 3, 1 }, power = { -1, 0 } },
	party = { up = 0, band = GREEN, fill = "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Status", name = { 45.5, 6, 69, 10.5 },
		health = { 3, 0 }, power = { 0, 0 } },
	-- (quiet: no numbers on its bars, as the game's. bare: the frame, a face and a health bar, no more.)
	tot = { up = 0, band = GRAY, side = true, quiet = true, fill = "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Status",
		name = { 45.5, 6, 69, 10.5 }, health = { 3, 1 }, power = { -1, 0 } },
	-- (The party's frame at half its size.)
	partypet = { up = 0, band = GREEN, quiet = true, bare = true, fill = "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Status",
		name = { 22.75, 3, 34.5, 5.25 }, health = { 0, 0 } },
}
SPECS.target.side = true
SPECS.focus = SPECS.target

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

local function MakeBar(on, x, y, w, h, color)
	local bar = CreateFrame("StatusBar", nil, on)
	-- (On the panel's own level, so the ring's layer is over it and the game's icons, a level up, over them all.)
	bar:SetFrameLevel(on:GetFrameLevel())
	bar:SetSize(w, h)
	bar:SetPoint("TOPLEFT", x, -y)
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

local function Base(on, spec)
	local f = CreateFrame("Frame", nil, on)
	f.spec = spec
	f:SetAllPoints(on)
	f:SetFrameLevel(on:GetFrameLevel() + spec.up)
	f:EnableMouse(false)
	return f
end
local function Text(f, font, point, x, y)
	local text = f:CreateFontString(nil, "OVERLAY", font, 2)
	text:SetPoint(point, f, "TOPLEFT", x, -y)
	text:SetTextColor(1, 0.92, 0.8)
	return text
end
local function Round(f, tex, x, y, wide) -- (a round mask over it)
	local mask = f:CreateMaskTexture()
	mask:SetTexture(CIRCLE, CLAMP, CLAMP)
	mask:SetSize(wide, wide)
	mask:SetPoint("CENTER", f, "TOPLEFT", x, -y)
	tex:AddMaskTexture(mask)
end

-- What's under a level circle, cut away: in a fade the ring would show through it. r: the circle's, to inside its rim.
local function Hole(f, at, r, ...)
	local hole = f:CreateMaskTexture()
	hole:SetTexture(ns.TEXTURES .. "HonorHoleMask", "CLAMP", "CLAMP") -- (white past its edge)
	hole:SetSize(r / 0.355, r / 0.355)
	hole:SetPoint("CENTER", at)
	for i = 1, select("#", ...) do select(i, ...):AddMaskTexture(hole) end
	return hole
end

-- One of your bars, cut to its box by the game's own mask for it, up and h as the game's. (Never a clipping frame: the
-- panel is drawn over what's in it, rule forever.frame.clipschildren-under-parent.) No ground: the panel is dark there.
local function BoxBar(f, box, color, atlas, up, h)
	local bar = MakeBar(f, box[1], box[2], box[3], box[4], color)
	bar.ground:Hide()
	bar.cut = bar:CreateMaskTexture()
	bar.cut:SetAtlas(atlas, true, nil, nil, CLAMP, CLAMP)
	bar.cut:SetPoint("TOPLEFT", -2, up)
	if h then bar.cut:SetHeight(h) end
	bar:GetStatusBarTexture():AddMaskTexture(bar.cut)
	return bar
end

-- Yours: the game's own frame in steel, your face under it, the laurel's leaves behind. CineMode fades it piece by piece
-- (SetIsFrameBuffer can't: rule forever.frame.framebuffer-bars-dont-fade), so pieces aren't laid over each other: the
-- laurel's own ring, and what the panel covers, are cut out of its picture.
local function DrawOwn(on, spec)
	local f, box, cx, cy = Base(on, spec), spec.box, spec.cx, spec.cy
	local k, b = 0.424, 0.46
	f.leaves = Cut(f, HONOR, 650, 10, 888, 208, cx + (650 - 769) * k, cy + (10 - 108.5) * k, 238 * k, 198 * k, "BACKGROUND", 1)
	local cut = f:CreateMaskTexture()
	cut:SetTexture(ns.TEXTURES .. "HonorLeavesMask", CLAMP, CLAMP)
	cut:SetAllPoints(f.leaves)
	f.leaves:AddMaskTexture(cut)
	f.face = f:CreateTexture(nil, "BACKGROUND", nil, 2)
	f.face:SetSize(2.04 * spec.r, 2.04 * spec.r)
	f.face:SetPoint("CENTER", f, "TOPLEFT", cx, -cy)
	Round(f, f.face, cx, cy, 2.04 * spec.r)
	f.frame = f:CreateTexture(nil, "BORDER", nil, 0)
	f.frame:SetTexelSnappingBias(0) -- (as the game draws it)
	f.frame:SetSnapToPixelGrid(false)
	local n = box.name
	f.band = Soft(f, BANDS, 0, 0, 1, 1, n[1], n[2], n[3], n[4], "BORDER", 5, 1, 1) -- (one: copies fade unevenly)
	Band(f, spec.band)
	f.health = BoxBar(f, box.health, HEALTH, HEALTH_CUT, 6, 32)
	f.power = BoxBar(f, box.power, MANA, POWER_CUT, 2)
	-- (The laurel's own little disc for the level, over the ring.)
	f.disc = Cut(f, HONOR, 745, 153, 793, 201, cx - 24 * b, cy + 31 - 24 * b, 48 * b, 48 * b, "OVERLAY", 1)
	Round(f, f.disc, cx, cy + 31, 17.6)
	Hole(f, f.disc, 8.2, f.frame, f.face, f.leaves)
	local middle = n[1] + n[3] / 2
	f.name = Text(f, "GameFontHighlightSmall", "CENTER", middle, n[2] + n[4] / 2)
	f.name:SetWidth(n[3] - 6)
	f.name:SetWordWrap(false)
	f.healthText = Text(f, "TextStatusBarText", "CENTER", middle, box.health[2] + box.health[4] / 2)
	f.powerText = Text(f, "TextStatusBarText", "CENTER", middle, box.power[2] + box.power[4] / 2)
	f.level = Text(f, "GameFontNormalSmall", "CENTER", cx + 0.5, cy + 31)
	f.level:SetTextColor(1, 0.82, 0)
	Honor.Grow(f, false)
	return f
end

-- The game's parts each of the others hangs on. (Only hung on and looked at, never changed but for their alpha.)
local LIVE = {
	target = function(host)
		local box, main = host.TargetFrameContainer, host.TargetFrameContent.TargetFrameContentMain
		local health, power = main.HealthBarsContainer, main.ManaBar
		return { frame = box.FrameTexture, face = box.Portrait, dragon = box.BossPortraitFrameTexture, health = health.HealthBar,
			healthCut = health.HealthBarMask, power = power, powerCut = power.ManaBarMask, disc = main.LevelBackgroundCircle, level = main.LevelText }
	end,
	pet = function()
		return { frame = _G.PetFrameTexture, face = _G.PetPortrait, health = _G.PetFrameHealthBar, healthCut = _G.PetFrameHealthBarMask,
			power = _G.PetFrameManaBar, powerCut = _G.PetFrameManaBarMask }
	end,
	party = function(host)
		local health, power = host.HealthBarContainer, host.ManaBar
		return { frame = host.Texture, vehicle = host.VehicleTexture, face = host.Portrait, health = health.HealthBar,
			healthCut = health.HealthBarMask, power = power, powerCut = power.ManaBarMask,
			role = host.PartyMemberOverlay and host.PartyMemberOverlay.RoleIcon }
	end,
	tot = function(host)
		return { frame = host.FrameTexture, face = host.Portrait, health = host.HealthBar, healthCut = host.HealthBar.HealthBarMask,
			power = host.ManaBar, powerCut = host.ManaBar.ManaBarMask }
	end,
	partypet = function(host) return { frame = host.Texture, face = host.Portrait, health = host.HealthBar } end,
}
LIVE.focus = LIVE.target

local TARGET_FULL = "UI-HUD-UnitFrame-Target-PortraitOn"
local function Seen(region)
	local on = region and region:IsShown()
	return Plain(on) and on
end
local function InSteel(tex)
	tex:SetDesaturated(true)
	tex:SetVertexColor(STEEL_TINT[1], STEEL_TINT[2], STEEL_TINT[3])
end
-- The picture the game has on its part now, on ours. (Said again only when it's another.)
local function Same(tex, from, mask)
	local atlas = from:GetAtlas()
	-- (Forever leaves a small mob's bars where the full frame has them, so there it's the full frame, without power.)
	if not ns.isRetail and Plain(atlas) and atlas and atlas:find("MinusMob") then atlas = TARGET_FULL end
	if not (Plain(atlas) and atlas ~= tex.atlas) then return end
	tex.atlas = atlas
	if mask then return tex:SetAtlas(atlas, false, nil, nil, CLAMP, CLAMP) end
	tex:SetAtlas(atlas, true)
	InSteel(tex)
end
local function Follow(f)
	local live = f.live
	if not live then return end
	local frame = Seen(live.vehicle) and live.vehicle or live.frame
	if f.follows ~= frame then
		f.follows = frame
		f.frame:SetPoint("CENTER", frame)
	end
	Same(f.frame, frame)
	local cell = f.spec.small and f.frame.atlas and f.frame.atlas:find("MinusMob") and f.spec.small or f.spec.name
	if f.celled ~= cell then
		f.celled = cell
		f.cell:SetPoint("TOPLEFT", f.frame, "TOPLEFT", cell[1], -cell[2])
		f.cell:SetSize(cell[3], cell[4])
	end
	-- (A party frame's role icon sits at the end of the name's cell.)
	local room = Seen(live.role) and 12 or 0
	f.name:SetWidth(cell[3] - 4 - room)
	f.name:SetPoint("CENTER", f.cell, "CENTER", -room / 2, 0)
	if live.healthCut then Same(f.health.cut, live.healthCut, true) end
	if not f.power then return end
	Same(f.power.cut, live.powerCut, true)
	-- (A small mob has no power bar in the game's frame.)
	local power = Seen(live.power)
	f.power:SetShown(power)
	if f.powerText then f.powerText:SetShown(power) end
	if f.dragon then
		local on = Seen(live.dragon)
		if on then Same(f.dragon, live.dragon) end
		f.dragon:SetShown(on)
	end
	if f.disc then
		local on = Seen(live.disc)
		if on then Same(f.disc, live.disc) end
		f.disc:SetShown(on)
	end
end

local function LiveBar(f, on, cut, color, fill, more)
	local bar = MakeBar(f, 0, 0, 1, 1, color)
	bar.ground:Hide()
	bar:SetStatusBarTexture(fill)
	bar:GetStatusBarTexture():SetDrawLayer("ARTWORK", 0)
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", on, "TOPLEFT", -more[1], 0)
	bar:SetPoint("BOTTOMRIGHT", on, "BOTTOMRIGHT", more[2], 0)
	if not cut then return bar end
	bar.cut = bar:CreateMaskTexture()
	bar.cut:SetAllPoints(cut)
	bar:GetStatusBarTexture():AddMaskTexture(bar.cut)
	return bar
end

-- The others: the game's own frame in steel, piece on piece where the game has its own.
local function DrawLive(on, spec, live)
	local f, n = Base(on, spec), spec.name
	f.live = live
	f.face = f:CreateTexture(nil, "BACKGROUND", nil, 2)
	f.face:SetAllPoints(live.face)
	local round = f:CreateMaskTexture()
	round:SetTexture(CIRCLE, CLAMP, CLAMP)
	round:SetAllPoints(f.face)
	f.face:AddMaskTexture(round)
	f.frame = f:CreateTexture(nil, "BORDER", nil, 0)
	f.frame:SetTexelSnappingBias(live.frame:GetTexelSnappingBias()) -- (snapped to the screen's pixels as the game's is, or not)
	f.frame:SetSnapToPixelGrid(live.frame:IsSnappingToPixelGrid())
	f.frame:SetScale(live.frame:GetScale())
	f.cell = CreateFrame("Frame", nil, f)
	f.band = Soft(f, BANDS, 0, 0, 1, 1, n[1], n[2], n[3], n[4], "BORDER", 5, 1, 1)
	for _, tex in ipairs(f.band) do
		tex:ClearAllPoints()
		tex:SetAllPoints(f.cell)
	end
	Band(f, spec.band)
	local fill = C_Texture.GetAtlasInfo(spec.fill) and spec.fill or FILL
	f.health = LiveBar(f, live.health, live.healthCut, HEALTH, fill, spec.health)
	if live.power then f.power = LiveBar(f, live.power, live.powerCut, MANA, fill, spec.power) end
	if not spec.quiet then
		f.healthText = Text(f, "TextStatusBarText", "CENTER", 0, 0)
		f.healthText:SetPoint("CENTER", live.health)
		f.powerText = Text(f, "TextStatusBarText", "CENTER", 0, 0)
		f.powerText:SetPoint("CENTER", live.power)
	end
	f.name = Text(f, "GameFontHighlightSmall", "CENTER", 0, 0)
	f.name:SetShown(not spec.bare)
	f.name:SetWordWrap(false)
	if live.dragon then
		f.dragon = f:CreateTexture(nil, "ARTWORK", nil, 2)
		f.dragon:SetAllPoints(live.dragon)
	end
	if live.level then
		local disc = Seen(live.disc)
		f.disc = f:CreateTexture(nil, "OVERLAY", nil, 1)
		f.disc:SetAllPoints(live.disc)
		if disc then Hole(f, live.disc, 14.2, f.frame, f.face, f.dragon) end
		f.level = Text(f, disc and "GameFontNormal" or "GameFontNormalSmall", "CENTER", 0, 0)
		f.level:SetPoint("CENTER", disc and live.disc or live.level, "CENTER", 0, 0)
	end
	Follow(f)
	return f
end

-- The whole look on one of the game's frames, by its parts (yours needs none: the page's small one too).
function Honor.Draw(on, spec, live)
	spec = spec or SPECS.player
	if spec.own then return DrawOwn(on, spec) end
	return DrawLive(on, spec, live)
end

-- Yours with or without the third bar: the game has a frame for each.
function Honor.Grow(f, second)
	if f.grown == second then return end
	f.grown = second
	local box = f.spec.box.second
	if second and not f.second then f.second = BoxBar(f, box, MANA, POWER_CUT, 2) end
	if f.second then f.second:SetShown(second) end
	f.frame:SetAtlas(second and FRAME_MORE or FRAME, true)
	InSteel(f.frame)
	f.frame:ClearAllPoints()
	f.frame:SetPoint("CENTER", f, "CENTER", 0, second and -1.5 or 0)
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
	f.healthText:SetText("82%")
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
-- Your bars' texts, as the game's Status Text setting has them: numbers, percent, or none. (They may be secret: only passed on.)
local says
local function Says(text, value, most, percent)
	if says == "PERCENT" and percent then text:SetFormattedText("%d%%", percent)
	elseif says then text:SetFormattedText("%d / %d", value, most)
	else text:SetText("") end
end
-- The heals on their way, after the health bar's end (a class's frames have one: Draw in ThemesTwoWarrior.lua).
local function Coming(o)
	local bar, unit = o.f.coming, Unit(o)
	if not bar then return end
	local heal = UnitGetIncomingHeals(unit)
	if type(heal) == "nil" then heal = 0 end -- (secret or not: only its type is asked)
	Fill(bar, heal, UnitHealthMax(unit), true)
end
local function Health(o, snap)
	if snap then Coming(o) end
	local unit, f = Unit(o), o.f
	Fill(f.health, UnitHealth(unit), UnitHealthMax(unit), snap)
	if f.healthText then
		Says(f.healthText, UnitHealth(unit), UnitHealthMax(unit), says == "PERCENT" and UnitHealthPercent and CurveConstants
			and UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
	end
end
local function Power(o, snap)
	local unit, f = Unit(o), o.f
	if not f.power then return end
	Fill(f.power, UnitPower(unit), UnitPowerMax(unit), snap)
	if f.powerText then
		local most = UnitPowerMax(unit)
		if Plain(most) and most <= 0 then f.powerText:SetText("") -- (no power at all: the game writes nothing)
		elseif not Plain(most) and says and says ~= "PERCENT" and _G.C_StringUtil and _G.C_StringUtil.TruncateWhenZero then
			-- (A target's is secret, out of a fight too: these two take it, and give an empty text for a most of 0.)
			f.powerText:SetText(_G.C_StringUtil.WrapString(_G.C_StringUtil.TruncateWhenZero(most), ("%d / "):format(UnitPower(unit))))
		else Says(f.powerText, UnitPower(unit), most, says == "PERCENT" and UnitPowerPercent and CurveConstants
			and UnitPowerPercent(unit, nil, false, CurveConstants.ScaleTo100)) end
	end
	if f.grown then Fill(f.second, UnitPower(unit, o.secondType), UnitPowerMax(unit, o.secondType), snap) end
end
local function Tint(bar, token)
	local color = Plain(token) and token ~= "MANA" and _G.PowerBarColor and _G.PowerBarColor[token]
	local tone, mana = bar.tone or 1, bar.mana or MANA -- (the Warrior's are duller)
	if color and color.r then bar:SetStatusBarColor(color.r * tone, color.g * tone, color.b * tone) else bar:SetStatusBarColor(mana[1], mana[2], mana[3]) end
end
local function Kind(o)
	if not o.f.power then return end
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
	if o.key == "player" or o.f.spec.yours then return text:SetText(level) end
	-- (The target's: the game's own skull and dragon are see-through, so ?? for a skull and + for an elite.)
	local rank = UnitClassification(unit)
	if Plain(level) and level <= 0 then text:SetText("??")
	else text:SetFormattedText(not o.f.spec.bare and Plain(rank) and rank:find("elite") and "%d+" or "%d", level) end
	local foe = UnitCanAttack("player", unit)
	local color = Plain(foe) and foe and Plain(level) and _G.GetCreatureDifficultyColor and _G.GetCreatureDifficultyColor(level)
	if color then text:SetTextColor(color.r, color.g, color.b) else text:SetTextColor(1, 0.82, 0) end
end
-- The target's band: red for an enemy, green for a friend, gray for neither or someone else's kill.
local function Side(o)
	if not o.f.spec.side then return end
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
	local color = gone and OFFLINE or o.f.health.color or HEALTH -- (a class's own green)
	o.f.health:SetStatusBarColor(color[1], color[2], color[3])
	o.f.face:SetDesaturated(gone)
end
-- The game's own two options: a class icon in place of a player's face, yours by one, anyone else's by the other. A creature, a pet or a
-- vehicle keeps its face. (Whether it's you can be secret: then only where both options say the same.)
local function ByClass(unit)
	local yours, theirs = GetCVar("ReplaceMyPlayerPortrait") == "1", GetCVar("ReplaceOtherPlayerPortraits") == "1"
	if not (yours or theirs) then return nil end
	if unit ~= "player" then
		local human, you = (_G.UnitIsHumanPlayer or UnitIsPlayer)(unit), UnitIsUnit(unit, "player")
		if not (Plain(human) and human) then return nil end
		if not Plain(you) then yours = yours and theirs elseif not you then yours = theirs end
	end
	local _, class = UnitClass(unit)
	return yours and Plain(class) and _G.GetClassAtlas and _G.GetClassAtlas(class) or nil
end
local function Face(face, unit)
	local icon = ByClass(unit)
	if icon then face:SetAtlas(icon) else SetPortraitTexture(face, unit) end
end
-- The game's settings a frame of ours follows.
local FOLLOWS = { statusText = true, statusTextDisplay = true, ReplaceMyPlayerPortrait = true, ReplaceOtherPlayerPortraits = true }
Honor.Face, Honor.FOLLOWS = Face, FOLLOWS
local function Who(o)
	local unit = Unit(o)
	local name, last = UnitName(unit)
	-- (Forever's players have two names; retail's second is the realm.)
	if last and not ns.isRetail then o.f.name:SetFormattedText("%s %s", name, last) else o.f.name:SetText(name) end
	Level(o)
	Side(o)
	Online(o)
	Face(o.f.face, unit)
end
local function Refresh(o)
	if not UnitExists(Unit(o)) then return end
	Follow(o.f)
	if o.f.healthText then says = GetCVar("statusText") == "1" and GetCVar("statusTextDisplay") or nil end
	Who(o)
	Health(o, true)
	Kind(o)
end
Honor.Refresh, Honor.Health, Honor.Coming, Honor.Power, Honor.Level, Honor.Dots = Refresh, Health, Coming, Power, Level, Dots -- (the Warrior's frame too)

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
	-- (The Shoulder Cam's stand-in for your target frame while it's you: its parts carry the game's names, its PvP icon stays.)
	self = function(host, clear)
		local stand = host.stand
		local main = stand.TargetFrameContent.TargetFrameContentMain
		for _, part in ipairs({ stand.TargetFrameContainer, stand.healthbar, stand.manabar, stand.name }) do Clear(part, clear) end
		Clear(main.ReputationColor, clear)
		Clear(main.LevelBackgroundCircle, clear)
		Clear(main.LevelText, clear)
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
	tot = function(host, clear)
		for _, key in ipairs({ "Portrait", "FrameTexture", "Name", "HealthBar", "ManaBar" }) do Clear(host[key], clear) end
	end,
	partypet = function(host, clear)
		for _, key in ipairs({ "Portrait", "Texture", "Flash", "HealthBar" }) do Clear(host[key], clear) end
	end,
}
PARTS.focus = PARTS.target
Honor.PARTS = PARTS

-- Action bar 1 in steel, a red rim round each button (its picture: Tools/style-lab/out/honor-bar.png). The steel goes
-- where the game's own border is: under the XP line, beside the menu buttons, there's no more room. The game's border,
-- dividers, button frames and griffins are see-through meanwhile.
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
-- Another look on the action buttons, or nil.
function Honor.ButtonsTaken()
	local other = ns.ActionBarsSkinnedBy and ns.ActionBarsSkinnedBy()
	if other then return other .. " dresses the buttons" end
	if ns.StyleOn and ns.StyleOn("abStyle") then return "Action Bars Style is on" end
end
-- Whose bar 1 is it? Nil: the game's own, ours to dress. Else why not.
function Honor.BarTaken()
	local host, first = _G.MainActionBar, _G.ActionButton1
	local holder = first and first:GetParent()
	if not (host and host.BorderArt and holder and holder ~= host and holder:GetParent() == host) then return "not the game's own bar 1" end
	return Honor.ButtonsTaken()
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

-- The action bar is locked in fights: then it waits for the end.
local after = CreateFrame("Frame")
local function BarLater()
	if InCombatLockdown() then
		after:RegisterEvent("PLAYER_REGEN_ENABLED")
		return
	end
	after:UnregisterEvent("PLAYER_REGEN_ENABLED")
	WearBar(wearing)
	ns.ThemesTwoPanels.Wear(wearing)
end

local function OnEvent(events, event, arg)
	local o = events.o
	if not (wearing and o.host:IsVisible()) then return end -- (shown again: OnShow brings it up to date)
	if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
		if arg == Unit(o) then Health(o) end
	elseif event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
		if arg == Unit(o) then Power(o) end
	elseif event == "PLAYER_LEVEL_UP" then Level(o, arg)
	elseif event == "CVAR_UPDATE" then
		if FOLLOWS[arg] then Refresh(o) end
	elseif event == "UNIT_PORTRAIT_UPDATE" or event == "PORTRAITS_UPDATED" then Face(o.f.face, Unit(o))
	elseif event == "UNIT_FACTION" then Side(o)
	elseif event == "UNIT_CONNECTION" then Online(o)
	else -- (a new target or pet, a form, a vehicle, a new zone: the game's own frame first, then ours by it)
		Refresh(o)
		if event ~= "PLAYER_TARGET_CHANGED" and event ~= "PLAYER_FOCUS_CHANGED" then C_Timer.After(0, o.Soon) end
	end
end

-- Events every frame listens to, for its own units; then what only one kind needs.
Honor.EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
	"UNIT_PORTRAIT_UPDATE", "PORTRAITS_UPDATED", "UNIT_NAME_UPDATE", "PLAYER_ENTERING_WORLD", "CVAR_UPDATE" }
Honor.MORE = {
	player = { "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "PLAYER_LEVEL_UP" },
	target = { "PLAYER_TARGET_CHANGED", "UNIT_FACTION", "UNIT_LEVEL" },
	focus = { "PLAYER_FOCUS_CHANGED", "UNIT_FACTION", "UNIT_LEVEL" },
	tot = { "UNIT_TARGET", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED" },
	partypet = { "UNIT_PET" },
	self = { "UNIT_FACTION", "UNIT_LEVEL" },
	pet = { "UNIT_PET", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" },
	party = { "UNIT_CONNECTION", "PLAYER_ROLES_ASSIGNED", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" },
}
local function Listen(o)
	local one, two = o.key, nil
	if o.key == "player" then two = "vehicle"
	elseif o.key == "pet" then two = "player"
	elseif o.key == "party" then one, two = o.host.unitToken, o.host.petUnitToken
	elseif o.key == "partypet" then one, two = o.host.unitToken, o.host:GetParent().unitToken
	elseif o.key == "tot" then one = o.host:GetParent().unit end -- (whose target it is; its own events don't come)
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

-- A frame of the game's (or a test's stand-in, with the unit it shows and its parts) in Honor.
function Honor.Make(key, host, fixed, live)
	local o = { key = key, host = host, fixed = fixed, f = Honor.Draw(host, SPECS[key], live or LIVE[key] and LIVE[key](host)) }
	o.Soon = function() if wearing and host:IsVisible() then Refresh(o) end end
	return o
end
-- (The game sends no events for a target's target: it looks every frame, we 5 times a second, while one is shown.)
local function Look(o)
	if o.looks or not (wearing and o.host:IsVisible()) then return end
	o.looks = C_Timer.NewTicker(0.2, function()
		if not (wearing and o.host:IsVisible()) then
			o.looks:Cancel()
			o.looks = nil
		elseif UnitExists(Unit(o)) then
			Health(o)
			Power(o)
		end
	end)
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
		-- (Another shape for another target: the game picks it here.)
		if key == "tot" then host:HookScript("OnShow", function() Look(o) end) end
		if key == "target" or key == "focus" then
			for _, name in ipairs({ "CheckClassification", "CheckBattlePet" }) do
				if host[name] then hooksecurefunc(host, name, function() if wearing then Follow(o.f) end end) end
			end
		end
		-- (The game deals its party frames out anew here.)
		if key == "party" and host.UpdateArt then
			hooksecurefunc(host, "UpdateArt", function()
				if not wearing then return end
				Listen(o)
				o.Soon()
			end)
		end
	end
	if o.on then return end
	o.on = true
	o.f:Show()
	PARTS[key](host, true)
	Listen(o)
	Refresh(o)
	if key == "tot" then Look(o) end
end

local function Members()
	local pool = _G.PartyFrame and _G.PartyFrame.PartyMemberFramePool
	if not pool or ns.RaidStyleParty and ns.RaidStyleParty() then return end
	for host in pool:EnumerateActive() do
		PutOn("party", host)
		if host.PetFrame then PutOn("partypet", host.PetFrame) end
	end
end
after:SetScript("OnEvent", function(_, event)
	if event == "GROUP_ROSTER_UPDATE" and wearing then Members() end
	BarLater()
end)

-- All its files on this client? (An id is nil for a file the game doesn't have.)
function Honor.HasArt()
	if not GetFileIDFromPath then return true end
	for _, file in ipairs({ HONOR, STEEL, BANDS, SIDE }) do
		if not GetFileIDFromPath(file[1]) then return false end
	end
	return C_Texture.GetAtlasInfo(FRAME) ~= nil and C_Texture.GetAtlasInfo(FRAME_MORE) ~= nil
end

function Honor.Wear(on)
	on = on and true or false
	if on == wearing then return true end
	if on and not Honor.HasArt() then return false, "this client has no Honor art" end
	wearing = on
	if on then
		after:RegisterEvent("GROUP_ROSTER_UPDATE")
		PutOn("player", _G.PlayerFrame)
		for key, host in pairs({ target = _G.TargetFrame, focus = _G.FocusFrame }) do
			if host.TargetFrameContainer then PutOn(key, host) end
			if host.totFrame then PutOn("tot", host.totFrame) end
		end
		if _G.PetFrame and _G.PetPortrait then PutOn("pet", _G.PetFrame) end
		Members()
	else
		after:UnregisterEvent("GROUP_ROSTER_UPDATE")
		for host, o in pairs(worn) do
			o.on, o.listens = false, nil
			o.events:UnregisterAllEvents()
			o.f:Hide()
			PARTS[o.key](host, false)
		end
	end
	BarLater()
	return true
end

-- What a test reads: a frame's own (yours without a key; a party frame by its host), whether it's worn, its record.
function Honor.State(key, host)
	for on, o in pairs(worn) do
		if o.key == (key or "player") and (not host or host == on) then return o.f, wearing, o end
	end
	return nil, wearing
end
