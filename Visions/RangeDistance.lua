-- Cinematic: Range Vision's Distance, a color for each range (Papyrus, 2027-01-02: several spells; the plan and the mock:
-- Tools/range-distance-colors-plan.md). The words take the color of the closest range your target is inside; past them all,
-- the out of range color.
-- The farthest range is the distance's row itself (Visions/RangeHint.lua: its spell, its two colors, its When), so with no
-- other one it's as it always was. The closer ones: one setting a place and class, "id:color" joined by commas. An id is an
-- attack's, "melee", "talents" or "auto" as a row's own, or a plain distance (-20: 20 yd).
-- Cost: nothing with no closer range. With some: each asked till one says yes, 4 times a second with the distance (10 with a
-- plain distance as the farthest), 0.0034 ms a question; the list read again only after a setting or your bars changed.
local _, ns = ...
ns.Module("visions", function()
local DEFAULTS = ns.DEFAULTS
local Y = ns.RangeYards
local D = {}
ns.RangeDistance = D
D.MOST = 5 -- (ranges in a place, the farthest one too)
local FAMILIES = { "You", "Plate", "Frame" }
for _, family in ipairs(FAMILIES) do
	DEFAULTS["rangeYards" .. family .. "Off"] = false -- (its Show: Off, all else kept)
	for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK",
		"MONK", "DRUID", "DEMONHUNTER", "EVOKER" }) do
		DEFAULTS["rangeYards" .. family .. "Ranges" .. class] = ""
	end
end

local keys, offKeys, familyOf = {}, {}, {}
function D.Key(family)
	local key = keys[family]
	if key then return key end
	local _, class = UnitClass("player")
	if not class then return "rangeYards" .. family .. "RangesWARRIOR" end -- (not kept: no class yet)
	key = "rangeYards" .. family .. "Ranges" .. class
	keys[family] = key
	return key
end
for _, family in ipairs(FAMILIES) do
	for _, slot in ipairs(ns.RANGE_SLOTS_OF[family]) do offKeys[slot], familyOf[slot] = "rangeYards" .. family .. "Off", family end
end
D.OFF_KEY = offKeys
function D.Off(slot)
	local db = ns.db
	return db ~= nil and db[offKeys[slot]] == true
end
local function Text(family)
	local db = ns.db
	local text = db and db[D.Key(family)]
	return type(text) == "string" and text or ""
end

-- A place's ranges, the closest first: { ask, spell, yards, r, g, b }, the row's own with base = true and no color here (its
-- settings have it). One with no attack now (melee, none on your bars) is left out, kept in list.lost to be written back; so is
-- one past the most (five picked while it had none: it was dropped as it came back). The row's own stays, last, its yards nil.
-- Filled into list.
local function Closer(a, b)
	if a.yards ~= b.yards then
		if not a.yards then return false end
		return not b.yards or a.yards < b.yards
	end
	return not a.base and b.base or false
end
function D.Read(family, slot, list)
	list = list or {}
	local count = 0
	list.lost = nil
	local function Add(ask, spell, base, r, g, b)
		local yards = spell and (Y.Of(spell) or ns.RangeSpellReach(spell)) or nil
		if not yards and not base then return false end
		count = count + 1
		local step = list[count] or {}
		list[count] = step
		step.ask, step.spell, step.yards, step.base, step.r, step.g, step.b = ask, spell, yards, base, r, g, b
		return true
	end
	for id, color in Text(family):gmatch("([%w%-]+):(%x%x%x%x%x%x)") do
		local ask = tonumber(id) or id
		local r, g, b = color:match("(..)(..)(..)")
		if count >= D.MOST - 1 or not Add(ask, Y.SpellOf(ask), nil, tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255) then
			list.lost = (list.lost and list.lost .. "," or "") .. id .. ":" .. color
		end
	end
	Add(ns.RangeRowSpell(slot), ns.RangeHintChosenSpell(slot), true)
	for i = #list, count + 1, -1 do list[i] = nil end
	table.sort(list, Closer)
	return list
