-- Polestar's ready recipe (Tools/addon-kit/addons/Polestar.md) and its support
-- test (/cine debug polestar), for Support/Polestar.lua. Its folder is
-- Polestar (the name the addon kit passes). Dev copy only, Forever only.
--
-- What the recipe sets up: its guide window shown (ui.shown), a guide open in
-- a tab, its Install (welcome) window closed. Polestar's whole addon table is
-- the global `Polestar`, so the recipe reads and writes its settings with
-- Polestar.Get / Polestar.Set (the calls its own options page makes) and asks
-- Polestar.Engine for its tabs. Everything it changes is put back after.
--
-- What the test checks that the addon kit can't see:
--   * the guide window, faded by its row, is hidden but still shown, and what
--     Polestar sets on its own (its opacity, idle fade, a repaint of its alpha)
--     doesn't bring it back;
--   * the arrow keeps up with the guide faded, its own opacity still counts,
--     and its row still hides it;
--   * each docked button that is up hides by its own row.
-- Not here: Polestar's combat fade (a fight: the addon test does one) and the
-- player's tracker dock (not installed).
local _, ns = ...

-- Login probe for the PlayerFrame alpha swing (q1594, qdebd: set before any step's
-- hook could see it). Dev copy only: hooks PlayerFrame and its bottom container
-- as this file loads and keeps the first 24 SetAlpha / SetAlphaFromBoolean calls
-- of the login with a short stack and the time; the swing steps print them.
-- Cost: two hooks per frame, a counter check after 24, no garbage after that.
ns.loginAlphaLog = {}
do
	local log, count = ns.loginAlphaLog, 0
	local function Note(name, what, value)
		if count >= 24 then return end
		count = count + 1
		local secret = issecretvalue and issecretvalue(value)
		log[count] = ("%.2f %s %s(%s) from %s"):format(GetTime(), name, what, secret and "secret" or tostring(value),
			((debugstack and debugstack(3, 3, 0)) or "?"):gsub("%s+", " "):sub(1, 200))
	end
	for _, name in ipairs({ "PlayerFrame", "PlayerBottomManagedFrameContainer" }) do
		local frame = _G[name]
		if frame then
			hooksecurefunc(frame, "SetAlpha", function(_, a) Note(name, "SetAlpha", a) end)
			if type(frame.SetAlphaFromBoolean) == "function" then
				hooksecurefunc(frame, "SetAlphaFromBoolean", function(_, _, yes) Note(name, "SetAlphaFromBoolean", yes) end)
			end
		end
	end
end

local ROWS = { "plsGuide", "plsArrow", "plsTargets", "plsItem", "plsHearth", "plsTarget", "plsRare", "plsBag",
	"plsTravel", "plsLauncher" }
-- Each button row's frame name, to check the ones that are up.
local BUTTONS = {
	plsItem = "PolestarQuestItemButton", plsHearth = "PolestarHearthButton", plsTarget = "PolestarTargetButton",
	plsRare = "PolestarRareButton", plsBag = "PolestarBagButton", plsTravel = "PolestarTravelButton",
	plsTargets = "PolestarTargetAnchor", plsLauncher = "PolestarLauncher",
}

local function P() return _G.Polestar end
local function Guide() return _G.PolestarGuideFrame end
local function Arrow() return _G.PolestarNavArrow end
local function Engine() local p = P() return p and p.Engine end

local function Tabs()
	local engine = Engine()
	if not (engine and engine.TabIds) then return 0 end
	local n = 0
	for _ in pairs(engine.TabIds()) do n = n + 1 end
	return n
end

local function Effective(frame)
	local alpha = frame:GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return ns.Flag(frame:IsVisible()) and alpha or 0
end

