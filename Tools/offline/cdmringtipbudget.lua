-- The drain ring's hidden tooltip, one a look (UI/CooldownRing.lua tipBudget,
-- 2026-12-03 spike hunt), offline:
--   python -I Tools/offline/run.py Tools/offline/cdmringtipbudget.lua < /dev/null
-- Three tracked buffs with a ring set whose descriptions have no number (as
-- Lightning Shield's): none is read in a fight; as it ends every one was due
-- at once, each read for the absorb and the charges (6 tooltips in one look,
-- 2.4-2.5 ms at each fight's end, recording forever-1796346838). Now: one a
-- look, the next look asked for the next frame, till none is due; then none
-- for TIP_RETRY (10 s). Old way (ns.perfOld.ringTipAll): all six in one look.
-- 2026-12-04: one build read for both numbers (3 tooltips, not 6), and a
-- tooltip with no number waited for longer each time (10, 20, 40 s ... 5 min):
-- standing still 10 minutes with such buffs, a handful of builds, not ~360
-- (recording forever-1796405615: 16 of 28 KB/s). Old way (ringTipEach): as before.
local now, fighting = 0, false
local built = 0
local timers, later = {}, {}
local tipText -- (the hidden tooltip's line 2; nil: no lines)
local description = "Surrounds the caster with a shield of lightning."

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	UnitGetTotalAbsorbs = function() return 0 end
	C_Spell = C_Spell or {}
	C_Spell.GetSpellDescription = function() return description end
	GetTime = function() return now end
	InCombatLockdown = function() return fighting end
	-- (The next frame's in timers; the size retry's (RetryLater) in later, run
	-- only by the standing-still part below.)
	C_Timer.After = function(delay, fn)
		if delay == 0 then timers[#timers + 1] = fn else later[#later + 1] = { at = now + delay, fn = fn } end
	end
end)
local Make = CreateFrame
CreateFrame = function(kind, name, ...)
	local frame = Make(kind, name, ...)
	if kind == "GameTooltip" then
		frame.SetOwner = function() end
		frame.ClearLines = function() end
		frame.SetSpellByID = function() built = built + 1 end
		frame.NumLines = function() return tipText and 2 or 0 end
	end
	return frame
end
CinematicRingTipTextLeft2 = { GetText = function() return tipText end }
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
	ns.perfOld = old and { ringTipAll = true, ringTipEach = true } or nil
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
Check("every buff's tooltip still read, over the next frames: one build each for both numbers (3)", total == 3, total)
Check("the looks stop once none is due", #timers == 0 and frames <= 7, frames)
built = 0
now = now + 1
ns.CooldownRingUpdate()
Check("1 s later: none again (each retried after 10 s)", built == 0, built)

local _, oldMost, oldTotal = Fight(true)
Check("old way (ringTipAll, ringTipEach): all six in the fight's end look", oldMost == 6 and oldTotal == 6, oldMost .. "/" .. oldTotal)
ns.perfOld = nil

-- Outside a look (the page's reads): no limit, as before.
built = 0
now = now + 100
ns.CooldownRingDescriptionSize(950)
ns.CooldownRingDescriptionSize(951)
Check("outside a look: a tooltip per read", built == 2, built)

-- One build, both numbers: a tooltip with "3 charges" read once.
built = 0
now = now + 100
tipText = "Lasts 10 min. 3 charges."
local charges = ns.CooldownRingDescriptionCharges(960)
local absorb = ns.CooldownRingDescriptionSize(960)
Check("a tooltip's charges found", charges == 3, charges)
Check("its absorb (none) asked after: no second build", built == 1 and absorb == nil, built)
built = 0
now = now + 5
ns.CooldownRingDescriptionSize(960)
Check("5 s later: the absorb not built again", built == 0, built)
tipText = nil

-- Standing still 10 minutes, three buffs with neither number: the size retry
-- runs on its own timer (RetryLater), each look's queued next frames too.
local function Stand(old, ids)
	ns.perfOld = old and { ringTipEach = true } or nil
	while #timers > 0 do NextFrame() end
	for i, icon in ipairs(icons) do
		icon.spell = ids[i]
		ns.SetCooldownRow(ids[i], "ring", "on")
	end
	ns.ApplyCooldownRing() -- (its look, as at login)
	built = 0
	local looks0 = ns.CooldownRingStats.updates
	local start = now
	while now < start + 600 do
		now = now + 0.5
		local due = later
		later = {}
		for _, t in ipairs(due) do
			if t.at <= now then t.fn() else later[#later + 1] = t end
		end
		while #timers > 0 do NextFrame() end
	end
	return built, ns.CooldownRingStats.updates - looks0
end
local oldBuilt, oldLooks = Stand(true, { 970, 971, 972 })
-- (the old way's retry timer, still pending, runs in the new way's minutes)
local newBuilt, newLooks = Stand(false, { 980, 981, 982 })
print(("  10 min standing: tooltips old %d new %d; looks old %d new %d"):format(oldBuilt, newBuilt, oldLooks, newLooks))
Check("old way: a build per number every 10 s (~360)", oldBuilt >= 300, oldBuilt)
Check("new: 3 buffs x at most 7 builds (10, 20, 40, 80, 160, 300 s)", newBuilt >= 3 and newBuilt <= 21, newBuilt)
Check("new: looks follow the waits, not every 10 s", newLooks <= 25 and newLooks < oldLooks / 3, newLooks .. "/" .. oldLooks)
Check("the retry timer still set (a size may come)", #later == 1, #later)

-- Text that comes late (the spell's tooltip shown): found at the next look,
-- whatever the tooltip's wait.
description = "Absorbs 48 damage."
ns.CooldownRingUpdate()
local late = ns.CooldownRingDescriptionSize(980)
Check("a description come late: read at once", late == 48, late)
Check("its ring shown", ns.CooldownRingOf(icons[1]) and ns.CooldownRingOf(icons[1]).icon == icons[1], tostring(ns.CooldownRingOf(icons[1])))
ns.perfOld = nil

print(("cdmringtipbudget: %d failed"):format(fails))
if fails > 0 then os.exit(1) end
