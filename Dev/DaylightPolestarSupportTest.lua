-- Daylight Polestar's ready recipe (Tools/addon-kit/addons/DaylightPolestar.md) and its support test
-- (/cine debug daylightpolestar), for Support/DaylightPolestar.lua. Dev copy only, Forever only.
--
--   hide    the box, Polestar's guide in it and the flyout's tab hide and come back as one, twice, and stay
--           hidden against DaylightUI's own fade of the box
--   mouse   in CineMode, the mouse on the hidden flyout tab brings the box back (your one action)
--   undock  the guide back in Polestar's own window: still on its row, and again once docked
local _, ns = ...
local Steps = ns.TestSteps

local KEY, ROW, NIL = "plsGuide", "addon:plsGuide", "<nil>"
local PLUGIN = "DaylightPolestar"
local TICKS = { "cineShow", "combatShow", "calmShow", "quietShow", "camShow", "worldShow", "cityShow",
	"groupShow", "instanceShow", "frameRules", "rowFollow" }

local function Box() return rawget(_G, "DaylightPolestarGuide") end
local function Guide() return rawget(_G, "PolestarGuideFrame") end
local function DUI() return rawget(_G, "DaylightUI") end
-- The plugin's settings table, written straight: DaylightUI:Set on a character its setup guide hasn't done marks it
-- set up, and its next login changes the Edit Mode layout. The plugin reads the table again every 0.2 s.
local function Settings()
	local dui = DUI()
	if not (dui and dui.GetModule) then return nil end
	local ok, mod = pcall(dui.GetModule, dui, "DaylightPolestar")
	return ok and type(mod) == "table" and mod.enabled and type(mod.db) == "table" and mod.db or nil
end
local function P() return rawget(_G, "Polestar") end
-- Guide tabs open in Polestar's window (its Engine, as Dev/PolestarSupportTest.lua reads it).
local function Tabs()
	local p = P()
	local ids, n = p and p.Engine and p.Engine.TabIds and p.Engine.TabIds(), 0
	for _ in pairs(type(ids) == "table" and ids or {}) do n = n + 1 end
	return n
end
local function Installer()
	local frame = rawget(_G, "DaylightUIInstaller")
	return frame and ns.Flag(frame:IsShown()) or false
end
local function Was(value) if value == NIL then return nil end return value end
local function InBox()
	local frame, depth = Guide(), 0
	while frame and depth < 12 do
		if frame == Box() then return true end
		frame, depth = frame:GetParent(), depth + 1
	end
	return false
end
-- The flyout's tab, as our support found it.
local function Tab()
	for frame, owner in pairs(ns.hoverStandIn) do
		if owner == Box() then return frame end
	end
end
local function Entry(frame)
	for _, entry in ipairs(ns.managed) do if entry.frame == frame then return entry end end
end
-- What it draws at: 0 when not visible, nil when it can't be read.
local function Seen(frame)
	if not frame then return nil end
	if not ns.Flag(frame:IsVisible()) then return 0 end
	return Steps.Num(frame:GetEffectiveAlpha())
end
local function Force(r, state)
	ns.db.frameForce = ns.db.frameForce or {}
	r:Keep("force", ns.db.frameForce[ROW] == nil and NIL or ns.db.frameForce[ROW])
	ns.db.frameForce[ROW] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[ROW] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end
-- Every one of the frames gone (up = false) or back within 5 s.
local function Settled(r, frames, up)
	for _ = 1, 50 do
		local good = true
		for _, frame in ipairs(frames) do
			local seen = Seen(frame)
			if not seen or (up and seen < 0.9) or (not up and seen > 0.02) then good = false end
		end
		if good then return true end
		r:Sleep(0.1)
	end
	return false
