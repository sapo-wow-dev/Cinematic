-- A Hearthstone or teleport cast, with Visions and Cameras each loaded or left out (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-25-depart-cast-parts.md):
--   python -I Tools/offline/run.py Tools/offline/departcastpartsmatrix.lua [forever|retail] < /dev/null
-- B162: the cast was noted by the cameras' code alone, so Teleport Vision never showed with Cameras left out. Each
-- cell: the parts loaded, the spell, how the cast goes: what Teleport Vision reads (ns.departCast) half way and after,
-- and whether the tele camera times itself by the cast (ns.DepartTimeLeft).
local client = arg and arg[1] or "forever"
local now, casting = 1000, false
local copies = {}
local PARTS = { both = { true, true }, visions = { true, false }, cameras = { false, true }, neither = { false, false } }
for name, on in pairs(PARTS) do
	-- luacheck: push ignore 111 112 113 121 122
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		CinematicDB = { loadVisions = on[1], loadCameras = on[2] }
		GetTime = function() return now end
		UnitCastingInfo = function() if casting then return "Hearthstone", "", "", now * 1000, (now + 10) * 1000 end end
		C_Spell = C_Spell or {}
		C_Spell.GetSpellName = function(id)
			if id == 8690 then return "Hearthstone" elseif id == 3561 then return "Teleport: Stormwind" end
			return "Spell " .. tostring(id)
		end
	end)
	-- luacheck: pop
	copies[name] = { ns = ns, wow = wow }
end
local SPELL = { hearth = 8690, teleport = 3561, other = 458 }
local function Vision(ns)
	local cast = ns.departCast
	return cast and (cast.kind .. " " .. (cast.done or "on")) or "none"
end
dofile("Tools/offline/matrix.lua").Run({
	name = "depart-cast-parts",
	fixed = { client = client },
	dims = {
		{ "parts", { "both", "visions", "cameras", "neither" } },
		{ "spell", { "hearth", "teleport", "other" } },
		{ "ending", { "arrives", "cancelled", "loading" } },
		{ "pressedagain", { "no", "yes" } },
	},
	cell = function(c)
		local ns, wow = copies[c.parts].ns, copies[c.parts].wow
		local spell = SPELL[c.spell]
		-- (Nothing left from the cell before.)
		casting, now = false, now + 100
		wow.Fire("UNIT_SPELLCAST_STOP", "player", "guid", 8690)
		wow.Fire("UNIT_SPELLCAST_STOP", "player", "guid", 3561)
		ns.departCast = nil
		casting = true
		wow.Fire("UNIT_SPELLCAST_START", "player", "guid", spell)
		now = now + 4
		if c.pressedagain == "yes" then wow.Fire("UNIT_SPELLCAST_FAILED", "player", "guid", spell) end
		local during = Vision(ns)
		local camera = ns.DepartTimeLeft and ns.DepartTimeLeft() and "timed" or "not timed"
		casting = false
		if c.ending == "arrives" then
			now = now + 6
			wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", spell)
			wow.Fire("UNIT_SPELLCAST_STOP", "player", "guid", spell)
		elseif c.ending == "cancelled" then
			wow.Fire("UNIT_SPELLCAST_INTERRUPTED", "player", "guid", spell)
			wow.Fire("UNIT_SPELLCAST_STOP", "player", "guid", spell)
		else
			now = now + 6
			wow.Fire("LOADING_SCREEN_ENABLED")
			wow.Fire("PLAYER_LEAVING_WORLD")
		end
		return ("%s, then %s, camera %s"):format(during, Vision(ns), camera)
	end,
	pins = {
		{ "", "none, then none, camera not timed" },
		{ "spell=hearth", "Hearth on, then Hearth gone, camera timed" },
		{ "spell=teleport", "Teleport on, then Teleport gone, camera timed" },
		{ "spell=hearth ending=cancelled", "Hearth on, then Hearth cancelled, camera timed" },
		{ "spell=teleport ending=cancelled", "Teleport on, then Teleport cancelled, camera timed" },
		-- (Cameras left out: no camera to time.)
		{ "parts=visions spell=hearth", "Hearth on, then Hearth gone, camera not timed" },
		{ "parts=visions spell=teleport", "Teleport on, then Teleport gone, camera not timed" },
		{ "parts=visions spell=hearth ending=cancelled", "Hearth on, then Hearth cancelled, camera not timed" },
		{ "parts=visions spell=teleport ending=cancelled", "Teleport on, then Teleport cancelled, camera not timed" },
		{ "parts=neither", "none, then none, camera not timed" },
	},
})
