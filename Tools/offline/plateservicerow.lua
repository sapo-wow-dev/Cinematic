-- The Nameplates page's Service NPCs row (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/plateservicerow.lua < /dev/null
-- A unit row under Friendly NPCs (2026-12-11): friendly and neutral NPCs whose
-- title fits a kind ticked on Names > Friendly NPCs keep their whole plate up,
-- whatever Friendly NPCs says. Checks, each client: it's a plate unit row, off
-- to start, on the Friendly NPCs tab, turns friendly NPC plates on in the game's
-- options; PlateGuild's ns.PlateServiceUnit (a vendor yes, a guard no, a
-- kind unticked no, Your class only, the Names tab off still yes); a plate's
-- alpha with the row up (vendor 1, guard 0, a hostile mob with a vendor's
-- title 0); its title read once per unit however often the plate is asked;
-- and with the row off, no title read at all. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- A function's upvalue by name, looked for down the functions it holds.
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
	return false
end

local function RunClient(client, toc)
	print("== " .. client .. " " .. toc)
	local now = 1000
	-- [unit] = { title, kind }; reads: tooltip reads per unit.
	local world = {
		nameplate1 = { title = "Repair Vendor", kind = "FriendlyNPCs", npc = 101 },
		nameplate2 = { title = nil, kind = "FriendlyNPCs", npc = 102 }, -- (a guard: level line)
		nameplate3 = { title = "Repair Vendor", kind = "EnemyNPCs", npc = 103 }, -- (hostile: never this row)
		nameplate4 = { title = "Mage Trainer", kind = "FriendlyNPCs", npc = 104 },
		nameplate5 = { title = "Innkeeper", kind = "NeutralNPCs", npc = 105 },
	}
	local reads = {}
	local ns = dofile("Tools/offline/load.lua")(client, toc, function()
		GetTime = function() return now end
		InCombatLockdown = function() return false end
		UnitAffectingCombat = function() return false end
		UnitPlayerControlled = function() return false end
		-- (Made once: the stand-in's own strings would count as the row's garbage.)
		for unit, u in pairs(world) do u.guid = "Creature-0-0-0-0-" .. u.npc .. "-" .. unit end
		UnitGUID = function(unit)
			local u = world[unit]
			return u and u.guid or nil
		end
		C_TooltipInfo = C_TooltipInfo or {}
		C_TooltipInfo.GetUnit = function(unit)
			reads[unit] = (reads[unit] or 0) + 1
			local u = world[unit]
			if not u then return nil end
			return { lines = { { leftText = unit }, { leftText = u.title or "Level 30 Humanoid" } } }
		end
		LEVEL = "Level"
		UnitClass = function() return "Druid", "DRUID", 11 end
		LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druid", MAGE = "Mage" }
		LOCALIZED_CLASS_NAMES_FEMALE = { DRUID = "Druid", MAGE = "Mage" }
	end)
	if not ns then
		Check("loads", false)
		return
	end
	-- (Its rows by their ticks alone, not by the game's own options: Respect Blizzard setting off, Friendly NPCs' box too.)
	ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs, ns.db.followEnemyNames, ns.db.followFriendlyNames,
	ns.db.followFriendlyNPCNames = false, false, false, false, false, false
	ns.db.npcTitles = nil -- (titles read afresh: none saved)

	-- The row itself ---------------------------------------------------------
	local listed = false
	for _, row in ipairs(ns.PLATE_UNIT_ROWS) do if row == "ServiceNPCs" then listed = true end end
	Check("ServiceNPCs is a plate unit row", listed)
	Check("off to start: Always, In combat, Open world", ns.DEFAULTS.plateAlwaysServiceNPCs == false
		and ns.DEFAULTS.plateCombatServiceNPCs == false and ns.DEFAULTS.plateCinematicServiceNPCs == false)
	ns.db["tabOn:Nameplates:FriendlyNPCs"] = false
	Check("its tab is the Friendly NPCs tab", ns.PlateTabOff("ServiceNPCs") == true and ns.PlateTabOff("FriendlyNPCs") == true)
	ns.db["tabOn:Nameplates:FriendlyNPCs"] = true
	ns.db["tabOn:Nameplates:Friendly"] = false
	Check("not the Friendly tab (players': its own switch)", ns.PlateTabOff("ServiceNPCs") == false
		and ns.PlateTabOff("Friends") == true)
	ns.db["tabOn:Nameplates:Friendly"] = true
	Check("the page's settings switch knows it", ns.HasPlateSettings("ServiceNPCs") == true)
	SetCVar("nameplateShowFriendlyNPCs", "0")
	ns.EnablePlateRow("ServiceNPCs")
	local ours = (ns.chardb or ns.db).cvarsOurs or {}
	Check("ticked: friendly NPC plates on in the game's options", ours.nameplateShowFriendlyNPCs == "1",
		tostring(ours.nameplateShowFriendlyNPCs))

	-- Which NPCs it takes (PlateGuild) ----------------------------------------
	local plates = {}
	for unit in pairs(world) do
		plates[unit] = CreateFrame("Frame")
		plates[unit].UnitFrame = CreateFrame("Frame")
		plates[unit].namePlateUnitToken = unit
	end
	-- (Its own Kinds, plateService<kind>: the Names ticks set the other way
	-- round, to show they don't count here.)
	-- (Every plate kind starts unticked while Names' start ticked, all but Other
	-- titles and Quest givers since 2026-12-25: titles by Names, plates only by
	-- choice, the user, 2026-12-11.)
	local kindsOff, namesOn = {}, 0
	for _, kind in ipairs({ "Vendor", "Repair", "Trainer", "Profession", "Flight", "Inn", "Bank", "Stable", "Other",
		"Quest", "Questie" }) do
		if ns.DEFAULTS["plateService" .. kind] ~= false then kindsOff[#kindsOff + 1] = kind end
		if ns.DEFAULTS["nameService" .. kind] == true then namesOn = namesOn + 1 end
	end
	Check("own Kinds: every one off to start, Names' eight on", #kindsOff == 0 and namesOn == 8,
		("not off: %s; Names on: %d"):format(table.concat(kindsOff, " "), namesOn))
	Check("no copy from Names' ticks (an old setup starts unticked too)", ns.PlateServiceKindsFromNames == nil)
	ns.db.plateServiceRepair, ns.db.plateServiceVendor, ns.db.plateServiceTrainer = true, true, true
	ns.db.plateServiceInn, ns.db.plateServiceQuest, ns.db.plateServiceClassOnly = true, false, true
	ns.db.nameServiceRepair, ns.db.nameServiceVendor, ns.db.nameServiceTrainer = false, false, false
	ns.db.nameServiceInn, ns.db.nameServiceClassOnly = false, false
	ns.ServiceKindsChanged()
	Check("a repair vendor: yes (Names' Vendors and Repair unticked)",
		ns.PlateServiceUnit(plates.nameplate1, "nameplate1") == true)
	Check("a guard (no title): no", ns.PlateServiceUnit(plates.nameplate2, "nameplate2") == false)
	Check("another class's trainer, its own Your class only: no (Names' off)",
		ns.PlateServiceUnit(plates.nameplate4, "nameplate4") == false)
	Check("a neutral innkeeper: yes", ns.PlateServiceUnit(plates.nameplate5, "nameplate5") == true)
	ns.db.plateServiceRepair, ns.db.plateServiceVendor = false, false
	ns.db.nameServiceRepair, ns.db.nameServiceVendor = true, true
	ns.ServiceKindsChanged()
	Check("its Repair and Vendors unticked: the vendor no (Names' ticked)",
		ns.PlateServiceUnit(plates.nameplate1, "nameplate1") == false)
	-- (The Names row's ticks count only with its page and tab on: a fresh
	-- install's stand-in has every page off, c3a12ff4.)
	ns.db.handleNames, ns.db["tabOn:Nameplates:NamesService"] = true, true
	ns.ServiceKindsChanged()
	Check("...and the Names row still takes it", ns.PlateServiceMatch(plates.nameplate1, "nameplate1") == true,
		("MasterOff %s"):format(tostring(ns.MasterOff("nameServiceVendor"))))
	ns.db.plateServiceRepair, ns.db.plateServiceVendor = true, true
	ns.ServiceKindsChanged()
	ns.db["tabOn:Nameplates:NamesService"] = false
	Check("the Names tab off: still yes (its own ticks, read as saved)",
		ns.PlateServiceUnit(plates.nameplate1, "nameplate1") == true)
	ns.db["tabOn:Nameplates:NamesService"] = true

	-- A plate's alpha with the row up -----------------------------------------
	local PlateAlphas = Find(ns.DescribePlateNameKept, "PlateAlphas")
	local unitRowLevel = PlateAlphas and Find(PlateAlphas, "unitRowLevel")
	Check("found PlateAlphas and the rows' levels", PlateAlphas ~= nil and unitRowLevel ~= nil)
	if not (PlateAlphas and unitRowLevel) then return end
	SetUp(PlateAlphas, "platesForced", true)
	SetUp(PlateAlphas, "PlateKind", function(unit) return world[unit] and world[unit].kind end)
	SetUp(PlateAlphas, "IsTarget", function() return false end)
	SetUp(PlateAlphas, "PersonalPlate", function() return nil end)
	C_NamePlate.GetNamePlateForUnit = function(unit) return plates[unit] end
	ns.plates.level = 0
	for key in pairs(unitRowLevel) do unitRowLevel[key] = 0 end
	local function Alpha(unit)
		now = now + 0.001
		local alpha, body = PlateAlphas(unit, plates[unit])
		return (alpha or 0) * (body or 0)
	end
	-- Row off: no title read for it.
	for unit in pairs(reads) do reads[unit] = 0 end
	ns.ServiceKindsChanged()
	for _ = 1, 20 do Alpha("nameplate1") Alpha("nameplate2") end
	local offReads = (reads.nameplate1 or 0) + (reads.nameplate2 or 0)
	Check("row off: vendor's plate down", Alpha("nameplate1") < 0.05)
	Check("row off: no title read for it", offReads == 0, offReads .. " reads")
	-- Row up.
	unitRowLevel.ServiceNPCs = 1
	Check("row up: the vendor's plate up", Alpha("nameplate1") > 0.95, ("%.2f"):format(Alpha("nameplate1")))
	Check("row up: the guard's plate down", Alpha("nameplate2") < 0.05, ("%.2f"):format(Alpha("nameplate2")))
	Check("row up: a hostile mob with a vendor's title down", Alpha("nameplate3") < 0.05)
	Check("row up: the neutral innkeeper's plate up", Alpha("nameplate5") > 0.95)
	Check("row up: another class's trainer down", Alpha("nameplate4") < 0.05)
	-- Cost: the title read once per unit, however often the plate is asked.
	for unit in pairs(world) do reads[unit] = 0 end
	plates.nameplate1, plates.nameplate2 = CreateFrame("Frame"), CreateFrame("Frame") -- (fresh plates: read anew)
	plates.nameplate1.UnitFrame, plates.nameplate2.UnitFrame = CreateFrame("Frame"), CreateFrame("Frame")
	ns.db.npcTitles = nil
	for _ = 1, 200 do Alpha("nameplate1") Alpha("nameplate2") end
	Check("200 asks a plate: the vendor's title read once", (reads.nameplate1 or 0) == 1, reads.nameplate1)
	Check("200 asks a plate: the guard's read once", (reads.nameplate2 or 0) == 1, reads.nameplate2)
	-- Garbage per ask: 5000 asks against 1000, the row up. (A first round
	-- grows a few tables once, ~3 KB whatever the count: not per ask.)
	local function Garbage(asks)
		collectgarbage("collect")
		collectgarbage("stop")
		local before = collectgarbage("count")
		for _ = 1, asks / 2 do Alpha("nameplate1") Alpha("nameplate2") end
		local kb = collectgarbage("count") - before
		collectgarbage("restart")
		return kb
	end
	local few, many = Garbage(1000), Garbage(5000)
	Check("plate asks with the row up: no garbage per ask", many - few < 0.5,
		("1000 asks %.1f KB, 5000 asks %.1f KB"):format(few, many))

	-- The why lines name it.
	unitRowLevel.ServiceNPCs = 1
	local whyOk = pcall(ns.PlatesWhy)
	Check("/cine why runs with the row up", whyOk)
end

RunClient("forever", "Cinematic.toc")
RunClient("retail", "Cinematic.toc")
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
