-- /cine debug eqolchat (dev copy only): EnhanceQoL's chat window with our
-- fades and chat features (Support/EnhanceQoLChat.lua). Hands off but for
-- Reload clicks: EnhanceQoL alone with Cinematic first (its module
-- EnhanceQoLChatSocial loads at login), its window turned on by this test
-- (its own saved flag and call: Tools/addon-kit/addons/EnhanceQoLChat.md),
-- then turned off again and a reload, then your addon list back.
--   solo/back  EnhanceQoL alone for the run, then your addons back
--   setup  the window on; its window and prompt line found and faded by us,
--          its window the main window's panel, our chat history and copy
--          button standing aside, the Load refusal's words
--   probe  (one wide look, for what the notes still call not known) the
--          frames of the window by name and field, what is parented where,
--          what each game chat part did, every visible frame under the window
--   fade   the Chat window row hidden: nothing of its window visible for 3 s
--          against its own SetAlpha; shown: back up
--   tabs   a tab detached into a window of its own: hidden with the row too,
--          docked again after
--   peek   a line brings its window up in CineMode
--   hold   its window scrolled up holds the chat up
--   typing the input box opened in CineMode: its window comes up with it
--   off    the window turned off and a reload: the game's chat back, nothing
--          of ours still claiming a window
-- Into CinematicDB.eqolChatSupportTestLog.
local _, ns = ...

local ADDON = "EnhanceQoLChatSocial"

local function Root() return rawget(_G, "EnhanceQoL") end
local function Chat()
	local root = Root()
	return type(root) == "table" and rawget(root, "ChatFramePrototype") or nil
end
local function Window()
	local chat = Chat()
	return type(chat) == "table" and rawget(chat, "frame") or rawget(_G, "EQOLChatFramePrototype")
end
local function Field(name)
	local chat = Chat()
	return type(chat) == "table" and rawget(chat, name) or nil
end

local function Effective(frame)
	if type(frame) ~= "table" or not frame.GetEffectiveAlpha then return nil end
	local alpha = frame:GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return ns.Flag(frame:IsVisible()) and alpha or 0
end
local function Num(value) return value and ("%.2f"):format(value) or "nil" end
local function Name(frame)
	if type(frame) ~= "table" then return tostring(frame) end
	local name = frame.GetName and frame:GetName()
	return name or ("<" .. (frame.GetObjectType and frame:GetObjectType() or "?") .. ">")
end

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

-- Every visible frame under frame (a window's children, to the depth asked),
-- seen above 0.05 right now: { "name alpha" }. The window's own tabs, toolbar,
-- scroll bar and input all count: whatever part its fade or ours misses shows.
local function VisibleUnder(frame, depth, found)
	found = found or {}
	if type(frame) ~= "table" or not frame.GetChildren or depth < 0 then return found end
	for _, child in ipairs({ frame:GetChildren() }) do
		local alpha = Effective(child)
		if alpha and alpha > 0.05 and child:GetWidth() > 1 then
			found[#found + 1] = ("%s %s%s"):format(Name(child), Num(alpha),
				child:IsIgnoringParentAlpha() and " (ignores parent)" or "")
		end
		VisibleUnder(child, depth - 1, found)
	end
	return found
end

local function Fields(r, label)
	local window = Window()
	local box = rawget(_G, "ChatFrame1EditBox")
	r:Fields(label, {
		window = function() return Num(Effective(window)) end,
		windowOwn = function() return window and Num(window:GetAlpha()) end,
		prompt = function() return Num(Effective(Field("input"))) end,
		inputShown = function() return box and ns.Flag(box:IsShown()) end,
		input = function() return Num(Effective(box)) end,
		menuButton = function() return Num(Effective(rawget(_G, "ChatFrameMenuButton"))) end,
		peekUntil = function()
			local untilTime = ns.chatPeekUntil[_G.ChatFrame1]
			return untilTime and Num(untilTime - GetTime()) or "none"
		end,
		cineMode = function() return ns.IsCineModeOn and ns.IsCineModeOn() end,
	})
end

-- Its saved flag: the window on (db.chatPrototypeEnabled, EnhanceQoL's
-- profile table) and its own call that makes the window now; off takes a reload.
local function DB()
	local root = Root()
	local db = type(root) == "table" and rawget(root, "db")
	return type(db) == "table" and db or nil
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "EnhanceQoL's chat window turned on (Chat Window setting), made and found by us",
	ready = function()
		if not ns.AddonUp(ADDON) then return false, "EnhanceQoL's chat module isn't loaded" end
		local chat = Chat()
		if not (chat and rawget(chat, "active") == true) then return false, "its chat window is off (Chat Window setting)" end
		local window = Window()
		if not window then return false, "its window isn't made" end
		if not ns.IsFaded(window) then return false, "its window isn't found by our scanner yet" end
		return ns.Flag(window:IsShown()), "its window is hidden"
	end,
	make = function(r)
		local db, chat = DB(), Chat()
		if not (db and chat and type(chat.ApplyEnabled) == "function") then return r:Fail("no EnhanceQoL chat object to turn on") end
		r:Keep("eqolChatWas", db.chatPrototypeEnabled == nil and "<nil>" or tostring(db.chatPrototypeEnabled))
		db.chatPrototypeEnabled = true
		chat:ApplyEnabled() -- (its own call: Attach, the window made and shown)
		r:Sleep(3) -- (our scanner finds the window soon after)
	end,
	putBack = function(extra)
		local was = extra.eqolChatWas
		local db = DB()
		if was and db then
			db.chatPrototypeEnabled = was ~= "<nil>" and (was == "true") or nil
			if was ~= "true" then return "its window flag back to off: it goes with the next reload (its own rule)" end
		end
		return "its window flag as it was"
	end,
	guide = { "In the game's Options > AddOns > Enhance QoL > Chat Window, tick the chat window setting, then /reload" },
})

