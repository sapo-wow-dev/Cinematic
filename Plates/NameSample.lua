-- Cinematic: a sample name of each kind, drawn as its settings say (Name Style's page, Plates/NamePage.lua; it was
-- in Options.lua till 2026-12-25): its font, size, outline, shadow, opacity, color, glow, band, and the line under
-- it: a guild, a title, or a service NPC's icon, under the name or in front of it; a player's class and role icon.
-- Cost: drawn as the page shows and on a change or a hover there, never per frame.
local _, ns = ...
ns.Module("style", function()
local L = ns.L

-- name, title (NPCs), player (a guild under it), icon (the kind of service NPC, PlateGuild.lua).
local SAMPLES = {
	all = { name = "Kodo Bull" },
	Target = { name = "Gnoll Brute" },
	GroupMembers = { name = "Elandra", player = true, class = "PRIEST", role = "HEALER" },
	Friends = { name = "Thandril", player = true, class = "MAGE" },
	Enemies = { name = "Varek", player = true, foe = true, class = "ROGUE" },
	ServiceNPCs = { name = "Innkeeper Allison", title = "Innkeeper", icon = "Inn" },
	FriendlyNPCs = { name = "Stormwind Guard" },
	NeutralNPCs = { name = "Kodo Bull" },
	HostileNPCs = { name = "Gnoll Brute" },
	FriendlyMinions = { name = "Wolf" },
	GroupMinions = { name = "Felhunter" },
	EnemyMinions = { name = "Water Elemental" },
	RecentAllies = { name = "Aerin", player = true, class = "PALADIN" },
}
for kind, info in pairs({ Vendor = { "Thomas Miller", "Bread Merchant" }, Repair = { "Brother Kristoff", "Repair Vendor" },
	Trainer = { "Wilken Gilmore", "Mage Trainer" }, Profession = { "Lee Brown", "Fisherman" },
	Flight = { "Dungar Longdrink", "Gryphon Master" }, Inn = { "Innkeeper Allison", "Innkeeper" },
	Bank = { "Olivia Burnside", "Banker" }, Stable = { "Jenova Stoneshield", "Stable Master" },
	Other = { "Brog Hamfist", "General Supplies" }, Quest = { "Marshal Dughan" } }) do
	SAMPLES["Service" .. kind] = { name = info[1], title = info[2], icon = kind }
end
-- (A Horde character's own, where the Alliance's would give the side away.)
local HORDE = {
	ServiceNPCs = { name = "Innkeeper Gryshka", title = "Innkeeper", icon = "Inn" },
	ServiceInn = { name = "Innkeeper Gryshka", title = "Innkeeper", icon = "Inn" },
	ServiceFlight = { name = "Doras", title = "Wind Rider Master", icon = "Flight" },
	ServiceQuest = { name = "Gornek", icon = "Quest" },
	FriendlyNPCs = { name = "Orgrimmar Grunt" },
}
local ROMAN = not ({ ruRU = true, koKR = true, zhCN = true, zhTW = true })[GetLocale and GetLocale() or ""]
local ICON_GAP = 5 -- (PlateGuild.lua's)

-- The plates' own font, as the game sets it up (or the usual one).
local function PlateFont()
	local object = _G.SystemFont_NamePlate or _G.SystemFont_NamePlateFixed or _G.GameFontNormal
	local file, size, flags = object:GetFont()
	if not file then
		object = _G.GameFontNormal
		file, size, flags = object:GetFont()
	end
	return object, file, size, flags
end
local function FontFile(font, file)
	if not ROMAN or font == "game" then return file end
	if font == "usual" then return ns.NamesUsualFont() or file end
	return ns.StyleFontFile(font) or file
end
local function Shadow(text, on, alpha)
	if on then
		text:SetShadowOffset(ns.db.plateNameShadowX or 1, ns.db.plateNameShadowY or -1)
		text:SetShadowColor(0, 0, 0, tonumber(alpha) or 1)
	else
		text:SetShadowOffset(0, 0)
	end
end

function ns.MakeNameSample(parent)
	local sample = { owner = parent }
	sample.glow = parent:CreateTexture(nil, "ARTWORK", nil, 1)
	sample.glow:SetTexture(ns.NAME_GLOW) -- (PlateParts.lua)
	sample.glow:SetBlendMode("ADD")
	sample.back = parent:CreateTexture(nil, "ARTWORK", nil, 2)
	sample.text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	sample.line = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	sample.icons = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	for _, text in ipairs({ sample.text, sample.line, sample.icons }) do
		text:SetWordWrap(false)
		text.searchSkip = true
	end
	return sample
end

-- What a Size setting's number draws on this screen, of what it says: 1 on one 1440 pixels high, and in One size
-- (Exact pixels) anywhere. Forever's other two draw names by the screen's height: 20 is 15 pixels on 1080.
function ns.NamePxShown()
	if ns.isRetail or ns.db.plateNameSizeBy == "flat" then return 1 end
	local high = GetPhysicalScreenSize and tonumber((select(2, GetPhysicalScreenSize()))) or 0
	return high > 0 and high / 1440 or 1
end

-- Draws a sample of a row's name. opts (all may be left out): px (the size on screen in place of the row's), bare (no
-- line under it and no title's icon), name (in place of the sample's), fit
-- (everything times it), always (a line under it even where the kind has none, to see its look), shown (a service
-- NPC with its name hidden, nameServiceShow: its icon or title alone, drawn in the name's own text). Gives its
-- width, its height, how far left of the name's middle its own middle is (an icon in front), and whether a line's
-- under the name.
function ns.DrawNameSample(sample, row, opts)
	local db, info = ns.db, ns.HordeHere() and HORDE[row] or SAMPLES[row] or SAMPLES.all
	-- (Your target: over its own kind's row, as the plates have it.)
	local look = row == "Target" and "Target:HostileNPCs" or row
	local function S(setting) return (ns.NameLookValue(look, setting)) end
	local function Color(setting) return ns.NameLookColor(look, setting) end
	local text, line = sample.text, sample.line
	local object, file, size, flags = PlateFont()
	size = (tonumber(size) or 0) > 0 and size or 12
	local styled = ns.NameStyleOn()
	-- (Pixels on screen: what one unit of this frame is there.)
	local screenH = GetPhysicalScreenSize and select(2, GetPhysicalScreenSize()) or 768
	local perUnit = (sample.owner:GetEffectiveScale() or 1) * (tonumber(screenH) or 768) / 768
	if perUnit <= 0 then perUnit = 1 end
	local shown = ns.NamePxShown()
	local own = (styled and tonumber((ns.NameLookValue(look, "SizePx"))) or ns.NAME_PX_BASE) * shown
	local grow = opts.px and opts.px / own or 1
	local unit = (opts.fit or 1) / perUnit -- (this frame's units for one pixel)
	local namePx = own * grow
	local outline = styled and tonumber(S("Outline")) or 0
	local rim = outline > 0 and S("OutlineColor") == "custom"
	local nameFile = styled and FontFile(S("Font"), file) or file
	ns.SetPlateNameFont(text, object, nameFile, size, namePx * unit / size, ns.OutlinedFlags(flags, rim and 0 or outline))
	Shadow(text, styled and S("Shadow"), S("ShadowAlpha"))
	text:SetAlpha(styled and tonumber(S("Alpha")) or 1)
	local r, g, b = 1, 1, 1
	if styled then r, g, b = ns.NameColorNow(look) end
	text:SetTextColor(r, g, b)
	text:SetText(opts.name or L[info.name])
	if rim then ns.SetTextRim(text, outline, Color("OutlineColor")) else ns.SetTextRim(text, nil) end
	local width, height = text:GetStringWidth() or 0, namePx * unit

	-- The line: an icon, a title or a guild.
	local iconPx = not opts.bare and info.icon and ns.ServiceIconPx and ns.ServiceIconPx() * unit * grow
	local icon, front
	if info.title and iconPx then icon, front = ns.ServiceKindIcon(info.icon, math.max(1, math.floor(iconPx + 0.5))) end
	local icons = info.title and ns.NameServiceIcons() -- (icons on, none for this kind: the name alone)
	local under = not opts.bare and not icons and (info.title and L[info.title] or info.player and not (info.foe and not opts.always) and L["Guild"]
		or opts.always and L[info.foe and "Guild" or "Stable Master"]) or nil
	local below
	line:ClearAllPoints()
	-- (Its name hidden: the line takes the name's place, so whoever places the name places it.)
	local alone = opts.shown and info.title and db.nameServiceShow == "title" and (icon or under) and true or false
	if alone then
		line:SetText("")
		ns.SetTextRim(line, nil)
		line, front = text, false
	end
	ns.SetTextRim(line, nil)
	if icon then
		ns.SetPlateNameFont(line, object, file, size, 1, flags)
		line:SetShadowOffset(0, 0)
		line:SetTextColor(1, 1, 1)
		line:SetAlpha(1)
		line:SetText(icon)
		if front then
			line:SetPoint("RIGHT", text, "LEFT", -ICON_GAP * unit, 0)
		elseif not alone then
			line:SetPoint("TOP", text, "BOTTOM", 0, -1)
		end
		below = { width = iconPx, height = iconPx, side = front and ICON_GAP * unit or nil }
	elseif under then
		if not alone then line:SetPoint("TOP", text, "BOTTOM", 0, -1) end
		local lineLook = ns.NameLine2Look(S)
		local lineFile, lineOutline, lineRim = nameFile, outline, rim
		local shadow, shadowAlpha = S("Shadow"), S("ShadowAlpha")
		if lineLook.own then
			lineFile, lineOutline, lineRim = FontFile(lineLook.font, file), lineLook.outline, lineLook.rim
			shadow, shadowAlpha = lineLook.shadow, lineLook.shadowAlpha
		end
		if not styled then lineOutline, lineRim, shadow = 0, false, false end
		local linePx = (styled and tonumber((ns.NameLookValue(look, "Line2Px"))) or ns.NAME_PX_BASE) * shown * grow
		ns.SetPlateNameFont(line, object, lineFile, size, linePx * unit / size, ns.OutlinedFlags(flags, lineRim and 0 or lineOutline))
		Shadow(line, shadow, shadowAlpha)
		local color = styled and S("Line2Color") or "name"
		if color == "grey" then
			line:SetTextColor(0.72, 0.72, 0.72)
		elseif color == "gold" then
			line:SetTextColor(1, 0.82, 0)
		elseif color == "custom" then
			line:SetTextColor(Color("Line2Color"))
		else
			line:SetTextColor(r, g, b)
		end
		-- (Brackets as Service NPCs' Brackets pick, under a name or alone; a guild's always.)
		local brackets = not info.title or db.nameServiceBrackets or not alone and db.nameServiceBracketsWithName
		line:SetText(brackets and ("<" .. under .. ">") or under)
		line:SetAlpha(styled and lineLook.alpha or 1)
		if lineRim then ns.SetTextRim(line, lineOutline, Color(lineLook.colorSetting)) end
		below = { width = line:GetStringWidth() or 0, height = linePx * unit }
	else
		line:SetPoint("TOP", text, "BOTTOM", 0, -1)
		line:SetText("")
	end
	if alone then width, height, below = below.width, below.height, nil end
	-- A player's class and role icon in front.
	local ahead
	local players = styled and info.class and ns.NameIconsFor
	local class, role
	if players then class, role = ns.NameIconsFor(look, info.class, info.role) end
	sample.icons:SetText("")
	local words, wide, tall, _
	if class or role then words, _, wide, tall = ns.NameIconText(class, role, height * (tonumber(S("IconScale")) or 1)) end
	if words then
		ns.SetPlateNameFont(sample.icons, object, file, size, height / size, flags)
		sample.icons:SetTextColor(1, 1, 1)
		sample.icons:SetText(words)
		sample.icons:ClearAllPoints()
		sample.icons:SetPoint("RIGHT", text, "LEFT", -ns.NAME_ICON_GAP * unit, 0)
		ahead = { width = wide, height = tall, gap = ns.NAME_ICON_GAP * unit }
	end
	if styled then
		ns.DressNameParts(sample.owner, sample, text, width, height, S, Color, below, ahead)
		-- (Round the name only: gone with the name.)
		if alone and S("GlowAround") == "name" then
			sample.glow:Hide()
			if sample.glow2 then sample.glow2:Hide() end
		end
		if alone and S("BackAround") == "name" then
			sample.back:Hide()
			for _, edge in ipairs(sample.edges or {}) do edge:Hide() end
		end
	else
		for _, piece in ipairs({ sample.glow, sample.back, sample.glow2 or false }) do if piece then piece:Hide() end end
		for _, edge in ipairs(sample.edges or {}) do edge:Hide() end
	end
	if ahead then
		local wide, tall = below and below.width or 0, math.max(ahead.height, below and height + 1 + below.height or height)
		local left, right = math.max(wide / 2, width / 2 + ahead.gap + ahead.width), math.max(wide, width) / 2
		return left + right, tall, (left - right) / 2, below ~= nil
	end
	if not below then return width, height, 0 end
	if below.side then return width + below.side + below.width, math.max(height, below.height), (below.side + below.width) / 2 end
	return math.max(width, below.width), height + 1 + below.height, 0
end

-- fn with another name theme in the setting's place, put back after: a card's own look, as picking it gives
-- (Cinematic with its icons: NameThemeWrites). Nothing else runs between.
function ns.WithNameTheme(key, fn, ...)
	local db = ns.db
	local was, text = db.nameTheme, db.nameServiceTextOwn
	db.nameTheme = key or was
	if key == "cinematic" then db.nameServiceTextOwn = false end
	local ok, a, b, c = pcall(fn, ...)
	db.nameTheme, db.nameServiceTextOwn = was, text
	if not ok then error(a, 0) end
	return a, b, c
end

-- A row's name as its plate draws it (Forever), with the camera so many yards behind you and its unit so many past
-- you: its pixels, the limit that holds it ("min", "max" or nil), and how far up from its place it stands, in pixels.
-- PlateParts' own Solve, on a name measured as the plates' are on this screen at this UI scale.
local LETTERS = 17.5 -- (the plates' name font's height: 21 px per 1.0 of size at 0.64 on 1440, Tools/tests/name-sizing.md Q4)
local plateName, traced, asked = {}, {}, {}
function ns.NameDrawnAt(row, camera, yards)
	local look = row == "Target" and "Target:HostileNPCs" or row
	local high = GetPhysicalScreenSize and tonumber((select(2, GetPhysicalScreenSize()))) or 1440
	local ui, t = UIParent:GetEffectiveScale(), plateName
	local least, from = ns.NameLookValue(look, "MinPx")
	t.rowMul = (tonumber((ns.NameLookValue(look, "SizePx"))) or ns.NAME_PX_BASE) / ns.NAME_PX_BASE
	t.pxPer = LETTERS * t.rowMul * ui * high / 768
	t.scaleRatio, t.px = 1, nil
	t.minPx, t.minSoft, t.maxPx = tonumber(least) or 0, from == "game", tonumber((ns.NameLookValue(look, "MaxPx"))) or 0
	asked.zoom, asked.out = camera, camera + yards > ns.plateSightNear.FAR_AT
	local size, y, px = ns.PlateNameSolve(t, true, traced, asked)
	local free = traced.sizeRatio * t.pxPer -- (before Min and Max)
	local held = traced.maxHeld and free > t.maxPx + 0.5 and "max" or traced.minHeld and free < traced.minPx - 0.5 and "min" or nil
	return px or math.max(1, math.floor(size * t.pxPer + 0.5)), held, y * ui * high / 768
end

-- The game's own name over a head, on someone with no nameplate: none of Name Style's settings reach it (Forever).
-- Its size goes by the camera's distance alone (rule forever.headname.camera-distance): HEAD_NAME / yards pixels on a
-- screen 1440 high, measured on names 3 to 30 yards off (Tools/tests/player-names-look.md, Q13).
local HEAD_NAME = 325
function ns.HeadNameDrawnAt(camera, yards)
	local high = GetPhysicalScreenSize and tonumber((select(2, GetPhysicalScreenSize()))) or 1440
	return math.max(1, math.floor(HEAD_NAME / math.max(1, camera + yards) * high / 1440 + 0.5))
end
-- Whether the game draws one for a row's kind in CineMode, by your own game settings (Effects.lua's ns.UpdateCVars:
-- interactive NPCs' always off there, a kind's with its Blizzard's names in CineMode switch off). The settings that name
-- the kind; any one on is enough.
local HEAD_CVARS = { Friends = { "UnitNameFriendlyPlayerName" }, Enemies = { "UnitNameEnemyPlayerName" },
	HostileNPCs = { "UnitNameHostleNPC", "UnitNameNPC" }, NeutralNPCs = { "UnitNameNPC" } }
HEAD_CVARS.GroupMembers, HEAD_CVARS.RecentAllies, HEAD_CVARS.Target = HEAD_CVARS.Friends, HEAD_CVARS.Friends, HEAD_CVARS.HostileNPCs
HEAD_CVARS.FriendlyNPCs, HEAD_CVARS.ServiceNPCs = HEAD_CVARS.NeutralNPCs, HEAD_CVARS.NeutralNPCs
-- (Which of Effects.lua's names setting sets a row's are: its switch, ns.HEAD_NAME_HIDES.)
local HEAD_SETS = { Friends = "Friends", GroupMembers = "Friends", RecentAllies = "Friends", Enemies = "Enemies",
	NeutralNPCs = "AllNPCs", FriendlyNPCs = "AllNPCs", ServiceNPCs = "AllNPCs" }
function ns.HeadNameHide(row) return ns.HEAD_NAME_HIDES[HEAD_SETS[row] or "HostileNPCs"] end
function ns.HeadNameShown(row)
	local cvars = HEAD_CVARS[row] or HEAD_CVARS.HostileNPCs
	if ns.HeadNamesHidden(HEAD_SETS[row] or "HostileNPCs") and ns.PageOn("handleNames") then return false end
	for _, cvar in ipairs(cvars) do
		if tostring(ns.follow.Own(cvar)) == "1" then return true end
	end
	return false
end
-- (UnitSelectionColor's, which the game draws them in; a recent ally's its own light blue.)
local HEAD_COLORS = { Friends = { 0.376, 0.376, 1 }, GroupMembers = { 0.667, 0.667, 1 }, RecentAllies = { 0.325, 0.788, 1 },
	NeutralNPCs = { 1, 1, 0 }, FriendlyNPCs = { 0, 1, 0 }, ServiceNPCs = { 0, 1, 0 } }
-- One drawn in a sample's place: name, px high on screen, fit (everything times it). Gives its width and height.
function ns.DrawHeadName(sample, row, name, px, fit)
	local text = sample.text
	local object, file, size, flags = PlateFont()
	size = (tonumber(size) or 0) > 0 and size or 12
	local screenH = GetPhysicalScreenSize and select(2, GetPhysicalScreenSize()) or 768
	local perUnit = math.max(0.01, (sample.owner:GetEffectiveScale() or 1) * (tonumber(screenH) or 768) / 768)
	local high = px * (fit or 1) / perUnit
	ns.SetPlateNameFont(text, object, _G.UNIT_NAME_FONT or file, size, high / size, ns.OutlinedFlags(flags, 0))
	Shadow(text, true)
	text:SetAlpha(1)
	local color = HEAD_COLORS[row]
	if color then text:SetTextColor(color[1], color[2], color[3]) else text:SetTextColor(1, 0, 0) end
	text:SetText(name)
	ns.SetTextRim(text, nil)
	sample.line:SetText("")
	ns.SetTextRim(sample.line, nil)
	sample.icons:SetText("")
	for _, piece in ipairs({ sample.glow, sample.back, sample.glow2 or false }) do if piece then piece:Hide() end end
	for _, edge in ipairs(sample.edges or {}) do edge:Hide() end
	return text:GetStringWidth() or 0, high, 0
end
-- The name a row's sample has.
function ns.NameSampleName(row) return L[(ns.HordeHere() and HORDE[row] or SAMPLES[row] or SAMPLES.all).name] end

-- (Retail's page.) The size a name of px is drawn at (a whole pixel), by where the camera is and how far the unit: the plates' own
-- working out (PlateParts' Solve), measured so that One size gives px. zoom 0 to 28; far: Far names' size.
local measure, what = {}, {}
function ns.NameSizeAt(px, zoom, far)
	local db = ns.db
	if not ns.PlateNameSolve or not ns.isRetail and db.plateNameSizeBy == "flat" then return px end
	measure.rowMul, measure.scaleRatio, measure.px, measure.pxPer, measure.minPx, measure.maxPx = 1, 1, nil, nil, nil, nil
	what.sizeBy, what.zoom, what.out = "fixed", nil, false
	local usual = ns.PlateNameSolve(measure, true, nil, what)
	what.sizeBy, what.zoom, what.out = nil, zoom, false
	local near = ns.PlateNameSolve(measure, true, nil, what)
	what.out = far and true or false
	local size = ns.PlateNameSolve(measure, true, nil, what)
	local at = px * size / (usual > 0 and usual or 1)
	local least, from = ns.NameLookValue("all", "MinPx")
	local most = tonumber((ns.NameLookValue("all", "MaxPx"))) or 0
	least = ns.NameMinPx(tonumber(least) or 0, from == "game", px * near / (usual > 0 and usual or 1), most)
	if most > 0 then at = math.min(at, most) end
	return math.max(1, math.floor(math.max(at, least) + 0.5))
end
end) -- (ns.Module "style")
