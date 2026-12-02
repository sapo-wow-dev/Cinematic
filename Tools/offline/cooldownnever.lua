-- Cooldown Manager "Never" test (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cooldownnever.lua < /dev/null
-- The Cooldown Manager page's Icon shows Never (2026-11-20: hide a spell's
-- icon, Corruption): the mode read back for a spell on its own, under its
-- base spell, for a whole group and on a numbered line; the page's dropdown and
-- the profile key list have it; and on the stand-in game a
-- Never icon in the Essential bar is faded by the ready pass, a flashing one
-- too, while an Always one next to it isn't. Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)
local now = 100

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("retail", arg and arg[1], function()
	GetTime = function() return now end
	InCombatLockdown = function() return true end
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
-- (The page and its bar tabs on, with every switch above them: a fresh
-- install has the page off, and its spells then follow no mode of ours.)
for _, start in ipairs({ "handleCooldowns", ns.CDM_TABS.essential, ns.CDM_TABS.utility }) do
	local switch = start
	while switch do
		db[switch] = true
		switch = ns.PageSwitchOf(switch)
	end
end
local NEVER, ALWAYS = 172, 980 -- (Corruption, Agony)
Check("db table made at load", type(db.cooldownNeverShow) == "table")

-- The mode, Default's.
db.cooldownNeverShow[NEVER] = true
local mode, own = ns.CooldownSpellMode(NEVER, "essential", false)
Check("spell set Never reads never, its own", mode == "never" and own == true, mode)
local baseSpell = ns.BaseSpell
ns.BaseSpell = function(id) return id == 99172 and NEVER or baseSpell(id) end
Check("its override reads its base's Never", (ns.CooldownSpellMode(99172, "essential", false)) == "never")
ns.BaseSpell = baseSpell
db.cooldownNeverShow[NEVER] = nil
db.cooldownGroupDefaults.utility = { mode = "never" }
Check("group set Never: its spells read never",
	(ns.CooldownSpellMode(NEVER, "utility", false)) == "never")
db.cooldownGroupDefaults.utility = nil

-- In a place group's cell (the grid, 2026-11-22: CooldownRules.lua).
ns.RuleFactsNow = function() return { nocombat = true } end
local group = ns.AddCooldownGroup()
group.places = { any = true }
ns.SetCooldownCell("spell", NEVER, group.id, "never")
Check("a cell's Never used by CooldownSpellMode", (ns.CooldownSpellMode(NEVER, "essential")) == "never")
Check("the page's Otherwise left as it was", (ns.CooldownSpellMode(NEVER, "essential", false)) ~= "never")
ns.RemoveCooldownGroup(group.id)

-- The grid's choices (by its source, UI/CooldownGrid.lua's locals).
local src = io.open("UI/CooldownGrid.lua"):read("*a")
Check("choices list Never", src:find('{ "never", L%["Never"%] }') ~= nil)
Check("OWN_MODES stores never", src:find('never = "cooldownNeverShow"') ~= nil)
local profiles = io.open("Profiles/Profiles.lua"):read("*a")
Check("profiles carry cooldownNeverShow", profiles:find('"cooldownNeverShow"') ~= nil)

-- The fade on the stand-in: two icons in the Essential bar, one Never, one
-- Always; the ready pass run; their targets read back.
local function Icon(id)
	local icon = CreateFrame("Frame")
	icon.GetSpellID = function() return id end
	icon:Show()
	return icon
end
local never, always = Icon(NEVER), Icon(ALWAYS)
local viewer = CreateFrame("Frame", "EssentialCooldownViewer")
viewer:Show()
viewer.itemFramePool = { EnumerateActive = function()
	local list, i = { never, always }, 0
	return function() i = i + 1 return list[i] end
end }
viewer.GetChildren = function() return never, always end
ns.managed[#ns.managed + 1] = { frame = viewer, name = "EssentialCooldownViewer", group = "cooldowns", alpha = 1,
	baseAlpha = 1 }
db.cooldownNeverShow[NEVER] = true
db.cooldownAlwaysShow[ALWAYS] = true
local flashing = ns.CooldownIconFlashing
ns.CooldownIconFlashing = function(icon) return icon == never end -- (its cooldown ending: Never still hides it)
ns.readyPace.due = true
local ok, err = pcall(ns.UpdateReadyOnly, 0.1)
ns.CooldownIconFlashing = flashing
Check("ready pass ran", ok, err)
local probeNever, probeAlways = ns.ReadyIconProbe(NEVER), ns.ReadyIconProbe(ALWAYS)
Check("Never icon found in the bar", probeNever ~= nil)
Check("Never icon faded (target 0)", probeNever and probeNever.target == 0,
	probeNever and tostring(probeNever.target))
