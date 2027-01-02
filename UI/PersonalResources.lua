-- Personal Resources: your player frame and personal resource display, kept
-- up while you recover after a fight (Frames.lua's PORTRAIT_FRAMES), and
-- held back at the start of a fight until there's something to see. A fight
-- you go into with your power at rest (rage or runic power at 0, mana or
-- energy full...) brings up the bars only once it changes; the same for
-- health. Shown or not, the bars' rows on the Standard Frames page say when
-- they come up: this only holds back the fight's.
-- Health and power can be secret (WoW Forever, even out of combat), so rest
-- goes by their change events: they keep firing while either regenerates or
-- drains, and stop once it's back at rest.

local _, ns = ...
local CreateFrame = ns.TimedFile("UI/PersonalResources.lua")
local L = ns.L

local DEFAULTS = ns.DEFAULTS
DEFAULTS.personalResources = true   -- the page's switch: off, none of the below works
DEFAULTS.fightWaitPull = true       -- Wait at pull: each bar waits for what it shows to change at a fight's start
DEFAULTS.drainWhenNotEmpty = true   -- "not full" also waits for rage, runic power and the like to drain to 0
-- Keep up, by row: kept up while its health or power is under a share, one
-- per column: In combat (the key itself), After combat (key .. "Calm": the
-- Calm Timer after a fight, a fall, Life Tap or resurrecting) and Out of
-- combat (key .. "Always": neither; named so before 2026-11-15, when it
-- counted any time). One column at a time. 0: never; 0.99: while it isn't
-- full; 1: always. A column linked (key .. "LinkCalm", key .. "LinkAlways"; nil:
-- linked) goes by the one to its left. (An addon's power bar: by addon, its
-- support file.)
-- (A row's three columns, and their links: linked where they match.)
function ns.KeepUpDefaults(key, combat, calm, always)
	if calm == nil then calm = combat end
	if always == nil then always = calm end
	DEFAULTS[key], DEFAULTS[key .. "Calm"], DEFAULTS[key .. "Always"] = combat, calm, always
	DEFAULTS[key .. "LinkCalm"], DEFAULTS[key .. "LinkAlways"] = calm == combat, always == calm
end
-- (A profile's: a row's three columns through its set, linked where they match.)
function ns.SetKeepUp(set, key, combat, calm, always)
	if calm == nil then calm = combat end
	if always == nil then always = calm end
	set(key, combat)
	set(key .. "Calm", calm)
	set(key .. "Always", always)
	set(key .. "LinkCalm", calm == combat)
	set(key .. "LinkAlways", always == calm)
end
-- Every profile's rows (user's pick, 2026-11-15): always in fights, while not
-- full after combat, and out of combat under 95% (health) or 50% (power).
ns.KEEP_UP_HEALTH = { 1, 0.99, 0.95 }
ns.KEEP_UP_POWER = { 1, 0.99, 0.5 }
-- The PRD's rows: off out of combat (user's pick, 2026-11-18): shifting into
-- Cat Form empties your energy, which brought the PRD up outside fights.
ns.KEEP_UP_PRD = { 1, 0.99, 0 }
ns.KeepUpDefaults("prHealthPlayer", unpack(ns.KEEP_UP_HEALTH)) -- the player frame, health
ns.KeepUpDefaults("prPowerPlayer", unpack(ns.KEEP_UP_POWER))   -- ...power
ns.KeepUpDefaults("prPetHealth", unpack(ns.KEEP_UP_POWER))     -- the pet frame, its health (50% out of combat)
ns.KeepUpDefaults("prHealthPrd", unpack(ns.KEEP_UP_PRD))       -- the personal health bar
ns.KeepUpDefaults("prPowerPrd", unpack(ns.KEEP_UP_PRD))        -- the personal power bar
ns.KeepUpDefaults("prPowerMana", unpack(ns.KEEP_UP_PRD))       -- the Cine Mana Bar, your mana
-- Fade to, the health rows' (player frame, PRD): under the row's share now
-- the frame fades in as your health drops, fully up at this share. 0: none,
-- fully up as soon as it's under. (Vitals Vision's Health bars till
-- 2026-11-17: two settings for one bar, Keep up's always won.)
DEFAULTS.prHealthPlayerFade = 0
DEFAULTS.prHealthPrdFade = 0
-- (Other addons' power bars, their support files' rows, loaded before this: as ours.)
for _, bar in ipairs(ns.ADDON_POWER_ROWS or {}) do
	ns.KeepUpDefaults("prPower" .. bar.addon, unpack(ns.KEEP_UP_POWER))
end
-- A resource with no number of its own yet counts as its line says: your mana beside another resource (an Elemental
-- shaman's, a druid's in forms), and one that rests empty by what's left of it even when the game hides it. Off for
-- players from before it (Migrations.lua): theirs as it was till they change the line.
DEFAULTS.prPowerLines = true
DEFAULTS.prdMana = true             -- a mana bar of ours under them, when mana isn't your power (PersonalMana.lua)
DEFAULTS.prdManaRecent = 3          -- ...only for this many seconds after you use mana (0: always)

-- Whether the page's switch is on (PersonalMana*.lua ask too).
-- (row: the PRD's rows, prd, prdpower, prdmana (and Cine Mana Bar's) and
-- other addons' power bars ("addon"), go by the PRD icon's switch,
-- prdKeepUp; the player and pet frames' by personalResources, 2026-11-17.
-- Each off with its icon's Show too: Frames.lua's ns.SHOW_IN_CHILDREN.)
local PRD_ROWS = { prd = true, prdpower = true, prdmana = true, addon = true }
function ns.PersonalResourcesOn(db, row)
	db = db or ns.db
	if db == nil then return false end
	local key = PRD_ROWS[row] and "prdKeepUp" or "personalResources"
	return db[key] ~= false and not ns.MasterOff(key, db)
end

-- No change for this long: at rest. (Regeneration ticks every 2 seconds.)
local REST_WINDOW = 3

local lastChange = { health = -math.huge, power = -math.huge, mana = -math.huge }
-- In a fight: whether each is still at rest since it started (nil: not in one).
local waiting

local watcher = CreateFrame("Frame")
-- (Your health and power only while the page's on, for its player frames or
-- the PRD's rows: off, every hit and tick of your power was heard for
-- nothing. Looked at again as the settings change (ns.BumpSettings: the
-- settings window shut, a profile) and as a fight starts or ends. Back on,
-- what changed meanwhile wasn't seen: at rest till the next change.
-- 2026-12-03, Tools/inert-plan.md.)
local unitEventsOn = false
local function SyncUnitEvents()
	local db = ns.db
	local on = db ~= nil and (ns.PersonalResourcesOn(db, "player") or ns.PersonalResourcesOn(db, "prd")) or false
	if on == unitEventsOn then return end
	unitEventsOn = on
	if on then
		watcher:RegisterUnitEvent("UNIT_HEALTH", "player")
		watcher:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
		watcher:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player") -- (a druid's form: a power of its own)
		watcher:RegisterUnitEvent("UNIT_MAXHEALTH", "player")
		watcher:RegisterUnitEvent("UNIT_MAXPOWER", "player")
	else
		watcher:UnregisterEvent("UNIT_HEALTH")
		watcher:UnregisterEvent("UNIT_POWER_UPDATE")
		watcher:UnregisterEvent("UNIT_DISPLAYPOWER")
		watcher:UnregisterEvent("UNIT_MAXHEALTH")
		watcher:UnregisterEvent("UNIT_MAXPOWER")
	end
