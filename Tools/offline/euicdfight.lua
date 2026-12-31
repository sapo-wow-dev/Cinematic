-- EllesmereUI's cooldown icons sit in the game's cooldown viewers, so they show in a fight only
-- if the fight's own list (ns.CombatShownFrames) has the viewers (B346):
--   python -I Tools/offline/run.py Tools/offline/euicdfight.lua [forever|retail] < /dev/null
-- Nothing saved for the rows, CineMode staying on in fights. Without EllesmereUI (and before the
-- fix): the viewers not in it. With it: all of them. Says PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local Kit = dofile("Tools/offline/checkkit.lua")
local loaded, fight, now = {}, false, 100
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	C_AddOns.IsAddOnLoaded = function(name) return loaded[name] == true end
	IsAddOnLoaded = C_AddOns.IsAddOnLoaded
	InCombatLockdown = function() return fight end
	GetTime = function() return now end
	-- luacheck: pop
end)
local VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }
ns.db.stayInCombat = true
local function InFight(label, want)
	fight = false
	now = now + 100
	ns.BumpSettings()
	ns.CombatShownFrames(now)
	fight, now = true, now + 100
	wow.Fire("PLAYER_REGEN_DISABLED")
	local shown = ns.CombatShownFrames(now)
	for _, name in ipairs(VIEWERS) do
		local up = shown and shown[name] and true or false
		Kit.Check(("%s: %s %s in the fight"):format(label, name, want and "up" or "hidden"), up == want, up and "up" or "hidden")
	end
	fight = false
	wow.Fire("PLAYER_REGEN_ENABLED")
end
InFight("without EllesmereUI", false)
loaded.EllesmereUI, loaded.EllesmereUICooldownManager = true, true
wow.Fire("ADDON_LOADED", "EllesmereUICooldownManager")
InFight("with EllesmereUI", true)
Kit.Done()
