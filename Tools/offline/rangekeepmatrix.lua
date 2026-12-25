-- Range Vision's one page (Tools/range-vision-menu-plan.md): what an existing player sees must not change. Many saved
-- setups, each put through the upgrade step (where there is one), then written out: the rows, each row's look, the attack it
-- checks, its When, its Show in, its Show for at least, and every color, size and switch its look draws with. Compared with
-- rangekeepmatrix.golden.txt, written by the code from before the page (2026-12-25):
--   python -I Tools/offline/run.py Tools/offline/rangekeepmatrix.lua forever [write]
-- (write only on code known good: it replaces the golden.)
-- luacheck: push ignore 111 112 113 121 122
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, Check = env.ns, env.Check
local client = env.client
local GOLDEN = "Tools/offline/rangekeepmatrix.golden." .. client .. ".txt"
C_Texture.GetAtlasInfo = function(atlas)
	return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7, width = 40, height = 60 }
end
GetCVar = function() return "1" end
env.EventMode()

local function Ours(key)
	return type(key) == "string" and (key:find("^range") or key == "handleRangeHint" or key:find("^tabOn:Range")) and true or false
end
-- The fields each look had before the page: a new one is not a change to what was.
local NEW = { Arrive = true, InOwn = true, InR = true, InG = true, InB = true }
local HAD_IN = { Click = true, ClickRing = true }
local NEW_MOTION = { Trail = true, Reticle = true, Brackets = true, Vignette = true, Letterbox = true }
local function New(id, f)
	return f == "Arrive" or NEW[f] and not HAD_IN[id] or f == "Motion" and NEW_MOTION[id] or id == "FrameRing" and f == "Art"
end
local OLD_FIELDS = {}
for id, def in pairs(ns.RANGE_LOOK_STYLE) do
	OLD_FIELDS[id] = { "Fade" }
	if def[1] ~= false then for _, f in ipairs({ "Own", "R", "G", "B", "Alpha" }) do table.insert(OLD_FIELDS[id], f) end end
	for f in pairs(def[2]) do if not New(id, f) then table.insert(OLD_FIELDS[id], f) end end
	table.sort(OLD_FIELDS[id])
