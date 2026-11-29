-- Who gets Emote Vision's Emote rows on a right-click menu, every state (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-11-29-emote-menu-who.md):
--   python -I Tools/offline/run.py Tools/offline/emotemenuwhomatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/emotemenuwhomatrix.lua --base <ref>
-- The unit the menu is for: a player the game says is one, a player it says
-- isn't (Forever, after you buff them: rule forever.unit.unitisplayer-false),
-- your pet, another player's pet, a guardian or totem (player controlled, no
-- pet), an NPC; its GUID readable or secret (in instances). Each cell: the
-- rows added or why not.
-- The rule (release review 2026-11-29): only other players get them; by GUID
-- when it can be read; with it secret, UnitIsPlayer, and on Forever (where
-- that can say false for players) UnitPlayerControlled; never a pet, guardian
-- or totem.

local client = arg and arg[1] or "forever"
local SECRET = "<secret guid>"
local unitNow = {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	issecretvalue = function(v) return v == SECRET end
	UnitGUID = function() return unitNow.guid end
	UnitIsPlayer = function() return unitNow.isPlayer end
	UnitPlayerControlled = function() return unitNow.controlled end
	UnitIsOtherPlayersPet = function() return unitNow.otherPet end
	UnitIsUnit = function(_, other) return other == "pet" and unitNow.ownPet or false end
	UnitCanAttack = function() return false end
	UnitInParty = function() return false end
	UnitInRaid = function() return false end
	UnitName = function() return "Someone" end
	-- luacheck: pop
end)

local KINDS = {
	player = { isPlayer = true, controlled = true },
	playerNotSaid = { isPlayer = false, controlled = true },
	ownPet = { isPlayer = false, controlled = true, ownPet = true },
	otherPet = { isPlayer = false, controlled = true, otherPet = true },
	guardian = { isPlayer = false, controlled = true },
	npc = { isPlayer = false, controlled = false },
}

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "emote-menu-who-" .. client, -- (per client: the fix changes different cells on each)
	fixed = { client = client },
	dims = {
		{ "unit", { "player", "playerNotSaid", "ownPet", "otherPet", "guardian", "npc" } },
		{ "guid", { "plain", "secret" } },
	},
	cell = function(c)
		local kind = KINDS[c.unit]
		unitNow = {}
		for k, v in pairs(kind) do unitNow[k] = v end
		local isPlayerKind = c.unit == "player" or c.unit == "playerNotSaid"
		unitNow.guid = c.guid == "secret" and SECRET or (isPlayerKind and "Player-1-0001" or "Creature-0-1-2-3-4-5")
		local who, why = ns.EmoteMenuPlayer({ unit = "target", name = "Someone" })
		return who and "rows" or ("none (" .. tostring(why) .. ")")
	end,
	pins = {
		{ "", "none (not a player)" },
		{ "guid=secret", "none (not a player (GUID secret))" },
		{ "unit=player", "rows" },
		{ "unit=playerNotSaid guid=plain", "rows" },
		-- (Secret GUID, the game saying no: Forever's stand-in, UnitPlayerControlled.
		-- A guardian or totem is player controlled too: it can't be told apart there.)
		{ "client=forever unit=playerNotSaid guid=secret", "rows" },
		{ "client=forever unit=guardian guid=secret", "rows" },
	},
})
