-- Friendly players: Fighting (row FriendsFighting; Tools/fighting-friends-plan.md): the per-player level
-- (Plates/PlateFighting.lua), the plates' own alpha with it (Effects.lua), and what it makes the game build,
-- cities above all.
--   python -I Tools/offline/run.py Tools/offline/platefighting.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now, locked, timers, asks = 1000, false, {}, 0
local city, resting, grouped, flagged = false, false, false, false
local SECRET = {}
local units = {
	nameplate1 = { kind = "Friends", fights = true }, nameplate2 = { kind = "Friends", fights = false },
	nameplate3 = { kind = "Enemies", fights = true }, nameplate4 = { kind = "FriendlyNPCs", fights = true },
	nameplate5 = { kind = "Friends", fights = SECRET }, nameplate6 = { kind = "Friends", fights = nil },
	nameplate7 = { kind = "Friends", fights = "error" }, nameplate8 = { kind = "FriendlyMinions", fights = true },
}
local plates = {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return locked end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
	local make = C_Timer.NewTicker
	C_Timer.NewTicker = function(every, fn)
		-- (The line's own only: other files' trip on the stand-in's clock.)
		if not debug.getinfo(fn, "S").source:find("PlateFighting", 1, true) then return make(every, fn) end
		local t = { Cancel = function(self) self.cancelled = true end }
		local function Tick()
			if t.cancelled then return end
			fn(t)
			C_Timer.After(every, Tick)
		end
		C_Timer.After(every, Tick)
		return t
	end
	issecretvalue = function(value) return value == SECRET end
	UnitAffectingCombat = function(unit)
		local u = units[unit]
		if not u then return false end
		asks = asks + 1
		if u.fights == "error" then error("blocked") end
		return u.fights
	end
	for i = 1, 8 do
		plates[i] = CreateFrame("Frame")
		plates[i].namePlateUnitToken = "nameplate" .. i
		plates[i].UnitFrame = CreateFrame("Frame")
		plates[i].UnitFrame.unit = "nameplate" .. i
	end
	C_NamePlate.GetNamePlates = function() return plates end
	C_NamePlate.GetNamePlateForUnit = function(unit)
		for _, plate in ipairs(plates) do if plate.namePlateUnitToken == unit then return plate end end
	end
end)
-- luacheck: pop
local db, F, ROW = ns.db, ns.PlateFighting, "FriendsFighting"
local bad, good = 0, 0
local function Check(ok, what)
	if ok then good = good + 1 else bad = bad + 1 end
	print((ok and "PASS " or "FAIL ") .. what)
end
local function Upvalue(fn, want)
	for i = 1, 60 do
		local name, value = debug.getupvalue(fn, i)
		if name == want then return value end
	end
end
local frame = Upvalue(F.State, "frame")
local update, event = frame:GetScript("OnUpdate"), frame:GetScript("OnEvent")
local registered = {}
do
	local reg, unreg = frame.RegisterEvent, frame.UnregisterAllEvents
	frame.RegisterEvent = function(self, name) registered[name] = true return reg(self, name) end
	frame.UnregisterAllEvents = function(self) registered = {} return unreg(self) end
end
local function Pass(seconds)
	for _ = 1, math.ceil(seconds / 0.05 - 0.001) do
		now = now + 0.05
		local due = timers
		timers = {}
		for _, t in ipairs(due) do if t.at <= now + 0.0001 then t.fn() else timers[#timers + 1] = t end end
		if frame:IsShown() then update(frame, 0.05) end
	end
end
local function At(i) return (F.State("nameplate" .. i)) end
local function Ask(i) return F.Level("nameplate" .. i, units["nameplate" .. i].kind) end
db.fadeInTime, db.fadeOutTime = 0.5, 0.5
ns.RefreshPlateAlpha = function() end

-- 1. Each player's own.
Check(next(registered) == nil and asks == 0, "on Never: no events, nobody asked")
Check(Ask(1) == 1 and Ask(2) == 0, "the one fighting shows whole at once, the one beside them doesn't")
Check(registered.UNIT_FLAGS and registered.UNIT_FACTION and registered.NAME_PLATE_UNIT_REMOVED, "its three events are heard")
Check(Ask(3) == 0 and Ask(4) == 0 and Ask(8) == 0, "never an enemy player, an NPC or a pet")
Check(Ask(5) == 0 and Ask(6) == 0 and Ask(7) == 0, "an answer that's secret, nil or an error: not shown")
asks = 0
for _ = 1, 5 do Ask(1) end
Check(asks == 0, "asked once a frame, however often it's needed")

-- 2. The hold and the fades.
units.nameplate1.fights = false
event(frame, "UNIT_FLAGS", "nameplate1")
Pass(2.8)
Check(At(1) == 1, "their fight over: up for the 3 s")
Pass(0.45)
Check(At(1) > 0 and At(1) < 1, "then it fades")
Pass(1)
Check(At(1) == 0 and not frame:IsShown(), "and is gone, nothing running")
units.nameplate1.fights = true
event(frame, "UNIT_FLAGS", "nameplate1")
Pass(0.2)
Check(At(1) > 0 and At(1) < 1, "fighting again: it fades in")
Pass(1)
Check(At(1) == 1, "whole")
units.nameplate1.fights = false
event(frame, "UNIT_FLAGS", "nameplate1")
Pass(2)
units.nameplate1.fights = true
event(frame, "UNIT_FLAGS", "nameplate1")
Pass(3)
Check(At(1) == 1, "fighting again within the 3 s: never dips")
units.nameplate1.fights = false
event(frame, "UNIT_FLAGS", "nameplate1")
Pass(2)
Check(At(1) == 1, "and the next hold counts from its own end")
Pass(2.5)
Check(At(1) == 0, "over")
-- (Two holds at once, the later one after the timer's first look.)
units.nameplate1.fights, units.nameplate2.fights = true, true
Pass(0.05)
Ask(1) Ask(2)
Pass(1)
units.nameplate1.fights = false
event(frame, "UNIT_FLAGS", "nameplate1")
Pass(1)
units.nameplate2.fights = false
event(frame, "UNIT_FLAGS", "nameplate2")
Pass(2.7)
Check(At(1) < 1 and At(2) == 1, "two at once: the first one's hold ends first")
Pass(2.5)
Check(At(1) == 0 and At(2) == 0, "then the second's")
-- (The game doesn't say: the next pass asks.)
units.nameplate2.fights = true
Pass(0.05)
Ask(2)
Pass(1)
Check(At(2) == 1, "no UNIT_FLAGS: the plates' own pass finds it")
event(frame, "NAME_PLATE_UNIT_REMOVED", "nameplate2")
Check(At(2) == nil and Ask(2) == 1, "the plate gone and back mid-fight: whole at once")
event(frame, "UNIT_FACTION", "nameplate2")
Check(At(2) == nil, "another side's now: worked out anew")
event(frame, "UNIT_FLAGS", "player")
event(frame, "UNIT_FLAGS", SECRET)
Check(At(2) == nil, "someone with no plate, a secret unit: let be")
-- (No event and no pass: the line's own look, twice a second. The game run asked for it itself, q2f8a.)
do
	units.nameplate1.fights = false
	Pass(5)
	Check(At(1) == 0, "alone: not fighting, down")
	units.nameplate1.fights = true
	local waited = 0
	while At(1) == 0 and waited < 5 do Pass(0.05) waited = waited + 0.05 end
	Check(waited <= 0.65, ("alone: their fight seen in half a second (%.2f s)"):format(waited))
	Pass(1)
	Check(At(1) == 1, "alone: up")
	units.nameplate1.fights = false
	waited = 0
	while At(1) == 1 and waited < 9 do Pass(0.05) waited = waited + 0.05 end
	Check(waited >= 3 and waited <= 3.65, ("alone: it goes 3 s after, half a second more at most (%.2f s)"):format(waited))
	Pass(1)
	local before, tracked = asks, 0
	for n = 1, 8 do if At(n) then tracked = tracked + 1 end end
	Pass(5)
	Check(asks - before <= tracked * 10 and asks > before, ("alone: %d asks in 5 s for %d plates, no more"):format(asks - before, tracked))
end
units.nameplate1.fights = true
Pass(0.05)
Ask(1)
units.nameplate1.fights = false
event(frame, "UNIT_FLAGS", "nameplate1")
F.Off()
Check(At(1) == nil and next(registered) == nil and not frame:IsShown(), "the line off: let go, no events")
Pass(4)
Check(not select(5, F.State("nameplate1")), "and its timer ends")
do
	local before = asks
	Pass(3)
	Check(asks == before, "off: nobody's asked again")
end

-- 3. The plates' own alpha.
local function Find(fn, want, depth, seen)
	if type(fn) ~= "function" or seen[fn] or depth > 6 then return end
	seen[fn] = true
	local inner = {}
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if name == want then return value, fn, i end
		inner[#inner + 1] = value
	end
	for _, value in ipairs(inner) do
		local found, holder, at = Find(value, want, depth + 1, seen)
		if found ~= nil then return found, holder, at end
	end
end
local PlateAlphas = Find(ns.DescribePlateNameKept, "PlateAlphas", 1, {})
local rows, names = Find(PlateAlphas, "unitRowLevel", 1, {}), Find(PlateAlphas, "nameLevel", 1, {})
assert(PlateAlphas and rows and names, "Effects.lua's own not found")
local function Put(name, value)
	local _, holder, at = Find(PlateAlphas, name, 1, {})
	assert(holder, name .. " not found")
	debug.setupvalue(holder, at, value)
end
Put("platesForced", true)
Put("PlateKind", function(unit) return units[unit] and units[unit].kind end)
UnitIsUnit = function(a, b) return a == b end -- luacheck: ignore 121
db.handlePlates, db.handleNames = true, true
for _, box in ipairs({ "followFriendlyPlates", "followFriendlyNames", "followEnemyPlates", "followEnemyNames" }) do db[box] = false end
ns.plates.level = 0
for key in pairs(rows) do rows[key] = 0 end
for key in pairs(names) do names[key] = 0 end
units.nameplate1.fights, units.nameplate2.fights = true, false
local function Alphas(i)
	now = now + 0.01
	local alpha, body, name = PlateAlphas("nameplate" .. i, plates[i])
	return (alpha or 0) * (body or 0), name or 0
end
Check(Alphas(1) < 0.05, "the line off: the fighting one's plate down")
asks = 0
Alphas(1)
Check(asks == 0, "and nobody asked")
rows[ROW] = 1
Check(Alphas(1) > 0.95 and Alphas(2) < 0.05, "Nameplate: the fighting one's up, the other's down")
Check(Alphas(3) < 0.05 and Alphas(4) < 0.05, "an enemy player's and an NPC's down")
rows[ROW] = 0
F.Off()
names[ROW] = 1
local bar, name = Alphas(1)
local _, other = Alphas(2)
Check(bar < 0.05, "Name only: no bar of its own")
Check(name > 0.95 and other < 0.05, "Name only: the fighting one's name up, the other's down")
names[ROW] = 0
db.followFriendlyPlates = true
Check(ns.follow.PLATES[ROW] ~= nil and ns.follow.NAMES[ROW] ~= nil and ns.follow.Plates(ROW) and true or false,
	"goes by Respect Blizzard's friendly players")
db.followFriendlyPlates = false
Check(pcall(ns.PlatesWhy) and pcall(ns.PlateItemsWhy), "/cine why runs with it")

-- 4. To start with, and its tab.
local on = {}
for key, value in pairs(ns.DEFAULTS) do
	if type(key) == "string" and key:sub(-#ROW) == ROW and value ~= false then on[#on + 1] = key end
end
Check(#on == 0 and ns.DEFAULTS["plateAlways" .. ROW] == false and ns.DEFAULTS["nameKeep" .. ROW] == false,
	"every box of it off to start " .. table.concat(on, " "))
db["tabOn:Nameplates:Friendly"], db["tabOn:Nameplates:NamesPlayers"] = false, false
Check(ns.PlateTabOff(ROW) and ns.NameTabOff(ROW), "the Friendly switches turn it off")
db["tabOn:Nameplates:Friendly"], db["tabOn:Nameplates:NamesPlayers"] = true, true

-- 5. What it makes the game build, place by place.
ns.GetPlaceType = function() return city and "city" or resting and "inn" or nil end
ns.InGroup = function() return grouped end
ns.follow.nameOnly = false
IsInGroup = function() return grouped end -- luacheck: ignore 121
UnitExists = function() return false end -- luacheck: ignore 121
UnitIsPVP = function() return flagged end -- luacheck: ignore 121
ns.EmoteWantsPlates, ns.HealVisionPlatesOn = nil, nil
local function Clear()
	for key in pairs(db) do
		if type(key) == "string" and (key:find("^plate") or key:find("^name")) and key:find("Fri?e?n?d") and db[key] == true then db[key] = false end
	end
	for _, row in ipairs({ "GroupMembers", "GroupMinions", "MyPet", "YourTarget", "RecentAllies", "TRP3Players" }) do
		for _, head in ipairs({ "plateAlways", "plateCinematic", "plateCombat", "plateGroup", "nameAlways", "nameKeep", "nameCombat" }) do
			if db[head .. row] then db[head .. row] = false end
		end
	end
	db.frameRules = {}
end
local factsNow = {}
ns.RuleShows = function(key, facts)
	local test = ns.RuleTest(key)
	if test then return test(facts) and true or false end
end
ns.RuleFactsNow = function() return factsNow end
local function Wants(key, where, extra)
	Clear()
	city, grouped, flagged = where == "Cities" or extra == "flagged city", extra == "grouped", where == "PvP"
	if key then db[key] = true end
	ns.plates.friendWants.at = -math.huge
	local body, _, players = ns.plates.FriendWants(where ~= "" and where or nil)
	return (body and "bars " or "") .. (players and "plates" or "")
end
local ALL, NAME = "bars plates", "plates"
for _, t in ipairs({
	-- box, place, what's asked for
	{ nil, "", "" }, { nil, "Cities", "" },
	{ "plateAlways", "", ALL }, { "plateAlways", "Cities", ALL },
	{ "plateCinematic", "", ALL }, { "plateCinematic", "Cities", "" },
	{ "plateCombat", "", ALL }, { "plateCombat", "Cities", "" },
	{ "plateInCities", "", "" }, { "plateInCities", "Cities", ALL },
	{ "plateInPvP", "PvP", ALL }, { "plateInPvP", "PvP", ALL, "flagged city" }, { "plateInCities", "PvP", "", "flagged city" },
	{ "plateGroup", "Cities", "" }, { "plateGroup", "Cities", ALL, "grouped" },
	{ "nameAlways", "", NAME }, { "nameKeep", "", NAME }, { "nameKeep", "Cities", "" }, { "nameCombat", "Cities", "" },
	{ "nameInCities", "Cities", NAME },
}) do
	local got = Wants(t[1] and t[1] .. ROW, t[2], t[4])
	Check(got == t[3], ("%s, %s%s: asks for %s"):format(t[1] or "Never", t[2] == "" and "open world" or t[2],
		t[4] and " (" .. t[4] .. ")" or "", t[3] == "" and "nothing" or t[3]) .. (got ~= t[3] and " (got '" .. got .. "')" or ""))
end
-- (The key trap: its boxes aren't the Friendly players row's.)
Clear()
db["plateAlways" .. ROW], db["nameAlways" .. ROW] = true, true
local ticked = ns.plates.FriendRowsTicked(nil)
Check(ticked.plate[ROW] and ticked.name[ROW] and not ticked.plate.Friends and not ticked.name.Friends,
	"its boxes never count as the Friendly players row's")
Check(not ns.plates.FriendPlayersOpenWorld(), "nor switch friendly plates on in your own game settings")
-- (Walking into a city PvP flagged: the place's name stays, the answer doesn't.)
Clear()
db["plateCinematic" .. ROW], city, flagged = true, false, true
ns.plates.friendWants.at = -math.huge
local _, _, before = ns.plates.FriendWants("PvP")
city = true
local _, _, after = ns.plates.FriendWants("PvP")
Check(before == true and after == false, "flagged, walking into a city: the plates let go at once")
-- (Rules: true and false in a city.)
for _, t in ipairs({ { "city", true }, { "not city", false }, { "world", false } }) do
	Clear()
	db.frameRules = { ["plate:" .. ROW] = t[1] }
	local test = ns.RuleTest("plate:" .. ROW)
	city = true
	ns.plates.friendWants.at = -math.huge
	factsNow = setmetatable({}, { __index = function(_, k) return k == "place" and "city" or k == "city" or nil end })
	local ok, now2 = pcall(function() return test and test(factsNow) and true or false end)
	local _, _, players = ns.plates.FriendWants("Cities")
	Check(test ~= nil and ok and players == now2, ("rule '%s' in a city: plates only if it's true now (%s)"):format(t[1], tostring(now2)))
end

print(("%d passed, %d failed (%s)"):format(good, bad, client))
if bad > 0 then os.exit(1) end
