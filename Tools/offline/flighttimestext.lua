-- /cine debug flighttimes text check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/flighttimestext.lua < /dev/null
-- ns.FlightTimesText lists every learned route, sorted, with its saved and
-- today's time; no routes = empty list and a count of 0. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113
CinematicDB = { profile = "Cinema", liveProfile = "Cinema" }
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

ns.db.flightTimes = {}
ns.db.flightSpeedScale = nil
local text, n = ns.FlightTimesText()
Check("no routes: count 0", n == 0, n)
Check("no routes: header only", not text:find("\n"), text)

ns.db.flightTimes = { ["Orgrimmar to Crossroads"] = 62.25, ["Ironforge to Stormwind"] = 100 }
text, n = ns.FlightTimesText()
Check("two routes counted", n == 2, n)
Check("header says 2 routes", text:find("2 routes", 1, true) ~= nil, text)
local a = text:find("Ironforge to Stormwind = 100.0", 1, true)
local b = text:find("Orgrimmar to Crossroads = 62.2", 1, true) or text:find("Orgrimmar to Crossroads = 62.3", 1, true)
Check("both routes listed", a ~= nil and b ~= nil, text)
Check("sorted by route", a ~= nil and b ~= nil and a < b, text)

ns.db.flightSpeedScale = 0.5
text = ns.FlightTimesText()
-- (The stand-in's talent scale is in the header: today = saved * speed scale * talent scale.)
local talent = tonumber(text:match("talent scale ([%d%.]+)"))
Check("talent scale in header", talent ~= nil, text)
local today = tonumber(text:match("Ironforge to Stormwind = 100%.0 %(today ([%d%.]+)%)"))
Check("speed scale and talent in today's time", today ~= nil and math.abs(today - 100 * 0.5 * (talent or 1)) < 0.2, today)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
