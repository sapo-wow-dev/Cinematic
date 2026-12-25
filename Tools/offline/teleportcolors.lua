-- Teleport Vision's portal color for every spec, on one client:
--   python -I Tools/offline/run.py Tools/offline/teleportcolors.lua [forever|retail] < /dev/null
-- Each is bright enough to glow, none is another spec's of its class, a changed theme keeps the
-- player's glow, and Vitals Vision's own colors stay out of it.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails, seen = 0, 0
local function Check(ok, text)
	if not ok then fails = fails + 1 print("FAIL " .. text) end
end
local function Same(a, b) return math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) < 0.02 end
for _, class in ipairs(ns.LOW_HEALTH_MENU) do
	local mine = {}
	for _, spec in ipairs(class[3]) do
		local color = ns.TeleportThemeColor(spec[2])
		seen = seen + 1
		Check(math.max(color[1], color[2], color[3]) >= 0.6, ("%s %s is too dim"):format(spec[1], class[2]))
		if spec[1] ~= "No talents yet" then
			for other, theirs in pairs(mine) do
				Check(not Same(color, theirs), ("%s and %s %s share a color"):format(spec[1], other, class[2]))
			end
			mine[spec[1]] = color
		end
	end
end
Check(seen > 25, "the class menu wasn't read")
-- (Every portal as it was before Vitals Vision's themes were redrawn, 2026-12-24: compared with that code for every
-- spec on both clients, and the redrawn themes' own pinned here. { new color, old color }, nil: the glow is the color.)
for key, was in pairs({
	prowl = { { 1, 0.55, 0.1 }, { 0.5, 0.05, 0.05 } }, claws = { { 0.95, 0.15, 0.1 }, { 0.5, 0.05, 0.05 } },
	storm = { { 0.3, 0.45, 1 }, { 0.7, 0.8, 1 } }, void = { false, { 0.6, 0.2, 1 } }, frost = { false, { 0.7, 0.9, 1 } },
	eclipse = { false, { 0.78, 0.75, 1 } }, mist = { false, { 0.6, 1, 0.8 } }, bear = { false, { 0.9, 0.3, 0.2 } },
}) do
	if was[1] then Check(Same(ns.TeleportThemeColor(key), was[1]), key .. "'s portal changed") end
	Check(Same(ns.TeleportThemeColor(key, true), was[2]), key .. "'s old portal changed")
end
local was = ns.LOW_HEALTH_THEME.claws
ns.LOW_HEALTH_THEME.claws = { key = "claws", edited = true, glow = { 0.2, 0.3, 0.9 } }
Check(Same(ns.TeleportThemeColor("claws"), { 0.2, 0.3, 0.9 }), "a theme the player changed lost its glow")
ns.LOW_HEALTH_THEME.claws = was
Check(ns.TeleportThemeColor("gone")[3] == 1, "no theme: no color")
-- A player from before, with the portal on: the colors they had, till one's picked. Others: the new.
local function Kept(t, base)
	ns.TeleportKeepColors(t, base)
	return t.teleportVisionOldColors
end
Check(Kept({ teleportVision = true }) == true, "portal on: its colors changed")
Check(Kept({}, { teleportVision = true }) == true, "portal on by its built-in: its colors changed")
Check(Kept({ teleportVision = false }) == nil, "vision off: kept old colors it never showed")
Check(Kept({ teleportVision = true, teleportVisionPortal = false }) == nil, "camera only: kept old colors")
Check(Kept({ teleportVision = true, teleportVisionOldColors = false }) == false, "a color picked since: undone")
-- The whole update, as at login: live, a saved profile, a reset point and a backup.
local db = ns.db
local function Update(new)
	db.teleportColorsV1, ns.newInstall = nil, new
	db.teleportVision, db.teleportVisionPortal, db.teleportVisionOldColors = true, true, false
	db.profiles = { Mine = { teleportVision = true }, Off = { teleportVision = false } }
	db.profileResetPoints = { Mine = { settings = { teleportVision = true } } }
	db.profileBackups = { Mine = { { settings = { teleportVision = true } } } }
	ns.RunMigrations()
end
Update(false)
Check(db.teleportVisionOldColors == true, "update: live")
Check(db.profiles.Mine.teleportVisionOldColors == true, "update: a saved profile")
Check(not db.profiles.Off.teleportVisionOldColors, "update: a saved profile with it off")
Check(db.profileResetPoints.Mine.settings.teleportVisionOldColors == true, "update: a reset point")
Check(db.profileBackups.Mine[1].settings.teleportVisionOldColors == true, "update: a backup")
db.teleportVisionOldColors = false
ns.RunMigrations()
Check(db.teleportVisionOldColors == false, "a second login undid the pick")
Update(true)
Check(db.teleportVisionOldColors == false, "a new install has the old colors")
print(("%s: %d specs, %d failed%s"):format(client, seen, fails, fails == 0 and seen > 0 and ": all passed" or ""))
if fails > 0 then os.exit(1) end
