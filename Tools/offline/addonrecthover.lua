-- ns.HoverByRect over time and over the real rows (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/addonrecthover.lua [forever|retail] < /dev/null
-- 1 the rows left out (cursor, crosshair, proc alerts) are flagged, and no
--   row on the mouse is missed. 2 a frame moving with the cursor stops counting,
--   one standing still or being elsewhere doesn't. 3 a frame turning its mouse on
--   (Edit Mode) or getting a part that takes it changes over, and back. 4 the
--   kept answer: game calls a second for 40 frames, and no garbage. 5 frames
--   handed over by FadeWithRow / AddFoundFrame are known as addons'.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local cx, cy, now, calls = 0, 0, 100, 0
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	GetCursorPosition = function() return cx, cy end
	InCombatLockdown = function() return false end
end)
local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. (detail and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end
UIParent.GetWidth, UIParent.GetHeight = function() return 1600 end, function() return 900 end
UIParent.GetEffectiveScale = function() return 1 end
local function Make(rect)
	local frame = CreateFrame("Frame", nil, UIParent)
	frame.rect, frame.motion, frame.children = rect, false, {}
	frame.GetRect = function(self) calls = calls + 1 local r = self.rect return r[1], r[2], r[3], r[4] end
	frame.GetEffectiveScale = function() calls = calls + 1 return 1 end
	frame.IsVisible = function() calls = calls + 1 return true end
	frame.IsMouseMotionEnabled = function(self) calls = calls + 1 return self.motion end
	frame.IsForbidden = function() return false end
	frame.GetChildren = function(self) calls = calls + 1 return unpack(self.children) end
	frame.GetNumChildren = function(self) calls = calls + 1 return #self.children end
	return frame
end
local function Entry(rect, group) return { frame = Make(rect), name = "CineX", group = group or "extra:CineX", alpha = 0 } end

local LEFT_OUT = { dlCursorRing = 1, euiCursor = 1, euiCursorTrail = 1, euiCursorCast = 1, euiCursorGCD = 1,
	euiCursorReminders = 1, weakaurasMouse = 1, foreveraurasMouse = 1, euiCrosshair = 1, naowhCrosshair = 1,
	spellActivationOverlay = 1, procDocAlerts = 1, dlProcs = 1, cfProcAlerts = 1,
	-- (Controller Forever's mid-screen parts and its marker on a nameplate, 2026-12-28.)
	cfPurgeRadar = 1, cfRotationStrip = 1, cfTargetMarker = 1, cfBodyArcs = 1, cfDotGlow = 1,
	bfHUD = 1 } -- (Blackthornes Farmer's Farm HUD: a ring around you)
local seen, missed = 0, {}
for _, known in ipairs(ns.ADDON_FRAMES) do
	local key = known.key:lower()
	if known.noRectHover then
		seen = seen + 1
		if not LEFT_OUT[known.key] then missed[#missed + 1] = known.key .. " flagged, not meant" end
	elseif LEFT_OUT[known.key] or key:find("cursor") or key:find("mouse") or key:find("crosshair") or key:find("procs?$")
		or key:find("procalerts") then
		missed[#missed + 1] = known.key .. " not flagged"
	end
end
Check(#missed == 0 and seen > 0, seen .. " rows left out, none missed", table.concat(missed, ", "))

local still = Entry({ 100, 100, 200, 60 })
local ring = Entry({ 100, 100, 60, 60 })
Check(ns.HoverByRect(still) and ns.HoverByRect(ring), "both count to begin with")
for i = 1, 3 do
	now, cx, cy = now + 1.1, cx + 120, cy + 30
	ring.frame.rect[1], ring.frame.rect[2] = 100 + 120 * i, 100 + 30 * i
	ns.HoverByRect(still) ns.HoverByRect(ring)
end
Check(ns.HoverByRect(ring) == false, "a frame moving with the cursor doesn't count")
Check(ns.HoverByRect(still) == true, "one standing still does")

still.frame.motion = true now = now + 1.1
Check(ns.HoverByRect(still) == false, "its mouse turned on: back to the game's own answer")
still.frame.motion = false now = now + 1.1
Check(ns.HoverByRect(still) == true, "turned off again: by its area")
local part = Make({ 0, 0, 5, 5 }) part.motion = true
still.frame.children[1] = part now = now + 1.1
Check(ns.HoverByRect(still) == false, "a part that takes the mouse shows up: not by its area")

-- 40 leaf frames of 5 parts each, asked 60 times a second for 10 seconds.
local many = {}
for i = 1, 40 do
	many[i] = Entry({ 100, 100, 50, 20 })
	for j = 1, 5 do many[i].frame.children[j] = Make({ 100, 100, 5, 5 }) end
	ns.HoverByRect(many[i])
end
now = now + 1.1
for _, entry in ipairs(many) do ns.HoverByRect(entry) end
collectgarbage() collectgarbage("stop")
local kb, t0 = collectgarbage("count"), os.clock()
calls = 0
for _ = 1, 600 do
	now = now + 1 / 60
	for _, entry in ipairs(many) do ns.HoverByRect(entry) end
end
local spent, grown = os.clock() - t0, collectgarbage("count") - kb
collectgarbage("restart")
Check(calls / 10 / 40 < 20, ("game calls: %.1f a second a frame (asking afresh each time: %d+)"):format(calls / 10 / 40, 60 * 5))
Check(grown < 5, ("no garbage: %.2f KB in 24000 asks"):format(grown))
print(("     %.4f ms for one round of 40 frames (offline)"):format(spent * 1000 / 600))

ns.FadeWithRow("castbar", "castbar", { "CineAddonBar" }, true, true)
Check(ns.addonFrames.CineAddonBar == true, "ns.FadeWithRow: its frames known as an addon's")
local found, game = Make({ 0, 0, 5, 5 }), Make({ 0, 0, 5, 5 })
ns.AddFoundFrame(found, "totems", false, false)
ns.AddFoundFrame(game, "totems")
Check(ns.addonFrames[found] == true and ns.addonFrames[game] == nil, "ns.AddFoundFrame: an addon's known, the game's not")
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
-- luacheck: pop
