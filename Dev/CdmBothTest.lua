-- /cine debug cdmboth: the probe for the Cooldown Manager's "Both" looks (a
-- spell with a cooldown and a DoT: the DoT on the game's swipe, the cooldown
-- in pips, a ring, a bar or a number; ledger Tools/tests/cdm-both.md). In a
-- fight the cooldown's time left is secret, so each way to draw it from the
-- game's duration object (C_Spell.GetSpellCooldownDuration) is tried at once,
-- on a stand-in icon above your character:
--   A  row pips: 8 squares, each one's alpha from a step curve
--      (EvaluateRemainingPercent: the game compares, not us)
--   B  ring pips: the drain ring (UI/CooldownRing.lua) fed GetRemainingPercent
--   C  a StatusBar on SetTimerDuration (the game drains it by itself)
--   D  the seconds: SetFormattedText of GetRemainingDuration
--   E  the DoT's time apart from the game's swipe, from the times the game's
--      icon keeps (GetAuraDuration errors in fights, run 1): E1 our own
--      Cooldown frame's numbers, E2 a bar from the aura's start to its end,
--      E3 a copy of the game's countdown text on that icon
-- Steps:
--   1 find   a DoT in your bars, the shortest 8 s+ cooldown in your spellbook
--            (never an item: run 1 took Healthstone)
--   2 fight  you cast the cooldown out of a fight, then pull a mob and put the
--            DoT on it (both seen by the test, no clicks); every way drawn
--            for 6 s, errors counted per way, two shots
--   3 after  the fight over, the cooldown still running: the same reads
--            plain, so the percent's scale (0-1 or 0-100) is known; a shot
--   (steps 2-3 proven by run 3: left out of plain runs)
-- The built feature (UI/CooldownBoth.lua):
--   4 page   Style > Cooldown Manager's Cooldown + DoT tab: its preview in
--            each look (shots), what it overlaps, the tab off (defaults),
--            the page off; hands off
--   5 built  in a fight, each of the five looks on the DoT's real icon (it's
--            given the cooldown spell's time: no spell of yours has both),
--            drawn with no errors, a shot each
-- Into CinematicDB.cdmBothTestLog. Dev copy only.
local _, ns = ...

local PIPS = 8
local RUN_FOR = 6 -- seconds drawn in the fight

local function Secret(v) return issecretvalue and issecretvalue(v) or false end
local function SpellName(id)
	local ok, name = pcall(C_Spell.GetSpellName, id)
	return ok and type(name) == "string" and not Secret(name) and name or ("spell " .. tostring(id))
end
local function Base(id)
	local ok, base = pcall(GetSpellBaseCooldown, id)
	return ok and type(base) == "number" and not Secret(base) and base or nil
end

local state -- { cd, dot, dotIcon, stand, errs, lastErr, ticks, ms }

