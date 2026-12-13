-- "The game's Personal Resource Display is off" card's Turn on button, in and
-- out of a fight (offline):
--   python -I Tools/offline/run.py Tools/offline/offcardfight.lua < /dev/null
-- 2026-12-12: it wrote nameplateShowSelf, protected in fights, with no look
-- for one: a blocked action a click (found reading the code after the
-- softtarget-held-in-fight fix). A setting a fight doesn't protect (the
-- Cooldown Manager's) still turns on in one. PASS or FAIL per check.
local clock = dofile("Tools/offline/restclock.lua")
local pad = dofile("Tools/offline/gamepadmode.lua")
rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
local ns = dofile("Tools/offline/load.lua")("forever", nil, function(wow)
	clock.Install()
	pad.Install(wow)
end)

local failed = 0
local function Check(name, ok, got)
	if not ok then failed = failed + 1 end
	print(("%s %s%s"):format(ok and "PASS" or "FAIL", name, ok and "" or "  (got " .. tostring(got) .. ")"))
end
if ns.MakeLazyPages then ns.MakeLazyPages("off card fight test") end
local db = ns.GetDB()
db.enabled, db.handleFrames = true, true -- (a new install: off, every card then says so instead)
ns.BumpSettings()

-- The card over a page, its button clicked.
local function Click()
	for _, child in ipairs({ ns.offCardBox:GetChildren() }) do
		local click = child.cvar and child:GetScript("OnClick")
		if click then
			click(child)
			return child.cvar
		end
	end
end
local function Open(page, cvar)
	pad.Fight(false)
	pad.stored[cvar] = "0"
	ns.offCardBox, ns.offCardText = nil, nil
	ns.OpenOptions(page)
	if ns.ShowHubPage then ns.ShowHubPage(page) end
	ns.PaintPageSwitches()
	Check(page .. ": its off card shows", ns.offCardBox ~= nil, "no card")
	pad.Reset()
	return ns.offCardBox ~= nil
end
local SORRY = "Couldn't turn it on right now; try again after the fight."

assert(pad.SECURE.nameplateShowSelf and not pad.SECURE.cooldownViewerEnabled, "the game's protected list changed")
if Open("HUD:prd", "nameplateShowSelf") then
	pad.Fight(true)
	pad.Reset()
	Check("in a fight: the button is the display's", Click() == "nameplateShowSelf", "another")
	Check("in a fight: nothing blocked", #pad.blocked == 0, #pad.blocked)
	Check("in a fight: the card says to try after it", ns.offCardText:GetText() == SORRY, ns.offCardText:GetText())
	pad.Fight(false)
	pad.Reset()
	Click()
	Check("after the fight: a click turns it on", pad.stored.nameplateShowSelf == "1", pad.stored.nameplateShowSelf)
	Check("after the fight: nothing blocked", #pad.blocked == 0, #pad.blocked)
end
if Open("HUD:cdm", "cooldownViewerEnabled") then
	pad.Fight(true)
	pad.Reset()
	Click()
	Check("Cooldown Manager in a fight: turned on, not protected", pad.stored.cooldownViewerEnabled == "1",
		pad.stored.cooldownViewerEnabled)
	Check("Cooldown Manager in a fight: nothing blocked", #pad.blocked == 0, #pad.blocked)
end
print(failed == 0 and "PASS offcardfight" or ("FAIL offcardfight: %d"):format(failed))
os.exit(failed == 0 and 0 or 1)
