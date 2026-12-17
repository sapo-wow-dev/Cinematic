-- Polestar Tracker Dock's ready recipe (Tools/addon-kit/addons/Polestartrackerdock.md)
-- and its support test (/cine debug polestartrackerdock), for the dock that
-- adds a "Quests | Polestar" tab strip to EllesmereUI's custom quest tracker.
-- Dev copy only, Forever only. Folder: Polestartrackerdock (the name the addon
-- kit passes).
--
-- Reported by a player (2026-12-17): with EllesmereUI's Quest Tracker
-- visibility "Always" and the Polestar tab selected, the dock content shows
-- while the tracker is moused over, but once it hides it stays hidden (only an
-- objective's tooltip shows), while /cine why says the guide and the dock
-- should be shown. "Never" works.
--
-- What the dock does (read in its Integration.lua, not yet proven by a run):
-- with the Polestar tab picked it writes 0 to the tracker's alpha and shows
-- its own frame (PolestartrackerdockContent) in its place; a hook on the
-- tracker's SetAlpha keeps the alpha asked for (desiredAlpha), writes 0 back,
-- and every 0.2 s it paints its tab strip and content with desiredAlpha. So
-- its content is as visible as the last alpha anything asked of the tracker,
-- ours included.
--
-- What the test does: set the tracker up (visibility Always, the Polestar tab
-- selected), then hide and show the Quest tracker row three times and read, at
-- each point, the tracker, the dock's content and tab strip (alpha, effective
-- alpha, shown, whether we fade it). Not known before the run: which of our
-- writes the dock keeps as desiredAlpha, and whether it ends up at 0.
local _, ns = ...

local ADDON = "Polestartrackerdock"
local function EQT() return _G.EllesmereUIQuestTracker end
local function Tracker() return _G.EUI_CustomQuestTracker end
local function Content() return _G.PolestartrackerdockContent end
local function Tabs() return _G.PolestartrackerdockTabs end

local function Db()
	local eqt = EQT()
	return eqt and eqt.DB and eqt.DB() or nil
end

local function Effective(frame)
	if not frame then return nil end
	local alpha = frame:GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return ns.Flag(frame:IsVisible()) and alpha or 0
end

