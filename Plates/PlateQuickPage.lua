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
-- How far to move a part (Layout's x or y, in the plate's own units) so its point lands on
-- another's: from where it is now (its own offset added). nil: nothing to read.
local function MoveBy(partKey, field, region, from, target, to, pad)
	local copy = Copy()
	if not (copy and region and target) then return nil end
	local a, b = At(region, from), At(target, to)
	if not (a and b) then return nil end
	local now = LayoutAt(partKey, field).get() or 0
	return now + math.floor((b + (pad or 0) - a) / copy:GetEffectiveScale() + 0.5)
end
local function CastBar() local copy = Copy() return copy and Path(copy, "CastBarsContainer.castBar") end
function MEASURE.nameY()
	local copy = Copy()
	return copy and MoveBy("name", "y", copy.name, "y", copy.HealthBarsContainer, "y")
end
-- (The spell name hangs on the spell icon, and the cast bar sits on the icon: a hang on the
-- cast bar is a loop Layout refuses (run qae0d's probe). Moved up into the bar instead, its
-- left kept by the icon.)
function MEASURE.spellY()
	local bar = CastBar()
	return bar and MoveBy("castText", "y", bar.Text, "y", bar, "y")
end
-- Icon in bar: the spell icon as tall as the cast bar, and the cast bar moved down onto the
-- icon's row (it sits on the icon's top: Blizzard_NamePlateCastingBar.lua), so the icon is
-- inside its left end and the spell name, hung on the icon's right, inside it too. (The game
-- does the same with its Block, Cast Focus and Classic styles: spellNameInsideCastBar.)
local function Height(region)
	local ok, h, eff = pcall(function() return region:GetHeight(), region:GetEffectiveScale() end)
	if ok and type(h) == "number" and h > 0 and type(eff) == "number" then return h * eff end
end
function MEASURE.iconInScale()
	local bar = CastBar()
	local barH, iconH = Height(bar), Height(bar and bar.Icon)
	if not (barH and iconH) then return nil end
	local now = LayoutAt("castIcon", "scale").get() or 1
	return math.max(0.25, math.min(2, math.floor(now * barH / iconH / 0.05 + 0.5) * 0.05))
end
function MEASURE.castDown()
	local copy, bar = Copy(), CastBar()
	local barH = Height(bar)
	if not (copy and barH) then return nil end
	return -math.floor(barH / copy:GetEffectiveScale() + 0.5)
end
-- A list's lines hanging a Layout part on another, a side of it, 2 apart.
local function Hang(key, to, side)
	return { { LayoutAt(key, "to"), to }, { LayoutAt(key, "side"), side }, { LayoutAt(key, "gap"), 2 } }
