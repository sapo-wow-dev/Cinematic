-- Settings pages made with Forever's gamepad UI on (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/gamepadpages.lua < /dev/null
-- A player's log, 2026-11-26 (Gamepad XIV thread): with the gamepad UI on,
-- opening the HUD page took 19 s and the game stopped it half made ("script
-- ran too long"); Nameplates 19.7 s, Card Vision 11.5 s. The game's
-- SmartNavigation hooks CreateFrame: each frame made inside an open panel has
-- it look over every button in that panel (SmartNavigation.lua UpdateParent >
-- RefreshButtonGroups > Utility.FindButtonGroups). Now a page is made with its
-- canvas off the window (Options.lua lazyPages.OffNav): one look, not one a
-- frame. Also a C stack overflow (x15 in that log): a lazy page's first OnShow
-- called a hooked OnShow that called it again. PASS or FAIL per check.
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")

local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. " (" .. tostring(got) .. ")")
end

Check("hooks there", type(ns.LazyPageBody) == "function" and type(ns.BuildOffNav) == "function", true)
if type(ns.LazyPageBody) ~= "function" or type(ns.BuildOffNav) ~= "function" then os.exit(1) end

-- The settings window, open with the gamepad UI: SmartNavigation's active
-- panel, and its CreateFrame hook as the game has it (a look over the panel
-- for each frame made with a parent inside it).
local settings = CreateFrame("Frame", "OfflineSettingsPanel")
local container = CreateFrame("Frame", nil, settings)
local looks = 0
local nav = { activePanels = { { frame = settings } } }
local function InPanel(frame)
	while frame do
		if frame == settings then return true end
		frame = frame:GetParent()
	end
	return false
end
local realCreate = CreateFrame
local function HookedCreate(kind, name, parent, template)
	local frame = realCreate(kind, name, parent, template)
	if parent and #nav.activePanels > 0 and InPanel(parent) then looks = looks + 1 end
	return frame
end
CreateFrame = HookedCreate -- luacheck: ignore
rawset(_G, "SmartNavigation", nav)

local FRAMES = 300
local function Build(canvas)
	local made = 0
	local box = CreateFrame("Frame", nil, canvas)
	for i = 1, FRAMES do
		local row = CreateFrame("Button", nil, i % 2 == 0 and box or canvas)
		CreateFrame("Frame", nil, row)
		made = made + 2
	end
	return made
end

-- Control: made in place, the old way: a look per frame.
local plain = CreateFrame("Frame", nil, container)
looks = 0
Build(plain)
Check("control: made inside the window, a look per frame", looks > FRAMES, true)

-- 1. A page opened (its first OnShow): made off the window.
local canvas = CreateFrame("Frame", nil, container)
local built = false
ns.LazyPageBody(canvas, "Offline page", function()
	Build(canvas)
	Check("made off the window: no parent while it's made", canvas:GetParent() == nil, true)
	built = true
end)
looks = 0
canvas:GetScript("OnShow")(canvas)
Check("page made", built, true)
Check("page made with the gamepad UI: one look, not one a frame", looks, 1)
Check("page back in the window", canvas:GetParent() == container, true)

-- 2. Made ahead in steps, then finished when opened: still a look a step at most.
local ahead = CreateFrame("Frame", nil, container)
local MakeAhead = ns.LazyPageBody(ahead, "Offline ahead", function()
	for _ = 1, 5 do
		Build(ahead)
		if ns.PageBuildStep then ns.PageBuildStep(true) end
	end
end)
looks = 0
MakeAhead("ahead", true)
MakeAhead("opened") -- (finishes the job there and then)
Check("made ahead then finished: a look a step at most", looks <= 6, true)
Check("made ahead: back in the window", ahead:GetParent() == container, true)

-- 3. With no gamepad UI panels open: made in place (nothing moved).
nav.activePanels = {}
local still = CreateFrame("Frame", nil, container)
local parentWhileMade
ns.LazyPageBody(still, "Offline still", function() parentWhileMade = still:GetParent() end)
still:GetScript("OnShow")(still)
Check("no gamepad panels: made in place", parentWhileMade == container, true)

-- 4. A build that errors: the canvas still goes back.
nav.activePanels = { { frame = settings } }
local broken = CreateFrame("Frame", nil, container)
local ok = pcall(ns.BuildOffNav, broken, function() error("boom") end)
Check("an error in the build is passed on", ok, false)
Check("an error in the build: canvas back in the window", broken:GetParent() == container, true)

-- 5. The C stack overflow: the build sets no OnShow, and the game hooks the
-- page's OnShow (as the gamepad UI does). GetScript hands back the hooked
-- caller, which calls the first OnShow again.
local hooked = CreateFrame("Frame", nil, container)
ns.LazyPageBody(hooked, "Offline hooked", function() end)
local hookRuns = 0
hooked:HookScript("OnShow", function() hookRuns = hookRuns + 1 end)
local okShow, err = pcall(hooked:GetScript("OnShow"), hooked)
Check("hooked OnShow, build set none: no stack overflow", okShow, true)
if not okShow then print("  " .. tostring(err)) end
Check("hooked OnShow: the hook still ran", hookRuns >= 1, true)

-- 6. A build that sets the page's own OnShow: that runs straight after, once.
local own = CreateFrame("Frame", nil, container)
local ownRuns = 0
ns.LazyPageBody(own, "Offline own", function()
	own:SetScript("OnShow", function() ownRuns = ownRuns + 1 end)
end)
own:GetScript("OnShow")(own)
Check("page's own OnShow ran once after it was made", ownRuns, 1)

CreateFrame = realCreate -- luacheck: ignore
rawset(_G, "SmartNavigation", nil)
if #wow.warnings > 0 then
	for _, warning in ipairs(wow.warnings) do print("warning: " .. warning) end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
