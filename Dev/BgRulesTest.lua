-- /cine debug bgrules: what the game lets an addon read in a battleground
-- (2026-12-16: Emote Vision's "a secret aura update was only noted" line as
-- you join one; the repo had no rule for battlegrounds, only dungeons).
-- A kit test (Dev/TestKit.lua). The game's own API docs name the PvPMatch
-- restriction ("an active and incomplete PvP match") and C_Secrets answers
-- plain yes/no for every kind of read, so the matrix below asks them all.
-- Steps:
--   1 now      where you are: instance type, match state, each addon
--              restriction on or off, the whole C_Secrets matrix. Hands off,
--              works anywhere; in a battleground it IS the answer
--   2 forced   out of a fight, each restriction forced on in turn by its CVar
--              (rule forever.secrets.forced-restriction-cvars), put back after
--              each: the matrix again, only what changed from the plain world
--              logged; what the player's own aura reads give
--   3 aura     PvPMatch forced on, one thing to do: mount up and get off (any
--              buff coming and going). Each UNIT_AURA's payload: which parts
--              are secret, what the player's aura reads give
--   4 inbg     in a battleground or arena only: the matrix at every change of
--              match state or restriction, and the first UNIT_AURA payloads,
--              until the match ends or 4 minutes pass
-- Reads only. Into CinematicDB.bgRulesTestLog. Dev copy only.
local _, ns = ...

