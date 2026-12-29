-- Settings > More > Distance unit (Locales/meters.lua): with Meters picked and Cinematic in English no text of ours says
-- yards; with Yards, or in another language, nothing changes:
--   python -I Tools/offline/run.py Tools/offline/distanceunit.lua [forever|retail] [yards|meters] [enUS|deDE|...]
-- Says FAIL per finding; exit 1 on any. What it checks:
--   code   (every run) each text with yd / yard / yards the addon's files look up has its line in Locales/meters.lua,
--          each line there is still in the code, with the same % formats
--   early  a yards text looked up before the unit and language are set, and not looked up again (or translated in place)
--          after: it stays as it was
--   row    on the Settings page in English only, right under Language, picks saved, the popup only for a new choice
-- luacheck: ignore 111 112 113 121 122 143
local client, unit, locale = arg and arg[1] or "forever", arg and arg[2] or "meters", arg and arg[3] or "enUS"
local failed, passed = 0, 0
local function Check(ok, text)
	if ok then passed = passed + 1 else failed = failed + 1 print("FAIL " .. text) end
end
local function HasYards(text)
	text = text:lower()
	return text:find("%f[%a]yards?%f[%A]") ~= nil or text:find("%f[%a]yd%f[%A]") ~= nil
end
local function Formats(text)
	local out = {}
	for each in text:gmatch("%%[%d%.%+]*[%a%%]") do out[#out + 1] = each end
	return table.concat(out, " ")
end

local timers = {}
local function RunTimers()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
end
local early, set = {}, false -- (early: text -> the files that looked it up too soon)
local METERS
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function(_, ns)
	-- (Every part loaded: a part's file runs before the language is set too.)
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true, language = locale, distanceUnit = unit == "meters" and unit or nil })
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	setmetatable(ns, { __newindex = function(t, k, v)
		if k == "L" and type(v) == "table" then
			setmetatable(v, { __index = function(_, key)
				if not set and type(key) == "string" and HasYards(key) then
					local at = debug.getinfo(2, "Sl")
					early[key] = (at and at.short_src or "?") .. ":" .. (at and at.currentline or 0)
				end
				return key
			end })
		elseif k == "METERS" then
			METERS = v
		elseif k == "OnLanguage" then
			-- (The first list to run: the language is set from here on.)
			rawset(t, k, v)
			v(function() set = true end)
			return
		end
		rawset(t, k, v)
	end })
end)
RunTimers()

