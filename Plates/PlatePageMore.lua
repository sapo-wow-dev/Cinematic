-- Cinematic: Nameplates > Style (PlatePage.lua), its Smart lines and Theme's cards.
-- Smart: seven lines over the rows it always had (db.markOrder, <kind>Mark..., Options.lua's grid): Target
-- (target, targetOutOfRange), Mouseover, Focus, Aggro (aggro, aggroother, or the game's own bar color), Far
-- away (allPast30y, allOutOfRange) and Not your kill (tapped). Any other row, and what a line doesn't show:
-- Your own rules, the grid. Nothing's renamed or moved.
-- Theme: Quick's themes (PlateQuickPage.lua) as plates, and Yours: what your plates were before you picked one.
local _, ns = ...
ns.Module("style", function()
local P = ns.platePage
if not P then return end
local L, Studio, CopyTable = ns.L, ns.Studio, P.Copy
local WIDTH, HEAD, PART_H = P.WIDTH, P.HEAD, P.PART_H
local MARKS_PAGE = "Nameplate Marks"

local function DB() return ns.GetDB and ns.GetDB() or ns.db or {} end
-- A row's setting: its saved key, and its value now.
local function Key(kind, name)
	return (kind == "target" and "targetArrow" or kind .. "Mark") .. name
end
local function Val(key)
	local value = DB()[key]
	if value == nil then value = Studio.ProfileDefault(key) end
	return value
end
local function Row(kind, name) return Val(Key(kind, name)) end
local FAR = { "allPast" .. (ns.NEAR_YARDS or 30) .. "y", "allOutOfRange" }

-- The order the rows are asked in, as one setting (Undo puts it back); Has: the row's in it.
local function Has(kind)
	for _, id in ipairs(ns.TargetMarkOrder()) do if id == kind then return true end end
	return false
end
-- (A row missing goes in at its place in the page's order: before the first of the ones after it.)
local ORDER = { "tapped", "targetOutOfRange", "target", "softtarget", "mouseover", "focus", "aggro", "aggroother", FAR[1], FAR[2] }
local function OrderWith(...)
	local order = {}
	for i, id in ipairs(ns.TargetMarkOrder()) do order[i] = id end
	local added = false
	for i = 1, select("#", ...) do
		local kind, there, at = select(i, ...), false, nil
		for _, id in ipairs(order) do there = there or id == kind end
		if not there then
			local after = {}
			for n = #ORDER, 1, -1 do
				if ORDER[n] == kind then break end
				after[ORDER[n]] = true
			end
			for n, id in ipairs(order) do
				local base = ns.MarkRowBase(id)
				if after[id] or base == "others" or kind:find("^all") and not base:find("^aggro") and not after[id]
					and (base == "npc" or base == "npcs" or base == "elite" or base == "all") then
					at = n
					break
				end
			end
			table.insert(order, at or #order + 1, kind)
			added = true
		end
	end
	return added and table.concat(order, ",") or nil
end
local function Show(writes, kind, on)
	if on and not Has(kind) then
		-- (In the order, with any other row added in the same step.)
		writes.kinds = writes.kinds or {}
		writes.kinds[#writes.kinds + 1] = kind
		if not writes.order then
			writes.order = { "markOrder" }
			writes[#writes + 1] = writes.order
		end
		writes.order[2] = OrderWith(unpack(writes.kinds))
	end
	writes[#writes + 1] = { Key(kind, "Show"), on }
end
-- Whether a row's settings are all as they came.
local SETS = { "Style", "Color", "R", "G", "B", "Size", "Opacity", "Bob", "Alpha", "PlateColor", "PlateR", "PlateG", "PlateB",
	"PlateWidth", "PlateHeight" }
local function AsShipped(kind)
	for _, name in ipairs(SETS) do
		local key = Key(kind, name)
		local now, was = Val(key), Studio.ProfileDefault(key)
		if type(now) == "number" and type(was) == "number" then
			if math.abs(now - was) > 0.001 then return false end
		elseif now ~= was then
			return false
		end
	end
	for _, part in ipairs({ "Name", "Bar", "Border" }) do
		if (Val(kind .. "Color" .. part) and true or false) ~= (Studio.ProfileDefault(kind .. "Color" .. part) and true or false) then
			return false
		end
	end
	return true
end

-- Colors ------------------------------------------------------------------------------------------------
local GOLD = { 1, 0.82, 0 }
local function MarkColor(kind)
	local how = Row(kind, "Color")
	if how == "gold" then return GOLD end
	if how == "custom" then return { Row(kind, "R") or 1, Row(kind, "G") or 1, Row(kind, "B") or 1 } end
	return how -- ("reaction", "class")
end
local function BarColor(kind)
	if not Val(kind .. "ColorBar") then return "none" end
	local how = Row(kind, "PlateColor")
	if how == "same" then return MarkColor(kind) end
	if how == "custom" then return { Row(kind, "PlateR") or 1, Row(kind, "PlateG") or 1, Row(kind, "PlateB") or 1 } end
	if how == "gold" then return GOLD end
	if how == nil or how == "-" then return "none" end
	return how
end
local function MarkColorWrites(kind, color)
	return { { Key(kind, "Color"), "custom" }, { Key(kind, "R"), color[1] }, { Key(kind, "G"), color[2] }, { Key(kind, "B"), color[3] } }
end
local function BarColorWrites(kind, color)
	if color == "none" then
		-- (Its name and border may still take the mark's color: only the bar lets go.)
		return { { kind .. "ColorBar", false } }
	end
	return { { kind .. "ColorBar", true }, { Key(kind, "PlateColor"), "custom" }, { Key(kind, "PlateR"), color[1] },
		{ Key(kind, "PlateG"), color[2] }, { Key(kind, "PlateB"), color[3] } }
end
local function Swatch(value) return type(value) == "table" and value or nil end

-- When: Always, In fights, Out of fights; anything else is a rule of yours.
local function WhenOf(kind)
	if not Has(kind) then return "always" end -- (not made yet: as it will be)
	local rules = DB().frameRules
	local rule = type(rules) == "table" and rules[kind .. "When"]
	if rule == nil and ns.RULE_DEFAULTS then rule = ns.RULE_DEFAULTS[kind .. "When"] end
	if type(rule) == "string" and rule:find("%S") then return "custom" end
	if Val(kind .. "When") then return "always" end
	local ticked, last = 0, nil
	for _, word in ipairs(ns.MARK_WHEN_WORDS) do
		if Val(kind .. "When" .. word[2]) then ticked, last = ticked + 1, word[2] end
	end
	if ticked == 1 and last == "Combat" then return "fight" end
	if ticked == 1 and last == "NoCombat" then return "calm" end
	return "custom"
end
local ruleFields = {}
local function RuleField(kind)
	local key = kind .. "When"
	if not ruleFields[key] then
		ruleFields[key] = { noHover = true,
			get = function() return type(DB().frameRules) == "table" and DB().frameRules[key] or nil end,
			set = function(value)
				local db = DB()
				if value == nil and type(db.frameRules) ~= "table" then return end
				db.frameRules = type(db.frameRules) == "table" and db.frameRules or {}
				db.frameRules[key] = value
			end }
	end
	return ruleFields[key]
end
local function WhenWrites(kind, when)
	local writes = { { RuleField(kind), ns.RULE_DEFAULTS and ns.RULE_DEFAULTS[kind .. "When"] and "" or nil },
		{ kind .. "When", when == "always" } }
	for _, word in ipairs(ns.MARK_WHEN_WORDS) do
		writes[#writes + 1] = { kind .. "When" .. word[2], when == "fight" and word[2] == "Combat" or when == "calm" and word[2] == "NoCombat" }
	end
	return writes
end
local function Join(into, more)
	for _, w in ipairs(more) do into[#into + 1] = w end
	return into
end

-- The grid, on one row (its own page, Options.lua).
local function OpenRules()
	ns.OpenOptions(MARKS_PAGE)
end
P.OpenRules = OpenRules
-- Back from the grid: the page at Your own rules.
function P.OpenOwn()
	P.next = { t = "smart", line = "own" }
	ns.OpenOptions("Nameplate Style")
	if P.under and P.under:IsVisible() then P.Go({ t = "smart", line = "own" }) end
end

-- The lines -----------------------------------------------------------------------------------------------
local STYLE_NAMES = { none = "None", arrow = "Arrow", chevron = "Chevron", glow = "Glow" }
local LINES = { "target", "softtarget", "mouseover", "focus", "aggro", "far", "tapped" }
local NAMES = { target = "Target", softtarget = "Soft target", mouseover = "Mouseover", focus = "Focus", aggro = "Aggro",
	far = "Far away", tapped = "Not your kill" }
P.LINES, P.LINE_NAMES = LINES, NAMES
local function On(kind) return Has(kind) and Row(kind, "Show") and true or false end
local function GameAggro() return ns.GamePlateSetting and ns.GamePlateSetting("plateGameThreatBar") and true or false end
local function AggroFrom()
	if On("aggro") or On("aggroother") then return "own" end
	if GameAggro() and P.TickNow("plateGameThreatBar") then return "game" end
end
local function FarKind()
	for _, kind in ipairs(FAR) do if On(kind) then return kind end end
	for _, kind in ipairs(FAR) do if Has(kind) then return kind end end
	return FAR[1]
end
local function LineOn(line)
	if line == "aggro" then return AggroFrom() ~= nil end
	if line == "far" then return On(FarKind()) end
	return On(line)
end
P.LineOn = LineOn
local PINK = { 210 / 255, 100 / 255, 168 / 255 }
local function OwnAggro(writes)
	if AsShipped("aggro") then Join(writes, BarColorWrites("aggro", PINK)) end
	Show(writes, "aggro", true)
	Show(writes, "aggroother", true)
	if GameAggro() then writes[#writes + 1] = { "plateGameThreatBar", "off" } end
	return writes
end
local function FarWrites(kind, alpha, when)
	return Join({ { Key(kind, "Style"), "none" }, { Key(kind, "Alpha"), alpha }, { Key(kind, "PlateColor"), "-" } },
		WhenWrites(kind, when))
end
local farBack -- (Target turned off: whether Out of range was on, for turning it on again this session)
local function TurnWrites(line)
	local on, writes = not LineOn(line), {}
	if line == "aggro" then
		if on then return OwnAggro(writes) end
		if On("aggro") then Show(writes, "aggro", false) end
		if On("aggroother") then Show(writes, "aggroother", false) end
		if GameAggro() then writes[#writes + 1] = { "plateGameThreatBar", "off" } end
	elseif line == "far" then
		local kind = FarKind()
		if on and not Has(kind) then Join(writes, FarWrites(kind, 0.5, "always")) end
		Show(writes, kind, on)
	else
		if line == "target" then
			if on then
				-- (Its bar as the game has it, where the row's never been touched and rules combine.)
				if AsShipped("target") and Val("plateSmartCombine") then writes[1] = { "targetColorBar", false } end
				if farBack then Show(writes, "targetOutOfRange", true) end
			else
				farBack = On("targetOutOfRange")
				if farBack then Show(writes, "targetOutOfRange", false) end
			end
		end
		Show(writes, line, on)
	end
	return writes
end
function P.TurnLine(line)
	P.Write(L[NAMES[line]] .. " > " .. (LineOn(line) and L["Off"] or L["On"]), TurnWrites(line))
end
-- Target's Out of range row: its mark (and, fading, its bar) are the target's, so First one wins shows the same.
local MARK_SET = { "Style", "Color", "R", "G", "B", "Size", "Bob", "Opacity", "AlsoSame" }
local BAR_SET = { "PlateColor", "PlateR", "PlateG", "PlateB" }
local PALE = { 0xF8 / 255, 0xB1 / 255, 1 }
local function OutOfRange()
	if not On("targetOutOfRange") then return "no" end
	local bar = BarColor("targetOutOfRange")
	if type(bar) == "table" and math.abs(bar[1] - PALE[1]) + math.abs(bar[2] - PALE[2]) + math.abs(bar[3] - PALE[3]) < 0.02 then return "pale" end
	return "fade"
end
-- (With: what the target row is about to be, over what it is.)
local function OutWrites(how, with)
	local function Will(key)
		for _, w in ipairs(with or {}) do if w[1] == key then return w[2] end end
		return Val(key)
	end
	local writes = {}
	Show(writes, "targetOutOfRange", how ~= "no")
	if how == "no" then return writes end
	for _, name in ipairs(MARK_SET) do writes[#writes + 1] = { Key("targetOutOfRange", name), Will(Key("target", name)) } end
	if how == "pale" then
		Join(writes, BarColorWrites("targetOutOfRange", PALE))
	else
		writes[#writes + 1] = { "targetOutOfRangeColorBar", Will("targetColorBar") and true or false }
		for _, name in ipairs(BAR_SET) do writes[#writes + 1] = { Key("targetOutOfRange", name), Will(Key("target", name)) } end
	end
	if not with then writes[#writes + 1] = { Key("targetOutOfRange", "Alpha"), 0.5 } end
	return writes
end
local function Marked(kind, writes)
	if kind == "target" and OutOfRange() ~= "no" then Join(writes, OutWrites(OutOfRange(), writes)) end
	return writes
end
local function CustomWhen(kind)
	return function(value)
		if value ~= "custom" then return false end
		if ns.PlateRowEditRule then ns.PlateRowEditRule(kind()) else OpenRules() end
		return true
	end
end
local function WhenRow(kind)
	return { t = "seg", l = "When", all = true, now = function() return WhenOf(kind()) end, lone = "custom", loneName = "Custom",
		onPick = CustomWhen(kind),
		options = function() return { { "always", L["Always"] }, { "fight", L["In fights"] }, { "calm", L["Out of fights"] } } end,
		writes = function(value)
			local writes = WhenWrites(kind(), value)
			if kind() == "target" then Join(writes, WhenWrites("targetOutOfRange", value)) end
			return writes
		end }
end
local function MarkRows(kind)
	local rows = {
		{ t = "seg", l = "Mark", all = true, key = Key(kind, "Style"), now = function() return Row(kind, "Style") end,
			options = function()
				local list = { { "none", L["None"] }, { "arrow", L["Arrow"] }, { "chevron", L["Chevron"] }, { "glow", L["Glow"] } }
				local now = Row(kind, "Style")
				-- (A mark picked in the grid: its own name, there while it's on.)
				if now and not STYLE_NAMES[now] then
					local name = now
					for _, each in ipairs(ns.MARK_STYLE_NAMES or {}) do if each.value == now then name = each.text end end
					list[#list + 1] = { now, name }
				end
				return list
			end,
			writes = function(value) return Marked(kind, { { Key(kind, "Style"), value } }) end },
		{ t = "col", l = "Mark color", all = true, now = function() return MarkColor(kind) end,
			writes = function(value) return Marked(kind, MarkColorWrites(kind, value)) end },
		{ t = "col", l = "Bar color", all = true, key = kind .. "ColorBar", lead = { "none" }, now = function() return BarColor(kind) end,
			writes = function(value) return Marked(kind, BarColorWrites(kind, value)) end },
	}
	if kind == "target" then
		rows[4] = { t = "seg", l = "Out of range", all = true, now = OutOfRange, state = "far",
			options = function() return { { "no", L["No change"] }, { "fade", L["Fade"] }, { "pale", L["Fade and pale"] } } end,
			writes = function(value) return OutWrites(value) end }
	end
	rows[#rows + 1] = WhenRow(function() return kind end)
	return rows
end
local function Own() return AggroFrom() ~= "game" end
local function Game() return AggroFrom() == "game" end
local function LineRows(line)
	if line == "aggro" then
		return {
			{ t = "seg", l = "Colors", all = true, key = "plateGameThreatBar", now = AggroFrom, has = GameAggro,
				options = function() return { { "own", L["Cinematic's"] }, { "game", L["The game's"] } } end,
				writes = function(value)
					if value == "own" then return OwnAggro({}) end
					local writes = {}
					Show(writes, "aggro", false)
					Show(writes, "aggroother", false)
					writes[#writes + 1] = { "plateGameThreatBar", "on" }
					return writes
				end },
			{ t = "col", l = "On you", all = true, key = "aggroColorBar", lead = { "none" }, has = Own, state = "you",
				now = function() return BarColor("aggro") end, writes = function(value) return BarColorWrites("aggro", value) end },
			{ t = "col", l = "On someone else", all = true, key = "aggrootherColorBar", lead = { "none" }, has = Own, state = "other",
				now = function() return BarColor("aggroother") end, writes = function(value) return BarColorWrites("aggroother", value) end },
			{ t = "sw", l = "Progressive", all = true, key = "plateGameThreatProgressive", has = Game, yes = "on", no = "off",
				now = function() return P.TickNow("plateGameThreatProgressive") and "on" or "off" end,
				writes = function(value) return { { "plateGameThreatProgressive", value } } end },
			{ t = "sw", l = "Flash", all = true, key = "plateGameThreatFlash", has = Game, yes = "on", no = "off",
				now = function() return P.TickNow("plateGameThreatFlash") and "on" or "off" end,
				writes = function(value) return { { "plateGameThreatFlash", value } } end },
		}
	elseif line == "far" then
		return {
			{ t = "seg", l = "Starts at", all = true, now = FarKind,
				options = function() return { { FAR[1], L["About 30 yards"] }, { FAR[2], L["Out of range"] } } end,
				writes = function(value)
					local was = FarKind()
					if value == was then return {} end
					local when = WhenOf(was)
					local writes = FarWrites(value, Row(was, "Alpha") or 0.5, when == "custom" and "always" or when)
					Show(writes, value, true)
					Show(writes, was, false)
					return writes
				end },
			{ t = "slide", l = "Opacity", id = Key(FAR[1], "Alpha"), all = true, min = 0.1, max = 0.9, step = 0.05, scale = 100, unit = "%",
				now = function() return Has(FarKind()) and Row(FarKind(), "Alpha") or 0.5 end,
				writes = function(value) return { { Key(FarKind(), "Alpha"), value } } end },
			WhenRow(FarKind),
		}
	elseif line == "tapped" then
		return {
			{ t = "col", l = "Bar color", all = true, lead = { "none" }, now = function() return BarColor("tapped") end,
				writes = function(value) return BarColorWrites("tapped", value) end },
			WhenRow(function() return "tapped" end),
		}
	end
	return MarkRows(line)
end
-- What a line's row has set that the line doesn't show ("+2"): its row in the grid has it.
local HIDDEN = { target = { "Size", "Opacity", "Bob", "Alpha", "PlateWidth", "PlateHeight" }, tapped = { "Style", "Alpha", "PlateWidth", "PlateHeight" },
	aggro = { "Style", "Alpha", "PlateWidth", "PlateHeight" }, far = { "PlateWidth", "PlateHeight" } }
local function Extras(line)
	local n = 0
	local kinds = line == "aggro" and { "aggro", "aggroother" } or { line == "far" and FarKind() or line }
	for _, kind in ipairs(kinds) do
		for _, name in ipairs(HIDDEN[line] or HIDDEN.target) do
			local now, was = Row(kind, name), Studio.ProfileDefault(Key(kind, name))
			if now ~= was and not (type(now) == "number" and type(was) == "number" and math.abs(now - was) < 0.001) then n = n + 1 end
		end
		if ns.PlateRowHasLook and ns.PlateRowHasLook(kind) then n = n + 1 end
	end
	return n
end
P.LineExtras = Extras

-- The rows no line covers, in their order.
local COVERED = { target = true, targetOutOfRange = true, softtarget = true, mouseover = true, focus = true, aggro = true, aggroother = true,
	tapped = true, others = true, [FAR[1]] = true, [FAR[2]] = true }
local function OwnRules()
	local list, on = {}, 0
	for _, kind in ipairs(ns.TargetMarkOrder()) do
		if not COVERED[kind] then
			list[#list + 1] = kind
			if Row(kind, "Show") then on = on + 1 end
		end
	end
	return list, on
end
P.OwnRules = OwnRules

local function Summary(line)
	if not LineOn(line) then return "" end
	if line == "aggro" then
		if AggroFrom() == "game" then return L["The game's"] end
		return "", { Swatch(BarColor("aggro")) or Swatch(BarColor("aggroother")),
			Swatch(BarColor("aggro")) and Swatch(BarColor("aggroother")) or nil }
	elseif line == "far" then
		return math.floor((Row(FarKind(), "Alpha") or 1) * 100 + 0.5) .. " %"
	elseif line == "tapped" then
		return "", { Swatch(BarColor("tapped")) }
	end
	local style = Row(line, "Style")
	local bar = Swatch(BarColor(line))
	if style == "none" then return "", { bar } end
	return STYLE_NAMES[style] and L[STYLE_NAMES[style]] or "", { Swatch(MarkColor(line)) or bar, Swatch(MarkColor(line)) and bar or nil }
end
P.LineSummary = Summary

-- The lines on the home page. Smart's own switch off: one row, Smart, to turn it on.
function P.MakeSmartHome(page)
	local title = P.Title(page.panel, P.COL_X, L["Change it for"])
	page.titles[#page.titles + 1] = title
	local box = P.Column(page.panel, P.TITLE_H, (#LINES + 1) * PART_H, P.COL_X, P.COL_W)
	local lines = {}
	for i, line in ipairs(LINES) do
		lines[line] = P.Line(box, i, PART_H, L[NAMES[line]], function() P.Go({ t = "smart", line = line }) end,
			function() P.TurnLine(line) end)
	end
	local own = P.Line(box, #LINES + 1, PART_H, L["Your own rules"], function() P.Go({ t = "smart", line = "own" }) end)
	local offBox = P.Column(page.panel, P.TITLE_H, PART_H, P.COL_X, P.COL_W)
	local function TurnSmart() P.Write(L["Smart"] .. " > " .. L["On"], { { "plateMarks", true } }) end
	local off = P.Line(offBox, 1, PART_H, L["Smart"], TurnSmart, TurnSmart)
	off.arrow:Hide()
	page.lines, page.own, page.smartOff = lines, own, off
	return function()
		local on = Val("plateMarks") ~= false
		box:SetShown(on)
		title:SetShown(on)
		offBox:SetShown(not on)
		if not on then return end
		for _, line in ipairs(LINES) do
			lines[line].switch:SetValue(LineOn(line))
			lines[line]:SetSummary(Summary(line))
		end
		local _, count = OwnRules()
		own:SetSummary(count > 0 and tostring(count) or "")
	end
end

-- A line's page.
local pointedLine
local function MakeLine(line)
	local page = P.NewPage("smart." .. line)
	page.head = P.Head(page, P.Back)
	page.head.onSwitch = function() P.TurnLine(line) end
	local rows = LineRows(line)
	rows[#rows + 1] = { t = "nav", l = "More", all = true, has = function() return Extras(line) > 0 end,
		sum = function() return "+" .. Extras(line) end }
	page.box = P.RowBox(page, HEAD, rows, OpenRules, function(row)
		if pointedLine ~= row.state then
			pointedLine = row.state
			P.DrawStage()
		end
	end)
	function page:Refresh()
		P.allOnly = true
		local on = LineOn(line)
		self.head:Set(L[NAMES[line]], on)
		self.box:Refresh(not on)
	end
	return page
end
function P.MakeSmartStands()
	for _, line in ipairs(LINES) do
		P.Stand({ t = "smart", line = line }, NAMES[line], nil)
		for _, row in ipairs(LineRows(line)) do P.Stand({ t = "smart", line = line }, NAMES[line], row) end
	end
	P.Stand({ t = "smart", line = "own" }, NAMES.own or "Your own rules", { l = "When rules overlap", key = "plateSmartCombine" })
end
-- A row's name as the grid has it (its page made for it, the first time a rule is listed).
local function RuleName(kind)
	if not ns.PlateRowLabel then
		pcall(ns.MakeLazyPages, "a rule's name", { { canvas = ns.SettingsPageCanvas(MARKS_PAGE) } })
	end
	return ns.PlateRowLabel and ns.PlateRowLabel(kind) or L[ns.SMART_ROW_NAMES[kind] or kind]
end
-- Your own rules: the other rows with their switches, how overlapping ones go, and the grid.
local MAX_RULES = 4
local function MakeOwn()
	local page = P.NewPage("smart.own")
	page.head = P.Head(page, P.Back)
	page.box = P.RowBox(page, HEAD, {
		{ t = "seg", l = "When rules overlap", all = true, now = function() return Val("plateSmartCombine") and "combine" or "first" end,
			options = function() return { { "combine", L["Combine"] }, { "first", L["First one wins"] } } end,
			writes = function(value) return { { "plateSmartCombine", value == "combine" } } end },
		{ t = "nav", l = "Edit rules", all = true } }, OpenRules)
	page.list = P.Box(page, HEAD + 2 * P.ROW_H + 10, P.ROW_H)
	page.rows = {}
	function page:Refresh()
		P.allOnly = true
		self.head:Set(L["Your own rules"])
		self.box:Refresh()
		local rules = OwnRules()
		local n = math.min(#rules, MAX_RULES)
		for i = 1, n do
			local row = self.rows[i]
			if not row then
				row = P.Line(self.list, i, P.ROW_H, "", OpenRules, function(on)
					local kind = self.rows[i].kind
					P.Write(self.rows[i].name:GetText() .. " > " .. (on and L["On"] or L["Off"]), { { Key(kind, "Show"), on } })
				end)
				self.rows[i] = row
			end
			row.kind = rules[i]
			row.name:SetText(RuleName(rules[i]))
			row.switch:SetValue(Row(rules[i], "Show"))
			row:Show()
		end
		for i = n + 1, #self.rows do self.rows[i]:Hide() end
		self.list:SetHeight(math.max(1, n) * P.ROW_H)
		self.list:SetShown(n > 0)
	end
	return page
end
function P.MAKE.smart(view)
	pointedLine = nil
	if view.line == "own" then return MakeOwn() end
	return MakeLine(view.line)
end
-- What the plate on the stage shows on a line's page: its row, its opacity.
function P.SmartEffect(states)
	local line = P.view.line
	if line == "own" or not LineOn(line) then return "others", 1 end
	if line == "far" then return "others", Row(FarKind(), "Alpha") or 1 end
	if line == "tapped" then
		states.tapped = true
		return "tapped", 1
	elseif line == "aggro" then
		if AggroFrom() == "game" then states.aggro = true return "others", 1 end
		return pointedLine == "other" and "aggroother" or "aggro", 1
	end
	states[line] = line ~= "mouseover" and line ~= "softtarget" or nil
	if line == "target" and pointedLine == "far" and OutOfRange() ~= "no" then
		return "targetOutOfRange", Row("targetOutOfRange", "Alpha") or 1
	end
	return line, 1
end

-- Theme -----------------------------------------------------------------------------------------------------
-- Yours: what a theme writes, as it was before one was picked over plates that weren't a theme's; the kinds'
-- own values and the layouts whole. Kept till a theme's picked over changed plates again.
local NONE = "\1none"
local function Snapshot()
	local db, kept = DB(), { values = {} }
	for _, key in ipairs(ns.PlateQuickKeys()) do
		local function Keep(at)
			local value = db[at]
			if value == nil then value = NONE end
			kept.values[at] = value
		end
		Keep(key)
		if key:find("^plateCast") then Keep(key .. "_PLATE") end
	end
	kept.types = type(db.plateTypes) == "table" and CopyTable(db.plateTypes) or nil
	kept.layout = type(db.plateLayoutData) == "table" and CopyTable(db.plateLayoutData) or nil
	return kept
end
-- (A whole table as one setting, for an Undo step.)
local function Whole(key)
	return { noHover = true,
		get = function() local now = DB()[key] return type(now) == "table" and CopyTable(now) or nil end,
		set = function(value) DB()[key] = type(value) == "table" and CopyTable(value) or nil end }
end
local TYPES, LAYOUT, YOURS = Whole("plateTypes"), Whole("plateLayoutData"), Whole("plateThemeYours")
local function Edited()
	local _, edited = ns.PlateQuickThemeNow()
	return edited or (type(DB().plateTypes) == "table" and next(DB().plateTypes) ~= nil) or false
end
local function NameOf(theme) return theme.key == "game" and L["Default"] or theme.name end
-- The look kept as Yours, or nil (a profile without one has an empty table: Profiles.lua's lists).
local function YoursKept()
	local kept = DB().plateThemeYours
	return type(kept) == "table" and next(kept) ~= nil and kept or nil
end
local function ThemeList()
	local list = {}
	for _, theme in ipairs(ns.PLATE_QUICK_THEMES) do list[#list + 1] = { theme.key, NameOf(theme) } end
	if Edited() or YoursKept() then list[#list + 1] = { "yours", L["Yours"] } end
	return list
end
local function ThemeOn(key)
	if key == "yours" then return Edited() end
	return not Edited() and ns.PlateQuickThemeNow() == key
end
function P.ThemeName()
	if Edited() then return L["Yours"] end
	local now = ns.PlateQuickThemeNow()
	for _, theme in ipairs(ns.PLATE_QUICK_THEMES) do if theme.key == now then return NameOf(theme) end end
	return ""
end
-- A theme's writes, the settings as they were after (working them out leaves empty layouts behind).
local function ThemeWrites(key)
	local db = DB()
	if key == "yours" then
		local kept, writes = YoursKept(), {}
		if Edited() or not kept then return nil end
		for at, value in pairs(kept.values or {}) do
			if value == NONE then value = nil end
			writes[#writes + 1] = { at, value }
		end
		writes[#writes + 1] = { LAYOUT, kept.layout }
		writes[#writes + 1] = { TYPES, kept.types }
		return writes
	end
	local types, layout = db.plateTypes, type(db.plateLayoutData) == "table" and CopyTable(db.plateLayoutData) or nil
	db.plateTypes = nil
	local ok, list = pcall(ns.PlateQuickThemeWrites, key)
	db.plateTypes, db.plateLayoutData = types, layout
	if not ok then error(list, 0) end
	local writes = { { TYPES, nil } }
	for _, w in ipairs(P.Retarget("all", list)) do writes[#writes + 1] = w end
	return writes
end
function P.PickTheme(key)
	if ThemeOn(key) then return end
	local kept = key ~= "yours" and Edited() and Snapshot() or nil
	local writes = ThemeWrites(key)
	if not writes then return end
	if kept then table.insert(writes, 1, { YOURS, kept }) end
	local name = L["Yours"]
	for _, theme in ipairs(ns.PLATE_QUICK_THEMES) do if theme.key == key then name = NameOf(theme) end end
	P.Write(L["Theme"] .. " > " .. name, writes)
end
-- One small plate dressed with a theme's values, which are never saved: put on, drawn, put back, in one go.
local CARD_W, CARD_H = math.floor((WIDTH - 24) / 3), 94
local function Dress(holder, key)
	local db = DB()
	local writes = ThemeWrites(key) or {}
	P.DrawStage() -- (working it out measured the theme on the big plate)
	local types, layout = db.plateTypes, db.plateLayoutData
	db.plateLayoutData = type(layout) == "table" and CopyTable(layout) or nil
	if writes[1] then db.plateTypes = type(types) == "table" and CopyTable(types) or nil end
	local was = {}
	for i, w in ipairs(writes) do
		if type(w[1]) == "table" then
			if w[1].saved and w[1].scope == "all" then was[i] = { w[1].saved, db[w[1].saved] } end
			w[1].set(w[2])
		else
			was[i] = { w[1], db[w[1]] }
			db[w[1]] = w[2]
		end
	end
	-- (Its debuffs' numbers kept as the theme has them: every plate's are looked at again after, by your settings.)
	local plate = holder.gamePlate
	if plate and ns.PlateAuraNumbersShown then
		plate.auraNumbers = nil
		plate.auraNumbers = ns.PlateAuraNumbersShown(plate)
		ns.plateAuraWork.pictures = true
	end
	local ok, err = pcall(ns.PlatePreviewFit, holder, CARD_W, CARD_H, 6)
	for i = #writes, 1, -1 do if was[i] then db[was[i][1]] = was[i][2] end end
	db.plateTypes, db.plateLayoutData = types, layout
	if ns.BumpSettings and #writes > 0 then ns.BumpSettings() end
	if not ok then error(err, 0) end
end
function P.MAKE.theme()
	local page = P.NewPage("theme")
	page.head = P.Head(page, P.Back)
	page.cards = {}
	local queue, runner = {}, CreateFrame("Frame", nil, page)
	runner:Hide()
	-- (One a frame: working a theme out measures the plate, about 25 ms.)
	runner:SetScript("OnUpdate", function(self)
		local card = table.remove(queue, 1)
		if not card then return self:Hide() end
		Dress(card.holder, card.key)
	end)
	local function Card(i)
		local card = CreateFrame("Button", nil, page)
		card:SetSize(CARD_W, CARD_H + 24)
		card:SetPoint("TOPLEFT", ((i - 1) % 3) * (CARD_W + 12), -HEAD - 2 - math.floor((i - 1) / 3) * (CARD_H + 36))
		card.words = P.Text(card, P.NAME_FONT, "", "BOTTOM", 0)
		-- (Its picture, the stage again; a gold edge on the one you have.)
		local pic = CreateFrame("Frame", nil, card)
		pic:SetPoint("TOPLEFT")
		pic:SetPoint("BOTTOMRIGHT", 0, 24)
		card.pic = pic
		function card:Paint(over)
			ns.RoundBox(pic, { 0.12, 0.15, 0.175 }, self.on and GOLD or over and { 0.5, 0.5, 0.52 } or { 0.2, 0.23, 0.25 }, 10)
			if self.on then self.words:SetTextColor(1, 0.82, 0) else self.words:SetTextColor(1, 1, 1) end
		end
		card:SetScript("OnEnter", function(self) self:Paint(true) end)
		card:SetScript("OnLeave", function(self) self:Paint() end)
		card:SetScript("OnClick", function(self) P.PickTheme(self.key) end)
		if not ns.isRetail then
			local holder = ns.MakePlateRowLookPreview(card.pic, CARD_W, "others", { oneList = true })
			holder:ClearAllPoints()
			holder:SetPoint("TOPLEFT")
			holder:SetSize(CARD_W, CARD_H)
			holder:EnableMouse(false)
			holder.zoomSkip, holder.noAutoFit, holder.plainStage, holder.iconRows = true, true, true, true
			holder.lookD, holder.ownReserve, holder.ownGuides, holder.hideUnits = true, true, true, true
			holder.fitToHeight, holder.maxScale, holder.still = true, 1, true
			holder.states, holder.sample = { casting = true, debuffs = true }, 1
			for _, piece in ipairs({ holder.sceneButton, holder.unitDropdown, holder.stateDropdown }) do
				if piece then
					piece:Hide()
					piece:SetScript("OnShow", piece.Hide)
				end
			end
			-- (Drawn only through Dress: shown again or a plain redraw would bring your own look back.)
			holder:SetScript("OnShow", nil)
			card.holder = holder
		else
			-- (No plate to draw here: its name alone in the box.)
			card:SetHeight(40)
			card:SetPoint("TOPLEFT", ((i - 1) % 3) * (CARD_W + 12), -HEAD - 2 - math.floor((i - 1) / 3) * 52)
			card.pic:SetPoint("BOTTOMRIGHT")
			card.words:SetParent(card.pic)
			card.words:ClearAllPoints()
			card.words:SetPoint("CENTER", card.pic)
		end
		page.cards[i] = card
		return card
	end
	function page:Refresh()
		self.head:Set(L["Theme"])
		local list = ThemeList()
		wipe(queue)
		for i, theme in ipairs(list) do
			local card = self.cards[i] or Card(i)
			card.key, card.on = theme[1], ThemeOn(theme[1])
			card.words:SetText(theme[2])
			card:Paint()
			card:Show()
			if card.holder then queue[#queue + 1] = card end
		end
		for i = #list + 1, #self.cards do self.cards[i]:Hide() end
		runner:Show()
	end
	page.queue, page.Dress = queue, Dress -- (the tests read them)
	return page
end

function P.RecordMore()
	local kit, content = P.kit, P.content
	for _, key in ipairs({ "plateSmartCombine", "plateQuickTheme", "markOrder", "plateGameThreatBar", "plateGameThreatFlash",
		"plateGameThreatProgressive" }) do kit.RecordKey(content, key) end
	for _, kind in ipairs({ "target", "targetOutOfRange", "softtarget", "mouseover", "focus", "aggro", "aggroother", "tapped" }) do
		kit.RecordKey(content, Key(kind, "Show"))
		for _, name in ipairs(SETS) do kit.RecordKey(content, Key(kind, name)) end
		kit.RecordKey(content, kind .. "ColorBar")
		kit.RecordKey(content, kind .. "When")
		for _, word in ipairs(ns.MARK_WHEN_WORDS) do kit.RecordKey(content, kind .. "When" .. word[2]) end
	end
end
end) -- (ns.Module "style")
