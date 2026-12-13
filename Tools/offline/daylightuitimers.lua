-- DaylightUI's battleground timers (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/daylightuitimers.lua [forever|retail] < /dev/null
-- Its strip (DaylightUIBgTimers, Support/DaylightUI.lua's dlBgTimers row) on
-- Cinematic's real frames pass (ns.UpdateFrames), with a stand-in that takes
-- the mouse on its chips and sets its own alpha as it tweens in:
--  * its row starts on Always: first login, and for a player who had
--    DaylightUI before the row came; the Default row off Always, or the strip
--    added by hand and left fading, and it fades;
--  * once told to fade: gone in CineMode, stays gone through its own tween,
--    the mouse on a chip brings it up, and Always puts it back;
--  * its big start numbers (DaylightUIBgCount) are never ours.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local now, over = 100, nil
local F = dofile("Tools/style-lab/frames.lua")
local strip, chip, count
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	w.Methods.IsIgnoringParentAlpha = function(self) return self._ignore or false end
	w.Methods.IsMouseOver = function(self) return self == over end
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return false end
	UnitAffectingCombat = function() return false end
	MouseIsOver = function(frame) return frame == over end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	IsMouselooking = function() return false end
	GetMouseFoci = function() return { over } end
	GetCursorPosition = function() return over and 100 or 900, 100 end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	GetUIPanel = GetUIPanel or function() return nil end
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "DaylightUI_QoL" end)
	strip = CreateFrame("Frame", "DaylightUIBgTimers", UIParent)
	strip:SetSize(260, 60)
	strip:SetPoint("TOP", UIParent, "TOP", 0, -120)
	strip:CreateTexture()
	chip = CreateFrame("Frame", nil, strip)
	chip:SetSize(40, 40)
	chip:SetPoint("TOPLEFT")
	chip:EnableMouse(true)
	chip:CreateTexture()
	count = CreateFrame("Frame", "DaylightUIBgCount", UIParent)
	count:SetSize(300, 160)
	count:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
	count:CreateTexture()
end)
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end

local function EntryOf(frame)
	for _, each in ipairs(ns.managed) do
		if each.frame == frame then return each end
	end
end

local rows, known = 0, nil
for _, each in ipairs(ns.ADDON_FRAMES) do
	for _, name in ipairs(each.names or {}) do
		if name == "DaylightUIBgTimers" then rows, known = rows + 1, each end
	end
end
Check("its strip has one row, with nothing else in it", rows == 1 and known.key == "dlBgTimers" and #known.names == 1, rows)
if not known then os.exit(1) end

-- How the row starts, by what the player had.
local Installed = ns.AddOnInstalled
ns.AddOnInstalled = function(addon) return addon == "DaylightUI_QoL" or Installed(addon) end
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.hiddenAlpha, db.mouseover = 0, true
-- seen: "first" (no addon ever noted), "new" (DaylightUI's other rows met, this one not)
local function Login(seen, always, byHand)
	db.addonFrames.dlBgTimers = nil
	db.extraFrames = byHand and { DaylightUIBgTimers = true } or {}
	db.ignoredFrames = {}
	db.addonDefaultAlways = always
	db.addonsSeen = nil
	if seen == "new" then
		db.addonsSeen = {}
		for _, each in ipairs(ns.ADDON_FRAMES) do
			if each.key ~= "dlBgTimers" then db.addonsSeen[each.key] = true end
		end
	end
	ns.BumpSettings()
	for _ = 1, 2 do -- (two logins: the second changes nothing)
		ns.PruneBuiltInExtras()
		ns.DefaultNewAddons()
	end
	ns.BumpSettings()
	return ns.IsAddonFramesOn("dlBgTimers")
end
Check("first login: on Always", Login("first", true) == false)
Check("first login, the Default row off Always: on Always still (nothing's copied then)", Login("first", false) == false)
Check("had DaylightUI before the row: on Always", Login("new", true) == false)
Check("had it, the Default row off Always: fades, as you set new ones to", Login("new", false) == true)
Check("the strip added by hand and fading: fades on", Login("new", true, true) == true)
Check("met, then Always ticked back: kept", (function()
	db.addonFrames.dlBgTimers = false
	ns.DefaultNewAddons()
	return ns.IsAddonFramesOn("dlBgTimers") == false
end)())

-- On Always: not ours to fade.
-- (The logins above that left it fading picked it up: let go as the page does.)
db.extraFrames, db.ignoredFrames = {}, {}
ns.SetAddonFramesOn("dlBgTimers", false)
ns.BumpSettings()
ns.BuildManagedList()
Check("on Always: left up, not faded by us", EntryOf(strip) == nil)
Check("its big start numbers: never ours", EntryOf(count) == nil)

-- Told to fade, nothing ticked: only the mouse brings it up.
db.addonFrames.dlBgTimers = true
for _, list in ipairs({ "cineShow", "combatShow", "calmShow", "enemyShow", "friendlyShow" }) do
	db[list] = db[list] or {}
	for _, item in ipairs(ns.COMBAT_SHOW) do db[list][item.key] = false end
end
ns.BumpSettings()
ns.BuildManagedList()
local function Run(seconds, each)
	for _ = 1, seconds / 0.05 do
		now = now + 0.05
		if each then each() end
		ns.UpdateFrames(true, 0.05)
	end
end
Run(12)
local entry = EntryOf(strip)
Check("Always unticked: fades by its own row", entry and entry.group == "addon:dlBgTimers", entry and entry.group)
Check("gone in CineMode", strip:GetAlpha() == 0, strip:GetAlpha())
Check("its big start numbers: still up", EntryOf(count) == nil and count:GetAlpha() == 1)
-- (Its own tween as it comes up: SetAlpha 0 to 1, a step a frame.)
local most, step = 0, 0
Run(1, function()
	step = math.min(1, step + 0.1)
	strip:SetAlpha(step)
	most = math.max(most, strip:GetAlpha())
end)
Check("its own tween while faded: stays gone", most == 0, most)
over = chip
Run(2)
Check("the mouse on one of its chips: up", strip:GetAlpha() > 0.99, strip:GetAlpha())
over = nil
Run(12)
Check("off it: gone", strip:GetAlpha() == 0, strip:GetAlpha())
ns.SetAddonFramesOn("dlBgTimers", false)
Run(1)
Check("Always ticked: back up", strip:GetAlpha() > 0.99, strip:GetAlpha())

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
