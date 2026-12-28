-- The Nameplates & Names picture against the game code, in every mix of its buttons (B241, 2026-12-27):
--   python -I Tools/offline/many.py --clients headsplacesmatrix
-- 1. A line's nameplate and name are up in the picture just where Effects.lua's own ShownInFights, KeptHere and NameKeptHere
--    have them up there (reached as upvalues: never a copy of their rules). A battleground always flags you for PvP.
-- 2. In battlegrounds and dungeons the friend is one of your group, unless another friendly line is open.
-- 3. Dungeons & raids in Group members and in Friendly players: one setting; its key leads to Friendly players.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local now, W = 1000, { place = "world" }
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	GetTime = function() return now end
	InCombatLockdown = function() return W.combat or false end
	UnitAffectingCombat = function(unit) return unit == "player" and W.combat or false end
	UnitIsDeadOrGhost = function() return false end
end)
local db, S = ns.db, ns.ShowRow
local checks, fails = 0, 0
local function Check(ok, text, detail)
	checks = checks + 1
	if ok then return end
	fails = fails + 1
	if fails <= 40 then print("FAIL " .. client .. ": " .. text .. (detail ~= nil and (" [" .. tostring(detail) .. "]") or "")) end
end
ns.GetPlaceType = function() return W.place end
ns.GetOptionPlace = function() return W.place ~= "world" and W.place or nil end
ns.InGroup = function() return W.group or false end
ns.IsPvPFlagged = function() return W.flagged or false end
ns.HasTarget = function() return (W.enemy or W.friendly) and true or false end
ns.IsEnemyUnit = function(unit) return unit == "target" and W.enemy or false end
ns.FightLingering = function() return false end
ns.CardPvpFight = function() return W.combat and W.place == "pvp" and "place" or nil end
ns.follow.RowOff = function() return false end
ns.follow.HoldsPlate = function() return false end

-- The game code's own.
local function Upvalue(fn, name, deep)
	for i = 1, 60 do
		local each, value = debug.getupvalue(fn, i)
		if each == nil then break end
		if each == name then return value, fn, i end
	end
	for i = 1, deep and 60 or 0 do
		local each, value = debug.getupvalue(fn, i)
		if each == nil then break end
		if type(value) == "function" then
			local got, at, n = Upvalue(value, name, deep > 1 and deep - 1 or nil)
			if at then return got, at, n end
		end
	end
end
local ShownInFights = assert(Upvalue(ns.plates.NamesOnPlates, "ShownInFights", 1))
local KeptHere = assert(Upvalue(ns.plates.NamesOnPlates, "KeptHere", 1))
local NameKeptHere = assert(Upvalue(ns.plates.NamesOnPlates, "NameKeptHere", 1))
local _, placeOf, placeAt = Upvalue(KeptHere, "placeSuffix", 2)
assert(placeOf, "KeptHere has no placeSuffix")
local _, pvpOf, pvpAt = Upvalue(NameKeptHere, "pvpNamesFight", 2)
assert(pvpOf, "NameKeptHere has no pvpNamesFight")

db.handlePlates, db.handleNames = true, true
ns.BumpSettings()
for _, entry in ipairs(ns.lazySettingsPages) do if entry.name == "Nameplates" then entry.Make("headsplacesmatrix") end end
local P = ns.showPages.Nameplates
local page = P.page
local FIGHTS, TARGETS, PLACES = { "combat", "nocombat" }, { "enemy", "friendly", "none" }, { "world", "instance", "bg" }
-- A mix of the buttons, the pretend game there too.
local function Mix(fight, target, place)
	P.pic.now[1], P.pic.now[2], P.pic.now[3] = fight, target, place
	P.SetMoment("mix")
	P.Paint()
	now = now + 10
	W = { place = ({ "world", "dungeon", "pvp" })[place], combat = fight == 1, enemy = target == 1, friendly = target == 2,
		group = place ~= 1, flagged = place == 3 }
	debug.setupvalue(placeOf, placeAt, ns.PlateSuffix())
	debug.setupvalue(pvpOf, pvpAt, ns.InPvPFight())
	return FIGHTS[fight] .. ", " .. TARGETS[target] .. ", " .. PLACES[place]
