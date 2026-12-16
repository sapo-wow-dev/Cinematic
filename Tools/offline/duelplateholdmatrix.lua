-- Friendly players' plates in CineMode, held on only while something needs
-- them (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-duel-plates-hold.md), on the replay bench:
--   python -I Tools/offline/run.py Tools/offline/duelplateholdmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/duelplateholdmatrix.lua forever --base <ref>
-- Duel Vision finds a duel by both players' plates and their health bars, so
-- it holds the game's two settings on while it watches (the open world, not a
-- city). Your target a friendly player and Emote Vision's cards want the
-- plates too, and let go of them after. A cell: Duel Vision on or off, the
-- Nameplates page on or off, the open world or a city, and what else wanted
-- them: nothing, a friend targeted now, one targeted and let go of, Emote
-- Vision switched off in CineMode. Then the same in a fight and after it, and
-- with CineMode over. Seen: the game's plates setting and its names-only one
-- ("bars": off, so the plates have bars).
-- (Until 2026-12-12 Duel Vision only kept on what something else had turned
-- on: blind from a login with Emote Vision off, and with it on a friend
-- targeted once left every friendly player's plate on till CineMode ended.)
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local Bench = dofile("Tools/sim/bench.lua")
local frameMap = assert(Bench.FrameMap(nil, client), "no frame map")
local FPS = 20
local PLAYERS, NAMES_ONLY = "nameplateShowFriendlyPlayers", "nameplateShowOnlyNameForFriendlyPlayerUnits"

local function Play(bench, seconds)
	for _ = 1, seconds * FPS do bench:Step(1 / FPS) end
end
local function Seen()
	return (GetCVar(PLAYERS) == "1" and "plates" or "none") .. (GetCVar(NAMES_ONLY) == "0" and "+bars" or "")
end

local played = {}
local function Case(c)
	local key = c.duel .. c.page .. c.place .. c.need
	if played[key] then return played[key] end
	-- (The game's own: no friendly players' plates, names only.)
	local bench = Bench.New({ client = client, fps = FPS, frameMap = frameMap,
		cvars = { [PLAYERS] = "0", [NAMES_ONLY] = "1" } })
	local ns, S = bench.ns, bench.state
	bench:Fire("PLAYER_ENTERING_WORLD", true, false)
	bench:Fire("LOADING_SCREEN_DISABLED")
	Play(bench, 2)
	assert(ns.SetProfile("Cinema"))
	ns.IsInCity = function() return c.place == "city" end
	ns.placeWatch.fresh = false
	ns.db.duelPlates = c.duel == "on"
	ns.db.handlePlates = c.page == "on"
	-- (Its rows by their ticks alone, not by the game's own options: Respect Blizzard setting off.)
	ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs, ns.db.followEnemyNames, ns.db.followFriendlyNames,
	ns.db.followFriendlyNPCNames = false, false, false, false, false, false
	ns.db.emoteVision = c.need == "emoteoff"
	ns.BumpSettings()
	Play(bench, 15)
	if c.need == "target" or c.need == "cleared" then
		S.units.target = { exists = true, guid = "Player-1-00000099", name = "Friend", reaction = 5, hp = 100,
			isplayer = true }
		bench:Fire("PLAYER_TARGET_CHANGED")
		Play(bench, 5)
		if c.need == "cleared" then
			S.units.target = nil
			bench:Fire("PLAYER_TARGET_CHANGED")
		end
	elseif c.need == "emoteoff" then
		ns.db.emoteVision = false
		ns.BumpSettings()
	end
	Play(bench, 25)
	local out = { cine = ns.lastCinematic and Seen() or "not in CineMode" }
	S.player.combat = true
	bench:Fire("PLAYER_REGEN_DISABLED")
	Play(bench, 5)
	out.fight = Seen()
	S.player.combat = false
	bench:Fire("PLAYER_REGEN_ENABLED")
	Play(bench, 40)
	out.fought = Seen()
	ns.db.enabled = false
	ns.BumpSettings()
	Play(bench, 10)
	out.over = Seen()
	out.error = next(bench.count.errors)
	played[key] = out
	return out
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "duel-plates-hold",
	fixed = { client = client },
	dims = {
		{ "duel", { "on", "off" } },
		{ "page", { "on", "off" } },
		{ "place", { "open", "city" } },
		{ "need", { "none", "target", "cleared", "emoteoff" } },
		{ "when", { "cine", "fight", "fought", "over" } },
	},
	cell = function(c)
		local case = Case(c)
		return case.error and ("error: " .. case.error) or case[c.when]
	end,
	pins = {
		{ "", "none" },
		{ "need=target page=on", "plates+bars" },
		{ "need=target page=off", "plates" }, -- (names on their own: no bars)
		-- (The watch: all through, whatever else wants them, a fight too.)
		{ "duel=on page=on place=open", "plates+bars" },
		{ "when=over", "none" }, -- (yours back)
	},
})
-- luacheck: pop
