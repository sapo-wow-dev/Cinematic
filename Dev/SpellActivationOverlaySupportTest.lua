-- /cine debug saosupport (dev copy only): SpellActivationOverlay's proc
-- alerts with Shoulder Cam's Frames follow you. Its glows all sit in
-- SpellActivationOverlayContainerFrame, which slides with you as part of the
-- "Spell alerts" pick (Camera/ShoulderCam.lua). One real action: a pull.
--   solo/back  SpellActivationOverlay alone for the run, then your addons back
--   1 opacity  its frame keeps its own Opacity (our row shown: ours times its own)
--   2 follow   out of a fight, over your shoulder, its test glows up: the
--              frame slides as far as the other frames; unticked, back home
--   3 fight    the same in a fight (pull a mob): its aura container is a
--              secure frame inside it, so the frame may be locked in fights.
--              Logs IsProtected either way.
-- Into CinematicDB.saoSupportTestLog.
local _, ns = ...

local function Container() return rawget(_G, "SpellActivationOverlayContainerFrame") end
local function TestButton() return rawget(_G, "SpellActivationOverlayOptionsPanelSpellAlertTestButton") end

-- Ready for a test: its alert frame on, with its own three test glows up
-- (its options' Toggle Test button, called by code: StartTest, out of a
-- fight too, full alpha). Tools/addon-kit/addons/SpellActivationOverlay.md.
ns.TestKit.DefineAddonReady("SpellActivationOverlay", {
	about = "its alert frame on, with its three test glows up",
	ready = function()
		local container, button = Container(), TestButton()
		if type(container) ~= "table" then return false, "its alert frame isn't made" end
		local db = rawget(_G, "SpellActivationOverlayDB")
		if type(db) == "table" and type(db.alert) == "table" and db.alert.enabled == false then
			return false, "its spell alerts are off (its Opacity is 0 in /sao)"
		end
		if not (button and button.isTesting) then return false, "its test glows aren't up" end
		return ns.Flag(container:IsVisible()), "its alert frame is hidden"
	end,
	make = function(r)
		local button = TestButton()
		if button and button.StartTest and not button.isTesting then
			button:StartTest()
			r:Keep("saoTest", true)
		end
		r:Sleep(0.5)
	end,
	putBack = function(extra)
		local button = TestButton()
		if extra.saoTest and button and button.isTesting and button.StopTest then button:StopTest() end
	end,
	guide = { "Type /sao, set Spell Alert Opacity above 0, then click Toggle Test" },
})

local function Missing(r)
	local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	if not IsLoaded("SpellActivationOverlay") then r:Skip("SpellActivationOverlay isn't loaded") return true end
end

-- Made ready by its recipe (above); false with a FAIL when it couldn't be.
local function Ready(r)
	r:AddonReady("SpellActivationOverlay")
	local button = TestButton()
	if Container() and button and button.isTesting then return true end
	r:Fail("its test glows aren't up: nothing to measure")
	return false
end

-- How far the frame's middle is off the screen's middle across (UIParent
-- units, + right): it sits at CENTER of UIParent, 0, 0 by its own layout.
local function Across(frame)
	local x = frame:GetCenter()
	if not x then return nil end
	local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return x * scale - UIParent:GetWidth() / 2
end

-- Shoulder Cam on with Frames follow you and the Spell alerts pick, and
-- wait for the camera over your shoulder. Returns the slide, or nil.
local function OverShoulder(r)
	r:Set("shoulderCam", true)
	r:Set("shoulderCamFrames", true)
	r:Set("shoulderCamFollowSpellAlerts", true)
	r:Set("shoulderCamFollowSpellAlertsHeight", 0)
	r:Set("shoulderCamFramesHeight", 0)
	local giveUp = GetTime() + 8
	r:WaitFor(nil, { handsOff = true, check = function()
		local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
		return (math.abs(shift) > 5 or GetTime() > giveUp) or nil
	end })
	local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
	if math.abs(shift) <= 5 then
		r:Fail(("the camera didn't go over your shoulder in 8 s (shift %.0f)"):format(shift))
		return nil
	end
	r:Sleep(1.5) -- (the frames ease over in ~0.3 s)
	return ns.ShoulderYouShift()
