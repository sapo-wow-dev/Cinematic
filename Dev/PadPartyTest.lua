-- /cine debug padparty: a v2.1.66 player on WoW Forever with the gamepad UI and
-- Controller Forever 3.9.75 (2026-12-19): the game freezes and the error shows
-- on opening a player's menu to invite. Their /cine log has
-- SetPreferredGamepadInteractTarget (then SpellStopCasting, ClearTarget)
-- forbidden and blamed on Cinematic, from closing the spellbook and the map,
-- the radial, chat. "Only with Controller Forever and Cinematic". This finds
-- the first moment one of the game's controller values turns an addon's, which
-- addon, and what game call ran just before. Ledger: Tools/tests/party-invite-pad.md.
--   1 setup   the player's changed settings, then Reload
--   2 login   Controller Forever on: what is already an addon's after a login
--   3 use     CineMode on: you walk, open a player menu and the spellbook
-- Read only but for the settings (put back). Into CinematicDB.padPartyTestLog.
-- Cost: nothing unless run; while running 8 slot reads every 0.1 s. Dev copy only.
local _, ns = ...

local CF = { "ControllerForever", "ControllerForever_AuctionHouse", "ControllerForever_Bags",
	"ControllerForever_ChatBug", "ControllerForever_EnemyList", "ControllerForever_FlightTimer",
	"ControllerForever_Gathering", "ControllerForever_Locales", "ControllerForever_LootRoll",
	"ControllerForever_Meter", "ControllerForever_Quests", "ControllerForever_TalkBox",
	"ControllerForever_Totems", "ControllerForever_WheelArt", "ControllerForever_WindowSkins" }

-- The player's changed settings that switch something on or off (their /cine
-- log; places, sizes and their Edit Mode layout's name left out).
local THEIRS = { damageVision = true, emoteVision = true, handleGamepad = false, handleHealVision = false,
	handleRangeHint = true, handleTooltips = true, letterboxAlways = true, lowHealth = true,
	questItemButton = true, questObjectGlow = true, questVision = true, shoulderCamFrames = false,
	targetArrowAlways = true, teleportVision = true, tooltipAlways = true }
