-- NPC titles as the game writes them, each language, and the Service NPCs kinds they fit (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/npctitles.lua frFR < /dev/null
-- (one language a run, no argument: enUS; run several at once.)
-- French flight masters are <Maître des gryphons> on WoW Forever, retail's are "griffons": told by words we never had,
-- they counted as Other titles (bug B248, a player 2026-12-27). npctitles.txt has the real titles of Classic's service
-- NPCs, a line each: language, kinds (checked by hand), the title in English, the title. What it checks:
--   titles   each fits its kinds, no more and no fewer
--   english  a title the game left in English is told in every language, and an English word inside another isn't one
--   kept     a title asked again gives the same answer, the same table (no garbage)
--   flight   a flight master's plate is kept with only Flight masters ticked, and not with it unticked
--   class    Your class only leaves out another class's pet trainer
--   icons    a profession's title gets the icon its English one does
-- luacheck: push ignore 111 112 113 121 122 212
local locale = arg and arg[1] or "enUS"
local failed, passed = 0, 0
local function Check(ok, text)
	if ok then passed = passed + 1 return end
	failed = failed + 1
	print("FAIL " .. locale .. ": " .. text)
end

local titles, first = {}, {}
for line in io.lines("Tools/offline/npctitles.txt") do
	local lang, kinds, english, title = line:match("^(%a%a%a%a)\t(.-)\t(.-)\t(.-)\r?$")
	if lang == (locale == "esMX" and "esES" or locale) then
		titles[#titles + 1] = { kinds = kinds, english = english, title = title }
		first[english] = first[english] or title
	end
end
Check(#titles > 30, "only " .. #titles .. " titles read")

local world = {
	nameplate1 = first["Gryphon Master"] or "Gryphon Master",
	nameplate2 = first["Pet Trainer"] or "Pet Trainer",
	nameplate3 = "Gryphon Master",
}
local ns = dofile("Tools/offline/load.lua")("forever", "Cinematic.toc", function()
	GetLocale = function() return locale end
	LEVEL = "Level"
	UnitPlayerControlled = function() return false end
	UnitClass = function() return "Mage", "MAGE" end
	UnitGUID = function(unit) return world[unit] and "Creature-0-0-0-0-" .. (900 + tonumber(unit:match("%d+"))) .. "-" .. unit or nil end
	UnitName = function() return "Someone" end
	C_TooltipInfo = C_TooltipInfo or {}
	C_TooltipInfo.GetUnit = function(unit)
		return world[unit] and { lines = { { leftText = "Someone" }, { leftText = world[unit] } } } or nil
	end
end)
Check(ns.locale == locale, "its language is " .. tostring(ns.locale))

local function Kinds(title)
	local out = {}
	for key in pairs(ns.TitleKinds("<" .. title .. ">")) do out[#out + 1] = key end
	table.sort(out)
	return table.concat(out, "+")
end
for _, each in ipairs(titles) do
	local got = Kinds(each.title)
	Check(got == each.kinds, ("%s (%s): %s, not %s"):format(each.title, each.english, got, each.kinds))
end

for title, kinds in pairs({ ["Gryphon Master"] = "Flight", ["Wind Rider Master"] = "Flight", Innkeeper = "Inn",
	["Stable Master"] = "Stable", ["Warrior Trainer"] = "Trainer", ["Captain of the Guard"] = "Other",
	["Xswine"] = locale == "enUS" and "Vendor" or "Other", -- (English's own words count anywhere in a title)
	["Xtaxes"] = locale == "enUS" and "Vendor" or "Other" }) do
	Check(Kinds(title) == kinds, ("in English, %s: %s, not %s"):format(title, Kinds(title), kinds))
end
Check(ns.TitleKinds("<Xswine>") == ns.TitleKinds("<Xswine>"), "a title's answer isn't kept")

local db = ns.db
db.npcTitles = nil
db.handlePlates, db.handleNames, db["tabOn:Nameplates:NamesService"] = true, true, true
db.nameServiceIcons, db.nameServiceQuestie, db.nameServiceClassOnly = false, false, false
local function Tick(only)
	for _, kind in ipairs(ns.SERVICE_KINDS) do db["nameService" .. kind.key] = kind.key == only end
	ns.ServiceKindsChanged()
end
local plates = {}
for unit in pairs(world) do
	plates[unit] = CreateFrame("Frame")
	plates[unit].UnitFrame, plates[unit].namePlateUnitToken = CreateFrame("Frame"), unit
end
local function Kept(unit) return (ns.PlateServiceMatch(plates[unit], unit)) end
Tick("Flight")
Check(Kept("nameplate1") == true, "a flight master isn't kept with Flight masters ticked: " .. world.nameplate1)
Check(Kept("nameplate3") == true, "one in English isn't kept")
Tick("Other")
Check(Kept("nameplate1") == false, "a flight master is kept by Other titles: " .. world.nameplate1)
Tick("Trainer")
Check(Kept("nameplate2") == true, "a pet trainer isn't kept with Trainers ticked: " .. world.nameplate2)
db.nameServiceClassOnly = true
ns.ServiceKindsChanged()
Check(Kept("nameplate2") == false, "a mage keeps a pet trainer with Your class only: " .. world.nameplate2)

-- Titles as icons: a profession's own icon, the one its title in English gets (bug B250: the kind's icon for all).
Tick("Profession")
db.nameServiceIcons = true
ns.ServiceKindsChanged()
for _, each in ipairs(titles) do
	if each.kinds:find("Profession") and Kinds(each.english):find("Profession") then
		local got, want = ns.ServiceTitleIcon("<" .. each.title .. ">"), ns.ServiceTitleIcon("<" .. each.english .. ">")
		Check(got and got == want, ("%s (%s): icon %s, not %s"):format(each.title, each.english, tostring(got), tostring(want)))
	end
end
local fish, smith = ns.ServiceTitleIcon("<Fisherman>"), ns.ServiceTitleIcon("<Journeyman Blacksmith>")
Check(fish and smith and fish ~= smith, "fishing and blacksmithing have the same icon: " .. tostring(fish))

print(("%s %s: %d checks passed, %d failed, %d titles"):format(failed == 0 and "PASS" or "FAIL", locale, passed, failed, #titles))
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop
