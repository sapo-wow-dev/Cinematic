-- /cine debug deadmob: one run on what addons can learn about a dead mob
-- (2026-11-20; /cine debug corpse is the older one on your own corpse run).
-- Dead units get no nameplate, and the game draws their names over the body
-- itself (no frame to read), so the only ways in are the unit
-- names the game gives out (target, mouseover, soft interact) and the death
-- itself (the combat log). A kit test (Dev/TestKit.lua), each step waiting
-- as long as it takes:
--   1 kill   target an enemy and kill it (its GUID kept while it lives)
--   2 calm   the fight over: the corpse as your target, a screenshot
--   3 mouse  Esc, mouse over the body: the corpse as mouseover, a screenshot
--   4 soft   mouse off, walk up and right-click it: what soft interact picks
--            on the way, then the loot window or the corpse targeted
--   5 after  loot closed (or 3 s on): the corpse once more, looted; a
--            RESULT line per question
-- Logged: each read (name, GUID, level, dead, tapped, lootable, health,
-- tooltip lines, plate) for each unit name, with <secret> where secret;
-- death lines from the combat log; plates added or removed for it; every
-- client setting with Dead or Corpse in its name. Soft interact held on
-- (SoftTargetInteract 3) for the run and put back; CineMode off for the run
-- (the kit). Into CinematicDB.corpseLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local CVARS = { "SoftTargetInteract", "SoftTargetEnemy", "SoftTargetFriend", "UnitNameNPC", "UnitNameHostleNPC",
	"nameplateShowEnemies", "nameplateShowAll" }
local SOFT = ns.CVarSet("Corpse test: soft interact", "/cine debug deadmob: soft interact on for the run",
	{ values = { SoftTargetInteract = "3" } })
local TOKENS = { "softinteract", "softenemy", "softfriend" }
local AFTER_WAIT = 3 -- seconds after the loot window or the corpse targeted, if no loot window closes
local DEATH_LINES = 40 -- combat log lines kept

local run -- { r, at, step, guid, name, found, events, ticker, soft, deathLines } while a run goes

local function Say(text)
	if run then run.r:Log(("%.2f %s"):format(GetTime() - run.at, text)) end
end

local function Secret(value)
	return ns.Check.Secret(value)
end
local function Show(value)
	if Secret(value) then return "<secret>" end
	return tostring(value)
end
-- fn(...) by its path, in a pcall (some reads may be refused on a corpse):
-- its first two returns, or "none" without the function, "error: ..." on one.
local function Ask(path, ...)
	local fn = ns.Check.Api(path)
	if not fn then return "none" end
	local ok, a, b = pcall(fn, ...)
	if not ok then return "error: " .. tostring(a) end
	if b ~= nil then return Show(a) .. "," .. Show(b) end
	return Show(a)
end
local function Guid(unit)
	local ok, guid = pcall(UnitGUID, unit)
	if not ok or Secret(guid) then return nil end
	return guid
end
local function Dead(unit)
	local ok, dead = pcall(UnitIsDead, unit)
	return ok and not Secret(dead) and dead and true or false
end

