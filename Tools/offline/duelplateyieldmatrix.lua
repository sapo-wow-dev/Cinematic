-- Another addon that keeps switching friendly players' nameplates (or their
-- bars) off in CineMode, on the replay bench (the audit kit's matrix; fix card
-- Tools/audits/2026-12-14-duel-plates-yield.md):
--   python -I Tools/offline/run.py Tools/offline/duelplateyieldmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/duelplateyieldmatrix.lua forever --base <ref>
-- On for Duel Vision alone, ours went back on each time, however slowly the
-- addon came: every friendly player's plate made again each time, without end
-- (B58). A cell: Duel Vision and Emote Vision on or off, which setting the
-- addon switches off, and how often it looks. Seen over 200 s: how many times
-- ours went back on ("few": 1 to 5; "often": more), and how the setting ended.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local Bench = dofile("Tools/sim/bench.lua")
local frameMap = assert(Bench.FrameMap(nil, client), "no frame map")
local FPS, SECONDS = 20, 200
local PLAYERS, NAMES_ONLY = "nameplateShowFriendlyPlayers", "nameplateShowOnlyNameForFriendlyPlayerUnits"
-- (The setting it fights over, what it writes, and ours.)
local OVER = { plates = { PLAYERS, "0", "1" }, bars = { NAMES_ONLY, "1", "0" } }

-- The other addon's write: its own file in the call stack.
local source = "return function(set, name, value) set(name, value) end"
local AddonWrites = (loadstring or load)(source, "@Interface/AddOns/SomePlates/SomePlates.lua")()

local function Case(c)
	local bench = Bench.New({ client = client, fps = FPS, frameMap = frameMap,
		cvars = { [PLAYERS] = "0", [NAMES_ONLY] = "1" } })
	local ns = bench.ns
	local function Play(seconds) for _ = 1, seconds * FPS do bench:Step(1 / FPS) end end
	bench:Fire("PLAYER_ENTERING_WORLD", true, false)
	bench:Fire("LOADING_SCREEN_DISABLED")
	Play(2)
	assert(ns.SetProfile("Cinema"))
	ns.IsInCity = function() return false end
	ns.placeWatch.fresh = false
	ns.db.duelPlates, ns.db.emoteVision = c.duel == "on", c.emote == "on"
	ns.BumpSettings()
	Play(25)
	if not ns.lastCinematic then return "not in CineMode" end
	local cvar, theirs, ours = OVER[c.over][1], OVER[c.over][2], OVER[c.over][3]
	local every, backs, was = tonumber(c.every) * FPS, 0, GetCVar(cvar)
	if was ~= ours then return "not held" end
	for frame = 1, SECONDS * FPS do
		if frame % every == 0 and GetCVar(cvar) == ours then AddonWrites(SetCVar, cvar, theirs) was = theirs end
		bench:Step(1 / FPS)
		local now = GetCVar(cvar)
		if now == ours and was == theirs then backs = backs + 1 end
		was = now
	end
	local err = next(bench.count.errors)
	if err then return "error: " .. err end
	return (backs == 0 and "never" or backs <= 5 and "few" or "often") .. (GetCVar(cvar) == ours and ", ours" or ", theirs")
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "duel-plates-yield",
	fixed = { client = client },
	dims = {
		{ "duel", { "on", "off" } },
		{ "emote", { "on", "off" } },
		{ "over", { "plates", "bars" } },
		{ "every", { "1", "3", "15" } },
	},
	cell = Case,
	pins = {
		{ "duel=on", "few, theirs" },
		-- (Emote Vision needs the plates too: as it was.)
		{ "duel=on emote=on over=plates every=1", "few, theirs" },
		{ "emote=on over=plates every=3", "often, ours" },
		{ "emote=on over=plates every=15", "often, ours" },
		{ "duel=off emote=on over=plates every=1", "few, theirs" },
		{ "duel=off emote=off", "not held" },
		{ "duel=off over=bars", "not held" },
	},
})
-- luacheck: pop
