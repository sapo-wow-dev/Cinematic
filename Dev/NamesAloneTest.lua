-- /cine debug namesalone: names with the Nameplates page off (Effects.lua
-- ns.NamesAlone, fix card Tools/audits/2026-12-12-names-without-nameplates.md,
-- ledger Tools/tests/names-without-nameplates.md). Open world, two or more
-- mobs in view. Two actions: target a mob, later attack it. Steps:
--   1 line     the Names page with names held back (a player from before): its
--              line and Show names button up, clear of the rest; pressed, the
--              page still up, the line gone, the plates held for names; shots
--   2 ownoff   your own enemy plates off, CineMode on: waits for you to target
--              a mob. Its name shows, its bar doesn't, the other plates show
--              neither; shots
--   3 ownon    your own enemy plates on: name and bar both; shot
--   4 fight    your own off again, then you attack it: in the fight its name
--              still shows, and no plate shows a bar; shot
--   5 over     the fight over, CineMode off: the game's enemy plates setting
--              is off again, names no longer on their own; shot
--   6 follow   the Nameplates page on, Respect Blizzard setting ticked on its
--              tabs (Plates/FollowGame.lua): your enemy plates off, no bar
--              shows, target or not; the game's three nameplate keys, pressed
--              by the test (their own code), turn your own over and say so,
--              the target's bar with them; in a fight (you attack again) the
--              name the game writes shows with no bar, and the keys work there
--              too; with a group member's plate in view the friendly key hides
--              and shows its bar with the box ticked, and with it unticked
--              says the right thing and the bar stays (skipped without one);
--              in the fight the held back plates are read for clicks, and
--              whether this client lets plate settings change there is logged;
--              the enemy Names rows emptied in that fight: your target keeps
--              its name, no other plate shows one; ticked again, a shot of
--              the others' (2026-12-16);
--              CineMode off, your own as the keys left them; shots
--   7 truth    read only (Tools/follow-game-logic-plan.md, "Probes first"):
--              a mob targeted, your own enemy plates and NPC names each on or
--              off (four combos), the Respect Blizzard boxes ticked, then
--              unticked: what the game draws with CineMode off (shots) and
--              what we draw with it on (levels, shots); then the game's
--              "Target's name" option (UnitNameFocused) 0 and 1 with plates
--              and names off. Settles what shows for plate off + name on.
--   8 friendkey the friendly nameplate key with any friendly player in view, CineMode
--              on and off: their bars go and come back with it
-- Everything changed is put back at the end. Into CinematicDB.namesAloneTestLog.
-- Dev copy only.
local _, ns = ...

-- Your own game settings the bars go by, set for the run (yours back after).
local ENEMIES = "nameplateShowEnemies"
local FRIENDS = "nameplateShowFriendlyPlayers"
local OWN = { ENEMIES, "nameplateShowAll", FRIENDS }

-- The game's nameplate keys: their own lines (Forever's Bindings_Camelot.xml),
-- named as the game names them, so the stack reads as a press's. (Not
-- RunBinding: forbidden to addons, rule forever.keys.runbinding-forbidden.)
local KEY_SETTINGS = { NAMEPLATES = { "ENEMY", ENEMIES }, FRIENDNAMEPLATES = { "FRIENDLY", FRIENDS },
	ALLNAMEPLATES = { "ALL", ENEMIES, FRIENDS } }
local KEY_CODE = {}
for key, each in pairs(KEY_SETTINGS) do
	KEY_CODE[key] = loadstring(("local side, a, b = %q, %q, %q "
		.. "local on = not Settings.GetValue(a) or not Settings.GetValue(b) "
		.. "Settings.SetValue(a, on) if b ~= a then Settings.SetValue(b, on) end "
		.. "UIErrorsFrame:AddMessage(_G['NAMEPLATES_MESSAGE_' .. side .. (on and '_ON' or '_OFF')], 1, 1, 0) return 1"):format(
		each[1], each[2], each[3] or each[2]), key)
end
local said = {}
local function WatchWords()
	said.last, said.count, said.plates = nil, 0, nil
	if said.hooked then return end
	said.hooked = true
	hooksecurefunc(UIErrorsFrame, "AddMessage", function(_, text)
		if not (issecretvalue and issecretvalue(text)) then
			said.last, said.count = text, (said.count or 0) + 1
			-- (The game's own line after it in a fight, "You are facing the wrong way!", took "last" in run qb433: the
			-- message of the key is the last of the NAMEPLATES_MESSAGE_ ones.)
			for _, each in pairs(KEY_SETTINGS) do
				if text == _G["NAMEPLATES_MESSAGE_" .. each[1] .. "_ON"] or text == _G["NAMEPLATES_MESSAGE_" .. each[1] .. "_OFF"] then
					said.plates = text
				end
			end
		end
	end)
end

local function Known(value)
	return not (issecretvalue and issecretvalue(value))
end
local function Value(cvar)
	local ok, v = pcall(GetCVar, cvar)
	return ok and v ~= nil and tostring(v) or nil
end
-- Your own value: while CineMode holds a setting, the one saved to come back.
local function Own(cvar)
	local saved = ns.db.savedCVars[cvar]
	if saved ~= nil then return tostring(saved) end
	return Value(cvar)
