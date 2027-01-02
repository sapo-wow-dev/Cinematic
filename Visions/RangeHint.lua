-- Cinematic: Range Hint. A small soft mark (a chevron and the spell's name)
-- under your character while your target is out of reach of a spell you
-- pick, nothing while it's in reach. For players who hide the target frame
-- and action bars (Discord #requests "Range Indicator added in a smooth/subtle
-- way to the HUD", Forever, 2026-11-23; ledger Tools/features/requests.md).
--
-- Its icon: the Interface hub's Range Hint, after Swing Timer (the user,
-- 2026-11-25): Show in (the HUD's "rangehint" row, In combat to start with:
-- Frames.lua) then Settings (Options.lua's CreateRangeHintPanel). Which
-- spell, per class (rangeHintSpell<CLASS>): "auto", the longest-range attack
-- on your bars, or a spell id. Its spot: Edit Mode (rangeHintX/Y, shares of
-- the screen, its middle).
--
-- How: the game's spell range check (Frames.lua's ns.SpellReachesUnit, plain
-- or nil, never secret), asked ten times a second while you have a target.
-- Only "false" shows the mark: no answer (a friend for an attack, a secret
-- answer, no spell) shows nothing. Never yards: the game gives addons no real
-- distance to an enemy.
local ADDON_NAME, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Visions/RangeHint.lua")
-- (Range Vision since 2026-12-02, the user: "it has some graphics that some
-- normal users might not want loaded in". A Vision: only with Visions > General's
-- Load Visions on; left out, nothing of it loads, Modules.lua.)
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded)
local L = ns.L
local ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\"

local DEFAULTS = ns.DEFAULTS
-- Off to start with, in every profile: nobody gets it till they turn it on
-- (the user, 2026-11-25). One switch, the Vision's (handleRangeHint: Range
-- Vision's Enable Page, under Visions' own). Nothing of it runs while it's
-- off: ns.RangeHintOn.
DEFAULTS.handleRangeHint = false
-- (Its page's Alerts tab, a container like every tab (right-click: off): off,
-- every place's look off, as the page's switch. Its Show in tab's rows read
-- off through their own keys. The page's folder tabs: Options.lua's
-- CreateRangeHintPanel, 2026-12-11.)
ns.RANGE_ALERTS_TABS = "Range Vision/page"
local ALERTS_ON = "tabOn:" .. ns.RANGE_ALERTS_TABS .. ":1"
-- On by its page's switches, held to CineMode or not (its page, a Test, Edit Mode).
function ns.RangeHintPageOn()
	return ns.PageSetting("handleRangeHint") and not (ns.db and ns.db[ALERTS_ON] == false) and true or false
end
local Testing -- (below: a Test or Edit Mode running)
-- Running now: its page on, and CineMode on or its tick Always (ns.OUTSIDE_CINE), or a Test or Edit Mode up.
function ns.RangeHintOn()
	if ns.Setting("handleRangeHint") then return not (ns.db and ns.db[ALERTS_ON] == false) end
	return Testing ~= nil and ns.RangeHintPageOn() and Testing() or false
end

-- Where: its own Show in row (as Damage Vision's: a Vision's, not a HUD row),
-- In combat ticked to start with, as its HUD row had. Out of CineMode it
-- shows wherever it's on; a Test or Edit Mode shows it anywhere.
local ROW_KEY = "range:vision"
ns.RANGE_VISION_ROW = ROW_KEY
ns.CINE_SHOW_SETTING[ROW_KEY] = "rangeVisionAlways"
ns.LIST_DEFAULTS.combatShow[ROW_KEY] = true
DEFAULTS.rangeVisionAlways = false

