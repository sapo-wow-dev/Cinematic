-- Cinematic: tick pips on the Cooldown Manager's DoT and HoT icons. The row's
-- Ticks look on (db.cooldownRowSettings[spell or bar].ticks, the page's Look
-- grid, UI/CooldownGrid.lua): pips = the ticks left, the number = seconds to
-- the next tick, in place of the game's countdown of the whole aura.
-- (The author's idea, 2026-12-03; plan Tools/dot-ticks-plan.md, ledger
-- Tools/tests/cdm-both.md Q9-Q13.)
--
-- No game call says a spell's tick gap, and in a fight every aura time is
-- secret (rule forever.cdm.dot-time-from-icon-fields), so the ticks run on a
-- clock of our own from plain events (rules forever.ticks.*, Forever):
--   * a cast starts it: ticks = length / gap, the first one gap after the
--     cast, the last at the end, no partial tick
--   * a recast restarts it whole (full length and ticks from the recast)
--   * the length is the spell's description ("over 12 sec"); the gap is 3 s
--     for every spell seen but Bane of Agony (2 s), haste 15 changed nothing,
--     and haste is secret in fights: so the gap is learned from the ticks
--     (a hit on the mob, or a heal on you, with a line of yours in the same
--     instant) and saved per spell (db.cdmTickGaps)
--   * the icon follows your target: clocks are kept per mob (GUID) + spell
-- Forever only: retail's combat log sends no lines (rule
-- retail.combatlog.restricted), so its column is hidden there.
local _, ns = ...
local CreateFrame = ns.TimedFile("UI/CooldownTicks.lua")

local WHITE = "Interface\\Buttons\\WHITE8X8"
local DEFAULT_GAP = 3
local MAX_PIPS = 12
local NEAR = 0.45 -- (how far from its due time a hit still counts as that tick)

local function Secret(value) return issecretvalue and issecretvalue(value) or false end
local function Plain(value) return type(value) == "number" and not Secret(value) and value or nil end

-- ---------------------------------------------------------------------------
-- What a spell's description says: its length, and whether it heals. False:
-- read, no ticks. Nil: no text yet (asked again later).

local infos = {}
local function Info(spell)
	local info = infos[spell]
	if info ~= nil then return info or nil end
	local ok, text = pcall(C_Spell.GetSpellDescription, spell)
	if not ok or type(text) ~= "string" or Secret(text) or text == "" then return nil end
	local length = tonumber(text:match(" over (%d+) sec"))
	local damage = text:find("damage", 1, true) ~= nil
	local heal = not damage and (text:find("[Hh]eal") ~= nil or text:find("[Rr]egenerat") ~= nil)
	if length and length > 0 and (damage or heal) then
		infos[spell] = { length = length, heal = heal }
	else
		infos[spell] = false
	end
	return infos[spell] or nil
end
-- (The grid: a spell row gets a Ticks cell only when this says so.)
function ns.CooldownTicksFits(spell)
	if ns.isRetail or type(spell) ~= "number" then return false end
	return Info(spell) ~= nil
end

local function Gap(spell)
	local gaps = ns.db and ns.db.cdmTickGaps
	return type(gaps) == "table" and Plain(gaps[spell]) or DEFAULT_GAP
end
local function SaveGap(spell, gap)
	if not ns.db then return end
	ns.db.cdmTickGaps = type(ns.db.cdmTickGaps) == "table" and ns.db.cdmTickGaps or {}
	ns.db.cdmTickGaps[spell] = math.floor(gap * 100 + 0.5) / 100
end

-- ---------------------------------------------------------------------------
-- The clock: plain numbers only, every call given its time (the offline
-- check, Tools/offline/cdmticks.lua, replays the recorded fights through it).
-- store[who][spell] = { start, length, gap, ticks, seen, learned }.

local Clock = {}
ns.CooldownTicksClock = Clock

