-- /cine debug chatstyle: Interface > Chat > Style (Style/ChatStyle.lua, Style/ChatPage.lua) in the game. Offline
-- (Tools/offline/chatstyle.lua, chatstylepage.lua) every choice is right on stand-in windows; here what only the game shows.
--   1 page      both views in four looks: they fit, nothing covers anything, seen in full (PASS/FAIL), shots
--   2 controls  every control clicked, then Undone (PASS/FAIL)
--   3 lines     pretend lines in your chat window: each choice, and Full again; the short link's menu; your channels'
--               numbers for the letters (log), which lines are locked (log), ms a line
--   4 whisper   a whisper to yourself in a window of its own, opened by the game: dressed, its lines short (PASS/FAIL), a shot
--   5 back      each background, the mouse's fade on it, and the game's back whole (PASS/FAIL), shots
--   6 tabs      Plain, another tab picked and back, the game's again (PASS/FAIL), shots
--   7 text      a font of ours with Russian in it, a text size set by the game, outline, no shadow, all back (PASS/FAIL), shots
--   8 reload    everything on, a /reload (your click)
--   9 after     all of it there after the login; the lines Keep history brought back short too (PASS/FAIL), a shot
--  10 cine      CineMode on: the background fades with chat; Show just those messages shows the short name (PASS/FAIL)
--  11 fight     any fight, about 10 s: lines as they come, nothing blocked in it or after (PASS/FAIL)
-- Your settings, whisper setting and text size are kept first and put back; the pretend lines leave Keep history's.
-- Into CinematicDB.chatStyleTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local LOOKS = { "chatLookNames", "chatLookBack", "chatLookTabs", "chatLookFont", "chatLookOutline", "chatLookShadow" }
local MARK = "Cinetest" -- (in every pretend line)
local GENERAL = "|Hchannel:channel:1|h[1. General - Wetlands]|h "

-- (A verdict, and what it saw.)
local function V(r, ok, text, more) return r:Verdict(ok, text .. (more ~= nil and " (" .. tostring(more):gsub("|", "||") .. ")" or "")) end
local function Snap()
	local made = {}
	for _, key in ipairs(LOOKS) do made[key] = tostring(ns.db[key]) end
	return made
