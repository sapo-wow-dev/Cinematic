-- /cine debug bartaint 6 (Dev/BarTaintTest.lua threatcvar), offline:
--   python -I Tools/offline/run.py Tools/offline/threatcopykit.lua < /dev/null
-- The probe told apart the two answers (the game's copy ours or clean, and
-- whether ClearCache cleans it), and put the player's setting back.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- A stand-in of the game's kept copy: whose it is, kept beside it.
local cvars, owner = { threatshownumeric = "1" }, {}
local taints, clears = true, true
local cache = {}
CVarCallbackRegistry = { cvarValueCache = cache }
function CVarCallbackRegistry.ClearCache(_, name)
	cache[name] = nil
	owner[name] = not clears and "CinematicDev" or nil
end

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
local now, timers, tickers = 100, {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function GameReads()
	-- (The target frame's look: keeps a copy only when nothing read was ours.)
	if cache.threatShowNumeric == nil and not owner.threatShowNumeric then
		cache.threatShowNumeric = cvars.threatshownumeric
	end
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		GameReads()
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
GetCVar = function(name) return cvars[name:lower()] or "0" end
SetCVar = function(name, value)
	if name ~= "threatShowNumeric" or cvars[name:lower()] == tostring(value) then return end
	cvars[name:lower()] = tostring(value)
	cache[name] = tostring(value)
	owner[name] = taints and "CinematicDev" or nil
end
C_CVar.GetCVarInfo = function() return "1", "0", true, false, false, false, false end
issecurevariable = function(t, key)
	if t == cache then return owner[key] == nil, owner[key] end
	if key == "mine" then return false, "CinematicDev" end
	return true
end
UnitExists = function(unit) return unit == "target" end
InCombatLockdown = function() return false end
TargetFrame.threatNumericIndicator.GetScaledRect = function() return 400, 500, 49, 18 end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end

for _, case in ipairs({ { true, true, "OURS", "CLEAN, kept again" }, { true, false, "OURS", "OURS (tainted), never" },
	{ false, true, "CLEAN", "CLEAN, kept again" } }) do
	taints, clears = case[1], case[2]
	cache.threatShowNumeric, owner.threatShowNumeric, cvars.threatshownumeric = nil, nil, "1"
	ns.HandleSlash("debug bartaint 20") -- (threatcvar: the 20th step since a9332d67 put the window steps before it)
	Advance(20)
	local text = table.concat(CinematicDB.barTaintTestLog or {}, "\n")
	local label = ("taints %s, clears %s"):format(tostring(case[1]), tostring(case[2]))
	Check(label .. ": A says " .. case[3], text:find("leaves the game's copy " .. case[3], 1, true) ~= nil)
	Check(label .. ": B says " .. case[4], text:find("the copy is " .. case[4], 1, true) ~= nil)
	Check(label .. ": the player's setting back", GetCVar("threatShowNumeric") == "1", GetCVar("threatShowNumeric"))
	Check(label .. ": ran to DONE", text:find("DONE: ", 1, true) ~= nil)
	if fails > 0 then print(text) break end
end
print(fails == 0 and "all passed" or (fails .. " failed"))
-- luacheck: pop
if fails > 0 then os.exit(1) end
