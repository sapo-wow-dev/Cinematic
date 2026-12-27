-- /cine debug enemyyellow (Dev/PartyNameColorTest.lua) through the kit on the stand-in: it waits till you're unflagged
-- and a flagged enemy is up, passes on soft yellow, fails on soft red, and puts your settings back.
--   python -I Tools/offline/run.py Tools/offline/enemyyellowtest.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local now, timers, tickers = 100, {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end end
	end
end
local cine = true
ns.lastCinematic = true
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
Screenshot = function() end
local target, sticks = nil, false
UnitExists = function(unit) return unit == "player" or target ~= nil end
UnitFactionGroup = function(unit) return unit == "player" and "Alliance" or "Horde" end
CheckInteractDistance = function() return true end
local cvarReal = GetCVar
-- (CineMode's hold: the row decides the game's setting. sticks: it doesn't.)
GetCVar = function(name)
	if name == "UnitNameEnemyPlayerName" then return (sticks or ns.db.nameAlwaysEnemies) and "1" or "0" end
	return cvarReal(name)
end
local up, youFlagged, color = false, true, { 1, 0.851, 0.467 }
UnitGUID = function(unit) return unit == "player" and "Player-1-0" or "Player-1-1" end
UnitIsPlayer = function() return true end
UnitCanAttack = function(a) return a == "player" or youFlagged end
UnitIsPVP = function(unit)
	if unit == "target" then return target == "flagged" end
	return unit ~= "player" or youFlagged
end
UnitIsFriend, UnitIsUnit = function() return false end, function(a, b) return a == b end
UnitSelectionColor = function() return 1, 1, 0 end
local plate = CreateFrame("Frame")
plate.UnitFrame, plate.namePlateUnitToken = CreateFrame("Frame"), "nameplate1"
C_NamePlate.GetNamePlates = function() return up and { plate } or {} end
ns.RefreshPlateNameStyle = function() end
ns.PlateNameEach = function(fn) if up then fn(plate, { drawn = true, GetTextColor = function() return color[1], color[2], color[3] end }) end end
ns.db.nameTheme, ns.db.nameLookEnemiesHostile = "game", "custom"
local function Log() return table.concat(CinematicDB.enemyYellowTestLog or {}, "\n") end
local function Has(words) return Log():find(words, 1, true) ~= nil end
local function Done() return Log():match("[^\n]*DONE[^\n]*") or "" end
local function Run()
	up, youFlagged, target = false, true, nil
	ns.HandleSlash("debug enemyyellow")
	Advance(8)
	Check("no target: waits", Has("no player of the other faction targeted"))
	target = "flagged"
	Advance(12)
	Check("a flagged target isn't taken", Has("your target is PvP flagged"))
	target = "unflagged"
	Advance(25)
	Check("waits, says you're flagged", Done() == "" and Has("you are PvP FLAGGED"))
	up = true
	Advance(12)
	Check("an enemy up while you're flagged isn't taken", Done() == "")
	youFlagged = false
	Advance(25)
	Check("settings back", ns.db.nameTheme == "game" and ns.db.nameLookEnemiesHostile == "custom")
	return Done()
end
local done = Run()
Check("soft yellow: passes", done:find("3 pass, 0 fail", 1, true), done)
color = { 1, 0.42, 0.369 }
done = Run()
Check("soft red: fails", done:find("2 pass, 1 fail", 1, true), done)
color, sticks = { 1, 0.851, 0.467 }, true
done = Run()
Check("Never that leaves the name on: fails", done:find("2 pass, 1 fail", 1, true), done)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
