-- /cine debug followtest: the Shoulder Cam page's Follow HUD tab in the game
-- (Profiles/FollowHud.lua), on the profile, character and Edit Mode layout
-- you're on. A kit test (Dev/TestKit.lua), one fight and no reload:
--   1 page:  the tab: Frames follow you ticked as a player does, Your health
--            and power under it (its menu open), nothing over either; the pick
--            it starts with is the one your own personal resource display says;
--   2 slide: the Player frame pick, CineMode on, out of a fight: where each
--            followed frame is slid to, on both shoulders, none touching your
--            player frame;
--   3 fight: the Player frame pick: yours comes up with the fight; then the
--            Personal Resource Display's picked in it: yours stays up till the
--            fight's over, then the display's on;
--   4 off:   turned off: every setting it changed back, the game's display too.
-- Offline: followhud.lua, shoulderfollowmatrix.lua (player-stop). Into CinematicDB.followTestLog.
-- Dev copy only.
local _, ns = ...

local HUD = { "PlayerCastingBarFrame", "PersonalResourceDisplayFrame", "SwingTimerMainHandFrame", "SwingTimerOffHandFrame",
	"SwingTimerRangedFrame", "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer",
	"BuffBarCooldownViewer" }
local KEYS = { "followHud", "shoulderCamFrames", "combatShow", "enemyShow", "prdOn" }
local MODULES = { "follow-player", "follow-prd-on", "follow-fights", "follow-enemy", "follow-no-portrait", "follow-keep-up" }

local function Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = Copy(v) end
	return out
end
local function Num(value)
	if issecretvalue and issecretvalue(value) then return "secret" end
	return type(value) == "number" and ("%.1f"):format(value) or tostring(value)
end

-- Every setting the picks write, as it is now.
local function Settings()
	local out = {}
	for _, key in ipairs(KEYS) do out[key] = { value = Copy(ns.db[key]) } end
	for _, name in ipairs(MODULES) do
		ns.GetModule(name).apply(function(key)
			if not out[key] then out[key] = { value = Copy(ns.db[key]) } end
		end, ns.CLIENT)
	end
	return out
end
local function Differs(before)
	local out = {}
	for key, kept in pairs(before) do
		if ns.SerialValue(ns.db[key]) ~= ns.SerialValue(kept.value) then
			out[#out + 1] = ("%s was %s, now %s"):format(key, ns.SerialValue(kept.value), ns.SerialValue(ns.db[key]))
		end
	end
	table.sort(out)
	return out
end

-- A frame's box (a texture's, with the frame whose scale it has) in UI units.
local function Box(region, on)
	if not (region and region.GetRect) then return nil end
	local ok, left, bottom, width, height = pcall(region.GetRect, region)
	if not ok or type(left) ~= "number" or (issecretvalue and issecretvalue(left)) then return nil end
	local scale = (on or region):GetEffectiveScale() / UIParent:GetEffectiveScale()
	return { left * scale, bottom * scale, (left + width) * scale, (bottom + height) * scale }
