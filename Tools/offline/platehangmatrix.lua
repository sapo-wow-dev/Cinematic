-- Name in bar's debuffs worked out from the game's own nameplate numbers
-- (Plates/PlateQuickPage.lua's GameDebuffsHang), every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-09-classic-debuffs-hang.md):
--   python -I Tools/offline/run.py Tools/offline/platehangmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platehangmatrix.lua forever --base <ref>
-- The nameplate style Modern-type or Classic; the Nameplate Style page's
-- Height 70%, 100% or 150% (a client without Height: as 100%). The game's
-- numbers: bar 10, name 10, Classic's border 40 tall, the target outline 2.
-- Each cell: where the debuffs hang and how far over the bar.
-- The rule (Blizzard_NamePlateUnitFrame.lua's UpdateAnchors, read 2026-12-09):
-- Modern's background is 3 over the bar's top, so it grows with the bar
-- (always 5 over: 3 + the outline's 2). Classic's border is SetSize(its
-- width, healthBarBorderHeight) centered on the container, the bar 0.5 up in
-- it: Height (the container's height, PlateParts.lua's ReanchorSized) moves
-- only the bar's top. 21.5 over the middle; over = ceil(21.5 - the bar's half).
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.GetDB()
local heights = (ns.plateSizes or {}).height and true or false
rawset(_G, "NamePlateConstants", { SELECTED_BORDER_OFFSETS = { topLeftY = 2 } })

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "plate-hang",
	fixed = { client = client },
	dims = {
		{ "style", { "modern", "classic" } },
		{ "height", { "70", "100", "150" } },
	},
	cell = function(c)
		rawset(_G, "NamePlateSetupOptions", { healthBarHeight = 10, healthBarFontHeight = 10, castBarFontHeight = 10,
			useClassicHealthBar = c.style == "classic", healthBarBorderHeight = 40, verticalScale = 1 })
		db.othersMarkLookTextSize = nil
		db.plateStyleHeight = tonumber(c.height) / 100
		local to, over = ns.PlateQuickGameDebuffsHang()
		db.plateStyleHeight = nil
		return tostring(to) .. " " .. tostring(over)
	end,
	pins = {
		{ "style=modern", "healthBar 5" },
		{ "style=classic height=100", "healthBar 17" },
		-- (Without Height the bar stays 10: 17 there too.)
		{ "style=classic height=70", heights and "healthBar 18" or "healthBar 17" },
		{ "style=classic height=150", heights and "healthBar 14" or "healthBar 17" },
	},
})
-- luacheck: pop
