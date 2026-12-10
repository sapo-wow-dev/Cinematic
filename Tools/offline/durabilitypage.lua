-- The damaged gear figure's Show in row (durability, Menus & Info, 2026-12-10)
-- with its own rule to start from, "not camera", in place of its two
-- switches (durabilityShow, durabilityHideInCam: Quest tracker's page, then
-- Menus & Info's Show Advanced for a day); and Migrations.lua's
-- ns.DurabilityRowRule turning those switches into the row's rule. Offline,
-- Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/durabilitypage.lua [forever|retail] < /dev/null
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
end)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local db = ns.db

-- 1: the row, in Menus & Info, over the durability figure; the Mouseover
-- page's one row for it (its old extra row gone, the key the same).
local row
for _, item in ipairs(ns.COMBAT_SHOW) do
	if item.key == "durability" then row = item end
end
Check(row ~= nil, "a Show in row durability")
Check(row and row.page == "interface", "in Menus & Info: " .. tostring(row and row.page))
local covers = false
for _, name in ipairs(row and row.frames or {}) do
	if name == "DurabilityFrame" then covers = true end
end
Check(covers, "its frames: DurabilityFrame")
Check(row and row.label == ns.L["Damaged gear figure"], "its label: " .. tostring(row and row.label))
local hoverRows = 0
for _, item in ipairs(ns.HOVER_ROWS) do
	if item.key == "durability" then hoverRows = hoverRows + 1 end
end
Check(hoverRows == 1, "one Mouseover row durability: " .. hoverRows)

-- 2: its rule to start from, and what it says.
Check(ns.RULE_DEFAULTS.durability == "not camera", "RULE_DEFAULTS: not camera")
Check(db.frameRules.durability == "not camera", "a fresh install's rule: " .. tostring(db.frameRules.durability))
Check(db.durabilityShow == nil and db.durabilityHideInCam == nil and ns.DEFAULTS.durabilityShow == nil,
	"the old switches gone")
-- (The rule facts are held a moment, Frames.lua's FACTS_HOLD: time moves on.)
ns.activeCam = nil
now = now + 10
Check(ns.RowOnNow("durability") == true, "no camera mode: up (while the game shows it)")
ns.activeCam = "afk"
now = now + 10
Check(ns.RowOnNow("durability") == false, "a camera mode: hidden")
ns.activeCam = nil

-- 3: the Info bars page as it was before (XP and rep, nothing else).
local canvas
for _, f in ipairs(wow.frames) do
	if f.pageName == "Info bars" then canvas = f end
end
if canvas and canvas._scripts.OnShow then pcall(canvas._scripts.OnShow, canvas) end
Check(#(ns.infoBarsControls or {}) == 6, "Info bars page: 6 controls, XP and rep: " .. #(ns.infoBarsControls or {}))

-- 4: the migration, one settings table each.
local function Rule(t)
	ns.DurabilityRowRule(t)
	return t.frameRules and t.frameRules.durability, t.durabilityShow, t.durabilityHideInCam
end
local function Case(t, want, text)
	local got, show, cam = Rule(t)
	Check(got == want and show == nil and cam == nil, ("%s: %s"):format(text, tostring(got)))
end
Case({}, nil, "nothing changed: no rule written (the default fills it)")
Case({ durabilityShow = true, durabilityHideInCam = true }, nil, "both on: no rule written")
Case({ durabilityShow = false }, "", "Damaged gear off: cleared")
Case({ durabilityShow = false, durabilityHideInCam = false }, "", "both off: cleared")
Case({ durabilityHideInCam = false }, "always", "Hide in camera modes off: always")
Case({ handleQuests = false }, "", "Quest tracker page off: cleared")
Case({ showInQuests = false, durabilityHideInCam = false }, "", "Quest tracker icon off: cleared")
Case({ durabilityShow = false, frameRules = { durability = "combat" } }, "combat", "a rule there already: kept")
local t = { durabilityShow = false, frameRules = { minimap = "always" } }
Rule(t)
Check(t.frameRules.minimap == "always", "other rules left alone")

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
