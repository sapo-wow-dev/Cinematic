-- The Nameplates Friendly tab's Recent allies and TRP3 players rows, and the Names page's
-- tabs mirroring the Nameplates ones (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/plateallyrow.lua < /dev/null
-- 2026-12-15 (the user: Names and Nameplates should have the same tabs and rows but
-- Critters and Dungeons & raids). Checks, each client: the rows are plate unit rows
-- only where the client has them (Recent Allies: Forever; TRP3 players: with Total RP 3),
-- off to start in every box, on the Friendly tab (its switch turns them off), listed by
-- TickedPlateRows once ticked, held back by Respect Blizzard like Group members; a
-- plate's alpha with the Recent allies row up (an ally yes, a stranger no); and the
-- Names page's Enemy tab (id Names) holding Enemy players' names too, the Friendly tab
-- (id NamesPlayers) the friendly ones. PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local function Find(fn, name, depth, seen)
	seen = seen or {}
	if type(fn) ~= "function" or seen[fn] or (depth or 0) > 6 then return nil end
	seen[fn] = true
	for i = 1, 300 do
		local n, v = debug.getupvalue(fn, i)
		if not n then break end
		if n == name then return v, fn, i end
	end
	for i = 1, 300 do
		local n, v = debug.getupvalue(fn, i)
		if not n then break end
		if type(v) == "function" then
			local found, holder, at = Find(v, name, (depth or 0) + 1, seen)
			if found ~= nil then return found, holder, at end
		end
	end
end
local function SetUp(fn, name, value)
	local _, holder, at = Find(fn, name)
	if holder then debug.setupvalue(holder, at, value) return true end
end
local function Listed(list, row)
	for _, each in ipairs(list) do if each == row then return true end end
	return false
end

local function RunClient(client)
	print("== " .. client)
	local world = {
		nameplate1 = { kind = "Friends", ally = true },
		nameplate2 = { kind = "Friends", ally = false },
	}
	local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
		UnitGUID = function(unit) return "Player-0-" .. unit end
	end)
	if not ns then
		Check("loads", false)
		return
	end
	ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs, ns.db.followEnemyNames, ns.db.followFriendlyNames,
	ns.db.followFriendlyNPCNames = false, false, false, false, false, false

	-- The rows: listed where the client has them, off to start -----------------------------
	local on = { RecentAllies = ns.RECENT_ALLIES_ON and true or false, TRP3Players = ns.TRP3_NAMES_ON and true or false }
	for row, has in pairs(on) do
		Check(row .. (has and " is" or " is not") .. " a plate unit row here", Listed(ns.PLATE_UNIT_ROWS, row) == has)
		local off = true
		for _, prefix in ipairs({ "plateAlways", "plateCombat", "plateCombatPvP", "plateCinematic", "plateGroup" }) do
			if ns.DEFAULTS[prefix .. row] ~= false then off = false end
		end
		if has then Check(row .. " off to start in every box", off) end
		Check(row .. " has a line in Respect Blizzard's table", ns.follow.PLATES[row] ~= nil)
		if has then
			-- The Friendly tab's switch turns it off, as Group members'.
			ns.db["tabOn:Nameplates:Friendly"] = false
			Check(row .. ": Friendly tab off turns its row off", ns.PlateTabOff(row) == true)
			ns.db["tabOn:Nameplates:Friendly"] = true
			Check(row .. ": Friendly tab on keeps it", ns.PlateTabOff(row) == false)
			-- Ticked: listed so its game settings are written.
			ns.db.handlePlates = true
			ns.db["plateAlways" .. row] = true
			local seen = {}
			ns.plates.TickedPlateRows(function(kind) seen[kind] = true end, true)
			Check(row .. " ticked: TickedPlateRows lists it", seen[row] == true)
			ns.db["plateAlways" .. row] = false
		end
	end

	-- A plate's alpha with the Recent allies row up -----------------------------------------
	if on.RecentAllies then
		local PlateAlphas = Find(ns.DescribePlateNameKept, "PlateAlphas")
		local unitRowLevel = PlateAlphas and Find(PlateAlphas, "unitRowLevel")
		Check("found PlateAlphas and the rows' levels", PlateAlphas ~= nil and unitRowLevel ~= nil)
		Check("the Recent allies row has a level of its own", unitRowLevel ~= nil and unitRowLevel.RecentAllies ~= nil)
		if PlateAlphas and unitRowLevel then
			local plates = { nameplate1 = CreateFrame("Frame"), nameplate2 = CreateFrame("Frame") }
			for _, plate in pairs(plates) do plate.UnitFrame = CreateFrame("Frame") end
			SetUp(PlateAlphas, "platesForced", true)
			SetUp(PlateAlphas, "PlateKind", function(unit) return world[unit] and world[unit].kind end)
			SetUp(PlateAlphas, "IsTarget", function() return false end)
			SetUp(PlateAlphas, "PersonalPlate", function() return nil end)
			ns.IsRecentAlly = function(unit) return world[unit] and world[unit].ally or false end
			ns.plates.level = 0
			for key in pairs(unitRowLevel) do unitRowLevel[key] = 0 end
			local function Alpha(unit)
				local alpha, body = PlateAlphas(unit, plates[unit])
				return (alpha or 0) * (body or 0)
			end
			Check("row off: the ally's plate down", Alpha("nameplate1") < 0.05)
			unitRowLevel.RecentAllies = 1
			Check("row up: the ally's plate up", Alpha("nameplate1") > 0.95, ("%.2f"):format(Alpha("nameplate1")))
			Check("row up: a stranger's plate down", Alpha("nameplate2") < 0.05, ("%.2f"):format(Alpha("nameplate2")))
			Check("/cine why runs with the row up", pcall(ns.PlatesWhy))
		end
	end

	-- Names' tabs mirror Nameplates': enemy players' names on the Enemy tab (Names) ------------
	ns.db.handleNames = true
	ns.db["tabOn:Nameplates:Names"], ns.db["tabOn:Nameplates:NamesPlayers"] = false, true
	Check("Enemy tab off: Enemy players' names off", ns.NameTabOff("Enemies") == true)
	Check("Enemy tab off: their minions' too", ns.NameTabOff("EnemyMinions") == true)
	Check("Enemy tab off: hostile NPCs' too", ns.NameTabOff("HostileNPCs") == true)
	Check("Enemy tab off: friendly players' names stay on", ns.NameTabOff("Friends") == false)
	ns.db["tabOn:Nameplates:Names"], ns.db["tabOn:Nameplates:NamesPlayers"] = true, false
	Check("Friendly tab off: friendly players' names off", ns.NameTabOff("Friends") == true)
	Check("Friendly tab off: your own name's too", ns.NameTabOff("Self") == true)
	Check("Friendly tab off: Enemy players' names stay on", ns.NameTabOff("Enemies") == false)
	ns.db["tabOn:Nameplates:Names"], ns.db["tabOn:Nameplates:NamesPlayers"] = true, true
end

RunClient("forever")
RunClient("retail")
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
