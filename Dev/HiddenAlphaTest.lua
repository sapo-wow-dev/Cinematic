-- /cine debug hiddenalpha: Opacity while hidden (CineMode tab: db.hiddenAlpha;
-- a row's own in its Rule editor: db.rowHiddenAlpha; Frames.lua
-- ns.UpdateHiddenFloor). CineMode on, nothing to do: keep the mouse off the
-- action bars and the chat, out of a fight. Action bars 1 and 2, the chat
-- and the minimap set to hide in CineMode for the run, put back after.
--   1 hidden   0% (as before): action bar 1 and the chat gone
--   2 master   the CineMode tab at 30%: action bar 1 at 30%, still clickable,
--              its fade still "hidden" (entry.alpha 0); the chat faint; the
--              minimap still gone (shrunk, never faint)
--   3 chat0    30%, the chat's own 0%: the chat gone, action bar 1 still 30%
--   4 onebar   the tab at 0%, action bar 1's own 30%: only it faint (bar 2
--              and the chat gone)
--   5 out      CineMode off: action bar 1 fades up from 30%, never below,
--              to full
--   6 editor   the Rule editor's Opacity while hidden button, beside Follow a row as on a grid row: shown for a
--              row with frames, its text for "Same" and an own value,
--              clear of the footer's other buttons, a shot each
-- Into CinematicDB.hiddenAlphaTestLog. Dev copy only.
local _, ns = ...

local function Entry(names)
	for _, entry in ipairs(ns.managed or {}) do
		for _, name in ipairs(names) do
			if entry.name == name and not entry.nested then return entry end
		end
	end
end
local BAR1 = { "MainActionBar", "MainMenuBar" }
local function Alpha(entry)
	if not entry then return nil end
	local alpha = entry.frame:GetAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return alpha
end
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.03 end
local function Num(a) return type(a) == "number" and ("%.2f"):format(a) or tostring(a) end
local function CineOn(want)
	if ns.IsCineModeOn and ns.IsCineModeOn() ~= want and _G.Cinematic_ToggleCineMode then
		pcall(_G.Cinematic_ToggleCineMode)
	end
	return ns.IsCineModeOn and ns.IsCineModeOn() == want
end
-- (A copy with the rows set to hide in CineMode: Always off, no rule of their own.)
local ROWS = { "mainbar", "bottomleft", "chat", "minimap" }
local function Copy(list)
	local out = {}
	for key, value in pairs(list or {}) do out[key] = value end
	return out
