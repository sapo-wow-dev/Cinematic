-- DaylightUI's chat bubble copies are searched for in the dev copy only: just our addon tests read
-- what the search finds (fix card Tools/audits/2026-12-28-daylight-bubble-search.md). Run with each:
--   python -I Tools/offline/run.py Tools/offline/dlbubblesrelease.lua [forever|retail] Cinematic.toc < /dev/null
--   python -I Tools/offline/run.py Tools/offline/dlbubblesrelease.lua [forever|retail] CinematicDev.toc < /dev/null
-- luacheck: ignore 111 112 113 121 122
-- (The client first: the release run gives each test only that, Tools/prerelease.py CLIENT_ARG.)
local client = arg and arg[1] or "forever"
local toc = arg and arg[2] or "Cinematic.toc"
local ns, wow = dofile("Tools/offline/load.lua")(client, toc)
local dev = toc == "CinematicDev.toc"

local fails = 0
local function Check(name, ok)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name)
end
Check("the dev copy knows it is one, the release that it isn't", (ns.isDev and true or false) == dev)

-- The scanners its chat part adds, run with a bubble and its copy up.
rawset(_G, "DaylightUI", { Get = function() end, GetModule = function() end })
local loaded, IsLoaded = { DaylightUI = true, DaylightUI_Chat = true }, C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(addon) return loaded[addon] or IsLoaded(addon) end
wow.Fire("ADDON_LOADED", "DaylightUI")
local scanners, AddScanner = {}, ns.AddScanner
ns.AddScanner = function(fn) scanners[#scanners + 1] = fn return AddScanner(fn) end
wow.Fire("ADDON_LOADED", "DaylightUI_Chat")

local walks, asked = 0, 0
local copy = CreateFrame("Frame", nil, nil)
copy.balloon, copy.said = {}, "a line"
rawset(UIParent, "GetChildren", function() walks = walks + 1 return copy end)
rawset(UIParent, "GetNumChildren", function() return 1 end)
rawset(_G, "C_ChatBubbles", { GetAllChatBubbles = function() asked = asked + 1 return { {} } end })
for _, Scan in ipairs(scanners) do Scan() end

Check("its chat part's own scanner is still added", #scanners >= 1)
if dev then
	Check("dev: the search finds the copy", walks == 1 and ns.IsLeftAloneFrame(copy))
else
	Check("release: no search (no bubbles asked for, no walk)", asked == 0 and walks == 0)
	Check("release: the copy isn't marked", not ns.IsLeftAloneFrame(copy))
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
