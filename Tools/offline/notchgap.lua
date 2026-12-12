-- Mac camera notch test (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/notchgap.lua <forever|retail> < /dev/null
-- With the game's notch option on a Mac, UIParent sits lower than the world's
-- top. Full-screen effects (ns.CoverWorld: letterbox, tint and its edges,
-- death screen, Focus, low health, teleport) must reach up over that strip:
--   no notch: anchored flush to UIParent (gap 0);
--   a 32 high strip at UI scale 1, and the same strip at UI scale 0.8 (40 in
--     UIParent's units): the top point lifted by it, the bottom on UIParent's;
--   the gap shrinking back (option turned off): the frames come down again;
--   every effect's frame is one of these covers once built.
-- Says PASS or FAIL per check; exits 1 on any FAIL.
local client = ... or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail and (" (" .. tostring(detail) .. ")") or ""))
end

local UI, World = _G.UIParent, _G.WorldFrame
local function Screen(worldTop, uiTop, uiScale)
	World.GetTop = function() return worldTop end
	World.GetEffectiveScale = function() return 1 end
	UI.GetTop = function() return uiTop end
	UI.GetEffectiveScale = function() return uiScale end
end

-- Records a frame's points (the stand-in's SetPoint does nothing).
local function Track(frame)
	frame._points = {}
	frame.ClearAllPoints = function(self) self._points = {} end
	frame.SetPoint = function(self, point, rel, relPoint, x, y)
		self._points[point] = { rel = rel, relPoint = relPoint, x = x or 0, y = y or 0 }
	end
	return frame
end

local function Flush(frame, gap, label)
	local top, bottom = frame._points.TOPLEFT, frame._points.BOTTOMRIGHT
	Check(label .. " top", top and top.rel == UI and top.relPoint == "TOPLEFT" and math.abs(top.y - gap) < 0.01,
		top and top.y)
	Check(label .. " bottom", bottom and bottom.rel == UI and bottom.relPoint == "BOTTOMRIGHT" and bottom.y == 0)
end

-- No notch.
Screen(768, 768, 1)
Check("no notch gap 0", ns.NotchGap() == 0, ns.NotchGap())
local cover = Track(_G.CreateFrame("Frame", nil, UI))
ns.CoverWorld(cover)
Flush(cover, 0, "no notch")

-- A 32 high strip at scale 1.
Screen(800, 768, 1)
ns.RefitWorldCovers()
Flush(cover, 32, "notch scale 1")

-- The same strip at UI scale 0.8: 40 in UIParent's units.
Screen(800, 960, 0.8) -- (the world's top is 1000 in UIParent's units)
Check("notch scale 0.8 gap", math.abs(ns.NotchGap() - 40) < 0.01, ns.NotchGap())
ns.RefitWorldCovers()
Flush(cover, 40, "notch scale 0.8")

-- Shown again after the option went off: fitted on show.
Screen(768, 768, 1)
cover._scripts.OnShow(cover)
Flush(cover, 0, "option off, on show")

-- Unreadable sizes (loading screen): no gap, no error.
Screen(nil, 768, 1)
Check("unreadable gap 0", ns.NotchGap() == 0)

-- The letterbox keeps the gap it lays the bars out with.
if ns.letterbox then
	Track(ns.letterbox)
	ns.letterbox.notchGap = nil
	Screen(800, 768, 1)
	ns.letterbox:Fit()
	Flush(ns.letterbox, 32, "letterbox")
	Check("letterbox gap", ns.letterbox.gap == 32, ns.letterbox.gap)
end

