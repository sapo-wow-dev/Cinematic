-- Hearthside's game art (Style/ThemeGameArt.lua): a piece is used only where the client has it at the measured place;
-- without it the theme draws plain. And the ring's kind and reach by portrait size.
--   python -I Tools/offline/run.py Tools/offline/themegameart.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end
-- info(name): what the client says of an atlas.
local function Login(info)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	C_Texture = C_Texture or {}
	C_Texture.GetAtlasInfo = info
	InCombatLockdown = function() return false end
	ns.ApplyStyleTheme("hearth", true)
	return ns
end
-- What Forever says of each atlas: its size, its box on the big sheets (3440x1440, run qb4ef) and on the small ones
-- (1920x1200, run q6ce0).
local SHEETS = {
	["housing-wood-frame"] = { 448, 320, { 0.001953125, 0.876953125, 0.001953125, 0.626953125 }, { 0.001953125, 0.876953125, 0.001953125, 0.626953125 } },
	["housing-simple-wood-frame"] = { 128, 128, { 0.00390625, 0.50390625, 0.00390625, 0.50390625 }, { 0.00390625, 0.50390625, 0.00390625, 0.50390625 } },
	["housing-woodsign"] = { 186, 28, { 0.001953125, 0.728515625, 0.015625, 0.890625 }, { 0.00390625, 0.73046875, 0.03125, 0.90625 } },
	["house-upgrade-radial-windowframe"] = { 256, 158, { 0.00048828125, 0.25048828125, 0.41650390625, 0.57080078125 }, { 0.0009765625, 0.2509765625, 0.4189453125, 0.5732421875 } },
	["housing-dashboard-fillbar-icon-frame"] = { 50, 50, { 0.06787109375, 0.11669921875, 0.8701171875, 0.9677734375 }, { 0.0693359375, 0.1181640625, 0.86328125, 0.9609375 } },
	["house-chest-nav-bg_primary"] = { 78, 648, { 0.0009765625, 0.1533203125, 0.06396484375, 0.69677734375 }, { 0.001953125, 0.154296875, 0.3466796875, 0.9794921875 } },
}
-- which: 3 the big sheets, 4 the small; grow: the atlas that many times its size; without: one the client lacks.
local function Sheet(which, grow, without)
	return function(name)
		local at = SHEETS[name]
		if not at or name == without then return nil end
		local box = at[which]
		return { file = 1, width = at[1] * (grow or 1), height = at[2] * (grow or 1), leftTexCoord = box[1], rightTexCoord = box[2],
			topTexCoord = box[3], bottomTexCoord = box[4] }
	end
end
for which, words in pairs({ [3] = "big", [4] = "small" }) do
	local there = Login(Sheet(which))
	for _, name in ipairs({ "frame", "thin", "sign", "window", "ring", "planks" }) do
		local piece = there.GameArt(name)
		local box, inside = nil, false
		for atlas, at in pairs(SHEETS) do
			if atlas == ({ frame = "housing-wood-frame", thin = "housing-simple-wood-frame", sign = "housing-woodsign",
				window = "house-upgrade-radial-windowframe", ring = "housing-dashboard-fillbar-icon-frame",
				planks = "house-chest-nav-bg_primary" })[name] then box = at[which] end
		end
		if piece then
			local l, r = piece[3] + piece[4] * piece[2], piece[3] + piece[5] * piece[2]
			local t, b = piece[9] + piece[6] * piece[8], piece[9] + piece[7] * piece[8]
			inside = l >= box[1] - 1e-9 and r <= box[2] + 1e-9 and t >= box[3] - 1e-9 and b <= box[4] + 1e-9 and l < r and t < b
			print(("PLACE %s %s %.6f %.6f %.6f %.6f"):format(words, name, l, r, t, b))
		end
		Check(inside, ("%s sheets: %s is used, inside its own atlas"):format(words, name))
	end
end
do -- (one piece gone: q6ce0's error, the sign's)
	local there = Login(Sheet(4, 1, "housing-woodsign"))
	local plate = CreateFrame("Frame")
	local fine, err = pcall(there.DressGameArtSign, plate, true)
	Check(fine and there.GameArtRing("circle", 68) == "window", "no sign: the window still, no error " .. tostring(err or ""))
end

local ns = Login(Sheet(3))
Check(ns.ThemeGameArt() == "timber", "pieces there: Hearthside is timber")
local kind, reach = ns.GameArtRing("circle", 68)
Check(kind == "window" and reach > 0.05 and reach < 0.2, "a big portrait: the round window, past its edge by " .. tostring(reach))
Check(ns.GameArtRing("circle", 42) == "ring", "a small portrait: the plain ring")
Check(ns.GameArtRing("diamond", 68) == nil, "another shape: no game ring")
Check(ns.DEFAULTS.ufPortraitSize == 1, "the portrait size starts at 100%")
local frame = CreateFrame("Frame")
Check(ns.DressThemeSlice(frame, 0, 0, 0, 1, 1, 1, 1, 1) and frame.gameArtPanel.on, "a panel is timber")
Check(ns.DressThemeSlice(frame, 0, 0, 0, 1, 1, 1, 1, 1, "round") and not frame.gameArtPanel.on, "a settings box stays plain")
ns.ApplyStyleTheme("open", true)
Check(ns.ThemeGameArt() == nil, "another theme: no game art")

for name, info in pairs({ ["no such atlas"] = function() end, ["pieces of another size"] = Sheet(3, 2),
	["no places given"] = function() return { file = 1, width = 64, height = 64 } end }) do
	ns = Login(info)
	Check(ns.ThemeGameArt() == nil and ns.GameArtRing("circle", 68) == nil, name .. ": plain Hearthside")
end
print(fails == 0 and "themegameart: all passed" or ("themegameart: %d FAILED"):format(fails))
if fails > 0 then os.exit(1) end
-- luacheck: pop
