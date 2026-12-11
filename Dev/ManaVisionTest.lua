-- /cine debug manavision: Vitals Vision's low mana (Atmosphere/ManaVision.lua).
-- One real action: cast any spell that costs mana. Steps:
--   1 pages   the Vitals Vision page's Health and Mana tabs, the Mana tab off
--             then on, and the Style page's Mana tab: each opened, its
--             controls clear of the rest (r:Overlaps), a shot behind the panel
--   2 test    the page's Test: the screen drains on its own (plain alpha),
--             then clears
--   3 real    Starts at 99%, so one spell shows it: the game's alpha from your
--             real (secret on Forever) mana through the curve, no error
--   4 breath  probe for a breath vision: the game's breath timer read while
--             you dive and come up (its own real action; queue it alone)
-- Breath Vision (Atmosphere/BreathVision.lua), its own steps:
--   5 breathpages  the Vision page's Breath tab and the Style page's: each
--             opened, controls clear, a shot behind the panel
--   6 breathtest   the page's Test: the edges close in on their own, the
--             water drawn, then clear
--   7 dive    the defaults (Starts 70%, Full 10%): dive and stay under
--             about 50 s: the bar hidden, a shot at the hint (60% left),
--             closing in (35%) and urgent (12%); come up and the bar is back
--             (one real action: dive, come up)
-- Settings put back at the end. Into CinematicDB.manaVisionTestLog. Dev copy only.
local _, ns = ...

