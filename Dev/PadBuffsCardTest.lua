-- /cine debug emotepadbuffs: a player (Forever, gamepad UI, 2026-12-19): with
-- Emote Vision cards on, "the GameUI control key Y loses focus". Run q99b2: the
-- game's view buffs (LB + RB + Y) opened and moved with cards up, going and
-- coming; but the buffs stayed faded the whole time (alpha 0). Fixed in
-- Frames.lua (ns.PadFocusFrame: the controller's focus counts as the mouse).
-- Offline: Tools/offline/padfocushover.lua.
--   1-3  the card checks, proven by q99b2 (run with "full")
--   4 buffs   view buffs: the buffs show, and fade again after B
--   5 quests  LB + RB + D-pad up: the quest tracker the same
--   6 chat    LB + RB + D-pad down: the chat window the same
-- CineMode on (the player plays in it). Into CinematicDB.emotePadBuffsTestLog.
-- Dev copy only.
local _, ns = ...

local Steps = ns.TestSteps

-- The frame the gamepad's focus is in now, its button, and both as words.
local function Focus()
	local nav = _G.SmartNavigation
	if not nav then return nil, nil end
	local okF, frame = pcall(nav.GetActiveFrame, nav)
	local okB, button = pcall(nav.GetCurrentButton, nav)
	return okF and frame or nil, okB and button or nil
end

local function InBuffs()
	local frame = Focus()
	return frame ~= nil and (frame == _G.BuffFrame or frame == _G.DebuffFrame)
end

local function Name(frame)
	if frame == nil then return "none" end
	return tostring(ns.FrameName(frame))
end

-- What each button the view uses does now (an override of anyone's counts).
local KEYS = { "PAD4", "CTRL-PAD4", "SHIFT-PAD4", "CTRL-SHIFT-PAD4", "PADDLEFT", "PADDRIGHT", "PADDUP",
	"PADDDOWN", "PAD1", "PAD2", "PAD3" } -- (not the card's grab button: it comes and goes with the card)
local function Bindings()
	local parts = {}
	for _, key in ipairs(KEYS) do
		local ok, action = pcall(GetBindingAction, key, true)
		if ok and action and action ~= "" then parts[#parts + 1] = key .. "=" .. tostring(action) end
	end
	return table.concat(parts, " ")
end

local function State(r, label)
	local frame, button = Focus()
	local buffs = _G.BuffFrame
	r:Log(("%s: focus %s, button %s; card shown %s; BuffFrame shown %s, alpha %.2f; %s"):format(label,
		Name(frame), Name(button), tostring(ns.EmoteCardShown() and true or false),
		tostring(buffs and buffs:IsShown()), buffs and buffs:GetEffectiveAlpha() or -1, Bindings()))
	return frame, button
end

local function Card(r)
	ns.TestEmoteVision()
	r:Sleep(1)
	return ns.EmoteCardShown()
end

-- You open the view and move in it; false as soon as you say it didn't work.
local function Open(r, label)
	State(r, label .. ", before the press")
	local got = r:WaitFor("Hold LB + RB and press Y to view your buffs. Keep it open.",
		{ check = InBuffs, buttons = { "Y did nothing" } })
	State(r, label .. ", after the press")
	if got == "button" then
		r:Verdict(false, label .. ": the buff view did not open (you said)")
		return false
	end
	r:Verdict(true, label .. ": the buff view opened and has the focus")
	local _, first = Focus()
	got = r:WaitFor("Press D-pad right or left, so another buff is picked. Keep it open.", {
		check = function()
			local _, now = Focus()
			return InBuffs() and now ~= first
		end,
		buttons = { "It won't move", "Only one buff" },
	})
	local _, button = State(r, label .. ", after the d-pad")
	if got == "button" then
		r:Log(label .. ": no move: " .. (InBuffs() and "still focused" or "focus lost") .. ", button " .. Name(button))
		r:Verdict(false, label .. ": the d-pad did not pick another buff (you said, or one buff only)")
		return false
	end
	r:Verdict(true, label .. ": the d-pad picks another buff")
	return true
end

-- The alpha the frame is seen at (nil: unreadable).
local function Alpha(frame)
	if not (frame and frame.GetEffectiveAlpha) then return nil end
	return Steps.Num(frame:GetEffectiveAlpha())
end

-- A view of the game's opened by the controller: its frame up while it has the
-- focus, faded again after B. press: the buttons; ok(): the focus is in it.
local function Reveal(r, label, press, ok)
	Steps.Cine(r, true)
	r:Sleep(1)
	State(r, label .. ", before")
	local got = r:WaitFor(press .. " Keep it open.", {
		check = function()
			r:Sub("Press the controller buttons. The button below is only for when it won't open.")
			return ok()
		end,
		buttons = { "It won't open" },
	})
	if got == "button" then
		r:Skip(label .. ": you said it won't open")
		return
	end
	local frame = Focus()
	local up = r:WaitStable(function() return (Alpha(frame) or 0) > 0.9 end, 1, 6)
	r:Verdict(up, ("%s: %s shows while the controller is in it (alpha %s)"):format(label, Name(frame),
		Steps.Show(Alpha(frame))))
	r:Shot(label .. " open")
	r:WaitFor("Press B to close it, then don't touch the mouse.", { check = function() return not ok() end })
	local down = r:WaitStable(function() return (Alpha(frame) or 1) < 0.1 end, 0.5, 20)
	r:Verdict(down, ("%s: %s fades again after B (alpha %s)"):format(label, Name(frame), Steps.Show(Alpha(frame))))
end

local function IsChat()
	local frame = Focus()
	local name = frame and ns.FrameName(frame)
	return type(name) == "string" and name:find("^ChatFrame%d") ~= nil
end

local failed

-- Whether the card holds the face buttons now.
local function Grabbed()
	local ok, action = pcall(GetBindingAction, "PAD1", true) -- (a 2-emote card leaves PAD4 alone)
	return ok and tostring(action):find("CinematicEmotePad", 1, true) ~= nil
end

-- Whether any button the card can take is bound to it now.
local function Ours()
	for _, key in ipairs({ "PADRSTICK", "PADDDOWN", "PAD1", "PAD2", "PAD3", "PAD4" }) do
		local ok, action = pcall(GetBindingAction, key, true)
		if ok and tostring(action):find("CinematicEmotePad", 1, true) then return true end
	end
	return false
end

-- A card up with its face buttons taken by the grab button key.
local function Grab(r, key, press)
	r:Set("emoteVisionPadGrab", key)
	ns.HideEmoteCard()
	if not Card(r) then
		r:Fail("no card came up")
		return false
	end
	local got = r:WaitFor(press, { check = Grabbed, buttons = { "Nothing happened" } })
	State(r, "after the grab button")
	if got == "button" then
		r:Verdict(false, "the card's grab button did nothing (you said)")
		return false
	end
	return true
end

-- Back out of whatever view is open.
local function Closed(r)
	ns.HideEmoteCard()
	if Focus() ~= nil then
		r:WaitFor("Press B until everything is closed.", { check = function() return Focus() == nil end,
			buttons = { "It's closed" } })
	end
end

-- The real mouse on the quest tracker with the gamepad UI on (a player, 2026-12-19: "i cant mousover quest
-- tracker in gamepad mode"). Every link from the cursor to the tracker's alpha, a line a second and at each
-- change: which one breaks is the answer.
local function TrackerEntry()
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == _G.ObjectiveTrackerFrame and entry.group == "quests" then return entry end
	end
end

local function FocusNames()
	local parts, frame = {}, ns.MouseFocus()
	while frame and #parts < 8 do
		if frame.IsForbidden and frame:IsForbidden() then
			parts[#parts + 1] = "forbidden"
			break
		end
		parts[#parts + 1] = Name(frame)
		frame = frame:GetParent()
	end
	return #parts > 0 and table.concat(parts, " < ") or "nothing"
end

-- luacheck: read globals IsGamePadCursorControlEnabled
-- The cursor inside the frame's rect, by numbers (not the game's IsMouseOver, which is what's in question).
local function Inside(frame)
	local x, y = GetCursorPosition()
	local scale = Steps.Num(frame:GetEffectiveScale())
	local left, bottom, width, height = frame:GetRect()
	left, bottom, width, height = Steps.Num(left), Steps.Num(bottom), Steps.Num(width), Steps.Num(height)
	if not (scale and left and bottom and width and height) then return false end
	x, y = x / scale, y / scale
	return x >= left and x <= left + width and y >= bottom and y <= bottom + height
end

-- The tracker's shown sections: whether the cursor is in one (numbers), and each one's two answers.
local function Sections(tracker)
	local inside, parts = false, {}
	for _, child in ipairs({ tracker:GetChildren() }) do
		if child ~= tracker.NineSlice and not child:IsForbidden() and child:IsVisible() then
			local here = Inside(child)
			inside = inside or here
			parts[#parts + 1] = ("%s rect %s IsMouseOver %s"):format(Name(child), tostring(here),
				tostring(ns.Flag(child:IsMouseOver())))
		end
	end
	return inside, table.concat(parts, "; ")
end

-- What the tracker holds: run qc9a8 found no shown section and couldn't say why (no quest tracked? moved?).
local function Contents(r, tracker, label)
	local parts = {}
	for _, child in ipairs({ tracker:GetChildren() }) do
		if not child:IsForbidden() then
			parts[#parts + 1] = ("%s %s"):format(Name(child), child:IsShown() and "shown" or "hidden")
		end
	end
	local log, header = _G.C_QuestLog, tracker.Header
	r:Log(("%s: watched quests %s, tracker shown %s, header shown %s; children: %s"):format(label,
		tostring(log and log.GetNumQuestWatches and log.GetNumQuestWatches()), tostring(tracker:IsShown()),
		tostring(header and header:IsShown()), table.concat(parts, ", ")))
end

local function HasSection(tracker)
	local _, sections = Sections(tracker)
	return sections ~= ""
end

local function MouseOnTracker(r)
	Steps.Cine(r, false)
	r:Sleep(2)
	local tracker, entry = _G.ObjectiveTrackerFrame, TrackerEntry()
	if not (tracker and entry) then
		r:Fail(("no tracker (%s) or no entry for it (%s)"):format(tostring(tracker ~= nil), tostring(entry ~= nil)))
		return
	end
	Contents(r, tracker, "CineMode off")
	if not HasSection(tracker) then
		local got = r:WaitFor("The test sees no quest in your tracker. Track one (open the Quest Log and track it).", {
			check = function() return HasSection(tracker) end,
			buttons = { "I can see one there" },
		})
		Contents(r, tracker, got == "button" and "you see a quest, the test doesn't" or "a quest tracked")
		r:Shot("the tracker, CineMode off")
		if got == "button" then
			r:Fail("a quest you see in the tracker is in none of its shown sections")
			return
		end
	end
	Steps.Cine(r, true)
	r:Sleep(2)
	Contents(r, tracker, "CineMode on")
	local start, last, lastAt, insideFor, at, upInside = nil, nil, 0, 0, GetTime(), 0
	r:WaitFor("Move the real mouse onto a quest's lines in the tracker (top right) and leave it there. "
		.. "It ends by itself after 20 seconds. Touch nothing on the controller.", {
		check = function()
			local now = GetTime()
			start = start or now
			local inside, sections = Sections(tracker)
			local alpha = Alpha(tracker)
			if inside then
				insideFor = insideFor + (now - at)
				if (alpha or 0) > 0.9 then upInside = upInside + (now - at) end
			end
			at = now
			local rows = ns.HoverRowsNow()
			local row = entry.row or ns.HoverRowFor(entry)
			local state = ("inside %s, focus %s, IsEntryHovered %s, FrameEntryHovered %s, hoverWas %s, row %s "
				.. "hovered %s blocked %s, faded %s, pad focus %s, mouselook %s, pad cursor %s; %s"):format(
				tostring(inside), FocusNames(), tostring(ns.IsEntryHovered(entry) and true or false),
				tostring(ns.FrameEntryHovered(entry, ns.MouseFocus()) and true or false),
				tostring(entry.hoverWas), tostring(row), tostring(rows and rows[row]),
				tostring(ns.HoverRowBlocked(row)), tostring(ns.IsFaded(tracker)), Name(ns.PadFocusFrame()),
				tostring(IsMouselooking and IsMouselooking()),
				tostring(IsGamePadCursorControlEnabled and IsGamePadCursorControlEnabled()), sections)
			if state ~= last or now - lastAt >= 1 then
				local x, y = GetCursorPosition()
				r:Log(("%.1f s, cursor %.0f,%.0f, alpha %s: %s"):format(now - start, x, y, Steps.Show(alpha), state))
				last, lastAt = state, now
			end
			return now - start >= 20
		end,
	})
	if insideFor < 3 then
		r:Fail(("the cursor was read inside the tracker for only %.1f s: nothing learned about the hover"):format(insideFor))
	else
		r:Verdict(upInside > 1, ("the mouse on the tracker: inside %.1f s, the tracker seen %.1f s of it"):format(
			insideFor, upInside))
	end
	r:Shot("mouse on the tracker", { behind = tracker })
end

ns.TestKit.Define({
	name = "emotepadbuffs",
	key = "emotePadBuffsTest",
	title = "Controller views show what you are picking",
	about = "view buffs, the quest tracker and chat by controller: shown in CineMode, faded after B",
	gamepad = true,
	cineMode = true,
	needs = "Out of a fight, standing still, a buff on you and a tracked quest; mouse left over the world",
	files = { "Frames.lua", "Visions/EmoteVision.lua" },
	settings = { "emoteVision", "emoteVisionHold", "emoteVisionPadGrab" },
	context = function()
		return ("emoteVision %s, grab %s, look %s, emote aura tooltip cvar %s"):format(
			tostring(ns.db and ns.db.emoteVision), tostring(ns.EmoteOpt("emoteVisionPadGrab")),
			tostring(ns.EmoteOpt("emoteVisionLook")), tostring(GetCVar("GamepadShowAutoAuraTooltip")))
	end,
	steps = {
		{ key = "open", proven = "q99b2: opened and moved with a card up; cards took no focus or buttons", title = "buff view with a card up", run = function(r)
			failed = false
			Steps.Cine(r, true)
			r:Set("emoteVision", true)
			r:Set("emoteVisionHold", 600) -- (the card stays up while you press)
			if ns.RefreshEmoteVision then ns.RefreshEmoteVision() end
			if not Card(r) then
				r:Fail("no card came up")
				failed = true
				return
			end
			if not Open(r, "card up") then failed = true end
			r:Shot("buff view, card up")
		end },
		{ key = "cards", proven = "q99b2: opened and moved with a card up; cards took no focus or buttons", title = "cards going and coming with the view open", handsOff = true, run = function(r)
			if not InBuffs() then
				r:Skip("the buff view isn't open")
				return
			end
			local _, button = Focus()
			local keys = Bindings()
			local function Check(label)
				local _, now = State(r, label)
				local same = InBuffs() and now == button and Bindings() == keys
				r:Verdict(same, ("%s: focus %s, same buff %s, same buttons %s"):format(label,
					tostring(InBuffs()), tostring(now == button), tostring(Bindings() == keys)))
				if not same then failed = true end
			end
			ns.HideEmoteCard()
			r:Sleep(1)
			Check("card taken away")
			r:Set("emoteVisionHold", 3)
			Card(r)
			Check("new card")
			r:Shot("buff view, new card")
			r:Sleep(5) -- (its 3 sec and its fade)
			Check("card faded by itself")
		end },
		{ key = "off", proven = "q99b2: opened and moved with a card up; cards took no focus or buttons", title = "the same with Emote Vision off", run = function(r)
			ns.HideEmoteCard()
			if not failed then
				r:Skip("nothing failed with cards on")
				return
			end
			r:Set("emoteVision", false)
			if ns.RefreshEmoteVision then ns.RefreshEmoteVision() end
			r:WaitFor("Press B until the buff view is closed", { check = function() return not InBuffs() end })
			Open(r, "Emote Vision off")
			r:Shot("buff view, Emote Vision off")
		end },
		{ key = "buffs", proven = "q242d: shown while focused, faded after B", title = "view buffs shows the buffs", run = function(r)
			ns.HideEmoteCard()
			Reveal(r, "buffs", "Hold LB + RB and press Y.", InBuffs)
		end },
		{ key = "quests", proven = "q242d: the same", title ="the quest tracker by controller", run = function(r)
			Reveal(r, "quest tracker", "Hold LB + RB and press D-pad up.", function()
				return Focus() ~= nil and Focus() == _G.ObjectiveTrackerFrame
			end)
		end },
		{ key = "chat", proven = "q242d: the same", title = "the chat by controller", run = function(r)
			Reveal(r, "chat", "Hold LB + RB and press D-pad down.", IsChat)
		end },
		-- (What the first runs never did: the card's face buttons taken, and the grab on the D-pad.)
		{ key = "grabopen", title = "Y after the card's grab button", run = function(r)
			r:Set("emoteVision", true)
			r:Set("emoteVisionHold", 600)
			if not Grab(r, "PADRSTICK", "Click the right stick in. Keep standing still.") then return end
			local got = r:WaitFor("Now hold LB + RB and press Y, within 5 seconds.", {
				check = function() return InBuffs() or not ns.EmoteCardShown() end,
				buttons = { "Nothing happened" },
			})
			State(r, "grabbed, after LB+RB+Y")
			r:Verdict(InBuffs(), ("grabbed: LB+RB+Y opens the buff view (%s)"):format(
				got == "button" and "nothing happened, you said"
				or InBuffs() and "it did" or "the card took the press and went"))
			r:Shot("grabbed, after Y")
			Closed(r)
		end },
		{ key = "grabview", title = "the grab button with the buff view open", run = function(r)
			r:Set("emoteVision", true)
			r:Set("emoteVisionHold", 600)
			r:Set("emoteVisionPadGrab", "PADRSTICK")
			Card(r)
			if not Open(r, "view first") then return end
			r:WaitFor("Click the right stick in (nothing should happen), then click Done.", {
				buttons = { "Done" },
			})
			local _, button = State(r, "view open, after the grab")
			r:Log("grabbed now: " .. tostring(Grabbed()))
			-- (qa0e7: A in the open view went to the card. Its bindings say it now: nothing to press.)
			r:Verdict(not Ours() and ns.EmoteCardShown(), ("view open: the card up (%s), holding no button (%s); button %s")
				:format(tostring(ns.EmoteCardShown() and true or false), tostring(not Ours()), Name(button)))
			r:Shot("view open, after the grab")
			Closed(r)
		end },
		{ key = "window", title = "your bags with a card up", run = function(r)
			r:Set("emoteVision", true)
			r:Set("emoteVisionHold", 600)
			r:Set("emoteVisionPadGrab", "PADRSTICK")
			ns.HideEmoteCard()
			Card(r)
			-- (Do the bags count as a view the card yields to? Read while they're open.)
			local got = r:WaitFor("Open your bags by controller and keep them open.", {
				check = function() return Focus() ~= nil end,
				buttons = { "They're open" },
			})
			r:Sleep(0.5)
			local frame = State(r, "bags, card up")
			r:Verdict(frame ~= nil and not Ours(), ("bags open: focus %s (%s), the card holds no button (%s)"):format(
				Name(frame), got == "button" and "your click" or "seen", tostring(not Ours())))
			r:Shot("bags, card up")
			Closed(r)
		end },
		{ key = "dpad", title = "the grab button set to D-pad down", run = function(r)
			r:Set("emoteVision", true)
			r:Set("emoteVisionHold", 600)
			r:Set("emoteVisionPadGrab", "PADDDOWN")
			ns.HideEmoteCard()
			Card(r)
			State(r, "D-pad grab, card up")
			local got = r:WaitFor("Hold LB + RB and press D-pad down, to open your chat.", {
				check = function() return IsChat() or Grabbed() end,
				buttons = { "Nothing happened" },
			})
			State(r, "D-pad grab, after LB+RB+down")
			r:Verdict(IsChat(), ("grab on D-pad down: LB+RB+down still opens chat (%s)"):format(
				IsChat() and "it did" or got == "button" and "nothing happened" or "the card grabbed instead"))
			r:Shot("D-pad grab, chat")
			Closed(r)
		end },
		{ key = "mouse", title = "the real mouse on the quest tracker", run = MouseOnTracker },
	},
})