end
local function Every(fn)
	for place = 1, 3 do for fight = 1, 2 do for target = 1, 3 do fn(Mix(fight, target, place), fight, target, place) end end end
end

-- To start with: the case the user saw.
Mix(1, 3, 3)
Check(page.Over("Friendly") == "plates", "a battleground fight, nobody targeted: your group's nameplate", page.Over("Friendly"))

-- The real facts, for a row's rule: the game hands these over by events, so put in as it reads them.
local Facts = ns.RuleFactsNow
ns.RuleFactsNow = function()
	local facts = Facts()
	facts.flagged, facts.group, facts.pvpfight = W.flagged or false, W.group or false, W.combat and W.place == "pvp" or false
	facts.bg, facts.instance, facts.world = W.place == "pvp", W.place == "dungeon", W.place == "world"
	facts.combat, facts.enemy, facts.friendly = W.combat, W.enemy, W.friendly
	return facts
end

-- 1.
local HEADS = { plates = { "plate", "Cinematic" }, names = { "name", "Keep" } }
local WAYS = { "Never", "Always", "Combat", "CombatPvP", "InBGs", "InPvP", "Group", "World", "TargetEnemy", "TargetFriendly", "flagged",
	"pvpfight", "combat and bg", "not flagged" }
local LINES = { group = { "GroupMembers", "GroupMembers" }, friends = { "Friends", "Friends" }, enemies = { "Enemies", "Enemies" },
	hostile = { "EnemyNPCs", "HostileNPCs" } }
local function Set(row, side, kind, way)
	S.SetNever(row)
	if way == "Never" then return end
	if way == "Always" then S.SetAlways(row) return end
	if way:find("^%l") then
		db.frameRules = db.frameRules or {}
		db.frameRules[row.key] = way
	else
		db[HEADS[side][1] .. (way == "World" and HEADS[side][2] or way) .. kind] = true
	end
	ns.BumpSettings()
