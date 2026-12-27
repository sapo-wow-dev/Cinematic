-- Why Is It Hidden?, what's drawn (2026-12-26): how many frames are showing and hidden, then the ones showing and the
-- ones hidden, each with its reason, then everything else Cinematic runs. A line opens to what brings it back. (A picture
-- of the screen was on top the first day: real frames overlap, so it read as a mess. The user had it taken out.)
-- Made twice, each a view of its own: the /cine why window and the Help hub's page (UI/WhyPanel.lua, which gathers the
-- rows and writes the reports). The reasons are UI/Why.lua's.
-- Cost: nothing while it's out of sight. Up, twice a second: every frame's reasons, one of the other lists (all of them as
-- it opens), and its lines laid out again. A frame's parts are asked for only while it's open or searched for.

local _, ns = ...
local CreateFrame = ns.TimedFile("UI/WhyList.lua")
local L = ns.L
local why = ns.why
local W = ns.whyRows -- (UI/WhyPanel.lua: the rows)

local LINE_H, REASON_H, HEAD_H, TITLE_H = 34, 24, 26, 22
local BOX_GAP, FOOT, BIG_H = 9, 30, 32
local FIGHTS_SHOWN = 3
local GREEN, RED, GRAY = { 0.21, 0.82, 0.3 }, { 1, 0.42, 0.35 }, { 0.565, 0.565, 0.585 }
local DOT_DOWN = { 0.33, 0.33, 0.36 }
local DOT_READY = { 0.13, 0.44, 0.19 } -- (a feature switched on, waiting for its moment: the green, dimmed)
local REST_SHOWN = 2 -- (an open line's other reasons, those that aren't a word: more of them wait behind "N more")
local C = ns.CardColors()

-- The lines of frames, in the left list's order: a row goes to its settings' page (why.FramePage). label: for one that's
-- no page of the Interface area (ns.SHOW_PAGES has theirs).
local GROUPS = { { "HUD:units" }, { "HUD:prd" }, { "HUD:party" }, { "HUD:bars" }, { "Gamepad" }, { "HUD:buffs" },
	{ "Cooldown Manager", "Cooldown Manager" }, { "HUD:swingtimer" }, { "Nameplates" }, { "HUD:chat" }, { "HUD:minimap" },
	{ "HUD:quests" }, { "HUD:combat" }, { "HUD:interface" }, { "Advanced Frames", "Other addons' frames" }, { "other", "Everything else" } }
local GROUP_AT = {}
for i, group in ipairs(GROUPS) do GROUP_AT[group[1]] = i end
local function GroupOf(item)
	if item.section == "overhead" then return "Nameplates" end
	-- (A row that goes by another's settings, the quest timer by the tracker's: beside it.)
	local page = item.entry and why.FramePage(ns.SHARED_GROUPS[item.key] or item.key) or item.settingsPage
	return GROUP_AT[page] and page or "other"
end
local function GroupLabel(id)
	local page = ns.SHOW_PAGES[id]
	return page and page[1] or L[GROUPS[GROUP_AT[id]][2]]
end
ns.WhyGroupOf = GroupOf -- (the offline checks)

-- What a line says -----------------------------------------------------------------------------------

-- (With CineMode off nothing is hidden, whatever was last noted of a frame.)
local function IsUp(status, frame)
	if frame and not ns.lastCinematic and status == "hidden" then return true end
	return status == "shown" or status == "partly" or status == "game" or status == "on"
end
-- (Not on the screen for the game's own reasons, or it can't be told.)
local function IsAway(status) return status == nil or status == "idle" or status == "unknown" end

