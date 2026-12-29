-- The CQL window (2026-12-27, the user: "in line with our other menu pages... think apple"; mock
-- Tools/cql-window-mock.src.html). 480 x 650, as the Why window, and it never grows:
--   the picture: the rule as chips, each word true or false where you stand, and whether the whole
--     rule is true now (its glow goes green). Click a joiner: and / or; a word: not; its x: out.
--     CQL, in its corner, swaps the chips for the rule as typed (colored, suggestions under it);
--   Find a word;
--   the list: a line per category (UI/RuleCatalog.lua) with what's true there now; one opens to its
--     words (Units: a Target / Mouse / Focus switch). Click a word: in the rule, or out of it;
--   "...": Reset to grid, Follow a row, Opacity while hidden, Pop out.
-- The rule's text is the only copy: the chips are read from it, and a click on one writes it again.
-- Opened by ns.OpenRuleEditor(target): { label, Text(), Close(text), SetText(text)?,
-- ResetToGrid()?, grid?, key?, follow?, opacity?, context? } (callers: UI/ShowKit.lua, UI/GridRows.lua's
-- rows, Camera/TriggersPage.lua, UI/CooldownGrid.lua, Visions/CombatSoundRules.lua).
-- Cost: nothing while it's shut. Up, twice a second: the facts read and compared; a line, chip or word
-- is painted again only when what it says changed.
local _, ns = ...
local L = ns.L

