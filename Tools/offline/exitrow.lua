-- Exit CineMode's Show in row (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/exitrow.lua <forever|retail>
-- Settings > Turns off in: its switches, and your own rule beside them (the
-- row cine:exit, its Always cineExitAlways, counting while exitByRow is on).
-- Since 2026-12-26 the rule adds to the switches (it took their place
-- before; Migrations.lua's cinePageV1 turns the switches off for who had it).
-- Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- Defaults.
Check(ns.DEFAULTS.exitByRow == false, "your own rule: off to start with")
Check(ns.DEFAULTS.cineExitAlways == false, "the row's Always: off to start with")
Check(ns.EXIT_ROW == "cine:exit", "the row's key (" .. tostring(ns.EXIT_ROW) .. ")")

-- The boxes set aside.
local db = ns.db
db.stayInCombat, db.exitByRow = false, false
Check(ns.StaysInCombat() == false, "boxes: In combat ticked exits in fights")
db.exitByRow = true
Check(ns.StaysInCombat() == false, "a rule too: Fights still counts")
db.stayInCombat = true
Check(ns.StaysInCombat() == true, "a rule too, Fights off: CineMode stays in fights")
db.stayWithWindows, db.revealAtNPCs = false, true
for _, name in ipairs({ "SpellBookFrame", "GossipFrame" }) do -- (a window of each kind open)
	_G[name] = CreateFrame("Frame") -- luacheck: ignore 111 113
	_G[name]:Show()
end
Check(ns.WindowsExit() == true and ns.NPCsExit() == true, "a rule too: windows and NPCs still count")
for _, name in ipairs({ "SpellBookFrame", "GossipFrame" }) do _G[name]:Hide() end

-- The row decides.
db.exitByRow, db.cineExitAlways = true, true
Check(ns.ExitRowOn() == true, "row: Always ticked exits everywhere")
db.cineExitAlways = false
Check(ns.ExitRowOn() == false, "row: nothing ticked, no exit")
db.exitByRow, db.cineExitAlways = false, true
Check(ns.ExitRowOn() == false, "boxes: the row counts for nothing")
db.cineExitAlways = false

-- The page: find its controls by setting.
local canvas = ns.settingsCanvases and ns.settingsCanvases.CineMode
Check(canvas ~= nil, "the CineMode page is made")
-- (Its body made on first open since 2026-12-03, lazyPages: made here, as opening it does.)
if canvas then ns.MakeLazyPages("test", { { canvas = canvas } }) end
local found = {}
local function Walk(frame, depth)
	if depth > 30 then return end
	if type(frame.settingKey) == "string" and not found[frame.settingKey] then found[frame.settingKey] = frame end
	for _, child in ipairs({ frame:GetChildren() }) do Walk(child, depth + 1) end
end
if canvas then Walk(canvas, 0) end
for _, exit in ipairs(ns.CINE_EXITS) do
	Check(found[exit[1]] ~= nil, "on the page: " .. exit[2])
end
-- The rule: one row on the page, found by the row's key, "+ Your own rule" till there is one.
local rule
local function WalkRow(frame, depth)
	if depth > 30 then return end
	if rawget(frame, "RowId") and frame.RowId() == ns.EXIT_ROW then rule = rule or frame end
	for _, child in ipairs({ frame:GetChildren() }) do WalkRow(child, depth + 1) end
end
if canvas then WalkRow(canvas, 0) end
Check(rule ~= nil, "your own rule's row is on the page")
if rule then
	db.exitByRow, db.cineExitAlways = false, false
	rule.fit()
	Check(rule.add:IsShown() and not rule.rule:IsShown(), "none: + Your own rule")
	db.exitByRow, db.cineExitAlways = true, true
	rule.fit()
	Check(rule.rule:IsShown() and not rule.add:IsShown(), "one: its words and an x")
end
db.exitByRow, db.cineExitAlways = false, false

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
