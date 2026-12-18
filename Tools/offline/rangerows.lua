-- Range Vision rows (the user, 2026-12-18; Tools/range-rows-plan.md): a page that starts with
-- one row and adds a row of any type, each row's Show in under it, a master Show in, and
-- a "Not running" reason on a row that would do nothing.
--   python -I Tools/offline/run.py Tools/offline/rangerows.lua [forever|retail]
-- luacheck: push ignore 111 112 113 121 122
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, Check = env.ns, env.Check
C_Texture.GetAtlasInfo = function(atlas) -- (the game's art measured: numbers, as the looks read them)
	return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7, width = 40, height = 60 }
end
env.EventMode()
ns.IsCineModeOn = function() return false end
ns.db.handleRangeHint = true
for _, choice in ipairs(ns.RANGE_LOOK_CHOICES) do ns.db[choice.key] = "none" end
ns.db.rangeLookSelfHighlight = false
local function List() return table.concat(ns.RangeRowList(), ",") end

-- A new player: Under you, on its default.
ns.db.rangeLookYou = "trail:dots"
Check(List() == "You", "a page starts with one row, Under you (" .. List() .. ")")

-- Add a row of each type: the first free slot, on a look no row holds.
local added = {}
for _, type in ipairs(ns.RANGE_TYPES) do
	local before = #ns.RangeRowList()
	local slot = ns.RangeRowAdd(type)
	added[type] = slot
	Check(slot ~= nil and ns.RangeRowListed(slot) and #ns.RangeRowList() == before + 1, "Add row " .. type .. ": " .. tostring(slot) .. " listed")
end
Check(added.You == "You2" and added.Plate == "Plate" and added.Self == "Self" and added.Sound == "Sound",
	"a type with no row yet gets its first slot, one with a row its next")
Check(List() == "You,You2,Self,Plate,Frame,Edge,Camera,Click,Sound", "rows list by type, then slot (" .. List() .. ")")
-- Added rows start on a look no row holds: not greyed.
for _, slot in ipairs(ns.RangeRowList()) do
	local reason = ns.RangeRowStatus(slot)
	Check(reason == nil or slot == "Sound", "an added " .. slot .. " runs (" .. tostring(reason) .. ")")
end

-- The cap: twelve rows in all.
for _ = 1, 8 do ns.RangeRowAdd("You") end
Check(#ns.RangeRowList() == ns.RANGE_MAX_ROWS and ns.RANGE_MAX_ROWS == 12, "twelve rows is the most (" .. #ns.RangeRowList() .. ")")
Check(ns.RangeRowAdd("Plate") == nil, "a thirteenth: nothing added")
for _, slot in ipairs({ "You3", "You4", "You5", "You6", "You7", "Plate2", "Frame2", "Camera2", "Edge2" }) do ns.RangeRowRemove(slot) end

-- Conflicts: the same look twice. The first row keeps it, the second says why.
ns.db.rangeLookPlate = "arrows"
ns.db.rangeCopyPlate2 = true
ns.db.rangeLookPlate2 = "arrows"
Check(ns.RangeRowStatus("Plate") == nil, "two rows on one look: the first one runs")
local reason, other = ns.RangeRowStatus("Plate2")
Check(reason == "same" and other == "Plate", "the second says the first has it (" .. tostring(reason) .. ", " .. tostring(other) .. ")")
Check(ns.RangeRowStatus("Self2") == "once", "a second Self highlight never runs")
ns.db.rangeLookPlate2 = "none"
Check(ns.RangeRowStatus("Plate2") == "none", "a row on None says to pick a look")

-- Remove: a first row goes to None, the other settings stay.
ns.db.rangePlaceWhenPlate = "in"
ns.RangeRowRemove("Plate")
Check(ns.db.rangeLookPlate == "none" and ns.db.rangePlaceWhenPlate == "in" and not ns.RangeRowListed("Plate"),
	"x on a first row: its look to None, its When kept")
ns.RangeRowRemove("Plate2")
Check(ns.db.rangeCopyPlate2 == nil and ns.db.rangeLookPlate2 == nil, "x on an added row: put back as never added")

-- The master: off to start, ANDed with each row's own.
Check(ns.DEFAULTS.rangeAllAlways == true and ns.CINE_SHOW_SETTING["range:all"] == "rangeAllAlways"
	and ns.RANGE_ALL_ROW == "range:all", "the master Show in row: Always to start")

-- The page.
GetCVar = function() return "1" end -- (the game's Self Highlight is there)
if ns.MakeLazyPages and ns.SettingsPageCanvas then
	ns.MakeLazyPages("rangerows", { { canvas = ns.SettingsPageCanvas("Range Vision") } })
end
local rows, subs = ns.rangePlaceRows or {}, ns.rangePlaceSubs or {}
Check(subs.You and subs.Sound3 and subs.All and ns.rangePlaceMaster, "each row has its Show in pill, and there is an All rows one")
ns.rangePlaceLayout()
Check(rows.You.name:IsShown() and subs.You.pill:IsShown() and not rows.Plate.name:IsShown() and not subs.Plate.pill:IsShown(),
	"a listed row shows its name and Show in pill, a row not listed neither")
Check(subs.You.drawer == nil, "Show in not built till a row's pill is clicked")
subs.You.pill:GetScript("OnClick")(subs.You.pill)
Check(subs.You.drawer and subs.You.drawer:IsShown() and subs.You.open, "the pill opens the row's Show in")
subs.You.pill:GetScript("OnClick")(subs.You.pill)
Check(not subs.You.drawer:IsShown(), "and shuts it")
subs.All.pill:GetScript("OnClick")(subs.All.pill)
Check(subs.All.drawer and subs.All.drawer:IsShown(), "the All rows pill opens the master's Show in")
-- Two rows on one look: the second is greyed with its reason.
ns.db.rangeLookEdge = "vignette"
ns.db.rangeCopyEdge2 = true
ns.db.rangeLookEdge2 = "vignette"
ns.rangePlaceLayout()
Check(subs.Edge2.why:IsShown() and (subs.Edge2.why:GetText() or ""):find("Not running") and rows.Edge2.name:GetAlpha() < 1
	and not subs.Edge.why:IsShown() and rows.Edge.name:GetAlpha() == 1, "the second row on a look is greyed and says Not running")
-- The x on a row takes it off the page.
rows.Edge2.copy:GetScript("OnClick")(rows.Edge2.copy)
Check(not rows.Edge2.name:IsShown() and rows.Edge.name:IsShown(), "x takes the row off the page")
env.Done("rangerows")
-- luacheck: pop