-- (The Cooldown + DoT folder tab's saved switch, UI/CooldownBoth.lua.)
local function TAB_KEY() return ("tabOn:%s:%d"):format(ns.CDM_STYLE_TABS, ns.CDM_STYLE_BOTH_TAB or 3) end

-- A DoT (no cooldown of its own) from the Essential or Utility bar, and a
-- spell with a cooldown (8 s or more) from your spellbook: the shortest, so
-- it comes back soon. Never an item from the bars (run 1 took Healthstone,
-- which costs one: the user, 2026-11-25). The duration object works on any
-- spell, not only the bars'.
local function Find()
	local cd, cdBase, dot, dotIcon, all, book = nil, math.huge, nil, nil, {}, {}
	ns.EachCooldownIcon(function(icon, id, bar)
		if bar ~= "EssentialCooldownViewer" and bar ~= "UtilityCooldownViewer" then return end
		if Secret(id) then return end
		local base = Base(id)
		all[#all + 1] = ("%s %d (%s ms)"):format(SpellName(id), id, tostring(base))
		if base == 0 and not dot then dot, dotIcon = id, icon end
	end, true)
	pcall(function()
		local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
		for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
			local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
			for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
				local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
				local id = item and not item.isPassive and item.spellID
				local base = id and Base(id)
				if base and base >= 8000 then
					book[#book + 1] = ("%s %d (%d ms)"):format(SpellName(id), id, base)
					if base < cdBase then cd, cdBase = id, base end
				end
			end
		end
	end)
	return cd, dot, dotIcon, all, book
end

-- A step curve: 0 below the threshold, 1 from it on (percent 0-1).
local function StepCurve(threshold)
	local curve = C_CurveUtil.CreateCurve()
	curve:SetType(Enum.LuaCurveType.Step)
	curve:AddPoint(0, 0)
	curve:AddPoint(threshold, 1)
	curve:AddPoint(1, 1)
	return curve
end

local function Label(parent, text, point, rel, relPoint, x, y)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	fs:SetPoint(point, rel, relPoint, x, y)
	fs:SetText(text)
	return fs
end

-- The stand-ins, once.
local function Stand()
	if state.stand then state.stand.frame:Show() return state.stand end
	local s = {}
	local f = CreateFrame("Frame", nil, UIParent)
	f:SetSize(300, 190)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 170)
	f:SetFrameStrata("HIGH")
	s.frame = f
	-- The cooldown's icon: ring pips (B) and the seconds (D) on it.
	local icon = CreateFrame("Frame", nil, f)
	icon:SetSize(56, 56)
	icon:SetPoint("TOPLEFT", f, "TOPLEFT", 40, -26)
	icon.Icon = icon:CreateTexture(nil, "ARTWORK")
	icon.Icon:SetAllPoints(icon)
	icon.Icon:SetTexture(C_Spell.GetSpellTexture(state.cd) or 134400)
	s.icon = icon
	Label(f, "B ring / D seconds", "BOTTOM", icon, "TOP", 0, 10)
	s.secs = icon:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
	s.secs:SetPoint("CENTER", icon, "CENTER", 0, 0)
	-- A: a row of square pips under it.
	s.pips, s.curves = {}, {}
	for i = 1, PIPS do
		local p = f:CreateTexture(nil, "OVERLAY")
		p:SetColorTexture(0.94, 0.62, 0.15, 1)
		p:SetSize(6, 6)
		p:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", (i - 1) * 7, -14)
		s.pips[i] = p
		local back = f:CreateTexture(nil, "ARTWORK")
		back:SetColorTexture(0.2, 0.2, 0.2, 0.8)
		back:SetAllPoints(p)
		s.curves[i] = StepCurve((i - 1) / PIPS + 0.0001)
	end
	Label(f, "A row pips", "LEFT", s.pips[PIPS], "RIGHT", 8, 0)
	-- C: a timer bar.
	local bar = CreateFrame("StatusBar", nil, f)
	bar:SetSize(56, 6)
	bar:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -28)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetStatusBarColor(0.94, 0.62, 0.15)
	local barBack = bar:CreateTexture(nil, "BACKGROUND")
	barBack:SetAllPoints(bar)
	barBack:SetColorTexture(0.2, 0.2, 0.2, 0.8)
	s.bar = bar
	Label(f, "C timer bar", "LEFT", bar, "RIGHT", 8, 0)
	-- E: the DoT's icon copy: its time as a number and a bar.
	local dot = CreateFrame("Frame", nil, f)
	dot:SetSize(56, 56)
	dot:SetPoint("TOPRIGHT", f, "TOPRIGHT", -40, -26)
	local art = dot:CreateTexture(nil, "ARTWORK")
	art:SetAllPoints(dot)
	art:SetTexture(state.dot and C_Spell.GetSpellTexture(state.dot) or 134400)
	Label(f, "E1 timer / E3 copy", "BOTTOM", dot, "TOP", 0, 10)
	-- E1: our own Cooldown frame on the game's icon's times (secret), numbers
	-- only, no swipe: the DoT's seconds for the corner-number look.
	local timer = CreateFrame("Cooldown", nil, dot, "CooldownFrameTemplate")
	timer:SetAllPoints(dot)
	timer:SetDrawSwipe(false)
	timer:SetDrawEdge(false)
	timer:SetHideCountdownNumbers(false)
	s.dotTimer = timer
	s.dotCopy = dot:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	s.dotCopy:SetPoint("BOTTOM", dot, "BOTTOM", 0, 4)
	s.dotCopy:SetTextColor(0.7, 0.9, 1)
	-- E2: a bar from the aura's start to its end (both secret), set to now:
	-- the dark fill is the time gone, the purple left the time left.
	local dotBar = CreateFrame("StatusBar", nil, f)
	dotBar:SetSize(56, 6)
	dotBar:SetPoint("TOPLEFT", dot, "BOTTOMLEFT", 0, -14)
	dotBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	dotBar:SetStatusBarColor(0.12, 0.12, 0.14)
	dotBar:SetReverseFill(true)
	local dotBack = dotBar:CreateTexture(nil, "BACKGROUND")
	dotBack:SetAllPoints(dotBar)
	dotBack:SetColorTexture(0.5, 0.47, 0.87, 1)
	dotBar:SetMinMaxValues(0, 1)
	dotBar:SetValue(1)
	s.dotBar = dotBar
	Label(f, "E2 DoT bar", "LEFT", dotBar, "RIGHT", 8, 0)
	state.stand = s
	return s
end

local function Err(way, err)
	state.errs[way] = (state.errs[way] or 0) + 1
	state.lastErr[way] = tostring(err)
end
local function Try(way, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then Err(way, err) end
	return ok
end

-- One pass: every way drawn from the objects of now.
local timerSet = {}
local function Draw()
	local s, t0 = state.stand, debugprofilestop()
	state.ticks = state.ticks + 1
	local okDur, dur = pcall(C_Spell.GetSpellCooldownDuration, state.cd, true)
	if not okDur then Err("get", dur) dur = nil end
	if dur then
		Try("A", function()
			for i, p in ipairs(s.pips) do p:SetAlpha(dur:EvaluateRemainingPercent(s.curves[i])) end
		end)
		Try("B", function()
			local look = setmetatable({ cdmRingStyle = "pips" }, { __index = ns.CooldownRingLook() })
			local ring = ns.CooldownRingDraw(s.icon, look, 1, dur:GetRemainingPercent())
			ring.text:Hide() -- (its own amount, the raw percent, sat over D: run 2's shot)
		end)
		-- (C: set once per object; the game drains it.)
		if timerSet.C ~= dur then
			if Try("C", s.bar.SetTimerDuration, s.bar, dur, 0, 1) then timerSet.C = dur end
		end
		Try("D", function() s.secs:SetFormattedText("%.0f", dur:GetRemainingDuration()) end)
	else
		state.noDur = (state.noDur or 0) + 1
	end
	local icon = state.dotIcon
	if icon and type(icon.auraInstanceID) ~= "nil" then
		local unit = "target"
		if type(icon.GetAuraDataUnit) == "function" then
			local okU, u = pcall(icon.GetAuraDataUnit, icon)
			if okU and type(u) == "string" and not Secret(u) then unit = u end
		end
		state.dotUnit = unit
		-- (GetAuraDuration on the icon's aura errors in fights: "Auras cannot
		-- be accessed when secret while tainted", run 1. The game's own icon
		-- keeps the times: CooldownViewer.lua's cooldownStartTime /
		-- cooldownDuration, and auraDataCached.expirationTime.)
		local start, length = icon.cooldownStartTime, icon.cooldownDuration
		local cached = icon.auraDataCached
		local finish = type(cached) == "table" and cached.expirationTime or nil
		if type(start) == "nil" or type(length) == "nil" then
			state.noAura = (state.noAura or 0) + 1
		else
			-- (Set again only when the aura changes: a refresh.)
			if timerSet.E1 ~= icon.auraInstanceID then
				if Try("E1 timer", s.dotTimer.SetCooldown, s.dotTimer, start, length) then
					timerSet.E1 = icon.auraInstanceID
				end
			end
			if type(finish) ~= "nil" then
				Try("E2 bar", function()
					s.dotBar:SetMinMaxValues(start, finish)
					s.dotBar:SetValue(GetTime())
				end)
			else
				Err("E2 bar", "no expirationTime on the icon's auraDataCached")
			end
		end
		Try("E3 copy", function()
			local fs = icon.Cooldown:GetCountdownFontString()
			state.copyShown = fs:IsShown()
			s.dotCopy:SetText(fs:GetText())
		end)
	end
	state.ms = state.ms + (debugprofilestop() - t0)
end

local driver = CreateFrame("Frame")
driver:Hide()
local since = 0
driver:SetScript("OnUpdate", function(_, elapsed)
	since = since + elapsed
	if since < 0.1 then return end
	since = 0
	if state and state.stand then Draw() end
end)

local function Start()
	state.errs, state.lastErr, state.ticks, state.ms = {}, {}, 0, 0
	state.noDur, state.noAura = 0, 0
	Stand()
	driver:Show()
end
local function Report(r, label)
	driver:Hide()
	local ways = { "get", "A", "B", "C", "D", "E1 timer", "E2 bar", "E3 copy" }
	local parts = {}
	for _, way in ipairs(ways) do
		parts[#parts + 1] = ("%s %d"):format(way, state.errs[way] or 0)
	end
	r:Log(("%s: %d passes, %.3f ms each; no cooldown object %d, DoT times nil %d, DoT unit %s, game's DoT text " ..
		"shown %s, CVar countdownForCooldowns %s; errors: %s"):format(
		label, state.ticks, state.ticks > 0 and state.ms / state.ticks or 0, state.noDur, state.noAura,
		tostring(state.dotUnit), Secret(state.copyShown) and "secret" or tostring(state.copyShown),
		tostring(GetCVar("countdownForCooldowns")), table.concat(parts, ", ")))
	for way, err in pairs(state.lastErr) do r:Log(("  %s last error: %s"):format(way, err)) end
	for _, way in ipairs({ "A", "B", "C", "D" }) do
		r:Verdict(state.ticks > 0 and (state.errs[way] or 0) == 0 and state.noDur < state.ticks,
			("%s way %s: drawn with no errors (look at the shot for whether it moves)"):format(label, way))
	end
	if state.dotIcon and label == "fight" then
		-- (E1, our own Cooldown frame, refuses secret times: answered NO in
		-- run 3, rule forever.cdm.dot-time-from-icon-fields. Logged, not a
		-- verdict: the full run q686c counted it as a FAIL.)
		r:Log(("%s E1 timer: errors %d (expected: it refuses secret times)"):format(label,
			state.errs["E1 timer"] or 0))
		for _, way in ipairs({ "E2 bar", "E3 copy" }) do
			r:Verdict(state.ticks > state.noAura and (state.errs[way] or 0) == 0,
				("%s %s: the DoT's time drawn with no errors (shot: does it count down?)"):format(label, way))
		end
	end
end

-- The duration object's reads, each on its own line.
local function Reads(r, label)
	local ok, dur = pcall(C_Spell.GetSpellCooldownDuration, state.cd, true)
	r:Log(("%s: GetSpellCooldownDuration ok %s type %s secret %s"):format(label, tostring(ok), type(dur),
		tostring(Secret(dur))))
	if not ok or not dur then return end
	r:Probe(label .. " HasSecretValues", dur.HasSecretValues, dur)
	r:Probe(label .. " GetRemainingPercent", dur.GetRemainingPercent, dur)
	r:Probe(label .. " GetRemainingDuration", dur.GetRemainingDuration, dur)
	r:Probe(label .. " GetTotalDuration", dur.GetTotalDuration, dur)
	r:Probe(label .. " HasExpired", dur.HasExpired, dur)
	r:Probe(label .. " IsZero", dur.IsZero, dur)
	r:Probe(label .. " EvaluateRemainingPercent(step 0.5)", dur.EvaluateRemainingPercent, dur, StepCurve(0.5))
	local okCd, info = pcall(C_Spell.GetSpellCooldown, state.cd)
	if okCd and type(info) == "table" then
		r:Log(("%s: GetSpellCooldown start %s duration %s"):format(label,
			Secret(info.startTime) and "secret" or tostring(info.startTime),
			Secret(info.duration) and "secret" or tostring(info.duration)))
	end
	local icon = state.dotIcon
	if icon then
		r:Log(("%s: DoT icon aura id type %s secret %s"):format(label, type(icon.auraInstanceID),
			tostring(Secret(icon.auraInstanceID))))
	end
end

-- The ticks step's recorder (its events and icon watch), stopped by putBack.
local tickWatch

ns.TestKit.Define({
	name = "cdmboth",
	key = "cdmBothTest",
	title = "Cooldown and DoT: Both probe",
	about = "which ways draw a spell's cooldown time in a fight (pips, ring, bar, seconds) and the DoT's time",
	needs = "A spell with a cooldown (8 s+) and a DoT in your Essential or Utility bars, and a mob to fight",
	cvars = { "countdownForCooldowns" },
	-- (Its feature's files: the kit's error inspection says whose each error is.)
	files = { "UI/CooldownBoth.lua", "UI/CooldownTicks.lua", "Style/CooldownPage.lua", "UI/CooldownGrid.lua", "Dev/CdmBothTest.lua" },
	settings = { "cdmStyle", "cdmBothLook", "cdmBothPips", "cooldownRowSettings" },
	putBack = function(extra)
		driver:Hide()
		if tickWatch then tickWatch:UnregisterAllEvents() tickWatch:SetScript("OnUpdate", nil) end
		ns.cooldownBothStandIn = nil
		C_Timer.After(0, function() if ns.ApplyCooldownBoth then ns.ApplyCooldownBoth() end end)
		if state and state.stand then state.stand.frame:Hide() end
		state = nil
		local was = type(extra) == "table" and extra.countdownForCooldowns
		if was ~= nil and was ~= "<nil>" then pcall(SetCVar, "countdownForCooldowns", was) end
		return "stand-ins hidden, countdownForCooldowns back to " .. tostring(was)
	end,
	steps = {
		{ key = "find", title = "the spells", run = function(r)
			state = {}
			local cd, dot, dotIcon, all, book = Find()
			state.cd, state.dot, state.dotIcon = cd, dot, dotIcon
			r:Log("bar spells: " .. (#all > 0 and table.concat(all, ", ") or "none"))
			r:Log("spellbook cooldowns (8 s+): " .. (#book > 0 and table.concat(book, ", ") or "none"))
			-- (The game's countdown numbers on, for E1 and E3; put back after.)
			local cvar = GetCVar("countdownForCooldowns")
			r:Keep("countdownForCooldowns", cvar)
			r:Log("CVar countdownForCooldowns was " .. tostring(cvar) .. ", on for the run")
			pcall(SetCVar, "countdownForCooldowns", "1")
			r:Verdict(cd ~= nil, "a cooldown spell from the spellbook: "
				.. (cd and ("%s %d (%d ms)"):format(SpellName(cd), cd, Base(cd)) or "none"))
			if dot then r:Log(("DoT: %s %d"):format(SpellName(dot), dot)) else r:Log("no DoT in the bars: E left out") end
			if not cd then return end
			Reads(r, "before")
		end },
		{ key = "fight", proven = "cdmboth run 3 (2026-11-25, warlock): PASS, A-D drawn in a fight, 0 errors, shots 150/146",
			title = "the fight: every way drawn", run = function(r)
			if not (state and state.cd) then return r:Skip("no cooldown spell (step 1)") end
			-- (No button: run 2 sat on "click Both cast", the user: "stuck. i did
			-- what it asked". The cooldown is seen running out of a fight, where
			-- it reads plain (cast it first, or it's still running from before);
			-- then the fight and the DoT on its icon.)
			local seen = false
			local ask = ("Cast %s now, out of a fight. Then pull a mob and put %s on it."):format(
				SpellName(state.cd), state.dot and SpellName(state.dot) or "a DoT")
			r:WaitFor(ask, { check = function()
				if not InCombatLockdown() and not seen then
					local ok, dur = pcall(C_Spell.GetSpellCooldownDuration, state.cd, true)
					local okE, expired = false, nil
					if ok and dur then okE, expired = pcall(dur.HasExpired, dur) end
					if okE and expired == false then seen = true end
				end
				local dotOn = not state.dotIcon or type(state.dotIcon.auraInstanceID) ~= "nil"
				return seen and InCombatLockdown() and dotOn and "ready"
			end })
			r:Log(("seen: cooldown running before the fight, in combat %s, DoT on its icon %s"):format(
				tostring(InCombatLockdown()), tostring(state.dotIcon and type(state.dotIcon.auraInstanceID) ~= "nil")))
			Start()
			Reads(r, "fight")
			r:Prompt("Recording: keep fighting a few seconds", "", RUN_FOR)
			r:Sleep(2)
			r:Shot("fight, early", { behind = state.stand.frame })
			r:Sleep(1.5)
			r:Shot("fight, 3 s later", { behind = state.stand.frame })
			r:Log("in combat at the end: " .. tostring(InCombatLockdown()))
			Report(r, "fight")
		end },
		{ key = "after", proven = "cdmboth run 3 (2026-11-25, warlock): PASS, percent 0-1, read plain after the fight",
			title = "after the fight: the reads plain", run = function(r)
			if not (state and state.cd) then return r:Skip("no cooldown spell (step 1)") end
			r:WaitFor(("End the fight (kill it or run), while %s is still cooling down."):format(SpellName(state.cd)),
				{ check = function() return not InCombatLockdown() and "out" end })
			Reads(r, "after")
			-- (The cooldown must still be running for the reads to say anything:
			-- run 1's never ran, the spell wasn't cast.)
			local ok, dur = pcall(C_Spell.GetSpellCooldownDuration, state.cd, true)
			local okP, left = false, nil
			if ok and dur then okP, left = pcall(dur.GetRemainingPercent, dur) end
			local plain = okP and type(left) == "number" and not Secret(left)
			r:Verdict(plain and left > 0, ("the cooldown still running, read plain: %s (%s)"):format(
				tostring(plain and left), plain and (left > 1 and "percent is 0-100" or "percent is 0-1")
				or "not running: cast it in the fight"))
			Start()
			r:Sleep(1.5)
			r:Shot("after the fight", { behind = state.stand.frame })
			Report(r, "after")
			state.stand.frame:Hide()
		end },
		-- The built feature (UI/CooldownBoth.lua) on the old Style page.
		{ key = "page", proven = "cdmboth run 4 (2026-11-25, warlock): PASS, opened, no overlaps, 6 looks drawn right in the preview (shots), tab off = Ring 8",
			title = "Style > Cooldown Manager: the Cooldown + DoT tab, each look", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: the settings stay shut") end
			if ns.cooldownPage then return r:Skip("the old Style page: one page now, /cine debug cooldownpage") end
			if not ns.CreateCdmStylePanel then return r:Skip("Style left out (Modules): no page, the defaults' look") end
			r:Set("cdmStyle", true)
			r:Set(TAB_KEY(), true)
			local ok, err = pcall(ns.OpenOptionsAt, "Cooldown Manager Style")
			r:Verdict(ok and SettingsPanel and SettingsPanel:IsShown(), "the page opened: " .. tostring(err or "ok"))
			r:Sleep(0.5)
			if ns.CdmStyleOpenTab then ns.CdmStyleOpenTab(3) end
			r:Sleep(0.3)
			local preview = ns.cdmBothPreview
			r:Verdict(preview and preview:IsVisible(), "the Cooldown + DoT tab shows its preview")
			local hits = preview and r:Overlaps(preview, SettingsPanel) or { "no preview" }
			r:Verdict(#hits == 0, "the preview overlaps nothing: " .. (#hits > 0 and table.concat(hits, "; ") or "clear"))
			for _, look in ipairs({ { "ring", 8 }, { "edge", 8 }, { "edge", 12 }, { "row", 4 }, { "bar", 8 }, { "corner", 8 } }) do
				r:Set("cdmBothLook", look[1])
				r:Set("cdmBothPips", look[2])
				if ns.RefreshOptions then pcall(ns.RefreshOptions) end
				if preview then preview:Refresh() end
				r:Sleep(0.3)
				r:Shot(("look %s %d"):format(look[1], look[2]), { behind = SettingsPanel })
			end
			-- The tab right-clicked off: the defaults' look (Ring 8), the rows greyed.
			r:Set("cdmBothLook", "edge")
			r:Set(TAB_KEY(), false)
			if ns.RefreshOptions then pcall(ns.RefreshOptions) end
			local look = ns.CooldownBothLook()
			r:Verdict(look.cdmBothLook == "ring" and tonumber(look.cdmBothPips) == 8,
				("tab off: the defaults' look (%s %s)"):format(tostring(look.cdmBothLook), tostring(look.cdmBothPips)))
			r:Sleep(0.3)
			r:Shot("tab off (greyed)", { behind = SettingsPanel })
			r:Set(TAB_KEY(), true)
			r:Set("cdmStyle", false)
			if ns.RefreshOptions then pcall(ns.RefreshOptions) end
			r:Sleep(0.3)
			r:Shot("page off (greyed)", { behind = SettingsPanel })
			r:Set("cdmStyle", true)
			pcall(HideUIPanel, SettingsPanel)
		end },
		-- (Run 5 passed, the full runs q686c / qd5a0 found the size missing or
		-- another bar's; fixed, proven in q93e0.)
		{ key = "built", proven = "cdmboth q93e0 (2026-11-25, warlock): PASS, its own size (50) read before the fight, 5 looks drawn, 0 errors",
			title = "the built feature in a fight: each look on the real icon", run = function(r)
			if not (state and state.cd and state.dotIcon) then return r:Skip("no cooldown spell or DoT icon (step 1)") end
			-- (No spell of yours has both: the DoT's icon given the cooldown's.)
			local function Copy(t)
				if type(t) ~= "table" then return t end
				local c = {}
				for k, v in pairs(t) do c[k] = Copy(v) end
				return c
			end
			r:Set("cooldownRowSettings", Copy(ns.db.cooldownRowSettings) or {})
			ns.SetCooldownRow(state.dot, "notBuff", "both")
			ns.cooldownBothStandIn = { [state.dot] = state.cd }
			r:Set("cdmBothPips", 8)
			ns.ApplyCooldownBoth()
			local seen = false
			r:WaitFor(("Cast %s out of a fight (or let it keep cooling down). Then pull a mob and put %s on it."):format(
				SpellName(state.cd), SpellName(state.dot)), { check = function()
				if not InCombatLockdown() and not seen then
					local ok, dur = pcall(C_Spell.GetSpellCooldownDuration, state.cd, true)
					local okE, expired = false, nil
					if ok and dur then okE, expired = pcall(dur.HasExpired, dur) end
					if okE and expired == false then seen = true end
				end
				return seen and InCombatLockdown() and type(state.dotIcon.auraInstanceID) ~= "nil" and "ready"
			end })
			-- (Its size read before the fight, the bar hidden or not: the full
			-- run q686c had none, the walk took shown icons only.)
			local own, last = ns.CooldownBothWidth(state.dotIcon, "EssentialCooldownViewer")
			r:Log(("size before the fight: its own %s, its bar's %s; the bar shown %s"):format(tostring(own),
				tostring(last), tostring(_G.EssentialCooldownViewer and _G.EssentialCooldownViewer:IsVisible())))
			r:Verdict(own ~= nil, "the DoT's icon's own size read before the fight: " .. tostring(own))
			local stats = ns.CooldownBothStats
			local errors, shown = stats.errors, stats.shown
			r:Prompt("Recording: keep fighting (about 15 s)", "", 16)
			local viewer = _G.EssentialCooldownViewer
			for _, look in ipairs({ "ring", "edge", "row", "bar", "corner" }) do
				r:Set("cdmBothLook", look)
				ns.ApplyCooldownBoth()
				r:Sleep(0.6)
				local d = ns.CooldownBothOf(state.dotIcon)
				-- (Sized too: run 4's ring, edge and row were shown with no size,
				-- nothing on screen, and this verdict passed.)
				local sized = d and (look == "bar" or look == "corner" or d.width ~= nil)
				r:Verdict(d and d.kind == look and d.holder:IsShown() and sized,
					("%s drawn on the DoT's icon, sized %s"):format(look, tostring(d and d.width)))
				r:Shot("in the fight: " .. look, { behind = viewer })
			end
			r:Verdict(stats.errors == errors and stats.shown > shown, ("%d draws, %d errors (last: %s)"):format(
				stats.shown - shown, stats.errors - errors, tostring(stats.lastError)))
			r:Log(("the game's DoT kept on the icon (no swap): %s"):format(
				tostring(not ns.CooldownNoBuffOn(state.dot, "essential"))))
			ns.cooldownBothStandIn = nil
		end },
		-- (2026-12-03 probe for tick pips, Tools/dot-ticks-plan.md: pips = a
		-- DoT's or HoT's ticks left, the number = time to its next tick.
		-- Known from the combattext fight tapes (Tools/offline/fixtures/
		-- combattext-fights): each DoT tick is a target hit with a line of
		-- yours in the same instant; Moonfire, Corruption, Immolate and
		-- Serpent Sting tick 3 s apart, Bane of Agony 2 s, the first tick one
		-- period after the cast; two Shadow DoTs told apart by their phase.
		-- Not known: what a recast does to the tick clock and the count, the
		-- last tick against the aura's end, haste, a HoT's ticks, the CDM
		-- icon's fields. A HoT on you out of a fight reads plain: the clean
		-- case; the DoT in the fight checks it with secret reads.)
		{ key = "ticks", title = "DoT and HoT ticks: timing, a recast, the end", run = function(r)
			local tape, t0 = {}, GetTime()
			local function S(v)
				if Secret(v) then return "secret" end
				if type(v) == "number" then return ("%.3f"):format(v) end
				return tostring(v)
			end
			local function Tape(text)
				if #tape < 900 then tape[#tape + 1] = ("%.3f %s"):format(GetTime() - t0, text) end
			end
			local function Haste(label)
				local okS, spell = pcall(rawget(_G, "UnitSpellHaste"), "player")
				local okH, haste = pcall(rawget(_G, "GetHaste"))
				local okM, melee = pcall(rawget(_G, "GetMeleeHaste"))
				Tape(("HASTE %s: UnitSpellHaste %s, GetHaste %s, GetMeleeHaste %s, combat %s"):format(label,
					okS and S(spell) or "error", okH and S(haste) or "error", okM and S(melee) or "error",
					tostring(InCombatLockdown())))
			end
			-- Your own timed auras on a unit, read plain (out of a fight), each
			-- with what a recast would carry over. In a fight they error: once.
			local auraErr = {}
			local function Mine(unit, filter, quiet)
				local found = {}
				local ok, err = pcall(function()
					for i = 1, 40 do
						local a = C_UnitAuras.GetAuraDataByIndex(unit, i, filter)
						if not a then break end
						if not Secret(a.sourceUnit) and a.sourceUnit == "player" and not Secret(a.duration)
							and a.duration > 0 and a.duration < 60 then
							found[#found + 1] = a
							if not quiet then
								local okC, carry = pcall(C_UnitAuras.GetRefreshCarryOverDuration, unit, a.auraInstanceID, a.spellId)
								Tape(("AURA %s %s %s id %s inst %s duration %s ends in %s timeMod %s carry-over %s"):format(unit,
									filter, tostring(a.name), S(a.spellId), S(a.auraInstanceID), S(a.duration),
									S(a.expirationTime - GetTime()), S(a.timeMod), okC and S(carry) or "error"))
							end
						end
					end
				end)
				if not ok and not auraErr[unit] then
					auraErr[unit] = true
					Tape(("AURA %s read errors (%s)"):format(unit, tostring(err)))
				end
				return found
			end
			-- Every Cooldown Manager icon: its aura on/off, its times (plain or
			-- secret), a new aura id while on (a recast, when plain).
			local icons, iconOn, recast, casts = {}, {}, {}, {}
			local endAt, inFight, wasFight, hot, hotGone, said = nil, false, false, nil, false, {}
			-- (Run q07e0: "your DoT" and "your heal over time" were taken as
			-- Rake in Cat Form and Regrowth, cast once each, and the fight's end
			-- ended the test. Now the spells are named from their descriptions,
			-- a recast is two casts within the spell's length, and only the
			-- DoT running out after a recast ends it.)
			local descs, lastCast, hotSeen, dotId, targetAt = {}, {}, false, nil, nil
			local function Fields(icon)
				local cached = icon.auraDataCached
				return ("start %s length %s ends %s"):format(S(icon.cooldownStartTime), S(icon.cooldownDuration),
					type(cached) == "table" and S(cached.expirationTime) or "none")
			end
			local function Watch()
				ns.EachCooldownIcon(function(icon, id, bar)
					if Secret(id) then return end
					if not said[id] then
						said[id] = true
						local okD, text = pcall(C_Spell.GetSpellDescription, id)
						if okD and type(text) == "string" and not Secret(text) then descs[id] = text end
						Tape(("SPELL %s %d in %s: %s"):format(SpellName(id), id, bar,
							okD and type(text) == "string" and not Secret(text) and text:gsub("\n", " ") or "no text"))
					end
					local on = type(icon.auraInstanceID) ~= "nil"
					local was = icons[icon]
					if was == nil or on ~= was.on then
						if was ~= nil or on then
							Tape(("ICON %s %s (%s) aura %s, unit %s, %s"):format(SpellName(id), on and "ON" or "OFF", bar,
								S(icon.auraInstanceID), (function()
									local okU, u = pcall(icon.GetAuraDataUnit, icon)
									return okU and S(u) or "?"
								end)(), Fields(icon)))
						end
						-- (A DoT in the fight only: the HoT's own icon, if tracked, ends nothing.)
						-- (The asked DoT only, and not at a target change: run q6700
						-- ended on Regrowth's icon, then Moonfire's went off as the
						-- target changed.)
						if not on and id == dotId and recast[id] and wasFight and not endAt
							and (targetAt or 0) < GetTime() - 0.2 then
							endAt = GetTime() + 3
						end
						icons[icon] = { on = on, aura = not Secret(icon.auraInstanceID) and icon.auraInstanceID or nil }
					elseif on and not Secret(icon.auraInstanceID) and icon.auraInstanceID ~= was.aura then
						Tape(("ICON %s new aura id %s (was %s), %s"):format(SpellName(id), S(icon.auraInstanceID),
							S(was.aura), Fields(icon)))
						was.aura = icon.auraInstanceID
					end
					iconOn[id] = on or nil
				end, true)
			end
			tickWatch = tickWatch or CreateFrame("Frame")
			local w = tickWatch
			for _, event in ipairs({ "COMBAT_LOG_MESSAGE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
				"PLAYER_TARGET_CHANGED" }) do
				pcall(w.RegisterEvent, w, event)
			end
			pcall(w.RegisterUnitEvent, w, "UNIT_COMBAT", "target", "player")
			pcall(w.RegisterUnitEvent, w, "UNIT_SPELLCAST_SUCCEEDED", "player")
			pcall(w.RegisterUnitEvent, w, "UNIT_AURA", "player", "target")
			w:SetScript("OnEvent", function(_, event, a1, a2, a3, _, a5)
				if event == "COMBAT_LOG_MESSAGE" then
					Tape("LOG line")
				elseif event == "UNIT_COMBAT" then
					Tape(("%s UNIT_COMBAT %s flag %s school %s"):format(a1 == "player" and "ON YOU" or "TARGET", S(a2),
						S(a3), S(a5)))
				elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
					local id = a3
					Tape(("CAST %s (%s)%s"):format(Secret(id) and "?" or SpellName(id), S(id),
						not Secret(id) and iconOn[id] and " while its icon is on: a recast" or ""))
					if not Secret(id) then
						local length = tonumber((descs[id] or ""):match(" over (%d+) sec"))
						if iconOn[id] or (length and lastCast[id] and GetTime() - lastCast[id] < length) then
							recast[id] = recast[id] or GetTime()
							Tape(("RECAST %s, %.3f s after the last"):format(SpellName(id), GetTime() - (lastCast[id] or 0)))
						end
						lastCast[id] = GetTime()
						casts[id] = (casts[id] or 0) + 1
						-- (Its icon's times and your auras a moment after.)
						C_Timer.After(0.15, function()
							if tickWatch ~= w or not w:GetScript("OnUpdate") then return end
							ns.EachCooldownIcon(function(icon, iid)
								if not Secret(iid) and iid == id then Tape(("  after the cast: %s icon %s"):format(SpellName(id), Fields(icon))) end
							end, true)
							if not InCombatLockdown() then
								Mine("player", "HELPFUL")
								Mine("target", "HARMFUL")
							end
						end)
					end
				elseif event == "UNIT_AURA" then
					local info = a2
					local parts = {}
					if type(info) == "table" then
						if Secret(info.isFullUpdate) then parts[#parts + 1] = "full secret"
						elseif info.isFullUpdate then parts[#parts + 1] = "full" end
						for _, k in ipairs({ "addedAuras", "updatedAuraInstanceIDs", "removedAuraInstanceIDs" }) do
							if type(info[k]) ~= "nil" then parts[#parts + 1] = k end
						end
					end
					Tape(("UNIT_AURA %s %s"):format(S(a1), #parts > 0 and table.concat(parts, " ") or "-"))
				elseif event == "PLAYER_REGEN_DISABLED" then
					inFight, wasFight = true, true
					Tape("FIGHT starts")
					Haste("fight start")
				elseif event == "PLAYER_REGEN_ENABLED" then
					inFight = false
					Tape("FIGHT ends")
				else
					targetAt = GetTime()
					Tape("TARGET changed")
				end
			end)
			local since, hasteAt = 0, GetTime()
			w:SetScript("OnUpdate", function(_, elapsed)
				since = since + elapsed
				if since < 0.05 then return end
				since = 0
				Watch()
				if inFight and GetTime() - hasteAt > 5 then hasteAt = GetTime() Haste("in the fight") end
				-- (The asked HoT on you, out of a fight: seen on, then gone.)
				if not inFight and hot and not hotGone then
					local still = false
					for _, a in ipairs(Mine("player", "HELPFUL", true)) do if a.name == hot then still = true end end
					if still and not hotSeen then hotSeen = true Tape("HOT on: " .. hot) end
					if hotSeen and not still then hotGone = true Tape("HOT ended: " .. hot) end
				end
			end)
			Haste("before")
			Mine("player", "HELPFUL")
			Watch()
			-- The spells to ask for, by their descriptions: a DoT ("damage over
			-- N sec"), a HoT ("Heals the target for X over N sec" first: run
			-- q07e0 already timed Regrowth, a direct heal plus a HoT).
			local dot, dotLen, hotId
			for id, text in pairs(descs) do
				local n = tonumber(text:match("damage over (%d+) sec"))
				if n and (not dotLen or n < dotLen) then dot, dotLen = id, n end
				if text:find("^Heals the target for [%d,]+ over %d+ sec") then hotId = id end
			end
			if not hotId then
				for id, text in pairs(descs) do
					if text:find("^Heals .- over %d+ sec") then hotId = id end
				end
			end
			r:Log(("asked for: DoT %s (%s s), HoT %s"):format(dot and SpellName(dot) or "none", tostring(dotLen),
				hotId and SpellName(hotId) or "none"))
			if not dot then return r:Skip("no DoT in the Cooldown Manager's bars (a spell whose text says damage over N sec)") end
			-- (The HoT part is done: run q6700 timed Rejuvenation and a Regrowth
			-- recast (rule forever.ticks.recast-restarts). Only the DoT's recast
			-- and end are asked now: one thing to do. Its heals still taped.)
			dotId = dot
			r:WaitFor(("Pull a mob that lives 25 s+. Stay in caster form and keep it targeted: %s it, %s it again " ..
				"about 4 s later, then just watch it run out (no Cat Form, no other target). If the mob dies first, do " ..
				"it on another. The test ends by itself."):format(SpellName(dot), SpellName(dot)), {
				check = function()
					if endAt and GetTime() >= endAt then return "the DoT's icon went off after a recast" end
					local again = recast[dot]
					if again and wasFight and lastCast[dot] and GetTime() > lastCast[dot] + dotLen + 3 then
						return "the DoT ran its length after a recast"
					end
					if GetTime() - t0 > 300 then return "5 minutes" end
				end,
			})
			w:UnregisterAllEvents()
			w:SetScript("OnUpdate", nil)
			Haste("after")
			r:Log(("the tape (%d lines, seconds from the ask):"):format(#tape))
			for _, line in ipairs(tape) do r:Log("  " .. line) end
			-- Ticks: a hit with a line of yours in the same instant.
			local heals, dots, lines = 0, 0, {}
			for _, line in ipairs(tape) do
				local t = tonumber(line:match("^([%d%.]+) LOG line"))
				if t then lines[#lines + 1] = t end
			end
			local function Lined(t)
				for _, l in ipairs(lines) do if math.abs(l - t) < 0.01 then return true end end
			end
			for _, line in ipairs(tape) do
				local t, who, action, school = line:match("^([%d%.]+) (%u[%u ]-) UNIT_COMBAT (%u+) flag .- school ([%d%.]+)")
				t = tonumber(t)
				if t and Lined(t) then
					if who == "ON YOU" and action == "HEAL" then heals = heals + 1 end
					if who == "TARGET" and action == "WOUND" and tonumber(school) ~= 1 then dots = dots + 1 end
				end
			end
			local recasts = {}
			for id in pairs(recast) do recasts[#recasts + 1] = SpellName(id) end
			r:Log(("heals on you with a line: %d"):format(heals))
			-- (Same target from the recast to the end: run q6700's icon went off
			-- at a target change, not at the DoT's end.)
			r:Verdict(recast[dot] ~= nil and (targetAt or 0) < recast[dot], ("the target kept from the recast on " ..
				"(last change %s, recast %s)"):format(S(targetAt and targetAt - t0), S(recast[dot] and recast[dot] - t0)))
			r:Verdict(dots >= 3, ("hits on your target with a line, not physical (spells and ticks): %d"):format(dots))
			r:Verdict(recast[dot] ~= nil and (casts[dot] or 0) >= 2, ("%s cast %d time(s), recast while it ran %s"):format(
				SpellName(dot), casts[dot] or 0, tostring(recast[dot] ~= nil)))
			r:Log("recasts: " .. (#recasts > 0 and table.concat(recasts, ", ") or "none"))
			r:Log("why it ended: endAt " .. tostring(endAt and "set" or "not set") .. ", fought " .. tostring(wasFight))
		end },
		-- The built Ticks (UI/CooldownTicks.lua, 2026-12-03): the grid's Look
		-- column on the page, then pips and the next-tick number on your DoT's
		-- real icon in a fight. Offline: Tools/offline/cdmticks.lua (the three
		-- probe runs' ticks replayed).
		{ key = "ticksbuilt", title = "Ticks built: the Look column, then pips and the next-tick number in a fight", run = function(r)
			if ns.isRetail then return r:Skip("retail: no Ticks (no combat log lines)") end
			if not ns.CooldownTicksClock then
				return r:Fail("UI/CooldownTicks.lua didn't load: a new file in the .toc, restart the game")
			end
			-- Your DoT's icon: a spell whose text says damage over N sec.
			local dot, dotIcon, dotBar, group
			ns.EachCooldownIcon(function(icon, id, bar)
				if dot or Secret(id) then return end
				local g = ns.COOLDOWN_BAR_GROUPS[bar] or ns.COOLDOWN_BUFF_GROUPS[bar]
				local okD, text = pcall(C_Spell.GetSpellDescription, id)
				if g and ns.CooldownTicksFits(id) and okD and type(text) == "string" and text:find("damage", 1, true) then
					dot, dotIcon, dotBar, group = id, icon, bar, g
				end
			end, true)
			if not dot then return r:Skip("no DoT in the Cooldown Manager (a spell whose text says damage over N sec)") end
			r:Log(("DoT: %s %d in %s (%s)"):format(SpellName(dot), dot, dotBar, group))
			local function Copy(t)
				if type(t) ~= "table" then return t end
				local c = {}
				for k, v in pairs(t) do c[k] = Copy(v) end
				return c
			end
			-- (Every row's Ticks cleared for the test, put back after: qb31b found
			-- Corruption's already On from play, and failed "Off to start".)
			local rows = Copy(ns.db.cooldownRowSettings) or {}
			for _, each in pairs(rows) do if type(each) == "table" then each.ticks = nil end end
			r:Set("cooldownRowSettings", rows)
			if ns.ApplyCooldownTicks then ns.ApplyCooldownTicks() end
			-- 1 The page: its tab's Look view has a Ticks column, the DoT's row
			-- a Ticks cell (Off to start), turned On there.
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first: the page opens out of a fight.", { handsOff = true,
					check = function() return not InCombatLockdown() and "out" end })
			end
			if ns.cooldownPage then -- (one page now: /cine debug cooldownpage opens it)
				ns.CooldownLookSet("ticks", "spell", dot, true, {})
				r:Verdict(ns.CooldownRowSetting("ticks", dot, group) == true, "turned On")
			else
			local okOpen, err = pcall(ns.OpenOptionsAt, "Cooldown Manager")
			r:Sleep(0.4)
			pcall(ns.CdmShowSpells, group)
			r:Sleep(0.3)
			local grid, _, panel = nil, nil, nil
			if ns.CdmPageGrid then grid, _, panel = ns.CdmPageGrid() end
			if not (okOpen and grid and grid:IsVisible()) then
				return r:Fail("the Cooldown Manager page's grid isn't shown: " .. tostring(err))
			end
			local look = grid.lookSwitch and grid.lookSwitch:GetScript("OnClick")
			if look then look(grid.lookSwitch, "LeftButton") end
			r:Sleep(0.3)
			local column
			for j, col in ipairs(grid.Columns()) do if col.look == "ticks" then column = j end end
			r:Verdict(column ~= nil, ("the Look view has a Ticks column (column %s)"):format(tostring(column)))
			local cell, row
			for _, each in ipairs(grid.rows) do if each.key == dot then row = each end end
			if row then
				for _, c in ipairs(row.cells or {}) do if c.col and c.col.look == "ticks" then cell = c end end
			end
			r:Verdict(cell and cell:IsVisible(), ("%s's row has a Ticks cell"):format(SpellName(dot)))
			r:Verdict(ns.CooldownRowSetting("ticks", dot, group) == false, "Off to start")
			local hits = r:Overlaps(grid, panel)
			r:Verdict(#hits == 0, "the grid with its new column overlaps nothing: " .. (#hits > 0 and table.concat(hits, "; ") or "clear"))
			-- (Set as the cell does: the grid's own setter.)
			ns.CooldownLookSet("ticks", "spell", dot, true, {})
			if grid.Changed then pcall(grid.Changed) end
			r:Sleep(0.3)
			r:Verdict(ns.CooldownRowSetting("ticks", dot, group) == true, "turned On on its row")
			r:Shot("the Look view with Ticks", { behind = panel })
			pcall(HideUIPanel, SettingsPanel)
			end
			-- 2 The fight.
			local stats = ns.CooldownTicksStats
			local before = { ticks = stats.ticks, errors = stats.errors, casts = stats.casts }
			-- (The audit, 2026-12-03: with no DoT or HoT of yours up, only the
			-- cast is listened to; the hits, lines and pass start at the cast.)
			local frame = ns.CooldownTicksFrame
			local function Hits() return frame and frame:IsEventRegistered("UNIT_COMBAT") or false end
			if next(ns.cooldownTickClocks) == nil then
				r:Verdict(not ns.CooldownTicksRunning() and not Hits()
					and frame:IsEventRegistered("UNIT_SPELLCAST_SUCCEEDED"),
					("before the cast, nothing up: no pass, no hits listened to, the cast is (running %s, hits %s)")
					:format(tostring(ns.CooldownTicksRunning()), tostring(Hits())))
			else
				r:Log("a clock already up before the cast: the idle check left out")
			end
			local t0wait = GetTime()
			local got = r:WaitFor(("Pull a mob that lives 15 s+ and %s it (keep it targeted). The test watches " ..
				"by itself."):format(SpellName(dot)), {
				check = function()
					local d = ns.CooldownTicksOf(dotIcon)
					if InCombatLockdown() and stats.casts > before.casts and d and d.holder:IsShown() then return "drawn" end
					-- (A DoT cast of yours 4 s ago, nothing drawn: stop and say why,
					-- no Skip needed. q0f4d: three mobs, nothing.)
					if stats.castAt and stats.castAt > t0wait and GetTime() - stats.castAt > 4 then return "nothing drawn" end
				end,
			})
			if got ~= "drawn" then
				r:Log(("last DoT/HoT cast: %s, ticked %s, clocks started %d, running %s"):format(SpellName(stats.castSpell),
					tostring(stats.castTicked), stats.casts - before.casts, tostring(ns.CooldownTicksRunning())))
				r:Log("the walk: " .. ns.CooldownTicksWhy(stats.castSpell))
				r:Log("the DoT's own: " .. ns.CooldownTicksWhy(ns.BaseSpell and ns.BaseSpell(dot) or dot))
				r:Verdict(false, "drawn after your cast")
				return
			end
			r:Verdict(ns.CooldownTicksRunning() and Hits(), ("at the cast: the pass running, the hits listened to (%s, %s)")
				:format(tostring(ns.CooldownTicksRunning()), tostring(Hits())))
			-- (The author's shot, 2026-12-03: the game's rotating timer, its aura
			-- swipe, lay pale over the left pips. The levels and stratas of the
			-- pips' frame, the icon and its timer; then the old place (the icon's
			-- level + 9, set once) against the fixed one (above the timer, kept
			-- each pass: ns.CooldownAboveSwipe), a shot of each.)
			local function Levels()
				local d = ns.CooldownTicksOf(dotIcon)
				local cd = dotIcon.Cooldown
				local function L(f)
					if not f then return "none" end
					local okL, lv = pcall(f.GetFrameLevel, f)
					local okS, st = pcall(f.GetFrameStrata, f)
					return ("%s/%s"):format(okL and tostring(lv) or "err", okS and tostring(st) or "err")
				end
				local okW, swipe = pcall(function() return cd and cd.GetDrawSwipe and cd:GetDrawSwipe() end)
				local okE, eff = pcall(function() return d and d.holder:GetEffectiveAlpha() end)
				return ("pips %s, icon %s, timer %s (swipe drawn %s, timer shown %s), pips' seen alpha %s"):format(
					L(d and d.holder), L(dotIcon), L(cd), okW and tostring(swipe) or "err",
					tostring(cd and cd:IsShown()), not okE and "err" or Secret(eff) and "secret" or tostring(eff)), d, cd
			end
			local line, d0, cd0 = Levels()
			r:Log("levels as drawn (fixed): " .. line)
			local function Above(d, cd)
				if not (d and cd) then return false end
				local okH, h = pcall(d.holder.GetFrameLevel, d.holder)
				local okC, c = pcall(cd.GetFrameLevel, cd)
				return okH and okC and not Secret(h) and not Secret(c) and h > c
			end
			r:Verdict(Above(d0, cd0), "the pips' frame above the game's timer: " .. line)
			if d0 then
				-- The old place, held for a shot: the next pass (0.1 s) puts it back.
				local okI, iconLevel = pcall(dotIcon.GetFrameLevel, dotIcon)
				if okI and not Secret(iconLevel) then
					d0.holder:SetFrameLevel(iconLevel + 9)
					r:Log(("old place (icon + 9 = %d): above the timer %s"):format(iconLevel + 9, tostring(Above(d0, cd0))))
					r:Shot("OLD place: the pips at the icon's level + 9", { behind = _G[dotBar] })
				end
				r:Sleep(0.3)
				local after = Levels()
				r:Verdict(Above(d0, cd0), "after a pass, back above the timer: " .. after)
				r:Shot("NEW place: the pips above the game's timer", { behind = _G[dotBar] })
			end
			-- (q6825: with CineMode off the pips were already above the timer, 11
			-- over 3, and sharp under its sweep, OLD and NEW alike. The author
			-- saw them pale playing with CineMode on: the same, CineMode ON, with
			-- every frame on the icon and how much of each shows.)
			local function Children()
				local parts = {}
				local okK, kids = pcall(function() return { dotIcon:GetChildren() } end)
				-- (Any read can be secret in a fight: q6632 stopped joining one.)
				local function Read(f, method)
					local fn = f[method]
					if type(fn) ~= "function" then return "none" end
					local ok, v = pcall(fn, f)
					if not ok then return "err" end
					if Secret(v) then return "secret" end
					if type(v) == "number" then return ("%.2f"):format(v) end
					return tostring(v)
				end
				for _, f in ipairs(okK and kids or {}) do
					local both = ns.CooldownBothOf(dotIcon)
					local name = (f == dotIcon.Cooldown and "timer") or (d0 and f == d0.holder and "pips")
						or (both and f == both.holder and "both") or Read(f, "GetDebugName")
					parts[#parts + 1] = ("%s %s/%s shown %s alpha %s"):format(name, Read(f, "GetFrameLevel"),
						Read(f, "GetFrameStrata"), Read(f, "IsVisible"), Read(f, "GetEffectiveAlpha"))
				end
				return table.concat(parts, "; ")
			end
			r:Log("CineMode off, the icon's frames: " .. Children())
			r.cineAllowed = true
			if ns.IsCineModeOn and not ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
			r:Sleep(1.5) -- (its fade in)
			local cineOn = ns.IsCineModeOn and ns.IsCineModeOn() or false
			r:Log(("CineMode on %s; %s"):format(tostring(cineOn), (Levels())))
			r:Log("CineMode on, the icon's frames: " .. Children())
			local okV, viewerAlpha = pcall(function() return _G[dotBar]:GetEffectiveAlpha() end)
			r:Log(("CineMode on, the bar's seen alpha %s"):format(not okV and "err"
				or Secret(viewerAlpha) and "secret" or tostring(viewerAlpha)))
			r:Verdict(cineOn and Above(ns.CooldownTicksOf(dotIcon), dotIcon.Cooldown),
				"CineMode on: the pips still above the game's timer")
			r:Shot("CineMode ON: the pips and the game's timer", { behind = _G[dotBar] })
			r:Sleep(1.2)
			r:Shot("CineMode ON, a second later", { behind = _G[dotBar] })
			if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
			r.cineAllowed = nil
			local samples, lits, bad, hidden, shownN, under = {}, {}, {}, 0, 0, 0
			local t0 = GetTime()
			for i = 1, 32 do
				local d = ns.CooldownTicksOf(dotIcon)
				local shown = d and d.holder:IsShown()
				local lit = 0
				if d then for p = 1, d.count do if d.pips[p]:GetAlpha() == 1 then lit = lit + 1 end end end
				local text = d and d.text:GetText()
				if shown and not Above(d, dotIcon.Cooldown) then under = under + 1 end
				local fs = dotIcon.Cooldown and dotIcon.Cooldown.GetCountdownFontString
					and select(2, pcall(dotIcon.Cooldown.GetCountdownFontString, dotIcon.Cooldown))
				local okA, alpha = pcall(function() return fs and fs:GetAlpha() end)
				if shown then
					shownN = shownN + 1
					lits[#lits + 1] = lit
					local n = tonumber(text)
					if not n or n < 0 or n > 3.1 then bad[#bad + 1] = tostring(text) end
					if okA and not Secret(alpha) and alpha == 0 then hidden = hidden + 1 end
				end
				samples[#samples + 1] = ("%.2f %s %d/%s %s"):format(GetTime() - t0, shown and "shown" or "hidden", lit,
					tostring(d and d.count), tostring(text))
				if i == 3 then r:Shot("ticks in the fight, early", { behind = _G[dotBar] }) end
				if i == 16 then r:Shot("ticks in the fight, after a tick", { behind = _G[dotBar] }) end
				r:Sleep(0.25)
			end
			r:Log("samples (seconds, drawn, lit/pips, number): " .. table.concat(samples, " | "))
			local dropped = false
			for i = 2, #lits do if lits[i] < lits[i - 1] then dropped = true end end
			r:Verdict(shownN >= 20, ("drawn on the DoT's icon in %d of %d samples"):format(shownN, #samples))
			r:Verdict(dropped, "the lit pips went down as it ticked: " .. table.concat(lits, ","))
			r:Verdict(#bad == 0, "the number always 0.0-3.0: " .. (#bad > 0 and table.concat(bad, ", ") or "yes"))
			r:Verdict(under == 0, ("the pips above the game's timer in every drawn sample: %d under"):format(under))
			r:Verdict(hidden == shownN and shownN > 0,("the game's countdown hidden meanwhile: %d of %d"):format(hidden, shownN))
			r:Verdict(stats.ticks > before.ticks, ("its ticks seen with their lines: %d"):format(stats.ticks - before.ticks))
			r:Verdict(stats.errors == before.errors, ("no errors drawing (last: %s)"):format(tostring(stats.lastError)))
			-- (Its last clock over, 2 s on: all stopped again. Waits by itself,
			-- up to 30 s; a recast meanwhile restarts it.)
			local waited = 0
			while ns.CooldownTicksRunning() and waited < 30 do
				r:Sleep(0.5)
				waited = waited + 0.5
			end
			-- (What's left, if any: qb31b's only said "true".)
			local left = {}
			for who, byWho in pairs(ns.cooldownTickClocks) do
				for spell, rec in pairs(byWho) do
					left[#left + 1] = ("%s on %s, cast %.1f s ago, %d ticks of %.2f s"):format(SpellName(spell),
						tostring(who):sub(1, 12), GetTime() - rec.start, rec.ticks, rec.gap)
				end
			end
			r:Verdict(not ns.CooldownTicksRunning() and not Hits(), ("its clock over: the pass stopped, the hits no longer " ..
				"listened to, after %.1f s more (clocks left: %s)"):format(waited, #left > 0 and table.concat(left, "; ") or "none"))
			local okL, lines = pcall(C_CombatLog.AreFilteredEventsEnabled)
			r:Log(("combat log lines on: %s; gaps saved: %s"):format(tostring(okL and lines), (function()
				local parts = {}
				for spell, gap in pairs(ns.db.cdmTickGaps or {}) do parts[#parts + 1] = SpellName(spell) .. " " .. gap end
				return #parts > 0 and table.concat(parts, ", ") or "none (3 s held)"
			end)()))
		end },
	},
})
