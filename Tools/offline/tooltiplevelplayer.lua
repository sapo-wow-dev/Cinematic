-- Tooltip Level row split in friendly players and friendly NPCs (offline, Lua 5.1
-- via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/tooltiplevelplayer.lua forever < /dev/null
-- A player asked (Discord, 2026-12-15) to show a friendly player's level on
-- hover but not a friendly NPC's. The Level row (friends) split in two:
-- LevelPlayer (players you can't attack) and Level (NPCs you can't attack).
-- Checks the update that starts LevelPlayer as Level was set (saved settings
-- and profiles, once), the defaults for a new player, and that the row is in
-- the Tooltips grid's parts. Which lines each row cuts is in tooltipcutmatrix
-- and tooltipcutgarbage. Says PASS or FAIL per check.

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(arg and arg[1] or "forever", arg and arg[2], function() end)
-- luacheck: pop
local db = ns.db

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- A new player: the same defaults as Level (not shown at first, shown after).
Check("default: LevelPlayer First off", ns.DEFAULTS.tooltipShowLevelPlayerFirst == false)
Check("default: LevelPlayer Later on", ns.DEFAULTS.tooltipShowLevelPlayerLater == true)
local found = false
for _, part in ipairs(ns.TOOLTIP_PARTS) do found = found or part == "LevelPlayer" end
Check("LevelPlayer is in the Tooltips grid's parts", found)

-- The update: LevelPlayer starts as Level was set (saved settings and profiles).
db.tooltipLevelPlayerV1 = nil
db.tooltipShowLevelFirst, db.tooltipShowLevelLater = true, false
db.tooltipShowLevelPlayerFirst, db.tooltipShowLevelPlayerLater = nil, nil
db.profiles = db.profiles or {}
db.profiles.CineTestA = { settings = { tooltipShowLevelFirst = true } }
db.profiles.CineTestB = { tooltipShowLevelLater = false }
db.profiles.CineTestC = { settings = { tooltipShowBorderFirst = true } } -- (no Level set)
ns.RunMigrations()
Check("update copies Level's First", db.tooltipShowLevelPlayerFirst == true, tostring(db.tooltipShowLevelPlayerFirst))
Check("update copies Level's Later", db.tooltipShowLevelPlayerLater == false, tostring(db.tooltipShowLevelPlayerLater))
Check("update leaves Level as it was", db.tooltipShowLevelFirst == true and db.tooltipShowLevelLater == false)
Check("update reaches a profile's settings", db.profiles.CineTestA.settings.tooltipShowLevelPlayerFirst == true)
Check("update reaches a profile's own keys", db.profiles.CineTestB.tooltipShowLevelPlayerLater == false)
Check("update adds nothing to a profile with no Level", db.profiles.CineTestC.settings.tooltipShowLevelPlayerFirst == nil)
Check("update runs once", db.tooltipLevelPlayerV1 == true)

-- Once: a player's later change to the Level row isn't copied again.
db.tooltipShowLevelFirst = false
ns.RunMigrations()
Check("update doesn't run twice", db.tooltipShowLevelPlayerFirst == true, tostring(db.tooltipShowLevelPlayerFirst))

db.profiles.CineTestA, db.profiles.CineTestB, db.profiles.CineTestC = nil, nil, nil

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
