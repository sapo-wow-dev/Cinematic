-- Damage Vision's types (Visions/DamageTypes.lua, 2026-12-26): each drawn at each place, with names and totals as the
-- game gives them in a fight (secret: a stand-in that errors when added, compared or measured), alone, off the meter,
-- dressed again and with the types switched one after another. Then the update of old saves (Migrations.lua's
-- damageTypesV1): a player from before sees what they saw, live and in every saved copy.
--   python -I Tools/offline/many.py --clients damagetypes
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db, fails, tried = ns.db, 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
-- luacheck: push ignore 111 112 113 121 122
local handled = {}
geterrorhandler = function() return function(message) handled[#handled + 1] = tostring(message) end end
-- luacheck: pop
local function Errors(name)
	Check(#handled == 0, name .. ": no error", handled[1])
	handled = {}
end

-- The new install's settings, before anything's changed.
Check(ns.DEFAULTS.damageVisionStyle == "medal", "new installs start on the Medal", ns.DEFAULTS.damageVisionStyle)

local function Secret() -- (adding, comparing, joining or measuring it errors, as the game's own does)
	local function No() error("a secret value was read", 2) end
	return setmetatable({}, { __add = No, __sub = No, __mul = No, __div = No, __lt = No, __le = No, __concat = No,
		__len = No, __unm = No, __tostring = function() return "secret" end })
end
local CLASSES = { "MAGE", "ROGUE", "HUNTER", "PRIEST", "WARRIOR", "DRUID", "PALADIN" }
local function Rows(count, mine, secret)
	local rows = {}
	for i = 1, count do
		rows[i] = { name = secret and Secret() or "Player" .. i, isLocalPlayer = i == mine, classFilename = CLASSES[i],
			totalAmount = secret and Secret() or 1000 - i * 100 }
	end
	return rows
end
local STYLES = { "gap", "race", "pair", "duel", "medal", "orb", "podium", "call", "ladder" }
local function Pick(style)
	db.damageVisionStyle = style == "pair" and "race" or style
	db.damageVisionRunners = style == "pair" and "pair" or "group"
end
local TYPED = { race = "raceGroup", duel = "duel", medal = "medal", orb = "orb", podium = "podium", call = "call" }
local host = CreateFrame("Frame", nil, UIParent)
host:SetSize(560, 164)
-- (The stand-in's GetWidth is always 100: the size a display was last given, kept here.)
local function Sized(display)
	local given = {}
	local SetSize, SetWidth = display.SetSize, display.SetWidth
	display.SetSize = function(self, w, h) given.w, given.h = w, h return SetSize(self, w, h) end
	display.SetWidth = function(self, w) given.w = w return SetWidth(self, w) end
	return given
end
db.visionsAll, db.styleGeneral = true, true
db.damageVision, db.damageVisionLook, db.damageVisionPlace, db.damageVisionCrown = true, true, true, true
db.damageVisionRivalName, db.damageVisionTotal, db.damageVisionLadderNames = true, true, true

-- One display going through every type and place, so what one leaves behind shows in the next.
local copy = ns.NewDamageDisplay(host, {})
Check(copy ~= nil, "a display is made")
Errors("made")
local size = Sized(copy)
for _, frames in ipairs({ "none", "gold", "bronze", "steel", "stone" }) do
	db.damageVisionFrame = frames
	for _, style in ipairs(STYLES) do
		Pick(style)
		copy:Redress()
		Errors(style .. " " .. frames .. " dressed")
		for _, secret in ipairs({ false, true }) do
			for _, place in ipairs({ { 5, 1 }, { 5, 2 }, { 5, 3 }, { 5, 5 }, { 7, 7 }, { 1, 1 }, { 2, 2 } }) do
				local name = ("%s %s #%d of %d%s"):format(style, frames, place[2], place[1], secret and " secret" or "")
				copy:Redraw(Rows(place[1], place[2], secret))
				Errors(name)
				Check(copy.state.rank == place[2], name .. ": knows your place", copy.state.rank)
				local typed = TYPED[style]
				for each, part in pairs(copy.types or {}) do
					Check(part:IsShown() == (each == typed), name .. ": " .. each .. (each == typed and " shown" or " hidden"))
				end
				Check(copy.gap:IsShown() == (style == "gap") and copy.race:IsShown() == (style == "pair")
					and copy.ladder:IsShown() == (style == "ladder"), name .. ": of the first three only its own")
				Check((size.w or 0) > 0, name .. ": has a size")
				local noPlace = style == "medal" or style == "orb" or style == "podium" or style == "call"
				Check(copy.place:IsShown() == not noPlace, name .. ": your place over it")
				if place[2] ~= 1 or style == "podium" or style == "call" then
					Check(not copy.crown:IsShown(), name .. ": no crown")
				end
			end
		end
	end
end
-- The crown comes with #1, and goes.
for _, style in ipairs(STYLES) do
	Pick(style)
	copy:Redress()
	copy:Redraw(Rows(5, 2))
	copy:Redraw(Rows(5, 1))
	Check(copy.crown:IsShown() == (style ~= "podium" and style ~= "call"), style .. ": taking #1 brings the crown")
	copy:Redraw(Rows(5, 2))
	Check(not copy.crown:IsShown(), style .. ": losing #1 takes it")
end
-- Not on the meter yet: the words, and nothing of a type; the place call says nothing.
for _, style in ipairs(STYLES) do
	Pick(style)
	copy:Redress()
	copy:Redraw(Rows(5, 1))
	copy:Redraw(Rows(4, 99))
	Errors(style .. " off the meter")
	for each, part in pairs(copy.types or {}) do Check(not part:IsShown(), style .. " off the meter: " .. each .. " hidden") end
	if style == "call" then Check(not copy.place:IsShown(), "call off the meter: nothing said") end
	if TYPED[style] and style ~= "call" then Check(copy.place:IsShown(), style .. " off the meter: says so") end
end
-- The place call: nothing at first, a banner as your place changes, none while it stays.
do
	local call = ns.NewDamageDisplay(host, { style = "call" })
	call:Redraw(Rows(5, 3))
	Check(not call.types.call.banner:IsShown(), "call: the first place says nothing")
	call:Redraw(Rows(5, 2))
	Check(call.types.call.banner:IsShown() and call.types.call.up:IsShown(), "call: a place up, with the arrow")
	call.types.call.banner:Hide()
	call:Redraw(Rows(5, 2))
	Check(not call.types.call.banner:IsShown(), "call: the same place says nothing")
	call:Redraw(Rows(5, 4))
	Check(call.types.call.banner:IsShown() and not call.types.call.up:IsShown(), "call: a place down, without it")
end
-- A tile's own size and type, whatever's picked; what it's drawn at stays its own.
do
	Pick("gap")
	db.damageVisionWidth = 400
	local tile = ns.NewDamageDisplay(host, { style = "duel", still = true, look = { damageVisionWidth = 190 } })
	local own = Sized(tile)
	tile:Redress()
	tile:Redraw(Rows(5, 2))
	Check(tile.types.duel:IsShown() and select(1, ns.DamageTypes.TYPES.duel.Size(tile.look)) == 190 + 104, "a tile: its own type and width")
	Check(tile.look.damageVisionWidth == 190, "a tile keeps its own width", own.w)
	copy:Redress()
	copy:Redraw(Rows(5, 2))
	Check(size.w == 400, "and the picked one keeps the setting's", size.w)
	db.damageVisionWidth = nil
end
-- Missing art: the frame gone from this client falls back to the plain border.
do
	local bar = copy.gap
	ns.DamageTypes.missing = ns.DamageTypes.missing or {}
	Check(ns.DamageTypes.Rise(bar) >= 0, "a frame's rise is a number")
end

-- The update ------------------------------------------------------------------------
local KEYS = { "damageVisionStyle", "damageVisionFrame", "damageVisionRunners", "damageVisionLadderMedals" }
local function Is(t, style, name)
	Check(t.damageVisionStyle == style, name .. ": its type", t.damageVisionStyle)
	Check(t.damageVisionFrame == "none" and t.damageVisionRunners == "pair" and t.damageVisionLadderMedals == false,
		name .. ": looks as it did", tostring(t.damageVisionFrame) .. " " .. tostring(t.damageVisionRunners) .. " "
			.. tostring(t.damageVisionLadderMedals))
end
local function Run(newInstall, live, copies)
	for _, key in ipairs(KEYS) do db[key] = ns.DEFAULTS[key] end
	db.damageVisionStyle, db.damageVisionLook = live, true
	db.damageTypesV1 = nil
	db.profiles, db.profileResetPoints, db.profileBackups, db.deletedProfiles = copies.profiles, copies.points, copies.backups,
		copies.deleted
	local was = ns.newInstall
	ns.newInstall = newInstall
	ns.RunMigrations()
	ns.newInstall = was
	Check(db.damageTypesV1 == true, "the update is marked done")
end
local was = { db.profiles, db.profileResetPoints, db.profileBackups, db.deletedProfiles }
for _, style in ipairs({ "gap", "race", "ladder" }) do
	local c = { profiles = { A = { damageVisionStyle = style }, B = {} }, points = { A = { damageVisionStyle = style } },
		backups = { A = { { settings = { damageVisionStyle = style } }, { settings = {} } } },
		deleted = { { backups = { { settings = {} } } } } }
	Run(false, style, c)
	Is(db, style, "live " .. style)
	Is(c.profiles.A, style, "profile " .. style)
	Is(c.profiles.B, "gap", "a profile that never picked one")
	Is(c.points.A, style, "reset point " .. style)
	Is(c.backups.A[1].settings, style, "backup " .. style)
	Is(c.backups.A[2].settings, "gap", "a backup that never picked one")
	Is(c.deleted[1].backups[1].settings, "gap", "a deleted profile's backup")
	-- (Again: a type picked since stays.)
	db.damageVisionStyle, db.damageVisionFrame = "orb", "steel"
	ns.RunMigrations()
	Check(db.damageVisionStyle == "orb" and db.damageVisionFrame == "steel", "once only: later picks stay")
end
-- Enable Style off: they saw the plain look, so its own switch goes off; on, or Style left out, it stays.
for _, c in ipairs({ { false, true, false }, { true, true, true }, { false, false, true } }) do
	local copy2 = { styleGeneral = c[1] }
	local Loaded = ns.ModuleLoaded
	ns.ModuleLoaded = function(part) if part == "style" then return c[2] end return Loaded(part) end
	db.styleGeneral = c[1]
	Run(false, "gap", { profiles = { A = copy2 } })
	ns.ModuleLoaded = Loaded
	local name = ("Enable Style %s, Style %s"):format(tostring(c[1]), c[2] and "loaded" or "left out")
	Check((db.damageVisionLook ~= false) == c[3], name .. ": the live look", db.damageVisionLook)
	Check((copy2.damageVisionLook ~= false) == c[3], name .. ": a profile's look", copy2.damageVisionLook)
end
db.styleGeneral = false
db.damageVisionLook = true
Check(ns.StyleOn("damageVisionLook") == true, "Enable Style off: its look is its page's")
db.visionsAll = false
Check(ns.StyleOn("damageVisionLook") == false, "Enable Visions off: it isn't")
db.visionsAll, db.styleGeneral = true, true
Run(true, "medal", {})
Check(db.damageVisionStyle == "medal" and db.damageVisionFrame == "gold" and db.damageVisionRunners == "group"
	and db.damageVisionLadderMedals == true, "a new install keeps the new look")
db.profiles, db.profileResetPoints, db.profileBackups, db.deletedProfiles = was[1], was[2], was[3], was[4]
Check(wow ~= nil, "loaded")
print(fails == 0 and ("PASS damagetypes: %d checks"):format(tried) or ("FAIL damagetypes: %d of %d"):format(fails, tried))
if fails > 0 then os.exit(1) end
