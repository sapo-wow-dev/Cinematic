-- Range Vision and Craft Vision held to CineMode, and the Visions heading's Mixed (B171, B172; offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/rangecraftcine.lua [forever|retail] < /dev/null
-- The heading's CineMode holds all twelve Visions; some held and some not reads Mixed; a player from before keeps
-- Range and Craft Vision as they ran (Migrations.lua's rangeCraftCineV1); their pages, a Test and Edit Mode work
-- out of CineMode. Says PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
CINE_NEW_HEADER_TICKS = true
local TEN = { "outsideCineHeal", "outsideCineDamage", "outsideCineVitals", "outsideCineQuest", "outsideCineRoll",
	"outsideCineTeleport", "outsideCineDuel", "outsideCineEmote", "outsideCineCards", "outsideCineDeath" }
local function Save(ticks, more)
	local t = {}
	for _, tick in ipairs(TEN) do t[tick] = ticks end
	for k, v in pairs(more or {}) do t[k] = v end
	return t
end
CinematicDB = Save(false, { profile = "Live", liveProfile = "Live", profileChosen = true, headersCineV1 = true,
	handleRangeHint = true, craftVision = false,
	profiles = { Live = {}, Held = Save(false), Always = Save(true), Craft = { settings = Save(false, { craftVision = true }) },
		OneOn = Save(false, { outsideCineRoll = true }) },
	profileResetPoints = { Live = Save(false, { handleRangeHint = true }) },
	profileBackups = { Live = { { settings = Save(false, { craftVision = true }) } } },
	deletedProfiles = { { name = "Gone", time = 1, backups = { { time = 1, settings = Save(true) } } } } })
local root = { name = "Cinematic" }
Settings = {
	RegisterCanvasLayoutCategory = function(_, name) root.name = name return root end,
	RegisterCanvasLayoutSubcategory = function(parent, frame, name)
		return { name = name, parent = parent, frame = frame, SetExpanded = function() end, IsExpanded = function() return false end }
	end,
	RegisterAddOnCategory = function() end, OpenToCategory = function() end,
}
-- luacheck: pop
local ns = dofile("Tools/offline/load.lua")(client)
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local db = ns.db
local function Two(t) return tostring(t.outsideCineRange) .. " " .. tostring(t.outsideCineCraft) end
local function Is(name, t, want) Check(name, Two(t) == want, Two(t) .. ", want " .. want) end
Check("loaded as an existing player", not ns.newInstall)
Check("the update ran", db.rangeCraftCineV1 == true)
Check("live: Range Vision on, kept Always", db.outsideCineRange == true)
Check("live: Craft Vision off, follows CineMode", db.outsideCineCraft ~= true)
Is("a copy with every Vision held, both off", db.profiles.Held, "nil nil")
Is("a copy on Always", db.profiles.Always, "true true")
Is("a copy with one Always", db.profiles.OneOn, "true true")
Is("a wrapped copy, Craft Vision on", db.profiles.Craft.settings, "nil true")
Is("a reset point, Range Vision on", db.profileResetPoints.Live, "true nil")
Is("a backup, Craft Vision on", db.profileBackups.Live[1].settings, "nil true")
Is("a deleted profile's backup on Always", db.deletedProfiles[1].backups[1].settings, "true true")
local function Read(path) local f = assert(io.open(path, "rb")) local s = f:read("*a") f:close() return s end
local text = Read("Profiles/Share.lua")
local since, stamp = text:match("< (%d+) and ns%.RangeCraftCineForImport"), text:match("defaultsSince = (%d+)")
Check("shared codes: from before its stamp only", since ~= nil and tonumber(stamp) >= tonumber(since), since)
local code = Save(false, { handleRangeHint = true })
ns.RangeCraftCineForImport(code)
Is("an older code with Range Vision on", code, "true nil")
code = Save(false, { handleRangeHint = true, outsideCineRange = false })
ns.RangeCraftCineForImport(code)
Is("one that says held stays held", code, "false nil")

-- The heading.
local main = ns.settingsCanvases.CineMode
if ns.MakeLazyPages then ns.MakeLazyPages("range craft cine") end
main:Show()
main.PickTab(1)
local canvas = main.hubLists[1]
local head
for _, tile in ipairs(canvas.overviewTiles) do if tile.def.general == "Visions General" then head = tile.generalRow end end
db.visionsAll, db.handleRangeHint, db.craftVision = true, true, true
local function Reads() canvas.overviewPaint() return head.drop.label:GetText() end
Check("Range Vision Always, the rest held: Mixed", Reads() == "Mixed", Reads())
local cine, always = ns.OutsideMixedNames(head.ticks)
Check("its tooltip names them", always == "Range Vision" and select(2, cine:gsub(",", "")) == 10, always .. " / " .. cine)
local VISIONS = { "handleHealVision", "damageVision", "lowHealth", "questVision", "rollWindow", "teleportVision", "duelPlates",
	"emoteVision", "cards", "deathScreen", "handleRangeHint", "craftVision" }
for _, key in ipairs(VISIONS) do db[key] = true end
local function On()
	local n = 0
	for _, key in ipairs(VISIONS) do if ns.Setting(key) then n = n + 1 end end
	return n
end
ns.lastCinematic = false
ns.OutsideApply(head.state, head.ticks, 2)
Check("CineMode picked: reads CineMode", Reads() == "CineMode", Reads())
Check("...no Vision on with CineMode off", On() == 0, On())
ns.lastCinematic = true
Check("...all twelve on with it on", On() == 12, On())
ns.OutsideApply(head.state, head.ticks, 3)
ns.lastCinematic = false
Check("Always picked: all twelve on, reads Always", On() == 12 and Reads() == "Always", On() .. " " .. Reads())
for _, row in ipairs(canvas.overviewTiles) do
	for _, r in ipairs(row.rows) do
		if r.name == "Range Vision" or r.name == "Craft Vision" then
			Check(r.name .. "'s row: the plain pill", not (r.drop and r.drop:IsShown()))
		end
	end
end
-- The Atmosphere heading reads as it did (its music starts on Always: no Mixed there).
local fx = ns.OutsideTicksOf("Effects")
for _, tick in ipairs(fx) do db[tick] = tick == "outsideCineMusic" end
Check("Atmosphere's heading: as before", ns.OutsidePicked({ on = true }, fx) == 2)

-- CineMode going off and on: asleep and back, only then.
local R = ns.RangeHint
ns.OutsideApply(head.state, head.ticks, 2)
local function Flip(on) ns.lastCinematic = on ns.RefreshOutsideCine() end
local refreshes, real = 0, ns.RangeLooksRefresh
ns.RangeLooksRefresh = function(...) refreshes = refreshes + 1 return real(...) end
Flip(true)
Check("CineMode on: Range Vision runs", ns.RangeHintOn())
Flip(false)
Flip(true)
Check("...woken by the flip", refreshes > 0, refreshes)
refreshes = 0
Flip(true)
Check("...nothing again while it stays", refreshes == 0, refreshes)
Flip(false)
Check("CineMode off: it stops", not ns.RangeHintOn() and R.State().why == "off" and not R.State().watching, R.State().why)
Check("...its page still on", ns.RangeHintPageOn() and ns.RangePlaceOn("You", true) and not ns.RangePlaceOn("You"))
R.Demo(3)
Check("...a Test plays", ns.RangeHintOn() and R.State().perFrame)
R.Demo(0)
local tick = R.frame:GetScript("OnUpdate")
if tick then tick(R.frame, 1) end
Check("...and it sleeps again after", not ns.RangeHintOn() and not R.State().watching, R.State().why)
R.EditEnter()
Check("...Edit Mode shows it", ns.RangeHintOn() and R.Mover():IsShown())
R.EditExit()
Check("...and it sleeps again after", not ns.RangeHintOn() and not R.State().watching, R.State().why)
db.handleRangeHint = false
R.Demo(3)
Check("its page off: no Test", not ns.RangeHintOn())
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