end
-- (The chat up for a new message, UI/Chat.lua: a Stormwind NPC's line brought
-- it up in step 4 of run q6d2c, 0.41 with no floor. Such a step can't judge it.)
local function ChatPeeking()
	return (ns.chatPeekUntil and ns.chatPeekUntil[_G.ChatFrame1] or 0) > GetTime()
end
local function ChatGone(r, chat, what)
	if ChatPeeking() or (chat and chat.alpha > 0) then
		r:Log(("SKIP %s: the chat is up for a message now (peek %s, fade %s), not hidden by CineMode")
			:format(what, tostring(ChatPeeking()), Num(chat and chat.alpha)))
		return
	end
	r:Verdict(Near(Alpha(chat), 0), what .. ": " .. Num(Alpha(chat)))
end
local function State(r, label)
	local bar1, bar2, chat = Entry(BAR1), Entry({ "MultiBarBottomLeft" }), Entry({ "ChatFrame1" })
	local map = Entry({ "Minimap" })
	r:Log(("%s: bar 1 %s (fade %s, floor %s), bar 2 %s (shown %s), chat %s (fade %s, floor %s, peek %s), "
		.. "minimap %s (shrunk %s), mouse on bar 1 %s, in combat %s"):format(label,
		Num(Alpha(bar1)), Num(bar1 and bar1.alpha), Num(bar1 and bar1.hiddenFloor),
		Num(Alpha(bar2)), tostring(bar2 and bar2.frame:IsShown()), Num(Alpha(chat)), Num(chat and chat.alpha),
		Num(chat and chat.hiddenFloor), tostring(ChatPeeking()),
		Num(Alpha(map)), tostring(map and map.shrunk), tostring(bar1 and bar1.frame:IsMouseOver()),
		tostring(InCombatLockdown())))
	return bar1, bar2, chat, map
end

ns.TestKit.Define({
	name = "hiddenalpha",
	key = "hiddenAlphaTest",
	title = "Opacity while hidden",
	about = "CineMode dims instead of hiding: the CineMode tab's 30%, a row's own, the Rule editor's button; hands off",
	needs = "Out of a fight, mouse off the action bars and chat",
	gamepad = false,
	cineMode = true, -- (the floor is CineMode's: the run turns it on and off itself)
	settings = { "hiddenAlpha", "rowHiddenAlpha", "cineShow", "frameRules", "rowFollow", "fadeOutTime", "fadeInTime" },
	context = function() return "action bars 1-2, chat, minimap set to hide in CineMode for the run" end,
	steps = {
		{ key = "hidden", title = "0%: hidden as before", seconds = 4, run = function(r)
			local show, rules, follow = Copy(ns.db.cineShow), Copy(ns.db.frameRules), Copy(ns.db.rowFollow)
			for _, key in ipairs(ROWS) do show[key], rules[key], follow[key] = false, nil, nil end
			r:Set("cineShow", show)
			r:Set("frameRules", rules)
			r:Set("rowFollow", follow)
			r:Set("fadeOutTime", 0.5)
			r:Set("fadeInTime", 1.5)
			r:Set("hiddenAlpha", 0)
			r:Set("rowHiddenAlpha", {})
			r:Verdict(CineOn(true), "CineMode on")
			r:Sleep(3)
			local bar1, _, chat = State(r, "0%")
			r:Verdict(bar1 ~= nil, "action bar 1 is managed (" .. tostring(bar1 and bar1.name) .. ")")
			r:Verdict(Near(Alpha(bar1), 0), "0%: action bar 1 gone: " .. Num(Alpha(bar1)))
			ChatGone(r, chat, "0%: the chat gone")
			r:Verdict(ns.RowFadesFrames("mainbar") and not ns.RowFadesFrames("no such row"),
				"the Rule editor offers it for action bar 1's row, not a row with no frames")
		end },
		{ key = "master", title = "the CineMode tab at 30%", seconds = 3, run = function(r)
			r:Set("hiddenAlpha", 0.3)
			r:Sleep(1.5)
			local bar1, _, chat, map = State(r, "30%")
			r:Verdict(Near(Alpha(bar1), 0.3), "action bar 1 at 30%: " .. Num(Alpha(bar1)))
			r:Verdict(bar1 and bar1.alpha == 0, "its fade still says hidden (entry.alpha 0)")
			local button = _G.ActionButton1
			local clicks = button and button.IsMouseClickEnabled and button:IsMouseClickEnabled()
			r:Verdict(clicks == true, "action button 1 still takes clicks: " .. tostring(clicks))
			r:Verdict(type(Alpha(chat)) == "number" and Alpha(chat) > 0.1, "the chat faint: " .. Num(Alpha(chat)))
			if map and map.alpha == 0 then
				r:Verdict(map.shrunk or Near(Alpha(map), 0), "the minimap still gone (shrunk or 0), never faint")
			else
				r:Log("SKIP minimap: kept up by its own settings here (fade " .. Num(map and map.alpha) .. ")")
			end
			r:Shot("CineMode, the CineMode tab at 30%: bars and chat faint")
		end },
		{ key = "chat0", title = "30%, the chat's own 0%", seconds = 3, run = function(r)
			r:Set("rowHiddenAlpha", { chat = 0 })
			r:Sleep(1.5)
			local bar1, _, chat = State(r, "30%, chat 0%")
			ChatGone(r, chat, "the chat's own 0%: gone")
			r:Verdict(Near(Alpha(bar1), 0.3), "action bar 1 still 30%: " .. Num(Alpha(bar1)))
			r:Shot("30%, the chat's own 0%: chat gone, bars faint")
		end },
		{ key = "onebar", title = "0%, action bar 1's own 30%", seconds = 3, run = function(r)
			r:Set("hiddenAlpha", 0)
			r:Set("rowHiddenAlpha", { mainbar = 0.3 })
			r:Sleep(1.5)
			local bar1, bar2, chat = State(r, "0%, bar 1 30%")
			r:Verdict(Near(Alpha(bar1), 0.3), "only action bar 1 faint: " .. Num(Alpha(bar1)))
			ChatGone(r, chat, "0% for the rest: the chat gone")
			if bar2 and bar2.frame:IsShown() then
				r:Verdict(Near(Alpha(bar2), 0), "action bar 2 gone: " .. Num(Alpha(bar2)))
			else
				r:Log("SKIP action bar 2: not shown on this character")
			end
			r:Shot("0%, action bar 1's own 30%: only it faint")
		end },
		{ key = "out", title = "CineMode off: up from 30%", seconds = 3, run = function(r)
			local bar1 = Entry(BAR1)
			local lowest = 1
			r:Verdict(CineOn(false), "CineMode off")
			local stop = GetTime() + 2.5
			while GetTime() < stop do
				local alpha = Alpha(bar1)
				if alpha and alpha < lowest then lowest = alpha end
				r:Sleep(0.1)
			end
			State(r, "out of CineMode")
			r:Verdict(lowest >= 0.27, "never below its 30% on the way up: lowest " .. Num(lowest))
			r:Verdict(Near(Alpha(bar1), 1), "action bar 1 at full: " .. Num(Alpha(bar1)))
		end },
		{ key = "editor", title = "the Rule editor's ... menu", seconds = 4, run = function(r)
			local own
			-- (With Follow a row too, as a real grid row has.)
			local target = { label = "Action bar 1", key = "mainbar",
				Text = function() return "" end, SetText = function() end, Close = function() end,
				follow = { key = "mainbar", choices = function() return {} end, leader = function() return nil end,
					set = function() end },
				opacity = { own = function() return own end, set = function(value) own = value end,
					master = function() return 0.3 end } }
			ns.OpenRuleEditor(target)
			local editor = _G.CinematicRuleEditor
			if not editor then return r:Fail("the rule editor didn't open") end
			r:Sleep(0.7)
			-- (What the menu would say, read from its own builder: no menu left open.)
			local function Lines()
				local said, was = {}, ns.ContextMenu
				ns.ContextMenu = function(_, build)
					local sub = setmetatable({}, { __index = function() return function() end end })
					build(nil, { CreateButton = function(_, words) said[#said + 1] = words return sub end })
				end
				local ok, err = pcall(editor.menuButton:GetScript("OnClick"), editor.menuButton)
				ns.ContextMenu = was
				if not ok then r:Fail("the menu: " .. tostring(err)) end
				return table.concat(said, " | ")
			end
			local text = Lines()
			r:Verdict(text:find("Same") and text:find("30"), "it says Same (30%): " .. text)
			r:Verdict(text:find(ns.L["Follow a row"], 1, true), "Follow a row is there too")
			local hits = r:Overlaps(editor.menuButton, editor)
			r:Verdict(#hits == 0, "the ... button is clear: " .. table.concat(hits, ", "))
			r:Shot("Rule editor: its header", { behind = editor })
			own = 0.5
			text = Lines()
			r:Verdict(text:find("50"), "an own value: " .. text)
			target.opacity = nil
			ns.OpenRuleEditor(target)
			r:Sleep(0.7)
			text = Lines()
			r:Verdict(not text:find("50") and not text:find("Same"), "no opacity for a row without frames: " .. text)
			if editor then editor:Hide() end
		end },
	},
})
