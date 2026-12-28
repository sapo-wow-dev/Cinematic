-- /cine debug softmark: can Cinematic put a better indicator on the unit you
-- soft target (Enable Action Targeting, softTargetEnemy 3)? One probe run for
-- every fact such a mark rests on (the user, 2026-12-17). Gamepad UI OFF (the
-- game's own gamepad UI holds the soft target settings with temp values, rule
-- forever.gamepad.softtarget-temp). Steps:
--   1 read    CVars and the units now: soft target settings, what each read of
--             "softenemy" gives (exists, name, guid, health, class...: type and
--             secret), whether C_NamePlate finds the plate by that token
--   2 soft    YOUR TURN: no target, walk and turn among enemies for 30 s. Every
--             PLAYER_SOFT_ENEMY_CHANGED with its time, guid, the plate found by
--             token and by scanning every plate with UnitIsUnit, the gaps where
--             the soft target is lost (the flicker), and any change the event
--             did not announce (a 0.1 s watch beside it)
--   3 icon    the game's own icon (SoftTargetIconEnemy 1, put back): shown on
--             the soft plate? its atlas, size, SetUnitCursorTexture, a shot
--   4 mark    our own gold box anchored to the soft plate's health bar by the
--             event, 20 s: placed on the right plate each time, a shot
--   5 locked  a hard target kept, 12 s turning among others: is the soft target
--             the same unit or another, and does the box follow it
--   6 fight   in a fight (you hit something and keep fighting ~10 s): the same
--             reads and the box, are they secret in a fight, blocked, still found
--   7 built   the row as built (Plates/PlateParts.lua's ns.softMark, 2026-12-28): turned on by its own switch on
--             Nameplates > Style, its gold chevron on the soft target's plate (a shot), then 25 s of turning:
--             never on another plate or on two, let go about 1.5 s after the soft target is lost, not before
-- Into CinematicDB.softMarkTestLog. Dev copy only. Ledger: Tools/tests/softmark.md.
local _, ns = ...
local Steps = ns.TestSteps

local function Secret(v) return issecretvalue and issecretvalue(v) or false end

local function Guid(unit)
	local ok, guid = pcall(UnitGUID, unit)
	if not ok then return "error" end
	if Secret(guid) then return "<secret>" end
	if guid == nil then return "none" end
	return tostring(guid):sub(-8)
end

-- true / false, or "secret" / "error": never a bare secret boolean.
local function Exists(unit)
	local ok, v = pcall(UnitExists, unit)
	if not ok then return "error" end
	if Secret(v) then return "secret" end
	return v and true or false
end
local function Is(unit, other)
	local ok, v = pcall(UnitIsUnit, unit, other)
	if not ok then return "error" end
	if Secret(v) then return "secret" end
	return v and true or false
end

local function BarOf(plate)
	local uf = plate and plate.UnitFrame
	local c = uf and uf.HealthBarsContainer
	return (c and c.healthBar) or uf
end

-- The soft target's plate, two ways: by token, and by asking every plate.
local function SoftPlate()
	local ok, byToken = pcall(C_NamePlate.GetNamePlateForUnit, "softenemy")
	if not ok then byToken = nil end
	local byScan
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = Steps.UnitOf(plate)
		if unit and Is(unit, "softenemy") == true then byScan = plate break end
	end
	return byToken, byScan
end

-- Our own mark: a gold box anchored (two points, no reads) to a plate's bar.
local mark
local function Mark()
	if mark then return mark end
	mark = CreateFrame("Frame", nil, UIParent)
	mark:SetFrameStrata("HIGH")
	local function Line(a, b, horizontal)
		local t = mark:CreateTexture(nil, "OVERLAY")
		t:SetColorTexture(1, 0.82, 0, 1)
		t:SetPoint(a, mark, a)
		t:SetPoint(b, mark, b)
		if horizontal then t:SetHeight(2) else t:SetWidth(2) end
	end
	Line("TOPLEFT", "TOPRIGHT", true)
	Line("BOTTOMLEFT", "BOTTOMRIGHT", true)
	Line("TOPLEFT", "BOTTOMLEFT")
	Line("TOPRIGHT", "BOTTOMRIGHT")
	mark:Hide()
	return mark
end
-- (q6f5e, 2026-12-17: m:GetPoint() on a point relative to a plate's bar errors
-- "Can't measure restricted regions" (taint line), so the old check called every
-- placement wrong while the shot showed the box on the bar. The place is kept
-- here instead; SetPoint and Show gave no error and 0 blocked, in a fight too.)
local markOn
local function Place(plate)
	local bar = BarOf(plate)
	if not bar then return false, "no bar" end
	local m = Mark()
	local ok, err = pcall(function()
		m:ClearAllPoints()
		m:SetPoint("TOPLEFT", bar, "TOPLEFT", -3, 3)
		m:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 3, -3)
		m:Show()
	end)
	markOn = ok and bar or nil
	return ok and m:IsShown() == true, ok and "" or tostring(err)