local function Solo(r)
	if ns.AddonUp(ADDON) and CinematicDB.eqolChatTestSolo then return r:Log("already alone with Cinematic") end
	if not ns.SoloAddons then return r:Fail("no /cine debug solo here (dev copy only)") end
	if type(CinematicDB.soloAddons) == "table" then ns.SoloAddons("off", true) end
	ns.SoloAddons("EnhanceQoL", true)
	CinematicDB.eqolChatTestSolo = true
	r:Log("solo for EnhanceQoL: " .. table.concat(CinematicDB.soloAddons and CinematicDB.soloAddons.keep or {}, ", "))
	r:WaitFor("Reload, for EnhanceQoL alone with Cinematic",
		{ check = function() return false end, buttons = { { kind = "reload" } } })
end

ns.TestKit.Define({
	name = "eqolchat",
	key = "eqolChatSupportTest",
	title = "EnhanceQoL chat window support",
	about = "EnhanceQoL's own chat window, its detached tab, peeks and typing under our Chat fades, hands off",
	needs = "EnhanceQoL",
	gamepad = false,
	cineMode = true,
	settings = { "handleChat", "chatPeek", "chatHistory", "chatCopyButton" },
	context = function()
		local window = Window()
		return ("EnhanceQoL chat module up: %s, window on: %s, window faded by us: %s"):format(tostring(ns.AddonUp(ADDON)),
			tostring(Chat() and rawget(Chat(), "active") == true), tostring(window and ns.IsFaded(window)))
	end,
	putBack = function(extra)
		local was = extra["force:chat"]
		if was ~= nil then Force("chat", was ~= "<nil>" and was or nil) end
		if extra.cineWas ~= nil then CineMode(extra.cineWas) end
		ns.chatFilterWatch = nil
		return "Chat window row and CineMode as they were"
	end,
	steps = {
		{ key = "solo", title = "EnhanceQoL alone with Cinematic", run = Solo },
		{ key = "setup", title = "its window on, found, linked, ours standing aside", run = function(r)
			if not ns.AddonUp(ADDON) then return r:Fail("EnhanceQoL's chat module isn't loaded") end
			r:Keep("force:chat", ns.db.frameForce.chat or "<nil>")
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			r:AddonReady(ADDON)
			local window, receiver = Window(), rawget(_G, "EQOLChatLinkReceiver")
			r:Verdict(window ~= nil and ns.IsFaded(window), "its window (EQOLChatFramePrototype) is faded by us (Chat window row)")
			local prompt = Field("input")
			r:Verdict(prompt ~= nil and ns.IsFaded(prompt), "its prompt line (it ignores the window's alpha) is faded by us too")
			r:Verdict(ns.chatPeekPanels[_G.ChatFrame1] == window, "its window is the main chat window's panel")
			r:Verdict(ns.chatPeekPanels[_G.ChatFrame1EditBox] == window, "and the input box's holder (typing brings it up)")
			r:Verdict(ns.chatPanelAtBottom[window] ~= nil, "its scroll is read for the scrolled-up hold")
			r:Verdict(ns.ChatIsDefault() == false, "chat isn't the game's own (no line copies)")
			r:Verdict(ns.FeatureYieldedTo("chatHistory") ~= nil, "Keep chat history stands aside (its own log)")
			r:Verdict(ns.FeatureYieldedTo("chatCopyButton") ~= nil, "Copy chat button stands aside (its own copy box)")
			-- B44's refusal: the receiver holds the game's chat menu button.
			local held = receiver and ns.HeldBuiltIn(receiver)
			local said = receiver and ns.HeldRowMessage("EQOLChatLinkReceiver", held)
			r:Log("Load on EQOLChatLinkReceiver says: " .. tostring(said))
			r:Verdict(type(said) == "string" and not said:find("HUD page", 1, true) and said:find("/cine find row:", 1, true) ~= nil,
				"the refusal names the row's real place and its /cine find id")
		end },
		{ key = "probe", title = "one wide look at the window's frames", run = function(r)
			local chat, window, receiver = Chat(), Window(), rawget(_G, "EQOLChatLinkReceiver")
			if not (chat and window) then return r:Skip("no window") end
			-- Its chat object's fields: names and kinds only, to find the tabs and the rest.
			local keys = {}
			for key, value in pairs(chat) do
				local kind = type(value)
				if kind == "table" and value.GetObjectType then kind = "frame:" .. tostring(value:GetObjectType()) end
				if kind ~= "function" then keys[#keys + 1] = tostring(key) .. "=" .. kind end
			end
			table.sort(keys)
			r:Log("chat fields: " .. table.concat(keys, " "))
			local function Describe(label, frame)
				if type(frame) ~= "table" or not frame.GetParent then return r:Log("  " .. label .. ": none") end
				local parent = frame:GetParent()
				r:Log(("  %s: %s parent %s shown %s visible %s alpha %s effective %s ignoresParent %s strata %s"):format(label, Name(frame),
					Name(parent), tostring(frame:IsShown()), tostring(frame:IsVisible()), Num(frame:GetAlpha()),
					Num(frame:GetEffectiveAlpha()), tostring(frame:IsIgnoringParentAlpha()), tostring(frame:GetFrameStrata())))
			end
			Describe("receiver", receiver)
			Describe("window", window)
			for _, field in ipairs({ "input", "header", "toolbar", "body", "viewport", "borderFrame" }) do
				Describe(field, rawget(chat, field))
			end
			for _, name in ipairs({ "ChatFrame1", "ChatFrame1Tab", "ChatFrame1EditBox", "ChatFrameMenuButton", "ChatFrameChannelButton",
				"QuickJoinToastButton", "GeneralDockManager", "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton" }) do
				Describe(name, rawget(_G, name))
			end
			-- What is under the receiver and the window (children by name, kind and parent).
			local children = {}
			for _, child in ipairs({ receiver and receiver:GetChildren() }) do
				children[#children + 1] = ("%s(%s%s)"):format(Name(child), child:GetObjectType(), ns.IsFaded(child) and ", faded by us" or "")
			end
			r:Log("receiver children: " .. table.concat(children, " "))
			local own = {}
			for _, child in ipairs({ window:GetChildren() }) do
				own[#own + 1] = ("%s(%s%s%s)"):format(Name(child), child:GetObjectType(), child:IsIgnoringParentAlpha() and ", ignores parent" or "",
					ns.IsFaded(child) and ", faded by us" or "")
			end
			r:Log("window children: " .. table.concat(own, " "))
			local db = DB()
			r:Log(("its settings: enabled %s, saveMessages (log) %s, fade %s, inputAlwaysVisible %s"):format(
				tostring(db and db.chatPrototypeEnabled), tostring(chat.BehaviorValue and chat:BehaviorValue("saveMessages")),
				tostring(chat.BehaviorValue and chat:BehaviorValue("fade")), tostring(chat.BehaviorValue and chat:BehaviorValue("inputAlwaysVisible"))))
			-- Which of our rows hold its frames now (managed entries under the window).
			local held = {}
			for _, entry in ipairs(ns.managed) do
				local frame = entry.frame
				local up, depth = frame, 0
				while up and depth < 12 do
					if up == window then held[#held + 1] = ("%s group %s"):format(Name(frame), tostring(entry.group)) break end
					up = up.GetParent and up:GetParent() or nil
					depth = depth + 1
				end
			end
			r:Log("our managed frames under the window: " .. (#held > 0 and table.concat(held, "; ") or "none"))
			-- What the mouse brings (hover groups) and the Why window's entry for it.
			for _, entry in ipairs(ns.managed) do
				if entry.frame == window then
					r:Log(("our entry for the window: group %s, row %s, name %s"):format(tostring(entry.group),
						tostring(ns.HoverRowFor(entry)), tostring(entry.name)))
				end
			end
			r:Log("visible under the window now: " .. table.concat(VisibleUnder(window, 6), "; "))
			r:Shot("EnhanceQoL's chat window as it is")
		end },
		{ key = "fade", title = "Chat window row hidden against its own alpha, then shown", seconds = 9, run = function(r)
			local window = Window()
			if not window then return r:Skip("no window") end
			CineMode(false)
			Force("chat", "hide")
			r:Sleep(1.5)
			-- Its own wake: back to full, as its idle fade does.
			window:SetAlpha(1)
			local prompt = Field("input")
			if prompt then prompt:SetAlpha(1) end
			r:Sleep(1.5)
			Fields(r, "row hidden")
			local hidden = Effective(window)
			r:Verdict(hidden ~= nil and hidden < 0.05, ("its window stays hidden (%s)"):format(Num(hidden)))
			local left = VisibleUnder(window, 6)
			r:Log("still visible under it: " .. (#left > 0 and table.concat(left, "; ") or "nothing"))
			r:Verdict(#left == 0, "nothing under its window is visible")
			r:Verdict(Effective(prompt) == nil or Effective(prompt) < 0.05, ("its prompt line stays hidden (%s)"):format(Num(Effective(prompt))))
			r:Shot("Chat window row hidden: no EnhanceQoL window")
			Force("chat", "show")
			r:Sleep(1.5)
			Fields(r, "row shown")
			local shown = Effective(window)
			r:Verdict(shown ~= nil and shown > 0.3, ("its window comes back (%s)"):format(Num(shown)))
			r:Shot("Chat window row shown: its window back")
			Force("chat", nil)
		end },
		{ key = "tabs", title = "a tab in a window of its own is hidden with the row too", seconds = 8, run = function(r)
			local chat = Chat()
			if not (chat and chat.GetChatTabs and chat.DetachChatTab and chat.DockChatTab) then return r:Skip("no tab functions") end
			local list = chat:GetChatTabs(true)
			local tab = type(list) == "table" and list[1]
			if not tab then return r:Skip("no tab to detach") end
			CineMode(false)
			Force("chat", nil)
			local ok, err = pcall(chat.DetachChatTab, chat, tab)
			r:Log("detach tab 1: " .. tostring(ok) .. " " .. tostring(ok and "" or err))
			r:Sleep(2.5) -- (our scanner finds the new window)
			local detached = rawget(chat, "detachedWindows")
			local window = type(detached) == "table" and detached[tab]
			r:Verdict(window ~= nil and ns.IsFaded(window), "the detached window is found and faded by us")
			if window then
				Force("chat", "hide")
				r:Sleep(2)
				local alpha = Effective(window)
				r:Verdict(alpha ~= nil and alpha < 0.05, ("the detached window is hidden with the row (%s)"):format(Num(alpha)))
				r:Shot("Chat window row hidden: the detached tab's window too")
				Force("chat", "show")
				r:Sleep(1.5)
				local back = Effective(window)
				r:Verdict(back ~= nil and back > 0.3, ("and back with it (%s)"):format(Num(back)))
				r:Shot("Chat window row shown: the detached tab's window up")
				Force("chat", nil)
				pcall(chat.DockChatTab, chat, window)
			end
		end },
		{ key = "peek", title = "a line brings its window up in CineMode (hands off)", seconds = 10, run = function(r)
			local window = Window()
			if not window then return r:Skip("no window") end
			r:Set("handleChat", true)
			r:Set("chatPeek", true)
			Force("chat", nil)
			CineMode(true)
			ns.chatPeekUntil[_G.ChatFrame1] = nil
			r:Sleep(2)
			local before = Effective(window)
			local seen = {}
			ns.chatFilterWatch = function(frame, event)
				seen[#seen + 1] = ("%s %s"):format(Name(frame), tostring(event))
			end
			local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
			send("Cinematic test: a whisper for the EnhanceQoL window", "WHISPER", nil, UnitName("player"))
			r:Sleep(2)
			ns.chatFilterWatch = nil
			Fields(r, "after the whisper")
			r:Log("filter saw: " .. (#seen > 0 and table.concat(seen, "; ") or "nothing"))
			r:Log(("its window %s before, %s after"):format(Num(before), Num(Effective(window))))
			r:Verdict((ns.chatPeekUntil[_G.ChatFrame1] or 0) > GetTime(), "the line peeks the main chat window")
			local after = Effective(window)
			r:Verdict(after ~= nil and after > 0.3, ("its window comes up (%s)"):format(Num(after)))
			r:Shot("a line in CineMode: EnhanceQoL's window up")
			CineMode(false)
		end },
		{ key = "hold", title = "scrolled up in its window holds the chat up", run = function(r)
			local chat, window = Chat(), Window()
			if not (chat and window) then return r:Skip("no window") end
			r:Set("handleChat", true)
			local cf, now = _G.ChatFrame1, GetTime()
			local had = rawget(chat, "offset")
			rawset(chat, "offset", 3)
			ns.chatPeekUntil[cf] = nil
			ns.HoldScrolledChat(now)
			local held = ns.chatPeekUntil[cf]
			rawset(chat, "offset", 0)
			ns.chatPeekUntil[cf] = nil
			ns.HoldScrolledChat(now)
			local notHeld = ns.chatPeekUntil[cf]
			rawset(chat, "offset", had)
			ns.chatPeekUntil[cf] = nil
			r:Log(("scrolled up: held until +%s; at the bottom: %s"):format(held and Num(held - now) or "nil", tostring(notHeld)))
			r:Verdict(held ~= nil and held > now and notHeld == nil, "scrolled up holds the chat up, at the bottom doesn't")
		end },
		{ key = "typing", title = "the input box opened in CineMode brings its window (hands off)", seconds = 6, run = function(r)
			local window, box = Window(), _G.ChatFrame1EditBox
			if not (window and box) then return r:Skip("no window or input box") end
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
			r:Shot("typing in CineMode: EnhanceQoL's window and the input box up")
			pcall(close, box)
			r:Verdict(input ~= nil and input > 0.3, ("the input box shows (%s)"):format(Num(input)))
			r:Verdict(up ~= nil and up > 0.3, ("its window comes up with it (%s)"):format(Num(up)))
			CineMode(false)
		end },
		{ key = "off", title = "the window turned off and a reload", run = function(r)
			local db, chat = DB(), Chat()
			if not (db and chat) then return r:Skip("no window to turn off") end
			CineMode(false)
			Force("chat", nil)
			db.chatPrototypeEnabled = false
			pcall(chat.ApplyEnabled, chat) -- (its own rule: it asks for a reload)
			r:Log("window flag off; its answer: reload asked for")
			CinematicDB.eqolChatTestOff = true
			r:WaitFor("Reload, for the window to be off", { check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "after", title = "after the reload: the game's chat back, nothing of ours on a window", run = function(r)
			if not CinematicDB.eqolChatTestOff then return r:Skip("the off step didn't run") end
			CinematicDB.eqolChatTestOff = nil
			local chat = Chat()
			r:Log(("window active %s, EQOLChatFramePrototype %s"):format(tostring(chat and rawget(chat, "active")), tostring(rawget(_G, "EQOLChatFramePrototype"))))
			r:Verdict(not (chat and rawget(chat, "active") == true), "its window is off")
			local cf = _G.ChatFrame1
			r:Verdict(cf ~= nil and ns.Flag(cf:IsVisible()), "the game's chat window is visible again")
			r:Verdict(ns.ChatIsDefault() == true, "chat is the game's own again")
			r:Verdict(ns.FeatureYieldedTo("chatHistory") == nil and ns.FeatureYieldedTo("chatCopyButton") == nil,
				"Keep chat history and the Copy chat button play again")
			local box = _G.ChatFrame1EditBox
			r:Log(("ChatFrame1EditBox parent: %s"):format(box and Name(box:GetParent()) or "nil"))
			r:Shot("the window off: the game's chat")
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.eqolChatTestSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.eqolChatTestSolo = nil
			ns.SoloAddons("off", true)
			r:Log("addon list put back")
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})