end
local function SetOwn(cvar, value)
	if ns.db.savedCVars[cvar] ~= nil then ns.db.savedCVars[cvar] = value else pcall(SetCVar, cvar, value) end
end

-- A region's alpha as drawn (its parents' too), or nil unread.
local function Drawn(region)
	if not (region and region.GetAlpha) then return nil end
	local ok, alpha
	if region.GetEffectiveAlpha then ok, alpha = pcall(region.GetEffectiveAlpha, region) end
	if not ok then
		local okOwn, own = pcall(region.GetAlpha, region)
		local up = region.GetParent and Drawn(region:GetParent())
		ok = okOwn and Known(own) and up ~= nil
		alpha = ok and own * up or nil
	end
	if not ok or not Known(alpha) then return nil end
	local okShown, shown = pcall(region.IsVisible, region)
	if okShown and Known(shown) and not shown then return 0 end
	return alpha
end
-- The plate's health bar and name as drawn (Name Style's text in the name's place).
local function PlateParts(plate)
	local frame = plate and plate.UnitFrame
	if not frame then return nil, nil end
	local bar = frame.healthBar or frame.HealthBar or (frame.HealthBarsContainer and frame.HealthBarsContainer.healthBar)
	local name = Drawn(frame.name)
	local ours = ns.PlateNameText and ns.PlateNameText(plate)
	local oursAlpha = ours and Drawn(ours)
	if oursAlpha and (not name or oursAlpha > name) then name = oursAlpha end
	return Drawn(bar), name
end
local function TargetPlate()
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
	return ok and plate or nil
end
local function Text(value) return value and ("%.2f"):format(value) or "?" end

