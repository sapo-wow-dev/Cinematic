-- Card Vision's one page keeps every card as it was (ns.CardPageForImport, Migrations.lua; Tools/card-vision-one-page-plan.md):
--   python -I Tools/offline/run.py Tools/offline/cardpagekeep.lua [forever|retail]
-- Made-up saves (each card's three old switches, looks of its own, changed types, other starting types), whole and as a
-- profile that holds only what differs from its base. Before and after the update, by rules written here on Cards.lua's
-- real tables: what each card shows, setting by setting, and whether it shows at all. Then the update's own copy of those
-- tables, Sounds' switch, and a second run of it.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local D = ns.DEFAULTS
-- (Vitality restored's start in the versions this update reads: "default" since, cardSpotsKeptV1, revivedhigher.lua.)
D.cardOffsetY_revived = 0.15
local fails, passes = 0, 0
local function Check(name, ok, more)
	if ok then passes = passes + 1 else fails = fails + 1 end
	if not ok or more == true then print((ok and "PASS " or "FAIL ") .. name .. (type(more) == "string" and ": " .. more or "")) end
end
local fields = {}
for _, field in ipairs(ns.CARD_FIELDS) do fields[#fields + 1] = field[1] end
local function Part(id, part) return "tabOn:Card:" .. id .. ":" .. part end

-- The copy, against the real ones.
local copy, byId = ns.CARD_PAGE_COPY, {}
for i, card in ipairs(copy.cards) do byId[card[1]] = { card, i } end
for _, event in ipairs(ns.CARD_EVENTS) do
	local card = byId[event.id]
	Check("copy has " .. event.id, card and card[1][2] == event.on and card[1][3] == D["cardBase_" .. event.id]
		and card[1][4] == event.parent)
	if event.parent then Check(event.id .. " after its parent", byId[event.parent][2] < card[2]) end
	for _, field in ipairs(fields) do
		local key = "card" .. field .. "_" .. event.id
		Check("copy of " .. key, (copy.own[key] == nil and "default" or copy.own[key]) == D[key])
	end
end
local count = 0
for field, value in pairs(copy.root) do
	count = count + 1
	Check("copy of card" .. field, D["card" .. field] == value)
end
Check("every look setting copied", count == #fields)
for _, style in ipairs(ns.CARD_STYLES) do
	local mine = copy.looks[style.id] or {}
	for _, field in ipairs(fields) do Check(("copy of %s's %s"):format(style.id, field), mine[field] == style.look[field]) end
end

-- What a save shows. old: the switches count.
local function Value(save, base, key)
	local value = save[key]
	if value == nil and base then value = base[key] end
	if value == nil then value = D[key] end
	return value
end
local function Look(save, base, id, field, old)
	local event = not (old and Value(save, base, Part(id, "style")) == false) and ns.CARD_BY_ID[id] or nil
	while event do
		local value = Value(save, base, ns.CardKey(field, event.id))
		if value ~= "default" then return value end
		event = ns.CARD_BY_ID[event.parent]
	end
	local style = ns.CardBase(id, setmetatable({}, { __index = function(_, key) return Value(save, base, key) end }))
	local value = Value(save, base, ns.CardStyleKey(field, style))
	if value ~= "default" then return value end
	value = ns.CARD_STYLE_BY_ID[style].look[field]
	if value ~= nil then return value end
	return Value(save, base, ns.CardKey(field))
end
local function On(save, base, id, old)
	local event = ns.CARD_BY_ID[id]
	if not Value(save, base, event.on) then return false end
	if old and Value(save, base, Part(id, "settings")) == false then return false end
	return not event.needs or On(save, base, event.needs, old)
end
local function Shows(save, base, old)
	local seen = {}
	for _, event in ipairs(ns.CARD_EVENTS) do
		seen[event.id .. " on"] = On(save, base, event.id, old)
		seen[event.id .. " sounds"] = Value(save, base, Part(event.id, "sounds")) ~= false
		for _, field in ipairs(fields) do seen[event.id .. " " .. field] = Look(save, base, event.id, field, old) end
	end
	seen["login time"] = Value(save, base, "timeOfDayMessage")
		and not (old and Value(save, base, Part("zone", "settings")) == false) and true or false
	return seen
end
local function Different(a, b)
	for key, value in pairs(a) do
		if b[key] ~= value then return ("%s was %s, now %s"):format(key, tostring(value), tostring(b[key])) end
	end
end

math.randomseed(20261226)
local PICKS = { Place = { "top", "bottom", "screen", "third" }, Size = { 20, 44, 90 }, R = { 0.1, 0.5, 1 }, Hold = { 1, 5, 9 },
	Align = { "left", "center", "right" }, OffsetY = { 0.1, 0, -0.2 }, Font = { "general", "friz" }, IconShow = { true, false },
	Caps = { true, false }, Style = { "banner", "title" }, Pulse = { 0, 0.4 }, BarFallback = { "none", "words", "bar" } }
local function Any(list) return list[math.random(#list)] end
local function Made(share)
	local save = {}
	for _, event in ipairs(ns.CARD_EVENTS) do
		for _, part in ipairs({ "settings", "style", "sounds" }) do
			if math.random() < share then save[Part(event.id, part)] = math.random() < 0.5 end
		end
		if math.random() < share then save[event.on] = math.random() < 0.5 end
		if math.random() < share / 2 then
			save["cardBase_" .. event.id] = event.parent and math.random() < 0.3 and "follow" or Any(ns.CARD_STYLES).id
		end
		for field, list in pairs(PICKS) do
			if math.random() < share then save[ns.CardKey(field, event.id)] = math.random() < 0.2 and "default" or Any(list) end
		end
	end
	for _, style in ipairs(ns.CARD_STYLES) do
		for field, list in pairs(PICKS) do
			if math.random() < share / 2 then save[ns.CardStyleKey(field, style.id)] = Any(list) end
		end
	end
	if math.random() < share then save.timeOfDayMessage = math.random() < 0.5 end
	return save
end
local function Run(name, save, base)
	local before = Shows(save, base, true)
	ns.CardPageForImport(save, base)
	local wrong = Different(before, Shows(save, base, false))
	Check(name, not wrong, wrong)
	for key, value in pairs(save) do
		if key:find("^tabOn:Card:.*:s[et][ty][tl]") then Check(name .. " left " .. key, false, tostring(value)) end
	end
	local after = {}
	for key, value in pairs(save) do after[key] = value end
	ns.CardPageForImport(save, base)
	local again = Different(after, save) or Different(save, after)
	Check(name .. ", run twice", not again, again)
end
local before = fails
for i = 1, 150 do Run("save " .. i, Made(0.35)) end
-- (A base is a built-in's or the defaults: none has a switch of the three off, checked here.)
for name in pairs(ns.BUILTIN_PROFILES or {}) do
	local ok, base = pcall(ns.RawProfileBase, name)
	for key, value in pairs(ok and type(base) == "table" and base or {}) do
		if key:find("^tabOn:Card:") then Check(name .. " leaves " .. key .. " on", value ~= false) end
	end
end
for i = 1, 100 do
	local base = Made(0.3)
	for key in pairs(base) do if key:find("^tabOn:Card:") then base[key] = nil end end
	Run("profile on its base " .. i, Made(0.15), base)
end
Check("250 made-up saves show the same cards", fails == before, true)

-- One switch alone, nothing else changed.
before = fails
for _, event in ipairs(ns.CARD_EVENTS) do
	for _, part in ipairs({ "settings", "style", "sounds" }) do Run(event.id .. "'s " .. part .. " alone", { [Part(event.id, part)] = false }) end
end
Check("each card's switches off one at a time", fails == before, true)
local clean = {}
ns.CardPageForImport(clean)
Check("a save with nothing changed gets nothing written", next(clean) == nil, true)
local full = {}
for _, event in ipairs(ns.CARD_EVENTS) do for _, part in ipairs({ "settings", "style", "sounds" }) do full[Part(event.id, part)] = true end end
ns.CardPageForImport(full)
local others = 0
for key in pairs(full) do if not key:find(":sounds$") then others = others + 1 end end
Check("all switches on: only Sounds' keys stay", others == 0, true)
print(("%s: %d PASS, %d FAIL"):format(client, passes, fails))
if fails > 0 then os.exit(1) end
