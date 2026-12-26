-- The tab last open under each settings icon (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/hublasttab.lua <forever|retail>
-- db.hubLastTab (Options.lua's Select) is kept through a /reload and
-- forgotten by a real login (Core.lua's PLAYER_ENTERING_WORLD), so Card
-- Vision and the rest open on their own page after a logout. Says PASS or
-- FAIL per check.
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client)
-- (A clock: the stub's GetTime is always 0. A left list click comes a moment after a page
-- was opened (Later); the window opening to a page asked for by name is the same moment
-- (menu.askedTile, Options.lua's HubTab: run qd36d, Nameplate Style opened on Show).)
local clock = 0
GetTime = function() return clock end -- luacheck: ignore 121
local function Later() clock = clock + 1 end
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

local function Saved() return ns.db.hubLastTab and ns.db.hubLastTab["Card Vision"] end

-- (Before any page is made (made when first needed since 2026-12-03): the Nameplates icon's
-- tabs are known already. Its looks its tabs since 2026-12-11: it opens Show, its own page.)
local function PlateIcon()
	for _, each in ipairs(ns.HubIcons and ns.HubIcons("UI Manager") or {}) do
		if each.name == "Nameplates" then return each.frame end
	end
end
do
	local icon = PlateIcon()
	local tab = icon and ns.LastHubTab(icon)
	Check(tab and tab.english == "Nameplates", "no page made yet: the Nameplates line opens Show ("
		.. tostring(tab and tab.english) .. ")")
end

ns.db.hubLastTab = { ["Card Vision"] = "Card Settings" }
wow.Fire("PLAYER_ENTERING_WORLD", false, true) -- (a /reload)
Check(Saved() == "Card Settings", "a /reload keeps the tab last open (" .. tostring(Saved()) .. ")")

wow.Fire("PLAYER_ENTERING_WORLD", false, false) -- (a loading screen)
Check(Saved() == "Card Settings", "a loading screen keeps it (" .. tostring(Saved()) .. ")")

local warned = #wow.warnings
wow.Fire("PLAYER_ENTERING_WORLD", true, false) -- (a real login)
for i = warned + 1, #wow.warnings do print("WARN " .. wow.warnings[i]) end
Check(Saved() == nil, "a real login forgets it (" .. tostring(Saved()) .. ")")
-- (The look last open under each icon (db.hubLastLook, a row's Style tab, 2026-12-11): the same.)
ns.db.hubLastLook = { Nameplates = "Nameplate Auras" }
wow.Fire("PLAYER_ENTERING_WORLD", false, true)
Check(ns.db.hubLastLook and ns.db.hubLastLook.Nameplates == "Nameplate Auras", "a /reload keeps the look last open")
wow.Fire("PLAYER_ENTERING_WORLD", true, false)
Check(ns.db.hubLastLook == nil, "a real login forgets the look last open too")

-- One item's page (forget in HUBS: Card Settings, Card Style, Card Sounds,
-- Trigger Settings) isn't saved: its icon opens its list page next time.
-- A plain tab still is.
local function Open(name)
	if ns.MakeLazyPages then ns.MakeLazyPages("hublasttab test") end
	ns.OpenOptions(name)
	if ns.ShowHubPage then ns.ShowHubPage(name) end
end
local function Last(icon) return ns.db.hubLastTab and ns.db.hubLastTab[icon] end
Check(ns.ShowHubPage ~= nil, "ns.ShowHubPage is there to open pages with")
Open("Trigger Priority")
Check(Last("Triggers") == "Trigger Priority", "Triggers' Priority tab is saved (" .. tostring(Last("Triggers")) .. ")")
Open("Trigger Settings")
Check(Last("Triggers") == nil, "Trigger Settings isn't saved: the list next time (" .. tostring(Last("Triggers")) .. ")")

-- Interface > Nameplates (its icon, its left list line: ns.LastHubTab) opens Show, its first tab,
-- with nothing saved; a look picked under its Style tab is kept: opens that look next time
-- (Default, not Quick again: the user 2026-12-03, "when i open it from the nav panel it takes
-- me to default"). The looks the Nameplates icon's tabs since 2026-12-11, the Style hub's before.
local plateIcon = PlateIcon()
Check(plateIcon ~= nil, "the Interface hub has the Nameplates icon")
if plateIcon then
	local function Opens() local tab = ns.LastHubTab(plateIcon) return tab and tab.english end
	ns.db.hubLastTab = {}
	Check(Opens() == "Nameplates", "nothing saved: the Nameplates line opens Show (" .. tostring(Opens()) .. ")")
	Open("Nameplate Style")
	Check(Opens() == "Nameplate Style", "Default picked: it opens Default next time (" .. tostring(Opens()) .. ")")
	-- (The old tabs' names, one page since 2026-12: links and favorites with them open it.)
	for _, old in ipairs({ "Nameplate Layout", "Nameplate Quick", "Nameplate Auras", "Cast Bar Style" }) do
		Open(old)
		Check(Opens() == "Nameplate Style", old .. " opens the one Style page (" .. tostring(Opens()) .. ")")
	end
	-- Its left list line opens its first tab, Show, whatever was open last (the user
	-- 2026-12-11: Action Bars' line opened on Style, the tab last open there). The
	-- line's own OnShow, as the game shows it; Select saves the tab it opened.
	local first = ns.FirstHubTab and ns.FirstHubTab(plateIcon)
	Check(first and first.english == "Nameplates", "its first tab is Show (" .. tostring(first and first.english) .. ")")
	-- (Since 2026-12-26 no line of its own: picked from the path's list, as the line did.)
	local pick
	for _, item in ipairs(ns.TestHubMenuItems("UI Manager")) do if item.page == "Nameplates" then pick = item[2] end end
	Check(pick ~= nil, "Nameplates is in the path's list")
	if pick then
		Open("Nameplate Style")
		Later()
		pick()
		Check(Last("Nameplates") == "Nameplates", "Style open last: picked from the list it opens Show ("
			.. tostring(Last("Nameplates")) .. ")")
		for _, page in ipairs({ "Nameplate Style", "Nameplate Marks" }) do
			if ns.IsHubPage(page) then -- (only the client's pages)
				Later()
				ns.OpenOptions(page)
				Check(Last("Nameplates") == page, "opened by name: " .. page .. " (" .. tostring(Last("Nameplates")) .. ")")
			end
		end
	end
end

-- A page's own row of tabs (ns.PageTabsBelow, db.sectionsOpen) opens at its first too from
-- its left list line (the user 2026-12-11: Shoulder Cam's line opened Head sway, open last; the
-- Controls page's own now, the Shoulder Cam one page since 2026-12-25).
do
	ns.MakeLazyPages("test", { { canvas = ns.settingsCanvases["Controls"] } })
	local page = ns.controlsPage
	local pick
	for _, item in ipairs(ns.TestHubMenuItems("Camera")) do if item.page == "Controls" then pick = item[2] end end
	Check(page ~= nil and pick ~= nil, "Controls' page is there, and in the path's list")
	if page and pick then
		local function Tab() return ns.db.sectionsOpen and ns.db.sectionsOpen["Controls/page"] end
		Open("Controls")
		page.Pick(page.MOUSE_LOOK_TAB)
		Check(Tab() == page.MOUSE_LOOK_TAB, "Mouse picked is saved (" .. tostring(Tab()) .. ")")
		Later() -- (the line clicked: a later moment than the open)
		pick()
		Check(Tab() == 1, "Mouse open last: picked from the list it opens the first tab (" .. tostring(Tab()) .. ")")
		Check(page.hosts[1]:IsShown() and not page.hosts[page.MOUSE_LOOK_TAB]:IsShown(), "the first tab's frame shows")
	end
end

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
