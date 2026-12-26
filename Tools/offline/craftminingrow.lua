-- Craft Vision's page for a miner (offline, Lua 5.1; the user, 2026-12-26: "shows blacksmithing when i dont have it"):
--   python -I Tools/offline/run.py Tools/offline/craftminingrow.lua [forever|retail] < /dev/null
-- Smelting plays Blacksmithing's look under its switch, so a miner who is no blacksmith sees that row as
-- Mining, by the game's name; a blacksmith sees Blacksmithing; neither, no row. PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local lines = { 186, 393, 185 } -- (the user's: Mining, Skinning, Cooking)
local function Professions() return 1, 2, nil, nil, 3 end
local function Info(i) return lines[i] == 186 and "Bergbau" or "x", 1, 0, 0, 0, 0, lines[i] end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
_G.GetProfessions, _G.GetProfessionInfo = Professions, Info
_G.GetNumSkillLines, _G.GetSkillLineInfo = function() return 0 end, function() end
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
ns.db.visionsAll, ns.db.craftVision = true, true
ns.MakeLazyPages("craftminingrow")
ns.OpenOptions("Craft Vision")
local page = ns.CraftVisionPageTest
Check("the page is built", page ~= nil)
if page then
	local function Rows(all)
		page.ShowAll(all or false)
		return table.concat(page.State().names, ",")
	end
	local said = Rows()
	Check("miner: Mining and Cooking", said == "Bergbau,Cooking", said)
	Check("...the eye says Mining too", ns.DemoNames.craft_blacksmithing[1] == "Bergbau", ns.DemoNames.craft_blacksmithing[1])
	page.Open("blacksmithing")
	Check("...and a click opens its options", page.State().open == "blacksmithing" and page.State().detail)
	page.Open(nil)
	lines[2] = 164
	said = Rows()
	Check("miner and blacksmith: Blacksmithing", said == "Blacksmithing,Cooking", said)
	lines[1], lines[2] = 393, 393
	said = Rows()
	Check("neither: Cooking alone", said == "Cooking", said)
	said = Rows(true)
	Check("neither, every profession shown: Blacksmithing", said:find("Blacksmithing", 1, true) and not said:find("Bergbau", 1, true), said)
end
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
if fails > 0 then os.exit(1) end
