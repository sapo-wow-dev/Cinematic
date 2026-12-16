-- What the Group B unit guards cost on the hot event handlers (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/eventunitbench.lua [forever|retail] < /dev/null
-- Run it in a copy of the code before the guards (Tools/offline/many.py --in <git archive of the base>) and in the
-- checkout, then compare the "us per call" and "bytes per call" lines. issecretvalue is a Lua function here
-- (a C call in the game is cheaper), so the "after" number is an upper bound. Plain units only: the guard's cost on
-- the normal path. A bench, not a pass/fail check (exit 0). Tools/audits/2026-12-16-event-unit-secret.md.
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	issecretvalue = function() return false end
end)
-- luacheck: pop
ns.db.enabled = true

local function Unwrapped(fn)
	for _ = 1, 4 do
		local wrapped = fn and ((ns.timedWrappers and ns.timedWrappers[fn]) or debug.getinfo(fn, "S").source:find("wow.lua", 1, true))
		if not wrapped then break end
		local inner
		for i = 1, 12 do
			local name, value = debug.getupvalue(fn, i)
			if not name then break end
			if name == "old" and type(value) == "function" then inner = value break end
			if name == "fn" and type(value) == "function" then inner = inner or value end
		end
		if not inner then break end
		fn = inner
	end
	return fn
end
local function HandlerAt(file, anchor)
	local n, want = 0, nil
	for line in io.lines(file) do
		n = n + 1
		if line:find(anchor, 1, true) then want = n break end
	end
	for _, frame in ipairs(wow.frames) do
		local inner = Unwrapped(frame._scripts and frame._scripts.OnEvent)
		local info = inner and debug.getinfo(inner, "S")
		if info and info.source:find(file, 1, true) and info.linedefined == want then return frame, inner end
	end
end

local ROUNDS = 400000
local function Bench(label, frame, handler, event, unit)
	if not handler then print(("%-46s handler not found"):format(label)) return end
	for _ = 1, 2000 do handler(frame, event, unit) end -- (warm up)
	collectgarbage() collectgarbage("stop")
	local kb0, t0 = collectgarbage("count"), os.clock()
	for _ = 1, ROUNDS do handler(frame, event, unit) end
	local t1, kb1 = os.clock(), collectgarbage("count")
	collectgarbage("restart")
	print(("%-46s %7.3f us per call, %6.1f bytes per call"):format(label, (t1 - t0) / ROUNDS * 1e6, (kb1 - kb0) * 1024 / ROUNDS))
end

local f, h = HandlerAt("Plates/PlateParts.lua", 'healthWatch:SetScript("OnEvent"')
local Fill = h and (function() for i = 1, 60 do local n, v = debug.getupvalue(h, i) if not n then return end if n == "Fill" then return v end end end)()
if Fill then Fill.On = function() return true end end
Bench("healthWatch UNIT_HEALTH party1 (not a plate)", f, h, "UNIT_HEALTH", "party1")
Bench("healthWatch UNIT_HEALTH nameplate1 (no plate)", f, h, "UNIT_HEALTH", "nameplate1")
f, h = HandlerAt("Plates/PlateParts.lua", 'watcher:SetScript("OnEvent", ns.Profiled("Plate parts events"')
Bench("watcher UNIT_FACTION party1", f, h, "UNIT_FACTION", "party1")
Bench("watcher UNIT_THREAT_SITUATION_UPDATE party1", f, h, "UNIT_THREAT_SITUATION_UPDATE", "party1")
Bench("watcher UNIT_TARGET party1", f, h, "UNIT_TARGET", "party1")
f, h = HandlerAt("Plates/PlateParts.lua", 'ns.plateMarkCheck.counter:SetScript("OnEvent"')
Bench("counter NAME_PLATE_UNIT_ADDED nameplate1", f, h, "NAME_PLATE_UNIT_ADDED", "nameplate1")
f, h = HandlerAt("Effects.lua", 'ns.plates.nearFrame:SetScript("OnEvent"')
ns.plates.nearKinds = {}
Bench("nearFrame UNIT_FACTION party1", f, h, "UNIT_FACTION", "party1")
Bench("nearFrame NAME_PLATE_UNIT_REMOVED nameplate1", f, h, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
f, h = HandlerAt("Plates/PlateGuild.lua", 'watcher:SetScript("OnEvent"')
Bench("PlateGuild UNIT_NAME_UPDATE party1", f, h, "UNIT_NAME_UPDATE", "party1")
f, h = HandlerAt("Frames.lua", 'durabilityWatcher:SetScript("OnEvent"')
Bench("durability UNIT_INVENTORY_CHANGED party1", f, h, "UNIT_INVENTORY_CHANGED", "party1")

-- Group C (2026-12-16, Tools/audits/2026-12-16-plate-unit-secret.md): the plate-unit guards on the hot paths.
-- (WakeFor takes the same event and unit twice a plate: Core's tick wake and Effects' targetWatch; PlateParts' watcher
-- and PlateSleep's get every plate added or removed, about 100 a second in a crowd.)
Bench("WakeFor ADDED nameplate1 (memo miss)", nil, function(_, event, unit) ns.plates.wakeMemo.at = -1 return ns.plates.WakeFor(event, unit) end, "NAME_PLATE_UNIT_ADDED", "nameplate1")
Bench("WakeFor ADDED nameplate1 (memo hit)", nil, function(_, event, unit) return ns.plates.WakeFor(event, unit) end, "NAME_PLATE_UNIT_ADDED", "nameplate1")
f, h = HandlerAt("Plates/PlateParts.lua", 'watcher:SetScript("OnEvent", ns.Profiled("Plate parts events"')
Bench("PlateParts watcher NAME_PLATE_UNIT_ADDED nameplate1", f, h, "NAME_PLATE_UNIT_ADDED", "nameplate1")
Bench("PlateParts watcher NAME_PLATE_UNIT_REMOVED nameplate1", f, h, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
f, h = HandlerAt("Plates/PlateSleep.lua", 'watcher:SetScript("OnEvent", function(_, event, unit)')
Bench("PlateSleep NAME_PLATE_UNIT_REMOVED nameplate1", f, h, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
if ns.IsQuestMob then Bench("IsQuestMob nameplate1", nil, function(_, _, unit) return ns.IsQuestMob(unit) end, nil, "nameplate1") end

