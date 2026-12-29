-- Cinematic: Interface > Unit Frames > Style, two pages of one kind (Tools/unit-frames-one-page-plan.md; the mock the user
-- OK'd 2026-12-25, Tools/unit-frames-one-page-mock.src.html), as Name Style's (Plates/NamePage.lua): Unit Frames, and
-- Cast Bars (yours with them: its tab of its own till then). All of them on top; under them the look they share and
-- each one, or the one thing you opened, with Back.
-- What's drawn: Style/UnitStyle.lua and Style/PlateCastStyle.lua. A frame's or a bar's own settings: only what was
-- changed on it (ns.OwnLookValue), under its gate (ufOwn_<ID>, plateCastOwn_<ID>). The pieces: Style/RowKit.lua.
-- Cost: every view made the first time it's opened and kept; drawn on a change or a hover, nothing a frame.
local _, ns = ...
ns.Module("style", function()
local K = ns.RowKit
if not (K and ns.MakeUnitFrameSample and ns.MakeCastLookSample and ns.EachOwnLookKey) then return end
local L, Studio, C = ns.L, ns.Studio, ns.Studio.C
local LOOK, Same = ns.LOOK_C, K.Same
local WIDTH, STAGE, HEAD, ROW_H, PART_H, TITLE_H = K.WIDTH, K.STAGE, K.HEAD, K.ROW_H, K.PART_H, K.TITLE_H
local FACE = "Interface\\Icons\\Achievement_Leader_Thrall"
local DISC = (ns.HELP_DISC:gsub("HelpDisc$", "Themes\\Shapes\\SwitchKnob"))
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local RGB = { "R", "G", "B" }

local function DB() return ns.GetDB and ns.GetDB() or ns.db or {} end
local function Copy(view)
	local made = {}
	for key, value in pairs(view) do made[key] = value end
	return made
end
-- A color as a small dot in a text.
local function DotOf(color)
	return ("|T%s:12:12:0:0:64:64:0:64:0:64:%d:%d:%d|t"):format(DISC, color[1] * 255, color[2] * 255, color[3] * 255)
end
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

-- Lists -------------------------------------------------------------------------------------------------
-- (What General gives, said as Default: the page's word for it.)
local function AsDefault(list)
	for _, option in ipairs(list) do
		if option.value == "general" then option.text = L["Default"] end
	end
	return list
end
local function Textures(key)
	return function()
		local list = AsDefault(ns.StyleTextureChoices(nil, key))
		for _, option in ipairs(list) do option.tint = { 0.25, 0.72, 0.3 } end
		return list
	end
end
local function Fonts(key)
	return function()
		local list = ns.StyleFontChoices()
		local general = ns.GeneralStyleValue(key)
		for _, each in ipairs(list) do if each.value == general then table.insert(list, 1, { value = "general", text = L["Default"], font = each.font }) break end end
		if not (list[1] and list[1].value == "general") then table.insert(list, 1, { value = "general", text = L["Default"] }) end
		return list
	end
end
local function Words(options)
	return function()
		local list = {}
		for i, option in ipairs(options) do list[i] = { option[1], L[option[2]] } end
		return list
	end
end
local BORDERS = Words({ { "general", "Default" }, { "game", "The game's" }, { "none", "None" }, { "thin", "Thin" }, { "thick", "Thick" }, { "custom", "Custom" } })
local SHADOWS = Words({ { "general", "Default" }, { "game", "The game's" }, { "on", "On" }, { "none", "None" } })
local function NameIn(list, value)
	for _, option in ipairs(list()) do
		local each = option.value
		if each == nil then each = option[1] end
		if each == value then return option.text or option[2] end
	end
	return tostring(value)
end

local function With(row, opts)
	for key, value in pairs(opts or {}) do row[key] = value end
	return row
end
-- (k: its setting, All's name for it.)
local function Percent(k, l, min, max, step, opts)
	return With({ t = "slide", k = k, l = l, min = min / 100, max = max / 100, step = step / 100, scale = 100, unit = "%" }, opts)
end
local function Pixels(k, l, min, max, step, opts)
	return With({ t = "slide", k = k, l = l, min = min, max = max, step = step, unit = "px" }, opts)
end
local function Seg(k, l, options, opts) return With({ t = "seg", k = k, l = l, options = Words(options) }, opts) end
local function Sel(k, l, options, opts) return With({ t = "sel", k = k, l = l, options = options }, opts) end
local function Sw(k, l, opts) return With({ t = "sw", k = k, l = l, yes = true, no = false }, opts) end
local function Nav(to, l, keys, sum, opts) return With({ t = "nav", to = to, l = l, keys = keys, sumOf = sum }, opts) end

-- One such page. spec: page (its id), title, intro, switch, tabs (its feature's), frame (Studio.frames'), kind and
-- gate (its own looks), ids { id, name }, parts { t, name, keys, sum }, rows (by view, functions of P and an id), and
-- its own say: see UNITS and CASTS below, and RaidPage.lua's. who: whose sample the pages for all of them show
-- ("all": one of its own, nothing to pick).
local function MakePage(spec)
	local P = { PAGE = spec.page, spec = spec, view = { t = "home" }, pages = {}, who = spec.who }
	local function Shown(id) return not (spec.elsewhere and spec.elsewhere(id)) end
	local LABEL = { all = L["All"] }
	for _, each in ipairs(spec.ids) do LABEL[each[1]] = L[each[2]] end
	P.LABEL = LABEL

	-- Settings --------------------------------------------------------------------------------------------
	-- The settings that go together: a border with its size and color, a color's three, the rest alone.
	local groups, groupOf = {}, {}
	ns.EachOwnLookKey(spec.kind, function(key)
		local stem = ns.OwnLookBorder(key)
		if not stem and key:find("[RGB]$") then
			stem = key:sub(1, -2)
			for _, part in ipairs(RGB) do if ns.DEFAULTS[stem .. part] == nil then stem = key end end
			-- (rfGround, its opacity, isn't rfGroundR's color.)
			if stem ~= key and type(ns.DEFAULTS[stem]) == "number" then stem = stem .. " color" end
		end
		stem = stem or key
		if not groups[stem] then groups[stem] = {} end
		table.insert(groups[stem], key)
		groupOf[key] = groups[stem]
		groups[stem].border = ns.OwnLookBorder(key) or groups[stem].border
	end)
	local function All(key)
		local value = DB()[key]
		if value == nil then value = ns.DEFAULTS[key] end
		return value
	end
	local function Gate(id) return DB()[spec.gate .. id] and true or false end
	-- What one has of its own, by All's names.
	local function OwnMap(id)
		local map = {}
		if id ~= "all" and Gate(id) then
			for key in pairs(groupOf) do map[key] = DB()[ns.OwnLookKey(key, id)] end
		end
		return map
	end
	local function Own(id, key)
		if id == "all" or not Gate(id) then return nil end
		local border = ns.OwnLookBorder(key)
		if border and DB()[ns.OwnLookKey(border, id)] == nil then return nil end
		return DB()[ns.OwnLookKey(key, id)]
	end
	local function Value(id, key)
		if spec.fixed and spec.fixed(id) then return ns.DEFAULTS[key] end
		local value = Own(id, key)
		if value == nil then value = All(key) end
		return value
	end
	local function Color(id, stem) return { Value(id, stem .. "R"), Value(id, stem .. "G"), Value(id, stem .. "B") } end
	local function HasOwn(id, keys)
		if id == "all" or not Gate(id) then return false end
		if not keys then
			for key in pairs(groupOf) do if Own(id, key) ~= nil then return true end end
			return false
		end
		for _, key in ipairs(keys) do if groupOf[key] and Own(id, key) ~= nil then return true end end
		return false
	end
	-- What to write for settings changed on one of them (or All). changes: { key, value or nil }. The same as All's is
	-- none of its own; its first own setting turns its gate on (what was parked under it goes), its last one off.
	local function Changes(id, changes, list)
		list = list or {}
		if id == "all" then
			for _, each in ipairs(changes) do list[#list + 1] = { Raw(each[1]), each[2] } end
			return list
		end
		local map, touched = OwnMap(id), {}
		for _, each in ipairs(changes) do
			local group = groupOf[each[1]]
			if not touched[group] then
				touched[group] = true
				-- (Whole, from what's drawn now: a border's size changed is a border of its own.)
				for _, key in ipairs(group) do if map[key] == nil then map[key] = All(key) end end
			end
			map[each[1]] = each[2]
		end
		for group in pairs(touched) do
			local same = true
			for _, key in ipairs(group) do same = same and (map[key] == nil or Same(map[key], All(key))) end
			if group.border and map[group.border] ~= "custom" and map[group.border] == All(group.border) then same = true end
			if same or group.border and map[group.border] == nil then for _, key in ipairs(group) do map[key] = nil end end
		end
		for key in pairs(groupOf) do
			local own = ns.OwnLookKey(key, id)
			if DB()[own] ~= map[key] then list[#list + 1] = { Raw(own), map[key] } end
		end
		local gate = next(map) ~= nil
		if gate ~= Gate(id) then list[#list + 1] = { Raw(spec.gate .. id), gate } end
		return list
	end
	local function Clear(id, keys, list)
		local changes = {}
		for key, group in pairs(groupOf) do
			local out = not keys
			for _, each in ipairs(keys or {}) do out = out or each == key or groupOf[each] == group end
			if out then changes[#changes + 1] = { key, nil } end
		end
		return Changes(id, changes, list)
	end
	P.Value, P.Own, P.HasOwn, P.Changes, P.Clear, P.Color, P.All = Value, Own, HasOwn, Changes, Clear, Color, All

	-- One change: one Undo step, the frames and the page drawn again (the Studio frame's refresh).
	local function Frame() return Studio.frames[spec.frame] end
	local function Write(words, list)
		if not list or #list == 0 then return end
		Studio.Apply(Frame(), L[spec.title] .. ns.DOT .. words, list)
		P.Draw()
	end
	P.Write = Write

	-- Rows ------------------------------------------------------------------------------------------------
	-- A color: stem's three, and (word) the setting that says to use them, its other values as leads.
	function P.Col(stem, l, word, lead, opts)
		local row = { t = "col", k = word or stem .. "R", l = l, lead = lead }
		row.keys = { stem .. "R", word }
		function row.now(self)
			local value = word and Value(self.r, word)
			if word and value ~= (self.on or "custom") then return value end
			return Color(self.r, stem)
		end
		function row.writes(self, value)
			local list = {}
			if type(value) ~= "table" then
				list[1] = { word, value }
				-- (A gradient's color, and its direction with none left, not in use: none of its own.)
				if self.on and self.r ~= "all" then
					for _, part in ipairs(RGB) do list[#list + 1] = { stem .. part, All(stem .. part) } end
					local way = self.way
					if way and value == "off" and (not way[2] or Value(self.r, way[2]) == "off") then list[#list + 1] = { way[1], All(way[1]) } end
				end
				return Changes(self.r, list)
			end
			if word then list[1] = { word, self.on or "custom" } end
			for i, part in ipairs(RGB) do list[#list + 1] = { stem .. part, value[i] } end
			return Changes(self.r, list)
		end
		return With(row, opts)
	end
	-- A bar's gradient: what it fades to. base(id): the bar's color; way: its direction's setting, and the other gradient going by it.
	function P.Fades(stem, l, word, base, way)
		local row = P.Col(stem, l, word, nil, { way = way })
		return K.Fades(row, function() return base(row.r) end)
	end
	-- (words: the gradients that go that way, there while one is on.)
	function P.Way(key, ...)
		local words = { ... }
		return Seg(key, "Direction", { { "right", "Left to right" }, { "left", "Right to left" }, { "down", "Top to bottom" } }, { has = function(row)
			for _, word in ipairs(words) do if Value(row.r, word) ~= "off" then return true end end
			return false
		end })
	end
	-- (A health bar's color now, for that: by health, its color at full.)
	function P.HealthBase(stem, lead)
		return function(id)
			local by = Value(id, stem .. "Color")
			return (by == "custom" or by == "health") and Color(id, stem) or lead(by)
		end
	end
	function P.BorderRows(stem, rest)
		local function Mine(row) return Value(row.r, stem) == "custom" end
		local rows = { Sel(stem, "Border", BORDERS), Pixels(stem .. "Size", "Size", 1, 10, 1, { has = Mine }), P.Col(stem, "Color", nil, nil, { has = Mine }) }
		for _, row in ipairs(rest or {}) do rows[#rows + 1] = row end
		return rows
	end
	-- (A part's summary: its texture or font, and what says the most about it.)
	function P.Named(id, key, list) return NameIn(list(key), Value(id, key)) end
	local TITLE = spec.titles
	local function TitleOf(view)
		local r = view.r or "all"
		if view.t == "one" then return LABEL[r] end
		local words = L[TITLE[view.t]]
		if spec.more[view.t] then words = L[TITLE[spec.more[view.t]]] .. ", " .. L["More"]:lower() end
		return r == "all" and words or LABEL[r] .. ": " .. words
	end

	local api = { ownTip = L["Only this one's. Click for the usual."] }
	function api.Now(row)
		if row.t == "nav" then return nil end
		if row.now then return row:now() end
		return Value(row.r, row.k)
	end
	function api.Default(row)
		if row.key then return Studio.ProfileDefault(row.key) end
		if row.r ~= "all" then return All(row.k) end
		return Studio.ProfileDefault(row.k)
	end
	local function Writes(row, value)
		if row.writes then return row:writes(value) end
		return Changes(row.r, { { row.k, value } })
	end
	local function RowName(row) return L[row.l] end
	function api.Pick(row, value, words)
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
		for i = #(held or {}), 1, -1 do held[i][1].set(held[i][2]) end
		held = nil
		if value ~= nil then
			held = {}
			for i, w in ipairs(Writes(row, value)) do
				held[i] = { w[1], w[1].get() }
				w[1].set(w[2])
			end
		end
		P.DrawStage()
	end
	function api.Has(row) return not row.has or row:has() end
	-- (A bar that goes by another look: only what counts over any look can be changed.)
	function api.Off(row)
		if row.off then return row:off() end
		return spec.fixed ~= nil and row.r ~= "all" and spec.fixed(row.r) and not row.over or false
	end
	function api.Own(row)
		if row.r == "all" then return false end
		if row.own then return row:own() end
		return HasOwn(row.r, row.keys or { row.k })
	end
	function api.Follow(row)
		Write(RowName(row) .. " > " .. L["Default"], row.clear and row:clear() or Clear(row.r, row.keys or { row.k }))
	end
	local RowBox = K.Rows(api)

	-- The stage ---------------------------------------------------------------------------------------------
	local function Crowded() return P.view.t == "home" end
	local function DrawStage()
		local stage = P.stage
		if not (stage and stage:IsVisible()) then return end
		local crowd, view = Crowded(), P.view
		local r = view.r ~= "all" and view.r or nil
		for _, unit in pairs(P.units) do unit:Hide() end
		if crowd then
			-- (Spread evenly on their lines, everything smaller by one step where they don't fit.)
			local lines, wide, tall = {}, 0, 0
			for _, ids in ipairs(spec.crowd) do
				local line = { w = 0, h = 0 }
				for _, id in ipairs(ids) do
					if Shown(id) then
						local unit = P.Unit(id, nil, true)
						unit:Show()
						unit:SetScale(1)
						unit.w, unit.h = unit:Dress()
						line[#line + 1] = unit
						line.w, line.h = line.w + unit.w, math.max(line.h, unit.h)
					end
				end
				lines[#lines + 1] = line
				wide, tall = math.max(wide, line.w + (#line + 1) * 12), tall + line.h
			end
			-- (spec.crowdGap: this far apart in the middle, along their tops, in place of spread out.)
			local together = spec.crowdGap
			local fit = math.min(spec.crowdScale, WIDTH / math.max(1, wide), (STAGE - (#lines + 1) * 5) / math.max(1, tall))
			local gap = (STAGE - tall * fit) / (#lines + 1)
			local y = gap
			for _, line in ipairs(lines) do
				local space = together or (WIDTH - line.w * fit) / (#line + 1)
				local x = together and (WIDTH - line.w * fit - (#line - 1) * space) / 2 or space
				for _, unit in ipairs(line) do
					unit:Put(x, y + (together and 0 or (line.h - unit.h) * fit / 2), fit)
					unit:SetAlpha(P.hot and P.hot ~= unit.id and 0.3 or 1)
					x = x + unit.w * fit + space
				end
				y = y + line.h * fit + gap
			end
		else
			local unit = P.Unit(r or P.who, P.mood)
			unit:Show()
			unit:SetScale(1)
			unit.w, unit.h = unit:Dress()
			local fit = math.min(spec.oneScale, (WIDTH - 60) / math.max(1, unit.w), (STAGE - 24) / math.max(1, unit.h))
			unit:Put((WIDTH - unit.w * fit) / 2, (STAGE - unit.h * fit) / 2, fit)
			unit:SetAlpha(1)
		end
		local part = spec.partOf[view.t] or view.t
		for _, unit in pairs(P.units) do
			for _, spot in pairs(unit.spots or {}) do spot.lit:SetShown(not crowd and spot.part == part and unit:IsShown()) end
		end
		local last = Studio.CanUndo()
		P.undo:SetShown(last ~= nil and last:find(L[spec.title] .. ns.DOT, 1, true) == 1 and not (spec.noteLow and not ns.StyleOn(spec.switch, DB())))
		P.undo:SetPoint("BOTTOMLEFT", 14, 2)
		P.pick:SetShown(not crowd and not r and P.who ~= "all")
		if not crowd and not r then P.pick:SetWords(LABEL[P.who]) end
	end
	P.DrawStage = DrawStage
	P.units = {}
	-- One of them on the stage: spec.sample makes it (Dress gives its size, spots its parts to click). crowd: with the
	-- others (its own sample only where spec.variant says so).
	function P.Unit(id, mood, crowd)
		local variant = spec.variant and spec.variant(id, crowd) or ""
		local key = id .. (mood or "") .. variant
		local unit = P.units[key]
		if unit then return unit end
		unit = CreateFrame("Button", nil, P.stage)
		unit.id, unit.spots = id, {}
		P.units[key] = unit
		spec.sample(unit, id, mood, variant)
		unit:SetScript("OnClick", function() if Crowded() then P.Open("one", id) end end)
		unit:SetScript("OnEnter", function() P.Point(id) end)
		unit:SetScript("OnLeave", function() P.Point(nil) end)
		function unit:Put(x, y, scale)
			self:SetScale(scale)
			self:ClearAllPoints()
			self:SetPoint("TOPLEFT", self:GetParent(), "TOPLEFT", x / scale, -y / scale)
			self:SetSize(math.max(1, self.w), math.max(1, self.h))
		end
		return unit
	end
	-- A part of one to click: over region, it opens part. (n: one of several of that part; level: over the others there.)
	function P.Spot(unit, part, region, over, n, level)
		local spot = CreateFrame("Button", nil, unit)
		spot.part = part
		spot:SetPoint("TOPLEFT", region, "TOPLEFT", -(over or 1), over or 1)
		spot:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", over or 1, -(over or 1))
		spot:SetFrameLevel(unit:GetFrameLevel() + 40 + (level or 0))
		spot.lit = CreateFrame("Frame", nil, spot)
		spot.lit:SetPoint("TOPLEFT", -2, 2)
		spot.lit:SetPoint("BOTTOMRIGHT", 2, -2)
		ns.RoundBox(spot.lit, { 0, 0, 0, 0 }, { 0.75, 0.75, 0.75 }, 4)
		spot.lit:EnableMouse(false)
		spot.lit:Hide()
		spot:SetScript("OnClick", function() P.Click(unit.id, part) end)
		spot:SetScript("OnEnter", function(self)
			P.Point(unit.id)
			if not Crowded() then self.lit:Show() end
		end)
		spot:SetScript("OnLeave", function()
			P.Point(nil)
			if not Crowded() then DrawStage() end
		end)
		unit.spots[part .. (n or "")] = spot
		return spot
	end
	-- One pointed at: the others dimmed, its line under the stage lit.
	function P.Point(id, fromList)
		if P.hot == id or not Crowded() then return end
		P.hot = id
		local home = P.pages.home
		for each, line in pairs(home and home.kinds or {}) do
			if not fromList then line.name:SetTextColor(1, each == id and 0.82 or 1, each == id and 0 or 1) end
		end
		-- (Dimmed only: nothing drawn again, so a pass of the mouse costs nothing to speak of.)
		for _, unit in pairs(P.units) do unit:SetAlpha(id and id ~= unit.id and 0.3 or 1) end
	end
	function P.Click(id, part)
		if Crowded() then return P.Open("one", id) end
		local view = P.view
		if view.t == part then return end
		if spec.lacks and spec.lacks(view.r or "all", part) then return end
		-- (Another part of the same one: in this one's place, so Back still goes where it came from.)
		local from = view.t ~= "one" and view.from or view
		P.Go({ t = part, r = view.r or "all", from = from })
	end

	-- Going round -------------------------------------------------------------------------------------------
	local KeysOn, KeysOff = function() end, function() end
	function P.Go(view)
		C.CloseList()
		P.view, P.hot, P.mood = view, nil, nil
		if (view.r or "all") == "all" and spec.lacks and spec.lacks(P.who, view.t) then P.who = spec.whoFor(view.t) end
		if view.t == "home" then KeysOff() else KeysOn() end
		P.Draw()
	end
	function P.Home() P.Go({ t = "home" }) end
	function P.Open(t, r) P.Go({ t = t, r = r or "all", from = P.view }) end
	function P.Back() P.Go(P.view.from or { t = "home" }) end

	-- The pages under the stage -------------------------------------------------------------------------------
	local function PageKey(view) return view.t == "home" and "home" or view.t .. ":" .. (view.r or "all") end
	local function NewPage(view)
		local page = CreateFrame("Frame", nil, P.under)
		page:SetAllPoints()
		page.searchSkip = view.t ~= "home" -- (the stands say them: MakeStands)
		P.pages[PageKey(view)] = page
		return page
	end
	-- (Left off by its old tab's switch: on again from the head.)
	local function HeadSet(head, view)
		local on
		if spec.offFor and spec.offFor(view.r or "all") then
			on = false
			head.onSwitch = function() Write(LABEL[view.r] .. " > " .. L["On"], spec.onFor(view.r)) end
		end
		head:Set(TitleOf(view), on)
		return on == false
	end
	local function MakeHome(view)
		local page = NewPage(view)
		local looks = spec.theme and #spec.parts + 1 or #spec.parts
		local high = math.max(looks, #spec.ids)
		page.panel = K.Box(page, 0, TITLE_H + high * PART_H + 2)
		page.titles = { K.Title(page.panel, 0, L["Look"]), K.Title(page.panel, K.COL_X, L["Change it for"]) }
		local one = K.Column(page.panel, TITLE_H, looks * PART_H, 0, K.COL_W)
		local two = K.Column(page.panel, TITLE_H, #spec.ids * PART_H, K.COL_X, K.COL_W)
		page.looks, page.kinds = {}, {}
		if spec.theme then page.theme = K.Line(one, 1, PART_H, L["Theme"], function() ns.OpenOptions("Style General") end) end
		for i, part in ipairs(spec.parts) do
			page.looks[part.t] = K.Line(one, i + (spec.theme and 1 or 0), PART_H, L[TITLE[part.t]], function() P.Open(part.t) end)
		end
		for i, each in ipairs(spec.ids) do
			local id = each[1]
			local line = K.Line(two, i, PART_H, LABEL[id], function()
				if not Shown(id) then return spec.openElsewhere(id) end
				P.Open("one", id)
			end)
			line.own = K.Own(line, api.ownTip, function() Write(LABEL[id] .. " > " .. L["Default"], spec.clearAll(P, id)) end)
			line.onHover = function(on) if Shown(id) then P.Point(on and id or nil, true) end end
			page.kinds[id] = line
		end
		function page:Refresh()
			if self.theme then
				local theme = ns.ActiveStyleTheme and ns.ActiveStyleTheme()
				self.theme:SetSummary(theme and L[theme.name] or L["The game's"])
			end
			for _, part in ipairs(spec.parts) do
				local line, words = self.looks[part.t], part.sum(P, "all")
				line:SetSummary(words)
				-- (No room for Default beside a long name, as Russian's Spell name: nothing says the same.)
				if words == L["Default"] and line.sum:GetWidth() > 0 and line.sum:GetStringWidth() > line.sum:GetWidth() + 0.5 then line:SetSummary("") end
			end
			for id, line in pairs(self.kinds) do
				local words = Shown(id) and (spec.kindSum and spec.kindSum(P, id) or "") or L[spec.elsewhereName]
				line.sumRoom = nil
				line:SetSummary(words)
				-- (Cut beside a long name, as French's "Celui du jeu" by "Votre barre d'incantation": the name in smaller letters.)
				if line.sum:GetWidth() > 0 and line.sum:GetStringWidth() > line.sum:GetWidth() + 0.5 then
					line.sumRoom = 80
					line:SetSummary(words)
				end
				line.own:SetShown(Shown(id) and (HasOwn(id) or spec.ownToo ~= nil and spec.ownToo(id)))
			end
		end
		return page
	end
	-- (One of them: what it goes by, then each of its parts with what's its own.)
	local function OneRows(id)
		local rows = spec.top and spec.top(P, id) or {}
		for _, part in ipairs(spec.parts) do
			if not (spec.lacks and spec.lacks(id, part.t)) then
				local over = part.over and part.over[id]
				rows[#rows + 1] = Nav(part.t, TITLE[part.t], part.keys, part.sum, { over = over ~= nil,
					own = function(row) return HasOwn(row.r, part.keys) or over ~= nil and over.own() end,
					clear = function(row) return Clear(row.r, part.keys, over and over.clear({}) or nil) end })
			end
		end
		return rows
	end
	local function RowsOf(view)
		local id = view.r or "all"
		local rows = view.t == "one" and OneRows(id) or spec.rows[view.t](P, id)
		for _, row in ipairs(rows) do
			row.r = row.r or id
			if row.sumOf then row.sum = function() return row.sumOf(P, row.r) end end
		end
		return rows
	end
	P.RowsOf = RowsOf
	local function MakeRows(view)
		local page, id = NewPage(view), view.r or "all"
		page.head = K.Head(page, P.Back)
		page.box = RowBox(page, HEAD, RowsOf(view), function(row) P.Open(row.to, id) end, spec.moods and spec.moods[view.t] and function(row, on)
			P.mood = on and row.mood or nil
			DrawStage()
		end or nil)
		if spec.extra and spec.extra[view.t] then spec.extra[view.t](P, page, id) end
		function page:Refresh()
			local off = HeadSet(self.head, P.view)
			self.box:Refresh(off)
			if self.Extra then self:Extra(off) end
		end
		return page
	end
	local function PageFor(view) return P.pages[PageKey(view)] or (view.t == "home" and MakeHome or MakeRows)(view) end
	-- Everything again: the frames, and the page that's up. Off, the page is grey.
	function P.Draw()
		if not (P.under and P.under:IsVisible()) then return end
		local page = PageFor(P.view)
		for _, each in pairs(P.pages) do if each ~= page then each:Hide() end end
		page:Show()
		DrawStage()
		page:Refresh()
		local off = not ns.StyleOn(spec.switch, DB())
		P.note:SetShown(off)
		-- (spec.unused: what to say where the shared rows reach none of them; not on one's own page.)
		if P.unused then
			local r = P.view.r
			P.unused:SetShown(not off and (r == nil or r == "all") and spec.unused())
		end
		P.under:SetAlpha(off and 0.4 or 1)
		P.shield:SetShown(off)
	end

	-- For the search: every setting by its page's name, each opening its page and glowing on its row. One small frame
	-- each, made once with the page.
	local function Stand(view, group, row)
		local f = CreateFrame("Frame", nil, P.stands)
		f:SetAllPoints(P.stage)
		f.searchAlways = true
		f.searchLabel = row and group .. " > " .. RowName(row) or group
		f.searchTip = row and row.searchTip
		f.settingKey = row and (row.key or row.k and (view.r and view.r ~= "all" and ns.OwnLookKey(row.k, view.r) or row.k)) or nil
		function f.openSection()
			if P.under:IsVisible() then P.Go(Copy(view)) else P.next = Copy(view) end
			local page = P.pages[PageKey(view)]
			for _, frame in ipairs(row and page and page.box and page.box.rows or {}) do
				if frame.row.l == row.l then f:SetAllPoints(frame) end
			end
		end
		return f
	end
	local function MakeStands()
		P.stands = CreateFrame("Frame", nil, P.root)
		P.stands:SetAllPoints(P.stage)
		P.stands:EnableMouse(false)
		for _, t in ipairs(spec.views) do
			for _, row in ipairs(RowsOf({ t = t })) do
				if row.t ~= "nav" then Stand({ t = t, r = "all" }, TitleOf({ t = t }), row) end
			end
		end
		-- (Each one's: its name alone, and what only it has; the rest are All's by the same words.)
		for _, each in ipairs(spec.ids) do
			Stand({ t = "one", r = each[1] }, LABEL[each[1]])
			for _, t in ipairs({ "one", unpack(spec.views) }) do
				if t == "one" or not (spec.lacks and spec.lacks(each[1], t)) then
					for _, row in ipairs(RowsOf({ t = t, r = each[1] })) do
						if row.t ~= "nav" and (row.key or t == "one") then Stand({ t = t, r = each[1] }, TitleOf({ t = t, r = each[1] }), row) end
					end
				end
			end
		end
	end
	-- What Reset page puts back: every setting on the page, and each one's own.
	local function Record(kit, content)
		ns.EachOwnLookKey(spec.kind, function(key)
			kit.RecordKey(content, key)
			for _, each in ipairs(spec.ids) do kit.RecordKey(content, ns.OwnLookKey(key, each[1])) end
		end)
		for _, each in ipairs(spec.ids) do kit.RecordKey(content, spec.gate .. each[1]) end
		for _, key in ipairs(spec.records or {}) do kit.RecordKey(content, key) end
		kit.OnReset(content, function()
			local f = Frame()
			if f and f.refresh then f.refresh() end
			P.Draw()
		end)
	end

	-- The page itself -----------------------------------------------------------------------------------------
	function P.Create(kit)
		local canvas, content = kit.CreateScrollPage()
		canvas:Hide()
		P.canvas, P.content = canvas, content
		content.fitTail = 0
		local title = kit.Label(content, "GameFontNormalLarge", L[spec.title])
		local tabs = ns.PageTabs(content, ns.ShowInTabs(spec.tabs), ns.ShowInIndex(spec.tabs, spec.page))
		title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
		local intro = kit.PageIntro(content, title, L[spec.intro])
		local switch = kit.PageSwitch(content, spec.switch, L["Enable Page"], L[spec.switchTip], intro, function()
			local f = Frame()
			if f and f.refresh then f.refresh() end
			P.Draw()
		end)
		ns.MockPageHeader(content, spec.page, title, intro, switch)
		local function MakeBody()
			local root = CreateFrame("Frame", nil, content)
			root:SetPoint("TOPLEFT", content.mockHead or tabs, "BOTTOMLEFT", 0, -15)
			root:SetSize(WIDTH, STAGE + K.GAP + 318) -- (to the window's bottom under two rows of tabs, no scroll bar)
			P.root = root
			local stage = CreateFrame("Button", nil, root)
			stage:SetPoint("TOPLEFT")
			stage:SetSize(WIDTH, STAGE)
			stage.zoomSkip = true
			if stage.SetClipsChildren then stage:SetClipsChildren(true) end
			ns.LookDStage(stage)
			stage:SetScript("OnClick", function() if P.view.t ~= "home" then P.Home() end end)
			P.stage = stage
			-- (Which one the page for all of them shows.)
			P.pick = K.Picker(stage, function(self)
				local list = {}
				for _, each in ipairs(spec.ids) do
					if Shown(each[1]) and not (spec.lacks and spec.lacks(each[1], P.view.t)) then list[#list + 1] = { value = each[1], text = LABEL[each[1]] } end
				end
				C.OpenList(self, list, P.who, function(id)
					P.who = id
					P.Draw()
				end)
			end, "GameFontHighlightSmall")
			P.pick:SetPoint("TOPRIGHT", -12, -4)
			P.undo = CreateFrame("Button", nil, stage)
			P.undo.words = K.Text(P.undo, "GameFontHighlightSmall", L["Undo"], "LEFT", 0, LOOK.SOFT)
			P.undo:SetSize(P.undo.words:GetStringWidth() + 8, 22)
			P.undo:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
			P.undo:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
			P.undo:SetScript("OnClick", function()
				Studio.Undo()
				P.Draw()
			end)
			-- (While they aren't styled, by this page's switch or one over it.)
			-- (spec.noteLow: in Undo's place, short, where the stage's top left is taken.)
			P.note = K.Text(stage, "GameFontHighlightSmall", spec.noteLow and L["Off"] or L["Off"] .. ": " .. L["The game's"]:lower(), "BOTTOMLEFT", 14, { 1, 0.55, 0.3 })
			P.note:ClearAllPoints()
			P.note:SetPoint(spec.noteLow and "BOTTOMLEFT" or "TOPLEFT", 14, spec.noteLow and 8 or -8)
			P.note.searchSkip = true
			local over = CreateFrame("Frame", nil, stage)
			over:SetAllPoints()
			P.note:SetParent(over)
			if spec.unused then
				P.unused = K.Text(over, "GameFontHighlightSmall", L[spec.unusedText], "TOPLEFT", 14, { 1, 0.55, 0.3 })
				P.unused:ClearAllPoints()
				P.unused:SetPoint("TOPLEFT", 14, -8)
				P.unused.searchSkip = true
				P.unused:Hide()
			end
			for _, corner in ipairs({ P.pick, P.undo, over }) do corner:SetFrameLevel(stage:GetFrameLevel() + 60) end
			local under = CreateFrame("Frame", nil, root)
			under:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -K.GAP)
			under:SetPoint("BOTTOMRIGHT")
			P.under = under
			P.shield = CreateFrame("Button", nil, root)
			P.shield:SetAllPoints(under)
			P.shield:SetFrameLevel(under:GetFrameLevel() + 60)
			P.shield:Hide()
			-- Esc, heard only while a page is open under the stage, never in a fight.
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
			kit.AddControl({ owner = stage, debugName = spec.page .. " page", Refresh = function()
				if stage:IsVisible() then P.Draw() end
			end })
			canvas:SetScript("OnShow", kit.PageShown(function()
				-- (Where it was asked to open is kept till the next frame: opened the first time, it's shown more than
				-- once in this one, and the second time went back to the first page.)
				P.view = P.next or { t = "home" }
				kit.Refresh()
				C_Timer.After(0, function()
					P.next = nil
					P.Go(P.view)
				end)
			end, content))
		end
		ns.LazyPageBody(canvas, spec.page, MakeBody)
		kit.RegisterSubpage(canvas, spec.page, L[spec.title])
	end
	return P
end

-- Unit frames ---------------------------------------------------------------------------------------------
local function Strips(id) return id == "all" or id == "TARGET" or id == "FOCUS" end
local BARS = { "ufTexture", "ufHealthColor", "ufHealthR", "ufHealthMidR", "ufHealthLowR", "ufGradient", "ufGradR", "ufPowerGradient", "ufPowerGradR",
	"ufGradDir" }
local POWER_BLUE = { 0.1, 0.25, 1 }
local NAME = { "ufNameColor", "ufFont", "ufOutline", "ufNameSize", "ufShadow", "ufNameCut", "ufNameBack", "ufNameBackR" }
local OUTLINES = Words({ { -1, "Default" }, { 0, "None" }, { 1, "Thin" }, { 2, "Thick" } })
local SHAPES = { { "game", "The game's" }, { "circle", "Circle" }, { "square", "Square" }, { "hex", "Hexagon" }, { "diamond", "Diamond" },
	{ "arch", "Arch" }, { "cut", "Cut square" }, { "eye", "Eye" }, { "octagon", "Octagon" }, { "shield", "Shield" }, { "petal", "Leaf" },
	{ "crystal", "Crystal" }, { "none", "None" } }
local function Sized(value) return value ~= 1 and ", " .. math.floor(value * 100 + 0.5) .. " %" or "" end
local function BarsSum(P, id)
	local by, words = P.Value(id, "ufHealthColor"), P.Named(id, "ufTexture", function(key) return Textures(key) end)
	if by == "custom" then return words .. " " .. DotOf(P.Color(id, "ufHealth")) end
	return words .. (by == "class" and ", " .. L["Class"]:lower() or by == "health" and ", " .. L["By health"]:lower() or "")
end
local function UnitSpots(P, unit)
	local parts = unit.holder.unit
	P.Spot(unit, "bars", parts.health)
	P.Spot(unit, "name", parts.name)
	P.Spot(unit, "portrait", parts.portrait)
end
-- (The tiles: a face in each shape, as the frames cut it.)
local TILE_W, TILE_H, TILE_FACE = 85, 84, 38
local function ShapeTiles(P, page, id)
	local box = page.box
	local tiles = {}
	page.tiles = tiles
	for i, shape in ipairs(SHAPES) do
		local tile = CreateFrame("Button", nil, box)
		tile:SetSize(TILE_W - 4, TILE_H - 4)
		tile:SetPoint("TOPLEFT", 8 + ((i - 1) % 7) * TILE_W, -ROW_H - 10 - math.floor((i - 1) / 7) * TILE_H)
		tile.words = K.Text(tile, K.WORD_FONT, L[shape[2]], "BOTTOM", 0, LOOK.SOFT)
		tile.words:ClearAllPoints()
		tile.words:SetPoint("BOTTOM", 0, 5)
		-- (A long word in smaller letters, till it's in its tile.)
		if tile.words:GetStringWidth() > TILE_W - 8 then tile.words:SetFontObject("GameFontHighlightSmall") end
		if tile.words:GetStringWidth() > TILE_W - 8 then tile.words:SetWidth(TILE_W - 8) end
		local fit = ns.ThemePortraitFit(shape[1])
		local size = shape[1] == "none" and 0 or TILE_FACE * fit
		if size > 0 then
			local mask = shape[1] ~= "square" and (ns.ThemePortraitMask(shape[1]) or ROUND) or nil
			local ring = tile:CreateTexture(nil, "BORDER")
			ring:SetPoint("CENTER", tile, "TOP", 0, -31)
			ring:SetSize(size + 4, size + 4)
			local face = tile:CreateTexture(nil, "ARTWORK")
			face:SetPoint("CENTER", ring)
			face:SetSize(size, size)
			face:SetTexture(FACE)
			face:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			if mask then
				ring:SetTexture(mask)
				local cut = tile:CreateMaskTexture()
				cut:SetAllPoints(face)
				cut:SetTexture(mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
				face:AddMaskTexture(cut)
			else
				ring:SetColorTexture(1, 1, 1)
			end
			tile.ring, tile.face = ring, face
		else
			local dash = tile:CreateTexture(nil, "ARTWORK")
			dash:SetPoint("CENTER", tile, "TOP", 0, -31)
			dash:SetSize(30, 2)
			dash:SetColorTexture(0.47, 0.47, 0.49)
		end
		function tile:Paint(over)
			local on = self.on or over
			self.words:SetTextColor(on and 1 or LOOK.SOFT[1], on and 0.82 or LOOK.SOFT[2], on and 0 or LOOK.SOFT[3])
			ns.RoundBox(self, { 0, 0, 0, 0 }, self.on and { 1, 0.82, 0 } or { 0, 0, 0, 0 }, 8)
		end
		tile:SetScript("OnEnter", function(self) self:Paint(true) end)
		tile:SetScript("OnLeave", function(self) self:Paint() end)
		tile:SetScript("OnClick", function() P.Write(L["Shape"] .. " > " .. L[shape[2]], P.Changes(id, { { "ufShape", shape[1] } })) end)
		tiles[shape[1]] = tile
	end
	page.shapeOwn = K.Own(box, L["Only this one's. Click for the usual."], function()
		P.Write(L["Shape"] .. " > " .. L["Default"], P.Clear(id, { "ufShape" }))
	end)
	page.shapeOwn:ClearAllPoints()
	page.shapeOwn:SetPoint("TOPLEFT", 0, -ROW_H - 30)
	function page:Extra(off)
		box:SetHeight(ROW_H + 2 * TILE_H + 14)
		local now = P.Value(id, "ufShape")
		local ring = ns.ThemeRing() or { 0.8, 0.65, 0.25 }
		for shape, tile in pairs(tiles) do
			tile.on = shape == now
			tile:Paint()
			if tile.ring and shape == "square" then tile.ring:SetColorTexture(ring[1], ring[2], ring[3])
			elseif tile.ring then tile.ring:SetVertexColor(ring[1], ring[2], ring[3]) end
			tile:EnableMouse(not off)
		end
		self.shapeOwn:SetShown(P.HasOwn(id, { "ufShape" }))
	end
end
local function HealthLead(id)
	return function(lead)
		if lead == "game" then return { 0.2, 0.8, 0.13 } end
		if lead == "health" then return { 1, 0.8, 0.1 } end
		local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[(id == "FOCUS" or id == "PARTY") and "MAGE" or "SHAMAN"]
		return color and { color.r, color.g, color.b } or { 0, 0.44, 0.87 }
	end
end
local function HealthTip(lead) return lead == "class" and L["Class"] or lead == "health" and L["By health"] or L["Default"] end
local UNITS = {
	page = "Unit Style", title = "Unit Frame Style", intro = "How your player, target, focus, pet and party frames look.",
	switch = "ufStyle", switchTip = "Turn this on to style the unit frames as this page says, or off to keep the game's own look.",
	frame = "unit", kind = "uf", gate = "ufOwn_", who = "TARGET", theme = true, tabs = "units",
	ids = { { "PLAYER", "Player" }, { "TARGET", "Target" }, { "FOCUS", "Focus" }, { "PET", "Pet" }, { "TOT", "Target of target" }, { "PARTY", "Party" } },
	crowd = { { "PLAYER", "TARGET", "FOCUS" }, { "PET", "TOT", "PARTY" } }, crowdScale = 0.94, oneScale = 2,
	elsewhere = function(id) return id == "PARTY" and ns.RaidStyleParty and ns.RaidStyleParty() end, elsewhereName = "Raid Frames",
	openElsewhere = function() ns.OpenOptions("Raid Style") end,
	titles = { bars = "Bars", byHealth = "By health", name = "Name", nameMore = "More", strip = "Name background",
		portrait = "Portrait", border = "Border" },
	more = { nameMore = "name" },
	partOf = { byHealth = "bars", nameMore = "name", strip = "name" },
	views = { "bars", "byHealth", "name", "nameMore", "strip", "portrait", "border" },
	lacks = function(id, t) return t == "strip" and not Strips(id) end,
	whoFor = function() return "TARGET" end,
	parts = {
		{ t = "bars", keys = BARS, sum = BarsSum },
		{ t = "name", keys = NAME, sum = function(P, id)
			return P.Named(id, "ufFont", function(key) return Fonts(key) end) .. Sized(P.Value(id, "ufNameSize"))
		end },
		{ t = "portrait", keys = { "ufPortrait", "ufShape", "ufPortraitSize" }, sum = function(P, id)
			local shape, icon = P.Value(id, "ufShape"), P.Value(id, "ufPortrait") == "class"
			local words = shape == "game" and L["Default"] or NameIn(Words(SHAPES), shape)
			if not icon or shape == "none" then return words end
			return shape == "game" and L["Class icon"] or words .. ", " .. L["Class icon"]:lower()
		end },
		{ t = "border", keys = { "ufBorder", "ufBack" }, sum = function(P, id) return NameIn(BORDERS, P.Value(id, "ufBorder")) end },
	},
	clearAll = function(P, id) return P.Clear(id) end,
	sample = function(unit, id)
		unit.holder = ns.MakeUnitFrameSample(unit, id, id, false)
		unit.holder:SetPoint("TOPLEFT")
		function unit:Dress()
			self.holder:Refresh()
			-- (Both bars. Forever's big health bars reach a little under the name, their art doesn't.)
			local parts, spot = self.holder.unit, self.spots and self.spots.bars
			if spot then
				local under = parts.power and parts.power:IsShown() and parts.power or parts.health
				spot:ClearAllPoints()
				spot:SetPoint("TOPLEFT", parts.health, "TOPLEFT", 0, not ns.isRetail and (parts.health:GetHeight() or 0) >= 16 and -4 or 0)
				spot:SetPoint("RIGHT", parts.health, "RIGHT", 0, 0)
				spot:SetPoint("BOTTOM", under, "BOTTOM", 0, 0)
			end
			return self.holder:GetWidth(), self.holder:GetHeight()
		end
		UnitSpots(ns.unitPage, unit)
	end,
	extra = { portrait = ShapeTiles },
	rows = {
		bars = function(P, id)
			return { Sel("ufTexture", "Texture", Textures("ufTexture")),
				P.Col("ufHealth", "Health color", "ufHealthColor", ns.CanColorByHealth and { "game", "class", "health" } or { "game", "class" },
					{ leadColor = HealthLead(id), leadTip = HealthTip }),
				Nav("byHealth", "By health", { "ufHealthR", "ufHealthMidR", "ufHealthLowR" }, function(p, r)
					return DotOf(p.Color(r, "ufHealth")) .. " " .. DotOf(p.Color(r, "ufHealthMid")) .. " " .. DotOf(p.Color(r, "ufHealthLow"))
				end, { has = function(row) return P.Value(row.r, "ufHealthColor") == "health" end }),
				P.Fades("ufGrad", "Health fades to", "ufGradient", P.HealthBase("ufHealth", HealthLead(id)), { "ufGradDir", "ufPowerGradient" }),
				P.Fades("ufPowerGrad", "Power fades to", "ufPowerGradient", function() return POWER_BLUE end, { "ufGradDir", "ufGradient" }),
				P.Way("ufGradDir", "ufGradient", "ufPowerGradient") }
		end,
		byHealth = function(P)
			return { P.Col("ufHealth", "At full"), P.Col("ufHealthMid", "At half"), P.Col("ufHealthLow", "Empty") }
		end,
		name = function(_, id)
			local rows = { Percent("ufNameSize", "Size", 50, 150, 5),
				Seg("ufNameColor", "Color", { { "game", "Default" }, { "class", "Class" }, { "white", "White" }, { "theme", "The theme's" } }),
				Sel("ufFont", "Font", Fonts("ufFont")), Sel("ufOutline", "Outline", OUTLINES) }
			if Strips(id) then
				rows[#rows + 1] = Nav("strip", "Name background", { "ufNameBack", "ufNameBackR" }, function(p, r)
					local now = p.Value(r, "ufNameBack")
					if now == "custom" then return DotOf(p.Color(r, "ufNameBack")) end
					return now == "game" and L["The game's"] or now == "hide" and L["Hidden"] or L["Default"]
				end)
			end
			rows[#rows + 1] = Nav("nameMore", "More", { "ufShadow", "ufNameCut" })
			return rows
		end,
		nameMore = function()
			return { Sel("ufShadow", "Shadow", SHADOWS), Seg("ufNameCut", "Long names", { { "game", "Default" }, { "first", "First name" } }) }
		end,
		strip = function(P)
			return { Seg("ufNameBack", "Show", { { "auto", "Default" }, { "game", "The game's" }, { "hide", "Hidden" }, { "custom", "Your color" } }),
				P.Col("ufNameBack", "Color", nil, nil, { has = function(row) return P.Value(row.r, "ufNameBack") == "custom" end }) }
		end,
		portrait = function(P)
			return { Seg("ufPortrait", "Picture", { { "game", "Their face" }, { "class", "Class icon" } }),
				-- (With a shape of ours: the game's own frame art is drawn round one size.)
				Percent("ufPortraitSize", "Size", 70, 130, 5, { has = function(row)
					local shape = P.Value(row.r, "ufShape")
					return shape ~= "game" and shape ~= "none"
				end }) }
		end,
		border = function(P)
			return P.BorderRows("ufBorder", { Percent("ufBack", "Background", 0, 100, 5, { has = function(row)
				local kind = P.Value(row.r, "ufBorder")
				if kind == "general" then kind = ns.GeneralStyleValue("ufBorder") end
				return kind ~= "game" and kind ~= nil
			end }) })
		end,
	},
}

-- Cast bars -------------------------------------------------------------------------------------------------
local function LookFrom(id)
	local now = ns.CastLookPick(id)
	return now == "own" and "default" or now
end
local function Filled(P, id)
	local fill = P.Value(id, "plateCastFill")
	return ns.CastFillOurs and ns.CastFillOurs(fill) and true or false
end
local FILL = { "plateCastFill", "plateCastSpark", "plateCastBack", "plateCastR", "plateCastChannelR", "plateCastLockedR", "plateCastStopR" }
local TEXT = { "plateCastText", "plateCastTimer", "plateCastTextSize", "plateCastTextColor", "plateCastTextR", "plateCastFont", "plateCastOutline",
	"plateCastShadow" }
local ICON = { "plateCastIcon", "plateCastIconSize", "plateCastShield", "plateCastImportant", "plateCastTarget" }
local CAST_COLORS = { "plateCastR", "plateCastChannelR", "plateCastLockedR", "plateCastStopR" }
-- (Your bar's own, over whatever look it goes by: PlateCastStyle.lua's PlayerQuick and SizedAs.)
local WIDE = { "plateCastPlayerWidthUnit", "plateCastPlayerWidth", "plateCastPlayerWidthPx" }
local QUICK = { "playerCastName", "playerCastNameAlign", "playerCastTimer", "playerCastQuickTheme" }
local function Set(key)
	local value = DB()[key]
	if value == nil then value = ns.DEFAULTS[key] end
	return value
end
local function OverOf(keys)
	return { own = function()
		for _, key in ipairs(keys) do
			if key ~= "playerCastQuickTheme" and key ~= "plateCastPlayerWidthPx" and not Same(Set(key), ns.DEFAULTS[key]) then return true end
		end
		return false
	end, clear = function(list)
		for _, key in ipairs(keys) do list[#list + 1] = { Raw(key), ns.DEFAULTS[key] } end
		return list
	end }
end
local WIDE_OVER, QUICK_OVER = OverOf(WIDE), OverOf(QUICK)
-- What a bar goes by: "default" (All cast bars, with what's its own), "game", "other" (the nameplates'), "frame".
local function FromWrites(id, value, list)
	list = list or {}
	list[#list + 1] = { Raw("plateCastOn_" .. id), value ~= "game" }
	list[#list + 1] = { Raw("plateCastGameAs_" .. id), value == "other" }
	if id ~= "BOSS" then list[#list + 1] = { Raw("plateCastFrame_" .. id), value == "frame" } end
	-- (Its unit frame's look, the rest All's: what's its own put aside, as PlateCastStyle.lua's PickLook does.)
	if value == "frame" then list[#list + 1] = { Raw("plateCastOwn_" .. id), false } end
	return list
end
local function KeyRow(key, row)
	return With(row, { key = key, over = true, now = function() return Set(key) end, writes = function(_, value) return { { Raw(key), value } } end,
		own = function() return not Same(Set(key), ns.DEFAULTS[key]) end, clear = function() return { { Raw(key), ns.DEFAULTS[key] } } end })
end
local FROM = { game = "The game's", other = "Nameplates'", frame = "Unit frame's" }
-- Your bar's name, where it is; "Hidden" by its look too.
local function Place(P)
	local now = Set("playerCastName")
	if now == "game" and LookFrom("PLAYER") == "default" and P.Value("PLAYER", "plateCastText") == false then return "hidden" end
	return now
end
local PLACES = { { "game", "Default" }, { "inbar", "In bar" }, { "above", "Above" }, { "hidden", "Hidden" } }
local MOODS = { cast = { 1 }, channel = { 2 }, locked = { 3 }, stop = { 1, "plateCastStop" } }
local MOOD_OF = { PLAYER = "cast", TARGET = "locked", BOSS = "channel" }
local CASTS = {
	page = "Unit Cast Style", title = "Cast Style", intro = "How the unit frames' cast bars look.",
	switch = "unitCastStyle", switchTip = "When on, the cast bars look the way this page sets them. When off, they use the game's own look.",
	frame = "cast", kind = "plateCast", gate = "plateCastOwn_", who = "PLAYER", tabs = "units",
	ids = { { "PLAYER", "Your cast bar" }, { "TARGET", "Target & focus" }, { "BOSS", "Boss & arena" } },
	crowd = { { "PLAYER" }, { "TARGET", "BOSS" } }, crowdScale = 1.4, oneScale = 2.2,
	titles = { bar = "Bar", castColors = "Colors", text = "Spell name", textMore = "More", icon = "Icon", border = "Border" },
	more = { textMore = "text" },
	partOf = { castColors = "bar", border = "bar", textMore = "text" },
	views = { "bar", "castColors", "text", "textMore", "icon", "border" },
	lacks = function(id, t) return t == "icon" and id == "PLAYER" end, -- (the game's has none)
	whoFor = function() return "TARGET" end,
	fixed = function(id) return id ~= "all" and LookFrom(id) ~= "default" end,
	parts = {
		{ t = "bar", keys = FILL, over = { PLAYER = WIDE_OVER }, sum = function(P, id)
			return P.Named(id, "plateCastFill", function(key) return Textures(key) end)
		end },
		{ t = "text", keys = TEXT, over = { PLAYER = QUICK_OVER }, sum = function(P, id)
			local place = id == "PLAYER" and Place(P) or "game"
			if place ~= "game" then return NameIn(Words(PLACES), place) end
			if P.Value(id, "plateCastText") == false then return L["Hidden"] end
			return P.Named(id, "plateCastFont", function(key) return Fonts(key) end) .. Sized(P.Value(id, "plateCastTextSize"))
		end },
		{ t = "icon", keys = ICON, sum = function(P, id)
			if P.Value(id, "plateCastIcon") == false then return L["Hidden"] end
			local size = P.Value(id, "plateCastIconSize")
			return size == 1 and L["Default"] or math.floor(size * 100 + 0.5) .. " %"
		end },
		{ t = "border", keys = { "plateCastBorder" }, sum = function(P, id) return NameIn(BORDERS, P.Value(id, "plateCastBorder")) end },
	},
	unusedText = "All three use the game's look",
	unused = function()
		for _, id in ipairs({ "PLAYER", "TARGET", "BOSS" }) do
			if LookFrom(id) ~= "game" and not (id == "PLAYER" and DB().playerCastStyle == false) then return false end
		end
		return true
	end,
	kindSum = function(_, id) return FROM[LookFrom(id)] and L[FROM[LookFrom(id)]] or "" end,
	ownToo = function(id) return LookFrom(id) ~= "default" or id == "PLAYER" and (WIDE_OVER.own() or QUICK_OVER.own()) end,
	clearAll = function(P, id)
		local list = FromWrites(id, "default")
		if id == "PLAYER" then
			WIDE_OVER.clear(list)
			QUICK_OVER.clear(list)
		end
		return P.Clear(id, nil, list)
	end,
	offFor = function(id) return id == "PLAYER" and DB().playerCastStyle == false and DB().unitCastStyle ~= false end,
	onFor = function() return { { Raw("playerCastStyle"), true } } end,
	records = { "playerCastStyle", "plateCastPlayerWidthUnit", "plateCastPlayerWidth", "plateCastPlayerWidthPx", "playerCastName", "playerCastNameAlign",
		"playerCastTimer", "playerCastQuickTheme", "plateCastOn_PLAYER", "plateCastOn_TARGET", "plateCastOn_BOSS", "plateCastGameAs_PLAYER",
		"plateCastGameAs_TARGET", "plateCastGameAs_BOSS", "plateCastFrame_PLAYER", "plateCastFrame_TARGET" },
	top = function(_, id)
		local rows = {}
		if id == "PLAYER" then
			rows[1] = Seg(nil, "Theme", { { "game", "The game's" }, { "cinematic", "Cinematic" } }, { over = true, key = "playerCastQuickTheme",
				own = function() return false end,
				now = function()
					local theme, edited = ns.CastQuickThemeNow()
					return not edited and theme or nil
				end,
				writes = function(_, value)
					local list = QUICK_OVER.clear({})
					for _, theme in ipairs(ns.CAST_QUICK_THEMES) do
						if theme.key == value then for key, each in pairs(theme.values) do list[#list + 1] = { Raw(key), each } end end
					end
					list[#list + 1] = { Raw("playerCastQuickTheme"), value }
					return list
				end })
		end
		local from = { { "default", "All cast bars" }, { "game", "The game's" }, { "other", "Nameplates'" } }
		if id ~= "BOSS" then from[4] = { "frame", "Unit frame's" } end
		rows[#rows + 1] = Sel(nil, "Look", Words(from), { over = true, key = "plateCastOn_" .. id, now = function() return LookFrom(id) end,
			writes = function(_, value) return FromWrites(id, value) end, own = function() return LookFrom(id) ~= "default" end,
			clear = function() return FromWrites(id, "default") end })
		return rows
	end,
	-- (Yours locked to your frame in Edit Mode is another bar in the game, set as it's made: a sample of its own.)
	variant = function(id)
		local real = id == "PLAYER" and _G.PlayerCastingBarFrame
		return type(real) == "table" and real.attachedToPlayerFrame == true and "locked" or ""
	end,
	sample = function(unit, id, mood)
		local info = MOODS[mood or MOOD_OF[id]]
		local bar = ns.MakeCastLookSample(unit, id == "PLAYER" and "player" or id == "BOSS" and "boss" or "unit", info[1], id, 0.64)
		unit.bar = bar
		if bar.EnableMouse then bar:EnableMouse(false) end
		-- (How far its icon and name stand out of the bar, so the lot is what's centered.)
		function unit:Dress()
			local P = ns.castPage
			bar:Refresh()
			if info[2] and Filled(P, id) then bar:SetStatusBarColor(unpack(P.Color(id, info[2]))) end
			if info[2] and bar.Text then bar.Text:SetText(L["Interrupted"]) end
			-- (Its name's box: the strip under the bar while that's up, else the words' own.)
			local strip, spot = bar.TextBorder, self.spots and self.spots.text
			if spot then
				local on = strip and strip:IsShown() and (strip:GetAlpha() or 1) > 0
				spot:ClearAllPoints()
				spot:SetPoint("TOPLEFT", on and bar or bar.Text, on and "BOTTOMLEFT" or "TOPLEFT", 0, 0)
				spot:SetPoint("BOTTOMRIGHT", on and strip or bar.Text, "BOTTOMRIGHT", 0, 0)
			end
			local w, h = bar:GetWidth(), bar:GetHeight()
			local left, above = 0, 0
			local icon = bar.Icon
			if id ~= "PLAYER" and icon and icon:IsShown() and (icon:GetAlpha() or 1) > 0 then left = (icon:GetWidth() or 0) + 5 end
			if id == "PLAYER" and Set("playerCastName") == "above" then above = 14 end
			-- (The icon can be taller than the bar and its name.)
			local low, base = bar.Text and bar.Text:GetBottom(), bar:GetBottom()
			local under = low and base and bar.Text:IsShown() and math.max(0, base - low) or 0
			local tall = math.max(h + under, left > 0 and icon:GetHeight() or 0)
			bar:ClearAllPoints()
			bar:SetPoint("TOPLEFT", self, "TOPLEFT", left, -above - math.max(0, (tall - h - under) / 2))
			return left + w, above + tall
		end
		local P = ns.castPage
		P.Spot(unit, "bar", bar, 0)
		if bar.Text then P.Spot(unit, "text", bar.Text, 0) end
		if id ~= "PLAYER" and bar.Icon then P.Spot(unit, "icon", bar.Icon, 0) end
	end,
	moods = { castColors = true },
	rows = {
		bar = function(P, id)
			local function Ours(row) return Filled(P, row.r) end
			local rows = { Sel("plateCastFill", "Texture", Textures("plateCastFill")),
				Nav("castColors", "Colors", CAST_COLORS, function(p, r)
					local dots = {}
					for i, key in ipairs(CAST_COLORS) do dots[i] = DotOf(p.Color(r, key:sub(1, -2))) end
					return table.concat(dots, " ")
				end, { has = Ours }),
				Percent("plateCastBack", "Background", 0, 100, 5, { has = Ours }), Sw("plateCastSpark", "Spark") }
			if id == "PLAYER" then
				local function Px() return Set("plateCastPlayerWidthUnit") == "px" end
				rows[#rows + 1] = KeyRow("plateCastPlayerWidthUnit", Seg(nil, "Width in", { { "pct", "Percent" }, { "px", "Pixels" } }))
				rows[#rows].writes = function(_, value)
					local list = { { Raw("plateCastPlayerWidthUnit"), value } }
					-- (Pixels picked with none yet: the bar's own width now.)
					if value == "px" and (tonumber(Set("plateCastPlayerWidthPx")) or 0) <= 0 then
						list[2] = { Raw("plateCastPlayerWidthPx"), ns.CastPlayerBarPixels and ns.CastPlayerBarPixels() or 200 }
					end
					return list
				end
				rows[#rows + 1] = KeyRow("plateCastPlayerWidth", Percent(nil, "Width", 20, 200, 5, { has = function() return not Px() end }))
				rows[#rows + 1] = KeyRow("plateCastPlayerWidthPx", Pixels(nil, "Width", 10, 2000, 5, { has = Px }))
				rows[#rows].own = function() return false end
			end
			return rows
		end,
		castColors = function(P)
			return { P.Col("plateCast", "Casting", nil, nil, { mood = "cast" }), P.Col("plateCastChannel", "Channeling", nil, nil, { mood = "channel" }),
				P.Col("plateCastLocked", "Can't be interrupted", nil, nil, { mood = "locked" }), P.Col("plateCastStop", "Interrupted", nil, nil, { mood = "stop" }) }
		end,
		text = function(P, id)
			local rows = {}
			local timer = Sw("plateCastTimer", "Seconds left")
			if id == "PLAYER" then
				rows[1] = KeyRow("playerCastName", Seg(nil, "Spell name", PLACES))
				rows[1].now = function() return Place(P) end
				-- (Hidden by its look, not by this row: shown again with the place picked.)
				rows[1].writes = function(_, value)
					local list = { { Raw("playerCastName"), value } }
					if value ~= "hidden" and LookFrom("PLAYER") == "default" and P.Value("PLAYER", "plateCastText") == false then
						P.Changes("PLAYER", { { "plateCastText", true } }, list)
					end
					return list
				end
				rows[1].own = function() return Set("playerCastName") ~= "game" or P.HasOwn("PLAYER", { "plateCastText" }) end
				rows[1].clear = function() return P.Clear("PLAYER", { "plateCastText" }, { { Raw("playerCastName"), "game" } }) end
				rows[2] = KeyRow("playerCastNameAlign", Seg(nil, "Name in bar", { { "center", "Center" }, { "left", "Left" } },
					{ has = function() return Set("playerCastName") == "inbar" end }))
				-- (Its look's, or its own over any look.)
				local function Look() return LookFrom("PLAYER") == "default" and P.Value("PLAYER", "plateCastTimer") == true end
				With(timer, { k = nil, key = "playerCastTimer", over = true, now = function() return Set("playerCastTimer") == true or Look() end,
					writes = function(_, value)
						local list = { { Raw("playerCastTimer"), value } }
						if not value and Look() then P.Changes("PLAYER", { { "plateCastTimer", false } }, list) end
						return list
					end,
					own = function() return Set("playerCastTimer") == true or P.HasOwn("PLAYER", { "plateCastTimer" }) end,
					clear = function() return P.Clear("PLAYER", { "plateCastTimer" }, { { Raw("playerCastTimer"), false } }) end })
			else
				rows[1] = Sw("plateCastText", "Shown")
			end
			for _, row in ipairs({ Percent("plateCastTextSize", "Size", 50, 300, 10),
				P.Col("plateCastText", "Color", "plateCastTextColor", { "game" }, { leadColor = function() return { 1, 1, 1 } end }),
				Sel("plateCastFont", "Font", Fonts("plateCastFont")), timer, Nav("textMore", "More", { "plateCastOutline", "plateCastShadow" }) }) do
				rows[#rows + 1] = row
			end
			return rows
		end,
		textMore = function()
			return { Sel("plateCastOutline", "Outline", Words({ { "general", "Default" }, { "game", "The game's" }, { "none", "None" }, { "thin", "Thin" },
				{ "thick", "Thick" } })), Sel("plateCastShadow", "Shadow", SHADOWS) }
		end,
		icon = function(P)
			return { Sw("plateCastIcon", "Icon"), Percent("plateCastIconSize", "Size", 50, 300, 10, { has = function(row)
				return P.Value(row.r, "plateCastIcon") ~= false
			end }), Sw("plateCastShield", "Shield"), Sw("plateCastImportant", "Important mark"), Sw("plateCastTarget", "Who it's cast at") }
		end,
		border = function(P) return P.BorderRows("plateCastBorder") end,
	},
}

-- (For the same page about other frames: RaidPage.lua.)
ns.LookPage = { Make = MakePage, Textures = Textures, Fonts = Fonts, NameIn = NameIn, DotOf = DotOf, With = With, Percent = Percent,
	Seg = Seg, Sel = Sel, Nav = Nav, Sized = Sized, BORDERS = BORDERS, SHADOWS = SHADOWS, OUTLINES = OUTLINES, HealthTip = HealthTip }
ns.unitPage = MakePage(UNITS)
ns.castPage = MakePage(CASTS)
ns.CreateUnitStylePanel, ns.CreateUnitCastStylePanel = ns.unitPage.Create, ns.castPage.Create
-- (Your cast bar's tab till 2026-12-26: links, favorites, the last tab open. Cast Bars, at your bar.)
function ns.UnitOldPage(page)
	if page ~= "Player Cast Style" then return page end
	local P = ns.castPage
	local view = { t = "one", r = "PLAYER" }
	if P.under and P.under:IsVisible() then P.Go(view) else P.next = view end
	return P.PAGE
end
end) -- (ns.Module "style")
