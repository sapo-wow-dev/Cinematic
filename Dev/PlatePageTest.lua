-- /cine debug platepage: the game's Options > Nameplates page through CineMode
-- on and off (a player, 2026-12-12: "when i exit cinemode, all those setting are
-- back in effect until i go in there and turn them off again"). Which settings
-- come back, when, and the line that wrote them. Ledger
-- Tools/tests/plate-page.md; offline twin Tools/offline/panelpagematrix.lua.
--   1 out      set with CineMode off, then CineMode on and off, twice: every box
--              off, then every box on
--   2 in       the same, set with CineMode on
--   3 pagesoff both orders with Enable Page off for Nameplates and Names
--   4 reload   set with CineMode off, CineMode on, your click on Reload
--   5 after    the settings after it: in CineMode, then off, then once more
--   6 fight    set with CineMode off; your fight; CineMode off IN it, then after it
--   7 fightreload  CineMode on, your fight, your click on Reload during it
--   8 fightlogin   what the game said at that login (in a fight or not), which of
--              your values Cinematic still keeps; then set with CineMode off, on and
--              off. (v2.1.54 offline: all of them come back here, enemy plates too.)
--   9 group    set with CineMode off, checked in a group (skipped when alone)
-- Before each set every box is the other way, CineMode off, so what comes back
-- shows. Every box of the page, and its NPC names dropdown's five settings, set
-- through the page's own setting objects (Settings.GetSetting(...):SetValue),
-- only where the box shows something else, as a click does. NOT a mouse click on
-- the page: said in the log. Each check lists every one that isn't as set
-- (BACK:), its value and why: a set of ours holds it now, or the click changed
-- nothing (the box showed that already in CineMode, so nothing was written and
-- yours from before comes back). A PASS: none, or only those, where the step
-- says they're known (in CineMode, in a fight, in a group); a FAIL: one with no
-- such reason, or any at all with CineMode off, alone, out of a fight. A writes: line for every change made
-- by anything but the test. Enemy plates with a health bar showing are counted
-- at each check, with a shot where it matters (stand near enemies).
-- Your own values, both pages and CineMode are put back at the end (or at the
-- next login). Dev copy only.
local _, ns = ...

-- The page's boxes in its order (Blizzard_SettingsDefinitions_Frame/Nameplates.lua).
local BOXES = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyMinions", "nameplateShowEnemyMinus",
	"nameplateShowFriendlyPlayers", "nameplateShowFriendlyPlayerMinions", "nameplateShowOnlyNameForFriendlyPlayerUnits",
	"nameplateUseClassColorForFriendlyPlayerUnitNames", "nameplateShowFriendlyRealmName", "nameplateShowFriendlyNpcs",
	"nameplateShowOffscreen", "UnitNameOwn", "UnitSurnameOwn", "UnitNameNonCombatCreatureName", "UnitNameFriendlyPlayerName", "UnitNameFriendlyMinionName",
	"UnitNameEnemyPlayerName", "UnitNameEnemyMinionName" }
local NPC_NAMES = "PROXY_NPC_NAMES" -- (a dropdown: 4 all, 5 none)
local NPC = { "UnitNameNPC", "UnitNameHostleNPC", "UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName" }
-- (Put back too: the dropdown writes it, and the kinds Cinematic's sets hold beside a box's.)
local ALSO = { "ShowQuestUnitCircles", "nameplateShowFriends", "nameplateShowEnemyPets", "nameplateShowEnemyGuardians",
	"nameplateShowEnemyTotems", "nameplateShowFriendlyPlayerPets", "nameplateShowFriendlyPlayerGuardians",
	"nameplateShowFriendlyPlayerTotems", "nameplateForceShowUnitName" }

-- (One setting, spelled two ways: the page's, and the one Cinematic's sets and
-- saved values go by.)
local OURS = { nameplateShowFriendlyNpcs = "nameplateShowFriendlyNPCs" }
local function Own(cvar) return OURS[cvar] or cvar end

