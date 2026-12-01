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

-- The game's own frames and calls (Tools/sim-plan.md part 6): stand-ins from
-- a frame map, hooks for real, the game's calls replayed as the game's.
print("== the game's frames")
do
	local bench = Bench.New({ client = "forever", fps = 10, frameMap = {
		PlayerFrame = { kind = "Button", name = "PlayerFrame", shown = "true", alpha = "1.0", scale = "0.8",
			rect = "100.0,500.0,200.0,80.0", mouse = "true", onUpdate = "true", events = "UNIT_HEALTH:player",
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
	Check("UIParent in the map: not its own parent", UIParent:GetParent() ~= UIParent)
	Check("the game's hooked globals are functions before Cinematic loads (its portrait hook set)",
		-- (Made by the first bench in this run: globals stay for the later ones.)
		type(rawget(_G, "UnitFramePortrait_Update")) == "function" and bench.gameFunctions ~= nil
		and bench.hooks[_G] ~= nil and bench.hooks[_G].UnitFramePortrait_Update ~= nil
		and #bench.hooks[_G].UnitFramePortrait_Update.posts >= 1, #(bench.gameFunctions or {}))
	local player = rawget(_G, "PlayerFrame")
	Check("a named game frame is a global, a parent key on its parent", type(player) == "table"
		and player.healthbar ~= nil and player.healthbar:GetParent() == player and player:GetObjectType() == "Button")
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
	local filtered = 0
	ChatFrame_AddMessageEventFilter("CHAT_MSG_SAY", function() filtered = filtered + 1 end)
	bench:Apply({ 0, "e", "CHAT_MSG_SAY", "hi", "Player1" })
	Check("a chat filter runs for the event (no map of the windows: the first window)", filtered == 1, filtered)
end

-- The same input, the same report.
print("== determinism")
local a = Play("forever", "Cinema", Synthetic.city({ length = 6 })):Report()
local b = Play("forever", "Cinema", Synthetic.city({ length = 6 })):Report()
Check("the same scenario twice: the same report", a == b)

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
