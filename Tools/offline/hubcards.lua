-- The pages-as-cards pages, one look (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/hubcards.lua <forever|retail>
-- 2026-12-06, the user: "a lot of pages dont have a general one like this"
-- (the Interface hub's cards), then "i want a unified style": the Cinematic
-- page's hub tabs, every hub's General page (Interface's too) and every band's
-- General page (Visions > Combat) made by one builder (ns.HubCards on
-- StylePages.lua's ns.MakeCardList), one card a row (the user's pick of three
-- mockups). Checks, each page: a card for each page of its hub or band this
-- client made (dev pages and its own not), each opening a made page, its
-- chips too; no holes between cards and none stretched (from the layout as
-- the builder counted it: the stand-in keeps no sizes); a dot flipped with its
-- switch on Refresh; a heading's right-click turning its group off and on.
-- The Cinematic page: a list a hub tab, made once, the tab picked kept, Off /
-- CineMode / Always on a card, a hub tab's right-click. Band pages: each band's
-- line opens it, its top line reads Cinematic > Visions > Combat, search finds
-- it, ns.OpenOptions takes its id; a band of one page has none.
-- Says PASS or FAIL per check; exit 1 on any FAIL.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	-- (A fresh install with Load Quality of Life ticked: a new install starts
	-- without it since 2026-12-09, Modules.lua's OFF_FOR_NEW, as check.lua.)
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
local L = ns.L
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
if ns.MakeLazyPages then ns.MakeLazyPages("hubcards test") end
-- (The Interface hub's cards are made as its HUD icon first shows.)
ns.OpenOptions("HUD:hud")

-- { hub, its General page (left out of the cards) }
local HUBS = {
	{ "UI Manager", "HUD:hud" },
	-- (Camera: no cards since 2026-12-18, its Advanced tab went; checked below.)
	{ "Atmosphere", "Effects" }, { "Style", "Style General" },
	{ "Visions", "Visions General" }, { "Quality of life", "General" },
	{ "Help", "Help" }, -- (Addons: the Interface hub's Addons band since 2026-12-09)
}
local made = ns.hubCardsMade or {}
-- A hub General's card holders: its one, or each band's alone ("<hub>:<band>",
-- the Camera hub's split over General and Advanced, 2026-12-06).
local function Holders(hub)
	if made[hub] then return { made[hub] } end
	local list = {}
	for key, holder in pairs(made) do
		if key:sub(1, #hub + 1) == hub .. ":" then list[#list + 1] = holder end
	end
	return list
end
-- The entries a holder draws as cards (a band's heading over its groups,
-- cards = false, holds theirs for its right-click only).
local function Carded(holder)
	local list = {}
	for _, group in ipairs(holder and holder.groups or {}) do
		if group.cards ~= false then
			for _, entry in ipairs(group[2]) do list[#list + 1] = entry end
		end
	end
	return list
end
local function Names(list)
	local names = {}
	for _, entry in ipairs(list) do names[#names + 1] = entry.open or entry.name end
	table.sort(names)
	return table.concat(names, ",")
end
local function ChipsOpen(label, entries)
	for _, entry in ipairs(entries) do
		Check(ns.settingsCanvases[entry.open] ~= nil or ns.IsHubPage(entry.open),
			("%s: card %s opens a made page"):format(label, entry.open))
		for _, chip in ipairs(entry.tabs or {}) do
			-- (A page's own icon opened by its name (Find frames) has no
			-- canvas of its own: a hub page by that name, ns.IsHubPage.)
			Check((ns.settingsCanvases[chip[2]] ~= nil or ns.IsHubPage(chip[2])) and chip[2] ~= "Trigger Settings"
				and chip[2] ~= "Card Settings", ("%s: %s's chip %s opens a made tab"):format(label, entry.open, chip[2]))
		end
	end
end
local ONE_LINE = 44 -- (StylePages.lua's picture, 28, and its room, 8, over and under)
-- No holes and no stretched card (2026-12-06, the user on Visions General:
-- "theres a lot of gaps on this page", and stretching was turned down): each
-- heading and card the list's width, each card its own height, each the
-- builder's room under the one before it, the list as tall as they reach.
-- (Two a row on Style > Pages, 2026-12-06, the user: "maybe two columns on a
-- different page?": a card past a row's first beside the one before it, the
-- same top, the card gap between; every card holder.cardWidth wide, a heading
-- the list's width.)
local function Layout(label, holder)
	local bad = {}
	local allowed = {}
	for _, gap in ipairs(holder.gaps or {}) do allowed[gap] = true end
	local cardGap = holder.colGap or (holder.gaps or {})[1] or 0
	local cardW = holder.cardWidth or holder.layoutWidth
	local placed, inPlace = holder.placed or {}, {}
	local bottom
	for i, p in ipairs(placed) do
		inPlace[p.frame] = true
		local wantW = p.frame.natural and cardW or holder.layoutWidth
		-- (A compact group with chips: its rows the list's width, one column.)
		if p.frame.natural and p.frame.compact and p.width > cardW and p.width == holder.layoutWidth then
			wantW = p.width
		end
		if p.width ~= wantW then bad[#bad + 1] = ("#%d %s of %s wide"):format(i, p.width, wantW) end
		if p.frame.natural and p.height ~= p.frame.natural then
			bad[#bad + 1] = ("#%d stretched: %s, its own %s"):format(i, p.height, p.frame.natural)
		end
		if (p.col or 0) > 0 then
			local prev = placed[i - 1]
			if not (prev and prev.top == p.top and p.left == (prev.left or 0) + prev.width + cardGap) then
				bad[#bad + 1] = ("#%d not beside the card before it"):format(i)
			end
			bottom = math.max(bottom or 0, p.top + p.height)
		else
			local gap = bottom and p.top - bottom or p.top
			if bottom and not allowed[gap] or not bottom and gap ~= 0 then bad[#bad + 1] = ("#%d %s of room over it"):format(i, gap) end
			if (p.left or 0) ~= 0 then bad[#bad + 1] = ("#%d a row's first not at the left (%s)"):format(i, p.left) end
			bottom = p.top + p.height
		end
	end
	if (holder.columns or 1) * cardW + ((holder.columns or 1) - 1) * cardGap > holder.layoutWidth then
		bad[#bad + 1] = ("%d cards of %s wider than the list's %s"):format(holder.columns, cardW, holder.layoutWidth)
	end
	if bottom ~= holder.layoutHeight then
		bad[#bad + 1] = ("the list %s tall, its cards reach %s"):format(tostring(holder.layoutHeight), tostring(bottom))
	end
	for _, card in ipairs(holder.cards or {}) do
		if not inPlace[card] then bad[#bad + 1] = "a card not laid out: " .. tostring(card.entry.open) end
		-- (One line a card, 2026-12-06, the user: "i feel like its
		-- overwhelming": its picture's height, no note line, a chip only for
		-- each own tab ("Keep Loaded's chips").)
		local own = 0
		for _, tab in ipairs(card.entry.tabs or {}) do
			if tab.own then own = own + 1 end
		end
		-- (A compact row, 2026-12-17: the Overview's 24-high row, no chips.)
		local wantLine, wantChips = ONE_LINE, own
		if card.compact then wantLine = 24 end
		if card.natural ~= wantLine or #(card.chips or {}) ~= wantChips or card.note then
			bad[#bad + 1] = ("%s not one line: %s tall, %d chips of %d own"):format(tostring(card.entry.open),
				tostring(card.natural), #(card.chips or {}), own)
		end
	end
	-- (A compact group of five cards or fewer: one full-width column, 2026-12-18, the user: "dont think
	-- i like the 2 columns when its just 2 items". Six or more: two. An explicit columns list: its own.)
	if holder.compact then
		for _, group in ipairs(holder.groups or {}) do
			local entries, wide, beside, n = group[2], false, false, 0
			for _, card in ipairs(holder.cards or {}) do
				for _, e in ipairs(entries) do
					if e == card.entry then
						n = n + 1
						for _, p in ipairs(placed) do
							if p.frame == card then
								if p.col and p.col > 0 then beside = true end
								if p.width == holder.layoutWidth then wide = true end
							end
						end
					end
				end
			end
			if n > 0 and n <= 5 and holder.columns == 2 and (beside or not wide) and not holder.explicitColumns then
				bad[#bad + 1] = ("group '%s' of %d cards not one full-width column"):format(tostring(group[1]), n)
			end
			local chipped = false
			for _, e in ipairs(entries) do
				for _, tab in ipairs(e.tabs or {}) do if tab.own then chipped = true end end
			end
			if n > 5 and holder.columns == 2 and not beside and not chipped and not holder.explicitColumns then
				bad[#bad + 1] = ("group '%s' of %d cards not in two columns"):format(tostring(group[1]), n)
			end
		end
	end
	Check(#placed > 0 and #bad == 0, ("%s: %d cards, one a row, no holes, none stretched%s"):format(label,
		#(holder.cards or {}), #bad == 0 and "" or (": " .. table.concat(bad, "; "))))
end
-- A card's edge lines off the pixel grid (2026-12-06, the user: "graphic
-- boost missing the top part of the rectagle": snapped, a 1-unit line at a
-- fractional spot rounded to no pixel). ns.MakeStyleEdges, every card's.
do
	local snap, RealCreate = {}, CreateFrame
	CreateFrame = function(...)
		local frame = RealCreate(...)
		local MakeTexture = frame.CreateTexture
		frame.CreateTexture = function(self, ...)
			local texture = MakeTexture(self, ...)
			texture.SetSnapToPixelGrid = function(_, on) snap[texture] = on end
			return texture
		end
		return frame
	end
	local edges = ns.MakeStyleEdges(RealCreate("Frame", nil, UIParent))
	CreateFrame = RealCreate
	local off = 0
	for _, line in ipairs(edges.lines) do
		if snap[line] == false then off = off + 1 end
	end
	Check(off == 4, ("a card's 4 edge lines off the pixel grid (%d)"):format(off))
end

-- What a hub's page states should give: its pages this client made, minus
-- dev ones and those filtered out.
local function Want(hub, keep)
	local list = {}
	for _, page in ipairs(ns.HubCardPages(hub) or {}) do
		if not page.dev and keep(page) then list[#list + 1] = page end
	end
	return list
end
-- (Looks on their feature's own page: its card on Style > Pages opens that.)
local OWN_LOOKS = { ["Card Vision"] = true, ["Range Vision"] = true, ["Damage Vision"] = true, ["Letterbox"] = true, ["Weather"] = true, ["Cooldown Manager"] = true,
	["Emote Vision"] = true }
local function DotsAsSwitches(label, hub, holder)
	local states = {}
	for _, page in ipairs(ns.HubCardPages(hub) or {}) do states[page.name] = page end
	for _, entry in ipairs(Carded(holder)) do
		local page = states[entry.open]
		local wantState
		-- (Not "a and false or nil": that gives nil for off.)
		if page and page.hasSwitch then wantState = page.on and not page.held end
		-- (Style > Pages: the looks, no icons of the hub since 2026-12-11: on unless greyed off.)
		-- (Card Vision's card: its look is on the feature's page since 2026-12-21.)
		if hub == "Style" and (ns.STYLE_PAGES[entry.open] or OWN_LOOKS[entry.open]) then
			wantState = not ns.PageSwitchOff(entry.open)
		end
		Check(entry.state == wantState, ("%s: %s's dot as its switch (%s)"):format(label, entry.open, tostring(wantState)))
	end
end

-- Every hub's General page.
for _, each in ipairs(HUBS) do
	local hub, own = each[1], each[2]
	local holders = Holders(hub)
	Check(#holders > 0, hub .. ": its General's cards made")
	if #holders > 0 then
		local entries = {}
		for _, holder in ipairs(holders) do
			for _, entry in ipairs(Carded(holder)) do entries[#entries + 1] = entry end
			Layout(hub .. " General (" .. holder.key .. ")", holder)
			DotsAsSwitches(hub .. " General", hub, holder)
		end
		ChipsOpen(hub .. " General", entries)
		-- (Camera's Special Cams: tiles of its grid, no cards, below.)
		local want = Want(hub, function(page)
			return page.name ~= own and not (hub == "Camera" and page.section == "Special Cams")
		end)
		-- (Style > Pages: Cast Bars, Names and Quest Item Button too, no icons
		-- of the hub, for their Theme ticks; where this client made them.)
		-- (Only where the page isn't a card of the hub already: Names is a Style page
		-- again since d6797251, one card, checkup 2026-12-10.)
		-- (Since 2026-12-11 the looks are Style tabs on their feature pages, Style > Pages their
		-- gallery: a card each look this client made, but Nameplates' other looks (its card
		-- opens the row).)
		if hub == "Style" then
			want = {}
			local SKIP = { ["Nameplate Quick"] = true, ["Nameplate Layout"] = true, ["Nameplate Auras"] = true,
				["Nameplate Marks"] = true }
			for name in pairs(ns.STYLE_PAGES) do
				if not SKIP[name] and ns.PageMade(name) then want[#want + 1] = { name = name } end
			end
			-- (Card Vision's look is on the feature's page since 2026-12-21: its card opens that.)
			for name in pairs(OWN_LOOKS) do
				if ns.PageMade(name) then want[#want + 1] = { name = name } end
			end
		end
		Check(Names(entries) == Names(want) and #entries > 0, ("%s General: a card a page: %s"):format(hub, Names(entries)))
		local ownCard = false
		for _, entry in ipairs(entries) do ownCard = ownCard or entry.open == own end
		Check(not ownCard, hub .. " General: no card for its own page")
	end
end

-- The Camera page split (2026-12-06, the user: "When a player sees this page
-- they see all this scripts scenes triggers etc and get confused"): General
-- has the Special Cams, Advanced the pages that make cameras. (The Special
-- Cams as tiles of the camera grid since 2026-12-10, the user: "make shoulder
-- cam an icon like the auto cam section": no cards for them.)
local making = made["Camera:Cameras"]
local wantSpecial = client == "retail" and "Shoulder Cam,Skyriding Cam" or "Shoulder Cam"
Check(made["Camera:Special Cams"] == nil, "Camera General: no Special Cams cards (tiles now)")
local cameraCanvas = ns.settingsCanvases.Cameras
local special = cameraCanvas and cameraCanvas.cameraGrid
-- (The tiles shown, by their pages; each click opens its page. button: the
-- click's, LeftButton unless given.)
local function SpecialTiles(button)
	local names, opened = {}, {}
	local was = ns.OpenOptions
	ns.OpenOptions = function(page) opened[#opened + 1] = page end
	for _, tile in ipairs(cameraCanvas and cameraCanvas.specialTiles or {}) do
		if tile:IsShown() then
			names[#names + 1] = tile.page
			tile:GetScript("OnClick")(tile, button or "LeftButton")
		end
	end
	ns.OpenOptions = was
	table.sort(names)
	table.sort(opened)
	return table.concat(names, ","), table.concat(opened, ",")
end
-- (2026-12-18, the user: the Advanced tab goes; Scenes, Triggers and Scripts are
-- Auto Cams' lines in the left list. No cards made for them, no Advanced tab.)
Check(making == nil, "Camera: no Advanced cards made (the tab is gone)")
-- (2026-12-18, the user: General is the Special Cams only, no camera tabs; the cameras are
-- Camera > Auto Cams' page, id "Camera/Cameras", its own canvas: the cameras, then the
-- band's Scenes, Triggers and Scripts as cards.)
-- (rawget: the offline frames answer any missing field with a stand-in.)
-- (2026-12-18, the user: "auto cams rows were removed from this page": General has the cameras' rows
-- and their tabs again, under the Special Cams, and no cards: those are Auto Cams'.)
Check(cameraCanvas and rawget(cameraCanvas, "PickCameraTab") ~= nil, "Camera General: its camera tabs can be picked")
Check(cameraCanvas and rawget(cameraCanvas, "cameraCards") ~= nil and cameraCanvas.cameraCards() == nil,
	"Camera General: no Scenes, Triggers, Scripts cards (Auto Cams' only)")
do
	local autoCanvas = ns.settingsCanvases["Camera/Cameras"]
	Check(autoCanvas ~= nil and autoCanvas ~= cameraCanvas and rawget(autoCanvas, "ShowBand") == nil, "Camera/Cameras: a page of its own, not the shared band page")
	ns.OpenOptions("Camera/Cameras")
	Check(autoCanvas and rawget(autoCanvas, "PickCameraTab") ~= nil, "Camera/Cameras: its camera tabs can be picked")
	-- (2026-12-18, the user: "no toggle for auto cams": the page's switch, cameraAuto, by its title; one click
	-- flips only that key, held with Enable Cameras off.)
	local toggle = autoCanvas and rawget(autoCanvas, "autoSwitch")
	Check(toggle ~= nil and toggle:IsShown() and toggle.key == "cameraAuto", "Camera/Cameras: a switch by its title, cameraAuto")
	if toggle then
		local db = ns.GetDB()
		local keep = { db.cameraModes, db.cameraAuto, db.cameraScenes, db.cameraTriggers, db.cameraScriptsPage, db.cameraShots, db.shoulderCam }
		db.cameraModes, db.cameraAuto = true, true
		toggle:GetScript("OnClick")(toggle)
		Check(db.cameraAuto == false, "Camera/Cameras: its switch off writes cameraAuto")
		Check(db.cameraScenes == keep[3] and db.cameraTriggers == keep[4] and db.cameraScriptsPage == keep[5]
			and db.cameraShots == keep[6] and db.shoulderCam == keep[7], "Camera/Cameras: its switch writes no page's own key")
		toggle:GetScript("OnClick")(toggle)
		Check(db.cameraAuto == true, "Camera/Cameras: its switch on again")
		db.cameraModes = keep[1]
		db.cameraAuto = keep[2]
	end
	if autoCanvas and rawget(autoCanvas, "PickCameraTab") then
		ns.OpenOptions("Camera/Cameras")
		autoCanvas.PickCameraTab(1)
		local shownTiles = 0
		for _, tile in ipairs(autoCanvas.cameraTiles) do if tile:IsShown() then shownTiles = shownTiles + 1 end end
		Check(shownTiles >= 12, "Camera/Cameras: the cameras' rows shown (" .. shownTiles .. ", + New camera too)")
		Check(autoCanvas.cameraGrid:IsShown(), "Camera/Cameras: the cameras' list shows")
		local cards = autoCanvas.cameraCards()
		local names = {}
		for _, card in ipairs(cards and cards.cards or {}) do names[#names + 1] = card.entry.open end
		table.sort(names)
		local text = table.concat(names, ",")
		Check(text:find("Scenes", 1, true) and text:find("Triggers", 1, true) and text:find("Camera Scripts", 1, true),
			"Camera/Cameras: Scenes, Triggers and Scripts as cards under the cameras: " .. text)
		autoCanvas.PickCameraTab(2, "flight")
		Check(not cards:IsShown() and not autoCanvas.cameraGrid:IsShown(), "Camera/Cameras: a camera's tab open, the list and the cards away")
		autoCanvas.PickCameraTab(1)
		Check(cards:IsShown() and autoCanvas.cameraGrid:IsShown(), "Camera/Cameras: back on the first tab, both again")
	end
end
if special then
	ns.OpenOptions("Cameras")
	special.Refresh()
	Check(special:IsShown(), "Camera: General shows the Special Cams'")
	local shown, opened = SpecialTiles()
	Check(shown == wantSpecial, "Camera General: Special Cams' tiles " .. shown)
	Check(opened == wantSpecial, "Camera General: each tile opens its page: " .. opened)
	-- (A right click opens nothing: the cameras' tiles use it for their menu;
	-- audit 2026-12-10, Tools/audits/2026-12-10-camera-special-tile-right-click.md.)
	local _, openedRight = SpecialTiles("RightButton")
	Check(openedRight == "", "Camera General: a right click on a tile opens no page: " .. openedRight)
	-- (The pages left: the checks below read which page shows.)
	cameraCanvas:Hide()
	ns.settingsCanvases["Camera/Cameras"]:Hide()
	ns.OpenOptions("")
end
-- The band of the pages that make cameras shows "Auto Cams", its id still
-- Cameras (2026-12-06, the user: "Camera and Cameras is too confusing").
do
	local line = ns.TestLineFrame and ns.TestLineFrame("Camera/Cameras")
	Check(line ~= nil and line.name == L["Auto Cams"], "Camera: its band's line reads " .. tostring(line and line.name))
end
-- The left list's Camera lines go by its icons' order (ns.AddBandShortcuts):
-- Shoulder Cam over Auto Cams' pages, as on Camera > General (2026-12-10,
-- the user: "should be shoulder cam first").
do
	local at = {}
	for i, icon in ipairs(ns.HubIcons("Camera")) do at[icon.name] = i end
	Check(at["Shoulder Cam"] and at["Scenes"] and at["Shoulder Cam"] < at["Scenes"],
		("Camera: Shoulder Cam's line over Auto Cams' (Shoulder Cam %s, Scenes %s)"):format(
			tostring(at["Shoulder Cam"]), tostring(at["Scenes"])))
end

-- Every hub folds open in the left list (2026-12-06, the user: "the
-- cascading options for pages like atmoshere"), Style not (one short line, the
-- user's pick 2026-12-05): each page past the first has a line, under its
-- band's, or under the hub's when its band has only it ("Audio > Audio" not).
for _, hub in ipairs({ "UI Manager", "Visions", "Help", "Camera", "Atmosphere", "Quality of life" }) do
	local icons, inBand = ns.HubIcons(hub), {}
	for _, icon in ipairs(icons) do
		if icon.band ~= "" then inBand[icon.band] = (inBand[icon.band] or 0) + 1 end
	end
	for i, icon in ipairs(icons) do
		local line = ns.TestLineOf(hub, icon.name)
		if i > 1 or icon.band ~= "" then
			Check(line ~= nil, ("%s: %s has a line in the left list (%s)"):format(hub, icon.name, tostring(line)))
			if line and icon.band ~= "" and hub ~= "UI Manager" then
				local banded = line:find("/", #hub + 2, true) ~= nil
				Check(banded == (inBand[icon.band] > 1), ("%s: %s under its band %s only with others there (%s)"):format(
					hub, icon.name, icon.band, line))
			end
		end
	end
end
local styleLines = 0
for _, icon in ipairs(ns.HubIcons("Style")) do
	if ns.TestLineOf("Style", icon.name) then styleLines = styleLines + 1 end
end
Check(styleLines == 0, ("Style: one short line, no line a look (%d)"):format(styleLines))

-- Addons' Loaded card: its page's other icons as chips, as the left list has
-- them (2026-12-06, the user: "Yes, add them"), each opening its own part.
-- (Still drawn when every other card lost its chips: "Keep Loaded's chips",
-- 2026-12-06. The only cards with any.) Its card on the Interface hub's
-- Addons band page since 2026-12-09: opened, then looked for in every holder.
ns.OpenOptions("UI Manager/Addons")
made = ns.hubCardsMade or made
local loadedChips, chipped = {}, {}
for _, holder in pairs(made) do
	for _, card in ipairs(holder.cards or {}) do
		if card.entry.open == "Advanced Frames" and #loadedChips == 0 then
			for _, chip in ipairs(card.chips or {}) do loadedChips[#loadedChips + 1] = chip.text:GetText() end
		end
	end
end
Check(#loadedChips == 0, "Addons: the Loaded row draws no chips (its parts stay in the left list): " .. table.concat(loadedChips, ","))
for key, holder in pairs(made) do
	for _, card in ipairs(holder.cards or {}) do
		if #(card.chips or {}) > 0 and card.entry.open ~= "Advanced Frames" then
			chipped[#chipped + 1] = key .. ":" .. tostring(card.entry.open)
		end
	end
end
Check(#chipped == 0, "no other card draws chips: " .. (#chipped == 0 and "none" or table.concat(chipped, ", ")))

-- The Addons hub: the Interface hub's last band since 2026-12-09, the user
-- ("make the settings simpler"). No hub, no line of its own; Loaded, Links
-- (and Custom Support, Conflicts where this client has them) icons in the
-- Interface hub's Addons band, after Info's; the old names open its band page.
do
	Check(#(ns.HubIcons("Addons") or {}) == 0, "Addons: no hub of its own: " .. #(ns.HubIcons("Addons") or {}))
	local bandOf, lastBand, afterInfo = {}, nil, true
	for _, icon in ipairs(ns.HubIcons("UI Manager")) do
		bandOf[icon.name] = icon.band
		if icon.band == "Addons" then lastBand = "Addons" elseif lastBand == "Addons" then afterInfo = false end
	end
	-- (One page since 2026-12-23, the Addons page: the others are its tabOf, no icon and no line,
	-- opened by name from it; the old names still open them.)
	Check(bandOf["Advanced Frames"] == "Addons", ("Interface: Advanced Frames (the Addons page) in the Addons band (%s)"):format(tostring(bandOf["Advanced Frames"])))
	for _, name in ipairs({ "Addon Links", "Addon Find Frames", "Addon Scan Frames", "Addon Not Running", "Addon Support Files",
			"Addon Loaded", "Addon Support", "Addon Conflicts" }) do
		Check(bandOf[name] == nil, ("Interface: %s has no icon or line of its own (%s)"):format(name, tostring(bandOf[name])))
		ns.OpenOptions(name)
		local shown = ns.ShownOptionsPage and ns.ShownOptionsPage()
		Check(shown ~= nil and shown ~= "Standard Frames", ("Interface: %s still opens by its name (%s)"):format(name, tostring(shown)))
	end
	Check(afterInfo, "Interface: the Addons band is the last")
	Check(ns.TestLineOf("UI Manager", "Advanced Frames") == "UI Manager/Advanced Frames",
		"Interface: the Addons page's plain line: " .. tostring(ns.TestLineOf("UI Manager", "Advanced Frames")))
	for _, old in ipairs({ "Addons", "Addons General" }) do
		ns.OpenOptions(old)
		local shown = ns.ShownOptionsPage and ns.ShownOptionsPage()
		Check(shown == "Advanced Frames", ("%q opens the Addons page (%s)"):format(old, tostring(shown)))
	end
end

-- Quality of Life's General: cards only; its groups and switch on the
-- Settings page, first in the Helpers band (2026-12-06, the user).
do
	local qol = made["Quality of life"]
	local first
	for _, card in ipairs((qol or {}).cards or {}) do
		if not first and card.entry.open ~= "General" then first = card.entry end
	end
	Check(first and first.open == "Quality Settings" and first.label == L["Settings"],
		"Quality of life: Settings is the first card: " .. tostring(first and first.open))
	local states = {}
	for _, page in ipairs(ns.HubPageStates("Quality of life") or {}) do states[page.name] = page end
	Check(states["Quality Settings"] and states["Quality Settings"].hasSwitch and not (states.General or {}).hasSwitch,
		"Quality of life: the Enable Page switch is on Settings, none on General")
end

-- A dot follows its switch on Refresh (made once, not made again).
local visions = made.Visions
local flipped
for _, page in ipairs(ns.HubPageStates("Visions") or {}) do
	if not flipped and page.hasSwitch and not page.held and visions and visions.dots[page.name] then
		flipped = page
	end
end
Check(flipped ~= nil, "Visions: a card with a dot to flip: " .. tostring(flipped and flipped.name))
if flipped then
	local dot = visions.dots[flipped.name]
	-- (The stand-in's textures keep no file: kept here as it's painted.)
	local painted
	dot.SetTexture = function(_, file) painted = file end
	dot.GetTexture = function() return painted end
	painted = ns.HUB_DOTS[flipped.on]
	local before = dot:GetTexture()
	ns.FlipPageSwitch(flipped.name)
	visions.Refresh()
	local after = dot:GetTexture()
	Check(before ~= after and after == ns.HUB_DOTS[not flipped.on],
		("Visions: %s's dot %s -> %s"):format(flipped.name, tostring(before), tostring(after)))
	ns.FlipPageSwitch(flipped.name)
	visions.Refresh()
	Check(dot:GetTexture() == before, "Visions: back as it was")
	Check(made.Visions == visions, "Visions: the same cards, not made again")
	-- (Compact rows, 2026-12-17, the user: "copy the style from the Overview": a
	-- click on the pill flips the page's switch, two columns on a wide list.)
	Check(visions.cards[1] and visions.cards[1].compact and visions.columns == 2,
		"Visions General: compact rows, two columns: " .. tostring(visions.columns))
	-- (A compact list sits on the Unit frames panel's look, 2026-12-17, the user: "too see
	-- through": a backing texture filled 0.12/0.12/0.13 at 0.9 as ns.FolderTabs' panel.)
	Check(visions.backing ~= nil, "Visions General: the compact list has its panel backing")
	local fill = visions.backingFill or {}
	Check(fill[1] == 0.12 and fill[2] == 0.12 and fill[3] == 0.13 and fill[4] == 0.9,
		"Visions General: panel fill is the Unit frames panel's (0.12, 0.12, 0.13, 0.9)")
	local click = dot.GetScript and dot:GetScript("OnClick")
	Check(click ~= nil, "Visions: the pill has a click")
	if click then
		local wasOn = flipped.on
		click(dot)
		local now
		for _, page in ipairs(ns.HubPageStates("Visions") or {}) do
			if page.name == flipped.name then now = page.on end
		end
		Check(now == (not wasOn), ("Visions: a click on %s's pill flips its switch (%s -> %s)"):format(
			flipped.name, tostring(wasOn), tostring(now)))
		ns.FlipPageSwitch(flipped.name)
		visions.Refresh()
	end
end

-- A card's note: its hover tip now, not a line under its name.
local tipped
for _, card in ipairs(visions and visions.cards or {}) do
	if not tipped and (card.entry.note or "") ~= "" then tipped = card end
end
Check(tipped ~= nil, "Visions General: a card with a note")
if tipped then
	local lines = {}
	local AddLine, SetText, Show = GameTooltip.AddLine, GameTooltip.SetText, GameTooltip.Show
	GameTooltip.SetText = function(_, text) lines[#lines + 1] = text end
	GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
	GameTooltip.Show = function() end
	tipped:GetScript("OnEnter")(tipped)
	GameTooltip.AddLine, GameTooltip.SetText, GameTooltip.Show = AddLine, SetText, Show
	Check(lines[1] == tipped.entry.label and lines[2] == tipped.entry.note,
		("Visions General: %s's hover tip is its name and note: %s"):format(tostring(tipped.entry.open), table.concat(lines, " | ")))
	tipped:GetScript("OnLeave")(tipped)
end

-- A heading's right-click turns its group's pages off, then on again (as the
-- folder tabs' did, 2026-11-17): Visions General's Combat.
local function SwitchStates(entries)
	local list = {}
	for _, entry in ipairs(entries) do
		if ns.HasPageSwitch(entry.open) then list[#list + 1] = entry.open .. "=" .. tostring(not ns.PageSwitchOff(entry.open)) end
	end
	return table.concat(list, ",")
end
local combatHead
for _, head in ipairs(visions and visions.heads or {}) do
	if head.group[1] == L["Combat"] then combatHead = head end
end
Check(combatHead ~= nil, "Visions General: a Combat heading")
-- (Each turned on first, the way a click on its switch would: any on, the
-- right-click turns all off; all off, all on. Put back after.)
local function AllOn(entries)
	local was = {}
	for _, entry in ipairs(entries) do
		if ns.HasPageSwitch(entry.open) and ns.PageSwitchOff(entry.open) then
			ns.FlipPageSwitch(entry.open)
			was[#was + 1] = entry.open
		end
	end
	return was
end
local function PutBack(was)
	for _, name in ipairs(was) do
		if not ns.PageSwitchOff(name) then ns.FlipPageSwitch(name) end
	end
end
if combatHead then
	local entries = combatHead.group[2]
	local was = AllOn(entries)
	local before = SwitchStates(entries)
	combatHead:GetScript("OnClick")(combatHead, "RightButton")
	local off = SwitchStates(entries)
	Check(off ~= "" and not off:find("=true", 1, true), "Visions General: Combat's right-click turns them all off: " .. off)
	combatHead:GetScript("OnClick")(combatHead, "RightButton")
	local on = SwitchStates(entries)
	Check(on == before and not on:find("=false", 1, true), "Visions General: again, all on: " .. on)
	PutBack(was)
end

-- The Cinematic page: a list a hub tab, made the first time it's picked.
local main = ns.settingsCanvases.CineMode
Check(main ~= nil and main.PickTab ~= nil and main.hubSections ~= nil, "Cinematic page: its tabs can be picked")
if main and main.PickTab then
	main:Show()
	for i, section in ipairs(main.hubSections) do
		local hub = section[1]
		main.PickTab(i)
		local list = main.hubLists[i]
		Check(list ~= nil and list ~= false and list:IsShown(), ("Cinematic > %s tab: its cards made and shown"):format(hub))
		if hub == "Overview" then list = nil end -- (not a hub's cards: the four in one view, Tools/offline/overview.lua)
		if list then
			local entries = Carded(list)
			Check(Names(entries) == Names(Want(hub, function() return true end)),
				("Cinematic > %s tab: a card a page, its General too: %s"):format(hub, Names(entries)))
			-- (The hub's own General first, under no heading, by the hub's name.)
			local first = ns.HubIcons(hub)[1]
			Check(entries[1] and first and entries[1].open == first.name and (list.groups[1][1] or "") == "",
				("Cinematic > %s tab: its General first, no heading over it (%s)"):format(hub, tostring(entries[1] and entries[1].open)))
			Check(entries[1] and entries[1].label ~= L["General"],
				("Cinematic > %s tab: its General's card by the hub's name (%s)"):format(hub, tostring(entries[1] and entries[1].label)))
			Layout("Cinematic > " .. hub, list)
			-- (Camera: Special Cams over Auto Cams, as on Camera > General: the
			-- user, 2026-12-07.)
			if hub == "Camera" then
				local heads = {}
				for _, group in ipairs(list.groups or {}) do
					if group[1] ~= "" then heads[#heads + 1] = group[1] end
				end
				Check(heads[1] == L["Special Cams"] and heads[2] == L["Auto Cams"],
					"Cinematic > Camera tab: Special Cams, then Auto Cams: " .. table.concat(heads, ", "))
			end
			ChipsOpen("Cinematic > " .. hub, entries)
			-- (A page with a switch: its Off / On or CineMode / Always at its
			-- card's top right in its dot's place; none without one.)
			local states = {}
			for _, page in ipairs(ns.HubCardPages(hub) or {}) do states[page.name] = page end
			local wrong = {}
			for _, card in ipairs(list.cards) do
				local page = states[card.entry.open]
				if (page and page.hasSwitch) ~= (card.control ~= nil) or card.dot then wrong[#wrong + 1] = card.entry.open end
			end
			Check(#wrong == 0, ("Cinematic > %s tab: a page with a switch has its buttons, no dot: %s"):format(hub,
				#wrong == 0 and "all" or table.concat(wrong, ",")))
		end
	end
	-- (Made once: picked again, the same list.)
	local first = main.hubLists[1]
	main.PickTab(2)
	main.PickTab(1)
	Check(main.hubLists[1] == first, "Cinematic page: a tab's list made once, not again on a pick")
	-- The tab picked is kept: shown again, the page opens on it.
	main.PickTab(3)
	main:Hide()
	main:Show()
	local others = true
	for i, list in pairs(main.hubLists) do
		if list and i ~= 3 then others = others and not list:IsShown() end
	end
	Check(main.hubLists[3] and main.hubLists[3]:IsShown() and others, "Cinematic page: shown again on the tab last picked")
	-- Heal Vision's Off / CineMode / Always: its Allow outside CineMode tick set
	-- from its card (the only place it's set: Core.lua's OUTSIDE_CINE).
	local visionsTab
	for i, section in ipairs(main.hubSections) do
		if section[1] == "Visions" then visionsTab = i end
	end
	local healCard
	for _, card in ipairs(visionsTab and main.hubLists[visionsTab] and main.hubLists[visionsTab].cards or {}) do
		if card.entry.open == "Heal Vision" then healCard = card end
	end
	Check(healCard and healCard.control and healCard.control.choices[3]:IsShown(),
		"Cinematic > Visions: Heal Vision's card has Off, CineMode and Always")
	if visionsTab then main.PickTab(visionsTab) end -- (as a player clicks it: on its tab)
	if healCard and healCard.control then
		local db = ns.GetDB()
		local was = db.outsideCineHeal
		local choices = healCard.control.choices
		choices[3]:GetScript("OnClick")(choices[3])
		Check(db.outsideCineHeal == true and not ns.PageSwitchOff("Heal Vision"), "Cinematic > Visions: Always ticks outsideCineHeal")
		choices[2]:GetScript("OnClick")(choices[2])
		Check(db.outsideCineHeal == false and not ns.PageSwitchOff("Heal Vision"), "Cinematic > Visions: CineMode unticks it")
		choices[1]:GetScript("OnClick")(choices[1])
		Check(ns.PageSwitchOff("Heal Vision"), "Cinematic > Visions: Off turns Heal Vision off")
		choices[2]:GetScript("OnClick")(choices[2])
		Check(not ns.PageSwitchOff("Heal Vision"), "Cinematic > Visions: CineMode turns it on again")
		db.outsideCineHeal = was
	end
	-- Unit Frames' Off / On (2026-12-07, the user: "cant off disable all these
	-- rules?"): its card flips its three tabs' switches (Unit frames, Cast bar,
	-- Highlight), not the HUD's; On puts back just the ones that were on.
	local uiTab
	for i, section in ipairs(main.hubSections) do
		if section[1] == "UI Manager" then uiTab = i end
	end
	if uiTab then main.PickTab(uiTab) end
	local unitCard
	for _, card in ipairs(uiTab and main.hubLists[uiTab] and main.hubLists[uiTab].cards or {}) do
		if card.entry.label == L["Unit Frames"] then unitCard = card end
	end
	local KEYS = { "showInUnits", "showInPlayerCast", "showInHighlight" }
	Check(unitCard and unitCard.control and unitCard.control.choices[1]:IsShown()
		and unitCard.control.choices[2]:IsShown(), "Cinematic > Interface: Unit Frames' card has Off and On")
	Check(unitCard and #ns.PageSwitchKeys(unitCard.entry.open) == 3,
		"Cinematic > Interface: Unit Frames' card goes by its three tabs' switches")
	if unitCard and unitCard.control then
		local db = ns.GetDB()
		local was = {}
		for _, key in ipairs(KEYS) do was[key] = db[key] end
		local hudWas = db.handleFrames
		local function Keys()
			local list = {}
			for _, key in ipairs(KEYS) do list[#list + 1] = key .. "=" .. tostring(db[key] ~= false) end
			return table.concat(list, " ")
		end
		local choices = unitCard.control.choices
		local list = main.hubLists[uiTab]
		-- (Held: the HUD's frames switch off, Off picked and greyed, a click does nothing.)
		db.handleFrames = false
		for _, key in ipairs(KEYS) do db[key] = true end
		list.Refresh()
		choices[2]:GetScript("OnClick")(choices[2])
		Check(unitCard.control.entry.held and choices[1]:IsShown() and db.showInUnits == true,
			"Cinematic > Interface: Unit Frames held with the HUD's frames off, Off shown, a click no change")
		db.handleFrames = true
		db.showInHighlight = false -- (one off before: On must leave it off)
		list.Refresh()
		choices[1]:GetScript("OnClick")(choices[1])
		Check(db.showInUnits == false and db.showInPlayerCast == false and db.showInHighlight == false
			and db.handleFrames == true, "Cinematic > Interface: Unit Frames Off turns all three off, the HUD's left: " .. Keys())
		Check(unitCard.control.entry and not unitCard.control.entry.on and choices[1].label:GetText() == L["Off"],
			"Cinematic > Interface: Unit Frames' card painted Off")
		choices[2]:GetScript("OnClick")(choices[2])
		Check(db.showInUnits ~= false and db.showInPlayerCast ~= false and db.showInHighlight == false,
			"Cinematic > Interface: Unit Frames On puts back the two that were on, Highlight left off: " .. Keys())
		-- (None kept, Off then On from all off by their tabs: all three on.)
		for _, key in ipairs(KEYS) do db[key] = false end
		choices[2]:GetScript("OnClick")(choices[2])
		Check(db.showInUnits ~= false and db.showInPlayerCast ~= false and db.showInHighlight ~= false,
			"Cinematic > Interface: Unit Frames On with none kept turns all three on: " .. Keys())
		for _, key in ipairs(KEYS) do db[key] = was[key] end
		db.handleFrames = hudWas
		list.Refresh()
		if db.groupKept then db.groupKept[unitCard.entry.open] = nil end
	end
	-- A hub tab's right-click: all its pages off, then all on again.
	if visionsTab and main.hubFlip then
		local entries = Carded(main.hubLists[visionsTab])
		local was = AllOn(entries)
		local before = SwitchStates(entries)
		main.hubFlip(visionsTab)
		local off = SwitchStates(entries)
		main.hubFlip(visionsTab)
		Check(not off:find("=true", 1, true) and SwitchStates(entries) == before,
			"Cinematic > Visions tab: its right-click turns every Vision off, then on again: " .. off)
		PutBack(was)
	end
	-- Favorites: its tab only while you have one.
	Check(main.favTab ~= nil and main.favTab:IsShown() == (ns.HasFavorites and ns.HasFavorites() or false),
		"Cinematic page: the Favorites tab only with a favorite")
end

-- Style > General and Pages (2026-12-06, the user: "style in the new menu
-- layout is not great. its like a mile long", then "Tab next to General"):
-- General the preview and the theme strip, no cards; Pages the cards, two a
-- row, each Style page's Theme tick and Use General arrow on its card; the
-- top row General, Pages, Themes, the one shown lit.
do
	local styleCards = made.Style
	local canvas = ns.settingsCanvases["Style General"]
	local preview = ns.generalStylePreview
	Check(styleCards ~= nil and styleCards == ns.stylePagesCards and styleCards.columns == 2,
		"Style Pages: its cards two a row (" .. tostring(styleCards and styleCards.columns) .. ")")
	local labels = {}
	local tabs = canvas and canvas.content and canvas.content.pageTabs and canvas.content.pageTabs.frames or {}
	for _, tab in ipairs(tabs) do
		local text = tab.text or tab.label or tab.Text
		labels[#labels + 1] = tostring(text and text.GetText and text:GetText() or tab.GetText and tab:GetText())
	end
	-- (All Visions last, the look every Vision shares: Visions General's Style tab till
	-- 2026-12-11, the user's pick.)
	local want = { L["General"], L["Pages"], L["Themes"] }
	if ns.ModuleLoaded("visions") then want[#want + 1] = L["All Visions"] end
	Check(table.concat(labels, ",") == table.concat(want, ","),
		"Style General: its tabs " .. table.concat(labels, ","))
	-- (The stand-in's IsVisible is the frame's own: its part's frame asked.)
	local part = styleCards and styleCards:GetParent()
	ns.OpenOptions("Style General")
	Check(canvas and canvas:IsShown() and preview and preview:IsShown() and part and not part:IsShown(),
		"Style General: the preview, no cards")
	ns.OpenOptions("Style Pages")
	Check(canvas and canvas:IsShown() and part and part:IsShown() and preview
		and (not preview:IsShown() or ns.StylePreviewIsPopped(preview)), "Style Pages: the cards, no preview")
	-- (A tick on each card of a page with a theme part, those only; Cast
	-- Bars' and Names' cards among them.)
	local parts = { ["Unit Style"] = true, ["Raid Style"] = true, ["Action Style"] = true, ["Personal Style"] = true,
		["Tooltip Style"] = true, ["Nameplate Style"] = true, ["Name Style"] = true, ["Cast Bar Style"] = true,
		["Bubble Style"] = true, ["Visions Style"] = true, ["Damage Vision"] = true, ["Quest Talk Style"] = true,
		["Quest Item Style"] = true, ["Roll Style"] = true, ["Card Vision"] = true, ["Emote Vision"] = true,
		["Range Vision"] = true }
	local wrong, ticked = {}, {}
	for _, card in ipairs(styleCards and styleCards.cards or {}) do
		local open = card.entry.open
		if card.themeTick then ticked[#ticked + 1] = open end
		if (card.themeTick ~= nil) ~= (parts[open] == true and (ns.settingsCanvases[open] ~= nil or ns.IsHubPage(open))) then
			wrong[#wrong + 1] = open
		end
	end
	Check(#wrong == 0, "Style Pages: a Theme tick on each card of a theme part, those only: "
		.. (#wrong == 0 and table.concat(ticked, ",") or ("wrong " .. table.concat(wrong, ","))))
	-- (Every page the list under the preview had a Use General for, before
	-- 2026-12-06: its arrow on a card here, none lost to a page that's no icon.)
	local shared = { "Unit Style", "Raid Style", "Personal Style", "Tooltip Style", "Cast Bar Style", "Bubble Style",
		"Visions Style", "Damage Vision", "Quest Talk Style", "Quest Item Style", "Roll Style", "Card Vision",
		"Emote Vision" }
	local arrowed, lost = {}, {}
	for _, card in ipairs(styleCards and styleCards.cards or {}) do
		if card.useGeneral then arrowed[card.entry.open] = true end
	end
	for _, name in ipairs(shared) do
		if (ns.settingsCanvases[name] or ns.IsHubPage(name)) and not arrowed[name] then lost[#lost + 1] = name end
	end
	Check(#lost == 0, "Style Pages: a Use General arrow for each page with shared settings: "
		.. (#lost == 0 and "all" or ("missing " .. table.concat(lost, ","))))
	-- (Use General: shown while a page has its own font, a click puts it back.)
	local tooltipCard
	for _, card in ipairs(styleCards and styleCards.cards or {}) do
		if card.entry.open == "Tooltip Style" then tooltipCard = card end
	end
	local back = tooltipCard and tooltipCard.useGeneral
	Check(back ~= nil, "Style Pages: Tooltips' card has a Use General arrow")
	if back and canvas then
		local db = ns.GetDB()
		local was = db.tooltipFont
		db.tooltipFont = "Cinematic test font"
		canvas:Hide()
		ns.OpenOptions("Style Pages")
		Check(back:IsShown(), "Style Pages: its own font, the arrow shows")
		back:GetScript("OnClick")(back)
		Check(db.tooltipFont ~= "Cinematic test font" and not back:IsShown(), "Style Pages: a click puts it back, the arrow gone ("
			.. tostring(db.tooltipFont) .. ")")
		db.tooltipFont = was
		canvas:Hide()
	end
	-- (Hovered: its tip says what it follows.)
	if tooltipCard then
		local lines = {}
		local AddLine, SetText, Show = GameTooltip.AddLine, GameTooltip.SetText, GameTooltip.Show
		GameTooltip.SetText = function(_, text) lines[#lines + 1] = text end
		GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
		GameTooltip.Show = function() end
		tooltipCard:GetScript("OnEnter")(tooltipCard)
		GameTooltip.AddLine, GameTooltip.SetText, GameTooltip.Show = AddLine, SetText, Show
		tooltipCard:GetScript("OnLeave")(tooltipCard)
		local last = lines[#lines]
		Check(last == L["Follows General"] or last == L["From the theme"] or (last or ""):find(L["Its own:"], 1, true) ~= nil,
			"Style Pages: Tooltips' tip says what it follows: " .. table.concat(lines, " | "))
	end
	ns.OpenOptions("Style General")
end

-- Every band's General page.
local bandIds = {}
for id in pairs(ns.bandPages or {}) do bandIds[#bandIds + 1] = id end
table.sort(bandIds)
Check(#bandIds > 0, "band pages: " .. table.concat(bandIds, ", "))
for _, id in ipairs(bandIds) do
	local hub, band, sub = id:match("^([^/]+)/([^/]+)/?(.*)$")
	if sub == "" then sub = nil end
	ns.OpenOptions(id)
	local page = ns.settingsCanvases[id]
	Check(page and page.bandShown == id and page:IsShown(), id .. ": ns.OpenOptions opens it")
	-- (Camera/Cameras, 2026-12-18: Auto Cams' own page, its cards under the cameras.)
	local lists = page and rawget(page, "bandLists")
	local list = lists and lists[id] or (page and rawget(page, "cameraCards") and page.cameraCards() or nil)
	Check(list ~= nil and list ~= false and list:IsShown(), id .. ": its cards made and shown")
	-- (No Turn all off / on button: the user took it out 2026-12-06.)
	local turnAll = 0
	local function Walk(frame)
		for _, child in ipairs({ frame:GetChildren() }) do
			local text = child.GetText and child:GetText()
			if text == L["Turn all off"] or text == L["Turn all on"] then turnAll = turnAll + 1 end
			Walk(child)
		end
	end
	if page then Walk(page) end
	Check(turnAll == 0, ("%s: no Turn all button (%d)"):format(id, turnAll))
	if list then
		local entries = Carded(list)
		local want = Want(hub, function(state) return state.section == band and (not sub or state.sub == sub) end)
		Check(Names(entries) == Names(want) and #entries > 0, ("%s: a card for each of its pages: %s"):format(id, Names(entries)))
		Layout(id, list)
		DotsAsSwitches(id, hub, list)
		ChipsOpen(id, entries)
		-- (No Open » to itself; a sub's own heading is the page's title.)
		local selfLink = false
		for _, group in ipairs(list.groups) do selfLink = selfLink or group.band == id end
		Check(not selfLink, id .. ": no Open » to itself")
		-- (No heading saying the page's title again: qe792's shots, "Visions"
		-- under "Visions" on Style > Visions, "Combat" under "Combat".)
		local own, repeated = sub and L[sub] or ns.BandLabel(band), {}
		for _, group in ipairs(list.groups) do
			if group[1] == own then repeated[#repeated + 1] = tostring(group[1]) end
		end
		Check(#repeated == 0, ("%s: no heading repeats its title %s: %s"):format(id, own,
			#repeated == 0 and "none" or table.concat(repeated, ", ")))
	end
	-- Its top line: Cinematic > Visions > Combat (> a group in it, Style's).
	local path = table.concat(ns.TestHubPath(hub) or {}, " > ")
	local _, hubLabel = ns.HubCardPages(hub)
	local want = L["Cinematic"] .. " > " .. tostring(hubLabel) .. " > " .. ns.BandLabel(band) .. (sub and (" > " .. L[sub]) or "")
	Check(path == want, ("%s: its top line %s"):format(id, path))
	-- Its band's line opens it and stays lit (menu.MarkLine by menu.lineOf).
	local line = ns.TestLineFrame(id)
	if hub == "Style" then
		Check(line == nil, id .. ": no line (Style one short line)")
	else
		Check(line ~= nil and line.target == id, ("%s: its band's line opens it (%s)"):format(id, tostring(line and line.target)))
		Check(ns.TestLineOf(hub, id) == id, id .. ": its band's line lit while it shows")
		if line then
			ns.OpenOptions(hub == "Help" and "Help" or ns.HubIcons(hub)[1].name) -- (elsewhere first)
			-- (A moment later, as a line shows in game: the stand-in's clock stands
			-- still, so the page just asked by name (52bb78dd's menu.askedTile, kept
			-- for that moment only) read as asked now and won over the line's own.)
			local clock = GetTime
			GetTime = function() return clock() + 1 end
			line:GetScript("OnShow")(line)
			GetTime = clock
			Check(page.bandShown == id and page:IsShown(), id .. ": shown from its line")
			local onHide = line:GetScript("OnHide")
			if onHide then onHide(line) end
		end
	end
	-- Search finds it by its path.
	local _, _, results = ns.FindSetting(path:gsub("^" .. L["Cinematic"] .. " > ", ""), true)
	local found = false
	for _, result in ipairs(results or {}) do found = found or result.page.key == id end
	Check(found, id .. ": search finds it")
end
-- A band of one page has none, as it has no line ("Audio > Audio").
Check(not (ns.bandPages or {})["Atmosphere/Audio"], "Atmosphere/Audio: a band of one page, no page of its own")
for _, hub in ipairs({ "Visions", "UI Manager", "Help" }) do
	local count = {}
	for _, icon in ipairs(ns.HubIcons(hub)) do
		local band = icon.frame.band
		if band then count[band] = (count[band] or 0) + 1 end
	end
	for band, n in pairs(count) do
		Check((ns.bandPages[hub .. "/" .. band] ~= nil) == (n > 1), ("%s/%s: %d pages, a page of its own: %s"):format(hub,
			band, n, tostring(ns.bandPages[hub .. "/" .. band] ~= nil)))
	end
end
-- A General's heading links its band's page: Visions General's Combat.
Check(combatHead and combatHead.group.band == "Visions/Combat" and combatHead.band == "Visions/Combat" and combatHead.open == nil,
	"Visions General: Combat's heading is the link to Visions/Combat, no Open »")

print(("hubcards %s: %d fail"):format(client, failed))
print(failed == 0 and "ALL PASS" or "FAILED")
if failed > 0 then os.exit(1) end
-- luacheck: pop
