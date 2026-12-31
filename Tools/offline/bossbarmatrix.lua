-- A boss's card, its look in the letterbox's top bar and No letterbox on Don't show (the audit kit's matrix; card
-- Tools/audits/2026-12-29-boss-card-no-bar.md):
--   python -I Tools/offline/run.py Tools/offline/bossbarmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/bossbarmatrix.lua forever --base <ref>
-- when: you pull with the encounter first, then combat; pulled from range, combat already on; the combat flag
-- on before the encounter, combat's event right after it (flag-first) or half a second on (flag-early); or the boss targeted before the
-- pull. spot: the bar or the middle. letterbox: up, none, or one that comes up with the fight. Each cell: the cards that play.
local client = arg and arg[1] or "forever"
local Kit = dofile("Tools/offline/checkkit.lua")
local clock = Kit.Clock(5000)
local fight, flagged, letterbox, target = false, false, false, false
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	clock.Install()
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight or flagged end
	IsInInstance = function() return true, "raid" end
	GetInstanceInfo = function() return "Molten Core", "raid", 9, "40 Player", 40, 0, false, 409 end
	UnitExists = function(unit) return unit == "player" or unit == "target" and target end
	UnitName = function() return "Ragnaros" end
	UnitLevel = function(unit) return unit == "player" and 60 or -1 end
	UnitClassification = function() return "worldboss" end
	UnitCanAttack = function() return true end
	UnitIsPlayer = function(unit) return unit == "player" end
	UnitIsUnit = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitGUID = function(unit) return unit == "target" and "Creature-0-1-2-3-11502-5" or "Player-1-0001" end
end)
-- luacheck: pop
clock.keepErrors = true -- (other features' timers trip on the stand-in: not this test's)
local Matrix = dofile("Tools/offline/matrix.lua")
local db = ns.db
db.visions, db.cards, db.combatOnEnter, db.combatBossPull, db.combatBossTarget, db.cardCombatBossOn = true, true, true, true, true, true
ns.RowOnNow = function() return true end
ns.LetterboxUp = function() return letterbox end
ns.EnemyNPCRank = function() return "elite" end
local played = {}
local Fire = ns.Cards.Fire
ns.Cards.Fire = function(id, card, force)
	if id == "boss" or id == "combatIn" then played[#played + 1] = id end
	return Fire(id, card, force)
end
local encounter = 700
Matrix.Run({
	name = "boss-card-bar",
	fixed = { client = client },
	dims = { { "when", { "pull", "in-combat", "flag-first", "flag-early", "target" } }, { "spot", { "middle", "bar" } },
		{ "letterbox", { "up", "none", "with-the-fight" } } },
	cell = function(c)
		db[ns.CardKey("Place", "boss")] = c.spot == "bar" and "top" or "screen"
		db[ns.CardKey("BarFallback", "boss")] = "none"
		ns.BumpSettings()
		fight, flagged, target, letterbox = false, false, false, c.letterbox == "up"
		encounter = encounter + 1
		wow.Fire("ENCOUNTER_END", encounter - 1, "Ragnaros", 9, 40, 1)
		wow.Fire("PLAYER_REGEN_ENABLED")
		clock.Advance(400, { step = 1 })
		wow.Fire("PLAYER_ENTERING_WORLD")
		played = {}
		if c.when == "target" then
			target = true
			wow.Fire("PLAYER_TARGET_CHANGED")
			clock.Advance(1)
		else
			if c.when == "in-combat" then
				fight = true
				wow.Fire("PLAYER_REGEN_DISABLED")
				clock.Advance(3)
				played = {}
			end
			local early = c.when == "flag-early"
			flagged = early or c.when == "flag-first"
			wow.Fire("ENCOUNTER_START", encounter, "Ragnaros", 9, 40)
			if early then clock.Advance(0.5) end
			if c.when ~= "in-combat" then
				fight = true
				wow.Fire("PLAYER_REGEN_DISABLED")
			end
			clock.Advance(0.05)
			if c.letterbox == "with-the-fight" then letterbox = true end
			clock.Advance(1)
		end
		return #played == 0 and "none" or table.concat(played, " ")
	end,
	pins = {
		{ "", "boss" },
		{ "spot=bar letterbox=none", "none" },
		{ "spot=bar letterbox=none when=pull", "combatIn" },
		{ "spot=bar letterbox=none when=flag-first", "combatIn" },
		{ "spot=bar letterbox=none when=flag-early", "combatIn" },
		{ "spot=bar letterbox=with-the-fight when=flag-early", "combatIn" }, -- (the letterbox came too late for the boss's)
		{ "spot=bar letterbox=with-the-fight when=target", "none" }, -- (no fight yet: no letterbox)
	},
})
