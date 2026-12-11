-- /cine debug prdkill: your personal resource bars through one kill, in
-- CineMode (a player's video, 2026-11-22: both bars vanished as the target
-- died mid-fight, ~25 s, with Personal resource bar on Always). Ledger:
-- Tools/tests/prd-kill.md. One thing to do: kill one mob. Steps:
--   1 ready   CineMode on, the player's Keep up (run 2: health row under 80%
--             in every column, Personal health bar's Always off, power row
--             always up and on Always, Wait at pull off; all put back after),
--             the game's display settings, which frames hold the bars, a shot
--   2 kill    you pull one mob and kill it, then stand still; every 0.1 s the
--             bars, your own nameplate (which frame, shown, alpha, ours,
--             reachable), the display frame and our stand-ins are logged when
--             they change, with every nameplate added / removed; 40 s after
--             the fight for the Calm Timer; a shot at the first drop
--   3 verdict whether the bars dropped while their rows wanted them up, and
--             what the log shows at that moment (which of the ledger's causes)
-- Into CinematicDB.prdKillTestLog. Dev copy only.
local _, ns = ...

local AFTER = 40 -- seconds watched after the fight

-- Run 2: the player's Keep up, from their profile (Caster 2, 2026-11-22).
-- In a fight their health is secret, so the health row's 80% goes to the
-- game's curve on PersonalResourceDisplayFrame (its alpha secret), while
-- our health stand-in is up for 3 s after each health change: the suspect
-- is the power bars let go (both rows' alphas at 1) and so fading with the
-- frame's curve.
local THEIRS = {
	prHealthPrd = 0.8, prHealthPrdCalm = 0, prHealthPrdAlways = 0.8,
	prHealthPrdLinkCalm = true, prHealthPrdLinkAlways = true,
	prPowerPrd = 1, prPowerPrdCalm = 0, prPowerPrdAlways = 1,
	prPowerPrdLinkCalm = true, prPowerPrdLinkAlways = false,
	fightWaitPull = false,
}
local MAX_LINES = 900

local watch -- this run's watcher: { ticker, events, last, lines, drops, ... }

local function Secret(value) return issecretvalue and issecretvalue(value) end
-- A read for the log: "secret", "err", "nil" or the value.
local function Read(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok then return "err" end
	if Secret(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end
local function Method(frame, name)
	if type(frame) ~= "table" or type(frame[name]) ~= "function" then return "-" end
	return Read(frame[name], frame)
end
local function Id(frame)
	if type(frame) ~= "table" then return "none" end
	local ok, name = pcall(frame.GetName, frame)
	if ok and type(name) == "string" and not Secret(name) then return name end
	return tostring(frame):gsub("table: ", "")
end

local function OwnPlate()
	return C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("player")
end
local function Entry(name)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.name == name then return entry end
	end
end
local function EntryAlpha(name)
	local entry = Entry(name)
	return entry and ("%.2f"):format(entry.alpha or -1) or "none"
end

-- The bars that may be drawn: the display frame's and the own plate's.
local function Bars()
	local list = {}
	local display = _G.PersonalResourceDisplayFrame
	if type(display) == "table" then
		for _, field in ipairs({ "PowerBar", "AlternatePowerBar", "ClassFrameContainer", "HealthBarsContainer", "healthbar" }) do
			if type(display[field]) == "table" then list[#list + 1] = { "prd." .. field, display[field] } end
		end
	end
	local plate = OwnPlate()
	local unitFrame = type(plate) == "table" and plate.UnitFrame
	if type(unitFrame) == "table" then
		for _, field in ipairs({ "healthBar", "HealthBarsContainer", "powerBar", "PowerBar", "classPowerBar" }) do
			if type(unitFrame[field]) == "table" then list[#list + 1] = { "plate." .. field, unitFrame[field] } end
		end
	end
	local driver = _G.NamePlateDriverFrame
	if type(driver) == "table" then
		for _, field in ipairs({ "classNamePlatePowerBar", "classNamePlateAlternatePowerBar", "classNamePlateMechanicFrame" }) do
			if type(driver[field]) == "table" then list[#list + 1] = { "driver." .. field, driver[field] } end
		end
	end
	return list
end

-- A bar drawn: visible with some alpha (nil: can't tell, secret).
local function Drawn(bar)
	local okV, visible = pcall(bar.IsVisible, bar)
	if not okV or Secret(visible) then return nil end
	if not visible then return false end
	local okA, alpha = pcall(bar.GetEffectiveAlpha, bar)
	-- (Run 3: a bar's effective alpha came back nil, and the compare killed
	-- every sample of the run.)
	if not okA or Secret(alpha) or type(alpha) ~= "number" then return nil end
	return alpha > 0.05
end

local function BarLine(bar)
	return ("vis %s alpha %s eff %s ignore %s parent %s"):format(Method(bar, "IsVisible"), Method(bar, "GetAlpha"),
		Method(bar, "GetEffectiveAlpha"), Method(bar, "IsIgnoringParentAlpha"),
		Id(select(2, pcall(bar.GetParent, bar))))
end

local function Fighting()
	return InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
end

-- The state now, one line, and whether the power / health bars are drawn.
local function State()
	local plate = OwnPlate()
	local unitFrame = type(plate) == "table" and plate.UnitFrame
	local display = _G.PersonalResourceDisplayFrame
	local power, health = {}, {}
	local parts = {}
	for _, item in ipairs(Bars()) do
		local name, bar = item[1], item[2]
		local drawn = Drawn(bar)
		local isPower = not (name:find("ealth") or name:find("healthbar"))
		local into = isPower and power or health
		if drawn == true then into.up = true elseif drawn == nil then into.unknown = true end
		-- (Shown but taking the display frame's fade, secret or under 1: the
		-- power bar then goes with the health bar's curve.)
		if isPower and name:sub(1, 4) == "prd." then
			local okV, visible = pcall(bar.IsVisible, bar)
			local okI, ignore = pcall(bar.IsIgnoringParentAlpha, bar)
			local okA, alpha = pcall(display.GetAlpha, display)
			if okV and not Secret(visible) and visible and okI and not Secret(ignore) and not ignore
				and okA and (Secret(alpha) or type(alpha) == "number" and alpha < 0.99) then
				into.follows = true
			end
		end
		parts[#parts + 1] = name .. " " .. BarLine(bar)
	end
	local target = UnitExists("target") and (ns.Flag(UnitIsDeadOrGhost("target")) and "dead" or "alive") or "none"
	local line = ("fight %s target %s | stand-ins: health %s power %s mana %s, display entry %s | plate %s shown %s alpha %s"
		.. " uf %s alpha %s ours %s reach %s ctx %s | prd shown %s vis %s alpha %s | %s"):format(
		tostring(Fighting()), target,
		EntryAlpha("CinematicPersonalResource"), EntryAlpha("CinematicPersonalPower"), EntryAlpha("CinematicPersonalMana"),
		EntryAlpha("PersonalResourceDisplayFrame"),
		Id(plate), Method(plate, "IsShown"), Method(plate, "GetAlpha"),
		Id(unitFrame), Method(unitFrame, "GetAlpha"),
		tostring(type(unitFrame) == "table" and unitFrame.cinematicAlpha), tostring(plate and ns.Reachable(plate)),
		Method(plate, "CanBeAccessedInContext"),
		Method(display, "IsShown"), Method(display, "IsVisible"), Method(display, "GetAlpha"),
		table.concat(parts, "; "))
		.. " | ours: " .. (ns.DescribePersonalPower and select(2, pcall(ns.DescribePersonalPower)) or "-")
	return line, power, health
end

local function Say(r, text)
	if not watch or watch.lines >= MAX_LINES then return end
	watch.lines = watch.lines + 1
	r:Log(("%6.2f %s"):format(GetTime() - watch.started, text))
end

local function StopWatch()
	if not watch then return end
	if watch.ticker then watch.ticker:Cancel() end
	if watch.events then watch.events:UnregisterAllEvents() end
	watch = nil
end

local function Sample(r)
	local line, power, health = State()
	if line ~= watch.last then
		watch.last = line
		Say(r, "state " .. line)
	end
	-- (A drop: a bar its row wants up isn't drawn. Power: its stand-in at 1.
	-- Health: its stand-in at 1.)
	local powerEntry, healthEntry = Entry("CinematicPersonalPower"), Entry("CinematicPersonalResource")
	local wantPower = powerEntry and (powerEntry.alpha or 0) >= 0.99
	local wantHealth = healthEntry and (healthEntry.alpha or 0) >= 0.99
	local now = GetTime()
	for kind, bars in pairs({ power = { power, wantPower }, health = { health, wantHealth } }) do
		local drawn = bars[1]
		local down = bars[2] and (drawn.follows or not drawn.up and not drawn.unknown)
		if down and not watch.down[kind] then
			watch.down[kind] = now
			watch.drops[#watch.drops + 1] = { kind = kind, at = now - watch.started, fight = Fighting(), line = line,
				follows = drawn.follows }
			Say(r, ("DROP %s bar %s while its row wants it up (fight %s)"):format(kind,
				drawn.follows and "let go, fading with the display frame (secret or under 1)" or "not drawn",
				tostring(Fighting())))
		elseif not down and watch.down[kind] then
			Say(r, ("BACK %s bar drawn again after %.1f s"):format(kind, now - watch.down[kind]))
			watch.down[kind] = nil
		end
	end
end

local function StartWatch(r)
	StopWatch()
	watch = { started = GetTime(), lines = 0, down = {}, drops = {}, plates = {}, ownPlates = {}, errs = {} }
	watch.ticker = C_Timer.NewTicker(0.1, function()
		if not watch then return end
		local ok, err = pcall(Sample, r)
		-- (Run 2 went quiet at 52 s: the sample's error, said once each.)
		if not ok and not watch.errs[tostring(err)] then
			watch.errs[tostring(err)] = true
			Say(r, "SAMPLE ERROR " .. tostring(err))
		end
	end)
	local events = CreateFrame("Frame")
	for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
		"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "CVAR_UPDATE" }) do
		pcall(events.RegisterEvent, events, event)
	end
	events:SetScript("OnEvent", function(_, event, unit)
		if not watch then return end
		if event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
			local plate = C_NamePlate.GetNamePlateForUnit(unit)
			local uf = type(plate) == "table" and plate.UnitFrame
			local isPlayer = ns.Flag(UnitIsUnit(unit, "player"))
			local was = plate and watch.plates[plate]
			if plate and event == "NAME_PLATE_UNIT_ADDED" then
				watch.plates[plate] = isPlayer and "player" or tostring(unit)
				if isPlayer then watch.ownPlates[plate] = true end
			end
			-- (Your own plate's, and the target's, always; others only near a drop.)
			Say(r, ("%s %s%s plate %s (last held %s) uf alpha %s ours %s reach %s"):format(
				event == "NAME_PLATE_UNIT_ADDED" and "ADDED" or "REMOVED", tostring(unit), isPlayer and " (YOU)" or "",
				Id(plate), tostring(was), Method(uf, "GetAlpha"), tostring(type(uf) == "table" and uf.cinematicAlpha),
				tostring(plate and ns.Reachable(plate))))
		elseif event == "CVAR_UPDATE" then
			if type(unit) == "string" and unit:lower():find("nameplate") then
				Say(r, "CVAR " .. unit .. " = " .. tostring(GetCVar(unit)))
			end
		else
			Say(r, event)
		end
	end)
	watch.events = events
end

local CVARS = { "nameplateShowSelf", "NameplatePersonalShowAlways", "NameplatePersonalShowInCombat",
	"NameplatePersonalShowWithTarget", "NameplatePersonalHideDelaySeconds", "nameplateShowAll" }

-- Step "border" (a player's report, 2026-12-10, v2.1.49 Forever): with the
-- Personal Resource Style page's custom border, the bars faded out of a fight
-- in CineMode but their dark backdrop and outline (our skin: PersonalStyle.lua
-- MakeSkin, a child frame of each bar) stayed drawn. Their look, set here.
local THEIR_LOOK = {
	prdStyle = true, prdBorder = "custom", prdTexture = "castbar", prdGradient = "shade",
	prdPowerGradient = "shade", prdHealthWidth = 0.75, prdPowerWidth = 0.75, prdPowerHeight = 0.5,
}

-- Our skins on a bar: its child frames with our skin's back and border.
local function Skins(bar)
	local list = {}
	if type(bar) ~= "table" or not bar.GetChildren then return list end
	for _, child in ipairs({ bar:GetChildren() }) do
		if type(child) == "table" and child.back and child.border then list[#list + 1] = child end
	end
	return list
end

-- One frame's alpha line: own, effective, ignore parent, shown, drawn.
local function AlphaLine(frame)
	return ("shown %s vis %s alpha %s eff %s ignore %s"):format(Method(frame, "IsShown"), Method(frame, "IsVisible"),
		Method(frame, "GetAlpha"), Method(frame, "GetEffectiveAlpha"), Method(frame, "IsIgnoringParentAlpha"))
end

-- The bars, their holder and each skin (with its back and border), logged.
local function LogBars(r, label)
	local display = _G.PersonalResourceDisplayFrame
	if type(display) ~= "table" then return r:Log(label .. ": no PersonalResourceDisplayFrame") end
	r:Log(("%s: display %s"):format(label, AlphaLine(display)))
	local holder = display.HealthBarsContainer
	local health = holder and holder.healthBar or display.healthbar or display.healthBar
	for _, item in ipairs({ { "holder", holder }, { "health", health }, { "power", display.PowerBar } }) do
		local name, bar = item[1], item[2]
		if type(bar) == "table" then
			r:Log(("  %s %s (parent %s)"):format(name, AlphaLine(bar), Id(select(2, pcall(bar.GetParent, bar)))))
			local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
			if fill then r:Log(("    fill alpha %s"):format(Method(fill, "GetAlpha"))) end
			for i, skin in ipairs(Skins(bar)) do
				r:Log(("    skin%d %s; back alpha %s shown %s; border %s"):format(i, AlphaLine(skin),
					Method(skin.back, "GetAlpha"), Method(skin.back, "IsShown"), AlphaLine(skin.border)))
			end
		end
	end
	r:Log(("  entries: display %s, health stand-in %s, power stand-in %s"):format(EntryAlpha("PersonalResourceDisplayFrame"),
		EntryAlpha("CinematicPersonalResource"), EntryAlpha("CinematicPersonalPower")))
	if ns.DescribePersonalPower then r:Log("  ours: " .. tostring(select(2, pcall(ns.DescribePersonalPower)))) end
end

-- A probe of the engine: does a parent's alpha from the game's secret
-- health curve (0 at full health) reach a child FRAME, or only the parent's
-- own textures? Red square: the parent's texture; blue: a child frame's.
local probe
local function SecretFadeProbe(r, how)
	if not probe then
		probe = CreateFrame("Frame", nil, UIParent)
		probe:SetSize(60, 60)
		-- (Low left, clear of full-screen panels: q5f92's probe at the middle was
		-- under Controller Forever's welcome window in every shot.)
		probe:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 80, 260)
		probe:SetFrameStrata("TOOLTIP")
		local red = probe:CreateTexture(nil, "ARTWORK")
		red:SetPoint("LEFT")
		red:SetSize(28, 60)
		red:SetColorTexture(1, 0, 0, 1)
		probe.child = CreateFrame("Frame", nil, probe)
		probe.child:SetPoint("RIGHT")
		probe.child:SetSize(28, 60)
		local blue = probe.child:CreateTexture(nil, "ARTWORK")
		blue:SetAllPoints()
		blue:SetColorTexture(0, 0.4, 1, 1)
	end
	probe:Show()
	if how == "secret" then
		local curve = C_CurveUtil and C_CurveUtil.CreateCurve and C_CurveUtil.CreateCurve()
		if not curve then return r:Log("probe: no C_CurveUtil.CreateCurve on this client") end
		curve:SetType(Enum.LuaCurveType.Linear)
		curve:AddPoint(0, 0)
		curve:AddPoint(1, 0)
		local ok, err = pcall(function() probe:SetAlpha(UnitHealthPercent("player", true, curve)) end)
		r:Log(("probe secret SetAlpha: ok %s %s; parent %s; child %s"):format(tostring(ok), ok and "" or tostring(err),
			AlphaLine(probe), AlphaLine(probe.child)))
	else
		probe:SetAlpha(0)
		r:Log(("probe plain SetAlpha(0): parent %s; child %s"):format(AlphaLine(probe), AlphaLine(probe.child)))
	end
end

ns.TestKit.Define({
	name = "prdkill",
	key = "prdKillTest",
	title = "Resource bars through a kill",
	about = "your personal resource bars, own nameplate and our stand-ins logged through one kill in CineMode",
	needs = "One mob to kill that hits you",
	settings = { "personalResources", "prdKeepUp", "prHealthPrd", "prHealthPrdLinkCalm", "prHealthPrdLinkAlways",
		"prPowerPrd", "prPowerPrdLinkCalm", "prPowerPrdLinkAlways", "prPowerPrdAlways", "fightWaitPull" },
	cvars = CVARS,
	cineMode = true,
	gamepad = false,
	context = function()
		return ("Always on Personal resource bar was %s, on Personal health bar %s, In combat on it %s, enemy %s, "
			.. "calmTime %s, fightWaitPull %s, "
			.. "Keep up health %s/%s/%s power %s/%s/%s"):format(
			tostring(ns.IsCineShowOn("prdpower")), tostring(ns.IsCineShowOn("prd")),
			tostring(ns.db.combatShow and ns.db.combatShow.prd), tostring(ns.db.enemyShow and ns.db.enemyShow.prd),
			tostring(ns.db.calmTime),
			tostring(ns.db.fightWaitPull), tostring(ns.db.prHealthPrd), tostring(ns.db.prHealthPrdCalm),
			tostring(ns.db.prHealthPrdAlways), tostring(ns.db.prPowerPrd), tostring(ns.db.prPowerPrdCalm),
			tostring(ns.db.prPowerPrdAlways))
	end,
	putBack = function(extra)
		local said = {}
		if extra.prdpowerShow ~= nil then
			ns.db.cineShow.prdpower = extra.prdpowerShow ~= "<nil>" and extra.prdpowerShow or nil
			if ns.ForgetCombatShown then ns.ForgetCombatShown() end
			said[#said + 1] = "Personal resource bar's Always put back"
		end
		for _, list in ipairs({ "combatShow", "enemyShow" }) do
			local was = extra[list .. "Prd"]
			if was ~= nil and type(ns.db[list]) == "table" then
				ns.db[list].prd = was ~= "<nil>" and was or nil
				said[#said + 1] = list .. ".prd put back"
			end
		end
		if extra.prdShow ~= nil then
			ns.db.cineShow.prd = extra.prdShow ~= "<nil>" and extra.prdShow or nil
			if ns.ForgetCombatShown then ns.ForgetCombatShown() end
			said[#said + 1] = "Personal health bar's Always put back"
		end
		if extra.cineTurnedOn and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
			pcall(Cinematic_ToggleCineMode)
			said[#said + 1] = "CineMode off again"
		end
		return #said > 0 and table.concat(said, ", ") or "nothing of its own"
	end,
	finish = function() StopWatch() end,
	steps = {
		{ key = "ready", title = "CineMode on, the player's Keep up", run = function(r)
			r:Set("personalResources", true)
			r:Set("prdKeepUp", true)
			for key, value in pairs(THEIRS) do r:Set(key, value) end
			if ns.IsCineShowOn("prd") then
				r:Keep("prdShow", ns.db.cineShow.prd)
				ns.db.cineShow.prd = false
				if ns.ForgetCombatShown then ns.ForgetCombatShown() end
				r:Log("unticked Always on Personal health bar (put back after)")
			end
			-- (Run 3: theirs off in fights and with an enemy target too, so the
			-- fight doesn't keep the health row up: run 2 had them on.)
			for _, list in ipairs({ "combatShow", "enemyShow" }) do
				if type(ns.db[list]) == "table" and ns.db[list].prd ~= false then
					r:Keep(list .. "Prd", ns.db[list].prd)
					ns.db[list].prd = false
					r:Log("set " .. list .. ".prd = false (put back after)")
				end
			end
			if ns.ForgetCombatShown then ns.ForgetCombatShown() end
			if not ns.IsCineShowOn("prdpower") then
				r:Keep("prdpowerShow", ns.db.cineShow.prdpower)
				ns.db.cineShow.prdpower = true
				if ns.ForgetCombatShown then ns.ForgetCombatShown() end
				r:Log("ticked Always on Personal resource bar (put back after)")
			end
			if not ns.IsCineModeOn() then
				r:Keep("cineTurnedOn", true)
				Cinematic_ToggleCineMode()
				r:Sleep(1)
			end
			r:Verdict(ns.IsCineModeOn(), "CineMode on")
			r:Verdict(ns.IsCineShowOn("prdpower"), "Personal resource bar on Always")
			r:Verdict(not ns.IsCineShowOn("prd"), "Personal health bar not on Always (theirs)")
			r:Verdict(ns.db.combatShow and ns.db.combatShow.prd == false, "Personal health bar off In combat (theirs)")
			local selfOn = GetCVar("nameplateShowSelf")
			r:Verdict(selfOn ~= "0", "the game's Personal Resource Display is on (nameplateShowSelf " .. tostring(selfOn) .. ")")
			r:Fields("display settings", {
				ShowAlways = function() return GetCVar("NameplatePersonalShowAlways") end,
				InCombat = function() return GetCVar("NameplatePersonalShowInCombat") end,
				WithTarget = function() return GetCVar("NameplatePersonalShowWithTarget") end,
				HideDelay = function() return GetCVar("NameplatePersonalHideDelaySeconds") end,
			})
			r:Probe("own nameplate", function() return Id(OwnPlate()) end)
			r:Probe("PersonalResourceDisplayFrame shown",
				function() return _G.PersonalResourceDisplayFrame and _G.PersonalResourceDisplayFrame:IsShown() end)
			for _, item in ipairs(Bars()) do r:Log("bar " .. item[1] .. ": " .. BarLine(item[2])) end
			if ns.DescribePersonalPower then r:Log("ours: " .. ns.DescribePersonalPower()) end
			r:Sleep(1.5)
			local line = State()
			r:Log("state " .. line)
			r:Shot("your bars before the fight", { behind = _G.PersonalResourceDisplayFrame })
		end },
		{ key = "kill", title = "kill one mob", run = function(r)
			StartWatch(r)
			r:WaitFor("Pull one mob and kill it, let it hit you a few times",
				{ check = function() return Fighting() and "fighting" end })
			r:Prompt("Kill it, then stand still", "The test watches by itself until 40 s after the fight.")
			local shot, fightEnd = false, nil
			while true do
				if not shot and watch and #watch.drops > 0 then
					shot = true
					r:Shot("the first drop: " .. watch.drops[1].kind .. " bar", { behind = _G.PersonalResourceDisplayFrame })
					if ns.DescribePersonalPower then r:Log("ours at the drop: " .. ns.DescribePersonalPower()) end
				end
				if not Fighting() then
					if not fightEnd then
						fightEnd = GetTime()
						r:Prompt("Fight over: stand still", "Watching the Calm Timer by itself.", AFTER)
					end
					if GetTime() - fightEnd >= AFTER then break end
				elseif fightEnd then
					fightEnd = nil
					r:Prompt("Back in a fight: kill it, then stand still", "The test watches by itself.", nil)
				end
				r:Sleep(0.5)
			end
			if ns.DescribePersonalPower then r:Log("ours at the end: " .. ns.DescribePersonalPower()) end
			r:Shot("40 s after the fight", { behind = _G.PersonalResourceDisplayFrame })
		end },
		{ key = "verdict", title = "what the log shows", run = function(r)
			local drops = watch and watch.drops or {}
			local swapped = 0
			for _ in pairs(watch and watch.ownPlates or {}) do swapped = swapped + 1 end
			r:Log(("own nameplate frames seen for you during the run: %d"):format(swapped))
			if #drops == 0 then
				r:Verdict(true, "no drop: the bars stayed drawn whenever their rows wanted them (didn't reproduce)")
			end
			for _, drop in ipairs(drops) do
				r:Verdict(false, ("%s bar dropped at %.1f s (%s%s) while its row wanted it up: %s"):format(drop.kind, drop.at,
					drop.fight and "in the fight" or "after the fight",
					drop.follows and ", let go: fading with the display frame" or "", drop.line))
			end
			StopWatch()
		end },
		{ key = "border", title = "custom border: does the backdrop fade with the bars in CineMode", run = function(r)
			ns.debugNoCopyWindow = true
			r:Set("personalResources", true)
			for key, value in pairs(THEIR_LOOK) do r:Set(key, value) end
			if ns.RefreshPersonalStyle then ns.RefreshPersonalStyle() end
			local selfOn = GetCVar("nameplateShowSelf")
			r:Require(selfOn ~= "0", "the game's Personal Resource Display is on (nameplateShowSelf " .. tostring(selfOn) .. ")")
			r:Require(not Fighting(), "out of a fight")
			r:Sleep(1)
			local display = _G.PersonalResourceDisplayFrame
			local holder = display and display.HealthBarsContainer
			local health = holder and holder.healthBar
			r:Verdict(#Skins(health) > 0 and #Skins(display and display.PowerBar) > 0,
				("our skin on both bars (health %d, power %d)"):format(#Skins(health), #Skins(display and display.PowerBar)))
			LogBars(r, "CineMode off")
			r:Shot("bars up, custom border, CineMode off")
			-- (CineMode on, the state the player plays in: the row fades at rest.)
			r.cineAllowed = true
			if not ns.IsCineModeOn() then Cinematic_ToggleCineMode() end
			local waitStart = GetTime()
			r:WaitFor("Hands off: stand still out of a fight while the bars fade", { handsOff = true, seconds = 30,
				check = function()
					local e = Entry("PersonalResourceDisplayFrame")
					if e and type(e.alpha) == "number" and e.alpha < 0.05 then return "faded" end
					return GetTime() - waitStart > 30 and "not faded after 30 s"
				end })
			r:Sleep(2) -- (the fade's tail)
			local entry = Entry("PersonalResourceDisplayFrame")
			r:Verdict(entry and (entry.alpha or 1) < 0.05, "the display's row faded out: " .. EntryAlpha("PersonalResourceDisplayFrame"))
			LogBars(r, "CineMode on, faded")
			r:Shot("faded: the bars' dark backdrop and outline should be gone too")
			-- (The engine: does a secret-curve alpha reach a child frame?)
			SecretFadeProbe(r, "secret")
			r:Shot("probe, secret alpha 0: red = the parent's texture, blue = a child frame's (gone = faded)")
			SecretFadeProbe(r, "plain")
			r:Shot("probe, plain alpha 0: both should be gone")
			if probe then probe:Hide() end
			if ns.IsCineModeOn() then Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
	},
})

-- /cine debug prdlogin: the PRD's Keep up right after a login (the user's
-- report 2026-12-11: on login the PRD stayed up out of combat, though its
-- rows' Out of combat columns were Off; In combat Always, In Calm Timer
-- < 100%). Suspects (code, Frames.lua ns.AfterFightCause): the Calm Timer
-- window open at login - PLAYER_ALIVE at login setting resurrectRecovering
-- (held till health AND mana are full), or a "health"/"fall"/"lifetap"
-- stamp - so the In Calm Timer column (< 100%) keeps a not-full bar up.
-- Ledger: Tools/tests/prd-login.md. One thing to do: log out and back in.
-- Steps:
--   1 setup   the rows as in the report (put back after), the logins
--             recorded so far, now's reasons per PRD frame, then a Log out
--             button; log back in on this character
--   2 login   what the login did: every login-time event with its time and
--             the Calm Timer's cause then; each PRD frame's Keep up answer
--             and reasons at +0.5/+3/+10/+30 s; CineMode on, a shot.
--             FAIL when a PRD row is kept up out of combat by the Calm
--             Timer with no fight, fall or death before the login.
-- Into CinematicDB.prdLoginTestLog. Dev copy only.
local PRD_NAMES = { "PersonalResourceDisplayFrame", "CinematicPersonalResource", "CinematicPersonalPower",
	"CinematicPersonalMana" }
-- The report's rows: In combat Always, In Calm Timer < 100% (not full),
-- Out of combat Off, columns unlinked; Fade to Off; Wait at pull on.
local REPORT = {
	prHealthPrd = 1, prHealthPrdCalm = 0.99, prHealthPrdAlways = 0,
	prHealthPrdLinkCalm = false, prHealthPrdLinkAlways = false, prHealthPrdFade = 0,
	prPowerPrd = 1, prPowerPrdCalm = 0.99, prPowerPrdAlways = 0,
	prPowerPrdLinkCalm = false, prPowerPrdLinkAlways = false,
	fightWaitPull = true,
}
local SNAP_AT = { 0.5, 3, 10, 30 }

-- Every load's first 30 s, recorded from the file's load (before the kit's
-- run picks up after the login, 2 s in): the events that can open the Calm
-- Timer, with its cause at each. Rare events, 30 s only: next to no cost.
-- (CinematicDB.prdLoginTrace: the last 4 loads.)
local trace
local function Now() return trace and ("+%.1f"):format(GetTime() - trace.loadAt) or "?" end
local function Cause()
	if not ns.AfterFightCause then return "no AfterFightCause" end
	local ok, cause, ago = pcall(ns.AfterFightCause)
	if not ok then return "error " .. tostring(cause) end
	return tostring(cause) .. (ago and (" %.1fs ago"):format(ago) or "")
end
local function Num(value)
	if issecretvalue and issecretvalue(value) then return "secret" end
	return tostring(value)
end
local function Vitals()
	return ("health %s/%s mana %s/%s power %s/%s dead %s combat %s fallCause %s calmTime %s"):format(
		Num(UnitHealth("player")), Num(UnitHealthMax("player")), Num(UnitPower("player", 0)), Num(UnitPowerMax("player", 0)),
		Num(UnitPower("player")), Num(UnitPowerMax("player")), Num(UnitIsDeadOrGhost("player")),
		tostring(InCombatLockdown()), tostring(ns.lastFallDamageCause), tostring(ns.db and ns.db.calmTime))
end
-- Each PRD frame: its alpha, its Keep up answer now and the reasons.
local function Frames()
	local out = {}
	local fighting = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
	local afterFight = not fighting and ns.AfterFightCause ~= nil and ns.AfterFightCause() ~= nil
	for _, name in ipairs(PRD_NAMES) do
		for _, entry in ipairs(ns.managed or {}) do
			if entry.name == name then
				local ok, up = pcall(ns.KeepYourFrameUp, "prdWhenNotFull", entry, afterFight, fighting)
				local why = {}
				if ns.YourFrameWhy then
					pcall(ns.YourFrameWhy, "prdWhenNotFull", entry, afterFight, fighting, function(status, text)
						why[#why + 1] = tostring(status) .. ": " .. tostring(text)
					end)
				end
				out[#out + 1] = ("%s [%s] alpha %s, kept up %s (afterFight %s) | %s"):format(name, tostring(entry.group),
					Num(entry.alpha), ok and tostring(up) or ("error " .. tostring(up)), tostring(afterFight),
					table.concat(why, " / "))
			end
		end
	end
	if #out == 0 then out[1] = "no PRD frame in ns.managed" end
	return out
end
local function Add(text)
	if not trace then return end
	local lines = trace.lines
	if #lines < 200 then lines[#lines + 1] = Now() .. " " .. text end
end
do
	local recorder = CreateFrame("Frame")
	for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_DEAD",
		"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
		recorder:RegisterEvent(event)
	end
	recorder:RegisterUnitEvent("UNIT_HEALTH", "player")
	recorder:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	local lastHealthCause
	recorder:SetScript("OnEvent", function(self, event, a, b, c)
		if not trace then
			trace = { loadAt = GetTime(), at = date("%H:%M:%S"), lines = {} }
		end
		if event == "PLAYER_LOGIN" then
			-- (Saved variables are in by now: kept from here.)
			if not CinematicDB then return end
			CinematicDB.prdLoginTrace = CinematicDB.prdLoginTrace or {}
			local list = CinematicDB.prdLoginTrace
			table.insert(list, 1, trace)
			while #list > 4 do table.remove(list) end
			for _, at in ipairs(SNAP_AT) do
				C_Timer.After(at, function()
					Add(("snapshot +%ss: calm cause %s; %s"):format(at, Cause(), Vitals()))
					for _, line in ipairs(Frames()) do Add("  " .. line) end
					if at == SNAP_AT[#SNAP_AT] then self:UnregisterAllEvents() end
				end)
			end
		end
		if event == "UNIT_HEALTH" then
			-- (Only when the cause changes: health ticks are many.)
			local cause = Cause()
			if cause:match("^%a+") ~= lastHealthCause then
				lastHealthCause = cause:match("^%a+")
				Add(("UNIT_HEALTH: calm cause %s; %s"):format(cause, Vitals()))
			end
			return
		end
		if event == "UNIT_SPELLCAST_SUCCEEDED" then
			Add(("cast %s: calm cause %s"):format(tostring(c), Cause()))
			return
		end
		if event == "PLAYER_ENTERING_WORLD" then
			Add(("PLAYER_ENTERING_WORLD login %s reload %s: calm cause %s; %s"):format(tostring(a), tostring(b), Cause(), Vitals()))
			return
		end
		Add(("%s: calm cause %s; %s"):format(event, Cause(), Vitals()))
	end)
end

local function LogTrace(r, entry, label)
	r:Log(("%s: load at %s, %d lines"):format(label, tostring(entry.at), #entry.lines))
	for _, line in ipairs(entry.lines) do r:Log("  " .. line) end
end

ns.TestKit.Define({
	name = "prdlogin",
	key = "prdLoginTest",
	title = "PRD Keep up at login",
	about = "the PRD's Keep up rows right after a login: Out of combat Off should leave it faded",
	needs = "Log out and back in on the same character when the box asks",
	gamepad = false,
	settings = (function()
		local keys = {}
		for key in pairs(REPORT) do keys[#keys + 1] = key end
		table.sort(keys)
		return keys
	end)(),
	context = function()
		return ("prdKeepUp %s, calmTime %s, class %s"):format(tostring(ns.db.prdKeepUp), tostring(ns.db.calmTime),
			tostring(select(2, UnitClass("player"))))
	end,
	steps = {
		{ key = "setup", title = "the report's rows, then log out and back in", run = function(r)
			for key, value in pairs(REPORT) do r:Set(key, value) end
			for i, entry in ipairs(CinematicDB.prdLoginTrace or {}) do
				LogTrace(r, entry, ("load %d back"):format(i - 1))
			end
			r:Log(("now: calm cause %s; %s"):format(Cause(), Vitals()))
			for _, line in ipairs(Frames()) do r:Log("  " .. line) end
			r:WaitFor("Click Log out, then log back in on this character (the test picks up by itself)",
				{ buttons = { { kind = "logout" } } })
		end },
		{ key = "login", title = "what the login did, the PRD in CineMode", run = function(r)
			-- (The trace's 30 s snapshot: wait for it.)
			local entry = CinematicDB.prdLoginTrace and CinematicDB.prdLoginTrace[1]
			r:WaitFor("Hands off: recording the first 30 s after the login", { handsOff = true, seconds = 30,
				check = function() return (not entry or GetTime() - entry.loadAt >= SNAP_AT[#SNAP_AT] + 1) and "done" end })
			if not entry then return r:Fail("no login recorded (the recorder didn't run)") end
			LogTrace(r, entry, "this login")
			-- (The verdict: a PRD frame kept up in the first snapshots, out of
			-- combat, with the Calm Timer open by no fight before it.)
			local kept, cause
			for _, line in ipairs(entry.lines) do
				local c = line:match("^%S+ snapshot %+[%d.]+s: calm cause (%S+)")
				if c then cause = c end
				if line:find("kept up true") and cause and cause ~= "nil" and cause ~= "fight" then
					kept = kept or ("%s (calm cause %s)"):format(line:match("^%S+%s+(%S+)") or "?", cause)
				end
			end
			r:Verdict(not kept, kept and ("a PRD frame kept up after the login by the Calm Timer: " .. kept)
				or "no PRD frame kept up by the Calm Timer after the login")
			-- (CineMode on, the state the player plays in: the shot shows it.)
			r.cineAllowed = true
			if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
			r:Sleep(2)
			r:Log(("CineMode on, now: calm cause %s; %s"):format(Cause(), Vitals()))
			local keptNow
			for _, line in ipairs(Frames()) do
				r:Log("  " .. line)
				if line:find("kept up true") then keptNow = keptNow or line:match("^(%S+)") end
			end
			-- (In CineMode, out of combat, a minute and more from any fight:
			-- the Out of combat column (Off) is what goes, nothing up. q4a39
			-- had the power bar up here, at alpha 1, cause resurrect.)
			-- (Cause() is text: "nil" when the window is shut. q492d checked
			-- it against nil and failed a passing run.)
			r:Verdict(Cause() == "nil" and not keptNow, ("CineMode on after the login: calm cause %s, kept up %s"):format(
				Cause(), tostring(keptNow or "none")))
			-- (No behind=: its panel shows even with the bar faded.)
			r:Shot("CineMode on after the login: the PRD should be faded")
			if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
	},
})