Check("Always icon left shown", probeAlways and probeAlways.target ~= 0,
	probeAlways and tostring(probeAlways.target))

-- Flash on ready, timed from the Cooldown Manager's own numbers (Frames.lua,
-- 2026-12-01): an icon showing a spell with Flash on is hooked on its
-- RefreshData (the Cooldown Manager's refresh as a cooldown starts or
-- changes); its isOnActualCooldown, cooldownStartTime and cooldownDuration
-- set one timer for its end, which starts the flash. Its own ready call
-- isn't used: made only for spells with one of the game's alerts set.
db.cooldownNeverShow[NEVER] = nil
-- (A real post hook, as the game's: the stand-in's hooksecurefunc does nothing.
-- And C_Timer.After kept, to fire by hand.)
rawset(_G, "hooksecurefunc", function(object, name, post)
	if type(object) == "string" then object, name, post = _G, object, name end
	local old = object[name]
	object[name] = function(...)
		local results = { old(...) }
		post(...)
		return unpack(results)
	end
end)
local timers = {}
rawset(C_Timer, "After", function(secs, fn) timers[#timers + 1] = { at = now + secs, fn = fn } end)
local function RunTimers()
	local due = {}
	for i = #timers, 1, -1 do
		if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
	end
	for _, t in ipairs(due) do t.fn() end
end
-- (The Cooldown Manager's refresh: it sets these fields, as its item mixin does.)
local function Refresh(icon, active, start, duration)
	icon.isOnActualCooldown, icon.cooldownStartTime, icon.cooldownDuration = active, start, duration
	icon:RefreshData()
end
for _, icon in ipairs({ always, never }) do
	icon.RefreshData = function() end
	icon.HasVisualDataSource_Charges = function() return false end
end
db.cooldownFlash = true
db.cooldownFlashReady[ALWAYS] = true
ns.WakeCooldownFlash() -- (as the page's Flash setter does)
Check("flash: its icon hooked, none on the 0.1 s look", ns.CooldownFlashUnhooked() == 0, ns.CooldownFlashUnhooked())
Refresh(always, true, now, 10)
Check("flash: a cooldown started: its end timed", ns.CooldownFlashDue(always) == now + 10, ns.CooldownFlashDue(always))
now = now + 5
RunTimers()
Check("flash: halfway, no flash yet", not ns.CooldownIconFlashing(always))
now = now + 5.1
RunTimers()
Check("flash: at its end, its timer starts the flash", ns.CooldownIconFlashing(always) == true)
now = now + 10 -- (that flash over)
-- (The global cooldown alone: not its own cooldown, no timer.)
Refresh(always, false, now, 1.5)
Check("flash: the global cooldown alone times nothing", ns.CooldownFlashDue(always) == nil)
-- (Reset before its end: flashed at once.)
Refresh(always, true, now, 30)
now = now + 3
Refresh(always, false, 0, 0)
Check("flash: its cooldown reset before its end: flashed at once", ns.CooldownIconFlashing(always) == true)
now = now + 10
-- (A spell without Flash on: hooked never, nothing.)
Refresh(never, true, now, 5)
now = now + 5.1
RunTimers()
Check("flash: a spell without Flash on doesn't flash", not ns.CooldownIconFlashing(never))
-- (Flash turned off while timed: the timer fires, the hook (still there) does nothing.)
Refresh(always, true, now, 5)
db.cooldownFlashReady[ALWAYS] = nil
now = now + 5.1
RunTimers()
Check("flash: Flash turned off: its timer does nothing", not ns.CooldownIconFlashing(always))
db.cooldownFlashReady[ALWAYS] = true
-- (A cooldown the game won't say: the 0.1 s look for that icon.)
local secretValue = {}
local isSecret = issecretvalue
rawset(_G, "issecretvalue", function(v) return v == secretValue end)
Refresh(always, secretValue, now, 5)
Check("flash: a secret cooldown: that icon on the 0.1 s look", ns.CooldownFlashUnhooked() == 1, ns.CooldownFlashUnhooked())
rawset(_G, "issecretvalue", isSecret)
Refresh(always, false, 0, 0)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