local function Tab() return ns.VITALS_MANA_TAB end
local BREATH_TAB = "tabOn:VitalsVision:breath"
local stopBreathProbe -- (the breath step's watcher and ticker, stopped by putBack too)

-- A page's canvas, opened, and the section (tab body) a control sits in.
local function Open(r, page)
	if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
	ns.OpenOptions(page)
	r:Sleep(0.8)
end
local function SectionOf(control)
	local frame = control
	for _ = 1, 8 do
		if not frame then return nil end
		if frame.openSection then return frame end
		frame = frame:GetParent()
	end
end
local function ShowSection(r, control)
	local section = SectionOf(control)
	if section then
		section.openSection()
		r:Sleep(0.4)
	end
	return section
end
-- (Against the page's canvas: a tab's body is a 1x1 anchor, so its parent
-- made run 1 say "past the edge by 263 px".)
local function CheckClear(r, label, control, page)
	if not (control and control:IsVisible()) then
		r:Fail(label .. ": not shown on the page")
		return
	end
	local canvas = ns.settingsCanvases and ns.settingsCanvases[page]
	local hits = r:Overlaps(control, canvas or SettingsPanel)
	r:Verdict(#hits == 0, label .. " overlaps nothing: " .. (#hits > 0 and table.concat(hits, ", ") or "clear"))
end

local function LogState(r, label)
	local s = ns.ManaVisionState()
	r:Fields(label, {
		shown = function() return s.shown end, mode = function() return s.mode end,
		alpha = function() return s.alpha end, on = function() return s.on end,
		hasMana = function() return s.hasMana end, curve = function() return s.curve end,
		manaSecret = function() return s.manaSecret end, maxSecret = function() return s.maxSecret end,
		strength = function() return s.strength end, edgeAlpha = function() return s.edgeAlpha end,
		error = function() return s.error end, level = function() return s.level end,
	})
	return s
end

-- A page scrolled so a control sits near its top (run 1's shot had the
-- Style tab's preview below the fold).
local function ScrollTo(r, page, control)
	local canvas = ns.settingsCanvases and ns.settingsCanvases[page]
	local scroll = canvas and canvas.scroll
	local child = scroll and scroll.GetScrollChild and scroll:GetScrollChild()
	if child and child.GetTop and child:GetTop() and control:GetTop() then
		local range = tonumber(scroll:GetVerticalScrollRange()) or 0
		local at = math.max(0, math.min(range, child:GetTop() - control:GetTop() - 120))
		scroll:SetVerticalScroll(at)
		r:Log(("scrolled to %.0f of %.0f"):format(at, range))
		r:Sleep(0.3)
	end
end

ns.TestKit.Define({
	name = "manavision",
	key = "manaVisionTest",
	title = "Vitals Vision: low mana",
	about = "the screen draining as your mana runs out: the pages' tabs, the Test, and your real mana through the curve",
	needs = "A character that uses mana",
	settings = { "lowHealth", "tabOn:VitalsVision:mana", "tabOn:VitalsVision:health", "tabOn:Vitals:mana",
		"lowManaAlways", "lowManaVisionStart", "lowManaVisionFull", "lowManaVisionStrength", "lowManaVisionEdges",
		BREATH_TAB, "tabOn:Vitals:breath", "lowBreathAlways", "lowBreathStart", "lowBreathFull", "lowBreathHideBar",
		"lowBreathWater", "lowBreathEdges", "lowBreathPulse" },
	context = function()
		local max = UnitPowerMax("player", 0)
		return ("mana max %s, power type %s, curve API %s, ManaVision loaded %s"):format(
			tostring(issecretvalue and issecretvalue(max) and "secret" or max), tostring((UnitPowerType("player"))),
			tostring(C_CurveUtil and C_CurveUtil.CreateCurve and UnitPowerPercent and true or false),
			tostring(ns.ManaVisionState ~= nil))
	end,
	putBack = function()
		if ns.StopManaVisionTest then ns.StopManaVisionTest() end
		if ns.StopBreathVisionTest then ns.StopBreathVisionTest() end
		if stopBreathProbe then stopBreathProbe() end
		if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		return "mana test stopped, settings closed"
	end,
	steps = {
		{ key = "pages", title = "the Health and Mana tabs, and Style's Mana tab", run = function(r)
			if not ns.ManaVisionState then
				r:Fail("Visions isn't loaded (left out on the Profiles page?): nothing to test")
				return
			end
			r:Set("lowHealth", true)
			r:Set("tabOn:VitalsVision:health", true)
			r:Set(Tab(), true)
			if not r:Proven("manavision run 1 (q422e, Forever): Vision tab's Health and Mana tabs, Test button clear, greyed off, shots") then
				r:Set(Tab(), false)
				Open(r, "Vitals Vision")
				local button = ns.manaVisionTestButton
				local section = ShowSection(r, button)
				r:Verdict(section ~= nil, "the Test button is on a tab of its own")
				CheckClear(r, "Mana tab's Test button", button, "Vitals Vision")
				r:Shot("Vitals Vision, Mana tab off (greyed)", { behind = SettingsPanel })
				r:Set(Tab(), true)
				if ns.RefreshOptions then ns.RefreshOptions() end
				r:Sleep(0.4)
				r:Shot("Vitals Vision, Mana tab on", { behind = SettingsPanel })
			end
			Open(r, "Vitals Style")
			local preview = ns.manaVisionPreview
			ShowSection(r, preview)
			ScrollTo(r, "Vitals Style", preview)
			CheckClear(r, "Style's Mana preview", preview, "Vitals Style")
			r:Shot("Vitals Style, Mana tab: look and its preview", { behind = SettingsPanel })
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
		{ key = "test", title = "the page's Test", run = function(r)
			if not ns.TestManaVision then r:Skip("not loaded") return end
			ns.TestManaVision()
			r:Sleep(5)
			local s = LogState(r, "test, 5 s in")
			r:Verdict(s.shown and s.mode == "test", "the test shows it: " .. tostring(s.mode))
			r:Verdict(type(s.level) == "number" and s.level > 0.3, "drained part way or more: " .. tostring(s.level))
			r:Shot("the test: mana near empty, the screen drained")
			-- Run 1: the overlay's GetAlpha read secret in the test's plain
			-- mode. Settled here on a fresh frame: a secret SetAlpha, then a
			-- plain one, then GetAlpha.
			if not r:Proven("manavision run 2 (q3a4b): GetAlpha stays secret after a curve SetAlpha (rule forever.alpha.secret-sticks)") then
				local probe = CreateFrame("Frame")
				local curve = ns.ManaVisionCurve and ns.ManaVisionCurve()
				r:Probe("fresh frame GetAlpha", function() return probe:GetAlpha() end)
				if curve then
					pcall(function() probe:SetAlpha(UnitPowerPercent("player", 0, false, curve)) end)
					r:Probe({ label = "after a curve SetAlpha", rule = "forever.alpha.secret-sticks" },
						function() return probe:GetAlpha() end)
					probe:SetAlpha(0.5)
					r:Probe("then SetAlpha(0.5)", function() return probe:GetAlpha() end)
				end
			end
			r:Sleep(6)
			LogState(r, "test, after")
			r:Verdict(ns.ManaVisionTestLeft() == nil, "the test ended")
		end },
		{ key = "real", title = "your real mana through the curve", run = function(r)
			if not ns.ManaVisionHasMana or not ns.ManaVisionHasMana() then
				r:Skip("this character doesn't use mana")
				return
			end
			r:Set("lowHealth", true)
			r:Set(Tab(), true)
			r:Set("lowManaAlways", true)
			r:Set("lowManaVisionStart", 0.99)
			-- (Full 90%: one spell shows it plainly. Run 2's Full 0 left one
			-- spell at about 1% drained: right, but nothing to see in the shot.)
			r:Set("lowManaVisionFull", 0.9)
			if ns.RefreshManaVision then ns.RefreshManaVision() end
			r:Sleep(0.5)
			LogState(r, "before the spell")
			r:WaitFor("Cast any spell that costs mana", {
				events = { "UNIT_POWER_UPDATE" },
				filter = function(_, unit) return unit == "player" end,
			})
			r:Sleep(1)
			local s = LogState(r, "after the spell")
			r:Verdict(s.shown and s.mode == "game", "shown on your mana: " .. tostring(s.mode))
			r:Verdict(s.curve, "the curve API is there")
			r:Verdict(s.error == nil, "the game took the curve's alpha: " .. tostring(s.error))
			r:Shot("your mana, a spell down: clearly drained (Starts 99%, Full 90%)")
		end },
		-- Probe for a breath vision (Tools/features/requests.md, 2026-12-11):
		-- the game's breath timer as an addon reads it, before any of it is
		-- built. Every MIRROR_TIMER_* event with its payload (secret or not),
		-- GetMirrorTimerInfo / GetMirrorTimerProgress twice a second while one
		-- runs, under water or not, and the game's bar frame: found, and
		-- whether a plain SetAlpha(0) on it holds with no error (the stand-in
		-- for hiding it while the edge shows). One real action: dive, come up.
		{ key = "breath", title = "probe: the game's breath timer, read while you dive", run = function(r)
			local function Plain(v)
				if issecretvalue and issecretvalue(v) then return "SECRET" end
				return tostring(v)
			end
			local function BreathFrame()
				local box = _G.MirrorTimerContainer
				if box and box.GetActiveTimer then
					local ok, f = pcall(box.GetActiveTimer, box, "BREATH")
					if ok and f then return f, "MirrorTimerContainer:GetActiveTimer" end
				end
				for i = 1, 3 do
					local f = _G["MirrorTimer" .. i]
					if f and f.timer == "BREATH" then return f, "MirrorTimer" .. i end
				end
			end
			local function Sample(label)
				local parts = {}
				for i = 1, 3 do
					local ok, name, value, max, scale, paused, text, spell = pcall(GetMirrorTimerInfo, i)
					if ok and name and name ~= "UNKNOWN" then
						parts[#parts + 1] = ("%d=%s v%s max%s scale%s paused%s label%s spell%s"):format(i, Plain(name),
							Plain(value), Plain(max), Plain(scale), Plain(paused), Plain(text), Plain(spell))
					elseif not ok then
						parts[#parts + 1] = ("%d=ERR %s"):format(i, tostring(name))
					end
				end
				local okP, progress = pcall(GetMirrorTimerProgress, "BREATH")
				local f, how = BreathFrame()
				r:Log(("breath %s: t=%.2f info[%s] progress=%s submerged=%s swimming=%s fight=%s frame=%s shown=%s alpha=%s"):format(
					label, GetTime(), table.concat(parts, "; "), okP and Plain(progress) or ("ERR " .. tostring(progress)),
					Plain(IsSubmerged and IsSubmerged()), Plain(IsSwimming()), tostring(InCombatLockdown()),
					tostring(how), f and Plain(f:IsShown()) or "-", f and Plain(f:GetAlpha()) or "-"))
			end
			local watcher = CreateFrame("Frame")
			for _, e in ipairs({ "MIRROR_TIMER_START", "MIRROR_TIMER_STOP", "MIRROR_TIMER_PAUSE" }) do watcher:RegisterEvent(e) end
			watcher:SetScript("OnEvent", function(_, event, ...)
				local args = {}
				for i = 1, select("#", ...) do args[#args + 1] = Plain((select(i, ...))) end
				r:Log(("breath event %s t=%.2f: %s"):format(event, GetTime(), table.concat(args, ", ")))
			end)
			local ticker = C_Timer.NewTicker(0.5, function() Sample("tick") end)
			local function Done()
				watcher:UnregisterAllEvents()
				ticker:Cancel()
				stopBreathProbe = nil
			end
			stopBreathProbe = Done
			Sample("before")
			local how = r:WaitFor("Dive under water and stay under for about 10 seconds", {
				events = { "MIRROR_TIMER_START" },
				filter = function(_, name) return name == "BREATH" end,
				buttons = { "No water near me" },
			})
			if how == "button" then
				Done()
				r:Skip("you said no water near you")
				return
			end
			r:Sleep(3)
			local f, where = BreathFrame()
			r:Verdict(f ~= nil, "the game's breath bar found: " .. tostring(where))
			r:Shot("under water: the game's breath bar as it is")
			if f then
				local ok, err = pcall(f.SetAlpha, f, 0)
				Sample("after SetAlpha(0)")
				r:Verdict(ok, "SetAlpha(0) on the breath bar took: " .. tostring(err))
				r:Sleep(2)
				Sample("2 s later")
				r:Verdict(not (issecretvalue and issecretvalue(f:GetAlpha())) and f:GetAlpha() < 0.05,
					"the bar stays hidden: alpha " .. Plain(f:GetAlpha()))
				pcall(f.SetAlpha, f, 1)
			end
			local okP, progress = pcall(GetMirrorTimerProgress, "BREATH")
			r:Verdict(okP and type(progress) == "number" and not (issecretvalue and issecretvalue(progress)),
				"GetMirrorTimerProgress reads plain under water: " .. (okP and Plain(progress) or tostring(progress)))
			r:WaitFor("Come up for air and wait till the breath bar fills and goes", {
				events = { "MIRROR_TIMER_STOP" },
				filter = function(_, name) return name == "BREATH" end,
				buttons = { "It's gone" },
			})
			Sample("after")
			Done()
			local back = BreathFrame()
			r:Verdict(not back or back:GetAlpha() > 0.95, "the bar's alpha put back")
		end },
		{ key = "breathpages", title = "Breath Vision: the Breath tabs", run = function(r)
			if not ns.BreathVisionState then r:Fail("Breath Vision isn't loaded (a game restart: a new file)") return end
			r:Set("lowHealth", true)
			r:Set(BREATH_TAB, true)
			Open(r, "Vitals Vision")
			local button = ns.breathVisionTestButton
			local section = ShowSection(r, button)
			r:Verdict(section ~= nil, "the Breath Test button is on a tab of its own")
			CheckClear(r, "Breath tab's Test button", button, "Vitals Vision")
			r:Shot("Vitals Vision, Breath tab", { behind = SettingsPanel })
			Open(r, "Vitals Style")
			local preview = ns.breathVisionPreview
			ShowSection(r, preview)
			ScrollTo(r, "Vitals Style", preview)
			CheckClear(r, "Style's Breath preview", preview, "Vitals Style")
			r:Sleep(1) -- (the preview's water moving)
			r:Shot("Vitals Style, Breath tab: look and its preview", { behind = SettingsPanel })
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
		{ key = "breathtest", title = "Breath Vision: the page's Test", run = function(r)
			if not ns.TestBreathVision then r:Skip("not loaded") return end
			ns.TestBreathVision()
			local function Log(label)
				local s = ns.BreathVisionState()
				r:Log(("%s: shown %s mode %s level %s reach %s urgent %s dark %s water %s"):format(label, tostring(s.shown),
					tostring(s.mode), tostring(s.level), tostring(s.edgeReach), tostring(s.urgent), tostring(s.dark),
					tostring(s.water)))
				return s
			end
			-- (Timed by the test's own clock: fixed sleeps drifted past its end
			-- with the shots between, and run qef97's urgent verdict read a
			-- finished test's numbers.)
			local total = ns.BreathVisionTestLeft() or 14
			local function At(seconds)
				for _ = 1, 200 do
					local left = ns.BreathVisionTestLeft()
					if not left or total - left >= seconds then return end
					r:Sleep(0.1)
				end
			end
			At(3)
			local hint = Log("test, 3 s in (the hint)")
			r:Shot("the test, 3 s in: a thin rim creeping in")
			At(6)
			local s = Log("test, 6 s in (closing in)")
			r:Verdict(s.shown and s.mode == "test", "the test shows it: " .. tostring(s.mode))
			r:Verdict(type(s.level) == "number" and s.level > 0.3, "closed in part way or more: " .. tostring(s.level))
			r:Verdict(s.water, "the water art drawn (effect 234)")
			r:Verdict((s.edgeReach or 0) > (hint.edgeReach or 0), "the edges crept further in: " .. tostring(hint.edgeReach)
				.. " to " .. tostring(s.edgeReach))
			r:Shot("the test, 6 s in: edges and water closing in")
			At(10.5)
			s = Log("test, 10.5 s in (urgent)")
			r:Verdict(s.shown and s.mode == "test" and (s.urgent or 0) > 0.3 and (s.dark or 0) > 0.1,
				"urgent, still shown: beating, the screen darkening: "
				.. tostring(s.urgent) .. ", dark " .. tostring(s.dark))
			r:Shot("the test, near no breath: urgent, darkening")
			At(total + 0.5)
			r:Verdict(ns.BreathVisionTestLeft() == nil and not ns.BreathVisionState().shown, "the test ended, cleared")
		end },
		{ key = "dive", title = "Breath Vision: a real dive, all three stages", run = function(r)
			if not ns.BreathVisionState then r:Fail("Breath Vision isn't loaded (a game restart: a new file)") return end
			r:Set("lowHealth", true)
			r:Set(BREATH_TAB, true)
			r:Set("lowBreathAlways", true)
			r:Set("lowBreathHideBar", true)
			r:Set("lowBreathWater", true)
			r:Set("lowBreathPulse", true)
			-- (Every one at its default: the stages as a player sees them. Run
			-- qf3fa dived with the first build's Reach 30% and Strength out of
			-- combat 70% kept in the saved settings, the look half as strong.)
			for _, key in ipairs({ "lowBreathStart", "lowBreathFull", "lowBreathCalm", "lowBreathStrength",
				"lowBreathReach", "lowBreathLook", "lowBreathEdges" }) do
				r:Set(key, ns.DEFAULTS[key])
			end
			r:Set("tabOn:Vitals:breath", true)
			if ns.RefreshBreathVision then ns.RefreshBreathVision() end
			r:Log("the look in use: strength " .. tostring(ns.db.lowBreathStrength) .. " x calm "
				.. tostring(ns.db.lowBreathCalm) .. ", reach " .. tostring(ns.db.lowBreathReach)
				.. " (defaults " .. tostring(ns.DEFAULTS.lowBreathStrength) .. ", " .. tostring(ns.DEFAULTS.lowBreathCalm)
				.. ", " .. tostring(ns.DEFAULTS.lowBreathReach) .. ")")
			local how = r:WaitFor("Dive and stay under till the test says to come up (about 50 seconds)", {
				events = { "MIRROR_TIMER_START" },
				filter = function(_, name) return name == "BREATH" end,
				buttons = { "No water near me" },
			})
			if how == "button" then
				r:Skip("you said no water near you")
				return
			end
			local function Log(label)
				local s = ns.BreathVisionState()
				local barAlpha = s.bar and s.bar:GetAlpha()
				r:Log(("%s: shown %s mode %s level %s left %s max %s reach %s urgent %s dark %s water %s barHidden %s bar alpha %s")
					:format(label, tostring(s.shown), tostring(s.mode), tostring(s.level), tostring(s.left), tostring(s.max),
					tostring(s.edgeReach), tostring(s.urgent), tostring(s.dark), tostring(s.water), tostring(s.barHidden),
					tostring(barAlpha)))
				return s, barAlpha
			end
			-- (Waits till this share of breath is left, by the game's own numbers.)
			local function Until(share, most)
				for _ = 1, most * 2 do
					local s = ns.BreathVisionState()
					if not s.timer or (s.left and s.max and s.left / s.max <= share) then return s.timer end
					r:Sleep(0.5)
				end
				return true
			end
			r:Sleep(2)
			local s, barAlpha = Log("under 2 s")
			r:Verdict(s.timer and s.max and s.max > 0, "the timer kept: max " .. tostring(s.max))
			r:Verdict(not s.shown, "full breath: nothing shown yet")
			r:Verdict(s.bar ~= nil and barAlpha == 0, "the game's breath bar hidden: " .. tostring(barAlpha))
			if not Until(0.6, 40) then r:Fail("you came up early") return end
			local hint = Log("60% left (the hint)")
			r:Verdict(hint.shown and hint.level > 0 and hint.level < 0.4, "a hint: shown, faint: " .. tostring(hint.level))
			r:Shot("dive, 60% breath left: the hint")
			if not Until(0.35, 20) then r:Fail("you came up early") return end
			s = Log("35% left (closing in)")
			r:Verdict(s.level > hint.level and (s.edgeReach or 0) > (hint.edgeReach or 0),
				"closing in: further than the hint: " .. tostring(hint.edgeReach) .. " to " .. tostring(s.edgeReach))
			r:Verdict(s.water, "the water art drawn")
			r:Shot("dive, 35% breath left: closing in")
			if not Until(0.12, 20) then r:Fail("you came up early") return end
			s = Log("12% left (urgent)")
			r:Verdict(s.shown and s.urgent > 0.3 and s.dark > 0.1, "urgent, still shown: beating, the screen darkening: " .. tostring(s.urgent)
				.. ", dark " .. tostring(s.dark))
			r:Shot("dive, 12% breath left: urgent")
			r:WaitFor("Come up for air NOW and wait till the breath fills (the test goes on by itself)", {
				events = { "MIRROR_TIMER_STOP" },
				filter = function(_, name) return name == "BREATH" end,
				buttons = { "It's full" },
			})
			r:Sleep(0.5)
			s = ns.BreathVisionState()
			r:Verdict(not s.shown and not s.barHidden, "up: cleared, the bar no longer ours to hide")
			local bar = s.bar
			r:Verdict(not bar or bar:GetAlpha() > 0.95, "the bar's alpha put back")
		end },
	},
})