local KEYS = {}
for key in pairs(THEIRS) do KEYS[#KEYS + 1] = key end
table.sort(KEYS)

local function Manager() return _G.GamepadSharedUtility and _G.GamepadSharedUtility.InputBindingManager end
local function Focus() return _G.GamepadMode and _G.GamepadMode.FrameControlsManager end

-- The values the blocked path reads, as { name, table, key }.
local function Slots()
	local list = {}
	local function add(name, t, key)
		if type(t) == "table" then list[#list + 1] = { name, t, key } end
	end
	local m, f, main = Manager(), Focus(), _G.GamepadMainActionBarFrame
	add("bindings.currentCoreBindingActive", m, "currentCoreBindingActive")
	add("bindings.assumeCoreBindingsUsable", m, "assumeCoreBindingsUsable")
	for i = 1, #(m and m.bindingSetStack or {}) do add("bindings.stack[" .. i .. "]", m.bindingSetStack, i) end
	add("focus.focusedFrame", f, "focusedFrame")
	for i = 1, #(f and f.shownFrames or {}) do add("focus.shownFrames[" .. i .. "]", f.shownFrames, i) end
	add("pageUnit.activeBar", main and main.PageUnit, "activeBar")
	add("popups.activePopup", _G.GamepadMode and _G.GamepadMode.PopupHandler, "activePopup")
	add("nav.activeInfo", _G.SmartNavigation, "activeInfo")
	return list
end

local ring, turned, ticker, hooked, invited = {}, {}, nil, false, false

local function Note(text)
	ring[#ring + 1] = ("%.2f %s"):format(GetTime(), text)
	while #ring > 8 do table.remove(ring, 1) end
end

local function Short(stack)
	return (tostring(stack or ""):gsub("Interface[/\\]AddOns[/\\]", ""):gsub("\n", " < ")):sub(1, 700)
end

-- A slot turned an addon's since the last look: logged once, with the calls before it.
local function Look(r, when)
	for _, slot in ipairs(Slots()) do
		local name, t, key = slot[1], slot[2], slot[3]
		local ok, secure, who = pcall(issecurevariable, t, key)
		if ok and not secure and not turned[name] then
			turned[name] = tostring(who)
			r:Log(("TURNED %s: %s, by %s (%s, fight %s, camera %s)"):format(name, tostring(t[key] ~= nil),
				tostring(who), when, tostring(InCombatLockdown()), tostring(ns.activeCam or "none")))
			for _, line in ipairs(ring) do r:Log("  before: " .. line) end
		end
	end
end

local function Hook(r)
	if hooked then return end
	hooked = true
	local function Watch(owner, label, names)
		if type(owner) ~= "table" then r:Log(label .. ": not there") return end
		for _, name in ipairs(names) do
			if type(owner[name]) == "function" then
				hooksecurefunc(owner, name, function()
					Note(label .. "." .. name .. " " .. Short(debugstack(3, 6, 4)))
					if ticker then Look(r, "right after " .. label .. "." .. name) end
				end)
			else
				r:Log(label .. "." .. name .. ": no such method")
			end
		end
	end
	Watch(Manager(), "bindings", { "AddBindingSet", "RemoveSet", "SetCoreBindingSet", "ClearBindings",
		"AssumeCoreBindingsAreUsable" })
	if C_PartyInfo and C_PartyInfo.InviteUnit then
		hooksecurefunc(C_PartyInfo, "InviteUnit", function()
			invited = true
			Note("invite sent")
			if ticker then Look(r, "right after the invite") end
		end)
	end
	Watch(Focus(), "focus", { "FrameShown", "FrameHidden", "FocusFrame", "HandlePopupShown" })
end

-- Every slot an addon wrote in the gamepad UI's tables, and what Controller
-- Forever's own taint watch kept (it names other addons under "first").
local function Scan(r, label)
	local found = ns.BuffTaintScan and ns.BuffTaintScan()
	if not found then r:Log(label .. ": no scan") return end
	local paths = {}
	for path, who in pairs(found) do
		if not path:find("BuffFrame", 1, true) and not path:find("DebuffFrame", 1, true)
			and not path:find("CVarCallbackRegistry", 1, true) then
			paths[#paths + 1] = path .. " (" .. who .. ")"
		end
	end
	table.sort(paths)
	r:Log(("%s: %d gamepad slot(s) written by an addon"):format(label, #paths))
	for i = 1, math.min(#paths, 40) do r:Log("  " .. paths[i]) end
	local db = _G.ControllerForeverDB
	for _, field in ipairs({ "taintOriginLog", "taintProbe" }) do
		local log = type(db) == "table" and db[field]
		r:Log(("%s: ControllerForeverDB.%s: %d entries"):format(label, field, type(log) == "table" and #log or 0))
		for i = math.max(1, (type(log) == "table" and #log or 0) - 2), type(log) == "table" and #log or 0 do
			local e = log[i]
			if type(e) == "table" then
				r:Log(("  %s %s by %s | first %s | %s"):format(tostring(e.when), tostring(e.field), tostring(e.by),
					table.concat(type(e.first) == "table" and e.first or {}, "; "),
					Short(table.concat(type(e.stack) == "table" and e.stack or {}, "\n"))))
			else
				r:Log("  " .. tostring(e):sub(1, 600))
			end
		end
	end
end

local function Start(r)
	Hook(r)
	ticker = ticker or C_Timer.NewTicker(0.1, function() Look(r, "0.1 s look") end)
end

local function Stop()
	if ticker then ticker:Cancel() ticker = nil end
end

-- What the player did before the freeze, each watched for (qb24c run 1: Done
-- was clicked 2 sec after the ask, so nothing was tested). A window counts
-- once it has been open and closed again.
local ACTIONS = {
	-- Run 2: the walk camera never ran ("camera none"); in their log it did,
	-- with its zoom keys, just before the first block. Windows count after it.
	{ key = "walk", words = "walk camera", done = function() return ns.activeCam == "walk" end },
	-- Runs 2, 3: radial, a menu, spellbook, map, settings: nothing. Their
	-- report: it happens inviting someone, after inspecting them; never tried.
	{ key = "inspect", words = "inspect", window = function() return _G.InspectFrame and _G.InspectFrame:IsShown() end },
	{ key = "invite", words = "invite", done = function() return invited end },
	{ key = "radial", words = "radial menu after it",
		window = function() return _G.GamepadRadial and _G.GamepadRadial:IsShown() end },
}

local function KeyFor(binding, fallback)
	return GetBindingKey(binding) or fallback
end

-- The check the ask waits on: true once every action was seen.
local function Watcher(r, state)
	return function()
		local left = {}
		for _, a in ipairs(ACTIONS) do
			if (a.window and not state.walk) or (a.key == "radial" and not state.invite) then
				left[#left + 1] = a.words
			elseif not state[a.key] then
				local ok, on = pcall(a.done or a.window)
				on = ok and on and true or false
				if a.window and on then state[a.key .. "Open"] = true end
				if (a.done and on) or (a.window and not on and state[a.key .. "Open"]) then
					state[a.key] = true
					Note("you: " .. a.words)
					Look(r, "after your " .. a.words)
					r:Log(("seen: %s (camera %s)"):format(a.words, tostring(ns.activeCam or "none")))
				else
					left[#left + 1] = a.words
				end
			end
		end
		local line = #left > 0 and ("Still to do: " .. table.concat(left, ", ")) or "All seen"
		if line ~= state.line then state.line = line r:Sub(line) end
		return #left == 0 and "all seen" or nil
	end
end

ns.TestKit.Define({
	name = "padparty",
	key = "padPartyTest",
	title = "Controller Forever: the blocked controller call",
	about = "with Controller Forever and the gamepad UI, what marks the game's controller bindings as an addon's (Forever)",
	needs = "WoW Forever, your controller; out of a fight, somewhere you can walk",
	gamepad = true,
	cineMode = true,
	addons = CF,
	settings = KEYS,
	files = { "Core.lua", "Frames.lua", "Support/ControllerForever.lua" },
	context = function()
		return ("gamepad UI %s, Controller Forever %s, Questie %s"):format(tostring(ns.GamepadUIOn()),
			tostring(ns.AddonUp("ControllerForever")), tostring(ns.AddonUp("Questie")))
	end,
	steps = {
		{ key = "setup", title = "the player's settings, then a Reload", run = function(r)
			for _, key in ipairs(KEYS) do r:Set(key, THEIRS[key]) end
			r:WaitFor("Reload, so their settings load from the start",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "login", title = "what is already an addon's after a login", run = function(r)
			r:Require(ns.GamepadUIOn(), "the gamepad UI is on")
			Start(r)
			Look(r, "at the start")
			Scan(r, "after login")
		end },
		{ key = "use", title = "CineMode: walk, a player's menu, the spellbook", run = function(r)
			r:Require(ns.GamepadUIOn(), "the gamepad UI is on")
			Start(r)
			local Steps = ns.TestSteps
			if not Steps.Cine(r, true) then return Stop() end
			Look(r, "CineMode on")
			local before = (ns.DevErrorCount and ns.DevErrorCount("blocked (no event)") or 0)
			local state = {}
			invited = false
			r:WaitFor(("First start the walk camera: walk mode (%s), then autorun (%s). Then with your controller,"
				.. " target another player, inspect them and close it. Open their menu, pick Invite. Then open"
				.. " and close the radial menu"):format(
				KeyFor("TOGGLERUN", "Toggle Run/Walk key"), KeyFor("TOGGLEAUTORUN", "Toggle Autorun key")),
				{ check = Watcher(r, state), buttons = { "Done anyway" } })
			local missed = {}
			for _, a in ipairs(ACTIONS) do
				if not state[a.key] then missed[#missed + 1] = a.words end
			end
			r:Verdict(#missed == 0, #missed == 0 and "every action was seen"
				or "not seen: " .. table.concat(missed, ", "))
			-- (/cine log's own two lines, Diagnostics.lua.)
			for _, want in ipairs({ "group: party invite sent", "group: inspect opened" }) do
				local found, log = false, ns.db.log or {}
				for i = #log, math.max(1, #log - 400), -1 do
					if tostring(log[i]):find(want, 1, true) then found = true break end
				end
				r:Verdict(found, "/cine log has \"" .. want .. "\"")
			end
			r:Sleep(2)
			Look(r, "after your actions")
			Scan(r, "after your actions")
			Stop()
			local after = (ns.DevErrorCount and ns.DevErrorCount("blocked (no event)") or 0)
			local n, list = 0, {}
			for name, who in pairs(turned) do n, list[#list + 1] = n + 1, name .. " by " .. who end
			table.sort(list)
			r:Log("turned: " .. (n > 0 and table.concat(list, ", ") or "nothing"))
			r:Verdict(after == before and n == 0, "nothing blocked and no controller value turned an addon's")
		end },
	},
})
