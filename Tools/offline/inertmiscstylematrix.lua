-- Style pages on but unchanged cost nothing (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-03-inert-misc-styles.md;
-- Tools/inert-plan.md):
--   python -I Tools/offline/run.py Tools/offline/inertmiscstylematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/inertmiscstylematrix.lua forever --base <ref>
-- what: Tooltip Style (GameTooltip, its health bar, its fonts), Interface
-- Recolor's quest tracker, its recolor pass, damage meter, XP bar and swing
-- timer, Action Bar Style's bar dividers, Minimap Style. Each cell a login of
-- its own on stand-ins for the game's frames, its first loading screen, then
-- the game doing its things three times (a tooltip shown, the tracker
-- redrawn, an addon loading, the XP bar updating and showing, bar 1 laying
-- out its dividers, a loading screen).
-- state: off (the page off), game (on, every look the game's: theme "game",
-- the page's defaults), changed (one look changed: a theme, class names, the
-- dividers hidden, a bigger minimap), back (changed, then the game's again).
-- Each cell: the hooks the page's file set (ever: a hook can't be taken off),
-- events its frames hear, tickers it left running, work done in the game's
-- three goes (a dress, a walk, a pass, a font set), and what's seen.
-- studio-list: Style Studio's dropdown never opened, open, or opened then
-- closed: whether every click in the game reaches it.
-- The rule (the user, 2026-12-03): page on with every look the game's costs
-- what page off costs; a changed look works as before; back to the game's,
-- put back once, then nothing.
local client = arg and arg[1] or "forever"
local saved
local W -- (this cell's counts)

-- (Who called: the first file up the stack that's the addon's, not this one's.)
local SELF = debug.getinfo(1, "S").source
local function Source(level)
	for at = level, level + 6 do
		local info = debug.getinfo(at, "S")
		local source = info and info.source
		if source and source:sub(1, 1) == "@" and source ~= SELF and not source:find("Tools/offline/", 1, true) then
			return source
		end
	end
	return "?"
end
local function Count(key, file)
	W[key][file] = (W[key][file] or 0) + 1
end
local function FileOf(source)
	return source:match("([%w_]+)%.lua$") or source
end

-- The game's frames the pages dress, made before the addon loads.
local function StandIns(wow)
	local G = {}
	local function Texture(parent, name)
		local t = parent:CreateTexture(name)
		t.GetAtlas = function() return nil end
		t.GetTexture = function() return "Interface\\Game" end
		return t
	end
	local function Text(parent)
		local fs = parent:CreateFontString()
		fs._font = { "Fonts\\GAME.TTF", 12, "" }
		fs.GetFont = function(self) return self._font[1], self._font[2], self._font[3] end
		fs.SetFont = function(self, file, size, flags)
			W.fonts = W.fonts + 1
			self._font = { file, size, flags }
		end
		fs.SetFontObject = function() W.fonts = W.fonts + 1 end
		fs.GetFontObject = function() return "GameFontNormal" end
		return fs
	end
	G.Text = Text
	-- Tooltips: GameTooltip, its nine-slice and health bar; the font objects.
	local tip = wow.CreateFrame("Frame", "GameTooltip", UIParent)
	tip.NineSlice = wow.CreateFrame("Frame", nil, tip)
	tip.NineSlice.Center = Texture(tip.NineSlice)
	tip.GetUnit = function()
		W.walks = W.walks + 1
		return nil
	end
	local bar = wow.CreateFrame("StatusBar", "GameTooltipStatusBar", tip)
	bar._height = 8
	bar.GetHeight = function(self) return self._height end
	bar.SetHeight = function(self, h)
		W.barWrites = W.barWrites + 1
		self._height = h
	end
	bar.SetStatusBarColor = function() end
	bar.GetStatusBarTexture = function() return nil end
	tip.StatusBar = bar
	for _, name in ipairs({ "GameTooltipHeaderText", "GameTooltipText", "GameTooltipTextSmall" }) do
		_G[name] = {
			GetFont = function() return "Fonts\\GAME.TTF", 12, "" end,
			SetFont = function() W.fonts = W.fonts + 1 end,
			SetShadowOffset = function() W.fonts = W.fonts + 1 end,
			SetShadowColor = function() end,
			GetShadowOffset = function() return 1, -1 end,
			GetShadowColor = function() return 0, 0, 0, 1 end,
		}
	end
	_G.GameTooltip_SetBackdropStyle = function() end
	-- The quest tracker: a header (its words, fold button and bar art) and a progress bar.
	local tracker = wow.CreateFrame("Frame", "ObjectiveTrackerFrame", UIParent)
	tracker.Update = function() end
	local header = wow.CreateFrame("Frame", nil, tracker)
	header.Text = Text(header)
	header.Background = Texture(header)
	header.MinimizeButton = wow.CreateFrame("Button", nil, header)
	Texture(header.MinimizeButton)
	wow.CreateFrame("StatusBar", nil, tracker)
	for _, frame in ipairs({ tracker, header }) do
		local kids = frame.GetChildren
		rawset(frame, "GetChildren", function(...)
			W.walks = W.walks + 1
			return kids(...)
		end)
	end
	-- The XP bar and the swing timer: a bar with its words each.
	for _, name in ipairs({ "MainMenuExpBar", "SwingTimerMainHandFrame" }) do
		local frame = wow.CreateFrame("Frame", name, UIParent)
		local fill = wow.CreateFrame("StatusBar", nil, frame)
		fill.GetStatusBarTexture = function() return nil end
		Text(frame)
		local regions = frame.GetRegions
		rawset(frame, "GetRegions", function(...)
			W.walks = W.walks + 1
			return regions(...)
		end)
	end
	-- Bar 1, its dividers laid out by the game.
	local main = wow.CreateFrame("Frame", "MainMenuBar", UIParent)
	main.UpdateDividers = function() end
	local divider = wow.CreateFrame("Frame", nil, main)
	divider.TopEdge, divider.BottomEdge = Texture(divider), Texture(divider)
	local kids = main.GetChildren
	rawset(main, "GetChildren", function(...)
		W.walks = W.walks + 1
		return kids(...)
	end)
	-- (The damage meter's windows are looked for among UIParent's.)
	local uiKids = UIParent.GetChildren
	rawset(UIParent, "GetChildren", function(...)
		if Source(2):find("DamageMeterStyle", 1, true) then W.walks = W.walks + 1 end
		return uiKids(...)
	end)
	return G
end

local queue, tickers
local function Login(settings)
	W = { hooks = {}, tickers = {}, fonts = 0, barWrites = 0, walks = 0 }
	queue, tickers = {}, {}
	local srcOf = setmetatable({}, { __mode = "k" })
	local function Install(wow)
		-- luacheck: push ignore 111 112 113 121 122
		hooksecurefunc = function(target, name, post)
			Count("hooks", FileOf(Source(2)))
			if type(target) == "string" then target, name, post = _G, target, name end
			local old = target[name]
			if type(old) ~= "function" then return end
			target[name] = function(...)
				local a, b, c, d = old(...)
				post(...)
				return a, b, c, d
			end
		end
		C_Timer = {
			After = function(_, fn) queue[#queue + 1] = fn end,
			NewTimer = function() return { Cancel = function() end } end,
			NewTicker = function(_, fn)
				local t = { fn = fn, live = true, file = FileOf(Source(2)) }
				t.Cancel = function() t.live = false end
				tickers[#tickers + 1] = t
				return t
			end,
		}
		local make = wow.CreateFrame
		CreateFrame = function(...)
			local frame = make(...)
			srcOf[frame] = FileOf(Source(2))
			local hook = frame.HookScript
			rawset(frame, "HookScript", function(self, script, fn)
				Count("hooks", FileOf(Source(2)))
				return hook(self, script, fn)
			end)
			return frame
		end
		StandIns(wow)
		if settings then
			CinematicDB = {}
			for key, value in pairs(saved) do CinematicDB[key] = value end
			for key, value in pairs(settings) do CinematicDB[key] = value end
		end
		-- luacheck: pop
	end
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
	wow.srcOf = srcOf
	return ns, wow
end
saved = Login().db
-- (Tooltip Style's feature, mouseover, since 813c496b: off on a fresh install.)
saved.mouseover = true

local function Flush()
	for _ = 1, 6 do
		local now = queue
		queue = {}
		if #now == 0 then return end
		for _, fn in ipairs(now) do pcall(fn) end
	end
end
local function Events(wow, file)
	local n = 0
	for _, frame in ipairs(wow.frames) do
		if wow.srcOf[frame] == file then
			for event in pairs(frame._events) do
				if event ~= "PLAYER_LOGOUT" then n = n + 1 end
			end
		end
	end
	return n
end
local function Tickers(file)
	local n = 0
	for _, t in ipairs(tickers) do
		if t.live and t.file == file then n = n + 1 end
	end
	return n
end
local function Script(frame, script)
	local fn = frame._scripts[script]
	if fn then pcall(fn, frame) end
end

-- Each part: its file, its page's settings per state, what the game does, what's seen.
local THEMED = { off = { irStyle = false, styleTheme = "reel" }, game = { irStyle = true, styleTheme = "game" },
	changed = { irStyle = true, styleTheme = "reel", styleTexture = "flat" }, gameAgain = { styleTheme = "game" } }
-- luacheck: push ignore 113 212 (the game's frames, stood in by StandIns; go(wow) unused by some)
local PARTS = {
	tooltip = { file = "TooltipStyle", refresh = "RefreshTooltipStyle",
		states = { off = { tooltipStyle = false }, game = { tooltipStyle = true },
			changed = { tooltipStyle = true, tooltipNames = "class", tooltipBarHeight = 12 },
			gameAgain = { tooltipNames = "game", tooltipBarHeight = 8 } },
		go = function(wow)
			for _ = 1, 3 do
				Script(GameTooltip, "OnShow")
				GameTooltip_SetBackdropStyle(GameTooltip)
				GameTooltipStatusBar:SetStatusBarColor(0, 1, 0)
			end
		end,
		seen = function() return "bar=" .. tostring(GameTooltipStatusBar._height) end },
	tracker = { file = "QuestTrackerStyle", refresh = "RefreshQuestTrackerStyle", states = THEMED,
		go = function(wow)
			for _ = 1, 3 do
				ObjectiveTrackerFrame:Update()
				wow.Fire("QUEST_LOG_UPDATE")
				Flush()
			end
		end },
	recolor = { file = "InterfaceRecolor", refresh = "RefreshInterfaceRecolor", states = THEMED,
		go = function(wow)
			for _ = 1, 3 do
				wow.Fire("ADDON_LOADED", "Blizzard_Other")
				Flush()
			end
		end },
	meter = { file = "DamageMeterStyle", refresh = "RefreshDamageMeterStyle", states = THEMED,
		go = function(wow)
			for _ = 1, 3 do
				wow.Fire("ADDON_LOADED", "Blizzard_DamageMeter")
				for _, t in ipairs(tickers) do if t.live then pcall(t.fn) end end
				Flush()
			end
		end },
	xp = { file = "XpBarStyle", refresh = "RefreshXpBarStyle", states = THEMED,
		go = function(wow)
			for _ = 1, 3 do
				wow.Fire("PLAYER_XP_UPDATE")
				Script(MainMenuExpBar, "OnShow")
				Flush()
			end
		end },
	swing = { file = "SwingTimerStyle", refresh = "RefreshSwingTimerStyle", states = THEMED,
		go = function(wow)
			for _ = 1, 3 do
				Script(SwingTimerMainHandFrame, "OnShow")
				Flush()
			end
		end },
	dividers = { file = "ActionBarStyle", refresh = "RefreshActionBarStyle",
		states = { off = { styleGeneral = false }, game = {}, changed = { styleOver_barDividers = "hide" },
			gameAgain = { styleOver_barDividers = "row" } },
		go = function()
			for _ = 1, 3 do
				MainMenuBar:UpdateDividers()
				Flush()
			end
		end },
	minimap = { file = "MinimapStyle", refresh = "RefreshMinimapStyle",
		states = { off = { minimapStyle = false }, game = { minimapStyle = true },
			changed = { minimapStyle = true, mmScale = 1.2 }, gameAgain = { mmScale = 1 } },
		go = function(wow)
			wow.Fire("PLAYER_ENTERING_WORLD", false, false)
			Flush()
		end },
}
-- luacheck: pop

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "inert-misc-styles",
	fixed = { client = client },
	dims = {
		{ "what", { "tooltip", "tracker", "recolor", "meter", "xp", "swing", "dividers", "minimap" } },
		{ "state", { "off", "game", "changed", "back" } },
	},
	cell = function(c)
		local part = PARTS[c.what]
		local settings = { styleGeneral = true }
		for key, value in pairs(part.states[c.state == "back" and "changed" or c.state]) do settings[key] = value end
		local ns, wow = Login(settings)
		if c.what == "swing" and ns.isRetail then return "n/a" end
		wow.Fire("PLAYER_ENTERING_WORLD", true, false)
		if ns[part.refresh] then ns[part.refresh]() end
		Flush()
		if c.state == "back" then
			for key, value in pairs(part.states.gameAgain) do ns.db[key] = value end
			if ns.BumpSettings then ns.BumpSettings() end
			if ns[part.refresh] then ns[part.refresh]() end
			Flush()
		end
		-- (The game's goes: what the page does then. The minimap's: its passes.)
		local passes = 0
		local Refresh = ns.RefreshMinimapStyle
		if c.what == "minimap" then
			-- (Its own loading screen passes: other files' refresh-everything passes aside.)
			ns.RefreshMinimapStyle = function(...)
				if Source(2):find("MinimapStyle", 1, true) then passes = passes + 1 end
				return Refresh(...)
			end
		end
		local recolorPasses = 0
		local Raid = ns.RefreshRaidStyle
		if c.what == "recolor" then
			ns.RefreshRaidStyle = function(...) recolorPasses = recolorPasses + 1 if Raid then return Raid(...) end end
		end
		W.fonts, W.barWrites, W.walks = 0, 0, 0
		part.go(wow)
		ns.RefreshMinimapStyle, ns.RefreshRaidStyle = Refresh, Raid
		local work = W.fonts + W.barWrites + W.walks + recolorPasses
		if c.what == "minimap" then work = passes end -- (its passes alone: the rest are other pages')
		local hooks = W.hooks[part.file] or 0
		local cost
		if c.what == "dividers" or c.what == "minimap" then
			-- (Those files' other parts have their own events: only this part's own work and hooks.)
			cost = ("hooks=%s work=%d"):format(hooks > 0 and "some" or "none", work)
		else
			cost = ("hooks=%s events=%d tickers=%d work=%d"):format(hooks > 0 and "some" or "none",
				Events(wow, part.file), Tickers(part.file), work)
		end
		return cost .. (part.seen and (" | " .. part.seen()) or "")
	end,
	pins = {
		-- (Off, all the game's, and back to the game's: nothing set and nothing
		-- done; back keeps the hooks it made (they rest).)
		{ "", "hooks=none events=0 tickers=0 work=0" },
		{ "what=tooltip", "hooks=none events=0 tickers=0 work=0 | bar=8" },
		{ "what=dividers", "hooks=none work=0" },
		{ "what=minimap", "hooks=none work=0" },
		{ "what=swing client=retail", "n/a" },
		-- (A look changed: the page at work, as before.)
		{ "what=tooltip state=changed", "hooks=some events=0 tickers=0 work=6 | bar=12" },
		{ "what=tracker state=changed", "hooks=some events=4 tickers=0 work=6" },
		{ "what=recolor state=changed", "hooks=none events=2 tickers=0 work=12" },
		{ "what=meter state=changed", "hooks=none events=2 tickers=1 work=9" },
		{ "what=xp state=changed", "hooks=some events=6 tickers=0 work=3" },
		{ "what=swing state=changed client=forever", "hooks=none events=1 tickers=0 work=3" },
		{ "what=dividers state=changed", "hooks=some work=3" },
		{ "what=minimap state=changed", "hooks=none work=3" },
		-- (Back to the game's: put back once; the hooks it made rest, nothing done.)
		{ "what=tooltip state=back", "hooks=some events=0 tickers=0 work=0 | bar=8" },
		{ "what=tracker state=back", "hooks=some events=0 tickers=0 work=0" },
		{ "what=xp state=back", "hooks=some events=0 tickers=0 work=0" },
		{ "what=dividers state=back", "hooks=some work=0" },
	},
})

-- tooltip-bar-shape (release review 2026-12-03, card
-- Tools/audits/2026-12-03-tooltip-bar-shape.md): the Tooltips page on, every
-- look of its own the game's, General's Bar shape square or a shape. A shape:
-- the page dresses the health bar (its hooks set), so the bar takes it.
Matrix.Run({
	name = "tooltip-bar-shape",
	fixed = { client = client },
	dims = { { "shape", { "square", "bevel" } } },
	cell = function(c)
		local ns, wow = Login({ styleGeneral = true, tooltipStyle = true, styleBarShape = c.shape })
		wow.Fire("PLAYER_ENTERING_WORLD", true, false)
		if ns.RefreshTooltipStyle then ns.RefreshTooltipStyle() end
		Flush()
		PARTS.tooltip.go(wow)
		return (W.hooks.TooltipStyle or 0) > 0 and "dressed" or "game"
	end,
	pins = {
		{ "shape=square", "game" },
		{ "shape=bevel", "dressed" },
	},
})

-- Style Studio's dropdown list: every click in the game reached it once it
-- had been made, long after it closed.
Matrix.Run({
	name = "studio-list-clicks",
	fixed = { client = client },
	dims = { { "list", { "never", "open", "closed" } } },
	cell = function(c)
		local ns = Login({ styleGeneral = true })
		local C = ns.Studio and ns.Studio.C
		if not (C and C.OpenList) then return "no list" end
		if c.list ~= "never" then
			local anchor = CreateFrame("Button", nil, UIParent)
			pcall(C.OpenList, anchor, { { value = "a", text = "A" } }, "a", function() end)
			-- (The stand-in's Show runs no script: as the game's would.)
			if rawget(_G, "CinematicStudioList") then Script(rawget(_G, "CinematicStudioList"), "OnShow") end
			if c.list == "closed" then
				local list = rawget(_G, "CinematicStudioList")
				if list then
					list:Hide()
					Script(list, "OnHide")
				end
			end
		end
		local list = rawget(_G, "CinematicStudioList")
		return ("clicks=%s"):format(list and list:IsEventRegistered("GLOBAL_MOUSE_DOWN") and "heard" or "none")
	end,
	pins = {
		{ "", "clicks=none" },
		{ "list=open", "clicks=heard" },
	},
})
