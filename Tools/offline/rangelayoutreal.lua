-- Range Vision's beacon follows a real change on the Layout tab, same target (B275; card Tools/audits/2026-12-28-range-plate-looks.md):
-- the layout saved, its switches on, ns.PlateLayoutChanged itself, nothing of Plates/PlateLayout.lua stood in. (Game run q508f
-- couldn't say: the nameplate style was off there, so its layout never applied.) Forever only, as the tab is.
--   python -I Tools/offline/run.py Tools/offline/rangelayoutreal.lua
-- luacheck: ignore 111 112 113 121 122
RANGE_ENV_RECORD = true
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, Run, db = env.ns, env.Run, env.ns.db
local failed = 0
local function Check(ok, text) print((ok and "PASS " or "FAIL ") .. text) if not ok then failed = failed + 1 end end
C_Texture.GetAtlasInfo = function() return { file = "s", width = 40, height = 40, leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
db.styleGeneral, db.handlePlates, db.handlePlateStyle, db.plateLayout = true, true, true, true -- (every switch over the tab)
env.Only()
env.Target(true)
local uf = C_NamePlate.GetNamePlateForUnit("target").UnitFrame
rawset(uf.name, "GetStringHeight", function() return 12 end)
rawset(uf.name, "IsVisible", function() return true end)
env.Target(false)
db.rangeLookPlate, db.rangePlaceWhenPlate = "beacon", "out"
local function Layout(inbar)
	db.plateLayoutData = inbar and { all = { parts = { name = { inbar = true } } } } or {}
	ns.PlateLayoutChanged()
end
ns.RangeHintRefresh() ns.RangeLooksRefresh()
env.Answer(116, false)
Layout(true)
Check(ns.PlateLayoutActive(), "the layout applies")
env.Target(true)
Run(1)
local function Room() return env.RL.Rig().beaconLift or 0 end
Check(Room() == 0, "name in the bar: no room for it (" .. Room() .. ")")
Layout(false)
Run(0.3)
Check(Room() == 15, "name back over the bar, same target: its room at once (" .. Room() .. ")")
Layout(true)
Run(0.3)
Check(Room() == 0, "in the bar again: gone at once (" .. Room() .. ")")
if failed > 0 then error(failed .. " failed", 0) end
