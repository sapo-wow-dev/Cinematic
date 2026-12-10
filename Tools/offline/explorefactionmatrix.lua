-- The explore index saved for the account (Visions/CardMoments.lua's
-- explore.SavedKey, Save and Load) by faction, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-explore-faction.md):
--   python -I Tools/offline/run.py Tools/offline/explorefactionmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/explorefactionmatrix.lua forever --base <ref>
-- A character logs in and walks the achievement list (saved by "Alliance",
-- "Horde", a faction not known yet ("nil", very early), or "old": a save
-- written before the faction was in its key), then a character logs in as
-- Alliance, Horde or with the faction not known. Each cell: the second login
-- loaded the saved index or walked the list, and the save after it: the same
-- one, a new one, or none.
local client = arg and arg[1] or "forever"
local timers = {}
local faction = "Alliance"
local NAMES = { [100] = "Explore Kalimdor", [200] = "Explore The Barrens" }
local STEPS = {
	[100] = { { "Explore The Barrens", 8, false, 200 } },
	[200] = { { "Ratchet", 43, true }, { "The Crossroads", 43, false } },
}
local LIST = { 100 }
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	C_Timer.NewTicker = function() return { Cancel = function() end } end
	GetBuildInfo = function() return "1.60.1", "0", "", 16001 end
	GetLocale = function() return "enUS" end
	UnitFactionGroup = function() return faction, faction end
	GetCategoryList = function() return { 1 } end
	GetCategoryNumAchievements = function() return #LIST end
	GetAchievementInfo = function(a, b)
		if b then return LIST[b] end
		return a, NAMES[a]
	end
	GetAchievementNumCriteria = function(id) return #(STEPS[id] or {}) end
	GetAchievementCriteriaInfo = function(id, j)
		local s = STEPS[id] and STEPS[id][j]
		if not s then return nil end
		return s[1], s[2], s[3], 0, 0, "", 0, s[4]
	end
	-- luacheck: pop
end
dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)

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
local now = 0
debugprofilestop = function() now = now + 0.1 return now end -- luacheck: ignore 121

-- (A login as who: nothing kept in memory, walked to the end if it walks.)
local function Login(who)
	faction = who ~= "nil" and who or nil
	explore.index, explore.co, explore.ticker, explore.built, explore.loaded = nil, nil, nil, nil, nil
	explore.walked = nil
	explore.Index()
	local frames = 0
	while explore.co and frames < 100000 do
		explore.Step()
		frames = frames + 1
	end
	return explore.loaded == true
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "explore-faction",
	fixed = { client = client },
	dims = {
		{ "savedBy", { "Alliance", "Horde", "nil", "old" } },
		{ "loadAs", { "Alliance", "Horde", "nil" } },
	},
	cell = function(c)
		CinematicDB.exploreIndex = nil
		local ok, err = pcall(Login, c.savedBy == "old" and "Alliance" or c.savedBy)
		if not ok then return "error " .. tostring(err) end
		if c.savedBy == "old" and CinematicDB.exploreIndex then
			-- (The key as saved before the faction was in it.)
			CinematicDB.exploreIndex.key = "1|1.60.1|0|enUS"
		end
		local before = CinematicDB.exploreIndex
		local loaded
		ok, loaded = pcall(Login, c.loadAs)
		if not ok then return "error " .. tostring(loaded) end
		local after = CinematicDB.exploreIndex
		local save = after == nil and "none" or after == before and "same" or "new"
		return (loaded and "loaded" or "walked") .. ", save " .. save
	end,
	pins = {
		-- (Saved by its own faction: loaded, no walk.)
		{ "savedBy=Alliance loadAs=Alliance", "loaded, save same" },
		{ "savedBy=Horde loadAs=Horde", "loaded, save same" },
		-- (The other faction's: its own walk, saved over it: one save for the
		-- account, the last faction's.)
		{ "savedBy=Alliance loadAs=Horde", "walked, save new" },
		{ "savedBy=Horde loadAs=Alliance", "walked, save new" },
		-- (Saved before the faction was in the key: walked once, saved anew.)
		{ "savedBy=old loadAs=Alliance", "walked, save new" },
		{ "savedBy=old loadAs=Horde", "walked, save new" },
		-- (The faction not known: walked, nothing saved over what's there.)
		{ "loadAs=nil", "walked, save same" },
		{ "savedBy=nil loadAs=nil", "walked, save none" },
		{ "savedBy=nil loadAs=Alliance", "walked, save new" },
		{ "savedBy=nil loadAs=Horde", "walked, save new" },
	},
})
