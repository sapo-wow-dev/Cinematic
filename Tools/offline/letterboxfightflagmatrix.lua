-- The letterbox's moving flags in a fight (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-03-letterbox-fight-flag.md):
--   python -I Tools/offline/run.py Tools/offline/letterboxfightflagmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/letterboxfightflagmatrix.lua forever --base <ref>
-- ns.UpdateLetterbox (Letterbox.lua) holds the bars through a fight that starts
-- with the world squeezed between them (the world can't move in one) and
-- returned before its flags: a fight begun mid-slide (letterboxMoving) or with
-- the bars marked to draw again (letterboxDirty) read as moving the whole
-- fight (Core.lua's idleTick.RestMoving). Each cell: the flags after the bars
-- slid in with Squeeze the world on, the flag as the cell says, then 40 runs
-- of 0.1 s with CineMode gone ("moving", "dirty" or "down"). fight: in one for
-- those runs (with the world squeezed), or not; then: still in it, or after
-- its end (PLAYER_REGEN_ENABLED: what was held is drawn).
local client = arg and arg[1] or "forever"
-- (Loaded each file on its own, a load error warned, as settleholdmatrix.lua:
-- a file another session is half way through editing doesn't stop it. Inline:
-- audit.py copies only its own harness into the old code's tree.)
-- luacheck: push ignore 111 112 113 121 122
local T = { now = 1000, fight = false }
package.path = "Tools/offline/?.lua;" .. package.path
T.wow = dofile("Tools/offline/wow.lua")
T.wow.Install(client)
T.ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk, err = loadfile((line:gsub("\\", "/")))
		local ok, runErr = chunk ~= nil, err
		if chunk then ok, runErr = pcall(chunk, "Cinematic", T.ns) end
		if not ok then T.wow.Warn(line .. ": " .. tostring(runErr)) end
	end
end
T.wow.Fire("ADDON_LOADED", "Cinematic")
T.wow.Fire("PLAYER_LOGIN")
GetTime = function() return T.now end
InCombatLockdown = function() return T.fight end
UnitAffectingCombat = function() return T.fight end
UnitIsDeadOrGhost = function() return false end
IsModifierKeyDown = function() return false end
GameTooltip = GameTooltip or {}
GameTooltip.IsShown = function() return false end
-- luacheck: pop
T.ns.OnTaxi = function() return false end
T.ns.IsChatActive = function() return false end
T.ns.ChatCamImmersive = function() return false end
T.ns.CursorPosition = function() return 100, 100 end
T.ns.AnyUnitPartHidden = function() return false end
function T.Advance(seconds) T.now = T.now + seconds end
function T.SetFight(on) T.fight = on and true or false end
local ns = T.ns

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "letterbox-fight-flag",
	fixed = { client = client },
	dims = {
		{ "fight", { "yes", "no" } },
		{ "before", { "moving", "dirty", "still" } },
		{ "then", { "inFight", "afterFight" } },
	},
	cell = function(c)
		if c.fight == "no" and c["then"] == "afterFight" then return "n/a" end
		local wasBox, wasWorld = ns.db.letterbox, ns.db.letterboxWorld
		ns.db.letterbox, ns.db.letterboxWorld = true, true
		T.SetFight(false)
		for _ = 1, 40 do
			T.Advance(0.1)
			ns.UpdateLetterbox(true, 0.1)
		end
		if not (ns.worldSqueeze or ns.worldSqueezeTop) then return "not squeezed (stand-in)" end
		ns.letterboxMoving, ns.letterboxDirty = c.before == "moving", c.before == "dirty"
		T.SetFight(c.fight == "yes")
		for _ = 1, 40 do
			T.Advance(0.1)
			ns.UpdateLetterbox(false, 0.1)
		end
		if c["then"] == "afterFight" then
			T.SetFight(false)
			T.wow.Fire("PLAYER_REGEN_ENABLED")
		end
		local out = ns.letterboxMoving and "moving" or ns.letterboxDirty and "dirty" or "down"
		-- (Put back: the bars out, the world whole.)
		T.SetFight(false)
		for _ = 1, 40 do
			T.Advance(0.1)
			ns.UpdateLetterbox(false, 0.1)
		end
		ns.db.letterbox, ns.db.letterboxWorld = wasBox, wasWorld
		for _ = 1, 40 do
			T.Advance(0.1)
			ns.UpdateLetterbox(false, 0.1)
		end
		return out
	end,
	pins = {
		-- (Held or at rest: nothing moving.)
		{ "", "down" },
		-- (The fight's end: drawn again, what was asked meanwhile.)
		{ "then=afterFight", "dirty" },
		{ "fight=no then=afterFight", "n/a" },
	},
})
