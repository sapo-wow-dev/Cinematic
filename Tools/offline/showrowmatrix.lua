-- The Interface pages' lines (UI/ShowRow.lua): every row of ns.COMBAT_SHOW, each way it can be saved, what its line says
-- against what the game code does (ns.RowOnNow, which the frames pass agrees with) in each moment; then each answer
-- clicked and clicked back, its followers unmoved; and the limits. Both clients:
--   python -I Tools/offline/run.py Tools/offline/showrowmatrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local now, W = 1000, { place = "world" }
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	GetTime = function() return now end
	InCombatLockdown = function() return W.combat or false end
	UnitAffectingCombat = function(unit) return unit == "player" and W.combat or false end
	UnitIsDeadOrGhost = function() return false end
end)
local S, db = ns.ShowRow, ns.db
ns.GetPlaceType = function() return W.place end
ns.InGroup = function() return W.group or false end
ns.HasTarget = function() return (W.enemy or W.friendly) and true or false end
ns.IsEnemyUnit = function(unit) if unit == "target" and (W.enemy or W.friendly) then return W.enemy or false end return false end
local fails, checks = 0, 0
local function Check(ok, text)
	checks = checks + 1
	if ok then return end
	fails = fails + 1
	if fails <= 60 then print("FAIL " .. text) end
end
local function Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = Copy(v) end
	return out
end
local function Same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not Same(v, b[k]) then return false, k end end
	for k in pairs(b) do if a[k] == nil then return false, k end end
	return true
end
local LISTS = { "cineShow", "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "worldShow", "cityShow",
	"instanceShow", "bgShow", "groupShow", "frameRules", "rowFollow", "rowWas" }
local start = {}
for _, list in ipairs(LISTS) do start[list] = Copy(db[list]) end
local settings = {}
for _, setting in pairs(ns.CINE_SHOW_SETTING) do settings[setting] = db[setting] end
local function Reset()
	for _, list in ipairs(LISTS) do db[list] = Copy(start[list]) end
	for setting, value in pairs(settings) do db[setting] = value end
	db.stayInCombat = true
end

