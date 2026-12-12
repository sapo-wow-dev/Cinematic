-- On but unchanged costs nothing, UI files (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-03-inert-ui.md,
-- plan Tools/inert-plan.md):
--   python -I Tools/offline/run.py Tools/offline/inertuimatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/inertuimatrix.lua forever --base <ref>
-- The rule (the user, 2026-12-03): a page on with nothing under it changed
-- costs what page off costs, and page off what the part left out costs: no
-- loop, no hook doing work, no event, no garbage. Where something is set,
-- what's seen stays as it was. Each matrix: page off / on with nothing set /
-- one thing set, and the cost (a loop running, a hook reading the tooltip,
-- events kept, tables made, game timers) with what's seen (a Missing icon
-- shown, a tooltip's hint line, a chat window peeking, a chat line kept,
-- the tooltip's border, the bubbles setting).
local client = arg and arg[1] or "forever"
local now = 1000
local loaded = false
local tickers, timers = {}, 0
local afterQueue = {} -- (C_Timer.After's, run by Second)
local hooks = {} -- { obj, name, fn, source }
local frameSource = {} -- frame -> the file that made it
local cvars, bubbleReads = {}, 0
-- (The profiler's ns.TimedFile, Modules.lua, sits between a file and the
-- game: its CreateFrame one stack level more, its hooks a tail call (the
-- caller gone from the stack) with the file's function wrapped, the
-- file's own as its upvalue fn. 2026-12-03: every lookup came up empty.)
local function Skipped(source)
	return source:find("Modules%.lua$") or source:find("Profiler%.lua$") or source == "=(tail call)"
end
local function Source(level)
	for at = level, level + 6 do
		local info = debug.getinfo(at, "S")
		if not info then break end
		if not Skipped(info.source) then return info.source end
	end
	return "?"
end
-- (A hook's file: by its function, unwrapped.)
local function FnSource(fn)
	for _ = 1, 4 do
		if type(fn) ~= "function" then break end
		local source = debug.getinfo(fn, "S").source
		if not Skipped(source) then return source end
		local inner
		for i = 1, 30 do
			local name, value = debug.getupvalue(fn, i)
			if not name then break end
			if name == "fn" and type(value) == "function" then inner = value end
		end
		fn = inner
	end
	return "?"
end
local function Install(wow)
	-- (Quality of Life loaded: a new install starts without it since 2026-12-09, Modules.lua's OFF_FOR_NEW.)
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	GetCVar = function(name)
		if name == "chatBubbles" then bubbleReads = bubbleReads + 1 end
		return cvars[name] or "1"
	end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
	-- (After's calls kept and run by Second, after the loops: a look "on the
	-- next frame", as Cooldown Missing's pass is asked for since 2026-12-03,
	-- the rest sleep. Dropped before, its pass ran only by its 0.25 s loop.)
	C_Timer = {
		After = function(_, fn) afterQueue[#afterQueue + 1] = fn end,
		NewTimer = function() timers = timers + 1; return { Cancel = function() end } end,
		NewTicker = function(every, fn)
			local t = { every = every, fn = fn, live = true, mine = loaded }
			t.Cancel = function() t.live = false end
			tickers[#tickers + 1] = t
			return t
		end,
	}
	-- (Hooks noted with the file that set them, never run by the game: the
	-- cells run the ones they weigh.)
	hooksecurefunc = function(a, b, c)
		if type(a) == "string" then a, b, c = _G, a, b end
		hooks[#hooks + 1] = { obj = a, name = b, fn = c, source = FnSource(c) }
	end
	local createFrame = CreateFrame
	CreateFrame = function(...)
		local frame = createFrame(...)
		frameSource[frame] = Source(3)
		return frame
	end
	local hookScript = wow.Methods.HookScript
	wow.Methods.HookScript = function(self, script, fn)
		hooks[#hooks + 1] = { obj = self, name = script, fn = fn, source = FnSource(fn), script = true }
		return hookScript(self, script, fn)
	end
	-- luacheck: pop
	if not rawget(_G, "ChatFrame1") then wow.CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent) end
end
-- (Cinematic.toc: Keep chat history starts off there, as players have it.)
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
loaded = true
local db = ns.db
local function Bump() if ns.BumpSettings then ns.BumpSettings() end end
local function HooksOf(obj, name, file)
	local list = {}
	for _, h in ipairs(hooks) do
		if h.obj == obj and h.name == name and h.source:find(file, 1, true) then list[#list + 1] = h.fn end
	end
	return list
end
-- (A second passing: the feature loops synced, then each live game ticker
-- that pick() takes run.)
local function Second(pick)
	-- (The clock moves a second too: a loop may pass only a second after its
	-- last, CooldownMissing.lua's SAFETY_PASS, 2026-12-03.)
	now = now + 1
	ns.SyncFeatureLoops()
	local due = afterQueue
	afterQueue = {}
	for _, fn in ipairs(due) do pcall(fn) end
	for i = 1, #tickers do
		local t = tickers[i]
		if t.live and pick(t) then pcall(t.fn) end
	end
end
local function Switches(start)
	local switch = start
	while switch do
		db[switch] = true
		switch = ns.PageSwitchOf(switch)
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")

-- 1. The Cooldown Manager's Missing mode (UI/CooldownMissing.lua): its
-- quarter-second pass. Then: the page left as it is, or turned off after.
do
	local function Icon(id)
		local icon = { id = id, shown = false, hideWhenInactive = true, cooldownID = id }
		function icon:IsShown() return self.shown end
		function icon:Show() self.shown = true end
		function icon:Hide() self.shown = false end
		function icon:SetShown(shown) self.shown = shown and true or false end
		function icon:IsProtected() return false end
		function icon:IsForbidden() return false end
		return icon
	end
	local SKIN = 687
	local skin = Icon(SKIN)
	ns.EachCooldownIcon = function(visit) visit(skin, SKIN, "BuffIconCooldownViewer") end
	ns.CooldownIconSpellOf = function(icon) return icon.id end
	local realPass, passes = ns.CooldownMissingPass, 0
	ns.CooldownMissingPass = function() passes = passes + 1; return realPass() end
	local function Quarter(t) return t.every == 0.25 end
	Matrix.Run({
		name = "inert-ui-cdmmissing",
		fixed = { client = client },
		dims = {
			{ "page", { "off", "on" } },
			{ "missing", { "none", "set" } },
			{ "then", { "stay", "pageoff" } },
		},
		cell = function(c)
			Switches("handleCooldowns")
			Switches(ns.CDM_TABS.buffs)
			db.handleCooldowns = c.page == "on"
			db.cooldownBuffMode[SKIN] = c.missing == "set" and "missing" or nil
			Bump()
			Second(Quarter)
			if c["then"] == "pageoff" then
				db.handleCooldowns = false
				Bump()
				Second(Quarter)
			end
			passes = 0
			Second(Quarter)
			local out = ("loop=%s shown=%s"):format(passes > 0 and "on" or "off", skin.shown and "yes" or "no")
			-- (Back to none, for the next cell.)
			db.cooldownBuffMode[SKIN] = nil
			db.handleCooldowns = false
			Bump()
			Second(Quarter)
			Second(Quarter)
			skin.shown = false
			return out
		end,
		pins = {
			{ "", "loop=off shown=no" },
			-- (loop=off since 2026-12-03, the rest sleep: a pass when the bar's
			-- hooks, your auras or a setting ask (here the setting's, the
			-- second before), none in a second with nothing new; the icon still
			-- shown. Tools/offline/cdmrestmatrix.lua. Before: loop=on.)
			{ "page=on missing=set then=stay", "loop=off shown=yes" },
		},
	})
end

-- 2. A tooltip's green "<Right click for ...>" line (UI/Chat.lua's Show
-- hook): nameplates' (plateHideTipHint) and chat tabs' (chatHideTabHint).
do
	local tip = GameTooltip
	local reads, rebuilt, owner = 0, false, nil
	rawset(tip, "NumLines", function() reads = reads + 1; return 2 end)
	rawset(tip, "GetOwner", function() return owner end)
	rawset(tip, "SetText", function() rebuilt = true end)
	rawset(tip, "AddLine", function() end)
	local function Line(text, r, g, b)
		return { GetText = function() return text end, GetTextColor = function() return r, g, b end }
	end
	local green = _G.GREEN_FONT_COLOR or { r = 0.1, g = 1, b = 0.1 }
	rawset(_G, "GameTooltipTextLeft1", Line("Guard", 1, 1, 1))
	rawset(_G, "GameTooltipTextLeft2", Line("<Right click for Frame Settings>", green.r, green.g, green.b))
	local owners = {}
	for key, name in pairs({ plate = "NamePlate1", tab = "ChatFrame1Tab", other = "SomeButton" }) do
		owners[key] = wow.CreateFrame("Frame", name, UIParent)
		rawset(owners[key], "IsForbidden", function() return false end)
	end
	local shows = HooksOf(tip, "Show", "Chat.lua")
	Matrix.Run({
		name = "inert-ui-tiphint",
		fixed = { client = client },
		dims = {
			{ "plate", { "on", "off" } },
			{ "tab", { "on", "off" } },
			{ "owner", { "plate", "tab", "other" } },
		},
		cell = function(c)
			if #shows == 0 then return "no Show hook" end
			db.handleChat = true
			Switches("handleChat")
			db.plateHideTipHint = c.plate == "on"
			db.chatHideTabHint = c.tab == "on"
			Bump()
			owner, reads, rebuilt = owners[c.owner], 0, false
			for _, fn in ipairs(shows) do pcall(fn, tip) end
			return ("work=%s hint=%s"):format(reads > 0 and "yes" or "no", rebuilt and "dropped" or "kept")
		end,
		pins = {
			{ "", "work=yes hint=kept" },
			{ "plate=on owner=plate", "work=yes hint=dropped" },
			{ "tab=on owner=tab", "work=yes hint=dropped" },
			{ "plate=off tab=off", "work=no hint=kept" },
		},
	})
	db.plateHideTipHint, db.chatHideTabHint = true, false
end

-- 3. The chat peek (UI/Chat.lua's message filter): a guild line, its type
-- shown here. The chat window's row at Always (no rule) or not, its tabs'
-- following it or set apart (not Always).
do
	local realRow, realShown = ns.RowOnNow, ns.ChatWindowShown
	local rows, peeks = 0, 0
	ns.RowOnNow = function() rows = rows + 1; return true end
	ns.ChatWindowShown = function() peeks = peeks + 1; return false end
	Matrix.Run({
		name = "inert-ui-chatpeek",
		fixed = { client = client },
		dims = {
			{ "chat", { "fades", "always" } },
			{ "tabs", { "follow", "own" } },
		},
		cell = function(c)
			Switches("handleChat")
			db.chatPeek, db.chatSpeechBehind = true, false
			db.cineShow.chat = c.chat == "always" or nil
			db.cineShow.chattabs = nil
			if c.tabs == "own" then db.cineShow.chattabs = false end
			Bump()
			rows, peeks = 0, 0
			pcall(ns.ChatTestFilter, _G.ChatFrame1, "CHAT_MSG_GUILD", "hello", "Zed-Realm", "", "", "", "", 0, 0, "",
				0, 0, "Player-1-00000002")
			db.cineShow.chat, db.cineShow.chattabs = nil, nil
			Bump()
			return ("work=%s peek=%s"):format(rows > 0 and "yes" or "no", peeks > 0 and "yes" or "no")
		end,
		pins = {
			{ "", "work=yes peek=yes" },
			{ "chat=always tabs=follow", "work=no peek=no" },
		},
	})
	ns.RowOnNow, ns.ChatWindowShown = realRow, realShown
end

-- 4. Keep chat history (UI/ChatCopy.lua): off at login (players), then
-- turned on. Each cell: the chat window's AddMessage hooks, and a line
-- arriving kept or not. (In this order: a hook can't be taken off.)
do
	local frame = _G.ChatFrame1
	Matrix.Run({
		name = "inert-ui-chathistory",
		fixed = { client = client },
		dims = {
			{ "history", { "off", "turnedon" } },
		},
		cell = function(c)
			if c.history == "turnedon" then
				Switches("chatHistory")
				Bump()
			end
			local list = HooksOf(frame, "AddMessage", "ChatCopy.lua")
			ns.chardb.chatHistory = nil
			for _, fn in ipairs(list) do pcall(fn, frame, "[Zed]: a line", 1, 1, 1, 1) end
			local kept = ns.chardb.chatHistory and ns.chardb.chatHistory[1] and #ns.chardb.chatHistory[1] > 0
			return ("hooks=%d kept=%s"):format(#list, kept and "yes" or "no")
		end,
		pins = {
			{ "history=off", "hooks=0 kept=no" },
			{ "history=turnedon", "hooks=1 kept=yes" },
		},
	})
end

-- 5. The Tooltips page's parts (UI/TooltipParts.lua): its OnShow and OnHide
-- hooks over many tooltips. The border taken out on first hover, and the
-- After column as it starts (the border back) or the same as the first.
-- Each cell: garbage made (KB for 200 tooltips), the After countdown's game
-- timer, and the border on first look.
do
	local tip = GameTooltip
	local slice = wow.CreateFrame("Frame", nil, tip)
	local sliceAlpha = 1
	rawset(slice, "SetAlpha", function(_, a) sliceAlpha = a end)
	rawset(tip, "NineSlice", slice)
	rawset(tip, "GetOwner", function() return nil end)
	local onShows = HooksOf(tip, "OnShow", "TooltipParts.lua")
	local onHides = HooksOf(tip, "OnHide", "TooltipParts.lua")
	local function Cycle()
		for _, fn in ipairs(onHides) do pcall(fn, tip) end
		now = now + 1 -- (a new tooltip, not the game setting the last again)
		for _, fn in ipairs(onShows) do pcall(fn, tip) end
	end
	local PARTS = ns.TOOLTIP_PARTS
	local saved = {} -- (each column's setting as it starts: put back after each cell)
	for _, part in ipairs(PARTS) do
		for _, column in ipairs({ "First", "Later" }) do
			local key = "tooltipShow" .. part .. column
			saved[key] = db[key]
		end
	end
	Matrix.Run({
		name = "inert-ui-tooltipparts",
		fixed = { client = client },
		dims = {
			{ "page", { "off", "on" } },
			{ "columns", { "differ", "same" } },
		},
		cell = function(c)
			if #onShows == 0 or #onHides == 0 then return "no hooks" end
			Switches("handleTooltips")
			db.enabled = true
			db.handleTooltips = c.page == "on"
			db.tooltipFullAfter, db.tooltipFadeTime = 2, 0.2
			db.tooltipShowBorderFirst = false
			for _, part in ipairs(PARTS) do
				if c.columns == "same" then
					db["tooltipShow" .. part .. "Later"] = db["tooltipShow" .. part .. "First"] and true or false
				end
			end
			Bump()
			Cycle()
			sliceAlpha, timers = 1, 0
			Cycle()
			local border = sliceAlpha == 0 and "hidden" or "shown"
			local timer = timers > 0 and "yes" or "no"
			collectgarbage("collect")
			collectgarbage("stop")
			local before = collectgarbage("count")
			for _ = 1, 200 do Cycle() end
			local made = collectgarbage("count") - before
			collectgarbage("restart")
			-- (Back to off and put back, for the next cell.)
			for key, value in pairs(saved) do db[key] = value end
			db.handleTooltips = false
			Bump()
			Cycle()
			Cycle()
			return ("garbage=%s timer=%s border=%s"):format(made > 2 and "yes" or "no", timer, border)
		end,
		pins = {
			{ "page=off", "garbage=no timer=no border=shown" },
			{ "page=on columns=differ", "garbage=yes timer=yes border=hidden" },
			{ "page=on columns=same", "garbage=yes timer=no border=hidden" },
		},
	})
end

-- 6. The Chat bubbles page (UI/Bubbles.lua): its once-a-second look at the
-- game's two settings. Every kind's row Always (as it starts) or the
-- players' and NPCs' speech rows not Always (so no bubbles here); then left
-- as it is, or the switch it's under (Chat's Show tab) turned off.
do
	local function EverySecond(t) return t.every == 1 end
	local KINDS = { "Say", "Yell", "Party", "NPC" }
	Matrix.Run({
		name = "inert-ui-bubbles",
		fixed = { client = client },
		dims = {
			{ "page", { "off", "on" } },
			{ "rows", { "always", "varies" } },
			{ "then", { "stay", "showoff" } },
		},
		cell = function(c)
			Switches("handleBubbles")
			db.handleBubbles = c.page == "on"
			for _, kind in ipairs(KINDS) do
				db["bubbles" .. kind .. "Always"] = not (c.rows == "varies" and kind ~= "Party")
			end
			cvars.chatBubbles, cvars.chatBubblesParty = "1", "1"
			Bump()
			ns.ApplyBubbles() -- (the page's Changed)
			Second(EverySecond)
			if c["then"] == "showoff" then
				db.showInChat = false
				Bump()
				Second(EverySecond)
				Second(EverySecond)
			end
			bubbleReads = 0
			Second(EverySecond)
			local out = ("loop=%s bubbles=%s"):format(bubbleReads > 0 and "on" or "off",
				cvars.chatBubbles == "0" and "off" or "on")
			-- (Back to off and the game's own, for the next cell.)
			Switches("handleBubbles")
			db.handleBubbles = false
			for _, kind in ipairs(KINDS) do db["bubbles" .. kind .. "Always"] = true end
			Bump()
			ns.ApplyBubbles()
			Second(EverySecond)
			return out
		end,
		pins = {
			{ "", "loop=off bubbles=on" },
			{ "page=on rows=varies then=stay", "loop=on bubbles=off" },
		},
	})
end

-- 7. Health & Resources (UI/PersonalResources.lua): your health and power
-- events, kept for its Wait at pull and Not full.
do
	-- (Its watcher: the frame PersonalResources.lua made that hears fights start.)
	local watcher
	for _, frame in ipairs(wow.frames) do
		local events = rawget(frame, "_events") or {}
		if events.PLAYER_REGEN_DISABLED and (frameSource[frame] or ""):find("UI/PersonalResources.lua", 1, true) then
			watcher = frame
		end
	end
	Matrix.Run({
		name = "inert-ui-prd",
		fixed = { client = client },
		dims = {
			{ "page", { "on", "off" } },
		},
		cell = function(c)
			if not watcher then return "no watcher" end
			Switches("personalResources")
			db.personalResources = c.page == "on"
			db.prdKeepUp = c.page == "on"
			Bump()
			local out = "events=" .. (watcher._events.UNIT_HEALTH and "on" or "off")
			db.personalResources, db.prdKeepUp = true, nil
			Bump()
			return out
		end,
		pins = {
			{ "page=on", "events=on" },
			{ "page=off", "events=off" },
		},
	})
end
