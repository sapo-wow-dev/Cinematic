-- /cine debug followtest: the Shoulder Cam page's Follow HUD tab in the game
-- (Camera/ShoulderCam.lua), on the profile, character and Edit Mode layout
-- you're on. A kit test (Dev/TestKit.lua), no fight and no reload:
--   1 page:  the tab turned on by its right-click, as a player does, and no
--            other setting changed; the Personal Resource Display's
--            row with the game's display off (said in its sliders' place) and on;
--   2 slide: your player frame up in fights, CineMode on, out of a fight: where
--            each followed frame is slid to, on both shoulders, none touching
--            your player frame; then yours down in fights: nothing to stop at;
--   3 off:   turned off: no frame slid any more, every setting as it was.
-- Offline: followhud.lua, shoulderfollowmatrix.lua (player-stop). Into CinematicDB.followTestLog.
-- Dev copy only.
local _, ns = ...

local HUD = { "PlayerCastingBarFrame", "PersonalResourceDisplayFrame", "SwingTimerMainHandFrame", "SwingTimerOffHandFrame",
	"SwingTimerRangedFrame", "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer",
	"BuffBarCooldownViewer" }
local KEYS = { "shoulderCamFrames", "combatShow", "enemyShow", "prdOn", "prHealthPlayer", "prPowerPlayer", "prHealthPrd",
	"prPowerPrd" }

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

-- Every setting the steps change, or the tab once did, as it is now.
local function Settings()
	local out = {}
	for _, key in ipairs(KEYS) do out[key] = { value = Copy(ns.db[key]) } end
	return out
end
-- Frames follow you on or off, as the tab's switch writes it.
local function Follow(on)
	ns.db.shoulderCamFrames = on
	ns.ShoulderUpdateFollow()
end
-- Whether fights bring up your player frame (Standard Frames' row).
local function PlayerInFights(on)
	ns.db.combatShow.player = on
	ns.SettingsChanged(true)
end
-- The game's personal resource display on or off, and our marks of who turned it on.
local function ShowSelf(value, marks)
	SetCVar("nameplateShowSelf", value)
	if marks then
		local now = ns.ProfileSwitchMarks()
		now.prdTurnedOn, now.prdLeftAlone = marks.turnedOn, marks.leftAlone
	end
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
	r:Log(("%s: Frames follow you %s; fights bring up player %s, display %s; prdOn %s, the game's %s; layout %s; in a fight %s")
		:format(when, tostring(ns.db.shoulderCamFrames), tostring(ns.IsCombatShowOn("player")),
			tostring(ns.IsCombatShowOn("prd")), tostring(ns.db.prdOn), tostring(GetCVar("nameplateShowSelf")),
			tostring(ns.ActiveLayoutName and ns.ActiveLayoutName()), tostring(InCombatLockdown())))
end
-- The resting driver (its looks, up to 1 s apart): a look overdue is one that never
-- came (run q8ceb: the frames still slid 2 s after Follow(false)).
local function Drive(r, when)
	local s = ns.ShoulderDriveState()
	local over = s.asleep and s.now - s.dueAt or 0
	r:Log(("%s: DRIVE follow %s resting %s asleep %s; its next look in %s s; timers out %s, come early %s; steady %s"):format(when,
		tostring(s.follow), tostring(s.resting), tostring(s.asleep), Num(-over), tostring(s.timers), tostring(s.early),
		tostring(s.steady)))
	return over
end
local function EntryOf(frame)
	for _, entry in ipairs(ns.managed or {}) do if entry.frame == frame then return entry end end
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
		Follow(false)
		ns.ApplyShoulderCam()
		r.followStart = Settings()
		State(r, "start, the Follow HUD off")
	end
end

ns.TestKit.Define({
	name = "followtest",
	key = "followTest",
	title = "Follow HUD tab",
	about = "the Shoulder Cam page's Follow HUD: its tick, the slide next to your player frame, and off",
	needs = "Outdoors, out of a fight",
	gamepad = false,
	cineMode = true, -- (the steps turn it on themselves)
	files = { "Camera/ShoulderCam.lua" },
	putBack = function(extra)
		local was = extra and extra.before
		if extra and type(extra.showSelf) == "table" then ShowSelf(extra.showSelf.value, extra.showSelf) end
		if type(was) == "table" then
			for key, kept in pairs(was) do ns.db[key] = Copy(kept.value) end
			ns.SaveProfile()
			ns.SettingsChanged(true)
		end
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
		if extra and type(extra.cineWas) == "boolean" then SetCine(extra.cineWas) end
		return type(was) == "table" and "your Follow HUD, the frames' rows and the game's display" or "nothing of its own to put back"
	end,
	steps = {
		{ key = "page", title = "the tab: turned on, and the display's row with the game's off and on", handsOff = true, run = function(r)
			Begin(r)
			r:Verdict(ns.DEFAULTS.shoulderCamFrames == false, "off to start with")
			ns.OpenOptionsAt("Shoulder Cam", nil, "shoulderCamFollowPRD")
			r:Sleep(1)
			local page = ns.shoulderCamPage
			local tab, row = page and page.followTab, page and page.prdRow
			if not (tab and tab:IsVisible() and page.hosts[page.FOLLOW_TAB]:IsVisible()) then return r:Fail("the Follow HUD tab isn't open") end
			tab:Click("RightButton")
			r:Sleep(0.5)
			State(r, "turned on")
			local changed = {}
			for _, line in ipairs(Differs(r.followStart)) do
				if not line:find("^shoulderCamFrames ") then changed[#changed + 1] = line r:Log("  " .. line) end
			end
			r:Verdict(ns.db.shoulderCamFrames == true, "right-clicked: frames follow you")
			r:Verdict(#changed == 0, "... and no other setting changed")
			if not (row and row.check:IsVisible()) then return r:Fail("no Personal Resource Display row on the tab") end
			local marks = ns.ProfileSwitchMarks()
			local was = GetCVar("nameplateShowSelf")
			if was == nil then return r:Skip("this client has no setting for the display") end
			local kept = { value = was, turnedOn = marks.prdTurnedOn, leftAlone = marks.prdLeftAlone }
			r:Keep("showSelf", kept)
			for _, value in ipairs({ "0", "1" }) do
				ShowSelf(value)
				r:Sleep(0.3)
				ns.RefreshOptions()
				r:Sleep(0.3)
				local on = value == "1"
				r:Verdict(GetCVar("nameplateShowSelf") == value and row.off:IsVisible() == not on and row.up:IsVisible() == on
					and row.across:IsVisible() == on, on and "the game's display on: the row's sliders"
					or "the game's display off: Off in the game, no sliders")
				if not on then r:Overlaps(row.off, page.hosts and page.hosts[4]) end
				r:Shot("the Follow HUD tab, the game's display " .. (on and "on" or "off"))
			end
			ShowSelf(was, kept)
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
		end },
		{ key = "slide", title = "the slide stops at your player frame, both shoulders", handsOff = true, run = function(r)
			Begin(r)
			PlayerInFights(true)
			Follow(true)
			SetCine(true)
			State(r, "yours up in fights")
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
			-- Yours down in fights: nothing to stop at (its effective alpha is nil
			-- once it has faded by your health: q0e47).
			PlayerInFights(false)
			r:Sleep(3)
			local entry = EntryOf(_G.PlayerFrame)
			_, slide, _, free = ns.ShoulderFollowDebug()
			r:Log(("yours down in fights: your frame ours %s, effective %s, visible %s"):format(Num(entry and entry.alpha),
				Num(_G.PlayerFrame:GetEffectiveAlpha()), tostring(_G.PlayerFrame:IsVisible())))
			r:Verdict(math.abs((free or 0) - (slide or 0)) < 1, ("yours down in fights: the HUD slides all the way (%s of %s)"):format(
				Num(slide), Num(free)))
			ns.db.shoulderCamSpot, ns.db.shoulderCamFramesAcross = r.followSpot, r.followAcross
			ns.db.combatShow = Copy(r.followStart.combatShow.value)
			ns.SettingsChanged(true)
			r:Sleep(2)
		end },
		{ key = "tab", title = "the Follow HUD tab's right-click, and the turn's row on the Turning tab", handsOff = true,
			proven = "followtest q3f24: slid to -100 and back to 0, the row and its note right, four shots clean", run = function(r)
			Begin(r)
			r:Set("shoulderCamTargetTurn", ns.db.shoulderCamTargetTurn)
			ns.db.shoulderCamTargetTurn = true
			SetCine(true)
			ns.ApplyShoulderCam()
			if not ns.PageSetting("shoulderCam") then return r:Skip("the Shoulder Cam's held off (Enable Cameras?)") end
			ns.OpenOptionsAt("Shoulder Cam", nil, "shoulderCamTargetFollow")
			r:Sleep(1)
			local page = ns.shoulderCamPage
			local tab, row = page and page.followTab, page and page.turnRow
			if not (tab and row and row.check:IsVisible()) then return r:Fail("the turn's row isn't on the Turning tab") end
			r:Verdict(ns.db.shoulderCamFrames == false and row.why:IsVisible() and not row.check:IsEnabled(),
				"Follow HUD off: the row greyed, why beside it")
			r:Overlaps(row.check, page.hosts[page.TURNING_TAB])
			r:Overlaps(row.why, page.hosts[page.TURNING_TAB])
			r:Shot("the Turning tab, Follow HUD off")
			r:Sleep(5) -- (the Shoulder Cam at rest: the right-click has to wake it)
			tab:Click("RightButton")
			r:Sleep(2)
			local _, slide = ns.ShoulderFollowDebug()
			r:Verdict(ns.db.shoulderCamFrames == true and not row.why:IsVisible() and row.check:IsEnabled(),
				"right-clicked on: the row usable, the note gone")
			r:Verdict(math.abs(slide or 0) > 20, ("... and the frames slid over (%s)"):format(Num(slide)))
			r:Shot("the Turning tab, Follow HUD on")
			page.Pick(page.FOLLOW_TAB)
			r:Sleep(0.5)
			r:Shot("the Follow HUD tab, on")
			r:Sleep(4)
			tab:Click("RightButton")
			r:Sleep(2)
			local _, back, _, free = ns.ShoulderFollowDebug()
			r:Verdict(ns.db.shoulderCamFrames == false and math.abs(back or 0) < 1 and math.abs(free or 0) < 1,
				("right-clicked off: the frames back (%s, %s)"):format(Num(back), Num(free)))
			r:Shot("the Follow HUD tab, off")
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
		end },
		{ key = "off", title = "turned off: no frame slid, every setting as it was", handsOff = true, run = function(r)
			Begin(r)
			Follow(true)
			r:Sleep(6) -- (at rest a while: q8ceb's stall came some 6 s in)
			Drive(r, "on, at rest")
			Follow(false)
			r:Sleep(2)
			Drive(r, "2 s after off")
			local left = Differs(r.followStart)
			for _, line in ipairs(left) do r:Log("  " .. line) end
			r:Verdict(#left == 0, "on, then off: every setting as it was")
			local _, slide, _, free = ns.ShoulderFollowDebug()
			r:Verdict(math.abs(slide or 0) < 1 and math.abs(free or 0) < 1, ("no frame slid any more (%s, %s)"):format(Num(slide),
				Num(free)))
		end },
	},
})
