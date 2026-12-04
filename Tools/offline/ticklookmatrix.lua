-- The update tick asleep out of CineMode: how often its look runs, and what
-- wakes it (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-03-tick-long-look.md):
--   python -I Tools/offline/run.py Tools/offline/ticklookmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/ticklookmatrix.lua forever --base <ref>
--   tick-look: the tick asleep its whole wait (OFF, a second), CineMode on or
--     off, ns.perfOld.offLook or not. Seen: its looks in that second (each a
--     timer of the sleep's: ns.Pace asked). Out of CineMode with nothing
--     mouse-watched: one (the wait's end), 10 as before (offLook); in
--     CineMode: the mouse's pace, unchanged.
--   tick-look-wake: the tick asleep (out of CineMode with nothing watched, or
--     in CineMode), then one thing its look used to find: chat typing (the
--     game's ActivateChat), a tooltip shown or given a unit with the
--     Tooltips page on or off, a Show me demo, a unit frame part hidden, a
--     modifier key, death, a flight's start. Seen: awake at once or asleep
--     (in CineMode the look, 0.06 s, finds those without events, as before).
local client = arg and arg[1] or "forever"
local now = 1000
-- (The sleep's timers, run by Pump as the game would; the game's chat
-- activation as each client names it; hooksecurefunc for those and the
-- tooltip's SetUnit, each hook after the call, each in a pcall.)
local timers = {}
local hooks = {}
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(game)
	-- (The player frame and its portrait, a unit frame part to hide.)
	game.CreateFrame("Frame", "PlayerFrame", UIParent)
	game.CreateFrame("Frame", "PlayerPortrait", PlayerFrame)
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	IsMouselooking = function() return false end
	IsModifierKeyDown = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitOnTaxi = function() return false end
	ChatEdit_GetActiveWindow = function() return nil end -- (no chat typing, ns.IsChatActive)
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
	local function Activate() end
	if client == "forever" then
		-- (Forever, Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua; ChatEdit_ActivateChat
		-- the same function under its old name, Deprecated_ChatFrame.lua.)
		ChatFrameUtil = { ActivateChat = Activate }
		ChatEdit_ActivateChat = Activate
	else
		ChatEdit_ActivateChat = Activate
	end
	hooksecurefunc = function(t, key, fn)
		if type(t) ~= "table" then t, key, fn = _G, t, key end
		local wanted = (t == _G and key == "ChatEdit_ActivateChat") or (t == ChatFrameUtil and key == "ActivateChat")
			or (t == GameTooltip and key == "SetUnit")
		if not wanted then return end
		hooks[t] = hooks[t] or {}
		local list = hooks[t][key]
		if not list then
			list = {}
			hooks[t][key] = list
			local orig = rawget(t, key) or function() end
			rawset(t, key, function(...)
				local r = orig(...)
				for _, hook in ipairs(list) do pcall(hook, ...) end
				return r
			end)
		end
		list[#list + 1] = fn
	end
end)
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")
wow.Fire("PLAYER_ENTERING_WORLD", true, false)

-- Runs the sleep's due timers up to seconds from now, a hundredth at a time
-- (a frame: one made while running waits for the next, as the game's).
-- Returns how many ran.
local function Pump(seconds)
	local ran = 0
	local stop = now + seconds
	while now < stop - 1e-9 do
		now = now + 0.01
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now + 1e-9 then table.insert(due, 1, table.remove(timers, i)) end
		end
		for _, t in ipairs(due) do
			ran = ran + 1
			pcall(t.fn)
		end
	end
	return ran
end
-- Quiet, settled, nothing kept up outside CineMode: what the tick sleeps on.
local function Settle(cine)
	for i = #timers, 1, -1 do timers[i] = nil end
	if ns.idleTick.sleep.on then ns.idleTick.Resume("test") end
	ns.idleTick.sleep.pending = false
	ns.lastCinematic = cine
	ns.framesSettled, ns.framesFadeOnly, ns.framesWake = true, nil, nil
	ns.previewRows, ns.layoutFadeUntil, ns.fadeDemo, ns.effectsDemo, ns.plateDemo = nil, nil, nil, nil, nil
	ns.playerMoving, ns.stopWhileGliding = false, nil
	ns.idleTick.busyUntil, ns.idleTick.restFading = 0, nil
	ns.perfOld = nil
	-- (The mouse read once where it is: not a move at the first look.)
	now = now + 0.1
	ns.Pace()
end

Matrix.Run({
	name = "tick-look",
	fixed = { client = client },
	dims = { { "cine", { "off", "on" } }, { "pace", { "new", "offLook" } } },
	cell = function(c)
		Settle(c.cine == "on")
		if c.pace == "offLook" then ns.perfOld = { offLook = true } end
		ns.idleTick.Sleep(ns.idleTick.OFF, c.cine == "on")
		if not ns.TickAsleep() then return "never asleep" end
		local looks = Pump(ns.idleTick.OFF + 0.05)
		-- (A tenth either way of float time: buckets.)
		local pace = looks <= 2 and "one look" or (looks >= 9 and looks <= 12) and "ten a second"
			or (looks >= 15 and looks <= 19) and "the mouse's pace" or ("%d looks"):format(looks)
		local out = pace .. (ns.TickAsleep() and ", still asleep" or ", woken at its wait")
		ns.perfOld = nil
		return out
	end,
	pins = {
		{ "cine=off", "ten a second, woken at its wait" },
		{ "cine=off pace=new", "one look, woken at its wait" },
		-- (In CineMode the mouse's pace, 0.06 s: 16 looks, then the wait's end.)
		{ "cine=on", "the mouse's pace, woken at its wait" },
	},
})

local PROBES = {
	idle = function() end,
	chat = function()
		if client == "forever" then ChatFrameUtil.ActivateChat({}) else ChatEdit_ActivateChat({}) end
	end,
	-- (An addon calling the old name, Forever; the only name in this fake retail.)
	["chat-old-name"] = function() ChatEdit_ActivateChat({}) end,
	["tooltip-shown"] = function()
		GameTooltip:Show()
		local onShow = GameTooltip._scripts and GameTooltip._scripts.OnShow
		if onShow then pcall(onShow, GameTooltip) end
	end,
	["tooltip-unit"] = function() pcall(GameTooltip.SetUnit, GameTooltip, "mouseover") end,
	showme = function()
		if not ns.ShowMe("plates", nil, true) then error("Show me didn't start") end
	end,
	-- (The HUD page and its Unit frames section on, the switches over them
	-- too, and the player's portrait hidden by its row.)
	["unit-part"] = function()
		local switch = "showInUnits"
		while switch do
			ns.db[switch] = true
			switch = ns.PageSwitchOf(switch)
		end
		ns.db["unitPartPlayer" .. tostring(ns.UNIT_PARTS[1])] = false
		ns.ApplyUnitFrameParts()
		if not ns.AnyUnitPartHidden() then error("no part hidden") end
	end,
	modifier = function() wow.Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1) end,
	death = function() wow.Fire("PLAYER_DEAD") end,
	flight = function() wow.Fire("PLAYER_CONTROL_LOST") end,
}
local PROBE_NAMES = { "idle", "chat", "chat-old-name", "tooltip-shown", "tooltip-unit", "showme", "unit-part",
	"modifier", "death", "flight" }
local tooltipsHandled = ns.TooltipsHandled
Matrix.Run({
	name = "tick-look-wake",
	fixed = { client = client },
	dims = { { "cine", { "off", "on" } }, { "tooltips", { "on", "off" } }, { "probe", PROBE_NAMES } },
	cell = function(c)
		Settle(c.cine == "on")
		ns.TooltipsHandled = function() return c.tooltips == "on" end
		ns.idleTick.Sleep(ns.idleTick.OFF, c.cine == "on")
		if not ns.TickAsleep() then return "never asleep" end
		local ok, err = pcall(PROBES[c.probe])
		local out = ok and (ns.TickAsleep() and "asleep" or "awake") or ("probe failed: " .. tostring(err))
		ns.TooltipsHandled = tooltipsHandled
		if ns.StopShowMe then pcall(ns.StopShowMe) end
		if c.probe == "unit-part" then -- (none hidden again, for the next cell)
			ns.db["unitPartPlayer" .. tostring(ns.UNIT_PARTS[1])] = nil
			ns.ApplyUnitFrameParts()
		end
		GameTooltip:Hide()
		return out
	end,
	pins = {
		-- (Its events: at once, either way.)
		{ "", "awake" },
		{ "probe=idle", "asleep" },
		-- (In CineMode the look finds the rest within 0.06 s, as before: no wake.)
		{ "cine=on probe=chat", "asleep" },
		{ "cine=on probe=chat-old-name", "asleep" },
		{ "cine=on probe=tooltip-shown", "asleep" },
		{ "cine=on probe=tooltip-unit", "asleep" },
		{ "cine=on probe=showme", "asleep" },
		{ "cine=on probe=unit-part", "asleep" },
		-- (The Tooltips page off: a tooltip holds nothing, idleTick.TooltipHolds.)
		{ "tooltips=off probe=tooltip-shown", "asleep" },
		{ "tooltips=off probe=tooltip-unit", "asleep" },
	},
})
