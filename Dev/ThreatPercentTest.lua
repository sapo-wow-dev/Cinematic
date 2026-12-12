-- /cine debug threatpercent: the Threat percent row of the target and focus
-- frames (Frames.lua FRAMES.ThreatNumbers, Tools/tests/threat-percent.md).
-- One ask: start a fight with any enemy and keep it going till the box says
-- the fight part is done (~12 s; the number first, so a short one still counts).
--   1 setting  the row ticked turns the game's threatShowNumeric on, unticked
--              gives yours back; by combat alone it's on too, the number hidden
--   2 menu     the row on the HUD page, and the setting on Help > Game Settings:
--              shown, covering nothing, a shot of each
--   3 fight    In combat only: the number up when the game has one to show (it
--              hides a 0: your lead over the next one while the mob is on you, so
--              nobody else fighting it, run q83c4), a shot; Threat off: the number
--              let be, the glow goes; the row off and on in the fight: the setting
--              follows, nothing blocked
-- Your own setting is off for steps 1 and 3 (on already, as in q83c4, ours going
-- on shows nothing), and back after.
--   4 looks    the target kept: a stand-in on the number's spot in a round, a
--              square and a theme's shape, and with no name strip: shots
-- Into CinematicDB.threatPercentTestLog. Dev copy only.
local _, ns = ...
if not ns.TestKit then return end

local CVAR, KEY = "threatShowNumeric", "unitPartTargetThreatPercent"

local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end
local function Tab() return _G.TargetFrame and _G.TargetFrame.threatNumericIndicator end
local function Glow() return _G.TargetFrame and _G.TargetFrame.threatIndicator end
local function Alpha(region) return region and Plain(region:GetAlpha()) or nil end
local function TabShown() return Plain(Tab():IsShown()) == true end
local function Setting() return tostring(GetCVar(CVAR)) end

-- The row by one way: "unused", "always" or "combat".
local function Row(r, how)
	local combat = {}
	for key, value in pairs(ns.db.combatShow or {}) do combat[key] = value end
	combat[KEY] = how == "combat" or nil
	r:Set("combatShow", combat)
	r:Set(KEY, how == "always")
	ns.ApplyUnitFrameParts()
end
-- Your own setting, off for the run.
local function YoursOff(r)
	Row(r, "unused")
	r:Keep("yours", Setting())
	SetCVar(CVAR, "0")
	ns.ApplyUnitFrameParts()
end
-- What the game would write, by the same calls as its own code (UnitFrame.lua
-- UnitFrame_UpdateThreatIndicator): true, false (a 0 or none: it hides it), or
-- nil when a secret keeps it from us.
local function GameHasNumber(r)
	local tanking, status, scaled, raw = _G.UnitDetailedThreatSituation("player", "target")
	local lead = _G.UnitThreatPercentageOfLead("player", "target")
	local Shown = ns.TestKit.Shown
	r:Log(("threat: tanking %s, status %s, scaled %s, raw %s, lead %s, kind %s"):format(Shown(tanking), Shown(status),
		Shown(scaled), Shown(raw), Shown(lead), Shown(UnitClassification("target"))))
	if issecretvalue and (issecretvalue(tanking) or issecretvalue(raw) or issecretvalue(lead)) then return nil end
	local number = raw
	if tanking then number = lead end
	return number ~= nil and number ~= 0
end
local function Say(r, label)
	local tab = Tab()
	r:Log(("%s: setting %s, number shown %s alpha %s says %s, glow shown %s alpha %s"):format(label, Setting(),
		ns.TestKit.Shown(tab:IsShown()), tostring(Alpha(tab)), ns.TestKit.Shown(tab.text and tab.text:GetText()),
		ns.TestKit.Shown(Glow():IsShown()), tostring(Alpha(Glow()))))
end

-- Waits for a part to fade all the way (over a second) or 4 s, whichever first.
local function Settle(r, check)
	for _ = 1, 20 do
		if check() then return end
		r:Sleep(0.2)
	end
end