end
local compared, up = 0, 0
for id, kinds in pairs(LINES) do
	for n, side in ipairs({ "plates", "names" }) do
		local line = P.lineOf[id]
		local row, kind = line.rows[side], kinds[n]
		for _, way in ipairs(row and WAYS or {}) do
			-- (A name's rule goes through the game's name settings: the names' ticks alone here.)
			-- (Group members' nameplates have no Grouped tick.)
			if (side == "plates" or not way:find("^%l")) and not (id == "group" and way == "Group" and not row.ticks.group) then
				Set(row, side, kind, way)
				Every(function(mix, fight, _, place)
					-- (In dungeons a friendly kind's plates go by Dungeons & raids: 3.)
					if side == "plates" and place == 2 and (id == "group" or id == "friends") then return end
					local want
					if side == "plates" then
						if fight == 1 then want = ShownInFights(kind) else want = KeptHere(kind) end
					else
						-- (Always and Grouped, the caller's, before the rest: Effects.lua's names wrapper.)
						want = way == "Always" or way == "Group" and W.group or NameKeptHere(kind, fight == 1)
					end
					want = want and true or false
					compared, up = compared + 1, up + (want and 1 or 0)
					Check(S.Up(row, P.facts) == want, ("%s %s on %s: %s"):format(id, side, way, mix), "the game says " .. tostring(want))
				end)
				S.SetNever(row)
			end
		end
	end
end
Check(compared > 1200 and up > 200, "compared", compared .. ", up " .. up)

-- 2.
for id in pairs(LINES) do for _, row in pairs(P.lineOf[id].rows) do S.SetNever(row) end end
S.SetNever(P.lineOf.target.rows.plates)
S.SetNever(P.lineOf.target.rows.names)
local function Friend() return select(2, page.Over("Friendly")) end
Every(function(mix, _, _, place) Check(Friend() == (place == 1 and "friends" or "group"), "who the friend is: " .. mix, Friend()) end)
for _, id in ipairs({ "friends", "fminions", "group" }) do
	P.OpenLine(id)
	Every(function(mix) Check(Friend() == id, id .. " open: " .. mix, Friend()) end)
	P.Open(P.lineOf[id], false)
end
-- (Whoever a line opened stays in the picture: back to the usual one.)
local function Usual() if page.Stand then page.Stand("Friendly", nil) end end
Usual()
S.SetAlways(P.lineOf.group.rows.plates)
-- (A friend you target goes by the Target line alone, at Never here.)
Every(function(mix, _, target, place)
	if place ~= 2 and target ~= 2 then Check((page.Over("Friendly") == "plates") == (place == 3), "Group members Always: " .. mix, page.Over("Friendly")) end
end)
S.SetNever(P.lineOf.group.rows.plates)
S.SetAlways(P.lineOf.friends.rows.plates)
Every(function(mix, _, target, place)
	if place ~= 2 and target ~= 2 then Check(page.Over("Friendly") == "plates", "Friendly players Always covers your group: " .. mix) end
end)

-- 3.
local KEY = "plateInstanceFriends"
-- (The choice as it is in an open line: its bar, by its words.)
local function Bar(id)
	local line = P.lineOf[id]
	P.OpenSide(line, "plates", true)
	P.Layout()
	P.kit.Refresh()
	for _, part in ipairs(line.body and line.body.parts or {}) do
		local bar = rawget(part.frame, "bar")
		if bar and bar.buttons and bar.buttons[1].value == "hide" then return part.frame:IsShown() and bar or nil end
	end
end
local function Picked(id, value)
	for _, button in ipairs(Bar(id).buttons) do if button.value == value then button:GetScript("OnClick")(button) return end end
	Check(false, id .. " has no " .. value)
end
local function Reads(bar) -- (the lit one: its words white)
	bar:Refresh()
	local out
	for _, button in ipairs(bar.buttons) do
		button.words.SetTextColor = function(_, r) if r == 1 then out = button.value end end
	end
	bar:Refresh()
	return out
end
local group, friends = Bar("group"), Bar("friends")
Check(group ~= nil and friends ~= nil and group ~= friends, "Dungeons & raids in both lines", tostring(group) .. ", " .. tostring(friends))
if group and friends then
	Check(#group.buttons == #friends.buttons, "the same choices", #group.buttons .. ", " .. #friends.buttons)
	Check(P.controls[KEY] == friends, "Group members opened first: the key leads to Friendly players")
	Check(group.settingKey == nil and friends.settingKey == KEY, "one id, Friendly players'")
	for _, from in ipairs({ "group", "friends" }) do
		for _, value in ipairs({ "show", "target", "hide" }) do
			local before = {}
			for k, v in pairs(db) do before[k] = v end
			Picked(from, value)
			Check(db[KEY] == value, from .. " picked: saved", db[KEY])
			Check(Reads(group) == value and Reads(friends) == value, from .. " picked " .. value .. ": both read it")
			for k, v in pairs(db) do
				if before[k] ~= v and k ~= KEY and type(v) ~= "table" and not tostring(k):find("^tabOn:Nameplates:Instances") then
					Check(false, from .. " picked " .. value .. " wrote", k)
				end
			end
			P.Open(P.lineOf[from], false)
			Usual()
			S.SetNever(P.lineOf.friends.rows.names)
			S.SetAlways(P.lineOf.group.rows.names)
			S.SetNever(P.lineOf.friends.rows.plates)
			for target = 1, 3 do
				local mix = Mix(2, target, 2)
				local want = (value == "show" or value == "target" and target == 2) and "plates" or "names"
				Check(page.Over("Friendly") == want, value .. " in a dungeon: " .. mix, page.Over("Friendly"))
			end
		end
	end
	P.MakeAll()
	Check(P.controls[KEY] == friends, "all made: still Friendly players")
end
print(("headsplacesmatrix %s: %d checks, %s"):format(client, checks, fails == 0 and "all passed" or fails .. " FAIL"))
if fails > 0 then os.exit(1) end
