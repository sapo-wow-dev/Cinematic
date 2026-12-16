-- BlizzThreatPlates-Forever's ready recipe
-- (Tools/addon-kit/addons/BlizzThreatPlates-Forever.md) and /cine debug
-- btpsupport (dev copy only; ledger Tools/tests/blizzthreatplates.md):
-- what the addon kit can't see, its parts on the game's nameplates
-- (Support/BlizzThreatPlates.lua). It finds them by the addon's own fields,
-- never by ours, and compares each with how far Cinematic shows that
-- plate's bar.
--   solo     BlizzThreatPlates alone with Cinematic (a Reload click)
--   place    where you are now: a city or by mobs; that part goes first
--   off      CineMode off: target names up, at full
--   hidden   CineMode, friendly plates hidden: no target name (B34)
--   name     only the name kept: no target name either
--   bar      the plate shown: its target name back
--   styles   the same hidden and shown in each of its own bar styles
--   sleep    plates that sleep (the game's unit frame hidden) wake with their parts right
--   back     your plate settings and its own exactly as they were, the names-only
--            one too, and its saved copy of it
--   fight    one fight: the threat numbers follow their plates
--   list     your addon list back (a Reload click)
-- Yours: a busy city and one fight, in the order you're at. Into CinematicDB.btpSupportTestLog.
local _, ns = ...
local Kit = ns.TestKit
local Steps = ns.TestSteps
local ADDON = "BlizzThreatPlates-Forever"
local ONLY_NAMES = "nameplateShowOnlyNameForFriendlyPlayerUnits"

local function Addon()
	local btp = rawget(_G, "ForeverNameplates")
	return type(btp) == "table" and type(btp.SetNameplateStyle) == "function" and btp or nil
end
local function Settings()
	local db = rawget(_G, "ForeverNameplatesSettings")
	return type(db) == "table" and db or nil
end
local function Plain(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end

-- Its saved copy of the names-only setting (ForeverNameplatesNativeDB): the
-- record found by the setting's name, its fields in one string. It can take
-- the value CineMode holds for one the player picked (ledger Q5).
local function NativeRecord()
	local found
	local function Walk(t, depth)
		if found or depth > 4 or type(t) ~= "table" then return end
		local record = rawget(t, ONLY_NAMES)
		if type(record) == "table" then found = record return end
		for _, v in pairs(t) do Walk(v, depth + 1) end
	end
	Walk(rawget(_G, "ForeverNameplatesNativeDB"), 0)
	if not found then return "no record" end
	return table.concat({ tostring(found.original), tostring(found.native), tostring(found.desired), tostring(found.last) }, "|")
end
local where -- "city" or "mobs": set by the place step

-- Its parts on a plate, by its own fields: fn(kind, part).
local function EachPart(plate, fn)
	if ns.Reachable(plate.btpTargetNameFront) then fn("target name", plate.btpTargetNameFront) end
	local overlay = plate.UnitFrame and plate.UnitFrame.btpATDOverlay
	local bar = type(overlay) == "table" and overlay.anchor
	if bar and ns.Reachable(bar) then fn("own bar", bar) end
	for _, child in ipairs({ plate:GetChildren() }) do
		if ns.Reachable(child) then
			if child.btpThreatPriorityApplied then fn("threat", child)
			elseif child.btpSize then fn("quest icon", child)
			elseif child.comboPoints then fn("combo points", child) end
		end
	end
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "its target names on for enemies and friendly players, its welcome window closed",
	ready = function()
		local btp, db = Addon(), Settings()
		if not (btp and db) then return false, "its settings aren't loaded yet" end
		local welcome = rawget(_G, "BTPThreatWelcome")
		if type(welcome) == "table" and ns.Flag(welcome:IsShown()) then return false, "its welcome window is open" end
		if (tonumber(db.threatWelcomeRevision) or 0) < 6 then return false, "its welcome window is still to come" end
		if not btp:GetTargetNamesEnabled() then return false, "its target names are off" end
		if not btp:GetFriendlyTargetNamesEnabled() then return false, "its target names are off for friendly players" end
		return true
	end,
	make = function(r)
		local btp, db = Addon(), Settings()
		if not (btp and db) then return end
		Steps.Need(r, "outOfFight", { ask = "Paused till the fight ends.", handsOff = true })
		-- (Its welcome stays answered: as closing it does.)
		db.threatWelcomeRevision = math.max(tonumber(db.threatWelcomeRevision) or 0, 6)
		local welcome = rawget(_G, "BTPThreatWelcome")
		if type(welcome) == "table" then welcome:Hide() end
		r:Keep("btpNames", btp:GetTargetNamesEnabled() and true or false)
		r:Keep("btpFriendNames", btp:GetFriendlyTargetNamesEnabled() and true or false)
		btp:SetTargetNamesEnabled(true)
		btp:SetFriendlyTargetNamesEnabled(true)
		r:Sleep(0.5)
	end,
	putBack = function(extra)
		local btp = Addon()
		if not btp or type(extra) ~= "table" or extra.btpNames == nil then return nil end
		btp:SetTargetNamesEnabled(extra.btpNames)
		btp:SetFriendlyTargetNamesEnabled(extra.btpFriendNames)
		return "BlizzThreatPlates' target names"
	end,
	guide = {
		"Type /btp and open Target of Target",
		"Tick it for enemies and for friendly players",
	},
})

