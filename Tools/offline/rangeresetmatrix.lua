-- Range Vision's Reset page (the audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/rangeresetmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rangeresetmatrix.lua forever --base <ref>
-- The user, 2026-12-12: "reset page for range vision doesnt do anything". Its
-- rows' pickers (Look, Range, When) write their settings themselves, so the
-- page never knew them. The states: one setting of yours, changed, then Reset
-- page and Yes. Each cell: "reset" (back to the profile's), "kept" or "other";
-- "+asleep" when the looks weren't woken after (they'd go on as before).
-- otherpage: another page's Show in tick (combatShow is one list for all
-- pages): never this page's to reset.

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
-- (The game has Self Highlight on both clients; the stand-in's own answer may be nil.)
local gameGet = GetCVar
GetCVar = function(name) -- luacheck: ignore 121
	if name == "findYourselfAnywhere" then return "0" end
	return gameGet(name)
end
local L, db = ns.L, ns.db
if ns.MakeLazyPages then ns.MakeLazyPages("range reset matrix") end
local canvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Range Vision")
	or ns.settingsCanvases and ns.settingsCanvases[L["Range Vision"]]
local content = canvas and canvas.content

-- Each setting of yours: its key, and a value the profile's isn't.
local KEYS, names = {}, {}
local function Add(name, key, value)
	KEYS[name] = { key, value }
	names[#names + 1] = name
end
local LOOKS = { You = "halo", Plate = "beacon", Edge = "vignette", Camera = "breathe", Click = "lightning" }
for _, choice in ipairs(ns.RANGE_LOOK_CHOICES) do
	local place = ns.RANGE_PLACE_OF_TAB[choice.tab]
	Add("look" .. place, choice.key, LOOKS[place])
end
Add("lookSelf", "rangeLookSelfHighlight", true)
for _, part in ipairs({ "Circle", "Outline", "Icon" }) do
	Add("part" .. part, "rangeLookSelfHighlight" .. part, not ns.DEFAULTS["rangeLookSelfHighlight" .. part])
end
Add("artMarch", "rangeLookMarchArt", "target")
Add("artHalo", "rangeLookHaloArt", "spinner")
Add("artBrackets", "rangeLookBracketsArt", "ornate")
Add("artArrows", "rangeLookArrowsArt", "pointers")
Add("artBeacon", "rangeLookBeaconArt", "circle")
for _, place in ipairs(ns.RANGE_PLACES) do
	Add("range" .. place, ns.RangeHintSpellKey(place), "melee")
	Add("when" .. place, "rangePlaceWhen" .. place, "in")
	Add("always" .. place, "rangePlaceAlways" .. place, false)
	if ns.RANGE_KEEP_KEY and ns.RANGE_KEEP_KEY[place] then Add("keep" .. place, ns.RANGE_KEEP_KEY[place], 3) end
	if place ~= "Click" and ns.RangePressKey then Add("press" .. place, ns.RangePressKey(place), "melee") end
end
-- (The row copies, 2026-12-18: Reset page takes each away, with everything it set.)
local SLOT_LOOK = { Plate2 = "arrows", Plate3 = "beacon", Frame2 = "fade" }
for _, slot in ipairs(ns.RANGE_SLOTS or {}) do
	Add("copy" .. slot, "rangeCopy" .. slot, true)
	-- (Rows, 2026-12-18: a second Self highlight or a sound row has no look of its own to set.)
	if ns.DEFAULTS["rangeLook" .. slot] ~= nil then Add("look" .. slot, "rangeLook" .. slot, SLOT_LOOK[slot]) end
	Add("range" .. slot, ns.RangeHintSpellKey(slot), "melee")
	Add("when" .. slot, "rangePlaceWhen" .. slot, "in")
	Add("always" .. slot, "rangePlaceAlways" .. slot, false)
	if ns.RANGE_KEEP_KEY and ns.RANGE_KEEP_KEY[slot] then Add("keep" .. slot, ns.RANGE_KEEP_KEY[slot], 3) end
end
-- (The Sound row, 2026-12-12: nothing to show, so not one of the places.)
Add("soundIn", "rangeSoundIn", 206593)
Add("soundOut", "rangeSoundOut", 206823)
Add("rangeSound", ns.RangeHintSpellKey("Sound"), "melee")
Add("alwaysSound", "rangePlaceAlwaysSound", false)
Add("alwaysAll", "rangeAllAlways", false) -- (the master Show in, 2026-12-18)
for _, slot in ipairs({ "Sound2", "Sound3" }) do
	Add("soundIn" .. slot, ns.RANGE_SOUND_KEYS.into[slot], 206593)
	Add("soundOut" .. slot, ns.RANGE_SOUND_KEYS.out[slot], 206823)
end
Add("switch", "handleRangeHint", not ns.ResetBase().handleRangeHint)
names[#names + 1] = "showRow"
names[#names + 1] = "otherpage"

local woken = 0
local refresh = ns.RangeLooksRefresh
ns.RangeLooksRefresh = function(...)
	woken = woken + 1
	return refresh(...)
end

local function Reset() StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, content) end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "range-reset-" .. client,
	fixed = { client = client },
	dims = { { "yours", names } },
	cell = function(c)
		if not content then return "no-page" end
		woken = 0
		local out
		if c.yours == "showRow" or c.yours == "otherpage" then
			local row = c.yours == "showRow" and ns.RANGE_PLACE_ROW.You or "offline:another page's row"
			local list = db.combatShow
			local base = ns.ResetBase().combatShow
			local was, default = list[row], type(base) == "table" and base[row] or nil
			local mine = not default
			list[row] = mine
			Reset()
			local now = db.combatShow[row]
			out = now == mine and "kept" or now == default and "reset" or "other"
			db.combatShow[row] = was
		else
			local key, mine = KEYS[c.yours][1], KEYS[c.yours][2]
			local was, base = db[key], ns.ResetBase()[key]
			if mine == base then return "same-as-default" end
			db[key] = mine
			Reset()
			out = db[key] == mine and "kept" or db[key] == base and "reset" or "other"
			db[key] = was
		end
		return woken > 0 and out or out .. "+asleep"
	end,
	pins = {
		{ "", "reset" },
		{ "yours=switch", "kept" }, -- (a Reset keeps the page's switch: the user's call, 2026-11-21)
		{ "yours=otherpage", "kept" },
	},
})
