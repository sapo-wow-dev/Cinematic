-- /cine debug chatreveal (dev copy only): the handoff from a revealed chat
-- line (Show just those messages) to the chat window coming up on hover.
-- Two rounds, each: a test line is revealed, you mouse over the chat window.
--   A: a pretend loot line comes in under it first, so the copy no longer sits
--      on the window's lines: the copy must go in a quick fade as the window
--      starts coming up (no text over text).
--   B: nothing after it: the copy crosses over the window's own line.
-- Every frame of each hover is logged (window alpha, copy alpha, quick fade,
-- lines up), with screenshots in round A, and a verdict per round. Nothing is
-- printed to chat while a round runs (a chat line would change what's tested).
--
-- A kit test (Dev/TestKit.lua). CineMode left as you have it (the chat's
-- fade is what's tested). Steps:
--   1 setup    Show just those messages on, a 30 s reveal (the kit's undo)
--   2 round A  move off the chat till it fades; the line revealed, a loot
--              line under it; mouse over the chat (PASS / FAIL)
--   3 round B  the same with no line after it (PASS / FAIL)
-- REDO results (another chat line came in, the copy went before the hover)
-- are SKIPs. Its lines go in the main log (chatreveal) and the kit's,
-- CinematicDB.chatRevealTestLog.

local _, ns = ...

local HOVER_WAIT = 25 -- seconds to mouse over chat
local FADE_WAIT = 20 -- seconds to move off chat and let it fade
local AFTER_RISE = 1.2 -- seconds recorded once the window starts coming up
local QUICK_MAX = 0.35 -- round A: the copy must be gone this soon after the rise starts
local SHOTS = { 0.05, 0.4 } -- round A screenshots, seconds after the rise starts

local driver = CreateFrame("Frame")
local run -- { chatFrame, round, kit }

local function Log(text)
	ns.Log("chatreveal", text)
	if run and run.kit then run.kit:Log(text) end
end

local function Num(v) return type(v) == "number" and ("%.2f"):format(v) or tostring(v) end

local function StateText(st)
	if not st then return "no copy" end
	return ("copy %s a=%s quick=%s linesUp=%s count=%s/%s window a=%s base=%s"):format(
		st.shown and "up" or "gone", Num(st.alpha), tostring(st.quick), tostring(st.linesUp),
		tostring(st.count), tostring(st.windowCount), Num(st.windowAlpha), Num(st.base))
end

-- What the hover wait sees, every WATCH_EVERY seconds: the mouse over the
-- window, the window shown and how far up, and each new line in it.
local WATCH_EVERY = 0.25
local function Watch(r, cf, now)
	if r.watchAt and now < r.watchAt then return end
	r.watchAt = now + WATCH_EVERY
	local over = ns.Flag(cf:IsMouseOver())
	local panel = ns.chatPeekPanels and ns.chatPeekPanels[cf]
	Log(("round %s wait %.2f: mouse over %s, visible %s, shown %s, eff alpha %s, seen %s, panel %s"):format(r.name,
		now - r.hoverFrom, tostring(over), tostring(cf:IsVisible()), tostring(cf:IsShown()),
		Num(cf:GetEffectiveAlpha()), tostring(ns.ChatSeen(cf)), panel and tostring(panel:GetName()) or "none"))
	local count = cf:GetNumMessages()
	if type(count) == "number" and r.lastCount and count > r.lastCount then
		for i = r.lastCount + 1, count do
			local line = cf:GetMessageInfo(i)
			local text = type(line) == "string" and not (issecretvalue and issecretvalue(line)) and line or "(unreadable)"
			Log(("round %s: new window line %d: %s"):format(r.name, i, text:gsub("|", "!"):sub(1, 120)))
			if r.name == "B" then r.otherLine = true end
		end
	end
	if type(count) == "number" then r.lastCount = count end
end

-- A round's end: its result (pass, redo or fail) and its words.
local function Result(r)
	if r.failText then return false, r.failText end
	if not r.riseAt then return false, "no hover seen (the window never came up)" end
	if r.goneBeforeRise then return "redo", "the copy went before the hover" end
	if r.otherLine then return "redo", "another chat line came in during the round (see new window line)" end
	local gone = r.goneAt and (r.goneAt - r.riseAt) or nil
	local overlap = ("overlap %.2fs"):format(r.overlap)
	if r.name == "A" then
		return r.quickSeen and gone and gone <= QUICK_MAX and true or false,
			("quick fade %s, copy gone %s after rise (want <= %.2f), %s"):format(r.quickSeen and "yes" or "NO",
			gone and Num(gone) .. "s" or "never", QUICK_MAX, overlap)
	end
	return not r.quickSeen and r.linesUpAtRise and true or false,
		("lines up at rise %s, quick fade %s (want no), copy gone %s after rise, %s"):format(tostring(r.linesUpAtRise),
		r.quickSeen and "YES" or "no", gone and Num(gone) .. "s" or "never", overlap)
end

-- Each frame while a round waits for or records the hover.
local function Step()
	local r = run and run.round
	if not r or r.done then return end
	local cf, now = run.chatFrame, GetTime()
	local st = ns.ChatCopyState(cf)
	if r.phase == "fade" then
		-- (Waiting for the window to be faded out before the round's line.)
		if not ns.ChatSeen(cf) then
			r.unseenAt = r.unseenAt or now
			if now - r.unseenAt >= (tonumber(ns.FadeOutTime()) or 0.5) + 0.8 then
				r.phase = "peek"
				r.peekAt = now + 0.6
			end
		else
			r.unseenAt = nil
			if now > r.started + FADE_WAIT then
				r.failText = "chat never faded out (is CineMode on?)"
				r.done = true
			end
		end
	elseif r.phase == "peek" then
		if now >= r.peekAt then
			local line = ("|cffffd200Cinematic test %s: this line was revealed|r"):format(r.name)
			cf:AddMessage(line)
			ns.ChatTestPeek(cf, line)
			Log(("round %s: line revealed: %s"):format(r.name, StateText(ns.ChatCopyState(cf))))
			r.phase = r.loot and "loot" or "hover"
			r.lastCount = cf:GetNumMessages()
			r.lootAt = now + 0.5
			r.hoverFrom = now
		end
	elseif r.phase == "loot" then
		if now >= r.lootAt then
			local info = ChatTypeInfo and ChatTypeInfo.LOOT
			cf:AddMessage("You receive loot: [Cinematic Test Item].", info and info.r or 0, info and info.g or 0.67,
				info and info.b or 0)
			Log(("round %s: loot line in: %s"):format(r.name, StateText(ns.ChatCopyState(cf))))
			r.phase = "hover"
		end
	elseif r.phase == "hover" then
		local alpha = st and st.windowAlpha or 0
		r.startAlpha = r.startAlpha or alpha
		Watch(r, cf, now)
		if not r.riseAt then
			if not (st and st.shown) then
				r.goneBeforeRise = true
				Log(("round %s: copy gone before any hover: %s"):format(r.name, StateText(st)))
				r.done = true
				return
			elseif alpha > r.startAlpha + 0.03 then
				r.riseAt = now
				r.linesUpAtRise = st.linesUp
				Log(("round %s: window starts coming up: %s"):format(r.name, StateText(st)))
			elseif now > r.hoverFrom + HOVER_WAIT then
				r.done = true
				return
			end
		end
		if r.riseAt then
			local t = now - r.riseAt
			Log(("round %s +%.3f: %s"):format(r.name, t, StateText(st)))
			if st and st.quick then r.quickSeen = true end
			local copyUp = st and st.shown and (st.alpha or 0) > 0.15
			local base = st and st.base or r.startAlpha
			local windowUp = (alpha - base) / math.max(0.05, 1 - base) > 0.15
			if copyUp and windowUp and r.lastAt then r.overlap = r.overlap + (now - r.lastAt) end
			if not (st and st.shown) and not r.goneAt then r.goneAt = now end
			r.lastAt = now
			if r.loot then
				for i, at in ipairs(SHOTS) do
					if not r.shot[i] and t >= at then
						r.shot[i] = true
						local before = st and st.windowCount
						-- (Its own moment, frame-exact: not the kit's paced r:Shot.)
						pcall(function() Screenshot() end)
						Log(("round %s: screenshot %d at +%.2fs: WoWScrnShot_%s (window lines before %s)"):format(r.name, i, t,
							date("%m%d%y_%H%M%S"), tostring(before)))
					end
				end
			end
			if t >= AFTER_RISE then r.done = true end
		end
	end
end

local function Stop()
	ns.SetOnUpdate(driver, nil)
	run = nil
end

local function Ready(r)
	local cf = DEFAULT_CHAT_FRAME
	if not (ns.ChatTestPeek and ns.ChatCopyState and cf) then return r:Fail("the chat code has no test hooks") end
	if not ns.PageOn("handleChat") then return r:Skip("the Chat page is off: turn it on first") end
	if not ns.ChatWindowShown(cf) then return r:Skip("select your main chat tab first") end
	return cf
end

local function Round(name, loot)
	return function(r)
		local cf = Ready(r)
		if not cf then return end
		run = { chatFrame = cf, kit = r }
		local round = { name = name, loot = loot, phase = "fade", started = GetTime(), overlap = 0, shot = {} }
		run.round = round
		ns.SetOnUpdate(driver, Step)
		r:WaitFor(("Round %s: move the mouse off the chat and wait (don't type in chat)."):format(name),
			{ check = function() return round.phase ~= "fade" or round.done end })
		if not round.done then
			r:WaitFor(("Round %s: hands off the chat for a moment."):format(name),
				{ handsOff = true, check = function() return round.phase == "hover" or round.done end })
		end
		if not round.done then
			r:WaitFor(("Round %s: mouse over the chat window now, and stay on it."):format(name),
				{ seconds = HOVER_WAIT, check = function() return round.done end })
		end
		Stop()
		local ok, text = Result(round)
		local line = ("round %s: %s"):format(name, text)
		Log(line)
		if ok == "redo" then r:Skip("REDO " .. line) else r:Verdict(ok, line) end
	end
end

ns.TestKit.Define({
	name = "chatreveal",
	key = "chatRevealTest",
	title = "Chat reveal",
	about = "a revealed chat line handing off to the chat window coming up on hover",
	needs = "The Chat page on, your main chat tab selected, a quiet chat",
	cineMode = true, -- (the chat's fade as you have it)
	settings = { "chatPeekLinesOnly", "chatPeekTime" },
	files = { "UI/Chat.lua" },
	putBack = function()
		if run then Stop() end
		return "the recorder stopped"
	end,
	steps = {
		{ key = "setup", title = "Show just those messages on, a 30 s reveal", handsOff = true, run = function(r)
			r:Set("chatPeekLinesOnly", true)
			r:Set("chatPeekTime", 30) -- (time to get to the chat)
			r:Log(("CineMode %s, hold %s, fade out %s"):format(tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
				tostring(ns.HoldTime("chatPeekTime")), tostring(ns.FadeOutTime())))
		end },
		{ key = "roundA", title = "round A: a loot line under the revealed one", run = Round("A", true) },
		{ key = "roundB", title = "round B: nothing after the revealed one", run = Round("B", false) },
	},
})
