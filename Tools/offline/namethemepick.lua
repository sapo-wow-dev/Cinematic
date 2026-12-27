-- The name themes of Name Style's one page (Plates/NameThemes.lua; plan Tools/names-one-page-plan.md):
--   python -I Tools/offline/run.py Tools/offline/namethemepick.lua [forever|retail] < /dev/null
-- 1 what each kind of name looks like on Cinematic, its icon's place, and that Game is the game's look
-- 2 picking a card: service NPCs' names stay as they are (Cinematic turned them on till 2026-12-27: another card
--   still puts those back, unless Show was changed by hand); the Yours card
-- 3 the update: "main" written in every saved copy that left the theme out, once; never for a new install
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
NAMES_KIT = {}
arg = { client }
dofile("Tools/offline/namesaftermatrix.lua")
local ns, Cell, Put = NAMES_KIT.ns, NAMES_KIT.Cell, NAMES_KIT.Put
local db = ns.db
local fails, checks = 0, 0
local function Check(what, got, want)
	checks = checks + 1
	if got ~= want then
		fails = fails + 1
		print(("FAIL %s: %s (wanted %s)"):format(what, tostring(got), tostring(want)))
	end
end

-- 1. The looks.
local function Look(who) return Cell({ save = "untouched", who = who }) end
local function Drawn(who) return Look(who):match("drawn=(%x+)") end
Put("untouched")
db.nameTheme = "cinematic"
local CREAM, BLUE, RED, YELLOW, GREY = "f1ead9", "c9d6ff", "ff6b5e", "ffd977", "c4c4c4"
for who, color in pairs({ friend = BLUE, pvp = BLUE, group = BLUE, ally = BLUE, enemy = RED, hostile = RED, neutral = YELLOW,
	npc = CREAM, inn = CREAM, vendor = CREAM, target = RED, targetinn = CREAM }) do
	Check("Cinematic, " .. who .. "'s color", Drawn(who), color)