-- (Rounded: a gap refined to 3.03 s still gives Moonfire's 12 s 4 ticks.)
local function Count(length, gap) return math.max(1, math.floor(length / gap + 0.5)) end

function Clock.Start(store, who, spell, now, length, gap)
	local byWho = store[who]
	if not byWho then byWho = {} store[who] = byWho end
	local rec = byWho[spell]
	if not rec then rec = {} byWho[spell] = rec end
	rec.start, rec.length, rec.gap, rec.seen, rec.learned = now, length, gap, 0, false
	rec.ticks = Count(length, gap)
	return rec
end

-- Ticks left and seconds to the next (nil, nil: over).
function Clock.State(rec, now)
	local elapsed = now - rec.start
	if elapsed < 0 or elapsed > rec.ticks * rec.gap + 0.5 then return nil, nil end
	local done = math.floor(elapsed / rec.gap)
	-- (A tick due in the last 0.3 s but not seen yet is late, not gone: ticks
	-- come +-0.08 s off, a first gap learned from one tick up to 0.13 s.)
	if done > rec.seen and done >= 1 and elapsed - done * rec.gap < 0.3 then done = done - 1 end
	if rec.seen > done then done = rec.seen end -- (a tick seen a little early)
	if done >= rec.ticks then return 0, nil end
	local nextIn = rec.start + (done + 1) * rec.gap - now
	return rec.ticks - done, nextIn > 0 and nextIn or 0
end

-- A tick of yours on who at now (school: the hit's, plain; nil: any): the
-- record it belongs to (by phase and school), its gap refined; a first tick
-- no record expects teaches its record's gap (Bane of Agony's 2 s). Returns
-- the record and the spell, or nil. learn(spell, gap) is told each gap
-- learned.
-- (School, the bench 2026-12-03: a druid's cat swings with their lines, near
-- a Moonfire tick's time, were taken as its ticks, 21 for 15. A record's
-- school is its cast's own hit's (the same instant), else its first tick's.)
local function Fits(rec, school) return not (school and rec.school) or rec.school == school end
function Clock.Hit(byWho, now, learn, school)
	if not byWho then return nil end
	local best, bestSpell, bestK, bestOff
	-- (The cast's own hit, in its instant: its school, never a tick (k is 0).
	-- Another DoT's tick can come in that instant too: Bane of Agony's with
	-- Corruption's cast, q6b07. So the matching goes on.)
	for _, rec in pairs(byWho) do
		if now == rec.start and school and not rec.school then rec.school = school end
	end
	for spell, rec in pairs(byWho) do
		local k = math.floor((now - rec.start) / rec.gap + 0.5)
		if k >= 1 and k > rec.seen and k <= rec.ticks and Fits(rec, school) then
			local off = math.abs(now - (rec.start + k * rec.gap))
			if off < NEAR and (not bestOff or off < bestOff) then best, bestSpell, bestK, bestOff = rec, spell, k, off end
		end
	end
	if best then
		best.seen = bestK
		if school and not best.school then best.school = school end
		if bestK >= 2 then
			-- (The gap from the cast to this tick: jitter of +-0.08 s per tick
			-- spread over k.)
			-- (Within 15 %: a stray hit taken anyway can't bend it far.)
			local gap = (now - best.start) / bestK
			if math.abs(gap - best.gap) > 0.02 and math.abs(gap - best.gap) <= best.gap * 0.15 then
				best.gap = gap
				best.ticks = Count(best.length, gap)
			end
			if learn and not best.learned then
				best.learned = true
				learn(bestSpell, gap)
			end
		end
		return best, bestSpell
	end
	-- No record expects it: the one first tick still to come, 1.2-4.5 s after
	-- its cast, takes it as its gap (two such records: nothing learned).
	local only, onlySpell
	for spell, rec in pairs(byWho) do
		local since = now - rec.start
		if rec.seen == 0 and since >= 1.2 and since <= 4.5 and since <= rec.length and Fits(rec, school) then
			if only then return nil end
			only, onlySpell = rec, spell
		end
	end
	if only then
		local gap = now - only.start
		only.gap, only.seen = gap, 1
		if school and not only.school then only.school = school end
		only.ticks = Count(only.length, gap)
		return only, onlySpell
	end
	return nil
end

-- Drops records that are over (kept tables: nothing made per tick).
function Clock.Sweep(store, now)
	for who, byWho in pairs(store) do
		local any = false
		for spell, rec in pairs(byWho) do
			if now - rec.start > rec.ticks * rec.gap + 2 then byWho[spell] = nil else any = true end
		end
		if not any then store[who] = nil end
	end
end

-- ---------------------------------------------------------------------------
-- The game's events into the clock.

local clocks = {}
ns.cooldownTickClocks = clocks -- (the tests)
local stats = { casts = 0, ticks = 0, learned = 0, shown = 0, errors = 0 }
ns.CooldownTicksStats = stats

local function Base(spell) return ns.BaseSpell and ns.BaseSpell(spell) or spell end
-- A spell's clock key: its name, so its ranks share one (q9c7d: the cast was
-- Corruption 172, its icon 6222, and ns.BaseSpell keeps ranks apart on
-- Forever). Kept per id: the game asked once.
local keys = {}
local SpellName = C_Spell and C_Spell.GetSpellName or rawget(_G, "GetSpellInfo")
local function Key(spell)
	local key = keys[spell]
	if key then return key end
	local ok, name = pcall(SpellName, spell)
	key = ok and type(name) == "string" and not Secret(name) and name ~= "" and name or spell
	keys[spell] = key
	return key
end
local function WhoOf(unit)
	local ok, guid = pcall(UnitGUID, unit)
	if ok and type(guid) == "string" and not Secret(guid) then return guid end
	return unit -- (a token, cleared when it changes: PLAYER_TARGET_CHANGED)
end

local function Learn(spell, gap)
	stats.learned = stats.learned + 1
	if math.abs(gap - Gap(spell)) > 0.15 then SaveGap(spell, gap) end
end

-- (A hit and its line come in the same instant, either first; a heal's cast
-- and your aura change too.)
local lastLine, lastPlayerAura = -1, -1
local pendingHit = { at = -1 }
local pendingHeal = { at = -1 }

-- (Set below: what runs only while a clock does. Nothing of it runs with no
-- DoT or HoT of yours up.)
local Run
-- (Set below too: whether a spell's icon has Ticks on. Only those start a
-- clock: qb31b, a warlock's Curse of Agony and Immolate kept it running with
-- only Corruption's on.)
local Ticked
-- (And whether the page is on: the cast handler asks it too.)
local On

local function Tick(unit, now, school)
	local rec = Clock.Hit(clocks[WhoOf(unit)], now, Learn, school)
	if rec then stats.ticks = stats.ticks + 1 end
end

local function StartHeal(spell, now, length)
	stats.casts = stats.casts + 1
	Clock.Start(clocks, WhoOf("player"), spell, now, length, Gap(spell))
	Run(true)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, a1, a2, a3, _, a5)
	local now = GetTime()
	if event == "COMBAT_LOG_MESSAGE" then
		lastLine = now
		if pendingHit.at == now then
			pendingHit.at = -1
			Tick(pendingHit.unit, now, pendingHit.school)
		end
	elseif event == "UNIT_COMBAT" then
		-- (Your DoT on your target: WOUND; your HoT on you: HEAL.)
		if Secret(a2) then return end
		if (a1 == "target" and a2 == "WOUND") or (a1 == "player" and a2 == "HEAL") then
			local school = Plain(a5)
			if lastLine == now then
				Tick(a1, now, school)
			else
				pendingHit.at, pendingHit.unit, pendingHit.school = now, a1, school
			end
		end
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if not On() then return end -- (the page off: no clock started. Release review 2026-12-03.)
		local spell = Plain(a3)
		if not spell then return end
		-- (The length from the rank cast: ranks can differ. The clock by name.)
		local info = Info(spell) or Info(Base(spell))
		if not info then return end
		-- (Your last DoT or HoT cast, for the test: q0f4d drew nothing.)
		stats.castSpell, stats.castAt, stats.castTicked = spell, now, false
		spell = Key(spell)
		if not Ticked(spell) then return end
		stats.castTicked = true
		if info.heal then
			-- (On you only when your auras changed in the same instant: a HoT
			-- on a friend leaves yours alone.)
			if lastPlayerAura == now then
				StartHeal(spell, now, info.length)
			else
				pendingHeal.at, pendingHeal.spell, pendingHeal.length = now, spell, info.length
			end
		else
			local ok, there = pcall(UnitExists, "target")
			if ok and there == true then
				stats.casts = stats.casts + 1
				Clock.Start(clocks, WhoOf("target"), spell, now, info.length, Gap(spell))
				Run(true)
			end
		end
	elseif event == "UNIT_AURA" then
		lastPlayerAura = now
		if pendingHeal.at == now then
			pendingHeal.at = -1
			StartHeal(pendingHeal.spell, now, pendingHeal.length)
		end
	elseif event == "PLAYER_TARGET_CHANGED" then
		clocks.target = nil -- (only a token's: GUIDs keep theirs)
	end
end)

-- ---------------------------------------------------------------------------
-- The combat log's lines kept coming while Ticks is on: Blizzard turns them
-- off as its combat log tab hides, and only Combat Text Style turned them
-- back on (cdmboth run 9, q2f97: none came while it didn't load). Put back
-- off when Ticks goes off, if we turned them on and nothing else shows them.

local logTurnedOn
local function KeepLog(want)
	local log = C_CombatLog
	if not (log and log.SetFilteredEventsEnabled and log.AreFilteredEventsEnabled) then return end
	local ok, on = pcall(log.AreFilteredEventsEnabled)
	if not ok or type(on) ~= "boolean" then return end
	if want then
		if not on then
			pcall(log.SetFilteredEventsEnabled, true)
			logTurnedOn = true
		end
	elseif logTurnedOn then
		logTurnedOn = nil
		local window = _G.COMBATLOG
		local okShown, shown = pcall(function() return window and window:IsShown() end)
		-- (Combat Text Style may want them too: its page on, left on. Its own
		-- check is local to Style/CombatTextStyle.lua.)
		local others = ns.PageOn and ns.PageOn("combatTextStyle")
		if on and not (okShown and shown == true) and not others then pcall(log.SetFilteredEventsEnabled, false) end
	end
end

-- ---------------------------------------------------------------------------
-- Drawing on the icons: a row of pips inside the icon's bottom edge, the
-- number in its middle; the game's countdown hidden meanwhile.

local draws = setmetatable({}, { __mode = "k" })
local iconSpell = setmetatable({}, { __mode = "k" })
-- (Sizes are secret in fights: kept from when they read plain, per icon and
-- per bar, as UI/CooldownBoth.lua's.)
local iconWidth = setmetatable({}, { __mode = "k" })
local barWidth = {}
local function Width(icon, bar)
	local art = type(icon.Icon) == "table" and type(icon.Icon.GetWidth) == "function" and icon.Icon or icon
	local ok, width = pcall(art.GetWidth, art)
	width = ok and Plain(width)
	if width and width > 0 then
		iconWidth[icon] = width
		if bar then barWidth[bar] = width end
	end
	return iconWidth[icon] or (bar and barWidth[bar])
end

local PIP_R, PIP_G, PIP_B = 0.94, 0.62, 0.15

local function Make(icon)
	local d = draws[icon]
	if d then return d end
	local art = type(icon.Icon) == "table" and type(icon.Icon.GetObjectType) == "function" and icon.Icon or icon
	local holder = CreateFrame("Frame", nil, icon)
	holder:SetAllPoints(art)
	holder:SetFrameLevel(icon:GetFrameLevel() + 9)
	d = { holder = holder, pips = {}, tracks = {}, count = 0, width = nil, left = -1, tenth = -1 }
	d.text = holder:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
	d.text:SetPoint("CENTER", holder, "CENTER", 0, 2)
	d.text:SetTextColor(1, 0.95, 0.85)
	for i = 1, MAX_PIPS do
		local track = holder:CreateTexture(nil, "ARTWORK", nil, 1)
		track:SetTexture(WHITE)
		track:SetVertexColor(0.06, 0.06, 0.08, 0.8)
		local pip = holder:CreateTexture(nil, "ARTWORK", nil, 2)
		pip:SetTexture(WHITE)
		pip:SetVertexColor(PIP_R, PIP_G, PIP_B, 1)
		pip:SetAllPoints(track)
		d.tracks[i], d.pips[i] = track, pip
	end
	draws[icon] = d
	return d
end

-- The pips laid out for count ticks across the icon's width (again only when
-- either changed).
local function Place(d, count, width)
	if d.count == count and d.width == width then return end
	d.count, d.width, d.left = count, width, -1
	local gap = count > 6 and 1 or 2
	local inset = 3
	local w = (width - 2 * inset - gap * (count - 1)) / count
	local h = math.max(3, math.floor(width / 12))
	for i = 1, MAX_PIPS do
		local track = d.tracks[i]
		if i <= count then
			track:ClearAllPoints()
			track:SetPoint("BOTTOMLEFT", d.holder, "BOTTOMLEFT", inset + (i - 1) * (w + gap), inset)
			track:SetSize(w, h)
			track:Show()
			d.pips[i]:Show()
		else
			track:Hide()
			d.pips[i]:Hide()
		end
	end
	local ok = pcall(d.text.SetFont, d.text, (d.text:GetFont()), math.max(10, math.floor(width * 0.42)), "OUTLINE")
	if not ok then d.text:SetFontObject("NumberFontNormalLarge") end
end

local function GameCountdown(icon)
	local cd = icon.Cooldown
	if type(cd) ~= "table" or type(cd.GetCountdownFontString) ~= "function" then return nil end
	local ok, fs = pcall(cd.GetCountdownFontString, cd)
	return ok and fs or nil
end

local function Hide(icon)
	local d = draws[icon]
	if not d then return end
	if d.holder:IsShown() then d.holder:Hide() end
	if d.hidGame then
		pcall(d.hidGame.SetAlpha, d.hidGame, 1)
		d.hidGame = nil
	end
end

-- Draws ticks left (of count) and the seconds to the next tick (plain; the
-- page's tests call it with any numbers).
local function Draw(icon, bar, count, left, nextIn)
	local width = Width(icon, bar)
	if not width then return Hide(icon) end
	local d = Make(icon)
	-- (Above the game's rotating timer: its swipe lay over the pips, the
	-- author's shot 2026-12-03. UI/CooldownBoth.lua.)
	ns.CooldownAboveSwipe(d.holder, icon, 9)
	local shown = math.min(count, MAX_PIPS)
	Place(d, shown, width)
	if left ~= d.left then
		d.left = left
		for i = 1, shown do d.pips[i]:SetAlpha(i <= left and 1 or 0) end
	end
	local tenth = nextIn and math.floor(nextIn * 10 + 0.5) or -1
	if tenth ~= d.tenth then
		d.tenth = tenth
		if tenth >= 0 then d.text:SetFormattedText("%.1f", tenth / 10) else d.text:SetText("") end
	end
	if not d.hidGame then
		local fs = GameCountdown(icon)
		if fs and pcall(fs.SetAlpha, fs, 0) then d.hidGame = fs end
	end
	if not d.holder:IsShown() then d.holder:Show() end
	stats.shown = stats.shown + 1
	return d
end
ns.CooldownTicksDraw = Draw

On = function()
	return not ns.isRetail and ns.db and ns.PageOn and ns.PageOn("handleCooldowns")
end

local function IconUnit(icon, info)
	if type(icon.GetAuraDataUnit) == "function" then
		local ok, unit = pcall(icon.GetAuraDataUnit, icon)
		if ok and type(unit) == "string" and not Secret(unit) then return unit end
	end
	return info.heal and "player" or "target"
end

local function Show(icon, id, bar)
	local spell = Plain(id)
	if spell then iconSpell[icon] = spell else spell = iconSpell[icon] end
	local group = ns.COOLDOWN_BAR_GROUPS[bar] or ns.COOLDOWN_BUFF_GROUPS[bar]
	if not spell or not group or ns.CooldownRowSetting("ticks", spell, group) ~= true then return Hide(icon) end
	-- (Its size read only for a ticked icon, every pass while plain: the bench
	-- counted 167 size reads a second when every icon's was read.)
	Width(icon, bar)
	-- (Its aura down: the game's own look.)
	if type(icon.auraInstanceID) == "nil" then return Hide(icon) end
	if ns.Reachable and not ns.Reachable(icon) then return Hide(icon) end
	local info = Info(spell) or Info(Base(spell))
	if not info then return Hide(icon) end
	local byWho = clocks[WhoOf(IconUnit(icon, info))]
	local rec = byWho and byWho[Key(spell)] -- (by name: any rank's cast)
	if not rec then return Hide(icon) end
	local left, nextIn = Clock.State(rec, GetTime())
	if not left or left <= 0 then return Hide(icon) end
	Draw(icon, bar, rec.ticks, left, nextIn)
end

local function HideAll() for icon in pairs(draws) do Hide(icon) end end

-- (A walk of the icons per DoT or HoT cast of yours only: a few dozen reads.
-- An icon's spell secret in a fight: the one kept from a pass before.)
local findSpell, found
local function FindTicked(icon, id, bar)
	if found then return end
	local spell = Plain(id) or iconSpell[icon]
	if not spell or Key(spell) ~= findSpell then return end
	local group = ns.COOLDOWN_BAR_GROUPS[bar] or ns.COOLDOWN_BUFF_GROUPS[bar]
	if group and ns.CooldownRowSetting("ticks", spell, group) == true then found = true end
end
Ticked = function(spell)
	findSpell, found = spell, false
	ns.EachCooldownIcon(FindTicked, true)
	return found
end
-- (The tests: what that walk sees for a spell, icon by icon.)
function ns.CooldownTicksWhy(spell)
	local parts = {}
	ns.EachCooldownIcon(function(icon, id, bar)
		local plain = Plain(id)
		local mine = plain or iconSpell[icon]
		local group = ns.COOLDOWN_BAR_GROUPS[bar] or ns.COOLDOWN_BUFF_GROUPS[bar]
		if mine and Key(mine) ~= Key(spell) and plain then return end
		parts[#parts + 1] = ("id %s (%s) kept %s key %s %s ticks %s"):format(tostring(plain), Secret(id) and "secret" or type(id),
			tostring(iconSpell[icon]), tostring(mine and Key(mine)), tostring(group),
			tostring(group and mine and ns.CooldownRowSetting("ticks", mine, group)))
	end, true)
	return ("cast %s (key %s): "):format(tostring(spell), tostring(Key(spell)))
		.. (#parts > 0 and table.concat(parts, " | ") or "no icon of it")
end

-- (One visitor, made once: a new one each pass was the bench's 0.7 KB a second.)
local function Visit(icon, id, bar)
	local ok, err = pcall(Show, icon, id, bar)
	if not ok then
		stats.errors = stats.errors + 1
		pcall(Hide, icon)
		if err ~= stats.lastError then
			stats.lastError = err
			if ns.Log then ns.Log("cooldownticks", "error: " .. tostring(err)) end
		end
	end
end

-- Runs only while a clock does (Run below): 10 a second on a game timer.
local sweptAt, keptAt = 0, 0
local function Update()
	if not On() then return Run(false) end -- (its timer, lines and hits let go too; Run hides the pips)
	local now = GetTime()
	if now - sweptAt > 2 then
		sweptAt = now
		Clock.Sweep(clocks, now)
	end
	if next(clocks) == nil then return Run(false) end
	if now - keptAt > 1 then
		keptAt = now
		KeepLog(true) -- (Blizzard turns them off as its combat log tab hides)
	end
	ns.EachCooldownIcon(Visit, true) -- (hidden icons too: their size read out of a fight)
end
ns.CooldownTicksUpdate = Update
local Pass = ns.Profiled("Tick pips", Update)

-- What only a running clock needs: the hits and their lines, the target
-- change, the lines kept on, the drawing pass. Started by a cast of yours
-- (the cast event is all that's on otherwise), stopped when the last clock
-- is over. (Before, 2026-12-03 audit: the lines were turned on at login with
-- Ticks on, every line of every fight near you ran our handler, and the pass
-- ran every frame whether a DoT was up or not.)
local RUN_EVENTS = { "COMBAT_LOG_MESSAGE", "PLAYER_TARGET_CHANGED" }
local ticker
Run = function(on)
	if on then
		if ticker then return end
		for _, event in ipairs(RUN_EVENTS) do pcall(events.RegisterEvent, events, event) end
		pcall(events.RegisterUnitEvent, events, "UNIT_COMBAT", "target", "player")
		KeepLog(true)
		keptAt = GetTime()
		ticker = C_Timer.NewTicker(0.1, Pass)
	elseif ticker then
		ticker:Cancel()
		ticker = nil
		for _, event in ipairs(RUN_EVENTS) do pcall(events.UnregisterEvent, events, event) end
		pcall(events.UnregisterEvent, events, "UNIT_COMBAT")
		KeepLog(false)
		HideAll()
	end
end

-- Ticks on in any row: only your casts (and, for a HoT, your auras changing
-- in the same instant) listened to.
function ns.ApplyCooldownTicks()
	if not ns.db then return end
	local any = On() and ns.CooldownRowAny and ns.CooldownRowAny("ticks") or false
	if any then
		pcall(events.RegisterUnitEvent, events, "UNIT_SPELLCAST_SUCCEEDED", "player")
		pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "player")
		if next(clocks) ~= nil then Update() end
		-- (The icons' sizes read once now, out of a fight: secret in one. A
		-- clock's passes out of a fight read them again.)
		if not InCombatLockdown() then ns.EachCooldownIcon(Visit, true) end
	else
		events:UnregisterAllEvents()
		Run(false)
		HideAll()
	end
end

-- (For the tests: an icon's drawing, and the clock fed by hand.)
function ns.CooldownTicksOf(icon) return draws[icon] end
ns.CooldownTicksEvent = events:GetScript("OnEvent")
ns.CooldownTicksFrame = events
function ns.CooldownTicksRunning() return ticker ~= nil end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_ENTERING_WORLD")
login:SetScript("OnEvent", function() ns.ApplyCooldownTicks() end)
-- (The page or a row turned on or off, a profile loaded: listened to or let
-- go then, as the ring and stacks are. Release review 2026-12-03.)
if ns.Listen then ns.Listen("SETTINGS_CHANGED", function() if ns.db then ns.ApplyCooldownTicks() end end) end
