-- A settings page whose build stops partway is put back, not left half made
-- (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/lazypagefail.lua [forever|retail] < /dev/null
-- 2026-11-29, a GamepadXIV player: the game stopped the HUD and Nameplates
-- builds with "script ran too long" (the settings open, gamepad UI on). The
-- page was marked made before its build ran, so it stayed half made: its icons
-- ran ns.PickFramesIcon with panel nil (Options.lua:9401), PickPlatesIcon
-- called a local never set (11109), and the page's FirstShow ran itself
-- through a hooked OnShow till the C stack overflowed. Here the stop is
-- ns.PageBuildStep (at the start of each widget maker) raising on its Nth
-- call inside the build, both made when opened and made ahead (its coroutine).
-- Checks: Make says it failed, the ns calls it set are back as before, its
-- icons and sections do nothing, a hooked OnShow runs once, the note shows,
-- and a page that finishes is as before. PASS or FAIL.

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
ns.ReportError = function() end -- (the stand-in's report of the stop: expected here)

local function Waiting(name)
	for _, entry in ipairs(ns.lazySettingsPages or {}) do
		if entry.name == name then return entry end
	end
end

-- The game stopping a build: the Nth ns.PageBuildStep from now raises.
local realStep = ns.PageBuildStep
local function StopAt(n)
	local calls = 0
	ns.PageBuildStep = function(...)
		calls = calls + 1
		if calls == n then error("script ran too long (offline stand-in)") end
		return realStep(...)
	end
	return function() ns.PageBuildStep = realStep return calls end
end
local function Try(name, fn, ...)
	local ok, err = pcall(fn, ...)
	Check(name, ok, err)
end

-- 1: HUD, opened (made at once), stopped partway.
local hud = Waiting("HUD")
Check(client .. ": 1 HUD waits to be made", hud and not hud.made)
if hud then
	local canvas = hud.canvas
	local before = ns.PickFramesIcon
	-- (Someone else hooking the page's OnShow before it's made: GetScript
	-- then hands back a wrapper that isn't FirstShow, as in game.)
	local hooked = 0
	local first = canvas:GetScript("OnShow")
	canvas:SetScript("OnShow", function(self, ...)
		hooked = hooked + 1
		if hooked > 50 then error("C stack overflow (offline stand-in)") end
		return first(self, ...)
	end)
	local stop = StopAt(30)
	local okShow, errShow = pcall(canvas:GetScript("OnShow"), canvas)
	local steps = stop()
	Check(client .. ": 1 the build was stopped partway", hud.failed == true, "steps " .. steps)
	Check(client .. ": 1 opening it doesn't loop", okShow and hooked == 1, tostring(errShow) .. ", ran " .. hooked)
	Check(client .. ": 1 ns.PickFramesIcon is back as before", ns.PickFramesIcon == before, tostring(ns.PickFramesIcon))
	Check(client .. ": 1 Make says it isn't made", hud.Make("again") == false)
	Check(client .. ": 1 the note says to /reload", canvas.buildFailedNote and canvas.buildFailedNote:IsShown())
	for i, tab in ipairs(canvas.hubTabs or {}) do
		if tab.onSelect then Try(client .. ": 1 icon " .. i .. " (" .. tostring(tab.name) .. ") picked", tab.onSelect) end
	end
	Try(client .. ": 1 a section opened from elsewhere", function() ns.OpenFramesSection("target") end)
	hooked = 0
	local okAgain = pcall(canvas:GetScript("OnShow"), canvas)
	Check(client .. ": 1 opened again: runs once", okAgain and hooked == 1, "ran " .. hooked)
end

-- 2: Nameplates, opened from its icon, stopped partway.
local plates = Waiting("Nameplates")
Check(client .. ": 2 Nameplates waits to be made", plates and not plates.made)
if plates then
	local before = ns.PickPlatesIcon
	local stop = StopAt(25)
	local tabs = plates.canvas.hubTabs or {}
	local okPick, errPick = true, nil
	for _, tab in ipairs(tabs) do
		if tab.onSelect then
			okPick, errPick = pcall(tab.onSelect)
			break
		end
	end
	local steps = stop()
	Check(client .. ": 2 the build was stopped partway", plates.failed == true, "steps " .. steps)
	Check(client .. ": 2 its icon picked: no error", okPick, errPick)
	Check(client .. ": 2 ns.PickPlatesIcon is back as before", ns.PickPlatesIcon == before)
	for i, tab in ipairs(tabs) do
		if tab.onSelect then Try(client .. ": 2 icon " .. i .. " picked again", tab.onSelect) end
	end
end

-- 3: Nameplate Style, made ahead (its coroutine), stopped partway, then opened.
local style = Waiting("Nameplate Style")
Check(client .. ": 3 Nameplate Style waits to be made", style and not style.made)
if style then
	local stop = StopAt(10)
	style.Make("ahead (lazypagefail)", true)
	local okFinish, finished = pcall(style.Make, "opened")
	local steps = stop()
	Check(client .. ": 3 the build was stopped partway", style.failed == true, "steps " .. steps)
	Check(client .. ": 3 finishing it says it isn't made", okFinish and finished == false, tostring(finished))
	Check(client .. ": 3 the note says to /reload", style.canvas.buildFailedNote ~= nil)
	for i, tab in ipairs(style.canvas.hubTabs or {}) do
		if tab.onSelect then Try(client .. ": 3 tab " .. i .. " picked", tab.onSelect) end
	end
end

-- 4: a page that finishes: made, no note.
local hover = Waiting("Hover Groups")
if hover then
	local okMake, made = pcall(hover.Make, "lazypagefail")
	Check(client .. ": 4 Hover Groups made in full", okMake and made == true and not hover.failed, tostring(made))
	Check(client .. ": 4 no note", hover.canvas.buildFailedNote == nil)
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
