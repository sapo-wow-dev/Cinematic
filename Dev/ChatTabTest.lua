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
	ns.debugNoCopyWindow = true
	local selected = Selected()
	r:Keep("selected", selected and selected:GetName() or nil)
	r:Keep("tick", ns.db.chatPeekTypes.tradeskill)
	if channel then
		r:Keep("channel", channel)
		r:Keep("channelWas", ns.db.chatPeekChannelList[channel])
		ns.db.chatPeekChannelList[channel] = true
	end
	ns.db.chatPeekTypes.tradeskill = true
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
	} }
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
	driver:SetScript("OnEvent", function(_, event, text)
		if not cur then return end
		local plain = type(text) == "string" and not (issecretvalue and issecretvalue(text))
		if event == "CHAT_MSG_SYSTEM" then
			if game and game.real then
				Log(("real system line in (%s); windows: %s"):format(plain and text or "unreadable", WindowsText()))
			end
			return
		end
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
		local up = (round.held or round.copied or round.rose) == true -- (nil isn't false to ==)
		local pass = (up == round.wantUp) and (round.faded or not round.wantUp)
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
	local selected = Value(extra.selected)
	if selected and _G[selected] then Select(_G[selected]) end
	return ("tab %s, Other players' crafting tick %s and channel row %s %s put back"):format(tostring(selected),
		tostring(Value(extra.tick)), tostring(channel), tostring(Value(extra.channelWas)))
end

local steps = {}
for _, name in ipairs({ "A", "B", "C", "D", "E", "F" }) do
	steps[#steps + 1] = { key = name, title = "round " .. name, run = Round(name) }
end

ns.TestKit.Define({
	name = "chattab",
	key = "chattabTest",
	title = "Chat tab test",
	about = "a line in a chat tab you haven't selected (Combat Log crafting) doesn't bring chat up; six rounds, hands off",
	needs = "Chat docked with General and the Combat Log (the game's default), out of a fight",
	files = { "UI/Chat.lua" },
	setup = Setup,
	putBack = PutBack,
	steps = steps,
})