local FORCED = { -- { CVar, Enum.AddOnRestrictionType's name }
	{ "addonPvPMatchRestrictionsForced", "PvPMatch" }, { "addonEncounterRestrictionsForced", "Encounter" },
	{ "addonChallengeModeRestrictionsForced", "ChallengeMode" }, { "addonMapRestrictionsForced", "Map" },
	{ "addonCombatRestrictionsForced", "Combat" },
}
local UNITS = { "player", "target", "mouseover", "focus", "party1", "nameplate1" }
local INBG_SECONDS = 240

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end
local function CVarOf(name)
	local ok, value = pcall(C_CVar and C_CVar.GetCVar or GetCVar, name)
	return ok and value or nil
end
local function SetCVarTo(name, value)
	return pcall(C_CVar and C_CVar.SetCVar or SetCVar, name, value)
end

-- One answer as text: "secret" and "ERR" kept apart from true/false.
local function Ask(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok then return "ERR" end
	if Secret(value) then return "secret" end
	return tostring(value)
end

-- Every C_Secrets function once, with the arguments it takes: none, a unit
-- (plus an index), or a number (a spell or slot). { "Name" or "Name[unit]" = answer }.
local function Matrix()
	local out = {}
	local secrets = C_Secrets
	if type(secrets) ~= "table" then return out end
	for name, fn in pairs(secrets) do
		if type(fn) == "function" then
			local plain = Ask(fn)
			if plain ~= "ERR" then
				out[name] = plain
			else
				local any
				for _, unit in ipairs(UNITS) do
					local okU, there = pcall(UnitExists, unit)
					if okU and (Secret(there) or there) then
						local answer = Ask(fn, unit)
						if answer == "ERR" then answer = Ask(fn, unit, 1) end
						if answer ~= "ERR" then out[name .. "[" .. unit .. "]"] = answer any = true end
					end
				end
				if not any then
					local number = Ask(fn, 1)
					out[name .. "[1]"] = number
				end
			end
		end
	end
	return out
end

local function SortedKeys(map)
	local keys = {}
	for key in pairs(map) do keys[#keys + 1] = key end
	table.sort(keys)
	return keys
end

local function Active()
	local parts = {}
	local api = C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive
	if not (api and Enum and Enum.AddOnRestrictionType) then return "no C_RestrictedActions here" end
	for _, name in ipairs(SortedKeys(Enum.AddOnRestrictionType)) do
		parts[#parts + 1] = ("%s=%s"):format(name, Ask(api, Enum.AddOnRestrictionType[name]))
	end
	return table.concat(parts, " ")
end

local function MatchState()
	local fn = C_PvP and C_PvP.GetActiveMatchState
	return fn and Ask(fn) or "no C_PvP.GetActiveMatchState"
end

local function Place()
	local inside, kind = IsInInstance()
	return ("IsInInstance %s kind %s, match state %s, in a fight %s"):format(tostring(inside), tostring(kind),
		MatchState(), tostring(InCombatLockdown()))
end

local function LogMatrix(r, label, matrix, against)
	local lines, changed = {}, 0
	for _, key in ipairs(SortedKeys(matrix)) do
		if not against or against[key] ~= matrix[key] then
			lines[#lines + 1] = ("%s=%s%s"):format(key, matrix[key], against and (" (was " .. tostring(against[key]) .. ")") or "")
			changed = changed + 1
		end
	end
	r:Log(("%s: %d %s: %s"):format(label, changed, against and "changed from the plain world" or "answers",
		#lines > 0 and table.concat(lines, "; ") or "none"))
	return changed
end

-- What the player's own aura reads give, each on its own.
local function AuraReads()
	local function Index()
		local aura = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex and C_UnitAuras.GetAuraDataByIndex("player", 1, "HELPFUL")
		if aura == nil then return "nil" end
		if Secret(aura) then return "secret table" end
		return "table, name " .. (Secret(aura.name) and "secret" or tostring(aura.name)) .. ", spellId "
			.. (Secret(aura.spellId) and "secret" or tostring(aura.spellId))
	end
	local function Old()
		if not UnitAura then return "no UnitAura" end
		local name = UnitAura("player", 1, "HELPFUL")
		return Secret(name) and "secret" or tostring(name)
	end
	local function Slots()
		local slots = C_UnitAuras and C_UnitAuras.GetAuraSlots and { C_UnitAuras.GetAuraSlots("player", "HELPFUL") }
		return slots and ("%d values"):format(#slots) or "no GetAuraSlots"
	end
	local function ById()
		local ids = C_UnitAuras and C_UnitAuras.GetUnitAuraInstanceIDs and C_UnitAuras.GetUnitAuraInstanceIDs("player", "HELPFUL")
		if ids == nil then return "nil" end
		return Secret(ids) and "secret" or ("%d ids"):format(#ids)
	end
	local function Show(fn)
		local ok, value = pcall(fn)
		return ok and value or ("ERR " .. tostring(value):sub(1, 70))
	end
	return ("GetAuraDataByIndex: %s | UnitAura name: %s | GetAuraSlots: %s | GetUnitAuraInstanceIDs: %s"):format(
		Show(Index), Show(Old), Show(Slots), Show(ById))
end

local function PayloadText(info)
	if type(info) ~= "table" then return "no payload table" end
	local function Part(value)
		if Secret(value) then return "secret" end
		if type(value) == "table" then return "table(" .. #value .. ")" end
		return tostring(value)
	end
	return ("isFullUpdate %s, added %s, updated %s, removed %s"):format(Part(info.isFullUpdate), Part(info.addedAuras),
		Part(info.updatedAuraInstanceIDs), Part(info.removedAuraInstanceIDs))
end

-- UNIT_AURA of the player, counted with each one's payload and aura reads.
local listener, seen
local function Listen(r, limit)
	seen = { count = 0 }
	listener = listener or CreateFrame("Frame")
	listener:UnregisterAllEvents()
	pcall(listener.RegisterUnitEvent, listener, "UNIT_AURA", "player")
	listener:SetScript("OnEvent", function(_, _, _, info)
		seen.count = seen.count + 1
		if seen.count <= (limit or 8) then
			r:Log(("  UNIT_AURA #%d: %s | %s"):format(seen.count, PayloadText(info), AuraReads()))
		end
	end)
end
local function Unlisten()
	if listener then listener:UnregisterAllEvents() end
end

ns.TestKit.Define({
	name = "bgrules",
	key = "bgRulesTest",
	title = "What battlegrounds allow",
	about = "the game's secret rules in a battleground or arena (C_Secrets matrix, aura payloads), and each restriction forced on outside one",
	needs = "Steps 1-3 anywhere out of a fight; step 3: mount up and get off. Step 4: be inside a battleground or arena",
	context = function()
		return Place() .. "; restrictions: " .. Active()
	end,
	putBack = function(extra)
		local backed = {}
		for _, force in ipairs(FORCED) do
			local was = extra["force:" .. force[1]]
			if was ~= nil and was ~= "<nil>" then
				SetCVarTo(force[1], was)
				backed[#backed + 1] = force[2]
			end
		end
		Unlisten()
		return #backed > 0 and ("put back: " .. table.concat(backed, ", ") .. " restriction") or "nothing to put back"
	end,
	steps = {
		{ key = "now", title = "where you are and what the game says", handsOff = true, run = function(r)
			r:Log(Place())
			r:Log("restrictions: " .. Active())
			if type(C_Secrets) ~= "table" then return r:Skip("this client has no C_Secrets table") end
			local matrix = Matrix()
			local count = LogMatrix(r, "C_Secrets now", matrix)
			r:Log("aura reads now: " .. AuraReads())
			r:Verdict(count > 0, ("the C_Secrets matrix gave %d answers"):format(count))
		end },
		{ key = "forced", title = "each restriction forced on, out of a fight", handsOff = true, run = function(r)
			if type(C_Secrets) ~= "table" then return r:Skip("this client has no C_Secrets table") end
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			local inside = IsInInstance()
			if inside then r:Log("inside an instance: the plain world below is this place's, not the open world's") end
			local plain = Matrix()
			LogMatrix(r, "plain (nothing forced)", plain)
			r:Log("plain aura reads: " .. AuraReads())
			for _, force in ipairs(FORCED) do
				local name, kind = force[1], force[2]
				if CVarOf(name) == nil then
					r:Log(("%s: no such CVar on this client, skipped"):format(name))
				else
					local was = CVarOf(name) or "0"
					r:Keep("force:" .. name, was)
					SetCVarTo(name, "1")
					r:Sleep(0.6)
					r:Log(("== %s forced on (CVar now %s); restrictions: %s"):format(kind, tostring(CVarOf(name)), Active()))
					LogMatrix(r, kind .. " forced", Matrix(), plain)
					r:Log(kind .. " forced, aura reads: " .. AuraReads())
					SetCVarTo(name, was)
					r:Sleep(0.4)
				end
			end
			r:Pass("every restriction read; the lines above say what each one changes")
		end },
		{ key = "aura", title = "UNIT_AURA payloads with PvPMatch forced", run = function(r)
			local name = FORCED[1][1]
			if CVarOf(name) == nil then return r:Skip(name .. " isn't a CVar on this client") end
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			local was = CVarOf(name) or "0"
			r:Keep("force:" .. name, was)
			SetCVarTo(name, "1")
			r:Sleep(0.6)
			r:Log("PvPMatch forced; restrictions: " .. Active())
			Listen(r, 12)
			r:WaitFor("Mount up, then get off (any buff coming and going will do). The test does the rest.",
				{ check = function() return seen.count >= 3 end })
			r:Sleep(1)
			Unlisten()
			SetCVarTo(name, was)
			r:Log(("%d UNIT_AURA events of yours with PvPMatch forced on"):format(seen.count))
			r:Verdict(seen.count >= 1, "at least one UNIT_AURA payload was recorded")
		end },
		{ key = "inbg", title = "inside a battleground or arena", handsOff = true, run = function(r)
			local inside, kind = IsInInstance()
			if not (inside and (kind == "pvp" or kind == "arena")) then
				return r:Skip(("IsInInstance says %s, kind %s: not a battleground or arena"):format(tostring(inside), tostring(kind)))
			end
			local watcher = CreateFrame("Frame")
			local done, last = false, nil
			local function Take(why)
				r:Log(("-- %s | %s | restrictions: %s"):format(why, Place(), Active()))
				local matrix = Matrix()
				LogMatrix(r, "C_Secrets " .. why, matrix, last)
				last = matrix
			end
			Take("on arrival")
			Listen(r, 10)
			for _, event in ipairs({ "PVP_MATCH_STATE_CHANGED", "PVP_MATCH_ACTIVE", "PVP_MATCH_COMPLETE", "PVP_MATCH_INACTIVE",
				"ADDON_RESTRICTION_STATE_CHANGED" }) do
				pcall(watcher.RegisterEvent, watcher, event)
			end
			watcher:SetScript("OnEvent", function(_, event)
				if event == "PVP_MATCH_COMPLETE" or event == "PVP_MATCH_INACTIVE" then done = true end
				C_Timer.After(0, function() Take(event) end)
			end)
			local endAt = GetTime() + INBG_SECONDS
			r:WaitFor(("Playing: the test watches this match for %d seconds or until it ends."):format(INBG_SECONDS),
				{ handsOff = true, seconds = INBG_SECONDS, check = function() return done or GetTime() >= endAt end })
			watcher:UnregisterAllEvents()
			Unlisten()
			r:Log(("%d UNIT_AURA events of yours in the match"):format(seen.count))
			r:Pass("the match was watched; the lines above are the answer")
		end },
	},
})
