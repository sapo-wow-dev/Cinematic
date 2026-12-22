-- A plate with a raid marker kept over its unit doesn't sleep (offline, Lua
-- 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/platesleepmarker.lua <forever|retail>
-- Plates/PlateSleep.lua hides the game's unit frame of a plate showing nothing;
-- Effects' kept raid marker sits on that frame, so it went with it, and with a
-- plate up the game draws no mark of its own (run qc838 2026-12-09: a
-- Stormwind Guard's mark gone 3.8 s, then 7.7 s, as its name faded out).
-- Checked through the real PlateSleep.Decide and Effects' ns.SetPlateAlpha:
--   a marked plate showing nothing else stays awake, its frame shown;
--   an unmarked one sleeps, its frame hidden (sleeping as before);
--   the Raid marker row unticked: the marked plate sleeps too (nothing kept);
--   a plate asleep, then marked: woken as its marker is kept (frame shown,
--   ours shown at full);
--   ns.perfOld.sleepMarker (the old way): the marked plate sleeps, the bug.
-- PASS or FAIL.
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
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local sleep = ns.plateSleep
Check(sleep and sleep.Decide and ns.PlateMarkerKept ~= nil and ns.SetPlateAlpha ~= nil,
	"PlateSleep, ns.PlateMarkerKept and ns.SetPlateAlpha found")
if not (sleep and sleep.Decide and ns.PlateMarkerKept) then return print("1 FAILED") end

ns.Reachable = function() return true end
ns.db.handlePlates = true
sleep.mode = "hide"
local rowTicked = true
ns.PlateRowWanted = function(key) if key == "PartMarker" then return rowTicked end return true end
InCombatLockdown = function() return false end -- luacheck: ignore 111 121
UnitAffectingCombat = function() return false end -- luacheck: ignore 111 121
C_NamePlate = C_NamePlate or {} -- luacheck: ignore 111 121
C_NamePlate.GetNamePlateForUnit = function() return nil end -- luacheck: ignore 122 (no target or mouseover plate)
GetRaidTargetIndex = function() return nil end -- luacheck: ignore 111 121 (retail's stand-in: the shown icon decides here)

-- A region with shown/alpha that keeps what it's told.
local function Region(shown)
	local r = { shown = shown, a = 1 }
	function r:IsShown() return self.shown end
	function r:Show() self.shown = true end
	function r:Hide() self.shown = false end
	function r:SetShown(on) self.shown = on and true or false end
	function r:GetAlpha() return self.a end
	function r:SetAlpha(a) self.a = a end
	return r
end
-- A plate: its unit frame, with the game's RaidTargetFrame (shown when marked).
local count = 0
local function Plate(marked)
	count = count + 1
	local frame = CreateFrame("Frame")
	frame.unit = "nameplate" .. count
	local game = Region(marked)
	game.RaidTargetIcon = Region(true)
	game.RaidTargetIcon.GetTexture = function() return "Interface\\TargetingFrame\\UI-RaidTargetingIcons" end
	game.RaidTargetIcon.GetTexCoord = function() return 0, 0.25, 0, 0.25 end
	game.GetRegions = function(self) return self.RaidTargetIcon end
	frame.RaidTargetFrame = game
	-- (A health bar with no lone highlight: Effects' FadeBarHighlight finds nothing to do.)
	frame.healthBar = { GetRegions = function() end, cinematicLoneRegions = {} }
	local plate = { UnitFrame = frame, namePlateUnitToken = frame.unit }
	frame:Show()
	return plate, frame
end
local function FrameShown(frame) return frame:IsShown() and true or false end

-- 1: marked, showing nothing else: awake.
local plate, frame = Plate(true)
sleep.Decide(plate, 0, 0, 0)
Check(not ns.PlateAsleep(plate) and FrameShown(frame), ("marked plate showing nothing else: awake %s, frame shown %s")
	:format(tostring(not ns.PlateAsleep(plate)), tostring(FrameShown(frame))))
ns.SetPlateAlpha(plate, 0)
local ours = frame.cinematicMarker
Check(ours ~= nil and ours:IsShown() and ours:GetAlpha() == 1, ("its kept marker shown at full: %s, alpha %s")
	:format(tostring(ours and ours:IsShown()), tostring(ours and ours:GetAlpha())))

-- 2: unmarked: sleeps as before.
local plain, plainFrame = Plate(false)
sleep.Decide(plain, 0, 0, 0)
Check(ns.PlateAsleep(plain) and not FrameShown(plainFrame), "unmarked plate showing nothing: asleep, frame hidden")

-- 3: the Raid marker row unticked: nothing kept, it sleeps.
rowTicked = false
local unkept, unkeptFrame = Plate(true)
sleep.Decide(unkept, 0, 0, 0)
Check(ns.PlateAsleep(unkept) and not FrameShown(unkeptFrame), "Raid marker row unticked: the marked plate sleeps")
rowTicked = true

-- 4: asleep, then marked: woken as its marker is kept.
local later, laterFrame = Plate(false)
sleep.Decide(later, 0, 0, 0)
Check(ns.PlateAsleep(later), "a plate asleep before it's marked")
laterFrame.RaidTargetFrame.shown = true -- (the game marks it; RAID_TARGET_UPDATE reaches its frame)
ns.SetPlateAlpha(later, 0)
local laterOurs = laterFrame.cinematicMarker
Check(not ns.PlateAsleep(later) and FrameShown(laterFrame) and laterOurs ~= nil and laterOurs:IsShown(),
	("marked while asleep: woken %s, frame shown %s, ours shown %s"):format(tostring(not ns.PlateAsleep(later)),
	tostring(FrameShown(laterFrame)), tostring(laterOurs and laterOurs:IsShown())))

-- 5: the old way (ns.perfOld.sleepMarker): the marked plate sleeps, its mark hidden with it.
ns.perfOld = { sleepMarker = true }
local old, oldFrame = Plate(true)
sleep.Decide(old, 0, 0, 0)
Check(ns.PlateAsleep(old) and not FrameShown(oldFrame), "old way: the marked plate sleeps, its frame (and mark) hidden")
ns.perfOld = nil

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
