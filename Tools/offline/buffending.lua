-- Buff running out (UI/BuffEnding.lua, Buffs & Debuffs page) through the real
-- frames pass, on made-up buffs:
--   python -I Tools/offline/run.py Tools/offline/buffending.lua [forever|retail] [kit] < /dev/null
-- Off by default and then no events; a long buff alone comes up as it goes
-- under the time picked, at that moment (the pass's own wake, no polling);
-- goes with a recast, a cancel or its end; short ones, not twice the time,
-- Never and debuffs don't count; the least length, Always (a short one from half
-- its time), only the list, and what each list suggests; hidden in a fight, on a flight and
-- out of CineMode, and right after a fight it's read again; a /reload with one
-- low; secret buffs out of a fight; weapon enchants; beside a new buff's peek.
-- kit: the in-game test (Dev/BuffEndingTest.lua) rehearsed, pretend time.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client, KIT = arg and arg[1] or "forever", arg and arg[2] == "kit"
local W = { now = 1000, fighting = false, taxi = false, secret = false, timers = {}, buffs = {}, lastID = 10, looks = 0 }
local fails, checks = 0, 0
local function Check(ok, what, detail)
	checks = checks + 1
	if not ok then
		fails = fails + 1
		print("  FAIL " .. what .. (detail ~= nil and " (" .. tostring(detail) .. ")" or ""))
	end
end
local SECRET = setmetatable({}, { __tostring = function() return "SECRET" end })
local function Data(b)
	if not b then return nil end
	W.looks = W.looks + 1
	if W.secret then
		return { auraInstanceID = SECRET, name = SECRET, icon = SECRET, spellId = SECRET, duration = SECRET,
			expirationTime = SECRET, isHarmful = SECRET }
	end
	return { auraInstanceID = b.id, name = b.name, icon = b.icon, spellId = b.spell, duration = b.lasts,
		expirationTime = b.ends, applications = 0, isHarmful = b.harmful or false, sourceUnit = "player" }
