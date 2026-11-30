-- Jump watch: why a Space press sometimes doesn't jump (user, 2026-11-30:
-- "sometimes my space bar does not work for jump", out in the open, no NPC
-- talk). On by itself in the dev copy, till turned off. Each press of a key
-- bound to Jump goes in CinematicDB.jumpWatchLog (the last 400 lines):
--   - jumped: the jump call ran and you left the ground;
--   - CALLED, NO JUMP: the jump call ran, the game didn't jump (state logged);
--   - MISS: the key went down but the jump call never ran: what the key was
--     bound to then (overrides counted), which text box had the keyboard, and
--     the frames on screen holding the keyboard without passing it on;
--   - "jump call, no press seen": the call ran with no key seen down (a tap
--     shorter than a frame, or another key/button bound to Jump).
-- A failed jump with no line at that time at all: the game never saw the key
-- go down (the keyboard or Windows, not the game or an addon).
-- Only watches: polls IsKeyDown each frame and hooks JumpOrAscendStart; it
-- takes no keys and binds nothing. While a chat box has the keyboard, a red
-- marker mid-screen says so (every miss so far was then). Dev copy only.
--
-- A kit test (Dev/TestKit.lua), /cine debug jumpwatch [off]:
--   1 watch: turns the watch on (or off, kept off), hands off.
--   2 jump: press Space once; PASS once that press is logged as jumped.
local _, ns = ...

local KEEP = 400
local SETTLE = 0.5 -- seconds after a press to see whether the call ran and you left the ground

