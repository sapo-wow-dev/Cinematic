-- The Shoulder Cam's Travel Form size (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/shouldertravelform.lua <forever|retail>
-- Travel Form (form 3) is a druid form: its size is per race, like the cat's
-- (Camera/ShoulderCam.lua, ScaleOf), keyed Race-sex-form3, measured by the
-- travelformcal kit test's Calibrate run (Dev/ShoulderCamTest.lua). PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		local chunk, loadErr = loadfile((line:gsub("\\", "/")))
		if not chunk then print("FAIL " .. line .. " doesn't compile: " .. tostring(loadErr)) end
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
local form, race = nil, "NightElf"
UnitRace = function() return race, race end
UnitSex = function() return 2 end
IsMounted = function() return false end
GetShapeshiftFormID = function() return form end
local now = 100
GetTime = function() return now end
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local Key, Scale = ns.ShoulderModelKey, ns.ShoulderModelScale
Check(Key ~= nil and Scale ~= nil, "ns.ShoulderModelKey and ns.ShoulderModelScale found")
if not (Key and Scale) then return print("1 FAILED") end
local function Settled() wow.Fire("UPDATE_SHAPESHIFT_FORM") Key() now = now + 1 return Key() end

ns.db.shoulderCamScales = {}
local footScale = Scale()
form = 3
Check(Settled() == "NightElf-2-form3", "a Night Elf in Travel Form: " .. tostring(Key()))
local scale, from = Scale()
Check(scale == 1.36 and from == "built in, this race's",
	("a Night Elf goes by the built-in Travel Form (run q11f1, 2026-12-02), not on foot's %s: %s (%s)"):format(
	tostring(footScale), tostring(scale), tostring(from)))
Check(ns.ShoulderKeyName == nil or tostring(ns.ShoulderKeyName("NightElf-2-form3")):find("Travel Form") ~= nil,
	"the calibrate table names it Travel Form: " .. tostring(ns.ShoulderKeyName and ns.ShoulderKeyName("NightElf-2-form3")))

-- A calibrate run in Travel Form: the Shoulder Cam goes by it.
ns.db.shoulderCamScales["NightElf-2-form3"] = 2.11
ns.ApplyShoulderCam() -- (as a calibration does once it saves a size)
scale, from = Scale()
Check(scale == 2.11 and from == "measured here", ("the Night Elf's own run: %s (%s)"):format(scale, from))

-- Per race: a Tauren's stag doesn't take the elf's saved run, only the
-- built-in elf's (BORROW_FORMS_FROM) till a Tauren's measured.
race = "Tauren"
wow.Fire("PLAYER_ENTERING_WORLD")
Settled()
scale, from = Scale()
Check(scale == 1.36 and from:find("built in") ~= nil,
	("a Tauren in Travel Form borrows the built-in elf's, not the elf's saved run: %s (%s)"):format(scale, from))

-- Back on foot: the race's own size.
race = "NightElf"
wow.Fire("PLAYER_ENTERING_WORLD")
form = nil
Settled()
scale, from = Scale()
Check(scale ~= 2.11, ("back on foot: %s (%s)"):format(scale, from))

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
