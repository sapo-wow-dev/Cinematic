-- The settings answers kept for speed against the same asked live (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/keptanswers.lua <forever|retail>
-- 2026-12-28 (Tools/perf/ledger.md): ns.QuestMobsShowKept and ns.StyleOnKept (Core.lua's ns.FrameKept, a frame
-- at most) and Vitals' look (Atmosphere/LowHealth.lua's ns.vitalsLook, 0.25 s at most). Each setting they read
-- is flipped, CineMode, Quest Sense and the profile too: the kept answer must be the live one after each thing
-- that lets go of it, never later than its hold, and never kept with the settings window open. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local now, look = 1000, nil
local ns = setmetatable({}, { __newindex = function(t, k, v)
	if k ~= "Profiled" then return rawset(t, k, v) end
	rawset(t, k, function(name, fn)
		if name == "Vitals: apply" then
			local real = fn
			fn = function(d, l, ...) look = l return real(d, l, ...) end
		elseif name == "Vitals: health" then
			fn = function() return 0.3, true, false, false end
		elseif name == "Vitals" then
			rawset(t, "_vitalsUpdate", fn)
		end
		return v(name, fn)
	end)
end })
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		local chunk = assert(loadfile((line:gsub("\\", "/"))))
		local ok, err = pcall(chunk, "Cinematic", ns)
		if not ok then wow.Warn(line .. ": " .. tostring(err)) end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
GetTime = function() return now end
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local db = ns.db
local QUEST = { "any", "plate", "name", "mark", "target", "burst" }
local STYLES = { "general", "plateLayout", "handlePlateStyle", "plateCastStyle", "plateNameStyle", "lowHealthStyle" }
local function Bool(v) return v and true or false end
-- The first kept answer that isn't the live one, or nil.
local function Differs()
	for _, what in ipairs(QUEST) do
		local key = what ~= "any" and what or nil
		if Bool(ns.QuestMobsShowKept(key)) ~= Bool(ns.QuestMobsShow(key)) then return "quest " .. what end
	end
	for _, switch in ipairs(STYLES) do
		local key = switch ~= "general" and switch or nil
		if Bool(ns.StyleOnKept(key)) ~= Bool(ns.StyleOn(key)) then return "style " .. switch end
	end
end
local function NextFrame() now = now + 1 / 60 end

local SWITCHES = { "questVision", "questMobsMark", "questMobsPlate", "questMobsName", "targetQuestIcon", "questMarkBurst",
	"questSenseOnly", "questSense", "styleGeneral", "plateLayout", "handlePlateStyle", "handlePlates", "plateCastStyle",
	"plateNameStyle", "handleNames", "lowHealthStyle", "lowHealth" }
