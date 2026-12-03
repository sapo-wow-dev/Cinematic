-- The plates' moving flag with the Nameplates page off (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-03-plates-off-quiet.md):
--   python -I Tools/offline/run.py Tools/offline/platesoffquietmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platesoffquietmatrix.lua forever --base <ref>
-- ns.UpdatePlates (Effects.lua) with the page's master switch off returns
-- before the pass that sets plates.quiet, so it stayed as the page left it:
-- "fading" for good if it went off mid-fade (Core.lua's idleTick.RestMoving
-- then ran the tick's second half every tick, and the pace reading it
-- would hold the full pace). Each cell: plates.quiet after a run with the
-- page off ("moving" for false, else "quiet"). before: the flag as the page
-- left it. parts: the plate parts' own fade (ns.UpdatePlateParts' answer:
-- fading, settled, or real: the real one, 40 runs of 0.1 s, settled by then).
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
local UpdatePlateParts = ns.UpdatePlateParts

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "plates-off-quiet",
	fixed = { client = client },
	dims = {
		{ "before", { "moving", "still" } },
		{ "parts", { "fading", "settled", "real" } },
	},
	cell = function(c)
		local was = ns.db.handlePlates
		ns.db.handlePlates = false
		ns.plates.quiet, ns.plates.rollOnly = c.before == "still", false
		if c.parts ~= "real" then
			ns.UpdatePlateParts = function() return c.parts == "fading" end
		end
		for _ = 1, c.parts == "real" and 40 or 1 do
			T.Advance(0.1)
			ns.UpdatePlates(true, 0.1)
		end
		ns.UpdatePlateParts = UpdatePlateParts
		local out = ns.plates.quiet == false and "moving" or "quiet"
		ns.db.handlePlates = was
		ns.plates.quiet = true
		return out
	end,
	pins = {
		-- (Moving only while the parts fade, whatever it was before.)
		{ "", "quiet" },
		{ "parts=fading", "moving" },
	},
})
