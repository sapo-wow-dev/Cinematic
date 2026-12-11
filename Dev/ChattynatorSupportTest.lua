-- /cine debug chattynator (dev copy only): Chattynator's chat windows with
-- our fades and chat features (Support/Chattynator.lua). Hands off but for
-- Reload clicks: Chattynator alone with Cinematic first, your addon list
-- back last (only when it wasn't loaded alone already).
--   solo/back  Chattynator alone for the run, then your addons back
--   setup  its windows found and faded by us, its first window the main
--          window's panel, our chat history and copy button standing aside
--   fade   the Chat window row hidden: its windows (and the input box) stay
--          at 0 for 3 s against its own 0.08 s alpha timer; shown: back up
--   flash  a tab set flashing while the row's hidden (it ignores its parent's
--          alpha then, in its Dark and Boxed looks): stays unseen
--   peek   a line through its own message frame brings its first window up
--          in CineMode (the frames our filter saw, logged). The whisper to
--          yourself isn't sent on Forever (UnitName gives a name the game
--          doesn't know): its "No player named" system line is the line,
--          run q76d7; any line but a whisper takes that path.
--   hold   its first window scrolled up holds the chat up (its AtBottom)
--   typing the input box opened in CineMode: its window comes up with it
-- Into CinematicDB.chattynatorSupportTestLog.
local _, ns = ...

local ADDON = "Chattynator"

local function Windows()
	local list = {}
	local handler = rawget(_G, "ChattynatorHyperlinkHandler")
	if type(handler) ~= "table" then return list end
	for _, frame in ipairs({ handler:GetChildren() }) do
		if type(rawget(frame, "ScrollingMessages")) == "table" and type(rawget(frame, "TabsBar")) == "table"
			and frame:GetID() > 0 then
			list[frame:GetID()] = frame
		end
	end
	return list
end
local function First() return Windows()[1] end

local function Effective(frame)
	if type(frame) ~= "table" then return nil end
	local alpha = frame:GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return ns.Flag(frame:IsVisible()) and alpha or 0
end
local function Num(value) return value and ("%.2f"):format(value) or "nil" end

