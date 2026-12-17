-- /cine debug flareui: FlareUI's target frame with ours (Support/FlareUI.lua).
-- Player report 2026-11-23: "the target frame is super glitchy" with both on.
-- In the Gamepad UI FlareUI keeps the game's TargetFrame shown at alpha 0 over
-- its own (the gamepad target menu needs it up); our Target row put it back to
-- full each time it came back, a frozen game frame over FlareUI's. It's left
-- alone now. Runs in either mode and says which; the Gamepad UI is the case
-- the fix is for (Forever decides it at login, from the gamepad in use).
-- Steps:
--   0 solo    FlareUI alone with Cinematic (a Reload), if it isn't loaded
--   1 setup   FlareUI up, its target frame made (its ready recipe below: you
--             turn Unit Frames on if it's off); mode; how TargetFrame is kept
--   2 target  you target anything (skipped if you already have a target)
--   3 rows    hands off: the Target row hidden, then shown, then CineMode on
--             and off: TargetFrame stays invisible each time (gamepad), and
--             FlareUI's frame hides and comes back; a shot of each
--   tracker   you advance a quest objective, CineMode off, then again with it
--             on (Skip for either): nothing of the game's tracker or our
--             stand-in drawn over FlareUI's, and every call on the game's
--             tracker logged with its caller (player report 2026-12-09)
--   4 own     hands off: its frames the addon test can't see up (buff
--             reminders, loot feed, flag carriers, the box behind the event
--             boxes: each made only when its option is on, or in a
--             battleground): each one made is shown, its row hidden, then
--             shown, and put back. (2026-11-25, the addon kit's first run.)
--   texton    FlareUI's scrolling combat text turned on (a Reload)
--   text      one short fight: your combat text drawn by FlareUI (Theirs),
--             then by Text on You (Ours), never both
--   quiet     hands off: CineMode's Hide combat text out of combat quiets
--             FlareUI's text too
--   5 back    your addon list back (a Reload), if step 0 changed it
-- Into CinematicDB.flareUISupportTestLog. Dev copy only.
local _, ns = ...

local function Gamepad()
	local style = _G.C_InputInterfaceStyle
	return style ~= nil and Enum.InputDeviceInterfaceType ~= nil
		and style.GetCurrentStyle() == Enum.InputDeviceInterfaceType.Gamepad
end
local function Ours() return _G.FlareUI_UF_Target end
local function Game() return _G.TargetFrame end
-- How FlareUI keeps the game's frame: "kept" (gamepad: up at 0), "parked"
-- (hidden for good) or "its own" (FlareUI's target frame off).
local function Mode()
	local frame = Game()
	if not rawget(frame, "FlareUI_Hidden") then return "its own" end
	return ns.Flag(frame:IsShown()) and "kept" or "parked"
end

-- (The tracker step: every Show, Hide, SetShown, SetAlpha, SetScale and
-- SetParent on the game's quest tracker, with where it came from, while
-- trackerRec is a table. Hooked once a session: nil after, one check a call.)
local trackerRec, trackerHooked
local function HookGameTracker(game)
	if trackerHooked then return end
	trackerHooked = true
	for _, method in ipairs({ "Show", "Hide", "SetShown", "SetAlpha", "SetScale", "SetParent" }) do
		if game[method] then
			hooksecurefunc(game, method, function(_, value)
				if not trackerRec or #trackerRec >= 80 then return end
				local stack = (debugstack(2, 4, 0) or ""):gsub("Interface[/\\]AddOns[/\\]", ""):gsub("\n", " < ")
				trackerRec[#trackerRec + 1] = ("%.2f %s(%s) from %s"):format(GetTime(), method,
					(issecretvalue and issecretvalue(value)) and "secret" or tostring(value), stack)
			end)
		end
	end
end

-- (The hover step: the same for the Minimap, whose spot is under FlareUI's
-- buffs: every move, size, alpha, mouse and parent call, with its caller,
-- while minimapRec is a table. Run q4f4f: the mouse on FlareUI's buffs read
-- the Minimap as under it, then the world, every ~4 s. One line per caller
-- and call, counted: a call made every frame doesn't fill the log.)
local minimapRec, minimapHooked
local function HookMinimap()
	if minimapHooked or not _G.Minimap then return end
	minimapHooked = true
	for _, method in ipairs({ "Show", "Hide", "SetAlpha", "SetScale", "SetSize", "SetPoint", "ClearAllPoints",
		"AdjustPointsOffset", "SetParent", "EnableMouse", "SetMouseClickEnabled", "SetMouseMotionEnabled" }) do
		if _G.Minimap[method] then
			hooksecurefunc(_G.Minimap, method, function(_, a, b)
				if not minimapRec then return end
				local function Plain(v) return (issecretvalue and issecretvalue(v)) and "secret" or tostring(v) end
				local stack = (debugstack(2, 3, 0) or ""):gsub("Interface[/\\]AddOns[/\\]", ""):gsub("\n", " < ")
				local key = method .. " from " .. stack
				local seen = minimapRec.byKey[key]
				if seen then
					seen.count = seen.count + 1
					seen.last = ("%.2f (%s, %s)"):format(GetTime(), Plain(a), Plain(b))
				elseif #minimapRec.list < 60 then
					seen = { key = key, count = 1, first = ("%.2f (%s, %s)"):format(GetTime(), Plain(a), Plain(b)) }
					minimapRec.byKey[key] = seen
					minimapRec.list[#minimapRec.list + 1] = seen
				end
			end)
		end
	end
end

-- (The bars step: every frame still drawn in the band under the action bars,
-- the middle 40% of the screen's width, its bottom 12%: name, strata, alpha,
-- screen rect, mouse, three parents. Each frame looked at in pcall, any value
-- not a plain number skipped: q1dae stopped on a restricted frame's GetRect,
-- qb74c on a frame with no effective alpha; those are counted. On ns for
-- Tools/offline/flarehover.lua.)
local function BandFrames()
	local sw, sh = _G.GetScreenWidth() * UIParent:GetEffectiveScale(), _G.GetScreenHeight() * UIParent:GetEffectiveScale()
	local left, right, top = sw * 0.3, sw * 0.7, sh * 0.12
	local function Plain(v) return type(v) == "number" and not (issecretvalue and issecretvalue(v)) end
	local function Look(f)
		if f.IsForbidden and f:IsForbidden() then return nil end
		if not ns.Flag(f:IsVisible()) then return nil end
		local alpha = f:GetEffectiveAlpha()
		if not Plain(alpha) or alpha <= 0.05 then return nil end
		local l, b, w, h = f:GetRect()
		local scale = f:GetEffectiveScale()
		if not (Plain(l) and Plain(b) and Plain(w) and Plain(h) and Plain(scale)) or w <= 4 or h <= 4 then return nil end
		l, b, w, h = l * scale, b * scale, w * scale, h * scale
		if not (l < right and l + w > left and b < top and w < sw * 0.9) then return nil end
		local chain, p = {}, f
		for _ = 1, 3 do
			p = p:GetParent()
			if not p then break end
			chain[#chain + 1] = p:GetName() or p:GetDebugName()
		end
		return ("%s (%s, alpha %.2f, %.0f,%.0f %.0fx%.0f px, mouse %s) < %s"):format(f:GetDebugName(),
			f:GetFrameStrata(), alpha, l, b, w, h, tostring(ns.Flag(f:IsMouseEnabled())), table.concat(chain, " < "))
	end
	local drawn, refused, frame = {}, 0, EnumerateFrames()
	while frame do
		local ok, line = pcall(Look, frame)
		if not ok then
			refused = refused + 1
		elseif line then
			drawn[#drawn + 1] = line
		end
		if #drawn >= 40 then break end
		frame = EnumerateFrames(frame)
	end
	return drawn, refused
end
ns.FlareBandFrames = BandFrames

-- (The bars step: the action bar rows FlareUI's own bars and gryphons fade in.)
local BAR_ROW_KEYS = { "mainbar", "bottomleft", "bottomright", "right1", "right2", "bar6", "bar7", "bar8", "art" }

local function Fields(r, label)
	r:Fields(label, {
		gameShown = function() return Game():IsShown() end,
		gameVisible = function() return Game():IsVisible() end,
		gameAlpha = function() return Game():GetAlpha() end,
		gameEffective = function() return Game():GetEffectiveAlpha() end,
		gameFaded = function() return ns.IsFaded(Game()) end,
		leftAlone = function() return ns.IsLeftAlone("TargetFrame") end,
		flareShown = function() return Ours():IsShown() end,
		flareAlpha = function() return Ours():GetAlpha() end,
		flareEffective = function() return Ours():GetEffectiveAlpha() end,
		cineMode = function() return ns.IsCineModeOn and ns.IsCineModeOn() end,
	})
end

-- The game's frame drawn: only a problem while FlareUI keeps it.
local function GameDrawn()
	local alpha = Game():GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return ns.Flag(Game():IsVisible()) and alpha > 0.01
end
local function FlareAlpha()
	local alpha = Ours():GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return ns.Flag(Ours():IsVisible()) and alpha or 0
end

local function Force(state)
	ns.db.frameForce.target = state
	if ns.db.frameForceAt then ns.db.frameForceAt.target = state and GetTime() or nil end
	ns.RefreshFrameForce()
end

local function Check(r, label, flareUp)
	r:Sleep(1.5)
	Fields(r, label)
	if Mode() == "kept" then
		r:Verdict(GameDrawn() == false, label .. ": the game's TargetFrame stays invisible (FlareUI keeps it at 0)")
	end
	local alpha = FlareAlpha()
	if alpha == nil then
		r:Log(label .. ": FlareUI's alpha reads secret, not judged")
	elseif flareUp then
		r:Verdict(alpha > 0.3, ("%s: FlareUI's target frame up (%.2f)"):format(label, alpha))
	else
		r:Verdict(alpha < 0.05, ("%s: FlareUI's target frame hidden (%.2f)"):format(label, alpha))
	end
	-- (No backing panel on a shot that may show a frame hidden: the kit's panel
	-- is drawn whatever the frame's alpha, a dark box where it was, q1361.)
	r:Shot(label .. ": one target frame (FlareUI's) or none")
end

-- Its frames that fade by a row of their own, or with a game frame the addon
-- test seldom sees: the row's key (as frameForce has it) and the frame.
local OWN = {
	{ "addon:flareReminders", "FlareUI_BuffReminders" },
	{ "addon:flareLootFeed", "FlareUI_LootFeed" },
	{ "flags", "FlareUI_FlagCarriers" },
	{ "topcenter", "FlareUI_BattlegroundObjectivesBox" },
}

local function ForceRow(key, state)
	ns.db.frameForce[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end

local function Effective(frame)
	local alpha = frame:GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return alpha
end

-- One of OWN: shown if it wasn't (out of fights: some hold secure buttons),
-- its row hidden then shown, and all of it put back.
local function CheckOwn(r, key, name)
	local frame = _G[name]
	if not frame then
		r:Skip(name .. " not made (its option is off in FlareUI, or not in a battleground)")
		return
	end
	local wasShown = ns.Flag(frame:IsShown())
	if not wasShown then frame:Show() end
	local own = frame:GetAlpha()
	r:Sleep(0.5)
	r:Log(("%s: shown before %s, its own alpha %s, faded by us %s"):format(name, tostring(wasShown),
		tostring(own), tostring(ns.IsFaded(frame))))
	ForceRow(key, "hide")
	r:Sleep(1.5)
	local hidden = Effective(frame)
	if hidden == nil then
		r:Log(name .. ": alpha reads secret, not judged")
	else
		r:Verdict(hidden < 0.05, ("%s: hidden by its row %s (%.2f)"):format(name, key, hidden))
	end
	r:Shot(name .. " hidden by " .. key)
	ForceRow(key, "show")
	r:Sleep(1.5)
	local back = Effective(frame)
	if back ~= nil and type(own) == "number" and not (issecretvalue and issecretvalue(own)) then
		if own < 0.05 then
			r:Log(("%s: its own alpha is %.2f (faded by FlareUI itself): coming back not judged"):format(name, own))
		else
			r:Verdict(back > 0.3, ("%s: back with its row shown (%.2f)"):format(name, back))
		end
	end
	if not wasShown then frame:Hide() end
end

-- Ready for a test: its unit frames made (Tools/addon-kit/addons/FlareUI.md).
-- Every FlareUI module starts off, and one only starts at login, so turning
-- Unit Frames on takes a reload: the recipe closes its tour (or welcome) and
-- opens its window on that page, and the guide is the clicks. Its other pages
-- (buffs, quest tracker, XP bar...) aren't needed: rows with no frame are
-- just untested, and battleground frames are the "own" step's business.
local function FlareDB()
	local flare = _G.FlareUI
	return type(flare) == "table" and type(flare.db) == "table" and flare.db or nil
end
local function FlareGamepadUI()
	local flare = _G.FlareUI
	return type(flare) == "table" and type(flare.IsGamepadUI) == "function" and flare.IsGamepadUI() or false
end
local function FlarePanel()
	local flare = _G.FlareUI
	local panel = type(flare) == "table" and flare.SettingsPanel
	return type(panel) == "table" and panel or nil
end
local function Welcome()
	for _, name in ipairs({ "FlareUI_Tour", "FlareUI_Welcome" }) do
		local frame = _G[name]
		if frame and ns.Flag(frame:IsShown()) then return frame end
	end
end

ns.TestKit.DefineAddonReady("FlareUI", {
	about = "its Unit Frames page on: its player and target frames made, its tour closed",
	ready = function()
		local db = FlareDB()
		if not (db and type(db.profile) == "table") then return false, "its settings didn't load" end
		if Welcome() then return false, "its setup tour (or welcome) is open" end
		if not (_G.FlareUI_UF_Player and _G.FlareUI_UF_Target) then
			local uf = db.profile.unitframes
			local on = type(uf) == "table" and uf.enabled
			return false, on and "Unit Frames on but no frames yet (a reload pending, or its frames' own switch off)"
				or "its Unit Frames page is off"
		end
		return true
	end,
	make = function(r)
		if InCombatLockdown() then r:Log("FlareUI setup: in a fight, left alone") return end
		local db = FlareDB()
		local tour = Welcome()
		if tour and db and type(db.global) == "table" then
			-- (Closing it marks it seen: put back after.)
			r:Keep("flare:welcomeSeen", db.global.welcomeSeen == nil and "<nil>" or db.global.welcomeSeen)
			tour:Hide()
			r:Log("closed FlareUI's " .. tour:GetName())
		end
		local panel = FlarePanel()
		if not (_G.FlareUI_UF_Player and _G.FlareUI_UF_Target) and panel and panel.Open and not FlareGamepadUI() then
			-- (Not in the Gamepad UI: FlareUI says code opening its window there can hang the game.)
			r:Keep("flare:panelOpened", true)
			pcall(panel.Open, panel, "uf")
			r:Log("opened FlareUI's window on its Unit Frames page")
		end
	end,
	putBack = function(extra)
		local done = {}
		local panel = FlarePanel()
		if extra["flare:panelOpened"] and panel and panel.IsShown and panel.Hide and not InCombatLockdown()
			and panel:IsShown() then
			pcall(panel.Hide, panel)
			done[#done + 1] = "its window closed"
		end
		local was = extra["flare:welcomeSeen"]
		local db = FlareDB()
		if was ~= nil and db and type(db.global) == "table" then
			if was == "<nil>" then was = nil end
			db.global.welcomeSeen = was
			done[#done + 1] = "its tour's seen mark as it was"
		end
		if #done > 0 then return "FlareUI: " .. table.concat(done, ", ") end
	end,
	guide = {
		"Window not open? Click the minimap's addon button, then FlareUI.",
		"In FlareUI's window, click Unit Frames on the left.",
		"Click Turn On.",
		"Click Reload Now at the bottom of FlareUI's window.",
		"Click Reload Now in the box that opens.",
	},
})

-- FlareUI's scrolling combat text switch as it was before the texton step.
local function FlareTextBack(extra)
	if type(extra) ~= "table" then return end
	local function Was(key)
		if extra[key] == "<nil>" then return nil end
		return extra[key]
	end
	-- (Our Quality of Life part as it was: at the next reload.)
	if extra.loadQoL ~= nil then CinematicDB.loadQoL = Was("loadQoL") end
	local db = FlareDB()
	local tweaks = db and type(db.profile) == "table" and db.profile.tweaks
	if extra["flare:text"] == nil or type(tweaks) ~= "table" then return end
	tweaks.scrollingText, tweaks.enabled = Was("flare:text"), Was("flare:tweaks")
end

ns.TestKit.Define({
	name = "flareui",
	key = "flareUISupportTest",
	title = "FlareUI target frame",
	about = "FlareUI's target frame fades with the Target row; the game's one it keeps in the Gamepad UI stays invisible",
	needs = "FlareUI on (Gamepad UI for the reported case: log in with the gamepad in use)",
	-- (The kit turns CineMode off as it comes on: the rows step turns it on
	-- and off itself, and putBack puts it back.)
	cineMode = true,
	context = function()
		return ("FlareUI up: %s, its target frame: %s, Gamepad UI: %s, TargetFrame: %s, left alone: %s"):format(
			tostring(ns.AddonUp("FlareUI")), tostring(Ours() ~= nil), tostring(Gamepad()),
			Ours() and Mode() or "?", tostring(ns.IsLeftAlone("TargetFrame")))
	end,
	putBack = function(extra)
		FlareTextBack(extra)
		if extra["flare:pick"] ~= nil then
			local picks = ns.GetDB().conflictPicks
			if type(picks) == "table" then
				picks["FlareUI:style:selftext"] = extra["flare:pick"] ~= "<nil>" and extra["flare:pick"] or nil
			end
			if ns.UpdateConflictHolds then ns.UpdateConflictHolds() end
			if ns.RefreshSelfTextStyle then ns.RefreshSelfTextStyle() end
		end
		-- (Only when the setup step kept it: a run of other steps leaves the Target row alone.)
		if extra.forceWas ~= nil then Force(extra.forceWas ~= "<nil>" and extra.forceWas or nil) end
		for _, each in ipairs(OWN) do
			local was = extra["force:" .. each[1]]
			if was ~= nil then ForceRow(each[1], was ~= "<nil>" and was or nil) end
		end
		local watched = extra["flare:watched"]
		if type(watched) == "number" and C_QuestLog and C_QuestLog.RemoveQuestWatch then
			C_QuestLog.RemoveQuestWatch(watched)
		end
		if extra["force:quests"] ~= nil then
			ForceRow("quests", extra["force:quests"] ~= "<nil>" and extra["force:quests"] or nil)
		end
		-- (The bars step: the action bar rows' ticks and keys, and your layout.)
		local rows = extra["rows:bars"]
		if type(rows) == "table" then
			local function Value(v) if v == "<nil>" then return nil end return v end
			for key, was in pairs(rows) do
				ns.db.cineShow[key], ns.db.combatShow[key], ns.db.frameForce[key] = Value(was.cine), Value(was.combat),
					Value(was.force)
			end
			ns.RefreshFrameForce()
			if ns.BumpSettings then ns.BumpSettings() end
		end
		local layout = extra["layout:was"]
		if type(layout) == "number" and not InCombatLockdown() and C_EditMode
			and C_EditMode.GetLayouts().activeLayout ~= layout then
			if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
			C_EditMode.SetActiveLayout(layout)
		end
		if ns.IsCineModeOn and Cinematic_ToggleCineMode and extra.cineWas ~= nil
			and (ns.IsCineModeOn() and true or false) ~= extra.cineWas then
			Cinematic_ToggleCineMode()
		end
		return "Target row and CineMode as they were"
	end,
	steps = {
		-- (FlareUI alone with Cinematic: the queue runs it after the addon kit
		-- has put your list back, without FlareUI, 2026-11-25. As the kit's
		-- solo stages, with a Reload; the last step puts the list back.)
		{ key = "solo", title = "FlareUI alone with Cinematic", run = function(r)
			if ns.AddonUp("FlareUI") then r:Log("FlareUI already loaded") return end
			if not ns.SoloAddons then r:Fail("no /cine debug solo here (dev copy only)") return end
			if type(CinematicDB.soloAddons) == "table" then ns.SoloAddons("off", true) end
			ns.SoloAddons("FlareUI", true)
			CinematicDB.flareUITestSolo = true
			r:Log("solo for FlareUI: " .. table.concat(CinematicDB.soloAddons and CinematicDB.soloAddons.keep or {}, ", "))
			r:WaitFor("Reload, for FlareUI alone with Cinematic",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "setup", title = "FlareUI and how it keeps TargetFrame", run = function(r)
			if ns.AddonUp("FlareUI") then r:AddonReady("FlareUI") end
			if not ns.AddonUp("FlareUI") or not Ours() then
				-- (q85a2: the solo step turned it on and reloaded, yet it wasn't
				-- loaded after. The game's own answer, to say why: its load
				-- reason, its state with no character (engine rule
				-- forever.addons.enable-no-character), what solo kept.)
				local addons = C_AddOns or {}
				local okInfo, _, _, _, loadable, reason = pcall(addons.GetAddOnInfo or GetAddOnInfo, "FlareUI")
				local okState, state = pcall(addons.GetAddOnEnableState or _G.GetAddOnEnableState, "FlareUI")
				local solo = CinematicDB.soloAddons
				r:Log(("FlareUI: loaded %s, loadable %s, reason %s, enable state %s; solo keeps %s"):format(
					tostring(ns.AddonUp("FlareUI")), okInfo and tostring(loadable) or "?", okInfo and tostring(reason) or "?",
					okState and tostring(state) or "?",
					type(solo) == "table" and table.concat(solo.keep or {}, ", ") or "nothing (solo not on)"))
				r:Fail("FlareUI isn't loaded, or its target frame is off: turn it on and run again")
				return
			end
			r:Keep("forceWas", ns.db.frameForce.target or "<nil>")
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			local mode = Mode()
			r:Log(("Gamepad UI %s; FlareUI's TargetFrame: %s"):format(tostring(Gamepad()), mode))
			Fields(r, "at start")
			if mode == "kept" then
				r:Verdict(ns.IsLeftAlone("TargetFrame") and not ns.IsFaded(Game()),
					"the kept TargetFrame is left alone by us")
				r:Verdict(GameDrawn() == false, "the kept TargetFrame is invisible now")
			else
				r:Log("not the Gamepad UI case (TargetFrame " .. mode .. "): the reported bug can't show;"
					.. " log in with the gamepad in use to test it")
				r:Verdict(not ns.IsLeftAlone("TargetFrame"), "TargetFrame not left alone (only the kept one is)")
			end
		end },
		{ key = "target", title = "a target", run = function(r)
			if not Ours() then r:Skip("no FlareUI target frame") return end
			if not UnitExists("target") then
				r:WaitFor("Target anything (an NPC, a player, yourself).", { check = function() return UnitExists("target") end })
			end
			r:Log("target: " .. tostring(UnitName("target")))
		end },
		{ key = "rows", title = "Target row hidden, shown; CineMode on, off (hands off)", seconds = 14, run = function(r)
			if not Ours() then r:Skip("no FlareUI target frame") return end
			if ns.IsCineModeOn and ns.IsCineModeOn() then Cinematic_ToggleCineMode() end
			Force("hide")
			Check(r, "Target row hidden", false)
			Force("show")
			Check(r, "Target row shown", true)
			Force(nil)
			if Cinematic_ToggleCineMode then
				Cinematic_ToggleCineMode()
				r:Sleep(1)
				Fields(r, "CineMode on")
				if Mode() == "kept" then
					r:Verdict(GameDrawn() == false, "CineMode on: the game's TargetFrame stays invisible")
				end
				r:Shot("CineMode on")
				Cinematic_ToggleCineMode()
				Check(r, "CineMode off again", true)
			end
		end },
		-- Player report 2026-12-09 (v2.1.49, Forever): with FlareUI's quest
		-- tracker, a quest's progress drew the game's tracker's quest over
		-- FlareUI's ("[2] Wayward Weapons  - 5/6 ..."). FlareUI 7.3 parks the
		-- game's tracker at scale 0.001 and alpha 0 (at login and after a
		-- fight). Runs q190f..q72e6 (a fake reveal, hands off) showed the game's
		-- tracker hidden with 24 quests tracked: the fake reveal can't stand in
		-- for the real progress. So this waits for a real one (you advance an
		-- objective), CineMode off and then on, and records every Show, Hide,
		-- SetAlpha, SetScale and SetParent on the game's tracker with its
		-- caller around it: whoever unparks it is named, ours or not.
		{ key = "tracker", title = "a quest's progress with FlareUI's tracker", run = function(r)
			if not ns.AddonUp("FlareUI") then r:Skip("FlareUI isn't loaded") return end
			local flareTracker = _G.FlareUI_ObjectiveTracker
			if not flareTracker then r:Skip("FlareUI's quest tracker is off (no FlareUI_ObjectiveTracker)") return end
			local game = _G.ObjectiveTrackerFrame
			if not game then r:Fail("no ObjectiveTrackerFrame") return end
			local function State(label)
				local shown, alpha, scale, text, height
				if ns.QuestStandInState then shown, alpha, scale, text, height = ns.QuestStandInState() end
				local focusOn, others = ns.PerfQuestFocusState()
				r:Log(("%s: game tracker shown %s visible %s scale %s alpha %s effective %s faded by us %s;"
					.. " FlareUI's effective %s; focus %s others %s; stand-in up %s alpha %s scale %s"
					.. " first line %q height %s px; stand-in problem %s"):format(label,
					tostring(game:IsShown()), tostring(game:IsVisible()), tostring(game:GetScale()),
					tostring(game:GetAlpha()), tostring(game:GetEffectiveAlpha()), tostring(ns.IsFaded(game)),
					tostring(flareTracker:GetEffectiveAlpha()), tostring(focusOn), tostring(others),
					tostring(shown), tostring(alpha), tostring(scale), tostring(text or ""), tostring(height),
					tostring(ns.questStandInProblem)))
				return shown, alpha, height
			end
			HookGameTracker(game)
			r:Keep("force:quests", ns.db.frameForce.quests or "<nil>")
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			ForceRow("quests", nil)
			-- (A new install's: the player's are unknown.)
			r:Set("questRevealOnProgress", true)
			r:Set("questRevealOnlyThat", true)
			r:Set("questRevealCollapse", true)
			local log = _G.C_QuestLog
			r:Log(("quests in your log %s, tracked %s; Gamepad UI %s"):format(
				tostring(log and log.GetNumQuestLogEntries and log.GetNumQuestLogEntries()),
				tostring(log and log.GetNumQuestWatches and log.GetNumQuestWatches()), tostring(Gamepad())))
			-- One real progress, then 4 s sampled each 0.25 s, two shots.
			local function Phase(cine)
				local label = cine and "CineMode on" or "CineMode off"
				if (ns.IsCineModeOn and ns.IsCineModeOn() and true or false) ~= cine then Cinematic_ToggleCineMode() end
				r:Sleep(1.5)
				State(label .. ", before")
				trackerRec = {}
				local since = ns.questActivityAt
				local woke, answer = r:WaitFor(("%s: advance a quest objective (kill a quest mob or loot a quest item)."
					.. " Watch FlareUI's tracker after."):format(label), {
					check = function() return ns.questActivityAt ~= since end,
					events = { "QUEST_WATCH_UPDATE" },
					buttons = { "Skip" },
				})
				if woke == "button" then
					trackerRec = nil
					r:Skip(label .. ": skipped (" .. tostring(answer) .. ")")
					return
				end
				local worstText, gameUp = 0, false
				for i = 1, 16 do
					r:Sleep(0.25)
					local shown, alpha, height = State(("%s, %.2f s after the progress"):format(label, i * 0.25))
					if shown and type(alpha) == "number" and type(height) == "number" and alpha > 0.05 and height > 2 then
						worstText = math.max(worstText, height)
					end
					local effective = game:GetEffectiveAlpha()
					if not (issecretvalue and issecretvalue(effective)) and ns.Flag(game:IsVisible())
						and effective > 0.05 and game:GetScale() > 0.01 then
						gameUp = true
					end
					if i == 2 or i == 8 then
						r:Shot(("%s, %.1f s after a quest's progress: only FlareUI's tracker"):format(label, i * 0.25),
							{ behind = flareTracker })
					end
				end
				r:Log(("%s: %d call(s) on the game's tracker since the wait began:"):format(label, #trackerRec))
				for _, line in ipairs(trackerRec) do r:Log("    " .. line) end
				trackerRec = nil
				r:Verdict(worstText == 0, ("%s: no stand-in drawn over FlareUI's tracker (tallest line %.1f px)"):format(
					label, worstText))
				r:Verdict(not gameUp, label .. ": the game's tracker stays parked (hidden, alpha 0 or scale 0.001)")
			end
			Phase(false)
			Phase(true)
			-- (The fix after run q799d: the game's tracker let go once FlareUI's
			-- shows. Asked at the end: at the step's start, just after the solo
			-- reload, the first scan hadn't run yet, run q5254; qd9a2 PASS.)
			r:Verdict(ns.FlareKeptTracker and ns.FlareKeptTracker() and ns.IsLeftAlone("ObjectiveTrackerFrame")
				and not ns.IsFaded(_G.ObjectiveTrackerFrame) or false,
				"FlareUI's tracker on: the game's left alone by us (not faded with the Quests row)")
		end },
		-- The user, 2026-12-10: "a lot of issues with flare UI ... stuff not
		-- showing ... cast bar. buffs". For each: our fade's entry (what we
		-- want: its target) against what's drawn (shown, effective alpha), with
		-- CineMode off and on; buffs hands off, the cast bar while you cast
		-- your Hearthstone (the one real action: a cast bar needs a cast).
		{ key = "show", title = "FlareUI's cast bar and buffs come up when ours say so", run = function(r)
			if not ns.AddonUp("FlareUI") then
				-- (Run q88c8: switched on, not loaded after the Reload, no reason logged.)
				local A = C_AddOns or {}
				local _, _, _, loadable, reason = (A.GetAddOnInfo or _G.GetAddOnInfo)("FlareUI")
				r:Fail(("FlareUI isn't loaded: loadable %s, reason %s, state %s"):format(tostring(loadable),
					tostring(reason), tostring(A.GetAddOnEnableState and A.GetAddOnEnableState("FlareUI"))))
				return
			end
			local function Entry(frame)
				for _, entry in ipairs(ns.managed or {}) do
					if entry.frame == frame then return entry end
				end
			end
			local function Plain(v) return not (issecretvalue and issecretvalue(v)) and v or nil end
			-- One line per frame; a verdict when we want it up and it's shown but not drawn.
			local function Look(label, name, judge)
				local frame = _G[name]
				if not frame then r:Log(("%s: %s not made (off in FlareUI)"):format(label, name)) return end
				local entry = Entry(frame)
				local shown, effective = ns.Flag(frame:IsShown()), Plain(frame:GetEffectiveAlpha())
				local parent = frame:GetParent()
				r:Log(("%s: %s shown %s visible %s alpha %s effective %s; ours: faded %s group %s target %s alpha %s;"
					.. " parent %s effective %s"):format(label, name, tostring(shown), tostring(frame:IsVisible()),
					tostring(Plain(frame:GetAlpha())), tostring(effective), tostring(ns.IsFaded(frame)),
					tostring(entry and entry.group), tostring(entry and entry.fadeTarget), tostring(entry and entry.alpha),
					tostring(parent and parent:GetName()), tostring(parent and Plain(parent:GetEffectiveAlpha()))))
				-- (Against the game's frame it stands in for, as we have it now: its
				-- entry's alpha. Not fadeTarget: set only while a fade runs, so a
				-- stale 1 read as "wanted up" in run qb4ff, with both at 0 in CineMode.)
				local gameEntry = judge and _G[judge] and Entry(_G[judge])
				if gameEntry and shown and type(effective) == "number" then
					r:Verdict(math.abs(effective - gameEntry.alpha) < 0.15, ("%s: %s drawn as we have the game's %s"
						.. " (%.2f, the game's %.2f)"):format(label, name, judge, effective, gameEntry.alpha))
				end
			end
			local function Game(label)
				for _, name in ipairs({ "BuffFrame", "PlayerCastingBarFrame", "CastingBarFrame" }) do
					local frame = _G[name]
					local entry = frame and Entry(frame)
					if entry then
						r:Log(("%s: the game's %s (parked by FlareUI) target %s alpha %s"):format(label, name,
							tostring(entry.fadeTarget), tostring(entry.alpha)))
					end
				end
			end
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			local buffs = 0
			for i = 1, 40 do
				local aura = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex and C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
				if not aura then break end
				buffs = i
			end
			r:Log("buffs on you: " .. buffs)
			for _, cine in ipairs({ false, true }) do
				local label = cine and "CineMode on" or "CineMode off"
				if (ns.IsCineModeOn and ns.IsCineModeOn() and true or false) ~= cine then Cinematic_ToggleCineMode() end
				r:Sleep(2)
				Game(label)
				Look(label, "FlareUI_Buffs", "BuffFrame")
				Look(label, "FlareUI_Debuffs", "DebuffFrame")
				Look(label, "FlareUI_UF_PlayerCastBar", false)
				r:Shot(label .. ": FlareUI's buffs")
			end
			-- (CineMode on: the cast bar row comes up on a cast.)
			local bar = _G.FlareUI_UF_PlayerCastBar
			if not bar then
				r:Skip("FlareUI's cast bar not made (its Unit Frames' cast bar off)")
			else
				local woke = r:WaitFor("CineMode on: start casting your Hearthstone (move to cancel it after).", {
					check = function() return UnitCastingInfo("player") ~= nil end,
					buttons = { "Skip" },
				})
				if woke == "button" then
					r:Skip("cast bar: skipped")
				else
					local best = 0
					for i = 1, 8 do
						r:Sleep(0.25)
						Look(("casting, %.2f s"):format(i * 0.25), "FlareUI_UF_PlayerCastBar", false)
						local entry, effective = Entry(bar), Plain(bar:GetEffectiveAlpha())
						if ns.Flag(bar:IsVisible()) and type(effective) == "number" then best = math.max(best, effective) end
						if i == 3 then r:Shot("casting: FlareUI's cast bar", { behind = bar }) end
						if i == 8 and entry then Game("casting") end
					end
					r:Verdict(best > 0.5, ("casting in CineMode: FlareUI's cast bar drawn (best effective %.2f)"):format(best))
				end
			end
		end },
		-- The user, 2026-12-10: "the mouseover groups are really the issue"
		-- with FlareUI. CineMode on, you move the mouse over its frames; 5 times
		-- a second: the frame under the mouse, which of FlareUI's frames it's
		-- over, whether we count it hovered (ns.FrameEntryHovered), the rows
		-- and Hover Groups up (ns.HoverRowsNow), and FlareUI's frames' alphas.
		-- A line each time any of it changes; per frame, a verdict.
		{ key = "hover", title = "Hover Groups with FlareUI's frames", run = function(r)
			if not ns.AddonUp("FlareUI") then
				local A = C_AddOns or {}
				local _, _, _, loadable, reason = (A.GetAddOnInfo or _G.GetAddOnInfo)("FlareUI")
				r:Fail(("FlareUI isn't loaded: loadable %s, reason %s"):format(tostring(loadable), tostring(reason)))
				return
			end
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			if not (ns.IsCineModeOn and ns.IsCineModeOn()) then Cinematic_ToggleCineMode() end
			r:Sleep(2)
			r:Log(("mouse brings frames up %s, Hover Groups page on %s, hold %s s"):format(tostring(ns.db.mouseover),
				tostring(ns.PageOn("mouseover")), tostring(ns.HoldTime and ns.HoldTime("mouseoverHold"))))
			for _, group in ipairs(ns.GetHoverGroups()) do
				r:Log(("  group %s%s: %s"):format(tostring(group.name or group.preset), group.off and " (off)" or
					(ns.HoverGroupWorks(group, false) and "" or " (not working here)"), table.concat(group.members or {}, ", ")))
			end
			-- FlareUI's frames we fade, and whether the mouse can land on them.
			local flare = {}
			for _, entry in ipairs(ns.managed or {}) do
				local name = entry.name or (entry.frame.GetName and entry.frame:GetName())
				if type(name) == "string" and name:find("^FlareUI") and not entry.removed then
					local mouse = entry.frame.IsMouseEnabled and ns.Flag(entry.frame:IsMouseEnabled()) or false
					local childMouse = 0
					for i = 1, select("#", entry.frame:GetChildren()) do
						local child = select(i, entry.frame:GetChildren())
						if child.IsMouseEnabled and ns.Flag(child:IsMouseEnabled()) then childMouse = childMouse + 1 end
					end
					entry.row = entry.row or ns.HoverRowFor(entry)
					flare[#flare + 1] = { entry = entry, name = name, over = 0, counted = 0, rowUp = 0, best = 0 }
					r:Log(("  %s: group %s row %s alpha %.2f visible %s; takes the mouse %s, children that do %d"):format(
						name, tostring(entry.group), tostring(entry.row), entry.alpha, tostring(entry.frame:IsVisible()),
						tostring(mouse), childMouse))
				end
			end
			if #flare == 0 then r:Fail("none of FlareUI's frames is faded by us") return end
			local function Focus()
				local f = GetMouseFoci and GetMouseFoci()[1] or GetMouseFocus and GetMouseFocus()
				return f, f and (f.GetDebugName and f:GetDebugName() or f.GetName and f:GetName()) or "nil"
			end
			local lastLine, lines, shots = nil, 0, {}
			-- (In the step itself, not a timer: r:Shot waits, which only the step can.)
			local function Sample()
				local focus, focusName = Focus()
				local rows, groups = ns.HoverRowsNow()
				local overNames, alphas = {}, {}
				for _, each in ipairs(flare) do
					local e = each.entry
					-- (Or the game's frame under the mouse inside it: run qd39c, the
					-- mouse on FlareUI_UF_Player 10 s and its IsMouseOver never true.)
					local inside = false
					local f = focus
					while f and not inside do
						inside = f == e.frame
						f = f.GetParent and f:GetParent() or nil
					end
					if ns.Flag(e.frame:IsVisible()) and (inside or ns.Flag(e.frame:IsMouseOver())) then
						each.over = each.over + 1
						local counted = ns.FrameEntryHovered(e, focus)
						if counted then each.counted = each.counted + 1 end
						if rows[e.row] then each.rowUp = each.rowUp + 1 end
						each.best = math.max(each.best, e.alpha)
						overNames[#overNames + 1] = ("%s(%s%s)"):format(each.name, counted and "counted" or "NOT counted",
							rows[e.row] and ", row up" or "")
						if not shots[e.row] and each.over == 5 and lines < 400 then
							shots[e.row] = true
							r:Shot(("mouse on %s (row %s) in CineMode"):format(each.name, tostring(e.row)), { behind = e.frame })
						end
					end
					if e.alpha > 0.05 then alphas[#alphas + 1] = ("%s=%.2f"):format(each.name:gsub("^FlareUI_", ""), e.alpha) end
				end
				local rowList, groupList = {}, {}
				for key in pairs(rows) do rowList[#rowList + 1] = tostring(key) end
				for group in pairs(groups) do groupList[#groupList + 1] = tostring(group.name or group.preset) end
				table.sort(rowList)
				table.sort(groupList)
				local line = ("focus %s | over %s | rows up %s | groups up %s | FlareUI up %s"):format(focusName,
					#overNames > 0 and table.concat(overNames, ", ") or "-", table.concat(rowList, ","),
					table.concat(groupList, ","), table.concat(alphas, ","))
				if line ~= lastLine and lines < 400 then
					lastLine, lines = line, lines + 1
					r:Log("  " .. line)
				end
			end
			-- (Run q4f4f: the mouse stayed on the buffs, read as on the Minimap or
			-- the world. Now one place at a time, named in the log, with the
			-- minimap's own state and every frame under the mouse, and every call
			-- on the Minimap with its caller.)
			local mm
			for _, entry in ipairs(ns.managed or {}) do
				if entry.frame == _G.Minimap then mm = entry break end
			end
			local function MinimapState()
				local m = _G.Minimap
				if not m then return "no Minimap" end
				local left, bottom, width, height = m:GetRect()
				local scale = m:GetEffectiveScale()
				local x, y = GetCursorPosition()
				local foci = {}
				for _, f in ipairs(GetMouseFoci and GetMouseFoci() or {}) do
					foci[#foci + 1] = f.GetDebugName and f:GetDebugName() or tostring(f:GetName())
				end
				return ("minimap shrunk %s parked %s alpha %s effective %s scale %.4f rect %s,%s %sx%s (screen px) mouse %s"
					.. " visible %s; cursor %d,%d; foci %s"):format(tostring(mm and mm.shrunk), tostring(mm and mm.parkedFullSize),
					tostring(mm and mm.alpha), tostring(m:GetEffectiveAlpha()), scale,
					left and ("%.0f"):format(left * scale) or "?", bottom and ("%.0f"):format(bottom * scale) or "?",
					width and ("%.0f"):format(width * scale) or "?", height and ("%.0f"):format(height * scale) or "?",
					tostring(m:IsMouseEnabled()), tostring(m:IsVisible()), x, y, table.concat(foci, " > "))
			end
			HookMinimap()
			minimapRec = { list = {}, byKey = {} }
			local PLACES = {
				{ "FlareUI's buffs (top right, by the minimap)", 12 },
				{ "the minimap", 12 },
				{ "your player frame", 10 },
				{ "any other FlareUI frame that doesn't come up", 12 },
			}
			for _, place in ipairs(PLACES) do
				r:Prompt(("CineMode on: put the mouse on %s and keep it there."):format(place[1]), nil, place[2])
				r:Log("  == mouse on " .. place[1])
				lastLine = nil
				local stop, nextState = GetTime() + place[2], 0
				while GetTime() < stop do
					Sample()
					if GetTime() >= nextState then
						r:Log("    " .. MinimapState())
						nextState = GetTime() + 1
					end
					r:Sleep(0.2)
				end
			end
			local rec = minimapRec
			minimapRec = nil
			r:Log(("calls on the Minimap during the step: %d kind(s)"):format(#rec.list))
			for _, seen in ipairs(rec.list) do
				r:Log(("    x%d first %s last %s: %s"):format(seen.count, seen.first, tostring(seen.last), seen.key))
			end
			for _, each in ipairs(flare) do
				if each.over >= 3 then
					r:Verdict(each.counted >= each.over * 0.6 and each.rowUp >= each.over * 0.6 and each.best > 0.5,
						("%s: the mouse on it brings up its row %s (on it %d, counted %d, row up %d, best alpha %.2f)"):format(
							each.name, tostring(each.entry.row), each.over, each.counted, each.rowUp, each.best))
				else
					r:Log(("%s: the mouse wasn't on it (%d samples)"):format(each.name, each.over))
				end
			end
		end },
		{ key = "own", title = "its own rows and battleground frames (hands off)", seconds = 16, run = function(r)
			if not ns.AddonUp("FlareUI") then r:Skip("FlareUI isn't loaded") return end
			if InCombatLockdown() then r:Skip("in a fight: its frames hold secure buttons") return end
			for _, each in ipairs(OWN) do
				local before = ns.db.frameForce[each[1]]
				r:Keep("force:" .. each[1], before or "<nil>")
				CheckOwn(r, each[1], each[2])
				ForceRow(each[1], before)
				r:Log(("%s: row put back (forced %s before)"):format(each[1], tostring(before)))
			end
		end },
		-- Hands off: the hand-off of the game's tracker, each part on its own
		-- (run q5254: the game's not faded by us and at 0, but the kept flag
		-- unset; which part, and does a scan now set it).
		{ key = "kept", title = "the game's quest tracker handed to FlareUI", run = function(r)
			local ours, game = _G.FlareUI_ObjectiveTracker, _G.ObjectiveTrackerFrame
			local function Parts(label)
				r:Log(("%s: kept %s, left alone %s, faded by us %s; FlareUI's tracker made %s shown %s visible %s;"
					.. " game's alpha %s scale %s; Quests page %s, handled %s"):format(label,
					tostring(ns.FlareKeptTracker and ns.FlareKeptTracker()), tostring(ns.IsLeftAlone("ObjectiveTrackerFrame")),
					tostring(game and ns.IsFaded(game)), tostring(ours ~= nil), tostring(ours and ns.Flag(ours:IsShown())),
					tostring(ours and ns.Flag(ours:IsVisible())), tostring(game and game:GetAlpha()),
					tostring(game and game:GetScale()), tostring(ns.db.handleQuests),
					tostring(ns.GroupHandled and ns.GroupHandled("quests"))))
			end
			Parts("now")
			ns.BuildManagedList()
			Parts("after a scan")
			r:Verdict(ns.FlareKeptTracker() and ns.IsLeftAlone("ObjectiveTrackerFrame") and not ns.IsFaded(game) or false,
				"FlareUI's tracker on: the game's left alone by us, after a scan")
		end },
		-- Hands off: its own action bars (FlareUI 7.3.4 draws bars 1-8 itself,
		-- FlareUI_ActionBar1-8, the game's parked). The user, 2026-12-10, a
		-- screenshot in CineMode: "actionbar 1 stays up" (bar 2 gone). For
		-- each bar, CineMode off then on: its holder (shown, alpha, faded by us,
		-- its row), the game's bar it stands for (faded by us, alpha, parent),
		-- FlareUI's own Show choice for it; and every SetAlpha on bars 1 and 2
		-- with its caller, 3 s each. One shot each.
		{ key = "bars", title = "FlareUI's own action bars in CineMode", run = function(r)
			local GAME = { "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
				"MultiBar5", "MultiBar6", "MultiBar7" }
			local flare = _G.FlareUI
			local vis = type(flare) == "table" and type(flare.Visibility) == "table" and flare.Visibility or nil
			r:Log(("FlareUI's Visibility module reachable %s; Gamepad UI %s"):format(tostring(vis ~= nil), tostring(Gamepad())))
			local function EntryOf(frame)
				for _, entry in ipairs(ns.managed or {}) do
					if entry.frame == frame then return entry end
				end
			end
			local function Bar(n)
				local holder, game = _G["FlareUI_ActionBar" .. n], _G[GAME[n]]
				local hEntry, gEntry = holder and EntryOf(holder), game and EntryOf(game)
				local show = vis and vis.GetShow and select(2, pcall(vis.GetShow, vis, "bar" .. n))
				local parent = game and game:GetParent()
				return ("bar %d: holder %s shown %s visible %s alpha %s effective %s; ours %s (group %s row %s alpha %s)"
					.. " | game's %s faded by us %s (alpha %s) visible %s parent %s | FlareUI Show %s"):format(n,
					tostring(holder ~= nil), tostring(holder and ns.Flag(holder:IsShown())),
					tostring(holder and ns.Flag(holder:IsVisible())),
					holder and ("%.2f"):format(holder:GetAlpha()) or "-",
					holder and ("%.2f"):format(holder:GetEffectiveAlpha()) or "-",
					tostring(hEntry ~= nil), tostring(hEntry and hEntry.group), tostring(hEntry and ns.HoverRowFor and ns.HoverRowFor(hEntry)),
					hEntry and ("%.2f"):format(hEntry.alpha) or "-",
					GAME[n], tostring(gEntry ~= nil), gEntry and ("%.2f"):format(gEntry.alpha) or "-",
					tostring(game and ns.Flag(game:IsVisible())),
					tostring(parent and (parent:GetName() or parent:GetDebugName())), tostring(show))
			end
			-- (Each SetAlpha on bars 1 and 2, with its caller, while rec is a table.)
			local rec
			for n = 1, 2 do
				local holder = _G["FlareUI_ActionBar" .. n]
				if holder and not rawget(holder, "cineProbeHooked") then
					rawset(holder, "cineProbeHooked", true)
					hooksecurefunc(holder, "SetAlpha", function(_, value)
						if not rec or #rec >= 40 then return end
						local stack = (debugstack(2, 3, 0) or ""):gsub("Interface[/\\]AddOns[/\\]", ""):gsub("\n", " < ")
						rec[#rec + 1] = ("%.2f bar %d SetAlpha(%s) from %s"):format(GetTime(), n,
							(issecretvalue and issecretvalue(value)) and "secret" or tostring(value), stack)
					end)
				end
			end
			-- (The fix, 2026-12-10: its bars and gryphons in our action bar rows.
			-- The user: "in both default and cinematic layout action bars are
			-- hidden out of combat by default". So the rows at their defaults for
			-- the run (put back after), then each layout: the game's default
			-- (Modern, the first preset) and each of ours you have; CineMode on,
			-- out of combat, every bar FlareUI shows must be hidden.)
			if InCombatLockdown() then r:Skip("in a fight: layouts can't be switched") return end
			local db = ns.db
			local saved = {}
			for _, key in ipairs(BAR_ROW_KEYS) do
				local function Was(v) return v == nil and "<nil>" or v end
				saved[key] = { cine = Was(db.cineShow[key]), combat = Was(db.combatShow[key]),
					force = Was(db.frameForce[key]) }
				db.cineShow[key], db.combatShow[key], db.frameForce[key] = nil, nil, nil
			end
			r:Keep("rows:bars", saved)
			ns.RefreshFrameForce()
			if ns.BumpSettings then ns.BumpSettings() end
			r:Log("action bar rows at their defaults: " .. (function()
				local parts = {}
				for _, key in ipairs(BAR_ROW_KEYS) do
					parts[#parts + 1] = ("%s combat %s always %s"):format(key, tostring(ns.IsCombatShowOn(key)),
						tostring(ns.db.cineShow[key]))
				end
				return table.concat(parts, "; ")
			end)())
			local info = C_EditMode.GetLayouts()
			local manager = _G.EditModePresetLayoutManager
			local presets = manager and manager:GetCopyOfPresetLayouts() or {}
			r:Keep("layout:was", info.activeLayout)
			local layouts = { { name = (presets[1] and presets[1].layoutName or "preset 1") .. " (the game's default)", index = 1 } }
			for _, name in ipairs({ ns.LAYOUT_NAME, "Shoulder Cam" }) do
				local found
				for i, layout in ipairs(info.layouts) do
					if ns.LayoutKey(layout) == name then found = #presets + i end
				end
				if found then
					layouts[#layouts + 1] = { name = name, index = found }
				else
					r:Log(name .. ": not among your layouts, not checked")
				end
			end
			r:Log(("layouts: was %s; checking %d"):format(tostring(info.activeLayout), #layouts))
			if (ns.IsCineModeOn and ns.IsCineModeOn() and true or false) ~= true then Cinematic_ToggleCineMode() end
			for _, layout in ipairs(layouts) do
				if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
				rec = {}
				C_EditMode.SetActiveLayout(layout.index)
				r:Sleep(3)
				local calls = rec
				rec = nil
				local focus = GetMouseFoci and GetMouseFoci()[1]
				r:Log(("  == layout %s (active %s), CineMode on, in a fight %s, mouse on %s"):format(layout.name,
					tostring(ns.ActiveLayoutName()), tostring(ns.Flag(UnitAffectingCombat("player"))),
					tostring(focus and (focus.GetDebugName and focus:GetDebugName()))))
				for n = 1, 8 do r:Log("    " .. Bar(n)) end
				r:Log(("    SetAlpha on bars 1-2 in 3 s: %d"):format(#calls))
				for _, line in ipairs(calls) do r:Log("      " .. line) end
				local any = false
				for n = 1, 8 do
					local holder = _G["FlareUI_ActionBar" .. n]
					if holder and ns.Flag(holder:IsVisible()) then
						any = true
						local alpha = holder:GetEffectiveAlpha()
						r:Verdict(alpha < 0.05, ("%s: FlareUI's bar %d hidden out of combat (%.2f)"):format(layout.name, n, alpha))
					end
				end
				for _, side in ipairs({ "Left", "Right" }) do
					local cap = _G["FlareUI_Gryphon" .. side]
					if cap and ns.Flag(cap:IsVisible()) then
						local alpha = cap:GetEffectiveAlpha()
						r:Verdict(alpha < 0.05, ("%s: FlareUI's %s gryphon hidden out of combat (%.2f)"):format(layout.name, side, alpha))
					end
				end
				-- (Its small bars, missed at first: the stance bar stayed up,
				-- the user 2026-12-10. Each shown one hidden; the rest logged.)
				for _, name in ipairs({ "FlareUI_StanceBar", "FlareUI_PetBar", "FlareUI_TotemBar", "FlareUI_PossessBar" }) do
					local bar = _G[name]
					if bar and ns.Flag(bar:IsVisible()) then
						any = true
						local alpha = bar:GetEffectiveAlpha()
						r:Verdict(alpha < 0.05, ("%s: %s hidden out of combat (%.2f)"):format(layout.name, name, alpha))
					else
						r:Log(("    %s: %s"):format(name, bar and "not shown" or "not made"))
					end
				end
				if not any then r:Log("    no FlareUI bar shown in this layout") end
				-- (Run q1361: bars and gryphons at 0.00, yet a dark empty box
				-- stayed where they were, bottom middle, in both layouts.)
				local drawn, refused = BandFrames()
				r:Log(("    frames drawn in the bars' band: %d (%d shown frames the game wouldn't measure)"):format(#drawn, refused))
				for _, line in ipairs(drawn) do r:Log("      " .. line) end
				r:Shot(layout.name .. ", CineMode on: no action bars")
			end
			-- One real action: the mouse on bar 1 brings it up (its row's hover).
			local holder = _G.FlareUI_ActionBar1
			if holder and ns.Flag(holder:IsVisible()) then
				r:Prompt("CineMode on: put the mouse on action bar 1 (bottom middle, hidden) and keep it there.", nil, 8)
				local best, stop = 0, GetTime() + 8
				while GetTime() < stop do
					best = math.max(best, holder:GetEffectiveAlpha())
					r:Sleep(0.2)
				end
				r:Verdict(best > 0.5, ("the mouse on FlareUI's bar 1 brings it up (best %.2f)"):format(best))
			end
			-- Your layout back now (putBack again if the step stops short).
			if not InCombatLockdown() and info.activeLayout then
				if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
				C_EditMode.SetActiveLayout(info.activeLayout)
				r:Log("layout back: " .. tostring(ns.ActiveLayoutName()))
			end
		end },
		-- Keep the shoulder when selecting yourself with FlareUI's frames (the
		-- user 2026-12-10): its player frame's left-click clears your target
		-- (set up out of fights, as the game's party frames of you), and the
		-- target frame of you (ours) shows at FlareUI's target frame's spot.
		-- Offline: Tools/offline/selfaddonframes.lua. One click from you.
		{ key = "self", title = "selecting yourself on FlareUI's player frame", run = function(r)
			local player, target = _G.FlareUI_UF_Player, _G.FlareUI_UF_Target
			if not (player and target) then r:Skip("no FlareUI player or target frame") return end
			if InCombatLockdown() then r:Skip("in a fight: it's set up out of fights") return end
			if ns.IsCineModeOn and ns.IsCineModeOn() then Cinematic_ToggleCineMode() end
			r:Set("shoulderCam", true)
			r:Set("shoulderCamFakeSelf", true)
			if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
			-- (qbe46: in Stormwind the Shoulder Cam was paused (indoors, its
			-- Show in), so nothing was set up and the click "failed": a place
			-- problem, not the feature's. Waits till it plays.)
			r:NeedsOn("Keep the shoulder when selecting yourself", function()
				local s = ns.ShoulderFakeSelfState()
				return s.want, s.why
			end)
			local function Armed() return player:GetAttribute("*type1") == "macro" end
			-- (Set up by its once-a-second look: up to 5 s.)
			for _ = 1, 25 do
				if Armed() then break end
				r:Sleep(0.2)
			end
			local state = ns.ShoulderFakeSelfState()
			r:Log(("want %s (%s); FlareUI's player frame: *type1 %s, *macrotext1 %s; covered: %s"):format(
				tostring(state.want), tostring(state.why), tostring(player:GetAttribute("*type1")),
				tostring(player:GetAttribute("*macrotext1")), table.concat(ns.ShoulderSelfPartyFrames(), ", ")))
			r:Verdict(Armed(), "its left-click set up to clear your target")
			r:Verdict(not state.partyArmed, "solo: not counted as a party frame (no quarter second look)")
			local l, t = state.addonSpot()
			r:Log(("its target frame's spot: %s %s (shown: %s)"):format(tostring(l), tostring(t),
				tostring(ns.Flag(target:IsShown()))))
			local before = ns.ShoulderSelfTargetFrame() and ns.ShoulderSelfTargetFrame():IsShown()
			r:Log("our target frame of you up before the click: " .. tostring(before))
			-- (q674a: set up as above, yet the click selected you and ours
			-- didn't come up. What the click did, logged: the frames under the
			-- mouse as it went down, its PreClick and OnClick (button, down,
			-- the type it'd read), the game's click binding for it, and each
			-- target change, timed.)
			local probe = { on = true, t0 = GetTime() }
			-- (q8530: the mouse went down on an unnamed frame, not FlareUI's,
			-- and you were selected. So each frame under the mouse with its
			-- parents, kind, protection and click settings, to name its owner.)
			local function Name(frame)
				local ok, text = pcall(function()
					local chain, at = {}, frame
					for _ = 1, 6 do
						if not at then break end
						chain[#chain + 1] = at:GetName() or ("<" .. at:GetObjectType() .. ">")
						at = at.GetParent and at:GetParent()
					end
					local function A(key) return tostring(frame.GetAttribute and frame:GetAttribute(key)) end
					return ("%s [protected %s, strata %s level %d, unit %s, type1 %s, *type1 %s, clicks script %s]"):format(
						table.concat(chain, " < "), tostring(frame:IsProtected()), frame:GetFrameStrata(), frame:GetFrameLevel(),
						A("unit"), A("type1"), A("*type1"), tostring(frame.GetScript and frame:GetScript("OnClick") ~= nil))
				end)
				return ok and text or tostring(frame)
			end
			local function Type(button)
				local ok, value = pcall(_G.SecureButton_GetModifiedAttribute, player, "type", button)
				return ok and tostring(value) or "?"
			end
			local function Note(text) if probe.on then r:Log(("probe %.2f: %s"):format(GetTime() - probe.t0, text)) end end
			local down = CreateFrame("Frame")
			down:RegisterEvent("GLOBAL_MOUSE_DOWN")
			down:RegisterEvent("PLAYER_TARGET_CHANGED")
			down:SetScript("OnEvent", function(_, event, button)
				if event == "PLAYER_TARGET_CHANGED" then
					Note(("target changed: exists %s, you %s"):format(tostring(UnitExists("target")),
						tostring(UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")))))
					return
				end
				local names = {}
				-- (A list, or the frames themselves: either way.)
				local foci = _G.GetMouseFoci and { _G.GetMouseFoci() } or {}
				if type(foci[1]) == "table" and not foci[1].GetName then foci = foci[1] end
				for _, frame in ipairs(foci) do names[#names + 1] = Name(frame) end
				Note(("mouse down %s on: %s"):format(tostring(button), table.concat(names, ", ")))
				-- (A click inside the box ends the wait; one beside it is only logged.)
				if ns.Flag(player:IsMouseOver()) then probe.clicked = true end
				-- (q25c5: on the Utility cooldowns' frame, not FlareUI's. Where
				-- the mouse was against FlareUI's player frame, in UIParent units.)
				local x, y = GetCursorPosition()
				local ui = UIParent:GetEffectiveScale()
				local ps = player:GetEffectiveScale() / ui
				Note(("mouse at %.0f %.0f; FlareUI's player frame %s..%s x %s..%s, over it %s"):format(x / ui, y / ui,
					tostring(player:GetLeft() and math.floor(player:GetLeft() * ps)),
					tostring(player:GetRight() and math.floor(player:GetRight() * ps)),
					tostring(player:GetBottom() and math.floor(player:GetBottom() * ps)),
					tostring(player:GetTop() and math.floor(player:GetTop() * ps)),
					tostring(ns.Flag(player:IsMouseOver()))))
			end)
			if not probe.hooked then
				probe.hooked = true
				player:HookScript("PreClick", function(_, button, isDown)
					local binding = "none"
					local bindings, modifiers = _G.C_ClickBindings, _G.MakeModifiers
					if bindings and bindings.GetBindingType and modifiers then
						local ok, value = pcall(bindings.GetBindingType, button, modifiers())
						binding = ok and tostring(value) or "?"
					end
					Note(("PreClick %s down %s: type %s, macrotext %s, click binding type %s"):format(tostring(button),
						tostring(isDown), Type(button), tostring(player:GetAttribute("*macrotext1")), binding))
				end)
				player:HookScript("OnClick", function(_, button, isDown)
					Note(("OnClick %s down %s, target exists %s"):format(tostring(button), tostring(isDown),
						tostring(UnitExists("target"))))
				end)
			end
			-- (A yellow box round FlareUI's player frame while asking: no mouse,
			-- so the click goes through it.)
			local box = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
			box:SetFrameStrata("TOOLTIP")
			box:EnableMouse(false)
			box:SetPoint("TOPLEFT", player, "TOPLEFT", -4, 4)
			box:SetPoint("BOTTOMRIGHT", player, "BOTTOMRIGHT", 4, -4)
			box:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 3 })
			box:SetBackdropBorderColor(1, 0.82, 0, 1)
			box:Show()
			-- (Judged after a click in the box, not before: you could already
			-- be selected, or ours already up.)
			r:WaitFor("Left-click your player frame (FlareUI's, in the yellow box).", { check = function()
				return probe.clicked or nil
			end })
			r:Sleep(0.5)
			probe.on = false
			down:UnregisterAllEvents()
			box:Hide()
			r:Verdict(not UnitExists("target"), "the click cleared your target (you're not selected)")
			local f = ns.ShoulderSelfTargetFrame()
			r:Verdict(f and f:IsShown() and true or false, "our target frame of you is up")
			if f and f:IsShown() and l then
				local fl, ft = f:GetLeft(), f:GetTop()
				local fs = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
				r:Log(("ours at %s %s (scale %.3f), FlareUI's spot %.1f %.1f"):format(tostring(fl), tostring(ft), fs, l, t))
				r:Verdict(fl and ft and math.abs(fl * fs - l) < 2 and math.abs(ft * fs - t) < 2 or false,
					"ours at FlareUI's target frame's top-left")
			end
			r:Shot("ours at FlareUI's target spot")
			r:Set("shoulderCamFakeSelf", false)
			for _ = 1, 25 do
				if player:GetAttribute("*type1") == "target" then break end
				r:Sleep(0.2)
			end
			r:Verdict(player:GetAttribute("*type1") == "target", "option off: its own left-click back")
		end },
		-- q2bb5: a click on the portrait's outer edge, outside FlareUI's
		-- button (its rect starts right of it), selected you: the mouse on
		-- the Utility cooldowns' frame (no clicks of its own), FlareUI's
		-- button never clicked. What took it: logged as the mouse goes down
		-- (the frames there, the mouseover unit, whether that's you) and the
		-- target after. (q1c1b named it: FlareUI's ring button, a child of
		-- its player frame; the cooldowns' frame over it passes clicks down.)
		{ key = "selfedge", title = "a click on the portrait's edge, outside FlareUI's button", run = function(r)
			local player = _G.FlareUI_UF_Player
			if not player then r:Skip("no FlareUI player frame") return end
			if InCombatLockdown() then r:Skip("in a fight") return end
			r:Set("shoulderCam", true)
			r:Set("shoulderCamFakeSelf", true)
			if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
			r:NeedsOn("Keep the shoulder when selecting yourself", function()
				local s = ns.ShoulderFakeSelfState()
				return s.want, s.why
			end)
			for _ = 1, 25 do
				if player:GetAttribute("*type1") == "macro" then break end
				r:Sleep(0.2)
			end
			r:Log("its left-click: " .. tostring(player:GetAttribute("*type1")))
			-- (Judged after your click, not before: qbe46 ended at once, you
			-- still selected from the step before.)
			local t0, on, clicked = GetTime(), true, false
			local watch = CreateFrame("Frame")
			watch:RegisterEvent("GLOBAL_MOUSE_DOWN")
			watch:RegisterEvent("PLAYER_TARGET_CHANGED")
			watch:SetScript("OnEvent", function(_, event, button)
				if not on then return end
				if event == "PLAYER_TARGET_CHANGED" then
					r:Log(("edge %.2f: target changed: exists %s, you %s"):format(GetTime() - t0, tostring(UnitExists("target")),
						tostring(UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")))))
					return
				end
				clicked = true
				local names = {}
				local foci = _G.GetMouseFoci and { _G.GetMouseFoci() } or {}
				if type(foci[1]) == "table" and not foci[1].GetName then foci = foci[1] end
				for _, frame in ipairs(foci) do
					local ok, text = pcall(function()
						local at, chain = frame, {}
						for _ = 1, 4 do
							if not at then break end
							chain[#chain + 1] = at:GetName() or ("<" .. at:GetObjectType() .. ">")
							at = at:GetParent()
						end
						return table.concat(chain, " < ") .. (" clicks %s"):format(tostring(frame.IsMouseClickEnabled
							and frame:IsMouseClickEnabled()))
					end)
					names[#names + 1] = ok and text or tostring(frame)
				end
				local x, y = GetCursorPosition()
				local ui = UIParent:GetEffectiveScale()
				r:Log(("edge %.2f: mouse down %s at %.0f %.0f on: %s; mouseover %s, you %s; world frame under it %s"):format(
					GetTime() - t0, tostring(button), x / ui, y / ui, #names > 0 and table.concat(names, ", ") or "nothing",
					tostring(UnitExists("mouseover")), tostring(UnitExists("mouseover") and ns.Flag(UnitIsUnit("mouseover", "player"))),
					tostring(ns.Flag(WorldFrame:IsMouseOver()))))
			end)
			r:WaitFor("Left-click the left edge of your round portrait (FlareUI's), just left of where its bars start.",
				{ check = function() return clicked or nil end })
			r:Sleep(0.5)
			on = false
			watch:UnregisterAllEvents()
			r:Log("after: you're selected " .. tostring(UnitExists("target") and ns.Flag(UnitIsUnit("target", "player"))))
			-- (q1c1b: the edge is FlareUI's ring, with an invisible button of
			-- its own that selects you; since then it's set up as the frame is,
			-- so the edge clears your target as the rest does.)
			local l, rr, t, b = player:GetHitRectInsets()
			r:Log(("its click area insets: %s %s %s %s; covered: %s"):format(tostring(l), tostring(rr), tostring(t),
				tostring(b), table.concat(ns.ShoulderSelfPartyFrames(), ", ")))
			r:Verdict(not UnitExists("target"), "a click on the portrait's edge cleared your target (you're not selected)")
			local f = ns.ShoulderSelfTargetFrame()
			r:Verdict(f and f:IsShown() and true or false, "our target frame of you is up")
			r:Set("shoulderCamFakeSelf", false)
		end },
		-- Its scrolling combat text (7.3, off to start with) and Text on You:
		-- the Addon Conflicts row (Support/FlareUI.lua). It starts at login
		-- only, so it's turned on as its own page does and a Reload asked.
		{ key = "texton", title = "FlareUI's scrolling combat text on", run = function(r)
			local db = FlareDB()
			local tweaks = db and type(db.profile) == "table" and db.profile.tweaks
			if not ns.AddonUp("FlareUI") or type(tweaks) ~= "table" then return r:Fail("FlareUI isn't loaded") end
			-- (Our Quality of Life part too, left out on the test's character: the
			-- quiet step's option is in it, and reads off without it.)
			local running, qol = _G.FlareUI_ScrollingText_damage ~= nil, ns.ModuleLoaded("qol")
			r:Log(("FlareUI's text running %s, our Quality of Life loaded %s"):format(tostring(running), tostring(qol)))
			if running and qol then return end
			if not running then
				r:Keep("flare:text", tweaks.scrollingText)
				r:Keep("flare:tweaks", tweaks.enabled)
				tweaks.scrollingText, tweaks.enabled = true, true
			end
			if not qol then
				r:Keep("loadQoL", CinematicDB.loadQoL)
				CinematicDB.loadQoL = true
			end
			r:WaitFor("Reload, to start FlareUI's scrolling combat text",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		-- One short fight, both picks in it: Theirs first (FlareUI's boxes have
		-- lines, Text on You none), then Ours mid-fight (the game's frame shown
		-- again at alpha 0 and copied, the boxes at 0). Judged by the game's own
		-- messages (COMBAT_TEXT_UPDATE): three come and nothing drawn = a fail,
		-- never an endless wait. Then out of the fight: Theirs again. (All
		-- passed in run q0129, 2026-12-12.)
		{ key = "text", title = "combat text on you: FlareUI's, then Text on You's", run = function(r)
			local boxes = {}
			for _, key in ipairs({ "damage", "healing", "other" }) do boxes[#boxes + 1] = _G["FlareUI_ScrollingText_" .. key] end
			if #boxes < 3 then return r:Fail("FlareUI's three text boxes aren't made") end
			local row
			for _, each in ipairs(ns.CONFLICTS) do
				if each.key == "style:selftext" and each.addon == "FlareUI" then row = each end
			end
			if not row then return r:Fail("no Combat text on you row for FlareUI") end
			r:Keep("flare:pick", (ns.GetDB().conflictPicks or {})[row.id])
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			r:Set("hideCombatText", false)
			r:Set("styleGeneral", true)
			r:Set("selfTextStyle", true)
			r:Set("selfTextBy", "ours")
			r:Set("selfTextAlways", true)
			ns.SetConflictPick(row, "theirs")
			ns.RefreshSelfTextStyle()
			r:Sleep(0.5)
			local game = _G.CombatText
			local function State(label)
				local alphas = {}
				for _, box in ipairs(boxes) do alphas[#alphas + 1] = ("%.2f"):format(box:GetAlpha()) end
				r:Log(("%s: pick %s, drawn by %s, the game's frame shown %s alpha %s, boxes at %s, floating text %s, copied %d shown %d")
					:format(label, ns.ConflictPick(row), tostring(ns.SelfTextBy()), tostring(game and ns.Flag(game:IsShown())),
					tostring(game and game:GetAlpha()), table.concat(alphas, " "),
					tostring(C_CVar.GetCVar("enableFloatingCombatText")), ns.SelfTextStats.copied, ns.SelfTextStats.shown))
			end
			local function Boxes(want)
				for _, box in ipairs(boxes) do if math.abs(box:GetAlpha() - want) > 0.01 then return false end end
				return true
			end
			local function Lines()
				local n = 0
				for _, box in ipairs(boxes) do n = n + (type(box.lines) == "table" and #box.lines or 0) end
				return n
			end
			State("Theirs, before the fight")
			r:Verdict(game and not ns.Flag(game:IsShown()) and Boxes(1) and ns.SelfTextBy() == "game",
				"Theirs: FlareUI's boxes up, the game's frame left hidden, Text on You aside")
			local messages = 0
			local counter = CreateFrame("Frame")
			counter:RegisterEvent("COMBAT_TEXT_UPDATE")
			counter:SetScript("OnEvent", function() messages = messages + 1 end)
			-- Theirs, in the fight.
			local shownAt, most = ns.SelfTextStats.shown, 0
			r:WaitFor("Fight one mob and let it hit you. Keep fighting till this box changes.", { check = function()
				most = math.max(most, Lines())
				return UnitAffectingCombat("player") and (most > 0 or messages >= 3) or nil
			end })
			State("Theirs, in the fight")
			r:Log(("messages %d, most lines in FlareUI's boxes %d"):format(messages, most))
			r:Verdict(most > 0 and ns.SelfTextStats.shown == shownAt, "Theirs: FlareUI drew your combat text, Text on You none")
			r:Shot("Theirs: FlareUI's combat text", { before = 0.1 }) -- (a line lives 1.9 s)
			-- Ours, in the same fight.
			ns.SetConflictPick(row, "ours")
			r:Sleep(0.3)
			State("Ours, just picked")
			r:Verdict(game and ns.Flag(game:IsShown()) and game:GetAlpha() == 0 and Boxes(0),
				"Ours: the game's frame shown again at 0, FlareUI's boxes hidden")
			messages, shownAt = 0, ns.SelfTextStats.shown
			r:WaitFor("Keep fighting: one more hit on you.", { check = function()
				return ns.SelfTextStats.shown > shownAt or messages >= 4 or nil
			end })
			State("Ours, in the fight")
			r:Verdict(ns.SelfTextStats.shown > shownAt and Boxes(0),
				("Ours: Text on You drew it, FlareUI's boxes still hidden (%d message(s), %d drawn)"):format(messages,
					ns.SelfTextStats.shown - shownAt))
			r:Shot("Ours: Text on You's combat text", { before = 0.1 })
			counter:UnregisterAllEvents()
			-- Theirs again.
			if InCombatLockdown() then
				r:WaitFor("Finish the fight. It goes on by itself.", { events = { "PLAYER_REGEN_ENABLED" } })
			end
			ns.SetConflictPick(row, "theirs")
			r:Sleep(0.5)
			State("Theirs again")
			r:Verdict(game and not ns.Flag(game:IsShown()) and Boxes(1), "Theirs again: FlareUI's boxes up, the game's frame hidden again")
		end },
		-- Hide combat text out of combat, CineMode on, no fight: FlareUI's text
		-- asks the same game setting, so it goes quiet too. (Run q0129 gave up
		-- after 30 s: the Calm Timer is 60 to start with, and the option is in
		-- our Quality of Life part, left out there, under a page switch off to
		-- start with. All set by the test now, its gates logged.)
		{ key = "quiet", title = "Hide combat text out of combat with FlareUI's text (hands off)", run = function(r)
			local live = _G.FlareUI and _G.FlareUI.ScrollingText and _G.FlareUI.ScrollingText.Live
			if type(live) ~= "function" or not _G.FlareUI_ScrollingText_damage then
				return r:Fail("FlareUI's scrolling combat text isn't running")
			end
			if not ns.ModuleLoaded("qol") then return r:Fail("our Quality of Life part isn't loaded: the option can't work") end
			if InCombatLockdown() then
				r:WaitFor("Leave the fight. It goes on by itself.", { events = { "PLAYER_REGEN_ENABLED" } })
			end
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			local function Gates(label)
				r:Log(("%s: CineMode %s, option reads %s, just after a fight %s, floating text %s, FlareUI's live %s"):format(
					label, tostring(ns.IsCineModeOn()), tostring(ns.Setting("hideCombatText")),
					tostring(ns.FightLingering and ns.FightLingering()),
					tostring(C_CVar.GetCVar("enableFloatingCombatText")), tostring(live())))
			end
			r:Set("calmTime", 1)
			r:Set("handleQuality", true)
			r:Set("hideCombatText", false)
			if not ns.IsCineModeOn() then Cinematic_ToggleCineMode() end
			r:Sleep(2)
			Gates("unticked")
			r:Verdict(live() and true or false, "unticked: FlareUI's text is on in CineMode")
			r:Set("hideCombatText", true)
			local giveUp = GetTime() + 10
			r:WaitFor("CineMode on: the combat text switches off.", { handsOff = true, seconds = 10,
				check = function() return C_CVar.GetCVar("enableFloatingCombatText") == "0" or GetTime() > giveUp or nil end })
			Gates("ticked")
			r:Verdict(not live(), "Hide combat text out of combat: FlareUI's text is quiet too")
			r:Set("hideCombatText", false)
			r:Sleep(2)
			Gates("unticked again")
			r:Verdict(live() and true or false, "unticked again: FlareUI's text is back")
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			-- (FlareUI's own text setting back now: after the Reload it isn't loaded.)
			local undo = CinematicDB.flareUISupportTestUndo
			FlareTextBack(undo and undo.extra)
			if not CinematicDB.flareUITestSolo then r:Log("FlareUI was loaded already: list left as it was") return end
			CinematicDB.flareUITestSolo = nil
			ns.SoloAddons("off", true)
			r:Log("addon list put back")
			r:WaitFor("Reload, to get your addons back",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		-- (A step after the last Reload, so the run picks up and ends DONE at
		-- login, not cut off: as the addon kit's done step.)
		{ key = "done", title = "done", run = function(r)
			r:Log("addons now: " .. (ns.AddonUp("FlareUI") and "FlareUI still loaded" or "your list"))
		end },
	},
})
