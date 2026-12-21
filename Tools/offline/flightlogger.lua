-- Dev/FlightLogger.lua with pretend time and a pretend flight: a pick, a takeoff, a flight of 40 s
-- moving 30 yd a second, a landing; and a pick that is never flown.
--   python -I Tools/offline/run.py Tools/offline/flightlogger.lua
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local now, onTaxi = 1000, false
local tickers, hook, onEvent = {}, nil, nil
GetTime = function() return now end
date = date or os.date
GetBuildInfo = function() return "12.1.7", "71586" end
C_Timer = { NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end }
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.25
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
CreateFrame = function()
	return { RegisterEvent = function() end, SetScript = function(_, kind, fn) if kind == "OnEvent" then onEvent = fn end end }
end
hooksecurefunc = function(name, fn) hook = fn end
TakeTaxiNode = function() end
NumTaxiNodes = function() return 3 end
local names = { "Start", "Middle", "End" }
TaxiNodeName = function(i) return names[i] end
TaxiNodeGetType = function(i) return i == 1 and "CURRENT" or "REACHABLE" end
GetNumRoutes = function() return 2 end
TaxiGetNodeSlot = function(_, hop, source) return hop + (source and 0 or 1) end
GetTaxiMapID = function() return 1 end
C_TaxiMap = { GetAllTaxiNodes = function()
	return { { slotIndex = 1, nodeID = 3134 }, { slotIndex = 2, nodeID = 3133 }, { slotIndex = 3, nodeID = 3131 } }
end }
UnitOnTaxi = function() return onTaxi end
UnitPosition = function() return now * 30, 5000 end
CinematicDB = nil
local ns = { isRetail = true, EstimateFlightSeconds = function() return 103.7, true end }

loadfile("Dev/FlightLogger.lua")("Cinematic", ns)
onEvent()
Check("the hook is on TakeTaxiNode", hook ~= nil)

hook(3)
Advance(3)
onTaxi = true
Advance(40)
onTaxi = false
Advance(2)
local log = CinematicDB and CinematicDB.flightLog
local f = log and log[1]
Check("one flight saved", log ~= nil and #log == 1, log and #log)
Check("its route and stops", f and f.route == "Start > End" and f.via == "3134>3133>3131" and f.hops == 2, f and f.via)
Check("the table's estimate kept", f and f.table == "103.7" and f.tableFromPath == true and f.client == "retail", f and f.table)
Check("the time is the flight's (40 s, within a tick)", f and math.abs(tonumber(f.took) - 40) <= 1, f and f.took)
local n = 0
for _ in ((f and f.pos) or ""):gmatch("[^;]+") do n = n + 1 end
Check("a position every 2 s (about 20)", n >= 19 and n <= 21, n)
local live = false
for _, t in ipairs(tickers) do if not t.cancelled then live = true end end
Check("no timer left after the landing", not live)

tickers = {}
hook(3)
Advance(90)
Check("a pick never flown saves nothing and stops", #CinematicDB.flightLog == 1)
live = false
for _, t in ipairs(tickers) do if not t.cancelled then live = true end end
Check("and leaves no timer", not live)

-- a /reload mid-flight: the file is loaded again over the same saved variables
tickers = {}
hook(3)
Advance(3)
onTaxi = true
Advance(10)
tickers = {}
loadfile("Dev/FlightLogger.lua")("Cinematic", ns)
onTaxi = false
onEvent()
Advance(2)
onTaxi = true
Advance(28)
onTaxi = false
Advance(2)
local r = CinematicDB.flightLog[2]
Check("a /reload mid-flight keeps the flight", r ~= nil and r.route == "Start > End", #CinematicDB.flightLog)
Check("and its time runs from the takeoff (40 s)", r and math.abs(tonumber(r.took) - 40) <= 1, r and r.took)
Check("nothing left pending", CinematicDB.flightPending == nil)

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
