-- Tick pips on the Cooldown Manager's DoT and HoT icons (UI/CooldownTicks.lua),
-- offline (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cdmticks.lua < /dev/null
-- 1 the clock, fed the ticks recorded in game (Forever; Tools/tests/cdm-both.md
--   runs 7-9 and the combattext fight tapes): every tick taken by the right
--   spell, ticks left and the time to the next tick right just before each,
--   a recast restarting the count, Bane of Agony's 2 s gap learned and saved
-- 2 which spells get the Ticks cell (their text says "over N sec")
-- 3 the row's look: off to start; on, an icon with its aura up and a clock
--   draws its pips and number, the game's countdown hidden; off, all back
-- PASS/FAIL. In game: /cine debug cdmboth ticksbuilt.

local fighting = false
local DESCS = {
	[8926] = "Burns the enemy for 36 to 43 Arcane damage and then an additional 52 Arcane damage over 12 sec.",
	[2091] = "Heals the target for 175 over 12 sec.",
	[8940] = "Heals a friendly target for 298 to 337 and another 298 over 21 sec.",
	[172] = "Corrupts the target, causing 40 Shadow damage over 12 sec.",
	[6222] = "Corrupts the target, causing 90 Shadow damage over 15 sec.",
	[980] = "Banes the target with agony, causing 300 Shadow damage over 24 sec.",
	[696] = "Increases armor by 90 and Health regeneration by 1 per 5 sec. Lasts 30 min.",
	[6795] = "Taunts the target to attack you.",
	[5229] = "Instantly generates 10 Rage and another 20 Rage over 10 sec.",
}

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	C_Spell = C_Spell or {}
	C_Spell.GetSpellDescription = function(id) return DESCS[id] end
	-- (Names: a spell's ranks share one, Corruption 172 and 6222.)
	local NAMES = { [8926] = "Moonfire", [2091] = "Rejuvenation", [8940] = "Regrowth", [172] = "Corruption",
		[6222] = "Corruption", [980] = "Bane of Agony" }
	C_Spell.GetSpellName = function(id) return NAMES[id] end
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local Clock = ns.CooldownTicksClock
if not Clock then
	print("FAIL UI/CooldownTicks.lua not loaded (missing from the .toc?)")
	os.exit(1)
end

-- ---------------------------------------------------------------------------
-- 1 The clock, from the recordings. Each fight: casts { t, spell, length }
-- and ticks { t, spell } on one unit, fed in time order; before each tick the
-- clock must say one more tick left than after, and its next tick within
-- 0.15 s of when it came.

local function Replay(name, casts, ticks, gaps, unknown)
	local store, learned = {}, {}
	local who = "mob"
	local feed = {}
	for _, c in ipairs(casts) do feed[#feed + 1] = { t = c[1], cast = c[2], length = c[3] } end
	for _, k in ipairs(ticks) do feed[#feed + 1] = { t = k[1], tick = k[2] } end
	table.sort(feed, function(a, b)
		if a.t ~= b.t then return a.t < b.t end
		return a.cast ~= nil and b.cast == nil -- (a cast in the same instant first: its direct hit isn't a tick)
	end)
	local wrong, late, counts = {}, {}, {}
	for _, e in ipairs(feed) do
		if e.cast then
			Clock.Start(store, who, e.cast, e.t, e.length, (gaps and gaps[e.cast]) or 3)
		else
			-- (Just before it: the record's next tick due about now.)
			local rec = store[who] and store[who][e.tick]
			if rec then
				local leftBefore, nextIn = Clock.State(rec, e.t - 0.05)
				-- (unknown: a first tick of a gap not learned yet, which nothing can predict.)
				if not (unknown and unknown[e.t]) and (not nextIn or math.abs(nextIn - 0.05) > 0.15) then
					late[#late + 1] = ("%s at %.3f: next in %s"):format(e.tick, e.t, tostring(nextIn and ("%.3f"):format(nextIn)))
				end
				counts[e.tick] = counts[e.tick] or {}
				table.insert(counts[e.tick], leftBefore)
			end
			local _, spell = Clock.Hit(store[who], e.t, function(s, gap) learned[s] = gap end)
			if spell ~= e.tick then
				wrong[#wrong + 1] = ("%.3f: %s, was %s"):format(e.t, tostring(spell), tostring(e.tick))
			end
		end
	end
	Check(name .. ": every tick taken by its own spell", #wrong == 0, table.concat(wrong, "; "))
	Check(name .. ": every next tick due within 0.15 s of when it came", #late == 0, table.concat(late, "; "))
	return store, learned, counts
end

-- Run q6700 (druid 31): Rejuvenation and Regrowth on you, Regrowth recast
-- 4.9 s in (restarts whole: rule forever.ticks.recast-restarts).
do
	local store, _, counts = Replay("Rejuvenation + Regrowth recast (q6700)",
		{ { 2.319, 2091, 12 }, { 6.889, 8940, 21 }, { 11.792, 8940, 21 } },
		{ { 5.352, 2091 }, { 8.349, 2091 }, { 9.925, 8940 }, { 11.337, 2091 }, { 14.324, 2091 },
			{ 14.781, 8940 }, { 17.803, 8940 }, { 20.757, 8940 }, { 23.802, 8940 }, { 26.747, 8940 },
			{ 29.749, 8940 }, { 32.803, 8940 } })
	local rejuv, regrowth = store.mob[2091], store.mob[8940]
	Check("Rejuvenation: 4 ticks", rejuv.ticks == 4, rejuv.ticks)
	Check("Regrowth after the recast: 7 ticks from the recast", regrowth.ticks == 7 and regrowth.start == 11.792,
		("%d from %.3f"):format(regrowth.ticks, regrowth.start))
	-- (Just after the recast, on a record as it was then: the replay's has
	-- seen all its ticks since.)
	local fresh = {}
	Clock.Start(fresh, "me", 8940, 6.889, 21, 3)
	Clock.Hit(fresh.me, 9.925, nil)
	local again = Clock.Start(fresh, "me", 8940, 11.792, 21, 3)
	local left, nextIn = Clock.State(again, 12.0)
	Check("Regrowth just after the recast: 7 left (not 5)", left == 7, left)
	Check("Regrowth just after the recast: next tick 3 s from the recast", nextIn and math.abs(nextIn - 2.792) < 0.05, nextIn)
	local over = Clock.State(regrowth, 32.9)
	Check("Regrowth after its last tick: 0 left", over == 0, over)
	local seen = table.concat(counts[8940], ",")
	Check("Regrowth's ticks: 7 then, after the recast, 7..1 before each", seen == "7,7,6,5,4,3,2,1", seen)
	seen = table.concat(counts[2091], ",")
	Check("Rejuvenation's ticks: 4..1 before each", seen == "4,3,2,1", seen)
end

-- Run q2f97: Moonfire, recast 4 s in.
do
	local store = Replay("Moonfire recast (q2f97)", { { 25.168, 8926, 12 }, { 29.162, 8926, 12 } },
		{ { 28.197, 8926 }, { 32.076, 8926 }, { 35.159, 8926 }, { 38.072, 8926 }, { 41.117, 8926 } })
	local rec = store.mob[8926]
	Check("Moonfire: 4 ticks, all seen", rec.ticks == 4 and rec.seen == 4, ("%d ticks, %d seen"):format(rec.ticks, rec.seen))
	local left = Clock.State(rec, 41.2)
	Check("Moonfire at its end (41.2): none left", left == 0, left)
end

-- Run q2c57 / q6dce (druid 27): Moonfire with Cat Form swings between.
Replay("Moonfire (q2c57)", { { 12.420, 8926, 12 } }, { { 15.335, 8926 }, { 18.349, 8926 }, { 21.429, 8926 } })
Replay("Moonfire (q6dce)", { { 2.642, 8926, 12 } }, { { 5.650, 8926 }, { 8.642, 8926 }, { 11.663, 8926 } })

-- Run q6b07 (warlock 11): Bane of Agony (2 s, not known yet: starts at 3) and
-- Corruption (3 s), both Shadow on one mob, told apart by phase only.
do
	local store, learned = Replay("Bane of Agony + Corruption (q6b07)", { { 3.418, 980, 24 }, { 5.347, 172, 12 } },
		{ { 5.347, 980 }, { 7.402, 980 }, { 8.385, 172 }, { 9.398, 980 }, { 11.326, 172 }, { 11.326, 980 },
			{ 13.360, 980 }, { 14.314, 172 } }, nil, { [5.347] = true })
	local bane = store.mob[980]
	Check("Bane of Agony: its 2 s gap learned", learned[980] and math.abs(learned[980] - 2) < 0.1, learned[980])
	Check("Bane of Agony: 12 ticks", bane.ticks == 12, bane.ticks)
	Check("Corruption: nothing learned (its 3 s is the default)", math.abs((learned[172] or 3) - 3) < 0.1, learned[172])
	-- (Once saved, the next cast starts at 2 s: no learning needed.)
	Replay("Bane of Agony again, its gap saved (q6b07)", { { 3.418, 980, 24 } },
		{ { 5.347, 980 }, { 7.402, 980 }, { 9.398, 980 }, { 11.326, 980 }, { 13.360, 980 } }, { [980] = 1.99 })
end

-- A hit no clock expects (another player's, or a swing): taken by none.
do
	local store = {}
	Clock.Start(store, "mob", 8926, 0, 12, 3)
	local _, spell = Clock.Hit(store.mob, 1.6, nil)
	Check("a hit 1.6 s after a 3 s DoT's cast: not a tick", spell == nil or store.mob[8926].gap > 1.5, spell)
	store = {}
	Clock.Start(store, "mob", 8926, 0, 12, 3)
	Clock.Hit(store.mob, 3.0, nil)
	_, spell = Clock.Hit(store.mob, 4.4, nil)
	Check("a hit between two ticks: not a tick", spell == nil, spell)
	-- (The school: the cast's own hit gives it; a swing (1) when a tick (64)
	-- is due is not taken; the bench's cat swings did, 21 ticks for 15.)
	local school = {}
	Clock.Start(school, "mob", 8926, 10, 12, 3)
	Clock.Hit(school.mob, 10, nil, 64)
	Check("the cast's own hit gives the clock its school, not a tick", school.mob[8926].school == 64
		and school.mob[8926].seen == 0, school.mob[8926].school)
	_, spell = Clock.Hit(school.mob, 13.0, nil, 1)
	Check("a swing when a tick is due: not taken", spell == nil and school.mob[8926].seen == 0, spell)
	_, spell = Clock.Hit(school.mob, 13.05, nil, 64)
	Check("the tick right after it: taken", spell == 8926 and school.mob[8926].seen == 1, spell)
	-- (Another DoT's tick in a cast's own instant still counts: q6b07's Bane
	-- of Agony tick with Corruption's cast.)
	Clock.Start(school, "mob", 172, 16, 18, 3)
	_, spell = Clock.Hit(school.mob, 16, nil, 64)
	Check("a tick in another DoT's cast instant: taken", spell == 8926, spell)
	Clock.Sweep(store, 20)
	Check("a clock past its end is dropped", store.mob == nil)
end

-- ---------------------------------------------------------------------------
-- 2 Which spells get the Ticks cell.

Check("Moonfire, Rejuvenation, Regrowth, Corruption, Bane of Agony: a Ticks cell",
	ns.CooldownTicksFits(8926) and ns.CooldownTicksFits(2091) and ns.CooldownTicksFits(8940)
	and ns.CooldownTicksFits(172) and ns.CooldownTicksFits(980))
Check("Demon Skin, Growl, Enrage: no Ticks cell", not ns.CooldownTicksFits(696) and not ns.CooldownTicksFits(6795)
	and not ns.CooldownTicksFits(5229))
Check("the grid has a Ticks look", ns.COOLDOWN_LOOK and ns.COOLDOWN_LOOK.ticks ~= nil)

-- ---------------------------------------------------------------------------
-- 3 Drawing on a stand-in icon.

local db = ns.db
local switch = "handleCooldowns"
while switch do
	db[switch] = true
	switch = ns.PageSwitchOf(switch)
end

local Make = CreateFrame
local function Remember(region)
	region.SetAlpha = function(self, a) self.alpha = a end
	region.GetAlpha = function(self) return self.alpha or 1 end
	return region
end
-- luacheck: push ignore 121
CreateFrame = function(kind, ...)
	local frame = Make(kind, ...)
	local MakeTexture = frame.CreateTexture
	frame.CreateTexture = function(...) return Remember(MakeTexture(...)) end
	local MakeText = frame.CreateFontString
	frame.CreateFontString = function(...)
		local fs = Remember(MakeText(...))
		fs.SetFormattedText = function(self, fmt, ...) self.text = fmt:format(...) end
		fs.SetText = function(self, text) self.text = text end
		return fs
	end
	frame.GetWidth = function() if fighting then return nil end return 40 end
	-- (Frame levels kept: the pips are checked above the game's timer.)
	frame.SetFrameLevel = function(self, level) self.level = level end
	frame.GetFrameLevel = function(self) return self.level or 1 end
	return frame
end
-- luacheck: pop

local now = 100
-- luacheck: push ignore 121
GetTime = function() return now end
UnitGUID = function(unit) return unit == "target" and "Creature-mob" or "Player-me" end
UnitExists = function() return true end
-- luacheck: pop

local icon = CreateFrame("Frame")
icon.Icon = icon:CreateTexture()
icon.spell = 8926
icon.auraInstanceID = nil
local countdown = Remember(icon:CreateFontString())
-- (The game's timer, its rotating swipe, at a level of its own: 5 to start.)
local swipeLevel = 5
icon:SetFrameLevel(4)
icon.Cooldown = { GetCountdownFontString = function() return countdown end,
	GetFrameLevel = function() return swipeLevel end }
icon.GetAuraDataUnit = function() return "target" end
-- (Rejuvenation's icon too, its row On below: a HoT. Corruption's, its row
-- off: a DoT that starts nothing.)
local rejuv = CreateFrame("Frame")
rejuv.Icon = rejuv:CreateTexture()
local corruption = CreateFrame("Frame")
corruption.Icon = corruption:CreateTexture()
ns.EachCooldownIcon = function(visit)
	visit(icon, icon.spell, "UtilityCooldownViewer")
	visit(rejuv, 2091, "BuffIconCooldownViewer")
	visit(corruption, 6222, "UtilityCooldownViewer") -- (rank 2's icon; casts of rank 1 too)
end
ns.Reachable = function() return true end

local function Lit(d)
	local n = 0
	for i = 1, d.count do if d.pips[i]:GetAlpha() == 1 then n = n + 1 end end
	return n
end

ns.ApplyCooldownTicks()
Check("off to start: the row's look reads Off", ns.CooldownRowSetting("ticks", 8926, "utility") == false)
Check("off: nothing drawn", ns.CooldownTicksOf(icon) == nil)

-- (The combat log's lines: on or off, as the game keeps them.)
local linesOn = false
-- luacheck: push ignore 121 122
C_CombatLog = C_CombatLog or {}
C_CombatLog.AreFilteredEventsEnabled = function() return linesOn end
C_CombatLog.SetFilteredEventsEnabled = function(on) linesOn = on end
-- luacheck: pop
local frame = ns.CooldownTicksFrame
local function Listening()
	local list = {}
	for _, event in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_AURA", "UNIT_COMBAT", "COMBAT_LOG_MESSAGE",
		"PLAYER_TARGET_CHANGED" }) do
		if frame:IsEventRegistered(event) then list[#list + 1] = event end
	end
	return table.concat(list, " ")
end

ns.SetCooldownRow(8926, "ticks", true)
ns.ApplyCooldownTicks()
-- (The audit, 2026-12-03: with no DoT or HoT of yours up, only your casts and
-- auras are listened to; no lines turned on, no pass running.)
Check("on, nothing up: only your casts and auras listened to", Listening() == "UNIT_SPELLCAST_SUCCEEDED UNIT_AURA",
	Listening())
Check("on, nothing up: no pass running, the lines left off", not ns.CooldownTicksRunning() and not linesOn)
local OnEvent = ns.CooldownTicksEvent
-- (A DoT whose row is off: no clock, nothing started. qb31b: a warlock's
-- other DoTs kept the pass running.)
local castsBefore = ns.CooldownTicksStats.casts
OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast-0", 172)
Check("a DoT with Ticks off: no clock, nothing started", ns.CooldownTicksStats.casts == castsBefore
	and not ns.CooldownTicksRunning() and Listening() == "UNIT_SPELLCAST_SUCCEEDED UNIT_AURA", Listening())
ns.SetCooldownRow(2091, "ticks", true)
OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 8926)
Check("a DoT cast: the hits, lines and target change listened to, the lines on, the pass running",
	Listening() == "UNIT_SPELLCAST_SUCCEEDED UNIT_AURA UNIT_COMBAT COMBAT_LOG_MESSAGE PLAYER_TARGET_CHANGED"
	and linesOn and ns.CooldownTicksRunning(), Listening())
icon.auraInstanceID = 7
now = 101 -- (1 s in: 4 left, the first tick 2 s off)
ns.CooldownTicksUpdate()
local d = ns.CooldownTicksOf(icon)
Check("on, 1 s after the cast: drawn", d ~= nil and d.holder:IsShown())
Check("4 pips, 4 lit", d and d.count == 4 and Lit(d) == 4, d and ("%d of %d"):format(Lit(d), d.count))
Check("the number: 2.0 to the next tick", d and d.text.text == "2.0", d and d.text.text)
Check("the game's countdown hidden", countdown:GetAlpha() == 0, countdown:GetAlpha())
-- (The author's shot, 2026-12-03: the game's swipe lay over the pips. Above
-- it: the icon's level + 9, or one over the swipe's when that's higher.)
Check("the pips above the game's timer: the icon's level + 9", d and d.holder:GetFrameLevel() == 13,
	d and d.holder:GetFrameLevel())
swipeLevel = 30
ns.CooldownTicksUpdate()
Check("the game's timer raised to 30: the pips follow, one above it", d and d.holder:GetFrameLevel() == 31,
	d and d.holder:GetFrameLevel())
swipeLevel = 5
ns.CooldownTicksUpdate()
Check("the timer back at 5: the pips back to the icon's level + 9", d and d.holder:GetFrameLevel() == 13,
	d and d.holder:GetFrameLevel())

-- Its first tick, with its line in the same instant (hit first, then the line).
now = 103.02
OnEvent(nil, "UNIT_COMBAT", "target", "WOUND", "", 30, 64)
OnEvent(nil, "COMBAT_LOG_MESSAGE", "line", 1, 1, 1, 0)
now = 104
fighting = true -- (its size secret now: kept from before)
ns.CooldownTicksUpdate()
Check("after the first tick, in a fight: 3 lit", d and Lit(d) == 3 and d.holder:IsShown(), d and Lit(d))
Check("the number: 2.0 to the second tick", d and d.text.text == "2.0", d and d.text.text)
Check("the tick was seen and matched", ns.CooldownTicksStats.ticks >= 1, ns.CooldownTicksStats.ticks)

-- Recast: all 4 again.
now = 105
OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", 8926)
now = 105.5
ns.CooldownTicksUpdate()
Check("recast: 4 lit again, 2.5 to the next", d and Lit(d) == 4 and d.text.text == "2.5", d and (Lit(d) .. " " .. tostring(d.text.text)))

-- The aura gone: hidden, the game's countdown back.
icon.auraInstanceID = nil
ns.CooldownTicksUpdate()
Check("aura down: hidden, the game's countdown back", not d.holder:IsShown() and countdown:GetAlpha() == 1)

-- A HoT on a friend (no aura change on you): no clock on you.
local before = ns.CooldownTicksStats.casts
OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast-3", 2091)
now = 106
OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast-4", 2091)
OnEvent(nil, "UNIT_AURA", "player", {})
Check("a HoT starts a clock on you only with your aura change in the same instant",
	ns.CooldownTicksStats.casts == before + 1, ns.CooldownTicksStats.casts - before)

-- Every clock over (Moonfire's from 105 ends at 117, Rejuvenation's from 106
-- at 118; dropped 2 s after): back to only the casts, the lines off again.
fighting = false
now = 121
ns.CooldownTicksUpdate()
Check("every clock over: the pass stopped, the hits and lines no longer listened to, the lines off again",
	not ns.CooldownTicksRunning() and Listening() == "UNIT_SPELLCAST_SUCCEEDED UNIT_AURA" and not linesOn, Listening())

-- Another rank cast than its icon's (q9c7d: Corruption 172 cast, its icon
-- 6222): drawn on the icon, the length the cast rank's (12 s: 4 pips).
ns.SetCooldownRow(6222, "ticks", true)
ns.ApplyCooldownTicks()
corruption.auraInstanceID = 9
corruption.GetAuraDataUnit = function() return "target" end
now = 130
OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast-5", 172)
now = 131
ns.CooldownTicksUpdate()
local dc = ns.CooldownTicksOf(corruption)
Check("rank 1 cast, rank 2's icon: drawn, 4 pips (the cast rank's 12 s)", dc and dc.holder:IsShown() and dc.count == 4,
	dc and dc.count)

-- Row off: all back.
icon.auraInstanceID = 7
ns.SetCooldownRow(8926, "ticks", false)
ns.ApplyCooldownTicks()
Check("row off: hidden", not d.holder:IsShown() and countdown:GetAlpha() == 1)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