end
unitEventsOn = true
watcher:RegisterUnitEvent("UNIT_HEALTH", "player")
watcher:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
watcher:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
watcher:RegisterUnitEvent("UNIT_MAXHEALTH", "player")
watcher:RegisterUnitEvent("UNIT_MAXPOWER", "player")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:RegisterEvent("PLAYER_LOGIN")
ns.Listen("SETTINGS_CHANGED", SyncUnitEvents)
watcher:SetScript("OnEvent", function(_, event, _, powerToken)
	-- (Each fight looks afresh, on the first check in it.)
	if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_LOGIN" then
		waiting = nil
		SyncUnitEvents()
		return
	end
	-- (Only what the faded frames' ease goes by, not what's at rest: the max
	-- changes the share, and a loading screen can change either unheard.)
	if event == "PLAYER_ENTERING_WORLD" then
		ns.SecretEaseChanged("health")
		ns.SecretEaseChanged("power")
		return
	elseif event == "UNIT_MAXHEALTH" or event == "UNIT_MAXPOWER" then
		ns.SecretEaseChanged(event == "UNIT_MAXHEALTH" and "health" or "power")
		return
	end
	local kind = event == "UNIT_HEALTH" and "health" or "power"
	ns.SecretEaseChanged(kind)
	lastChange[kind] = GetTime()
	if waiting then
		waiting[kind] = false
	end
	-- (Mana apart, for the mana bar's row. A secret token: maybe mana.)
	if event == "UNIT_POWER_UPDATE" and (issecretvalue and issecretvalue(powerToken) or powerToken == "MANA") then
		lastChange.mana = GetTime()
		if waiting then
			waiting.mana = false
		end
	end
end)

local function RestedNow(kind, now)
	local rested = now - lastChange[kind] >= REST_WINDOW
	-- (Not yet: the frames' pass again as it comes to rest, Core.lua's ns.WakeFramesAt.)
	if not rested and ns.WakeFramesAt then ns.WakeFramesAt(lastChange[kind] + REST_WINDOW, "end: resource bar rest") end
	return rested
end

-- A row (the PRD's prd, prdpower, prdmana) to hold back from the fight now:
-- Wait at pull is on (one for every bar since 2026-11-15) and what it shows
-- has been at rest since the fight started. Out of a fight (casting at an
-- enemy, the pull), while it's at rest now.
-- (Not the player frame: it isn't a bar, and before 2.1.0 its own wait was
-- off to start with. Folded into Wait at pull, it came up only once you
-- were hit, not when a mob pulled you: a player's report, 2026-11-22.)
local ROW_WAIT = {
	prd = { "fightWaitPull", "health" },
	prdpower = { "fightWaitPull", "power" },
	prdmana = { "fightWaitPull", "mana" },
}
function ns.FightHold(row)
	local wait = ROW_WAIT[row]
	if not wait or not ns.db[wait[1]] or not ns.PersonalResourcesOn(nil, row) then
		return false
	end
	local now = GetTime()
	if InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")) then
		if not waiting then
			waiting = { health = RestedNow("health", now), power = RestedNow("power", now), mana = RestedNow("mana", now) }
		end
		return waiting[wait[2]] and (not wait[3] or waiting[wait[3]])
	end
	waiting = nil
	return RestedNow(wait[2], now) and (not wait[3] or RestedNow(wait[3], now))
end

local function Readable(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

-- Keep up, by row: a share of health or power (0-1). 0: never kept up by
-- it; 100%: always; 99% (NOT_FULL) and up: while it isn't full at all (rage
-- and the like: until drained, Rage counts until 0); under that: while it's
-- under the share. Held back at the pull by Wait at pull.
local NOT_FULL = 0.99
local function Rule(value)
	value = tonumber(value) or 0
	if value <= 0 then return "off" end
	if value >= 1 then return "always" end
	if value >= NOT_FULL - 1e-6 then return "notfull" end
	return "below"
end
ns.PR_NOT_FULL = NOT_FULL

-- A row's columns: 1 In combat, 2 After combat, 3 Out of combat. The setting a
-- column goes by: its own, or (linked) the one to its left's.
local COLUMN_SUFFIX = { "", "Calm", "Always" }
local LINK_SUFFIX = { nil, "LinkCalm", "LinkAlways" }
local function ColumnKey(db, key, col)
	if col == 3 and db[key .. "LinkAlways"] ~= false then col = 2 end
	if col == 2 and db[key .. "LinkCalm"] ~= false then col = 1 end
	return key .. COLUMN_SUFFIX[col]
end
local function ColumnShare(db, key, col)
	return tonumber(db[ColumnKey(db, key, col)]) or 0
end
ns.PrColumnKey, ns.PrColumnShare = ColumnKey, ColumnShare
ns.PR_COLUMN_SUFFIX, ns.PR_LINK_SUFFIX = COLUMN_SUFFIX, LINK_SUFFIX
-- Each resource's own numbers (Mana, Energy, Rage... since 2026-12-26, the user: "its just so confusing when it says show
-- maelstrom under 50% and its not showing"). One not touched yet goes by its row's columns above, as ever: nothing is
-- migrated. db.prOwn["prPowerPlayer:RAGE"] = "in combat/after/out@the row's three as they were": its row's columns
-- changed since (a profile, a welcome window choice, the gamepad UI's own) and the row's count again.
-- A share is the part it's kept up by: for one that rests full, under it; for one that rests empty (Rage, Maelstrom),
-- over what's left of it: 0.4 is over 60%, 0.99 and up over 0%, while you have any. 0: never; 1: always, for both.
-- Cost: with none of its own, one table read a pass; each saved text is taken apart once.
ns.POWER_KINDS = { { "MANA", 0 }, { "ENERGY", 3 }, { "FOCUS", 2 }, { "RAGE", 1 }, { "MAELSTROM", 11 }, { "RUNIC_POWER", 6 },
	{ "INSANITY", 13 }, { "LUNAR_POWER", 8 }, { "FURY", 17 }, { "PAIN", 18 } }
local ownIds, ownTexts = {}, {}
local function OwnId(key, token)
	local ids = ownIds[key]
	if not ids then
		ids = {}
		ownIds[key] = ids
	end
	local id = ids[token]
	if not id then
		id = key .. ":" .. token
		ids[token] = id
	end
	return id
end
ns.OwnPowerId = OwnId
local function Taken(text)
	local own = ownTexts[text]
	if own == nil then
		own = false
		local parts = { text:match("^([%d.]+)/([%d.]+)/([%d.]+)@([%d.]+)/([%d.]+)/([%d.]+)$") }
		if #parts == 6 then
			own = {}
			for i = 1, 6 do own[i] = tonumber(parts[i]) or 0 end
		end
		ownTexts[text] = own
	end
	return own
end
local function OwnShares(db, key, token)
	local all = db.prOwn
	local text = type(all) == "table" and token and all[OwnId(key, token)]
	local own = type(text) == "string" and Taken(text)
	if not own then return nil end
	for col = 1, 3 do
		if math.abs(own[col + 3] - ColumnShare(db, key, col)) > 0.0001 then return nil end
	end
	return own
end
-- A resource's share in a column. (Its row's, for one resting at 0: any share is "while you have any".)
local function PowerShare(db, key, token, col)
	local own = OwnShares(db, key, token)
	if own then return own[col], true end
	local share = ColumnShare(db, key, col)
	if token and ns.EMPTY_AT_REST[token] and share > 0 and share < 1 then
		share = db.drainWhenNotEmpty and NOT_FULL or 0
	end
	return share, false
end
-- Your mana while something else is your power: as its own line says, or as its row's does (prPowerLines); a player
-- from before: only where it counted, beside the Cine Mana Bar and a resource that rests full.
local function BesideShare(db, key, col, token, manaBar)
	local share, own = PowerShare(db, key, "MANA", col)
	if own then return share, true end
	if share >= 1 then return 0, false end -- (the row's Always: the other one's already)
	if db.prPowerLines then return share, false end
	if manaBar and Rule(share) == "below" and not (token and ns.EMPTY_AT_REST[token]) then return share, false end
	return 0, false
end

-- For the pages (UI/ShowRow.lua). bar: a power bar's row, not the player frame's.
local function MainPower()
	local powerType, token = UnitPowerType("player")
	if issecretvalue and (issecretvalue(powerType) or issecretvalue(token)) then return nil end
	return token, powerType
end
ns.MainPower = MainPower
local CLASS_POWERS = { WARRIOR = { "RAGE" }, ROGUE = { "ENERGY" }, HUNTER = { "FOCUS", "MANA" }, DRUID = { "MANA", "ENERGY", "RAGE", "LUNAR_POWER" },
	SHAMAN = { "MANA", "MAELSTROM" }, PRIEST = { "MANA", "INSANITY" }, MONK = { "MANA", "ENERGY" }, DEATHKNIGHT = { "RUNIC_POWER" },
	DEMONHUNTER = { "FURY", "PAIN" } }
local FORMS = { MANA = true, ENERGY = true, RAGE = true } -- (a druid's, whatever the form)
-- Whether you have this resource now: your power, one your class or spec has, a druid's in another form.
function ns.HasPower(token, bar)
	local main = MainPower()
	if token == main then return true end
	local _, class = UnitClass("player")
	local mine = false
	for _, each in ipairs(CLASS_POWERS[class] or { "MANA" }) do mine = mine or each == token end
	if not mine then return false end
	if class == "DRUID" and FORMS[token] then return true end
	if bar and token == "MANA" then return false end -- (a bar shows your power: mana only as that)
	for _, kind in ipairs(ns.POWER_KINDS) do
		if kind[1] == token then
			local most = UnitPowerMax("player", kind[2])
			return not (type(most) == "number" and not (issecretvalue and issecretvalue(most)) and most <= 0)
		end
	end
	return false
end
-- What its line says: its share in a column. (A druid's mana: as in caster form.)
function ns.PowerLineShare(db, key, token, col)
	local main = MainPower()
	if token == "MANA" and main and main ~= "MANA" and key == "prPowerPlayer" and select(2, UnitClass("player")) ~= "DRUID" then
		return (BesideShare(db, key, col, main, ns.PersonalManaShown and ns.PersonalManaShown()))
	end
	return (PowerShare(db, key, token, col))
end
-- Whether it counts at this moment: not a druid's in another form, nor mana that isn't counted beside it.
function ns.PowerCountsNow(db, key, token)
	local main = MainPower()
	if main == nil or token == main then return true end
	if token ~= "MANA" or key ~= "prPowerPlayer" then return false end
	return (OwnShares(db, key, token) or db.prPowerLines) and true or false
end
local OWN_TEXT = "%.4f/%.4f/%.4f@%.4f/%.4f/%.4f"
local function WriteOwn(db, key, token, fight, after, out)
	if type(db.prOwn) ~= "table" then db.prOwn = {} end
	db.prOwn[OwnId(key, token)] = OWN_TEXT:format(fight, after, out, ColumnShare(db, key, 1), ColumnShare(db, key, 2), ColumnShare(db, key, 3))
end
-- One column of one resource, the player's: all three its own from then on, the others as they were.
function ns.SetPowerLine(db, key, token, col, share)
	local shares = { ns.PowerLineShare(db, key, token, 1), ns.PowerLineShare(db, key, token, 2), ns.PowerLineShare(db, key, token, 3) }
	shares[col] = share
	WriteOwn(db, key, token, shares[1], shares[2], shares[3])
end
-- The row's three columns written, each its own; the resources' own numbers kept, their In combat off if fightOff.
local function WriteRow(db, key, fight, after, out)
	db[key], db[key .. "Calm"], db[key .. "Always"] = fight, after, out
	db[key .. "LinkCalm"], db[key .. "LinkAlways"] = false, false
end
function ns.PowerRowFightOff(db, key)
	local kept = {}
	for _, kind in ipairs(ns.POWER_KINDS) do kept[kind[1]] = OwnShares(db, key, kind[1]) end
	WriteRow(db, key, 0, ColumnShare(db, key, 2), ColumnShare(db, key, 3))
	for token, own in pairs(kept) do WriteOwn(db, key, token, 0, own[2], own[3]) end
end
function ns.PowerRowOff(db, key)
	WriteRow(db, key, 0, 0, 0)
	for _, kind in ipairs(ns.POWER_KINDS) do
		if type(db.prOwn) == "table" then db.prOwn[OwnId(key, kind[1])] = nil end
	end
end

-- In a fight now, and in the after-combat window (Frames.lua's
-- ns.AfterFightCause), for the passes that aren't told.
local function PhaseNow()
	local fighting = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
	return fighting, not fighting and ns.AfterFightCause ~= nil and ns.AfterFightCause() ~= nil
end
-- A row's share now (nil: no such key): its column for now's, In combat
-- in a fight, After combat after one, else Out of combat. Also which
-- column.
ns.KeepUpPhase = PhaseNow
local function ShareNow(db, key, fighting, afterFight)
	if not key then return nil end
	local col = fighting and 1 or afterFight and 2 or 3
	return ColumnShare(db, key, col), col
end

-- A share of a number and its max. nil: secret (or no max).
local function Share(value, max)
	if Readable(value) and Readable(max) and max > 0 then return value / max end
end

local function RestsAtZero(token)
	return type(token) == "string" and not (issecretvalue and issecretvalue(token)) and ns.EMPTY_AT_REST[token] or false
end

-- A frame's row on the page's table: player, prd (health), prdpower, prdmana,
-- or an addon's power bar ("addon").
local function RowOf(setting, entry)
	if ns.ADDON_POWER_BARS[entry.name] then return "addon" end
	return setting == "prdWhenNotFull" and entry.group or "player"
end
-- Its Show below settings, health and power (false: no such row). An
-- addon's power bar: its own, by addon (ns.AddPowerBarFrame).
local ROW_KEYS = {
	player = { "prHealthPlayer", "prPowerPlayer" },
	prd = { "prHealthPrd", false },
	prdpower = { false, "prPowerPrd" },
	prdmana = { false, "prPowerMana" },
	petframe = { "prPetHealth", false },
}
local function RowKeys(row, entry)
	if row == "addon" then
		return nil, "prPower" .. ns.ADDON_POWER_BARS[entry.name]
	end
	local keys = ROW_KEYS[row]
	if keys then return keys[1] or nil, keys[2] or nil end
end

-- The power a row's Show below goes by: the Cine Mana Bar's, your mana
-- (while it's up); the others', the power they show. nil: none, or secret.
local function RowPower(row, manaBar)
	if row == "prdmana" then
		if manaBar then return 0, "MANA" end
		return nil
	end
	local powerType, token = UnitPowerType("player")
	if not Readable(powerType) then return nil end
	return powerType, token
end

local function HealthShare(unit)
	return Share(UnitHealth(unit), UnitHealthMax(unit))
end

-- Mana not full, for the Cine Mana Bar's row. Secret: still changing.
local function ManaRecovering()
	local mana, maxMana = UnitPower("player", 0), UnitPowerMax("player", 0)
	if Readable(mana) and Readable(maxMana) then
		return maxMana > 0 and mana < maxMana
	end
	return not RestedNow("mana", GetTime())
end

-- Your health not full. Secret: still changing.
local function HealthNotFull()
	local health, maxHealth = UnitHealth("player"), UnitHealthMax("player")
	if Readable(health) and Readable(maxHealth) then
		return maxHealth > 0 and health < maxHealth
	end
	return not RestedNow("health", GetTime())
end

-- Whether a frame's Not full health the game won't say goes by the game's
-- curve (ThresholdSecret) rather than the guess from health's change events:
-- the guess comes and goes between them (up 3 seconds after each change),
-- so a frame not full but not regenerating (a ghost, slow ticks) flickered
-- up and down. Not the PRD's stand-in nor frames an addon's alpha hook
-- breaks on (NO_SECRET_ALPHA). (Only while its column for now says so:
-- each pass asks again.)
local function HealthNotFullByCurve(entry)
	return UnitHealthPercent ~= nil and not HealthShare("player")
		and entry.name ~= "CinematicPersonalResource" and not ns.NO_SECRET_ALPHA[entry.name]
		and ns.HealthCurveReady() or false
end

-- The powers a row goes by now, 1 or 2 (0: none): the one it shows, and for the player frame your mana beside it. Each:
-- type and token (nil: secret, or no Cine Mana Bar), share, rule (Rule) and over (it rests at 0). The same two tables
-- every time: read before the next call.
local lines = { {}, {} }
local function PowerLines(db, row, key, col, manaBar)
	if not key or not col then return 0 end
	local powerType, token = RowPower(row, manaBar)
	if token ~= nil and (type(token) ~= "string" or issecretvalue and issecretvalue(token)) then token = nil end
	local line = lines[1]
	line.type, line.token, line.over, line.row = powerType, token, RestsAtZero(token), row
	local mine
	if row == "prdmana" then line.share = ColumnShare(db, key, col) else line.share, mine = PowerShare(db, key, token, col) end
	line.exact = mine or db.prPowerLines
	line.rule = Rule(line.share)
	if row ~= "player" or powerType == 0 then return 1 end
	local share, own = BesideShare(db, key, col, token, manaBar)
	if share <= 0 then return 1 end
	local most = UnitPowerMax("player", 0)
	if Readable(most) and most <= 0 then return 1 end
	-- (A player from before: both hidden, only the first one's was asked.)
	if not own and not db.prPowerLines and powerType ~= nil and not Readable(UnitPower("player", powerType)) then return 1 end
	line = lines[2]
	line.type, line.token, line.over, line.row, line.share, line.rule = 0, "MANA", false, row, share, Rule(share)
	return 2
end
-- What one that rests empty has to be over (0-1).
local function OverShare(share) return share >= NOT_FULL - 1e-6 and 0 or 1 - share end
-- Whether a power keeps its row up: true, false, or nil when the game won't say (its curve does it, ThresholdSecret).
local function LineUp(line, entry)
	local rule, powerType = line.rule, line.type
	if rule == "off" then return false end
	if rule == "always" then return true end
	if line.row == "prdmana" then
		if powerType == nil then return false end
		if rule == "notfull" then return ManaRecovering() end
	end
	if line.over then
		local power, most = UnitPower("player", powerType), UnitPowerMax("player", powerType)
		if Readable(power) then
			local over = OverShare(line.share)
			if over <= 0 then return power > 0 end
			return (Share(power, most) or 0) > over
		end
		if line.exact and UnitPowerPercent and ns.ManaCurveReady() and not ns.NO_SECRET_ALPHA[entry.name] then return nil end
		return not RestedNow("power", GetTime())
	end
	if rule == "notfull" then
		if line == lines[2] then return ManaRecovering() end
		local power, most = UnitPower("player"), UnitPowerMax("player")
		if Readable(power) and Readable(most) then return most > 0 and power < most end
		return not RestedNow("power", GetTime())
	end
	if powerType == nil then return false end
	local share = Share(UnitPower("player", powerType), UnitPowerMax("player", powerType))
	if share then return share < line.share end
	-- (No curve for a frame whose alpha has to stay readable: up while it still changes, as Not full.)
	if ns.NO_SECRET_ALPHA[entry.name] then return not RestedNow(powerType == 0 and "mana" or "power", GetTime()) end
	return nil
end

-- A health row's Fade to under its share now: the share it fades in from
-- and the one it's fully up at, or nil (no fade: not a "below" share, Fade
-- to Off, or at or over the share).
local function FadeRange(db, healthKey, hShare)
	if not healthKey or Rule(hShare) ~= "below" then return nil end
	local full = tonumber(db[healthKey .. "Fade"]) or 0
	if full <= 0 or full >= hShare then return nil end
	return hShare, full
end

-- Whether your player frame, personal resource display or pet frame stays up
-- now in CineMode, shown like a fight's frames. setting: the frame's kind
-- (Frames.lua's PORTRAIT_FRAMES; nil for the pet frame); afterFight: within
-- the Calm Timer of a fight, fall or other health loss (Life Tap), or coming
-- back to life. Each row's share: the page's table (ROW_KEYS).
-- (Dead or a ghost: no personal resource display, whatever its rows say.
-- Your health isn't full then, so Not full kept it up, empty bars and all.)
local function PrdWhileDead(setting)
	return setting == "prdWhenNotFull" and ns.Flag(UnitIsDeadOrGhost("player")) and true or false
end
-- (Dead or a ghost: your health isn't low, it's gone, so the player frame's
-- Show below rows don't keep it up (a player's report 2026-11-19: up the
-- whole ghost walk). Always still does.)
local function PlayerFrameWhileDead(setting)
	return setting == "portraitWhenNotFull" and ns.Flag(UnitIsDeadOrGhost("player")) and true or false
end
function ns.KeepYourFrameUp(setting, entry, afterFight, fighting)
	local db = ns.db
	local pet = ns.PET_FRAMES[entry.name]
	if not pet and not setting then
		return false
	end
	local row = pet and "petframe" or RowOf(setting, entry)
	if not ns.PersonalResourcesOn(db, row) or PrdWhileDead(setting) then
		return false
	end
	local healthKey, powerKey = RowKeys(row, entry)
	local manaBar = ns.PersonalManaShown and ns.PersonalManaShown()
	local hShare = ShareNow(db, healthKey, fighting, afterFight)
	local health = Rule(hShare)
	local nfHealth = health == "notfull"
	local count = PowerLines(db, row, powerKey, fighting and 1 or afterFight and 2 or 3, manaBar)
	if health == "always" or count > 0 and lines[1].rule == "always" or count > 1 and lines[2].rule == "always" then
		return true
	end
	if PlayerFrameWhileDead(setting) then
		return false
	end
	-- (Wait at pull: held back at a fight's start, whatever the share.)
	if fighting and not pet and ns.FightHold(row) then
		return false
	end
	if health == "below" then
		local share = HealthShare(pet and "pet" or "player")
		-- (Fade to: fully up only at it; above, ns.KeepUpFadeLevel's share.)
		local _, full = FadeRange(db, healthKey, hShare)
		if share and share < (full or hShare) then return true end
	end
	for i = 1, count do
		if LineUp(lines[i], entry) then return true end
	end
	-- (WoW Forever's personal health bar is your nameplate, faded through a
	-- stand-in whose alpha the plates work with: no curve for it. Secret
	-- health there: up while it isn't full, as at 99%. The same for a frame an
	-- addon has to read the alpha of: NO_SECRET_ALPHA.)
	if health == "below" and not pet and (entry.name == "CinematicPersonalResource" or ns.NO_SECRET_ALPHA[entry.name])
		and not HealthShare("player") then
		nfHealth = true
	end
	if not nfHealth then
		return false
	end
	if pet then
		return ns.IsPetRecovering() or false
	end
	-- (Secret health: the game's curve sets the alpha instead, ThresholdSecret.)
	return not HealthNotFullByCurve(entry) and HealthNotFull() or false
end

-- In a fight and held back at its start (Wait at pull), for the passes that
-- aren't told whether you're fighting.
local function HeldAtPull(row)
	return (InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))) and ns.FightHold(row)
end

-- Fade to (FadeRange): how far up (0-1) your player frame or PRD's health
-- bar is while CineMode would hide it (KeepYourFrameUp said no), by your
-- health between its row's share and Fade to. nil: no fade now (or secret
-- health: ThresholdSecret's curve does it). Frames.lua asks, each tick.
function ns.KeepUpFadeLevel(setting, entry, afterFight, fighting)
	local db = ns.db
	if not setting or ns.Flag(UnitIsDeadOrGhost("player")) then return nil end
	local row = RowOf(setting, entry)
	if not ns.PersonalResourcesOn(db, row) then return nil end
	if row ~= "player" and row ~= "prd" then return nil end
	local healthKey = RowKeys(row, entry)
	local start, full = FadeRange(db, healthKey, ShareNow(db, healthKey, fighting, afterFight))
	if not start or (fighting and ns.FightHold(row)) then return nil end
	local share = HealthShare("player")
	if not share or share >= start then return nil end
	return math.min(1, (start - share) / (start - full))
end

-- How much of a frame shows while CineMode would hide it (KeepYourFrameUp
-- said no): none. (Opacity while hidden and Fade range: gone 2026-11-15,
-- for the In combat / After combat / Out of combat columns.)
function ns.YourFrameLevel()
	return 0
end

-- Health or power the game won't say (WoW Forever: health in fights, mana
-- even out of them, tested 2026-11-13): the game works out "under the
-- share" itself, through a curve (1 below the share, 0 above), and its
-- secret answer goes straight into the frame's alpha, as Vitals Vision does
-- with health (LowHealth.lua). nil: no curve API here.
-- (By share, fade range and opacity while hidden: 1 under the share, down
-- over the range to the opacity.)
local curves = {}
local function CurveAt(share, range, floor)
	range, floor = range or 0, floor or 0
	local key = ("%.4f:%.4f:%.4f"):format(share, range, floor)
	if curves[key] ~= nil then return curves[key] or nil end
	curves[key] = false
	if not (C_CurveUtil and C_CurveUtil.CreateCurve and Enum.LuaCurveType) then
		return nil
	end
	local ok, curve = pcall(C_CurveUtil.CreateCurve)
	if ok and curve then
		curve:SetType(Enum.LuaCurveType.Linear)
		curve:AddPoint(0, 1)
		if range > 0 then
			curve:AddPoint(share, 1)
			local top = math.min(1, share + range)
			if top < 1 then
				curve:AddPoint(top, floor)
				curve:AddPoint(1, floor)
			else
				curve:AddPoint(1, 1 - (1 - share) / range * (1 - floor))
			end
		else
			curve:AddPoint(math.max(0, share - 0.005), 1)
			curve:AddPoint(share, floor)
			curve:AddPoint(1, floor)
		end
		curves[key] = curve
	end
	return curves[key] or nil
end
function ns.ManaCurveReady()
	return CurveAt(0.5) ~= nil and UnitPowerPercent ~= nil
end
-- The same turned around, for a power that rests empty: 0 up to the share, 1 over it (over 0: while there's any).
local overCurves = {}
local function OverCurveAt(over)
	local key = math.floor(over * 1000 + 0.5)
	if overCurves[key] == nil then
		overCurves[key] = false
		local ok, curve
		if C_CurveUtil and C_CurveUtil.CreateCurve and Enum.LuaCurveType then ok, curve = pcall(C_CurveUtil.CreateCurve) end
		if ok and curve then
			curve:SetType(Enum.LuaCurveType.Linear)
			curve:AddPoint(0, 0)
			if over > 0 then curve:AddPoint(over, 0) end
			curve:AddPoint(math.min(0.999, over + 0.004), 1)
			curve:AddPoint(1, 1)
			overCurves[key] = curve
		end
	end
	return overCurves[key] or nil
end
local function PowerCurveAt(share, over, range, floor)
	if over then return OverCurveAt(OverShare(share)) end
	return CurveAt(share, range, floor)
end
-- Not full's share on the game's health curve: just short of full.
local NOT_FULL_CURVE = 0.999
function ns.HealthCurveReady()
	return CurveAt(NOT_FULL_CURVE) ~= nil and UnitHealthPercent ~= nil
end
-- A value kept between two others, secret ones too: a hidden status bar does
-- it (rule forever.statusbar.clamps-secrets).
local bar
local function Clamp(value, low, high)
	if not bar then
		bar = CreateFrame("StatusBar")
		bar:Hide()
	end
	bar:SetMinMaxValues(low, high)
	bar:SetValue(value)
	return bar:GetValue()
end
-- The game's answer now: health's curve, power's, or the highest of what's
-- given, so any one keeps the frame up. (One at a time, the frame went at
-- full health and came back for low mana: a player's report 2026-12-19.)
local function Higher(answer, powerType, curve)
	-- (The clamp refused: the first answer alone, not none.)
	local ok, higher = pcall(Clamp, UnitPowerPercent("player", powerType, false, curve), answer, 1)
	return ok and higher or answer
end
local function Sample(health, curve, powerType, powerCurve, secondType, secondCurve)
	local answer
	if health then
		answer = UnitHealthPercent("player", true, curve)
		if powerCurve then answer = Higher(answer, powerType, powerCurve) end
	else
		answer = UnitPowerPercent("player", powerType, false, curve)
	end
	if secondCurve then answer = Higher(answer, secondType, secondCurve) end
	return answer
end
-- A spec's curves (ns.ThresholdSecret's): the first, power's beside health's, and your mana's beside your power's.
local function SpecCurves(spec)
	local curve, powerCurve
	if spec.health then
		curve = CurveAt(spec.share, spec.range, spec.floor)
		powerCurve = spec.powerType and PowerCurveAt(spec.powerShare, spec.powerOver, 0, spec.floor) or nil
	else
		curve = PowerCurveAt(spec.share, spec.powerOver, spec.range, spec.floor)
	end
	return curve, powerCurve, spec.secondType and PowerCurveAt(spec.secondShare, false, 0, spec.floor) or nil
end
local function SecretAlpha(frame, ...)
	frame:SetAlpha(Sample(...))
end

-- Whether a frame's Show below can't be told because the game won't say,
-- so the game sets its alpha (ns.SetThresholdSecretAlpha): what it goes by
-- ({ health = true, share } and/or { powerType = n }: health's share in
-- share, power's beside it in powerShare, alone in share; powerOver: it rests
-- empty; secondType, secondShare: your mana beside them), or false. As
-- KeepYourFrameUp picks the rows. (One table per row, filled again: asked for
-- every frame, every pass.)
local secretSpecs = {}
function ns.ThresholdSecret(setting, entry)
	local db = ns.db
	if not setting or ns.NO_SECRET_ALPHA[entry.name] or PrdWhileDead(setting)
		or PlayerFrameWhileDead(setting) then
		return false
	end
	local row = RowOf(setting, entry)
	if not ns.PersonalResourcesOn(db, row) then return false end
	if HeldAtPull(row) then return false end
	local healthKey, powerKey = RowKeys(row, entry)
	local manaBar = ns.PersonalManaShown and ns.PersonalManaShown()
	local fighting, afterFight = PhaseNow()
	local hShare = ShareNow(db, healthKey, fighting, afterFight)
	local health = Rule(hShare)
	local nfHealth = health == "notfull"
	local spec = secretSpecs[row]
	if not spec then
		spec = {}
		secretSpecs[row] = spec
	end
	spec.range, spec.floor = 0, 0
	-- (Fade to: fully up under it, fading out to none at the share.)
	local fadeStart, fadeFull = FadeRange(db, healthKey, hShare)
	local healthShare, healthRange = hShare, spec.range
	if fadeStart then healthShare, healthRange = fadeFull, fadeStart - fadeFull end
	local healthSecret = health == "below" and UnitHealthPercent and not HealthShare("player")
		and CurveAt(healthShare, healthRange, spec.floor) and true or false
	-- (Not full the same way, at just short of full: KeepYourFrameUp leaves it
	-- to the curve, HealthNotFullByCurve.)
	if not healthSecret and nfHealth and HealthNotFullByCurve(entry)
		and CurveAt(NOT_FULL_CURVE, 0, spec.floor) then
		healthSecret, healthShare, healthRange = true, NOT_FULL_CURVE, 0
	end
	-- (The powers the game won't say: LineUp's nil.)
	spec.powerType, spec.powerOver, spec.secondType = nil, nil, nil
	local count = UnitPowerPercent and PowerLines(db, row, powerKey, fighting and 1 or afterFight and 2 or 3, manaBar) or 0
	for i = 1, count do
		local line = lines[i]
		if line.type ~= nil and LineUp(line, entry) == nil and PowerCurveAt(line.share, line.over, 0, spec.floor) then
			if spec.powerType == nil then
				spec.powerType, spec.powerShare, spec.powerOver = line.type, line.share, line.over
			else
				spec.secondType, spec.secondShare = line.type, line.share
			end
		end
	end
	if healthSecret then
		spec.health, spec.share, spec.range = true, healthShare, healthRange
		return spec
	end
	if spec.powerType ~= nil then
		spec.health, spec.share = nil, spec.powerShare
		return spec
	end
	return false
end
function ns.SetThresholdSecretAlpha(frame, spec)
	if not spec then return end
	local curve, powerCurve, secondCurve = SpecCurves(spec)
	if not curve then return end
	local ok, err = pcall(SecretAlpha, frame, spec.health, curve, spec.powerType, powerCurve, spec.secondType, secondCurve)
	ns.lowManaSecretError = not ok and tostring(err) or nil
end

-- The same, faded: your health or power crossing a share the game won't say
-- fades the frame over the Fade in / Fade out time, as everything else does
-- (the curve alone is a step: the player frame snapped off at full health, a
-- player's report 2026-12-13). Which way it goes is secret, so both are
-- worked out at once and the game picks: a status bar keeps its value between
-- its min and max, secret ones too, so
--   alpha = the alpha before, kept between min(H, t in) and max(H, 1 - t out)
-- is a straight fade to H (the curve's answer, 0-1) from wherever it was, t
-- being the time since the change over the fade's time. Each change starts a
-- track of its own on top of the ones still running: a regen tick that
-- changes nothing doesn't hold up a fade already on its way.
-- Per entry (entry.ease): made once, its lists used again. Costs nothing at
-- rest: the driver's OnUpdate runs only while a track does.
do
	local TRACKS = 8 -- (at most this many changes fading at once: closer ones wait for the next slot)
	local stamps = { health = 0, power = 0 } -- (counted up by each change, SecretEaseChanged)
	local eased, driver = {}, nil -- eased[entry] = true: its alpha is ours to ease

	local function Progress(since, duration)
		return duration > 0 and math.min(1, math.max(0, since / duration)) or 1
	end
	-- Counted up by every change the entry goes by: health's, power's or both.
	local function Stamp(ease)
		return (ease.health and stamps.health or 0) + (ease.powerType and stamps.power or 0)
	end

	-- Where the fade is now. Tracks run out: the last one that has is the
	-- base, and what came before it counts for nothing.
	local function Value(ease, now)
		local fadeIn, fadeOut = ns.FadeInTime(), ns.FadeOutTime()
		local longest = math.max(fadeIn, fadeOut)
		local at, to, n = ease.at, ease.to, ease.n
		local done = 0
		for i = n, 1, -1 do
			if now - at[i] >= longest then
				done = i
				break
			end
		end
		if done > 0 then
			ease.base = to[done]
			for i = 1, n do at[i], to[i] = at[i + done], to[i + done] end
			n = n - done
			ease.n = n
		end
		local alpha = ease.base
		for i = 1, n do
			local since, goal = now - at[i], to[i]
			local low = Clamp(goal, 0, Progress(since, fadeIn))
			local high = Clamp(goal, 1 - Progress(since, fadeOut), 1)
			alpha = Clamp(alpha, low, high)
		end
		return alpha
	end

	-- A change since the last sample: a track to what the game says now.
	local function Catch(ease, now)
		local stamp = Stamp(ease)
		if ease.stamp == stamp then return end
		local n = ease.n
		if n > 0 and now - ease.at[n] < math.max(ns.FadeInTime(), ns.FadeOutTime()) / TRACKS then return end
		n = n + 1
		ease.to[n], ease.at[n], ease.n = Sample(ease.health, ease.curve, ease.powerType, ease.powerCurve,
			ease.secondType, ease.secondCurve), now, n
		ease.stamp = stamp
	end

	local function Draw(entry, ease, now)
		Catch(ease, now)
		local alpha = Value(ease, now)
		if ease.bars then
			-- (The resource bars' stand-in: they take it, Frames.lua's Hold. Its own
			-- fade under way: whichever is further up, as below.)
			ease.alpha = entry.alpha > 0 and Clamp(alpha, math.min(1, entry.alpha), 1) or alpha
			return
		end
		-- (An addon's frame that addon has hidden itself, its own alpha 0: stays so.)
		if (entry.baseAlpha or 1) <= 0 then return end
		-- (Our own fade under way, up or down: whichever is further up.)
		if entry.alpha > 0 then alpha = Clamp(alpha, math.min(1, entry.applied or entry.alpha), 1) end
		local was = entry.settingAlpha
		entry.settingAlpha = true -- (ours: an addon frame's own-alpha hook mustn't take it as its)
		entry.frame:SetAlpha(alpha)
		entry.settingAlpha = was
	end
	-- (Refused: said in /cine log's lowManaSecretError, and the plain curve from then on.)
	local function TryDraw(entry, ease)
		local ok, err = pcall(Draw, entry, ease, GetTime())
		if not ok then
			ns.secretEaseOff = tostring(err)
			ns.lowManaSecretError = ns.secretEaseOff
		end
		return ok
	end

	local function Drive(self)
		local busy, bars = false, false
		for entry in pairs(eased) do
			local ease = entry.ease
			if entry.removed or ns.secretEaseOff then
				ns.EndSecretEase(entry)
			elseif ease.n > 0 or ease.stamp ~= Stamp(ease) then
				TryDraw(entry, ease)
				bars = bars or ease.bars
				busy = busy or ease.n > 0
			end
		end
		if bars and ns.RedrawPowerBars then ns.RedrawPowerBars() end
		if not busy then self:Hide() end
	end
	local function Wake()
		if not driver then
			driver = ns.TimedFrame("PersonalResources.lua")
			driver:Hide()
			driver:SetScript("OnUpdate", Drive)
		end
		driver:Show()
	end
	-- Your health or power changed (the watcher above).
	function ns.SecretEaseChanged(kind)
		stamps[kind] = stamps[kind] + 1
		if next(eased) then Wake() end
	end

	-- An entry's alpha eased from now on, by this spec (ns.ThresholdSecret):
	-- again each pass, for a share or a kind that changed. up: it's shown now,
	-- so it starts where the game says (it fades out from our own fade); else
	-- from hidden, fading in. bars: the resource bars' stand-in. False: not here.
	function ns.BeginSecretEase(entry, spec, up, bars)
		if ns.secretEaseOff then return false end
		local curve, powerCurve, secondCurve = SpecCurves(spec)
		if not curve then return false end
		local ease = entry.ease
		if not ease then
			ease = { at = {}, to = {}, n = 0, base = 0 }
			entry.ease = ease
		end
		local health, powerType = spec.health, spec.powerType
		if eased[entry] then
			if ease.curve ~= curve or ease.health ~= health or ease.powerType ~= powerType
				or ease.powerCurve ~= powerCurve or ease.secondCurve ~= secondCurve then
				ease.secondType, ease.secondCurve = spec.secondType, secondCurve
				ease.health, ease.curve, ease.powerType, ease.powerCurve, ease.stamp = health, curve, powerType, powerCurve, nil
				Wake()
			end
			return true
		end
		ease.health, ease.curve, ease.powerType, ease.powerCurve, ease.bars = health, curve, powerType, powerCurve, bars
		ease.secondType, ease.secondCurve = spec.secondType, secondCurve
		ease.n, ease.base, ease.stamp = 0, 0, nil
		if up then
			local ok, now = pcall(Sample, health, curve, powerType, powerCurve, spec.secondType, secondCurve)
			if not ok then return false end
			ease.base, ease.stamp = now, Stamp(ease)
		end
		eased[entry] = true
		Wake()
		return true
	end
	function ns.EndSecretEase(entry)
		eased[entry] = nil
	end
	-- Drawn now, where the fade is (the Frames pass, and our own fade's steps).
	-- False: not eased, the caller draws.
	function ns.DrawSecretEase(entry)
		if not eased[entry] then return false end
		return TryDraw(entry, entry.ease)
	end
	function ns.SecretEased(entry) return eased[entry] or false end
end

-- (The low mana test's: /cine debug lowmana, LowManaTest.lua. Your mana
-- under the player frame's share now; the game's answer on a frame.)
local function PlayerPowerShareNow()
	local fighting, afterFight = PhaseNow()
	return PowerShare(ns.db, "prPowerPlayer", "MANA", fighting and 1 or afterFight and 2 or 3) or 0
end
function ns.LowManaNow()
	local share = PlayerPowerShareNow()
	if Rule(share) ~= "below" then return false end
	return (Share(UnitPower("player", 0), UnitPowerMax("player", 0)) or 1) < share
end
function ns.SetLowManaSecretAlpha(frame)
	ns.SetThresholdSecretAlpha(frame, { powerType = 0, share = PlayerPowerShareNow() })
end

-- The Why line for a row going by its After combat column now: what opened
-- the window (Frames.lua's ns.AfterFightCause).
local function CalmCauseText()
	local cause, ago = nil, nil
	if ns.AfterFightCause then cause, ago = ns.AfterFightCause() end
	local text
	if cause == "resurrect" then
		return L["In Calm Timer now: you came back to life, until your health and power are full"]
	elseif cause == "fall" then
		text = L["In Calm Timer now: you fell, %d sec ago (till the Calm Timer runs out)"]
	elseif cause == "lifetap" then
		text = L["In Calm Timer now: you cast a spell that costs health, %d sec ago (till the Calm Timer runs out)"]
	elseif cause == "health" then
		text = L["In Calm Timer now: you lost health out of a fight, %d sec ago (till the Calm Timer runs out)"]
	elseif cause == "fight" then
		text = L["In Calm Timer now: your last fight, %d sec ago (till the Calm Timer runs out)"]
	else
		return L["In Calm Timer now: after a fight, a fall, Life Tap or resurrecting"]
	end
	return text:format(math.floor((ago or 0) + 0.5))
end

-- A share in words, as the page's boxes show it: Off, < 30%, < 100%, Always.
local function ShareText(share)
	share = tonumber(share) or 0
	if share <= 0 then return L["Off"] end
	if share >= 1 then return L["Always"] end
	if share >= NOT_FULL - 1e-6 then return "< 100%" end
	return ("< %d%%"):format(math.floor(share * 100 + 0.5))
end
local COLUMN_NAMES = { L["In combat"], L["In Calm Timer"], L["Out of combat"] }
local COLUMN_WHEN = { L["In a fight it goes by %s for %s"], L["In the Calm Timer it goes by %s for %s"],
	L["Out of combat it goes by %s for %s"] }

-- A resource by the game's own name for it: Mana, Rage, Maelstrom...
function ns.PowerName(token)
	local name = type(token) == "string" and not (issecretvalue and issecretvalue(token)) and _G[token]
	return type(name) == "string" and name ~= "" and name or L["Power"]
end

-- The same, in words, for the Why window (Why.lua): each of this page's
-- settings that can keep this frame up, and whether it is now, every one
-- that applies (overlapping too). add(state, text, settingKey): "on" keeping
-- it up, "off" set but not now. As KeepYourFrameUp works it out.
function ns.YourFrameWhy(setting, entry, afterFight, fighting, add)
	local db = ns.db
	local page = L["Health & Resources"]
	local pet = ns.PET_FRAMES[entry.name] or false
	if not pet and not setting then return end
	local row = pet and "petframe" or RowOf(setting, entry)
	local healthKey, powerKey = RowKeys(row, entry)
	local manaBar = ns.PersonalManaShown and ns.PersonalManaShown()
	local hShare, hCol = ShareNow(db, healthKey, fighting, afterFight)
	local nowCol = fighting and 1 or afterFight and 2 or 3
	local health = Rule(hShare)
	local nfHealth = health == "notfull"
	-- (Each power it goes by, taken off the lists: they're filled again below.)
	local powers = {}
	for i = 1, PowerLines(db, row, powerKey, nowCol, manaBar) do
		local line = lines[i]
		powers[i] = { rule = line.rule, share = line.share, over = line.over, token = line.token, up = LineUp(line, entry), name = ns.PowerName(line.token) }
	end
	local power = "off"
	for _, line in ipairs(powers) do if line.rule ~= "off" then power = line.rule == "always" and "always" or power == "off" and line.rule or power end end
	if not ns.PersonalResourcesOn(db, row) then
		if health ~= "off" or power ~= "off" then
			add("off", L["The %s page is off, so its settings don't keep this up"]:format(page), "personalResources")
		end
		return
	end
	-- (Each line links to the column it goes by: its own setting, or the one
	-- it's linked to.)
	local hKey = healthKey and ColumnKey(db, healthKey, hCol)
	local pKey = powerKey and ColumnKey(db, powerKey, nowCol)
	-- (A row with only health or only power has no column for the other: nil.)
	local function Tag(col, share)
		if not col then return nil end
		return ("%s: %s"):format(COLUMN_NAMES[col], ShareText(share))
	end
	local function PowerSays(line, share)
		if line.over and share > 0 and share < 1 then return ("> %d%%"):format(math.floor(OverShare(share) * 100 + 0.5)) end
		return ShareText(share)
	end
	local function PowerTag(line, col, share) return ("%s: %s"):format(COLUMN_NAMES[col], PowerSays(line, share)) end
	-- (A column not in play now that would keep it up more: when it would.)
	for col = 1, 3 do
		local share = healthKey and ColumnShare(db, healthKey, col) or 0
		if healthKey and col ~= nowCol and share > hShare then
			add("off", COLUMN_WHEN[col]:format(Tag(col, share), pet and L["your pet's health"] or L["your health"]), ColumnKey(db, healthKey, col))
		end
	end
	for col = 1, powerKey and 3 or 0 do
		local line = powers[1]
		local share = row == "prdmana" and ColumnShare(db, powerKey, col) or PowerShare(db, powerKey, line.token, col)
		if col ~= nowCol and share > line.share then
			add("off", COLUMN_WHEN[col]:format(PowerTag(line, col, share), line.token and line.name or L["your power"]), ColumnKey(db, powerKey, col))
		end
	end
	if health == "off" and power == "off" then return end
	local hTag = Tag(hCol, hShare)
	if health == "always" then
		add("on", L["Kept up always (%s)"]:format(hTag), hKey)
	end
	if power == "always" then
		add("on", L["Kept up always (%s)"]:format(Tag(nowCol, 1)), pKey)
	end
	if health == "always" or power == "always" then return end
	if fighting and not pet and ns.FightHold(row) then
		add("off", L["Held back at the fight's start while you're at rest (Wait at pull)"],
			health ~= "off" and hKey or pKey)
		return
	end
	local calmKey -- (a line shown by the After combat column: what opened it, after)
	if health == "below" then
		local share = HealthShare(pet and "pet" or "player")
		local text
		local fadeStart, fadeFull = FadeRange(db, healthKey, hShare)
		if fadeStart then
			add("off", L["Fades in as your health drops under %s, fully up at %d%% (Fade to)"]:format(
				ShareText(hShare):gsub("^< ", ""), math.floor(fadeFull * 100 + 0.5)), healthKey .. "Fade")
		end
		if share and share < hShare then
			text = pet and L["Your pet's health is under %s (%s)"] or L["Your health is under %s (%s)"]
			add("on", text:format(ShareText(hShare):gsub("^< ", ""), hTag), hKey)
			if hCol == 2 then calmKey = hKey end
		elseif share or pet then
			text = pet and L["Shows while your pet's health is under %s (%s)"]
				or L["Shows while your health is under %s (%s)"]
			add("off", text:format(ShareText(hShare):gsub("^< ", ""), hTag), hKey)
		else
			add("off", L["Shows while your health is under %s (%s): the game won't say your health, so it " ..
				"sets the opacity itself"]:format(ShareText(hShare):gsub("^< ", ""), hTag), hKey)
		end
	end
	for _, line in ipairs(powers) do
		local tag = PowerTag(line, nowCol, line.share)
		local at = line.over and OverShare(line.share) or line.share
		at = ("%d%%"):format(math.floor(at * 100 + 0.5))
		local on, off
		if line.rule == "off" then
			on = nil
		elseif line.over then
			on, off = L["%s is over %s (%s)"], L["Shows while %s is over %s (%s)"]
		elseif line.rule == "below" then
			on, off = L["%s is under %s (%s)"], L["Shows while %s is under %s (%s)"]
		elseif line.up then
			add("on", L["%s isn't full yet (%s)"]:format(line.name, tag), pKey)
		else
			add("off", L["Stays up while %s isn't full (%s): it is"]:format(line.name, tag), pKey)
		end
		if on then
			add(line.up and "on" or "off", (line.up and on or off):format(line.name, at, tag)
				.. (line.up == nil and L[": the game won't say how much you have, so it sets the opacity itself"] or ""), pKey)
		end
		if line.up and nowCol == 2 then calmKey = calmKey or pKey end
	end
	if nfHealth then
		local shown = false
		if pet and ns.IsPetRecovering() then
			add("on", L["Your pet's health isn't full yet (%s)"]:format(hTag), hKey)
			shown = true
		elseif not pet and HealthNotFullByCurve(entry) then
			add("off", L["Shows while your health isn't full (%s): the game won't say your health, so it " ..
				"sets the opacity itself"]:format(hTag), hKey)
			shown = true
		elseif not pet and HealthNotFull() then
			add("on", L["Your health isn't full yet (%s)"]:format(hTag), hKey)
			shown = true
		end
		if shown and hCol == 2 then calmKey = calmKey or hKey end
		if not shown then
			add("off", pet and L["Stays up while your pet's health isn't full (%s): it is"]:format(hTag)
				or L["Stays up while its health or power isn't full (%s): it is"]:format(hTag), hKey)
		end
	end
	if calmKey then
		add("on", CalmCauseText(), calmKey)
	end
end
