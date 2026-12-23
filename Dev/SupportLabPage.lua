-- Cinematic: the Support Lab part of the Addons hub (dev copy only), next to Scan
-- frames (Options.lua builds it: ns.BuildSupportLabPart). /cine debug supportlab opens it.
-- The mock: Tools/addon-support-2-mock.html. Seven screens in a line:
--   pick -> learning -> result -> ask, and test (the scoreboard) -> compare, proof.
-- No sentences on it: state shows in the controls, the mouse on a row says more
-- (its tooltip) and outlines its frame on the screen (RowPeek). Reads and drafts
-- only; the one write is Try, which turns the sure frames on as added frames and
-- Undo takes off.
-- Cost: nothing until opened; rows are a pool made once (no frames made past the
-- first fill); a Learn is one census, sliced.
local _, ns = ...
local SL = ns.SupportLab
local W, H = 640, 600
local ROW_H = 30
local VISIBLE = 13

local GOLD = { 1, 0.82, 0, 1 }
local CARD = { 0.14, 0.14, 0.13, 1 }
local OK, ASK, LEAVE, BAD = { 0.44, 0.81, 0.54 }, { 0.94, 0.66, 0.23 }, { 0.48, 0.48, 0.46 }, { 0.9, 0.39, 0.35 }

local panel, views, cur, pickMode = nil, {}, nil, "add"
local state = { addon = nil, draft = nil, cmp = nil, askIndex = 1, offset = 0 }

local function Round(frame, fill, edge, r)
	if ns.RoundBox then
		ns.RoundBox(frame, fill, edge or fill, r or 8)
	else
		local t = frame.bg or frame:CreateTexture(nil, "BACKGROUND")
		frame.bg = t
		t:SetAllPoints()
		t:SetColorTexture(fill[1], fill[2], fill[3], fill[4] or 1)
	end
end

local function Text(parent, template, text, point, x, y, justify, width)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
	fs:SetPoint(point or "TOPLEFT", parent, point or "TOPLEFT", x or 0, y or 0)
	if justify then fs:SetJustifyH(justify) end
	if width then fs:SetWidth(width) end
	if text then fs:SetText(text) end
	return fs
end

local function Button(parent, label, w, primary, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, 26)
	Round(b, primary and GOLD or { 0.08, 0.075, 0.06, 1 }, primary and GOLD or { 0.33, 0.31, 0.23, 1 }, 13)
	b.text = Text(b, "GameFontNormal", label, "CENTER", 0, 0, "CENTER")
	b.text:SetTextColor(primary and 0.14 or 1, primary and 0.11 or 0.82, primary and 0 or 0)
	b:SetScript("OnClick", onClick)
	function b:SetLabel(t) self.text:SetText(t) end
	return b
end

local function ShowView(name)
	cur = name
	for key, v in pairs(views) do v:SetShown(key == name) end
	if views[name] and views[name].Refresh then views[name].Refresh() end
	panel.back:SetShown(name ~= "pick")
end

-- Pooled list rows ----------------------------------------------------------
local function MakeList(parent, top, rows, build)
	local list = { rows = {} }
	for i = 1, rows do
		local row = CreateFrame("Button", nil, parent)
		row:SetSize(W - 40, ROW_H - 2)
		row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, top - (i - 1) * ROW_H)
		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		row.bg:SetColorTexture(1, 1, 1, 0.04)
		build(row)
		list.rows[i] = row
	end
	return list
end

local function Dot(row)
	row.dot = row:CreateTexture(nil, "OVERLAY")
	row.dot:SetSize(9, 9)
	row.dot:SetPoint("LEFT", row, "LEFT", 8, 0)
	row.dot:SetTexture("Interface\\Buttons\\WHITE8X8")
end

local function Paint(row, c)
	row.dot:SetVertexColor(c[1], c[2], c[3])
end

