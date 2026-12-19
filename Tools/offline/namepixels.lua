-- Names' sizes in whole pixels (Name Style page rework, 2026-12-18): the once-at-login migration
-- of saved Size / Line2Size shares to SizePx / Line2Px, and what the plates read after it.
--   python -I Tools/offline/run.py Tools/offline/namepixels.lua [forever|retail] < /dev/null
-- Cases: a share becomes round(share x 20) px and the old key is cleared; a second-line share of the
-- name becomes round(share x that row's name px); a row that only went by a parent's second line
-- draws the same size after; nothing saved changes nothing; run twice = once; every profile,
-- reset point and backup; the plates' Size / Line2Size read back as px / 20 and Line2Px / name px.

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")

local fails, passes = 0, 0
local function Check(name, got, want)
	if got == want then passes = passes + 1 return end
	fails = fails + 1
	print(("FAIL %s: got %s, wanted %s"):format(name, tostring(got), tostring(want)))
end
local function Near(name, got, want)
	if type(got) == "number" and math.abs(got - want) < 1e-6 then passes = passes + 1 return end
	fails = fails + 1
	print(("FAIL %s: got %s, wanted %s"):format(name, tostring(got), tostring(want)))
end

local db = ns.db
-- A table as an old profile had it.
local function Old()
	return {
		plateNameSize = 1.2,                -- Default 120%: 24 px
		plateNameLine2Size = 0.8,           -- its line 80% of the name: 19 px (19.2)
		nameLookTargetSize = 1.1,           -- Your target 110%: 22 px; its line follows Default's 80%
		nameLookHostileNPCsSize = 2,        -- 200%: 40 px, no line of its own
		nameLookEnemiesLine2Size = 1.2,     -- Enemy players: their own 120% of their name
		nameLookEnemiesSize = 0.5,          -- 50%: 10 px, line 12 px
	}
end

-- What a row's line drew before the change, from the old table, in pixels (name px x line share).
local function OldLinePx(t, row)
	local function Share(setting)
		local at = row
		while at do
			local v = tonumber(t[(at == "all" and "plateName" or "nameLook" .. at) .. setting])
			if v then return v end
			at = at ~= "all" and (ns.NAME_ROW_PARENT[at] or "all") or nil
		end
		return 1
	end
	return Share("Size") * 20 * Share("Line2Size")
end
local before = Old()
local rows = { "all", "Target", "HostileNPCs", "Enemies", "Friends", "GroupMembers" }
local oldLines = {}
for _, row in ipairs(rows) do oldLines[row] = OldLinePx(before, row) end

-- Own table converted.
local t = Old()
ns.MigrateNamePixelsTable(t)
Check("Default name px", t.plateNameSizePx, 24)
Check("Default old key cleared", t.plateNameSize, nil)
Check("Target name px", t.nameLookTargetSizePx, 22)
Check("Hostile NPCs name px", t.nameLookHostileNPCsSizePx, 40)
Check("Enemy players name px", t.nameLookEnemiesSizePx, 10)
Check("Enemy players line px", t.nameLookEnemiesLine2Px, 12)
Check("Default line px", t.plateNameLine2Px, 19)
Check("old line key cleared", t.plateNameLine2Size, nil)
Check("old line key cleared (row)", t.nameLookEnemiesLine2Size, nil)

-- What each row draws now, through the plates' own lookups: its line stays within half a pixel
-- (whole-pixel rounding is the declared change).
db.plateNameSizePx = nil
for key in pairs(db) do
	if key:find("^nameLook") or key:find("^plateName.*Px$") then db[key] = nil end
end
for key, value in pairs(t) do
	if key:find("^nameLook") or key:find("^plateName") then db[key] = value end
end
for _, row in ipairs(rows) do
	local name = ns.NameLookValue(row, "Size") * ns.NAME_PX_BASE
	local line = ns.NameLookValue(row, "Line2Size") * name
	Check("name px is whole: " .. row, math.abs(name - math.floor(name + 0.5)) < 1e-6, true)
	Check("line px close to before: " .. row, math.abs(line - oldLines[row]) <= 0.51, true)
end
-- Hostile NPCs had no line of their own: 80% of their name before (Default's), now the same px.
Near("Hostile NPCs line px", ns.NameLookValue("HostileNPCs", "Line2Size") * 40, 32)

-- Nothing saved: nothing written, and the defaults read as 100% / the name.
local empty = {}
Check("nothing saved, nothing changed", ns.MigrateNamePixelsTable(empty), 0)
Check("nothing written", next(empty), nil)
for key in pairs(db) do
	if key:find("^nameLook") or key:find("^plateName.*Px$") or key == "plateNameSize" then db[key] = nil end
end
Near("default Size is 1", ns.NameLookValue("all", "Size"), 1)
Near("default line is the name's", ns.NameLookValue("all", "Line2Size"), 1)
db.plateNameSizePx = 30
Near("the line is its own pixels: 20 of a 30 px name", ns.NameLookValue("all", "Line2Size"), 20 / 30)
Near("Size reads px / 20", ns.NameLookValue("all", "Size"), 1.5)
db.plateNameLine2Px = 15
Near("line px over name px", ns.NameLookValue("all", "Line2Size"), 0.5)
db.plateNameSizePx, db.plateNameLine2Px = nil, nil

-- Every profile, reset point and backup; once.
db.profiles = { A = Old(), B = { settings = Old() } }
db.profileResetPoints = { P = Old() }
db.profileBackups = { A = { { settings = Old() } } }
db.nameSizePxV1 = nil
ns.MigrateNamePixels()
Check("profile A", db.profiles.A.plateNameSizePx, 24)
Check("profile B settings", db.profiles.B.settings.plateNameSizePx, 24)
Check("reset point", db.profileResetPoints.P.plateNameSizePx, 24)
Check("backup", db.profileBackups.A[1].settings.plateNameSizePx, 24)
Check("marked done", db.nameSizePxV1, true)
db.profiles.A.plateNameSizePx = 99
ns.MigrateNamePixels()
Check("a second run changes nothing", db.profiles.A.plateNameSizePx, 99)

print(("namepixels %s: %d passed, %d failed"):format(client, passes, fails))
if fails == 0 then print("ALL PASSED") end -- (the release run's judge reads this end line)
os.exit(fails == 0 and 0 or 1)
