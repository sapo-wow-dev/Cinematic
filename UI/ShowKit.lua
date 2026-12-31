-- The Interface pages as one list (2026-12-26, Tools/show-one-page-plan.md; the look: Tools/show-one-page-mock.src.html):
-- a picture, a line for each frame that says when it shows, a line for each event, then + More. What a line says and
-- what a click writes: UI/ShowRow.lua. The pages' own tables: UI/ShowPages.lua.
--
--   ns.ShowPage(kit, canvas, content, page)
--   page: { name, sections, rows, events, more, extra = fn(P, card), game = fn(P, card), picture = fn(stage), open }
--   row: ns.ShowRow's, with fields = { ... } (Fields below), when = fn (its line there at all), switches = { its folded
--   switches' ids }. event: ns.ShowRow's, with label, fields, works = a row of its own (Works in), quiet = true (no
--   moment in the picture), plain = true (no switch: a line with something in it), go = fn (it leads to a view of the
--   page's own, page.view, in place of opening).
--
-- Cost: nothing outside an open page. A page opened makes its lines (about 8 pieces each); what a line opens is made at
-- its first opening, or all of it when a search asks (P.MakeAll). A click: every line read again for the picture's
-- moment, at most ~40 short reads, and the open line laid out. No loop.
local _, ns = ...
local L, S = ns.L, ns.ShowRow
if not (S and ns.CardPage) then return end

local INNER = ns.CARD_WIDTH - 8
local LABEL_X, CTRL_X, LINE_H = 28, 146, 32
local CHIP_OFF, CHIP_OFF_EDGE = { 0.06, 0.06, 0.07 }, { 0.27, 0.27, 0.29, 1 }

-- What a rule may say and still be plain ticks (ns.ReadGridRule).
local GRID = {}
for _, list in ipairs(S.LISTS) do GRID[list[2]] = true end

local function Tip(kit, frame, tip) if tip and tip ~= "" then kit.Tooltip(frame, tip) end end

-- The rule editor for a row: its rule, or its ticks' words to start from. (As UI/GridRows.lua's own: one that doesn't read
-- never stays, one that's only plain words goes back into the ticks.)
local function EditRule(P, row, label)
	ns.CloseRuleEditor()
	if type(label) == "function" then label = label() end
	local db, key = ns.GetDB(), row.key
	local kind, what = S.Read(row)
	local before = kind == "rule" and what or nil
	local start = before or kind ~= "never" and ns.RowTicksRule(key) or ""
	if start == "never" then start = "" end
	S.OpenSection(row)
	S.Need(row.fold, key)
	if not row.alone then S.KeepFollowers(key) end
	-- (A nameplate's or name's: the words it has a tick for.)
	local grid = GRID
	if row.ticks then
		grid = {}
		for word in pairs(row.ticks) do if ns.RULE_WORDS[word] == word then grid[word] = true end end
	end
	local function Put(text)
		if text and text:find("%S") then ns.GetDB().frameRules[key] = text else S.ClearRule(key) end
	end
	local function Done()
		S.Changed(row)
		P.Touched()
		P.kit.Refresh()
	end
	local function Own(name) return function() local own = ns.GetDB().rowHiddenAlpha return own and own[name] end end
	ns.OpenRuleEditor({ label = label, grid = grid, key = key,
		Text = function() return start end,
		SetText = function(typed)
			Put(typed)
			P.Touched()
		end,
		Close = function(typed)
			if typed:find("%S") and not ns.CompileRule(typed) then
				Put(before)
				return Done()
			end
			local always, ticked = ns.ReadGridRule(typed, grid, ns.RuleFightAlone(key))
			if always ~= nil then
				if typed ~= start then S.SetTicks(row, always, ticked) end
				-- (A rule there from before, untouched, stays one: only a change turns it into ticks.)
				if before and typed == start then Put(before) else Put(nil) end
				if not always and next(ticked) == nil then P.asked[key] = true end
			elseif typed ~= start or before then
				S.SetTicks(row, false, nil)
				Put(typed)
			else
				Put(nil) -- (only looked at: its ticks, as they were)
			end
			Done()
		end,
		ResetToGrid = function()
			Put(nil)
			P.asked[key] = true
			Done()
		end,
		opacity = ns.RowFadesFrames and ns.RowFadesFrames(key) and {
			own = Own(key),
			set = function(value)
				db.rowHiddenAlpha[key] = value
				S.Changed(row)
			end,
			master = function()
				local leader = ns.FollowKey and ns.FollowKey(key)
				if leader and leader ~= key and ns.RowHiddenAlpha then return ns.RowHiddenAlpha(leader) end
				return ns.TabHiddenAlpha and ns.TabHiddenAlpha() or db.hiddenAlpha or 0
			end } or nil })
end

ns.EditShowRule = EditRule -- (a page's own way to it: UI/ShowMouse.lua's Cursor)

-- What a line opens: parts one under another, each { frame, wanted = fn, fit = fn (its height), refresh = fn }. --------
local Body = {}
Body.__index = Body

function Body:Add(frame, wanted, fit, refresh)
	local part = { frame = frame, wanted = wanted, fit = fit, refresh = refresh }
	self.parts[#self.parts + 1] = part
	return part
end
function Body:Fit()
	local y = 2
	for _, part in ipairs(self.parts) do
		local shown = not part.wanted or (part.wanted() and true or false)
		part.frame:SetShown(shown)
		if shown then
			if part.refresh then part.refresh() end
			local height = math.max(part.frame.least or 0, part.fit and part.fit() or LINE_H)
			part.frame:SetHeight(height)
			part.frame:ClearAllPoints()
			part.frame:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, -y)
			y = y + height
		end
	end
	return y + 4
end
-- A line in it with its name. (What the kit's own controls ask of a line: its label and what glows.)
function Body:Line(label, tip, inset)
	if ns.PageBuildStep then ns.PageBuildStep() end -- (a settings page made ahead: may stop here till the next frame)
	local P = self.P
	local line = CreateFrame("Frame", nil, self.frame)
	line:SetSize(INNER, LINE_H)
	line.label, line.list = label, self.owner.sub
	line.edges = { top = line, bottom = line, left = line, right = line }
	local x, at = LABEL_X + (inset or 0), self.at or CTRL_X
	if label ~= "" then
		line.text = P.Text(line, "GameFontHighlightSmall", label, "TOPLEFT", x)
		line.text:SetPoint("TOPLEFT", x, -10)
		line.text:SetTextColor(0.74, 0.74, 0.76)
		line.nameRoom = at - x - 8
		-- (Longer than its column, as many are translated: on two rows, the line as tall as they need.)
		if line.text:GetStringWidth() > line.nameRoom then
			line.text:SetWordWrap(true)
			line.text:SetJustifyH("LEFT")
			line.text:SetWidth(line.nameRoom)
			line.text:SetPoint("TOPLEFT", x, -4)
			line.least = math.max(LINE_H, math.ceil(line.text:GetStringHeight()) + 8)
			line:SetHeight(line.least)
		end
	end
	if tip and tip ~= "" then
		line:EnableMouse(true)
		Tip(P.kit, line, tip)
	end
	return line
end

-- A chip: { text (or fn), on = fn, click = fn(on now), tip, dim = fn (why it can't be picked now, or nil), dots = fn (it has
-- a When of its own), picked = fn (the one opened under the chips), key, rowId, x = true (a click takes it off), remove = fn
-- (its own "x" does, beside what a click on it does: Hover Groups' frames), icon = a picture in place of its words (title: its tooltip's), button = true (it does something, it isn't on or off; so is one with
-- no on) }. Its look: ns.PaintSoftChip (UI/CardKit.lua).
local function ChipAlpha(chip) chip:SetAlpha(chip.dimmed and ns.CHIP_DIM or chip.pale and 0.55 or 1) end
local function PaintChip(chip)
	local how = chip.how
	local dim = how.dim and how.dim()
	local on, picked = not dim and how.on and how.on() and true or false, how.picked and how.picked() and true or false
	local words = type(how.text) == "function" and how.text() or how.text
	if how.dots and how.dots() then words = words .. " ..." end
	if how.x then words = words .. "  x" end
	if chip.words:GetText() ~= words then chip.words:SetText(words) end
	local width = how.icon and 27 or math.ceil(chip.words:GetStringWidth()) + (how.remove and 38 or 20)
	if how.icon and not chip.art then
		chip.art = chip:CreateTexture(nil, "ARTWORK")
		chip.art:SetPoint("CENTER")
		chip.art:SetSize(19, 19)
		chip.art:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	end
	if chip.art then
		chip.art:SetShown(how.icon ~= nil)
		if how.icon then
			chip.art:SetTexture(how.icon)
			chip.art:SetAlpha(picked and 1 or 0.7)
		end
	end
	chip:SetSize(width, 23)
	if how.remove and not chip.cut then
		local cut = CreateFrame("Button", nil, chip)
		cut:SetSize(20, 23)
		cut:SetPoint("RIGHT")
		cut:SetFrameLevel(chip:GetFrameLevel() + 2)
		cut.words = chip.P.Text(cut, "GameFontHighlightSmall", "x", "CENTER", -2)
		cut.words:SetTextColor(0.74, 0.74, 0.76)
		cut:SetScript("OnEnter", function() cut.words:SetTextColor(1, 1, 1) end)
		cut:SetScript("OnLeave", function() cut.words:SetTextColor(0.74, 0.74, 0.76) end)
		cut:SetScript("OnClick", function()
			if not chip.P.On() then return end
			chip.how.remove()
			chip.P.Touched()
			chip.P.kit.Refresh()
		end)
		cut.searchSkip = true
		chip.cut = cut
	end
	if chip.cut then
		chip.cut:SetShown(how.remove ~= nil)
		chip.words:SetPoint("CENTER", how.remove and -8 or 0, 0)
	end
	chip.dimmed = dim
	ns.PaintSoftChip(chip, on, 11, how.button or not how.on, dim and true or false, picked)
	ChipAlpha(chip)
	return width
end
local function MakeChip(P, line)
	if ns.PageBuildStep then ns.PageBuildStep() end -- (a settings page made ahead: may stop here till the next frame)
	local chip = CreateFrame("Button", nil, line)
	chip:SetFrameLevel(line:GetFrameLevel() + 2)
	chip.P = P
	chip.words = P.Text(chip, "GameFontHighlightSmall", "", "CENTER")
	chip:SetScript("OnClick", function(self)
		if not P.On() or self.dimmed or not self.how.click then return end
		self.how.click(not (self.how.on and self.how.on()), self)
		P.Touched()
		P.kit.Refresh()
	end)
	chip:SetScript("OnEnter", function(self)
		local tip, title = self.dimmed or self.how.tip, self.how.title
		if type(tip) ~= "string" or tip == "" then tip = nil end
		if not (tip or title) then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title or self.words:GetText() or "", 1, 1, 1)
		if tip then GameTooltip:AddLine(tip, nil, nil, nil, true) end
		GameTooltip:Show()
	end)
	chip:SetScript("OnLeave", GameTooltip_Hide)
	ns.SoftChipHover(chip)
	return chip
end
local function BindChip(P, chip, how)
	chip.how = how
	chip.settingKey = how.key
	chip.searchLabel = type(how.text) == "string" and how.text or nil
	chip.searchTip = type(how.tip) == "string" and how.tip or nil
	chip.RowId = how.rowId and function() return how.rowId end or nil
	chip.noSettingId = not how.key or nil
	chip.softLook = nil
	if how.key then P.controls[how.key] = chip end
	if how.rowId then P.controls["row:" .. how.rowId] = chip end
end
-- items: a list of chips, or a function giving one (what a player adds and takes off). o.at: where they start.
function Body:Chips(label, items, o)
	o = o or {}
	local P, line = self.P, self:Line(label, o.tip, o.inset)
	line.chips = {}
	local function List() return type(items) == "function" and items() or items end
	-- (A search asks for every setting: each chip there by its name, drawn once its line opens.)
	P.makers[#P.makers + 1] = function()
		for i, how in ipairs(List()) do
			if not line.chips[i] then
				line.chips[i] = MakeChip(P, line)
				BindChip(P, line.chips[i], how)
			end
		end
	end
	local function Lay()
		local list, left = List(), o.at or self.at or CTRL_X
		local x, y, n = left, 5, 0
		for i, how in ipairs(list) do
			local chip = line.chips[i]
			if not chip then
				chip = MakeChip(P, line)
				line.chips[i] = chip
			end
			if chip.how ~= how then BindChip(P, chip, how) end
			local here = not how.need or how.need()
			chip:SetShown(here and true or false)
			if here then
				local width = PaintChip(chip)
				if x > left and x + width > (self.inner or INNER) - 12 then x, y = left, y + 27 end
				chip:ClearAllPoints()
				chip:SetPoint("TOPLEFT", x, -y)
				x, n = x + width + 6, n + 1
			end
		end
		for i = #list + 1, #line.chips do line.chips[i]:Hide() end
		return n == 0 and LINE_H or y + 27
	end
	self:Add(line, o.wanted, Lay)
	return line
end

-- A small round button: the quill, a "x".
local function Small(P, line, words, tip, click)
	local button = CreateFrame("Button", nil, line)
	button:SetSize(24, 24)
	button:SetFrameLevel(line:GetFrameLevel() + 2)
	ns.CardBox(button, CHIP_OFF, CHIP_OFF_EDGE, 7)
	if words then
		button.words = P.Text(button, "GameFontNormalSmall", words, "CENTER")
	else
		button.icon = button:CreateTexture(nil, "ARTWORK")
		button.icon:SetTexture(ns.TEXTURES .. "Quill")
		button.icon:SetSize(14, 14)
		button.icon:SetPoint("CENTER")
	end
	button:SetScript("OnClick", function(self) if P.On() then click(self) end end)
	button.searchSkip = true
	Tip(P.kit, button, tip)
	return button
end
local function Quill(P, line, row, label)
	return Small(P, line, nil, L["Edit as a rule"], function() EditRule(P, row, label) end)
end

-- A row's rule in place of its choices: a click opens the editor, the x gives the choices back. how: { label, name (the
-- editor's), inset, wanted, text = fn (the rule now), back = fn (the x), tip (the x's) }.
function Body:RuleLine(row, how)
	local P = self.P
	local said, at = self:Line(how.label, nil, how.inset), self.at or CTRL_X
	local rule = CreateFrame("Button", nil, said)
	rule:SetPoint("TOPLEFT", at, -4)
	rule:SetSize(INNER - at - 48, 24)
	rule:SetFrameLevel(said:GetFrameLevel() + 2)
	rule.words = P.Text(rule, "GameFontHighlightSmall", "", "LEFT", 10)
	rule.words:SetWidth(INNER - at - 68)
	rule.words:SetJustifyH("LEFT")
	rule.searchSkip = true
	ns.CardBox(rule, CHIP_OFF, CHIP_OFF_EDGE, 7)
	rule:SetScript("OnClick", function() if P.On() then EditRule(P, row, how.name) end end)
	rule:SetScript("OnEnter", function(self2)
		GameTooltip:SetOwner(self2, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["Rule"], 1, 1, 1)
		GameTooltip:AddLine(self2.words:GetText() or "", 1, 1, 1, true)
		GameTooltip:AddLine(L["Click to open the editor."], 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	rule:SetScript("OnLeave", GameTooltip_Hide)
	local off = Small(P, said, "x", how.tip, function()
		how.back()
		P.Touched()
		P.kit.Refresh()
	end)
	off:SetPoint("TOPRIGHT", -14, -4)
	said.rule, said.off = rule, off
	self:Add(said, how.wanted, nil, function() rule.words:SetText(ns.ColoredRule(how.text())) end)
	return said
end

-- When a row shows: its answer, then only what that answer needs. how: { label (the bar's name), name (the rule
-- editor's), wanted, works = true (an event's Works in: no bar, nothing lit is everywhere), own = true (a chip's own: its
-- Always reads "With it"), noNever = true (its switch is that), inset }.
function Body:Answer(row, how)
	local P, page = self.P, self.P.page
	local kit, inset, at = P.kit, how.inset, self.at or CTRL_X
	local function Wanted() return not how.wanted or how.wanted() end
	local function Kind()
		local kind, what, ticks = S.Read(row)
		if kind == "never" and P.asked[row.key] then kind = "when" end
		if how.works and kind == "always" or how.noNever and kind == "never" then kind = "when" end
		if row.with and kind == "same" then kind = "with" end
		return kind, what, ticks
	end
	P.Kind = P.Kind or {}
	P.Kind[row.key] = Kind
	local function Plain() return Wanted() and Kind() ~= "rule" end

	local line = self:Line(how.label, nil, inset)
	if how.works then
		line.RowId = function() return row.key end
		local value = P.Text(line, "GameFontHighlightSmall", "", "TOPLEFT", CTRL_X)
		value:SetPoint("TOPLEFT", CTRL_X, -10)
		value:SetTextColor(0.66, 0.66, 0.68)
		value:SetWidth(INNER - CTRL_X - 50)
		value:SetJustifyH("LEFT")
		line.quill = Quill(P, line, row, how.name)
		line.quill:SetPoint("TOPRIGHT", -14, -4)
		self:Add(line, Plain, nil, function()
			value:SetText(S.Read(row) == "always" and L["Everywhere"] or (S.Says(row)))
		end)
	else
		-- (A chip's own: as the frame it's on. One that can also stay without it, a minimap part, has both.)
		local choices = { { "always", how.own and not row.with and L["With it"] or L["Always"] }, { "when", L["When..."] } }
		if row.with then table.insert(choices, 1, { "with", L["With it"] }) end
		-- (Same as: only where another line is there to follow, and never for a chip's own.)
		local others = 0
		for _, each in ipairs(page.all) do if each ~= row then others = others + 1 end end
		if not how.own and not row.alone and (others > 0 or S.Read(row) == "same") then choices[3] = { "same", L["Same as..."] } end
		if not how.noNever then choices[#choices + 1] = { "never", L["Never"] } end
		local function Leaders()
			local list, now = {}, nil
			local kind, leader = S.Read(row)
			if kind == "same" then now = leader end
			local function Loops(key)
				for _ = 1, 9 do
					local k, to = S.Read(P.rowOf[key] or { key = key })
					if k ~= "same" then return false end
					if to == row.key then return true end
					key = to
				end
			end
			local found
			for _, each in ipairs(page.all) do
				if each ~= row and not each.alone and (not each.when or each.when()) and (each.key == now or not Loops(each.key)) then
					list[#list + 1] = { value = each.key, text = each.label }
					found = found or each.key == now
				end
			end
			if now and not found then table.insert(list, 1, { value = now, text = S.Name(now, page) }) end
			return list
		end
		local bar = P.Picks(line, { choices = choices, get = Kind, set = function(value)
			P.asked[row.key] = value == "when" or nil
			if value == Kind() and value ~= "when" then return end
			if value == "always" then
				S.SetAlways(row)
			elseif value == "with" then
				S.SetSame(row, row.with)
			elseif value == "never" then
				S.SetNever(row)
			elseif value == "same" then
				-- (The one it started with, else the page's first that isn't itself following one.)
				local start, first = ns.FOLLOW_DEFAULTS[row.key] or ns.ROW_FALLBACK[row.key], nil
				for _, each in ipairs(Leaders()) do
					if each.value == start then first = start break end
					if not first and S.Read(P.rowOf[each.value] or { key = each.value }) ~= "same" then first = each.value end
				end
				if first then S.SetSame(row, first) end
			else
				S.SetWhen(row)
			end
		end }, at)
		line.bar = bar
		local drop
		if choices[3] and choices[3][1] == "same" then
			drop = kit.Dropdown(P.content, { key = nil, get = function() local kind, leader = S.Read(row) return kind == "same" and leader or nil end,
				set = function(value) S.SetSame(row, value) end }, Leaders, 170, P.Touched)
			if drop then
				drop:SetParent(line)
				drop:SetFrameLevel(line:GetFrameLevel() + 2)
				line.drop = drop
			end
		end
		line.quill = Quill(P, line, row, how.name)
		line.quill:SetPoint("LEFT", bar, "RIGHT", 8, 0)
		self:Add(line, Plain, function()
			if not (drop and drop:IsShown()) then return LINE_H end
			-- (No room beside the bar, as in longer languages: under it.)
			local under = at + bar:GetWidth() + 8 + 170 > INNER - 10
			drop:ClearAllPoints()
			drop:SetPoint("TOPLEFT", line, "TOPLEFT", under and at or at + bar:GetWidth() + 8, under and -32 or -3)
			return under and LINE_H + 30 or LINE_H
		end, function()
			local kind = Kind()
			bar:ClearAllPoints()
			bar:SetPoint("TOPLEFT", line, "TOPLEFT", at, -4)
			bar:Refresh()
			line.quill:SetShown(kind == "when")
			if how.quillEnd then
				line.quill:ClearAllPoints()
				line.quill:SetPoint("TOPRIGHT", line, "TOPRIGHT", -14, -4)
			end
			if drop then drop:SetShown(kind == "same") end
		end)
	end

	local said = self:RuleLine(row, { label = (how.works or how.noNever) and how.label or L["Rule"], name = how.name, inset = inset,
		wanted = function() return Wanted() and Kind() == "rule" end, text = function() return select(2, Kind()) end,
		tip = L["Back to the choices, as they were."], back = function()
			S.RemoveRule(row)
			P.asked[row.key] = true
		end })

	local function When() return Wanted() and Kind() == "when" end
	local function Words(words)
		local list = {}
		for _, word in ipairs(words) do
			list[#list + 1] = { text = S.WORD_NAMES[word] or word,
				on = function() return S.Lit(row, word) and not (how.works and S.Read(row) == "always") end,
				click = function(on)
					if how.works and S.Read(row) == "always" then S.SetTicks(row, false, {}) end
					S.SetWord(row, word, on)
					if how.works and S.Read(row) == "never" then S.SetAlways(row) end
					P.asked[row.key] = not how.works or nil
					if not how.works or P.moment ~= "event" then P.SetMoment(word, P.page.oneButton) end
				end }
		end
		return list
	end
	local combat = self:Chips(L["Combat"], Words(row.combat or S.COMBAT_WORDS), { wanted = When, inset = inset })
	local places = self:Chips(L["Location"], Words(row.places or S.PLACE_WORDS), { wanted = When, inset = inset })
	return { line = line, said = said, combat = combat, places = places }
end

-- The same choices on a page of ns.CardPage's own (Screen Effects, 2026-12-28: "update the show in rows to look nicer"):
-- under owner, a line that opens. row: ns.ShowRow's; one that shows nowhere is off by its own switch, so no Never.
-- at: where the page's controls start. Made with the page (two lines of chips), and nothing runs by itself.
function ns.CardShowIn(P, kit, content, owner, row, at)
	P.kit, P.content = kit, content
	P.asked, P.makers, P.rowOf = P.asked or {}, P.makers or {}, P.rowOf or {}
	P.page = P.page or { all = {} }
	P.SetMoment = P.SetMoment or function() end -- (its picture has no moments)
	P.rowOf[row.key], row.alone = row, true
	local frame = CreateFrame("Frame", nil, owner.sub.host)
	frame:SetSize(INNER, 1)
	owner.sub:Part(frame)
	local body = setmetatable({ P = P, frame = frame, parts = {}, owner = owner, at = at }, Body)
	local made = #P.makers
	body.answer = body:Answer(row, { label = L["Show in"], name = row.label, noNever = true, quillEnd = true })
	for i = made + 1, #P.makers do P.makers[i]() P.makers[i] = nil end -- (every chip there for the search)
	-- (Its name as the page's other lines have theirs, what's under it smaller.)
	for _, line in ipairs({ body.answer.line, body.answer.said }) do
		line.text:SetFontObject("GameFontHighlight")
		line.text:SetTextColor(1, 1, 1)
		if not line.least then line.text:SetPoint("TOPLEFT", LABEL_X, -9) end
	end
	frame.fit = function() return body:Fit() end
	owner.body = body
	return body
end

-- A slider on a line of its own. how: ns.CardPage's slider, with off = { get, set } (its switch: off, only that is left),
-- deep = fn(click) (its ">" and what it does).
function Body:Slide(label, how, o)
	o = o or {}
	local P, line = self.P, self:Line(label, how.tip, o.inset)
	local slider = P.Slider(line, how)
	slider:ClearAllPoints()
	slider:SetPoint("TOPLEFT", line, "TOPLEFT", CTRL_X, -8)
	line.slider = slider
	local on, deep
	if how.off then
		on = P.Switch(line, { key = how.off.key, get = how.off.get, set = how.off.set, label = label, tip = how.tip })
		on:ClearAllPoints()
		on:SetPoint("TOPRIGHT", line, "TOPRIGHT", -14, -7)
		line.switch = on
	end
	if how.deep then
		deep = Small(P, line, ">", L["More"], function() how.deep.set(not how.deep.get()) P.Layout() P.kit.Refresh() end)
		deep:SetPoint("TOPRIGHT", line, "TOPRIGHT", -58, -4)
		line.deep = deep
	end
	self:Add(line, o.wanted, nil, function()
		local shown = not on or how.off.get()
		slider:SetShown(shown)
		if on then on:Refresh() end
		if deep then
			deep:SetShown(shown)
			deep.words:SetText(how.deep.get() and "v" or ">")
		end
	end)
	return line
end

-- Where you are now on a limit's slider: a small arrow in the resource's color, over it. Gold is where the frame shows, so
-- in the gold it's up. The game may hide the number (Forever): an unseen status bar takes it and its fill's edge carries
-- the arrow (rule forever.statusbar.secret-clip-edge). Only on the slider that decides now, only for what counts now.
-- Cost: its events are on while it's on screen, two calls each.
local function PowerType(token)
	for _, kind in ipairs(token and ns.POWER_KINDS or {}) do
		if kind[1] == token then return kind[2] end
	end
end
local COLORS = { MANA = { 0.36, 0.55, 1 }, ENERGY = { 1, 0.88, 0.29 }, FOCUS = { 1, 0.6, 0.3 }, RAGE = { 1, 0.29, 0.23 }, MAELSTROM = { 0.29, 0.66, 1 },
	RUNIC_POWER = { 0.3, 0.85, 1 }, INSANITY = { 0.7, 0.4, 1 }, LUNAR_POWER = { 0.48, 0.63, 1 }, FURY = { 0.85, 0.35, 1 }, PAIN = { 1, 0.61, 0 },
	health = { 0.29, 0.87, 0.31 } }
ns.POWER_MARK_COLORS = COLORS
local PHASES = { fight = 1, after = 2, out = 3 }
local function Mark(slider, limit, which)
	local bar = CreateFrame("StatusBar", nil, slider)
	local thumb = slider:GetThumbTexture()
	local half = (thumb and thumb:GetWidth() or 0) / 2
	bar:SetPoint("BOTTOMLEFT", slider, "LEFT", half, 3)
	bar:SetPoint("BOTTOMRIGHT", slider, "RIGHT", -half, 3)
	bar:SetHeight(6)
	bar:SetFrameLevel(slider:GetFrameLevel() + 3)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	-- (Out of the page's size: the arrow's place comes from a hidden number, and counted in it made the page's scroll
	-- range hidden too, the wheel dead: B243, rule forever.scrollframe.secret-range.)
	if bar.SetIgnoringChildrenForBounds then bar:SetIgnoringChildrenForBounds(true) end
	local fill = bar:GetStatusBarTexture()
	fill:SetVertexColor(0, 0, 0, 0)
	local arrow = bar:CreateTexture(nil, "OVERLAY")
	arrow:SetSize(9, 6)
	arrow:SetPoint("BOTTOM", fill, "BOTTOMRIGHT", 0, 0)
	local token = limit.res or limit.token
	local color, kind, unit = COLORS[token or "health"], PowerType(token), limit.unit or "player"
	arrow:SetColorTexture(color[1], color[2], color[3], 1)
	-- (A triangle: its two lower corners meet.)
	if arrow.SetVertexOffset then
		arrow:SetVertexOffset(2, 4.5, 0)
		arrow:SetVertexOffset(4, -4.5, 0)
	end
	bar.searchSkip, bar.arrow = true, arrow
	local function Now()
		local fighting, after = ns.KeepUpPhase()
		local on = PHASES[which] == (fighting and 1 or after and 2 or 3)
			and (not limit.res or ns.PowerCountsNow(ns.GetDB(), limit.base, limit.res))
		arrow:SetShown(on and true or false)
		if not on then return end
		bar:SetMinMaxValues(0, kind and UnitPowerMax(unit, kind) or not kind and UnitHealthMax(unit) or 1)
		bar:SetValue(kind and UnitPower(unit, kind) or not kind and UnitHealth(unit) or 0)
	end
	bar.Now = Now
	bar:SetScript("OnEvent", Now)
	bar:SetScript("OnShow", function(self)
		for _, event in ipairs(kind and { "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }
			or { "UNIT_HEALTH", "UNIT_MAXHEALTH" }) do self:RegisterUnitEvent(event, unit) end
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		Now()
	end)
	bar:SetScript("OnHide", function(self) self:UnregisterAllEvents() end)
	local refresh = slider.Refresh
	function slider:Refresh()
		refresh(self)
		if bar:IsVisible() then Now() end
	end
	if bar:IsVisible() then bar:GetScript("OnShow")(bar) end
	slider.now = bar
end
-- One that rests empty: gold from its thumb up, not up to it.
local function GoldOver(slider)
	local fill, track, thumb = slider.skinFill, slider.skinTrack, slider:GetThumbTexture()
	if not (fill and track and thumb) then return end
	fill:ClearAllPoints()
	fill:SetPoint("LEFT", thumb, "CENTER")
	fill:SetPoint("RIGHT", track, "RIGHT")
end

-- A health or power limit: the share out of fights, and under its ">" the rest.
function Body:Limit(row, limit, wanted)
	local P = self.P
	local id = "limit:" .. limit.key
	local function Shown() return wanted() end
	local function Out() return (S.Limit(limit)) end
	local function Deep() return Shown() and Out() > 0 and P.deep == id end
	local over = limit.over
	local function Percent(top, always) return function(value)
		if always and Out() >= 1 and value == (over and 0 or 100) then return L["Always"] end
		if over then return value >= 100 and L["Off"] or ("%d%%"):format(value) end
		if value <= 0 then return L["Off"] end
		if top and value >= 100 then return L["Always"] end
		return ("%d%%"):format(value)
	end end
	-- (A resource's line: 5 to 95%, its switch turns it off.)
	local function Share(which, at)
		return function()
			local share = select(at, S.Limit(limit))
			return over and S.OverOf(share) or which == "out" and S.OutToSlider(share) or share
		end, function(value)
			if which == "out" and not over then value = S.SliderToOut(value) end
			if limit.res and which == "out" then value = math.max(over and 0 or 0.05, math.min(over and 0.95 or 1, value)) end
			S.SetLimit(limit, which, over and S.ToShare(value) or value)
			if limit.res then
				P.resNow = limit.res
				P.SetMoment(which == "fight" and "combat" or which == "out" and "res" or P.moment)
			end
		end
	end
	local key = limit.saved -- (its settings' name, for /cine find and the Why window; a row's other resources have none)
	local function Drawn(line, which)
		if over then GoldOver(line.slider) end
		Mark(line.slider, limit, which)
	end
	local out, setOut = Share("out", 1)
	Drawn(self:Slide(limit.under, { key = key and key .. "Always", get = out, set = setOut, min = 0, max = 100, step = 5, scale = 100,
		fmt = Percent(false, true), tip = limit.tip,
		off = { get = function() return Out() > 0 end, set = function(on)
			S.LimitSwitch(limit, on)
			P.deep = nil
			if on and limit.kind == "health" then P.SetMoment("low") end
			if on and (limit.res or limit.token) then
				P.resNow = limit.res or limit.token
				P.SetMoment("res")
			end
		end },
		deep = { get = function() return P.deep == id end, set = function(open) P.deep = open and id or nil end } },
		{ wanted = Shown }), "out")
	local fight, setFight = Share("fight", 2)
	Drawn(self:Slide(L["In combat"], { key = key, get = fight, set = setFight, min = 0, max = 100, step = 5, scale = 100, fmt = Percent(true) },
		{ wanted = function() return Deep() and not S.Lit(row, "combat") end, inset = 14 }), "fight")
	local after, setAfter = Share("after", 3)
	Drawn(self:Slide(L["After a fight"], { key = key and key .. "Calm", get = after, set = setAfter, min = 0, max = 100, step = 1, scale = 100,
		fmt = Percent(true) }, { wanted = Deep, inset = 14 }), "after")
	if limit.fade then
		local full, setFull = Share("full", 4)
		self:Slide(L["Fully shown at"], { key = limit.key .. "Fade", get = full, set = setFull, min = 0, max = 95, step = 5, scale = 100,
			fmt = Percent(false) }, { wanted = Deep, inset = 14 })
	end
end

-- The rest of what a line has, in its own order. ------------------------------------------------------------
-- { kind = "chips", label, items, like = a first chip that takes the others' place, tip }: an item is a chip as above, or
--   (like.shared = fn: two picks in place of that chip, its words and Custom; the chips only with Custom)
--   { text, own = a row of its own (its Always is "With it") }: a click turns it on or off and opens its own When.
-- { kind = "slider" | "switch" | "picks" | "menu", label, ... } the kit's own; { kind = "say", label, text = fn }
-- { kind = "link", text, click, tip }; { kind = "list", label, items = fn, add = fn(button) or typed = { tip, add } }
-- { kind = "works", row = a row of its own, name }: where that works.
-- { kind = "custom", make = fn(body, line, P) giving fit, refresh, label }
-- Each: need = fn; first = true (over the answer); whenOnly = true (only while the answer is When); keep = true (there with
-- Never too).
local Fields = {}
-- item: { text, own, tip, need, dim, likeRow = the row it shows while "Same as..." is lit, held = fn (its line is off) }.
-- field.before(item): true when it did what the click was for.
local function OwnItem(P, field, item)
	local row = item.own
	local function Now() return field.like and item.likeRow and field.like.get() and item.likeRow or row end
	local function On() return not (field.held and field.held()) and S.Read(Now()) ~= "never" end
	return { text = item.text, tip = item.tip, rowId = row.key, key = item.key, dim = item.dim, need = item.need, on = On,
		dots = function()
			local kind = S.Read(Now())
			return kind == "when" or kind == "rule" or row.with ~= nil and kind == "always"
		end,
		picked = function() return P.pick == row.key and not (field.like and field.like.get()) end,
		click = function(on)
			if field.like and field.like.get() then field.like.set(false, true) end
			if field.before and field.before(item) then
				P.pick = row.key
				return
			end
			local kind = S.Read(row)
			if kind == "when" or kind == "rule" or row.with and kind == "always" then
				P.pick = P.pick ~= row.key and row.key or nil
				return
			end
			if not on then S.SetNever(row) elseif row.with then S.SetSame(row, row.with) else S.SetAlways(row) end
			P.asked[row.key] = nil
			P.pick = row.key
		end }
end
function Fields.chips(body, field, wanted)
	local P, list, like = body.P, field.items, field.like
	local made, first = {}, nil -- (item -> its chip, kept)
	local picks -- (like.shared's line: its two picks)
	if like and like.shared then
		picks = body:Line(field.label, field.tip)
		picks.bar = P.Picks(picks, { key = like.key, label = field.label, get = like.get, choices = { { true, like.shared }, { false, L["Custom"], like.tip } },
			set = function(same)
				P.pick = nil
				like.set(same)
			end }, CTRL_X)
		body:Add(picks, wanted, nil, function() picks.bar:Refresh() end)
		picks.asked = wanted
		wanted = function() return picks.asked() and not like.get() end
	elseif like then
		first = { text = like.text, tip = like.tip, key = like.key, on = like.get, click = function(on)
			P.pick = nil
			like.set(on)
		end }
	end
	local function Items() return type(list) == "function" and list() or list end
	-- (None on this client: no row.)
	local asked = wanted
	wanted = function() return asked() and #Items() > 0 end
	local function Chips()
		local out = {}
		if first then out[1] = first end
		for _, item in ipairs(Items()) do
			made[item] = made[item] or item.own and OwnItem(P, field, item) or item
			out[#out + 1] = made[item]
		end
		return out
	end
	local line = body:Chips(picks and "" or field.label, type(list) == "function" and Chips or Chips(), { tip = not picks and field.tip or nil, wanted = wanted })
	line.settingKey = field.found -- (chips that are one setting between them: its name)
	if picks then
		-- (A part looked for while they're put away: the picks glow, nothing is changed.)
		local function Aim()
			local away = like.get()
			for _, chip in ipairs(line.chips) do
				local edges, at = chip.searchEdges or {}, away and picks.bar or chip
				chip.searchEdges = edges
				edges.top, edges.bottom, edges.left, edges.right = at, at, at, at
			end
		end
		P.makers[#P.makers + 1] = Aim
		body:Add(CreateFrame("Frame", nil, body.frame), picks.asked, function() return 0.1 end, Aim)
	-- (While "Same as..." is lit the rest only show what that gives: paler, a click makes them its own.)
	elseif like then
		body:Add(CreateFrame("Frame", nil, body.frame), wanted, function() return 0.1 end, function()
			local same = like.get()
			for i, chip in ipairs(line.chips) do
				chip.pale = i > 1 and same or nil
				ChipAlpha(chip)
			end
		end)
	end
	-- (The picked one's own When, in one place under them: made as it's first picked. A search finds the chip.)
	local inners, spot = {}, CreateFrame("Frame", nil, body.frame)
	spot:SetSize(INNER, 1)
	local function Inner(item)
		local key = item.own.key
		if not inners[key] then
			local frame = CreateFrame("Frame", nil, spot)
			frame:SetSize(INNER, 1)
			frame:SetPoint("TOPLEFT")
			local inner = setmetatable({ P = P, frame = frame, parts = {}, owner = body.owner }, Body)
			inner:Answer(item.own, { label = item.text, name = item.name or item.text, own = true, inset = 14 })
			inners[key] = inner
		end
		return inners[key]
	end
	local function Picked()
		if P.pick == nil or like and like.get() then return nil end
		for _, item in ipairs(Items()) do
			if item.own and item.own.key == P.pick and (not item.need or item.need()) then return item end
		end
	end
	body:Add(spot, function() return wanted() and Picked() ~= nil end, function()
		local item = Picked()
		local inner = Inner(item)
		for _, each in pairs(inners) do each.frame:SetShown(each == inner) end
		return inner:Fit()
	end)
end
function Fields.slider(body, field, wanted) return body:Slide(field.label, field, { wanted = wanted }) end
-- (inline: where the sliders start, for one among them; else at the right edge. moment: what the picture goes to by it.)
Fields["switch"] = function(body, field, wanted)
	local P = body.P
	local line = body:Line(field.inline and field.label or "", field.tip)
	if not field.inline then
		line.label = field.label
		line.text = P.Text(line, "GameFontHighlightSmall", field.label, "LEFT", LABEL_X)
		line.text:SetTextColor(0.74, 0.74, 0.76)
		P.Fit(line.text, INNER - LABEL_X - 70)
	end
	local set = field.moment and function(value)
		if field.set then field.set(value) else ns.GetDB()[field.key] = value end
		P.SetMoment(field.moment)
	end or field.set
	local on = P.Switch(line, { key = field.key, get = field.get, set = set, tip = field.tip, label = field.label })
	on:ClearAllPoints()
	on:SetPoint(field.inline and "LEFT" or "RIGHT", line, field.inline and "LEFT" or "RIGHT", field.inline and CTRL_X or -14, 0)
	line.switch = on
	body:Add(line, wanted, nil, function() on:Refresh() end)
	return line
end
function Fields.picks(body, field, wanted)
	local line = body:Line(field.label, field.tip)
	line.bar = body.P.Picks(line, field, CTRL_X)
	body:Add(line, wanted, nil, function() line.bar:Refresh() end)
	return line
end
function Fields.menu(body, field, wanted)
	local P = body.P
	local line = body:Line(field.label, field.tip)
	local key = field.get and { key = field.key, get = field.get, set = field.set } or field.key
	local drop = P.kit.Dropdown(P.content, key, field.choices, field.width or 230, function(value)
		if field.changed then field.changed(value) end
		P.Touched()
	end)
	if drop then
		drop:SetParent(line)
		drop:ClearAllPoints()
		drop:SetPoint("TOPLEFT", line, "TOPLEFT", CTRL_X, -3)
		drop:SetFrameLevel(line:GetFrameLevel() + 2)
		drop.searchLabel, drop.settingKey, drop.searchSkip = field.label, field.key, nil
		if field.key then P.controls[field.key] = drop end
		if field.tip then P.kit.Tooltip(drop, field.tip) end
	end
	body:Add(line, function() return drop and wanted() end)
	return line
end
function Fields.say(body, field, wanted)
	local line = body:Line(field.label, field.tip)
	local value = body.P.Text(line, "GameFontHighlightSmall", "", "TOPLEFT", CTRL_X)
	value:SetPoint("TOPLEFT", CTRL_X, -10)
	value:SetTextColor(0.66, 0.66, 0.68)
	body:Add(line, wanted, nil, function() value:SetText(field.text() or "") end)
	return line
end
function Fields.link(body, field, wanted)
	local P, line = body.P, body:Line("", nil)
	local link = CreateFrame("Button", nil, line)
	link.words = P.Text(link, "GameFontHighlightSmall", "", "LEFT", 0)
	link.words:SetTextColor(0.79, 0.73, 0.42)
	-- (does: it does something here, among the controls; else it leads somewhere.)
	link:SetPoint("LEFT", field.does and CTRL_X or LABEL_X, 0)
	link:SetFrameLevel(line:GetFrameLevel() + 2)
	link:SetScript("OnClick", field.does and function()
		if not P.On() then return end
		field.click()
		P.Touched()
		P.kit.Refresh()
	end or field.click)
	Tip(P.kit, link, field.tip)
	line.link = link
	body:Add(line, wanted, nil, function()
		link.words:SetText((type(field.text) == "function" and field.text() or field.text) .. (field.does and "" or " >"))
		link:SetSize(math.ceil(link.words:GetStringWidth()) + 4, 24)
	end)
	return line
end
-- What a player adds and takes off: a chip each with its x, then "+ Add" or a box to type in. field.typed.open, { get, set }:
-- the box waits behind a "+ Add" chip, under field.typed.suggest's names (a function), a chip each that adds it. An item
-- with no remove stays: no x.
local Typed
function Fields.list(body, field, wanted)
	local open = field.typed and field.typed.open
	local line = body:Chips(field.label, function()
		local list = {}
		for _, item in ipairs(field.items()) do
			list[#list + 1] = { text = item.text, tip = item.tip, x = item.remove ~= nil, on = function() return true end, click = item.remove }
		end
		if field.add then
			list[#list + 1] = { text = function() return "+ " .. (type(field.addText) == "function" and field.addText() or field.addText or L["Add"]) end,
				tip = field.tip, click = function(_, chip) field.add(chip) end }
		end
		if open then
			list[#list + 1] = { text = function() return (open.get() and "- " or "+ ") .. L["Add"] end,
				click = function() open.set(not open.get()) end }
		end
		return list
	end, { tip = open and field.tip, wanted = function() return wanted() and (field.add ~= nil or open ~= nil or #field.items() > 0) end })
	if field.key then line.settingKey, line.searchLabel = field.key, field.label end
	if field.typed then Typed(body, field, line, wanted) end
	return line
end
-- What a list is added to with, under its line: the names suggested, the box to type in.
function Typed(body, field, line, wanted)
	local P, open = body.P, field.typed.open
	-- (The box's own answer: the line above goes by wanted.)
	local function Adding() return wanted() and (not open or open.get()) end
	if field.typed.suggest then
		line.suggested = body:Chips("", function()
			local list = {}
			for _, name in ipairs(field.typed.suggest()) do
				-- (Its words a function: yours now, nothing for the search to keep.)
				list[#list + 1] = { text = function() return "+ " .. name end, click = function() field.typed.add(name) end }
			end
			return list
		end, { wanted = function() return Adding() and #field.typed.suggest() > 0 end })
	end
	local type_ = body:Line("", nil)
	local name = P.Text(type_, "GameFontHighlightSmall", field.label, "TOPLEFT", LABEL_X)
	name:SetPoint("TOPLEFT", LABEL_X, -10)
	name:SetTextColor(0.74, 0.74, 0.76)
	local box = CreateFrame("EditBox", nil, type_)
	box:SetFontObject("GameFontHighlightSmall")
	box:SetAutoFocus(false)
	box:SetSize(230, 24)
	box:SetTextInsets(10, 10, 0, 0)
	box:SetPoint("TOPLEFT", CTRL_X, -4)
	ns.CardBox(box, CHIP_OFF, CHIP_OFF_EDGE, 7)
	box.noSettingId, box.searchLabel = true, field.typed.label or field.label
	Tip(P.kit, box, field.typed.tip)
	local function Take()
		local text = (box:GetText() or ""):match("^%s*(.-)%s*$")
		if text == "" or not P.On() then return end
		box:SetText("")
		field.typed.add(text)
		P.Touched()
		P.kit.Refresh()
	end
	box:SetScript("OnEnterPressed", Take)
	box:SetScript("OnEscapePressed", box.ClearFocus)
	local add = ns.PanelButton(type_)
	add:SetSize(70, 24)
	add:SetText(L["Add"])
	add:SetPoint("LEFT", box, "RIGHT", 8, 0)
	add:SetScript("OnClick", Take)
	add.searchSkip = true
	line.box, line.add = box, add
	body:Add(type_, Adding, nil, function() name:SetShown(not open and #field.items() == 0) end)
end
-- A name over the ones under it, a hairline over it. field.add, { get, set }: "+ Add" at its end.
function Fields.heading(body, field, wanted)
	local P, line = body.P, body:Line("", field.tip)
	local hair = line:CreateTexture(nil, "ARTWORK")
	hair:SetColorTexture(0.2, 0.2, 0.21, 1)
	hair:SetPoint("TOPLEFT", 12, -5)
	hair:SetPoint("TOPRIGHT", -12, -5)
	hair:SetHeight(1)
	line.label = field.label
	line.text = P.Text(line, "GameFontNormalSmall", field.label, "TOPLEFT", LABEL_X)
	line.text:SetPoint("TOPLEFT", LABEL_X, -17)
	line.settingKey, line.searchLabel = field.key, field.key and field.label
	if field.add then
		local chip = MakeChip(P, line)
		BindChip(P, chip, { text = function() return (field.add.get() and "- " or "+ ") .. L["Add"] end, click = function() field.add.set(not field.add.get()) end })
		chip:SetPoint("TOPRIGHT", -14, -11)
		line.adder = chip
	end
	body:Add(line, wanted, function() return 36 end, function() if line.adder then PaintChip(line.adder) end end)
	return line
end
-- A list of a player's own, a row each: its pictures, its name, what's set, a switch; a click opens its settings in it.
-- { kind = "rows", key, label, tip, typed (as a list's, with open), rows = fn giving each { key, text, more ("+1"), icons, says,
-- faint, on = fn, set = fn(on), open (now), click = fn (nil: nothing to open) }, fields = what an open one holds }.
-- Cost: a row's frames made as it's first there (a rounded box, a switch, a picture for each of its icons), what one
-- holds made once and moved to the open one. Drawn again as the page is laid out.
local ROW_W, ROW_H, ROW_ICONS = INNER - LABEL_X - 14, 34, 4
local ROW, ROW_EDGE, ROW_OVER = { 0.11, 0.11, 0.12 }, { 0.2, 0.2, 0.21, 1 }, { 0.36, 0.36, 0.38, 1 }
local ROW_OPEN_EDGE, ROW_LIT = { 0.42, 0.35, 0.13, 1 }, { 0.173, 0.153, 0.098 }
local function RowBox(row)
	local edge = row.item.open and ROW_OPEN_EDGE or row.over and row.item.click and ROW_OVER or ROW_EDGE
	if row.edge == edge then return end
	row.edge = edge
	ns.CardBox(row, ROW, edge, 8)
end
local function MakeRow(P, holder, owner)
	if ns.PageBuildStep then ns.PageBuildStep() end -- (a settings page made ahead: may stop here till the next frame)
	local row = CreateFrame("Frame", nil, holder)
	row:SetFrameLevel(holder:GetFrameLevel() + 1)
	row:SetWidth(ROW_W)
	local top = CreateFrame("Button", nil, row)
	top:SetFrameLevel(holder:GetFrameLevel() + 3)
	top:SetSize(ROW_W, ROW_H)
	top:SetPoint("TOPLEFT")
	top.label, top.list, top.searchSkip = "", owner.sub, true
	top.edges = { top = top, bottom = top, left = top, right = top }
	row.top, row.icons = top, {}
	row.name = P.Text(top, "GameFontHighlightSmall", "", "LEFT", 0)
	row.name:SetWordWrap(false)
	row.name:SetJustifyH("LEFT")
	row.more = P.Text(top, "GameFontHighlightSmall", "", "LEFT", 0)
	row.more:ClearAllPoints()
	row.more:SetPoint("LEFT", row.name, "RIGHT", 6, 0)
	row.more:SetTextColor(0.6, 0.6, 0.62)
	row.says = P.Text(top, "GameFontHighlightSmall", "", "RIGHT", -76)
	row.says:SetTextColor(0.53, 0.53, 0.55)
	row.arrow = P.Text(top, "GameFontNormalSmall", ">", "RIGHT", -12)
	row.switch = P.Switch(top, { get = function() return row.item and row.item.on() end, set = function(on) row.item.set(on) end })
	row.switch:ClearAllPoints()
	row.switch:SetPoint("RIGHT", -30, 0)
	row.switch.searchSkip, row.switch.noSettingId = true, true
	top:SetScript("OnClick", function()
		if not P.On() or not row.item.click then return end
		row.item.click()
		P.Touched()
		P.kit.Refresh()
	end)
	top:SetScript("OnEnter", function() row.over = true RowBox(row) end)
	top:SetScript("OnLeave", function() row.over = nil RowBox(row) end)
	return row
end
local function PaintRow(row)
	local item, x = row.item, 7
	for i = 1, math.max(#row.icons, math.min(#item.icons, ROW_ICONS)) do
		local icon, picture = row.icons[i], i <= ROW_ICONS and item.icons[i] or nil
		if picture and not icon then
			icon = row.top:CreateTexture(nil, "ARTWORK")
			icon:SetSize(20, 20)
			icon:SetPoint("LEFT", 7 + (i - 1) * 23, 0)
			icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			row.icons[i] = icon
		end
		if picture then
			icon:SetTexture(picture)
			icon:SetDesaturated(item.faint)
			icon:SetAlpha(item.faint and 0.5 or 1)
			x = x + 23
		end
		if icon then icon:SetShown(picture ~= nil) end
	end
	row.name:ClearAllPoints()
	row.name:SetPoint("LEFT", x + 5, 0)
	row.says:SetText(item.says)
	row.more:SetText(item.more or "")
	row.name:SetText(item.text)
	-- (A long name is cut, not drawn over what's set.)
	row.name:SetWidth(0)
	local room = ROW_W - x - 5 - 76 - 12 - row.says:GetStringWidth() - (item.more and row.more:GetStringWidth() + 6 or 0)
	row.name:SetWidth(math.max(40, math.min(math.ceil(row.name:GetStringWidth()) + 1, room)))
	local pale = item.faint and 0.52 or 1
	row.name:SetTextColor(pale, pale, pale)
	row.arrow:SetText(item.open and "v" or ">")
	row.arrow:SetShown(item.click ~= nil)
	row.switch:Refresh()
	RowBox(row)
end
function Fields.rows(body, field, wanted)
	local P = body.P
	local head = Fields.heading(body, { label = field.label, tip = field.tip, key = field.key, add = field.typed.open }, wanted)
	Typed(body, field, head, wanted)
	local holder = CreateFrame("Frame", nil, body.frame)
	holder:SetSize(INNER, 1)
	local held = CreateFrame("Frame", nil, holder)
	held:SetSize(INNER, 1)
	held:SetFrameLevel(holder:GetFrameLevel() + 3)
	local lit = CreateFrame("Frame", nil, holder)
	lit:SetSize(ROW_W - 2, ROW_H - 1)
	lit:SetFrameLevel(holder:GetFrameLevel() + 2)
	ns.CardBox(lit, ROW_LIT, ROW_LIT, 8)
	local inner, made = setmetatable({ P = P, frame = held, parts = {}, owner = body.owner, inner = INNER - 22 }, Body), false
	local function Make()
		if made then return end
		made = true
		for _, each in ipairs(field.fields) do Fields[each.kind](inner, each, each.need or function() return true end) end
	end
	P.makers[#P.makers + 1] = Make
	head.rows, head.held = {}, inner
	local laid, openKey = false, nil
	body:Add(holder, wanted, function()
		local list, y, open, opened = field.rows(), 2, false, nil
		for i, item in ipairs(list) do
			local row = head.rows[i]
			if not row then
				row = MakeRow(P, holder, body.owner)
				head.rows[i] = row
			end
			row.item = item
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", LABEL_X, -y)
			local height = ROW_H
			if item.open then
				open = true
				Make()
				held:ClearAllPoints()
				held:SetPoint("TOPLEFT", 12, -(y + ROW_H))
				lit:ClearAllPoints()
				lit:SetPoint("TOPLEFT", LABEL_X + 1, -(y + 1))
				height = ROW_H + inner:Fit() + 2
				opened = row
			end
			row:SetHeight(height)
			row:Show()
			PaintRow(row)
			y = y + height + 5
		end
		for i = #list + 1, #head.rows do head.rows[i]:Hide() end
		held:SetShown(open)
		lit:SetShown(open)
		-- (Another one opened, by a click or as it's added: the page down to what it holds, its name still in view.)
		local key = opened and opened.item.key
		if laid and key and key ~= openKey then P.Reveal({ frame = opened }, opened.top) end
		laid, openKey = true, key
		return y + 2
	end)
	return head
end
-- Chips that lead somewhere, or change as you add to them. field.items: a function giving them.
function Fields.pills(body, field, wanted) body:Chips(field.label, field.items, { tip = field.tip, wanted = wanted }) end
-- Where something else on the line works: a row of its own (Minimap's Tracking). field.row.
function Fields.works(body, field, wanted)
	body:Answer(field.row, { label = L["Works in"], name = field.name or field.row.label, works = true, wanted = wanted })
end
function Fields.custom(body, field, wanted)
	local line = body:Line(field.label or "", field.tip)
	local fit, refresh = field.make(body, line, body.P)
	body:Add(line, wanted, fit, refresh)
	return line
end
Fields.CTRL_X, Fields.LABEL_X, Fields.INNER = CTRL_X, LABEL_X, INNER
ns.ShowFields = Fields

-- A page --------------------------------------------------------------------------------------------
function ns.ShowPage(kit, canvas, content, page)
	local P
	local spec = {
		on = function() return S.PageOn(page) end,
		opened = function(row)
			P.pick, P.deep, P.asked = nil, nil, {}
			for _, card in ipairs(P.cards) do
				if card ~= row.list and card.open then card.open = nil end
			end
			if row.event and not row.event.quiet then P.SetMoment("event") elseif P.moment == "event" then P.SetMoment(P.lastMoment) end
			if P.Opened then P.Opened(row) end
			-- (A line that leads to a view of the page's own: Tooltips' Parts.)
			if row.event and row.event.go then
				row.list.open = nil
				row.event.go()
			end
		end,
		paint = function() P.Paint() end,
	}
	P = ns.CardPage(kit, canvas, content, spec)
	P.kit, P.canvas, P.content, P.page = kit, canvas, content, page
	P.asked, P.makers, P.lineOf, P.rowOf = {}, {}, {}, {}
	P.moment, P.lastMoment = page.start or "combat", page.start or "combat"
	P.facts = {}
	page.P = P

	-- (Every line's settings by name now, not as it's first opened: Reset page and the profiles ask.)
	-- (A shared list's row: the list too, or Reset page never comes to it.)
	local function RecordIn(list, row)
		kit.RecordKey(content, list)
		kit.RecordRow(content, list, row)
	end
	local function Record(path, key)
		local list, row = path:match("^(%w+)|(.+)$")
		if list then RecordIn(list, row) else kit.RecordKey(content, path) end
		return key
	end
	-- (The old switches over it: read as before, so Reset page puts them back too.)
	local function RecordSwitch(switch)
		for _, key in ipairs(type(switch) == "table" and switch or { switch }) do
			if ns.DEFAULTS[key] ~= nil then kit.RecordKey(content, key) end
		end
	end
	local function RecordRow(row)
		for _, list in ipairs(row.ticks and {} or S.LISTS) do RecordIn(list[1], row.key) end
		if not row.ticks then RecordIn("calmShow", row.key) end -- (read no more, still in saved profiles)
		for _, setting in pairs(row.ticks or {}) do kit.RecordKey(content, setting) end
		for _, list in ipairs(row.ticks and { "frameRules", "rowWas" } or { "frameRules", "rowFollow", "rowHiddenAlpha", "rowWas" }) do RecordIn(list, row.key) end
		RecordIn("rowWas", row.key .. "/rule")
		local setting = ns.CINE_SHOW_SETTING[row.key]
		if setting then kit.RecordKey(content, setting)
		elseif row.setting then kit.RecordKey(content, row.setting)
		elseif not row.always then RecordIn("cineShow", row.key) end
		for _, limit in ipairs(row.limits or {}) do
			for _, path in ipairs(S.LimitPaths(limit)) do Record(path) end
			if limit.base then -- (what they go by till each has its own)
				Record("drainWhenNotEmpty")
				if limit.base == "prPowerPlayer" then Record("prPowerLines") end
			end
			RecordIn("rowWas", "limit:" .. limit.key)
			RecordIn("rowWas", "limit:" .. limit.key .. "/out")
		end
		for _, also in ipairs(row.also or {}) do
			for _, path in ipairs(also.paths or {}) do Record(path) end
			RecordSwitch(also.switch)
		end
	end
	local function RecordFields(fields)
		for _, field in ipairs(fields or {}) do
			if type(field.key) == "string" then kit.RecordKey(content, field.key) end
			if field.row then RecordRow(field.row) end
			if field.like and field.like.key then kit.RecordKey(content, field.like.key) end
			for _, path in ipairs(field.records or {}) do Record(path) end
			if field.fields then P.RecordFields(field.fields) end
			for _, item in ipairs(type(field.items) == "table" and field.items or {}) do
				if item.own then RecordRow(item.own) end
				if item.key then kit.RecordKey(content, item.key) end
			end
		end
	end

	local function RowBody(owner, row)
		return function(body)
			local function Answer() return P.Kind[row.key]() end
			local function Free() return not (row.heldBy and row.heldBy()) end
			local function Wanted(field)
				return function()
					if field.need and not field.need() then return false end
					if field.first then return true end
					if not Free() then return false end
					local kind = Answer()
					if field.whenOnly then return kind == "when" or kind == "rule" end
					return kind ~= "never" or field.keep == true
				end
			end
			for _, field in ipairs(row.fields or {}) do
				if field.first then Fields[field.kind](body, field, Wanted(field)) end
			end
			body:Answer(row, { label = row.showLabel or L["Show"], name = row.label, wanted = Free })
			for _, limit in ipairs(row.limits or {}) do
				body:Limit(row, limit, function()
					local kind = Answer()
					return Free() and (kind == "when" or kind == "rule") and (not limit.need or limit.need())
				end)
			end
			for _, field in ipairs(row.fields or {}) do
				if not field.first then Fields[field.kind](body, field, Wanted(field)) end
			end
			owner.body = body
		end
	end
	local function EventBody(owner, event)
		return function(body)
			for _, field in ipairs(event.fields or {}) do
				Fields[field.kind](body, field, field.need or function() return true end)
			end
			if event.works then body:Answer(event.works, { label = L["Works in"], name = event.label, works = true }) end
			owner.body = body
		end
	end
	-- (What it opens, made at its first opening.)
	local function Open(owner, make)
		local frame = CreateFrame("Frame", nil, owner.sub.host)
		frame:SetSize(INNER, 1)
		owner.sub:Part(frame)
		local body
		local function Make()
			if body then return end
			body = setmetatable({ P = P, frame = frame, parts = {}, owner = owner }, Body)
			make(body)
		end
		P.makers[#P.makers + 1] = Make
		frame.fit = function()
			Make()
			local event = owner.event
			local faint = event and not event.plain and not S.EventOn(event) or owner.faint and owner.faint()
			frame:SetAlpha(faint and 0.45 or 1)
			return body:Fit()
		end
		return frame
	end

	local function RowLine(card, row)
		row.page = page
		P.rowOf[row.key] = row
		S.Known(row)
		S.GateRow(row)
		RecordRow(row)
		RecordFields(row.fields)
		local line = card:Line(row.label, { opens = true, dot = true, wide = true, when = row.when,
			value = function() return (S.Says(row)) end })
		line.row = row
		line.RowId = function() return row.key end
		line.searchLabel, line.searchTip = row.label, row.tip
		P.lineOf[row.key] = line
		P.controls["row:" .. row.key] = line
		if row.note then
			line.note = P.Text(line, "GameFontNormalSmall", "", "LEFT", 0)
			line.note:ClearAllPoints()
			line.note:SetPoint("LEFT", line.text, "RIGHT", 6, 0)
			line.value:SetPoint("LEFT", line.note, "RIGHT", 12, 0)
		end
		if row.settingId then
			-- (A setting that is the line's own Always, or its part's: found by its name too.)
			line.settingKey = row.settingId
		end
		line:HookScript("OnEnter", function() P.hot = row.key P.Lit() end)
		line:HookScript("OnLeave", function() if P.hot == row.key then P.hot = nil P.Lit() end end)
		local item = row.item
		if item and ns.PeekRegister then ns.PeekRegister(line, item, 0) end
		Open(line, RowBody(line, row))
		return line
	end
	local function EventLine(card, event)
		event.page = page
		S.GateEvent(event)
		for _, path in ipairs(event.reads and {} or event.shows or {}) do Record(path) end
		for _, path in ipairs(event.stash or {}) do Record(path) end
		if event.flag then Record(event.flag) end
		RecordSwitch(event.switch)
		RecordIn("rowWas", "event:" .. event.id)
		RecordFields(event.fields)
		if event.works then RecordRow(event.works) end
		local line = card:Line(event.label, { opens = true, dot = true, wide = true, opensOff = true, when = event.when,
			switch = not event.plain and { get = function() return S.EventOn(event) end, set = function(on) S.SetEvent(event, on) end, tip = event.tip } or nil,
			value = function() if event.plain then return event.says() end return S.EventOn(event) and (event.says and event.says() or L["On"]) or L["Off"] end })
		line.event = event
		line.dot:Hide()
		line.settingKey = event.settingId
		P.lineOf[event.id] = line
		line:HookScript("OnEnter", function() P.hot = event.id P.Lit() end)
		line:HookScript("OnLeave", function() if P.hot == event.id then P.hot = nil P.Lit() end end)
		Open(line, EventBody(line, event))
		return line
	end
	P.RowLine, P.EventLine, P.RecordRow, P.RecordFields = RowLine, EventLine, RecordRow, RecordFields
	P.OpenPart, P.RowBody = Open, RowBody

	-- (A switch with no control any more: found by its name at the line it held.)
	for _, key in ipairs(page.sections or {}) do kit.RecordKey(content, key) end
	local function Folded(key, line)
		if type(key) ~= "string" or P.controls[key] then return end
		kit.RecordKey(content, key)
		if not line then return end
		local spot = CreateFrame("Frame", nil, line)
		spot:SetSize(1, 1)
		spot:SetPoint("LEFT")
		spot.settingKey, spot.searchEdges, spot.noSettingId = key, line.edges, true
		P.controls[key] = spot
	end

	-- The list. (page.all: every line another may follow.)
	page.all = {}
	for _, row in ipairs(page.rows) do page.all[#page.all + 1] = row end
	for _, row in ipairs(page.more or {}) do page.all[#page.all + 1] = row end
	if page.picture then ns.ShowPicture(P, page) end
	if page.build then
		page.build(P)
	else
		local first = P.Card()
		for _, row in ipairs(page.rows) do RowLine(first, row) end
		if page.events and #page.events > 0 then
			local second = P.Card({ gap = 10 })
			for _, event in ipairs(page.events) do EventLine(second, event) end
		end
		if #(page.more or {}) > 0 or page.extra or page.game then
			local card = P.More()
			for _, row in ipairs(page.more or {}) do RowLine(card, row) end
			if page.extra then page.extra(P, card) end
			if page.game then page.game(P, card) end
		end
	end
	for key, id in pairs(page.folded or {}) do Folded(key, P.lineOf[id]) end
	-- (Any other a line is under, but the page's own switch, in its header: at the first line of its rows.)
	local header = page.sections and page.sections[1]
	for _, row in ipairs(page.all) do
		for _, key in ipairs({ row.section or false, row.fold or false }) do
			for _, each in ipairs(type(key) == "table" and key or { key }) do
				if each ~= header then Folded(each, P.lineOf[row.key]) end
			end
		end
	end

	-- (one: only the picture's button this word is about moves, UI/ShowPicture.lua's ABOUT.)
	function P.SetMoment(moment, one)
		if moment == "nocombat" and not one then moment = "world" end
		if moment ~= "event" then P.lastMoment = one and "mix" or moment end
		P.moment = moment
		if P.pic then P.pic.Moment(moment, one) end
	end
	function P.Lit() if P.pic then P.pic.Lit() end end
	-- (A page with sections has its own: UI/ShowHeads.lua, made by page.build above.)
	P.OpenLine = P.OpenLine or function(id)
		local line = P.lineOf[id]
		if not line then return end
		if line.list == P.moreCard then P.moreOpen = true end
		P.Open(line, line.list.open ~= line)
		if line.list.open == line then P.RevealLine(line) end
	end
	-- (An opened line's end under the window: the page down just far enough.)
	function P.RevealLine(line)
		P.Reveal({ frame = line.sub.host }, line)
	end
	function P.OpenNow()
		for _, card in ipairs(P.cards) do
			if card.open then return card.open end
		end
	end
	function P.Paint()
		for _, line in pairs(P.lineOf) do
			local row = line.row
			if row and line.dot and line:IsShown() then
				local up = S.Up(row, P.facts)
				local c = up and 1 or 0
				if line.up ~= c then
					line.up = c
					line.dot:SetVertexColor(up and 0.21 or 0.29, up and 0.82 or 0.29, up and 0.3 or 0.31, 1)
				end
				if line.note then
					local words, off = row.note()
					line.note:SetText(words or "")
					line.note:SetTextColor(off and 1 or 0.56, off and 0.35 or 0.56, off and 0.29 or 0.58)
				end
			end
		end
		if page.paint then page.paint(P) end
		if P.pic then P.pic.Paint() end
	end
	function P.MakeAll()
		-- (One made may add more to make: its chips' own. By number, to the end as it grows.)
		local i = 1
		while P.makers[i] do
			P.makers[i]()
			i = i + 1
		end
		P.makers = {}
	end
	ns.showPages = ns.showPages or {}
	ns.showPages[page.name] = P
	if page.open then P.lineOf[page.open].list.open = P.lineOf[page.open] end
	local at = ns.ShowPageKit and ns.ShowPageKit.openAt -- (an old tab's name asked for: ns.ShowOldPage)
	if at and at[1] == page.name then
		ns.ShowPageKit.openAt = nil
		local line = P.lineOf[at[2]]
		if line then line.list.open = line end
	end
	P.Done(page.name)
	P.SetMoment(P.moment)
	if page.done then page.done(P) end
	return P
end

-- A search or a list of every setting: what the lines open, made first (once a page; pages: only those of the search's own
-- list). Options.lua's searchPrepare calls it, after the pages themselves are made.
function ns.MakeShowBodies(pages)
	local all = ns.showPages or {}
	if not pages then
		for _, P in pairs(all) do P.MakeAll() end
		return
	end
	for _, page in ipairs(pages) do
		if all[page.key] then all[page.key].MakeAll() end
	end
end
