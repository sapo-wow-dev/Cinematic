-- The Menu Lab: every settings page, and every folder tab on it, opened by the
-- addon's own code (ns.OpenOptions, the tab's own click) in a stand-in of the
-- game's settings window, on real layout (frames.lua). Each state is drawn
-- (F.Dump) and measured by the addon's own layout check
-- (ns.PageLayoutFindings, Style/PageShots.lua: what /cine debug pageshots
-- reports in game), so a page can be looked over and checked without the
-- game. Last, the new welcome window (its two pages). Writes JSON
-- for build.py --menu. From the repo root:
--
--   python -I Tools/offline/run.py Tools/style-lab/menu_dump.lua <client> <out.json> [state]
--
-- state: comma list, any of lang=deDE (the menu's language; lang=long: English
-- with every word 40% longer, for a fit check before translations), gamepad (the
-- gamepad UI on), list (just the pages' names, none opened), cine (CineMode on), only=<words> (pages whose name has them; a|b: any of them),
-- on=<key> (a saved setting turned on, a page's switch: on=cameraModes draws
-- Camera's General with its cameras, not its "is off" card; more than one:
-- on=a,on=b), off=<key> (one turned off, the same way: off=handlePlates,
-- off=namesAlone draws the Names page's line for names held back), card=<id>
-- (that card picked on Card Vision's tabs: card=sleepBag, whose Style tab has
-- rows of its own), tintnew (the Color tint page with "+ New tint" clicked: the "Make your own tint"
-- card drawn, 2026-12-18).
--
-- The window: SettingsPanel's frame from the game's own export (Forever,
-- Blizzard_SettingsPanel.xml): 920 x 724; its CategoryList 199 wide at 18,-76
-- down to 46 from the bottom; its Container 16 right of the list, 22 from the
-- right edge, so 665 x 601. Its art isn't ours: a plain stand-in.

local F = dofile("Tools/style-lab/frames.lua")
F.Utf8Watch()
local ToJson = dofile("Tools/style-lab/json.lua")
local client, outPath, stateArg = ...
client, outPath = client or "forever", outPath or "Tools/style-lab/out/menu.json"

local state = { lang = nil, gamepad = false, cine = false, only = nil, on = {}, off = {} }
for part in tostring(stateArg or ""):gmatch("[^,]+") do
	local key, value = part:match("^%s*(%w+)%s*=%s*(.-)%s*$")
	key = key or part:match("^%s*(%w+)%s*$")
	if key == "lang" then state.lang = value
	elseif key == "gamepad" then state.gamepad = true
	elseif key == "openhover" then state.openhover = true
	elseif key == "hovercards" then state.hovercards = value or "collapsed"
	elseif key == "cine" then state.cine = true
	elseif key == "tintnew" then state.tintnew = true
	elseif key == "only" then state.only = value and value:lower()
	elseif key == "list" then state.list = true
	elseif key == "card" then state.card = value
	elseif key == "on" and value then state.on[#state.on + 1] = value
	elseif key == "off" and value then state.off[#state.off + 1] = value
	end
end

-- only=a|b: pages whose words have any of them (build.py --menu-changed).
local MAX_STATES = 40 -- (a page's looks, as pageshots: tabs in tabs can run on)
local SETTLE = 0.6 -- (seconds of OnUpdates after a pick, as pageshots waits)
local timers = {} -- (C_Timer's: run when the lab flushes, not on their own)
local scrolls = {} -- (every scroll frame made: Flush fires their OnSizeChanged)
local panel, list, categories, current

-- The stand-in settings window, its left list and its page area.
local function MakeWindow()
	panel = CreateFrame("Frame", "SettingsPanel", UIParent)
	panel:SetSize(920, 724)
	panel:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	panel:SetFrameStrata("HIGH")
	local back = panel:CreateTexture(nil, "BACKGROUND", nil, -8)
	back:SetAllPoints()
	back:SetColorTexture(0.12, 0.12, 0.13, 0.8) -- (PANEL_BACKGROUND_COLOR, run q2479)
	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOP", panel, "TOP", 0, -6)
	title:SetText("Options")
	for i, name in ipairs({ "Game", "AddOns" }) do
		local tab = panel:CreateTexture(nil, "ARTWORK")
		tab:SetSize(90, 26)
		tab:SetPoint("TOPLEFT", panel, "TOPLEFT", 32 + (i - 1) * 95, -32)
		tab:SetColorTexture(i == 2 and 0.24 or 0.16, i == 2 and 0.2 or 0.16, i == 2 and 0.1 or 0.17, 1)
		local label = panel:CreateFontString(nil, "OVERLAY", i == 2 and "GameFontHighlight" or "GameFontNormal")
		label:SetPoint("CENTER", tab, "CENTER", 0, 0)
		label:SetText(name)
	end
	panel.CategoryList = CreateFrame("Frame", nil, panel)
	panel.CategoryList:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -76)
	panel.CategoryList:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 18, 46)
	panel.CategoryList:SetWidth(199)
	local listBack = panel.CategoryList:CreateTexture(nil, "BACKGROUND")
	listBack:SetAllPoints()
	listBack:SetColorTexture(0.06, 0.06, 0.07, 0.9)
	panel.Container = CreateFrame("Frame", nil, panel)
	panel.Container:SetPoint("TOPLEFT", panel.CategoryList, "TOPRIGHT", 16, 0)
	panel.Container:SetPoint("BOTTOMLEFT", panel.CategoryList, "BOTTOMRIGHT", 16, 1)
	panel.Container:SetPoint("RIGHT", panel, "RIGHT", -22, 0)
	panel.SettingsCanvas = CreateFrame("Frame", nil, panel.Container)
	panel.SettingsCanvas:SetAllPoints(panel.Container)
	panel.Container.SettingsCanvas = panel.SettingsCanvas
	panel:Hide()
	list = { lines = {} }
	-- (The game's window opening a page: the old one hidden, the new one in
	-- the Container, filling it, shown.)
	function panel.SelectCategory(_, category) if category then Settings.OpenToCategory(category) end end
	function panel.GetCategory(_, id)
		for _, each in ipairs(categories) do
			if each.id == id then return each end
		end
	end
	return panel
end

-- The category list the addon registers (Settings.Register*), and a
-- stand-in of OpenToCategory that shows its canvas.
local function MakeSettings(stub)
	categories = {}
	local Category = {}
	Category.__index = Category
	function Category:GetID() return self.id end
	function Category:GetName() return self.name end
	function Category:SetExpanded(on) self.expanded = on and true or false end
	function Category:IsExpanded() return self.expanded end
	function Category:GetParentCategory() return self.parent end
	function Category:HasSubcategories() return #self.subs > 0 end
	function Category:GetSubcategories() return self.subs end
	local function New(frame, name, parent)
		local category = setmetatable({ id = #categories + 1, frame = frame, name = name, parent = parent, subs = {},
			expanded = false }, Category)
		categories[#categories + 1] = category
		if parent then parent.subs[#parent.subs + 1] = category end
		return category
	end
	local settings = setmetatable({
		RegisterCanvasLayoutCategory = function(frame, name) return New(frame, name) end,
		RegisterCanvasLayoutSubcategory = function(parent, frame, name) return New(frame, name, parent) end,
		RegisterAddOnCategory = function() end,
		GetCategory = function(id)
			for _, each in ipairs(categories) do
				if each.id == id or each.name == id then return each end
			end
		end,
	}, { __index = function() return stub end })
	function settings.OpenToCategory(id)
		local category = type(id) == "table" and id or settings.GetCategory(id)
		if not category then return false end
		-- (As the game's SettingsPanel: ClearCurrentCategoryCanvas, the old
		-- page off the window (SetParent(nil), ClearAllPoints, Hide), then
		-- DisplayLayout, the new one on SettingsCanvas, filling it, shown,
		-- its OnRefresh. Blizzard_SettingsPanel.lua, Forever's export.)
		local frame = category.frame
		if current == frame then return true end
		if current then
			current:SetParent(nil)
			current:ClearAllPoints()
			current:Hide()
		end
		panel:Show()
		frame:SetParent(panel.SettingsCanvas)
		frame:ClearAllPoints()
		frame:SetAllPoints(panel.SettingsCanvas)
		current = frame
		list.selected = category
		frame:Show() -- (frames.lua fires its OnShow if it was hidden: a waiting page is made here)
		if frame.OnRefresh then pcall(frame.OnRefresh, frame) end
		return true
	end
	_G.Settings = settings
end

-- What frames.lua's real layout still lacks for the menu.
local function MoreLayout(w)
	local M = w.Methods
	-- (A scroll frame's child sits at its top left, as wide as it; its range
	-- what the child runs past it.)
	M.SetScrollChild = function(self, child)
		child:ClearAllPoints()
		child:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
		self._scrollChild = child
	end
	M.GetScrollChild = function(self) return rawget(self, "_scrollChild") end
	M.GetVerticalScrollRange = function(self)
		local child = rawget(self, "_scrollChild")
		if not child then return 0 end
		return math.max(0, (child:GetHeight() or 0) - (self:GetHeight() or 0))
	end
	M.SetVerticalScroll = function(self, value) self._scrollY = value end
	M.GetVerticalScroll = function(self) return rawget(self, "_scrollY") or 0 end
	M.DoesClipChildren = function(self) return rawget(self, "_clips") and true or false end
	-- Shown and hidden as the game's: a frame that comes into view fires
	-- OnShow, and so does every shown frame under it; one that goes out of
	-- view fires OnHide, and every shown frame under it. (frames.lua fires
	-- the frame's own OnShow only.)
	local function Fire(frame, script, depth)
		if depth > 0 and rawget(frame, "_shown") == false then return end
		local fn = frame._scripts and frame._scripts[script]
		if fn then
			local ok, err = pcall(fn, frame)
			if not ok then w.Warn(script .. ": " .. tostring(err)) end
		end
		for _, child in ipairs(frame._children or {}) do
			if child._scripts and depth < 60 then Fire(child, script, depth + 1) end
		end
	end
	local function ParentsShown(frame)
		local parent = rawget(frame, "_parent")
		return parent == nil or F.Visible(parent)
	end
	local debugShows = os.getenv("MENU_DEBUG")
	if os.getenv("MENU_PROBE") then
		local scale = M.SetScale
		M.SetScale = function(self, s)
			self._scaleTrace = debug.traceback("", 2):sub(1, 600)
			return scale(self, s)
		end
	end
	M.Show = function(self)
		local was = rawget(self, "_shown") ~= false
		self._shown = true
		if debugShows then self._showTrace = debug.traceback("", 2) end
		if not was and ParentsShown(self) then Fire(self, "OnShow", 0) end
	end
	M.Hide = function(self)
		local was = rawget(self, "_shown") ~= false
		self._shown = false
		if was and ParentsShown(self) then Fire(self, "OnHide", 0) end
	end
	M.SetShown = function(self, shown)
		if shown then self:Show() else self:Hide() end
	end
	-- (A scroll frame shows only its box, as the game's: the window drawn
	-- as it looks, the page cut at its bottom.)
	local create = _G.CreateFrame
	_G.CreateFrame = function(kind, ...)
		local frame = create(kind, ...)
		if kind == "ScrollFrame" then
			frame._clips = true
			scrolls[#scrolls + 1] = frame
		end
		return frame
	end
	-- (A click as the game's: OnClick, then PostClick.)
	M.Click = function(self, button)
		if rawget(self, "_disabled") then return end
		local fn = self._scripts and self._scripts.OnClick
		if fn then fn(self, button or "LeftButton", false) end
		local post = self._scripts and self._scripts.PostClick
		if post then post(self, button or "LeftButton", false) end
	end
	-- (Cut off, near enough the game's: one line of text wider than its
	-- room; wrapping text with a word wider than its room, or more lines
	-- than its height or SetMaxLines holds.)
	M.IsTruncated = function(self)
		local text = rawget(self, "_text")
		if self._kind ~= "FontString" or type(text) ~= "string" or text == "" then return false end
		local l, _, width = F.Rect(self)
		if not l or width <= 4 then return false end
		width = width / F.Scale(self)
		local full = self:GetStringWidth()
		if rawget(self, "_wrap") == false then return full > width + 1 end
		-- (Chinese, Japanese and Korean break between any two characters, as
		-- the game wraps them: each its own word here.)
		local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "  ")
			:gsub("[\227-\239][\128-\191][\128-\191]", " %0 ")
		for word in plain:gmatch("%S+") do
			rawset(self, "_text", word)
			local wide = self:GetStringWidth()
			rawset(self, "_text", text)
			if wide > width + 1 then return true end
		end
		local size = rawget(self, "_fontSize") or 12
		local lineH = size + (rawget(self, "_spacing") or 0) + 1
		local lines = math.ceil(self:GetStringHeight() / lineH - 0.01)
		local maxLines = rawget(self, "_maxLines")
		if maxLines and maxLines > 0 and lines > maxLines then return true end
		local own = rawget(self, "_h")
		return own and own > 0 and lines * lineH > own + lineH * 0.5 or false
	end
	-- (Timers wait for the lab's flush: a page's "after a moment" code runs
	-- as the game would run it, before the shot.)
	local function Handle(fn, every)
		local handle = { cancelled = false }
		function handle.Cancel() handle.cancelled = true end
		function handle.IsCancelled() return handle.cancelled end
		timers[#timers + 1] = { fn = fn, handle = handle, every = every }
		return handle
	end
	_G.C_Timer = {
		-- (MENU_DUMP_TIMERS: a caller's own timers on its pretend clock, Tools/offline/rehearse.lua.)
		After = function(delay, fn)
			local own = rawget(_G, "MENU_DUMP_TIMERS")
			if own then own(delay, fn) else Handle(fn) end
		end,
		NewTimer = function(delay, fn)
			local own = rawget(_G, "MENU_DUMP_TIMERS")
			if own then return own(delay, fn) end
			return Handle(fn)
		end,
		NewTicker = function(delay, fn, times)
			local own = rawget(_G, "MENU_DUMP_TIMERS")
			if own then return own(delay, fn, times or math.huge) end
			return Handle(fn, true)
		end,
	}
end

-- lang=long: English with every word of 3+ letters made 40% longer (about
-- German's length over English, its compounds too), cached so a key always
-- reads the same, for a fit check before the translations exist. Text with
-- the game's codes (|c, |T, paths) is left as it is.
local LONG = {}
local function Long(text)
	if LONG[text] then return LONG[text] end
	local out = text
	if not text:find("[|\\]") then
		out = text:gsub("%f[%a](%a%a%a+)", function(word) return word .. word:sub(1, math.ceil(#word * 0.4)) end)
	end
	LONG[text] = out
	return out
end
-- (The game's emotes, which Emote Vision's page lists: most of the client's own.)
local EMOTE_WORDS = "agree amaze angry apologize applaud bashful beckon beg belch bite bleed blink blood blow blush boggle bonk bored bounce bow "
	.. "brb brandish burp bye cackle calm cat catty charge cheer chicken chuckle clap cold comfort commend confused congratulate cough coverears "
	.. "cower crack cringe cringe crossarms cry cuddle curious curtsey dance ding disagree disappointed doubt drink drool duck eat excited eye "
	.. "facepalm faint fart fear fidget flee flex flirt flop follow frown gasp gaze giggle glare gloat glower golfclap goodluck greet grin groan "
	.. "grovel growl guffaw guilty hail happy headache healme hello helpme highfive holdhand hug hungry impatient incoming insult introduce jk "
	.. "joke kiss kneel knuckles laugh laydown lick listen lost love massage meow mercy moan mock moo mourn no nod nosepick object oom openfire "
	.. "panic pat peer pest pet pinch pity plead point poke ponder pounce pout praise pray promise proud pulse punch purr puzzle raise rasp ready "
	.. "regret revenge roar rofl rolleyes rude ruffle sad salute scared scoff scold scowl scratch search sexy shake shimmy shindig shiver shoo "
	.. "shout shrug shudder shy sigh signal silence sing sit slap sleep smack smile smirk snap snarl sneak sneeze snicker sniff snort snub "
	.. "soothe spit squeal stand stare stink stopattack surprised surrender suspicious talk talkex talkq tap taunt tease thank thirsty threaten "
	.. "tickle tired train truce twiddle veto victory violin volunteer warn wave welcome whine whistle wicked wink work yawn yes yw"
do
	local seen, n = {}, 0
	for word in EMOTE_WORDS:gmatch("%S+") do
		if not seen[word] then
			seen[word], n = true, n + 1
			_G["EMOTE" .. n .. "_TOKEN"], _G["EMOTE" .. n .. "_CMD1"] = word:upper(), "/" .. word
		end
	end
	-- (Those with a voice. Unset, it's the stand-in's one table for every name it hasn't.)
	_G.TextEmoteSpeechList = { "HELPME", "INCOMING", "CHARGE", "FLEE", "ATTACKTARGET", "OOM", "FOLLOW", "WAIT", "HEALME", "CHEER", "OPENFIRE",
		"RASP", "HELLO", "BYE", "NOD", "NO", "THANK", "WELCOME", "CONGRATULATE", "FLIRT", "JOKE", "TRAIN", "FORTHEALLIANCE", "FORTHEHORDE" }
end
-- (CINE_TOC: another .toc, a file left out while another session has it half done.)
local ns, wow = dofile("Tools/offline/load.lua")(client, os.getenv("CINE_TOC") or "CinematicDev.toc", function(w, addonNs)
	-- (MENU_DUMP_CLASS: played as that class, for the Hunter and Druid pages, only theirs. pageswitchline.lua.)
	local asClass = rawget(_G, "MENU_DUMP_CLASS")
	if asClass then UnitClass = function() return asClass:lower(), asClass end end -- luacheck: ignore 121
	if state.lang == "long" then
		-- (Locales.lua makes ns.L once: its English fallback made long as it's made.)
		setmetatable(addonNs, { __newindex = function(t, k, v)
			if k == "L" and type(v) == "table" then
				setmetatable(v, { __index = function(_, key)
					return type(key) == "string" and Long(key) or key
				end })
			end
			rawset(t, k, v)
		end })
	end
	F.Install(w)
	MoreLayout(w)
	rawset(_G, "CreateFontFamily", false)
	_G.GetBindingKey = function() return nil end
	-- (A screen pixel in the interface's units, a 1080-line screen's: the stand-in's nothing made a made-up unit
	-- frame's name row not a number, 2026-12-25. The rest of PixelUtil stays the stand-in's.)
	_G.PixelUtil = setmetatable({ GetPixelToUIUnitFactor = function() return 768 / 1080 end }, { __index = _G.PixelUtil })
	-- (Roll Vision's picture: each pick its own state, the stand-in's all one; and the game's quality colors.)
	Enum.EncounterLootDropRollState = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 } -- luacheck: ignore 122
	_G.ITEM_QUALITY_COLORS = { [2] = { r = 0.12, g = 1, b = 0, hex = "|cff1eff00" }, [3] = { r = 0, g = 0.44, b = 0.87, hex = "|cff0070dd" },
		[4] = { r = 0.64, g = 0.21, b = 0.93, hex = "|cffa335ee" }, [5] = { r = 1, g = 0.5, b = 0, hex = "|cffff8000" } }
	_G.C_Spell = _G.C_Spell or {}
	_G.C_Spell.GetSpellInfo = function() return { name = "Spell", iconID = 134400 } end
	_G.GetTime = function() return F.now or 0 end
	_G.ChatTypeInfo = { SAY = { r = 1, g = 1, b = 1 }, YELL = { r = 1, g = 0.25, b = 0.25 } }
	_G.GetGameTime = function() return 12, 0 end -- (noon: Time of Day's title compares the hour)
	_G.GetClockTime = _G.GetClockTime or function() return 12, 0 end -- (the tint's own clock: without it the tint pages draw nothing)
	_G.InputUtil = { IsGamepadUIEnabled = function() return state.gamepad end }
	_G.PANEL_BACKGROUND_COLOR = { GetRGB = function() return 0.12, 0.12, 0.13 end }
	-- (The Error Messages page (UI/ErrorText.lua) lists its errors only with the
	-- game's switch for them there: Forever's words for the common ones.)
	local errors = { "ERR_INV_FULL", "Inventory is full.", "ERR_SPELL_OUT_OF_RANGE", "Out of range.", "ERR_OUT_OF_RAGE", "Not enough rage",
		"ERR_OUT_OF_MANA", "Not enough mana", "ERR_OUT_OF_ENERGY", "Not enough energy", "ERR_SPELL_COOLDOWN", "Spell is not ready yet.",
		"ERR_ABILITY_COOLDOWN", "Ability is not ready yet.", "ERR_SPELL_FAILED_ANOTHER_IN_PROGRESS", "Another action is in progress",
		"ERR_GENERIC_NO_TARGET", "You have no target.", "ERR_BADATTACKFACING", "You are facing the wrong way!",
		"ERR_BADATTACKPOS", "You are too far away!", "ERR_NOT_WHILE_MOVING", "Can't do that while moving." }
	for i = 1, #errors, 2 do
		rawset(_G, errors[i], errors[i + 1])
		rawset(_G, "LE_GAME_" .. errors[i], i)
	end
	rawset(_G, "SPELL_FAILED_MOVING", "Can't do that while moving")
	rawset(_G, "SPELL_FAILED_UNIT_NOT_INFRONT", "Target needs to be in front of you.")
	rawset(_G, "SPELL_FAILED_LINE_OF_SIGHT", "Target not in line of sight")
	rawset(_G, "BLACK_LISTED_MESSAGE_TYPES", {})
	rawset(_G, "UIErrorsFrame", CreateFrame("Frame", "UIErrorsFrame", UIParent))
	rawset(_G.UIErrorsFrame, "SetMessageTypeEnabled", function() end)
	-- (Quality of Life loaded: a new install starts without it, and its views went unchecked. 2026-12-28. resetKept: still
	-- taken for a new install, Core.lua's ns.newInstall, or the pages opened with an old player's kept choices.)
	-- (MENU_DUMP_DB: a caller's saved settings in place of a new install's, Tools/offline/rehearse.lua.)
	rawset(_G, "CinematicDB", rawget(_G, "MENU_DUMP_DB") or { loadQoL = true, resetKept = true, language = state.lang and (state.lang == "long" and "enUS" or state.lang) or nil })
	MakeWindow()
	MakeSettings(w.Stub)
end)

-- Runs the timers waiting now, and those they start, a few rounds (a ticker:
-- once a round). Then OnUpdates for seconds under root.
local function Flush(root, seconds)
	-- (A scroll box's size comes from its anchors, never SetSize, so the
	-- stand-in never fired its OnSizeChanged: a page's content stayed 600
	-- wide, not the box's 639, and Style's nameplate pages' settings ran 33 px
	-- past a box that in game holds them, 2026-12-06. Fired as the game does,
	-- once its size is new.)
	for _, scroll in ipairs(scrolls) do
		local fn = scroll._scripts and scroll._scripts.OnSizeChanged
		local w, h = scroll:GetWidth(), scroll:GetHeight()
		if fn and w and w > 0 and w ~= rawget(scroll, "_firedW") then
			scroll._firedW = w
			local ok, err = pcall(fn, scroll, w, h)
			if not ok then wow.Warn("OnSizeChanged: " .. tostring(err)) end
		end
	end
	for _ = 1, 4 do
		if #timers == 0 then break end
		local now = timers
		timers = {}
		for _, timer in ipairs(now) do
			if not timer.handle.cancelled then
				local ok, err = pcall(timer.fn, timer.handle)
				if not ok then wow.Warn("timer: " .. tostring(err)) end
			end
		end
	end
	timers = {}
	if root and seconds then
		local step = 0.1
		local function Tick(frame)
			if rawget(frame, "_shown") == false then return end
			local fn = frame._scripts and frame._scripts.OnUpdate
			if fn then pcall(fn, frame, step) end
			for _, child in ipairs(frame._children or {}) do
				if child._scripts then Tick(child) end
			end
		end
		for _ = 1, math.floor(seconds / step) do
			F.now = (F.now or 0) + step
			Tick(root)
		end
	end
end

-- The left list as the game draws it: Cinematic and its lines, a line's
-- own lines shown while it's open (SetExpanded), the page shown lit.
local function DrawList()
	for _, line in ipairs(list.lines) do line:Hide() end
	local y, n = -6, 0
	local function Line(category, depth)
		n = n + 1
		local line = list.lines[n]
		if not line then
			line = CreateFrame("Frame", nil, panel.CategoryList)
			line:SetHeight(20)
			line.lit = line:CreateTexture(nil, "BACKGROUND")
			line.lit:SetAllPoints()
			line.lit:SetColorTexture(1, 0.82, 0, 0.18)
			line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			line.text:SetPoint("LEFT", line, "LEFT", 0, 0)
			line.text:SetPoint("RIGHT", line, "RIGHT", -4, 0)
			line.text:SetJustifyH("LEFT")
			line.text:SetWordWrap(false)
			list.lines[n] = line
		end
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", panel.CategoryList, "TOPLEFT", 6, y)
		line:SetPoint("RIGHT", panel.CategoryList, "RIGHT", -6, 0)
		line.text:ClearAllPoints()
		line.text:SetPoint("LEFT", line, "LEFT", 4 + depth * 12, 0)
		line.text:SetPoint("RIGHT", line, "RIGHT", -4, 0)
		local lit = list.selected == category
		line.lit:SetShown(lit)
		line.text:SetText((#category.subs > 0 and (category.expanded and "- " or "+ ") or "") .. tostring(category.name))
		if lit then line.text:SetTextColor(1, 1, 1, 1) else line.text:SetTextColor(1, 0.82, 0, 1) end
		line:Show()
		y = y - 20
		if category.expanded or depth == 0 then
			for _, sub in ipairs(category.subs) do Line(sub, depth + 1) end
		end
	end
	for _, category in ipairs(categories) do
		if not category.parent then Line(category, 0) end
	end
end

local function Text(region)
	local text = rawget(region, "_text") or (region.GetText and region:GetText())
	if type(text) == "string" and text ~= "" then
		return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " "):sub(1, 40))
	end
end

-- Drawn items' extent: a page's whole height, its scroll put aside.
local function Extent(items)
	local w, h = 0, 0
	for _, item in ipairs(items) do
		w, h = math.max(w, item.x + item.w), math.max(h, item.y + item.h)
	end
	return math.ceil(w) + 4, math.ceil(h) + 4
end

-- The "<page> is off" card shown over the page now (Options.lua's
-- CreateOffCard: its box, button and title), or nil.
local function OffCard()
	local function Find(frame, depth)
		if depth > 12 or not frame:IsVisible() then return end
		if rawget(frame, "box") and rawget(frame, "button") and rawget(frame, "title") then return frame end
		for _, child in ipairs({ frame:GetChildren() }) do
			local card = Find(child, depth + 1)
			if card then return card end
		end
	end
	return Find(panel, 0)
end

-- A page that's off shows only its card (2026-12-06: 177 of 242 looks were
-- just the card, nothing under it checked): its Turn on clicked, as a player
-- would, till the page shows. Every page drawn with its own switch on; the
-- run's saved settings are its own, thrown away after.
-- (The game's options the card turns on (Cooldown Manager, Personal Resource
-- Display, Damage Meter): kept, not the stand-in's every-CVar "0".)
local cvars, getCVar = {}, _G.GetCVar
-- (Coins as words: the stand-in gives a table. Card Vision's Last time card, its Gains.)
_G.GetCoinTextureString = function(money) return ("%dg"):format(math.floor(money / 10000)) end
_G.GetCoinText = function(money) return ("%dg %ds"):format(math.floor(money / 10000), math.floor(money / 100) % 100) end
_G.SetCVar = function(name, value) cvars[name] = value ~= nil and tostring(value) or nil end
_G.GetCVar = function(name) return cvars[name] or getCVar(name) end
-- (The card's Turn on asks first since 3cb5edac, 2026-12-18: accepted here, as a player's click on Accept,
-- or the three game-option pages stayed on their card and checked nothing.)
ns.AskGameSetting = function(_, apply) apply() end
-- (The stand-in's addon count is nil: the Profiler page, turned on, counts
-- the addons and threw. No addons in the lab: 0.)
for _, owner in ipairs({ _G.C_AddOns or {}, _G }) do
	local count = owner.GetNumAddOns
	if count then owner.GetNumAddOns = function() return tonumber(count()) or 0 end end
end
-- (A page off with its hub's General switch (its button hidden): the masters
-- over its switch turned on, Core.lua's MasterOf read from ns.MasterOff.)
local MasterOf
for i = 1, 20 do
	local name, value = debug.getupvalue(ns.MasterOff, i)
	if not name then break end
	if name == "MasterOf" then MasterOf = value end
end
local function Masters(card)
	local key = card.button.switch and card.button.switch.key
	local master, steps = key and MasterOf and MasterOf(key), 0
	while master and steps < 10 do
		if ns.db[master] == false then ns.db[master] = true end
		master, steps = MasterOf(master), steps + 1
	end
	if ns.PaintPageSwitches then pcall(ns.PaintPageSwitches) end
end
local function TurnOn()
	for _ = 1, 3 do
		local card = OffCard()
		if not card then return end
		if card.button:IsShown() then
			pcall(card.button.Click, card.button)
		else
			Masters(card)
		end
		Flush(panel, SETTLE)
	end
end

-- One state of a page: its findings, the window as shown (its top), and the
-- whole page down to its last row.
local function Look(page, path, entry)
	local canvas = page.canvas
	TurnOn()
	local findings = {}
	-- (Still off (its General page's switch off, a button that didn't take):
	-- said, so a look that checked nothing doesn't pass as clean.)
	local card = OffCard()
	if card then findings[#findings + 1] = "off: " .. (Text(card.title) or "?") end
	local ok, cut, over, past, under, covered, boxed, clash, empty, column = pcall(ns.PageLayoutFindings, canvas)
	if not ok then
		wow.Warn(("%s%s: layout check: %s"):format(page.key or "Cinematic", path ~= "" and (" > " .. path) or "",
			tostring(cut)))
	else
		for kind, found in pairs({ cut = cut, over = over, past = past, under = under, covered = covered,
			box = boxed or {}, clash = clash or {}, empty = empty or {}, column = column or {} }) do
			for _, line in ipairs(found) do findings[#findings + 1] = kind .. ": " .. line end
			if (found.total or 0) > #found then
				findings[#findings + 1] = ("%s: %d more"):format(kind, found.total - #found)
			end
		end
		table.sort(findings)
	end
	-- (MENU_PROBE=words: each shown text with those words, its box and why.)
	-- The Time of day page's "Now hh:mm" pill must stay under the Game time / My clock buttons (2026-12-18: it
	-- reached 5 px into them; the lab's clock read 12:00, left of the buttons, so the layout check never saw
	-- it). The pill's height above the bar doesn't depend on the time, only its side, so the check is the
	-- pill's top against the buttons' bottom, whatever the time.
	do
		local pill, chips
		local function FindNow(frame, depth)
			if depth > 40 or rawget(frame, "_shown") == false then return end
			for _, region in ipairs(frame._regions or {}) do
				local text = rawget(region, "_text")
				if type(text) == "string" and rawget(region, "_shown") ~= false then
					if text:match("^Now %d%d:%d%d$") then pill = rawget(region, "_parent") end
					if text == "Game time" or text == "My clock" then
						chips = chips or {}
						chips[#chips + 1] = { text, rawget(region, "_parent") }
					end
				end
			end
			for _, child in ipairs(frame._children or {}) do FindNow(child, depth + 1) end
		end
		FindNow(canvas, 0)
		if pill and chips then
			local _, pb, _, ph = F.Rect(pill)
			for _, chip in ipairs(chips) do
				local _, cb = F.Rect(chip[2])
				if pb and ph and cb and pb + ph > cb then
					findings[#findings + 1] = ("nowpill: the Now pill's top is %d px into the %s button"):format(
						pb + ph - cb, chip[1])
				end
			end
			table.sort(findings)
		end
	end
	-- A small rounded box's four edge lines (Style/StyleThemes.lua SmallBoxLines) must each have a size: the
	-- lab's empty PixelUtil once left them 0 high and nothing said so (2026-12-18, the Now pill had no top or
	-- bottom line in game and the checks passed). A line shown with no width or height, or fewer than four
	-- lines on a box dressed small, is a finding.
	do
		local empty, boxes = 0, 0
		local function Lines(frame, depth)
			if depth > 40 or rawget(frame, "_shown") == false then return end
			local slice = rawget(frame, "themeSlice")
			if slice and slice.lines then
				boxes = boxes + 1
				local bad
				if #slice.lines ~= 4 then bad = "has " .. #slice.lines .. " edge lines" end
				for i, line in ipairs(slice.lines) do
					if rawget(line, "_shown") ~= false then
						local _, _, w, h = F.Rect(line)
						if not (w and h and w > 0 and h > 0) then
							bad = ("its %s line has no size (%sx%s)"):format(({ "top", "bottom", "left", "right" })[i],
								tostring(w), tostring(h))
						end
					end
				end
				if bad then
					empty = empty + 1
					if empty <= 3 then findings[#findings + 1] = "edge: a small box " .. bad end
				end
			end
			for _, child in ipairs(frame._children or {}) do Lines(child, depth + 1) end
		end
		Lines(canvas, 0)
		if empty > 3 then findings[#findings + 1] = ("edge: %d more small boxes with a bad edge line"):format(empty - 3) end
		if empty > 0 then table.sort(findings) end
	end
	-- (Every shown text whole UTF-8: a name cut or cased by byte leaves half a letter, a box in the game, B134.)
	do
		local bad = 0
		local function Walk(frame, depth)
			if depth > 40 or rawget(frame, "_shown") == false then return end
			for _, region in ipairs(frame._regions or {}) do
				local text = rawget(region, "_text")
				if type(text) == "string" and rawget(region, "_shown") ~= false and ns.Utf8Broken(text) then
					bad = bad + 1
					if bad <= 3 then
						findings[#findings + 1] = ("utf8: a text with half a letter: %q"):format(text:sub(1, 40))
					end
				end
			end
			for _, child in ipairs(frame._children or {}) do Walk(child, depth + 1) end
		end
		Walk(canvas, 0)
		if bad > 3 then findings[#findings + 1] = ("utf8: %d more texts with half a letter"):format(bad - 3) end
		for _, note in ipairs(F.Utf8Calls()) do findings[#findings + 1] = "utf8: " .. note end
	end
	local probe = os.getenv("MENU_PROBE")
	if probe then
		local function Walk(frame, depth)
			if depth > 40 or rawget(frame, "_shown") == false then return end
			for _, region in ipairs(frame._regions or {}) do
				local text = rawget(region, "_text")
				if type(text) == "string" and text:find(probe, 1, true) and rawget(region, "_shown") ~= false then
					local l, b, w, h = F.Rect(region)
					print(("  probe %s: %q rect %s,%s %sx%s wrap %s own w %s h %s alpha %.2f trunc %s str %.0f"):format(
						path, text:sub(1, 30), tostring(l), tostring(b), tostring(w), tostring(h),
						tostring(rawget(region, "_wrap")), tostring(rawget(region, "_w")), tostring(rawget(region, "_h")),
						F.Alpha(region), tostring(region:IsTruncated()), region:GetStringWidth()))
					if rawget(region, "_scaleTrace") then print("    scaled by" .. region._scaleTrace) end
					local p, n = region, -1
					while p and n < 6 do
						local pl, pb, pw, ph = F.Rect(p)
						local points = {}
						for _, each in ipairs(rawget(p, "_points") or {}) do
							points[#points + 1] = ("%s>%s %s,%s"):format(each[1], each[3], tostring(each[4]), tostring(each[5]))
						end
						print(("    up %d: %s rect %s,%s %sx%s own %sx%s scale %s points %s"):format(n, p._kind,
							tostring(pl), tostring(pb), tostring(pw), tostring(ph), tostring(rawget(p, "_w")),
							tostring(rawget(p, "_h")), tostring(rawget(p, "_scale")), table.concat(points, "; ")))
						p, n = rawget(p, "_parent"), n + 1
					end
				end
			end
			for _, child in ipairs(frame._children or {}) do Walk(child, depth + 1) end
		end
		Walk(canvas, 0)
	end
	-- (MENU_DEBUG=1: the style previews shown, and what each hangs from.)
	if os.getenv("MENU_DEBUG") then
		local function Find(frame, depth)
			if depth > 30 or rawget(frame, "_shown") == false then return end
			if rawget(frame, "stackSpot") then
				local chain, p = {}, frame
				while p do
					chain[#chain + 1] = tostring(rawget(p, "pageName") or rawget(p, "_name") or p._kind)
					p = rawget(p, "_parent")
				end
				print(("  preview on %s%s: %s"):format(page.key or "Cinematic", path ~= "" and (" > " .. path) or "",
					table.concat(chain, " < ")))
			end
			for _, child in ipairs(frame._children or {}) do Find(child, depth + 1) end
		end
		Find(panel, 0)
		for _, child in ipairs(panel.Container._children) do
			if rawget(child, "_shown") ~= false then
				local names = {}
				for _, inner in ipairs(child._children) do
					if rawget(inner, "_shown") ~= false and rawget(inner, "pageName") then names[#names + 1] = inner.pageName end
				end
				print(("  shown in the window: %s (current %s) holding %s"):format(tostring(rawget(child, "pageName")),
					tostring(child == current), table.concat(names, ", ")))
				if child ~= current then print(tostring(rawget(child, "_showTrace")):sub(1, 900)) end
			end
		end
	end
	DrawList()
	local window = { items = nil }
	window.items, window.w, window.h = F.Dump(panel)
	-- (The whole page: what scrolls, drawn unclipped from its top.)
	local root = canvas.scroll and canvas.scroll:GetScrollChild() or canvas.content or canvas
	local full = { items = F.Dump(root) }
	full.w, full.h = Extent(full.items)
	full.w = math.max(full.w, 665)
	entry.states[#entry.states + 1] = { tabs = path ~= "" and path or nil, findings = findings, window = window,
		full = full }
end

-- A state of the page, then (MENU_PARTS=1) each other part tab of a Style editor shown on it, Colors
-- and the rest, picked in turn and drawn as a state of their own (2026-12-17: the Colors table had
-- no look at all, the tabs in the editor weren't tabs to the lab). Opt-in: more states, more findings
-- to settle in the baselines.
local function LookParts(page, path, entry)
	Look(page, path, entry)
	if not os.getenv("MENU_PARTS") or not ns.StylePageHosts then return end
	for host in pairs(ns.StylePageHosts()) do
		local parts = host.body and host.body.parts
		if host:IsVisible() and parts and #parts > 1 then
			local was = host.partId or (host.body.part and host.body.part.id)
			local list = {}
			for _, p in ipairs(parts) do list[#list + 1] = p end
			for _, p in ipairs(list) do
				if p.id ~= was and #entry.states < MAX_STATES then
					local ok, err = pcall(host.Pick, host, p.id)
					if not ok then wow.Warn(("%s part %s: %s"):format(page.key or "Cinematic", tostring(p.id), tostring(err))) end
					Flush(panel, SETTLE)
					Look(page, (path ~= "" and (path .. " > ") or "") .. tostring(p.label), entry)
				end
			end
			if was then pcall(host.Pick, host, was) Flush(panel, SETTLE) end
		end
	end
end

-- Every tab row shown on the page, each tab in turn, and the rows a tab
-- brings up under it (tabs in tabs): Style/PageShots.lua's Explore, at once.
local function Explore(page, entry, visited, path)
	local canvas = page.canvas
	TurnOn() -- (its own rows and tabs up before its tab rows are read)
	local set
	for _, each in ipairs(ns.PageTabSets(canvas.content or canvas)) do
		if not visited[each] then set = each break end
	end
	if not set or #entry.states >= MAX_STATES then
		LookParts(page, path, entry)
		return
	end
	local inner = {}
	for k in pairs(visited) do inner[k] = true end
	inner[set] = true
	local was = set.picked or 1
	for i, tab in ipairs(set) do
		if #entry.states >= MAX_STATES then break end
		if tab:IsShown() then
			local ok, err = pcall(tab.Click, tab)
			if not ok then wow.Warn(("%s tab %d: %s"):format(page.key or "Cinematic", i, tostring(err))) end
			Flush(panel, SETTLE)
			if not canvas:IsVisible() then
				entry.left = (entry.left and entry.left .. ", " or "") .. (Text(tab.label or tab) or ("tab " .. i))
				pcall(ns.OpenOptions, page.key)
				Flush(panel, SETTLE)
				-- (Nothing looked at on the page yet: it is, as it opens again.)
				if #entry.states == 0 and canvas:IsVisible() then LookParts(page, path, entry) end
				break
			end
			local name = Text(tab.label or tab) or ("tab " .. i)
			Explore(page, entry, inner, path ~= "" and (path .. " > " .. name) or name)
		end
	end
	if set[was] and canvas:IsVisible() then
		pcall(set[was].Click, set[was])
		Flush(panel, SETTLE)
	end
end

-- Range Vision's page (Visions/RangePage.lua): home, each place's tabs with the looks whose controls differ and their Fine
-- tuning; several icons picked, alike and mixed. A full place: six rows, a long name picked, a druid's worth of attacks (22 on
-- their bars, run q11e9).
local function RangeViews(page, entry)
	local R = ns.rangePage
	if not R then entry.error = "no page test" return end
	local db, was, choices = ns.GetDB(), {}, ns.RangePressChoices
	for key, value in pairs(db) do if type(value) ~= "table" then was[key] = value end end
	db.handleRangeHint = true
	-- (A bar of attacks, as env's in Tools/offline/rangevisionenv.lua.)
	local BAR = { { 116, "Frostbolt", 30, "Spell_Frost_FrostBolt02" }, { 133, "Fireball", 35, "Spell_Fire_FlameBolt" },
		{ 2136, "Fire Blast", 20, "Spell_Fire_Fireball" }, { 2948, "Scorch", 30, "Spell_Fire_SoulBurn" },
		{ 5143, "Arcane Missiles", 40, "Spell_Nature_StarFall" }, { 11366, "Pyroblast", 35, "Spell_Fire_Fireball02" },
		{ 30455, "Ice Lance", 30, "Spell_Frost_FrostBlast" } }
	local byId = {}
	for _, spell in ipairs(BAR) do byId[spell[1]] = spell end
	local real = { GetActionInfo, C_Spell }
	_G.GetActionInfo = function(n) if BAR[n] then return "spell", BAR[n][1] end end
	_G.C_Spell = setmetatable({ GetSpellInfo = function(id) local spell = byId[id] return spell and { name = spell[2], maxRange = spell[3], minRange = 0 } end,
		GetSpellName = function(id) return byId[id] and byId[id][2] end, IsSpellHarmful = function(id) return byId[id] ~= nil end,
		IsSpellHelpful = function() return false end,
		GetSpellTexture = function(id) return byId[id] and "Interface\\Icons\\" .. byId[id][4] end }, { __index = real[2] })
	ns.RangeHintChoices("page")
	local function At(name)
		Flush(panel, SETTLE)
		Look(page, name, entry)
	end
	-- (Every tab the place has, and its look's Fine tuning.)
	local function Each(name)
		At(name)
		if R.tabs.list.frame:IsShown() then
			if R.fineLine:IsShown() then R.SetDeep(true) At(name .. ", Fine tuning") R.SetDeep(false) end
			R.SetTab("Spell")
			At(name .. ", Spell")
			if R.tabs.buttons.Position:IsShown() then R.SetTab("Position") At(name .. ", Position") end
			R.SetTab("Look")
		end
	end
	R.Go("home")
	At("Home")
	for _, each in ipairs({ { "You", "trail:chevrons", "out" }, { "You", "spell", "always" }, { "You", "march", "pressout" },
		{ "Plate", "brackets", "always" }, { "Plate", "yards", "out" }, { "Plate", "claws", "pressin" }, { "Frame", "portraitring", "always" },
		{ "Frame", "spell", "always", "right" }, { "Frame", "yards", "always", "left" }, { "Frame", "yards", "always", "below" },
		{ "Frame", "yards", "always", "above" }, { "Plate", "spell", "always", "left" }, { "Plate", "yards", "always", "below" },
		{ "Edge", "vignette", "out" }, { "Camera", "breathe", "out" }, { "Click", "tracer", "any" }, { "Click", "ring", "out" } }) do
		local type, look, when = each[1], each[2], each[3]
		db[ns.RANGE_ROW_CHOICE[type]], db["rangePlaceWhen" .. type] = look, when
		if when == "pressout" then
			ns.RangePressChoices = function()
				local list = {}
				for n = 1, 26 do list[n] = { id = 100 + n, name = "Mangle (Cat Form) " .. n, kind = n < 9 and "ranged" or "melee" } end
				return list
			end
		end
		if each[4] then db["rangeSpot" .. type] = each[4] end -- (its Position, its icon or distance there)
		R.Go(type)
		Each(type .. " " .. look .. (each[4] and " " .. each[4] or ""))
		-- (The Distance's own group: its More.)
		if look == "yards" and R.distance then
			R.SetDeep(true)
			At(type .. " yards" .. (each[4] and " " .. each[4] or "") .. ", More")
			R.SetDeep(false)
		end
		ns.RangePressChoices = choices
	end
	-- (A color for each range: three, the most, past them all, and Off beside another look.)
	if R.distance then
		db[ns.RANGE_ROW_CHOICE.Plate], db.rangePlaceWhenPlate = "yards", "always"
		db[ns.RangeDistance.Key("Plate")] = "-20:ffd100,-5:ff4533"
		R.Go("Plate")
		R.distance.Choose(2)
		R.stage.At(18, 1)
		At("Plate yards, three ranges")
		R.distance.plus:Click()
		R.distance.plus:Click()
		At("Plate yards, five ranges")
		R.distance.Choose(6)
		At("Plate yards, out of range picked")
		R.distance.SetWhen("arrive")
		At("Plate yards, another When")
		R.distance.SetWhen("off")
		At("Plate yards, off")
		db[ns.RANGE_ROW_CHOICE.Plate] = "spell"
	end
	db.rangeLookSelfHighlight = true
	R.Go("Self")
	Each("Self")
	db.rangeSoundIn, db.rangeSoundOut = 206593, 206823
	R.Go("Sound")
	At("Sound")
	db.rangeLookYou, db.rangePlaceWhenYou = "spell", "out"
	R.Go("You")
	for _ = 1, 3 do R.Add() end
	R.PickAll()
	Each("You, four icons")
	ns.SetRangeIconSetting({ "You2" }, "scale", 2, false)
	ns.SetRangeIconSetting({ "You2" }, "border", "mark", false)
	ns.SetRangeIconSetting({ "You2" }, "cooldown", true, false)
	db.rangePlaceWhenYou2 = "in"
	R.Pick("You3", true)
	R.Pick("You4", true)
	Each("You, two picked, mixed")
	db.rangeLookPlate = "spell"
	R.Go("Plate")
	for _ = 1, 5 do R.Add() end
	At("Plate, full, one picked")
	R.PickAll()
	Each("Plate, full")
	for key, value in pairs(db) do if type(value) ~= "table" and was[key] == nil then db[key] = nil end end
	for key, value in pairs(was) do db[key] = value end
	_G.GetActionInfo, _G.C_Spell = real[1], real[2]
	ns.RangeHintChoices("page")
	R.Go("home")
end

-- One window's own layout, the pages' check (ns.PageLayoutFindings), as findings.
local function WindowFindings(window, what)
	local findings = {}
	local done, cut, over, past, under, covered, boxed, clash, empty, column = pcall(ns.PageLayoutFindings, window)
	if not done then
		wow.Warn(what .. ": layout check: " .. tostring(cut))
		return findings
	end
	for kind, found in pairs({ cut = cut, over = over, past = past, under = under, covered = covered,
		box = boxed or {}, clash = clash or {}, empty = empty or {}, column = column or {} }) do
		for _, line in ipairs(found) do findings[#findings + 1] = kind .. ": " .. line end
		if (found.total or 0) > #found then
			findings[#findings + 1] = ("%s: %d more"):format(kind, found.total - #found)
		end
	end
	table.sort(findings)
	return findings
end

-- Emote Vision's other views (home's rows: CardRows): a moment's, with a card half full, full, its own settings, off,
-- searched; the looks, their More, and Classic (old)'s border.
local function EmoteViews(page, entry)
	local P = ns.cardPages and ns.cardPages[page.key]
	if not (P and P.Go) then entry.error = "no Emote Vision page" return end
	local db, was = ns.GetDB(), {}
	for key, value in pairs(db) do if type(value) ~= "table" then was[key] = value end end
	db.emoteVision, db.emoteStyle, db.styleGeneral = true, true, true
	local function At(name, view, id, more)
		P.Go(view, id, more)
		P.Finish()
		Flush(panel, SETTLE)
		Look(page, name, entry)
	end
	db.emoteVisionResEmotes = "THANK,KNEEL,CHEER"
	At("Moment Res", "moment", "Res")
	db.emoteVisionEmoteEmotes = "SAME,THANK,BOW,WAVE,CHEER,SALUTE"
	At("Moment Emote, full", "moment", "Emote")
	for _, id in ipairs({ "Buff", "Campfire", "CampBenefits" }) do
		if id ~= "CampBenefits" or ns.HasCampBenefits() then At("Moment " .. id, "moment", id) end
	end
	db.emoteVisionTrade = false
	At("Moment Trade, off", "moment", "Trade")
	P.Go("moment", "Res")
	P.search:SetText("qqqq")
	P.search:GetScript("OnTextChanged")(P.search)
	Flush(panel, SETTLE)
	Look(page, "Moment Res, no match", entry)
	db.emoteVisionLook = "quest"
	At("Look", "look")
	At("Look, More", "look", nil, true)
	db.emoteVisionLook, db.emoteBorder = "classic", "custom"
	At("Look, Classic (old), More", "look", nil, true)
	for key in pairs(db) do if type(db[key]) ~= "table" and was[key] == nil then db[key] = nil end end
	for key, value in pairs(was) do db[key] = value end
	P.Go("home")
end

-- Card Vision's other views (2026-12-26; home's groups: CardRows): a card of each kind, its Look and Sound open, + More, one
-- changed, one off, one whose own needs another that's off, its look held by Enable Style, Gains.
local function CardViews(page, entry)
	local P = ns.cardPages and ns.cardPages[page.key]
	if not (P and P.Go) then entry.error = "no Card Vision page" return end
	local db, was = ns.GetDB(), {}
	for key, value in pairs(db) do if type(value) ~= "table" then was[key] = value end end
	local function Shoot(name)
		Flush(panel, SETTLE)
		Look(page, name, entry)
	end
	local function At(name, view, id, more)
		P.Go(view, id, more)
		Shoot(name)
	end
	for _, id in ipairs({ "zone", "combatIn", "boss", "login", "duel", "departure", "questProgress", "sleepBag", "revived", "cleared", "death", "petAbility" }) do
		if ns.CARD_BY_ID[id] then At("Card " .. id, "card", id) end
	end
	At("Card zone, More", "card", "zone", true)
	At("Card combatIn, More", "card", "combatIn", true)
	At("Card revived, More", "card", "revived", true)
	if ns.CARD_BY_ID.sleepBag then At("Card sleepBag, More", "card", "sleepBag", true) end
	P.Go("card", "zone")
	P.Open(P.lookLine, true)
	Shoot("Card zone, Look")
	P.tiles.all = true
	P.Layout()
	Shoot("Card zone, every Look")
	P.tiles.all = nil
	P.Go("card", "combatIn")
	P.Open(P.soundLine, true)
	Shoot("Card combatIn, Sound")
	P.Go("card", "zone")
	P.PutSpot("third")
	db.cardSize_zone, db.cardHold_zone, db.cardOutline_zone, db.cardSmallColor_zone, db.cardPulse_zone, db.cardIconShow_zone = 60, 5, 2, "custom", 0.4, true
	At("Card zone, changed, More", "card", "zone", true)
	db[ns.CARD_BY_ID.zone.on] = false
	At("Card zone, off", "card", "zone")
	At("Card subzone, Zone off", "card", "subzone")
	db.styleGeneral, db.styleOffOld = false, true
	At("Card combatIn, look held", "card", "combatIn")
	db.gainsCard = true
	At("Gains", "gains")
	for key in pairs(db) do if type(db[key]) ~= "table" and was[key] == nil then db[key] = nil end end
	for key, value in pairs(was) do db[key] = value end
	P.Go("home")
end

-- Vitals Vision's rows (2026-12-24): each opened in turn, + More's too, a state each. (Its page test's own calls.)
local function VitalsRows(page, entry)
	local P = ns.VitalsVisionPageTest
	if not P then entry.error = "no page test" return end
	local function At(name, open, more, openMore)
		P.OpenMore(more, openMore)
		P.Open(open)
		Flush(panel, SETTLE)
		Look(page, name, entry)
	end
	for _, id in ipairs({ "theme", "health", "mana", "breath" }) do At("Row " .. id, id, false) end
	for _, id in ipairs({ "show", "calm", "speed", "hits", "manaEdges", "breathEdges" }) do At("More " .. id, nil, true, id) end
	At("Closed", nil, false)
end

-- Heal Vision's views (2026-12-25), and its home with everything out.
local function HealViews(page, entry)
	local P, db = ns.healVisionPage, ns.GetDB()
	if not P then entry.error = "no page test" return end
	local glow, own, plates = db.healVisionCritical, db.healVisionOwn_HEALER, db[ns.HEAL_VISION_TABS.PLATES]
	db.healVisionCritical, db.healVisionOwn_HEALER, db[ns.HEAL_VISION_TABS.PLATES] = true, true, true
	P.preview:Pause(true)
	P.preview:SetHealth(8, 0.2) -- (Thrall: the glow)
	for _, id in ipairs({ "home", "hidden", "frames", "plates", "platehidden" }) do
		P.OpenMore(id == "home")
		P.Show(id)
		Flush(panel, SETTLE)
		Look(page, id == "home" and "+ More" or id, entry)
	end
	db.healVisionCritical, db.healVisionOwn_HEALER, db[ns.HEAL_VISION_TABS.PLATES] = glow, own, plates
	P.OpenMore(false)
	P.Show("home")
end

-- Auto Cams' page (2026-12-25): its home, + More, every camera's page, the cozy one's lines and a trigger's open, adding one,
-- the order and the log.
local function AutoCamViews(page, entry)
	local A, db = ns.autoCams, ns.GetDB()
	if not A then entry.error = "no page test" return end
	local P = A.P
	local modes, auto = db.cameraModes, db.cameraAuto
	db.cameraModes, db.cameraAuto = true, true
	local function At(name)
		ns.lowHealthKit.Refresh()
		Flush(panel, SETTLE)
		Look(page, name, entry)
	end
	A.Show("home")
	At("Home")
	P.moreOpen = true
	P.Layout()
	At("Home > More")
	for _, id in ipairs({ "afk", "cozy", "vista", "flight", "walk", "quest", "chat", "u1" }) do
		if A.Model()[id] then
			A.Show("camera", id)
			At("Camera " .. id)
			if A.Moves[id] then
				P.Open(A.Moves[id], true)
				At("Camera " .. id .. " > Movement")
				P.Open(A.Moves[id], false)
			end
		end
	end
	A.Show("camera", "cozy")
	P.Open(A.Starts, true)
	At("Cozy > Starts when")
	P.Open(A.Lines.Campfire, true)
	At("Cozy > Campfire")
	local lib = A.AddKind("emote", "cozy")
	A.Show("camera", "cozy")
	P.Open(A.Starts, true)
	if A.Own[1] then P.Open(A.Own[1].line, true) end
	At("Cozy > a trigger of yours")
	A.Add(true)
	At("Cozy > Add a trigger")
	A.Add(false)
	for _, each in ipairs(A.Model().cozy) do if each.lib == lib then A.Remove(each) break end end
	A.Show("camera", "cozy")
	P.Open(A.Where, true)
	At("Cozy > Where")
	P.Open(A.Where, false)
	P.camMore = true
	P.Layout()
	At("Cozy > More")
	P.camMore = false
	A.Show("order")
	At("Which goes first")
	A.Show("log")
	At("What started lately")
	A.Show("home")
	db.cameraModes, db.cameraAuto = modes, auto
end

-- Death Vision's rows (2026-12-25), the same way; Banner with your own words, and + More.
local function DeathRows(page, entry)
	local P, db = ns.DeathVisionPageTest, ns.GetDB()
	if not P then entry.error = "no page test" return end
	local words, cards = db.deathBannerStyle, db.cards
	db.cards = true -- (off, the banner's row is dimmed)
	local function At(name, open, more)
		P.OpenMore(more)
		P.Open(open)
		Flush(panel, SETTLE)
		Look(page, name, entry)
	end
	for _, id in ipairs({ "dark", "camera", "banner", "where" }) do At("Row " .. id, id, false) end
	db.deathBannerStyle = "custom"
	At("Your words", "banner", false)
	db.deathBannerStyle = words
	At("More", nil, true)
	db.cards = cards
	At("Closed", nil, false)
end

-- The simple pages made of UI/CardKit.lua's lines (ns.cardPages): each line that opens, open; then the same with
-- every switch on (more shows then), and + More. The settings are put back after.
-- (P, before: one of a page's tabs, ControlTabs' below.)
local function CardRows(page, entry, P, before)
	P, before = P or ns.cardPages and ns.cardPages[page.key], before or ""
	if not P then return end
	local db, was = ns.GetDB(), {}
	for key, value in pairs(db) do if type(value) ~= "table" then was[key] = value end end
	local function Lines(name)
		for _, card in ipairs(P.cards) do
			for _, row in ipairs(card.lines) do
				-- (Card Vision's and any other page of views: the lines of the one that's up.)
				if row.sub and (row:IsShown() or card.more) and (page.key ~= "Card Vision" or card.frame:IsShown()) then
					P.Open(row, true)
					Flush(panel, SETTLE)
					Look(page, name .. row.label, entry)
					-- (A line that led to a view of the page's: its other views, then back.)
					local own = P.page
					if own and own.view and own.Go then
						for _, view in ipairs(own.views or {}) do
							own.Go(view)
							Flush(panel, SETTLE)
							Look(page, name .. row.label .. " > " .. view, entry)
						end
						own.Go(nil)
					end
					P.Open(row, false)
				end
			end
			if card.more then
				P.moreOpen = true
				P.Layout()
				Flush(panel, SETTLE)
				Look(page, name .. "More", entry)
				P.moreOpen = false
				P.Layout()
			end
		end
	end
	-- (Damage Vision's types: each picked, its own line open. Its picture held still.)
	if P.tiles and P.Pause then
		P.Pause(true)
		for _, tile in ipairs(P.tiles) do
			tile:GetScript("OnClick")(tile)
			P.Open(P.Own, true)
			Flush(panel, SETTLE)
			Look(page, "Type " .. tile.value, entry)
			P.Open(P.Own, false)
		end
		for key, value in pairs(was) do db[key] = value end
		P.Layout()
	end
	Lines(before)
	local function AllOn(list)
		for _, row in ipairs(list.lines) do
			if row.switch and not row.switch.On() and row.switch.settingKey ~= "letterboxLinked" then
				row.switch:GetScript("OnClick")(row.switch)
			end
			if row.sub then AllOn(row.sub) end
		end
	end
	for _, card in ipairs(P.cards) do AllOn(card) end
	db.letterboxLine, db.letterboxLinked = "custom", false
	Lines(before .. "All on > ")
	for key, value in pairs(db) do if type(value) ~= "table" and was[key] == nil then db[key] = nil end end
	for key, value in pairs(was) do db[key] = value end
	P.Layout()
end

-- Nameplates & Names (UI/ShowHeads.lua): each section unfolded (one at a time), each person's two answers open, one held off by
-- the game, the Distance line, each section's game box under + More.
local function HeadCells(page, entry)
	local P = ns.cardPages and ns.cardPages.Nameplates
	local people = P and P.page and P.page.persons
	if not people then entry.error = "no people" return end
	local function Show(name)
		P.Layout()
		ns.lowHealthKit.Refresh()
		Flush(panel, SETTLE)
		Look(page, name, entry)
	end
	for _, group in ipairs(P.page.groups) do
		if group.label then
			P.Fold(group, true)
			Show("Unfolded " .. group.key)
		end
	end
	for _, line in ipairs(people) do
		if line.person ~= "all" then
			for _, side in ipairs({ "plates", "names" }) do
				if line.cells[side] then
					P.OpenSide(line, side, true)
					Flush(panel, SETTLE)
					Look(page, ("Answer %s %s, %s"):format(line.group.key, line.label, side), entry)
				end
			end
		end
	end
	-- (A kind's own parts: Custom, one with a When of its own open under them.)
	do
		local db, key, part = ns.db, "plateOwnPartsEnemyNPCs", "plateAlwaysPartEnemyNPCsBuffs"
		local own, always = db[key], db[part]
		db[key], db[part] = true, false
		ns.BumpSettings()
		P.OpenSide(P.lineOf["plate:EnemyNPCs"] or P.lineOf.hostile, "plates", true)
		P.asked["plate:PartEnemyNPCsBuffs"], P.pick = true, "plate:PartEnemyNPCsBuffs"
		Show("Own parts")
		db[key], db[part] = own, always
		P.asked["plate:PartEnemyNPCsBuffs"], P.pick = nil, nil
		ns.BumpSettings()
	end
	P.cards[2].open = nil
	P.Fold(P.page.groups[1], false)
	-- (Your own name set to show and off in the game's options: its line, then its folded heading.)
	local follow, was = ns.follow, {}
	was.off, was.kind = follow.RowOff, ns.db.nameAlwaysSelf
	follow.RowOff = function(head, row) return head == "name" and row == "Self" end
	ns.db.nameAlwaysSelf = true
	Show("My name off in game, folded")
	P.OpenLine("self")
	Show("My name off in game")
	follow.RowOff, ns.db.nameAlwaysSelf = was.off, was.kind
	P.cards[2].open = nil
	P.Fold(P.page.groups[1], false)
	P.OpenLine("render")
	Show("Distance")
	P.Open(P.lineOf.render, false)
	for _, group in ipairs(P.page.groups) do
		for _, side in ipairs(group.label and { "plates", "names" } or {}) do
			P.OpenGame(side .. "|" .. group.key)
			Flush(panel, SETTLE)
			Look(page, ("Game options %s, %s"):format(group.key, side), entry)
		end
	end
	P.gameOpen = nil
	P.Layout()
end

-- Buffs & Debuffs' Buff running out (UI/ShowPages.lua), open, with buffs of yours on: as it starts, a buff of its list opened,
-- a group opened (one off, one not castable beside it), and open to add to.
local function BuffEndingViews(page, entry)
	local P, db, was = ns.showPages and ns.showPages[page.key], ns.db, {}
	local line = P and P.lineOf.buffending
	if not line then entry.error = "no Buff running out line" return end
	for _, key in ipairs({ "buffEnding", "buffEndingLongMinutes", "buffEndingAlways", "buffEndingNever", "buffEndingOwn", "buffEndingInFights", "buffEndingCastable", "handleBuffs",
		"showInBuffs" }) do
		was[key] = db[key]
	end
	local ByIndex, InFight = C_UnitAuras.GetAuraDataByIndex, UnitAffectingCombat
	local mine = { { "Mark of the Wild", 1800 }, { "Well Fed", 900 }, { "Thorns", 600 }, { "Blessing of Might", 300 }, { "Battle Shout", 120 },
		{ "Greater Blessing of Kings", 1800 }, { "Prayer of Shadow Protection", 1200 } }
	-- luacheck: push ignore 121 122
	UnitAffectingCombat = function() return false end
	C_UnitAuras.GetAuraDataByIndex = function(_, i, filter)
		local buff = filter == "HELPFUL" and mine[i]
		return buff and { auraInstanceID = i, name = buff[1], spellId = 900 + i, icon = 134400, duration = buff[2],
			expirationTime = GetTime() + buff[2], isHarmful = false } or nil
	end
	db.buffEnding, db.buffEndingLongMinutes, db.buffEndingAlways, db.buffEndingNever = true, 10, "", ""
	db.handleBuffs, db.showInBuffs = true, true
	ns.PaintHeaderSwitches()
	if line.list.open ~= line then P.OpenLine("buffending") end
	Flush(panel, 2) -- (your buffs are read once a second)
	P.kit.Refresh()
	Flush(panel, SETTLE)
	Look(page, "Buff running out", entry)
	db.buffEndingAlways, db.buffEndingNever = "Battle Shout, Renewed Hope, Slice and Dice", "Well Fed"
	P.kit.Refresh()
	local function List(frame, depth)
		if frame.rows and frame.held then return frame end
		for _, child in ipairs(depth < 30 and { frame:GetChildren() } or {}) do
			local found = List(child, depth + 1)
			if found then return found end
		end
	end
	-- (One opened: its own time, gray when missing. One not castable here: the lab knows no spell by its name.)
	db.buffEndingOwn = { ["battle shout"] = { under = 15, missing = true }, ["renewed hope"] = { mine = true, icons = { ["renewed hope"] = 135920 } },
		["slice and dice"] = { under = 90, missing = true, any = { "Well Fed Too", "Thorns" }, icons = { ["slice and dice"] = 132306, thorns = 136104 } } }
	P.kit.Refresh()
	P.Layout()
	local list = List(P.content, 0)
	local function Press(button)
		button:GetScript("OnClick")(button)
		Flush(panel, SETTLE)
	end
	local function Row(key)
		for _, row in ipairs(list.rows) do if row.item.key == key then return row.top end end
	end
	Press(Row("battle shout"))
	Look(page, "Buff running out, one opened", entry)
	-- (A group opened: Gray icon and Any one of. In fights on, the picture in one.)
	db.buffEndingInFights = ns.isForever or false
	P.SetMoment("combat")
	Press(Row("slice and dice"))
	Look(page, "Buff running out, a group opened", entry)
	Press(Row("slice and dice"))
	Press(list.adder)
	Look(page, "Buff running out, adding one", entry)
	Press(list.adder)
	C_UnitAuras.GetAuraDataByIndex, UnitAffectingCombat = ByIndex, InFight
	-- luacheck: pop
	for key, value in pairs(was) do db[key] = value end
	ns.PaintHeaderSwitches()
	P.OpenLine("buffending")
	P.kit.Refresh()
end

-- Cursor (UI/ShowMouse.lua): never turned on, every camera lit, a rule in the chips' place.
local function CursorViews(page, entry)
	local P = ns.cardPages and ns.cardPages[page.key]
	if not P then entry.error = "no Cursor page" return end
	local ROW, db = "cursor:hide", ns.db
	local rule = db.frameRules[ROW]
	for _, card in ipairs(P.cards) do card.open = nil end
	local over = db.mouseover
	CinematicDB.cursorHideAccepted, db.mouseover = nil, true -- (Mouseover's switch is over it)
	ns.PaintHeaderSwitches()
	P.Layout()
	Flush(panel, SETTLE)
	Look(page, "Never turned on", entry)
	CinematicDB.cursorHideAccepted = true
	local was = db.cursorHide
	db.cursorHide = true
	P.OpenLine(ROW)
	for _, view in ipairs({ { "Every camera", "cam_flight or cam_idle or cam_cozy or cam_tele or cam_vista or cam_fish or cam_walk or cam_run" },
		{ "A rule", "cam_flight and not combat and not (dungeon or raid)" } }) do
		db.frameRules[ROW] = view[2]
		P.Layout()
		Flush(panel, SETTLE)
		Look(page, view[1], entry)
	end
	db.frameRules[ROW], db.cursorHide, db.mouseover = rule, was, over
	P.cards[1].open = nil
	P.Layout()
end

-- Mouseover (UI/ShowMouse.lua): a unit frame's parts under its chip, the search for a frame to add (with something
-- typed too), a frame of the picture pointed at, a new group, and one Off.
local function HoverViews(page, entry)
	local P = ns.cardPages and ns.cardPages[page.key]
	if not P then entry.error = "no Mouseover page" return end
	local function Slot(preset)
		for i, group in ipairs(ns.GetHoverGroups()) do if group.preset == preset then return P.lineOf["group:" .. i] end end
	end
	local function At(name)
		P.Layout()
		Flush(panel, SETTLE)
		Look(page, name, entry)
	end
	P.hot = "player"
	P.Lit()
	At("Pointing at the player")
	P.hot = nil
	local line = Slot("player")
	P.Open(line, true)
	P.pick = "player"
	At("Player, its parts")
	P.pick = nil
	local function Chip(words)
		for _, chip in ipairs(line.body.parts[1].frame.chips) do
			if chip:IsShown() and (chip.words:GetText() or ""):find(words, 1, true) then return chip:Click() end
		end
	end
	Chip("+ ")
	At("Player, adding")
	line.search:SetText("zzz")
	line.search:GetScript("OnTextChanged")(line.search, true)
	At("Player, nothing found")
	P.Open(line, false)
	P.page.newGroup:Click()
	At("A new group")
	ns.db.hoverGroups[1].off = true
	P.Open(P.lineOf["group:1"], true)
	At("Off, open")
	P.Open(P.lineOf["group:1"], false)
	ns.db.hoverGroups = nil
	P.Layout()
end

-- The Controls page's tabs (2026-12-25), each with its switch on: their lines, + More, and the wheel's Action.
local function ControlTabs(page, entry)
	local C, db = ns.controlsPage, ns.GetDB()
	if not (C and C.turning) then entry.error = "no Controls tabs" return end
	local was = {}
	for _, key in ipairs({ "cameraModes", "cameraControls", "wheelZoomAction", ns.TURNING_TAB_KEY, ns.HEAD_SWAY_TAB_KEY,
		ns.MOUSE_LOOK_TAB_KEY, ns.WHEEL_ZOOM_TAB_KEY, ns.FOLLOW_TURNS_TAB_KEY }) do
		was[key], db[key] = db[key], true
	end
	db.wheelZoomAction = false
	for i, T in ipairs({ C.turning, ns.headSwayTab, ns.mouseLookTab, ns.wheelZoomTab, ns.followTurnsTab }) do
		C.Pick(i)
		T.picture.Stop()
		CardRows(page, entry, T.P, ({ "Turning", "Sway", "Mouse", "Wheel", "Follow Turns" })[i] .. " > ")
		if i == 5 then -- (none of its lines open: the tab itself, on)
			T.P.Layout()
			Flush(panel, SETTLE)
			Look(page, "Follow Turns > on", entry)
		end
	end
	db.wheelZoomAction = true
	CardRows(page, entry, ns.wheelZoomTab.P, "Action > ")
	for key, value in pairs(was) do db[key] = value end
	C.Pick(1)
end

-- Roll Vision's Look (Enable Style on: its line is there then), Classic's, then Plain's with each of its lines open and
-- every color of your own; Winner under a quality; and the Raid rows.
local function RollViews(page, entry)
	local P = ns.cardPages and ns.cardPages[page.key]
	if not (P and P.look) then return end -- (no loot history on this client)
	local db, was = ns.GetDB(), {}
	for key, value in pairs(db) do if type(value) ~= "table" then was[key] = value end end
	local function At(name)
		ns.lowHealthKit.Refresh()
		Flush(panel, SETTLE)
		Look(page, name, entry)
	end
	db.styleGeneral, db.rollStyle, db.rollLook = true, true, "classic"
	P.Open(P.look, true)
	At("Look, Classic")
	db.rollLook, db.rollBarColor, db.rollPicks, db.rollWinnerColor = "plain", "custom", "words", "custom"
	At("Look, Plain")
	for _, row in ipairs(P.look.sub.lines) do
		if row.sub then
			P.Open(row, true)
			At("Look, Plain > " .. row.label)
			P.Open(row, false)
		end
	end
	P.Open(P.look, false)
	db.rollShowPartyEpic = "winner"
	P.Open(P.rows.Party[3], true)
	At("Epic, Winner")
	P.groupPicks.buttons[2]:Click()
	At("Raid")
	P.groupPicks.buttons[1]:Click()
	P.Open(P.rows.Party[3], false)
	for key in pairs(db) do if type(db[key]) ~= "table" and was[key] == nil then db[key] = nil end end
	for key, value in pairs(was) do db[key] = value end
	P.Layout()
end

-- Cinematic > Settings (UI/SettingsPage.lua): its lines that open, + More, then Profile and Keybinds with theirs.
local function SettingsViews(page, entry)
	local tab, L = ns.settingsTab, ns.L
	if not tab then entry.error = "no Settings tab" return end
	local db, was = ns.GetDB(), {}
	for key, value in pairs(db) do if type(value) ~= "table" then was[key] = value end end
	local function At(name)
		ns.lowHealthKit.Refresh()
		Flush(panel, SETTLE)
		Look(page, "Settings > " .. name, entry)
	end
	ns.OpenCineModeSettings()
	local P, lines = tab.views.home.P, {}
	At("Home")
	for _, card in ipairs(P.cards) do
		for _, row in ipairs(card.lines) do if row.label then lines[row.label] = row end end
	end
	for _, label in ipairs({ L["Fading"], L["After a fight"], L["Turns off in"], L["Left out"] }) do
		if lines[label] then
			P.Open(lines[label], true)
			if label == L["Turns off in"] then
				At(label)
				db.offWhileMoving, db.offInParty, db.offInWorld, db.stayInCombat = true, true, true, false
				db.exitByRow, db.cineExitAlways = true, true
				At(label .. ", more on")
				db.exitByRow, db.cineExitAlways = was.exitByRow, was.cineExitAlways
			else
				At(label)
			end
			P.Open(lines[label], false)
		end
	end
	P.moreOpen = true
	P.Open(lines[L["Minimap button"]], true)
	At("More")
	P.Open(lines[L["Minimap button"]], false)
	P.moreOpen = false
	P.Layout()
	page.canvas.showProfiles()
	At("Profile")
	page.canvas.showKeybinds()
	At("Keybinds")
	local K = tab.views.keys.P
	K.moreKeys.more:Click()
	ns.AddKeyGroup("Raid frames")
	K.Layout()
	At("Keybinds > More")
	ns.DeleteKeyGroup(#ns.KeyGroups())
	K.moreKeys.more:Click()
	-- Quality of Life, each line opened; the Keyboard Map; the wheels, each opened, one of yours made.
	if tab.views.qol then
		for _, key in ipairs({ "handleFishing", "handleHunter", "handleDruid", "keyboardMap", "fishVolume", "fishGamepadCast",
			"loginZoom", "chatHistory", "centerPanels", "dragPanels", "petUnhappyShow" }) do db[key] = true end
		ns.SetWheelsOn(true)
		page.canvas.showQol("Quality Settings")
		At("Quality of Life")
		local function Lines(from, name)
			for _, card in ipairs(from.cards) do
				for _, row in ipairs(card.lines) do
					if row.sub and row.label then
						from.Open(row, true)
						At(name .. " > " .. row.label)
						from.Open(row, false)
					end
				end
			end
		end
		Lines(tab.views.qol.P, "Quality of Life")
		page.canvas.showQol("Keyboard Map")
		At("Keyboard Map")
		Lines(tab.views.map.P, "Keyboard Map")
		page.canvas.showQol("Wheels")
		At("Wheels")
		local W = tab.views.wheels.P.wheels
		for _, key in ipairs({ "menu", "marker" }) do
			W.rows[key]:Click()
			At("Wheels > " .. key)
		end
		W.new:Click()
		local mine = ns.CustomWheels()[#ns.CustomWheels()]
		W.rows["custom" .. mine.pool].sub.add:Click()
		At("Wheels > yours")
		W.Open("custom" .. mine.pool)
		ns.DeleteCustomWheel(mine)
	end
	for key in pairs(db) do if type(db[key]) ~= "table" and was[key] == nil then db[key] = nil end end
	for key, value in pairs(was) do db[key] = value end
	ns.OpenCineModeSettings()
end

-- After login: the timers it left, the pages' made-ahead job; CineMode as asked.
Flush()
if state.cine and ns.db then
	ns.db.enabled, ns.db.fadeUI = true, true
end
-- (openhover: every Mouseover group open, its Show in row and sliders drawn.)
if state.openhover and ns.db then
	ns.db.sectionsOpen = ns.db.sectionsOpen or {}
	for _, group in ipairs(ns.GetHoverGroups()) do
		local preset = ns.HoverGroupPreset(group)
		ns.db.sectionsOpen["Mouseover groups/" .. (preset and "preset:" .. preset.preset or "name:" .. (group.name or ""))] = true
	end
end
-- (hovercards=<how>: the Mouseover groups' cards. collapsed: the defaults, all shut; one: the
-- first open; off: the first open and the second Off, shut; many: twelve groups of your own
-- with a long list of frames each, one open, one Off, one Off and open.)
if state.hovercards and ns.db then
	ns.db.sectionsOpen = ns.db.sectionsOpen or {}
	local groups = ns.CopyHoverGroups()
	ns.db.hoverGroups = groups
	local function Open(group)
		local preset = ns.HoverGroupPreset(group)
		ns.db.sectionsOpen["Mouseover groups/" .. (preset and "preset:" .. preset.preset or "name:" .. (group.name or ""))] = true
	end
	if state.hovercards == "one" or state.hovercards == "off" then Open(groups[1]) end
	if state.hovercards == "off" then groups[2].off = true end
	if state.hovercards == "many" then
		local keys = {}
		for _, item in ipairs(ns.HOVER_ROWS) do keys[#keys + 1] = item.key end
		for i = 1, 12 do
			local members = {}
			for j = 1, 2 + (i * 3) % 14 do members[#members + 1] = keys[(i * 5 + j) % #keys + 1] end
			groups[#groups + 1] = { name = "My group number " .. i, members = members, triggers = {},
				icon = ns.UnusedHoverGroupIcon() }
		end
		Open(groups[2])
		groups[3].off = true
		groups[#groups - 1].off = true
		Open(groups[#groups - 1])
	end
end
-- (Nameplates & Names has a switch over each column and none of its own, so no card to click: both on.)
if ns.db then ns.db.handlePlates, ns.db.handleNames = true, true end
-- (A distance the game always has: 0 drew "0 yd".)
SetCVar("nameplateMaxDistance", "41")
-- (Cursor turned on once, or its switch reads off whatever the settings say; never turned on: CursorViews.)
CinematicDB = CinematicDB or {}
CinematicDB.cursorHideAccepted = true
SetCVar("nameplatePlayerMaxDistance", "60")
for _, key in ipairs(state.on) do
	if ns.db then ns.db[key] = true end
end
for _, key in ipairs(state.off) do
	if ns.db then ns.db[key] = false end
end
if state.card and ns.CardsLink then -- (a "Card Vision" link's own click picks its card)
	local holder = ns.CardsLink(UIParent, "", state.card)
	for _, child in ipairs({ holder:GetChildren() }) do
		if child:GetScript("OnClick") then child:GetScript("OnClick")(child) end
	end
	holder:Hide()
	Flush(panel, SETTLE)
end
if ns.ApplyMenuSkin then pcall(ns.ApplyMenuSkin, true) end

-- (A page's key and name are translated for some pages, so the words also hold
-- its English: ns.L turned round, English being its keys.)
local English
local function EnglishOf(text)
	if not English then
		English = {}
		for en, translated in pairs(ns.L) do -- (the raw pairs: Locales.lua rawsets each translation)
			if type(translated) == "string" then English[translated] = en end
		end
	end
	return English[text] or ""
end
local function OnlyMatches(words)
	if not state.only then return true end
	for alt in state.only:gmatch("[^|]+") do
		if words:find(alt, 1, true) then return true end
	end
	return false
end

local pages = ns.SettingsPages and ns.SettingsPages() or {}
-- (An error the addon reports while a page is made or opened is a warning here: a page that failed to build
-- drew nothing and had no finding, 2026-12-18.)
local reportedErrors = {}
do
	local was = ns.ReportError
	ns.ReportError = function(err, ...)
		reportedErrors[#reportedErrors + 1] = "error: " .. tostring(err):match("^[^\n]*")
		if was then return was(err, ...) end
	end
end
local result = { client = client, state = stateArg or "", pages = {}, window = { w = 920, h = 724 } }
local started = os.clock()
for index, page in ipairs(pages) do
	local name = tostring(page.name or page.key or "Cinematic")
	local label = ns.PageLabel and tostring(ns.PageLabel(page.key or "Cinematic") or name) or name
	local words = (name .. " " .. tostring(page.key) .. " " .. label .. " " .. EnglishOf(tostring(page.key)) .. " "
		.. EnglishOf(name) .. " " .. EnglishOf(label)):lower()
	if state.list then
		result.pages[#result.pages + 1] = { index = index, key = page.key or "Cinematic", name = name, label = label, states = {} }
	elseif OnlyMatches(words) then
		local entry = { index = index, key = page.key or "Cinematic", name = name, label = label, states = {} }
		result.pages[#result.pages + 1] = entry
		local ok, err = pcall(ns.OpenOptions, page.key)
		Flush(panel, SETTLE)
		if not ok then
			entry.error = tostring(err)
		elseif not (page.canvas and page.canvas:IsVisible()) then
			entry.error = "didn't show"
		else
			if ns.ApplyMenuSkin then pcall(ns.ApplyMenuSkin, true) end
			Flush(panel, SETTLE)
			-- (A shown part with no position drew nothing, and no finding said so: the Tint pages, 2026-12-18,
			-- their title had no anchor, so nothing under it had one.)
			if page.canvas.content then
				local lost = 0
				for _, kid in ipairs({ page.canvas.content:GetChildren() }) do
					if kid:IsShown() and kid:GetHeight() > 1 and kid:GetTop() == nil then lost = lost + 1 end
				end
				if lost > 0 then
					entry.error = ("%d shown parts have no position, the page draws nothing (an unanchored title?)"):format(lost)
				end
			end
			-- (tintnew: the "+ New tint" tile's own click, so the editor card is on the page.)
			if state.tintnew and page.key == "Tint Style" and page.canvas.content then
				local function Click(frame)
					if frame.GetRegions then
						for _, region in ipairs({ frame:GetRegions() }) do
							if region.GetText and region:GetText() == ns.L["New tint"] and frame.GetScript
								and frame:GetScript("OnClick") then
								frame:GetScript("OnClick")(frame)
								return true
							end
						end
					end
					for _, kid in ipairs({ frame:GetChildren() }) do
						if Click(kid) then return true end
					end
				end
				if Click(page.canvas.content) then Flush(panel, SETTLE) else entry.error = "tintnew: no New tint tile" end
			end
			local clock = os.clock()
			Explore(page, entry, {}, "")
			if page.key == "Range Vision" then RangeViews(page, entry) end
			if page.key == "Emote Vision" then EmoteViews(page, entry) end
			if page.key == "Card Vision" then CardViews(page, entry) end
			if page.key == "Vitals Vision" then VitalsRows(page, entry) end
			if page.key == "Death Vision" then DeathRows(page, entry) end
			if page.key == "Heal Vision" then HealViews(page, entry) end
			if page.key == "Camera/Cameras" then AutoCamViews(page, entry) end
			if page.key == "Nameplates" then HeadCells(page, entry) end
			if page.key == "Cursor Hide" then CursorViews(page, entry) end
			if page.key == "HUD:buffs" then BuffEndingViews(page, entry) end
			if page.key == "Mouseover groups" then HoverViews(page, entry) end
			if page.key == "Controls" then ControlTabs(page, entry) end
			if page.key == "Roll Vision" then RollViews(page, entry) end
			if page.key == "CineMode" then SettingsViews(page, entry) end
			if page.key ~= "Range Vision" then CardRows(page, entry) end
			-- (The page's other icons on its canvas (canvas.hubTabs), each a
			-- page of its own there.)
			for _, part in ipairs(page.canvas.hubTabs or {}) do
				if part.name and part.name ~= page.key and ns.ShowHubPage and #entry.states < MAX_STATES then
					-- (off=<key>'s again: the page's own switch was turned on to draw it.)
					for _, key in ipairs(state.off) do ns.db[key] = false end
					pcall(ns.ShowHubPage, part.name)
					Flush(panel, SETTLE)
					if page.canvas:IsVisible() then
						Explore(page, entry, {}, tostring(part.label or part.name))
					end
				end
			end
			entry.ms = math.floor((os.clock() - clock) * 1000)
		end
	end
end
-- The new welcome window (Profiles/Welcome.lua's, every Forever and retail
-- player's since 2026-12-08; the user asked it be here the same day): opened
-- as a new install's login opens it (ns.ShowWelcome: the new player's start,
-- My setup), its two pages each checked by the same layout check and drawn,
-- the window alone. Last, as its start switches the profile. Classic Era's
-- /cine welcome demo is this window too. (Retail: no Cinematic layout row.)
local W = ns.WelcomeForever
if W and not state.list and OnlyMatches("welcome window") then
	local entry = { index = #pages + 1, key = "Welcome", name = "Welcome", label = "Welcome window", states = {} }
	result.pages[#result.pages + 1] = entry
	if panel:IsShown() then panel:Hide() end
	-- (Edit Mode's layouts, none of ours, as welcomeforever.lua's stand-in:
	-- the new player's start reads them.)
	_G.C_EditMode = _G.C_EditMode or {}
	_G.C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	local ok, err = pcall(ns.ShowWelcomeNew)
	Flush(UIParent, SETTLE)
	local window = W.Window()
	if not ok then
		entry.error = tostring(err)
	elseif not (window and window:IsVisible()) then
		entry.error = "didn't show"
	else
		window:ClearAllPoints()
		window:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
		-- (Page 0 first, the agree page a new install opens on; its Agree
		-- clicked then: the new player's start, pages 1 and 2 after.)
		for page = 0, 2 do
			if page == 1 and W.Page() == 0 then
				local agree = W.Buttons()
				pcall(agree.Click, agree)
			end
			pcall(W.ShowPage, page)
			Flush(UIParent, SETTLE)
			local findings = WindowFindings(window, "Welcome page " .. page)
			local shot = {}
			shot.items, shot.w, shot.h = F.Dump(window)
			if not shot.w then shot.w, shot.h = Extent(shot.items) end
			local tabs = page == 0 and "Page 0: Agree" or page == 1 and "Page 1" or "Page 2: Visions"
			entry.states[#entry.states + 1] = { tabs = tabs, findings = findings,
				window = shot, full = shot }
		end
		window:Hide()
	end
end

-- (Tools/offline/padmenu.lua: its checks on every page's dropdowns, all made by now.)
local after = rawget(_G, "MENU_DUMP_AFTER")
if after then after(ns, wow, pages, Flush) end

result.seconds = os.clock() - started
for _, line in ipairs(reportedErrors) do wow.warnings[#wow.warnings + 1] = line end
result.warnings = wow.warnings

local file = assert(io.open(outPath, "w"))
ToJson(result, file)
file:close()
local states, flagged = 0, 0
for _, entry in ipairs(result.pages) do
	for _, each in ipairs(entry.states) do
		states = states + 1
		if #each.findings > 0 then flagged = flagged + 1 end
	end
	if entry.error then print(("%s: %s"):format(entry.label, entry.error)) end
end
print(("%d pages, %d states, %d with findings, %d warnings, %.1f s"):format(#result.pages, states, flagged,
	#wow.warnings, result.seconds))
for i = 1, math.min(#wow.warnings, 15) do print(wow.warnings[i]) end
