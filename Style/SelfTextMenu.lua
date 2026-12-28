-- Cinematic: Interface > Combat Text > Text on You, one page (the mock the user OK'd 2026-12-25,
-- Tools/combat-text-one-page-mock.src.html), WoW Forever only. You from behind on top, the game's text about you round
-- you in your look; under it the look every kind shares and each kind, or the one thing you opened, with Back.
-- The texts: Style/SelfTextStyle.lua; the quick looks and positions: Style/SelfTextPage.lua; the page's scaffold:
-- Style/TextPageKit.lua.
-- Cost: a view's frames made the first time it's opened; the stage plays only while the page is up.
local _, ns = ...
ns.Module("style", function()
if ns.isRetail then return end -- (every test of it ran on WoW Forever: no page, no icon on retail)
local K, T, LOOKS, SPOTS = ns.RowKit, ns.TextPageKit, ns.SELF_TEXT_LOOKS, ns.SELF_TEXT_POSITIONS
if not (K and T and LOOKS and ns.SelfTextNewBoard) then return end
local L, C = ns.L, ns.Studio.C
local Raw, Value, DB, Words, NameIn = T.Raw, T.Value, T.DB, T.Words, T.NameIn
local HEAD, PART_H, TITLE_H = K.HEAD, K.PART_H, K.TITLE_H
local GROUPS, PARTS = ns.SELF_TEXT_GROUPS, ns.SELF_TEXT_PARTS
local FIRST = 7 -- (kinds on the first page at most; the rest under More)
local GROUP = {}
for _, group in ipairs(GROUPS) do GROUP[group.id] = group end
local P

local function Key(id, part) return "selfText_" .. id .. part end
local function Part(id, part)
	local value = DB()[Key(id, part)]
	if value == nil then value = ns.DEFAULTS[Key(id, part)] end
	return value
end
-- (A color "off", from before 2026-11-21, is hidden too.)
local function On(id) return Part(id, "Show") ~= false and Part(id, "Color") ~= "off" end
local function MoveOf(id)
	local own = Part(id, "Motion")
	return own ~= "general" and own or Value("selfTextMotion")
end
-- Whether any text moves by ours: the settings the game's own motion leaves out show only then.
local function AnyOurs()
	if Value("selfTextMotion") ~= "game" then return true end
	for _, group in ipairs(GROUPS) do if MoveOf(group.id) ~= "game" then return true end end
	return false
end
local OWN = {}
for _, part in ipairs(PARTS) do if part ~= "Show" then OWN[#OWN + 1] = part end end
local function Owns(ids, parts)
	for _, id in ipairs(ids) do
		for _, part in ipairs(parts or OWN) do
			if (part ~= "R" and part ~= "G" and part ~= "B" or Part(id, "Color") == "custom")
				and not K.Same(Part(id, part), ns.DEFAULTS[Key(id, part)]) then return true end
		end
	end
	return false
end
local function Clears(ids, parts)
	local list = {}
	for _, id in ipairs(ids) do
		for _, part in ipairs(parts or OWN) do list[#list + 1] = { Raw(Key(id, part)), ns.DEFAULTS[Key(id, part)] } end
	end
	return list
end

-- Rows ----------------------------------------------------------------------------------------------------
local WHO = { { "ours", "Ours" }, { "game", "The game's" }, { "none", "None" } }
local EDGES = { { "game", "The game's" }, { "both", "Edge and shadow" }, { "edge", "Dark edge" }, { "none", "None" } }
local MOVES = { { "game", "The game's" }, { "up", "Up" }, { "down", "Down" }, { "arc", "Arc" }, { "pop", "Pop" } }
local SIDES = { { "general", "Default" }, { "over", "Over you" }, { "left", "Left" }, { "right", "Right" } }
local SOUNDS = { { "none", "None" }, { "tick", "Tick" }, { "ping", "Ping" }, { "alarm", "Alarm" } }
local OWN_MOVES = { { "general", "Default" } }
for _, move in ipairs(MOVES) do OWN_MOVES[#OWN_MOVES + 1] = move end
local function Say(list) return function() return Words(list) end end
local function Plain(t, l, key, more)
	more = more or {}
	more.t, more.l = t, l
	return T.Plain(key, more)
end
local function Percent(l, key, min, max, step, has)
	return Plain("slide", l, key, { min = min / 100, max = max / 100, step = step / 100, scale = 100, unit = "%", has = has })
end
local function Switch(l, key, has) return Plain("sw", l, key, { yes = true, no = false, has = has }) end
-- One part of a kind's look; the same as it starts is none of its own.
local function Mine(t, l, id, part, more)
	local row = more or {}
	row.t, row.l, row.key = t, l, Key(id, part)
	row.get = row.get or function() return Part(id, part) end
	row.write = row.write or function(value) return { { Raw(Key(id, part)), value } } end
	row.def = row.def or function() return ns.DEFAULTS[Key(id, part)] end
	row.own = function() return Owns({ id }, { part }) end
	row.clear = function() return Clears({ id }, { part }) end
	return row
end
local ROWS = {
	shown = function() return { Plain("seg", "Who draws it", "selfTextBy", { options = Say(WHO) }) } end,
	text = function()
		return { Percent("Size", "selfTextSize", 50, 300, 5), Percent("Crit size", "selfTextCrit", 100, 300, 10, AnyOurs),
			Plain("sel", "Font", "selfTextFont", { options = function() return T.Fonts() end }),
			Plain("sel", "Edge", "selfTextEdge", { options = Say(EDGES) }),
			Percent("Shadow", "selfTextShadow", 0, 100, 5, function()
				local edge = Value("selfTextEdge")
				return edge == "game" or edge == "both"
			end) }
	end,
	place = function()
		return { Plain("slide", "Height", "selfTextHeight", { min = -300, max = 300, step = 5 }),
			Plain("slide", "Across", "selfTextAcross", { min = -300, max = 300, step = 5 }),
			Switch("Follow the Shoulder Cam", "selfTextFollow") }
	end,
	motion = function()
		return { Plain("sel", "Moves", "selfTextMotion", { options = Say(MOVES) }),
			Plain("slide", "Time on screen", "selfTextLife", { min = 0.6, max = 4, step = 0.1, unit = "s", has = AnyOurs }),
			Percent("Fades from", "selfTextFade", 20, 95, 5, AnyOurs), Switch("Crits stay", "selfTextSticky", AnyOurs),
			Switch("Merge repeats", "selfTextMerge"),
			Plain("slide", "At most", "selfTextMost", { min = 5, max = 40, step = 1 }) }
	end,
	kind = function(id)
		local group = GROUP[id]
		local color = Mine("col", "Color", id, "Color", { lead = { "game" }, leadColor = function() return group.color end,
			get = function()
				if Part(id, "Color") ~= "custom" then return "game" end
				return { Part(id, "R"), Part(id, "G"), Part(id, "B") }
			end,
			write = function(value)
				if type(value) ~= "table" then return { { Raw(Key(id, "Color")), "game" } } end
				return { { Raw(Key(id, "Color")), "custom" }, { Raw(Key(id, "R")), value[1] }, { Raw(Key(id, "G")), value[2] }, { Raw(Key(id, "B")), value[3] } }
			end })
		return { color, Mine("slide", "Size", id, "Size", { min = 0.5, max = 2.5, step = 0.05, scale = 100, unit = "%" }),
			-- (0: as every kind's.)
			Mine("slide", "Crit size", id, "Crit", { min = 1, max = 3, step = 0.1, scale = 100, unit = "%",
				has = function() return group.crit and MoveOf(id) ~= "game" end,
				get = function()
					local own = tonumber(Part(id, "Crit")) or 0
					return own ~= 0 and own or Value("selfTextCrit")
				end,
				def = function() return Value("selfTextCrit") end,
				write = function(value) return { { Raw(Key(id, "Crit")), K.Same(value, Value("selfTextCrit")) and 0 or value } } end }),
			Mine("sel", "Font", id, "Font", { options = function() return T.Fonts("general") end }),
			Mine("sel", "Side", id, "Side", { options = Say(SIDES) }), Mine("sel", "Moves", id, "Motion", { options = Say(OWN_MOVES) }),
			Mine("seg", "Sound", id, "Sound", { options = Say(SOUNDS) }) }
	end,
}

-- Quick looks and places: each sets its few at once.
local LOOK_KEYS = { font = "selfTextFont", edge = "selfTextEdge", size = "selfTextSize", crit = "selfTextCrit", motion = "selfTextMotion" }
local function LookWrites(look)
	local list = { { Raw("selfTextLook"), look.id } }
	for part, key in pairs(LOOK_KEYS) do list[#list + 1] = { Raw(key), look[part] } end
	return list
end
local function LookOn(look)
	for part, key in pairs(LOOK_KEYS) do if not K.Same(Value(key), look[part]) then return false end end
	return true
end
local function SpotWrites(spot) return { { Raw("selfTextSide"), spot.side }, { Raw("selfTextHeight"), spot.height }, { Raw("selfTextAcross"), 0 } } end
local function SpotOn(spot)
	return Value("selfTextSide") == spot.side and Value("selfTextHeight") == spot.height and Value("selfTextAcross") == 0
end
local function OnName(list, is)
	for _, each in ipairs(list) do if is(each) then return each.label end end
end
-- The quick look that's on, else the font and its size.
local function TextSum()
	local size = tonumber(Value("selfTextSize")) or 1
	return OnName(LOOKS, LookOn) or NameIn(T.Fonts(), Value("selfTextFont"))
		.. (not K.Same(size, 1) and ", " .. math.floor(size * 100 + 0.5) .. " %" or "")
end
-- Five of them side by side; pointed at, the stage shows it.
local function Cards(box, words, list, writes, is, picture)
	local cards = {}
	local w = math.floor((K.WIDTH - 16) / #list)
	for i, each in ipairs(list) do
		local b = CreateFrame("Button", nil, box)
		b:SetSize(w - 4, 96)
		b:SetPoint("TOPLEFT", 8 + (i - 1) * w + 2, -8)
		b.words = K.Text(b, K.WORD_FONT, each.label, "BOTTOM", 0)
		b.words:SetPoint("BOTTOM", 0, 8)
		if b.words:GetStringWidth() > w - 12 then b.words:SetWidth(w - 12) end
		b.paint = picture(b, each)
		function b:Paint()
			local on = is(each)
			ns.RoundBox(self, { 0, 0, 0, 0 }, on and { 1, 0.82, 0 } or { 0, 0, 0, 0 }, 8)
			self.words:SetTextColor(on and 1 or 0.72, on and 0.82 or 0.72, on and 0 or 0.73)
		end
		b:SetScript("OnClick", function() P.Write(L[words] .. " > " .. each.label, writes(each)) end)
		b:SetScript("OnEnter", function(self)
			self.words:SetTextColor(1, 0.82, 0)
			P.Peek(writes(each))
		end)
		b:SetScript("OnLeave", function(self)
			self:Paint()
			P.Peek(nil)
		end)
		cards[i] = b
	end
	return cards
end
local function LookPicture(b, look)
	local t = b:CreateFontString(nil, "OVERLAY")
	t:SetPoint("CENTER", 0, 12)
	local file = look.font ~= "game" and ns.StyleFontFile(look.font) or ns.SelfTextFontFile and ns.SelfTextFontFile() or _G.STANDARD_TEXT_FONT
	ns.SetTextFont(t, file, 26 * look.size, (look.edge == "edge" or look.edge == "both") and "OUTLINE" or "")
	t:SetText("-26")
	t:SetTextColor(1, 0.2, 0.2)
	if look.edge == "game" or look.edge == "both" then
		t:SetShadowOffset(1.5, -1.5)
		t:SetShadowColor(0, 0, 0, 0.9)
	end
	t.searchSkip = true
end
-- (You, and where heals, damage and the rest go: -1 left, 0 over you, 1 right.)
local PIC = { { 0.1, 1, 0.1 }, { 1, 0.15, 0.15 }, { 1, 0.82, 0 } }
local function SpotPicture(b, spot)
	local head = K.Dot(b, 11)
	head:SetPoint("CENTER", 0, -2)
	head:SetVertexColor(0.5, 0.5, 0.53)
	local body = CreateFrame("Frame", nil, b)
	body:SetSize(22, 18)
	body:SetPoint("TOP", head, "BOTTOM", 0, 0)
	ns.RoundBox(body, { 0.5, 0.5, 0.53 }, { 0.5, 0.5, 0.53 }, 6)
	body:EnableMouse(false)
	for i, side in ipairs(spot.pic) do
		local bar = CreateFrame("Frame", nil, b)
		bar:SetSize(20, 4)
		bar:SetPoint("CENTER", side * 34, (spot.lift and 26 or 10) + (i - 1) * 6)
		ns.RoundBox(bar, PIC[i], PIC[i], 2)
		bar:EnableMouse(false)
	end
end

-- The pages under the stage ---------------------------------------------------------------------------------
local V = {}
local function OffInGame(id) return ns.SelfTextGameTick and ns.SelfTextGameTick(id) == "off" end
-- The kinds your game makes, on the first page; under More: the ones off in the game, and Anything else.
local function Kinds()
	local main, rest = {}, {}
	for _, group in ipairs(GROUPS) do
		local list = #main < FIRST and group.id ~= "other" and not OffInGame(group.id) and main or rest
		list[#list + 1] = group.id
	end
	return main, rest
end
local function KindWrites(id, on)
	local list = { { Raw(Key(id, "Show")), on } }
	if on and Part(id, "Color") == "off" then list[2] = { Raw(Key(id, "Color")), "game" } end
	return list
end
local function KindLine(id, dead)
	-- (One the game doesn't make: no switch of ours to flip on its line, it says so in its place.)
	local label, off = GROUP[id].label, OffInGame(id)
	return { name = label, to = "kind", r = id, key = Key(id, "Show"), on = On(id), dead = dead, hot = id,
		sum = off and L["Off in the game"] or nil, short = L["Off"], sumRoom = 100, own = Owns({ id }), clear = function() return Clears({ id }) end,
		set = not off and function(on) P.Write(label .. " > " .. (on and L["On"] or L["Off"]), KindWrites(id, on)) end or nil,
		holds = function(at) return at == id end }
end
local function Dead() return Value("selfTextBy") ~= "ours" end
function V.home(_, page)
	page.box = K.Box(page, HEAD, 10)
	K.Title(page.box, 0, L["Look"])
	K.Title(page.box, K.COL_X, L["Change it for"])
	page.looks = P.Lines(K.Column(page.box, TITLE_H, 4 * PART_H, 0, K.COL_W), function()
		local dead = Dead()
		return { { name = L["Text"], to = "text", sum = TextSum(), dead = dead },
			{ name = L["Place"], to = "place", sum = OnName(SPOTS, SpotOn) or L["Your own"], dead = dead },
			{ name = L["Motion"], to = "motion", sum = NameIn(Words(MOVES), Value("selfTextMotion")), dead = dead },
			{ name = L["Shown"], to = "shown", sum = NameIn(Words(WHO), Value("selfTextBy")) } }
	end)
	page.parts = P.Lines(K.Column(page.box, TITLE_H, (FIRST + 1) * PART_H, K.COL_X, K.COL_W), function()
		local list, dead, main, rest = {}, Dead(), Kinds()
		for i, id in ipairs(main) do list[i] = KindLine(id, dead) end
		list[#list + 1] = { name = L["More"], to = "kinds", dead = dead, hot = "kinds", own = Owns(rest), clear = function() return Clears(rest) end,
			holds = function(at)
				for _, id in ipairs(rest) do if id == at then return true end end
			end }
		return list
	end)
	function page.Refresh()
		page.head:Set(L["Text on You"])
		page.box:SetHeight(TITLE_H + math.max(page.looks.Refresh(), page.parts.Refresh()) + 2)
	end
end
local TITLE = { shown = "Shown", text = "Text", place = "Place", motion = "Motion", kinds = "More" }
local function TitleOf(view)
	if view.t == "kind" then return GROUP[view.r].label end
	return L[TITLE[view.t]]
end
for _, which in ipairs({ "motion", "kind" }) do
	V[which] = function(_, page, view)
		local box = K.Box(page, HEAD, 10)
		local id = view.r
		local Draw = P.Rows(box, 0, ROWS[which](id))
		function page:Refresh()
			self.head:Set(TitleOf(view), id and On(id) or nil, id and OffInGame(id) and L["Off in the game"] or "")
			if id then
				self.head.onSwitch = function(on) P.Write(TitleOf(view) .. " > " .. (on and L["On"] or L["Off"]), KindWrites(id, on)) end
				self.head.switch:SetValue(On(id))
				self.head.switch:Show()
			end
			box:SetHeight(Draw())
		end
	end
end
function V.shown(_, page)
	local box = K.Box(page, HEAD, 10)
	local Draw = P.Rows(box, 0, ROWS.shown())
	-- Show in: the default row ([[default-show-in-row]]).
	local host = CreateFrame("Frame", nil, box)
	host:SetSize(K.WIDTH - 8, ns.GRID_KIT.headingHeight + 24 + 20)
	host:SetPoint("TOPLEFT", 4, -K.ROW_H - 8)
	host.recordAs = P.content
	local top = CreateFrame("Frame", nil, host)
	top:SetSize(1, 1)
	top:SetPoint("TOPLEFT", 10, -2)
	ns.ShowTable(host, top, { opts = { anyFight = true, quiet = true }, underHeader = true, labelWidth = 146,
		{ key = ns.SELF_TEXT_ROW, label = L["Text on You"], alwaysKey = "selfTextAlways",
			alwaysOn = function() return DB().selfTextAlways ~= false end,
			setAlways = function(value)
				DB().selfTextAlways = value
				ns.RefreshSelfTextStyle()
			end,
			alwaysTip = L["Shows everywhere, so the other columns don't change anything."],
			apply = function() ns.RefreshSelfTextStyle() end } }, L["Text on You"])
	page.showIn = host
	function page:Refresh()
		self.head:Set(TitleOf({ t = "shown" }))
		box:SetHeight(Draw() + 8 + host:GetHeight())
	end
end
-- Five to pick from on top, its own rows under them.
local function CardPage(which, words, list, writes, is, picture)
	V[which] = function(_, page)
		local box = K.Box(page, HEAD, 10)
		page.cards = Cards(box, words, list, writes, is, picture)
		local Draw = P.Rows(box, 112, ROWS[which]())
		function page:Refresh()
			self.head:Set(TitleOf({ t = which }))
			for _, card in ipairs(self.cards) do card:Paint() end
			box:SetHeight(112 + Draw())
		end
	end
end
CardPage("text", "Quick looks", LOOKS, LookWrites, LookOn, LookPicture)
CardPage("place", "Place", SPOTS, SpotWrites, SpotOn, SpotPicture)
function V.kinds(_, page)
	local box = K.Box(page, HEAD, 10)
	local lines = P.Lines(box, function()
		local list = {}
		for i, id in ipairs((select(2, Kinds()))) do list[i] = KindLine(id) list[i].hot = nil end
		return list
	end)
	function page:Refresh()
		self.head:Set(TitleOf({ t = "kinds" }))
		box:SetHeight(lines.Refresh())
	end
end

-- The stage: you, from behind, the texts round you ----------------------------------------------------------
local MIX = { { "-26", "damage" }, { "+120", "heal" }, { "Dodge", "miss" }, { "-31", "damage" }, { "-74", "damage", true },
	{ "+20 Mana", "power" }, { "<2 Combo Points>", "combo" }, { "-18", "damage" }, { "<Demon Skin>", "aura" },
	{ "Overpower!", "alert" }, { "+412", "heal", true }, { "-22", "damage" }, { "-22", "damage" }, { "Absorb", "shield" },
	{ "Mana Low", "low" }, { "+64", "heal" }, { "+Combat", "combat" } }
local EVERY, FROZEN = 0.38, 1.7
-- Longer between texts where they'd be on each other, so each can be read: an arc falls back through the next one, and
-- the game's crits stay where they are, the next text climbing through them.
local EVERY_OF, CRIT_MORE, GAME_AFTER = { game = 0.5, arc = 1, pop = 0.6 }, 0.35, 1.75
local ZOOM, RISE = 0.72, 0.55 -- (its way up closer together than its size, so all of it fits)
local LIFT, OVER = -30 / RISE, -61 / ZOOM
local function MakeStage(_, stage)
	P.over1 = true
	local function YouX() return P.over1 and Value("selfTextFollow") ~= false and OVER or 0 end
	P.YouX = YouX
	local you = P.Figure(230, 250, function(model)
		model:SetUnit("player")
		model:SetFacing(math.pi)
	end)
	P.you = you
	local clip = CreateFrame("ScrollFrame", nil, stage) -- (cut at the stage's edges)
	clip:SetAllPoints(stage)
	clip:SetFrameLevel(stage:GetFrameLevel() + 20)
	clip.layoutSkip = true
	local layer = CreateFrame("Frame", nil, clip)
	layer:SetSize(K.WIDTH, T.STAGE)
	clip:SetScrollChild(layer)
	layer.layoutSkip = true
	local board = ns.SelfTextNewBoard(layer, layer, ZOOM, YouX, LIFT)
	board.now, board.up, board.gameUp, board.gameLift, board.middleY = 0, RISE, 0.4, -28, LIFT
	P.board = board
	local shown, pool, run = { [you] = true }, {}, { next = 0, n = 0 }
	P.run = run
	local function Fill(view)
		for i = #pool, 1, -1 do pool[i] = nil end
		local id = view.t == "home" and P.hot or view.t == "kind" and view.r
		if id == "kinds" or view.t == "kinds" then
			for _, each in ipairs((select(2, Kinds()))) do pool[#pool + 1] = { GROUP[each].sample, each } end
		elseif id then
			local group = GROUP[id]
			pool[1] = { group.sample, id }
			if group.critSample then pool[2] = { group.critSample, id, true } end
			pool[#pool + 1] = { group.sample, id }
		else
			for _, each in ipairs(MIX) do if not P.On() or On(each[2]) and not OffInGame(each[2]) then pool[#pool + 1] = each end end
		end
	end
	-- How long till the next text, after this one.
	local function Wait(each, after)
		if not P.On() or Value("selfTextBy") ~= "ours" then return EVERY end
		local move = MoveOf(each[2])
		if each[3] and move == "game" then return GAME_AFTER end
		return (EVERY_OF[move] or EVERY) + ((each[3] or after[3]) and EVERY_OF[move] and CRIT_MORE or 0)
	end
	function P.Advance(elapsed)
		board.now = board.now + elapsed
		run.next = run.next - elapsed
		if run.next <= 0 and #pool > 0 then
			run.n = run.n % #pool + 1
			run.next = run.next + Wait(pool[run.n], pool[run.n % #pool + 1])
			local each, by = pool[run.n], P.On() and Value("selfTextBy") or "game"
			if by == "game" then ns.SelfTextGameSample(each[1], each[2], board)
			elseif by == "ours" then ns.SelfTextSample(each[1], each[2], each[3], board) end
		end
		board.Update(board, elapsed)
		P.Figures(shown)
	end
	function P.Clear() board.Clear(board) end
	local function PlaceMark()
		if not P.mark1 then return end
		local side = ns.SelfTextSideOf("damage", YouX())
		P.mark1:ClearAllPoints()
		P.mark1:SetPoint("CENTER", stage, "CENTER", (YouX() + side * ns.SELF_TEXT_SIDE + Value("selfTextAcross")) * ZOOM,
			math.max(-84, math.min(84, -30 + Value("selfTextHeight") * RISE)))
	end
	function P.Restart()
		if not stage:IsVisible() then return end
		board.Clear(board)
		local view = P.View()
		you:ClearAllPoints()
		you:SetPoint("TOP", stage, "TOP", P.over1 and -61 or 0, -34)
		board.youX = nil
		run.next, run.n = 0, 0
		P.halt = not (P.playing and P.On())
		Fill(view)
		local placing = view.t == "place" and P.On()
		for _, each in ipairs(P.placing or {}) do each:SetShown(placing) end
		if P.mark1 then P.mark1:SetShown(placing and Value("selfTextBy") == "ours") end
		local to = P.halt and FROZEN or view.t == "home" and not P.hot and 0.9 or 0
		P.With(function()
			PlaceMark()
			P.Advance(0)
			for _ = 1, to / 0.05 do P.Advance(0.05) end
		end)
	end
	function P.Under()
		for i = #board.live, 1, -1 do
			local text = board.live[i]
			if text:IsMouseOver(3, -3, -3, 3) then return "kind", text.group end
		end
	end
end
-- What Place has on the stage: the gold mark to drag, where the camera is, a try at your real spot.
local function Corners()
	local stage = P.stage
	local cams = { { value = true, text = L["Over shoulder"] }, { value = false, text = L["Behind you"] } }
	local cam = K.Picker(P.over, function(self)
		C.OpenList(self, cams, P.over1, function(over)
			P.over1 = over
			P.Draw()
		end)
	end, "GameFontHighlightSmall")
	cam:SetPoint("BOTTOMRIGHT", -12, 4)
	local real
	real = P.Corner(L["Play on screen"], "BOTTOMLEFT", 10, function()
		if P.realUntil and GetTime() < P.realUntil then return end
		P.realUntil = GetTime() + 4
		real:Say(L["Playing..."])
		local panel = _G.SettingsPanel
		local faded = panel and not InCombatLockdown() and pcall(panel.SetAlpha, panel, 0.12)
		for index, sample in ipairs(MIX) do
			C_Timer.After((index - 1) * 0.2, function() ns.SelfTextSample(sample[1], sample[2], sample[3]) end)
		end
		C_Timer.After(4, function()
			if faded then pcall(panel.SetAlpha, panel, 1) end
			real:Say(L["Play on screen"])
		end)
	end)
	P.placing, P.cam, P.real = { cam, real }, cam, real
	local Restart = P.Restart
	function P.Restart()
		cam:SetWords(P.over1 and L["Over shoulder"] or L["Behind you"])
		Restart()
	end
	-- (Dragged: Height and Across, by fives; right-click puts them back.)
	local mark = CreateFrame("Button", nil, P.over)
	mark:SetSize(20, 20)
	local ring = K.Dot(mark, 16)
	ring:SetPoint("CENTER")
	ring:SetVertexColor(1, 0.82, 0)
	local hole = K.Dot(mark, 9, "OVERLAY")
	hole:SetPoint("CENTER")
	hole:SetVertexColor(0.05, 0.05, 0.05)
	mark:RegisterForDrag("LeftButton")
	mark:RegisterForClicks("RightButtonUp")
	C.Tip(mark, L["Drag to move the texts; right-click to put them back."])
	P.mark1 = mark
	local function Snap(v) return math.max(-300, math.min(300, math.floor(v / 5 + 0.5) * 5)) end
	local function To(dx, dy, from) -- (pixels of the stage)
		return { { Raw("selfTextHeight"), Snap(from.height + dy / RISE) }, { Raw("selfTextAcross"), Snap(from.across + dx / ZOOM) } }
	end
	function P.Drop(list) P.Write(L["Place"] .. " > " .. L["Your own"], list) end
	P.DragTo = To
	local from
	mark:SetScript("OnClick", function(_, button)
		if button == "RightButton" then
			P.Write(L["Place"] .. " > " .. L["Default"], { { Raw("selfTextHeight"), 0 }, { Raw("selfTextAcross"), 0 } })
		end
	end)
	mark:SetScript("OnDragStart", function(self)
		local x, y = GetCursorPosition()
		from = { x = x, y = y, scale = stage:GetEffectiveScale(), height = Value("selfTextHeight"), across = Value("selfTextAcross") }
		ns.SetOnUpdate(self, function()
			local nx, ny = GetCursorPosition()
			local list = To((nx - from.x) / from.scale, (ny - from.y) / from.scale, from)
			if from.last and from.last[1] == list[1][2] and from.last[2] == list[2][2] then return end
			from.last = { list[1][2], list[2][2] }
			P.Peek(list)
		end)
	end)
	mark:SetScript("OnDragStop", function(self)
		ns.SetOnUpdate(self, nil)
		local list = P.peek
		if list then P.Drop(list) end
	end)
	mark:SetScript("OnHide", function(self) ns.SetOnUpdate(self, nil) end)
end

P = T.New({ page = "Self Text Style", title = "Text on You Style", name = "Text on You", key = "selfTextStyle", frame = "self",
	back = "Combat Text Style",
	intro = "Your floating combat text, drawn beside you, with its own look for each kind.",
	switchTip = "Turns this page's text on or off.", tip = "Copies the game's own combat text; a game patch can change how it's made.",
	views = V, stage = MakeStage, corners = Corners,
	record = function(One)
		for _, key in ipairs({ "selfTextBy", "selfTextAlways", "selfTextSide", "selfTextFollow", "selfTextHeight", "selfTextAcross", "selfTextFont",
			"selfTextEdge", "selfTextSize", "selfTextCrit", "selfTextShadow", "selfTextMotion", "selfTextLife", "selfTextFade", "selfTextSticky",
			"selfTextMerge", "selfTextMost", "selfTextLook" }) do One(key) end
		for _, group in ipairs(GROUPS) do for _, part in ipairs(PARTS) do One(Key(group.id, part)) end end
	end,
	stands = function(Stand)
		Stand(L["Quick looks"], "selfTextLook", "text")
		for _, view in ipairs({ "shown", "text", "place", "motion" }) do
			for _, row in ipairs(ROWS[view]()) do
				Stand(L[TITLE[view]] .. " > " .. L[row.l], row.key, view)
			end
		end
		Stand(L["Side"], "selfTextSide", "place")
		for _, group in ipairs(GROUPS) do
			for _, row in ipairs(ROWS.kind(group.id)) do Stand(group.label .. " > " .. L[row.l], row.key, "kind", group.id) end
		end
	end,
})
ns.selfTextMenu = P
-- (Its card on Combat Text: the look in use, or who draws it if not us.)
function P.Sum()
	local by = Value("selfTextBy")
	return by == "ours" and TextSum() or NameIn(Words(WHO), by)
end
P.ROWS, P.V, P.Owns, P.TitleOf = ROWS, V, Owns, TitleOf
ns.CreateSelfTextStylePanel = P.Create
end) -- (ns.Module "style")