end
local function HideMark()
	markOn = nil
	if mark then mark:Hide() mark:ClearAllPoints() end
end

-- Reads of a unit as a unit frame would make them: type and secret of each.
local function UnitReads(r, label, unit)
	r:Fields(label .. " " .. unit, {
		exists = function() return UnitExists(unit) end,
		name = function() return UnitName(unit) end,
		guid = function() return Guid(unit) end,
		health = function() return UnitHealth(unit) end,
		healthMax = function() return UnitHealthMax(unit) end,
		canAttack = function() return UnitCanAttack("player", unit) end,
		classification = function() return UnitClassification(unit) end,
		level = function() return UnitLevel(unit) end,
		casting = function() return (UnitCastingInfo(unit)) end,
		reaction = function() return UnitReaction("player", unit) end,
	})
end

-- One watch of the soft target for `seconds`: every PLAYER_SOFT_ENEMY_CHANGED
-- (what its handler could read at once), a 0.1 s look beside it for changes no
-- event announced, how the soft target relates to your hard target, and with
-- opts.mark our box placed by the event. Returns a summary table.
local function Watch(r, label, seconds, opts)
	opts = opts or {}
	local Kit = ns.TestKit
	local events, notes = {}, {}
	local count, missed = 0, 0
	local ticks = { same = 0, other = 0, noSoft = 0, noHard = 0 }
	local lastGuid, lastCount = Guid("softenemy"), 0
	local looks = {} -- (each 0.1 s look: the soft target's guid, or false)
	local started = GetTime()
	local frame = CreateFrame("Frame")
	frame:RegisterEvent("PLAYER_SOFT_ENEMY_CHANGED")
	frame:SetScript("OnEvent", function()
		local ok, err = pcall(function()
			count = count + 1
			local e = { t = GetTime() - started, guid = Guid("softenemy"), exists = Exists("softenemy"),
				hard = Exists("target"), same = Is("target", "softenemy") }
			local okP, plate = pcall(C_NamePlate.GetNamePlateForUnit, "softenemy")
			e.plate = okP and plate or nil
			if e.exists == true then
				local _, byScan = SoftPlate()
				e.scan = byScan
				if e.plate then
					local bar = BarOf(e.plate)
					local uf = e.plate.UnitFrame
					e.shown = uf and uf:IsShown() or false
					e.barW = bar and Steps.Show(bar:GetWidth()) or "no bar"
				end
			end
			if opts.mark then
				if e.exists == true and e.plate then
					e.placed, e.placeErr = Place(e.plate)
				else
					HideMark()
				end
			end
			events[#events + 1] = e
		end)
		if not ok then notes[#notes + 1] = "handler error: " .. tostring(err) end
	end)
	local tick
	local lastSub = 0
	tick = C_Timer.NewTicker(0.1, function()
		if Kit.Running() ~= r or r.stopped then
			tick:Cancel()
			frame:UnregisterAllEvents()
			return
		end
		local guid = Guid("softenemy")
		looks[#looks + 1] = Exists("softenemy") == true and guid or false
		if guid ~= lastGuid and count == lastCount then missed = missed + 1 end
		lastGuid, lastCount = guid, count
		if Exists("softenemy") ~= true then
			ticks.noSoft = ticks.noSoft + 1
		elseif Exists("target") ~= true then
			ticks.noHard = ticks.noHard + 1
		elseif Is("target", "softenemy") == true then
			ticks.same = ticks.same + 1
		else
			ticks.other = ticks.other + 1
		end
		local now = GetTime()
		if now - lastSub >= 1 then
			lastSub = now
			r:Sub(("%s: %d s left, %d soft target changes, now %s"):format(label,
				math.max(0, math.ceil(seconds - (now - started))), count, tostring(UnitName("softenemy"))))
		end
	end)
	r:Sleep(seconds)
	tick:Cancel()
	frame:UnregisterAllEvents()
	local sum = { events = #events, missed = missed, ticks = ticks, placedBad = 0, noPlate = 0, scanBad = 0, gaps = {},
		picks = 0 }
	local gapStart, before
	for i, e in ipairs(events) do
		r:Log(("  %s event %d at +%.2f s: soft %s %s | target %s same %s | plate by token %s, by scan %s%s%s%s"):format(
			label, i, e.t, tostring(e.exists), e.guid, tostring(e.hard), tostring(e.same),
			tostring(e.plate ~= nil), tostring(e.scan ~= nil),
			e.shown ~= nil and (" | plate shown %s, bar width %s"):format(tostring(e.shown), tostring(e.barW)) or "",
			opts.mark and (" | box placed %s%s"):format(tostring(e.placed), e.placeErr and e.placeErr ~= "" and (" (" .. e.placeErr .. ")") or "") or "",
			""))
		if e.exists == true then
			sum.picks = sum.picks + 1
			if not e.plate then sum.noPlate = sum.noPlate + 1 end
			if e.plate ~= e.scan then sum.scanBad = sum.scanBad + 1 end
			if opts.mark and e.placed ~= true then sum.placedBad = sum.placedBad + 1 end
			if gapStart then
				sum.gaps[#sum.gaps + 1] = ("%.1f s%s"):format(e.t - gapStart, e.guid == before and " (same unit back)" or " (another unit)")
				gapStart = nil
			end
			before = e.guid
		elseif e.exists == false and not gapStart then
			gapStart = e.t
		end
	end
	for _, line in ipairs(notes) do r:Log("  " .. line) end
	r:Log(("  %s: %d events in %d s, %d picks (a unit), %d change(s) with no event, plate missing by token %d, token vs scan differ %d%s"):format(
		label, sum.events, seconds, sum.picks, missed, sum.noPlate, sum.scanBad,
		opts.mark and (", box not placed right %d"):format(sum.placedBad) or ""))
	r:Log(("  %s: gaps with no soft target then a pick: %s"):format(label, #sum.gaps > 0 and table.concat(sum.gaps, ", ") or "none seen"))
	r:Log(("  %s: 0.1 s looks: no soft target %d, soft with no hard target %d, same as hard target %d, another unit than hard target %d"):format(
		label, ticks.noSoft, ticks.noHard, ticks.same, ticks.other))
	-- A mark that lets go only after H seconds with no soft target (the flicker):
	-- how much of the time it shows, and how many times it changes (appears,
	-- vanishes or jumps to another unit) in this watch, per H. From the 0.1 s looks.
	for _, hold in ipairs({ 0, 0.3, 0.6, 1, 1.5, 2.5 }) do
		local shown, changes, current, gone = 0, 0, nil, 0
		for _, g in ipairs(looks) do
			if g then
				gone = 0
				if g ~= current then
					changes = changes + 1
					current = g
				end
			elseif current then
				gone = gone + 0.1
				if gone > hold then current = nil changes = changes + 1 end
			end
			if current then shown = shown + 1 end
		end
		r:Log(("  %s: a mark held %.1f s after the soft target goes: shows %d%% of the %d looks, changes %d times"):format(
			label, hold, #looks > 0 and math.floor(shown * 100 / #looks + 0.5) or 0, #looks, changes))
	end
	sum.looks = #looks
	if not opts.keepMark then HideMark() end
	return sum
end

local function SoftOnly()
	return Exists("softenemy") == true and Exists("target") ~= true and "soft only" or nil
end
local function FaceEnemies(r)
	if SoftOnly() then return end
	r:WaitFor("Clear your target (Esc), then face an enemy so its name shows. Don't target it.", { check = SoftOnly })
end

-- Each 0.1 s: which plates have the row's mark, beside what the game says. A loss is timed from its event to the
-- mark's going, only while its plate stays and nothing else is picked (a plate lost or a new pick ends it early).
local function WatchBuilt(r, seconds)
	local Kit = ns.TestKit
	local sum = { looks = 0, soft = 0, shown = 0, wrong = 0, two = 0, missing = 0, early = 0, held = {}, events = 0, back = 0 }
	local lost, lostPlate
	local function Marked()
		local list = {}
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			local arrow = ns.PlateMarkFrame(plate)
			if arrow and arrow:IsShown() and arrow.styled == "softtarget" then list[#list + 1] = plate end
		end
		return list
	end
	local frame = CreateFrame("Frame")
	frame:RegisterEvent("PLAYER_SOFT_ENEMY_CHANGED")
	frame:SetScript("OnEvent", function()
		sum.events = sum.events + 1
		if Exists("softenemy") == true then
			if lost then sum.back = sum.back + 1 end
			lost, lostPlate = nil, nil
		elseif not lost then
			lost, lostPlate = GetTime(), ns.softMark.plate
		end
	end)
	local started, tick, lastSub = GetTime(), nil, 0
	tick = C_Timer.NewTicker(0.1, function()
		if Kit.Running() ~= r or r.stopped then
			tick:Cancel()
			frame:UnregisterAllEvents()
			return
		end
		local marked, plate = Marked(), (SoftPlate())
		sum.looks = sum.looks + 1
		if #marked > 0 then sum.shown = sum.shown + 1 end
		if #marked > 1 then sum.two = sum.two + 1 end
		if plate and Exists("target") ~= true then
			sum.soft = sum.soft + 1
			if #marked == 0 then sum.missing = sum.missing + 1 elseif marked[1] ~= plate then sum.wrong = sum.wrong + 1 end
		elseif lost and lostPlate and #marked == 0 then
			local after = GetTime() - lost
			-- (Its plate gone or its enemy dead or targeted: let go at once, by design.)
			local unit = Steps.UnitOf(lostPlate)
			if unit and Exists(unit) == true and not UnitIsDead(unit) and Exists("target") ~= true then
				sum.held[#sum.held + 1] = after
				if after < ns.softMark.HOLD - 0.15 then sum.early = sum.early + 1 end
			end
			lost, lostPlate = nil, nil
		end
		local now = GetTime()
		if now - lastSub >= 1 then
			lastSub = now
			r:Sub(("%d s left, %d soft target changes"):format(math.max(0, math.ceil(seconds - (now - started))), sum.events))
		end
	end)
	r:Sleep(seconds)
	tick:Cancel()
	frame:UnregisterAllEvents()
	return sum
end

ns.TestKit.Define({
	name = "softmark",
	key = "softMarkTest",
	title = "Soft target indicator",
	about = "the facts a better mark on your soft target rests on: events, its plate, flicker, the game's icon, our box, a hard target, a fight",
	needs = "Near several enemies you can face (no target selected), and a mob to fight for the last step",
	gamepad = false,
	-- (CineMode stays as you play it, on: q3ef3 ran with it off, the kit's
	-- default, and nameplateShowEnemies went 1 -> 0 with it: no enemy plate
	-- existed, so every plate question stayed open. The user plays in CineMode.)
	cineMode = true,
	files = { "Dev/SoftMarkTest.lua", "Plates/PlateParts.lua", "Plates/PlatePageMore.lua" },
	settings = { "markOrder", "softtargetMarkShow", "handlePlates", "handlePlateStyle", "plateMarks", "styleGeneral" },
	cvars = { "SoftTargetEnemy", "SoftTargetEnemyArc", "SoftTargetEnemyRange", "SoftTargetIconEnemy",
		"SoftTargetNameplateEnemy", "SoftTargetNameplateSize", "SoftTargetWithLocked", "SoftTargetMatchLocked",
		"SoftTargetForce", "nameplateShowEnemies", "nameplateShowAll" },
	context = function()
		return ("gamepad UI %s, Enable Action Targeting %s"):format(tostring(ns.TestKit.GamepadUI()),
			tostring(tonumber(GetCVar("SoftTargetEnemy")) == 3))
	end,
	-- (q3ef3, 2026-12-17: the icon step left SoftTargetIconEnemy at 1 on the
	-- account: it returned early, and the put back ran in the fight step's fight
	-- and gave up. Now: every exit of the step puts it back, and a put back in a
	-- fight waits for the fight to end.)
	putBack = function(extra)
		HideMark()
		local function Back()
			local said = {}
			if extra.iconEnemy ~= nil then
				local ok = pcall(SetCVar, "SoftTargetIconEnemy", extra.iconEnemy)
				said[#said + 1] = ("SoftTargetIconEnemy back to %s: ok=%s"):format(extra.iconEnemy, tostring(ok))
			end
			if extra.softEnemy ~= nil then
				local ok = pcall(SetCVar, "SoftTargetEnemy", extra.softEnemy)
				said[#said + 1] = ("SoftTargetEnemy back to %s: ok=%s"):format(extra.softEnemy, tostring(ok))
			end
			return #said > 0 and table.concat(said, "; ") or "nothing to put back"
		end
		if InCombatLockdown() then
			local waiter = CreateFrame("Frame")
			waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
			waiter:SetScript("OnEvent", function(self)
				self:UnregisterAllEvents()
				Back()
			end)
			return "in a fight: SoftTarget settings put back when it ends"
		end
		return Back()
	end,
	steps = {
		{ key = "read", title = "settings, and what a soft target reads as",
			proven = "softmark run q6f5e (2026-12-17): settings, CineMode on, enemy plates on, reads of softenemy", run = function(r)
			local value = tonumber(GetCVar("SoftTargetEnemy")) or 0
			if value < 2 and not InCombatLockdown() then
				r:Keep("softEnemy", tostring(GetCVar("SoftTargetEnemy")))
				local ok = pcall(SetCVar, "SoftTargetEnemy", "3")
				r:Log(("  Enable Action Targeting was off (SoftTargetEnemy %s): set to 3 for the run, ok=%s"):format(tostring(value), tostring(ok)))
			end
			-- (q3ef3 left SoftTargetIconEnemy at 1 on the account and q6f5e then took that
			-- 1 as its "start value" and put it back: the leak lived on. The game's own
			-- default is 0, so a start at anything else is a leak, not a choice: the
			-- run starts from the default, so the icon step puts back a clean value.)
			local iconNow = tostring(GetCVar("SoftTargetIconEnemy"))
			local iconDefault = tostring(GetCVarDefault and GetCVarDefault("SoftTargetIconEnemy") or "0")
			if iconNow ~= iconDefault and not InCombatLockdown() then
				local ok = pcall(SetCVar, "SoftTargetIconEnemy", iconDefault)
				r:Log(("  SoftTargetIconEnemy was %s (game default %s: a leftover of an earlier run): set to %s before the run, ok=%s, now %s")
					:format(iconNow, iconDefault, iconDefault, tostring(ok), tostring(GetCVar("SoftTargetIconEnemy"))))
			end
			r:Verdict(tostring(GetCVar("SoftTargetIconEnemy")) == iconDefault,
				("SoftTargetIconEnemy at the game default (%s) when the run starts, so the icon step's put back is clean"):format(iconDefault))
			r:Verdict(tonumber(GetCVar("SoftTargetEnemy")) == 3, "Enable Action Targeting on (SoftTargetEnemy 3) for the run")
			r:Verdict(ns.IsCineModeOn and ns.IsCineModeOn() == true, "CineMode on, as you play (enemy plates follow it)")
			r:Verdict(GetCVar("nameplateShowEnemies") == "1", "enemy plates on (nameplateShowEnemies 1): else no soft target has a plate to probe")
			r:Fields("plates", {
				enemies = function() return GetCVar("nameplateShowEnemies") end,
				count = function() return #(C_NamePlate.GetNamePlates() or {}) end,
				softPlateNameplateEnemy = function() return GetCVar("SoftTargetNameplateEnemy") end,
			})
			r:Probe("GetNamePlateForUnit(softenemy)", C_NamePlate.GetNamePlateForUnit, "softenemy")
			UnitReads(r, "now", "softenemy")
			UnitReads(r, "now", "target")
		end },
		{ key = "soft", title = "soft target changes, its plate, the flicker",
			proven = "softmark run q6f5e (2026-12-17): 45 events in 30 s, 0 missed, plate by token = by scan, hold table", run = function(r)
			FaceEnemies(r)
			UnitReads(r, "soft only", "softenemy")
			r:Prompt("Walk and turn slowly among enemies for 30 s so the soft target moves from one to another. Don't target anything.",
				"it counts every change", nil, nil, false)
			local sum = Watch(r, "A", 30)
			r:Verdict(sum.events >= 3, ("the soft target changed at least 3 times in 30 s (%d): else there were too few enemies"):format(sum.events))
			r:Verdict(sum.missed == 0, ("no change the event did not announce (%d)"):format(sum.missed))
			r:Verdict(sum.picks > 0 and sum.noPlate == 0, ("a plate found by token for every pick (%d of %d missing)"):format(sum.noPlate, sum.picks))
			r:Verdict(sum.scanBad == 0, ("the plate by token is the one UnitIsUnit finds (%d differ)"):format(sum.scanBad))
		end },
		{ key = "icon", title = "the game's own icon on the soft plate",
			proven = "softmark run q6f5e (2026-12-17): icon shown, 24 px, Cursor Crosshair_UnableAttack_64, shot WoWScrnShot_121726_112125", run = function(r)
			local was = GetCVar("SoftTargetIconEnemy")
			r:Keep("iconEnemy", tostring(was))
			if InCombatLockdown() then return r:Skip("in a fight") end
			local function Restore()
				pcall(SetCVar, "SoftTargetIconEnemy", tostring(was))
				r:Log(("  SoftTargetIconEnemy back to %s (now %s)"):format(tostring(was), tostring(GetCVar("SoftTargetIconEnemy"))))
			end
			r:Log(("  SoftTargetIconEnemy %s -> 1 for this step (put back before the step ends, whatever happens)"):format(tostring(was)))
			pcall(SetCVar, "SoftTargetIconEnemy", "1")
			FaceEnemies(r)
			r:Sleep(1)
			local token, scan = SoftPlate()
			local plate = token or scan
			r:Fields("icon step plates", {
				enemies = function() return GetCVar("nameplateShowEnemies") end,
				count = function() return #(C_NamePlate.GetNamePlates() or {}) end,
				softNameplateEnemy = function() return GetCVar("SoftTargetNameplateEnemy") end,
			})
			if not r:Verdict(plate ~= nil, "the soft target has a plate to look at") then return Restore() end
			local icon = plate.UnitFrame and plate.UnitFrame.SoftTargetFrame and plate.UnitFrame.SoftTargetFrame.Icon
			if not r:Verdict(icon ~= nil, "the plate has SoftTargetFrame.Icon") then return Restore() end
			r:Fields("game icon", {
				shown = function() return icon:IsShown() end,
				visible = function() return icon:IsVisible() end,
				atlas = function() return icon:GetAtlas() end,
				texture = function() return icon:GetTexture() end,
				width = function() return Steps.Show(icon:GetWidth()) end,
				height = function() return Steps.Show(icon:GetHeight()) end,
				alpha = function() return icon:GetEffectiveAlpha() end,
				size = function() return GetCVar("SoftTargetNameplateSize") end,
			})
			local probe = UIParent:CreateTexture(nil, "BACKGROUND")
			r:Probe("SetUnitCursorTexture(softenemy plate unit)", function()
				local unit = Steps.UnitOf(plate)
				return SetUnitCursorTexture(probe, unit, nil, nil, true), probe:GetAtlas(), probe:GetTexture()
			end)
			r:Verdict(icon:IsShown() == true, "the game's own icon shows over the soft target with SoftTargetIconEnemy 1")
			r:Shot("the soft target's plate with the game's icon on")
			Restore()
			r:Sleep(0.5)
			r:Log(("  the icon shown after putting it back: %s"):format(tostring(icon:IsShown())))
			r:Log("look: the icon over the soft target's plate, how big, how readable")
		end },
		{ key = "mark", title = "our own box on the soft plate", run = function(r)
			FaceEnemies(r)
			local token = SoftPlate()
			if token then
				local ok, err = Place(token)
				r:Verdict(ok, "a box anchored to the soft plate's health bar from a test frame" .. (ok and "" or (": " .. tostring(err))))
				r:Sleep(0.3)
				r:Shot("the gold box on the soft target's plate")
			else
				r:Log("  no plate for the soft target to place the first box on")
			end
			r:Prompt("Walk and turn slowly among enemies for 20 s so the soft target moves. Don't target anything.",
				"the gold box follows it", nil, nil, false)
			local sum = Watch(r, "B", 20, { mark = true, keepMark = true })
			r:Verdict(sum.picks > 0, ("the soft target was picked at least once (%d)"):format(sum.picks))
			r:Verdict(sum.picks == 0 or sum.placedBad == 0, ("the box placed on the right plate for every pick (%d wrong)"):format(sum.placedBad))
			local now = SoftPlate()
			r:Verdict((now == nil and not (mark and mark:IsShown())) or (now ~= nil and markOn == BarOf(now)),
				"at the end the box is on the soft target's plate (or hidden when there is none)")
			HideMark()
		end },
		{ key = "locked", title = "a hard target kept: is the soft target another unit?",
			proven = "softmark run q6f5e (2026-12-17): soft was the hard target in 114 of 114 looks (q3ef3: 113 of 113)", run = function(r)
			if not Steps.Need(r, "enemyTarget") then return r:Skip("you couldn't target an enemy") end
			r:Prompt("Keep your target. Turn slowly so other enemies are in front of you for 12 s.", "the box follows the soft target", nil, nil, false)
			local sum = Watch(r, "C", 12, { mark = true })
			local t = sum.ticks
			r:Verdict(t.same + t.other > 0, ("a soft target seen while a hard target was held (%d looks)"):format(t.same + t.other))
			r:Log(("  with a hard target held: soft was the same unit %d looks, another unit %d looks"):format(t.same, t.other))
			r:Verdict(sum.picks == 0 or sum.placedBad == 0, ("the box placed on the right plate for every pick (%d wrong)"):format(sum.placedBad))
		end },
		{ key = "fight", title = "the same in a fight", run = function(r)
			if not Steps.Need(r, "fight") then return r:Skip("you couldn't fight") end
			-- (q3ef3: no soft target existed in the whole fight window, 113 looks, and
			-- the log did not say whether a hard target was held: both now logged.)
			r:Fields("in fight units", {
				softTargetEnemy = function() return GetCVar("SoftTargetEnemy") end,
				softExists = function() return UnitExists("softenemy") end,
				targetExists = function() return UnitExists("target") end,
				targetName = function() return UnitName("target") end,
				targetAttackable = function() return UnitCanAttack("player", "target") end,
				softIsTarget = function() return UnitIsUnit("softenemy", "target") end,
			})
			UnitReads(r, "in fight", "softenemy")
			r:Prompt("Keep fighting and turn a little so other enemies are in front of you, 12 s.", "the box follows the soft target", nil, nil, false)
			local token, scan = SoftPlate()
			r:Log(("  in a fight: soft plate by token %s, by scan %s"):format(tostring(token ~= nil), tostring(scan ~= nil)))
			local sum = Watch(r, "D", 12, { mark = true })
			local looks = sum.ticks.noSoft + sum.ticks.noHard + sum.ticks.same + sum.ticks.other
			if sum.ticks.noSoft == looks then
				r:Log(("  NO soft target in the whole fight window (%d looks, %d events): why is not known; target held at the start: %s"):format(
					looks, sum.events, tostring(UnitExists("target"))))
			else
				r:Verdict(sum.events > 0 or sum.ticks.same + sum.ticks.other > 0, ("a soft target seen in a fight (%d events)"):format(sum.events))
				r:Verdict(sum.picks == 0 or sum.noPlate == 0, ("a plate found by token for every pick in a fight (%d of %d missing)"):format(sum.noPlate, sum.picks))
				r:Verdict(sum.picks == 0 or sum.placedBad == 0, ("the box placed on the right plate in a fight (%d wrong)"):format(sum.placedBad))
			end
			r:Log("look: the kit's BLOCKED count for this step says whether anchoring the box in a fight was refused")
		end },
		{ key = "built", title = "the Soft target row as built", run = function(r)
			if not Steps.Need(r, "outOfFight") then return r:Skip("still in a fight") end
			if tonumber(GetCVar("SoftTargetEnemy")) ~= 3 then
				r:Keep("softEnemy", tostring(GetCVar("SoftTargetEnemy")))
				pcall(SetCVar, "SoftTargetEnemy", "3")
			end
			r:Verdict(tonumber(GetCVar("SoftTargetEnemy")) == 3, "Enable Action Targeting on for the run")
			for _, key in ipairs({ "styleGeneral", "handlePlates", "handlePlateStyle", "plateMarks" }) do r:Set(key, true) end
			r:Set("markOrder", ns.db.markOrder)
			r:Set("softtargetMarkShow", false)
			-- Turned on by its own switch.
			ns.OpenOptions("Nameplate Style")
			local P = ns.platePage
			if not r:Verdict(P and r:WaitStable(function() return P.under and P.under:IsVisible() end, 0.3, 6, 0.1), "the page is up") then return end
			P.Go({ t = "home" })
			r:Sleep(0.3)
			P.pages.home.lines.softtarget.switch:Click()
			r:Sleep(0.3)
			r:Verdict(ns.db.softtargetMarkShow == true and P.LineOn("softtarget"), "its switch turns it on")
			r:Verdict(("," .. tostring(ns.db.markOrder) .. ","):find(",target,softtarget,", 1, true) ~= nil,
				"in the order right under Target (" .. tostring(ns.db.markOrder) .. ")")
			r:Shot("Nameplates > Style, Soft target on", { behind = _G.SettingsPanel })
			P.Go({ t = "smart", line = "softtarget" })
			r:Sleep(0.3)
			r:Shot("the Soft target page", { behind = _G.SettingsPanel })
			P.Go({ t = "home" })
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
			local level = ns.plateMarkCheck.levels.TargetArrow or 0
			if not r:Verdict(level > 0 and ns.softMark.on == true, ("the marks are up here (level %s) and the row listens (%s)"):format(
				Steps.Show(level), tostring(ns.softMark.on))) then return end
			FaceEnemies(r)
			r:Sleep(0.3)
			local plate = SoftPlate()
			local arrow = plate and ns.PlateMarkFrame(plate)
			r:Verdict(arrow and arrow:IsShown() and arrow.styled == "softtarget", "the chevron is on the soft target's plate")
			r:Shot("the gold chevron over your soft target")
			r:Prompt("Turn slowly among enemies for 25 s. Don't target anything.", "the chevron follows your soft target", nil, nil, false)
			local sum = WatchBuilt(r, 25)
			local held = {}
			for i, after in ipairs(sum.held) do held[i] = ("%.2f"):format(after) end
			r:Log(("  %d looks: soft target with a plate %d, mark shown %d (%d%%); %d events, back during a gap %d; let go after: %s s"):format(
				sum.looks, sum.soft, sum.shown, sum.looks > 0 and math.floor(sum.shown * 100 / sum.looks + 0.5) or 0, sum.events, sum.back,
				#held > 0 and table.concat(held, ", ") or "never"))
			r:Verdict(sum.events >= 3 and sum.soft > 0, ("the soft target changed at least 3 times (%d)"):format(sum.events))
			r:Verdict(sum.two == 0, ("never on two plates (%d looks)"):format(sum.two))
			r:Verdict(sum.wrong == 0, ("never on another plate than the soft target's (%d looks)"):format(sum.wrong))
			r:Verdict(sum.missing == 0, ("up whenever a soft target has a plate (%d looks without)"):format(sum.missing))
			local late = 0
			for _, after in ipairs(sum.held) do if after > ns.softMark.HOLD + 0.35 then late = late + 1 end end
			r:Verdict(sum.early == 0 and late == 0, ("lets go about 1.5 s after a loss (%d losses timed, %d early, %d late)"):format(#sum.held, sum.early, late))
		end },
	},
})
