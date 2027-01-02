-- Cinematic: Range Hint's looks. Every way of showing how far your target is
-- that we're trying, to keep what lands (the user, 2026-12-02: "build a bunch
-- of different options and see which ones land"; Tools/range-looks-plan.md).
--
-- Its settings: the Range Hint icon's Settings tab, folder tabs by where the
-- look shows, each tab a switch ("tabOn:Range Hint/looks:<n>"), a tick per
-- look: Under you (the spell icon, a trail, the reticle, a ripple), Nameplate
-- (brackets, arrows, a beacon: the last two the game's own art, 2026-12-09),
-- Screen edge (vignette, letterbox squeeze), Camera (it breathes, it leans)
-- and Click (its line, its ring). (Trimmed 2026-12-05, the user's notes: the
-- Mark, Arc of dots, Warm edge, Focus pull, Top edge, One edge flash, the
-- Streak and Comet lines gone; Migrations.lua's ns.RangeLooksTrim moves saved
-- picks.) (The nameplate's hanging dots, dotted
-- underline, name warming, dim veil and ripple: removed 2026-12-03, the user:
-- "D is the only nameplate feature I like ... keep the corner option and
-- remove the rest". A saved pick of one of them is brackets now, Migrations.lua.)
--
-- What it reads: Range Hint's state (Visions/RangeHint.lua), ten times a second:
-- out of range or not, and steps, how many of your bar attacks at least as
-- long as your spell don't reach yet (0 = in range). Never yards: the game
-- gives addons none.
--
-- The nameplate looks hang only on the target's own plate: anything anchored
-- to a plate may only depend on that plate (rule
-- forever.plate.line-end-not-ours), so nothing joins it to you. No plate or a
-- locked one: they don't show.
local ADDON_NAME, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Visions/RangeLooks.lua")
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"

local DEFAULTS = ns.DEFAULTS
-- One look at a time in each place (the user, 2026-12-02: "you should only be
-- able to have one icon at a time"): each tab's out-of-range look is one
-- choice, a list; what plays once as you come into range (a ripple, the
-- flash) is a tick of its own, since it never shares the screen with the
-- rest. A trail of chevrons to start with (2026-12-05), three since 2026-12-12.
local CHOICES = {
	-- ("spell": the mark drawn as the spell's icon, its own choice since
	-- 2026-12-03, the user; it was the mark's Shape. "ripple": rings under you
	-- while out of range, one more as you come in, 2026-12-05: it was a tick.)
	-- (March and Halo, the user 2026-12-10: the game's own art they picked
	-- from run qb958, "with some animation groups they could look cool".)
	{ tab = 1, key = "rangeLookYou", default = "trail:chevrons", list = { "none", "spell", "trail:dots",
		"trail:chevrons", "reticle", "ripple", "march", "halo", "cone", "yards" } },
	-- (cone, claws, beam, and the spell's icon and the distance ("spell", "yards") on three places: 2026-12-25,
	-- Tools/range-vision-menu-plan.md. An icon or a distance can be on several rows at once, Visions/RangeMarks.lua.)
	-- (Arrows and Beacon, the user 2026-12-09: the game's own art they picked
	-- from runs qafab, qe762 and qe663, "with some animations they could look
	-- cool". Brackets' Art picks its corners: ours, or two of the game's.)
	{ tab = 2, key = "rangeLookPlate", default = "none", list = { "none", "brackets", "arrows", "beacon", "claws", "spell", "yards" } },
	-- (One edge look and the letterbox, the user 2026-12-05: "these all look bad".)
	{ tab = 3, key = "rangeLookEdge", default = "none", list = { "none", "vignette", "letterbox" } },
	{ tab = 4, key = "rangeLookCamera", default = "none", list = { "none", "breathe", "lean" } },
	-- (The click's line, a list since 2026-12-05, the user: "we need a click
	-- line dropdown", only Tracer, Bolt and Lightning.)
	-- (Ring: the ring alone, since 2026-12-12. It was a tick beside the list,
	-- the user: "i dont like the click ring being in the row there. it should
	-- just be on and they can turn it off in style". With a line it's on by
	-- itself, its Show on Click's style page: rangeLookClickRing.)
	{ tab = 5, key = "rangeLookClick", default = "none", list = { "none", "ring", "tracer", "bolt", "lightning", "beam" } },
	-- (Target frame, 2026-12-12, the user: "for range vision i thought maybe we
	-- could add some stuff to the target frame itself too", built from the
	-- mockups: its portrait gray while out of range, or a ring inside its edge.)
	{ tab = 7, key = "rangeLookFrame", default = "none", list = { "none", "fade", "portraitring", "spell", "yards" } },
}
DEFAULTS.rangeLookClickRing = true
-- (A tick may have a section, a heading over it: none now. The ripple and the
-- edge flash, Coming into range's, went 2026-12-05.)
-- (Self highlight, a tick on Under you, 2026-12-10, the user: "maybe we
-- could have a range vision tab for self highlight?", picked "its own tick":
-- the game's own, drawn on the ground, so it can show with Under you's look.
-- need: the game setting it writes; a client without it: no tick.)
-- (Its own row since 2026-12-11, the user: "why isnt self highlight its own
-- row?": tab 6, the Self place, its own spell, When and Show in. Still a
-- switch: the row's Look list is it and its parts, Options.lua.)
local TICKS = { { tab = 6, key = "rangeLookSelfHighlight", need = "findYourselfAnywhere" } }
local TAB_COUNT = 7 -- Under you, Nameplate, Screen edge, Camera, Click, Self highlight, Target frame
ns.RANGE_LOOK_TAB_COUNT = TAB_COUNT
-- Each look's name in the code, and the choice that is it ("trail": any
-- trail; "line": a line, the click's; "ring": the click's ring, alone or
-- with a line while its style's Show is on).
local LOOK_IS = {
	rangeLookSpell = { "rangeLookYou", "spell" },
	rangeLookTrail = { "rangeLookYou", "trail" }, rangeLookReticle = { "rangeLookYou", "reticle" },
	rangeLookRippleYou = { "rangeLookYou", "ripple" },
	rangeLookMarch = { "rangeLookYou", "march" }, rangeLookHalo = { "rangeLookYou", "halo" },
	rangeLookBrackets = { "rangeLookPlate", "brackets" },
	rangeLookArrows = { "rangeLookPlate", "arrows" }, rangeLookBeacon = { "rangeLookPlate", "beacon" },
	rangeLookVignette = { "rangeLookEdge", "vignette" }, rangeLookLetterbox = { "rangeLookEdge", "letterbox" },
	rangeLookBreathe = { "rangeLookCamera", "breathe" }, rangeLookLean = { "rangeLookCamera", "lean" },
	rangeLookClickLine = { "rangeLookClick", "line" }, rangeLookClickRing = { "rangeLookClick", "ring" },
	rangeLookFrameFade = { "rangeLookFrame", "fade" }, rangeLookFrameRing = { "rangeLookFrame", "portraitring" },
	rangeLookCone = { "rangeLookYou", "cone" }, rangeLookClaws = { "rangeLookPlate", "claws" },
	rangeLookYouYards = { "rangeLookYou", "yards" },
	rangeLookPlateSpell = { "rangeLookPlate", "spell" }, rangeLookPlateYards = { "rangeLookPlate", "yards" },
	rangeLookFrameSpell = { "rangeLookFrame", "spell" }, rangeLookFrameYards = { "rangeLookFrame", "yards" },
}
-- (A mark: a look any number of rows can have at once, each its own.)
ns.RANGE_MARK_LOOKS = { spell = true, yards = true }
local function IsLine(value) return value ~= "none" and value ~= "ring" and value ~= "nil" end
local TAB_OF = {}
for _, c in ipairs(CHOICES) do
	DEFAULTS[c.key] = c.default
	TAB_OF[c.key] = c.tab
end
local TICK_NEED = {} -- [tick] = the game setting it needs (a client without it: never on)
for _, t in ipairs(TICKS) do
	DEFAULTS[t.key] = false
	TAB_OF[t.key] = t.tab
	TICK_NEED[t.key] = t.need
end
for look, is in pairs(LOOK_IS) do TAB_OF[look] = TAB_OF[is[1]] end
ns.RANGE_LOOK_CHOICES, ns.RANGE_LOOK_TICKS = CHOICES, TICKS
-- Copies of the Nameplate and Target frame rows (the user, 2026-12-18; Tools/
-- range-copies-plan.md). A look is held by ONE row of its place: the first row
-- (the base row, then its copies in the order added) whose choice is that look;
-- its range, When, keep time and Show in are that row's. One table: this file
-- is near Lua's 200 locals.
local COPY = { slots = {}, of = {}, key = {}, base = {}, pressed = {}, row = {}, -- (pressed: [row] = the attack pressed) (row: [style id] = the row that holds its look)
	youA = { Trail = 1, Reticle = 1, RippleYou = 1, March = 1, Halo = 1, Cone = 1 }, edgeA = { Vignette = 1, Letterbox = 1 },
	clickA = { Click = 1, ClickRing = 1 },
	plateA = { Brackets = 1, Arrows = 1, Beacon = 1, Claws = 1 },
	plateOut = { Brackets = false, Arrows = false, Beacon = false, Claws = false },
	frameA = { FrameFade = 1, FrameRing = 1 }, whenKeys = {} }
-- (Every type with a look list has its rows, the first the row every player has:
-- Under you 7, Nameplate 3, Target frame 2, Screen edge 2, Camera 2, Click 4.
-- Self highlight is a tick on its first row; a second row never runs.)
for _, family in ipairs({ "You", "Plate", "Frame", "Edge", "Camera", "Click" }) do
	COPY.slots[family] = ns.RANGE_SLOTS_OF[family]
	COPY.of["rangeLook" .. family] = family
end
for family, list in pairs(COPY.slots) do
	for i, slot in ipairs(list) do
		COPY.base[slot] = family
		COPY.key[slot] = i == 1 and "rangeLook" .. family or "rangeLook" .. slot
		if i > 1 then DEFAULTS[COPY.key[slot]] = "none" end
	end
end
-- A number or a table of numbers (one per look: the live plate and frame draw each look by
-- its own row's answer; a preview gives one for all).
function COPY.Per(value, id)
	if type(value) == "table" then return value[id] end
	return value
end
-- The When setting a row has, joined once.
function COPY.WhenKey(slot)
	local key = COPY.whenKeys[slot]
	if not key then
		key = "rangePlaceWhen" .. slot
		COPY.whenKeys[slot] = key
	end
	return key
end
ns.RANGE_ROW_CHOICE = COPY.key -- ([row] = the setting that holds its look)
ns.RANGE_LOOK_ROWS = COPY.slots -- ([family] = its rows, the base first)
-- The tab a look is on (its name: rangeLookTrail, a tick's key...), or nil:
-- Range Look Style's picker heads each look with its tab's name.
function ns.RangeLookTab(look) return TAB_OF[look] end
-- (Every look's name, for the tests and the driver's "anything on" check.)
local LOOKS = {}
for look in pairs(LOOK_IS) do LOOKS[#LOOKS + 1] = look end
for _, t in ipairs(TICKS) do LOOKS[#LOOKS + 1] = t.key end
table.sort(LOOKS)
ns.RANGE_LOOKS = LOOKS
ns.RANGE_LOOK_TABS = "Range Hint/looks"

local function Choice(key)
	local db = ns.db
	local value = db and db[key]
	if value == nil then value = DEFAULTS[key] end
	return value
end
-- The trail's shape, from its choice: dots, chevrons, arc.
local function TrailShape()
	-- (The row that holds the trail: its choice says the shape.)
	local value = tostring(Choice(COPY.key[COPY.row.Trail] or "rangeLookYou"))
	return value:match("^trail:(%a+)$") or "dots"
end
-- The ring's Show on Click's style page (its page off: shown, as it starts).
local function RingShown()
	local look = ns.RangeHintLook
	local value = look and look.rangeLookClickRing
	return value ~= false
end

-- A look's on: Range Vision on, its choice picked (or its tick on). (Its
-- tab's switch: gone with the folder tabs, 2026-12-11, the place rows; a tab
-- left off had its looks set to none, Migrations.lua.)
-- (page: as its page shows it, held to CineMode or not.)
local function On(key, page)
	local Gate = page and ns.RangeHintPageOn or ns.RangeHintOn
	if not (Gate and Gate()) then return false end
	local db = ns.db
	if not db then return false end
	local tab = TAB_OF[key]
	if not tab then return false end
	local is = LOOK_IS[key]
	if is then
		local row = COPY.Holder(key)
		return row ~= nil and not ns.RangePlaceOff(row) -- (its place's switch, on the page)
	end
	if TICK_NEED[key] and GetCVar(TICK_NEED[key]) == nil then return false end
	return Choice(key) and not ns.RangePlaceOff("Self") and true or false
end
ns.RangeLookOn = On

-- The places, a tab each (Under you, Nameplate, Screen edge, Camera, Click,
-- Self highlight, Target frame: the tabs' numbers, not the page's order,
-- ns.RANGE_PLACES), and each look's place.
local PLACE_OF_TAB = { "You", "Plate", "Edge", "Camera", "Click", "Self", "Frame" }
ns.RANGE_PLACE_OF_TAB = PLACE_OF_TAB
-- The row that holds a look now: for the Nameplate's and Target frame's looks the
-- first row (base, then copies added) that picked it, nil if none; every other
-- look's own place.
-- Whether a choice's value is a look (a trail: any trail; a line: any of the click's
-- lines; the ring: alone, or with a line while its style's Show is on).
function COPY.Is(is, value)
	value = tostring(value)
	if is[2] == "trail" then return value:sub(1, 6) == "trail:" end
	if is[2] == "line" then return IsLine(value) end
	if is[2] == "ring" then return value == "ring" or (IsLine(value) and RingShown()) end
	return value == is[2]
end
function COPY.Holder(look)
	local is = LOOK_IS[look]
	local family = is and COPY.of[is[1]]
	if not family then return PLACE_OF_TAB[TAB_OF[look]] end
	local list = COPY.slots[family]
	local Is = COPY.Is
	for i = 1, #list do
		local slot = list[i]
		if (i == 1 or ns.RangeSlotAdded(slot)) and Is(is, Choice(COPY.key[slot])) then return slot end
	end
	return nil
end
ns.RangeLookHolder = COPY.Holder -- (the row that holds a look now, nil if none)

-- ---------------------------------------------------------------------------
-- Rows (the user 2026-12-18; Tools/range-rows-plan.md): the Alerts tab starts
-- with one row and adds any row of any type. A row is a slot of a type. Listed:
-- an added slot (rangeCopy<Slot>), or the first of its type while its look is not
-- None (a Self highlight tick on, a sound picked), or kept on the page this
-- session (a row you just set to None stays, so it doesn't vanish under you).
-- No saved setting is new for the first rows: a player's existing look keeps it listed.
-- ---------------------------------------------------------------------------
COPY.pinned = {} -- [slot] = true: kept on the page till the game restarts (never saved)
-- (Pairs of looks that cannot share the screen, { lookA, lookB }: filled only from
-- what the Range lab shows. None known yet, none guessed.)
COPY.fights = {}
local TYPE_ORDER = ns.RANGE_TYPES
-- Whether a row is on the page now.
function ns.RangeRowListed(slot)
	local base = ns.RANGE_BASE_OF_SLOT[slot]
	if base then return ns.RangeSlotAdded(slot) end
	if COPY.pinned[slot] then return true end
	if slot == "Self" then return Choice("rangeLookSelfHighlight") and true or false end
	if slot == "Sound" then return ns.RangeSoundOn("Sound", true) end
	local key = COPY.key[slot]
	return key ~= nil and tostring(Choice(key)) ~= "none"
end
-- Every row on the page, in the order they run: by type, then in its slots' order.
function ns.RangeRowList(list)
	list = list or {}
	wipe(list)
	for i = 1, #TYPE_ORDER do
		local slots = ns.RANGE_SLOTS_OF[TYPE_ORDER[i]]
		for j = 1, #slots do
			if ns.RangeRowListed(slots[j]) then list[#list + 1] = slots[j] end
		end
	end
	return list
end
-- Why a row would not run, from what the engine knows: "none" (no look or sound
-- picked), "same" (its look is held by an earlier row, the other one), "once" (a
-- second Self highlight: the game has one ring), "fights" (its look cannot share
-- the screen with another row's). nil: it runs (whatever its Show in or When says).
function ns.RangeRowStatus(slot)
	if slot == "Self2" then return "once", "Self" end
	if slot == "Self" then
		if Choice("rangeLookSelfHighlight") then return nil end
		return "none"
	end
	if slot == "Sound" or ns.RANGE_BASE_OF_SLOT[slot] == "Sound" then
		if ns.RangeSoundOn(slot, true) then return nil end
		return "none"
	end
	local family = COPY.base[slot]
	local key = COPY.key[slot]
	if not (family and key) then return nil end
	local value = tostring(Choice(key))
	if value == "none" then return "none" end
	if ns.RANGE_MARK_LOOKS[value] then return nil end -- (each row its own)
	local fights = COPY.fights
	for look, is in pairs(LOOK_IS) do
		if is[1] == "rangeLook" .. family and COPY.Is(is, value) then
			local holder = COPY.Holder(look)
			if holder ~= slot then return "same", holder, look end
			for i = 1, #fights do
				local a, b = fights[i][1], fights[i][2]
				local other = look == a and b or look == b and a or nil
				if other and COPY.Holder(other) then return "fights", COPY.Holder(other), other end
			end
		end
	end
	return nil
end
-- The look a new row of a type starts on: the first of its list no row holds, so it
-- works at once ("none" when every look is used).
function ns.RangeRowFreeLook(type)
	for _, c in ipairs(CHOICES) do
		if c.key == "rangeLook" .. type then
			for _, value in ipairs(c.list) do
				if value ~= "none" then
					local used = false
					for look, is in pairs(LOOK_IS) do
						if is[1] == c.key and COPY.Is(is, value) and COPY.Holder(look) then used = true end
					end
					if not used then return value end
				end
			end
			-- (All used: one more of the spell's icon, where there's one.)
			for _, value in ipairs(c.list) do if value == "spell" then return value end end
		end
	end
	return "none"
end
-- A row of a type added: the first slot not on the page, started on a free look.
-- Gives the slot, or nil (every slot of that type is on the page, or the page has
-- ns.RANGE_MAX_ROWS rows).
function ns.RangeRowAdd(type)
	local list = ns.RangeRowList(COPY.listA or {})
	COPY.listA = list
	if #list >= ns.RANGE_MAX_ROWS then return nil end
	local slots = ns.RANGE_SLOTS_OF[type]
	if not slots then return nil end
	local db = ns.GetDB and ns.GetDB() or ns.db
	for i = 1, #slots do
		local slot = slots[i]
		if not ns.RangeRowListed(slot) then
			local look = type ~= "Self" and type ~= "Sound" and ns.RangeRowFreeLook(type) or nil
			if ns.RANGE_BASE_OF_SLOT[slot] then db["rangeCopy" .. slot] = true end
			if look then db[COPY.key[slot]] = look end
			if slot == "Self" then db.rangeLookSelfHighlight = true end
			COPY.pinned[slot] = true
			return slot
		end
	end
	return nil
end
-- A row taken away. The first row of a type goes back to None (its other settings stay,
-- Add row brings it back as it was); an added row has every setting of its put back.
function ns.RangeRowRemove(slot)
	local db = ns.GetDB and ns.GetDB() or ns.db
	COPY.pinned[slot] = nil
	if ns.RANGE_BASE_OF_SLOT[slot] then
		ns.RangeResetSlot(slot)
	elseif slot == "Self" then
		db.rangeLookSelfHighlight = false
	elseif slot == "Sound" then
		db.rangeSoundIn, db.rangeSoundOut = 0, 0
	elseif COPY.key[slot] then
		db[COPY.key[slot]] = "none"
	end
end
-- A row kept on the page whatever its look (the page's tests, and a row just added), or let go.
function ns.RangeRowPin(slot, on)
	COPY.pinned[slot] = on and true or nil
end
local PLACE_LOOKS = {} -- [place] = its looks' names (choices and ticks)
for look in pairs(LOOK_IS) do
	local place = PLACE_OF_TAB[TAB_OF[look]]
	PLACE_LOOKS[place] = PLACE_LOOKS[place] or {}
	table.insert(PLACE_LOOKS[place], look)
end
for _, t in ipairs(TICKS) do
	local place = PLACE_OF_TAB[t.tab]
	PLACE_LOOKS[place] = PLACE_LOOKS[place] or {}
	table.insert(PLACE_LOOKS[place], t.key)
end
-- A place in use: any of its looks on (Range Hint asks its spell only then).
function ns.RangePlaceOn(place, page)
	if ns.RangeSlotAdded and not ns.RangeSlotAdded(place) then return false end
	local looks = PLACE_LOOKS[COPY.base[place] or place]
	if not looks then return false end
	-- (An icon or a distance: on by itself, whichever other rows have one.)
	local key = COPY.key[place]
	if key and ns.RANGE_MARK_LOOKS[Choice(key)] then
		if Choice(key) == "yards" and ns.RangeDistance.Off(place) then return false end -- (its group's Show: Off)
		local Gate = page and ns.RangeHintPageOn or ns.RangeHintOn
		return Gate ~= nil and Gate() and not ns.RangePlaceOff(place)
	end
	for i = 1, #looks do
		if On(looks[i], page) and COPY.Holder(looks[i]) == place then return true end
	end
	return false
end

-- Turns one look on or off as its tab's list or tick would (the tests).
-- On: its choice picked (a trail: its shape kept, or dots; the click's line:
-- shape, or the one picked, or Tracer). Off: that choice back to none, only
-- if it's the one picked.
function ns.RangeLookSet(key, on, shape)
	local db = ns.GetDB and ns.GetDB() or ns.db
	local is = LOOK_IS[key]
	if not is then
		db[key] = on and true or false
		return key, db[key]
	end
	-- (The click's ring with a line picked: its style's Show; without: Ring.)
	if key == "rangeLookClickRing" and IsLine(tostring(Choice(is[1]))) then
		db[key] = on and true or false
		return key, db[key]
	end
	local want = is[2]
	if want == "trail" then
		want = "trail:" .. (shape or TrailShape())
	elseif want == "line" then
		local now = tostring(Choice(is[1]))
		want = shape or (IsLine(now) and now) or "tracer"
	end
	if on then
		db[is[1]] = want
	elseif On(key) or Choice(is[1]) == want then
		db[is[1]] = "none"
	end
	return is[1], db[is[1]]
end

local function Ease(now, want, elapsed, time)
	if now == want then return now end
	local step = elapsed / time
	if want > now then return math.min(want, now + step) end
	return math.max(want, now - step)
end

local function Color()
	local st = ns.RangeHint and ns.RangeHint.Live and ns.RangeHint.Live() -- (no copy: no garbage)
	if ns.RangeHintMarkColor then return ns.RangeHintMarkColor(st and st.spell) end
	return DEFAULTS.rangeHintR, DEFAULTS.rangeHintG, DEFAULTS.rangeHintB
end

-- Where the looks show: as Range Vision's own mark does (its Show in row,
-- Visions/RangeHint.lua's ns.RangeVisionHere), and only with the screen's UI up.
-- (place: its own Show in row, the place rows 2026-12-11; nil: Under you's.)
local function Shown(place)
	local f = _G.CinematicRangeHint
	if not f or not f:IsVisible() then return 0 end
	return ns.RangeVisionHere and not ns.RangeVisionHere(place) and 0 or 1
end

-- ---------------------------------------------------------------------------
-- Each look's own style (Range Look Style, Tools/range-looks-style-plan.md,
-- the user 2026-12-02: "each setting gets its own style page"). Every look:
-- its own color or the mark's (Own off: the mark's, as before), Opacity,
-- Fade (seconds to come and go); then its own. The defaults are today's
-- look, here, so the looks draw as before with Style left out; with Style,
-- they read through Range Hint Style's switch (ns.RangeHintLook: its page
-- off, these defaults).
-- ---------------------------------------------------------------------------
local STYLE = {
	-- id = { own color to start with (r, g, b) or nil: the mark's; fields }
	-- (Most: 3 since 2026-12-12, the user: dots and chevrons "should be 3"; it was 1.)
	Trail = { nil, { Size = 1, Spacing = 18, Most = 3, Rise = 30 } },
	-- (The reticle, 2026-12-04, the user: "a similar looking icon ... where each
	-- row drops off one at a time", "i dont want it looking cheap". A top row
	-- of two hooks round a dot, and Most rows under it (2 to start with, the
	-- user 2026-12-04, after 3), all up while out of range: they go bottom up
	-- as you come into range, back top down as you leave. Line: the art's
	-- weight. Its Fade: each row's fall.)
	Reticle = { nil, { Size = 1, Spacing = 12, Most = 2, Rise = 26, Line = "normal" } },
	-- (2026-12-12, the user: "this ripple looks a bit cheap": thin glowing
	-- rings spreading, three to a ripple, not one gold-rimmed bold one. Size:
	-- the width a ring grows to; Length: all of its rings, first to last.)
	RippleYou = { nil, { Size = 200, Line = "normal", Length = 1.4, Rings = 3 } },
	-- (March: a trail of the game's arrows pointing ahead, one going per step
	-- that reaches, a wave running forward through them while out of range.
	-- Art: "tutorial", "cursor" (white when tinted), "waypoint", "pageup" or
	-- "target". Size: its longest side's share of 30 px. Tint off: the art's
	-- own gold, as picked in run qb958.)
	March = { nil, { Art = "tutorial", Size = 1, Spacing = 24, Most = 3, Rise = 30, Tint = false, Motion = true } },
	-- (Halo: a ring flat on the ground at your feet, wider a step out
	-- (Grow), a flash as you come in. Art: "select", "swirl", "ping",
	-- "glow" or "spinner"; Motion: the ring pulses, or an echo ripples out
	-- of it, as the art suits. Size: its width's share of 110 px.)
	-- (Spin: the rings that aren't even all round turn flat in place, 2026-12-10,
	-- the user: "can the rings under you rotate?")
	Halo = { nil, { Art = "select", Size = 1, Rise = -6, Grow = 10, Tint = false, Motion = true, Flash = true, Spin = true } },
	-- (Art: "ours" (Thick picks its weight), "bold" (the game's ThinBorder2
	-- corner, tinted as ours) or "ornate" (Adventures' small corner, its own
	-- colors). GAME_ART below.)
	Brackets = { nil, { Corner = 12, Thick = 2, Gap = 9, Shut = true, Art = "ours" } },
	-- (Arrows: one at each end of the bar pointing in, > bar <, coming in a
	-- step at a time (Gap), a nudge toward the bar about once a second while
	-- out of range (Nudge), a flash as they shut (Shut). Art: "arrows" (the
	-- gamepad cursor) or "pointers" (the radial wheel's). Tint off: the art's
	-- own gold, as the user liked it, run qe762. Size: share of its height,
	-- the bar's and 8 px over and under.)
	Arrows = { nil, { Art = "arrows", Size = 1, Gap = 9, Tint = false, Nudge = true, Shut = true } },
	-- (Beacon: one mark above the plate while out of range. Art: "ring",
	-- "diamond", "arrow" or "circle". Motion: the ring turns, the diamond
	-- spins, the arrow bobs, the circle pulses (animation groups: nothing run
	-- per frame by us). Land: it drops onto the plate and fades as you come
	-- into range. Not "Mark": that's Range Vision's own mark, one name each.)
	Beacon = { nil, { Art = "ring", Size = 1, Rise = 4, Tint = false, Motion = true, Land = true } },
	-- (The vignette, 2026-12-05, the user: a soft round darkening from the
	-- corners, no lines or bands. Reach: how far in it comes at the farthest,
	-- a share of the screen; a little of it at one step. Strength: its
	-- darkness at the corners, through ns.VignetteAlpha as Tint's.)
	Vignette = { { 0, 0, 0 }, { Reach = 0.35, Strength = 0.6 } },
	Letterbox = { { 0, 0, 0 }, { Height = 0.045, Feather = 0 } }, -- (Feather: px of soft edge inside each bar, 0 none)
	-- (Click line, the user 2026-12-02: a click on a nameplate sends a quick
	-- line from the click to you, "a quickly animated line", not one held
	-- there while you move. Its shape: the Click tab's list (rangeLookClick:
	-- tracer, bolt, lightning, DrawBeam / DrawLightning). Speed: seconds to
	-- fly the screen's height, so one speed however near you click (the user
	-- 2026-12-12: "should be one constant fast rate"; it was seconds to reach
	-- you, a near click crawled); Tail: its length, a share of the way.
	-- InR / InG / InB: its In range color, a cool blue since 2026-12-12 (the
	-- user), a green before: Migrations.lua clears a saved one.)
	Click = { nil, { Speed = 0.35, Tail = 0.35, Size = 1, InR = 0.36, InG = 0.72, InB = 1 } },
	-- (Click ring, its own style since 2026-12-03, the user: "didnt we
	-- separate?" It took the line's color, size and speed. Length: seconds it
	-- shows, half the line's speed as it was; it grows as it fades. Starts as
	-- the line's: Migrations.lua copies a saved line style once.)
	ClickRing = { nil, { Size = 1, Length = 0.175, InR = 0.36, InG = 0.72, InB = 1 } },
	Breathe = { false, { Far = 1.5, Speed = 0 } }, -- (Speed: yards a second, 0 the game's own zoom speed)
	-- (Self highlight: the game's Self Highlight parts, as its own dropdown
	-- picks them. Circle: the ring on the ground, an arrow on it pointing
	-- where you face (rule forever.self-highlight.circle-is-gamepad-ring).
	-- No color or opacity: the game draws it.)
	SelfHighlight = { false, { Circle = true, Outline = false, Icon = false } },
	Lean = { false, { Turn = 0.5, Tilt = 0.4 } },
	-- (Faded portrait: the target frame's portrait gray (Gray) and darker (Dim)
	-- while out of range, its colors back in range. In or out, no steps: in
	-- the mockups each step's gray was hard to tell from the next.)
	FrameFade = { false, { Gray = 1, Dim = 0.45 } },
	-- (Portrait ring: a thin ring just inside the portrait's edge. Its attacks'
	-- ranges differ: filled from the top, more of it the closer you are. Else a
	-- faint ring. It closes with a glint (Glint) as you come in, then goes. A
	-- blue of its own: the mark's color was lost against the gold frame.)
	-- (Anim: how it moves while it's up, "still" or one of YouArt.RingMotion's,
	-- 2026-12-12, the user: "looks bad just static"; Speed: 1 as made.)
	FrameRing = { { 0.43, 0.78, 1 }, { Line = "normal", Glint = true, Anim = "sweep", Speed = 1, Art = "ours" } },
	-- (2026-12-25, Tools/range-vision-menu-plan.md. Cone: the game's ground cone, up the screen from you. Claws: its
	-- slash over the enemy, once each time.)
	Cone = { nil, { Size = 1, Rise = 4 } },
	Claws = { { 1, 1, 1 }, { Size = 1, Rise = -62 } },
}
-- (The new motion and arrivals, Visions/RangeArrive.lua: a switch each, on to start with, for the looks with none of their
-- own; and an In range color of their own, off: the page's.)
do
	local MOTION, ARRIVE = { "Trail", "Reticle", "Brackets", "Vignette", "Letterbox", "Cone" }, { "Trail", "Reticle", "RippleYou",
		"March", "FrameFade", "Vignette", "Letterbox", "Click", "ClickRing", "Cone" }
	for _, id in ipairs(MOTION) do STYLE[id][2].Motion = true end
	for _, id in ipairs(ARRIVE) do STYLE[id][2].Arrive = true end
	for id, def in pairs(STYLE) do
		if def[1] ~= false and def[2].InR == nil and id ~= "Claws" then
			def[2].InOwn, def[2].InR, def[2].InG, def[2].InB = false, 0.36, 0.72, 1
		end
	end
end
ns.RANGE_LOOK_STYLE = STYLE
-- The portrait ring's animations, for its pickers (the Look popup's swatches,
-- its Style tab's list): { value, name, what it does }. Made the first time
-- it's asked for, after the language is picked.
local ringAnims
function ns.RangeRingAnims()
	local L = ns.L
	ringAnims = ringAnims or {
		{ "still", L["Still"] },
		{ "sweep", L["Sweep"], L["A streak of light circles it."] },
		{ "breathe", L["Breathe"], L["It slowly brightens and dims."] },
		{ "tips", L["Live tips"], L["The two ends of its lit part pulse."] },
		{ "echo", L["Closing echo"], L["Rings grow out to it from the middle."] },
		{ "chase", L["Chase"], L["Light runs down both sides to where it closes."] },
		{ "dashes", L["Turning dashes"], L["Its faint ring is dashes, slowly turning."] },
	}
	return ringAnims
end
for id, def in pairs(STYLE) do
	local p = "rangeLook" .. id
	if def[1] ~= false then -- (the camera's two have no color or opacity)
		DEFAULTS[p .. "Own"] = def[1] ~= nil
		local c = def[1] or { DEFAULTS.rangeHintR, DEFAULTS.rangeHintG, DEFAULTS.rangeHintB }
		DEFAULTS[p .. "R"], DEFAULTS[p .. "G"], DEFAULTS[p .. "B"] = c[1], c[2], c[3]
		DEFAULTS[p .. "Alpha"] = 1
	end
	DEFAULTS[p .. "Fade"] = id == "Lean" and 0.8 or id == "Reticle" and 0.28
		or (id == "FrameFade" or id == "FrameRing") and 0.35 or 0.2
	for field, value in pairs(def[2]) do DEFAULTS[p .. field] = value end
end
-- Which style a look's name uses (its list's entry, its tick).
local STYLE_OF = {
	rangeLookTrail = "Trail", rangeLookReticle = "Reticle", rangeLookRippleYou = "RippleYou",
	rangeLookMarch = "March", rangeLookHalo = "Halo",
	rangeLookBrackets = "Brackets", rangeLookArrows = "Arrows", rangeLookBeacon = "Beacon", rangeLookVignette = "Vignette", rangeLookLetterbox = "Letterbox",
	rangeLookBreathe = "Breathe", rangeLookLean = "Lean", rangeLookClickLine = "Click",
	rangeLookClickRing = "ClickRing", rangeLookSelfHighlight = "SelfHighlight",
	rangeLookFrameFade = "FrameFade", rangeLookFrameRing = "FrameRing",
	rangeLookCone = "Cone", rangeLookClaws = "Claws",
}
ns.RANGE_LOOK_STYLE_OF = STYLE_OF
-- Each style's place (its look's tab): the live looks ease toward that
-- place's own answer.
local PLACE_OF_STYLE = COPY.row
for look, id in pairs(STYLE_OF) do PLACE_OF_STYLE[id] = PLACE_OF_TAB[TAB_OF[look]] end

-- Each setting's key, joined once ("rangeLook" .. id .. field).
local KEY = setmetatable({}, { __index = function(keys, id)
	local byField = setmetatable({}, { __index = function(t, field)
		local key = "rangeLook" .. id .. field
		t[field] = key
		return key
	end })
	keys[id] = byField
	return byField
end })
-- A look's setting now: Range Hint Style's (its page on), else the default.
local function Read(key)
	local look = ns.RangeHintLook
	local value = look and look[key]
	if value == nil then value = DEFAULTS[key] end
	return value
end
-- (Kept between draws while no settings window is open: each one went
-- through Range Hint Style's page lookup, 29 a frame, offline 2026-12-02.
-- Cleared on every refresh and once a second; a preview reads afresh.)
local NONE = {}
local cache, caching = {}, false
local function S(id, field)
	local key = KEY[id][field]
	if not caching then return Read(key) end
	local value = cache[key]
	if value == nil then
		value = Read(key)
		cache[key] = value == nil and NONE or value
		return value
	end
	if value == NONE then return nil end
	return value
end
ns.RangeLookStyle = function(id, field) return Read(KEY[id][field]) end
-- A look's color: its own, or the mark's (r, g, b).
local function LookColor(id, r, g, b)
	if S(id, "Own") then return S(id, "R") or r, S(id, "G") or g, S(id, "B") or b end
	-- (By the spell's school: its own row's spell, a press's the attack pressed. It was Under you's icon's for all of them, and
	-- none as the target was dropped: the color flipped as they faded, 2026-12-28.)
	if ns.RangeHintLook and ns.RangeHintLook.rangeHintColorBy == "school" and ns.RangeHintChosenSpell then
		local row = COPY.row[id]
		return ns.RangeHintMarkColor(COPY.pressed[row] or ns.RangeHintChosenSpell(row))
	end
	return r, g, b
end
local function Num(id, field, low, high)
	local value = tonumber(S(id, field)) or tonumber(DEFAULTS[KEY[id][field]]) or 0
	if low and value < low then value = low end
	if high and value > high then value = high end
	return value
end

-- ---------------------------------------------------------------------------
-- The state the looks draw from, one for the screen and one per preview:
-- steps (eased per look, by its own Fade), the most there are, and what's
-- left of each one-shot.
-- ---------------------------------------------------------------------------
local RIPPLE_TIME, FLASH_TIME = 1.4, 0.8 -- (their Lengths to start with)
local oneShotScale = 1 -- (the kit test slows the ripples and flash so a paced shot catches them)
-- (reticle: what's left of the reticle's lock as you come into range;
-- has / shownK: a live enemy targeted, and the reticle's whole fade toward
-- it, so a target lost fades it all at once, not a row at a time as if you
-- walked in.)
-- (retTop, retLock / retLockV, retGlow: its top row's fade, how far its hooks
-- have closed (and how fast) and its glint, each moved a little each frame
-- toward where the lock wants them, never set outright: the range answer
-- flips in and out at the edge, out and in again within 0.2 s (the user's
-- log, 2026-12-04 11:36:51-53, "the animation when you come in range is a bit
-- glitchy"), and each flip snapped the hooks back and the top row's fade to
-- full in one frame. Now a flip turns them round where they are.)
local GONE_TIME = 0.2
local function NewState()
	-- (pulseIn: seconds till the ripple's next ring while out of range.)
	-- (targetOf / maxStepsOf / wasInOf: each place's own, the live looks'; a
	-- preview's state has none and reads target / maxSteps. flashYou: the
	-- halo's, Under you's arrival; flash: the plate's; flashFrame: the target
	-- frame's ring; fill: how much of that ring is lit, 1 closed.)
	return ns.RangeArrive.State({ target = 0, kOf = {}, maxSteps = 1, wasIn = nil, rippleYou = 0, flash = 0, flashYou = 0, pulseIn = 0,
		flashFrame = 0, fill = 1,
		rippleYouLen = RIPPLE_TIME, flashLen = FLASH_TIME, reticle = 0, reticleLen = 1, has = true, shownK = 1,
		rippleQueued = false,
		retTop = 0, retLock = 0, retLockV = 0, retGlow = 0 })
end
local live = NewState()
local RANGED_PLACES = ns.RANGE_RANGED_PLACES or { "You", "Plate", "Edge", "Camera" }
live.targetOf, live.maxStepsOf, live.wasInOf, live.flashOf = {}, {}, {}, {}
for _, place in ipairs(RANGED_PLACES) do live.targetOf[place], live.maxStepsOf[place] = 0, 1 end
local function K(st, id) return st.kOf[id] or 0 end
-- (The live state: the look's own place's target; a preview's: target.)
local function TargetOf(st, id)
	local of = st.targetOf
	local t = of and of[PLACE_OF_STYLE[id]]
	if t == nil then return st.target end
	return t
end
local reticleOn = false -- (the live reticle on: ComputeActive, below)
local function Clamp01(v) return v < 0 and 0 or v > 1 and 1 or v end
local function Smooth(t) return t * t * (3 - 2 * t) end
-- The reticle's lock as you come into range, after its last row's fall (its
-- Fade): the hooks close on the dot, a glint, a short hold, then it fades.
local LOCK_IN, LOCK_HOLD, LOCK_OUT, TOP_IN = 0.18, 0.3, 0.35, 0.15
-- (The hooks' spring: about 2.6 turns a second, damped to settle with one
-- small overshoot, as the old 0.18 s snap had.)
local SPRING_W, SPRING_DAMP = 2 * math.pi * 2.6, 0.55
-- (How many rows it has: Most rows. The lock starts as its last row, the
-- top one, is most of the way down: the rows fall one after another, each
-- over its Fade.)
local function RetRows() return math.floor(Num("Reticle", "Most", 1, 4) + 0.5) end
local function ReticleStep(st, elapsed)
	local dt = elapsed / oneShotScale
	local out = TargetOf(st, "Reticle") > 0 -- (its own row's answer)
	if out then st.reticle = 0 end -- (out again: the lock turns back, see below)
	local held = not out and st.holdNow ~= nil and st.holdNow(st, "Reticle") -- (Always, in range: its top row stays, shut)
	local topOn, lockOn, spark = out or held, held, 0
	st.lockAt = nil
	if st.reticle > 0 then
		local t = (st.reticleLen - st.reticle) / oneShotScale - Num("Reticle", "Fade", 0.01) * (RetRows() - 0.4)
		st.lockAt = t
		lockOn = t >= 0
		topOn = held or t < LOCK_IN + LOCK_HOLD
		spark = t > 0 and math.sin(Clamp01(t / (LOCK_IN + 0.14)) * math.pi) or 0
	end
	local moving = st.reticle > 0
	-- The top row: in over TOP_IN, out over LOCK_OUT (drawn smoothed).
	local want = topOn and 1 or 0
	if st.retTop ~= want then
		st.retTop = Ease(st.retTop, want, dt, want > st.retTop and TOP_IN or LOCK_OUT)
		moving = true
	end
	-- The hooks: a spring toward closed (1) or open (0). (Steps capped at
	-- 1/30 s: a long frame can't throw it.)
	local goal = lockOn and 1 or 0
	local x, v = st.retLock, st.retLockV
	if x ~= goal or v ~= 0 then
		local left = dt
		while left > 0 do
			local h = math.min(left, 1 / 30)
			v = v + (SPRING_W * SPRING_W * (goal - x) - 2 * SPRING_DAMP * SPRING_W * v) * h
			x = x + v * h
			left = left - h
		end
		if math.abs(goal - x) < 0.002 and math.abs(v) < 0.02 then x, v = goal, 0 end
		st.retLock, st.retLockV = x, v
		moving = true
	end
	-- The glint: its spark, or what's left of the last one fading (never cut).
	local glow = math.max(spark, st.retGlow - dt * 4)
	if glow < 0 then glow = 0 end
	if glow ~= st.retGlow then
		st.retGlow = glow
		moving = true
	end
	-- Its target lost: all of it at once.
	local shown = st.has and 1 or 0
	if st.shownK ~= shown then
		st.shownK = Ease(st.shownK, shown, elapsed, GONE_TIME)
		moving = true
	end
	return moving
end
-- ids: the looks to ease (a list of style ids), or nil: every look (a
-- preview). Gives whether any still moves.
-- (Each look eases toward the steps; the reticle toward all its rows while
-- out of range, none in range: the user 2026-12-04, "it should remove bottom
-- up when you go in range and show top down when you leave it". Its rows were
-- the steps, so they went one by one as you walked closer, before range.)
local function WantOf(st, id)
	if id == "Reticle" then return TargetOf(st, id) > 0 and RetRows() or 0 end
	-- (The target frame's two: there or not, whole. The ring's steps: its fill.)
	if id == "FrameFade" or id == "FrameRing" then return TargetOf(st, id) > 0 and 1 or 0 end
	return TargetOf(st, id)
end
local function Advance(st, elapsed, ids)
	local moving, ring = false, not ids
	if ids then
		for i = 1, #ids do
			local id = ids[i]
			if id == "FrameRing" then ring = true end
			local now, want = st.kOf[id] or 0, WantOf(st, ids[i])
			if now ~= want then
				local eased = Ease(now, want, elapsed, math.max(0.01, Num(id, "Fade")))
				st.kOf[id] = eased
				if eased ~= want then moving = true end
			end
		end
	else
		for id in pairs(STYLE) do
			st.kOf[id] = Ease(st.kOf[id] or 0, WantOf(st, id), elapsed, math.max(0.01, Num(id, "Fade")))
		end
	end
	-- (The target frame's ring: full in range, and for a When that shows it only
	-- as you reach. Out: a share a step, or empty with one range to go by.)
	if ring then
		local steps, fill = TargetOf(st, "FrameRing"), 1
		if steps > 0 then
			local row = PLACE_OF_STYLE.FrameRing
			local most = st.maxStepsOf and st.maxStepsOf[row] or st.maxSteps or 1
			local when = st.targetOf and Choice(COPY.WhenKey(row))
			if S("FrameRing", "Art") ~= "ours" then
				fill = 0 -- (the runes have no part to light)
			elseif when ~= "in" and when ~= "arrive" and when ~= "pressin" then
				fill = most > 1 and Clamp01(1 - steps / (most + 1)) or 0
			end
		end
		if st.fill ~= fill then
			-- (Closing: done before its glint starts to go.)
			st.fill = Ease(st.fill, fill, elapsed, math.max(0.01, Num("FrameRing", "Fade") * (fill == 1 and 1 or 1.5)))
			moving = true
		end
	end
	st.flashFrame = math.max(0, st.flashFrame - elapsed)
	st.rippleYou = math.max(0, st.rippleYou - elapsed)
	if st.rippleQueued and st.rippleYou == 0 then -- (the arrival's ring, after the pulse's: Arrive)
		st.rippleQueued = false
		st.rippleYou = st.rippleYouLen
		moving = true
	end
	st.pulseIn = math.max(0, st.pulseIn - elapsed)
	st.flash = math.max(0, st.flash - elapsed)
	local flashOf = st.flashOf
	if flashOf then
		for slot, left in pairs(flashOf) do
			if left > 0 then flashOf[slot] = math.max(0, left - elapsed) end
		end
	end
	st.flashYou = math.max(0, st.flashYou - elapsed)
	st.reticle = math.max(0, st.reticle - elapsed)
	-- (Only with the reticle drawn, the live one or a preview: no frames for it else.)
	if (not ids or reticleOn) and ReticleStep(st, elapsed) then moving = true end
	-- (The new arrivals, and Always's hold in range: Visions/RangeArrive.lua.)
	if ns.RangeArrive.Step(st, elapsed / oneShotScale, ids, st.holdNow or COPY.NoHold) then moving = true end
	return moving
end
function COPY.NoHold() return false end
-- (Whether a look is held up in range now: its row's When is Always, and your target's in range.)
function COPY.HoldLive(_, id)
	local st = ns.RangeHint and ns.RangeHint.Live and ns.RangeHint.Live()
	local pl = st and st.foe and st.places and st.places[PLACE_OF_STYLE[id]]
	return pl and pl.when == "always" and pl.reaches == true or false
end
live.holdNow = COPY.HoldLive
COPY.arrives = {}
for look, id in pairs(STYLE_OF) do
	if id ~= "Click" and id ~= "ClickRing" and id ~= "Claws" and STYLE[id][1] ~= false or id == "FrameFade" then COPY.arrives[id] = look end
end
local function ReticleLen()
	return (Num("Reticle", "Fade", 0.01) * (RetRows() - 0.4) + LOCK_IN + LOCK_HOLD + LOCK_OUT) * oneShotScale
end
-- Coming into range: the one-shots (the ripple its own Length; the flash,
-- the brackets' as they shut, its own time since the edge flash went).
-- place: the place that came into range ("You": the ripple, the reticle's
-- lock, the halo's flash; "Plate": the plate's flash), nil: all (a preview).
local function Arrive(st, place)
	st.flashLen = FLASH_TIME * oneShotScale
	-- (Each of Under you's looks arrives with its own row: the ripple, the halo's
	-- flash and the reticle's lock. A preview, no place: all.)
	local rowOf = PLACE_OF_STYLE
	local Start, played = ns.RangeArrive.Start, false
	-- (A look's new arrival, each by its own row, the live ones only while on.)
	for id, look in pairs(COPY.arrives) do
		if (place == nil or place == rowOf[id]) and (st ~= live or COPY.active[look]) and Start(st, id) and id == "RippleYou" then
			played = true
		end
	end
	if played then -- (it closes in on you: a pulse's ring still going out runs on under it)
		st.rippleQueued = false
	elseif place == nil or place == rowOf.RippleYou then
		-- (A pulse's ring still going out: past its first half, the arrival's
		-- ring waits for it (Advance starts it); in its first half, it is the
		-- arrival's. Started over, it snapped back small: Range Vision lab
		-- 2026-12-11, scene leave.)
		local len = Num("RippleYou", "Length", 0.2) * oneShotScale
		if st.rippleYou > 0 then
			st.rippleQueued = st.rippleYou < st.rippleYouLen * 0.5
		else
			st.rippleYouLen, st.rippleYou = len, len
		end
		st.pulseIn = 0
	end
	if place == nil or place == rowOf.Halo then
		-- (A flash still running (in, out and in again at the edge): it runs on,
		-- not started over: its swell dropped back in one frame, the lab's scene edge.)
		if st.flashYou <= 0 then st.flashYou = st.flashLen end
	end
	if place == nil or place == rowOf.Reticle then
		st.reticleLen = ReticleLen()
		st.reticle = st.reticleLen
	end
	if place == nil or COPY.base[place] == "Plate" then
		local of = st.flashOf
		if of and place and (of[place] or 0) <= 0 then of[place] = st.flashLen end
		if st.flash <= 0 then st.flash = st.flashLen end -- (any row's: the "still moving" reads)
	end
	-- (The ring's flash: its own row's arrival.)
	if (place == nil or (COPY.base[place] == "Frame" and place == PLACE_OF_STYLE.FrameRing)) and st.flashFrame <= 0 then
		st.flashFrame = st.flashLen
	end
end
-- The ripple while out of range (the user 2026-12-05: "pulse while out, once
-- in"): a ring each time the last is done and its gap has passed, the gap
-- shorter the closer you are (0.25 s a step: one step out, about one ring a
-- second at its first Length). on: the ripple picked, out of range, shown.
-- Gives whether one started.
local PULSE_GAP = 0.25
local function Pulse(st, on)
	if not on then
		st.pulseIn = 0
		return false
	end
	if st.rippleYou > 0 or st.pulseIn > 0 then return false end
	local len = Num("RippleYou", "Length", 0.2) * oneShotScale
	st.rippleYouLen, st.rippleYou = len, len
	st.pulseIn = len + PULSE_GAP * math.max(1, TargetOf(st, "RippleYou")) * oneShotScale
	return true
end
-- (The mark textures have the shape a small share of them: an 11 px dot drew
-- about 3 px, run qa5fa. Sizes here are the texture's. Two layers each, a
-- tinted core and its rim (gold metal, or a line of light's white heart):
-- ns.RangeArtPath / ns.RangeArtPair, RangeHint.lua.)
local DOT = 3
-- (Texture paths whole, kept: joined at each draw, each was a new string
-- once the old one was collected.)
local Art, Pair = ns.RangeArtPath, ns.RangeArtPair
local RING = { thin = Art("ring_thin"), normal = Art("ring_normal"), bold = Art("ring_bold"),
	wave = Art("wave_bold") } -- (wave: lying flat already, the click's landing, as the ripple's)
local TEX_DOT, TEX_CHEVRON = Art("dot_normal"), Art("chevron_normal")
local CORNER = { thin = Art("corner_thin"), normal = Art("corner_normal"), bold = Art("corner_bold") }
-- The game's own art the plate looks can use (the user's picks, 2026-12-09,
-- runs qafab, qe762, qe663): an atlas (its sheet and coords read once, so it
-- can be flipped by coords) or a file. src: which corner or end the art
-- itself is (corners: TL; ends: L, pointing right). own: drawn in its own
-- colors (tinted only where a look's Tint says). scale: its height's share
-- (the pointer's sliver is a small part of its square). motion: the Beacon's.
local GAME_ART = {
	bold = { file = "Interface\\COMMON\\ThinBorder2-Corner", src = "TL" },
	ornate = { atlas = "AdventuresFrame-Corner-Small-TopLeft", src = "TL", own = true },
	arrows = { atlas = "gamepad-largecursor", src = "L" },
	pointers = { atlas = "Radial_Wheel_Select_Pointer", src = "L", scale = 2 },
	ring = { atlas = "gamepad-targeting-overlay", motion = "turn" },
	diamond = { atlas = "gamepad-mapquestlog-cursor-diamond-gold", motion = "spin" },
	arrow = { atlas = "Adventures-Target-Indicator", motion = "bob" },
	circle = { atlas = "gamepad-targeting-hostile", motion = "pulse" },
	-- Under you's (the user's picks, 2026-12-10, run qb958). March's arrows
	-- pointing ahead (up: the art points right, a quarter turn left by its
	-- coords; white: the art to use tinted). Halo's rings, flat on the ground
	-- (motion: "pulse", the ring itself, or "echo", a copy rippling out).
	tutorial = { atlas = "NPE_ArrowUp" },
	cursor = { atlas = "gamepad-largecursor", up = true, white = "cursorwhite" },
	cursorwhite = { atlas = "gamepad-largecursor-white", up = true },
	waypoint = { atlas = "Navigation-Tracked-Arrow" },
	pageup = { atlas = "ui-hud-actionbar-pageuparrow-up" },
	target = { atlas = "gamepad-targeting-up" },
	select = { atlas = "charactercreate-ring-select", motion = "pulse" },
	-- (spins: uneven round its ring, so a turn shows: Halo's Spin turns it.)
	swirl = { atlas = "PowerSwirlAnimation-YellowRing", motion = "echo", spins = true },
	ping = { file = "Interface\\Minimap\\UI-Minimap-Ping-Expand", motion = "echo" },
	glow = { file = "Interface\\Cooldown\\ping4", blend = "ADD", motion = "echo" }, -- (black ground: drawn additive)
	spinner = { atlas = "Spinner_Ring", motion = "pulse", spins = true },
	-- (2026-12-25: the game's ground circle for aiming a spell; a keystone's ring of runes, round the portrait.)
	spellcircle = { file = "Interface\\SpellShadow\\Spell-Shadow-Acceptable", motion = "pulse", spins = true, gray = true, share = 1.25 },
	-- (gold: ours, solid, Media/make_range_art.py. The game's Timerunning swoop until then: smoke made for a big frame, at
	-- this size four smears that ran into each other and went white on snow, the user: "looks bad".)
	gold = { file = ART .. "RangeArt_corner_gold", src = "TL", own = true, share = 1.5 },
	runes = { file = "Interface\\Challenges\\ChallengeModeRunes", at = { 0, 262 / 1024, 712 / 1024, 978 / 1024 }, gray = true },
}
-- An art's sheet, coords and size, worked out the first time it's asked for
-- (kept in its entry); false where the client hasn't that atlas (the look
-- then falls back: ours, or its first art).
local function GameArt(name)
	local art = GAME_ART[name]
	if not art then return nil end
	if art.ready == nil then
		art.ready = false
		if art.atlas then
			local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(art.atlas)
			if info and (info.file or info.filename) then
				art.sheet = info.file or info.filename
				art.l, art.r, art.t, art.b = info.leftTexCoord or 0, info.rightTexCoord or 1, info.topTexCoord or 0, info.bottomTexCoord or 1
				art.w, art.h = info.width or 1, info.height or 1
				art.ready = true
			end
		else
			local at = art.at
			art.sheet, art.l, art.r, art.t, art.b, art.w, art.h = art.file, at and at[1] or 0, at and at[2] or 1, at and at[3] or 0,
				at and at[4] or 1, 1, 1
			art.ready = true
		end
	end
	return art.ready and art or nil
end
ns.RangeLookGameArt = GameArt -- (the kit test and the offline check)

-- ---------------------------------------------------------------------------
-- A rig: every look's frames, drawn on the screen (the live one) or on a
-- preview's stage (Range Look Style), by the same code (preview-match rule).
-- spec: { you = parent under you, plate = parent of the plate holder, edge =
-- parent of the edge layer, height, width = functions: the edge layer's
-- size, live = true for the screen's }.
-- ---------------------------------------------------------------------------
local function MakeRig(spec)
	local rig = { live = spec.live, height = spec.height, width = spec.width }
	-- Under you: the trail and the ripple.
	local you = CreateFrame("Frame", nil, spec.you)
	you:SetSize(1, 1)
	you:SetPoint("CENTER", spec.spot or spec.you, "CENTER", 0, 0)
	rig.you, rig.pips = you, {}
	for i = 1, 4 do
		local t = Pair(you:CreateTexture(nil, "ARTWORK"))
		t:SetAlpha(0)
		rig.pips[i] = t
	end
	rig.ringYou = {}
	for i = 1, 3 do
		-- (Its "rim": the line's white heart, lit over the tinted glow.)
		local t = Pair(you:CreateTexture(nil, "ARTWORK"))
		t.rim:SetBlendMode("ADD")
		t:SetPoint("CENTER", you, "CENTER", 0, -6)
		t:SetAlpha(0)
		rig.ringYou[i] = t
	end
	-- The reticle: its two hooks and dot (the top row), a row per step, and
	-- the lock's glint (ADD, no rim). Textures set when its Line changes.
	local function Clear(t)
		t:SetAlpha(0)
		return t
	end
	rig.retHooks = { Clear(Pair(you:CreateTexture(nil, "ARTWORK", nil, 2))),
		Clear(Pair(you:CreateTexture(nil, "ARTWORK", nil, 2))) }
	rig.retDot = Clear(Pair(you:CreateTexture(nil, "ARTWORK", nil, 4)))
	rig.retRows = {}
	for i = 1, 4 do rig.retRows[i] = Clear(Pair(you:CreateTexture(nil, "ARTWORK", nil, 2))) end
	rig.retGlint = Clear(you:CreateTexture(nil, "OVERLAY"))
	rig.retGlint:SetTexture(ART .. "RangeArt_dot_glow")
	rig.retGlint:SetBlendMode("ADD")
	rig.retGlint:SetPoint("CENTER", you, "CENTER", 0, 0)
	-- March: its arrows (the game's art, no rim). Halo: a frame of its own,
	-- the look's alpha on it (so its echo's fade is the animation's alone,
	-- whatever the game does with an Alpha animation and SetAlpha), its ring
	-- and the echo. Their motions: animation groups, made the first time.
	rig.march = {}
	for i = 1, 4 do rig.march[i] = Clear(you:CreateTexture(nil, "ARTWORK", nil, 1)) end
	local halo = CreateFrame("Frame", nil, you)
	halo:SetSize(1, 1)
	halo:SetPoint("CENTER", you, "CENTER", 0, 0)
	halo:SetAlpha(0)
	rig.halo = halo
	rig.haloRing = halo:CreateTexture(nil, "ARTWORK")
	rig.haloEcho = halo:CreateTexture(nil, "ARTWORK", nil, -1)
	rig.haloEcho:Hide()
	-- (Spin's: its own frame, its OnUpdate set only while the ring turns.)
	rig.haloSpin = CreateFrame("Frame", nil, halo)
	-- On the target's nameplate: one holder over its bar, the looks round it.
	local plate = CreateFrame("Frame", spec.live and "CinematicRangePlateLooks" or nil, spec.plate)
	plate:SetSize(1, 1)
	if spec.live then plate:SetFrameStrata("LOW") end
	plate:Hide()
	rig.plate, rig.plateAlpha = plate, 1
	rig.cornerBox = CreateFrame("Frame", nil, plate)
	rig.cornerBox:SetAllPoints(plate)
	local function Tex(layer, sub, paired)
		-- (The corners on a frame of their own: it drifts, Visions/RangeArrive.lua.)
		local t = (paired and rig.cornerBox or plate):CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
		if paired then Pair(t) end
		t:SetAlpha(0)
		return t
	end
	-- (A corner each, its two arms one piece of art: TOPLEFT's, flipped for the rest.)
	rig.corners = {}
	for i = 1, 4 do
		rig.corners[i] = Tex(nil, nil, true)
		rig.corners[i]:SetTexture(CORNER.thin)
	end
	-- (Arrows: one each end, the left one as the art is, the right flipped.
	-- Beacon: one mark over the plate. Plain textures, no rim: the game's art.
	-- Their motions: animation groups, made the first time each is wanted.)
	rig.ends = { Tex(), Tex() }
	rig.beacon = Tex("OVERLAY")
	-- The edges: one layer (the screen's: over the world, under the UI; it
	-- stays when CineMode hides the UI, ns.AddOverlay).
	local edge = CreateFrame("Frame", spec.live and "CinematicRangeEdge" or nil, spec.edge)
	edge:SetAllPoints(spec.edge)
	if spec.live then
		edge:SetFrameStrata("BACKGROUND")
		edge:SetFrameLevel(1)
	end
	edge:EnableMouse(false)
	edge:Hide()
	if spec.live and ns.AddOverlay then ns.AddOverlay(edge) end
	rig.edge = edge
	-- The vignette: Tint's rounded corner pieces and the edges between them
	-- (Atmosphere/Tint.lua's ns.CreateVignette, Media/make_vignette.py): no
	-- creases, no bands. Hidden till drawn.
	-- (On the edge layer itself: on a frame of its own that breathed, nothing showed on Forever, run q1a6a.)
	rig.vignette = ns.CreateVignette(edge)
	for _, piece in pairs(rig.vignette) do piece:Hide() end
	rig.barTop = edge:CreateTexture(nil, "BORDER")
	rig.barTop:SetPoint("TOPLEFT")
	rig.barTop:SetPoint("TOPRIGHT")
	rig.barBottom = edge:CreateTexture(nil, "BORDER")
	rig.barBottom:SetPoint("BOTTOMLEFT")
	rig.barBottom:SetPoint("BOTTOMRIGHT")
	rig.bars = { rig.barTop, rig.barBottom }
	-- (Clear till the letterbox is on: they were set clear every frame before.)
	rig.barTop:SetAlpha(0)
	rig.barBottom:SetAlpha(0)
	-- (Each bar's soft inner edge, Letterbox's Feather: a gradient from the
	-- bar's color, its strength in its colors, rule forever.texture.gradient-keeps-alpha.)
	rig.featherTop = edge:CreateTexture(nil, "BORDER", nil, 1)
	rig.featherTop:SetPoint("TOPLEFT", rig.barTop, "BOTTOMLEFT")
	rig.featherTop:SetPoint("TOPRIGHT", rig.barTop, "BOTTOMRIGHT")
	rig.featherTop:Hide()
	rig.featherBottom = edge:CreateTexture(nil, "BORDER", nil, 1)
	rig.featherBottom:SetPoint("BOTTOMLEFT", rig.barBottom, "TOPLEFT")
	rig.featherBottom:SetPoint("BOTTOMRIGHT", rig.barBottom, "TOPRIGHT")
	rig.featherBottom:Hide()
	-- The click: its line (beams of Lines, made the first time one's drawn,
	-- ClickBeam) from where you clicked to you, and a ring at the click, on a
	-- layer over the whole screen (or the stage).
	local clickLayer = CreateFrame("Frame", spec.live and "CinematicRangeClick" or nil, spec.edge)
	clickLayer:SetAllPoints(spec.edge)
	if spec.live then
		clickLayer:SetFrameStrata("BACKGROUND")
		clickLayer:SetFrameLevel(2)
		if ns.AddOverlay then ns.AddOverlay(clickLayer) end
	end
	clickLayer:EnableMouse(false)
	rig.clickLayer = clickLayer
	rig.clickRing = Pair(clickLayer:CreateTexture(nil, "OVERLAY"))
	rig.clickRing:SetTexture(RING.bold)
	rig.clickRing:SetAlpha(0)
	return rig
end

-- The plate holder placed on the bar (only on it: anything hung on a plate
-- may only depend on that plate, rule forever.plate.line-end-not-ours).
-- bar: the plate's bar (or the preview's); box: its level box when shown
-- (Forever's sits right of the bar, 35x21 round a 16 tall bar), the holder
-- then reaching round it too: its right side on the box, its top lifted by
-- half the box's extra height. Anchors and sizes only: a plate's positions
-- can't be read (GetLeft/GetRight error, rule forever.plate.getpoint-restricted);
-- sizes can (rule forever.plate.health-fill-look). Read once per hang. Assumes
-- the box right of the bar (the game's place): moved left by the Layout tab,
-- the holder can't tell, positions unreadable.
local function Taller(bar, box, plate)
	local bh, xh = bar:GetHeight() * bar:GetEffectiveScale(), box:GetHeight() * box:GetEffectiveScale()
	local s = plate:GetEffectiveScale()
	if issecretvalue and (issecretvalue(bh) or issecretvalue(xh) or issecretvalue(s)) then return 0 end
	return s > 0 and math.max(0, (xh - bh) / 2 / s) or 0
end
-- mid: what the beacon is centered over (the plate's HealthBarsContainer, or
-- the bar): the game keeps that over the unit, level box or not (the box is
-- added past the bar's right end, Camelot's NamePlateLevelFrame.xml). On the
-- holder's middle the beacon sat half the box's width right of the mob, the
-- user 2026-12-12. Not the bar itself on a plate: the Classic style draws it
-- off its container's middle.
local function PlacePlate(rig, bar, box, mid)
	local plate = rig.plate
	rig.mid, rig.bar = mid or bar, bar
	local right, lift = bar, 0
	if box then
		right = box
		local ok, up = pcall(Taller, bar, box, plate)
		lift = ok and up or 0
	end
	rig.plateRight, rig.plateLift = right, lift -- (for the tests)
	-- (The bar's height, read once per hang (a size can be read, rule
	-- forever.plate.health-fill-look; a secret or an error: a plate's usual
	-- 12): the arrows and beacon are sized by it.)
	local okH, bh = pcall(bar.GetHeight, bar)
	rig.barH = (okH and type(bh) == "number" and not (issecretvalue and issecretvalue(bh)) and bh > 0) and bh or 12
	plate:ClearAllPoints()
	plate:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, lift)
	plate:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, 0)
	for i = 1, 4 do rig.corners[i]:ClearAllPoints() end
end

-- A ripple's rings, one after the other: each spreads fast, then slows to
-- its Size as it fades, the last done as the Length is. (The art lies flat
-- already, its ring 0.8 of its width, the rest its glow.)
local DrawRipple
do
-- (from: the share of its Size a ring starts at, round your feet; lag: each
-- ring's start after the one before, a share of one ring's time.)
local WAVE = { thin = Art("wave_thin"), normal = Art("wave_normal"), bold = Art("wave_bold") }
local RIPPLE = { from = 0.35, lag = 0.25, art = 0.8, flat = 0.36 }
function DrawRipple(rings, left, length, id, alpha, r, g, b)
	local count = Num(id, "Rings", 1, 3)
	local line = WAVE[S(id, "Line")] or WAVE.normal
	local full, opacity = Num(id, "Size", 20) / RIPPLE.art, alpha * Num(id, "Alpha", 0, 1)
	-- (gone: how far into the ripple, in one ring's time.)
	local gone = (1 - left / length) * (1 + (count - 1) * RIPPLE.lag)
	for i = 1, #rings do
		local t = rings[i]
		local p = gone - (i - 1) * RIPPLE.lag
		if i <= count and left > 0 and p >= 0 and p < 1 then
			if t.waveLine ~= line then -- (set only as its Line changes, not each frame)
				t.waveLine = line
				t:SetTexture(line)
			end
			local w = full * (1 - (1 - RIPPLE.from) * (1 - p) * (1 - p))
			t:SetSize(w, w * RIPPLE.flat)
			t:SetVertexColor(r, g, b)
			-- (In over its first 8%: it popped in at full, Range Vision lab 2026-12-11.)
			t:SetAlpha(math.min(1, p / 0.08) * (1 - p) * opacity)
		else
			t:SetAlpha(0)
		end
	end
end
end

-- Plays group while on, stops it (back where it started) when not.
local function Run(group, on)
	if on then
		if not group:IsPlaying() then group:Play() end
	elseif group:IsPlaying() then
		group:Stop()
	end
end
-- A look's alpha (the plate's, March's, Halo's): full while out of range;
-- as you come in, what's left of the flash (flashes) and of its fade back.
-- (Out of range: up with its steps' easing over its Fade, never at once. It
-- popped in, 0 to full in one frame, each time you left range: Range Vision
-- lab, scene leave, 2026-12-11.)
-- (A plate look's arrival flash: its own row's, live; a preview has the one.)
function COPY.FlashOf(st, id)
	local of = st.flashOf
	if of then return of[PLACE_OF_STYLE[id]] or 0 end
	return st.flash
end
local function LookAlpha(st, id, outNow, flashes)
	local k = K(st, id)
	local flash = id == "Halo" and st.flashYou or COPY.FlashOf(st, id)
	-- (What's left of the arrival's flash stays under it either way: out again
	-- right after coming in, it dropped from the flash's to the steps' in one
	-- frame, the lab's scene edge.)
	local left = flashes and math.max(0, flash / math.max(0.01, st.flashLen)) or 0
	local a = outNow and math.max(math.min(1, k), left) or left
	if not outNow and k > 0.01 then a = math.max(a, math.min(1, k)) end
	return a, k
end
-- March's and Halo's code, one table (this file's function is at Lua 5.1's
-- 200 locals: each of these its own local passed it).
local YouArt = {}
-- The arrival flash's swell (0 to 1): 0 as you come in, its most a quarter
-- of the way through, 0 again at its end. (Was 1 at once and down from
-- there: the arrows and the halo grew a quarter in one frame, Range Vision
-- lab 2026-12-11.)
function YouArt.Swell(flash, len)
	if flash <= 0 then return 0 end
	return math.sin(math.pi * math.sqrt(Clamp01(1 - flash / math.max(0.01, len))))
end
-- Steps eased (k) as a place: each step's move smoothed at both ends, not
-- started and stopped at full speed (the arrows' and brackets' gap).
function YouArt.Eased(k)
	local whole = math.floor(k)
	return whole + Smooth(k - whole)
end
-- The game's art on t: its sheet, its coords (turned a quarter left for art
-- that points right, up = true: the 8-number SetTexCoord), its blend.
function YouArt.Paint(t, art)
	t:SetTexture(art.sheet)
	t.artGray = art.gray == true
	if art.up then
		t:SetTexCoord(art.r, art.t, art.l, art.t, art.r, art.b, art.l, art.b)
	else
		t:SetTexCoord(art.l, art.r, art.t, art.b)
	end
	t:SetBlendMode(art.blend or "BLEND")
end

-- (The looks drawn on you and on plates, to HideReticle, DrawYou,
-- StopMotions and DrawPlate. In a do block, their helpers out of the
-- module's function: it's at Lua's 200 locals. Tools/local-room.py.)
local HideReticle, DrawYou, StopMotions, DrawPlate
do
-- March: the game's arrows going up ahead of you, one going per step that
-- reaches (as the trail's pips), and a wave running forward through them
-- while out of range: each arrow pokes ahead a little, the nearest first.
-- (Each arrow's own animation group, the same length, its start later by
-- its place: started together, they stay in step.)
-- (px: its longest side at Size 100%; up: how far each pokes ahead; s: the
-- poke, the way back, each one's lag behind the one before, the rest.)
local MARCH = { px = 30, up = 5, go = 0.16, back = 0.26, lag = 0.12, rest = 0.7 }
function YouArt.MarchMotion(t, i)
	if t.march then return t.march end
	local group = t:CreateAnimationGroup()
	group:SetLooping("REPEAT")
	local go = group:CreateAnimation("Translation")
	go:SetOffset(0, MARCH.up)
	go:SetDuration(MARCH.go)
	go:SetOrder(1)
	go:SetSmoothing("OUT")
	go:SetStartDelay((i - 1) * MARCH.lag)
	local back = group:CreateAnimation("Translation")
	back:SetOffset(0, -MARCH.up)
	back:SetDuration(MARCH.back)
	back:SetOrder(2)
	back:SetSmoothing("IN_OUT")
	back:SetEndDelay(MARCH.rest + (4 - i) * MARCH.lag)
	t.march = group
	return group
end
function YouArt.March(rig, st, alpha, r, g, b, on)
	local arrows = rig.march
	if not on then
		for _, t in ipairs(arrows) do
			t:SetAlpha(0)
			if t.march then Run(t.march, false) end
		end
		if st then ns.RangeArrive.March(rig, st, false) end
		return
	end
	local tint = S("March", "Tint")
	local art = GameArt(tostring(S("March", "Art") or "tutorial")) or GameArt("tutorial")
	if art and tint and art.white then art = GameArt(art.white) or art end
	if art and rig.marchArt ~= art then -- (only when it changes)
		for _, t in ipairs(arrows) do YouArt.Paint(t, art) end
		rig.marchArt = art
	end
	local k = K(st, "March")
	local size = MARCH.px * Num("March", "Size", 0.3, 3)
	local w, h = size, size
	if art and art.w > 0 and art.h > 0 then
		local aw, ah = art.w, art.h
		if art.up then aw, ah = ah, aw end
		local s = size / math.max(aw, ah)
		w, h = aw * s, ah * s
	end
	local spacing, rise, most = Num("March", "Spacing", 4, 60), Num("March", "Rise", -80, 160), Num("March", "Most", 1, 4)
	local cr, cg, cb = 1, 1, 1
	if tint then cr, cg, cb = LookColor("March", r, g, b) end
	local opacity = Num("March", "Alpha", 0, 1)
	local arrive = (st.m.March or 0) > 0
	local moving = art and alpha > 0 and k > 0.01 and not arrive and S("March", "Motion") and true or false
	for i, t in ipairs(arrows) do
		-- (Arrow i shows while more than i-1 steps are left: the far ones go first.)
		local a = art and i <= most and Clamp01(k - (i - 1)) or 0
		if a > 0 then
			t:ClearAllPoints()
			t:SetSize(w, h)
			t:SetPoint("CENTER", rig.you, "CENTER", 0, rise + (i - 1) * spacing)
		end
		ns.RangeArrive.ToneArt(t, st, "March", tint, cr, cg, cb)
		t:SetAlpha(a * alpha * opacity * (1 - (i - 1) * 0.15))
		Run(YouArt.MarchMotion(t, i), moving)
	end
	ns.RangeArrive.March(rig, st, true, alpha, art, cr, cg, cb, w, h)
end

-- Halo: a ring flat on the ground at your feet (squashed to read as lying
-- there), wider a step further out, a flash bigger as you come in. Its
-- motion as its art suits: the ring pulses, or an echo ripples out of it.
-- (An animation group's turn would spin the squashed picture on the screen,
-- not the ring on the ground: it turns the texture's corners. So Spin turns
-- the art inside its box instead, its coords round its middle each frame,
-- the box still squashed; a round mask the box's size hides its corners,
-- where the turned coords reach past the art into the sheet's next one.
-- Only the rings uneven round (art.spins): an even one's turn can't be seen.
-- Turning, the spinner doesn't pulse.)
local HALO = { px = 110, flat = 0.4, turn = 2 * math.pi * 0.4 } -- (its width at Size 100%; its height's share of it; radians a second)
local HALO_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask" -- (a round mask every client has: QuestItemButton.lua)
-- The ring's art turned by angle (radians) inside its box: each corner's
-- coords round the art's middle (UL, LL, UR, LR).
function YouArt.Turn(t, art, angle)
	local c, s = math.cos(angle), math.sin(angle)
	local cu, cv, hu, hv = (art.l + art.r) / 2, (art.t + art.b) / 2, (art.r - art.l) / 2, (art.b - art.t) / 2
	t:SetTexCoord(cu + (-c + s) * hu, cv + (-s - c) * hv, cu + (-c - s) * hu, cv + (-s + c) * hv,
		cu + (c + s) * hu, cv + (s - c) * hv, cu + (c - s) * hu, cv + (s + c) * hv)
end
function YouArt.Spin(rig, on)
	local frame, ring = rig.haloSpin, rig.haloRing
	if on == (rig.haloSpinning == true) then return end
	rig.haloSpinning = on
	if on then
		if not rig.haloMask and rig.halo.CreateMaskTexture then
			rig.haloMask = rig.halo:CreateMaskTexture()
			rig.haloMask:SetTexture(HALO_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		end
		if rig.haloMask then
			rig.haloMask:ClearAllPoints()
			rig.haloMask:SetAllPoints(ring)
			ring:AddMaskTexture(rig.haloMask)
		end
		rig.haloAngle = rig.haloAngle or 0
		rig.haloTurn = rig.haloTurn or function(_, elapsed) -- (made once a rig: no garbage each start)
			local art = rig.haloArt
			if not art then return end
			rig.haloAngle = (rig.haloAngle + elapsed * HALO.turn) % (2 * math.pi)
			YouArt.Turn(ring, art, -rig.haloAngle) -- (clockwise, seen from above)
		end
		ns.SetOnUpdate(frame, rig.haloTurn)
	else
		ns.SetOnUpdate(frame, nil)
		if rig.haloMask then ring:RemoveMaskTexture(rig.haloMask) end
		if rig.haloArt then YouArt.Paint(ring, rig.haloArt) end
	end
end
-- A loop out and back: two moves in turn, the second undoing the first (each
-- starts where the last one ended, so a Scale's way back is 1/x), then again.
-- Not the game's BOUNCE looping: it jumps for a frame as it turns, at the
-- widest (PlateParts' BOB_TIME, seen in a capture; the user 2026-12-12 of the
-- Beacon's circle: "glitches out a bit as it gets to the largest size"). The
-- game's own proc glow pulses this way (SpellActivationOverlay.xml).
-- back: the way back's smoothing, the way out's mirrored (IN's is OUT).
function YouArt.OutAndBack(group, kind, x, y, seconds, out, back, origin)
	group:SetLooping("REPEAT")
	for order = 1, 2 do
		local move = group:CreateAnimation(kind)
		if kind == "Scale" then
			move:SetScale(order == 1 and x or 1 / x, order == 1 and y or 1 / y)
			move:SetOrigin(origin, 0, 0)
		else
			move:SetOffset(order == 1 and x or -x, order == 1 and y or -y)
		end
		move:SetDuration(seconds)
		move:SetSmoothing(order == 1 and out or back)
		move:SetOrder(order)
	end
end
function YouArt.HaloMotion(t, kind)
	t.motions = t.motions or {}
	local group = t.motions[kind]
	if group then return group end
	group = t:CreateAnimationGroup()
	if kind == "echo" then
		-- (In on the ring first, then out from it: it popped in at full each
		-- time round, Range Vision lab 2026-12-11.)
		group:SetLooping("REPEAT")
		local show = group:CreateAnimation("Alpha")
		show:SetFromAlpha(0)
		show:SetToAlpha(0.8)
		show:SetDuration(0.12)
		show:SetOrder(1)
		local grow = group:CreateAnimation("Scale")
		if grow.SetScaleTo then grow:SetScaleTo(1.7, 1.7) else grow:SetScale(1.7, 1.7) end
		grow:SetDuration(1.0)
		grow:SetSmoothing("OUT")
		grow:SetOrigin("CENTER", 0, 0)
		grow:SetOrder(2)
		local fade = group:CreateAnimation("Alpha")
		fade:SetFromAlpha(0.8)
		fade:SetToAlpha(0)
		fade:SetDuration(1.0)
		fade:SetSmoothing("OUT")
		fade:SetEndDelay(0.35)
		fade:SetOrder(2)
	else -- pulse
		YouArt.OutAndBack(group, "Scale", 1.12, 1.12, 0.6, "IN_OUT", "IN_OUT", "CENTER")
	end
	t.motions[kind] = group
	return group
end
function YouArt.StopHalo(rig)
	for _, t in ipairs({ rig.haloRing, rig.haloEcho }) do
		for _, group in pairs(t.motions or NONE) do Run(group, false) end
	end
	rig.haloEcho:Hide()
	YouArt.Spin(rig, false)
end
function YouArt.Halo(rig, st, alpha, r, g, b, outNow, on)
	local ring, echo = rig.haloRing, rig.haloEcho
	if not on then
		rig.halo:SetAlpha(0)
		YouArt.StopHalo(rig)
		if st then ns.RangeArrive.Halo(rig, st, false) end
		return
	end
	local art = GameArt(tostring(S("Halo", "Art") or "select")) or GameArt("select")
	local a, k = LookAlpha(st, "Halo", outNow, S("Halo", "Flash"))
	if not art then a = 0 end
	if art and rig.haloArt ~= art then
		YouArt.StopHalo(rig)
		YouArt.Paint(ring, art)
		YouArt.Paint(echo, art)
		rig.haloArt = art
	end
	local flash = YouArt.Swell(st.flashYou, st.flashLen) -- (out again mid-swell: it runs out, no drop)
	local w = (HALO.px * Num("Halo", "Size", 0.3, 3) + k * Num("Halo", "Grow", 0, 40)) * (1 + 0.25 * flash)
	local rise = Num("Halo", "Rise", -80, 80)
	local cr, cg, cb = 1, 1, 1
	-- (Gray art, the spell circle's: always in a color.)
	local tint = S("Halo", "Tint") or (art and art.gray) or false
	if tint then cr, cg, cb = LookColor("Halo", r, g, b) end
	if art then w, a = ns.RangeArrive.Halo(rig, st, true, w, a, alpha * Num("Halo", "Alpha", 0, 1), rise, cr, cg, cb) end
	w = w * (art and art.share or 1)
	for i = 1, 2 do
		local t = i == 1 and ring or echo
		t:ClearAllPoints()
		t:SetSize(w, w * HALO.flat)
		t:SetPoint("CENTER", rig.halo, "CENTER", 0, rise)
		ns.RangeArrive.ToneArt(t, st, "Halo", tint, cr, cg, cb)
	end
	rig.halo:SetAlpha(a * alpha * Num("Halo", "Alpha", 0, 1))
	-- (Its motion plays on while it fades as you come in, stopped once it's
	-- gone: stopped at once it snapped back, Range Vision lab 2026-12-11.)
	local out = art and a > 0 and alpha > 0 and true or false
	local moving = out and S("Halo", "Motion") and true or false
	local spinning = out and art.spins and S("Halo", "Spin") and true or false
	YouArt.Spin(rig, spinning)
	if art and art.motion == "echo" then
		echo:SetShown(moving)
		Run(YouArt.HaloMotion(echo, "echo"), moving)
	elseif art then
		Run(YouArt.HaloMotion(ring, "pulse"), moving and not spinning)
	end
end

-- Under you. want(name): whether that look draws. (Each part drawn only
-- while its look is on, and once more as it goes off, to clear it:
-- rig.<part>Lit. Before, every part was set every frame, on or not.)
local function DrawTrail(rig, st, trail, alpha, r, g, b)
	local shape = TrailShape()
	local k = K(st, "Trail")
	local tr, tg, tb = LookColor("Trail", r, g, b)
	local size, spacing, rise = Num("Trail", "Size", 0.3, 3), Num("Trail", "Spacing", 4), Num("Trail", "Rise", 0)
	local most = Num("Trail", "Most", 1, 4)
	local opacity = Num("Trail", "Alpha", 0, 1)
	for i, t in ipairs(rig.pips) do
		-- (Pip i shows while more than i-1 steps are left: the far ones first go.)
		local a = trail and i <= most and math.max(0, math.min(1, k - (i - 1))) or 0
		if a > 0 then
			t:ClearAllPoints()
			if shape == "chevrons" then
				t:SetTexture(TEX_CHEVRON)
				t:SetTexCoord(0, 1, 1, 0) -- (pointing up, ahead: the mark's points down at you, run q8eba)
				t:SetSize(36 * size, 36 * size)
				t:SetPoint("CENTER", rig.you, "CENTER", 0, rise + (i - 1) * spacing)
			else
				t:SetTexture(TEX_DOT)
				t:SetTexCoord(0, 1, 0, 1)
				local dot = (10 - (i - 1) * 1.5) * DOT * size
				t:SetSize(dot, dot)
				t:SetPoint("CENTER", rig.you, "CENTER", 0, rise + (i - 1) * spacing)
			end
			t:SetVertexColor(tr, tg, tb)
		end
		t:SetAlpha(a * alpha * opacity * (1 - (i - 1) * 0.12))
	end
	ns.RangeArrive.Trail(rig, st, trail, shape, alpha, tr, tg, tb)
end
-- The reticle (Media/make_range_art.py's reticlehook and reticlerow art): a
-- top row of two hooks round a dot, and its rows under it, all up while out
-- of range. Into range they go bottom up: each row falls a few px as it
-- fades, speeding up as it goes, squashed a little (its Fade: the fall's
-- time; the eased row count, WantOf, does the one-at-a-time, as the trail's
-- pips). Back out: top down, rising back in. Into range: after the last row's
-- fall, the hooks close on the dot with a small overshoot and a glint, a
-- short hold, then it fades (Arrive). Its target lost: all of it fades at
-- once (st.shownK).
local RET_WEIGHTS = { thin = true, normal = true, bold = true }
local RET_HOOK, RET_DOT, RET_ROWS = {}, {}, {}
for weight in pairs(RET_WEIGHTS) do
	RET_HOOK[weight], RET_DOT[weight], RET_ROWS[weight] = Art("reticlehook_" .. weight), Art("reticledot_" .. weight), {}
	for i = 1, 4 do RET_ROWS[weight][i] = Art("reticlerow" .. i .. "_" .. weight) end
end
local RET_FALL, RET_LOCK = 9, 4 -- (px at Size 100%: how far a row falls; how far the hooks close in)
function HideReticle(rig)
	rig.retHooks[1]:SetAlpha(0)
	rig.retHooks[2]:SetAlpha(0)
	rig.retDot:SetAlpha(0)
	for i = 1, 4 do rig.retRows[i]:SetAlpha(0) end
	rig.retGlint:SetAlpha(0)
end
local function DrawReticle(rig, st, alpha, r, g, b)
	local hooks, dot, rows, glint, you = rig.retHooks, rig.retDot, rig.retRows, rig.retGlint, rig.you
	local line = S("Reticle", "Line")
	if not RET_WEIGHTS[line] then line = "normal" end
	if rig.retLine ~= line then -- (set only as its Line changes, not each frame)
		rig.retLine = line
		hooks[1]:SetTexture(RET_HOOK[line])
		hooks[1]:SetTexCoord(0, 1, 0, 1)
		hooks[2]:SetTexture(RET_HOOK[line])
		hooks[2]:SetTexCoord(1, 0, 0, 1) -- (the right one: the left flipped)
		dot:SetTexture(RET_DOT[line])
		for i = 1, 4 do rows[i]:SetTexture(RET_ROWS[line][i]) end
	end
	local size = Num("Reticle", "Size", 0.3, 3)
	local spacing, rise, most = Num("Reticle", "Spacing", 4, 40), Num("Reticle", "Rise", -80, 160), Num("Reticle", "Most", 1, 4)
	local whole = alpha * Num("Reticle", "Alpha", 0, 1) * (st.shownK or 1)
	r, g, b = LookColor("Reticle", r, g, b)
	-- (Its top row in the In range color as it shuts; its rows, falling, still in its own.)
	local cr, cg, cb = ns.RangeArrive.Tone(st, "Reticle", r, g, b)
	local k = K(st, "Reticle")
	-- (The top row, the hooks and the glint: where ReticleStep has moved them.)
	local top, lock, glow = Smooth(Clamp01(st.retTop)), st.retLock, st.retGlow
	local hw, hh = 64 * size, 16 * size
	local shift = RET_LOCK * size * lock
	-- (The hook's line sits 4/32 above its art's middle.)
	local hookY = rise - hh / 8
	for i = 1, 2 do
		local t = hooks[i]
		t:SetSize(hw, hh)
		if i == 1 then
			t:SetPoint("RIGHT", you, "CENTER", shift, hookY)
		else
			t:SetPoint("LEFT", you, "CENTER", -shift, hookY)
		end
		t:SetVertexColor(cr, cg, cb)
		t:SetAlpha(top * whole)
	end
	-- (Its own art at the rows' scale, 32 px shown at 16: run q2244's shots,
	-- the mark's dot at 22 px read as a spiky speck.)
	local d = 16 * size * (1 + 0.25 * glow)
	dot:SetSize(d, d)
	dot:SetPoint("CENTER", you, "CENTER", 0, rise)
	dot:SetVertexColor(cr, cg, cb)
	dot:SetAlpha(top * whole)
	-- (The glint: small and in the look's color, a spark on the dot. At 60 px,
	-- 85% and near white it swamped the reticle, run q2244's lock shot.)
	if glow > 0 then
		glint:SetSize(30 * size, 30 * size)
		glint:SetPoint("CENTER", you, "CENTER", 0, rise)
		glint:SetVertexColor(0.3 + cr * 0.7, 0.3 + cg * 0.7, 0.3 + cb * 0.7)
	end
	glint:SetAlpha(glow * 0.6 * whole)
	-- The rows: row i there while more than i-1 steps are left.
	for i = 1, 4 do
		local t = rows[i]
		local p = i <= most and Clamp01(k - (i - 1)) or 0
		if p > 0 then
			local gone = 1 - p
			t:SetSize(128 * size * (1 + 0.04 * gone), hh * (1 - 0.3 * gone))
			t:SetPoint("CENTER", you, "CENTER", 0, rise - i * spacing * size - RET_FALL * size * gone * gone)
			t:SetVertexColor(r, g, b)
		end
		t:SetAlpha(Smooth(p) * whole)
	end
	ns.RangeArrive.Reticle(rig, st, true, whole, st.lockAt, r, g, b)
end
function DrawYou(rig, st, want, alpha, r, g, b)
	-- (alpha: a number, or one per look: each look by its own row's Show in.)
	local per = COPY.Per
	local trail = want("rangeLookTrail")
	if trail or rig.trailLit then
		rig.trailLit = trail
		DrawTrail(rig, st, trail, per(alpha, "Trail"), r, g, b)
	end
	local reticle = want("rangeLookReticle")
	if reticle then
		rig.retLit = true
		DrawReticle(rig, st, per(alpha, "Reticle"), r, g, b)
	elseif rig.retLit then
		rig.retLit = false
		HideReticle(rig)
		ns.RangeArrive.Reticle(rig, st, false)
	end
	local cone = want("rangeLookCone")
	if cone or rig.coneLit then
		rig.coneLit = cone
		local cr, cg, cb = LookColor("Cone", r, g, b)
		ns.RangeArrive.Cone(rig, st, cone, per(alpha, "Cone"), cr, cg, cb)
	end
	local march = want("rangeLookMarch")
	if march or rig.marchLit then
		rig.marchLit = march
		YouArt.March(rig, st, per(alpha, "March"), r, g, b, march)
	end
	local halo = want("rangeLookHalo")
	if halo or rig.haloLit then
		rig.haloLit = halo
		YouArt.Halo(rig, st, per(alpha, "Halo"), r, g, b, TargetOf(st, "Halo") > 0, halo)
	end
	local ripple = want("rangeLookRippleYou")
	if ripple or rig.rippleInLit then
		rig.rippleInLit = ripple
		local rr, rg, rb = LookColor("RippleYou", r, g, b)
		ns.RangeArrive.Ripple(rig, st, ripple, per(alpha, "RippleYou"), rr, rg, rb)
	end
	if st.rippleYou > 0 and ripple then
		local rr, rg, rb = LookColor("RippleYou", r, g, b)
		DrawRipple(rig.ringYou, st.rippleYou, st.rippleYouLen, "RippleYou", per(alpha, "RippleYou"), rr, rg, rb)
		rig.ringYouLit = true
	elseif rig.ringYouLit then
		rig.ringYouLit = false
		for _, t in ipairs(rig.ringYou) do t:SetAlpha(0) end
	end
end
-- (March and Halo gone at once, their motions stopped: the looks cleared.)
function YouArt.Hide(rig)
	YouArt.March(rig, nil, 0, 1, 1, 1, false)
	YouArt.Halo(rig, nil, 0, 1, 1, 1, false, false)
	ns.RangeArrive.Hide(rig)
	rig.marchLit, rig.haloLit, rig.coneLit = false, false, false
end

-- (Each corner: its spot (point, x and y signs). Its coords: the art's own,
-- flipped from the corner the art is (TOPLEFT's, for ours) to this one.)
local CORNER_SPOTS = {
	{ "TOPLEFT", -1, 1 }, { "TOPRIGHT", 1, 1 }, { "BOTTOMLEFT", -1, -1 }, { "BOTTOMRIGHT", 1, -1 },
}
-- Coords of art (l, r, t, b; its own corner srcX "L"/"R", srcY "T"/"B") as
-- the corner or end at x and y signs: mirrored left-right and up-down to it.
local function Flipped(l, r, t, b, srcRight, srcBottom, sx, sy)
	if (sx > 0) ~= srcRight then l, r = r, l end
	if sy and (sy < 0) ~= srcBottom then t, b = b, t end
	return l, r, t, b
end
-- Brackets' art now: ours (by Thick) or the game's (its entry), and whether
-- it's drawn in its own colors.
local function BracketArt()
	local game = GameArt(tostring(S("Brackets", "Art") or "ours"))
	if game then return game, game.own end
	local thick = Num("Brackets", "Thick", 1)
	-- (Thickness picks our art's line: 1-2 thin, 3-4 normal, 5-6 bold.)
	return thick <= 2 and CORNER.thin or thick <= 4 and CORNER.normal or CORNER.bold, false
end
local function PlaceCorners(rig, gap)
	local L = Num("Brackets", "Corner", 4)
	local art = BracketArt()
	local game = type(art) == "table"
	for i, spot in ipairs(CORNER_SPOTS) do
		local point, sx, sy = spot[1], spot[2], spot[3]
		local x, y = sx * (6 + gap), sy * (4 + gap * 0.6)
		local t = rig.corners[i]
		if rig.cornerArt ~= art then -- (only when it changes: this runs every frame the brackets move)
			if game then
				t:SetTexture(art.sheet) -- (no rim: ns.RangeArtPair leaves it empty for a path not ours)
				t:SetTexCoord(Flipped(art.l, art.r, art.t, art.b, art.src:find("R") ~= nil, art.src:find("B") ~= nil, sx, sy))
			else
				t:SetTexture(art)
				t:SetTexCoord(Flipped(0, 1, 0, 1, false, false, sx, sy))
			end
		end
		t:ClearAllPoints()
		t:SetSize(L * (game and art.share or 1), L * (game and art.share or 1))
		t:SetPoint(point, rig.plate, point, x, y)
	end
	rig.cornerArt = art
end

-- The arrows' and beacon's motions: animation groups on their textures,
-- looping on their own (no code of ours runs per frame for them: the looks
-- rest between changes, as before). Made the first time each is wanted.
local NUDGE_PX, NUDGE_IN, NUDGE_REST = 7, 0.14, 0.75 -- (7 since 2026-12-25, "they wind up": it was 4)
local function EndNudge(t, sign)
	if t.nudge then return t.nudge end
	local group = t:CreateAnimationGroup()
	group:SetLooping("REPEAT")
	local go = group:CreateAnimation("Translation")
	go:SetOffset(sign * NUDGE_PX, 0)
	go:SetDuration(NUDGE_IN)
	go:SetOrder(1)
	go:SetSmoothing("OUT")
	local back = group:CreateAnimation("Translation")
	back:SetOffset(-sign * NUDGE_PX, 0)
	back:SetDuration(NUDGE_IN * 1.6)
	back:SetOrder(2)
	back:SetSmoothing("IN_OUT")
	back:SetEndDelay(NUDGE_REST)
	t.nudge = group
	return group
end
local function BeaconMotion(t, kind)
	t.motions = t.motions or {}
	local group = t.motions[kind]
	if group then return group end
	group = t:CreateAnimationGroup()
	if kind == "turn" then
		group:SetLooping("REPEAT")
		local turn = group:CreateAnimation("Rotation")
		turn:SetDegrees(-360)
		turn:SetDuration(4)
		turn:SetOrigin("CENTER", 0, 0)
	elseif kind == "spin" then
		-- (Turned on its upright: squeezed thin and back, as if it spun. As a
		-- turn shows it: slow at its widest, quick through its edge (IN out,
		-- back the same mirrored). It eased at both ends before and
		-- hung thin, the user 2026-12-11 "looks odd", Range Vision lab.)
		YouArt.OutAndBack(group, "Scale", 0.04, 1, 0.55, "IN", "OUT", "CENTER")
	elseif kind == "bob" then
		-- (Up from where it sits: down, it dipped into the name, Range Vision lab 2026-12-11.)
		YouArt.OutAndBack(group, "Translation", 0, 5, 0.45, "IN_OUT", "IN_OUT")
	else -- pulse
		-- (Grows up from its foot: from its middle it reached into the name.)
		YouArt.OutAndBack(group, "Scale", 1.25, 1.25, 0.5, "IN_OUT", "IN_OUT", "BOTTOM")
	end
	t.motions[kind] = group
	return group
end
ns.RangeLookMotion = BeaconMotion -- (the kit test and the offline check)
-- (Every motion stopped: the arrows and beacon off, or the plate let go.)
function StopMotions(rig)
	for _, t in ipairs(rig.ends) do
		if t.nudge then Run(t.nudge, false) end
	end
	for _, group in pairs(rig.beacon.motions or NONE) do Run(group, false) end
	ns.RangeArrive.Hide(rig, true)
end

-- Arrows: > bar <, a step closer for each spell that reaches, snapped against
-- the bar with a flash as you come in, a nudge toward it now and then.
local function DrawArrows(rig, st, alpha, r, g, b, outNow, on)
	local ends = rig.ends
	if not on then
		for _, t in ipairs(ends) do
			t:SetAlpha(0)
			if t.nudge then Run(t.nudge, false) end
		end
		return
	end
	local art = GameArt(tostring(S("Arrows", "Art") or "arrows")) or GameArt("arrows") or GameArt("pointers")
	local a, k = LookAlpha(st, "Arrows", outNow, S("Arrows", "Shut"))
	if not art then a = 0 end
	local tint = S("Arrows", "Tint")
	local cr, cg, cb = 1, 1, 1
	if tint then cr, cg, cb = LookColor("Arrows", r, g, b) end
	local h = (rig.barH or 12) + 16
	h = h * Num("Arrows", "Size", 0.3, 3) * (art and art.scale or 1)
	local w = art and h * art.w / math.max(1, art.h) or h
	-- (Snapping shut: a little bigger for the flash, swelling and back as it
	-- fades. Each step's move eased at both ends. The nudge plays on while
	-- they fade, stopped once gone: Range Vision lab 2026-12-11.)
	local grow = 1 + 0.25 * YouArt.Swell(COPY.FlashOf(st, "Arrows"), st.flashLen) -- (out again mid-swell: it runs out, no drop)
	-- (The swell grows outward, away from the bar: from its middle it reached
	-- 2 px into the bar and name, the lab's scene walk.)
	local out = 2 + YouArt.Eased(k) * Num("Arrows", "Gap", 0) + (grow - 1) * w * 0.5
	local nudge = a > 0 and alpha > 0 and (st.m.Arrows or 0) == 0 and S("Arrows", "Nudge") and true or false
	local plain = w
	rig.plateAlpha = alpha
	out, w, a = ns.RangeArrive.Arrows(rig, st, out, w, a, cr, cg, cb)
	grow = 1 + (grow - 1) * (1 - (st.m.Arrows or 0))
	h = h * (plain > 0 and w < plain and 1 + 0.23 * (1 - w / plain) or 1)
	-- (Past the plate's own icons there, crowd control on the right, marker, elite mark and buffs on the left: Rows, below.)
	local rows = rig.live and rig.rows or NONE
	for i, t in ipairs(ends) do
		local sx = i == 1 and -1 or 1
		if art and rig.endsArt ~= art then
			t:SetTexture(art.sheet)
			t:SetTexCoord(Flipped(art.l, art.r, art.t, art.b, art.src == "R", false, sx))
		end
		t:ClearAllPoints()
		t:SetSize(w * grow, h * grow)
		if i == 1 then
			-- (Refused by the game: the bar, as with no icons there.)
			if not (rows.left and pcall(t.SetPoint, t, "RIGHT", rows.left, "LEFT", rows.inLeft - out, 0)) then
				t:SetPoint("RIGHT", rig.plate, "LEFT", -out, 0)
			end
		elseif not (rows.right and pcall(t.SetPoint, t, "LEFT", rows.right, "RIGHT", out, 0)) then
			t:SetPoint("LEFT", rig.plate, "RIGHT", out, 0)
		end
		ns.RangeArrive.ToneArt(t, st, "Arrows", tint, cr, cg, cb)
		t:SetAlpha(a * alpha * Num("Arrows", "Alpha", 0, 1))
		Run(EndNudge(t, -sx), nudge)
	end
	rig.endsArt = art
end

-- Beacon: a mark over the plate while out of range, moving (its Motion);
-- as you come in it drops onto the plate and fades (Land).
local BEACON_PX = 40 -- (its longest side at Size 100%)
local function DrawBeacon(rig, st, alpha, r, g, b, outNow, on)
	local t = rig.beacon
	if not on then
		t:SetAlpha(0)
		for _, group in pairs(t.motions or NONE) do Run(group, false) end
		return
	end
	-- (Retail hasn't the ring's art: nothing showed there, run q1a6a. The arrow, on both.)
	local art = GameArt(tostring(S("Beacon", "Art") or "ring")) or GameArt("ring") or GameArt("arrow")
	local land = S("Beacon", "Land")
	local a = LookAlpha(st, "Beacon", outNow, land)
	if not art then a = 0 end
	if art and rig.beaconArt ~= art then
		t:SetTexture(art.sheet)
		t:SetTexCoord(art.l, art.r, art.t, art.b)
		for _, group in pairs(t.motions or NONE) do Run(group, false) end
	end
	rig.beaconArt = art
	local size = BEACON_PX * Num("Beacon", "Size", 0.3, 3)
	local w, h = size, size
	if art and art.w > 0 and art.h > 0 then
		local s = size / math.max(art.w, art.h)
		w, h = art.w * s, art.h * s
	end
	-- (Landing: from its Rise down onto the plate's top as the flash runs out,
	-- eased. It went a quarter of its height into the bar, over the plate,
	-- Range Vision lab 2026-12-11.)
	local rise = Num("Beacon", "Rise", -20, 80)
	if not outNow and land then rise = rise * Smooth(Clamp01(COPY.FlashOf(st, "Beacon") / math.max(0.01, st.flashLen))) end
	local cr, cg, cb = 1, 1, 1
	local tint = S("Beacon", "Tint")
	if tint then cr, cg, cb = LookColor("Beacon", r, g, b) end
	rig.plateAlpha = alpha
	if (st.m.Beacon or 0) > 0 then rise = Num("Beacon", "Rise", -20, 80) end
	rise, w, h, a = ns.RangeArrive.Beacon(rig, st, rise, w, h, a, tint and cr or 1, tint and cg or 0.82, tint and cb or 0.2)
	t:ClearAllPoints()
	t:SetSize(w, h)
	-- (Over the unit, not the holder's middle: PlacePlate's mid. The top still the holder's.)
	-- (And over the icons and the distance there, Visions/RangeMarks.lua, which clear your debuffs; with none, over the debuffs.)
	local marks = rig.live and ns.rangeMarksUp or 0
	if marks == 0 and rig.live and rig.rows then marks = rig.rows.over end
	t:SetPoint("BOTTOM", rig.mid, "TOP", rig.midX or 0, rise + (rig.beaconLift or 0) + (rig.plateLift or 0) + marks)
	ns.RangeArrive.ToneArt(t, st, "Beacon", tint, cr, cg, cb)
	t:SetAlpha(a * alpha * Num("Beacon", "Alpha", 0, 1))
	-- (Its motion plays on while it lands and fades, stopped once it's gone:
	-- stopped at once the ring turned back and the diamond sprang wide in one
	-- frame, Range Vision lab 2026-12-11.)
	if art and art.motion then
		Run(BeaconMotion(t, art.motion), a > 0 and alpha > 0 and S("Beacon", "Motion") and true or false)
	end
end

-- On the target's nameplate (the rig's holder already placed on it).
function DrawPlate(rig, st, want, alphaIn, r, g, b, outIn)
	-- (alphaIn, outIn: a number and a boolean for the previews, a table by look for the live plate.)
	local per = COPY.Per
	-- Brackets: wide apart far, a step in per spell that reaches; shut and
	-- gone in range (they flash as they close, if Shut is on).
	-- (Each part drawn while its look is on, and once as it goes off: rig.<part>Lit.)
	local brackets = want("rangeLookBrackets")
	if brackets or rig.bracketsLit then
		rig.bracketsLit = brackets
		local bracketA = 0
		local kb = K(st, "Brackets")
		if brackets then
			bracketA = LookAlpha(st, "Brackets", per(outIn, "Brackets"), S("Brackets", "Shut"))
			local gap = YouArt.Eased(kb) * Num("Brackets", "Gap", 0) -- (each step eased at both ends)
			rig.plateAlpha = per(alphaIn, "Brackets")
			gap, bracketA = ns.RangeArrive.Brackets(rig, st, gap, bracketA)
			PlaceCorners(rig, gap)
		end
		ns.RangeArrive.Drift(rig, brackets and bracketA > 0 and per(alphaIn, "Brackets") > 0 and (st.m.Brackets or 0) == 0
			and S("Brackets", "Motion") and true or false)
		local cr, cg, cb = LookColor("Brackets", r, g, b)
		local _, own = BracketArt()
		if own then cr, cg, cb = 1, 1, 1 else cr, cg, cb = ns.RangeArrive.Tone(st, "Brackets", cr, cg, cb) end
		for _, t in ipairs(rig.corners) do
			if own then ns.RangeArrive.ToneArt(t, st, "Brackets", false, 1, 1, 1) else t:SetVertexColor(cr, cg, cb) end
			t:SetAlpha(bracketA * per(alphaIn, "Brackets") * 0.95 * Num("Brackets", "Alpha", 0, 1))
		end
	end
	local arrows = want("rangeLookArrows")
	if arrows or rig.arrowsLit then
		rig.arrowsLit = arrows
		DrawArrows(rig, st, per(alphaIn, "Arrows"), r, g, b, per(outIn, "Arrows"), arrows)
	end
	local beacon = want("rangeLookBeacon")
	if beacon or rig.beaconLit then
		rig.beaconLit = beacon
		DrawBeacon(rig, st, per(alphaIn, "Beacon"), r, g, b, per(outIn, "Beacon"), beacon)
	end
	local claws = want("rangeLookClaws")
	if claws or rig.clawsLit then
		rig.clawsLit = claws
		local cr, cg, cb = LookColor("Claws", r, g, b)
		st.clawing = ns.RangeArrive.Claws(rig, st, claws, st.dt or 0, per(alphaIn, "Claws"), cr, cg, cb)
	end
end
end

-- (A texture given a gradient keeps its alpha at 1 on Forever: SetAlpha(0)
-- and SetAlpha(0.6) after SetGradient both read back 1.00 and the edges
-- stayed on screen, run qad1f; rule forever.texture.gradient-keeps-alpha.
-- So the strength goes into the gradient's own colors, and nothing shown
-- is hidden, never faded to 0.)
-- (Each texture's two colors made once and filled again, and nothing set
-- when the gradient is the one it has: a new pair of CreateColor tables a
-- side every frame, 12 KB a frame for the warm edge, offline 2026-12-02.)
local gradientOf = setmetatable({}, { __mode = "k" })
local function Gradient(t, vertical, r, g, b, a, fromStart)
	local was = gradientOf[t]
	if not was then
		was = {}
		gradientOf[t] = was
	elseif was.r == r and was.g == g and was.b == b and was.a == a and was.vertical == vertical
		and was.fromStart == fromStart then
		return
	end
	was.r, was.g, was.b, was.a, was.vertical, was.fromStart = r, g, b, a, vertical, fromStart
	local strong, none = was.strong, was.none
	if CreateColor then
		if strong and strong.SetRGBA then
			strong:SetRGBA(r, g, b, a)
			none:SetRGBA(r, g, b, 0)
		else
			strong, none = CreateColor(r, g, b, a), CreateColor(r, g, b, 0)
			was.strong, was.none = strong, none
		end
	end
	t:SetTexture(WHITE)
	if strong and t.SetGradient then
		-- (SetGradient(orientation, from, to): VERTICAL runs bottom to top,
		-- HORIZONTAL left to right.)
		if fromStart then
			t:SetGradient(vertical and "VERTICAL" or "HORIZONTAL", strong, none)
		else
			t:SetGradient(vertical and "VERTICAL" or "HORIZONTAL", none, strong)
		end
	elseif t.SetGradientAlpha then
		if fromStart then
			t:SetGradientAlpha(vertical and "VERTICAL" or "HORIZONTAL", r, g, b, a, r, g, b, 0)
		else
			t:SetGradientAlpha(vertical and "VERTICAL" or "HORIZONTAL", r, g, b, 0, r, g, b, a)
		end
	end
end
local function GradientShown(t, vertical, r, g, b, a, fromStart)
	if a <= 0.005 then
		t:Hide()
		return
	end
	Gradient(t, vertical, r, g, b, a, fromStart)
	t:Show()
end
-- A look's share of the way from in range to the farthest (its steps eased).
local function Share(st, id)
	local of = st.maxStepsOf
	local most = of and of[PLACE_OF_STYLE[id]] or st.maxSteps
	return most > 0 and math.min(1, K(st, id) / most) or 0
end

-- (Each part drawn while its look is on, and once as it goes off: rig.<part>Lit.)
local function DrawEdges(rig, st, want, alpha, r, g, b)
	local vignette, box = want("rangeLookVignette"), want("rangeLookLetterbox")
	if not (vignette or box) then
		if rig.edgeLit then
			rig.edgeLit = false
			rig.edge:Hide()
		end
		return
	end
	if not rig.edgeLit then
		rig.edgeLit = true
		rig.edge:Show()
	end
	local h = rig.height() or 768
	-- The vignette: in from the corners a little at one step, to its Reach
	-- at the farthest; its darkness up as the first step comes in, gone in
	-- range. (Its pieces' alpha in their vertex color, not a gradient: it
	-- fades on Forever, rule forever.texture.gradient-keeps-alpha.)
	if vignette or rig.vignetteLit then
		local a = 0
		local k = K(st, "Vignette")
		if vignette and k > 0.005 then
			a = math.min(1, k) * COPY.Per(alpha, "Vignette") * (ns.VignetteAlpha and ns.VignetteAlpha(Num("Vignette", "Strength", 0, 1))
				or Num("Vignette", "Strength", 0, 1)) * Num("Vignette", "Alpha", 0, 1)
		end
		rig.vignetteLit = a > 0
		-- (Own color on to start with, black; off, the mark's, as its tip says.)
		local vr, vg, vb = LookColor("Vignette", r, g, b)
		local reach = Num("Vignette", "Reach", 0.05, 0.6) * (0.35 + 0.65 * Share(st, "Vignette"))
		local w = rig.width and rig.width() or h * 16 / 9
		-- (Breathing while you're out, open past the edge as you come in: Visions/RangeArrive.lua.)
		local full = vignette and COPY.Per(alpha, "Vignette") * Num("Vignette", "Strength", 0, 1) * Num("Vignette", "Alpha", 0, 1) or 0
		reach, a = ns.RangeArrive.Vignette(rig, st, reach, a, full, w, h)
		if a > 0 then rig.vignetteLit = true end
		ns.SetVignette(rig.vignette, reach, a, vr, vg, vb, w, h)
		ns.RangeArrive.Breathe(rig, vignette and a > 0 and (st.m.Vignette or 0) == 0 and S("Vignette", "Motion") and true or false,
			reach, a, vr, vg, vb, w, h)
	end
	if box or rig.boxLit then
		rig.boxLit = box
		local bar = box and h * Num("Letterbox", "Height", 0) * K(st, "Letterbox") or 0
		-- (Own color off: the mark's, as its tip says; it drew black.)
		local lr, lg, lb = LookColor("Letterbox", r, g, b)
		-- (Its line of light, in the mark's color, and the bars snapping open: Visions/RangeArrive.lua.)
		bar = ns.RangeArrive.Letterbox(rig, st, box, bar, h * Num("Letterbox", "Height", 0),
			COPY.Per(alpha, "Letterbox") * Num("Letterbox", "Alpha", 0, 1), r, g, b)
		local barAlpha = bar > 0.5 and COPY.Per(alpha, "Letterbox") * Num("Letterbox", "Alpha", 0, 1) or 0
		-- (On the screen, from CineMode's own bars' inner edge while they're up:
		-- under them, the squeeze's start was hidden, the user 2026-12-05.
		-- Atmosphere/Letterbox.lua keeps what they cover and wakes us as they
		-- move. The preview's stage has none.)
		local coverTop, coverBottom = 0, 0
		local cover = rig.live and ns.letterboxCover
		if cover and ns.letterbox and ns.letterbox:IsShown() then coverTop, coverBottom = cover.top, cover.bottom end
		rig.boxCoverTop, rig.boxCoverBottom = coverTop, coverBottom
		local top, bottom = rig.barTop, rig.barBottom
		top:SetColorTexture(lr, lg, lb, 1)
		bottom:SetColorTexture(lr, lg, lb, 1)
		top:SetHeight(math.max(0.01, coverTop + bar))
		bottom:SetHeight(math.max(0.01, coverBottom + bar))
		top:SetAlpha(barAlpha)
		bottom:SetAlpha(barAlpha)
		-- Its feather: a soft edge inside each bar, as deep as Feather (no deeper
		-- than the bar's own height times two), strong at the bar, gone inward.
		local feather = barAlpha > 0 and math.min(Num("Letterbox", "Feather", 0), bar * 2) or 0
		if feather > 0.5 then
			rig.featherTop:SetHeight(feather)
			rig.featherBottom:SetHeight(feather)
			GradientShown(rig.featherTop, true, lr, lg, lb, barAlpha, false)
			GradientShown(rig.featherBottom, true, lr, lg, lb, barAlpha, true)
		else
			rig.featherTop:Hide()
			rig.featherBottom:Hide()
		end
	end
end

-- The click line: a quick beam from where you clicked (rig.click: { x, y }
-- in screen pixels, or { from = a frame } on a preview's stage; its age in
-- seconds) to you at one speed (Speed: seconds a screen height), its tail
-- after it, then gone. In range: its In range color; out: its color (or the
-- mark's).
-- While it flies, the far end follows your turning (Wind Guide's way,
-- Dev/WindGuide.lua's Target: a point's place across the screen from its
-- angle to the way you face, by the camera's field of view): the click's
-- angle worked out from where it was, then turned by how far you've turned
-- since. Walking, or swinging the camera alone, can't be followed.
local STREAK = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\RangeArt_streak"
local GLOW = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\RangeArt_lineglow"
local function Facing() -- (Wind Guide's: the way you face, nil when the game keeps it secret)
	local ok, facing = pcall(GetPlayerFacing)
	if not ok or type(facing) ~= "number" or (issecretvalue and issecretvalue(facing)) then return nil end
	return facing
end
local function HalfFov() return math.rad(math.min(120, math.max(30, tonumber(GetCVar("cameraFov")) or 90)) / 2) end
-- A point's angle to the way you face from its x across a screen width
-- wide (positive: left), and back (Wind Guide's Target, both ways).
local function TurnOfX(x, wide) return math.atan((wide / 2 - x) / (wide / 2) * math.tan(HalfFov())) end
local function XOfTurn(turn, wide)
	local half = HalfFov()
	turn = math.max(-half * 1.4, math.min(half * 1.4, turn))
	return wide / 2 - math.tan(turn) / math.tan(half) * wide / 2
end
local function ScreenOf(frame)
	local x, y = frame:GetCenter()
	if not x then return nil end
	local scale = frame:GetEffectiveScale()
	return x * scale, y * scale
end
-- Where a click lands: Under you's spot, or, over the shoulder with Frames
-- follow you off (no Cinematic layout), from there to where the camera has
-- you (ns.ShoulderYouFromSpot). Only while a click flies: numbers, no garbage.
function YouArt.Landing(rig)
	local x, y = ScreenOf(rig.you)
	if not (x and rig.live and ns.ShoulderYouFromSpot) then return x, y end
	local across, up = ns.ShoulderYouFromSpot()
	local scale = UIParent:GetEffectiveScale()
	return x + across * scale, y + up * scale
end
-- The beam shapes (the user 2026-12-04: the streak "looks really dinky",
-- "build all 3"): one continuous beam of Lines from its tail to its head, a
-- soft glow and a whiter core over it (our Beam art: white, soft across, even
-- along), in place of the 12 sprites. tracer: the beam, thicker toward its
-- glowing head. bolt: a bigger head, a turning flare on it, and a flash and
-- ring under you as it lands. lightning: DrawLightning, below.
-- Made the first time one is drawn; a client with no Lines: no line. (Streak
-- and Comet, the 12 sprites: gone 2026-12-05, the user: "i also only like
-- tracer bolt and lighting".)
local BEAM = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\RangeArt_beam"
local LIGHTNING_SEGS, BRANCH_SEGS = 8, 2 -- (the lightning's kinks; each of its two forks')
local BEAM_MOST = LIGHTNING_SEGS + 2 * BRANCH_SEGS
local BEAM_SEGS = { tracer = 6, bolt = 6, beam = 6, lightning = LIGHTNING_SEGS } -- (its pieces: the beam's taper, the lightning's kinks)
local HIT_FOR = 0.45 -- (seconds the landing shows, the bolt's and the lightning's)
local function ClickBeam(rig)
	if rig.clickBeams then return rig.clickBeams end
	local layer = rig.clickLayer
	if not layer.CreateLine then return nil end
	local function Tex(t, file)
		t:SetTexture(file)
		t:SetBlendMode("ADD")
		t:SetAlpha(0)
		return t
	end
	local beams = {}
	for i = 1, BEAM_MOST do
		beams[i] = { glow = Tex(layer:CreateLine(nil, "ARTWORK", nil, 1), BEAM),
			core = Tex(layer:CreateLine(nil, "ARTWORK", nil, 2), BEAM) }
	end
	rig.clickHead = Tex(layer:CreateTexture(nil, "ARTWORK", nil, 3), GLOW)
	rig.clickRays = { Tex(layer:CreateTexture(nil, "ARTWORK", nil, 4), STREAK),
		Tex(layer:CreateTexture(nil, "ARTWORK", nil, 4), STREAK) }
	rig.clickFlash = Tex(layer:CreateTexture(nil, "ARTWORK", nil, 3), GLOW)
	rig.clickHit = Pair(layer:CreateTexture(nil, "OVERLAY"))
	rig.clickHit:SetTexture(RING.wave)
	rig.clickHit:SetAlpha(0)
	-- (The lightning's path, kept between frames and filled again at each
	-- strike, no tables made then: each kink's offset across the way and its
	-- place along it; each fork's kink, start, angle, length and bend.)
	rig.clickJag, rig.clickAlong = {}, {}
	for i = 0, LIGHTNING_SEGS do rig.clickJag[i], rig.clickAlong[i] = 0, i / LIGHTNING_SEGS end
	rig.clickForks = { { at = 2, turn = 0, len = 0, bend = 0 }, { at = 4, turn = 0, len = 0, bend = 0 } }
	rig.clickBeams = beams
	return beams
end
local function HideBeam(rig)
	if not rig.beamLit then return end
	rig.beamLit = false
	for _, seg in ipairs(rig.clickBeams) do
		seg.glow:SetAlpha(0)
		seg.core:SetAlpha(0)
	end
	rig.clickHead:SetAlpha(0)
	rig.clickRays[1]:SetAlpha(0)
	rig.clickRays[2]:SetAlpha(0)
	rig.clickFlash:SetAlpha(0)
	rig.clickHit:SetAlpha(0)
	ns.RangeArrive.Stream(rig, false)
	ns.RangeArrive.Shatter(rig, 0)
end
-- One piece of a beam: its glow and its whiter core, a to b on the layer.
local function Segment(seg, layer, ax, ay, bx, by, thick, glowWide, glowA, coreA, cr, cg, cb, wr, wg, wb)
	local glow, core = seg.glow, seg.core
	glow:SetStartPoint("BOTTOMLEFT", layer, ax, ay)
	glow:SetEndPoint("BOTTOMLEFT", layer, bx, by)
	glow:SetThickness(thick * glowWide)
	glow:SetVertexColor(cr, cg, cb)
	glow:SetAlpha(glowA)
	core:SetStartPoint("BOTTOMLEFT", layer, ax, ay)
	core:SetEndPoint("BOTTOMLEFT", layer, bx, by)
	core:SetThickness(thick)
	core:SetVertexColor(wr, wg, wb)
	core:SetAlpha(coreA)
end
local function SegmentOff(seg)
	seg.glow:SetAlpha(0)
	seg.core:SetAlpha(0)
end
-- Its landing (the bolt's, the lightning's): a flash on you and a ring
-- spreading under you, over HIT_FOR seconds from when its head gets there.
-- (Run q4eec: a 40 px ring and an 80 px flash hardly showed on Westfall's
-- bright ground, an additive flash adds little to light ground: both bigger,
-- the ring drawn as is, not added, so it shows on light ground too.)
-- (flight, here and below: seconds from the click to you, DrawClickOne.)
local function Land(rig, click, on, flight, x1, y1, size, a, cr, cg, cb)
	local p = (click.age - flight) / HIT_FOR
	local flash, hit, layer = rig.clickFlash, rig.clickHit, rig.clickLayer
	if click.breaks then -- (too far: it breaks up here instead, Visions/RangeArrive.lua)
		ns.RangeArrive.Shatter(rig, on and click.age - flight or 0, x1, y1, size, a, cr, cg, cb, click.big)
		on = false
	end
	if on and p >= 0 and p < 1 then
		local w = (150 - p * 60) * size
		flash:ClearAllPoints()
		flash:SetPoint("CENTER", layer, "BOTTOMLEFT", x1, y1)
		flash:SetSize(w, w)
		flash:SetVertexColor(cr, cg, cb)
		flash:SetAlpha(a * 0.8 * (1 - p))
		-- (The ripple's flat ring, 0.8 of its art's width, spreading fast then
		-- slowing, as wide as before: the gold ring read as a plate, the user
		-- 2026-12-12.)
		w = (28 + (2 - p) * p * 62) / 0.8 * size
		hit:ClearAllPoints()
		hit:SetPoint("CENTER", layer, "BOTTOMLEFT", x1, y1)
		hit:SetSize(w, w * 0.36)
		hit:SetVertexColor(cr, cg, cb)
		hit:SetAlpha(a * (1 - p))
	else
		flash:SetAlpha(0)
		hit:SetAlpha(0)
	end
end
-- One frame of the tracer or the bolt: head (0 at the click, 1 at you, on
-- past 1 as its tail comes in), x0, y0 the click, dx, dy on to you (all on
-- the layer).
local function DrawBeam(rig, click, shape, on, flight, tail, x0, y0, dx, dy, angle, size, a, cr, cg, cb)
	local head = click.age / flight -- (one speed all the way, the bolt too since 2026-12-12: it sped up)
	rig.beamLit = true
	local segs = BEAM_SEGS[shape]
	local layer = rig.clickLayer
	local headF, tailF = math.min(1, head), math.max(0, head - tail)
	local flying = on and tailF < 1 and headF > tailF
	-- (Run q4eec, 3440x1440: a 4.5 px core read thin; about twice that now.)
	local wide = shape == "bolt" and 9 or 6
	-- (The core whiter than the color: a hot middle, the color round it.)
	local wr, wg, wb = cr + (1 - cr) * 0.7, cg + (1 - cg) * 0.7, cb + (1 - cb) * 0.7
	local span = headF - tailF
	for i, seg in ipairs(rig.clickBeams) do
		if flying and i <= segs then
			local f0, f1 = tailF + span * (i - 1) / segs, tailF + span * i / segs
			local k = i / segs
			local thick, weight = (2.5 + k * wide) * size, 0.3 + 0.7 * k
			Segment(seg, layer, x0 + dx * f0, y0 + dy * f0, x0 + dx * f1, y0 + dy * f1, thick, 3.2,
				a * weight * 0.75, a * weight, cr, cg, cb, wr, wg, wb)
		else
			SegmentOff(seg)
		end
	end
	-- Its head: a glow (the bolt's bigger, two flare rays turning on it).
	local headT, rays = rig.clickHead, rig.clickRays
	local hx, hy = x0 + dx * headF, y0 + dy * headF
	if flying and head < 1 then
		local w = (shape == "bolt" and 64 or 42) * size
		headT:ClearAllPoints()
		headT:SetPoint("CENTER", layer, "BOTTOMLEFT", hx, hy)
		headT:SetSize(w, w)
		headT:SetVertexColor(wr, wg, wb)
		headT:SetAlpha(a)
	else
		headT:SetAlpha(0)
	end
	for k, ray in ipairs(rays) do
		if shape == "bolt" and flying and head < 1 then
			ray:ClearAllPoints()
			ray:SetPoint("CENTER", layer, "BOTTOMLEFT", hx, hy)
			ray:SetSize(84 * size, 14 * size)
			if ray.SetRotation then ray:SetRotation(angle + click.age * 10 + (k - 1) * math.pi / 2) end
			ray:SetVertexColor(wr, wg, wb)
			ray:SetAlpha(a * 0.7)
		else
			ray:SetAlpha(0)
		end
	end
	-- (The tracer lands too, smaller: its head went out at once as it reached
	-- you, the user 2026-12-11 "some dont have a good landing", Range Vision lab.)
	if shape == "beam" then
		-- (Its stream over the line's own soft glow: up all the way for a moment, then its tail comes in.)
		local len = math.sqrt(dx * dx + dy * dy) * span
		ns.RangeArrive.Stream(rig, flying, click.age, x0 + dx * tailF, y0 + dy * tailF, hx, hy, len, size, a, cr, cg, cb)
	end
	Land(rig, click, on, flight, x0 + dx, y0 + dy, (shape == "bolt" or click.breaks) and size or size * 0.6, a, cr, cg, cb)
end

-- The lightning (rebuilt 2026-12-05, the user: "would like to make this one
-- look better though looks a bit fake"; its kinks jumped every 0.05 s, one
-- even zigzag, one thick line). Now as a real strike goes: a faint leader
-- feels its way from the click to you at Speed (its path's shape kept as
-- it grows); then the stroke, the whole path bright at once, a flash at the
-- click and the landing on you; two more strokes after it (0.085 s, 0.2 s),
-- each the path a little moved, the light dying fast between them; then it
-- fades. Its path: midpoint kinks (big in the middle, small near the ends,
-- none at them), places along it a little uneven, two thin forks off it. A
-- thin white core in a wide soft glow.
local STROKES = { 0, 0.085, 0.2 } -- (seconds after it reaches you)
local STROKE_FADE = 0.06 -- (each stroke's light: down to a third in this)
local LIGHTNING_END = 0.42 -- (its last light, after it reaches you)
local function Rand() return math.random() * 2 - 1 end
-- (Module-level, not made per call: these run each frame it shows.)
local function Put(jag, i, value, keep) jag[i] = jag[i] * keep + value * (1 - keep) end
-- Kink i of the path on the layer: along[i] of the way, jag[i] across it.
local function PathPoint(rig, i, x0, y0, dx, dy, nx, ny)
	local f, j = rig.clickAlong[i], rig.clickJag[i]
	return x0 + dx * f + nx * j, y0 + dy * f + ny * j
end
-- A new path: keep = how much of the last one stays (0 new, 0.55 a little moved).
local function LightningPath(rig, len, size, keep)
	local jag, along, n = rig.clickJag, rig.clickAlong, LIGHTNING_SEGS
	local wide = math.min(70, math.max(12, len * 0.1)) * size
	-- (Midpoint: the middle first and most, then the quarters, then the rest.)
	jag[0], jag[n] = 0, 0
	Put(jag, 4, Rand() * wide, keep)
	Put(jag, 2, jag[4] * 0.5 + Rand() * wide * 0.55, keep)
	Put(jag, 6, jag[4] * 0.5 + Rand() * wide * 0.55, keep)
	for i = 1, n - 1, 2 do Put(jag, i, (jag[i - 1] + jag[i + 1]) * 0.5 + Rand() * wide * 0.3, keep) end
	for i = 1, n - 1 do along[i] = (i + Rand() * 0.3) / n end
	for k, fork in ipairs(rig.clickForks) do
		if keep == 0 then
			fork.at = k == 1 and math.random(2, 3) or math.random(4, 6)
			fork.turn = (math.random() < 0.5 and -1 or 1) * (0.35 + math.random() * 0.45)
			fork.len = len * (0.1 + math.random() * 0.12)
			fork.bend = Rand() * 0.35
		else
			fork.turn = fork.turn + Rand() * 0.08
		end
	end
end
local function DrawLightning(rig, click, on, flight, x0, y0, dx, dy, size, a, cr, cg, cb)
	rig.beamLit = true
	local layer, beams = rig.clickLayer, rig.clickBeams
	local t = click.age
	local len = math.sqrt(dx * dx + dy * dy)
	local nx, ny, ux, uy = 0, 0, 0, 0
	if len > 0 then nx, ny, ux, uy = -dy / len, dx / len, dx / len, dy / len end
	-- (A new path for a new click; moved a little at each stroke after the first.)
	if click.strike == nil then
		click.strike = 0
		LightningPath(rig, len, size, 0)
	end
	local reach, light = 1, 0
	if t < flight then
		-- The leader: out to reach at one speed, faint, flickering.
		reach = t / flight
		light = 0.32 * (0.7 + 0.3 * math.random())
	else
		local after = t - flight
		for s = #STROKES, 1, -1 do
			if after >= STROKES[s] then
				if click.strike < s then
					click.strike = s
					if s > 1 then LightningPath(rig, len, size, 0.55) end
				end
				light = math.exp(-(after - STROKES[s]) / STROKE_FADE * 1.1)
				break
			end
		end
		-- (The afterglow: never quite dark between strokes, gone at the end.)
		local left = 1 - after / LIGHTNING_END
		light = math.max(light, 0.18 * left) * (0.85 + 0.15 * math.random())
		if left <= 0 then light = 0 end
	end
	local shown = on and light > 0.01 and len > 0
	local along, n = rig.clickAlong, LIGHTNING_SEGS
	local wr, wg, wb = cr + (1 - cr) * 0.85, cg + (1 - cg) * 0.85, cb + (1 - cb) * 0.85
	local core = (1.4 + 1.2 * math.min(1, light)) * size
	for i = 1, n do
		local seg = beams[i]
		local f0 = along[i - 1]
		if shown and f0 < reach then
			local ax, ay = PathPoint(rig, i - 1, x0, y0, dx, dy, nx, ny)
			local bx, by = PathPoint(rig, i, x0, y0, dx, dy, nx, ny)
			local f1 = along[i]
			if f1 > reach then -- (the leader's tip: this piece only partly out)
				local cut = (reach - f0) / math.max(0.001, f1 - f0)
				bx, by = ax + (bx - ax) * cut, ay + (by - ay) * cut
			end
			Segment(seg, layer, ax, ay, bx, by, core, 5, a * math.min(1, light) * 0.5, a * math.min(1, light),
				cr, cg, cb, wr, wg, wb)
		else
			SegmentOff(seg)
		end
	end
	-- Its forks: thinner and fainter, out once the path has passed them.
	for k, fork in ipairs(rig.clickForks) do
		local sx, sy = PathPoint(rig, fork.at, x0, y0, dx, dy, nx, ny)
		local c, s = math.cos(fork.turn), math.sin(fork.turn)
		local fx, fy = ux * c - uy * s, ux * s + uy * c -- (the way on, turned)
		local bend = fork.bend
		local mx = sx + fx * fork.len * 0.5 + (-fy) * fork.len * bend * 0.5
		local my = sy + fy * fork.len * 0.5 + fx * fork.len * bend * 0.5
		local ex, ey = sx + fx * fork.len, sy + fy * fork.len
		local on2 = shown and along[fork.at] < reach
		local fa = a * math.min(1, light) * (t < flight and 0.5 or 0.65)
		for j = 1, BRANCH_SEGS do
			local seg = beams[n + (k - 1) * BRANCH_SEGS + j]
			if on2 then
				if j == 1 then
					Segment(seg, layer, sx, sy, mx, my, core * 0.6, 5, fa * 0.45, fa, cr, cg, cb, wr, wg, wb)
				else
					Segment(seg, layer, mx, my, ex, ey, core * 0.45, 5, fa * 0.3, fa * 0.7, cr, cg, cb, wr, wg, wb)
				end
			else
				SegmentOff(seg)
			end
		end
	end
	-- At each stroke: a flash where you clicked. No flare rays.
	local headT = rig.clickHead
	if shown and t >= flight then
		local w = 70 * size * (0.6 + 0.4 * math.min(1, light))
		headT:ClearAllPoints()
		headT:SetPoint("CENTER", layer, "BOTTOMLEFT", x0, y0)
		headT:SetSize(w, w)
		headT:SetVertexColor(wr, wg, wb)
		headT:SetAlpha(a * math.min(1, light) * 0.8)
	else
		headT:SetAlpha(0)
	end
	rig.clickRays[1]:SetAlpha(0)
	rig.clickRays[2]:SetAlpha(0)
	Land(rig, click, on, flight, x0 + dx, y0 + dy, size, a, cr, cg, cb)
end
-- One click's line and ring. rig: the rig itself (the first click) or one of
-- its rig.clickMore (each with the rig's layer, you and live, and its own
-- pieces: ClickBeam makes them on it).
local function DrawClickOne(rig, want, alpha, r, g, b)
	local click = rig.click
	if not click and not rig.clickLit then return end -- (nothing flying, nothing left to clear)
	local speed, tail = Num("Click", "Speed", 0.1, 2), Num("Click", "Tail", 0.05, 1)
	-- (Each its own style: the ring at the click, gone after its Length; the
	-- line, gone once its tail reaches you. Either alone.)
	local wantRing, wantLine = want("rangeLookClickRing"), want("rangeLookClickLine")
	-- (A live click: each look played or not by its own row's When and answer.)
	if click and click.line ~= nil then wantLine, wantRing = wantLine and click.line, wantRing and click.ring end
	local ringFor = Num("ClickRing", "Length", 0.05, 2)
	-- (Its new arrival, in range closing, too far breaking: longer, by its Length.)
	local ringNew = S("ClickRing", "Arrive") ~= false
	local ringLong = ringNew and ringFor * ns.RangeArrive.RING_FOR / 0.175 or ringFor
	-- (Its shape: the Click tab's list. A client with no Lines: no line.)
	local shape = tostring(Choice(COPY.key[PLACE_OF_STYLE.Click] or "rangeLookClick")) -- (live: a pick mid-flight changes it)
	-- (A preview, Line's own style page, with None picked: the tracer, so its
	-- page shows a line to style.)
	if not rig.live and not BEAM_SEGS[shape] then shape = "tracer" end
	if not (BEAM_SEGS[shape] and ClickBeam(rig)) then wantLine = false end
	local lands = wantLine and BEAM_SEGS[shape] ~= nil -- (every shape lands, the tracer too since 2026-12-11)
	-- (Its flight: Speed times its way, click.way, in screen heights, measured
	-- at its first draw below and kept, so turning mid-flight never jumps it.)
	local flight = math.max(0.01, speed * (click and click.way or 1))
	-- (The beam stays up longer than a line that flies past.)
	if shape == "beam" then tail = math.max(tail, 0.45 / flight + 0.35) end
	local breaks = click and click.reaches == false and S("Click", "Arrive") ~= false or false
	if click then click.breaks, click.big = breaks, shape == "bolt" end
	local done = math.max(wantLine and flight * (1 + tail) + 0.08 or 0,
		lands and flight + (breaks and ns.RangeArrive.BREAK_FOR or HIT_FOR) + 0.08 or 0, wantRing and ringLong + 0.08 or 0)
	if not click or not (wantRing or wantLine) or click.age >= done then
		rig.click = nil
		rig.clickLit = false
		rig.clickRing:SetAlpha(0)
		if rig.clickParts then ns.RangeArrive.ClickRing(rig, 9, false) end
		if rig.clickBeams then HideBeam(rig) end
		return
	end
	rig.clickLit = true
	local layer = rig.clickLayer
	local scale = layer:GetEffectiveScale()
	local left, bottom = layer:GetLeft(), layer:GetBottom()
	local x0, y0
	if click.from then x0, y0 = ScreenOf(click.from) else x0, y0 = click.x, click.y end
	local x1, y1 = YouArt.Landing(rig)
	if not (x0 and x1 and left) then return end
	x0, y0 = x0 / scale - left, y0 / scale - bottom
	x1, y1 = x1 / scale - left, y1 / scale - bottom
	-- (Your turning since the click: the far end slides as the world does.)
	if click.facing then
		local wide = layer:GetWidth()
		local now = Facing()
		if now and wide and wide > 0 then
			click.turn = click.turn or TurnOfX(x0, wide)
			local turned = (now - click.facing + math.pi) % (2 * math.pi) - math.pi
			x0 = XOfTurn(click.turn - turned, wide)
			click.nudged = turned
		end
	end
	local a = COPY.Per(alpha, "Click") * Num("Click", "Alpha", 0, 1)
	-- (In range or not: Click's own spell's answer as you clicked, kept on the
	-- click (reaches), so clearing your target mid-flight changes nothing, the
	-- user 2026-12-04: "if i click and untarget the unit the ring color goes
	-- from the out of range color to the in range color". Before 2026-12-12 it
	-- read Under you's row, whose When "While in" turned the colors over. No
	-- answer: as out of range.)
	local inRange = click.reaches == true
	local cr, cg, cb
	if inRange then
		cr, cg, cb = Num("Click", "InR", 0, 1), Num("Click", "InG", 0, 1), Num("Click", "InB", 0, 1)
	else
		cr, cg, cb = LookColor("Click", r, g, b)
	end
	local dx, dy = x1 - x0, y1 - y0
	if not click.way then
		local tall = layer:GetHeight()
		click.way = tall and tall > 0 and math.sqrt(dx * dx + dy * dy) / tall or 1
		flight = math.max(0.01, speed * click.way)
	end
	if breaks then -- (too far: it only gets part of the way, at the same speed)
		dx, dy, flight = dx * ns.RangeArrive.SHORT, dy * ns.RangeArrive.SHORT, flight * ns.RangeArrive.SHORT
	end
	local size = Num("Click", "Size", 0.3, 3)
	if wantLine and shape == "lightning" then
		DrawLightning(rig, click, true, flight, x0, y0, dx, dy, size, a, cr, cg, cb)
	elseif wantLine then
		local angle = math.atan2 and math.atan2(dy, dx) or math.atan(dy, dx)
		DrawBeam(rig, click, shape, true, flight, tail, x0, y0, dx, dy, angle, size, a, cr, cg, cb)
	elseif rig.clickBeams then
		HideBeam(rig)
	end
	-- (A ring at the click, its own style: growing as it fades over its
	-- Length; its tick off, none, nothing read.)
	local ring = rig.clickRing
	if not wantRing then
		ring:SetAlpha(0)
		return
	end
	local p = click.age / ringFor
	if p >= 1 and not ringNew then
		ring:SetAlpha(0)
		return
	end
	local rr, rg, rb
	-- (The ring's own row's answer, when it has one of its own.)
	local ringReaches = click.reachesRing
	if ringReaches == nil then ringReaches = click.reaches end
	if ringReaches == true then
		rr, rg, rb = Num("ClickRing", "InR", 0, 1), Num("ClickRing", "InG", 0, 1), Num("ClickRing", "InB", 0, 1)
	else
		rr, rg, rb = LookColor("ClickRing", r, g, b)
	end
	if ringNew and ringReaches ~= nil then
		rig.clickParts = true
		ns.RangeArrive.ClickRing(rig, click.age * 0.175 / ringFor, ringReaches == true, x0, y0, Num("ClickRing", "Size", 0.3, 3),
			COPY.Per(alpha, "ClickRing") * Num("ClickRing", "Alpha", 0, 1), rr, rg, rb)
		return
	end
	if p >= 1 then
		ring:SetAlpha(0)
		return
	end
	ring:ClearAllPoints()
	ring:SetPoint("CENTER", layer, "BOTTOMLEFT", x0, y0)
	local w = (20 + p * 15) * Num("ClickRing", "Size", 0.3, 3)
	ring:SetSize(w, w)
	ring:SetVertexColor(rr, rg, rb)
	ring:SetAlpha(COPY.Per(alpha, "ClickRing") * Num("ClickRing", "Alpha", 0, 1) * (1 - p))
end

-- Each click its own line and ring (the user 2026-12-11: "multiple clicks
-- restart the animation"; picked "own line each click"; Range Vision lab,
-- Tools/style-lab/range_dump.lua scene clicks). The first on the rig itself
-- (rig.click, as before: the tests read its pieces), up to CLICKS_MOST - 1
-- more in rig.clickMore, made the first time two fly at once. All of them
-- busy: the oldest gives way.
-- Cost: per click, one table (as before); per frame while any flies, the
-- same draw per click in flight; at rest nothing.
local CLICKS_MOST = 3
local function AddClick(rig, click)
	if not rig.click then
		rig.click = click
		return
	end
	local more = rig.clickMore
	if not more then
		more = {}
		rig.clickMore = more
	end
	local oldest, oldestAge = rig, rig.click.age
	for i = 1, CLICKS_MOST - 1 do
		local slot = more[i]
		if not slot then
			slot = { clickLayer = rig.clickLayer, you = rig.you, live = rig.live }
			slot.clickRing = Pair(rig.clickLayer:CreateTexture(nil, "OVERLAY"))
			slot.clickRing:SetTexture(RING.bold)
			slot.clickRing:SetAlpha(0)
			more[i] = slot
		end
		if not slot.click then
			slot.click = click
			return
		end
		if slot.click.age > oldestAge then oldest, oldestAge = slot, slot.click.age end
	end
	oldest.click = click
end
-- Every click in flight on by elapsed; whether any flies.
local function ClicksAge(rig, elapsed)
	local any = false
	if rig.click then
		rig.click.age = rig.click.age + elapsed
		any = true
	end
	local more = rig.clickMore
	if more then
		for i = 1, #more do
			local c = more[i].click
			if c then
				c.age = c.age + elapsed
				any = true
			end
		end
	end
	return any
end
local function ClicksFlying(rig)
	if rig.click then return true end
	local more = rig.clickMore
	if more then
		for i = 1, #more do
			if more[i].click then return true end
		end
	end
	return false
end
-- None in flight; hide: every piece cleared now (else the next draw clears them).
local function ClicksOff(rig, hide)
	rig.click = nil
	for _, slot in ipairs(rig.clickMore or NONE) do slot.click = nil end
	if not hide then return end
	local more = rig.clickMore or NONE
	for i = 0, #more do
		local slot = i == 0 and rig or more[i]
		slot.clickRing:SetAlpha(0)
		if slot.clickParts then ns.RangeArrive.ClickRing(slot, 9, false) end
		if slot.clickBeams then HideBeam(slot) end
		slot.clickLit = false
	end
end
local function DrawClick(rig, want, alpha, r, g, b)
	DrawClickOne(rig, want, alpha, r, g, b)
	local more = rig.clickMore
	if more then
		for i = 1, #more do DrawClickOne(more[i], want, alpha, r, g, b) end
	end
end

-- The screen's rig: under Range Vision's mark, on the target's plate, the
-- whole screen's edges. Made the first time a look is on (or the tests ask
-- for its frames): with Range Vision off, or only the spell icon, none of its
-- frames exist.
local rig
local Kick -- (below: one more frame drawn)
local function Rig()
	if rig then return rig end
	local mark = _G.CinematicRangeHint
	rig = MakeRig({ you = mark or UIParent, spot = ns.RangeHintSpotFrame, plate = UIParent, edge = UIParent, live = true,
		height = function() return UIParent:GetHeight() end, width = function() return UIParent:GetWidth() end })
	-- (The looks show only with the mark's frame shown, Shown(): drawn again
	-- as CineMode shows or hides it, not asked each frame.)
	if mark then
		ns.TimedHookScript("Visions/RangeLooks.lua", mark, "OnShow", function() if Kick then Kick() end end)
		ns.TimedHookScript("Visions/RangeLooks.lua", mark, "OnHide", function() if Kick then Kick() end end)
	end
	return rig
end
local function HidePlate()
	if rig then
		rig.plate:Hide()
		StopMotions(rig)
	end
end
local function HideEdge()
	if rig then
		rig.edge:Hide()
		rig.edgeLit = false
	end
end
-- ---------------------------------------------------------------------------
-- The target frame's two looks (2026-12-12). Faded portrait: the game's own
-- portrait picture grayed and darkened, so it keeps whatever shape, mask or
-- class icon it has; put back exactly. Portrait ring: ours, on the frame's
-- art layer, so the elite dragon and the level lie over it, and it fades with
-- the target frame. fr: what's drawn on (portrait, parent, layer, hole: the
-- portrait's share the game's ring leaves open, 52 of its 58 px). The live
-- one: YouArt.frame; a preview's has no unitFrame, so no hooks and no shape.
-- Cost: nothing at rest; moving (about a third of a second), 2 writes for the
-- fade, the changed arcs' alphas for the ring. Nothing made per frame.
-- ---------------------------------------------------------------------------
do
local ARCS = 16 -- (Media/make_range_art.py's PORTRAIT_ARCS)
local TRACK = 0.4 -- (the ring's unlit part)
local function Hidden(value) return issecretvalue and issecretvalue(value) or false end
-- size: a preview's portrait, as it's made (a new region answers 0 wide till it's
-- laid out: run q58b2's look button drew a 58 px ring on a 30 px one).
function YouArt.FrameRig(portrait, parent, layer, hole, size)
	return { size = size, portrait = portrait, parent = parent, layer = layer, hole = hole, br = 1, bg = 1, bb = 1, gray = 0, dim = 1,
		seen = true }
end
function YouArt.PaintPortrait(fr, gray, dim, again)
	if not again and fr.gray == gray and fr.dim == dim then return end
	fr.gray, fr.dim = gray, dim
	local p = fr.portrait
	-- (Its alpha as it is: left out it'd be 1, undoing a fade on it.)
	local _, _, _, a = p:GetVertexColor()
	if type(a) ~= "number" or Hidden(a) then a = 1 end
	fr.painting = true
	if p.SetDesaturation then p:SetDesaturation(gray) else p:SetDesaturated(gray > 0.5) end
	p:SetVertexColor(fr.br * dim, fr.bg * dim, fr.bb * dim, a)
	fr.painting = false
end
-- The target frame's, made the first time a look on it is on; nil while the
-- frame's left alone (another addon's) or can't be reached.
local ownRigs = {} -- (a class look's face: its rig, made when first drawn on)
local function Seen(a) return type(a) ~= "number" or Hidden(a) or a > 0.05 end
-- What a live portrait is told by others, kept: its own color under ours, and whether its HUD row has it up.
local function Follow(fr)
	local p = fr.portrait
	-- (The game's own color on it: half gray on a mob someone else tapped, set
	-- again whenever that may have changed. Ours goes on top of it.)
	local function Base(r, g, b)
		if type(r) ~= "number" or Hidden(r) or Hidden(g) or Hidden(b) then r, g, b = 1, 1, 1 end
		fr.br, fr.bg, fr.bb = r, g or r, b or r
	end
	Base(p:GetVertexColor())
	hooksecurefunc(p, "SetVertexColor", function(_, r, g, b)
		if fr.painting then return end
		Base(r, g, b)
		if fr.dim ~= 1 then YouArt.PaintPortrait(fr, fr.gray, fr.dim, true) end
	end)
	-- (The portrait hidden or shown by its HUD row: the ring with it.)
	fr.seen = Seen(p:GetAlpha())
	hooksecurefunc(p, "SetAlpha", function(_, a)
		local seen = Seen(a)
		if seen == fr.seen then return end
		fr.seen = seen
		if Kick then Kick() end
	end)
end
local gameRig
-- (A class look on it, Style/Class/ClassFrames.lua: that frame's own face, the game's being see-through under it.)
function YouArt.LiveFrame()
	if ns.IsLeftAlone and ns.IsLeftAlone("TargetFrame") then return nil end
	local fr
	if ns.ClassTargetFace then
		local face, on, size = ns.ClassTargetFace()
		fr = face and ownRigs[face]
		if face and not fr then
			fr = YouArt.FrameRig(face, on, "BORDER", 52 / 58, size)
			ownRigs[face] = fr
			Follow(fr)
		end
	end
	fr = fr or YouArt.GameRig()
	if YouArt.frame and YouArt.frame ~= fr then YouArt.FrameOff(YouArt.frame) end
	YouArt.frame = fr
	return fr
end
-- (Another frame on your target: drawn anew. Nothing if no look has been drawn on it.)
function ns.RangePortraitMoved()
	if not YouArt.frame then return end
	YouArt.LiveFrame()
	Kick()
end
function YouArt.GameRig()
	if gameRig then return gameRig end
	local fr
	local frame = _G.TargetFrame
	local holder = frame and frame.TargetFrameContainer
	local p = holder and holder.Portrait or frame and frame.portrait or _G.TargetFramePortrait
	if not (p and p.SetVertexColor and ns.Reachable and ns.Reachable(p)) then return nil end
	fr = YouArt.FrameRig(p, p:GetParent(), "BORDER", 52 / 58)
	fr.unitFrame = frame
	Follow(fr)
	-- (Hidden and shown again at rest: its loops may have stopped, so drawn once.)
	frame:HookScript("OnShow", function() if fr.ringLit and Kick then Kick() end end)
	gameRig = fr
	return fr
end
-- Its pieces: the faint whole ring, the arcs that fill it (each a sixteenth,
-- turned to its place; 1 and 2 at the top, then down both sides), the glint;
-- for a Style shape its own ring's art, for a square 4 lines. On the game's
-- frame made out of fights only (as Style's ring is); gives whether they're there.
function YouArt.MakeRing(fr)
	if fr.track then return true end
	if fr.unitFrame and InCombatLockdown() then return false end
	local function Piece(sub, pair)
		local t = fr.parent:CreateTexture(nil, fr.layer, nil, sub)
		if pair then t = Pair(t) end
		if ns.ThemeNoSnap then
			ns.ThemeNoSnap(t)
			if pair then ns.ThemeNoSnap(t.rim) end
		end
		t:SetAlpha(0)
		return t
	end
	fr.track = Piece(1, true)
	fr.arcs, fr.lines = {}, {}
	for i = 1, ARCS do fr.arcs[i] = Piece(3, true) end
	fr.glint = Piece(5)
	fr.glint:SetBlendMode("ADD")
	fr.whole = Piece(1)
	for i = 1, 4 do
		fr.lines[i] = Piece(1)
		fr.lines[i]:SetTexture(WHITE)
	end
	return true
end
-- Laid out again only when its shape, size or line changed.
local function PlaceRing(fr)
	local shape, holder, grow, file = "game", nil, 0, nil
	if fr.unitFrame and ns.UnitPortraitShape then
		shape, holder, grow, file = ns.UnitPortraitShape(fr.unitFrame)
		grow = grow or 0
	end
	local w = fr.size or fr.portrait:GetWidth()
	if type(w) ~= "number" or Hidden(w) or w <= 0 then w = 58 end
	local line, art = tostring(S("FrameRing", "Line") or "normal"), S("FrameRing", "Art")
	if fr.shape == shape and fr.file == file and fr.holder == holder and fr.grow == grow and fr.w == w and fr.line == line
		and fr.art == art then
		return
	end
	fr.art = art
	local round = shape == "game" or shape == "circle"
	fr.mode = shape == "none" and "none" or round and "round" or file and "shape" or "lines"
	fr.shape, fr.file, fr.holder, fr.grow, fr.w, fr.line = shape, file, holder, grow, w, line
	-- (On a Style shape: that shape's own frame, over its ring and shade.)
	local parent, layer = holder or fr.parent, holder and "OVERLAY" or fr.layer
	local function Put(t, sub, size)
		t:SetParent(parent)
		t:SetDrawLayer(layer, sub)
		if t.rim then
			t.rim:SetParent(parent)
			t.rim:SetDrawLayer(layer, sub + 1)
		end
		t:SetAlpha(0)
		t.lit = 0
		if size then
			t:ClearAllPoints()
			t:SetPoint("CENTER", fr.portrait, "CENTER", 0, 0)
			t:SetSize(size, size)
		end
	end
	-- (Across, the line's middle: just inside what's open. The circle's: inside
	-- its ring's line, 57 of 64 of the way out on art 4 px narrower.)
	local across = (shape == "circle" and (w - 4) * 57 / 64 or w * fr.hole) - 3.6
	local size = across * 128 / 100 -- (the art's ring: radius 50 of 128)
	local ring, arc = Art("portraitring_" .. line), Art("portraitarc_" .. line)
	fr.ringSize, fr.ringArt = size, ring
	-- (Art: the keystone's ring of runes in its place, whole, turning.)
	local runes = S("FrameRing", "Art") == "runes" and GameArt("runes") or nil
	Put(fr.track, 1, runes and across * 1.12 or size)
	fr.track:SetTexture(runes and runes.sheet or ring)
	if runes then fr.track:SetTexCoord(runes.l, runes.r, runes.t, runes.b) else fr.track:SetTexCoord(0, 1, 0, 1) end
	if fr.track.SetDesaturated then fr.track:SetDesaturated(runes ~= nil) end
	for i, t in ipairs(fr.arcs) do
		Put(t, 3, size)
		t:SetTexture(arc)
		local turn = (math.ceil(i / 2) - 0.5) * 2 * math.pi / ARCS * (i % 2 == 1 and -1 or 1)
		t:SetRotation(turn)
		t.rim:SetRotation(turn)
	end
	local inner = (w - 4 + 2 * grow) * 0.86 -- (a shape's: its own ring's art, a little smaller)
	Put(fr.glint, 5, fr.mode == "shape" and inner or size)
	fr.glint:SetTexture(fr.mode == "shape" and file or ring)
	Put(fr.whole, 1, inner)
	if file then fr.whole:SetTexture(file) end
	local thick = line == "thin" and 1.5 or line == "bold" and 3 or 2
	local half = w / 2 - 4
	local function Side(t, i, sub)
		Put(t, sub)
		local across2, sign = i <= 2, i % 2 == 1 and 1 or -1
		t:ClearAllPoints()
		t:SetPoint("CENTER", fr.portrait, "CENTER", across2 and 0 or sign * half, across2 and sign * half or 0)
		t:SetSize(across2 and half * 2 + thick or thick, across2 and thick or half * 2 - thick)
	end
	for i, t in ipairs(fr.lines) do Side(t, i, 1) end
	-- (Its motion's pieces, put where the ring is the next time they're drawn.)
	function fr.PutMotion(m)
		for i, t in ipairs(m.pieces) do
			if m.kind == "lines" then
				Side(t, i, 5)
			else
				Put(t, 5, (fr.mode == "shape" and inner or size) * (m.share or 1))
				t:SetTexture(m.art and Art(m.art .. line) or fr.mode == "shape" and file or ring)
			end
		end
	end
	for _, m in pairs(fr.motions or NONE) do m.r, m.placed = nil, false end
	fr.r = nil -- (colored again)
end
local function Lit(t, a)
	if t.lit == a then return end
	t.lit = a
	t:SetAlpha(a)
end
-- The ring's motions while it's up: the game's own animation groups, looping by
-- themselves, so it rests between changes as before (nothing of ours runs per
-- frame). Only the picked one's pieces are made, the first time it's drawn (on
-- the game's frame out of fights: till then the ring is still).
-- sweep: a streak round it; breathe: it swells and dims; tips: the two ends of
-- what's lit pulse; echo: a ring grows out to it; chase: a streak down each side
-- to where it closes; dashes: its faint ring as dashes, turning.
-- A piece's alpha while one of its Alpha animations plays is the animation's
-- own, so the ring's alpha goes into their from and to (m.dims), with the
-- piece's at 1: right whether the game sets one over the other or times them.
local RING_MOTION = {
	sweep = function(Piece, Move) Move("Rotation", Piece(), 1, 1.8):SetDegrees(-360) end,
	dashes = function(Piece, Move) Move("Rotation", Piece(), 1, 9):SetDegrees(-360) end,
	breathe = function(Piece, _, Dim)
		local group = Piece()
		Dim(group, 1, 0.8, 0, 0.3)
		Dim(group, 2, 0.8, 0.3, 0)
	end,
	lines = function(Piece, _, Dim)
		for _ = 1, 4 do
			local group = Piece()
			Dim(group, 1, 0.8, 0, 0.3)
			Dim(group, 2, 0.8, 0.3, 0)
		end
	end,
	tips = function(Piece, _, Dim)
		for _ = 1, 2 do
			local group = Piece()
			Dim(group, 1, 0.55, 0.2, 1)
			Dim(group, 2, 0.55, 1, 0.2)
		end
	end,
	-- (Made at 0.4 of the ring; each order's scale goes on from the last's.)
	echo = function(Piece, Move, Dim)
		local group = Piece()
		Move("Scale", group, 1, 0.5):SetScale(1.75, 1.75)
		Dim(group, 1, 0.5, 0, 0.8, "NONE")
		local grow = Move("Scale", group, 2, 0.9)
		grow:SetScale(1 / 0.7, 1 / 0.7)
		grow:SetSmoothing("OUT")
		Dim(group, 2, 0.9, 0.8, 0, "IN")
	end,
	chase = function(Piece, Move, Dim)
		for side = 1, 2 do
			local group, t = Piece()
			if side == 2 then t:SetTexCoord(1, 0, 0, 1) end
			local way = side == 1 and -1 or 1
			for order, part in ipairs({ { 45, 0, 1 }, { 90, 1, 1 }, { 45, 1, 0 } }) do
				Move("Rotation", group, order, part[1] / 150):SetDegrees(way * part[1])
				Dim(group, order, part[1] / 150, part[2], part[3], "NONE", order == 3 and 0.25)
			end
		end
	end,
}
local MOTION_ART = { sweep = "portraitsweep_", chase = "portraitsweep_", dashes = "portraitdash_", tips = "portraitarc_" }
local function Motion(fr, kind)
	local m = fr.motions and fr.motions[kind]
	if m then return m end
	if fr.unitFrame and InCombatLockdown() then return nil end
	m = { kind = kind, pieces = {}, groups = {}, timed = {}, dims = {}, art = MOTION_ART[kind], share = kind == "echo" and 0.4 or nil }
	local function Piece()
		local t = fr.parent:CreateTexture(nil, fr.layer, nil, 5)
		if ns.ThemeNoSnap then ns.ThemeNoSnap(t) end
		if kind == "breathe" or kind == "lines" then t:SetBlendMode("ADD") end
		if kind == "lines" then t:SetTexture(WHITE) end
		t:SetAlpha(0)
		t.lit = 0
		local group = t:CreateAnimationGroup()
		group:SetLooping("REPEAT")
		m.pieces[#m.pieces + 1], m.groups[#m.groups + 1] = t, group
		return group, t
	end
	local function Timed(anim, order, seconds, wait)
		anim:SetOrder(order)
		m.timed[#m.timed + 1] = { anim, seconds, wait }
		return anim
	end
	local function Move(what, group, order, seconds)
		local anim = Timed(group:CreateAnimation(what), order, seconds)
		anim:SetOrigin("CENTER", 0, 0)
		return anim
	end
	local function Dim(group, order, seconds, from, to, smooth, wait)
		local anim = Timed(group:CreateAnimation("Alpha"), order, seconds, wait)
		anim:SetSmoothing(smooth or "IN_OUT")
		m.dims[#m.dims + 1] = { anim, from, to }
	end
	RING_MOTION[kind](Piece, Move, Dim)
	fr.motions = fr.motions or {}
	fr.motions[kind] = m
	return m
end
local function MotionOff(fr)
	local m = fr.moving
	if not m then return end
	fr.moving = nil
	for i, t in ipairs(m.pieces) do
		Run(m.groups[i], false)
		Lit(t, 0)
	end
end
-- The ring's motion now (its own kept name on a preview's: fr.anim). Only a
-- round ring has a way round: on a Style shape each of them breathes.
local function MotionKind(fr)
	local kind = fr.anim or S("FrameRing", "Anim")
	if not RING_MOTION[kind] then return nil end
	return fr.mode == "lines" and "lines" or fr.mode == "shape" and "breathe" or kind
end
-- a: how much of it shows (0 to 1). Gives whether it's up.
local function DrawMotion(fr, kind, a, fill, r, g, b)
	local m = kind and a > 0 and Motion(fr, kind) or nil
	if fr.moving ~= m then MotionOff(fr) end
	if not m then return false end
	if not m.placed then
		fr.PutMotion(m)
		m.placed, m.fill = true, nil
	end
	if m.r ~= r or m.g ~= g or m.b ~= b then
		m.r, m.g, m.b = r, g, b
		-- (Nearer white than the ring, to show on its lit part; a breath its own.)
		local w = (kind == "breathe" or kind == "lines" or kind == "dashes") and 0 or 0.9
		for _, t in ipairs(m.pieces) do t:SetVertexColor(r + (1 - r) * w, g + (1 - g) * w, b + (1 - b) * w) end
	end
	if kind == "tips" and m.fill ~= fill then
		m.fill = fill
		m.pieces[1]:SetRotation(-math.pi * fill)
		m.pieces[2]:SetRotation(math.pi * fill)
	end
	local speed = Num("FrameRing", "Speed", 0.25, 4)
	if m.speed ~= speed then
		m.speed = speed
		for _, group in ipairs(m.groups) do Run(group, false) end
		for _, each in ipairs(m.timed) do
			each[1]:SetDuration(each[2] / speed)
			if each[3] then each[1]:SetEndDelay(each[3] / speed) end
		end
	end
	if m.a ~= a then
		m.a = a
		for _, each in ipairs(m.dims) do
			each[1]:SetFromAlpha(each[2] * a)
			each[1]:SetToAlpha(each[3] * a)
		end
	end
	for i, t in ipairs(m.pieces) do
		Lit(t, #m.dims > 0 and 1 or kind == "dashes" and a * TRACK * 1.5 or a)
		Run(m.groups[i], true)
	end
	fr.moving = m
	return true
end
-- Its pieces and its picked animation's made ahead, out of fights.
function YouArt.ReadyRing(fr)
	if InCombatLockdown() or not YouArt.MakeRing(fr) then return end
	PlaceRing(fr)
	ns.RangeArrive.Ready(fr)
	local kind = MotionKind(fr)
	if kind and fr.mode ~= "none" then Motion(fr, kind) end
end
function YouArt.RingOff(fr)
	if not fr.ringLit then return end
	fr.ringLit = false
	MotionOff(fr)
	YouArt.TurnRunes(fr, false)
	if fr.extra then ns.RangeArrive.FrameRing(fr, NONE, false) end
	Lit(fr.track, 0)
	Lit(fr.glint, 0)
	Lit(fr.whole, 0)
	for _, t in ipairs(fr.arcs) do Lit(t, 0) end
	for _, t in ipairs(fr.lines) do Lit(t, 0) end
end
local function DrawRing(fr, st, alpha, r, g, b)
	-- (Coming in: it stays closed through the first half of the glint, then goes.)
	local shut = S("FrameRing", "Glint") and st.flashFrame > 0
	local a = Clamp01(K(st, "FrameRing"))
	if shut then a = math.max(a, Smooth(Clamp01(2 * st.flashFrame / math.max(0.01, st.flashLen)))) end
	local held = st.hold and st.hold.FrameRing or 0 -- (Always, in range: closed, in its In range color)
	a = math.max(a, held)
	ns.RangeArrive.FrameRing(fr, st, fr.seen and fr.mode == "round" and alpha > 0, fr.ringArt, fr.ringSize,
		alpha * Num("FrameRing", "Alpha", 0, 1), LookColor("FrameRing", r, g, b))
	a = a * alpha * Num("FrameRing", "Alpha", 0, 1)
	if a <= 0 or not fr.seen or not YouArt.MakeRing(fr) then return YouArt.RingOff(fr) end
	PlaceRing(fr)
	if fr.mode == "none" then return YouArt.RingOff(fr) end
	fr.ringLit = true
	r, g, b = LookColor("FrameRing", r, g, b)
	if st.tone then r, g, b = ns.RangeArrive.Tone(st, "FrameRing", r, g, b) end
	local runes = fr.mode == "round" and fr.art == "runes"
	YouArt.TurnRunes(fr, runes)
	if fr.r ~= r or fr.g ~= g or fr.b ~= b then
		fr.r, fr.g, fr.b = r, g, b
		fr.track:SetVertexColor(r, g, b)
		fr.whole:SetVertexColor(r, g, b)
		for _, t in ipairs(fr.arcs) do t:SetVertexColor(r, g, b) end
		for _, t in ipairs(fr.lines) do t:SetVertexColor(r, g, b) end
	end
	local fill, round = st.fill, fr.mode == "round"
	local glint = shut and YouArt.Swell(st.flashFrame, st.flashLen) or 0
	-- (Its motion goes with the steps as you come in, the closed ring stays for its glint.)
	local kind = not runes and MotionKind(fr) or nil
	local go = Clamp01(K(st, "FrameRing")) * alpha * Num("FrameRing", "Alpha", 0, 1)
	if not DrawMotion(fr, kind, go, fill, r, g, b) then go = 0 end
	local full = a
	if kind == "breathe" or kind == "lines" then a = a - 0.45 * go end
	Lit(fr.track, runes and a * (0.6 + 0.4 * math.max(held, glint)) or round and (kind == "dashes" and math.max(0, a - go) or a) * TRACK or 0)
	for i, t in ipairs(fr.arcs) do
		Lit(t, round and not runes and a * Clamp01(fill * ARCS / 2 - (math.ceil(i / 2) - 1)) or 0)
	end
	-- (A shape's ring can't fill from the top: the closer, the brighter.)
	local whole = a * (TRACK + (1 - TRACK) * fill)
	Lit(fr.whole, fr.mode == "shape" and whole or 0)
	for _, t in ipairs(fr.lines) do Lit(t, fr.mode == "lines" and whole or 0) end
	Lit(fr.glint, fr.mode ~= "lines" and not runes and full * glint or 0)
end
-- The runes turn, slowly, while they're up (the game's own animation).
function YouArt.TurnRunes(fr, on)
	local group = fr.runeTurn
	if not group then
		if not on then return end
		group = fr.track:CreateAnimationGroup()
		group:SetLooping("REPEAT")
		local turn = group:CreateAnimation("Rotation")
		turn:SetDegrees(-360)
		turn:SetDuration(16)
		turn:SetOrigin("CENTER", 0, 0)
		fr.runeTurn = group
	end
	Run(group, on)
end
function YouArt.DrawFrame(fr, st, want, alphaIn, r, g, b)
	local fade = want("rangeLookFrameFade") and Clamp01(K(st, "FrameFade")) * COPY.Per(alphaIn, "FrameFade") or 0
	YouArt.PaintPortrait(fr, fade * Num("FrameFade", "Gray", 0, 1), 1 - fade * Num("FrameFade", "Dim", 0, 0.9))
	-- (Its color back with a sweep of light: Visions/RangeArrive.lua.)
	if st.arr and (st.arr.FrameFade or fr.extra) then
		ns.RangeArrive.FrameFade(fr, st, want("rangeLookFrameFade") and fr.seen, COPY.Per(alphaIn, "FrameFade"))
	end
	if want("rangeLookFrameRing") then DrawRing(fr, st, COPY.Per(alphaIn, "FrameRing"), r, g, b) else YouArt.RingOff(fr) end
end
-- A small target frame for the previews: two bars and a round portrait in a
-- gold ring. frame.rig: what DrawFrame draws on; frame.other: a second
-- portrait in the same spot (the menu preview's friend), if art2's given.
function YouArt.SmallFrame(parent, size, art2)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(size * 2.6, size)
	local function Fill(layer, r, g, b, a, x1, y1, x2, y2)
		local t = frame:CreateTexture(nil, layer)
		t:SetColorTexture(r, g, b, a)
		t:SetPoint("TOPLEFT", frame, "TOPLEFT", x1, y1)
		t:SetPoint("BOTTOMRIGHT", frame, "TOPLEFT", x2, y2)
		return t
	end
	local right, top = size * 1.75, -size * 0.2
	Fill("BACKGROUND", 0, 0, 0, 0.85, 0, top, right, top - size * 0.5)
	frame.health = Fill("ARTWORK", 0.77, 0.16, 0.16, 1, 1, top - 1, right, top - size * 0.3)
	Fill("ARTWORK", 0.16, 0.35, 0.8, 1, 1, top - size * 0.3 - 1, right, top - size * 0.5 + 1)
	local function Unit(art)
		local unit = ns.VisionPreviewUnit(frame, art, size, 0.78, 0.6, 0.24)
		unit:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
		unit.shadow:Hide()
		return unit
	end
	frame.unit = Unit("Interface\\Icons\\Ability_Hunter_Pet_Bear")
	if art2 then
		frame.other = Unit(art2)
		frame.other:Hide()
	end
	frame.rig = YouArt.FrameRig(frame.unit.face, frame.unit, "OVERLAY", 1, size - 4) -- (VisionPreviewUnit: 2 px in each side)
	return frame
end
-- All of it off at once: no live enemy, the looks off, the frame left alone.
function YouArt.FrameOff(fr)
	if not fr then return end
	YouArt.PaintPortrait(fr, 0, 1)
	if fr.extra then ns.RangeArrive.FrameFade(fr, NONE, false, 0) end
	YouArt.RingOff(fr)
end
end

-- The looks on now (but the chevron), worked out on each refresh, never per
-- frame: active[name] = true; activeIds: their style ids (the fades eased).
local active, activeIds = {}, {}
COPY.active = active
-- (What the new motion reads and draws with, Visions/RangeArrive.lua.)
ns.RangeArrive.Use({ S = S, Num = Num, LookColor = LookColor, K = K, TargetOf = TargetOf, Pair = Pair, Art = Art, Run = Run,
	GameArt = GameArt, Paint = YouArt.Paint, Eased = YouArt.Eased, OutAndBack = YouArt.OutAndBack,
	HaloPx = function() return 110 * Num("Halo", "Size", 0.3, 3) end })
local function Act(name) return active[name] == true end

local plateOf -- (the plate the holder hangs on now)
local placeError -- (the last anchoring error, for the test)
local function BarOf(plate)
	local uf = plate and plate.UnitFrame
	if not uf then return nil end
	return uf.healthBar or (uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar) or uf.name or uf
end
-- The plate's level box while it shows (not faded out by the Nameplate
-- page), else nil. Every frame while hung: two plain reads, no garbage.
local function LevelBoxOf(plate)
	local box = plate.UnitFrame and plate.UnitFrame.PlayerLevelDiffFrame
	if not box then return nil end
	local ok, shown = pcall(box.IsVisible, box)
	if not ok or not shown or (issecretvalue and issecretvalue(shown)) then return nil end
	local okA, a = pcall(box.GetAlpha, box)
	if not okA or type(a) ~= "number" or (issecretvalue and issecretvalue(a)) or a <= 0.05 then return nil end
	return box
end
local boxOf -- (the level box the holder reaches round now, or nil)
-- Whether the Nameplate Layout tab hangs the level box elsewhere or moves it
-- left: then it may not be right of the bar, and the holder stays on the bar.
-- (Per hang, not per frame: a few table reads.)
local function LevelBoxMovedOff()
	if not (ns.PlateLayoutActive and ns.PlateLayoutActive() and ns.PlateLayoutFor and ns.PlateLayoutPart) then return false end
	local kind = ns.PlateLayoutKindOf and ns.PlateLayoutKindOf("target")
	local part = ns.PlateLayoutPart(ns.PlateLayoutFor(kind), "level")
	if not part then return false end
	return part.to ~= nil or (tonumber(part.x) or 0) < 0
end
-- How far the beacon goes from the bar's middle back over the unit: the Layout
-- tab's own move of the bar (its Balanced or custom center, its Health bar
-- left or right), undone, in the holder's units. Every frame while hung (what's
-- shown moves a Balanced plate): table reads, the scales asked only when moved.
function YouArt.MidShift(plate)
	local dx = ns.PlateLayoutBarShift and ns.PlateLayoutBarShift(plate) or 0
	if dx == 0 then return 0 end
	local okU, us = pcall(plate.UnitFrame.GetEffectiveScale, plate.UnitFrame)
	local okP, ps = pcall(rig.plate.GetEffectiveScale, rig.plate)
	if not (okU and okP) or (issecretvalue and (issecretvalue(us) or issecretvalue(ps))) then return -dx end
	return ps > 0 and -dx * us / ps or -dx
end
-- The plate's own icons the arrows and the beacon clear (Visions/RangeMarks.lua's rows). Gives whether that moved anything.
function COPY.Rows(plate)
	local rows = rig.rows
	if not rows then
		rows = { over = 0, inLeft = 0 }
		rig.rows = rows
	end
	local over, left, inLeft, right = 0, nil, 0, nil
	if active.rangeLookBeacon and ns.RangePlateOver then over = ns.RangePlateOver(plate, rig.plate) end
	if active.rangeLookArrows and ns.RangePlateEnd then
		left, inLeft = ns.RangePlateEnd(plate, "left", rig.plate)
		right = ns.RangePlateEnd(plate, "right", rig.plate)
	end
	if rows.left == left and rows.right == right and rows.inLeft == inLeft and math.abs(rows.over - over) < 0.5 then return false end
	rows.over, rows.left, rows.inLeft, rows.right = over, left, inLeft, right
	return true
end
-- (One of a plate's rows changed size; the Layout tab moved something.)
function ns.RangeLooksRow(plate)
	if plate and plate == plateOf and COPY.Rows(plate) then Kick() end
end
function ns.RangeLooksPlateMoved()
	if not plateOf then return end
	plateOf = nil
	Kick()
end
-- Hangs the screen's holder on the target's plate; false with none (or locked).
local function Hang()
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
	-- (Reachable: not forbidden, and not refusing our code in a fight, known
	-- error region-refuses-tainted-code.)
	if not plate or not (ns.Reachable and ns.Reachable(plate)) then
		plateOf = nil
		return false
	end
	local box = LevelBoxOf(plate)
	if plate.UnitFrame then rig.midX = YouArt.MidShift(plate) end
	if plate == plateOf and box == boxOf then return true end
	local bar = BarOf(plate)
	if not bar then return false end
	local ok, err = pcall(PlacePlate, rig, bar, box and not LevelBoxMovedOff() and box or nil,
		plate.UnitFrame and plate.UnitFrame.HealthBarsContainer)
	if not ok then
		placeError = tostring(err)
		ns.Log("range", "looks: can't hang on the plate: " .. placeError)
		plateOf = nil
		return false
	end
	plateOf, boxOf = plate, box
	-- (The beacon over the plate's name, as the preview has it (its 14 px
	-- lift): on the bar's top it sat on the name, the user 2026-12-11 "the
	-- beacon ring overlaps the nameplate a bit", Range Vision lab
	-- beacon-*-live. The name's height read once per hang: a size can be read
	-- (rule forever.plate.health-fill-look); hidden, secret or none: none.)
	rig.beaconLift = YouArt.NameLift(plate)
	COPY.Rows(plate)
	return true
end
-- Whether the target's name is inside its bar: Cinematic's Name in bar, or the game's Modern and Block. (From the settings: a
-- plate's name refuses to say where it is, rule forever.plate.name-restricted; asked for its point, the marks stayed a bar
-- too high on retail, run q3dd3.)
function YouArt.NameInBar()
	if ns.PlateLayoutActive and ns.PlateLayoutActive() and ns.PlateLayoutFor and ns.PlateLayoutPart then
		local part = ns.PlateLayoutPart(ns.PlateLayoutFor(ns.PlateLayoutKindOf and ns.PlateLayoutKindOf("target")), "name")
		if part and part.inbar then return true end
	end
	local setup, styles = _G.NamePlateSetupOptions, _G.NamePlateConstants and _G.NamePlateConstants.NAME_ANCHOR_STYLES
	local inside = styles and styles.InsideHealthBar
	return type(inside) == "number" and setup ~= nil and setup.unitNameAnchorStyle == inside or false
end
function YouArt.NameLift(plate)
	local lift = 0
	local name = plate.UnitFrame and plate.UnitFrame.name
	-- (Inside the bar: nothing to clear.)
	if name and name.GetStringHeight and not YouArt.NameInBar() then
		local okS, shown = pcall(name.IsVisible, name)
		local okH, h = pcall(name.GetStringHeight, name)
		local secret = issecretvalue and ((okS and issecretvalue(shown)) or (okH and issecretvalue(h)))
		if okS and okH and not secret and shown and type(h) == "number" and h > 0 then lift = h + 3 end
	end
	return lift
end
-- A plate's bar, how high its name stands over it, and its right end: the level box, or the bar (Visions/RangeMarks.lua hangs
-- there too).
function ns.RangePlateBar(plate)
	local bar = BarOf(plate)
	return bar, YouArt.NameLift(plate), bar and not LevelBoxMovedOff() and LevelBoxOf(plate) or bar
end

-- ---------------------------------------------------------------------------
-- The camera: breathes (eases back while out of range, back to your zoom in
-- range) and leans (the game's enemy focus turn, eased up while out of
-- range, down in range; as Shoulder Cam's Turn to your target, skipped while
-- that's on). In a fight: untested.
-- ---------------------------------------------------------------------------
local breathedOut = false -- (the zoom you had before it eased back, or false)
local Breathe
do -- (its own block: the file is at Lua's 200 locals)
-- (Back to the zoom you had, not a fixed step in: run qa5fa, at the most
-- zoom the step out did nothing and the step in brought it 1.5 closer, 15.2
-- to 13.5.)
local function Zoom()
	local ok, zoom = pcall(GetCameraZoom)
	return ok and type(zoom) == "number" and zoom or nil
end
-- Its Speed: the game's zoom speed (cameraZoomSpeed) held at it while the
-- camera moves (Core's ns.SetHeldSpeed: yours noted, given back after), then
-- let go a moment after it gets there. 0: the game's own speed, nothing held.
local BREATHE_WHO, ZOOM_SPEED = "range:breathe", "cameraZoomSpeed"
local breatheHold -- (the latest hold's token: an older one's timer lets nothing go)
local function LetSpeedGo()
	if not breatheHold then return end
	breatheHold = nil
	ns.ReleaseSpeed(BREATHE_WHO, ZOOM_SPEED)
end
local function BreatheSpeed(distance)
	local speed = Num("Breathe", "Speed", 0, 50)
	if speed <= 0 or not (ns.SetHeldSpeed and ns.ReleaseSpeed) then return end
	ns.SetHeldSpeed(BREATHE_WHO, ZOOM_SPEED, speed)
	local token = {}
	breatheHold = token
	C_Timer.After(distance / speed + 0.4, function()
		if breatheHold == token then LetSpeedGo() end
	end)
end
-- Through our camera system (ns.CameraCall, "range"): one camera at a time,
-- never over your own zooming, the zoom guard watching, and never read as a
-- zoom of yours (called straight, it stopped our own cameras' zooms as your
-- wheel does: audit 2026-12-12). It goes on while you steer with the mouse.
-- The Cameras part left out: straight to the game. False: refused.
local CAMERA_WHO = "range"
ns.zoomWhileSteering[CAMERA_WHO] = true
ns.RegisterCamera(CAMERA_WHO, function() return breatheHold ~= nil end, function(what)
	if what == "zoom" then LetSpeedGo() end -- (you zoomed: your own zoom speed back at once)
end)
local function MoveZoom(name, distance)
	if not ns.ModuleLoaded("cameras") then
		BreatheSpeed(distance)
		if _G[name] then pcall(_G[name], distance) end
		return true
	end
	-- (Our zooms held: the view not claimed for nothing, over our other cameras.)
	if ns.ZoomGuardHolds and ns.ZoomGuardHolds() then return false end
	-- (The view claimed first: its Speed isn't set over another camera's own.)
	if not ns.ClaimCamera(CAMERA_WHO, true) then return false end
	BreatheSpeed(distance)
	if ns.CameraCall(CAMERA_WHO, name, distance) then return true end
	LetSpeedGo() -- (the zoom guard holds our zooms)
	return false
end
local breatheFar, breatheAt = 0, 0 -- (how far it went out, 0 when it stayed; and when)
-- Its way back refused (another camera, or our zooms held for up to a minute):
-- asked again four times a second, not by drawing every look each frame till
-- then. One timer at a time, one function. Fix card 2026-12-12-range-breathe-wait.md.
local BACK_EVERY = 0.25
local backWaits = false
local function BackAgain()
	backWaits = false
	if breathedOut then Kick() end
end
function Breathe(outNow)
	local want = outNow and active.rangeLookBreathe -- (outNow: the gate's, Draw)
	if want and not breathedOut then
		breathedOut, breatheFar, breatheAt = Zoom() or 0, 0, GetTime()
		local far = Num("Breathe", "Far", 0.2, 10)
		-- (At your farthest, or past it (a camera script's raised max given
		-- back): no move. Asked to go out from past it, the game snapped the
		-- camera in to it, 18.43 to 15, and left it there, run qb6b0. Nor in
		-- first person: it would throw you out of it.)
		local farthest = 15 * (tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1)
		if breathedOut < farthest - 0.05 and breathedOut > 0.5 and MoveZoom("CameraZoomOut", far) then
			breatheFar = far
		end
	elseif not want and breathedOut then
		local now = Zoom()
		-- (Never more than it went out, and nothing once you've zoomed
		-- yourself: your zoom stays. Before, one you made meanwhile was undone
		-- as you came into range. Audit 2026-12-12.)
		local back = now and math.min(breatheFar, now - breathedOut) or breatheFar
		if back > 0.05 and not (ns.PlayerZoomedSince and ns.PlayerZoomedSince(breatheAt))
			and not MoveZoom("CameraZoomIn", back) then
			if not backWaits then -- (another camera has the view: after it)
				backWaits = true
				C_Timer.After(BACK_EVERY, BackAgain)
			end
			return
		end
		breathedOut = false
	end
end
end

local LEAN = { enable = "test_cameraTargetFocusEnemyEnable", yaw = "test_cameraTargetFocusEnemyStrengthYaw",
	pitch = "test_cameraTargetFocusEnemyStrengthPitch" }
local leanShare, leanSaved = 0, nil
-- Your settings back at once (none held: nothing). Shoulder Cam asks it before
-- its own turn to your target starts: it would keep the lean's as yours.
function ns.RangeLeanOff()
	if not leanSaved then return end
	local yours = leanSaved
	leanSaved, LEAN.lastYaw, LEAN.lastPitch, leanShare = nil, nil, nil, 0
	pcall(SetCVar, LEAN.enable, yours[1] or "0")
	pcall(SetCVar, LEAN.yaw, yours[2] or "0.5")
	pcall(SetCVar, LEAN.pitch, yours[3] or "0.4")
end
local function Lean(outNow, elapsed)
	-- (Shoulder Cam's own turn to your target: the same settings, so it has
	-- them. Its switch alone, with Shoulder Cam off, kept this from leaning.)
	local mine = active.rangeLookLean and not (ns.ShoulderTurnsToTarget and ns.ShoulderTurnsToTarget())
	if not mine and not leanSaved then return false end -- (no camera look: nothing asked)
	if mine and not leanSaved then
		leanSaved = { GetCVar(LEAN.enable), GetCVar(LEAN.yaw), GetCVar(LEAN.pitch) }
		-- (The game's experimental camera warning kept quiet, as Shoulder Cam
		-- does; and both strengths at 0 before the focus goes on: yours, or the
		-- game's 0.5, turned the camera to an enemy in range. Audit 2026-12-12.)
		ns.QuietCameraWarning("Range Vision")
		pcall(SetCVar, LEAN.yaw, "0.00")
		pcall(SetCVar, LEAN.pitch, "0.00")
		LEAN.lastYaw, LEAN.lastPitch = "0.00", "0.00"
		pcall(SetCVar, LEAN.enable, "1")
	end
	local want = (mine and outNow) and 1 or 0 -- (outNow: the gate's, Draw)
	local before = leanShare
	local fade = math.max(0.05, Num("Lean", "Fade"))
	leanShare = Ease(leanShare, want, elapsed, want > leanShare and fade or fade * 0.75)
	if leanShare ~= before or not mine then
		-- (Written only when it moves a step of 0.02: each write of a test_
		-- setting prints a console line, 131 in run q8eba's ease.)
		local eased = leanShare * leanShare * (3 - 2 * leanShare)
		local yaw = ("%.2f"):format(math.floor(eased * Num("Lean", "Turn", 0, 1) / 0.02 + 0.5) * 0.02)
		local pitch = ("%.2f"):format(math.floor(eased * Num("Lean", "Tilt", 0, 1) / 0.02 + 0.5) * 0.02)
		if yaw ~= LEAN.lastYaw then pcall(SetCVar, LEAN.yaw, yaw) LEAN.lastYaw = yaw end
		if pitch ~= LEAN.lastPitch then pcall(SetCVar, LEAN.pitch, pitch) LEAN.lastPitch = pitch end
	end
	if not mine and leanShare == 0 then
		ns.RangeLeanOff()
		return false
	end
	-- (Still moving: easing, or on its way back to yours.)
	return leanShare ~= want or not mine
end

-- Self highlight (the tick): the game's own Self Highlight while your target
-- is out of range, as its style's parts pick (Circle, Outline, Icon); yours
-- back in range. Held through ns.ApplyCVarSet: your values saved in
-- savedCVars (put back at login if the game closed while held), and a change
-- you make meanwhile stands (playerWins). Writable in a fight (rule
-- forever.self-highlight.circle-is-gamepad-ring, run q6782). CineMode's
-- "Self highlight off" (Effects.lua) lets go while this holds
-- (ns.RangeSelfHighlightHeld). Decided once per draw: SetCVar only when it
-- takes hold, lets go, or its parts change.
local HIGHLIGHT = ns.CVarSet("Range Vision self highlight", "Range Vision, while your target is out of range", {
	playerWins = true,
	values = { findYourselfAnywhere = "1", findYourselfModeCircle = "1", findYourselfModeOutline = "0",
		findYourselfModeIcon = "0" },
})
local highlightHeld, highlightParts = false, nil
local PARTS = { "Circle", "Outline", "Icon" }
local PART_CVAR = { Circle = "findYourselfModeCircle", Outline = "findYourselfModeOutline", Icon = "findYourselfModeIcon" }
-- Its parts now, one string ("100": Circle only), or nil for none picked.
-- (Read as saved, not through Range Look Style's switch: since 2026-12-11 its
-- row's Look list picks them, and a part picked there draws whatever that
-- switch says. Its style page edits the same keys.)
local function Part(field)
	local db = ns.db
	local value = db and db["rangeLookSelfHighlight" .. field]
	if value == nil then value = DEFAULTS["rangeLookSelfHighlight" .. field] end
	return value and true or false
end
local function HighlightParts()
	local c, o, i = Part("Circle"), Part("Outline"), Part("Icon")
	if not (c or o or i) then return nil end
	return (c and "1" or "0") .. (o and "1" or "0") .. (i and "1" or "0")
end
local function SelfHighlight(want)
	local parts = want and active.rangeLookSelfHighlight and HighlightParts() or nil
	if parts and highlightHeld and parts ~= highlightParts then
		-- (Its parts changed while held: let go, then hold again with them.)
		ns.ApplyCVarSet(HIGHLIGHT, false)
		highlightHeld = false
	end
	if (parts ~= nil) == highlightHeld then return end
	if parts then
		for n, part in ipairs(PARTS) do HIGHLIGHT.values[PART_CVAR[part]] = parts:sub(n, n) end
		highlightHeld, highlightParts = true, parts
		-- (CineMode's off lets go first, so yours is what's saved under ours.)
		if ns.selfHighlightCVars then ns.ApplyCVarSet(ns.selfHighlightCVars, false) end
		ns.ApplyCVarSet(HIGHLIGHT, true)
	else
		highlightHeld, highlightParts = false, nil
		ns.ApplyCVarSet(HIGHLIGHT, false)
		-- (CineMode's rule decided again at its next pass, not up to 2 s later.)
		if ns.cvarsSeen then ns.cvarsSeen.at = -math.huge end
	end
end
function ns.RangeSelfHighlightHeld() return highlightHeld end

-- ---------------------------------------------------------------------------
-- Each frame, while a look is on and there's a target (or something's still
-- going away).
-- ---------------------------------------------------------------------------
local driver = CreateFrame("Frame")
local Wake
-- (The looks that read how many steps away you are, not just in or out:
-- with none of them on, Range Hint asks no other spell, ns.RangeLooksNeedSteps.)
-- (Not the reticle since 2026-12-04: its rows are in or out, not steps.)
-- (The ripple: its gap between rings, shorter the closer you are.)
-- (The arrows: a step closer per spell that reaches, as the brackets. The
-- beacon: only in or out.)
local SHOWS_STEPS = { rangeLookTrail = true, rangeLookBrackets = true, rangeLookArrows = true, rangeLookVignette = true,
	rangeLookLetterbox = true, rangeLookRippleYou = true, rangeLookMarch = true, rangeLookHalo = true,
	rangeLookFrameRing = true }
local PLATE_LOOKS = { "rangeLookBrackets", "rangeLookArrows", "rangeLookBeacon", "rangeLookClaws" }
local anyActive, needSteps, plateActive = false, false, false
local needStepsOf = {} -- [place] = a look of that place's shows steps
-- (Gives whether any look turned on or off: RangeLooksSettingsTick kicks the
-- looks only then. 2026-12-03.)
local function ComputeActive()
	local had = anyActive
	local changed = false
	anyActive, needSteps, plateActive = false, false, false
	wipe(activeIds)
	wipe(needStepsOf)
	for _, look in ipairs(LOOKS) do
		-- (A plate or frame look's row now: the first that picked it, else its base row.)
		local is = LOOK_IS[look]
		if is and COPY.of[is[1]] and STYLE_OF[look] then
			PLACE_OF_STYLE[STYLE_OF[look]] = COPY.Holder(look) or PLACE_OF_TAB[TAB_OF[look]]
		end
		-- (The spell icon: Range Hint's own mark, Visions/RangeHint.lua.)
		-- (And the icons and distances: Visions/RangeMarks.lua draws those.)
		local on = not (is and ns.RANGE_MARK_LOOKS[is[2]]) and On(look) or false
		local was = active[look]
		if (was or false) ~= on then changed = true end
		active[look] = on
		if on then
			anyActive = true
			if SHOWS_STEPS[look] then
				needSteps = true
				needStepsOf[PLACE_OF_STYLE[STYLE_OF[look]] or PLACE_OF_TAB[TAB_OF[look]]] = true
			end
			local id = STYLE_OF[look]
			if id then
				activeIds[#activeIds + 1] = id
				-- (Turned on with others already running: at its place, as when
				-- every look eased whether on or not.)
				if not was and had then live.kOf[id] = TargetOf(live, id) end
			end
		end
	end
	for _, look in ipairs(PLATE_LOOKS) do
		if active[look] then plateActive = true end
	end
	reticleOn = active.rangeLookReticle == true
	return changed
end
-- (place: that place's looks; nil: any.)
function ns.RangeLooksNeedSteps(place)
	if place then return needStepsOf[place] == true end
	return needSteps
end

-- The Settings tab's Test: a walk in, as stand-in steps over time, no target
-- needed (the nameplate looks still want one: they hang on its plate). Each
-- entry: steps, seconds. (Tools/range-looks-plan.md, the user 2026-12-02.)
local DEMO = { { 3, 1.6 }, { 2, 1.3 }, { 1, 1.3 }, { 0, 2.6 } }
local DEMO_TIME = 6.8
local function WalkSteps(t)
	for _, stage in ipairs(DEMO) do
		if t < stage[2] then return stage[1] end
		t = t - stage[2]
	end
	return nil
end
local demoAt -- (GetTime() it started, or nil)
local demoHold -- (the kit test's: the steps it's held at, or nil)
-- A pretend click up and to the right of you, its ring and line as a real
-- click's. reaches: as if your target were in range (true) or out. (Never
-- where the target's plate is: a nameplate can't be measured, rule
-- forever.plate.region-restricted; it did, run q9c83, Tools/errors/known.lua
-- range-click-test-plate-center.)
local DEMO_CLICKS = { { 0.3, false }, { 4.7, true }, past = 0 } -- (one table: the file's near Lua's 200 locals)
function DEMO_CLICKS.Pretend(reaches)
	local scale = UIParent:GetEffectiveScale()
	AddClick(Rig(), { x = UIParent:GetWidth() * 0.62 * scale, y = UIParent:GetHeight() * 0.62 * scale, age = 0,
		facing = Facing(), reaches = reaches == true })
end
-- The Test's clicks: one out of range as the walk starts, one once it's in
-- range, each only if Click's When plays it. (past: how many this Test is
-- past. Held still for a shot: none.)
function DEMO_CLICKS.Step()
	local due = DEMO_CLICKS[DEMO_CLICKS.past + 1]
	if not due or demoHold or not demoAt or GetTime() - demoAt < due[1] then return end
	DEMO_CLICKS.past = DEMO_CLICKS.past + 1
	if (active.rangeLookClickLine or active.rangeLookClickRing)
		and ns.RangeClickPlays(Choice(COPY.WhenKey(PLACE_OF_STYLE.Click or "Click")), due[2]) then
		DEMO_CLICKS.Pretend(due[2])
	end
end
local function DemoSteps()
	if not demoAt then return nil end
	if demoHold then return demoHold end
	local steps = WalkSteps(GetTime() - demoAt)
	if steps == nil then demoAt = nil end -- (over)
	return steps
end

-- One frame of the looks: what Range Hint says now (its state itself, read
-- only: no copy), eased, drawn. Gives whether anything still moves.
local NO_STATE = {}
local function Draw(elapsed)
	local st = ns.RangeHint and ns.RangeHint.Live and ns.RangeHint.Live() or NO_STATE
	-- (The master gate, Range Hint's kept answer: a live enemy, or nothing of
	-- the looks for the target. A friend, a corpse, none: as no target.)
	local foe = st.foe == true
	local hasTarget = foe
	local places = st.places
	local demo = DemoSteps()
	if demo then hasTarget = true end
	-- Each place its own answer (Visions/RangeHint.lua's places: its spell, its
	-- When): what its looks ease toward, its most steps, its coming in. The
	-- Test: every place the walk in.
	for i = 1, #RANGED_PLACES do
		local place = RANGED_PLACES[i]
		local pl = places and places[place]
		local target = 0
		if demo then
			target = demo
			live.maxStepsOf[place] = 3
		elseif foe and pl then
			target = pl.want or 0
			if (pl.stepsMax or 0) > 0 then live.maxStepsOf[place] = pl.stepsMax end
		end
		live.targetOf[place] = target
		if pl and pl.onPress then COPY.pressed[place] = pl.spell or COPY.pressed[place] else COPY.pressed[place] = nil end
	end
	-- (Under you's, for what's read as one: the reticle, the ripple's pulse,
	-- the halo, the tests.)
	live.target = live.targetOf.You
	live.maxSteps = live.maxStepsOf.You or live.maxSteps
	live.has, live.dt = hasTarget, elapsed
	if not hasTarget then live.rippleQueued = false end -- (no enemy: no arrival's ring still to come)
	local moving = Advance(live, elapsed, activeIds)
	-- Coming into range, each place by its own answer: after the frame's easing,
	-- as before (the one-shots start full this frame, rangelookssnap.lua).
	for i = 1, #RANGED_PLACES do
		local place = RANGED_PLACES[i]
		local pl = places and places[place]
		local isIn
		if demo then
			isIn = demo == 0
		elseif foe and pl and pl.reaches ~= nil then
			-- (Still up for its Show for at least: it comes in as the look goes.)
			isIn = pl.reaches == true and not pl.kept
		end
		if isIn ~= nil then
			-- (A look for going out has nothing to play coming in: it flashed up there, 2026-12-28.)
			if isIn and live.wasInOf[place] == false and (demo or pl.when ~= "leave") then Arrive(live, place) end
			live.wasInOf[place] = isIn
		elseif not hasTarget then
			live.wasInOf[place] = nil
		end
	end
	live.wasIn = live.wasInOf.You
	local r, g, b = Color()
	-- (Each place's Show in row: its own alpha. The Test: all.)
	-- (Each look by its own row's Show in: the table of that family, one alpha each.)
	local ya, ea, ca = COPY.youA, COPY.edgeA, COPY.clickA
	for id in pairs(ya) do ya[id] = demo and 1 or Shown(PLACE_OF_STYLE[id]) end
	for id in pairs(ea) do ea[id] = demo and 1 or Shown(PLACE_OF_STYLE[id]) end
	for id in pairs(ca) do ca[id] = demo and 1 or Shown(PLACE_OF_STYLE[id]) end
	local selfA = demo and 1 or Shown("Self")
	-- (Each plate and frame look by its own row: its Show in, its answer.)
	local pa, po, fa = COPY.plateA, COPY.plateOut, COPY.frameA
	for id in pairs(pa) do
		local row = PLACE_OF_STYLE[id]
		pa[id] = demo and 1 or Shown(row)
		po[id] = (live.targetOf[row] or 0) > 0
	end
	for id in pairs(fa) do fa[id] = demo and 1 or Shown(PLACE_OF_STYLE[id]) end
	Pulse(live, active.rangeLookRippleYou and TargetOf(live, "RippleYou") > 0 and ya.RippleYou > 0)
	local rg = Rig()
	DrawYou(rg, live, Act, ya, r, g, b)
	if plateActive and foe and Hang() then -- (the Test too: never on a friend's plate)
		rg.plate:Show()
		DrawPlate(rg, live, Act, pa, r, g, b, po)
	else
		if rg.plate:IsShown() then
			rg.plate:Hide()
			StopMotions(rg)
		end
		live.claw, live.clawing = nil, false -- (a slash cut short: over)
	end
	-- (Only for the live enemy it shows, as the plate's: a friend or a corpse
	-- targeted, its portrait is its own at once, not faded back.)
	local frameRing = active.rangeLookFrameRing
	local onFrame = foe and (frameRing or active.rangeLookFrameFade) and YouArt.LiveFrame() or nil
	if onFrame then
		YouArt.DrawFrame(onFrame, live, Act, fa, r, g, b)
	else
		YouArt.FrameOff(YouArt.frame)
	end
	DrawEdges(rg, live, Act, ea, r, g, b)
	ClicksAge(rg, elapsed)
	if demo then DEMO_CLICKS.Step() end
	DrawClick(rg, Act, ca, r, g, b)
	-- (The camera's two, each by its own row's answer and Show in.)
	local breatheOut = TargetOf(live, "Breathe") > 0 and (demo and 1 or Shown(PLACE_OF_STYLE.Breathe)) > 0 and foe
	local leanOut = TargetOf(live, "Lean") > 0 and (demo and 1 or Shown(PLACE_OF_STYLE.Lean)) > 0 and foe
	Breathe(breatheOut)
	-- (Its own row: its own answer and Show in. The Test's walk in shows it too.)
	SelfHighlight(live.targetOf.Self > 0 and selfA > 0 and (foe or demo ~= nil))
	local leaning = Lean(leanOut, elapsed)
	return moving or leaning or demoAt ~= nil or (live.clawing and active.rangeLookClaws) or live.rippleYou > 0 or live.flash > 0 or live.flashYou > 0
		or (frameRing and live.flashFrame > 0) or ClicksFlying(rg) -- (the reticle's lock: Advance's moving, ReticleStep)
end

-- Each frame only while something moves (a fade, a ripple, the flash, the
-- click line, the lean, the Test); then it rests till Range Hint's answer,
-- your target, its plate, the mark's frame or a setting changes (Kick).
-- (Before: every frame while you had a target, in range or not, standing
-- still: 0.053 ms and 110 KB a second, run q800f.) Its loop is set once and
-- runs while the driver frame is shown: ns.SetOnUpdate makes a new wrapper
-- each time it's set, garbage at every start.
local running = false
local drawn = 0 -- (frames drawn: the perf test)
-- (The ripple's gap between rings, out of range: rested, not drawn each
-- frame; a timer wakes it for the next ring. One function, no closure: an
-- older timer finds pulseAt moved on and does nothing.)
local pulseAt
local function PulseDue()
	if not pulseAt or GetTime() < pulseAt - 0.02 then return end
	pulseAt = nil
	live.pulseIn = 0
	if Kick then Kick() end
end
local function OnUpdate(_, elapsed)
	drawn = drawn + 1
	-- (Woken in a gap by something else: the ring still due when it was.)
	if pulseAt then
		live.pulseIn = math.max(0, pulseAt - GetTime())
		pulseAt = nil
	end
	if Draw(elapsed) then return end
	-- (At rest. With no live enemy targeted, nothing of it left on screen.)
	if not (ns.RangeTargetOK and ns.RangeTargetOK()) then
		HidePlate()
		HideEdge()
		YouArt.FrameOff(YouArt.frame)
	end
	running = false
	driver:Hide()
	if live.pulseIn > 0 and active.rangeLookRippleYou then
		pulseAt = GetTime() + live.pulseIn
		C_Timer.After(live.pulseIn, PulseDue)
	end
end
-- (The loop stopped for errors, Diagnostics.lua's safety stop: nothing of
-- it left on screen, your camera's lean settings back.)
local function ClearLooks()
	running = false
	driver:Hide()
	SelfHighlight(false)
	YouArt.FrameOff(YouArt.frame)
	if rig then
		HidePlate()
		HideEdge()
		for _, list in ipairs({ rig.pips, rig.ringYou }) do
			for _, t in ipairs(list) do t:SetAlpha(0) end
		end
		ClicksOff(rig, true)
		HideReticle(rig)
		YouArt.Hide(rig)
		rig.trailLit, rig.ringYouLit, rig.clickLit, rig.retLit = false, false, false, false
		live.retTop, live.retLock, live.retLockV, live.retGlow = 0, 0, 0, 0
		live.rippleQueued = false
		ns.RangeArrive.Clear(live)
	end
	ns.RangeLeanOff()
end
ns.SetOnUpdate(driver, OnUpdate, ClearLooks)
driver:Hide()
function Kick()
	if running or not (anyActive or breathedOut or leanSaved or demoAt or highlightHeld) then return end
	running = true
	-- (Stopped by an error: set again.)
	if not driver:GetScript("OnUpdate") then ns.SetOnUpdate(driver, OnUpdate, ClearLooks) end
	driver:Show()
end
ns.RangeLooksKick = Kick

local Listen -- (below: the looks' own events, only those the looks on need)
-- (Settings kept between draws only with no settings window open: one open,
-- they're read afresh each draw, as before.)
local function SettingsOpen()
	if ns.OurSettingsShown and ns.OurSettingsShown() then return true end
	local studio = _G.CinematicStyleStudio
	return studio and studio:IsShown() or false
end
function Wake()
	-- (A refresh: the settings may have changed.)
	caching = not SettingsOpen()
	wipe(cache)
	local hadSteps = needSteps
	ComputeActive()
	if Listen then Listen() end
	if needSteps ~= hadSteps and ns.RangeHintRecheck then ns.RangeHintRecheck() end
	-- (The camera still on its way back, or its lean's settings still ours: the looks are over all the same. Kept, one that was up
	-- flashed as Range Vision came on again, with no target: 2026-12-28.)
	if not anyActive and not demoAt then
		SelfHighlight(false) -- (every look off: yours back)
		YouArt.FrameOff(YouArt.frame)
		running = false
		driver:Hide()
		if rig then
			HidePlate()
			HideEdge()
			for _, t in ipairs(rig.pips) do t:SetAlpha(0) end
			for _, t in ipairs(rig.ringYou) do t:SetAlpha(0) end
			-- (A line in flight too: turned off within a second of a click, it
			-- stayed on screen as it was. Audit 2026-12-12.)
			ClicksOff(rig, true)
			HideReticle(rig)
			YouArt.Hide(rig)
			rig.trailLit, rig.ringYouLit, rig.retLit = false, false, false
		end
		wipe(live.kOf)
		wipe(live.wasInOf)
		ns.RangeArrive.Clear(live)
		live.flash, live.flashYou, live.flashFrame, live.fill = 0, 0, 0, 1
		live.rippleQueued = false
		live.wasIn,live.reticle, live.rippleYou, live.pulseIn = nil, 0, 0, 0
		live.retTop, live.retLock, live.retLockV, live.retGlow = 0, 0, 0, 0
		live.claw, live.clawDone, live.clawing = nil, nil, false
		plateOf = nil
		Kick() -- (only for the camera's way back)
		return
	end
	plateOf = nil -- (hung again: a new target's plate)
	-- (The target frame's ring made ahead, out of fights: turned on mid-fight,
	-- it's made the first time it's due after it.)
	if active.rangeLookFrameRing then
		local fr = YouArt.LiveFrame()
		if fr then YouArt.ReadyRing(fr) end
	end
	Kick()
end
ns.RangeLooksRefresh = Wake
-- Another target: no side of the range to have come in from (RangeHint.lua's
-- NewTarget), so no arrival plays for an enemy already in range. One still playing on the last enemy's plate or portrait ends
-- there, and the claws are due again (2026-12-28: it played on on the new one, and the claws never did).
function ns.RangeLooksNewTarget()
	wipe(live.wasInOf)
	live.wasIn, live.rippleQueued = nil, false
	live.claw, live.clawDone, live.clawing = nil, nil, false
	wipe(live.flashOf)
	live.flash, live.flashFrame = 0, 0
	for id in pairs(COPY.arrives) do
		local base = COPY.base[PLACE_OF_STYLE[id]]
		if live.arr[id] and (base == "Plate" or base == "Frame") then
			live.arr[id], live.from[id] = nil, nil
			if (live.hold[id] or 0) == 0 then live.m[id], live.tone[id] = nil, nil end
		end
	end
end
-- (Range Hint's slow watch: with a settings window open every quarter
-- second, else once a second: settings read afresh, the looks drawn once.)
-- (The looks woken only when that changed what's on (a look turned on or
-- off), a settings window is open (a color or size being picked: drawn as it
-- changes, as before), or the settings were bumped since (a profile, a theme).
-- It woke them each second, one frame drawn each time with nothing changed:
-- 2026-12-03, the rest sleep. ns.perfOld.rangeKick: each tick, as before.)
local kickStamp = -1
-- (And a setting the looks on read, changed with no bump and no window open
-- (a /run CinematicDB...): the looks' style settings (marks, own color,
-- Corner, Feather...) and the tabs' choices (the trail's shape) compared,
-- in this same once-a-second tick, with the values kept from the last one;
-- drawn within the second, as the old every-tick draw did. Only the looks
-- on: about 10 keys each, read through Range Hint Style as a draw reads
-- them, into one kept table; no table or string made. The user's call,
-- 2026-12-03.)
local STYLE_KEYS = {} -- [style id] = its settings' keys, joined once
for id, def in pairs(STYLE) do
	local p, list = "rangeLook" .. id, {}
	if def[1] ~= false then
		for _, field in ipairs({ "Own", "R", "G", "B", "Alpha" }) do list[#list + 1] = p .. field end
	end
	list[#list + 1] = p .. "Fade"
	for field in pairs(def[2]) do list[#list + 1] = p .. field end
	STYLE_KEYS[id] = list
end
local kept = {} -- [key] = its value at the last tick (NONE: nil)
local function Kept(key, value)
	if value == nil then value = NONE end
	if kept[key] == value then return false end
	kept[key] = value
	return true
end
local function StyleMoved()
	local moved = false
	for _, choice in ipairs(CHOICES) do
		if Kept(choice.key, Choice(choice.key)) then moved = true end
	end
	for _, id in ipairs(activeIds) do
		for _, key in ipairs(STYLE_KEYS[id]) do
			if Kept(key, Read(key)) then moved = true end
		end
	end
	return moved
end
function ns.RangeLooksSettingsTick()
	local open = SettingsOpen()
	caching = not open
	wipe(cache)
	local hadSteps = needSteps
	local changed = ComputeActive()
	if Listen then Listen() end
	if needSteps ~= hadSteps and ns.RangeHintRecheck then ns.RangeHintRecheck() end
	local stamp = ns.settingsStamp or 0
	local moved = StyleMoved()
	if changed or moved or open or stamp ~= kickStamp or (ns.perfOld and ns.perfOld.rangeKick) then
		kickStamp = stamp
		if not running then
			ns.NoteLoopWake("Range looks", changed and "a look on or off" or moved and "a look's setting" or "settings")
		end
		Kick()
	end
end

-- The click: where the mouse last went down (GLOBAL_MOUSE_DOWN), taken as
-- the click on the nameplate when the target changes within CLICK_WINDOW of
-- it. Tab, a gamepad or soft targeting: no press just before, no line. (Not
-- "is the target the unit under the mouse": at the change it read false
-- every time, rule retail.target.tab-no-hook.)
-- Clicking the enemy you already have (the user, 2026-12-04: "each time you
-- click an enemy, not just the first time"): no target change, so the press
-- itself is asked whether the mouse is on your target (read at the press: by
-- the target change the game has let go of it), and the line plays when that
-- button comes back up within CLICK_WINDOW, the mouse still within CLICK_SLOP
-- of where it went down. Held to turn the camera: no line.
local listening = {} -- [event] = heard now
do
local CLICK_WINDOW = 0.5 -- (a block of its own: the file's near Lua's 200 locals)
local CLICK_SLOP = 12 -- (screen pixels)
local lastDown -- { t, x, y, button, onTarget, drawn }
ns.rangeClickProbe = {} -- (the kit test: what the last target change saw)
local function ClickLooksOn() return On("rangeLookClickLine") or On("rangeLookClickRing") end
-- One click on an enemy's plate: your target's range asked once, as you click
-- (Click's own spell), and Click's When says whether it plays. No answer yet
-- (a target new this instant): asked again up to ASK_MOST times, ASK_EVERY
-- apart. Every click: drawn at once, its color then filled in. While out,
-- While in: drawn when the answer comes, or not at all.
-- Cost: one table a click, as before, and one range question; the waits only
-- with no answer. probe: the kit test's (what was asked, when, what it got).
local ASK_EVERY, ASK_MOST = 0.05, 5
local asking -- the click still waiting for its answer, or nil
local asks = 0
-- The rows that hold the click's line and its ring now (nil: none), and whether
-- each plays for the answers it has: the click's line and ring are each played
-- by their own row's When (rangePlaceWhenClick, Click2...).
local function ClickRows() return COPY.Holder("rangeLookClickLine"), COPY.Holder("rangeLookClickRing") end
local function Decide(click)
	local lr, rr = click.rowL, click.rowR
	click.line = lr ~= nil and ns.RangeClickPlays(Choice(COPY.WhenKey(lr)), click.reaches)
	click.ring = rr ~= nil and ns.RangeClickPlays(Choice(COPY.WhenKey(rr)), click.reachesRing)
	return click.line or click.ring
end
local function AskAgain()
	local click = asking
	if not click then return end
	if not UnitExists("target") or (ns.RangeTargetWhyNot and ns.RangeTargetWhyNot()) then
		asking = nil
		return
	end
	asks = asks + 1
	local probe = click.probe
	probe.asks = asks + 1
	local lr, rr = click.rowL, click.rowR
	local reachesL, reachesR = click.reaches, click.reachesRing
	if lr and reachesL == nil then reachesL = ns.RangeClickAnswer(lr) end
	if rr and reachesR == nil then
		if rr == lr then reachesR = reachesL else reachesR = ns.RangeClickAnswer(rr) end
	end
	local missing = (lr and reachesL == nil) or (rr and reachesR == nil)
	if missing and asks < ASK_MOST then
		C_Timer.After(ASK_EVERY, AskAgain)
		return
	end
	asking = nil
	click.reaches, click.reachesRing = reachesL, reachesR
	probe.reaches = reachesL
	if lr == nil and rr then click.reaches = reachesR end
	local plays = Decide(click)
	if not probe.drawn and plays then
		AddClick(Rig(), click)
		probe.drawn = true
		Kick()
	end
end
local function PlayClick(press, probe)
	local lr, rr = ClickRows()
	local reachesL, spellL, reachesR, spellR
	if lr then reachesL, spellL = ns.RangeClickAnswer(lr) end
	if rr then
		if rr == lr then reachesR, spellR = reachesL, spellL else reachesR, spellR = ns.RangeClickAnswer(rr) end
	end
	local reaches, spell = reachesL, spellL
	if lr == nil then reaches, spell = reachesR, spellR end
	probe.when, probe.reaches, probe.spell, probe.asks = Choice(COPY.WhenKey(lr or rr or "Click")), reaches, spell, 1
	local click = { x = press.x, y = press.y, age = 0, facing = Facing(), reaches = reaches, reachesRing = reachesR,
		rowL = lr, rowR = rr, probe = probe }
	asking = nil -- (an older one still waiting: this one's instead)
	if (lr and reachesL == nil and spellL) or (rr and reachesR == nil and spellR) then
		asking, asks = click, 0
		C_Timer.After(ASK_EVERY, AskAgain)
	end
	if not Decide(click) then return end
	AddClick(Rig(), click)
	probe.drawn = true
	Kick()
end
local function TargetClicked()
	local now = GetTime()
	local fresh = lastDown and now - lastDown.t <= CLICK_WINDOW
	local okM, over = pcall(UnitIsUnit, "mouseover", "target")
	ns.rangeClickProbe = { downAge = lastDown and (now - lastDown.t) or false, button = lastDown and lastDown.button,
		mouseover = okM and ns.Flag and ns.Flag(over) or false, drawn = false }
	-- (The master gate, asked fresh: this event may come before Range Hint's
	-- check. A dead mob's plate or a friend clicked, no line. The user,
	-- 2026-12-03: "click line is working on dead targets".)
	local whyNot = ns.RangeTargetWhyNot and ns.RangeTargetWhyNot()
	ns.rangeClickProbe.whyNot = whyNot or false
	if not (fresh and not whyNot and UnitExists("target") and ClickLooksOn()) then
		return
	end
	lastDown.drawn = true -- (this press is spent, played or not)
	PlayClick(lastDown, ns.rangeClickProbe)
end
-- The button back up after a press on the target you already had.
ns.rangeReclickProbe = {} -- (the kit test: what the last press on your target saw)
local function TargetReclicked(button)
	local press = lastDown
	if not (press and press.onTarget and not press.drawn and not press.up and press.button == button) then return end
	press.up = true -- (one line a press)
	local x, y = GetCursorPosition()
	local age, moved = GetTime() - press.t, math.max(math.abs(x - press.x), math.abs(y - press.y))
	local whyNot = ns.RangeTargetWhyNot and ns.RangeTargetWhyNot()
	local probe = ns.rangeReclickProbe
	probe.upAge, probe.moved, probe.button, probe.whyNot, probe.drawn = age, moved, button, whyNot or false, false
	if age > CLICK_WINDOW or moved > CLICK_SLOP or whyNot or not UnitExists("target") or not ClickLooksOn() then
		return
	end
	press.drawn = true
	PlayClick(press, probe)
	if probe.drawn then probe.count = (probe.count or 0) + 1 end
end

-- Its own events, only while a look that needs them is on (the user,
-- 2026-12-02: off means it does nothing): the mouse and the target change
-- for the click line, the plates coming and going for the nameplate looks.
-- (Range Hint wakes the rest: a new target, entering the world, a refresh.)
local events = CreateFrame("Frame")
local function Hear(event, on)
	if (listening[event] or false) == on then return end
	listening[event] = on
	if on then
		pcall(events.RegisterEvent, events, event)
	else
		events:UnregisterEvent(event)
	end
end
function Listen()
	local click = active.rangeLookClickLine == true or active.rangeLookClickRing == true
	Hear("GLOBAL_MOUSE_DOWN", click)
	Hear("GLOBAL_MOUSE_UP", click)
	Hear("PLAYER_TARGET_CHANGED", click)
	Hear("NAME_PLATE_UNIT_ADDED", plateActive)
	Hear("NAME_PLATE_UNIT_REMOVED", plateActive)
end
local down = {} -- (lastDown: one table, filled at each press)
ns.rangeLastPress = down -- (the kit test: what the last press saw)
events:SetScript("OnEvent", function(_, event, unit)
	if event == "GLOBAL_MOUSE_DOWN" then
		local x, y = GetCursorPosition()
		down.t, down.x, down.y, down.button = GetTime(), x, y, unit
		-- (Is the mouse on the target you already have? Secret or no answer: no.)
		local ok, over = pcall(UnitIsUnit, "mouseover", "target")
		down.onTarget = ok and ns.Flag and ns.Flag(over) == true or false
		down.drawn, down.up = false, false
		lastDown = down
		return
	end
	if event == "GLOBAL_MOUSE_UP" then
		TargetReclicked(unit)
		return
	end
	if event == "PLAYER_TARGET_CHANGED" then
		TargetClicked()
		return
	end
	-- (A plate came or went: only the target's matters.)
	-- (The answer can be secret, where the game hides who's who: then it may be
	-- the target's, hung afresh. Fix card 2026-12-12-range-plate-secret.md.)
	if not (unit and UnitIsUnit) then return end
	local ok, same = pcall(UnitIsUnit, unit, "target")
	if ok and (issecretvalue and issecretvalue(same) or ns.Flag(same)) then
		plateOf = nil
		Kick()
	end
end)
end
ComputeActive()
Listen()

-- ---------------------------------------------------------------------------
-- A look's preview (Range Look Style): a small stage with you, a target's
-- nameplate and the screen's edges, playing the walk in over and over (3, 2,
-- 1 steps out, then in range) with that look, drawn by the rig code above.
-- look: the look's name (rangeLookTrail, rangeLookRippleYou ...). The camera's
-- two can't be shown on a stage: it says so (their Test plays on your camera).
-- ---------------------------------------------------------------------------
function ns.RangeLookPreview(parent, width, look)
	local L = ns.L
	local stage = CreateFrame("Frame", nil, parent)
	stage:SetSize(width, 170)
	stage:SetClipsChildren(true)
	if ns.StyleScene then ns.StyleScene(stage, 0.6) end
	local caption = stage:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	caption:SetText(L["Preview"])
	caption:SetPoint("TOPLEFT", 6, -5)
	caption.searchSkip = true
	-- You: a figure low in the middle; the target: a nameplate up and right.
	local figure = stage:CreateTexture(nil, "ARTWORK")
	figure:SetColorTexture(0.24, 0.28, 0.33, 1)
	figure:SetSize(14, 34)
	figure:SetPoint("BOTTOM", stage, "BOTTOM", 0, 42)
	local feet = CreateFrame("Frame", nil, stage)
	feet:SetSize(1, 1)
	feet:SetPoint("CENTER", figure, "BOTTOM", 0, -16)
	local bar = CreateFrame("Frame", nil, stage)
	bar:SetSize(96, 7)
	bar:SetPoint("TOP", stage, "TOP", 70, -48)
	local fill = bar:CreateTexture(nil, "ARTWORK")
	fill:SetAllPoints()
	fill:SetColorTexture(0.77, 0.16, 0.16, 1)
	local name = stage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	name:SetText(L["Gnarlpine Warrior"])
	name:SetPoint("BOTTOM", bar, "TOP", 0, 3)
	local mob = stage:CreateTexture(nil, "ARTWORK")
	mob:SetColorTexture(0.48, 0.35, 0.27, 1)
	mob:SetSize(10, 22)
	mob:SetPoint("TOP", bar, "BOTTOM", 0, -40)
	local pr = MakeRig({ you = feet, plate = stage, edge = stage, height = function() return stage:GetHeight() end,
		width = function() return stage:GetWidth() end })
	PlacePlate(pr, bar)
	-- (The preview's name sits over its bar, not in it as on a plate: the
	-- beacon above the name, run qc4e3's shot had it on the name.)
	pr.beaconLift = 14
	pr.plate:Show()
	-- (The target frame, only for its own two looks: made the first time.)
	local small
	local function OnFrame() return look == "rangeLookFrameFade" or look == "rangeLookFrameRing" end
	local function ShowSmall()
		if OnFrame() and not small and ns.VisionPreviewUnit then
			small = YouArt.SmallFrame(stage, 58)
			small:SetPoint("TOPLEFT", stage, "TOPLEFT", 24, -44)
			stage.small = small
		end
		if small then small:SetShown(OnFrame()) end
	end
	ShowSmall()
	local note =stage:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	note:SetPoint("CENTER", stage, "CENTER", 0, 10)
	note:SetText(L["Plays on your own camera: use Test."])
	note:SetShown(look == "rangeLookBreathe" or look == "rangeLookLean")
	local st = NewState()
	st.maxSteps = 3
	-- (Each look's preview draws it alone. Click's ("rangeLookClick", one style
	-- page since 2026-12-12): its line and ring as your settings have them, a
	-- Tracer with no line picked; the line or the ring alone: the Range Vision
	-- lab. The bar clicked twice each walk in: out of range, then in.)
	local function Want(name2)
		if look ~= "rangeLookClick" then return name2 == look end
		if name2 == "rangeLookClickLine" then return Choice("rangeLookClick") ~= "ring" end
		return name2 == "rangeLookClickRing" and (Choice("rangeLookClick") == "ring" or RingShown())
	end
	local function Clicks() return look == "rangeLookClick" or look == "rangeLookClickLine" or look == "rangeLookClickRing" end
	local clicks = Clicks()
	-- (Its own clock, the walk's place: moved by the frames, or by Seek.)
	local clock = 0
	local CLICK_AT, CLICK_IN_AT = DEMO_CLICKS[1][1], DEMO_CLICKS[2][1] -- (each walk in, its bar clicked this far in)
	-- (The Range Vision lab's walk, Tools/style-lab/range_dump.lua: steps out
	-- by its clock, nil in game. Its clicks come from LabClick, not CLICK_AT.)
	local labWalk
	local function Update(elapsed)
		-- (A preview shows a setting as it's changed: read afresh, never kept.)
		local kept = caching
		caching = false
		local before = clock % DEMO_TIME
		clock = clock + elapsed
		local now = clock % DEMO_TIME
		ClicksAge(pr, elapsed)
		if clicks and not labWalk and (now >= CLICK_AT and (before < CLICK_AT or now < before)) then
			AddClick(pr, { from = bar, age = now - CLICK_AT, reaches = false })
		elseif clicks and not labWalk and now >= CLICK_IN_AT and before < CLICK_IN_AT then
			AddClick(pr, { from = bar, age = now - CLICK_IN_AT, reaches = true })
		end
		local steps = labWalk and labWalk(clock) or WalkSteps(clock % DEMO_TIME) or 0
		st.target = steps
		Advance(st, elapsed)
		if steps == 0 and st.wasIn == false then Arrive(st) end
		Pulse(st, look == "rangeLookRippleYou" and steps > 0)
		st.wasIn = steps == 0
		local r, g, b = Color()
		DrawYou(pr, st, Want, 1, r, g, b)
		DrawPlate(pr, st, Want, 1, r, g, b, steps > 0)
		if small and OnFrame() then YouArt.DrawFrame(small.rig, st, Want, 1, r, g, b) end
		DrawEdges(pr, st, Want, 1, r, g, b)
		DrawClick(pr, Want, 1, r, g, b)
		caching = kept
	end
	stage:SetScript("OnUpdate", function(_, elapsed) Update(elapsed) end)
	stage.Step = Update -- (the perf test: one frame of this look's draw)
	function stage:Refresh() end -- (it reads the settings each frame)
	-- Jumps the walk to t seconds in (0 to 6.8: three steps out from 0, in
	-- range from 4.2), drawn as it would be then: the 1.5 s before it played
	-- at once, so fades and one-shots are where they'd be. (The kit test: two
	-- moments a look, not 7 s of watching, the user 2026-12-02.)
	function stage:Seek(t)
		ClicksOff(pr)
		st = NewState()
		st.maxSteps = 3
		clock = math.max(0, t - 1.5)
		st.wasIn = WalkSteps(clock) == 0
		-- (Played up to t exactly: 30 steps from 0 ran on to 1.5 s whatever t
		-- was, past the click line's half-second streak, run q4cd5.)
		local steps = math.floor((t - clock) / 0.05 + 0.5)
		for _ = 1, steps do Update(0.05) end
	end
	-- The lab: its own walk from now (walk(seconds) gives the steps out), a
	-- fresh state; and a click on the plate now, as a press in game makes one.
	function stage:LabDrive(walk)
		labWalk, clock = walk, 0
		ClicksOff(pr)
		st = NewState()
		st.maxSteps = 3
		st.wasIn = walk and walk(0) == 0 or nil
	end
	function stage:LabClick() AddClick(pr, { from = bar, age = 0, reaches = st.target == 0 }) end
	stage.walkIn = 4.2 -- (when the walk comes into range)
	stage.clickAt = CLICK_AT
	function stage:SetLook(new)
		look = new
		clicks = Clicks()
		ShowSmall()
		note:SetShown(look == "rangeLookBreathe" or look == "rangeLookLean")
	end
	stage.rig = pr
	return stage
end

-- ---------------------------------------------------------------------------
-- The Look picker's pictures (2026-12-12, the user: "some of the under you
-- icons for range vision look a little cheap": one 20 px piece each, the
-- reticle half its top row squeezed square). Under you's and Nameplate's
-- looks as a small still scene, laid out as the look is in game.
-- ns.MakeRangeLookScene(parent): a frame, 64 x 36; scene:Draw(look, art)
-- draws it (look: its list's value; art: its saved art, or the spell's icon
-- for "spell") and says whether there was anything to draw.
-- Cost: textures made as a scene first needs them and kept; drawn again only
-- when its look or art changed; nothing per frame (the portrait ring moves by
-- the game's own animation, while it's on screen).
-- ---------------------------------------------------------------------------
-- (A function of its own, run once: the module's is at Lua's 200 locals.)
(function()
-- (The mark's default color, so a look starts as its picture.)
local GOLD = { DEFAULTS.rangeHintR, DEFAULTS.rangeHintG, DEFAULTS.rangeHintB }
local TINT = { GOLD[1], GOLD[2], GOLD[3] } -- (the look's color now, as it's drawn)
local SIGNS = { { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } } -- (corners: across, up)
-- The scene's next texture, ours (two layers: a core and its rim) or the
-- game's (plain), each kind its own kept list.
local function Next(scene, ours)
	local list = ours and scene.ours or scene.game
	local n = list.used + 1
	list.used = n
	local t = list[n]
	if not t then
		t = scene:CreateTexture(nil, "ARTWORK")
		if ours then t = Pair(t) end
		list[n] = t
	end
	if not ours then -- (Bar's are behind; a line was turned)
		t:SetDrawLayer("ARTWORK")
		t:SetDesaturated(false)
		if t.SetRotation then t:SetRotation(0) end
	end
	t:ClearAllPoints()
	t:SetTexCoord(0, 1, 0, 1)
	t:Show()
	return t
end
local function Ours(scene, name, w, h, x, y, alpha, l, r, top, bottom)
	local t = Next(scene, true)
	t:SetTexture(Art(name))
	if l then t:SetTexCoord(l, r, top, bottom) end
	t:SetSize(w, h)
	t:SetPoint("CENTER", scene, "CENTER", x, y)
	t:SetVertexColor(TINT[1], TINT[2], TINT[3])
	t:SetAlpha(alpha or 1)
	return t
end
-- (px: its longest side, its own proportions kept; flat: squashed as Halo's.
-- fx, fy: -1 flips it across, up and down.)
local function Game(scene, art, px, x, y, alpha, flat, fx, fy)
	local t = Next(scene, false)
	YouArt.Paint(t, art)
	if fx == -1 or fy == -1 then
		local l, r, top, bottom = art.l, art.r, art.t, art.b
		if fx == -1 then l, r = r, l end
		if fy == -1 then top, bottom = bottom, top end
		t:SetTexCoord(l, r, top, bottom)
	end
	local w, h = math.max(1, art.w), math.max(1, art.h)
	if art.up then w, h = h, w end
	if flat then w, h = 1, flat end
	local s = px / math.max(w, h)
	t:SetSize(w * s, h * s)
	t:SetPoint("CENTER", scene, "CENTER", x, y)
	local tint = scene.tinted and not art.own -- (its Tint on: the color over its shading)
	t:SetDesaturated(tint or false)
	t:SetVertexColor(tint and TINT[1] or 1, tint and TINT[2] or 1, tint and TINT[3] or 1)
	t:SetAlpha(alpha or 1)
	return t
end
-- (A plate's bar, for the looks round one.)
local WHITE = "Interface\\Buttons\\WHITE8X8"
local function Block(scene, w, h, x, y, r, g, b, a)
	local t = Next(scene, false)
	t:SetBlendMode("BLEND")
	t:SetTexture(WHITE)
	t:SetVertexColor(r, g, b)
	t:SetAlpha(a or 1)
	t:SetSize(w, h)
	t:SetPoint("CENTER", scene, "CENTER", x, y)
	return t
end
-- (One of the game's or our own files, whole.)
local function File(scene, file, w, h, x, y, a, add)
	local t = Next(scene, false)
	t:SetBlendMode(add and "ADD" or "BLEND")
	t:SetTexture(file)
	t:SetVertexColor(TINT[1], TINT[2], TINT[3])
	t:SetAlpha(a or 1)
	t:SetSize(w, h)
	t:SetPoint("CENTER", scene, "CENTER", x, y)
	return t
end
-- (Click's lines: from the enemy up right to you down left, glowing at its head.)
local function Streak(scene, thick, head)
	local line = File(scene, BEAM, 60, thick, 0, 0, 1, true)
	if line.SetRotation then line:SetRotation(math.rad(22)) end
	File(scene, GLOW, head, head, -24, -10, 1, true)
end
-- (A screen: its frame, and what's in it.)
local function Screen(scene, w, h, x, y, a)
	for i = -1, 1, 2 do
		Block(scene, w, 1.5, x, y + i * h / 2, TINT[1], TINT[2], TINT[3], a)
		Block(scene, 1.5, h, x + i * w / 2, y, TINT[1], TINT[2], TINT[3], a)
	end
end
local function Bar(scene, w, y)
	for i = 1, 2 do
		local t = Next(scene, false)
		t:SetBlendMode("BLEND")
		t:SetDrawLayer(i == 1 and "BACKGROUND" or "BORDER")
		t:SetTexture("Interface\\Buttons\\WHITE8X8")
		t:SetVertexColor(i == 1 and 0 or 0.77, i == 1 and 0 or 0.16, i == 1 and 0 or 0.16)
		t:SetAlpha(1)
		t:SetSize(i == 1 and w + 2 or w, i == 1 and 8 or 6)
		t:SetPoint("CENTER", scene, "CENTER", 0, y)
	end
end
-- (March's arrows, px: by how much of its art each one fills. The tutorial
-- chevron is a thin band in a 64 px square: at 14 px it was a speck, run qa519.)
local MARCH_PX = { tutorial = 22, cursor = 18, waypoint = 14, pageup = 15, target = 12 }
local DRAW = {
	["trail:dots"] = function(scene)
		for i = 1, 3 do Ours(scene, "dot_normal", 37 - 4 * i, 37 - 4 * i, 0, -23 + 12 * i, 1.3 - 0.3 * i) end
	end,
	["trail:chevrons"] = function(scene)
		for i = 1, 3 do Ours(scene, "chevron_normal", 26, 26, 0, -21 + 10 * i, 1.3 - 0.3 * i, 0, 1, 1, 0) end
	end,
	reticle = function(scene)
		Ours(scene, "reticlehook_bold", 32, 8, -16, 9)
		Ours(scene, "reticlehook_bold", 32, 8, 16, 9, 1, 1, 0, 0, 1)
		Ours(scene, "reticledot_bold", 9, 9, 0, 10)
		Ours(scene, "reticlerow1_bold", 64, 8, 0, 0)
		Ours(scene, "reticlerow2_bold", 64, 8, 0, -10)
	end,
	ripple = function(scene)
		for i = 1, 3 do
			local w = 22 + 18 * i
			Ours(scene, "wave_bold", w, w * 0.4, 0, 0, 1.25 - 0.25 * i)
		end
	end,
	march = function(scene, art)
		local px = MARCH_PX[art] or 14
		art = GameArt(art) or GameArt("tutorial")
		if not art then return false end
		for i = 1, 3 do Game(scene, art, px, 0, -22 + 11 * i, 1.3 - 0.3 * i) end
	end,
	halo = function(scene, art)
		art = GameArt(art) or GameArt("select")
		if not art then return false end
		Game(scene, art, 62, 0, 0, 1, 0.45)
	end,
	spell = function(scene, icon)
		local t = Next(scene, false)
		t:SetTexture(icon)
		t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		t:SetVertexColor(1, 1, 1)
		t:SetAlpha(1)
		t:SetBlendMode("BLEND")
		t:SetSize(32, 32)
		t:SetPoint("CENTER", scene, "CENTER", 0, 0)
	end,
	brackets = function(scene, name)
		local art = name ~= "ours" and GameArt(name) or nil
		local px = art and 12 * (art.share or 1) or 12
		local inward = (px - 12) / 2 -- (a bigger corner grows in over the bar, as on a plate)
		Bar(scene, 38, 0)
		for _, sign in ipairs(SIGNS) do
			local sx, sy = sign[1], sign[2]
			if art then
				-- (Flipped from the corner its art is; tinted where the look tints it.)
				local t = Game(scene, art, px, sx * (22 - inward), sy * (8 - inward), 1, nil, sx == 1 and -1 or 1, sy == -1 and -1 or 1)
				if not art.own then t:SetVertexColor(TINT[1], TINT[2], TINT[3]) end
			else
				Ours(scene, "corner_bold", 12, 12, sx * 22, sy * 8, 1, sx == 1 and 1 or 0, sx == 1 and 0 or 1,
					sy == 1 and 0 or 1, sy == 1 and 1 or 0)
			end
		end
	end,
	arrows = function(scene, name)
		local art = GameArt(name) or GameArt("arrows") or GameArt("pointers")
		if not art then return false end
		Bar(scene, 24, 0)
		local px = 18 * (art.scale or 1)
		Game(scene, art, px, -23, 0)
		Game(scene, art, px, 23, 0, 1, nil, -1)
	end,
	beacon = function(scene, name)
		local art = GameArt(name) or GameArt("ring") or GameArt("arrow")
		if not art then return false end
		Bar(scene, 38, -13)
		Game(scene, art, 20, 0, 5)
	end,
	-- (The target frame's: its portrait, grayed, or its ring part filled.)
	fade = function(scene) return scene:Portrait(1, 0) end,
	portraitring = function(scene, art) return scene:Portrait(0, 1, art) end,
	-- (2026-12-25, the page's tiles: every look has its picture.)
	yards = function(scene) scene:Words(ns.RangeYards.Words(30, 35, true)) end,
	cone = function(scene)
		File(scene, ART .. "RangeArt_cone", 52, 34, 0, 0, 1)
	end,
	claws = function(scene)
		Bar(scene, 38, 13)
		local t = File(scene, "Interface\\HUD\\UIDruidComboPoints2x", 28, 34, 0, -2)
		-- (Its slash whole: the 7th of the 19 pictures, 8 a row on a 416 by 256 corner of the sheet.)
		t:SetTexCoord(6 * 52 / 512, 7 * 52 / 512, 0, (256 / 3) / 512)
		t:SetVertexColor(1, 1, 1)
	end,
	vignette = function(scene)
		for _, sign in ipairs(SIGNS) do
			-- (A quarter of the glow in each corner, its middle on the corner.)
			local x, y = sign[1] > 0 and 0 or 0.5, sign[2] > 0 and 0.5 or 0
			local t = File(scene, ns.TEXTURES .. "SoftGlow", 28, 16, sign[1] * 17, sign[2] * 9, 0.95)
			t:SetTexCoord(x, x + 0.5, y, y + 0.5)
			t:SetVertexColor(0, 0, 0)
		end
		Screen(scene, 62, 34, 0, 0, 0.35)
	end,
	letterbox = function(scene)
		Block(scene, 62, 7, 0, 13.5, 0, 0, 0)
		Block(scene, 62, 7, 0, -13.5, 0, 0, 0)
		Screen(scene, 62, 34, 0, 0, 0.35)
	end,
	breathe = function(scene)
		Screen(scene, 60, 34, 0, 0, 0.35)
		Screen(scene, 42, 24, 0, 0, 1)
		Ours(scene, "dot_normal", 26, 26, 0, 0)
	end,
	lean = function(scene)
		Screen(scene, 42, 24, -8, 0, 0.35)
		Screen(scene, 42, 24, 6, 2, 1)
		Ours(scene, "dot_normal", 26, 26, 6, 2)
	end,
	ring = function(scene) Ours(scene, "ring_bold", 34, 34, 0, 0) end,
	tracer = function(scene) Streak(scene, 7, 18) end,
	bolt = function(scene) Streak(scene, 10, 30) end,
	beam = function(scene)
		Streak(scene, 14, 14)
		Streak(scene, 5, 10)
	end,
	lightning = function(scene)
		local jag = { 0, 6, -5, 4, -3, 0 }
		for i = 1, 5 do
			local x, y0, y1 = -30 + (i - 0.5) * 12, jag[i], jag[i + 1]
			local t = File(scene, BEAM, math.sqrt(144 + (y1 - y0) ^ 2) + 2, 7, x, (y0 + y1) / 2, 1, true)
			if t.SetRotation then t:SetRotation(math.atan((y1 - y0) / 12)) end
		end
	end,
	-- (Self highlight's three, in the game's blue.)
	circle = function(scene) File(scene, Art("wave_normal"), 62, 24, 0, 0, 1):SetVertexColor(0.55, 0.85, 1) end,
	outline = function(scene) File(scene, Art("ring_bold"), 34, 34, 0, 0, 1):SetVertexColor(0.55, 0.85, 1) end,
	icon = function(scene)
		local t = File(scene, Art("chevron_normal"), 34, 34, 0, 0, 1)
		t:SetTexCoord(0, 1, 1, 0)
		t:SetVertexColor(0.55, 0.85, 1)
	end,
	sound = function(scene) File(scene, "Interface\\Common\\VoiceChat-Speaker", 24, 24, 0, 0) end,
}
-- (A still of the live drawing on a portrait of its own, over the textures.)
local STILL = ns.RangeArrive.State({ kOf = {}, fill = 0.625, flashFrame = 0, flashLen = 1 })
local function All() return true end
local function Portrait(scene, fade, ring, anim)
	if not ns.VisionPreviewUnit then return false end
	local unit = scene.unit
	if not unit then
		unit = ns.VisionPreviewUnit(scene, "Interface\\Icons\\Ability_Hunter_Pet_Bear", 34, 0.78, 0.6, 0.24)
		unit:SetPoint("CENTER", scene, "CENTER", 0, 0)
		unit.shadow:Hide()
		scene.unit = unit
		unit.rig = YouArt.FrameRig(unit.face, unit, "OVERLAY", 1, 30)
	end
	unit:Show()
	unit.rig.anim = anim
	STILL.kOf.FrameFade, STILL.kOf.FrameRing = fade, ring
	YouArt.DrawFrame(unit.rig, STILL, All, 1, TINT[1], TINT[2], TINT[3])
end
local function SceneWords(self, text)
	if not self.said then
		self.said = self:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		self.said:SetPoint("CENTER")
		self.said.searchSkip = true
	end
	self.said:SetText(text or "")
	self.said:SetTextColor(TINT[1], TINT[2], TINT[3])
	self.said:Show()
end
-- (r, g, b: the look's color; none: the mark's first.)
local function DrawScene(self, look, art, r, g, b)
	self.tinted = r ~= nil
	if not r then r, g, b = GOLD[1], GOLD[2], GOLD[3] end
	-- (The portrait ring again each time: its loops stop while it's hidden.)
	if self.look == look and self.art == art and self.r == r and self.g == g and self.b == b and look ~= "portraitring" then return self.drew end
	self.look, self.art, self.r, self.g, self.b = look, art, r, g, b
	TINT[1], TINT[2], TINT[3] = r, g, b
	self.ours.used, self.game.used = 0, 0
	if self.unit then self.unit:Hide() end
	if self.said then self.said:Hide() end
	local draw = DRAW[look]
	self.drew = draw ~= nil and draw(self, art) ~= false
	for i = self.ours.used + 1, #self.ours do self.ours[i]:Hide() end
	for i = self.game.used + 1, #self.game do
		self.game[i]:Hide()
	end
	return self.drew
end
function ns.MakeRangeLookScene(parent)
	local scene = CreateFrame("Frame", nil, parent)
	scene:SetSize(64, 36)
	scene.ours, scene.game = { used = 0 }, { used = 0 }
	scene.Draw, scene.Portrait, scene.Words = DrawScene, Portrait, SceneWords
	return scene
end
end)()

-- What the page's picture draws with (Visions/RangeStage.lua): the same rig, easing and draws as the live looks, on a state of
-- its own, so it can't drift from the game. (Fresh: fn run with the settings read afresh, as a page changes them.)
ns.RangeDraw = { NewState = NewState, Advance = Advance, Arrive = Arrive, Pulse = Pulse, MakeRig = MakeRig, PlacePlate = PlacePlate,
	DrawYou = DrawYou, DrawPlate = DrawPlate, DrawEdges = DrawEdges, DrawClick = DrawClick, AddClick = AddClick, ClicksAge = ClicksAge,
	ClicksFlying = ClicksFlying, ClicksOff = ClicksOff, StopMotions = StopMotions, Color = Color, On = On, Part = Part, You = YouArt,
	RowOf = PLACE_OF_STYLE, Choice = Choice,
	Fresh = function(fn, a, b)
		local kept, reticle = caching, reticleOn
		caching, reticleOn = false, On("rangeLookReticle")
		local ok, moving = pcall(fn, a, b)
		caching, reticleOn = kept, reticle
		if not ok then error(moving, 0) end
		return moving
	end }

-- For the kit test (Dev/RangeHintTest.lua) and the offline check.
ns.RangeLooks = {
	State = function()
		local still = 0
		for _, v in pairs(live.kOf) do still = math.max(still, v) end
		return { k = still, kOf = live.kOf, maxSteps = live.maxSteps, wasIn = live.wasIn, rippleYou = live.rippleYou,
			targetOf = live.targetOf, flashYou = live.flashYou, -- (each place's, read only)
			flashFrame = live.flashFrame, fill = live.fill, -- (the target frame's ring)
			pulseIn = live.pulseIn, pulseAt = pulseAt,
			flash = live.flash, reticle = live.reticle, reticleLen = live.reticleLen, shownK = live.shownK,
			retTop = live.retTop, retLock = live.retLock, retGlow = live.retGlow, plateShown = rig and rig.plate:IsShown() or false,
			edgeShown = rig and rig.edge:IsShown() or false,
			hung = plateOf ~= nil, plateRight = rig and rig.plateRight, plateLift = rig and rig.plateLift, placeError = placeError, breathedOut = breathedOut, leanShare = leanShare,
			watching = driver:IsShown(), made = rig ~= nil, drawn = drawn, needSteps = needSteps,
			listening = listening }
	end,
	-- (The screen's frames, made when first asked for.)
	frames = setmetatable({}, { __index = function(frames, key)
		local r = Rig()
		ClickBeam(r) -- (the beam shapes' frames too, made here for the tests)
		local all = { clickBeams = r.clickBeams, clickHead = r.clickHead, clickRays = r.clickRays,
			clickFlash = r.clickFlash, clickHit = r.clickHit, you = r.you, pips = r.pips, ringYou = r.ringYou[1], ringsYou = r.ringYou, plate = r.plate,
			corners = r.corners, ends = r.ends, beacon = r.beacon, edge = r.edge, vignette = r.vignette,
			march = r.march, halo = r.halo, haloRing = r.haloRing, haloEcho = r.haloEcho, haloSpin = r.haloSpin,
			barTop = r.barTop, barBottom = r.barBottom,
			featherTop = r.featherTop, featherBottom = r.featherBottom,
			clickRing = r.clickRing, clickLayer = r.clickLayer,
			retHooks = r.retHooks, retDot = r.retDot, retRows = r.retRows, retGlint = r.retGlint }
		for k, v in pairs(all) do rawset(frames, k, v) end
		return all[key]
	end }),
	-- (Offline and the kit test: a click at x, y (screen pixels) as the target changes.)
	-- (reaches: in range or not; nil: Click's spell asked, as a real one does.)
	Click = function(x, y, reaches)
		if reaches == nil then reaches = ns.RangeClickAnswer() end
		AddClick(Rig(), { x = x, y = y, age = 0, facing = Facing(), reaches = reaches })
		Kick()
	end,
	ClickState = function() return rig and rig.click end,
	-- (Where a click lands now, screen pixels: the kit test and the offline checks.)
	Landing = function() return YouArt.Landing(Rig()) end,
	-- (The target frame's two looks: what's drawn on, nil till one's been on.)
	Frame = function() return YouArt.frame end,
	-- (How many clicks fly at once, each its own line: CLICKS_MOST at most.)
	ClicksInFlight = function()
		if not rig then return 0 end
		local n = rig.click and 1 or 0
		for _, slot in ipairs(rig.clickMore or NONE) do
			if slot.click then n = n + 1 end
		end
		return n
	end,
	-- (The kit test: one pretend click, as the Test's, whatever Click's When.
	-- Its Look still decides. Gives whether it drew.)
	ClickTest = function(reaches)
		if not (On("rangeLookClickLine") or On("rangeLookClickRing")) then return false end
		DEMO_CLICKS.Pretend(reaches)
		Kick()
		return true
	end,
	Rig = function() return rig end,
	-- (The perf test and the offline checks: one frame of the live looks, and the active set.)
	Draw = function(elapsed) return Draw(elapsed or 0.01) end,
	Active = function() return active end,
	Wake = Wake,
	On = On,
	-- The Settings tab's Test: plays the walk in (DEMO), or stops it (Test()
	-- again or Test(false)); Testing() says whether it runs (its button reads Stop).
	-- (hold: the kit test's, the walk held at that many steps till Test(false),
	-- for a shot of that moment: a shot takes a second or two, q29e4.)
	Test = function(on, hold)
		if on == nil then on = not demoAt end
		if on and not ns.RangeHintPageOn() then return end -- (off: nothing would show)
		demoHold = on and hold or nil
		if on then
			demoAt, live.wasIn, DEMO_CLICKS.past = GetTime(), false, 0
			Kick()
			-- (The spell icon too, as it shows out of range: Range Hint's own demo.)
			if ns.RangeHint and ns.RangeHint.Demo then ns.RangeHint.Demo(4.2) end
		else
			demoAt = nil
			if ns.RangeHint and ns.RangeHint.Demo then ns.RangeHint.Demo(0) end
		end
	end,
	Testing = function() return demoAt ~= nil and DemoSteps() ~= nil end,
	-- (The kit test: the ripples and flash this many times longer.)
	SlowOneShots = function(scale) oneShotScale = scale or 1 end,
	driver = driver,
}

end) -- (ns.Module "visions")
