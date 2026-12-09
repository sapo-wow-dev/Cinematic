-- The made-up people in Cinematic's demos and previews carry lore names, the
-- user's pick 2026-12-08: the Heal Vision demo's party and the Duel Vision
-- demo (Profiles/ShowMe.lua), and the raid frame preview (Style/RaidStyle.lua).
-- Each name with its lore class, and the old invented names gone from the code
-- and every language file.
--   python -I Tools/offline/run.py Tools/offline/demonames.lua
-- Exit 1 on any problem.

local function Read(path)
	local file = assert(io.open(path, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end

local problems = 0
local function Fail(text)
	problems = problems + 1
	print("FAIL " .. text)
end

local LORE = { Thrall = "SHAMAN", Anduin = "PRIEST", Sylvanas = "HUNTER", Valeera = "ROGUE", Jaina = "MAGE",
	Varian = "WARRIOR", Uther = "PALADIN", ["Gul'dan"] = "WARLOCK", Malfurion = "DRUID", Darion = "DEATHKNIGHT",
	Chen = "MONK" }

local showMe = Read("Profiles/ShowMe.lua")
local party = showMe:match("local HEAL_PARTY = (%b{})")
if not party then
	Fail("ShowMe.lua: no HEAL_PARTY")
else
	local count, members = 0, {}
	for name, class in party:gmatch('{ "([^"]+)", "(%u+)" }') do
		count = count + 1
		members[count] = class
		if LORE[name] ~= class then Fail(("Heal party: %s as %s"):format(name, class)) end
	end
	if count ~= 5 then Fail("Heal party: " .. count .. " members, want 5") end
	-- (A real party: the one taking the hits is a tank, and a healer is in it,
	-- the user 2026-12-08: "theres no tank in here".)
	local TANKS = { WARRIOR = true, PALADIN = true, DRUID = true, DEATHKNIGHT = true, MONK = true,
		DEMONHUNTER = true }
	local HEALERS = { PRIEST = true, PALADIN = true, DRUID = true, SHAMAN = true, MONK = true, EVOKER = true }
	local hurt = tonumber(showMe:match("local HEAL_HURT = (%d+)"))
	if not (hurt and TANKS[members[hurt]]) then Fail("Heal party: the one hurt isn't a tank: " .. tostring(hurt)) end
	local healer
	for i, class in ipairs(members) do
		if i ~= hurt and HEALERS[class] then healer = true end
	end
	if not healer then Fail("Heal party: no healer") end
end
local duel = showMe:match("local DUEL_SIDES = (%b{})")
local duelNames = {}
for name, class in (duel or ""):gmatch('name = "([^"]+)", class = "(%u+)"') do
	duelNames[#duelNames + 1] = name
	if LORE[name] ~= class then Fail(("Duel: %s as %s"):format(name, class)) end
end
if #duelNames ~= 2 then Fail("Duel: " .. #duelNames .. " sides, want 2") end

local raid = Read("Style/RaidStyle.lua")
local classes, names = {}, {}
for each in (raid:match("local CLASSES = (%b{})") or ""):gmatch('"(%u+)"') do classes[#classes + 1] = each end
for each in (raid:match("local NAMES = (%b{})") or ""):gmatch('"([^"]+)"') do names[#names + 1] = each end
if #names ~= #classes or #names == 0 then Fail(("Raid preview: %d names for %d classes"):format(#names, #classes)) end
for i, name in ipairs(names) do
	if LORE[name] ~= classes[i] then Fail(("Raid preview: %s as %s"):format(name, tostring(classes[i]))) end
end

local OLD = { "Vedeth", "Lumen", "Ashka", "Sly", "Maketh", "Dravin", "Oakhorn", "Tidra", "Grimm", "Pell" }
local files = { "Profiles/ShowMe.lua", "Style/RaidStyle.lua" }
for _, locale in ipairs({ "deDE", "esES", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
	files[#files + 1] = "Locales/" .. locale .. ".lua"
end
for _, path in ipairs(files) do
	local text = Read(path)
	for _, name in ipairs(OLD) do
		if text:find('"' .. name .. '"', 1, true) then Fail(path .. ": still has " .. name) end
	end
end

-- (Tools/prerelease.py's judge: no PASS lines, so an all-passed end.)
print(problems == 0 and "demo names: all passed" or (problems .. " problem(s)"))
os.exit(problems == 0 and 0 or 1)
