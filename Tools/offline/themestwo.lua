-- Themes 2.0 (Dev/ThemesTwo.lua), offline: every piece's box lies inside its file, the crests' tiles meet with no gap or
-- overlap, a theme shows its own pieces and None hides all of them, no texture made twice, live theme settings untouched.
--   python -I Tools/offline/run.py Tools/offline/themestwo.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local made = 0
local function Texture()
	made = made + 1
	local t = { shown = true }
	function t:SetTexture(file) self.file = file end
	function t:SetTexCoord(l, r, top, b) self.coord = { l, r, top, b } end
	function t:SetSize(w, h) self.w, self.h = w, h end
	function t:SetDrawLayer(layer, sub) self.layer, self.sub = layer, sub end
	function t:ClearAllPoints() self.point = nil end
	function t:SetPoint(...) self.point = { ... } end
	function t:Show() self.shown = true end
	function t:Hide() self.shown = false end
	function t:SetShown(on) self.shown = on end
	function t:IsShown() return self.shown end
	return t
end
local holder = { CreateTexture = Texture }
_G.PlayerFrame = { PlayerFrameContainer = holder }
CinematicDB = CinematicDB or {}
local was = ns.GetDB().styleTheme

local seen = {}
for _, theme in ipairs(ns.THEMES_TWO) do
	Check(not seen[theme.key], theme.key .. ": its key is its own")
	seen[theme.key] = true
	local inside = #theme.pieces > 0
	for _, p in ipairs(theme.pieces) do
		inside = inside and p.left >= 0 and p.top >= 0 and p.right <= p.w and p.bottom <= p.h and p.left < p.right and p.top < p.bottom
	end
	Check(inside, theme.key .. ": every piece inside its file")
	if #theme.pieces >= 4 and theme.pieces[1].file:find("CREDITS") then
		local a, b = theme.pieces[1], theme.pieces[2]
		Check(math.abs((b.x - a.x) - 256 * a.scale) < 1e-6 and a.y == b.y, theme.key .. ": its tiles meet")
	end
end
ns.ApplyThemesTwo()
Check(made == 0, "nothing picked: no texture made")
for pass = 1, 2 do
	for _, theme in ipairs(ns.THEMES_TWO) do
		CinematicDB.devThemesTwo = { theme = theme.key }
		ns.ApplyThemesTwo()
		local pool, panel = ns.ThemesTwoState()
		local shown, under = 0, true
		for _, t in ipairs(pool) do
			if t.shown then
				shown = shown + 1
				if t.layer == "BACKGROUND" and t.sub >= -1 then under = false end
			end
		end
		if pass == 1 then Check(shown == #theme.pieces and under and panel.shown, theme.key .. ": its pieces shown, under the panel and frame") end
	end
	if pass == 1 then seen.made = made end
end
Check(made == seen.made, "a second round makes no new texture (" .. made .. ")")
CinematicDB.devThemesTwo.theme = nil
ns.ApplyThemesTwo()
local pool, panel = ns.ThemesTwoState()
local left = panel.shown
for _, t in ipairs(pool) do left = left or t.shown end
Check(not left, "None: everything hidden")
CinematicDB.devThemesTwo.theme = "gone"
Check(ns.ApplyThemesTwo() and not panel.shown, "a theme no longer in the list: nothing shown, no error")
Check(ns.GetDB().styleTheme == was, "the live theme is untouched")
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
