-- Combat Text Style page's Experimental notice (offline, Lua 5.1 via
-- Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/combattextwarn.lua < /dev/null
-- Back at the top of the page (2026-11-20): our numbers can take someone
-- else's damage for yours. Checked on each client: the page builds with
-- Experimental on it (a skull since 2026-12-28), its name and the notice in its tip. Says PASS or FAIL per check.
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")

-- (The page is made on first open, Options.lua's lazyPages: made now. A skull by the page's switch.)
for _, entry in ipairs(wow and ns.lazySettingsPages or {}) do
	if entry.name == "Combat Text Style" and not entry.made then pcall(entry.Make, "combattextwarn test") end
end
local mark = ns.combatTextPage and ns.combatTextPage.mark
Check(client .. ": Experimental's skull is on the page", mark and mark.skull ~= nil)
local tip = {}
-- luacheck: push ignore 122
local set, add = GameTooltip.SetText, GameTooltip.AddLine
GameTooltip.SetText = function(_, text) tip[1] = text end
GameTooltip.AddLine = function(_, text) tip[#tip + 1] = text end
if mark then mark:GetScript("OnEnter")(mark) end
GameTooltip.SetText, GameTooltip.AddLine = set, add
-- luacheck: pop
Check(client .. ": its name and the notice are in its tip", tip[1] == "Experimental" and tip[2] == "You may see other people's damage as your own.",
	table.concat(tip, " | "))
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
