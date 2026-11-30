-- The Minimap page's Dot names tab only where the cursor sweep finds dots
-- (Options.lua's Minimap panel), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/dotnamestab.lua [forever|retail] < /dev/null
-- Elsewhere (retail, and clients whose minimap sweep the game answers) its
-- ticks did nothing, and the tab was built anyway: the release review,
-- 2026-11-30. PASS or FAIL.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
if ns.MakeLazyPages then ns.MakeLazyPages("dotnamestab test") end
local rows = ns.minimapTabRows
Check(rows ~= nil and rows.subButtons ~= nil, "the Minimap page's tabs made")
local byCursor = not ns.CanSweepMinimap() and ns.CanRevealQuestsOnly() and ns.CanCursorSweepMinimap
	and ns.CanCursorSweepMinimap() and true or false
local hasTab = rows and rows.subButtons and rows.subButtons[3] ~= nil or false
print(("%s: the cursor sweep finds dots here: %s; Dot names tab: %s"):format(client, tostring(byCursor), tostring(hasTab)))
Check(hasTab == byCursor, "the Dot names tab where, and only where, the cursor sweep finds dots")
Check(rows and rows.subButtons and rows.subButtons[1] ~= nil and rows.subButtons[2] ~= nil,
	"Reveal and Keep Open tabs on every client")
if client == "retail" then Check(not hasTab, "retail: no Dot names tab") end
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
