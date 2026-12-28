-- /cine debug caves rehearsed offline (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cavestest.lua < /dev/null
-- Dev/CavesTest.lua on the Forever stand-in with pretend time and the real tint: a walk into a cave and out passes; a cave the
-- game doesn't call indoors, and one with no name, fail in so many words instead of waiting for ever.
-- luacheck: ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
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
local cine, sub, roof = false, "Goldshire", false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
ns.lastCinematic = false
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
Screenshot = function() end
GetSubZoneText = function() return sub end
GetMinimapZoneText, GetRealZoneText = GetSubZoneText, function() return "Elwynn Forest" end
IsIndoors, IsOutdoors, IsResting = function() return roof end, function() return not roof end, function() return false end
IsInInstance = function() return false, "none" end
C_Map.GetAreaInfo = function(id) return id <= 1500 and "Area " .. id or nil end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
		ns.UpdateTint(false, 0.1, cine and ns.db.vignette and ns.db.vignetteAlways, false)
	end
end
local function Has(pattern)
	for _, line in ipairs(CinematicDB.cavesTestLog or {}) do if line:find(pattern) then return line end end
end

local before = { ns.db.vignette, ns.db.vignetteCavesOn, ns.db.vignetteStrength, ns.db.vignetteCaves }
ns.HandleSlash("debug caves names in out")
Advance(30)
Check("names: kept", CinematicDB.caveAreaDump and #CinematicDB.caveAreaDump.lines == 25, Has("area names kept"))
Check("outside first: your strength", Has("PASS.*outside: your strength") ~= nil, Has("outside: your strength"))
Check("waits for the walk", Has("in the cave: sub") == nil)
sub = "Fargodeep Mine"
Advance(2)
Check("the hill around it isn't the cave", Has("in the cave: sub") == nil)
roof = true
Advance(20)
Check("in: the caves' strength", Has("PASS.*the caves' strength drawn") ~= nil, Has("caves' strength drawn"))
Advance(10)
roof = false
Advance(30)
Check("out: yours again, and it stays", Has("PASS.*back to your strength") ~= nil and Has("PASS.*still there") ~= nil, Has("back to your"))
Check("no FAIL", Has("FAIL") == nil, Has("FAIL"))
Check("done", Has("DONE") ~= nil, Has("DONE"))
Check("your settings back", before[1] == ns.db.vignette and before[2] == ns.db.vignetteCavesOn and before[3] == ns.db.vignetteStrength
	and before[4] == ns.db.vignetteCaves)
Check("the cave off our list again", not ns.caves.Names()["Fargodeep Mine"])

sub, cine, ns.lastCinematic = "", false, false
ns.HandleSlash("debug caves in out")
Advance(20)
roof = true
Advance(20)
Check("a cave with no name: says so", Has("FAIL.*no name of its own") ~= nil)

sub, roof = "Goldshire", false
if ns.TestKit.current == nil then Advance(5) end
-- (The stand-in's Click does nothing, and its frames are all one size: the page's are made with a real click, and the one check
-- on their places is the game's alone.)
local create = CreateFrame
CreateFrame = function(...)
	local frame = create(...)
	frame.Click = function(self)
		local fn = self:GetScript("OnClick")
		if fn then fn(self, "LeftButton") end
	end
	return frame
end
for _, Make in ipairs(ns.lazyControlSources) do Make() end -- (the stand-in's window opens no page by itself)
local open = ns.OpenOptions
ns.OpenOptions = function(page)
	open(page)
	-- (Shown, as the game's window shows it: a page out of sight isn't painted again.)
	local at = ns.cardPages["Screen Effects"].content
	while at do at:Show() at = at:GetParent() end
end
ns.HandleSlash("debug caves page")
Advance(30)
for _, line in ipairs(CinematicDB.cavesTestLog) do if line:find("page") then print("  " .. line) end end
local bad = {}
for _, line in ipairs(CinematicDB.cavesTestLog) do
	if line:find("verdict FAIL") and not line:find("none over another") then bad[#bad + 1] = line end
end
Check("page: nothing else fails", #bad == 0, table.concat(bad, " / "))
Check("page: every click taken", Has("PASS.*clicked off") and Has("PASS.*clicked on") and Has("PASS.*two rows") and Has("PASS.*Always clicked"))
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