end
-- Written back: the farthest is the row's own, the rest the setting's. Gives the farthest if it's another one now.
function D.Write(family, slot, list)
	table.sort(list, Closer)
	local last, words = list[#list], {}
	for i = 1, #list - 1 do
		local step = list[i]
		words[i] = ("%s:%02x%02x%02x"):format(step.ask, math.floor(step.r * 255 + 0.5), math.floor(step.g * 255 + 0.5),
			math.floor(step.b * 255 + 0.5))
	end
	words[#words + 1] = list.lost
	ns.GetDB()[D.Key(family)] = table.concat(words, ",")
	if last.base and last.ask == ns.RangeRowSpell(slot) then return nil end
	ns.SetRangeRowSpell(slot, last.ask)
	return last
end

-- In play ------------------------------------------------------------------------------------------------------------------
local live = { You = {}, Plate = {}, Frame = {} }
function D.Refresh() for _, family in ipairs(FAMILIES) do live[family].bars, live[family].farBars = nil, nil end end
function D.Has(family) return Text(family) ~= "" end
-- The farthest of a distance's closer ranges, for a row with no attack of its own; nil: not a distance, or none. Read again only
-- after a setting or your bars changed.
function D.Farthest(slot)
	local family = familyOf[slot]
	local db = ns.db
	if not (family and db and db[ns.RANGE_ROW_CHOICE[slot]] == "yards") then return nil end
	local own, bars = live[family], Y.Bars()
	if own.farBars ~= bars then
		own.farBars, own.far = bars, nil
		own.farList = D.Read(family, slot, own.farList)
		for _, step in ipairs(own.farList) do if not step.base then own.far = step.spell end end
	end
	return own.far
end
-- The closest range your target is inside: it, false (past them all), or nil (no answer yet). from: the row that shows the
-- words (ns.RangeState.places).
function D.Inside(family, from)
	local own = live[family]
	local bars = Y.Bars()
	if own.bars ~= bars or own.slot ~= from.slot then
		own.bars, own.slot = bars, from.slot
		own.list = D.Read(family, from.slot, own.list)
	end
	local known = false
	for i = 1, #own.list do
		local step = own.list[i]
		local within
		if step.base and not from.onPress then within = from.reaches
		elseif step.spell then within = Y.Ask(step.spell) end
		if within then return step end
		if within == false then known = true end
	end
	if known then return false end
	return nil
end
-- The same on the page's picture, by how far its enemy is.
function D.At(list, yards)
	for i = 1, #list do if yards <= (list[i].yards or 5) then return list[i] end end -- (5: the picture's for no attack)
	return false
end

-- The page's group: Distance beside Looks (Visions/RangePage.lua makes it and gives it what it shares, o). ----------------
local BAR, LINE_H, ALONG, EDGE = 16, 88, 524, 14 -- (the line: its bar, its height, how long it is, and its margin)
local FAR, STOP = 50, 28 -- (the yards it goes to; a spell on it)
local PLAIN = { always = true, out = true, ["in"] = true }
-- (For a new range once the page's dots are all used: green, orange, violet, pink, teal, brown, more than five ranges and the
-- out of range color can take.)
local MORE_COLORS = { { "Green", 0.4, 0.85, 0.35 }, { "Orange", 1, 0.5, 0.1 }, { "Violet", 0.64, 0.45, 1 }, { "Pink", 1, 0.55, 0.8 },
	{ "Teal", 0.1, 0.65, 0.55 }, { "Brown", 0.7, 0.45, 0.25 } }
function D.MakePage(o)
	local P, kit, L, C = o.P, o.kit, ns.L, ns.CardColors()
	local Words, Lit = P.Words, P.Lit
	local page = { sel = 1 }
	local list = {}
	local function Slot() return o.slot(o.view()) end
	local function On() return Slot() ~= nil and not D.Off(Slot()) end
	local function Front() return o.open() and not o.deep() end
	local function Editing() return Front() and On() end
	local function Steps()
		if On() then D.Read(o.view(), Slot(), list) end
		return list
	end
	local function Out() return page.sel > #list end
	-- A range's color: the row's own two are in its settings.
	local function ColorOf(step)
		if step and not step.base then return step.r, step.g, step.b end
		return o.colorOf(Slot(), ns.RANGE_MARK_KEYS[o.view()], step ~= nil)
	end
	-- Every range with its color filled in, to change and write back.
	local function Whole()
		for _, step in ipairs(Steps()) do step.r, step.g, step.b = ColorOf(step) end
		return list
	end
	local function Write()
		local view, slot = o.view(), Slot()
		local last = D.Write(view, slot, list)
		if last then o.setColor(slot, ns.RANGE_MARK_KEYS[view], true, last.r, last.g, last.b) end
	end
	local function NameOf(step)
		if type(step.ask) == "number" and step.ask < 0 then return nil end
		return step.spell and ns.RangeSpellName(step.spell) or L["None"]
	end
	local function Yards(step) return step.yards and L["%d yd"]:format(step.yards) or "" end

	-- The line: from you out, a color up to each range, the last one past them all.
	local card = P.Card({ when = Editing })
	local line = card:Part(CreateFrame("Frame", nil, card.frame))
	line.zones, line.stops = {}, {}
	local function Choose(i)
		page.sel = i
		o.settle()
	end
	local function Zone(i)
		local zone = CreateFrame("Button", nil, line)
		zone:SetHeight(BAR + 10)
		zone.fill = zone:CreateTexture(nil, "ARTWORK")
		zone.fill:SetHeight(BAR)
		-- (Its two ends round: a disc under the first's and the last's.)
		zone.cap = zone:CreateTexture(nil, "ARTWORK")
		zone.cap:SetTexture(ns.HELP_DISC)
		zone.cap:SetSize(BAR * 32 / 28, BAR * 32 / 28) -- (the disc is 28 of its picture's 32: as tall as the bar, run q6e58)
		zone.mark = zone:CreateTexture(nil, "ARTWORK")
		zone.mark:SetHeight(3)
		zone.mark:SetPoint("BOTTOMLEFT", 0, -1)
		zone.mark:SetPoint("BOTTOMRIGHT", 0, -1)
		zone.mark:SetColorTexture(1, 0.82, 0, 1)
		zone:SetScript("OnClick", function() Choose(i) end)
		o.tip(zone, function()
			local step = list[i]
			if not step then return L["Out of range"] end
			return NameOf(step) or Yards(step), NameOf(step) and Yards(step) or nil
		end)
		line.zones[i] = zone
		return zone
	end
	local function Stop(i)
		local stop = CreateFrame("Button", nil, line)
		stop:SetSize(STOP, STOP)
		stop.icon = stop:CreateTexture(nil, "ARTWORK")
		stop.icon:SetSize(24, 24)
		stop.icon:SetPoint("CENTER")
		stop.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		stop.number = Words(stop, "GameFontHighlightSmall", "CENTER")
		stop.yards = Words(line, "GameFontHighlightSmall", "TOPLEFT")
		stop.yards:ClearAllPoints()
		stop.yards:SetPoint("TOP", stop, "BOTTOM", 0, -30)
		stop.yards:SetTextColor(0.62, 0.62, 0.65)
		Lit(stop)
		stop:SetScript("OnClick", function() Choose(i) end)
		o.tip(stop, function() return NameOf(list[i]) or Yards(list[i]), NameOf(list[i]) and Yards(list[i]) or nil end)
		line.stops[i] = stop
		return stop
	end
	local function XOf(yards) return EDGE + math.min(FAR, yards or 40) / FAR * ALONG end
	line.now = line:CreateTexture(nil, "OVERLAY", nil, 7)
	line.over = CreateFrame("Frame", nil, line) -- (the picture's enemy on it)
	line.over:SetFrameLevel(line:GetFrameLevel() + 8)
	line.over:SetSize(2, BAR + 8)
	line.now:SetParent(line.over)
	line.now:SetAllPoints(line.over)
	line.now:SetColorTexture(1, 1, 1, 1)
	local plus = o.button(line, STOP, function() page.Add() end)
	plus:SetHeight(STOP)
	plus.words:SetFontObject("GameFontNormalLarge")
	plus.words:SetText("+")
	plus:SetPoint("TOPRIGHT", -EDGE, -8)
	kit.Tooltip(plus, L["Add a range"])
	function page.Moved(yards)
		if line.at == yards or not line:IsShown() then return end
		line.at = yards
		line.over:SetPoint("CENTER", line, "TOPLEFT", XOf(yards), -48)
	end
	local spots = {}
	function line.fit()
		Steps()
		page.sel = math.max(1, math.min(page.sel, #list + 1))
		-- (Spells of near ranges side by side, never on each other or on the +.)
		local most = EDGE + ALONG - STOP / 2 - (#list < D.MOST and STOP + 4 or 0)
		for i, step in ipairs(list) do spots[i] = math.max(XOf(step.yards), i > 1 and spots[i - 1] + STOP + 2 or 0) end
		for i = #list, 1, -1 do
			spots[i] = math.min(spots[i], most)
			most = spots[i] - STOP - 2
		end
		local from = EDGE
		for i = 1, #list + 1 do
			local step, zone = list[i], line.zones[i] or Zone(i)
			local first, last = i == 1, step == nil
			local to = step and math.max(from, XOf(math.min(step.yards or 40, FAR - 2))) or EDGE + ALONG
			local r, g, b = ColorOf(step)
			zone:SetShown(to > from)
			zone:SetWidth(math.max(1, to - from))
			zone:ClearAllPoints()
			zone:SetPoint("LEFT", line, "TOPLEFT", from, -48)
			zone.fill:ClearAllPoints()
			zone.fill:SetPoint("LEFT", first and BAR / 2 or 0, 0)
			zone.fill:SetPoint("RIGHT", last and -BAR / 2 or 0, 0)
			zone.fill:SetColorTexture(r, g, b, 1)
			zone.cap:SetShown(first or last)
			zone.cap:ClearAllPoints()
			zone.cap:SetPoint(first and "LEFT" or "RIGHT", (first and -1 or 1) * BAR * 2 / 28, 0)
			zone.cap:SetVertexColor(r, g, b)
			zone.mark:SetShown(i == page.sel)
			from = to
			if step then
				local stop = line.stops[i] or Stop(i)
				local plain = NameOf(step) == nil
				ns.CardBox(stop, C.RAISED, i == page.sel and C.PICK_EDGE or C.EDGE, 6)
				stop.icon:SetShown(not plain)
				if not plain then stop.icon:SetTexture(ns.RangeSpellTexture(step.spell)) end
				stop.number:SetText(plain and step.yards or "")
				stop.yards:SetText(Yards(step))
				stop.yards:Show()
				stop:ClearAllPoints()
				stop:SetPoint("TOP", line, "TOPLEFT", spots[i], -8)
				stop:Show()
			end
		end
		for i = #list + 2, #line.zones do line.zones[i]:Hide() end
		for i = #list + 1, #line.stops do
			line.stops[i]:Hide()
			line.stops[i].yards:Hide()
		end
		plus:SetShown(#list < D.MOST)
		line.at = nil
		page.Moved(o.distance())
		return LINE_H
	end

	-- The picked one's range and color.
	local function Now() local step = list[page.sel] return step and step.ask, false end
	local function Taken(yards, but)
		for i, step in ipairs(list) do if i ~= but and step.yards == yards then return true end end
		return false
	end
	local function Put(ask)
		local i = page.sel
		if not Whole()[i] then return end
		local spell = Y.SpellOf(ask)
		local yards = spell and (Y.Of(spell) or ns.RangeSpellReach(spell))
		if not yards then return end
		local step = list[i]
		step.ask, step.spell, step.yards = ask, spell, yards
		Write()
		Steps()
		for n, each in ipairs(list) do if each.ask == ask then page.sel = n end end
	end
	local function Choices()
		if not On() then return {} end
		local now, found = Now(), false
		local all = { { title = L["Spells"] } }
		local function Add(value, text, yards)
			found = found or value == now
			all[#all + 1] = { value = value, text = text, yards = yards,
				enabled = function() return value == Now() or yards ~= nil and not Taken(yards, page.sel) end }
		end
		for _, each in ipairs(ns.RangeHintChoices(Slot())) do
			Add(each.value, each.yards and ("%s, %s"):format(each.text, L["%d yd"]:format(each.yards)) or each.text, each.yards)
		end
		local step = list[page.sel]
		if step and not found and NameOf(step) then Add(now, NameOf(step) .. ", " .. Yards(step), step.yards) end
		all[#all + 1] = { title = L["Distances"] }
		for _, stop in ipairs(Y.STOPS) do Add(-stop, L["%d yd"]:format(stop), stop) end
		return all
	end
	local range = card:Line(L["Range"], { at = true, button = o.drop(Now, Put, Choices, L["The words have this color up to here."], nil, 230) })
	range.button.Wanted = function() return not Out() end
	range.out = Words(range, "GameFontHighlight", "LEFT", o.at, L["Out of range"])
	local remove = o.button(range, 60, function()
		if not P.On() or Out() or #list < 2 then return end
		table.remove(Whole(), page.sel)
		Write()
		page.sel = math.max(1, page.sel - 1)
		o.touched()
	end)
	remove.words:SetText(L["Remove"])
	remove:SetWidth(math.ceil(remove.words:GetStringWidth()) + 20)
	remove:SetPoint("RIGHT", -12, 0)
	local tall = range:GetHeight()
	function range.fit()
		range.out:SetShown(Out())
		remove:SetShown(not Out() and #list > 1)
		return tall
	end
	local color = card:Line(L["Color"], { at = true, button = o.dots(function()
		if Editing() then return ColorOf(list[page.sel]) end
	end, function(r, g, b)
		if not Editing() then return end
		local step = list[page.sel]
		if step and not step.base then
			Whole()
			step = list[page.sel]
			step.r, step.g, step.b = r, g, b
			Write()
		else
			o.setColor(Slot(), ns.RANGE_MARK_KEYS[o.view()], step ~= nil, r, g, b)
		end
	end) })

	-- One more: an attack another Distance of this place had (they shared one color, 2027-01-02), one from your bars, else a
	-- plain distance; in a color none has yet.
	function page.Add()
		if not P.On() or not On() or #Whole() >= D.MOST then return end
		local ask, yards
		local function Try(value, far)
			if ask == nil and far and not Taken(far) then ask, yards = value, far return true end
		end
		for _, other in ipairs(o.others(o.view())) do
			local spell = ns.RangeHintChosenSpell(other)
			if Try(ns.RangeRowSpell(other), spell and (Y.Of(spell) or ns.RangeSpellReach(spell))) then o.dropRow(other) end
		end
		for _, each in ipairs(ns.RangeHintChoices(Slot())) do
			if each.value ~= "talents" and each.value ~= "auto" then Try(each.value, each.yards) end
		end
		for _, stop in ipairs(Y.STOPS) do Try(-stop, stop) end
		if ask == nil then return end
		local outR, outG, outB = ColorOf(nil)
		local pick
		local function Free(colors)
			for _, each in ipairs(colors) do
				local used = each[1] == "Black" or o.same(outR, outG, outB, each[2], each[3], each[4])
				for _, step in ipairs(list) do used = used or o.same(step.r, step.g, step.b, each[2], each[3], each[4]) end
				if not used then pick = pick or each end
			end
		end
		Free(o.colors)
		Free(MORE_COLORS)
		list[#list + 1] = { ask = ask, spell = Y.SpellOf(ask), yards = yards, r = pick[2], g = pick[3], b = pick[4] }
		Write()
		Steps()
		for i, step in ipairs(list) do if step.ask == ask then page.sel = i end end
		o.touched()
	end

	-- Show, Size and More.
	local rest = P.Card({ when = Front, gap = 8 })
	local function When()
		if not On() then return "off" end
		return o.saved("rangePlaceWhen" .. Slot())
	end
	local function SetWhen(value)
		if not (P.On() and o.open()) then return end
		local db, view = ns.GetDB(), o.view()
		if value == "off" then
			if Slot() then db[offKeys[view]] = true end
			return
		end
		local slot = Slot() or o.newRow(view)
		if not slot then return end
		db[offKeys[view]], db[ns.RANGE_OFF_KEY[view]] = false, false
		for _, each in ipairs(o.slots(view)) do db["rangePlaceWhen" .. each] = value end
	end
	local function Plain() local when = When() return when == "off" or PLAIN[when] or false end
	local show = rest:Line(L["Show"], { when = Plain, picks = { get = When, set = SetWhen,
		choices = { { "off", L["Off"] }, { "always", L["Always"] }, { "out", L["Out of range"] }, { "in", L["In range"] } } } })
	-- (One of the others, picked before this group was: all of them, as a row has.)
	local showAll = rest:Line(L["Show"], { at = true, when = function() return not Plain() end, button = o.drop(
		function() return When(), false end, SetWhen, function()
			local all = { { value = "off", text = L["Off"] } }
			for _, value in ipairs(ns.RANGE_WHEN) do all[#all + 1] = { value = value, text = o.when[value] } end
			return all
		end) })
	local size = rest:Line(L["Size"], { when = On, slider = { min = 50, max = 300, step = 5, scale = 100,
		get = function() local key = ns.RANGE_MARK_KEYS[o.view()] return key and o.saved(key.ySize) or 1 end,
		set = function(value) if Editing() then ns.GetDB()[ns.RANGE_MARK_KEYS[o.view()].ySize] = value end end } })
	size.slider.noSettingId = true -- (each place's own)
	local more = rest:Line(L["More"], { when = On, go = function() o.setDeep(true) end })

	local deep = P.Card({ when = function() return o.open() and o.deep() and On() end })
	local up = deep:Part(CreateFrame("Button", nil, deep.frame))
	Lit(up)
	Words(up, "GameFontNormal", "LEFT", 12, "<")
	Words(up, "GameFontNormal", "LEFT", 28, L["More"])
	up:SetScript("OnClick", function() o.setDeep(false) end)
	function up.fit() return 34 end
	-- (Each choice as it looks.)
	local text = deep:Line(L["Distance text"], { picks = {
		get = function() local key = ns.RANGE_MARK_KEYS[o.view()] return key and o.saved(key.yText) end,
		set = function(value) if P.On() and o.open() then ns.GetDB()[ns.RANGE_MARK_KEYS[o.view()].yText] = value end end,
		choices = { { "range", Y.Words(10, 15, true) }, { "over", Y.Words(10, 15, true, "over") }, { "bare", Y.Words(10, 15, true, "bare") } } } })
	o.colorBy(deep, function() return true end)

	page.card, page.line, page.plus, page.range, page.remove, page.color = card, line, plus, range, remove, color
	page.rest, page.show, page.showAll, page.size, page.more, page.deep, page.up, page.text = rest, show, showAll, size, more, deep, up, text
	page.On, page.When, page.SetWhen, page.Choose, page.Put = On, When, SetWhen, Choose, Put
	page.Steps = function() Steps() return list end
	return page
end
end) -- (ns.Module "visions")
