-- WoW Forever's raid aura stand-in at a /reload (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-23-frames-raid-aura-reload.md):
--   python -I Tools/offline/run.py Tools/offline/raidaurareloadmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/raidaurareloadmatrix.lua forever --base <ref>
-- Runs qdd2a and qddf7 (2026-12-23, the kit's /reload at 5, 5, 5, 3 and 3, 3, 3 errors, none with the setting
-- let go first): a /reload with the Buffs setting at 0 (the row faded in a group) errors Blizzard_PrivateAurasUI
-- at the next login; the same /reload with the setting at 1 (let go a second before) does not. Our let-go at
-- PLAYER_LOGOUT is too late: switching the setting has the game rebuild its raid frames, in the middle of the
-- teardown. The rule: a reload (C_UI.Reload, which the typed /reload, the macro and the add-on list all call)
-- lets the aura switches go at once, out of a fight, before the logout begins; logging out or quitting does not
-- go through it, so its let-go stays at PLAYER_LOGOUT.
-- Each cell: the game's raidFramesDisplayBuffs right after the exit's first call (the reload call; nothing for
-- the logout) and once PLAYER_LOGOUT has run.

local client = arg and arg[1] or "forever"
local timers = {}
local cvars = { raidFramesDisplayBuffs = "1", raidFramesDisplayDebuffs = "1", Sound_MusicVolume = "0.4", Sound_EnableMusic = "0" }
local fight, grouped = false, false
local nsRef
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetCVar = function(name) return cvars[name] end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	InCombatLockdown = function() return fight end
	IsInGroup = function() return grouped end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end
	C_UI = C_UI or {}
	-- (The game's: the reload itself happens a frame on. Hooks never run offline (Tools/offline/wow.lua), so the
	-- stand-in runs what the hook calls, ns.RaidAuraReload, when the code has it: the old code has none.)
	C_UI.Reload = function()
		if nsRef and nsRef.RaidAuraReload then nsRef.RaidAuraReload() end
	end
	if client == "forever" then CompactUnitFrame_UtilSetBuff = false end -- (Forever: aura icons out of reach)
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
nsRef = ns
ns.IsCineModeOn = function() return false end
ns.db.enabled = true

-- (The stand-in: made by its scanner, found by its CVar set.)
local scanners
for i = 1, 10 do
	local name, value = debug.getupvalue(ns.AddScanner, i)
	if name == "scanners" then scanners = value end
end
for _, fn in ipairs(scanners or {}) do
	for i = 1, 30 do
		local name = debug.getupvalue(fn, i)
		if not name then break end
		if name == "AURA_CVAR_ROWS" then pcall(fn) end
	end
end
local set, standIn
for _, each in ipairs(ns.cvarSets) do
	if each.label == "Raid raidbuffs off" then set = each end
end
for _, frame in ipairs(wow.frames) do
	if set and frame.cvarSet == set then standIn = frame end
end
local alpha = 1
if standIn then rawset(standIn, "GetAlpha", function() return alpha end) end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = client == "retail" and "raid-aura-reload-retail" or "raid-aura-reload",
	fixed = { client = client },
	dims = {
		{ "world", { "held", "free" } },
		{ "fight", { "yes", "no" } },
		-- (logout before reload: the code keeps its reload flag till the UI is gone, so a reload out of a fight
		-- comes last among the held cells, as it does in the game.)
		-- (refused: the reload call, and no reload: B149, the flag stayed all session and the switches with it.)
		{ "exit", { "logout", "reload", "refused" } },
	},
	cell = function(c)
		if not standIn then return "no stand-in" end
		-- (The world before the exit: held = the row faded in a group, our 0 written; free = the game's 1.)
		fight = false
		grouped, alpha = c.world == "held", c.world == "held" and 0 or 1
		wow.Fire("GROUP_ROSTER_UPDATE")
		if cvars.raidFramesDisplayBuffs ~= (c.world == "held" and "0" or "1") then
			return "start not set: " .. cvars.raidFramesDisplayBuffs
		end
		fight = c.fight == "yes"
		if c.exit == "refused" then
			timers = {}
			C_UI.Reload()
			for _, t in ipairs(timers) do if t.delay <= 10 then t.fn() end end
			fight = false
			wow.Fire("GROUP_ROSTER_UPDATE") -- (someone joins)
			local after = cvars.raidFramesDisplayBuffs
			grouped, alpha = false, 1
			wow.Fire("GROUP_ROSTER_UPDATE")
			cvars.raidFramesDisplayBuffs, cvars.raidFramesDisplayDebuffs = "1", "1"
			return "later=" .. after
		end
		local before
		if c.exit == "reload" then
			C_UI.Reload()
		end
		before = cvars.raidFramesDisplayBuffs
		local ok, err = pcall(wow.Fire, "PLAYER_LOGOUT")
		local out = ("before=%s after=%s%s"):format(before, cvars.raidFramesDisplayBuffs, ok and "" or (" logout error: " .. tostring(err)))
		-- (Back to free for the next cell, a reload's flag gone as in a new UI.)
		for _, t in ipairs(timers) do t.fn() end
		timers = {}
		fight, grouped, alpha = false, false, 1
		wow.Fire("GROUP_ROSTER_UPDATE")
		cvars.raidFramesDisplayBuffs, cvars.raidFramesDisplayDebuffs = "1", "1"
		return out
	end,
	pins = {
		{ "", "before=1 after=1" },
		-- (Held, out of a fight: the logout's let-go writes it back, as it always did.)
		{ "world=held exit=logout fight=no", "before=0 after=1" },
		-- (Held, a reload out of a fight: let go at once, before the logout.)
		{ "world=held exit=reload fight=no", "before=1 after=1" },
		-- (Held, in a fight: a secure switch waits out fights, so a reload or logout in one leaves it at 0, as before;
		-- the next login's restore puts yours back.)
		{ "world=held fight=yes", "before=0 after=0" },
		{ "world=held exit=refused", "later=0" },
		{ "world=free exit=refused", "later=1" },
		{ "client=retail", "no stand-in" },
	},
})
