-- Quality of Life is one page since 2026-12-28 (Migrations.lua's qolPageV1): what ran before runs after, for every save.
--   python -I Tools/offline/many.py --clients qolpagematrix
-- Every helper's own switch with its page's (handleQuality) and its save (its tick on, off, or never written: its old
-- default), in the live settings, a saved profile, one of the older kind (settings inside), a reset point, backups, a
-- deleted profile's backup and an older shared code; the Druid page's tick; the wheels' switches; the page's switch put
-- aside before a profile's picked.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
local fails, tried = 0, 0
local function Check(ok, text)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text) end
end
-- (The old defaults, from v2.1.78's Core.lua: written here, not read from the update. The Reload button and Hide combat
-- text out of combat are gone since, and Talents button when inspecting: helpersgonematrix.lua.)
local OLD = { dragEquipCharacter = issecretvalue == nil, talentCalc = true, ahDressUp = false, centerPanels = false,
	dragPanels = true, chatCopyButton = false, chatHistory = false, chatKeepTab = false, loginZoom = false,
	reloadKeepWindows = true, addonListAll = false, xpLeft = false }
local WHEELS = { "wheelMasterOn", "wheelYoursOn", "wheelCameraOn", "wheelMenuOn", "wheelMarkerOn", "wheelWorldOn" }
local function Say(value) return value == nil and "unsaved" or tostring(value) end
-- Each place a save can be: made in db, and read back.
local PLACES = {
	live = function(db, store) for key, value in pairs(store) do db[key] = value end return function() return db end end,
	profile = function(db, store) db.profiles = { Mine = store } return function() return db.profiles.Mine end end,
	["older profile"] = function(db, store) db.profiles = { Mine = { settings = store } } return function() return db.profiles.Mine.settings end end,
	["reset point"] = function(db, store) db.profileResetPoints = { Mine = store } return function() return db.profileResetPoints.Mine end end,
	backup = function(db, store) db.profileBackups = { Mine = { { settings = store } } } return function() return store end end,
	["deleted profile"] = function(db, store) db.deletedProfiles = { { name = "Gone", backups = { { settings = store } } } } return function() return store end end,
}
local function Convert(place, store)
	local db = {}
	local Read = PLACES[place](db, store)
	ns.QolPageForOld(db)
	return Read()
end
local function Now(store, key)
	if store[key] == nil then return ns.DEFAULTS[key] end
	return store[key]
end
for place in pairs(PLACES) do
	for _, page in ipairs({ "on", "off", "unsaved" }) do
		for key, old in pairs(OLD) do
			for _, tick in ipairs({ "on", "off", "unsaved" }) do
				local store = {}
				if page ~= "unsaved" then store.handleQuality = page == "on" end
				if tick ~= "unsaved" then store[key] = tick == "on" end
				local ran = page == "on" and (tick == "on" or tick == "unsaved" and old)
				local after = Convert(place, store)
				Check((Now(after, key) or false) == ran, ("%s, page %s, %s %s: ran %s, now %s"):format(place, page, key, tick, tostring(ran), Say(after[key])))
				Check(after.handleQuality == nil, place .. ": the page's switch is gone")
			end
		end
	end
	for _, page in ipairs({ "on", "off" }) do
		for _, tick in ipairs({ "on", "off", "unsaved" }) do
			local store = { handleDruid = page == "on" }
			if tick ~= "unsaved" then store.druidCatProwl = tick == "on" end
			local after = Convert(place, store)
			Check((Now(after, "handleDruid") or false) == (page == "on" and tick ~= "off"), ("%s, Druid page %s, tick %s"):format(place, page, tick))
			Check(after.druidCatProwl == nil, place .. ": the Druid tick is gone")
		end
	end
	-- (The Vision Wheel, gone: alone it turns nothing on, and its switch goes. B285, B289.)
	local vision = Convert(place, { wheelVisionOn = true })
	Check(not vision.wheelsOn and vision.wheelVisionOn == nil, place .. ": only the Vision Wheel: Wheels off, its switch gone")
	-- (Each wheel, on or not: what opened it still does, and what didn't doesn't.)
	for mask = 0, 2 ^ #WHEELS - 1 do
		local store, any = {}, false
		for i, key in ipairs(WHEELS) do
			if math.floor(mask / 2 ^ (i - 1)) % 2 == 1 then store[key], any = true, true end
		end
		local after = Convert(place, store)
		local same = (Now(after, "wheelsOn") or false) == any
		for i, key in ipairs(WHEELS) do
			if (after[key] or false) ~= (math.floor(mask / 2 ^ (i - 1)) % 2 == 1) then same = false end
		end
		Check(same, ("%s, wheels %d: as they were"):format(place, mask))
	end
end
-- (Before a profile's picked: the page's switch is off, its own put aside.)
local waiting = { handleQuality = false, dragPanels = true, offUntilPicked = { handleQuality = true, handleDruid = true }, druidCatProwl = false }
ns.QolPageForImport(waiting)
Check(not waiting.dragPanels and waiting.offUntilPicked.handleQuality == nil and waiting.offUntilPicked.handleDruid == false,
	"no profile picked: nothing runs, nothing old left aside")
-- (The settings as read: each helper by its own switch, none with the part's.)
for key in pairs(OLD) do
	ns.db[key] = true
	Check(ns.Setting(key) == true and ns.DEFAULTS[key] == false, "goes by its own switch, off to start with: " .. key)
	ns.db[key] = false
end
ns.db.wheelsOn, ns.db.wheelMarkerOn = false, true
Check(not ns.WheelOn("wheelMarkerOn"), "Wheels off: none")
ns.db.wheelsOn = true
Check(ns.WheelOn("wheelMarkerOn"), "Wheels on: by its own")
-- (A code shared before today, and one from today.)
local old = { handleQuality = true, xpLeft = true, wheelMarkerOn = true }
ns.QolPageForImport(old)
Check(old.xpLeft and old.dragPanels and old.wheelsOn and old.handleQuality == nil, "an older shared code: what ran in it")
print(fails == 0 and ("PASS qolpagematrix: %d checks"):format(tried) or ("FAIL qolpagematrix: %d of %d"):format(fails, tried))
-- luacheck: pop
if fails > 0 then os.exit(1) end
