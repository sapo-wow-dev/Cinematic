-- Players by their whole name (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/forevernames.lua [forever|retail] < /dev/null
-- WoW Forever players have a first and a last name; UnitName gives them as
-- name, "realm". Two players can share a first name (2026-12-07: Lilith
-- Hexenveil, a Horde stranger, and Lilith Landon, a guildie). Code that knew
-- a player by the first name alone mixed them up. Checks:
--   ns.NameKey / ns.UnitNameKey: every form ("First", "Last" / "First-Last" /
--     "First Last") gives one key on Forever; retail keeps the name alone.
--   Duels (Effects.lua): a stranger sharing your first name winning a duel
--     near you gives you no Duel card (it did); your own win still does, and
--     Emote Vision is told the other's whole name.
-- PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local forever = client == "forever"

local me = { "Lilith", "Hexenveil" }
-- luacheck: push ignore 111 112 113 121 122 212
local function Install()
	local old = UnitName
	UnitName = function(unit)
		if unit == "player" then
			if forever then return me[1], me[2] end
			return me[1], nil
		end
		return old(unit)
	end
end
-- luacheck: pop
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

-- The key.
Check("SURNAMES on Forever only", ns.SURNAMES == forever, ns.SURNAMES)
if forever then
	Check("key: first, last", ns.NameKey("Lilith", "Hexenveil") == "Lilith Hexenveil")
	Check("key: First-Last", ns.NameKey("Lilith-Hexenveil") == "Lilith Hexenveil")
	Check("key: First Last", ns.NameKey("Lilith Hexenveil") == "Lilith Hexenveil")
	Check("key: two Liliths differ", ns.NameKey("Lilith", "Landon") ~= ns.NameKey("Lilith", "Hexenveil"))
	Check("key: you", ns.UnitNameKey("player") == "Lilith Hexenveil", ns.UnitNameKey("player"))
else
	Check("key: Name-Realm is the name", ns.NameKey("Lilith-Realm") == "Lilith")
	Check("key: name, realm is the name", ns.NameKey("Lilith", "Realm") == "Lilith")
end
Check("key: nil for no name", ns.NameKey(nil) == nil and ns.NameKey("") == nil)
-- A secret name: nil, and nothing asked of it before that (its type and == ""
-- came first and errored in the minimap sweep, Core.lua:33, 2026-12-12). The
-- stand-in can't error on ==, so what's asked is watched instead.
do
	local secret, real, asked = "secret", rawget(_G, "issecretvalue"), false
	local realType = type
	local early = false
	issecretvalue = function(value) -- luacheck: ignore 121
		if value == secret then asked = true end
		return value == secret
	end
	type = function(value) -- luacheck: ignore 121
		if value == secret and not asked then early = true end
		return realType(value)
	end
	local key = ns.NameKey(secret)
	type = realType -- luacheck: ignore 121
	issecretvalue = real -- luacheck: ignore 121
	Check("key: a secret name gives nil, secret asked first", key == nil and asked and not early)
end

-- Duels: the system line a duel's end puts in chat, for everyone near.
local db = ns.db
db[ns.DUEL_MOMENT.won], db[ns.DUEL_MOMENT.lost] = true, true
ns.BumpSettings()
local cards, told = 0, {}
local oldFire = ns.Cards and ns.Cards.Fire
if ns.Cards then
	ns.Cards.Fire = function(kind)
		if kind == "duel" then cards = cards + 1 end
	end
end
ns.EmoteVisionDuel = function(moment, other) told[#told + 1] = moment .. " " .. tostring(other) end
local function Line(text)
	wow.Fire("CHAT_MSG_SYSTEM", text)
end
local stranger = forever and "Lilith Landon" or "Lilithe"
Line(stranger .. " has defeated Bob Smith in a duel")
Check("stranger sharing your first name wins: no Duel card", cards == 0, cards)
Check("stranger's duel: Emote Vision not told", #told == 0, told[1])
local mine = forever and "Lilith Hexenveil" or "Lilith"
-- (Retail names have no spaces: another realm's comes "Name-Realm".)
Line(mine .. " has defeated " .. (forever and "Brakka Stonefist" or "Brakka-Realm") .. " in a duel")
Check("your own win: a Duel card", cards == 1, cards)
local other = forever and "Brakka Stonefist" or "Brakka"
Check("your own win: Emote Vision told the whole name", told[1] == "won " .. other, told[1])
if ns.Cards then ns.Cards.Fire = oldFire end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