local function Force(key, state)
	ns.db.frameForce[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end

local function CineMode(on)
	if ns.IsCineModeOn and Cinematic_ToggleCineMode and (ns.IsCineModeOn() and true or false) ~= on then
		Cinematic_ToggleCineMode()
	end
end

local function Fields(r, label)
	local window = First()
	local box = rawget(_G, "ChatFrame1EditBox")
	r:Fields(label, {
		window1 = function() return Num(Effective(window)) end,
		window1Own = function() return window and Num(window:GetAlpha()) end,
		inputShown = function() return box and ns.Flag(box:IsShown()) end,
		input = function() return Num(Effective(box)) end,
		peekUntil = function()
			local untilTime = ns.chatPeekUntil[_G.ChatFrame1]
			return untilTime and Num(untilTime - GetTime()) or "none"
		end,
		cineMode = function() return ns.IsCineModeOn and ns.IsCineModeOn() end,
	})
end

-- Ready: its windows made, and our scanner has found the first one (a moment
-- after login). Nothing to set up: it takes the chat over by itself, no
-- installer (Tools/addon-kit/addons/Chattynator.md).
ns.TestKit.DefineAddonReady(ADDON, {
	about = "its chat windows up, the first one found and faded by us",
	ready = function()
		local window = First()
		if not window then return false, "its chat windows aren't made" end
		if not ns.IsFaded(window) then return false, "its first window isn't found by our scanner yet" end
		return ns.Flag(window:IsShown()), "its first window is hidden"
	end,
	make = function(r) r:Sleep(3) end, -- (our scanner finds its windows soon after login)
})

ns.TestKit.Define({
	name = "chattynator",
	key = "chattynatorSupportTest",
	title = "Chattynator support",
	about = "Chattynator's windows, flashing tabs, peeks, scrolled-up hold and typing under our Chat fades, hands off",
	needs = "Chattynator",
	gamepad = false,
	cineMode = true,
	settings = { "handleChat", "chatPeek", "chatHistory", "chatCopyButton" },
	context = function()
		local window = First()
		return ("Chattynator up: %s, windows: %d, first faded by us: %s"):format(tostring(ns.AddonUp(ADDON)),
			#Windows(), tostring(window and ns.IsFaded(window)))
	end,
	putBack = function(extra)
		local was = extra["force:chat"]
		if was ~= nil then Force("chat", was ~= "<nil>" and was or nil) end
		if extra.cineWas ~= nil then CineMode(extra.cineWas) end
		ns.chatFilterWatch = nil
		return "Chat window row and CineMode as they were"
	end,
	steps = {
		{ key = "solo", title = "Chattynator alone with Cinematic", run = function(r)
			if ns.AddonUp(ADDON) and CinematicDB.chattynatorTestSolo then return r:Log("already alone with Cinematic") end
			if not ns.SoloAddons then return r:Fail("no /cine debug solo here (dev copy only)") end
			if type(CinematicDB.soloAddons) == "table" then ns.SoloAddons("off", true) end
			ns.SoloAddons(ADDON, true)
			CinematicDB.chattynatorTestSolo = true
			r:Log("solo for Chattynator: " .. table.concat(CinematicDB.soloAddons and CinematicDB.soloAddons.keep or {}, ", "))
			r:WaitFor("Reload, for Chattynator alone with Cinematic",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "setup", title = "its windows found, linked, ours standing aside", run = function(r)
			if not ns.AddonUp(ADDON) then return r:Fail("Chattynator isn't loaded") end
			r:AddonReady(ADDON)
			r:Keep("force:chat", ns.db.frameForce.chat or "<nil>")
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			local windows, window = Windows(), First()
			r:Log(("%d window(s); first ignores its parent's alpha: %s"):format(#windows,
				tostring(window and window:IsIgnoringParentAlpha())))
			local all = #windows > 0
			for _, each in ipairs(windows) do all = all and ns.IsFaded(each) end
			r:Verdict(all, "every one of its windows is faded by us (Chat window row)")
			r:Verdict(ns.chatPeekPanels[_G.ChatFrame1] == window, "its first window is the main chat window's panel")
			r:Verdict(ns.chatPeekPanels[_G.ChatFrame1EditBox] == window, "and the input box's holder (typing brings it up)")
			r:Verdict(ns.chatPanelAtBottom[window] ~= nil, "its scroll is read for the scrolled-up hold")
			r:Verdict(ns.ChatIsDefault() == false, "chat isn't the game's own (no line copies)")
			r:Verdict(ns.FeatureYieldedTo("chatHistory") == ADDON, "Keep chat history stands aside (its own log)")
			r:Verdict(ns.FeatureYieldedTo("chatCopyButton") == ADDON, "Copy chat button stands aside (its own copy box)")
		end },
		{ key = "fade", title = "Chat window row hidden against its alpha timer, then shown", seconds = 8, run = function(r)
			local window = First()
			if not window then return r:Skip("no Chattynator window") end
			CineMode(false)
			Force("chat", "hide")
			r:Sleep(3) -- (its timer sets the window's alpha 37 times in that)
			Fields(r, "row hidden")
			local hidden, input = Effective(window), Effective(_G.ChatFrame1EditBox)
			r:Verdict(hidden ~= nil and hidden < 0.05, ("its first window stays hidden (%s)"):format(Num(hidden)))
			r:Verdict(input == nil or input < 0.05, ("the input box stays hidden (%s)"):format(Num(input)))
			for id, each in ipairs(Windows()) do
				if id > 1 then
					local alpha = Effective(each)
					r:Verdict(alpha ~= nil and alpha < 0.05, ("its window %d stays hidden (%s)"):format(id, Num(alpha)))
				end
			end
			r:Shot("Chat window row hidden: no Chattynator window")
			Force("chat", "show")
			r:Sleep(1.5)
			Fields(r, "row shown")
			local shown = Effective(window)
			r:Verdict(shown ~= nil and shown > 0.3, ("its first window comes back (%s)"):format(Num(shown)))
			r:Shot("Chat window row shown: its window back")
			Force("chat", nil)
		end },
		{ key = "flash", title = "a flashing tab stays hidden with the row", seconds = 5, run = function(r)
			local window = First()
			local tabs = window and rawget(window.TabsBar, "Tabs")
			local tab = type(tabs) == "table" and tabs[2]
			if type(tab) ~= "table" or type(tab.SetFlashing) ~= "function" then return r:Skip("its first window has no second tab") end
			CineMode(false)
			Force("chat", "hide")
			r:Sleep(1)
			tab:SetFlashing(true)
			r:Sleep(1.5)
			local ignoring = tab:IsIgnoringParentAlpha()
			local alpha = Effective(tab)
			r:Log(("tab 2 flashing: ignores its parent's alpha %s, faded by us %s, seen at %s"):format(
				tostring(ignoring), tostring(ns.IsFaded(tab)), Num(alpha)))
			r:Verdict(alpha ~= nil and alpha < 0.05, ("the flashing tab stays hidden (%s)"):format(Num(alpha)))
			r:Shot("a flashing tab with the Chat window row hidden: nothing")
			tab:SetFlashing(false)
			Force("chat", nil)
		end },
		{ key = "peek", title = "a line through its message frame brings its window up (hands off)", seconds = 10, run = function(r)
			local window = First()
			if not window then return r:Skip("no Chattynator window") end
			r:Set("handleChat", true)
			r:Set("chatPeek", true)
			Force("chat", nil)
			CineMode(true)
			ns.chatPeekUntil[_G.ChatFrame1] = nil
			r:Sleep(2)
			local before = Effective(window)
			-- (Every frame our filter is run with: Chattynator's own message frame,
			-- and ChatFrame1, which keeps whispers.)
			local seen = {}
			ns.chatFilterWatch = function(frame, event)
				local name = type(frame) == "table" and frame.GetName and frame:GetName() or "unnamed"
				local own = type(frame) == "table" and type(rawget(frame, "GetMessageRaw")) == "function"
				seen[#seen + 1] = ("%s%s %s"):format(name or "unnamed", own and " (its message frame)" or "", tostring(event))
			end
			local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
			local me = UnitName("player")
			send("Cinematic test: a whisper for Chattynator", "WHISPER", nil, me)
			r:Sleep(2)
			ns.chatFilterWatch = nil
			Fields(r, "after the whisper")
			r:Log("filter saw: " .. (#seen > 0 and table.concat(seen, "; ") or "nothing"))
			local viaOwn = false
			for _, line in ipairs(seen) do viaOwn = viaOwn or line:find("its message frame", 1, true) ~= nil end
			-- (ChatFrame1 keeps whispers, so it peeks too: its message frame's call
			-- is the one every other kind of line takes.)
			r:Verdict(viaOwn, "our filter ran with its message frame (the path every non-whisper line takes)")
			local after = Effective(window)
			r:Log(("its first window %s before, %s after"):format(Num(before), Num(after)))
			if before == nil or before > 0.3 then
				r:Log("its window was up before the whisper (the Chat window row shows in CineMode here): no peek to see")
			end
			r:Verdict((ns.chatPeekUntil[_G.ChatFrame1] or 0) > GetTime(), "the whisper peeks the main chat window")
			r:Verdict(after ~= nil and after > 0.3, ("its first window comes up (%s)"):format(Num(after)))
			r:Shot("a whisper in CineMode: Chattynator's window up")
			CineMode(false)
		end },
		{ key = "hold", title = "scrolled up in its window holds the chat up", run = function(r)
			local window = First()
			local messages = window and rawget(window, "ScrollingMessages")
			if type(messages) ~= "table" then return r:Skip("no Chattynator window") end
			r:Set("handleChat", true)
			local cf, now = _G.ChatFrame1, GetTime()
			local had = rawget(messages, "AtBottom")
			r:Log("its own answer now: " .. tostring(messages:AtBottom()))
			ns.chatPeekUntil[cf] = nil
			messages.AtBottom = function() return false end
			ns.HoldScrolledChat(now)
			local held = ns.chatPeekUntil[cf]
			messages.AtBottom = function() return true end
			ns.chatPeekUntil[cf] = nil
			ns.HoldScrolledChat(now)
			local notHeld = ns.chatPeekUntil[cf]
			messages.AtBottom = had
			ns.chatPeekUntil[cf] = nil
			r:Log(("scrolled up: held until +%s; at the bottom: %s"):format(held and Num(held - now) or "nil", tostring(notHeld)))
			r:Verdict(held ~= nil and held > now and notHeld == nil, "scrolled up holds the chat up, at the bottom doesn't")
		end },
		{ key = "typing", title = "the input box opened in CineMode brings its window (hands off)", seconds = 6, run = function(r)
			local window, box = First(), _G.ChatFrame1EditBox
			if not (window and box) then return r:Skip("no Chattynator window or input box") end
			local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or rawget(_G, "ChatFrame_OpenChat")
			local close = (ChatFrameUtil and ChatFrameUtil.DeactivateChat) or rawget(_G, "ChatEdit_DeactivateChat")
			if not (open and close) then return r:Skip("no way to open the input box here") end
			Force("chat", nil)
			CineMode(true)
			ns.chatPeekUntil[_G.ChatFrame1] = nil
			r:Sleep(2)
			open("")
			r:Sleep(1.5)
			Fields(r, "typing")
			local up, input = Effective(window), Effective(box)
			r:Shot("typing in CineMode: Chattynator's window and the input box up")
			pcall(close, box)
			r:Verdict(input ~= nil and input > 0.3, ("the input box shows (%s)"):format(Num(input)))
			r:Verdict(up ~= nil and up > 0.3, ("its window comes up with it (%s)"):format(Num(up)))
			CineMode(false)
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.chattynatorTestSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.chattynatorTestSolo = nil
			ns.SoloAddons("off", true)
			r:Log("addon list put back")
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})
