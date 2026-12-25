-- Cinematic: Nameplates > Style, one page (Tools/plate-is-the-menu-plan.md, the user's picked mock
-- 2026-12-24, Tools/plate-is-the-menu-simple-mock.html). The plate on top, always; under it ten rows, or
-- the one thing you opened, with Back. A part of the plate clicked opens its settings; dragged, it moves.
-- A page over the settings Quick, Default, Layout, Auras, Cast Bars and Smart had: the same saved keys,
-- All plates' or one kind of plate's (PlateTypes.lua, PlateLayout.lua's own layouts). Theme's cards and
-- Smart's lines: PlatePageMore.lua. Smart's rows as a grid: Options.lua's Nameplate Marks, "Your own rules".
-- Cost: everything's made the first time it's opened and kept; drawn on a change or a hover, nothing a frame
-- (but while a part's dragged).
local _, ns = ...
ns.Module("style", function()
if not (ns.Studio and ns.Studio.C and ns.LOOK_C and ns.StyleFrame) then return end
local L, Studio, C = ns.L, ns.Studio, ns.Studio.C
local LOOK = ns.LOOK_C
local PAGE = "Nameplate Style"
local WIDTH, STAGE, GAP, HEAD = 611, 140, 10, 36
local PART_H, ROW_H = 34, 38
-- (Easier to read, the user 2026-12-24: names at 16, values at 14, a lower stage. The first page in two columns as
-- Parts, 2026-12-25, so a name's near its switch, a heading over each; every list with an edge, its fill's too near
-- the window's to tell apart.)
local COL_W, TITLE_H = 299, 30
local COL_X = WIDTH - COL_W
local BOX_EDGE = { 0.34, 0.34, 0.36 }
local NAME_FONT, VALUE_FONT, WORD_FONT = "GameFontHighlightLarge", "GameFontHighlightMedium", "GameFontHighlight"
local BRIGHT = { 0.88, 0.88, 0.88 }

-- The page's shared state and helpers (PlatePageMore.lua takes them from here).
local P = { PAGE = PAGE, WIDTH = WIDTH, HEAD = HEAD, ROW_H = ROW_H, scope = "all",
	PART_H = PART_H, COL_W = COL_W, COL_X = COL_X, TITLE_H = TITLE_H, NAME_FONT = NAME_FONT,
	view = { t = "home" }, pages = {}, smart = {}, sample = 1 }
ns.platePage = P

local function DB() return ns.GetDB and ns.GetDB() or ns.db or {} end
local function CopyTable(value)
	if type(value) ~= "table" then return value end
	local made = {}
	for key, each in pairs(value) do made[key] = CopyTable(each) end
	return made
end
P.Copy = CopyTable
local function Same(a, b)
	if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.0005 end
	return a == b
end

-- Settings ------------------------------------------------------------------------------------------
-- One setting for All plates or a kind, by a short id: a saved key ("plateStyleHeight"), "look:LookFont"
-- (the Default row's Look), "cast:plateCastHeight" (the nameplates' own, else Default's), "layout:name.x"
-- ("layout:.center": the layout's own). A field as the Style Studio takes them (get, set, default); key: the
-- saved key itself, where it is one (All plates'), so Reset page counts it.
local LAYOUT_DEFAULT = { x = 0, y = 0, cx = 0, cy = 0, scale = 1, gap = 0, width = 1 }
local fields = {}
local function At(scope, id)
	local cacheId = scope .. "|" .. id
	local field = fields[cacheId]
	if field then return field end
	local how, name = id:match("^(%l+):(.+)$")
	how, name = how or "key", name or id
	local all = scope == "all"
	field = { id = id, scope = scope, noHover = true }
	fields[cacheId] = field
	if how == "layout" then
		local part, key = name:match("^(.-)%.(.+)$")
		field.default = LAYOUT_DEFAULT[key]
		function field.get()
			local own = not all and ns.PlateLayoutGet(scope)
			local layout = own and own.own and own or ns.PlateLayoutGet("all")
			local at = part == "" and layout or ns.PlateLayoutPart(layout, part)
			return at and at[key]
		end
		function field.set(value)
			if Same(value, field.default) then value = nil end
			if not all then return ns.PlateLayoutSetOwn(scope, name, value) end
			local layout = ns.PlateLayoutGet("all", value ~= nil)
			local at = layout and (part == "" and layout or ns.PlateLayoutPart(layout, part, value ~= nil))
			if at then at[key] = value end
			-- (Nothing left of a part: its empty table goes too, and the layout's with the last one.)
			if value == nil and at and part ~= "" and next(at) == nil then
				layout.parts[part] = nil
				if next(layout.parts) == nil and next(layout, next(layout)) == nil then ns.PlateLayoutData().all = nil end
			end
		end
		function field.own() return not all and ns.PlateLayoutIsOwn(scope, name) or false end
	else
		local saved = how == "look" and "othersMark" .. name or how == "cast" and name .. "_PLATE" or name
		field.saved = saved
		if how == "look" then field.default = ns.PLATE_LOOK_DEFAULTS[name] else field.default = Studio.ProfileDefault(name) end
		if all then
			function field.get()
				local value = DB()[saved]
				if value == nil and how == "cast" then value = DB()[name] end
				return value
			end
			function field.set(value)
				if how == "cast" and Same(value, DB()[name]) then value = nil end
				DB()[saved] = value
			end
			if how ~= "cast" then field.key = saved end
			function field.own() return false end
		else
			function field.get()
				local value = ns.PlateTypeOwn(scope, name)
				if value == nil then value = At("all", id).get() end
				return value
			end
			function field.set(value)
				local under = At("all", id)
				local usual = under.get()
				if usual == nil then usual = under.default end
				if Same(value, usual) then value = nil end
				ns.PlateTypeSet(scope, name, value)
			end
			function field.own() return ns.PlateTypeOwn(scope, name) ~= nil end
		end
	end
	return field
end
P.At = At
local function Now(scope, id)
	local field = At(scope, id)
	local value = field.get()
	if value == nil then return field.default end
	return value
end
P.Now = Now

-- The switch a setting is under, besides the page's own (nil: none).
local function SwitchOf(id)
	if id:find("^layout:") or id:find("^plateGameSt") or id:find("^plateGameSim") then return "plateLayout" end
	if id:find("^cast:") or id:find("^plateGameCast") then return "plateCastStyle" end
	if id:find("^plateGame%u%l+Buffs") or id:find("^plateGame%u%l+Debuffs") or id:find("^plateGame%u%l+Crowd")
		or id:find("^plateGame%u%l+Big") or id:find("^plateGameAura") or id:find("^plateGameDebuffP") then return "plateAuras" end
end
local SWITCH_NAME = { plateLayout = "Layout", plateCastStyle = "Cast Bars", plateAuras = "Auras" }
-- Off with something saved under it: turning it on for one edit would bring all that back, so its rows are
-- grey with the switch in the page's head. (Off with nothing saved: an edit turns it on, as Quick's did.)
local function Blocked(switch)
	if not switch or DB()[switch] ~= false then return false end
	if switch ~= "plateLayout" then
		for id in pairs(P.under1[switch] or {}) do
			local all = At("all", id)
			if not Same(Now("all", id), all.default) then return true end
			for _, kind in ipairs(ns.PLATE_TYPES) do if At(kind, id).own() then return true end end
		end
		-- (Style General's font, borders and textures, or a theme's: on its cast bars once it's on.)
		local general = switch == "plateCastStyle" and ns.StyleLook("plateCastStyle")
		if general then
			for _, key in ipairs({ "plateCastFill", "plateCastBorder", "plateCastFont", "plateCastOutline", "plateCastShadow" }) do
				local was = ns.StyleLook("plateCastStyle", true)[key]
				if general[key] ~= was then return true end
			end
		end
		return false
	end
	local data = ns.PlateLayoutData and ns.PlateLayoutData()
	for _, layout in pairs(type(data) == "table" and data or {}) do
		if type(layout) == "table" and ns.PlateLayoutMoves and ns.PlateLayoutMoves(layout) then return true end
	end
	return false
end
P.Blocked = Blocked

-- One change: one Undo step, the plates and the page drawn again. writes: { field, saved key or id, value }.
local function Write(words, writes)
	local list, turn = {}, nil
	for _, w in ipairs(writes) do
		local target = w[1]
		if type(target) == "table" and target.key then target = target.key end
		list[#list + 1] = { target, w[2] }
		local switch = SwitchOf(type(w[1]) == "table" and w[1].id or type(w[1]) == "string" and w[1] or "")
		if switch and DB()[switch] == false and not Blocked(switch) then turn = switch end
	end
	if turn then list[#list + 1] = { turn, true } end
	local f = Studio.frames.platequick
	f.pageCanvas = P.content or f.pageCanvas
	Studio.Apply(f, L[PAGE] .. " · " .. words, list) -- (its refresh draws the page again: Refresh, below)
end
P.Write = Write

-- Quick's choices (PlateQuickPage.lua: Name in bar, a side...) read and written for a scope: each of their
-- targets is a setting here.
local function Retarget(scope, writes)
	local list = {}
	for _, w in ipairs(writes or {}) do
		local target = w[1]
		if type(target) == "table" and target.layout then
			target = At(scope, "layout:" .. target.part .. "." .. target.field)
		elseif type(target) == "string" then
			if target:find("^othersMark") then
				target = At(scope, "look:" .. target:gsub("^othersMark", ""))
			elseif target:find("^plateCast%u") then
				target = At(scope, "cast:" .. target:gsub("_PLATE$", ""))
			elseif target:find("^styleOver_") or target:find("^plateStyle%u") or target:find("^plateNameA")
				or target == "plateAuraNumbers" then
				target = At(scope, target)
			end
		end
		list[#list + 1] = { target, w[2] }
	end
	return list
end
P.Retarget = Retarget
local function QuickState(scope, id) return ns.PlateQuickFor(scope, ns.PlateQuickStateShown, id) end
local function QuickWrites(scope, id, value) return Retarget(scope, ns.PlateQuickFor(scope, ns.PlateQuickWrites, id, value)) end
local function QuickOptions(id)
	local list = {}
	for _, sw in ipairs(ns.PLATE_QUICK_SWITCHES) do
		if sw.id == id then
			for _, choice in ipairs(sw.choices) do
				if not choice.hidden and choice[1] ~= "hidden" then list[#list + 1] = { choice[1], choice[2] } end
			end
		end
	end
	return list
end

-- The parts ----------------------------------------------------------------------------------------
P.LEFT = { "health", "name", "level", "cast", "castText", "castIcon", "castShield" }
P.RIGHT = { "debuffs", "buffs", "crowd", "marker", "elite", "classIcon", "softTarget" }
local LABEL = { plate = "Size and spacing", colors = "Health bar colors", castColors = "Cast bar colors", castGlow = "Glow",
	healthText = "Health text", simple = "Simplified plates", aurasOn = "Shows on" }
for _, part in ipairs(ns.PLATE_LAYOUT_PARTS or {}) do LABEL[part.key] = part.label end
for key, label in pairs({ health = "Health bar", name = "Name", cast = "Cast bar", castText = "Spell name",
	castIcon = "Spell icon", castShield = "Can't interrupt", debuffs = "Debuffs", buffs = "Buffs",
	crowd = "Crowd control", marker = "Raid marker", elite = "Elite mark", classIcon = "Class icon",
	softTarget = "Soft target icon", level = "Level box" }) do LABEL[key] = LABEL[key] or label end
P.LABEL = LABEL
local CAST_PART = { castText = "cast:plateCastText", castIcon = "cast:plateCastIcon", castShield = "cast:plateCastShield" }
local SHOWN = { health = "Health", name = "Name", level = "Level", cast = "CastBar", debuffs = "Debuffs", buffs = "Buffs",
	crowd = "Crowd", marker = "RaidMarker", elite = "Classification" }
local function HasSwitch(part) return (SHOWN[part] or CAST_PART[part]) and true or false end
local function PartOn(part, scope)
	if CAST_PART[part] then return Now(scope, CAST_PART[part]) ~= false end
	if not SHOWN[part] then return true end
	local over = Now(scope, "styleOver_platePart" .. SHOWN[part])
	if part == "crowd" and over ~= "show" and over ~= "hide" then return PartOn("debuffs", scope) end
	if part == "level" and Now(scope, "look:LookLevel") == "hide" then return false end
	return over ~= "hide"
end
P.PartOn = PartOn
-- On: left to the Show tab again ("row"); crowd control, or a kind where All plates' is hidden: shown.
local function TurnPart(part, scope)
	local on = not PartOn(part, scope)
	local words = L[LABEL[part]] .. " > " .. (on and L["On"] or L["Off"])
	if CAST_PART[part] then return Write(words, { { At(scope, CAST_PART[part]), on } }) end
	local writes = { { At(scope, "styleOver_platePart" .. SHOWN[part]), on and "row" or "hide" } }
	if on then
		local hiddenUnder = part == "crowd" and not PartOn("debuffs", scope) or scope ~= "all" and not PartOn(part, "all")
		if hiddenUnder then writes[1][2] = "show" end
		if part == "level" and Now(scope, "look:LookLevel") == "hide" then
			writes[2] = { At(scope, "look:LookLevel"), "show" }
		end
	end
	Write(words, writes)
end
P.TurnPart = TurnPart
local function OversOn() return not ns.StyleOverrideOn or ns.StyleOverrideOn("platePartName") end

-- The rows of each part's page: { first, more }. t: slide, seg, sw, sel, col, nav, place. all: one setting for
-- every plate (hidden with a kind picked). has(): not on this client otherwise.
local function Forever() return not ns.isRetail end
local function GameHas(key) return function() return ns.GamePlateSetting and ns.GamePlateSetting(key) and true or false end end
local function Slide(id, label, min, max, step, opts)
	local row = { t = "slide", id = id, l = label, min = min / 100, max = max / 100, step = (step or 5) / 100, scale = 100, unit = "%" }
	for k, v in pairs(opts or {}) do row[k] = v end
	return row
end
local function Seg(id, label, options, opts)
	local row = { t = "seg", id = id, l = label, options = options }
	for k, v in pairs(opts or {}) do row[k] = v end
	return row
end
local function Sel(id, label, options, opts)
	local row = Seg(id, label, options, opts)
	row.t = "sel"
	return row
end
local function Sw(id, label, opts)
	local row = { t = "sw", id = id, l = label, yes = true, no = false }
	for k, v in pairs(opts or {}) do row[k] = v end
	return row
end
local function Nav(to, label, opts)
	local row = { t = "nav", to = to, l = label }
	for k, v in pairs(opts or {}) do row[k] = v end
	return row
end
-- (One of Quick's switches or lists as a row.)
local function Quick(id, label, opts)
	local row = { t = "sw", l = label, quick = id, yes = "on", no = "off", has = Forever }
	for k, v in pairs(opts or {}) do row[k] = v end
	if row.t ~= "sw" then row.options = function() return QuickOptions(id) end end
	return row
end
-- (A tick of the game's own options: what it is now; set, held on or off.)
local function TickNow(key)
	local saved = DB()[key]
	if saved == "on" then return true elseif saved == "off" then return false end
	local entry = ns.GamePlateSetting and ns.GamePlateSetting(key)
	for _, tick in ipairs(entry and entry.ticks or {}) do
		if tick[2] == key then
			-- (Yours kept under a hold just undone: given back a moment after this draws, and shown now.)
			local kept = DB().savedCVarBits and DB().savedCVarBits[entry.cvar]
			if kept and kept[tick[1]] ~= nil then return kept[tick[1]] end
			return ns.GamePlateTick(entry.cvar, tick[1]) and true or false
		end
	end
	return false
end
P.TickNow = TickNow
local function Tick(key, label, opts)
	local row = { t = "sw", l = label, id = key, all = true, has = GameHas(key), yes = "on", no = "off",
		now = function() return TickNow(key) and "on" or "off" end }
	for k, v in pairs(opts or {}) do row[k] = v end
	return row
end
local function GameNumber(key, label, options, opts)
	return Sel(key, label, function()
		local list = { { "game", L["Default"] } }
		for _, each in ipairs(options) do list[#list + 1] = each end
		return list
	end, { all = true, has = GameHas(key), extra = opts })
end
local function Size(part) return Slide("layout:" .. part .. ".scale", "Size", 50, 200, 5, { has = Forever }) end
local function Place(part) return { t = "place", l = "Position", part = part, has = Forever, id = "layout:" .. part .. ".x" } end
local OUTLINES = function() return { { -1, L["Default"] }, { 0, L["None"] }, { 1, L["Thin"] }, { 2, L["Thick"] } } end
local GENERAL_OUTLINES = function() return { { "game", L["Default"] }, { "none", L["None"] }, { "thin", L["Thin"] },
	{ "thick", L["Thick"] } } end
local BORDERS = function() return { { "game", L["Default"] }, { "none", L["None"] }, { "thin", L["Thin"] }, { "thick", L["Thick"] },
	{ "custom", L["My own"] } } end
-- (first: the row's usual value, Style General's or the bar style's, at the top of its list.)
local function General() return "general", ns.SharedStyleSource("plateCastBorder") end
local function BarStyle() return "default", L["Bar style's"] end
local function Font(id, first)
	return Sel(id, "Font", function() return ns.StyleFontChoices() end, { first = first or function() return "default", L["Default"] end })
end
local function Kind(kind, label, opts)
	local key = "plateKindColor_" .. kind
	local row = { t = "col", l = label, id = key, all = true, sample = kind, lead = { "game" } }
	function row.now()
		local how = Now("all", key)
		if how == "custom" then return { Now("all", key .. "R"), Now("all", key .. "G"), Now("all", key .. "B") } end
		return how or "game"
	end
	function row.writes(value)
		if type(value) == "string" then return { { At("all", key), value } } end
		return { { At("all", key), "custom" }, { At("all", key .. "R"), value[1] }, { At("all", key .. "G"), value[2] },
			{ At("all", key .. "B"), value[3] } }
	end
	function row.leadColor(value)
		if value == "class" then
			local class = RAID_CLASS_COLORS and RAID_CLASS_COLORS.WARRIOR
			return class and { class.r, class.g, class.b } or { 0.78, 0.61, 0.43 }
		end
		local r, g, b = 0.85, 0.12, 0.1
		if ns.PLATE_GAME_KIND and ns.PLATE_GAME_KIND[kind] then r, g, b = unpack(ns.PLATE_GAME_KIND[kind]) end
		return { r, g, b }
	end
	for k, v in pairs(opts or {}) do row[k] = v end
	return row
end
-- (My own border's two rows, there only while it's picked. stem: "look:LookBorder" or "cast:plateCastBorder". Each
-- kind can have its own. B161.)
local function BorderSize(stem)
	return { t = "slide", l = "Border size", id = stem .. "Size", min = 1, max = 10, step = 1, unit = "px",
		has = function() return Now(P.scope, stem) == "custom" end }
end
local function BorderColor(stem)
	local ids = { stem .. "R", stem .. "G", stem .. "B" }
	return { t = "col", l = "Border color", id = ids[1], ids = ids,
		has = function() return Now(P.scope, stem) == "custom" end,
		now = function() return { Now(P.scope, ids[1]), Now(P.scope, ids[2]), Now(P.scope, ids[3]) } end,
		writes = function(value)
			local list = {}
			for i, id in ipairs(ids) do list[i] = { At(P.scope, id), value[i] } end
			return list
		end }
end
-- (Cast colors: only a fill of ours takes them, so picking one with the game's fill gives it a plain one.)
local PLAIN = "Interface\\TargetingFrame\\UI-StatusBar"
local function Cast(base, label, state)
	local id = "cast:" .. base
	local row = { t = "col", l = label, id = id .. "R", ids = { id .. "R", id .. "G", id .. "B" }, all = true, state = state,
		lead = { "game" } }
	local function Fill() return Now("all", "cast:plateCastFill") end
	function row.now()
		if not (ns.CastFillOurs and ns.CastFillOurs(Fill())) then return "game" end
		return { Now("all", id .. "R"), Now("all", id .. "G"), Now("all", id .. "B") }
	end
	function row.writes(value)
		if value == "game" then return { { At("all", "cast:plateCastFill"), "game" } } end
		local writes = { { At("all", id .. "R"), value[1] }, { At("all", id .. "G"), value[2] }, { At("all", id .. "B"), value[3] } }
		if not (ns.CastFillOurs and ns.CastFillOurs(Fill())) then
			writes[4] = { At("all", "cast:plateCastFill"), PLAIN }
		end
		return writes
	end
	function row.leadColor()
		return state == "locked" and { 0.7, 0.7, 0.7 } or state == "interrupted" and { 0.85, 0.15, 0.1 }
			or state == "channel" and { 0.25, 0.75, 0.35 } or { 1, 0.7, 0 }
	end
	return row
end
local FADES = { "enemyPlayers", "friendlyPlayers", "hostileNpcs", "neutralNpcs", "friendlyNpcs" }
local LEFT_RIGHT = { quickIsSide = true }
local function OptionsOf(frameId, key)
	return function()
		local f = Studio.frames[frameId]
		for _, each in ipairs(f and Studio.Props(f) or {}) do
			local ok, at = pcall(Studio.KeyOf, each.prop, f.variants and f.variants[1] and f.variants[1].id)
			if ok and at == key and each.prop.options then
				local list = each.prop.options
				if type(list) == "function" then list = list(f.variants and f.variants[1] and f.variants[1].id) end
				return list
			end
		end
		return {}
	end
end
local ROWS = {
	health = { {
		Slide("plateStyleHeight", "Height", 50, 300, 5, { has = function() return ns.plateSizes.height end }),
		Slide("plateStyleWidth", "Width", 25, 300, 5, { has = function() return ns.plateSizes.width end }),
		Nav("colors", "Colors") }, {
		Sel("plateTheme", "Bar style", OptionsOf("plates", "plateTheme"), { all = true }),
		Sel("look:LookTexture", "Texture", function() return ns.StyleTextureChoices(L["Default"], "LookTexture") end, { first = BarStyle }),
		Sel("look:LookBorder", "Border", BORDERS, { first = BarStyle }), BorderSize("look:LookBorder"), BorderColor("look:LookBorder"),
		Nav("healthText", "Health text", { all = true, has = GameHas("plateGameInfoPercent") }),
		Place("health") } },
	healthText = { { Tick("plateGameInfoPercent", "Percent"), Tick("plateGameInfoValue", "Value"),
		Tick("plateGameInfoRarity", "Rarity mark") } },
	colors = { {
		Kind("hostileNpcs", "Enemies"), Kind("neutralNpcs", "Neutral"), Kind("friendlyNpcs", "Friendly NPCs"),
		Kind("enemyPlayers", "Enemy players", { lead = { "game", "class" } }),
		Kind("friendlyPlayers", "Friendly players", { lead = { "game", "class" } }),
		Seg("plateKindFade_hostileNpcs", "Fade", function() return { { "none", L["None"] }, { "darker", L["Darker"] },
			{ "lighter", L["Lighter"] } } end, { all = true,
			now = function()
				local first = Now("all", "plateKindFade_" .. FADES[1])
				for i = 2, #FADES do if Now("all", "plateKindFade_" .. FADES[i]) ~= first then return nil end end
				return first
			end,
			writes = function(value)
				local list = {}
				for i, kind in ipairs(FADES) do list[i] = { At("all", "plateKindFade_" .. kind), value } end
				return list
			end }) } },
	name = { {
		Slide("look:LookTextSize", "Size", 50, 200, 5), Quick("nameIn", "In the bar"),
		Sw("plateNameColor", "Bar's color", { yes = "same", no = "game" }) }, {
		Quick("nameAlign", "Alignment", { t = "seg" }), Font("look:LookFont"),
		Seg("look:LookOutline", "Outline", OUTLINES), Slide("layout:name.width", "Width", 50, 100, 5, { has = Forever }),
		Slide("plateNameAlpha", "Opacity", 10, 100, 5), Place("name") } },
	level = { { Size("level"), Place("level") } },
	cast = { {
		Slide("cast:plateCastHeight", "Height", 50, 300, 10, { follow = true }),
		Slide("cast:plateCastWidth", "Width", 50, 150, 5, { has = Forever }),
		Sw("cast:plateCastTimer", "Seconds left"), Sw("cast:plateCastTarget", "Who it's cast at"),
		Nav("castColors", "Colors") }, {
		Sel("cast:plateCastFill", "Texture", function() return ns.StyleTextureChoices(nil, "plateCastFill") end),
		Sel("cast:plateCastBorder", "Border", BORDERS, { first = General }), BorderSize("cast:plateCastBorder"),
		BorderColor("cast:plateCastBorder"),
		Sw("cast:plateCastSpark", "Spark"), Sw("cast:plateCastImportant", "Important mark"),
		Nav("castGlow", "Glow", { all = true, has = GameHas("plateGameCastImportant") }), Place("cast") } },
	castGlow = { { Tick("plateGameCastImportant", "Important glow"), Tick("plateGameCastAtYou", "Glow at you") } },
	castColors = { { Cast("plateCast", "Casting", "casting"), Cast("plateCastChannel", "Channeling", "channel"),
		Cast("plateCastLocked", "Can't interrupt", "locked"), Cast("plateCastStop", "Interrupted", "interrupted") } },
	castText = { { Slide("cast:plateCastTextSize", "Size", 50, 300, 5),
		Quick("spellName", "In the bar", { yes = "inbar", no = "default" }) }, {
		Font("cast:plateCastFont", General), Sel("cast:plateCastOutline", "Outline", GENERAL_OUTLINES, { first = General }),
		Place("castText") } },
	castIcon = { { Slide("cast:plateCastIconSize", "Size", 50, 300, 5),
		Quick("spellIcon", "In the bar", { yes = "inbar", no = "default" }), Place("castIcon") } },
	castShield = { { Size("castShield"), Place("castShield") } },
	debuffs = { { Size("debuffs"), Quick("debuffSide", "Side", { t = "seg", side = LEFT_RIGHT }),
		Sw("plateAuraNumbers", "Numbers"), Nav("debuffsOn", "Shows on", { all = true, has = GameHas("plateGameNpcDebuffs") }),
		Place("debuffs") } },
	buffs = { { Size("buffs"), Quick("buffs", "Side", { t = "seg" }),
		Nav("buffsOn", "Shows on", { all = true, has = GameHas("plateGameNpcBuffs") }), Place("buffs") } },
	crowd = { { Size("crowd"), Quick("crowd", "Side", { t = "seg" }),
		Nav("crowdOn", "Shows on", { all = true, has = GameHas("plateGameNpcCrowd") }), Place("crowd") } },
	debuffsOn = { { Tick("plateGameNpcDebuffs", "Creatures"), Tick("plateGameEnemyDebuffs", "Enemy players"),
		Tick("plateGameFriendDebuffs", "Friends") } },
	buffsOn = { { Tick("plateGameNpcBuffs", "Creatures"), Tick("plateGameEnemyBuffs", "Enemy players"),
		Tick("plateGameFriendBuffs", "Friends") } },
	crowdOn = { { Tick("plateGameNpcCrowd", "Creatures"), Tick("plateGameEnemyBig", "Enemy players"),
		Tick("plateGameFriendBig", "Friends") } },
	marker = { { Size("marker"), Quick("marker", "Side", { t = "seg" }), Place("marker") } },
	elite = { { Size("elite"), Place("elite") } },
	classIcon = { { Size("classIcon"), Place("classIcon") } },
	softTarget = { { Size("softTarget"), Place("softTarget") } },
	plate = { {
		GameNumber("plateGameSize", "Size", { { 1, L["Small"] }, { 2, L["Medium"] }, { 3, L["Large"] }, { 4, L["Extra large"] },
			{ 5, L["Huge"] } }),
		Sw("layout:.center", "Balanced", { all = true, yes = "balanced", no = nil, has = Forever }),
		{ t = "slide", l = "Left/right", id = "layout:.cx", min = -250, max = 250, step = 1, unit = "px", all = true,
			has = function() return Forever() and Now("all", "layout:.center") == "custom" end },
		{ t = "slide", l = "Down/up", id = "layout:.cy", min = -150, max = 150, step = 1, unit = "px", all = true,
			has = function() return Forever() and Now("all", "layout:.center") == "custom" end },
		Tick("plateGameStackEnemy", "Stack enemies") }, {
		Nav("simple", "Simplified plates", { has = GameHas("plateGameSimpleMinor") }),
		Tick("plateGameStackFriendly", "Stack friends"),
		GameNumber("plateGameAuraScale", "Aura scale", { { 0.7, "70%" }, { 0.8, "80%" }, { 0.9, "90%" }, { 1, "100%" }, { 1.1, "110%" },
			{ 1.2, "120%" }, { 1.3, "130%" }, { 1.4, "140%" } }),
		GameNumber("plateGameDebuffPadding", "Debuff padding", { { 0, "0" }, { 2, "2" }, { 4, "4" }, { 6, "6" }, { 8, "8" }, { 10, "10" },
			{ 15, "15" }, { 20, "20" }, { 30, "30" }, { 40, "40" }, { 50, "50" } }),
		-- (Smart's marks over every plate, up or down: one place for all of them.)
		{ t = "slide", l = "Marks up/down", id = "targetArrowY", min = -40, max = 40, step = 1, unit = "px", all = true },
		{ t = "slide", l = "Marks without a plate", id = "targetArrowBareY", min = -40, max = 40, step = 1, unit = "px", all = true } } },
	simple = { { Tick("plateGameSimpleMinion", "Minions"), Tick("plateGameSimpleMinor", "Minor units"),
		Tick("plateGameSimpleFriendPlayer", "Friendly players"), Tick("plateGameSimpleFriendNpc", "Friendly NPCs") } },
}
P.ROWS = ROWS
-- The settings under each switch: what's looked at to say whether there's something saved under it.
P.under1 = { plateCastStyle = {}, plateAuras = {} }
for _, pages in pairs(ROWS) do
	for _, list in ipairs(pages) do
		for _, row in ipairs(list) do
			local switch = row.id and SwitchOf(row.id)
			if switch and P.under1[switch] then P.under1[switch][row.id] = true end
		end
	end
end
for _, id in pairs(CAST_PART) do P.under1.plateCastStyle[id] = true end
-- The page a page is in (Back), and pages with one setting for every plate (no kind picker, no switch).
local UP = { colors = "health", healthText = "health", castColors = "cast", castGlow = "cast",
	debuffsOn = "debuffs", buffsOn = "buffs", crowdOn = "crowd", simple = "plate" }
local FIXED = { plate = true }
for key in pairs(UP) do FIXED[key] = true end
LABEL.debuffsOn, LABEL.buffsOn, LABEL.crowdOn = "Debuffs", "Buffs", "Crowd control"
-- (Where a part's hung and what it counts for: its Position page, the old Layout tab's own rows.)
local PLACE_SKIP = { [L["Size"]] = true, [L["Shown"]] = true } -- (on the part's own page)
local function PlacePage(part)
	local rows = {}
	local f = Studio.frames.platelayout
	for _, each in ipairs(f and f.parts or {}) do
		if each.id == part then
			for _, group in ipairs(each.groups) do
				for _, prop in ipairs(group.props) do
					if prop.key and not PLACE_SKIP[prop.label or ""] then
						rows[#rows + 1] = { t = "prop", prop = prop, frame = f, l = prop.label, raw = true }
					end
				end
			end
		end
	end
	return rows
end

-- Drawing --------------------------------------------------------------------------------------------
local PALETTE = { { 196, 31, 31 }, { 230, 126, 34 }, { 255, 180, 0 }, { 232, 212, 77 }, { 70, 176, 74 }, { 47, 179, 165 },
	{ 59, 125, 216 }, { 142, 91, 208 }, { 210, 100, 168 }, { 154, 154, 162 }, { 255, 255, 255 } }
for _, color in ipairs(PALETTE) do for i = 1, 3 do color[i] = color[i] / 255 end end
P.PALETTE = PALETTE
local DISC = (ns.HELP_DISC:gsub("HelpDisc$", "Themes\\Shapes\\SwitchKnob"))
local function Dot(parent, size, layer)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	t:SetTexture(DISC)
	t:SetSize(size, size)
	if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
	if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
	return t
end
P.Dot = Dot
local function Text(parent, font, words, point, x, color)
	local t = parent:CreateFontString(nil, "OVERLAY", font)
	t:SetPoint(point, parent, point, x or 0, 0)
	t:SetText(words or "")
	t:SetWordWrap(false)
	if color then t:SetTextColor(color[1], color[2], color[3]) end
	return t
end
P.Text = Text
local function Box(parent, y, h, x, w)
	local box = CreateFrame("Frame", nil, parent)
	box:SetPoint("TOPLEFT", parent, "TOPLEFT", x or 0, -y)
	box:SetSize(w or WIDTH, h)
	ns.RoundBox(box, LOOK.RAISED, BOX_EDGE, 8)
	return box
end
P.Box = Box
-- A column in a box: a place only. (One box round both, the user 2026-12-25: the window's see-through, and the
-- world showed in the gaps between boxes as "weird squares".)
local function Column(box, y, h, x, w)
	local column = CreateFrame("Frame", nil, box)
	column:SetPoint("TOPLEFT", box, "TOPLEFT", x, -y)
	column:SetSize(w, h)
	return column
end
P.Column = Column
-- A heading over a column.
function P.Title(parent, x, words)
	local t = parent:CreateFontString(nil, "OVERLAY", VALUE_FONT)
	t:SetPoint("LEFT", parent, "TOPLEFT", x + 14, -(TITLE_H / 2 + 2))
	t:SetText(words)
	t:SetTextColor(1, 0.82, 0)
	return t
end
-- The shared switch, its off look brighter: on this page only.
local function Switch(parent, onSet)
	local b = C.Switch(parent, onSet)
	local set = b.SetValue
	function b:SetValue(value)
		set(self, value)
		if not value then
			self.edge:SetVertexColor(0.56, 0.56, 0.58, 1)
			self.knob:SetVertexColor(0.78, 0.78, 0.8, 1)
		end
	end
	b:SetValue(b.value)
	return b
end
-- A row that opens something: name, a summary, maybe a switch, ">".
local function Line(box, i, h, name, onOpen, onSwitch)
	local row = CreateFrame("Button", nil, box)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * h)
	row:SetSize(box:GetWidth(), h)
	row.line = row:CreateTexture(nil, "ARTWORK")
	row.line:SetPoint("TOPLEFT", 14, 0)
	row.line:SetPoint("TOPRIGHT", -12, 0)
	row.line:SetHeight(1)
	row.line:SetColorTexture(1, 1, 1, 0.07)
	row.line:SetShown(i > 1)
	row.name = Text(row, NAME_FONT, name, "LEFT", 14)
	row.arrow = Text(row, VALUE_FONT, ">", "RIGHT", -12, LOOK.SOFT)
	row:SetScript("OnEnter", function(self)
		self.name:SetTextColor(1, 0.82, 0)
		if self.onHover then self.onHover(true) end
	end)
	row:SetScript("OnLeave", function(self)
		self.name:SetTextColor(1, 1, 1)
		if self.onHover then self.onHover(false) end
	end)
	row:SetScript("OnClick", onOpen)
	if onSwitch then
		row.switch = Switch(row, onSwitch)
		row.switch:SetPoint("RIGHT", -30, 0)
		row.switch:HookScript("OnEnter", function() if row.onHover then row.onHover(true) end end)
		row.switch:HookScript("OnLeave", function() if row.onHover then row.onHover(false) end end)
	end
	row.sum = Text(row, VALUE_FONT, "", "RIGHT", onSwitch and -74 or -30, BRIGHT)
	-- (dots: after its words, up to two colors.)
	row.dots = {}
	function row:SetSummary(words, colors)
		local x = onSwitch and -74 or -30
		for n = 2, 1, -1 do
			local color = colors and colors[n]
			local dot = self.dots[n]
			if color and not dot then
				dot = Dot(self, 12)
				self.dots[n] = dot
			end
			if dot then dot:SetShown(color and true or false) end
			if color then
				dot:SetVertexColor(color[1], color[2], color[3])
				dot:ClearAllPoints()
				dot:SetPoint("RIGHT", x, 0)
				x = x - 16
			end
		end
		self.sum:ClearAllPoints()
		x = x - (x ~= (onSwitch and -74 or -30) and 2 or 0)
		self.sum:SetPoint("RIGHT", x, 0)
		-- (Too long beside its name, as some languages': smaller letters, then cut with "...".)
		local room = math.max(1, self:GetWidth() + x - 14 - self.name:GetStringWidth() - 8)
		local function Letters(font)
			self.sum:SetFontObject(font)
			self.sum:SetTextColor(BRIGHT[1], BRIGHT[2], BRIGHT[3])
			self.sumFont = font
		end
		if self.sumFont then Letters(VALUE_FONT) self.sum:SetWidth(0) self.sumFont = nil end
		self.sum:SetText(words or "")
		if self.sum:GetStringWidth() > room then
			Letters(WORD_FONT)
			if self.sum:GetStringWidth() > room then self.sum:SetWidth(room) end
		end
	end
	return row
end
P.Line = Line
-- The bar over an opened page: "<" and its name (Back), then a picker and a switch at the right.
local function Head(frame, onBack)
	local head = CreateFrame("Frame", nil, frame)
	head:SetPoint("TOPLEFT")
	head:SetSize(WIDTH, HEAD - 2)
	local back = CreateFrame("Button", nil, head)
	back:SetPoint("LEFT")
	back:SetHeight(HEAD - 2)
	head.arrow = Text(back, "GameFontNormalLarge", "<", "LEFT", 4)
	head.title = Text(back, "GameFontHighlightHuge", "", "LEFT", 20)
	back:SetScript("OnClick", onBack)
	back:SetScript("OnEnter", function() head.title:SetTextColor(1, 0.82, 0) end)
	back:SetScript("OnLeave", function() head.title:SetTextColor(1, 1, 1) end)
	head.back = back
	head.switch = Switch(head, function(on) if head.onSwitch then head.onSwitch(on) end end)
	head.switch:SetPoint("RIGHT", -14, 0)
	head.note = Text(head, WORD_FONT, "", "RIGHT", -54, BRIGHT)
	function head:Set(title, on, note)
		self.title:SetText(title)
		back:SetWidth(24 + self.title:GetStringWidth())
		self.switch:SetShown(on ~= nil)
		if on ~= nil then self.switch:SetValue(on) end
		self.note:SetText(note or "")
	end
	return head
end
P.Head = Head
-- A quiet list: the value's name and a small arrow, no box.
local function Picker(parent, onOpen, font)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(80, 22)
	b.words = Text(b, font or VALUE_FONT, "", "RIGHT", -16, LOOK.SOFT)
	b.arrow = C.DownArrow(b)
	b.arrow:SetPoint("RIGHT", 0, -1)
	b:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
	b:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
	b:SetScript("OnClick", onOpen)
	function b:SetWords(words)
		self.words:SetText(words)
		self:SetWidth(math.max(40, math.min(330, self.words:GetStringWidth() + 20)))
	end
	return b
end
P.Picker = Picker

-- One segment bar: a dark well, the picked one raised.
local WELL, PICKED = { 0.06, 0.06, 0.07 }, { 0.23, 0.23, 0.25 }
local CLEAR = { 0, 0, 0, 0 }
local function Segments(parent, onPick)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetHeight(26)
	ns.RoundBox(bar, WELL, WELL, 7)
	bar.buttons = {}
	function bar:SetOptions(options, value)
		local x = 2
		for i, option in ipairs(options) do
			local b = self.buttons[i]
			if not b then
				b = CreateFrame("Button", nil, self)
				b:SetHeight(22)
				b.words = Text(b, WORD_FONT, "", "CENTER", 0)
				b:SetScript("OnEnter", function(btn) if not btn.on then btn.words:SetTextColor(1, 0.82, 0) end end)
				b:SetScript("OnLeave", function(btn) btn:Paint() end)
				b:SetScript("OnClick", function(btn) onPick(btn.value) end)
				function b.Paint(btn)
					local tone = btn.on and 1 or 0.7
					btn.words:SetTextColor(tone, tone, tone)
					ns.RoundBox(btn, btn.on and PICKED or CLEAR, btn.on and PICKED or CLEAR, 6)
				end
				self.buttons[i] = b
			end
			b.value = option[1]
			b.on = Same(option[1], value) and value ~= nil
			b.words:SetText(option[2])
			b:SetWidth(b.words:GetStringWidth() + 24)
			b:ClearAllPoints()
			b:SetPoint("LEFT", x, 0)
			x = x + b:GetWidth() + 2
			b:Paint()
			b:Show()
		end
		for i = #options + 1, #self.buttons do self.buttons[i]:Hide() end
		self:SetWidth(x)
	end
	return bar
end

-- The color dots: the leads (none, the game's, class), the palette, then one more for any other color.
local function Swatches(parent, onPick)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetHeight(24)
	bar.dots = {}
	local function One(i)
		local b = bar.dots[i]
		if b then return b end
		b = CreateFrame("Button", nil, bar)
		b:SetSize(24, 24)
		b.ring = Dot(b, 22, "BACKGROUND")
		b.ring:SetPoint("CENTER")
		b.hole = Dot(b, 19, "BORDER")
		b.hole:SetPoint("CENTER")
		b.hole:SetVertexColor(LOOK.RAISED[1], LOOK.RAISED[2], LOOK.RAISED[3])
		b.color = Dot(b, 15)
		b.color:SetPoint("CENTER")
		b.word = Text(b, WORD_FONT, "", "CENTER", 0, LOOK.SOFT)
		b:SetScript("OnEnter", function(self)
			if not self.on then self.ring:SetVertexColor(0.5, 0.5, 0.52) self.ring:Show() self.hole:Show() end
			if self.tip then
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:SetText(self.tip)
				GameTooltip:Show()
			end
		end)
		b:SetScript("OnLeave", function(self) self:Paint() GameTooltip:Hide() end)
		b:SetScript("OnClick", function(self)
			if not self.more then return onPick(self.value) end
			local now = self.value or { 1, 1, 1 }
			ns.OpenColorPicker(now[1], now[2], now[3], function(r, g, b1) onPick({ r, g, b1 }) end)
		end)
		function b:Paint()
			self.ring:SetVertexColor(1, 0.82, 0)
			self.ring:SetShown(self.on)
			self.hole:SetShown(self.on)
		end
		bar.dots[i] = b
		return b
	end
	function bar:SetValue(row, value)
		local n, found = 0, false
		local function Put(v, color, tip, word, more)
			n = n + 1
			local b = One(n)
			b.value, b.tip, b.more = v, tip, more
			b.on = false
			if more then
				b.on = value ~= nil and not found
			elseif type(v) == "table" then
				b.on = type(value) == "table" and math.abs(v[1] - value[1]) + math.abs(v[2] - value[2]) + math.abs(v[3] - value[3]) < 0.02
			else
				b.on = v == value
			end
			found = found or b.on
			b.color:SetShown(color ~= nil)
			if color then b.color:SetVertexColor(color[1], color[2], color[3]) end
			b.word:SetText(word or "")
			b:SetPoint("LEFT", (n - 1) * 25, 0)
			b:Paint()
		end
		for _, lead in ipairs(row.lead or {}) do
			if lead == "none" then
				Put("none", nil, L["None"], "–")
			else
				Put(lead, row.leadColor and row.leadColor(lead), lead == "class" and L["Class"] or L["Default"])
			end
		end
		for _, color in ipairs(PALETTE) do Put(color, color) end
		local other = type(value) == "table" and not found and value or nil
		Put(other, other, L["Another color"], not other and "+" or nil, true)
		self:SetWidth(n * 25)
	end
	return bar
end

-- A page's rows: made once, each knowing how to show its setting and which plates it's for.
local function RowScope(row) return row.all and "all" or P.scope end
local function RowNow(row, scope)
	if row.now then return row.now() end
	if row.quick then return QuickState(scope, row.quick) end
	return Now(scope, row.id)
end
P.RowNow = RowNow
local function RowWrites(row, scope, value)
	if row.writes then return row.writes(value) end
	if row.quick then return QuickWrites(scope, row.quick, value) end
	if row.follow then
		-- (Cast bar height: its icon and spell name with it, as Quick's.)
		return Retarget(scope, ns.PlateQuickFor(scope, ns.PlateQuickCastHeight, value))
	end
	return { { At(scope, row.id), value } }
end
local function RowOwn(row, scope)
	if scope == "all" or row.t == "nav" then return false end
	if row.t == "place" then
		return At(scope, "layout:" .. row.part .. ".x").own() or At(scope, "layout:" .. row.part .. ".y").own()
	end
	if row.quick then
		for _, w in ipairs(QuickWrites(scope, row.quick, RowNow(row, scope)) or {}) do
			if type(w[1]) == "table" and w[1].own and w[1].own() then return true end
		end
		return false
	end
	for _, id in ipairs(row.ids or {}) do if At(scope, id).own() then return true end end
	return row.id and At(scope, row.id).own() or false
end
-- (A kind's row back to All plates'.)
local function Follow(row, scope)
	local writes = {}
	local function Add(id)
		local value = At("all", id).get()
		if value == nil then value = At("all", id).default end
		writes[#writes + 1] = { At(scope, id), value }
	end
	if row.t == "place" then
		Add("layout:" .. row.part .. ".x")
		Add("layout:" .. row.part .. ".y")
	elseif row.quick then
		for _, w in ipairs(QuickWrites(scope, row.quick, RowNow(row, scope))) do
			if type(w[1]) == "table" and w[1].own and w[1].own() then Add(w[1].id) end
		end
	else
		for _, id in ipairs(row.ids or { row.id }) do Add(id) end
	end
	Write(L[row.l] .. " > " .. L["All plates"], writes)
end
local function Words(row, value)
	if type(value) == "number" and row.scale then return math.floor(value * row.scale + 0.5) .. " %" end
	if type(value) == "boolean" or row.t == "sw" then
		return (value == row.yes and value ~= nil) and L["On"] or L["Off"]
	end
	return type(value) == "table" and "" or tostring(value)
end
local function Pick(row, value)
	Write(L[row.l] .. " > " .. Words(row, value), RowWrites(row, RowScope(row), value))
end
-- (A slider dragged: the plate on the stage follows, nothing else, and the setting's put back before the
-- change is made as one step.)
local held
local function Slid(row, value)
	local scope = RowScope(row)
	if held then
		for i = #held, 1, -1 do held[i][1].set(held[i][2]) end
		held = nil
	end
	if value ~= nil then
		held = {}
		for _, w in ipairs(RowWrites(row, scope, value)) do
			if type(w[1]) == "table" then
				held[#held + 1] = { w[1], w[1].get() }
				w[1].set(w[2])
			end
		end
	end
	P.DrawStage()
end

local MakeControl = {}
function MakeControl.slide(frame, row)
	local s = C.Slider(frame, 300, { min = row.min, max = row.max, step = row.step, scale = row.scale, unit = row.unit },
		function(value) Pick(row, row.step and math.floor(value / row.step + 0.5) * row.step or value) end,
		function(value) Slid(row, value) end)
	s.edit:SetFontObject(WORD_FONT)
	return s, function(value, scope) s:SetValue(value, At(scope, row.id).default) end
end
function MakeControl.seg(frame, row)
	local bar = Segments(frame, function(value)
		if row.onPick and row.onPick(value) then return end
		Pick(row, value)
	end)
	return bar, function(value)
		local options = row.options()
		-- (A value the row doesn't offer, set elsewhere: shown as its own, picked.)
		if row.lone and value == row.lone then options[#options + 1] = { row.lone, L[row.loneName] } end
		bar:SetOptions(options, value)
	end
end
function MakeControl.sw(frame, row)
	local s = Switch(frame, function(on)
		if on then Pick(row, row.yes) else Pick(row, row.no) end
	end)
	return s, function(value) s:SetValue(value == row.yes and value ~= nil) end
end
function MakeControl.sel(frame, row)
	local picker
	local function List()
		local list = {}
		if row.first then
			local value, text = row.first()
			list[1] = { value = value, text = text }
		end
		for _, option in ipairs(row.options()) do
			local value = option.value
			if value == nil then value = option[1] end
			list[#list + 1] = { value = value, text = option.text or option[2], texture = option.texture, atlas = option.atlas,
				font = option.font, color = option.color, tint = option.tint }
		end
		return list
	end
	local function Value()
		return RowNow(row, RowScope(row))
	end
	picker = Picker(frame, function(self)
		C.OpenList(self, List(), Value(), function(value)
			local words
			for _, option in ipairs(List()) do if option.value == value then words = option.text end end
			Write(L[row.l] .. " > " .. (words or ""), RowWrites(row, RowScope(row), value))
		end)
	end)
	return picker, function()
		local now, words = Value(), nil
		for _, option in ipairs(List()) do if Same(option.value, now) then words = option.text end end
		picker:SetWords(words or tostring(now or L["Default"]))
	end
end
function MakeControl.col(frame, row)
	local bar = Swatches(frame, function(value) Pick(row, value) end)
	return bar, function(value) bar:SetValue(row, value) end
end
function MakeControl.nav(frame, row)
	local arrow = Text(frame, VALUE_FONT, ">", "RIGHT", -12, LOOK.SOFT)
	local sum = Text(frame, VALUE_FONT, "", "RIGHT", -30, BRIGHT)
	return arrow, function() sum:SetText(row.sum and row.sum() or "") end
end
-- Position: its two numbers, and ">" to what it hangs on.
function MakeControl.place(frame, row)
	local host = CreateFrame("Frame", nil, frame)
	host:SetSize(170, 24)
	local boxes = {}
	for i, axis in ipairs({ "y", "x" }) do
		local id = "layout:" .. row.part .. "." .. axis
		local edit = CreateFrame("EditBox", nil, host)
		edit:SetSize(46, 20)
		edit:SetPoint("RIGHT", -18 - (i - 1) * 72, 0)
		edit:SetAutoFocus(false)
		edit:SetFontObject(WORD_FONT)
		edit:SetJustifyH("CENTER")
		edit:SetMaxLetters(5)
		ns.RoundBox(edit, WELL, LOOK.EDGE, 5)
		local name = Text(host, WORD_FONT, axis:upper(), "RIGHT", -70 - (i - 1) * 72, LOOK.SOFT)
		edit.name = name
		local range = ns.PLATE_LAYOUT_RANGE and ns.PLATE_LAYOUT_RANGE[axis] or 150
		edit:SetScript("OnEnterPressed", function(self)
			local n = tonumber((self:GetText() or ""):match("%-?%d+"))
			self:ClearFocus()
			if n then
				Write(L[row.l] .. " > " .. n, { { At(P.scope, id), math.max(-range, math.min(range, n)) } })
			else
				P.Draw()
			end
		end)
		edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() P.Draw() end)
		boxes[axis] = edit
	end
	Text(host, VALUE_FONT, ">", "RIGHT", 2, LOOK.SOFT)
	return host, function(_, scope)
		for axis, edit in pairs(boxes) do
			if not edit:HasFocus() then
				edit:SetText(tostring(math.floor((Now(scope, "layout:" .. row.part .. "." .. axis) or 0) + 0.5)))
			end
		end
	end
end
-- One of the Style Studio's own settings (the Position page's), drawn as this page's rows are.
function MakeControl.prop(frame, row)
	local prop, f = row.prop, row.frame
	local function Key() return Studio.KeyOf(prop, P.scope) end
	local function Value()
		local key = Key()
		local value = Studio.Get(key)
		if value == nil then value = Studio.DefaultOf(prop, key) end
		return value
	end
	local function Set(value)
		Studio.Set(f, prop, P.scope, value)
		P.Draw()
	end
	if prop.kind == "slider" then
		local s = C.Slider(frame, 300, prop, Set)
		s.edit:SetFontObject(WORD_FONT)
		return s, function() s:SetValue(Value(), Studio.DefaultOf(prop, Key())) end
	elseif prop.kind == "switch" or prop.kind == "toggle" then
		local s = Switch(frame, Set)
		return s, function() s:SetValue(Value()) end
	end
	local function List()
		local list = {}
		for _, option in ipairs(type(prop.options) == "function" and prop.options(P.scope) or prop.options or {}) do
			local value = option.value
			if value == nil then value = option[1] end
			list[#list + 1] = { value = value, text = option.text or option[2] }
		end
		return list
	end
	local picker = Picker(frame, function(self) C.OpenList(self, List(), Value(), Set) end)
	return picker, function()
		local now, words = Value(), nil
		for _, option in ipairs(List()) do if Same(option.value, now) then words = option.text end end
		picker:SetWords(words or tostring(now))
	end
end

-- A page of rows. rows: the list; onOpen(row): a nav row or Position clicked; hover(row, on).
function P.RowBox(parent, y, rows, onOpen, hover)
	local box = Box(parent, y, ROW_H)
	local made = {}
	for i, row in ipairs(rows) do
		local clicks = row.t == "nav" or row.t == "place"
		local frame = CreateFrame(clicks and "Button" or "Frame", nil, box)
		frame:SetSize(WIDTH, ROW_H)
		frame.line = frame:CreateTexture(nil, "ARTWORK")
		frame.line:SetPoint("TOPLEFT", 14, 0)
		frame.line:SetPoint("TOPRIGHT", -12, 0)
		frame.line:SetHeight(1)
		frame.line:SetColorTexture(1, 1, 1, 0.07)
		frame.name = Text(frame, NAME_FONT, L[row.l], "LEFT", 14)
		frame.row = row
		local control, Show = MakeControl[row.t](frame, row)
		if row.t ~= "nav" then control:SetPoint("RIGHT", -12, 0) end
		frame.control, frame.Show1 = control, Show
		-- (Only this kind's: a gold dot, clicked it follows All plates again.)
		local own = CreateFrame("Button", nil, frame)
		own:SetSize(14, 20)
		own:SetPoint("LEFT", 0, 0)
		Dot(own, 7):SetPoint("CENTER")
		select(1, own:GetRegions()):SetVertexColor(1, 0.82, 0)
		own:SetScript("OnClick", function() Follow(row, RowScope(row)) end)
		C.Tip(own, L["Only this kind's. Click for All plates'."])
		own:Hide()
		frame.own = own
		if clicks then
			frame:SetScript("OnClick", function() onOpen(row) end)
			frame:SetScript("OnEnter", function(self) self.name:SetTextColor(1, 0.82, 0) end)
			frame:SetScript("OnLeave", function(self) self.name:SetTextColor(1, 1, 1) end)
		elseif hover then
			frame:SetScript("OnEnter", function() hover(row) end)
			if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(false) end
		end
		made[i] = frame
	end
	box.rows = made
	function box:Refresh(dim)
		local n = 0
		for _, frame in ipairs(made) do
			local row = frame.row
			local show = (not row.has or row.has()) and not (row.all and P.scope ~= "all" and not P.allOnly)
				and not (row.raw and row.prop.shown and not row.prop.shown(DB(), P.scope))
			if show and row.raw and row.prop.test and not row.prop.test(DB(), P.scope) then show = false end
			frame:SetShown(show)
			if show then
				n = n + 1
				frame:ClearAllPoints()
				frame:SetPoint("TOPLEFT", 0, -(n - 1) * ROW_H)
				frame.line:SetShown(n > 1)
				local scope = RowScope(row)
				local value
				if not row.raw and row.t ~= "nav" and row.t ~= "place" then value = RowNow(row, scope) end
				frame.Show1(value, scope)
				frame.own:SetShown(not row.raw and RowOwn(row, scope))
				local off = dim or Blocked(row.id and SwitchOf(row.id) or row.quick and "plateLayout")
				frame:SetAlpha(off and 0.4 or 1)
				if not frame.shield then
					frame.shield = CreateFrame("Button", nil, frame) -- (grey: its control can't be clicked)
					frame.shield:SetAllPoints()
					frame.shield:SetFrameLevel(frame:GetFrameLevel() + 30)
				end
				frame.shield:SetShown(off and true or false)
			end
		end
		self:SetHeight(math.max(1, n) * ROW_H)
		self:SetShown(n > 0)
		return n
	end
	return box
end

-- The stage -------------------------------------------------------------------------------------------
local SAMPLE_OF = { all = 1, hostile = 1, neutral = 2, friendly = 3, player = 4 }
local KIND_SAMPLE = { hostileNpcs = 1, neutralNpcs = 2, friendlyNpcs = 3, enemyPlayers = 4, friendlyPlayers = 5 }
local PART_STATE = { buffs = "buffs", crowd = "crowd", marker = "marker", elite = "elite", castShield = "locked",
	softTarget = "quest" }
local SCOPES = { { "all", "All plates" }, { "hostile", "Enemies" }, { "neutral", "Neutral" }, { "friendly", "Friendly NPCs" },
	{ "player", "Players" } }
-- What the plate shows now: the opened part (or the one pointed at), a color row's unit or cast, Smart's line.
local function StageWants()
	local states = { casting = true, debuffs = true }
	local part = P.see or P.view.t == "part" and P.view.part
	local sample = P.picked or SAMPLE_OF[P.scope]
	if part and PART_STATE[part] then
		states[PART_STATE[part]] = true
		if part == "castShield" then states.casting = nil end
	end
	-- (The class icon: on players' plates only, friends' when only they have it.)
	if part == "classIcon" and sample < 4 then sample = QuickState("all", "classIcon") == "friends" and 5 or 4 end
	local row = P.pointed
	if row and row.sample then sample = KIND_SAMPLE[row.sample] or sample end
	if row and row.state then
		states.casting, states.locked = nil, nil
		states[row.state] = true
	end
	local kind, alpha = "others", 1
	if P.view.t == "smart" and P.SmartEffect then
		kind, alpha = P.SmartEffect(states)
		states.debuffs = nil
	end
	return states, sample, kind or "others", alpha or 1
end
local drag
function P.DrawStage()
	local holder = P.holder
	if not (holder and holder:IsVisible()) then return end
	if not drag then
		local states, sample, kind, alpha = StageWants()
		holder.states, holder.sample, holder.kind = states, sample, kind
		ns.PlatePreviewFit(holder, WIDTH, STAGE, 14)
		if holder.gamePlate then holder.gamePlate:SetAlpha(alpha) end
	end
	P.picker.Update()
	-- (A part pointed at in the Parts list: its outline, as the picked one's.)
	if P.unit then
		P.unit:SetWords(L[holder.SampleKind()])
		for _, b in ipairs({ P.unit, P.undo }) do b:SetFrameLevel(math.min(9900, P.overlay:GetFrameLevel() + 40)) end
		local last = Studio.CanUndo()
		P.undo:SetShown(last ~= nil and last:find(L[PAGE] .. " · ", 1, true) == 1)
	end
end
local function Outlined()
	local part = P.see or P.view.t == "part" and P.view.part
	part = part and UP[part] or part
	return part and part ~= "plate" and part or nil
end

local function CopyOf() return P.holder and P.holder.gamePlate and P.holder.gamePlate.gameCopy end
local function ScreenEdges(frame)
	local ok, l, r, eff = pcall(function() return frame:GetLeft(), frame:GetRight(), frame:GetEffectiveScale() end)
	if ok and type(l) == "number" and type(r) == "number" then return l * eff, r * eff end
end
local function PartFrame(copy, key)
	for _, part in ipairs(ns.PLATE_LAYOUT_PARTS) do
		if part.key == key then
			local at = copy
			for name in part.path:gmatch("[^.]+") do at = type(at) == "table" and at[name] or nil end
			return at
		end
	end
end
-- (Moving a part: Forever only, and not while Layout's switch is off over saved places.)
local function CanMove() return Forever() and not Blocked("plateLayout") and DB().handlePlateStyle ~= false end
local function Clamp(v, most) return math.max(-most, math.min(most, v)) end
local function MovePart(key, x, y)
	local X, Y = At(P.scope, "layout:" .. key .. ".x"), At(P.scope, "layout:" .. key .. ".y")
	X.set(x)
	Y.set(y)
end
-- The mouse down on a part, moved 4 or more: it follows, snapped to the bar's ends and middle, clamped, and to
-- the game's place within 3. Let go: one Undo step. Not moved: a click, which opens it.
local function DragStart(key)
	local x, y = GetCursorPosition()
	local X, Y = Now(P.scope, "layout:" .. key .. ".x") or 0, Now(P.scope, "layout:" .. key .. ".y") or 0
	drag = { key = key, x = x, y = y, px = X, py = Y, nx = X, ny = Y }
	if not CanMove() then return end
	local copy = CopyOf()
	if not copy then return end
	drag.left, drag.right = ScreenEdges(PartFrame(copy, key) or copy)
	drag.barLeft, drag.barRight = ScreenEdges(copy.HealthBarsContainer)
	local range = ns.PLATE_LAYOUT_RANGE or { x = 250, y = 150 }
	ns.SetOnUpdate(P.overlay, function()
		local now = CopyOf()
		if not (drag and now) then return end
		local cx, cy = GetCursorPosition()
		if not drag.on then
			local eff = P.overlay:GetEffectiveScale()
			if math.abs(cx - drag.x) + math.abs(cy - drag.y) < 4 * eff then return end
			if P.view.t ~= "part" or P.view.part ~= key then
				local keep = drag
				drag = nil
				P.OpenPart(key)
				drag = keep
			end
			drag.on = true
		end
		local move, scale = cx - drag.x, now:GetEffectiveScale()
		if key ~= "health" and drag.left and drag.barLeft and ns.PlateLayoutSnap then
			move = ns.PlateLayoutSnap(move, drag.left, drag.right, drag.barLeft, drag.barRight, 4)
		end
		local nx, ny = Clamp(drag.px + move / scale, range.x), Clamp(drag.py + (cy - drag.y) / scale, range.y)
		if math.abs(nx) < 3 then nx = 0 end
		if math.abs(ny) < 3 then ny = 0 end
		nx, ny = math.floor(nx + 0.5), math.floor(ny + 0.5)
		if nx == drag.nx and ny == drag.ny then return end
		drag.nx, drag.ny = nx, ny
		MovePart(key, nx, ny)
		local kind = P.scope == "all" and ns.SAMPLE_TYPES[P.holder.SampleKind()] or P.scope
		ns.PlateLayoutApply(P.holder.gamePlate, ns.PlateLayoutFor(kind) or false)
		P.picker.Update()
	end)
end
local function DragEnd(key)
	local was = drag
	drag = nil
	P.overlay:SetScript("OnUpdate", nil)
	if not was then return end
	if not was.on then return P.OpenPart(key) end
	MovePart(was.key, was.px, was.py)
	Write(L[LABEL[was.key]] .. " > " .. L["Moved"], { { At(P.scope, "layout:" .. was.key .. ".x"), was.nx },
		{ At(P.scope, "layout:" .. was.key .. ".y"), was.ny } })
end

-- The arrow keys move the opened part while the mouse is over the plate (Shift: 5); Escape goes back. Every
-- other key goes on to the game. The keyboard's let go as a fight starts (just before the game locks it) and
-- taken again after; a key kept (an arrow's) holds back only itself: the next frame passes keys on again.
local NUDGE = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }
local function KeysOff()
	if InCombatLockdown() or not P.keys then return end
	pcall(P.keys.SetScript, P.keys, "OnKeyDown", nil)
	pcall(P.keys.EnableKeyboard, P.keys, false)
end
local function PassOn()
	if P.keys and not InCombatLockdown() then P.keys:SetPropagateKeyboardInput(true) end
end
local function Keep(self)
	self:SetPropagateKeyboardInput(false)
	C_Timer.After(0, PassOn)
end
local function OnKey(self, key)
	if InCombatLockdown() then return end
	local step = NUDGE[key]
	if key == "ESCAPE" and P.view.t ~= "home" and not C.ListShown() then
		Keep(self)
		return P.Back()
	elseif step and P.view.t == "part" and P.view.part and ROWS[P.view.part] and not FIXED[P.view.part] and CanMove()
		and P.stage:IsMouseOver() then
		Keep(self)
		local by, part = IsShiftKeyDown() and 5 or 1, P.view.part
		local range = ns.PLATE_LAYOUT_RANGE or { x = 250, y = 150 }
		local x = Clamp((Now(P.scope, "layout:" .. part .. ".x") or 0) + step[1] * by, range.x)
		local y = Clamp((Now(P.scope, "layout:" .. part .. ".y") or 0) + step[2] * by, range.y)
		return Write(L[LABEL[part]] .. " > " .. L["Moved"], { { At(P.scope, "layout:" .. part .. ".x"), x },
			{ At(P.scope, "layout:" .. part .. ".y"), y } })
	end
	self:SetPropagateKeyboardInput(true)
end
local function KeysOn()
	if InCombatLockdown() or not (P.keys and P.keys.SetPropagateKeyboardInput) then return end
	P.keys:SetPropagateKeyboardInput(true)
	P.keys:SetScript("OnKeyDown", OnKey)
	P.keys:EnableKeyboard(true)
end

-- Going round -----------------------------------------------------------------------------------------
local function Go(view)
	C.CloseList()
	P.view, P.see, P.pointed = view, nil, nil
	if view.t == "home" or view.t == "parts" or view.t == "theme" or view.t == "smart" then
		P.scope, P.picked = "all", nil
	end
	if view.t == "home" then KeysOff() else KeysOn() end
	P.Draw()
end
P.Go = Go
function P.Home() Go({ t = "home" }) end
function P.OpenPart(part, more, via)
	if FIXED[part] then P.scope = "all" end
	Go({ t = "part", part = part, more = more, via = via or P.view.t == "parts" and "parts" or P.view.via })
end
function P.Back()
	local view = P.view
	if view.place then return P.OpenPart(view.part, view.more, view.via) end
	if view.t == "part" and view.more then return P.OpenPart(view.part, nil, view.via) end
	if view.t == "part" and UP[view.part] then return P.OpenPart(UP[view.part], (view.part == "simple" or view.part == "castGlow") or nil, view.via) end
	if view.t == "part" and view.via == "parts" then return Go({ t = "parts" }) end
	P.Home()
end

-- The pages under the plate ---------------------------------------------------------------------------
local function NewPage(key)
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	page.searchSkip = key ~= "home" -- (the stands say them, with their part's name: MakeStands)
	P.pages[key] = page
	return page
end
P.NewPage = NewPage
local MAKE = {}
P.MAKE = MAKE
function MAKE.home()
	local page = NewPage("home")
	page.panel = Box(page, 0, TITLE_H + 7 * PART_H + 2)
	page.titles = { P.Title(page.panel, 0, L["Look"]) }
	local one = Column(page.panel, TITLE_H, 3 * PART_H, 0, COL_W)
	local theme = Line(one, 1, PART_H, L["Theme"], function() Go({ t = "theme" }) end)
	Line(one, 2, PART_H, L["Parts"], function() Go({ t = "parts" }) end)
	local size = Line(one, 3, PART_H, L["Size and spacing"], function() P.OpenPart("plate") end)
	page.theme, page.size = theme, size
	local Smart = P.MakeSmartHome(page)
	function page:Refresh()
		theme:SetSummary(P.ThemeName and P.ThemeName() or "")
		local n = DB().plateGameSize
		size:SetSummary(({ L["Small"], L["Medium"], L["Large"], L["Extra large"], L["Huge"] })[n] or L["Default"])
		Smart()
	end
	return page
end
function MAKE.parts()
	local page = NewPage("parts")
	page.head = Head(page, P.Back)
	page.lines = {}
	local panel, most = Box(page, HEAD, PART_H), 1
	for side, list in ipairs({ P.LEFT, P.RIGHT }) do
		local shown = {}
		for _, part in ipairs(list) do
			local has = part ~= "level" or Forever()
			if has and not HasSwitch(part) then has = Forever() end
			if has then shown[#shown + 1] = part end
		end
		most = math.max(most, #shown)
		panel:SetHeight(most * PART_H)
		local box = Column(panel, 0, #shown * PART_H, (side - 1) * COL_X, COL_W)
		for i, part in ipairs(shown) do
			local row = Line(box, i, PART_H, L[LABEL[part]], function() P.OpenPart(part, nil, "parts") end,
				HasSwitch(part) and function() TurnPart(part, "all") end or nil)
			row.onHover = function(on)
				if on then P.see = part elseif P.see == part then P.see = nil end
				P.DrawStage()
			end
			page.lines[part] = row
		end
	end
	function page:Refresh()
		local over = OversOn()
		if over then
			self.head:Set(L["Parts"])
		else
			-- (The Style hub's Overrides are off: these switches would do nothing.)
			self.head:Set(L["Parts"], false, L["Overrides"])
			self.head.onSwitch = function() Write(L["Overrides"], { { "styleOverrides", true } }) end
		end
		local cast = PartOn("cast", "all")
		for part, row in pairs(self.lines) do
			local live = (over or not SHOWN[part]) and (cast or not CAST_PART[part])
			if row.switch then
				row.switch:SetValue(PartOn(part, "all"))
				row.switch:SetEnabled(live and not (CAST_PART[part] and Blocked("plateCastStyle")))
			end
			row:SetAlpha((cast or not CAST_PART[part]) and 1 or 0.4)
			row:EnableMouse(cast or not CAST_PART[part])
		end
	end
	return page
end
local function PartOpen(row)
	if row.t == "place" then
		return Go({ t = "part", part = P.view.part, more = P.view.more, via = P.view.via, place = true })
	end
	if row.to == "more" then return P.OpenPart(P.view.part, true) end
	P.OpenPart(row.to)
end
local function MakePart(part, more, place)
	local page = NewPage(part .. (place and ".place" or more and ".more" or ""))
	page.head = Head(page, P.Back)
	local head = page.head
	local rows = {}
	if place then
		rows = PlacePage(part)
	else
		for _, row in ipairs(ROWS[part][more and 2 or 1] or {}) do rows[#rows + 1] = row end
		if not more and ROWS[part][2] then rows[#rows + 1] = Nav("more", "More") end
	end
	page.box = P.RowBox(page, HEAD, rows, PartOpen, function(row)
		if (row.sample or row.state) and P.pointed ~= row then
			P.pointed = row
			P.DrawStage()
		end
	end)
	local fixed = FIXED[part]
	if not fixed then
		page.kind = Picker(head, function(self)
			local list = {}
			for i, scope in ipairs(SCOPES) do list[i] = { value = scope[1], text = L[scope[2]] } end
			C.OpenList(self, list, P.scope, function(value)
				P.scope, P.picked, P.pointed = value, nil, nil
				P.Draw()
			end)
		end)
	end
	function page:Refresh()
		P.allOnly = fixed
		local title = L[LABEL[part]]
		if place then title = title .. ", " .. L["Position"]:lower() elseif more then title = title .. ", " .. L["More"]:lower() end
		-- (Its settings' own switch off: that one in the head, in the part's place.)
		local off
		for _, row in ipairs(rows) do
			local switch = row.raw and "plateLayout" or row.id and SwitchOf(row.id) or row.quick and Forever() and "plateLayout"
			if Blocked(switch) then off = off or switch end
		end
		local on = nil
		if off then
			head:Set(title, false, L[SWITCH_NAME[off]])
			head.onSwitch = function() Write(L[SWITCH_NAME[off]], { { off, true } }) end
		elseif not fixed and HasSwitch(part) then
			on = PartOn(part, P.scope)
			head:Set(title, on)
			head.onSwitch = function() TurnPart(part, P.scope) end
			head.switch:SetEnabled(CAST_PART[part] ~= nil or OversOn())
		else
			head:Set(title)
		end
		if self.kind then
			self.kind:SetShown(not off)
			for _, scope in ipairs(SCOPES) do if scope[1] == P.scope then self.kind:SetWords(L[scope[2]]) end end
			self.kind:ClearAllPoints()
			self.kind:SetPoint("RIGHT", head.switch:IsShown() and -58 or -14, 0)
		end
		self.box:Refresh(on == false)
	end
	return page
end

local function PageFor(view)
	if view.t == "part" then
		local key = view.part .. (view.place and ".place" or view.more and ".more" or "")
		return P.pages[key] or MakePart(view.part, view.more, view.place)
	end
	local key = view.t == "smart" and "smart." .. view.line or view.t
	return P.pages[key] or MAKE[view.t](view)
end
-- Everything again: the plate, and the page that's up.
function P.Draw()
	if not (P.under and P.under:IsVisible()) then return end
	local page = PageFor(P.view)
	for _, each in pairs(P.pages) do if each ~= page then each:Hide() end end
	page:Show()
	P.DrawStage() -- (first: some rows are read off the plate as it is now)
	page:Refresh()
end

-- For the search: every setting by its part's name, made or not yet (a view's rows are made when it opens), each
-- opening its view and glowing on its row. One small frame each, made once with the page.
local function Stand(view, group, row)
	local f = CreateFrame("Frame", nil, P.stands)
	f:SetAllPoints(P.stage)
	f.searchAlways = true
	f.searchLabel = row and L[group] .. " > " .. L[row.l] or L[group]
	local field = row and row.id and At("all", row.id)
	f.settingKey = row and row.key or field and field.saved or nil
	function f.openSection()
		if P.under:IsVisible() then Go(CopyTable(view)) else P.next = CopyTable(view) end
		local page = P.pages[view.t == "smart" and "smart." .. view.line or view.part .. (view.more and ".more" or "")]
		for _, frame in ipairs(row and page and page.box and page.box.rows or {}) do
			if frame.row == row or frame.row.l == row.l then f:SetAllPoints(frame) end
		end
	end
	return f
end
P.Stand = Stand
local function MakeStands()
	P.stands = CreateFrame("Frame", nil, P.root)
	P.stands:SetAllPoints(P.stage)
	P.stands:EnableMouse(false)
	for part, pages in pairs(ROWS) do
		-- (The bar's colors under the word people type, before the rules' own: "nameplate color".)
		local stand = Stand({ t = "part", part = part }, part == "colors" and "Color" or LABEL[part])
		stand.searchFormerPage = part == "colors" or nil
		for i, list in ipairs(pages) do
			for _, row in ipairs(list) do
				if row.t ~= "nav" and (not row.has or row.has()) then
					Stand({ t = "part", part = part, more = i == 2 or nil }, LABEL[part], row)
				end
			end
		end
	end
	P.MakeSmartStands()
end

-- The page itself -------------------------------------------------------------------------------------
-- The pages it stands in for open here, each on what it was about (links, favorites, the last tab open).
local OLD = { ["Nameplate Quick"] = { t = "theme" }, ["Nameplate Layout"] = { t = "parts" }, ["Nameplate Auras"] = { t = "parts" },
	["Cast Bar Style"] = { t = "part", part = "cast" } }
function ns.PlateOldPage(page)
	local view = OLD[page]
	if not view then return page end
	if P.under and P.under:IsVisible() then Go(CopyTable(view)) else P.next = CopyTable(view) end
	return PAGE
end

function ns.CreatePlatePage(kit)
	local canvas, content = kit.CreateScrollPage()
	canvas:Hide()
	P.canvas, P.content, P.kit = canvas, content, kit
	content.fitTail = 0
	local title = kit.Label(content, "GameFontNormalLarge", L[PAGE])
	local tabs = ns.PageTabs(content, ns.ShowInTabs("plates"), ns.ShowInIndex("plates", PAGE))
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title, L["How every nameplate looks: its bar, its name and its parts."])
	local switch = kit.PageSwitch(content, "handlePlateStyle", L["Enable Page"],
		L["Turns the nameplates' look on or off, all of it."], intro, function()
			local f = Studio.frames.platequick
			if f and f.refresh then f.refresh() end
		end)
	ns.MockPageHeader(content, PAGE, title, intro, switch)
	local function MakeBody()
		local root = CreateFrame("Frame", nil, content)
		root:SetPoint("TOPLEFT", content.mockHead or tabs, "BOTTOMLEFT", P.rootX or 0, P.rootY or -15)
		root:SetSize(WIDTH, STAGE + GAP + 351) -- (room for its longest view: to the window's bottom, no scroll bar)
		P.root = root
		local stage = CreateFrame("Button", nil, root)
		stage:SetPoint("TOPLEFT")
		stage:SetSize(WIDTH, STAGE)
		if stage.SetClipsChildren then stage:SetClipsChildren(true) end
		ns.LookDStage(stage)
		stage:SetScript("OnClick", function() if P.view.t ~= "home" then P.Home() end end)
		P.stage = stage
		local holder = ns.MakePlateRowLookPreview(stage, WIDTH, "others", { oneList = true })
		holder:ClearAllPoints()
		holder:SetAllPoints(stage)
		holder.zoomSkip, holder.noAutoFit, holder.plainStage, holder.iconRows = true, true, true, true
		holder.lookD, holder.ownReserve, holder.ownGuides, holder.hideUnits = true, true, true, true
		holder.maxScale, holder.fitToHeight, holder.stageH = 2.4, true, STAGE
		for _, piece in ipairs({ holder.sceneButton, holder.unitDropdown, holder.stateDropdown }) do
			if piece then
				piece:Hide()
				piece:SetScript("OnShow", piece.Hide)
			end
		end
		holder:EnableMouse(false)
		holder.onStates = P.DrawStage
		holder.PickSample = function(i)
			P.picked, P.pointed = i, nil
			P.DrawStage()
		end
		P.holder = holder
		local overlay = CreateFrame("Frame", nil, holder)
		overlay:SetAllPoints(holder)
		overlay:SetFrameLevel(holder:GetFrameLevel() + 40)
		overlay:EnableMouse(false)
		P.overlay = overlay
		P.picker = ns.PlateStagePicker(holder, { parts = ns.PLATE_LAYOUT_PARTS, overlay = overlay, copyOf = CopyOf,
			selected = Outlined, tooltip = kit.Tooltip, onDown = DragStart, onUp = DragEnd })
		P.keys = CreateFrame("Frame", nil, root)
		P.keys:SetAllPoints(root)
		-- (Heard only while the page is up.)
		P.keys:SetScript("OnEvent", function(_, event)
			if event == "PLAYER_REGEN_DISABLED" then KeysOff() elseif P.view.t ~= "home" then KeysOn() end
		end)
		root:SetScript("OnShow", function()
			P.keys:RegisterEvent("PLAYER_REGEN_DISABLED")
			P.keys:RegisterEvent("PLAYER_REGEN_ENABLED")
		end)
		root:SetScript("OnHide", function()
			P.keys:UnregisterAllEvents()
			KeysOff()
		end)
		if root:IsVisible() then root:GetScript("OnShow")(root) end
		-- (Which unit the plate is, All plates' settings still: one small list in the corner.)
		P.unit = Picker(stage, function(self)
			local list = {}
			for i, name in ipairs({ "Hostile", "Neutral", "Friendly", "Enemy player", "Friendly player" }) do
				list[i] = { value = i, text = L[name] }
			end
			C.OpenList(self, list, holder.sample, function(i)
				holder.PickSample(i)
			end)
		end, "GameFontHighlightSmall") -- (the plate's corners stay quiet)
		P.unit:SetPoint("TOPRIGHT", -12, -8)
		-- (The last change made here taken back; there only while there is one.)
		P.undo = CreateFrame("Button", nil, stage)
		P.undo.words = Text(P.undo, "GameFontHighlightSmall", L["Undo"], "LEFT", 0, LOOK.SOFT)
		P.undo:SetSize(P.undo.words:GetStringWidth() + 8, 22)
		P.undo:SetPoint("TOPLEFT", 14, -8)
		P.undo:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
		P.undo:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
		P.undo:SetScript("OnClick", function() Studio.Undo() end)
		local under = CreateFrame("Frame", nil, root)
		under:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -GAP)
		under:SetPoint("BOTTOMRIGHT")
		P.under = under
		-- (Quick's choices measure the plate that's drawn: PlateQuickPage.lua's Copy.)
		ns.plateQuickPage = { canvas = canvas, content = content, preview = stage, holder = holder, Redraw = P.DrawStage,
			Refresh = P.Draw }
		P.Record()
		MakeStands()
		canvas:SetScript("OnShow", kit.PageShown(function()
			P.view, P.next = P.next or { t = "home" }, nil
			kit.Refresh()
			C_Timer.After(0, function() Go(P.view) end)
		end, content))
	end
	ns.LazyPageBody(canvas, PAGE, MakeBody)
	kit.RegisterSubpage(canvas, PAGE, L[PAGE])
end
-- What Reset page puts back: every setting on the page, and the kinds' own.
function P.Record()
	local kit, content = P.kit, P.content
	for _, pages in pairs(ROWS) do
		for _, list in ipairs(pages) do
			for _, row in ipairs(list) do
				local field = row.id and At("all", row.id)
				if field and field.saved then kit.RecordKey(content, field.saved) end
				for _, id in ipairs(row.ids or {}) do kit.RecordKey(content, At("all", id).saved) end
				if row.t == "col" and row.id:find("^plateKind") then
					for _, part in ipairs({ "R", "G", "B" }) do kit.RecordKey(content, row.id .. part) end
				end
			end
		end
	end
	for _, name in pairs(SHOWN) do kit.RecordKey(content, "styleOver_platePart" .. name) end
	for _, id in pairs(CAST_PART) do kit.RecordKey(content, At("all", id).saved) end
	if P.RecordMore then P.RecordMore() end
	kit.OnReset(content, function()
		DB().plateTypes, DB().plateLayoutData, DB().plateThemeYours = nil, nil, nil
		local f = Studio.frames.platequick
		if f and f.refresh then f.refresh() end
	end)
end
end) -- (ns.Module "style")