end
local function Say(frames)
	local said = {}
	for _, item in ipairs(frames) do said[#said + 1] = Steps.Show(Seen(item)) end
	return table.concat(said, ", ")
end
local function Ready(r)
	if InCombatLockdown() and not Steps.Need(r, "outOfFight") then return false end
	if not r:AddonReady(PLUGIN) then return false end
	if ns.db.addonFrames[KEY] ~= true then
		r:Keep("on", ns.db.addonFrames[KEY] == nil and NIL or ns.db.addonFrames[KEY])
		ns.SetAddonFramesOn(KEY, true)
	end
	ns.BuildManagedList()
	return true
end

ns.TestKit.DefineAddonReady(PLUGIN, {
	about = "Polestar's guide docked in its box on DaylightUI's quest tracker, its flyout tab beside it",
	ready = function()
		if Installer() then return false, "DaylightUI's setup guide is open" end
		if not Settings() then return false, "the plugin's part of DaylightUI isn't on" end
		if Tabs() == 0 then return false, "no guide open in Polestar" end
		local p = P()
		if not (p and p.Get and p.Get("qol.buttonDock") == true) then
			return false, "Polestar's buttons aren't docked to its guide, so there's no flyout"
		end
		if not Box() then return false, "its box isn't made yet" end
		if not ns.Flag(Box():IsVisible()) then return false, "its box is hidden (DaylightUI's quest tracker off?)" end
		if not InBox() then return false, "Polestar's guide isn't in its box yet (it docks out of combat)" end
		return true
	end,
	make = function(r)
		local db, p, char = Settings(), P(), rawget(_G, "DaylightPolestarCharDB")
		if db and db.show == false then
			r:Keep("dpShow", false)
			db.show = true
			r:Log("turned its guide on (show)")
		end
		if type(char) == "table" and char.folded == true then
			r:Keep("dpFolded", true)
			char.folded = false
			r:Log("unfolded its box")
		end
		if not (p and p.Get and p.Set) then return end
		-- (The flyout is there only while Polestar's buttons are docked to its guide.)
		for key, path in pairs({ dpShown = "ui.shown", dpButtonDock = "qol.buttonDock" }) do
			if p.Get(path) ~= true then
				local stored = p.GetStored and p.GetStored(path)
				r:Keep(key, stored == nil and NIL or stored)
				p.Set(path, true)
				r:Log("Polestar " .. path .. " on")
			end
		end
		-- (Its guides come in a little after login: asked again for up to 10 s.)
		for _ = 1, 10 do
			if Tabs() > 0 or not (p.Engine and p.Engine.StartGuide) then break end
			local ok, index = pcall(p.Engine.StartGuide)
			local live = ok and index and p.Engine.TabLiveSteps()[index]
			if live and live.guide then
				r:Keep("dpTab", { index, live.guide.id })
				r:Log("opened its starting guide: tab " .. tostring(index))
				break
			end
			r:Sleep(1)
		end
		r:Sleep(3)
	end,
	putBack = function(extra)
		local db, p, char = Settings(), P(), rawget(_G, "DaylightPolestarCharDB")
		if extra.dpShow ~= nil and db then db.show = extra.dpShow end
		if extra.dpFolded and type(char) == "table" then char.folded = true end
		if not (p and p.Set) then return nil end
		if extra.dpTab and p.Engine and p.Engine.TabLiveSteps and p.Engine.CloseTab then
			local live = p.Engine.TabLiveSteps()[extra.dpTab[1]]
			if live and live.guide and live.guide.id == extra.dpTab[2] then p.Engine.CloseTab(extra.dpTab[1], true) end
		end
		if extra.dpShown ~= nil then p.Set("ui.shown", Was(extra.dpShown)) end
		if extra.dpButtonDock ~= nil then p.Set("qol.buttonDock", Was(extra.dpButtonDock)) end
		return "its guide, and Polestar's guide tab and button dock, as they were"
	end,
	guide = {
		"DaylightUI's setup guide is open: close it with its X, top right (not Play now).",
		"In the Polestar guide window, click Start guide (or Choose guide and pick any).",
		"Type /dui, click Daylight Polestar, and turn on Show the guide on the quest tracker.",
	},
})

-- DaylightUI's own fade of its tracker, made to move (its Quests part's settings table, which it reads again by
-- itself): "always" at 0.3, then "never", turn by turn. Without it nothing of its writes the box's alpha while ours
-- holds it hidden, and "stays hidden" says nothing (qfad2: 0 and 1 writes in 4 s).
local function OwnFade(r, away)
	local dui = DUI()
	local ok, mod = pcall(function() return dui:GetModule("Quests") end)
	local fade = ok and type(mod) == "table" and type(mod.db) == "table" and mod.db.fade
	if type(fade) ~= "table" then return false end
	for _, key in ipairs({ "mode", "alpha" }) do r:Keep("fade_" .. key, fade[key] == nil and NIL or fade[key]) end
	fade.mode, fade.alpha = away and "always" or "never", 0.3
	return true
end
local function OwnFadeBack(extra)
	if extra.fade_mode == nil then return end
	local ok, mod = pcall(function() return DUI():GetModule("Quests") end)
	local fade = ok and type(mod) == "table" and type(mod.db) == "table" and mod.db.fade
	if type(fade) == "table" then fade.mode, fade.alpha = Was(extra.fade_mode), Was(extra.fade_alpha) end
end
local function OwnState()
	local dui = DUI()
	local ok, now, goal = pcall(function() return dui.Fade.State("Quests.tracker.polestar") end)
	return ok and (Steps.Show(now) .. " going to " .. Steps.Show(goal)) or "unreadable"
end

local function HideStep(r)
	if not Ready(r) then return end
	local box, guide, tab = Box(), Guide(), Tab()
	local held = Entry(box)
	r:Verdict(held and held.group == ROW, "the box is on the Polestar guide row (" .. tostring(held and held.group) .. ")")
	r:Verdict(tab ~= nil, "the flyout's tab found, standing in for the box")
	local frames = { box, guide }
	if tab and ns.Flag(tab:IsVisible()) then
		frames[3] = tab
	else
		r:Log("the flyout isn't up (Polestar has no button to put in it here): its tab isn't judged")
	end
	-- (Everything that writes the box's alpha while it's hidden: DaylightUI's fade among them.)
	local writes, counting = 0, false
	hooksecurefunc(box, "SetAlpha", function() if counting then writes = writes + 1 end end)
	for round = 1, 2 do
		Force(r, "show")
		r:Verdict(Settled(r, frames, true), ("round %d: up (box, guide, tab: %s)"):format(round, Say(frames)))
		if round == 1 then r:Shot("up", { behind = box }) end
		Force(r, "hide")
		r:Verdict(Settled(r, frames, false), ("round %d: hidden (%s)"):format(round, Say(frames)))
		local most, unread, who = 0, 0, "none"
		writes, counting = 0, true
		local moved = false
		for look = 0, 89 do
			if look % 30 == 0 then
				moved = OwnFade(r, look % 60 == 0)
				r:Log("DaylightUI's own fade: " .. OwnState())
			end
			for i, frame in ipairs(frames) do
				local seen = Seen(frame)
				if not seen then
					unread = unread + 1
				elseif seen > most then
					most, who = seen, ({ "box", "guide", "tab" })[i]
				end
			end
			r:Sleep(0.1)
		end
		counting = false
		r:Log(("let be %s times by the fight meter (0 wanted)"):format(tostring(Entry(box) and Entry(box).backoffs or 0)))
		OwnFade(r, false)
		r:Log("DaylightUI's own fade: " .. OwnState())
		r:Verdict(moved and writes >= 3, ("round %d: DaylightUI's fade did write the box meanwhile (%d times)"):format(round, writes))
		r:Verdict(most < 0.02 and unread == 0, ("round %d: stays hidden 9 s (most %.2f, the %s; unread %d, alpha written %d times)"):format(
			round, most, who, unread, writes))
		if round == 1 then r:Shot("hidden", { behind = box }) end
	end
	Force(r, "show")
	r:Verdict(Settled(r, frames, true), "back up (" .. Say(frames) .. ")")
	Force(r, nil)
end

-- A mark on a hidden frame, so you can find it. It takes no mouse.
local mark
local function MarkSpot(frame)
	if not mark then
		mark = CreateFrame("Frame", nil, UIParent)
		mark:SetFrameStrata("TOOLTIP")
		mark:EnableMouse(false)
		local fill = mark:CreateTexture(nil, "OVERLAY")
		fill:SetAllPoints()
		fill:SetColorTexture(1, 0.6, 0.1, 0.5)
	end
	mark:ClearAllPoints()
	mark:SetPoint("TOPLEFT", frame, "TOPLEFT")
	mark:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT")
	mark:Show()
end

local function MouseStep(r)
	if not Ready(r) then return end
	local box, guide, tab = Box(), Guide(), Tab()
	Force(r, nil)
	for _, list in ipairs(TICKS) do -- (nothing of yours holds the row up: only the mouse can)
		local copy = {}
		for key, value in pairs(ns.db[list] or {}) do copy[key] = value end
		copy[ROW] = nil
		if list ~= "frameRules" and list ~= "rowFollow" then copy[ROW] = false end
		r:Set(list, copy)
	end
	r:Set("mouseover", true)
	ns.BumpSettings()
	if not Steps.Cine(r, true) then return end
	if not Settled(r, { box, guide }, false) then
		r:Fail("CineMode didn't fade the box (" .. Say({ box, guide }) .. "): the mouse can't be judged")
		Steps.Cine(r, false)
		return
	end
	r:Pass("CineMode fades the box and the guide")
	-- (The guide's frames take the mouse themselves: no need for you to point at them.)
	r:Verdict(ns.FrameEntryHovered(Entry(box), guide), "the mouse on the guide counts as on the box")
	local onTab = tab and ns.Flag(tab:IsVisible())
	local spot = onTab and tab or guide
	if not onTab then r:Skip("the flyout isn't up here, so the mouse goes on the guide, not on the tab") end
	MarkSpot(spot)
	r:WaitFor("Put the mouse on the orange mark and leave it there", { check = function()
		return ns.Flag(spot:IsMouseOver())
	end })
	mark:Hide()
	local up = Settled(r, { box, guide }, true)
	r:Verdict(up and ns.Flag(spot:IsMouseOver()), ("the mouse on the hidden %s brings the box and guide up (%s; still on it: %s)"):format(
		onTab and "flyout tab" or "guide", Say({ box, guide }), tostring(ns.Flag(spot:IsMouseOver()))))
	if onTab then r:Verdict((Seen(tab) or 0) > 0.05, "and the tab itself (" .. Steps.Show(Seen(tab)) .. ")") end
	r:Shot("up by the mouse", { behind = box })
	Steps.Cine(r, false)
end

local function UndockStep(r)
	if not Ready(r) then return end
	local db, guide = Settings(), Guide()
	r:Keep("undockShow", db.show == nil and NIL or db.show)
	db.show = false
	if not r:WaitStable(function() return not InBox() and ns.Flag(guide:IsVisible()) end, 0.5, 6) then
		r:Fail(("the guide didn't go back to its own window (in the box %s, visible %s)"):format(
			tostring(InBox()), tostring(ns.Flag(guide:IsVisible()))))
	else
		ns.BuildManagedList()
		local entry = Entry(guide)
		r:Verdict(entry and entry.group == ROW, "in its own window: still on the Polestar guide row")
		Force(r, "hide")
		r:Verdict(Settled(r, { guide }, false), "its own window hides (" .. Say({ guide }) .. ")")
		Force(r, "show")
		r:Verdict(Settled(r, { guide }, true), "and comes back (" .. Say({ guide }) .. ")")
		r:Shot("the guide in its own window", { behind = guide })
	end
	db.show = true
	r:Verdict(r:WaitStable(function() return InBox() and ns.Flag(Box():IsVisible()) end, 0.5, 6), "docked in the box again")
	ns.BuildManagedList()
	Force(r, "hide")
	r:Verdict(Settled(r, { Box(), guide }, false), "docked again: both hide (" .. Say({ Box(), guide }) .. ")")
	Force(r, "show")
	r:Verdict(Settled(r, { Box(), guide }, true), "and both come back (" .. Say({ Box(), guide }) .. ")")
	Force(r, nil)
end

ns.TestKit.Define({
	name = "daylightpolestar",
	key = "daylightPolestarSupportTest",
	title = "Daylight Polestar's box",
	about = "its box on DaylightUI's tracker, Polestar's guide in it and the flyout tab fade as one, by the Polestar guide row",
	needs = "WoW Forever, outside an instance and out of a fight",
	-- (The tracker and the guides are folders of their own: q3b12 ran without them, no guide and no place for the box.)
	addons = { "DaylightPolestar", "DaylightUI", "DaylightUI_Quests", "Polestar", "Polestar_Guides" },
	addonsLater = { "Polestar_Guides_Alliance", "Polestar_Guides_Horde" },
	gamepad = false,
	settings = { "mouseover" },
	files = { "Support/DaylightPolestar.lua", "Support/Polestar.lua", "Dev/DaylightPolestarSupportTest.lua" },
	context = function()
		local db, p = Settings(), P()
		return ("box: %s, guide in it: %s, tab: %s, guide tabs %d, setup guide open %s, flyout setting %s, buttons docked %s"):format(
			tostring(Box() ~= nil), tostring(InBox()), tostring(Tab() ~= nil), Tabs(), tostring(Installer()),
			tostring(db and db.flyout), tostring(p and p.Get and p.Get("qol.buttonDock")))
	end,
	putBack = function(extra)
		if mark then mark:Hide() end
		OwnFadeBack(extra)
		local db = Settings()
		if extra.undockShow ~= nil and db then db.show = Was(extra.undockShow) end
		if extra.force ~= nil and ns.db.frameForce then
			ns.db.frameForce[ROW] = Was(extra.force)
			if ns.db.frameForceAt then ns.db.frameForceAt[ROW] = nil end
		end
		if extra.on ~= nil then ns.SetAddonFramesOn(KEY, Was(extra.on)) end
		ns.BumpSettings()
		ns.BuildManagedList()
		ns.RefreshFrameForce()
		return "the Polestar guide row and the plugin's guide setting"
	end,
	steps = {
		{ key = "hide", title = "hidden and back, twice", handsOff = true, seconds = 45, run = HideStep,
			proven = "q0d85: all three hide and come back, and stay hidden while DaylightUI's fade moves" },
		{ key = "undock", title = "the guide in its own window, then docked again", handsOff = true, seconds = 30, run = UndockStep,
			proven = "qfad2: its own window hides and comes back by the row, docked again too" },
		{ key = "mouse", title = "the mouse on the hidden flyout tab", run = MouseStep,
			proven = "q8a5c: the mouse on the hidden tab brings the box, the guide and the tab up" },
	},
})
