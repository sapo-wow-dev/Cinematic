-- Cinematic: Interface > Chat > Style, one page (the mock the user OK'd 2026-12-28, Tools/chat-style-mock.src.html), as
-- Tooltip Style's (Style/TooltipPage.lua). A chat window on top; under it the channel names, then the background, the
-- tabs and Text, which opens its own rows with Back. A choice pointed at shows on the window above.
-- What's drawn: Style/ChatStyle.lua (its sample there too, ns.MakeChatSample). The pieces: Style/RowKit.lua.
-- Cost: every view made the first time it's opened and kept; drawn on a change or a hover, nothing a frame.
local _, ns = ...
ns.Module("style", function()
local K = ns.RowKit
if not (K and ns.MakeChatSample) then return end
local L, Studio, C = ns.L, ns.Studio, ns.Studio.C
local LOOK, Same = ns.LOOK_C, K.Same
local WIDTH, HEAD, ROW_H = K.WIDTH, K.HEAD, K.ROW_H
local STAGE = 178 -- (taller than the other pages': a chat window and its tabs at their real size)
local PAGE = "Chat Style"
local OWN_TIP = L["Changed. Click for the usual."]

local P = { PAGE = PAGE, view = "home", pages = {} }
ns.chatPage = P

-- Settings ------------------------------------------------------------------------------------------------
local function DB() return ns.GetDB and ns.GetDB() or ns.db or {} end
local function Value(key)
	local value = DB()[key]
	if value == nil then value = ns.DEFAULTS[key] end
	return value
end
P.Value = Value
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
local function Usual(key) return Studio.ProfileDefault(key) end
local function Changed(keys)
	for _, key in ipairs(keys) do if not Same(Value(key), Usual(key)) then return true end end
	return false
end
-- One change: one Undo step, chat and the page drawn again (the Studio frame's refresh).
local function Write(words, keys, value)
	local list = {}
	for i, key in ipairs(keys) do
		local to = value
		if to == nil then to = Usual(key) end
		list[i] = { Raw(key), to }
	end
	Studio.Apply(Studio.frames.chat, L[PAGE] .. ns.DOT .. words, list)
	P.Draw()
end

-- Rows ----------------------------------------------------------------------------------------------------
local function Seg(k, l, options)
	return { t = "seg", k = k, l = l, options = function()
		local list = {}
		for i, option in ipairs(options) do list[i] = { option[1], L[option[2]] } end
		return list
	end }
end
local function NameIn(list, value)
	for _, option in ipairs(list) do
		local each = option.value
		if each == nil then each = option[1] end
		if each == value then return option.text or option[2] end
	end
	return tostring(value)
end
local TEXT = { "chatLookFont", "chatLookOutline", "chatLookShadow" }
local NAMES = { Seg("chatLookNames", "Channel names", { { "full", "Full" }, { "name", "Name" }, { "letter", "Letter" },
	{ "number", "Number" }, { "none", "None" } }) }
local REST = {
	Seg("chatLookBack", "Background", { { "game", "The game's" }, { "soft", "Soft" }, { "round", "Rounded" }, { "none", "None" } }),
	Seg("chatLookTabs", "Tabs", { { "game", "The game's" }, { "plain", "Plain" } }),
	{ t = "nav", to = "text", l = "Text", sum = function()
		return ns.CHAT_FONT_PICK and NameIn(ns.StyleFontChoices(), Value("chatLookFont")) or ""
	end },
}
local LETTERS = {
	{ t = "sel", k = "chatLookFont", l = "Font", options = function() return ns.StyleFontChoices() end,
		has = function() return ns.CHAT_FONT_PICK end },
	Seg("chatLookOutline", "Outline", { { 0, "None" }, { 1, "Thin" }, { 2, "Thick" } }),
	Seg("chatLookShadow", "Shadow", { { "on", "On" }, { "none", "Off" } }),
}
P.KEYS = { "chatLookNames", "chatLookBack", "chatLookTabs", TEXT[1], TEXT[2], TEXT[3] }

local api = { ownTip = OWN_TIP }
local function KeysOf(row) return row.t == "nav" and TEXT or { row.k } end
function api.Now(row) return row.k and Value(row.k) end
function api.Default(row) return Usual(row.k) end
function api.Pick(row, value, words)
	P.peek = nil
	Write(L[row.l] .. " > " .. (words or NameIn(row.options(), value)), { row.k }, value)
end
-- (A choice pointed at: the stage alone shows it.)
function api.Slid(row, value)
	P.peek = value ~= nil and { row.k, value } or nil
	P.DrawStage()
end
function api.Has(row) return not row.has or row.has() end
function api.Off() return false end
function api.Own(row) return Changed(KeysOf(row)) end
function api.Follow(row) Write(L[row.l] .. " > " .. L["Default"], KeysOf(row)) end
local RowBox = K.Rows(api)

-- The stage -------------------------------------------------------------------------------------------------
local function DrawStage()
	if not (P.stage and P.stage:IsVisible()) then return end
	-- (A look only pointed at: there while the sample's drawn, the setting put back at once.)
	local peek, was = P.peek, nil
	if peek then
		was = DB()[peek[1]]
		DB()[peek[1]] = peek[2]
	end
	local ok, err = pcall(P.sample.Dress, P.sample)
	if peek then DB()[peek[1]] = was end
	if not ok then error(err, 0) end
	local last = Studio.CanUndo()
	P.undo:SetShown(last ~= nil and last:find(L[PAGE] .. ns.DOT, 1, true) == 1)
end
P.DrawStage = DrawStage

-- Going round -----------------------------------------------------------------------------------------------
local KeysOn, KeysOff = function() end, function() end
function P.Go(view)
	C.CloseList()
	P.view, P.peek = view, nil
	if view == "home" then KeysOff() else KeysOn() end
	P.Draw()
end
P.Open = P.Go
function P.Home() P.Go("home") end
P.Back = P.Home

-- The pages under the stage ---------------------------------------------------------------------------------
-- (Each segment shows on the stage while it's pointed at, hooked as it's made.)
local function HookPeeks(box)
	for _, frame in ipairs(box.rows) do
		local row = frame.row
		for _, button in ipairs(frame.control.buttons or {}) do
			if not button.peeks then
				button.peeks = true
				button:HookScript("OnEnter", function(self)
					if self.value ~= nil then api.Slid(row, self.value) end
				end)
				button:HookScript("OnLeave", function() if P.peek then api.Slid(row, nil) end end)
			end
		end
	end
end
local function MakePage(view)
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	page.searchSkip = view ~= "home" -- (the stands say them: MakeStands)
	P.pages[view] = page
	if view == "home" then
		page.boxes = { RowBox(page, 0, NAMES), RowBox(page, ROW_H + K.GAP, REST, function(row) P.Open(row.to) end) }
	else
		page.head = K.Head(page, P.Back)
		page.boxes = { RowBox(page, HEAD, LETTERS) }
	end
	function page:Refresh()
		if self.head then self.head:Set(L["Text"]) end
		for _, box in ipairs(self.boxes) do
			box:Refresh()
			HookPeeks(box)
		end
	end
	return page
end
-- Everything again: the window, and the page that's up. Off, the page is grey.
function P.Draw()
	if not (P.under and P.under:IsVisible()) then return end
	local page = P.pages[P.view] or MakePage(P.view)
	for _, each in pairs(P.pages) do if each ~= page then each:Hide() end end
	page:Show()
	DrawStage()
	page:Refresh()
	local off = not ns.StyleOn("chatStyle", DB())
	P.note:SetShown(off)
	if off then P.undo:Hide() end
	P.under:SetAlpha(off and 0.4 or 1)
	P.shield:SetShown(off)
end

-- For the search: every setting, each opening its page and glowing on its row. One small frame each, made once.
local function Stand(view, row)
	local f = CreateFrame("Frame", nil, P.stands)
	f:SetAllPoints(P.stage)
	f.searchAlways = true
	f.searchLabel = (view == "text" and L["Text"] .. " > " or "") .. L[row.l]
	f.settingKey = row.k
	function f.openSection()
		if P.under:IsVisible() then P.Open(view) else P.next = view end
		for _, box in ipairs(P.pages[view] and P.pages[view].boxes or {}) do
			for _, frame in ipairs(box.rows) do if frame.row == row then f:SetAllPoints(frame) end end
		end
	end
end
local function MakeStands()
	P.stands = CreateFrame("Frame", nil, P.root)
	P.stands:SetAllPoints(P.stage)
	P.stands:EnableMouse(false)
	for _, each in ipairs({ { "home", NAMES }, { "home", REST }, { "text", LETTERS } }) do
		for _, row in ipairs(each[2]) do if row.k and api.Has(row) then Stand(each[1], row) end end
	end
end

-- The page itself -------------------------------------------------------------------------------------------
function ns.CreateChatStylePanel(kit)
	local canvas, content = kit.CreateScrollPage()
	canvas:Hide()
	P.canvas, P.content = canvas, content
	content.fitTail = 0
	local title = kit.Label(content, "GameFontNormalLarge", L[PAGE])
	local tabs = ns.PageTabs(content, ns.ShowInTabs("chat"), ns.ShowInIndex("chat", PAGE))
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title, L["How the chat windows look."])
	local switch = kit.PageSwitch(content, "chatStyle", L["Enable Page"],
		L["When on, chat looks the way this page sets it. When off, it uses the game's own look."], intro, function()
		ns.RefreshChatStyle()
		P.Draw()
	end)
	ns.MockPageHeader(content, PAGE, title, intro, switch)
	-- (Everything below is made the first time the page is needed: Options.lua's lazyPages.)
	local function MakeBody()
		local root = CreateFrame("Frame", nil, content)
		root:SetPoint("TOPLEFT", content.mockHead or tabs, "BOTTOMLEFT", 0, -15)
		root:SetSize(WIDTH, STAGE + K.GAP * 2 + ROW_H * 4 + 4)
		P.root = root
		local stage = CreateFrame("Button", nil, root)
		stage:SetPoint("TOPLEFT")
		stage:SetSize(WIDTH, STAGE)
		stage.zoomSkip = true
		if stage.SetClipsChildren then stage:SetClipsChildren(true) end
		ns.LookDStage(stage)
		stage:SetScript("OnClick", function() if P.view ~= "home" then P.Home() end end)
		P.stage = stage
		P.sample = ns.MakeChatSample(stage)
		P.sample:SetPoint("TOP", 0, -44)
		local over = CreateFrame("Frame", nil, stage)
		over:SetAllPoints()
		over:SetFrameLevel(stage:GetFrameLevel() + 60)
		P.undo = CreateFrame("Button", nil, over)
		P.undo.words = K.Text(P.undo, "GameFontHighlightSmall", L["Undo"], "LEFT", 0, LOOK.SOFT)
		P.undo:SetSize(P.undo.words:GetStringWidth() + 8, 22)
		P.undo:SetPoint("TOPLEFT", 14, -4)
		P.undo:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
		P.undo:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
		P.undo:SetScript("OnClick", function()
			Studio.Undo()
			P.Draw()
		end)
		P.note = K.Text(over, "GameFontHighlightSmall", L["Off"], "TOPLEFT", 14, { 1, 0.55, 0.3 })
		P.note:ClearAllPoints()
		P.note:SetPoint("TOPLEFT", 14, -9)
		P.note.searchSkip = true
		P.note:Hide()
		local under = CreateFrame("Frame", nil, root)
		under:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -K.GAP)
		under:SetPoint("BOTTOMRIGHT")
		P.under = under
		P.shield = CreateFrame("Button", nil, root)
		P.shield:SetAllPoints(under)
		P.shield:SetFrameLevel(under:GetFrameLevel() + 60)
		P.shield:Hide()
		-- Esc, heard only while Text is open, never in a fight.
		local keys = CreateFrame("Frame", nil, root)
		KeysOn, KeysOff = K.Keys(keys, function(key)
			if key ~= "ESCAPE" or P.view == "home" or C.ListShown() then return false end
			P.Back()
			return true
		end)
		keys:SetScript("OnEvent", function(_, event)
			if event == "PLAYER_REGEN_DISABLED" then KeysOff() elseif P.view ~= "home" then KeysOn() end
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
		-- What Reset page puts back: every setting on the page.
		for _, key in ipairs(P.KEYS) do kit.RecordKey(content, key) end
		kit.OnReset(content, function()
			ns.RefreshChatStyle()
			P.Draw()
		end)
		MakeStands()
		-- (With the page's controls too: a profile switched while it's open. A plain table: Refresh only.)
		kit.AddControl({ owner = stage, debugName = PAGE .. " page", Refresh = function()
			if stage:IsVisible() then P.Draw() end
		end })
		canvas:SetScript("OnShow", kit.PageShown(function()
			P.view, P.next = P.next or "home", nil
			kit.Refresh()
			C_Timer.After(0, function() P.Go(P.view) end)
		end, content))
	end
	ns.LazyPageBody(canvas, PAGE, MakeBody)
	kit.RegisterSubpage(canvas, PAGE, L[PAGE])
end
end) -- (ns.Module "style")