end
local function Diff(a, b)
	local words = {}
	for key in pairs(a) do if a[key] ~= b[key] then words[#words + 1] = key .. ": " .. a[key] .. " > " .. b[key] end end
	return words
end
-- The page on, its settings the game's but these.
local function State(r, looks)
	for _, key in ipairs({ "styleGeneral", "showInChat", "chatStyle" }) do r:Set(key, true) end
	for _, key in ipairs(LOOKS) do
		local value = looks and looks[key]
		if value == nil then value = ns.DEFAULTS[key] end
		r:Set(key, value)
	end
	ns.RefreshChatStyle()
end
local function Open(r)
	local P = ns.chatPage
	if not P then r:Skip("no page: Style left out") return nil end
	ns.OpenOptions(P.PAGE)
	local up = r:WaitStable(function() return P.under and P.under:IsVisible() end, 0.3, 6, 0.1)
	if not V(r, up, "the page is up") then return nil end
	return P
end
local function Rows(P, view)
	local list = {}
	for _, box in ipairs(P.pages[view].boxes) do for _, frame in ipairs(box.rows) do list[#list + 1] = frame end end
	return list
end
local function Close(r)
	if _G.SettingsPanel and _G.SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
	r:Sleep(0.5)
end
local function One() return _G.ChatFrame1 end
local function Newest(chatFrame)
	local entry = chatFrame.historyBuffer and chatFrame.historyBuffer:GetEntryAtIndex(1)
	local text = entry and entry.message
	if type(text) ~= "string" or ns.IsSecret and ns.IsSecret(text) or issecretvalue and issecretvalue(text) then return nil end
	return text
end
local function Say(chatFrame, tag, words)
	chatFrame:AddMessage(tag .. "|Hplayer:" .. MARK .. "|h[" .. MARK .. "]|h: " .. words, 1, 0.75, 0.75)
	return Newest(chatFrame)
end
-- What a window's background, tab and letters are now, in words that compare.
local PIECES = { "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight", "HighlightLeft", "HighlightMiddle", "HighlightRight" }
local function Dress(chatFrame)
	local name, words = chatFrame:GetName(), {}
	for _, part in ipairs(ns.CHAT_BACKGROUND_TEXTURES) do
		local t = _G[name .. part]
		words[#words + 1] = part .. "=" .. tostring(t and t:GetTexture())
	end
	local tab = _G[name .. "Tab"]
	for _, part in ipairs(PIECES) do words[#words + 1] = part .. "=" .. tostring(tab and tab[part] and Steps.Num(tab[part]:GetAlpha())) end
	local file, size, flags = chatFrame:GetFont()
	local x, y = chatFrame:GetShadowOffset()
	words[#words + 1] = ("font=%s %s %s, shadow %s %s, %s, wraps in %s"):format(tostring(file), Steps.Show(size), tostring(flags), Steps.Show(x), Steps.Show(y),
		tostring(chatFrame:GetJustifyH()), tostring(chatFrame:GetIndentedWordWrap()))
	return table.concat(words, " | ")
end
local ALL = { chatLookNames = "letter", chatLookBack = "round", chatLookTabs = "plain", chatLookFont = "marcellus", chatLookOutline = 1 }

ns.TestKit.Define({
	name = "chatstyle",
	key = "chatStyleTest",
	title = "Chat > Style: channel names, background, tabs, text",
	about = "the page, and your real chat windows in every look",
	needs = "Near any easy mob, out of a fight. One Reload click, one short fight",
	gamepad = false,
	settings = { "styleGeneral", "showInChat", "chatStyle", "handleChat", "chatPeekLinesOnly", "chatUntilWhisperRead", unpack(LOOKS) },
	cvars = { "whisperMode", "chatStyle" },
	files = { "Style/ChatStyle.lua", "Style/ChatPage.lua", "UI/Chat.lua", "UI/ChatCopy.lua" },
	putBack = function(extra)
		if extra and type(extra.whisperMode) == "string" then C_CVar.SetCVar("whisperMode", extra.whisperMode) end
		if extra and type(extra.size) == "number" then _G.FCF_SetChatWindowFontSize(nil, One(), extra.size) end
		-- (Keep history's lines: ours out of them.)
		for _, lines in pairs(ns.chardb and ns.chardb.chatHistory or {}) do
			for i = #lines, 1, -1 do
				local text = type(lines[i]) == "table" and lines[i][2]
				if type(text) == "string" and text:lower():find(MARK:lower(), 1, true) then table.remove(lines, i) end
			end
		end
		if ns.BumpSettings then ns.BumpSettings() end
		ns.RefreshChatStyle()
		return "your chat back"
	end,
	steps = {
		{ key = "page", title = "the page, in real letters", proven = "run qba4f, 2026-12-28", handsOff = true, run = function(r)
			for _, each in ipairs({ { "the game's", nil }, { "letters, rounded, plain", { chatLookNames = "letter", chatLookBack = "round", chatLookTabs = "plain" } },
				{ "names, soft, Marcellus", { chatLookNames = "name", chatLookBack = "soft", chatLookFont = "marcellus" } },
				{ "none at all, thick, no shadow", { chatLookNames = "none", chatLookBack = "none", chatLookOutline = 2, chatLookShadow = "none" } } }) do
				State(r, each[2])
				local P = Open(r)
				if not P then return end
				local bad = 0
				local function Bad(words) bad = bad + 1 r:Fail(each[1] .. ", " .. words) end
				for _, view in ipairs({ "home", "text" }) do
					P.Go(view)
					r:Sleep(0.1)
					if not ns.noRealLayout and (Steps.Num(P.stage:GetEffectiveAlpha()) or 0) <= 0.9 then Bad(view .. ": faded or covered") end
					local range = Steps.Num(P.canvas.scroll:GetVerticalScrollRange())
					if not range or range >= 1 then Bad(("%s: scrolls by %s"):format(view, tostring(range))) end
					for _, frame in ipairs(Rows(P, view)) do
						if frame:IsShown() and frame.row.t ~= "nav" then
							local at, from = Steps.Num(frame.control:GetLeft()), Steps.Num(frame.name:GetLeft())
							local gap = at and from and at - from - frame.name:GetStringWidth()
							if not gap or gap < 4 then Bad(("%s > %s: name and control %s apart"):format(view, frame.row.l, tostring(gap))) end
							local over = r:Overlaps(frame.control, P.canvas, { frame.name })
							if #over > 0 then Bad(("%s > %s covers %s"):format(view, frame.row.l, table.concat(over, ", "))) end
						end
					end
					r:Shot(each[1] .. ", " .. view, { behind = _G.SettingsPanel })
				end
				V(r, bad == 0, ("%s: 2 views, %d wrong"):format(each[1], bad))
			end
		end },
		{ key = "controls", title = "every control clicked, then Undo", proven = "run qba4f, 2026-12-28", handsOff = true, run = function(r)
			State(r)
			local P = Open(r)
			if not P then return end
			local used, bad = 0, 0
			for _, view in ipairs({ "home", "text" }) do
				P.Go(view)
				for _, frame in ipairs(Rows(P, view)) do
					for _, b in ipairs(frame.row.t == "seg" and frame.control.buttons or {}) do
						if b:IsShown() and not b.on then
							used = used + 1
							local before = Snap()
							local ok, err = pcall(b.Click, b)
							local words = not ok and tostring(err) or #Diff(before, Snap()) == 0 and "changes nothing" or nil
							P.undo:Click()
							local left = Diff(before, Snap())
							words = words or #left > 0 and "Undo leaves " .. table.concat(left, " | ") or nil
							if words then bad = bad + 1 r:Fail(frame.row.l .. " = " .. tostring(b.value) .. ": " .. words) end
							r:Sleep(0.02)
						end
					end
				end
			end
			V(r, used == 11 and bad == 0, ("%d controls used, %d wrong"):format(used, bad))
			Close(r)
		end },
		{ key = "lines", title = "channel names in your chat window", proven = "run qba4f, 2026-12-28", handsOff = true, run = function(r)
			State(r)
			Close(r)
			local one = One()
			local list = { GetChannelList() }
			for i = 1, #list, 3 do
				local ok, info = pcall(C_ChatInfo.GetChannelInfoFromIdentifier, tostring(list[i]))
				r:Log(("channel %s %s: zoneChannelID %s, its letter %s"):format(tostring(list[i]), tostring(list[i + 1]),
					ok and type(info) == "table" and Steps.Show(info.zoneChannelID) or "?",
					ns.ChatShortTag(("|Hchannel:channel:%s|h[%s. %s]|h "):format(list[i], list[i], list[i + 1]), "letter"):match("%[(.-)%]")))
			end
			local locked, all, buffer = 0, 0, one.historyBuffer
			for i = 1, buffer:GetNumElements() do
				local entry = buffer:GetEntryAtIndex(i)
				all = all + 1
				if entry and issecretvalue and issecretvalue(entry.message) then locked = locked + 1 end
			end
			r:Log(("lines in window 1: %d, locked %d"):format(all, locked))
			local full = Say(one, GENERAL, "there before the choice")
			V(r, full and full:find("General - Wetlands", 1, true), "Full: whole")
			local entry = buffer:GetEntryAtIndex(1)
			for mode, want in pairs({ name = "%[General%]", letter = "%[Gen%]", number = "%[1%]" }) do
				r:Set("chatLookNames", mode)
				ns.RefreshChatStyle()
				local new = Say(one, GENERAL, "new, " .. mode)
				V(r, new and new:find("^|Hchannel:channel:1|h" .. want) and entry.message:find(want), mode .. ": the line there and a new one", tostring(new))
				if mode == "letter" then r:Shot("letters in your chat", { behind = one }) end
			end
			r:Set("chatLookNames", "none")
			ns.RefreshChatStyle()
			V(r, entry.message:find("^|Hplayer"), "none: starts with who said it")
			r:Set("chatLookNames", "letter")
			ns.RefreshChatStyle()
			-- The short link's own menu, as a right-click on it asks for it.
			local handler, link = one:GetScript("OnHyperlinkClick"), Newest(one):match("^(|H.-|h.-|h)")
			local ok, err = pcall(function() handler(one, link:match("|H(.-)|h"), link, "RightButton") end)
			r:Sleep(0.2)
			local menu = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager():GetOpenMenu()
			r:Log("right-click on the short link: " .. (ok and "ran" or tostring(err)) .. ", a menu open: " .. tostring(menu ~= nil))
			if menu then pcall(function() _G.Menu.GetManager():CloseMenus() end) end
			V(r, ok, "the short link's right-click runs")
			-- Your real lines as they come, 10 s.
			local before = buffer:GetNumElements()
			r:Sleep(10)
			local came = math.min(buffer:GetNumElements() - before, 40)
			for i = came, 1, -1 do
				local text = buffer:GetEntryAtIndex(i).message
				r:Log("came: " .. (issecretvalue and issecretvalue(text) and "(locked)" or tostring(text):sub(1, 60):gsub("|", "||")))
			end
			r:Set("chatLookNames", "full")
			ns.RefreshChatStyle()
			V(r, entry.message == full, "Full again: the first line as it came")
			-- What a line costs, no window drawn.
			r:Set("chatLookNames", "letter")
			ns.RefreshChatStyle()
			local state = ns.ChatStyleState()
			local each = {}
			local fake = { isDocked = 1, historyBuffer = { GetEntryAtIndex = function() return each end } }
			local from = debugprofilestop()
			for _ = 1, 1000 do
				each.message = full
				state.tags[each] = nil
				state.OnLine(fake)
			end
			local ms = (debugprofilestop() - from) / 1000
			V(r, ms < 0.05, ("a line costs %.4f ms"):format(ms))
		end },
		{ key = "whisper", title = "a whisper in a window of its own", proven = "run q8417, 2026-12-28", handsOff = true, run = function(r)
			State(r, ALL)
			r:Keep("whisperMode", GetCVar("whisperMode"))
			C_CVar.SetCVar("whisperMode", "popout_and_inline")
			local had = #_G.CHAT_FRAMES
			-- (Forever: the last name comes as UnitName's second; "No player named" the first alone, qba4f.)
			local me, last = UnitName("player")
			if not ns.isRetail and type(last) == "string" and last ~= "" then me = me .. " " .. last end
			C_Timer.After(0, function()
				local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
				local ok, err = pcall(send, MARK .. " hello", "WHISPER", nil, me)
				r:Log("a whisper to yourself: " .. (ok and "sent" or tostring(err)))
			end)
			local function Found()
				for i = #_G.CHAT_FRAMES, 1, -1 do
					local each = _G[_G.CHAT_FRAMES[i]]
					if each and each.isTemporary and (each.isDocked or each:IsShown()) and each.chatType == "WHISPER" then return each end
				end
			end
			local up = r:WaitStable(function() return Found() ~= nil end, 0.5, 8)
			C_CVar.SetCVar("whisperMode", CinematicDB.chatStyleTestUndo and CinematicDB.chatStyleTestUndo.extra.whisperMode or "inline")
			if not up then return r:Skip("no whisper window came (the game had " .. had .. " windows)") end
			local own = Found()
			local name = own:GetName()
			local back = _G[name .. "Background"]
			r:Log(name .. ": " .. Dress(own))
			V(r, ns.ChatFontFamily(own) ~= nil, "its letters are ours")
			V(r, back and back:GetTexture() ~= nil and _G[name .. "LeftTexture"]:GetTexture() == nil, "its background is ours")
			V(r, Steps.Num(_G[name .. "Tab"].Left:GetAlpha()) == 0, "its tab is plain")
			local new = Say(own, GENERAL, "in the whisper's window")
			V(r, new and new:find("[Gen]", 1, true), "its lines are short", tostring(new))
			V(r, (Newest(One()) or ""):find(MARK, 1, true), "the whisper is in your main window too")
			r:Shot("a whisper's window and tab", { behind = { One(), own } })
		end },
		{ key = "back", title = "the background", proven = "run qba4f, 2026-12-28", handsOff = true, run = function(r)
			State(r)
			Close(r)
			local one, main = One(), _G.ChatFrame1Background
			local before, alpha = Dress(one), Steps.Num(main:GetAlpha())
			r:Log("the game's: " .. before)
			local seen = {}
			for _, back in ipairs({ "soft", "round", "none" }) do
				r:Set("chatLookBack", back)
				ns.RefreshChatStyle()
				r:Sleep(0.2)
				local file = main:GetTexture()
				V(r, back == "none" and file == nil or back ~= "none" and file ~= nil and not seen[file], back .. ": its own picture", tostring(file))
				if file then seen[file] = true end
				V(r, _G.ChatFrame1LeftTexture:GetTexture() == nil, back .. ": the game's edge is gone")
				-- (Shown at full opacity for the shot: the game shows it with the mouse on chat.)
				local was = main:GetAlpha()
				main:SetAlpha(0.7)
				r:Shot("background " .. back, { behind = one, color = { 0.35, 0.4, 0.3, 1 } })
				main:SetAlpha(was)
			end
			r:Set("chatLookBack", "round")
			ns.RefreshChatStyle()
			local low = Steps.Num(main:GetAlpha())
			pcall(_G.FCF_FadeInChatFrame, one)
			r:Sleep(1)
			local high = Steps.Num(main:GetAlpha())
			pcall(_G.FCF_FadeOutChatFrame, one)
			r:Sleep(3)
			r:Log(("the mouse's fade: %s > %s > %s"):format(Steps.Show(low), Steps.Show(high), Steps.Show(main:GetAlpha())))
			V(r, low and high and high >= low, "the game's fade still works on ours")
			State(r)
			r:Sleep(0.3)
			V(r, Dress(one) == before, "the game's again: as it was", Dress(one))
			r:Log(("opacity %s, now %s"):format(Steps.Show(alpha), Steps.Show(main:GetAlpha())))
			main:SetAlpha(0.7)
			r:Shot("background the game's again", { behind = one, color = { 0.35, 0.4, 0.3, 1 } })
			main:SetAlpha(alpha or 0)
		end },
		{ key = "tabs", title = "the tabs", proven = "run qba4f, 2026-12-28", handsOff = true, run = function(r)
			State(r)
			local one, two = One(), _G.ChatFrame2
			local before = Dress(one)
			local function Pick(chatFrame) pcall(_G.FCFDock_SelectWindow, _G.GENERAL_CHAT_DOCK, chatFrame) r:Sleep(0.4) end
			Pick(one)
			r:Set("chatLookTabs", "plain")
			ns.RefreshChatStyle()
			local lines = ns.ChatStyleState().tabLines
			local tab, other = _G.ChatFrame1Tab, _G.ChatFrame2Tab
			V(r, lines[tab] and lines[tab]:IsShown() and Steps.Num(tab.Left:GetAlpha()) == 0, "plain: no art, a line under the picked tab")
			r:Shot("plain tabs", { behind = { one, tab } })
			if two and two.isDocked then
				Pick(two)
				V(r, lines[other]:IsShown() and not lines[tab]:IsShown(), "another tab picked: the line goes with it")
				r:Shot("plain tabs, the second picked", { behind = { one, tab } })
				Pick(one)
				V(r, lines[tab]:IsShown() and not lines[other]:IsShown(), "and back")
			else
				r:Log("the combat log isn't docked: one tab only")
			end
			State(r)
			r:Sleep(0.2)
			V(r, Dress(one) == before and not lines[tab]:IsShown(), "the game's tabs again")
			r:Shot("the game's tabs again", { behind = { one, tab } })
		end },
		{ key = "text", title = "the letters", proven = "run q8417, 2026-12-28", handsOff = true, run = function(r)
			State(r)
			local one = One()
			local before = Dress(one)
			local _, size = one:GetFont()
			size = math.floor((Steps.Num(size) or 14) + 0.5)
			r:Keep("size", size)
			Say(one, GENERAL, "Marcellus, a line long enough to go on to a second row of the window, for its indent")
			Say(one, "", "Привет всем")
			Say(one, "", "你好")
			State(r, { chatLookFont = "marcellus" })
			r:Sleep(0.3)
			local file = one:GetFont()
			V(r, ns.ChatFontFamily(one) ~= nil and tostring(file):lower():find("marcellus", 1, true), "Marcellus on", tostring(file))
			-- (Every line drawn from the left, as the game's: they came out centered in qba4f.)
			local lines, off = 0, 0
			for _, line in ipairs(one.visibleLines or {}) do
				lines = lines + 1
				if line:GetJustifyH() ~= "LEFT" then off = off + 1 end
			end
			V(r, off == 0 and one:GetJustifyH() == "LEFT" and one:GetIndentedWordWrap(), "lines start at the left, a second row indented", ("%d of %d not"):format(off, lines))
			r:Shot("Marcellus, then a Russian line, then a Chinese one", { behind = one })
			_G.FCF_SetChatWindowFontSize(nil, one, size + 4)
			r:Sleep(0.3)
			local f2, s2 = one:GetFont()
			V(r, tostring(f2):lower():find("marcellus", 1, true) and math.abs((Steps.Num(s2) or 0) - size - 4) < 0.6, "a bigger size set by the game: still ours", tostring(f2) .. " " .. Steps.Show(s2))
			_G.FCF_SetChatWindowFontSize(nil, one, size)
			r:Sleep(0.3)
			State(r, { chatLookOutline = 2, chatLookShadow = "none" })
			r:Sleep(0.2)
			local _, _, flags = one:GetFont()
			local x = one:GetShadowOffset()
			V(r, tostring(flags):find("THICK", 1, true) and Steps.Num(x) == 0, "the game's font, thick, no shadow", tostring(flags) .. " " .. Steps.Show(x))
			r:Shot("the game's font, thick outline, no shadow", { behind = one })
			State(r)
			r:Sleep(0.3)
			V(r, Dress(one) == before, "the game's again: as it was", Dress(one):match("font=.*") .. ", was " .. before:match("font=.*"))
			r:Shot("the game's letters again", { behind = one })
		end },
		{ key = "reload", title = "all of it on, a /reload", proven = "run qba4f, 2026-12-28", run = function(r)
			State(r, ALL)
			Say(One(), GENERAL, "before the reload")
			r:Keep("history", ns.db.chatHistory and true or false)
			if ns.noRealLayout then return end
			r:WaitFor("Reload, to see your chat after a login", { check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "after", title = "there after the login", proven = "run qba4f, 2026-12-28", handsOff = true, run = function(r)
			r:Sleep(2)
			local one = One()
			local file = one:GetFont()
			V(r, ns.ChatFontFamily(one) ~= nil and tostring(file):lower():find("marcellus", 1, true), "the font after a login", tostring(file))
			V(r, _G.ChatFrame1LeftTexture:GetTexture() == nil and _G.ChatFrame1Background:GetTexture() ~= nil, "the background after a login")
			V(r, Steps.Num(_G.ChatFrame1Tab.Left:GetAlpha()) == 0, "plain tabs after a login")
			local found
			for i = 1, one.historyBuffer:GetNumElements() do
				local text = one.historyBuffer:GetEntryAtIndex(i).message
				if not (issecretvalue and issecretvalue(text)) and tostring(text):find("before the reload", 1, true) then found = text end
			end
			if ns.db.chatHistory then
				V(r, found and found:find("[Gen]", 1, true), "the line Keep history brought back is short too", tostring(found))
			else
				r:Log("Keep history is off: no line to come back")
			end
			local new = Say(one, GENERAL, "after the reload")
			V(r, new and new:find("[Gen]", 1, true), "a new line is short")
			r:Shot("chat after the login", { behind = one })
		end },
		{ key = "cine", gameOnly = "the game's own chat window and its fade (stand-in windows: Tools/offline/chatstyle.lua, kit)", title = "with CineMode on", proven = "run q4c47, 2026-12-28", handsOff = true, run = function(r)
			State(r, ALL)
			r:Set("handleChat", true)
			r:Set("chatPeekLinesOnly", true)
			r:Set("chatUntilWhisperRead", false) -- (step 4's own whisper, unread, kept chat up: q8417)
			if not Steps.Cine(r, true) then return end
			local one, main = One(), _G.ChatFrame1Background
			-- (A picture has no GetEffectiveAlpha: its own times its frame's.)
			local function Seen() return (Steps.Num(main:GetAlpha()) or 1) * (Steps.Num(main:GetParent():GetEffectiveAlpha()) or 1) end
			local down = r:WaitStable(function() local a = Steps.Num(ns.ChatTestAlpha(one)) return a and a < 0.1 end, 0.5, 30)
			r:Log(("chat faded %s, the window at %s, its background seen at %s"):format(tostring(down), Steps.Show(ns.ChatTestAlpha(one)), Steps.Show(Seen())))
			if down then V(r, Seen() < 0.1, "the background faded with chat") else r:Log("chat never faded: something holds it up") end
			local new = Say(one, GENERAL, "just this message")
			ns.ChatTestPeek(one, new)
			r:Sleep(0.8)
			local state = ns.ChatCopyState(one)
			if state and state.shown then
				V(r, tostring(state.line):find("[Gen]", 1, true), "Show just those messages: the short name too", tostring(state.line))
				r:Shot("just the message, CineMode on", { behind = one })
			else
				r:Log("no copy up (chat wasn't faded)")
			end
			Steps.Cine(r, false)
		end },
		{ key = "fight", title = "lines in a fight and after it", proven = "run q4c47, 2026-12-28", run = function(r)
			State(r, ALL)
			if not Steps.Need(r, "fight") then return r:Skip("no fight") end
			local one, before = One(), One().historyBuffer:GetNumElements()
			local mine
			for i = 1, 5 do
				Say(one, GENERAL, "in the fight " .. i)
				mine = one.historyBuffer:GetEntryAtIndex(1)
				r:Sleep(1)
			end
			local new = Newest(one)
			V(r, new and new:find("[Gen]", 1, true) or new == nil, "a line in a fight is short", tostring(new))
			local locked = 0
			for i = 1, math.max(1, one.historyBuffer:GetNumElements() - before) do
				local entry = one.historyBuffer:GetEntryAtIndex(i)
				if entry and issecretvalue and issecretvalue(entry.message) then locked = locked + 1 end
			end
			r:Log("locked lines in the fight: " .. locked)
			Steps.Need(r, "outOfFight", { ask = "Finish the fight" })
			r:Sleep(1)
			State(r)
			r:Sleep(0.5)
			-- (Its own line, not the newest: other lines came after it, q8417.)
			local text = mine.message
			if issecretvalue and issecretvalue(text) then return r:Log("the fight's last line is locked") end
			V(r, tostring(text):find("General - Wetlands", 1, true), "after the fight: Full again", text)
		end },
	},
})
