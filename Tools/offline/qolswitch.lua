-- Quality of Life switched on and off with no reload (Modules.lua's ns.LivePart, ns.SyncPart, 2026-12-28).
--   python -I Tools/offline/many.py --clients qolswitch
-- Logged in with it left out, then turned on: everything there that is with it on at login (every ns function, every
-- Cinematic global, every event listened to, as many frames for each), no error, no Reload box. Off: its switches read
-- off at once, what it shows put away; on again: nothing made twice. In a fight: on for the first time as it ends, off
-- at once. A built-in profile that changes only it: at once too; one that changes another part: the box.
-- luacheck: push ignore 111 112 113 121 122
local client, phase, out = arg and arg[1] or "forever", arg and arg[2], arg and arg[3]
if phase == nil then client, phase, out = ... end
client = client or "forever"
local LUA = os.getenv("CINE_LUA") or "lua5.1"
local HELD = { "reloadKeepWindows", "xpLeft", "dragPanels", "handleFishing", "keyboardMap", "chatHistory", "wheelsOn", "wheelMarkerOn",
	"wheelMasterOn" }
local db = { resetKept = true, loadQoL = phase == "on" }
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function() rawset(_G, "CinematicDB", db) end)

-- What's there now: name -> how many.
local function There()
	local list = {}
	for key, value in pairs(ns) do if type(value) == "function" then list["ns." .. tostring(key)] = 1 end end
	for key in pairs(_G) do
		if type(key) == "string" and (key:find("^Cinematic") or key:find("^BINDING_NAME_CLICK Cinematic")) then list["_G." .. key] = 1 end
	end
	for _, frame in ipairs(wow.frames) do
		for event, on in pairs(frame._events or {}) do
			if on and event ~= "PLAYER_LOGIN" then list["event " .. event] = (list["event " .. event] or 0) + 1 end
		end
	end
	return list
end
if phase == "on" then
	-- (As the other load has had by then: a Vision nobody uses lets go of its events.)
	wow.Fire("PLAYER_REGEN_ENABLED")
	ns.BumpSettings()
	ns.SyncFeatureLoops()
	local f = assert(io.open(out, "w"))
	for key, n in pairs(There()) do f:write(key, "\t", n, "\n") end
	f:close()
	return print("wrote")
end

local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
local file = os.tmpname()
local pipe = io.popen(("%s Tools/offline/qolswitch.lua %s on %s 2>&1"):format(LUA, client, file))
local said = pipe:read("*a")
pipe:close()
Check(said:find("wrote", 1, true) ~= nil, "the load with it on", said:sub(-300))
local want = {}
for line in io.lines(file) do
	local key, n = line:match("^(.-)\t(%d+)$")
	if key then want[key] = tonumber(n) end
end
os.remove(file)

local fight, asked = false, 0
rawset(_G, "InCombatLockdown", function() return fight end)
local Show = ns.ShowPopup
ns.ShowPopup = function(which, ...) if which == ns.MODULES_RELOAD_POPUP then asked = asked + 1 end return Show(which, ...) end
for _, key in ipairs(HELD) do ns.db[key] = true end
local function On(text)
	Check(ns.ModuleLoaded("qol") and ns.ModuleWanted("qol") and asked == 0, text .. ": on, no Reload box", asked)
	for _, key in ipairs(HELD) do Check(ns.Setting(key) == true, text .. ": reads on: " .. key) end
end
local function Off(text)
	Check(not ns.ModuleLoaded("qol") and asked == 0, text .. ": off, no Reload box", asked)
	for _, key in ipairs(HELD) do Check(not ns.Setting(key) and ns.db[key] == true, text .. ": reads off, its own switch kept: " .. key) end
end
local warned = #wow.warnings
Off("left out")
Check(rawget(_G, "CinematicMarkerWheel") == nil, "left out: no wheel made")

-- In a fight first: nothing made till it's over.
fight = true
ns.FlipLoadPart("qol")
Check(ns.ModuleWanted("qol") and not ns.ModuleLoaded("qol") and rawget(_G, "CinematicMarkerWheel") == nil and asked == 0,
	"turned on in a fight: waits, nothing asked")
fight = false
wow.Fire("PLAYER_REGEN_ENABLED")
On("the fight over")
local now, missing = There(), {}
for key, n in pairs(want) do if (now[key] or 0) < n then missing[#missing + 1] = key .. " " .. (now[key] or 0) .. "/" .. n end end
table.sort(missing)
Check(#missing == 0, "all that's there with it on at login", table.concat(missing, ", "))
Check(rawget(_G, "CinematicMarkerWheel") ~= nil and rawget(_G, "CinematicCustomWheel8") ~= nil, "every wheel made")

local frames, wheels = #wow.frames, 0
local Apply = ns.ApplyWheelSwitches
ns.ApplyWheelSwitches = function() wheels = wheels + 1 return Apply() end
ns.FlipLoadPart("qol")
Off("off")
Check(wheels == 1, "off: the wheels' keys told", wheels)
Check(CinematicDB.loadQoL == false, "off: left out from the next login too")
ns.FlipLoadPart("qol")
On("on again")
Check(wheels == 2 and #wow.frames - frames < 5, "on again: nothing made twice", #wow.frames - frames)
Check(CinematicDB.moduleDefaults == nil, "on: no copy of its defaults kept")
fight = true
ns.FlipLoadPart("qol")
Off("off in a fight")
ns.FlipLoadPart("qol")
On("on again in the same fight")
fight = false
wow.Fire("PLAYER_REGEN_ENABLED")

ns.FlipLoadPart("qol")
ns.ProfilePartsPicked("Balanced")
On("Balanced picked, only it out")
ns.ProfilePartsPicked("Auto-Hide UI")
Check(asked == 1 and ns.ModuleLoaded("qol"), "Auto-Hide UI, every part out: one Reload box, all of them then", asked)
for i = warned + 1, #wow.warnings do Check(false, "a warning", wow.warnings[i]) end
print(fails == 0 and ("PASS qolswitch: %d checks"):format(tried) or ("FAIL qolswitch: %d of %d"):format(fails, tried))
-- luacheck: pop
if fails > 0 then os.exit(1) end