-- A group member's plate (read apart: its row is on, so its bar shows).
local function IsGroupPlate(plate)
	local token = plate and (plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
	return token ~= nil and ns.Flag(UnitIsFriend("player", token)) and ns.Flag(UnitIsPlayer(token))
		and not ns.Flag(UnitIsUnit(token, "player")) and (ns.Flag(UnitInParty(token)) or ns.Flag(UnitInRaid(token))) or false
end

-- The target's parts logged, and the most any other plate shows.
local function Read(r, label)
	local target = TargetPlate()
	local bar, name = PlateParts(target)
	local otherBar, otherName, others, unread = 0, 0, 0, 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		if plate ~= target and not IsGroupPlate(plate) then
			local b, n = PlateParts(plate)
			others = others + 1
			if b == nil or n == nil then unread = unread + 1 end
			otherBar, otherName = math.max(otherBar, b or 0), math.max(otherName, n or 0)
		end
	end
	r:Log(("%s: target plate %s, bar %s, name %s; %d others, most bar %s, most name %s, %d unread"):format(label,
		target and "up" or "NONE", Text(bar), Text(name), others, Text(otherBar), Text(otherName), unread))
	r:Log(("  alone %s, NamesAlone %s, CineMode %s, %s=%s (yours %s), fight %s"):format(tostring(ns.plates.alone),
		tostring(ns.NamesAlone()), tostring(ns.lastCinematic), ENEMIES, tostring(Value(ENEMIES)), tostring(Own(ENEMIES)),
		tostring(InCombatLockdown())))
	return { plate = target, bar = bar, name = name, others = others, otherBar = otherBar, otherName = otherName }
end
-- The group's friendly players' plates in view (a group member's: its row
-- plateAlwaysGroupMembers): how many, and the most bar one shows.
local function GroupPlates()
	local count, most, first = 0, 0, nil
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		if IsGroupPlate(plate) then
			local bar = PlateParts(plate)
			first = first or plate
			count, most = count + 1, math.max(most, bar or 0)
		end
	end
	return count, most, first
end
-- Whether the game's frame for a plate takes clicks: true, false, or nil unread.
local function TakesClicks(plate)
	local frame = plate and plate.UnitFrame
	if not (frame and frame.IsMouseClickEnabled) then return nil end
	local ok, on = pcall(frame.IsMouseClickEnabled, frame)
	if not (ok and Known(on)) then return nil end
	return on and true or false
end
-- The plates held back (no bar drawn) and how many of them still take clicks.
local function HeldClicks(r, label)
	local held, clicks = 0, 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local bar = PlateParts(plate)
		if bar ~= nil and bar < 0.05 then
			local takes = TakesClicks(plate)
			if takes ~= nil then
				held = held + 1
				if takes then clicks = clicks + 1 end
			end
		end
	end
	r:Log(("  %s: %d held back plate(s) read, %d still take clicks"):format(label, held, clicks))
	return held, clicks
end
local function NameText(plate)
	return plate and (ns.PlateNameText and ns.PlateNameText(plate) or plate.UnitFrame and plate.UnitFrame.name) or nil
end

-- CineMode on or off, settled; false (and a FAIL) if it never gets there.
local Cine = ns.TestSteps.Cine -- (the library's: Dev/TestSteps.lua)
-- Your own plate settings, changed with CineMode off, as a player would.
local function OwnPlates(r, value)
	if InCombatLockdown() then
		r:WaitFor("Paused till the fight ends.", { check = function() return not InCombatLockdown() end, handsOff = true })
	end
	if not Cine(r, false) then return false end
	r:Set("namesAlone", true) -- (step 1 failing, or run alone: names let go)
	SetOwn(ENEMIES, value)
	SetOwn("nameplateShowAll", "1")
	SetOwn(FRIENDS, "0")
	r:Sleep(0.5)
	r:Log(("your own enemy plates set %s: reads %s"):format(value, tostring(Value(ENEMIES))))
	return Cine(r, true)
end
local function Mob()
	return UnitExists("target") and ns.Flag(UnitCanAttack("player", "target")) and not ns.Flag(UnitIsDeadOrGhost("target"))
		and not ns.Flag(UnitIsPlayer("target"))
end
local function AskTarget(r)
	if Mob() and TargetPlate() then return end
	r:WaitFor("TARGET a mob you can attack, close by, with another mob in view. Don't attack it yet.",
		{ check = function() return Mob() and TargetPlate() ~= nil end })
	r:Prompt("Hands off: keep the target", nil, nil, nil, true)
	r:Sleep(2)
end
-- Why the target's name shows or not: its mob in sight (a name shown alone
-- hides while its plate is dimmed, PlateParts.lua's sight), its row, its levels.
local function Why(r, label)
	local plate = TargetPlate()
	if not plate then return r:Log(("  %s: no plate"):format(label)) end
	local okSight, sight = pcall(ns.DescribePlateSight, plate)
	local okKept, kept = pcall(ns.DescribePlateNameKept, plate.namePlateUnitToken or "target", plate)
	r:Log(("  %s: sight: %s"):format(label, okSight and tostring(sight) or "unread"))
	r:Log(("  %s: kept: %s"):format(label, okKept and tostring(kept) or "unread"))
end
-- Whether the game draws the target's plate as out of sight (true), or not.
local function OutOfSight()
	local plate = TargetPlate()
	local ok, alpha = pcall(function() return plate:GetAlpha() end)
	return ok and Known(alpha) and type(alpha) == "number" and alpha < 0.99 or false
end

-- The settings window closing while the step looks at it: when, and what
-- closed it (run q4ea1: gone from the shot after the press, nothing said why).
local watch = { on = false }
local function WatchWindow(panel)
	watch.on, watch.closed = true, nil
	if watch.hooked then return end
	watch.hooked = true
	panel:HookScript("OnHide", function()
		if watch.on and not watch.closed then watch.closed = debugstack(2, 12, 0) or "no stack" end
	end)
end
local function SayWindow(r, label, panel)
	r:Log(("%s: window %s, ours open %s, CineMode %s, alone %s, NamesAlone %s, held %s, moving %s"):format(label,
		tostring(ns.Flag(panel:IsShown())), tostring(ns.SettingsWindowOpen()), tostring(ns.lastCinematic),
		tostring(ns.plates.alone), tostring(ns.NamesAlone()), tostring(ns.db.savedCVars[ENEMIES]), tostring(ns.playerMoving)))
	if watch.closed then
		r:Log("  closed by: " .. watch.closed:gsub("%s*\n%s*", " < "))
		watch.closed = nil
	end
end

ns.TestKit.Define({
	name = "namesalone",
	key = "namesAloneTest",
	title = "Names with Nameplates off",
	about = "the Nameplates page off, Names on: your target's name shows in CineMode, no bars you have off",
	needs = "Open world, out of a fight, two or more mobs you can attack in view; for the friendly key's bars, a group member close by (skipped without)",
	settings = { "handlePlates", "handleNames", "nameAlwaysYourTarget", "nameAlwaysAllNames", "frameRules",
		"stayInCombat", "namesAlone",
		"followEnemyPlates", "followFriendlyPlates", "followFriendlyNPCs", "followEnemyNames", "followFriendlyNames", "followFriendlyNPCNames", "plateAlwaysYourTarget",
		"plateCombatEnemyNPCs", "nameCombatHostileNPCs", "plateAlwaysGroupMembers", "plateAlwaysFriends" },
	cvars = { ENEMIES, FRIENDS, "nameplateShowAll", "UnitNameHostleNPC", "UnitNameNPC", "UnitNameFocused" },
	files = { "Plates/FollowGame.lua", "Effects.lua", "Migrations.lua", "Options.lua" },
	cineMode = true, -- (it turns CineMode on and off itself)
	gamepad = false,
	setup = function(r)
		if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
		if ns.Flag(IsInInstance()) then return r:Abort("in an instance: the open world, please") end
		r:Keep("cine", ns.IsCineModeOn() and true or false)
		for _, cvar in ipairs(OWN) do r:Keep("cvar_" .. cvar, Own(cvar) or "<nil>") end
		r:Set("handlePlates", false)
		r:Set("handleNames", true)
		r:Set("namesAlone", true) -- (as turning the Names page on makes it)
		r:Set("nameAlwaysAllNames", true)
		r:Set("nameAlwaysYourTarget", true)
		r:Set("stayInCombat", true)
		r:Set("followEnemyPlates", false) -- (steps 1 to 5: the rows by their own ticks)
		r:Set("followFriendlyPlates", false)
		r:Set("followFriendlyNPCs", false)
		for _, key in ipairs({ "followEnemyNames", "followFriendlyNames", "followFriendlyNPCNames" }) do r:Set(key, false) end
		r:Set("frameRules", {}) -- (your own rules out of the way for the run)
	end,
	putBack = function(extra)
		if InCombatLockdown() then return "in a fight: your enemy plates setting left as it is" end
		for _, cvar in ipairs(OWN) do
			local was = extra["cvar_" .. cvar]
			if was and was ~= "<nil>" then SetOwn(cvar, was) end
		end
		if extra.cine ~= nil and (ns.IsCineModeOn() and true or false) ~= extra.cine then _G.Cinematic_ToggleCineMode() end
		return ("your %s %s, CineMode %s"):format(ENEMIES, tostring(extra["cvar_" .. ENEMIES]), tostring(extra.cine))
	end,
	steps = {
		{ key = "line", title = "the Names page's line while names are held back", handsOff = true,
			proven = "runs q4ea1 (its place) and qa929 (the press)", run = function(r)
			r:Prompt("Hands off: stand still, the Names page opens by itself", nil, nil, nil, true)
			if not Cine(r, true) then return end
			r:WaitFor(nil, { handsOff = true, check = function() return not ns.playerMoving end })
			r:Set("namesAlone", false)
			ns.BumpSettings()
			r:Sleep(1.5)
			ns.OpenOptions("Nameplate Names")
			if ns.RefreshOptions then ns.RefreshOptions() end
			r:Sleep(1)
			local note, panel = ns.namesHeldNote, SettingsPanel
			if not (note and panel and panel:IsShown()) then return r:Fail("the Names page never showed") end
			WatchWindow(panel)
			r:Verdict(note:IsVisible() and not ns.plates.alone, "held back: the line shows, names not on their own")
			if not r:Proven("the line's place on the page (run q4ea1)") then
				for what, part in pairs({ button = note.button, words = note.text }) do
					local hits = r:Overlaps(part, panel, { note.button, note.text })
					r:Verdict(#hits == 0, "nothing over its " .. what .. (#hits > 0 and (": " .. table.concat(hits, ", ")) or ""))
				end
				r:Verdict(not note.text:IsTruncated(), "its words aren't cut")
				r:Shot("Names page, names held back", { behind = panel })
			end
			SayWindow(r, "before the press", panel)
			note.button:Click()
			local took
			for i = 1, 6 do
				r:Sleep(0.5)
				SayWindow(r, ("%.1f s after the press"):format(i / 2), panel)
				if ns.plates.alone and ns.db.savedCVars[ENEMIES] ~= nil then took = took or i / 2 end
			end
			-- (The window up too: closed, the line is "gone" whatever the press did.)
			r:Verdict(panel:IsShown() and note:GetParent():IsVisible(), "the Names page still open after the press")
			r:Verdict(ns.db.namesAlone == true and not note:IsShown(), "Show names: let go, the line gone")
			r:Verdict(took ~= nil, "names on their own after it, plates held " .. (took and ("(%.1f s)"):format(took) or "(never in 3 s)"))
			r:Shot("Names page after Show names", { behind = panel })
			SayWindow(r, "after the shot", panel)
			watch.on = false
			ns.TestKit.CloseSettings()
		end },
		{ key = "ownoff", title = "your own enemy plates off",
			proven = "run qa929: the name up, no bars, read and in the shots", run = function(r)
			if not OwnPlates(r, "0") then return end
			if not r:Verdict(ns.NamesAlone() and ns.plates.alone, "names on their own") then return end
			AskTarget(r)
			-- (A mob behind a hill: its name hides there by design, run q4ea1's
			-- read. Up to 12 s for one in sight, its name then given its fade.)
			local s = Read(r, "own off")
			Why(r, "own off")
			if not (s.name and s.name > 0.8) then
				r:Prompt("Hands off: waiting for the mob to come into plain view", nil, nil, nil, true)
				for i = 1, 24 do
					r:Sleep(0.5)
					s = Read(r, ("own off, %.1f s on"):format(i / 2))
					if s.name and s.name > 0.8 then break end
				end
				Why(r, "own off, at the end")
			end
			if not (s.name and s.name > 0.8) and OutOfSight() then
				r:Skip("the mob never came into sight: its name hides behind walls and hills")
			else
				r:Verdict(s.plate ~= nil and s.name ~= nil and s.name > 0.8, "the target's name shows")
			end
			r:Verdict(s.bar ~= nil and s.bar < 0.05, "its bar doesn't")
			if s.others == 0 then r:Skip("no other plate in view: the others not checked")
			else r:Verdict(s.otherBar < 0.05 and s.otherName < 0.05, "no other plate shows a bar or a name") end
			r:Shot("own plates off: the name alone over your target")
			r:Shot("the same, the name on a panel", { behind = NameText(s.plate) })
		end },
		{ key = "ownon", title = "your own enemy plates on",
			proven = "run q4ea1: name and bar both, read and in the shot", run = function(r)
			if not OwnPlates(r, "1") then return end
			AskTarget(r)
			local s = Read(r, "own on")
			r:Verdict(s.name ~= nil and s.name > 0.8 and s.bar ~= nil and s.bar > 0.8, "the target's name and bar both show")
			r:Shot("own plates on: the name and the bar")
		end },
		{ key = "fight", title = "a fight, your own enemy plates off",
			proven = "run q4ea1: the name up, no bar, read and in the shot", run = function(r)
			if not OwnPlates(r, "0") then return end
			AskTarget(r)
			Read(r, "before the fight")
			r:WaitFor("ATTACK your target. Keep it alive a few seconds.", { check = function() return InCombatLockdown() end })
			r:Prompt("Fight on: reading its name", nil, nil, nil, true)
			r:Sleep(0.3)
			Read(r, "0.3 s in")
			r:Sleep(1.5)
			local s = Read(r, "1.8 s in")
			if not (InCombatLockdown() and Mob()) then return r:Skip("the mob died first: nothing to read") end
			r:Verdict(s.name ~= nil and s.name > 0.8, "in the fight the target's name shows")
			r:Verdict(s.bar ~= nil and s.bar < 0.05 and s.otherBar < 0.05, "no plate shows a bar")
			r:Shot("in the fight: the name alone")
		end },
		{ key = "over", title = "the fight over, CineMode off",
			proven = "run q4ea1: the enemy plates setting back, nothing held", run = function(r)
			if InCombatLockdown() then
				r:WaitFor("Finish the fight.", { check = function() return not InCombatLockdown() end })
			end
			r:Sleep(1.5)
			if not Cine(r, false) then return end
			Read(r, "CineMode off")
			r:Verdict(Value(ENEMIES) == "0" and ns.db.savedCVars[ENEMIES] == nil,
				("the game's enemy plates off again, nothing held (%s)"):format(tostring(Value(ENEMIES))))
			r:Verdict(not ns.plates.alone, "names no longer on their own")
			r:Shot("CineMode off: the game's own")
		end },
		{ key = "follow", title = "Nameplates on, Respect Blizzard setting ticked, the game's nameplate keys",
			proven = "runs q4df6, q8566, q21dc (39 pass); the friendly key part skipped, no group", run = function(r)
			for _, key in ipairs({ "handlePlates", "handleNames", "followEnemyPlates", "followFriendlyPlates", "followFriendlyNPCs", "followEnemyNames", "followFriendlyNames", "followFriendlyNPCNames",
				"plateAlwaysYourTarget", "plateCombatEnemyNPCs", "nameCombatHostileNPCs", "plateAlwaysGroupMembers" }) do r:Set(key, true) end
			pcall(SetCVar, "UnitNameHostleNPC", "1")
			ns.BumpSettings()
			if not OwnPlates(r, "0") then return end
			AskTarget(r)
			local function Held(label)
				r:Log(("  %s: own on %s, always %s, head name %s; target held %s"):format(label, tostring(ns.follow.plates.EnemyNPCs),
					tostring(ns.follow.always), tostring(ns.follow.heads.EnemyNPCs), tostring(ns.follow.HoldsTarget("EnemyNPCs", true))))
			end
			local s = Read(r, "following, own off")
			Held("own off")
			r:Verdict(s.plate ~= nil and s.bar ~= nil and s.bar < 0.05 and s.otherBar < 0.05,
				"your enemy plates off: no bar, your target's neither")
			r:Shot("following, own plates off: no bars")
			-- A key pressed: your own as it should be after (enemies, friendly
			-- players), the right message last, and the target's bar with it.
			local function Press(key, label, e, f)
				WatchWords()
				C_Timer.After(0, KEY_CODE[key]) -- (not from the step: rule shared.cvar.event-stack-coroutine)
				r:Sleep(1.6)
				local now = Read(r, label)
				local on = key == "FRIENDNAMEPLATES" and f or key ~= "FRIENDNAMEPLATES" and e
				local want = _G["NAMEPLATES_MESSAGE_" .. KEY_SETTINGS[key][1] .. (on == "1" and "_ON" or "_OFF")]
				r:Log(("  %s: yours %s %s, set %s %s, fight %s, %d message(s), last: %s"):format(label, tostring(Own(ENEMIES)),
					tostring(Own(FRIENDS)), tostring(Value(ENEMIES)), tostring(Value(FRIENDS)), tostring(InCombatLockdown()),
					said.count or 0, tostring(said.last)))
				r:Verdict(Own(ENEMIES) == e and Own(FRIENDS) == f, ("%s: your own now %s %s"):format(label, e, f))
				r:Verdict(want ~= nil and said.plates == want, label .. ": the message says " .. (on == "1" and "on" or "off"))
				if not (Mob() and now.plate or e == "0" and Mob()) then return r:Skip(label .. ": the target's gone, its bar not read") end
				r:Verdict(e == "1" and (now.bar or 0) > 0.8 or e == "0" and (now.bar or 0) < 0.05,
					label .. ": your target's bar " .. (e == "1" and "shows" or "doesn't show"))
			end
			r:Prompt("Hands off: the test presses the nameplate keys", nil, nil, nil, true)
			Press("NAMEPLATES", "enemy key", "1", "0")
			r:Shot("enemy key pressed: the bar shows")
			Press("NAMEPLATES", "enemy key again", "0", "0")
			Press("FRIENDNAMEPLATES", "friendly key", "0", "1")
			Press("FRIENDNAMEPLATES", "friendly key again", "0", "0")
			Press("ALLNAMEPLATES", "all key", "1", "1")
			Press("ALLNAMEPLATES", "all key again", "0", "0")
			-- The friendly key with a group member's plate in view (its row is on):
			-- ticked, the bar hides and shows with the key; unticked, the message is
			-- right and the plate stays (CineMode keeps its plates, the user's rule 2026-12-12).
			if GroupPlates() == 0 then
				r:Skip(ns.InGroup() and "in a group, but no group member's plate in view: the friendly key's bars not read (stand close to one)"
					or "not in a group (the state line says group 0): the friendly key's bars not read; invite a second character first")
			else
				local function PressFriend(label, f, bars)
					WatchWords()
					C_Timer.After(0, KEY_CODE.FRIENDNAMEPLATES)
					r:Sleep(1.6)
					local count, most, plate = GroupPlates()
					local okKept, kept = pcall(ns.DescribePlateNameKept, plate and plate.namePlateUnitToken or "?", plate)
					r:Log(("  %s: group plate kept: %s"):format(label, okKept and tostring(kept) or "unread"))
					local want = _G["NAMEPLATES_MESSAGE_FRIENDLY" .. (f == "1" and "_ON" or "_OFF")]
					r:Log(("  %s: yours %s %s, a group plate %d, its bar %s, last: %s"):format(label, tostring(Own(ENEMIES)),
						tostring(Own(FRIENDS)), count, Text(most), tostring(said.last)))
					r:Verdict(Own(FRIENDS) == f and want ~= nil and said.last == want,
						("%s: your own now %s, the message says %s"):format(label, f, f == "1" and "on" or "off"))
					if count == 0 then return r:Skip(label .. ": the plate's gone, its bar not read") end
					r:Verdict(bars and most > 0.8 or not bars and most < 0.05,
						label .. ": the group member's bar " .. (bars and "shows" or "is held back"))
				end
				local _, start = GroupPlates()
				r:Verdict(start < 0.05, "ticked, your friendly plates off: the group member's bar is held back")
				PressFriend("ticked, friendly key", "1", true)
				PressFriend("ticked, friendly key again", "0", false)
				r:Set("followFriendlyPlates", false)
				ns.BumpSettings()
				r:Sleep(1.5)
				local _, rows = GroupPlates()
				r:Verdict(rows > 0.8, "unticked: the group member's bar shows by its own row")
				PressFriend("unticked, friendly key", "1", true)
				PressFriend("unticked, friendly key again", "0", true)
				r:Shot("friendly key, box unticked: the group member's bar stays")
				r:Set("followFriendlyPlates", true)
				ns.BumpSettings()
				r:Sleep(1)
			end
			r:WaitFor("ATTACK your target. Keep it alive a few seconds.", { check = function() return InCombatLockdown() end })
			r:Prompt("Fight on: reading its name", nil, nil, nil, true)
			r:Sleep(2)
			s = Read(r, "following, in the fight")
			Held("in the fight")
			if not (InCombatLockdown() and Mob()) then
				r:Skip("the mob died first: nothing to read")
			else
				r:Verdict(s.bar ~= nil and s.bar < 0.05 and s.otherBar < 0.05, "in the fight: still no bar")
				-- (Open since 2026-12-14: does a held back plate stay click-through in a fight.)
				local held, clicks = HeldClicks(r, "in the fight")
				if held == 0 then r:Skip("no held back plate's clicks could be read")
				else r:Verdict(clicks == 0, ("in the fight: held back plates take no clicks (%d of %d do)"):format(clicks, held)) end
				if OutOfSight() then r:Skip("the mob out of sight: its name hides there")
				else r:Verdict(s.name ~= nil and s.name > 0.8, "in the fight: its name shows, as the game writes it") end
				r:Shot("following, in the fight: the name alone")
				-- (2026-12-16, the user: a kind's name alone in a fight only where its Names row keeps names up. Its rows emptied
				-- here: your target keeps its name, no other plate shows one; the Hostile NPCs row ticked again, the others'
				-- name comes back. Offline: Tools/offline/namesemptyrows.lua, followgametruth.)
				for _, key in ipairs({ "nameCombatHostileNPCs", "nameCombatNeutralNPCs", "nameCombatEnemies" }) do r:Set(key, false) end
				ns.BumpSettings()
				r:Sleep(1.5)
				local empty = Read(r, "in the fight, every enemy Names row empty")
				-- (Run qb433: the only mob fighting, no other plate yet; one came into range seconds later. Up to 8 s for one.)
				for i = 1, 16 do
					if empty.others > 0 or not (InCombatLockdown() and Mob()) then break end
					r:Sleep(0.5)
					empty = Read(r, ("in the fight, every enemy Names row empty, %.1f s on"):format(i / 2))
				end
				if not (InCombatLockdown() and Mob()) then
					r:Skip("the mob died first: the empty rows not read")
				elseif empty.others == 0 then
					r:Skip("no other plate in view: the empty rows not read")
				else
					r:Verdict(empty.otherName < 0.05, ("in the fight, the rows empty: no other plate shows a name (most %s)"):format(Text(empty.otherName)))
					if not OutOfSight() then r:Verdict(empty.name ~= nil and empty.name > 0.8, "in the fight, the rows empty: your target keeps its name") end
					r:Shot("in the fight, the rows empty: only your target's name")
					for _, key in ipairs({ "nameCombatHostileNPCs", "nameCombatNeutralNPCs" }) do r:Set(key, true) end
					ns.BumpSettings()
					r:Sleep(1.5)
					local ticked = Read(r, "in the fight, Hostile and Neutral NPCs ticked")
					r:Log(("  other plates' names with the rows ticked: most %s (a mob out of sight or not hostile shows none)"):format(Text(ticked.otherName)))
					r:Shot("in the fight, the rows ticked")
				end
				r:Prompt("Hands off, stay in the fight: the test presses the nameplate keys", nil, nil, nil, true)
				local stops = ns.CVarFightStops(ENEMIES) or ns.CVarFightStops(FRIENDS)
				r:Log(("  plate settings in a fight on this client: %s (enemies %s, friendly players %s)"):format(
						stops and "locked" or "open", tostring(ns.CVarFightStops(ENEMIES)), tostring(ns.CVarFightStops(FRIENDS))))
					if stops then r:Skip("this client won't let plate settings back on in a fight: the keys there not checked") end
				for _, each in ipairs(stops and {} or { { "NAMEPLATES", "in the fight, enemy key", "1", "0" },
					{ "NAMEPLATES", "in the fight, enemy key again", "0", "0" },
					{ "ALLNAMEPLATES", "in the fight, all key", "1", "1" },
					{ "ALLNAMEPLATES", "in the fight, all key again", "0", "0" } }) do
					if not InCombatLockdown() then
						r:Skip(each[2] .. ": the fight ended first")
						break
					end
					Press(each[1], each[2], each[3], each[4])
				end
			end
			r:WaitFor("Finish the fight.", { check = function() return not InCombatLockdown() end })
			r:Sleep(1.5)
			if not OwnPlates(r, "0") then return end
			AskTarget(r)
			Press("NAMEPLATES", "after the fight, enemy key", "1", "0")
			s = Read(r, "following, own on")
			Held("own on")
			r:Verdict(s.bar ~= nil and s.bar > 0.8, "your enemy plates on: your target's bar shows")
			r:Shot("following, own plates on: the bar")
			if not Cine(r, false) then return end
			r:Verdict(Value(ENEMIES) == "1" and ns.db.savedCVars[ENEMIES] == nil, "CineMode off: your own setting as you had it")
		end },
		{ key = "truth", title = "what the game and we draw: plate on/off x name on/off (read only)", run = function(r)
			for _, key in ipairs({ "handlePlates", "handleNames", "plateAlwaysYourTarget", "plateCombatEnemyNPCs",
				"nameCombatHostileNPCs" }) do r:Set(key, true) end
			ns.BumpSettings()
			if not OwnPlates(r, "1") then return end
			-- (Run qce15: the mob was ~35 yd off, its name too small to read in the shots: close this time, by the prompt alone:
			-- run q211c: ns.UnitWithinYards(20) answered false for a boar ~8 yd off, its nearest spell ring is no range gauge.)
			if not (Mob() and TargetPlate()) then
				r:WaitFor("TARGET a mob you can attack within 15 steps of you, in plain view. Don't attack it.",
					{ check = function() return Mob() and TargetPlate() ~= nil end })
				r:Prompt("Hands off: keep the target", nil, nil, nil, true)
				r:Sleep(2)
			end
			local NAMES = { "UnitNameHostleNPC", "UnitNameNPC" }
			local read = 0
			-- One setup of the game's own options: CineMode off (the game draws; shot),
			-- then on (we draw; numbers and shot). boxes: Respect Blizzard ticked or not.
			local function Combo(label, plate, name, focused, boxes, shots)
				if not Cine(r, false) then return false end
				SetOwn(ENEMIES, plate)
				SetOwn("nameplateShowAll", "1")
				SetOwn(FRIENDS, "0")
				for _, cvar in ipairs(NAMES) do SetOwn(cvar, name) end
				SetOwn("UnitNameFocused", focused)
				r:Set("followEnemyPlates", boxes)
				for _, key in ipairs({ "followEnemyNames", "followFriendlyNames", "followFriendlyNPCNames" }) do r:Set(key, boxes) end
				ns.BumpSettings()
				r:Sleep(1.5)
				label = ("%s, boxes %s"):format(label, boxes and "ticked" or "unticked")
				r:Log(("  %s: set plates %s, names %s (%s), target's name %s; reads %s %s %s"):format(label, plate, name,
					table.concat(NAMES, "+"), focused, Value(ENEMIES), Value(NAMES[1]), Value("UnitNameFocused")))
				Read(r, label .. ", CineMode off")
				if shots then r:Shot(label .. ", CineMode off: the game's own") end
				if not Cine(r, true) then return false end
				local s = Read(r, label .. ", CineMode on")
				r:Log(("  %s: follow plates EnemyNPCs %s, names HostileNPCs %s, heads %s, held plate %s, held name %s, held target %s"):format(
					label, tostring(ns.follow.plates.EnemyNPCs), tostring(ns.follow.names.HostileNPCs), tostring(ns.follow.heads.EnemyNPCs),
					tostring(ns.follow.HoldsPlate("EnemyNPCs", false)), tostring(ns.follow.HoldsName("HostileNPCs")),
					tostring(ns.follow.HoldsTarget("EnemyNPCs", false))))
				Why(r, label)
				if shots then r:Shot(label .. ", CineMode on: ours") end
				if Mob() then read = read + 1 end -- (run qce15: a missing plate is a finding, not a failed read)
				-- The rule, built 2026-12-15 (Plates/FollowGame.lua follow.Shows), boxes ticked, the mob in sight:
				-- plate on -> bar and name; plate off, name on -> the name alone; both off -> nothing.
				if boxes and Mob() then
					if OutOfSight() then
						r:Skip(label .. ": the mob is out of sight, its name hides there")
					elseif plate == "1" then
						r:Verdict((s.bar or 0) > 0.8, label .. ": the plate's bar shows (its name as the rows say)")
					elseif name == "1" then
						r:Verdict((s.name or 0) > 0.8 and (s.bar or 0) < 0.05, label .. ": the name alone, no bar")
					else
						r:Verdict((s.name or 0) < 0.05 and (s.bar or 0) < 0.05, label .. ": nothing")
					end
				end
				return true
			end
			for _, boxes in ipairs({ true, false }) do
				for _, combo in ipairs({ { "plate on, name off", "1", "0" }, { "plate on, name on", "1", "1" },
					{ "plate off, name on", "0", "1" }, { "plate off, name off", "0", "0" } }) do
					if not Combo(combo[1], combo[2], combo[3], "0", boxes, boxes) then return end
				end
			end
			-- The target's own name option: nobody's checkbox in the game's Options.
			for _, focused in ipairs({ "0", "1" }) do
				if not Combo("plate off, name off, target's name " .. focused, "0", "0", focused, true, true) then return end
			end
			if read < 10 then
				-- (Run q7cea: the boar was killed by someone else after 4 setups, the target gone: not a failed read.)
				r:Skip(("the target was gone after %d of 10 setups: the rest not read"):format(read))
			else
				r:Verdict(true, "every setup read")
			end
		end },
		{ key = "friendkey", title = "friendly players' plates and the friendly nameplate key (Shift-V)",
			proven = "run q5fd6: bars gone and back with the key, CineMode on, off and on again", run = function(r)
			-- (A player, 2026-12-20: "I cannot turn off friendly player nameplates with Shift-V again". The follow
			-- step's friendly part needed a group and was skipped in every run: any friendly player here.)
			for _, key in ipairs({ "handlePlates", "handleNames", "followFriendlyPlates", "followFriendlyNames",
				"plateAlwaysFriends", "plateAlwaysGroupMembers" }) do r:Set(key, true) end
			ns.BumpSettings()
			if not Cine(r, false) then return end
			SetOwn(FRIENDS, "1")
			SetOwn("nameplateShowAll", "1")
			if not Cine(r, true) then return end
			-- Friendly players' plates up: how many, and the most bar and name one draws.
			local function Friends()
				local count, bar, name = 0, 0, 0
				for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
					local unit = ns.TestSteps.UnitOf(plate)
					if unit and ns.Flag(UnitIsPlayer(unit)) and ns.Flag(UnitIsFriend("player", unit))
						and not ns.Flag(UnitIsUnit(unit, "player")) then
						local b, n = PlateParts(plate)
						count, bar, name = count + 1, math.max(bar, b or 0), math.max(name, n or 0)
					end
				end
				return count, bar, name
			end
			if select(2, Friends()) <= 0.8 then
				r:WaitFor("Stand near another player of your faction, their nameplate in view. Don't target them.",
					{ check = function() return select(2, Friends()) > 0.8 end })
			end
			r:Prompt("Hands off: the test presses the friendly nameplate key", nil, nil, nil, true)
			local function State(label)
				local count, bar, name = Friends()
				r:Log(("  %s: CineMode %s, yours %s, the game reads %s, held %s, %d friendly plate(s), most bar %s, most name %s")
					:format(label, tostring(ns.lastCinematic), tostring(Own(FRIENDS)), tostring(Value(FRIENDS)),
						tostring(ns.db.savedCVars[FRIENDS]), count, Text(bar), Text(name)))
				return bar
			end
			local function Press(label, on)
				WatchWords()
				C_Timer.After(0, KEY_CODE.FRIENDNAMEPLATES)
				r:Sleep(1.6)
				State(label)
				r:Sleep(4.5) -- (a late come-back, or the friendly plates' 10 s answer)
				local bar = State(label .. ", 6 s on")
				local want = _G["NAMEPLATES_MESSAGE_FRIENDLY" .. (on and "_ON" or "_OFF")]
				r:Verdict(Own(FRIENDS) == (on and "1" or "0") and want ~= nil and said.plates == want,
					("%s: yours now %s, the message says so (last: %s)"):format(label, on and "on" or "off", tostring(said.plates)))
				r:Verdict(on and bar > 0.8 or not on and bar < 0.05,
					label .. (on and ": their bars show" or ": no friendly player's bar shows"))
				r:Shot(label)
			end
			r:Verdict(State("before the key") > 0.8, "CineMode on, your friendly plates on: a friendly player's bar shows")
			r:Shot("before the key")
			Press("CineMode on, key off", false)
			Press("CineMode on, key on", true)
			if not Cine(r, false) then return end
			r:Sleep(1.5)
			State("CineMode off")
			Press("CineMode off, key off", false)
			if not Cine(r, true) then return end
			r:Sleep(6)
			r:Verdict(State("CineMode back on") < 0.05 and Own(FRIENDS) == "0",
				"CineMode back on: still off, no friendly player's bar")
			r:Shot("CineMode back on, friendly plates off")
		end },
	},
})
