-- The explore index saved for the account (Visions/CardMoments.lua), offline,
-- Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/exploreindexsaved.lua [forever|retail] < /dev/null
-- 2026-12-08: its build, the whole achievement list walked at 4 ms a frame
-- from 10 s after every login and /reload, was 81% of our time in a recording
-- that began near one. Now saved in CinematicDB.exploreIndex by the game's
-- build and language, and walked at 1 ms a frame only when that changes.
-- Checked on a made-up achievement list (a meta achievement over an Explore
-- one, and filler): the walk keeps to its budget; a whole walk is saved; the
-- next login loads it with no walk and the same answers; a new game build, a
-- new language or an older saved shape walk again; an empty walk isn't saved;
-- Reset Settings keeps it.
local client = arg and arg[1] or "forever"
local timers = {}
local calls = 0
local version, locale = "1.60.1", "enUS"
local listed = true -- (false: the game lists no categories)
-- (Achievements: 100 "Explore Kalimdor" over 200 "Explore The Barrens", and
-- FILLER more, each with three steps of no interest.)
local FILLER = 60
local NAMES = { [100] = "Explore Kalimdor", [200] = "Explore The Barrens" }
local STEPS = {
	[100] = { { "Explore The Barrens", 8, false, 200 } },
	[200] = { { "Ratchet", 43, true }, { "The Crossroads", 43, false } },
}
local LIST = { 100 }
for i = 1, FILLER do
	local id = 1000 + i
	LIST[#LIST + 1] = id
	NAMES[id] = "Filler " .. i
	STEPS[id] = { { "a", 0, false }, { "b", 0, false }, { "c", 0, false } }
end
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	C_Timer.NewTicker = function() return { Cancel = function() end } end
	GetBuildInfo = function() return version, "0", "", 16001 end
	GetLocale = function() return locale end
	GetCategoryList = function() calls = calls + 1 return listed and { 1 } or {} end
	GetCategoryNumAchievements = function() calls = calls + 1 return #LIST end
	GetAchievementInfo = function(a, b)
		calls = calls + 1
		if b then return LIST[b] end
		return a, NAMES[a]
	end
	GetAchievementNumCriteria = function(id) calls = calls + 1 return #(STEPS[id] or {}) end
	GetAchievementCriteriaInfo = function(id, j)
		calls = calls + 1
		local s = STEPS[id] and STEPS[id][j]
		if not s then return nil end
		return s[1], s[2], s[3], 0, 0, "", 0, s[4]
	end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)

local explore
for _, fn in ipairs(timers) do
	local info = debug.getinfo(fn, "S")
	if info.source:find("CardMoments.lua", 1, true) then
		for i = 1, 20 do
			local name, value = debug.getupvalue(fn, i)
			if not name then break end
			if name == "explore" then explore = value end
		end
	end
end
assert(explore, "no explore table (CardMoments.lua's login timer)")

local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end

-- (A clock moving 0.1 ms each time it's read, as the walk's budget checks do.)
local now = 0
debugprofilestop = function() now = now + 0.1 return now end -- luacheck: ignore 121

-- (A login: nothing kept in memory; returns the game calls, the frames the
-- walk took and the most clock time one frame of it took, ms.)
local function Login()
	explore.index, explore.co, explore.ticker, explore.built, explore.loaded = nil, nil, nil, nil, nil
	explore.walked = nil
	calls = 0
	explore.Index()
	local frames, most = 0, 0
	while explore.co and frames < 100000 do
		local before = now
		explore.Step()
		frames = frames + 1
		most = math.max(most, now - before)
	end
	return calls, frames, most
end
local function Count(t)
	local n = 0
	for _ in pairs(t or {}) do n = n + 1 end
	return n
end

-- 1 The first login: walked, kept to its budget, saved.
CinematicDB.exploreIndex = nil
local walkCalls, frames, most = Login()
Check(walkCalls > FILLER * 3 and explore.built == true and not explore.loaded, "a first login walks the list",
	("%d calls over %d frames"):format(walkCalls, frames))
-- (1 ms, the clock read each budget check: a frame's walk 1.2 ms at most. The old 4 ms: ~4.1.)
Check(most <= 1.25 and frames > 10, "the walk keeps to 1 ms a frame", ("at most %.1f ms a frame"):format(most))
local saved = CinematicDB.exploreIndex
Check(type(saved) == "table" and saved.key == explore.SavedKey(), "the whole walk saved for this build and language",
	saved and saved.key)
local first = { places = Count(explore.index), ratchet = ns.PlaceExplored("Ratchet"),
	crossroads = ns.PlaceExplored("The Crossroads"), zone = explore.zones["The Barrens"],
	zoneOf = explore.zoneOf[200], area = explore.areaAch[200], meta = explore.areaAch[100], walked = explore.walked }
Check(first.places == 2 and first.zone == 200 and first.zoneOf == "The Barrens" and first.area and not first.meta,
	"the walk found the Explore achievement's places and zone",
	("%d places, zone %s"):format(first.places, tostring(first.zone)))

-- 2 The next login: loaded, no walk, the same answers.
walkCalls = Login()
Check(explore.loaded == true and explore.built == true and explore.co == nil, "the next login loads the saved one")
Check(walkCalls == 0, "no achievement walked", walkCalls)
calls = 0
local same = Count(explore.index) == first.places and explore.zones["The Barrens"] == first.zone
	and explore.zoneOf[200] == first.zoneOf and explore.areaAch[200] == first.area and not explore.areaAch[100]
	and explore.walked == first.walked
	and ns.PlaceExplored("Ratchet") == first.ratchet and ns.PlaceExplored("The Crossroads") == first.crossroads
Check(same, "the same places, zones and answers as the walk",
	("Ratchet %s, Crossroads %s"):format(tostring(ns.PlaceExplored("Ratchet")), tostring(ns.PlaceExplored("The Crossroads"))))

-- 3 A new game build, a new language, an older saved shape: walked again.
version = "1.60.2"
walkCalls = Login()
Check(walkCalls > 0 and not explore.loaded, "a new game build walks again", walkCalls)
Check(CinematicDB.exploreIndex.key:find("1.60.2", 1, true) ~= nil, "and saves for the new build", CinematicDB.exploreIndex.key)
locale = "deDE"
walkCalls = Login()
Check(walkCalls > 0 and not explore.loaded, "a new language walks again", walkCalls)
CinematicDB.exploreIndex.key = CinematicDB.exploreIndex.key:gsub("^%d+", "0")
walkCalls = Login()
Check(walkCalls > 0 and not explore.loaded, "an older saved shape walks again", walkCalls)
CinematicDB.exploreIndex.zoneOf = nil
walkCalls = Login()
Check(walkCalls > 0 and not explore.loaded, "a saved one missing a part walks again", walkCalls)

-- 4 An empty walk (the game lists nothing yet): not saved over the good one.
local good = CinematicDB.exploreIndex
listed = false
Login()
Check(CinematicDB.exploreIndex == good, "an empty walk isn't saved")
listed = true

-- 5 Reset Settings keeps it (Profiles.lua's RESET_KEEPS).
local src = io.open("Profiles/Profiles.lua"):read("*a")
local keeps = src:match("local RESET_KEEPS = (%b{})")
Check(keeps and keeps:find('"exploreIndex"', 1, true) ~= nil, "Reset Settings keeps it")

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)
