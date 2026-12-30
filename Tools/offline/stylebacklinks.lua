-- The links between a frame's settings and its Style page (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/stylebacklinks.lua <forever|retail>
-- Every Style page a settings page links to (its palette, ns.StyleIcon) has
-- a gear back (ns.SettingsIcon, 2026-11-24): each page opened, its link icon
-- read (content.styleLinkIcons), where it goes checked against the table
-- below, and clicked. Says PASS or FAIL per check.
--   ... stylebacklinks.lua <client> nostyle: Style left out (Load Style
--   unticked) instead, Visions General showing no palette. Its own run: two
--   loads in one process ran it to 5 GB (2026-11-24).
local client = arg and arg[1] or "forever"
local noStyle = arg and arg[2] == "nostyle"
-- (The game's next frame: timers asked for as pages are made (at load) or
-- opened, run after. A page's header link waits for its page's name so.)
local timers = {}
local function RunTimers()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
end
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function()
	if noStyle then CinematicDB = { loadStyle = false } end -- luacheck: ignore 111
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end -- luacheck: ignore 122
end)
RunTimers()
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- Style left out: a Vision's palette still opens its look (the Visions' looks
-- stay, made with Visions: 2026-12-06, the user: "we can just have the palette
-- link from the vision to each style page"; fix card
-- Tools/audits/2026-12-06-vision-looks-without-style.md); any other page's
-- palette hides, its Style page not there (the release review, 2026-11-24:
-- made a frame after the page showed, its own OnShow check missed it).
if noStyle then
	Check(not ns.ModuleLoaded("style"), "Style left out: it didn't load")
	if ns.MakeLazyPages then ns.MakeLazyPages("stylebacklinks test") end
	local function Shown(page)
		ns.OpenOptions(page)
		RunTimers()
		local canvas = ns.settingsCanvases and ns.settingsCanvases[page]
		local list = {}
		for _, icon in ipairs(canvas and canvas.content.styleLinkIcons or {}) do
			if icon:IsShown() then list[#list + 1] = icon end
		end
		return canvas, list
	end
	-- (No Style line since 2026-12-06, the user: "style should not show in the
	-- left nav when not loaded": the looks are in the Visions hub then, a
	-- folder tab on each Vision's page, no palette; Visions General's Style tab
	-- too since 2026-12-11.)
	for _, pair in ipairs({ { "Visions General", "Visions Style", tab = true } }) do
		local canvas, list = Shown(pair[1])
		local icon = list[1]
		if pair.tab then
			local tab
			for _, each in ipairs(canvas and canvas.content.pageTabs and canvas.content.pageTabs.frames or {}) do
				if each.switchPage == pair[2] then tab = each end
			end
			Check(canvas ~= nil and #list == 0 and tab ~= nil and ns.PageHub(pair[2]) == "Visions",
				("Style left out: %s shows a tab to %s, no palette (%d shown, tab %s, its hub %s)"):format(pair[1], pair[2],
				#list, tostring(tab ~= nil), tostring(ns.PageHub(pair[2]))))
			ns.ShowHubPage(pair[2]) -- (as the tab's click: ns.PageTabs)
			RunTimers()
			Check(ns.PageOnScreen(pair[2]), ("Style left out: %s's tab opens %s"):format(pair[1], pair[2]))
		else
			Check(canvas ~= nil and #list == 1 and icon.linkPage == pair[2], ("Style left out: %s shows its palette to %s (%d shown, to %s)")
				:format(pair[1], pair[2], #list, tostring(icon and icon.linkPage)))
			if icon then
				icon:GetScript("OnClick")(icon)
				RunTimers()
				Check(ns.PageOnScreen(pair[2]), ("Style left out: %s's palette opens %s"):format(pair[1], pair[2]))
			end
		end
	end
	-- (The Atmosphere effects' looks: on each effect's own page since 2026-12-26, the old Style page's name opening it.
	-- Fix card Tools/audits/2026-12-06-atmosphere-looks-without-style.md.)
	for _, pair in ipairs({ { "Letterbox", "Letterbox Style" }, { "Weather", "Weather Style" } }) do
		local canvas, list = Shown(pair[1])
		Check(canvas ~= nil and #list == 0 and ns.PageHub(pair[1]) == "Atmosphere",
			("Style left out: %s is there, no palette (%d shown)"):format(pair[1], #list))
		ns.OpenOptions("Audio")
		RunTimers()
		ns.OpenOptions(pair[2])
		RunTimers()
		Check(ns.PageOnScreen(pair[1]), ("Style left out: %s opens %s"):format(pair[2], pair[1]))
	end
	for _, page in ipairs({ "Tooltips", "Chat bubbles", "Minimap" }) do
		local canvas, list = Shown(page)
		if canvas then Check(#list == 0, ("Style left out: %s shows no palette (%d shown)"):format(page, #list)) end
	end
	-- (Damage Vision's eight types: drawn with Style's rounded box straight, an error that left the page unmade, 2026-12-25.)
	Shown("Damage Vision")
	local damage = ns.cardPages and ns.cardPages["Damage Vision"]
	local boxed = 0
	for _, tile in ipairs(damage and damage.tiles or {}) do if tile.cardFlat then boxed = boxed + 1 end end
	Check(boxed == 8, ("Style left out: Damage Vision's eight types each have a box (%d)"):format(boxed))
	-- (Every page built with Style left out, no Lua error: Card Types called
	-- Style's jumbotron, an error since v2.1.30.)
	local errors = {}
	for _, line in ipairs(CinematicDB.log or {}) do
		local text = tostring(type(line) == "table" and (line.text or line[2]) or line)
		if text:find("ERROR") then errors[#errors + 1] = text:sub(1, 200) end
	end
	Check(#errors == 0, ("Style left out: every page built, no Lua error (%d%s)"):format(#errors,
		errors[1] and (": " .. errors[1]) or ""))
	print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
	if failed > 0 then os.exit(1) end
	return
end

-- (Since 2026-12-26, the user: "we added style to the left nav, so maybe we think about getting rid of tabs": a frame's
-- look is a line under its page in the left list, its page has a gold link to it right of its title, and neither has tabs.
-- Vitals Vision's look is still a tab of its page.)
-- Style page = its feature's page: a gold link there, no tab here.
local LINKS = {
	["Unit Style"] = "HUD:units", ["Personal Style"] = "HUD:prd", ["Raid Style"] = "HUD:party", ["Action Style"] = "HUD:bars",
	["Minimap Style"] = "HUD:minimap", ["Chat Style"] = "HUD:chat", ["Tooltip Style"] = "Tooltips",
	["Nameplate Style"] = "Nameplates", ["Name Style"] = "Nameplates",
}
-- (Opened from the look before: Unit Style's Cast Bars, Nameplate Style's Smart.)
local UNDER = { ["Unit Cast Style"] = "HUD:units", ["Nameplate Marks"] = "Nameplates" }
-- Style page = its feature's page, a tab on its row.
local BACK = { ["Vitals Style"] = "Vitals Vision" }
-- Style pages with no feature page of their own: Combat Text (an icon of its own),
-- Style's own.
local NONE = { "Combat Text Style", "Self Text Style", "Style General", "Style Themes", "Style Overrides",
	"Interface Recolor", "Visions Style" } -- (All Visions: Style General's tab since 2026-12-11, the user)
local function Open(name)
	if ns.MakeLazyPages then ns.MakeLazyPages("stylebacklinks test") end
	ns.OpenOptions(name)
	if ns.ShowHubPage then ns.ShowHubPage(name) end
	RunTimers() -- (a header link made the next frame)
	local canvas = ns.PageCanvas(name)
	return canvas and canvas.content
end
local function Sorted(map)
	local names = {}
	for name in pairs(map) do names[#names + 1] = name end
	table.sort(names)
	return names
end
-- Its tab to that page, on either row (a page with two rows: Nameplates' looks).
local function TabTo(content, page)
	for _, tab in ipairs(content and content.pageTabs and content.pageTabs.frames or {}) do
		if tab.switchPage == page then return tab end
	end
end
local function Shown(content)
	local n = 0
	for _, icon in ipairs(content and content.styleLinkIcons or {}) do
		if icon:IsShown() then n = n + 1 end
	end
	return n
end
-- What a click on the page's Style button does for that look: opens it, or lists it and it's picked there. Nil: neither.
local listed
MenuUtil.CreateContextMenu = function(_, generator) -- luacheck: ignore 122
	listed = {}
	local root = setmetatable({ elementDescriptions = {}, CreateButton = function(_, words, fn)
		listed[#listed + 1] = { words = words, fn = fn }
		return {}
	end }, { __index = function() return function() end end })
	generator(nil, root)
end
local function PickTo(content, look)
	local link = content and content.lookLink
	if not link then return end
	for i, pick in ipairs(link.Picks()) do
		if pick[1] == look then
			return function()
				listed = nil
				link:GetScript("OnClick")(link, "LeftButton")
				if #link.Picks() > 1 then
					Check(listed and #listed == #link.Picks() and listed[i].words == pick[2],
						("%s: its Style button lists %d looks, %s one"):format(look, listed and #listed or 0, pick[2]))
					listed[i].fn()
				else
					Check(listed == nil, look .. ": one look, no list")
				end
			end
		end
	end
end

local opened, missing = 0, {}
local function TabCheck(page, want)
	if not (ns.settingsCanvases and ns.settingsCanvases[page]) and not ns.IsHubPage(page) then
		missing[#missing + 1] = page -- (not on this client)
		return
	end
	local content = Open(page)
	opened = opened + 1
	local tab = TabTo(content, want)
	Check(tab ~= nil and Shown(content) == 0, ("%s: a tab to %s, no palette or gear (tab %s, %d links)"):format(page, want,
		tostring(tab ~= nil), Shown(content)))
	if tab and ns.PageMade(want) then
		local ok, err = pcall(tab:GetScript("OnClick"), tab, "LeftButton")
		RunTimers()
		-- (A row's Style tab opens the look last picked there: any of the looks, then.)
		local landed = ns.PageOnScreen(want)
		if not landed and ns.STYLE_PAGES[want] then
			for look in pairs(ns.STYLE_PAGES) do landed = landed or ns.PageOnScreen(look) end
		end
		Check(ok and landed, page .. ": its tab opens " .. want .. (ok and "" or (" (" .. tostring(err) .. ")")))
	end
end

for _, page in ipairs(Sorted(BACK)) do TabCheck(page, BACK[page]) end
for _, look in ipairs(Sorted(LINKS)) do
	local page = LINKS[look]
	local content = Open(page)
	opened = opened + 1
	local link = PickTo(content, look)
	Check(link ~= nil and TabTo(content, look) == nil and Shown(content) == 0,
		("%s: a gold link to %s, no tab, palette or gear (%d links)"):format(page, look, Shown(content)))
	if link then
		local ok, err = pcall(link)
		RunTimers()
		Check(ok and ns.PageOnScreen(look), ("%s: its link opens %s%s"):format(page, look, ok and "" or " (" .. tostring(err) .. ")"))
	end
end
for _, list in ipairs({ LINKS, UNDER }) do
	for _, look in ipairs(Sorted(list)) do
		local content = Open(look)
		opened = opened + 1
		Check(content ~= nil and TabTo(content, list[look]) == nil and Shown(content) == 0, look .. ": no tab back, palette or gear")
		Check(ns.PageHub(look) == ns.PageHub(list[look]), look .. ": in its feature's hub")
	end
end
for _, page in ipairs(NONE) do
	if ns.settingsCanvases and ns.settingsCanvases[page] then
		local content = Open(page)
		Check(Shown(content) == 0, page .. ": no palette or gear")
	end
end
-- Visions General's Load button in the hub's top line (ns.LoadPartButton, since 2026-12-06).
do
	local content = Open("Visions General")
	Check(content and content.loadPart == "visions",
		("Visions General: its part's Load button in the top line (%s)"):format(tostring(content and content.loadPart)))
end
-- Every look (ns.STYLE_PAGES) is in one of the lists: a new one says where it lives.
local looks = Sorted(ns.STYLE_PAGES)
Check(#looks >= 14, ("the looks read (%d)"):format(#looks))
for _, page in ipairs(looks) do
	local known = BACK[page] ~= nil or LINKS[page] ~= nil or UNDER[page] ~= nil
	for _, none in ipairs(NONE) do known = known or none == page end
	Check(known, page .. " is in this test's lists")
end

if #missing > 0 then print("SKIP not on " .. client .. ": " .. table.concat(missing, ", ")) end
for _, text in ipairs(wow.warnings or {}) do print("WARN " .. text) end
Check(opened >= 19, ("opened %d pages"):format(opened))
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
