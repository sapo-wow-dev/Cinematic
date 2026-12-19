-- Leatrix Plus's flight bar time on the Flight departure card and its line
-- (Support/LeatrixPlus.lua, ns.FlightDuration; Card Vision > Settings,
-- cardDepartureLeatrix), on a stand-in of its bar:
--   python -I Tools/offline/run.py Tools/offline/leatrixflight.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local F = dofile("Tools/style-lab/frames.lua")

local function Load(addonLoaded)
	local now = { t = 100 }
	local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(w)
		F.Install(w)
		GetTime = function() return now.t end
		rawset(C_AddOns, "IsAddOnLoaded", function(name) return addonLoaded and name == "Leatrix_Plus" end)
	end)
	return ns, now
end

local ns, now = Load(true)
local bar = CreateFrame("Frame", nil, UIParent)
bar.track, bar.dest, bar.edges, bar.spark = CreateFrame("Frame", nil, bar), {}, {}, {}
local art = { bar:CreateTexture(), bar:CreateTexture() }
bar.GetRegions = function() return art[1], art[2] end
local mouse = true
-- (It takes the mouse in flight too: a guard on that may have hidden it, q9975.)
local text, place = "4:30", "There"
bar.dest = { GetText = function() return place end }
bar.time = { GetText = function() return text end }
bar.IsMouseEnabled = function() return mouse end
bar.EnableMouse = function(_, on) mouse = on and true or false end
local function Shows() return math.max(bar.track:GetAlpha(), art[1]:GetAlpha(), art[2]:GetAlpha()) end

local flights = 0
-- A new flight on a route never timed, 2 s in.
local function Takeoff()
	flights = flights + 1
	now.t = now.t + 1000
	ns.flight.route, ns.flight.start = "Here " .. flights .. ", Land > There, Land", now.t
	now.t = now.t + 2
	return ns.flight.route
end

Check("on by default", ns.DEFAULTS.cardDepartureLeatrix == true and ns.db.cardDepartureLeatrix == true)
local route = Takeoff()
local duration, gone = ns.FlightDuration()
Check("untimed route: the bar's time left plus the time gone", duration == 272 and gone == 2, duration)
Check("nothing saved", ns.db.flightTimes[route] == nil)
Check("the camera's time left is still unknown", ns.FlightTimeLeft() == nil)
text, now.t = "3:00", now.t + 60
duration, gone = ns.FlightDuration()
Check("looked at once a flight", duration == 272 and gone == 62, duration)

IsPlayerSpell = function() return false end
ns.db.flightTimes[Takeoff()] = 100
Check("your own timed flight wins", ns.FlightDuration() == 100, ns.FlightDuration())
-- Frequent Flier: its bar already shows today's time, so it isn't scaled again.
IsPlayerSpell = function() return true end
text = "4:30"
Takeoff()
Check("with Frequent Flier the bar's time isn't scaled again", ns.FlightDuration() == 272, ns.FlightDuration())

text = "4:30"
ns.db.cardDepartureLeatrix = false
Takeoff()
Check("setting off: unknown", ns.FlightDuration() == nil)
ns.db.cardDepartureLeatrix = true

place = "Ironforge"
Takeoff()
Check("a bar naming another place (its preview): unknown", ns.FlightDuration() == nil)
place = ""
Takeoff()
Check("its Destination text off: still read", ns.FlightDuration() == 272)
place = "There"

bar:Hide()
Takeoff()
Check("no bar showing: unknown", ns.FlightDuration() == nil)
bar:Show()

for _, bad in ipairs({ "", "-:--", "0:00", "4:30 left" }) do
	text = bad
	Takeoff()
	Check("unreadable text \"" .. bad .. "\": unknown", ns.FlightDuration() == nil)
end

text = "1:05"
Takeoff()
Check("the next flight reads again", ns.FlightDuration() == 67, ns.FlightDuration())

-- Hide its flight bar.
ns.db.cards = true
Check("hiding is off by default", ns.DEFAULTS.cardDepartureLeatrixHide == false and Shows() == 1)
ns.RefreshLeatrixBar()
Check("off: its bar is left alone", Shows() == 1 and mouse == true)
ns.db.cardDepartureLeatrixHide = true
bar:SetAlpha(0.7) -- (its Addon Frames row's)
ns.RefreshLeatrixBar()
Check("on: its parts out of sight, no mouse, still shown", Shows() == 0 and mouse == false and bar:IsShown())
Check("its row's alpha isn't touched", bar:GetAlpha() == 0.7, bar:GetAlpha())
text = "2:00"
Takeoff()
Check("hidden, its time is still read", ns.FlightDuration() == 122, ns.FlightDuration())
mouse = true -- (its settings' preview gives it the mouse, then shows it)
bar:Hide()
bar:Show()
Check("as it shows again: still no mouse", mouse == false and Shows() == 0)
ns.db.cardDepartureLeatrix = false
ns.RefreshLeatrixBar()
Check("the box above off: its bar is back, mouse and all", Shows() == 1 and mouse == true)
ns.db.cardDepartureLeatrix = true
ns.RefreshLeatrixBar()
ns.db.cards = false
ns.RefreshLeatrixBar()
Check("Card Vision off: its bar is back", Shows() == 1)
ns.db.cards = true
ns.RefreshLeatrixBar()
ns.db.cardDepartureLeatrixHide = false
ns.RefreshLeatrixBar()
Check("box off: its bar is back", Shows() == 1 and mouse == true)

local other = Load(false)
other.flight.route, other.flight.start = "A > B", 100
Check("Leatrix Plus not loaded: unknown", other.FlightDuration() == nil)

-- luacheck: pop
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