end
local ns, wow = dofile("Tools/offline/load.lua")(client, KIT and "CinematicDev.toc" or nil, function()
	GetTime = function() return W.now end
	InCombatLockdown = function() return W.fighting end
	UnitAffectingCombat = function() return W.fighting end
	UnitOnTaxi = function() return W.taxi end
	UnitIsUnit = function(a, b) return a == b end
	GetCursorPosition = function() return 900, 100 end
	IsMouselooking = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead, UnitIsGhost = UnitIsDeadOrGhost, UnitIsDeadOrGhost
	GetMouseFoci = function() return { WorldFrame } end
	GetMouseFocus = function() return WorldFrame end
	ChatEdit_GetActiveWindow = function() return nil end
	issecretvalue = function(v) return rawequal(v, SECRET) end
	C_Timer.After = function(delay, fn) W.timers[#W.timers + 1] = { at = W.now + delay, fn = fn } end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	C_UnitAuras = C_UnitAuras or {}
	C_UnitAuras.GetAuraDataByIndex = function(_, i, filter)
		if W.fighting then error("Auras cannot be accessed when secret while tainted") end
		local at = 0
		for _, b in ipairs(W.buffs) do
			if (b.harmful and "HARMFUL" or "HELPFUL") == filter then
				at = at + 1
				if at == i then return Data(b) end
			end
		end
	end
	C_UnitAuras.GetAuraDataByAuraInstanceID = function(_, id)
		if W.fighting then error("Auras cannot be accessed when secret while tainted") end
		for _, b in ipairs(W.buffs) do if b.id == id then return Data(b) end end
	end
	GetWeaponEnchantInfo = function()
		local left = W.enchant and (W.enchant - W.now) * 1000
		if left and left <= 0 then left = nil end
		return left ~= nil, left, 0, 1, false, nil, 0, 0
	end
	GetInventoryItemTexture = function(_, slot) return slot == 16 and 777 or nil end
end)
local db = ns.db

-- The buff row: nine icons, drawn from the buffs (the weapon enchant last).
local buttons = {}
for i = 1, 9 do
	local b = { buttonInfo = { auraType = "Buff", index = i } }
	b.IsShown = function() return b.shown or false end
	b.GetAlpha = function() return 1 end
	b.GetName = function() end
	b.GetRegions, b.GetChildren = b.GetName, b.GetName
	buttons[i] = b
end
local function Draw()
	local n = 0
	for _, b in ipairs(buttons) do b.shown, b.buttonInfo.texture = false, nil end
	for _, buff in ipairs(W.buffs) do
		if not buff.harmful then
			n = n + 1
			buttons[n].shown, buttons[n].buttonInfo.texture = true, W.fighting and SECRET or buff.icon
			buttons[n].icon = buff.icon
		end
	end
	if W.enchant and W.enchant > W.now then
		n = n + 1
		buttons[n].shown, buttons[n].buttonInfo.texture, buttons[n].icon = true, 777, 777
	end
end
local function Managed(name)
	local frame = CreateFrame("Frame", nil, UIParent)
	frame.IsVisible = function() return true end
	frame.IsShown = frame.IsVisible
	frame.GetRect = function() return 10, 50, 20, 20 end
	frame.IsMouseOver = function() return false end
	return { frame = frame, name = name, group = "buffs", alpha = 0 }
end
wipe(ns.managed)
local buffEntry, debuffEntry = Managed("BuffFrame"), Managed("DebuffFrame")
ns.managed[1], ns.managed[2] = buffEntry, debuffEntry
buffEntry.frame.auraFrames = buttons
BuffFrame, DebuffFrame = buffEntry.frame, debuffEntry.frame
ns.managedVersion = (ns.managedVersion or 0) + 1
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.SpellbookOpen = function() return false end
for _, list in ipairs({ "cineShow", "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "bgShow",
	"worldShow", "cityShow", "groupShow", "instanceShow" }) do
	db[list] = db[list] or {}
	db[list].buffs = false
end
Check(ns.DEFAULTS.buffEnding == false and ns.DEFAULTS.buffEndingSeconds == 120, "off by default, at 2 minutes")
Check(ns.DEFAULTS.buffEndingLongMinutes == 10 and ns.DEFAULTS.buffEndingAlways == "" and ns.DEFAULTS.buffEndingNever == "",
	"10 minutes or longer, both lists empty to start")
db.handleFrames, db.handleBuffs, db.showInBuffs, db.debuffPeek = true, true, true, false
db.buffPeek, db.buffPeekCollapse, db.buffPeekOnlyNew = false, false, true
db.mouseover, db.mouseoverHold = true, 0
ns.RedrawMinimapNow = function() end
db.buffPeekIgnore, db.fadeOutTime = "Fortitude", 0 -- (New buff's Except: not this one's any more)
db.hoverGroups = { { preset = "buffs", name = "Buffs", members = { "buffs" }, triggers = { aura = true } } }

-- The pass as the game runs it: when something wakes it, or at the time it
-- asked for. Never just because time went by.
local wakeAt, passes = nil, 0
ns.WakeFramesAt = function(t, why)
	if t > W.now and why == "buff running out" and (not wakeAt or t < wakeAt) then wakeAt = t end
end
local cine = true
local function Pass()
	passes, wakeAt = passes + 1, nil
	ns.framesWake = nil
	Draw()
	ns.UpdateFrames(cine, 0.2)
	ns.UpdateFrames(cine, 5) -- (the fade done)
end
local function Timers()
	local due = {}
	for i = #W.timers, 1, -1 do
		if W.timers[i].at <= W.now then due[#due + 1] = table.remove(W.timers, i) end
	end
	for _, timer in ipairs(due) do pcall(timer.fn) end
end
local function Change(info)
	wow.Fire("UNIT_AURA", "player", info)
	Pass()
end
local function Wait(seconds)
	local stop = W.now + seconds
	while true do
		local nextTime = stop
		if wakeAt and wakeAt < nextTime then nextTime = wakeAt end
		for _, timer in ipairs(W.timers) do nextTime = math.max(W.now, math.min(nextTime, timer.at)) end
		W.now = nextTime
		Timers()
		for i = #W.buffs, 1, -1 do
			local b = W.buffs[i]
			if b.ends > 0 and b.ends <= W.now then
				table.remove(W.buffs, i)
				wow.Fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { b.id } })
			end
		end
		if (wakeAt and W.now >= wakeAt) or ns.framesWake then Pass() end
		if W.now >= stop then break end
	end
