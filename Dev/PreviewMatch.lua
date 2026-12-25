-- /cine debug previewmatch: the Preview Match test
-- (Tools/preview-match-plan.md). Do the cast bar previews look like the
-- game's bars, and does These bars' pick of the other kind's game look
-- (PlateCastStyle.lua's GameAs) dress the real bars and put them back? One
-- run, no time limit, CineMode off for the run (the kit's). It never opens
-- Settings (on Forever that sets off the gamepad's "Interface action
-- failed" line): it makes the preview bars itself, by the pages' own code
-- (ns.MakeCastLookSample), in a strip at the screen's left. Dev copy only.
-- A kit test (Dev/TestKit.lua), its steps (Skip step on a plate step when
-- nothing casts near you):
--   1 cast        you target yourself and cast (Hearthstone is best): your
--                 bar, the target's and our samples read and shot, as your
--                 settings are (first the samples: made from the game's
--                 templates, PASS / FAIL);
--   2 plate       a nameplate shows a cast (a caster mob, your pet, players
--                 in a city): its bar and our plate sample;
--   3 othercast   the test picks the other kind's game look for You, Target
--                 & focus and Nameplates itself; you cast again: the same
--                 read, and checked;
--   4 otherplate  a nameplate casts again: checked the same;
--   5 back        hands off: your picks put back, the bars checked back as
--                 in step 1, each pair compared (the scores).
-- The unit frames' run is its own kit test: /cine debug unitmatch
-- (Dev/PreviewMatchUnits.lua; it was "previewmatch units").
-- Your settings come back at the end, on Stop, and at the next login if a
-- reload cuts the run short (the kit's putBack, CinematicDB.previewMatchKept).
-- Read: each frame's named parts both share (Icon, Text, Spark, Border,
-- TextBorder...), every one that shows: art, color, size and place as parts
-- of the bar's size, fonts; the bar's fill and shape; its place on screen
-- for the offline report (Tools/preview-match/build.py). Each pair compared
-- part by part, one line per difference, scored. Verdicts PASS/FAIL at the
-- end. Saved into CinematicDB.previewMatch[client] (for build.py), the run's
-- lines in previewMatchTestLog too (the kit's); /reload, "check log".
local _, ns = ...

local INTO, AFTER_SHOT = 0.5, 1.2 -- (seconds)
local MAX_LINES = 1500

-- Each pair: its name, the game's bar's key, our sample's (each phase's
-- reads are kept as <phase>:<key>).
local PAIRS = {
	{ name = "Your cast bar", real = "player", ours = "ours:player" },
	{ name = "Target cast bar", real = "target", ours = "ours:unit" },
	{ name = "Nameplate cast bar", real = "plate", ours = "ours:plate" },
}
-- The settings the test changes (and puts back).
-- (Each cast page and every switch it's under: added at the start, ns.PageSwitchOf.)
local KEPT_KEYS = { "unitCastStyle", "playerCastStyle", "plateCastStyle" }
local CAST_PAGES = { "unitCastStyle", "playerCastStyle", "plateCastStyle" }
for _, id in ipairs({ "PLAYER", "TARGET", "PLATE" }) do
	for _, key in ipairs({ "plateCastOn_", "plateCastGameAs_", "plateCastFrame_", "plateCastOwn_" }) do
		KEPT_KEYS[#KEPT_KEYS + 1] = key .. id
	end
end

-- How far apart is "different" (as parts of the bar's own size).
local SIZE_OFF, PLACE_X_OFF, PLACE_Y_OFF, FONT_OFF, SHAPE_OFF = 0.15, 0.08, 0.6, 0.25, 0.25

local run -- { r, tag, reads = { [key] = read }, shots = {}, facts = {} } (once a kit run)

local function Client()
	local interface = tonumber((select(4, GetBuildInfo()))) or 0
	return interface >= 100000 and "retail" or (interface >= 16000 and interface < 20000) and "forever"
		or (interface >= 10000 and interface < 16000) and "era" or ("game" .. interface)
end

local function Store()
	CinematicDB.previewMatch = CinematicDB.previewMatch or {}
	local store = CinematicDB.previewMatch[Client()]
	if not store then
		store = {}
		CinematicDB.previewMatch[Client()] = store
	end
	return store
end

local function Log(text)
	local store = Store()
	store.lines = store.lines or {}
	if run and run.r then run.r:Log(text) end
	if #store.lines >= MAX_LINES then return end
	store.lines[#store.lines + 1] = ("%s %s %s"):format(date("%H:%M:%S"), run and run.tag or "-", text)
end

local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Plain(value)
	if Secret(value) then return nil end
	return value
end
local function Num(value)
	value = Plain(value)
	return type(value) == "number" and value or nil
end
local function Call(object, method, ...)
	if not (object and object[method]) then return nil end
	local results = { pcall(object[method], object, ...) }
	if not results[1] then return nil end
	return unpack(results, 2)
end
local function Round(value, places)
	if type(value) ~= "number" then return nil end
	local mult = 10 ^ (places or 3)
	return math.floor(value * mult + 0.5) / mult
end

-- Drawn on screen: shown all the way up and not see-through.
local function Showing(region)
	if not Plain(Call(region, "IsVisible")) then return false end
	local alpha = Num(Call(region, "GetEffectiveAlpha")) or Num(Call(region, "GetAlpha"))
	return alpha == nil or alpha > 0.02
end

-- The screen in pixels (the screenshot's size).
local function ScreenSize()
	local get = _G.GetPhysicalScreenSize
	local w, h
	if get then w, h = get() end
	if not (tonumber(w) and tonumber(h)) then
		w, h = (GetCVar("gxWindowedResolution") or ""):match("(%d+)x(%d+)")
	end
	return tonumber(w) or 1920, tonumber(h) or 1080
end

-- Where a region sits on screen, in the screenshot's pixels (left, top,
-- right, bottom; top-down).
local function Pixels(region)
	local left, bottom, width, height = Call(region, "GetRect")
	left, bottom, width, height = Num(left), Num(bottom), Num(width), Num(height)
	local scale = Num(Call(region, "GetEffectiveScale"))
	if not (left and bottom and width and height and scale) then return nil end
	local _, physH = ScreenSize()
	local k = scale * physH / 768
	return { left * k, physH - (bottom + height) * k, (left + width) * k, physH - bottom * k }
end

local function Grow(box, add)
	if not add then return box end
	if not box then return { add[1], add[2], add[3], add[4] } end
	box[1], box[2] = math.min(box[1], add[1]), math.min(box[2], add[2])
	box[3], box[4] = math.max(box[3], add[3]), math.max(box[4], add[4])
	return box
end

-- A texture's art: its atlas, else its file.
local function Art(texture)
	local atlas = Plain(Call(texture, "GetAtlas"))
	if atlas and atlas ~= "" then return "atlas:" .. tostring(atlas) end
	local file = Plain(Call(texture, "GetTexture"))
	return file and tostring(file) or nil
end

-- One region, as parts of the bar's size (cx, cy: its middle from the bar's
-- middle; w, h: its size).
local function ReadRegion(region, bar)
	local kind = Call(region, "GetObjectType")
	local bl, bb, bw, bh = Call(bar, "GetRect")
	local l, b, w, h = Call(region, "GetRect")
	bl, bb, bw, bh, l, b, w, h = Num(bl), Num(bb), Num(bw), Num(bh), Num(l), Num(b), Num(w), Num(h)
	local entry = { kind = kind }
	-- (Its anchors, readable on Forever's plates where sizes aren't.)
	local count = Num(Call(region, "GetNumPoints"))
	if count and count > 0 then
		local list = {}
		for i = 1, count do
			local ok, point, relative, relativePoint, x, y = pcall(region.GetPoint, region, i)
			if ok and Plain(point) then
				local rel = relative == bar and "bar" or (relative and Plain(Call(relative, "GetName"))) or
					(relative and relative == bar.Icon and "Icon") or tostring(relative and "other")
				list[#list + 1] = ("%s>%s.%s %s,%s"):format(tostring(point), tostring(rel), tostring(Plain(relativePoint)),
					tostring(Round(Num(x), 1)), tostring(Round(Num(y), 1)))
			end
		end
		entry.points = table.concat(list, " ")
	end
	if bl and bw and bw > 0 and bh and bh > 0 and l and w and h then
		-- (Both in the same units: the region's rect scaled into the bar's.)
		local ratio = (Num(Call(region, "GetEffectiveScale")) or 1) / (Num(Call(bar, "GetEffectiveScale")) or 1)
		l, b, w, h = l * ratio, b * ratio, w * ratio, h * ratio
		entry.w, entry.h = Round(w / bw), Round(h / bh)
		entry.cx = Round(((l + w / 2) - (bl + bw / 2)) / bw)
		entry.cy = Round(((b + h / 2) - (bb + bh / 2)) / bh)
	end
	if kind == "Texture" or kind == "MaskTexture" then
		entry.art = Art(region)
		local r, g, bl2, a = Call(region, "GetVertexColor")
		r, g, bl2, a = Num(r), Num(g), Num(bl2), Num(a)
		if r then entry.color = ("%.2f,%.2f,%.2f,%.2f"):format(r, g or 0, bl2 or 0, a or 1) end
		entry.layer = Plain(Call(region, "GetDrawLayer"))
		entry.blend = Plain(Call(region, "GetBlendMode"))
	elseif kind == "FontString" then
		local font, size, flags = Call(region, "GetFont")
		font, size = Plain(font), Num(size)
		entry.font = font and (tostring(font):match("[^\\/]+$") or tostring(font)) or nil
		entry.flags = Plain(flags)
		if size and bh and bh > 0 then entry.fontSize, entry.fontH = Round(size, 1), Round(size / bh) end
		entry.justify = Plain(Call(region, "GetJustifyH"))
		local text = Plain(Call(region, "GetText"))
		entry.text = type(text) == "string" and text or nil
		local r, g, bl2 = Call(region, "GetTextColor")
		r, g, bl2 = Num(r), Num(g), Num(bl2)
		if r then entry.color = ("%.2f,%.2f,%.2f"):format(r, g or 0, bl2 or 0) end
	end
	return entry
end

-- Whether a region is the bar's own (in it, a few levels down at most): not
-- a frame it only points at (the player bar's layoutParent, snappedToFrame).
local function Inside(region, bar)
	local up = Call(region, "GetParent")
	for _ = 1, 4 do
		if not up then return false end
		if up == bar then return true end
		up = Call(up, "GetParent")
	end
	return false
end

-- A bar the game's template makes, to read its sizes where the live bar's are
-- secret (Forever's target cast bar, 2026-11-19). Made once, never shown.
local references = {}
local function Reference(template)
	if references[template] ~= nil then return references[template] or nil end
	local holder = CreateFrame("Frame", nil, UIParent)
	holder:SetSize(400, 100)
	holder:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -5000, 5000)
	holder:SetAlpha(0)
	local ok, bar = pcall(CreateFrame, "StatusBar", nil, holder, template)
	if not (ok and bar) then
		references[template] = false
		return nil
	end
	pcall(bar.UnregisterAllEvents, bar)
	for _, script in ipairs({ "OnEvent", "OnUpdate", "OnShow", "OnHide" }) do pcall(bar.SetScript, bar, script, nil) end
	bar:ClearAllPoints()
	bar:SetPoint("CENTER")
	bar:Show()
	references[template] = bar
	return bar
end

-- A bar: its shape, fill, every named part that shows, and its place on
-- screen (with the parts that hang off it, as the name plate under it).
local function ReadBar(bar, label, template)
	if not bar then return nil end
	if Plain(Call(bar, "IsForbidden")) then return { label = label, forbidden = true } end
	local read = { label = label, parts = {} }
	local w, h = Call(bar, "GetSize")
	w, h = Num(w), Num(h)
	read.w, read.h = Round(w, 1), Round(h, 1)
	read.shape = (w and h and h > 0) and Round(w / h, 2) or nil
	read.scale = Round(Num(Call(bar, "GetEffectiveScale")), 3)
	local fill = Call(bar, "GetStatusBarTexture")
	if fill then
		read.fill = Art(fill)
		local r, g, b = Call(bar, "GetStatusBarColor")
		r, g, b = Num(r), Num(g), Num(b)
		if r then read.fillColor = ("%.2f,%.2f,%.2f"):format(r, g or 0, b or 0) end
	end
	local box = Pixels(bar)
	local parent = Call(bar, "GetParent")
	local seen = {} -- (one part under two keys, our sample's glow: once, by the game's name)
	local keys = {}
	for key in pairs(bar) do if type(key) == "string" then keys[#keys + 1] = key end end
	table.sort(keys) -- (capitals first: the game's part names before ours)
	for _, key in ipairs(keys) do
		local value = bar[key]
		-- (Not the frame it's in: our samples keep their plate as frameBars.)
		if type(key) == "string" and type(value) == "table" and value ~= fill and value ~= parent then
			local okIs, isRegion = pcall(function() return value.GetObjectType ~= nil and value.GetRect ~= nil end)
			local kind = okIs and isRegion and Call(value, "GetObjectType")
			if kind and kind ~= "AnimationGroup" and kind ~= "MaskTexture" and not seen[value] and Inside(value, bar)
				and Showing(value) then
				seen[value] = true
				read.parts[key] = ReadRegion(value, bar)
				-- (Only what's near the bar counts for the cut: a glow 3000 px wide doesn't.)
				local px = Pixels(value)
				local entry = read.parts[key]
				if px and entry.w and entry.w < 2 and entry.h and entry.h < 6 then box = Grow(box, px) end
			end
		end
	end
	read.box = box and { Round(box[1], 0), Round(box[2], 0), Round(box[3], 0), Round(box[4], 0) } or nil
	local own = Pixels(bar)
	read.barBox = own and { Round(own[1], 0), Round(own[2], 0), Round(own[3], 0), Round(own[4], 0) } or nil
	-- (Sizes secret: the parts that show, sized and placed as the game's own
	-- template makes them; on screen, the first frame around it we can read.)
	local unread = not read.w
	for _, entry in pairs(read.parts) do if not entry.w then unread = true end end
	local reference = unread and template and Reference(template)
	if reference then
		read.geometryFrom = template
		-- (As big as the live bar where that's readable: the plate's template is 0x0.)
		if read.w and read.h and read.w > 0 and read.h > 0 then reference:SetSize(read.w, read.h) end
		local rw, rh = Num(Call(reference, "GetWidth")), Num(Call(reference, "GetHeight"))
		read.w, read.h = read.w or Round(rw, 1), read.h or Round(rh, 1)
		read.shape = read.shape or ((rw and rh and rh > 0) and Round(rw / rh, 2) or nil)
		for key, entry in pairs(read.parts) do
			local twin = reference[key]
			if not entry.w and type(twin) == "table" and twin.GetRect then
				local copy = ReadRegion(twin, reference)
				-- (Only a part the template itself lays out: the plate's icon and
				-- text are placed by the game's code as a cast starts, 1x1 till
				-- then. Forever 2026-11-19.)
				local pxW = copy.w and read.w and copy.w * read.w
				local pxH = copy.h and read.h and copy.h * read.h
				if pxW and pxH and pxW > 1.5 and pxH > 1.5 then
					entry.w, entry.h, entry.cx, entry.cy = copy.w, copy.h, copy.cx, copy.cy
				else
					entry.unplaced = true
				end
				entry.fontH = entry.fontH or copy.fontH
				entry.fontSize = entry.fontSize or copy.fontSize
			end
		end
	end
	if not read.box then
		local up = Call(bar, "GetParent")
		for _ = 1, 6 do
			if not up then break end
			local px = Pixels(up)
			-- (Not the whole screen: a plate's frames around it are as big as
			-- the world. No cut then.)
			local _, physH = ScreenSize()
			if px and (px[4] - px[2]) < physH / 3 then
				read.box = { Round(px[1], 0), Round(px[2], 0), Round(px[3], 0), Round(px[4], 0) }
				read.areaOf = Call(up, "GetName") or "a frame around it"
				local scale = Num(Call(bar, "GetEffectiveScale")) or Num(Call(up, "GetEffectiveScale"))
				local _, physH = ScreenSize()
				if scale and read.w then read.barPxW = Round(read.w * scale * physH / 768, 0) end
				break
			end
			up = Call(up, "GetParent")
		end
	end
	return read
end

-- (Right as the bars are read, so its stamp is theirs for build.py; the
-- kit's box off the screen for it: it sits over the top, where the target
-- frame is. Then a moment before the box comes back.)
local function Shot(name)
	if ns.PadTestBoxHide then ns.PadTestBoxHide() end
	local stamp = date("%m%d%y_%H%M%S")
	pcall(Screenshot)
	run.shots[#run.shots + 1] = { name = name, stamp = stamp, time = time() }
	Log(("SHOT %s %s"):format(name, stamp))
	return stamp
end
local function AfterShot()
	run.r:Sleep(AFTER_SHOT)
	if ns.padTestBox then ns.padTestBox:Show() end
end

local function Keep(key, read, stamp)
	if not read then
		Log(key .. ": not found")
		return
	end
	read.shot = stamp
	run.reads[key] = read
	local names = {}
	for name in pairs(read.parts or {}) do names[#names + 1] = name end
	table.sort(names)
	Log(("%s: %s %sx%s fill %s, shows %s"):format(key, read.forbidden and "FORBIDDEN" or "read",
		tostring(read.w), tostring(read.h), tostring(read.fill), table.concat(names, ", ")))
end

-- The game's bars.
local function PlayerBar()
	return _G.PlayerCastingBarFrame or _G.CastingBarFrame
end
local function PlateBar(unit)
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
	if not plate or Plain(Call(plate, "IsForbidden")) then return nil, plate and "forbidden" end
	local uf = plate.UnitFrame
	if not uf then return nil, "no UnitFrame" end
	return uf.castBar or uf.CastBar or (uf.CastBarsContainer and uf.CastBarsContainer.castBar), nil
end

-- Compare: one line per difference, game first.
local function Differ(a, b, off)
	-- (Unknown on either side, a size the game keeps secret: no finding.)
	if type(a) ~= "number" or type(b) ~= "number" then return false end
	return math.abs(a - b) > off
end
-- Two "r,g,b[,a]" colors more than a tenth apart on any part.
local function ColorOff(a, b)
	if not (a and b) then return false end
	local x, y = {}, {}
	for v in a:gmatch("[%d%.]+") do x[#x + 1] = tonumber(v) end
	for v in b:gmatch("[%d%.]+") do y[#y + 1] = tonumber(v) end
	for i = 1, 3 do
		if x[i] and y[i] and math.abs(x[i] - y[i]) > 0.1 then return true end
	end
	return false
end
local function Compare(real, ours)
	local findings = { checks = 0 }
	local function Say(text) findings[#findings + 1] = text end
	if real.forbidden or ours.forbidden then
		Say("can't read (forbidden)")
		return findings
	end
	findings.checks = 2 -- (shape, fill)
	if real.shape and ours.shape and math.abs(real.shape - ours.shape) / real.shape > SHAPE_OFF then
		Say(("SHAPE bar is %sx%s (%.1f:1) in game, %sx%s (%.1f:1) ours"):format(tostring(real.w), tostring(real.h),
			real.shape, tostring(ours.w), tostring(ours.h), ours.shape))
	end
	if real.fill ~= ours.fill then
		Say(("FILL %s in game, %s ours"):format(tostring(real.fill), tostring(ours.fill)))
	end
	local names, seen = {}, {}
	for name in pairs(real.parts) do if not seen[name] then seen[name] = true names[#names + 1] = name end end
	for name in pairs(ours.parts) do if not seen[name] then seen[name] = true names[#names + 1] = name end end
	table.sort(names)
	for _, name in ipairs(names) do
		local g, o = real.parts[name], ours.parts[name]
		findings.checks = findings.checks + 1 -- (shows in both)
		if g and o then findings.checks = findings.checks + (g.kind == "FontString" and 6 or 4) end
		if g and not o then
			Say(("MISSING %s (%s %s) shows in game, not ours"):format(name, tostring(g.kind), tostring(g.art or g.font or "")))
		elseif o and not g then
			Say(("EXTRA %s (%s %s) shows ours, not in game"):format(name, tostring(o.kind), tostring(o.art or o.font or "")))
		else
			-- (The icon's art is the spell's: never the same spell. Our copy of it
			-- too, cinematicAsIcon: run 2026-11-23 counted the pet's Firebolt.)
			-- (Nor art the game won't tell: nil on its side is unknown, not none.)
			local spellIcon = name == "Icon" or name == "cinematicAsIcon"
			if not spellIcon and g.art and g.art ~= o.art then
				Say(("ART %s: %s in game, %s ours"):format(name, tostring(g.art), tostring(o.art)))
			end
			-- (Its color: a theme's tint on the game's art shows here, 2026-11-19:
			-- your bar was purple, the preview gold, and nothing said so.)
			if g.kind ~= "FontString" and not spellIcon and ColorOff(g.color, o.color) then
				Say(("COLOR %s: %s in game, %s ours"):format(name, tostring(g.color), tostring(o.color)))
			end
			-- (A font string's width follows its words, which differ: height only.)
			local wide = g.kind ~= "FontString" and Differ(g.w, o.w, SIZE_OFF)
			if wide or Differ(g.h, o.h, SIZE_OFF * 4) then
				Say(("SIZE %s: %sx%s of the bar in game, %sx%s ours"):format(name, tostring(g.w), tostring(g.h),
					tostring(o.w), tostring(o.h)))
			end
			-- (The spark runs along the bar as the cast goes: up and down only.)
			-- (The spark, and its glow with it, run along the bar as the cast
			-- goes: their place along it isn't the look.)
			local moves = name == "Spark" or name == "StandardGlow"
			if (not moves and Differ(g.cx, o.cx, PLACE_X_OFF)) or Differ(g.cy, o.cy, PLACE_Y_OFF) then
				Say(("PLACE %s: middle at %s,%s of the bar in game, %s,%s ours"):format(name, tostring(g.cx),
					tostring(g.cy), tostring(o.cx), tostring(o.cy)))
			end
			if g.kind == "FontString" then
				if g.font ~= o.font then Say(("FONT %s: %s in game, %s ours"):format(name, tostring(g.font), tostring(o.font))) end
				if Differ(g.fontH, o.fontH, FONT_OFF) then
					Say(("FONT SIZE %s: %s (%s of the bar's height) in game, %s (%s) ours"):format(name,
						tostring(g.fontSize), tostring(g.fontH), tostring(o.fontSize), tostring(o.fontH)))
				end
				if g.justify ~= o.justify then
					Say(("JUSTIFY %s: %s in game, %s ours"):format(name, tostring(g.justify), tostring(o.justify)))
				end
			end
		end
	end
	return findings
end

local function SetCine(on)
	if not (ns.IsCineModeOn and Cinematic_ToggleCineMode) then return end
	if (ns.IsCineModeOn() and true or false) ~= on then
		Cinematic_ToggleCineMode()
		Log("CineMode turned " .. (on and "on" or "off") .. " by the test")
	end
end

-- Your settings: kept before the test changes them, put back after (and at
-- the next login if a reload cut the run short).
local function DB() return ns.GetDB and ns.GetDB() or ns.db end
local function KeepSettings()
	local db = DB()
	for _, key in ipairs(CAST_PAGES) do
		local switch = ns.PageSwitchOf and ns.PageSwitchOf(key)
		while switch do
			local known = false
			for _, kept in ipairs(KEPT_KEYS) do if kept == switch then known = true end end
			if not known then KEPT_KEYS[#KEPT_KEYS + 1] = switch end
			switch = ns.PageSwitchOf(switch)
		end
	end
	local kept = {}
	for _, key in ipairs(KEPT_KEYS) do kept[key] = { value = db[key] } end
	CinematicDB.previewMatchKept = kept
end
-- The nameplates the plate steps need, on for those steps only: enemies',
-- friendly players' and their pets' whole plates (out of CineMode the game's
-- own settings often show friendly units as a name only, so there was no
-- cast bar to read: user 2026-11-20, "the nameplate steps are not working").
-- Each one this client has; yours kept and put back (at login too).
local PLATE_CVARS = { nameplateShowAll = "1", nameplateShowEnemies = "1", nameplateShowFriends = "1",
	nameplateShowFriendlyPlayerPets = "1", nameplateShowFriendlyPets = "1", nameplateShowFriendlyPlayerMinions = "1",
	nameplateShowFriendlyNPCs = "1", nameplateShowOnlyNameForFriendlyPlayerUnits = "0", nameplateShowOnlyNames = "0" }
local function GetCVarSafe(name)
	local get = C_CVar and C_CVar.GetCVar or GetCVar
	local ok, value = pcall(get, name)
	return ok and value or nil
end
local function SetCVarSafe(name, value)
	local set = C_CVar and C_CVar.SetCVar or SetCVar
	pcall(set, name, value)
end
-- (Never in a fight: the game blocks addons changing nameplate settings then,
-- "blocked: UNKNOWN() (in combat)", 2026-11-20, with your pet fighting. Done
-- as the fight ends, in order.)
local afterFight = {}
local fightWatch = CreateFrame("Frame")
fightWatch:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	local list = afterFight
	afterFight = {}
	for _, fn in ipairs(list) do pcall(fn) end
end)
local function OutOfFight(fn, waiting)
	if not InCombatLockdown() then
		fn()
		return
	end
	afterFight[#afterFight + 1] = fn
	fightWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
	if waiting then Log(waiting) end
end
local function SetPlatesOn()
	local kept = CinematicDB.previewMatchCVars or {}
	for name, value in pairs(PLATE_CVARS) do
		local now = GetCVarSafe(name)
		if now ~= nil then
			if kept[name] == nil then kept[name] = now end
			if now ~= value then SetCVarSafe(name, value) end
		end
	end
	CinematicDB.previewMatchCVars = kept
	Log("nameplates on for the plate step")
end
local function PlatesOn()
	OutOfFight(SetPlatesOn, "in a fight: nameplates go on as it ends")
end
local function PlatesBack()
	local kept = CinematicDB and CinematicDB.previewMatchCVars
	if not kept then return false end
	OutOfFight(function()
		local now = CinematicDB and CinematicDB.previewMatchCVars
		if not now then return end
		for name, value in pairs(now) do SetCVarSafe(name, value) end
		CinematicDB.previewMatchCVars = nil
		Log("your nameplate settings put back")
	end, "in a fight: your nameplate settings go back as it ends")
	return true
end
local function PutBack()
	local platesBack = PlatesBack()
	local kept = CinematicDB and CinematicDB.previewMatchKept
	local db = DB()
	if not (kept and db) then return platesBack end
	for key, entry in pairs(kept) do db[key] = entry.value end
	CinematicDB.previewMatchKept = nil
	if ns.RefreshPlateCastStyle then pcall(ns.RefreshPlateCastStyle) end
	return true
end

-- The test's own samples, as the pages' previews make them, in a strip at
-- the screen's right, clear of the unit frames and your cast bar.
local strip
local samples = {} -- [kind] = bar
-- (All three casting, as your Hearthstone is: a channel's fill differs.)
local SAMPLE_ROWS = { { "player", "PLAYER", 1 }, { "unit", "TARGET", 1 }, { "plate", "PLATE", 1 } }
local function MakeSamples()
	if strip then return end
	strip = CreateFrame("Frame", nil, UIParent)
	strip:SetSize(300, 190)
	strip:SetPoint("LEFT", UIParent, "LEFT", 60, 60) -- (the right has the quest tracker)
	local back = strip:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0.05, 0.05, 0.07, 0.85)
	for i, row in ipairs(SAMPLE_ROWS) do
		local bar = ns.MakeCastLookSample(strip, row[1], row[3], row[2], 0.4)
		if bar then
			bar:ClearAllPoints()
			bar:SetPoint("TOP", strip, "TOP", 0, -24 - (i - 1) * 56)
			samples[row[1]] = bar
		end
	end
end
local function RefreshSamples()
	for _, bar in pairs(samples) do pcall(bar.Refresh, bar) end
end

-- What a phase's verdicts read straight off a bar (no sizes needed: Forever
-- keeps the target bar's secret).
local function Facts(bar)
	if not bar then return nil end
	local facts = {}
	-- (The look's own copy of the name when it shows (PlateCastStyle.lua's
	-- DressAs): the game's then sits faded where the game put it.)
	local copy = bar.cinematicAsText
	local copyShown = copy and Plain(Call(copy, "IsShown"))
	local text = copyShown and copy or bar.Text
	facts.copy = copyShown and true or false
	facts.justify = text and Plain(Call(text, "GetJustifyH"))
	if copyShown then
		local point, relative = Call(copy, "GetPoint", 1)
		facts.copyPoint = Plain(point)
		facts.copyBeside = relative ~= nil and relative == bar.cinematicAsIcon
	end
	facts.gameTextAlpha = bar.Text and Num(Call(bar.Text, "GetAlpha"))
	for _, part in ipairs({ "Border", "TextBorder" }) do
		local region = bar[part]
		facts[part] = region and Num(Call(region, "GetAlpha")) or nil
	end
	-- (The unit frames' border we put on: a shown texture of that atlas, not
	-- the bar's own Border.)
	facts.unitBorder = false
	for _, region in ipairs({ bar:GetRegions() }) do
		local atlas = Plain(Call(region, "GetAtlas"))
		if type(atlas) == "string" and atlas:lower() == "ui-castingbar-frame" and region ~= bar.Border
			and Plain(Call(region, "IsShown")) then
			facts.unitBorder = true
		end
	end
	local icon = copyShown and bar.cinematicAsIcon or bar.Icon
	local w = icon and Num(Call(icon, "GetWidth"))
	facts.iconW = w and Round(w, 1) or nil
	return facts
end

-- A verdict: the kit's (nil: a SKIP), and the store's list for build.py.
local verdicts = {}
local function Verdict(ok, text)
	local line = (ok == nil and "SKIP " or ok and "PASS " or "FAIL ") .. text
	verdicts[#verdicts + 1] = line
	local store = Store()
	store.lines = store.lines or {}
	if #store.lines < MAX_LINES then store.lines[#store.lines + 1] = ("%s %s VERDICT %s"):format(date("%H:%M:%S"),
		run and run.tag or "-", line) end
	if not (run and run.r) then return end
	if ok == nil then run.r:Skip(text) else run.r:Verdict(ok, text) end
end

-- The end (step 5, or Stop): the reads and shots stored, each pair compared.
local function Finish()
	if not run then return end
	local store = Store()
	store.reads, store.shots, store.verdicts = run.reads, run.shots, verdicts
	store.pairs = {}
	local summary = {}
	for _, phase in ipairs({ "game", "other" }) do
		for _, pair in ipairs(PAIRS) do
			local real, ours = run.reads[phase .. ":" .. pair.real], run.reads[phase .. ":" .. pair.ours]
			local name = pair.name .. (phase == "other" and " (other kind's look)" or "")
			local entry = { name = name, real = phase .. ":" .. pair.real, ours = phase .. ":" .. pair.ours }
			if real and ours then
				entry.findings = Compare(real, ours)
				local checks = math.max(entry.findings.checks, #entry.findings, 1)
				entry.findings.checks = nil
				entry.score = math.floor(100 * (checks - #entry.findings) / checks + 0.5)
				Log(("PAIR %s: score %d, %d differences"):format(name, entry.score, #entry.findings))
				for _, line in ipairs(entry.findings) do Log("  " .. line) end
				summary[#summary + 1] = ("%s %d"):format(name, entry.score)
			else
				entry.missing = not real and "game's not read" or "ours not read"
				Log(("PAIR %s: %s"):format(name, entry.missing))
			end
			store.pairs[#store.pairs + 1] = entry
		end
	end
	if strip then strip:Hide() end
	Log("preview match: " .. (#summary > 0 and table.concat(summary, ", ") or "no pair read"))
	run = nil
end

local function ReadSamples(phase, stamp)
	for kind, bar in pairs(samples) do
		Keep(phase .. ":ours:" .. kind, ReadBar(bar, "ours:" .. kind), stamp)
	end
end

-- Step 5: your picks back, the bars checked back as in step 1.
local function BackStep(r)
	run.tag = "back"
	PutBack()
	RefreshSamples()
	r:Sleep(1)
	for _, which in ipairs({ "player", "target" }) do
		local before = run.facts["game:" .. which]
		local now = Facts(which == "player" and PlayerBar() or _G.TargetFrameSpellBar)
		if before and now then
			Verdict(before.justify == now.justify and before.unitBorder == now.unitBorder,
				("%s bar back as before: name justify %s (was %s), our unit border %s (was %s)"):format(which,
					tostring(now.justify), tostring(before.justify), tostring(now.unitBorder), tostring(before.unitBorder)))
		else
			Verdict(nil, which .. " bar back as before: not read in step 1")
		end
	end
	Finish()
end

-- The other kind's game look, picked by the test.
local function SetOther()
	local db = DB()
	for _, key in ipairs(CAST_PAGES) do
		local switch = key
		while switch do
			db[switch] = true
			switch = ns.PageSwitchOf and ns.PageSwitchOf(switch)
		end
	end
	for _, id in ipairs({ "PLAYER", "TARGET" }) do
		db["plateCastOn_" .. id] = true
		db["plateCastFrame_" .. id] = false
		db["plateCastGameAs_" .. id] = true
	end
	db.plateCastGameAs_PLATE = true
	if ns.RefreshPlateCastStyle then pcall(ns.RefreshPlateCastStyle) end
	RefreshSamples()
end

local function CheckOther(which, facts, label)
	if not facts then
		Verdict(nil, label .. ": not read")
		return
	end
	if which == "plate" then
		Verdict(facts.unitBorder and facts.justify == "CENTER",
			("%s in the unit frames' game look: their border on %s, name %s"):format(
			label, tostring(facts.unitBorder), tostring(facts.justify)))
	else
		local hidden = (facts.Border or 0) < 0.01 and (facts.TextBorder or 0) < 0.01
		-- (Its place: LEFT or TOPLEFT (under yours on retail); unreadable on the
		-- target's bar, whose place the game keeps secret: not held against it.)
		local placed = facts.copyPoint == nil or (type(facts.copyPoint) == "string" and facts.copyPoint:find("LEFT", 1, true) ~= nil)
		Verdict(hidden and facts.copy and facts.justify == "LEFT" and placed,
			("%s in the nameplates' game look: border and box hidden %s, our name shown %s at %s, %s, icon %s wide, the game's name faded to %s"):format(
			label, tostring(hidden), tostring(facts.copy), tostring(facts.copyPoint), tostring(facts.justify),
			tostring(facts.iconW), tostring(facts.gameTextAlpha)))
	end
end

local CASTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" }

-- Steps 1 and 3: your cast, your bar, the target's and the samples read.
local function CastStep(r, phase)
	run.tag = phase
	PlatesBack() -- (a plate step skipped: its nameplate settings back first)
	local text = ("TARGET YOURSELF, then cast a spell with a CAST TIME (Hearthstone is best)%s."):format(
		phase == "other" and ". Your bars are in the other kind's game look now" or "")
	while true do
		r:WaitFor(text, { events = CASTS, filter = function(_, unit) return unit == "player" end })
		r:Sleep(INTO)
		RefreshSamples()
		-- (Your bar must be showing: a cast that ended early showed nothing,
		-- 2026-11-20. Then another cast is waited for.)
		local now = ReadBar(PlayerBar(), "player")
		if now and now.parts and next(now.parts) then break end
		Log("your cast bar isn't showing: waiting for another cast")
		text = "Your cast bar didn't show. Cast again, one with a longer CAST TIME (Hearthstone)."
	end
	local stamp = Shot(phase .. " cast")
	Keep(phase .. ":player", ReadBar(PlayerBar(), "player"), stamp)
	run.facts[phase .. ":player"] = Facts(PlayerBar())
	if UnitIsUnit("target", "player") then
		Keep(phase .. ":target", ReadBar(_G.TargetFrameSpellBar, "target", "TargetSpellBarTemplate"), stamp)
		run.facts[phase .. ":target"] = Facts(_G.TargetFrameSpellBar)
	else
		Log("target: not you, target bar not read")
	end
	ReadSamples(phase, stamp)
	-- (Your bar's art in the theme's color, Interface Recolor's irCast: the
	-- preview's in the same color, 2026-11-19.)
	local real, ours = run.reads[phase .. ":player"], run.reads[phase .. ":ours:player"]
	for _, part in ipairs({ "Border", "TextBorder" }) do
		local g = real and real.parts and real.parts[part]
		local o = ours and ours.parts and ours.parts[part]
		if g and o then
			Verdict(not ColorOff(g.color, o.color), ("%s: your bar's %s %s, the preview's %s"):format(phase, part,
				tostring(g.color), tostring(o.color)))
		end
	end
	if phase == "other" then
		CheckOther("unit", run.facts["other:player"], "your bar")
		CheckOther("unit", run.facts["other:target"], "target bar")
		CheckOther("unit", Facts(samples.unit), "target sample")
		CheckOther("plate", Facts(samples.plate), "plate sample")
	end
	AfterShot()
end

-- Steps 2 and 4: a nameplate's cast, its bar and our plate sample read.
-- (Nameplates on for the step only; never in a fight: as it ends.)
local function PlateStep(r, phase)
	run.tag = phase
	PlatesOn()
	local bar, unit
	while not bar do
		local _, castUnit = r:WaitFor("Nameplates are on. Get a CAST on one: fight something with your PET out (its spells "
			.. "count), or a caster mob. Nothing casting near you: Skip step.", { events = CASTS, filter = function(_, who)
				return type(who) == "string" and (who:find("^nameplate") ~= nil or who == "pet")
			end })
		unit = castUnit
		r:Sleep(INTO)
		local why
		bar, why = PlateBar(unit)
		if not bar then Log(("plate %s: %s, waiting for another"):format(tostring(unit), tostring(why or "no cast bar"))) end
	end
	RefreshSamples()
	local stamp = Shot(phase .. " plate")
	-- (No template sizes for a plate: its icon and name are placed by the
	-- game's code as a cast starts, the template's are meaningless.)
	local read = ReadBar(bar, "plate")
	Keep(phase .. ":plate", read, stamp)
	if read and read.parts then
		for _, name in ipairs({ "Text", "Icon" }) do
			local part = read.parts[name]
			if part then Log(("plate %s: points %s, justify %s"):format(name, tostring(part.points), tostring(part.justify))) end
		end
	end
	if phase == "other" then CheckOther("plate", Facts(bar), "nameplate bar") end
	AfterShot()
	PlatesBack()
end

-- Once a kit run (any step first): out of a fight, your settings kept, the
-- samples made and checked.
local function Ready(r)
	if run == false then return false end
	if run then
		run.r = r
		return true
	end
	-- (The old "previewmatch units": its own kit test now.)
	if (r.arg or ""):find("units") then
		r:Fail("the unit frames' run is /cine debug unitmatch now (masks: unitmasks, auras: unitauras)")
		run = false
		return false
	end
	if InCombatLockdown() then
		r:WaitFor("Leave the fight: the test starts out of one.", { events = { "PLAYER_REGEN_ENABLED" } })
	end
	if not ns.MakeCastLookSample then
		r:Fail("the cast bar page's sample maker is missing")
		run = false -- (said once a run: the next steps skip)
		return false
	end
	local store = Store()
	wipe(store)
	wipe(verdicts)
	local version, build = GetBuildInfo()
	local physW, physH = ScreenSize()
	store.client, store.build, store.started = Client(), ("%s %s"):format(tostring(version), tostring(build)), date()
	store.screen = { physW, physH }
	store.uiScale = Round(UIParent:GetEffectiveScale(), 4)
	run = { r = r, tag = "game", reads = {}, shots = {}, facts = {} }
	KeepSettings()
	r:Keep("kept", true)
	local db = DB()
	local settings = {}
	for _, key in ipairs(KEPT_KEYS) do settings[#settings + 1] = ("%s=%s"):format(key, tostring(db[key])) end
	Log(("start: %s %s, screen %dx%d, UI scale %s; %s"):format(store.client, store.build, physW, physH,
		tostring(store.uiScale), table.concat(settings, " ")))
	MakeSamples()
	strip:Show()
	RefreshSamples()
	-- (The samples: made from the game's templates, the icon in its place.)
	for kind, bar in pairs(samples) do
		local icon = bar.Icon
		local points = icon and Num(Call(icon, "GetNumPoints")) or 0
		Verdict(bar.fromTemplate ~= nil and points > 0, ("%s sample from the game's %s, icon anchored at %d points"):format(
			kind, tostring(bar.fromTemplate or "drawn stand-in"), points))
	end
	return true
end

local function Step(fn, ...)
	local args = { ... }
	return function(r)
		if not Ready(r) then return r:Skip("not set up") end
		fn(r, unpack(args))
	end
end

-- (Its readers, for the unit frames' run, Dev/PreviewMatchUnits.lua.)
ns.PreviewMatchKit = { Client = Client, Plain = Plain, Num = Num, Call = Call, Round = Round, Showing = Showing,
	ScreenSize = ScreenSize, Pixels = Pixels, Grow = Grow, Art = Art, ColorOff = ColorOff, SetCine = SetCine, DB = DB }

ns.TestKit.Define({
	name = "previewmatch",
	key = "previewMatchTest",
	title = "Preview match",
	about = "the cast bar previews next to the game's own bars, compared part by part (unit frames: unitmatch)",
	needs = "Out of a fight; a spell with a cast time (Hearthstone); something casting near you (your pet, a caster mob)",
	settings = KEPT_KEYS,
	cvars = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowFriends" },
	files = { "Style/PlateCastStyle.lua", "Style/StylePages.lua" },
	-- (Stop: what was read stored and compared; then your settings back.)
	finish = function()
		if run then Finish() end
	end,
	putBack = function()
		if strip then strip:Hide() end
		run = nil
		return PutBack() and "your cast bar and nameplate settings put back (nameplates: as a fight ends)" or "nothing to put back"
	end,
	steps = {
		{ key = "cast", title = "your cast: your bar, the target's and our samples", run = Step(CastStep, "game") },
		{ key = "plate", title = "a nameplate's cast and our plate sample", run = Step(PlateStep, "game") },
		{ key = "othercast", title = "the other kind's game look: your cast again", run = Step(function(r)
			SetOther()
			CastStep(r, "other")
		end) },
		{ key = "otherplate", title = "the other kind's game look: a nameplate's cast", run = Step(PlateStep, "other") },
		{ key = "back", title = "your picks put back, the bars as in step 1, each pair compared", handsOff = true,
			seconds = 2, run = Step(BackStep) },
	},
})

-- /cine debug castquick: Your Cast Bar's Quick rows on your real bar (PlateCastStyle.lua's
-- PlayerQuick, 2026-12-09; offline: Tools/offline/castquick.lua). Its own Define here, not a new
-- file (a new TOC line needs a game restart). Steps:
--   1 spots     hands off: each spot set in turn, your bar read (not casting): our copy of the
--               name shown or hidden, the game's faded, the box under the bar gone, all back at
--               the game's spot;
--   2 cast      you cast (Hearthstone): In bar centered + seconds left, then Left, then Above, read
--               on your bar while it casts (the name inside the bar, its words the spell's, the
--               timer at the right end), one shot each;
--   3 back      hands off: every row the game's: the game's name and box back, ours hidden.
do
	local function Bar()
		return _G.PlayerCastingBarFrame or _G.CastingBarFrame
	end
	local function Alpha(region)
		if not region then return nil end
		local ok, a = pcall(region.GetAlpha, region)
		return ok and type(a) == "number" and not (issecretvalue and issecretvalue(a)) and a or nil
	end
	local function Rect(region)
		local ok, l, b, w, h = pcall(region.GetRect, region)
		if ok and type(l) == "number" and not (issecretvalue and issecretvalue(l)) then return l, b, w, h end
	end
	local function Set(r, name, align, timer)
		r:Set("playerCastName", name)
		r:Set("playerCastNameAlign", align or "center")
		r:Set("playerCastTimer", timer or false)
		ns.RefreshPlateCastStyle()
	end
	-- (The page and every switch over it on: Your Cast Bar's rows need its page.)
	local function PageOn(r)
		local key = "playerCastStyle"
		while key do
			if not ns.db[key] then r:Set(key, true) end
			key = ns.PageSwitchOf(key)
		end
	end
	local function Read(r, label)
		local bar = Bar()
		local copy, text, box = bar.cinematicAsText, bar.Text, bar.TextBorder
		local copyShown = copy and copy:IsShown() and true or false
		r:Log(("%s: our copy %s, shown %s, words %s, justify %s; game's name alpha %s, words %s; box alpha %s; attached %s")
			:format(label, tostring(copy ~= nil), tostring(copyShown), tostring(copy and copy:GetText()),
			tostring(copy and copy:GetJustifyH()), tostring(Alpha(text)), tostring(text and text:GetText()),
			tostring(Alpha(box)), tostring(bar.attachedToPlayerFrame)))
		return copy, copyShown, text, box
	end
	-- (The copy's letters inside the bar: its box's middle within the bar's height, its ends within the bar.)
	local function Inside(bar, copy)
		local bl, bb, bw, bh = Rect(bar)
		local cl, cb, cw, ch = Rect(copy)
		if not (bl and cl) then return nil, "rects not read" end
		local mid = cb + ch / 2
		local textW = copy:GetStringWidth() or 0
		local ok = mid >= bb and mid <= bb + bh and cl >= bl - 0.5 and cl + cw <= bl + bw + 0.5 and textW <= cw + 0.5
		return ok, ("bar %.1f,%.1f %.1fx%.1f; name box %.1f,%.1f %.1fx%.1f, letters %.1f wide"):format(bl, bb, bw, bh,
			cl, cb, cw, ch, textW)
	end
	-- (Run q3755: Left read LEFT and drew centered. Placed by one point now, its box its letters: where
	-- the box is, is where they're drawn. want: "center" (the bar's middle, less the timer's half when
	-- it's on) or "left" (the bar's left end + 4).)
	local function Placed(bar, copy, want, timerOn)
		local bl, _, bw = Rect(bar)
		local cl, _, cw = Rect(copy)
		if not (bl and cl) then return nil, "rects not read" end
		if want == "left" then
			return math.abs(cl - (bl + 4)) < 1.5, ("name's left %.1f, the bar's left + 4 %.1f"):format(cl, bl + 4)
		end
		local mid, aim = cl + cw / 2, bl + bw / 2 + (timerOn and -13 or 0)
		return math.abs(mid - aim) < 1.5, ("name's middle %.1f, aimed at %.1f"):format(mid, aim)
	end
	local function Above(bar, copy)
		local _, bb, _, bh = Rect(bar)
		local _, cb = Rect(copy)
		if not (bb and cb) then return nil, "rects not read" end
		return cb >= bb + bh, ("bar top %.1f, name bottom %.1f"):format(bb + bh, cb)
	end
	-- (What a font string says about being drawn: each read on its own, a secret or an error as such.)
	local function Draws(r, label, region)
		if not region then return r:Log(label .. ": none") end
		local function Get(method)
			local fn = region[method]
			if not fn then return "no " .. method end
			local got = { pcall(fn, region) }
			if not got[1] then return "error " .. tostring(got[2]) end
			for i = 2, #got do
				local v = got[i]
				if issecretvalue and issecretvalue(v) then got[i] = "secret"
				elseif type(v) == "number" then got[i] = ("%.2f"):format(v)
				elseif type(v) == "table" then got[i] = (v.GetName and v:GetName()) or "table"
				else got[i] = tostring(v) end
			end
			return table.concat(got, ",", 2)
		end
		r:Log(("%s: visible %s, alpha %s, effective alpha %s, color %s, font %s, layer %s, text %s, height %s, rect %s, parent %s")
			:format(label, Get("IsVisible"), Get("GetAlpha"), Get("GetEffectiveAlpha"), Get("GetTextColor"), Get("GetFont"),
			Get("GetDrawLayer"), Get("GetText"), Get("GetStringHeight"), Get("GetRect"), Get("GetParent")))
	end
	local function TimerShown(bar)
		for _, region in ipairs({ bar:GetRegions() }) do
			if region.GetJustifyH and region ~= bar.Text and region ~= bar.cinematicAsText and region:IsShown()
				and region:GetJustifyH() == "RIGHT" then
				return true, region:GetText()
			end
		end
		return false
	end

	ns.TestKit.Define({
		name = "castquick",
		key = "castQuickTest",
		title = "Your cast bar's Quick rows",
		about = "Your Cast Bar tab's Quick rows (spell name in bar / above / hidden, seconds left) on your real bar",
		needs = "Out of a fight; a spell with a cast time (Hearthstone)",
		gamepad = false,
		settings = { "playerCastQuickTheme", "playerCastName", "playerCastNameAlign", "playerCastTimer", "playerCastStyle", "ufStyle" },
		files = { "Style/PlateCastStyle.lua" },
		steps = {
			{ key = "spots", title = "each spot on your bar, not casting", handsOff = true, seconds = 2, run = function(r)
				if not Bar() then return r:Skip("no cast bar of yours (PlayerCastingBarFrame / CastingBarFrame)") end
				PageOn(r)
				Set(r, "game")
				local _, shown, text, box = Read(r, "game's spot")
				local copy
				local boxWas = Alpha(box)
				r:Verdict(not shown and (Alpha(text) or 0) > 0.5, "game's spot: the game's name, no copy of ours")
				Set(r, "inbar")
				copy, shown, text, box = Read(r, "in bar")
				r:Verdict(shown and (Alpha(text) or 1) < 0.01, "in bar: our copy shown, the game's name faded")
				r:Verdict(copy and copy:GetJustifyH() == "CENTER", "in bar: centered")
				if box then r:Verdict((Alpha(box) or 1) < 0.01, "in bar: the box under the bar gone") end
				Set(r, "inbar", "left")
				copy = Read(r, "in bar, left")
				r:Verdict(copy and copy:GetJustifyH() == "LEFT", "in bar, left: lined up left")
				Set(r, "above")
				_, shown = Read(r, "above")
				r:Verdict(shown, "above: our copy shown")
				Set(r, "hidden")
				_, shown, text = Read(r, "hidden")
				r:Verdict(not shown and (Alpha(text) or 1) < 0.01, "hidden: neither name shown")
				Set(r, "game")
				_, shown, text, box = Read(r, "game's spot again")
				r:Verdict(not shown and (Alpha(text) or 0) > 0.5, "back at the game's spot: the game's name, ours hidden")
				if box and boxWas then r:Verdict(Alpha(box) == boxWas, ("back: the box as it was (%s)"):format(tostring(boxWas))) end
			end },
			{ key = "cast", title = "you cast: in bar, left, above, read while casting", run = function(r)
				local bar = Bar()
				if not bar then return r:Skip("no cast bar of yours") end
				PageOn(r)
				Set(r, "inbar", "center", true)
				r:WaitFor("Cast a spell with a cast time (Hearthstone is best) and let it run", {
					events = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" },
					filter = function(_, unit) return unit == "player" end,
				})
				r:Sleep(0.4)
				local copy, shown, text = Read(r, "casting, in bar")
				r:Verdict(shown, "casting, in bar: our copy shown")
				r:Verdict(copy and text and copy:GetText() == text:GetText(), "casting, in bar: our copy says the spell")
				local inside, detail = Inside(bar, copy)
				r:Log("  " .. tostring(detail))
				r:Verdict(inside, "casting, in bar: the name inside the bar")
				local placed, placedDetail = Placed(bar, copy, "center", true)
				r:Verdict(placed, "casting, in bar: centered where drawn (" .. tostring(placedDetail) .. ")")
				local timerOn, words = TimerShown(bar)
				r:Verdict(timerOn, ("casting: seconds left shown (%s)"):format(tostring(words)))
				-- (Run q20e8: read shown, the right words, inside the bar, but not drawn in its shot, the
				-- timer beside it drawn. What each says about being drawn, and a plain font string of the
				-- test's own on the bar's middle-left as a control: drawn in the shot or not.)
				local timer
				for _, region in ipairs({ bar:GetRegions() }) do
					if region.GetJustifyH and region ~= bar.Text and region ~= copy and region:GetJustifyH() == "RIGHT" then
						timer = region
					end
				end
				Draws(r, "our copy", copy)
				-- (Run qc1cc: read shown with alpha 0, never drawn. Drawn needs both at 1.)
				local okA, copyA = pcall(copy.GetAlpha, copy)
				local okC, _, _, _, colorA = pcall(copy.GetTextColor, copy)
				r:Verdict(okA and okC and type(copyA) == "number" and copyA > 0.99 and (colorA == nil or colorA > 0.99),
					("casting, in bar: our copy drawable (alpha %s, color alpha %s)"):format(tostring(copyA), tostring(colorA)))
				Draws(r, "our timer", timer)
				Draws(r, "the game's name", text)
				-- (The red control text, drawn in qc1cc's shot, settled that ours draws on the bar: gone.)
				r:Shot("in bar, centered, seconds left", { behind = bar })
				if not bar:IsShown() then
					r:Log("your cast ended before the next shots (cast over): left and above read on a hidden bar")
				end
				Set(r, "inbar", "left", true)
				copy = Read(r, "casting, in bar, left")
				inside, detail = Inside(bar, copy)
				r:Log("  " .. tostring(detail))
				r:Verdict(inside and copy:GetJustifyH() == "LEFT", "casting, left: inside the bar, lined up left")
				placed, placedDetail = Placed(bar, copy, "left")
				r:Verdict(placed, "casting, left: at the bar's left end where drawn (" .. tostring(placedDetail) .. ")")
				r:Shot("in bar, left", { behind = bar })
				Set(r, "above")
				copy, shown = Read(r, "casting, above")
				local over, overDetail = Above(bar, copy)
				r:Log("  " .. tostring(overDetail))
				r:Verdict(shown and over, "casting, above: the name over the bar")
				r:Shot("above", { behind = bar })
			end },
			-- (The Quick themes, the user 2026-12-09: "a cinematic theme ... put the spell name in the bar". On
			-- the page as a player gets there, its own buttons clicked: Cinematic, a row changed (edited), Cinematic
			-- again (undone), The game's. Each button checked clear of everything; a shot each.)
			{ key = "themes", title = "the Quick themes on the page, its buttons clicked", handsOff = true, seconds = 12,
				run = function(r)
				local bar = Bar()
				if not bar then return r:Skip("no cast bar of yours") end
				PageOn(r)
				for _, key in ipairs({ "playerCastQuickTheme", "playerCastName", "playerCastNameAlign", "playerCastTimer" }) do
					r:Set(key, ns.db[key])
				end
				ns.CastQuickPickTheme("game")
				local ok, err = pcall(ns.OpenOptions, "Player Cast Style")
				r:Sleep(0.6)
				local panel = _G.SettingsPanel or UIParent
				r:Verdict(ok and panel:IsShown(), "Your Cast Bar opened" .. (ok and "" or (": " .. tostring(err))))
				-- (A shown button of the page by its value and words: the Segments rows' own.)
				local function Find(value, words, root)
					root = root or panel
					local found
					local function Walk(frame, depth)
						if found or depth > 14 then return end
						if frame.value == value and frame.IsVisible and frame:IsVisible() and frame.GetRegions then
							for _, region in ipairs({ frame:GetRegions() }) do
								if region.GetText and region:GetText() == words then found = frame end
							end
						end
						for _, child in ipairs({ frame:GetChildren() }) do Walk(child, depth + 1) end
					end
					Walk(root, 0)
					return found
				end
				-- (Edited: neither theme lit on the page, Style/UnitPage.lua; "(edited)" beside them till 2026-12-26.)
				local function EditedShown()
					local ours, games = Find("cinematic", "Cinematic"), Find("game", "The game's")
					return ours and games and not ours.on and not games.on and true or false
				end
				local function Theme()
					local key, edited = ns.CastQuickThemeNow()
					return tostring(key) .. (edited and " (edited)" or "")
				end
				local function Click(value, words)
					local button = Find(value, words)
					r:Verdict(button ~= nil, ("%s: its button shown"):format(words))
					if not button then return nil end
					local hits = r:Overlaps(button, panel)
					r:Verdict(#hits == 0, ("%s: nothing over it (%s)"):format(words, table.concat(hits, ", ")))
					button:Click()
					r:Sleep(0.3)
					return button
				end
				r:Verdict(Theme() == "game" and not EditedShown(), "at the start: The game's, lit: " .. Theme())
				-- (Run q24e1: not found 0.6 s after opening, the page not drawn yet. Waited for, up to 3 s.)
				for _ = 1, 12 do
					if Find("cinematic", "Cinematic") then break end
					r:Sleep(0.25)
				end
				if not Click("cinematic", "Cinematic") then return end
				local copy, shown = Read(r, "Cinematic picked")
				r:Verdict(ns.db.playerCastName == "inbar" and Theme() == "cinematic" and not EditedShown(),
					"Cinematic: the spell name in the bar, shown as Cinematic: " .. Theme())
				r:Verdict(shown and copy and copy:GetJustifyH() == "CENTER", "Cinematic: your bar's name moved in (our copy shown)")
				r:Shot("Your Cast Bar, Cinematic theme", { behind = panel })
				ns.castPage.Go({ t = "text", r = "PLAYER" }) -- (its Spell name page has the row)
				r:Sleep(0.3)
				if not Click("left", "Left") then return end
				ns.castPage.Go({ t = "one", r = "PLAYER" })
				r:Sleep(0.3)
				r:Verdict(Theme() == "cinematic (edited)" and EditedShown(), "a row changed: neither theme lit: " .. Theme())
				r:Shot("Your Cast Bar, Cinematic edited", { behind = panel })
				Click("cinematic", "Cinematic")
				r:Verdict(ns.db.playerCastNameAlign == "center" and Theme() == "cinematic" and not EditedShown(),
					"Cinematic again: your change undone, lit: " .. Theme())
				Click("game", "The game's")
				local text, box
				_, shown, text, box = Read(r, "The game's picked")
				r:Verdict(ns.db.playerCastName == "game" and Theme() == "game" and not shown,
					"The game's: every row its default, our copy hidden: " .. Theme())
				-- (The user 2026-12-09: after The game's, the name and box missing on the real bar. This step
				-- passed then: it never read them.)
				r:Verdict((Alpha(text) or 0) > 0.5, ("The game's: the game's name back (alpha %s)"):format(tostring(Alpha(text))))
				if box then r:Verdict((Alpha(box) or 0) > 0.5, ("The game's: the box back (alpha %s)"):format(tostring(Alpha(box)))) end
				r:Shot("Your Cast Bar, The game's theme", { behind = panel })
				if panel ~= UIParent and panel:IsShown() and HideUIPanel then pcall(HideUIPanel, panel) end
			end },
			-- (The user's path, 2026-12-09: Cinematic, then The game's clicked on the page while your bar
			-- shows a cast; after it, "name and box missing". The theme row clicked as you do it; the name and
			-- box read at once, through the cast and at the next cast.)
			{ key = "themecast", title = "The game's theme clicked while you cast", run = function(r)
				local bar = Bar()
				if not bar then return r:Skip("no cast bar of yours") end
				PageOn(r)
				for _, key in ipairs({ "playerCastQuickTheme", "playerCastName", "playerCastNameAlign", "playerCastTimer" }) do
					r:Set(key, ns.db[key])
				end
				ns.CastQuickPickTheme("game")
				local _, _, text0, box0 = Read(r, "before, The game's")
				local textWas, boxWas = Alpha(text0), Alpha(box0)
				local ok = pcall(ns.OpenOptions, "Player Cast Style")
				r:Sleep(0.6)
				local panel = _G.SettingsPanel or UIParent
				r:Verdict(ok and panel:IsShown(), "Your Cast Bar opened")
				local function Find(value, words)
					local found
					local function Walk(frame, depth)
						if found or depth > 14 then return end
						if frame.value == value and frame.IsVisible and frame:IsVisible() and frame.GetRegions then
							for _, region in ipairs({ frame:GetRegions() }) do
								if region.GetText and region:GetText() == words then found = frame end
							end
						end
						for _, child in ipairs({ frame:GetChildren() }) do Walk(child, depth + 1) end
					end
					Walk(panel, 0)
					return found
				end
				-- (Run qab2b: after the themes step closed the window, not found 0.6 s after opening again.
				-- Waited for, up to 3 s.)
				local cinematic
				for _ = 1, 12 do
					cinematic = Find("cinematic", "Cinematic")
					if cinematic then break end
					r:Sleep(0.25)
				end
				r:Verdict(cinematic ~= nil, "Cinematic: its button shown")
				if not cinematic then return end
				cinematic:Click()
				-- (Run q24e1: the user cancelled the Hearthstone, not wanting to go home. Any cast does; the
				-- reads that matter are mid-cast, 1.4 s in.)
				r:WaitFor("Cast any spell with a cast time (a heal on yourself is fine). Cancel it after 2 seconds if you like", {
					events = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" },
					filter = function(_, unit) return unit == "player" end,
				})
				r:Sleep(0.4)
				Read(r, "casting, Cinematic")
				local game = Find("game", "The game's")
				r:Verdict(game ~= nil, "The game's: its button shown")
				if not game then return end
				game:Click()
				local function Back(label)
					local _, shown, text, box = Read(r, label)
					r:Log(("  %s: name shown %s, box shown %s, bar shown %s"):format(label, tostring(text and text:IsShown()),
						tostring(box and box:IsShown()), tostring(bar:IsShown())))
					r:Verdict(not shown and (Alpha(text) or 0) > 0.5 and (Alpha(text) or 0) >= (textWas or 1) - 0.01,
						("%s: the game's name back (alpha %s, before %s)"):format(label, tostring(Alpha(text)), tostring(textWas)))
					if box then
						r:Verdict((Alpha(box) or 0) >= (boxWas or 1) - 0.01,
							("%s: the box back (alpha %s, before %s)"):format(label, tostring(Alpha(box)), tostring(boxWas)))
					end
				end
				Back("The game's clicked, casting")
				r:Shot("The game's clicked mid-cast", { behind = panel })
				r:Sleep(1)
				Back("a second on")
				r:WaitFor("Let the cast finish, or cancel it", {
					events = { "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED" },
					filter = function(_, unit) return unit == "player" end,
				})
				r:Sleep(0.4)
				Back("the cast over")
				if panel ~= UIParent and panel:IsShown() and HideUIPanel then pcall(HideUIPanel, panel) end
			end },
			{ key = "back", title = "every row the game's again", handsOff = true, seconds = 2, run = function(r)
				if not Bar() then return r:Skip("no cast bar of yours") end
				Set(r, "game")
				local _, shown, text = Read(r, "back")
				r:Verdict(not shown and (Alpha(text) or 0) > 0.5, "back: the game's name shown, ours hidden")
				r:Verdict(not ns.CastPlayerQuickOn(ns.db), "back: Quick off")
			end },
		},
	})
end
