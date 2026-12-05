-- The minimap dot sweep's start spread over frames (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/sweepbegin.lua < /dev/null
-- /perf 2026-12-04, recording qd592: muting the minimap's children as a sweep
-- began took 4.3-4.7 ms every sweep (each 4 s), and with the known spots a
-- 5.5-7.1 ms frame. Now (UI/NodeSweep.lua cursor.Begin) the muting stops
-- for the frame once cursor.BEGIN_MS is used and goes on next frame, and the
-- known spots have a frame of their own. Checked, 400 mouse-taking children
-- on the minimap and a pretend clock (each look at it 0.01 ms on):
--   1. the muting spread: no frame mutes past its share, all muted at the end;
--   2. cut off half way (the minimap coming up): every child muted so far
--      gets its mouse back, none left muted;
--   3. a sweep to its end: every child's mouse back as it was.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local clock = 0
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetBuildInfo = function() return "1.60.1", "71139", "", 16001 end
	C_QuestLog = C_QuestLog or {}
	C_QuestLog.GetQuestsOnMap = C_QuestLog.GetQuestsOnMap or function() return {} end
	Minimap.AdjustPointsOffset = Minimap.AdjustPointsOffset or function() end
	Minimap.SetIconScale = Minimap.SetIconScale or function() end
end)
debugprofilestop = function() clock = clock + 0.01 return clock end
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- 400 children taking clicks and motion, each counting how often it was set.
local kids = {}
for i = 1, 400 do
	local kid = CreateFrame("Frame", nil, Minimap)
	kid._click, kid._motion = true, i % 2 == 0
	kid.IsMouseClickEnabled = function(self) return self._click end
	kid.IsMouseMotionEnabled = function(self) return self._motion end
	kid.SetMouseClickEnabled = function(self, on) self._click = on end
	kid.SetMouseMotionEnabled = function(self, on) self._motion = on end
	kids[i] = kid
end
local function Muted()
	local n = 0
	for _, kid in ipairs(kids) do if not kid._click then n = n + 1 end end
	return n
end
local function AllBack()
	for i, kid in ipairs(kids) do
		if kid._click ~= true or kid._motion ~= (i % 2 == 0) then return false, i end
	end
	return true
end
-- luacheck: push ignore 121 122
Minimap.GetLeft = function() return 100 end
Minimap.GetBottom = function() return 100 end
Minimap.GetWidth = function() return 198 end
Minimap.GetEffectiveScale = function() return 1 end
Minimap.GetNumPoints = function() return 1 end
Minimap.GetPoint = function() return "TOPRIGHT", UIParent, "TOPRIGHT", 0, 0 end
GetCursorPosition = function() return 500, 500 end
-- luacheck: pop

local driver = ns.cursorSweepDriver
local step = driver and driver:GetScript("OnUpdate")
Check("the sweep's driver and test start are there", step ~= nil and ns.StartCursorSweepForTest ~= nil)
if not step then print(fails .. " FAILED") return end
local function Frame()
	if driver:IsShown() then step(driver, 0.016) end
end

-- 1. The muting spread over frames, each within its share.
local share = ns.cursorSweepBeginMs or 1.5
ns.StartCursorSweepForTest(false)
local frames, worst, before = 0, 0, 0
while Muted() < #kids and frames < 50 do
	local at = clock
	Frame()
	frames = frames + 1
	worst = math.max(worst, clock - at)
	if Muted() == before then break end
	before = Muted()
end
Check("1. all 400 muted", Muted() == #kids, Muted())
Check("1. over more than one frame", frames > 1, frames)
-- (Its share and a few looks past it: the last child's checks before it stops.)
Check("1. no frame's muting far past its share", worst <= share + 0.2, ("%.2f ms"):format(worst))
for _ = 1, 400 do Frame() end -- (to its end, or stopped)
local ok, which = AllBack()
Check("3. after the sweep: every child's mouse back", ok, which)
local busy, job = ns.MinimapSweepBusy()
Check("3. the sweep over", not busy and not job, tostring(busy) .. " " .. tostring(job))

-- 2. Cut off half way through the muting.
ns.StartCursorSweepForTest(false)
Frame()
local part = Muted()
Check("2. half way: some muted, not all", part > 0 and part < #kids, part)
ns.EndCursorSweep("cut off for the test")
ok, which = AllBack()
Check("2. cut off: every child's mouse back at once", ok, which)
for _ = 1, 20 do Frame() end
ok, which = AllBack()
Check("2. and still back after the job's next frames (none muted later)", ok, which)
busy, job = ns.MinimapSweepBusy()
Check("2. the sweep over", not busy and not job, tostring(busy) .. " " .. tostring(job))

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
