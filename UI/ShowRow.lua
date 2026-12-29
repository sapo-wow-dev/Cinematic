-- A line of the Interface pages' one list (2026-12-26, Tools/show-one-page-plan.md): what a frame's saved ticks, rule and
-- limits say about when it shows, and what a click writes. No frames here: UI/ShowKit.lua draws it.
-- An update writes nothing: today's keys are read as they are, and written only by a click. The switches that lost their
-- controls (Show Advanced, the Chat and Gamepad tabs, a page's sections) still gate the game code; a line shows what they
-- do, and one is folded away by the first click that needs it on (S.Need, S.OpenSection).
-- Cost: nothing runs by itself. A line read: about 15 table reads and one small table; a click: its row and its followers.
local _, ns = ...
local L = ns.L
local S = {}
ns.ShowRow = S

-- The lists a row's ticks are in, each with the word a rule has for it, and how to ask it (Frames.lua).
local LISTS = {
	{ "combatShow", "combat", function(key) return ns.IsCombatShowOn(key) end },
	{ "quietShow", "nocombat", function(key) return ns.IsQuietShowOn(key) end },
	{ "camShow", "camera", function(key) return ns.IsCamShowOn(key) end },
	{ "enemyShow", "enemy", function(key) return ns.IsEnemyShowOn(key) end },
	{ "friendlyShow", "friendly", function(key) return ns.IsFriendlyShowOn(key) end },
	{ "worldShow", "world" }, { "cityShow", "city" }, { "instanceShow", "instance" }, { "bgShow", "bg" }, { "groupShow", "group" },
}
for _, list in ipairs(LISTS) do
	local name = list[1]
	list[3] = list[3] or function(key) return ns.IsPlaceShowOn(name, key) end
end
local BY_WORD = {}
for _, list in ipairs(LISTS) do BY_WORD[list[2]] = list end
S.LISTS = LISTS
S.WORD_NAMES = { combat = L["In combat"], nocombat = L["Out of combat"], camera = L["In a camera mode"],
	enemy = L["Enemy targeted"], friendly = L["Friend targeted"], world = L["Open world"], city = L["Cities"],
	instance = L["Instances"], bg = L["BGs & arenas"], group = L["Grouped"], pvpfight = L["In PvP combat"], flagged = L["PvP"] }
-- (Read as the file loads, in English: again once the language is known. Every page's own tables of words do the same.)
ns.OnLanguage(function() S.DOT = " " .. ns.DOT .. " " end) -- (Russian has its own: Locales.lua)
ns.OnLanguage(function() for word, name in pairs(S.WORD_NAMES) do S.WORD_NAMES[word] = L[name] end end)
-- The chips every frame's When has. (A line may have its own: row.combat.)
S.COMBAT_WORDS = { "combat", "enemy", "friendly" }
S.PLACE_WORDS = { "world", "city", "instance", "bg", "group" }

local function DB() return ns.GetDB() end
local known = {} -- (a page's rows, by their keys)

-- What was set before something was turned off, for turning it on again: db.rowWas, id -> { path = value }. A path:
-- a setting's name, or "list|key" for one entry of a list. Only the pages read it.
local function Split(path) return path:match("^(%w+)|(.+)$") end
local function Get(path)
	local db, list, key = DB(), Split(path)
	if not list then return db[path] end
	if type(db[list]) == "table" then return db[list][key] end
end
local function Set(path, value)
	local db, list, key = DB(), Split(path)
	if not list then db[path] = value return end
	if type(db[list]) ~= "table" then
		if value == nil then return end
		db[list] = {}
	end
	db[list][key] = value
end
S.Get, S.Set = Get, Set
function S.Stash(id, paths)
	local db, was = DB(), {}
	for _, path in ipairs(paths) do was[path] = Get(path) end
	db.rowWas = db.rowWas or {}
	db.rowWas[id] = was
end
-- Puts them back; false when nothing was kept. (An entry of a list there wasn't: none again. A setting: left.)
function S.Unstash(id, paths)
	local all = DB().rowWas
	local was = type(all) == "table" and all[id]
	if type(was) ~= "table" then return false end
	for _, path in ipairs(paths) do
		if was[path] ~= nil or Split(path) then Set(path, was[path]) end
	end
	all[id] = nil
	return true
end

-- A row's ticks, by word: in the lists above, or settings of their own (a nameplate's or name's: row.ticks = { word ->
-- setting }; one with those has its own Always too, and follows no other row).
local TICK_WORDS = { "combat", "pvpfight", "enemy", "friendly", "world", "city", "flagged", "bg", "group", "instance" }
local function EachTick(row, fn)
	if row.ticks then
		for _, word in ipairs(TICK_WORDS) do
			if row.ticks[word] then fn(word, row.ticks[word]) end
		end
		return
	end
	for _, list in ipairs(LISTS) do fn(list[2], list[1] .. "|" .. row.key) end
end

-- The switches with no control any more ----------------------------------------------------
-- What each gates, by the line that says it: S.Gate(switch, id, off). off(): that line's own settings written off.
local gates = {}
function S.Gate(switch, id, off)
	local list = gates[switch]
	if not list then
		list = {}
		gates[switch] = list
	end
	for _, each in ipairs(list) do
		if each.id == id then each.off = off return end
	end
	list[#list + 1] = { id = id, off = off }
end
function S.GatesOf(switch) return gates[switch] or {} end
-- switch: a key, or a list of them (a tab inside Show Advanced: both).
local function Each(switch, fn)
	if type(switch) == "table" then
		for _, key in ipairs(switch) do fn(key) end
	elseif switch then
		fn(switch)
	end
end
function S.Held(switch)
	local db, held = DB(), false
	Each(switch, function(key) if db[key] == false then held = true end end)
	return held
end
-- The line's click needs its switch on: on, and everything else under it off, so only this one comes on.
function S.Need(switch, id)
	local db = DB()
	Each(switch, function(key)
		if db[key] ~= false then return end
		for _, each in ipairs(gates[key] or {}) do
			if each.id ~= id then each.off() end
		end
		db[key] = true
	end)
end

-- A row's limits and what else brings it up, an event: under their switches.
function S.GateRow(row)
	for _, limit in ipairs(row.limits or {}) do
		-- (A row's resources: one gate, all of them off, then the clicked one on.)
		Each(limit.switch, function(key) S.Gate(key, limit.base or limit.key, function() S.LimitOff(limit) end) end)
	end
	if row.fold then Each(row.fold, function(key) S.Gate(key, row.key, function() S.Off(row) end) end) end
	for _, also in ipairs(row.also or {}) do
		if also.off then Each(also.switch, function(key) S.Gate(key, also.id, also.off) end) end
	end
end
function S.GateEvent(event)
	Each(event.switch, function(key) S.Gate(key, event.id, function() S.EventOff(event) end) end)
end

-- A page's sections (Frames.lua's ns.SHOW_IN_SWITCH) --------------------------------------------
-- page: { sections = { "showInUnits", ... }, rows = every row of theirs }.
function S.PageOn(page)
	local db = DB()
	if not (page and page.sections) then return true end
	for _, key in ipairs(page.sections) do
		local unsaid = ns.switchUnsaid and ns.switchUnsaid[key] -- (on in the settings, never said yes to: Options.lua's KeyGet)
		if db[key] ~= false and not (unsaid and unsaid()) then return true end
	end
	return false
end
-- Off: the ones that were on are kept (db.groupKept[page.name]), and on brings just those back; none kept, all of them.
-- flipped: the one a switch has changed already.
function S.SetPage(page, on, flipped)
	local db = DB()
	local all = page.name and db.groupKept
	local kept = {}
	if on then kept = all and all[page.name] end
	for _, key in ipairs(page.sections or {}) do
		if not on and (key == flipped or db[key] ~= false) then kept[key] = true end
		db[key] = on and (not kept or kept[key]) and true or false
	end
	if not page.name then return end
	db.groupKept = all or {}
	db.groupKept[page.name] = not on and kept or nil
end
-- Its section off while another of the page's is on: CineMode leaves its frames alone, so they always show.
local function SectionOff(row)
	return row.section ~= nil and DB()[row.section] == false and S.PageOn(row.page)
end
S.SectionOff = SectionOff

-- Reading a line -------------------------------------------------------------------------
local function OwnRule(key)
	local rules = DB().frameRules
	local text = type(rules) == "table" and rules[key]
	return type(text) == "string" and text:find("%S") and text or nil
end
local function AlwaysOn(row)
	if row.always then return row.always.get() and true or false end
	return ns.IsCineShowOn(row.key) and true or false
end
local function HasOwn(row)
	local db, key = DB(), row.key
	if row.always or ns.CINE_SHOW_SETTING[key] or db.cineShow[key] ~= nil then return true end
	for _, list in ipairs(LISTS) do
		if type(db[list[1]]) == "table" and db[list[1]][key] ~= nil then return true end
	end
	return false
end
-- The row this one takes its ticks from while it has none of its own (ns.ROW_FALLBACK), or nil.
local function Fallback(row)
	local leader = ns.ROW_FALLBACK[row.key]
	if not leader or HasOwn(row) or OwnRule(row.key) then return nil end
	-- (A leader with a rule gives its ticks, not its rule: not the same as it.)
	if ns.RuleTest(leader) then return nil end
	return leader
end
function S.Ticked(row, word)
	if row.ticks then return row.ticks[word] ~= nil and DB()[row.ticks[word]] and true or false end
	return BY_WORD[word] ~= nil and BY_WORD[word][3](row.key) and true or false
end

-- A health or power limit's three shares and where it's fully shown (UI/PersonalResources.lua's columns). limit.res: one
-- resource's own (limit.key), of a row's (limit.base); limit.need: only while you have it.
-- A share for the page: a resource that rests empty (limit.over) is over 1 less it. ToShare: back again; over 100%: off.
function S.OverOf(share) return share <= 0 and 1 or share >= ns.PR_NOT_FULL - 1e-6 and 0 or 1 - share end
function S.ToShare(over) return over >= 1 and 0 or over <= 0.001 and ns.PR_NOT_FULL or math.min(1 - over, ns.PR_NOT_FULL - 0.001) end
-- The slider out of fights: its 100% is "not full", never Always (the row's own Always is for that). A 1 saved from
-- before stays, and reads Always (B247).
function S.OutToSlider(share) return share >= ns.PR_NOT_FULL - 1e-6 and 1 or share end
function S.SliderToOut(value) return math.min(value, ns.PR_NOT_FULL) end
local function Yours(limit) return not limit.need or limit.need() end
function S.Limit(limit)
	local db, key = DB(), limit.key
	if S.Held(limit.switch) then return 0, 0, 0, 0 end
	if limit.res then
		return ns.PowerLineShare(db, limit.base, limit.res, 3), ns.PowerLineShare(db, limit.base, limit.res, 1),
			ns.PowerLineShare(db, limit.base, limit.res, 2), 0
	end
	return ns.PrColumnShare(db, key, 3), ns.PrColumnShare(db, key, 1), ns.PrColumnShare(db, key, 2),
		tonumber(limit.fade and db[key .. "Fade"]) or 0
end
local function LimitOn(limit)
	local out, fight, after = S.Limit(limit)
	return out > 0 or fight > 0 or after > 0
end
local function AnyLimit(row)
	for _, limit in ipairs(row.limits or {}) do
		if Yours(limit) and LimitOn(limit) then return true end
	end
	return false
end
-- Lit: the tick, or a limit that's Always in fights.
function S.Lit(row, word)
	if S.Ticked(row, word) then return true end
	if word ~= "combat" then return false end
	for _, limit in ipairs(row.limits or {}) do
		local _, fight = S.Limit(limit)
		if fight >= 1 and Yours(limit) then return true end
	end
	return false
end
-- What else brings it up, said after its words (row.also: { says = function() a text or nil end, off = fn, switch }).
local function Extras(row, out)
	-- (Several resources: the one you use now, and how many more. All of them ran over the line's name.)
	local said, more, at = nil, 0, nil
	for _, limit in ipairs(row.limits or {}) do
		local share = Yours(limit) and S.Limit(limit) or 0
		if share > 0 then
			local main = limit.res and limit.res == ns.MainPower()
			if limit.res and said and not main then
				more = more + 1
			else
				local text = share >= 1 and L["Always"]
					or (limit.over and "%s > %d%%" or "%s < %d%%"):format(limit.name(),
						math.floor((limit.over and S.OverOf(share) or S.OutToSlider(share)) * 100 + 0.5))
				if limit.res and said then more = more + 1 else at = #out + 1 end
				out[at] = text
				if limit.res then said = true end
			end
		end
	end
	if more > 0 then out[#out + 1] = "+" .. more end
	for _, also in ipairs(row.also or {}) do
		local text = not S.Held(also.switch) and also.says()
		if type(text) == "table" then
			for _, each in ipairs(text) do out[#out + 1] = each end
		elseif text then
			out[#out + 1] = text
		end
	end
	return out
end

-- How it reads: kind ("always", "same", "rule", "when", "never"), and the row it goes by or its rule.
-- third: true when the rule is its ticks', ones no chip has.
function S.Read(row)
	local key = row.key
	if S.Held(row.fold) then return "never" end
	if SectionOff(row) then return "always" end
	if row.off and row.off() then return "never" end
	local by = row.heldBy and row.heldBy()
	if by then return "same", by end
	local leader = not row.alone and ns.RowLeader(key)
	if leader then return "same", leader end
	local rule = OwnRule(key)
	if rule and ns.CompileRule(rule) then return "rule", rule end
	if AlwaysOn(row) then return "always" end
	leader = not row.alone and Fallback(row)
	if leader and not AnyLimit(row) and #Extras(row, {}) == 0 then return "same", leader end
	local any = false
	for _, word in ipairs(row.ticks and TICK_WORDS or {}) do any = any or S.Ticked(row, word) end
	for _, list in ipairs(row.ticks and {} or LISTS) do
		if list[3](key) then
			any = true
			if (list[2] == "nocombat" or list[2] == "camera") and not (row.words and row.words[list[2]]) then
				return "rule", ns.RowTicksRule(key), true
			end
		end
	end
	if any or AnyLimit(row) or #Extras(row, {}) > 0 then return "when" end
	return "never"
end

-- The words of its ticks, as the closed line says them.
local function Words(row, out)
	if S.Lit(row, "combat") then out[#out + 1] = L["In combat"] end
	if S.Ticked(row, "pvpfight") then out[#out + 1] = L["In PvP combat"] end
	if S.Ticked(row, "nocombat") then out[#out + 1] = L["Out of combat"] end
	if S.Ticked(row, "camera") then out[#out + 1] = L["In a camera mode"] end
	local enemy, friend = S.Ticked(row, "enemy"), S.Ticked(row, "friendly")
	if enemy and friend then
		out[#out + 1] = L["Any target"]
	elseif enemy or friend then
		out[#out + 1] = S.WORD_NAMES[enemy and "enemy" or "friendly"]
	end
	local places, all = {}, row.places or S.PLACE_WORDS
	for _, word in ipairs(all) do
		if S.Ticked(row, word) then places[#places + 1] = S.WORD_NAMES[word] end
	end
	if #places == #all then places = { L["Everywhere"] } end
	for _, each in ipairs(places) do out[#out + 1] = each end
	return out
end
S.DOT = " " .. ns.DOT .. " "
-- A row's name, for "Same as": the page's own, else the table's.
function S.Name(key, page)
	for _, row in ipairs(page and page.rows or {}) do
		if row.key == key then return row.label end
	end
	for _, item in ipairs(ns.COMBAT_SHOW) do
		if item.key == key then return item.label end
	end
	return key
end
function S.Says(row)
	local kind, what = S.Read(row)
	local out = {}
	if row.lead then
		local lead = row.lead()
		if lead then out[1] = lead end
	end
	if kind == "always" then
		out[#out + 1] = L["Always"]
		return table.concat(out, S.DOT), kind
	elseif kind == "never" then
		out[#out + 1] = L["Never"]
		return table.concat(out, S.DOT), kind
	elseif kind == "same" then
		out[#out + 1] = L["Same as %s"]:format(S.Name(what, row.page))
	elseif kind == "rule" then
		out[#out + 1] = ns.ColoredRule(what)
	else
		Words(row, out)
	end
	Extras(row, out)
	return table.concat(out, S.DOT), kind
end

-- Whether it would be up with these facts: the game code's own rule or ticks, never a second set of them.
-- (A nameplate's or name's ticks, in Effects.lua's order: Always and Grouped anywhere, a fight, your target, the place.)
local function TicksUp(row, facts)
	if AlwaysOn(row) or facts.group and S.Ticked(row, "group") then return true end
	if facts.combat then return S.Ticked(row, "combat") or facts.flagged and S.Ticked(row, "pvpfight") or false end
	if facts.enemy and S.Ticked(row, "enemy") or facts.friendly and S.Ticked(row, "friendly") then return true end
	return S.Ticked(row, facts.bg and "bg" or facts.instance and "instance" or facts.flagged and "flagged"
		or facts.city and "city" or "world")
end
function S.Up(row, facts)
	if S.Held(row.fold) then return false end
	if row.ticks then
		if row.heldOff and row.heldOff() or row.under and not S.Up(row.under, facts) then return false end
		if row.inside and facts.instance then return row.inside(facts) end
		local test = ns.RuleTest(row.key)
		if test then return test(facts) and true or false end
		return TicksUp(row, facts)
	end
	if SectionOff(row) or not S.PageOn(row.page) then return true end
	if row.off and row.off() then return false end
	local by = row.heldBy and row.heldBy()
	if by and known[by] then return S.Up(known[by], facts) end
	if facts.combat and not row.anyFight and not ns.StaysInCombat(DB()) then return true end -- (CineMode is off in fights)
	local test = ns.RuleTest(row.key)
	if test then
		if test(facts) then return true end
	else
		-- (Its ticks in the game code's own order, ns.RowOnNow: a fight counts before a target. showrowmatrix.lua holds
		-- the two together.)
		if AlwaysOn(row) then return true end
		for _, word in ipairs(S.PLACE_WORDS) do
			if facts[word] and S.Ticked(row, word) then return true end
		end
		if facts.camera and S.Ticked(row, "camera") then return true end
		if facts.combat then
			if S.Ticked(row, "combat") then return true end
		elseif S.Ticked(row, "nocombat") or facts.enemy and S.Ticked(row, "enemy")
			or facts.friendly and S.Ticked(row, "friendly") then
			return true
		end
	end
	for _, limit in ipairs(row.limits or {}) do
		local out, fight = S.Limit(limit)
		if facts.combat and fight >= 1 then return true end
		if facts.low and limit.kind == "health" and out > 0.3 then return true end
		-- (The picture's own moment: this resource at S.RES_AT.)
		if facts.res and facts.res == (limit.res or limit.token) and out > 0 then
			if limit.over and S.OverOf(out) < S.RES_AT or not limit.over and S.RES_AT < out then return true end
		end
	end
	return false
end

-- Writing a line ------------------------------------------------------------------------
local function ClearRule(key)
	local db = DB()
	if type(db.frameRules) ~= "table" then return end
	-- (One with a rule to start with: "" is none, nil is that one again.)
	db.frameRules[key] = ns.RULE_DEFAULTS[key] and "" or nil
end
S.ClearRule = ClearRule
-- The raid-style party frames' rows go by the raid's on purpose (Settings: Shared).
local raidStyle
local function RaidStyle(key)
	if not raidStyle then
		raidStyle = {}
		for _, each in pairs(ns.RAID_STYLE_PARTY or {}) do raidStyle[each] = true end
	end
	return raidStyle[key]
end
-- Before a row changes: the rows that take its ticks. One that reads "Same as" it goes on following, written now; one that
-- reads anything else keeps the ticks it has.
function S.Known(row) known[row.key] = row end -- (a page's row, with its limits: a follower is read by it)
local function KeepFollowers(key, turns)
	turns = turns or 0
	if turns > 8 then return end
	local db = DB()
	for follower, leader in pairs(ns.ROW_FALLBACK) do
		if leader == key and not RaidStyle(follower) and ns.RowLeader(follower) == nil then
			-- (As its own line reads: a pet frame with a health limit, or Always as the player's is, doesn't say "Same as".)
			if S.Read(known[follower] or { key = follower }) == "same" then
				KeepFollowers(follower, turns + 1)
				db.rowFollow[follower] = key
			else
				if db.cineShow[follower] == nil and not ns.CINE_SHOW_SETTING[follower] then
					db.cineShow[follower] = ns.IsCineShowOn(follower) and true or false
				end
				for _, list in ipairs(LISTS) do
					if db[list[1]][follower] == nil then db[list[1]][follower] = list[3](follower) and true or false end
				end
			end
		end
	end
end
S.KeepFollowers = KeepFollowers
local function SetAlwaysTick(row, value)
	if row.always then return row.always.set(value) end
	local setting = ns.CINE_SHOW_SETTING[row.key]
	if setting then DB()[setting] = value else DB().cineShow[row.key] = value end
end
-- Its ticks as they are now, written as its own.
local function OwnTicks(row)
	local db, key = DB(), row.key
	local now = {}
	for i, list in ipairs(LISTS) do now[i] = list[3](key) and true or false end
	for i, list in ipairs(LISTS) do db[list[1]][key] = now[i] end
end
local Paths
function Paths(row)
	local out = { "frameRules|" .. row.key }
	EachTick(row, function(_, path) out[#out + 1] = path end)
	if row.ticks then out[#out + 1] = row.setting end
	for _, limit in ipairs(row.limits or {}) do
		for _, path in ipairs(S.LimitPaths(limit)) do out[#out + 1] = path end
	end
	for _, also in ipairs(row.also or {}) do
		for _, path in ipairs(also.paths or {}) do out[#out + 1] = path end
	end
	return out
end
-- Its section off, with another of the page's on: on, its other frames put on Always, as they were.
function S.OpenSection(row)
	if not SectionOff(row) then return end
	DB()[row.section] = true
	for _, other in ipairs(row.page.all or row.page.rows) do -- (all: the lines under More too)
		if other.section == row.section and other.key ~= row.key then S.SetAlways(other) end
	end
end
local function Begin(row)
	S.OpenSection(row)
	S.Need(row.fold, row.key)
	if not row.alone then KeepFollowers(row.key) end
end
local function Changed(row)
	if row.apply then row.apply() end
	if ns.BumpSettings then ns.BumpSettings() end
end
S.Changed = Changed

function S.SetAlways(row)
	Begin(row)
	local key = row.key
	if not row.alone and ns.RowLeader(key) then ns.SetRowLeader(key, nil) end
	-- (Asked after: a row that followed one to start with takes that one's rule along as it stops.)
	if OwnRule(key) then
		S.Stash(key .. "/rule", { "frameRules|" .. key })
		ClearRule(key)
	end
	SetAlwaysTick(row, true)
	Changed(row)
end
function S.SetSame(row, leader)
	Begin(row)
	ns.SetRowLeader(row.key, leader)
	Changed(row)
end
function S.SetWhen(row)
	local kind = S.Read(row)
	Begin(row)
	local key = row.key
	if kind == "same" then
		-- (Its own from here, as it was following; a rule of its own from before comes back.)
		if not OwnRule(key) then OwnTicks(row) end
		if not row.alone and ns.RowLeader(key) then ns.SetRowLeader(key, nil) end
	elseif kind == "never" then
		if S.Unstash(key, Paths(row)) and not row.alone and Fallback(row) then OwnTicks(row) end
	elseif kind == "always" then
		S.Unstash(key .. "/rule", { "frameRules|" .. key })
	end
	SetAlwaysTick(row, false)
	Changed(row)
end
-- Its own ticks and rule off, kept for When...: what a folded switch leaves of a line when another needs it on.
function S.Off(row)
	S.Stash(row.key, Paths(row))
	ClearRule(row.key)
	SetAlwaysTick(row, false)
	EachTick(row, function(_, path) Set(path, false) end)
end
S.Paths = Paths
function S.SetNever(row)
	if S.Held(row.fold) then return end
	local paths = Paths(row)
	Begin(row)
	local key = row.key
	if S.Read(row) ~= "never" then S.Stash(key, paths) end
	if not row.alone and ns.RowLeader(key) then ns.SetRowLeader(key, nil) end
	ClearRule(key)
	SetAlwaysTick(row, false)
	EachTick(row, function(_, path) Set(path, false) end)
	for _, limit in ipairs(row.limits or {}) do
		if LimitOn(limit) then S.LimitOff(limit) end
	end
	for _, also in ipairs(row.also or {}) do
		if not S.Held(also.switch) and also.off then also.off() end
	end
	Changed(row)
end
-- Its ticks all at once (a rule that's only plain words: UI/RuleEditor.lua). ticked: word -> true, nil: left as they are.
function S.SetTicks(row, always, ticked)
	Begin(row)
	if not row.alone and ns.RowLeader(row.key) then ns.SetRowLeader(row.key, nil) end
	SetAlwaysTick(row, always and true or false)
	if ticked then
		EachTick(row, function(word, path) Set(path, ticked[word] and true or false) end)
	end
	Changed(row)
end
-- One row's answer over another's: its Always, ticks and rule. (A frame no longer the same as another: what was shown stays.)
function S.CopyRow(from, to)
	local db = DB()
	SetAlwaysTick(to, AlwaysOn(from))
	EachTick(to, function(word, path) Set(path, S.Ticked(from, word)) end)
	db.frameRules[to.key] = OwnRule(from.key)
	if not to.alone and ns.RowLeader(to.key) then ns.SetRowLeader(to.key, nil) end
end
-- A chip of its When.
function S.SetWord(row, word, on)
	Begin(row)
	if Fallback(row) then
		OwnTicks(row)
		SetAlwaysTick(row, false)
	end
	Set(row.ticks and row.ticks[word] or BY_WORD[word][1] .. "|" .. row.key, on and true or false)
	if word == "combat" and not on then
		for _, limit in ipairs(row.limits or {}) do
			local _, fight = S.Limit(limit)
			if limit.base then
				if fight > 0 then ns.PowerRowFightOff(DB(), limit.base) end
			elseif fight > 0 then
				S.SetLimit(limit, "fight", 0)
			end
		end
	end
	Changed(row)
end
-- Its rule taken off: the choices, as they were. (Ticks no chip has go with it.)
function S.RemoveRule(row)
	Begin(row)
	local db, key = DB(), row.key
	if OwnRule(key) then
		ClearRule(key)
	elseif not row.ticks then
		db.quietShow[key], db.camShow[key] = false, false
	end
	Changed(row)
end

-- The limits. A touched share is its own from then on, the ones by it staying where they are.
local SUFFIX = { fight = 1, after = 2, out = 3 }
S.RES_AT = 0.35 -- (what the picture's resource is at in its own moment)
function S.LimitPaths(limit)
	local key = limit.base or limit.key
	local out = { key, key .. "Calm", key .. "Always", key .. "LinkCalm", key .. "LinkAlways" }
	if limit.fade then out[6] = key .. "Fade" end
	for _, kind in ipairs(limit.base and ns.POWER_KINDS or {}) do out[#out + 1] = "prOwn|" .. ns.OwnPowerId(key, kind[1]) end
	return out
end
local function Unlink(limit)
	local db, key = DB(), limit.key
	local fight, after, out = ns.PrColumnShare(db, key, 1), ns.PrColumnShare(db, key, 2), ns.PrColumnShare(db, key, 3)
	db[key], db[key .. "Calm"], db[key .. "Always"] = fight, after, out
	db[key .. "LinkCalm"], db[key .. "LinkAlways"] = false, false
end
function S.SetLimit(limit, which, share)
	S.Need(limit.switch, limit.key)
	local db, key = DB(), limit.key
	if limit.res then
		ns.SetPowerLine(db, limit.base, limit.res, SUFFIX[which], share)
	elseif which == "full" then
		db[key .. "Fade"] = share
	else
		Unlink(limit)
		db[key .. ns.PR_COLUMN_SUFFIX[SUFFIX[which]]] = share
	end
	if ns.BumpSettings then ns.BumpSettings() end
end
function S.LimitOff(limit)
	local db, key = DB(), limit.key
	S.Stash("limit:" .. key, S.LimitPaths(limit))
	if limit.base then return ns.PowerRowOff(db, limit.base) end -- (every resource's: another character's too)
	db[key], db[key .. "Calm"], db[key .. "Always"] = 0, 0, 0
	db[key .. "LinkCalm"], db[key .. "LinkAlways"] = false, false
end
-- Its slider's switch (Health under): only the share out of fights, back at the last it had.
function S.LimitSwitch(limit, on)
	local id = "limit:" .. limit.key .. "/out"
	local out = S.Limit(limit)
	if not on then
		DB().rowWas = DB().rowWas or {}
		DB().rowWas[id] = { share = out }
		S.SetLimit(limit, "out", 0)
		return
	end
	local was = DB().rowWas and DB().rowWas[id]
	local share = type(was) == "table" and tonumber(was.share) or 0
	if share <= 0 then share = limit.kind == "health" and 0.95 or limit.over and ns.PR_NOT_FULL or 0.5 end
	S.SetLimit(limit, "out", share)
	if DB().rowWas then DB().rowWas[id] = nil end
end

-- An event's line (New buff, Reveal, Group changes...) --------------------------------------------
-- event: { id, switch (nil: none), flag (its own setting, or nil), shows = { paths of what it shows for }, reads = fn
-- (one path's answer, when it isn't its value), writes = fn(path, value), all = { paths turned on when none was } }.
local function Shows(event, path)
	if event.reads then return event.reads(path) end
	return Get(path) and true or false
end
function S.EventShows(event, path) return not S.Held(event.switch) and Shows(event, path) end
function S.EventOn(event)
	if S.Held(event.switch) then return false end
	if event.flag then return Get(event.flag) and true or false end
	for _, path in ipairs(event.shows) do
		if Shows(event, path) then return true end
	end
	return false
end
local function Write(event, path, value)
	if event.writes then event.writes(path, value) else Set(path, value) end
end
function S.EventOff(event)
	if event.flag then Set(event.flag, false) return end
	S.Stash("event:" .. event.id, event.stash or event.shows)
	for _, path in ipairs(event.shows) do Write(event, path, false) end
end
function S.SetEvent(event, on)
	if S.EventOn(event) == on then return end
	if not on then
		S.EventOff(event)
	else
		-- (Held by a folded switch: its settings are still there, so they come back as they were.)
		S.Need(event.switch, event.id)
		if event.flag then
			Set(event.flag, true)
		elseif not S.EventOn(event) then
			S.Unstash("event:" .. event.id, event.stash or event.shows)
			if not S.EventOn(event) then
				for _, path in ipairs(event.all or event.shows) do Write(event, path, true) end
			end
		end
	end
	if event.apply then event.apply() end
	if ns.BumpSettings then ns.BumpSettings() end
end
-- One of its chips. (Its switch held off: only this one comes on.)
function S.SetEventShows(event, path, on)
	if S.Held(event.switch) then
		S.Need(event.switch, event.id)
		for _, each in ipairs(event.shows) do Write(event, each, false) end
	end
	Write(event, path, on)
	if event.flag and on then Set(event.flag, true) end
	if event.apply then event.apply() end
	if ns.BumpSettings then ns.BumpSettings() end
end
