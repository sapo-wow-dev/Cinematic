-- The three Tint pages' switches against what the Time of day page's strip shows and what the game draws
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-18-tint-time-switch-master.md):
--   python -I Tools/offline/run.py Tools/offline/tintswitchesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/tintswitchesmatrix.lua --base <ref>
-- Every state of the Zones, Time of day and Color tint switches (8), each reached by clicking the switch as a box
-- click is. The cell is what the player sees: the "Right now" look, whether the Zone mood and Color tint pills are
-- there, and whether the game draws any tint.
-- The rule (the user 2026-12-18, "Master"): the Time of day switch (tintPage) is the tint effect's own switch,
-- Core.lua's effectAsk wants the tint only while it is not false, so with it off NOTHING draws, the zone moods
-- and the Color tint included, and the strip says None with no pills. Zones off = no zone moods; Color tint is its
-- own part. (Before: the strip kept showing the zone mood and the Color tint with Time of day off; the game drew
-- nothing.)
-- "tint=" mirrors Core.lua's effectAsk gate (the tick can't run here): the effect is wanted while tintPage is not
-- false; the rest of the game's draw is Tint.lua's UpdateTint, whose zone and Color tint parts are the level of
-- that effect.
local client = arg and arg[1] or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	local E = rawget(_G, "Enum")
	if type(E) ~= "table" then E = {} rawset(_G, "Enum", E) end
	rawset(E, "WeatherType", { None = 0, Rain = 1, Snow = 2, Sandstorm = 3, Miscellaneous = 4 })
	rawset(_G, "GetGameTime", function() return 12, 0 end)
	rawset(_G, "GetClockTime", function() return 12, 0 end)
end)
-- luacheck: pop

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

local canvases = {}
for _, name in ipairs({ "Tint", "Tint Zones", "Tint Style" }) do
	local canvas = ns.settingsCanvases[name]
	ns.MakeLazyPages("tintswitchesmatrix", { { canvas = canvas } })
	canvas:Show()
	canvases[name] = canvas
end
local db = ns.db
db.styleGeneral, db.visualEffects, db.tintAlways = true, true, false
db.tintPreset, db.tintColor = "zonetime", "warm"
ns.RefreshTint()
ns.lowHealthKit.Refresh()

local function Click(name, key, value)
	local sw = FindSwitch(canvases[name], key)
	if (db[key] ~= false and db[key] ~= nil) == value then return end
	sw:SetChecked(value)
	sw:GetScript("OnClick")(sw)
end
local function Plain(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "tint-switches",
	fixed = { client = client },
	dims = {
		{ "zones", { "on", "off" } },
		{ "time", { "on", "off" } },
		{ "color", { "on", "off" } },
	},
	cell = function(c)
		Click("Tint Zones", "tintStyle", c.zones == "on")
		Click("Tint", "tintPage", c.time == "on")
		Click("Tint Style", "tintColorOn", c.color == "on")
		local t = Texts(canvases["Tint"])
		local look = "?"
		for text in pairs(t) do
			local name = Plain(text):match("^Right now: (.*)$")
			if name then look = name end
		end
		return ("look=%s zonepill=%s colorpill=%s tint=%s"):format(look, Has(t, "Zone mood") and "y" or "n",
			Has(t, "Color tint") and "y" or "n", db.tintPage ~= false and "on" or "off")
	end,
	expect = function(c)
		if c.time == "off" then return "look=None zonepill=n colorpill=n tint=off" end
		local look = (c.zones == "on" and "Zone + time of day") or "Time of day"
		return ("look=%s zonepill=%s colorpill=%s tint=on"):format(look, c.zones == "on" and "y" or "n",
			c.color == "on" and "y" or "n")
	end,
})
