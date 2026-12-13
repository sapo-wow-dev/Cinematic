-- The replay bench (Tools/sim/bench.lua) checked (Lua 5.1, or Tools/offline/run.py):
--   lua5.1 Tools/offline/simbench.lua
-- Its game behaviours one by one (each from an engine rule where one says:
-- OnUpdate only up a shown chain, the combat log forbidden by name on
-- Forever, SoftTarget settings blocked in a fight, secrets erroring on
-- arithmetic; timers; unit-filtered events), then Cinematic through the
-- synthetic scenarios in real profiles: no errors, no safety stop, every loop
-- named by who set it, CineMode as the profile says in a fight, and the same
-- report twice (counts, not chance). PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local Bench = dofile("Tools/sim/bench.lua")
local Synthetic = dofile("Tools/sim/synthetic.lua")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Blocked(bench, word)
	for key, n in pairs(bench.count.blocked) do
		if key:find(word, 1, true) then return n end
	end
	return 0
end

-- The engine, piece by piece (a bench with nothing played: counting on).
for _, client in ipairs({ "forever", "retail" }) do
	print("== engine, " .. client)
	local bench = Bench.New({ client = client, fps = 10 })
	bench.counting = true
	local rules = 0
	for _ in pairs(bench.data.rules) do rules = rules + 1 end
	Check("engine rules read", rules > 300, rules)
	-- OnUpdate: shown under a hidden parent none, hidden none, shown and no parent yes.
	local parent = CreateFrame("Frame", nil, UIParent)
	parent:Hide()
	local ran = { under = 0, self = 0, shown = 0, orphan = 0 }
	local frames = { under = CreateFrame("Frame", nil, parent), self = CreateFrame("Frame", nil, UIParent),
		shown = CreateFrame("Frame", nil, UIParent), orphan = CreateFrame("Frame") }
	frames.self:Hide()
	for key, f in pairs(frames) do f:SetScript("OnUpdate", function() ran[key] = ran[key] + 1 end) end
	for _ = 1, 5 do bench:Step(0.1) end
	Check("OnUpdate only up a shown chain (rule all.frame.onupdate-visible-only)",
		ran.under == 0 and ran.self == 0 and ran.shown == 5 and ran.orphan == 5,
		("%d %d %d %d"):format(ran.under, ran.self, ran.shown, ran.orphan))
	for _, f in pairs(frames) do f:SetScript("OnUpdate", nil) end
	-- Within a frame: After(0)s asked last frame, then OnUpdates newest first
	-- (rule all.frame.in-frame-order: dcbaTDCBA).
	local order = {}
	local made = {}
	for _, name in ipairs({ "A", "B", "C" }) do
		local fr = CreateFrame("Frame", nil, UIParent)
		made[#made + 1] = fr
		fr:SetScript("OnUpdate", function()
			order[#order + 1] = name
			C_Timer.After(0, function() order[#order + 1] = name:lower() end)
		end)
	end
	bench:Step(0.1)
	order = {}
	bench:Step(0.1)
	for _, fr in ipairs(made) do fr:SetScript("OnUpdate", nil) end
	Check("a frame: After(0)s in the order asked, then OnUpdates newest first (rule all.frame.in-frame-order)",
		table.concat(order) == "cbaCBA", table.concat(order))
	-- Timers: After(0) next step, a ticker repeating, a cancelled one never.
	local fired = { after = 0, ticker = 0, cancelled = 0 }
	C_Timer.After(0, function() fired.after = fired.after + 1 end)
	local ticker = C_Timer.NewTicker(0.1, function() fired.ticker = fired.ticker + 1 end)
	local gone = C_Timer.NewTimer(0.1, function() fired.cancelled = fired.cancelled + 1 end)
	gone:Cancel()
	for _ = 1, 3 do bench:Step(0.1) end
	ticker:Cancel()
	for _ = 1, 3 do bench:Step(0.1) end
	Check("timers: After(0) once, a ticker each step till cancelled, a cancelled one never",
		fired.after == 1 and fired.ticker == 3 and fired.cancelled == 0,
		("%d %d %d"):format(fired.after, fired.ticker, fired.cancelled))
	-- Unit-filtered events.
	local got = {}
	local f = CreateFrame("Frame")
	f:RegisterUnitEvent("UNIT_HEALTH", "target")
	f:SetScript("OnEvent", function(_, _, unit) got[#got + 1] = unit end)
	bench:Fire("UNIT_HEALTH", "player")
	bench:Fire("UNIT_HEALTH", "target")
	Check("RegisterUnitEvent: only its unit", #got == 1 and got[1] == "target", table.concat(got, ","))
	f:UnregisterAllEvents()
	bench:Fire("UNIT_HEALTH", "target")
	Check("UnregisterAllEvents: none after", #got == 1, #got)
	local all = CreateFrame("Frame")
	local heard = 0
	all:RegisterAllEvents()
	all:SetScript("OnEvent", function() heard = heard + 1 end)
	bench:Fire("SOME_EVENT")
	Check("RegisterAllEvents hears any event", heard == 1, heard)
	all:UnregisterAllEvents()
	-- The combat log by name: forbidden on Forever (rule), not retail's.
	local log = CreateFrame("Frame")
	log:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
	local blocked = Blocked(bench, "forever.combatlog.cleu-forbidden")
	Check("combat log by name: " .. (client == "forever" and "blocked (rule forever.combatlog.cleu-forbidden)" or "allowed"),
		(blocked == 1) == (client == "forever") and log:IsEventRegistered("COMBAT_LOG_EVENT_UNFILTERED") == (client ~= "forever"),
		blocked)
	-- SoftTarget settings in a fight: blocked on both (rule forever.softtarget.cvars-protected-combat).
	bench.state.player.combat = true
	SetCVar("SoftTargetInteract", "3")
	bench.state.player.combat = false
	Check("SoftTargetInteract (flagged secure) in a fight blocked, not written", Blocked(bench, "SetCVar SoftTargetInteract") == 1
		and GetCVar("SoftTargetInteract") ~= "3", Blocked(bench, "SetCVar SoftTargetInteract"))
	-- An unflagged SoftTarget setting in a fight: written on Forever (rule
	-- forever.cvar.secure-flag); with no settings list (retail here), blocked
	-- by the older rule.
	if bench.data.HasCVar("SoftTargetIconGameObject") ~= nil then
		bench.state.player.combat = true
		SetCVar("SoftTargetIconGameObject", "1")
		bench.state.player.combat = false
		Check("SoftTargetIconGameObject (not flagged) in a fight written (rule forever.cvar.secure-flag)",
			Blocked(bench, "SetCVar SoftTargetIconGameObject") == 0 and GetCVar("SoftTargetIconGameObject") == "1")
	end
	SetCVar("SoftTargetInteract", "3")
	Check("out of the fight it's written", GetCVar("SoftTargetInteract") == "3")
	-- Settings on Forever (simprobe run 1): any case, CVAR_UPDATE only on a
	-- change, and a setting the client doesn't list reads nil. With no
	-- settings list (another PC) the absent check can't be made: said so.
	local updates = 0
	local watch = CreateFrame("Frame")
	watch:RegisterEvent("CVAR_UPDATE")
	watch:SetScript("OnEvent", function() updates = updates + 1 end)
	SetCVar("nameplateShowFriendlyNPCs", "5") -- (a value no default has)
	SetCVar("nameplateShowFriendlyNPCs", "5")
	local forever = client == "forever"
	Check("CVAR_UPDATE: " .. (forever and "on a change only (rule forever.cvar.cvar-update-on-change)" or "every write"),
		updates == (forever and 1 or 2), updates)
	Check("setting names: " .. (forever and "any case (rule forever.cvar.names-any-case)" or "as written"),
		(GetCVar("nameplateshowfriendlynpcs") == "5") == forever, GetCVar("nameplateshowfriendlynpcs"))
	watch:UnregisterAllEvents()
	if bench.data.HasCVar("nameplateShowFriends") == nil then
		print("SKIP absent settings: no settings list for " .. client .. " on this PC")
	else
		Check("a setting not on " .. client .. " reads nil, takes nothing (rule forever.cvar.absent-names)",
			GetCVar("nameplateShowFriends") == nil and SetCVar("nameplateShowFriends", "1") == false)
	end
	-- Secrets: arithmetic and joining error, as in the game.
	local S = Bench.SECRET
	Check("a secret errors on arithmetic", not pcall(function() return S + 1 end))
	Check("a secret errors on joining", not pcall(function() return "x" .. S end))
	Check("issecretvalue there (clients with secret values)", issecretvalue ~= nil and issecretvalue(S) == true)
	-- The world from snapshots: "?" reads as a secret.
	bench:Apply({ 0, "s", "target", "exists", true })
	bench:Apply({ 0, "s", "target", "hp", "?" })
	Check("a snapshot's ? reads as a secret", issecretvalue(UnitHealth("target")) == true)
	-- A nameplate: its frame made before the event, gone after.
	bench:Apply({ 0, "e", "NAME_PLATE_UNIT_ADDED", "nameplate3" })
	local plate = C_NamePlate.GetNamePlateForUnit("nameplate3")
	Check("a plate's frame for its unit", plate ~= nil and UnitExists("nameplate3") and plate.UnitFrame ~= nil)
	bench:Apply({ 0, "e", "NAME_PLATE_UNIT_REMOVED", "nameplate3" })
	Check("a plate gone", C_NamePlate.GetNamePlateForUnit("nameplate3") == nil and not UnitExists("nameplate3"))
	Check("the report says what game data is missing", bench:Report():find("console settings: ", 1, true) ~= nil)
	do
		-- A plate up when the recording started (its facts at the start, no
		-- added event, only its removal): up from the start on the bench.
		local startBench = Bench.New({ client = client, fps = 20 })
		local upAt
		local step = startBench.Step
		startBench.Step = function(self, dt)
			step(self, dt)
			if not upAt and self.stream and C_NamePlate.GetNamePlateForUnit("nameplate4") then
				upAt = self.now - self.start
			end
		end
		startBench:Play({ header = {}, stream = {
			{ 0, "s", "nameplate4", "exists", true }, { 0, "s", "nameplate4", "canattack", true },
			{ 0, "s", "nameplate5", "exists", true }, { 0, "e", "NAME_PLATE_UNIT_ADDED", "nameplate5" },
			{ 2, "e", "NAME_PLATE_UNIT_REMOVED", "nameplate4" },
		} }, { settle = 0.1 })
		local added = 0
		for _, entry in ipairs(startBench.stream) do
			if entry[2] == "e" and entry[3] == "NAME_PLATE_UNIT_ADDED" then added = added + 1 end
		end
		-- The game's released plate frames Cinematic still held faded at the
		-- start: as many hidden plates faded on the bench, its keeper on them.
		local poolBench = Bench.New({ client = client, fps = 20 })
		poolBench:Play({ header = {}, stream = {
			{ 0, "s", "platePool", "faded", 3 }, { 0, "s", "platePool", "alphas", "0|0.35|1" },
			{ 1, "s", "player", "speed", 0 },
		} }, { settle = 0.1 })
		local keeper = poolBench.ns.platesKeeper
		-- (Let go at the keeper's first look: a unit frame with no unit is no
		-- plate's, Effects.lua's plateKeeper.Check, 2026-12-03. Before, it ran on them.)
		local function Held(list)
			local n = 0
			for _, plate in pairs(list or {}) do
				if plate.UnitFrame and plate.UnitFrame.cinematicAlpha then n = n + 1 end
			end
			return n
		end
		Check("the game's faded released plates: as many hidden plates faded on the bench (a 1 isn't faded), "
			.. "the plate keeper letting them go and asleep", poolBench.fadedPool == 2 and keeper and not keeper:IsShown()
			and Held(poolBench.fadedPoolPlates) == 0
			and #(poolBench.count.errors and (function() local n = {} for k in pairs(poolBench.count.errors) do
				if tostring(k):find("faded pool", 1, true) then n[#n + 1] = k end end return n end)() or {}) == 0,
			tostring(poolBench.fadedPool))
		-- Each stays held until a plate up takes it as recorded ("platePool"
		-- took, a moment after the add): q77f9's keeper ran on 58% of frames in
		-- game; held all minute it ran every frame (+73%), handed to the next
		-- plate up at once it barely ran (-89%).
		local reuseBench = Bench.New({ client = client, fps = 20 })
		local frame2
		local realFaded = reuseBench.FadedPool
		reuseBench.FadedPool = function(self, stream)
			local made = realFaded(self, stream)
			frame2 = self.fadedPoolPlates and self.fadedPoolPlates[2]
			return made
		end
		reuseBench:Play({ header = {}, stream = {
			{ 0, "s", "platePool", "faded", 2 }, { 0, "s", "platePool", "alphas", "0|0" },
			{ 1, "s", "nameplate1", "exists", true }, { 1, "e", "NAME_PLATE_UNIT_ADDED", "nameplate1" },
			{ 1.02, "s", "platePool", "took", "nameplate1:2" },
			{ 1.5, "s", "nameplate2", "exists", true }, { 1.5, "e", "NAME_PLATE_UNIT_ADDED", "nameplate2" },
			{ 2, "s", "player", "speed", 0 },
		} }, { settle = 0.1 })
		local left = reuseBench.fadedPoolPlates or {}
		local reuseKeeper = reuseBench.ns.platesKeeper
		Check("a plate up takes the faded frame the recording says (the 2nd); another plate up a new one, the "
			.. "1st let go, the keeper asleep", frame2 ~= nil and reuseBench.plates.nameplate1 == frame2
			and left[2] == nil and left[1] ~= nil and reuseBench.plates.nameplate2 ~= nil
			and reuseBench.plates.nameplate2 ~= left[1] and Held(left) == 0 and reuseKeeper
			and not reuseKeeper:IsShown(),
			("nameplate1 took it %s, 1st held %s"):format(tostring(frame2 ~= nil and reuseBench.plates.nameplate1 == frame2),
			tostring(left[1] ~= nil)))
		Check("a plate up at the recording's start: added after its start facts, up from the start; one added "
			.. "already not twice", upAt ~= nil and upAt < 0.2 and added == 2 and startBench.stream[3][3] == "NAME_PLATE_UNIT_ADDED",
			("%s, %d added"):format(tostring(upAt), added))
	end
	-- The engine map, on three frames of known behaviour: one changing every
	-- frame, one setting the same value every frame, one changing only after
	-- an event (its own frame loop otherwise idle).
	do
		local mapBench = Bench.New({ client = client, fps = 20 })
		mapBench.counting = true
		local busy = CreateFrame("Frame", "SimMapBusy", UIParent)
		local n = 0
		busy:SetScript("OnUpdate", function(f) n = n + 1 f:SetAlpha(n % 2) end)
		local same = CreateFrame("Frame", "SimMapSame", UIParent)
		same:SetScript("OnUpdate", function(f) f:SetAlpha(1) end)
		local fade = CreateFrame("Frame", "SimMapFade", UIParent)
		local tick = 0
		fade:SetScript("OnUpdate", function(f)
			tick = tick + 1
			local phase = tick % 50
			if phase < 5 then f:SetAlpha(phase / 5) end -- (a 5-frame fade every 50 frames)
		end)
		local woken = CreateFrame("Frame", "SimMapWoken", UIParent)
		local due = false
		local k = 0
		woken:SetScript("OnUpdate", function(f)
			if due then
				due = false
				k = k + 1
				f:SetAlpha(k % 2)
			end
		end)
		for step = 1, 200 do
			if step % 10 == 0 then
				mapBench:Fire("SIM_TEST_EVENT")
				due = true
			end
			mapBench:Step(0.05)
		end
		local lines = table.concat(mapBench:EngineMap(), "\n")
		local function Row(name) return lines:match("[^\n]*" .. name .. "[^\n]*") end
		Check("map: a frame changing every frame is kept on the frame loop",
			(Row("SimMapBusy") or ""):find("keep on the frame loop", 1, true) ~= nil, Row("SimMapBusy"))
		Check("map: a frame setting the same value every frame: changed something once only, the rest no-ops",
			(Row("SimMapSame") or ""):find("changed something once only", 1, true) ~= nil, Row("SimMapSame"))
		Check("map: a frame changing only after an event: off the frame loop, on that event",
			(Row("SimMapWoken") or ""):find("on SIM_TEST_EVENT", 1, true) ~= nil, Row("SimMapWoken"))
		Check("map: a frame fading in short streaks, idle between: frame loop only while changing",
			(Row("SimMapFade") or ""):find("frame loop only while changing %(changes in streaks of [45] frames") ~= nil,
			Row("SimMapFade"))
		fade:SetScript("OnUpdate", nil)
		busy:SetScript("OnUpdate", nil)
		same:SetScript("OnUpdate", nil)
		woken:SetScript("OnUpdate", nil)
	end
end

-- Cinematic through the scenarios.
local function Play(client, profile, scenario)
	local bench = Bench.New({ client = client, fps = 30 })
	bench:Play(scenario, { profile = profile })
	return bench
end
local function NoErrors(bench)
	local list = {}
	for e, n in pairs(bench.count.errors) do list[#list + 1] = n .. "x " .. e end
	for r in pairs(bench.count.stops) do list[#list + 1] = "STOP " .. r end
	return #list == 0, table.concat(list, "; ")
end
-- The tick's frame is named by the line that makes it; found, not hard-coded
-- (a fixed line number broke as soon as Core.lua grew).
local tickAt
do
	local n = 0
	for line in io.lines("Core.lua") do
		n = n + 1
		if line:find('^local ticker = CreateFrame%("Frame"%)') then tickAt = "Core.lua:" .. n break end
	end
end
Check("Core.lua's tick frame found", tickAt ~= nil, tickAt)
for _, client in ipairs({ "forever", "retail" }) do
	for _, profile in ipairs({ "Balanced", "Cinema", "Subtle" }) do
		print("== " .. client .. ", " .. profile)
		local idle = Play(client, profile, Synthetic.idle({ length = 6 }))
		Check("idle: no errors, no safety stop", NoErrors(idle))
		Check("idle: the update tick runs (Core.lua's OnUpdate)", (function()
			for name in pairs(idle.count.onupdate) do if tickAt and name:find(tickAt, 1, true) then return true end end
		end)() == true)
		local unnamed = 0
		for name in pairs(idle.count.onupdate) do if name:find("made at ?", 1, true) then unnamed = unnamed + 1 end end
		Check("idle: every loop named by who set it", unnamed == 0, unnamed)
		local city = Play(client, profile, Synthetic.city({ length = 8, plates = 12 }))
		Check("city: no errors, no safety stop", NoErrors(city))
		Check("city: plate events reached handlers", (city.count.events.NAME_PLATE_UNIT_ADDED or 0) > 0 and (function()
			for name in pairs(city.count.handlers) do if name:find("<- NAME_PLATE_UNIT_ADDED", 1, true) then return true end end
		end)() == true)
		Check("city: chat lines in the chat window", #city.chatFrames[1]._lines > 0, #city.chatFrames[1]._lines)
		local fight = Play(client, profile, Synthetic.fight({ length = 10 }))
		Check("fight: no errors, no safety stop", NoErrors(fight))
		local stays = fight.ns.StaysInCombat()
		local share = fight.count.cineFrames / fight.count.frames
		if profile ~= "Subtle" then
			Check("fight: CineMode kept through it (the profile stays in fights)", stays and share == 1, share)
		else
			Check("fight: CineMode not on through it (Subtle: triggers only)", not stays and share < 1, share)
		end
	end
end

-- No vararg function with a parameter named arg in the addon's files: this
-- Lua 5.1 (lupa, built with its old vararg compatibility) makes its own arg
-- in a function with ... and hides that parameter, the game's doesn't
-- (Frames.lua's buff icon walk errored on the bench only, 2026-12-01).
do
	local found = {}
	local list = io.popen('dir /s /b *.lua 2>nul')
	for path in list:lines() do
		local rel = path:gsub("\\", "/"):match("/Cinematic/(.*)$") or path
		if not rel:find("^Tools/") and not rel:find("^Libs/") and not rel:find("^%.") then
			local f = io.open(path, "r")
			if f then
				local n = 0
				for line in f:lines() do
					n = n + 1
					local params = line:match("function[^(]*%(([^)]*)%)")
					if params and params:find("%.%.%.") and (" " .. params .. ","):find("[%s(,]arg[%s,]") then
						found[#found + 1] = rel .. ":" .. n
					end
				end
				f:close()
			end
		end
	end
	list:close()
	Check("no vararg function takes a parameter named arg (the stand-in's Lua hides it)", #found == 0,
		table.concat(found, ", "))
end

-- A chat event's window lines, written just before it at the same time (the
-- game's window handles the event first), replayed after it.
print("== chat lines after their event")
do
	local bench = Bench.New({ client = "forever", fps = 10,
		frameMap = { ChatFrame1 = { kind = "ScrollingMessageFrame", name = "ChatFrame1", shown = "true",
			events = "CHAT_MSG_SAY" } } })
	local order = {}
	hooksecurefunc(bench.chatFrames[1], "AddMessage", function() order[#order + 1] = "line" end)
	ChatFrame_AddMessageEventFilter("CHAT_MSG_SAY", function() order[#order + 1] = "event" end)
	bench:Play({ header = { length = 0.3 }, stream = {
		{ 0.1, "h", "F:ChatFrame1:AddMessage", "xxxx" },
		{ 0.1, "e", "CHAT_MSG_SAY", "xx", "Player1" },
	} })
	Check("a chat event's window lines at its time go after it (the window adds them in its handler)",
		order[1] == "event" and order[2] == "line", table.concat(order, ","))
end

-- The engine map's new columns (2026-12-02): a frame's own reads per job, the
-- garbage Cinematic made per job (the bench's own bookkeeping and stand-in
-- answers left out), and a hook set off by the game's own call as a job of its
-- own ("hook <method> <file>:<line>", via "game call <method>").
print("== frame reads, garbage, hooks per job")
do
	local bench = Bench.New({ client = "forever", fps = 10,
		frameMap = { TestFrame = { kind = "Frame", name = "TestFrame", shown = "true", rect = "0,0,100,20" } } })
	local game = rawget(_G, "TestFrame")
	local hooked = 0
	hooksecurefunc(game, "SetPoint", function() hooked = hooked + 1 end)
	local loop = CreateFrame("Frame")
	loop:SetScript("OnUpdate", function()
		for _ = 1, 5 do game:GetPoint(1) end -- (frame reads)
		for _ = 1, 20 do game:SetAlpha(0.5) end -- (counted calls: the bench's own texts, not ours)
		local t = {}
		for i = 1, 1000 do t[i] = i end -- (ours: about 16 KB a run)
		bench.testKept = t
	end)
	local stream = {}
	for k = 1, 5 do stream[k] = { k * 0.1, "h", "F:TestFrame:SetPoint", "s:CENTER" } end
	bench:Play({ header = { length = 1 }, stream = stream }, { plain = true })
	local job, hookJob
	for name, j in pairs(bench.jobs) do
		if name:find("^frame: ") and j.frameReads > 0 then job = j end
		if name:find("^hook SetPoint simbench%.lua:") then hookJob = j end
	end
	local runs = job and job.runs or 0
	Check("a job's frame reads counted (5 a run)", job and job.frameReads == 5 * runs,
		job and ("%d reads in %d runs"):format(job.frameReads, runs))
	local perRun = job and runs > 0 and job.kb / runs or 0
	Check("a job's garbage counted, the bench's own left out (a 1000-number table a run: 8 to 40 KB)",
		perRun >= 8 and perRun <= 40, ("%.1f KB a run"):format(perRun))
	Check("a hook set off by the game's own call: a job of its own, via the game call",
		hookJob and hookJob.runs == 5 and (hookJob.via["game call SetPoint"] or 0) == 5 and hooked == 5,
		hookJob and ("%d runs, via %s; hooked %d"):format(hookJob.runs, next(hookJob.via) or "?", hooked) or "no hook job")
end

-- A fight that ended before the recording (header.sinceFight): played before
-- the counting starts, that long before it.
print("== a fight before the recording")
do
	local bench = Bench.New({ client = "forever", fps = 10 })
	local endedAt, startedAt
	local f = CreateFrame("Frame")
	f:RegisterEvent("PLAYER_REGEN_ENABLED")
	f:RegisterEvent("PLAYER_REGEN_DISABLED")
	f:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_REGEN_ENABLED" then endedAt = bench.now else startedAt = bench.now end
	end)
	bench:Play({ header = { length = 1, sinceFight = "5.0" }, stream = {} })
	f:UnregisterAllEvents()
	Check("the fight played before the minute, ended sinceFight before the counting",
		startedAt ~= nil and endedAt ~= nil and math.abs((bench.start - endedAt) - 5) < 0.3
		and InCombatLockdown() == false, endedAt and (bench.start - endedAt))
end

-- The game's own frames and calls (Tools/sim-plan.md part 6): stand-ins from
-- a frame map, hooks for real, the game's calls replayed as the game's.
print("== the game's frames")
do
	local bench = Bench.New({ client = "forever", fps = 10, frameMap = {
		PlayerFrame = { kind = "Button", name = "PlayerFrame", shown = "true", alpha = "1.0", scale = "0.8",
			rect = "100.0,500.0,200.0,80.0", mouse = "true", onUpdate = "true", events = "UNIT_HEALTH:player", unit = "player",
			keys = "healthbar=PlayerFrame.healthbar|manabar=PlayerFrame.Content.ManaBar|portrait=PlayerFrame.Content.Portrait" },
		["PlayerFrame.healthbar"] = { kind = "StatusBar", parent = "PlayerFrame", shown = "true", rect = "150.0,520.0,100.0,10.0" },
		["PlayerFrame.Content"] = { kind = "Frame", parent = "PlayerFrame", shown = "true" },
		["PlayerFrame.Content.ManaBar"] = { kind = "StatusBar", parent = "PlayerFrame.Content", shown = "true",
			color = "0.000,0.000,1.000,1.000", value = "?", range = "0.0,100.0" },
		["PlayerFrame.Content.Portrait"] = { kind = "Texture", parent = "PlayerFrame.Content", shown = "true" },
		TargetFrame = { kind = "Button", name = "TargetFrame", shown = "false", rect = "400.0,500.0,200.0,80.0" },
		-- (The screen's own frame in a map: kept, never its own parent.)
		UIParent = { kind = "Frame", name = "UIParent", shown = "true" },
	} })
	Check("a bar's color, value and range from the map (a secret value as one), kept as set",
		(function()
			local bar = rawget(_G, "PlayerFrame").manabar
			local r, g, b = bar:GetStatusBarColor()
			local low, high = bar:GetMinMaxValues()
			local first = r == 0 and g == 0 and b == 1 and low == 0 and high == 100 and bar:GetValue() == Bench.SECRET
			bar:SetStatusBarColor(0.2, 0.3, 0.4)
			local r2 = bar:GetStatusBarColor()
			return first and r2 == 0.2
		end)())
	-- A nameplate from the recording's template: its parts, keys, events for its own token.
	bench.opts.plateMap = {
		["."] = { kind = "Frame", keys = "UnitFrame=UnitFrame" },
		UnitFrame = { kind = "Button", parent = ".", events = "UNIT_HEALTH:nameplate1",
			keys = "healthBar=UnitFrame.HealthBarsContainer.healthBar|name=UnitFrame.name" },
		["UnitFrame.HealthBarsContainer"] = { kind = "Frame", parent = "UnitFrame" },
		["UnitFrame.HealthBarsContainer.healthBar"] = { kind = "StatusBar", parent = "UnitFrame.HealthBarsContainer",
			color = "1.000,0.000,0.000,1.000" },
		["UnitFrame.name"] = { kind = "FontString", parent = "UnitFrame" },
	}
	bench:PlateAdded("nameplate3")
	local plate = bench.plates.nameplate3
	local uf = plate and plate.UnitFrame
	Check("a nameplate built from the template: its health bar and name by their fields, colored, its token's events",
		uf ~= nil and uf.unit == "nameplate3" and uf.healthBar ~= nil and uf.healthBar:GetObjectType() == "StatusBar"
		and select(1, uf.healthBar:GetStatusBarColor()) == 1 and uf.name ~= nil and uf.name:GetObjectType() == "FontString"
		and uf:IsEventRegistered("UNIT_HEALTH") ~= false, uf and uf.healthBar and uf.healthBar:GetObjectType())
	-- (Your target's plate by "target", as the game's: the plate showing its GUID.)
	bench.state.units.nameplate3.guid = "Creature-0-1-0-1-77-1"
	bench.state.units.target = { exists = true, guid = "Creature-0-1-0-1-77-1" }
	Check("your target's plate found by \"target\" (the plate with its GUID)",
		C_NamePlate.GetNamePlateForUnit("target") == plate and C_NamePlate.GetNamePlateForUnit("focus") == nil)
	-- (How the unit stands to you: a hostile mob from its reaction and GUID,
	-- either order of UnitReaction; the recording's own read wins.)
	local u3 = bench.state.units.nameplate3
	u3.reaction = 2
	Check("a hostile mob: not friend, attackable, enemy, not player-controlled, reaction either way round",
		UnitIsFriend("player", "nameplate3") == false and UnitCanAttack("player", "nameplate3") == true
		and UnitIsEnemy("player", "nameplate3") == true and UnitPlayerControlled("nameplate3") == false
		and UnitReaction("nameplate3", "player") == 2 and UnitReaction("player", "nameplate3") == 2
		and UnitClassification("nameplate3") == "normal")
	u3.friend, u3.controlled = true, true
	Check("the recording's own reads win (friend, controlled)", UnitIsFriend("player", "nameplate3") == true
		and UnitPlayerControlled("nameplate3") == true)
	u3.friend, u3.controlled, u3.reaction = nil, nil, nil
	bench.state.units.target = nil
	bench:PlateRemoved("nameplate3")
	bench.opts.plateMap = nil
	Check("an event's table argument reaches handlers as a copy, its \"?\" secret again", (function()
		local got
		local f = CreateFrame("Frame")
		f:RegisterEvent("UNIT_AURA")
		f:SetScript("OnEvent", function(_, _, _, info) got = info end)
		local info = { isFullUpdate = false, addedAuras = { { spellId = 1459, name = "?" } } }
		bench:Apply({ 0, "e", "UNIT_AURA", "player", info })
		f:UnregisterAllEvents()
		return type(got) == "table" and got ~= info and got.isFullUpdate == false
			and got.addedAuras[1].spellId == 1459 and got.addedAuras[1].name == Bench.SECRET
	end)())
	Check("a modifier key down and up by the recording's MODIFIER_STATE_CHANGED", (function()
		bench:Apply({ 0, "e", "MODIFIER_STATE_CHANGED", "LALT", 1 })
		local down = IsModifierKeyDown() == true and IsAltKeyDown() == true and IsShiftKeyDown() == false
		bench:Apply({ 0, "e", "MODIFIER_STATE_CHANGED", "LALT", 0 })
		return down and IsModifierKeyDown() == false
	end)())
	Check("chat windows as the recording's header has them (GetChatWindowInfo), a chat frame's ID its number",
		(function()
			bench.scenario = { header = { chatWindows = "1=General,1,1|4=cinematic,0,1" } }
			local name, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(4)
			local none = GetChatWindowInfo(3)
			local frame = CreateFrame("Frame")
			frame:SetID(4)
			bench.scenario = nil
			return name == "cinematic" and shown == false and docked == true and none == nil and frame:GetID() == 4
		end)())
	Check("a message frame keeps its fade and visible time", (function()
		local frame = CreateFrame("ScrollingMessageFrame")
		frame:SetFadeDuration(0.4)
		frame:SetTimeVisible(6)
		return frame:GetFadeDuration() == 0.4 and frame:GetTimeVisible() == 6
	end)())
	Check("the chat bubbles' font object gives a file and a size", (function()
		local file, size = ChatBubbleFont:GetFont()
		return type(file) == "string" and type(size) == "number"
	end)())
	Check("Edit Mode reads closed (the stub's table read as open: nothing faded)",
		bench.ns.EditModeActive and bench.ns.EditModeActive() == false)
	Check("UIParent in the map: not its own parent", UIParent:GetParent() ~= UIParent)
	-- (Both hooks set the first time a look of ours is on, since 2026-12-03: one picked, then put back.)
	do
		local db = bench.ns.db
		local general, unit, raid = db.styleGeneral, db.ufStyle, db.rfStyle
		local function Looks(on)
			db.styleGeneral, db.ufStyle, db.rfStyle = on or general, on or unit, on or raid
			db.ufTexture, db.rfTexture = on and "flat" or nil, on and "flat" or nil
			bench.ns.BumpSettings()
			bench.ns.RefreshUnitStyle()
			bench.ns.RefreshRaidStyle()
		end
		Looks(true)
		Looks(nil)
	end
	Check("the game's hooked globals are functions before Cinematic loads (its portrait hook set)",
		-- (Made by the first bench in this run: globals stay for the later ones.)
		type(rawget(_G, "UnitFramePortrait_Update")) == "function" and bench.gameFunctions ~= nil
		and bench.hooks[_G] ~= nil and bench.hooks[_G].UnitFramePortrait_Update ~= nil
		and #bench.hooks[_G].UnitFramePortrait_Update.posts >= 1, #(bench.gameFunctions or {}))
	Check("the ones hooked through a list too (RaidStyle's raid frame dress)",
		bench.hooks[_G].CompactUnitFrame_UpdateHealthColor ~= nil
		and #bench.hooks[_G].CompactUnitFrame_UpdateHealthColor.posts >= 1)
	local player = rawget(_G, "PlayerFrame")
	Check("a named game frame is a global, a parent key on its parent", type(player) == "table"
		and player.healthbar ~= nil and player.healthbar:GetParent() == player and player:GetObjectType() == "Button")
	Check("a unit frame's unit from the map", rawget(_G, "PlayerFrame").unit == "player")
	Check("its shortcut fields set as the game's: a deeper bar, a portrait texture (a region of its parent)",
		player.manabar == player.Content.ManaBar and player.manabar:GetObjectType() == "StatusBar"
		and player.portrait ~= nil and player.portrait:GetObjectType() == "Texture"
		and player.portrait:GetParent() == player.Content, player.portrait and player.portrait:GetObjectType())
	Check("its place, scale, shown state from the map", player:GetLeft() == 100 and player:GetTop() == 580
		and player:GetEffectiveScale() == 0.8 and TargetFrame:IsShown() == false and player:IsMouseEnabled() == true)
	-- (The cursor in screen units: 160,440 is 200,550 in the frame's at scale 0.8.)
	bench.state.cursor = { 160, 440 }
	Check("the mouse over it by its rect and scale", player:IsMouseOver() == true and TargetFrame:IsMouseOver() == false)
	Check("an offset widens its rect", player:IsMouseOver(0, 0, 0, 0) == true and (function()
		bench.state.cursor = { 70, 440 } -- (87.5 in the frame's units: left of 100)
		return player:IsMouseOver() == false and player:IsMouseOver(0, 0, -20, 0) == true
	end)())
	-- Hooks run after the call, on the game's call too; the game's original
	-- isn't counted as a call of Cinematic's.
	local got = {}
	hooksecurefunc(player.healthbar, "SetValue", function(_, v) got[#got + 1] = "bar " .. tostring(v) end)
	hooksecurefunc("UnitFramePortrait_Update", function(f) got[#got + 1] = "portrait " .. tostring(f == TargetFrame) end)
	hooksecurefunc(TargetFrame, "Show", function() got[#got + 1] = "shown" end)
	bench.counting = true
	local callsBefore = bench.count.calls.SetAlpha or 0
	bench:Apply({ 0, "h", "F:PlayerFrame.healthbar:SetValue", 42 })
	bench:Apply({ 0, "h", "UnitFramePortrait_Update", "F:TargetFrame" })
	bench:Apply({ 0, "s", "frame:TargetFrame", "shown", true })
	bench:Apply({ 0, "h", "F:PlayerFrame:SetAlpha", 0.4 })
	Check("the game's calls run Cinematic's hooks, with frame arguments as the stand-ins",
		table.concat(got, ",") == "bar 42,portrait true,shown", table.concat(got, ","))
	Check("the game's calls change the stand-ins (shown, value, alpha)", TargetFrame:IsShown() and
		player.healthbar:GetValue() == 42 and player:GetAlpha() == 0.4)
	Check("the game's own calls aren't counted as Cinematic's", (bench.count.calls.SetAlpha or 0) == callsBefore
		and bench.count.gameCalls["F:PlayerFrame:SetAlpha"] == 1)
	-- A call whose caller wasn't said ("u"): replayed as the game's, counted apart.
	bench:Apply({ 0, "u", "F:PlayerFrame.healthbar:SetValue", 17 })
	Check("a caller-not-said call replayed as the game's (hooks run), counted apart",
		got[#got] == "bar 17" and player.healthbar:GetValue() == 17
		and bench.count.gameCallsUnsure["F:PlayerFrame.healthbar:SetValue"] == 1, got[#got])
	-- What the mouse is over: none, the world, a game frame.
	bench:Apply({ 0, "s", "cursor", "focus", "PlayerFrame" })
	local focus = GetMouseFoci()[1]
	bench:Apply({ 0, "s", "cursor", "focus", "world" })
	local world = GetMouseFocus()
	bench:Apply({ 0, "s", "cursor", "focus", "none" })
	Check("the mouse focus: a game frame, the world, nothing", focus == player and world == WorldFrame
		and GetMouseFocus() == nil)
	-- Its registered events reach a hook on its OnEvent; its OnUpdate runs
	-- only what Cinematic hooked onto it.
	local events, updates = 0, 0
	player:HookScript("OnEvent", function() events = events + 1 end)
	bench:Fire("UNIT_HEALTH", "player")
	bench:Fire("UNIT_HEALTH", "target")
	player:HookScript("OnUpdate", function() updates = updates + 1 end)
	bench:Step(0.1)
	Check("its events (unit filter kept) and OnUpdate reach Cinematic's hooks", events == 1 and updates == 1,
		events .. " events, " .. updates .. " updates")
	-- Chat filters: run by each window registered for the event.
	local filtered, added = 0, {}
	ChatFrame_AddMessageEventFilter("CHAT_MSG_SAY", function() filtered = filtered + 1 end)
	local window = bench.chatFrames and bench.chatFrames[1]
	if window then hooksecurefunc(window, "AddMessage", function(_, text) added[#added + 1] = text end) end
	bench:Apply({ 0, "e", "CHAT_MSG_SAY", "hi", "Player1" })
	Check("a chat filter runs for the event (no map of the windows: the first window)", filtered == 1, filtered)
	Check("the kept message added to the window as the game's call (hooks on AddMessage run)",
		added[#added] == "hi", table.concat(added, ","))
	-- (With the game's own lines recorded: those replayed, none made from the event.)
	bench.chatLinesRecorded = true
	local before = #added
	bench:Apply({ 0, "e", "CHAT_MSG_SAY", "again", "Player1" })
	Check("with the game's lines recorded, a chat event adds none of its own", #added == before, #added - before)
	bench.chatLinesRecorded = false
end

-- Garbage and time as the game's would count them (2026-12-02): the bench's
-- own bookkeeping, the stand-in's answers and its hooks' plumbing aren't
-- Cinematic's; a table the game hands back new each call is; Cinematic's own
-- collectgarbage("count") sees its garbage alone; the quest log, auras and a
-- unit's cursor answered from the recording.
print("== garbage and time as the game counts them; quest log, auras, cursors")
do
	local bench = Bench.New({ client = "forever", fps = 10,
		frameMap = { TestFrame2 = { kind = "Frame", name = "TestFrame2", shown = "true", rect = "0,0,100,20" } } })
	local game = rawget(_G, "TestFrame2")
	hooksecurefunc(game, "SetPoint", function() end)
	local measured = {}
	local kept = {} -- (what each loop made, held so it's garbage the loop made, not freed)
	bench.testHeld = kept
	local loops = {}
	local function Loop(name, fn)
		local f = CreateFrame("Frame", name, UIParent)
		f:SetScript("OnUpdate", fn)
		loops[#loops + 1] = f
	end
	Loop("SimEmptyLoop", function() end)
	-- (Its own count around the bench's counted calls and a hooked call: none of it Cinematic's.)
	Loop("SimOwnCount", function()
		local a = collectgarbage("count")
		for i = 1, 20 do game:SetAlpha(i / 20) end
		game:SetPoint("CENTER")
		measured.calls = collectgarbage("count") - a
		a = collectgarbage("count")
		local t = {}
		for i = 1, 1000 do t[i] = i end
		kept[1] = t
		measured.table = collectgarbage("count") - a
	end)
	Loop("SimHookedCall", function() game:SetPoint("CENTER") end)
	Loop("SimPlateList", function() kept[2] = C_NamePlate.GetNamePlates() end)
	Loop("SimCVarRead", function() kept[3] = GetCVar("nameplateShowFriends") end)
	Loop("SimPart", function() bench.ns.ProfileAdd("Sim part", 0, 5) end)
	Loop("SimBusy", function()
		local x = 0
		for i = 1, 300000 do x = x + i end
		kept[4] = x
	end)
	bench:PlateAdded("nameplate1")
	bench:PlateAdded("nameplate2")
	bench:Play({ header = { length = 2 }, stream = {} })
	for _, f in ipairs(loops) do f:SetScript("OnUpdate", nil) end
	local function Row(name)
		for jobName, job in pairs(bench.jobs) do
			if jobName:find(name, 1, true) and jobName:find("^frame: ") then return job end
		end
	end
	local function PerRun(name)
		local job = Row(name)
		return job and job.runs > 0 and job.kbAll / job.runs or -1
	end
	Check("an every-frame loop making nothing: no garbage (the bench's own job record grew 0.156 KB a run)",
		PerRun("SimEmptyLoop") >= 0 and PerRun("SimEmptyLoop") < 0.01, ("%.3f KB a run"):format(PerRun("SimEmptyLoop")))
	Check("Cinematic's collectgarbage(\"count\") leaves out the bench's counting and the hook's plumbing",
		measured.calls ~= nil and measured.calls < 0.05 and measured.table >= 8,
		("%.3f KB around the calls, %.1f around its table"):format(measured.calls or -1, measured.table or -1))
	Check("a hooked method called by Cinematic: the hook's list of answers isn't Cinematic's garbage",
		PerRun("SimHookedCall") >= 0 and PerRun("SimHookedCall") < 0.05, ("%.3f KB a run"):format(PerRun("SimHookedCall")))
	Check("a list the game makes new each call (GetNamePlates) counts as the caller's garbage; a setting's read doesn't",
		PerRun("SimPlateList") > 0.02 and PerRun("SimCVarRead") >= 0 and PerRun("SimCVarRead") < 0.01,
		("%.3f, %.3f KB a run"):format(PerRun("SimPlateList"), PerRun("SimCVarRead")))
	local part = bench.jobs["Sim part"]
	Check("a part the code weighs itself (ns.ProfileAdd's KB) is its row's, not added twice to the total",
		part and part.codeKb and math.abs(part.kb / part.runs - 5) < 1e-6 and (function()
			local lines = table.concat(bench:EngineMap(), "\n")
			return lines:find("garbage: ", 1, true) ~= nil
		end)(), part and part.kb)
	local busy, empty = Row("SimBusy"), Row("SimEmptyLoop")
	Check("time per job: a busy loop takes more of the bench's time than an empty one",
		busy and empty and busy.cpuAll > empty.cpuAll * 10 and busy.cpuAll > 0, busy and ("%.4f s against %.4f"):format(
		busy.cpuAll, empty and empty.cpuAll or -1))
	local rows = bench:JobRows()
	Check("rows by garbage, each with KB a call, calls a frame and a time share",
		#rows > 0 and rows[1].kbs >= rows[#rows].kbs and rows[1].kbCall ~= nil and rows[1].perFrame ~= nil
		and rows[1].share ~= nil)
	Check("the report lists garbage and time by job", bench:Report():find("-- garbage and time by job", 1, true) ~= nil)
	bench:PlateRemoved("nameplate1")
	bench:PlateRemoved("nameplate2")
	-- The quest log and auras from the recording.
	bench.scenario = {
		questLog = {
			{ title = "Wetlands", isHeader = true },
			{ title = "Wolves", questID = 101, isHeader = false, isComplete = false, watchType = 0,
				objectives = { { text = "Wolves slain: 1/5", finished = false, numFulfilled = 1, numRequired = 5 } } },
			{ title = "Bears", questID = 102, isHeader = false, isComplete = true },
		},
		auras = { player = {
			{ name = "Mark of the Wild", spellId = 1126, isHelpful = true, isHarmful = false, expiresIn = 100,
				sourceUnit = "player", auraInstanceID = 7 },
			{ name = "Weakened Soul", spellId = 6788, isHelpful = false, isHarmful = true, auraInstanceID = 8 },
		} },
	}
	bench.start = 1000
	local entries, quests = C_QuestLog.GetNumQuestLogEntries()
	local info = C_QuestLog.GetInfo(2)
	Check("the quest log: its entries, a quest's info (a new table each call), its watch and objectives",
		entries == 3 and quests == 2 and info and info.title == "Wolves" and info.questLogIndex == 2
		and C_QuestLog.GetInfo(2) ~= info and C_QuestLog.GetNumQuestWatches() == 1 and C_QuestLog.GetQuestWatchType(101) == 0
		and C_QuestLog.GetQuestWatchType(102) == nil and C_QuestLog.GetLogIndexForQuestID(102) == 3
		and C_QuestLog.GetQuestObjectives(101)[1].text == "Wolves slain: 1/5" and C_QuestLog.IsComplete(102) == true
		and C_QuestLog.GetInfo(9) == nil, ("%s entries, %s quests"):format(tostring(entries), tostring(quests)))
	-- (A quest's progress as the recording writes it: its counts move on.)
	bench:Apply({ 0, "s", "quest:101", "objectives", 3 })
	local moved = C_QuestLog.GetQuestObjectives(101)[1]
	bench:Apply({ 0, "s", "quest:101", "objectives", "5" })
	local done = C_QuestLog.GetQuestObjectives(101)[1]
	Check("a quest's progress from the recording (\"quest:<id>\" objectives): its count moves on, finished at its need",
		moved.numFulfilled == 3 and moved.finished == false and done.numFulfilled == 5 and done.finished == true,
		("%s/%s"):format(tostring(moved.numFulfilled), tostring(done.numFulfilled)))
	bench.state.units["quest:101"] = nil
	local aura = C_UnitAuras.GetAuraDataByIndex("player", 1, "HELPFUL")
	local name, _, _, _, _, ends = AuraUtil.FindAuraByName("Mark of the Wild", "player")
	local seen = 0
	AuraUtil.ForEachAura("player", "HARMFUL", nil, function(data) seen = seen + (data.spellId == 6788 and 1 or 0) end, true)
	Check("auras: by index and filter, by name, by spell, each loop's data; end time on the bench's clock",
		aura and aura.name == "Mark of the Wild" and aura.expirationTime == 1100
		and C_UnitAuras.GetAuraDataByIndex("player", 2, "HELPFUL") == nil
		and C_UnitAuras.GetAuraDataByIndex("player", 1, "HARMFUL").spellId == 6788 and name == "Mark of the Wild"
		and ends == 1100 and C_UnitAuras.GetPlayerAuraBySpellID(1126) ~= nil and UnitBuff("player", 1) == "Mark of the Wild"
		and seen == 1 and C_UnitAuras.GetAuraDataByIndex("target", 1) == nil, aura and aura.expirationTime)
	-- The map: your place, a world position from the three corners, its quests,
	-- each position a new Vector2D as the game's (the caller's garbage).
	bench.scenario = { mapFacts = { mapID = 1437, x = 0.5, y = 0.25, continentID = 0, viewRadius = 150,
		world00 = { 1000, 2000 }, world10 = { 1000, 1000 }, world01 = { 0, 2000 },
		questsOnMap = { { questID = 101, x = 0.4, y = 0.3 } },
		tracking = { { name = "Find Herbs", active = true }, { name = "Low Level Quests", active = false } } } }
	local first = C_Minimap.GetTrackingInfo(1)
	Check("the minimap's tracking menu as recorded, each entry a new table",
		C_Minimap.GetNumTrackingTypes() == 2 and first and first.name == "Find Herbs" and first ~= C_Minimap.GetTrackingInfo(1)
		and C_Minimap.GetTrackingInfo(3) == nil)
	local pos = C_Map.GetPlayerMapPosition(C_Map.GetBestMapForUnit("player"), "player")
	local continent, world = C_Map.GetWorldPosFromMapPos(1437, pos)
	local onMap = C_QuestLog.GetQuestsOnMap(1437)
	Check("the map: your place, a world position worked out from the corners, its quests, the view radius",
		pos and pos.x == 0.5 and pos.y == 0.25 and type(pos.GetXY) == "function" and continent == 0 and world
		and world.x == 750 and world.y == 1500 and #onMap == 1 and onMap[1].questID == 101
		and C_QuestLog.GetQuestsOnMap(1438)[1] == nil and C_Minimap.GetViewRadius() == 150
		and C_Map.GetBestMapForUnit("target") == nil, world and ("%s,%s"):format(world.x, world.y))
	do
		-- (Nothing collected while it's measured: a collection in between read -14 KB.)
		collectgarbage("collect")
		collectgarbage("stop")
		local before = collectgarbage("count")
		local v = CreateVector2D(1, 2)
		local made = collectgarbage("count") - before
		collectgarbage("restart")
		Check("a Vector2D made as the game's (its 16 methods copied in): about 2.5 KB", made > 1 and made < 4 and v.x == 1,
			("%.2f KB"):format(made))
	end
	bench.scenario = nil
	Check("no map recorded: no map, no tracking menu", C_Map.GetBestMapForUnit("player") == nil
		and C_Minimap.GetViewRadius() == nil and C_Minimap.GetNumTrackingTypes() == 0)
	bench.state.units.nameplate5 = { exists = true, cursorAtlas = "Cursor Crosshair_Quest_64" }
	bench.state.units.nameplate6 = { exists = true }
	local probe = CreateFrame("Frame"):CreateTexture()
	local has = SetUnitCursorTexture(probe, "nameplate5")
	local atlas = probe:GetAtlas()
	probe:SetTexture(nil)
	local none = SetUnitCursorTexture(probe, "nameplate6")
	Check("a unit's cursor as recorded put on the texture (the quest giver look); none, none",
		has == true and atlas == "Cursor Crosshair_Quest_64" and none == false and probe:GetAtlas() == nil
		and probe:GetTexture() == nil, tostring(atlas))
	bench.scenario = nil
end

-- The Cooldown Manager's icons from the frame map (their cooldown ID, info and
-- spell, as the game's icon methods give them) and their spells' answers from
-- the recording, a new table each call where the game makes one.
print("== Cooldown Manager icons and their spells")
do
	local bench = Bench.New({ client = "forever", fps = 10, frameMap = {
		EssentialCooldownViewer = { kind = "Frame", name = "EssentialCooldownViewer", shown = "true", root = "true" },
		["EssentialCooldownViewer.abc123456789"] = { kind = "Frame", parent = "EssentialCooldownViewer", shown = "true",
			cooldownID = 77, spellID = 8921, cooldownInfo = { spellID = 8921, overrideSpellID = 8921, charges = false },
			icon_auraInstanceID = 12, icon_layoutIndex = 1, auraDataCached = { applications = 2 },
			activeIn = "EssentialCooldownViewer" },
		["EssentialCooldownViewer.abc123456789.Cooldown"] = { kind = "Cooldown",
			parent = "EssentialCooldownViewer.abc123456789", shown = "true" },
	} })
	local viewer = rawget(_G, "EssentialCooldownViewer")
	local icon = viewer and select(1, viewer:GetChildren())
	Check("an icon under its bar, with its cooldown ID, info and spell as the game's methods give them",
		icon and icon.cooldownID == 77 and icon:GetCooldownID() == 77 and icon:GetSpellID() == 8921
		and icon:GetCooldownInfo().overrideSpellID == 8921 and select(1, icon:GetChildren()):GetObjectType() == "Cooldown"
		and icon.auraInstanceID == 12 and icon.layoutIndex == 1 and icon.auraDataCached.applications == 2)
	Check("an icon has the game's RefreshData (hookable for the flash on ready, as the game's)",
		icon and type(icon.RefreshData) == "function")
	do
		-- (The game's refresh as recorded: the icon's cooldown, then the call.)
		local path = "frame:EssentialCooldownViewer.abc123456789"
		bench.now = 100
		bench:Apply({ 1, "s", path, "icon_isOnActualCooldown", true })
		bench:Apply({ 1, "s", path, "icon_cooldownStartIn", -2 })
		bench:Apply({ 1, "s", path, "icon_cooldownDuration", 8 })
		local real, start, length = icon and icon.isOnActualCooldown, icon and icon.cooldownStartTime,
			icon and icon.cooldownDuration
		bench:Apply({ 1, "s", path, "icon_cooldownStartIn", "?" })
		Check("an icon's recorded refresh puts its cooldown on it, its start on the bench's clock; a secret one as one",
			real == true and start == 98 and length == 8 and icon.cooldownStartTime ~= nil
			and type(icon.cooldownStartTime) ~= "number", tostring(start))
	end
	Check("its bar's pool lists its active icons (itemFramePool:EnumerateActive)", (function()
		local n, found = 0, nil
		for item in viewer.itemFramePool:EnumerateActive() do n, found = n + 1, item end
		return n == 1 and found == icon
	end)())
	do
		-- (The game's secure pool proxy: 0.75 KB a walk of four bars, q28c9.)
		local before = collectgarbage("count")
		for _ in viewer.itemFramePool:EnumerateActive() do end
		local made = collectgarbage("count") - before
		Check("a walk of a bar's pool costs its caller about the game's (0.1 to 0.4 KB)", made > 0.1 and made < 0.4,
			("%.3f KB"):format(made))
	end
	bench.scenario = { spells = { [8921] = { name = "Moonfire", baseCooldown = 6000, usable = true, noPower = false,
		cooldown = { startIn = -2, duration = 6, isEnabled = true }, costs = { { type = 0, cost = 30 } } } } }
	bench.start = 500
	local cd = C_Spell.GetSpellCooldown(8921)
	local info = C_CooldownViewer.GetCooldownViewerCooldownInfo(77)
	local usable, noPower = C_Spell.IsSpellUsable(8921)
	Check("its spell's cooldown on the bench's clock, costs, usable, name, base cooldown; its info by cooldown ID; "
		.. "new tables each call; another spell nothing",
		cd and cd.startTime == 498 and cd.duration == 6 and cd ~= C_Spell.GetSpellCooldown(8921)
		and C_Spell.GetSpellPowerCost(8921)[1].cost == 30 and usable == true and noPower == false
		and C_Spell.GetSpellName(8921) == "Moonfire" and info and info.spellID == 8921
		and info ~= C_CooldownViewer.GetCooldownViewerCooldownInfo(77)
		and C_Spell.GetSpellCooldown(1) == nil and C_CooldownViewer.GetCooldownViewerCooldownInfo(78) == nil
		-- (GetSpellBaseCooldown only where the client's docs have it: not Forever's.)
		and (bench.data.HasFunction("GetSpellBaseCooldown") == false or GetSpellBaseCooldown(8921) == 6000),
		("start %s, cost %s, usable %s %s, name %s, info %s, base %s"):format(tostring(cd and cd.startTime),
			tostring((C_Spell.GetSpellPowerCost(8921) or {})[1] and C_Spell.GetSpellPowerCost(8921)[1].cost),
			tostring(usable), tostring(noPower), tostring(C_Spell.GetSpellName(8921)), tostring(info and info.spellID),
			type(GetSpellBaseCooldown)))
	do
		-- Your spellbook and bars, their ranges, and a unit's range answers as
		-- recorded: Cinematic's range rings find the spell and answer from them.
		bench.scenario = { spells = {
			[5176] = { name = "Wrath", book = 1, slots = "1,13", minRange = 0, maxRange = 30, harmful = true, helpful = false },
			[774] = { name = "Rejuvenation", book = 2, minRange = 0, maxRange = 40, harmful = false, helpful = true },
		} }
		bench.state.units.nameplate7 = { exists = true, canattack = true, reaction = 2, inRange = "774:?|5176:1",
			interact2 = false, interact4 = true }
		bench.state.units.nameplate8 = { exists = true, canattack = true, reaction = 2, inRange = "774:?|5176:0" }
		local kind, id = GetActionInfo(13)
		local line = C_SpellBook and C_SpellBook.GetSpellBookSkillLineInfo and C_SpellBook.GetSpellBookSkillLineInfo(1)
		local item = C_SpellBook and C_SpellBook.GetSpellBookItemInfo and C_SpellBook.GetSpellBookItemInfo(2)
		local hasBook = bench.data.HasFunction("C_SpellBook.GetNumSpellBookSkillLines") ~= false
		Check("your bars' spells by slot, your spellbook in its order (where the client has one), a spell's ranges "
			.. "and kind, a unit's range answers and interact distances; can't say for a spell not recorded",
			kind == "spell" and id == 5176 and GetActionInfo(2) == nil
			and (not hasBook or (line and line.numSpellBookItems == 2 and item and item.spellID == 774))
			and C_Spell.GetSpellInfo(5176).maxRange == 30 and C_Spell.IsSpellHarmful(5176) == true
			and C_Spell.IsSpellHelpful(774) == true and C_Spell.IsSpellInRange(5176, "nameplate7") == true
			and C_Spell.IsSpellInRange(5176, "nameplate8") == false and C_Spell.IsSpellInRange(774, "nameplate7") == nil
			and CheckInteractDistance("nameplate7", 4) == true and CheckInteractDistance("nameplate8", 4) == nil,
			("%s %s, book %s"):format(tostring(kind), tostring(id), tostring(line and line.numSpellBookItems)))
		local ns = bench.ns
		local wasFight = bench.state.player.combat
		bench.state.player.combat = true
		local near, far = ns.UnitWithinYards and ns.UnitWithinYards("nameplate7", 30),
			ns.UnitWithinYards and ns.UnitWithinYards("nameplate8", 30)
		bench.state.player.combat = wasFight
		Check("Cinematic's 30 yd ring finds your spell and answers from the recorded range (in a fight)",
			near == true and far == false, ("%s %s"):format(tostring(near), tostring(far)))
		-- The game's range checks per spell, where the client has them (Forever):
		-- a real function (RangeHint reads it with rawget), or RangeHint polled
		-- every frame on the bench (RangeHint.lua:1113 73/s on q77f9, 0 in game).
		local hasChecks = bench.data.HasFunction("C_Spell.EnableSpellRangeCheck") ~= false
		local enable = rawget(C_Spell, "EnableSpellRangeCheck")
		if enable then enable(5176, true) end
		Check("the game's range checks switched on per spell, where the client has them (RangeHint's event mode)",
			not hasChecks or (type(enable) == "function" and bench.rangeChecks and bench.rangeChecks[5176] == true),
			("has %s, %s"):format(tostring(hasChecks), type(enable)))
		bench.state.units.nameplate7, bench.state.units.nameplate8 = nil, nil
	end
	local walked = {}
	-- (The bar among Cinematic's frames, as its scan puts it with the Cooldown Manager page on.)
	table.insert(bench.ns.managed, { name = "EssentialCooldownViewer", frame = viewer, group = "cooldowns" })
	bench.ns.EachCooldownIcon(function(_, id, bar) walked[#walked + 1] = id .. "@" .. bar end)
	Check("Cinematic's walk of the Cooldown Manager finds the icon and its spell",
		walked[1] == "8921@EssentialCooldownViewer", table.concat(walked, ","))
	bench.scenario = nil
end

-- UIParent's children padded up to the game's total from the recording's
-- list (Cinematic's frame scan walks them): names already there left out,
-- each with its shown state, children and regions.
print("== UIParent's children up to the game's")
do
	local bench = Bench.New({ client = "forever", fps = 10 })
	local have = #rawget(UIParent, "_children")
	local made = bench:PadTopLevel({ topLevel = { total = have + 2, frames = {
		{ name = "UIParent", kind = "Frame" }, -- (there already: left out)
		{ name = "SimTopFrame", kind = "Frame", shown = false, kids = 3, regions = 2 },
		{ kind = "Texture", shown = true, kids = 0, regions = 1 },
		{ name = "SimTopNotNeeded", kind = "Frame" }, -- (the total reached before it)
	} } })
	local top = rawget(_G, "SimTopFrame")
	Check("padded to the game's total: a named one with its shown state, children and regions; one there left out",
		made == 2 and #rawget(UIParent, "_children") == have + 2 and top and not top:IsShown()
		and select("#", top:GetChildren()) == 3 and select("#", top:GetRegions()) == 2
		and rawget(_G, "SimTopNotNeeded") == nil, ("%d made, %d children"):format(made, #rawget(UIParent, "_children")))
end

-- Tools/sim/garbage.lua: the bench's rows set against a game log's (the perf
-- idle step's "garbage by row" and ms a frame), "loop <file>:<line>" found.
print("== garbage.lua against a game log")
do
	local log = os.tmpname()
	local f = assert(io.open(log, "w"))
	f:write("# forever testQueue_qtestLog\n",
		"11:16:12   in CineMode, standing still 20 s at 88 fps: the game's profiler, us 0.656 ms a frame\n",
		"11:16:12     Update tick: 0.1138 ms a frame, 1.00 calls a frame, 37.6 KB a second\n",
		"11:16:12       > UpdateFrames: 0.0281 ms a frame, 0.01 calls a frame, 19.8 KB a second (under Update tick)\n",
		"11:16:32   standing still, the profiler off: our garbage 77.1 KB a second (CinematicDev, 10 s, collection paused)\n",
		"11:16:42   standing still, garbage by row (collection paused, 10 s at 87 fps): 79.5 KB a second in the rows\n",
		"11:16:42     Update tick: 44.76 KB a second, 1.00 calls a frame, 0.512 KB a call\n",
		"11:16:42       > UpdateFrames: 25.95 KB a second, 0.01 calls a frame, 25.923 KB a call (under Update tick)\n",
		"11:16:42     loop QuestGlow.lua:1274: 9.43 KB a second, 0.07 calls a frame, 1.570 KB a call\n",
		"11:16:42       > minimap reveal: quest areas look: 3.74 KB a second, 0.00 calls a frame, 37.344 KB a call (under Update tick)\n",
		"11:16:42   cvar: UnitNameNPC = 1\n")
	f:close()
	local pipe = io.popen(('python -I Tools/offline/run.py Tools/sim/garbage.lua idle --log "%s" --saved none 2>&1'):format(log))
	local out = pipe:read("*a")
	pipe:close()
	os.remove(log)
	Check("garbage.lua reads the game's rows and sets the bench's beside them",
		out:find("44.76%s+[%d.]+%s+0.512") ~= nil and out:find("UpdateFrames (under Update tick)", 1, true) ~= nil
		-- (A row whose name holds a colon read whole.)
		and out:find("37%.344[^\n]*minimap reveal: quest areas look %(under Update tick%)") ~= nil
		and out:find("rows within 2x a call", 1, true) ~= nil and out:find("77.1 with the profiler off", 1, true) ~= nil,
		out:sub(1, 600))
	Check("garbage.lua: the time block, the game's order and the bench's (not calibrated)",
		out:find("0.1138%s+1%s+[%d.]+") ~= nil, out:match("%-%- time[^\n]*"))
end

-- The same input, the same report.
print("== determinism")
-- (Garbage left out: the second bench in one Lua finds the first's strings
-- made and makes less; Tools/sim/compare.py plays each in a process of its own.)
local benchA = Play("forever", "Cinema", Synthetic.city({ length = 6 }))
benchA.hideGarbage = true
local a = benchA:Report()
local benchB = Play("forever", "Cinema", Synthetic.city({ length = 6 }))
benchB.hideGarbage = true
local b = benchB:Report()
-- (On a difference: the first lines that differ, A's then B's, so a fail
-- names what carried over without a run of its own.)
local differ
if a ~= b then
	local la, lb, out = {}, {}, {}
	for l in (a .. "\n"):gmatch("(.-)\n") do la[#la + 1] = l end
	for l in (b .. "\n"):gmatch("(.-)\n") do lb[#lb + 1] = l end
	for i = 1, math.max(#la, #lb) do
		if la[i] ~= lb[i] and #out < 6 then
			out[#out + 1] = (tostring(la[i]):gsub("^%s+", "")) .. " | " .. (tostring(lb[i]):gsub("^%s+", ""))
		end
	end
	differ = table.concat(out, " ;; ")
end
Check("the same scenario twice: the same report (garbage left out)", a == b, differ)

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
