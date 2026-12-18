-- The Tint's four folder tabs (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/tintpages.lua <forever|retail> < /dev/null
-- Tint, Time of day, Zones and Style are pages of their own (2026-12-18; the Style
-- tab held all three before). Checks: each page exists, sits in the Atmosphere hub, has
-- the one switch (tintStyle: Enable Page); the Time page has the phase cards and not the
-- zone moods, the Zones page the moods and not the phases, the Style page the look tiles
-- and neither; the other tabs' sections are never shown; the folder tabs list all four.
-- Says PASS or FAIL per check; exits 1 on any FAIL.
local client = ... or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	local E = rawget(_G, "Enum")
	if type(E) ~= "table" then E = {} rawset(_G, "Enum", E) end
	rawset(E, "WeatherType", { None = 0, Rain = 1, Snow = 2, Sandstorm = 3, Miscellaneous = 4 })
	rawset(_G, "GetGameTime", function() return 12, 0 end) -- (the time of day's clock: noon)
	rawset(_G, "GetClockTime", function() return 12, 0 end)
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail and (" (" .. tostring(detail) .. ")") or ""))
end

local PAGES = { "Tint", "Tint Time", "Tint Zones", "Tint Style" }
ns.db.tintStyle, ns.db.styleGeneral = true, true
for _, name in ipairs(PAGES) do
	Check(name .. ": a page", ns.settingsCanvases[name] ~= nil)
end
for _, name in ipairs({ "Tint Time", "Tint Zones", "Tint Style" }) do
	Check(name .. ": in the Atmosphere hub", ns.PageHub(name) == "Atmosphere", ns.PageHub(name))
	Check(name .. ": the Tint's switch (tintStyle)", ns.PageSwitchKey(name) == "tintStyle", ns.PageSwitchKey(name))
end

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

local shown = {}
for _, name in ipairs({ "Tint Time", "Tint Zones", "Tint Style" }) do
	local canvas = ns.settingsCanvases[name]
	ns.MakeLazyPages("tintpages", { { canvas = canvas } })
	canvas:Show()
	ns.RefreshTint()
	ns.lowHealthKit.Refresh() -- (the page's layout: each section shown or hidden by its tab)
	shown[name] = Texts(canvas)
end
Check("Time: the phase cards (Golden hour), the Time of day strength slider",
	Has(shown["Tint Time"], "Golden hour") and Has(shown["Tint Time"], "Time of day strength"))
Check("Time: not the zone moods", not Has(shown["Tint Time"], "Swamp and jungle"))
Check("Zones: the moods", Has(shown["Tint Zones"], "Swamp and jungle"))
Check("Zones: not the phase cards", not Has(shown["Tint Zones"], "Golden hour"))
Check("Style: the looks (Choose a look)", Has(shown["Tint Style"], "Choose a look"))
Check("Style: neither the moods nor the phase cards",
	not Has(shown["Tint Style"], "Swamp and jungle") and not Has(shown["Tint Style"], "Golden hour"))
-- The rounded cards (2026-12-18): the recipe pills on the preview card, the phase editor's
-- hint inside its card on Time, Strength here and the Holidays card on Zones.
Check("Time: the preview's recipe pills and the phase editor's hint",
	Has(shown["Tint Time"], "Zone mood") and Has(shown["Tint Time"], "Time of day") and Has(shown["Tint Time"], "Click a phase above"))
Check("Zones: the cards (Zone mood, Strength here, Holidays)",
	Has(shown["Tint Zones"], "Zone mood") and Has(shown["Tint Zones"], "Strength here") and Has(shown["Tint Zones"], "Holidays"))
Check("Zones: not the phase editor's hint", not Has(shown["Tint Zones"], "Click a phase above"))
-- The Tint page's folder tabs: the four, in order.
local labels = {}
for _, row in ipairs(ns.tabRows or {}) do
	for _, tab in ipairs(row.tabs or {}) do
		if tab.switchPage then labels[#labels + 1] = tab.switchPage end
	end
end
local joined = table.concat(labels, ",")
Check("folder tabs name the four pages", joined:find("Tint,Tint Time,Tint Zones,Tint Style", 1, true) ~= nil, joined)

if fails > 0 then
	print(("%d FAIL"):format(fails))
	os.exit(1)
end
print("all PASS")
