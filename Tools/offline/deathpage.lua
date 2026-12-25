-- Death Vision's page (2026-12-25): its switches, its link to the Scenes page's Die row, its picture's loop, and
-- the update's flag:
--   python -I Tools/offline/run.py Tools/offline/deathpage.lua [forever|retail] < /dev/null
-- PASS or FAIL per check. (What dying shows: deathpagematrix.lua.)
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local players = {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stand)
	GetTime = function() return now end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	local Create = CreateFrame
	CreateFrame = function(...)
		local frame = Create(...)
		if tostring(debug.getinfo(2, "S").source):find("DeathVision", 1, true) then players[#players + 1] = frame end
		return frame
	end
	return stand
end)
local db = ns.db
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
db.enabled, db.cards, db.cardDeathOn, db.deathScreen, db.visionsAll, db.cameraModes = true, true, true, true, true, true
Check("the page isn't made at login", ns.DeathVisionPageTest == nil)
ns.MakeLazyPages("offline")
local page = ns.DeathVisionPageTest
Check("the page is made", page ~= nil)
if not page then return end
local function Click(key)
	local control = page.Control(key)
	control:GetScript("OnClick")(control)
end

db.sceneOffDeath, db.cameraRows = false, {}
Click("deathVisionDark")
Check("Darkness turns off alone", db.deathVisionDark == false and db.deathScreen and not db.sceneOffDeath)
Click("deathVisionDark")
Click("camera")
Check("Camera off is the Die row off", db.sceneOffDeath == true and not ns.CameraRowOn("Death"))
Click("camera")
Check("Camera on is the Die row on", not db.sceneOffDeath and ns.CameraRowOn("Death"))
db.deathOrbit = false
ns.CameraRowsChanged()
Check("No camera shows Camera off", not ns.DeathCameraOn())
Click("camera")
Check("...and turning it on picks the death camera", db.deathOrbit == ns.DEFAULTS.deathOrbit and ns.DeathCameraOn())
ns.SetTriggerDeleted("Death", true)
ns.CameraRowsChanged()
Check("the scene deleted shows Camera off", not ns.DeathCameraOn())
Click("camera")
Check("...and turning it on brings the scene back", not ns.TriggerDeleted("Death") and ns.DeathCameraOn())

db.deathScreen = false
Check("the page off holds the Die row", ns.DeathCameraOn() and not ns.CameraRowOn("Death"))
Click("camera")
Click("camera")
Check("Camera clicked with the page off leaves the page off", db.deathScreen == false and db.deathVisionDark == true)
ns.SetCameraRowOn("Death", true)
Check("the Die row ticked on Scenes turns the page on, without its dark", db.deathScreen == true
	and db.deathVisionDark == false and ns.CameraRowOn("Death"))
db.deathVisionDark = true

Click("cardDeathOn")
Check("Banner is Card Vision's Death row", db.cardDeathOn == false)
Click("cardDeathOn")
local turn = page.Control("turn")
for _, each in ipairs({ { "right", true, false }, { "random", false, true }, { "left", false, false } }) do
	turn.buttons[each[1]]:GetScript("OnClick")(turn.buttons[each[1]])
	Check("Turn " .. each[1], db.deathOrbitRight == each[2] and db.deathOrbitRandomDir == each[3])
end
local words = page.Control("words")
words.buttons.custom:GetScript("OnClick")(words.buttons.custom)
Check("Custom shows Your words", db.deathBannerStyle == "custom" and page.State().own)
words.buttons.youdied:GetScript("OnClick")(words.buttons.youdied)
Check("YOU DIED hides it", not page.State().own)

page.Play()
local function Frames(seconds)
	for _ = 1, seconds * 10 do
		now = now + 0.1
		for _, frame in ipairs(players) do
			local update = frame._scripts and frame._scripts.OnUpdate
			if update and frame:IsShown() then update(frame, 0.1) end
		end
	end
end
Frames(4)
Check("the picture plays, its banner up", page.State().playing and page.State().loop and page.State().bannerShown)
Frames(20)
Check("...and stops by itself, its loop off", not page.State().playing and not page.State().loop)
Check("the update's flag is set", db.deathPageV1 == true)

-- An older shared code: played the death camera with the page off.
local shared = { deathScreen = false, cameraModes = true }
ns.DeathPageFromScene(shared)
Check("an old profile keeps its camera, without the dark", shared.deathScreen == true and shared.deathVisionDark == false)
shared = { deathScreen = false, cameraModes = false }
ns.DeathPageFromScene(shared)
Check("one with no cameras stays off", shared.deathScreen == false and shared.deathVisionDark == nil)

-- The dark comes in over its set time, run as the game's tick does: every third frame, each run told the time since
-- the last and this frame's own. It counted the one frame, so 4 sec took about 12 (run qf7a9, 2026-12-25).
local FRAME = 1 / 100
if not ns.DeathScreenFrame() then ns.CreateDeathScreen() end
local function Ticks(seconds, held)
	ns.restFrameStep = FRAME
	for _ = 1, math.floor(seconds / held + 0.5) do
		now = now + held
		ns.UpdateTint(false, held, false, false)
	end
	ns.restFrameStep = nil
end
db.enabled, db.deathScreen, db.deathVisionDark, db.deathVignetteTime = true, true, true, 4
Ticks(1, 0.25)
ns.deathTestUntil = now + 60
ns.tintPace.elapsed = 100 -- (its quiet look due)
Ticks(0.25, 0.25)
Check("the dark's first step from rest is one frame's", ns.GetCorpseDebug().creep <= FRAME / 4 + 1e-6, ns.GetCorpseDebug().creep)
Ticks(2, 3 * FRAME)
local half = ns.GetCorpseDebug().creep
Check("half its time in, half way", half > 0.45 and half < 0.55, half)
Ticks(2.2, 3 * FRAME)
Check("its time up, all the way", ns.GetCorpseDebug().creep > 0.99 and ns.GetCorpseDebug().wash > 0.99, ns.GetCorpseDebug().creep)
ns.deathTestUntil = 0
Ticks(1.3, 3 * FRAME)
Check("alive again, gone in its 1 sec", ns.GetCorpseDebug().creep == 0 and not ns.DeathScreenBusy(), ns.GetCorpseDebug().creep)
print(fails == 0 and "all passed" or fails .. " FAILED")
-- luacheck: pop