-- The places (Tools/range-vision-alerts-plan.md, the user 2026-12-11): one row
-- each on the page, one look each ("you cant have 2 under yous"), and each its
-- own range check (melee or any attack on your bars), its own When and its own
-- Show in row, Always ticked to start with. Click's range is asked as you
-- click (ns.RangeClickAnswer), never watched: not one of RANGED. (The one row
-- above, range:vision: kept for Migrations.lua.)
-- (Self: the game's Self highlight, a row of its own since 2026-12-11, the
-- user: "why isnt self highlight its own row?"; before, a tick on Under you,
-- its spell, When and Show in Under you's.)
-- (Frame: your target's frame, its portrait, 2026-12-12.)
-- (Rows, the user 2026-12-18; Tools/range-rows-plan.md: the Alerts tab starts
-- with ONE row and "+ Add row" adds a row of any type. Every type has its rows
-- as named SLOTS, each with its own look, spell, When, keep time and Show in
-- (the keys the loops below make): You (7: the looks that can run at once),
-- Self, Plate (3), Frame (2), Edge (2), Camera (2), Click (4), Sound (3).
-- A slot after the first is added by its flag rangeCopy<Slot>; the first of
-- each type is the row every player has, listed while its look is not None.
-- A look is held by one row of its type: the first that picked it. Every slot is
-- in PLACES (RANGED, but Click's) always, so every loop below gives them keys.
-- ns.RANGE_PLACES stays the seven rows every player has.)
ns.RANGE_TYPES = { "You", "Self", "Plate", "Frame", "Edge", "Camera", "Click", "Sound" }
ns.RANGE_SLOTS_OF = {
	You = { "You", "You2", "You3", "You4", "You5", "You6", "You7" },
	Self = { "Self", "Self2" },
	Plate = { "Plate", "Plate2", "Plate3", "Plate4", "Plate5", "Plate6" }, -- (six since 2026-12-25: several icons in a place)
	Frame = { "Frame", "Frame2", "Frame3", "Frame4", "Frame5", "Frame6" },
	Edge = { "Edge", "Edge2" },
	Camera = { "Camera", "Camera2" },
	Click = { "Click", "Click2", "Click3", "Click4" },
	Sound = { "Sound", "Sound2", "Sound3" },
}
local PLACES, RANGED = {}, {}
ns.RANGE_SLOTS, ns.RANGE_COPIES_OF = {}, {}
local BASE_OF_SLOT = {}
for _, type in ipairs(ns.RANGE_TYPES) do
	local list = ns.RANGE_SLOTS_OF[type]
	for i, slot in ipairs(list) do
		if type ~= "Sound" then
			PLACES[#PLACES + 1] = slot
			if type ~= "Click" then RANGED[#RANGED + 1] = slot end
		end
		if i > 1 then
			BASE_OF_SLOT[slot] = type
			ns.RANGE_SLOTS[#ns.RANGE_SLOTS + 1] = slot
			ns.RANGE_COPIES_OF[type] = ns.RANGE_COPIES_OF[type] or {}
			table.insert(ns.RANGE_COPIES_OF[type], slot)
			DEFAULTS["rangeCopy" .. slot] = false
		end
	end
end
ns.RANGE_PLACES = { "You", "Self", "Plate", "Frame", "Edge", "Camera", "Click" }
ns.RANGE_ALL_PLACES, ns.RANGE_RANGED_PLACES = PLACES, RANGED
ns.RANGE_BASE_OF_SLOT = BASE_OF_SLOT
ns.RANGE_MAX_ROWS = 12
-- Whether a row has been added (a first row of its type: always there).
function ns.RangeSlotAdded(slot)
	if not BASE_OF_SLOT[slot] then return true end
	local db = ns.db
	return db ~= nil and db["rangeCopy" .. slot] == true
end
-- A place's own switch on the page (2026-12-25): off, none of its rows run, all of them kept.
ns.RANGE_OFF_KEY = {}
for _, type in ipairs(ns.RANGE_TYPES) do
	ns.RANGE_OFF_KEY[type] = "rangeOff" .. type
	DEFAULTS["rangeOff" .. type] = false
	for _, slot in ipairs(ns.RANGE_SLOTS_OF[type]) do ns.RANGE_OFF_KEY[slot] = "rangeOff" .. type end
end
function ns.RangePlaceOff(slot)
	local db = ns.db
	return db ~= nil and db[ns.RANGE_OFF_KEY[slot]] == true
end
local PLACE_ROW, PLACE_BIT = {}, {}
ns.RANGE_PLACE_ROW = PLACE_ROW
for i, place in ipairs(PLACES) do
	local key = "range:" .. place:lower()
	PLACE_ROW[place], PLACE_BIT[place] = key, 2 ^ (i - 1)
	ns.CINE_SHOW_SETTING[key] = "rangePlaceAlways" .. place
	DEFAULTS["rangePlaceAlways" .. place] = true
end
-- When a place shows: "out" (while out of range), "in" (while in range),
-- "arrive" (as you come into range, held ARRIVE_HOLD s), "leave" (as you go out);
-- "pressout" and "pressin" (the user, 2026-12-12: "on a press of that spell"):
-- an attack you press, too far for it or going off, held the same time.
-- "always" (2026-12-25): out of range and in it, in two colors.
local ARRIVE_HOLD = 1.5
ns.RANGE_WHEN = { "always", "out", "in", "arrive", "leave", "pressout", "pressin" }
local PRESS_WHEN = { pressout = true, pressin = true }
ns.RANGE_PRESS_WHEN = PRESS_WHEN
for _, place in ipairs(RANGED) do DEFAULTS["rangePlaceWhen" .. place] = "out" end
local WHEN_KEY = {}
for _, place in ipairs(RANGED) do WHEN_KEY[place] = "rangePlaceWhen" .. place end
-- Show for at least (the user, 2026-12-12: the camera and edge effects are
-- "quick jarring if you happen to target an enemy right before you cross the
-- range threshold"; Tools/range-vision-min-time-plan.md): seconds a place's
-- look stays up once it's up, counted from when it came up. Coming in, going
-- out and the presses: how long they show, never under KEEP.moment (at 0
-- they'd never show). Not Click's: its style's Length and Speed.
local KEEP = { key = {}, moment = 0.5,
	-- (Another enemy targeted: these two finish their time, a tab from a far
	-- enemy to a near one jolts the same; the rest are about the target itself.)
	stays = {} }
for _, type in ipairs({ "Camera", "Edge" }) do
	for _, slot in ipairs(ns.RANGE_SLOTS_OF[type]) do KEEP.stays[slot] = true end
end
for _, place in ipairs(RANGED) do
	KEEP.key[place] = "rangePlaceKeep" .. place
	DEFAULTS[KEEP.key[place]] = ARRIVE_HOLD
end
ns.RANGE_KEEP_KEY = KEEP.key
-- How long coming in, going out or a press shows, from its setting (nil: the default).
function ns.RangeMomentTime(keep) return math.max(KEEP.moment, keep or ARRIVE_HOLD) end
function KEEP.Of(place)
	local db = ns.db
	return tonumber(db and db[KEEP.key[place]]) or ARRIVE_HOLD
end
-- Click's When (the user, 2026-12-12: "range vision Click needs an option for
-- when"): "any" (every click), "out" or "in", your target's range as you click.
ns.RANGE_CLICK_WHEN = { "any", "out", "in" }
DEFAULTS.rangePlaceWhenClick = "any"
for _, slot in ipairs(ns.RANGE_SLOTS_OF.Click) do DEFAULTS["rangePlaceWhen" .. slot] = "any" end
-- Whether a click plays with that answer (nil: the game gave none).
function ns.RangeClickPlays(when, reaches)
	if when == "out" then return reaches == false end
	if when == "in" then return reaches == true end
	return true
end

-- Sound (the user, 2026-12-12; Tools/range-vision-sound-plan.md): not a place,
-- nothing to show, a row of its own: a sound as you come into range and one
-- as you go out (0: none), each picked on our Sounds panel, its own range
-- check and Show in row. Off to start with.
PLACE_ROW.Sound = "range:sound"
ns.CINE_SHOW_SETTING["range:sound"] = "rangePlaceAlwaysSound"
DEFAULTS.rangePlaceAlwaysSound = true
DEFAULTS.rangeSoundIn, DEFAULTS.rangeSoundOut = 0, 0
-- (More Sound rows, 2026-12-18: Sound2 and Sound3, each its own pair of sounds,
-- spell, Show in row and When-free: they play as the answer turns.)
for i = 2, #ns.RANGE_SLOTS_OF.Sound do
	local slot = ns.RANGE_SLOTS_OF.Sound[i]
	PLACE_ROW[slot] = "range:" .. slot:lower()
	ns.CINE_SHOW_SETTING[PLACE_ROW[slot]] = "rangePlaceAlways" .. slot
	DEFAULTS["rangePlaceAlways" .. slot] = true
	DEFAULTS["rangeSoundIn" .. slot:sub(6)], DEFAULTS["rangeSoundOut" .. slot:sub(6)] = 0, 0
end
-- The master Show in row (the user 2026-12-18, "Combine with rows"): a row on top
-- of the page, "All rows", ANDed with each row's own. Always to start with, so
-- nothing changes for a player who never opens it.
local MASTER_ROW = "range:all"
ns.RANGE_ALL_ROW = MASTER_ROW
ns.CINE_SHOW_SETTING[MASTER_ROW] = "rangeAllAlways"
DEFAULTS.rangeAllAlways = true
-- The two sounds' ids now (0: none), of a Sound row (nil: the first's).
local SOUND_IN, SOUND_OUT = { Sound = "rangeSoundIn" }, { Sound = "rangeSoundOut" }
for i = 2, #ns.RANGE_SLOTS_OF.Sound do
	local slot = ns.RANGE_SLOTS_OF.Sound[i]
	SOUND_IN[slot], SOUND_OUT[slot] = "rangeSoundIn" .. slot:sub(6), "rangeSoundOut" .. slot:sub(6)
end
ns.RANGE_SOUND_KEYS = { into = SOUND_IN, out = SOUND_OUT } -- ([slot] = the setting)
function ns.RangeSounds(slot)
	local db = ns.db
	slot = slot or "Sound"
	return tonumber(db and db[SOUND_IN[slot]]) or 0, tonumber(db and db[SOUND_OUT[slot]]) or 0
end
-- (anyway: a sound is picked, Sound's switch on or not.)
function ns.RangeSoundOn(slot, anyway)
	if slot and ns.RangeSlotAdded and not ns.RangeSlotAdded(slot) then return false end
	if not anyway and ns.RangePlaceOff(slot or "Sound") then return false end
	local into, out = ns.RangeSounds(slot)
	return into ~= 0 or out ~= 0
end

local hereAt, hereNow = {}, {}
local MASTER_PLACE = "All" -- (its row range:all: PLACE_ROW.All)
PLACE_ROW.All = MASTER_ROW
-- Whether a place's Show in row says here now (nil: Under you's).
function ns.RangeVisionHere(place)
	if Testing and Testing() then return true end
	if not (ns.IsCineModeOn and ns.IsCineModeOn()) then return true end
	place = place or "You"
	local now = GetTime()
	if now - (hereAt[place] or -1) >= 0.25 then -- (asked a few times a second, not each frame)
		hereAt[place] = now
		local ok, here = pcall(ns.RowOnNow, PLACE_ROW[place] or ROW_KEY, nil, true)
		-- (The master row, "All rows": ANDed with the row's own. Always to start with.)
		-- (Ticked Always, as it starts: no second question at all.)
		if ok and here and place ~= MASTER_PLACE and ns.db and ns.db.rangeAllAlways == false then
			here = ns.RangeVisionHere(MASTER_PLACE)
		end
		hereNow[place] = ok and here and true or false
	end
	return hereNow[place]
end
-- Every place's here as one number (a bit each): one compare to see a change.
local function HereMask()
	local mask = 0
	for _, place in ipairs(PLACES) do
		if ns.RangeVisionHere(place) then mask = mask + PLACE_BIT[place] end
	end
	return mask
end
local function HereNow() wipe(hereAt) end -- (asked again at once: a fight started)
-- (Its first spot is where you stand, in and out of Shoulder Cam (the user,
-- 2026-12-02: "the default location for under you effects should be right
-- where the player is"); over your shoulder, Frames follow you slides it
-- across with you. 0.40 up: over the cast bar (at 0.33 it sat on it, the
-- user's shot 2026-12-02: "clashes with the cast bar"), which sits on the
-- personal resource bars just under your feet (Profiles/Layouts.lua's 330;
-- at 0.3 the mark sat on those, run qeb71). Before: 0.19, under the bars and
-- the swing timer (run q85c2), low under you even lifted +100 over the shoulder.)
DEFAULTS.rangeHintX, DEFAULTS.rangeHintY = 0.5, 0.40
-- (UI pixels right of it: a row of icons from before it was centered on the spot, kept where it was, Migrations.lua's
-- ns.RangeRowKeepForImport. Gone once the spot is moved.)
DEFAULTS.rangeHintNudge = 0
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE",
	"WARLOCK", "MONK", "DRUID", "DEMONHUNTER", "EVOKER" }
for _, class in ipairs(CLASSES) do
	-- (The page's spell, "talents" to start with; a row's, "page": the page's. Both "auto", the longest attack on your bars,
	-- before 2026-12-25: a player's from then keeps it, Migrations.lua's ns.RangePageForOld.)
	DEFAULTS["rangeHintSpell" .. class] = "talents"
	for _, place in ipairs(PLACES) do DEFAULTS["rangePlaceSpell" .. place .. class] = "page" end
	for _, slot in ipairs(ns.RANGE_SLOTS_OF.Sound) do DEFAULTS["rangePlaceSpell" .. slot .. class] = "page" end
	-- (Which presses count, for the two press Whens: "any", "ranged", "melee",
	-- or the attacks picked, their ids joined by commas.)
	for _, place in ipairs(RANGED) do DEFAULTS["rangePlacePress" .. place .. class] = "any" end
end

-- A copy taken away (the page's Remove): every setting of its back to its default,
-- so the next Duplicate starts clean. Not the base rows.
function ns.RangeResetSlot(slot)
	if not BASE_OF_SLOT[slot] then return end
	local db = ns.db
	if not db then return end
	db["rangeCopy" .. slot], db["rangeLook" .. slot] = nil, nil
	db["rangePlaceWhen" .. slot], db["rangePlaceAlways" .. slot] = nil, nil
	if KEEP.key[slot] then db[KEEP.key[slot]] = nil end
	db["rangeIconLook" .. slot] = nil
	local into, out = ns.RANGE_SOUND_KEYS.into[slot], ns.RANGE_SOUND_KEYS.out[slot]
	if into then db[into], db[out] = nil, nil end
	for _, class in ipairs(CLASSES) do
		db["rangePlaceSpell" .. slot .. class], db["rangePlacePress" .. slot .. class] = nil, nil
	end
	-- (The look's own press and click settings stay; they are the type's.)
end

local CHECK_EVERY = 0.1 -- seconds between range checks

-- ---------------------------------------------------------------------------
-- The look (Style hub > Range Hint Style, Style/RangeHintStyle.lua; its page
-- switch rangeHintStyle, its folder tabs each a container). Defaults here, so
-- the mark draws with Style left out: the first look, a gold chevron,
-- no words, fading in and out in 0.35 s.
-- (Tools/range-hint-style-plan.md, built 2026-11-25. The spell's name under
-- it by default till 2026-12-03, the user: "make the default chevron not have
-- the text".)
-- ---------------------------------------------------------------------------
DEFAULTS.rangeHintStyle = true
-- Mark (tab 1)
-- (The mark is the spell's icon: its Shape and Line gone 2026-12-05 with
-- Under you's Mark, the user: "Yes, do it". Its part's Enable is its on/off.)
-- (1.5: 36 px. At 24 the two-layer art's rim and shading were lost on a big
-- screen, run q57bb; the user 2026-12-03: "Yes, do both".)
DEFAULTS.rangeHintScale = 1.5
DEFAULTS.rangeHintColorBy = "custom" -- custom, theme, class, school
-- (The Look picker's gold since 2026-12-13, the user: "look like the gold color
-- in the preview"; a soft orange before. Migrations.lua's ns.RangeMarkGold.)
DEFAULTS.rangeHintR, DEFAULTS.rangeHintG, DEFAULTS.rangeHintB = 1, 0.82, 0
-- (The page's In range color, 2026-12-25: Always in range, and the moment a look comes in. Click's blue.)
DEFAULTS.rangeHintInR, DEFAULTS.rangeHintInG, DEFAULTS.rangeHintInB = 0.36, 0.72, 1
-- (Under you's icon red while out of range, and the attack's cooldown on it: off, it came without them.)
DEFAULTS.rangeHintRed, DEFAULTS.rangeHintCooldown = false, false
DEFAULTS.rangeHintAlpha = 1 -- its opacity once faded in
DEFAULTS.rangeHintGlow = 0 -- a soft halo behind it, 0 (none) to 1
-- (Off since 2026-12-13, the user: as its picture in the Look picker. On before:
-- Migrations.lua's ns.RangeIconOwnColors.)
DEFAULTS.rangeHintIconTint = false -- on: the spell's icon grey, in the mark's color
DEFAULTS.rangeHintIconRound = false
-- Text (tab 2)
DEFAULTS.rangeHintText = "none" -- spell, words ("Out of range"), farclose (Too far / Too close), spellrange, none
DEFAULTS.rangeHintSide = "below" -- below, above, left, right
DEFAULTS.rangeHintGap = 0
DEFAULTS.rangeHintFont = "game" -- the game's, "general" (General's), or a font of the Style pages'
DEFAULTS.rangeHintTextSize = 1
DEFAULTS.rangeHintTextColor = "custom" -- custom, mark (the mark's color), white
DEFAULTS.rangeHintTextR, DEFAULTS.rangeHintTextG, DEFAULTS.rangeHintTextB = 1, 0.89, 0.4
DEFAULTS.rangeHintOutline = 0 -- 0 none, 1 thin, 2 thick
DEFAULTS.rangeHintShadow = "on" -- on, none
DEFAULTS.rangeHintCase = "asis" -- asis, upper, lower
-- Background (tab 3)
DEFAULTS.rangeHintBack = "none" -- none, pill (a soft dark pill), panel (the theme's panel color)
DEFAULTS.rangeHintBackAlpha = 0.5
DEFAULTS.rangeHintPad = 6
DEFAULTS.rangeHintBorder = "none" -- none, thin (a dark line), mark (a line in the mark's color)
-- Motion (tab 4)
DEFAULTS.rangeHintFadeIn, DEFAULTS.rangeHintFadeOut = 0.35, 0.35 -- seconds
DEFAULTS.rangeHintDelay = 0 -- seconds out of range before it shows
DEFAULTS.rangeHintEnter = "fade" -- fade, rise, grow
DEFAULTS.rangeHintPulse = "off" -- off, start (its first 3 s), always
DEFAULTS.rangeHintHideAfter = 0 -- seconds out of range before it goes again; 0: never
-- (A Sound tab, a soft cue as it came up: built and removed 2026-11-25, the user.)

-- The page's folder tabs (the Style Studio editor's parts, each with an
-- Enable), each a container: switched off, what's on it is OFF, not its
-- default (the user, 2026-11-25: "I have text disabled and I still see
-- text"): Mark off, no shape; Text off, no words; Background off, nothing
-- behind; Motion off, no motion (up and gone at once). Its other settings
-- read their defaults. The page switched off: the first look, as every
-- Style page. Its saved switches: "tabOn:<id>:<n>" (as CdmStyle's).
ns.RANGE_STYLE_TABS = "Range Hint Style/look"
local TAB_OF = {}
for tab, keys in ipairs({
	{ "rangeHintScale", "rangeHintColorBy", "rangeHintR", "rangeHintG",
		"rangeHintB", "rangeHintAlpha", "rangeHintGlow", "rangeHintIconTint", "rangeHintIconRound" },
	{ "rangeHintText", "rangeHintSide", "rangeHintGap", "rangeHintFont", "rangeHintTextSize", "rangeHintTextColor",
		"rangeHintTextR", "rangeHintTextG", "rangeHintTextB", "rangeHintOutline", "rangeHintShadow", "rangeHintCase" },
	{ "rangeHintBack", "rangeHintBackAlpha", "rangeHintPad", "rangeHintBorder" },
	{ "rangeHintFadeIn", "rangeHintFadeOut", "rangeHintDelay", "rangeHintEnter", "rangeHintPulse",
		"rangeHintHideAfter" },
}) do
	for _, key in ipairs(keys) do TAB_OF[key] = tab end
end
ns.RANGE_STYLE_TAB_OF = TAB_OF
-- (Each tab's switch key built once: a format at every setting read, a new
-- string each time once collected, 1.6 KB a layout, offline 2026-12-02.)
local TAB_KEY = {}
for n = 1, 4 do TAB_KEY[n] = ("tabOn:%s:%d"):format(ns.RANGE_STYLE_TABS, n) end
function ns.RangeStyleTabOn(n)
	local db = ns.db
	local key = TAB_KEY[n] or ("tabOn:%s:%d"):format(ns.RANGE_STYLE_TABS, n)
	return not (db and db[key] == false)
end
-- A part switched off: these instead of the defaults.
local OFF_VALUE = {
	rangeHintText = "none", rangeHintBack = "none", rangeHintBorder = "none",
	rangeHintFadeIn = 0, rangeHintFadeOut = 0, rangeHintDelay = 0, rangeHintEnter = "fade",
	rangeHintPulse = "off", rangeHintHideAfter = 0,
}
ns.RANGE_STYLE_OFF = OFF_VALUE
-- The look now: each setting as the page says (its own while the page and
-- its part are on; its part off, OFF_VALUE or its default); the defaults
-- with Style left out or the page off.
local look = setmetatable({}, { __index = function(_, key)
	if not ns.StyleLook then return DEFAULTS[key] end
	local tab = TAB_OF[key]
	local partOff = tab and not ns.RangeStyleTabOn(tab)
	if partOff and OFF_VALUE[key] ~= nil and ns.StyleOn("rangeHintStyle") then return OFF_VALUE[key] end
	local value = ns.StyleLook("rangeHintStyle", partOff)[key]
	if value == nil then return DEFAULTS[key] end -- (never nil: a setting not saved yet)
	return value
end })
ns.RangeHintLook = look

-- An icon's own look over its place's (2026-12-29, the user: "edit all or a few of them"). One setting an icon: "" for
-- nothing of its own, else "scale=1.2;border=thin"; what it doesn't say is its place's, as every icon was before.
-- Cost: a setting read is two table lookups; the text is taken apart again only when it changed.
do
	local PLACE_KEYS = { You = { scale = "rangeHintScale", red = "rangeHintRed", cooldown = "rangeHintCooldown", flash = "rangeIconYouFlash",
		alpha = "rangeHintAlpha", glow = "rangeHintGlow", tint = "rangeHintIconTint", round = "rangeHintIconRound", back = "rangeHintBack",
		backAlpha = "rangeHintBackAlpha", pad = "rangeHintPad", border = "rangeHintBorder" } }
	local NAME_OF, OWN_KEY = {}, {}
	for name, key in pairs(PLACE_KEYS.You) do NAME_OF[key] = name end
	for _, place in ipairs({ "Plate", "Frame" }) do
		local p = "rangeIcon" .. place
		PLACE_KEYS[place] = { scale = p .. "Size", red = p .. "Red", cooldown = p .. "Cooldown", flash = p .. "Flash" }
	end
	for place in pairs(PLACE_KEYS) do
		for _, slot in ipairs(ns.RANGE_SLOTS_OF[place]) do
			OWN_KEY[slot] = "rangeIconLook" .. slot
			DEFAULTS[OWN_KEY[slot]] = ""
		end
	end
	ns.RANGE_ICON_LOOK_KEY = OWN_KEY
	-- (The rest of a nameplate's or target frame's icon, as it's always been there: a dark line round it, nothing behind.)
	local PLAIN = { alpha = 1, glow = 0, tint = false, round = false, back = "none", backAlpha = 0.5, pad = 6, border = "thin" }
	local ORDER = { "scale", "red", "cooldown", "flash", "alpha", "glow", "tint", "round", "back", "backAlpha", "pad", "border",
		"r", "g", "b", "inR", "inG", "inB" }
	local MOST = { scale = 5, alpha = 1, glow = 1, backAlpha = 1, pad = 40, r = 1, g = 1, b = 1, inR = 1, inG = 1, inB = 1 }
	local WORDS = { back = { none = true, pill = true, panel = true }, border = { none = true, thin = true, mark = true } }
	local function Parse(raw)
		local own = {}
		for name, text in (type(raw) == "string" and raw or ""):gmatch("(%a+)=([^;]+)") do
			if MOST[name] then
				local n = tonumber(text)
				if n and n == n then own[name] = math.max(name == "scale" and 0.3 or 0, math.min(MOST[name], n)) end
			elseif WORDS[name] then
				if WORDS[name][text] then own[name] = text end
			elseif PLACE_KEYS.You[name] and (text == "1" or text == "0") then
				own[name] = text == "1"
			end
		end
		return own
	end
	local read, NONE = {}, { own = {} } -- ([slot] = its text, and what it says)
	local function Kept(slot)
		local key = OWN_KEY[slot]
		if not key then return NONE end
		local raw, kept = ns.db and ns.db[key] or "", read[slot]
		if not kept or kept.raw ~= raw then
			local own = Parse(raw)
			kept = { raw = raw, own = own, fancy = (own.alpha or 1) < 1 or (own.glow or 0) > 0 or own.tint or own.round
				or (own.back or "none") ~= "none" or (own.border or "thin") ~= "thin" or false }
			read[slot] = kept
		end
		return kept
	end
	local function PlaceSetting(place, name)
		local key = PLACE_KEYS[place] and PLACE_KEYS[place][name]
		if not key then return PLAIN[name] end
		if place == "You" and name ~= "flash" then return look[key] end
		local value = ns.db and ns.db[key]
		if value == nil then return DEFAULTS[key] end
		return value
	end
	function ns.RangeIconSetting(slot, name)
		local value = Kept(slot).own[name]
		if value ~= nil then return value end
		return PlaceSetting(BASE_OF_SLOT[slot] or slot, name)
	end
	-- Whether one on the nameplate or the target frame has a look to draw past the plain icon.
	function ns.RangeIconFancy(slot) return Kept(slot).fancy end
	function ns.RangeIconColor(slot, inside)
		local own = Kept(slot).own
		if inside then return own.inR, own.inG, own.inB end
		return own.r, own.g, own.b
	end
	local function Write(slot, changes)
		local own, parts = Kept(slot).own, {}
		for _, name in ipairs(ORDER) do
			local value = own[name]
			if changes[name] ~= nil then value = changes[name].value end
			if value ~= nil then
				if value == true then value = "1" elseif value == false then value = "0"
				elseif type(value) == "number" then value = ("%.4g"):format(value) end
				parts[#parts + 1] = name .. "=" .. value
			end
		end
		ns.GetDB()[OWN_KEY[slot]] = #parts > 0 and table.concat(parts, ";") or nil
	end
	-- Set for these icons. all: they're every icon of the place, so it's the place's setting where it has one (a look switched
	-- off on the old Look page reads otherwise: then theirs).
	function ns.SetRangeIconSetting(slots, name, value, all)
		local place = slots[1] and (BASE_OF_SLOT[slots[1]] or slots[1])
		local key = place and PLACE_KEYS[place] and PLACE_KEYS[place][name]
		if not place then return end
		if all and key then ns.GetDB()[key] = value end
		local own = value
		if PlaceSetting(place, name) == value then own = nil end
		for _, slot in ipairs(slots) do Write(slot, { [name] = { value = own } }) end
	end
	-- (r nil: the page's color again.)
	function ns.SetRangeIconColor(slots, inside, r, g, b)
		for _, slot in ipairs(slots) do
			if inside then Write(slot, { inR = { value = r }, inG = { value = g }, inB = { value = b } })
			else Write(slot, { r = { value = r }, g = { value = g }, b = { value = b } }) end
		end
	end
	-- The whole look as RangeHintDraw reads it, one table a slot, made once.
	local looks = {}
	function ns.RangeIconLook(slot)
		local one = looks[slot]
		if not one then
			one = setmetatable({}, { __index = function(_, key)
				local name = NAME_OF[key]
				if name then return ns.RangeIconSetting(slot, name) end
				return look[key]
			end })
			looks[slot] = one
		end
		return one
	end
end

-- Spell schools: the game gives no spell's school (C_Spell.GetSpellInfo has
-- none; GetSchoolString only names a mask), so the ranged attacks' here, by
-- spell id. A spell not listed takes the custom color (Color by: School).
-- Colors: the combat log's school colors.
local SCHOOL_COLORS = {
	physical = { 1, 1, 0 }, holy = { 1, 0.9, 0.5 }, fire = { 1, 0.5, 0 }, nature = { 0.3, 1, 0.3 },
	frost = { 0.5, 1, 1 }, shadow = { 0.5, 0.5, 1 }, arcane = { 1, 0.5, 1 },
}
local SPELL_SCHOOL = {
	-- Mage
	[116] = "frost", [133] = "fire", [2136] = "fire", [5143] = "arcane", [30451] = "arcane", [2948] = "fire",
	[11366] = "fire", [30455] = "frost", [44614] = "fire", [44425] = "arcane", [44457] = "fire", [118] = "arcane",
	[2139] = "arcane", [11113] = "fire",
	-- Warlock
	[686] = "shadow", [348] = "fire", [172] = "shadow", [980] = "shadow", [702] = "shadow", [689] = "shadow",
	[1120] = "shadow", [5782] = "shadow", [5676] = "fire", [29722] = "fire", [6353] = "fire", [30108] = "shadow",
	[48181] = "shadow", [50796] = "fire", [17962] = "fire", [17877] = "shadow", [1490] = "shadow", [603] = "shadow",
	[6789] = "shadow", [27243] = "shadow", [1714] = "shadow", [18223] = "shadow",
	-- Priest
	[585] = "holy", [589] = "shadow", [8092] = "shadow", [15407] = "shadow", [14914] = "holy", [34914] = "shadow",
	[2944] = "shadow", [32379] = "shadow", [73510] = "shadow", [8122] = "shadow",
	-- Shaman
	[403] = "nature", [421] = "nature", [8042] = "nature", [8050] = "fire", [8056] = "frost", [51505] = "fire",
	[370] = "nature", [57994] = "nature",
	-- Druid
	[5176] = "nature", [8921] = "arcane", [2912] = "arcane", [5570] = "nature", [339] = "nature", [770] = "nature",
	[78674] = "arcane", [93402] = "nature", [33786] = "nature",
	-- Hunter
	[75] = "physical", [3044] = "arcane", [56641] = "physical", [1978] = "nature", [5116] = "physical",
	[19434] = "physical", [2643] = "physical", [53351] = "physical", [53301] = "fire", [53209] = "nature",
	[77767] = "nature", [19503] = "physical", [20736] = "physical", [2973] = "physical",
	-- Paladin
	[20271] = "holy", [879] = "holy", [24275] = "holy", [31935] = "holy", [20473] = "holy", [62124] = "holy",
	[853] = "holy",
	-- Warrior and rogue
	[2764] = "physical", [57755] = "physical", [100] = "physical", [3018] = "physical", [26679] = "physical",
	-- Death knight
	[47541] = "shadow", [45477] = "frost", [49576] = "physical", [77575] = "shadow", [49184] = "frost",
}
ns.RANGE_SPELL_SCHOOL = SPELL_SCHOOL

local function Plain(value)
	return not (issecretvalue and issecretvalue(value))
end

-- A place's spell setting, per class (nil place: Under you's). Joined once per
-- place: asked each check, a join each time was garbage.
local spellKeyOf = {}
local function SpellKey(place)
	place = place or "You"
	local key = spellKeyOf[place]
	if key then return key end
	local _, class = UnitClass("player")
	if not class then return "rangePlaceSpell" .. place .. "WARRIOR" end -- (not kept: no class yet)
	key = "rangePlaceSpell" .. place .. class
	spellKeyOf[place] = key
	return key
end

-- ---------------------------------------------------------------------------
-- The spells: every attack on your bars with a range, the longest first.
-- ---------------------------------------------------------------------------
local barSpells, barYards, scanned = {}, {}, false
-- (Never Auto's, the user 2026-12-04: a long range no one fights from. Hunter's
-- Mark reaches far past where a hunter can shoot; Soothe (Animal) is 40 yd but
-- no druid plays at 40. Each rank's id. Still in the list to pick.)
local NOT_AUTO = {
	[1130] = true, [14323] = true, [14324] = true, [14325] = true, [53338] = true, [257284] = true, -- Hunter's Mark
	[2908] = true, [8955] = true, [9901] = true, [26995] = true, -- Soothe (Animal)
}
ns.RANGE_NOT_AUTO = NOT_AUTO
-- (A class's own, the user 2026-12-04: a warrior's is Charge, not Throw or
-- Shoot (30) or Heroic Throw; they fight in melee. A rogue keeps Throw.)
local NOT_AUTO_CLASS = {
	WARRIOR = { [2764] = true, [3018] = true, [2480] = true, [7918] = true, [7919] = true, [57755] = true },
}
ns.RANGE_NOT_AUTO_CLASS = NOT_AUTO_CLASS
local fromMacro = {} -- [spell id] = true: only a macro of yours on the bars casts it
local skipped = {} -- NOT_AUTO and your class's, filled in Scan
local autoSpell -- the first of barSpells not skipped, else your first melee attack, found in Scan
-- (byTalents: your talents' main attack on your bars, else autoSpell. Set ranges and distances: Visions/RangeYards.lua.)
local Yards = ns.RangeYards
Yards.byTalents = nil

-- (Each spell's name, ranges and whether it's an attack, kept till your spells
-- or talents change (a talent can change a range): any button changing on your
-- bars looks at all 180 again, and each look asked the game for a new table
-- per attack (its checks: 83 KB a run, /perf 2026-12-28). Only whole, plain answers
-- are kept: a spell the game doesn't know yet is asked again. One small table
-- a spell, once. ns.perfOld.rangeKept: asked each time, as before.)
Yards.kept = {}
local function SpellInfo(id)
	if id < 0 then return nil end -- (a plain distance, Visions/RangeYards.lua's Y.Of: no spell to ask for)
	local kept = Yards.kept[id]
	if kept and not (ns.perfOld and ns.perfOld.rangeKept) then return kept.name, kept.max, kept.min end
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, info = pcall(C_Spell.GetSpellInfo, id)
		if ok and type(info) == "table" then
			local name, most, least = info.name, info.maxRange, info.minRange
			if Plain(name) and Plain(most) and Plain(least) and type(name) == "string" and type(most) == "number"
				and type(least) == "number" then
				Yards.kept[id] = { name = name, max = most, min = least }
			end
			return name, most, least
		end
		return nil
	end
	if GetSpellInfo then
		local name, _, _, _, minRange, maxRange = GetSpellInfo(id)
		return name, maxRange, minRange
	end
end

local function IsHarmful(id)
	local test = C_Spell and C_Spell.IsSpellHarmful or IsHarmfulSpell
	if not test then return false end
	-- (Kept beside its ranges, so only for a spell the game knows.)
	local kept = not (ns.perfOld and ns.perfOld.rangeKept) and Yards.kept[id] or nil
	if kept and kept.harmful ~= nil then return kept.harmful end
	local ok, is = pcall(test, id)
	if kept and ok and Plain(is) and type(is) == "boolean" then kept.harmful = is end
	return ok and is == true
end

-- (Each spell's name and least range noted once, till your spells change:
-- C_Spell.GetSpellInfo hands back a new table each call, and the mark's
-- layout and the too-close check asked several times a second.)
local nameOf, leastOf = {}, {}
local function SpellName(id)
	if not id or id < 0 then return nil end
	local known = nameOf[id]
	if known then return known end
	local name
	if C_Spell and C_Spell.GetSpellName then
		local ok, got = pcall(C_Spell.GetSpellName, id)
		if ok and type(got) == "string" then name = got end
	end
	name = name or (SpellInfo(id))
	if type(name) == "string" and Plain(name) then nameOf[id] = name end
	return name
end
local function LeastRange(id)
	local known = leastOf[id]
	if known ~= nil then return known end
	local _, _, minRange = SpellInfo(id)
	known = type(minRange) == "number" and Plain(minRange) and minRange or 0
	leastOf[id] = known
	return known
end

-- The spells a macro button casts: each one named in its /cast lines ("[stance:3] Claw; Moonfire": both), as a
-- druid's whole bar can be macros (q41fd: Claw and Rake weren't listed).
local CASTS = { cast = true, use = true, castsequence = true }
local function BodySpells(body, add)
	for line in body:gmatch("[^\r\n]+") do
		local command, rest = line:match("^%s*/(%a+)%s+(.+)$")
		if command and CASTS[command:lower()] then
			rest = rest:gsub("%b[]", "")
			for part in rest:gmatch("[^;,]+") do
				-- ("!Prowl", "Claw(Rank 2)", "reset=target Rake")
				local name = part:gsub("reset=%S+", ""):gsub("%(.-%)", ""):gsub("^%s*!?", ""):gsub("%s+$", "")
				local found, spell = pcall(C_Spell and C_Spell.GetSpellInfo or tostring, name)
				if name ~= "" and found and type(spell) == "table" and Plain(spell.spellID) then add(spell.spellID) end
			end
		end
	end
end
-- Forever's GetActionInfo gives a macro button's spell in the form you're in
-- now, never which macro it is (run qdd10: 8928, "spell"; some give a number and
-- ""). Found again by the button's name and that spell in its lines: its
-- other forms' attacks then too. The book: every macro's name and spells, read
-- once (about 2 ms with 17 of them, run q11e9) and kept till your macros or your
-- spells change: your bars are looked at again far more often than that.
local MACROS = 138 -- (120 for the account, 18 for the character)
local macroBook
local function MacroBook()
	if macroBook then return macroBook end
	local book = {}
	macroBook = book
	if not GetMacroInfo then return book end
	for i = 1, MACROS do
		local ok, name, _, body = pcall(GetMacroInfo, i)
		if ok and type(body) == "string" and Plain(body) then
			local spells = {}
			BodySpells(body, function(spell) spells[#spells + 1] = spell end)
			book[i] = { name = name, spells = spells }
		end
	end
	return book
end
local function MacroSpells(slot, id, sub, book, add)
	if sub ~= "spell" then
		for _, spell in ipairs(book[id] and book[id].spells or {}) do add(spell) end
		return
	end
	add(id)
	local shown = SpellName(id)
	local ok, label = pcall(GetActionText or tostring, slot)
	for i = 1, MACROS do
		local macro = book[i]
		if macro and shown and (not ok or not GetActionText or macro.name == label) then
			local has = false
			for _, spell in ipairs(macro.spells) do if SpellName(spell) == shown then has = true end end
			if has then for _, spell in ipairs(macro.spells) do add(spell) end end
		end
	end
end
-- (Melee range, the user 2026-12-02: the melee attacks on your bars, in the
-- order they sit, a range of 0 to 5. Not Auto Attack: the game answers nothing
-- for its range (nil), rule retail.spellrange.plain-in-combat.)
local meleeSpells, meleeKnown = {}, {}
local AUTO_ATTACK = 6603
local function Scan()
	wipe(barSpells)
	wipe(barYards)
	wipe(meleeSpells)
	wipe(meleeKnown)
	wipe(fromMacro)
	scanned = true
	Yards.scans = (Yards.scans or 0) + 1
	if not GetActionInfo then return end
	local function Add(id, macro)
		if not macro then fromMacro[id] = nil end
		if not barYards[id] then
			local _, maxRange, minRange = SpellInfo(id)
			-- (Classic Era gives Auto Shot's the wrong way round: the larger is the range.)
			if type(minRange) == "number" and Plain(minRange) and type(maxRange) == "number" and Plain(maxRange)
				and minRange > maxRange then
				maxRange = minRange
			end
			if type(maxRange) == "number" and Plain(maxRange) and maxRange > 5 and IsHarmful(id) then
				barYards[id] = maxRange
				barSpells[#barSpells + 1] = id
			elseif id ~= AUTO_ATTACK and (maxRange == nil or (type(maxRange) == "number" and Plain(maxRange) and maxRange <= 5))
				and IsHarmful(id) and not barYards[id] then
				barYards[id] = 5
				meleeSpells[#meleeSpells + 1] = id
				-- (A range of 0 to 5 known first; one the game gives none for after:
				-- Growl and Demoralizing Roar came in with no range on a druid, run qa509.)
				meleeKnown[id] = maxRange ~= nil
			end
		end
	end
	-- (The attacks your macros cast too: with every attack in a macro, Auto
	-- found none and nothing ever showed. Audit 2026-12-12.)
	local function AddMacro(id)
		if barYards[id] then return end
		Add(id, true)
		if barYards[id] then fromMacro[id] = true end
	end
	for slot = 1, 180 do
		local ok, kind, id, sub = pcall(GetActionInfo, slot)
		if ok and type(id) == "number" and Plain(id) then
			if kind == "spell" then
				Add(id)
			elseif kind == "macro" then
				MacroSpells(slot, id, sub, MacroBook(), AddMacro)
			end
		end
	end
	table.sort(barSpells, function(a, b)
		if barYards[a] ~= barYards[b] then return barYards[a] > barYards[b] end
		return a < b
	end)
	wipe(skipped)
	for id in pairs(NOT_AUTO) do skipped[id] = true end
	local _, class = UnitClass("player")
	local extra = NOT_AUTO_CLASS[class]
	if extra then
		for id in pairs(extra) do skipped[id] = true end
	end
	autoSpell = nil
	for _, id in ipairs(barSpells) do
		if not skipped[id] then autoSpell = id; break end
	end
	-- (Melee: those with a known range first, each group in their bars' order.)
	local order = {}
	for i, id in ipairs(meleeSpells) do order[id] = i end
	table.sort(meleeSpells, function(a, b)
		if meleeKnown[a] ~= meleeKnown[b] then return meleeKnown[a] end
		return order[a] < order[b]
	end)
	-- (No ranged attack to go by: your melee's. Before, a new rogue or warrior
	-- turned Range Vision on and nothing ever showed. Audit 2026-12-12.)
	autoSpell = autoSpell or meleeSpells[1]
	Yards.byTalents = Yards.ByTalents(barSpells, SpellName) or autoSpell
end

-- The page's own spell setting, this class's ("page": as a place).
function Yards.PageKey()
	local key = Yards.pageKey
	if key then return key end
	local _, class = UnitClass("player")
	if not class then return "rangeHintSpellWARRIOR" end -- (not kept: no class yet)
	key = "rangeHintSpell" .. class
	Yards.pageKey = key
	return key
end
-- A pick as a spell: its id, or what it stands for now ("melee", "talents", else the longest attack on your bars).
function Yards.SpellOf(picked)
	if type(picked) == "number" then return picked end
	if not scanned then Scan() end
	if picked == "melee" then return meleeSpells[1] end
	if picked == "talents" then return Yards.byTalents end
	return autoSpell
end
-- Your bars' count: another number once they were read again.
function Yards.Bars()
	if not scanned then Scan() end
	return Yards.scans
end
-- The spell a row asks now: its own pick; "page" (as it starts): the page's; that "talents": your talents' main attack.
-- "auto": the longest attack on your bars (no ranged one: your melee's), as every row had before 2026-12-25.
local function ChosenSpell(place)
	local db = ns.GetDB()
	local picked = db and db[place == "page" and Yards.PageKey() or SpellKey(place)]
	if picked == nil or picked == "page" then
		picked = db and db[Yards.PageKey()]
		if picked == nil then picked = "talents" end
	end
	return Yards.SpellOf(picked)
end
ns.RangeHintChosenSpell = ChosenSpell -- (the page's preview: Under you's spell icon)

-- The Spell list, of the page (place "page") or a row: the page's Auto, or Same as the page; then each attack on your bars,
-- the one picked kept in the list even off your bars now. (yards: how far it reaches, its set range if it has one.)
-- A row's pick as its list has it: one that follows the page's spell (every row starts so) says that spell. The page's has no
-- list of its own since 2026-12-29; a player's from before still counts, till the row picks another.
function ns.RangeRowSpell(slot)
	local db = ns.GetDB()
	local picked = db and db[SpellKey(slot)]
	if picked == nil or picked == "page" then picked = db and db[Yards.PageKey()] or "talents" end
	return picked
end
function ns.SetRangeRowSpell(slot, value)
	local db = ns.GetDB()
	if value == "talents" and (db[Yards.PageKey()] or "talents") == "talents" then value = "page" end -- (as it starts)
	db[SpellKey(slot)] = value
end
function ns.RangeHintChoices(place)
	Scan()
	local db = ns.GetDB()
	local onPage = place == "page"
	local picked = db and db[onPage and Yards.PageKey() or SpellKey(place)]
	if not onPage then picked = ns.RangeRowSpell(place) end
	local list = {}
	local function Add(value, spell, text)
		list[#list + 1] = { value = value, spell = spell, text = text, yards = spell and (Yards.Of(spell) or barYards[spell]) or nil,
			own = spell and barYards[spell] or nil }
	end
	local auto = Yards.byTalents
	Add("talents", auto, auto and L["Auto (%s)"]:format(SpellName(auto) or "?") or L["Auto (no attack spell on your bars)"])
	-- (Only for who has it, from before your talents picked.)
	if picked == "auto" then
		Add("auto", autoSpell, autoSpell and L["Longest range (%s)"]:format(SpellName(autoSpell) or "?") or L["Longest range"])
	end
	-- (Melee range: your first melee attack's reach, its name shown.)
	local melee = meleeSpells[1]
	Add("melee", melee, melee and L["Melee range (%s)"]:format(SpellName(melee) or "?") or L["Melee range (no melee attack on your bars)"])
	local seen = {}
	for _, id in ipairs(barSpells) do
		seen[id] = true
		Add(id, id, SpellName(id) or tostring(id))
	end
	-- (Not a plain distance, below 0: no attack, the page lists those apart. It was there as "-20, 20 yd".)
	if type(picked) == "number" and picked > 0 and not seen[picked] then
		local _, far = SpellInfo(picked)
		Add(picked, picked, SpellName(picked) or tostring(picked))
		if type(far) == "number" and Plain(far) and far > 0 then
			local entry = list[#list]
			entry.own, entry.yards = far, entry.yards or far
		end
	end
	return list
end
ns.RangeSpellName = SpellName
-- How far an attack reaches by the game (its set range apart); nil: it doesn't say.
function ns.RangeSpellReach(spell)
	if not spell then return nil end
	if spell < 0 then return Yards.Of(spell) end
	if not scanned then Scan() end
	if barYards[spell] then return barYards[spell] end
	local _, far = SpellInfo(spell)
	return type(far) == "number" and Plain(far) and far > 0 and far or nil
end
ns.RangeHintSpellKey = SpellKey
-- A spell picked for one place, or for every place (place nil): the tests.
function ns.RangeHintPickSpell(value, place)
	local db = ns.GetDB()
	if place then db[SpellKey(place)] = value return end
	for _, each in ipairs(RANGED) do db[SpellKey(each)] = value end
end

-- ---------------------------------------------------------------------------
-- Which presses count for a place on Press out or Press in: every attack, the
-- ranged or the melee ones, or the ones picked. A pick is kept by id and also
-- matched by name: a new rank on your bars is another id.
-- ---------------------------------------------------------------------------
local pressKeyOf = {}
local function PressKey(place)
	local key = pressKeyOf[place]
	if key then return key end
	local _, class = UnitClass("player")
	if not class then return "rangePlacePress" .. place .. "WARRIOR" end -- (not kept: no class yet)
	key = "rangePlacePress" .. place .. class
	pressKeyOf[place] = key
	return key
end
ns.RangePressKey = PressKey
function ns.RangePressPick(place)
	local db = ns.GetDB()
	local picked = db and db[PressKey(place)]
	if type(picked) ~= "string" or picked == "" then return "any" end
	return picked
end
-- An attack's kind, "ranged" or "melee" (false: not an attack). Noted once a
-- spell, till your spells change.
local attackKind = {}
local function AttackKind(id)
	local kind = attackKind[id]
	if kind ~= nil then return kind end
	kind = false
	if id ~= AUTO_ATTACK and IsHarmful(id) then
		local _, maxRange, minRange = SpellInfo(id)
		local far = type(maxRange) == "number" and Plain(maxRange) and maxRange or 0
		-- (Classic Era's Auto Shot: its two ranges swapped, as in Scan.)
		if type(minRange) == "number" and Plain(minRange) and minRange > far then far = minRange end
		kind = far > 5 and "ranged" or "melee"
	end
	attackKind[id] = kind
	return kind
end
-- A pick's ids and names as a set, made once per different pick.
local pickSets = {}
local function PickSet(picked)
	local set = pickSets[picked]
	if set then return set end
	set = {}
	for text in picked:gmatch("%d+") do
		local id = tonumber(text)
		set[id] = true
		local name = SpellName(id)
		if name then set[name] = true end
	end
	pickSets[picked] = set
	return set
end
local function PressCounts(place, id)
	local kind = AttackKind(id)
	if not kind then return false end
	local picked = ns.RangePressPick(place)
	if picked == "any" then return true end
	if picked == "ranged" or picked == "melee" then return kind == picked end
	local set = PickSet(picked)
	if set[id] then return true end
	local name = SpellName(id)
	return name ~= nil and set[name] == true
end
ns.RangePressCounts = PressCounts
-- The page's list: each attack on your bars (ranged, longest first, then
-- melee), then any picked one that isn't there now. Asked as it opens.
function ns.RangePressChoices(place)
	Scan()
	local list, seen = {}, {}
	local function Add(id, slot)
		local name = SpellName(id)
		local entry = seen[id] or (name and seen[name])
		if not entry then
			local yards = barYards[id]
			if not yards then
				local _, far = SpellInfo(id)
				if type(far) == "number" and Plain(far) then yards = far end
			end
			entry = { id = id, name = name or tostring(id), kind = AttackKind(id) or "melee", yards = yards, slots = {} }
			list[#list + 1] = entry
			seen[id] = entry
			if name then seen[name] = entry end
		end
		if slot then entry.slots[#entry.slots + 1] = slot end
	end
	-- (The macros' attacks: ranged after the bars' ranged ones, melee last.)
	local macros, book = {}, MacroBook()
	for slot = 1, 180 do
		local ok, kind, id, sub = pcall(GetActionInfo, slot)
		if ok and kind == "macro" and type(id) == "number" and Plain(id) then
			MacroSpells(slot, id, sub, book, function(spell)
				if AttackKind(spell) then macros[#macros + 1] = { spell, slot } end
			end)
		end
	end
	for _, id in ipairs(barSpells) do if not fromMacro[id] then Add(id) end end
	for _, each in ipairs(macros) do if AttackKind(each[1]) == "ranged" then Add(each[1], each[2]) end end
	for _, id in ipairs(meleeSpells) do if not fromMacro[id] then Add(id) end end
	for _, each in ipairs(macros) do if AttackKind(each[1]) == "melee" then Add(each[1], each[2]) end end
	local picked = ns.RangePressPick(place)
	for text in picked:gmatch("%d+") do Add(tonumber(text)) end
	return list
end
-- One attack clicked in that list: from a group, a pick of its own starts with
-- it; else in or out of the pick. The last one out: back to every attack.
function ns.RangePressToggle(place, id)
	local db = ns.GetDB()
	local ids, had = {}, false
	local name = SpellName(id)
	for text in ns.RangePressPick(place):gmatch("%d+") do
		local each = tonumber(text)
		if each == id or (name and SpellName(each) == name) then had = true else ids[#ids + 1] = text end
	end
	if not had then ids[#ids + 1] = tostring(id) end
	db[PressKey(place)] = #ids > 0 and table.concat(ids, ",") or "any"
end

-- ---------------------------------------------------------------------------
-- The mark. CinematicRangeHint is the HUD row's frame (CineMode fades it as
-- its Show in says); the mark inside it fades by range.
-- ---------------------------------------------------------------------------
-- ---------------------------------------------------------------------------
-- Drawing, for the live mark and the Style page's preview alike (so they
-- can't drift): parts made once on a holder, then laid out from the look.
-- ---------------------------------------------------------------------------
local BASE = 24 -- the mark's size at 100%, pixels
local GLOW_FIT = 0.6 -- the shape's share of its glow texture (Media/make_range_art.py)
local ROUND_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local WHITE = "Interface\\Buttons\\WHITE8X8"
-- (A round icon's border: the action bars' rings, each a line 1/45 of its width thicker than the last.)
local ROUND_LINE, LINE_OF = {}, 45
for i = 1, 10 do ROUND_LINE[i] = ART .. "ActionRing" .. i end
-- Fonts in a language with letters of its own keep the game's (ours are Latin only).
local ROMAN = not ({ ruRU = true, koKR = true, zhCN = true, zhTW = true })[GetLocale and GetLocale() or ""]

function ns.RangeHintMakeParts(holder)
	local p = { holder = holder }
	p.back = {}
	for i = 1, 3 do p.back[i] = ns.RangeArtPair(holder:CreateTexture(nil, "BACKGROUND")) end
	p.edges = {}
	for i = 1, 4 do p.edges[i] = holder:CreateTexture(nil, "BORDER") end
	p.glow = holder:CreateTexture(nil, "BORDER", nil, 1)
	p.shape = ns.RangeArtPair(holder:CreateTexture(nil, "ARTWORK"))
	p.text = holder:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	p.baseFont = { p.text:GetFont() }
	return p
end

-- The mark's color by the look: custom, the theme's accent, your class's,
-- or the spell's school (custom for a spell not listed).
-- (inside: the page's In range color instead. slot: an icon's own color first.)
local function MarkColor(spell, inside, slot)
	if slot then
		local r, g, b = ns.RangeIconColor(slot, inside)
		if r and g and b then return r, g, b end
	end
	if inside then return look.rangeHintInR or 1, look.rangeHintInG or 1, look.rangeHintInB or 1 end
	local by = look.rangeHintColorBy
	if by == "theme" and ns.ThemeAccent then
		local c = ns.ThemeAccent(true)
		if type(c) == "table" and c[1] then return c[1], c[2], c[3] end
	elseif by == "class" then
		local _, class = UnitClass("player")
		local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
		if c then return c.r, c.g, c.b end
	elseif by == "school" then
		local c = spell and SCHOOL_COLORS[SPELL_SCHOOL[spell]]
		if c then return c[1], c[2], c[3] end
	end
	return look.rangeHintR or 1, look.rangeHintG or 1, look.rangeHintB or 1
end
ns.RangeHintMarkColor = MarkColor

-- The words for a state: the spell's name, Out of range, Too far / Too
-- close, the spell and its reach, or none.
local function Words(spell, why, name)
	local kind = look.rangeHintText
	if kind == "none" then return nil end
	if kind == "words" then return L["Out of range"] end
	if kind == "farclose" then return why == "too close" and L["Too close"] or L["Too far"] end
	name = name or SpellName(spell) or L["Range Vision"]
	if kind == "spellrange" and spell then
		local _, maxRange = SpellInfo(spell)
		if type(maxRange) == "number" and Plain(maxRange) and maxRange > 0 then
			return L["%s (%d yd)"]:format(name, maxRange)
		end
	end
	return name
end

-- ---------------------------------------------------------------------------
-- Range Vision's two-layer art (Media/make_range_art.py, the user 2026-12-03:
-- "so good that people think it's part of the base game"): a core drawn
-- white and tinted the look's color, and over it a gold rim kept in its own
-- colors. ns.RangeArtPath("chevron_normal") gives the core's path (joined
-- once, kept); ns.RangeArtPair(t) gives a texture its rim, one sublevel up on
-- its own points, that follows its texture, alpha, coords and shown (a
-- texture with no rim, the spell's icon or WHITE, leaves the rim empty).
-- (No closure or string per call: the methods are shared, the rim's path a
-- lookup, RIM_OF.)
-- ---------------------------------------------------------------------------
local RIM_OF, artPaths = {}, {}
local function ArtPath(name)
	local path = artPaths[name]
	if not path then
		path = ART .. "RangeArt_" .. name .. "_core"
		RIM_OF[path] = ART .. "RangeArt_" .. name .. "_rim"
		artPaths[name] = path
	end
	return path
end
ns.RangeArtPath = ArtPath
local function PairSetAlpha(self, a) self.coreSetAlpha(self, a); self.rim:SetAlpha(a) end
local function PairSetTexture(self, path, ...)
	self.coreSetTexture(self, path, ...)
	local rim = path and RIM_OF[path]
	if rim ~= self.rimPath then
		self.rimPath = rim
		self.rim:SetTexture(rim, ...)
	end
end
local function PairSetTexCoord(self, ...) self.coreSetTexCoord(self, ...); self.rim:SetTexCoord(...) end
local function PairShow(self) self.coreShow(self); self.rim:Show() end
local function PairHide(self) self.coreHide(self); self.rim:Hide() end
local function PairSetShown(self, shown) self.coreSetShown(self, shown); self.rim:SetShown(shown) end
function ns.RangeArtPair(t)
	if t.rim then return t end
	local layer, sub = t:GetDrawLayer()
	local rim = t:GetParent():CreateTexture(nil, layer or "ARTWORK", nil, math.min(7, (tonumber(sub) or 0) + 1))
	rim:SetAllPoints(t)
	t.rim = rim
	t.coreSetAlpha, t.coreSetTexture, t.coreSetTexCoord = t.SetAlpha, t.SetTexture, t.SetTexCoord
	t.coreShow, t.coreHide, t.coreSetShown = t.Show, t.Hide, t.SetShown
	t.SetAlpha, t.SetTexture, t.SetTexCoord = PairSetAlpha, PairSetTexture, PairSetTexCoord
	t.Show, t.Hide, t.SetShown = PairShow, PairHide, PairSetShown
	rim:SetAlpha(t:GetAlpha() or 1)
	rim:SetShown(t:IsShown())
	return t
end

-- A mark texture's path: its core (RangeArt_<shape>_<weight>_core), or its
-- glow (RangeArt_<shape>_glow, no rim), joined once and kept.
local markPaths = {}
local function MarkPath(shape, weight)
	local byWeight = markPaths[shape]
	if not byWeight then
		byWeight = {}
		markPaths[shape] = byWeight
	end
	local path = byWeight[weight]
	if not path then
		if weight == "glow" then
			path = ART .. "RangeArt_" .. tostring(shape) .. "_glow"
		else
			path = ArtPath(tostring(shape) .. "_" .. tostring(weight))
		end
		byWeight[weight] = path
	end
	return path
end

-- The shape drawn: the spell's icon, the one mark players see (Under you's
-- Spell icon; Edit Mode's sample and the style page's preview the same since
-- 2026-12-05, the user); none with the Mark part switched off. (The page off:
-- the first look, the icon.)
local function MarkShape()
	-- (As the look's OFF_VALUE: a part off counts only with the page on.)
	if ns.StyleOn and ns.StyleOn("rangeHintStyle") and not ns.RangeStyleTabOn(1) then return "none" end
	return "icon"
end
ns.RangeMarkShape = MarkShape

-- A line's thickness on a frame: one unit, or as many as one of the screen's pixels takes. (Thinner, it falls between two pixels and
-- isn't drawn: a border side gone in the page's small picture, run q69cc.)
-- (These on ns, not locals: this function is near Lua's 200.)
function ns.RangeLineOn(frame)
	local tall = GetPhysicalScreenSize and select(2, GetPhysicalScreenSize())
	local scale = frame:GetEffectiveScale()
	if not tall or not Plain(scale) or not scale or scale <= 0 then return 1 end
	return math.max(1, 1.02 * 768 / tall / scale)
end
-- One of the screen's pixels in a frame's units (1 if it can't be read), and a length in whole ones. An icon, its padding, its
-- border and the gap after it are whole: at 3.6 pixels a gap was drawn 4 wide, the next 3 (the user's shot, 2026-12-29).
function ns.RangePixel(frame)
	local tall = GetPhysicalScreenSize and select(2, GetPhysicalScreenSize())
	local scale = frame:GetEffectiveScale()
	if not tall or not Plain(scale) or not scale or scale <= 0 then return 1 end
	return 768 / tall / scale
end
function ns.RangeWhole(length, pixel) return math.floor(length / pixel + 0.5) * pixel end
-- How far a border stands out round an icon with nothing behind it.
function ns.RangeLineOut(pixel) return math.max(1, math.floor(1 / pixel + 0.5)) * pixel end
-- The border's four lines, on the box or (nothing behind the icon) just outside it.
function ns.RangePlaceLines(p)
	local holder, line = p.holder, ns.RangeLineOn(p.holder)
	local out = 0
	if p.linesOut then
		local pixel = ns.RangePixel(holder)
		out = ns.RangeLineOut(pixel)
		line = math.max(line, out + 0.02 * pixel) -- (a hair under the icon's edge: no seam)
	end
	for i, t in ipairs(p.edges) do
		t:ClearAllPoints()
		if i == 1 then t:SetPoint("TOPLEFT", holder, -out, out); t:SetPoint("TOPRIGHT", holder, out, out); t:SetHeight(line)
		elseif i == 2 then t:SetPoint("BOTTOMLEFT", holder, -out, -out); t:SetPoint("BOTTOMRIGHT", holder, out, -out); t:SetHeight(line)
		elseif i == 3 then t:SetPoint("TOPLEFT", holder, -out, out); t:SetPoint("BOTTOMLEFT", holder, -out, -out); t:SetWidth(line)
		else t:SetPoint("TOPRIGHT", holder, out, out); t:SetPoint("BOTTOMRIGHT", holder, out, -out); t:SetWidth(line) end
	end
end

-- Lays the parts out: info = { spell, why, name (a sample's), slot (whose
-- icon: its own look), px (its size at 100%, 24 if not said) }. Gives the
-- size it takes.
function ns.RangeHintDraw(p, info)
	info = info or {}
	local spell = info.spell
	local look = info.slot and ns.RangeIconLook(info.slot) or look -- luacheck: ignore 431 (an icon's own over the place's)
	local r, g, b = MarkColor(spell, info.inside, info.slot)
	local shape = info.plain and "icon" or MarkShape() -- (plain: one of Under you's further icons, no words)
	local pixel = ns.RangePixel(p.pixelsOf or p.holder)
	local size = ns.RangeWhole((info.px or BASE) * (tonumber(look.rangeHintScale) or 1), pixel)
	-- The shape.
	local hasShape = shape ~= "none"
	if shape == "icon" then
		local icon = spell and (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell)
			or GetSpellTexture and GetSpellTexture(spell))
		p.shape:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		p.shape:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		local tint = look.rangeHintIconTint
		p.shape:SetDesaturated(tint and true or false)
		-- (Red out of range: as an action button's.)
		if info.far and look.rangeHintRed then p.shape:SetVertexColor(0.9, 0.12, 0.12)
		elseif tint then p.shape:SetVertexColor(r, g, b) else p.shape:SetVertexColor(1, 1, 1) end
		if look.rangeHintIconRound then
			if not p.mask then
				p.mask = p.holder:CreateMaskTexture()
				p.mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
				p.mask:SetAllPoints(p.shape)
			end
			if not p.masked then p.shape:AddMaskTexture(p.mask); p.masked = true end
		elseif p.masked then
			p.shape:RemoveMaskTexture(p.mask); p.masked = false
		end
	end
	p.shape:SetShown(hasShape)
	p.shape:SetSize(size, size)
	-- Its glow (the dot's soft halo, round behind the icon).
	local glow = tonumber(look.rangeHintGlow) or 0
	if hasShape and glow > 0 then
		p.glow:SetTexture(MarkPath("dot", "glow"))
		p.glow:SetVertexColor(r, g, b, math.min(1, glow))
		p.glow:SetSize(size / GLOW_FIT, size / GLOW_FIT)
		p.glow:Show()
	else
		p.glow:Hide()
	end
	-- The words.
	local words = not info.plain and Words(spell, info.why, info.name) or nil
	local text = p.text
	if words then
		local base = p.baseFont
		local file = base[1]
		if ROMAN and ns.StyleFontFile then file = ns.StyleFontFile(look.rangeHintFont) or file end
		local outline = tonumber(look.rangeHintOutline) or 0
		local flags = outline == 1 and "OUTLINE" or outline == 2 and "THICKOUTLINE" or ""
		local textSize = math.min(120, (base[2] or 12) * (tonumber(look.rangeHintTextSize) or 1))
		if file then text:SetFont(file, textSize, flags) end
		if look.rangeHintShadow == "none" then
			text:SetShadowOffset(0, 0)
		else
			text:SetShadowOffset(1, -1)
			text:SetShadowColor(0, 0, 0, 1)
		end
		local case = look.rangeHintCase
		if case == "upper" then words = words:upper() elseif case == "lower" then words = words:lower() end
		text:SetText(words)
		local tc = look.rangeHintTextColor
		if tc == "mark" then text:SetTextColor(r, g, b)
		elseif tc == "white" then text:SetTextColor(1, 1, 1)
		else text:SetTextColor(look.rangeHintTextR or 1, look.rangeHintTextG or 1, look.rangeHintTextB or 1) end
		text:Show()
	else
		text:SetText("")
		text:Hide()
	end
	-- The layout: the shape and the words, the words on the side picked.
	local sw, sh = hasShape and size or 0, hasShape and size or 0
	local tw = words and math.ceil(text:GetStringWidth() or 0) or 0
	local th = words and math.ceil(text:GetStringHeight() or 0) or 0
	local gap = (hasShape and words) and (tonumber(look.rangeHintGap) or 0) or 0
	local side = look.rangeHintSide
	local w, h
	if side == "left" or side == "right" then
		w, h = sw + gap + tw, math.max(sh, th)
	else
		w, h = math.max(sw, tw), sh + gap + th
	end
	local back = look.rangeHintBack
	local pad = back ~= "none" and ns.RangeWhole(tonumber(look.rangeHintPad) or 0, pixel) or 0
	local W, H = math.max(1, w + 2 * pad), math.max(1, h + 2 * pad)
	local holder = p.holder
	p.shape:ClearAllPoints()
	text:ClearAllPoints()
	if side == "above" then
		text:SetPoint("TOP", holder, "TOP", 0, -pad)
		p.shape:SetPoint("BOTTOM", holder, "BOTTOM", 0, pad)
	elseif side == "left" then
		text:SetPoint("LEFT", holder, "LEFT", pad, 0)
		p.shape:SetPoint("RIGHT", holder, "RIGHT", -pad, 0)
	elseif side == "right" then
		p.shape:SetPoint("LEFT", holder, "LEFT", pad, 0)
		text:SetPoint("RIGHT", holder, "RIGHT", -pad, 0)
	else
		p.shape:SetPoint("TOP", holder, "TOP", 0, -pad)
		text:SetPoint("BOTTOM", holder, "BOTTOM", 0, pad)
	end
	if not hasShape then
		text:ClearAllPoints()
		text:SetPoint("CENTER", holder, "CENTER")
	elseif not words then
		p.shape:ClearAllPoints()
		p.shape:SetPoint("CENTER", holder, "CENTER")
	end
	p.glow:ClearAllPoints()
	p.glow:SetPoint("CENTER", p.shape, "CENTER")
	-- Behind it: a soft pill (its round ends a cut of the pill art), or a flat panel.
	local alphaBack = tonumber(look.rangeHintBackAlpha) or 0.5
	for _, t in ipairs(p.back) do t:Hide(); t:ClearAllPoints() end
	if back == "pill" then
		local capW = math.min(H / 2, W / 2)
		local left, mid, right = p.back[1], p.back[2], p.back[3]
		local pill = ArtPath("pill")
		for i, t in ipairs(p.back) do
			t:SetTexture(pill)
			t:SetVertexColor(0, 0, 0, alphaBack)
			-- (Its gold edge a little stronger than the glass, never past full.)
			t.rim:SetVertexColor(1, 1, 1, math.min(1, alphaBack * 1.6))
			t:SetTexCoord(i == 1 and 0 or i == 2 and 0.49 or 0.51, i == 1 and 0.5 or i == 2 and 0.51 or 1, 0, 1)
			t:Show()
		end
		left:SetPoint("TOPLEFT", holder, "TOPLEFT")
		left:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT")
		left:SetWidth(capW)
		right:SetPoint("TOPRIGHT", holder, "TOPRIGHT")
		right:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT")
		right:SetWidth(capW)
		mid:SetPoint("TOPLEFT", left, "TOPRIGHT")
		mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
	elseif back == "panel" then
		local c = ns.ThemePanel and ns.ThemePanel(true)
		local t = p.back[1]
		t:SetTexture(WHITE)
		t:SetTexCoord(0, 1, 0, 1)
		if type(c) == "table" and c[1] then t:SetVertexColor(c[1], c[2], c[3], alphaBack)
		else t:SetVertexColor(0.05, 0.05, 0.06, alphaBack) end
		t:SetAllPoints(holder)
		t:Show()
	end
	-- Its border: a dark line, or one in the mark's color (round a panel or none;
	-- a pill keeps its round edge). A round icon's is a ring on the icon itself, whatever lies behind it (the user, 2026-12-29).
	local border = look.rangeHintBorder
	local ringed = border ~= "none" and hasShape and look.rangeHintIconRound and true or false
	local lined = border ~= "none" and back ~= "pill" and not ringed
	if ringed then
		local ring = p.ring
		if not ring then
			ring = holder:CreateTexture(nil, "ARTWORK", nil, 2) -- (over the icon's edge)
			ring:SetPoint("CENTER", p.shape, "CENTER")
			p.ring = ring
		end
		local out = ns.RangeLineOut(pixel)
		ring:SetSize(size + 2 * out, size + 2 * out)
		ring:SetTexture(ROUND_LINE[math.max(1, math.min(10, math.floor(LINE_OF / (size + 2) + 0.5)))]) -- (a line one pixel thick)
		if border == "mark" then ring:SetVertexColor(r, g, b, 1) else ring:SetVertexColor(0, 0, 0, 0.9) end
	end
	if p.ring then p.ring:SetShown(ringed) end
	-- (Nothing behind it: just outside, or the icon covered the line; the user, 2026-12-29.)
	p.linesOut = back == "none" and hasShape
	if lined then ns.RangePlaceLines(p) end
	for _, t in ipairs(p.edges) do
		t:SetShown(lined)
		if lined then
			t:SetTexture(WHITE)
			if border == "mark" then t:SetVertexColor(r, g, b, 1) else t:SetVertexColor(0, 0, 0, 0.9) end
		end
	end
	holder:SetSize(W, H)
	return W, H
end

local frame = CreateFrame("Frame", "CinematicRangeHint", UIParent)
frame:SetSize(140, 40)
frame:SetFrameStrata("LOW")
-- (The saved spot itself: the frame's middle, or left of it by rangeHintNudge, Place. The mark, the icons beside it and the
-- looks stand on it: on the frame's middle, a kept row's looks sat 20 px right of where they were, B313.)
local spot = CreateFrame("Frame", nil, frame)
spot:SetSize(1, 1)
spot:SetPoint("CENTER")
ns.RangeHintSpotFrame = spot
local mark = CreateFrame("Frame", nil, frame)
-- (On the spot from the start, not the frame's middle: first in a kept row it's never moved, and it lay on the next icon, B331.)
mark:SetPoint("CENTER", spot, "CENTER")
mark:SetSize(140, 40)
mark:SetAlpha(0)
local alpha = 0 -- (the mark's fade, 0-1, kept here: no reading it back each frame)
local parts = ns.RangeHintMakeParts(mark)
parts.pixelsOf = frame -- (not the mark: it grows as it comes in)
ns.RangeHintParts = parts -- (its cooldown: Visions/RangeMarks.lua)
local label = parts.text

-- (Only when the spot or the screen changed: Shoulder Cam's Frames follow you
-- slides this frame, and a fresh SetPoint on every target change put it back
-- home for a frame each time, read as its new home.)
local placedAt = {}
local function Place()
	local db = ns.GetDB()
	local nudge = db and tonumber(db.rangeHintNudge) or 0
	local x = db and tonumber(db.rangeHintX) or DEFAULTS.rangeHintX
	local y = db and tonumber(db.rangeHintY) or DEFAULTS.rangeHintY
	-- (Never moved: by the screen the game is on, Effects.lua. Dragged: a share of the whole window, as it was saved.)
	local l, b, w, h = 0, 0, UIParent:GetWidth(), UIParent:GetHeight()
	if x == DEFAULTS.rangeHintX and y == DEFAULTS.rangeHintY then l, b, w, h = ns.ScreenRect() end
	if placedAt[1] == x and placedAt[2] == y and placedAt[3] == w and placedAt[4] == h and placedAt[5] == l
		and placedAt[6] == b and placedAt[7] == nudge then return end
	placedAt[7] = nudge
	placedAt[1], placedAt[2], placedAt[3], placedAt[4], placedAt[5], placedAt[6] = x, y, w, h, l, b
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", l + x * w + nudge, b + y * h)
	spot:ClearAllPoints()
	spot:SetPoint("CENTER", frame, "CENTER", -nudge, 0)
end

-- The page's Left / right and Up / down (Visions/RangePage.lua): the same saved
-- spot, as shares of the screen the game is on (a window over several: not the
-- same as the whole window's, which a moved spot is saved in, Place above).
function ns.RangeHintSpot()
	local db = ns.GetDB()
	local x, y = tonumber(db.rangeHintX) or DEFAULTS.rangeHintX, tonumber(db.rangeHintY) or DEFAULTS.rangeHintY
	local l, b, w, h = ns.ScreenRect()
	local nudge = tonumber(db.rangeHintNudge) or 0
	if x == DEFAULTS.rangeHintX and y == DEFAULTS.rangeHintY then return x + nudge / w, y end
	return (x * UIParent:GetWidth() + nudge - l) / w, (y * UIParent:GetHeight() - b) / h
end
-- (x or y nil: that one stays where it is.)
function ns.SetRangeHintSpot(x, y)
	local db = ns.GetDB()
	local nowX, nowY = ns.RangeHintSpot()
	x, y = x or nowX, y or nowY
	db.rangeHintNudge = 0 -- (in the spot now)
	if math.abs(x - DEFAULTS.rangeHintX) < 0.00005 and math.abs(y - DEFAULTS.rangeHintY) < 0.00005 then
		db.rangeHintX, db.rangeHintY = DEFAULTS.rangeHintX, DEFAULTS.rangeHintY
		return
	end
	local l, b, w, h = ns.ScreenRect()
	-- (Six decimals: at four, a pixel of a wide screen was lost.)
	db.rangeHintX = math.floor((l + x * w) / UIParent:GetWidth() * 1000000 + 0.5) / 1000000
	db.rangeHintY = math.floor((b + y * h) / UIParent:GetHeight() * 1000000 + 0.5) / 1000000
end
-- (Pixels in one of the UI's units.)
local function PixelsAUnit()
	local tall = GetPhysicalScreenSize and select(2, GetPhysicalScreenSize())
	return UIParent:GetEffectiveScale() * (tonumber(tall) or 768) / 768
end
-- The same in the screen's own pixels from its middle, right and up; then how far the screen goes each way.
function ns.RangeHintPixels()
	local x, y = ns.RangeHintSpot()
	local _, _, w, h = ns.ScreenRect()
	local px = PixelsAUnit()
	local function Whole(n) return math.floor(n + 0.5) end
	return Whole((x - 0.5) * w * px), Whole((y - 0.5) * h * px), Whole(w * px / 2), Whole(h * px / 2)
end
-- (x or y nil: that one stays exactly where it is.)
function ns.SetRangeHintPixels(x, y)
	local _, _, w, h = ns.ScreenRect()
	local px = PixelsAUnit()
	ns.SetRangeHintSpot(x and 0.5 + x / (w * px), y and 0.5 + y / (h * px))
end

-- ---------------------------------------------------------------------------
-- When it shows.
-- ---------------------------------------------------------------------------
-- foe: THE gate (TargetWhyNot below, kept): true only while your target is
-- alive and attackable. Every part of Range Vision that draws on or for the
-- target reads this and nothing else (never UnitExists("target") alone).
local markRow = "You" -- (the Under you row that holds the spell icon look, Check sets it)
local state = { out = false, spell = nil, reaches = nil, why = "off", steps = 0, stepsMax = 0, foe = false,
	markUp = false } -- (markUp: the mark on screen, its fade out too)
-- Each place's own answer (the plan's per-place alerts), kept tables refilled
-- at each check: spell, reaches, why, steps, stepsMax; show (its When says
-- it's up), want (what its looks ease toward: steps while out, 1 for the other
-- Whens while they show); wasIn and heldUntil for coming in / going out;
-- upAt: when it came up (while out, while in), kept: up past its answer only
-- for its Show for at least, with the steps it had (keptWant).
-- state above stays Under you's (the spell-icon mark and the tests read it).
local places = {}
for _, place in ipairs(RANGED) do
	places[place] = { slot = place, spell = nil, reaches = nil, why = "off", steps = 0, stepsMax = 0, show = false, want = 0,
		wasIn = nil, heldUntil = 0, on = false, pressed = nil, when = nil, upAt = nil, kept = false, keptWant = 0 }
end
state.places = places
ns.RangeState = state -- (read only: Visions/RangeMarks.lua)
-- Sound's: side, the side of the range it last knew or sounded for (nil: not
-- yet, a new target); at, when it last played; again: a later ask is waiting.
local soundOf = {}
for _, slot in ipairs(ns.RANGE_SLOTS_OF.Sound) do
	soundOf[slot] = { spell = nil, reaches = nil, why = "off", side = nil, at = 0, again = false, plays = 0, last = nil }
end
local sound = soundOf.Sound -- (the first row's: the tests)
local HoldOver -- (below: a coming-in or going-out hold ran out, asked again)
local HearPresses -- (below: the press events on or off)
local pressHeard = false
local Steps -- (below Motion: the looks' step count)
local wanted, editing = 0, false
local reachForTest -- (the kit test's stand-in for the game's answer: true, false or "nil")

-- Too close rather than too far: a spell with a least range (Auto Shot's
-- dead zone, Charge) and the target within the duel distance (~10 yd).
-- Never on retail, which blocks CheckInteractDistance in fights and blames us
-- (rule forever.checkinteractdistance.plain-in-combat; retail's in
-- secrets-combat.lua). In a fight on WoW Forever only: the other Classic games
-- aren't known to allow it, so not asked there (fix card
-- 2026-12-12-range-too-close-classic.md). nearForTest: the kit test's stand-in.
local nearForTest
local function TooClose(spell)
	if ns.isRetail then return false end
	if LeastRange(spell) <= 0 then return false end
	if nearForTest ~= nil then return nearForTest end
	if not ns.isForever and InCombatLockdown() then return false end
	local ok, near = pcall(CheckInteractDistance, "target", 3)
	return ok and Plain(near) and near == true or false
end

-- The Style page's Test: the live mark up for a few seconds, as if out of
-- range (works with no target, and with Range Hint off: to see the look).
local demoUntil = 0

-- THE MASTER GATE. Why your target isn't one Range Vision works on, or nil
-- when it is: you alive, and a live target you can attack (the user, 2026-12-03:
-- "nothing in range vision should work on friendly targets, only alive and
-- attackable enemy"). Asked once per check (Check keeps it as state.foe, set
-- at once on PLAYER_TARGET_CHANGED and on the target's death); the mark, the
-- looks, the nameplate looks, the camera's two and the click line all read
-- that one answer (ns.RangeTargetOK; the click line asks this fresh, as its
-- event may come before ours). (Only an enemy: a friend never, even when the
-- spell would answer for it, e.g. one that also heals. A secret answer
-- leaves it to the spell's.)
-- And only while you're alive: dead or a ghost, nothing of it works (the user,
-- 2026-12-12). Feigning death isn't dead. Cost: one plain question a check.
local function YouDead()
	local dead = UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")
	if not (Plain(dead) and dead) then return false end
	local feign = UnitIsFeignDeath and UnitIsFeignDeath("player")
	return not (Plain(feign) and feign)
end
local function TargetWhyNot()
	if not UnitExists("target") then return "no target" end
	if YouDead() then return "you're dead" end
	local dead = UnitIsDeadOrGhost and UnitIsDeadOrGhost("target")
	if Plain(dead) and dead then return "target dead" end
	if UnitCanAttack then
		local foe = UnitCanAttack("player", "target")
		if Plain(foe) and not foe then return "not an enemy" end
	end
	-- (Friendly says so too: a guard is out even if can-attack ever comes
	-- back secret. Never the other way: UnitIsFriend reads false for some
	-- friends on Forever, rule forever.unit.unitisplayer-false.)
	if UnitIsFriend then
		local friend = UnitIsFriend("player", "target")
		if Plain(friend) and friend then return "not an enemy" end
	end
	return nil
end
ns.RangeTargetWhyNot = TargetWhyNot
-- The gate's kept answer (no game call: the looks ask it each frame they draw).
function ns.RangeTargetOK() return state.foe end

-- Whether the mark should be up now, and why (for the log and the test).
-- whyNot: the gate's answer, asked first so the Test and Edit Mode keep it too.
-- A spell with a least range (Charge; Auto, a warrior's): the game's "no" is
-- too far or too close, told apart here, for your target only. Too close
-- counts as in range, and tooClose notes it (the words "Too far / Too close").
-- Not ns.SpellReachesUnit's way: in a fight it gives no answer for one, so
-- nothing ever showed there; and it knows a least range only once another
-- feature had your bars read, so before that melee read as out of range too.
-- (Audit 2026-12-12.) Forever: the duel distance (TooClose). Retail: the trade
-- distance out of fights; blocked in one, so there an attack of yours with no
-- least range, reaching no farther than this one, that reaches says you're
-- close. None on your bars: nil, the game's "no" stands. (Between your melee
-- and the least range, in a fight on retail: out of range.)
-- Cost: for such a spell out of reach only, one more question a check.
local tooClose = {} -- [spell id] = true: its last "no" was for being too close
local function Near(spell)
	-- (Another Classic game in a fight: as retail in one, below.)
	if not ns.isRetail and (ns.isForever or not InCombatLockdown()) then return TooClose(spell) end
	local near = ns.InteractDistanceOf and ns.InteractDistanceOf("target", 2) -- (nil in a fight)
	if near ~= nil then return near end
	local most = barYards[spell]
	local other
	if most then
		for _, id in ipairs(barSpells) do -- (the longest first)
			if barYards[id] <= most and id ~= spell and LeastRange(id) <= 0 then other = id break end
		end
	end
	other = other or meleeSpells[1]
	if not other then return nil end
	return ns.SpellReachesUnit(other, "target")
end
-- The game's answer for a spell, asked once per check however many places use
-- it (reachSerial: the check it was asked in). reachForTest: the tests' stand-in
-- (a table: [spell] = answer, for two places with two answers).
local function AskReach(spell)
	local fake = reachForTest
	if type(fake) == "table" then fake = fake[spell] end
	if fake ~= nil then
		if fake ~= "nil" then return fake end
		return nil
	end
	-- (A range set for it on the page: the game asked about those yards instead, Visions/RangeYards.lua.)
	local set = Yards.Of(spell)
	if set then return Yards.Within(set) end
	if not ns.SpellReachesUnit then return nil end
	local ask = C_Spell and C_Spell.IsSpellInRange
	if not ask or LeastRange(spell) <= 0 then return ns.SpellReachesUnit(spell, "target") end
	tooClose[spell] = nil
	local ok, reaches = pcall(ask, spell, "target")
	if not ok or not Plain(reaches) then return nil end
	if reaches == false and Near(spell) then
		tooClose[spell] = true
		return true
	end
	return reaches
end
Yards.Ask = AskReach -- (the distance's closer ranges: Visions/RangeDistance.lua)
-- Click's: its own spell asked afresh, once as you click (your target may have
-- changed this instant, before the next check). Gives the answer (nil: none
-- yet) and the spell (nil: none to ask).
function ns.RangeClickAnswer(slot)
	local spell = ChosenSpell(slot or "Click")
	if not spell then return nil, nil end
	Yards.NextCheck(GetTime()) -- (a range set for it too: its kept answer is from the last check)
	return AskReach(spell), spell
end
local checkSerial = 0
local reachAt, reachOf = {}, {}
local NO_ANSWER = {} -- (a kept nil)
local function Reach(spell)
	if reachAt[spell] == checkSerial then
		local got = reachOf[spell]
		if got == NO_ANSWER then return nil end
		return got
	end
	local reaches = AskReach(spell)
	reachAt[spell] = checkSerial
	if reaches == nil then reachOf[spell] = NO_ANSWER else reachOf[spell] = reaches end
	return reaches
end

-- What Range Vision keeps for itself, in one local (this file is at Lua's 200 locals a
-- function: a local each did not load). Its fields: the ring of the last changes
-- /cine log lists (below CheckPlace) and the confirm step (Confirm, here).
local Blip = { n = 0, total = 0, ring = {}, cause = "start", targetAt = 0, barsAt = 0, max = 40,
	why = { ["out of range"] = true, ["in range"] = true, ["too close"] = true },
	confirm = 0.25, started = 0 }
-- A place that was in range and is told "out": not believed for Blip.confirm
-- seconds, asked again as they end (2026-12-22, Papyrus: out of range shown for
-- half a second while in range, then gone; one false answer, or a short run of
-- them, was enough to show the mark). Gives whether to wait; while it does the
-- place keeps its in-range answer. Not for a first answer (a new target, a place
-- just turned on: nothing was in range before), nor the Test, Edit Mode, a press.
-- Cost: only as an answer flips from in to out: one timer; none while it holds.
function Blip.Wait(pl, now)
	if pl.reaches ~= true then pl.sureAt = nil return false end
	if not pl.sureAt then
		pl.sureAt = now
		Blip.started = Blip.started + 1 -- (Tick's "caught": a change the event missed starts a wait)
		C_Timer.After(Blip.confirm + 0.02, HoldOver)
	end
	return now - pl.sureAt < Blip.confirm
end
local function Evaluate(whyNot, place)
	local pl = place and places[place]
	if GetTime() < demoUntil then return true, "test", ChosenSpell(place), false end
	if not ns.RangeHintOn() then if pl then pl.sureAt = nil end return false, "off", nil, nil end
	if whyNot then if pl then pl.sureAt = nil end return false, whyNot, nil, nil end
	local spell = ChosenSpell(place)
	-- (No attack for it: a distance goes by the farthest range you gave it. It never showed, 20 yd picked or not.)
	if not spell and place then spell = ns.RangeDistance.Farthest(place) end
	if not spell then if pl then pl.sureAt = nil end return false, "no spell", nil, nil end
	local reaches = Reach(spell)
	if reaches == false then
		-- (Told out after being in: asked again before it shows.)
		if pl and Blip.Wait(pl, GetTime()) then return false, "in range", spell, true end
		return true, "out of range", spell, reaches
	end
	if pl then pl.sureAt = nil end
	-- (Too close: only the spell icon, with the words that say so. Forever only.)
	if tooClose[spell] and place == markRow and not ns.isRetail and reaches and look.rangeHintText == "farclose" then
		return true, "too close", spell, false
	end
	return false, reaches and "in range" or "no answer", spell, reaches
end

-- The live mark laid out again (a setting, the spell or the words changed).
-- The frame takes the mark's size: Edit Mode's box and the test's bar check.
local drawInfo = {} -- (one table, filled each time: no garbage)
local function Redraw()
	drawInfo.spell, drawInfo.why, drawInfo.slot = state.spell, state.why, markRow
	local you = places[markRow]
	drawInfo.far = state.reaches == false and state.why == "out of range" or state.why == "pressed" and you.when == "pressout"
	drawInfo.inside = state.reaches == true and state.always or false
	local w, h = ns.RangeHintDraw(parts, drawInfo)
	frame:SetSize(w, h)
	state.wide = w -- (for the row of icons, Visions/RangeMarks.lua)
end

-- Motion (Motion tab), each frame while it watches: wait the Show after time
-- out of range, fade in or out at their speeds, rise or grow coming in,
-- pulse, and go again after Hide after.
local outSince, shownSince
-- (The mark's offset, scale and alpha as last set: set again only when they
-- change. It stood still with the same three set every frame.)
local markY, markScale, markAlpha = 0, 1, 0
-- Its place in the row of icons, across from the spot (Visions/RangeMarks.lua).
local markX = 0
local function PlaceMark()
	mark:ClearAllPoints()
	mark:SetPoint("CENTER", spot, "CENTER", markX / markScale, markY)
end
function ns.RangeMarkAcross(x)
	if x == markX then return end
	markX = x
	PlaceMark()
end
local function SetMarkAlpha(a)
	if a ~= markAlpha then
		markAlpha = a
		mark:SetAlpha(a)
	end
end
-- Gives whether it still moves (a fade, a pulse) and, when it rests, the
-- time it must look again (Show after or Hide after running out), or nil.
local function Motion(elapsed)
	local now = GetTime()
	local target = 0
	local nextAt
	-- (Up only for its Show for at least, you're in range: never first shown
	-- then, by a Show after that runs out late.)
	if state.out and not (state.kept and alpha == 0) then
		outSince = outSince or now
		local delay = editing and 0 or tonumber(look.rangeHintDelay) or 0
		local hideAfter = editing and 0 or tonumber(look.rangeHintHideAfter) or 0
		local held = now - outSince
		if held >= delay and (hideAfter <= 0 or held < delay + hideAfter) then target = 1 end
		if held < delay then
			nextAt = outSince + delay
		elseif hideAfter > 0 and held < delay + hideAfter then
			nextAt = outSince + delay + hideAfter
		end
	else
		outSince = nil
	end
	if target > 0 and alpha == 0 and wanted == 0 then shownSince = now end
	wanted = target
	if alpha ~= wanted then
		local time = tonumber(wanted > alpha and look.rangeHintFadeIn or look.rangeHintFadeOut) or 0
		-- (Beside other icons or a distance it goes as they do when the enemy does: at once with none, in 0.2 s for another
		-- one in range. It lingered after them, the user, 2026-12-29.)
		if wanted == 0 and (state.newTarget or not state.foe) and ns.RangeMarkBeside and ns.RangeMarkBeside() then
			time = state.foe and math.min(time, 0.2) or 0
		end
		local step = time > 0 and elapsed / time or 1
		alpha = wanted > alpha and math.min(wanted, alpha + step) or math.max(wanted, alpha - step)
	end
	if alpha == wanted then state.newTarget = nil end
	-- (Rise and grow only coming in: going, it just fades.)
	local enter = look.rangeHintEnter
	local coming = wanted == 1
	local y = (enter == "rise" and coming) and -(1 - alpha) * 8 or 0
	if y ~= markY then
		markY = y
		PlaceMark()
	end
	local scale = (enter == "grow" and coming) and (0.8 + 0.2 * alpha) or 1
	if scale ~= markScale then
		markScale = scale
		mark:SetScale(scale)
		if markX ~= 0 then PlaceMark() end
	end
	local pulse = 1
	local mode = look.rangeHintPulse
	local pulsing = alpha == 1 and shownSince and (mode == "always" or (mode == "start" and now - shownSince < 3))
	if pulsing then
		pulse = 0.7 + 0.3 * (0.5 + 0.5 * math.cos((now - shownSince) * 2 * math.pi / 1.6))
	end
	-- (The Settings tab's Under you > Chevron choice: off, the mark
	-- stays hidden while the other looks (Visions/RangeLooks.lua) run.)
	local db = ns.db
	-- (The mark shows only as Under you's Spell icon since 2026-12-05 (the
	-- Mark choice gone, the user: a trail of chevrons is its place); another
	-- picked, or none, it's hidden.)
	local markOff = not editing and db and ns.RangeLookOn and not ns.RangeLookOn("rangeLookSpell")
	-- (Its Show in row says not here: hidden, as CineMode's fade did for its HUD row.)
	if not ns.RangeVisionHere(markRow) then markOff = true end
	SetMarkAlpha(markOff and 0 or alpha * (tonumber(ns.RangeIconSetting(markRow, "alpha")) or 1) * pulse)
	-- (On screen or gone: the icons and the distance beside it move only then, Visions/RangeMarks.lua.)
	if (markAlpha > 0) ~= state.markUp then
		state.markUp = markAlpha > 0
		if ns.RangeMarksKick then ns.RangeMarksKick() end
	end
	return alpha ~= wanted or pulsing and true or false, nextAt
end

-- How many steps you are from range, for the looks (Visions/RangeLooks.lua,
-- Tools/range-looks-plan.md): every attack on your bars that reaches at least
-- as far as your spell, asked in turn; steps = how many don't reach the
-- target (0 = your spell reaches), stepsMax = how many could answer. Capped
-- at MAX_STEPS. Stand-in answers (Fake) give 0 in range, else FakeSteps or 1.
local MAX_STEPS = 4
local stepsForTest
function Steps(spell, reaches, place)
	if not spell or reaches == nil then return 0, 0 end
	if reachForTest ~= nil and reachForTest ~= "nil" then
		if reaches then return 0, stepsForTest and stepsForTest[2] or 1 end
		return stepsForTest and stepsForTest[1] or 1, stepsForTest and stepsForTest[2] or 1
	end
	if reaches then
		-- (In range: how many there'd be, for a look that fills in as you go.)
		if not scanned then Scan() end
		local count = 0
		local mine = Yards.Of(spell) or barYards[spell] or 0
		for _, id in ipairs(barSpells) do
			if id == spell or ((Yards.Of(id) or barYards[id] or 0) >= mine and not skipped[id]) then count = count + 1 end
		end
		return 0, math.min(MAX_STEPS, math.max(1, count))
	end
	if not scanned then Scan() end
	local mine = Yards.Of(spell) or barYards[spell]
	if not mine then return 1, 1 end -- (a spell not on your bars: just it)
	-- (No look shows steps: the other spells aren't asked at all.)
	-- (This place's look shows no steps: the other spells aren't asked for it.)
	if ns.RangeLooksNeedSteps and not ns.RangeLooksNeedSteps(place) then return 1, 1 end
	local out, asked = 0, 0
	for _, id in ipairs(barSpells) do
		-- (Not Hunter's Mark or Soothe: no one fights from there, the user 2026-12-04.)
		if id == spell or ((Yards.Of(id) or barYards[id] or 0) >= mine and not skipped[id]) then
			local reach = Reach(id) -- (once a check, whichever places ask)
			if reach ~= nil then
				asked = asked + 1
				if reach == false then out = out + 1 end
			end
		end
	end
	if out == 0 then out = 1 end -- (your spell said no: at least one step)
	return math.min(MAX_STEPS, out), math.min(MAX_STEPS, math.max(asked, out))
end

-- (While it's up, laid out again every REDRAW_EVERY: a look changed from any
-- page (the Style Studio editor calls no refresh of ours) shows within it.
-- Run q946a: Text switched off with the mark up kept its words till the
-- next show.)
local REDRAW_EVERY = 0.25
local checkIn, redrawIn = 0, 0
local Wake -- (below: the watcher stops through it)

-- ---------------------------------------------------------------------------
-- Watching, by events (Range Vision's cost, 2026-12-02, the user: "can
-- everything be event based?"). The game says when a spell's range answer
-- changes (C_Spell.EnableSpellRangeCheck, then SPELL_RANGE_CHECK_UPDATE:
-- on a target change and as you walk in or out, in fights too, plain; the
-- calibrate-quest-forever recording). So nothing runs each frame unless the
-- mark is moving (a fade, a pulse), and only for a target it can answer
-- for (living, an enemy, a spell picked) a slow watch: its Show in row, a
-- setting changed with a settings window open, a spell with a least range
-- (the too-close check has no event), and once a second the answer asked
-- again (caught: counted, for the perf test). Without the game's event (an
-- older client), the Test and Edit Mode: the per-frame watch, as before.
-- ---------------------------------------------------------------------------
local eventMode = type(C_Spell) == "table" and type(rawget(C_Spell, "EnableSpellRangeCheck")) == "function"
local WATCH_EVERY, POLL_EVERY, SAFETY_EVERY = 0.25, CHECK_EVERY, 1
local watch, watchEvery -- (the slow watch's ticker and its pace, or nil)
local animating = false -- (event mode: the mark's per-frame motion running)
local polling = false -- (the old per-frame watch running)
local asleep = false -- (Range Vision off: events dropped but the target change)
local safetyAt, lastHere = 0, nil
local needsPoll = false -- (the spell has a least range: asked every POLL_EVERY)
-- (The perf test reads these: checks, caught by the once-a-second ask, watch
-- ticks, the game's range events for our spells, the target's own events,
-- the mark's motion frames.)
local stats = { checks = 0, caught = 0, ticks = 0, events = 0, unitEvents = 0, frames = 0, presses = 0 }
local enabled = {} -- spell id: its range check turned on by us
local wantChecks = {}

local function Settling() return editing or GetTime() < demoUntil or not eventMode end
local function SettingsOpen()
	if ns.OurSettingsShown and ns.OurSettingsShown() then return true end
	local studio = _G.CinematicStyleStudio
	return studio and studio:IsShown() or false
end

-- The game's range checks on for the spell asked and, while a look shows
-- steps (ns.RangeLooksNeedSteps), each longer attack on your bars; off for
-- the rest of ours.
-- (Every place's: on, and its target one it answers for; usable false: none.)
local NONE = {}
local function SyncChecks(usable)
	if not eventMode then return end
	wipe(wantChecks)
	for _, place in ipairs(usable and RANGED or NONE) do
		local pl = places[place]
		-- (On a press, its spell is asked as you press it, never watched.)
		local spell = pl.on and not pl.onPress and pl.spell
		if spell then
			-- (A set range: asked on the watch's tick, the game has no event for it.)
			if not Yards.Of(spell) then wantChecks[spell] = true end
			if ns.RangeLooksNeedSteps and ns.RangeLooksNeedSteps(place) then
				if not scanned then Scan() end
				local mine = Yards.Of(spell) or barYards[spell]
				if mine then
					for _, id in ipairs(barSpells) do
						if (barYards[id] or 0) >= mine and not skipped[id] and not Yards.Of(id) then wantChecks[id] = true end
					end
				end
			end
		end
	end
	if usable then
		for _, slot in ipairs(ns.RANGE_SLOTS_OF.Sound) do
			local spell = soundOf[slot].spell
			if spell and not Yards.Of(spell) then wantChecks[spell] = true end
		end
	end
	for id in pairs(wantChecks) do
		if not enabled[id] then
			enabled[id] = true
			pcall(C_Spell.EnableSpellRangeCheck, id, true)
		end
	end
	for id in pairs(enabled) do
		if not wantChecks[id] then
			enabled[id] = nil
			pcall(C_Spell.EnableSpellRangeCheck, id, false)
		end
	end
end

-- Asks the game again and keeps the answer (state). Gives whether the mark
-- changed (shown, its spell, why) and whether anything the looks read did.
-- A place in use: its look picked or its tick on (Visions/RangeLooks.lua's
-- ns.RangePlaceOn). Without the looks: Under you only (the mark).
local function PlaceOn(place)
	if ns.RangePlaceOn then return ns.RangePlaceOn(place) end
	return place == "You"
end
local function WhenOf(place)
	local db = ns.db
	local when = db and db[WHEN_KEY[place]]
	if when == nil then when = DEFAULTS[WHEN_KEY[place]] end
	return when
end

-- A place's When applied to its answer (CheckPlace's, below; shared with
-- Range Vision's picture, RangeStage.lua's, so
-- the two can't drift). pl: its kept wasIn, heldUntil, upAt and kept (changed
-- here); now: GetTime(), or the preview's clock; keep: its Show for at least,
-- in seconds; here: false while its Show in row says not here. Gives show (its
-- When says it's up), want (what its looks ease toward) and the seconds till
-- it's to be asked again (a hold or its least time just started: the caller
-- times it), or nil. Nothing made.
local function WhenShows(pl, when, special, foe, out, why, reaches, steps, now, keep, here)
	local again
	keep = keep or ARRIVE_HOLD
	-- Coming in, going out: a live enemy's answer turned (never the Test's).
	if foe and reaches ~= nil and not special then
		local isIn = reaches == true
		if pl.wasIn ~= nil and isIn ~= pl.wasIn
			and ((when == "arrive" and isIn) or (when == "leave" and not isIn)) then
			again = ns.RangeMomentTime(keep)
			pl.heldUntil = now + again
		end
		pl.wasIn = isIn
	elseif not foe then
		pl.wasIn, pl.heldUntil = nil, 0
	end
	local show, want
	if when == "out" or special then
		show = out
		want = (out and why ~= "too close") and steps or 0
	elseif when == "always" then
		-- (Up both ways: want says how far out, 0 in range, where the looks hold it, in their In range color.)
		show = foe and reaches ~= nil or false
		want = (out and why ~= "too close") and steps or 0
	elseif when == "in" then
		show = foe and reaches == true or false
		want = show and 1 or 0
	else -- (arrive, leave; pressout, pressin: their hold set by the press, OnPress below)
		show = foe and now < pl.heldUntil or false
		want = show and 1 or 0
	end
	-- While out, while in: up at least its time. (Counted only while it's seen:
	-- its Show in row says here. No live enemy: gone at once, the master gate.
	-- No answer from the game: nothing shows, as ever.)
	if special or not foe or reaches == nil or here == false or not (when == "out" or when == "in") then
		pl.upAt, pl.kept = nil, false
	elseif show then
		pl.upAt, pl.kept, pl.keptWant = pl.upAt or now, false, want
	elseif pl.upAt and now < pl.upAt + keep then
		show, want = true, pl.keptWant
		if not pl.kept then
			pl.kept = true
			again = pl.upAt + keep - now
		end
	else
		pl.upAt, pl.kept = nil, false
	end
	return show, want, again
end
ns.RangeWhenShows = WhenShows
ns.RANGE_ARRIVE_HOLD = ARRIVE_HOLD

-- The last changes of what a place shows, kept for /cine log (2026-12-22, Papyrus:
-- the mark said out of range for half a second while in range, "I never could get
-- a /cine log": the range lines are only logged in detail mode). A ring of 40
-- entries, each table made once and filled again: a change of a place's answer
-- while it's on and either side is a range answer, so a target click or a place
-- turned off writes nothing. What led to it: the last event heard (cause), the
-- game's own claim in its range event (evSpell, evIn), and the seconds since the
-- target and your bars last changed (targetAt, barsAt).
-- Cost: one write of eight fields per change; nothing per check, nothing made.
-- (Blip, the one local for all of it, is declared above Evaluate.)
function Blip.Note(now, place, pl, was)
	if not (Blip.why[pl.why] or Blip.why[was]) then return end
	Blip.n = Blip.n % Blip.max + 1
	Blip.total = Blip.total + 1
	local e = Blip.ring[Blip.n]
	if not e then e = {} Blip.ring[Blip.n] = e end
	e.at, e.place, e.spell, e.why, e.reaches, e.show = now, place, pl.spell, pl.why, pl.reaches, pl.show
	e.was = was
	e.cause, e.targetAt, e.barsAt, e.evSpell, e.evIn = Blip.cause, Blip.targetAt, Blip.barsAt, Blip.evSpell, Blip.evIn
end
-- The ring as lines, oldest first (/cine log's Range Vision section, the tests').
function Blip.Lines()
	local lines = {}
	local first = Blip.total > Blip.max and Blip.n % Blip.max + 1 or 1
	local now = GetTime()
	for i = 0, math.min(Blip.total, Blip.max) - 1 do
		local e = Blip.ring[(first + i - 1) % Blip.max + 1]
		local said = e.reaches == true and "in" or e.reaches == false and "out" or "no answer"
		local ev = e.evSpell and (e.evSpell == e.spell) and (e.evIn == true and ", its event: in"
			or e.evIn == false and ", its event: out") or ""
		lines[#lines + 1] = ("%6.1fs ago  %s: %s (%s), game says %s%s, target %s, bars %s, by %s"):format(
			now - e.at, e.place, e.why, tostring(SpellName(e.spell) or e.spell or "no spell"), said, ev,
			e.targetAt > 0 and ("+%.1fs"):format(e.at - e.targetAt) or "-",
			e.barsAt > 0 and ("+%.0fs"):format(e.at - e.barsAt) or "-", tostring(e.cause))
		-- (Out after in: it was asked again and still said out.)
		if e.why == "out of range" and e.was == "in range" then
			lines[#lines] = lines[#lines] .. (" (out for %.2fs before it showed)"):format(Blip.confirm)
		end
	end
	return lines
end
if ns.AddLogSection then ns.AddLogSection("Range Vision: its last changes (oldest first)", function()
	local lines = Blip.Lines()
	if #lines == 0 then return nil end
	return table.concat(lines, "\n")
end) end

local PRESS_STEPS = 3
-- One place's answer: its spell asked (once a check, Reach), its When applied.
-- Gives whether it changed, and whether its mark (Under you's) did.
local function CheckPlace(place, whyNot, foe, now)
	local pl = places[place]
	local on = PlaceOn(place) or (place == markRow and editing)
	local out, why, spell, reaches = false, "place off", nil, nil
	local when = on and WhenOf(place) or "out"
	-- (On a press: no spell of its own asked here, only whether a press's hold
	-- is still on. The Test and Edit Mode: as any other place.)
	local onPress = on and PRESS_WHEN[when] and now >= demoUntil and not (editing and place == markRow) or false
	pl.onPress = onPress
	if onPress then
		why = not ns.RangeHintOn() and "off" or whyNot or now < pl.heldUntil and "pressed" or "waiting for a press"
		spell = why == "pressed" and pl.pressed or nil
	elseif on then
		out, why, spell, reaches = Evaluate(whyNot, place)
	end
	if editing and place == markRow then out, why = true, "edit mode" end
	local steps, stepsMax = 0, 0
	if on and not onPress then steps, stepsMax = Steps(spell, reaches, place) end
	local special = why == "test" or why == "edit mode"
	-- (Switched off, or its When or spell another: no least time carried over.)
	if not on or when ~= pl.when or spell ~= pl.spell then pl.upAt = nil end
	pl.when = when
	-- (Its When: WhenShows, above. A hold just started: asked again as it ends.)
	local here = not on or onPress or ns.RangeVisionHere(place)
	local show, want, again = WhenShows(pl, when, special, foe, out, why, reaches, steps, now, KEEP.Of(place), here)
	if again then C_Timer.After(again + 0.02, HoldOver) end
	-- (A press: the whole look, not one step of it. Too far: as three steps out in the Test.)
	if onPress and show then
		if when == "pressout" then want = PRESS_STEPS end
		stepsMax = want
	end
	local changed = show ~= pl.show or spell ~= pl.spell or why ~= pl.why
	local moved = changed or on ~= pl.on or reaches ~= pl.reaches or steps ~= pl.steps
		or stepsMax ~= pl.stepsMax or want ~= pl.want
	local was = pl.why
	pl.on, pl.show, pl.want, pl.why, pl.spell, pl.reaches = on, show, want, why, spell, reaches
	pl.steps, pl.stepsMax = steps, stepsMax
	if changed and on then Blip.Note(now, place, pl, was) end
	return changed, moved
end

-- Sound: plays as the same live enemy's answer turns, never for a first
-- answer (a new target), a friend or a corpse (the master gate), the Test or
-- Edit Mode. At most one a SOUND_GAP: crossed again inside it, asked once more
-- as it ends, so it plays only if you ended on the other side.
-- Cost: both None, two settings read a check. On: its spell's answer, shared
-- with any place asking the same one (Reach); nothing made but one timer for
-- a crossing inside the gap.
local SOUND_GAP = 1
local function SoundAgain()
	for _, slot in ipairs(ns.RANGE_SLOTS_OF.Sound) do soundOf[slot].again = false end
	HoldOver()
end
local function CheckSound(slot, whyNot, foe, now)
	local sound = soundOf[slot]
	local into, out = ns.RangeSounds(slot)
	if not ns.RangeSlotAdded(slot) or ns.RangePlaceOff(slot) then into, out = 0, 0 end
	if into == 0 and out == 0 or not foe or editing or now < demoUntil then
		sound.why = foe and "off" or whyNot or "off"
		sound.spell, sound.reaches, sound.side = nil, nil, nil
		return
	end
	local spell = ChosenSpell(slot)
	if spell ~= sound.spell then sound.spell, sound.side = spell, nil end
	local reaches = nil
	if spell then reaches = Reach(spell) end
	sound.reaches = reaches
	if reaches == nil then
		sound.why = spell and "no answer" or "no spell"
		return
	end
	sound.why = reaches and "in range" or "out of range"
	if sound.side == nil then sound.side = reaches end
	if reaches == sound.side then return end
	local left = sound.at + SOUND_GAP - now
	if left > 0 then
		if not sound.again then
			sound.again = true
			C_Timer.After(left + 0.02, SoundAgain)
		end
		return
	end
	sound.side = reaches
	local id = reaches and into or out
	if id == 0 or not ns.RangeVisionHere(slot) then return end
	sound.at, sound.plays, sound.last = now, sound.plays + 1, id
	local played = ns.PlayOwnSound and ns.PlayOwnSound(id)
	ns.Log("range", ("%s: %s, %d %s (%s)"):format(slot, sound.why, id, played and "played" or "not played",
		tostring(SpellName(spell) or spell)))
end

-- Asks the game again and keeps the answers (state, places). Gives whether
-- the mark changed (shown, its spell, why) and whether anything the looks read did.
local function Check()
	stats.checks = stats.checks + 1
	checkSerial = checkSerial + 1
	local whyNot = TargetWhyNot()
	local foe = whyNot == nil and ns.RangeHintOn()
	local now = GetTime()
	Yards.NextCheck(now)
	local changed, moved = false, foe ~= state.foe
	local presses = false
	-- (The spell icon is held by the Under you row that picked it, else the first.)
	local holder = ns.RangeLookHolder and ns.RangeLookHolder("rangeLookSpell")
	markRow = holder or "You"
	for _, place in ipairs(RANGED) do
		local placeChanged, placeMoved = CheckPlace(place, whyNot, foe, now)
		if places[place].onPress then presses = true end
		if placeMoved then moved = true end
		if placeChanged and place == markRow then changed = true end
		-- (Wanted detail only: a line a place for each target and crossing pushed
		-- everything else out of a player's log.)
		if placeChanged and ns.LogDetailOn() then
			local pl = places[place]
			ns.Log("range", ("%s %s: %s (%s)"):format(place, pl.kept and "kept up" or pl.show and "shown" or "hidden", pl.why,
				tostring(SpellName(pl.spell) or pl.spell)))
		end
	end
	for _, slot in ipairs(ns.RANGE_SLOTS_OF.Sound) do CheckSound(slot, whyNot, foe, now) end
	-- (Under you's, for the mark and the tests.)
	local you = places[markRow]
	state.out, state.why, state.spell, state.reaches = you.show, you.why, you.spell, you.reaches
	state.steps, state.stepsMax, state.foe, state.kept = you.steps, you.stepsMax, foe, you.kept
	state.always, state.markRow = you.when == "always", markRow
	if moved and ns.RangeMarksKick then ns.RangeMarksKick() end -- (the icons and distances: Visions/RangeMarks.lua)
	if presses ~= pressHeard then HearPresses(presses) end
	return changed, moved
end

-- The old per-frame watch: the Test, Edit Mode, a client without the event.
local function OnUpdate(_, elapsed)
	checkIn = checkIn - elapsed
	redrawIn = redrawIn - elapsed
	if checkIn <= 0 then
		checkIn = CHECK_EVERY
		-- (Turned off from anywhere, no refresh called: stop at once.)
		if not ns.RangeHintOn() then return Wake() end
		-- (The Test or Edit Mode over: the events take over again.)
		if not Settling() then return Wake() end
		local changed, moved = Check()
		local due = redrawIn <= 0
		if state.out and (changed or due) then
			Redraw()
			redrawIn = REDRAW_EVERY
		end
		-- (The looks rest between changes: woken by a new answer, the Show in
		-- row, and a setting, as the event mode's slow watch does.)
		local here = HereMask() -- (every place's row)
		if moved or here ~= lastHere then
			lastHere = here
			if ns.RangeLooksKick then ns.RangeLooksKick() end
		end
		if due then
			redrawIn = REDRAW_EVERY
			if ns.RangeLooksSettingsTick then ns.RangeLooksSettingsTick() end
		end
	end
	Motion(elapsed)
	if alpha == 0 and wanted == 0 and not editing and not UnitExists("target") and GetTime() >= demoUntil then
		ns.SetOnUpdate(frame, nil) -- (nothing to watch till a new target)
		polling = false
	end
end

-- Event mode: the mark's motion, each frame only while it moves; resting, a
-- timer for Show after / Hide after. Its own frame, its loop set once and
-- run only while that frame is shown (ns.SetOnUpdate makes a new wrapper
-- each time it's set: started and stopped at every change, that was 5 KB
-- a second of garbage on the replay bench).
local motionSerial = 0 -- (the latest rest: an older one's timer wakes nothing)
local motion = CreateFrame("Frame")
local function Animate(_, elapsed)
	stats.frames = stats.frames + 1
	local moving, nextAt = Motion(elapsed)
	if moving then return end
	animating = false
	motion:Hide()
	motionSerial = motionSerial + 1
	if nextAt then
		local serial = motionSerial
		C_Timer.After(math.max(0.01, nextAt - GetTime()), function()
			if motionSerial == serial then
				animating = true
				motion:Show()
			end
		end)
	end
end
ns.SetOnUpdate(motion, Animate)
motion:Hide()
local function Kick()
	if polling or Settling() then return end
	if not animating then
		animating = true
		if not motion:GetScript("OnUpdate") then ns.SetOnUpdate(motion, Animate) end -- (stopped by an error: set again)
		motion:Show()
	end
end
local function StopMotion()
	animating = false
	motionSerial = motionSerial + 1
	motion:Hide()
end

local function LooksKick()
	if ns.RangeLooksKick then ns.RangeLooksKick() end
	if ns.RangeMarksKick then ns.RangeMarksKick() end
end

-- What a change of answer does (event mode): laid out again if the mark
-- changed, its motion started, the looks woken.
local function Answered(changed, moved)
	if changed and state.out then Redraw() end
	if changed then Kick() end
	if moved then LooksKick() end
end

-- A target it can answer for: an enemy (Evaluate asks the game), alive, a
-- spell picked, and the spell gives an answer.
-- (Any place's: each asks its own spell.)
local function Usable()
	for _, place in ipairs(RANGED) do
		local why = places[place].why
		-- (A press's hold: its target's death and its Show in row, watched till it ends.)
		if why == "out of range" or why == "in range" or why == "too close" or why == "pressed" then return true end
	end
	for _, slot in ipairs(ns.RANGE_SLOTS_OF.Sound) do
		if soundOf[slot].reaches ~= nil then return true end
	end
	-- (A Distance shown with no attack to check: it asks the yards themselves.)
	return state.foe and ns.RangeMarksTicks ~= nil and ns.RangeMarksTicks()
end
-- Any place's spell with a least range (the too-close check has no event).
local function NeedsPoll()
	for _, place in ipairs(RANGED) do
		local pl = places[place]
		-- (Or one with a set range: no event for that either.)
		if pl.on and not pl.onPress and pl.spell and (LeastRange(pl.spell) > 0 or Yards.Of(pl.spell)) then return true end
	end
	for _, slot in ipairs(ns.RANGE_SLOTS_OF.Sound) do
		local spell = soundOf[slot].spell
		if spell ~= nil and (LeastRange(spell) > 0 or Yards.Of(spell)) then return true end
	end
	return false
end

local Watching -- (below: starts or stops the slow watch)
local function Tick()
	stats.ticks = stats.ticks + 1
	Blip.cause = "watch tick"
	if not ns.RangeHintOn() then return Wake() end
	local now = GetTime()
	local safety = now - safetyAt >= SAFETY_EVERY
	if needsPoll or safety then
		local waits = Blip.started
		local changed, moved = Check()
		if safety and not needsPoll then
			safetyAt = now
			if changed or moved or Blip.started ~= waits then stats.caught = stats.caught + 1 end
		end
		Answered(changed, moved)
		if not Usable() then return Watching() end
	end
	if ns.RangeMarksTick then ns.RangeMarksTick(now) end -- (a Distance on screen: asked 4 times a second)
	-- Its Show in row (asked a few times a second as before, ns.RangeVisionHere).
	local here = HereMask() -- (every place's row)
	if here ~= lastHere then
		lastHere = here
		Answered(Check()) -- (its least time counts from when it's seen)
		Kick()
		LooksKick()
	end
	-- A setting changed: with a settings window open, every tick; else once a
	-- second (a /run, a profile picked from elsewhere).
	if safety or SettingsOpen() then
		if safety then safetyAt = now end
		if state.out then Redraw() end
		Kick()
		if ns.RangeLooksSettingsTick then ns.RangeLooksSettingsTick() end
	end
end

-- The target's own events, only while it has one we answer for (its death)
-- or one that could become one (an enemy now, UNIT_FLAGS / UNIT_FACTION).
local unitEvents = CreateFrame("Frame")
function Watching()
	local usable = eventMode and not asleep and Usable() and not Settling()
	-- (The game's range checks: only for a target it answers for.)
	SyncChecks(usable)
	needsPoll = usable and NeedsPoll() or false
	local every = needsPoll and POLL_EVERY or WATCH_EVERY
	if usable then
		if not watch or watchEvery ~= every then
			if watch then watch:Cancel() end
			watch, watchEvery = C_Timer.NewTicker(every, Tick), every
			safetyAt = GetTime()
		end
		unitEvents:RegisterUnitEvent("UNIT_HEALTH", "target")
	else
		if watch then watch:Cancel() end
		watch, watchEvery = nil, nil
		unitEvents:UnregisterEvent("UNIT_HEALTH")
	end
	if eventMode and not asleep and UnitExists("target") and not usable then
		unitEvents:RegisterUnitEvent("UNIT_FLAGS", "target")
		unitEvents:RegisterUnitEvent("UNIT_FACTION", "target")
	else
		unitEvents:UnregisterEvent("UNIT_FLAGS")
		unitEvents:UnregisterEvent("UNIT_FACTION")
	end
end
-- (Several events in a frame, one check: the next frame.)
local checkQueued = false
local function QueuedCheck()
	checkQueued = false
	if asleep or Settling() then return end
	if not ns.RangeHintOn() then return Wake() end
	Answered(Check())
	Watching()
end
local function CheckSoon()
	if checkQueued or asleep or Settling() then return end
	checkQueued = true
	C_Timer.After(0, QueuedCheck)
end
-- (A coming-in or going-out hold ran out: asked again, so its place goes.)
HoldOver = CheckSoon

-- ---------------------------------------------------------------------------
-- Press out and Press in: the game's own cast events, heard only while a
-- place in use is set to one. UNIT_SPELLCAST_FAILED names the spell of a
-- press that failed, out of range among the reasons (saved logs 2026-12-01,
-- Forever, in fights: Rake and Fireball, "Out of range."); UNIT_SPELLCAST_SENT
-- one that went out. The range is asked at that moment, of the spell pressed,
-- so a press that failed for its cooldown or its cost, in range, shows nothing.
-- Cost: per press, a lookup a place on a press and one range question at most;
-- no table, no closure. Pressed again while it's up: held longer, not begun again.
-- ---------------------------------------------------------------------------
-- (One timer waiting, however many presses; a sooner one only when a row with
-- a shorter time is pressed. pressDue: when it runs out, nil with none.)
local pressDue
local PressOver
local function PressTimer(left, now)
	if pressDue and pressDue <= now + left + 0.03 then return end
	pressDue = now + left + 0.02
	C_Timer.After(left + 0.02, PressOver)
end
function PressOver()
	local now = GetTime()
	if pressDue and now >= pressDue - 0.01 then pressDue = nil end
	local soonest, ended = nil, false
	for _, place in ipairs(RANGED) do
		local pl = places[place]
		if pl.onPress then
			local left = pl.heldUntil - now
			if left > 0 then
				soonest = math.min(soonest or left, left)
			elseif pl.show then
				ended = true
			end
		end
	end
	if soonest then PressTimer(soonest, now) end
	if ended then CheckSoon() end
end
local function OnPress(event, id)
	if type(id) ~= "number" or not Plain(id) then return end -- (a secret spell: no range to ask)
	local went = event == "UNIT_SPELLCAST_SENT"
	local when = went and "pressin" or "pressout"
	local now = GetTime()
	local asked, held = false, nil -- (held: the shortest time of the rows it's for)
	for _, place in ipairs(RANGED) do
		local pl = places[place]
		if pl.onPress and WhenOf(place) == when and PressCounts(place, id) then
			if not asked then
				asked = true
				if not ns.RangeHintOn() or TargetWhyNot() then return end
				Yards.NextCheck(now) -- (a range set for it: as you press, not the last check's)
				local reaches = AskReach(id)
				stats.presses = stats.presses + 1
				-- (Failed for being too close, Charge: not too far.)
				if reaches ~= went or (not went and TooClose(id)) then return end
			end
			local keep = ns.RangeMomentTime(KEEP.Of(place))
			pl.pressed, pl.heldUntil = id, now + keep
			held = math.min(held or keep, keep)
		end
	end
	if not held then return end
	PressTimer(held, now)
	-- (Now, not on the next frame: it answers your key.)
	if Settling() then
		checkIn = 0
		return
	end
	Answered(Check())
	Watching()
end
-- A new target: an older press was at the last one, and a least time and a
-- coming in or going out too (but the camera's and the screen edge's:
-- KEEP.stays). Its side of the range is a first answer, never a crossing:
-- another enemy straight after one on the other side played coming in or
-- going out, nobody having moved (audit 2026-12-12).
local function NewTarget()
	for _, slot in ipairs(ns.RANGE_SLOTS_OF.Sound) do soundOf[slot].side = nil end -- (another enemy: nobody crossed anything)
	for _, place in ipairs(RANGED) do
		local pl = places[place]
		pl.wasIn = nil
		if pl.onPress or not KEEP.stays[place] then pl.heldUntil = 0 end
		if not KEEP.stays[place] then pl.upAt = nil end
	end
	Yards.NewTarget()
	state.newTarget = true -- (till the mark has settled for it: Motion)
	if ns.RangeLooksNewTarget then ns.RangeLooksNewTarget() end
	if ns.RangeMarksNewTarget then ns.RangeMarksNewTarget() end
end
local pressEvents = CreateFrame("Frame")
pressEvents:SetScript("OnEvent", function(_, event, _, _, b, c)
	-- (FAILED: unit, cast, spell. SENT: unit, who it's at, cast, spell.)
	OnPress(event, event == "UNIT_SPELLCAST_SENT" and c or b)
end)
function HearPresses(on)
	pressHeard = on
	if on then
		pressEvents:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
		pressEvents:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
	else
		pressEvents:UnregisterAllEvents()
	end
end
unitEvents:SetScript("OnEvent", function(_, event)
	stats.unitEvents = stats.unitEvents + 1
	if event == "UNIT_HEALTH" then
		-- (Every hit on it fires this: only its death matters.)
		local dead = UnitIsDeadOrGhost("target")
		if Plain(dead) and dead then CheckSoon() end
		return
	end
	CheckSoon()
end)

-- Starts watching (a new target, a setting changed, Edit Mode); it stops by
-- itself with no target and the mark gone.
local events = CreateFrame("Frame")
local function Listen(on)
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "SPELLS_CHANGED", "UPDATE_MACROS",
		"PLAYER_REGEN_DISABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
		if on then events:RegisterEvent(event) else events:UnregisterEvent(event) end
	end
	for event in pairs(Yards.TALENT_EVENTS) do -- (one a client doesn't have: refused, no harm)
		if on then pcall(events.RegisterEvent, events, event) else pcall(events.UnregisterEvent, events, event) end
	end
	if eventMode then
		if on then
			eventMode = pcall(events.RegisterEvent, events, "SPELL_RANGE_CHECK_UPDATE") and true or false
		else
			events:UnregisterEvent("SPELL_RANGE_CHECK_UPDATE")
		end
	end
end
function Wake()
	-- Off: nothing runs (no watching, no layout, no spell scan, no events but
	-- the target change, which wakes it if it was turned on without a
	-- refresh) and the mark's gone at once. (Edit Mode's box and the Test
	-- only come with it on.)
	if not ns.RangeHintOn() then
		if asleep then return end
		asleep = true
		ns.SetOnUpdate(frame, nil)
		polling = false
		StopMotion()
		editing, demoUntil, wanted, alpha = false, 0, 0, 0
		state.out, state.why, state.spell, state.reaches, state.foe = false, "off", nil, nil, false
		for _, place in ipairs(RANGED) do
			local pl = places[place]
			pl.on, pl.show, pl.want, pl.why, pl.spell, pl.reaches = false, false, 0, "off", nil, nil
			pl.steps, pl.stepsMax, pl.wasIn, pl.heldUntil = 0, 0, nil, 0
			pl.onPress, pl.when, pl.upAt, pl.kept = false, nil, nil, false
		end
		state.kept, state.markUp = false, false
		for _, slot in ipairs(ns.RANGE_SLOTS_OF.Sound) do
			local sound = soundOf[slot]
			sound.why, sound.spell, sound.reaches, sound.side = "off", nil, nil, nil
		end
		if pressHeard then HearPresses(false) end
		SetMarkAlpha(0)
		Listen(false)
		Watching()
		if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
		if ns.RangeMarksRefresh then ns.RangeMarksRefresh() end
		return
	end
	if asleep then
		asleep = false
		scanned = false -- (the bars may have changed while it slept)
		macroBook = nil
		wipe(nameOf)
		wipe(leastOf)
		wipe(Yards.kept)
		wipe(attackKind)
		wipe(pickSets)
		Listen(true)
	end
	Place()
	if Settling() then
		Redraw()
		checkIn = 0
		-- (Never frame:Show() here: CineMode's fade owns the frame itself.)
		ns.SetOnUpdate(frame, OnUpdate)
		polling = true
		StopMotion()
		Watching() -- (the slow watch stops: this one asks)
	else
		if polling then
			-- (Back from the Test or Edit Mode: the per-frame watch hands over.)
			ns.SetOnUpdate(frame, nil)
			polling = false
		end
		Check()
		-- (Fading out, its target gone: as it was. Drawn again it had no spell, a question mark till it was gone, the
		-- user's video 2026-12-28. Shown again: drawn again.)
		if state.out or alpha == 0 then Redraw() end
		lastHere = HereMask()
		Kick()
		Watching()
	end
	-- (The looks read this state: woken with it, Visions/RangeLooks.lua.)
	if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
	if ns.RangeMarksRefresh then ns.RangeMarksRefresh() end
end
ns.RangeHintRefresh = Wake
-- (CineMode came on or went off, ns.RefreshOutsideCine: only when that turns it on or off, so nothing up plays again.)
function ns.RangeHintOutside()
	if asleep == ns.RangeHintOn() then Wake() end
end
-- (A look that shows steps turned on or off: the checks and steps again.)
function ns.RangeHintRecheck()
	if asleep or not eventMode or Settling() then return end
	Answered(Check())
	Watching()
end

events:RegisterEvent("PLAYER_TARGET_CHANGED")
Listen(true)
events:SetScript("OnEvent", function(_, event, id, inRange)
	if event == "SPELL_RANGE_CHECK_UPDATE" then
		-- (Only ours: the Cooldown Manager turns its spells' checks on too.)
		if Plain(id) and not enabled[id] then return end
		stats.events = stats.events + 1
		-- (For the log's last changes: what the game's event itself said.)
		Blip.cause, Blip.evSpell = event, Plain(id) and id or nil
		-- (Not "and ... or": a false answer would come out nil.)
		if Plain(inRange) then Blip.evIn = inRange else Blip.evIn = nil end
		CheckSoon()
		return
	end
	Blip.cause = event
	if event == "PLAYER_TARGET_CHANGED" then
		Blip.targetAt, Blip.evSpell, Blip.evIn = GetTime(), nil, nil
		-- (A new target's first answer shows at once: nothing of the last one's is waited on.)
		for _, place in ipairs(RANGED) do places[place].reaches, places[place].sureAt = nil, nil end
	end
	if Yards.TALENT_EVENTS[event] then
		scanned = false -- (Auto by your talents: picked again when next asked)
		wipe(Yards.kept) -- (a talent can change a range)
		if eventMode and UnitExists("target") then CheckSoon() end
		return
	end
	if event == "ACTIONBAR_SLOT_CHANGED" or event == "SPELLS_CHANGED" or event == "UPDATE_MACROS" then
		if event ~= "UPDATE_MACROS" then Blip.barsAt = GetTime() end
		scanned = false -- (looked at again when next asked)
		if event ~= "ACTIONBAR_SLOT_CHANGED" then macroBook = nil end
		if event == "SPELLS_CHANGED" then
			wipe(nameOf)
			wipe(leastOf)
			wipe(Yards.kept)
			wipe(attackKind)
			wipe(pickSets)
		end
		-- (Auto's spell may be another now: asked again, once for a burst.)
		if eventMode and UnitExists("target") then CheckSoon() end
		return
	end
	if event == "PLAYER_REGEN_DISABLED" then
		-- A fight starts: its Show in row (In combat) may say here now. Asked
		-- at once, not on the next quarter-second tick past a kept answer up
		-- to 0.25 s old (the user, 2026-12-05, in CineMode: "the letterbox
		-- transition took a sec to start after clicking an enemy").
		HereNow()
		local here = HereMask()
		if here ~= lastHere then
			lastHere = here
			if not Settling() then Answered(Check()) end -- (as the watch's tick)
			Kick()
			LooksKick()
		end
		return
	end
	if event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
		-- (You died, released or came back: the gate asked on the next frame,
		-- and again in case the game's own answer comes a moment after its event.)
		CheckSoon()
		C_Timer.After(0.5, CheckSoon)
		return
	end
	if event == "PLAYER_ENTERING_WORLD" then scanned = false end
	if event == "PLAYER_TARGET_CHANGED" then NewTarget() end
	Wake()
end)

-- Edit Mode: a box over the mark, dragged where you want it, right-click to
-- put it back (as Combat Vision's lower third, CombatVision.lua).
local editHooks
do
	local mover
	local function Snap()
		if not mover then return end
		-- (A size of its own, not SetAllPoints: put down at one point it kept
		-- none, GetCenter gave nothing and the drop wasn't saved, test qeb71.)
		mover:ClearAllPoints()
		mover:SetSize(frame:GetWidth(), frame:GetHeight())
		mover:SetPoint("CENTER", frame, "CENTER")
	end
	local function Mover()
		if mover then return mover end
		mover = CreateFrame("Button", nil, UIParent, "BackdropTemplate")
		mover:SetClampedToScreen(true)
		mover:SetMovable(true)
		mover:RegisterForDrag("LeftButton")
		mover:RegisterForClicks("RightButtonUp")
		mover:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8",
			edgeSize = 1 })
		local text = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		text:SetPoint("BOTTOM", mover, "TOP", 0, 2)
		mover.label = text
		mover:SetScript("OnDragStart", mover.StartMoving)
		mover:SetScript("OnDragStop", function(self)
			self:StopMovingOrSizing()
			if self.SetUserPlaced then self:SetUserPlaced(false) end
			local x, y = self:GetCenter()
			local width, height = UIParent:GetWidth(), UIParent:GetHeight()
			if type(x) == "number" and type(y) == "number" and width > 0 and height > 0 then
				local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
				local db = ns.GetDB()
				db.rangeHintX = math.floor(x * scale / width * 1000000 + 0.5) / 1000000
				db.rangeHintY = math.floor(y * scale / height * 1000000 + 0.5) / 1000000
				db.rangeHintNudge = 0
			end
			Place()
			Snap()
			self.draggedAt = GetTime() -- (the button-up ending a drag isn't a click)
			if ns.RefreshOptions then pcall(ns.RefreshOptions) end -- (the page's two sliders)
		end)
		mover:SetScript("OnClick", function(self)
			if self.draggedAt and GetTime() - self.draggedAt < 0.2 then return end
			local db = ns.GetDB()
			db.rangeHintX, db.rangeHintY, db.rangeHintNudge = DEFAULTS.rangeHintX, DEFAULTS.rangeHintY, 0
			Place()
			Snap()
			if ns.RefreshOptions then pcall(ns.RefreshOptions) end
		end)
		ns.EditModeLook(mover, true)
		return mover
	end
	-- (Edit Mode on: the mark shown as a sample, its box over it; off: both
	-- back to the range. The kit test calls these itself: opening the real
	-- Edit Mode from addon code can taint it, rule
	-- forever.editmode.updatelayoutinfo-taints.)
	local function EditEnter()
		if not ns.RangeHintPageOn() then return end
		editing = true
		Wake()
		Mover()
		mover.label:SetText(ns.EditModeName(L["Range Vision\nDrag to move, right-click to reset"]))
		Place()
		Snap()
		mover:Show()
	end
	local function EditExit()
		editing = false
		if mover then mover:Hide() end
		Wake()
	end
	ns.OnEditMode(EditEnter, EditExit)
	editHooks = { enter = EditEnter, exit = EditExit, mover = function() return mover end }
end

-- For the kit test (Dev/RangeHintTest.lua) and the offline check
-- (Tools/offline/rangehint.lua): what it shows now and why; Fake(answer)
-- stands in for the game's range answer (true, false, "nil"; nil = the game's).
ns.RangeHint = {
	frame = frame, mark = mark, label = label,
	-- (A copy, for the tests: watching = anything of it running, per frame or
	-- the slow watch.)
	State = function()
		return { out = state.out, why = state.why, spell = state.spell, reaches = state.reaches, foe = state.foe,
			steps = state.steps, stepsMax = state.stepsMax, fake = reachForTest,
			alpha = alpha, name = label:GetText(),
			watching = frame:GetScript("OnUpdate") ~= nil or motion:IsShown() or watch ~= nil,
			perFrame = frame:GetScript("OnUpdate") ~= nil or motion:IsShown(), slowWatch = watch ~= nil, eventMode = eventMode,
			checksOn = (function() local n = 0 for _ in pairs(enabled) do n = n + 1 end return n end)() }
	end,
	-- The state itself, read only (the looks read it each frame they draw: no copy, no garbage).
	Live = function() return state end,
	-- (The last changes /cine log lists, as lines, oldest first; the tests'.)
	-- (The confirm's seconds, for the tests whose subject is something else: 0 turns it off.)
	SetConfirm = function(seconds) Blip.confirm = seconds end,
	BlipLines = Blip.Lines,
	Blips = function() return Blip.total end,
	-- (Each place's answer, read only: state.places, the looks read it each frame.)
	Places = function() return places end,
	ARRIVE_HOLD = ARRIVE_HOLD,
	-- (Sound's answer, read only: how often it played and what, for the tests.)
	Sound = function() return sound end,
	-- (The press events heard now, and a press stood in for them.)
	PressHeard = function() return pressHeard end,
	Press = function(event, id) OnPress(event, id) end,
	motionFrame = motion, -- (event mode's per-frame motion: its OnUpdate runs while shown)
	-- (The perf test: checks, safety catches, watch ticks, events, motion frames.)
	stats = stats,
	-- (The offline event-mode test: the game's event API stood in after loading.)
	SetEventMode = function(on)
		eventMode = on and true or false
		asleep = false
		Listen(true)
		Wake()
	end,
	Enabled = function() return enabled end,
	-- (The perf test: one frame of the mark's motion.)
	Motion = function(elapsed) return Motion(elapsed or 0.01) end,
	Evaluate = function() return Evaluate(TargetWhyNot()) end, -- (the gate asked, as Check does)
	Fake = function(answer) reachForTest = answer; Wake() end,
	-- (The looks' stand-in steps with Fake(false): { steps, stepsMax }; nil = 1 of 1.)
	FakeSteps = function(steps, max)
		stepsForTest = steps and { steps, max or steps } or nil
		checkIn = 0
		ns.RangeHintRecheck() -- (by events: asked again at once, nothing per frame to see it)
	end,
	-- (Too close's stand-in: true, false; nil = the game's.)
	FakeNear = function(near) nearForTest = near; Wake() end,
	parts = parts, Redraw = Redraw,
	-- (The Style page's Test: seconds, or 0 to stop; Demoing: running now.)
	Demo = function(seconds)
		if not ns.RangeHintPageOn() then -- (off: no Test either, and its loop not started to stop one)
			demoUntil = 0
			return
		end
		demoUntil = (seconds or 0) > 0 and GetTime() + seconds or 0
		if asleep then -- (held to CineMode, and that's off: woken for the Test, back to sleep after it)
			if demoUntil > 0 then Wake() end
			return
		end
		checkIn = 0
		ns.SetOnUpdate(frame, OnUpdate)
		polling = true
		StopMotion()
	end,
	Demoing = function() return GetTime() < demoUntil end,
	Spells = function() Scan(); return barSpells, barYards, meleeSpells end,
	Chosen = ChosenSpell,
	StepsOf = function(spell, reaches) return Steps(spell, reaches) end, -- (offline: rangehint.lua)
	-- (Edit Mode's enter and exit, and its box: Dev/RangeHintTest.lua's editmode step.)
	EditEnter = editHooks.enter, EditExit = editHooks.exit, Mover = editHooks.mover,
}

Testing = function()
	return editing or GetTime() < demoUntil or (ns.RangeLooks and ns.RangeLooks.Testing()) or false
end
end) -- (ns.Module "visions")
