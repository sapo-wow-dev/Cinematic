-- The drain ring's hidden tooltip, one a look (UI/CooldownRing.lua tipBudget,
-- 2026-12-03 spike hunt), offline:
--   python -I Tools/offline/run.py Tools/offline/cdmringtipbudget.lua < /dev/null
-- Three tracked buffs with a ring set whose descriptions have no number (as
-- Lightning Shield's): none is read in a fight; as it ends every one was due
-- at once, each read for the absorb and the charges (6 tooltips in one look,
-- 2.4-2.5 ms at each fight's end, recording forever-1796346838). Now: one a
-- look, the next look asked for the next frame, till none is due; then none
-- for TIP_RETRY (10 s). Old way (ns.perfOld.ringTipAll): all six in one look.
local now, fighting = 0, false
local built = 0
local timers = {}

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	UnitGetTotalAbsorbs = function() return 0 end
	C_Spell = C_Spell or {}
	C_Spell.GetSpellDescription = function() return "Surrounds the caster with a shield of lightning." end
	GetTime = function() return now end
	InCombatLockdown = function() return fighting end
	-- (Only the next frame's: the 10 s size retry (RetryLater) isn't run here.)
	C_Timer.After = function(delay, fn) if delay == 0 then timers[#timers + 1] = fn end end
end)
local Make = CreateFrame
CreateFrame = function(kind, name, ...)
	local frame = Make(kind, name, ...)
	if kind == "GameTooltip" then
		frame.SetOwner = function() end
		frame.ClearLines = function() end
		frame.SetSpellByID = function() built = built + 1 end
		frame.NumLines = function() return 0 end
	end
	return frame
end
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
for _, start in ipairs({ "handleCooldowns", ns.CDM_TABS.buffs, "cdmStyle" }) do
	local switch = start
	while switch do
		db[switch] = true
		switch = ns.PageSwitchOf(switch)
	end
end

local icons = {}
for _, id in ipairs({ 900, 901, 902 }) do
	local icon = Make("Frame")
	icon.Icon = icon:CreateTexture()
	icon.spell, icon.auraInstanceID = id, 7
	icons[#icons + 1] = icon
	ns.SetCooldownRow(id, "ring", "on")
end
ns.EachCooldownIcon = function(visit)
	for _, icon in ipairs(icons) do visit(icon, icon.spell, "BuffIconCooldownViewer") end
end
ns.IconCooldownInfo = function(icon) return { spellID = icon.spell, linkedSpellIDs = { icon.spell } } end
ns.Reachable = function() return true end

-- (The frames to come: each queued look run, as the game's next frame would.)
local function NextFrame()
	local queued = timers
	timers = {}
	for _, fn in ipairs(queued) do fn() end
	return #queued
end

local function Fight(old)
	ns.perfOld = old and { ringTipAll = true } or nil
	while #timers > 0 do NextFrame() end -- (a look still asked for: run, so the next is asked again)
	built = 0
	now = now + 100 -- (every miss due again)
	fighting = true
	ns.CooldownRingUpdate()
	local inFight = built
	fighting = false
	built = 0
	ns.CooldownRingUpdate() -- (the fight's end: its look)
	local first = built
	local frames, most = 0, first
	while #timers > 0 and frames < 20 do
		built = 0
		NextFrame()
		frames = frames + 1
		if built > most then most = built end
		first = first + built
	end
	return inFight, most, first, frames
end

ns.ApplyCooldownRing()
local inFight, most, total, frames = Fight(false)
Check("in a fight: no tooltip built", inFight == 0, inFight)
Check("the fight's end: at most one tooltip a look", most == 1, most)
Check("every buff's tooltips still read, over the next frames (3 buffs x absorb, charges)", total == 6, total)
Check("the looks stop once none is due", #timers == 0 and frames <= 7, frames)
built = 0
now = now + 1
ns.CooldownRingUpdate()
Check("1 s later: none again (each retried after 10 s)", built == 0, built)

local _, oldMost, oldTotal = Fight(true)
Check("old way: all six in the fight's end look", oldMost == 6 and oldTotal == 6, oldMost .. "/" .. oldTotal)
ns.perfOld = nil

-- Outside a look (the page's reads): no limit, as before.
built = 0
now = now + 100
ns.CooldownRingDescriptionSize(950)
ns.CooldownRingDescriptionSize(951)
Check("outside a look: a tooltip per read", built == 2, built)

print(("cdmringtipbudget: %d failed"):format(fails))
if fails > 0 then os.exit(1) end
