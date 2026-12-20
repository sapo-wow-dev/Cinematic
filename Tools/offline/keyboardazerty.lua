-- The Keyboard Map's French layout (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/keyboardazerty.lua [forever|retail] < /dev/null
-- Its keys' names are the ones the game gave (/cine debug azertykeys,
-- 2026-12-20), Auto picks it on a French game only, and the migration keeps US
-- for a map that was already on. PASS or FAIL.
local client = arg and arg[1] or "forever"
-- (Quality of Life is left out on a new install: its switch set on first.)
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc",
	function() rawset(_G, "CinematicDB", { loadQoL = true }) end)
local db = ns.db

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local function Tokens()
	local set = {}
	for _, combo in ipairs(ns.KeyboardMapCombos()) do set[combo] = true end
	return set
end

db.kbLayout, db.kbExtended, db.kbNumpad, db.kbMouse = "fr", false, false, false
local set = Tokens()
local missing = {}
local READ = "² 1 2 3 4 5 6 7 8 9 0 ) = A Z E R T Y U I O P ^ $ * Q S D F G H J K L M ù ENTER W X C V B N , ; : ! <"
for token in READ:gmatch("%S+") do
	if not set[token] then missing[#missing + 1] = token end
end
Check("fr: every key the game named is drawn", #missing == 0, table.concat(missing, " "))
Check("fr: none of US's own keys", not (set["["] or set["'"] or set["/"] or set["."]))

local locale = GetLocale
db.kbLayout = "auto"
rawset(_G, "GetLocale", function() return "frFR" end)
Check("auto on a French game: AZERTY", Tokens()["ù"] == true)
rawset(_G, "GetLocale", function() return "enUS" end)
Check("auto on an English game: not AZERTY", Tokens()["ù"] == nil)
rawset(_G, "GetLocale", locale)

local old = { keyboardMap = true, profiles = {
	on = { keyboardMap = true, kbLayout = "auto" }, picked = { keyboardMap = true, kbLayout = "de" },
	off = { keyboardMap = false }, wrapped = { settings = { keyboardMap = true } } } }
ns.KeyboardLayoutKeptForOld(old)
Check("kept: the live settings", old.kbLayout == "us", old.kbLayout)
Check("kept: saved profiles with the map on", old.profiles.on.kbLayout == "us"
	and old.profiles.wrapped.settings.kbLayout == "us")
Check("a picked layout stays", old.profiles.picked.kbLayout == "de")
Check("a map never on stays on Auto", old.profiles.off.kbLayout == nil)

print(fails == 0 and "keyboardazerty: all PASS" or ("keyboardazerty: " .. fails .. " FAIL"))
