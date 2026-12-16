-- /cine debug minimap and the /cine log summary print the game's own settings behind
-- the minimap's quest areas and ? marks (B75). Offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/minimapgamesettings.lua [forever|retail] < /dev/null
-- Pretend CVars and a tracking list: the lines name each CVar, decode the saved
-- mask by the game's filter names, and say plainly whether a QuestPOIs entry
-- exists; a missing CVar, an erroring one and no tracking API all print, none errors.
-- PASS or FAIL lines; exit 1 on a FAIL.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails = 0
local function Check(name, ok, detail)
	print((ok and "PASS " or "FAIL ") .. name .. (ok and "" or (" " .. tostring(detail))))
	if not ok then fails = fails + 1 end
end
local cvars = { questPOI = "1", minimapTrackedInfov4 = "2162728", rotateMinimap = "0" }
GetCVar = function(name)
	if name == "minimapZoom" then error("no such cvar") end
	return cvars[name]
end
Enum = Enum or {}
Enum.MinimapTrackingFilter = { Unfiltered = 0, TaxiNode = 8, Innkeeper = 32, QuestPOIs = 65536, AccountCompletedQuests = 2097152 }
local entries = {
	{ info = { name = "Find Herbs", active = true, spellID = 2383 } },
	{ info = { name = "Quests", active = false }, filter = { filterID = 65536 } },
}
C_Minimap = {
	GetNumTrackingTypes = function() return #entries end,
	GetTrackingInfo = function(i) return entries[i].info end,
	GetTrackingFilter = function(i) return entries[i].filter end,
}
local lines = ns.MinimapGameSettings()
local all = table.concat(lines, "\n")
print(all)
Check("questPOI printed", all:find("questPOI=1", 1, true))
Check("mask decoded", all:find("minimapTrackedInfov4=2162728 = AccountCompletedQuests+Innkeeper+QuestPOIs+TaxiNode", 1, true))
Check("missing cvar says missing", all:find("autoQuestWatch=missing", 1, true))
Check("erroring cvar says error", all:find("minimapZoom=error", 1, true))
Check("entry listed with filter", all:find("Quests=off(65536)", 1, true))
Check("QuestPOIs entry found", all:find("QuestPOIs entry: yes, off", 1, true))
entries[2].filter = nil
Check("no QuestPOIs entry says NONE", table.concat(ns.MinimapGameSettings(), "\n"):find("NONE in the list", 1, true))
C_Minimap = {}
Check("no tracking API still answers", ns.MinimapGameSettings()[2]:find("no tracking API", 1, true))
os.exit(fails > 0 and 1 or 0)
-- luacheck: pop
