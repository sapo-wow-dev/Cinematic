-- The theme tiles' words kept inside their tiles (Plates/PlateThemes.lua
-- ns.MakePartThemeStrip, FitWords), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/themestripfit.lua [forever|retail] < /dev/null
-- The Menu Lab (2026-12-10) found Russian's "Основная тема" (Follow main
-- theme) cut, and its sample name "Гнолл-громила" running into the next tile.
-- Each tile's name and sample are measured here at a stand-in width (8 px a
-- letter, at the text's scale, as the game's GetStringWidth follows
-- SetTextScale: engine rule all.fontstring.scale-steps-by-font-size): too
-- wide, made smaller to fit (name down to 75%, sample to 60%); one that fits
-- stays at 100%. Both kinds of strip (names, plates). PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local L = ns.L
local failed = 0
local function Check(name, ok, detail)
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end

-- Widths by letters (UTF-8 letters, not bytes), at the text's scale.
local M = wow.Methods
local function Letters(text)
	local _, n = tostring(text or ""):gsub("[^\128-\191]", "")
	return n
end
local function Wide(self) return Letters(rawget(self, "_text") or self.text) * 8 * (rawget(self, "_scale") or 1) end
local realSetText = M.SetText
M.SetText = function(self, text, ...)
	self._text = text
	if realSetText then return realSetText(self, text, ...) end
end
M.SetTextScale = function(self, scale) self._scale = scale end
M.GetTextScale = function(self) return rawget(self, "_scale") or 1 end
M.GetStringWidth, M.GetUnboundedStringWidth = Wide, Wide

Check("the theme strip is there (Style loaded)", ns.MakePartThemeStrip ~= nil)
if not ns.MakePartThemeStrip then os.exit(1) end
local kit = { Refresh = function() end, AddControl = function() end }

-- Russian's: a name past the tile (13 letters, 104 px of 98) and a sample past it (13, 104 of 94).
L["Follow main theme"] = "Основная тема"
L["Gnoll Brute"] = "Гнолл-громила"
local parent = wow.CreateFrame("Frame")
local strip = ns.MakePartThemeStrip(kit, parent, "name", function() end)
strip.Refresh()
local tiles = {}
for _, child in ipairs(strip._children or {}) do if child.theme then tiles[#tiles + 1] = child end end
Check("the names' strip has its tiles", #tiles > 2, #tiles)
local first = tiles[1]
local room, sampleRoom = 112 - 14, 112 - 18
if first then
	Check("a name too wide is made smaller to fit its tile", first.words:GetStringWidth() <= room + 0.01
		and first.words:GetTextScale() < 1, ("%.1f of %d at %.2f"):format(first.words:GetStringWidth(), room,
		first.words:GetTextScale()))
	Check("a sample name too wide is made smaller to fit its tile", first.sample:GetStringWidth() <= sampleRoom + 0.01
		and first.sample:GetTextScale() < 1, ("%.1f of %d at %.2f"):format(first.sample:GetStringWidth(), sampleRoom,
		first.sample:GetTextScale()))
end
local game = tiles[2]
if game then
	Check("a name that fits stays its size", game.words:GetTextScale() == 1, game.words:GetTextScale())
end
-- Refresh again with a short sample: back to its own size (not left small).
L["Gnoll Brute"] = "Gnoll"
strip.Refresh()
if first then
	Check("a sample that fits again is its size again", first.sample:GetTextScale() == 1, first.sample:GetTextScale())
end
-- Never past the floor: a name far too long stays at 75%.
L["Follow main theme"] = string.rep("x", 40)
local strip2 = ns.MakePartThemeStrip(kit, wow.CreateFrame("Frame"), "plate", function() end)
local long
for _, child in ipairs(strip2._children or {}) do if child.theme and child.theme.key == "main" then long = child end end
Check("the plates' strip: a name far too long stops at 75%", long and math.abs(long.words:GetTextScale() - 0.75) < 0.001,
	long and long.words:GetTextScale())

print(failed == 0 and "themestripfit: all ok" or ("themestripfit: %d FAILED"):format(failed))
os.exit(failed == 0 and 0 or 1)
