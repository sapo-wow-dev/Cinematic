-- /cine debug communitychat (dev copy only): a community's chat lines bring chat
-- up in CineMode when the community's row on the Chat page's Channels tab is
-- ticked Always (support case 2026-12-16: communities ticked, nothing came up;
-- UI/Chat.lua CHANNEL_LINE: the game sends them as CHAT_MSG_COMMUNITIES_CHANNEL,
-- not CHAT_MSG_CHANNEL). Hands off. A community stream added to a chat window
-- (the Channels page lists it as "Community:<club>:<stream>") is used; with none,
-- a stand-in stream is added to General's window for the run and taken off after.
--   1 list    every community the Channels list has, the windows that hold it, the
--             game's readable name for it (ChatFrameUtil.ResolveChannelName), its
--             row key. Skips the rest when none.
--   2 up      tick on (q3da6: its line shown in the line copy; chat held no window, lines only is on): a pretend community line through every window's own OnEvent
--             (the game's whole path, as round G of chattab) while chat is faded:
--             chat comes up. Shape A: "<number>. <name>" like a channel's string.
--   3 down    tick off: the same line leaves chat down (the tick is what decides).
--   4 bare    tick on, the line's channel string is just the name (shape B): logged
--             only, with whether the window counts it as shown. If A is wrong in
--             the real game, this is the other guess.
--   5 real    chat faded, then YOU write one line in your community: logged raw (channel
--             string, base name, zone id, number) and whether it came up. SKIPS with a
--             stand-in stream, or when no line arrives in 90 s.
-- The row's tick, rule, CineMode and the dock's tab are put back after.
-- Into CinematicDB.communityChatTestLog.

local _, ns = ...

local FADE_WAIT = 30
local FADE_LOW = 0.35
local WATCH = 2
local RISE = 0.25

local driver = CreateFrame("Frame")
local cur, game

local function Log(text) if cur then cur:Log(text) end end
local function Num(v) return type(v) == "number" and ("%.2f"):format(v) or tostring(v) end

local function Selected()
	local dock = rawget(_G, "GENERAL_CHAT_DOCK")
	local GetSelected = rawget(_G, "FCFDock_GetSelectedWindow")
	if not (dock and GetSelected) then return nil end
	local ok, selected = pcall(GetSelected, dock)
	return ok and selected or nil
end

local function Select(chatFrame)
	local dock = rawget(_G, "GENERAL_CHAT_DOCK")
	local SelectWindow = rawget(_G, "FCFDock_SelectWindow")
	if dock and SelectWindow and chatFrame then pcall(SelectWindow, dock, chatFrame) end
end

local function Readable(name)
	local Resolve = ChatFrameUtil and ChatFrameUtil.ResolveChannelName
	if not Resolve then return "no ResolveChannelName on this client" end
	local ok, value = pcall(Resolve, name)
	return ok and tostring(value) or ("error: " .. tostring(value))
end

-- Whether the window's line copy holds this text (any of its lines). Not "a copy is
-- showing": the round before's line stays up a few seconds, run q3da6 read the tick-off
-- round as up from it (its shot showed the old line only).
local function InCopy(cf, text)
	local copy = ns.ChatCopyState and ns.ChatCopyState(cf)
	if not (copy and copy.shown and copy.lines) then return false end
	text = text:match("^%s*(.-)%s*$")
	for _, line in ipairs(copy.lines) do
		if type(line) == "string" and line:find(text, 1, true) then return true end
	end
	return false
end

-- Every community in the game's channel list: { number, name }.
local function Communities()
	local out, values = {}, { GetChannelList() }
	local i = 1
	while i <= #values do
		if type(values[i]) == "number" and type(values[i + 1]) == "string" then
			if values[i + 1]:find("^Community:") then out[#out + 1] = { number = values[i], name = values[i + 1] } end
			i = i + ((type(values[i + 2]) == "boolean") and 3 or 2)
		else
			i = i + 1
		end
	end
	return out
end

local function WindowsWith(name)
	local out = {}
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		local cf = _G["ChatFrame" .. i]
		if cf then
			for _, value in pairs(cf.channelList or {}) do
				if value == name then out[#out + 1] = cf break end
			end
		end
	end
	return out
end

-- A line through every window that has the event, as the game hands it out.
local function SendLine(community, text, channelString, number)
	local sent = {}
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		local cf = _G["ChatFrame" .. i]
		local handler = cf and ns.Flag(cf:IsEventRegistered("CHAT_MSG_COMMUNITIES_CHANNEL")) and cf:GetScript("OnEvent")
		if handler then
			local before = cf.GetNumMessages and cf:GetNumMessages()
			local ok, err = pcall(handler, cf, "CHAT_MSG_COMMUNITIES_CHANNEL", text, "Cinetest", "", channelString, "", "",
				0, number, community.name, 0, 0, "", 0, false, false, false, false, { userID = 0 })
			local after = cf.GetNumMessages and cf:GetNumMessages()
			sent[#sent + 1] = ("%s %s lines %s->%s"):format(cf:GetName(), ok and "ok" or ("ERROR " .. tostring(err)),
				tostring(before), tostring(after))
		end
	end
	return table.concat(sent, ", ")
end

-- One round: the community's window selected, chat left to fade, a line, two
-- seconds watched. Returns whether chat came up, or nil when it never faded.
local function Round(r, label, tick, shape)
	local c, window = game.community, game.window
	ns.db.chatPeekChannelList[c.name] = tick
	Select(window)
	local from = GetTime()
	r:WaitFor(("%s: waiting for chat to fade. Hands off."):format(label), { handsOff = true, seconds = FADE_WAIT,
		check = function()
			local now = GetTime()
			local alpha = ns.ChatTestAlpha(window) or 0
			return (alpha < FADE_LOW and (ns.chatPeekUntil[window] or 0) < now and now > from + 1) or now > from + FADE_WAIT
		end })
	local alpha = ns.ChatTestAlpha(window) or 0
	local faded = alpha < FADE_LOW
	r:Log(("%s: chat %s after %.1fs (alpha %s)"):format(label, faded and "faded" or "did NOT fade", GetTime() - from, Num(alpha)))
	local untilBefore, alphaBefore = ns.chatPeekUntil[window] or 0, alpha
	local text = "Cinetest community line " .. label
	local channelString = shape == "numbered" and ("%d. %s"):format(c.number, c.name) or c.name
	local rowName, rowOn = ns.ChatChannelRowNow(c.number, c.name, channelString)
	r:Log(("%s: channel string %q, window counts it %s, row %s on now %s, tick %s"):format(label, channelString,
		tostring(ns.ChatShowsChannel(window, channelString, 0, c.name)), tostring(rowName), tostring(rowOn), tostring(tick)))
	local lineAt = GetTime()
	local held, copied, rose
	-- (From a plain timer, not the step's coroutine: as chattab's round G.)
	C_Timer.After(0, function()
		Log(label .. ": the line through the game: " .. SendLine(c, text, channelString, c.number))
	end)
	local ticker = C_Timer.NewTicker(0.25, function()
		if not cur or GetTime() > lineAt + WATCH + 0.01 then return end
		if (ns.chatPeekUntil[window] or 0) > untilBefore + 0.01 then held = true end
		if InCopy(window, text) then copied = true end
		if (ns.ChatTestAlpha(window) or 0) > alphaBefore + RISE then rose = true end
	end)
	r:Prompt("Watching chat: hands off.", nil, WATCH, nil, true)
	r:Shot(label .. ", a moment after the line")
	local left = lineAt + WATCH - GetTime()
	if left > 0 then r:Sleep(left) end
	ticker:Cancel()
	-- (This round's line in the window itself: the game dropped it, or added it.)
	local n = window.GetNumMessages and window:GetNumMessages()
	local inWindow = false
	for k = n or 0, math.max(1, (n or 0) - 5), -1 do
		local m = window.GetMessageInfo and window:GetMessageInfo(k)
		if type(m) == "string" and m:find(text, 1, true) then inWindow = true break end
	end
	r:Log(("%s: the line is in the window itself: %s"):format(label, tostring(inWindow)))
	local up = (held or copied or rose) == true
	r:Log(("%s: hold %s, line copy %s, alpha rose %s"):format(label, tostring(held == true), tostring(copied == true),
		tostring(rose == true)))
	return up, faded
end

local steps = {
	{ key = "list", title = "the communities the Channels list has", run = function(r)
		cur = r
		local list = Communities()
		r:Log("GetChannelList communities: " .. #list)
		for _, c in ipairs(list) do
			local windows = {}
			for _, cf in ipairs(WindowsWith(c.name)) do windows[#windows + 1] = cf:GetName() end
			r:Log(("  %d. %s: readable name %q, row key %q, ticked %s, windows [%s]"):format(c.number, c.name,
				Readable(c.name), ns.ChannelRowKey(c.name), tostring(ns.IsChannelPeekOn(c.name)), table.concat(windows, ", ")))
			if not game.community and #windows > 0 then
				game.community, game.window = c, WindowsWith(c.name)[1]
			end
		end
		-- (Run q208c, a character in no community: all five skipped. A stand-in stream
		-- is added to General's window for the run instead, named as the game names
		-- them. The lines still go through the window's own OnEvent, the game's whole
		-- path: only the real line step needs a real community.)
		if not game.community then
			local window = rawget(_G, "ChatFrame1")
			local fake = "Community:1:1"
			local ok, err = false, "no ChatFrame1"
			if window and window.AddChannel then ok, err = pcall(window.AddChannel, window, fake) end
			local held = false
			for _, value in pairs(window and window.channelList or {}) do if value == fake then held = true end end
			if not (ok and held) then
				return r:Skip(("no community in a chat window, and a stand-in couldn't be added (%s, held %s)")
					:format(tostring(err), tostring(held)))
			end
			r:Keep("fakeAdded", fake)
			game.community, game.window = { number = 9, name = fake, fake = true }, window
			r:Log("no real community in a chat window: stand-in stream " .. fake .. " added to ChatFrame1 for the run")
		end
		r:Verdict(true, ("using %s in %s%s"):format(game.community.name, game.window:GetName(),
			game.community.fake and " (a stand-in stream)" or ""))
	end },
	{ key = "up", title = "tick on: a community line brings chat up", run = function(r)
		cur = r
		if not game.community then return r:Skip("no community in a chat window (step list)") end
		local up, faded = Round(r, "up (tick on, numbered string)", true, "numbered")
		r:Verdict(up and faded, ("tick on: chat came %s (faded first %s)"):format(up and "up" or "NOT up", tostring(faded)))
	end },
	{ key = "down", title = "tick off: the same line leaves chat down", run = function(r)
		cur = r
		if not game.community then return r:Skip("no community in a chat window (step list)") end
		local up, faded = Round(r, "down (tick off, numbered string)", false, "numbered")
		r:Verdict(not up and faded, ("tick off: chat stayed %s (faded first %s)"):format(up and "UP" or "down", tostring(faded)))
	end },
	{ key = "bare", title = "tick on, the channel string is just the name (logged)", run = function(r)
		cur = r
		if not game.community then return r:Skip("no community in a chat window (step list)") end
		local up = Round(r, "bare (tick on, name only)", true, "bare")
		r:Log(("bare name only: chat came %s. (Not a verdict: it tells which shape the game's own match accepts.)")
			:format(up and "up" or "NOT up"))
	end },
	{ key = "real", title = "a real community line, logged", run = function(r)
		cur = r
		local c, window = game.community, game.window
		if not c then return r:Skip("no community in a chat window (step list)") end
		if c.fake then return r:Skip("only a stand-in stream here: real lines need a real community added to a window") end
		-- (Your own line counts: "Hide my own lines" is turned off for the step, put back after.)
		r:Set("chatHideOwn", false)
		ns.db.chatPeekChannelList[c.name] = true
		Select(window)
		game.lines = {}
		driver:RegisterEvent("CHAT_MSG_COMMUNITIES_CHANNEL")
		driver:SetScript("OnEvent", function(_, _, text, _, _, channelString, _, _, zoneChannelID, number, baseName)
			if not cur or not game or #game.lines >= 20 then return end
			local plain = type(channelString) == "string" and not (issecretvalue and issecretvalue(channelString))
			local entry = { at = GetTime(), channel = plain and channelString or "unreadable", zone = zoneChannelID,
				number = number, base = baseName,
				text = type(text) == "string" and not (issecretvalue and issecretvalue(text)) and text or nil }
			if plain then
				entry.shows = ns.ChatShowsChannel(window, channelString, zoneChannelID, baseName)
				entry.row, entry.rowOn = ns.ChatChannelRowNow(number, baseName, channelString)
				entry.fresh = GetTime() + ns.HoldTime("chatPeekTime") - 0.3
			end
			game.lines[#game.lines + 1] = entry
			C_Timer.After(0.2, function()
				entry.held = (ns.chatPeekUntil[window] or 0) >= (entry.fresh or 0)
				entry.copied = entry.text and InCopy(window, entry.text) or false
			end)
		end)
		local from = GetTime()
		-- (Left to fade first, then the ask: a line while chat is still up proves nothing.)
		r:WaitFor("Waiting for chat to fade. Hands off.", { handsOff = true, seconds = FADE_WAIT, check = function()
			local now = GetTime()
			return ((ns.ChatTestAlpha(window) or 0) < FADE_LOW and (ns.chatPeekUntil[window] or 0) < now and now > from + 1)
				or now > from + FADE_WAIT
		end })
		r:WaitFor("Write one line in your test community now (Guild & Communities, or the chat window that has it).",
			{ check = function() return #game.lines > 0 or GetTime() > from + FADE_WAIT + 90 end })
		r:Sleep(3)
		r:Shot("a real community line, a moment after it")
		driver:UnregisterAllEvents()
		local lines = game.lines
		game.lines = nil
		for i, e in ipairs(lines) do
			r:Log(("real line %d: string %q, base %s, zone %s, number %s, window %s counts it %s, row %s on now %s, held %s, copied %s")
				:format(i, tostring(e.channel), tostring(e.base), tostring(e.zone), tostring(e.number),
				window:GetName(), tostring(e.shows), tostring(e.row), tostring(e.rowOn), tostring(e.held), tostring(e.copied)))
		end
		if #lines == 0 then return r:Skip("no real community line arrived in 90 s") end
		local wrong = 0
		for _, e in ipairs(lines) do
			if e.shows and e.rowOn and not (e.held or e.copied) then wrong = wrong + 1 end
		end
		r:Verdict(wrong == 0, ("%d real line(s); %d that the window shows with its row on did not bring chat up"):format(#lines, wrong))
	end },
}

local function Setup(r)
	cur = r
	game = {}
	local cineWas = ns.IsCineModeOn and ns.IsCineModeOn() or false
	r:Keep("cineWas", cineWas)
	if not cineWas and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	local selected = Selected()
	r:Keep("selected", selected and selected:GetName() or nil)
	r:Keep("linesOnly", ns.db.chatPeekLinesOnly)
	-- (Every community's tick and rule kept before anything changes: a run that
	-- dies puts them back. Rules cleared, as chattab's round I: no rule may decide
	-- before the Always tick.)
	local ticksWas, rulesWas = {}, {}
	for _, c in ipairs(Communities()) do
		local was = ns.db.chatPeekChannelList[c.name]
		ticksWas[c.name] = was == nil and "<nil>" or was
		local key = ns.ChannelRowKey(c.name)
		rulesWas[key] = ns.db.frameRules[key] == nil and "<nil>" or ns.db.frameRules[key]
		ns.db.frameRules[key] = ""
	end
	r:Keep("ticksWas", ticksWas)
	r:Keep("rulesWas", rulesWas)
	ns.debugNoCopyWindow = true
	r:Log(("start: chat page %s, show chat on message %s, lines only %s, CineMode %s (was %s), in combat %s"):format(
		tostring(ns.PageOn("handleChat")), tostring(ns.db.chatPeek), tostring(ns.ChatPeekLinesOnly()),
		tostring(ns.IsCineModeOn()), tostring(cineWas), tostring(InCombatLockdown())))
end

local function PutBack(extra)
	local function Value(v) if v == "<nil>" then return nil end return v end
	driver:UnregisterAllEvents()
	cur, game = nil, nil
	if not (ns.db and ns.db.chatPeekChannelList) then return "no chat settings yet" end
	if type(extra.ticksWas) == "table" then
		for name, was in pairs(extra.ticksWas) do ns.db.chatPeekChannelList[name] = Value(was) end
	end
	if type(extra.rulesWas) == "table" and ns.db.frameRules then
		for key, was in pairs(extra.rulesWas) do ns.db.frameRules[key] = Value(was) end
	end
	if extra.linesOnly ~= nil then ns.db.chatPeekLinesOnly = Value(extra.linesOnly) end
	-- (The stand-in stream: off the window, its tick and rule gone: it never existed.)
	local fake = Value(extra.fakeAdded)
	if fake then
		if _G.ChatFrame1 and _G.ChatFrame1.RemoveChannel then pcall(_G.ChatFrame1.RemoveChannel, _G.ChatFrame1, fake) end
		ns.db.chatPeekChannelList[fake] = nil
		if ns.db.frameRules then ns.db.frameRules[ns.ChannelRowKey(fake)] = nil end
	end
	if Value(extra.cineWas) == false and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
		pcall(Cinematic_ToggleCineMode)
	end
	local selected = Value(extra.selected)
	if selected and _G[selected] then Select(_G[selected]) end
	return ("community ticks and rules, tab %s, lines only and CineMode put back"):format(tostring(selected))
end

ns.TestKit.Define({
	name = "communitychat",
	key = "communityChatTest",
	title = "Community chat test",
	about = "a community's chat lines bring chat up in CineMode when its Channels row is ticked Always; hands off",
	needs = "A community stream added to a chat window (it shows on the Channels page as Community:...): you write one line in it at the last step",
	cineMode = true, -- (chat fades only in CineMode: Setup turns it on)
	files = { "UI/Chat.lua" },
	setup = Setup,
	putBack = PutBack,
	steps = steps,
})
