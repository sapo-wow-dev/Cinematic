-- Names over heads: the smallest a name is drawn, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-15-name-min-size.md):
--   python -I Tools/offline/run.py Tools/offline/nameminpxmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/nameminpxmatrix.lua --base <ref>
-- The letter height a name ends at on screen (whole pixels, what UpdateLook
-- leaves it at) for: how many pixels a unit of its size is (pxPer: the font
-- and the UI), whether its plate is drawn at the UI's scale or smaller (the
-- game's plate step: scaleRatio), and the Min size setting (not set: the
-- default; 0: off; 14). The rule (the user, 2026-12-15, a player's names
-- "really tiny" until targeted): no name is drawn under half its size on
-- screen, nor under the Min size's pixels (default: 14 since 2026-12-25, but near names, as here, only 8:
-- it never lifts a name over its size up close. Far ones: namefarsize.lua).
-- (Run on the old code too: it reads only what that has; the Min size is set
-- on the text the way DrawName does, which the old UpdateLook ignores.)

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db

local Matrix = dofile("Tools/offline/matrix.lua")
ns.plateNameNoUiFix = true
db.plateNameSizeBy, db.plateNameFarStep = "fixed", 1
if ns.PlateNameZoom then ns.PlateNameZoom(4) end

-- The size a name has before any floor: Forever's Fixed size at zoom 4,
-- retail's 1.
local function Natural() return client == "retail" and 1 or 0.9605 end

Matrix.Run({
	name = client == "retail" and "name-min-size-retail" or "name-min-size",
	fixed = { client = client },
	dims = {
		{ "px", { "6", "10", "16.8" } },
		{ "plate", { "ui", "small" } },
		{ "min", { "default", "off", "14" } },
	},
	cell = function(c)
		local per = tonumber(c.px)
		db.plateNameMinPx = c.min == "default" and nil or (c.min == "off" and 0 or tonumber(c.min))
		local plate = {}
		ns.plateSightNear.out[plate] = false
		local text = { pxPer = per, plate = plate, scaleRatio = c.plate == "ui" and 1 or 0.3 }
		-- (As DrawName gives it its row's value.)
		local value, from
		if ns.NameLookValue then value, from = ns.NameLookValue("all", "MinPx") end
		text.minPx, text.minSoft = tonumber(value) or 0, from == "game"
		local ok, err = pcall(ns.PlateNameUpdateLook, text)
		if not ok then return "error: " .. tostring(err) end
		return ("%d px"):format(math.floor(text.size * per + 0.5))
	end,
	-- What's right: half its size on screen at least (a plate drawn at 0.3 of
	-- the UI's scale makes the name bigger to hold it), then the Min size's
	-- pixels, on whole pixels.
	expect = function(c)
		local per, size = tonumber(c.px), Natural()
		local ratio = c.plate == "ui" and 1 or 0.3
		if size * ratio < 0.5 then size = math.min(3, 0.5 / ratio) end
		local minPx = c.min == "default" and 8 or (c.min == "off" and 0 or tonumber(c.min))
		if minPx > 0 and size * per < minPx then size = math.min(3, minPx / per) end
		return ("%d px"):format(math.floor(size * per + 0.5))
	end,
})
