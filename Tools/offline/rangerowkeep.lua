-- Range Vision's spell icons under you centered as a row since 2026-12-29: a player's row stays where it was (Migrations.lua's
-- ns.RangeRowKeepForImport), till they move it:
--   python -I Tools/offline/many.py --clients rangerowkeep
-- luacheck: ignore 111 112 113 121 122
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, wow, db = env.ns, env.wow, env.ns.db
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
local function Icons(n, more)
	local store = { rangeLookYou = "spell" }
	for i = 2, n do store["rangeCopyYou" .. i], store["rangeLookYou" .. i] = true, "spell" end
	for key, value in pairs(more or {}) do store[key] = value end
	return store
end
local function Nudge(store, base) ns.RangeRowKeepForImport(store, base) return rawget(store, "rangeHintNudge") end
-- (Before: the first on the spot, 36 wide at 150%, the next 4 past it, then 3 apart: the middle of two at 20, of three at 39.5.)
Check(Nudge({}) == nil, "nothing picked: nothing written")
Check(Nudge(Icons(1)) == nil, "one icon: nothing written")
Check(Nudge(Icons(2)) == 20, "two: 20 right", Nudge(Icons(2)))
Check(Nudge(Icons(3)) == 39.5, "three: 39.5 right", Nudge(Icons(3)))
Check(Nudge(Icons(3, { rangeHintScale = 3 })) == 75.5, "three at 300%", Nudge(Icons(3, { rangeHintScale = 3 })))
Check(Nudge(Icons(2, { rangeHintScale = 3, rangeHintStyle = false })) == 20, "its look off: the size it's drawn at")
Check(Nudge(Icons(2, { rangePlaceWhenYou2 = "in" })) == nil, "never up together: each on the spot, as before")
Check(Nudge(Icons(2, { rangePlaceWhenYou2 = "always" })) == 20, "one always up: together")
Check(Nudge(Icons(3, { rangeCopyYou3 = false })) == 20, "a row taken off doesn't count")
Check(Nudge({ rangeCopyYou2 = true, rangeLookYou2 = "spell" }, { rangeLookYou = "spell" }) == 20, "a profile's base counts")
local old = Icons(2)
old.profiles = { Mine = Icons(3), Older = { settings = Icons(2) } }
old.profileResetPoints = { Mine = Icons(2) }
old.profileBackups = { Mine = { { settings = Icons(2) } } }
old.deletedProfiles = { { name = "Gone", backups = { { settings = Icons(2) } } }, false }
ns.RangeRowKeepForOld(old)
Check(old.rangeHintNudge == 20 and old.profiles.Mine.rangeHintNudge == 39.5 and old.profiles.Older.settings.rangeHintNudge == 20
	and old.profileResetPoints.Mine.rangeHintNudge == 20 and old.profileBackups.Mine[1].settings.rangeHintNudge == 20
	and old.deletedProfiles[1].backups[1].settings.rangeHintNudge == 20, "live, profiles, reset points, backups")
local function Shared(since)
	local read = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = Icons(2) }))
	return read and read.settings.rangeHintNudge
end
Check(Shared(20270126) == 20, "an older code keeps its row", Shared(20270126))
Check(Shared(20270127) == nil, "a code from now: centered", Shared(20270127))

-- On the screen: the frame that much right of the spot, a move by the sliders or Edit Mode's right-click takes it in.
wow.Methods.GetWidth = (function(plain) return function(self) if self == UIParent then return 1000 end return plain(self) end end)(wow.Methods.GetWidth)
local x
local plain = wow.Methods.SetPoint
wow.Methods.SetPoint = function(self, point, on, to, px, ...)
	if self == env.RH.frame then x = px end
	return plain(self, point, on, to, px, ...)
end
db.handleRangeHint, db.rangeHintX, db.rangeHintY, db.rangeHintNudge = true, 0.3, 0.4, 20
ns.RangeHintRefresh()
Check(x == 320, "the spot and 20", x)
db.rangeHintNudge = 0
ns.RangeHintRefresh()
Check(x == 300, "without: the spot", x)
db.rangeHintNudge = 20
local shown = ns.RangeHintSpot()
ns.SetRangeHintSpot(nil, 0.6)
Check(db.rangeHintNudge == 0 and math.abs(ns.RangeHintSpot() - shown) < 0.0002, "Up / down moved: across stays, now in the spot", ns.RangeHintSpot())
local a = ns.RangeHintSpot()
ns.SetRangeHintSpot(a + 0.001)
Check(math.abs(ns.RangeHintSpot() - a - 0.001) < 0.00011, "a step of 0.1%", ns.RangeHintSpot() - a)

-- The flash switch, both places.
wow.Methods.SetPoint = plain
env.EventMode()
env.Only()
local function Lit(icon) return icon and icon.burst and icon.burst:IsShown() and true or false end
for _, family in ipairs({ "You", "Plate" }) do
	db["rangeLook" .. family], db["rangePlaceWhen" .. family], db["rangePlaceSpell" .. family .. "MAGE"] = "spell", "always", 116
end
db.rangeCopyYou2, db.rangeLookYou2, db.rangePlaceWhenYou2, db.rangePlaceSpellYou2MAGE = true, "spell", "always", 133
for _, on in ipairs({ true, false }) do
	db.rangeIconYouFlash, db.rangeIconPlateFlash = on, on
	env.Target(false)
	env.Run(1)
	ns.RangeHintRefresh() ns.RangeLooksRefresh()
	env.Answer(116, false) env.Answer(133, false)
	env.Target(true)
	env.Run(1)
	env.Answer(116, true) env.Answer(133, true)
	env.Run(0.1, 0.02)
	local boxes = ns.rangeMarkBoxes
	Check(Lit(ns.RangeMarkGlow()) == on and Lit(boxes.You.icons[2]) == on and Lit(boxes.Plate.icons[1]) == on, "Flash in range " .. (on and "on: all three" or "off: none"))
end
print(("%d checks, %s"):format(tried, fails == 0 and "all passed" or fails .. " FAILED"))
if fails > 0 then os.exit(1) end
