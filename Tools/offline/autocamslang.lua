-- Camera > Auto Cams in another language: every slider reads in it, not in English (bug B242, 2026-12-27: the yards and
-- seconds were looked up as the file ran, before Locales.lua sets the language):
--   python -I Tools/offline/run.py Tools/offline/autocamslang.lua [forever|retail] [deDE|...] < /dev/null
-- Says PASS or FAIL per check; exit 1 on any FAIL.
-- luacheck: ignore 111 112 113 121 122 143
local client, locale = arg and arg[1] or "forever", arg and arg[2] or "deDE"
local timers = {}
local function RunTimers()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
end
-- (What the file read of L before the language was set: Locales.lua makes ns.L, the misses come here.)
local early, set = {}, false
local ns = dofile("Tools/offline/load.lua")(client, nil, function(_, ns)
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true, language = locale })
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	setmetatable(ns, { __newindex = function(t, k, v)
		if k == "L" and type(v) == "table" then
			setmetatable(v, { __index = function(_, key)
				local at = not set and debug.getinfo(2, "S")
				if at and at.source:find("AutoCamsPage", 1, true) then early[key] = true end
				return key
			end })
		end
		rawset(t, k, v)
	end })
end)
set = true
RunTimers()
local failed, passed = 0, 0
local function Check(ok, text)
	if ok then passed = passed + 1 else failed = failed + 1 print("FAIL " .. text) end
end
Check(ns.locale == locale and ns.L["%d yards"] ~= "%d yards", "the language is " .. locale .. " (" .. tostring(ns.locale) .. ")")

-- Every slider the page makes: its key, and how it reads its least value.
local reads, count = {}, 0
local kit = ns.lowHealthKit
local Slider = kit.Slider
kit.Slider = function(parent, key, label, least, most, step, fmt, ...)
	if type(key) == "string" and fmt then
		if not reads[key] then count = count + 1 end
		reads[key] = type(fmt) == "function" and fmt(most) or fmt:format(most)
	end
	return Slider(parent, key, label, least, most, step, fmt, ...)
end
local db = ns.GetDB()
db.cameraModes, db.cameraAuto, db.cameraScenes, db.cameraTriggers, db.cameraScriptsPage = true, true, true, true, true
ns.OpenOptions("Camera/Cameras")
RunTimers()
if not ns.autoCams then ns.MakeLazyPages("autocamslang") end
RunTimers()
for _, cam in ipairs({ "afk", "cozy", "vista", "fish", "flight", "walk", "run", "indoor", "quest", "chat" }) do
	ns.autoCams.Show("camera", cam)
	RunTimers()
end
kit.Slider = Slider

local L = ns.L
for key, want in pairs({ idleZoomDistance = L["%d yards"]:format(40), vistaZoomDistance = L["%d yards"]:format(40),
	cozyZoomClose = L["%.1f yards"]:format(20), questCamDistance = L["%.1f yards"]:format(10),
	chatCamDistance = L["%.1f yards"]:format(10), taxiFlyByEvery = L["%d sec"]:format(300),
	chatCamQuiet = L["%d sec"]:format(30), idleOrbitDelay = L["%d sec"]:format(300) }) do
	Check(reads[key] == want, ("%s reads %s, not %s"):format(key, want, tostring(reads[key])))
end
for key, text in pairs(reads) do
	Check(not text:find("%f[%a]yards?%f[%A]"), key .. " has no English yards: " .. text)
end
for text in pairs(early) do
	Check(L[text] == text, "read before the language was set, so English for good: " .. text)
end
print(("%s %s %s: %d passed, %d failed, %d sliders"):format(failed == 0 and "ALL PASS" or "FAILED", client, locale, passed, failed, count))
os.exit(failed == 0 and 0 or 1)