end
local function Gain(name, lasts, left, more)
	W.lastID = W.lastID + 1
	local b = { id = W.lastID, name = name, icon = W.lastID * 100, spell = W.lastID, lasts = lasts,
		ends = lasts > 0 and W.now + (left or lasts) or 0 }
	for key, value in pairs(more or {}) do b[key] = value end
	W.buffs[#W.buffs + 1] = b
	Change({ addedAuras = { Data(b) } })
	return b
end
local function Recast(b)
	b.ends = W.now + b.lasts
	Change({ updatedAuraInstanceIDs = { b.id } })
end
local function Cancel(b)
	for i, each in ipairs(W.buffs) do if each == b then table.remove(W.buffs, i) end end
	Change({ removedAuraInstanceIDs = { b.id } })
end
local function Fight(on)
	if on then
		W.fighting = true
		wow.Fire("PLAYER_REGEN_DISABLED")
	else
		W.fighting = false
		wow.Fire("PLAYER_REGEN_ENABLED")
	end
	Pass()
end
-- The buffs on screen, by name.
local function Up()
	if buffEntry.alpha <= 0 then return "none" end
	local out = {}
	for i, buff in ipairs(W.buffs) do
		if not buff.harmful then out[#out + 1] = buttons[i] and buff.name end
	end
	if W.enchant and W.enchant > W.now then out[#out + 1] = "Enchant" end
	local seen = {}
	for i, name in ipairs(out) do
		if (ns.newBuffFadeLevel[buttons[i]] or 1) > 0 then seen[#seen + 1] = name end
	end
	return #seen > 0 and table.concat(seen, ", ") or "frame up, all faded"
end
local function Is(want, what) local got = Up() Check(got == want, what .. ": " .. want, "got " .. got) end
local function Clear()
	W.enchant, cine, W.taxi, W.secret = nil, true, false, false
	db.buffEnding = false
	Pass()
	wipe(W.buffs)
	db.buffEnding, db.buffEndingSeconds, db.buffPeek = true, 120, false
	db.buffEndingLongMinutes, db.buffEndingAlways, db.buffEndingNever = 1, "", "4242, Ignored By Name"
	ns.BumpSettings()
	Pass()
	W.now = W.now + 100
end

wow.Fire("PLAYER_ENTERING_WORLD", true, false)
W.now = W.now + 10
Timers()

-- The in-game test through the kit: the player casts again when asked.
if KIT then
	local tickers, on = {}, true
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = W.now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	debugprofilestop = function() return 0 end
	Screenshot = function() end
	ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
	ns.IsCineModeOn = function() return on end
	Cinematic_ToggleCineMode = function() on = not on end
	db.fadeOutTime, db.fadeInTime = 0.5, 0.2
	-- (Well-Rested has more left, and can't be cast: Thorns it must be.)
	C_Spell = C_Spell or {}
	C_Spell.GetSpellName = function(id) return id == 467 and "Thorns" or nil end
	C_Spell.GetSpellInfo = function(name) return name == "Thorns" and { name = name, spellID = 467 } or nil end
	Gain("Well-Rested", 3600, 3500)
	local fort = Gain("Thorns", 600, 600) -- (just cast, as in q543b)
	ns.HandleSlash("debug buffending" .. (arg[3] and " " .. table.concat(arg, " ", 3) or ""))
	local cast, begun, early
	local function Recast()
		fort.ends = W.now + fort.lasts
		wow.Fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { fort.id } })
	end
	for _ = 1, 4000 do
		W.now = W.now + 0.05
		for i = #W.timers, 1, -1 do
			if W.timers[i] and W.timers[i].at <= W.now then table.remove(W.timers, i).fn() end
		end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= W.now then t.next = W.now + t.every t.fn(t) end
		end
		cine = on
		ns.lastCinematic = on
		Draw()
		ns.UpdateFrames(cine, 0.05)
		local run = ns.TestKit.Running()
		if run then begun = true elseif begun then break end
		if run and run.step and run.step.key == "recast" then
			-- (Cast again before it's asked for, as the user did in q543b; then when asked.)
			early = early or W.now
			if early > 0 and W.now > early + (tonumber(os.getenv("BE_EARLY")) or 5) and not run.waiting then
				early = -1
				Recast()
			elseif run.waiting and not cast then
				cast = W.now
			elseif cast and cast > 0 and W.now > cast + 1.5 then
				cast = -1
				Recast()
			end
		end
	end
	local pass, fail = 0, 0
	for _, line in ipairs(CinematicDB.buffEndingTestLog or {}) do
		line = tostring(line)
		if line:find("PASS", 1, true) then pass = pass + 1 end
		if line:find("FAIL", 1, true) or line:find("SKIP", 1, true) then fail = fail + 1 end
		if os.getenv("BE_VERBOSE") or line:find("FAIL", 1, true) then print(line) end
	end
	print(("buffending kit: %d PASS lines, %d FAIL or SKIP, recast %s, put back %s"):format(pass, fail, tostring(cast),
		tostring(ns.buffEndingTest == nil)))
	os.exit(begun and cast and pass >= (arg[3] and 3 or 8) and fail == 0 and 0 or 1)
end

-- Off: nothing shows, nothing looked at.
Pass()
W.looks = 0
local fort = Gain("Fortitude", 1800, 60)
Wait(30)
Is("none", "off")
local _, _, _, _, watching = ns.BuffEndingState()
Check(not watching, "off: not listening")
Cancel(fort)

-- Comes up at 2 minutes left, on time, alone.
Clear()
fort = Gain("Fortitude", 1800, 300)
Gain("Mark", 3600)
Gain("Aura", 0)
Is("none", "5 minutes left")
local before = passes
Wait(179)
Is("none", "2:01 left")
Check(passes == before, "no pass while waiting", passes - before)
Wait(1)
Is("Fortitude", "2:00 left")
Check(debuffEntry.alpha == 0, "the debuffs stay faded")
Wait(60)
Is("Fortitude", "1:00 left")
Recast(fort)
Is("none", "recast")
Wait(1680)
Is("Fortitude", "low again")
Cancel(fort)
Is("none", "canceled")

-- Its end; two at once, each going by itself.
Clear()
Gain("First", 600, 100)
Gain("Second", 600, 110)
Is("First, Second", "two low")
Wait(101)
Is("Second", "the first one over")
Wait(10)
Is("none", "both over")

-- What doesn't count.
Clear()
Gain("Short", 60)
Gain("Three Minutes", 180, 50)
Gain("No Timer", 0)
Gain("Ignored By Name", 1800, 50)
Gain("By ID", 1800, 50, { spell = 4242 })
Gain("Sickness", 600, 50, { harmful = true })
Is("none", "short, under twice the time, no timer, Never, a debuff")
db.buffEndingSeconds = 60
ns.BumpSettings()
Pass()
Is("Three Minutes", "the slider at 1 minute: 3 minutes is long enough")
db.buffEndingSeconds = 30
ns.BumpSettings()
Pass()
Is("none", "the slider at 30 seconds: 50 left")
Wait(20)
Is("Three Minutes", "30 left")

-- (The next part's, with these on still.)
local function Set(key, value)
	db[key] = value
	ns.BumpSettings()
	Pass()
end
local function Suggests(always) return table.concat(ns.BuffEndingSuggest(always), ", ") end
Clear()
db.buffEndingLongMinutes = 10
Gain("Ten", 600, 50)
Gain("Nine", 540, 50)
Gain("Song", 90, 50)
Gain("Blip", 10, 8)
Gain("Forever", 0)
Is("Ten", "10 minutes or longer: exactly 10 counts, 9 doesn't")
Check(Suggests(true) == "Nine, Song", "Always suggests the ones that don't count, not a blip or one with no timer", Suggests(true))
Check(Suggests(false) == "Ten", "Never suggests the ones that do", Suggests(false))
W.looks = 0
for _ = 1, 50 do ns.BuffEndingSuggest(true) end
Check(W.looks == 0, "asked again in the same second: nothing read", W.looks)
Set("buffEndingAlways", "nine")
Is("Ten, Nine", "9 minutes on Always, by name in any case")
Check(Suggests(true) == "Song", "on Always: not suggested", Suggests(true))
Set("buffEndingNever", "Ten")
Is("Nine", "Ten on Never")
Set("buffEndingNever", "")
Set("buffEndingLongMinutes", 61)
Is("Nine", "only the list")
Check(Suggests(true) == "Ten, Song", "only the list: Always suggests the long one too", Suggests(true))
Check(Suggests(false) == "", "only the list: nothing for Never", Suggests(false))
Fight(true)
Check(Suggests(true) == "Ten, Song", "in a fight: the ones last read", Suggests(true))
Fight(false)
Wait(1)

-- A short one on Always: from half its time, not from its cast; put there with it on you already.
Clear()
db.buffEndingLongMinutes = 10
local song = Gain("Song", 40)
Set("buffEndingAlways", tostring(song.spell))
Is("none", "40 seconds on Always, just cast: not yet")
Wait(19)
Is("none", "21 left")
Wait(1)
Is("Song", "half its time left")
Recast(song)
Is("none", "cast again")
Wait(20)
Is("Song", "low again")
Set("buffEndingAlways", "")
Is("none", "taken off Always")

-- Switched off while one's up; the page off too.
Clear()
Gain("Three Minutes", 180, 25)
db.buffEndingSeconds = 30
ns.BumpSettings()
Pass()
db.buffEnding = false
Pass()
Is("none", "switched off")
db.buffEnding = true
Pass()
Is("Three Minutes", "switched on again")
db.handleBuffs = false
Pass()
_, _, _, _, watching = ns.BuffEndingState()
Check(not watching, "the page off: not listening")
db.handleBuffs = true

-- A fight: gone in it, back after, with what changed in it read again.
Clear()
fort = Gain("Fortitude", 1800, 100)
local mark = Gain("Mark", 3600, 130)
Is("Fortitude", "before the fight")
Fight(true)
Check(not ns.buffEnding.up, "a fight: not held up")
fort.ends = W.now + 1800 -- (recast in the fight: not told)
wow.Fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = SECRET })
Wait(20)
Check(not ns.buffEnding.up, "still in the fight, another due: not held up")
Fight(false)
Check(not ns.buffEnding.up, "the fight's last moment: not yet")
Wait(20)
Check(ns.buffEnding.up and ns.buffEnding.icons[mark.icon] and ns.buffEnding.icons[mark.icon] > W.now
	and (ns.buffEnding.icons[fort.icon] or 0) <= W.now, "after the fight: the one low now, not the one recast")

-- A flight, out of CineMode.
Clear()
Gain("Fortitude", 1800, 100)
W.taxi, W.now = true, W.now + 0.1 -- (asked once a frame)
Pass()
Check(not ns.buffEnding.up, "on a flight: no")
W.taxi, cine, W.now = false, false, W.now + 0.1
Pass()
Check(not ns.buffEnding.up, "out of CineMode: no")
cine = true
Pass()
Is("Fortitude", "back in CineMode")

-- A /reload with one low, and a full refresh.
Clear()
W.lastID = W.lastID + 1
W.buffs[1] = { id = W.lastID, name = "Fortitude", icon = 5, spell = 5, lasts = 1800, ends = W.now + 90 }
wow.Fire("PLAYER_ENTERING_WORLD", false, true)
Wait(1)
Is("Fortitude", "after a /reload")
W.buffs[1] = nil
Change({ isFullUpdate = true })
Is("none", "a full refresh without it")

-- Kept secret with no fight on (a battleground): nothing, no error, tried again.
Clear()
W.secret = true
Gain("Fortitude", 1800, 100)
Is("none", "secret out of a fight")
W.secret = false
W.now = W.now + 6
Change({})
Is("Fortitude", "readable again")

-- Weapon enchants.
Clear()
W.enchant = W.now + 1800
wow.Fire("UNIT_INVENTORY_CHANGED", "player")
Pass()
Is("none", "an oil just put on")
Wait(1681)
Is("Enchant", "the oil low")
W.enchant = W.now + 1800
wow.Fire("UNIT_INVENTORY_CHANGED", "player")
Pass()
Is("none", "the oil put on again")
Clear()
W.enchant = W.now + 10
wow.Fire("UNIT_INVENTORY_CHANGED", "player")
Pass()
Is("none", "a totem's 10 seconds")

-- Beside a new buff's peek: both, then only the one running out.
Clear()
db.buffPeek, db.buffPeekTime, db.buffPeekShortFull = true, 3, false
Gain("Old", 1800, 1500)
W.now = W.now + 10
Pass()
Gain("Low", 1800, 100)
Gain("New", 1800)
Is("Low, New", "a new buff beside one running out")
W.now = W.now + 5
Pass()
Is("Low", "the new one's time up")

-- An aura change about something else costs no look at your buffs.
W.looks = 0
wow.Fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 99999 } })
Check(W.looks == 0, "someone else's change: no buff looked up", W.looks)

for _, warning in ipairs(wow.warnings or {}) do
	if tostring(warning):find("BuffEnding", 1, true) then Check(false, "load: " .. tostring(warning)) end
end
print(("buffending %s: %d checks, %s"):format(client, checks, fails == 0 and "ALL PASS" or fails .. " FAILED"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
