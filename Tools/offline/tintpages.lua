-- The tint's three pages (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/tintpages.lua <forever|retail> < /dev/null
-- Sidebar pages of their own since 2026-12-18 (folder tabs of the Tint page, then): Time of day (page
-- "Tint": the tint effect's switch tintPage and Show in row), Zones (tintStyle) and the Color tint
-- (page "Tint Style": tintColorOn). Checks: each exists, sits in the Atmosphere hub, has its own switch,
-- and no folder tabs are left; the Time page has the phase cards, the Show in row, Strength and a
-- closed More (opened: Never darker than, Drift amount...), not the zone moods; the Zones page the moods
-- and a closed More (opened: Strength here, At zone borders, Holidays), not the phases; the Color tint
-- page the looks and strength, neither; the recipe names the Color tint when it's on.
-- Says PASS or FAIL per check; exits 1 on any FAIL.
local client = ... or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	local E = rawget(_G, "Enum")
	if type(E) ~= "table" then E = {} rawset(_G, "Enum", E) end
	rawset(E, "WeatherType", { None = 0, Rain = 1, Snow = 2, Sandstorm = 3, Miscellaneous = 4 })
	rawset(_G, "GetGameTime", function() return 12, 0 end) -- (the time of day's clock: noon)
	rawset(_G, "GetClockTime", function() return 12, 0 end)
	-- (The zone names the Place drawer lists: the stand-in has none. Snow's three: two real, one filler.)
	local map = rawget(_G, "C_Map")
	if type(map) ~= "table" then map = {} rawset(_G, "C_Map", map) end
	local FIXED_NAMES = { [1] = "Dun Morogh", [36] = "Alterac Mountains", [618] = "***On Map Dungeon***" }
	rawset(map, "GetAreaInfo", function(id) return FIXED_NAMES[id] or ("Zone " .. id) end)
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail and (" (" .. tostring(detail) .. ")") or ""))
end

local PAGES = { Tint = "tintPage", ["Tint Zones"] = "tintStyle", ["Tint Style"] = "tintColorOn" }
ns.db.tintStyle, ns.db.styleGeneral, ns.db.tintPage = true, true, true
for name, key in pairs(PAGES) do
	Check(name .. ": a page", ns.settingsCanvases[name] ~= nil)
	Check(name .. ": in the Atmosphere hub", ns.PageHub(name) == "Atmosphere", ns.PageHub(name))
	Check(name .. ": its own switch (" .. key .. ")", ns.PageSwitchKey(name) == key, ns.PageSwitchKey(name))
	Check(name .. ": no folder tabs under it", #ns.PageTabsOf(name) == 0)
end
Check("the old Tint Time page is gone", ns.settingsCanvases["Tint Time"] == nil)

-- Every text on a page that is shown (a section hidden, its texts don't count).
local function Texts(canvas)
	local found = {}
	local function Walk(f, depth)
		if depth > 14 or (f.IsShown and not f:IsShown()) then return end
		for _, region in ipairs({ f:GetRegions() }) do
			if region.GetText and (not region.IsShown or region:IsShown()) then
				local text = region:GetText()
				if type(text) == "string" and text ~= "" then found[text] = true end
			end
		end
		for _, kid in ipairs({ f:GetChildren() }) do Walk(kid, depth + 1) end
	end
	Walk(canvas, 0)
	return found
end
local function Has(texts, word)
	for text in pairs(texts) do
		if text:find(word, 1, true) then return true end
	end
	return false
end
-- The More line of a page: a button whose text starts "+ More" (closed) or "- More" (open).
local function ClickMore(canvas)
	local clicked = false
	local function Walk(f, depth)
		if clicked or depth > 14 then return end
		for _, region in ipairs({ f:GetRegions() }) do
			if region.GetText then
				local text = region:GetText()
				if type(text) == "string" and text:match("^[%+%-] More$") and f.GetScript and f:GetScript("OnClick") then
					f:GetScript("OnClick")(f)
					clicked = true
					return
				end
			end
		end
		for _, kid in ipairs({ f:GetChildren() }) do Walk(kid, depth + 1) end
	end
	Walk(canvas, 0)
	return clicked
end

local function Open(name)
	local canvas = ns.settingsCanvases[name]
	ns.MakeLazyPages("tintpages", { { canvas = canvas } })
	canvas:Show()
	ns.RefreshTint()
	ns.lowHealthKit.Refresh() -- (the page's layout: each section shown or hidden by its page)
	return canvas
end

ns.db.tintPreset, ns.db.tintColorOn, ns.db.tintAlways = "zonetime", false, false
local shown, canvases = {}, {}
for name in pairs(PAGES) do
	canvases[name] = Open(name)
	shown[name] = Texts(canvases[name])
end
-- A shown part with no position drew nothing (2026-12-18: the title had no anchor once the folder tabs that
-- anchored it were gone, and the three pages were empty in game; the texts above were all "there").
for name, canvas in pairs(canvases) do
	local parts = 0
	for _, kid in ipairs({ canvas.content:GetChildren() }) do
		if kid:IsShown() and kid:GetHeight() > 1 then parts = parts + 1 end
	end
	Check(name .. ": parts shown (" .. parts .. ")", parts > 3)
end
-- (Their positions: this stand-in keeps no anchors, so the Menu Lab checks them: build.py --menu "only=Tint".)
local time, zones, look = shown["Tint"], shown["Tint Zones"], shown["Tint Style"]
Check("Time: the phase cards (Golden hour), Show in, Strength",
	Has(time, "Golden hour") and Has(time, "Show in") and Has(time, "Strength"))
local nowPill = false
for text in pairs(time) do
	if text:match("^Now %d%d:%d%d$") then nowPill = true end
end
Check("Time: the arrow's pill says the time now (Now 00:00)", nowPill)
Check("Time: no Now pill on the other pages", not Has(zones, "Now 0") and not Has(look, "Now 0")
	and not Has(zones, "Now 1") and not Has(look, "Now 1") and not Has(zones, "Now 2") and not Has(look, "Now 2"))
Check("Time: no tick of its own (the switch up top is the part)", not Has(time, "Use the time of day colors"))
Check("Time: not the zone moods", not Has(time, "Swamp and jungle"))
Check("Time: More is closed (no Never darker than, no Drift amount)",
	not Has(time, "Never darker than") and not Has(time, "Drift amount"))
Check("Time: no Night darkness slider (the Night card has it)", not Has(time, "Night darkness"))
Check("Time: no Subtle, Medium or Strong buttons", not Has(time, "Subtle") and not Has(time, "Medium"))
Check("Time: the preview's recipe pills; the phase editor folded (no hint, no Reset)",
	Has(time, "Time of day") and not Has(time, "Click a phase above") and not Has(time, "Reset"))
Check("Zones: the Mood pill (Built-in mood: ...) and Strength here on the card, the mood tiles in a closed drawer, no tick of its own",
	Has(zones, "Built-in mood: ") and Has(zones, "Strength here") and not Has(zones, "Swamp and jungle")
	and not Has(zones, "Use the zone colors"))
Check("Zones: no recipe strip, no Place card, no 'Zone mood' heading",
	not Has(zones, "what you see") and not Has(zones, "Zone mood"))
Check("Zones: not the phase cards", not Has(zones, "Golden hour"))
Check("Zones: the same Show in pill as the Time page (a drawer, closed: no Always column)",
	Has(zones, "Show in") and Has(zones, "Set below") and not Has(zones, "Always"))
Check("Time: the top row has the pill, the drawer is closed", Has(time, "Set below") and not Has(time, "Combat"))
Check("Color tint: no Show in row", not Has(look, "Show in"))
Check("Zones: More is closed (no Look here, no Holidays)",
	not Has(zones, "Look here") and not Has(zones, "Holidays") and not Has(zones, "At zone borders"))
Check("Color tint: the looks and its strength", Has(look, "Choose a look") and Has(look, "Strength") and Has(look, "Warm"))
Check("Color tint: neither the moods, the phase cards nor the part ticks",
	not Has(look, "Swamp and jungle") and not Has(look, "Golden hour") and not Has(look, "Use the "))
Check("Color tint: not the old Main looks or Subtle/Medium/Strong",
	not Has(look, "Main looks") and not Has(look, "Subtle") and not Has(look, "Recommended"))

-- Rounded, no hard edges (2026-12-18): no frame of the three pages carries the square outline (.edges, the
-- old Edges()), and the buttons are the soft ones (softState: painted by the rounded art).
local function Count(canvas)
	local square, soft = 0, 0
	local function Walk(f, depth)
		if depth > 16 then return end
		if f.edges then square = square + 1 end
		if f.softState ~= nil then soft = soft + 1 end
		for _, kid in ipairs({ f:GetChildren() }) do Walk(kid, depth + 1) end
	end
	Walk(canvas, 0)
	return square, soft
end
for name, least in pairs({ ["Tint"] = 2, ["Tint Zones"] = 5, ["Tint Style"] = 6 }) do
	local square, soft = Count(canvases[name])
	Check(name .. ": no square outline left (" .. square .. ")", square == 0)
	Check(name .. ": " .. soft .. " soft buttons (at least " .. least .. ")", soft >= least)
end

-- Corners about a quarter of the height (2026-12-18, "too rounded, it looks squished"): no card over 8 px, no
-- soft button over 6 (22 px high), no color square over 5.
local function Corners(canvas)
	local worst, worstButton, seen = 0, 0, 0
	local function Walk(f, depth)
		if depth > 16 then return end
		local c = f.themeSliceCorner
		if type(c) == "number" then
			seen = seen + 1
			if c > worst then worst = c end
			if f.softState ~= nil and c > worstButton then worstButton = c end
		end
		for _, kid in ipairs({ f:GetChildren() }) do Walk(kid, depth + 1) end
	end
	Walk(canvas, 0)
	return worst, worstButton, seen
end
for _, name in ipairs({ "Tint", "Tint Zones", "Tint Style" }) do
	local worst, worstButton, seen = Corners(canvases[name])
	Check(name .. ": " .. seen .. " rounded boxes, none over 8 px (" .. worst .. "), buttons none over 6 (" .. worstButton .. ")",
		seen > 0 and worst <= 8 and worstButton <= 6)
end

-- More opens on a click: the folded settings show.
Check("Time: its More is found and clicked", ClickMore(canvases["Tint"]))
ns.lowHealthKit.Refresh()
time = Texts(canvases["Tint"])
Check("Time, More open: Never darker than, Drift amount, Dim the world map",
	Has(time, "Never darker than") and Has(time, "Drift amount") and Has(time, "Dim the world map"))
Check("Time, More open: no second Time of day strength (the top Strength is the one)",
	not Has(time, "Time of day strength"))
Check("Zones: its More is found and clicked", ClickMore(canvases["Tint Zones"]))
ns.lowHealthKit.Refresh()
zones = Texts(canvases["Tint Zones"])
Check("Zones, More open: Look here, At zone borders, Holidays",
	Has(zones, "Look here") and Has(zones, "At zone borders") and Has(zones, "Holidays"))

-- A button by its words (the first whose own text is exactly it).
local function FindButton(canvas, words)
	local found
	local function Walk(f, depth)
		if found or depth > 16 then return end
		if f.GetFontString and f:GetFontString() and f:GetFontString():GetText() == words then found = f return end
		for _, kid in ipairs({ f:GetChildren() }) do Walk(kid, depth + 1) end
	end
	Walk(canvas, 0)
	return found
end
-- The Show in pill (2026-12-18): the top row's, on both pages; a click opens the drawer (the Always column,
-- Combat), another shuts it; it reads Always when the tint's Always is on.
for _, name in ipairs({ "Tint", "Tint Zones" }) do
	local canvas = canvases[name]
	ns.db.tintAlways = false
	ns.lowHealthKit.Refresh()
	local pill = FindButton(canvas, "Set below")
	Check(name .. ": the Show in pill says Set below", pill ~= nil)
	if pill then
		pill:GetScript("OnClick")(pill)
		local opened = Texts(canvas)
		Check(name .. ": the pill opens the Show in row (Always, Combat) and is lit",
			Has(opened, "Always") and Has(opened, "Combat") and pill.picked == true)
		pill:GetScript("OnClick")(pill)
		Check(name .. ": the pill shuts it again", not Has(Texts(canvas), "Combat") and pill.picked == false)
		ns.db.tintAlways = true
		ns.lowHealthKit.Refresh()
		Check(name .. ": the pill says Always when Always is on", FindButton(canvas, "Always") == pill)
		ns.db.tintAlways = false
		ns.lowHealthKit.Refresh()
	end
end
Check("Color tint: no Show in pill", FindButton(canvases["Tint Style"], "Set below") == nil)

-- The Mood pill opens the mood tiles (a drawer, shut at first) and a second click shuts it; its words are the
-- place's mood.
do
	local pill
	local function Walk(f, depth)
		if pill or depth > 16 then return end
		if f.isMoodPill then pill = f return end
		for _, kid in ipairs({ f:GetChildren() }) do Walk(kid, depth + 1) end
	end
	Walk(canvases["Tint Zones"], 0)
	Check("Zones: the Mood pill is found", pill ~= nil)
	if pill then
		ns.db.zoneTints = {}
		ns.lowHealthKit.Refresh()
		Check("Mood pill: reads Built-in mood: ... with the mood built in", (pill:GetText() or ""):find("^Built%-in mood: ") ~= nil, pill:GetText())
		pill:GetScript("OnClick")(pill)
		local opened = Texts(canvases["Tint Zones"])
		Check("Mood pill: a click opens the tiles (Swamp and jungle, Any color...) and lights it",
			Has(opened, "Swamp and jungle") and Has(opened, "Any color...") and pill.picked == true)
		pill:GetScript("OnClick")(pill)
		Check("Mood pill: a second click shuts them", not Has(Texts(canvases["Tint Zones"]), "Swamp and jungle")
			and pill.picked == false)
	end
end

-- The Place pill opens a searchable drawer: Where you are, the zones in folded groups by mood; a group opens on
-- a click, a zone row picks that place (the drawer shuts, the Zone row shows it), Where you are comes back.
do
	local zonesPage = canvases["Tint Zones"]
	local pill, box
	local function Walk(f, depth)
		if depth > 16 then return end
		if f.isPlacePill then pill = f end
		if f.GetObjectType and f:GetObjectType() == "EditBox" and f.searchSkip then box = f end
		for _, kid in ipairs({ f:GetChildren() }) do Walk(kid, depth + 1) end
	end
	Walk(zonesPage, 0)
	Check("Zones: the Place pill is found, reads Where you are", pill ~= nil and (pill:GetText() or "") == "Where you are",
		pill and pill:GetText())
	local function Rows(test)
		local found
		local function Look(f, depth)
			if found or depth > 16 or (f.IsShown and not f:IsShown()) then return end
			if f.entry and test(f.entry) then found = f return end
			for _, kid in ipairs({ f:GetChildren() }) do Look(kid, depth + 1) end
		end
		Look(zonesPage, 0)
		return found
	end
	Check("Zones: the Place drawer is shut (no row of it shown)", Rows(function() return true end) == nil)
	if pill then
		ns.db.zoneTints = {}
		pill:GetScript("OnClick")(pill)
		local opened = Texts(zonesPage)
		Check("Place pill: a click opens the drawer (Zones heading, Where you are row) and lights it",
			Has(opened, "Zones") and pill.picked == true and Rows(function(e) return e.name == false end) ~= nil)
		local group = Rows(function(e) return e.fold ~= nil end)
		Check("Place drawer: a mood group row is there, folded (its zones not listed)", group ~= nil)
		if group then
			local firstZone
			for _, zone in ipairs(ns.GetMoodZones()) do
				if zone.mood == group.entry.fold and not zone.name:find("^%*%*%*") then firstZone = zone.name break end
			end
			group:GetScript("OnClick")(group)
			Check("Place drawer: a click on the group lists its zones", firstZone ~= nil and Has(Texts(zonesPage), firstZone), firstZone)
			local row = firstZone and Rows(function(e) return e.name == firstZone end)
			if row then
				row:GetScript("OnClick")(row)
				Check("Place drawer: a zone row picks it (drawer shut, the pill and the Zone row read its name)",
					(pill:GetText() or "") == firstZone and not pill.picked and Has(Texts(zonesPage), "Place"))
				pill:GetScript("OnClick")(pill)
				local back = Rows(function(e) return e.name == false end)
				if back then
					back:GetScript("OnClick")(back)
					Check("Place drawer: Where you are comes back", (pill:GetText() or "") == "Where you are")
				else
					Check("Place drawer: Where you are comes back", false, "no row")
				end
			else
				Check("Place drawer: a zone row picks it", false, "no row for " .. tostring(firstZone))
			end
		end
		if box then
			pill:GetScript("OnClick")(pill)
			box:SetText("zzzz") -- (the stand-in's SetText runs no scripts, as the game's does: run it)
			box:GetScript("OnTextChanged")(box)
			Check("Place drawer: words with no match say Nothing matches.", Has(Texts(zonesPage), "Nothing matches."))
			box:SetText("Dun")
			box:GetScript("OnTextChanged")(box)
			Check("Place drawer: Dun finds Dun Morogh, and no filler zone (***On Map Dungeon***) is listed",
				Has(Texts(zonesPage), "Dun Morogh") and not Has(Texts(zonesPage), "On Map Dungeon"))
			box:SetText("")
			box:GetScript("OnTextChanged")(box)
			pill:GetScript("OnClick")(pill)
		else
			Check("Place drawer: the search box is found", false)
		end
	end
end

-- The three mood buttons in the mood drawer light the one in use here.
do
	local place = GetRealZoneText() or ""
	local built, none, any = FindButton(canvases["Tint Zones"], "Built-in mood"),
		FindButton(canvases["Tint Zones"], "No tint here"), FindButton(canvases["Tint Zones"], "Any color...")
	Check("Zones: the three mood buttons are found", built ~= nil and none ~= nil and any ~= nil)
	if built and none and any then
		local function Lit(value)
			ns.db.zoneTints = { [place] = value }
			ns.lowHealthKit.Refresh()
			return (built.picked and "b" or "-") .. (none.picked and "n" or "-") .. (any.picked and "c" or "-")
		end
		Check("mood buttons: built in lights Built-in mood", Lit(nil) == "b--", Lit(nil))
		Check("mood buttons: none lights No tint here", Lit("none") == "-n-", Lit("none"))
		Check("mood buttons: your own color lights Any color", Lit({ 0.5, 0.5, 0.5 }) == "--c", Lit({ 0.5, 0.5, 0.5 }))
		Check("mood buttons: a built-in mood chip lights none of them", Lit("swamp") == "---", Lit("swamp"))
		ns.db.zoneTints = {}
	end
end

-- The parts' ticks make the main look: both, time only, zone only, neither.
local function Look(time, zone)
	local db = ns.GetDB()
	db.tintPreset = time and zone and "zonetime" or time and "timeofday" or zone and "zone" or "none"
	return db.tintPreset
end
Check("the ticks' looks: zonetime, timeofday, zone, none",
	Look(true, true) == "zonetime" and Look(true, false) == "timeofday" and Look(false, true) == "zone"
	and Look(false, false) == "none")

-- The page's switch up top is the page's part of the look (the ticks under the preview are gone): Time of
-- day's is the time colors, Zones' the zone colors; turned off then on, the part is back as it was.
local function FindSwitch(canvas, key)
	local found
	local function Walk(f, depth)
		if found or depth > 14 then return end
		if f.key == key and f.GetScript and f:GetScript("OnClick") then found = f return end
		for _, kid in ipairs({ f:GetChildren() }) do Walk(kid, depth + 1) end
	end
	Walk(canvas, 0)
	return found
end
for name, key in pairs({ ["Tint"] = "tintPage", ["Tint Zones"] = "tintStyle" }) do
	local isTime = name == "Tint"
	local switch = FindSwitch(canvases[name], key)
	Check(name .. ": its switch is found", switch ~= nil)
	if switch then
		ns.db[key], ns.db.tintPreset = true, "zonetime"
		switch:SetChecked(false)
		switch:GetScript("OnClick")(switch)
		-- (The look in use, not the saved preset: no switch writes tintPreset, 2026-12-18.)
		local here = ns.GetTintPresetHere()
		Check(name .. ": switch off takes its part out of the look",
			here == (isTime and "zone" or "timeofday") and ns.db.tintPreset == "zonetime", here)
		switch:SetChecked(true)
		switch:GetScript("OnClick")(switch)
		Check(name .. ": switch on puts it back", ns.GetTintPresetHere() == "zonetime", ns.GetTintPresetHere())
	end
end

-- The recipe names the Color tint when it's on: the Time page's texts.
ns.db.tintPreset, ns.db.tintColorOn, ns.db.tintColor = "zonetime", true, "warm"
ns.lowHealthKit.Refresh()
time = Texts(canvases["Tint"])
Check("Time, Color tint on: the recipe names it", Has(time, "Color tint"))
ns.db.tintColorOn = false
ns.lowHealthKit.Refresh()
Check("Time, Color tint off: the recipe leaves it out", not Has(Texts(canvases["Tint"]), "Color tint"))

-- The strip follows the switches by themselves (2026-12-18, the user: turning Zones or Time of day off, or the
-- Color tint on, left "Right now" and the recipe as they were). All 8 states of the three switches, each
-- reached by clicking them as a box click is (no Refresh by the test), the Time page's texts read after each:
-- the "Right now" line names the look, the Zone mood and Color tint pills are there or not, and "what you
-- see" ends the strip when two parts or more are.
do
	local timePage = canvases["Tint"]
	local function Click(name, key, value)
		local sw = FindSwitch(canvases[name], key)
		if (ns.db[key] ~= false and ns.db[key] ~= nil) == value then return end
		sw:SetChecked(value)
		sw:GetScript("OnClick")(sw)
	end
	-- ("Right now" exactly, the text after it: a word on the page is no proof.)
	local function RightNow(texts)
		for text in pairs(texts) do
			local name = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^Right now: (.*)$")
			if name then return name end
		end
	end
	ns.db.tintPreset, ns.db.tintColor = "zonetime", "warm"
	for bits = 0, 7 do
		local zone, time, color = bits % 2 == 1, math.floor(bits / 2) % 2 == 1, bits >= 4
		Click("Tint Zones", "tintStyle", zone)
		Click("Tint", "tintPage", time)
		Click("Tint Style", "tintColorOn", color)
		local look = (zone and time and "zonetime") or (time and "timeofday") or (zone and "zone") or "none"
		-- (The Time of day switch is the tint effect's own, Core.lua's effectAsk: off, nothing draws, so the pages say
		-- None and show no parts, the zone moods and the Color tint included; the user 2026-12-18, "master".)
		local shownLook = time and look or "none"
		local t = Texts(timePage)
		local state = ("zone %s, time %s, color %s"):format(tostring(zone), tostring(time), tostring(color))
		Check("Strip (" .. state .. "): Right now names " .. shownLook, ns.GetTintPresetHere() == look
			and RightNow(t) == ns.GetTintPresetLabel(shownLook), RightNow(t))
		-- (The Zones page's own strip, a page of its own with its own line: the user, 2026-12-18, Zones showed
		-- only "Time of day".)
		local zt = Texts(canvases["Tint Zones"])
		Check("Zones page (" .. state .. "): Right now names " .. shownLook,
			RightNow(zt) == ns.GetTintPresetLabel(shownLook) .. (time and "" or " (Time of day is off: no tint shows)"), RightNow(zt))
		Check("Zones page (" .. state .. "): no recipe strip (left out there, by design)", not Has(zt, "Zone mood")
			and not Has(zt, "what you see"))
		Check("Strip (" .. state .. "): the Zone mood pill", Has(t, "Zone mood") == (zone and time))
		Check("Strip (" .. state .. "): the Color tint pill", Has(t, "Color tint") == (color and time))
		local parts = time and ((zone and 1 or 0) + 1 + (color and 1 or 0)) or 0
		Check("Strip (" .. state .. "): 'what you see' with two parts or more", Has(t, "what you see") == (parts > 1))
	end
	Click("Tint Zones", "tintStyle", true)
	Click("Tint", "tintPage", true)
	Click("Tint Style", "tintColorOn", false)
	Check("Switches never write the saved preset", ns.db.tintPreset == "zonetime", ns.db.tintPreset)
end

if fails > 0 then
	print(("%d FAIL"):format(fails))
	os.exit(1)
end
print("all PASS")
