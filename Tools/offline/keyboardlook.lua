-- The Keyboard Map in the settings pages' look, 2026-12-28 (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/keyboardlook.lua [forever|retail] < /dev/null
-- The stock colors every player's settings hold are drawn soft gray, one picked by the player keeps its color, the "..."
-- menu's ticks change their settings, and a key's dots say which layers it's on. PASS or FAIL.
local F = dofile("Tools/style-lab/frames.lua")
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(_G, "CinematicDB", { loadQoL = true })
	w.Methods.HasFocus = function() return false end
	w.Methods.IsTruncated = function() return false end
end)
local db = ns.db

local fails, tried = 0, 0
local function Check(name, ok, detail)
	tried = tried + 1
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local BOUND = { B = "OPENALLBAGS", A = "SHAPESHIFTBUTTON9", ["SHIFT-B"] = "TOGGLEWORLDMAP", ["ALT-B"] = "JUMP" }
local shift = false
rawset(_G, "GetBindingAction", function(combo) return BOUND[combo] or "" end)
rawset(_G, "GetShapeshiftFormInfo", function() end)
rawset(_G, "GetNumShapeshiftForms", function() return 0 end)
rawset(_G, "IsShiftKeyDown", function() return shift end)
rawset(_G, "IsControlKeyDown", function() return false end)
rawset(_G, "IsAltKeyDown", function() return false end)

local map
local function Draw()
	ns.KeyboardMapChanged()
	map:GetScript("OnUpdate")(map, 0.1)
end
local function Gray(token)
	local _, kind, r, g, b = ns.KeyboardMapKey(token)
	return math.abs(r - g) < 0.03 and math.abs(g - b) < 0.03, ("%s %.2f %.2f %.2f"):format(kind, r, g, b)
end
local function Dots(token)
	local out = ""
	for i, dot in ipairs((ns.KeyboardMapKey(token)).dots) do if dot:IsShown() then out = out .. i end end
	return out
end

db.keyboardMap, db.kbLayout = true, "us"
db.kbColorAction, db.kbColorCommand, db.kbColorEmpty, db.kbColorUnbound = "blue", "teal", "gold", "dark"
ns.KeyboardMapOpen(true)
map = _G.CinematicKeyboardMap
Draw()
Check("it opens", ns.KeyboardMapShown())
Check("stock teal, saved: a menu's key is gray", Gray("B"))
Check("stock dark, saved: a free key is gray", Gray("X"))
local _, kind, r, g, b = ns.KeyboardMapKey("A")
Check("an empty button's key keeps its gold edge", kind == "empty" and r > g and g > b * 2, ("%s %.2f %.2f %.2f"):format(kind, r, g, b))

db.kbColorCommand = "green"
Draw()
_, _, r, g, b = ns.KeyboardMapKey("B")
Check("a color the player picked stays", r == 0.25 and g == 0.85 and b == 0.5, ("%.2f %.2f %.2f"):format(r, g, b))
db.kbColorCommand = "as-teal"
Draw()
_, _, r, g, b = ns.KeyboardMapKey("B")
Check("Teal itself can be picked", r == 0.44 and g == 0.71 and b == 0.6, ("%.2f %.2f %.2f"):format(r, g, b))
db.kbColorCommand = "teal"

Draw()
Check("dots: Shift and Alt, not Ctrl", Dots("B") == "13", Dots("B"))
Check("dots: none on a free key", Dots("X") == "", Dots("X"))
Check("dots: a modifier has its own", Dots("shift") == "1" and Dots("ctrl") == "2" and Dots("alt") == "3")
Check("no modifier: nothing by the title", (map.layer:GetText() or "") == "", map.layer:GetText())
shift = true
Draw()
Check("Shift held: named, lit, its own dot gone from the key", map.layer:GetText() == "Shift" and not Gray("shift") and Dots("B") == "3", Dots("B"))
shift = false

local ticks, buttons = {}, {}
local divider = ns.MenuDivider
ns.MenuDivider = function() end
map.BuildMenu(nil, {
	CreateCheckbox = function(_, words, get, set) ticks[#ticks + 1] = { words = words, get = get, set = set } end,
	CreateButton = function(_, words) buttons[#buttons + 1] = words end,
})
ns.MenuDivider = divider
for i, key in ipairs({ "kbNumpad", "kbHideUnbound", "kbHideEmpty" }) do
	local was = db[key]
	ticks[i].set()
	Check("... > " .. ticks[i].words, db[key] == not was and ticks[i].get() == not was, key)
	Draw()
	if key == "kbNumpad" then Check("the numpad's keys are drawn", ns.KeyboardMapKey("NUMPAD5") ~= nil) end
	if key == "kbHideUnbound" then Check("a free key isn't drawn", not (ns.KeyboardMapKey("X")):IsShown()) end
	ticks[i].set()
	Check("...and back", db[key] == was)
end
Check("... > Settings", #ticks == 3 and #buttons == 1, buttons[1])

for _, set in ipairs({ { "kbLayout", "de" }, { "kbRound", true }, { "kbExtended", true }, { "kbMouse", false } }) do
	local was = db[set[1]]
	db[set[1]] = set[2]
	Check("drawn with " .. set[1], pcall(Draw))
	db[set[1]] = was
end
-- The icons' mask is never cut in nine (qc77c: most icons were drawn as scraps of themselves).
do
	local file = assert(io.open("QoL/KeyboardMap.lua", "rb"))
	local code = file:read("*a")
	file:close()
	Check("the icons' mask is never cut in nine", not code:find("Shape(f.mask", 1, true) and not code:find("mask:SetTextureSliceMargins", 1, true))
end
map.close:GetScript("OnClick")(map.close)
Check("the x closes it", not ns.KeyboardMapShown())

print((fails == 0 and "PASS keyboardlook: %d checks" or "FAIL keyboardlook: %d checks, " .. fails .. " failed"):format(tried))
if fails > 0 then os.exit(1) end
