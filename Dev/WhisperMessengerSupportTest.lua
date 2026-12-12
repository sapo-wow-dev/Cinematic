-- Whisper Messenger's ready recipe (Tools/addon-kit/addons/WhisperMessenger.md)
-- and /cine debug wmsupport (dev copy only; ledger Tools/tests/whispermessenger.md):
-- its icon's row, the Chat hover group and what keeps the icon up
-- (Support/WhisperMessenger.lua), in CineMode with the row ticked off everywhere.
--   solo/back  Whisper Messenger alone for the run (a Reload click each)
--   found      its icon, its unread badge, the Chat group's row
--   hide       the icon fades in CineMode and stays gone
--   hover      your mouse on chat, then where the icon is
--   unread     one whisper from you to yourself, sent by your click: the icon comes up and stays;
--              the Chat page's setting off: it goes
--   window     its window open: the icon stays up in its header, read: it goes
--   clear      its own transparency: kept out of CineMode, ours on top in it
--   minimap    its minimap icon, with the Addon buttons row
-- Yours: two Reload clicks, two mouse moves, one click to whisper yourself
-- and one Shift-click on the icon, to mark it read.
-- Into CinematicDB.wmSupportTestLog.
local _, ns = ...
local Kit = ns.TestKit
local ADDON, ROW, KEY = "WhisperMessenger", "addon:wmIcon", "wmIcon"
local ICON, WINDOW, MAP = "WhisperMessengerToggleIcon", "WhisperMessengerWindow", "WhisperMessengerMinimapIcon"

local function Icon() return rawget(_G, ICON) end
local function Settings()
	local saved = rawget(_G, "WhisperMessengerDB")
	return type(saved) == "table" and type(saved.settings) == "table" and saved.settings or nil
end

-- Its icon and its minimap icon both, for the run: set as its saved settings
-- come in, before it reads them (our files load first, so this hears its
-- ADDON_LOADED first). Only in this test's run.
do
	local load = CreateFrame("Frame")
	load:RegisterEvent("ADDON_LOADED")
	load:SetScript("OnEvent", function(self, _, name)
		if name ~= ADDON then return end
		self:UnregisterAllEvents()
		if not (CinematicDB and CinematicDB.wmSupportBoth) then return end
		local saved = rawget(_G, "WhisperMessengerDB")
		if type(saved) ~= "table" then
			saved = {}
			rawset(_G, "WhisperMessengerDB", saved)
		end
		saved.settings = type(saved.settings) == "table" and saved.settings or {}
		if CinematicDB.wmSupportModeWas == nil then CinematicDB.wmSupportModeWas = saved.settings.iconMode or "widget" end
		saved.settings.iconMode = "both"
	end)
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "its floating icon up",
	ready = function()
		local icon = Icon()
		if type(icon) ~= "table" then return false, "its icon isn't made" end
		return ns.Flag(icon:IsShown()), "its icon is hidden: its Icon mode has no widget"
	end,
	guide = {
		"Type /wmsg to open its window",
		"Open its settings, then Icons",
		"Set Icon mode to Widget",
	},
})