-- The moments: what the world is, and the facts the picture gives (its own, not the game's).
local MOMENTS = {
	{ "world", { place = "world" }, { world = true, nocombat = true } },
	{ "city", { place = "city" }, { city = true, nocombat = true } },
	{ "instance", { place = "dungeon", group = true }, { instance = true, dungeon = true, group = true, nocombat = true } },
	{ "bg", { place = "pvp", group = true }, { bg = true, group = true, nocombat = true } },
	{ "enemy", { place = "world", enemy = true }, { world = true, enemy = true, nocombat = true } },
	{ "friend", { place = "world", friendly = true }, { world = true, friendly = true, nocombat = true } },
	{ "combat", { place = "world", enemy = true, combat = true }, { world = true, combat = true } },
}
local function Enter(moment)
	W = moment[2]
	now = now + 1000 -- (past the Calm Timer and every kept answer)
	ns.BumpSettings()
end
local function Real(key, moment)
	Enter(moment)
	return ns.RowOnNow(key) and true or false
end
local rows, page = {}, { sections = { "showInUnits" } }
for _, item in ipairs(ns.COMBAT_SHOW) do rows[#rows + 1] = { key = item.key, label = item.label, page = page } end
page.rows = rows

local STATES = {
	fresh = function() end,
	always = function(key) db.cineShow[key] = true end,
	combat = function(key) db.cineShow[key] = false db.combatShow[key] = true end,
	enemyonly = function(key)
		db.cineShow[key] = false
		for _, list in ipairs(S.LISTS) do db[list[1]][key] = list[2] == "enemy" end
	end,
	places = function(key) db.cineShow[key] = false db.cityShow[key], db.bgShow[key] = true, true end,
	nothing = function(key)
		db.cineShow[key] = false
		for _, list in ipairs(S.LISTS) do db[list[1]][key] = false end
	end,
	quiet = function(key) STATES_nothing(key) db.quietShow[key] = true end,
	rule = function(key) db.frameRules[key] = "combat and world or city" end,
	brokenrule = function(key) db.frameRules[key] = "combat and" end,
	follow = function(key) db.rowFollow[key] = key == "player" and "target" or "player" end,
	leaderrule = function(key) local l = ns.ROW_FALLBACK[key] if l then db.frameRules[l] = "city" end end,
}
STATES_nothing = STATES.nothing
local WANT = { always = "always", nothing = "never", quiet = "rule", rule = "rule", follow = "same", enemyonly = "when", places = "when" }
for name, make in pairs(STATES) do
	for _, row in ipairs(rows) do
		Reset()
		if ns.CINE_SHOW_SETTING[row.key] then db[ns.CINE_SHOW_SETTING[row.key]] = name == "always" end
		-- (The two that start with a row to follow or a rule: theirs off, or the state's never read.)
		if name ~= "fresh" and name ~= "follow" and name ~= "leaderrule" then
			db.rowFollow[row.key], db.frameRules[row.key] = false, ""
		end
		make(row.key)
		local kind = S.Read(row)
		local want = WANT[name]
		Check(not want or kind == want, ("%s %s reads %s, not %s"):format(name, row.key, kind, tostring(want)))
		local ok, words = pcall(S.Says, row)
		Check(ok and type(words) == "string" and words ~= "", ("%s %s says %s"):format(name, row.key, tostring(words)))
		for _, moment in ipairs(MOMENTS) do
			local real, ours = Real(row.key, moment), S.Up(row, moment[3])
			Check(real == ours, ("%s %s in %s: the game %s, the line %s"):format(name, row.key, moment[1], tostring(real), tostring(ours)))
		end
		-- (Always and Never are as they say, in every moment.)
		if kind == "always" or kind == "never" then
			for _, moment in ipairs(MOMENTS) do
				Check(Real(row.key, moment) == (kind == "always"), ("%s %s says %s, in %s it isn't"):format(name, row.key, kind, moment[1]))
			end
		end
	end
end

-- Each answer clicked from each state: the row as asked, every other row where it was.
local function Everyone(but)
	local out = {}
	for m, moment in ipairs(MOMENTS) do
		Enter(moment) -- (once for all the rows: the world worked out per row took minutes)
		for _, row in ipairs(rows) do
			if row.key ~= but then out[row.key .. "/" .. m] = ns.RowOnNow(row.key) and true or false end
		end
	end
	return out
end
-- (Which rows go along: those that read "Same as" it, through as many as it takes, and those told to follow it.)
local function GoesAlong(key, changed)
	for _, each in pairs(ns.RAID_STYLE_PARTY) do
		if each == key and db.cineShow[key] == nil then return changed == ns.ROW_FALLBACK[key] end -- (Shared: always the raid's)
	end
	for _ = 1, 9 do
		local reads = { S.Read({ key = key, page = page }) }
		if reads[1] ~= "same" then return false end
		key = reads[2]
		if key == changed then return true end
	end
end
local CLICKS = { always = function(r) S.SetAlways(r) end, never = function(r) S.SetNever(r) end, when = function(r) S.SetWhen(r) end,
	chip = function(r) S.SetWord(r, "city", not S.Ticked(r, "city")) end }
for _, name in ipairs({ "fresh", "always", "combat", "nothing", "rule", "follow", "leaderrule" }) do
	for _, row in ipairs(rows) do
		if row.key == "player" or row.key == "minimap" or row.key == "minimapheader" or row.key == "chat" or row.key == "xp"
			or row.key == "quests" or row.key == "prd" or row.key == "totemtimers" or row.key == "durability" or row.key == "raidplayers" then
			for click, Do in pairs(CLICKS) do
				Reset()
				STATES[name](row.key)
				local along = {}
				for _, other in ipairs(rows) do along[other.key] = GoesAlong(other.key, row.key) end
				local before = Everyone(row.key)
				local kind = S.Read(row)
				if not (click == "chip" and (kind == "rule" or kind == "same")) then
					Do(row)
					local after = S.Read(row)
					if click == "always" or click == "never" then
						Check(after == click, ("%s %s clicked %s reads %s"):format(name, row.key, click, after))
					elseif click == "when" then
						Check(after == "when" or after == "rule" or after == "never", ("%s %s clicked when reads %s"):format(name, row.key, after))
					end
					for where, value in pairs(Everyone(row.key)) do
						local other = where:match("^(.-)/%d+$")
						if along[other] then
							Check(GoesAlong(other, row.key), ("%s %s clicked %s: %s no longer goes with it"):format(name, row.key, click, other))
						else
							Check(before[where] == value, ("%s %s clicked %s moved %s"):format(name, row.key, click, where))
						end
					end
				end
			end
			-- Never, then When...: as it was.
			Reset()
			STATES[name](row.key)
			local kind = S.Read(row)
			if kind == "when" or kind == "rule" then
				local was = {}
				for m, moment in ipairs(MOMENTS) do was[m] = Real(row.key, moment) end
				S.SetNever(row)
				S.SetWhen(row)
				for m, moment in ipairs(MOMENTS) do
					Check(Real(row.key, moment) == was[m], ("%s %s never and back: %s changed"):format(name, row.key, moment[1]))
				end
				Check(next(db.rowWas or {}) == nil, ("%s %s never and back leaves rowWas"):format(name, row.key))
			end
			-- Always, then When...: the ticks or the rule as they were.
			if kind == "when" or kind == "rule" then
				local says = S.Says(row)
				S.SetAlways(row)
				S.SetWhen(row)
				Check(S.Says(row) == says, ("%s %s always and back says %s, was %s"):format(name, row.key, S.Says(row), says))
			end
		end
	end
end

-- Reading writes nothing.
Reset()
local all = Copy(db)
for _, row in ipairs(rows) do S.Read(row) S.Says(row) for _, m in ipairs(MOMENTS) do S.Up(row, m[3]) end end
local same, where = Same(all, db)
Check(same, "reading wrote " .. tostring(where))

-- A section off with another on: Always; its first click puts the section's others on Always.
local two = { sections = { "showInUnits", "showInHighlight" }, rows = {
	{ key = "player", section = "showInUnits" }, { key = "target", section = "showInUnits" }, { key = "selfhighlight", section = "showInHighlight" } } }
for _, row in ipairs(two.rows) do row.page = two end
db.showInUnits = false
Check(S.Read(two.rows[1]) == "always", "a section off reads Always")
S.SetNever(two.rows[1])
Check(db.showInUnits == true and S.Read(two.rows[1]) == "never" and S.Read(two.rows[2]) == "always", "its first click opens the section, the rest on Always")
S.SetPage(two, false)
Check(not S.PageOn(two) and db.showInUnits == false and db.showInHighlight == false, "the page's switch: every section off")
S.SetPage(two, true)

-- The limits, and the folded switch over them.
Reset()
db.personalResources = true -- (off till a profile's picked)
local limit = { key = "prHealthPlayer", kind = "health", fade = true, switch = "personalResources", name = function() return "Health" end }
local power = { key = "prPowerPlayer", kind = "power", switch = "personalResources", name = function() return "Mana" end }
S.Gate("personalResources", limit.key, function() S.LimitOff(limit) end)
S.Gate("personalResources", power.key, function() S.LimitOff(power) end)
local player = { key = "player", label = "Player frame", page = { rows = {} }, limits = { limit, power } }
Check(S.Says(player):find("Health < 95%%") ~= nil and S.Lit(player, "combat"), "the limits said: " .. S.Says(player))
S.SetWord(player, "combat", false)
Check(not S.Lit(player, "combat"), "In combat off clears the limits' too")
Check(S.Limit(limit) == 0.95, "and leaves the share out of fights: " .. S.Limit(limit))
S.SetLimit(limit, "out", 0.5)
Check(S.Limit(limit) == 0.5 and select(3, S.Limit(limit)) == 0.99, "a share touched moves no other")
S.LimitSwitch(limit, false)
Check(S.Limit(limit) == 0, "Health under off")
S.LimitSwitch(limit, true)
Check(S.Limit(limit) == 0.5, "and on again, as it was: " .. S.Limit(limit))
db.personalResources = false
Check(S.Limit(limit) == 0 and not S.Says(player):find("Health"), "the folded switch off: no limit said")
S.LimitSwitch(limit, true)
Check(db.personalResources == true and S.Limit(limit) > 0 and S.Limit(power) == 0, "turned on by one, only that one: " .. S.Limit(power))

-- A row's resources, each its own number (2026-12-26): "Mana under", "Maelstrom over".
do
	local class, main = "SHAMAN", "MAELSTROM"
	local TYPES = { MANA = 0, RAGE = 1, ENERGY = 3, MAELSTROM = 11 }
	local realClass, realType, realMax = UnitClass, UnitPowerType, UnitPowerMax
	UnitClass = function() return class, class end
	UnitPowerType = function() return TYPES[main], main end
	UnitPowerMax = function(_, kind) return (kind == 0 or kind == nil or kind == TYPES[main]) and 100 or 0 end
	local function Has(bar)
		local out = {}
		for _, kind in ipairs(ns.POWER_KINDS) do if ns.HasPower(kind[1], bar) then out[#out + 1] = kind[1] end end
		return table.concat(out, " ")
	end
	for _, case in ipairs({ { "SHAMAN", "MAELSTROM", "MANA MAELSTROM", "MAELSTROM" }, { "SHAMAN", "MANA", "MANA", "MANA" },
		{ "DRUID", "RAGE", "MANA ENERGY RAGE", "MANA ENERGY RAGE" }, { "MAGE", "MANA", "MANA", "MANA" } }) do
		class, main = case[1], case[2]
		Check(Has() == case[3] and Has(true) == case[4], ("%s with %s has %s, its bar %s"):format(class, main, Has(), Has(true)))
	end
	class, main = "SHAMAN", "MAELSTROM"
	Reset()
	db.personalResources, db.prPowerLines, db.prOwn = true, false, nil
	ns.SetKeepUp(function(k, v) db[k] = v end, "prPowerPlayer", 1, 0.99, 0.5)
	local limits = {}
	for i, kind in ipairs(ns.POWER_KINDS) do
		local token = kind[1]
		limits[i] = { key = ns.OwnPowerId("prPowerPlayer", token), base = "prPowerPlayer", res = token, over = ns.EMPTY_AT_REST[token] or false,
			kind = "power", switch = "personalResources", name = function() return token end, need = function() return ns.HasPower(token) end }
		limits[token] = limits[i]
	end
	local row = { key = "player", label = "Player frame", page = { rows = {} }, limits = limits }
	S.GateRow(row)
	local mana, mael, rage = limits.MANA, limits.MAELSTROM, limits.RAGE
	Check(S.OverOf(S.Limit(mael)) == 0 and S.Limit(mana) == 0, "a player from before: over 0%, mana beside it off")
	Check(S.Says(row):find("MAELSTROM > 0%%") and not S.Says(row):find("MANA") and not S.Says(row):find("RAGE"), "said: " .. S.Says(row))
	Check(db.prOwn == nil, "reading wrote none of its own")
	S.SetLimit(mael, "out", S.ToShare(0.6))
	Check(math.abs(S.OverOf(S.Limit(mael)) - 0.6) < 0.001 and select(2, S.Limit(mael)) == 1 and S.OverOf(S.Limit(rage)) == 0, "over 60%, nothing else moved")
	S.LimitSwitch(mana, true)
	Check(S.Limit(mana) == 0.5 and S.Says(row):find("MAELSTROM > 60%%.*%+1"), "mana on beside it: " .. S.Says(row))
	S.LimitSwitch(mael, false)
	Check(S.Limit(mael) == 0 and S.Limit(mana) == 0.5, "one off, the other stays")
	S.LimitSwitch(mael, true)
	Check(math.abs(S.OverOf(S.Limit(mael)) - 0.6) < 0.001, "and on again as it was")
	S.SetWord(row, "combat", false)
	Check(select(2, S.Limit(mael)) == 0 and select(2, S.Limit(mana)) == 0 and select(2, S.Limit(rage)) == 0 and S.Limit(mana) == 0.5, "In combat off: every resource's, the rest stays")
	S.SetNever(row)
	Check(S.Read(row) == "never" and S.Limit(mael) == 0 and S.Limit(mana) == 0, "Never: all off")
	S.SetWhen(row)
	Check(S.Limit(mana) == 0.5 and math.abs(S.OverOf(S.Limit(mael)) - 0.6) < 0.001, "When again: their own numbers back")
	db.personalResources = false
	S.LimitSwitch(mana, true)
	Check(S.Limit(mana) == 0.5 and S.Limit(mael) == 0 and S.Limit(rage) == 0, "the folded switch on by one: only that one")
	for percent = 0, 100 do
		Check(math.abs(S.OverOf(S.ToShare(percent / 100)) - percent / 100) < 0.0011, "over " .. percent .. "% there and back")
	end
	UnitClass, UnitPowerType, UnitPowerMax = realClass, realType, realMax
end

-- An event under a folded switch, chips and switch.
local shows = { "groupRevealYouStart", "groupRevealYouJoin", "groupRevealJoins", "groupRevealLeaves" }
local event = { id = "joins", switch = "handleGroupReveal", shows = shows }
db.handleGroupReveal = true
Check(S.EventOn(event), "group changes on")
S.SetEventShows(event, shows[2], false)
S.SetEvent(event, false)
Check(not S.EventOn(event) and db[shows[1]] == false, "off")
S.SetEvent(event, true)
Check(db[shows[1]] and not db[shows[2]] and db[shows[3]], "on again, as it was")
db.handleGroupReveal = false
Check(not S.EventOn(event), "held off by the folded switch")
S.SetEventShows(event, shows[4], true)
Check(db.handleGroupReveal and db[shows[4]] and not db[shows[1]] and not db[shows[3]], "one chip on: only that one")
for _, path in ipairs(shows) do db[path] = false end
db.rowWas = {}
S.SetEvent(event, true)
Check(db[shows[1]] and db[shows[2]] and db[shows[3]] and db[shows[4]], "on with nothing kept: all of it")
print(("%s: %d checks, %d fail"):format(client, checks, fails))
print(fails == 0 and "ALL PASS" or "FAIL")
os.exit(fails == 0 and 0 or 1)