-- How far Cinematic shows a plate's bar now (1: left at full).
local function Share(plate)
	local frame = plate.UnitFrame
	if not frame then return nil end
	return Plain(frame.cinematicBodyAlpha) or Plain(frame.cinematicAlpha) or 1
end

-- Watches every plate for some seconds (Steps.WatchParts): each part of its
-- own at its plate's share times its own alpha, at every look.
local SPEC = { parts = EachPart, share = Share }
local function Judge(r, label, seconds, want, need, players, only)
	return Steps.WatchParts(r, SPEC, label, seconds, want, need, players, only)
end

local Cine = Steps.Cine
local Rows = Steps.FriendRows

-- In every step: so one can be run by its number.
local function Ready(r)
	if not ns.AddonUp(ADDON) then r:Skip("BlizzThreatPlates isn't loaded") return false end
	if not r:AddonReady(ADDON) then return false end
	-- (First write wins: what they were before the run's first change.)
	r:Keep("btpOnlyNames", tostring(GetCVar(ONLY_NAMES)))
	r:Keep("btpOnlyRecord", NativeRecord())
	r:Log(("plate cvars at this step's start: EnemyTotems %s (saved %s), FriendlyPlayerPets %s (saved %s), CineMode %s"):format(
		tostring(GetCVar("nameplateShowEnemyTotems")), tostring(ns.db.savedCVars and ns.db.savedCVars.nameplateShowEnemyTotems),
		tostring(GetCVar("nameplateShowFriendlyPlayerPets")), tostring(ns.db.savedCVars and ns.db.savedCVars.nameplateShowFriendlyPlayerPets),
		tostring(ns.IsCineModeOn())))
	if not Kit.PlateSetupMode and not InCombatLockdown() then
		r:Log(("%s before: %s; its saved copy %s"):format(ONLY_NAMES, tostring(GetCVar(ONLY_NAMES)), NativeRecord()))
		r:PlateSetup("crowd")
	end
	return true
end
-- A friendly player near whose target name it shows: that name is what we look
-- for (Steps.Need "crowd" counts it by its own frame being shown, and says the
-- numbers it sees in the box and the log). false: you couldn't, so the step is
-- skipped, not stuck.
local function NameUp(plate)
	return ns.Reachable(plate.btpTargetNameFront) and ns.Flag(plate.btpTargetNameFront:IsShown())
end
local function Gather(r)
	if not Steps.Need(r, "crowd", { part = NameUp, partName = "its target name" }) then
		r:Skip("no player with its target name up here")
		return false
	end
	r:Prompt("Hands off: stay here", nil, nil, nil, true)
	return true
end

-- With CineMode off nothing is waited for: q0b35's screenshots showed no target name
-- under any friendly bar then, so whether it draws one at all is the question,
-- answered by what's up, never by a wait that can't end.
local function Off(r)
	if not Ready(r) or not Cine(r, false) then return end
	local plates, up, players = 0, 0, 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		plates = plates + 1
		local unit = Steps.UnitOf(plate)
		if unit and ns.Reachable(plate) and ns.Flag(UnitIsPlayer(unit)) then
			players = players + 1
			if NameUp(plate) then up = up + 1 end
		end
	end
	r:Log(("CineMode off: %d plates, %d players, %d with its target name up"):format(plates, players, up))
	if up == 0 then return r:Skip("no player with its target name up with CineMode off (it may not draw one then: the CineMode steps cover it)") end
	Judge(r, "CineMode off", 4, "shown", "target name", true)
	r:Shot("CineMode off: target names under the bars", { before = 0.3 })
end
local function Hidden(r)
	if not Ready(r) then return end
	Rows(r, false, false)
	if not Cine(r, true) then return end
	if not Gather(r) then return end -- (after CineMode is on: the names show then, q0b35's name step)
	Judge(r, "friendly plates hidden", 8, "hidden", "target name", true)
	r:Shot("CineMode: no target name over anyone", { before = 0.3 })
end
local function NameOnly(r)
	if not Ready(r) then return end
	Rows(r, false, true)
	if not Cine(r, true) then return end
	Judge(r, "only names kept", 5, "hidden", "target name", true)
	r:Shot("names alone: no target name under them", { before = 0.3 })
end
local function Bar(r)
	if not Ready(r) then return end
	Rows(r, true, false)
	if not Cine(r, true) then return end
	Judge(r, "friendly plates shown", 5, "shown", "target name", true)
	r:Shot("plates shown in CineMode: target names back", { before = 0.3 })
end

-- Plates that show nothing sleep (Plates/PlateSleep.lua, the game's unit frame
-- hidden); with this addon they may (ns.AddPlateAlpha's sleeps). Then they
-- wake as their bar comes: the frame back and every part at its own strength.
local function Sleep(r)
	if not Ready(r) then return end
	if InCombatLockdown() then return r:Fail("in a fight: plates don't sleep in one") end
	Rows(r, false, false)
	if not Cine(r, true) then return end
	if not Gather(r) then return end
	local asleep, hadName = {}, false
	for _ = 1, 100 do
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			if ns.PlateAsleep(plate) and not asleep[plate] then
				asleep[plate] = true
				if ns.Reachable(plate.btpTargetNameFront) then hadName = true end
			end
		end
		if next(asleep) then break end
		r:Sleep(0.1)
	end
	local n = 0
	for _ in pairs(asleep) do n = n + 1 end
	r:Log(ns.plateSleep.Describe())
	if not r:Verdict(n > 0, ("%d plates asleep with the addon's parts on them (they may sleep: ns.AddPlateAlpha's sleeps)"):format(n)) then return end
	Judge(r, "asleep", 2, "hidden", hadName and "target name" or nil, true, function(plate) return asleep[plate] end)
	r:Shot("asleep: nothing of it shows", { before = 0.3 })
	Rows(r, true, false)
	-- (Only the plates that now show something wake: friendly players'. The
	-- enemy and NPC plates of the crowd set stay asleep, as q9138 found: 19 of 39.)
	local friends, others = {}, 0
	for plate in pairs(asleep) do
		local unit = Steps.UnitOf(plate)
		if unit and ns.Flag(UnitIsPlayer(unit)) and ns.Flag(UnitIsFriend("player", unit)) then friends[plate] = true else others = others + 1 end
	end
	local nf, woke = 0, 0
	for _ in pairs(friends) do nf = nf + 1 end
	for _ = 1, 50 do
		woke = 0
		for plate in pairs(friends) do
			if not ns.PlateAsleep(plate) and plate.UnitFrame and ns.Flag(plate.UnitFrame:IsShown()) then woke = woke + 1 end
		end
		if woke == nf then break end
		r:Sleep(0.1)
	end
	local stayed = 0
	for plate in pairs(asleep) do
		if not friends[plate] and ns.PlateAsleep(plate) then stayed = stayed + 1 end
	end
	r:Verdict(nf > 0 and woke == nf, ("the %d friendly players' plates woke, the game's unit frame back (%d); the other %d stay asleep (%d still)"):format(nf, woke, others, stayed))
	Judge(r, "woken", 4, "shown", hadName and "target name" or nil, true, function(plate) return friends[plate] end)
	r:Shot("woken: the bars and target names back", { before = 0.3 })
end

local function StyleNow()
	local db = Settings()
	return db and db.appearance and db.appearance.customStyle or Addon():GetNameplateStyle()
end
local function Styles(r)
	if not Ready(r) then return end
	if InCombatLockdown() then return r:Fail("in a fight: its style can't change") end
	r:Keep("btpStyle", StyleNow())
	for _, style in ipairs({ "GRADIENT", "ATD", "JUNDIES" }) do
		Addon():SetNameplateStyle(style)
		Rows(r, true, false)
		if not Cine(r, true) then return end
		Judge(r, style .. " shown", 3, "shown", "own bar", true)
		r:Shot(style .. ": plates shown", { before = 0.3 })
		Rows(r, false, false)
		Judge(r, style .. " hidden", 3, "hidden", "own bar", true)
		r:Shot(style .. ": no bar, name or target name", { before = 0.3 })
	end
	Addon():SetNameplateStyle(CinematicDB.btpSupportTestUndo.extra.btpStyle)
	r:Sleep(1)
end
local function Back(r)
	if not ns.AddonUp(ADDON) then return r:Skip("BlizzThreatPlates isn't loaded") end
	if not Cine(r, false) then return end
	if Kit.PlateSetupMode then r:PlateSetupEnd() end
	r:Sleep(2)
	local extra = CinematicDB.btpSupportTestUndo and CinematicDB.btpSupportTestUndo.extra or {}
	local now, record = tostring(GetCVar(ONLY_NAMES)), NativeRecord()
	r:Log(("%s after: %s; its saved copy %s"):format(ONLY_NAMES, now, record))
	if extra.btpOnlyNames == nil then return r:Log("no 'before' kept: Ready didn't run this time") end
	r:Verdict(now == extra.btpOnlyNames, ("%s is back as it was (%s, was %s)"):format(ONLY_NAMES, now, extra.btpOnlyNames))
	r:Verdict(record == extra.btpOnlyRecord, ("its saved copy of it is as it was (%s; was %s)"):format(record, tostring(extra.btpOnlyRecord)))
end
local fought = false
local function Fight(r)
	if not ns.AddonUp(ADDON) then return r:Skip("BlizzThreatPlates isn't loaded") end
	fought = true
	if not r:AddonReady(ADDON) then return end
	if not Cine(r, true) then return end
	local _, before = Kit.Counts()
	if not Steps.Need(r, "fight", { ask = "Hit any easy mob once, then keep fighting about 10 s" }) then
		return r:Skip("no fight")
	end
	r:Sleep(1)
	Judge(r, "in a fight", 6, nil, "threat")
	r:Shot("the fight: threat numbers only by bars that show", { before = 0.3 })
	local _, after = Kit.Counts()
	r:Verdict(after == before, ("nothing blocked (%d)"):format(after - before))
	Steps.Need(r, "outOfFight", { ask = "Finish the fight" })
	Cine(r, false)
end

ns.TestKit.Define({
	name = "btpsupport",
	key = "btpSupportTest",
	title = "BlizzThreatPlates support",
	about = "its target names, bars and threat numbers fade with their nameplates",
	needs = "A busy city and any easy mob, in either order: it asks where you are",
	gamepad = false,
	settings = Steps.FRIEND_ROWS,
	cvars = { ONLY_NAMES, "nameplateShowFriendlyPlayers", "nameplateStyle" },
	files = { "Support/BlizzThreatPlates.lua", "Dev/BlizzThreatPlatesSupportTest.lua" },
	context = function() return "BlizzThreatPlates loaded " .. tostring(ns.AddonUp(ADDON)) end,
	putBack = function(extra)
		if not extra or extra.btpStyle == nil or not Addon() or InCombatLockdown() then return nil end
		if StyleNow() == extra.btpStyle then return nil end
		Addon():SetNameplateStyle(extra.btpStyle)
		return "its style"
	end,
	steps = {
		{ key = "solo", title = "BlizzThreatPlates alone", run = function(r)
			if not ns.SoloAddons then return r:Abort("no solo here") end
			if type(CinematicDB.soloAddons) == "table" then
				if CinematicDB.btpSupportSolo then return r:Log("already alone with Cinematic") end
				r:Log("solo already on for " .. table.concat(CinematicDB.soloAddons.keep or {}, ", ") .. ": put back first")
				ns.SoloAddons("off", true)
			end
			ns.SoloAddons(ADDON, true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Abort("BlizzThreatPlates isn't installed on this client") end
			CinematicDB.btpSupportSolo = true
			r:WaitFor("Reload, for BlizzThreatPlates alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "place", title = "where you are", run = function(r)
			if InCombatLockdown() then where = "mobs" return r:Log("in a fight: starting with the fight") end
			local _, answer = r:WaitFor("Where are you now? That part goes first, the other after.",
				{ buttons = { "In a city", "By mobs" } })
			where = answer == "By mobs" and "mobs" or "city"
			r:Log("starting " .. (where == "mobs" and "with the fight" or "in the city"))
		end },
		{ key = "fightfirst", title = "the fight, if you're by mobs", proven = "q0b35: threat numbers with their bars, nothing blocked", run = function(r)
			if where ~= "mobs" then return r:Log("city first: the fight comes at the end") end
			Fight(r)
		end },
		{ key = "off", title = "CineMode off", run = Off },
		{ key = "hidden", title = "plates hidden", run = Hidden },
		{ key = "name", title = "names alone", handsOff = true, proven = "q0b35 (2026-12-16): 1450 target names on hidden plates, all with their bar", run = NameOnly },
		{ key = "bar", title = "plates shown", handsOff = true, proven = "q0b35: 1400 looks, target names back with the bar", run = Bar },
		{ key = "sleep", title = "sleeping plates wake", handsOff = true, run = Sleep },
		{ key = "styles", title = "its own styles", handsOff = true, proven = "q0b35: GRADIENT, ATD, JUNDIES shown and hidden, bar and target name with their plate", run = Styles },
		{ key = "back", title = "your plate settings back", handsOff = true, run = Back },
		{ key = "fight", title = "one fight", proven = "q0b35: threat numbers with their bars, nothing blocked", run = function(r)
			if fought then return r:Log("the fight was done first") end
			Fight(r)
		end },
		{ key = "list", title = "your addon list back", run = function(r)
			if not CinematicDB.btpSupportSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.btpSupportSolo = nil
			ns.SoloAddons("off", true)
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})
