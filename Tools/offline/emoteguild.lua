-- Emote Vision's "is in your guild" (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/emoteguild.lua [forever|retail] < /dev/null
-- Forever, 2026-12-07: UnitIsInMyGuild said yes to a Horde player near an
-- Alliance one (Lilith Hexenveil); the guild list's only Lilith was another
-- (Lilith Landon). A player counts as your guild's only when the game says so
-- AND they are on the list (by GUID, else by name as each client writes it).
-- Also: the list is read once per GUILD_ROSTER_UPDATE, not per unit, and a
-- game "no" reads no list at all. PASS or FAIL per check.
local client = arg and arg[1] or "forever"

local game = { inGuild = {}, roster = {}, reads = 0, asked = 0, names = {}, guids = {} }
-- luacheck: push ignore 111 112 113 121 122 212
local function Install()
	UnitIsInMyGuild = function(unit) return game.inGuild[unit] or false end
	IsInGuild = function() return true end
	GetNumGuildMembers = function() game.reads = game.reads + 1 return #game.roster end
	GetGuildRosterInfo = function(i)
		local m = game.roster[i]
		if not m then return nil end
		return m.name, "Member", 1, 60, "Druid", "", "", "", true, 0, "DRUID", 0, 0, false, false, 0, m.guid
	end
	C_GuildInfo = { GuildRoster = function() game.asked = game.asked + 1 end }
	GetNormalizedRealmName = function() return "Home" end
	local oldName, oldGuid = UnitName, UnitGUID
	UnitName = function(unit)
		local n = game.names[unit]
		if n then return n[1], n[2] end
		return oldName(unit)
	end
	UnitGUID = function(unit) return game.guids[unit] or oldGuid(unit) end
end
-- luacheck: pop
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
db.enabled, db.visions, db.emoteVision, db.emoteVisionGuild = true, true, true, true
ns.BumpSettings()

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local function Fire(event, ...)
	for _, frame in ipairs(wow.frames) do
		local fn = frame._scripts and frame._scripts.OnEvent
		if fn and frame._events and frame._events[event] then pcall(fn, frame, event, ...) end
	end
end
local function Unit(unit, first, last, guid, gameSays)
	game.names[unit], game.guids[unit], game.inGuild[unit] = { first, last }, guid, gameSays
end

-- The case seen: Forever names ("First", "Last"), the list by GUID.
game.roster = { { name = "Lilith Landon", guid = "Player-1-AAA" }, { name = "Sapo Corto", guid = "Player-1-BBB" } }
Fire("GUILD_ROSTER_UPDATE", false)
Unit("nameplate1", "Lilith", "Hexenveil", "Player-1-ZZZ", true)
Check("game yes, not on the list: no (Lilith Hexenveil)", ns.EmoteVisionInGuild("nameplate1") == false)
Unit("nameplate2", "Lilith", "Landon", "Player-1-AAA", true)
Check("game yes, on the list by GUID: yes", ns.EmoteVisionInGuild("nameplate2") == true)
Unit("nameplate3", "Sapo", "Corto", "Player-1-BBB", false)
local before = game.reads
Check("game no, on the list: no", ns.EmoteVisionInGuild("nameplate3") == false)
Check("game no reads no list", game.reads == before, game.reads - before)

-- Read once per list change, not per unit.
Fire("GUILD_ROSTER_UPDATE", false)
before = game.reads
for _ = 1, 5 do ns.EmoteVisionInGuild("nameplate2") end
Check("list read once for 5 asks", game.reads - before == 1, game.reads - before)
before = game.reads
Fire("GUILD_ROSTER_UPDATE", false)
ns.EmoteVisionInGuild("nameplate2")
Check("read again after GUILD_ROSTER_UPDATE", game.reads - before == 1, game.reads - before)

-- No GUIDs on the list: by name, each client's way.
game.roster = { { name = "Lilith Landon" }, { name = "Aelwyn-Home" }, { name = "Brakka-Far" } }
Fire("GUILD_ROSTER_UPDATE", false)
Check("by name, Forever First Last: yes", ns.EmoteVisionInGuild("nameplate2") == true)
Check("by name, Forever other Lilith: no", ns.EmoteVisionInGuild("nameplate1") == false)
Unit("nameplate4", "Aelwyn", nil, "Player-1-CCC", true)
Check("by name, home realm Name-Realm: yes", ns.EmoteVisionInGuild("nameplate4") == true)
Unit("nameplate5", "Brakka", "Far", "Player-2-DDD", true)
Check("by name, other realm Name-Realm: yes", ns.EmoteVisionInGuild("nameplate5") == true)

-- List not loaded yet: asked for, no one counts, read again next time.
game.roster, game.asked = {}, 0
Fire("GUILD_ROSTER_UPDATE", false)
Check("empty list: no", ns.EmoteVisionInGuild("nameplate2") == false)
Check("empty list: asked for", game.asked == 1, game.asked)
game.roster = { { name = "Lilith Landon", guid = "Player-1-AAA" } }
Check("list in: yes without an update event", ns.EmoteVisionInGuild("nameplate2") == true)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