local function ForceRow(key, state)
	ns.db.frameForce[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end

-- A Polestar setting's own stored value, "<nil>" while it sits at its default.
local function Stored(path)
	local p = P()
	local value = p and p.GetStored and p.GetStored(path)
	if value == nil then return "<nil>" end
	return value
end
local function Restore(path, was)
	local p = P()
	if p and p.Set then p.Set(path, was ~= "<nil>" and was or nil) end
end

-- Ready: its guide window shown, a guide open, no Install window in the way,
-- its arrow up (a step that goes to a place, outside an instance).
ns.TestKit.DefineAddonReady("Polestar", {
	about = "its guide window shown with a guide open, its arrow pointing somewhere",
	ready = function()
		local p = P()
		if not (p and p.Get and p.Engine) then return false, "Polestar isn't loaded" end
		if p.Get("ui.shown") == false then return false, "its guide window is switched off (ui.shown)" end
		if not (Guide() and ns.Flag(Guide():IsShown())) then
			return false, "its guide window is hidden (an instance, a fight, a flight or Polestar hidden)"
		end
		if _G.PolestarWelcome and ns.Flag(_G.PolestarWelcome:IsShown()) then return false, "its Install window is open" end
		if Tabs() == 0 then return false, "no guide open in its guide window" end
		if IsInInstance() then return false, "its guide window waits out an instance: step outside" end
		if p.Get("ui.launcher") ~= true then return false, "its floating launcher is off (ui.launcher): no frame made" end
		if not Arrow() then return false, "no arrow made" end
		return ns.Flag(Arrow():IsShown()), "the arrow is hidden (the current step goes nowhere, or nav.arrow is off)"
	end,
	make = function(r)
		local p = P()
		if not (p and p.Get and p.Set) then return end
		-- Its Install window: closing it marks this character seen (it does so
		-- itself on any close), so the old flag is kept and put back.
		local welcome = _G.PolestarWelcome
		if welcome and ns.Flag(welcome:IsShown()) then
			local state = p.CharState and p.CharState()
			r:Keep("polestarWelcomeSeen", state and state.welcomeSeen == nil and "<nil>" or state and state.welcomeSeen or "<nil>")
			welcome:Hide()
			r:Log("closed its Install window (as its own close does)")
		end
		if p.Get("ui.shown") == false then
			r:Keep("polestarShown", Stored("ui.shown"))
			p.Set("ui.shown", true)
			r:Log("switched its guide window on (ui.shown)")
		end
		-- Its floating launcher is off to start with and makes no frame till
		-- turned on: on for the run, so its row has a frame to test.
		if p.Get("ui.launcher") ~= true then
			r:Keep("polestarLauncher", Stored("ui.launcher"))
			p.Set("ui.launcher", true)
			r:Log("turned its floating launcher on (ui.launcher) for the run")
		end
		if Tabs() == 0 and p.Engine and p.Engine.StartGuide then
			local index = p.Engine.StartGuide()
			local live = index and p.Engine.TabLiveSteps and p.Engine.TabLiveSteps()[index]
			if live and live.guide then r:Keep("polestarTab", { index, live.guide.id }) end
			r:Log("opened its starting guide (as Start guide does): tab " .. tostring(index))
		end
		r:Sleep(1.5)
		-- Run our frames pass now, so what it just made (its XP-bar mark, with the
		-- guide it just opened) is told to us before any check: the kit's start
		-- check found the mark NOT COVERED in q1ef2, made seconds before the
		-- pass that tells us of it.
		if ns.BuildManagedList then ns.BuildManagedList() end
	end,
	putBack = function(extra)
		local p = P()
		if not p then return nil end
		local said = {}
		if extra.polestarTab and p.Engine and p.Engine.TabLiveSteps and p.Engine.CloseTab then
			local index, id = extra.polestarTab[1], extra.polestarTab[2]
			local live = p.Engine.TabLiveSteps()[index]
			if live and live.guide and live.guide.id == id then
				p.Engine.CloseTab(index, true)
				said[#said + 1] = "the guide tab it opened closed again"
			end
		end
		if extra.polestarLauncher ~= nil then
			Restore("ui.launcher", extra.polestarLauncher)
			said[#said + 1] = "its floating launcher put back"
		end
		if extra.polestarShown ~= nil then
			Restore("ui.shown", extra.polestarShown)
			said[#said + 1] = "its guide window setting put back"
		end
		if extra.polestarWelcomeSeen ~= nil and p.CharState then
			local state = p.CharState()
			state.welcomeSeen = extra.polestarWelcomeSeen ~= "<nil>" and extra.polestarWelcomeSeen or nil
			said[#said + 1] = "its Install flag put back"
		end
		return #said > 0 and table.concat(said, "; ") or nil
	end,
	guide = {
		"In the Polestar guide window, click Start guide (or Choose guide and pick any).",
		"Its Install window open? Click through it to the end, or close it.",
		"No arrow? Click a step in the guide that says to go to a place.",
		"Inside a dungeon or raid? Step outside (its guide window waits there).",
	},
})

-- The PlayerFrame alpha swing (ledger Q4: PlayerFrame / PlayerBottomManagedFrameContainer
-- alpha reads secret in the kit's baseline stage and 1 with Polestar, 6 of 6
-- Polestar runs; cause not known). Read here in BOTH states of one run, with
-- who sets it: the plain callers of SetAlpha / SetAlphaFromBoolean (a short
-- stack), our own trace (ns.StartAlphaTrace), and whether the health percent
-- reads at all. Dev only, 6 s per state, nothing changed on the frames.
local SWING = { "PlayerFrame", "PlayerBottomManagedFrameContainer" }
local swingHooked, swingLabel, swingLines = {}, "", 0
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function SwingNote(frameName, what, value)
	if swingLines >= 14 then return end
	swingLines = swingLines + 1
	local stack = (debugstack and debugstack(3, 2, 0) or "?"):gsub("%s+", " ")
	ns.Log("chat", ("swing %s: %s %s(%s) from %s"):format(swingLabel, frameName, what,
		Secret(value) and "secret" or tostring(value), stack:sub(1, 160)))
end
local function SwingProbe(r, label)
	swingLabel, swingLines = label, 0
	r:Log(("swing %s: login alpha calls kept: %d"):format(label, #ns.loginAlphaLog))
	for i, line in ipairs(ns.loginAlphaLog) do r:Log(("  login %d: %s"):format(i, line)) end
	for _, name in ipairs(SWING) do
		local frame = _G[name]
		if frame and not swingHooked[frame] then
			swingHooked[frame] = true
			hooksecurefunc(frame, "SetAlpha", function(_, a) SwingNote(name, "SetAlpha", a) end)
			if type(frame.SetAlphaFromBoolean) == "function" then
				hooksecurefunc(frame, "SetAlphaFromBoolean", function(_, _, yes) SwingNote(name, "SetAlphaFromBoolean", yes) end)
			end
		end
	end
	local okPct, pct = pcall(UnitHealthPercent, "player", false, CurveConstants and CurveConstants.ScaleTo100)
	r:Log(("swing %s: health percent call ok %s, value %s"):format(label, tostring(okPct),
		okPct and (Secret(pct) and "secret" or tostring(pct)) or "-"))
	-- (q1594: no SetAlpha call in either 6 s, secret without Polestar, 1 with it:
	-- so it is set before the probe. Our own entry for it says if the curve's
	-- drawing it: curveDrawn / manaSecret / entry.alpha (ours, a plain number).)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == _G.PlayerFrame or entry.frame == _G.PlayerBottomManagedFrameContainer then
			r:Log(("swing %s: our entry %s: alpha %s, applied %s, base %s, curveDrawn %s, manaSecret %s, hiddenFloor %s, health-fade row %s"):format(
				label, tostring(entry.name), tostring(not Secret(entry.alpha) and entry.alpha or "secret"),
				tostring(not Secret(entry.applied) and entry.applied or "secret"), tostring(entry.baseAlpha),
				tostring(entry.curveDrawn), tostring(entry.manaSecret ~= nil), tostring(entry.hiddenFloor), tostring(entry.row or entry.group)))
		end
	end
	if ns.StartAlphaTrace then ns.StartAlphaTrace("PlayerFrame") end
	for i = 1, 6 do
		local parts = {}
		for _, name in ipairs(SWING) do
			local frame = _G[name]
			local alpha = frame and frame:GetAlpha()
			parts[#parts + 1] = ("%s alpha %s shown %s"):format(name, alpha == nil and "none" or Secret(alpha) and "secret" or tostring(alpha),
				frame and tostring(ns.Flag(frame:IsShown())) or "-")
		end
		r:Log(("swing %s t=%ds: %s"):format(label, i, table.concat(parts, "; ")))
		r:Sleep(1)
	end
end

local function Fields(r, label)
	r:Fields(label, {
		guideShown = function() return Guide() and Guide():IsShown() end,
		guideAlpha = function() return Guide() and Guide():GetAlpha() end,
		guideEffective = function() return Guide() and Guide():GetEffectiveAlpha() end,
		guideFaded = function() return Guide() and ns.IsFaded(Guide()) end,
		guideMouse = function() return Guide() and Guide():IsMouseEnabled() end,
		guideScale = function() return Guide() and Guide():GetScale() end,
		arrowShown = function() return Arrow() and Arrow():IsShown() end,
		arrowAlpha = function() return Arrow() and Arrow():GetAlpha() end,
		arrowEffective = function() return Arrow() and Arrow():GetEffectiveAlpha() end,
		arrowFaded = function() return Arrow() and ns.IsFaded(Arrow()) end,
	})
end

ns.TestKit.Define({
	name = "polestar",
	key = "polestarSupportTest",
	title = "Polestar guide and arrow",
	about = "Polestar's guide fades by its row and stays faded against its own opacity and idle fade; its arrow and buttons keep their own rows",
	needs = "Polestar on (Forever), a guide open with a step the arrow points to, outside an instance",
	gamepad = false,
	context = function()
		return ("Polestar up: %s, guide window: %s, arrow: %s, tabs: %d"):format(
			tostring(ns.AddonUp("Polestar")), tostring(Guide() ~= nil), tostring(Arrow() ~= nil), Tabs())
	end,
	putBack = function(extra)
		for _, key in ipairs(ROWS) do
			local was = extra["force:" .. key]
			if was ~= nil then ForceRow("addon:" .. key, was ~= "<nil>" and was or nil) end
			local on = extra["on:" .. key]
			if on ~= nil then ns.SetAddonFramesOn(key, on ~= "<nil>" and on or nil) end
		end
		for _, path in ipairs({ "ui.opacity", "guideWindow.idleAlpha", "nav.arrowAlpha" }) do
			local was = extra["pol:" .. path]
			if was ~= nil then Restore(path, was) end
		end
		return "Polestar rows and the settings the test changed as they were"
	end,
	steps = {
		{ key = "swing0", title = "PlayerFrame alpha, before Polestar", seconds = 10, run = function(r)
			if ns.AddonUp("Polestar") then r:Log("Polestar already loaded: no state without it to read") return end
			SwingProbe(r, "without Polestar")
		end },
		-- (Polestar alone with Cinematic: as the addon kit's solo stage, with a
		-- Reload; the last step puts the list back. q3f73 ran without it: "isn't loaded".)
		{ key = "solo", title = "Polestar alone with Cinematic", run = function(r)
			if ns.AddonUp("Polestar") then r:Log("Polestar already loaded") return end
			if not ns.SoloAddons then r:Fail("no /cine debug solo here (dev copy only)") return end
			if type(CinematicDB.soloAddons) == "table" then ns.SoloAddons("off", true) end
			ns.SoloAddons("Polestar", true)
			CinematicDB.polestarTestSolo = true
			r:Log("solo for Polestar: " .. table.concat(CinematicDB.soloAddons and CinematicDB.soloAddons.keep or {}, ", "))
			r:WaitFor("Reload, for Polestar alone with Cinematic",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "setup", title = "its guide window and arrow", run = function(r)
			if not ns.AddonUp("Polestar") then r:Fail("Polestar isn't loaded") return end
			-- (New addon rows start Always: a forced hide can't reach them. All on
			-- for the run, put back after: as the Guidelime test does.)
			for _, key in ipairs(ROWS) do
				r:Keep("force:" .. key, ns.db.frameForce["addon:" .. key] or "<nil>")
				local on = ns.db.addonFrames[key]
				r:Keep("on:" .. key, on == nil and "<nil>" or on)
				ns.SetAddonFramesOn(key, true)
			end
			r:AddonReady("Polestar")
			Fields(r, "at start")
			r:Verdict(Guide() ~= nil, "its guide window found (PolestarGuideFrame)")
			r:Verdict(Arrow() ~= nil and ns.Flag(Arrow():IsShown()), "its arrow is up")
			if Guide() then
				r:Verdict(Guide():GetScale() >= 0.2, "its guide window's scale is 0.2 or more (below that Polestar says it's out of sight)")
			end
		end },
		{ key = "swing1", title = "PlayerFrame alpha, with Polestar", seconds = 10, run = function(r)
			if not ns.AddonUp("Polestar") then r:Skip("Polestar not loaded") return end
			SwingProbe(r, "with Polestar")
		end },
		{ key = "guide", title = "guide hidden, then its own settings (hands off)", seconds = 16, run = function(r)
			local guide = Guide()
			if not guide then r:Skip("no guide window") return end
			ForceRow("addon:plsGuide", "hide")
			ForceRow("addon:plsArrow", "show")
			r:Sleep(3)
			Fields(r, "guide hidden")
			local alpha = Effective(guide)
			r:Verdict(alpha ~= nil and alpha < 0.05, ("the guide is invisible (%s)"):format(tostring(alpha)))
			r:Verdict(ns.Flag(guide:IsShown()), "the guide is still shown (faded, not closed)")
			r:Log("its mouse stays on while faded: " .. tostring(guide:IsMouseEnabled())
				.. " (hover brings the window back by the frame under the mouse, as for any frame)")
			-- Its own opacity and idle fade: Polestar sets the window's alpha anew
			-- (GuideFrameWindow.lua ApplyAlpha) on each change of them.
			local p = P()
			local opacityWas, idleWas = Stored("ui.opacity"), Stored("guideWindow.idleAlpha")
			r:Keep("pol:ui.opacity", opacityWas)
			r:Keep("pol:guideWindow.idleAlpha", idleWas)
			p.Set("ui.opacity", 0.6)
			p.Set("guideWindow.idleAlpha", 0.5)
			r:Sleep(2)
			Fields(r, "its opacity 0.6 and idle fade 0.5, row still hiding")
			alpha = Effective(guide)
			r:Verdict(alpha ~= nil and alpha < 0.05, ("its own opacity and idle fade don't bring it back (%s)"):format(tostring(alpha)))
			local GF = p.UI and p.UI.GuideFrame
			if GF and GF.ApplyAlpha then
				GF.ApplyAlpha(false)
				r:Sleep(1)
				alpha = Effective(guide)
				r:Verdict(alpha ~= nil and alpha < 0.05, ("a repaint of its alpha (ApplyAlpha) doesn't bring it back (%s)"):format(tostring(alpha)))
			else
				r:Log("no GuideFrame.ApplyAlpha to call: its settings changes did the repaint")
			end
			-- Row shown again: ours times its own.
			ForceRow("addon:plsGuide", "show")
			r:Sleep(3)
			Fields(r, "row shown, its own opacity 0.6")
			alpha = Effective(guide)
			r:Verdict(alpha ~= nil and alpha > 0.3 and alpha < 0.95, ("with the row shown its own opacity counts (%s)"):format(tostring(alpha)))
			Restore("ui.opacity", opacityWas)
			Restore("guideWindow.idleAlpha", idleWas)
			ForceRow("addon:plsGuide", nil)
			r:Sleep(1.5)
			Fields(r, "its settings and row back")
		end },
		{ key = "arrow", title = "arrow stays with the guide hidden (hands off)", seconds = 12, run = function(r)
			local arrow, guide = Arrow(), Guide()
			if not (arrow and guide) then r:Skip("no arrow or guide window") return end
			ForceRow("addon:plsGuide", "hide")
			ForceRow("addon:plsArrow", "show")
			r:Sleep(3)
			Fields(r, "guide hidden, arrow shown")
			local shown = Effective(arrow)
			r:Verdict(shown ~= nil and shown > 0.3, ("the arrow is up with the guide hidden (%s)"):format(tostring(shown)))
			r:Shot("the arrow without the guide", { behind = arrow })
			ForceRow("addon:plsArrow", "hide")
			r:Sleep(3)
			Fields(r, "arrow hidden")
			local hidden = Effective(arrow)
			r:Verdict(hidden ~= nil and hidden < 0.05, ("its row hides it (%s)"):format(tostring(hidden)))
			ForceRow("addon:plsArrow", "show")
			local p = P()
			if type(p.Get("nav.arrowAlpha")) == "number" then
				local arrowWas = Stored("nav.arrowAlpha")
				r:Keep("pol:nav.arrowAlpha", arrowWas)
				p.Set("nav.arrowAlpha", 0.5)
				r:Sleep(2)
				Fields(r, "its own arrow opacity 0.5, row shown")
				local own = Effective(arrow)
				r:Verdict(own ~= nil and own > 0.2 and own < 0.8, ("its own arrow opacity shows through (%s)"):format(tostring(own)))
				Restore("nav.arrowAlpha", arrowWas)
			else
				r:Skip("no nav.arrowAlpha setting to try")
			end
			ForceRow("addon:plsGuide", nil)
			ForceRow("addon:plsArrow", nil)
			r:Sleep(1)
		end },
		{ key = "buttons", title = "its buttons that are up hide by their row", seconds = 16, run = function(r)
			local found = 0
			for _, key in ipairs(ROWS) do
				local frame = BUTTONS[key] and _G[BUTTONS[key]]
				if frame and ns.Flag(frame:IsShown()) then
					found = found + 1
					ForceRow("addon:" .. key, "hide")
					-- (qd38d: PolestarTargetAnchor read 0.55 at 2.5 s while the launcher read
					-- 0. Sampled over 5 s with its parent, to tell a fade still running
					-- from a hold-up.)
					for i = 1, 4 do
						r:Sleep(0.6)
						local parent = frame:GetParent()
						r:Log(("  %s at ~%.1fs: alpha %s, effective %s, faded %s, parent %s alpha %s"):format(BUTTONS[key], i * 0.6,
							tostring(frame:GetAlpha()), tostring(frame:GetEffectiveAlpha()), tostring(ns.IsFaded(frame)),
							parent and tostring(parent:GetName()) or "none", parent and tostring(parent:GetAlpha()) or "-"))
					end
					r:Sleep(2.6)
					local alpha = Effective(frame)
					r:Verdict(alpha ~= nil and alpha < 0.05, ("%s is hidden by its row (%s)"):format(BUTTONS[key], tostring(alpha)))
					ForceRow("addon:" .. key, nil)
				end
			end
			if found == 0 then r:Log("no Polestar button is up on this step (they come with an item, a target, a rare or a bag to sell)") end
			r:Sleep(1)
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.polestarTestSolo then r:Log("Polestar was loaded already: list left as it was") return end
			CinematicDB.polestarTestSolo = nil
			ns.SoloAddons("off", true)
			r:Log("addon list put back")
			r:WaitFor("Reload, to get your addons back",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "done", title = "done", run = function(r)
			r:Log("addons now: " .. (ns.AddonUp("Polestar") and "Polestar still loaded" or "your list"))
		end },
	},
})
