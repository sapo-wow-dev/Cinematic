-- Cinematic: Nameplates > Names > Style, one page (Tools/names-one-page-plan.md; the mock the user picked 2026-12-25,
-- Tools/names-one-page-mock.src.html), as Nameplate Style's (Plates/PlatePage.lua). A name of every kind on top;
-- under them the looks and the kinds, or the one thing you opened, with Back. A name clicked opens its kind.
-- A page over the settings names always had (Plates/NameRowLook.lua): the same saved keys, All names' or a kind's.
-- The samples: Plates/NameSample.lua. The pieces: Style/RowKit.lua. The themes: Plates/NameThemes.lua.
-- Cost: every view made the first time it's opened and kept; drawn on a change or a hover, nothing a frame.
local ADDON_NAME, ns = ...
ns.Module("style", function()
local K, Fields = ns.RowKit, ns.nameFields
if not (K and Fields and ns.MakeNameSample) then return end
local L, Studio, C = ns.L, ns.Studio, ns.Studio.C
local LOOK, Same = ns.LOOK_C, K.Same
local PAGE = "Name Style"
local WIDTH, STAGE, HEAD, ROW_H, PART_H, TITLE_H = K.WIDTH, K.STAGE, K.HEAD, K.ROW_H, K.PART_H, K.TITLE_H
local FOREVER = not ns.isRetail

local P = { PAGE = PAGE, view = { t = "home" }, pages = {}, who = "HostileNPCs" }
ns.namePage = P

local function DB() return ns.GetDB and ns.GetDB() or ns.db or {} end
local function Copy(view)
	local made = {}
	for key, value in pairs(view) do made[key] = value end
	return made
end

-- The kinds -----------------------------------------------------------------------------------------
local MAIN = {}
for _, row in ipairs({ "Target", "GroupMembers", "Friends", "RecentAllies", "Enemies", "HostileNPCs", "NeutralNPCs", "FriendlyNPCs",
	"ServiceNPCs" }) do
	if row ~= "RecentAllies" or ns.RECENT_ALLIES_ON then MAIN[#MAIN + 1] = row end
end
P.MAIN = MAIN
-- (On the stage: two lines, the widest names apart.)
local CROWD = { { "GroupMembers", "Friends", "Enemies", "Target", "NeutralNPCs" }, { "FriendlyNPCs", "HostileNPCs", "ServiceNPCs" } }
if ns.RECENT_ALLIES_ON then table.insert(CROWD[2], 1, "RecentAllies") end
local KIDS = { Friends = { "FriendlyMinions" }, GroupMembers = { "GroupMinions" }, Enemies = { "EnemyMinions" }, ServiceNPCs = {} }
for _, row in ipairs(ns.NAME_ROWS) do if row.service then table.insert(KIDS.ServiceNPCs, row.key) end end
local PLAYERS = { Friends = true, GroupMembers = true, RecentAllies = true, Enemies = true }
local REACTION = { HostileNPCs = "Hostile", NeutralNPCs = "Neutral" }
local function Label(row) return ns.NameRowLabel(row) or row end

-- Settings ------------------------------------------------------------------------------------------
-- A saved key as it is (nil too), so Undo puts back exactly what was there.
local raws = {}
local function Raw(key)
	local field = raws[key]
	if not field then
		field = { saved = key, noHover = true, get = function() return DB()[key] end, set = function(value) DB()[key] = value end }
		raws[key] = field
	end
	return field
end
local function Key(row, setting) return ns.NameLookKey(row, setting) end
local function Base(setting) return setting == "OutlineColor" and "Outline" or setting end
local function Value(row, setting) return (ns.NameLookValue(row, setting)) end
local function Own(row, setting)
	if row == "all" then return false end
	local value = DB()[Key(row, setting)]
	return value ~= nil and value ~= "inherit"
end
local RGB = { "R", "G", "B" }
-- A setting written for a row: handed on where it's what the row would have anyway, unless the row has a color of
-- its own for it (a color comes from where its setting does: NameLookColor).
local function Put(list, row, setting, value, keep)
	if value ~= nil and not keep and Same(value, Fields.Inherited(row, setting)) then
		local colored = false
		for i, part in ipairs(value ~= "none" and ns.NAME_LOOK_COLORS[setting] and RGB or {}) do
			local saved = DB()[Key(row, Base(setting) .. part)]
			if saved ~= nil and not Same(saved, ns.NAME_LOOK_COLORS[setting][i]) then colored = true end
		end
		if not colored then value = nil end
	end
	if value == nil and row == "all" then value = "inherit" end
	list[#list + 1] = { Raw(Key(row, setting)), value }
end
local function PutColor(list, row, setting, word, color)
	Put(list, row, setting, word, true)
	for i, part in ipairs(RGB) do list[#list + 1] = { Raw(Key(row, Base(setting) .. part)), color[i] } end
end
-- Every one of a kind's settings, or those that start with one of these.
local rowKeys = {}
local function OwnKeys(row, only)
	rowKeys[row] = rowKeys[row] or ns.NameRowKeys(row)
	local found, prefix = {}, #Key(row, "")
	for _, key in ipairs(rowKeys[row]) do
		local value = DB()[key]
		if value ~= nil and value ~= "inherit" then
			local fits = not only
			for _, start in ipairs(only or {}) do fits = fits or key:sub(prefix + 1, prefix + #start) == start end
			if fits then found[#found + 1] = key end
		end
	end
	return found
end
-- (A color left behind by a setting handed on isn't one: only the settings count.)
local function HasOwn(row, only)
	for _, key in ipairs(OwnKeys(row, only)) do
		if ns.NameRowDefault(key) == "inherit" or type(ns.NameRowDefault(key)) ~= "number" then return true end
	end
	return false
end
local function Clear(list, row, only)
	for _, key in ipairs(OwnKeys(row, only)) do list[#list + 1] = { Raw(key), nil } end
	return list
end

-- One change: one Undo step, names and the page drawn again (the frame's refresh: Studio/Frames/Names.lua). A tab
-- of the page as it was before 2026-12-25 turned off held its settings off: one of them changed turns it on again.
local TAB = { LOOK = "tabOn:Name Style/page:1", SIZE = "tabOn:Name Style/page:2" }
local TAB_OF = { nameServiceIconScale = TAB.LOOK, nameTheme = TAB.LOOK, plateNameShadowX = TAB.LOOK, plateNameShadowY = TAB.LOOK }
local function Frame() return Studio.frames.names end
local function Write(words, writes)
	if not writes or #writes == 0 then return end
	local list, turned = {}, nil
	for i, w in ipairs(writes) do
		list[i] = type(w[1]) == "string" and { Raw(w[1]), w[2] } or w
		local tab = TAB_OF[list[i][1].saved or ""]
		if tab and FOREVER and DB()[tab] == false then turned = tab end
	end
	if turned then list[#list + 1] = { Raw(turned), true } end
	Studio.Apply(Frame(), L[PAGE] .. ns.DOT .. words, list)
end
P.Write = Write

-- A kind's color, as one thing: "def" (as it would be anyway), "class", or a color.
local COLORS = { "Colour", "Friends", "Enemies", "Hostile", "Neutral", "Friendly" }
local function ColorNow(row)
	if Own(row, "Colour") then
		local mode = Value(row, "Colour")
		if mode == "one" then return { ns.NameLookColor(row, "Colour") } end
		if mode == "class" and PLAYERS[row] then return "class" end
		if mode == "game" or mode == false then return "def" end
	end
	if row == "Enemies" then
		if Own(row, "Enemies") and Value(row, "Enemies") == "class" then return "class" end
	elseif PLAYERS[row] then
		if Own(row, "Friends") then
			local friends = Value(row, "Friends")
			if friends == "class" then return "class" end
			if friends == "custom" then return { ns.NameLookColor(row, "Friends") } end
			local color = ns.PLATE_FRIEND_COLOURS[friends]
			if color then return { color[1], color[2], color[3] } end
		end
	else
		local setting = REACTION[row] or "Friendly"
		if Own(row, setting) and Value(row, setting) == "custom" then return { ns.NameLookColor(row, setting) } end
	end
	return "def"
end
P.ColorNow = ColorNow
local function ColorWrites(row, value)
	local list = Clear({}, row, COLORS)
	-- (What was cleared is written again below: the last write wins, and Undo goes back through both.)
	if value == "class" then
		Put(list, row, "Colour", "class", true)
	elseif type(value) == "table" then
		local parent = ns.NAME_ROW_PARENT[row] or "all"
		local setting = REACTION[row] or (row == "FriendlyNPCs" or row:find("^Service")) and "Friendly" or nil
		if setting then
			-- (An NPC's by its reaction, where names go by that; else they do for this kind.)
			local mode = Value(parent, "Colour")
			if mode ~= true and mode ~= "class" then Put(list, row, "Colour", true, true) end
			PutColor(list, row, setting, "custom", value)
		else
			PutColor(list, row, "Colour", "one", value)
		end
	end
	return list
end
-- (The color with none of its own: its settings out for the asking, put back.)
local function Usual(row)
	local db, was = DB(), {}
	for _, key in ipairs(OwnKeys(row, COLORS)) do
		was[key] = db[key]
		db[key] = nil
	end
	local color = { ns.NameColorNow(row == "Target" and "Target:HostileNPCs" or row) }
	for key, value in pairs(was) do db[key] = value end
	return color
end
local function ClassColor(row)
	local sample = ns.NAME_SAMPLE_OF[row]
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[sample and sample[3] or ""]
	return color and { color.r, color.g, color.b } or { 1, 1, 1 }
end

-- The rows --------------------------------------------------------------------------------------------
local function With(row, opts)
	for key, value in pairs(opts or {}) do row[key] = value end
	return row
end
-- (s: a name's setting, for the row's kind; key: a saved key of the whole page's; raw: a field.)
local function Slide(s, l, min, max, step, opts)
	return With({ t = "slide", s = s, l = l, min = min, max = max, step = step or 1, unit = "px" }, opts)
end
local function Percent(s, l, min, max, step, opts)
	return With({ t = "slide", s = s, l = l, min = min / 100, max = max / 100, step = (step or 5) / 100, scale = 100, unit = "%" }, opts)
end
local function Seg(s, l, options, opts)
	return With({ t = "seg", s = s, l = l, options = function()
		local list = {}
		for i, option in ipairs(options) do list[i] = { option[1], L[option[2]] } end
		return list
	end }, opts)
end
local function Sel(s, l, options, opts)
	return With(Seg(s, l, options), With({ t = "sel" }, opts))
end
local function Sw(s, l, yes, no, opts) return With({ t = "sw", s = s, l = l, yes = yes, no = no }, opts) end
-- (keys: the settings the page it opens has, for its dot.)
local function Nav(to, l, keys, opts) return With({ t = "nav", to = to, l = l, keys = keys }, opts) end
-- (A setting's own color; word: what the setting is while its color is picked here.)
local function Col(s, l, word, opts)
	return With({ t = "col", s = s, l = l, now = function(row) return { ns.NameLookColor(row.r, s) } end,
		writes = function(row, value)
			local list = {}
			PutColor(list, row.r, s, word, value)
			return list
		end }, opts)
end
local BLACK = { 0, 0, 0 }
local function OutlineColor(s, opts)
	return Col(s, "Outline color", "custom", With({ lead = { "black" }, leadColor = function() return BLACK end,
		leadTip = function() return L["Black"] end,
		now = function(row) return Value(row.r, s) == "custom" and { ns.NameLookColor(row.r, s) } or "black" end,
		writes = function(row, value)
			local list = {}
			if value == "black" then Put(list, row.r, s, "black") else PutColor(list, row.r, s, "custom", value) end
			return list
		end }, opts))
end
local function KindColor(l, r)
	local row = { t = "col", l = l, r = r, kind = true, now = function(row) return ColorNow(row.r) end,
		own = function(row) return HasOwn(row.r, COLORS) end,
		writes = function(row, value) return ColorWrites(row.r, value) end,
		clear = function(row) return Clear({}, row.r, COLORS) end }
	function row.leadColor(lead) return lead == "class" and ClassColor(row.r) or Usual(row.r) end
	row.lead = PLAYERS[r] and { "def", "class" } or { "def" }
	return row
end
local OUTLINES = { { 0, "None" }, { 1, "Thin" }, { 2, "Thick" } }
local AROUND = { { "both", "What shows" }, { "name", "Name only" } }
local LINE2 = { "Line2" }
local ICONS = { "ClassIcon", "RoleIcon", "IconScale" }
local SHADOW, GLOW, BAND = { "Shadow" }, { "Glow" }, { "Back" }
local EFFECTS = { "Shadow", "Glow", "Back" }
local function Match(row) return Value(row.r, "Line2Match") ~= false end
local function Not(fn) return function(row) return not fn(row) end end
local function IsAll(row) return row.r == "all" end
local function Titled(row) return row.r == "all" or row.r:find("^Service") ~= nil end
local GAME = { "game", "The game's" }
local function EffectWords(r)
	local words = {}
	if Value(r, "Shadow") then words[1] = L["Shadow"] end
	if Value(r, "Glow") ~= "none" then words[#words + 1] = L["Glow"] end
	if Value(r, "Back") ~= "none" then words[#words + 1] = L["Band"] end
	return #words > 0 and table.concat(words, ", ") or L["Off"]
end
-- (A setting of the game's own, asked first: not one of Undo's steps.)
local function GameClass(value) Fields.GAME_CLASS.set(value) end

local function HasIcons(row) return Value(row.r, "ClassIcon") == true or Value(row.r, "RoleIcon") ~= "none" end
local function IconWords(r)
	local words = {}
	if r == "GroupMembers" and Value(r, "RoleIcon") ~= "none" then words[1] = L["Role"] end
	if Value(r, "ClassIcon") == true then words[#words + 1] = L["Class"] end
	return #words > 0 and table.concat(words, ", ") or L["Off"]
end

local ROWS = {}
function ROWS.name(r)
	local rows = {}
	if r ~= "all" then rows[1] = KindColor("Color", r) end
	rows[#rows + 1] = Slide("SizePx", "Size", 6, 80)
	rows[#rows + 1] = With(Sel("Font", "Font", {}), { options = Fields.FONTS })
	rows[#rows + 1] = Seg("Outline", "Outline", OUTLINES)
	if r == "all" then
		rows[#rows + 1] = Nav("colors", "Colors")
	else
		rows[#rows + 1] = Nav("line2", "Second line", LINE2)
		rows[#rows + 1] = Nav("effects", "Shadow & glow", EFFECTS, { sum = function() return EffectWords(r) end })
		if PLAYERS[r] then rows[#rows + 1] = Nav("icons", "Icons", ICONS, { sum = function() return IconWords(r) end }) end
		local kids = KIDS[r]
		if kids and #kids > 1 then
			rows[#rows + 1] = Nav("kinds", "Kinds", nil, { kids = true })
		elseif kids then
			rows[#rows + 1] = Nav("name", "Minions", nil, { to_r = kids[1], kids = true })
		end
	end
	rows[#rows + 1] = Nav("nameMore", "More", { "Alpha", "Outline", "MinPx", "MaxPx" }, { own = function(row)
		return Own(row.r, "Alpha") or Own(row.r, "OutlineColor") or Own(row.r, "MinPx") or Own(row.r, "MaxPx")
	end, clear = function(row) return Clear({}, row.r, { "Alpha", "OutlineColor", "OutlineR", "OutlineG", "OutlineB", "MinPx", "MaxPx" }) end })
	if #rows > 8 then rows.high = PART_H end -- (nine, with a player's Icons: to the window's bottom, no scroll bar)
	return rows
end
function ROWS.nameMore(r)
	-- (A kind's own way to pick colors, or limits, saved by the page before this one: there while it has them.)
	local function Odd(row)
		local mode = Own(row.r, "Colour") and Value(row.r, "Colour")
		return Own(row.r, "Colour") and (mode == "game" or mode == false)
	end
	local function Limit(row) return Own(row.r, row.s) end
	return {
		Sel("Colour", "Color by", { GAME, { true, "How they see you" }, { "class", "Class" }, { false, "The plate's" } },
			{ has = function(row) return IsAll(row) or Odd(row) end }),
		Sw(nil, "Class colors for friendly names", true, false, { now = function() return Fields.GAME_CLASS.get() end, pick = GameClass,
			has = function(row) return IsAll(row) and Value("all", "Colour") == "game" end }),
		Percent("Alpha", "Opacity", 20, 100),
		OutlineColor("OutlineColor", { has = function(row) return (tonumber(Value(row.r, "Outline")) or 0) > 0 end }),
		Slide("MinPx", "Min size", 6, 30, 1, { has = r ~= "all" and Limit or function() return false end }),
		Slide("MaxPx", "Max size", 12, 80, 1, { has = r ~= "all" and Limit or function() return false end }),
	}
end
-- (A player's class and role in front of the name: NameIcons.lua. Roles: your group's, all the game gives.)
function ROWS.icons(r)
	local rows = { Sw("ClassIcon", "Class", true, false) }
	if r == "GroupMembers" then
		rows[2] = Seg("RoleIcon", "Role", { { "none", "Off" }, { "tankheal", "Tanks and healers" }, { "all", "All" } })
	end
	rows[#rows + 1] = Percent("IconScale", "Size", 50, 200, 5, { has = HasIcons })
	return rows
end
function ROWS.colors()
	local rows = {}
	for _, r in ipairs({ "Friends", "Enemies", "HostileNPCs", "NeutralNPCs", "FriendlyNPCs", "ServiceNPCs" }) do
		rows[#rows + 1] = KindColor(nil, r)
		rows[#rows].label = Label(r)
	end
	return rows
end
function ROWS.line2()
	local function Tone(row, lead)
		if lead == "grey" then return { 0.72, 0.72, 0.72 } elseif lead == "gold" then return { 1, 0.82, 0 } end
		return { ns.NameColorNow(row.r == "all" and P.who or row.r) }
	end
	local color = Col("Line2Color", "Color", "custom", { lead = { "name", "grey", "gold" },
		leadTip = function(lead) return lead == "name" and L["Same as the name"] or lead == "grey" and L["Gray"] or L["Gold"] end,
		now = function(row)
			local value = Value(row.r, "Line2Color")
			return value == "custom" and { ns.NameLookColor(row.r, "Line2Color") } or value
		end,
		writes = function(row, value)
			local list = {}
			if type(value) == "table" then PutColor(list, row.r, "Line2Color", "custom", value) else Put(list, row.r, "Line2Color", value) end
			return list
		end })
	function color.leadColor(lead) return Tone(color, lead) end
	return { Slide("Line2Px", "Size", 6, 80), color,
		Nav("titles", "NPC titles", nil, { has = Titled, sum = function() return ns.NameServiceIcons() and L["Icon"] or L["Text"] end }),
		Nav("line2More", "More", nil) }
end
function ROWS.line2More()
	return { Percent("Line2Alpha", "Opacity", 20, 100),
		Sw("Line2Match", "Match the name's letters", true, false, { writes = function(row, value)
			local list = {}
			if value == false then
				-- (Its own letters start as the name's, so nothing changes till you change them.)
				for from, into in pairs(Fields.LINE2_COPY) do Put(list, row.r, into, Value(row.r, from), true) end
				for i, part in ipairs(RGB) do
					list[#list + 1] = { Raw(Key(row.r, "Line2OutlineColor" .. part)), (select(i, ns.NameLookColor(row.r, "OutlineColor"))) }
				end
			end
			Put(list, row.r, "Line2Match", value)
			return list
		end }),
		With(Sel("Line2Font", "Font", {}), { options = Fields.FONTS, has = Not(Match) }),
		Seg("Line2Outline", "Outline", OUTLINES, { has = Not(Match) }),
		OutlineColor("Line2OutlineColor", { has = function(row) return not Match(row) and (tonumber(Value(row.r, "Line2Outline")) or 0) > 0 end }),
		Sw("Line2Shadow", "Shadow", true, false, { has = Not(Match) }),
		Percent("Line2ShadowAlpha", "Shadow strength", 0, 100, 5, { has = function(row) return not Match(row) and Value(row.r, "Line2Shadow") == true end }) }
end
function ROWS.titles()
	-- (Name: Nameplates & Names' Show for service NPCs, the same setting. UI/ShowHeads.lua.)
	return { Seg(nil, "Name", { { "name", "Show" }, { "title", "Hide" } }, { key = "nameServiceShow", writes = function(_, value)
			return { { "nameServiceShow", value }, { "nameServiceShowKept", "none" } }
		end }),
		Seg(nil, "Show as", { { false, "Text" }, { true, "Icon" } }, { now = function() return Fields.ICONS.get() end,
			-- (On a theme that gives icons, Text is a pick of its own: NameThemes.lua's nameServiceTextOwn.)
			writes = function(_, value)
				local theme = ns.NameThemeNow()
				if not (theme and theme.icons) then return { { "nameServiceIcons", value } } end
				if value then return { { "nameServiceTextOwn", false } } end
				return { { "nameServiceTextOwn", true }, { "nameServiceIcons", false } }
			end }),
		Percent(nil, "Icon size", 50, 200, 5, { key = "nameServiceIconScale", has = function() return Fields.ICONS.get() end }),
		Seg(nil, "Brackets", { { "never", "Never" }, { "name", "With name" }, { "always", "Always" } },
			{ has = function() return not Fields.ICONS.get() end, now = function() return Fields.BRACKETS.get() end, writes = function(_, value)
				return { { "nameServiceBrackets", value == "always" }, { "nameServiceBracketsWithName", value ~= "never" } }
			end }) }
end
function ROWS.shadow()
	return { Percent("ShadowAlpha", "Strength", 0, 100), Slide(nil, "Across", -5, 5, 1, { key = "plateNameShadowX", has = IsAll }),
		Slide(nil, "Down", -5, 5, 1, { key = "plateNameShadowY", has = IsAll }) }
end
function ROWS.glow()
	return { Col("Glow", "Color", "soft"), Percent("GlowAlpha", "Strength", 10, 150), Percent("GlowSize", "Size", 50, 300, 10),
		Seg("GlowAround", "Around", AROUND) }
end
function ROWS.band()
	local function Edged(row) return Value(row.r, "BackBorder") == "line" end
	return { Col("Back", "Color", "band"), Percent("BackAlpha", "Opacity", 10, 100), Seg("BackAround", "Around", AROUND),
		Sw("BackBorder", "Border", "line", "none"), Col("BackBorder", "Border color", "line", { has = Edged }),
		Slide("BackBorderSize", "Border size", 1, 4, 1, { has = Edged }) }
end
-- Forever's sizes, as the page offers them (2026-12-29, Tools/names-size-mock.src.html). One size: Exact pixels, or
-- the old One size with Far names at 100%. Smaller far away: the old One size, whose far names are a step smaller.
-- (The last: how the first page's line says it, where the whole of it was cut in German and Russian.)
local SIZES = { { "one", "One size" }, { "far", "Smaller far away", "2 sizes" }, { "zoom", "Follow zoom" } }
local function Flat() return DB().plateNameSizeBy == "flat" end
local function SizeMode()
	local by = DB().plateNameSizeBy
	if by == "zoom" then return "zoom" end
	return (by == "flat" or ns.plates.FarStep() >= 1) and "one" or "far"
end
local LEAST = 8 -- (what a Never smaller in the way of a smaller name goes down to)
-- Picked, not as it starts (which only holds what distance takes off: ns.NameMinPx).
local function MinPicked(r)
	local value, from = ns.NameLookValue(r, "MinPx")
	return from ~= "game" and tonumber(value) or nil
end
-- The control moved last wins (the user, 2026-12-29): a limit in its way moves along, in the same Undo step.
-- px: a row's name as it's drawn from now on. Its Never bigger up to it, its Never smaller down to it.
local function MakeRoom(list, r, px)
	local most, least = tonumber(Value(r, "MaxPx")) or 0, MinPicked(r)
	if most > 0 and px > most then Put(list, r, "MaxPx", math.min(80, math.ceil(px))) end
	if least and px < least then Put(list, r, "MinPx", math.max(6, math.floor(px)), true) end
end
-- (Names go by Never smaller alone from the first size control moved: PlateParts' FLOOR held some, unsaid.)
local function Free(list) if not DB().plateNameSizeFree then list[#list + 1] = { "plateNameSizeFree", true } end end
local LIMITS = {}
function LIMITS.SizePx(list, r, value) if not Flat() then MakeRoom(list, r, value) end end
function LIMITS.MinPx(list, r, value)
	local most = tonumber(Value(r, "MaxPx")) or 0
	if most > 0 and value > most then Put(list, r, "MaxPx", value) end
end
function LIMITS.MaxPx(list, r, value)
	local least = MinPicked(r)
	if least and value < least then Put(list, r, "MinPx", value, true) end
end
local function FarWrites(_, value)
	local list = { { "plateNameFarStep", value } }
	Free(list)
	if Same(value, Studio.ProfileDefault("plateNameFarStep")) then return list end
	local px = ns.NameDrawnAt("all", SizeMode() == "zoom" and P.cam or 4, 0) * value
	if px < (tonumber(Value("all", "MinPx")) or 0) - 0.5 then
		Put(list, "all", "MinPx", math.max(6, math.min(LEAST, math.floor(px))), true)
	end
	return list
end
-- One size picked, or left. Its Size is pixels on any screen and the other two's go by the screen's height, so on one
-- that isn't 1440 high every Size is written anew, and no name jumps (all names', and each kind's own).
local function ModeWrites(_, mode)
	if mode == SizeMode() then return {} end
	local list = { { "plateNameSizeBy", mode == "one" and "flat" or mode == "far" and "fixed" or "zoom" } }
	if mode == "far" and ns.plates.FarStep() >= 1 then
		list[2] = { "plateNameFarStep", Studio.ProfileDefault("plateNameFarStep") }
	end
	Free(list)
	local was, flat = Flat(), mode == "one"
	if was == flat then return list end
	local high = GetPhysicalScreenSize and tonumber((select(2, GetPhysicalScreenSize()))) or 1440
	local by = flat and high / 1440 or 1440 / high
	for _, each in ipairs(ns.NAME_ROWS) do
		local r = each.key
		for _, s in ipairs({ "SizePx", "Line2Px" }) do
			if r == "all" or Own(r, s) then
				local px = tonumber(Value(r, s)) or ns.NAME_PX_BASE
				local to = px * by
				if flat then to = math.max(1, math.floor(to + 0.5)) end
				if not Same(to, px) then Put(list, r, s, to, r ~= "all") end
				if s == "SizePx" and not flat then MakeRoom(list, r, px) end
			end
		end
	end
	return list
end
-- (One slider for both of the camera's ends, 0 as it starts. Two set apart before 2026-12-29 stay till it's moved.)
local function RaiseNow()
	local function Up(key) return (tonumber(DB()[key]) or ns.DEFAULTS[key]) - ns.DEFAULTS[key] end
	local close, far = Up("plateNameCloseY"), Up("plateNameFarY")
	return math.floor(far + 0.66 * (close - far) + 0.5) -- (0.66: how close One size's camera is, PlateParts' Look)
end
local function RaiseWrites(_, value)
	return { { "plateNameCloseY", ns.DEFAULTS.plateNameCloseY + value }, { "plateNameFarY", ns.DEFAULTS.plateNameFarY + value } }
end
-- (Nameplates & Names' own, under + More: UI/ShowHeads.lua. The same setting, where its picture is. Changed with
-- another kind shown, the picture goes to the players it's about.)
local HEAD_NAMES = { Friends = true, GroupMembers = true, RecentAllies = true }
local function HideHeads()
	return Sw(nil, "Hide Blizzard's player names", true, false, { key = "hidePlayerHeadNames",
		has = function() return GetCVar("UnitNameFriendlyPlayerName") ~= nil end, writes = function(_, value)
			if not HEAD_NAMES[P.who] then P.who = "Friends" end
			return { { "hidePlayerHeadNames", value } }
		end })
end
-- How far off nameplates show, for the kind in the picture: the game's own two settings, players' and NPCs' (Nameplates
-- & Names has both: UI/ShowHeads.lua). Dragged, here or by the line in the picture, only the picture follows
-- (P.range); the game's setting is written once, let go. Not in a fight.
local RANGES = {}
for _, cvar in pairs(ns.PlateWithin.RENDER) do
	RANGES[cvar] = { get = function() return ns.PlateWithin.GetRender(cvar) end, set = function(value)
		if value == nil or ns.PlateWithin.GetRender(cvar) == value then return end
		if InCombatLockdown() then return P.FightNote() end
		ns.PlateWithin.SetRender(cvar, value)
	end }
end
function P.FightNote() ns.Print(L["the game won't change nameplate and name settings in a fight: try again once it's over"]) end
local function RangeCVar(row) return ns.PlateWithin.RENDER[PLAYERS[row] and "Players" or "NPCs"] end
local function Reach(row) return P.range or ns.PlateWithin.Reach(RangeCVar(row)) or (PLAYERS[row] and 40 or 45) end
local RANGE = Slide(nil, "Nameplate range", ns.PlateWithin.RENDER_MIN, ns.PlateWithin.RENDER_MAX, ns.PlateWithin.RENDER_STEP, {
	unit = (L["%d yd"]:gsub("%%d%s*", "")), has = function() return GetCVar(RangeCVar(P.who)) ~= nil end,
	now = function() return Reach(P.who) end, usual = function() return ns.PlateWithin.RenderDefault(RangeCVar(P.who)) end,
	slid = function(_, value) P.range = value end,
	writes = function(_, value)
		P.range = nil
		if not InCombatLockdown() then return { { RANGES[RangeCVar(P.who)], value } } end
		P.FightNote()
		C_Timer.After(0, P.Draw) -- (the slider back where the setting is)
		return {}
	end })
function ROWS.size()
	-- (Far names: their size, of the near ones.)
	if not FOREVER then
		return { Percent(nil, "Far names", 50, 100, 1, { key = "plateNameFarStep", off = function() return DB().plateNameFixedSize == false end }),
			Slide("MinPx", "Never smaller than", 6, 30, 1), Slide("MaxPx", "Never bigger than", 12, 80, 1),
			Slide(nil, "Raise", -30, 30, 1, { key = "plateNameY" }), HideHeads(), Nav("sizeMore", "More") }
	end
	return { Seg(nil, "Names are", SIZES, { key = "plateNameSizeBy", now = SizeMode, writes = ModeWrites }),
		Slide("SizePx", "Size", 6, 80),
		Percent(nil, "Far names", 50, 100, 1, { key = "plateNameFarStep", writes = FarWrites, has = function() return SizeMode() ~= "one" end }),
		RANGE, HideHeads(), Nav("sizeMore", "More") }
end
function ROWS.sizeMore()
	local rows = FOREVER and { Slide("MinPx", "Never smaller than", 6, 30, 1, { has = Not(Flat) }),
		Slide("MaxPx", "Never bigger than", 12, 80, 1, { has = Not(Flat) }),
		Slide(nil, "Raise", -20, 60, 1, { find = "plateNameCloseY", start = 0, now = RaiseNow, writes = RaiseWrites }) }
		or { Sw(nil, "Grow with nameplates", false, true, { key = "plateNameFixedSize" }) }
	rows[#rows + 1] = Slide(nil, "Hide delay", 0, 10, 0.1, { key = "plateNameHideDelay", unit = "s" })
	rows[#rows + 1] = Slide(nil, "Fade time", 0, 5, 0.1, { key = "plateNameFadeTime", unit = "s" })
	return rows
end
P.ROWS = ROWS
local TITLE = { name = "Name", icons = "Icons", nameMore = "Name", colors = "Colors", line2 = "Second line", line2More = "Second line", titles = "NPC titles",
	effects = "Shadow & glow", shadow = "Shadow", glow = "Glow", band = "Band", kinds = "Kinds", theme = "Theme", size = "Size and distance",
	sizeMore = "Size and distance" }
local MORE = { nameMore = true, line2More = true, sizeMore = true }
local FOR_ALL = { titles = true, colors = true, theme = true, size = true, sizeMore = true } -- (no kind's own)
local function TitleOf(view)
	local r = view.r or "all"
	local words = L[TITLE[view.t]]
	if r ~= "all" and not FOR_ALL[view.t] then
		if view.t == "name" or view.t == "nameMore" then words = Label(r) else words = Label(r) .. ", " .. words:lower() end
	end
	return MORE[view.t] and words .. ", " .. L["More"]:lower() or words
end

-- What the row pieces ask (Style/RowKit.lua) -----------------------------------------------------------
local api = { ownTip = L["Only these names'. Click for the usual."] }
-- (A Size's number: the pixels it draws on this screen, ns.NamePxShown.)
local PIXELS = { SizePx = true, Line2Px = true }
local function Pixels(row, value)
	if not (PIXELS[row.s or ""] and tonumber(value)) then return value end
	return math.floor(value * ns.NamePxShown() + 0.5)
end
local SIZE_ROW = { s = "SizePx" }
function api.Now(row)
	if row.t == "nav" then return nil end
	if row.now then return row:now() end
	if row.key then
		local value = DB()[row.key]
		if value == nil then value = ns.DEFAULTS[row.key] end
		return value
	end
	return Pixels(row, Value(row.r, row.s))
end
function api.Default(row)
	if row.start then return row.start end
	if row.usual then return row:usual() end
	if row.key then return Studio.ProfileDefault(row.key) end
	return row.s and Pixels(row, Fields.Inherited(row.r, row.s)) or nil
end
local function Writes(row, value)
	if row.writes then return row:writes(value) end
	if row.key then return { { row.key, value } } end
	local list = {}
	-- (Never smaller at its start's number is a pick too: it then holds every name, not only far ones.)
	Put(list, row.r, row.s, PIXELS[row.s] and value / ns.NamePxShown() or value, FOREVER and row.s == "MinPx")
	if FOREVER and LIMITS[row.s] then LIMITS[row.s](list, row.r, value) Free(list) end
	return list
end
local function RowName(row) return row.label or L[row.l] end
function api.Pick(row, value, words)
	if row.pick then
		row.pick(value)
		return P.Draw() -- (not till the player says yes: shown as it is)
	end
	if not words then
		if type(value) == "number" then
			words = ("%g"):format(math.floor(value * (row.scale or 1) * 10 + 0.5) / 10) .. (row.unit and " " .. row.unit or "")
		elseif type(value) == "boolean" then
			words = value and L["On"] or L["Off"]
		else
			words = ""
		end
	end
	Write(RowName(row) .. " > " .. words, Writes(row, value))
end
-- (A slider dragged: the stage alone follows, the setting put back before the change is made as one step.)
local held
function api.Slid(row, value)
	if row.slid then
		row:slid(value)
		return P.DrawStage()
	end
	for i = #(held or {}), 1, -1 do held[i][1].set(held[i][2]) end
	held = nil
	if value ~= nil then
		held = {}
		for i, w in ipairs(Writes(row, value)) do
			local field = type(w[1]) == "string" and Raw(w[1]) or w[1]
			held[i] = { field, field.get() }
			field.set(w[2])
		end
	end
	P.DrawStage()
end
function api.Has(row) return not row.has or row:has() end
function api.Off(row) return row.off and row:off() end
local function Tree(r, fn)
	fn(r)
	for _, kid in ipairs(KIDS[r] or {}) do fn(kid) end
end
function api.Own(row)
	if row.own then return row:own() end
	if row.kids then
		local own = false
		for _, kid in ipairs(KIDS[row.r]) do own = own or HasOwn(kid) end
		return own
	end
	if row.keys then return HasOwn(row.r, row.keys) end
	return row.s and row.r ~= "all" and Own(row.r, row.s) or false
end
function api.Follow(row)
	local list = {}
	if row.clear then
		list = row:clear()
	elseif row.kids then
		for _, kid in ipairs(KIDS[row.r]) do Clear(list, kid) end
	elseif row.keys then
		Clear(list, row.r, row.keys)
	else
		list[1] = { Raw(Key(row.r, row.s)), nil }
		if row.t == "col" then for i, part in ipairs(RGB) do list[i + 1] = { Raw(Key(row.r, Base(row.s) .. part)), nil } end end
	end
	Write(RowName(row) .. " > " .. L["Default"], list)
end
local RowBox = K.Rows(api)

-- The stage ---------------------------------------------------------------------------------------------
local function Crowded() local t = P.view.t return t == "home" or t == "theme" or t == "colors" end
local function Shown()
	local r = P.view.r
	return P.hot or r and r ~= "all" and r or P.who
end
-- One name with its line: a button for each, the kind's tag over it (the three distances).
local function MakeUnit(parent)
	local unit = CreateFrame("Button", nil, parent)
	unit.sample = ns.MakeNameSample(unit)
	unit.tag = K.Text(unit, "GameFontHighlightSmall", "", "TOP", 0, LOOK.SOFT)
	unit.tag:Hide()
	unit:SetScript("OnClick", function(self) P.Click(self.row, "name") end)
	unit:SetScript("OnEnter", function(self) P.Point(self.row) end)
	unit:SetScript("OnLeave", function() P.Point(nil) end)
	unit.under = CreateFrame("Button", nil, unit) -- (the line under the name: its own page)
	unit.under:SetScript("OnClick", function() P.Click(unit.row, "line2") end)
	unit.under:SetScript("OnEnter", function() P.Point(unit.row) end)
	unit.under:SetScript("OnLeave", function() P.Point(nil) end)
	return unit
end
-- Draws it and says how big it is; Put places it, its middle x from its parent's left and its top y down.
local function Size(unit, row, opts)
	unit.row = row
	unit.w, unit.h, unit.shift, unit.lined = ns.DrawNameSample(unit.sample, row, opts)
	return unit.w, unit.h
end
local function Place(unit, x, y)
	local text, line = unit.sample.text, unit.sample.line
	unit:ClearAllPoints()
	unit:SetSize(math.max(1, unit.w), math.max(1, unit.h))
	unit:SetPoint("TOP", unit:GetParent(), "TOPLEFT", x, -y)
	text:ClearAllPoints()
	-- (An icon in front: name and icon centered together, the name's middle to the right of the unit's.)
	if unit.shift > 0 and not unit.lined then
		text:SetPoint("CENTER", unit, "CENTER", unit.shift, 0)
	else
		text:SetPoint("TOP", unit, "TOP", unit.shift, 0) -- (a player's icons, a guild under the name)
	end
	local has = (line:GetText() or "") ~= ""
	unit.under:SetShown(has and not Crowded())
	unit.under:ClearAllPoints()
	unit.under:SetAllPoints(line)
	unit:SetAlpha(P.hot and Crowded() and P.hot ~= unit.row and 0.35 or 1)
	unit:EnableMouse(true)
	unit:Show()
end
local function Unit(host, i)
	host.units = host.units or {}
	host.units[i] = host.units[i] or MakeUnit(host)
	return host.units[i]
end
local function HideFrom(host, i)
	for n = i, #(host.units or {}) do host.units[n]:Hide() end
end
-- Lines of names in a box, each spread evenly; everything smaller by one step where they don't fit. Gives that step.
local function Lay(host, lines, width, height, top)
	local fit = 1
	for _ = 1, 4 do
		local n, wide, tall = 0, 0, 0
		for _, line in ipairs(lines) do
			local w, h = 0, 0
			for _, row in ipairs(line) do
				n = n + 1
				local uw, uh = Size(Unit(host, n), row, { fit = fit, shown = true })
				w, h = w + uw, math.max(h, uh)
			end
			line.w, line.h = w, h
			wide, tall = math.max(wide, w + (#line + 1) * 10), tall + h
		end
		local step = math.min(1, width / math.max(1, wide), (height - (#lines + 1) * 5) / math.max(1, tall))
		if step >= 0.995 then break end
		fit = fit * step * 0.99
	end
	local tall = 0
	for _, line in ipairs(lines) do tall = tall + line.h end
	local gap = (height - tall) / (#lines + 1)
	local n, y = 0, top + gap
	for _, line in ipairs(lines) do
		local space = (width - line.w) / (#line + 1)
		local x = space
		for _ in ipairs(line) do
			n = n + 1
			local unit = host.units[n]
			Place(unit, x + unit.w / 2, y + (line.h - unit.h) / 2)
			x = x + unit.w + space
		end
		y = y + line.h + gap
	end
	HideFrom(host, n + 1)
	return fit
end
-- The distances (Size and distance): retail's, near and far.
local FAR = { { "Near", 4 }, { "Far", 15, true } }
local function LayFar(host)
	local db, fit = DB(), 1
	local part = WIDTH / #FAR
	local px = tonumber(Value(P.who, "SizePx")) or ns.NAME_PX_BASE
	for try = 1, 2 do
		local wide = 0
		for i, at in ipairs(FAR) do
			local unit = Unit(host, i)
			unit.px = ns.NameSizeAt(px, at[2], at[3])
			wide = math.max(wide, (Size(unit, P.who, { px = unit.px, fit = fit })))
		end
		if try == 1 and wide > part - 16 then fit = (part - 16) / wide else break end
	end
	for i, at in ipairs(FAR) do
		local unit = host.units[i]
		-- (Its raise, half as far as in the world: the stage is low.)
		local up = math.max(-22, math.min(22, (db.plateNameY or 0) / 2))
		Place(unit, part * (i - 0.5), 74 - unit.h / 2 - up)
		unit.under:Hide()
		unit.tag:SetText(L[at[1]] .. ", " .. unit.px .. " px")
		unit.tag:ClearAllPoints()
		unit.tag:SetPoint("TOP", host, "TOPLEFT", part * (i - 0.5), -26)
		unit.tag:Show()
	end
	HideFrom(host, #FAR + 1)
	return fit
end
-- Forever's: people as the camera sees them, each one's name as its plate draws it at this zoom. Those with no nameplate
-- are brown, with the game's own name, or none (ns.HeadNameDrawnAt). Distance: near to far, their pixels under them
-- (gold while a limit holds them), and where nameplates end: a line to drag, the ground past it brown. Crowd: a street with more players than the game's 40
-- nameplates (rule forever.plate.cap-leaves-head-names). The view and the Camera slider are the picture's own: nothing's
-- saved.
local LINE, LINE_X = { 5, 15, 30, 50, 80 }, { 0.1, 0.29, 0.5, 0.7, 0.9 }
-- (Any distance's place between them, and back.)
local AT = { { 0, 0.02 }, { 5, 0.1 }, { 15, 0.29 }, { 30, 0.5 }, { 50, 0.7 }, { 80, 0.9 }, { 100, 0.985 } }
local function Between(value, from, to)
	value = math.max(AT[1][from], math.min(AT[#AT][from], value))
	for i = 2, #AT do
		local a, b = AT[i - 1], AT[i]
		if value <= b[from] then return a[to] + (b[to] - a[to]) * (value - a[from]) / (b[from] - a[from]) end
	end
end
-- (Yards, how far across, none left for them. The nearest first.)
local STREET = { { 4, 0.16, true }, { 6, 0.8 }, { 8, 0.5, true }, { 12, 0.33 }, { 15, 0.675 }, { 19, 0.92, true }, { 23, 0.47 },
	{ 28, 0.2 }, { 34, 0.76, true }, { 39, 0.56 }, { 52, 0.38, true }, { 64, 0.86, true } }
local PEOPLE = { "Aerin", "Thandril", "Maren", "Oswin", "Elandra", "Bramwell", "Tessaly", "Corvin", "Ysolde", "Hadrik", "Linnet", "Perrin" }
local WALK_HIGH, HEADS, NAME_H, CROWD_H, FLOOR = 236, 82, 36, 66, 202 -- (heads: how far down the line's are; the room a name has; where the slider's strip starts)
local PLATED, BARE = { 0.275, 0.337, 0.373 }, { 0.49, 0.384, 0.263 }
local BARE_WORDS = { 0.878, 0.643, 0.345 }
local FIGURE = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\NameFigure"
P.cam = 4 -- (One size's own camera: PLATE_NAME_REACH.FIXED_ZOOM)
-- The Crowd view is of players; another kind picked goes back to Distance.
function P.SetStreet(on)
	P.street = on and true or false
	if P.street and not PLAYERS[P.who] then P.who = "Friends" end
end
-- Where nameplates end: the brown ground past it, its words, and the line, dragged. Runs only while it's dragged.
local function MakeEdge(host, walk, clip)
	local ground = CreateFrame("Frame", nil, clip)
	ground:SetClipsChildren(true)
	ground:SetFrameLevel(host:GetFrameLevel() + 1)
	-- (The whole stage's shape, seen past the line alone: its corner as round as the stage's.)
	local shade = CreateFrame("Frame", nil, ground)
	shade:SetPoint("TOPLEFT", clip)
	shade:SetSize(WIDTH, WALK_HIGH)
	shade:SetFrameLevel(host:GetFrameLevel() + 1)
	ns.CardBox(shade, { BARE[1], BARE[2], BARE[3], 0.2 }, { 0, 0, 0, 0 }, 14)
	walk.ground = ground
	walk.words = K.Text(host, "GameFontHighlightSmall", "", "TOP", 0, BARE_WORDS)
	walk.lock = host:CreateTexture(nil, "ARTWORK")
	walk.lock:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-LOCK")
	walk.lock:SetSize(16, 16)
	-- (The game's own is dark gray on this ground, run qf0a5: its shape in the words' color, laid on twice.)
	walk.lock:SetDesaturated(true)
	walk.lock:SetVertexColor(BARE_WORDS[1], BARE_WORDS[2], BARE_WORDS[3])
	walk.lock:SetBlendMode("ADD")
	walk.lock2 = host:CreateTexture(nil, "ARTWORK")
	walk.lock2:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-LOCK")
	walk.lock2:SetAllPoints(walk.lock)
	walk.lock2:SetDesaturated(true)
	walk.lock2:SetVertexColor(BARE_WORDS[1], BARE_WORDS[2], BARE_WORDS[3])
	walk.lock2:SetBlendMode("ADD")
	walk.lock:SetPoint("RIGHT", walk.words, "LEFT", -2, 0)
	local grab = CreateFrame("Button", nil, host)
	grab.zoomSkip = true
	grab:SetSize(22, 128)
	grab:SetFrameLevel(host:GetFrameLevel() + 19)
	local line, thumb = grab:CreateTexture(nil, "ARTWORK"), grab:CreateTexture(nil, "OVERLAY")
	line:SetPoint("TOP")
	line:SetPoint("BOTTOM")
	line:SetWidth(2)
	line:SetColorTexture(1, 0.82, 0, 0.9)
	C.NoSnap(line) -- (snapped, it was one pixel or none by where it stood: run qf0a5)
	thumb:SetPoint("CENTER")
	thumb:SetSize(8, 14)
	thumb:SetColorTexture(1, 0.82, 0, 1)
	local function Follow()
		local x = GetCursorPosition() / host:GetEffectiveScale() - (host:GetLeft() or 0)
		local step = RANGE.step
		local yards = math.max(RANGE.min, math.min(RANGE.max, math.floor(Between(x / WIDTH, 2, 1) / step + 0.5) * step))
		if yards == Reach(P.who) then return end
		P.range = yards
		P.Draw()
	end
	local function Drop(keep)
		if not grab.held then return end
		grab.held = false
		ns.SetOnUpdate(grab, nil)
		local yards = P.range
		P.range = nil
		if keep and yards then api.Pick(RANGE, yards) end
		P.Draw()
	end
	grab:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" then return end
		if InCombatLockdown() then return P.FightNote() end
		grab.held = true
		ns.SetOnUpdate(grab, Follow)
	end)
	grab:SetScript("OnMouseUp", function() Drop(true) end)
	grab:SetScript("OnHide", function() Drop(false) end)
	grab:SetScript("OnEnter", function() thumb:SetSize(10, 18) end)
	grab:SetScript("OnLeave", function() thumb:SetSize(8, 14) end)
	walk.grab = grab
end
-- At so many yards, or away (nil: Crowd); names: the game's are up past it.
local function LayEdge(host, reach, names)
	local walk = host.walk
	for _, piece in ipairs({ walk.grab, walk.ground, walk.words }) do piece:SetShown(reach ~= nil) end
	walk.lock:SetShown(reach ~= nil and names)
	walk.lock2:SetShown(reach ~= nil and names)
	if reach then
		local x = Between(reach, 1, 2) * WIDTH
		walk.grab:ClearAllPoints()
		walk.grab:SetPoint("TOP", host, "TOPLEFT", x, -34)
		walk.ground:ClearAllPoints()
		walk.ground:SetPoint("TOPLEFT", walk.scene, "TOPLEFT", x, 0)
		walk.ground:SetPoint("BOTTOMRIGHT", walk.scene)
		walk.words:SetText(names and L["Blizzard's names"] or L["Hidden"])
		walk.words:ClearAllPoints()
		walk.words:SetPoint("TOP", host, "TOPLEFT", (x + WIDTH) / 2 + (names and 8 or 0), -30)
	end
end
local function MakeWalk(host)
	local walk = { figures = {} }
	-- (Cut off over the slider: a frame in one that clips. One level up: on the stage's own, the game paints its backdrop over them.)
	local clip = CreateFrame("Frame", nil, host)
	clip:SetPoint("TOPLEFT")
	clip:SetSize(WIDTH, FLOOR)
	clip:SetClipsChildren(true)
	clip:SetFrameLevel(host:GetFrameLevel() + 1)
	MakeEdge(host, walk, clip)
	local scene = CreateFrame("Frame", nil, clip)
	scene:SetAllPoints()
	scene:SetFrameLevel(host:GetFrameLevel() + 2)
	walk.under = scene
	for i = 1, #STREET do
		local figure = scene:CreateTexture(nil, "ARTWORK", nil, 7 - i)
		figure:SetTexture(FIGURE)
		walk.figures[i] = figure
		local unit = Unit(host, i)
		unit.size = K.Text(unit, "GameFontHighlightSmall", "", "TOP", 0, LOOK.SOFT)
		unit:SetFrameLevel(host:GetFrameLevel() + 3 + #STREET - i)
	end
	walk.scene = clip
	local cam = C.Slider(host, 210, { min = 0, max = 15, step = 1, unit = (L["%d yd"]:gsub("%%d%s*", "")) }, function(value)
		P.cam = math.floor(value + 0.5)
		walk.cam:SetValue(P.cam)
		P.DrawStage()
	end, function(value)
		if not value then return end
		P.cam = math.floor(value + 0.5)
		P.DrawStage()
	end)
	cam:SetPoint("BOTTOM", host, "BOTTOM", 28, 7)
	cam:SetFrameLevel(host:GetFrameLevel() + 20)
	cam.words = K.Text(cam, "GameFontHighlightSmall", L["Camera"], "RIGHT", 0, LOOK.SOFT)
	cam.words:ClearAllPoints()
	cam.words:SetPoint("RIGHT", cam, "LEFT", -12, 0)
	cam:SetValue(P.cam)
	walk.cam = cam
	local views = K.Segments(host, function(value)
		P.SetStreet(value == "street")
		P.DrawStage()
	end)
	views:SetScale(0.85)
	views:SetPoint("TOPLEFT", 10, -8)
	views:SetFrameLevel(host:GetFrameLevel() + 20)
	walk.views = views
	local key = CreateFrame("Frame", nil, host)
	key:SetPoint("BOTTOMLEFT", 14, 8)
	key:SetSize(140, 18)
	local dot = K.Dot(key, 8, "ARTWORK")
	dot:SetPoint("LEFT")
	dot:SetVertexColor(BARE[1], BARE[2], BARE[3], 1)
	key.words = K.Text(key, "GameFontHighlightSmall", L["No nameplate"], "LEFT", 14, BARE_WORDS)
	walk.key = key
	return walk
end
local function HideWalk(host)
	local walk = host.walk
	if not walk then return end
	for _, piece in ipairs({ walk.cam, walk.views, walk.key, walk.scene, walk.grab, walk.words, walk.lock, walk.lock2, walk.ground }) do piece:Hide() end
	for i in ipairs(walk.figures) do host.units[i].size:Hide() end
end
local function LayWalk(host)
	host.walk = host.walk or MakeWalk(host)
	local walk, street, row = host.walk, P.street, P.who
	for _, piece in ipairs({ walk.cam, walk.views, walk.scene }) do piece:Show() end
	walk.key:SetShown(street)
	walk.views:SetOptions({ { "line", L["Distance"] }, { "street", L["Crowd"] } }, street and "street" or "line")
	local reach, heads, n = Reach(row), ns.HeadNameShown(row), street and #STREET or #LINE
	local perUnit = host:GetEffectiveScale() * (GetPhysicalScreenSize and select(2, GetPhysicalScreenSize()) or 768) / 768
	LayEdge(host, not street and reach or nil, heads)
	for i = 1, n do
		local unit = Unit(host, i)
		unit.yards = street and STREET[i][1] or LINE[i]
		unit.x = WIDTH * (street and STREET[i][2] or LINE_X[i])
		unit.none = unit.yards > reach or street and STREET[i][3] or false
		if unit.none then
			unit.px, unit.held, unit.up = heads and ns.HeadNameDrawnAt(P.cam, unit.yards) or nil, nil, 0
		else
			unit.px, unit.held, unit.up = ns.NameDrawnAt(row, P.cam, unit.yards)
		end
	end
	-- (Into each other or past the edge side by side, or too high: all of them smaller by one step.)
	local fit = 1
	for _ = 1, 4 do
		local step, last = 1, nil
		for i = 1, n do
			local unit = host.units[i]
			local name = PLAYERS[row] and PEOPLE[i] or ns.NameSampleName(row)
			if unit.none then
				unit.row = row
				unit.w, unit.h, unit.shift, unit.lined = ns.DrawHeadName(unit.sample, row, unit.px and name or "", unit.px or 1, fit)
			else
				Size(unit, row, { px = unit.px, fit = fit, bare = true, name = name })
			end
			local w = math.max(1, unit.w)
			step = math.min(step, (street and CROWD_H or NAME_H) / math.max(1, unit.h))
			if street then
				step = math.min(step, WIDTH * 0.4 / w)
			else
				step = math.min(step, 2 * (math.min(unit.x, WIDTH - unit.x) - 4) / w)
				if last then step = math.min(step, 2 * (unit.x - last.x - 6) / (w + last.w)) end
			end
			last = unit
		end
		if step >= 0.97 then break end
		fit = fit * step * 0.99
	end
	for i = 1, n do
		local unit, figure = host.units[i], walk.figures[i]
		local far = P.cam + unit.yards
		local high = (street and 900 or 620) / (far + 3.4)
		local head = street and 50 + 520 / (far + 1.5) or HEADS
		local tint = unit.none and BARE or PLATED
		figure:SetSize(high * 1.06, high * 1.06) -- (the picture: 106 across and down, of it the body 100)
		figure:SetVertexColor(tint[1], tint[2], tint[3])
		figure:ClearAllPoints()
		figure:SetPoint("TOP", walk.scene, "TOPLEFT", unit.x, -head)
		figure:Show()
		local up = math.max(-22, math.min(24, unit.up / math.max(0.1, perUnit)))
		local half = unit.w / 2 + 4
		Place(unit, street and math.max(half, math.min(WIDTH - half, unit.x)) or unit.x, math.max(2, head - 3 - unit.h - up))
		unit:EnableMouse(not unit.none) -- (the game's: no page of ours to open)
		unit.under:Hide()
		unit.tag:SetText(L["%d yd away"]:format(unit.yards))
		unit.tag:SetTextColor(1, 1, 1)
		if unit.none then
			unit.size:SetText(unit.px and L["%d px"]:format(unit.px) or "")
		else
			unit.size:SetText((unit.held == "min" and L["%d px min"] or unit.held == "max" and L["%d px max"] or L["%d px"]):format(unit.px))
		end
		local tone = unit.none and BARE_WORDS or unit.held and LOOK.GOLD or LOOK.SOFT
		unit.size:SetTextColor(tone[1], tone[2], tone[3])
		for at, text in ipairs({ unit.tag, unit.size }) do
			text:ClearAllPoints()
			text:SetPoint("TOP", host, "TOPLEFT", unit.x, at == 1 and -169 or -184)
			text:SetShown(not street)
		end
	end
	for i = n + 1, #walk.figures do walk.figures[i]:Hide() end
	HideFrom(host, n + 1)
	return fit
end
local function DrawStage()
	local stage = P.stage
	if not (stage and stage:IsVisible()) then return end
	for _, unit in ipairs(stage.units or {}) do unit.tag:Hide() end
	local crowd, view = Crowded(), P.view
	local walking = FOREVER and (view.t == "size" or view.t == "sizeMore")
	stage:SetHeight(walking and WALK_HIGH or STAGE)
	if not walking or P.noted then HideWalk(stage) end
	local fit
	if crowd then
		fit = ns.WithNameTheme(P.overTheme, Lay, stage, { Copy(CROWD[1]), Copy(CROWD[2]) }, WIDTH,
			STAGE - 22 - (P.noted and 28 or 0), P.noted and 30 or 0)
	elseif walking then
		-- (Names not styled: the game's own sizes, not these. Its note alone.)
		if P.noted then
			HideFrom(stage, 1)
			fit = 1
		else
			fit = LayWalk(stage)
		end
	elseif view.t == "size" or view.t == "sizeMore" then
		fit = LayFar(stage)
	else
		local unit = Unit(stage, 1)
		-- (A hidden name is still drawn where its own look is changed: it comes up on your target.)
		local opts = { always = true, shown = view.t == "titles" }
		local w, h = Size(unit, Shown(), opts)
		fit = math.min(1, (WIDTH - 60) / math.max(1, w), (STAGE - 44) / math.max(1, h))
		if fit < 1 then
			opts.fit = fit
			h = select(2, Size(unit, Shown(), opts))
		end
		Place(unit, WIDTH / 2, (STAGE - h) / 2 + 3)
		HideFrom(stage, 2)
	end
	-- The corners: Undo, whose name it is, and whether it's drawn smaller than it is.
	local last = Studio.CanUndo()
	P.undo:SetShown(last ~= nil and last:find(L[PAGE] .. ns.DOT, 1, true) == 1)
	P.undo:ClearAllPoints()
	if walking and not P.noted then
		P.undo:SetPoint("LEFT", stage.walk.views, "RIGHT", 10, 0)
	else
		P.undo:SetPoint(crowd and "BOTTOMLEFT" or "TOPLEFT", 14, crowd and 2 or -4)
	end
	local pick = not crowd and (view.r or "all") == "all"
	P.unit:SetShown(pick)
	if pick then P.unit:SetWords(Label(P.who)) end
	P.small:SetShown(fit < 0.97)
	P.small:ClearAllPoints()
	P.small:SetPoint("BOTTOMRIGHT", -14, 6)
end
P.DrawStage = DrawStage
-- A name pointed at: the others dimmed, its line under the stage lit.
function P.Point(row, fromList)
	if P.hot == row or not Crowded() then return end
	P.hot = row
	local home = P.pages.home
	for r, line in pairs(home and home.kinds or {}) do
		if not fromList then line.name:SetTextColor(1, r == row and 0.82 or 1, r == row and 0 or 1) end
	end
	DrawStage()
end
function P.Click(row, part)
	if Crowded() then return P.Open("name", row) end
	local view = P.view
	local r = view.r or "all"
	if view.t == part then return end
	-- (Another part of the same name: in this one's place, so Back still goes where it came from.)
	local from = view.t ~= "name" and view.t ~= "kinds" and view.from or view
	P.Go({ t = part, r = r, from = from })
end

-- Going round -------------------------------------------------------------------------------------------
local KeysOn, KeysOff = function() end, function() end
function P.Go(view)
	C.CloseList()
	P.view, P.hot, P.overTheme = view, nil, nil
	if (view.r or "all") == "all" and (view.t == "line2" or view.t == "line2More" or view.t == "titles") then P.who = "ServiceNPCs" end
	-- (Players first, till you pick: it's them the game leaves without a nameplate in a crowd.)
	if FOREVER and view.t == "size" and not P.chosen then P.who = "Friends" end
	if view.t == "home" then KeysOff() else KeysOn() end
	P.Draw()
end
function P.Home() P.Go({ t = "home" }) end
function P.Open(t, r) P.Go({ t = t, r = r or "all", from = P.view }) end
function P.Back() P.Go(P.view.from or { t = "home" }) end

-- The pages under the names -------------------------------------------------------------------------------
local function PageKey(view) return view.t .. ":" .. (FOR_ALL[view.t] and "all" or view.r or "all") end
local function NewPage(view)
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	page.searchSkip = view.t ~= "home" -- (the stands say them: MakeStands)
	P.pages[view.t == "home" and "home" or PageKey(view)] = page
	return page
end
local MAKE = {}
-- A kind's line: its color at the right, a gold dot at the left while it has something of its own.
local function KindLine(box, i, row, onHover)
	local line = K.Line(box, i, PART_H, Label(row), function() P.Open("name", row) end)
	line.own = K.Own(line, api.ownTip, function()
		local list = {}
		Tree(row, function(r) Clear(list, r) end)
		Write(Label(row) .. " > " .. L["Default"], list)
	end)
	line.onHover = onHover
	function line:Refresh()
		self:SetSummary("", { { ns.NameColorNow(row == "Target" and "Target:HostileNPCs" or row) } })
		local own = false
		Tree(row, function(r) own = own or HasOwn(r) end)
		self.own:SetShown(own)
	end
	return line
end
function MAKE.home(view)
	local page = NewPage(view)
	page.panel = K.Box(page, 0, TITLE_H + #MAIN * PART_H + 2)
	page.titles = { K.Title(page.panel, 0, L["Look"]), K.Title(page.panel, K.COL_X, L["Change it for"]) }
	local one, two = K.Column(page.panel, TITLE_H, 5 * PART_H, 0, K.COL_W), K.Column(page.panel, TITLE_H, #MAIN * PART_H, K.COL_X, K.COL_W)
	local looks = {}
	for i, each in ipairs({ "theme", "name", "line2", "effects", "size" }) do
		looks[each] = K.Line(one, i, PART_H, L[TITLE[each]], function() P.Open(each) end)
	end
	page.looks, page.kinds = looks, {}
	for i, row in ipairs(MAIN) do
		page.kinds[row] = KindLine(two, i, row, function(on) P.Point(on and row or nil, true) end)
	end
	function page:Refresh()
		looks.theme:SetSummary(P.ThemeName())
		looks.name:SetSummary(Pixels(SIZE_ROW, Value("all", "SizePx")) .. " px")
		local color = Value("all", "Line2Color")
		looks.line2:SetSummary(Pixels(SIZE_ROW, Value("all", "Line2Px")) .. " px", color ~= "name" and { color == "grey" and { 0.72, 0.72, 0.72 }
			or color == "gold" and { 1, 0.82, 0 } or { ns.NameLookColor("all", "Line2Color") } } or nil)
		looks.effects:SetSummary(EffectWords("all"))
		local by = ""
		for _, each in ipairs(FOREVER and SIZES or {}) do if each[1] == SizeMode() then by = L[each[3] or each[2]] end end
		looks.size:SetSummary(by)
		for _, line in pairs(self.kinds) do line:Refresh() end
	end
	return page
end
function MAKE.kinds(view)
	local page = NewPage(view)
	page.head = K.Head(page, P.Back)
	local kids = KIDS[view.r]
	local half = math.ceil(#kids / 2)
	local panel = K.Box(page, HEAD, half * PART_H)
	page.lines = {}
	for side = 1, 2 do
		local column = K.Column(panel, 0, half * PART_H, side == 1 and 0 or K.COL_X, K.COL_W)
		for i = 1, half do
			local row = kids[(side - 1) * half + i]
			if row then
				page.lines[row] = KindLine(column, i, row, function(on)
					P.hot = on and row or nil
					DrawStage()
				end)
			end
		end
	end
	function page:Refresh()
		self.head:Set(TitleOf(P.view))
		for _, line in pairs(self.lines) do line:Refresh() end
	end
	return page
end
-- Shadow, Glow and Band: how each is turned on and off, on a row.
local PARTS = {
	shadow = { on = function(r) return Value(r, "Shadow") == true end, setting = "Shadow", yes = true, no = false, keys = SHADOW },
	glow = { on = function(r) return Value(r, "Glow") ~= "none" end, setting = "Glow", yes = "soft", no = "none", keys = GLOW },
	band = { on = function(r) return Value(r, "Back") ~= "none" end, setting = "Back", yes = "band", no = "none", keys = BAND },
}
local function Turn(part, r)
	local info, list = PARTS[part], {}
	local on = not info.on(r)
	Put(list, r, info.setting, on and info.yes or not on and info.no)
	Write(L[TITLE[part]] .. " > " .. (on and L["On"] or L["Off"]), list)
end
function MAKE.effects(view)
	local page, r = NewPage(view), view.r or "all"
	page.head = K.Head(page, P.Back)
	local box = K.Box(page, HEAD, 3 * ROW_H)
	page.lines = {}
	for i, part in ipairs({ "shadow", "glow", "band" }) do
		local line = K.Line(box, i, ROW_H, L[TITLE[part]], function() P.Open(part, r) end, function() Turn(part, r) end)
		line.own = K.Own(line, api.ownTip, function() Write(L[TITLE[part]] .. " > " .. L["Default"], Clear({}, r, PARTS[part].keys)) end)
		page.lines[part] = line
	end
	function page:Refresh()
		self.head:Set(TitleOf(P.view))
		for part, line in pairs(self.lines) do
			line.switch:SetValue(PARTS[part].on(r))
			line.own:SetShown(r ~= "all" and HasOwn(r, PARTS[part].keys))
		end
	end
	return page
end
local function MakeRows(view)
	local page, r = NewPage(view), FOR_ALL[view.t] and "all" or view.r or "all"
	page.head = K.Head(page, P.Back)
	local rows = ROWS[view.t](r)
	for _, row in ipairs(rows) do row.r = row.r or r end
	page.box = RowBox(page, HEAD, rows, function(row) P.Open(row.to, row.to_r or r) end, view.t == "colors" and function(row, on)
		P.Point(on and row.r or nil, true)
	end or nil)
	-- (Colors' rows: the kinds' names, translated already.)
	for _, frame in ipairs(page.box.rows) do if frame.row.label then frame.name:SetText(frame.row.label) end end
	local part = PARTS[view.t]
	function page:Refresh()
		local title, on = TitleOf(P.view), nil
		if part then
			on = part.on(r)
			self.head.onSwitch = function() Turn(view.t, r) end
		elseif FOREVER and (view.t == "size" or view.t == "sizeMore") then
			-- (One of the page's old tabs left off: its switch, in the head, till it's on again.)
			if DB()[TAB.SIZE] == false or DB()[TAB.LOOK] == false then on = false end
			self.head.onSwitch = function() Write(L["Size and distance"] .. " > " .. L["On"], { { TAB.SIZE, true }, { TAB.LOOK, true } }) end
		end
		self.head:Set(title, on)
		self.box:Refresh(on == false)
	end
	return page
end

-- Theme: Game, Cinematic, and Yours for a look from before them; three names in each.
local CARD_H = 120
local THEME_ROWS = { "HostileNPCs", "NeutralNPCs", "ServiceNPCs" }
local function Themes()
	local list = {}
	for _, theme in ipairs(ns.NameThemeList()) do list[#list + 1] = { theme.key, L[theme.name], theme.key } end
	local yours = ns.NameThemeYours()
	if yours then list[#list + 1] = { "yours", L["Yours"], yours } end
	return list
end
function P.ThemeName()
	local picked = ns.NameThemePicked()
	for _, theme in ipairs(Themes()) do if theme[1] == picked then return theme[2] end end
	return ""
end
function P.PickTheme(card)
	for _, theme in ipairs(Themes()) do
		if theme[1] == card then Write(L["Theme"] .. " > " .. theme[2], ns.NameThemeWrites(card)) end
	end
end
function MAKE.theme(view)
	local page = NewPage(view)
	page.head = K.Head(page, P.Back)
	page.cards = {}
	local function Card(i)
		local card = CreateFrame("Button", nil, page)
		card.words = K.Text(card, K.NAME_FONT, "", "BOTTOM", 0)
		local pic = CreateFrame("Frame", nil, card)
		pic:SetPoint("TOPLEFT")
		pic:SetPoint("BOTTOMRIGHT", 0, 24)
		card.pic = pic
		function card:Paint(over)
			ns.RoundBox(pic, { 0.12, 0.15, 0.175 }, self.on and { 1, 0.82, 0 } or over and { 0.5, 0.5, 0.52 } or { 0.2, 0.23, 0.25 }, 10)
			self.words:SetTextColor(1, self.on and 0.82 or 1, self.on and 0 or 1)
		end
		local function Over(self, on)
			self:Paint(on)
			P.overTheme = on and self.theme or nil
			DrawStage()
		end
		card:SetScript("OnEnter", function(self) Over(self, true) end)
		card:SetScript("OnLeave", function(self) Over(self, false) end)
		card:SetScript("OnClick", function(self) P.PickTheme(self.key) end)
		page.cards[i] = card
		return card
	end
	function page:Refresh()
		self.head:Set(L["Theme"])
		local list, picked = Themes(), ns.NameThemePicked()
		local wide = (WIDTH - 12 * (#list - 1)) / #list
		for i, theme in ipairs(list) do
			local card = self.cards[i] or Card(i)
			card.key, card.theme, card.on = theme[1], theme[3], theme[1] == picked
			card.words:SetText(theme[2])
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", (i - 1) * (wide + 12), -HEAD - 2)
			card:SetSize(wide, CARD_H + 24)
			card:Paint()
			card:Show()
			local lines = {}
			for n, row in ipairs(THEME_ROWS) do lines[n] = { row } end
			ns.WithNameTheme(card.theme, Lay, card.pic, lines, wide - 12, CARD_H - 4, 2)
			for _, unit in ipairs(card.pic.units) do
				unit:EnableMouse(false) -- (the card's clicked, not a name)
				unit.under:Hide()
				unit:SetAlpha(1)
			end
		end
		for i = #list + 1, #self.cards do self.cards[i]:Hide() end
	end
	return page
end

local function PageFor(view)
	return P.pages[view.t == "home" and "home" or PageKey(view)] or (MAKE[view.t] or MakeRows)(view)
end
-- Everything again: the names, and the page that's up. Off, the page is grey under its note.
function P.Draw()
	if not (P.under and P.under:IsVisible()) then return end
	local page = PageFor(P.view)
	for _, each in pairs(P.pages) do if each ~= page then each:Hide() end end
	page:Show()
	DrawStage()
	page:Refresh()
	local off = DB().plateNameStyle == false
	P.under:SetAlpha(off and 0.4 or 1)
	P.shield:SetShown(off)
end
function ns.RefreshNameStylePage() P.Draw() end

-- For the search: every setting by its page's name, made or not yet, each opening its page and glowing on its row. One
-- small frame each, made once with the page.
local function Stand(view, group, row)
	local f = CreateFrame("Frame", nil, P.stands)
	f:SetAllPoints(P.stage)
	f.searchAlways = true
	f.searchLabel = row and group .. " > " .. RowName(row) or group
	f.settingKey = row and (row.key or row.find or row.s and Key(row.r, row.s)) or nil
	function f.openSection()
		if P.under:IsVisible() then P.Go(Copy(view)) else P.next = Copy(view) end
		local page = P.pages[PageKey(view)]
		for _, frame in ipairs(row and page and page.box and page.box.rows or {}) do
			if RowName(frame.row) == RowName(row) then f:SetAllPoints(frame) end
		end
	end
	return f
end
local function MakeStands()
	P.stands = CreateFrame("Frame", nil, P.root)
	P.stands:SetAllPoints(P.stage)
	P.stands:EnableMouse(false)
	Stand({ t = "theme" }, L["Name theme"]).settingKey = "nameTheme"
	Stand({ t = "size" }, L["Position"])
	Stand({ t = "size" }, L["Distance"])
	local function Views(r)
		local list = { "name", "nameMore", "line2", "line2More", "shadow", "glow", "band" }
		if PLAYERS[r] then list[#list + 1] = "icons" end
		if r == "all" then for _, t in ipairs({ "colors", "titles", "size", "sizeMore" }) do list[#list + 1] = t end end
		return list
	end
	for _, r in ipairs({ "all", unpack(MAIN) }) do
		if r ~= "all" then Stand({ t = "name", r = r }, Label(r)) end
		for _, t in ipairs(Views(r)) do
			-- (A kind's: its name and color alone; the rest are All names' by the same words.)
			if r == "all" or t == "name" or t == "icons" then
				for _, row in ipairs(ROWS[t](r)) do
					row.r = row.r or r
					if row.t ~= "nav" then Stand({ t = t, r = r }, TitleOf({ t = t, r = r }), row) end
				end
			end
		end
	end
end

-- What Reset page puts back: every setting on the page, and the kinds' own.
local function Record(kit, content)
	for _, row in ipairs(ns.NAME_ROWS) do
		for _, key in ipairs(ns.NameRowKeys(row.key)) do kit.RecordKey(content, key) end
	end
	for _, key in ipairs({ "nameTheme", "nameThemeKept", "nameServiceShow", "nameServiceTextOwn", "nameServiceIcons", "nameServiceIconScale",
		"nameServiceBrackets", "nameServiceBracketsWithName", "plateNameShadowX", "plateNameShadowY", "plateNameHideDelay",
		"plateNameFadeTime", "hidePlayerHeadNames", unpack(FOREVER and { "plateNameSizeBy", "plateNameSizeFree", "plateNameFarStep", "plateNameCloseY", "plateNameFarY",
			"plateNameCloseSize", "plateNameFarSize" } or { "plateNameY", "plateNameFixedSize", "plateNameFarStep" }) }) do kit.RecordKey(content, key) end
	-- (Names the Cinematic theme turned on, till 2026-12-27, go with it: back as they were, unless Show was changed since.)
	kit.OnReset(content, function()
		if FOREVER then ns.PlateWithin.PutBackRender() end
		local db = DB()
		if (db.nameServiceShowKept or "none") ~= "none" and db.nameTheme ~= "cinematic" then
			if db.nameServiceShow == "name" then db.nameServiceShow = db.nameServiceShowKept end
			db.nameServiceShowKept = "none"
		end
		local f = Frame()
		if f and f.refresh then f.refresh() end
	end)
end

-- The page itself -----------------------------------------------------------------------------------------
function ns.CreateNamePage(kit)
	local canvas, content = kit.CreateScrollPage()
	canvas:Hide()
	P.canvas, P.content = canvas, content
	content.fitTail = 0
	local title = kit.Label(content, "GameFontNormalLarge", L[PAGE])
	local tabs = ns.PageTabs(content, ns.ShowInTabs("names"), ns.ShowInIndex("names", PAGE))
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title, L["How names look on nameplates that show just the name."])
	local switch = kit.PageSwitch(content, "plateNameStyle", L["Enable Page"],
		L["Names look as this page says. When it's off, they look the way the nameplate draws them."], intro, function()
			local f = Frame()
			if f and f.refresh then f.refresh() end
			ns.NameStyleOffNote()
		end)
	ns.MockPageHeader(content, PAGE, title, intro, switch)
	local function MakeBody()
		local root = CreateFrame("Frame", nil, content)
		root:SetPoint("TOPLEFT", content.mockHead or tabs, "BOTTOMLEFT", 0, -15)
		root:SetSize(WIDTH, STAGE + K.GAP + 351) -- (as Nameplate Style's: to the window's bottom, no scroll bar)
		P.root = root
		local stage = CreateFrame("Button", nil, root)
		stage:SetPoint("TOPLEFT")
		stage:SetSize(WIDTH, STAGE)
		stage.zoomSkip = true
		if stage.SetClipsChildren then stage:SetClipsChildren(true) end
		ns.LookDStage(stage)
		stage:SetScript("OnClick", function() if P.view.t ~= "home" then P.Home() end end)
		P.stage = stage
		-- (Whose name the page for all of them shows.)
		P.unit = K.Picker(stage, function(self)
			local list = {}
			for i, row in ipairs(MAIN) do list[i] = { value = row, text = Label(row) } end
			C.OpenList(self, list, P.who, function(row)
				P.who, P.chosen = row, true
				if not PLAYERS[row] then P.SetStreet(false) end
				P.Draw()
			end)
		end, "GameFontHighlightSmall")
		P.unit:SetPoint("TOPRIGHT", -12, -4)
		P.undo = CreateFrame("Button", nil, stage)
		P.undo.words = K.Text(P.undo, "GameFontHighlightSmall", L["Undo"], "LEFT", 0, LOOK.SOFT)
		P.undo:SetSize(P.undo.words:GetStringWidth() + 8, 22)
		P.undo:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
		P.undo:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
		P.undo:SetScript("OnClick", function() Studio.Undo() end)
		P.small = K.Text(stage, "GameFontHighlightSmall", L["Shown smaller"], "BOTTOMRIGHT", -14, LOOK.SOFT)
		for _, corner in ipairs({ P.unit, P.undo }) do corner:SetFrameLevel(stage:GetFrameLevel() + 20) end
		-- (While names aren't styled, by this page's switch or one over it: what that leaves out.)
		local note = K.Text(stage, "GameFontHighlightSmall", "", "TOP", 0, { 1, 0.55, 0.3 })
		note:SetWordWrap(true)
		note:SetWidth(WIDTH - 40)
		note:SetPoint("TOP", 0, -6)
		note:SetText(L["Off: names over heads use the game's own text, with no name colors or styled guild lines, and in CineMode their size changes with distance."])
		note.searchSkip = true
		function ns.NameStyleOffNote()
			P.noted = not ns.NameStyleOn()
			note:SetShown(P.noted)
			P.Draw()
		end
		ns.nameStyleOffText = note -- (Tools/offline/namesoffwarning.lua)
		P.noted = not ns.NameStyleOn()
		note:SetShown(P.noted)
		local under = CreateFrame("Frame", nil, root)
		under:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -K.GAP)
		under:SetPoint("BOTTOMRIGHT")
		P.under = under
		P.shield = CreateFrame("Button", nil, root)
		P.shield:SetAllPoints(under)
		P.shield:SetFrameLevel(under:GetFrameLevel() + 60)
		P.shield:Hide()
		-- Esc, heard only while a page is open under the names, never in a fight.
		local keys = CreateFrame("Frame", nil, root)
		KeysOn, KeysOff = K.Keys(keys, function(key)
			if key ~= "ESCAPE" or P.view.t == "home" or C.ListShown() then return false end
			P.Back()
			return true
		end)
		keys:SetScript("OnEvent", function(_, event)
			if event == "PLAYER_REGEN_DISABLED" then KeysOff() elseif P.view.t ~= "home" then KeysOn() end
		end)
		root:SetScript("OnShow", function()
			keys:RegisterEvent("PLAYER_REGEN_DISABLED")
			keys:RegisterEvent("PLAYER_REGEN_ENABLED")
		end)
		root:SetScript("OnHide", function()
			keys:UnregisterAllEvents()
			KeysOff()
		end)
		if root:IsVisible() then root:GetScript("OnShow")(root) end
		Record(kit, content)
		MakeStands()
		-- (With the page's controls too: a profile switched while it's open. A plain table: Refresh only.)
		kit.AddControl({ owner = stage, debugName = "Name Style page", Refresh = function()
			if stage:IsVisible() then ns.NameStyleOffNote() end
		end })
		canvas:SetScript("OnShow", kit.PageShown(function()
			P.view, P.next = P.next or { t = "home" }, nil
			kit.Refresh()
			C_Timer.After(0, function() P.Go(P.view) end)
		end, content))
	end
	ns.LazyPageBody(canvas, PAGE, MakeBody)
	kit.RegisterSubpage(canvas, PAGE, L[PAGE])
end
end) -- (ns.Module "style")
