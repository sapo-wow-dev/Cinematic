-- The UI back on screen (a CineShot over, Alt+Z, our key): the frames CineMode fades, back at the alpha they had (the audit
-- kit's matrix; card Tools/audits/2026-12-29-ui-shown-fades.md):
--   python -I Tools/offline/run.py Tools/offline/uishownmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/uishownmatrix.lua forever --base <ref>
-- As UIParent shows, the game sets every frame it lays out itself at full alpha (its ManagedFrameSystem: the Cooldown
-- Manager's bars). Here the game's part is a faded frame set to 1. fight: in one or not. ui: comes back, or was never hidden
-- (another addon's own change of an alpha: the pass's timer finds it, as before). Each cell: how soon it's faded again.
-- The real update tick, on pretend time.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now, fight = 100, false
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
	UnitIsDeadOrGhost = function() return false end
	IsModifierKeyDown = function() return false end
	IsSwimming, IsIndoors, IsFalling = function() return false end, function() return false end, function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end }, { __index = function() return function() end end })
end)
Minimap.GetZoom, Minimap.SetZoom, Minimap.GetZoomLevels = function() return 0 end, function() end, function() return 3 end
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")
ns.IsChatActive = function() return false end
ns.ChatCamImmersive = function() return false end
ns.CursorPosition = function() return 100, 100 end
ns.AnyUnitPartHidden = function() return false end
ns.EditModeActive = function() return false end
ns.OnTaxi = function() return false end
for _, key in ipairs(ns.HANDLE_SWITCHES or {}) do ns.db[key] = true end
ns.BumpSettings()
local ticker
for _, frame in ipairs(wow.frames) do
	local on = frame._events
	if on and on.PLAYER_STARTED_MOVING and on.PLAYER_LEVEL_UP and on.NAME_PLATE_UNIT_ADDED then ticker = frame end
end
if not ticker._scripts.OnUpdate then wow.Fire("PLAYER_ENTERING_WORLD", true, false) end
local Tick = ticker._scripts.OnUpdate
local passes = 0
local update = ns.UpdateFrames
ns.UpdateFrames = function(...)
	passes = passes + 1
	return update(...)
end
local function Step()
	now = now + 1 / 30
	pcall(Tick, ticker, 1 / 30)
end
local function Run(seconds) for _ = 1, seconds * 30 do Step() end end
ns.fadeDemo = true -- (frames as in CineMode)
Run(4)
Matrix.Run({
	name = "ui-shown",
	fixed = { client = client },
	dims = { { "fight", { "no", "yes" } }, { "ui", { "comes back", "never hidden" } } },
	cell = function(c)
		fight = c.fight == "yes"
		wow.Fire(fight and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
		Run(12)
		-- (Up to just after a pass, the timer far off.)
		local n = passes
		for _ = 1, 30 * 7 do
			Step()
			if passes > n then break end
		end
		if c.ui == "comes back" then
			local shown = UIParent:GetScript("OnShow")
			if shown then shown(UIParent) end
		end
		n = passes
		local from = now
		for _ = 1, 30 * 7 do
			Step()
			if passes > n then break end
		end
		if passes == n then return "never" end
		return now - from < 0.2 and "at once" or "at its timer"
	end,
	pins = { { "", "at its timer" }, { "ui=comes back", "at once" } },
})