local function Say(text)
	local log = CinematicDB and CinematicDB.jumpWatchLog
	if not log then return end
	log[#log + 1] = ("%s %s"):format(date("%H:%M:%S"), text)
	while #log > KEEP do table.remove(log, 1) end
end

local function Call(fn, ...)
	if not fn then return nil end
	local ok, a = pcall(fn, ...)
	if ok then return a end
	return nil
end

local function Yes(value) return ns.Flag and ns.Flag(value) or value and true or false end

-- You now: in a fight, mounted, swimming, flying, falling, sitting-ish, rooted
-- can't be read; speed shows moving.
local function State()
	return ("combat %s, mounted %s, swim %s, flying %s, falling %s, speed %.1f, casting %s, channel %s"):format(
		tostring(InCombatLockdown()), tostring(Yes(Call(IsMounted))), tostring(Yes(Call(IsSwimming))),
		tostring(Yes(Call(IsFlying))), tostring(Yes(Call(IsFalling))), tonumber(Call(GetUnitSpeed, "player")) or -1,
		tostring(Call(UnitCastingInfo, "player")), tostring(Call(UnitChannelInfo, "player")))
end

local function Name(frame)
	if not frame then return "none" end
	local ok, name = pcall(frame.GetName, frame)
	if ok and name then return name end
	local parent = Call(frame.GetParent, frame)
	local parentName = parent and Call(parent.GetName, parent)
	return ("%s (in %s)"):format(tostring(Call(frame.GetObjectType, frame)), tostring(parentName or "?"))
end

-- Frames on screen taking the keyboard and not passing it on (they'd get a
-- key before the game's bindings do).
local function KeyboardHolders()
	local found = {}
	local frame = EnumerateFrames and EnumerateFrames()
	local count = 0
	while frame and count < 20000 do
		count = count + 1
		local ok, takes = pcall(function()
			return frame:IsVisible() and frame:IsKeyboardEnabled()
				and not (frame.GetPropagateKeyboardInput and frame:GetPropagateKeyboardInput())
		end)
		if ok and takes then found[#found + 1] = Name(frame) end
		frame = EnumerateFrames(frame)
	end
	return #found > 0 and table.concat(found, ", ") or "none"
end

-- A text box as it looks: shown, its alpha on screen (ours fade the chat),
-- and the start of what's in it. (2026-11-30's MISS lines: ChatFrame1EditBox
-- had the keyboard; whether you could see it, not known then.)
local function BoxLooks(box)
	if not box then return "" end
	local text = Call(box.GetText, box)
	return (" (visible %s, alpha on screen %.2f, text %q)"):format(tostring(Yes(Call(box.IsVisible, box))),
		tonumber(Call(box.GetEffectiveAlpha, box)) or -1, type(text) == "string" and text:sub(1, 40) or "?")
end

-- Who opened a chat box: the addon lines of the stack at its focus.
local function Caller()
	local stack = Call(debugstack, 3, 12, 0) or ""
	local lines = {}
	for line in stack:gmatch("[^\n]+") do
		if line:find("AddOns", 1, true) and not line:find("JumpWatch", 1, true) then
			lines[#lines + 1] = line:gsub("^.-AddOns[/\\]", ""):sub(1, 90)
		end
		if #lines >= 3 then break end
	end
	return #lines > 0 and table.concat(lines, " < ") or "no addon in the stack (the game's own key or click)"
end

local watch = { on = false, keys = {}, down = {}, lastCall = 0, presses = 0, jumped = 0 }

local chatHooked
local function HookChatBoxes()
	if chatHooked then return end
	chatHooked = true
	for i = 1, tonumber(NUM_CHAT_WINDOWS) or 10 do
		local box = _G["ChatFrame" .. i .. "EditBox"]
		if box and box.HookScript then
			box:HookScript("OnEditFocusGained", function(self)
				if watch.on then Say(("chat box %s took the keyboard: %s%s"):format(Name(self), Caller(), BoxLooks(self))) end
			end)
			box:HookScript("OnEditFocusLost", function(self)
				if watch.on then Say(("chat box %s let the keyboard go%s"):format(Name(self), BoxLooks(self))) end
			end)
		end
	end
end

local function Bound(key)
	return ("%s (override counted: %s)"):format(tostring(Call(GetBindingAction, key)),
		tostring(Call(GetBindingAction, key, true)))
end

local watcher = CreateFrame("Frame")

-- The keys bound to Jump now (Space, or whatever you use).
local function JumpKeys()
	wipe(watch.keys)
	local ok, keys = pcall(function() return { GetBindingKey("JUMP") } end)
	for _, key in ipairs(ok and keys or {}) do
		if type(key) == "string" then watch.keys[key] = true end
	end
	if not next(watch.keys) then watch.keys.SPACE = true end
end

local function Settle(key, at, focus, holders)
	local left = false
	-- (Pressed while still in the air from the last jump: the game doesn't jump
	-- again then. Said on the line, as the state at the end can't show it.)
	local airborne = "on the ground at the press"
	local function Look()
		if Yes(Call(IsFalling)) or Yes(Call(IsFlying)) then left = true end
	end
	-- (Looked at a few times: a short hop can be over by the end.)
	for i = 1, 5 do C_Timer.After(SETTLE * i / 5, Look) end
	C_Timer.After(SETTLE + 0.05, function()
		local called = watch.lastCall >= at - 0.05
		if called and watch.airAtCall then airborne = "in the air at the press" end
		if called and left then
			watch.jumped = watch.jumped + 1
			-- (In the air at the press, "jumped" may be the last jump still going.)
			Say(("%s: jumped%s"):format(key, airborne:find("in the air") and " (in the air at the press)" or ""))
		elseif called then
			Say(("%s: CALLED, NO JUMP (%s) | %s"):format(key, airborne, State()))
		else
			Say(("%s: MISS, no jump call | bound %s | text box %s | keyboard held by %s | %s"):format(key, Bound(key),
				focus, holders, State()))
			ns.Print(("jump watch: %s went down but the game didn't call Jump (logged)"):format(key))
		end
	end)
end

-- The marker: big text mid-screen while a chat box has the keyboard (user,
-- 2026-11-30: "idk when this is on visually"). Takes no mouse or keys.
local marker
local function ChatHasKeyboard()
	local focus = Call(GetCurrentKeyBoardFocus)
	local name = focus and Call(focus.GetName, focus)
	return type(name) == "string" and name:find("^ChatFrame%d+EditBox$") ~= nil
end
local function ShowMarker(on)
	if on and not marker then
		marker = CreateFrame("Frame", "CinematicJumpWatchMarker", UIParent)
		marker:SetFrameStrata("TOOLTIP")
		marker:SetSize(900, 60)
		marker:SetPoint("CENTER", 0, 180)
		marker:EnableMouse(false)
		local back = marker:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0.5, 0, 0, 0.6)
		local text = marker:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
		text:SetPoint("CENTER")
		text:SetTextColor(1, 1, 1)
		text:SetText("CHAT BOX HAS THE KEYBOARD: Space won't jump")
		marker.text = text
	end
	if marker and marker:IsShown() ~= (on and true or false) then marker:SetShown(on and true or false) end
end
watch.ShowMarker = ShowMarker

local function Poll()
	ShowMarker(ChatHasKeyboard())
	if not IsKeyDown then return end
	for key in pairs(watch.keys) do
		local down = Yes(Call(IsKeyDown, key))
		if down and not watch.down[key] then
			watch.presses = watch.presses + 1
			local at = GetTime()
			watch.lastPress = at
			-- (Read at the press: by the settle they may have gone.)
			local focusBox = Call(GetCurrentKeyBoardFocus)
			local focus = Name(focusBox) .. BoxLooks(focusBox)
			local holders = (watch.lastCall >= at - 0.05) and "-" or KeyboardHolders()
			Settle(key, at, focus, holders)
		end
		watch.down[key] = down
	end
end

local hooked
local function Start(quiet)
	if not hooked and JumpOrAscendStart then
		hooked = true
		hooksecurefunc("JumpOrAscendStart", function()
			if not watch.on then return end
			local now = GetTime()
			watch.lastCall = now
			-- (Read here, before the jump starts: the poll sees the key a frame
			-- after the call, already falling, and said "in the air" for every
			-- press on 2026-11-30.)
			watch.airAtCall = Yes(Call(IsFalling))
			-- (No key of Jump's seen down around it. The call runs before the
			-- next frame's poll sees the key: looked at a moment later. Every
			-- jump logged this on 2026-11-30 when looked at at once.)
			C_Timer.After(0.15, function()
				if not (watch.lastPress and math.abs(watch.lastPress - now) < 0.2) then
					Say("jump call, no press seen (a tap under a frame long, or another key or button) | " .. State())
				end
			end)
		end)
	end
	JumpKeys()
	HookChatBoxes()
	watch.on = true
	watcher:RegisterEvent("UPDATE_BINDINGS")
	watcher:SetScript("OnEvent", JumpKeys)
	ns.SetOnUpdate(watcher, function() ns.Guard(Poll) end)
	if not quiet then
		local keys = {}
		for key in pairs(watch.keys) do keys[#keys + 1] = key end
		Say(("--- watch on, jump keys: %s"):format(table.concat(keys, ", ")))
	end
end

local function Off()
	CinematicDB.jumpWatchOn = false -- (kept off: else it's on by itself)
	watch.on = false
	watcher:UnregisterAllEvents()
	ns.SetOnUpdate(watcher, nil)
	ShowMarker(false)
	Say("--- watch off")
end

local function Watch(r)
	if (r.arg or ""):find("off") then
		Off()
		r:Verdict(not watch.on and CinematicDB.jumpWatchOn == false,
			"watch off, kept off after a login; its lines: jumpWatchLog (after a /reload)")
		return
	end
	CinematicDB.jumpWatchOn = true
	CinematicDB.jumpWatchLog = CinematicDB.jumpWatchLog or {}
	Start()
	r:Verdict(watch.on and hooked == true, "watch on: play as usual; each Jump key press goes in jumpWatchLog "
		.. "(MISS lines say what took it)")
end

local function Jump(r)
	if not watch.on then return r:Skip("the watch is off (/cine debug jumpwatch turns it on)") end
	local before = watch.jumped
	local ok = r:WaitFor("JUMP once (Space), out of a fight, standing on the ground.",
		{ check = function() return watch.jumped > before end })
	local log = CinematicDB.jumpWatchLog or {}
	r:Log("last line: " .. tostring(log[#log]))
	r:Verdict(ok and watch.jumped > before, "your jump logged as jumped")
end

-- The chat box opened and closed by the test: both logged, with who opened it.
local function ChatBox(r)
	if not watch.on then return r:Skip("the watch is off (/cine debug jumpwatch turns it on)") end
	local open = _G.ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
	if not open then return r:Skip("no ChatFrame_OpenChat here") end
	local log = CinematicDB.jumpWatchLog
	local from = #log
	open("")
	local box = Call(GetCurrentKeyBoardFocus)
	r:Log("focus after opening: " .. Name(box) .. BoxLooks(box))
	r:Sleep(0.5)
	local markerUp = marker ~= nil and marker:IsVisible() and true or false
	r:Log(("marker with the chat box open: %s"):format(markerUp and "shown" or "NOT shown"))
	r:Shot("chat box open: the marker mid-screen")
	if box and box.ClearFocus then box:ClearFocus() end
	local closeChat = _G.ChatEdit_DeactivateChat or (ChatFrameUtil and ChatFrameUtil.DeactivateChat)
	if box and closeChat then pcall(closeChat, box) end
	r:Sleep(0.3)
	local took, went
	for i = from + 1, #log do
		if log[i]:find("took the keyboard", 1, true) then took = log[i] end
		if log[i]:find("let the keyboard go", 1, true) then went = log[i] end
	end
	r:Log("took: " .. tostring(took))
	r:Log("went: " .. tostring(went))
	r:Verdict(took ~= nil and took:find("JumpWatch", 1, true) == nil and went ~= nil,
		"the chat box taking and letting go of the keyboard both logged")
	local markerGone = not (marker and marker:IsShown())
	r:Verdict(markerUp and markerGone, ("the marker up while the chat box had the keyboard (%s), gone after (%s)")
		:format(markerUp and "yes" or "NO", markerGone and "yes" or "NO"))
end

ns.TestKit.Define({
	name = "jumpwatch",
	key = "jumpWatchTest",
	title = "Jump watch",
	about = "logs each Jump key press: jumped, or what took it (off: stops it)",
	gamepad = false,
	files = {},
	steps = {
		{ key = "watch", title = "the jump watch turned on (or off)", handsOff = true, seconds = 1, run = Watch },
		{ key = "chat", title = "the chat box's focus logged", handsOff = true, seconds = 2, run = ChatBox },
		{ key = "jump", title = "a jump logged", run = Jump },
	},
})

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
-- (On by itself in the dev copy since 2026-11-30: the missed jumps come
-- "sometimes". It only polls a key and hooks a call. Off only by "off".)
loader:SetScript("OnEvent", function()
	if CinematicDB and CinematicDB.jumpWatchOn ~= false then
		CinematicDB.jumpWatchLog = CinematicDB.jumpWatchLog or {}
		Say("--- login: watching")
		Start(true)
	end
end)
