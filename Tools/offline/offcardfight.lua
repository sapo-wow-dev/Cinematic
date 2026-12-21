-- "The game's Personal Resource Display is off" card's Turn on button, in and
-- out of a fight (offline):
--   python -I Tools/offline/run.py Tools/offline/offcardfight.lua < /dev/null
-- 2026-12-12: it wrote nameplateShowSelf, protected in fights, with no look
-- for one: a blocked action a click (found reading the code after the
-- softtarget-held-in-fight fix). A setting a fight doesn't protect (the
-- Cooldown Manager's) still turns on in one. PASS or FAIL per check.
-- Damage Vision has no card and no box on Forever (B110, 2026-12-21: the
-- meter counts with the game's tick off); "retail" as the argument: it has.
local client = arg and arg[1] or "forever"
local clock = dofile("Tools/offline/restclock.lua")
local pad = dofile("Tools/offline/gamepadmode.lua")
rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
local ns = dofile("Tools/offline/load.lua")(client, nil, function(wow)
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

-- (The click asks first: these checks accept at once; the last block looks at the asking.)
ns.AskGameSetting = function(_, apply) apply() end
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
-- The click asks first (ns.AskGameSetting): Cancel writes nothing, Accept writes.
do
	local realAsk, asked, applyFn = ns.AskGameSetting, nil, nil
	ns.AskGameSetting = function(text, apply) asked, applyFn = text, apply end
	db.damageVision = true -- (the page on: only then its game option's card shows)
	ns.BumpSettings()
	if client == "forever" then
		Check("Forever: Damage Vision has no game option card", ns.GAME_OPTION_PAGES["Damage Vision"] == nil, "it has")
		rawset(_G, "C_DamageMeter", { IsDamageMeterAvailable = function() return true end })
		pad.stored.damageMeterEnabled = "0"
		Check("Forever: the meter counts with the tick off", ns.DamageVisionMeter.MeterOn() == true, "off")
	elseif Open("Damage Vision", "damageMeterEnabled") then
		Click()
		Check("asks first: the box names the game's Damage Meter",
			asked and asked:find("game's Damage Meter on", 1, true) and asked:find("all your characters", 1, true) and true or false, asked)
		Check("asks first: nothing written before Accept", pad.stored.damageMeterEnabled == "0", pad.stored.damageMeterEnabled)
		applyFn()
		Check("Accept: turned on", pad.stored.damageMeterEnabled == "1", pad.stored.damageMeterEnabled)
	end
	ns.AskGameSetting = realAsk
end
-- The game's option ticked on its Show tab while on (2026-12-18: nothing turned it off again):
-- shown on the Show tabs only, a click asks first, Accept turns it off (and the card is back), a
-- fight that protects it writes nothing.
do
	local realAsk, asked, applyFn = ns.AskGameSetting, nil, nil
	ns.AskGameSetting = function(text, apply) asked, applyFn = text, apply end
	local function Show(page, cvar)
		pad.Fight(false)
		pad.stored[cvar] = "1"
		ns.OpenOptions(page)
		if ns.ShowHubPage then ns.ShowHubPage(page) end
		ns.PaintPageSwitches()
		return ns.gameOptionFrames and ns.gameOptionFrames[page]
	end
	-- (In the tab's own content, not up in the hub's corner: the user, 2026-12-18, "they need to be
	-- in the tab": the frame sits well inside the page (its section, the page's content, its scroll
	-- and canvas), the corner tick was 2 below the hub's host.)
	local function Depth(frame)
		local depth, up = 0, frame
		while up do
			up, depth = up:GetParent(), depth + 1
		end
		return depth
	end
	for _, each in ipairs({ { "HUD:prd", "nameplateShowSelf" }, { "HUD:cdm", "cooldownViewerEnabled" }, client ~= "forever" and { "Damage Vision", "damageMeterEnabled" } or nil }) do
		local frame = Show(each[1], each[2])
		Check(each[1] .. ": the Your game options frame is made", frame ~= nil, tostring(frame))
		local box = frame and frame.check
		if frame then
			Check(each[1] .. ": it's in the page's content, not the hub's corner", Depth(frame) >= 6, tostring(Depth(frame)))
			Check(each[1] .. ": it's ticked and shown with the page", box:GetChecked() and frame:IsVisible() and true or false,
				tostring(frame:IsVisible()))
		end
		if box then
			box:GetScript("OnClick")(box)
			Check(each[1] .. ": a click asks first, nothing written", asked ~= nil and pad.stored[each[2]] == "1", pad.stored[each[2]])
			if each[2] == "nameplateShowSelf" then
				pad.Fight(true)
				pad.Reset()
				applyFn()
				Check("PRD in a fight: nothing written, nothing blocked", pad.stored[each[2]] == "1" and #pad.blocked == 0, pad.stored[each[2]])
				pad.Fight(false)
			end
			applyFn()
			Check(each[1] .. ": Accept turns it off", pad.stored[each[2]] == "0", pad.stored[each[2]])
			ns.offCardBox = nil
			ns.PaintPageSwitches()
			Check(each[1] .. ": the card is back", ns.offCardBox ~= nil, "no card")
		end
	end
	-- (Not on the other tabs: Show Advanced and Style keep to the card.)
	for _, other in ipairs({ "PRD Keep Up", "Personal Style" }) do
		Check(other .. ": no game option frame", ns.gameOptionFrames[other] == nil, "made")
	end
	ns.AskGameSetting = realAsk
end
print(failed == 0 and "PASS offcardfight" or ("FAIL offcardfight: %d"):format(failed))
os.exit(failed == 0 and 0 or 1)
