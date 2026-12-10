-- /cine debug chattab (dev copy only): a line landing in a docked chat tab
-- you haven't selected (the Combat Log's crafting lines) must not bring chat
-- up on the selected tab (player report, 2026-11-21; UI/Chat.lua
-- OtherDockTabSelected). Each round: a tab is selected, chat is left to
-- fade, then a pretend line goes through the peek filter for one window, and
-- two seconds of what chat does are logged, with a screenshot.
--
-- A kit test (Dev/TestKit.lua), hands off. The setup logs every chat
-- window's state (shown, docked, the dock's selected tab, crafting lines
-- going there); every real crafting line that comes in during the run is
-- logged too. Steps, one round each (PASS/FAIL):
--   1 A  General selected, a crafting line for the Combat Log: chat stays down.
--   2 B  Combat Log selected, a crafting line for it: chat comes up.
--   3 C  General selected, a whisper for General: chat comes up.
--   4 D  General selected, a real whisper to a name no one has: the game's
--        "No player named" line comes up through the game (and Glass): chat
--        comes up.
--   5 E  Combat Log selected, a General channel line for it: the game runs the
--        filters for every window before it drops a channel's line from one
--        without the channel, so this tab (no channels) gets it: chat stays down
--        (player report, 2026-11-23: a questing tab with no channels; UI/Chat.lua
--        ShowsChannel). Skipped when General has no channel.
--   6 F  General selected, the same channel line for General: chat comes up.
--   7 G  A docked tab of its own ("Cinetest", made for the run) holding
--        General's channel, selected; a channel line sent through every
--        chat window's own OnEvent (the game's whole path, not our filter
--        alone): chat comes up (player report, 2026-12-10, French client: a
--        "spam" tab with the channels, selected, "doesn't show either").
--        Show just those messages as you have it.
--   8 H  The same with Show just those messages the other way.
--   P    Round I's spam tab, faded: eight lines through every window's own
--        OnEvent (Prat's path too), four in one frame and four 0.1 s apart:
--        each must come up (Papyrus, 2026-12-10: "some of the messages, just
--        not all of them", tab still selected). Each filter call logged.
--   L-O  Keep the chat tab picked (UI/ChatCopy.lua): the test tab selected,
--        a reload, the tab after it. Tick off (L, M): the game's window 1.
--        Tick on (N, O): the test tab still selected.
-- Real channel lines that come in during the run are logged (first 12),
-- with what the test tab did a frame later.
-- Other players' crafting and General's channel row are ticked for the run;
-- your tab, tick and row put back after (the kit's putBack). Nothing is
-- printed to chat while it runs (a line would change what's tested).
-- Into CinematicDB.chattabTestLog.

local _, ns = ...

local FADE_WAIT = 30 -- seconds at most for chat to fade before a line
local FADE_LOW = 0.35 -- chat counts as faded below this alpha
local WATCH = 2 -- seconds recorded after a line
local RISE = 0.25 -- chat counts as up once its alpha rises this much

local driver = CreateFrame("Frame")
local hidesWatched = {}
local cur -- the kit's run
local game -- { general, combat, channel, zoneID, rounds }: found at the setup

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
	if dock and SelectWindow and chatFrame then
		local ok, err = pcall(SelectWindow, dock, chatFrame)
		if not ok then Log("selecting " .. tostring(chatFrame:GetName()) .. " failed: " .. tostring(err)) end
	end
end

local function GetsCrafting(chatFrame)
	for _, group in ipairs(chatFrame.messageTypeList or {}) do
		if group == "TRADESKILLS" then return true end
	end
	return false
end

-- The chat window that has the Combat Log in it (ChatFrame2 normally).
local function CombatLogWindow()
	local byName = rawget(_G, "COMBATLOG")
	if type(byName) == "table" and byName.GetName then return byName end
	return rawget(_G, "ChatFrame2")
end

local function WindowsText()
	local parts = {}
	local selected = Selected()
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		local cf = _G["ChatFrame" .. i]
		if cf then
			local name, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(i)
			if (name and name ~= "") or ns.Flag(cf:IsShown()) then
				local panel = ns.chatPeekPanels and ns.chatPeekPanels[cf]
				parts[#parts + 1] = ("%s '%s': IsShown %s, visible %s, panel %s, isDocked %s, info shown %s docked %s,"
					.. " selected %s, crafting here %s, counts as shown %s, alpha %s"):format(
					cf:GetName(), tostring(name), tostring(cf:IsShown()), tostring(cf:IsVisible()),
					panel and ("shown " .. tostring(panel:IsShown()) .. " visible " .. tostring(panel:IsVisible())
						.. " alpha " .. Num(panel:GetEffectiveAlpha())) or "none",
					tostring(cf.isDocked), tostring(shown), tostring(docked), tostring(cf == selected),
					tostring(GetsCrafting(cf)), tostring(ns.ChatWindowShown(cf)), Num(ns.ChatTestAlpha(cf)))
			end
		end
	end
	return table.concat(parts, " | ")
end

local function OtherAddons()
	local names = {}
	local count = C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns() or 0
	for i = 1, count do
		local name = C_AddOns.GetAddOnInfo(i)
		if name and C_AddOns.IsAddOnLoaded(i) and not name:match("^Cinematic") and not name:match("^Blizzard_") then
			names[#names + 1] = name
		end
	end
	return #names > 0 and table.concat(names, ", ") or "none"
end

-- Whether a window's line copy holds text in any of its lines (not only the
-- newest: two lines close together left the first one's check reading the
-- second, run J's old check).
local function InCopy(cf, text)
	local copy = type(text) == "string" and ns.ChatCopyState and ns.ChatCopyState(cf)
	if not (copy and copy.shown and copy.lines) then return false end
	-- (Trimmed: a message ending in a space shows without it, run q00a2's
	-- three "misses" were all on screen, "...SELLING SUMMONS WC " and "x2 PST ".)
	text = text:match("^%s*(.-)%s*$")
	for _, line in ipairs(copy.lines) do
		if type(line) == "string" and line:find(text, 1, true) then return true end
	end
	return false
end

-- The filter watch (UI/Chat.lua ns.chatFilterWatch): each call by text,
-- named by the frame it ran for (the test tab, Prat's stand-in, another).
local function WatchFilter(calls)
	local dummy = rawget(_G, "Prat") and rawget(_G, "Prat").DummyFrame
	ns.chatFilterWatch = function(frame, what, text)
		if type(text) ~= "string" then return end
		local list = calls[text]
		if not list then list = {} calls[text] = list end
		if #list >= 12 then return end
		local who = (game and frame == game.tab) and "tab" or (frame == dummy and "prat stand-in")
			or (type(frame) == "table" and frame.GetName and frame:GetName()) or tostring(frame)
		list[#list + 1] = who .. (what == "CHAT_MSG_CHANNEL" and "" or (" " .. tostring(what)))
	end
end

local function Peeked(round, now)
	local cf = round.target
	local untilNow = ns.chatPeekUntil[cf] or 0
	local copy = ns.ChatCopyState and ns.ChatCopyState(cf)
	local alpha = ns.ChatTestAlpha(round.shows) or 0
	if untilNow > round.untilBefore + 0.01 then round.held = true end
	if copy and copy.shown then round.copied = true end
	if alpha > round.alphaBefore + RISE then round.rose = true end
	Log(("round %s +%.2f: peek hold %s, line copy %s, %s alpha %s"):format(round.name, now - round.lineAt,
		untilNow > now and ("%.1fs left"):format(untilNow - now) or "none", tostring(copy and copy.shown),
		round.shows:GetName(), Num(alpha)))
end

-- Why a window reads as up (runs q1c33-q7f7c read 1.00 all through with
-- chat not on screen in the shots): its own and effective alpha, parent,
-- place, and what Cinematic's entry for it last set.
local function AlphaProbe(cf)
	local entry
	for _, e in ipairs(ns.managed or {}) do
		if e.frame == cf then entry = e break end
	end
	local parent = cf:GetParent()
	return ("%s: alpha %s, effective %s, shown %s, visible %s, parent %s (alpha %s), left %s bottom %s,"
		.. " entry %s (applied %s, alpha %s, row %s)"):format(cf:GetName(), Num(cf:GetAlpha()),
		Num(cf:GetEffectiveAlpha()), tostring(cf:IsShown()), tostring(cf:IsVisible()),
		tostring(parent and parent:GetName()), Num(parent and parent:GetEffectiveAlpha()), Num(cf:GetLeft()),
		Num(cf:GetBottom()), entry and "yes" or "none", Num(entry and entry.applied), Num(entry and entry.alpha),
		tostring(entry and entry.row))
end

-- What the run found and set, and the game's events watched.
local function Setup(r)
	cur = r
	local general, combat = rawget(_G, "ChatFrame1"), CombatLogWindow()
	if not (general and combat and ns.ChatTestFilter and ns.ChatTestAlpha) then
		r:Log("no General or Combat Log window, or no chat test hooks: every round skips")
		return
	end
	general.name = general.name or "General"
	combat.name = combat.name or "Combat Log"
	-- (A channel General has, as the game lists it: "General" first.)
	local channel, zoneID
	for index, value in pairs(general.channelList or {}) do
		if type(value) == "string" and (not channel or value == "General") then
			channel, zoneID = value, (general.zoneChannelList or {})[index] or 0
		end
	end
	-- (Rounds G and H: a channel whose row can bring chat up where you stand.
	-- General is "not city" by default, so in a city run q7f7c's General line
	-- never could: Trade there, as a city has it. Its row ticked for the run.)
	local tabChannel, tabZone
	for index, value in pairs(general.channelList or {}) do
		if type(value) == "string" then
			local key = ns.ChannelRowKey and ns.ChannelRowKey(value)
			local now = key and ns.RowOnNow and ns.RowOnNow(key, true)
			-- (Trade by its zone channel id, 2: "Commerce" on a French client.)
			if now and (not tabChannel or (general.zoneChannelList or {})[index] == 2) then
				tabChannel, tabZone = value, (general.zoneChannelList or {})[index] or 0
			end
		end
	end
	-- (The game's channel list as the Channels rows read it: number, name. A
	-- line finds its row by its number when its own name differs, as
	-- "Commerce (local)" for the CommerceLocal row.)
	local listed = { GetChannelList() }
	local pairsText = {}
	for i = 1, #listed - 1 do
		if type(listed[i]) == "number" and type(listed[i + 1]) == "string" then
			pairsText[#pairsText + 1] = listed[i] .. " " .. listed[i + 1]
		end
	end
	r:Log("GetChannelList: " .. table.concat(pairsText, ", "))
	r:Log(("rounds G and H use channel %s (zone %s): the first General has whose row is on here, Trade first")
		:format(tostring(tabChannel or "none: G and H skip"), tostring(tabZone)))
	if tabChannel then
		r:Keep("tabChannel", tabChannel)
		r:Keep("tabChannelWas", ns.db.chatPeekChannelList[tabChannel])
		ns.db.chatPeekChannelList[tabChannel] = true
	end
	ns.debugNoCopyWindow = true
	-- (Chat fades only in CineMode: run q1c33 had it turned off by the kit,
	-- and chat stayed at 1.00 through every round. cineMode = true below
	-- keeps the kit from that; on here if it was off, put back after.)
	local cineWas = ns.IsCineModeOn and ns.IsCineModeOn() or false
	r:Keep("cineWas", cineWas)
	if not cineWas and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	r:Log("CineMode " .. (cineWas and "was on" or "turned on for the run") .. ": now " .. tostring(ns.IsCineModeOn()))
	local selected = Selected()
	r:Keep("selected", selected and selected:GetName() or nil)
	r:Keep("tick", ns.db.chatPeekTypes.tradeskill)
	if channel then
		r:Keep("channel", channel)
		r:Keep("channelWas", ns.db.chatPeekChannelList[channel])
		ns.db.chatPeekChannelList[channel] = true
	end
	ns.db.chatPeekTypes.tradeskill = true
	r:Keep("linesOnly", ns.db.chatPeekLinesOnly)
	-- (Rounds G and H: a docked tab of its own with General's channel, as a
	-- player's "spam" tab. One left from a run that died is used again.)
	local tab, opened
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		local name = GetChatWindowInfo(i)
		-- (Docked only: a closed one keeps its name, run q1c33 found
		-- ChatFrame6 closed and undocked, and no line could reach it.)
		local frame = _G["ChatFrame" .. i]
		if name == "Cinetest" and frame and frame.isDocked then tab = frame end
	end
	local OpenWindow = rawget(_G, "FCF_OpenNewWindow")
	if not tab and channel and OpenWindow then
		local ok, frame = pcall(OpenWindow, "Cinetest", true)
		if ok and type(frame) == "table" then tab, opened = frame, true
		else r:Log("opening the Cinetest tab failed: " .. tostring(frame)) end
	end
	if tab and tabChannel and tab.AddChannel then
		local ok, err = pcall(tab.AddChannel, tab, tabChannel)
		if not ok then r:Log("adding " .. tabChannel .. " to the Cinetest tab failed: " .. tostring(err)) end
		tab.name = "Cinetest"
	end
	r:Keep("testTab", tab and tab:GetName() or nil)
	r:Keep("testTabOpened", opened or nil)
	local args = channel and { "Cinetest", "", "1. " .. channel, "", "", zoneID, 1, channel, 0, 0, "" }
	game = { general = general, combat = combat, channel = channel, rounds = {
		A = { name = "A", select = general, target = combat, event = "CHAT_MSG_TRADESKILLS",
			text = "Cinetest creates Copper Bar.", wantUp = false },
		B = { name = "B", select = combat, target = combat, event = "CHAT_MSG_TRADESKILLS",
			text = "Cinetest creates Copper Bar.", wantUp = true },
		C = { name = "C", select = general, target = general, event = "CHAT_MSG_WHISPER",
			text = "Cinetest whisper", wantUp = true },
		D = { name = "D", select = general, target = general, event = "CHAT_MSG_SYSTEM (real)", real = true,
			whisperTo = "Zzqxcinetest", text = "Cinematic chat test", wantUp = true },
		E = args and { name = "E", select = combat, target = combat, event = "CHAT_MSG_CHANNEL",
			text = "Cinetest General line", args = args, wantUp = false },
		F = args and { name = "F", select = general, target = general, event = "CHAT_MSG_CHANNEL",
			text = "Cinetest General line", args = args, wantUp = true },
		G = (tab and tabChannel) and { name = "G", select = tab, target = tab, event = "CHAT_MSG_CHANNEL (game path)",
			text = "Cinetest channel line in a tab of its own", viaGame = true, wantUp = true },
		H = (tab and tabChannel) and { name = "H", select = tab, target = tab, event = "CHAT_MSG_CHANNEL (game path)",
			text = "Cinetest channel line, lines only flipped", viaGame = true, flipLines = true, wantUp = true },
		-- (I: the player's own setup, as their screenshots show it: a tab made
		-- the game's usual way ("spam"), holding every channel you've joined,
		-- and those channels taken off the main tab for the round. Made in the
		-- round, so A to H run as before.)
		I = tabChannel and { name = "I", spam = true, event = "CHAT_MSG_CHANNEL (game path)",
			text = "Cinetest line in a spam tab with every channel", viaGame = true, wantUp = true },
	}, tab = tab, zoneID = zoneID, tabChannel = tabChannel, tabZone = tabZone, realLines = 0 }
	if tab then
		local list = {}
		for index, value in pairs(tab.channelList or {}) do
			list[#list + 1] = ("%s (zone %s)"):format(tostring(value), tostring((tab.zoneChannelList or {})[index]))
		end
		r:Log(("test tab %s (%s): channels [%s], docked %s"):format(tab:GetName(), opened and "opened" or "found",
			table.concat(list, ", "), tostring(tab.isDocked)))
	end
	local combatChannels = {}
	for _, value in pairs(combat.channelList or {}) do combatChannels[#combatChannels + 1] = tostring(value) end
	r:Log(("channel rounds: General's channel %s (zone id %s), Combat Log's channels [%s], counts as shown there %s")
		:format(tostring(channel or "none: rounds E and F left out"), tostring(zoneID),
		table.concat(combatChannels, ", "),
		tostring(channel and ns.ChatShowsChannel(combat, "1. " .. channel, zoneID, channel))))
	r:Log(("start: chat page %s, show chat on message %s, lines only %s, CineMode %s, in combat %s,"
		.. " other addons: %s"):format(tostring(ns.PageOn("handleChat")), tostring(ns.db.chatPeek),
		tostring(ns.ChatPeekLinesOnly()), tostring(ns.IsCineModeOn()), tostring(InCombatLockdown()), OtherAddons()))
	r:Log("start windows: " .. WindowsText())
	driver:RegisterEvent("CHAT_MSG_TRADESKILLS")
	driver:RegisterEvent("CHAT_MSG_SYSTEM")
	driver:RegisterEvent("CHAT_MSG_CHANNEL")
	driver:SetScript("OnEvent", function(_, event, text, _, _, channelString, _, _, zoneChannelID, number, baseName)
		if not cur then return end
		local plain = type(text) == "string" and not (issecretvalue and issecretvalue(text))
		if event == "CHAT_MSG_CHANNEL" then
			-- (A real one: what the test tab made of it, a frame later. Our
			-- own lines go through the windows, not this event.)
			local g, tab = game, game and game.tab
			-- (Step J's watch: every real line on the selected tab, its line
			-- shown by itself or its window brought up, checked a moment later
			-- (the line's copy is found the frame after it lands).)
			local w = g and g.watch
			if w and tab and #w.lines < 60 and ns.ChatShowsChannel(tab, channelString, zoneChannelID, baseName) then
				-- (Its row on now, or not: run q443c's five misses were all General
				-- in Ironforge, whose row's default rule is "not city": by design.)
				local rowName, rowOn
				if ns.ChatChannelRowNow then rowName, rowOn = ns.ChatChannelRowNow(number, baseName, channelString) end
				local entry = { at = GetTime(), channel = tostring(channelString), text = plain and text or nil,
					fresh = GetTime() + ns.HoldTime("chatPeekTime") - 0.3, row = rowName, rowOn = rowOn,
					rule = rowName and ns.db.frameRules[ns.ChannelRowKey(rowName)] }
				w.lines[#w.lines + 1] = entry
				C_Timer.After(0.15, function()
					entry.held = (ns.chatPeekUntil[tab] or 0) >= entry.fresh
					entry.copied = InCopy(tab, entry.text)
					-- (For a miss: what the copy held and whether the tab counted
					-- as shown, run q7f25's line 6 left only "not up".)
					if not (entry.held or entry.copied) and entry.rowOn then
						local copy = ns.ChatCopyState and ns.ChatCopyState(tab)
						entry.copyLines = copy and copy.lines and table.concat(copy.lines, " || ") or "no copy"
						entry.copyShown = copy and copy.shown
						entry.counts = ns.ChatWindowShown(tab)
						local n = tab:GetNumMessages()
						entry.windowLine = n and n > 0 and tab:GetMessageInfo(n) or nil
						w.missAt = GetTime()
					end
					entry.selected = Selected() == tab
					entry.alpha = ns.ChatTestAlpha(tab)
				end)
			end
			if not (g and tab) or g.realLines >= 12 then return end
			g.realLines = g.realLines + 1
			-- (Held by this line: a hold that ends a full peek time from now,
			-- give or take a frame. Comparing with the hold before it was wrong:
			-- the chat windows can get the event before this frame does, so
			-- "before" already had the new hold, run qf611 read false for every
			-- real line while its shot showed the tab up with them.)
			local fresh = GetTime() + ns.HoldTime("chatPeekTime") - 0.2
			C_Timer.After(0, function()
				if not cur then return end
				local copy = ns.ChatCopyState and ns.ChatCopyState(tab)
				Log(("real channel line %d in %s (base %s, zone %s): test tab shows channel %s, counts as shown %s,"
					.. " selected %s, hold %s, copy %s, alpha %s"):format(g.realLines, tostring(channelString),
					tostring(baseName), tostring(zoneChannelID),
					tostring(ns.ChatShowsChannel(tab, channelString, zoneChannelID, baseName)),
					tostring(ns.ChatWindowShown(tab)), tostring(Selected() == tab),
					tostring((ns.chatPeekUntil[tab] or 0) >= fresh), tostring(copy and copy.shown),
					Num(ns.ChatTestAlpha(tab))))
				if ns.ChatChannelRowNow then
					local rowName, on = ns.ChatChannelRowNow(number, baseName, channelString)
					Log(("  its row: number %s goes by %s, ticked %s, on now %s"):format(tostring(number),
						tostring(rowName), tostring(ns.db.chatPeekChannelList[rowName]), tostring(on)))
				end
			end)
			return
		end
		if event == "CHAT_MSG_SYSTEM" then
			if game and game.real then
				Log(("real system line in (%s); windows: %s"):format(plain and text or "unreadable", WindowsText()))
			end
			return
		end
		-- (The first 5 only: in a city they come several a second, and run
		-- q1c33's log filled with them and stopped in round B.)
		if not game or (game.craftLines or 0) >= 5 then return end
		game.craftLines = (game.craftLines or 0) + 1
		Log(("real crafting line in (%s); selected %s; windows: %s"):format(plain and text or "unreadable",
			tostring(Selected() and Selected():GetName()), WindowsText()))
	end)
	-- Who hides General or its linked panel (Glass hides its frame when
	-- ChatFrame1:Hide() is called): the caller's stack, while a run lasts.
	local panel = ns.chatPeekPanels and ns.chatPeekPanels[general]
	for label, target in pairs({ ["General"] = general, ["General's panel"] = panel or false }) do
		if target and not hidesWatched[target] then
			hidesWatched[target] = true
			for _, method in ipairs({ "Hide", "SetShown" }) do
				if type(target[method]) == "function" then
					hooksecurefunc(target, method, function(_, shown)
						if cur and not (method == "SetShown" and shown) then
							Log(("%s:%s(%s) from %s"):format(label, method, tostring(shown),
								(debugstack(2, 6, 0) or "?"):gsub("\n", " < ")))
						end
					end)
				end
			end
		end
	end
end

-- One round: its tab selected, chat left to fade, the line, two seconds watched.
local function Round(name)
	return function(r)
		cur = r
		local round = game and game.rounds[name]
		if not round then
			return r:Skip(game and "General has no channel: no channel line to send" or "no chat windows or test hooks")
		end
		if round.flipLines then
			ns.db.chatPeekLinesOnly = not ns.db.chatPeekLinesOnly
			r:Log(("round %s: Show just those messages set to %s for this round"):format(name,
				tostring(ns.db.chatPeekLinesOnly)))
		end
		if round.spam and not round.select then
			local general = game.general
			local moved = {}
			for _, value in pairs(general.channelList or {}) do
				if type(value) == "string" then moved[#moved + 1] = value end
			end
			-- (Kept before anything changes: a run that dies puts them back.)
			r:Keep("mainChannels", moved)
			-- (Every channel row ticked Always, as the player has them: run
			-- q3fc2 left CommerceLocal at its default, off, and its line
			-- rightly didn't peek. The rows as they were, put back after.)
			local rowsWas = {}
			for _, value in ipairs(moved) do
				rowsWas[value] = ns.db.chatPeekChannelList[value] == nil and "<nil>" or ns.db.chatPeekChannelList[value]
				ns.db.chatPeekChannelList[value] = true
			end
			r:Keep("rowsWas", rowsWas)
			-- (Each row's rule cleared, as in Papyrus's profile (2026-12-10:
			-- "chan:Général" = ""): no rule decides before the Always tick.)
			local rulesWas = {}
			for _, value in ipairs(moved) do
				local key = ns.ChannelRowKey(value)
				rulesWas[key] = ns.db.frameRules[key] == nil and "<nil>" or ns.db.frameRules[key]
				ns.db.frameRules[key] = ""
			end
			r:Keep("rulesWas", rulesWas)
			local OpenWindow = rawget(_G, "FCF_OpenNewWindow")
			local ok, spam = false, nil
			if OpenWindow then ok, spam = pcall(OpenWindow, "Cinespam") end
			if not (ok and type(spam) == "table") then
				return r:Skip("opening a spam tab failed: " .. tostring(spam))
			end
			r:Keep("spamTab", spam:GetName())
			spam.name = "Cinespam"
			for _, value in ipairs(moved) do
				pcall(spam.AddChannel, spam, value)
				pcall(general.RemoveChannel, general, value)
			end
			local now = {}
			for index, value in pairs(spam.channelList or {}) do
				now[#now + 1] = ("%s (zone %s)"):format(tostring(value), tostring((spam.zoneChannelList or {})[index]))
			end
			local left = {}
			for _, value in pairs(general.channelList or {}) do left[#left + 1] = tostring(value) end
			r:Log(("round I: spam tab %s made, channels [%s], message groups %d; main tab's channels left [%s]")
				:format(spam:GetName(), table.concat(now, ", "), #(spam.messageTypeList or {}), table.concat(left, ", ")))
			round.select, round.target = spam, spam
			game.tab = spam -- (real channel lines logged against it now)
		end
		Select(round.select)
		round.shows = round.select or round.target
		r:Log(("round %s: selected %s (dock says %s)"):format(name, tostring(round.select and round.select:GetName()),
			tostring(Selected() and Selected():GetName())))
		r:Log("round " .. name .. " windows: " .. WindowsText())
		local from = GetTime()
		r:WaitFor(("%s selected. Hands off the mouse and chat while chat fades."):format(tostring(round.select.name)),
			{ handsOff = true, seconds = FADE_WAIT, check = function()
				local now = GetTime()
				local alpha = ns.ChatTestAlpha(round.shows) or 0
				local held = (ns.chatPeekUntil[round.shows] or 0) > now or (ns.chatPeekUntil[round.target] or 0) > now
				return (alpha < FADE_LOW and not held and now > from + 1) or now > from + FADE_WAIT
			end })
		local now = GetTime()
		local alpha = ns.ChatTestAlpha(round.shows) or 0
		round.faded = alpha < FADE_LOW
		r:Log(("round %s: chat %s after %.1fs (alpha %s)"):format(name, round.faded and "faded" or "did NOT fade",
			now - from, Num(alpha)))
		r:Log("round " .. name .. " before the line: " .. AlphaProbe(round.shows))
		C_Timer.After(1, function() if cur then Log("round " .. name .. " +1s: " .. AlphaProbe(round.shows)) end end)
		round.untilBefore = ns.chatPeekUntil[round.target] or 0
		round.alphaBefore = alpha
		round.countsShown = ns.ChatWindowShown(round.target)
		round.lineAt = now
		round.held, round.copied, round.rose = nil, nil, nil
		if round.real then
			-- (From a plain timer, as the old run's OnUpdate sent it: not from
			-- the step's coroutine, whose calls the game can name resume().)
			game.real = true
			C_Timer.After(0, function()
				local Send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
				local ok, err = pcall(Send, round.text, "WHISPER", nil, round.whisperTo)
				Log(("round %s: real whisper to %s sent %s"):format(name, round.whisperTo,
					ok and "ok" or ("FAILED: " .. tostring(err))))
			end)
		elseif round.viaGame then
			-- (Every window that has the event gets it, as the game hands it
			-- out: its own OnEvent runs the filters, then adds or drops the line.)
			local id = GetChannelName(game.tabChannel)
			if type(id) ~= "number" or id < 1 then id = 1 end
			local sent = {}
			for i = 1, NUM_CHAT_WINDOWS or 10 do
				local cf = _G["ChatFrame" .. i]
				local handler = cf and ns.Flag(cf:IsEventRegistered("CHAT_MSG_CHANNEL")) and cf:GetScript("OnEvent")
				if handler then
					local before = cf.GetNumMessages and cf:GetNumMessages()
					local ok, err = pcall(handler, cf, "CHAT_MSG_CHANNEL", round.text, "Cinetest", "",
						("%d. %s"):format(id, game.tabChannel), "", "", game.tabZone or 0, id, game.tabChannel, 0, 0, "", 0,
						false, false, false, false, { userID = 0 })
					local after = cf.GetNumMessages and cf:GetNumMessages()
					sent[#sent + 1] = ("%s %s lines %s->%s"):format(cf:GetName(), ok and "ok" or ("ERROR " .. tostring(err)),
						tostring(before), tostring(after))
				end
			end
			r:Log(("round %s: the line through the game, channel %d. %s: %s"):format(name, id, game.tabChannel,
				table.concat(sent, ", ")))
		elseif round.args then
			ns.ChatTestFilter(round.target, round.event, round.text, unpack(round.args))
		else
			ns.ChatTestFilter(round.target, round.event, round.text, "Cinetest", "", "", "", 0, "", 0, "", 0, 0, "")
		end
		r:Log(("round %s: pretend %s line through the filter for %s (counts as shown %s)"):format(name,
			round.event, round.target:GetName(), tostring(round.countsShown)))
		-- (What chat does, four times a second, while the shot is taken.)
		local ticker = C_Timer.NewTicker(0.25, function()
			if cur and GetTime() <= round.lineAt + WATCH + 0.01 then Peeked(round, GetTime()) end
		end)
		r:Prompt("Watching chat: hands off.", nil, WATCH, nil, true)
		r:Shot(("round %s, a moment after the line"):format(name))
		local left = round.lineAt + WATCH - GetTime()
		if left > 0 then r:Sleep(left) end
		ticker:Cancel()
		game.real = nil
		if round.flipLines then ns.db.chatPeekLinesOnly = not ns.db.chatPeekLinesOnly end
		local up = (round.held or round.copied or round.rose) == true -- (nil isn't false to ==)
		-- (G and H: a hold from this line is the answer. In a city the channel's
		-- own spam keeps chat up, so it never fades first: run qf611 failed
		-- both with the hold set and the tab up in the shots.)
		local pass = (up == round.wantUp) and (round.faded or not round.wantUp or (round.viaGame and round.held == true))
		r:Verdict(pass, ("round %s: wanted chat %s; hold %s, line copy %s, alpha rose %s, faded first %s"):format(
			name, round.wantUp and "up" or "down", tostring(round.held == true), tostring(round.copied == true),
			tostring(round.rose == true), tostring(round.faded)))
	end
end

-- Your tab, the crafting tick and the channel row as they were.
local function PutBack(extra)
	local function Value(v) if v == "<nil>" then return nil end return v end
	driver:UnregisterAllEvents()
	cur, game = nil, nil
	if not (ns.db and ns.db.chatPeekTypes) then return "no chat settings yet" end
	if extra.tick ~= nil then ns.db.chatPeekTypes.tradeskill = Value(extra.tick) end
	local channel = Value(extra.channel)
	if channel and ns.db.chatPeekChannelList then ns.db.chatPeekChannelList[channel] = Value(extra.channelWas) end
	if extra.linesOnly ~= nil then ns.db.chatPeekLinesOnly = Value(extra.linesOnly) end
	local tabChannel = Value(extra.tabChannel)
	if tabChannel and ns.db.chatPeekChannelList then ns.db.chatPeekChannelList[tabChannel] = Value(extra.tabChannelWas) end
	if Value(extra.cineWas) == false and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
		pcall(Cinematic_ToggleCineMode)
	end
	if type(extra.addonsEnabled) == "table" and C_AddOns and C_AddOns.DisableAddOn then
		for _, addon in ipairs(extra.addonsEnabled) do pcall(C_AddOns.DisableAddOn, addon) end
		if C_AddOns.SaveAddOns then pcall(C_AddOns.SaveAddOns) end
	end
	if type(extra.addonsDisabled) == "table" and C_AddOns and C_AddOns.EnableAddOn then
		for _, addon in ipairs(extra.addonsDisabled) do pcall(C_AddOns.EnableAddOn, addon) end
		if C_AddOns.SaveAddOns then pcall(C_AddOns.SaveAddOns) end
	end
	-- (Round I: the main tab's channels back, the spam tab closed.)
	if type(extra.rowsWas) == "table" and ns.db.chatPeekChannelList then
		for name, was in pairs(extra.rowsWas) do ns.db.chatPeekChannelList[name] = Value(was) end
	end
	if type(extra.rulesWas) == "table" and ns.db.frameRules then
		for key, was in pairs(extra.rulesWas) do ns.db.frameRules[key] = Value(was) end
	end
	ns.chatFilterWatch = nil
	local mainBack = "none moved"
	if type(extra.mainChannels) == "table" and _G.ChatFrame1 then
		for _, value in ipairs(extra.mainChannels) do pcall(_G.ChatFrame1.AddChannel, _G.ChatFrame1, value) end
		mainBack = table.concat(extra.mainChannels, ", ") .. " back on the main tab"
	end
	local spamTab = Value(extra.spamTab)
	local CloseSpam = rawget(_G, "FCF_Close")
	if spamTab and _G[spamTab] and CloseSpam then
		local ok, err = pcall(CloseSpam, _G[spamTab])
		mainBack = mainBack .. "; spam tab " .. spamTab .. (ok and " closed" or (" close FAILED: " .. tostring(err)))
	end
	-- (L loaded Quality of Life: left out again from the next reload.)
	if Value(extra.qolWas) == false and ns.SetModuleWanted then ns.SetModuleWanted("qol", false) end
	local selected = Value(extra.selected)
	if selected and _G[selected] then Select(_G[selected]) end
	-- (The Cinetest tab closed only when this run opened it.)
	local testTab = Value(extra.testTab)
	local closed = "kept"
	local CloseWindow = rawget(_G, "FCF_Close")
	if testTab and Value(extra.testTabOpened) and _G[testTab] and CloseWindow then
		local ok, err = pcall(CloseWindow, _G[testTab])
		closed = ok and "closed" or ("close FAILED: " .. tostring(err))
		if selected and _G[selected] then Select(_G[selected]) end
	end
	return ("tab %s, Other players' crafting tick %s, channel row %s %s, lines only %s put back; Cinetest tab %s %s; %s")
		:format(tostring(selected), tostring(Value(extra.tick)), tostring(channel), tostring(Value(extra.channelWas)),
		tostring(Value(extra.linesOnly)), tostring(testTab), closed, mainBack)
end

-- L and N: the tick set (the Quality of life page on with it), the test tab
-- selected, what's saved logged, then the Reload button.
local function TabBeforeReload(r, on)
	local tab = game and game.tab
	if not tab then return r:Skip("no test tab") end
	-- (The tick is Quality of Life's, a part a new install leaves out: loaded
	-- by L's reload when it's out (the test's character had loadQoL = false),
	-- left out again by the put back.)
	if not ns.ModuleLoaded("qol") then
		if on then return r:Verdict(false, "Quality of Life isn't loaded: run L before N in the same run") end
		r:Keep("qolWas", false)
		ns.SetModuleWanted("qol", true)
		r:Log("Quality of Life was left out: loaded from this reload, left out again when the test ends")
	end
	if on then r:Set("handleQuality", true) end
	r:Set("chatKeepTab", on)
	Select(tab)
	local saved = ns.chardb.chatTab
	r:Log(("tick %s (reads %s): selected %s (%s) before the reload, dock says %s; saved %s"):format(tostring(on),
		tostring(ns.Setting("chatKeepTab")), tab:GetName(), tostring(tab.name), tostring(Selected() and Selected():GetName()),
		saved and ("id " .. tostring(saved.id) .. " name " .. tostring(saved.name)) or "none"))
	if on and not (saved and _G["ChatFrame" .. tostring(saved.id)] == tab) then
		r:Verdict(false, "tick on: selecting the test tab didn't save it")
	end
	-- (Read back after the reload: a saved field of its own, cleared there.)
	CinematicDB.chatTabSelectedBefore = tab:GetName()
	r:WaitFor("Click Reload. The test checks which chat tab is selected after it.",
		{ buttons = { { kind = "reload" } }, check = function() return false end })
end

-- M and O: tick off, the game's way (window 1, nothing saved); tick on, the
-- test tab still selected.
local function TabAfterReload(r, on)
	local before = CinematicDB.chatTabSelectedBefore
	CinematicDB.chatTabSelectedBefore = nil
	local now = Selected()
	local nowName = now and now:GetName()
	local saved = ns.chardb.chatTab
	r:Log(("after the reload, Quality of Life loaded %s, tick %s (reads %s): %s selected (%s); before it: %s;"
		.. " restore said %s; saved %s; Prat-3.0 loaded %s"):format(tostring(ns.ModuleLoaded("qol")),
		tostring(ns.db.chatKeepTab), tostring(ns.Setting("chatKeepTab")),
		tostring(nowName), tostring(now and now.name), tostring(before), tostring(ns.chatTabRestored),
		saved and ("id " .. tostring(saved.id) .. " name " .. tostring(saved.name)) or "none",
		tostring(C_AddOns and C_AddOns.IsAddOnLoaded("Prat-3.0"))))
	r:Shot(("the chat tabs after the reload, tick %s"):format(on and "on" or "off"))
	if not before then return r:Skip("the step before it didn't run first in this run") end
	if not ns.ModuleLoaded("qol") then return r:Verdict(false, "Quality of Life still isn't loaded after the reload") end
	if on then
		r:Verdict(nowName == before, ("O: the tab selected before the reload (%s) is %s after it"):format(before,
			nowName == before and "still selected" or ("NOT selected: " .. tostring(nowName))))
	else
		r:Verdict(nowName == "ChatFrame1" and saved == nil, ("M: tick off, window %s selected after the reload"
			.. " (the game's: ChatFrame1), saved tab %s (want none)"):format(tostring(nowName), saved and "kept" or "none"))
	end
end

-- (Written out: the test queue reads step keys from the file, so a run of
-- some rounds, "chattab G H", can be queued.)
local steps = {
	{ key = "A", title = "round A", run = Round("A") },
	{ key = "B", title = "round B", run = Round("B") },
	{ key = "C", title = "round C", run = Round("C") },
	{ key = "D", title = "round D", run = Round("D") },
	{ key = "E", title = "round E", run = Round("E") },
	{ key = "F", title = "round F", run = Round("F") },
	{ key = "G", title = "round G", run = Round("G") },
	{ key = "H", title = "round H", run = Round("H") },
	-- (prat: Prat-3.0 on for the rounds after it, as a player's /cine log had
	-- it (2026-12-10). Run qb4d3 ran I without it: it was off for every
	-- character. Turned on here, one Reload, off again when the test ends.)
	-- (Since 2026-12-10 also the player's other addons that touch chat at
	-- all: BetterBlizzFrames (chat filters, none on channels) and LFG - How
	-- It Should Be (whispers only), as their /cine log had them.)
	{ key = "prat", title = "Prat-3.0 and the player's chat addons loaded", run = function(r)
		local addons = C_AddOns
		if not (addons and addons.GetAddOnInfo and addons.EnableAddOn) then
			return r:Skip("no C_AddOns on this client")
		end
		-- (LayerSwap: Papyrus's /cine log has 1.14.80. It joins a hidden
		-- channel of its own and drops its lines with a chat filter, and joins
		-- or leaves channels as you play. LayerSwap Stealth, installed with
		-- it here, isn't theirs: off for the run.)
		local want = { "Prat-3.0", "BetterBlizzFrames", "LFG - How It Should Be", "LayerSwap" }
		local notTheirs = { "LayerSwapStealth" }
		local offNow = {}
		for _, addon in ipairs(notTheirs) do
			if addons.GetAddOnInfo(addon) and addons.IsAddOnLoaded(addon) then
				addons.DisableAddOn(addon)
				offNow[#offNow + 1] = addon
			end
		end
		if #offNow > 0 then r:Keep("addonsDisabled", offNow) end
		local loaded, off, missing = {}, {}, {}
		for _, addon in ipairs(want) do
			local name = addons.GetAddOnInfo(addon)
			if not name then
				missing[#missing + 1] = addon
			elseif addons.IsAddOnLoaded(addon) then
				loaded[#loaded + 1] = addon .. " " .. tostring(addons.GetAddOnMetadata and addons.GetAddOnMetadata(addon, "Version"))
			else
				off[#off + 1] = addon
			end
		end
		if #missing > 0 then r:Log("not installed here: " .. table.concat(missing, ", ")) end
		if #off == 0 and #offNow == 0 then
			-- (The chat filters in the order they run: one that returns true
			-- stops the rest, so a line LayerSwap drops never reaches ours.)
			local GetFilters = (ChatFrameUtil and ChatFrameUtil.GetMessageEventFilters) or rawget(_G, "ChatFrame_GetMessageEventFilters")
			local order = {}
			local ok, filters = pcall(GetFilters, "CHAT_MSG_CHANNEL")
			if ok and type(filters) == "table" then
				for i, fn in ipairs(filters) do
					local where = debug and debug.getinfo and select(2, pcall(debug.getinfo, fn, "S"))
					if type(where) ~= "table" then where = nil end
					order[#order + 1] = ("%d %s"):format(i, tostring(where and where.short_src or fn):match("AddOns[/\\]([^/\\]+)") or "?")
				end
			end
			r:Log("CHAT_MSG_CHANNEL filters in order: " .. (#order > 0 and table.concat(order, ", ") or "can't read"))
			local channels = { GetChannelList() }
			r:Log("channels joined: " .. table.concat((function()
				local t = {}
				for i = 1, #channels do if type(channels[i]) ~= "boolean" then t[#t + 1] = tostring(channels[i]) end end
				return t
			end)(), " "))
			return r:Verdict(#loaded > 0, "loaded: " .. table.concat(loaded, ", "))
		end
		-- (No character argument, then SaveAddOns: rule forever.addons.enable-no-character.)
		for _, addon in ipairs(off) do addons.EnableAddOn(addon) end
		if addons.SaveAddOns then pcall(addons.SaveAddOns) end
		if #off > 0 then r:Keep("addonsEnabled", off) end
		local changed = {}
		for _, a in ipairs(off) do changed[#changed + 1] = a .. " on" end
		for _, a in ipairs(offNow) do changed[#changed + 1] = a .. " off" end
		r:WaitFor(("Click Reload. For this test: %s; put back when it ends."):format(table.concat(changed, ", ")),
			{ buttons = { { kind = "reload" } }, check = function() return false end })
	end },
	{ key = "I", title = "round I", run = Round("I") },
	-- (P: Papyrus, 2026-12-10, spam tab still selected: "While faded I do
	-- receive some of the messages, just not all of them", the rest found in
	-- the window on hover. Round J's real lines came one at a time. Here
	-- eight lines through every window's own OnEvent (the game's and Prat's
	-- whole path) on the spam tab, faded: four in one frame, four 0.1 s
	-- apart, each by its own sender. Each must be in the tab's line copy, or
	-- the tab held up. Every filter call logged: which frame it ran for (the
	-- tab, Prat's stand-in frame, another), and a copy not made (its line not
	-- found in the window, or taken as already copied nearby).)
	{ key = "P", title = "a burst of eight lines on the spam tab", run = function(r)
		cur = r
		local tab = game and game.tab
		if not (tab and game.rounds.I and game.rounds.I.select == tab) then
			return r:Skip("no spam tab: run round I first in the same run")
		end
		Select(tab)
		local from = GetTime()
		r:Prompt("Waiting for chat to fade: hands off.", nil, FADE_WAIT, nil, true)
		r:WaitFor(nil, { check = function()
			return ((ns.ChatTestAlpha(tab) or 1) < FADE_LOW and (ns.chatPeekUntil[tab] or 0) < GetTime())
				or GetTime() - from > FADE_WAIT
		end })
		r:Log(("P: chat alpha %s after %.1fs, lines only %s"):format(Num(ns.ChatTestAlpha(tab)), GetTime() - from,
			tostring(ns.ChatPeekLinesOnly())))
		local id = GetChannelName(game.tabChannel)
		if type(id) ~= "number" or id < 1 then id = 1 end
		local words = { "amber", "birch", "cobalt", "dune", "ember", "fjord", "garnet", "harbor" }
		local lines, calls = {}, {}
		WatchFilter(calls)
		local function Send(i)
			local text = ("Cinetest burst %s line"):format(words[i])
			local line = { text = text, at = GetTime(), fresh = GetTime() + ns.HoldTime("chatPeekTime") - 0.3 }
			lines[i] = line
			for w = 1, NUM_CHAT_WINDOWS or 10 do
				local cf = _G["ChatFrame" .. w]
				local handler = cf and ns.Flag(cf:IsEventRegistered("CHAT_MSG_CHANNEL")) and cf:GetScript("OnEvent")
				if handler then
					local ok, err = pcall(handler, cf, "CHAT_MSG_CHANNEL", text, "Cinetest" .. words[i], "",
						("%d. %s"):format(id, game.tabChannel), "", "", game.tabZone or 0, id, game.tabChannel, 0, 0, "", 0,
						false, false, false, false, { userID = 0 })
					if not ok then line.err = (line.err and line.err .. "; " or "") .. cf:GetName() .. ": " .. tostring(err) end
				end
			end
			C_Timer.After(0.15, function()
				line.held = (ns.chatPeekUntil[tab] or 0) >= line.fresh
				line.copied = InCopy(tab, text)
			end)
		end
		-- (From plain timers, not the step's coroutine: as round G's line.)
		C_Timer.After(0, function()
			for i = 1, 4 do Send(i) end
			for i = 5, 8 do C_Timer.After((i - 4) * 0.1, function() Send(i) end) end
		end)
		r:Sleep(0.3)
		r:Shot("P: the spam tab a moment into the burst")
		r:Sleep(1.2)
		ns.chatFilterWatch = nil
		local copy = ns.ChatCopyState and ns.ChatCopyState(tab)
		r:Log(("P: line copy shown %s, its lines %d, tab lines %s, alpha %s"):format(tostring(copy and copy.shown),
			copy and copy.lines and #copy.lines or 0, tostring(tab:GetNumMessages()), Num(ns.ChatTestAlpha(tab))))
		local missed = {}
		for i = 1, 8 do
			local line = lines[i]
			if not line then
				missed[#missed + 1] = words[i] .. " (never sent)"
			else
				local inWindow = false
				for k = tab:GetNumMessages(), math.max(1, tab:GetNumMessages() - 20), -1 do
					local m = tab:GetMessageInfo(k)
					if type(m) == "string" and m:find(line.text, 1, true) then inWindow = true break end
				end
				local up = line.copied or line.held
				r:Log(("P line %d %s: in the window %s, its line shown %s, hold %s, filter calls [%s]%s%s"):format(i, words[i],
					tostring(inWindow), tostring(line.copied), tostring(line.held),
					table.concat(calls[line.text] or {}, ", "), line.err and (", ERROR " .. line.err) or "",
					up and "" or "  MISSED"))
				if not up then missed[#missed + 1] = words[i] end
			end
		end
		r:Verdict(#missed == 0, ("P: %d of 8 burst lines came up on the spam tab%s"):format(8 - #missed,
			#missed > 0 and (" (missed: " .. table.concat(missed, ", ") .. ")") or ""))
	end },
	-- (L and M: is the selected tab kept over a /reload? The game's
	-- FloatingChatFrame.lua:523 docks each window at load and selects window
	-- 1, and saves no selected tab: a player's spam tab would be unselected
	-- after every login or reload, unseen while chat is faded in CineMode.)
	-- (Since 2026-12-10 the Keep the chat tab picked tick (chatKeepTab,
	-- UI/ChatCopy.lua): L and M with it off, the game's way (window 1 after
	-- the reload, nothing saved); N and O with it on, the tab kept.)
	{ key = "L", title = "tick off: select the test tab, then reload", run = function(r)
		return TabBeforeReload(r, false)
	end },
	{ key = "M", title = "tick off: the game picks window 1 after the reload", run = function(r)
		return TabAfterReload(r, false)
	end },
	{ key = "N", title = "tick on: select the test tab, then reload", run = function(r)
		return TabBeforeReload(r, true)
	end },
	{ key = "O", title = "tick on: the test tab still picked after the reload", run = function(r)
		return TabAfterReload(r, true)
	end },
	-- (K: each joined channel's row as the game reads it now. Papyrus's and
	-- our French Channels page showed Général ticked Always with no rule and
	-- a green dot, while the saved file held ["chan:Général"] = "not city"
	-- (2026-12-10). Which one decides?)
	{ key = "K", title = "each channel row's rule, live", run = function(r)
		local inCity = ns.IsInCity and ns.IsInCity()
		local values, n, bad = { GetChannelList() }, 0, {}
		local i = 1
		while i <= #values do
			local number, name = values[i], values[i + 1]
			if type(number) == "number" and type(name) == "string" then
				n = n + 1
				local key = ns.ChannelRowKey(name)
				local rule = ns.db.frameRules[key]
				local rowName, on = ns.ChatChannelRowNow(number, name, number .. ". " .. name)
				local test = ns.RuleTest and ns.RuleTest(key)
				r:Log(("K %d. %s (bytes %s): row %s, key %q, rule %q, compiled %s, ticked %s, on now %s, in a city %s, default rule %q")
					:format(number, name, (name:gsub(".", function(c) return ("%02x"):format(c:byte()) end)),
					tostring(rowName), key, tostring(rule), tostring(test ~= nil), tostring(ns.IsChannelPeekOn(name)),
					tostring(on), tostring(inCity), tostring(ns.RULE_DEFAULTS[key])))
				-- (A rule that reads, yet the row's on in a city: the page would
				-- say so too. The point is the pair, logged above.)
				if type(rule) == "string" and rule:find("city") and inCity and on then bad[#bad + 1] = name end
				i = i + ((type(values[i + 2]) == "boolean") and 3 or 2)
			else
				i = i + 1
			end
		end
		r:Verdict(n > 0 and #bad == 0, ("K: %d channels read; rows on in a city despite a city rule: %s")
			:format(n, #bad > 0 and table.concat(bad, ", ") or "none"))
	end },
	-- (J: the player's "some lines show, some don't" with real chat. Round I's
	-- spam tab kept selected for 90 seconds in a city (30 caught two or three
	-- lines, runs q021c, q885a); every real line that
	-- lands in it must come up, as its own line or the window. Needs round I
	-- first in the same run: its tab.)
	{ key = "J", title = "90 s of real channel lines on the spam tab", run = function(r)
		cur = r
		local tab = game and game.tab
		if not (tab and game.rounds.I and game.rounds.I.select == tab) then
			return r:Skip("no spam tab: run round I first in the same run")
		end
		Select(tab)
		game.watch = { lines = {} }
		local calls = {}
		WatchFilter(calls)
		r:Prompt("Watching 90 seconds of real channel lines on the spam tab: hands off.", nil, 90, nil, true)
		-- (A shot as each miss is seen: is its line on screen some other way?)
		local stopAt, shotFor = GetTime() + 90.5, nil
		while GetTime() < stopAt do
			r:Sleep(0.25)
			local missAt = game.watch.missAt
			if missAt and missAt ~= shotFor then
				shotFor = missAt
				r:Shot(("J: a missed line, %.1fs after it was checked"):format(GetTime() - missAt), { before = 0 })
			end
		end
		ns.chatFilterWatch = nil
		local lines = game.watch.lines
		game.watch = nil
		-- (A line counts when its row is on now: it must come up. One whose row
		-- is off here (General's "not city" in a city) must stay down.)
		local wrong, right, held = {}, 0, 0
		for i, e in ipairs(lines) do
			local up = (e.held or e.copied) and true or false
			local want = e.rowOn == true
			if up == want then right = right + 1 else wrong[#wrong + 1] = i end
			if want then held = held + 1 end
			r:Log(("J line %d +%.1fs in %s: row %s (rule %q, on now %s), hold %s, its line shown %s, tab selected %s, alpha %s, filter calls [%s]%s")
				:format(i, e.at - lines[1].at, e.channel, tostring(e.row), tostring(e.rule or ""), tostring(e.rowOn),
				tostring(e.held), tostring(e.copied), tostring(e.selected), Num(e.alpha),
				e.text and table.concat(calls[e.text] or {}, ", ") or "text unreadable",
				up == want and "" or (want and "  MISSED" or "  CAME UP, row off")))
			if e.copyLines then
				r:Log(("  J line %d missed: text %q; tab counts as shown %s; copy shown %s, its lines [%s]; the window's newest line %q")
					:format(i, tostring(e.text), tostring(e.counts), tostring(e.copyShown), e.copyLines,
					tostring(e.windowLine)))
			end
		end
		-- (Lines our filter saw that no tab line was: a LayerSwap hub line its
		-- own filter didn't stop first, say.)
		local onTab, others = {}, 0
		for _, e in ipairs(lines) do if e.text then onTab[e.text] = true end end
		for text, list in pairs(calls) do
			if not onTab[text] and not text:find("^Cinetest") then
				others = others + 1
				if others <= 8 then r:Log(("  J: filter saw a line not on the tab: %q [%s]"):format(text:sub(1, 80), table.concat(list, ", "))) end
			end
		end
		r:Log(("J: %d other line(s) went through our filter"):format(others))
		if #lines == 0 then return r:Skip("no real channel line landed in the spam tab in 90 s (a quiet spot)") end
		r:Verdict(#wrong == 0 and held > 0, ("J: %d of %d real lines on the spam tab did as their row says (%d should come up)%s")
			:format(right, #lines, held, #wrong > 0 and (" (wrong: " .. table.concat(wrong, ", ") .. ")") or ""))
	end },
}

ns.TestKit.Define({
	name = "chattab",
	key = "chattabTest",
	title = "Chat tab test",
	about = "a line in a chat tab you haven't selected (Combat Log crafting) doesn't bring chat up, and a channel line in a selected tab of its own does; eight rounds, hands off",
	needs = "Chat docked with General and the Combat Log (the game's default), out of a fight",
	cineMode = true, -- (chat fades only in CineMode: Setup turns it on)
	files = { "UI/Chat.lua", "UI/ChatCopy.lua" },
	setup = Setup,
	putBack = PutBack,
	steps = steps,
})
