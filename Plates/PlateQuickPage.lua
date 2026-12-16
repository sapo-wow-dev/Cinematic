-- Nameplate Style's Quick tab (the user, 2026-12-01): one switch each for the looks
-- players ask for most. Nothing new is drawn: each switch writes settings the other
-- tabs already have (Layout's parts, Cast Bars, the Style hub's Overrides), and reads
-- them back to show On, Off or Custom (changed by hand on another tab).
-- Built from the other tabs' parts: the shared plate preview on the left (as Layout's),
-- the Style Studio's editor on the right, its parts as sub-tabs (Name, Cast bar, Parts,
-- Size). A switch is a field with writes(on) (Editor.lua's Studio.Apply), so Undo puts
-- back every setting it changed, and Reset puts its Off back.
-- What a switch measures (the name's place in the bar, the spell icon's size, the cast
-- bar's width) is read off the preview's copy of the game's plate, as Layout's presets
-- are: it fits your plate style. Layout's switches write All plates' layout.
-- No two switches write the same setting. Layout is Forever's only: those rows hidden on
-- retail, as the Layout tab is (hide-unclickable).
local _, ns = ...
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L
local Studio = ns.Studio
local R = Studio.R

local PAGE = "Nameplate Quick"
local function DB() return ns.GetDB and ns.GetDB() or ns.db end

-- A setting a switch writes: a db key (a string), or one field of a part of All plates'
-- layout (LayoutAt). get, put and its default (Off's value unless the switch says).
local layoutAt = {}
local function LayoutAt(partKey, field)
	local id = partKey .. "|" .. field
	if layoutAt[id] then return layoutAt[id] end
	local made = { layout = true, part = partKey, field = field, default = nil }
	function made.get()
		local p = ns.PlateLayoutPart(ns.PlateLayoutGet("all"), partKey)
		return p and p[field]
	end
	function made.set(value)
		if not DB() then return end
		local p = ns.PlateLayoutPart(ns.PlateLayoutGet("all", true), partKey, true)
		p[field] = value
	end
	layoutAt[id] = made
	return made
end
local function Get(target)
	if type(target) == "table" then return target.get() end
	local db = DB()
	return db and db[target]
end
local function Default(target)
	if type(target) == "table" then return target.default end
	return Studio.ProfileDefault(target)
end
local function Same(a, b)
	if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.001 end
	return a == b
end

-- The preview's copy of the game's plate (the page's), for what's measured.
local function Copy()
	local page = ns.plateQuickPage
	local plate = page and page.holder and page.holder.gamePlate
	return plate and plate.gameCopy
end
local function Path(frame, path)
	for name in path:gmatch("[^.]+") do frame = type(frame) == "table" and frame[name] or nil end
	return frame
end

-- What each switch measures off the preview (nil: no plate to measure, nothing written).
local MEASURE = {}
-- The name's move down into the bar, in the plate's units (Layout's Name in the bar preset's
-- way, PlateLayoutPage.lua): from where it is now.
-- A point of a region on screen: its middle, top or bottom (y), or its middle, left or right (x).
local X_POINTS = { x = true, left = true, right = true }
local function At(region, where)
	local ok, value = pcall(function()
		local eff = region:GetEffectiveScale()
		local x, y = region:GetCenter()
		if where == "top" then y = region:GetTop() elseif where == "bottom" then y = region:GetBottom() end
		if where == "left" then x = region:GetLeft() elseif where == "right" then x = region:GetRight() end
		return (X_POINTS[where] and x or y) * eff
	end)
	if ok and type(value) == "number" then return value end
end
local function CastBar() local copy = Copy() return copy and Path(copy, "CastBarsContainer.castBar") end
-- The game's gap between the debuffs and what they sit on (its Debuff padding setting), in the
-- plate's units: 0 where it can't be read.
local function DebuffPadding()
	local ok, pad = pcall(function()
		return _G.CVarCallbackRegistry:GetCVarNumberOrDefault(_G.NamePlateConstants.DEBUFF_PADDING_CVAR)
	end)
	return ok and type(pad) == "number" and pad or 0
end
-- (The user 2026-12-01: "why does name in bar move the debuffs in the bar too? debuffs should sit
-- nicely above the bar": they hang on the name, and were given the name's move too, so they went
-- down twice, into the bar. Hung over the name or the bar instead: MEASURE.debuffsOn, below.)
-- A region's height on screen (nil: not readable).
local function Height(region)
	local ok, h, eff = pcall(function() return region:GetHeight(), region:GetEffectiveScale() end)
	if ok and type(h) == "number" and h > 0 and type(eff) == "number" then return h * eff end
end
-- What the debuffs hang on with the name in the bar: the name or the health bar, whichever's top is
-- higher once the name is in the bar (its middle on the bar's). Hung by one point, bottom left on its
-- top left (Layout's "aboveleft"), the game's padding apart. (Run qc500: moved by an offset they
-- went less far than asked in HealthFocus, 3 units 1.2 on screen where the name's 24 were 14.4: the
-- game anchors the row twice, the bar's left middle and the name's top.)
-- (Over the bar's border too: the game draws its background 3 over the bar's frame and the target
-- outline 2 over that (Blizzard_NamePlateUnitFrame.lua, its SELECTED_BORDER_OFFSETS); on the frame's
-- top they covered the border, the user's shot 2026-12-01 on a targeted plate. The outline counted
-- shown or not, so targeting a plate can't put it under them.)
-- (The same worked out from the game's own numbers for your nameplate style, no preview needed: the
-- user 2026-12-09, the welcome window's Cinematic layout picks the Cinematic theme with no Quick tab
-- built. Blizzard_NamePlateUnitFrame.lua's UpdateAnchors: the name's text height healthBarFontHeight,
-- the bar healthBarHeight; Modern's background 3 over the bar, Classic's border centered on the bar's
-- container (the bar 0.5 up in it), the target outline SELECTED_BORDER_OFFSETS.topLeftY over that.
-- The page's Height and the name's Size (written before, THEME_ORDER) times them. nil: no numbers.)
local function GameDebuffsHang()
	local so = _G.NamePlateSetupOptions
	local barH, fontH = so and tonumber(so.healthBarHeight), so and tonumber(so.healthBarFontHeight)
	if not (barH and barH > 0 and fontH and fontH > 0) then return nil end
	local db = DB() or {}
	local tall = (ns.plateSizes or {}).height and tonumber(db.plateStyleHeight) or 1
	barH = barH * tall
	local nameH = fontH * (tonumber(db.othersMarkLookTextSize) or 1)
	local consts = _G.NamePlateConstants
	local sel = consts and consts.SELECTED_BORDER_OFFSETS
	local selUp = sel and tonumber(sel.topLeftY) or 0
	-- (Heights over the bar's middle.)
	local barTop, bgTop = barH / 2
	if so.useClassicHealthBar then
		-- (Its own size, SetSize(width, healthBarBorderHeight): the page's Height
		-- sets the container's height only, not the border's. Checkup 2026-12-09.)
		local borderH = tonumber(so.healthBarBorderHeight) or 0
		bgTop = borderH / 2 - 0.5 * (tonumber(so.verticalScale) or 1)
	else
		bgTop = barTop + 3
	end
	local edge = math.max(barTop, bgTop, bgTop + selUp)
	if nameH / 2 >= edge then return "name", 0 end
	return "healthBar", math.ceil(edge - barTop - 0.001)
end
ns.PlateQuickGameDebuffsHang = GameDebuffsHang -- (the tests read it)
local function DebuffsHang()
	local to, over = GameDebuffsHang()
	if to then return to, over end
	return ns.PlateQuickMeasuredDebuffsHang()
end
function ns.PlateQuickMeasuredDebuffsHang()
	local copy = Copy()
	local container = copy and copy.HealthBarsContainer
	local health = container and container.healthBar
	-- (The bar you see, the debuffs hung on it: Classic's container is wider, run q3fd5.)
	local bar = health or container
	if not (copy and bar) then return nil end
	local barTop, barMid, nameH = At(bar, "top"), At(bar, "y"), Height(copy.name)
	if not (barTop and barMid and nameH) then return nil end
	local edge = barTop
	for _, region in ipairs({ health and health.bgTexture, health and health.selectedBorder }) do
		local top = region and At(region, "top")
		if top and top > edge then edge = top end
	end
	-- (Where the name's top ends up: Name in bar has the game center it on the bar (Layout's name
	-- inbar), its middle on the bar's. Classic's name is taller than its bar.)
	local landed = barMid + nameH / 2
	if landed >= edge then return "name", 0 end
	local debuffs = Path(copy, "AurasFrame.DebuffListFrame")
	local okE, debEff = pcall(function() return debuffs:GetEffectiveScale() end)
	debEff = okE and type(debEff) == "number" and debEff > 0 and debEff or copy:GetEffectiveScale()
	return "healthBar", math.ceil((edge - barTop) / debEff - 0.001)
end
function MEASURE.debuffsOn()
	return (DebuffsHang())
end
-- The gap over what they hang on: the border's height over the bar, and the game's padding.
function MEASURE.debuffsGap()
	local to, over = DebuffsHang()
	if not to then return nil end
	return over + DebuffPadding()
end
-- (iconInScale, castDown and healthDown from the game's own heights for your nameplate style
-- (NamePlateSetupOptions), times Cast Bars' Height and icon Size, as Cast bar height's shares are: measured off
-- the preview and rounded to whole units, a 4 to 8 pixel bar came out a unit or two off as the preview's scale
-- changed, and the cast bar's gap under the health bar grew with each Cast bar height, 1.08 to 3.25, run
-- qf932 (q2060: 1.82). The measuring kept for a client without them.)
local function GameHeights()
	local so = _G.NamePlateSetupOptions
	local cast, icon = so and tonumber(so.castBarHeight), so and tonumber(so.castIconHeight)
	if not (cast and cast > 0 and icon and icon > 0) then return nil end
	local db = DB() or {}
	return cast * (tonumber(db.plateCastHeight) or 1), icon * (tonumber(db.plateCastIconSize) or 1)
end
local function Tenth(v) return math.floor(v * 10 + 0.5) / 10 end
-- The spell name's letters on screen, bottom and top (not its box: the game may stretch that over
-- the whole bar), lined up in the box as its JustifyV says. nil: not readable.
local function Letters(text)
	local ok, bottom, top = pcall(function()
		local eff = text:GetEffectiveScale()
		local h = text:GetStringHeight() * eff
		local b, t = text:GetBottom() * eff, text:GetTop() * eff
		local v = text:GetJustifyV()
		if v == "TOP" then return t - h, t elseif v == "BOTTOM" then return b, b + h end
		local mid = (b + t) / 2
		return mid - h / 2, mid + h / 2
	end)
	if ok and type(bottom) == "number" and type(top) == "number" and top > bottom then return bottom, top end
end
-- The letters' height in the plate's units (nil: not readable). The game's own first: the spell
-- name's text height castBarFontHeight (Blizzard_NamePlateUnitFrame.lua), times Cast Bars' Size; the
-- preview's letters only on a client without it.
local function GameLettersHeight()
	local so = _G.NamePlateSetupOptions
	local font = so and tonumber(so.castBarFontHeight)
	if not (font and font > 0) then return nil end
	return font * (tonumber((DB() or {}).plateCastTextSize) or 1)
end
ns.PlateQuickGameLettersHeight = GameLettersHeight -- (the tests read it)
function ns.PlateQuickMeasuredLettersHeight()
	local copy, bar = Copy(), CastBar()
	if not (copy and bar and bar.Text) then return nil end
	local bottom, top = Letters(bar.Text)
	return bottom and (top - bottom) / copy:GetEffectiveScale()
end
local function LettersHeight()
	return GameLettersHeight() or ns.PlateQuickMeasuredLettersHeight()
end
-- How far below the bar's middle the spell name's middle goes in the bar (the user 2026-12-02, two
-- shots: on the bar's middle it reached up over the health bar): its letters' bottom on the bar's
-- bottom; letters taller than the bar, their top on the bar's top instead, so they hang out below,
-- never up over the health bar. In the plate's units, 0 or less.
local function SpellDrop(barH, lettersH)
	local drop = Tenth(math.abs(barH - lettersH) / 2)
	return drop == 0 and 0 or -drop
end
ns.PlateQuickSpellDrop = SpellDrop
-- (The spell name hangs on the spell icon, and the cast bar sits on the icon: a hang on the
-- cast bar is a loop Layout refuses (run qae0d's probe). Moved up into the bar instead, its
-- left kept by the icon: its middle onto the bar's, then down by SpellDrop. Measured again with
-- the name in the bar already, the same move: no change.)
function MEASURE.spellY()
	local copy, bar = Copy(), CastBar()
	if not (copy and bar and bar.Text) then return nil end
	local bottom, top = Letters(bar.Text)
	local barMid, barH = At(bar, "y"), Height(bar)
	if not (bottom and barMid and barH) then return nil end
	local k = copy:GetEffectiveScale()
	local now = LayoutAt("castText", "y").get() or 0
	local move = (barMid - (bottom + top) / 2) / k + SpellDrop(barH / k, (top - bottom) / k)
	-- (On the bottom already, within half a unit on screen: kept. Measured again each pick, it moved by a
	-- fraction of a pixel each time, run q139a: -2.50, -2.80, -2.10.)
	if now ~= 0 and math.abs(move * k) < 0.5 then return now end
	return Tenth(now + move)
end
-- Icon in bar: the spell icon as tall as the cast bar, and the cast bar moved down onto the
-- icon's row (it sits on the icon's top: Blizzard_NamePlateCastingBar.lua), so the icon is
-- inside its left end and the spell name, hung on the icon's right, inside it too. (The game
-- does the same with its Block, Cast Focus and Classic styles: spellNameInsideCastBar.)
function MEASURE.iconInScale()
	-- (The game's heights first, as castDown below: the icon as tall as the bar.)
	local castH, iconH0 = GameHeights()
	if castH and iconH0 then return math.max(0.25, math.min(2, math.floor(castH / iconH0 * 100 + 0.5) / 100)) end
	local bar = CastBar()
	local barH, iconH = Height(bar), Height(bar and bar.Icon)
	if not (barH and iconH) then return nil end
	local now = LayoutAt("castIcon", "scale").get() or 1
	return math.max(0.25, math.min(2, math.floor(now * barH / iconH * 100 + 0.5) / 100))
end
function MEASURE.castDown()
	local castH = GameHeights()
	if castH then return -Tenth(castH) end
	local copy, bar = Copy(), CastBar()
	local barH = Height(bar)
	if not (copy and barH) then return nil end
	return -math.floor(barH / copy:GetEffectiveScale() + 0.5)
end
-- How far the health bar comes down with the spell icon in the bar: the icon's row, as tall as
-- the game's icon (its Layout scale taken out). The cast bar drops that far, its bottom from the
-- icon's top to the row's bottom; the health bar sits on the cast area's top. (Run q769c: down
-- by the bar's height, 7, the gap was 8.20 to the game's 2.73; at each cast bar height it
-- wanted about 13 more or less the same.)
function MEASURE.healthDown()
	local _, iconH0 = GameHeights()
	if iconH0 then return -Tenth(iconH0) end
	local copy, bar = Copy(), CastBar()
	local iconH = Height(bar and bar.Icon)
	if not (copy and iconH) then return nil end
	local scale = tonumber(LayoutAt("castIcon", "scale").get()) or 1
	if scale <= 0 then return nil end
	return -math.floor(iconH / scale / copy:GetEffectiveScale() + 0.5)
end
-- The bar frame's width (what Width sizes) and how much narrower the bar you see is, where the client
-- lets Width change (ns.plateSizes): the Nameplate tabs' width guide measures the same
-- (PlateRowLook.lua's ns.PlateSeenWidth). nil: not drawn yet.
local function BarWidth()
	if not ((ns.plateSizes or {}).width and ns.PlateSeenWidth) then return nil end
	local _, inset, frame = ns.PlateSeenWidth(Copy())
	return frame, inset
end
-- A list's lines hanging a Layout part on another, a side of it, 2 apart.
local function Hang(key, to, side)
	return { { LayoutAt(key, "to"), to }, { LayoutAt(key, "side"), side }, { LayoutAt(key, "gap"), 2 } }
end
-- (The bar's height and how much shorter the bar you see is than its frame, as BarWidth.)
local function BarHeight()
	if not ((ns.plateSizes or {}).height and ns.PlateSeenHeight) then return nil end
	local _, inset, frame = ns.PlateSeenHeight(Copy())
	return frame, inset
end
-- Cast bar height's shares: Cast Bars' Height (times the game's cast bar) that makes the cast
-- bar that share of the health bar's height, both read off the preview's copy. Clamped to
-- Cast Bars' own slider (50% to 300%), to the hundredth.
local function CastShare(share)
	return function()
		-- (From the game's own heights for your nameplate style (NamePlateSetupOptions, Blizzard_NamePlates.lua),
		-- not measured off the preview: there the cast bar doesn't follow its Height in proportion, and in
		-- Thin it stopped near 4.2, so 1/3, 1/2, 3/4 came out out of order, run q2a6c.)
		local so = _G.NamePlateSetupOptions
		local health, cast = so and tonumber(so.healthBarHeight), so and tonumber(so.castBarHeight)
		if not (health and cast and cast > 0) then return nil end
		-- (From 25%, not Cast Bars' slider's 50%: in Thin, 1/3 and 1/2 both came to 0.5, run qdd5e.)
		return math.max(0.25, math.min(3, math.floor(share * health / cast * 100 + 0.5) / 100))
	end
end
-- The switches. on / off: { target, value } each; a value may be a function (worked out
-- as it's set: what's measured, or read). measured: On is any value of its own (it may
-- differ by plate style), not one exact value. off left out: each target's default.
-- layout: writes All plates' layout (Layout's switch turned on with it; Forever only).
-- A list (choices, the user 2026-12-01: "marker on *dropdown* left top right bottom"):
-- { value, its name, its lines }, first the game's (no lines: every target its default);
-- a measured line in a list is matched to what it measures now (within 2), to tell its
-- sides apart. when = fn(): a line only where it applies.
local SWITCHES = {
	-- (Labels short: the editor's label column cut the long ones, run qae0d's shot. The tip
	-- says it whole.)
	{ id = "nameIn", part = "name", layout = true, label = L["Name in bar"],
		tip = L["Moves the name down into the health bar."],
		-- (The game's own way into the bar, Layout's name inbar: its left and right on the bar's, centered
		-- top to bottom by the game on every plate. Was a move down measured on the preview: low on a
		-- real plate, drawn at another size, the user 2026-12-01. That move cleared.)
		on = { { LayoutAt("name", "inbar"), true },
			{ LayoutAt("name", "y"), nil },
			{ LayoutAt("debuffs", "to"), MEASURE.debuffsOn, measured = true },
			{ LayoutAt("debuffs", "side"), "aboveleft" },
			{ LayoutAt("debuffs", "gap"), MEASURE.debuffsGap, measured = true },
			-- (No move of their own: the old Name in bar's debuffs y -20 stayed under the hang and put
			-- them 20 down, run q3552.)
			{ LayoutAt("debuffs", "y"), nil } } },
	-- (The user 2026-12-01: "a left center right justified dropdown option for name". Layout's
	-- name part's align; Center is the game's on Forever (its plates' setup options).)
	-- (Each written: the game's own differs by its nameplate style, Modern and Block left, the others
	-- center (Blizzard_NamePlateUnitFrame.lua). None written: it reads as the preview's name is.)
	-- ("game": none written, the default (Reset, Off); not in the list, which shows what the
	-- preview's name is then: shows.)
	{ id = "nameAlign", part = "name", layout = true, label = L["Name alignment"], default = "game",
		shows = function(state)
			if state ~= "game" then return state end
			local copy = Copy()
			local ok, justify = pcall(function() return copy.name:GetJustifyH() end)
			local GAME = { LEFT = "left", CENTER = "center", RIGHT = "right" }
			return ok and GAME[justify] or state
		end,
		tip = L["Lines the name up with the left end, middle or right end of the health bar."],
		choices = {
			{ "game", L["Game's"], {}, hidden = true },
			{ "left", L["Left"], { { LayoutAt("name", "align"), "left" } } },
			{ "center", L["Center"], { { LayoutAt("name", "align"), "center" } } },
			{ "right", L["Right"], { { LayoutAt("name", "align"), "right" } } },
		} },
	-- (The user 2026-12-02: "more options for names like max size of nameplate width. so if you want to set it to
	-- like 80% of the width you can and it will ellipse if its too long". Layout's name part's width: the name's
	-- box that share of the bar you see, at its alignment's end; the game cuts a longer name with "...".)
	{ id = "nameWidth", part = "name", layout = true, label = L["Name width"], default = "full",
		tip = L["How much of the health bar the name may take; a longer name is cut short."],
		choices = {
			{ "full", "100%", {} },
			{ "p90", "90%", { { LayoutAt("name", "width"), 0.9 } } },
			{ "p80", "80%", { { LayoutAt("name", "width"), 0.8 } } },
			{ "p70", "70%", { { LayoutAt("name", "width"), 0.7 } } },
			{ "p60", "60%", { { LayoutAt("name", "width"), 0.6 } } },
		} },
	-- (The user 2026-12-02: "a setting for name size? it can feel kind of big in the bar". The Default tab's
	-- name Size (the Default row's Look, othersMarkLookTextSize): one setting, both places.)
	{ id = "nameSize", part = "name", label = L["Name size"], default = "s100",
		tip = L["How big the name is on every plate, next to its usual size."],
		choices = {
			{ "s100", "100%", {} },
			{ "s90", "90%", { { "othersMarkLookTextSize", 0.9 } } },
			{ "s80", "80%", { { "othersMarkLookTextSize", 0.8 } } },
			{ "s70", "70%", { { "othersMarkLookTextSize", 0.7 } } },
		} },
	-- (Was No name; the user 2026-12-02: "opacity would be good too. could combine that with no name". Hidden is
	-- No name's override; the rest the name's opacity on every plate, PlateParts.lua's ns.PlateNameAlpha.)
	{ id = "nameOpacity", part = "name", label = L["Name opacity"], default = "shown",
		tip = L["How see-through the name is on every plate, or hidden."],
		choices = {
			{ "shown", L["Shown"], {} },
			{ "a75", "75%", { { "plateNameAlpha", 0.75 } } },
			{ "a50", "50%", { { "plateNameAlpha", 0.5 } } },
			{ "a25", "25%", { { "plateNameAlpha", 0.25 } } },
			{ "hidden", L["Hidden"], { { "styleOver_platePartName", "hide" } } },
		} },
	-- (The user 2026-12-01: "a cast bar quick setting to match plate height ... 1/3 1/2 7/8 3/4".
	-- Measured: the shares are of the health bar's height, so Cast Bars' Height is worked out.
	-- Read back within 0.1: the bar sits on the icon Cast Bars sizes with it, so it doesn't grow
	-- in proportion and measures a little off again (run q7279: 1.69 then 1.63); 0.2 apart.)
	-- (follow: with the spell icon in the bar, its size and the cast bar's move down were measured
	-- on the bar as it was; scaled with the new height in the same writes, one Undo step. The
	-- health bar's move is the icon row's, the same at every height (run q769c). The bar's height goes with Height, run qa493: 0.75 and 1.13 gave
	-- 5.47 and 8.20 from 7.29.)
	{ id = "castHeight", part = "cast", label = L["Cast bar height"], default = "game",
		-- (And the spell name and icon with it, the user 2026-12-01: "the icon and text should probably
		-- scale with it ... make sure it doesnt get too big and go beyond the bar": the name (Cast Bars'
		-- Size) by the same share, never taller than the bar; the icon on its own row under the bar (Cast
		-- Bars' icon Size) by the same share, in the bar as tall as the bar (below). Cast Bars' own
		-- sliders' range, 50% to 300%.)
		follow = function(writes)
			local new
			for _, w in ipairs(writes) do if w[1] == "plateCastHeight" then new = w[2] end end
			new = tonumber(new or Default("plateCastHeight")) or 1
			local now = tonumber((DB() or {}).plateCastHeight) or 1
			if now <= 0 or math.abs(new - now) < 0.001 then return end
			local function Size(v) return math.max(0.25, math.min(3, v)) end
			-- (The bar's and the letters' heights now: the game's own numbers (GameHeights, GameLettersHeight,
			-- both the plate's units), else read off the preview.)
			local barH, textH = GameHeights(), GameLettersHeight()
			if not (barH and textH) then
				local bar = CastBar()
				-- (The letters' own height, not the text's box: the game stretches that over the whole bar, run
				-- q3fd5 read it the bar's every time.)
				barH = Height(bar)
				local okT, measuredH = pcall(function() return bar.Text:GetStringHeight() * bar.Text:GetEffectiveScale() end)
				textH = okT and type(measuredH) == "number" and measuredH > 0 and measuredH or nil
			end
			local textNow = tonumber((DB() or {}).plateCastTextSize) or 1
			local text = new
			if math.abs(new - 1) < 0.001 then
				-- (The game's height: the game's sizes, not worked out.)
				text = 1
			elseif barH and textH and textNow > 0 then
				-- (The bar's height then over the name's at the game's size: no taller than the bar.)
				text = math.min(text, (barH * new / now) / (textH / textNow))
			end
			local textNew = text == 1 and 1 or Size(math.floor(text * 20) / 20)
			writes[#writes + 1] = { "plateCastTextSize", textNew }
			if ns.PlateQuickState("spellIcon") ~= "inbar" then
				writes[#writes + 1] = { "plateCastIconSize", Size(math.floor(new * 20 + 0.5) / 20) }
				return
			end
			local scale, down = LayoutAt("castIcon", "scale"), LayoutAt("cast", "y")
			-- (From the game's heights for the new height, not the last ones times new over now: rounded each
			-- time, that built on every pick before it, the gap under the health bar 1.08 to 3.25 over
			-- game, 1/3, 1/2, 3/4, 7/8, run qf932. The icon as tall as the bar, the bar down its own height.)
			local castH, iconH = GameHeights()
			if castH and iconH then
				castH = castH / now * new
				writes[#writes + 1] = { scale, math.max(0.25, math.min(2, math.floor(castH / iconH * 100 + 0.5) / 100)) }
				writes[#writes + 1] = { down, -Tenth(castH) }
				-- (The spell name, in the bar with the icon, kept on the bar's bottom: SpellDrop for the new
				-- bar and the name's new size.)
				local lettersH = LettersHeight()
				if lettersH and textNow > 0 and ns.PlateQuickState("spellName") ~= "hidden" then
					local drop = SpellDrop(castH, lettersH * textNew / textNow)
					writes[#writes + 1] = { LayoutAt("castText", "y"), drop ~= 0 and drop or nil }
				end
				return
			end
			local s, y = tonumber(scale.get()), tonumber(down.get())
			if s then writes[#writes + 1] = { scale, math.max(0.25, math.min(2, math.floor(s * new / now * 100 + 0.5) / 100)) } end
			if y then writes[#writes + 1] = { down, math.floor(y * new / now + 0.5) } end
		end,
		tip = L["How tall the cast bar is, as a share of the health bar's height."],
		choices = {
			{ "game", L["Game's"], {} },
			{ "third", "1/3", { { "plateCastHeight", CastShare(1 / 3), measured = true, near = 0.1 } } },
			{ "half", "1/2", { { "plateCastHeight", CastShare(1 / 2), measured = true, near = 0.1 } } },
			{ "threeQuarters", "3/4", { { "plateCastHeight", CastShare(3 / 4), measured = true, near = 0.1 } } },
			{ "sevenEighths", "7/8", { { "plateCastHeight", CastShare(7 / 8), measured = true, near = 0.1 } } },
		} },
	-- Spell icon and Spell name (the user 2026-12-01: "spell icon/spell name become dropdowns ...
	-- default, in bar, hidden"; were Icon in bar, Spell in bar, No spell icon and No spell name).
	-- The game's cast area is two rows: the cast bar, and under its left end the icon, the bar
	-- sitting on the icon's top and the spell name hung on the icon's right (Blizzard_NamePlate-
	-- CastingBar.lua, Blizzard_NamePlateUnitFrame.lua's castBarHeight + castIconHeight). In bar:
	-- the icon as tall as the bar and the bar moved down onto its row; the health bar (and all
	-- that hangs on it) down as far, or the bar's old row stayed an empty gap (the user's shot).
	-- The spell name, hung on the icon, is in the bar then too: its own move up taken back.
	-- (On both clients; In bar, Layout's, on Forever only: retail keeps Hidden, No spell icon's.)
	{ id = "spellIcon", part = "cast", label = L["Spell icon"], default = "default",
		tip = L["Where the spell's icon is: the game's spot, inside the cast bar's left end, or hidden."],
		-- (In bar: the spell name, hung on the icon's middle, now the bar's, down by SpellDrop for the
		-- bar's new height; nil, the game's middle, with nothing to read. Out of the bar again: that
		-- move taken back, the name the game's.)
		follow = function(writes, value)
			if value == "inbar" and ns.PlateQuickState("spellName") ~= "hidden" then
				local castH, lettersH = GameHeights(), LettersHeight()
				local drop = castH and lettersH and SpellDrop(castH, lettersH)
				writes[#writes + 1] = { LayoutAt("castText", "y"), drop ~= 0 and drop or nil }
			elseif ns.PlateQuickState("spellIcon") == "inbar" then
				writes[#writes + 1] = { LayoutAt("castText", "y"), nil }
			end
		end,
		choices = {
			{ "default", L["Default"], {} },
			{ "inbar", L["In bar"], { { LayoutAt("castIcon", "scale"), MEASURE.iconInScale, measured = true },
				{ LayoutAt("cast", "y"), MEASURE.castDown, measured = true },
				{ LayoutAt("health", "y"), MEASURE.healthDown, measured = true } } },
			{ "hidden", L["Hidden"], { { "plateCastIcon", false } } },
		} },
	-- (With the icon in the bar the name is in it already: it reads In bar and Default isn't offered.
	-- In bar measures again from where it is, on the bar's bottom already: the same move.)
	{ id = "spellName", part = "cast", label = L["Spell name"], default = "default",
		tip = L["Where the spell's name is: the game's spot, inside the cast bar, or hidden."],
		readAs = function(state)
			if state == "default" and ns.PlateQuickState("spellIcon") == "inbar" then return "inbar" end
			return state
		end,
		offer = function(value)
			return not (value == "default" and ns.PlateQuickState("spellIcon") == "inbar")
		end,
		choices = {
			{ "default", L["Default"], {} },
			{ "inbar", L["In bar"], { { LayoutAt("castText", "y"), MEASURE.spellY, measured = true } } },
			{ "hidden", L["Hidden"], { { "plateCastText", false } } },
		} },
	-- (Wide cast bar, gone 2026-12-01: the game's cast bar is the health bar's width already, so
	-- its On and Off wrote the same and it could never change, the user "i cant turn it off or on".
	-- No cast bar and No spell name in its place, the user's.)
	{ id = "noCastBar", part = "cast", label = L["No cast bar"],
		tip = L["Hides the cast bar on every plate."],
		on = { { "styleOver_platePartCastBar", "hide" } } },
	{ id = "castTarget", part = "cast", label = L["Cast's target"],
		tip = L["Shows who the spell is cast at."],
		on = { { "plateCastTarget", true } }, off = { { "plateCastTarget", false } } },
	{ id = "castTimer", part = "cast", label = L["Cast timer"],
		tip = L["Shows the seconds left at the cast bar's right end."],
		on = { { "plateCastTimer", true } } },
	-- (Was Gray if locked (the shield and Cast Bars' gray): the user 2026-12-01, "i dont like
	-- this. uninterruptable icon seems better". The shield alone, Layout's name for it.)
	{ id = "castShield", part = "cast", label = L["Can't interrupt"],
		tip = L["Shows a shield on casts you can't interrupt."],
		on = { { "plateCastShield", true } }, off = { { "plateCastShield", false } } },
	-- (Was the Debuffs only switch, its Hidden now: the user 2026-12-02, "we should also add buffs to the quick
	-- parts page ... as well as add a dropdown option to hide". Its sides as Crowd control's; not a Layout list,
	-- so Left and Hidden stay on retail, where Layout isn't.)
	{ id = "buffs", part = "parts", label = L["Buffs"], default = "left",
		tip = L["Which side of the plate its buffs sit on, or hidden."],
		choices = {
			{ "left", L["Left"], {} },
			{ "above", L["Top"], Hang("buffs", "name", "above") },
			{ "right", L["Right"], Hang("buffs", "level", "right") },
			{ "below", L["Bottom"], Hang("buffs", "cast", "below") },
			{ "hidden", L["Hidden"], { { "styleOver_platePartBuffs", "hide" } } },
		} },
	-- (The user 2026-12-02: "an option to hide debuff/cc numbers": one switch for both numbers, the countdown and
	-- the stack count, on by default as the game's. PlateLayout.lua's AuraLook.)
	{ id = "auraNumbers", part = "parts", label = L["Debuff numbers"],
		tip = L["Shows the seconds left and the stack count on debuffs and crowd control."],
		on = { { "plateAuraNumbers", true } }, off = { { "plateAuraNumbers", false } } },
	-- (The user 2026-12-01: "a quick option to put debuffs in the center left or right". Layout's debuffs
	-- part's align: over the bar's left end (the game's), its middle or its right end, at the height
	-- the game or Name in bar gives them (PlateLayout.lua's DebuffAlign).)
	{ id = "debuffSide", part = "parts", layout = true, label = L["Debuffs"], default = "left",
		tip = L["Lines the debuffs up with the left end, middle or right end of the health bar, or hides them."],
		choices = {
			{ "left", L["Left"], {} },
			{ "center", L["Center"], { { LayoutAt("debuffs", "align"), "center" } } },
			{ "right", L["Right"], { { LayoutAt("debuffs", "align"), "right" } } },
			-- (Hidden: the Style hub's override, the user 2026-12-02.)
			{ "hidden", L["Hidden"], { { "styleOver_platePartDebuffs", "hide" } } },
		} },
	-- (Marker and Crowd control: lists of sides, the game's first, the user 2026-12-01 ("Marker on
	-- left is dumb", "crowd should have same dropdown default right"). The marker hangs on a part
	-- (Top over the name, Right past the level box, Bottom under the cast bar); crowd control
	-- too (Left of the health bar). Run qf62a: Layout's loop check had read every hang on the
	-- preview as a loop, so crowd control was moved by measure and drifted; fixed there.)
	{ id = "marker", part = "parts", layout = true, label = L["Marker"],
		tip = L["Which side of the plate the raid marker sits on, or hidden."],
		choices = {
			{ "left", L["Left"], {} },
			{ "above", L["Top"], Hang("marker", "name", "above") },
			{ "right", L["Right"], Hang("marker", "level", "right") },
			{ "below", L["Bottom"], Hang("marker", "cast", "below") },
			{ "hidden", L["Hidden"], { { "styleOver_platePartRaidMarker", "hide" } } },
		} },
	{ id = "crowd", part = "parts", layout = true, label = L["Crowd control"],
		tip = L["Which side of the plate crowd control sits on."],
		choices = {
			{ "right", L["Right"], {} },
			{ "left", L["Left"], Hang("crowd", "health", "left") },
			{ "above", L["Top"], Hang("crowd", "name", "above") },
			{ "below", L["Bottom"], Hang("crowd", "cast", "below") },
			-- (The user 2026-12-02: "a crowd control center make it bigger and push the other debuffs to the side
			-- ... like xxXxx": in the middle of the debuff row at 140%, half the debuffs each side. PlateLayout.lua's
			-- AuraLook. The game shows crowd control on enemy NPCs' plates only.)
			{ "center", L["Center"], { { LayoutAt("crowd", "center"), true } } },
		} },
	-- (On Parts, after Crowd control, its neighbor by default: the user 2026-12-01, "does level box make
	-- sense is Name? feels like a part". Was No level box, on Name; then "call the setting Level Box and
	-- invert the logic so its on by default like the games": On is the override's own default, Off hides.)
	{ id = "levelBox", part = "parts", forever = true, label = L["Level box"],
		tip = L["Shows the level box on every plate."],
		on = { { "styleOver_platePartLevel", function() return Default("styleOver_platePartLevel") end } },
		off = { { "styleOver_platePartLevel", "hide" } } },
	-- (The user 2026-12-04: "i want class icon in quick settings ... i also need to be able to see it in
	-- previewer". Cinematic's own class icon on other players' plates (PlateParts.lua), two rows: who has it
	-- (the Icons page's Always ticks, its switch on with it: off, none show) and where (Layout's Class icon
	-- part, hung as Marker's). Enemies is the Icons page's default. Picking either turns the preview to a
	-- player with that icon (preview, below): an NPC has none. Not in the themes: not a part of the game's.)
	-- (Parked, the user 2026-12-04 after seeing it: "actually i dont like this. hide the class icon option for
	-- now". Both rows hidden (parked: Shown and ThemeShown), kept built and tested offline; the Icons tab and
	-- Layout's Class icon part as before.)
	{ id = "classIcon", part = "parts", label = L["Class icon"], default = "enemies", parked = true,
		tip = L["Which players' plates show Cinematic's class icon. More on the Icons tab."],
		preview = "who",
		-- (Each choice writes both ticks itself: a setting left out is put to its default, the profile's base, and
		-- the user's base has enemy icons off, run q5441: Both read Friends, Hidden Enemies.)
		choices = {
			{ "enemies", L["Enemies"], { { "handlePlateIcons", true }, { "plateIconAlwaysClassEnemy", true },
				{ "plateIconAlwaysClassFriendly", false } } },
			{ "friends", L["Friends"], { { "handlePlateIcons", true }, { "plateIconAlwaysClassEnemy", false },
				{ "plateIconAlwaysClassFriendly", true } } },
			{ "both", L["Both"], { { "handlePlateIcons", true }, { "plateIconAlwaysClassEnemy", true },
				{ "plateIconAlwaysClassFriendly", true } } },
			{ "hidden", L["Hidden"], { { "handlePlateIcons", true }, { "plateIconAlwaysClassEnemy", false },
				{ "plateIconAlwaysClassFriendly", false } } },
		} },
	{ id = "classIconSide", part = "parts", layout = true, label = L["Class icon side"], parked = true,
		tip = L["Which side of the plate the class icon sits on."],
		preview = "side",
		choices = {
			{ "left", L["Left"], {} },
			{ "above", L["Top"], Hang("classIcon", "name", "above") },
			{ "right", L["Right"], Hang("classIcon", "level", "right") },
			{ "below", L["Bottom"], Hang("classIcon", "cast", "below") },
		} },
	-- (Was Compact plates: the user 2026-12-01, "compact seems odd, maybe a dropdown with some
	-- different sizes?", the whole plate. Then one Size list, both ways; since 2026-12-02 ("size could use
	-- width and height?") Width and Height, Default's own two, each with the bar's pixels.)
	{ id = "width", part = "size", label = L["Width"], default = "p100", measure = "width",
		tip = L["How wide the plates' bars are."],
		client = function() return (ns.plateSizes or {}).width and true or false end,
		choices = {
			{ "p80", "80%", { { "plateStyleWidth", 0.8 } }, times = 0.8 },
			{ "p100", "100%", {}, times = 1 },
			{ "p120", "120%", { { "plateStyleWidth", 1.2 } }, times = 1.2 },
			{ "p140", "140%", { { "plateStyleWidth", 1.4 } }, times = 1.4 },
		} },
	{ id = "height", part = "size", label = L["Height"], default = "p100", measure = "height",
		tip = L["How tall the plates' bars are."],
		client = function() return (ns.plateSizes or {}).height and true or false end,
		choices = {
			{ "p75", "75%", { { "plateStyleHeight", 0.75 } }, times = 0.75 },
			{ "p100", "100%", {}, times = 1 },
			{ "p125", "125%", { { "plateStyleHeight", 1.25 } }, times = 1.25 },
			{ "p150", "150%", { { "plateStyleHeight", 1.5 } }, times = 1.5 },
		} },
}
ns.PLATE_QUICK_SWITCHES = SWITCHES -- (the tests and the offline check read them)

-- A line applies here (when), and a list of lines with only those.
local function Applies(line) return not line.when or line.when() and true or false end
local function Lines(list)
	local out = {}
	for _, line in ipairs(list or {}) do if Applies(line) then out[#out + 1] = line end end
	return out
end
local function OnList(sw)
	local list = Lines(sw.on)
	if ns.isRetail then for _, each in ipairs(Lines(sw.retailOn)) do list[#list + 1] = each end end
	return list
end
-- A list's default (the game's) and every target any of its choices writes.
local function DefaultOf(sw) return sw.default or sw.choices[1][1] end
local function Targets(sw)
	local out, seen = {}, {}
	for _, choice in ipairs(sw.choices) do
		for _, line in ipairs(Lines(choice[3])) do
			if not seen[line[1]] then
				seen[line[1]] = true
				out[#out + 1] = line[1]
			end
		end
	end
	return out
end
local function ChoiceLine(choice, target)
	for _, line in ipairs(Lines(choice[3])) do if line[1] == target then return line end end
end
-- Off's value for an on line: the switch's own off, else the target's default.
local function OffValue(sw, line)
	for _, each in ipairs(sw.off or {}) do
		if each[1] == line[1] then return each[2] end
	end
	return Default(line[1])
end
local function Value(value) if type(value) == "function" then return value() end return value end
-- (A measured line: any value of its own is On (measured again it moves as the other
-- switches change the plate: run qa055, Compact plates made Name inside the bar read Custom,
-- and its Off click turned it on again). At its default, On only if measuring says the
-- default is right: Cast Bars' Width already the health bar's.)
local function Matches(target, value, measured)
	local now = Get(target)
	if measured then
		if now ~= nil and not Same(now, Default(target)) then return true end
		local wanted = Value(value)
		return wanted ~= nil and Same(Default(target), wanted)
	end
	return Same(now, Value(value))
end

-- (A list's measured line: what it measures now, within 2 (its sides told apart); with no
-- plate to read, any value of its own.)
local function NearMeasure(target, value, near)
	local now = Get(target)
	local wanted = Value(value)
	if wanted ~= nil then
		local a = now == nil and Default(target) or now
		return type(a) == "number" and math.abs(a - wanted) <= (near or 2)
	end
	return now ~= nil and not Same(now, Default(target))
end
-- A list's value now, or "custom".
local ChoiceStateRaw
local function ChoiceState(sw)
	local state = ChoiceStateRaw(sw)
	-- (readAs: a list whose value another settles, Spell name's with the icon in the bar.)
	if sw.readAs then state = sw.readAs(state) end
	return state
end
ChoiceStateRaw = function(sw)
	local targets = Targets(sw)
	for _, choice in ipairs(sw.choices) do
		local all = true
		for _, target in ipairs(targets) do
			local line = ChoiceLine(choice, target)
			local ok
			if not line then ok = Same(Get(target), Default(target))
			elseif line.measured then ok = NearMeasure(target, line[2], line.near)
			else ok = Same(Get(target), Value(line[2])) end
			if not ok then all = false break end
		end
		if all then return choice[1] end
	end
	return "custom"
end
-- A switch's state now: "on", "off" or "custom"; a list's, its value or "custom".
local function StateOf(sw)
	if sw.choices then return ChoiceState(sw) end
	local on, off = true, true
	for _, line in ipairs(OnList(sw)) do
		if not Matches(line[1], line[2], line.measured) then on = false end
		if not Same(Get(line[1]), Value(OffValue(sw, line))) then off = false end
	end
	if on then return "on" end
	if off then return "off" end
	return "custom"
end
ns.PlateQuickState = function(id)
	for _, sw in ipairs(SWITCHES) do if sw.id == id then return StateOf(sw) end end
end

-- What a list writes for a value: its lines, every other target back to its default.
local function ChoiceWrites(sw, value)
	local asked = value
	if sw.alias then value = sw.alias(value) end
	local picked
	for _, choice in ipairs(sw.choices) do if choice[1] == value then picked = choice end end
	if not picked then return {} end
	local writes = {}
	for _, target in ipairs(Targets(sw)) do
		local line = ChoiceLine(picked, target)
		if line then
			local v = Value(line[2])
			if v ~= nil or not line.measured then writes[#writes + 1] = { target, v } end
		else
			writes[#writes + 1] = { target, Default(target) }
		end
	end
	-- (Layout's switch on with a choice that moves a Layout part: it does nothing while it's off.)
	local moves = false
	for _, line in ipairs(Lines(picked[3])) do if type(line[1]) == "table" and line[1].layout then moves = true end end
	if moves then writes[#writes + 1] = { "plateLayout", true } end
	if sw.follow then sw.follow(writes, asked) end
	return writes
end
-- What a switch writes, turned on or off ({ target, value } each, for Studio.Apply); a
-- list's, for its value. (Measured with no plate to read: that line left as it is.)
local function WritesOf(sw, on)
	if sw.choices then return ChoiceWrites(sw, on) end
	local writes = {}
	for _, line in ipairs(OnList(sw)) do
		local value
		if on then value = Value(line[2]) else value = Value(OffValue(sw, line)) end
		if value ~= nil or not (on and line.measured) then writes[#writes + 1] = { line[1], value } end
	end
	-- (Layout's switch on with a layout switch: its parts do nothing while it's off. Off leaves it.)
	if on and sw.layout then writes[#writes + 1] = { "plateLayout", true } end
	return writes
end
ns.PlateQuickWrites = function(id, on)
	for _, sw in ipairs(SWITCHES) do if sw.id == id then return WritesOf(sw, on) end end
end

-- A switch as the editor's field: true while on; its default the state it starts in
-- (follows: unmoved while it's in that state, so Custom reads as yours). writes(value):
-- nil is Reset's, back to how it starts.
local starts = {}
local fields = {}
-- (A list with preview: picking it puts a unit that shows it on the preview, as Layout's ShowPart: the class
-- icon is on other players' plates only, enemies' or friends' as Class icon says. The preview's own unit
-- (PickSample, not every tab's), the Preview list's Enemy player (4) and Friendly player (5). Once per pick.)
local ENEMY_PLAYER, FRIENDLY_PLAYER = 4, 5
local function ShowOnPreview(what, value)
	local page = ns.plateQuickPage
	local holder = page and page.holder
	local plate = holder and holder.gamePlate
	if not (plate and holder.PickSample) then return end
	local kind = plate.unitClass and plate.kind
	local want
	if what == "who" then
		if value == "friends" then
			if kind ~= "friendly player" then want = FRIENDLY_PLAYER end
		elseif value == "enemies" then
			if kind ~= "enemy player" then want = ENEMY_PLAYER end
		elseif value == "both" and not kind then
			want = ENEMY_PLAYER
		end
	elseif not kind then
		-- (Side: the player whose icon shows, enemies' unless only friends have it.)
		want = ns.PlateQuickState("classIcon") == "friends" and FRIENDLY_PLAYER or ENEMY_PLAYER
	end
	if want and holder.sample ~= want then holder.PickSample(want) end
end
-- (A list's: its value (Custom shows the game's, with the row's tag); its default the game's.
-- noHover: pointing at a choice previews nothing, it'd write the layout, as Layout's lists.)
local function ChoiceField(sw)
	local field = { default = DefaultOf(sw), noHover = true }
	function field.get()
		local state = ChoiceState(sw)
		state = state == "custom" and DefaultOf(sw) or state
		if sw.shows then state = sw.shows(state) end
		return state
	end
	function field.follows() return ChoiceState(sw) == DefaultOf(sw) end
	function field.writes(value)
		local writes = ChoiceWrites(sw, value == nil and DefaultOf(sw) or value)
		if sw.preview then ShowOnPreview(sw.preview, value == nil and DefaultOf(sw) or value) end
		return writes
	end
	function field.set(value)
		for _, w in ipairs(field.writes(value)) do ns.StyleKeyPut(w[1], w[2]) end
	end
	return field
end
local function FieldOf(sw)
	if fields[sw.id] then return fields[sw.id] end
	if sw.choices then
		fields[sw.id] = ChoiceField(sw)
		return fields[sw.id]
	end
	local field = {}
	-- (How it starts: on where every on value is the default (Show the cast's target).)
	local function Starts()
		if starts[sw.id] == nil then
			local on = true
			for _, line in ipairs(OnList(sw)) do
				if line.measured or not Same(Value(line[2]), Default(line[1])) then on = false end
			end
			starts[sw.id] = on
		end
		return starts[sw.id]
	end
	field.default = false
	function field.get()
		return StateOf(sw) == "on"
	end
	function field.follows()
		return StateOf(sw) == (Starts() and "on" or "off")
	end
	function field.writes(value)
		if value == nil then value = Starts() end
		return WritesOf(sw, value and true or false)
	end
	function field.set(value)
		-- (Outside Studio.Apply, as a profile might: each write made.)
		for _, w in ipairs(field.writes(value)) do ns.StyleKeyPut(w[1], w[2]) end
	end
	fields[sw.id] = field
	return field
end

local function Shown(sw)
	return function()
		if sw.parked then return false end -- (hidden for now: Class icon's rows)
		if (sw.layout or sw.forever) and ns.isRetail then return false end
		-- (client: where this client lets it change, Width and Height: ns.plateSizes.)
		if sw.client and not sw.client() then return false end
		return true
	end
end
-- (Whether a switch shows on this client, as its row does: look D's stage chips, StylePages.lua.)
ns.PlateQuickShown = function(id)
	for _, sw in ipairs(SWITCHES) do if sw.id == id then return Shown(sw)() end end
	return false
end
-- (Where the game's own nameplate options already hide that part, the row says so (the user 2026-12-02:
-- "take a look at the nameplate options blizzard has and maybe making sure ours dont overlap"; a tab of ours
-- setting the game's options declined: the rule against mirroring them). Each: the game's setting, its flag
-- (Blizzard_NamePlateConstants.lua, Enum.NamePlate*): unticked, the part's off whatever ours says.)
local GAME_OFF = {
	spellName = { "nameplateCastBarDisplay", "NamePlateCastBarDisplay", "SpellName" },
	spellIcon = { "nameplateCastBarDisplay", "NamePlateCastBarDisplay", "SpellIcon" },
	castTarget = { "nameplateCastBarDisplay", "NamePlateCastBarDisplay", "SpellTarget" },
	buffs = { "nameplateEnemyNpcAuraDisplay", "NamePlateEnemyNpcAuraDisplay", "Buffs" },
	crowd = { "nameplateEnemyNpcAuraDisplay", "NamePlateEnemyNpcAuraDisplay", "CrowdControl" },
}
local function GameOff(id)
	local flag = GAME_OFF[id]
	if not flag then return false end
	local ok, on = pcall(function()
		return _G.CVarCallbackRegistry:GetCVarBitfieldIndex(flag[1], Enum[flag[2]][flag[3]])
	end)
	return ok and on == false
end
ns.PlateQuickGameOff = GameOff -- (the tests read it)
local function Tag(sw)
	return function()
		if GameOff(sw.id) then return L["Game: off"] end
		if StateOf(sw) == "custom" then return L["Custom"] end
	end
end
-- Themes (the user 2026-12-03: "a tab in quick for themes ... the game's and then mine, if they edit one it
-- would say edited", as Vitals themes): a theme is a value for each switch, by its choice, not its numbers,
-- so what's measured fits each player's plate style. Left out: the switch's default (how it starts). raw:
-- settings written as they are, first; keep: switches it leaves to raw (none of ours use them yet).
-- db.plateQuickTheme is the one picked; edited while any shown switch differs from it.
ns.DEFAULTS.plateQuickTheme = "game"
local THEMES = {
	{ key = "game", name = L["The game's"], tip = L["Every quick setting as the game has it."], values = {} },
	-- (The user's own Quick settings, 2026-12-03, Forever: read off their saved settings.)
	{ key = "cinematic", name = "Cinematic", tip = L["The look Cinematic's author plays with."],
		-- (Cast bar height 3/4: the user's 1.63 read threeQuarters on their plate, run qff67 (health 16.25, cast 7.5).)
		values = { castHeight = "threeQuarters", nameIn = true, nameWidth = "p80", nameSize = "s80", spellIcon = "inbar", spellName = "inbar",
			castTarget = true, castTimer = false, castShield = true, auraNumbers = false, debuffSide = "center",
			crowd = "center", levelBox = false } },
}
ns.PLATE_QUICK_THEMES = THEMES -- (the tests read them)
-- (In this order, not the tabs': Size and the name's size first, the name measured after them; the spell
-- icon before Cast bar height, whose follow then scales the icon in the bar.)
local THEME_ORDER = { "width", "height", "nameSize", "nameOpacity", "nameAlign", "nameWidth", "nameIn", "noCastBar",
	"spellIcon", "spellName", "castHeight", "castTarget", "castTimer", "castShield", "buffs", "auraNumbers", "debuffSide",
	"marker", "crowd", "levelBox" }
local byId = {}
for _, sw in ipairs(SWITCHES) do byId[sw.id] = sw end
local function ThemeByKey(key)
	for _, theme in ipairs(THEMES) do if theme.key == key then return theme end end
end
-- A switch as a theme has it: true/false, a list's value; nil: its default.
local function Wanted(theme, sw)
	local v = theme.values[sw.id]
	if sw.choices then
		if v == nil then return DefaultOf(sw) end
		return v
	end
	if v == nil then
		-- (Its default: on where every on value is the default, as the field's Starts.)
		v = true
		for _, line in ipairs(OnList(sw)) do
			if line.measured or not Same(Value(line[2]), Default(line[1])) then v = false end
		end
	end
	return v and true or false
end
-- A switch this client has and that a theme sets: Layout's not on retail, nor a choice that moves a Layout part.
local function ThemeShown(sw, want)
	if sw.parked then return false end
	if (sw.layout or sw.forever) and ns.isRetail then return false end
	if sw.client and not sw.client() then return false end
	if sw.choices and ns.isRetail then
		for _, choice in ipairs(sw.choices) do
			if choice[1] == want then
				for _, line in ipairs(choice[3]) do if type(line[1]) == "table" and line[1].layout then return false end end
			end
		end
	end
	return true
end
local function SwitchMatches(sw, want)
	if sw.choices then return ChoiceState(sw) == want end
	return StateOf(sw) == (want and "on" or "off")
end
-- Whether the settings are as a theme has them (every shown switch, its raw settings); not: the first that
-- differs (a switch's id or a raw setting's key), for the tests.
local function ThemeMatches(theme)
	for _, line in ipairs(theme.raw or {}) do
		local now = Get(line[1])
		if now == nil then now = Default(line[1]) end
		if not Same(now, line[2]) then return false, line[1] end
	end
	for _, id in ipairs(THEME_ORDER) do
		local sw = byId[id]
		local want = Wanted(theme, sw)
		if not (theme.keep and theme.keep[id]) and ThemeShown(sw, want) and not SwitchMatches(sw, want) then
			return false, id
		end
	end
	return true
end
-- The theme shown: the one picked while it matches; else the first that matches (a Reset page back to the
-- game's reads The game's); else the one picked, edited.
local function ThemeNow()
	local db = DB()
	local picked = ThemeByKey(db and db.plateQuickTheme) or THEMES[1]
	if ThemeMatches(picked) then return picked, false end
	for _, theme in ipairs(THEMES) do
		if theme ~= picked and ThemeMatches(theme) then return theme, false end
	end
	return picked, true
end
-- The theme shown, whether it's edited, and (edited) the first setting that differs from it.
ns.PlateQuickThemeNow = function()
	local theme, edited = ThemeNow()
	local off
	if edited then off = select(2, ThemeMatches(theme)) end
	return theme.key, edited, off
end
-- What picking a theme writes, for Studio.Apply (one Undo step). Each switch's writes made at once, so
-- the next one measures the plate as this one left it (the preview drawn again between), then every
-- setting put back as it was: Apply writes them all again and keeps what they were for Undo.
-- (A switch already as the theme has it: left, not measured again.)
local function ThemeWrites(key)
	local theme = ThemeByKey(key) or THEMES[1]
	local all, was, order = {}, {}, {}
	local function Write(target, value)
		if was[target] == nil then
			was[target] = { Get(target) }
			order[#order + 1] = target
		end
		ns.StyleKeyPut(target, value)
		all[#all + 1] = { target, value }
	end
	for _, line in ipairs(theme.raw or {}) do Write(line[1], line[2]) end
	local page = ns.plateQuickPage
	for _, id in ipairs(THEME_ORDER) do
		local sw = byId[id]
		local want = Wanted(theme, sw)
		if not (theme.keep and theme.keep[id]) and ThemeShown(sw, want) and not SwitchMatches(sw, want) then
			local writes = sw.choices and ChoiceWrites(sw, want) or WritesOf(sw, want)
			for _, w in ipairs(writes) do Write(w[1], w[2]) end
			if #writes > 0 and page and page.Redraw then page.Redraw() end
		end
	end
	for i = #order, 1, -1 do ns.StyleKeyPut(order[i], was[order[i]][1]) end
	all[#all + 1] = { "plateQuickTheme", theme.key }
	return all
end
ns.PlateQuickThemeWrites = ThemeWrites
-- The Theme list as the editor's field: the theme shown; writes(key) its writes (nil: The game's).
-- noReset on its row: Reset and the Changed count leave it, the switches are what changed.
local themeField = { default = "game", noHover = true }
function themeField.get() return (ThemeNow()).key end
function themeField.writes(value) return ThemeWrites(value or "game") end
function themeField.set(value)
	for _, w in ipairs(ThemeWrites(value or "game")) do ns.StyleKeyPut(w[1], w[2]) end
end
-- A theme picked from outside the Quick tab (the welcome window's Cinematic layout, the user 2026-12-09):
-- its writes, then the plates as the tab's own refresh has them. Once per pick: no Undo step, the tab
-- isn't open.
ns.PlateQuickPickTheme = function(key)
	themeField.set(key)
	local f = Studio.frames.platequick
	if f and f.refresh then f.refresh() end
	ns.Log("state", "plate quick: theme " .. tostring(key) .. " picked from outside the tab")
end

-- The sub-tabs, each with where its switches write (its heading's tooltip, as Default's).
local PARTS = {
	{ id = "themes", label = L["Themes"], tip = L["A whole look in one pick. Change any setting and it says edited."] },
	{ id = "name", label = L["Name"], tip = L["These change the Layout tab's All plates and the Style hub's Overrides."] },
	{ id = "cast", label = L["Cast bar"],
		tip = L["These change the Cast Bars tab, the Layout tab's All plates and the Style hub's Overrides."] },
	{ id = "parts", label = L["Parts"], tip = L["These change the Layout tab's All plates and the Style hub's Overrides."] },
	{ id = "size", label = L["Size"], tip = L["This changes the bars' size, as Default's Width and Height do."] },
}
local parts = {}
local PLATE_OF = {
	name = { "name" },
	cast = { "cast", "castIcon", "castText", "castShield" },
	parts = { "level", "marker", "elite", "debuffs", "buffs", "crowd", "softTarget", "classIcon" },
	size = { "health" },
}
for _, part in ipairs(PARTS) do
	local props = {}
	if part.id == "themes" then
		-- (The theme, edited after its name in the tag's color; Reset theme beside while it's edited, as
		-- Vitals' Reset. Picking the one shown again puts it back too.)
		local EDITED = L["%s (edited)"]
		props[#props + 1] = R.Drop(themeField, L["Theme"], function()
			local list = {}
			for _, theme in ipairs(THEMES) do list[#list + 1] = { theme.key, theme.name, theme.tip } end
			return list
		end, { tip = L["A whole look for the Quick settings: the game's, or Cinematic's."], noReset = true,
			tag = function()
				local theme, edited = ThemeNow()
				if edited then return EDITED:format(theme.name) end
			end })
		props[#props + 1] = R.Button(L["Reset theme"], function()
			local theme = ThemeNow()
			Studio.Apply(Studio.frames.platequick, L["Reset theme"] .. ": " .. theme.name, { { themeField, theme.key } })
		end, { tip = L["Undoes your changes to this theme."], shown = function()
			local _, edited = ThemeNow()
			return edited
		end })
	end
	for _, sw in ipairs(SWITCHES) do
		if sw.part == part.id then
			local opts = { tip = sw.tip, shown = Shown(sw), tag = Tag(sw) }
			if sw.choices then
				-- (Size's: each one's health bar width in pixels after its name, the user 2026-12-01: "its
				-- hard to show this change in the previewer ... just add the pixel width". Worked out as
				-- the list opens, off the game's own bar on the preview's copy.)
				local function options()
					-- (The bar you see at each size, as the preview's width guide reads it: its frame times the
					-- size, less what Classic's frame has round it.)
					local list, width, inset = {}, nil, 0
					if sw.measure == "width" then width, inset = BarWidth()
					elseif sw.measure == "height" then width, inset = BarHeight() end
					for _, choice in ipairs(sw.choices) do
						local text = choice[2]
						if width and choice.times then text = ("%s (%d px)"):format(text, math.floor(width * choice.times - (inset or 0) + 0.5)) end
						-- (offer: a choice left out while it means nothing, Spell name's Default with the icon in the bar.)
						-- (A choice that moves a Layout part: Forever only, as Layout is.)
						local layoutOnly = false
						for _, line in ipairs(choice[3]) do if type(line[1]) == "table" and line[1].layout then layoutOnly = true end end
						if (not sw.offer or sw.offer(choice[1])) and not (layoutOnly and ns.isRetail) and not choice.hidden then
							list[#list + 1] = { choice[1], text }
						end
					end
					return list
				end
				props[#props + 1] = R.Drop(FieldOf(sw), sw.label, options, opts)
			else
				props[#props + 1] = R.Switch(FieldOf(sw), sw.label, opts)
			end
		end
	end
	if part.id == "parts" then
		-- (The game's own Nameplate Information ticks, held while picked: PlateHealthStyle.lua, 2026-12-10.)
		local GAME = L["The game's own setting (Options, Nameplates, Nameplate Information)."]
		props[#props + 1] = R.GameTick("plateGameInfoPercent", R.GameWord("UNIT_NAMEPLATES_INFO_DISPLAY_CURRENT_HEALTH_PERCENT",
			L["Health percent"]), { tip = GAME })
		props[#props + 1] = R.GameTick("plateGameInfoValue", R.GameWord("UNIT_NAMEPLATES_INFO_DISPLAY_CURRENT_HEALTH_VALUE",
			L["Health value"]), { tip = GAME })
		props[#props + 1] = R.GameTick("plateGameInfoRarity", R.GameWord("UNIT_NAMEPLATES_INFO_DISPLAY_RARITY_ICON",
			L["Rarity icon"]), { tip = GAME })
	end
	local group = R.Group("Look", unpack(props))
	group.label, group.tip = part.label, part.tip
	-- (The plate parts each tab owns: a click on one of them on the stage opens its tab, Studio.lua's Hotspots.)
	parts[#parts + 1] = { id = part.id, label = part.label, groups = { group }, plate = PLATE_OF[part.id] }
end

ns.StyleFrame("platequick", {
	label = L["Quick Settings"], band = "Interface", sub = "Nameplates", subRank = 1, page = PAGE,
	switch = "handlePlateStyle",
	pickers = true, -- (as Default's: parts as tabs, notes as tooltips)
	refresh = function()
		if ns.PlateLayoutChanged then ns.PlateLayoutChanged() end
		if ns.RefreshPlateCastStyle then ns.RefreshPlateCastStyle() end
		if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
		if ns.RefreshTargetArrows then ns.RefreshTargetArrows() end
		if ns.RefreshPlateIcons then ns.RefreshPlateIcons() end -- (Class icon's: the Icons page's ticks)
		-- (The aura icons' numbers and crowd control's place on every plate, PlateLayout.lua.)
		if ns.RefreshPlateAuraLooks then ns.RefreshPlateAuraLooks() end
		local page = ns.plateQuickPage
		if page and page.Redraw then page.Redraw() end
	end,
	preview = function(parent, width)
		return ns.MakePlateRowLookPreview(parent, width, "others")
	end,
	parts = parts,
})

-- Nameplate Style's Auras tab (the plan and mock 2026-12-10): the game's own aura settings, which kinds of
-- plate show buffs, debuffs and the big ones, their scale and padding, held while picked
-- (PlateHealthStyle.lua), then ours: where buffs, debuffs and crowd control sit, and debuff numbers (the
-- same settings as Quick's Parts rows, one field each). Its own switch, plateAuras, under Default's.
local AURAS_PAGE = "Nameplate Auras"
do
	local GAME = L["The game's own setting (Options, Nameplates)."]
	local function Tick(key, global, fallback) return R.GameTick(key, R.GameWord(global, fallback), { tip = GAME }) end
	local scales, paddings = {}, {}
	for at = 7, 14 do scales[#scales + 1] = { at / 10, ("%d%%"):format(at * 10) } end
	for _, at in ipairs({ 0, 2, 4, 6, 8, 10, 15, 20, 30, 40, 50 }) do paddings[#paddings + 1] = { at, tostring(at) } end
	local ours = {}
	for _, sw in ipairs(SWITCHES) do
		if sw.id == "buffs" or sw.id == "debuffSide" or sw.id == "crowd" or sw.id == "auraNumbers" then
			local opts = { tip = sw.tip, shown = Shown(sw), tag = Tag(sw) }
			if sw.choices then
				local function options()
					local list = {}
					for _, choice in ipairs(sw.choices) do
						local layoutOnly = false
						for _, line in ipairs(choice[3]) do if type(line[1]) == "table" and line[1].layout then layoutOnly = true end end
						if (not sw.offer or sw.offer(choice[1])) and not (layoutOnly and ns.isRetail) and not choice.hidden then
							list[#list + 1] = { choice[1], choice[2] }
						end
					end
					return list
				end
				ours[#ours + 1] = R.Drop(FieldOf(sw), sw.label, options, opts)
			else
				ours[#ours + 1] = R.Switch(FieldOf(sw), sw.label, opts)
			end
		end
	end
	-- (The plate parts a tab owns, for a click on the stage: Studio.lua's Hotspots.)
	local AURAS_OF = { size = { "debuffs", "buffs", "crowd" }, place = { "debuffs", "buffs", "crowd" } }
	local function Part(id, label, tip, ...)
		local group = R.Group("Look", ...)
		group.label, group.tip = label, tip
		return { id = id, label = label, groups = { group }, plate = AURAS_OF[id] }
	end
	ns.StyleFrame("plateauras", {
		label = L["Auras"], band = "Interface", sub = "Nameplates", subRank = 1, page = AURAS_PAGE,
		switch = "plateAuras",
		pickers = true,
		refresh = function()
			if ns.PlateLayoutChanged then ns.PlateLayoutChanged() end
			if ns.RefreshPlateAuraLooks then ns.RefreshPlateAuraLooks() end
			local page = ns.plateAurasPage
			if page and page.Redraw then page.Redraw() end
		end,
		preview = function(parent, width)
			return ns.MakePlateRowLookPreview(parent, width, "others")
		end,
		parts = {
			-- (One part per kind of plate, so each row's name is short: the Menu Lab found the long
			-- names cut and the game's on/off past the box, 2026-12-11.)
			Part("creatures", L["Creatures"], L["Which auras enemy creatures' plates show: the game's own setting."],
				Tick("plateGameNpcBuffs", "UNIT_NAMEPLATES_ENEMY_NPC_AURA_DISPLAY_BUFFS", L["Buffs"]),
				Tick("plateGameNpcDebuffs", "UNIT_NAMEPLATES_ENEMY_NPC_AURA_DISPLAY_DEBUFFS", L["Debuffs"]),
				Tick("plateGameNpcCrowd", "UNIT_NAMEPLATES_ENEMY_NPC_AURA_DISPLAY_CROWD_CONTROL", L["Crowd control"])),
			Part("enemies", L["Enemy players"], L["Which auras enemy players' plates show: the game's own setting."],
				Tick("plateGameEnemyBuffs", "UNIT_NAMEPLATES_ENEMY_PLAYER_AURA_DISPLAY_BUFFS", L["Buffs"]),
				Tick("plateGameEnemyDebuffs", "UNIT_NAMEPLATES_ENEMY_PLAYER_AURA_DISPLAY_DEBUFFS", L["Debuffs"]),
				Tick("plateGameEnemyBig", "UNIT_NAMEPLATES_ENEMY_PLAYER_AURA_DISPLAY_BIG_DEBUFF", L["Big debuffs"])),
			Part("friends", L["Friends"], L["Which friendly players' plates show auras: the game's own setting."],
				Tick("plateGameFriendBuffs", "UNIT_NAMEPLATES_FRIENDLY_PLAYER_AURA_DISPLAY_BUFFS", L["Buffs"]),
				Tick("plateGameFriendDebuffs", "UNIT_NAMEPLATES_FRIENDLY_PLAYER_AURA_DISPLAY_DEBUFFS", L["Debuffs"]),
				Tick("plateGameFriendBig", "UNIT_NAMEPLATES_FRIENDLY_PLAYER_AURA_DISPLAY_BIG_DEBUFF", L["Big debuffs"])),
			Part("size", L["Size"], L["The auras' size and spacing: the game's own settings."],
				R.GameNumber("plateGameAuraScale", R.GameWord("UNIT_NAMEPLATES_DEBUFF_SCALE", L["Scale"]), scales, { tip = GAME }),
				R.GameNumber("plateGameDebuffPadding", R.GameWord("UNIT_NAMEPLATES_DEBUFF_PADDING", L["Padding"]), paddings,
					{ tip = GAME })),
			Part("place", L["Place"], L["Where the auras sit: Quick's Parts rows, on and off with Quick's switch."], unpack(ours)),
		},
	})
end

-- The Auras tab's page, as Quick's (below): header, switch, preview, the editor beside it.
function ns.CreatePlateAurasPage(kit)
	local canvas, content = kit.CreateScrollPage()
	canvas:Hide()
	local title = kit.Label(content, "GameFontNormalLarge", L["Auras"])
	local tabs = ns.PageTabs(content, ns.ShowInTabs("plates"), ns.ShowInIndex("plates", AURAS_PAGE))
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title,
		L["Which plates show buffs and debuffs, and where they sit. The game's own settings are left as they are until you pick one."])
	local function Changed()
		local f = Studio.frames.plateauras
		if f and f.refresh then f.refresh() end
		if ns.ApplyStyleHolds then ns.ApplyStyleHolds() end
		kit.Refresh()
	end
	local switch = kit.PageSwitch(content, "plateAuras", L["Enable Page"],
		L["Turns this tab's game aura settings on or off. Off, they're yours again. Place is Quick's: Quick's switch turns it on or off."], intro, Changed)
	ns.MockPageHeader(content, AURAS_PAGE, title, intro, switch)
	local function MakeBody()
		local stack = kit.Stack(switch, "check")
		local WIDTH = 268
		local preview = CreateFrame("Frame", nil, content)
		preview:SetSize(WIDTH, 190)
		preview.fixedHeight = ns.PLATE_STAGE_H or 230
		preview.fixedWidth = WIDTH
		stack:Add(preview, "label")
		if preview.SetClipsChildren then preview:SetClipsChildren(true) end
		local Redraw
		preview.Refresh = function() if Redraw then Redraw() end end
		ns.StylePopout(preview, kit.Tooltip, L["Auras"])
		if ns.SoftEdge then ns.SoftEdge(preview) end
		local holder = ns.MakePlateRowLookPreview(preview, WIDTH, "others", { oneList = true })
		holder:ClearAllPoints()
		holder:SetAllPoints(preview)
		holder.zoomSkip, holder.noAutoFit = true, true
		holder.plainStage = true
		if holder.sceneButton then holder.sceneButton:Hide() end
		-- (No Backdrop button on the Nameplate tabs, the user 2026-12-16; as Default's, Layout's, Cast Bars'.)
		if preview.backButton then preview.backButton:Hide() end
		preview.backButton = nil
		local lookC = ns.LookCStage and ns.LookCStage(preview, holder) -- (look C: the wide stage over the settings)
		preview.plateStage = holder -- (the stage's click boxes: Studio.lua's Hotspots)
		Redraw = function()
			if not holder:IsVisible() then return end
			holder.fitToHeight = true
			ns.PlatePreviewFit(holder, preview:GetWidth() or WIDTH, preview:GetHeight() or 230, holder.plateLift or 38)
		end
		holder.onStates = Redraw
		local editor = ns.StyleEditorPage(kit, content, stack, "plateauras", { preview = preview, canvas = canvas,
			side = not lookC, only = true, pickers = true, lookC = lookC or nil, width = lookC and 590 or nil })
		ns.plateAurasPage = { canvas = canvas, content = content, preview = preview, holder = holder, editor = editor,
			Redraw = function() if Redraw then Redraw() end end }
		canvas:SetScript("OnShow", kit.PageShown(function()
			kit.Refresh()
			C_Timer.After(0, function() if Redraw then Redraw() end end)
		end, content))
	end
	ns.LazyPageBody(canvas, AURAS_PAGE, MakeBody)
	kit.RegisterSubpage(canvas, AURAS_PAGE, L["Auras"])
end

function ns.CreatePlateQuickPage(kit)
	local canvas, content = kit.CreateScrollPage()
	canvas:Hide() -- (at once: a build that stops partway never leaves the page up)
	local title = kit.Label(content, "GameFontNormalLarge", L["Quick Settings"])
	local tabs = ns.PageTabs(content, ns.ShowInTabs("plates"), ns.ShowInIndex("plates", PAGE))
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title, L["Common nameplate looks in one click. Each changes settings on the other tabs."])
	local Redraw -- (below)
	local function Changed()
		local f = Studio.frames.platequick
		if f and f.refresh then f.refresh() end
		kit.Refresh()
	end
	-- (Default's switch: the plates' look, and this tab's switches with it.)
	local switch = kit.PageSwitch(content, "handlePlateStyle", L["Enable Page"],
		L["Turns the nameplates' look on or off, Smart, Cast Bars and Layout with it."], intro, Changed)
	ns.MockPageHeader(content, PAGE, title, intro, switch)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, 2026-12-03. Not indented a step more.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")

	-- The preview: the shared preview frame with the Nameplate Style previewer in it, as
	-- Layout's (PlateLayoutPage.lua), casting, so every switch shows on it.
	local WIDTH = 268
	local preview = CreateFrame("Frame", nil, content)
	preview:SetSize(WIDTH, 190)
	preview.fixedHeight = ns.PLATE_STAGE_H or 230
	preview.fixedWidth = WIDTH
	stack:Add(preview, "label")
	if preview.SetClipsChildren then preview:SetClipsChildren(true) end
	preview.Refresh = function() if Redraw then Redraw() end end
	ns.StylePopout(preview, kit.Tooltip, L["Quick Settings"])
	if ns.SoftEdge then ns.SoftEdge(preview) end
	local holder = ns.MakePlateRowLookPreview(preview, WIDTH, "others", { oneList = true })
	holder:ClearAllPoints()
	holder:SetAllPoints(preview)
	holder.zoomSkip, holder.noAutoFit = true, true
	holder.plainStage = true -- (the Nameplate tabs' plain stage)
	holder.iconRows = true -- (its stand-in class icon as Class icon's rows say: PlateLayout.lua's CopyClassIcon)
	if holder.sceneButton then holder.sceneButton:Hide() end
	-- (No Backdrop button on the Nameplate tabs, the user 2026-12-16; as Default's, Layout's, Cast Bars'.)
	if preview.backButton then preview.backButton:Hide() end
	preview.backButton = nil
	local lookC = ns.LookCStage and ns.LookCStage(preview, holder) -- (look C: the wide stage over the settings)
	preview.plateStage = holder -- (the stage's click boxes: Studio.lua's Hotspots)
	if ns.PlatePreviewStates and not ns.PlatePreviewStates(holder).casting and ns.TogglePlatePreviewState then
		ns.TogglePlatePreviewState("casting", holder)
	end
	-- (Its guides, the width under the plate too: the Nameplate tabs' own, PlateRowLook.lua's
	-- ns.PlacePlateGuides, drawn by ns.PlatePreviewFit. The user 2026-12-02: "lets standardize the guide".)
	Redraw = function()
		if not holder:IsVisible() then return end
		holder.fitToHeight = true
		-- (Its Refresh dresses the cast bar (PlateCopy.lua), then the layout goes on, as Layout's
		-- preview: no StylePlateCast after it, which laid the cast bar out over the layout.)
		ns.PlatePreviewFit(holder, preview:GetWidth() or WIDTH, preview:GetHeight() or 230, holder.plateLift or 38)
	end
	holder.onStates = Redraw

	-- The switches: the Style Studio's editor beside the preview, its parts as sub-tabs.
	local editor = ns.StyleEditorPage(kit, content, stack, "platequick", { preview = preview, canvas = canvas,
		side = not lookC, only = true, pickers = true, lookC = lookC or nil, width = lookC and 590 or nil })

	ns.plateQuickPage = { canvas = canvas, content = content, preview = preview, holder = holder, editor = editor,
		Redraw = function() if Redraw then Redraw() end end, Refresh = function() kit.Refresh() end }
	canvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
		C_Timer.After(0, function() if Redraw then Redraw() end end)
	end, content))
	end
	ns.LazyPageBody(canvas, PAGE, MakeBody)
	kit.RegisterSubpage(canvas, PAGE, L["Quick Settings"])
end
end) -- (ns.Module "style")
