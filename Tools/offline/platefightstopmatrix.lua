-- The fades of a fighting friend's nameplate with something going wrong in them (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-28-plate-fighting-loop.md, B261):
--   python -I Tools/offline/run.py Tools/offline/platefightstopmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platefightstopmatrix.lua forever --base <ref>
-- errors: the plate's redraw never fails, or fails from the start of the fade on. now: the player's fight just started, or just
-- ended (its 3 s hold over). Each cell: how many errors got out to the game (it shows them to the player), and where the
-- plate ends up. The rule: none gets out, and the plate still ends up where it belongs. (A new error each time: the same one
-- five times stops all of Cinematic, which puts everything back by itself.)
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local now, timers, fights = 1000, {}, false
local plate
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
	UnitAffectingCombat = function(unit) return unit == "nameplate1" and fights end
	plate = CreateFrame("Frame")
	C_NamePlate.GetNamePlateForUnit = function(unit) return unit == "nameplate1" and plate or nil end
end)
-- luacheck: pop
local F = ns.PlateFighting
local frame
for i = 1, 60 do
	local name, value = debug.getupvalue(F.State, i)
	if name == "frame" then frame = value end
end
ns.db.fadeInTime, ns.db.fadeOutTime = 0.5, 0.5
local breaks, told = false, 0
ns.RefreshPlateAlpha = function()
	if not breaks then return end
	told = told + 1
	error("the redraw fails, " .. told)
end
local function Pass(seconds)
	local out = 0
	for _ = 1, math.ceil(seconds / 0.05 - 0.001) do
		now = now + 0.05
		local due = timers
		timers = {}
		for _, t in ipairs(due) do if t.at <= now + 0.0001 then t.fn() else timers[#timers + 1] = t end end
		local update = frame:IsShown() and frame:GetScript("OnUpdate")
		if update and not pcall(update, frame, 0.05) then out = out + 1 end
	end
	return out
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "plate-fight-stop",
	fixed = { client = client },
	dims = {
		{ "errors", { "none", "always" } },
		{ "now", { "started", "ended" } },
	},
	cell = function(c)
		breaks = false
		if ns.ReviveLoops then ns.ReviveLoops() end
		F.Off()
		fights = c.now == "ended"
		F.Level("nameplate1", "Friends")
		Pass(1)
		breaks = c.errors == "always"
		fights = not fights
		frame:GetScript("OnEvent")(frame, "UNIT_FLAGS", "nameplate1")
		local out = Pass(6)
		return ("got out=%s level=%.0f"):format(out > 0 and "yes" or "none", F.State("nameplate1"))
	end,
	pins = {
		{ "now=started", "got out=none level=1" },
		{ "now=ended", "got out=none level=0" },
	},
})