end

local function Slides(r, label)
	local frame = Container()
	local shift = OverShoulder(r)
	if not shift then return end
	local moved = Across(frame)
	r:Log(("%s: frame off the middle by %s, Shoulder Cam's slide %.0f, protected %s, in a fight %s"):format(
		label, tostring(moved and ("%.0f"):format(moved)), shift, tostring(ns.Flag(frame:IsProtected())),
		tostring(InCombatLockdown())))
	r:Verdict(moved and math.abs(moved - shift) < 12, label .. ": its glows slid over with you, as far as the other frames")
	r:Shot("SpellActivationOverlay glows over the shoulder (" .. label .. ")")
	r:Set("shoulderCamFollowSpellAlerts", false)
	r:Sleep(1)
	moved = Across(frame)
	r:Log(("unticked: off the middle by %s"):format(tostring(moved and ("%.0f"):format(moved))))
	r:Verdict(moved and math.abs(moved) < 2, label .. ": Spell alerts unticked, back in the middle")
	r:Set("shoulderCamFollowSpellAlerts", true)
end

ns.TestKit.Define({
	name = "saosupport",
	key = "saoSupportTest",
	title = "SpellActivationOverlay support",
	about = "its proc glows keep their opacity and slide with Shoulder Cam, out of a fight and in one",
	needs = "A mob to pull (step 3)",
	gamepad = false,
	settings = { "shoulderCam", "shoulderCamFrames", "shoulderCamFollowSpellAlerts",
		"shoulderCamFollowSpellAlertsHeight", "shoulderCamFramesHeight" },
	context = function()
		local frame = Container()
		local db = rawget(_G, "SpellActivationOverlayDB")
		return ("frame %s, its opacity %s"):format(tostring(frame ~= nil),
			tostring(type(db) == "table" and type(db.alert) == "table" and db.alert.opacity))
	end,
	steps = {
		{ key = "solo", title = "SpellActivationOverlay loaded", run = function(r)
			local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
			if IsLoaded("SpellActivationOverlay") then return r:Log("SpellActivationOverlay already loaded") end
			if not ns.SoloAddons then return r:Skip("no solo here") end
			ns.SoloAddons("SpellActivationOverlay", true)
			CinematicDB.saoSupportSolo = true
			r:WaitFor("Reload, for SpellActivationOverlay alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "opacity", title = "its own Opacity kept", run = function(r)
			if Missing(r) then return end
			if not Ready(r) then return end
			local frame = Container()
			local db = rawget(_G, "SpellActivationOverlayDB")
			local own = type(db) == "table" and type(db.alert) == "table" and tonumber(db.alert.opacity) or 1
			local alpha = frame:GetAlpha()
			r:Log(("frame alpha %.2f, its Opacity %.2f, our row faded %s"):format(alpha, own,
				tostring(ns.IsFaded and ns.IsFaded(frame))))
			r:Verdict(math.abs(alpha - own) < 0.02, "its frame shows at its own Opacity with our row up")
		end },
		{ key = "follow", title = "slides over your shoulder, out of a fight", run = function(r)
			if Missing(r) then return end
			if not Ready(r) then return end
			if InCombatLockdown() then r:WaitFor("Leave the fight. It goes on by itself.", {
				events = { "PLAYER_REGEN_ENABLED" } }) end
			Slides(r, "out of a fight")
		end },
		{ key = "fight", title = "slides over your shoulder, in a fight", run = function(r)
			if Missing(r) then return end
			if not Ready(r) then return end
			if not InCombatLockdown() then
				r:WaitFor("Pull a mob (attack anything). It goes on by itself.", { events = { "PLAYER_REGEN_DISABLED" } })
			end
			Slides(r, "in a fight")
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.saoSupportSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.saoSupportSolo = nil
			ns.SoloAddons("off", true)
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})