end
-- Size's steps: the bars' width and height (where the client lets them change: ns.plateSizes,
-- Forever the width alone) and the cast bar's height, times the game's.
local function SizeLines(times)
	return { { "plateStyleWidth", times, when = function() return (ns.plateSizes or {}).width end },
		{ "plateStyleHeight", times, when = function() return (ns.plateSizes or {}).height end },
		{ "plateCastHeight", times } }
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
		on = { { LayoutAt("name", "y"), MEASURE.nameY, measured = true },
			{ LayoutAt("debuffs", "y"), MEASURE.nameY, measured = true } } },
	{ id = "noName", part = "name", label = L["No name"],
		tip = L["Hides the name on every plate."],
		on = { { "styleOver_platePartName", "hide" } } },
	{ id = "hideLevel", part = "name", forever = true, label = L["No level box"],
		tip = L["Hides the level box on every plate."],
		on = { { "styleOver_platePartLevel", "hide" } } },
	{ id = "spellIn", part = "cast", layout = true, label = L["Spell in bar"],
		tip = L["Moves the spell's name up into the cast bar."],
		on = { { LayoutAt("castText", "y"), MEASURE.spellY, measured = true } } },
	{ id = "iconIn", part = "cast", layout = true, label = L["Icon in bar"],
		tip = L["Puts the spell icon inside the cast bar's left end, as tall as the bar."],
		on = { { LayoutAt("castIcon", "scale"), MEASURE.iconInScale, measured = true },
			{ LayoutAt("cast", "y"), MEASURE.castDown, measured = true } } },
	-- (Was Spell icon at bar height: the cast bar sits on the icon, so the icon can't go beside
	-- it, and sized to the bar it was 4 pixels tall, run qae0d. Cast Bars' own Icon instead.)
	{ id = "noIcon", part = "cast", label = L["No spell icon"],
		tip = L["Hides the spell's icon by the cast bar."],
		on = { { "plateCastIcon", false } } },
	-- (Wide cast bar, gone 2026-12-01: the game's cast bar is the health bar's width already, so
	-- its On and Off wrote the same and it could never change, the user "i cant turn it off or on".
	-- No cast bar and No spell name in its place, the user's.)
	{ id = "noCastBar", part = "cast", label = L["No cast bar"],
		tip = L["Hides the cast bar on every plate."],
		on = { { "styleOver_platePartCastBar", "hide" } } },
	{ id = "noSpellName", part = "cast", label = L["No spell name"],
		tip = L["Hides the spell's name on the cast bar."],
		on = { { "plateCastText", false } } },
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
	{ id = "debuffsOnly", part = "parts", label = L["Debuffs only"],
		tip = L["Hides buffs on the plates, so only debuffs show."],
		on = { { "styleOver_platePartBuffs", "hide" } } },
	-- (Marker and Crowd control: lists of sides, the game's first, the user 2026-12-01 ("Marker on
	-- left is dumb", "crowd should have same dropdown default right"). The marker hangs on a part
	-- (Top over the name, Right past the level box, Bottom under the cast bar); crowd control
	-- too (Left of the health bar). Run qf62a: Layout's loop check had read every hang on the
	-- preview as a loop, so crowd control was moved by measure and drifted; fixed there.)
	{ id = "marker", part = "parts", layout = true, label = L["Marker"],
		tip = L["Which side of the plate the raid marker sits on."],
		choices = {
			{ "left", L["Left"], {} },
			{ "above", L["Top"], Hang("marker", "name", "above") },
			{ "right", L["Right"], Hang("marker", "level", "right") },
			{ "below", L["Bottom"], Hang("marker", "cast", "below") },
		} },
	{ id = "crowd", part = "parts", layout = true, label = L["Crowd control"],
		tip = L["Which side of the plate crowd control sits on."],
		choices = {
			{ "right", L["Right"], {} },
			{ "left", L["Left"], Hang("crowd", "health", "left") },
			{ "above", L["Top"], Hang("crowd", "name", "above") },
			{ "below", L["Bottom"], Hang("crowd", "cast", "below") },
		} },
	-- (Was Compact plates: the user 2026-12-01, "compact seems odd, maybe a dropdown with some
	-- different sizes?", the whole plate.)
	{ id = "size", part = "size", label = L["Size"], default = "medium", -- (smallest first, the game's second)
		tip = L["How big the plates' bars are."],
		choices = {
			{ "small", L["Small"], SizeLines(0.8) },
			{ "medium", L["Medium"], {} },
			{ "large", L["Large"], SizeLines(1.2) },
			{ "larger", L["Larger"], SizeLines(1.4) },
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
local function NearMeasure(target, value)
	local now = Get(target)
	local wanted = Value(value)
	if wanted ~= nil then
		local a = now == nil and Default(target) or now
		return type(a) == "number" and math.abs(a - wanted) <= 2
	end
	return now ~= nil and not Same(now, Default(target))
end
-- A list's value now, or "custom".
local function ChoiceState(sw)
	local targets = Targets(sw)
	for _, choice in ipairs(sw.choices) do
		local all = true
		for _, target in ipairs(targets) do
			local line = ChoiceLine(choice, target)
			local ok
			if not line then ok = Same(Get(target), Default(target))
			elseif line.measured then ok = NearMeasure(target, line[2])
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
	if sw.layout and #Lines(picked[3]) > 0 then writes[#writes + 1] = { "plateLayout", true } end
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
-- (A list's: its value (Custom shows the game's, with the row's tag); its default the game's.
-- noHover: pointing at a choice previews nothing, it'd write the layout, as Layout's lists.)
local function ChoiceField(sw)
	local field = { default = DefaultOf(sw), noHover = true }
	function field.get()
		local state = ChoiceState(sw)
		return state == "custom" and DefaultOf(sw) or state
	end
	function field.follows() return ChoiceState(sw) == DefaultOf(sw) end
	function field.writes(value) return ChoiceWrites(sw, value == nil and DefaultOf(sw) or value) end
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
		if (sw.layout or sw.forever) and ns.isRetail then return false end
		return true
	end
end
local function Tag(sw)
	return function()
		if StateOf(sw) == "custom" then return L["Custom"] end
	end
end
-- The sub-tabs, each with where its switches write (its heading's tooltip, as Default's).
local PARTS = {
	{ id = "name", label = L["Name"], tip = L["These change the Layout tab's All plates and the Style hub's Overrides."] },
	{ id = "cast", label = L["Cast bar"],
		tip = L["These change the Cast Bars tab, the Layout tab's All plates and the Style hub's Overrides."] },
	{ id = "parts", label = L["Parts"], tip = L["These change the Layout tab's All plates and the Style hub's Overrides."] },
	{ id = "size", label = L["Size"], tip = L["This changes the bars' size, as Default's Width and Height and Cast Bars' Height do."] },
}
local parts = {}
for _, part in ipairs(PARTS) do
	local props = {}
	for _, sw in ipairs(SWITCHES) do
		if sw.part == part.id then
			local opts = { tip = sw.tip, shown = Shown(sw), tag = Tag(sw) }
			if sw.choices then
				local options = {}
				for _, choice in ipairs(sw.choices) do options[#options + 1] = { choice[1], choice[2] } end
				props[#props + 1] = R.Drop(FieldOf(sw), sw.label, options, opts)
			else
				props[#props + 1] = R.Switch(FieldOf(sw), sw.label, opts)
			end
		end
	end
	local group = R.Group("Look", unpack(props))
	group.label, group.tip = part.label, part.tip
	parts[#parts + 1] = { id = part.id, label = part.label, groups = { group } }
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
		local page = ns.plateQuickPage
		if page and page.Redraw then page.Redraw() end
	end,
	preview = function(parent, width)
		return ns.MakePlateRowLookPreview(parent, width, "others")
	end,
	parts = parts,
})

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
	if holder.sceneButton then holder.sceneButton:Hide() end
	if ns.PlatePreviewStates and not ns.PlatePreviewStates(holder).casting and ns.TogglePlatePreviewState then
		ns.TogglePlatePreviewState("casting", holder)
	end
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
		side = true, only = true, pickers = true })

	ns.plateQuickPage = { canvas = canvas, content = content, preview = preview, holder = holder, editor = editor,
		Redraw = function() if Redraw then Redraw() end end, Refresh = function() kit.Refresh() end }
	canvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
		C_Timer.After(0, function() if Redraw then Redraw() end end)
	end, content))
	kit.RegisterSubpage(canvas, PAGE, L["Quick Settings"])
end
end) -- (ns.Module "style")