local function Every()
	local list = {}
	for _, from in ipairs({ BOXES, NPC, ALSO }) do
		for _, cvar in ipairs(from) do
			if GetCVar(cvar) ~= nil then list[#list + 1] = Own(cvar) end
		end
	end
	return list
end
local function Same(a, b) return a == b or (tonumber(a) ~= nil and tonumber(a) == tonumber(b)) end
local function CineOn() return ns.IsCineModeOn and ns.IsCineModeOn() and true or false end
local function Yours(cvar)
	local saved = ns.db.savedCVars and ns.db.savedCVars[cvar]
	if saved ~= nil then return saved end
	return GetCVar(cvar)
end

-- Every change of a plate or name setting, who made it ------------------------
local writes, recording, byTest = {}, false, false
local known = {}
local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function(_, _, name)
	if type(name) ~= "string" or not (name:lower():find("^nameplate") or name:find("^UnitName")) then return end
	local now = GetCVar(name)
	local was = known[name:lower()]
	known[name:lower()] = now
	if not recording or byTest then return end
	local stack = debugstack(2, 14, 0)
	local lines = {}
	if type(stack) == "string" and not (issecretvalue and issecretvalue(stack)) then
		for line in stack:gmatch("[^\n]+") do
			local file, at = line:match("([%w_]+%.lua)\"?%]?:(%d+)")
			if file and file ~= "PlatePageTest.lua" and file ~= "Profiler.lua" then lines[#lines + 1] = file .. ":" .. at end
			if #lines >= 5 then break end
		end
	end
	writes[#writes + 1] = { name = name, was = was, now = now, at = GetTime(), fight = InCombatLockdown(),
		who = #lines > 0 and table.concat(lines, " < ") or "no Lua line (the game)" }
end)
local function Record()
	for _, cvar in ipairs(Every()) do known[cvar:lower()] = GetCVar(cvar) end
	watcher:RegisterEvent("CVAR_UPDATE")
	recording = true
end
local function StopRecording()
	recording = false
	watcher:UnregisterAllEvents()
end
-- The changes since the last call, one line each writer and value.
local function LogWrites(r, label)
	local groups, order = {}, {}
	for _, w in ipairs(writes) do
		local key = ("%s%s"):format(w.who, w.fight and " (in a fight)" or "")
		if not groups[key] then
			groups[key] = {}
			order[#order + 1] = key
		end
		table.insert(groups[key], ("%s %s>%s"):format(w.name, tostring(w.was), tostring(w.now)))
	end
	for _, key in ipairs(order) do r:Log(("writes: %s | %s | %s"):format(label, key, table.concat(groups[key], ", "))) end
	if #order == 0 then r:Log(("writes: %s | none"):format(label)) end
	writes = {}
end

-- What a login in a fight looks like: read at every login (three calls and a
-- count), logged by step 8 only. Cinematic's own files come before this one,
-- so its login is done by the time this one's is.
local atLogin = {}
local function KeptCount()
	local n = 0
	for cvar in pairs(ns.db and ns.db.savedCVars or {}) do
		if cvar:find("^nameplate") or cvar:find("^UnitName") then n = n + 1 end
	end
	return n
end
local login = CreateFrame("Frame")
-- (Run 1, q525e: Reload was clicked with no fight on, and the step judged that
-- login as one in a fight. Run 2, qb853: asked at PLAYER_LOGOUT the game says no
-- fight even in one, so the fight's own events keep it, while a step asks.)
local fightOn = false
local fightWatch = CreateFrame("Frame")
fightWatch:SetScript("OnEvent", function(_, event)
	if event ~= "PLAYER_LOGOUT" then fightOn = event == "PLAYER_REGEN_DISABLED" return end
	local undo = CinematicDB and CinematicDB.platePageTestUndo
	if undo and undo.extra and undo.extra.fightReloaded then
		undo.extra.fightAtLogout = fightOn and "yes" or "no"
		undo.extra.lockdownAtLogout = InCombatLockdown() and "yes" or "no"
	end
end)
local function WatchFight()
	fightOn = InCombatLockdown()
	fightWatch:RegisterEvent("PLAYER_REGEN_DISABLED")
	fightWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
	fightWatch:RegisterEvent("PLAYER_LOGOUT")
end
login:RegisterEvent("ADDON_LOADED")
login:RegisterEvent("PLAYER_LOGIN")
login:RegisterEvent("PLAYER_ENTERING_WORLD")
login:SetScript("OnEvent", function(self, event)
	if event == "ADDON_LOADED" then
		if not ns.db then return end
		atLogin.loaded, atLogin.keptLoaded = InCombatLockdown(), KeptCount()
	elseif event == "PLAYER_LOGIN" then
		atLogin.login, atLogin.keptLogin = InCombatLockdown(), KeptCount()
	else
		atLogin.world = InCombatLockdown()
	end
	self:UnregisterEvent(event)
end)

-- The page's own setting objects -------------------------------------------------
local function Object(variable)
	local ok, setting = pcall(Settings.GetSetting, variable)
	return ok and type(setting) == "table" and setting.SetValue and setting or nil
end
local want = {} -- [cvar] = the value the player last set
local noClick = {} -- [cvar] = true: the box showed that already, so the click wrote nothing
local function Wants(on)
	wipe(want)
	-- (A box the page doesn't have on this client isn't set: not judged.)
	for _, cvar in ipairs(BOXES) do if GetCVar(cvar) ~= nil and Object(cvar) then want[cvar] = on and "1" or "0" end end
	for _, cvar in ipairs(NPC) do if GetCVar(cvar) ~= nil then want[cvar] = "0" end end
	if on then want.UnitNameNPC = "1" end
end
-- (Run by the timer itself, not in the step's coroutine: an event a write
-- sends in one has the stack of whoever resumed it, rule shared.cvar.event-stack-coroutine.)
local pending
local function SetPage()
	local on, missing = pending, {}
	byTest = true
	wipe(noClick)
	for _, cvar in ipairs(BOXES) do
		local setting = Object(cvar)
		if setting then
			if setting:GetValue() ~= on then setting:SetValue(on) else noClick[cvar] = true end
		else
			missing[#missing + 1] = cvar
		end
	end
	local names = Object(NPC_NAMES)
	local pick = on and 4 or 5
	if names then
		if names:GetValue() ~= pick then names:SetValue(pick) else for _, cvar in ipairs(NPC) do noClick[cvar] = true end end
	else
		missing[#missing + 1] = NPC_NAMES
	end
	byTest = false
	pending = { missing = missing }
end
local function Set(r, on, quiet)
	pending = on
	C_Timer.After(0, SetPage)
	r:Sleep(0.3)
	if type(pending) ~= "table" then
		byTest = false
		r:Fail("the page's settings weren't all set: an error in between")
		return false
	end
	Wants(on)
	for cvar, value in pairs(want) do
		if not Same(GetCVar(cvar), value) then
			r:Log(("%s didn't keep the click itself: %s"):format(cvar, tostring(GetCVar(cvar))))
		end
	end
	if not quiet then
		r:Log(("the page set %s, CineMode %s%s"):format(on and "all on" or "all off", CineOn() and "on" or "off",
			#pending.missing > 0 and ("; not on the page here: " .. table.concat(pending.missing, " ")) or ""))
	end
	return true
end

-- Enemies' plates up, and how many show a health bar; friendly NPCs' too.
local function Plates()
	local function Yes(fn, ...)
		local ok, value = pcall(fn, ...)
		return ok and not (issecretvalue and issecretvalue(value)) and value and true or false
	end
	local n = { enemy = 0, enemyBars = 0, npc = 0, npcBars = 0 }
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local frame = plate.UnitFrame
		local unit = plate.namePlateUnitToken or (frame and frame.unit)
		if unit and not Yes(UnitIsPlayer, unit) then
			local kind = Yes(UnitCanAttack, "player", unit) and "enemy" or "npc"
			n[kind] = n[kind] + 1
			local bar = frame and (frame.healthBar or (frame.HealthBarsContainer and frame.HealthBarsContainer.healthBar))
			local ok, alpha = pcall(function() return bar and bar:IsVisible() and bar:GetEffectiveAlpha() or 0 end)
			if ok and not (issecretvalue and issecretvalue(alpha)) and alpha > 0.05 then
				n[kind .. "Bars"] = n[kind .. "Bars"] + 1
			end
		end
	end
	return n, ("enemy plates %d (%d with a health bar showing), friendly NPCs' %d (%d)"):format(n.enemy, n.enemyBars, n.npc,
		n.npcBars)
end

local function Cine(r, on)
	if CineOn() ~= on then _G.Cinematic_ToggleCineMode() end
	local till = GetTime() + 12
	while (ns.lastCinematic and true or false) ~= on and GetTime() < till do r:Sleep(0.2) end
	r:Sleep(on and 3 or 2.5) -- (the sets go on and off with the tick after it)
	if (ns.lastCinematic and true or false) ~= on then
		r:Fail(("the setup: CineMode not %s (%s)"):format(on and "on" or "off", tostring(ns.cineOffWhy)))
		return false
	end
	return true
end

-- What isn't as the player last set it, why, and who wrote it. known: the
-- reasons that aren't a surprise here ("held", "no click"); nil: none is.
local function Check(r, label, known, shot)
	local back, odd, held = {}, {}, 0
	for _, from in ipairs({ BOXES, NPC }) do
		for _, cvar in ipairs(from) do
			local now = GetCVar(cvar)
			local holder = ns.CVarHolder and ns.CVarHolder(Own(cvar))
			if holder then held = held + 1 end
			if want[cvar] and not Same(now, want[cvar]) then
				local why = holder and "held" or noClick[cvar] and "no click" or "?"
				local line = ("%s is %s (%s)"):format(cvar, tostring(now), holder and ("held: " .. tostring(holder.label))
					or why == "no click" and "the click changed nothing" or "no reason known")
				back[#back + 1] = line
				if not (known and known[why]) then odd[#odd + 1] = line end
			end
		end
	end
	local _, plates = Plates()
	r:Log(("%s: CineMode %s, in a fight %s, group %s, %d of the page's settings in a set of ours; %s"):format(label,
		CineOn() and "on" or "off", tostring(InCombatLockdown()), tostring(IsInGroup()), held, plates))
	r:Log(("BACK: %s: %s"):format(label, #back == 0 and "none" or (#back .. ": " .. table.concat(back, ", "))))
	r:Verdict(#odd == 0, #odd == 0 and (label .. ": " .. (#back == 0 and "all as set" or #back .. " back, each for a known reason"))
		or (label .. ": " .. #odd .. " not as set: " .. table.concat(odd, ", ")))
	LogWrites(r, label)
	if shot then r:Shot(label .. ", enemies in view") end
end
local HELD, NO_CLICK = { held = true }, { ["no click"] = true }

-- What the run needs, and everything put back ---------------------------------
local function Ready(r)
	if InCombatLockdown() then return false, "in a fight: the page can't set most of these then" end
	if IsInInstance() then return false, "in a dungeon, raid or battleground: plates are held another way there" end
	if not (Settings and Settings.GetSetting and Object(BOXES[2])) then return false, "the game's options page isn't there to set" end
	r:Prompt("Hands off: the game's nameplate options are set and checked.", nil, nil, nil, true)
	if r.platePageKept then return true end
	r.platePageKept = true
	r:Keep("cineWas", CineOn())
	for _, cvar in ipairs(Every()) do
		r:Keep("yours:" .. cvar, Yours(cvar))
		r:Keep("before:" .. cvar, ns.db.cvarsBefore and ns.db.cvarsBefore[cvar])
		local ours = (ns.chardb or ns.db).cvarsOurs
		r:Keep("ours:" .. cvar, ours and ours[cvar])
	end
	r:Set("stayInCombat", true)
	r:Set("stayWithWindows", true)
	local ours = {}
	for cvar, value in pairs((ns.chardb or ns.db).cvarsOurs or {}) do ours[#ours + 1] = cvar .. "=" .. tostring(value) end
	table.sort(ours)
	local rule = ns.CineHolds and "WORKING TREE rule (cineHold: CineMode keeps its plates on)" or "no cineHold code, as v2.1.54"
	r:Log(("the code: %s, %s; rows' values on this character: %s"):format(tostring(ns.version or (C_AddOns
		and C_AddOns.GetAddOnMetadata(ns.ADDON_NAME or "CinematicDev", "Version"))), rule, #ours > 0 and table.concat(ours, " ") or "none"))
	r:Log("set through the page's own setting objects, not by a mouse click on it")
	return true
end
local function Pages(r, on)
	r:Set("handlePlates", on)
	r:Set("handleNames", on)
end
-- Every box the other way with CineMode off: the player's before.
local function Before(r, on)
	if not Cine(r, false) then return false end
	if not Set(r, not on, true) then return false end
	r:Sleep(1)
	writes = {}
	return true
end

local function Out(r, on, label, shot)
	if not (Before(r, on) and Set(r, on)) then return end
	if not Cine(r, true) then return end
	if not Cine(r, false) then return end
	Check(r, label .. ", CineMode on and off", IsInGroup() and HELD or nil, shot)
	if not (Cine(r, true) and Cine(r, false)) then return end
	Check(r, label .. ", on and off again", IsInGroup() and HELD or nil)
end
local function In(r, on, label, shot)
	if not (Before(r, on) and Cine(r, true)) then return end
	if not Set(r, on) then return end
	r:Sleep(1)
	Check(r, label .. ", still in CineMode", HELD)
	if not Cine(r, false) then return end
	Check(r, label .. ", CineMode off", NO_CLICK, shot)
	if not (Cine(r, true) and Cine(r, false)) then return end
	Check(r, label .. ", on and off again", NO_CLICK)
end
-- A step: skipped with why if it can't run, its writes recorded.
local function Step(fn)
	return function(r)
		local ok, why = Ready(r)
		if not ok then return r:Skip(why) end
		Record()
		fn(r)
		StopRecording()
	end
end

local function Restore(extra)
	local function Was(key)
		local value = extra[key]
		if value == "<nil>" then return nil end
		return value
	end
	local wrong = {}
	for _, cvar in ipairs(Every()) do
		local yours = Was("yours:" .. cvar)
		if yours ~= nil then
			ns.SetYourCVar(cvar, yours)
			local ours = Was("ours:" .. cvar)
			local keep = ns.chardb or ns.db
			if ours ~= (keep.cvarsOurs and keep.cvarsOurs[cvar]) and ns.NoteOwnCVar then ns.NoteOwnCVar(cvar, ours) end
			if ns.db.cvarsBefore then ns.db.cvarsBefore[cvar] = Was("before:" .. cvar) end
			-- (A set still on that let go of it as yours: taken again.)
			if ns.CVarHolder(cvar) and not ns.IsCVarHeld(cvar) and not (ns.db.cvarsLeftAlone and ns.db.cvarsLeftAlone[cvar]) then
				ns.UseOurCVar(cvar)
			end
			if not Same(Yours(cvar), yours) then wrong[#wrong + 1] = cvar .. " " .. tostring(Yours(cvar)) .. ", was " .. yours end
		end
	end
	local was = extra.cineWas
	if type(was) == "boolean" and CineOn() ~= was then _G.Cinematic_ToggleCineMode() end
	return #wrong == 0 and "your plate and name options put back, all as they were"
		or ("your options put back, NOT as they were: " .. table.concat(wrong, ", "))
end
-- In a fight they can't be: kept in CinematicDB.platePageTestLater (the kit drops
-- its undo after this), put back as the fight ends or at the next login. (Run 2,
-- qb853, ended in a fight: seven of the user's were left as the test set them.)
local later = CreateFrame("Frame")
local function PutBackLater()
	local extra = CinematicDB and CinematicDB.platePageTestLater
	if not extra then return later:UnregisterAllEvents() end
	if InCombatLockdown() then return later:RegisterEvent("PLAYER_REGEN_ENABLED") end
	later:UnregisterAllEvents()
	CinematicDB.platePageTestLater = nil
	local said = Restore(extra)
	CinematicDB.platePageTestLaterSaid = date("%Y-%m-%d %H:%M:%S ") .. said
	ns.Print("Nameplate options test: " .. said)
end
later:SetScript("OnEvent", PutBackLater)
local function PutBack(extra)
	StopRecording()
	byTest = false
	if not extra or extra["yours:nameplateShowEnemies"] == nil then return "nothing to put back" end
	if InCombatLockdown() then
		CinematicDB.platePageTestLater = extra
		later:RegisterEvent("PLAYER_REGEN_ENABLED")
		return "in a fight: your plate options go back as it ends"
	end
	return Restore(extra)
end
-- (Logged out before the fight ended: at the next login.)
local loginBack = CreateFrame("Frame")
loginBack:RegisterEvent("PLAYER_LOGIN")
loginBack:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	if not (CinematicDB and ns.db) then return end
	if CinematicDB.platePageTestLater then C_Timer.After(3, PutBackLater) end
end)

ns.TestKit.Define({
	name = "platepage",
	key = "platePageTest",
	title = "Nameplate options through CineMode",
	about = "which of the game's Options > Nameplates boxes come back when CineMode ends, and what wrote them",
	needs = "Open world, out of a fight, enemies in view that you can fight (steps 6 and 7 ask for a fight each)",
	gamepad = false,
	cineMode = true, -- (turned on and off by the steps)
	settings = { "handlePlates", "handleNames", "stayInCombat", "stayWithWindows", "outsideCinePlates", "fadeUI" },
	cvars = BOXES,
	files = { "Core.lua", "Effects.lua" },
	putBack = PutBack,
	steps = {
		{ key = "out", proven = "run 1, q525e: nothing came back, two cycles", title = "set with CineMode off", seconds = 60, handsOff = true, run = Step(function(r)
			Pages(r, true)
			Out(r, false, "set off out of CineMode", true)
			Out(r, true, "set on out of CineMode")
		end) },
		{ key = "in", proven = "run 1, q525e: only what the click left unchanged", title = "set with CineMode on", seconds = 60, handsOff = true, run = Step(function(r)
			Pages(r, true)
			In(r, false, "set off in CineMode", true)
			In(r, true, "set on in CineMode")
		end) },
		{ key = "pagesoff", proven = "run 1, q525e: nothing came back, nothing written", title = "Enable Page off, Nameplates and Names", seconds = 50, handsOff = true, run = Step(function(r)
			Pages(r, false)
			Out(r, false, "pages off, set off out of CineMode")
			In(r, false, "pages off, set off in CineMode")
			Pages(r, true)
		end) },
		{ key = "reload", proven = "run 1, q525e: the reload for the next step", title = "set, CineMode on, then a reload", run = Step(function(r)
			Pages(r, true)
			if not (Before(r, false) and Set(r, false) and Cine(r, true)) then return end
			r:Keep("reloaded", true)
			r:WaitFor("Click Reload: the options are checked after it (hands off then).",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end) },
		{ key = "after", proven = "run 1, q525e: nothing came back", title = "after the reload", seconds = 30, handsOff = true, run = function(r)
			local undo = CinematicDB.platePageTestUndo
			if not (undo and undo.extra and undo.extra.reloaded) then return r:Skip("no reload before it: nothing set") end
			r.platePageKept = true -- (the undo is the one from before the reload)
			Wants(false)
			Record()
			if CineOn() or Cine(r, true) then
				r:Sleep(3)
				if Cine(r, false) then
					Check(r, "set off, reloaded in CineMode, CineMode off")
					if Cine(r, true) and Cine(r, false) then Check(r, "the same, on and off again") end
				end
			end
			StopRecording()
		end },
		{ key = "fight", proven = "run 1, q525e: held till the fight ended, then as set", title = "CineMode off in a fight", run = Step(function(r)
			Pages(r, true)
			if not (Before(r, false) and Set(r, false) and Cine(r, true)) then return end
			local answer = r:WaitFor("Attack an enemy and keep fighting it.", { check = InCombatLockdown,
				buttons = { "No fight here" } })
			if answer == "button" then return r:Skip("no fight: CineMode off in one not checked") end
			r:Prompt("Keep fighting: CineMode goes off now.", nil, 8, nil, true)
			r:Sleep(1)
			if not Cine(r, false) then return end
			if not InCombatLockdown() then r:Log("the fight ended first: the next check isn't in one") end
			local inFight = InCombatLockdown()
			Check(r, inFight and "set off, CineMode off IN the fight" or "set off, CineMode off as the fight ended", HELD, true)
			r:WaitFor("Finish the fight.", { seconds = 180, handsOff = true, check = function() return not InCombatLockdown() end })
			r:Sleep(2)
			Check(r, "the same, after the fight", nil, true)
		end) },
		{ key = "fightreload", title = "a reload in a fight", run = Step(function(r)
			Pages(r, true)
			-- (Start in CineMode off, so the login finds CineMode off: by its key here.)
			r:Set("fadeUI", false)
			if not (Before(r, false) and Cine(r, true)) then return end
			r:Keep("fightReloaded", true)
			WatchFight()
			r:WaitFor("Attack an enemy first. Click Reload once you're hitting each other, before it dies.",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end) },
		{ key = "fightlogin", title = "after the reload in a fight", run = function(r)
			local undo = CinematicDB.platePageTestUndo
			if not (undo and undo.extra and undo.extra.fightReloaded) then return r:Skip("no reload in a fight before it") end
			r.platePageKept = true
			r:Log(("that login: InCombatLockdown %s as Cinematic loaded, %s at PLAYER_LOGIN, %s entering the world; yours kept"
				.. " (plate and name settings): %s as it loaded, %s after PLAYER_LOGIN"):format(tostring(atLogin.loaded),
				tostring(atLogin.login), tostring(atLogin.world), tostring(atLogin.keptLoaded), tostring(atLogin.keptLogin)))
			r:Log("the fight as Reload was clicked: " .. tostring(undo.extra.fightAtLogout))
			r:Log("InCombatLockdown at that logout: " .. tostring(undo.extra.lockdownAtLogout))
			if undo.extra.fightAtLogout ~= "yes" then
				return r:Skip("Reload was clicked with no fight on: nothing learned about a login in one")
			end
			r:Verdict(atLogin.keptLogin == 0, ("none of yours still kept after a login in a fight (the game said a fight was on at it: %s)"):format(tostring(atLogin.login)))
			if Cine(r, false) then
				r:WaitFor("Finish the fight.", { handsOff = true, check = function() return not InCombatLockdown() end })
				r:Prompt("Hands off: the options are set and checked.", nil, 20, nil, true)
				r:Sleep(2)
				r:Log(("after the fight: %d of yours still kept, CineMode off"):format(KeptCount()))
				Record()
				if Set(r, false) and Cine(r, true) and Cine(r, false) then
					Check(r, "a login in a fight, then set off out of CineMode, on and off", nil, true)
				end
				StopRecording()
			end
		end },
		{ key = "group", title = "in a group", seconds = 30, handsOff = true, run = Step(function(r)
			if not IsInGroup() then return r:Skip("not in a group: not checked") end
			Pages(r, true)
			Out(r, false, "in a group, set off out of CineMode")
		end) },
	},
})
