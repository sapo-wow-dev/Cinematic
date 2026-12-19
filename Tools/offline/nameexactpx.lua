-- Size by "Flat pixels" became "Exact pixels" (the Name Style Size tab rework, 2026-12-18): the once-at-login
-- migration that keeps every name's size, and what the plates read after it.
--   python -I Tools/offline/run.py Tools/offline/nameexactpx.lua [forever|retail] < /dev/null
-- Cases: a table not on Flat is untouched; Flat 16 with the default Size 20 gives 16 px (and a line the same
-- share of it); a Size over Max is held at Max (what it drew); a row with a Max of its own gets its own px;
-- every profile, reset point and backup; a second run changes nothing; and the plates draw what the old
-- formula drew (Letter height x Size / 20, inside Min and Max) through ns.NameLookValue.

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")

local fails, passes = 0, 0
local function Check(name, got, want)
	if got == want then passes = passes + 1 return end
	fails = fails + 1
	print(("FAIL %s: got %s, wanted %s"):format(name, tostring(got), tostring(want)))
end

local db = ns.db

-- Not on Flat: nothing.
local fixed = { plateNameSizeBy = "fixed", plateNameSizePx = 40, plateNameFlatPx = 16 }
Check("Fixed: nothing changed", ns.MigrateNameExactPxTable(fixed), 0)
Check("Fixed: Size kept", fixed.plateNameSizePx, 40)
local none = {}
Check("Nothing saved: nothing changed", ns.MigrateNameExactPxTable(none), 0)
Check("Nothing saved: nothing written", next(none), nil)

-- Flat 16, the default Size (20): names were 16 px; the second line the same share of its name.
local plain = { plateNameSizeBy = "flat", plateNameFlatPx = 16 }
ns.MigrateNameExactPxTable(plain)
Check("Flat 16 x 20/20: Default Size", plain.plateNameSizePx, 16)
Check("Flat 16: its line keeps the name's share", plain.plateNameLine2Px, 16)
Check("Flat 16: a kind with nothing of its own is left alone", plain.nameLookHostileNPCsSizePx, nil)

-- Size 40 with the default Max 24: it drew 24 (32 held at Max); the line, the same share of it.
local big = { plateNameSizeBy = "flat", plateNameFlatPx = 16, plateNameSizePx = 40 }
ns.MigrateNameExactPxTable(big)
Check("Size 40 over Max 24: held at 24", big.plateNameSizePx, 24)
Check("Size 40 over Max 24: line 12", big.plateNameLine2Px, 12)

-- Min holds: Size 10 x 16 / 20 = 8 = Min 8; Size 6 draws 4.8 held at Min 8.
local small = { plateNameSizeBy = "flat", plateNameFlatPx = 16, plateNameSizePx = 6 }
ns.MigrateNameExactPxTable(small)
Check("Size 6 under Min 8: held at 8", small.plateNameSizePx, 8)

-- A kind with a Max of its own and the Default's Size inherited: its own px where it drew differently.
local own = { plateNameSizeBy = "flat", plateNameFlatPx = 24, plateNameSizePx = 20, nameLookHostileNPCsMaxPx = 12 }
ns.MigrateNameExactPxTable(own)
Check("Flat 24: Default draws 24 (Max 24)", own.plateNameSizePx, 24)
Check("Hostile NPCs: Max 12 held it: its own 12", own.nameLookHostileNPCsSizePx, 12)
Check("Friendly NPCs: still follow Default", own.nameLookFriendlyNPCsSizePx, nil)

-- A kind's own Size: Flat 16 x 10 / 20.
local kind = { plateNameSizeBy = "flat", plateNameFlatPx = 16, plateNameSizePx = 20, nameLookTargetSizePx = 30 }
ns.MigrateNameExactPxTable(kind)
Check("Your target: 16 x 30 / 20 = 24", kind.nameLookTargetSizePx, 24)
Check("Default: 16", kind.plateNameSizePx, 16)

-- What the plates read after it, against what the old formula drew.
local function OldDraw(t, row)
	local function Num(setting, game)
		local at = row
		while at do
			local v = tonumber(t[(at == "all" and "plateName" or "nameLook" .. at) .. setting])
			if v then return v end
			at = at ~= "all" and (ns.NAME_ROW_PARENT[at] or "all") or nil
		end
		return game
	end
	local px = (tonumber(t.plateNameFlatPx) or 16) * Num("SizePx", 20) / 20
	local max, min = Num("MaxPx", 24), Num("MinPx", 8)
	if max > 0 and px > max then px = max end
	if min > 0 and px < min then px = min end
	return px
end
local cases = {
	{ plateNameSizeBy = "flat", plateNameFlatPx = 16, plateNameSizePx = 30, nameLookEnemiesSizePx = 12, nameLookFriendsMaxPx = 14 },
	{ plateNameSizeBy = "flat", plateNameFlatPx = 40, nameLookTargetSizePx = 10, nameLookHostileNPCsMinPx = 20 },
	{ plateNameSizeBy = "flat", plateNameFlatPx = 8, plateNameMaxPx = 0, plateNameSizePx = 90 },
}
for n, source in ipairs(cases) do
	local before = {}
	for k, v in pairs(source) do before[k] = v end
	local t = {}
	for k, v in pairs(source) do t[k] = v end
	ns.MigrateNameExactPxTable(t)
	-- (The plates read the table through the saved db: swap it in.)
	for key in pairs(db) do
		if key:find("^nameLook") or key:find("^plateName.*Px$") or key == "plateNameSizeBy" then db[key] = nil end
	end
	for key, value in pairs(t) do db[key] = value end
	for _, each in ipairs(ns.NAME_ROWS) do
		local wanted = math.floor(OldDraw(before, each.key) + 0.5)
		local got = ns.NameLookValue(each.key, "Size") * ns.NAME_PX_BASE
		Check(("case %d, row %s draws %s px (got %s)"):format(n, each.key, wanted, tostring(got)), math.abs(got - wanted) <= 0.51, true)
	end
end
for key in pairs(db) do
	if key:find("^nameLook") or key:find("^plateName.*Px$") or key == "plateNameSizeBy" then db[key] = nil end
end

-- Every profile, reset point and backup; once.
local function Old() return { plateNameSizeBy = "flat", plateNameFlatPx = 16, plateNameSizePx = 40 } end
db.profiles = { A = Old(), B = { settings = Old() } }
db.profileResetPoints = { P = Old() }
db.profileBackups = { A = { { settings = Old() } } }
db.nameExactPxV1 = nil
ns.MigrateNameExactPx()
Check("profile A", db.profiles.A.plateNameSizePx, 24)
Check("profile B settings", db.profiles.B.settings.plateNameSizePx, 24)
Check("reset point", db.profileResetPoints.P.plateNameSizePx, 24)
Check("backup", db.profileBackups.A[1].settings.plateNameSizePx, 24)
Check("marked done", db.nameExactPxV1, true)
db.profiles.A.plateNameSizePx = 99
ns.MigrateNameExactPx()
Check("a second run changes nothing", db.profiles.A.plateNameSizePx, 99)

print(("nameexactpx %s: %d passed, %d failed"):format(client, passes, fails))
if fails == 0 then print("ALL PASSED") end -- (the release run's judge reads this end line)
os.exit(fails == 0 and 0 or 1)
