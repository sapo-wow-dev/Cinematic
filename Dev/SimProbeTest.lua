-- /cine debug simprobe: the simulation recorder's probe (Tools/sim-plan.md
-- step 1, ledger Tools/tests/sim-probe.md). What the game sends, and how
-- Cinematic's game settings change it, before the recorder is built.
-- Cinematic is paused for the run (ns.Suspend, quietly: it lets go of every
-- game setting it holds), so the settings switched are the test's alone.
-- Steps:
--   1 engine    how the game runs a frame, for the replay bench
--               (Tools/sim/bench.lua): OnUpdate on a shown frame under a
--               hidden parent, the order of OnUpdates, C_Timer.After(0), a
--               ticker and events within a frame, GetTime within a frame;
--               and every console setting with its value, default and flags
--               saved into CinematicDB.simCVarsLog (Tools/engine/cvars.py
--               makes Tools/engine/api/<client>-cvars.txt from it); and
--               every global function and C_ namespace function, into
--               CinematicDB.simGlobalsLog (Tools/engine/globals.py)
--   2 events    every event heard (RegisterAllEvents) for 8 s: kinds, the
--               combat log, BLOCKED? If it's blocked or hears nothing, the
--               steps after use way B: each event Cinematic's code names,
--               registered on its own (Dev/SimEvents.lua)
--   3 settings  every set in ns.cvarSets: on this client, takes, read back,
--               CVAR_UPDATE from our own write, put back
--   4 bulk      the sets expected to change nothing sent, all on vs yours:
--               3 rounds of 6 s each way, events counted
--   5 city      in a busy city: each plate set alone, on vs yours (A/B, 3
--               rounds), then a minute with every set that sent more on:
--               events a second by kind, bytes a minute, the recorder's cost
--   6 soft      by quest objects and NPCs: the soft targeting sets, A/B
--   7 fight     in fights: what reads as secret (player, target, a plate),
--               the fight sets A/B, events with secret arguments, the
--               combat log's payload
--   8 facts     anywhere, as you play: which events and movement calls come
--               with each change of the facts Cinematic polls (indoors,
--               swimming, under water, flying, falling, mounted, resting,
--               zone, subzone, map, weather, speed, the target's distance);
--               Tools/sim/eventcover.py --probe reads the lines
-- Each A/B set gets one line "simprobe set|label|group|verdict|changes" for
-- Tools/sim/cvars.lua to read. Every setting changed is kept (r:Keep) and put
-- back at the end, on a stop, or at the next login after a /reload. Into
-- CinematicDB.simProbeTestLog. Dev copy only.
local _, ns = ...

local Core = ns.SimCore
local ROUNDS, SECONDS, SETTLE = 3, 6, 1 -- (A/B: rounds, seconds a side, the switch's burst)
local SIZE_SECONDS, SNAPSHOT_EVERY = 60, 0.2

local state = { mode = nil } -- (way A "all" or way B "list", from step 1)

local function Fighting()
	return InCombatLockdown() or (ns.Flag and ns.Flag(UnitAffectingCombat("player")) and true) or false
end

local function Mode()
	return state.mode or "all"
end

-- The combat log by name is forbidden on Forever (rule forever.combatlog.cleu-forbidden).
local function SkipByName(name)
	return not ns.isRetail and name:find("^COMBAT_LOG_EVENT") ~= nil
end

local function Listen()
	if Mode() == "all" then return Core.Listen("all") end
	return Core.Listen("list", ns.SIM_EVENTS, SkipByName)
end

local function BlockedCount()
	if not ns.DevErrorCount then return 0 end
	local n = 0
	for _, kind in ipairs({ "blocked", "forbidden", "blocked (no event)", "blocked (chat line only)" }) do
		n = n + (ns.DevErrorCount(kind) or 0)
	end
	return n
end

-- In a fight: each setting written with the value it already has, the
-- BLOCKED count before and after. Which ones a fight blocks, against the
-- game's own secure flag (C_CVar.GetCVarInfo, Tools/engine/api/forever-cvars.txt):
-- the replay bench takes that flag as the fight's block list, and rule
-- forever.softtarget.cvars-protected-combat says every SoftTarget* is
-- blocked, while the flag marks only SoftTargetEnemy, SoftTargetInteract and
-- SoftTargetInteractRange of them (2026-11-30). SoftTargetInteract (flagged,
-- tested blocked) is left out: its answer is known.
-- (nameplateMaxDistance, flagged, was written too in run 2 and blocked as
-- the flag says: left out now, its answer known, so a full run blocks nothing.)
local FIGHT_WRITES = { "SoftTargetIconGameObject", "SoftTargetNameplateInteract", "nameplateShowEnemies" }
local FIGHT_SECONDS = 20 -- (the combat log window: seconds in a fight)
local function FightWrites(r)
	local info = (C_CVar and C_CVar.GetCVarInfo) or _G.GetCVarInfo
	for _, cvar in ipairs(FIGHT_WRITES) do
		if not Fighting() then
			r:WaitFor("Pull the next mob: the test goes on once you're in a fight", { events = { "PLAYER_REGEN_DISABLED" } })
		end
		local value = Core.Read(cvar)
		local flagged = "?"
		if info then
			local ok, _, _, _, _, _, secure = pcall(info, cvar)
			if ok then flagged = secure and "secure" or "not secure" end
		end
		if value == nil then
			r:Log(("simprobe fightwrite|%s|absent"):format(cvar))
		else
			local blocked0 = BlockedCount()
			local ok, err, back = Core.Write(cvar, value)
			r:Sleep(0.3)
			local blocked = BlockedCount() - blocked0
			r:Log(("simprobe fightwrite|%s|flag %s|in fight %s|call ok=%s%s|reads %s|blocked +%d"):format(cvar, flagged,
				tostring(Fighting()), tostring(ok), err and (" " .. tostring(err)) or "", tostring(back), blocked))
		end
	end
end

-- Settings written while paused by anything but the probe (Core.foreign,
-- from CVAR_UPDATE): run 1's city minute had the AFK camera (a camera
-- script) and Shoulder Cam writing camera settings with Cinematic paused, as
-- ns.Suspend doesn't stop them. A step's numbers with any are not clean.
local function ForeignWrites(r, where)
	local list = {}
	for name, n in pairs(Core.foreign) do list[#list + 1] = name .. " x" .. n end
	table.sort(list)
	Core.watchForeign, Core.foreign = false, {}
	r:Log(("simprobe foreign|%s|%s"):format(where, #list > 0 and table.concat(list, ", ") or "none"))
	r:Verdict(#list == 0, #list == 0 and ("no setting written by anything else while paused (" .. where .. ")")
		or ("settings written by something else while paused (" .. where .. "): " .. table.concat(list, ", ")))
end

-- Cinematic paused (quietly) so it holds no game setting while we switch them.
local function Pause(r)
	if ns.Suspend and ns.IsSuspended and not ns.IsSuspended() then
		r:Keep("paused", true)
		ns.suspendQuiet = true
		ns.Suspend("simulation probe: paused so it holds no game settings")
		ns.suspendQuiet = nil
		r:Log("Cinematic paused (every game setting it held let go)")
	end
end

-- Sets ---------------------------------------------------------------------------
-- The dev copy's own tests make sets too ("NPC title test: far", "Rule
-- check: enemy plates"): not Cinematic's settings, left out.
local function DevOnly(set)
	local label = (set.label or ""):lower()
	return label:find("%f[%a]test%f[%A]") ~= nil or label:find("probe", 1, true) ~= nil
		or label:find("^rule check") ~= nil
end

-- By the settings' own names (a label can say nothing: "Friendly player
-- bars on" is a plate setting), then the label for a raid's.
local function GroupOf(set)
	if (set.label or ""):lower():find("^raid ") then return "raid" end
	local plates, fight = false, false
	for cvar in pairs(set.values or {}) do
		local name = cvar:lower()
		if name:find("^softtarget") then return "soft" end
		if name:find("^nameplate") or name:find("^unitname") then plates = true end
		if name:find("combattext", 1, true) or name:find("^objectselectioncircle") or name:find("^findyourself") then
			fight = true
		end
	end
	return plates and "plates" or (fight and "fight" or "bulk")
end

local function Secure(set)
	if set.secure then return true end
	for cvar in pairs(set.values or {}) do
		if cvar:lower():find("^softtarget") then return true end -- (rule forever.softtarget.cvars-protected-combat)
	end
	return false
end

local function SetsIn(group)
	local list = {}
	for _, set in ipairs(ns.cvarSets or {}) do
		if not DevOnly(set) and GroupOf(set) == group then list[#list + 1] = set end
	end
	table.sort(list, function(a, b) return tostring(a.label) < tostring(b.label) end)
	return list
end

-- Sets tested together, so a step stays minutes, not a quarter hour: alike
-- ones in one bundle (if a bundle changes what's sent, run 2 splits it).
local BUNDLES = {
	{ pattern = "^Names: ", label = "Names over heads" },
	{ pattern = "^Instance plates off: ", label = "Instance plates off" },
	{ pattern = "^Class color names$", label = "Plate looks" },
	{ pattern = "^Nameplate style$", label = "Plate looks" },
	{ pattern = "^Plates one size$", label = "Plate looks" },
	{ pattern = "^Game's .* numbers on$", label = "Game's numbers on" },
	{ pattern = "^Game's .* numbers off$", label = "Game's numbers off" },
}
local SKIP = { ["Offscreen plates off"] = "no longer used: let go only" }

-- What a step tests: { label, values, secure, sets = { labels }, clash = { cvars } }.
-- A bundle's values: the first set's where two want one setting differently.
local function Units(r, group)
	local units, byLabel = {}, {}
	for _, set in ipairs(SetsIn(group)) do
		local label = tostring(set.label)
		if SKIP[label] then
			r:Log(("simprobe set|%s|%s|skipped|%s"):format(label, group, SKIP[label]))
		else
			local name = label
			for _, bundle in ipairs(BUNDLES) do
				if label:find(bundle.pattern) then name = bundle.label break end
			end
			local unit = byLabel[name]
			if not unit then
				unit = { label = name, values = {}, secure = false, sets = {}, clash = {} }
				byLabel[name] = unit
				units[#units + 1] = unit
			end
			unit.sets[#unit.sets + 1] = label
			unit.secure = unit.secure or Secure(set)
			for cvar, value in pairs(set.values) do
				if unit.values[cvar] == nil then
					unit.values[cvar] = value
				elseif not Core.Same(unit.values[cvar], value) then
					unit.clash[#unit.clash + 1] = cvar
				end
			end
		end
	end
	for _, unit in ipairs(units) do
		if #unit.sets > 1 then
			unit.label = ("%s (%d sets)"):format(unit.label, #unit.sets)
			r:Log(("  %s: %s%s"):format(unit.label, table.concat(unit.sets, ", "),
				#unit.clash > 0 and ("; set differently by two, the first kept: " .. table.concat(unit.clash, ", ")) or ""))
		end
	end
	return units
end

local function Names(values)
	local names = {}
	for cvar in pairs(values) do
		if Core.Read(cvar) ~= nil then names[#names + 1] = cvar end
	end
	table.sort(names)
	return names
end

-- Writes values for names; gives the ones that didn't read back as written.
local function Apply(names, values)
	local missed = {}
	for _, cvar in ipairs(names) do
		local ok, err, back = Core.Write(cvar, values[cvar])
		if not Core.Same(back, values[cvar]) then
			missed[#missed + 1] = ("%s=%s (want %s%s)"):format(cvar, tostring(back), tostring(values[cvar]),
				ok and "" or (", " .. tostring(err)))
		end
	end
	return missed
end

-- A/B ------------------------------------------------------------------------------
local function Rates(windows, event)
	local rates, sum = {}, 0
	for i, w in ipairs(windows) do
		local n = w.counts[event] or 0
		rates[i] = n / math.max((w.seconds or SECONDS) - SETTLE, 0.1)
		sum = sum + n
	end
	return rates, sum
end
local function MinMax(list)
	local lo, hi = math.huge, -math.huge
	for _, v in ipairs(list) do lo, hi = math.min(lo, v), math.max(hi, v) end
	return lo, hi
end
local function Mean(list)
	local s = 0
	for _, v in ipairs(list) do s = s + v end
	return #list > 0 and s / #list or 0
end

-- Which events differ, every round the same way (each A window above every B
-- one, or below), by 3 or more in all.
local function Compare(A, B)
	local events = {}
	for _, list in ipairs({ A, B }) do
		for _, w in ipairs(list) do
			for event in pairs(w.counts) do events[event] = true end
		end
	end
	local changed = {}
	for event in pairs(events) do
		if event ~= "CVAR_UPDATE" then
			local a, sa = Rates(A, event)
			local b, sb = Rates(B, event)
			local aLo, aHi = MinMax(a)
			local bLo, bHi = MinMax(b)
			if (aLo > bHi or bLo > aHi) and math.abs(sa - sb) >= 3 then
				changed[#changed + 1] = { event = event, a = Mean(a), b = Mean(b) }
			end
		end
	end
	table.sort(changed, function(x, y) return math.abs(x.a - x.b) > math.abs(y.a - y.b) end)
	return changed
end

local function Bursts(windows)
	local sum = {}
	for _, w in ipairs(windows) do
		for event, n in pairs(w.burst) do sum[event] = (sum[event] or 0) + n end
	end
	return sum
end

local function TotalRate(windows)
	local n, s = 0, 0
	for _, w in ipairs(windows) do
		n = n + w.total
		s = s + math.max((w.seconds or SECONDS) - SETTLE, 0.1)
	end
	return n / s
end

-- One set (or a bundle of sets): Cinematic's values (A) against yours (B),
-- ROUNDS rounds of SECONDS each way. opts.fight: each window in a fight.
local function ABTest(r, label, group, values, opts)
	opts = opts or {}
	local names = Names(values)
	if #names == 0 then
		r:Log(("simprobe set|%s|%s|absent|"):format(label, group))
		return { verdict = "absent" }
	end
	local base = {}
	local differs = false
	for _, cvar in ipairs(names) do
		base[cvar] = Core.Read(cvar)
		r:Keep("cvar:" .. cvar, base[cvar])
		if not Core.Same(base[cvar], values[cvar]) then differs = true end
	end
	if not differs then
		r:Log(("simprobe set|%s|%s|same|already at Cinematic's values here: nothing to compare"):format(label, group))
		return { verdict = "same" }
	end
	local A, B, notes, interfered = {}, {}, {}, {}
	for round = 1, ROUNDS do
		for _, side in ipairs({ "A", "B" }) do
			if opts.before then opts.before() end -- (the fight step: a fight on first)
			if opts.secure and InCombatLockdown() then
				r:WaitFor("Out of the fight, please: these settings can't change in one (hands off till then)",
					{ events = { "PLAYER_REGEN_ENABLED" }, handsOff = true })
			end
			local want = side == "A" and values or base
			local missed = Apply(names, want)
			if #missed > 0 then notes[#notes + 1] = side .. round .. " didn't take: " .. table.concat(missed, ", ") end
			Core.Window(label .. " " .. side .. round, SETTLE)
			local fightTicks, ticks = 0, 0
			for _ = 1, SECONDS * 2 do
				r:Sleep(0.5)
				ticks = ticks + 1
				if Fighting() then fightTicks = fightTicks + 1 end
				for _, cvar in ipairs(names) do
					if not interfered[cvar] and not Core.Same(Core.Read(cvar), want[cvar]) then
						interfered[cvar] = true
						notes[#notes + 1] = ("interference: %s is %s, wanted %s (%s%d)"):format(cvar,
							tostring(Core.Read(cvar)), tostring(want[cvar]), side, round)
					end
				end
			end
			local w = Core.Window(nil)
			w.fight = fightTicks / ticks
			table.insert(side == "A" and A or B, w)
		end
	end
	Apply(names, base)
	local changed = Compare(A, B)
	local parts = {}
	for i = 1, math.min(#changed, 8) do
		local c = changed[i]
		parts[#parts + 1] = ("%s %.2f>%.2f"):format(c.event, c.b, c.a)
	end
	local burstA, burstB = Bursts(A), Bursts(B)
	local bursts = {}
	for event, n in pairs(burstA) do
		if n >= 3 and (burstB[event] or 0) == 0 then bursts[#bursts + 1] = ("%s x%d on"):format(event, n) end
	end
	for event, n in pairs(burstB) do
		if n >= 3 and (burstA[event] or 0) == 0 then bursts[#bursts + 1] = ("%s x%d off"):format(event, n) end
	end
	table.sort(bursts)
	local verdict = next(interfered) and "unreliable" or (#changed > 0 and "changes" or "nothing")
	local a, b = TotalRate(A), TotalRate(B)
	r:Log(("simprobe set|%s|%s|%s|%s"):format(label, group, verdict, table.concat(parts, ", ")))
	r:Log(("  %s: all events %.1f/s yours, %.1f/s Cinematic's; switch bursts: %s"):format(label, b, a,
		#bursts > 0 and table.concat(bursts, ", ") or "none"))
	if opts.fight then
		local share = 0
		for _, w in ipairs(A) do share = share + w.fight end
		for _, w in ipairs(B) do share = share + w.fight end
		r:Log(("  %s: in a fight %.0f%% of the time"):format(label, share / (#A + #B) * 100))
	end
	for _, note in ipairs(notes) do r:Log("  " .. note) end
	return { verdict = verdict, a = a, b = b, changed = changed, windows = { A = A, B = B } }
end

local function Seconds(sets)
	return #sets * ROUNDS * SECONDS * 2 + 5
end

-- Fight reads -------------------------------------------------------------------
local READS = {
	{ "UnitHealth", function(u) return UnitHealth(u) end },
	{ "UnitHealthMax", function(u) return UnitHealthMax(u) end },
	{ "UnitPower", function(u) return UnitPower(u) end },
	{ "UnitPowerMax", function(u) return UnitPowerMax(u) end },
	{ "UnitAffectingCombat", function(u) return UnitAffectingCombat(u) end },
	{ "UnitCastingInfo", function(u) return UnitCastingInfo(u) end },
	{ "UnitChannelInfo", function(u) return UnitChannelInfo(u) end },
	{ "UnitIsDeadOrGhost", function(u) return UnitIsDeadOrGhost(u) end },
	{ "UnitReaction", function(u) return UnitReaction("player", u) end },
	{ "UnitLevel", function(u) return UnitLevel(u) end },
	{ "UnitName", function(u) return UnitName(u) end },
	{ "UnitGUID", function(u) return UnitGUID(u) end },
	{ "UnitThreatSituation", function(u) return UnitThreatSituation and UnitThreatSituation("player", u) end },
	{ "UnitClassification", function(u) return UnitClassification and UnitClassification(u) end },
	{ "aura 1 name", function(u)
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local data = C_UnitAuras.GetAuraDataByIndex(u, 1, "HELPFUL")
			return data and data.name
		end
		return UnitAura and (UnitAura(u, 1, "HELPFUL"))
	end },
	{ "debuff 1 expires", function(u)
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local data = C_UnitAuras.GetAuraDataByIndex(u, 1, "HARMFUL")
			return data and data.expirationTime
		end
		return UnitAura and select(6, UnitAura(u, 1, "HARMFUL"))
	end },
}
local PLAYER_READS = {
	{ "GetUnitSpeed", function() return GetUnitSpeed("player") end },
	{ "UnitPosition", function() return UnitPosition("player") end },
	{ "IsMounted", function() return IsMounted() end },
	{ "GetShapeshiftForm", function() return GetShapeshiftForm and GetShapeshiftForm() end },
}

-- A plate unit to read: one that isn't the target, else the target's own
-- plate (run 2 fought one mob at a time: "plate not seen"). UnitIsUnit can
-- be secret in a fight (rule forever.unit.pettarget-unreadable): under pcall.
local function FirstPlate()
	local own
	for i = 1, 40 do
		local unit = "nameplate" .. i
		if UnitExists(unit) then
			local ok, same = pcall(function() return UnitIsUnit(unit, "target") and true or false end)
			if ok and not same then return unit end
			own = own or unit
		end
	end
	return own
end

-- Every read on each unit, SAMPLES times in the fight: how often plain,
-- secret, nil or an error. One line per unit.
local function SecretReads(r, samples)
	local tally = {}
	local function Note(unit, name, ok, value)
		local key = unit .. "|" .. name
		local t = tally[key] or { plain = 0, secret = 0, none = 0, err = 0, unit = unit, name = name }
		tally[key] = t
		if not ok then t.err = t.err + 1
		elseif value == nil then t.none = t.none + 1
		elseif issecretvalue and issecretvalue(value) then t.secret = t.secret + 1
		else t.plain = t.plain + 1 end
	end
	for _ = 1, samples do
		if not Fighting() then
			r:WaitFor("Keep fighting (or pull the next mob): the reads are taken in a fight",
				{ events = { "PLAYER_REGEN_DISABLED" } })
		end
		local plate = FirstPlate()
		for _, unit in ipairs({ "player", "target", plate or "nameplate1" }) do
			local label = unit:find("^nameplate") and "plate" or unit
			if UnitExists(unit) then
				for _, read in ipairs(READS) do Note(label, read[1], pcall(read[2], unit)) end
			end
		end
		for _, read in ipairs(PLAYER_READS) do Note("player", read[1], pcall(read[2])) end
		r:Sleep(1)
	end
	local byUnit = {}
	for _, t in pairs(tally) do
		byUnit[t.unit] = byUnit[t.unit] or {}
		local word = t.secret > 0 and (t.plain > 0 and "MIXED" or "SECRET") or (t.err > 0 and "ERROR" or
			(t.plain > 0 and "plain" or "nil"))
		table.insert(byUnit[t.unit], ("%s=%s(%d/%d/%d/%d)"):format(t.name, word, t.plain, t.secret, t.none, t.err))
	end
	for _, unit in ipairs({ "player", "target", "plate" }) do
		if byUnit[unit] then
			table.sort(byUnit[unit])
			r:Log(("simprobe reads|%s|%s"):format(unit, table.concat(byUnit[unit], " ")))
		else
			r:Log(("simprobe reads|%s|not seen in the fight"):format(unit))
		end
	end
	r:Log("  (each: plain/secret/nil/error counts over " .. samples .. " looks)")
end

-- How the game runs a frame (for the replay bench) -------------------------------
-- OnUpdate on a frame shown itself under a hidden parent, hidden itself,
-- shown, and with no parent, for 1 s: which run.
local function EngineVisibility(r)
	local counts = { under = 0, self = 0, shown = 0, orphan = 0 }
	local parent = CreateFrame("Frame", nil, UIParent)
	parent:Hide()
	local frames = {
		under = CreateFrame("Frame", nil, parent),
		self = CreateFrame("Frame", nil, UIParent),
		shown = CreateFrame("Frame", nil, UIParent),
		orphan = CreateFrame("Frame"),
	}
	frames.self:Hide()
	for key, frame in pairs(frames) do
		frame:SetScript("OnUpdate", function() counts[key] = counts[key] + 1 end)
	end
	r:Sleep(1)
	for _, frame in pairs(frames) do frame:SetScript("OnUpdate", nil) end
	r:Log(("simprobe engine|onupdate|shown under a hidden parent %d|hidden itself %d|shown %d|no parent %d|in 1 s")
		:format(counts.under, counts.self, counts.shown, counts.orphan))
	r:Verdict(counts.shown > 0, "a shown frame's OnUpdate ran " .. counts.shown .. " times in 1 s")
end

-- Within a frame: the order of four OnUpdates (A, B, C made together, D a
-- quarter second later), a C_Timer.After(0) asked from each OnUpdate, a fast
-- ticker and the game's events. Each callback is noted with GetTime; the
-- notes sharing a time are one frame, in the order they ran. (Run 1 assumed
-- A ran first and placed the rest by it, but its first frame ran C and B
-- before A: OnUpdates don't run in the order made, so the order is now read
-- whole.) Tags: A B C D the OnUpdates; a b c d an After(0) asked from that
-- OnUpdate; T the ticker; E the game's events (a run of them folded to one).
local ORDER_EVENTS = { "UNIT_AURA", "UNIT_POWER_UPDATE", "UNIT_HEALTH", "UPDATE_MOUSEOVER_UNIT", "CURSOR_CHANGED",
	"WORLD_CURSOR_TOOLTIP_UPDATE", "CHAT_MSG_CHANNEL", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
	"MODIFIER_STATE_CHANGED", "UNIT_COMBAT", "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING",
	"SPELL_ACTIVATION_OVERLAY_HIDE", "CHAT_MSG_TRADESKILLS", "COMPANION_UPDATE" }
local function EngineOrder(r)
	local notes, recording = {}, true
	local sameTime, timeAsks = 0, 0
	local function Note(tag)
		if recording then notes[#notes + 1] = { GetTime(), tag } end
	end
	local made = {}
	local function Make(name)
		local f = CreateFrame("Frame", nil, UIParent)
		made[#made + 1] = f
		f:SetScript("OnUpdate", function()
			local t = GetTime()
			Note(name)
			timeAsks = timeAsks + 1
			if GetTime() == t then sameTime = sameTime + 1 end
			C_Timer.After(0, function() Note(name:lower()) end)
		end)
	end
	Make("A") Make("B") Make("C")
	local ticker = C_Timer.NewTicker(0.001, function() Note("T") end)
	local listener = CreateFrame("Frame")
	for _, event in ipairs(ORDER_EVENTS) do pcall(listener.RegisterEvent, listener, event) end
	listener:SetScript("OnEvent", function() Note("E") end)
	local fps0 = GetFramerate and GetFramerate()
	r:Sleep(0.25)
	Make("D")
	r:Sleep(1.5)
	recording = false
	ticker:Cancel()
	listener:UnregisterAllEvents()
	for _, f in ipairs(made) do f:SetScript("OnUpdate", nil) end
	-- One string per frame (the notes sharing a time); the first and last
	-- frames left out (cut in the middle), and only frames D ran in.
	local frames, times = {}, {}
	for _, n in ipairs(notes) do
		local t, tag = n[1], n[2]
		if not frames[t] then
			frames[t] = {}
			times[#times + 1] = t
		end
		local f = frames[t]
		if not (tag == "E" and f[#f] == "E") then f[#f + 1] = tag end
	end
	local kinds, counted = {}, 0
	for i = 2, #times - 1 do
		local seq = table.concat(frames[times[i]])
		if seq:find("D", 1, true) then
			kinds[seq] = (kinds[seq] or 0) + 1
			counted = counted + 1
		end
	end
	local parts = {}
	for seq, n in pairs(kinds) do parts[#parts + 1] = { seq, n } end
	table.sort(parts, function(a, b) return a[2] > b[2] end)
	local list = {}
	for i = 1, math.min(#parts, 6) do list[i] = parts[i][1] .. " x" .. parts[i][2] end
	r:Log(("simprobe engine|sequence|%d frames with D|%s|GetTime the same twice in one OnUpdate %d of %d|fps %.0f then %.0f")
		:format(counted, table.concat(list, ", "), sameTime, timeAsks, tonumber(fps0) or 0,
			tonumber(GetFramerate and GetFramerate()) or 0))
	r:Log("  (one frame each: A B C made together, D 0.25 s later; a b c d their After(0); T a 1 ms ticker; "
		.. "E the game's events)")
	r:Verdict(counted > 0, counted .. " frames read whole")
end

-- Every console command and setting, each setting with its value, default
-- and flags (C_CVar.GetCVarInfo) and help, into CinematicDB.simCVarsLog (one
-- tab-separated line each; Tools/engine/cvars.py reads it).
local function ClientName()
	local toc = select(4, GetBuildInfo()) or 0
	if ns.isRetail then return "retail" end
	if toc >= 16000 and toc < 17000 then return "forever" end
	if toc < 20000 then return "classic_era" end
	return "classic"
end
local function Clean(text)
	return (tostring(text or ""):gsub("[\t\r\n]", " "))
end
local function EngineConsole(r)
	local all = _G.ConsoleGetAllCommands or (C_Console and C_Console.GetAllCommands)
	local info = (C_CVar and C_CVar.GetCVarInfo) or _G.GetCVarInfo
	if not all then
		r:Log("simprobe engine|console|no ConsoleGetAllCommands on this client")
		return r:Skip("no console list on this client")
	end
	local ok, list = pcall(all)
	if not ok or type(list) ~= "table" then
		return r:Fail("ConsoleGetAllCommands failed: " .. tostring(list))
	end
	table.sort(list, function(a, b) return tostring(a.command):lower() < tostring(b.command):lower() end)
	local version, build, _, toc = GetBuildInfo()
	local out = { ("client %s|version %s|build %s|toc %s|at %s"):format(ClientName(), tostring(version), tostring(build),
		tostring(toc), date("%Y-%m-%d %H:%M")) }
	local settings, commands, secure, readOnly, failed = 0, 0, 0, 0, 0
	local names = { "account", "character", "locked", "secure", "readonly" }
	for _, c in ipairs(list) do
		if type(c) == "table" and type(c.command) == "string" then
			if c.commandType == 0 then
				settings = settings + 1
				local got = info and { pcall(info, c.command) } or { false }
				if got[1] then
					local flags = {}
					for k = 4, 8 do if got[k] then flags[#flags + 1] = names[k - 3] end end
					if got[7] then secure = secure + 1 end
					if got[8] then readOnly = readOnly + 1 end
					out[#out + 1] = table.concat({ "cvar", c.command, Clean(got[2]), Clean(got[3]), table.concat(flags, ","),
						Clean(c.help) }, "\t")
				else
					failed = failed + 1
					out[#out + 1] = table.concat({ "cvar", c.command, "", "", "noinfo", Clean(c.help) }, "\t")
				end
			else
				commands = commands + 1
				out[#out + 1] = table.concat({ "cmd", c.command, "", "", "", Clean(c.help) }, "\t")
			end
		end
	end
	CinematicDB.simCVarsLog = out
	r:Log(("simprobe engine|console|%d settings (%d secure, %d read-only, %d without info), %d commands, saved in simCVarsLog")
		:format(settings, secure, readOnly, failed, commands))
	r:Verdict(settings > 0, settings .. " console settings listed")
end

-- Every global function this client has, and every C_ namespace's, into
-- CinematicDB.simGlobalsLog (one name a line, "C_Bank.CloseBankFrame" for a
-- namespace's). Tools/engine/globals.py makes Tools/engine/api/<client>-globals.txt
-- from it and names every call in our code to one that isn't there (a
-- player's CloseBankFrame error on Forever, 2026-12-07, known error
-- shoulder-talk-close-global-gone). Functions of the game's load-on-demand
-- addons count only once loaded. (Once, in the test: one walk of _G.)
local function EngineGlobals(r)
	local version, build, _, toc = GetBuildInfo()
	local names, spaces = {}, 0
	for key, value in pairs(_G) do
		if type(key) == "string" then
			if type(value) == "function" then
				names[#names + 1] = key
			elseif type(value) == "table" and key:find("^C_") then
				spaces = spaces + 1
				for field, fn in pairs(value) do
					if type(field) == "string" and type(fn) == "function" then names[#names + 1] = key .. "." .. field end
				end
			end
		end
	end
	table.sort(names)
	table.insert(names, 1, ("client %s|version %s|build %s|toc %s|at %s"):format(ClientName(), tostring(version),
		tostring(build), tostring(toc), date("%Y-%m-%d %H:%M")))
	CinematicDB.simGlobalsLog = names
	local function Has(name)
		local space, field = name:match("^(C_%w+)%.(.+)$")
		local value = space and type(_G[space]) == "table" and _G[space][field] or _G[name]
		return type(value) == "function"
	end
	r:Log(("simprobe engine|globals|%d functions (%d C_ namespaces), saved in simGlobalsLog; CloseBankFrame %s, "
		.. "C_Bank.CloseBankFrame %s, ClosePetStables %s, C_StableInfo.ClosePetStables %s"):format(#names - 1, spaces,
		tostring(Has("CloseBankFrame")), tostring(Has("C_Bank.CloseBankFrame")), tostring(Has("ClosePetStables")),
		tostring(Has("C_StableInfo.ClosePetStables"))))
	r:Verdict(Has("GetTime"), (#names - 1) .. " global functions listed, GetTime among them")
end

-- Step "facts": which game events come with each change of what Cinematic
-- reads by polling while you walk (2026-12-07, the update tick's walking
-- pace: its second half runs every 0.1 s walking for these). Every frame it
-- reads each fact; every event (RegisterAllEvents, rule
-- forever.events.registerallevents) and the movement calls below are kept for
-- FACT_WINDOW s. A change logs the events FACT_WINDOW s either side of it:
--   facts change|<fact>|<old>|<new>|<t>|<events before, comma-separated>|<after>
-- and at the end each of those events' total fires in the step:
--   facts count|<event>|<fires>        facts seconds|<length>
-- Tools/sim/eventcover.py --probe <log> reads them the way it reads the
-- recordings (the 22 recordings showed no swimming, flying, resting, zone,
-- weather or distance change at all). Test-only reads, ~15 a frame.
local FACT_WINDOW, FACT_MOST = 0.3, 40 -- (seconds either side; changes logged per fact at most)
local FACT_HOOKS = { "JumpOrAscendStart", "AscendStop", "ToggleRun", "StartAutoRun", "StopAutoRun", "ToggleAutoRun",
	"MoveForwardStart", "MoveForwardStop", "MoveBackwardStart", "MoveBackwardStop", "SitStandOrDescendStart" }
-- (The candidates the game's docs list, by name too, for when RegisterAllEvents is refused.)
local FACT_EVENTS = { "NEW_WMO_CHUNK", "MINIMAP_UPDATE_ZOOM", "WEATHER_CHANGED", "MIRROR_TIMER_START", "MIRROR_TIMER_STOP",
	"PLAYER_MAP_CHANGED", "UNIT_IN_RANGE_UPDATE", "PLAYER_IS_GLIDING_CHANGED", "SPEED_UPDATE", "AREA_POIS_UPDATED",
	"ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_UPDATE_RESTING", "PLAYER_MOUNT_DISPLAY_CHANGED" }
local function Bool(fn, ...)
	if type(fn) ~= "function" then return "n/a" end
	local ok, v = pcall(fn, ...)
	if not ok then return "err" end
	if issecretvalue and issecretvalue(v) then return "secret" end
	return v and true or false
end
local function FactsRead()
	local okSpeed, speed = false, 0
	if GetUnitSpeed then okSpeed, speed = pcall(GetUnitSpeed, "player") end
	if not okSpeed or type(speed) ~= "number" or (issecretvalue and issecretvalue(speed)) then speed = -1 end
	local weather = "n/a"
	if C_Weather and C_Weather.GetCurrentWeather then
		local ok, info = pcall(C_Weather.GetCurrentWeather)
		if ok and type(info) == "table" and not (issecretvalue and issecretvalue(info)) then
			local kind, amount = info.type, info.intensity
			weather = (issecretvalue and (issecretvalue(kind) or issecretvalue(amount))) and "secret"
				or (tostring(kind) .. "@" .. (type(amount) == "number" and ("%.1f"):format(amount) or "?"))
		end
	end
	local map = "n/a"
	if C_Map and C_Map.GetBestMapForUnit then
		local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
		map = ok and not (issecretvalue and issecretvalue(id)) and tostring(id) or "err"
	end
	local hasTarget = UnitExists("target") and true or false
	return {
		indoors = Bool(IsIndoors), outdoors = Bool(IsOutdoors), swimming = Bool(IsSwimming),
		underwater = Bool(IsSubmerged), flying = Bool(IsFlying), falling = Bool(IsFalling), mounted = Bool(IsMounted),
		resting = Bool(IsResting), taxi = Bool(UnitOnTaxi, "player"),
		zone = tostring(GetRealZoneText and GetRealZoneText() or ""), subzone = tostring(GetSubZoneText and GetSubZoneText() or ""),
		map = map, weather = weather,
		fast = speed >= 12, walkspeed = speed > 0 and speed < 7 or false, -- (rpwalk-like: under run speed while moving)
		target28 = hasTarget and Bool(CheckInteractDistance, "target", 4) or "none", -- (the near28 word's read)
		target10 = hasTarget and Bool(CheckInteractDistance, "target", 3) or "none",
	}
end
local factProbe = { on = false, hooked = false }
local function FactsNote(name)
	local p = factProbe
	if not p.on then return end
	local now = GetTime()
	local ring = p.ring
	ring[#ring + 1] = { now, name }
	p.counts[name] = (p.counts[name] or 0) + 1
	for _, change in ipairs(p.open) do
		if now - change.at <= FACT_WINDOW then change.after[name] = true end
	end
end
local function FactsHook()
	if factProbe.hooked then return end
	factProbe.hooked = true
	for _, fn in ipairs(FACT_HOOKS) do
		if type(_G[fn]) == "function" then
			hooksecurefunc(fn, function() FactsNote("h:" .. fn) end) -- (hooks stay; FactsNote does nothing when off)
		end
	end
end
local function FactsKeys(set)
	local list = {}
	for name in pairs(set) do list[#list + 1] = name end
	table.sort(list)
	return table.concat(list, ",")
end
local function FactsStep(r)
	local p = factProbe
	p.ring, p.counts, p.open, p.done, p.per, p.inWindow = {}, {}, {}, {}, {}, {}
	p.last = FactsRead()
	p.began = GetTime()
	FactsHook()
	local frame = p.frame or CreateFrame("Frame")
	p.frame = frame
	frame:SetScript("OnEvent", function(_, event) FactsNote(event) end)
	frame:SetScript("OnUpdate", function()
		local now = GetTime()
		-- (The ring: only FACT_WINDOW s back.)
		local ring, keep = p.ring, 1
		while ring[keep] and now - ring[keep][1] > FACT_WINDOW do keep = keep + 1 end
		if keep > 1 then
			local moved = {}
			for i = keep, #ring do moved[#moved + 1] = ring[i] end
			p.ring = moved
		end
		-- (Changes whose after-window is over: logged.)
		for i = #p.open, 1, -1 do
			local change = p.open[i]
			if now - change.at > FACT_WINDOW then
				table.remove(p.open, i)
				for name in pairs(change.before) do p.inWindow[name] = true end
				for name in pairs(change.after) do p.inWindow[name] = true end
				r:Log(("facts change|%s|%s|%s|%.3f|%s|%s"):format(change.fact, tostring(change.old), tostring(change.new),
					change.at - p.began, FactsKeys(change.before), FactsKeys(change.after)))
			end
		end
		local read = FactsRead()
		for fact, value in pairs(read) do
			local old = p.last[fact]
			if value ~= old then
				p.per[fact] = (p.per[fact] or 0) + 1
				if p.per[fact] <= FACT_MOST then
					local before = {}
					for _, entry in ipairs(p.ring) do before[entry[2]] = true end
					p.open[#p.open + 1] = { fact = fact, old = old, new = value, at = now, before = before, after = {} }
				end
			end
		end
		p.last = read
	end)
	-- (Every event; refused, each event Cinematic's code names (way B, ns.SIM_EVENTS).)
	if pcall(frame.RegisterAllEvents, frame) then
		r:Log("facts events|all")
	else
		local n = 0
		for _, name in ipairs(ns.SIM_EVENTS or {}) do
			if not SkipByName(name) and pcall(frame.RegisterEvent, frame, name) then n = n + 1 end
		end
		for _, name in ipairs(FACT_EVENTS) do
			if pcall(frame.RegisterEvent, frame, name) then n = n + 1 end
		end
		r:Log("facts events|list " .. n .. " (RegisterAllEvents refused)")
	end
	p.on = true
	r:Log("facts start|" .. FactsKeys(p.last) .. "|" .. (function()
		local parts = {}
		for fact, value in pairs(p.last) do parts[#parts + 1] = fact .. "=" .. tostring(value) end
		table.sort(parts)
		return table.concat(parts, " ")
	end)())
	-- (Done with nothing changed yet asks again: qee56 was over in 3 s, nothing to read.)
	while true do
		r:WaitFor("Move around, any of: into an inn and out, take a flight path (all the way to landing), "
			.. "across a zone border, into water (stay at the surface, then dive), mount up or fly if you can. "
			.. "Press Done when you've had enough.",
			{ buttons = { "Done" } })
		local any = next(p.per) ~= nil
		if any then break end
		local _, answer = r:WaitFor("Nothing has changed yet (you're where you started). Keep going, or stop here?",
			{ buttons = { "Keep going", "Stop here" } })
		if answer ~= "Keep going" then break end
	end
	frame:UnregisterAllEvents()
	frame:SetScript("OnUpdate", nil)
	p.on = false
	local now = GetTime()
	for _, change in ipairs(p.open) do -- (cut short by Done: logged with what came)
		for name in pairs(change.before) do p.inWindow[name] = true end
		for name in pairs(change.after) do p.inWindow[name] = true end
		r:Log(("facts change|%s|%s|%s|%.3f|%s|%s"):format(change.fact, tostring(change.old), tostring(change.new),
			change.at - p.began, FactsKeys(change.before), FactsKeys(change.after)))
	end
	local names = {}
	for name in pairs(p.inWindow) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do r:Log(("facts count|%s|%d"):format(name, p.counts[name] or 0)) end
	r:Log(("facts seconds|%.1f"):format(now - p.began))
	local seen, none = {}, {}
	for fact in pairs(p.last) do
		if (p.per[fact] or 0) > 0 then seen[#seen + 1] = fact .. " " .. p.per[fact] else none[#none + 1] = fact end
	end
	table.sort(seen)
	table.sort(none)
	r:Log("facts changed: " .. (seen[1] and table.concat(seen, ", ") or "none"))
	r:Log("facts never changed: " .. (none[1] and table.concat(none, ", ") or "none"))
	r:Verdict(seen[1] ~= nil, ("%d fact(s) changed in %.0f s"):format(#seen, now - p.began))
end

-- The test -------------------------------------------------------------------------
ns.TestKit.Define({
	name = "simprobe",
	key = "simProbeTest",
	title = "Simulation probe",
	about = "what the game sends and how Cinematic's game settings change it, for the recorder (about 15 min of play)",
	needs = "a busy city, quest objects or NPCs nearby, then mobs to fight (about 15 minutes of play); "
		.. "the facts step: anywhere, a building, water or a ledge near helps",
	gamepad = false, -- (the facts step hears the keyboard's movement calls; a stick sends none)
	files = { "Dev/SimCore.lua", "Dev/SimProbeTest.lua" },
	cvars = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowFriends", "SoftTargetInteract" },
	context = function()
		return ("probe: %d game settings sets, way B list %d names, RegisterAllEvents %s, CombatLogGetCurrentEventInfo %s")
			:format(#(ns.cvarSets or {}), #(ns.SIM_EVENTS or {}), tostring(CreateFrame("Frame").RegisterAllEvents ~= nil),
				type(CombatLogGetCurrentEventInfo))
	end,
	putBack = function(extra)
		local back, waiting = 0, 0
		local later = {}
		for key, value in pairs(extra) do
			local cvar = type(key) == "string" and key:match("^cvar:(.+)$")
			if cvar and type(value) == "string" then
				if InCombatLockdown() and cvar:lower():find("^softtarget") then
					later[cvar] = value
					waiting = waiting + 1
				else
					Core.Write(cvar, value)
					back = back + 1
				end
			end
		end
		if next(later) then
			local f = CreateFrame("Frame")
			f:RegisterEvent("PLAYER_REGEN_ENABLED")
			f:SetScript("OnEvent", function(self)
				self:UnregisterAllEvents()
				for cvar, value in pairs(later) do Core.Write(cvar, value) end
			end)
		end
		Core.Stop()
		local resumed = false
		if extra.paused and ns.IsSuspended and ns.IsSuspended() and ns.Resume then
			ns.suspendQuiet = true
			ns.Resume()
			ns.suspendQuiet = nil
			resumed = true
		end
		return ("%d game settings put back%s%s"):format(back,
			waiting > 0 and (", " .. waiting .. " after the fight") or "", resumed and ", Cinematic resumed" or "")
	end,
	steps = {
		{ key = "engine", title = "how the game runs a frame; every console setting and global function saved", seconds = 5,
			run = function(r)
				if not r:Proven("simprobe run 1 (2026-11-30, Forever): shown 15, under a hidden parent 0, hidden 0, no parent 15") then
					EngineVisibility(r)
				end
				if not r:Proven("simprobe run 2 (2026-12-01, Forever): dcbaTDCBA x45 of 52 frames (After(0)s, ticker, "
					.. "OnUpdates newest first), GetTime fixed 226/226") then
					EngineOrder(r)
				end
				if not r:Proven("simprobe run 1 (2026-11-30, Forever): 1800 settings saved, Tools/engine/api/forever-cvars.txt") then
					EngineConsole(r)
				end
				EngineGlobals(r)
			end },
		{ key = "events", title = "every event heard, the combat log, blocked?", blockedOk = true, seconds = 10,
			proven = "simprobe run 1 (2026-11-30, Forever): RegisterAllEvents took, 8 kinds in 8 s, no BLOCKED (way A); "
				.. "the combat log's readers are looked at in the fight step now",
			run = function(r)
				if InCombatLockdown() then
					r:WaitFor("Out of the fight, please (hands off till then)",
						{ events = { "PLAYER_REGEN_ENABLED" }, handsOff = true })
				end
				Pause(r)
				local blocked0 = BlockedCount()
				Core.readCombatLog = true
				Core.onCombatLog = function(n, info)
					local types = {}
					for i = 2, math.min(#info, 13) do
						local v = info[i]
						types[#types + 1] = (issecretvalue and issecretvalue(v)) and "secret" or type(v)
					end
					r:Log(("  combat log payload %d: call ok=%s, %d fields: %s"):format(n, tostring(info[1]),
						#info - 1, table.concat(types, ",")))
				end
				local ok, err = pcall(Core.Listen, "all")
				Core.Window("all events", 0)
				r:Sleep(8)
				local w = Core.Window(nil)
				local kinds = 0
				for _ in pairs(w.counts) do kinds = kinds + 1 end
				local blocked = BlockedCount() - blocked0
				r:Log(("simprobe events|all|call ok=%s %s|kinds %d|events %d|combat log %d (secret payloads %d)|blocked +%d|cost %.2f ms")
					:format(tostring(ok), err and tostring(err) or "", kinds, w.total, w.counts.COMBAT_LOG_EVENT_UNFILTERED or 0,
						w.combatLogSecret, blocked, w.cost))
				if ok and kinds > 0 and blocked == 0 then
					state.mode = "all"
					r:Pass("RegisterAllEvents: " .. kinds .. " kinds heard, no BLOCKED: way A for the rest")
				else
					state.mode = "list"
					Listen()
					r:Pass(("answered NO: RegisterAllEvents ok %s, %d kinds, blocked +%d: way B (%d names registered, %d unknown) for the rest")
						:format(tostring(ok), kinds, blocked, Core.registered or 0, Core.unknown or 0))
				end
				-- (Which readers there are is a fact, not a pass or fail: Forever has
				-- no CombatLogGetCurrentEventInfo, run 1.)
				local readers = {}
				for event, get in pairs(Core.COMBAT_LOG) do readers[#readers + 1] = event .. " " .. type(get()) end
				table.sort(readers)
				r:Log("  combat log readers: " .. table.concat(readers, ", "))
				local top = {}
				for event, n in pairs(w.counts) do top[#top + 1] = { event, n } end
				table.sort(top, function(a, b) return a[2] > b[2] end)
				local parts = {}
				for i = 1, math.min(#top, 15) do parts[#parts + 1] = top[i][1] .. " " .. top[i][2] end
				r:Log("  most heard (8 s): " .. table.concat(parts, ", "))
			end },
		{ key = "settings", title = "every game settings set: there, takes, CVAR_UPDATE, put back", seconds = 15,
			proven = "simprobe run 1 (2026-11-30, Forever): 63 sets, 116 settings took, 0 didn't, 31 not on the client",
			run = function(r)
				if InCombatLockdown() then
					r:WaitFor("Out of the fight, please (hands off till then)",
						{ events = { "PLAYER_REGEN_ENABLED" }, handsOff = true })
				end
				Pause(r)
				Listen()
				local sets = ns.cvarSets or {}
				local took, missed, absent, total = 0, 0, 0, 0
				local groups = {}
				for _, set in ipairs(sets) do
					local group = DevOnly(set) and "dev" or GroupOf(set)
					groups[group] = (groups[group] or 0) + 1
					local parts = {}
					local cvars = {}
					for cvar in pairs(set.values or {}) do cvars[#cvars + 1] = cvar end
					table.sort(cvars)
					for _, cvar in ipairs(cvars) do
						total = total + 1
						local want = set.values[cvar]
						local was = Core.Read(cvar)
						if was == nil then
							absent = absent + 1
							parts[#parts + 1] = cvar .. " ABSENT"
						else
							r:Keep("cvar:" .. cvar, was)
							local at = GetTime()
							local _, err, back = Core.Write(cvar, want)
							r:Sleep(0.1)
							local updated = Core.CVarUpdatedSince(cvar, at)
							local ok = Core.Same(back, want)
							if ok then took = took + 1 else missed = missed + 1 end
							Core.Write(cvar, was)
							local backAgain = Core.Read(cvar)
							parts[#parts + 1] = ("%s %s->%s %s upd=%s back=%s%s"):format(cvar, tostring(was), tostring(want),
								ok and "took" or ("NO(" .. tostring(back) .. ")"), updated and "y" or "n",
								Core.Same(backAgain, was) and "y" or ("NO(" .. tostring(backAgain) .. ")"),
								err and (" err=" .. tostring(err)) or "")
						end
					end
					r:Log(("simprobe setting|%s|%s|%s|%s"):format(tostring(set.label), group,
						Secure(set) and "secure" or "-", table.concat(parts, "; ")))
				end
				local g = {}
				for group, n in pairs(groups) do g[#g + 1] = group .. " " .. n end
				table.sort(g)
				r:Log(("  %d sets (%s), %d settings: %d took, %d didn't, %d not on this client"):format(#sets,
					table.concat(g, ", "), total, took, missed, absent))
				r:Verdict(#sets > 0, #sets .. " sets found")
				r:Verdict(missed == 0, missed .. " settings didn't read back as written")
			end },
		{ key = "bulk", title = "the sets expected to change nothing sent: all on vs yours", seconds = 45,
			proven = "simprobe run 1 (2026-11-30, Forever): the 13 camera and cursor sets together changed nothing sent",
			run = function(r)
				if InCombatLockdown() then
					r:WaitFor("Out of the fight, please (hands off till then)",
						{ events = { "PLAYER_REGEN_ENABLED" }, handsOff = true })
				end
				Pause(r)
				Listen()
				local values, labels, clash = {}, {}, {}
				for _, unit in ipairs(Units(r, "bulk")) do
					for _, label in ipairs(unit.sets) do labels[#labels + 1] = label end
					for cvar, value in pairs(unit.values) do
						if values[cvar] ~= nil and not Core.Same(values[cvar], value) then clash[#clash + 1] = cvar end
						if values[cvar] == nil then values[cvar] = value end
					end
				end
				r:Log("  bulk sets: " .. table.concat(labels, ", "))
				if #clash > 0 then r:Log("  two bulk sets want different values (the first kept): " .. table.concat(clash, ", ")) end
				r:Prompt("Hands off: switching the camera and cursor settings back and forth (about 40 s)", nil,
					ROUNDS * SECONDS * 2, nil, true)
				local result = ABTest(r, "bulk (" .. #labels .. " sets)", "bulk", values)
				r:Verdict(result.verdict ~= "unreliable", "bulk A/B " .. result.verdict)
			end },
		{ key = "city", title = "a busy city: each plate set A/B, then a minute with every send-more set on",
			proven = "simprobe run 2 (2026-12-01, Forever, Stormwind): the minute clean, 26.8 events/s, 111 KB a minute, "
				.. "recorder 5.5 ms/s, 40 plates held (GetNamePlates 40, highest nameplate40)",
			run = function(r)
			local sets = Units(r, "plates")
			-- (Run 1's A/B: only "Duel plates" and "Friendly player plates on" sent
			-- more, both by nameplateShowFriendlyPlayers 0 -> 1. Its weighed
			-- minute is redone: the AFK camera ran in it, and plates were only
			-- counted up to nameplate40.)
			local abProven = r:Proven("simprobe run 1 (2026-11-30, Forever): each plate set A/B; send-more: "
				.. "Duel plates, Friendly player plates on")
			local seconds = (abProven and 0 or Seconds(sets)) + SIZE_SECONDS
			r:WaitFor("Go to a busy city (players and NPCs around), out of fights, then click Ready. "
				.. "Stand still there for about " .. math.ceil(seconds / 60) .. (seconds > 60 and " minutes." or " minute."),
				{ buttons = { "Ready" } })
			Pause(r)
			Listen()
			Core.foreign, Core.watchForeign = {}, true
			r:Prompt("Hands off: stand still in the city while the plate settings switch back and forth", nil,
				seconds, nil, true)
			local more = {}
			for _, set in ipairs(sets) do
				if abProven then
					if set.label == "Duel plates" or set.label == "Friendly player plates on" then more[#more + 1] = set end
				else
					local result = ABTest(r, set.label, "plates", set.values, { secure = set.secure })
					if result.verdict == "changes" and result.a > result.b then more[#more + 1] = set end
				end
			end
			-- A minute with every set that sent more on (the first set's value where two want one setting).
			local values, labels = {}, {}
			for _, set in ipairs(more) do
				labels[#labels + 1] = set.label
				for cvar, value in pairs(set.values) do
					if values[cvar] == nil then values[cvar] = value end
				end
			end
			local names = Names(values)
			for _, cvar in ipairs(names) do r:Keep("cvar:" .. cvar, Core.Read(cvar)) end
			local base = {}
			for _, cvar in ipairs(names) do base[cvar] = Core.Read(cvar) end
			Apply(names, values)
			Core.ForgetSnapshots()
			Core.Snapshot()
			Core.Window("city minute", 0)
			local plates, platesMax, looks = 0, 0, 0
			local game, gameMax, gameLooks, highest = 0, 0, 0, 0
			local stop = GetTime() + SIZE_SECONDS
			while GetTime() < stop do
				r:Sleep(SNAPSHOT_EVERY)
				local _, units, count, top = Core.Snapshot()
				plates, platesMax, looks = plates + units, math.max(platesMax, units), looks + 1
				if count then game, gameMax, gameLooks = game + count, math.max(gameMax, count), gameLooks + 1 end
				highest = math.max(highest, top or 0)
			end
			local w = Core.Window(nil)
			Apply(names, base)
			r:Log(("simprobe plates|city|by token avg %.1f max %d|GetNamePlates avg %s max %s|highest nameplateN %d")
				:format(looks > 0 and plates / looks or 0, platesMax,
					gameLooks > 0 and ("%.1f"):format(game / gameLooks) or "none", gameLooks > 0 and tostring(gameMax) or "none",
					highest))
			ForeignWrites(r, "city")
			local top = {}
			for event, n in pairs(w.counts) do top[#top + 1] = { event, n } end
			table.sort(top, function(a, b) return a[2] > b[2] end)
			local parts = {}
			for i = 1, math.min(#top, 15) do parts[#parts + 1] = ("%s %.1f/s"):format(top[i][1], top[i][2] / w.seconds) end
			r:Log(("simprobe size|city|%.0f s|events %.1f/s|%.0f KB a minute (events and snapshots)|recorder %.3f ms/s|plates avg %.1f max %d|send-more sets: %s")
				:format(w.seconds, w.total / w.seconds, w.bytes / w.seconds * 60 / 1024, w.cost / w.seconds,
					looks > 0 and plates / looks or 0, platesMax, #labels > 0 and table.concat(labels, ", ") or "none"))
			r:Log("  most heard: " .. table.concat(parts, ", "))
			r:Verdict(w.total > 0, "events heard in the city minute: " .. w.total)
		end },
		{ key = "soft", title = "quest objects and NPCs: the soft targeting sets A/B",
			proven = "simprobe run 1 (2026-11-30, Forever): Quest soft targeting and Fishing reel send PLAYER_SOFT_INTERACT_CHANGED "
				.. "(0 > 1.8/s, 0 > 0.8/s); Object icons hidden already at its values",
			run = function(r)
			local sets = Units(r, "soft")
			r:WaitFor("Stand by quest objects or NPCs you can talk to (a few around you), out of fights, then click "
				.. "Ready and walk slowly among them for about " .. math.ceil(Seconds(sets) / 60) .. " minutes.",
				{ buttons = { "Ready" } })
			Pause(r)
			Listen()
			r:Prompt("Walk slowly among the objects and NPCs (no fights): soft targeting switching back and forth", nil,
				Seconds(sets))
			for _, set in ipairs(sets) do
				ABTest(r, set.label, "soft", set.values, { secure = true })
			end
			r:Verdict(#sets > 0, #sets .. " soft targeting sets tested")
		end },
		-- (Run 2 put the combat log last, after 6 settings A/B each needing a
		-- fight on for 36 s, with no countdown: the fight dragged on past 4
		-- minutes and was skipped before the combat log. Now the combat log
		-- comes first, the A/B is left out (proven too noisy in a fight), and
		-- the box counts the fighting seconds down.)
		{ key = "fight", title = "fights: the combat log, secret reads (A/B and fight writes proven in run 2)",
			proven = "simprobe run 3 (2026-12-01, Forever): no combat log reaches addons (neither event heard by "
				.. "RegisterAllEvents, no reader, IsCombatLogRestricted true); UNIT_COMBAT the one secret-argument event; "
				.. "reads as run 2 (a plate's reads: no plate up, not known)",
			blockedOk = true, run = function(r)
			local sets = Units(r, "fight")
			local raid = SetsIn("raid")
			r:WaitFor("Find mobs to fight (one after another, or a training dummy) and pull the first one. "
				.. "About " .. (FIGHT_SECONDS + 15) .. " seconds of fighting in all; the box counts it down.",
				{ events = { "PLAYER_REGEN_DISABLED" } })
			Pause(r)
			Listen()
			Core.foreign, Core.watchForeign = {}, true
			Core.readCombatLog = true
			Core.onCombatLog = function(n, info, event)
				local types = {}
				for i = 2, math.min(#info, 13) do
					local v = info[i]
					types[#types + 1] = (issecretvalue and issecretvalue(v)) and "secret" or type(v)
				end
				r:Log(("  combat log payload %d (%s): call ok=%s%s, %d fields: %s"):format(n, event, tostring(info[1]),
					info[1] and "" or (" " .. tostring(info[2])), #info - 1, table.concat(types, ",")))
			end
			-- The fight's events first: the combat log, which carry secret
			-- arguments. FIGHT_SECONDS counted only while in a fight.
			Core.Window("fight events", 0)
			local fought = 0
			while fought < FIGHT_SECONDS do
				if not Fighting() then -- (the window stays open: the combat log is what it's for)
					r:WaitFor(("Pull the next mob: %d of %d seconds of fighting left"):format(FIGHT_SECONDS - fought + 15,
						FIGHT_SECONDS + 15), { events = { "PLAYER_REGEN_DISABLED" } })
				end
				if fought % 5 == 0 then
					r:Prompt(("Keep fighting: %d seconds left"):format(FIGHT_SECONDS - fought + 15), nil, nil, nil, false)
				end
				r:Sleep(1)
				fought = fought + 1
			end
			local w = Core.Window(nil)
			local secret = {}
			for event, n in pairs(w.secretArgs) do secret[#secret + 1] = ("%s %d/%d"):format(event, n, w.counts[event] or n) end
			table.sort(secret)
			r:Log(("simprobe secretargs|%s"):format(#secret > 0 and table.concat(secret, ", ") or "none"))
			local by = {}
			for event, get in pairs(Core.COMBAT_LOG) do
				by[#by + 1] = ("%s heard %d read %d (reader %s)"):format(event, w.counts[event] or 0,
					w.combatLogBy[event] or 0, type(get()))
			end
			table.sort(by)
			local restricted = "no call"
			if C_CombatLog and C_CombatLog.IsCombatLogRestricted then
				local ok, value = pcall(C_CombatLog.IsCombatLogRestricted)
				restricted = ok and tostring(value) or ("error " .. tostring(value))
			end
			r:Log(("simprobe combatlog|%s|read %d|secret payloads %d|IsCombatLogRestricted %s|mode %s"):format(
				table.concat(by, "; "), w.combatLog, w.combatLogSecret, restricted, Mode()))
			-- Then the reads (about 12 s more), the target's own plate when no other is up.
			SecretReads(r, 12)
			if not r:Proven("simprobe run 2 (2026-12-01, Forever): same-value writes in a fight: SoftTargetIconGameObject, "
				.. "SoftTargetNameplateInteract, nameplateShowEnemies not blocked; nameplateMaxDistance (secure flag) blocked") then
				FightWrites(r)
			end
			if not r:Proven("simprobe run 2 (2026-12-01, Forever): the fight sets' A/B is noise (each fight sends "
				.. "differently; DAMAGE_METER, UNIT_HEALTH rates moved with the pulls, not the settings): the recorder holds them on") then
				for _, set in ipairs(sets) do
					if not set.secure then ABTest(r, set.label, "fight", set.values, { fight = true }) end
				end
			end
			for _, set in ipairs(raid) do
				r:Log(("simprobe set|%s|raid|skipped|raid frames: needs a raid"):format(tostring(set.label)))
			end
			ForeignWrites(r, "fight")
			r:Verdict(w.total > 0, "events in the fight: " .. w.total)
		end },
		{ key = "platecombat", title = "other players' plates: does UnitAffectingCombat read on a plate unit, and is it true for a player in a fight",
			needs = "the open world (not a city) with other players' nameplates in view, ideally someone fighting near you; up to two minutes",
			run = function(r)
			-- (Reads only: no setting changed, nothing to put back.)
			local function Kind(unit)
				local ok, isPlayer = pcall(UnitIsPlayer, unit)
				if not ok or (issecretvalue and issecretvalue(isPlayer)) then return "kind unreadable" end
				local ok2, attack = pcall(UnitCanAttack, "player", unit)
				if not ok2 or (issecretvalue and issecretvalue(attack)) then return "kind unreadable" end
				return (attack and "enemy " or "friendly ") .. (isPlayer and "player" or "npc")
			end
			local function Count(kind)
				local n = 0
				for i = 1, 40 do
					local unit = "nameplate" .. i
					if UnitExists(unit) and Kind(unit) == kind then n = n + 1 end
				end
				return n
			end
			r:Log(("simprobe platecombat|setup|nameplateShowFriends %s|nameplateShowAll %s|place %s"):format(
				tostring(GetCVar("nameplateShowFriends")), tostring(GetCVar("nameplateShowAll")),
				tostring(ns.GetPlaceType and ns.GetPlaceType())))
			-- (Run 1, q135d, was in Stormwind with nobody fighting: 2162 plain false. This one waits for the open
			-- world, and reads up to 120 s, ending 10 s after the first plate that reads true.)
			r:WaitFor("Go out into the open world (not a city) where other players' nameplates are on screen, "
				.. "ideally with someone fighting nearby. The test starts by itself.",
				{ check = function()
					if ns.GetPlaceType and ns.GetPlaceType() == nil and not IsInInstance() and Count("friendly player") > 0 then
						return "in the open world, a friendly player's plate is up"
					end
				end })
			local tally, groupTally, firstTrue = {}, {}, {}
			local function Note(t, key, ok, value)
				local w = t[key] or { yes = 0, no = 0, secret = 0, none = 0, err = 0 }
				t[key] = w
				if not ok then w.err = w.err + 1
				elseif value == nil then w.none = w.none + 1
				elseif issecretvalue and issecretvalue(value) then w.secret = w.secret + 1
				elseif value then w.yes = w.yes + 1
				else w.no = w.no + 1 end
			end
			local mineFight, looks, plates = 0, 0, 0
			local lastTrue
			for second = 1, 120 do
				if lastTrue and second - lastTrue > 10 then break end
				if second % 5 == 1 then
					r:Prompt(("Reading other players' plates: up to %d more seconds. A fight near you makes it count."):format(121 - second),
						nil, nil, nil, true)
				end
				local mine = Fighting()
				if mine then mineFight = mineFight + 1 end
				looks = looks + 1
				for i = 1, 40 do
					local unit = "nameplate" .. i
					if UnitExists(unit) and not UnitIsUnit(unit, "player") then
						plates = plates + 1
						local kind = Kind(unit)
						local ok, value = pcall(UnitAffectingCombat, unit)
						Note(tally, kind, ok, value)
						if kind == "friendly player" then
							local inGroup = UnitInParty(unit) or UnitInRaid(unit)
							Note(groupTally, inGroup and "in your group" or "not in your group", ok, value)
							if ok and value == true and not (issecretvalue and issecretvalue(value)) and #firstTrue < 5 then
								lastTrue = second
							firstTrue[#firstTrue + 1] = ("%s (%s, %s s, you %s)"):format(unit,
									inGroup and "group" or "not group", second, mine and "fighting" or "not")
							end
						end
					end
				end
				r:Sleep(1)
			end
			local function Say(t)
				local list = {}
				for key, w in pairs(t) do
					list[#list + 1] = ("%s: true %d, false %d, secret %d, nil %d, error %d"):format(key, w.yes, w.no,
						w.secret, w.none, w.err)
				end
				table.sort(list)
				return #list > 0 and table.concat(list, " | ") or "none seen"
			end
			r:Log(("simprobe platecombat|by kind|%s"):format(Say(tally)))
			r:Log(("simprobe platecombat|friendly players|%s"):format(Say(groupTally)))
			r:Log(("simprobe platecombat|first true|%s"):format(#firstTrue > 0 and table.concat(firstTrue, "; ") or "none"))
			r:Log(("simprobe platecombat|looks %d, plate reads %d, seconds you fought %d"):format(looks, plates, mineFight))
			local friendly = tally["friendly player"]
			r:Verdict(friendly ~= nil, friendly and "friendly players' plates read" or "no friendly player's plate was read")
		end },
		{ key = "facts", title = "which events come with each change of the facts read by polling (indoors, swimming...)",
			run = FactsStep },
	},
})
