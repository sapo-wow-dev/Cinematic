-- Quest Vision's two soft targeting switches (Visions/QuestGlow.lua: Glow on
-- quest objects, Hide object icons) and the saved values (Core.lua), played
-- with Forever's gamepad UI on and off, in and out of fights, offline:
--   python -I Tools/offline/run.py Tools/offline/softtargetfight.lua < /dev/null
-- A player's 36 blocked SetCVar calls (2026-12-12, known error
-- softtarget-held-in-fight): the gamepad UI's own SoftTargetInteract lay over
-- the glow's 3, so it was written each second, blocked in a fight; and Hide
-- object icons hid nothing there, written 393 times a minute. PASS or FAIL.
local clock = dofile("Tools/offline/restclock.lua")
local pad = dofile("Tools/offline/gamepadmode.lua")
local ns, wow = dofile("Tools/offline/load.lua")("forever", "Cinematic.toc", function(w)
	clock.Install()
	pad.Install(w)
	-- luacheck: push ignore 111 112 113 121 122
	GetGameTime = function() return 12, 0 end
	C_QuestLog = {
		GetNumQuestLogEntries = function() return 1 end,
		GetQuestIDForLogIndex = function() return 123 end,
		GetQuestObjectives = function() return { { type = "object", finished = false, text = "Crates: 0/5" } } end,
	}
	-- luacheck: pop
end)
clock.Watch(wow, { "Visions/QuestGlow.lua" })

local failed = 0
local function Check(name, ok, got)
	if not ok then failed = failed + 1 end
	print(("%s %s%s"):format(ok and "PASS" or "FAIL", name, ok and "" or "  (got " .. tostring(got) .. ")"))
end
local stored = pad.stored
local function Run(seconds)
	pad.Reset()
	clock.Advance(seconds)
end
-- A tick on the Vision page.
local function Switch(key, on)
	ns.db[key] = on
	ns.BumpSettings()
	ns.UpdateQuestGlow() -- (as its tick does)
	clock.Advance(1)
end
local YOURS = { SoftTargetInteract = "2", SoftTargetInteractRange = "15", SoftTargetInteractArc = "2",
	SoftTargetNameplateInteract = "0", SoftTargetIconGameObject = "0", nameplateGameObjectMaxDistance = "25" }
local function YoursBack(name)
	for cvar, value in pairs(YOURS) do
		Check(name .. ": your " .. cvar .. " back", stored[cvar] == value, stored[cvar])
	end
end
for cvar, value in pairs(YOURS) do stored[cvar] = value end
ns.db.questVision, ns.db.questObjectGlow, ns.db.hideObjectIcons = true, false, false

-- Keyboard and mouse: held, kept, given back.
Switch("questObjectGlow", true)
Check("the glow holds its settings", stored.SoftTargetInteract == "3" and stored.SoftTargetInteractRange == "20",
	stored.SoftTargetInteract)
for _, cvar in ipairs({ "SoftTargetInteract", "SoftTargetInteractRange", "nameplateGameObjectMaxDistance" }) do
	local ours = stored[cvar]
	pad.Fight(true)
	stored[cvar] = "7"
	Run(5)
	Check(cvar .. " changed in a fight: no write there", #pad.blocked == 0 and stored[cvar] == "7", #pad.blocked)
	pad.Fight(false)
	Run(2)
	Check(cvar .. " ours again after the fight", stored[cvar] == ours, stored[cvar])
end
pad.Fight(true)
stored.SoftTargetIconGameObject = "0"
Run(2)
Check("the object icon (not protected) held in the fight", stored.SoftTargetIconGameObject == "1",
	stored.SoftTargetIconGameObject)
pad.Reset()
Check("Keep yours in a fight refused", ns.KeepYourCVar("SoftTargetInteract") == false and #pad.blocked == 0,
	#pad.blocked)
Check("yours still saved", ns.db.savedCVars.SoftTargetInteract == "2", ns.db.savedCVars.SoftTargetInteract)
pad.Fight(false)
Switch("questObjectGlow", false)
YoursBack("glow off, keyboard")

-- The gamepad UI on: the player's 36 s fight, an enemy targeted.
pad.Pad(true)
Switch("questObjectGlow", true)
Run(60)
Check("gamepad UI: nothing written again and again", pad.Writes() == 0, pad.Writes())
pad.Target(true)
pad.Fight(true)
Run(36)
Check("gamepad UI, a 36 s fight: nothing blocked", #pad.blocked == 0, #pad.blocked)
Check("gamepad UI, a 36 s fight: nothing written", pad.Writes() == 0, pad.Writes())
pad.Fight(false)
pad.Target(false)
Switch("questObjectGlow", false)
YoursBack("glow off, gamepad UI")

-- Hide object icons there: ours laid over the game's, once.
pad.Reset()
Switch("hideObjectIcons", true)
Check("gamepad UI: Hide object icons hides them", GetCVar("SoftTargetIconGameObject") == "0",
	GetCVar("SoftTargetIconGameObject"))
Run(60)
Check("gamepad UI: hidden with nothing written again and again", pad.Writes() + pad.temps == 0, pad.Writes() + pad.temps)
Switch("questObjectGlow", true)
Check("the glow on too: the game's icon setting back (the glow hides them itself)",
	GetCVar("SoftTargetIconGameObject") == "1", GetCVar("SoftTargetIconGameObject"))
Switch("questObjectGlow", false)
Check("the glow off again: hidden", GetCVar("SoftTargetIconGameObject") == "0", GetCVar("SoftTargetIconGameObject"))
Switch("hideObjectIcons", false)
Check("unticked: the gamepad UI's icons back", GetCVar("SoftTargetIconGameObject") == "1",
	GetCVar("SoftTargetIconGameObject"))
YoursBack("Hide object icons off, gamepad UI")

-- A game that won't take an addon's temporary value: one try, no more.
local real = C_CVar.SetTempCVar
local tries = 0
C_CVar.SetTempCVar = function() tries = tries + 1 error("refused") end -- luacheck: ignore 122
Switch("hideObjectIcons", true)
Run(60)
Check("refused: tried once", tries == 1, tries)
Check("refused: nothing written", pad.Writes() == 0, pad.Writes())
Switch("hideObjectIcons", false)
C_CVar.SetTempCVar = real -- luacheck: ignore 122
pad.Pad(false)
YoursBack("the gamepad UI off")
Check("no Lua error", not clock.errors, clock.lastError)
print(failed == 0 and "PASS softtargetfight" or ("FAIL softtargetfight: " .. failed))
if failed > 0 then os.exit(1) end
