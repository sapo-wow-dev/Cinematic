-- /cine debug softtarget's step held (Dev/SoftTargetTest.lua), run offline on
-- the gamepad mode: every verdict passes; and with a game that refuses an
-- addon's temporary value, it says FAIL.
--   python -I Tools/offline/run.py Tools/offline/softtargetheldkit.lua < /dev/null
local clock = dofile("Tools/offline/restclock.lua")
local pad = dofile("Tools/offline/gamepadmode.lua")
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(w)
	clock.Install()
	pad.Install(w)
	GetGameTime = function() return 12, 0 end -- luacheck: ignore 121
end)
clock.Watch(wow, {})
pad.Pad(true)
ns.IsCineModeOn = function() return false end
local failed = 0
local function Go(name, wantFails)
	CinematicDB.softTargetTestLog = nil
	ns.HandleSlash("debug softtarget held")
	clock.Advance(30)
	local pass, fail = 0, 0
	for _, line in ipairs(CinematicDB.softTargetTestLog or {}) do
		line = tostring(line)
		if line:find("PASS held") then pass = pass + 1 end
		if line:find("FAIL held") then fail = fail + 1 print("  | " .. line) end
	end
	local ok = pass >= 3 and (fail > 0) == wantFails
	if not ok then failed = failed + 1 end
	print(("%s %s: %d pass, %d fail"):format(ok and "PASS" or "FAIL", name, pass, fail))
end
Go("the game takes it", false)
C_CVar.SetTempCVar = function() error("refused") end -- luacheck: ignore 122
Go("the game refuses it", true)
if failed > 0 then os.exit(1) end