-- Every full-screen effect uses it (they build late, so read the source).
-- (Death Vision's cover moved to its own file with Load Visions, 2026-11-21.)
for _, file in ipairs({ "Atmosphere/Tint.lua", "Atmosphere/DeathVision.lua", "Atmosphere/Focus.lua",
	"Atmosphere/LowHealth.lua", "Atmosphere/TeleportVision.lua", "Effects.lua" }) do
	local f = io.open(file, "rb")
	local text = f:read("*a")
	f:close()
	local covers = select(2, text:gsub("ns%.CoverWorld%(", ""))
	local want = 1
	Check(file .. " covers the notch", covers >= want, covers)
end

-- Where the notch is when the game draws the UI under it (ns.NotchRect, for
-- Card Vision's Keep cards clear of the camera notch): a stand-in Mac screen
-- 3024x1964 pixels, the notch 1312-1712, 74 high; UIParent 1512x982.
do
	local mode, avoid, present = "0", false, true
	local leftPart, rightPart = { 0, 1312, 0, 74 }, { 1712, 3024, 0, 74 }
	local wasUI, wasCVar, wasSize = _G.C_UI, _G.GetCVar, _G.GetPhysicalScreenSize
	_G.C_UI = {
		DoesAnyDisplayHaveNotch = function() return present end,
		ShouldUIParentAvoidNotch = function() return avoid end,
		GetTopLeftNotchSafeRegion = function() return unpack(leftPart) end,
		GetTopRightNotchSafeRegion = function() return unpack(rightPart) end,
	}
	_G.GetCVar = function(name) if name == "NotchedDisplayMode" then return mode end return wasCVar and wasCVar(name) end
	_G.GetPhysicalScreenSize = function() return 3024, 1964 end
	local wasW, wasH = UI.GetWidth, UI.GetHeight
	UI.GetWidth = function() return 1512 end
	UI.GetHeight = function() return 982 end
	local function Read()
		ns.notchKept = nil
		return ns.NotchRect()
	end
	local l, r, b = Read()
	Check("notch rect, Do nothing: in UIParent's units", l and math.abs(l - 656) < 0.01 and math.abs(r - 856) < 0.01
		and math.abs(b - 37) < 0.01, ("%s %s %s"):format(tostring(l), tostring(r), tostring(b)))
	Check("notch present", ns.NotchPresent() == true)
	mode, avoid = "1", true
	Check("notch rect, Shift UI down: none in the way", Read() == nil)
	mode, avoid = "2", false
	Check("notch rect, Shift everything down: none in the way", Read() == nil)
	mode, avoid = nil, false
	Check("notch rect, no mode setting, UI not moved: read", Read() ~= nil)
	mode = "0"
	leftPart, rightPart = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
	Check("notch rect, zeros (game on another screen): none", Read() == nil)
	leftPart, rightPart = { 0, 1312, 0, 74 }, { 1712, 3024, 0, 74 }
	present = false
	Check("notch rect, no notch: none", Read() == nil)
	Check("no notch: not present", ns.NotchPresent() == false)
	present = true
	-- (Kept: a second read calls nothing; the mode's event clears it.)
	Read()
	local calls = 0
	_G.C_UI.GetTopLeftNotchSafeRegion = function() calls = calls + 1 return unpack(leftPart) end
	ns.NotchRect()
	Check("notch rect kept between reads", calls == 0, calls)
	if ns.notchWatch and ns.notchWatch._scripts and ns.notchWatch._scripts.OnEvent then
		ns.notchWatch._scripts.OnEvent(ns.notchWatch, "NOTCHED_DISPLAY_MODE_CHANGED")
		ns.NotchRect()
		Check("notch mode changed: read again", calls == 1, calls)
		ns.notchWatch._scripts.OnEvent(ns.notchWatch, "CVAR_UPDATE", "cameraYawMoveSpeed")
		ns.NotchRect()
		Check("another setting written: still kept", calls == 1, calls)
	else
		Check("notch watch's OnEvent readable", false)
	end
	-- A player's MacBook Pro, the game's answers as their /cine log had them
	-- (Dev/FakeNotch.lua's pro16), UI scale 0.64. The log's own reading:
	-- "in the way 828-1027, 34 high".
	local mac = ns.MAC_NOTCHES.pro16
	leftPart, rightPart = { 0, mac.left, 0, mac.bottom }, { mac.right, mac.width, 0, mac.bottom }
	_G.GetPhysicalScreenSize = function() return mac.width, mac.height end
	UI.GetWidth = function() return 1200 * mac.width / mac.height end
	UI.GetHeight = function() return 1200 end
	l, r, b = Read()
	Check("notch rect, a player's MacBook Pro: as their log", l and math.abs(l - 828) < 0.5 and math.abs(r - 1027) < 0.5
		and math.abs(b - 34) < 0.5, ("%s %s %s"):format(tostring(l), tostring(r), tostring(b)))
	-- (No calls at all: an older client.)
	_G.C_UI = nil
	Check("no C_UI: none, not present", Read() == nil and ns.NotchPresent() == false)
	_G.C_UI, _G.GetCVar, _G.GetPhysicalScreenSize = wasUI, wasCVar, wasSize
	UI.GetWidth, UI.GetHeight = wasW, wasH
	ns.notchKept = nil
end

if fails > 0 then
	os.exit(1)
end
