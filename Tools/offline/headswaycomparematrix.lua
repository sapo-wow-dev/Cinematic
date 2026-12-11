-- Head Sway's "a setting changed since the load" (Camera/ShoulderCam.lua's
-- SwayValueChanged, ns.HeadSwayReloadOwed), the audit kit's matrix
-- (Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-head-sway-compare.md):
--   python -I Tools/offline/run.py Tools/offline/headswaycomparematrix.lua < /dev/null
--   python -I Tools/audit.py diff Tools/offline/headswaycomparematrix.lua forever --base <ref>
-- Each cell: Head Sway on at load with a slider's value, then the saved value
-- now: the same, the same as the slider saves it (floor(v / step + 0.5) * step:
-- 0.3 comes back 0.30000000000000004), a step away, or gone. The outcome: the
-- reload owed and how many settings changed, as the tab says it.
-- The rule: a slider put back where it was owes no reload.

local ON = { cameraModes = true, shoulderCam = true, shoulderCamNoticed = true,
	["tabOn:Shoulder Cam/page:headsway"] = true, headSwayStrength = 3.5, headSwayMoving = 0.8,
	headSwayStanding = 0.3, headSwayRange = 25, headSwayDeadZone = 0.01, headSwayMovingDamp = 6,
	headSwayStandingDamp = 7, headSwayFirstDamp = 15 }
-- (Each slider's value and step as its slider has them; Options.lua's slider saves
-- math.floor((v - offset) / step + 0.5) * step.)
local KEYS = { standing = { "headSwayStanding", 0.05 }, deadzone = { "headSwayDeadZone", 0.005 },
	strength = { "headSwayStrength", 0.1 } }

local function Load()
	local saved = {}
	for k, v in pairs(ON) do saved[k] = v end
	_G.CinematicDB = saved
	return dofile("Tools/offline/load.lua")("forever", nil, function()
		_G.GameEvent = { UnregisterInternalEvent = function() end }
	end)
end
local ns = Load()

local function Cell(c)
	local key, step = KEYS[c.slider][1], KEYS[c.slider][2]
	local was = ON[key]
	ns.db[key] = was
	if c.now == "slider-same" then
		ns.db[key] = math.floor(was / step + 0.5) * step
	elseif c.now == "step-away" then
		ns.db[key] = math.floor(was / step + 0.5) * step + step
	elseif c.now == "gone" then
		ns.db[key] = nil
	end
	local owed, how = ns.HeadSwayReloadOwed()
	ns.db[key] = was
	return owed and ("owed " .. tostring(how)) or "none"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "head-sway-compare",
	fixed = { client = "forever" },
	dims = { { "slider", { "standing", "deadzone", "strength" } },
		{ "now", { "same", "slider-same", "step-away", "gone" } } },
	cell = Cell,
	pins = {
		{ "now=same", "none" },
		{ "now=slider-same", "none" },
		{ "now=step-away", "owed 1" },
		-- (Gone: nothing written for it at the next load either, so it differs: owed.)
		{ "now=gone", "owed 1" },
	},
})