end
-- Your player frame's drawn edges: the game's art, another addon's frame.
local function Mine()
	local out = {}
	local art = _G.PlayerFrame and _G.PlayerFrame.PlayerFrameContainer
	if art and _G.PlayerFrame:IsVisible() then
		for _, name in ipairs({ "FrameTexture", "AlternatePowerFrameTexture", "VehicleFrameTexture" }) do
			if art[name] and art[name]:IsVisible() then out[#out + 1] = { name, Box(art[name], art) } end
		end
	end
	for _, name in ipairs(ns.rowStandIns and ns.rowStandIns.player or {}) do
		local frame = _G[name]
		if frame and frame.IsVisible and frame:IsVisible() then out[#out + 1] = { name, Box(frame) } end
	end
	return out
end

local function CineOn() return ns.IsCineModeOn and ns.IsCineModeOn() and true or false end
local function SetCine(on)
	if CineOn() ~= on and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
end

-- The shown followed frames next to your player frame: none touching it.
local function Apart(r, what)
	local mine = Mine()
	for _, each in ipairs(mine) do
		if each[2] then
			r:Log(("%s: yours %s %s-%s across, %s-%s up"):format(what, each[1], Num(each[2][1]), Num(each[2][3]),
				Num(each[2][2]), Num(each[2][4])))
		end
	end
	if #mine == 0 then r:Skip(what .. ": no player frame on screen to keep clear of") end
	local touching, near, shown = {}, nil, 0
	for _, name in ipairs(HUD) do
		local frame = _G[name]
		local box = frame and frame:IsVisible() and Box(frame)
		if box and box[3] - box[1] >= 1 then
			shown = shown + 1
			r:Log(("%s: %s %s-%s across, %s-%s up, alpha %s"):format(what, name, Num(box[1]), Num(box[3]), Num(box[2]),
				Num(box[4]), Num(frame:GetEffectiveAlpha())))
			for _, each in ipairs(mine) do
				local at = each[2]
				if at and box[2] < at[4] and box[4] > at[2] then
					local gap = math.max(box[1] - at[3], at[1] - box[3])
					if gap < 0 then touching[#touching + 1] = name .. " over " .. each[1] end
					if not near or gap < near then near = gap end
				end
			end
		end
	end
	local lines, slide, mirror, free = ns.ShoulderFollowDebug()
	r:Log(("%s: the HUD slid %s, the frames on you %s, side %s; the nearest %s from yours"):format(what, Num(slide), Num(free),
		Num(mirror), near and Num(near) or "none at its height"))
	for _, line in ipairs(lines) do r:Log("  " .. line) end
	if shown == 0 then return r:Skip(what .. ": no followed frame on screen") end
	if #mine > 0 then
		r:Verdict(#touching == 0, what .. ": no followed frame touches your player frame"
			.. (#touching > 0 and (" (" .. table.concat(touching, ", ") .. ")") or ""))
	end
	return near
end

-- The camera over your shoulder here, the frames done sliding.
local function Slid(r)
	r:NeedsOn("the Shoulder Cam", function()
		local _, _, _, free = ns.ShoulderFollowDebug()
		return math.abs(free or 0) > 20, "the frames haven't slid over"
	end)
	r:Sleep(1.5)
end

local function State(r, when)
	r:Log(("%s: pick %s, Frames follow you %s; fights bring up player %s, display %s; prdOn %s, the game's %s; layout %s; in a fight %s")
		:format(when, ns.FollowHudRoot(), tostring(ns.db.shoulderCamFrames), tostring(ns.IsCombatShowOn("player")),
			tostring(ns.IsCombatShowOn("prd")), tostring(ns.db.prdOn), tostring(GetCVar("nameplateShowSelf")),
			tostring(ns.ActiveLayoutName and ns.ActiveLayoutName()), tostring(InCombatLockdown())))
end
local function EntryOf(frame)
	for _, entry in ipairs(ns.managed or {}) do if entry.frame == frame then return entry end end
end
-- Your player frame's way up, ten looks a second (run q91fb: read 0 two seconds
-- after the pick, up in the shot 1.5 s later): our own fade (entry), what the
-- frame says, the game's effective alpha, and what could hold it. A line at
-- each change; returns the seconds till our fade had it up (nil: never), and the
-- effective alpha then.
local function ComesUp(r, what, seconds)
	local last, upAt, effective
	local frame = _G.PlayerFrame
	for i = 0, seconds * 10 do
		local entry = EntryOf(frame)
		local ours = entry and entry.alpha or nil
		effective = frame:GetEffectiveAlpha()
		local line = ("ours %s, frame %s, effective %s, visible %s, secret curve %s, eased %s, layout fade %s, cine %s")
			:format(Num(ours), Num(frame:GetAlpha()), Num(effective), tostring(frame:IsVisible()),
				tostring(entry and entry.manaSecret ~= nil), tostring(entry and ns.SecretEased and ns.SecretEased(entry) or false),
				tostring(ns.layoutFadeUntil ~= nil), tostring(CineOn()))
		if line ~= last then r:Log(("%s +%.1f s: %s"):format(what, i / 10, line)) last = line end
		if not upAt and ours == 1 then upAt = i / 10 end
		r:Sleep(0.1)
	end
	return upAt, effective
end

-- What every step starts from: out of a fight (waited for: run q1ffb was started in
-- one and quit at once), kept once, the Shoulder Cam on, the Follow HUD off.
local function Begin(r)
	if InCombatLockdown() then
		r:WaitFor("You're in a fight. It starts by itself once that's over.", { handsOff = true,
			check = function() return not InCombatLockdown() end })
		r:Sleep(2)
	end
	if not r.followKept then
		r.followKept = true
		r:Keep("before", Settings())
		r:Keep("cineWas", CineOn())
		for _, key in ipairs({ "shoulderCam", "shoulderCamNoticed", "shoulderCamSide", "shoulderCamSpot",
			"shoulderCamFramesAcross" }) do r:Set(key, ns.db[key]) end
		r.followSpot, r.followAcross = ns.db.shoulderCamSpot, ns.db.shoulderCamFramesAcross
		ns.db.shoulderCam, ns.db.shoulderCamNoticed = true, true
		if ns.db.shoulderCamFrames or ns.db.followHud then ns.SetFollowHud(false) end
		ns.ApplyShoulderCam()
		r.followStart = Settings()
		r.prdStart = GetCVar("nameplateShowSelf")
		State(r, "start, the Follow HUD off")
	end
end

ns.TestKit.Define({
	name = "followtest",
	key = "followTest",
	title = "Follow HUD tab",
	about = "the Shoulder Cam page's Follow HUD: each health pick, the slide next to your player frame, and off",
	needs = "Outdoors, out of a fight, a mob you can fight near you",
	gamepad = false,
	cineMode = true, -- (the steps turn it on themselves)
	files = { "Profiles/FollowHud.lua", "Camera/ShoulderCam.lua" },
	putBack = function(extra)
		local was = extra and extra.before
		if type(was) == "table" then
			for key, kept in pairs(was) do ns.db[key] = Copy(kept.value) end
			ns.SaveProfile()
			ns.SettingsChanged(true)
		end
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
		if extra and type(extra.cineWas) == "boolean" then SetCine(extra.cineWas) end
		return type(was) == "table" and "your Follow HUD and the settings it changes" or "nothing of its own to put back"
	end,
	steps = {
		{ key = "page", title = "the tab: ticked, its menu open, nothing over it", handsOff = true,
			proven = "followtest q91fb: ticked, its menu open, three shots clean", run = function(r)
			Begin(r)
			r:Verdict(ns.DEFAULTS.shoulderCamFrames == false, "off to start with")
			ns.OpenOptionsAt("Shoulder Cam", nil, "shoulderCamFrames")
			r:Sleep(1)
			local page = ns.shoulderCamPage
			local check, health = page and page.followCheck, page and page.followHealth
			if not (check and check:IsVisible()) then return r:Fail("the tab isn't open on Frames follow you") end
			r:Shot("the Follow HUD tab, off")
			local want = ns.OwnPrdOn() and "prd" or "player"
			check:Click()
			r:Sleep(0.5)
			State(r, "ticked")
			r:Verdict(ns.db.shoulderCamFrames == true and check:GetChecked() == true, "ticked: Frames follow you on")
			r:Verdict(ns.FollowHudRoot() == want, ("it starts with %s (want %s: a display of your own %s)"):format(
				ns.FollowHudRoot(), want, tostring(ns.OwnPrdOn())))
			if not (health and health:IsVisible()) then return r:Fail("no Your health and power menu on the tab") end
			r:Verdict(health:IsEnabled(), "Your health and power usable while it's on")
			r:Overlaps(health, page.hosts and page.hosts[4])
			r:Overlaps(check, page.hosts and page.hosts[4])
			r:Shot("the Follow HUD tab, on")
			if health.OpenMenu then
				health:OpenMenu()
				r:Shot("Your health and power, its menu open")
				if health.CloseMenu then health:CloseMenu() end
			end
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
		end },
		{ key = "slide", title = "the Player frame pick: the slide stops at it, both shoulders", handsOff = true,
			proven = "followtest q77ff: stopped 4.4 short at -204 of -226.9, the display's pick all the way", run = function(r)
			Begin(r)
			ns.SetFollowHud(true, "player")
			SetCine(true)
			State(r, "player")
			r:Verdict(ns.IsCombatShowOn("player") and not ns.IsCombatShowOn("prd"), "fights bring up your player frame, not the display")
			for _, side in ipairs({ "right", "left" }) do
				ns.db.shoulderCamSide = side
				ns.ApplyShoulderCam()
				r:Sleep(2)
				Slid(r)
				Apart(r, side .. " shoulder, out of a fight")
			end
			-- The same with you as far off the middle as the page goes: the HUD
			-- would go over your player frame (q91fb: 72 short at the usual offset,
			-- so the stop had nothing to do), the frames on you go all the way.
			-- (q0e47: 9 short even there. All frames' Left/right 60 toward yours too.)
			ns.db.shoulderCamSide, ns.db.shoulderCamSpot, ns.db.shoulderCamFramesAcross = "right", 0.4, -60
			ns.ApplyShoulderCam()
			r:Sleep(2)
			Slid(r)
			local near = Apart(r, "right shoulder, as far as it goes")
			local _, slide, _, free = ns.ShoulderFollowDebug()
			if math.abs(free or 0) - math.abs(slide or 0) < 2 then
				r:Skip(("the HUD had room for the whole slide (%s): the stop not seen"):format(Num(free)))
			else
				r:Verdict(near and math.abs(near - 4) < 1.5, ("the HUD stopped 4 short of yours (%s; slid %s, the frames on you %s)"):format(
					Num(near), Num(slide), Num(free)))
			end
			-- The display's pick: yours stays hidden in fights, so nothing to stop at
			-- (its effective alpha is nil once it has faded by your health: q0e47).
			ns.SetFollowHud(true, "prd")
			r:Sleep(3)
			local entry = EntryOf(_G.PlayerFrame)
			_, slide, _, free = ns.ShoulderFollowDebug()
			r:Log(("the display's pick: your frame ours %s, effective %s, visible %s"):format(Num(entry and entry.alpha),
				Num(_G.PlayerFrame:GetEffectiveAlpha()), tostring(_G.PlayerFrame:IsVisible())))
			r:Verdict(math.abs((free or 0) - (slide or 0)) < 1, ("the display's pick: the HUD slides all the way (%s of %s)"):format(
				Num(slide), Num(free)))
			ns.db.shoulderCamSpot, ns.db.shoulderCamFramesAcross = r.followSpot, r.followAcross
			ns.SetFollowHud(true, "player")
			ns.ApplyShoulderCam()
			r:Sleep(2)
		end },
		{ key = "fight", title = "each pick in a fight",
			proven = "followtest q77ff: yours up in 0.2 s and kept when the display's picked, the display on after", run = function(r)
			Begin(r)
			ns.db.shoulderCamSide = "right"
			-- The Player frame pick before the fight, as a player has it, then the
			-- display's in it (the display's before one: q91fb, proven; back to
			-- yours in one: up in 0.1 s, q0e47).
			ns.SetFollowHud(true, "player")
			SetCine(true)
			r:Sleep(4)
			State(r, "player")
			Slid(r)
			r:WaitFor("Fight any mob until it dies.\nKeep fighting: the screen changes by itself.",
				{ events = { "PLAYER_REGEN_DISABLED" } })
			r:Prompt("Keep fighting, about 6 seconds. One screenshot, then it ends by itself.", nil, nil, nil, true)
			local up, effective = ComesUp(r, "the fight's start, your frame", 1.5)
			r:Verdict(up, ("your player frame comes up with the fight (%s s; effective alpha %s)"):format(Num(up), Num(effective)))
			-- (The display's picked in the fight: the game turns it on only after, so
			-- yours stays up till then. q0e47: neither was.)
			ns.SetFollowHud(true, "prd")
			r:Sleep(1)
			State(r, "display picked, fighting")
			local entry = EntryOf(_G.PlayerFrame)
			if not InCombatLockdown() then
				r:Skip("the fight ended before the pick")
			else
				r:Verdict(ns.FollowHudPicked() == "prd" and entry and entry.alpha == 1,
					"the display picked in the fight: your player frame stays up (ours " .. Num(entry and entry.alpha) .. ")")
				Apart(r, "display picked, fighting")
				r:Shot("the display picked in the fight, yours still up")
			end
			r:WaitFor("Finish the fight. It goes on by itself.", { handsOff = true,
				check = function() return not InCombatLockdown() end })
			r:Sleep(1)
			State(r, "after the fight")
			r:Verdict(ns.FollowHudRoot() == "prd" and GetCVar("nameplateShowSelf") == "1",
				"the fight over: the display's pick on, the game's display turned on")
		end },
		{ key = "off", title = "turned off: everything back", handsOff = true,
			proven = "followtest q91fb: both picks, every setting and the game's display back", run = function(r)
			Begin(r)
			for _, pick in ipairs({ "player", "prd" }) do
				ns.SetFollowHud(true, pick)
				r:Sleep(1)
				ns.SetFollowHud(false)
				r:Sleep(1)
				local left = Differs(r.followStart)
				for _, line in ipairs(left) do r:Log("  " .. line) end
				r:Verdict(#left == 0, pick .. ", then off: every setting back")
				r:Verdict(GetCVar("nameplateShowSelf") == r.prdStart, pick .. ", then off: the game's display as you had it")
			end
			r:Sleep(1)
			local _, slide, _, free = ns.ShoulderFollowDebug()
			r:Verdict(math.abs(slide or 0) < 1 and math.abs(free or 0) < 1, ("no frame slid any more (%s, %s)"):format(Num(slide),
				Num(free)))
		end },
	},
})