-- The code --------------------------------------------------------------------------------------
local meters = {}
METERS(meters)
local files, code = {}, {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", ""):gsub("\\", "/")
	if line:find("%.lua$") and not line:find("^#") and not line:find("^Locales/") and not line:find("^Changelog") then
		files[#files + 1] = line
	end
end
for _, path in ipairs(files) do
	local f = io.open(path, "rb")
	if f then
		-- (A long text written in pieces: joined.)
		code[path] = f:read("*a"):gsub('"%s*%.%.%s*"', "")
		f:close()
	end
end
local all = {}
for path, text in pairs(code) do
	all[#all + 1] = text
	for key in text:gmatch('L%["([^"\n]-)"%]') do
		if HasYards(key) then Check(meters[key], ("%s: no line in Locales/meters.lua for %q"):format(path, key)) end
	end
end
-- (Tables of plain texts, looked up later.)
for _, path in ipairs({ "UI/RuleCatalog.lua", "Camera/CameraScriptsPage.lua" }) do
	for line in code[path]:gmatch("[^\n]+") do
		if not line:find("^%s*%-%-") then
			for key in line:gmatch('"([^"]*)"') do
				if HasYards(key) and (key:find("^%u") or key:find("%.$")) then
					Check(meters[key], ("%s: no line in Locales/meters.lua for %q"):format(path, key))
				end
			end
		end
	end
end
all = table.concat(all, "\n")
local lines = 0
for key, text in pairs(meters) do
	lines = lines + 1
	Check(all:find('"' .. key .. '"', 1, true), ("Locales/meters.lua: %q isn't in the code any more"):format(key))
	Check(Formats(key) == Formats(text), ("Locales/meters.lua: other formats in %q"):format(text))
	Check(HasYards(key) and not HasYards(text), ("Locales/meters.lua: still yards: %q"):format(text))
end

-- What's in use ---------------------------------------------------------------------------------
local L = ns.L
local english = locale == "enUS"
Check(ns.METERS == nil, "Locales/meters.lua's texts are let go of")
for key, text in pairs(meters) do
	if english and unit == "meters" then Check(L[key] == text, ("%q reads %q"):format(key, L[key]))
	elseif english then Check(L[key] == key, ("in yards, %q reads %q"):format(key, L[key]))
	else Check(L[key] ~= text or not L[key]:find("meter"), ("%s: %q reads %q"):format(locale, key, L[key])) end
end

-- A text looked up too soon is kept somewhere as it was: any table of ns that still holds it.
local seen, where = {}, {}
local function Walk(t, path, depth)
	if seen[t] or depth > 14 or t == L then return end
	seen[t] = true
	for k, v in next, t do
		if type(v) == "string" and early[v] and L[v] ~= v then
			where[v] = path .. "." .. tostring(k)
		elseif type(v) == "table" and type(rawget(v, 0)) ~= "userdata" then
			Walk(v, path .. "." .. tostring(k), depth + 1)
		end
	end
end
Walk(ns, "ns", 0)
for key, at in pairs(early) do
	if L[key] ~= key then
		Check(not where[key], ("%s read %q too soon, still so at %s"):format(at, key, tostring(where[key])))
		if not where[key] then print(("note: %s reads %q early, not kept in ns"):format(at, key)) end
	end
end

-- The row ---------------------------------------------------------------------------------------
local popups = {}
ns.ShowPopup = function(which) popups[#popups + 1] = which end
ns.OpenOptions("CineMode")
RunTimers()
ns.MakeLazyPages("distanceunit")
RunTimers()
local row, language
for _, frame in ipairs(wow.frames) do
	local text = frame.label
	if text == "Distance unit" and frame.list then row = frame end
	if text == L["Language"] and frame.list then language = frame end
end
if english then
	Check(row and language, "the Distance unit and Language rows are there")
	if row and row.picks then
		local yards, m = row.picks.buttons[1], row.picks.buttons[2]
		local other, same = unit == "meters" and yards or m, unit == "meters" and m or yards
		Check(row.picks.buttons[1].value == "yards" and m.value == "meters", "Yards, then Meters")
		other:GetScript("OnClick")(other)
		Check((CinematicDB.distanceUnit or "yards") == other.value, "the other one is saved")
		Check(#popups == 1 and popups[1] == "CINEMATIC_DISTANCE_RELOAD", "it asks to reload")
		same:GetScript("OnClick")(same)
		Check((CinematicDB.distanceUnit or "yards") == unit, "and back")
		Check(#popups == 1, "back to the one in use: nothing to reload")
		Check(StaticPopupDialogs.CINEMATIC_DISTANCE_RELOAD ~= nil, "the popup exists")
	else
		Check(false, "the row's two picks")
	end
else
	Check(language and not row, "no Distance unit row in " .. locale)
end

-- The game test's own step 2 on the mock game: it opens what has distances on it (its first run, q456f, didn't).
if english and unit == "meters" then
	local test
	ns.TestKit = { Define = function(def) test = def end }
	assert(loadfile("Dev/DistanceUnitTest.lua"))("Cinematic", ns)
	local r = {}
	function r:Log(text) print("  game test: " .. text) end
	function r:Set(key, value) ns.GetDB()[key] = value end
	function r:Sleep() RunTimers() end
	function r:Shot() end
	function r:Verdict(ok, text) Check(ok, "the game test: " .. text) return ok end
	function r:Fail(text) Check(false, "the game test: " .. text) end
	-- (The settings window: the canvas last opened stands in for it.)
	local open, byKey = ns.OpenOptions, ns.OpenSettingByKey
	SettingsPanel = CreateFrame("Frame")
	local function Stand(name)
		local canvas = ns.settingsCanvases[name] or ns.settingsCanvases["CineMode"]
		canvas:Show()
		ns.MakeLazyPages("distanceunit", { { canvas = canvas } })
		RunTimers()
		SettingsPanel.GetChildren = function() return canvas end
	end
	ns.OpenOptions = function(name, ...) open(name, ...) Stand(name) end
	ns.OpenSettingByKey = function(...) byKey(...) Stand("CineMode") end
	ns.RangeHintChoices = function() return { { value = 133, spell = 133, text = "Fireball" } } end -- (the mock has no bars)
	-- (The page's Range slider, which says the distance, asks for the spell in use and a client that tells how far: 2026-12-29.)
	ns.RangeHintChosenSpell = function() return 133 end
	test.steps[2].run(r)
end

print(("%s %s %s %s: %d passed, %d failed, %d texts"):format(failed == 0 and "ALL PASS" or "FAILED", client, unit, locale, passed,
	failed, lines))
os.exit(failed == 0 and 0 or 1)
