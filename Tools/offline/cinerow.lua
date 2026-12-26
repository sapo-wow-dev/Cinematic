-- The CineMode row under + More on Death Vision and Teleport Vision: there only while Start in CineMode is off
-- (ns.PlaceCineRow, CameraRows.lua), the rows after it closed up, its setting left alone:
--   python -I Tools/offline/run.py Tools/offline/cinerow.lua [forever|retail] < /dev/null
-- PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
-- (The page looked at on screen, as the player has it: one out of sight waits with its redraw. And heights kept.)
local onScreen = {}
wow.Methods.IsVisible = function(self) return onScreen[self] == true end
wow.Methods.SetHeight = function(self, height) self.testHeight = height end
wow.Methods.GetHeight = function(self) return self.testHeight or 20 end
local db = ns.db
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
db.enabled, db.visionsAll, db.cameraModes, db.deathScreen, db.teleportVision = true, true, true, true, true
db.fadeUI, db.deathCine, db.eventHearthCine = true, true, true
ns.MakeLazyPages("offline")
for _, each in ipairs({ { "Death Vision", ns.DeathVisionPageTest, 6, "deathCine" },
	{ "Teleport Vision", ns.TeleportVisionPageTest, 2, "eventHearthCine" } }) do
	local name, page, rows, key = each[1], each[2], each[3], each[4]
	Check(name .. ": the page is made", page ~= nil)
	onScreen = {}
	local at = page.Control(key):GetParent()
	while at do
		onScreen[at] = true
		at = at:GetParent()
	end
	page.OpenMore(true)
	local hidden = page.State()
	Check(name .. ": hidden with Start in CineMode on", not hidden.cine)
	db.fadeUI = false
	ns.lowHealthKit.Refresh() -- (the page open as it changes)
	local shown = page.State()
	Check(name .. ": there with it off", shown.cine)
	Check(name .. ": the card is one row taller", math.abs((shown.moreHeight - 8) / rows - (shown.moreHeight - hidden.moreHeight))
		< 0.01, hidden.moreHeight .. " > " .. shown.moreHeight)
	db.fadeUI = true
	page.OpenMore(true)
	Check(name .. ": hidden again", not page.State().cine and page.State().moreHeight == hidden.moreHeight)
	Check(name .. ": its setting is untouched", db[key] == true)
end
-- The tick counts only while Start in CineMode is off (ns.SceneHeldToCine, 2026-12-25: hidden, it still let a camera
-- play with CineMode out for now, a fight or the key). But for a scene of yours that starts as you travel: its tick
-- keeps CineMode on as you move, whatever Start in CineMode says (ns.TravelSceneCine).
-- (Death and Flight by their saved ticks. The rest's rows don't fit where the stand-in player is, so none is read:
-- their tick is handed over as asked.)
local BY_ROW, realSetting, tickNow = { Death = true, Flight = true }, ns.TriggerSetting, false
ns.TriggerSetting = function(key, field)
	if field == "cine" and not BY_ROW[key] then return tickNow end
	if field == "camera" and ns.CAMERA_TRIGGER[key].custom then return "script:cozy" end
	return realSetting(key, field)
end
local function Held(key, start, tick, only, cine)
	tickNow = tick
	db.fadeUI, db.outsideCineCameras, ns.lastCinematic = start, not only, cine
	if BY_ROW[key] then db[ns.CAMERA_TRIGGER[key].cine] = tick end
	return ns.SceneHeldToCine(key)
end
db.cameraRows = db.cameraRows or {}
local ride = ns.AddCustomTrigger("state:mounted", nil, "script:cozy", "Ride")
local cheer = ns.AddCustomTrigger("emote:cheer", nil, "script:cozy", "Cheer")
Check("two scenes of your own are made", ride ~= nil and cheer ~= nil)
local cases, wrong = 0, {}
for _, key in ipairs({ "Death", "Hearth", "Flight", "AFK", "Quest", "Walk", "Run", "Campfire", cheer, ride }) do
	for bits = 0, 15 do
		local start, tick = bits % 2 == 1, math.floor(bits / 2) % 2 == 1
		local only, cine = math.floor(bits / 4) % 2 == 1, bits >= 8
		local counts = tick and (not start or key == ride)
		local want = only and not cine and not counts
		cases = cases + 1
		if Held(key, start, tick, only, cine) ~= want then
			wrong[#wrong + 1] = ("%s start %s tick %s"):format(key, tostring(start), tostring(tick))
		end
	end
end
Check(cases .. " cases: held or played as the tick should count", #wrong == 0, #wrong > 0 and table.concat(wrong, "; ") or nil)
Check("only the travel scene counts as one", ns.SceneTravels ~= nil and ns.SceneTravels(ride) and not ns.SceneTravels(cheer)
	and not ns.SceneTravels("Death"))
Check("started by hand it plays", ns.SceneHeldToCine("Manual") == false)
print(fails == 0 and "all passed" or fails .. " FAILED")