-- How much of the icon shows, by our own fade and on the screen.
local function Entry(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then return entry end
	end
end
local function Seen(frame) return frame:GetEffectiveAlpha() / UIParent:GetEffectiveAlpha() end
local function Badge()
	for _, child in ipairs({ Icon():GetChildren() }) do
		local texts, text = 0, nil
		for _, region in ipairs({ child:GetRegions() }) do
			if region:GetObjectType() == "FontString" then texts, text = texts + 1, region end
		end
		if texts == 1 then return child, text end
	end
end
local function Say(r, what)
	local entry, badge = Entry(Icon()), Badge()
	local why = ns.KEEP_UP[ICON] and ns.KEEP_UP[ICON]()
	r:Log(("%s: icon %.2f (aimed at %s), badge %s, kept up by %s"):format(what, Seen(Icon()),
		tostring(entry and entry.alpha), badge and tostring(ns.Flag(badge:IsShown())) or "not found", tostring(why)))
end
-- Waits up to seconds for the icon to be up (or gone); how long it took.
local function Settle(r, up, seconds)
	local started = GetTime()
	while GetTime() - started < seconds do
		local seen = Seen(Icon())
		if up and seen > 0.95 or not up and seen < 0.02 then break end
		r:Sleep(0.1)
	end
	return GetTime() - started
end

-- The row faded and ticked off everywhere, so only what's tested brings it up.
local LISTS = { "cineShow", "combatShow", "calmShow", "enemyShow", "friendlyShow" }
local function RowOff(r)
	local was = {}
	local lists = {}
	for _, list in ipairs(LISTS) do lists[#lists + 1] = list end
	for _, place in ipairs(ns.PLACE_SHOW) do lists[#lists + 1] = place.list end
	for _, list in ipairs(lists) do
		ns.db[list] = ns.db[list] or {}
		local value = ns.db[list][ROW]
		was[list] = value == nil and "unset" or value
	end
	local rule = ns.db.frameRules and ns.db.frameRules[ROW]
	r:Keep("wmRow", { lists = was, rule = rule or "unset", on = ns.db.addonFrames[KEY] == nil and "unset" or ns.db.addonFrames[KEY] })
	for _, list in ipairs(lists) do ns.db[list][ROW] = false end
	if ns.db.frameRules then ns.db.frameRules[ROW] = nil end
	ns.db.addonFrames[KEY] = true
	ns.BumpSettings()
	ns.BuildManagedList()
end
local function Cine(r, on)
	if not (ns.IsCineModeOn and Cinematic_ToggleCineMode) then return end
	r.cineAllowed = true
	r:Keep("wmCine", ns.IsCineModeOn() and true or false)
	if (ns.IsCineModeOn() and true or false) ~= on then Cinematic_ToggleCineMode() end
end
-- In CineMode with the row off; false (and said) when the icon isn't there.
local function Start(r)
	if not ns.AddonUp(ADDON) then r:Skip("Whisper Messenger isn't loaded") return false end
	if not r:AddonReady(ADDON) then return false end
	RowOff(r)
	r:Set("chatUntilWhisperRead", true)
	Cine(r, true)
	return true
end
local function Toggle()
	SlashCmdList.WHISPERMESSENGER("")
end
local function WindowUp()
	local window = rawget(_G, WINDOW)
	return type(window) == "table" and ns.Flag(window:IsShown()) or false
end

local function Found(r)
	if not ns.AddonUp(ADDON) then return r:Skip("Whisper Messenger isn't loaded") end
	if not r:AddonReady(ADDON) then return end
	RowOff(r)
	local entry = Entry(Icon())
	r:Verdict(entry ~= nil and entry.group == ROW, "its icon fades by its own row (" .. tostring(entry and entry.group) .. ")")
	local badge, text = Badge()
	r:Verdict(badge ~= nil, "its unread badge found by its shape")
	for i, child in ipairs({ Icon():GetChildren() }) do
		local kinds = {}
		for _, region in ipairs({ child:GetRegions() }) do kinds[#kinds + 1] = region:GetObjectType() end
		r:Log(("icon child %d: %s, shown %s, %s"):format(i, child:GetObjectType(), tostring(child:IsShown()), table.concat(kinds, ",")))
	end
	if badge then r:Fields("badge", { shown = function() return badge:IsShown() end, text = function() return text:GetText() end }) end
	r:Verdict(ns.KEEP_UP[ICON] ~= nil, "its keep-up is in")
	local inChat = false
	for _, group in ipairs(ns.GetHoverGroups()) do
		local has = {}
		for _, member in ipairs(group.members) do has[member] = true end
		if has.chat and has[ROW] then inChat = true end
	end
	r:Verdict(inChat, "it's in the Hover Group that has chat (your own groups: " .. tostring(ns.db.hoverGroups ~= nil) .. ")")
end

local function Hide(r)
	if not Start(r) then return end
	local badge = Badge()
	if badge and ns.Flag(badge:IsShown()) then
		r:Log("unread whispers already there: its badge hidden for this step")
		badge:Hide()
	end
	local took = Settle(r, false, 8)
	Say(r, "CineMode")
	r:Verdict(Seen(Icon()) < 0.02, ("the icon is gone in CineMode (%.1f s)"):format(took))
	r:Shot("CineMode: no icon", { before = 0.3 })
	local most = 0
	for _ = 1, 40 do
		r:Sleep(0.1)
		most = math.max(most, Seen(Icon()))
	end
	r:Verdict(most < 0.02, ("it stays gone for 4 s (most %.2f)"):format(most))
end

local function Hover(r)
	if not Start(r) then return end
	Settle(r, false, 8)
	local chat = _G.ChatFrame1
	r:WaitFor("Move your mouse onto your chat window and leave it there", { check = function()
		return ns.Flag(chat:IsMouseOver()) and not ns.Flag(Icon():IsMouseOver())
	end })
	local took = Settle(r, true, 4)
	Say(r, "mouse on chat")
	r:Verdict(Seen(Icon()) > 0.95, ("the mouse on chat brings the icon up (%.1f s)"):format(took))
	r:WaitFor("Now move your mouse onto Whisper Messenger's icon and leave it there", { check = function()
		return ns.Flag(Icon():IsMouseOver())
	end })
	r:Sleep(1.5)
	local entry = Entry(chat)
	Say(r, "mouse on the icon")
	r:Verdict(Seen(Icon()) > 0.95, "the mouse on the icon keeps it up")
	r:Verdict(entry ~= nil and (entry.alpha or 0) > 0.95, ("and chat with it (%s)"):format(tostring(entry and entry.alpha)))
end

-- Your name as a whisper takes it: first and last on Forever (its first alone
-- is nobody: q0266's whisper never arrived, "No player named").
local function FullName()
	local util = _G.NameUtil
	if util and util.GetUnmodifiedUnitFullName then return util.GetUnmodifiedUnitFullName("player") end
	return (UnitName("player"))
end

-- An unread whisper: yours to yourself, sent from your click only (it's a
-- message from your character). Says whether it arrived and whether the addon
-- counted it; if it didn't count, the badge shown by the test stands in, and
-- the checks that need a real one are skipped, not passed. True, then whether
-- it's real.
local function MakeUnread(r)
	local badge, text = Badge()
	if not badge then return false end
	if ns.Flag(badge:IsShown()) then r:Log("already unread: " .. tostring(text:GetText())) return true, true end
	local heard
	local ear = CreateFrame("Frame")
	ear:RegisterEvent("CHAT_MSG_WHISPER")
	ear:RegisterEvent("CHAT_MSG_SYSTEM")
	ear:SetScript("OnEvent", function(_, event, words)
		if event == "CHAT_MSG_WHISPER" then heard = "it arrived"
		elseif not heard then heard = "the game said: " .. Kit.Shown(words) end
	end)
	local _, answer = r:WaitFor("Click to whisper yourself \"Cinematic test\", then keep your mouse away from chat",
		{ buttons = { "Whisper myself", "Skip" } })
	if answer == "Whisper myself" then
		heard = nil
		local Send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
		r:Probe("whisper yourself", Send, "Cinematic test", "WHISPER", nil, FullName())
		for _ = 1, 50 do
			r:Sleep(0.1)
			if ns.Flag(badge:IsShown()) then break end
		end
	end
	ear:UnregisterAllEvents()
	local real = ns.Flag(badge:IsShown()) and true or false
	r:Log(("whisper to yourself: %s; the addon's own badge up: %s (%s)"):format(
		heard or (answer == "Whisper myself" and "nothing heard" or "not sent"), tostring(real), Kit.Shown(text:GetText())))
	if real then
		r:Verdict(true, "a real unread whisper shows the badge we found")
	else
		r:Skip("no real unread whisper: the test's own badge stands in from here")
		text:SetText("1")
		badge:Show()
	end
	return true, real
end

local function Unread(r)
	if not Start(r) then return end
	local found, real = MakeUnread(r)
	if not found then return r:Fail("no badge to show") end
	r:Prompt("Keep your mouse away from chat (about 25 s)", "The test does the rest.", 25, nil, true)
	local took = Settle(r, true, 4)
	Say(r, "unread")
	r:Verdict(Seen(Icon()) > 0.95, ("an unread whisper brings the icon up (%.1f s)"):format(took))
	r:Shot("unread: the icon up, chat as it was", { before = 0.3 })
	local least = 1
	for _ = 1, 60 do
		r:Sleep(0.1)
		least = math.min(least, Seen(Icon()))
	end
	r:Verdict(least > 0.95, ("it stays up while unread (least %.2f in 6 s)"):format(least))
	r:Set("chatUntilWhisperRead", false)
	Settle(r, false, 8)
	Say(r, "the Chat page's setting off")
	r:Verdict(Seen(Icon()) < 0.02, "the Chat page's setting off: unread doesn't keep it up")
	r:Set("chatUntilWhisperRead", true)
	Settle(r, true, 7)
	r:Verdict(Seen(Icon()) > 0.95, "on again: it's back")
	if not real then return r:Skip("reading a real whisper: there was none") end
	-- (Its own way to mark them all read.)
	local badge = Badge()
	r:WaitFor("Shift-click Whisper Messenger's icon, then move your mouse off it", { check = function()
		return not ns.Flag(badge:IsShown()) and not ns.Flag(Icon():IsMouseOver())
	end })
	local gone = Settle(r, false, 10)
	Say(r, "marked read")
	r:Verdict(Seen(Icon()) < 0.02, ("read: the icon goes (%.1f s)"):format(gone))
end

local function Window(r)
	if not Start(r) then return end
	r:Prompt("Keep your mouse away from chat (about 20 s)", "The test does the rest.", 20, nil, true)
	local badge = Badge()
	if not WindowUp() then Toggle() end
	r:Sleep(2.5)
	r:Verdict(WindowUp(), "its window opens")
	if badge then badge:Hide() end -- (so only the window keeps it up)
	r:Sleep(3)
	Say(r, "window open")
	r:Probe("the icon's place", function() return Icon():GetPoint(1) end)
	r:Verdict(Seen(Icon()) > 0.95, "its window open: the icon stays up")
	r:Shot("its window open, the icon in its header", { before = 0.3 })
	if WindowUp() then Toggle() end
	Settle(r, false, 8)
	Say(r, "window closed, read")
	r:Verdict(not WindowUp() and Seen(Icon()) < 0.02, "closed and read: the icon goes")
end

local function Clear(r)
	if not Start(r) then return end
	local settings = Settings()
	if not settings then return r:Fail("no saved settings of its to change") end
	local badge = Badge()
	if badge then badge:Hide() end
	r:Keep("wmClear", settings.widgetTransparency or 0)
	settings.widgetTransparency = 0.4
	Settle(r, false, 8)
	-- (Its own leave script: what it runs as the mouse leaves, its alpha set again.)
	r:Probe("its leave script", Icon():GetScript("OnLeave"), Icon())
	r:Sleep(1)
	Say(r, "faded, its own alpha set again")
	r:Verdict(Seen(Icon()) < 0.02, "its own alpha, set while faded, doesn't bring it up")
	Cine(r, false)
	r:Sleep(3)
	Say(r, "CineMode off")
	local seen = Seen(Icon())
	r:Verdict(math.abs(seen - 0.6) < 0.05, ("out of CineMode it's at its own 60%% (%.2f)"):format(seen))
	settings.widgetTransparency = 0
	Icon():GetScript("OnLeave")(Icon())
	r:Sleep(0.5)
	r:Verdict(Seen(Icon()) > 0.95, "its transparency back at 0: full")
end

local function Map(r)
	if not ns.AddonUp(ADDON) then return r:Skip("Whisper Messenger isn't loaded") end
	local button = rawget(_G, MAP)
	if type(button) ~= "table" or not ns.Flag(button:IsShown()) then return r:Skip("its minimap icon isn't up") end
	ns.BuildManagedList()
	local entry = Entry(button)
	r:Verdict(entry ~= nil and entry.group == "minimapaddons",
		("its minimap icon goes with the Addon buttons row (%s)"):format(tostring(entry and entry.group)))
end

ns.TestKit.Define({
	name = "wmsupport",
	key = "wmSupportTest",
	title = "Whisper Messenger support",
	about = "its icon fades by its row, comes up with chat, and stays up while a whisper is unread or its window is open",
	needs = "out of a fight, anywhere",
	gamepad = false,
	settings = { "chatUntilWhisperRead" },
	files = { "Support/WhisperMessenger.lua", "Dev/WhisperMessengerSupportTest.lua" },
	context = function() return ("Whisper Messenger loaded %s"):format(tostring(ns.AddonUp(ADDON))) end,
	putBack = function(extra)
		local said = {}
		local row = extra.wmRow
		if type(row) == "table" then
			for list, value in pairs(row.lists) do
				if value == "unset" then value = nil end
				if ns.db[list] then ns.db[list][ROW] = value end
			end
			if row.rule ~= "unset" and ns.db.frameRules then ns.db.frameRules[ROW] = row.rule end
			if row.on == "unset" then ns.db.addonFrames[KEY] = nil else ns.db.addonFrames[KEY] = row.on end
			ns.BumpSettings()
			ns.BuildManagedList()
			said[#said + 1] = "its row as it was"
		end
		local settings = Settings()
		if extra.wmClear ~= nil and settings then
			settings.widgetTransparency = extra.wmClear
			said[#said + 1] = "its transparency"
		end
		if CinematicDB.wmSupportModeWas and settings then
			settings.iconMode = CinematicDB.wmSupportModeWas
			said[#said + 1] = "its icon mode"
		end
		CinematicDB.wmSupportBoth, CinematicDB.wmSupportModeWas = nil, nil
		if extra.wmCine ~= nil and ns.IsCineModeOn and (ns.IsCineModeOn() and true or false) ~= (extra.wmCine == true) then
			pcall(Cinematic_ToggleCineMode)
			said[#said + 1] = "CineMode"
		end
		return table.concat(said, ", ")
	end,
	steps = {
		{ key = "solo", title = "Whisper Messenger alone", run = function(r)
			if not ns.SoloAddons then return r:Abort("no solo here") end
			if type(CinematicDB.soloAddons) == "table" then
				r:Log("solo already on for " .. table.concat(CinematicDB.soloAddons.keep or {}, ", ") .. ": put back first")
				ns.SoloAddons("off", true)
			end
			ns.SoloAddons(ADDON, true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Abort("Whisper Messenger isn't installed on this client") end
			CinematicDB.wmSupportSolo, CinematicDB.wmSupportBoth = true, true
			r:WaitFor("Reload, for Whisper Messenger alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "found", title = "its icon, badge and hover group", handsOff = true, run = Found },
		{ key = "hide", title = "gone in CineMode, and stays gone", handsOff = true, seconds = 20, run = Hide },
		{ key = "hover", title = "comes up with chat, and chat with it", run = Hover },
		{ key = "unread", title = "up while a whisper is unread", run = Unread },
		{ key = "window", title = "up while its window is open", handsOff = true, seconds = 25, run = Window },
		{ key = "clear", title = "its own transparency still counts", handsOff = true, seconds = 20, run = Clear },
		{ key = "minimap", title = "its minimap icon", handsOff = true, run = Map },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.wmSupportSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.wmSupportSolo = nil
			local settings = Settings()
			if CinematicDB.wmSupportModeWas and settings then settings.iconMode = CinematicDB.wmSupportModeWas end
			CinematicDB.wmSupportBoth, CinematicDB.wmSupportModeWas = nil, nil
			ns.SoloAddons("off", true)
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})
