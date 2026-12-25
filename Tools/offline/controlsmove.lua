-- ns.ControlsFromShoulderCam (Migrations.lua): the Controls page's four tab switches follow the
-- Shoulder Cam being off, in the settings, every saved profile and every reset point (B128, cleanup
-- v2.1.71: reset points were missed, so restoring one turned Turning and Mouse Look on).
--   python -I Tools/offline/run.py Tools/offline/controlsmove.lua [forever|retail] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function() end)
local fails = 0
local function Check(ok, what)
	print((ok and "PASS " or "FAIL ") .. what)
	if not ok then fails = fails + 1 end
end
local KEYS = { "tabOn:Shoulder Cam/page:turning", "tabOn:Shoulder Cam/page:headsway",
	"tabOn:Shoulder Cam/page:mouselook", "tabOn:Shoulder Cam/page:wheelzoom" }
local function Off(t) for _, k in ipairs(KEYS) do if t[k] ~= false then return false end end return true end
local function Untouched(t) for _, k in ipairs(KEYS) do if t[k] ~= nil then return false end end return true end
local db = {
	shoulderCam = false,
	profiles = { a = { shoulderCam = false }, b = { settings = { shoulderCam = false } }, on = { shoulderCam = true } },
	profileResetPoints = { a = { shoulderCam = false }, b = { settings = { shoulderCam = false } },
		on = { shoulderCam = true } },
}
ns.ControlsFromShoulderCam(db)
Check(Off(db), "the settings: four switches off with the Shoulder Cam")
Check(Off(db.profiles.a) and Off(db.profiles.b.settings), "profiles (flat and in .settings)")
Check(Untouched(db.profiles.on), "a profile with the Shoulder Cam on is untouched")
Check(Off(db.profileResetPoints.a) and Off(db.profileResetPoints.b.settings), "reset points (flat and in .settings)")
Check(Untouched(db.profileResetPoints.on), "a reset point with the Shoulder Cam on is untouched")
-- controlsPageV2: reset points a v2.1.71 player already migrated without them
local old = { profileResetPoints = { a = { shoulderCam = false }, b = { settings = { shoulderCam = false, ["tabOn:Shoulder Cam/page:turning"] = true } },
	on = { shoulderCam = true } } }
ns.ControlsResetPointsFromShoulderCam(old)
Check(Off(old.profileResetPoints.a), "V2: a reset point with the Shoulder Cam off gets the four off")
Check(old.profileResetPoints.b.settings["tabOn:Shoulder Cam/page:turning"] == true, "V2: a switch already saved is kept")
Check(Untouched(old.profileResetPoints.on), "V2: a reset point with the Shoulder Cam on is untouched")
-- ...a point saved after the move keeps Turning or Mouse Look on as no key (on is their start): left
-- alone when its own profile has either on now
local TURN, LOOKTAB = "tabOn:Shoulder Cam/page:turning", "tabOn:Shoulder Cam/page:mouselook"
local OFF = { shoulderCam = false, [TURN] = false, [LOOKTAB] = false,
	["tabOn:Shoulder Cam/page:headsway"] = false, ["tabOn:Shoulder Cam/page:wheelzoom"] = false }
local function OffBut(key) local t = {} for k, v in pairs(OFF) do if k ~= key then t[k] = v end end return t end
local since = { liveProfile = "live", shoulderCam = false, [TURN] = nil, [LOOKTAB] = false,
	profiles = { off = OFF, turned = OffBut(TURN), looked = { settings = OffBut(LOOKTAB) }, live = OFF, cam = { shoulderCam = true } },
	profileResetPoints = { off = { shoulderCam = false }, turned = { shoulderCam = false }, looked = { settings = { shoulderCam = false } },
		live = { shoulderCam = false }, cam = { shoulderCam = false } } }
ns.ControlsResetPointsFromShoulderCam(since)
Check(Off(since.profileResetPoints.off), "V2: its profile has the four off: the point gets them off")
Check(Untouched(since.profileResetPoints.turned), "V2: its profile has Turning on since: the point is left alone")
Check(Untouched(since.profileResetPoints.looked.settings), "V2: its profile (.settings) has Mouse Look on since: left alone")
Check(Untouched(since.profileResetPoints.live), "V2: the profile in use is read off the live settings (Turning on there)")
Check(Off(since.profileResetPoints.cam), "V2: its profile's Shoulder Cam is on: that says nothing, the point gets them off")
ns.ControlsFromShoulderCam({ shoulderCam = true, profiles = "x", profileResetPoints = 5 })
Check(true, "no profiles or reset points tables: no error")
if fails > 0 then os.exit(1) end
print("ALL PASS")