-- Screens ---------------------------------------------------------------------
local function BuildPick(v)
	Text(v, "GameFontNormalHuge", "Support Lab", "TOPLEFT", 0, -4)
	v.add = Button(v, "Add support", 100, true, function() pickMode = "add" v.Refresh() end)
	v.add:SetPoint("TOPRIGHT", v, "TOPRIGHT", -108, -4)
	v.test = Button(v, "Test", 90, false, function() pickMode = "test" v.Refresh() end)
	v.test:SetPoint("TOPRIGHT", v, "TOPRIGHT", -8, -4)
	v.list = MakeList(v, -48, VISIBLE, function(row)
		Dot(row)
		row.name = Text(row, "GameFontHighlight", nil, "LEFT", 26, 0, "LEFT", 220)
		row.note = Text(row, "GameFontNormalSmall", nil, "LEFT", 250, 0, "LEFT", 200)
		row.go = Text(row, "GameFontNormal", nil, "RIGHT", -10, 0, "RIGHT", 120)
		row:SetScript("OnClick", function(self)
			if not self.addon then return end
			state.addon = self.addon
			ShowView("learn")
		end)
		row:SetScript("OnEnter", function(self) self.bg:SetColorTexture(1, 1, 1, 0.1) end)
		row:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, 0.04) end)
	end)
	v:EnableMouseWheel(true)
	v:SetScript("OnMouseWheel", function(_, d) state.offset = math.max(0, state.offset - d) v.Refresh() end)
	v.all = Button(v, "Rebuild all", 160, true, function(self)
		local list = SL.RebuildList()
		local i = 0
		local function Step()
			i = i + 1
			if i > #list then self:SetLabel("Rebuild all") v.Refresh() return end
			self:SetLabel(("%d of %d"):format(i, #list))
			SL.Rebuild(list[i], function() C_Timer.After(0.2, Step) end)
		end
		Step()
	end)
	v.all:SetPoint("BOTTOM", v, "BOTTOM", 0, 4)
	function v.Refresh()
		v.all:SetShown(pickMode == "test")
		-- the picked mode is the gold one
		Round(v.add, pickMode == "add" and GOLD or { 0.08, 0.075, 0.06, 1 }, pickMode == "add" and GOLD or { 0.33, 0.31, 0.23, 1 }, 13)
		Round(v.test, pickMode == "test" and GOLD or { 0.08, 0.075, 0.06, 1 }, pickMode == "test" and GOLD or { 0.33, 0.31, 0.23, 1 }, 13)
		v.add.text:SetTextColor(pickMode == "add" and 0.14 or 1, pickMode == "add" and 0.11 or 0.82, pickMode == "add" and 0 or 0)
		v.test.text:SetTextColor(pickMode == "test" and 0.14 or 1, pickMode == "test" and 0.11 or 0.82, pickMode == "test" and 0 or 0)
		local list = {}
		for addon in pairs(ns.SUPPORTLAB_CODE or {}) do
			if ns.AddOnLoaded(addon) then
				local isSup = ns.IsSupportedAddon(addon)
				if (pickMode == "test") == isSup then list[#list + 1] = { addon = addon, sup = isSup } end
			end
		end
		table.sort(list, function(a, b) return a.addon:lower() < b.addon:lower() end)
		state.offset = math.min(state.offset, math.max(0, #list - VISIBLE))
		for i, row in ipairs(v.list.rows) do
			local item = list[i + state.offset]
			if item then
				row.addon = item.addon
				row.name:SetText(item.addon)
				local cmp = SL.compares and SL.compares[item.addon]
				row.note:SetText(item.sup and (cmp and (cmp.suite and "Needs a person" or (cmp.score or "?") .. "%") or "Supported") or "New")
				row.go:SetText(pickMode == "test" and "Rebuild" or "Learn")
				Paint(row, item.sup and OK or GOLD)
				row:Show()
			else
				row.addon = nil
				row:Hide()
			end
		end
		v.count = #list
	end
end

local function BuildLearn(v)
	v.name = Text(v, "GameFontNormalHuge", nil, "TOP", 0, -90, "CENTER", W - 40)
	v.status = Text(v, "GameFontHighlight", nil, "TOP", 0, -130, "CENTER", W - 40)
	v.bar = CreateFrame("StatusBar", nil, v)
	v.bar:SetSize(300, 8)
	v.bar:SetPoint("TOP", v, "TOP", 0, -160)
	v.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	v.bar:SetStatusBarColor(GOLD[1], GOLD[2], GOLD[3])
	v.bar:SetMinMaxValues(0, 8)
	v.chips = {}
	for i, clue in ipairs(SL.CLUES) do
		local chip = CreateFrame("Frame", nil, v)
		chip:SetSize(140, 54)
		chip:SetPoint("TOPLEFT", v, "TOPLEFT", 10 + ((i - 1) % 4) * 148, -220 - math.floor((i - 1) / 4) * 62)
		Round(chip, CARD, CARD, 10)
		chip.label = Text(chip, "GameFontHighlight", clue.label, "TOP", 0, -10, "CENTER", 130)
		chip.count = Text(chip, "GameFontNormalSmall", "", "BOTTOM", 0, 8, "CENTER", 130)
		chip:SetAlpha(0.5)
		v.chips[clue.key] = chip
	end
	function v.Refresh()
		v.name:SetText(state.addon or "")
		v.status:SetText("Reading")
		v.bar:SetValue(1)
		for _, chip in pairs(v.chips) do chip:SetAlpha(0.5) chip.count:SetText("") end
		state.draft, state.cmp = nil, nil
		local addon = state.addon
		if not addon then return end
		local function Done(draft, cmp, err)
			if cur ~= "learn" then return end
			if not draft then v.status:SetText("Not loaded: " .. tostring(err)) return end
			state.draft, state.cmp = draft, cmp
			local n = {}
			for _, c in ipairs(draft.frames) do
				for _, clue in ipairs(c.clues) do n[clue] = (n[clue] or 0) + 1 end
			end
			local code = ns.SUPPORTLAB_CODE and ns.SUPPORTLAB_CODE[addon]
			n.conflicts = code and #code.cvars or 0
			n.settings = #draft.traps
			for key, chip in pairs(v.chips) do
				chip:SetAlpha(1)
				chip.count:SetText(tostring(n[key] or 0))
			end
			v.bar:SetValue(8)
			v.status:SetText("Done")
			C_Timer.After(0.6, function()
				if cur == "learn" then ShowView(pickMode == "test" and "compare" or "result") end
			end)
		end
		if pickMode == "test" then SL.Rebuild(addon, Done) else SL.Learn(addon, function(d, e) Done(d, nil, e) end) end
	end
end

local function Refs(c) return c.rec and c.rec.frame and { c.rec.frame } or {} end

local function BuildResult(v)
	v.title = Text(v, "GameFontNormalHuge", nil, "TOPLEFT", 0, -4)
	v.sum = Text(v, "GameFontHighlight", nil, "TOPRIGHT", -4, -12, "RIGHT", 320)
	v.list = MakeList(v, -48, VISIBLE, function(row)
		Dot(row)
		row.name = Text(row, "GameFontHighlight", nil, "LEFT", 26, 0, "LEFT", 270)
		row.to = Text(row, "GameFontNormalSmall", nil, "LEFT", 300, 0, "LEFT", 120)
		row.clues = Text(row, "GameFontNormalSmall", nil, "RIGHT", -8, 0, "RIGHT", 200)
		row:SetScript("OnClick", function(self)
			if self.item and self.item.verdict == "ask" then state.askIndex = self.askAt ShowView("ask") end
		end)
		row:SetScript("OnEnter", function(self)
			self.bg:SetColorTexture(1, 1, 1, 0.1)
			if self.item then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(self.item.name)
				GameTooltip:AddLine(SL.Explain(self.item), 0.8, 0.8, 0.8, true)
				GameTooltip:Show()
			end
		end)
		row:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, 0.04) GameTooltip:Hide() end)
	end)
	for _, row in ipairs(v.list.rows) do
		ns.PeekRegisterRefs(row, function() return row.item and Refs(row.item) or {} end, "lab")
	end
	v.try = Button(v, "Try", 70, false, function(self)
		local d = state.draft
		if not d then return end
		if d.tried then SL.Undo(d) self:SetLabel("Try") else SL.Try(d) self:SetLabel("Undo") end
	end)
	v.try:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -150, 8)
	v.save = Button(v, "Add support", 130, true, function()
		if state.draft then SL.Save(state.draft) ShowView("proof") end
	end)
	v.save:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -8, 8)
	v:EnableMouseWheel(true)
	v:SetScript("OnMouseWheel", function(_, d) state.offset = math.max(0, state.offset - d) v.Refresh() end)
	function v.Refresh()
		local d = state.draft
		if not d then return end
		v.title:SetText(d.addon)
		v.try:SetLabel(d.tried and "Undo" or "Try")
		v.sum:SetText(("%d sure   %d ask   %d leave%s"):format(d.counts.sure, d.counts.ask, d.counts.leave,
			(d.counts.later or 0) > 0 and ("   (" .. d.counts.later .. " not seen yet)") or ""))
		state.offset = math.min(state.offset, math.max(0, #d.frames - VISIBLE))
		for i, row in ipairs(v.list.rows) do
			local c = d.frames[i + state.offset]
			if c then
				row.item = c
				row.askAt = i + state.offset
				row.name:SetText(c.name)
				row.to:SetText(c.verdict == "sure" and (c.row and ns.RowLabel(c.row) or "Own row") or c.verdict == "ask" and "Choose" or "Leave alone")
				row.clues:SetText(table.concat(c.clues, " "))
				Paint(row, c.verdict == "sure" and OK or c.verdict == "ask" and ASK or LEAVE)
				row:Show()
			else
				row.item = nil
				row:Hide()
			end
		end
		if d.traps[1] then v.sum:SetText(v.sum:GetText() .. "   " .. d.traps[1].text) end -- (the rest in the log)
	end
end

local function BuildAsk(v)
	v.card = CreateFrame("Frame", nil, v)
	v.card:SetSize(420, 330)
	v.card:SetPoint("TOP", v, "TOP", 0, -50)
	Round(v.card, CARD, { 0.29, 0.27, 0.21, 1 }, 16)
	v.head = Text(v.card, "GameFontNormalSmall", "On your screen now, in the gold box", "TOP", 0, -18, "CENTER", 400)
	v.frame = Text(v.card, "GameFontNormalLarge", nil, "TOP", 0, -42, "CENTER", 400)
	v.chips = Text(v.card, "GameFontHighlightSmall", nil, "TOP", 0, -76, "CENTER", 380)
	v.chips:SetSpacing(4)
	v.a1 = Button(v.card, "", 340, true, function() end)
	v.a1:SetPoint("BOTTOM", v.card, "BOTTOM", 0, 90)
	v.a2 = Button(v.card, "", 340, false, function() end)
	v.a2:SetPoint("BOTTOM", v.card, "BOTTOM", 0, 56)
	v.a3 = Button(v.card, "Leave alone", 340, false, function() end)
	v.a3:SetPoint("BOTTOM", v.card, "BOTTOM", 0, 22)
	local function Next()
		local d = state.draft
		for i = state.askIndex + 1, #d.frames do
			if d.frames[i].verdict == "ask" then state.askIndex = i ShowView("ask") return end
		end
		ShowView("result")
	end
	local function Answer(act, row) return function()
		SL.Answer(state.draft, state.cur.name, act, row)
		Next()
	end end
	function v.Refresh()
		local d = state.draft
		local c = d and d.frames[state.askIndex]
		if not c then ShowView("result") return end
		state.cur = c
		v.frame:SetText(c.name)
		v.chips:SetText(SL.Explain(c):gsub("; ", "\n"))
		-- the two best rows the clues named, else a plain handle
		local rows = {}
		for _, vote in pairs(c.votes) do
			if vote.row and ns.RowLabel(vote.row) then rows[vote.row] = true end
		end
		local list = {}
		for r in pairs(rows) do list[#list + 1] = r end
		table.sort(list)
		v.a1:SetLabel(list[1] and ns.RowLabel(list[1]) or "Its own row")
		v.a1:SetScript("OnClick", Answer("handle", list[1]))
		if list[2] then
			v.a2:SetLabel(ns.RowLabel(list[2]))
			v.a2:SetScript("OnClick", Answer("handle", list[2]))
			v.a2:Show()
		else
			v.a2:Hide()
		end
		v.a3:SetScript("OnClick", Answer("leave"))
		if c.rec and c.rec.frame then ns.PeekRegisterRefs(v.card, function() return { c.rec.frame } end, "lab") end
		v.head:SetText(("Question %d of %d"):format(1, state.draft.counts.ask))
	end
end

local function BuildCompare(v)
	v.title = Text(v, "GameFontNormalHuge", nil, "TOPLEFT", 0, -4)
	v.sum = Text(v, "GameFontHighlight", nil, "TOPRIGHT", -4, -12, "RIGHT", 380)
	v.list = MakeList(v, -48, VISIBLE, function(row)
		Dot(row)
		row.name = Text(row, "GameFontHighlight", nil, "LEFT", 26, 0, "LEFT", 270)
		row.kind = Text(row, "GameFontNormalSmall", nil, "LEFT", 300, 0, "LEFT", 70)
		row.note = Text(row, "GameFontNormalSmall", nil, "RIGHT", -8, 0, "RIGHT", 250)
	end)
	v:EnableMouseWheel(true)
	v:SetScript("OnMouseWheel", function(_, d) state.offset = math.max(0, state.offset - d) v.Refresh() end)
	v.pin = Button(v, "Save as gaps", 140, true, function()
		local cmp = state.cmp
		if not cmp then return end
		local db = _G.CinematicDB
		db.supportLabGaps = db.supportLabGaps or {}
		local lines = {}
		for _, l in ipairs(cmp.lines) do
			if l.kind ~= "same" then lines[#lines + 1] = ("%s|%s|%s|%s"):format(l.kind, l.name, tostring(l.hand), tostring(l.auto)) end
		end
		db.supportLabGaps[cmp.addon] = lines
	end)
	v.pin:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -8, 8)
	function v.Refresh()
		local c = state.cmp
		if not c then return end
		v.title:SetText(c.addon)
		v.sum:SetText(("%s   Same %d  Missed %d  Differs %d  Extra %d  Asked %d (%d right)"):format(c.suite and "Needs a person" or (c.score or "?") .. "%", c.same, c.missed, c.differs, c.extra, c.asked, c.right or 0))
		local colors = { same = OK, missed = BAD, differs = ASK, extra = GOLD, asked = ASK }
		local lines = {}
		for _, l in ipairs(c.lines) do if l.kind ~= "same" then lines[#lines + 1] = l end end
		state.offset = math.min(state.offset, math.max(0, #lines - VISIBLE))
		for i, row in ipairs(v.list.rows) do
			local l = lines[i + state.offset]
			if l then
				row.name:SetText(l.name)
				row.kind:SetText(l.kind:gsub("^%l", string.upper))
				row.note:SetText(l.note or "")
				Paint(row, colors[l.kind] or LEAVE)
				row:Show()
			else
				row:Hide()
			end
		end
	end
end

local function BuildProof(v)
	v.title = Text(v, "GameFontNormalHuge", nil, "TOPLEFT", 0, -4)
	v.text = Text(v, "GameFontHighlight", nil, "TOPLEFT", 0, -60, "LEFT", W - 60)
	v.text:SetSpacing(8)
	function v.Refresh()
		local d = state.draft
		v.title:SetText(d and d.addon or "")
		local proof = d and SL.ProofOf(d.addon)
		v.text:SetText("Draft saved\n" .. (proof and "Kit log: " .. proof.lines .. " lines" or "Kit not run yet: queue addonkit " .. (d and d.addon or "")) ..
			"\nWrite it: python -I Tools/supportlab/write.py " .. (d and d.addon or ""))
	end
end

-- The part ---------------------------------------------------------------------
-- parent: the Addons page's box; width: its column. The page calls Refresh() when
-- the part is shown (it returns the height used) and sets onResize.
function ns.BuildSupportLabPanel(parent, width)
	W, H = width, 500
	panel = CreateFrame("Frame", nil, parent)
	panel:SetSize(width, H)
	panel.back = Button(panel, "<", 30, false, function()
		if cur == "ask" then ShowView("result") else ShowView("pick") end
	end)
	panel.back:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 4, 4)
	local builders = { pick = BuildPick, learn = BuildLearn, result = BuildResult, ask = BuildAsk,
		compare = BuildCompare, proof = BuildProof }
	for name, build in pairs(builders) do
		local v = CreateFrame("Frame", nil, panel)
		v:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -4)
		v:SetSize(width, H - 8)
		v:Hide()
		views[name] = v
		build(v)
	end
	function panel.Refresh()
		ShowView(cur or "pick")
		return H + 8
	end
	return panel
end

-- Open the settings on the part; with an addon, learn it (or rebuild it, in Test mode) at once.
function SL.Open(addon)
	local function Go()
		if ns.ShowHubPage then ns.ShowHubPage("Addon Support Lab") end
		if panel then
			if addon then
				state.addon = addon
				ShowView("learn")
			else
				ShowView("pick")
			end
		end
	end
	if ns.OpenOptions then ns.OpenOptions("Advanced Frames") end
	C_Timer.After(0.3, Go)
end

function SL.State() return state, cur, panel end
function SL.SetMode(mode) pickMode = mode end
function SL.ShowView(name) if panel then ShowView(name) end end
