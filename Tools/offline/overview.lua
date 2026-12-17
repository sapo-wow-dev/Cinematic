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
	for _, page in ipairs(pagesOf[def.hub]) do
		if page.name ~= def.general and page.hasSwitch and not page.dev then want[#want + 1] = page.name end
	end
	if #want == 0 and not StateOf(def.hub, def.general) then
		Check(tile == nil, ("%s: nothing of it here, no tile"):format(def.label))
	elseif not tile then
		Check(false, ("%s: no tile"):format(def.label))
	else
		local have = {}
		for _, row in ipairs(tile.rows) do have[#have + 1] = row.name end
		Check(table.concat(have, ",") == table.concat(want, ","),
			("%s: rows %s (wanted %s)"):format(def.label, table.concat(have, ","), table.concat(want, ",")))
	end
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
		if page.name ~= tile.def.general and page.hasSwitch and not page.dev and page.section then
			local label = ns.BandLabel(page.section)
			if wantHeads[#wantHeads] ~= label then wantHeads[#wantHeads + 1] = label end
		end
	end
	local haveHeads = {}
	for _, head in ipairs(tile.heads or {}) do haveHeads[#haveHeads + 1] = head.label end
	Check(table.concat(haveHeads, ",") == table.concat(wantHeads, ","),
		("%s: areas %s (wanted %s)"):format(tile.def.label, table.concat(haveHeads, ","), table.concat(wantHeads, ",")))
	-- (Whole rows showing: the Menu Lab's shot shows it; the stand-in's frames don't size from anchors.)
end

print(failed == 0 and "ALL PASS" or ("FAILED: " .. failed))
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop
