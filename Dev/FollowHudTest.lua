-- /cine debug followtest: the Shoulder Cam page's Follow HUD tab in the game
-- (Camera/ShoulderCam.lua), on the profile, character and Edit Mode layout
-- you're on. A kit test (Dev/TestKit.lua), no fight and no reload:
--   1 page:  the tab turned on by its right-click, as a player does, and no
--            other setting changed; the Personal Resource Display's
--            row with the game's display off (said in its sliders' place) and on;
--   2 slide: your player frame up in fights, CineMode on, out of a fight: where
--            each followed frame is slid to, on both shoulders, none touching
--            your player frame; then yours down in fights: nothing to stop at;
--   3 off:   turned off: no frame slid any more, every setting as it was;
--   4 text:  the Text on You row, Style's own page off: the row with its
--            sliders, and with that page on the hint in their place; then one
--            heal or hit: the game's text in its own look, where you are;
--   5 cast:  each frame's own stop, through one cast: on the game's Modern
--            layout the swing timer stops at your player frame and the cast bar
--            goes on, at its place from its first frame (Q10, 2026-12-13).
--   6 beside: two frames side by side on the left shoulder, on a scratch copy
--            of the game's Modern layout: the cast bar in the game's own place,
--            your player frame in its way, the display right beside it. One
--            cast (your first since a /reload, best): the bar comes up where
--            the stack's top says, and the display doesn't move (Q17);
--   7 chain: hands off, the same on the right shoulder with a wide cast bar
--            hung on the narrower display: they stop as one before the bar is
--            up, and its coming up (shown by the test) moves nothing (Q18);
--   8 combattext: the game's floating combat text on retail: not moved and
--            nothing running with the row off, moved once it's ticked, its own
--            place again unticked (messages the test gives it). Forever: never.
--   10 dips: standing still, hands off, a drop on the frames: the game's stack asked to lay
--            itself out again, our loop awake and asleep: no followed frame drawn off its
--            place (the user's video, 2026-12-13: the Tracked Bars dipped 2 to 4 pixels).
-- The scratch layout ("Cinematic probe") is deleted and yours put back as each
-- step ends; also on a stop, or at the next login (putBack).
-- Offline: followhud.lua, shoulderfollowmatrix.lua (player-stop, own-stop). Into CinematicDB.followTestLog.
-- Dev copy only.
local _, ns = ...

local HUD = { "PlayerCastingBarFrame", "PersonalResourceDisplayFrame", "SwingTimerMainHandFrame", "SwingTimerOffHandFrame",
	"SwingTimerRangedFrame", "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer",
	"BuffBarCooldownViewer" }
local KEYS = { "shoulderCamFrames", "combatShow", "enemyShow", "prdOn", "prHealthPlayer", "prPowerPlayer", "prHealthPrd",
	"prPowerPrd" }

local castWatch -- (the cast, beside and chain steps': the places each frame)
local SCRATCH = "Cinematic probe" -- (the layout the beside and chain steps make)
local TWO = { "PlayerCastingBarFrame", "PersonalResourceDisplayFrame" } -- (the two they follow)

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

-- The shown followed frames (names: only these) next to your player frame: none touching it.
local function Apart(r, what, names)
	local mine = Mine()
	for _, each in ipairs(mine) do
		if each[2] then
			r:Log(("%s: yours %s %s-%s across, %s-%s up"):format(what, each[1], Num(each[2][1]), Num(each[2][3]),
				Num(each[2][2]), Num(each[2][4])))
		end
	end
	if #mine == 0 then r:Skip(what .. ": no player frame on screen to keep clear of") end
	local touching, near, shown = {}, nil, 0
	for _, name in ipairs(names or HUD) do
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
	r:Log(("%s: the HUD's least slid %s, the frames on you %s, side %s; the nearest %s from yours"):format(what, Num(slide), Num(free),
		Num(mirror), near and Num(near) or "none at its height"))
	for _, line in ipairs(lines) do r:Log("  " .. line) end
	if shown == 0 then return r:Skip(what .. ": no followed frame on screen") end
	if #mine > 0 then
		r:Verdict(#touching == 0, what .. ": no followed frame touches your player frame"
			.. (#touching > 0 and (" (" .. table.concat(touching, ", ") .. ")") or ""))
	end
	return near
end

-- The scratch layout on (a copy of the game's Modern, changed by edit(system)
-- for each of its systems), or why not. Yours is kept first.
local function ScratchOn(r, edit)
	local manager, presets = _G.EditModeManagerFrame, _G.EditModePresetLayoutManager
	if ns.noRealLayout or not (C_EditMode and C_EditMode.GetLayouts and presets) then return "no Edit Mode here" end
	if manager and manager:IsShown() then return "Edit Mode is open" end
	presets = presets:GetCopyOfPresetLayouts()
	local info, kept, count = C_EditMode.GetLayouts(), {}, 0
	for _, layout in ipairs(info.layouts) do
		if layout.layoutName ~= SCRATCH then kept[#kept + 1] = layout end
		if layout.layoutType == Enum.EditModeLayoutType.Account and layout.layoutName ~= SCRATCH then count = count + 1 end
	end
	local most = _G.Constants and _G.Constants.EditModeConsts and _G.Constants.EditModeConsts.EditModeMaxLayoutsPerType or 5
	if count >= most then return ("%d account layouts already, no room for a scratch one"):format(count) end
	r:Keep("probeLayout", { from = info.activeLayout, name = ns.ActiveLayoutName() })
	local layout = Copy(presets[1])
	layout.layoutName, layout.layoutType = SCRATCH, Enum.EditModeLayoutType.Account
	for _, system in ipairs(layout.systems) do if edit then edit(system) end end
	kept[#kept + 1] = layout
	info.layouts = kept
	if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
	C_EditMode.SaveLayouts(info)
	r:Sleep(0.3)
	for i, each in ipairs(C_EditMode.GetLayouts().layouts) do
		if each.layoutName == SCRATCH then C_EditMode.SetActiveLayout(#presets + i) end
	end
	r:Sleep(1.5)
	if ns.ActiveLayoutName() ~= SCRATCH then return "the scratch layout didn't go on: " .. tostring(ns.ActiveLayoutName()) end
end
-- Deleted, and yours back on.
local function ScratchOff(from)
	if not (C_EditMode and C_EditMode.GetLayouts) then return false end
	local info, kept = C_EditMode.GetLayouts(), {}
	for _, layout in ipairs(info.layouts) do if layout.layoutName ~= SCRATCH then kept[#kept + 1] = layout end end
	if #kept == #info.layouts then return false end
	info.layouts, info.activeLayout = kept, from
	if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
	C_EditMode.SaveLayouts(info)
	C_EditMode.SetActiveLayout(from)
	return true
end
-- A frame moved this far, by its own middle (Edit Mode puts it back with your layout).
local function MoveBy(frame, dx, dy)
	local x, y = frame:GetCenter()
	local scale = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x + dx * scale, y + dy * scale)
end
local function Middle(box) return (box[1] + box[3]) / 2, (box[2] + box[4]) / 2 end
local function Said(box)
	return box and ("%s-%s across, %s-%s up"):format(Num(box[1]), Num(box[3]), Num(box[2]), Num(box[4])) or "no place"
end
-- The cast bar up from a cast still going, or its fade: waited for, 5 s past the cast
-- at most, then said. (q0329: chain stopped on its setup, 5 s after a short heal; its one
-- check held five things and the log didn't say which wasn't so.)
local function CastOver(r, when)
	local bar, prd = _G.PlayerCastingBarFrame, _G.PersonalResourceDisplayFrame
	local function Casting() return UnitCastingInfo("player") ~= nil or UnitChannelInfo("player") ~= nil end
	r:Log(("%s: the cast bar shown %s, visible %s, alpha %s, casting %s; the display shown %s, visible %s"):format(when,
		tostring(bar:IsShown()), tostring(bar:IsVisible()), Num(bar:GetAlpha()), tostring(Casting()), tostring(prd:IsShown()), tostring(prd:IsVisible())))
	if not bar:IsVisible() then return true end
	local since = GetTime()
	r:WaitFor("Waiting for your cast bar to go.", { handsOff = true, check = function()
		if Casting() then since = GetTime() end
		return not bar:IsVisible() and "gone" or GetTime() - since > 5 and "still up, no cast"
	end })
	return not bar:IsVisible()
end
-- What both scratch steps need: only the cast bar and the display followed, each on its own
-- place with nothing of the page's on it, no drop, as far to the side as it goes.
local function OnlyTwo(r, side)
	for _, key in ipairs({ "Cast", "PRD", "Swing", "Essential", "Utility", "BuffIcons", "BuffBars" }) do
		r:Set("shoulderCamFollow" .. key, key == "Cast" or key == "PRD")
	end
	for _, key in ipairs({ "shoulderCamFollowCastAcross", "shoulderCamFollowPRDAcross", "shoulderCamFollowCastHeight",
		"shoulderCamFollowPRDHeight", "shoulderCamFramesHeight", "shoulderCamFramesAcross", "shoulderCamHeight" }) do r:Set(key, 0) end
	ns.db.shoulderCamSide, ns.db.shoulderCamSpot = side, 0.4
	local marks = ns.ProfileSwitchMarks()
	r:Keep("showSelf", { value = GetCVar("nameplateShowSelf"), turnedOn = marks.prdTurnedOn, leftAlone = marks.prdLeftAlone })
	ShowSelf("1")
	Follow(false)
	PlayerInFights(true)
	SetCine(true)
end
-- Every frame: the cast bar's and the display's middles, while the bar's up or not.
local function Watch()
	local seen = {}
	castWatch = castWatch or CreateFrame("Frame")
	ns.SetOnUpdate(castWatch, function()
		if #seen >= 1500 then return end
		local bar, prd = Box(_G.PlayerCastingBarFrame), Box(_G.PersonalResourceDisplayFrame)
		local up, last = _G.PlayerCastingBarFrame:IsVisible() and true or false, seen[#seen]
		local at = { GetTime(), up, bar and (bar[1] + bar[3]) / 2, bar and bar[2], prd and (prd[1] + prd[3]) / 2 }
		-- (Waiting for the cast nothing changes: one line, not a frame each. q0329 took 773 in 11 s.)
		if last and not up and not last[2] and at[3] == last[3] and at[5] == last[5] then return end
		seen[#seen + 1] = at
	end)
	return seen
end
-- What they saw: how far the display moved at all, and how far the bar did while it was up.
local function Moves(r, seen)
	local low, high, barLow, barHigh, up, said = nil, nil, nil, nil, 0, 0
	for i, at in ipairs(seen) do
		if at[5] then low, high = math.min(low or at[5], at[5]), math.max(high or at[5], at[5]) end
		if at[2] and at[3] then
			up = up + 1
			-- (Its first frame may be read before ours has run.)
			if up > 1 then barLow, barHigh = math.min(barLow or at[3], at[3]), math.max(barHigh or at[3], at[3]) end
		end
		local was = seen[i - 1]
		if said < 40 and (not was or at[2] ~= was[2] or math.abs((at[3] or 0) - (was[3] or 0)) > 1 or math.abs((at[5] or 0) - (was[5] or 0)) > 1) then
			said = said + 1
			r:Log(("  frame %d of %d, +%.3f s: the bar %s at %s, %s up; the display at %s"):format(i, #seen, at[1] - seen[1][1],
				at[2] and "up" or "hidden", Num(at[3]), Num(at[4]), Num(at[5])))
		end
	end
	return low and high - low, barLow and barHigh - barLow, up
end

-- The camera over your shoulder here, the frames done sliding.
local function Slid(r)
	local function Over()
		local _, _, _, free = ns.ShoulderFollowDebug()
		return math.abs(free or 0) > 20, "the frames haven't slid over"
	end
	-- (Given time first: run q1320 asked the user to turn on what was on, 0.4 s early.)
	for _ = 1, 40 do
		if Over() then break end
		r:Sleep(0.2)
	end
	r:NeedsOn("the Shoulder Cam", Over)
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
-- (Why the cooldown bars were placed again since `from`, a copy of the counts then: one line.)
local function WhyPlaced(r, from)
	local _, _, now = ns.CooldownLaidCounts()
	local out = {}
	for why, n in pairs(now or {}) do
		local more = n - (from[why] or 0)
		if more > 0 then out[#out + 1] = ("%s %d"):format(why:gsub("^cooldown bar placed: ", ""), more) end
	end
	table.sort(out)
	r:Log("  bars placed again, why: " .. (#out > 0 and table.concat(out, "; ") or "never"))
end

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
	finish = function() if castWatch then ns.SetOnUpdate(castWatch, nil) end end,
	putBack = function(extra)
		local was = extra and extra.before
		if extra and type(extra.showSelf) == "table" then ShowSelf(extra.showSelf.value, extra.showSelf) end
		if extra and type(extra.probeLayout) == "table" then ScratchOff(extra.probeLayout.from) end
		if extra and extra.combatTextWas ~= nil then SetCVar("enableFloatingCombatText", extra.combatTextWas) end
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
		{ key = "page", title = "Follow HUD: turned on, and the display's row with the game's off and on", handsOff = true, run = function(r)
			Begin(r)
			r:Verdict(ns.DEFAULTS.shoulderCamFrames == true, "on to start with")
			ns.OpenOptionsAt("Shoulder Cam", nil, "shoulderCamFollowPRD")
			r:Sleep(1)
			local page = ns.shoulderCamPage
			local controls = page and page.P.controls
			local switch, row = controls and controls.shoulderCamFrames, page and page.rows.shoulderCamFollowPRD
			if not (switch and switch:IsVisible() and controls.shoulderCamFollowPRD:IsVisible()) then return r:Fail("Follow HUD isn't open") end
			switch:Click()
			r:Sleep(0.5)
			State(r, "turned on")
			local changed = {}
			for _, line in ipairs(Differs(r.followStart)) do
				if not line:find("^shoulderCamFrames ") then changed[#changed + 1] = line r:Log("  " .. line) end
			end
			r:Verdict(ns.db.shoulderCamFrames == true, "switched on: frames follow you")
			r:Verdict(#changed == 0, "... and no other setting changed")
			if not row then return r:Fail("no Personal Resource Display row") end
			r:Set("shoulderCamFollowPRD", true)
			page.Pick("hud")
			page.Frame("shoulderCamFollowPRD")
			local up, across = controls.shoulderCamFollowPRDHeight, controls.shoulderCamFollowPRDAcross
			local marks = ns.ProfileSwitchMarks()
			local was = GetCVar("nameplateShowSelf")
			if was == nil then return r:Skip("this client has no setting for the display") end
			local kept = { value = was, turnedOn = marks.prdTurnedOn, leftAlone = marks.prdLeftAlone }
			r:Keep("showSelf", kept)
			for _, value in ipairs({ "0", "1" }) do
				ShowSelf(value)
				r:Sleep(0.3)
				page.Frame("shoulderCamFollowPRD")
				r:Sleep(0.3)
				local on = value == "1"
				r:Verdict(GetCVar("nameplateShowSelf") == value and row:IsVisible() == not on and up:GetParent():IsVisible() == on
					and across:GetParent():IsVisible() == on, on and "the game's display on: the row's sliders"
					or "the game's display off: Off in the game, no sliders")
				if not on then r:Overlaps(row, page.content) end
				r:Shot("Follow HUD, the game's display " .. (on and "on" or "off"))
			end
			ShowSelf(was, kept)
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
		end },
		{ key = "slide", title = "the slide stops at your player frame, both shoulders", handsOff = true,
			proven = "followtest q0329 (retail) and q12bb (forever): 4 short of yours, both shoulders; kept up by secret mana, the stop stays",
			run = function(r)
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
			-- (Kept up by your health or power where the game won't say them, Forever: the game
			-- sets its alpha, it can be up, so the stop stays. q6e45, a shaman: -40 of -384.)
			local byGame = entry and entry.manaSecret
			r:Log(("yours down in fights: your frame ours %s, effective %s, visible %s, in fights %s; the game sets its alpha: %s"):format(
				entry and entry.alpha == 0 and "exactly 0" or Num(entry and entry.alpha), Num(_G.PlayerFrame:GetEffectiveAlpha()),
				tostring(_G.PlayerFrame:IsVisible()), tostring(ns.IsCombatShowOn("player")),
				byGame and ("yes, %s under %s"):format(byGame.health and "health" or "power " .. tostring(byGame.powerType), tostring(byGame.share)) or "no"))
			if byGame then
				near = Apart(r, "yours up or down by the game")
				r:Verdict(near and math.abs(near - 4) < 1.5, ("yours may be up by your health or power: the HUD still stops 4 short (%s)"):format(Num(near)))
			else r:Verdict(math.abs((free or 0) - (slide or 0)) < 1, ("yours down in fights: the HUD slides all the way (%s of %s)"):format(
				Num(slide), Num(free))) end
			ns.db.shoulderCamSpot, ns.db.shoulderCamFramesAcross = r.followSpot, r.followAcross
			ns.db.combatShow = Copy(r.followStart.combatShow.value)
			ns.SettingsChanged(true)
			r:Sleep(2)
		end },
		{ key = "tab", title = "Follow HUD's switch, and the turn's row on the Turning tab", handsOff = true,
			proven = "followtest q3f24: slid to -100 and back to 0, the row and its note right, four shots clean", run = function(r)
			Begin(r)
			r:Set("shoulderCamTargetTurn", ns.db.shoulderCamTargetTurn)
			ns.db.shoulderCamTargetTurn = true
			SetCine(true)
			ns.ApplyShoulderCam()
			if not ns.PageSetting("shoulderCam") then return r:Skip("the Shoulder Cam's held off (Enable Cameras?)") end
			ns.OpenOptionsAt("Controls", nil, "shoulderCamTargetFollow")
			r:Sleep(1)
			local page, shoulder = ns.controlsPage, ns.shoulderCamPage
			local switch, row = shoulder and shoulder.P.controls.shoulderCamFrames, page and page.turnRow
			if page and page.turning then page.turning.Pick("enemy") end -- (the row is under its line)
			r:Sleep(0.2)
			if not (switch and row and row.check:IsVisible()) then return r:Fail("the turn's row isn't on the Turning tab") end
			r:Verdict(ns.db.shoulderCamFrames == false and row.why:IsVisible() and not row.check:IsEnabled(),
				"Follow HUD off: the row greyed, why beside it")
			r:Overlaps(row.check, page.hosts[page.TURNING_TAB])
			r:Overlaps(row.why, page.hosts[page.TURNING_TAB])
			r:Shot("the Turning tab, Follow HUD off")
			r:Sleep(5) -- (the Shoulder Cam at rest: the switch has to wake it)
			switch:Click()
			r:Sleep(2)
			local _, slide = ns.ShoulderFollowDebug()
			r:Verdict(ns.db.shoulderCamFrames == true and not row.why:IsVisible() and row.check:IsEnabled(),
				"switched on: the row usable, the note gone")
			r:Verdict(math.abs(slide or 0) > 20, ("... and the frames slid over (%s)"):format(Num(slide)))
			r:Shot("the Turning tab, Follow HUD on")
			ns.OpenOptionsAt("Shoulder Cam", nil, "shoulderCamFrames")
			shoulder.Pick("hud")
			r:Sleep(0.5)
			r:Shot("Follow HUD, on")
			r:Sleep(4)
			switch:Click()
			r:Sleep(2)
			local _, back, _, free = ns.ShoulderFollowDebug()
			r:Verdict(ns.db.shoulderCamFrames == false and math.abs(back or 0) < 1 and math.abs(free or 0) < 1,
				("switched off: the frames back (%s, %s)"):format(Num(back), Num(free)))
			r:Shot("Follow HUD, off")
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
		{ key = "text", title = "Text on You's row: the game's text where you are, its Style page off",
			proven = "followtest q1ef0: -215 px of -217 in the shot, the game's look, its own back unticked", run = function(r)
			if ns.isRetail then return r:Skip("WoW Forever only") end
			Begin(r)
			for _, key in ipairs({ "selfTextStyle", "shoulderCamFollowSelfText", "shoulderCamFollowSelfTextHeight",
				"shoulderCamFollowSelfTextAcross", "shoulderCamFramesHeight" }) do r:Set(key, ns.db[key]) end
			ns.db.selfTextStyle, ns.db.shoulderCamFollowSelfText = false, false
			ns.db.shoulderCamFollowSelfTextHeight, ns.db.shoulderCamFollowSelfTextAcross = 0, 0
			ns.db.shoulderCamFramesHeight, ns.db.shoulderCamFramesAcross, ns.db.shoulderCamSide = 0, 0, "right"
			Follow(true)
			SetCine(true)
			ns.ApplyShoulderCam()
			ns.RefreshSelfTextStyle()
			r:Require(GetCVar("enableFloatingCombatText") == "1", "the game's floating combat text is on")
			ns.OpenOptionsAt("Shoulder Cam", nil, "shoulderCamFollowSelfText")
			r:Sleep(1)
			local page, key = ns.shoulderCamPage, "shoulderCamFollowSelfText"
			local controls = page and page.P.controls
			local check, why = controls and controls[key], page and page.rows[key]
			if not (check and why and check:IsVisible()) then return r:Fail("no Text on You button under Follow HUD") end
			local raise, across = controls[key .. "Height"], controls[key .. "Across"]
			check:Click()
			page.Frame(key)
			r:Sleep(0.3)
			r:Verdict(ns.db.shoulderCamFollowSelfText == true and ns.db.selfTextStyle == false
				and raise:IsVisible() and across:IsVisible() and not why:IsVisible(),
				"ticked, the Style page off: its two sliders there")
			r:Shot("the Text on You row, ticked")
			ns.db.selfTextStyle = true
			ns.RefreshSelfTextStyle()
			page.Frame(key)
			r:Sleep(0.3)
			r:Verdict(not raise:IsVisible() and not across:IsVisible() and why:IsVisible(),
				"the Style page on: the hint in the sliders' place")
			r:Shot("the row with the Style page on")
			ns.db.selfTextStyle = false
			ns.RefreshSelfTextStyle()
			ns.TestKit.CloseSettings()
			r:Sleep(2)
			local state, stats = ns.SelfTextState(), ns.SelfTextStats
			local spot, up = ns.ShoulderTextSpot()
			r:Log(("row %s, by %s, hooked %s; spot %s up %s"):format(tostring(state.row), state.by, tostring(state.mirrorHooked),
				Num(spot), Num(up)))
			r:Verdict(state.row and state.by == "ours" and math.abs(spot) > 40, "over your shoulder, the row has the game's text")
			local lastAt, unread = stats.mirrorLastAt, stats.mirrorUnread or 0
			r:WaitFor("HEAL YOURSELF ONCE (or take one hit).\nThe game's text should rise over your character.",
				{ check = function() return stats.mirrorLastAt ~= lastAt and "a message" end })
			local live = ns.SelfTextMirrorBoard.live
			local text = live[#live]
			-- (Its place by the board it's put from: a text with secret words gives its
			-- own points as secret, run q1ef0; the shot has it on screen.)
			local x = ns.SelfTextMirrorBoard.youX
			local start = text and text.startX
			local exact = text and text.exact
			spot = ns.ShoulderTextSpot()
			r:Shot("the game's text where you are")
			local game = _G.CombatText
			r:Log(("put %s from the game's place, the game's own %s, your spot %s; the game's frame alpha %s; exact look %s; unread %d"):format(Num(x),
				Num(start), Num(spot), Num(game:GetAlpha()), tostring(exact), (stats.mirrorUnread or 0) - unread))
			r:Verdict(text ~= nil and type(x) == "number" and math.abs(x - spot) < 2 and exact == true and game:GetAlpha() == 0
				and (stats.mirrorUnread or 0) == unread, "the game's look, its place moved to yours, the game's own hidden")
			ns.db.shoulderCamFollowSelfText = false
			ns.ShoulderUpdateFollow()
			r:Verdict(game:GetAlpha() > 0 and not ns.SelfTextState().row, "unticked: the game's own back")
		end },
		{ key = "cast", title = "each frame's own stop, through one cast",
			proven = "followtest q757b: the swing timer at -100, the cast bar at -209 from its first frame, 336 frames", run = function(r)
			Begin(r)
			PlayerInFights(true)
			Follow(true)
			SetCine(true)
			ns.db.shoulderCamSide, ns.db.shoulderCamSpot, ns.db.shoulderCamFramesAcross = "right", 0.4, 0
			ns.ApplyShoulderCam()
			r:Sleep(2)
			Slid(r)
			State(r, "as far to the side as it goes")
			Apart(r, "before the cast")
			-- (Every frame the bar's up: where its middle is, from the first one on.)
			local bar, seen = _G.PlayerCastingBarFrame, {}
			castWatch = castWatch or CreateFrame("Frame")
			ns.SetOnUpdate(castWatch, function()
				if #seen >= 600 or not bar:IsVisible() then return end
				local box = Box(bar)
				local slid, stop = ns.ShoulderFollowSlide("PlayerCastingBarFrame")
				local _, to, _, _, up = bar:GetPoint(1)
				if box then
					seen[#seen + 1] = { GetTime(), (box[1] + box[3]) / 2, box[2], slid, stop, to and to.GetName and to:GetName(), up,
						bar:GetAlpha(), UnitCastingInfo("player") ~= nil }
				end
			end)
			r:WaitFor("CAST ONE SPELL WITH A CAST TIME, your longest (a heal on yourself will do).\nStand still till it's done.",
				{ events = { "UNIT_SPELLCAST_START" }, filter = function(_, unit) return unit == "player" end })
			r:Sleep(0.7)
			local near = Apart(r, "casting")
			local _, _, _, free = ns.ShoulderFollowDebug()
			local cast, castStop, castOn = ns.ShoulderFollowSlide("PlayerCastingBarFrame")
			local swing, swingStop, swingOn = ns.ShoulderFollowSlide("SwingTimerMainHandFrame")
			r:Log(("you %s; cast bar slid %s of %s (moved by %s); swing timer %s of %s (moved by %s)"):format(Num(free), Num(cast),
				Num(castStop), tostring(castOn), Num(swing), Num(swingStop), tostring(swingOn)))
			r:Shot("casting, each frame at its own stop")
			ns.SetOnUpdate(castWatch, nil)
			if not seen[1] then return r:Fail("the cast bar was never seen up") end
			-- (Its place: where it was 0.6 s in. qbccb went by the last frame, which was
			-- somewhere else, unsaid: 236 of 237 "off it". Each change of place logged now.)
			local place, late, after, said = seen[#seen], 0, 0, 0
			for _, at in ipairs(seen) do if at[1] - seen[1][1] >= 0.6 then place = at break end end
			for i, at in ipairs(seen) do
				local off = math.abs(at[2] - place[2]) > 1
				if off and at[1] < place[1] then late = late + 1 elseif off then after = after + 1 end
				local was = seen[i - 1]
				if said < 40 and (i <= 5 or i == #seen or math.abs(at[2] - was[2]) > 1 or math.abs(at[3] - was[3]) > 1) then
					said = said + 1
					r:Log(("  frame %d of %d, +%.3f s: the bar's middle at %s, %s up; slid %s of %s; on %s %s up; alpha %s, casting %s"):format(i,
						#seen, at[1] - seen[1][1], Num(at[2]), Num(at[3]), Num(at[4]), Num(at[5]), tostring(at[6]), Num(at[7]), Num(at[8]),
						tostring(at[9])))
				end
			end
			-- (Its first frame may be read before ours has run.)
			r:Verdict(late <= 1, ("the cast bar was at its place from its first frame (%d frames off it before that)"):format(late))
			r:Verdict(after == 0, ("... and stayed there while it was up (%d of %d frames off it)"):format(after, #seen))
			r:Verdict(cast ~= nil and math.abs(cast - castStop) < 1 and (math.abs(cast - free) < 1 or near and math.abs(near - 4) < 1.5),
				("the cast bar went as far as you, or up to your player frame (%s of %s)"):format(Num(cast), Num(free)))
			if castOn == swingOn then
				r:Skip("the swing timer and the cast bar ride on one frame in this layout: no stops of their own to see")
			elseif not swing or math.abs(free) - math.abs(swing) < 2 then
				r:Skip(("the swing timer had room for the whole slide (%s)"):format(Num(swing)))
			else
				r:Verdict(math.abs(cast) > math.abs(swing) + 2, ("the swing timer stopped (%s), the cast bar went on (%s)"):format(Num(swing),
					Num(cast)))
			end
			ns.db.shoulderCamSpot, ns.db.shoulderCamFramesAcross = r.followSpot, r.followAcross
			ns.db.combatShow = Copy(r.followStart.combatShow.value)
			ns.SettingsChanged(true)
		end },
		{ key = "beside", title = "two side by side, left shoulder: one cast",
			proven = "followtest q0329 (retail) and q6e45 (forever): the bar where worked out, 4 short of yours, its neighbor not moved", run = function(r)
			Begin(r)
			CastOver(r, "before")
			local bar, prd = _G.PlayerCastingBarFrame, _G.PersonalResourceDisplayFrame
			local _, to, _, x, y = bar:GetPoint(1)
			local container = _G.BottomManagedFrameContainer
			r:Log(("the cast bar before: on %s %s %s, shown since the /reload: %s"):format(tostring(to and to.GetName and to:GetName()),
				Num(x), Num(y), to == container and "yes" or "no"))
			OnlyTwo(r, "left")
			local why = ScratchOn(r)
			if why then return r:Skip(why) end
			_, to = bar:GetPoint(1)
			local box, stack = Box(bar), Box(container)
			r:Require(prd:IsVisible() and bar:IsInDefaultPosition(), "the display is up, the cast bar in the game's own place")
			local left, bottom, right, top = ns.ShoulderSide.Stacked(bar, box[3] - box[1], box[4] - box[2])
			local will = left and { left, bottom, right, top }
			r:Log(("on the scratch layout the bar hangs on %s, read at %s; the stack %s; where it will be: %s; the game will show it: %s"):format(
				tostring(to and to.GetName and to:GetName()), Said(box), Said(stack), Said(will), tostring(ns.ShoulderSide.Comes(bar))))
			if not will then return r:Fail("no place worked out for the hidden cast bar") end
			-- (Yours in the bar's way on the right, the display against its left.)
			local mid, high = Middle(will)
			local art = Mine()[1]
			r:Require(art and art[2], "your player frame is on screen")
			local _, artHigh = Middle(art[2])
			MoveBy(_G.PlayerFrame, will[3] + 60 - art[2][1], high - artHigh)
			local prdBox = Box(prd)
			local _, prdHigh = Middle(prdBox)
			MoveBy(prd, will[1] - 10 - prdBox[3], high - prdHigh)
			r:Sleep(0.3)
			Follow(true)
			ns.ApplyShoulderCam()
			r:Sleep(2)
			Slid(r)
			State(r, "left shoulder, side by side")
			Apart(r, "before the cast", TWO)
			local seen = Watch()
			r:WaitFor("CAST ONE SPELL WITH A CAST TIME, your longest (a heal on yourself, or your Hearthstone).\nStand still till it's done.",
				{ events = { "UNIT_SPELLCAST_START" }, filter = function(_, unit) return unit == "player" end })
			r:Sleep(0.6)
			local now, prdNow, yours = Box(bar), Box(prd), Mine()[1][2]
			Apart(r, "casting", TWO)
			r:Shot("left shoulder: your frame, the cast bar, the display", { before = 0.1 })
			ns.SetOnUpdate(castWatch, nil)
			local moved, barMoved, up = Moves(r, seen)
			if up == 0 or not now then return r:Fail("the cast bar was never seen up") end
			r:Verdict(math.abs(now[2] - will[2]) < 1.5, ("the bar came up where the stack's top says (%s up, worked out %s)"):format(Num(now[2]),
				Num(will[2])))
			local barNow = Middle(now)
			r:Verdict(barNow - mid > 20 and math.abs(yours[1] - now[3] - 4) < 1.5, ("left shoulder: the bar slid right (%s), 4 short of yours (%s)"):format(
				Num(barNow - mid), Num(yours[1] - now[3])))
			r:Verdict(math.abs(now[1] - prdNow[3] - 4) < 1.5, ("the display stopped 4 short of the bar (%s)"):format(Num(now[1] - prdNow[3])))
			r:Verdict(moved and moved < 1, ("the display didn't move as the cast began (%s)"):format(Num(moved)))
			r:Verdict(barMoved and barMoved < 1, ("the bar was at its place from its first frame (%s over %d frames)"):format(Num(barMoved), up))
			Follow(false)
			r:Sleep(1)
			CastOver(r, "before your layout comes back")
			local from = CinematicDB.followTestUndo.extra.probeLayout
			ScratchOff(from.from)
			r:Sleep(1)
			r:Verdict(ns.ActiveLayoutName() == from.name, "your layout back: " .. tostring(ns.ActiveLayoutName()))
		end },
		{ key = "chain", title = "a wide cast bar hung on the display", handsOff = true,
			proven = "followtest q92c2 (retail) and q6e45 (forever): both stopped at -76, the bar coming up moved neither", run = function(r)
			Begin(r)
			CastOver(r, "before")
			OnlyTwo(r, "right")
			local bar, prd, systems = _G.PlayerCastingBarFrame, _G.PersonalResourceDisplayFrame, Enum.EditModeSystem
			local why = ScratchOn(r, function(system)
				if system.system == systems.CastBar then
					system.isInDefaultPosition = false
					system.anchorInfo = { point = "TOP", relativeTo = "PersonalResourceDisplayFrame", relativePoint = "BOTTOM", offsetX = 0, offsetY = -6 }
					for _, setting in ipairs(system.settings) do
						if setting.setting == Enum.EditModeCastBarSetting.BarSize then setting.value = 5 end -- (150%: steps of 10 from 100)
					end
				elseif system.system == systems.PersonalResourceDisplay then
					for _, setting in ipairs(system.settings) do
						if setting.setting == Enum.EditModePersonalResourceDisplaySetting.BarWidth then setting.value = 0 end -- (the narrowest)
					end
				end
			end)
			if why then return r:Skip(why) end
			local _, to = bar:GetPoint(1)
			local box, prdBox, art = Box(bar), Box(prd), Mine()[1]
			r:Log(("the bar hangs on %s, %s; the display %s; the game will show it: %s"):format(tostring(to and to.GetName and to:GetName()),
				Said(box), Said(prdBox), tostring(ns.ShoulderSide.Comes(bar))))
			r:Require(to == prd, "the bar hangs on the display")
			-- (Up with no cast: hidden by the test, it isn't in the game's stack here.)
			if not CastOver(r, "on the scratch layout") then
				r:Log("a cast bar left up: hidden by the test")
				bar:Hide()
			end
			if not prd:IsVisible() then
				r:Log(("the display isn't up: the game's setting %s, its own %s; shown by the test"):format(tostring(GetCVar("nameplateShowSelf")),
					tostring(prd.GetVisibleSetting and prd:GetVisibleSetting())))
				prd:Show()
			end
			r:Require(prd:IsVisible(), "the display is up")
			r:Require(not bar:IsVisible(), "the bar is hidden")
			r:Require(box and art and art[2], "the bar and your player frame have places")
			r:Require(box[3] - box[1] > prdBox[3] - prdBox[1] + 20, "the bar is wider than the display")
			-- (The display to the middle, 420 up; yours 80 clear of the bar's left, at their height.)
			local prdMid = Middle(prdBox)
			MoveBy(prd, UIParent:GetWidth() / 2 - prdMid, 420 - prdBox[2])
			r:Sleep(0.2)
			box = Box(bar)
			local _, high = Middle(box)
			local _, artHigh = Middle(art[2])
			MoveBy(_G.PlayerFrame, box[1] - 80 - art[2][3], high + 10 - artHigh)
			local home = Middle(box)
			r:Sleep(0.3)
			Follow(true)
			ns.ApplyShoulderCam()
			r:Sleep(2)
			Slid(r)
			State(r, "right shoulder, the bar on the display")
			Apart(r, "the bar hidden", TWO)
			local slid = Middle(Box(bar)) - home
			r:Verdict(math.abs(slid + 76) < 1.5, ("with the bar hidden both stopped where it would touch yours (%s of -76)"):format(Num(slid)))
			-- (Shown by the test: it isn't in the game's stack here, so nothing of the game's moves it.)
			local seen = Watch()
			r:Sleep(0.5)
			bar:Show()
			bar:SetAlpha(1)
			r:Sleep(1)
			Apart(r, "the bar up", TWO)
			r:Shot("right shoulder: the wide cast bar on the display, beside your frame", { before = 0.5 })
			ns.SetOnUpdate(castWatch, nil)
			bar:Hide()
			local moved, barMoved, up = Moves(r, seen)
			r:Verdict(up > 0 and moved and moved < 1 and barMoved and barMoved < 1, ("the bar coming up moved neither (the display %s, the bar %s, %d frames up)"):format(
				Num(moved), Num(barMoved), up))
			Follow(false)
			r:Sleep(1)
			CastOver(r, "before your layout comes back")
			local from = CinematicDB.followTestUndo.extra.probeLayout
			ScratchOff(from.from)
			r:Sleep(1)
			r:Verdict(ns.ActiveLayoutName() == from.name, "your layout back: " .. tostring(ns.ActiveLayoutName()))
		end },
		{ key = "combattext", title = "the game's floating combat text: off, ticked, off again", handsOff = true,
			proven = "followtest q92c2 (retail): 34 of 34 moves followed, at your -321.8, its own place once unticked", run = function(r)
			Begin(r)
			local follow = ns.CombatTextFollow
			r:Set("shoulderCamFollowCombatText", true)
			r:Set("shoulderCamFollowCombatTextAcross", 0)
			ns.db.shoulderCamSide, ns.db.shoulderCamSpot, ns.db.shoulderCamFramesAcross = "right", 0.4, 0
			if not ns.isRetail then
				Follow(true)
				ns.ApplyShoulderCam()
				r:Verdict(not follow.on, "WoW Forever: ticked, and still nothing running")
				return Follow(false)
			end
			r:Keep("combatTextWas", GetCVar("enableFloatingCombatText"))
			SetCVar("enableFloatingCombatText", "1")
			if not _G.CombatText and _G.CombatText_LoadUI then _G.CombatText_LoadUI() end
			r:Sleep(0.5)
			local game = _G.CombatText
			if not (game and game.AddMessage and game.activeFontStrings and _G.CombatTextUtil) then
				return r:Skip("this client's combat text isn't made as Forever's is: " .. type(game))
			end
			-- One message through the game's own code: how far off its own place it was drawn.
			local function Message(words)
				follow.ResetStats()
				game:AddMessage(words, _G.CombatTextUtil.StandardScroll, 1, 1, 1)
				local text = game.activeFontStrings[#game.activeFontStrings]
				r:Sleep(0.4)
				local box = text and Box(text)
				local off = box and text.startX and (Middle(box)) - text.startX * WorldFrame:GetEffectiveScale() / UIParent:GetEffectiveScale()
				local _, _, _, free = ns.ShoulderFollowDebug()
				r:Log(("%s: on %s, hooked %s, moves seen %d, moved %d, secret %d, error %s; drawn at %s, the game's own startX %s; you %s"):format(words,
					tostring(follow.on), tostring(text and follow.Hooked(text)), follow.stats.seen, follow.stats.slid, follow.stats.secret,
					tostring(follow.stats.err), Num(box and (Middle(box))), Num(text and text.startX), Num(free)))
				return off, free, text
			end
			ns.db.shoulderCamFollowCombatText = false
			Follow(true)
			ns.ApplyShoulderCam()
			r:Sleep(2)
			Slid(r)
			local off = Message("The row off")
			r:Verdict(not follow.on and follow.stats.seen == 0, "the row off: nothing running, no move seen")
			r:Sleep(3) -- (its text back in the game's pool)
			ns.db.shoulderCamFollowCombatText = true
			ns.ShoulderUpdateFollow()
			local on, free, text = Message("Ticked")
			r:Verdict(follow.on and text and follow.Hooked(text) and follow.stats.slid > 0 and not follow.stats.err, "ticked mid-session, no /reload: its moves followed")
			r:Verdict(on and off and math.abs(on - off - free) < 3, ("... and it's drawn over where you are (%s further than before, you %s)"):format(
				Num(on and off and on - off), Num(free)))
			r:Shot("the game's combat text, ticked", { before = 0.1 })
			r:Sleep(2)
			ns.db.shoulderCamFollowCombatText = false
			ns.ShoulderUpdateFollow()
			local again = Message("Off again")
			r:Verdict(not follow.on and follow.stats.seen == 0 and again and off and math.abs(again - off) < 3,
				("unticked: not followed, its own place again (%s)"):format(Num(again and off and again - off)))
			Follow(false)
		end },
		{ key = "dips", title = "the stack laid out again: no frame goes up or down", handsOff = true, run = function(r)
			Begin(r)
			local stack = _G.BottomManagedFrameContainer
			if not (stack and stack.MarkDirty) then return r:Skip("no stack of the game's on this client") end
			Follow(true)
			SetCine(true)
			ns.ApplyShoulderCam()
			r:Sleep(2)
			Slid(r)
			State(r, "standing still")
			for _, line in ipairs((ns.ShoulderFollowDebug())) do r:Log("  " .. line) end
			-- (What the fault took: the lowest shown one in the stack, and the bars' top what stops the drop.)
			local tilt, shown = ns.ShoulderTilt, {}
			for _, name in ipairs(HUD) do if _G[name] and ns.ShoulderFollowSlide(name) then shown[_G[name]] = true end end
			-- (A drop on them, whatever the layout: Lowest point 10 under where the lowest is. Run
			-- q1320 passed with none on, where the fault can't show.)
			local top, before = tilt.BarsTop(), (tilt.Lowest(shown, true))
			if not before then return r:Skip("no followed frame's height can be read") end
			r:Set("shoulderCamFramesFloor", math.floor(before - 10 - top))
			r:Sleep(2)
			local lowest, which = tilt.Lowest(shown, true)
			local drop = before - (lowest or before)
			local floor = top + (tonumber(ns.db.shoulderCamFramesFloor) or 0)
			local low = which and which:GetName() or nil
			local inStack = which and which.isBottomManagedFrame and which:IsInDefaultPosition() and true or false
			local due = tilt.Lift(GetCameraZoom(), ns.db.shoulderCamFramesStrength)
			r:Log(("the lowest is %s at %s, in the game's stack %s; the floor %s; the drop due %s, %s on them"):format(tostring(low), Num(lowest),
				tostring(inStack), Num(floor), Num(due), Num(drop)))
			local floored = lowest and drop > 5 and math.abs(lowest - floor) < 1.5 or false
			-- (What was drawn: each frame's place as the next one starts, in a timer, which runs before every
			-- OnUpdate (rule forever.frame order). Run q538c looked in an OnUpdate, between the game's layout
			-- and our move back in the same frame, and failed on what was never drawn.)
			local counting, laid, sampling, way = true, 0, true, nil
			hooksecurefunc(stack, "Layout", function()
				if not counting then return end
				laid = laid + 1
			end)
			local function Look()
				if not sampling then return end
				if way then
					way.frames = way.frames + 1
					for _, name in ipairs(HUD) do
						local box = _G[name] and shown[_G[name]] and Box(_G[name])
						if box then
							local at = way.at[name]
							if not at then at = { x = box[1], y = box[2], off = 0, most = 0, across = 0 } way.at[name] = at end
							local up, over = math.abs(box[2] - at.y), math.abs(box[1] - at.x)
							if up > 0.6 or over > 1.5 then at.off = at.off + 1 end
							at.most, at.across = math.max(at.most, up), math.max(at.across, over)
						end
					end
				end
				C_Timer.After(0, Look)
			end
			C_Timer.After(0, Look)
			-- (Each way: the stack asked 8 times, our loop asleep each time, or kept awake as in a fight.)
			local perfOld = ns.perfOld
			-- (Off: from its place before the first layout, ten frames' worth. Run q76ea went by the first one
			-- drawn after it, the one at fault, and counted the good ones.)
			local function Way(title, asleep)
				ns.perfOld = not asleep and { shoulderSleep = true } or perfOld
				r:Sleep(1)
				local was, slept = laid, 0
				way = { frames = 0, at = {} }
				r:Sleep(0.3)
				for _ = 1, 8 do
					for _ = 1, 15 do
						if not asleep or ns.ShoulderDriveState().asleep then break end
						r:Sleep(0.1)
					end
					if ns.ShoulderDriveState().asleep then slept = slept + 1 end
					stack:MarkDirty()
					r:Sleep(0.3)
				end
				local own, up, over, off = way, 0, 0, 0
				way = nil
				ns.perfOld = perfOld
				for _, name in ipairs(HUD) do
					local at = own.at[name]
					if at then
						up, over, off = math.max(up, at.most), math.max(over, at.across), math.max(off, at.off)
						if at.off > 0 then
							r:Log(("  %s drawn off its place in %d frames: %.1f up or down, %.1f across"):format(name, at.off, at.most, at.across))
						end
					end
				end
				r:Log(("%s: %d frames drawn, laid out %d times, our loop asleep %d of 8; at most %.2f up or down, %.2f across, off in %d"):format(
					title, own.frames, laid - was, slept, up, over, off))
				return up < 0.6 and over < 1.5, laid - was, slept, own.frames
			end
			local awake, laidAwake, sleptAwake, frames = Way("awake", false)
			local asleep, laidAsleep, slept = Way("asleep", true)
			sampling, counting = false, false
			r:Verdict(laidAwake >= 8 and laidAsleep >= 8 and frames > 60, "the game laid its stack out each time")
			r:Verdict(sleptAwake == 0 and slept >= 6, ("our loop kept awake, then asleep (%d, %d of 8)"):format(sleptAwake, slept))
			if not (floored and inStack) then
				r:Fail("set up: no drop on them, stopped by the floor with a stacked frame the lowest, so this proves nothing")
			end
			r:Verdict(awake, "our loop awake, as in a fight: no frame drawn off its place")
			r:Verdict(asleep, "our loop asleep: no frame drawn off its place")
			Follow(false)
		end },
		-- (/perf 2026-12-29: a pull's frame lays the stack out many times, and each was a whole look and a whole placing
		-- of every cooldown bar. Eight rounds in one frame, old and new, in one session.)
		{ key = "rounds", title = "the stack laid out eight times in a frame, old and new", handsOff = true,
			gameOnly = "the game's own stack and Cooldown Manager laid out for real: the stand-ins have neither", run = function(r)
			Begin(r)
			local stack = _G.BottomManagedFrameContainer
			local inner = stack and stack.BottomManagedLayoutContainer
			if not (stack and stack.Layout and inner and inner.Layout) then return r:Skip("no stack of the game's on this client") end
			if not (ns.ShoulderLaidCounts and ns.CooldownLaidCounts) then return r:Fail("the new code isn't loaded: /reload first") end
			-- (Close the gaps on for every bar, the bars' other choices as they are.)
			local defaults = Copy(ns.db.cooldownGroupDefaults or {})
			for _, group in pairs(ns.COOLDOWN_CENTER_BARS) do
				defaults[group] = defaults[group] or {}
				defaults[group].center = true
			end
			r:Set("cooldownGroupDefaults", defaults)
			Follow(true)
			SetCine(true)
			ns.ApplyShoulderCam()
			ns.CenterCooldownIcons()
			r:Sleep(2)
			Slid(r)
			State(r, "standing still")
			local function Places()
				local out = {}
				for _, name in ipairs(HUD) do
					local box = _G[name] and _G[name]:IsVisible() and Box(_G[name])
					if box then out[#out + 1] = ("%s %.1f,%.1f"):format(name, box[1], box[2]) end
				end
				ns.EachCooldownIcon(function(icon, _, bar)
					local ok, _, _, _, x, y = pcall(icon.GetPoint, icon, 1)
					x, y = ok and ns.TestSteps.Num(x), ok and ns.TestSteps.Num(y)
					if x and y then out[#out + 1] = ("%s %.1f,%.1f"):format(bar, x, y) end
				end)
				table.sort(out)
				return table.concat(out, "; "), #out
			end
			local places, slept, counted = {}, {}, {}
			local function Measure(flag)
				return function(half)
					local key, total, bursts = flag .. " " .. half, 0, 8
					slept[key] = 0
					local w0, a0 = ns.ShoulderLaidCounts()
					local p0, s0, why = ns.CooldownLaidCounts()
					why = Copy(why)
					for _ = 1, bursts do
						for _ = 1, 25 do
							if ns.ShoulderDriveState().asleep then break end
							r:Sleep(0.1)
						end
						if ns.ShoulderDriveState().asleep then slept[key] = slept[key] + 1 end
						local from = debugprofilestop()
						for _ = 1, 8 do
							stack:Layout()
							inner:Layout()
						end
						total = total + debugprofilestop() - from
						places[key] = Places()
						r:Sleep(0.2)
					end
					local w1, a1 = ns.ShoulderLaidCounts()
					local p1, s1 = ns.CooldownLaidCounts()
					counted[key] = { w1 - w0, a1 - a0, p1 - p0, s1 - s0 }
					r:Log(("  %s: %.0f us a burst, asleep %d of %d; whole looks %d, put back %d; bars placed %d, left %d"):format(key,
						1000 * total / bursts, slept[key], bursts, w1 - w0, a1 - a0, p1 - p0, s1 - s0))
					WhyPlaced(r, why)
					return 1000 * total / bursts
				end
			end
			local _, seen = Places()
			r:Verdict(seen > 0, ("%d followed frames and cooldown icons to compare"):format(seen))
			for _, flag in ipairs({ "stackLooks", "barRelaid" }) do
				ns.TestSteps.AB(r, { flag = flag, measure = Measure(flag),
					what = (flag == "stackLooks" and "Shoulder Cam" or "Close the gaps") .. ": eight rounds cost less (microseconds)" })
				local off, on = places[flag .. " off"], places[flag .. " on"]
				r:Verdict(off == on, flag .. ": every frame and icon in the same place, old and new")
				if off ~= on then r:Log("  old " .. tostring(off)) r:Log("  new " .. tostring(on)) end
			end
			local looks, bars = counted["stackLooks on"], counted["barRelaid on"]
			r:Verdict(slept["stackLooks on"] >= 6 and looks[2] > looks[1], "most looks were put-backs")
			r:Verdict(bars[4] > bars[3], "most bars were left as they were")
			Follow(false)
		end },
		-- (Run qd905, 2026-12-29: as something joined the stack, two cooldown bars were drawn one frame on the game's
		-- place, 152.8 across. Only the new code was tried: is it ours of 2026-12-29, or as before? One cast each way.)
		{ key = "joins", title = "a cast bar joins the stack: no frame drawn off its place, old and new", run = function(r)
			Begin(r)
			if not ns.ShoulderLaidCounts then return r:Fail("the new code isn't loaded: /reload first") end
			Follow(true)
			SetCine(true)
			ns.ApplyShoulderCam()
			r:Sleep(2)
			Slid(r)
			State(r, "standing still")
			local slide = math.abs((select(4, ns.ShoulderFollowDebug())) or 0)
			local hadTable = ns.perfOld
			local function Way(title, old)
				ns.perfOld = Copy(hadTable or {})
				ns.perfOld.stackLooks = old or nil
				r:Sleep(1)
				local home, off, frames, watching, lines = {}, 0, 0, true, 0
				for _, name in ipairs(HUD) do
					local box = name ~= "PlayerCastingBarFrame" and _G[name] and _G[name]:IsVisible() and Box(_G[name])
					if box then home[name] = (box[1] + box[3]) / 2 end
				end
				-- (As drawn: read in a timer, before any OnUpdate of the next frame, as dips does.)
				local function Look()
					if not watching then return end
					frames = frames + 1
					local bad = false
					for name, x in pairs(home) do
						local box = _G[name]:IsVisible() and Box(_G[name])
						local by = box and (box[1] + box[3]) / 2 - x or 0
						if math.abs(by) > slide / 2 then
							bad = true
							if lines < 12 then
								lines = lines + 1
								r:Log(("    %s, frame %d: %s off by %.1f, casting %s, our loop asleep %s"):format(title, frames, name, by,
									tostring(UnitCastingInfo("player") ~= nil), tostring(ns.ShoulderDriveState().asleep)))
							end
						end
					end
					if bad then off = off + 1 end
					C_Timer.After(0, Look)
				end
				C_Timer.After(0, Look)
				local w0, a0 = ns.ShoulderLaidCounts()
				local cast = r:WaitFor("CAST ONE SPELL WITH A CAST TIME, standing still (" .. title .. ")",
					{ events = { "UNIT_SPELLCAST_START" }, filter = function(_, unit) return unit == "player" end })
				r:Sleep(4)
				watching = false
				ns.perfOld = hadTable
				local w1, a1 = ns.ShoulderLaidCounts()
				local seen = 0
				for _ in pairs(home) do seen = seen + 1 end
				r:Log(("  %s: %d frames drawn, %d followed frames watched, off their place in %d; whole looks %d, put back %d"):format(title,
					frames, seen, off, w1 - w0, a1 - a0))
				return cast ~= false and seen > 0 and frames > 60, off
			end
			local okOld, old = Way("the old way, 1 of 2", true)
			local okNew, new = Way("the new way, 2 of 2", false)
			r:Verdict(okOld and okNew and slide > 20, "both casts were watched, the frames slid over")
			r:Verdict(new <= old, ("the new way flickers no more than the old (%d and %d frames)"):format(new, old))
			r:Verdict(new == 0, "no followed frame drawn off its place as the cast bar comes and goes")
			Follow(false)
		end },
		{ key = "pull", title = "one real pull: how often the stack is laid out in its frames", run = function(r)
			Begin(r)
			if not (ns.ShoulderLaidCounts and ns.CooldownLaidCounts) then return r:Fail("the new code isn't loaded: /reload first") end
			Follow(true)
			SetCine(true)
			ns.ApplyShoulderCam()
			r:Sleep(1)
			local most, longest, started, watching = { 0, 0, 0, 0 }, 0, nil, true
			local last = { 0, 0, 0, 0 }
			last[1], last[2] = ns.ShoulderLaidCounts()
			last[3], last[4] = ns.CooldownLaidCounts()
			local from = Copy(last)
			local whyFrom = Copy((select(3, ns.CooldownLaidCounts())))
			local lastAt = debugprofilestop()
			local function Look()
				if not watching then return end
				local at = debugprofilestop()
				if InCombatLockdown() and not started then started = GetTime() end
				local a, b = ns.ShoulderLaidCounts()
				local c, d = ns.CooldownLaidCounts()
				most[1], most[2] = math.max(most[1], a - last[1]), math.max(most[2], b - last[2])
				most[3], most[4] = math.max(most[3], c - last[3]), math.max(most[4], d - last[4])
				last[1], last[2], last[3], last[4] = a, b, c, d
				if started and GetTime() - started < 0.3 then longest = math.max(longest, at - lastAt) end
				lastAt = at
				C_Timer.After(0, Look)
			end
			C_Timer.After(0, Look)
			r:WaitFor("Pull one mob, CineMode on", { check = function() return InCombatLockdown() end })
			r:Sleep(3)
			watching = false
			r:Log(("a pull: whole looks %d, put back %d; bars placed %d, left %d"):format(last[1] - from[1], last[2] - from[2],
				last[3] - from[3], last[4] - from[4]))
			WhyPlaced(r, whyFrom)
			r:Log(("  the most in one frame: %d, %d; %d, %d; the pull's longest frame %.1f ms"):format(most[1], most[2], most[3], most[4], longest))
			r:Verdict(last[2] - from[2] + last[4] - from[4] > 0, "repeated layouts were met and not worked out again")
			Follow(false)
		end },
	},
})