local function CVarLine()
	local parts = {}
	for _, cvar in ipairs(CVARS) do parts[#parts + 1] = cvar .. "=" .. tostring(GetCVar(cvar)) end
	return table.concat(parts, " ")
end

-- Every client setting with Dead or Corpse in its name, and its value.
local function DeadCVars()
	local list = ns.Check.Api("C_Console.GetAllCommands")
	if not list then return "no list of settings on this client" end
	local ok, commands = pcall(list)
	if not ok or type(commands) ~= "table" then return "the list of settings didn't come" end
	local found = {}
	for _, info in ipairs(commands) do
		local name = type(info) == "table" and info.command
		if type(name) == "string" and (name:lower():find("dead") or name:lower():find("corpse")) then
			found[#found + 1] = name .. "=" .. tostring(GetCVar(name))
		end
	end
	table.sort(found)
	return #found > 0 and table.concat(found, " ") or "none"
end

-- The tooltip's lines for the unit, as the game's tooltip data gives them.
local function TooltipLines(unit)
	local get = ns.Check.Api("C_TooltipInfo.GetUnit")
	if not get then return "no tooltip data on this client" end
	local ok, data = pcall(get, unit)
	if not ok then return "error: " .. tostring(data) end
	if type(data) ~= "table" or type(data.lines) ~= "table" then return "none" end
	local lines = {}
	for _, line in ipairs(data.lines) do
		local left, right = line.leftText, line.rightText
		local text = Show(left)
		if right ~= nil and right ~= "" then text = text .. " | " .. Show(right) end
		lines[#lines + 1] = "'" .. text .. "'"
	end
	return #lines > 0 and table.concat(lines, ", ") or "none"
end

-- One line of everything readable about unit; whether its name read as text.
local function Dump(unit, label)
	local guid = Guid(unit)
	local ok, name = pcall(UnitName, unit)
	local nameRead = ok and not Secret(name) and type(name) == "string" and name ~= ""
	local plateFor = ns.Check.Api("C_NamePlate.GetNamePlateForUnit")
	local plate = plateFor and select(2, pcall(plateFor, unit))
	Say(("  %s %s: exists %s, name %s, guid %s (the kill %s), level %s, classification %s, type %s, dead %s,"
		.. " corpse %s, ghost %s, tapped by others %s, can attack %s, reaction %s, health %s/%s, visible %s,"
		.. " in interact range %s, loot (has, can) %s, plate %s"):format(label, unit, Ask("UnitExists", unit),
		ok and Show(name) or "error", tostring(guid), tostring(guid ~= nil and guid == run.guid),
		Ask("UnitLevel", unit), Ask("UnitClassification", unit), Ask("UnitCreatureType", unit), Ask("UnitIsDead", unit),
		Ask("UnitIsCorpse", unit), Ask("UnitIsGhost", unit), Ask("UnitIsTapDenied", unit),
		Ask("UnitCanAttack", "player", unit), Ask("UnitReaction", unit, "player"), Ask("UnitHealth", unit),
		Ask("UnitHealthMax", unit), Ask("UnitIsVisible", unit), Ask("CheckInteractDistance", unit, 3),
		guid and Ask("CanLootUnit", guid) or "no guid", plate and "yes" or "none"))
	Say(("  %s %s tooltip: %s"):format(label, unit, guid and TooltipLines(unit) or "(no unit)"))
	return nameRead, guid
end

-- Plates up now with a dead unit on them, and whether the kill's is one.
local function DeadPlates(label)
	local dead, ours = 0, false
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if unit and Dead(unit) then
			dead = dead + 1
			local guid = Guid(unit)
			ours = ours or (guid ~= nil and guid == run.guid)
			Say(("  %s dead unit on a plate: %s %s guid %s"):format(label, unit, Ask("UnitName", unit), tostring(guid)))
		end
	end
	Say(("  %s: %d plates up, %d with a dead unit, the kill's %s"):format(label, #(C_NamePlate.GetNamePlates() or {}),
		dead, tostring(ours)))
	return ours
end

local function Result(key, text)
	Say("RESULT " .. key .. ": " .. text)
end

-- What soft interact and the other soft names hold, logged when it changes.
local function WatchSoft()
	local now = {}
	for _, token in ipairs(TOKENS) do
		local guid = Guid(token)
		now[#now + 1] = token .. "=" .. (guid and (Ask("UnitName", token) .. " " .. guid
			.. (guid == run.guid and " (the kill)" or "") .. (Dead(token) and " dead" or "")) or "none")
		if token == "softinteract" and guid and guid == run.guid and not run.found.soft then
			run.found.soft = run.step
			Say("  soft interact picked the kill's corpse in step " .. tostring(run.step))
			Dump(token, "picked")
		end
	end
	local line = table.concat(now, ", ")
	if line ~= run.soft then
		run.soft = line
		Say("  soft names: " .. line)
	end
end

local function Go(step)
	run.step, run.stepAt = step, GetTime()
	Say(("--- step %s (fight %s, target %s) ---"):format(step, tostring(InCombatLockdown()),
		tostring(Guid("target"))))
end

local function OnEvent(_, event, ...)
	if event == "COMBAT_LOG_EVENT_UNFILTERED" then
		local info = ns.Check.Api("CombatLogGetCurrentEventInfo")
		if not info then return end
		local ok, _, sub, _, _, _, _, _, destGUID, destName = pcall(info)
		if not ok or Secret(sub) then return end
		if sub == "UNIT_DIED" or sub == "PARTY_KILL" or sub == "UNIT_DESTROYED" then
			local ours = not Secret(destGUID) and destGUID == run.guid
			if ours and not run.found.death then run.found.death = sub end
			-- (Its death heard before the target read dead, or with the target gone.)
			if ours and run.step == "kill" and not run.killed then
				Say("  the kill died (combat log)")
				run.killed = true
			end
			if run.deathLines < DEATH_LINES then
				run.deathLines = run.deathLines + 1
				Say(("  log %s: %s %s%s"):format(sub, Show(destName), Show(destGUID), ours and " (the kill)" or ""))
			end
		end
	elseif event == "COMBAT_LOG_MESSAGE" then
		-- (Forever's text lines: kept when they say something died, or name the kill.)
		local parts, hit = {}, false
		for i = 1, math.min(select("#", ...), 6) do
			local value = select(i, ...)
			parts[#parts + 1] = Show(value)
			if type(value) == "string" and not Secret(value) then
				local low = value:lower()
				hit = hit or low:find("die") or low:find("slain") or low:find("kill")
					or (run.name and value:find(run.name, 1, true))
			end
		end
		if hit and run.deathLines < DEATH_LINES then
			run.deathLines = run.deathLines + 1
			Say("  log message: " .. table.concat(parts, " | "))
			if run.name and table.concat(parts, " "):find(run.name, 1, true) and not run.found.death then
				run.found.death = "COMBAT_LOG_MESSAGE"
			end
		end
	elseif event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
		local unit = ...
		local guid = unit and not Secret(unit) and Guid(unit)
		if guid and guid == run.guid then
			Say(("  %s for the kill: %s, dead %s"):format(event, tostring(unit), tostring(Dead(unit))))
			if event == "NAME_PLATE_UNIT_ADDED" and Dead(unit) then run.found.plate = true end
		end
	elseif event == "LOOT_OPENED" then
		run.lootOpen = true
		Say(("  loot window open: %s items"):format(Ask("GetNumLootItems")))
		if run.step == "soft" and not run.looted then
			Dump("softinteract", "looting")
			Dump("target", "looting")
			run.looted = true
		end
	elseif event == "LOOT_CLOSED" then
		run.lootOpen = false
		run.stepAt = GetTime()
	elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
		local old, new = ...
		Say(("  soft interact changed: %s -> %s"):format(Show(old), Show(new)))
	end
end

-- Set up: soft interact held on, the events heard, the soft names watched.
local function Setup(r)
	-- (Never the Ctrl+C copy window over the game.)
	ns.debugNoCopyWindow = true
	if InCombatLockdown() then
		r.cant = "in a fight: start it out of one"
		return
	end
	run = { r = r, at = GetTime(), found = {}, deathLines = 0 }
	Say(("start: %s (game %s), version %s, target %s"):format(ns.isRetail and "retail" or "Forever",
		tostring((select(4, GetBuildInfo()))), Ask("C_AddOns.GetAddOnMetadata", "CinematicDev", "Version"),
		tostring(Guid("target"))))
	Say("settings at the start: " .. CVarLine())
	Say("settings with Dead or Corpse in the name: " .. DeadCVars())
	Say("combat log restricted: " .. Ask("C_CombatLog.IsCombatLogRestricted"))
	r:Keep("soft", true)
	ns.ApplyCVarSet(SOFT, true)
	Say("settings held: " .. CVarLine())
	run.events = CreateFrame("Frame")
	local registered = {}
	for _, event in ipairs({ "COMBAT_LOG_EVENT_UNFILTERED", "COMBAT_LOG_MESSAGE", "NAME_PLATE_UNIT_ADDED",
		"NAME_PLATE_UNIT_REMOVED", "LOOT_OPENED", "LOOT_CLOSED", "PLAYER_SOFT_INTERACT_CHANGED" }) do
		-- (Not the combat log on clients with secret values: asking is a forbidden
		-- action there, as in CardMoments.lua; Forever's red window, 2026-11-20.)
		if event == "COMBAT_LOG_EVENT_UNFILTERED" and issecretvalue then
			registered[#registered + 1] = event .. "=skipped (secret values: addons may not)"
		else
			registered[#registered + 1] = event .. "=" .. tostring(ns.Check.RegisterEvent(run.events, event))
		end
	end
	Say("events: " .. table.concat(registered, ", "))
	run.events:SetScript("OnEvent", function(...)
		if not run then return end
		local ok, err = pcall(OnEvent, ...)
		if not ok then Say("event error: " .. tostring(err)) end
	end)
	run.ticker = C_Timer.NewTicker(0.25, function()
		if not run then return end
		local ok, err = pcall(WatchSoft)
		if not ok then Say("soft watch error: " .. tostring(err)) end
	end)
end

local function Cant(r)
	if r.cant then
		r:Skip(r.cant)
		return true
	end
	return not run
end

-- The kill: the enemy you target kept while it lives; its death on the
-- target (or the combat log's line) ends the step.
local function KillCheck()
	if run.killed then return true end
	local guid = Guid("target")
	if guid and not Dead("target") and Ask("UnitCanAttack", "player", "target") == "true" then
		if guid ~= run.guid then
			run.guid = guid
			local _, name = pcall(UnitName, "target")
			run.name = not Secret(name) and name or nil
			Say(("  the kill: %s %s, level %s"):format(Ask("UnitName", "target"), guid, Ask("UnitLevel", "target")))
			Dump("target", "alive")
		end
	elseif guid and guid == run.guid and Dead("target") then
		Say("  the kill died (target reads dead)")
		-- (Counts for the target result too: looting can clear the target before
		-- the fight ends, as auto loot did on Forever, 2026-11-20.)
		run.found.target = Dump("target", "just dead")
		run.killed = true
	end
	return run.killed
end

ns.TestKit.Define({
	name = "deadmob",
	key = "corpse",
	title = "Dead mob reads",
	about = "what addons can read about a dead mob, its name above all: target, mouseover, soft interact, the log",
	needs = "An enemy you can kill quickly, out of a fight at the start",
	cvars = CVARS,
	files = { "Visions/CardMoments.lua", "Effects.lua" },
	setup = Setup,
	finish = function()
		if not run then return end
		if run.ticker then run.ticker:Cancel() end
		run.events:UnregisterAllEvents()
		run.events:SetScript("OnEvent", nil)
		Say("settings at the end: " .. CVarLine())
		run = nil
	end,
	putBack = function(extra)
		if extra.soft then ns.ApplyCVarSet(SOFT, false) end
		return "soft interact let go"
	end,
	steps = {
		{ key = "kill", title = "an enemy targeted and killed", run = function(r)
			if Cant(r) then return end
			Go("kill")
			r:WaitFor("Target an enemy you can kill quickly, and KILL it. Stay close to its body.", { check = KillCheck })
		end },
		{ key = "calm", title = "the fight over, the corpse targeted", run = function(r)
			if Cant(r) then return end
			Go("calm")
			if InCombatLockdown() then
				r:WaitFor("Killed. Finish the fight. Stay by the body and keep it targeted.",
					{ check = function() return not InCombatLockdown() end })
			end
			r:Prompt("Recording: hands off, keep the body targeted.", nil, 1.5, nil, true)
			r:Sleep(1.5)
			local guid = Guid("target")
			if guid and guid == run.guid then
				run.found.target = Dump("target", "corpse as target") or run.found.target
			else
				Say("  the corpse wasn't your target after the fight (target " .. tostring(guid) .. ")")
			end
			run.found.plate = DeadPlates("after the fight") or run.found.plate
			r:Shot("corpse targeted")
		end },
		{ key = "mouse", title = "the corpse under the mouse", run = function(r)
			if Cant(r) then return end
			Go("mouse")
			r:WaitFor("Press ESC to clear your target, then hold the MOUSE over the body.", { check = function()
				local guid = Guid("mouseover")
				return guid and guid == run.guid
			end })
			run.found.mouseover = Dump("mouseover", "corpse as mouseover")
			r:Shot("corpse under the mouse")
		end },
		{ key = "soft", title = "walked up and right-clicked", run = function(r)
			if Cant(r) then return end
			Go("soft")
			local how = r:WaitFor("Move the mouse OFF the body. Walk right up to it, then RIGHT-CLICK it.",
				{ check = function()
					if run.looted then return "looting" end
					local guid = Guid("target")
					return guid and guid == run.guid and "targeted"
				end })
			if how == "targeted" then
				Say("  right-click targeted the corpse")
				Dump("target", "right-clicked")
			end
		end },
		{ key = "after", title = "looted: the corpse once more; the results", run = function(r)
			if Cant(r) then return end
			Go("after")
			r:WaitFor("Close the loot window (take it or not).", { check = function()
				return not run.lootOpen and GetTime() - run.stepAt >= AFTER_WAIT
			end })
			Dump("target", "after")
			Dump("softinteract", "after")
			run.found.plate = DeadPlates("at the end") or run.found.plate
			local f = run.found
			Result("target", f.target and "the corpse's name reads as your target" or "no name read on the corpse as target")
			Result("mouseover", f.mouseover and "the corpse's name reads on mouseover" or "no name read on mouseover")
			Result("soft", f.soft and ("soft interact picked the corpse (%s)"):format(f.soft)
				or "soft interact never picked the corpse")
			Result("death", f.death and ("the death came in the combat log (%s)"):format(f.death)
				or "no death line for it in the combat log")
			Result("plate", f.plate and "a plate stayed on the corpse" or "no plate on the corpse")
		end },
	},
})
