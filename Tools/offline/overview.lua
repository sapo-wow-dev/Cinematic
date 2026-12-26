-- The Overview page (UI/OverviewPage.lua; Tools/menu-overview-design.md), offline:
--   python -I Tools/offline/run.py Tools/offline/overview.lua <forever|retail>
-- Checked: the page is the first line under Cinematic in the left list; its
-- body is made the first time it shows (not before); showing it saves no new
-- key; a tile's row for each page this client has (and none for one it
-- hasn't), its Off and On flip the page's own switch (ns.PageSwitchKey's key)
-- and nothing else; a row held by its hub's General switch does nothing and
-- says why; each heading's switch is the hub's General; "Open »" opens the hub
-- and a row's name its page; the CineMode switch is the banner's
-- (Cinematic_ToggleCineMode) and Start in CineMode is db.fadeUI; the Visions
-- line counts the Visions that are on. Says PASS or FAIL per check; exit 1 on any FAIL.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local lines = {} -- (the lines registered under Cinematic, in order)
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	local root = { name = "Cinematic" }
	rawset(_G, "Settings", {
		RegisterCanvasLayoutCategory = function(_, name) root.name = name return root end,
		RegisterCanvasLayoutSubcategory = function(parent, frame, name)
			local sub = { name = name, parent = parent, frame = frame, SetExpanded = function() end,
				IsExpanded = function() return false end }
			if parent == root then lines[#lines + 1] = name end
			return sub
		end,
		RegisterAddOnCategory = function() end,
		OpenToCategory = function() end,
	})
end)
local L = ns.L
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local function Click(button, ...) button:GetScript("OnClick")(button, ...) end
local function Keys(t)
	local list = {}
	for key in pairs(t) do list[#list + 1] = tostring(key) end
	table.sort(list)
	return table.concat(list, ",")
end

-- The left list has no Overview line; the Cinematic page's first tab is the Overview, its hub tabs hidden.
local function Has(list, name) for _, each in ipairs(list) do if each == name then return true end end end
Check(not Has(lines, L["Overview"]), ("no Overview line under Cinematic (%s)"):format(table.concat(lines, ",")))
local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
Check(main ~= nil, "the Cinematic page is there")
if not main then os.exit(1) end
-- (Made as the tab is first picked, not before.)
if ns.MakeLazyPages then ns.MakeLazyPages("the overview check") end
main:Show()
local before = Keys(ns.GetDB())
Check(main.hubSections and main.hubSections[1] and main.hubSections[1][1] == "Overview", "its first tab is the Overview")
local hidden = 0
for i, section in ipairs(main.hubSections or {}) do
	if i > 1 and section[1] ~= "Settings" then
		local button = main.tabButtonsOf and main.tabButtonsOf[i]
		if button and not button:IsShown() then hidden = hidden + 1 end
	end
end
Check(hidden == 5, ("the four hub tabs and Style are hidden (%d)"):format(hidden))
main.PickTab(1)
local canvas = main.hubLists[1]
Check(canvas ~= nil and canvas.overviewTiles ~= nil and #canvas.overviewTiles > 0, "its body is made as the tab is first picked")
canvas.overviewPaint() -- (as its OnShow paints it)
Check(before == Keys(ns.GetDB()), "showing it saves no new key")

local pagesOf = {}
for _, def in ipairs(ns.OVERVIEW_TILES) do pagesOf[def.hub] = ns.HubCardPages(def.hub) or {} end
local function StateOf(hub, name)
	for _, page in ipairs(pagesOf[hub]) do
		if page.name == name then return page end
	end
end

-- A row for each page of its list this client has, none for a page it hasn't.
local tileOf = {}
for _, tile in ipairs(canvas.overviewTiles) do tileOf[tile.def.hub] = tile end
for _, def in ipairs(ns.OVERVIEW_TILES) do
	local tile = tileOf[def.hub]
	local want = {}
	local hold = def.holdBand and StateOf(def.hub, def.general) and StateOf(def.hub, def.general).hasSwitch and def.holdBand
	for _, page in ipairs(pagesOf[def.hub]) do
		if page.name ~= def.general and page.hasSwitch and not page.dev
			and not (hold and page.section == hold) then
			want[#want + 1] = page.name
		end
	end
	-- (Camera: the General page is the heading's switch and dropdown, no row; its band's pages have none but
	-- the band's own switch, Auto Cams, a row by the band's id, last.)
	if hold then
		for id, band in pairs(ns.BAND_SWITCH) do
			if band.hub == def.hub then want[#want + 1] = id end
		end
	end
	if #want == 0 and not StateOf(def.hub, def.general) then
		Check(tile == nil, ("%s: nothing of it here, no tile"):format(def.label))
	elseif not tile then
		Check(false, ("%s: no tile"):format(def.label))
	else
		local have = {}
		-- (Not the Time of day twin of the Tint line: its own checks are in the Tint section's block.)
		for _, row in ipairs(tile.rows) do
			if not row.twin then have[#have + 1] = row.name end
		end
		Check(table.concat(have, ",") == table.concat(want, ","),
			("%s: rows %s (wanted %s)"):format(def.label, table.concat(have, ","), table.concat(want, ",")))
	end
end

-- Every row after a tile's first heading is tabbed in the same, one of no section too (Quick Cams and
-- Controls sat left of Shoulder Cam: the user, 2026-12-24); the Tint line, a section's own, is not.
for _, tile in ipairs(canvas.overviewTiles) do
	local headed, wrong = false, {}
	for _, row in ipairs(tile.rows) do
		headed = headed or row.head ~= nil
		if row.indent ~= (headed and not row.lead and 14 or 2) then wrong[#wrong + 1] = row.name .. "=" .. tostring(row.indent) end
	end
	Check(#tile.rows > 0 and #wrong == 0, ("%s: its rows line up under the headings (%s)"):format(tile.def.label,
		#wrong == 0 and "all" or table.concat(wrong, ", ")))
end

-- Off and On flip the page's own switch, nothing else changes.
local function Press(switch, on)
	-- (A pill or dot flips with its click; the CineMode band's Off | On picks a side.)
	if switch.buttons then Click(switch.buttons[on and 2 or 1]) elseif (switch.painted and true or false) ~= on then Click(switch) end
end
local function Snapshot()
	local copy = {}
	for key, value in pairs(ns.GetDB()) do copy[key] = value end
	return copy
end
local function Changed(a, b)
	local list = {}
	for key, value in pairs(b) do
		if a[key] ~= value then list[#list + 1] = key end
	end
	for key in pairs(a) do
		if b[key] == nil then list[#list + 1] = key end
	end
	table.sort(list)
	return list
end

-- The Interface tile's heading is HUD:hud's switch: turned on, its rows free.
local interface = tileOf["UI Manager"]
if interface and interface.general then
	local general = StateOf("UI Manager", "HUD:hud")
	Check(general ~= nil and interface.generalState ~= nil and interface.generalState.name == "HUD:hud",
		"Interface's heading holds the HUD page's switch (General)")
	if ns.PageSwitchOff("HUD:hud") then Press(interface.general, true) end
	Check(not ns.PageSwitchOff("HUD:hud"), "its On turns the General switch on")
	local row = interface.rows[1]
	if row and row.state then
		local was = ns.PageSwitchOff(row.name)
		Press(row.segment, was)
		Check(ns.PageSwitchOff(row.name) == not was, ("%s: %s flips its page's switch"):format(row.name, was and "On" or "Off"))
		Press(row.segment, not was)
		Check(ns.PageSwitchOff(row.name) == was, ("%s: and back"):format(row.name))
		-- Off with the General switch: held, nothing flips, a reason is given.
		Press(interface.general, false)
		local held = interface.rows[1]
		local snap = Snapshot()
		Press(held.segment, true)
		Press(held.segment, false)
		local changed = Changed(snap, Snapshot())
		Check(#changed == 0, ("%s held by General off: its buttons change nothing (%s)"):format(row.name, table.concat(changed, ",")))
		Check(held.segment.tip and held.segment.tip() ~= nil, "a held row says why")
		Press(interface.general, true)
	end
end

-- A free row (Atmosphere's Tint or the first of any tile) flips only its switch.
for _, tile in ipairs(canvas.overviewTiles) do
	local row = tile.rows[1]
	if row and row.state and not row.state.held and not row.state.fixed and tile.def.hub ~= "UI Manager" then
		local snap = Snapshot()
		local want = ns.PageSwitchOff(row.name) -- (off now: On wanted)
		Press(row.segment, want)
		local changed = Changed(snap, Snapshot())
		local key = ns.PageSwitchKey(row.name)
		local only = true
		for _, k in ipairs(changed) do if k ~= key then only = false end end
		Check(ns.PageSwitchOff(row.name) == not want and (not key or #changed >= 1) and only,
			("%s: its switch changes (%s), nothing else (%s)"):format(row.name, tostring(key), table.concat(changed, ",")))
		Press(row.segment, not want)
		break
	end
end

-- Open »: the hub; a row's name: its page.
local opened
local realOpen = ns.OpenOptions
ns.OpenOptions = function(page) opened = page end
for _, tile in ipairs(canvas.overviewTiles) do
	opened = nil
	Click(tile.open)
	Check(opened == tile.def.hub, ("%s: Its title opens %s (%s)"):format(tile.def.label, tile.def.hub, tostring(opened)))
	local row = tile.rows[1]
	if row then
		opened = nil
		Click(row.goes)
		Check(opened == row.name, ("%s: its name opens %s (%s)"):format(row.name, row.name, tostring(opened)))
	end
end
ns.OpenOptions = realOpen

-- The CineMode card.
local cine = canvas.overviewCine
local toggled = 0
local cineOn = ns.IsCineModeOn()
Cinematic_ToggleCineMode = function() toggled = toggled + 1 end
Press(cine.switch, not cineOn)
Check(toggled == 1, ("the CineMode switch is the banner's: one toggle (%d) to turn it %s"):format(toggled, cineOn and "off" or "on"))
Press(cine.switch, cineOn)
Check(toggled == 1, "pressing the state it is in does nothing")
local db = ns.GetDB()
local startWas = db.fadeUI and true or false
local snap = Snapshot()
Press(cine.start, not startWas)
local changed = Changed(snap, Snapshot())
Check(table.concat(changed, ",") == "fadeUI" and (db.fadeUI and true or false) == not startWas,
	("Start in CineMode is db.fadeUI, nothing else (%s)"):format(table.concat(changed, ",")))
Press(cine.start, startWas)
Check((db.fadeUI and true or false) == startWas, "and back")
local fadingOpened
ns.OpenCineModeSettings = function() fadingOpened = true end
Click(cine.fading)
Check(fadingOpened, "the Fading link opens the Settings tab's CineMode settings")

-- Each section: its rows in a scrolling list, its areas as headings. (No count, no Open link: the title is the link.)
for _, tile in ipairs(canvas.overviewTiles) do
	local last = tile.rows[#tile.rows]
	-- (Every row is in the section's scrolling list, seven showing, scrolled a whole row at a time.)
	Check(tile.list ~= nil and (not last or last.frame:GetParent() == tile.child),
		("%s: all %d rows are in its scrolling list"):format(tile.def.label, #tile.rows))
	-- A heading for each area of the hub, in the left list's order and names, its rows under it.
	local wantHeads = {}
	for _, page in ipairs(ns.HubCardPages(tile.def.hub) or {}) do
		if page.name ~= tile.def.general and page.hasSwitch and not page.dev and page.section
			and not (tile.def.holdBand and tile.generalState and page.section == tile.def.holdBand
				and not ns.BAND_SWITCH[page.name]) then
			local label = ns.BandLabel(page.section)
			if wantHeads[#wantHeads] ~= label then wantHeads[#wantHeads + 1] = label end
		end
	end
	for _, band in pairs(ns.BAND_SWITCH) do -- (the band's own switch row: under its band's heading)
		if band.hub == tile.def.hub and tile.generalState then wantHeads[#wantHeads + 1] = ns.BandLabel(band.band) end
	end
	local haveHeads = {}
	for _, head in ipairs(tile.heads or {}) do haveHeads[#haveHeads + 1] = head.label end
	Check(table.concat(haveHeads, ",") == table.concat(wantHeads, ","),
		("%s: areas %s (wanted %s)"):format(tile.def.label, table.concat(haveHeads, ","), table.concat(wantHeads, ",")))
	-- (Whole rows showing: the Menu Lab's shot shows it; the stand-in's frames don't size from anchors.)
end

-- B86 (2026-12-17): a page that can work outside CineMode has the rounded dropdown (Off / CineMode / Always)
-- on its row (or, for a hub's General page, its heading), in place of the pill, and a pick writes what the hub
-- cards' buttons wrote: Always its outsideCine<..> ticks true, CineMode false (page on), Off the page's switch
-- off. A page on its hub's switch (fixed) has no Off. Rows with no such choice keep the pill.
do
	local withDrop, plain, picked = 0, 0, 0
	local function Menu() return canvas.overviewMenu() end
	local function MenuItem(i) return Menu().items[i] end
	local function TicksAre(ticks, want)
		for _, tick in ipairs(ticks) do if (ns.GetDB()[tick] == true) ~= want then return false end end
		return true
	end
	local function Through(row, state, ticks)
		withDrop = withDrop + 1
		Check(row.drop ~= nil and row.drop:IsShown() and not row.segment:IsShown(),
			("%s: the dropdown shows, not the pill"):format(row.name))
		local snap = Snapshot()
		local wasOff = ns.PageSwitchOff(row.name)
		Click(row.drop) -- (opens the menu under it)
		Check(Menu() ~= nil and Menu():IsShown() and Menu().row == row, ("%s: a click opens the menu"):format(row.name))
		Check(state.fixed or MenuItem(1):IsShown(), ("%s: Off is in the menu"):format(row.name))
		Check(not state.fixed or not MenuItem(1):IsShown(), ("%s: on its hub's switch, no Off in the menu"):format(row.name))
		if not ticks.cineOnly then
			Click(MenuItem(3))
			Check(TicksAre(ticks, true) and not Menu():IsShown(),
				("%s: Always sets %s, menu closed"):format(row.name, table.concat(ticks, "+")))
			Check(row.drop.pick == 3, ("%s: the dropdown reads Always"):format(row.name))
			Click(row.drop)
		end
		Click(MenuItem(2))
		Check(TicksAre(ticks, false), ("%s: CineMode unticks them"):format(row.name))
		Check(row.drop.pick == 2, ("%s: the dropdown reads CineMode"):format(row.name))
		if not state.fixed then
			Click(row.drop)
			Click(MenuItem(1))
			Check(ns.PageSwitchOff(row.name) and row.drop.pick == 1, ("%s: Off turns the page off"):format(row.name))
		end
		picked = picked + 1
		-- (Put back as it was: the keys it wrote, and its switch.)
		for key, value in pairs(snap) do ns.GetDB()[key] = value end
		for _, key in ipairs(Changed(snap, Snapshot())) do ns.GetDB()[key] = nil end
		if ns.PageSwitchOff(row.name) ~= wasOff then ns.FlipPageSwitch(row.name) end
		canvas.overviewPaint()
	end
	for _, tile in ipairs(canvas.overviewTiles) do
		local gRow = tile.generalRow
		local gTicks = gRow and tile.generalState and ns.OverviewTicksOf(gRow.name)
		if gTicks and not tile.generalState.held then Through(gRow, tile.generalState, gTicks) end
		for _, row in ipairs(tile.rows) do
			local ticks = row.state and ns.OverviewTicksOf(row.name)
			if (row.name == "Nameplates" or row.name == "Tint" or row.name == "Letterbox" or row.name == "Audio"
					or (tile.def.hub == "Visions" and row.name:find(" Vision$")))
				and row.state then
				Check(row.drop == nil and row.segment:IsShown(), row.name .. ": a plain on/off pill, no dropdown")
			end
			if row.state and not ticks then
				plain = plain + 1
				Check(row.drop == nil or not row.drop:IsShown(), ("%s: no outside-CineMode choice, no dropdown"):format(row.name))
			elseif ticks and not row.state.held then
				Through(row, row.state, ticks)
			end
		end
	end
	-- (Atmosphere's header is the one Always there: its ticks are all five of the hub's, and Through above
	-- proved Always sets and CineMode clears every one.)
	local effects = ns.OverviewTicksOf("Effects")
	local want = { outsideCineVignette = true, outsideCineWeather = true, outsideCineTint = true,
		outsideCineLetterbox = true, outsideCineMusic = true }
	local got = 0
	for _, tick in ipairs(effects or {}) do if want[tick] then got = got + 1 end end
	Check(effects ~= nil and #effects == 5 and got == 5, "Atmosphere's header dropdown holds all five outside-CineMode ticks")
	local visions = ns.OverviewTicksOf("Visions General") -- (2026-12-18, the user: the header holds all its ticks, its rows plain pills; Range and Craft Vision's too, 2026-12-25)
	Check(visions ~= nil and #visions == 12, "Visions' header dropdown holds all twelve outside-CineMode ticks")
	Check(withDrop >= 3,("%d rows and headings have the dropdown (the pages with Allow outside CineMode)"):format(withDrop))
	Check(plain >= 1, ("%d rows keep the pill"):format(plain))
	Check(picked == withDrop, "every dropdown was picked through")

	-- Interface's heading is the dropdown too, but Off and CineMode only (2026-12-18, the user: "like the others
	-- except no always options"; its Always would keep every part shown through CineMode). It writes no ticks;
	-- Through above ran it (Off, CineMode, no Always item). Its rows stay pills.
	local hudTicks = ns.OverviewTicksOf("HUD:hud")
	Check(hudTicks ~= nil and hudTicks.cineOnly and #hudTicks == 0, "Interface's heading has the two-choice (Off, CineMode) dropdown, no ticks")
	local hud = tileOf["UI Manager"]
	Check(hud and hud.generalRow and hud.generalRow.drop ~= nil and hud.generalRow.drop:IsShown()
		and not hud.generalRow.segment:IsShown(), "Interface's heading shows the dropdown, not the pill")
	if hud and hud.generalRow and hud.generalRow.drop then
		Click(hud.generalRow.drop)
		local menu = canvas.overviewMenu()
		Check(menu:IsShown() and menu.items[1]:IsShown() and menu.items[2]:IsShown() and not menu.items[3]:IsShown(),
			"Interface's menu has Off and CineMode, no Always")
		Click(menu.items[2])
	end
	for _, row in ipairs(hud and hud.rows or {}) do
		Check(row.drop == nil or not row.drop:IsShown(), ("Interface: %s stays a plain pill"):format(row.name))
	end
end

-- Camera's heading (2026-12-18, the user: one switch for all cameras, in or out of CineMode): Enable Cameras,
-- the Cameras page's switch, is the heading's pill and Off / CineMode / Always dropdown; no Auto Cams row, no
-- Scenes / Triggers / Scripts rows. It writes cameraModes and outsideCineCameras, and the cameras it holds
-- (Shoulder, Skyriding) go off with it or with CineMode.
do
	local camera = tileOf["Camera"]
	if camera then
		for _, each in ipairs(camera.rows) do
			Check(each.name ~= "Scenes" and each.name ~= "Triggers" and each.name ~= "Camera Scripts" and each.name ~= "Cameras" and each.name ~= "My Shots",
				("Camera: no %s row (the heading holds them)"):format(each.name))
		end
		local gRow = camera.generalRow
		Check(camera.general ~= nil and gRow ~= nil and gRow.drop ~= nil, "Camera: the heading has the switch and the dropdown")
		if gRow and gRow.drop then
			local db = ns.GetDB()
			local save = { db.outsideCineCameras, db.shoulderCam, db.skyrideCam }
			local wasOff = ns.PageSwitchOff("Cameras")
			if wasOff then ns.FlipPageSwitch("Cameras") end
			db.outsideCineCameras = true
			canvas.overviewPaint()
			Check(gRow.drop:IsShown() and gRow.drop.pick == 3, "Camera heading: reads Always")
			db.outsideCineCameras = false
			canvas.overviewPaint()
			Check(gRow.drop.pick == 2, "Camera heading: reads CineMode with the master tick off")
			ns.FlipPageSwitch("Cameras")
			canvas.overviewPaint()
			Check(gRow.drop.pick == 1, "Camera heading: reads Off with Enable Cameras off")
			for _, name in ipairs({ "Shoulder Cam", "Skyriding Cam" }) do
				local held
				for _, page in ipairs(ns.HubCardPages("Camera") or {}) do
					if page.name == name then held = page.held and true or false end
				end
				if held ~= nil then
					Check(held, ("Camera: %s is held off while Enable Cameras is off"):format(name))
				end
			end
			if not wasOff then ns.FlipPageSwitch("Cameras") end
			db.outsideCineCameras = save[1]
			canvas.overviewPaint()
		end
	end
end

-- Auto Cams (2026-12-18, the user: a switch on the Auto Cams page, the Overview's Automatic Cameras row the
-- same one): one key, cameraAuto, a plain pill; off, the Scenes, Triggers, Scripts and My Shots pages read
-- off (ns.Setting, ns.AutoPageOff), not their own keys written; held with Enable Cameras off; Shoulder and
-- Skyriding Cam keep their own, and are plain pills on the card, not dropdowns.
do
	local camera = tileOf["Camera"]
	local id
	for each, band in pairs(ns.BAND_SWITCH) do if band.hub == "Camera" then id = each end end
	if camera and id then
		local db = ns.GetDB()
		local row
		for _, each in ipairs(camera.rows) do
			if each.name == id then row = each end
			if each.name == "Shoulder Cam" or each.name == "Skyriding Cam" then
				Check(each.drop == nil or not each.drop:IsShown(), ("Camera: %s is a plain pill"):format(each.name))
			end
		end
		Check(row ~= nil and row.head ~= nil and row.head.label == ns.BandLabel("Cameras"), "Auto Cams: a row under the Auto Cams heading")
		Check(row ~= nil and (row.drop == nil or not row.drop:IsShown()), "Auto Cams: a plain pill, no dropdown")
		Check(row ~= nil and camera.rows[#camera.rows] == row, "Auto Cams: the last row, under Special Cams")
		Check(ns.OVERVIEW_DEMOS and ns.OVERVIEW_DEMOS[id] == "camera", "Auto Cams: its demo is the welcome window's camera demo")
		if row then
			local keys = { "cameraModes", "cameraAuto", "cameraScenes", "cameraTriggers", "cameraScriptsPage", "cameraShots",
				"shoulderCam", "skyrideCam", "outsideCineCameras", "outsideCineShoulder", "outsideCineSkyride" }
			local save = {}
			for _, key in ipairs(keys) do save[key] = db[key] end
			db.cameraModes, db.cameraAuto = true, true
			for _, key in ipairs({ "cameraScenes", "cameraTriggers", "cameraScriptsPage", "cameraShots", "shoulderCam" }) do db[key] = true end
			canvas.overviewPaint()
			Check(row.state and row.state.on and not row.state.held, "Auto Cams: reads on")
			for _, key in ipairs({ "cameraScenes", "cameraTriggers", "cameraScriptsPage", "cameraShots" }) do
				Check(ns.Setting(key) == true and not ns.AutoPageOff(key), ("Auto Cams on: %s works"):format(key))
			end
			local before = {}
			for _, key in ipairs(keys) do before[key] = db[key] end
			Press(row.segment, false)
			canvas.overviewPaint()
			Check(db.cameraAuto == false, "Auto Cams: the pill off writes cameraAuto")
			for _, key in ipairs({ "cameraScenes", "cameraTriggers", "cameraScriptsPage", "cameraShots" }) do
				Check(ns.Setting(key) == false and ns.AutoPageOff(key), ("Auto Cams off: %s is held off"):format(key))
				Check(db[key] == true, ("Auto Cams off: %s's own key not written"):format(key))
			end
			for _, key in ipairs(keys) do
				if key ~= "cameraAuto" then Check(db[key] == before[key], ("Auto Cams off: %s unchanged"):format(key)) end
			end
			-- (Cameras start on CineMode since 2026-12-18; this check is about Auto Cams, so outside CineMode too.)
			local heldWas = db.outsideCineCameras
			db.outsideCineCameras = true
			Check(ns.Setting("shoulderCam") == true, "Auto Cams off: Shoulder Cam keeps working")
			db.outsideCineCameras = heldWas
			Press(row.segment, true)
			canvas.overviewPaint()
			Check(db.cameraAuto == true and ns.Setting("cameraScenes") == true, "Auto Cams: the pill on turns the pages back")
			db.cameraModes = false
			canvas.overviewPaint()
			Check(row.state.held and not row.state.on, "Auto Cams: held while Enable Cameras is off")
			ns.FlipBandSwitch(id)
			Check(db.cameraAuto == true, "Auto Cams: no flip while held")
			for _, key in ipairs(keys) do db[key] = save[key] end
			canvas.overviewPaint()
		end
	end
end

-- The demo eyes (2026-12-18, the user: "could we add the demo eyes to our menu"; Tools/overview-eyes-plan.md,
-- Tools/screen-effects-demo-plan.md): a row whose page has a demo (ns.OVERVIEW_DEMOS) the client has gets the
-- eye, before its icon; the rest none. A click plays the demo with the Settings window (the row's top-level
-- parent) faded, a notice up with Stop; Stop, the page hiding and the demo's end clear it; a blocked eye
-- plays nothing and says why; no setting changes. The Screen Effects row's demo is the vignette alone.

-- Atmosphere's Tint section (2026-12-18, the user: Time of day, Zones and Color tint under one Tint): the tint's
-- own page is the section's line, labelled Tint, with the Show in dropdown, not indented and no heading over it;
-- Zones and Color tint follow it indented, under no heading of their own; Letterbox starts the Visuals heading.
do
	local atmo
	for _, tile in ipairs(canvas.overviewTiles) do
		if tile.def.hub == "Atmosphere" then atmo = tile end
	end
	Check(atmo ~= nil, "tint section: the Atmosphere tile is there")
	local order, at, twin = {}, {}, nil
	for i, row in ipairs(atmo and atmo.rows or {}) do
		order[i] = row.twin and "Tint(Time of day)" or row.name
		if row.twin then twin = row else at[row.name] = row end
	end
	-- (Time of day: the same page again as a row under the Tint line, 2026-12-18, "where is time of day?":
	-- indented like Zones, its pill the page's switch, no dropdown, no demo eye.)
	Check(twin and twin.name == "Tint" and twin.label == L["Time of day"] and twin.head and twin.head.noHead,
		"tint section: a Time of day row for the same page, indented under Tint")
	Check(twin and twin.drop == nil and twin.eye == nil and twin.segment:IsShown(), "tint section: the Time of day row has a plain pill: no dropdown, no demo eye")
	local lead = at["Tint"]
	Check(lead and lead.lead and lead.label == L["Tint"] and lead.head == nil, "tint section: page Tint is the section's line, labelled Tint, no heading")
	Check(lead and lead.drop == nil and not lead.dropOn and lead.segment:IsShown(),
		"tint section: its line is a plain pill (the Atmosphere header's dropdown is the one Always)")
	Check(order[1] == "Tint" and order[2] == "Tint(Time of day)" and order[3] == "Tint Zones" and order[4] == "Tint Style",
		"tint section: Tint, Time of day, Zones, Color tint come first, in that order (" .. table.concat(order, ",") .. ")")
	for _, name in ipairs({ "Tint Zones", "Tint Style" }) do
		local row = at[name]
		Check(row and row.head and row.head.noHead and row.head.section == "Tint", "tint section: " .. name .. " is under the Tint section, no heading drawn")
		Check(row and row.head and not row.head.frame:IsShown(), "tint section: " .. name .. "'s heading frame stays hidden")
	end
	Check(at["Letterbox"] and at["Letterbox"].head and not at["Letterbox"].head.noHead and at["Letterbox"].head.section == "Visuals",
		"tint section: Letterbox is under the Visuals heading")
	local visualsAfter = true
	for i = 5, #order do
		local row = at[order[i]]
		if row.head and row.head.section == "Tint" then visualsAfter = false end
	end
	Check(visualsAfter, "tint section: no other page is in it")
end

do
	local demoOf = ns.OVERVIEW_DEMOS
	local wanted, have, wrong = 0, 0, {}
	local rowOf = {}
	for _, tile in ipairs(canvas.overviewTiles) do
		for _, row in ipairs(tile.rows) do
			if not row.twin then rowOf[row.name] = row end
			local demo = not row.twin and demoOf[row.name] or nil
			local want = demo ~= nil and ns.ShowMeAvailable(demo)
			if want then wanted = wanted + 1 end
			if row.eye then have = have + 1 end
			if (row.eye ~= nil) ~= (want and true or false) then wrong[#wrong + 1] = row.name end
		end
	end
	Check(#wrong == 0 and have >= 8, ("eyes: %d rows have one, exactly the rows with a demo here (%d); wrong: %s"):format(have, wanted, table.concat(wrong, ",")))
	-- (2026-12-18, the user: a demo for each Combat row like the Unit Frames one: the same Mouseover demo,
	-- each row's own groups by preset; Party & Raid's has a party of its own when you have none.)
	for page, demo in pairs({ ["HUD:prd"] = "mouseoverPrd", ["HUD:party"] = "mouseoverParty",
		["Gamepad"] = "mouseoverGamepad", ["HUD:buffs"] = "mouseoverBuffs" }) do
		local row = rowOf[page]
		if row then
			Check(row.eye and row.eye.demo == demo, "eyes: " .. page .. "'s plays " .. demo)
		end
	end
	Check(rowOf["Screen Effects"] and rowOf["Screen Effects"].eye and rowOf["Screen Effects"].eye.demo == "screenEffects",
		"eyes: the Screen Effects row's eye plays the vignette demo")
	Check(rowOf["Tint"] and rowOf["Tint"].eye and rowOf["Tint"].eye.demo == "tint", "eyes: Tint's plays the tint demo")
	-- (2026-12-18, the user: the Unit Frames eye showed the action bars: its own demo with the Player and
	-- Target groups; the Action Bars row has the old one, the Action bars group.)
	Check(rowOf["HUD:units"] and rowOf["HUD:units"].eye and rowOf["HUD:units"].eye.demo == "mouseoverUnits",
		"eyes: Unit Frames' plays the demo with your unit frames' groups")
	Check(rowOf["HUD:bars"] and rowOf["HUD:bars"].eye and rowOf["HUD:bars"].eye.demo == "mouseover",
		"eyes: Action Bars' plays the Mouseover demo, the Action bars group")
	do
		local seen = {}
		for _, group in ipairs(ns.HOVER_GROUPS_DEFAULT) do seen[group.preset] = group end
		Check(seen.player and seen.target and seen.bars and #seen.player.members > 0 and #seen.target.members > 0,
			"eyes: the default groups the two demos pick by preset (bars, player, target) are there with members")
		for _, preset in ipairs({ "prd", "party", "raid", "gamepad", "buffs" }) do
			Check(seen[preset] and #seen[preset].members > 0, "eyes: the default " .. preset .. " group the Combat demos pick is there with members")
		end
	end
	-- (Before the icon, a place kept on every row: the room is the eye's size or more. The stand-in's
	-- frames have no positions: the Menu Lab's shots and its layout check read where they sit.)
	local eyeBox = ns.OVERVIEW_EYE
	Check(eyeBox ~= nil and eyeBox.slot == nil and eyeBox.size == 18,
		"eyes: no room kept before the icon (the eye takes the icon's place, 18 like it)")
	-- Hover (2026-12-18, the user: the eye replaces the icon while the mouse is on the row): hidden at rest,
	-- shown in the icon's place on the row or the eye, back to the icon on leaving; a running demo keeps it.
	do
		local over -- (the frame the mouse is on: the stand-in's IsMouseOver)
		local function Mouse(frame) over = frame end
		local tintRow, plainRow = rowOf["Tint"], nil
		for _, tile in ipairs(canvas.overviewTiles) do
			for _, row in ipairs(tile.rows) do
				if not row.eye and not plainRow then plainRow = row end
			end
		end
		for _, row in ipairs({ tintRow, rowOf["Screen Effects"] }) do
			rawset(row.eye, "IsMouseOver", function(self) return over == self end)
			rawset(row.goes, "IsMouseOver", function(self) return over == self end)
		end
		local eye, goes, icon = tintRow.eye, tintRow.goes, tintRow.icon
		Mouse(nil)
		tintRow.Sync()
		Check(not eye:IsShown() and icon:IsShown(), "eyes: at rest the icon shows, the eye is hidden")
		Mouse(goes)
		goes:GetScript("OnEnter")(goes)
		Check(eye:IsShown() and not icon:IsShown(), "eyes: the mouse on the row: the eye shows, the icon is hidden")
		-- onto the eye: the button's leave fires first; the eye must stay
		Mouse(eye)
		goes:GetScript("OnLeave")(goes)
		eye:GetScript("OnEnter")(eye)
		Check(eye:IsShown() and not icon:IsShown(), "eyes: the mouse going from the row onto the eye does not flicker")
		-- and back
		Mouse(goes)
		eye:GetScript("OnLeave")(eye)
		Check(eye:IsShown() and not icon:IsShown(), "eyes: the mouse going from the eye back onto the row keeps the eye")
		Mouse(nil)
		goes:GetScript("OnLeave")(goes)
		Check(not eye:IsShown() and icon:IsShown(), "eyes: the mouse leaving: the icon is back, the eye hidden")
		-- a click on the row's name still opens its page, not the demo
		local opened
		local realOpen = ns.OpenOptions
		ns.OpenOptions = function(name) opened = name end
		Click(goes)
		ns.OpenOptions = realOpen
		Check(opened == "Tint", "eyes: a click on the row opens its page (" .. tostring(opened) .. ")")
		-- a running demo keeps the eye with the mouse away; the icon is back when it ends
		local realRunning = ns.ShowMeRunning
		ns.ShowMeRunning = function(key) if key == "tint" then return true end return realRunning(key) end
		tintRow.Sync()
		Check(eye:IsShown() and not icon:IsShown(), "eyes: a demo playing keeps its row's eye with the mouse away")
		ns.ShowMeRunning = realRunning
		tintRow.Sync()
		Check(not eye:IsShown() and icon:IsShown(), "eyes: the demo ending brings the icon back")
		-- a row with no demo never swaps
		Check(plainRow ~= nil and plainRow.eye == nil and plainRow.Sync == nil and plainRow.icon:IsShown(),
			"eyes: a row with no demo has no eye and keeps its icon")
	end
	-- A click: ns.ShowMe(demo, the window faded, forced, no length, every demo fades).
	local realShowMe, realBlocked = ns.ShowMe, ns.ShowMeBlocked
	local last
	ns.ShowMe = function(...) last = { ... } return realShowMe(...) end
	local tint = rowOf["Tint"].eye
	ns.ShowMeBlocked = function(key, force) if key == "tint" then return "a reason" end return realBlocked(key, force) end
	tint:Update()
	last = nil
	Click(tint)
	Check(last == nil and tint.blocked == "a reason", "eyes: a blocked eye plays nothing and holds its reason")
	ns.ShowMeBlocked = realBlocked

	local db2 = ns.db
	local keep = { vignette = db2.vignette, vignetteStrength = db2.vignetteStrength, screenEffectsPage = db2.screenEffectsPage,
		visualEffects = db2.visualEffects }
	local function Restore() for key, value in pairs(keep) do db2[key] = value end end
	local screen = rowOf["Screen Effects"].eye
	-- Blocked, with why: the page off, the vignette off, its strength 0 (the Preview button's own rule).
	db2.screenEffectsPage, db2.visualEffects, db2.vignette, db2.vignetteStrength = false, true, true, 50
	Check(realBlocked("screenEffects", true) ~= nil, "eyes: vignette demo blocked while the Screen Effects page is off")
	db2.screenEffectsPage, db2.vignette = true, false
	-- (2026-12-18, ShowMe.lua: the demo draws the vignette even when it is off or at strength 0, so
	-- only the page's switch blocks it.)
	Check(realBlocked("screenEffects", true) == nil, "eyes: vignette demo free while the vignette is off")
	db2.vignette, db2.vignetteStrength = true, 0
	Check(realBlocked("screenEffects", true) == nil, "eyes: vignette demo free at strength 0")
	db2.vignetteStrength = 50
	Check(realBlocked("screenEffects", true) == nil, "eyes: vignette demo free with the page and vignette on")

	-- Played: the vignette preview shows, the window is the faded one, the notice says what plays.
	screen:Update()
	local snap = Snapshot()
	last = nil
	-- (A frame in the window with a GetBackdropColor but no GetBackdrop, as the game's own settings window
	-- has: fading the window walked it and called nil, qd039 in game 2026-12-18.)
	do
		local top = rowOf["Screen Effects"].frame
		while top:GetParent() and top:GetParent() ~= UIParent do top = top:GetParent() end
		local odd = CreateFrame("Frame", nil, top)
		rawset(odd, "GetBackdropColor", function() return 0, 0, 0, 1 end)
		rawset(odd, "GetBackdrop", false)
	end
	Click(screen)
	local faded = last and last[2]
	Check(last and last[1] == "screenEffects" and last[3] == true and last[5] == true,
		"eyes: a click is ns.ShowMe(demo, window, forced, nil, fade every demo)")
	local top = faded
	while top and top:GetParent() and top:GetParent() ~= UIParent do top = top:GetParent() end
	local up, inside = faded ~= nil, false
	local parent = rowOf["Screen Effects"].frame
	while parent do
		if parent == faded then inside = true end
		parent = parent:GetParent()
	end
	Check(up and inside and faded == top, "eyes: the frame faded is the row's top-level window")
	Check(ns.ShowMeRunning("screenEffects") and ns.EffectPreviewing("vignette"), "eyes: the vignette demo plays (the page's Preview)")
	local notice = ns.DemoNotice()
	Check(notice ~= nil and notice:IsShown() and notice.title:GetText():find("Vignette", 1, true) ~= nil,
		"eyes: the notice is up, naming Vignette")
	Check(screen.running == true, "eyes: its eye shows it plays")
	Click(notice.stop)
	Check(not ns.ShowMeRunning("screenEffects") and not ns.EffectPreviewing("vignette") and not notice:IsShown(),
		"eyes: Stop ends it, the preview and the notice")
	local changed = Changed(snap, Snapshot())
	Check(#changed == 0, ("eyes: playing and stopping it changes no setting (%s)"):format(table.concat(changed, ",")))
	-- The page hiding ends a demo it started (the faded window comes back).
	Click(screen)
	Check(ns.ShowMeRunning("screenEffects"), "eyes: played again")
	canvas:GetScript("OnHide")(canvas) -- (the stand-in's Hide runs no OnHide)
	Check(not ns.ShowMeRunning("screenEffects") and not ns.EffectPreviewing("vignette"), "eyes: the Overview hiding ends its demo")
	-- Another Overview demo's own line and name from the welcome window's lists.
	local label, line = ns.DemoInfo("tint")
	Check(label == L["Tint"] and line and line ~= "", "eyes: the notice's name and line for Tint come from the welcome window's")
	ns.ShowMe = realShowMe
	Restore()
end

print(failed == 0 and "ALL PASS" or ("FAILED: " .. failed))
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop
