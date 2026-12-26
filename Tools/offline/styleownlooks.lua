-- Who had Enable Style off before it let go of names, Zones and the Visions (Migrations.lua's styleOwnLooksV1) keeps
-- what they see; who had it on isn't touched:
--   python -I Tools/offline/run.py Tools/offline/styleownlooks.lua [forever|retail] < /dev/null
-- (What the marker does to each look: styleownmatrix.lua, old=yes.)
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails, count = 0, 0
local function Check(name, got, want)
	count = count + 1
	if got ~= want then
		fails = fails + 1
		print(("FAIL %s: %s, wanted %s"):format(name, tostring(got), tostring(want)))
	end
end
local Convert = ns.StyleOwnLooksForImport
local function Of(store, base) Convert(store, base) return store end

-- Style off, said by the profile itself or by the built-in it's saved against.
local off = Of({ styleGeneral = false, plateNameStyle = true, rollStyle = true, zoneTints = { Elwynn = { 1, 0, 0 } }, cardSize = 50 })
Check("off: marked", off.styleOffOld, true)
Check("off: names the game's", off.plateNameStyle, false)
Check("off: a look's switch left", off.rollStyle, true)
Check("off: zone colors left", off.zoneTints.Elwynn[1], 1)
Check("off: card size left", off.cardSize, 50)
Check("off by its base", Of({}, { styleGeneral = false }).styleOffOld, true)
Check("on over an off base", Of({ styleGeneral = true }, { styleGeneral = false }).styleOffOld, nil)
Check("on: not marked", Of({ styleGeneral = true, plateNameStyle = true }).styleOffOld, nil)
Check("on: names left", Of({ styleGeneral = true, plateNameStyle = true }).plateNameStyle, true)
Check("unset: not marked", Of({}).styleOffOld, nil)
-- No profile picked yet: every switch reads off, its own value kept aside.
local waiting = Of({ styleGeneral = false, plateNameStyle = false, offUntilPicked = { styleGeneral = true, plateNameStyle = true } })
Check("waiting, Style on: not marked", waiting.styleOffOld, nil)
Check("waiting, Style on: names come back", waiting.offUntilPicked.plateNameStyle, true)
waiting = Of({ styleGeneral = false, plateNameStyle = false, offUntilPicked = { styleGeneral = false, plateNameStyle = true } })
Check("waiting, Style off: marked", waiting.styleOffOld, true)
Check("waiting, Style off: names stay off", waiting.offUntilPicked.plateNameStyle, false)

-- Everywhere settings are kept.
local all = { styleGeneral = false, profiles = { A = { styleGeneral = false }, B = { settings = { styleGeneral = false } }, C = {} },
	profileResetPoints = { A = { styleGeneral = false } }, profileBackups = { A = { { settings = { styleGeneral = false } } } },
	deletedProfiles = { D = { backups = { { settings = { styleGeneral = false } } } } } }
ns.PersonalFormForOld(all, Convert)
Check("live", all.styleOffOld, true)
Check("profile", all.profiles.A.styleOffOld, true)
Check("profile, wrapped", all.profiles.B.settings.styleOffOld, true)
Check("profile, on", all.profiles.C.styleOffOld, nil)
Check("reset point", all.profileResetPoints.A.styleOffOld, true)
Check("backup", all.profileBackups.A[1].settings.styleOffOld, true)
Check("deleted profile's backup", all.deletedProfiles.D.backups[1].settings.styleOffOld, true)

-- The marker goes as Style turns on, and turning it off again leaves ours alone.
local db = ns.db
Check("a new install isn't marked", db.styleOffOld, false)
db.styleGeneral, db.styleOffOld, db.visionsAll, db.rollStyle = false, true, true, true
Check("marked: held", ns.StyleOn("rollStyle", db), false)
ns.StyleTurnedOn()
Check("still off: stays marked", db.styleOffOld, true)
db.styleGeneral = true
ns.StyleTurnedOn()
Check("on: mark gone", db.styleOffOld, false)
db.styleGeneral = false
Check("off again: Roll keeps its look", ns.StyleOn("rollStyle", db), true)
-- Picking a theme turns Style on: the mark goes too.
db.styleOffOld = true
ns.ApplyStyleTheme("forge")
Check("a theme picked: mark gone", db.styleOffOld, false)

-- An older shared code.
local text = assert(io.open("Profiles/Share.lua", "rb")):read("*a")
local since, stamp = text:match("< (%d+) and ns%.StyleOwnLooksForImport"), text:match("defaultsSince = (%d+)")
Check("shared codes from now on are past it", since ~= nil and tonumber(stamp) >= tonumber(since), true)
Check("the marker goes along with a profile", ns.DEFAULTS.styleOffOld, false)

print(("%s style own looks: %d checks, %d failed"):format(client, count, fails))
if fails > 0 then os.exit(1) end
print("ALL PASS")
