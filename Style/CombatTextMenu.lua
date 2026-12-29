-- Cinematic: Interface > Combat Text > Combat Text, one page (the mock the user OK'd 2026-12-25,
-- Tools/combat-text-one-page-mock.src.html). A fight on top: your hits on a mob, your heals on a friend, in your look;
-- under it the look every text shares and each one, or the one thing you opened, with Back. A number clicked opens its text.
-- The numbers: Style/CombatTextStyle.lua; every text's settings: Style/CombatTextTexts.lua; the page's
-- scaffold: Style/TextPageKit.lua.
-- Cost: a view's frames made the first time it's opened; the stage plays only while the page is up.
local _, ns = ...
ns.Module("style", function()
local K, T, CT = ns.RowKit, ns.TextPageKit, ns.CombatTexts
if not (K and T and CT) then return end
local L, Studio = ns.L, ns.Studio
local Raw, Value, DB, Words, NameIn = T.Raw, T.Value, T.DB, T.Words, T.NameIn
local NODE, NODES = CT.NODE, CT.NODES
local WIDTH, HEAD, PART_H, TITLE_H = K.WIDTH, K.HEAD, K.PART_H, K.TITLE_H
local BY = CT.BY_KEY
local RGB = { "R", "G", "B" }
local PER = 18 -- (spells on one page of the list)
local P
local function Has(list, value)
	for _, each in ipairs(list) do if each == value then return true end end
	return false
end

-- A text's settings ---------------------------------------------------------------------------------------
local SCHOOLS = {}
for _, node in ipairs(NODES) do if node.school then SCHOOLS[#SCHOOLS + 1] = node.id end end
local LOOKS = { text = { "Font", "CritScale", "Edge", "CastSize" }, place = { "Y", "X", "Start" },
	motion = { "Move", "Climb", "Time", "CastTime", "Fade", "Pop" } }
local ALL = { "R", "G", "B", "Size", "Word", "CR", "CG", "CB", "Ticks" }
for _, part in ipairs({ "text", "place", "motion" }) do
	for _, setting in ipairs(LOOKS[part]) do ALL[#ALL + 1] = setting end
end
-- (A school's color is what its page is for: a dot only for the rest of its look.)
local REST = {}
for _, setting in ipairs(ALL) do if not Has(RGB, setting) then REST[#REST + 1] = setting end end
local function Under(id, out)
	out = out or {}
	out[#out + 1] = id
	for _, child in ipairs(NODE[id] and NODE[id].children or {}) do Under(child, out) end
	return out
end
local function BaseOf(id) return CT.SpellName(id) and CT.SpellBase(CT.SpellName(id)) or id end
local function KindOf(id) return CT.Kind(BaseOf(id)) end
local function ByOf(id)
	local kind = KindOf(id)
	return Value(BY[kind]) or "ours"
end
local function IsWho(id) return BY[id] ~= nil end
local function ShowKey(id) return CT.Key(id, "Show") end
local function On(id)
	if IsWho(id) and ByOf(id) == "none" then return false end
	return DB()[ShowKey(id)] ~= false
end
-- Who draws a kind: ours again shows it again (an older save can have its own switch off).
local function WhoWrites(kind, value)
	local list = { { Raw(BY[kind]), value } }
	if value ~= "none" and DB()[ShowKey(kind)] == false then list[2] = { Raw(ShowKey(kind)), true } end
	return list
end
local function OnWrites(id, on)
	if IsWho(id) then return WhoWrites(id, on and "ours" or "none") end
	return { { Raw(ShowKey(id)), on } }
end
local function Label(id) return CT.Label(id) end
local function Owns(ids, settings)
	local db = DB()
	for _, id in ipairs(ids) do
		if id ~= "all" then
			for _, setting in ipairs(settings) do if db[CT.Key(id, setting)] ~= nil then return true end end
		end
	end
	return false
end
local function Clears(ids, settings)
	local list, db = {}, DB()
	for _, id in ipairs(ids) do
		if id ~= "all" then
			for _, setting in ipairs(settings) do
				local key = CT.Key(id, setting)
				if db[key] ~= nil then list[#list + 1] = { Raw(key), nil } end
			end
		end
	end
	return list
end
-- One setting of one text (All texts: "all"); the same as it'd have anyway is none of its own.
local function Write(id, setting, value)
	if id ~= "all" and K.Same(value, (CT.Usual(id, setting))) then value = nil end
	return { Raw(CT.Key(id, setting)), value }
end
local function Row(t, l, id, setting, more)
	local row = more or {}
	row.t, row.l, row.key = t, l, CT.Key(id, setting)
	row.get = function() return (CT.Get(id, setting)) end
	row.write = function(value) return { Write(id, setting, value) } end
	row.def = function()
		if id == "all" then return Studio.ProfileDefault(row.key) end
		return (CT.Usual(id, setting))
	end
	row.own = function() return id ~= "all" and DB()[row.key] ~= nil end
	row.clear = function() return { { Raw(row.key), nil } } end
	return row
end
local function Percent(l, id, setting, min, max, step) return Row("slide", l, id, setting,
	{ min = min / 100, max = max / 100, step = step / 100, scale = 100, unit = "%" }) end
local function Pixels(l, id, setting, min, max) return Row("slide", l, id, setting, { min = min, max = max, step = 2, unit = "px" }) end
-- A color, its three together. prefix "C": a spell's crits'.
local function ColorOf(id, prefix)
	if prefix ~= "" then return CT.SpellCritColor(CT.SpellName(id)) end
	return CT.Color(id)
end
local function ColorKeys(id, prefix)
	return { CT.Key(id, prefix .. "R"), CT.Key(id, prefix .. "G"), CT.Key(id, prefix .. "B") }
end
local function UsualColor(id, prefix)
	if prefix ~= "" then return CT.Color(id) end
	local db, keys, was = DB(), ColorKeys(id, prefix), {}
	for i = 1, 3 do was[i], db[keys[i]] = db[keys[i]], nil end
	local color = CT.Color(id)
	for i = 1, 3 do db[keys[i]] = was[i] end
	return color
end
local function ColorWrites(id, color, prefix, list)
	list = list or {}
	local keys, usual = ColorKeys(id, prefix or ""), UsualColor(id, prefix or "")
	local same = not color or math.abs(color[1] - usual[1]) + math.abs(color[2] - usual[2]) + math.abs(color[3] - usual[3]) < 0.01
	for i = 1, 3 do list[#list + 1] = { Raw(keys[i]), not same and color[i] or nil } end
	return list
end
local function ColorRow(l, id, prefix)
	local keys = ColorKeys(id, prefix)
	return { t = "col", l = l, key = keys[1], get = function() return ColorOf(id, prefix) end,
		write = function(color) return ColorWrites(id, color, prefix) end,
		own = function() return DB()[keys[1]] ~= nil end,
		clear = function() return { { Raw(keys[1]), nil }, { Raw(keys[2]), nil }, { Raw(keys[3]), nil } } end }
end

-- Rows ----------------------------------------------------------------------------------------------------
local EDGES = { { "game", "The game's" }, { "both", "Edge and shadow" }, { "edge", "Dark edge" }, { "none", "None" } }
local MOVES = { { "up", "Up" }, { "down", "Down" }, { "arcleft", "Arc left" }, { "arcright", "Arc right" }, { "fan", "Fan out" },
	{ "stay", "Stays" } }
local TOGETHER = { { "side", "Side by side" }, { "stack", "Stacked" }, { "top", "On top" }, { "room", "Make room" } }
local STARTS = { { "name", "Over the name" }, { "bar", "Over the bar" } }
local WHO = { { "ours", "Ours" }, { "game", "The game's" }, { "none", "None" } }
local PET_WHO = { WHO[1], WHO[2], { "group", "Game's in groups" }, WHO[3] }
local WHO_NAME = { damage = "Your damage", heal = "Your heals", pet = "Your pet's damage" }
local function Say(list) return function() return Words(list) end end
local function Casts(id)
	if CT.SpellName(id) then return true end
	local node = NODE[id]
	if node.word or node.misses then return false end
	return id == "all" or id:find("^spell") ~= nil or id:find("^heal") ~= nil
end
local function Crits(id) return CT.SpellName(id) ~= nil or not (NODE[id].word or NODE[id].misses) end

-- The game's floating text (XP and the rest): hidden by a blank font, which it reads as you log in.
local function RestartPending()
	local db = ns.db or {}
	local wanted = db.hideWorldText and db.combatTextStyle and db.styleGeneral ~= false and true or false
	local live = db.worldTextLive
	if live == nil then live = ns.blankWorldFont ~= nil end
	return wanted ~= live
end
local function UsesGame(kind)
	local by = Value(BY[kind])
	return by == "game" or by == "group"
end
local function SetXpHidden(hidden, list)
	list = list or {}
	list[#list + 1] = { Raw("hideWorldText"), hidden }
	P.Write(L["XP and other floating text"] .. " > " .. (hidden and L["None"] or L["The game's"]), list)
	if RestartPending() then ns.ShowPopup("CINEMATIC_WORLD_TEXT_RESTART") else ns.HidePopup("CINEMATIC_WORLD_TEXT_RESTART") end
end
StaticPopupDialogs.CINEMATIC_CT_XP_CONFLICT = {
	text = L["Hiding XP hides all the game's floating text, so these would show nothing: %s."],
	button1 = L["Switch them to ours"], button2 = CANCEL or L["Cancel"],
	OnAccept = function()
		local list = {}
		for _, kind in ipairs({ "damage", "heal", "pet" }) do
			if UsesGame(kind) then for _, each in ipairs(WhoWrites(kind, "ours")) do list[#list + 1] = each end end
		end
		SetXpHidden(true, list)
	end,
	timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
local function XpAsk(value)
	local hide = value == "none"
	if hide == (DB().hideWorldText and true or false) then return true end
	local using = {}
	for _, kind in ipairs({ "damage", "heal", "pet" }) do if UsesGame(kind) then using[#using + 1] = L[WHO_NAME[kind]] end end
	if hide and using[1] then ns.ShowPopup("CINEMATIC_CT_XP_CONFLICT", table.concat(using, ", ")) else SetXpHidden(hide) end
	return true
end

-- Shows: every text, crits and misses alone, or no swings. (Your pet's has its own.)
local OFF_FOR = { all = {}, crits = { swing = true, swingGlance = true, ability = true, spell = true, heal = true },
	noswing = { swing = true, swingCrit = true, miss = true } }
local function ShowsNow()
	local db = DB()
	for which, off in pairs(OFF_FOR) do
		local same = true
		for _, node in ipairs(NODES) do
			if not node.pet and not (node.id == "heal" and ByOf("heal") == "none") then
				same = same and (db[ShowKey(node.id)] == false) == (off[node.id] or false)
			end
		end
		if same then return which end
	end
end
-- Swings smaller (or shorter), spells and heals more the longer their cast.
local function ByKind(plain, cast)
	return { t = "sw", l = "By hit kind", yes = true, no = false,
		get = function()
			return K.Same(CT.Get("swing", plain), 0.8) and K.Same(CT.Get("spell", cast), 0.15) and K.Same(CT.Get("heal", cast), 0.15)
		end,
		write = function(on)
			return { { Raw(CT.Key("swing", plain)), on and 0.8 or nil }, { Raw(CT.Key("spell", cast)), on and 0.15 or nil },
				{ Raw(CT.Key("heal", cast)), on and 0.15 or nil } }
		end }
end
local function WhoRow(kind)
	return { t = "seg", l = WHO_NAME[kind], key = BY[kind], options = Say(kind == "pet" and PET_WHO or WHO),
		get = function()
			local by = Value(BY[kind])
			return by == "ours" and DB()[ShowKey(kind)] == false and "none" or by
		end,
		write = function(value) return WhoWrites(kind, value) end,
		dead = function(value) return DB().hideWorldText and (value == "game" or value == "group") end,
		tips = kind == "pet" and { ours = L["In a group, ours show only your pet's spells, not its swings."] } or nil }
end
local function Plain(t, l, key, more)
	more = more or {}
	more.t, more.l = t, l
	return T.Plain(key, more)
end
local ROWS = {
	shown = function()
		return { WhoRow("damage"), WhoRow("heal"), WhoRow("pet"),
			{ t = "seg", l = "XP and other floating text", key = "hideWorldText", options = Say({ WHO[2], WHO[3] }), ask = XpAsk,
				get = function() return DB().hideWorldText and "none" or "game" end },
			{ t = "seg", l = "Shows", options = Say({ { "all", "Everything" }, { "crits", "Crits and misses" }, { "noswing", "No swings" } }),
				get = ShowsNow, write = function(which)
					local list = {}
					for _, node in ipairs(NODES) do
						if not node.pet then list[#list + 1] = { Raw(ShowKey(node.id)), not OFF_FOR[which][node.id] } end
					end
					return list
				end },
			Plain("sw", "Tag hits that partly landed", CT.Key("all", "Tags"), { yes = true, no = false }) }
	end,
	text = function(id)
		local all, rows = id == "all", {}
		if all then rows[1] = Percent("Size", id, "Size", 50, 300, 5) end
		if Crits(id) then rows[#rows + 1] = Percent("Crit size", id, "CritScale", 100, 300, 5) end
		rows[#rows + 1] = Row("sel", "Font", id, "Font", { options = function() return T.Fonts() end })
		rows[#rows + 1] = Row("sel", "Edge", id, "Edge", { options = Say(EDGES) })
		if all and ns.isRetail then
			rows[#rows + 1] = Plain("sel", "Number style", CT.Key("all", "Numbers"), { options = function() return CT.NUMBER_STYLES end })
		end
		if Casts(id) then rows[#rows + 1] = Percent("Bigger per second of cast", id, "CastSize", 0, 50, 5) end
		if all then rows[#rows + 1] = ByKind("Size", "CastSize") end
		return rows
	end,
	place = function(id)
		local rows = { Pixels("Height", id, "Y", -80, 150), Pixels("Across", id, "X", -150, 150),
			Row("seg", "Starts", id, "Start", { options = Say(STARTS) }) }
		if id == "all" then rows[4] = Plain("sel", "Hits landing together", CT.Key("all", "Together"), { options = Say(TOGETHER) }) end
		return rows
	end,
	motion = function(id)
		local rows = { Row("sel", "Moves", id, "Move", { options = Say(MOVES) }), Percent("Climb", id, "Climb", 0, 300, 10),
			Percent("Time on screen", id, "Time", 30, 300, 10), Percent("Fades from", id, "Fade", 10, 95, 5), Row("sw", "Pops in", id, "Pop", { yes = true, no = false }) }
		if Casts(id) then rows[#rows + 1] = Percent("Longer per second of cast", id, "CastTime", 0, 50, 5) end
		if id == "all" then
			rows[#rows + 1] = ByKind("Time", "CastTime")
			rows[#rows + 1] = Plain("sw", "Last hit stays on screen", "combatTextKeepLast", { yes = true, no = false })
		end
		return rows
	end,
	node = function(id)
		local rows, node, spell = {}, NODE[id], CT.SpellName(id)
		if node and node.word then
			local key = CT.Key(id, "Word")
			rows[1] = { t = "word", l = "Word", key = key, hint = function() return CT.Word(id, true) end,
				get = function() return DB()[key] end,
				write = function(words) return { { Raw(key), words ~= "" and words or nil } } end,
				own = function() return DB()[key] ~= nil end, clear = function() return { { Raw(key), nil } } end }
		end
		rows[#rows + 1] = ColorRow("Color", id, "")
		if spell then rows[#rows + 1] = ColorRow("Its crits' color", id, "C") end
		rows[#rows + 1] = Percent("Size", id, "Size", 50, 300, 5)
		if spell then
			local ticks = CT.Key(id, "Ticks")
			rows[#rows + 1] = { t = "seg", l = "Ticks", key = ticks, options = Say({ { "same", "Same look" }, { "small", "Smaller" } }),
				has = function() return (CT.SpellInfo(spell) or {}).ticks and true or false end,
				get = function() return DB()[ticks] or "same" end,
				write = function(value) return { { Raw(ticks), value ~= "same" and value or nil } } end,
				own = function() return DB()[ticks] ~= nil end, clear = function() return { { Raw(ticks), nil } } end }
		end
		return rows
	end,
}

-- What a line says --------------------------------------------------------------------------------------------
local function Font(id) return NameIn(T.Fonts(), (CT.Get(id, "Font"))) end
local SUM = {
	text = function(id)
		local size = id == "all" and (tonumber((CT.Get(id, "Size"))) or 1) or 1
		return Font(id) .. (not K.Same(size, 1) and ", " .. math.floor(size * 100 + 0.5) .. " %" or "")
	end,
	place = function(id)
		if id == "all" then return NameIn(Words(TOGETHER), Value(CT.Key("all", "Together"))) end
		return NameIn(Words(STARTS), (CT.Get(id, "Start")))
	end,
	motion = function(id) return NameIn(Words(MOVES), (CT.Get(id, "Move"))) end,
}
local function SameColor(a, b) return math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) < 0.01 end
local function Holds(id)
	return function(at) return at == id or not CT.SpellName(at) and Has(Under(id), at) end
end
-- A text in a list, with its switch.
local function TextLine(id, more)
	local by, own, schools = ByOf(id), Under(id), {}
	local item = more or {}
	if id == "spell" then
		own, schools = {}, SCHOOLS
		for _, each in ipairs(Under(id)) do if not NODE[each].school then own[#own + 1] = each end end
	end
	item.name, item.key = Label(id), IsWho(id) and BY[id] or ShowKey(id)
	item.to, item.r = "node", id
	item.on = On(id)
	item.set = function(on) P.Write(item.name .. " > " .. (on and L["On"] or L["Off"]), OnWrites(id, on)) end
	item.own = Owns(own, ALL) or Owns(schools, REST)
	item.clear = function()
		local list = Clears(own, ALL)
		for _, each in ipairs(Clears(schools, REST)) do list[#list + 1] = each end
		return list
	end
	if by == "game" then item.sum, item.dots = L["The game's"], nil end
	item.dead = not IsWho(id) and (by == "none" or by == "game")
	item.holds = Holds(id)
	return item
end
local function Spells()
	local names = {}
	for _, group in ipairs(CT.SpellGroups()) do for _, name in ipairs(group[2]) do names[#names + 1] = name end end
	return names
end
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local function SpellIds()
	local ids = {}
	for i, name in ipairs(Spells()) do ids[i] = CT.SpellId(name) end
	return ids
end

-- The pages under the stage ---------------------------------------------------------------------------------
local V = {}
function V.home(_, page)
	page.box = K.Box(page, 0, TITLE_H + 5 * PART_H + 2)
	K.Title(page.box, 0, L["Look"])
	K.Title(page.box, K.COL_X, L["Change it for"])
	page.looks = P.Lines(K.Column(page.box, TITLE_H, 5 * PART_H, 0, K.COL_W), function()
		local theme = ns.ActiveStyleTheme and ns.ActiveStyleTheme()
		local by, any = {}, false
		for i, kind in ipairs({ "damage", "heal", "pet" }) do
			by[i] = not On(kind) and "none" or Value(BY[kind])
			any = any or by[i] == "ours" or by[i] == "group"
		end
		return { { name = L["Theme"], sum = theme and L[theme.name] or L["The game's"], tail = ns.GO, click = function() ns.OpenOptions("Style General") end },
			{ name = L["Text"], to = "text", r = "all", sum = SUM.text("all"), dead = not any },
			{ name = L["Place"], to = "place", r = "all", sum = SUM.place("all"), dead = not any },
			{ name = L["Motion"], to = "motion", r = "all", sum = SUM.motion("all"), dead = not any },
			{ name = L["Shown"], to = "shown", sum = by[1] == by[2] and by[1] == by[3] and NameIn(Words(WHO), by[1]) or L["Your own"] } }
	end)
	page.parts = P.Lines(K.Column(page.box, TITLE_H, 5 * PART_H, K.COL_X, K.COL_W), function()
		local list = {}
		for _, id in ipairs({ "swing", "spell" }) do list[#list + 1] = TextLine(id, { hot = id }) end
		local ids = SpellIds()
		list[3] = { name = L["Your spells"], to = "spells", key = CT.SPELLS_TAB, sum = #ids > 0 and tostring(#ids) or nil, on = CT.SpellsOn(), hot = ids[1],
			set = function(on) P.Write(L["Your spells"] .. " > " .. (on and L["On"] or L["Off"]), { { Raw(CT.SPELLS_TAB), on } }) end,
			own = Owns(ids, ALL), clear = function() return Clears(ids, ALL) end,
			holds = function(at) return CT.SpellName(at) ~= nil end }
		for _, id in ipairs({ "pet", "heal" }) do list[#list + 1] = TextLine(id, { hot = id }) end
		return list
	end)
	function page.Refresh() page.looks.Refresh() page.parts.Refresh() end
end
-- Text on You, under the box: a page of its own with its own switch, so it works with this page off (the user,
-- 2026-12-28). None on retail.
local function YouCard(_, root)
	local you = ns.selfTextMenu
	if not you then return nil end
	local card = K.Box(root, T.STAGE + K.GAP + TITLE_H + 5 * PART_H + 2 + K.GAP, PART_H + 2)
	card.lines = P.Lines(K.Column(card, 1, PART_H, 0, K.WIDTH), function()
		local held = ns.PageOffCardWanted(you.PAGE) -- (off with a switch over it: nothing to flip here)
		return { { name = L["Text on You"], sum = you.Sum(), on = you.On(), dead = held, click = function() ns.ShowHubPage(you.PAGE) end,
			set = function()
				ns.FlipPageSwitch(you.PAGE)
				P.Draw()
			end } }
	end)
	card.Refresh = card.lines.Refresh
	return card
end
local TITLE = { shown = "Shown", text = "Text", place = "Place", motion = "Motion",
	schools = "Spell colors", spells = "Your spells", add = "Add a spell" }
-- ("Swings: Misses", where its own name alone doesn't say whose.)
local function Full(id)
	local node = NODE[id]
	if node and id ~= "spell" and (node.misses or id == "spellCrit" or node.word or node.critOf and not node.pet) then
		return Label(node.parent) .. ": " .. Label(id)
	end
	return Label(id)
end
local function TitleOf(view)
	if view.t == "node" then return Full(view.r) end
	if view.t == "kids" then return Full(view.r) .. ": " .. (view.r == "spellCrit" and L["By school"] or L["Words"]) end
	return view.r and view.r ~= "all" and Label(view.r) .. ": " .. L[TITLE[view.t]] or L[TITLE[view.t]]
end
for _, which in ipairs({ "shown", "text", "place", "motion" }) do
	V[which] = function(_, page, view)
		local box = K.Box(page, HEAD, 10)
		local Draw = P.Rows(box, 0, ROWS[which](view.r or "all"))
		function page:Refresh()
			self.head:Set(TitleOf(view))
			box:SetHeight(Draw())
		end
	end
end
-- Every school's color: one dot while they're all the same.
local function ColorsLine()
	local dots, same = {}, true
	for i, id in ipairs(SCHOOLS) do
		dots[i] = CT.Color(id)
		same = same and SameColor(dots[1], dots[i])
	end
	return { name = L["Spell colors"], to = "schools", dots = same and { dots[1] } or dots,
		own = Owns(SCHOOLS, REST), clear = function() return Clears(SCHOOLS, REST) end }
end
function V.node(_, page, view)
	local id, spell = view.r, CT.SpellName(view.r)
	local node = NODE[id]
	local box = K.Box(page, HEAD, 10)
	local rows = ROWS.node(id)
	local Rows = P.Rows(box, 0, rows)
	local below
	if node and id == "spellCrit" then
		below = function()
			local kids = Under(id)
			table.remove(kids, 1)
			return { { name = L["By school"], to = "kids", r = id, own = Owns(kids, ALL), clear = function() return Clears(kids, ALL) end } }
		end
	elseif node and node.misses then
		below = function()
			return { { name = L["Words"], to = "kids", r = id, own = Owns(node.children, ALL), clear = function() return Clears(node.children, ALL) end } }
		end
	elseif node and node.children then
		below = function()
			local list = {}
			if id == "spell" then list[1] = ColorsLine() end
			for _, child in ipairs(node.children) do if not NODE[child].school then list[#list + 1] = TextLine(child) end end
			return list
		end
	end
	local one = K.Column(box, 0, 10, 0, below and K.COL_W or WIDTH)
	local two = below and K.Column(box, 0, 10, K.COL_X, K.COL_W)
	local parts = P.Lines(one, function()
		local list = {}
		for _, part in ipairs({ "text", "place", "motion" }) do
			list[#list + 1] = { name = L[TITLE[part]], to = part, r = id, sum = SUM[part](id), own = Owns({ id }, LOOKS[part]),
				clear = function() return Clears({ id }, LOOKS[part]) end }
		end
		return list
	end)
	local kids = below and P.Lines(two, below)
	page.parts, page.kids = parts, kids
	if spell then
		page.remove = CreateFrame("Button", nil, page.head)
		page.remove.words = K.Text(page.remove, K.WORD_FONT, L["Remove"], "RIGHT", 0, { 1, 0.82, 0 })
		page.remove:SetSize(page.remove.words:GetStringWidth() + 4, 22)
		page.remove:SetPoint("RIGHT", -60, 0)
		page.remove:SetScript("OnClick", function()
			local list, less = Clears({ id }, ALL), {}
			for name, info in pairs(DB().combatTextSpells or {}) do if name ~= spell then less[name] = info end end
			if DB()[ShowKey(id)] ~= nil then list[#list + 1] = { Raw(ShowKey(id)), nil } end
			list[#list + 1] = { Raw("combatTextSpells"), less }
			table.remove(P.stack)
			P.Write(spell .. " > " .. L["Remove"], list)
		end)
	end
	page.line = box:CreateTexture(nil, "ARTWORK")
	page.line:SetColorTexture(1, 1, 1, 0.07)
	page.line:SetSize(WIDTH - 26, 1)
	function page:Refresh()
		local by = ByOf(id)
		self.head:Set(Full(id), On(id), by == "game" and not spell and L["The game's"] or "")
		self.head.onSwitch = function(on) P.Write(Full(id) .. " > " .. (on and L["On"] or L["Off"]), OnWrites(id, on)) end
		local y = Rows()
		self.line:SetPoint("TOPLEFT", 14, -y)
		one:SetPoint("TOPLEFT", 0, -y)
		if two then two:SetPoint("TOPLEFT", K.COL_X, -y) end
		box:SetHeight(y + math.max(parts.Refresh(), kids and kids.Refresh() or 0))
		local dead = by ~= "ours" and by ~= "group"
		box:SetAlpha(dead and 0.4 or 1)
		if not self.dead then
			self.dead = CreateFrame("Button", nil, self) -- (grey: nothing of ours to change)
			self.dead:SetAllPoints(box)
			self.dead:SetFrameLevel(self:GetFrameLevel() + 50)
		end
		self.dead:SetShown(dead)
	end
end
function V.schools(_, page)
	local box = K.Box(page, HEAD, 10)
	local Rows = P.Rows(box, 0, { { t = "seg", l = "Spell colors", options = Say({ { "yellow", "All yellow" }, { "school", "By school" } }),
		get = function()
			local yellow, school = true, true
			for _, id in ipairs(SCHOOLS) do
				local own = DB()[CT.Key(id, "R")] ~= nil
				yellow = yellow and not own
				school = school and own and SameColor(CT.Color(id), NODE[id].color)
			end
			return yellow and "yellow" or school and "school" or nil
		end,
		write = function(value)
			local list = {}
			for _, id in ipairs(SCHOOLS) do ColorWrites(id, value == "school" and NODE[id].color or nil, "", list) end
			return list
		end } })
	local Pair = P.Pair(box, K.ROW_H, function()
		local list = {}
		for i, id in ipairs(SCHOOLS) do list[i] = TextLine(id, { dots = { CT.Color(id) } }) end
		return list
	end)
	function page:Refresh()
		self.head:Set(TitleOf({ t = "schools" }))
		box:SetHeight(Rows() + Pair())
	end
end
function V.kids(_, page, view)
	local box = K.Box(page, HEAD, 10)
	local Pair = P.Pair(box, 0, function()
		local list = {}
		for i, id in ipairs(NODE[view.r].children) do
			local word = DB()[CT.Key(id, "Word")]
			list[i] = TextLine(id, { sum = word, dots = NODE[id].critOf and { CT.Color(id) } or nil })
		end
		return list
	end)
	function page:Refresh()
		self.head:Set(TitleOf(view))
		box:SetHeight(Pair())
	end
end
-- "< 1 / 2 >" at a list's top, where it's longer than a page.
local function Pager(page, x)
	local pager = CreateFrame("Frame", nil, page.head)
	pager:SetSize(76, 22)
	pager:SetPoint("RIGHT", x, 0)
	pager.words = K.Text(pager, K.WORD_FONT, "", "CENTER", 0, K.BRIGHT)
	for side, step in pairs({ LEFT = -1, RIGHT = 1 }) do
		local b = CreateFrame("Button", nil, pager)
		b:SetSize(22, 22)
		b:SetPoint(side)
		b.words = K.Text(b, K.VALUE_FONT, step < 0 and "<" or ">", "CENTER", 0, { 1, 0.82, 0 })
		b:SetScript("OnClick", function()
			P.page = (P.page or 1) + step
			P.Draw()
		end)
		pager[step] = b
	end
	function pager:Of(list)
		local most = math.max(1, math.ceil(#list / PER))
		P.page = math.max(1, math.min(P.page or 1, most))
		self:SetShown(most > 1)
		self.words:SetText(P.page .. " / " .. most)
		for step in pairs({ [-1] = true, [1] = true }) do
			local able = P.page + step >= 1 and P.page + step <= most
			self[step]:SetAlpha(able and 1 or 0.35)
			self[step]:EnableMouse(able)
		end
		local out = {}
		for i = (P.page - 1) * PER + 1, math.min(#list, P.page * PER) do out[#out + 1] = list[i] end
		return out
	end
	return pager
end
function V.spells(_, page)
	local box = K.Box(page, HEAD, 10)
	local pager
	local Pair = P.Pair(box, 0, function()
		local list = {}
		for i, name in ipairs(pager:Of(Spells())) do
			local id = CT.SpellId(name)
			list[i] = { name = name, icon = CT.SpellInfo(name).icon or QUESTION, color = CT.Color(id), to = "node", r = id, key = ShowKey(id),
				on = DB()[ShowKey(id)] ~= false,
				set = function(on) P.Write(name .. " > " .. (on and L["On"] or L["Off"]), { { Raw(ShowKey(id)), on } }) end,
				own = Owns({ id }, ALL), clear = function() return Clears({ id }, ALL) end }
		end
		return list
	end)
	local add = CreateFrame("Button", nil, page.head)
	add.words = K.Text(add, K.WORD_FONT, L["+ Add a spell"], "RIGHT", 0, { 1, 0.82, 0 })
	add:SetSize(add.words:GetStringWidth() + 4, 22)
	add:SetPoint("RIGHT", -60, 0)
	add:SetScript("OnClick", function() P.Open("add") end)
	page.add = add
	pager = Pager(page, -60 - add:GetWidth() - 14)
	page.shield = CreateFrame("Button", nil, page)
	page.shield:SetAllPoints(box)
	page.shield:SetFrameLevel(page:GetFrameLevel() + 50)
	function page:Refresh()
		local on = CT.SpellsOn()
		self.head:Set(TitleOf({ t = "spells" }), on)
		self.head.onSwitch = function(value)
			P.Write(L["Your spells"] .. " > " .. (value and L["On"] or L["Off"]), { { Raw(CT.SPELLS_TAB), value } })
		end
		local h = Pair()
		box:SetShown(h > 0)
		box:SetHeight(math.max(1, h))
		box:SetAlpha(on and 1 or 0.4)
		self.shield:SetShown(not on and h > 0)
	end
end
function V.add(_, page)
	local box = K.Box(page, HEAD, 10)
	local pager
	local Pair = P.Pair(box, 0, function()
		local list, hit, book = {}, ns.CombatTextAddEntries(P.find)
		for _, from in ipairs({ hit, book }) do
			for _, each in ipairs(from) do list[#list + 1] = each end
		end
		page.none:SetShown(#list == 0)
		local out = {}
		for i, each in ipairs(pager:Of(list)) do
			out[i] = { name = each.name, icon = each.icon or QUESTION, dead = each.added, tail = each.added and "" or "+",
				sum = each.added and L["In the list"] or each.hits and L["%d hits"]:format(each.hits) or "", -- (never hit with yet: its name alone)
				click = function()
					local more = {}
					for name, info in pairs(DB().combatTextSpells or {}) do more[name] = info end
					local info = each.info
					more[each.name] = { school = tonumber(info.school), kind = (info.kind == "heal" or info.kind == "pet") and info.kind or "damage",
						icon = info.icon, ticks = info.ticks }
					P.Write(L["Add a spell"] .. " > " .. each.name, { { Raw("combatTextSpells"), more } })
				end }
		end
		return out
	end)
	page.none = K.Text(box, K.WORD_FONT, L["No spells found."], "CENTER", 0, { 0.65, 0.65, 0.66 })
	local find = T.EditBox(page.head, 200, L["Search your spells"])
	find:SetPoint("RIGHT", -2, 0)
	find:HookScript("OnTextChanged", function(self, typed)
		if not typed then return end
		P.find, P.page = self:GetText(), 1
		page:Refresh()
	end)
	find:SetScript("OnEscapePressed", find.ClearFocus)
	find:SetScript("OnEnterPressed", find.ClearFocus)
	page.find = find
	pager = Pager(page, -216)
	function page:Refresh()
		self.head:Set(TitleOf({ t = "add" }))
		if P.find == "" and not find:HasFocus() then find:SetText("") end
		box:SetHeight(math.max(44, Pair()))
	end
end

-- The stage: a fight -----------------------------------------------------------------------------------------
-- { time, text, its hit, its cast, its spell, a tick }: your hits on the mob, your heals on a friend.
-- (A hit can be read for about a second, a crit for one and a half: the next one on that plate comes after, or together
-- with it, side by side.)
local FIGHT = { { 0, "swing" }, { 0.05, "pet" }, { 0.9, "spellFire", nil, 2.5 }, { 1, "heal", nil, 2.5 }, { 1.95, "spellCrit", "spellFire", 2.5 },
	{ 2.1, "healCrit", "heal", 2.5 }, { 3.55, "missDodge" }, { 3.6, "spellShadow", nil, 0, true }, { 3.65, "pet" }, { 3.7, "heal", nil, 0 },
	{ 4.7, "swingCrit" }, { 6.25, "spellMissResist" }, { 6.3, "spellFrost", nil, 2.5 } }
local FIGHT_LAP, LAP, FROZEN, FROZEN_ONE, NEXT = 7.4, 4, 4, 1.25, 0.95
local ZOOM, TOP, CLIMB = 0.58, 56, 0.65 -- (its bar at the middle; a number's climb less than its size, so it's gone before the top)
local function StepsFor(view)
	local id = view.r
	if view.t == "home" then
		if not P.hot then return FIGHT, FIGHT_LAP, FROZEN end
		id = P.hot
	end
	if view.t == "schools" then
		local steps = {}
		for i, each in ipairs(SCHOOLS) do steps[i] = { (i - 1) * NEXT, each, nil, i % 2 == 0 and 2.5 or 0 } end
		return steps, #steps * NEXT + 0.2, FROZEN_ONE
	end
	if not id or id == "all" then return FIGHT, FIGHT_LAP, FROZEN end
	local spell = CT.SpellName(id)
	if spell then
		local base, info = CT.SpellBase(spell), CT.SpellInfo(spell) or {}
		local via = base == "pet" and (info.school and CT.SCHOOL_NODE[info.school] or "spell") or nil
		local steps = { { 0, base, via, 0, spell }, { 1.05, CT.CritOf(base), via or base, 2.5, spell }, { 2.6, base, via, 2.5, spell } }
		if info.ticks then steps[4] = { 2.6 + NEXT, base, via, 0, spell, true } end
		return steps, LAP + (info.ticks and NEXT or 0), FROZEN_ONE
	end
	local node = NODE[id]
	if node.crit or node.word then return { { 0, id, node.critOf }, { 1.6, id, node.critOf } }, LAP, FROZEN_ONE end
	if not node.sample then
		local steps = {}
		for i, child in ipairs(node.children) do steps[i] = { (i - 1) * NEXT, child } end
		return steps, math.max(LAP, #steps * NEXT + 0.2), FROZEN_ONE
	end
	return { { 0, id, nil, 0 }, { 1.05, CT.CritOf(id), id, 2.5 }, { 2.6, id, nil, 2.5 }, { 2.65, id } }, LAP, FROZEN_ONE
end
-- One of the two the numbers are on: a figure, its nameplate over its head.
local PLATE_ART = "UI-HUD-CoolDownManager-Bar"
local function Lane(stage, kind, name, bar, set)
	local lane = CreateFrame("Frame", nil, stage)
	lane:SetSize(240, 85)
	lane:SetScale(ZOOM)
	lane:SetFrameLevel(stage:GetFrameLevel() + 10)
	lane.game = ns.MakeGamePlate and ns.MakeGamePlate(lane)
	if lane.game then lane.game:SetPoint("TOP") end
	local drawn = CreateFrame("Frame", nil, lane)
	drawn:SetSize(200, 45)
	drawn:SetPoint("TOP", 0, -14)
	local health = CreateFrame("StatusBar", nil, drawn)
	health:SetSize(200, 18)
	health:SetPoint("BOTTOM")
	health:SetStatusBarTexture(PLATE_ART)
	if C_Texture and C_Texture.GetAtlasInfo and not C_Texture.GetAtlasInfo(PLATE_ART) then
		health:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	end
	health:SetStatusBarColor(bar[1], bar[2], bar[3])
	health:SetMinMaxValues(0, 1)
	health:SetValue(0.72)
	local back = health:CreateTexture(nil, "BACKGROUND")
	back:SetPoint("TOPLEFT", -1, 1)
	back:SetPoint("BOTTOMRIGHT", 1, -1)
	back:SetColorTexture(0, 0, 0, 0.75)
	local words = drawn:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	words:SetPoint("BOTTOM", health, "TOP", 0, 4)
	words:SetText(name)
	words.searchSkip = true
	lane.drawn = drawn
	-- (All of it in the frame, the stage's edge cutting it at the waist. The camera on its face cut it at the frame's
	-- sides, and a gnoll's head sways out: run qacde's five steps.)
	lane.figure = P.Figure(156, 130, set)
	function lane:Dress()
		local live = self.game and ns.GamePlateReady(self.game)
		self.drawn:SetShown(not live)
		if self.game then self.game:SetShown(live and true or false) end
		if live then
			local look = ns.PlateRowLookFor and ns.PlateRowLookFor("others") or nil
			if ns.PlateNameLook then ns.PlateNameLook(self.game.UnitFrame.name, look) end
			ns.SetGamePlateUnit(self.game, kind, name)
			ns.SetGamePlateLevel(self.game, not (look and look.level == false))
			ns.SetGamePlateStates(self.game, {})
			if ns.StylePlateBar then ns.StylePlateBar(self.game, look) end
		end
		self.plate = live and self.game or self
	end
	function lane:Put(x)
		self:ClearAllPoints()
		self:SetPoint("TOP", stage, "TOP", x / ZOOM, -TOP / ZOOM)
		self.figure:ClearAllPoints()
		self.figure:SetPoint("TOP", stage, "TOP", x, -97)
	end
	return lane
end
local function MakeStage(_, stage)
	-- (A gnoll and yourself for a friend: a model by its display, no creature of the game's asked for.)
	P.foe = Lane(stage, "hostile", L["Gnoll Brute"], { 0.85, 0.12, 0.1 }, function(model)
		model:SetDisplayInfo(384)
		model:SetFacing(-0.35)
	end)
	P.friend = Lane(stage, "friendly", UnitName("player") or L["Player"], { 0.1, 0.75, 0.15 }, function(model)
		model:SetUnit("player")
		model:SetFacing(0.35)
	end)
	local layer = CreateFrame("Frame", nil, stage)
	layer:SetAllPoints(stage)
	layer:SetFrameLevel(stage:GetFrameLevel() + 40)
	if layer.SetClipsChildren then layer:SetClipsChildren(true) end
	layer.layoutSkip = true -- (its numbers fly over the stage, not laid out)
	layer.now, layer.climb = 0, CLIMB
	P.layer = layer
	local shown, run = {}, { steps = FIGHT, lap = FIGHT_LAP, at = 0, i = 1 }
	P.run = run
	local function Hit(step)
		local id, spell = step[2], step[5]
		if spell == true then spell = Spells()[1] ~= nil and Has(Spells(), "Shadow Bolt") and "Shadow Bolt" or nil end
		local kind = CT.Kind(id)
		local plain = not P.On() or Value(BY[kind]) == "game"
		if not plain and (Value(BY[kind]) == "none" or spell and not CT.SpellShows(spell)) then return end
		local lane = kind == "heal" and P.friend or P.foe
		if not lane:IsShown() then return end
		CT.plain = plain or nil
		local ok, err = pcall(ns.CombatTextSample, lane.plate, id, layer, step[3], step[4], not plain and spell or nil, step[6])
		CT.plain = nil
		if not ok then error(err, 0) end
	end
	function P.Advance(elapsed)
		layer.now = layer.now + elapsed
		run.at = run.at + elapsed
		while run.steps[run.i] and run.at >= run.steps[run.i][1] do
			run.i = run.i + 1
			Hit(run.steps[run.i - 1])
		end
		if run.at >= run.lap then run.at, run.i = 0, 1 end
		P.Figures(shown)
	end
	function P.Clear() ns.CombatTextClear(layer) end
	function P.Restart()
		if not stage:IsVisible() then return end
		ns.CombatTextClear(layer)
		local view = P.View()
		layer.zoom = ZOOM * layer:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local steps, lap, still = StepsFor(view)
		run.steps, run.lap = steps, lap
		run.at, run.i = 0, 1
		local at = view.t == "home" and P.hot or view.r
		local heal = at and at ~= "all" and KindOf(at) == "heal"
		local both = view.t == "home" and not P.hot
		P.friend:SetShown(both or heal or view.t == "home")
		P.foe:SetShown(both or not heal or view.t == "home")
		P.friend:Put(view.t == "home" and -150 or 0)
		P.foe:Put(view.t == "home" and 95 or 0)
		shown[P.friend.figure], shown[P.foe.figure] = P.friend:IsShown(), P.foe:IsShown()
		P.friend:Dress()
		P.foe:Dress()
		P.halt = not (P.playing and P.On())
		-- (Stopped, or off: one moment of it. Playing: the whole fight a little in, not an empty stage.)
		local to = P.halt and still or both and 0.9 or 0
		P.With(function()
			P.Advance(0)
			while run.at < to - 0.001 do
				local step = run.steps[run.i]
				P.Advance(math.max(0, math.min(to, step and step[1] or to) - run.at))
				ns.CombatTextStep()
			end
		end)
	end
	function P.Under()
		local number = ns.CombatTextUnder(layer)
		if number then return "node", number.spell and CT.SpellId(number.spell) or number.id end
	end
end

local ALL_VIEWS = { "shown", "text", "place", "motion" }
P = T.New({ page = "Combat Text Style", title = "Combat Text Style", name = "Combat Text", key = "combatTextStyle", frame = "ct", card = YouCard,
	intro = "Shows damage and healing numbers of our own in place of the game's.",
	switchTip = "Turns this page's combat text on or off.", tip = "You may see other people's damage as your own.",
	views = V, stage = MakeStage,
	-- (A spell's page, its spell taken off the list: Undo, another profile.)
	gone = function(view)
		local spell = view.r and CT.SpellName(view.r)
		return spell ~= nil and CT.SpellInfo(spell) == nil
	end,
	record = function(One)
		for _, key in ipairs({ "combatTextNumbers", "hideWorldText", "combatTextKeepLast", CT.SPELLS_TAB, BY.damage, BY.heal, BY.pet,
			CT.Key("all", "Together"), CT.Key("all", "Tags"), CT.Key("all", "Numbers") }) do One(key) end
		for _, setting in ipairs(CT.LOOK_SETTINGS) do One(CT.Key("all", setting)) end
		for _, node in ipairs(NODES) do One(ShowKey(node.id)) end
	end,
	reset = function()
		for _, node in ipairs(NODES) do if node.id ~= "all" then CT.Reset(node.id) end end
		ns.ResetCombatTextSpells()
		if RestartPending() then ns.ShowPopup("CINEMATIC_WORLD_TEXT_RESTART") else ns.HidePopup("CINEMATIC_WORLD_TEXT_RESTART") end
	end,
	stands = function(Stand)
		for _, view in ipairs(ALL_VIEWS) do
			for _, row in ipairs(ROWS[view]("all")) do
				Stand(L[TITLE[view]] .. " > " .. L[row.l], row.key, view, view ~= "shown" and "all" or nil)
			end
		end
		Stand(L["Spell colors"], nil, "schools")
		Stand(L["Your spells"], CT.SPELLS_TAB, "spells")
		Stand(L["Add a spell"], nil, "add")
		for _, node in ipairs(NODES) do
			if node.id ~= "all" and node.id ~= "damage" then
				Stand(Full(node.id), node.word and CT.Key(node.id, "Word") or CT.Key(node.id, "R"), "node", node.id)
				Stand(Full(node.id) .. " > " .. L["Size"], CT.Key(node.id, "Size"), "node", node.id)
			end
		end
	end,
})
ns.combatTextPage = P
P.ROWS, P.V, P.Owns, P.TitleOf, P.SCHOOLS = ROWS, V, Owns, TitleOf, SCHOOLS
ns.CreateCombatTextStylePanel = P.Create
end) -- (ns.Module "style")
