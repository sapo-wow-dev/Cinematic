-- Tick pips and the Cooldown Manager page's switch (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-03-ticks-page-off.md):
--   python -I Tools/offline/run.py Tools/offline/cdmticksmatrix.lua [forever] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cdmticksmatrix.lua forever --base <ref>
-- A Ticks row on (Moonfire), the page on or off, turned off before your
-- cast or while a clock already runs (the settings bumped as the window
-- does). Seen after the cast and a pass: the pass running (its 10-a-second
-- timer, the combat log's lines, the hits listened to) and your casts
-- listened to.
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Spell = C_Spell or {}
	C_Spell.GetSpellDescription = function(id)
		if id == 8926 then return "Burns the enemy for 36 to 43 Arcane damage and then an additional 52 Arcane damage over 12 sec." end
	end
	C_Spell.GetSpellName = function(id) if id == 8926 then return "Moonfire" end end
end)
local now = 100
GetTime = function() return now end
UnitGUID = function(unit) return unit == "target" and "Creature-mob" or "Player-me" end
UnitExists = function() return true end
C_CombatLog = C_CombatLog or {}
C_CombatLog.AreFilteredEventsEnabled = function() return false end
C_CombatLog.SetFilteredEventsEnabled = function() end
-- luacheck: pop
local db = ns.db
local function Page(on)
	local switch = "handleCooldowns"
	while switch do
		db[switch] = on
		if not on then break end
		switch = ns.PageSwitchOf(switch)
	end
	if ns.BumpSettings then ns.BumpSettings() end
end
local icon = CreateFrame("Frame")
icon.Icon = icon:CreateTexture()
ns.EachCooldownIcon = function(visit) visit(icon, 8926, "UtilityCooldownViewer") end
ns.Reachable = function() return true end
local frame = ns.CooldownTicksFrame
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "ticks-page",
	fixed = { client = client },
	dims = {
		{ "page", { "on", "off" } },
		{ "when", { "before", "running" } },
	},
	cell = function(c)
		Page(true)
		ns.SetCooldownRow(8926, "ticks", true)
		ns.ApplyCooldownTicks()
		now = now + 30 -- (the last cell's clock over)
		if ns.CooldownTicksUpdate then ns.CooldownTicksUpdate() end
		if c.when == "before" then Page(c.page == "on") end
		pcall(ns.CooldownTicksEvent, nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 8926)
		if c.when == "running" then Page(c.page == "on") end
		now = now + 0.1
		if ns.CooldownTicksUpdate then ns.CooldownTicksUpdate() end
		local out = ("pass=%s casts=%s"):format(ns.CooldownTicksRunning() and "on" or "off",
			frame:IsEventRegistered("UNIT_SPELLCAST_SUCCEEDED") and "heard" or "not")
		Page(true)
		return out
	end,
	pins = {
		-- (Page on: a cast starts its clock and the pass.)
		{ "page=on", "pass=on casts=heard" },
		-- (Page off: nothing of it runs or listens.)
		{ "page=off", "pass=off casts=not" },
	},
})
