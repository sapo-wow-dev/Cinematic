-- The Visuals and Audio pages with Load Style off (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/effectpagesnostyle.lua [forever|retail]
-- 2026-12-25: they took their colors and rounded box from Style/StyleThemes.lua, which isn't there then, and threw
-- as they were built (UI/CardKit.lua ns.CardColors, ns.CardBox). Exit 1 on any FAIL.
-- luacheck: push ignore 111 112 113 121 122 212 432
local client = ... or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	rawset(_G, "CinematicDB", { loadStyle = false })
end)
local failed = false
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. text)
	if not ok then failed = true end
end
Check(not ns.ModuleLoaded("style") and ns.LOOK_C == nil and ns.RoundBox == nil, "Style left out, its colors and box not there")

-- (A page that throws as it's built only prints: the addon catches it.)
local errors, realPrint = {}, print
local function Listen(...)
	local text = ""
	for i = 1, select("#", ...) do text = text .. tostring((select(i, ...))) .. " " end
	if text:find("error:", 1, true) then errors[#errors + 1] = text end
end
for _, name in ipairs({ "Letterbox", "Weather", "Screen Effects", "Graphics+", "Audio" }) do
	local canvas = ns.SettingsPageCanvas(name)
	errors = {}
	_G.print = Listen
	local ok, err = pcall(ns.MakeLazyPages, "effectpagesnostyle", { { canvas = canvas } })
	_G.print = realPrint
	Check(canvas ~= nil and ok and #errors == 0, name .. " is built with no error " .. (errors[1] or (not ok and tostring(err)) or ""))
end
print(failed and "effectpagesnostyle: FAILED" or "effectpagesnostyle: ALL PASS")
os.exit(failed and 1 or 0)
-- luacheck: pop
