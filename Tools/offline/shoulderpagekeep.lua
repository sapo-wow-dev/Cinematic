-- The update that makes the Shoulder Cam one page (Migrations.lua's shoulderPageV1, ns.ShoulderPageForImport): with its
-- Cameras tab off it stayed on through none of our cameras, and still doesn't; every other saved value stays yours.
-- The live settings, saved profiles, reset points, backups, a deleted profile's, an older shared code. PASS or FAIL.
--   python -I Tools/offline/run.py Tools/offline/shoulderpagekeep.lua [forever|retail] [new] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client, new = arg and arg[1] or "forever", arg and arg[2] == "new"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. (new and ", new" or "") .. ": " .. name .. (ok and "" or " (" .. tostring(detail) .. ")"))
end
local TAB, LAST = "tabOn:Shoulder Cam/page:", client == "retail" and 4 or 5
local YOURS = { shoulderCam = true, shoulderCamSpot = 0.31, shoulderCamSpotFar = 0.17, shoulderCamHeight = -0.4, shoulderCamSide = "left",
	shoulderCamFrames = true, shoulderCamFramesStrength = 0.8, shoulderCamFramesFloor = 40, shoulderCamFollowCast = false,
	shoulderCamSwapTime = 0.7, shoulderCamTimeVista = 2.3, shoulderCamTimeWalk = false, shoulderCamFakeSelf = true,
	[TAB .. "turning"] = false, [TAB .. "wheelzoom"] = true }
local function Off(on)
	local store = { shoulderCamAllowVista = true, shoulderCamAllowWalk = true, sectionsOpen = { ["Shoulder Cam/page"] = 3, ["Controls/page"] = 2 },
		[TAB .. 1] = on or false, [TAB .. 3] = on or false, [TAB .. LAST] = on or false }
	for key, value in pairs(YOURS) do store[key] = value end
	return store
end
if not new then
	CinematicDB = Off()
	for key, value in pairs({ profile = "Live", liveProfile = "Live", profileChosen = true,
		profiles = { Live = {}, Off = Off(), On = Off(true) },
		profileResetPoints = { Off = { settings = Off() } }, profileBackups = { Off = { { settings = Off() } } },
		deletedProfiles = { Gone = { backups = { { settings = Off() } } } } }) do CinematicDB[key] = value end
	-- (Saved by the version right before this one: every older once-only step done, ours not.)
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("%f[%w]db%.([%a]+V%d+) = true") do
		if key ~= "shoulderPageV1" then CinematicDB[key] = true end
	end
	steps:close()
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db, D = ns.db, ns.DEFAULTS
local CAMS = { "Vista", "Fish", "Cozy", "AFK", "Tele", "Flight", "Death", "Walk", "Run", "Quest", "Chat", "Yours" }
Check("the update ran", db.shoulderPageV1 == true, db.shoulderPageV1)
local function Kept(name, store, on)
	local wrong = {}
	for _, cam in ipairs(CAMS) do
		local key, want = "shoulderCamAllow" .. cam, false
		if on then want = (cam == "Vista" or cam == "Walk") and true or nil end
		if store[key] ~= want then wrong[#wrong + 1] = key .. " " .. tostring(store[key]) end
	end
	for key, value in pairs(YOURS) do
		if store[key] ~= value then wrong[#wrong + 1] = key .. " " .. tostring(store[key]) end
	end
	for _, tab in ipairs({ 1, 3, 4, 5 }) do
		if store[TAB .. tab] ~= nil then wrong[#wrong + 1] = "tab " .. tab end
	end
	local open = store.sectionsOpen or {}
	if open["Shoulder Cam/page"] ~= nil or open["Controls/page"] ~= 2 then wrong[#wrong + 1] = "open tabs" end
	Check(name .. (on and ": its tabs on, all as it was" or ": Cameras off, so no camera ticked, the rest yours"), #wrong == 0, table.concat(wrong, ", "))
end
for tab = 1, 5 do
	if tab ~= 2 then Check("no switch made for the old tab " .. tab, D[TAB .. tab] == nil and db[TAB .. tab] == nil) end
end
if new then
	for _, cam in ipairs(CAMS) do
		Check("a new player's " .. cam .. " as it starts", db["shoulderCamAllow" .. cam] == (cam == "Walk" or cam == "Run"))
	end
else
	Check("loaded as an existing player", not ns.newInstall)
	Kept("live", db)
	Kept("a profile", db.profiles.Off)
	Kept("a profile", db.profiles.On, true)
	Kept("a reset point", db.profileResetPoints.Off.settings)
	Kept("a backup", db.profileBackups.Off[1].settings)
	Kept("a deleted profile's backup", db.deletedProfiles.Gone.backups[1].settings)
	-- What the camera asks (ns.Setting), its page on: as with the tab off. The page or Enable Cameras off: still off.
	db.cameraModes, db.outsideCineCameras, db.outsideCineShoulder = true, true, true
	Check("the camera's own ask: off", ns.Setting("shoulderCamAllowWalk") == false and ns.Setting("shoulderCamAllowVista") == false)
	db.shoulderCamAllowWalk = true
	Check("ticked again on the page: on", ns.Setting("shoulderCamAllowWalk") == true)
	db.shoulderCam = false
	Check("the page off: read as off", ns.Setting("shoulderCamAllowWalk") == false and ns.PageSwitchOf("shoulderCamAllowWalk") == "shoulderCam")
end
local code = Off()
ns.ShoulderPageForImport(code)
Kept("an older shared code", code)
local share = assert(io.open("Profiles/Share.lua", "rb"))
local text = share:read("*a")
share:close()
local since, stamp = text:match("< (%d+) and ns%.ShoulderPageForImport"), text:match("defaultsSince = (%d+)")
Check("codes made now aren't changed again", since and stamp and tonumber(stamp) >= tonumber(since), tostring(since) .. " / " .. tostring(stamp))
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
