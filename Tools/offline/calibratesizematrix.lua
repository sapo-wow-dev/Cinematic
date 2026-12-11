-- The Shoulder Cam Calibrate tab's Size box for a measured row, every kind of
-- measurement (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-calibrate-size-old-mount.md):
--   python -I Tools/offline/run.py Tools/offline/calibratesizematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/calibratesizematrix.lua forever --base <ref>
-- A form's measurement, a mount's from before mounts had two sides (one
-- factor, no sides: ShoulderCam.lua's ScaleOf still uses it for both sides,
-- shoulderCamScales["mountN"]), and a mount's with both sides, the right only
-- or the left only; the camera on the right or the left. Each cell: the Size
-- box's text for that row ("" = empty). The rule: the size the camera uses
-- from that measurement for your side, or empty when it has none for it.
-- (bca0feaa showed an older mount's row empty.)
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db

-- The Shoulder Cam page and its Calibrate tab, as the menu makes them.
for _, f in ipairs(wow.frames) do
	if f.pageName == "Shoulder Cam" and f._scripts and f._scripts.OnShow then pcall(f._scripts.OnShow, f) end
end
if not ns.shoulderCalibrateRows and ns.BuildShoulderCalibrateTab and ns.MakeSettingsKit then
	local host = wow.CreateFrame("Frame", nil, UIParent)
	pcall(ns.BuildShoulderCalibrateTab, host, ns.MakeSettingsKit(host))
end

local KINDS = {
	form = { key = "Human-1-form1", entry = { factor = 0.9, good = true } },
	mountold = { key = "mount901", entry = { factor = 0.8, good = true } },
	mountboth = { key = "mount902", entry = { factor = 0.31, good = true,
		sides = { right = { factor = 0.31, good = true }, left = { factor = 1.02, good = true } } } },
	mountright = { key = "mount903", entry = { factor = 0.31, good = false,
		sides = { right = { factor = 0.31, good = true } } } },
	mountleft = { key = "mount904", entry = { factor = 1.02, good = false,
		sides = { left = { factor = 1.02, good = true } } } },
}
ns.ShoulderModelKey = function() return "Human-1" end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "calibrate-size",
	fixed = { client = client },
	dims = {
		{ "kind", { "form", "mountold", "mountboth", "mountright", "mountleft" } },
		{ "side", { "right", "left" } },
	},
	cell = function(c)
		if not ns.ShoulderCalibrateChanged or not ns.shoulderCalibrateRows then return "no tab" end
		local kind = KINDS[c.kind]
		db.shoulderCalibrations = { [kind.key] = kind.entry }
		db.shoulderCamForms = {}
		db.shoulderCamSide = c.side
		-- (The tab redraws only while it's on screen: it is, for the cell.)
		-- (And no box has the keyboard: the stand-in has no HasFocus, its stub
		-- answer counts as yes, and Fill keeps a typed word.)
		local visible, focus = wow.Methods.IsVisible, wow.Methods.HasFocus
		wow.Methods.IsVisible, wow.Methods.HasFocus = function() return true end, function() return false end
		local ok, err = pcall(ns.ShoulderCalibrateChanged)
		wow.Methods.IsVisible, wow.Methods.HasFocus = visible, focus
		if not ok then return "error " .. tostring(err):sub(1, 60) end
		for _, row in ipairs(ns.shoulderCalibrateRows) do
			if row.key == kind.key and row:IsShown() then
				return "size=" .. tostring(row.sizeBox:GetText() or "")
			end
		end
		return "no row"
	end,
	pins = {
		{ "kind=form", "size=0.9" },
		{ "kind=mountold", "size=0.8" },
		{ "kind=mountboth side=right", "size=0.31" },
		{ "kind=mountboth side=left", "size=1.02" },
		{ "kind=mountright side=right", "size=0.31" },
		{ "kind=mountright side=left", "size=" },
		{ "kind=mountleft side=right", "size=" },
		{ "kind=mountleft side=left", "size=1.02" },
	},
})

-- The offset boxes show the bare number, the "%" a label beside them (the
-- user, 2026-12-11: "the % should not be in the boxes"); typed "30%" still taken.
do
	db.shoulderCalibrations = {}
	db.shoulderCamForms = {}
	db.shoulderCamSpot, db.shoulderCamHeight = 0.21, 0.25
	local visible, focus = wow.Methods.IsVisible, wow.Methods.HasFocus
	wow.Methods.IsVisible, wow.Methods.HasFocus = function() return true end, function() return false end
	pcall(ns.ShoulderCalibrateChanged)
	wow.Methods.IsVisible, wow.Methods.HasFocus = visible, focus
	local row = ns.shoulderCalibrateRows and ns.shoulderCalibrateRows[1]
	local h, v = row and row.h:GetText(), row and row.v:GetText()
	local unit = row and row.h.unit and row.h.unit:GetText()
	local ok = h == "21" and v == "25" and unit == "%" and row.v.unit and row.v.unit:GetText() == "%"
	print(("%s calibrate-offset-boxes: h=%s v=%s unit=%s"):format(ok and "PASS" or "FAIL",
		tostring(h), tostring(v), tostring(unit)))
end