end
Check("Cinematic, the outline", Look("npc"):match(" Outline=(%S+)"), "1")
Check("Cinematic, a guild's color", Look("friend"):match("under=.-#(%x+)"), GREY)
local ICON = "!A:Crosshair_Innkeeper_48:26:26!a" -- (the cut-out art, 2026-12-27; serviceicons.lua)
local function Line(who, which) return Look(who):match(which .. "=(%S*)") end
-- (An innkeeper, whose kind starts unticked on the Show tab: its icon all the same.)
Check("the icon beside its name", Line("inn", "under"), ICON .. "@RIGHT>name.LEFT:-5,0#ffffff%1")
-- (Where a title hangs: on the plate's bottom edge, the name on it: WoW Forever 2026-12-25, retail too since 6d731f38,
-- 2026-12-26; was under the name there.)
local UNDER = "@BOTTOM>?.BOTTOM:0,0#"
Check("the icon alone", Line("inn", "alone"), ICON .. UNDER .. "ffffff%1")
Check("no title, no icon", Line("npc", "under"), "none")
db.nameServiceIconScale = 1.5
Check("Icon size times the theme's", Line("inn", "under"):match(":(%d+):"), "39")
db.nameServiceIconScale = 1
db.nameServiceTextOwn = true
Check("Text picked: the title under the name", Line("inn", "under"):match("@.-#"), UNDER)
db.nameServiceTextOwn = false
-- (A color picked by hand wins over the theme's.)
db.nameLookRecentAlliesColour, db.nameLookRecentAlliesColourR, db.nameLookRecentAlliesColourG, db.nameLookRecentAlliesColourB =
	"one", 1, 0, 0
if client ~= "retail" then Check("a recent ally's own color", Drawn("ally"), "ff0000") end
db.nameLookRecentAlliesColour = nil
db.plateNameStyle = false
Check("the page off: the title under the name", Line("inn", "under"):match("@.-#"), UNDER)
db.plateNameStyle = true
db.nameTheme = "game"
for _, who in ipairs(NAMES_KIT.WHO_NAMES) do
	local game = Look(who)
	db.nameTheme = "main"
	Check("Game is the game's look, " .. who, game, Look(who))
	db.nameTheme = "game"
end

-- Brackets: what the page says is what a name has, with its title under it and with the title alone (run qffa1: the
-- page said Never, names had them). nameFields' get, the four ways the two ticks can be saved.
for _, case in ipairs({ { false, true, "name", true, false }, { false, false, "never", false, false },
	{ true, false, "always", true, true }, { true, true, "always", true, true } }) do
	db.nameServiceBrackets, db.nameServiceBracketsWithName = case[1], case[2]
	local what = ("Brackets %s %s"):format(tostring(case[1]), tostring(case[2]))
	Check(what .. ": the page", ns.nameFields.BRACKETS.get(), case[3])
	Check(what .. ": under a name", Line("inn", "under"):sub(1, 1) == "<", case[4])
	Check(what .. ": alone", Line("inn", "alone"):sub(1, 1) == "<", case[5])
end
db.nameServiceBrackets, db.nameServiceBracketsWithName = nil, nil

-- 2. Picking a card.
local function Pick(card)
	local was = {}
	for i, w in ipairs(ns.NameThemeWrites(card) or {}) do
		was[i] = { w[1], db[w[1]] }
		db[w[1]] = w[2]
	end
	return function() for i = #was, 1, -1 do db[was[i][1]] = was[i][2] end end
end
local function Start(theme, show)
	db.nameTheme, db.nameServiceShow, db.nameServiceShowKept, db.nameThemeKept = theme, show, "none", "none"
end
Start("game", "title")
local Undo = Pick("cinematic")
Check("Cinematic leaves names hidden", db.nameTheme .. " " .. db.nameServiceShow .. " " .. db.nameServiceShowKept, "cinematic title none")
Undo()
Check("Undo puts both back", db.nameTheme .. " " .. db.nameServiceShow .. " " .. db.nameServiceShowKept, "game title none")
Pick("cinematic")
Pick("game")
Check("Game after it: still hidden", db.nameTheme .. " " .. db.nameServiceShow .. " " .. db.nameServiceShowKept, "game title none")
Start("game", "name")
Pick("cinematic")
Pick("game")
Check("names were on: they stay on", db.nameServiceShow .. " " .. db.nameServiceShowKept, "name none")
-- (Names Cinematic turned on before 2026-12-27: kept on it, back with Game.)
Start("cinematic", "name")
db.nameServiceShowKept = "title"
Check("names it turned on before: nothing changes on it", ns.NameThemeWrites("cinematic"), nil)
Pick("game")
Check("names it turned on before: back with Game", db.nameServiceShow .. " " .. db.nameServiceShowKept, "title none")
Start("cinematic", "name")
db.nameServiceShow, db.nameServiceShowKept = "title", "none" -- (by hand: the Name row, or Show on Nameplates & Names)
Pick("game")
Check("Show set back by hand stays", db.nameServiceShow, "title")
Start("cinematic", "title")
db.nameServiceShow, db.nameServiceShowKept = "name", "none"
Pick("game")
Check("Names picked by hand stay", db.nameServiceShow, "name")
Check("the card picked already writes nothing", ns.NameThemeWrites("game"), nil)
-- (Text picked for NPC titles: picking Cinematic brings the icons back, its Undo the Text. 2026-12-27.)
for _, from in ipairs({ "game", "storybook", "cinematic" }) do
	Start(from, "title")
	db.nameServiceTextOwn = true
	local card = ns.WithNameTheme("cinematic", ns.NameServiceIcons)
	Check(from .. ", Text: the card shows icons, nothing saved", tostring(card) .. " " .. tostring(db.nameServiceTextOwn) .. " " .. db.nameTheme,
		"true true " .. from)
	local Back = Pick("cinematic")
	Check(from .. ", Text > Cinematic: icons", tostring((ns.NameServiceIcons())) .. " " .. tostring(db.nameServiceTextOwn), "true false")
	Back()
	Check(from .. ", Text > Cinematic, Undo", db.nameTheme .. " " .. db.nameServiceShow .. " " .. tostring(db.nameServiceTextOwn), from .. " title true")
	Pick("game")
	Check(from .. ", Text > Game: Text kept", db.nameServiceTextOwn, true)
end
db.nameServiceTextOwn = false
Start("cinematic", "name")
Check("Cinematic with its icons, picked already: writes nothing", ns.NameThemeWrites("cinematic"), nil)
Start("storybook", "title")
Check("Yours picked", ns.NameThemePicked(), "yours")
Pick("cinematic")
Check("Yours kept", (ns.NameThemeYours()), "storybook")
Pick("game")
Check("Yours still kept", (ns.NameThemeYours()), "storybook")
Pick("yours")
Check("back to Yours", db.nameTheme .. " " .. db.nameServiceShow, "storybook title")
Start("main", "title")
db.styleTheme = "game"
Check("following the game's look: Game picked, no Yours", ns.NameThemePicked() .. " " .. tostring((ns.NameThemeYours())), "game nil")
db.styleTheme = "codex"
Check("following a main theme: Yours", ns.NameThemePicked() .. " " .. tostring((ns.NameThemeYours())), "yours main")
db.styleTheme = "game"
Check("two themes offered", #ns.NameThemeList(), 2)
Check("the dropped ones still known", ns.NameThemeByKey("lantern") ~= nil and #ns.NameThemeAll() > 10, true)

-- 3. The update.
local function Made()
	return { profiles = { a = {}, b = { nameTheme = "bold" }, c = { settings = {} } }, profileResetPoints = { a = {} },
		profileBackups = { a = { { settings = {} } } }, deletedProfiles = { x = { backups = { { settings = {} } } } } }
end
local old = Made()
ns.NameThemeKeepMain(old)
Check("live", old.nameTheme, "main")
Check("a profile", old.profiles.a.nameTheme, "main")
Check("a profile's own pick", old.profiles.b.nameTheme, "bold")
Check("a profile's settings", old.profiles.c.settings.nameTheme, "main")
Check("a reset point", old.profileResetPoints.a.nameTheme, "main")
Check("a backup", old.profileBackups.a[1].settings.nameTheme, "main")
Check("a deleted profile's backup", old.deletedProfiles.x.backups[1].settings.nameTheme, "main")
Check("this player's is done", db.nameThemeKeepV1, true)
Check("the default", ns.DEFAULTS.nameTheme, "game")
CinematicDB = nil
local fresh = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
Check("a new install: Game, nothing kept", fresh.db.nameTheme .. " " .. tostring(fresh.db.nameThemeKeepV1), "game true")
print(("%s namethemepick %s: %d checks, %d fail"):format(fails == 0 and "PASS" or "FAIL", client, checks, fails))
if fails > 0 then os.exit(1) end
-- luacheck: pop