local function ForceRow(key, state)
	ns.db.frameForce[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end

local function Select(mode)
	if SlashCmdList and SlashCmdList.POLESTARDOCK then SlashCmdList.POLESTARDOCK(mode) end
end

local function Fields(r, label)
	r:Fields(label, {
		trackerAlpha = function() return Tracker() and Tracker():GetAlpha() end,
		trackerShown = function() return Tracker() and Tracker():IsShown() end,
		trackerFaded = function() return Tracker() and ns.IsFaded(Tracker()) end,
		contentAlpha = function() return Content() and Content():GetAlpha() end,
		contentEffective = function() return Effective(Content()) end,
		contentShown = function() return Content() and Content():IsShown() end,
		contentFaded = function() return Content() and ns.IsFaded(Content()) end,
		tabsAlpha = function() return Tabs() and Tabs():GetAlpha() end,
		tabsShown = function() return Tabs() and Tabs():IsShown() end,
		tabsFaded = function() return Tabs() and ns.IsFaded(Tabs()) end,
		visibility = function() local db = Db() return db and db.visibility end,
	})
end

-- Ready: EllesmereUI's custom tracker up with visibility Always, the dock's
-- frames made, the Polestar tab picked (its content shown).
ns.TestKit.DefineAddonReady(ADDON, {
	about = "EllesmereUI's custom quest tracker shown (visibility Always) with the dock's Polestar tab selected",
	ready = function()
		if not _G.Polestar then return false, "Polestar isn't loaded (the dock needs it)" end
		if not (EQT() and Tracker()) then return false, "EllesmereUI's custom quest tracker (EUI_CustomQuestTracker) isn't made" end
		if not ns.Flag(Tracker():IsShown()) then return false, "its quest tracker is hidden" end
		local db = Db()
		if not (db and db.visibility == "always") then return false, "its Quest Tracker visibility isn't Always" end
		if not (Content() and Tabs()) then
			return false, "the dock made no frames (it waits for the tracker, or is off: /psdock)"
		end
		if not ns.Flag(Content():IsShown()) then return false, "the Polestar tab isn't selected (content hidden)" end
		return true
	end,
	make = function(r)
		local db = Db()
		if db and db.visibility ~= "always" then
			r:Keep("dockVisibility", db.visibility or "<nil>")
			db.visibility = "always"
			if EQT().UpdateVisibility then EQT().UpdateVisibility() end
			r:Log("set EllesmereUI's Quest Tracker visibility to Always for the run")
		end
		if not Content() then
			r:Log("the dock's frames aren't made yet: waiting a moment for it")
			r:Sleep(3)
		end
		if Content() and not ns.Flag(Content():IsShown()) then
			r:Keep("dockTab", "quests")
			Select("polestar")
			r:Log("selected the dock's Polestar tab (/psdock)")
			r:Sleep(1)
		end
		if ns.BuildManagedList then ns.BuildManagedList() end
	end,
	putBack = function(extra)
		local said = {}
		if extra.dockTab == "quests" then
			Select("quests")
			said[#said + 1] = "the dock's Quests tab selected again"
		end
		if extra.dockVisibility ~= nil then
			local db = Db()
			if db then
				db.visibility = extra.dockVisibility ~= "<nil>" and extra.dockVisibility or nil
				if EQT() and EQT().UpdateVisibility then EQT().UpdateVisibility() end
				said[#said + 1] = "EllesmereUI's tracker visibility put back"
			end
		end
		return #said > 0 and table.concat(said, "; ") or nil
	end,
	guide = {
		"Open EllesmereUI's settings > Quest Tracker, and set Visibility to Always.",
		"In the quest tracker, click the Polestar tab (or type /psdock).",
	},
})

local function Cycle(r, n)
	local tracker, content = Tracker(), Content()
	ForceRow("quests", "hide")
	r:Sleep(3)
	Fields(r, ("cycle %d: row hiding"):format(n))
	local hidden = Effective(content)
	r:Verdict(hidden ~= nil and hidden < 0.05, ("cycle %d: the dock's content is hidden with the row (%s)"):format(n, tostring(hidden)))
	ForceRow("quests", "show")
	r:Sleep(3)
	Fields(r, ("cycle %d: row shown again"):format(n))
	local back = Effective(content)
	-- (The player's report: it stays hidden here. What we expect: the content
	-- is back, the tracker underneath stays at 0 for the dock.)
	r:Verdict(back ~= nil and back > 0.9, ("cycle %d: the dock's content comes back with the row (%s)"):format(n, tostring(back)))
	local strip = Effective(Tabs())
	r:Verdict(strip ~= nil and strip > 0.9, ("cycle %d: its tab strip comes back too (%s)"):format(n, tostring(strip)))
	if tracker then
		local under = tracker:GetAlpha()
		r:Log(("cycle %d: the tracker's own alpha is %s (the dock keeps it at 0 under its content)"):format(
			n, (issecretvalue and issecretvalue(under)) and "secret" or tostring(under)))
	end
end

ns.TestKit.Define({
	name = "polestartrackerdock",
	key = "polestartrackerdockSupportTest",
	title = "Polestar Tracker Dock with EllesmereUI's quest tracker",
	about = "the dock's content and tab strip fade and come back with the Quest tracker row while the Polestar tab is selected",
	needs = "Polestar, Polestar Tracker Dock and EllesmereUI's quest tracker on (Forever), outside an instance, no fight",
	gamepad = false,
	context = function()
		return ("dock up: %s, tracker: %s, content: %s, tabs: %s"):format(tostring(ns.AddonUp(ADDON)),
			tostring(Tracker() ~= nil), tostring(Content() ~= nil), tostring(Tabs() ~= nil))
	end,
	putBack = function(extra)
		ForceRow("quests", extra["force:quests"] ~= nil and extra["force:quests"] ~= "<nil>" and extra["force:quests"] or nil)
		return "the Quest tracker row as it was"
	end,
	steps = {
		{ key = "solo", title = "Polestar, its dock and EllesmereUI's tracker alone with Cinematic", run = function(r)
			if ns.AddonUp(ADDON) and ns.AddonUp("EllesmereUIQuestTracker") then r:Log("the dock and the tracker are loaded already") return end
			if not ns.SoloAddons then r:Fail("no /cine debug solo here (dev copy only)") return end
			if type(CinematicDB.soloAddons) == "table" then ns.SoloAddons("off", true) end
			ns.SoloAddons("Polestar " .. ADDON .. " EllesmereUIQuestTracker", true)
			CinematicDB.dockTestSolo = true
			r:Log("solo: " .. table.concat(CinematicDB.soloAddons and CinematicDB.soloAddons.keep or {}, ", "))
			r:WaitFor("Reload, for the dock alone with Cinematic",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "setup", title = "the tracker with the Polestar tab selected", run = function(r)
			if not ns.AddonUp(ADDON) then r:Fail("Polestar Tracker Dock isn't loaded") return end
			r:Keep("force:quests", ns.db.frameForce.quests or "<nil>")
			r:AddonReady(ADDON)
			Fields(r, "at start")
			r:Verdict(Tracker() ~= nil, "EllesmereUI's custom tracker found (EUI_CustomQuestTracker)")
			r:Verdict(Content() ~= nil and Tabs() ~= nil, "the dock's content and tab strip found")
			local content = Effective(Content())
			r:Verdict(content ~= nil and content > 0.9, ("the dock's content is up before any fade (%s)"):format(tostring(content)))
			r:Shot("the dock with the Polestar tab", { behind = Content() })
		end },
		{ key = "fade", title = "the Quest tracker row hides and shows, three times (hands off)", seconds = 40, run = function(r)
			if not (Tracker() and Content()) then r:Skip("no tracker or dock content") return end
			for n = 1, 3 do Cycle(r, n) end
			ForceRow("quests", nil)
			r:Sleep(2)
			Fields(r, "the row released")
			local content = Effective(Content())
			r:Verdict(content ~= nil and content > 0.9, ("the row released: the content is up (%s)"):format(tostring(content)))
			r:Shot("the dock after three fades", { behind = Content() })
		end },
		{ key = "quests", title = "the Quests tab: the tracker itself fades and comes back (hands off)", seconds = 16, run = function(r)
			if not Tracker() then r:Skip("no tracker") return end
			Select("quests")
			r:Sleep(1.5)
			Fields(r, "Quests tab selected")
			ForceRow("quests", "hide")
			r:Sleep(3)
			local hidden = Effective(Tracker())
			r:Verdict(hidden ~= nil and hidden < 0.05, ("the Quests tab: the tracker hides with the row (%s)"):format(tostring(hidden)))
			ForceRow("quests", "show")
			r:Sleep(3)
			Fields(r, "Quests tab, row shown")
			local back = Effective(Tracker())
			r:Verdict(back ~= nil and back > 0.9, ("the Quests tab: the tracker comes back (%s)"):format(tostring(back)))
			ForceRow("quests", nil)
			Select("polestar")
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.dockTestSolo then r:Log("the addons were loaded already: list left as it was") return end
			CinematicDB.dockTestSolo = nil
			ns.SoloAddons("off", true)
			r:Log("addon list put back")
			r:WaitFor("Reload, to get your addons back",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "done", title = "done", run = function(r)
			r:Log("addons now: " .. (ns.AddonUp(ADDON) and "the dock still loaded" or "your list"))
		end },
	},
})
