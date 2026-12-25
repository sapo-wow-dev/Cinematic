-- The update that makes Range Vision one page (Migrations.lua's rangePageV1, ns.RangePageForImport): one spell for the page
-- with its rows following it, and a switched-off Look page (or Enable Style) as it showed. The live settings, saved profiles,
-- reset points, backups, a deleted profile's, an older shared code; a new install untouched. What's seen, setup by setup:
-- rangekeepmatrix.lua. PASS or FAIL.
--   python -I Tools/offline/run.py Tools/offline/rangepagekeep.lua [forever|retail] [new] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client, new = arg and arg[1] or "forever", arg and arg[2] == "new"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. (new and ", new install: " or ": ") .. name .. (ok and "" or " (" .. tostring(detail) .. ")"))
end
local function Same() return { handleRangeHint = true, rangeLookPlate = "brackets", rangePlaceSpellYouMAGE = 133, rangePlaceSpellPlateMAGE = 133 } end
if not new then
	CinematicDB = { profile = "Live", liveProfile = "Live", profileChosen = true, handleRangeHint = true, rangeLookPlate = "brackets",
		rangePlaceSpellYouMAGE = 133, rangePlaceSpellPlateMAGE = 116, rangePlaceSpellCameraMAGE = "auto", rangePlaceSpellYouPRIEST = "auto",
		rangeHintSpellMAGE = 2136, -- (the one spell of before the places, unread)
		profiles = { Live = {}, Same = Same(), Silent = { handleRangeHint = true },
			LookOff = { handleRangeHint = true, rangeHintStyle = false, rangeLookMarchSize = 2, rangeLookYou = "march", rangeLookClickRing = false, rangeHintR = 0.2 },
			TextOff = { ["tabOn:Range Hint Style/look:2"] = false, rangeHintText = "spell", rangeHintScale = 2 },
			MarkOff = { ["tabOn:Range Hint Style/look:1"] = false, rangeHintText = "spell" },
			StyleOff = { handleRangeHint = true, styleGeneral = false, rangeLookMarchSize = 2, rangeHintStyle = true } },
		profileResetPoints = { Same = { settings = Same() } },
		profileBackups = { Same = { { settings = Same() } } },
		deletedProfiles = { Gone = { backups = { { settings = Same() } } } } }
	-- (Saved by the version right before this one: every older once-only step done, ours not.)
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("ns%.db%.([%a]+V%d+) = true") do
		if key ~= "rangePageV1" then CinematicDB[key] = true end
	end
	steps:close()
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
Check("the update ran", db.rangePageV1 == true, db.rangePageV1)
local function Follows(store, slot) local v = store["rangePlaceSpell" .. slot .. "MAGE"] return v == nil or v == "page" end
if new then
	Check("a new player's spell: Auto, by their talents", (db.rangeHintSpellMAGE or ns.DEFAULTS.rangeHintSpellMAGE) == "talents", db.rangeHintSpellMAGE)
	Check("their rows follow it", Follows(db, "You") and Follows(db, "Plate"), db.rangePlaceSpellYouMAGE)
else
	local p = db.profiles
	Check("loaded as an existing player", not ns.newInstall)
	Check("rows that differ: the page's is the first one's", db.rangeHintSpellMAGE == 133 and Follows(db, "You"), db.rangeHintSpellMAGE)
	Check("the other keeps its own", db.rangePlaceSpellPlateMAGE == 116, db.rangePlaceSpellPlateMAGE)
	Check("a place not in use follows the page", Follows(db, "Camera"), db.rangePlaceSpellCameraMAGE)
	Check("a class of only Auto: still your longest attack", db.rangeHintSpellPRIEST == "auto" and (db.rangePlaceSpellYouPRIEST == "page"), db.rangeHintSpellPRIEST)
	for name, store in pairs({ ["a profile"] = p.Same, ["a reset point"] = db.profileResetPoints.Same.settings,
		["a backup"] = db.profileBackups.Same[1].settings, ["a deleted profile's backup"] = db.deletedProfiles.Gone.backups[1].settings }) do
		Check(name .. " on one spell: the page's, its rows following", store.rangeHintSpellMAGE == 133 and Follows(store, "You") and Follows(store, "Plate"),
			store.rangeHintSpellMAGE)
	end
	Check("a profile that doesn't say: your longest attack", p.Silent.rangeHintSpellMAGE == "auto", p.Silent.rangeHintSpellMAGE)
	local off = p.LookOff
	Check("the Look page off: its looks as they start, the switch on", off.rangeHintStyle == true and off.rangeLookMarchSize == ns.DEFAULTS.rangeLookMarchSize
		and off.rangeHintR == ns.DEFAULTS.rangeHintR, ("%s %s"):format(tostring(off.rangeHintStyle), tostring(off.rangeLookMarchSize)))
	Check("...what it shows stays picked", off.rangeLookYou == "march", off.rangeLookYou)
	Check("...the click's ring as it starts: its switch was the Look page's", off.rangeLookClickRing == ns.DEFAULTS.rangeLookClickRing, off.rangeLookClickRing)
	local text = p.TextOff
	Check("its Text off: no words, the rest its own", text.rangeHintText == "none" and text.rangeHintScale == 2
		and text["tabOn:Range Hint Style/look:2"] ~= false, text.rangeHintText)
	Check("its Mark off with words showing: left as it was", p.MarkOff["tabOn:Range Hint Style/look:1"] == false and p.MarkOff.rangeHintText == "spell")
	local style = p.StyleOff
	if ns.ModuleLoaded("style") then
		Check("Enable Style off: its looks as they start", style.rangeLookMarchSize == ns.DEFAULTS.rangeLookMarchSize and style.styleGeneral == false, style.rangeLookMarchSize)
	end
end
-- (The looks aren't under Enable Style now.)
local was = db.styleGeneral
db.styleGeneral, db.handleRangeHint, db.visionsAll, db.rangeHintStyle = false, true, true, true
Check("Enable Style off: Range Vision's looks stay yours", ns.StyleOn("rangeHintStyle") == true)
db.visionsAll = false
Check("Enable Visions off: they don't", ns.StyleOn("rangeHintStyle") == false)
db.styleGeneral, db.visionsAll = was, true
local code = Same()
ns.RangePageForImport(code)
Check("an older code: one spell, its rows following", code.rangeHintSpellMAGE == 133 and Follows(code, "Plate"), code.rangeHintSpellMAGE)
local share = assert(io.open("Profiles/Share.lua", "rb"))
local text = share:read("*a")
share:close()
local since, stamp = text:match("< (%d+) and ns%.RangePageForImport"), text:match("defaultsSince = (%d+)")
Check("codes made now aren't taken for older ones", since and tonumber(stamp) >= tonumber(since), tostring(since) .. " " .. tostring(stamp))
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
if fails > 0 then os.exit(1) end