ns.TestKit.Define({
	name = "threatpercent",
	key = "threatPercentTest",
	title = "Threat percent on the target frame",
	about = "the Threat percent row: the game's setting on and back, the number in a fight, and where it sits on each frame shape",
	settings = { KEY, "unitPartFocusThreatPercent", "unitPartTargetThreat", "unitPartsFocusSame", "combatShow", "showInUnits",
		"styleGeneral", "ufStyle", "ufShape", "styleTheme", "ufNameBack" },
	cvars = { CVAR, "threatWarning" },
	files = { "Frames.lua", "GameSettingsPage.lua", "Style/StyleOverrides.lua" },
	gamepad = false,
	needs = "any enemy near that gives a fight of ~12 s (one a bit tougher than you, or a training dummy)",
	putBack = function(extra)
		if extra.yours and ns.threatNumberCVars then
			ns.ApplyCVarSet(ns.threatNumberCVars, false)
			SetCVar(CVAR, extra.yours)
		end
		C_Timer.After(0, function() ns.RefreshUnitStyle() ns.ApplyUnitFrameParts() end)
		return "the frame's parts and look applied again"
	end,
	steps = {
		{ key = "setting", proven = "run q84f1 (2026-12-12, Forever 71346): on and back from off", title = "the row turns the game's setting on, and back", handsOff = true, run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			if not (Tab() and Glow() and ns.DEFAULTS[KEY] ~= nil) then return r:Abort("no threat number on the target frame here") end
			r:Verdict(ns.PageOn("showInUnits"), "the unit frames' page is on")
			r:Set("unitPartsFocusSame", true)
			r:Set("unitPartTargetThreat", true)
			YoursOff(r)
			local yours = Setting()
			r:Verdict(yours == "0", "your own setting off for the test")
			Say(r, "unused")
			r:Verdict(Alpha(Tab()) == 1, "unused: the number is left to the game")
			Row(r, "always")
			Say(r, "Always")
			r:Verdict(Setting() == "1" and Alpha(Tab()) == 1, "Always: the setting is on, the number not hidden")
			Row(r, "combat")
			Settle(r, function() return Alpha(Tab()) == 0 end)
			Say(r, "In combat only, out of a fight")
			r:Verdict(Setting() == "1" and Alpha(Tab()) == 0, "In combat only, no fight: the setting on, the number hidden")
			Row(r, "unused")
			Settle(r, function() return Alpha(Tab()) == 1 end)
			Say(r, "unused again")
			r:Verdict(Setting() == yours and Alpha(Tab()) == 1, "unticked: your own setting back (" .. yours .. ")")
		end },
		{ key = "menu", proven = "run q83c4 (2026-12-12, Forever 71346): both rows shown, covering nothing", title = "the row on its page, and the game setting's line", handsOff = true, run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			Row(r, "always")
			for _, look in ipairs({ { "row:" .. KEY, "the Threat percent row" }, { "cvar:" .. CVAR, "its line on Game Settings" } }) do
				if _G.SettingsPanel:IsShown() then ns.TestKit.CloseSettings() r:Sleep(0.5) end
				local text, page = ns.FindSetting(look[1])
				r:Sleep(3.2) -- (the search looks till the row stays put)
				r:Log(("%s: found %s on %s"):format(look[1], tostring(text), tostring(page)))
				local entry = ns.FindEntryOf(look[1])
				local row = entry and entry.edges and entry.edges.top
				local shown = row and ns.Flag(row:IsVisible())
				r:Verdict(shown, look[2] .. " is on screen")
				if shown then
					local hits = r:Overlaps(row, _G.SettingsPanel)
					r:Verdict(#hits == 0, look[2] .. " covers nothing: " .. (#hits > 0 and table.concat(hits, "; ") or "none"))
				end
				r:Shot(look[2], { behind = _G.SettingsPanel })
			end
			if _G.SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			Row(r, "unused")
		end },
		{ key = "fight", proven = "run q84f1 (2026-12-12, Forever 71346): 7 PASS, alone on the mob", title = "one fight: the number, the glow, the row off and on", run = function(r)
			YoursOff(r)
			local yours = Setting()
			Row(r, "combat")
			-- (The glow: the mob has threat on you. Three seconds more for the number.)
			local since
			r:WaitFor("Target an enemy and START A FIGHT: keep it going till this box changes", { check = function()
				if not (UnitAffectingCombat("player") and UnitExists("target")) then since = nil return false end
				since = since or GetTime()
				return TabShown() or GetTime() - since > 3
			end })
			r:Prompt("Keep fighting, ~10 seconds", nil, nil, nil, true)
			local function Fighting(label)
				if UnitAffectingCombat("player") and UnitExists("target") and not UnitIsDead("target") then return true end
				r:Skip(label .. ": the fight was over already")
				return false
			end
			Settle(r, function() return Alpha(Tab()) == 1 end)
			Say(r, "In combat only, in a fight")
			local has = GameHasNumber(r)
			r:Verdict(Setting() == "1" and Alpha(Tab()) == 1, "In combat only, in a fight: the setting on, the number not hidden by us")
			if has == nil then
				r:Log("the game's threat is secret here: the shot decides")
			else
				r:Verdict(TabShown() == has, has and "the game has a number: it is up" or "the game has no number (0): none is up")
			end
			r:Shot("the number in a fight", { behind = _G.TargetFrame })
			if Fighting("Threat off") then
				r:Set("unitPartTargetThreat", false)
				ns.ApplyUnitFrameParts()
				Settle(r, function() return Alpha(Glow()) == 0 end)
				Say(r, "Threat off")
				r:Verdict(Alpha(Glow()) == 0 and Alpha(Tab()) == 1, "Threat off: the glow goes, the number is let be")
			end
			if Fighting("the row off in a fight") then
				Row(r, "unused")
				r:Sleep(0.8)
				Say(r, "the row off in a fight")
				r:Verdict(Setting() == yours, "the row off in a fight: your own setting back at once")
				r:Verdict(not TabShown(), "and no number is up")
			end
			if Fighting("the row on in a fight") then
				Row(r, "always")
				Settle(r, function() return Alpha(Tab()) == 1 end)
				r:Sleep(0.6) -- (the game looks every half second)
				Say(r, "the row on in a fight")
				r:Verdict(Setting() == "1", "the row on in a fight: the setting on at once")
				if Fighting("the number back") then
					local again = GameHasNumber(r)
					if again ~= nil then r:Verdict(TabShown() == again and Alpha(Tab()) == 1, "and the number as the game has it") end
				end
			end
			r:Set("unitPartTargetThreat", true)
			Row(r, "unused")
			r:WaitFor("Fight part done: finish it as you like", { handsOff = true, check = function()
				return not UnitAffectingCombat("player")
			end })
		end },
		{ key = "looks", proven = "run q83c4 (2026-12-12, Forever 71346): clear of the name, portrait and level in all five shots", title = "where the number sits on each frame shape", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			if not UnitExists("target") then
				r:WaitFor("Target yourself", { check = function() return UnitExists("target") end, buttons = { { kind = "targetself" } } })
			end
			-- (A stand-in over its spot: the game shows the real one only with threat.)
			local mock = CreateFrame("Frame", nil, UIParent)
			mock:SetFrameStrata("HIGH")
			local border = mock:CreateTexture(nil, "ARTWORK")
			border:SetAllPoints()
			border:SetTexture("Interface\\TargetingFrame\\NumericThreatBorder")
			border:SetTexCoord(0, 0.765625, 0, 0.5625)
			local text = mock:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			text:SetPoint("TOP", 0, -4)
			text:SetText("49%")
			r:Set("styleGeneral", true)
			r:Set("ufStyle", true)
			for _, look in ipairs({ { "game", "game" }, { "game", "circle" }, { "game", "square" }, { "slate", "game" }, { "codex", "codex" } }) do
				r:Set("styleTheme", look[1])
				r:Set("ufShape", look[2])
				ns.RefreshUnitStyle()
				r:Sleep(1)
				local label = ("theme %s, shape %s"):format(look[1], look[2])
				local ok, left, bottom, width, height = pcall(Tab().GetScaledRect, Tab())
				left, bottom, width, height = Plain(left), Plain(bottom), Plain(width), Plain(height)
				if ok and left and width then
					local scale = UIParent:GetEffectiveScale()
					mock:ClearAllPoints()
					mock:SetSize(width / scale, height / scale)
					mock:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left / scale, bottom / scale)
					mock:Show()
					local main = _G.TargetFrame.TargetFrameContent.TargetFrameContentMain
					r:Probe("number " .. label, Tab().GetScaledRect, Tab())
					r:Probe("name " .. label, main.Name.GetScaledRect, main.Name)
					r:Shot(label, { behind = _G.TargetFrame })
				else
					r:Fail(label .. ": the number's spot has no rect")
				end
			end
			mock:Hide()
			r:Log("judged by the shots: the number clear of the name, the portrait and the level on each")
		end },
	},
})
