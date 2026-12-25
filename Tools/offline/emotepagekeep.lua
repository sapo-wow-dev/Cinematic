-- The update that makes Emote Vision one page (Migrations.lua's emotePageV1, ns.EmotePageForImport): a tab that was off
-- shows after it what it showed before. The live settings, saved profiles, reset points, backups, a deleted profile's,
-- an older shared code; tabs that were on, and a new install, untouched. PASS or FAIL.
--   python -I Tools/offline/run.py Tools/offline/emotepagekeep.lua [forever|retail] [new|old] < /dev/null
--   (old: had Cinematic before the Quest window look, whose look tab off showed Classic (old))
-- luacheck: ignore 111 112 113 121 122
local client, how = arg and arg[1] or "forever", arg and arg[2]
local new, old = how == "new", how == "old"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. (how and ", " .. how or "") .. ": " .. name .. (ok and "" or " (" .. tostring(detail) .. ")"))
end
-- All three tabs off, with a value of the player's own behind each.
local function Off()
	return { emoteVision = true, emoteVisionPlates = false, emoteVisionBuffs = true, emoteVisionGuild = true, emoteVisionRes = true,
		emoteSettings = false, emoteVisionHold = 4, emoteVisionStill = true, emoteVisionPadGrab = "PADLSTICK",
		emoteStyle = false, emoteVisionLook = "banner", emoteVisionScale = 1.5, emoteFont = "general", emoteOutline = 2 }
end
if not new then
	CinematicDB = Off()
	for key, value in pairs({ profile = "Live", liveProfile = "Live", profileChosen = true, emoteLookOldDefault = old or nil,
		profiles = { Live = {}, Off = Off(), On = { emoteVisionPlates = true, emoteVisionLook = "banner", emoteVisionHold = 4, emoteVisionBuffs = true } },
		profileResetPoints = { Off = { settings = Off() } }, profileBackups = { Off = { { settings = Off() } } },
		deletedProfiles = { Gone = { backups = { { settings = Off() } } } } }) do CinematicDB[key] = value end
	-- (Saved by the version right before this one: every older once-only step done, ours not.)
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("%f[%w]db%.([%a]+V%d+) = true") do
		if key ~= "emotePageV1" then CinematicDB[key] = true end
	end
	steps:close()
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db, D = ns.db, ns.DEFAULTS
Check("the update ran", db.emotePageV1 == true, db.emotePageV1)
local LOOK = old and "classic" or D.emoteVisionLook
local function Value(store, key) if store[key] == nil then return D[key] end return store[key] end
local function Kept(name, store)
	for _, key in ipairs({ "emoteVisionBuffs", "emoteVisionGuild", "emoteVisionAlly", "emoteVisionAchievement" }) do
		Check(name .. ": Nameplates off keeps " .. key .. " off", store[key] == false, store[key])
	end
	Check(name .. ": a card that needs no plate stays on", Value(store, "emoteVisionRes") == true)
	for _, key in ipairs({ "emoteVisionHold", "emoteVisionStill", "emoteVisionRepeats", "emoteVisionRepeatMins", "emoteVisionGroupBuffs",
		"emoteVisionPadGrab", "emoteVisionPortrait", "emoteVisionScale" }) do
		Check(name .. ": " .. key .. " as it starts", Value(store, key) == D[key], store[key])
	end
	Check(name .. ": the look its tab showed off", Value(store, "emoteVisionLook") == LOOK, store.emoteVisionLook)
	Check(name .. ": the words' own font and outline, not General's", store.emoteFont == "game" and store.emoteOutline == 0, store.emoteFont)
	Check(name .. ": the look's switch back on, the others gone", store.emoteStyle ~= false and store.emoteVisionPlates == nil
		and store.emoteSettings == nil, store.emoteStyle)
end
if new then
	Check("a new player's: as it starts", Value(db, "emoteVisionHold") == D.emoteVisionHold and Value(db, "emoteVisionLook") == D.emoteVisionLook
		and Value(db, "emoteVisionBuffs") == D.emoteVisionBuffs)
else
	Check("loaded as an existing player", not ns.newInstall)
	Kept("live", db)
	Kept("a profile", db.profiles.Off)
	Kept("a reset point", db.profileResetPoints.Off.settings)
	Kept("a backup", db.profileBackups.Off[1].settings)
	Kept("a deleted profile's backup", db.deletedProfiles.Gone.backups[1].settings)
	local on = db.profiles.On
	Check("tabs that were on: yours stay", on.emoteVisionLook == "banner" and on.emoteVisionHold == 4 and on.emoteVisionBuffs == true, on.emoteVisionLook)
	-- What the card's words resolve to is what they did with the tab off (nothing of General's).
	db.styleFont, db.visionsStyleFont = "Fonts\\MORPHEUS.TTF", "Fonts\\MORPHEUS.TTF"
	local after = ns.StyleLook("emoteVision", false)
	local before = ns.StyleLook("emoteVision", true)
	for key in pairs(before) do
		if key:find("^emote") and not key:find("Border[RGB]$") and key ~= "emoteBorderSize" then
			Check("drawn as before: " .. key, after[key] == before[key], tostring(before[key]) .. " > " .. tostring(after[key]))
		end
	end
end
local code = Off()
ns.EmotePageForImport(code)
Kept("an older shared code", code)
local share = assert(io.open("Profiles/Share.lua", "rb"))
local text = share:read("*a")
share:close()
local since, stamp = text:match("< (%d+) and ns%.EmotePageForImport"), text:match("defaultsSince = (%d+)")
Check("codes made now aren't changed again", since and stamp and tonumber(stamp) >= tonumber(since), tostring(since) .. " / " .. tostring(stamp))
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