for _, how in ipairs({ "the next frame", "a settings bump", "FrameKeptDrop" }) do
	local bad, stale = nil, 0
	for _, key in ipairs(SWITCHES) do
		local was = db[key]
		for _, value in ipairs({ true, false }) do
			NextFrame()
			Differs() -- (every answer kept)
			db[key] = value
			if Differs() then stale = stale + 1 end
			if how == "the next frame" then NextFrame() elseif how == "a settings bump" then ns.settingsStamp = ns.settingsStamp + 1
			else ns.FrameKeptDrop() end
			local d = Differs()
			if d then bad = bad or (key .. "=" .. tostring(value) .. ": " .. d) end
		end
		db[key] = was
	end
	Check(not bad, ("%d switches flipped, after %s every kept answer is the live one%s"):format(#SWITCHES, how, bad and " (" .. bad .. ")" or ""))
	Check(stale > 0, ("...and within the frame it was kept (%d flips not seen yet: the check can fail)"):format(stale))
end
do
	local bad
	for _, sense in ipairs({ true, false }) do
		for _, cine in ipairs({ true, false }) do
			ns.questSensing, ns.lastCinematic = sense or nil, cine
			bad = bad or Differs()
		end
	end
	ns.questSensing = nil
	Check(not bad, "Quest Sense and CineMode on or off: seen in the same frame" .. (bad and " (" .. bad .. ")" or ""))
	local mine = ns.db
	Differs()
	ns.db = setmetatable({ questVision = false, styleGeneral = false }, { __index = mine })
	bad = Differs()
	ns.db = mine
	Check(not bad, "another profile: seen in the same frame" .. (bad and " (" .. bad .. ")" or ""))
end
do -- (kept: worked out once a frame; the old way: each time)
	local real, n = ns.QuestMobsShow, 0
	ns.QuestMobsShow = function(...) n = n + 1 return real(...) end
	NextFrame()
	for _ = 1, 40 do ns.QuestMobsShowKept("mark") end
	local kept = n
	n, ns.perfOld = 0, { questKept = true }
	for _ = 1, 40 do ns.QuestMobsShowKept("mark") end
	ns.perfOld = nil
	Check(kept == 1 and n == 40, ("40 plates in a frame: worked out %d time (the old way %d)"):format(kept, n))
	local canvases = ns.shownSettingsCanvases
	ns.shownSettingsCanvases, n = { [{}] = true }, 0
	NextFrame()
	for _ = 1, 40 do ns.QuestMobsShowKept("mark") end
	ns.shownSettingsCanvases = canvases
	Check(n == 40, ("the settings window open: asked each time (%d)"):format(n))
	ns.QuestMobsShow = real
	NextFrame()
end

-- Vitals' look: every setting of it, as its loop draws with it.
local KEYS = {}
for key in pairs(ns.DEFAULTS) do if key:find("^lowHealth") then KEYS[#KEYS + 1] = key end end
table.sort(KEYS)
db.lowHealth = true
ns.lastCinematic = true
local driver = CreateFrame("Frame")
local function Snap(old, dt)
	ns.perfOld = old and { vitalsLook = true } or nil
	now, look = now + (dt or 1 / 60), nil
	ns._vitalsUpdate(driver, 1 / 60)
	local out = {}
	if look then for _, key in ipairs(KEYS) do out[key] = look[key] end end
	ns.perfOld = nil
	return look and out
end
local function Same(a, b)
	if not (a and b) then return "nothing drawn" end
	for _, key in ipairs(KEYS) do if a[key] ~= b[key] then return ("%s %s, live %s"):format(key, tostring(a[key]), tostring(b[key])) end end
end
for _ = 1, 60 do Snap() end
Check(Same(Snap(), Snap(true)) == nil, ("Vitals' look, %d settings: the old way's"):format(#KEYS))
local function Flip(value)
	if type(value) == "boolean" then return not value end
	if type(value) == "number" then return value * 0.5 + 0.07 end
end
for _, how in ipairs({ "within its hold", "a settings bump", "RefreshLowHealth" }) do
	local bad, n, stale = nil, 0, 0
	for _, key in ipairs(KEYS) do
		local was, other = db[key], Flip(db[key])
		if other ~= nil and key ~= "lowHealth" and key ~= "lowHealthEdges" and not key:find("Test") then
			n = n + 1
			Snap() Snap()
			db[key] = other
			local dt
			if how == "within its hold" then
				local before = Snap()
				if before and before[key] ~= nil and before[key] == was and was ~= other then stale = stale + 1 end
				dt = 0.26
			elseif how == "a settings bump" then ns.BumpSettings()
			else ns.RefreshLowHealth() end
			local kept = Snap(false, dt)
			local d = Same(kept, Snap(true))
			if d and d ~= "nothing drawn" then bad = bad or (key .. ": " .. d) end
			if d == "nothing drawn" then n = n - 1 end
			db[key] = was
			ns.RefreshLowHealth()
		end
	end
	Check(not bad and n > 20, ("%d Vitals settings changed, %s: the look is the live one%s"):format(n, how, bad and " (" .. bad .. ")" or ""))
	if how == "within its hold" then Check(stale > 10, ("...and kept until then (%d not seen the next frame)"):format(stale)) end
end
do -- (each theme, put on while it draws)
	local was, bad, n = db.lowHealthTheme, nil, 0
	for _, theme in ipairs(ns.LOW_HEALTH_THEMES) do
		db.lowHealthTheme = theme.key
		ns.RefreshLowHealth()
		local d = Same(Snap(), Snap(true))
		n = n + 1
		if d then bad = bad or (theme.key .. ": " .. d) end
	end
	db.lowHealthTheme = was
	ns.RefreshLowHealth()
	Check(not bad, ("%d themes put on: the look is the live one from the first frame%s"):format(n, bad and " (" .. bad .. ")" or ""))
end
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