local EDIT_W, EDIT_H = 480, 650
local PAD = 16
local INNER = EDIT_W - PAD * 2
local MAX = 500 -- letters in a rule (255 till 2026-12-29: one from before, written out by Migrations.lua, is longer)
local HEAD_H, STAGE_H, FIND_H, GAP, FOOT = 52, 176, 32, 10, 14
local LIST_H = EDIT_H - HEAD_H - STAGE_H - FIND_H - GAP * 2 - FOOT
local RULE_TOP, RULE_H, RULE_W = 9, 129, INNER - 20 -- (the chips' room in the picture)
local CHIP_H, LINE_STEP = 28, 33
local WORD_H, WORD_STEP = 26, 29
local LINE_H = 34

local GOLD, WHITE = { 1, 0.82, 0 }, { 1, 1, 1 }
local SOFT, DIM, FAINT = { 0.78, 0.78, 0.78 }, { 0.565, 0.565, 0.585 }, { 0.42, 0.4, 0.37 }
local TRUE_C, FALSE_C, ERR_C = { 0.21, 0.82, 0.3 }, { 0.33, 0.33, 0.36 }, { 1, 0.42, 0.35 }
local WELL, CHIP, CHIP_EDGE = { 0.045, 0.045, 0.05 }, { 0.06, 0.06, 0.07 }, { 0.27, 0.27, 0.29 }
local OVER_EDGE, PICKED, NONE = { 0.54, 0.54, 0.56 }, { 0.212, 0.212, 0.231 }, { 0, 0, 0, 0 }
local GLOW, GLOW_YES = { 0.45, 0.58, 0.66, 0.32 }, { 0.32, 0.72, 0.42, 0.36 } -- (Craft Vision's, and green)

local function Hex(c) return ("%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255) end
local function Colored(c, text) return "|cff" .. Hex(c) .. text .. "|r" end

-- text: words, or a function giving a list of lines, the first white: { text, color? }.
local function Tip(widget, text)
	widget:HookScript("OnEnter", function(self)
		local shown = type(text) == "function" and text(self) or text
		if not shown or shown == "" then return end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		if type(shown) == "table" then
			for i, line in ipairs(shown) do
				local c = line[2] or i == 1 and WHITE or DIM
				if i == 1 then GameTooltip:SetText(line[1], c[1], c[2], c[3], 1, true)
				else GameTooltip:AddLine(line[1], c[1], c[2], c[3], true) end
			end
		else
			GameTooltip:SetText(shown, 1, 1, 1, 1, true)
		end
		GameTooltip:Show()
	end)
	widget:HookScript("OnLeave", GameTooltip_Hide)
end
local function PaintDot(dot, yes)
	if dot.yes == yes then return end
	dot.yes = yes
	local c = yes and TRUE_C or FALSE_C
	dot:SetVertexColor(c[1], c[2], c[3])
end
-- A frame's round box, drawn again only when its look changed.
local function Box(frame, look, fill, edge, corner)
	if frame.boxLook == look then return end
	frame.boxLook = look
	ns.CardBox(frame, fill, edge, corner)
end

local editor, target
-- Escape with a menu up (the "..." one, a word's values) is that menu's, as everywhere in the game. True: it was, and it's
-- closed. (The gamepad UI's own menu takes the key itself: Skin.lua.)
local function MenuTookEscape()
	local manager = Menu and Menu.GetManager and Menu.GetManager()
	if not (manager and manager.IsAnyMenuOpen and manager.CloseMenus) or manager:IsAnyMenuOpen() ~= true then return false end
	manager:CloseMenus()
	return true
end

-- The rule's pieces, for the readout and the In this rule list: words, value words
-- (axis:value), AND / OR / NOT and brackets, as Frames.lua's ns.CompileRule reads them.
local OPS = { ["and"] = "and", ["&"] = "and", ["&&"] = "and", ["or"] = "or", ["|"] = "or", ["||"] = "or",
	["not"] = "not", ["!"] = "not" }
local function Pieces(text)
	local out, i = {}, 1
	while i <= #text do
		local c = text:sub(i, i)
		if c:find("%s") then
			i = i + 1
		elseif c == "(" or c == ")" then
			i = i + 1
			-- (Brackets held, (a or b)[secs:n]: the [secs:n] goes with the ")", whole or still being typed.)
			local hold = c == ")" and text:match("^%[%s*[%a_]*%s*:?%s*[%d%.]*%s*%]?", i)
			if hold then i = i + #hold end
			out[#out + 1] = { paren = c, hold = hold or nil, raw = hold and c .. hold or nil }
		elseif c == "&" or c == "|" or c == "!" then
			local run = text:match("^[&|]+", i) or c
			out[#out + 1] = { op = OPS[run] or "and" }
			i = i + #run
		else
			local word = text:match("^[%w_]+", i)
			if not word then
				out[#out + 1] = { bad = c }
				i = i + 1
			else
				i = i + #word
				local lower = word:lower()
				if text:sub(i, i) == ":" then
					local quoted = text:match('^"([^"]*)"', i + 1)
					local value = quoted and ('"' .. quoted .. '"') or (text:match("^[%w_,%.%-']*", i + 1) or "")
					out[#out + 1] = { axis = lower, value = value, raw = word .. ":" .. value }
					i = i + 1 + #value
				elseif OPS[lower] then
					out[#out + 1] = { op = OPS[lower] }
				elseif text:sub(i, i) == "[" then
					-- ([secs:n], whole or still being typed.)
					local hold = text:match("^%[%s*[%a_]*%s*:?%s*[%d%.]*%s*%]?", i)
					i = i + #hold
					out[#out + 1] = { word = lower, raw = word .. hold, hold = hold:match("%d*%.?%d+") or "" }
				else
					out[#out + 1] = { word = lower, raw = word }
				end
			end
		end
	end
	return out
end

-- The word's entry in the catalog (its label, unit, category), by the word or an alias.
local byWord, byField
local function Catalogued()
	if byWord then return byWord, byField end
	byWord, byField = {}, {}
	for _, it in ipairs(ns.RuleCatalogWords("row")) do byWord[it.entry.w] = it end
	for _, ctx in ipairs({ "tooltip", "edge" }) do
		for _, it in ipairs(ns.RuleCatalogWords(ctx)) do byWord[it.entry.w] = byWord[it.entry.w] or it end
	end
	for word, it in pairs(byWord) do
		local field = ns.RULE_WORDS[word]
		if field and not byField[field] then byField[field] = it end
	end
	return byWord, byField
end
local function Lookup(word)
	local words, fields = Catalogued()
	return words[word] or fields[ns.RULE_WORDS[word] or ""]
end
-- A piece's name for people: "Target: Elite", "zone: Elwynn Forest", "In combat".
local function PieceLabel(p)
	-- (A camera by its name, however it's spelled: cam_idle and camera:idle are "Camera: AFK".)
	local cam = p.axis == "camera" and p.value:lower() or p.word and (p.hold or "") == "" and p.word:match("^cam_(.+)$")
	local camera = cam and Catalogued()["camera:" .. cam]
	if camera then return L["Camera"] .. ": " .. camera.entry.l end
	if p.axis then
		local axis = ns.RULE_AXES and ns.RULE_AXES[p.axis]
		-- (A quoted value is one; else commas list several.)
		local values = {}
		local quoted = p.value:match('^"(.*)"$')
		if quoted then
			values[1] = quoted
		else
			for value in p.value:gmatch("[^,]+") do values[#values + 1] = value end
		end
		local names = {}
		for _, value in ipairs(values) do
			names[#names + 1] = ns.AxisValueName and ns.AxisValueName(p.axis, value:lower()) or value
		end
		return (axis and L[axis.label] or p.axis) .. ": " .. table.concat(names, ", ")
	end
	local it = Lookup(p.word)
	if not it then return p.raw or p.word end
	local name = ns.RuleWordName(it)
	return (p.hold or "") ~= "" and (L["%s (%s s)"]):format(name, p.hold) or name
end

-- A word's full name: its unit first ("Mouse: Elite"), unless the name says it already
-- (the target's "Enemy targeted", as the grids name it).
function ns.RuleWordName(it)
	if it.unit and not it.entry.named then return it.unit.label .. ": " .. it.entry.l end
	return it.entry.l
end

-- A rule's pieces as text again, one space between, none inside brackets.
local function Join(pieces)
	local out = {}
	for i, p in ipairs(pieces) do
		local before = pieces[i - 1]
		if before and before.paren ~= "(" and p.paren ~= ")" then out[#out + 1] = " " end
		out[#out + 1] = p.op or p.raw or p.paren or p.bad
	end
	return table.concat(out)
end
-- A piece's values, one by one (axis:a,b; a quoted one is one).
local function Values(p)
	if p.value:find('^"') then return { p.value:lower() } end
	local out = {}
	for value in p.value:gmatch("[^,]+") do out[#out + 1] = value:lower() end
	return out
end
-- The words a piece is, as the catalog spells them: an alias by its word, cam_flight as
-- camera:flight, each value of an axis on its own.
local function Spelled(p)
	if p.axis then
		local out = {}
		for i, value in ipairs(Values(p)) do out[i] = p.axis .. ":" .. value end
		return out
	end
	if not p.word or (p.hold or "") ~= "" then return {} end
	local cam = p.word:match("^cam_(.+)$")
	if cam then return { "camera:" .. cam } end
	local it = ns.RULE_WORDS[p.word] and Lookup(p.word)
	return { it and it.entry.w or p.word }
end
local function IsJoiner(p) return p ~= nil and (p.op == "and" or p.op == "or") end
-- The rule without piece i: its NOTs, brackets left empty and one joiner go with it.
local function Without(pieces, i)
	local a, b = i, i
	local function Nots() while pieces[a - 1] and pieces[a - 1].op == "not" do a = a - 1 end end
	Nots()
	while pieces[a - 1] and pieces[a - 1].paren == "(" and pieces[b + 1] and pieces[b + 1].paren == ")" do
		a, b = a - 1, b + 1
		Nots()
	end
	if IsJoiner(pieces[a - 1]) then a = a - 1 elseif IsJoiner(pieces[b + 1]) then b = b + 1 end
	local out = {}
	for n, p in ipairs(pieces) do if n < a or n > b then out[#out + 1] = p end end
	-- (Brackets round one word say nothing, but with a [secs:n].)
	-- (One pair out can leave fewer than two pieces after the next: a rule with a "(" too many.)
	for n = #out - 2, 1, -1 do
		if out[n + 2] and out[n].paren == "(" and (out[n + 1].word or out[n + 1].axis) and out[n + 2].paren == ")"
			and not out[n + 2].hold then
			table.remove(out, n + 2)
			table.remove(out, n)
		end
	end
	return out
end
ns.RuleText = { Pieces = Pieces, Join = Join, Without = Without, Spelled = Spelled } -- (the offline checks)

local BuildEditor
-- What was open saves (or puts back) its rule as it closes, so whoever opens it calls this before reading the rule it
-- starts from: read first, that was the old one's half-typed text (B232).
function ns.CloseRuleEditor()
	if editor and editor:IsShown() then editor:Hide() end
end
function ns.OpenRuleEditor(newTarget)
	if not editor then BuildEditor() end
	ns.CloseRuleEditor()
	editor.Open(newTarget)
end

function BuildEditor()
	local D, C = ns.whyDraw, ns.CardColors()
	local Text = D.Text
	local function Dot(parent)
		local dot = parent:CreateTexture(nil, "ARTWORK")
		dot:SetTexture(ns.HELP_DISC)
		dot:SetSize(7, 7)
		PaintDot(dot, false)
		return dot
	end
	editor = D.Shell("CinematicRuleEditor", "", EDIT_W, EDIT_H)
	editor:SetFrameStrata("DIALOG")
	-- (Its Pop out button is a line of the "..." menu here.)
	local dock = ns.DockBeside(editor, "ruleEditor")
	dock:Hide()
	local state = { context = "row", hist = {}, fut = {}, autoAnd = nil, find = "", sugg = {}, suggOn = 1, typing = false }
	editor.state = state
	local Refresh, ShowPane, Suggest, HideSuggest, OpenPick, ShowMode

	editor.title:SetPoint("TOPRIGHT", -84, -17)
	local dots = CreateFrame("Button", nil, editor)
	dots:SetSize(28, 28)
	dots:SetPoint("RIGHT", editor.close, "LEFT", -2, 0)
	dots.text = Text(dots, "GameFontHighlightLarge", "CENTER")
	dots.text:SetPoint("CENTER", 0, 4)
	dots.text:SetText("...")
	dots.text:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
	dots:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
	dots:SetScript("OnLeave", function(self) self.text:SetTextColor(SOFT[1], SOFT[2], SOFT[3]) end)

	-- The picture -------------------------------------------------------------------------
	local stage = CreateFrame("Frame", nil, editor)
	stage:SetPoint("TOPLEFT", PAD, -HEAD_H)
	stage:SetSize(INNER, STAGE_H)
	ns.CardBox(stage, { 0.085, 0.1, 0.115 }, { 1, 1, 1, 0.07 }, 14)
	local glow = stage:CreateTexture(nil, "BACKGROUND", nil, 2)
	glow:SetTexture(ns.TEXTURES .. "SoftGlow")
	glow:SetPoint("TOPLEFT", 70, -6)
	glow:SetPoint("BOTTOMRIGHT", -70, 6)
	-- A thin thumb at the right of a scrolling frame, there only when there's more.
	local function Scroller(parent, step)
		local scroll = CreateFrame("ScrollFrame", nil, parent)
		local child = CreateFrame("Frame", nil, scroll)
		child:SetSize(1, 1)
		scroll:SetScrollChild(child)
		local thumb = CreateFrame("Frame", nil, parent)
		thumb:SetFrameLevel(scroll:GetFrameLevel() + 20)
		local bar = thumb:CreateTexture(nil, "OVERLAY")
		bar:SetAllPoints()
		bar:SetColorTexture(0.45, 0.45, 0.48, 0.9)
		thumb:SetWidth(3)
		thumb:Hide()
		local room, tall = 1, 1
		function scroll.Place()
			local range = math.max(0, tall - room)
			if scroll:GetVerticalScroll() > range then scroll:SetVerticalScroll(range) end
			scroll:EnableMouseWheel(range > 0)
			thumb:SetShown(range > 0)
			if range <= 0 then return end
			local size = math.max(20, room * room / tall)
			thumb:SetHeight(size)
			thumb:ClearAllPoints()
			thumb:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 3, -(room - size) * scroll:GetVerticalScroll() / range)
		end
		-- (Sizes given, not read back: a frame's own can be a frame late.)
		function scroll.Fit(height, view)
			room, tall = view, height
			child:SetHeight(math.max(1, height))
			scroll.Place()
		end
		scroll:SetScript("OnMouseWheel", function(self, delta)
			self:SetVerticalScroll(math.max(0, math.min(math.max(0, tall - room), self:GetVerticalScroll() - delta * step)))
			scroll.Place()
		end)
		return scroll, child
	end
	local ruleScroll, ruleBox = Scroller(stage, LINE_STEP)
	ruleScroll:SetPoint("TOPLEFT", 10, -RULE_TOP)
	ruleScroll:SetSize(RULE_W, RULE_H)
	ruleBox:SetWidth(RULE_W)
	local blank = Text(stage, "GameFontDisable", "CENTER")
	blank:SetPoint("CENTER", ruleScroll, "CENTER")
	blank:SetText(L["Pick a word"])

	-- The rule as typed.
	local well = CreateFrame("Frame", nil, stage)
	well:SetPoint("TOPLEFT", 12, -10)
	well:SetSize(INNER - 24, 128)
	ns.CardBox(well, WELL, C.EDGE)
	local box = CreateFrame("EditBox", nil, well)
	box:SetMultiLine(true)
	box:SetAutoFocus(false)
	box:SetFontObject(ChatFontNormal)
	box:SetPoint("TOPLEFT", 11, -9)
	box:SetPoint("BOTTOMRIGHT", -11, 9)
	box:EnableMouse(true)
	box:SetMaxLetters(MAX)
	if box.SetAltArrowKeyMode then box:SetAltArrowKeyMode(false) end
	-- (The words in their colors: a colored copy over the box's own grey text, as before:
	-- Forever's cursor takes the text's color, so the box's own text stays seen.)
	local over = CreateFrame("Frame", nil, well)
	over:SetAllPoints(well)
	over:SetFrameLevel(box:GetFrameLevel() + 2)
	local colored = over:CreateFontString(nil, "OVERLAY")
	colored:SetFontObject(ChatFontNormal)
	colored:SetPoint("TOPLEFT", box, "TOPLEFT")
	colored:SetWidth(INNER - 24 - 22)
	colored:SetJustifyH("LEFT")
	colored:SetJustifyV("TOP")
	colored:SetWordWrap(true)
	box:SetTextColor(0.8, 0.8, 0.8, 1)
	box:SetShadowColor(0, 0, 0, 0)
	local count = Text(over, "GameFontDisableSmall", "RIGHT")
	count:SetPoint("BOTTOMRIGHT", -8, 5)
	well:EnableMouse(true)
	well:SetScript("OnMouseDown", function() box:SetFocus() end)
	box:SetScript("OnEditFocusGained", function() ns.CardBox(well, WELL, OVER_EDGE) end)
	box:SetScript("OnEditFocusLost", function() ns.CardBox(well, WELL, C.EDGE) end)

	-- Its corners: CQL and Undo, and whether the rule is true now.
	local function Corner(words, click)
		local b = D.Link(stage, words, click)
		b.text:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
		b:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 0.82, 0) end)
		b:SetScript("OnLeave", function(self)
			local c = self.on and WHITE or SOFT
			self.text:SetTextColor(c[1], c[2], c[3])
		end)
		return b
	end
	local cql = Corner("CQL", function()
		state.typing = not state.typing
		ShowMode()
		if state.typing then
			box:SetFocus()
			box:SetCursorPosition(#box:GetText())
		end
	end)
	cql:SetPoint("BOTTOMLEFT", 15, 9)
	cql.line = cql:CreateTexture(nil, "ARTWORK")
	cql.line:SetColorTexture(1, 1, 1, 0.9)
	cql.line:SetHeight(1)
	cql.line:SetPoint("BOTTOMLEFT", 0, 2)
	cql.line:SetPoint("BOTTOMRIGHT", -4, 2)
	Tip(cql, L["CQL is the words a rule is written in, joined with AND, OR and NOT."])
	local verdict = Text(stage, "GameFontHighlightSmall", "RIGHT")
	verdict:SetPoint("BOTTOMRIGHT", -15, 13)
	local verdictDot = Dot(stage)
	verdictDot:SetPoint("RIGHT", verdict, "LEFT", -7, 0)
	local verdictHit = CreateFrame("Frame", nil, stage) -- (an error too long for the corner: whole here)
	verdictHit:SetPoint("BOTTOMRIGHT", -15, 6)
	verdictHit:SetHeight(24)
	verdictHit:EnableMouse(true)
	Tip(verdictHit, function() return state.err end)

	-- Suggestions, under the rule while a word's being typed.
	local sugg = CreateFrame("Frame", nil, editor)
	sugg:SetFrameStrata("FULLSCREEN_DIALOG")
	sugg:SetPoint("TOPLEFT", well, "BOTTOMLEFT", 0, -2)
	sugg:SetWidth(INNER - 24)
	sugg:EnableMouse(true)
	ns.CardBox(sugg, { 0.06, 0.06, 0.07, 0.99 }, { 0.34, 0.34, 0.36 }, 10)
	sugg:Hide()
	sugg.rows = {}

	-- Find a word -----------------------------------------------------------------------------
	local findWrap = CreateFrame("Frame", nil, editor)
	findWrap:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -GAP)
	findWrap:SetSize(INNER, FIND_H)
	ns.CardBox(findWrap, WELL, C.EDGE)
	local find = CreateFrame("EditBox", nil, findWrap)
	find:SetPoint("TOPLEFT", 11, 0)
	find:SetPoint("BOTTOMRIGHT", -11, 0)
	find:SetAutoFocus(false)
	find:SetFontObject("GameFontHighlight")
	find:SetMaxLetters(30)
	local findHint = Text(findWrap, "GameFontDisable")
	findHint:SetPoint("LEFT", 11, 0)
	findHint:SetText(L["Find a word"])
	Tip(findWrap, L["Searches every word by its name, what you'd type and what it means. Enter adds the first."])
	find:SetScript("OnEditFocusGained", function() ns.CardBox(findWrap, WELL, OVER_EDGE) end)
	find:SetScript("OnEditFocusLost", function() ns.CardBox(findWrap, WELL, C.EDGE) end)

	-- The list, or one category's words ----------------------------------------------------------
	local back = CreateFrame("Button", nil, editor)
	back:SetPoint("TOPLEFT", findWrap, "BOTTOMLEFT", 0, -GAP)
	back:SetHeight(32)
	back.arrow = Text(back, "GameFontNormal")
	back.arrow:SetPoint("LEFT", 3, 0)
	back.arrow:SetText("<")
	back.text = Text(back, "GameFontHighlightLarge")
	back.text:SetPoint("LEFT", back.arrow, "RIGHT", 10, 0)
	back:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 0.82, 0) end)
	back:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 1, 1) end)
	local unitSwitch = CreateFrame("Frame", nil, editor)
	unitSwitch:SetPoint("TOPRIGHT", findWrap, "BOTTOMRIGHT", 0, -GAP - 2)
	unitSwitch:SetHeight(28)
	ns.CardBox(unitSwitch, CHIP, NONE, 9)
	local unitPicked = CreateFrame("Frame", nil, unitSwitch)
	ns.CardBox(unitPicked, { 0.23, 0.23, 0.25 }, NONE, 7)
	local unitButtons = {}
	local scroll, pane = Scroller(editor, LINE_H)
	pane:SetWidth(INNER)
	local card = CreateFrame("Frame", nil, pane)
	card:SetPoint("TOPLEFT")
	card:SetWidth(INNER)
	ns.CardBox(card, C.RAISED, C.EDGE, 10)
	local empty = Text(pane, "GameFontDisable", "CENTER")
	empty:SetPoint("TOP", 0, -24)
	empty:SetText(L["No word matches. Try what it does: stun, buff, yards..."])
	local hairs, hairsUsed = {}, 0
	local function Hair(y)
		hairsUsed = hairsUsed + 1
		local hair = hairs[hairsUsed]
		if not hair then
			hair = card:CreateTexture(nil, "ARTWORK")
			hair:SetColorTexture(1, 1, 1, 0.07)
			hair:SetHeight(1)
			hairs[hairsUsed] = hair
		end
		hair:ClearAllPoints()
		hair:SetPoint("TOPLEFT", 12, -y)
		hair:SetPoint("TOPRIGHT", -12, -y)
		hair:Show()
	end
	-- A line of the list: a category (its words true now at the right, >), or a word found.
	local function Line(pool, i)
		local b = pool[i]
		if b then return b end
		b = CreateFrame("Button", nil, card)
		b.wash = b:CreateTexture(nil, "HIGHLIGHT")
		b.wash:SetAllPoints()
		b.wash:SetColorTexture(1, 1, 1, 0.04)
		b.dot = Dot(b)
		b.dot:SetPoint("LEFT", 13, 0)
		b.text = Text(b, "GameFontHighlight")
		b.arrow = Text(b, "GameFontNormalSmall", "RIGHT")
		b.arrow:SetPoint("RIGHT", -13, 0)
		b.arrow:SetText(">")
		b.right = Text(b, "GameFontHighlightSmall", "RIGHT")
		b.right:SetTextColor(DIM[1], DIM[2], DIM[3])
		b.right:SetPoint("LEFT", b.text, "RIGHT", 14, 0)
		pool[i] = b
		return b
	end
	local function PlaceLine(b, y, height, found)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 1, -y)
		b:SetSize(INNER - 2, height)
		b.dot:SetShown(found)
		b.arrow:SetShown(not found)
		b.text:ClearAllPoints()
		b.text:SetPoint("LEFT", found and 30 or 13, 0)
		b.right:SetPoint("RIGHT", found and -13 or -30, 0)
		b:Show()
	end
	local catButtons, hitRows = {}, {}

	-- Facts where you stand, as this rule's row reads them.
	local function Facts()
		return ns.db and ns.RuleFactsFor and ns.RuleFactsFor(target and target.key) or nil
	end
	local function IsTrue(facts, word)
		if not facts then return false end
		local field = ns.RULE_WORDS[word]
		if field then return facts[field] and true or false end
		local axis, value = word:match("^(%w+):(.+)$") -- (a camera's button: camera:flight)
		local set = axis and facts.axes and facts.axes[axis]
		if set and set[value] then return true end
		-- (The axis is read only while a rule names it; its cam_ word says the same.)
		return axis == "camera" and facts["cam_" .. value] and true or false
	end
	-- A piece's: known at all, and true now.
	local function Reads(p, facts)
		local known = p.axis and ns.RULE_AXES and ns.RULE_AXES[p.axis] and p.value ~= ""
			or (p.word and ns.RULE_WORDS[p.word] and (not p.hold or ns.CompileRule(p.raw) ~= nil))
		if not known then return false, false end
		if not facts then return true, false end
		if p.axis or p.hold then
			local single = ns.CompileRule(p.raw)
			return true, single and single(facts) and true or false
		end
		return true, facts[ns.RULE_WORDS[p.word]] and true or false
	end

	-- Editing the text -----------------------------------------------------------------------------
	local programmatic = false
	local function Recolor()
		colored:SetText(ns.ColoredRule(box:GetText()))
		local n = #box:GetText()
		count:SetText(n > MAX - 55 and (n .. "/" .. MAX) or "")
	end
	local function Changed()
		if target and target.SetText then target.SetText(box:GetText()) end
		Refresh()
	end
	-- (Out of sight, the box has no cursor to speak of: the end.)
	local function Cursor() return state.typing and box:GetCursorPosition() or #box:GetText() end
	-- (was: what it held before, when the box has changed already.)
	local function Push(was)
		state.hist[#state.hist + 1] = was or { box:GetText(), Cursor() }
		if #state.hist > 50 then table.remove(state.hist, 1) end
		state.fut = {}
	end
	local function SetText(text, cursor)
		HideSuggest() -- (a word clicked or an Undo: what was being typed is gone)
		programmatic = true
		box:SetText(text)
		programmatic = false
		box:SetCursorPosition(cursor or #text)
		if state.typing then box:SetFocus() end
		state.last = { box:GetText(), Cursor() }
		Recolor()
		Changed()
	end
	editor.SetRuleText = SetText -- (for the tests)
	-- (A longer rule than the box holds would lose its end, mid-word: not done at all.)
	local function Write(text)
		if #text > MAX or text == box:GetText() then return end
		Push()
		state.typingAt, state.autoAnd = nil, nil
		SetText(text)
	end
	box:SetScript("OnTextChanged", function(self, userInput)
		-- (No new lines in a rule: Enter is Done.)
		local text = self:GetText()
		if text:find("[\r\n]") then
			local cursor = self:GetCursorPosition()
			programmatic = true
			self:SetText((text:gsub("[\r\n]", "")))
			programmatic = false
			self:SetCursorPosition(math.max(0, cursor - 1))
		end
		Recolor()
		if userInput and not programmatic then
			-- (Typing goes in the history a word at a time.)
			local now = GetTime()
			if not state.typingAt or now - state.typingAt > 1.2 then Push(state.last) end
			state.typingAt = now
			state.last = { self:GetText(), self:GetCursorPosition() }
			state.autoAnd = nil
			Changed()
			Suggest()
		end
	end)
	-- A word in at the cursor: spaced from its neighbors; AND first after a word or ")";
	-- OR right after an AND that was put in for you takes its place; with not, NOT first.
	local function Insert(word, withNot)
		if #box:GetText() + #word + 9 > MAX then return end -- (the box would cut its end off)
		Push()
		state.typingAt = nil
		local text, pos = box:GetText(), Cursor()
		local before, after = text:sub(1, pos), text:sub(pos + 1)
		local isLogic = word == "and" or word == "or" or word == "not" or word == "(" or word == ")"
		if word == "or" and state.autoAnd and before:gsub("%s+$", "") == state.autoAnd then
			before = state.autoAnd:gsub("%s*and$", "") -- (the AND we added: OR in its place)
		end
		state.autoAnd = nil
		-- (Not after AND, OR or NOT: those want a word next. Run offline/ruleeditor.lua
		-- caught "combat or" + a word giving "combat or and calm".)
		local lastWord = before:match("([%w_]+)%s*$")
		local afterLogic = lastWord and OPS[lastWord:lower()] ~= nil
		if (not isLogic or word == "(" or word == "not") and not afterLogic and before:find("[%w_\"%)%]]%s*$") then
			before = before:gsub("%s+$", "") .. " and"
			state.autoAnd = before
		end
		local piece = withNot and ("not " .. word) or word
		local lead = (before == "" or before:find("[%s(]$") or word == ")") and "" or " "
		local trail = (word ~= "(" and after:find("^[%w_(]")) and " " or ""
		SetText(before .. lead .. piece .. trail .. after, #before + #lead + #piece)
		HideSuggest()
	end
	editor.Insert = Insert -- (for the tests)
	local function Undo()
		local h = table.remove(state.hist)
		if not h then return end
		state.fut[#state.fut + 1] = { box:GetText(), Cursor() }
		state.autoAnd, state.typingAt = nil, nil
		SetText(h[1], h[2])
	end
	local function Redo()
		local f = table.remove(state.fut)
		if not f then return end
		state.hist[#state.hist + 1] = { box:GetText(), Cursor() }
		state.autoAnd, state.typingAt = nil, nil
		SetText(f[1], f[2])
	end
	editor.Undo, editor.Redo = Undo, Redo

	local undo = Corner(L["Undo"], Undo)
	undo:SetPoint("LEFT", cql, "RIGHT", 14, 0)
	Tip(undo, L["Undoes the last change (Ctrl+Z)."])

	-- Suggestions ------------------------------------------------------------------------------------
	local function Partial()
		local before = box:GetText():sub(1, box:GetCursorPosition())
		if before:find(":[%w_,%.%-']*$") then return "" end -- (a value being typed)
		if before:find("%[[^%]]*$") then return "" end -- (inside a word's brackets)
		return before:match("([%a_][%w_]*)$") or ""
	end
	-- Words for q, best first: the word starts with it, its name does, a search word does,
	-- either holds it, its tip does.
	local function Matches(q, limit)
		q = q:lower()
		if q == "" then return {} end
		local found, seen = {}, {}
		for _, it in ipairs(ns.RuleCatalogWords(state.context)) do
			local e = it.entry
			if not seen[e.w] then
				local w, l = e.w:lower(), e.l:lower()
				local score = (w:sub(1, #q) == q and 0) or (l:sub(1, #q) == q and 1)
					or (e.find and (" " .. e.find:lower()):find(" " .. q, 1, true) and 2)
					or ((w:find(q, 1, true) or l:find(q, 1, true)) and 3)
					or (e.t and e.t:lower():find(q, 1, true) and 4) or nil
				if score then
					seen[e.w] = true
					found[#found + 1] = { score = score, it = it }
				end
			end
		end
		table.sort(found, function(a, b)
			if a.score ~= b.score then return a.score < b.score end
			return #a.it.entry.w < #b.it.entry.w
		end)
		local out = {}
		for i = 1, math.min(limit, #found) do out[i] = found[i].it end
		return out
	end
	editor.Matches = Matches
	local function SuggRow(i)
		local row = sugg.rows[i]
		if row then return row end
		row = CreateFrame("Button", nil, sugg)
		row:SetHeight(26)
		row:SetPoint("TOPLEFT", 3, -3 - (i - 1) * 26)
		row:SetPoint("RIGHT", -3, 0)
		row.on = D.Flat(row, 1, 1, 1, 0.08)
		row.word = Text(row, "GameFontHighlightSmall")
		row.word:SetPoint("LEFT", 9, 0)
		row.label = Text(row, "GameFontHighlightSmall")
		row.label:SetTextColor(DIM[1], DIM[2], DIM[3])
		row.label:SetPoint("LEFT", row.word, "RIGHT", 10, 0)
		row.dot = Dot(row)
		row.dot:SetPoint("RIGHT", -10, 0)
		row:SetScript("OnEnter", function() state.suggOn = i Suggest(true) end)
		row:SetScript("OnClick", function() editor.TakeSuggestion(state.sugg[i]) end)
		sugg.rows[i] = row
		return row
	end
	function HideSuggest()
		state.sugg = {}
		sugg:Hide()
	end
	-- (keep: only repaint the rows, the list as it is.)
	function Suggest(keep)
		if not keep then
			local q = Partial()
			state.sugg = #q >= 2 and Matches(q, 6) or {}
			-- (A whole word typed already: no list, so Enter is Done. Run ruleeditor.lua.)
			if ns.RULE_WORDS[q:lower()] then state.sugg = {} end
			state.suggOn = 1
			state.cursorAt = box:GetCursorPosition() -- (where the arrows put it back)
		end
		if #state.sugg == 0 then sugg:Hide() return end
		local facts = Facts()
		for i, it in ipairs(state.sugg) do
			local row = SuggRow(i)
			if row.it ~= it then
				row.it = it
				row.word:SetText(Colored(it.cat.color, it.entry.w .. (it.entry.pick and "..." or "")))
				row.label:SetText(ns.RuleWordName(it))
			end
			PaintDot(row.dot, IsTrue(facts, it.entry.w))
			row.on:SetShown(i == state.suggOn)
			row:Show()
		end
		for i = #state.sugg + 1, #sugg.rows do sugg.rows[i]:Hide() end
		sugg:SetHeight(#state.sugg * 26 + 6)
		sugg:Show()
	end
	function editor.TakeSuggestion(it)
		if not it then return end
		Push()
		local pos, q = box:GetCursorPosition(), Partial()
		local text = box:GetText()
		local before, after = text:sub(1, pos - #q), text:sub(pos + 1)
		HideSuggest()
		state.autoAnd = nil
		if it.entry.pick then
			SetText(before .. after, #before)
			OpenPick(it, well)
			return
		end
		local trail = after:find("^[%w_(]") and " " or ""
		SetText(before .. it.entry.w .. trail .. after, #before + #it.entry.w)
	end
	box:SetScript("OnTabPressed", function()
		if sugg:IsShown() then editor.TakeSuggestion(state.sugg[state.suggOn]) end
	end)
	box:SetScript("OnEnterPressed", function()
		if sugg:IsShown() then
			editor.TakeSuggestion(state.sugg[state.suggOn])
		elseif state.finished then
			editor:Hide()
		end
	end)
	box:SetScript("OnEscapePressed", function()
		if MenuTookEscape() then return end
		if sugg:IsShown() then HideSuggest() else editor:Hide() end
	end)
	box:SetScript("OnArrowPressed", function(self, key)
		if not sugg:IsShown() or (key ~= "UP" and key ~= "DOWN") then return end
		local n = #state.sugg
		state.suggOn = (state.suggOn - 1 + (key == "DOWN" and 1 or -1)) % n + 1
		Suggest(true)
		-- (The cursor stays where it was: the arrow chose a suggestion, not a line.)
		local at = state.cursorAt
		if at then C_Timer.After(0, function() if self:HasFocus() then self:SetCursorPosition(at) end end) end
	end)
	box:SetScript("OnCursorChanged", function(self)
		if not sugg:IsShown() then state.cursorAt = self:GetCursorPosition() end
	end)
	box:HookScript("OnEditFocusLost", function()
		C_Timer.After(0.15, function() if not box:HasFocus() then HideSuggest() end end)
	end)
	box:SetScript("OnKeyDown", function(_, key)
		if IsControlKeyDown() and key == "Z" then Undo() elseif IsControlKeyDown() and key == "Y" then Redo() end
	end)


	-- Value menus (RuleAxes.lua's Pick) ----------------------------------------------------------------
	function OpenPick(it, anchor)
		local axis = ns.RULE_AXES and ns.RULE_AXES[it.entry.pick]
		local ok, list = false, {}
		if axis and axis.Pick then ok, list = pcall(axis.Pick) end
		if not ok then list = {} end
		ns.ContextMenu(anchor, function(_, root)
			ns.MenuTitle(root, (it.entry.l:gsub("%.%.%.$", "")))
			for _, picked in ipairs(list) do
				root:CreateButton(picked[2] .. "  " .. Colored(FAINT, picked[1]), function() Insert(picked[1]) end)
			end
			if #list == 0 then
				ns.MenuTitle(root, L["Nothing to pick here now"], _G.GRAY_FONT_COLOR)
			end
		end)
	end

	-- The rule's chips --------------------------------------------------------------------------------
	local chips, joiners, brackets = {}, {}, {}
	local function Chip(i)
		local c = chips[i]
		if c then return c end
		c = CreateFrame("Button", nil, ruleBox)
		c:SetHeight(CHIP_H)
		c.dot = Dot(c)
		c.dot:SetPoint("LEFT", 12, 0)
		c.text = Text(c, "GameFontHighlight")
		c.x = CreateFrame("Button", nil, c)
		c.x:SetSize(22, CHIP_H)
		c.x:SetPoint("RIGHT", -2, 0)
		c.x.text = Text(c.x, "GameFontDisable", "CENTER")
		c.x.text:SetPoint("CENTER", 0, 1)
		c.x.text:SetText("x")
		c.x:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
		c.x:SetScript("OnLeave", function(self) self.text:SetTextColor(DIM[1], DIM[2], DIM[3]) end)
		c.x:SetScript("OnClick", function() Write(Join(Without(state.pieces, c.at))) end)
		Tip(c.x, L["Remove"])
		function c.Paint(isOver)
			local look = c.known and (isOver and "over" or "chip") or "bad"
			Box(c, look, CHIP, not c.known and ERR_C or isOver and OVER_EDGE or CHIP_EDGE, 11)
		end
		c:SetScript("OnEnter", function() c.Paint(true) end)
		c:SetScript("OnLeave", function() c.Paint(false) end)
		-- (A click: NOT before it, or away.)
		c:SetScript("OnClick", function()
			local pieces = Pieces(box:GetText())
			local before = pieces[c.at - 1]
			if before and before.op == "not" then
				table.remove(pieces, c.at - 1)
			else
				table.insert(pieces, c.at, { op = "not" })
			end
			Write(Join(pieces))
		end)
		Tip(c, function()
			local p = c.piece
			if not p then return end
			if not c.known then
				return { { L["Not a word"] }, { (L["\"%s\" isn't a word CQL knows. Find one below, or type a few letters for suggestions."])
					:format(p.raw or p.word), GOLD } }
			end
			return { { PieceLabel(p) }, { p.raw or p.word },
				{ c.dot.yes and L["True where you stand now."] or L["False where you stand now."], c.dot.yes and TRUE_C or SOFT },
				{ c.negated and L["Click takes NOT away."] or L["Click puts NOT before it."] } }
		end)
		chips[i] = c
		return c
	end
	local function Joiner(i)
		local j = joiners[i]
		if j then return j end
		j = CreateFrame("Button", nil, ruleBox)
		j:SetHeight(CHIP_H)
		j.text = Text(j, "GameFontHighlight", "CENTER")
		j.text:SetPoint("CENTER")
		j.text:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
		j:SetScript("OnEnter", function(self) if IsJoiner(self.piece) then self.text:SetTextColor(1, 0.82, 0) end end)
		j:SetScript("OnLeave", function(self) self.text:SetTextColor(SOFT[1], SOFT[2], SOFT[3]) end)
		j:SetScript("OnClick", function(self)
			if not IsJoiner(self.piece) then return end
			local pieces = Pieces(box:GetText())
			pieces[self.at].op = pieces[self.at].op == "and" and "or" or "and"
			Write(Join(pieces))
		end)
		Tip(j, function(self)
			return IsJoiner(self.piece) and (L["Click for %s."]):format(self.piece.op == "and" and "or" or "and") or nil
		end)
		joiners[i] = j
		return j
	end
	-- What the rule's pieces are drawn as, in lines, each in the middle. A word keeps its NOT and its
	-- brackets on its own line. Run when the text changes, not twice a second.
	local function LayRule(facts)
		for _, pool in ipairs({ chips, joiners, brackets }) do
			for i = 1, #pool do pool[i]:Hide() end
		end
		local pieces = Pieces(box:GetText())
		state.pieces = pieces
		local groups, group = {}, nil
		local chipN, joinN, bracketN = 0, 0, 0
		local function Add(widget, width)
			if not group then
				group = { width = 0 }
				groups[#groups + 1] = group
			end
			if #group > 0 then group.width = group.width + 3 end
			group[#group + 1] = { widget, group.width, width }
			group.width = group.width + width
		end
		for i, p in ipairs(pieces) do
			local nextOne = pieces[i + 1]
			if p.op == "not" and nextOne and (nextOne.word or nextOne.axis) then -- (in its chip)
			elseif p.op then
				if p.op ~= "not" then group = nil end
				joinN = joinN + 1
				local j = Joiner(joinN)
				j.piece, j.at = p, i
				j.text:SetText(p.op)
				local w = math.ceil(j.text:GetStringWidth()) + 10
				j:SetWidth(w)
				Add(j, w)
				if p.op ~= "not" then group = nil end
			elseif p.paren or p.bad then
				if p.paren == ")" and not group then group = groups[#groups] end
				bracketN = bracketN + 1
				local t = brackets[bracketN]
				if not t then
					t = Text(ruleBox, "GameFontHighlightLarge", "CENTER")
					t:SetHeight(CHIP_H)
					t:SetJustifyV("MIDDLE")
					brackets[bracketN] = t
				end
				local c = p.bad and ERR_C or DIM
				t:SetText(p.raw or p.paren or p.bad)
				t:SetTextColor(c[1], c[2], c[3])
				Add(t, math.ceil(t:GetStringWidth()) + 2)
			else
				chipN = chipN + 1
				local c = Chip(chipN)
				local before = pieces[i - 1]
				c.piece, c.at, c.negated = p, i, before ~= nil and before.op == "not"
				local known, yes = Reads(p, facts)
				c.known = known
				c.dot:SetShown(known)
				PaintDot(c.dot, yes)
				local label = known and PieceLabel(p) or (p.raw or p.word)
				c.text:SetText((c.negated and Colored(DIM, "not") .. " " or "") .. label)
				local col = known and WHITE or ERR_C
				c.text:SetTextColor(col[1], col[2], col[3])
				c.text:ClearAllPoints()
				c.text:SetPoint("LEFT", known and 27 or 12, 0)
				-- (A name wider than the picture: cut, whole on its tooltip.)
				local lead = known and 27 or 12
				local w = math.min(RULE_W - 24, math.ceil(c.text:GetStringWidth()) + lead + 26)
				c.text:SetWidth(w - lead - 25)
				c:SetWidth(w)
				c.Paint(false)
				Add(c, w)
			end
		end
		-- In lines, then each line from its middle.
		local lines, line = {}, nil
		for _, g in ipairs(groups) do
			if not line or line.width + 3 + g.width > RULE_W then
				line = { width = -3 }
				lines[#lines + 1] = line
			end
			g.x = line.width + 3
			line.width = line.width + 3 + g.width
			line[#line + 1] = g
		end
		local tall = math.max(0, #lines * LINE_STEP - (LINE_STEP - CHIP_H))
		local top = math.max(0, math.floor((RULE_H - tall) / 2))
		for n, each in ipairs(lines) do
			local left = math.floor(math.max(0, (RULE_W - each.width) / 2))
			for _, g in ipairs(each) do
				for _, part in ipairs(g) do
					local widget = part[1]
					widget:ClearAllPoints()
					widget:SetPoint("TOPLEFT", left + g.x + part[2], -(top + (n - 1) * LINE_STEP))
					widget:SetWidth(part[3])
					widget:Show()
				end
			end
		end
		blank:SetShown(#pieces == 0 and not state.typing)
		ruleScroll.Fit(tall, RULE_H)
	end
	-- The corner: true now or not, never (a row's rule left blank), or what's wrong.
	local function PaintVerdict(facts, test, err)
		local words, look
		state.err = nil
		if not box:GetText():find("%S") then
			words, look = target.grid and L["Never"] or L["Empty: its ticks decide."], false
		elseif not test then
			words = (L["Not finished: %s"]):format(err or "?")
			state.err = (L["Not finished: %s. Closing now puts back the rule it had."]):format(err or "?")
		else
			look = facts and test(facts) and true or false
			words = look and L["True now"] or L["Not true now"]
		end
		if state.said ~= words then
			state.said = words
			verdict:SetWidth(0)
			verdict:SetText(words)
			local width = math.min(verdict:GetStringWidth() + 2, 290)
			verdict:SetWidth(width)
			verdictHit:SetWidth(width)
			local c = state.err and ERR_C or SOFT
			verdict:SetTextColor(c[1], c[2], c[3])
			verdictDot:SetShown(state.err == nil)
			local g = look and GLOW_YES or GLOW
			glow:SetVertexColor(g[1], g[2], g[3], g[4])
		end
		verdictHit:SetShown(state.err ~= nil)
		PaintDot(verdictDot, look or false)
	end
	function ShowMode()
		ruleScroll:SetShown(not state.typing)
		well:SetShown(state.typing)
		cql.on = state.typing
		cql.line:SetShown(state.typing)
		local c = state.typing and WHITE or SOFT
		cql.text:SetTextColor(c[1], c[2], c[3])
		if not state.typing then
			box:ClearFocus()
			HideSuggest()
		end
		state.laid = nil
		Refresh()
	end

	-- The words -----------------------------------------------------------------------------------------
	local wordButtons = {} -- (word -> its button: made once, when its category first shows)
	editor.wordButtons = wordButtons
	-- The words in the rule, by the catalog's spelling.
	local function InRule()
		local set = {}
		for _, p in ipairs(Pieces(box:GetText())) do
			for _, word in ipairs(Spelled(p)) do set[word] = true end
		end
		return set
	end
	-- Click: in the rule, or out of it; Shift: in with NOT.
	local function Toggle(word)
		local pieces = Pieces(box:GetText())
		for i, p in ipairs(pieces) do
			local spelled = Spelled(p)
			for n, each in ipairs(spelled) do
				if each == word then
					if #spelled > 1 then -- (one of several values: that one alone)
						local values = Values(p)
						table.remove(values, n)
						p.value = table.concat(values, ",")
						p.raw = p.axis .. ":" .. p.value
						return Write(Join(pieces))
					end
					return Write(Join(Without(pieces, i)))
				end
			end
		end
		Insert(word, IsShiftKeyDown())
	end
	local function WordTip(it)
		local e = it.entry
		local lines = { { ns.RuleWordName(it) }, { e.w .. (e.pick and "..." or ""), it.cat.color } }
		if e.t then lines[#lines + 1] = { e.t, GOLD } end
		if e.range and ns.RangeBandInfo then lines[#lines + 1] = { ns.RangeBandInfo(e.w), SOFT } end
		if e.pick then
			lines[#lines + 1] = { L["Opens a menu of what's here and what you have."] }
		else
			local yes = IsTrue(Facts(), e.w)
			lines[#lines + 1] = { yes and L["True where you stand now."] or L["False where you stand now."], yes and TRUE_C or DIM }
			lines[#lines + 1] = { InRule()[e.w] and L["Click takes it out of the rule."]
				or (L["Click adds it; Shift-click adds NOT %s."]):format(e.w) }
		end
		return lines
	end
	local function PaintWord(b)
		-- (No box of its own till it's picked or pointed at: most never are, and a round one is 18 textures.)
		if b.on or b.isOver or b.boxLook then
			Box(b, (b.on and "on" or "off") .. (b.isOver and "over" or ""), b.on and PICKED or NONE, b.isOver and OVER_EDGE or NONE, 11)
		end
		local c = (b.on or b.isOver) and WHITE or SOFT
		b.text:SetTextColor(c[1], c[2], c[3])
	end
	local function WordButton(it)
		local key = (it.unit and it.unit.key or "") .. "|" .. it.entry.w
		local b = wordButtons[key]
		if b then return b end
		b = CreateFrame("Button", nil, card)
		b.it = it
		b.text = Text(b, "GameFontHighlightSmall")
		b.text:SetPoint("LEFT", 20, 0)
		b.text:SetText(it.entry.l)
		b.dot = Dot(b)
		PaintDot(b.dot, true)
		b.dot:SetPoint("LEFT", 8, 0)
		b.dot:Hide()
		b:SetSize(math.ceil(b.text:GetStringWidth()) + 30, WORD_H)
		b:SetScript("OnEnter", function(self) self.isOver = true PaintWord(self) end)
		b:SetScript("OnLeave", function(self) self.isOver = nil PaintWord(self) end)
		Tip(b, function(self) return WordTip(self.it) end)
		b:SetScript("OnClick", function(self)
			if self.it.entry.pick then OpenPick(self.it, self) else Toggle(self.it.entry.w) end
		end)
		PaintWord(b)
		wordButtons[key] = b
		wordButtons[it.entry.w] = wordButtons[it.entry.w] or b
		return b
	end
	local labels, labelsUsed = {}, 0
	local function Label(text)
		labelsUsed = labelsUsed + 1
		local fs = labels[labelsUsed]
		if not fs then
			fs = Text(card, "GameFontHighlightSmall")
			fs:SetTextColor(DIM[1], DIM[2], DIM[3])
			labels[labelsUsed] = fs
		end
		-- (Its last category's size off first: the game measures a text in a set width as cut to it, q172e.)
		fs:SetSize(0, 0)
		fs:SetText(text)
		fs:Show()
		return fs
	end

	local function Units()
		for _, cat in ipairs(ns.RuleCatalog()) do if cat.units then return cat end end
	end
	local function UnitOf(key)
		local units = Units()
		for _, unit in ipairs(units and units.units or {}) do if unit.key == key then return unit end end
		return units and units.units[1]
	end
	local function CatOf(key)
		for _, cat in ipairs(ns.RuleCatalog()) do if cat.key == key then return cat end end
	end
	local function Shows(only) return only == nil or only[state.context] end
	local shownButtons = {}
	-- A category's sections: names down the left, as wide as the widest, words beside them.
	local function LaySections(cat, unit)
		local shown, labelW = {}, 0
		for _, sec in ipairs((unit or cat).sections) do
			local buttons = {}
			for _, e in ipairs(sec.words) do
				if Shows(e.only) then buttons[#buttons + 1] = WordButton({ entry = e, cat = cat, unit = unit }) end
			end
			if #buttons > 0 then
				local label = sec.name and Label(sec.name)
				if label then labelW = math.max(labelW, math.ceil(label:GetStringWidth())) end
				shown[#shown + 1] = { buttons = buttons, label = label }
			end
		end
		local left = labelW > 0 and math.min(130, labelW + 16) or 4
		local y = 3
		for n, sec in ipairs(shown) do
			if n > 1 then Hair(y) end
			y = y + 6
			if sec.label then
				sec.label:ClearAllPoints()
				sec.label:SetPoint("TOPLEFT", 13, -y)
				sec.label:SetSize(left - 14, WORD_H) -- (ends short of the first word)
				sec.label:SetJustifyV("MIDDLE")
			end
			local x = left
			for _, b in ipairs(sec.buttons) do
				if x > left and x + b:GetWidth() > INNER - 6 then x, y = left, y + WORD_STEP end
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", x, -y)
				b:Show()
				shownButtons[#shownButtons + 1] = b
				x = x + b:GetWidth()
			end
			y = y + WORD_H + 6
		end
		return y + 3
	end
	-- What's under Find a word: what it found, a category, or the categories.
	function ShowPane()
		for i = 1, #labels do labels[i]:Hide() end
		for i = 1, #hairs do hairs[i]:Hide() end
		for _, b in pairs(wordButtons) do b:Hide() end
		for _, b in ipairs(catButtons) do b:Hide() end
		for _, b in ipairs(hitRows) do b:Hide() end
		labelsUsed, hairsUsed = 0, 0
		wipe(shownButtons)
		local finding = state.find:match("^%s*(.-)%s*$")
		local cat = finding == "" and state.cat and CatOf(state.cat) or nil
		local y, headed = 4, cat ~= nil
		back:SetShown(headed)
		unitSwitch:SetShown(headed and cat.units ~= nil)
		if finding ~= "" then
			for i, it in ipairs(Matches(finding, 60)) do
				local b = Line(hitRows, i)
				b.it, b.said = it, it.cat.name
				b.text:SetText(ns.RuleWordName(it))
				b.right:SetText(it.cat.name)
				if not b.click then
					b.click = true
					b:SetScript("OnClick", function(self)
						if self.it.entry.pick then OpenPick(self.it, self) else Toggle(self.it.entry.w) end
					end)
					Tip(b, function(self) return WordTip(self.it) end)
				end
				if i > 1 then Hair(y) end
				PlaceLine(b, y, LINE_H, true)
				y = y + LINE_H
			end
		elseif cat then
			back.text:SetText(cat.name)
			back:SetWidth(back.text:GetStringWidth() + 34)
			local unit
			if cat.units then
				unit = UnitOf(state.unit)
				state.unit = unit.key
				for _, ub in ipairs(unitButtons) do
					local on = ub.unit == unit.key
					local c = on and WHITE or SOFT
					ub.text:SetTextColor(c[1], c[2], c[3])
					if on then
						unitPicked:ClearAllPoints()
						unitPicked:SetAllPoints(ub)
					end
				end
			end
			y = LaySections(cat, unit)
		else
			local list = {}
			for _, each in ipairs(ns.RuleCatalog()) do if Shows(each.only) then list[#list + 1] = each end end
			local height = math.min(LINE_H, math.floor((LIST_H - 8) / #list)) -- (all of them, no scrolling)
			for i, each in ipairs(list) do
				local b = Line(catButtons, i)
				b.key, b.cat = each.key, each
				b.text:SetText(each.name)
				if not b.click then
					b.click = true
					b:SetScript("OnClick", function(self) editor.ShowCategory(self.key) end)
				end
				if i > 1 then Hair(y) end
				PlaceLine(b, y, height, false)
				y = y + height
			end
		end
		local none = y == 4
		card:SetShown(not none)
		empty:SetShown(none)
		local room = LIST_H - (headed and 40 or 0)
		scroll:ClearAllPoints()
		scroll:SetPoint("TOPLEFT", findWrap, "BOTTOMLEFT", 0, -GAP - (headed and 40 or 0))
		scroll:SetSize(INNER, room)
		card:SetHeight(y + 4)
		scroll.Fit(y + 4, room)
	end
	editor.ShowPane = function() ShowPane() end
	local function Paint(facts)
		local inRule = InRule()
		for _, b in ipairs(shownButtons) do
			b.dot:SetShown(not b.it.entry.pick and IsTrue(facts, b.it.entry.w))
			local on = inRule[b.it.entry.w] or false
			if (b.on or false) ~= on then
				b.on = on
				PaintWord(b)
			end
		end
		for _, b in ipairs(hitRows) do
			if b:IsShown() then
				local e = b.it.entry
				PaintDot(b.dot, not e.pick and IsTrue(facts, e.w))
				b.dot:SetAlpha(e.pick and 0 or 1)
				local words = inRule[e.w] and L["In this rule"] or b.it.cat.name
				if b.said ~= words then
					b.said = words
					b.right:SetText(words)
				end
			end
		end
		if not (catButtons[1] and catButtons[1]:IsShown()) then return end
		-- (A line's words are joined again only when another set of them is true.)
		local marks = state.marks or {}
		state.marks = marks
		for key in pairs(marks) do marks[key] = 0 end
		local all = ns.RuleCatalogWords(state.context)
		for i, it in ipairs(all) do
			if not it.entry.pick and IsTrue(facts, it.entry.w) then
				marks[it.cat.key] = ((marks[it.cat.key] or 0) * 31 + i) % 2147483647
			end
		end
		for _, b in ipairs(catButtons) do
			local mark = marks[b.key] or 0
			if b:IsShown() and (b.mark ~= mark or b.markOf ~= b.key) then
				b.mark, b.markOf = mark, b.key
				local words, seen = {}, {}
				for _, it in ipairs(all) do
					local e = it.entry
					if it.cat.key == b.key and not e.pick and not seen[e.w] and IsTrue(facts, e.w) then
						seen[e.w] = true
						words[#words + 1] = it.unit and it.unit.key ~= "target" and ns.RuleWordName(it) or e.l
					end
				end
				b.right:SetText(table.concat(words, ns.ShowRow and ns.ShowRow.DOT or ", "))
			end
		end
	end

	-- The Target / Mouse / Focus switch.
	do
		local x = 2
		for _, unit in ipairs(Units() and Units().units or {}) do
			local b = CreateFrame("Button", nil, unitSwitch)
			b.unit = unit.key
			b.text = Text(b, "GameFontHighlightSmall", "CENTER")
			b.text:SetPoint("CENTER")
			b.text:SetText(unit.label)
			b:SetSize(math.ceil(b.text:GetStringWidth()) + 24, 24)
			b:SetPoint("LEFT", x, 0)
			b:SetFrameLevel(unitPicked:GetFrameLevel() + 2)
			b:SetScript("OnClick", function()
				if ns.db then ns.db.ruleEditorUnit = unit.key end
				editor.ShowCategory("units", unit.key)
			end)
			Tip(b, unit.sub)
			unitButtons[#unitButtons + 1] = b
			x = x + b:GetWidth() + 2
		end
		unitSwitch:SetWidth(x)
	end

	-- Refresh: everything that follows where you stand (every half second, and on each change).
	function Refresh()
		if not target then return end
		local text = box:GetText()
		local facts = Facts()
		local test, err = ns.CompileRule(text)
		state.finished = not text:find("%S") or test ~= nil
		if not state.typing then
			if state.laid ~= text then
				state.laid = text
				LayRule(facts)
			else
				for _, c in ipairs(chips) do
					if c:IsShown() then
						local _, yes = Reads(c.piece, facts)
						PaintDot(c.dot, yes)
					end
				end
			end
		else
			blank:Hide()
		end
		undo:SetShown(#state.hist > 0)
		PaintVerdict(facts, test, err)
		Paint(facts)
		if sugg:IsShown() then Suggest(true) end
	end
	editor.Refresh = function() Refresh() end

	-- The "..." menu --------------------------------------------------------------------------------------
	local OPACITY_STEPS = { 0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9 }
	local function PercentOf(value) return (L["%d%%"]):format(math.floor(value * 100 + 0.5)) end
	-- This row's own opacity while hidden, or the CineMode tab's (target.opacity: own(),
	-- set(value or nil), master(); UI/ShowKit.lua).
	local function OpacityMenu(root, opacity)
		local own = opacity.own()
		local menu = root:CreateButton((L["Opacity while hidden: %s"]):format(own and PercentOf(own)
			or (L["Same (%s)"]):format(PercentOf(opacity.master()))))
		menu:CreateRadio((L["Same as CineMode (%s)"]):format(PercentOf(opacity.master())),
			function() return opacity.own() == nil end, function() opacity.set(nil) end)
		ns.MenuDivider(menu)
		for _, step in ipairs(OPACITY_STEPS) do
			menu:CreateRadio(step == 0 and L["0%: hidden completely"] or PercentOf(step),
				function() local now = opacity.own() return now ~= nil and math.abs(now - step) < 0.001 end,
				function() opacity.set(step) end)
		end
	end
	local function FollowMenu(root, follow)
		local menu = root:CreateButton(L["Follow a row"])
		menu:CreateRadio(L["None: its own settings"], function() return not follow.leader() end, function()
			follow.set(nil)
		end)
		ns.MenuDivider(menu)
		for _, choice in ipairs(follow.choices()) do
			local key = choice[1]
			if key ~= follow.key then
				local loops = ns.FollowKey(key) == follow.key
				local radio = menu:CreateRadio(choice[2] .. (loops and " " .. L["(follows this one)"] or ""),
					function() return follow.leader() == key end, function()
						editor:Hide() -- (its own rule kept or put back first, as closing does: half typed, it stayed. B259)
						follow.set(key)
					end)
				if loops and radio and radio.SetEnabled then radio:SetEnabled(false) end
			end
		end
	end
	-- (A rule the row's dropdowns can't hold: Reset to grid drops it.)
	function editor.CanReset()
		return target ~= nil and target.grid ~= nil and ns.ReadGridRule(box:GetText(), target.grid) == nil
	end
	local function BuildMenu(_, root)
		if not target then return end
		if #state.fut > 0 then root:CreateButton(L["Redo"], Redo) end
		if target.opacity then OpacityMenu(root, target.opacity) end
		if target.follow then FollowMenu(root, target.follow) end
		if editor.CanReset() then
			root:CreateButton(L["Reset to grid"], function()
				if target and target.ResetToGrid then target.ResetToGrid() end
				target = nil
				editor:Hide()
			end)
		end
		root:CreateButton(dock:GetText() or L["Pop out"], function() dock:GetScript("OnClick")(dock) end)
	end
	dots:SetScript("OnClick", function(self) ns.ContextMenu(self, BuildMenu) end)

	-- Search.
	find:SetScript("OnTextChanged", function(self)
		state.find = self:GetText() or ""
		findHint:SetShown(state.find == "")
		scroll:SetVerticalScroll(0)
		ShowPane()
		Refresh()
	end)
	find:SetScript("OnEnterPressed", function()
		local it = Matches(state.find:match("^%s*(.-)%s*$"), 1)[1]
		if not it then return end
		if it.entry.pick then OpenPick(it, findWrap) elseif not InRule()[it.entry.w] then Insert(it.entry.w) end
	end)
	find:SetScript("OnEscapePressed", function(self)
		if MenuTookEscape() then return end
		if self:GetText() ~= "" then self:SetText("") else self:ClearFocus() end
	end)
	findWrap:EnableMouse(true)
	findWrap:SetScript("OnMouseDown", function() find:SetFocus() end)
	back:SetScript("OnClick", function() editor.ShowCategory(nil) end)

	local since = 0
	ns.SetOnUpdate(editor, function(_, elapsed)
		since = since + elapsed
		if since > 0.5 then
			since = 0
			Refresh()
		end
	end)
	-- (Escape with neither box typed in: closed, and kept from the settings behind. Keys are locked in fights: there it
	-- goes to both, as before. The rest go on to the game from the start.)
	editor:SetScript("OnKeyDown", function(self, key)
		if InCombatLockdown() then return end
		local esc = key == "ESCAPE"
		pcall(self.SetPropagateKeyboardInput, self, not esc)
		if esc and not MenuTookEscape() then self:Hide() end
	end)
	editor:HookScript("OnShow", function(self)
		if InCombatLockdown() then return end
		pcall(self.EnableKeyboard, self, true)
		pcall(self.SetPropagateKeyboardInput, self, true)
	end)
	-- (Closed any way: X, Escape, Enter or the settings going.)
	editor:SetScript("OnHide", function(self)
		if not InCombatLockdown() then pcall(self.EnableKeyboard, self, false) end
		box:ClearFocus()
		find:ClearFocus()
		HideSuggest()
		local closing = target
		target = nil
		if closing then closing.Close(box:GetText()) end
	end)
	-- (A /reload or logout with it open closes it, so a rule half typed isn't what's saved: B233.)
	editor:RegisterEvent("PLAYER_LOGOUT")
	editor:SetScript("OnEvent", function(self) self:Hide() end)
	editor.Open = function(newTarget)
		target = newTarget
		state.context = ns.RuleEditorContext(newTarget)
		state.hist, state.fut, state.autoAnd, state.typingAt = {}, {}, nil, nil
		state.last = nil
		state.find, state.cat, state.laid, state.said = "", nil, nil, nil
		find:SetText("")
		state.unit = ns.db and ns.db.ruleEditorUnit or "target"
		editor.title:SetText(newTarget.label or "")
		programmatic = true
		local text = newTarget.Text() or ""
		box:SetText(text)
		programmatic = false
		state.last = { text, #text }
		Recolor()
		scroll:SetVerticalScroll(0)
		ruleScroll:SetVerticalScroll(0)
		editor:Show()
		ShowPane()
		ShowMode()
		if state.typing then
			box:SetFocus()
			box:SetCursorPosition(#text)
		end
	end
	-- A category (nil: the list of them), and which unit's words.
	editor.ShowCategory = function(key, unit)
		state.cat, state.find = key, ""
		if unit then state.unit = unit end
		find:SetText("")
		scroll:SetVerticalScroll(0)
		ShowPane()
		Refresh()
	end
	-- (For the tests.)
	editor.SetTyping = function(on)
		state.typing = on and true or false
		ShowMode()
	end
	editor.Finished = function() return state.finished end
	editor.SetFind = function(text) find:SetText(text) end
	editor.box, editor.pane, editor.card, editor.scroll, editor.stage, editor.sugg = box, pane, card, scroll, stage, sugg
	editor.catButtons, editor.unitButtons, editor.chips, editor.verdict = catButtons, unitButtons, chips, verdict
	editor.labels, editor.joiners, editor.hitRows, editor.find, editor.back = labels, joiners, hitRows, find, back
	editor.menuButton, editor.undo, editor.cql, editor.ruleScroll = dots, undo, cql, ruleScroll
end
