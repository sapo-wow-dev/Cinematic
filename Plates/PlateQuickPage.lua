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
-- A region's height or width on screen (nil: not readable).
local function Size(region, which)
	if not region then return nil end
	local ok, value, scale = pcall(function()
		return which == "w" and region:GetWidth() or region:GetHeight(), region:GetEffectiveScale()
	end)
	if ok and type(value) == "number" and type(scale) == "number" and value > 0 then return value * scale end
end
local function Round(value, step) return math.floor(value / step + 0.5) * step end

-- What each switch measures off the preview (nil: no plate to measure, nothing written).
local MEASURE = {}
-- The name's move down into the bar, in the plate's units (Layout's Name in the bar preset's
-- way, PlateLayoutPage.lua): from where it is now.
-- A point of a region on screen: its middle, top or bottom (y) or middle (x).
local function At(region, where)
	local ok, value = pcall(function()
		local eff = region:GetEffectiveScale()
		local x, y = region:GetCenter()
		if where == "top" then y = region:GetTop() elseif where == "bottom" then y = region:GetBottom() end
		return (where == "x" and x or y) * eff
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
-- (Crowd control hangs on the level box; hung on the name is a loop Layout refuses, run
-- qae0d. Moved over the name instead: its middle on the name's, its bottom 2 over the name.)
function MEASURE.crowdX()
	local copy = Copy()
	local crowd = copy and Path(copy, "AurasFrame.CrowdControlListFrame")
	return crowd and MoveBy("crowd", "x", crowd, "x", copy.name, "x")
end
function MEASURE.crowdY()
	local copy = Copy()
	local crowd = copy and Path(copy, "AurasFrame.CrowdControlListFrame")
	return crowd and MoveBy("crowd", "y", crowd, "bottom", copy.name, "top", 2 * copy:GetEffectiveScale())
end
-- Cast Bars' Width (times the game's) that makes the cast bar as wide as the health bar.
function MEASURE.castWidth()
	local copy = Copy()
	local castW = Size(copy and Path(copy, "CastBarsContainer.castBar"), "w")
	local healthW = Size(copy and copy.HealthBarsContainer, "w")
	if not (castW and healthW) then return nil end
	local db = DB()
	local now = db and tonumber(db.plateCastWidth) or 1
	return math.max(0.5, math.min(2, Round(now * healthW / castW, 0.01)))
end
-- Gray uninterruptible casts off: they take an ordinary cast's color.
local function CastColor(i)
	return function()
		local db = DB() or {}
		return db[({ "plateCastR", "plateCastG", "plateCastB" })[i]] or 1
	end
end

-- The switches. on / off: { target, value } each; a value may be a function (worked out
-- as it's set: what's measured, or read). measured: On is any value of its own (it may
-- differ by plate style), not one exact value. off left out: each target's default.
-- layout: writes All plates' layout (Layout's switch turned on with it; Forever only).
local LOCKED = { 0.6, 0.6, 0.65 } -- (Cast Bars' own gray: PlateCastStyle.lua's DEFAULTS)
local SWITCHES = {
	-- (Labels short: the editor's label column cut the long ones, run qae0d's shot. The tip
	-- says it whole.)
	{ id = "nameIn", part = "name", layout = true, label = L["Name in bar"],
		tip = L["Moves the name down into the health bar."],
		on = { { LayoutAt("name", "y"), MEASURE.nameY, measured = true },
			{ LayoutAt("debuffs", "y"), MEASURE.nameY, measured = true } } },
	{ id = "hideLevel", part = "name", forever = true, label = L["No level box"],
		tip = L["Hides the level box on every plate."],
		on = { { "styleOver_platePartLevel", "hide" } } },
	{ id = "spellIn", part = "cast", layout = true, label = L["Spell in bar"],
		tip = L["Moves the spell's name up into the cast bar."],
		on = { { LayoutAt("castText", "y"), MEASURE.spellY, measured = true } } },
	-- (Was Spell icon at bar height: the cast bar sits on the icon, so the icon can't go beside
	-- it, and sized to the bar it was 4 pixels tall, run qae0d. Cast Bars' own Icon instead.)
	{ id = "noIcon", part = "cast", label = L["No spell icon"],
		tip = L["Hides the spell's icon by the cast bar."],
		on = { { "plateCastIcon", false } } },
	{ id = "castWide", part = "cast", label = L["Wide cast bar"],
		tip = L["Sizes the cast bar to the health bar's width."],
		on = { { "plateCastWidth", MEASURE.castWidth, measured = true } } },
	{ id = "castTarget", part = "cast", label = L["Cast's target"],
		tip = L["Shows who the spell is cast at."],
		on = { { "plateCastTarget", true } }, off = { { "plateCastTarget", false } } },
	{ id = "castTimer", part = "cast", label = L["Cast timer"],
		tip = L["Shows the seconds left at the cast bar's right end."],
		on = { { "plateCastTimer", true } } },
	{ id = "castLocked", part = "cast", label = L["Gray if locked"],
		tip = L["Casts you can't interrupt turn gray, with a shield."],
		on = { { "plateCastShield", true }, { "plateCastLockedR", LOCKED[1] }, { "plateCastLockedG", LOCKED[2] },
			{ "plateCastLockedB", LOCKED[3] } },
		off = { { "plateCastShield", false }, { "plateCastLockedR", CastColor(1) }, { "plateCastLockedG", CastColor(2) },
			{ "plateCastLockedB", CastColor(3) } } },
	{ id = "debuffsOnly", part = "parts", label = L["Debuffs only"],
		tip = L["Hides buffs on the plates, so only debuffs show."],
		on = { { "styleOver_platePartBuffs", "hide" } } },
	{ id = "markerLeft", part = "parts", layout = true, label = L["Marker on left"],
		tip = L["Puts the raid marker just left of the health bar."],
		on = { { LayoutAt("marker", "to"), "health" }, { LayoutAt("marker", "side"), "left" },
			{ LayoutAt("marker", "gap"), 2 } } },
	-- (Not bigger as planned: a moved part's offsets are measured at its own size.)
	{ id = "crowdTop", part = "parts", layout = true, label = L["Crowd on top"],
		tip = L["Puts crowd control over the name."],
		on = { { LayoutAt("crowd", "x"), MEASURE.crowdX, measured = true },
			{ LayoutAt("crowd", "y"), MEASURE.crowdY, measured = true } } },
	{ id = "compact", part = "size", label = L["Compact plates"],
		tip = L["Thinner bars."],
		on = { { "plateCastHeight", 0.7 } }, retailOn = { { "plateStyleHeight", 0.7 } } },
}
ns.PLATE_QUICK_SWITCHES = SWITCHES -- (the tests and the offline check read them)

local function OnList(sw)
	local list = {}
	for _, each in ipairs(sw.on) do list[#list + 1] = each end
	if ns.isRetail then for _, each in ipairs(sw.retailOn or {}) do list[#list + 1] = each end end
	return list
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

-- A switch's state now: "on", "off" or "custom".
local function StateOf(sw)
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

-- What a switch writes, turned on or off ({ target, value } each, for Studio.Apply).
-- (Measured with no plate to read: that line left as it is.)
local function WritesOf(sw, on)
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
local function FieldOf(sw)
	if fields[sw.id] then return fields[sw.id] end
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
	{ id = "cast", label = L["Cast bar"], tip = L["These change settings on the Cast Bars and Layout tabs."] },
	{ id = "parts", label = L["Parts"], tip = L["These change the Layout tab's All plates and the Style hub's Overrides."] },
	{ id = "size", label = L["Size"], tip = L["This changes the bars' height, as Default's and Cast Bars' Height do."] },
}
local parts = {}
for _, part in ipairs(PARTS) do
	local props = {}
	for _, sw in ipairs(SWITCHES) do
		if sw.part == part.id then
			props[#props + 1] = R.Switch(FieldOf(sw), sw.label, { tip = sw.tip, shown = Shown(sw), tag = Tag(sw) })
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
