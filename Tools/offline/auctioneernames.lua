-- Auctioneers by their name (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/auctioneernames.lua < /dev/null
-- An auctioneer has no title ("Auctioneer Tolon", line 2 "Level 50", run
-- qf223), so Service NPCs' Bankers and auctioneers goes by the name
-- (PlateGuild's PlateAuctioneer, a player 2026-12-11). Each client in
-- English, and Forever in every language: the Names row (PlateServiceMatch:
-- its name shown), the Nameplates row (PlateServiceUnit) and the Name Style
-- row (PlateServiceKind) take an auctioneer, with the tick and not without;
-- an NPC the game left in English too; a banker still goes by its title; a
-- guard and a surname with "bank" in it (Rybrad Coldbank) never; a name the
-- game doesn't have yet is asked again; the name read once a unit.
-- luacheck: push ignore 111 112 113 121 122 212
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- (An auctioneer's name and a banker's title in each language. Names from the
-- game's own lists; itIT and ptBR: no list to check them by, the usual word.)
local WORDS = {
	enUS = { "Auctioneer Tolon", "Banker" },
	frFR = { "Commissaire-priseur Tolon", "Banquier" },
	deDE = { "Auktionator Tolon", "Bankier" },
	esES = { "Subastadora Jaxon", "Banquero" },
	esMX = { "Subastador Tolon", "Banquero" },
	itIT = { "Banditore Tolon", "Banchiere" },
	ptBR = { "Leiloeiro Tolon", "Banqueiro" },
	ruRU = { "Аукционер Толон", "Банкир" },
	koKR = { "경매인 톨론", "은행원" },
	zhCN = { "拍卖师图尔伦", "银行职员" },
	zhTW = { "拍賣師圖爾倫", "銀行員" },
}

local function Run(client, locale)
	local at = client .. " " .. locale .. ": "
	local words = WORDS[locale]
	local world = {
		nameplate1 = { name = words[1] },
		nameplate2 = { name = "Olivia Burnside", title = words[2] },
		nameplate3 = { name = "Stormwind City Guard" },
		nameplate4 = { name = "Rybrad Coldbank" },
		nameplate5 = { name = "Auctioneer Wabang" },
		nameplate6 = { name = "Unknown" },
	}
	local asked = {}
	local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
		GetLocale = function() return locale end
		UNKNOWNOBJECT = "Unknown"
		LEVEL = "Level"
		UnitPlayerControlled = function() return false end
		UnitGUID = function(unit)
			return world[unit] and "Creature-0-0-0-0-" .. (900 + tonumber(unit:match("%d+"))) .. "-" .. unit or nil
		end
		UnitName = function(unit)
			asked[unit] = (asked[unit] or 0) + 1
			return world[unit] and world[unit].name or "You"
		end
		C_TooltipInfo = C_TooltipInfo or {}
		C_TooltipInfo.GetUnit = function(unit)
			local u = world[unit]
			return u and { lines = { { leftText = u.name }, { leftText = u.title or "Level 50" } } } or nil
		end
	end)
	if not ns then return Check(at .. "loads", false) end
	Check(at .. "in its language", ns.locale == locale, ns.locale)
	local db = ns.db
	db.npcTitles = nil
	db.handlePlates, db.handleNames, db["tabOn:Nameplates:NamesService"] = true, true, true
	for _, kind in ipairs(ns.SERVICE_KINDS) do
		db["nameService" .. kind.key], db["plateService" .. kind.key] = false, false
	end
	db.nameServiceIcons, db.nameServiceQuestie, db.plateServiceQuestie = false, false, false
	local plates = {}
	for unit in pairs(world) do
		plates[unit] = CreateFrame("Frame")
		plates[unit].UnitFrame, plates[unit].namePlateUnitToken = CreateFrame("Frame"), unit
	end
	-- What the three rows say of a unit: "names/by name plates style".
	local function Say(unit)
		local match, byName = ns.PlateServiceMatch(plates[unit], unit)
		return ("%s/%s %s %s"):format(tostring(match), tostring(byName or false),
			tostring(ns.PlateServiceUnit(plates[unit], unit)), tostring(ns.PlateServiceKind(plates[unit], unit)))
	end
	local NONE, NAME, TITLE = "false/false false nil", "true/true true Bank", "true/false true Bank"
	local function Is(what, unit, want) Check(at .. what, Say(unit) == want, Say(unit)) end

	Is("unticked: no auctioneer", "nameplate1", NONE)
	db.nameServiceOther, db.plateServiceOther = true, true
	ns.ServiceKindsChanged()
	Is("Other titles alone: no auctioneer", "nameplate1", NONE)
	db.nameServiceBank, db.plateServiceBank = true, true
	ns.ServiceKindsChanged()
	Is("ticked: the auctioneer, by name", "nameplate1", NAME)
	Is("ticked: one left in English", "nameplate5", NAME)
	Is("a banker, by title", "nameplate2", TITLE)
	Is("a guard: no", "nameplate3", NONE)
	Is("a surname with bank in it: no", "nameplate4", NONE)
	-- The two pages' ticks apart.
	db.plateServiceBank = false
	ns.ServiceKindsChanged()
	Is("the Nameplates row's unticked: the Names row's only", "nameplate1", "true/true false Bank")
	db.nameServiceBank, db.plateServiceBank = false, true
	ns.ServiceKindsChanged()
	Is("the Names row's unticked: the Nameplates row's only", "nameplate1", "false/false true nil")
	db.nameServiceBank = true
	db["tabOn:Nameplates:NamesService"] = false
	Is("the Names tab off: the Nameplates row's only", "nameplate1", "false/false true nil")
	db["tabOn:Nameplates:NamesService"] = true
	db.nameServiceIcons = true
	ns.ServiceKindsChanged()
	Is("Icons ticked: still its name", "nameplate1", NAME)
	db.nameServiceIcons = false
	-- A name that comes late, and a plate given another unit.
	Is("name not known yet: no", "nameplate6", NONE)
	world.nameplate6.name = words[1]
	Is("...then known: yes", "nameplate6", NAME)
	plates.nameplate3 = plates.nameplate1
	Is("the auctioneer's plate given to a guard: no", "nameplate3", NONE)
	plates.nameplate3 = nil
	-- Cost: the name read once a unit, no garbage an ask.
	asked = {}
	ns.ServiceKindsChanged()
	local function Garbage(asks)
		collectgarbage("collect")
		collectgarbage("stop")
		local before = collectgarbage("count")
		for _ = 1, asks do
			ns.PlateServiceMatch(plates.nameplate1, "nameplate1")
			ns.PlateServiceUnit(plates.nameplate4, "nameplate4")
		end
		local kb = collectgarbage("count") - before
		collectgarbage("restart")
		return kb
	end
	Garbage(10)
	local few, many = Garbage(1000), Garbage(5000)
	Check(at .. "the name read once a unit", asked.nameplate1 == 1 and asked.nameplate4 == 1,
		tostring(asked.nameplate1) .. ", " .. tostring(asked.nameplate4))
	print(("     %s1000 asks %.1f KB, 5000 asks %.1f KB"):format(at, few, many))
end

Run("forever", "enUS")
Run("retail", "enUS")
for _, locale in ipairs({ "frFR", "deDE", "esES", "esMX", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	Run("forever", locale)
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
