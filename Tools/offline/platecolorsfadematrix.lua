-- Default's plate colors fading, and the plates' pass (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-03-plate-colors-fade.md):
--   python -I Tools/offline/run.py Tools/offline/platecolorsfadematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platecolorsfadematrix.lua forever --base <ref>
-- ns.UpdatePlateParts (PlateParts.lua) eases Default's colors (levels.KindColors)
-- in and out by their Show in row, but its answer ("something changed: keep the
-- plates' pass going") left the colors out, so with nothing else moving the
-- pass rested (plates.quiet) and the colors stopped part way till its next
-- look. Each cell: ns.UpdatePlateParts' answer on a run part way through,
-- "changed" or "same". colours: their wanted level just flipped (fading, in
-- or out) or as it was (settled). page: the Nameplates page on or off.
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
local Wanted = ns.PlateKindColoursWanted
local wanted = false
ns.PlateKindColoursWanted = function() return wanted end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "plate-colors-fade",
	fixed = { client = client },
	dims = {
		{ "colours", { "fadeIn", "fadeOut", "settled" } },
		{ "page", { "on", "off" } },
	},
	cell = function(c)
		local was = ns.db.handlePlates
		ns.db.handlePlates = c.page == "on"
		-- (Everything settled first: long runs at the start state.)
		wanted = c.colours == "fadeOut"
		for _ = 1, 20 do
			T.Advance(1)
			ns.UpdatePlateParts(true, 1, true)
		end
		if c.colours ~= "settled" then wanted = not wanted end
		T.Advance(0.02)
		ns.UpdatePlateParts(true, 0.02, true) -- (the flip's first step)
		T.Advance(0.02)
		local out = ns.UpdatePlateParts(true, 0.02, true) and "changed" or "same"
		for _ = 1, 20 do
			T.Advance(1)
			ns.UpdatePlateParts(true, 1, true)
		end
		ns.db.handlePlates = was
		return out
	end,
	pins = {
		{ "", "changed" },
		{ "colours=settled", "same" },
	},
})
ns.PlateKindColoursWanted = Wanted
