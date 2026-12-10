-- One game setting held by two of Cinematic's sets at once (Core.lua's
-- ns.ApplyCVarSet / CheckHeldCVar), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-cvar-two-holders.md):
--   python -I Tools/offline/run.py Tools/offline/cvarholdersmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cvarholdersmatrix.lua --base <ref>
-- Two sets, each kept (keep: its page holds the game's value, a change
-- outside it is written back), "your change wins" (playerWins) or plain;
-- the same value or opposite ones; either taking hold first; you changing
-- the setting yourself while both hold, or not; either letting go first.
-- Read while both hold, after your change, after one let go, after both.
-- The rules (2026-12-10, the user's Damage numbers off for good: CineMode's
-- Hide combat text and Combat Text Style's Your damage both held them):
--   - held: the last set to take hold's value.
--   - your change, a kept set among them: written back (the last kept or
--     "wins" set's value), yours stays saved: back once both let go.
--   - your change, no kept set, a "wins" one: yours stands, through both
--     letting go (neither writes its value over it).
--   - your change, plain sets only: nothing watches; the other's value as
--     one lets go, yours from before at the end (as a camera's speeds).
--   - no change: the other's value as one lets go, yours at the end.
-- A second matrix runs the same rules on every real pair of sets that hold
-- one setting (dev tests' and probes' own sets left out).

local client = arg and arg[1] or "forever"
local SETTING = "cineHeldSettingTest"
local cvars = { [SETTING] = "7", Sound_MusicVolume = "1", Sound_EnableMusic = "1" }
local timers = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_CVar = {
		SetCVar = function(name, value) if cvars[name] ~= nil then cvars[name] = tostring(value) end end,
		GetCVar = function(name) return cvars[name] end,
	}
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetCVar = function(name) return cvars[name] end
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		local orig = tbl[name]
		if type(orig) ~= "function" then return end
		tbl[name] = function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end
	end
	-- (Your change: from the game's options, not the addon.)
	debugstack = function() return "Interface/AddOns/Blizzard_Settings/Options.lua:1: in function 'SetValue'" end
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	InCombatLockdown = function() return false end
	-- luacheck: pop
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local function RunTimers()
	for _ = 1, 5 do
		local now = timers
		timers = {}
		for _, fn in ipairs(now) do fn() end
	end
end
local db = ns.db
local Matrix = dofile("Tools/offline/matrix.lua")

local YOURS, CHANGED = "7", "9"

-- What's right, from the two sets as held (first, second), which lets go
-- first, whether you changed it, and when it's read.
local function Right(cvar, first, second, goesFirst, change, read)
	local held = second.values[cvar]
	if read == "held" then return held end
	local stays = goesFirst == first and second or first
	local anyKeep = first.keep or second.keep
	local anyWins = first.playerWins or second.playerWins
	if change == "yours" and anyKeep then
		-- (Written back: the last kept or "wins" set to take hold's value.)
		local back = (second.playerWins and second or first).values[cvar]
		if read == "tick" then return back end
		if read == "one" then return stays.values[cvar] end
		return YOURS
	elseif change == "yours" and anyWins then
		return CHANGED
	elseif change == "yours" then
		if read == "tick" then return CHANGED end
		if read == "one" then return stays.values[cvar] end
		return YOURS
	end
	if read == "tick" then return held end
	if read == "one" then return stays.values[cvar] end
	return YOURS
end

-- Every set let go and the setting back to yours, from the last cell.
local function Fresh(sets, cvar)
	for _, set in ipairs(sets) do
		if set.active then ns.ApplyCVarSet(set, false) end
	end
	RunTimers()
	ns.db = db
	db.savedCVars, db.cvarsLeftAlone = {}, {}
	for _, set in ipairs(sets) do
		for name in pairs(set.values) do if cvars[name] ~= nil then cvars[name] = YOURS end end
	end
	cvars[cvar] = YOURS
end

-- (One set per kind, value and side, kept across cells: a set made afresh
-- each cell left the last cell's still holding.)
local madeSets = {}
local function AllMade()
	local list = {}
	for _, set in pairs(madeSets) do list[#list + 1] = set end
	return list
end

-- One run: both hold, maybe your change, one lets go, the other: the
-- setting at the read.
local function Play(cvar, first, second, goesFirst, change, read)
	local all = AllMade()
	all[#all + 1], all[#all + 2] = first, second
	Fresh(all, cvar)
	ns.ApplyCVarSet(first, true)
	ns.ApplyCVarSet(second, true)
	RunTimers()
	if read == "held" then return cvars[cvar] end
	if change == "yours" then
		SetCVar(cvar, CHANGED)
		RunTimers()
	end
	if read == "tick" then return cvars[cvar] end
	ns.ApplyCVarSet(goesFirst, false)
	RunTimers()
	if read == "one" then return cvars[cvar] end
	ns.ApplyCVarSet(goesFirst == first and second or first, false)
	RunTimers()
	return cvars[cvar]
end

-- Matrix 1: two sets made here, every kind.
local KINDS = { keep = { playerWins = true, keep = true }, wins = { playerWins = true }, plain = {} }
local function Make(kind, value, side)
	local key = kind .. value .. side
	if madeSets[key] then return madeSets[key] end
	local set = { label = "matrix " .. kind .. " " .. side, values = { [SETTING] = value } }
	for k, v in pairs(KINDS[kind]) do set[k] = v end
	madeSets[key] = set
	return set
end
local dims = {
	{ "a", { "keep", "wins", "plain" } },
	{ "b", { "keep", "wins", "plain" } },
	{ "values", { "same", "opposite" } },
	{ "first", { "a", "b" } },
	{ "change", { "none", "yours" } },
	{ "letgo", { "a", "b" } },
	{ "read", { "held", "tick", "one", "both" } },
}
local function Sets(c)
	local a = Make(c.a, "0", "a")
	local b = Make(c.b, c.values == "same" and "0" or "1", "b")
	local first, second = a, b
	if c.first == "b" then first, second = b, a end
	return first, second, c.letgo == "a" and a or b
end
local pins = {}
local function Each(depth, c, fn)
	if depth > #dims then return fn(c) end
	for _, value in ipairs(dims[depth][2]) do
		c[dims[depth][1]] = value
		Each(depth + 1, c, fn)
	end
end
Each(1, {}, function(c)
	local parts = {}
	for _, dim in ipairs(dims) do parts[#parts + 1] = dim[1] .. "=" .. c[dim[1]] end
	local first, second, goes = Sets(c)
	pins[#pins + 1] = { table.concat(parts, " "), SETTING .. "=" .. Right(SETTING, first, second, goes, c.change, c.read) }
end)
local made = Matrix.Run({
	name = "cvar-two-holders",
	fixed = { client = client },
	dims = dims,
	cell = function(c)
		local first, second, goes = Sets(c)
		return SETTING .. "=" .. tostring(Play(SETTING, first, second, goes, c.change, c.read))
	end,
	pins = pins,
})

-- Matrix 2: every real pair holding one setting. (Dev tests' and probes'
-- own sets left out: a test holds its settings for its run alone.)
local function DevOnly(set)
	local label = tostring(set.label):lower()
	return label:find("test") or label:find("probe") or label:find("rule check") or label:find("^matrix ")
end
local holders = {}
for _, set in ipairs(ns.cvarSets) do
	if not DevOnly(set) then
		for cvar in pairs(set.values or {}) do
			holders[cvar] = holders[cvar] or {}
			table.insert(holders[cvar], set)
		end
	end
end
local pairList, byId = {}, {}
local function Id(text) return (tostring(text):gsub("[^%w]+", "_")) end
for cvar, sets in pairs(holders) do
	for i = 1, #sets - 1 do
		for j = i + 1, #sets do
			local id = Id(cvar) .. "__" .. Id(sets[i].label) .. "__" .. Id(sets[j].label)
			pairList[#pairList + 1] = id
			byId[id] = { cvar = cvar, a = sets[i], b = sets[j] }
		end
	end
end
table.sort(pairList)
local realDims = {
	{ "pair", pairList },
	{ "first", { "a", "b" } },
	{ "change", { "none", "yours" } },
	{ "letgo", { "a", "b" } },
	{ "read", { "tick", "one", "both" } },
}
local realPins = {}
local function Real(c)
	local p = byId[c.pair]
	local first, second = p.a, p.b
	if c.first == "b" then first, second = p.b, p.a end
	return p.cvar, first, second, c.letgo == "a" and p.a or p.b
end
for _, id in ipairs(pairList) do
	for _, f in ipairs({ "a", "b" }) do
		for _, ch in ipairs({ "none", "yours" }) do
			for _, l in ipairs({ "a", "b" }) do
				for _, r in ipairs({ "tick", "one", "both" }) do
					local cvar, first, second, goes = Real({ pair = id, first = f, letgo = l })
					realPins[#realPins + 1] = { ("pair=%s first=%s change=%s letgo=%s read=%s"):format(id, f, ch, l, r),
						tostring(Right(cvar, first, second, goes, ch, r)) }
				end
			end
		end
	end
end
local real = Matrix.Run({
	name = "cvar-real-holders",
	fixed = { client = client },
	dims = realDims,
	cell = function(c)
		local cvar, first, second, goes = Real(c)
		-- (A client without the setting: stood in, so the pair is judged.)
		if cvars[cvar] == nil then cvars[cvar] = YOURS end
		return tostring(Play(cvar, first, second, goes, c.change, c.read))
	end,
	pins = realPins,
})
ns.db, CinematicDB = db, db
local fails = (made.fails or 0) + (real.fails or 0)
local settings = 0
for _ in pairs(holders) do settings = settings + 1 end
print(("cvarholdersmatrix %s: %d real pairs over %d settings, %d fails"):format(client, #pairList, settings, fails))