-- A reason in a few words, for the end of a line: its word, its short form, else all it says.
local function Short(reason) return reason.word or reason.short or reason.text end
local function ByPlace(a, b) return a.at < b.at end
-- A row's words, always in the same order: showing, those bringing it up now; hidden, all that would. Its mouse last,
-- and only said with nothing else.
local function WordsOf(item, up)
	local words, mouse = {}, nil
	for _, reason in ipairs(item.reasons) do
		if reason.word and (not up or reason.state == "on") then
			if reason.at == 9 then mouse = reason.word else words[#words + 1] = reason end
		end
	end
	table.sort(words, ByPlace)
	return words, mouse
end
local function Joined(words)
	for i, reason in ipairs(words) do words[i] = reason.word or reason end
	return table.concat(words, ns.ShowRow.DOT)
end
local function Words(item)
	local first, up = item.main, IsUp(item.status, item.entry)
	-- (Held by something that's no such word, your health or a rule: that.)
	if first and first.state ~= "off" and not first.word and not first.plain then return Short(first) end
	local words, mouse = WordsOf(item, up)
	if words[1] and words[1].at == 0 then return words[1].word end -- (Always: the rest changes nothing)
	if #words > 0 then return Joined(words) end
	return mouse or first and first.state ~= "off" and not first.plain and Short(first) or up and "" or L["Never"]
end
local function FightWords(fight)
	if fight.refused then return L["The game refused a change by %s"]:format(fight.who) end
	if fight.who then return L["%s keeps changing it"]:format(fight.who) end
	return fight.none and L["Something keeps changing it"] or L["Another addon keeps changing it"]
end
-- The frame whose line has the part with this key, however far down; nil: none has.
local function WholeOf(tops, key)
	for _, item in ipairs(tops) do
		if item.parts then
			for _, part in ipairs(item.parts) do if part.key == key then return item end end
			if WholeOf(item.parts, key) then return item end
		end
	end
end
local function Answer(view, item)
	local fight = view.fights[item.key]
	if fight then return FightWords(fight) end
	if item.rowKind == "feature" then return item.right or item.main and item.main.text or "" end
	if IsAway(item.status) then return item.idle or L["Not on screen"] end
	if not ns.lastCinematic then return view.search ~= "" and L["Showing"] or "" end -- (the list's title says it)
	return Words(item)
end
-- What several frames on one line have in common. The same answer: that. Showing: how many of their page's they are.
-- Hidden: what brings most of them back (each one's own is on its line), or any of them when no word does most.
local function Common(view, items, up, total)
	local same, here, count, order, mouse = Answer(view, items[1]), 0, {}, {}, nil
	for _, item in ipairs(items) do
		if Answer(view, item) ~= same then same = nil end
		if not IsAway(item.status) then
			here = here + 1
			local words, over = WordsOf(item, up)
			mouse = mouse or over
			for _, reason in ipairs(words) do
				if not count[reason.word] then order[#order + 1] = reason end
				count[reason.word] = (count[reason.word] or 0) + 1
			end
		end
	end
	if same then return same end
	if here == 0 then return L["Not on screen"] end
	if up then return L["%d of %d"]:format(here, total) end
	local most = {}
	for _, reason in ipairs(order) do if count[reason.word] * 2 >= here then most[#most + 1] = reason end end
	if #most == 0 then most = order end
	table.sort(most, ByPlace)
	return #most > 0 and Joined(most) or mouse or L["%d of %d"]:format(here, total)
end

-- Always show: ns.ShowRowAlways and its undo, kept till it's turned off, a /reload, another profile, or the setting is
-- changed elsewhere. A row it can't be turned on for has no switch: Settings.
local turnedOn = {}
local function TurnedOn(key)
	local undo = turnedOn[key]
	if undo and (undo.list ~= ns.db.cineShow or not ns.IsCineShowOn(key)) then
		turnedOn[key] = nil
		return nil
	end
	return undo
end
local function CanAlways(item)
	return item.entry ~= nil and not item.parent and (TurnedOn(item.key) ~= nil or ns.CanShowRowAlways(item.key))
end
local function SetAlways(key)
	local undo = TurnedOn(key)
	if undo then
		turnedOn[key] = nil
		ns.UndoShowRowAlways(undo, turnedOn)
	else
		undo = ns.ShowRowAlways(key, turnedOn)
		if undo then undo.list = ns.db.cineShow end
		turnedOn[key] = undo
	end
end
ns.WhySetAlways = SetAlways -- (Inspect's card, UI/Why.lua, and the offline checks)
-- (Inspect's card: whether a frame's row has the switch, as its line here would, and whether it's on.)
function ns.WhyAlways(entry, key)
	if ns.WhyRowParent(key) or not CanAlways({ entry = entry, key = key }) then return false, false end
	return true, TurnedOn(key) ~= nil
end

-- Pieces ---------------------------------------------------------------------------------------------

local function Text(parent, font, justify)
	local text = parent:CreateFontString(nil, "OVERLAY", font)
	text:SetJustifyH(justify or "LEFT")
	text:SetWordWrap(false)
	text.searchSkip = true
	return text
end
local function Flat(parent, r, g, b, a, layer)
	local texture = parent:CreateTexture(nil, layer or "BACKGROUND")
	texture:SetAllPoints()
	texture:SetColorTexture(r, g, b, a)
	return texture
end
local function Dot(parent, size)
	local dot = parent:CreateTexture(nil, "ARTWORK")
	dot:SetTexture(ns.HELP_DISC)
	dot:SetSize(size, size)
	return dot
end
-- Words that do something: gold, white under the mouse.
local function Link(parent, words, click)
	local link = CreateFrame("Button", nil, parent)
	link.text = Text(link, "GameFontNormalSmall")
	link.text:SetPoint("LEFT")
	link:SetFontString(link.text)
	link.text:SetText(words)
	link:SetSize(link.text:GetStringWidth() + 4, 20)
	link:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
	link:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 0.82, 0) end)
	link:SetScript("OnClick", click)
	return link
end
local function Switch(parent, click)
	local switch = CreateFrame("Button", nil, parent)
	ns.MakeSwitchLook(switch)
	switch:SetHitRectInsets(-8, -8, -8, -8)
	switch:SetScript("OnClick", click)
	return switch
end
-- A list in a box as wide as what's over it: its bar in the margin beside it, the thumb alone, no groove.
local function Scroll(parent)
	local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	local bar = scroll.ScrollBar
	if bar then
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 0, -16)
		bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 0, 16)
	end
	local before = bar and bar:GetNumChildren() or 0
	if ns.SkinScroll then ns.SkinScroll(scroll) end
	local groove = bar and select(before + 1, bar:GetChildren())
	if groove then groove:SetAlpha(0) end
	return scroll
end

-- The Why window, the log and the report alike: round corners, a title, an x. onClose: told when the x is clicked.
local function Shell(name, words, width, height, onClose)
	local window = CreateFrame("Frame", name, UIParent)
	window:SetSize(width, height)
	window:SetPoint("CENTER")
	window:SetFrameStrata("HIGH")
	window:SetToplevel(true)
	window:EnableMouse(true)
	-- (Dragged by any empty part of it, out of the way of what you're looking at.)
	window:SetMovable(true)
	window:RegisterForDrag("LeftButton")
	ns.CardBox(window, { 0.07, 0.07, 0.078, 0.97 }, { 0.34, 0.34, 0.36 }, 12)
	if ns.ApplyMenuSkin then window:HookScript("OnShow", function() ns.ApplyMenuSkin() end) end
	tinsert(UISpecialFrames, name) -- Escape closes it
	window.title = Text(window, "GameFontNormalLarge")
	window.title:SetPoint("TOPLEFT", 16, -17)
	window.title:SetPoint("TOPRIGHT", -44, -17)
	window.title:SetText(words)
	local function Close()
		if onClose then onClose() end
		window:Hide()
	end
	local close
	if ns.FlatStyle then
		close = ns.FlatStyle.Button(window, "x", nil, Close)
		close.text:SetFontObject("GameFontHighlightLarge")
		close:SetSize(28, 28)
		close:SetPoint("TOPRIGHT", -10, -11)
	else
		close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
		if ns.SkinClose then ns.SkinClose(close) end
		close:SetPoint("TOPRIGHT", -2, -2)
		close:SetScript("OnClick", Close)
	end
	window.close = close
	return window
end

-- The big words on top of the log and the report, a line under them, and a link under that when one is given.
-- Say(bad, big, small, page): bad: red; page: the settings page the link opens, nil: no link.
local function Top(panel, width, linkWords)
	local top = CreateFrame("Frame", nil, panel)
	top:SetPoint("TOPLEFT", 16, -52)
	top:SetWidth(width)
	local room = width - 4
	local big = Text(top, "GameFontHighlightLarge")
	big:SetPoint("TOPLEFT", 2, 0)
	big:SetHeight(BIG_H - 2)
	big:SetJustifyV("MIDDLE")
	local small = Text(top, "GameFontHighlightSmall")
	small:SetPoint("TOPLEFT", 2, -BIG_H)
	small:SetWordWrap(true)
	small:SetWidth(room)
	small:SetTextColor(GRAY[1], GRAY[2], GRAY[3])
	local link
	if linkWords then
		link = Link(top, linkWords .. " >", function() ns.OpenOptions(top.page) end)
		link:SetPoint("BOTTOMLEFT", 2, 12)
	end
	top.big, top.small, top.link = big, small, link
	function top.Say(bad, words, line, page)
		if top.words ~= words then
			top.words = words
			-- (As big as fits: an addon's long name, another language.)
			big:SetWidth(0)
			if big.SetTextScale then big:SetTextScale(1) end
			big:SetText(words)
			local wide = big:GetStringWidth()
			local scale = math.max(1, math.min(1.5, room / math.max(1, wide)))
			if big.SetTextScale then big:SetTextScale(scale) end
			-- (Too long even at its own size: on two lines, never cut off, qad31.)
			local long = wide > room
			big:SetWordWrap(long)
			if long then
				big:SetWidth(room)
				big:SetHeight(200) -- (room to wrap while it's measured)
			end
			top.tall = long and math.max(BIG_H, math.ceil(big:GetStringHeight()) + 8) or BIG_H
			big:SetHeight(top.tall - 2)
			small:SetPoint("TOPLEFT", 2, -top.tall)
		end
		big:SetTextColor(bad and RED[1] or 1, bad and RED[2] or 1, bad and RED[3] or 1)
		if top.line ~= line then
			top.line = line
			small:SetText(line)
		end
		top.page = page
		if link then link:SetShown(page ~= nil) end
		top:SetHeight(top.tall + small:GetStringHeight() + 14 + (page and 22 or 0))
	end
	return top
end
-- One of two or more soft chips side by side (UI/CardKit.lua draws it).
local function Chip(parent, words, click)
	local chip = CreateFrame("Button", nil, parent)
	chip.words = Text(chip, "GameFontHighlightSmall", "CENTER")
	chip.words:SetPoint("CENTER")
	chip.words:SetText(words)
	chip:SetSize(chip.words:GetStringWidth() + 22, 24)
	chip:SetScript("OnClick", click)
	ns.PaintSoftChip(chip, false)
	ns.SoftChipHover(chip)
	return chip
end
local function Hair(parent)
	local hair = parent:CreateTexture(nil, "ARTWORK")
	hair:SetColorTexture(1, 1, 1, 0.07)
	hair:SetHeight(1)
	hair:SetPoint("TOPLEFT", 10, 0)
	hair:SetPoint("TOPRIGHT", -10, 0)
	return hair
end
-- A link's words changed; most: as wide as it may get.
local function SetLink(link, words, most)
	if link.said == words then return end
	link.said = words
	link.text:SetWidth(0)
	link.text:SetText(words)
	local width = link.text:GetStringWidth()
	if most and width > most then
		width = most
		link.text:SetWidth(most)
	end
	link:SetWidth(width + 4)
end
-- (The log, UI/WhyChanges.lua, and the report, UI/WhyPanel.lua, draw with them.)
ns.whyDraw = { Text = Text, Flat = Flat, Hair = Hair, Link = Link, SetLink = SetLink, Switch = Switch, Scroll = Scroll,
	Shell = Shell, Top = Top, Chip = Chip, Dot = Dot }

-- The top --------------------------------------------------------------------------------------------

-- How many are showing and hidden and what you're doing; CineMode off: that, and why.
local function Say(view, tops)
	local up, down = 0, 0
	for _, item in ipairs(tops) do
		if item.entry and not IsAway(item.status) then
			if IsUp(item.status, item.entry) then up = up + 1 else down = down + 1 end
		end
	end
	view.upCount, view.downCount = up, down
	local calm = ns.CalmLeft()
	if ns.lastCinematic then
		view.sayBig:SetText(L["%d showing, %d hidden"]:format(up, down))
		view.sayBig:SetTextColor(1, 1, 1)
		view.saySmall:SetText(calm and L["Calm Timer, %.0f sec left"]:format(calm) or (ns.WhyNowWords():gsub("^%l", string.upper)))
	else
		view.sayBig:SetText(L["CineMode is off"])
		view.sayBig:SetTextColor(RED[1], RED[2], RED[3])
		view.saySmall:SetText((ns.CineOffReason()) or "")
	end
	-- (Two lines of why, in some languages: what's under it goes down with it.)
	local height = BIG_H + view.saySmall:GetStringHeight() + 18
	if view.topHeight ~= height then
		view.topHeight = height
		view.top:SetHeight(height)
	end
end

-- The list -------------------------------------------------------------------------------------------

local SIDES = { "up", "down" }
local Fill
local function Line(view, index)
	local line = view.lines[index]
	if line then return line end
	line = CreateFrame("Button", nil, view.list)
	line:SetHeight(LINE_H)
	line.back = Flat(line, 1, 0.82, 0, 0.07)
	line.hair = Hair(line)
	line.dot = Dot(line, 8)
	-- (Away: a ring, the dot with a hole of the box's own color.)
	line.hole = Dot(line, 5)
	line.hole:SetDrawLayer("ARTWORK", 2)
	line.hole:SetPoint("CENTER", line.dot)
	line.hole:SetVertexColor(C.RAISED[1], C.RAISED[2], C.RAISED[3])
	line.name = Text(line, "GameFontHighlight")
	line.chev = Text(line, "GameFontNormal", "RIGHT")
	line.chev:SetPoint("RIGHT", -12, 0)
	line.value = Text(line, "GameFontHighlightSmall", "RIGHT")
	line.value.cutByDesign = true -- (open, the line says it all)
	line.value:SetPoint("RIGHT", -28, 0)
	line.value:SetPoint("LEFT", line.name, "RIGHT", 12, 0)
	line:SetScript("OnEnter", function(self)
		view.over:SetParent(self)
		view.over:SetAllPoints(self)
		view.over:Show()
	end)
	line:SetScript("OnLeave", function() view.over:Hide() end)
	line:SetScript("OnClick", function(self)
		if self.group then
			local open = not self.isOpen
			view.group, view.side = open and self.group or nil, open and self.side or nil
			view.openKey, view.openParent = nil, nil
		elseif view.openKey ~= self.key then
			view.openKey, view.openParent = self.key, self.parentKey
			if not self.parentKey then view.parts = nil end
		else
			-- (A part closed: back to its frame, its parts still listed.)
			view.openKey, view.openParent = self.parentKey, nil
		end
		Fill(view)
	end)
	view.lines[index] = line
	return line
end
local function Heading(view, index)
	local heading = view.headings[index]
	if not heading then
		heading = Text(view.list, "GameFontNormalSmall")
		view.headings[index] = heading
	end
	return heading
end

-- An open line's reasons and what can be done about it: one for a frame, one for a part under it.
local function Detail(view, i)
	local detail = view.details[i]
	if detail then return detail end
	detail = CreateFrame("Frame", nil, view.list)
	Flat(detail, 1, 0.82, 0, 0.035)
	detail.lines = {}
	detail.rule = detail:CreateTexture(nil, "ARTWORK")
	detail.rule:SetColorTexture(1, 1, 1, 0.08)
	detail.rule:SetHeight(1)
	detail.always = Text(detail, "GameFontHighlight")
	detail.always:SetText(L["Always show"])
	detail.switch = Switch(detail, function()
		SetAlways(detail.item.key)
		Fill(view)
	end)
	detail.switch:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["Ticks Always for it, so it shows all through CineMode. Off puts it back as it was."], 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	detail.switch:SetScript("OnLeave", GameTooltip_Hide)
	detail.open = Link(detail, L["Settings"] .. " >", function(self)
		if self.page then W.OpenAtRow(detail.item, self.page, self.setting) end
	end)
	detail.changes = Link(detail, L["Log"] .. " >", function() view.Changes(detail.item) end)
	detail.partsLine = CreateFrame("Button", nil, detail)
	detail.partsLine:SetHeight(28)
	detail.partsLine.text = Text(detail.partsLine, "GameFontHighlight")
	detail.partsLine.text:SetPoint("LEFT")
	detail.partsLine.chev = Text(detail.partsLine, "GameFontNormal", "RIGHT")
	detail.partsLine.chev:SetPoint("RIGHT", -12, 0)
	detail.partsLine.count = Text(detail.partsLine, "GameFontHighlightSmall", "RIGHT")
	detail.partsLine.count:SetPoint("RIGHT", -28, 0)
	detail.partsLine.count:SetTextColor(GRAY[1], GRAY[2], GRAY[3])
	detail.partsLine:SetScript("OnClick", function()
		view.parts = not view.parts
		if not view.parts then view.openKey, view.openParent = detail.item.key, nil end -- (its own line: under More too, B218)
		Fill(view)
	end)
	view.details[i] = detail
	return detail
end
local function ReasonLine(view, detail, index)
	local line = detail.lines[index]
	if line then return line end
	line = CreateFrame("Button", nil, detail)
	line.dot = Dot(line, 6)
	line.dot:SetPoint("LEFT", line, "TOPLEFT", 3, -REASON_H / 2)
	line.text = Text(line, "GameFontHighlightSmall")
	line.text:SetWordWrap(true)
	line.text:SetPoint("TOPLEFT", 16, -6)
	line:SetScript("OnEnter", function(self)
		if self.page or self.more then self.text:SetTextColor(1, 0.82, 0) end
		if not self.said then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.said, 1, 1, 1, 1, true)
		if self.page then GameTooltip:AddLine(L["Settings: %s"]:format(why.Where(self.page)), 1, 0.82, 0, true) end
		GameTooltip:Show()
	end)
	line:SetScript("OnLeave", function(self)
		self.Paint()
		GameTooltip:Hide()
	end)
	function line.Paint()
		if line.state == "off" then line.text:SetTextColor(GRAY[1], GRAY[2], GRAY[3]) else line.text:SetTextColor(1, 1, 1) end
	end
	line:SetScript("OnClick", function(self)
		if self.more then
			view.restOf = detail.item.key
			Fill(view)
		elseif self.page then
			W.OpenAtRow(detail.item, self.page, self.setting)
		end
	end)
	detail.lines[index] = line
	return line
end
-- (Stops first, then the words in their order, then the rest as they came. "Nothing ticked" goes unsaid beside a word:
-- the gray dots say it. A plain sentence, no word of its own, is said whole; the others' is their tooltip.)
local function Ordered(item)
	local out, words, rest, worded = {}, {}, {}, false
	for _, reason in ipairs(item.reasons) do
		if reason.word and reason.at ~= 9 then worded = true end
	end
	for _, reason in ipairs(item.reasons) do
		if reason.word then
			words[#words + 1] = reason
		elseif reason.state ~= "off" then
			-- (aside: the report's, a guess at what may be the case.)
			if not (reason.plain and worded or reason.aside) then out[#out + 1] = reason end
		else
			rest[#rest + 1] = reason
		end
	end
	table.sort(words, function(a, b) return a.at < b.at end)
	for _, reason in ipairs(words) do out[#out + 1] = reason end
	return out, rest
end
ns.whyDraw.Ordered = Ordered -- (Inspect's card)
local function FillDetail(view, detail, item, x, width)
	detail.item = item
	local y, count = 2, 0
	local room = width - x - 12
	local function Reason(state, text, page, setting, said)
		count = count + 1
		local line = ReasonLine(view, detail, count)
		line.state, line.page, line.setting, line.said, line.more = state, page, setting, said or page and text or nil, nil
		line.text:SetWidth(room - 16)
		line.text:SetText(text)
		line.Paint()
		local dot = state == "on" and GREEN or state == "block" and RED or DOT_DOWN
		line.dot:SetVertexColor(dot[1], dot[2], dot[3])
		local height = math.max(REASON_H, line.text:GetStringHeight() + 12)
		line:SetSize(room, height)
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", x, -y)
		line:Show()
		y = y + height
	end
	local fight = view.fights[item.key]
	if fight then Reason("block", FightWords(fight)) end
	local main, rest = Ordered(item)
	for _, reason in ipairs(main) do
		Reason(reason.state, reason.word or reason.text, reason.page, reason.setting, reason.word and reason.text)
	end
	if #rest <= REST_SHOWN or #main == 0 or view.restOf == item.key then
		for _, reason in ipairs(rest) do Reason("off", reason.text, reason.page, reason.setting) end
	else
		Reason("off", L["%d more"]:format(#rest), nil, nil)
		detail.lines[count].more = true
	end
	for i = count + 1, #detail.lines do detail.lines[i]:Hide() end

	local function Rule()
		detail.rule:ClearAllPoints()
		detail.rule:SetPoint("TOPLEFT", x, -(y + 3))
		detail.rule:SetPoint("RIGHT", -12, 0)
		y = y + 4
	end
	Rule()
	local can = CanAlways(item)
	detail.always:SetShown(can)
	detail.switch:SetShown(can)
	if can then
		detail.always:SetPoint("TOPLEFT", x, -(y + 10))
		detail.switch:SetPoint("TOPRIGHT", -12, -(y + 8))
		ns.PaintSwitchLook(detail.switch, TurnedOn(item.key) ~= nil)
		y = y + 32
	end
	-- (A frame's or its part's own row; else the page of what's doing it now, else the item's own.)
	-- (A Recent line is no frame: with no page of its own it has no link.)
	detail.open.page = not item.rowId and item.main and item.main.page or item.settingsPage
		or item.section ~= "recent" and why.FramePage(item.key) or nil
	detail.open.setting = item.rowId or item.main and item.main.page == detail.open.page and item.main.setting or nil
	detail.open:SetShown(detail.open.page ~= nil)
	detail.open:SetPoint("TOPLEFT", x, -(y + 3))
	detail.changes:SetPoint("LEFT", detail.open, "RIGHT", 18, 0)
	detail.changes:SetShown(item.entry ~= nil)
	y = y + 28
	local parts = item.parts and #item.parts or 0
	local lister = detail.partsLine
	lister:SetShown(parts > 0)
	if parts > 0 then
		lister:SetPoint("TOPLEFT", x, -y)
		lister:SetPoint("RIGHT")
		lister.text:SetText(L["Parts"])
		lister.count:SetText(parts)
		lister.chev:SetText(view.parts and "v" or ">")
		y = y + 28
	end
	detail:SetHeight(y + 2)
	return y + 2
end

-- The other lists: every provider's (ns.WhyProvider: Cameras, Cards, Visions...), then Recent. Each { id, label, items, says }.
local function Refresh(other)
	other.items = other.provider and W.ProviderTops(other.provider) or W.RecentTops()
	local on, count, ready = {}, 0, 0
	for _, item in ipairs(other.items) do
		item.rowKind = "feature"
		for _, part in ipairs(item.parts or {}) do part.rowKind = "feature" end
		-- (The camera and the card playing: by what they are, not "Camera now".)
		if item.status == "ready" and item.key ~= "cam:still" then ready = ready + 1 end
		if item.status == "on" then
			count = count + 1
			on[#on + 1] = (item.key == "cam:now" or item.key == "card:now") and item.right or item.title
		end
	end
	if other.id == "recent" then
		local last = other.items[1]
		other.says = last and last.title .. ", " .. last.right or L["Nothing yet"]
	else
		other.says = count > 2 and L["%d on"]:format(count) or count > 0 and table.concat(on, ns.ShowRow.DOT)
			or ready > 0 and L["%d ready"]:format(ready) or L["None on now"]
	end
	other.dot = other.id == "recent" and "down" or count > 0 and "up" or ready > 0 and "ready" or "down"
end
local function Others(view, everything)
	local others = view.others
	if not others then
		others = {}
		for _, provider in ipairs(W.providers) do
			others[#others + 1] = { id = provider.id, label = provider.label, provider = provider }
		end
		others[#others + 1] = { id = "recent", label = "Recent" }
		view.others, everything = others, true
	end
	view.turn = (view.turn or 0) % #others + 1
	for i, other in ipairs(others) do
		if everything or i == view.turn or view.group == other.id then Refresh(other) end
	end
	return others
end

-- The list laid out: line after line, in boxes.
function Fill(view, everything)
	if not (ns.WhyPageOn() and ns.Flag(view.host:IsVisible())) then return end
	local width, words = view.listWidth, view.search
	local searching = words ~= ""
	local openTop = view.openParent or view.openKey
	local tops = W.InterfaceTops(not searching and function(key) return key == openTop end or nil)
	local others = Others(view, everything)
	view.fightList, view.fights = ns.ChangesLately()
	wipe(view.byKey)
	for _, item in ipairs(tops) do view.byKey[item.key] = item end
	view.openTop = view.byKey[openTop] and openTop or nil
	-- (An open frame stays in the list it was opened in till it's shut: Always show would move it from under the mouse.)
	if view.pinned ~= view.openTop then
		local item = view.byKey[view.openTop]
		view.pinned, view.pinnedUp = view.openTop, item ~= nil and IsUp(item.status, item.entry)
	end
	ns.PaintSwitchLook(view.cine, ns.IsCineModeOn())
	Say(view, tops)

	local y, lines, headings, boxes, details = 0, 0, 0, 0, 0
	local boxTop, fresh, inSide = 0, true, nil
	view.openedAt, view.groupAt = nil, nil
	local function Row(indent, name, value, dot, open)
		lines = lines + 1
		local line = Line(view, lines)
		line.key, line.parentKey, line.group, line.side, line.isOpen, line.inSide = nil, nil, nil, nil, open, inSide
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", view.list, "TOPLEFT", 0, -y)
		line:SetWidth(width)
		line.back:SetShown(open)
		line.hair:SetShown(not fresh)
		fresh = false
		local x = 12 + indent
		line.dot:SetShown(dot ~= nil)
		line.hole:SetShown(dot == "away")
		if dot then
			local color = dot == "up" and GREEN or dot == "ready" and DOT_READY or dot == "bad" and RED or DOT_DOWN
			line.dot:SetVertexColor(color[1], color[2], color[3])
			line.dot:SetPoint("LEFT", x, 0)
			x = x + 16
		end
		line.name:ClearAllPoints()
		line.name:SetPoint("LEFT", x, 0)
		line.name:SetText(name)
		-- (A name too long for its half, as in some languages: cut, the value keeps the rest.)
		line.name:SetWidth(0)
		if line.name:GetStringWidth() > width - x - 60 then line.name:SetWidth(width - x - 60) end
		line.value:SetText(value)
		local color = dot == "bad" and RED or GRAY
		line.value:SetTextColor(color[1], color[2], color[3])
		line.chev:SetText(open and "v" or ">")
		line:Show()
		y = y + LINE_H
		return line
	end
	local function EndBox(edge)
		if y == boxTop then return end
		boxes = boxes + 1
		local box = view.boxes[boxes]
		if not box then
			box = CreateFrame("Frame", nil, view.list)
			box:SetFrameLevel(view.list:GetFrameLevel())
			view.boxes[boxes] = box
		end
		edge = edge or C.EDGE
		if box.edgeOf ~= edge then
			box.edgeOf = edge
			ns.CardBox(box, C.RAISED, edge)
		end
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", view.list, "TOPLEFT", 0, -boxTop)
		box:SetSize(width, y - boxTop)
		box:Show()
		y = y + BOX_GAP
		boxTop, fresh = y, true
	end
	local function Item(item, indent)
		local open = item.key == view.openKey or not item.parent and item.key == view.openParent
		if item.key == view.openKey then view.openedAt = y end
		local dot = view.fights[item.key] and "bad" or IsUp(item.status, item.entry) and "up" or item.status == "ready" and "ready" or IsAway(item.status) and "away" or "down"
		-- (Found by the search: a part with its frame's name, so three health bars are told apart.)
		local name = searching and item.parent and item.parent.title .. ns.ShowRow.DOT .. item.title or item.title
		local line = Row(indent, name, open and "" or Answer(view, item), dot, open)
		line.key, line.parentKey = item.key, item.parent and item.parent.key
		if not open then return end
		details = details + 1
		local detail = Detail(view, details)
		detail:ClearAllPoints()
		detail:SetPoint("TOPLEFT", view.list, "TOPLEFT", 0, -y)
		detail:SetWidth(width)
		y = y + FillDetail(view, detail, item, 12 + indent + 16, width)
		detail:Show()
		if item.key == view.openKey then view.detail = detail end
		if item.parts and (view.parts or view.openParent == item.key) then
			view.parts = true
			for _, part in ipairs(item.parts) do Item(part, indent + 14) end
		end
	end
	local function Head(label, x, top, height)
		headings = headings + 1
		local heading = Heading(view, headings)
		heading:ClearAllPoints()
		heading:SetPoint("TOPLEFT", view.list, "TOPLEFT", x or 28, -(y + (top or 9)))
		heading:SetText(label)
		heading:Show()
		y = y + (height or HEAD_H)
		fresh = true
	end
	-- (Over a box.)
	local function Title(label)
		Head(label, 2, 2, TITLE_H)
		boxTop = y
	end

	view.detail = view.noDetail
	if searching then
		local want = words:lower()
		local function Found(items)
			for _, item in ipairs(items) do
				if W.Matches(item, want, "all") then
					Item(item, 0)
				else
					for _, part in ipairs(item.parts or {}) do
						if W.Matches(part, want, "all") then Item(part, 0) end
					end
				end
			end
		end
		Found(tops)
		for _, other in ipairs(others) do Found(other.items) end
		EndBox()
	else
		-- A fight, over all: only while there's one.
		-- (A part's: its frame's line, which says it unless it has a fight of its own. A frame once. B219.)
		local fought, met, drawn, left = {}, {}, 0, 0
		for _, fight in ipairs(view.fightList) do
			local item = view.byKey[fight.key] or WholeOf(tops, fight.key)
			if item and not met[item.key] then
				met[item.key] = true
				view.fights[item.key] = view.fights[item.key] or fight
				if drawn < FIGHTS_SHOWN then
					drawn, fought[item.key] = drawn + 1, true
					Item(item, 0)
				else
					left = left + 1
				end
			end
		end
		if left > 0 then Row(0, L["%d more"]:format(left), "", nil, false).group = "recent" end
		EndBox(RED)
		-- The frames showing, then the hidden: a line a page of the Interface area, or the frame itself when it's the
		-- only one. A page with some of each has a line in both.
		local sides, totals = { up = {}, down = {} }, {}
		for _, item in ipairs(tops) do
			local id = GroupOf(item)
			if not IsAway(item.status) then totals[id] = (totals[id] or 0) + 1 end
			if not fought[item.key] then
				local up = IsUp(item.status, item.entry)
				if item.key == view.pinned then up = view.pinnedUp end
				local groups = sides[up and "up" or "down"]
				groups[id] = groups[id] or {}
				table.insert(groups[id], item)
			end
		end
		for _, side in ipairs(SIDES) do
			local groups = sides[side]
			inSide = side -- (which list a line is in: the checks)
			if next(groups) then Title(side == "up" and L["Showing"] or ns.lastCinematic and L["Hidden"] or L["Not on screen"]) end
			for _, group in ipairs(GROUPS) do
				local id, items = group[1], groups[group[1]]
				if items and #items == 1 then
					Item(items[1], 0)
				elseif items then
					local open, away = view.group == id and view.side == side, true
					for _, item in ipairs(items) do
						if item.key == view.openTop then
							open, view.group, view.side = true, id, side
						end
						away = away and IsAway(item.status)
					end
					if open then view.groupAt = y end
					local line = Row(0, GroupLabel(id), Common(view, items, side == "up", totals[id]), side == "up" and "up" or away and "away" or "down", open)
					line.group, line.side = id, side
					if open then
						for _, item in ipairs(items) do Item(item, 14) end
					end
				end
			end
			EndBox()
		end
		inSide = nil
		Title(L["More"])
		for _, other in ipairs(others) do
			local open = view.group == other.id
			if open then view.groupAt = y end
			Row(0, L[other.label], other.says, other.dot, open).group = other.id
			if open then
				local section, several
				for _, item in ipairs(other.items) do several = several or item.section ~= other.items[1].section end
				for _, item in ipairs(other.items) do
					if several and item.section ~= section then Head(item.sectionLabel) end
					section = item.section
					Item(item, 14)
				end
			end
		end
		EndBox()
	end
	for i = lines + 1, #view.lines do view.lines[i]:Hide() end
	for i = headings + 1, #view.headings do view.headings[i]:Hide() end
	for i = boxes + 1, #view.boxes do view.boxes[i]:Hide() end
	for i = details + 1, #view.details do view.details[i]:Hide() end
	view.empty:SetShown(lines == 0)
	view.list:SetHeight(math.max(1, y))
end
ns.WhyFill = Fill

-- The view -------------------------------------------------------------------------------------------

-- Filling host. how: { pick = fn (hides what's in the way before Inspect starts), changes = fn(item) (the log on it),
-- cineAt = the window its CineMode switch goes on (nil: beside the count), extra = { words, fn }, one more link at the bottom }.
function ns.WhyMakeView(host, how)
	local view = { host = host, search = "", width = 1, listWidth = 1, lines = {}, headings = {}, boxes = {},
		details = {}, byKey = {}, fights = {}, fightList = {}, upCount = 0, downCount = 0, Changes = how.changes }
	view.noDetail = CreateFrame("Frame", nil, host)
	view.noDetail:Hide()
	view.detail = view.noDetail

	local top = CreateFrame("Frame", nil, host)
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	top:SetHeight(60)
	view.top = top
	view.sayBig = Text(top, "GameFontHighlightLarge")
	view.sayBig:SetPoint("TOPLEFT", 2, 0)
	view.sayBig:SetHeight(BIG_H - 2)
	view.sayBig:SetJustifyV("MIDDLE")
	if view.sayBig.SetTextScale then view.sayBig:SetTextScale(1.5) end
	view.saySmall = Text(top, "GameFontHighlightSmall")
	view.saySmall:SetPoint("TOPLEFT", 2, -BIG_H)
	view.saySmall:SetWordWrap(true)
	view.saySmall:SetTextColor(GRAY[1], GRAY[2], GRAY[3])

	-- CineMode's own switch: the window's by its title, the page's beside the count (its title has the page's).
	local cine = Switch(how.cineAt or top, function()
		Cinematic_ToggleCineMode()
		Fill(view)
	end)
	cine.words = Text(how.cineAt or top, "GameFontHighlightSmall", "RIGHT")
	cine.words:SetPoint("RIGHT", cine, "LEFT", -8, 0)
	cine.words:SetText("CineMode")
	if how.cineAt then cine:SetPoint("TOPRIGHT", how.cineAt, "TOPRIGHT", -46, -18) else cine:SetPoint("TOPRIGHT", -2, -6) end
	view.cine = cine

	local pick = CreateFrame("Button", nil, host)
	pick.words = Text(pick, "GameFontNormal", "CENTER")
	pick.words:SetPoint("CENTER")
	pick.words:SetText(L["Pick on screen"])
	pick:SetSize(pick.words:GetStringWidth() + 28, 28)
	pick:SetPoint("TOPRIGHT", top, "BOTTOMRIGHT", 0, 0)
	ns.CardBox(pick, C.RAISED, C.EDGE)
	pick:SetScript("OnEnter", function() ns.CardBox(pick, C.HOVER, C.PICK_EDGE) end)
	pick:SetScript("OnLeave", function() ns.CardBox(pick, C.RAISED, C.EDGE) end)
	pick:SetScript("OnClick", function()
		how.pick()
		if not ns.whyPicking then ns.ToggleInspect() end
	end)
	view.pick = pick

	local well = CreateFrame("Frame", nil, host)
	well:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, 0)
	well:SetPoint("BOTTOMRIGHT", pick, "BOTTOMLEFT", -8, 0)
	ns.CardBox(well, { 0.045, 0.045, 0.05 }, C.EDGE)
	local box = CreateFrame("EditBox", nil, well)
	box:SetPoint("TOPLEFT", 11, 0)
	box:SetPoint("BOTTOMRIGHT", -11, 0)
	box:SetFontObject("GameFontHighlight")
	box:SetAutoFocus(false)
	box.hint = Text(well, "GameFontDisable")
	box.hint:SetPoint("LEFT", 11, 0)
	box.hint:SetText(_G.SEARCH or L["Search"])
	box:SetScript("OnTextChanged", function(self)
		local text = self:GetText()
		text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
		self.hint:SetShown(text == "")
		if text == view.search then return end
		view.search = text
		if text ~= "" then view.openKey, view.openParent, view.parts = nil, nil, nil end
		view.scroll:SetVerticalScroll(0)
		Fill(view)
	end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	box.searchSkip = true
	view.box = box

	local report = Link(host, L["Copy report"], function() W.CopyReport(view) end)
	report:SetPoint("BOTTOMLEFT", 0, 0)
	local log = Link(host, L["Log"], function() how.log() end)
	log:SetPoint("LEFT", report, "RIGHT", 18, 0)
	if how.extra then Link(host, how.extra[1], how.extra[2]):SetPoint("LEFT", log, "RIGHT", 18, 0) end

	local scroll = Scroll(host)
	scroll:SetPoint("TOPLEFT", well, "BOTTOMLEFT", 0, -10)
	scroll:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, FOOT)
	view.scroll = scroll
	local list = CreateFrame("Frame", nil, scroll)
	list:SetSize(1, 1)
	scroll:SetScrollChild(list)
	view.list = list
	view.over = list:CreateTexture(nil, "BACKGROUND", nil, 1)
	view.over:SetColorTexture(1, 1, 1, 0.04)
	view.over:Hide()
	view.empty = Text(host, "GameFontDisable", "CENTER")
	view.empty:SetPoint("TOP", scroll, "TOP", 0, -20)
	view.empty:SetText(L["Not found. Try Pick on screen."])

	-- Opened at a row, wherever it is: its group with it, scrolled to.
	function view.Show(key, parent, group)
		view.search = ""
		box:SetText("")
		view.openKey, view.openParent, view.parts = key, parent, parent and true or nil
		-- (A frame's own group opens with it, in the list it's in: Fill.)
		view.group, view.side, view.pinned = group, nil, nil
		Fill(view)
		if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
		local most = math.max(0, (list:GetHeight() or 0) - (scroll:GetHeight() or 0))
		scroll:SetVerticalScroll(math.min(key and view.openedAt or view.groupAt or 0, most))
	end

	-- Its widths, as wide as host is (the page's grows with the settings window).
	local function Resize()
		local width = host:GetWidth()
		if not width or width <= 1 or width == view.width then return end
		view.width, view.listWidth = width, width
		list:SetWidth(view.listWidth)
		local room = width - (how.cineAt and 4 or 130) -- (the page's: the switch beside it)
		view.sayBig:SetWidth(room)
		view.saySmall:SetWidth(room)
	end
	host:HookScript("OnSizeChanged", function()
		Resize()
		Fill(view)
	end)
	local since = 0
	ns.SetOnUpdate(host, function(_, elapsed)
		since = since + elapsed
		if since > 0.5 then
			since = 0
			Fill(view)
		end
	end)
	host:HookScript("OnShow", function()
		-- (Filled at once, and again as soon as UpdateFrames has noted the rows.)
		since = 0.3
		Resize()
		Fill(view, true)
	end)
	host:HookScript("OnHide", function()
		view.over:Hide()
		-- (The other view, still open, looks at them again on its next fill.)
		why.LookAway()
	end)
	Resize()
	return view
end
