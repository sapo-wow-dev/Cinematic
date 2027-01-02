-- Cinematic: Range Vision's distances and its page's spell (Tools/range-vision-menu-plan.md): a set range for an attack
-- (the page's Range slider), how far your target is as a bracket ("20-30 yd"), and Auto by your talents. Used by
-- Visions/RangeHint.lua (the answers) and Visions/RangeMarks.lua (the words).
-- The game answers for an item you don't own: is your target within its reach. Ours, found by our own probe on both games
-- (/cine debug rangeitems, 2026-12-25, Tools/tests/range-items.md): three a distance, the next asked when one is silent.
-- Plain in fights. An item's data loads the first time it's asked for; till then it answers nothing.
-- Cost: nothing till a row has a set range or shows Distance. Then 0.0034 ms a question, each distance asked once a
-- check whichever rows use it; the bracket halves the list, 4 questions at most.
local _, ns = ...
ns.Module("visions", function()
local DEFAULTS = ns.DEFAULTS
DEFAULTS.rangeSpellYards = "" -- "spell id:yards", joined by commas

local Y = {}
ns.RangeYards = Y

local ITEMS = ns.isRetail and {
	[5] = { 8149, 15826, 17117 }, [8] = { 33278, 34368, 35943 }, [10] = { 9606, 9618, 9619 }, [15] = { 30651, 30652, 30653 },
	[20] = { 1191, 4388, 13892 }, [25] = { 13289, 24268, 31463 }, [30] = { 835, 1399, 1434 }, [35] = { 18904, 24269, 24501 },
	[40] = { 4945, 33581, 34255 }, [45] = { 28369, 32698, 34691 },
} or {
	[5] = { 8149, 15826, 17117 }, [10] = { 9606, 9618, 9619 }, [15] = { 4559 }, [20] = { 1191, 4388, 13892 }, [25] = { 13289 },
	[30] = { 835, 1434, 1704 }, [35] = { 1399, 1402, 18904 }, [40] = { 4945 },
}
local STOPS = {}
for yards in pairs(ITEMS) do STOPS[#STOPS + 1] = yards end
table.sort(STOPS)
Y.STOPS, Y.ITEMS = STOPS, ITEMS

local ask = C_Item and C_Item.IsItemInRange or IsItemInRange
-- Whether the game can say a distance at all (a client without the call: no Range slider, no Distance by items).
function Y.Can() return ask ~= nil end

local function Plain(value) return not (issecretvalue and issecretvalue(value)) end

-- Each item's data asked for once, when a row first needs its distance.
local loaded = {}
local function Load(yards)
	if loaded[yards] then return end
	loaded[yards] = true
	local load = C_Item and C_Item.RequestLoadItemDataByID
	for _, id in ipairs(load and ITEMS[yards] or {}) do pcall(load, id) end
end

-- Whether your target is within that many yards: true, false, or nil (nothing known yet). An empty answer keeps the last
-- one about this target. (kept: [yards] = the last answer; at: [yards] = the check it was asked in.)
local kept, at, serial = {}, {}, 0
local checkedAt
function Y.NextCheck(now) -- (twice in one moment is one check: the answers are shared)
	if now and now == checkedAt then return end
	checkedAt, serial = now, serial + 1
end
function Y.NewTarget() wipe(kept) wipe(at) end
Y.asks = 0 -- (the speed bench: how many questions the game was asked)
function Y.Within(yards)
	local items = ITEMS[yards]
	if not (items and ask) then return nil end
	if at[yards] == serial then return kept[yards] end
	at[yards] = serial
	Load(yards)
	for i = 1, #items do
		Y.asks = Y.asks + 1
		local ok, within = pcall(ask, items[i], "target")
		if ok and Plain(within) and within ~= nil then
			kept[yards] = within == true or within == 1
			break
		end
	end
	return kept[yards]
end

-- The two distances your target is between: near (nil: under the shortest), far (nil: over the longest). Nothing known: nil,
-- nil, false. (Halves: the middle one asked, then the half it's in.)
function Y.Bracket()
	local low, high = 1, #STOPS + 1 -- (the first distance it's within: between these)
	while low < high do
		local mid = math.floor((low + high) / 2)
		local within = Y.Within(STOPS[mid])
		if within == nil then return nil, nil, false end
		if within then high = mid else low = mid + 1 end
	end
	return STOPS[low - 1], STOPS[low], true
end
-- As words: "20–30 yd", "< 5 yd", "> 40 yd"; nil: nothing known. (Each made once. Signs, not words, 2026-12-28: "moins de 5 m"
-- was wider than most nameplates' room.)
-- how: "over", only what it's past ("> 20 yd"), or "bare", that without its unit ("> 20"): a place's Distance text (the user,
-- 2026-12-30). Past 8, which only Retail can ask, says 5: the same steps on both games.
local words, wordsOver, wordsBare = {}, {}, {}
function Y.Words(near, far, known, how)
	if not known or not (near or far) then return nil end
	local over, bare = how == "over", how == "bare"
	if over or bare then
		if near == 8 then near = 5 end
		if near then far = nil end
	end
	local key = (near or 0) * 1000 + (far or 0)
	local made = over and wordsOver or bare and wordsBare or words
	local text = made[key]
	if not text then
		local L = ns.L
		text = bare and (near and "> " .. near or "< " .. far) or not near and "< " .. L["%d yd"]:format(far) or not far and "> " .. L["%d yd"]:format(near) or L["%d–%d yd"]:format(near, far)
		made[key] = text
	end
	return text
end

-- Set ranges -----------------------------------------------------------------------------------------------------------
-- Read from the setting once each time it changes.
local setText, setOf = nil, {}
local function Read()
	local db = ns.db
	local text = db and db.rangeSpellYards
	if type(text) ~= "string" then text = "" end
	if text == setText then return setOf end
	setText = text
	wipe(setOf)
	for id, yards in text:gmatch("(%d+):(%d+)") do
		yards = tonumber(yards)
		if ITEMS[yards] then setOf[tonumber(id)] = yards end
	end
	return setOf
end
-- The range set for an attack, or nil: the game's own.
-- (A plain distance, picked in place of an attack: its yards below 0, -20 is 20 yd. One this game can't check: the nearest.)
function Y.Of(spell)
	if not (spell and ask) then return nil end
	if spell < 0 then return ITEMS[-spell] and -spell or Y.Nearest(-spell) end
	return Read()[spell]
end
function Y.Set(spell, yards)
	if not spell then return end
	local list = {}
	for id, now in pairs(Read()) do if id ~= spell then list[#list + 1] = id .. ":" .. now end end
	if yards and ITEMS[yards] then list[#list + 1] = spell .. ":" .. yards end
	table.sort(list)
	local db = ns.GetDB and ns.GetDB() or ns.db
	db.rangeSpellYards = table.concat(list, ",")
end
-- The stops an attack can be put on: the distances above and its own range among them (33 yd by a talent: B231, it could
-- only be left). (Each own range's list made once.)
local stopsWith = {}
function Y.StopsFor(spell)
	local own = spell and ns.RangeSpellReach(spell)
	if not own or ITEMS[own] then return STOPS end
	local list = stopsWith[own]
	if not list then
		list = { own }
		for _, stop in ipairs(STOPS) do list[#list + 1] = stop end
		table.sort(list)
		stopsWith[own] = list
	end
	return list
end
-- Of those, the one nearest a number of yards.
function Y.Nearest(yards, spell)
	local stops = Y.StopsFor(spell)
	local best = stops[1]
	for _, stop in ipairs(stops) do
		if math.abs(stop - yards) < math.abs(best - yards) then best = stop end
	end
	return best
end

-- Auto by your talents ---------------------------------------------------------------------------------------------------
-- Each tree's main attacks, the first on your bars wins (by name: a rank has its own id). A tree that fights up close has
-- none: the longest attack on your bars, as before. Trees in the talents window's order; retail's specs are the same but for
-- a druid's four.
local TREES = {
	MAGE = { { 30451, 5143, 1449 }, { 133, 11366, 2948 }, { 116 } }, -- Arcane, Fire, Frost
	WARLOCK = { { 172, 980, 686 }, { 686, 172 }, { 29722, 686, 348 } }, -- Affliction, Demonology, Destruction
	PRIEST = { { 585, 589 }, { 585, 14914 }, { 15407, 8092, 589 } }, -- Discipline, Holy, Shadow
	SHAMAN = { { 403, 51505, 421 }, {}, { 403 } }, -- Elemental, Enhancement, Restoration
	DRUID = ns.isRetail and { { 190984, 5176, 8921 }, {}, {}, { 5176, 8921 } } or { { 2912, 5176, 8921 }, {}, { 5176, 8921 } },
	HUNTER = { { 193455, 56641, 3044, 75 }, { 19434, 56641, 75 }, { 53301, 3044, 1978, 75 } }, -- Beast Mastery, Marksmanship, Survival
	EVOKER = { { 361469 }, { 361469 }, { 361469 } },
}
Y.TREES = TREES
Y.TALENT_EVENTS = { PLAYER_TALENT_UPDATE = true, ACTIVE_TALENT_GROUP_CHANGED = true, TRAIT_CONFIG_UPDATED = true }
if ns.isRetail then Y.TALENT_EVENTS.PLAYER_SPECIALIZATION_CHANGED = true end
-- The tree with most points (a tie: the first), or nil: none yet. (Retail: your spec.)
function Y.Tree()
	if ns.isRetail then
		local get = C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or GetSpecialization
		local ok, spec = pcall(get or tostring)
		return ok and type(spec) == "number" and Plain(spec) and spec > 0 and spec or nil
	end
	local points = ns.TalentTreePoints and ns.TalentTreePoints()
	local tree, most = nil, 0
	for i, count in ipairs(type(points) == "table" and points or {}) do
		if count > most then tree, most = i, count end
	end
	return tree
end
-- Which of your attacks (a list of ids) your talents pick, or nil. nameOf(id): its name.
function Y.ByTalents(attacks, nameOf)
	local _, class = UnitClass("player")
	local trees = TREES[class]
	local tree = trees and Y.Tree()
	for _, want in ipairs(tree and trees[tree] or {}) do
		local name = nameOf(want)
		for _, id in ipairs(attacks) do
			if id == want or (name and nameOf(id) == name) then return id end
		end
	end
	return nil
end
end) -- (ns.Module "visions")