end
local MARK = {}
for key in pairs(ns.RANGE_STYLE_TAB_OF or {}) do MARK[#MARK + 1] = key end
table.sort(MARK)

local function Say(v)
	if type(v) == "number" then return ("%.3f"):format(v) end
	return tostring(v)
end
-- What's seen: one line a row, one a look that's drawn, one for the spell icon.
local function Seen(add)
	add("on " .. tostring(ns.RangeHintOn()))
	local held = {}
	for _, slot in ipairs(ns.RangeRowList()) do
		local key = ns.RANGE_ROW_CHOICE[slot]
		local db = ns.db
		local function Now(k) local v = db[k] if v == nil then v = ns.DEFAULTS[k] end return v end
		local value = slot:find("^Self") and Now("rangeLookSelfHighlight") or slot:find("^Sound") and
			Now(ns.RANGE_SOUND_KEYS.into[slot]) .. "/" .. Now(ns.RANGE_SOUND_KEYS.out[slot]) or Now(key)
		add(("row %s look=%s spell=%s when=%s here=%s keep=%s runs=%s"):format(slot, tostring(value),
			tostring(ns.RangeHintChosenSpell(slot)), tostring(Now("rangePlaceWhen" .. slot)), tostring(Now("rangePlaceAlways" .. slot)),
			tostring(Now("rangePlaceKeep" .. slot)), tostring(ns.RangeRowStatus(slot))))
	end
	for _, look in ipairs(ns.RANGE_LOOKS) do
		local id = ns.RANGE_LOOK_STYLE_OF[look]
		if ns.RangeLookOn(look) then held[#held + 1] = { look, id } end
	end
	for _, each in ipairs(held) do
		local parts = {}
		for _, f in ipairs(each[2] and OLD_FIELDS[each[2]] or {}) do
			-- (Its color off is the page's: what that is, not what lies saved behind it.)
			local own = ns.RangeLookStyle(each[2], "Own")
			if not (own == false and (f == "R" or f == "G" or f == "B")) then parts[#parts + 1] = f .. "=" .. Say(ns.RangeLookStyle(each[2], f)) end
		end
		add("look " .. each[1] .. " " .. table.concat(parts, " "))
	end
	if ns.RangeLookOn("rangeLookSpell") then
		local parts = {}
		for _, key in ipairs(MARK) do parts[#parts + 1] = key:sub(10) .. "=" .. Say(ns.RangeHintLook[key]) end
		add("icon " .. ns.RangeMarkShape() .. " " .. table.concat(parts, " "))
	end
	local r, g, b = ns.RangeHintMarkColor(116)
	add(("color %.3f %.3f %.3f"):format(r, g, b))
end

local SETUPS = {}
local function Setup(name, set) SETUPS[#SETUPS + 1] = { name, set } end
Setup("never on", {})
Setup("on, as it starts", { handleRangeHint = true })
for _, choice in ipairs(ns.RANGE_LOOK_CHOICES) do
	for _, value in ipairs(choice.list) do
		if not (value == "spell" and choice.key ~= "rangeLookYou") and value ~= "distance" and value ~= "claws" and value ~= "cone" and value ~= "beam" then
			Setup(choice.key .. " " .. value, { handleRangeHint = true, rangeLookYou = "none", [choice.key] = value })
		end
	end
end
Setup("self and sound", { handleRangeHint = true, rangeLookSelfHighlight = true, rangeSoundIn = 8, rangeSoundOut = 9 })
Setup("all one picked spell", { handleRangeHint = true, rangeLookPlate = "brackets", rangeLookEdge = "vignette",
	rangePlaceSpellYouMAGE = 133, rangePlaceSpellPlateMAGE = 133, rangePlaceSpellEdgeMAGE = 133 })
Setup("one picked, one auto", { handleRangeHint = true, rangeLookPlate = "brackets", rangePlaceSpellPlateMAGE = 116 })
Setup("melee everywhere", { handleRangeHint = true, rangePlaceSpellYouMAGE = "melee" })
Setup("old one spell still saved", { handleRangeHint = true, rangeHintSpellMAGE = 2136 })
Setup("old one spell, rows differ", { handleRangeHint = true, rangeHintSpellMAGE = 2136, rangeLookPlate = "arrows", rangePlaceSpellPlateMAGE = 133 })
Setup("another class's picks", { handleRangeHint = true, rangePlaceSpellYouDRUID = 5176, rangePlaceSpellPlateDRUID = "melee" })
Setup("rows added", { handleRangeHint = true, rangeCopyYou2 = true, rangeLookYou2 = "halo", rangePlaceWhenYou2 = "in", rangePlaceSpellYou2MAGE = 2136,
	rangeLookPlate = "brackets", rangeCopyPlate2 = true, rangeLookPlate2 = "beacon", rangePlaceAlwaysPlate2 = false,
	rangeCopyPlate3 = true, rangeLookPlate3 = "arrows", rangePlaceWhenPlate3 = "pressout", rangePlaceKeepPlate3 = 3,
	rangeCopySound2 = true, rangeSoundIn2 = 12 })
Setup("two rows on one look", { handleRangeHint = true, rangeLookPlate = "arrows", rangeCopyPlate2 = true, rangeLookPlate2 = "arrows" })
Setup("place at none, settings kept", { handleRangeHint = true, rangeLookPlate = "none", rangePlaceWhenPlate = "in", rangeLookYou = "none" })
for _, when in ipairs({ "in", "arrive", "leave", "pressout", "pressin" }) do
	Setup("when " .. when, { handleRangeHint = true, rangeLookPlate = "brackets", rangePlaceWhenPlate = when, rangePlaceWhenYou = when })
end
for _, when in ipairs(ns.RANGE_CLICK_WHEN) do
	Setup("click " .. when, { handleRangeHint = true, rangeLookClick = "bolt", rangePlaceWhenClick = when })
end
-- Its look settings, with the Look page on, off, and each of its four parts off.
local MINE = { handleRangeHint = true, rangeLookYou = "spell", rangeCopyYou2 = true, rangeLookYou2 = "march", rangeLookPlate = "brackets", rangeLookClick = "tracer",
	rangeLookFrame = "portraitring", rangeLookEdge = "vignette", rangeHintR = 0.2, rangeHintG = 0.4, rangeHintB = 0.6, rangeHintScale = 2.5,
	rangeHintText = "spell", rangeHintTextSize = 1.4, rangeHintBack = "pill", rangeHintPulse = "always", rangeHintDelay = 1, rangeHintFadeIn = 1,
	rangeLookMarchSize = 1.7, rangeLookMarchTint = true, rangeLookMarchOwn = true, rangeLookMarchR = 0.9, rangeLookMarchG = 0.1, rangeLookMarchB = 0.3,
	rangeLookBracketsCorner = 20, rangeLookBracketsGap = 3, rangeLookBracketsArt = "bold", rangeLookClickInR = 0.1, rangeLookClickInG = 0.9, rangeLookClickInB = 0.2,
	rangeLookClickSpeed = 0.8, rangeLookClickRing = false, rangeLookFrameRingAnim = "chase", rangeLookVignetteOwn = false, rangeLookVignetteStrength = 0.9 }
local function With(more)
	local t = {}
	for k, v in pairs(MINE) do t[k] = v end
	for k, v in pairs(more) do t[k] = v end
	return t
end
Setup("my looks", With({}))
Setup("my looks, page off", With({ rangeHintStyle = false }))
for n = 1, 4 do Setup("my looks, part " .. n .. " off", With({ ["tabOn:Range Hint Style/look:" .. n] = false })) end
Setup("my looks, page and parts off", With({ rangeHintStyle = false, ["tabOn:Range Hint Style/look:2"] = false }))
Setup("color by class", { handleRangeHint = true, rangeHintColorBy = "class" })
Setup("color by school", { handleRangeHint = true, rangeHintColorBy = "school" })
Setup("all rows not here", { handleRangeHint = true, rangeAllAlways = false })

-- The built-in profiles, as each sets it.
local names = {}
for _, profile in ipairs(ns.BUILTIN_PROFILES or {}) do names[#names + 1] = profile.name end
table.sort(names)
for _, name in ipairs(names) do
	local ok, base = pcall(ns.RawProfileBase, name)
	if ok and type(base) == "table" then
		local set = {}
		for k, v in pairs(base) do if Ours(k) then set[k] = v end end
		Setup("profile " .. name, set)
	end
end

local lines = {}
for _, each in ipairs(SETUPS) do
	-- (Its save as an old one: only what it names is saved, the rest its old start, written as the live settings hold them.)
	for key in pairs(ns.db) do if Ours(key) then ns.db[key] = nil end end
	for key, value in pairs(ns.DEFAULTS) do if Ours(key) then ns.db[key] = value end end
	-- (The spells' starts before the page: "auto", every row.)
	for key in pairs(ns.DEFAULTS) do
		if type(key) == "string" and (key:find("^rangeHintSpell%u") or key:find("^rangePlaceSpell")) then ns.db[key] = "auto" end
	end
	for key, value in pairs(each[2]) do ns.db[key] = value end
	if ns.RangePageForOld then ns.RangePageForOld(ns.db) end
	ns.RangeHintRefresh()
	lines[#lines + 1] = "== " .. each[1]
	Seen(function(line) lines[#lines + 1] = line end)
end

if arg and arg[2] == "write" then
	local f = assert(io.open(GOLDEN, "wb"))
	f:write(table.concat(lines, "\n"), "\n")
	f:close()
	print(("written: %d setups, %d lines"):format(#SETUPS, #lines))
	return
end
local want = {}
for line in io.lines(GOLDEN) do want[#want + 1] = (line:gsub("\r$", "")) end
local bad = {}
-- (By setup: a look with a new field, or a row the plan adds, says so in its own line.)
local function BySetup(list)
	local out, order, name = {}, {}, nil
	for _, line in ipairs(list) do
		if line:sub(1, 3) == "== " then name = line:sub(4) out[name] = {} order[#order + 1] = name
		else table.insert(out[name], line) end
	end
	return out, order
end
local old, order = BySetup(want)
local new = BySetup(lines)
for _, name in ipairs(order) do
	at = name
	local a, b = old[name], new[name] or {}
	for i = 1, math.max(#a, #b) do
		if a[i] ~= b[i] then bad[#bad + 1] = at .. "\n  was " .. tostring(a[i]) .. "\n  now " .. tostring(b[i]) break end
	end
end
for i = 1, math.min(12, #bad) do print(bad[i]) end
Check(#order > 50 and #bad == 0, ("%d saved setups show what they did (%d changed)"):format(#order, #bad))
env.Done("rangekeepmatrix")
-- luacheck: pop
