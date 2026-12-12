-- The Style hub's Range Hint page (Range Hint Style, 2026-11-25): how the mark
-- under your character looks while your target is out of your spell's range
-- (Visions/RangeHint.lua). Which spell, and when it shows: the Interface hub's
-- Range Hint icon (its Show and Settings tabs; this page is its Style tab).
-- Plan: Tools/range-hint-style-plan.md. The look's defaults live in
-- Visions/RangeHint.lua, so the mark draws with Style left out. Page off: the
-- mark's first look (ns.StyleLook). Its look: the Style Studio's editor
-- (frame "range", Style/Studio/Frames/FloatingText.lua, 2026-11-25); its old
-- folder tabs' switches still read (ns.RangeStyleTabOn): one left off says so
-- on the editor's status line, with Turn on.
local _, ns = ...
local CreateFrame = ns.TimedFile("Style/RangeHintStyle.lua")
ns.Module("visions", function() -- (a Vision's look: with Visions loaded, Style or not. Fix card Tools/audits/2026-12-06-vision-looks-without-style.md)

-- Its text's font, outline and shadow can follow General's (StylePages.lua's
-- shared list): "general" picked, they're General's.
ns.SHARED_STYLE.rangeHintFont = { kind = "font", own = "game" }

local SAMPLE_SPELL = 116 -- Frostbolt, when you have no attack on your bars
local CYCLE, SHOWN = 4, 2.6 -- the preview's loop: seconds, and how long of it the mark's up

-- The preview: the Style pages' scene, a figure's two personal bars, and the
-- mark under them drawn by the mark's own code (ns.RangeHintDraw) in this
-- page's look, coming and going over and over with its own Motion.
local function MakePreview(parent, width)
	local L = ns.L
	local preview = CreateFrame("Frame", nil, parent)
	preview:SetSize(width, 170)
	ns.StyleScene(preview, 0.6)
	local caption = preview:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	caption:SetText(L["Preview"])
	caption:SetPoint("TOPLEFT", 6, -5)
	caption.searchSkip = true
	-- (Your personal bars, as in the game: the mark sits under them.)
	local bars = CreateFrame("Frame", nil, preview)
	bars:SetSize(110, 14)
	bars:SetPoint("CENTER", preview, "CENTER", 0, 30)
	local health = bars:CreateTexture(nil, "ARTWORK")
	health:SetColorTexture(0.1, 0.75, 0.15, 1)
	health:SetPoint("TOPLEFT")
	health:SetSize(110, 6)
	local mana = bars:CreateTexture(nil, "ARTWORK")
	mana:SetColorTexture(0.15, 0.35, 0.9, 1)
	mana:SetPoint("BOTTOMLEFT")
	mana:SetSize(110, 6)
	local holder = CreateFrame("Frame", nil, preview)
	holder:SetFrameLevel(preview:GetFrameLevel() + 5)
	local anchor = CreateFrame("Frame", nil, preview)
	anchor:SetSize(1, 1)
	anchor:SetPoint("TOP", bars, "BOTTOM", 0, -14)
	local parts = ns.RangeHintMakeParts(holder)
	preview.parts, preview.holder = parts, holder
	local function Spell()
		local spell = ns.RangeHint and ns.RangeHint.Chosen()
		return spell or SAMPLE_SPELL
	end
	function preview:Refresh()
		-- (Not drawn while hidden: the editor refreshes its preview as the page
		-- is built, and the spell asked then scanned your bars before they load.)
		if not self.cineShown then return end
		-- (The spell's icon while Spell icon is the look picked, else the mark.)
		ns.RangeHintDraw(parts, { spell = Spell(), why = "out of range" })
	end
	local look = ns.RangeHintLook
	local started, alpha, shownAt = GetTime(), 0, nil
	-- (Test, 2026-11-25: one cycle as the real mark runs it: Show after, then
	-- up till Hide after (else a few seconds), then gone; the loop after it.)
	local testAt
	function preview.TestCycle()
		testAt, alpha = GetTime(), 0
	end
	ns.SetOnUpdate(preview, function(_, elapsed)
		local now = GetTime()
		local t = (now - started) % CYCLE
		local up = t < SHOWN
		if testAt then
			local delay = tonumber(look.rangeHintDelay) or 0
			local hide = tonumber(look.rangeHintHideAfter) or 0
			local hold = hide > 0 and hide or SHOWN
			local held = now - testAt
			up = held >= delay and held < delay + hold
			preview.testing = true
			if held > delay + hold + (tonumber(look.rangeHintFadeOut) or 0) + 0.3 then
				testAt, preview.testing, started = nil, nil, now - SHOWN -- (the loop goes on from hidden)
			end
		end
		local wanted = up and 1 or 0
		if up and alpha == 0 then shownAt = now end
		if alpha ~= wanted then
			local time = tonumber(wanted > alpha and look.rangeHintFadeIn or look.rangeHintFadeOut) or 0
			local step = time > 0 and elapsed / time or 1
			alpha = wanted > alpha and math.min(wanted, alpha + step) or math.max(wanted, alpha - step)
		end
		local enter = look.rangeHintEnter
		holder:ClearAllPoints()
		holder:SetPoint("TOP", anchor, "TOP", 0, (enter == "rise" and up) and -(1 - alpha) * 8 or 0)
		holder:SetScale((enter == "grow" and up) and (0.8 + 0.2 * alpha) or 1)
		local pulse, mode = 1, look.rangeHintPulse
		if alpha == 1 and shownAt and (mode == "always" or (mode == "start" and now - shownAt < 3)) then
			pulse = 0.7 + 0.3 * (0.5 + 0.5 * math.cos((now - shownAt) * 2 * math.pi / 1.6))
		end
		holder:SetAlpha(alpha * (tonumber(look.rangeHintAlpha) or 1) * pulse)
	end)
	preview:SetScript("OnShow", function(self) self.cineShown = true self:Refresh() end)
	return preview
end
ns.MakeRangeHintStylePreview = MakePreview

-- Range Look Style opened with a look picked (its palette on Range Vision's
-- tabs): "chevron" or a look's name (rangeLookTrail, rangeLookRippleYou ...).
function ns.OpenRangeLookStyle(look)
	ns.rangeLookWanted = look or "spell"
	if ns.rangeLookPick and ns.PageMade and ns.PageMade("Range Hint Style") then ns.rangeLookPick(ns.rangeLookWanted) end
	if ns.OpenOptions then ns.OpenOptions("Range Hint Style") end
end

function ns.CreateRangeHintStylePanel(kit)
	local L = ns.L
	local canvas, content = kit.CreateScrollPage()
	-- (Range Look Style since 2026-12-02, the user: every look's own style on
	-- this page, picked here as a card's on Card Style; the chevron's is the
	-- first, Chevron (Chevron and name till 2026-12-03). The page id stays Range Hint Style.)
	local title = kit.Label(content, "GameFontNormalLarge", L["Range Look Style"])
	local tabs = ns.PageTabs(content, ns.RangeVisionTabs(), 2) -- (Range Vision's Look tab)
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title,
		L["How each of Range Vision's looks is drawn. Pick one below, or open it from its palette on Range Vision's tabs."])
	local preview
	local function Changed()
		if ns.RangeHintRefresh then ns.RangeHintRefresh() end
		if preview then preview:Refresh() end
	end
	local switch = kit.PageSwitch(content, "rangeHintStyle", L["Enable Page"],
		L["Turns this page's styles on or off. Off: each look as it first comes."], intro, Changed)
	ns.rangeHintStyleContent = content -- (for the tests: made at login, the rest below on first open)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, Tools/lazy-pages-plan.md. Not indented
	-- a step more, to keep the change small.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")

	-- The look picker: every look, the chevron first (Visions/RangeLooks.lua's,
	-- Style/Studio/Frames/RangeLooks.lua's editors).
	-- (The Mark gone from Under you 2026-12-05: the spell icon first; a
	-- "chevron" asked for, from older code, is it.)
	local picked = "spell"
	local Pick
	local pickRow = CreateFrame("Frame", nil, content)
	pickRow:SetSize(480, 52)
	local pickLabel = kit.Label(pickRow, "GameFontHighlight", L["Look"])
	pickLabel:SetPoint("TOPLEFT", pickRow, "TOPLEFT", 0, 0)
	-- (The mark, any shape, and the spell's icon: one name each with the Under
	-- you list. Both the mark's preview and editor, the editor's Shape or
	-- Icon rows by which, Style/Studio/Frames/FloatingText.lua.)
	-- (Each under its tab's name, a heading: Style/Studio/Frames/RangeLooks.lua.)
	local LIST = ns.RangeLookPickList and ns.RangeLookPickList()
		or { { value = "spell", text = L["Spell icon"] } }
	local picker = kit.Dropdown(pickRow, { get = function() return picked end, set = function(v) Pick(v) end }, LIST, 260)
	if picker then
		picker:SetPoint("TOPLEFT", pickLabel, "BOTTOMLEFT", 0, -6)
		kit.Tooltip(picker, L["The look whose style this page shows."])
		ns.rangeLookPicker = picker -- (the kit test: its menu opened, the tabs' headings in it)
		-- (The way back: Range Vision's page, where the looks are picked.)
		if ns.SettingsIcon then ns.SettingsIcon(pickRow, picker, "Range Vision", kit.Tooltip) end
	end
	stack:Add(pickRow, "label")

	preview = MakePreview(content, 480)
	stack:Add(preview, "label")
	ns.StylePopout(preview, kit.Tooltip) -- (StylePages.lua)
	kit.AddControl(preview)

	-- The look: the Style Studio's editor (Style/Studio/Frames/FloatingText.lua,
	-- frame "range"), 2026-11-25. Its Test plays one real cycle (Show after,
	-- Hide after too) on the preview and on your screen. Its folder tabs
	-- (Mark, Text, Background, Motion) are its parts now. (Its sound: removed
	-- 2026-11-25, the user.)
	local host = ns.StyleEditorPage(kit, content, stack, "range", { preview = preview, canvas = canvas })

	-- Every other look: its own preview (the walk in, drawn by the looks' own
	-- code) and its own editor, in the chevron's place, made the first time
	-- it's picked.
	local made = {}
	local function Made(look)
		if made[look] then return made[look] end
		local frameId = ns.RANGE_LOOK_FRAMES and ns.RANGE_LOOK_FRAMES[look]
		if not (frameId and ns.RangeLookPreview) then return nil end
		local box = CreateFrame("Frame", nil, content)
		box:SetSize(480, 1)
		-- (Under the Look picker, always shown: hung on the chevron's preview,
		-- hidden while another look's picked, the box lost its place when the
		-- page laid its hidden items out again (One edge flash's page empty,
		-- "no place yet", run qa675).)
		box:SetPoint("TOPLEFT", pickRow, "BOTTOMLEFT", 0, -8)
		local stage = ns.RangeLookPreview(box, 480, look)
		stage:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
		kit.AddControl(stage)
		local editor = ns.StyleEditorPage(kit, box, nil, frameId, { free = true, canvas = canvas, preview = stage })
		editor.holder:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -10)
		made[look] = { box = box, stage = stage, editor = editor }
		return made[look]
	end
	function Pick(look)
		picked = look or "spell"
		if picked == "chevron" then picked = "spell" end
		-- (Click's line and ring: one page since 2026-12-12.)
		if picked == "rangeLookClickLine" or picked == "rangeLookClickRing" then picked = "rangeLookClick" end
		local chevron = picked == "spell"
		preview:SetShown(chevron)
		host.holder:SetShown(chevron)
		for name, each in pairs(made) do each.box:SetShown(name == picked) end
		if not chevron then
			local each = Made(picked)
			if each then each.box:Show() else picked = "spell" Pick("spell") return end
		end
		local was = ns.rangeLookPicked
		ns.rangeLookPicked = picked
		-- (Mark and Spell icon: one editor, its rows by which, and one preview.)
		if chevron and was ~= picked then
			if host.Redraw then host:Redraw() end
			preview:Refresh()
		end
		if picker and picker.Refresh then picker:Refresh() end
		if kit.FitContentHeight then kit.FitContentHeight(content) end
	end
	-- Opens this page with a look picked (its palette on Range Vision's tabs).
	ns.rangeLookPick = Pick
	ns.rangeLookMade = function(look) return made[look] end

	-- (For the tests: a part picked (the old folder tabs' order: Mark, Text,
	-- Background, Motion), and the preview.)
	local PARTS = { "mark", "text", "back", "motion" }
	ns.RangeStyleOpenTab = function(i) if PARTS[i] then host:Pick(PARTS[i]) end end
	ns.rangeHintStylePreview = preview
	ns.rangeHintStyleHost = host

	canvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
		preview:Refresh()
		if ns.rangeLookWanted then -- (opened from a look's palette)
			local look = ns.rangeLookWanted
			ns.rangeLookWanted = nil
			Pick(look)
		end
	end, content))
	end
	ns.LazyPageBody(canvas, "Range Hint Style", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Range Hint Style", L["Range Look Style"])
end
end) -- (ns.Module "visions")
