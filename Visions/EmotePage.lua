-- Emote Vision's settings page (Tools/emote-vision-menu-plan.md, the mock Tools/emote-vision-menu-mock.src.html): the
-- real card stays on top, and under it one of three views: home (the moments in four groups, the look, the place, + More),
-- a moment (where it shows, every emote as chips: gold ones are on the card), the look (the card drawn in each). The
-- card's buttons are clicked to open its moment and dragged to reorder. Lines and cards: UI/CardKit.lua's; the card:
-- EmoteVision.lua's own code (ns.EmoteParts), so what's shown is what you get.
-- Cost: nothing outside the open page. A change draws the picture's card again; a loop runs only while its eye plays,
-- a button is dragged or a row is pointed at. The looks' fifteen cards and the emotes' chips are made the first time
-- they're needed, a few a frame.
local _, ns = ...
ns.Module("visions", function()
local E = ns.EmoteParts
if not (E and ns.CardPage) then return end
local L = ns.L
local W, HEIGHT, HEAD = ns.CARD_WIDTH, 220, 40 -- (the picture, and a view's name under it)
local AT, INNER = 200, 552 -- (where a line's control starts, a card's inside: UI/CardKit.lua's)
local GOLD, NONE = { 1, 0.82, 0, 1 }, { 0, 0, 0, 0 }
local FADE, GONE = 0.3, 0.5 -- (seconds a played card takes to come and to go)
local MOMENT, SAME = E.MOMENT, E.SAME

-- (A group's moments in a word or two; the moment's own page has its whole name.)
local SHORT = { Buff = "Buffs", Res = "Resurrections", Summon = "Summons", Trade = "Trades", Emote = "Emotes", Eyes = "Eyes meet",
	Stalked = "Stalkers", Guild = "Guild", Ally = "Recent allies", Achievement = "Achievements", Duel = "Duels", Join = "Joining",
	Leave = "Leaving", Joined = "You join", Level = "Level ups", Boss = "Bosses", Dungeon = "Dungeons", YouLevel = "Level up",
	Campfire = "Campfire", CampBenefits = "Camp Benefits" }

local function DB() return ns.GetDB() end
local function Changed() ns.RefreshEmoteVision() end
local function Here(moment) return not moment.camp or (ns.HasCampBenefits() and true or false) end

-- A card of the page's own on host, in its middle, as big as wide and tall let it (most: no bigger than this).
-- card.Draw(moment, try, wide, tall, most) lays it out.
local function NewCard(host)
	local own = E.NewCard(host)
	if not own then return nil end
	own.buttonsNow, own.samples = {}, {}
	function own.Draw(moment, try, wide, tall, most)
		local sample = own.samples[moment.id]
		if not sample then
			sample = E.Sample(moment)
			own.samples[moment.id] = sample
		end
		own.buttonsNow = E.Lay(own, sample, E.EmotesFor(moment.id, sample.same), try)
		local width, height = own:GetSize()
		own:SetScale(math.max(0.1, math.min(1, wide / math.max(width, 1), tall / math.max(height, 1)) * most))
		own:ClearAllPoints()
		own:SetPoint("CENTER", host, "CENTER")
		own:Show()
		ns.EmoteDrain(own, 1)
	end
	return own
end

-- The card alone on a stage: Studio's (Style/Studio/Frames/Visions.lua).
function ns.MakeEmoteVisionPreview(parent, width)
	local stage = CreateFrame("Frame", nil, parent)
	stage:SetSize(math.min(width or W, W), 190)
	local own = NewCard(stage)
	if not own then return nil end
	function stage:Refresh() own.Draw(MOMENT.Res, nil, self:GetWidth() - 20, 174, 1) end
	stage:Refresh()
	return stage
end

-- A font's list, Visions Style's first by the font it gives.
local function Fonts()
	local general, list, first = ns.GeneralStyleValue("emoteFont"), {}, nil
	if general ~= nil then
		first = { value = "general", text = ns.SharedStyleSource("emoteFont") .. " (" .. ns.StyleFontName(general) .. ")" }
		list[1] = first
	end
	for _, choice in ipairs(ns.StyleFontChoices()) do
		if first and choice.value == general then first.font = choice.font end
		list[#list + 1] = choice
	end
	return list
end

function ns.CreateEmoteVisionPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Emote Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = spot, title
	kit.PageSwitch(content, "emoteVision", L["Enable Page"], L["Turns all Emote Vision cards on or off."], title, Changed)

	ns.LazyPageBody(canvas, "Emote Vision", function()
	local C = ns.CardColors()
	local view, at = "home", "Res" -- (home, moment or look; the moment on the picture)
	local hover, tryLook -- (a moment's row or a look pointed at: on the picture meanwhile)
	local play -- (the eye playing: { id, since, left })
	local drag -- (a button being moved: { from, to })
	local own, Draw, Go
	local groups = {}
	local spec = { key = "emoteVision", changed = Changed }
	local P = ns.CardPage(kit, canvas, content, spec)
	local function Home() return view == "home" end
	local function InMoment() return view == "moment" end
	local function InLook() return view == "look" end
	local function Is(id) return function() return InMoment() and at == id end end

	local function Shows(moment)
		return Here(moment) and DB()[moment.on] and #E.EmotesFor(moment.id, moment.sample.same) > 0 or false
	end
	local function NextOn(id)
		local from = 0
		for i, moment in ipairs(E.MOMENTS) do if moment.id == id then from = i end end
		for step = 1, #E.MOMENTS do
			local moment = E.MOMENTS[(from + step - 1) % #E.MOMENTS + 1]
			if Shows(moment) then return moment.id end
		end
	end
	local function Save(moment, list)
		DB()[moment.key] = table.concat(list, ",")
		P.Touched()
	end

	-- Small parts -----------------------------------------------------------------------------------------------------
	local function Words(parent, font, point, x, text)
		local words = parent:CreateFontString(nil, "OVERLAY", font)
		words:SetPoint(point, parent, point, x or 0, 0)
		words:SetWordWrap(false)
		words:SetText(text or "")
		words.searchSkip = true
		return words
	end
	local function Lit(frame)
		local over = frame:CreateTexture(nil, "HIGHLIGHT")
		over:SetPoint("TOPLEFT", 2, -2)
		over:SetPoint("BOTTOMRIGHT", -2, 2)
		over:SetColorTexture(1, 1, 1, 0.05)
	end
	-- An eye that comes up on the row (or chip) pointed at, one for all of them. Its host watched while it's up: the
	-- mouse on a switch of the row's is still on the row.
	local function HoverEye(size, tip, onClick, onGone)
		local eye = ns.MakeDemoEye(content, "emote_row", { size = size })
		local host
		local watch = CreateFrame("Frame", nil, content)
		watch:Hide()
		local function Gone()
			local was = host
			host = nil
			watch:Hide()
			eye:Hide()
			if was and onGone then onGone(was) end
		end
		ns.SetOnUpdate(watch, function()
			if not (host and host:IsVisible() and host:IsMouseOver()) then Gone() end
		end)
		eye:SetScript("OnClick", function() if host then onClick(host) end end)
		kit.Tooltip(eye, tip)
		eye:HookScript("OnEnter", function() eye:LookRound() end)
		eye:Hide()
		watch:SetScript("OnHide", function() if host then Gone() end end)
		-- (withEye: false for one with nothing to play.)
		function eye.On(frame, point, x, withEye)
			if host == frame then return end
			if host then Gone() end
			host = frame
			eye:SetParent(frame)
			eye:SetFrameLevel(frame:GetFrameLevel() + 5)
			eye:ClearAllPoints()
			eye:SetPoint(point, frame, point, x, 0)
			eye:SetShown(withEye ~= false)
			watch:Show()
		end
		return eye
	end
	-- An edit box in the page's rounded box, like Show in's: its own square art (ns.SkinEditBox's) unseen, whatever the
	-- skin. (Seen through, never moved to another frame: an edit box's regions given another parent crashed the game at
	-- the next /reload, 2026-12-25.)
	local function Rounded(box)
		local art = {}
		for _, name in ipairs({ "Left", "Middle", "Right", "skinEdge", "skinWell" }) do art[#art + 1] = box[name] end
		ns.OnMenuSkin(box, function() for _, piece in ipairs(art) do piece:SetAlpha(0) end end)
		local back = CreateFrame("Frame", nil, box)
		back:SetPoint("TOPLEFT", -8, 1)
		back:SetPoint("BOTTOMRIGHT", 2, -1)
		back:SetFrameLevel(math.max(0, box:GetFrameLevel() - 1))
		ns.CardBox(back, C.GROUND, C.EDGE, 7)
	end
	-- Jobs too many for one frame (chips, the looks' cards): what fits in 4 ms, then the next frame.
	local jobs = {}
	local worker = CreateFrame("Frame", nil, content)
	worker:Hide()
	ns.SetOnUpdate(worker, function()
		local start = debugprofilestop()
		repeat
			local job = table.remove(jobs, 1)
			if not job then return worker:Hide() end
			job()
		until debugprofilestop() - start > 4
	end)
	local function Later(job)
		jobs[#jobs + 1] = job
		worker:Show()
	end
	function P.Finish() -- (the tests', and the Menu Lab's: all of it now)
		while jobs[1] do table.remove(jobs, 1)() end
	end

	-- A line's dropdown, as Line's button = . list: a function giving { value, text } each.
	local function Drop(key, list, tip)
		return function(row)
			local drop = kit.Dropdown(content, key, list, 230, P.Touched)
			if not drop then
				drop = CreateFrame("Frame", nil, row)
				drop.Wanted = function() return false end
				return drop
			end
			drop:SetParent(row)
			drop:ClearAllPoints()
			drop:SetPoint("LEFT", row, "LEFT", AT, 0)
			drop:SetFrameLevel(row:GetFrameLevel() + 2)
			drop.searchLabel = row.label
			kit.Tooltip(drop, tip)
			drop.Wanted = function() return true end
			P.controls[key] = drop
			return drop
		end
	end

	-- A Show in row as one box with its rule in words, a click opens the rule editor. Key, Always: the row's key and its
	-- Always setting's, asked each time (the moment page has one box for all its moments).
	local LISTS = { "combatShow", "calmShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "bgShow", "worldShow",
		"cityShow", "groupShow", "instanceShow", "frameRules" }
	local function Keeps(key, always)
		kit.RecordKey(content, always)
		for _, list in ipairs(LISTS) do
			kit.RecordKey(content, list)
			kit.RecordRow(content, list, key)
		end
	end
	local quiet = CreateFrame("Frame", nil, content) -- (holds the rows whose ways in and out of the ticks the boxes use)
	quiet:Hide()
	local function RuleBox(Key, Always, name, opts)
		return function(line)
			local function SetAlways(value) DB()[Always()] = value end
			local function AlwaysOn() return DB()[Always()] and true or false end
			local parts = ns.ListRowParts(Key, ns.FRAME_COLUMNS, nil, SetAlways, opts)
			local row = ns.GridRow(setmetatable({ controls = {} }, { __index = ns.GRID_KIT }), quiet, 0, { edit = true }, {
				always = { isOn = AlwaysOn, set = SetAlways }, menus = parts.menus, changed = P.Touched,
				rule = { key = Key, label = name, grid = parts.grid, words = parts.words, apply = parts.apply } })
			row.searchSkip, row.RowId = true, nil
			local box = CreateFrame("Button", nil, line)
			box:SetSize(INNER - AT - 12, 24)
			box:SetPoint("LEFT", line, "LEFT", AT, 0)
			box:SetFrameLevel(line:GetFrameLevel() + 2)
			ns.CardBox(box, C.GROUND, C.EDGE, 7)
			Lit(box)
			box.words = Words(box, "GameFontHighlightSmall", "LEFT", 10)
			box.words:SetWidth(INNER - AT - 34)
			box.words:SetJustifyH("LEFT")
			box.RowId, box.searchLabel, box.searchEdges = Key, L["Show in"], line.edges
			local function Rule()
				local rule = DB().frameRules and DB().frameRules[Key()]
				if type(rule) == "string" and rule:find("%S") then return rule end
				if AlwaysOn() then return "always" end -- (not "always or nocombat": the ticks under Always add nothing)
				return ns.GridRule(AlwaysOn(), parts.words())
			end
			function box:Refresh()
				local rule = Rule()
				self.words:SetText(ns.ColoredRule(rule))
				self.broken = not ns.CompileRule(rule)
				ns.CardBox(self, C.GROUND, self.broken and { 0.9, 0.35, 0.35, 0.9 } or C.EDGE, 7)
			end
			box:SetScript("OnClick", function() if P.On() then ns.OpenRuleEditor(row.RuleTarget()) end end)
			box:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(L["Show in"], 1, 0.82, 0)
				GameTooltip:AddLine(ns.ColoredRule(Rule()), 1, 1, 1, true)
				GameTooltip:AddLine(L["Never in a fight: a card that comes up in one waits for it to end."], 0.8, 0.8, 0.8, true)
				GameTooltip:Show()
			end)
			box:SetScript("OnLeave", GameTooltip_Hide)
			box.Wanted = function() return true end
			box.Rule = Rule
			P.controls.showIn = P.controls.showIn or box -- (the tests': home's)
			kit.AddControl(box)
			return box
		end
	end

	-- The picture -----------------------------------------------------------------------------------------------------
	local stage
	local picture = P.Picture({ height = HEIGHT, key = "emote_picture", name = L["Emote Vision"],
		tip = L["Plays your cards here, one after another."],
		seconds = function()
			local each = (tonumber(DB().emoteVisionHold) or 10) + GONE
			return each * #E.MOMENTS + 1
		end,
		made = function(made)
			local glow = made.fx:CreateTexture(nil, "BACKGROUND", nil, 2)
			glow:SetTexture(ns.TEXTURES .. "SoftGlow")
			glow:SetPoint("TOPLEFT", 40, -4)
			glow:SetPoint("BOTTOMRIGHT", -40, 4)
			glow:SetVertexColor(0.45, 0.58, 0.66, 0.32)
			stage = CreateFrame("Frame", nil, made)
			stage:SetAllPoints()
		end,
		draw = function(_, t) return Draw(t) end })
	own = NewCard(stage)
	local hits, laid = {}, {} -- (over the card's buttons; what the card was last drawn for)

	-- Where each button's emote is in the moment's saved list (one the client lacks has no button, and keeps its place).
	local function Places(moment)
		local saved, places = E.Parse(DB()[moment.key]), {}
		for i, token in ipairs(E.EmotesFor(moment.id, moment.sample.same)) do
			for k, each in ipairs(saved) do
				if (each == SAME and moment.sample.same or each) == token then places[i] = k break end
			end
		end
		return places, saved
	end
	local function PaintHits()
		for i, hit in ipairs(hits) do
			local moved, target = drag and drag.from == i, drag and drag.to == i and drag.from ~= i
			local edge = target and { 1, 1, 1, 1 } or (not drag and hit:IsMouseOver()) and GOLD or NONE
			ns.CardBox(hit, moved and { 0, 0, 0, 0.55 } or NONE, edge, 5)
		end
	end
	local mover = CreateFrame("Frame", nil, picture) -- (its loop: only while a button is dragged)
	mover:Hide()
	ns.SetOnUpdate(mover, function()
		local to = drag.from
		for i, hit in ipairs(hits) do if hit:IsShown() and hit:IsMouseOver() then to = i end end
		if to ~= drag.to then
			drag.to = to
			PaintHits()
		end
	end)
	-- A button of the card's moved to another's place.
	local function Move(from, to)
		local moment = MOMENT[laid.id]
		local places, saved = Places(moment)
		if from == to or not (places[from] and places[to]) then return end
		table.insert(saved, places[to], table.remove(saved, places[from]))
		Save(moment, saved)
	end
	local function LetGo()
		mover:Hide()
		local was = drag
		drag = nil
		PaintHits()
		return was
	end
	local function Hit(i)
		if hits[i] then return hits[i] end
		local hit = CreateFrame("Button", nil, picture)
		hit:SetFrameLevel(picture:GetFrameLevel() + 26) -- (over the card, under the eye)
		hit:RegisterForDrag("LeftButton")
		hit.searchSkip = true
		hit:SetScript("OnEnter", function(self)
			PaintHits()
			if drag then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(play and L["Click for the next card."] or InMoment() and L["Drag to reorder."]
				or L["Click to change this card, drag to reorder."], 1, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		hit:SetScript("OnLeave", function()
			GameTooltip:Hide()
			PaintHits()
		end)
		hit:SetScript("OnClick", function()
			if play then
				play.skip = true
			elseif not InMoment() then
				Go("moment", laid.id)
			end
		end)
		hit:SetScript("OnDragStart", function()
			if play then return end
			GameTooltip:Hide()
			drag = { from = i, to = i }
			PaintHits()
			mover:Show()
		end)
		hit:SetScript("OnDragStop", function()
			if not drag then return end
			local was = LetGo()
			Move(was.from, was.to)
		end)
		hits[i] = hit
		return hit
	end
	picture:HookScript("OnHide", function() if drag then LetGo() end end)

	-- The card for id, drawn again only when it's another's, in another look, or something of it changed (laid.id nil).
	local function Lay(id, look)
		if laid.id == id and laid.look == look then return end
		laid.id, laid.look = id, look
		own.Draw(MOMENT[id], look and { emoteVisionLook = look } or nil, 520, 204, tonumber(ns.EmoteOpt("emoteVisionScale")) or 1)
		local n = P.On() and #own.buttonsNow or 0
		for i = 1, n do
			local hit = Hit(i)
			hit:ClearAllPoints()
			hit:SetAllPoints(own.buttonsNow[i])
			hit:Show()
		end
		for i = n + 1, #hits do hits[i]:Hide() end
		if drag then LetGo() end
		PaintHits()
	end
	-- t: nil, the still picture; else the seconds its eye has played (true: played them all).
	function Draw(t)
		if not own then return true end
		if not t then
			play = nil
			local moment = MOMENT[hover or at]
			Lay(moment.id, tryLook)
			own:SetAlpha(P.On() and Shows(moment) and 1 or 0.35)
			ns.EmoteDrain(own, 1)
			return
		end
		if not play then
			local id = P.On() and (Shows(MOMENT[at]) and at or NextOn(at))
			if not id then return true end
			local left = 0
			for _, moment in ipairs(E.MOMENTS) do if Shows(moment) then left = left + 1 end end
			play = { id = id, since = t, left = left }
		end
		local hold = tonumber(DB().emoteVisionHold) or 10
		if play.skip or t - play.since >= hold + GONE then
			play.id, play.since, play.left, play.skip = NextOn(play.id), t, play.left - 1, nil
			if play.left <= 0 or not play.id then return true end
		end
		local age = t - play.since
		Lay(play.id, nil)
		own:SetAlpha(math.max(0, math.min(1, age / FADE, (hold + GONE - age) / GONE)))
		ns.EmoteDrain(own, math.max(0, 1 - age / hold))
	end
	local function Point(id, look)
		if hover == id and tryLook == look then return end
		hover, tryLook = id, look
		if not picture.Playing() then Draw() end
	end

	-- A view's name, under the picture: back, the moment, its switch.
	local head = CreateFrame("Frame", nil, canvas)
	head:SetSize(W, HEAD - 8)
	head:SetPoint("TOPLEFT", canvas, "TOPLEFT", 16, -(10 + HEIGHT + 6))
	local back = CreateFrame("Button", nil, head)
	back:SetSize(30, 26)
	back:SetPoint("LEFT")
	ns.CardBox(back, C.RAISED, C.EDGE, 7)
	Lit(back)
	Words(back, "GameFontNormal", "CENTER", 0, "<")
	kit.Tooltip(back, L["Back"])
	local headName = Words(head, "GameFontNormalLarge", "LEFT", 42)
	headName:SetWidth(W - 110)
	headName:SetJustifyH("LEFT")
	local function Turn(moment, on)
		DB()[moment.on] = on
		at = moment.id
		P.Touched()
		kit.Refresh()
	end
	local headSwitch = CreateFrame("Button", nil, head)
	ns.MakeSwitchLook(headSwitch, 36, 18)
	headSwitch:SetPoint("RIGHT", -14, 0)
	headSwitch.searchSkip = true -- (the one on its home row is found)
	function headSwitch:Refresh() ns.PaintSwitchLook(self, DB()[MOMENT[at].on] and true or false) end
	headSwitch:SetScript("OnClick", function() if P.On() then Turn(MOMENT[at], not DB()[MOMENT[at].on]) end end)
	kit.AddControl(headSwitch)
	head:Hide()

	local search, chips
	function Go(where, id, more)
		if picture.Playing() then ns.StopShowMe() end
		local was = view
		view, at = where, id or at
		if InLook() and P.RestTiles then P.RestTiles() end
		if InMoment() and was ~= view and P.RestChips then P.RestChips() end
		hover, tryLook, P.moreOpen, P.hadClassic = nil, nil, more and true or false, nil
		canvas.PinTop(picture, HEIGHT + (Home() and 0 or HEAD), 16)
		head:SetShown(not Home())
		headName:SetText(InLook() and L["Look"] or L[MOMENT[at].name])
		headSwitch:SetShown(InMoment())
		if search then
			search:SetText("")
			search:ClearFocus()
			chips.kind = "all"
		end
		canvas.scroll:SetVerticalScroll(0)
		P.Layout()
		kit.Refresh()
	end
	back:SetScript("OnClick", function() Go("home") end)

	-- Home: the moments, a group open at a time ------------------------------------------------------------------------
	local rowEye = HoverEye(18, L["Shows the real card on your screen."], function(row) ns.TestEmoteVision(row.momentId) end,
		function() Point(nil, nil) end)
	local list = P.Card({ when = Home })
	-- The names a line has room for, then how many more: "Emotes, Eyes meet +5".
	local function Fitting(line, names)
		local room, words = INNER - 12 - line.text:GetStringWidth() - 24 - 36, line.value
		for n = #names, 1, -1 do
			local text = table.concat(names, ", ", 1, n) .. (n < #names and " +" .. (#names - n) or "")
			words:SetText(text)
			if n == 1 or words:GetStringWidth() <= room then return text end
		end
	end
	for _, group in ipairs(E.GROUPS) do
		local mine = {}
		for _, id in ipairs(group) do if MOMENT[id] then mine[#mine + 1] = MOMENT[id] end end
		local line
		line = list:Line(L[group.name], { opens = true, value = function()
			if list.open == line then return "" end
			local on = {}
			for _, moment in ipairs(mine) do
				if Here(moment) and DB()[moment.on] then on[#on + 1] = L[SHORT[moment.id]] end
			end
			return #on > 0 and Fitting(line, on) or L["None"]
		end })
		line.moments = mine
		groups[#groups + 1] = line
		line.sub.host.openSection = function()
			Go("home")
			P.Open(line, true)
		end
		for _, moment in ipairs(mine) do
			local tip = L[moment.tip]
			if moment.plates then tip = tip .. " " .. L["CineMode keeps the nameplates it needs."] end
			local row = line.sub:Line(L[moment.name], {
				when = moment.camp and function() return Here(moment) end or nil,
				go = function() Go("moment", moment.id) end,
				switch = { key = moment.on, set = function(on) Turn(moment, on) end, tip = tip } })
			row.momentId = moment.id
			function row.fit(self)
				local on = DB()[moment.on] and true or false
				self.text:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.52)
				return 36
			end
			row:HookScript("OnEnter", function(self)
				rowEye.On(self, "RIGHT", -84)
				Point(moment.id, nil)
			end)
			kit.RecordKey(content, moment.key)
			Keeps(E.RowKey(moment.id), E.AlwaysKey(moment.id))
		end
	end
	function spec.opened(row)
		for _, moment in ipairs(row.moments or {}) do
			if Here(moment) then at = moment.id return end
		end
	end

	-- Home: how it looks and where it sits
	local card = P.Card({ when = Home, gap = 12 })
	local lookLine = card:Line(L["Look"], { go = function() Go("look") end,
		value = function() return L[E.LOOK_NAMES[ns.EmoteOpt("emoteVisionLook")] or ""] end })
	for _, key in ipairs({ "emoteVisionSpot", "emoteVisionX", "emoteVisionY" }) do kit.RecordKey(content, key) end
	card:Line(L["Position"], { button = function(row)
		local move = ns.PanelButton(row)
		move:SetSize(90, 22)
		move:SetPoint("RIGHT", -12, 0)
		move:SetFrameLevel(row:GetFrameLevel() + 2)
		move:SetText(L["Move"])
		kit.Tooltip(move, L["Lets you drag the card; click Done when finished."])
		move:SetScript("OnClick", function() if P.On() then ns.MoveEmoteVision() end end)
		local moving = false
		ns.SetOnUpdate(move, function(self)
			local now = ns.EmoteVisionMoving()
			if now == moving then return end
			moving = now
			self:SetText(now and L["Done"] or L["Move"])
		end)
		local reset = CreateFrame("Button", nil, row)
		reset:SetSize(70, 22)
		reset:SetPoint("RIGHT", move, "LEFT", -6, 0)
		reset:SetFrameLevel(row:GetFrameLevel() + 2)
		local words = Words(reset, "GameFontDisableSmall", "CENTER", 0, L["Reset"])
		reset:SetWidth(math.ceil(words:GetStringWidth()) + 16)
		Lit(reset)
		kit.Tooltip(reset, L["Puts the card back in its starting spot."])
		reset:SetScript("OnClick", function()
			for _, key in ipairs({ "emoteVisionSpot", "emoteVisionX", "emoteVisionY" }) do DB()[key] = ns.DEFAULTS[key] end
			P.Touched()
		end)
		move.Wanted = function()
			reset:SetShown(DB().emoteVisionSpot == "own")
			return true
		end
		P.move, P.resetSpot = move, reset -- (the tests')
		return move
	end })
	Keeps(ns.EMOTE_MASTER_KEY, ns.EMOTE_MASTER_ALWAYS)
	card:Line(L["Show in"], { at = true, button = RuleBox(function() return ns.EMOTE_MASTER_KEY end,
		function() return ns.EMOTE_MASTER_ALWAYS end, function() return L["Emote Vision"] end, { anyFight = true }) })

	local more = P.More({ when = Home })
	more:Line(L["Stays for"], { slider = { key = "emoteVisionHold", min = 3, max = 20, step = 1,
		fmt = function(value) return L["%d sec"]:format(value) end, tip = L["How long a card stays; hovering holds it."] } })
	kit.RecordKey(content, "emoteVisionRepeatMins")
	-- (Two settings on one line, a tick and its minutes: Off keeps the minutes.)
	more:Line(L["Ignore repeats for"], { slider = { key = "emoteVisionRepeats", min = 0, max = 60, step = 1,
		get = function() return DB().emoteVisionRepeats and tonumber(DB().emoteVisionRepeatMins) or 0 end,
		set = function(value)
			DB().emoteVisionRepeats = value > 0
			if value > 0 then DB().emoteVisionRepeatMins = value end
		end,
		fmt = function(value) return value > 0 and L["%d min"]:format(value) or L["Off"] end,
		tip = L["Ignores the same person doing the same thing again for this long."] } })
	more:Line(L["Only while you stand still"], { switch = { key = "emoteVisionStill",
		tip = L["While you're moving the card waits, and shows once you stop (if that's within 20 seconds)."] } })
	local grabs = {}
	for i, choice in ipairs(E.GRABS) do grabs[i] = { value = choice.value, text = L[choice.text] } end
	kit.RecordKey(content, "emoteVisionPadGrab")
	more:Line(L["Gamepad answer button"], { when = function() return not ns.isRetail end, at = true,
		button = Drop("emoteVisionPadGrab", grabs, L["In gamepad mode, press this to answer a card with the face buttons."]) })

	-- A moment: where it shows and its own settings ---------------------------------------------------------------------
	local where = P.Card({ when = InMoment })
	where:Line(L["Show in"], { at = true, button = RuleBox(function() return E.RowKey(at) end, function() return E.AlwaysKey(at) end,
		function() return L[MOMENT[at].name] end,
		{ anyFight = true, quiet = true, omit = { enemyShow = true, friendlyShow = true } }) })
	where:Line(L["From your group too"], { when = Is("Buff"), switch = { key = "emoteVisionGroupBuffs",
		get = function() return not DB().emoteVisionGroupBuffs end, set = function(on) DB().emoteVisionGroupBuffs = not on end,
		tip = L["Off, only buffs from strangers bring up a card, not buffs from your party or raid."] } })
	where:Line(L["Timer while you rest"], { when = Is("CampBenefits"), switch = { key = "emoteVisionCampTimer",
		tip = L["A bar in the top bar fills up over the minute Camp Benefits takes."] } })
	where:Line(L["Fire button at the cursor"], { when = Is("Campfire"), switch = { key = "emoteVisionCampfireButton",
		tip = L["A fire icon under the cursor too: click it to do one of this card's emotes."] } })
	where:Line(L["Reach from the middle"], { when = Is("Campfire"), slider = { key = "campfireReach", min = 5, max = 50, step = 1,
		scale = 100, tip = L["How close to the middle of the screen the cursor must be on a campfire."] } })
	where:Line(L["Reach widens as you hover"], { when = Is("Campfire"), switch = { key = "campfireReachGrow",
		tip = L["The longer you hover a campfire, the further from the middle it may be."] } })
	where:Line(L["Campfire names"], { when = Is("Campfire"), at = true, button = function(row)
		local box = kit.ListBox(content, "campfireNames", INNER - AT - 22,
			L["Words in a name that mark it as a campfire, separated by commas."], Changed)
		box:SetParent(row)
		box:ClearAllPoints()
		box:SetPoint("LEFT", row, "LEFT", AT + 8, 0)
		box:SetFrameLevel(row:GetFrameLevel() + 2)
		Rounded(box)
		box.settingKey, box.searchLabel, box.searchEdges = "campfireNames", row.label, row.edges
		box.Wanted = function() return true end
		P.controls.campfireNames = box
		return box
	end })

	-- A moment: every emote as chips, those on the card gold --------------------------------------------------------------
	local TOOLS, CHIP_H, COLUMNS, SIDE = 42, 28, 4, 8
	local CHIP_W = (INNER - 2 * SIDE - (COLUMNS - 1) * 4) / COLUMNS
	local emotes = P.Card({ when = InMoment, gap = 12 })
	chips = emotes:Part(CreateFrame("Frame", nil, content))
	chips:SetParent(emotes.host)
	chips.kind, chips.pool, chips.items, chips.kept, chips.captions = "all", {}, {}, {}, {}
	search = CreateFrame("EditBox", nil, chips, "InputBoxTemplate")
	Rounded(search)
	search:SetSize(220, 22)
	search:SetPoint("TOPLEFT", SIDE + 8, -10)
	search:SetAutoFocus(false)
	search.searchSkip = true
	local hint = Words(search, "GameFontDisable", "LEFT", 2, L["Search emotes"])
	local KINDS = P.Picks(chips, { get = function() return chips.kind end, set = function(value) chips.kind = value end, room = 300,
		choices = { { "all", L["All"] }, { "moves", L["Moves"], L["Your character does something."] },
			{ "sound", L["Sound"], L["Makes a sound or says something out loud."] },
			{ "chat", L["Chat only"], L["Only a line in chat: nothing on your character."] } } })
	KINDS:ClearAllPoints()
	KINDS:SetPoint("TOPRIGHT", chips, "TOPRIGHT", -SIDE, -9)

	local every -- (every emote of the game's, by its command: made once)
	local function Every()
		if every then return every end
		local game, seen = E.GameEmotes(), {}
		every = {}
		for _, group in ipairs({ game.text, game.voice }) do
			for _, token in ipairs(group) do
				if not seen[token] and E.Has(token) then
					seen[token] = true
					every[#every + 1] = token
				end
			end
		end
		table.sort(every, function(a, b) return E.Command(a) < E.Command(b) end)
		return every
	end
	local function Passes(token, find)
		if chips.kind ~= "all" then
			if token == SAME then return false end
			local moves, sounds = E.Moves(token), E.Sounds(token)
			if chips.kind == "moves" and not moves or chips.kind == "sound" and not sounds
				or chips.kind == "chat" and (moves or sounds) then return false end
		end
		if find == "" then return true end
		return (E.Name(token) .. " " .. (token == SAME and "" or E.Command(token))):lower():find(find, 1, true) ~= nil
	end
	local function Toggle(token)
		local moment = MOMENT[at]
		if not (P.On() and DB()[moment.on]) then return end
		local saved = E.Parse(DB()[moment.key])
		for i, each in ipairs(saved) do
			if each == token then
				table.remove(saved, i)
				return Save(moment, saved)
			end
		end
		if #saved >= E.MOST then return end
		saved[#saved + 1] = token
		Save(moment, saved)
	end
	local chipEye = HoverEye(16, L["Your character does it, at no one."], function(chip) E.Try(chip.token) end,
		function(chip) chip.words:SetWidth(CHIP_W - 14) end)
	local function Chip(i)
		local chip = chips.pool[i]
		if chip then return chip end
		chip = CreateFrame("Button", nil, chips)
		chip:SetSize(CHIP_W, CHIP_H)
		chip.words = Words(chip, "GameFontHighlightSmall", "LEFT", 9)
		chip.words:SetWidth(CHIP_W - 14)
		chip.words:SetJustifyH("LEFT")
		Lit(chip)
		chip:SetScript("OnClick", function(self) Toggle(self.token) end)
		chip:SetScript("OnEnter", function(self)
			chipEye.On(self, "RIGHT", -6, self.token ~= SAME)
			if self.token ~= SAME then self.words:SetWidth(CHIP_W - 34) end -- (room for the eye while it's there)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(E.Name(self.token), 1, 0.82, 0)
			if self.token == SAME then
				GameTooltip:AddLine(L["(the emote they did at you)"], 1, 1, 1, true)
			else
				local tags = E.Tags(self.token)
				GameTooltip:AddLine(E.Command(self.token) .. (tags ~= "" and "  " .. tags or ""), 0.7, 0.7, 0.7)
			end
			if self.full then GameTooltip:AddLine(L["The card is full: take one off first."], 1, 0.4, 0.4, true) end
			GameTooltip:Show()
		end)
		chip:SetScript("OnLeave", GameTooltip_Hide)
		chips.pool[i] = chip
		return chip
	end
	local LOOK_OF = { on = { { 0.24, 0.2, 0.06 }, { 1, 0.82, 0, 0.9 } }, off = { { 0.15, 0.15, 0.16 }, { 1, 1, 1, 0 } } }
	local function Dress(i)
		local item = chips.items[i]
		if not item then return end
		local chip = Chip(i)
		chip.token, chip.full = item.token, item.full
		chip.words:SetText(E.Name(item.token))
		chip.words:SetTextColor(1, item.on and 0.82 or 1, item.on and 0 or 1)
		if chip.isOn ~= item.on then
			chip.isOn = item.on
			local look = item.on and LOOK_OF.on or LOOK_OF.off
			ns.CardBox(chip, look[1], look[2], 7)
		end
		chip:SetAlpha(item.full and 0.4 or 1)
		chip:ClearAllPoints()
		chip:SetPoint("TOPLEFT", chips, "TOPLEFT", item.x, -item.y)
		chip:Show()
	end
	local common = {}
	for i, each in ipairs(E.EMOTES) do common[i] = each[1] end
	local making = false
	local function Make()
		making = false
		local i = chips.upTo + 1
		if not (chips.items[i] and InMoment()) then return end
		chips.upTo = i
		Dress(i)
		making = true
		Later(Make)
	end
	-- The view opened: the chips in sight at once, the rest a few a frame (all 258 at once: 114 ms in game).
	local FIRST = 24
	chips.upTo = FIRST
	function P.RestChips()
		for i = FIRST + 1, #chips.pool do chips.pool[i]:Hide() end
		chips.upTo = FIRST
	end
	-- The chips the search and the kind leave, in three parts: laid out whole each time (its height is then known).
	function chips.fit()
		local moment, find = MOMENT[at], search:GetText():lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("^/", "")
		local on, saved, taken, y, n, caps = {}, E.Parse(DB()[moment.key]), {}, TOOLS, 0, 0
		for _, token in ipairs(saved) do on[token] = true end
		wipe(chips.items)
		local function Part(caption, tokens)
			local column = 0
			for _, token in ipairs(tokens) do
				if not taken[token] and (token == SAME and moment.same or token ~= SAME and E.Has(token)) then
					taken[token] = true
					if Passes(token, find) then
						if column == 0 and (n == 0 or caption) then
							caps = caps + 1
							local words = chips.captions[caps] or Words(chips, "GameFontDisableSmall", "TOPLEFT", 0)
							chips.captions[caps] = words
							words:ClearAllPoints()
							words:SetPoint("TOPLEFT", chips, "TOPLEFT", SIDE + 2, -(y + 6))
							words:SetText(caption)
							words:Show()
							y, caption = y + 22, nil
						end
						n = n + 1
						local item = chips.kept[n] or {} -- (the same tables each time: 230 chips a click)
						chips.kept[n], chips.items[n] = item, item
						item.token, item.on, item.full = token, on[token] or false, not on[token] and #saved >= E.MOST
						item.x, item.y = SIDE + column * (CHIP_W + 4), y
						column = column + 1
						if column == COLUMNS then column, y = 0, y + CHIP_H + 4 end
					end
				end
			end
			if column > 0 then y = y + CHIP_H + 4 end
		end
		local mine = E.Parse(ns.DEFAULTS[moment.key])
		for _, token in ipairs(saved) do mine[#mine + 1] = token end
		Part(L["For this moment"], mine)
		Part(L["Common"], common)
		Part(L["All"], Every())
		if n == 0 then
			caps = 1
			local words = chips.captions[1] or Words(chips, "GameFontDisableSmall", "TOPLEFT", 0)
			chips.captions[1] = words
			words:ClearAllPoints()
			words:SetPoint("TOPLEFT", chips, "TOPLEFT", SIDE + 2, -(y + 6))
			words:SetText(L["No emotes match."])
			words:Show()
			y = y + 26
		end
		for i = caps + 1, #chips.captions do chips.captions[i]:Hide() end
		local up = math.min(n, chips.upTo)
		for i = 1, up do Dress(i) end
		for i = up + 1, #chips.pool do chips.pool[i]:Hide() end
		if n > up and not making then
			making = true
			Later(Make)
		end
		return y + 4
	end
	search:SetScript("OnTextChanged", function(self)
		hint:SetShown(self:GetText() == "")
		if InMoment() then P.Layout() end
	end)
	search:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

	-- The look: the card in each ----------------------------------------------------------------------------------------
	local TILE_W, TILE_H, GAP = (W - 16) / 3, 138, 8
	local tiles = {}
	local grid = P.Card({ when = InLook, bare = true }):Part(CreateFrame("Frame", nil, content))
	grid:SetParent(grid.list.host)
	kit.RecordKey(content, "emoteVisionLook")
	local function Tile(key)
		local tile = CreateFrame("Button", nil, grid)
		tile:SetSize(TILE_W, TILE_H)
		tile.value, tile.searchLabel = key, L[E.LOOK_NAMES[key]]
		Lit(tile)
		local area = CreateFrame("Frame", nil, tile)
		area:SetPoint("TOPLEFT", 6, -8)
		area:SetPoint("BOTTOMRIGHT", -6, 26)
		local name = Words(tile, "GameFontHighlightSmall", "BOTTOM", 0, L[E.LOOK_NAMES[key]])
		name:SetPoint("BOTTOM", 0, 8)
		-- (Its card again when what's on it changed: the moment, its emotes, the words' look.)
		function tile.Draw(sign)
			if tile.sign == sign then
				if tile.card then tile.card:Show() end
				return
			end
			tile.sign = sign
			tile.card = tile.card or NewCard(area)
			if tile.card then tile.card.Draw(MOMENT[at], { emoteVisionLook = key, emoteVisionPortrait = true }, 168, 100, 1) end
		end
		function tile.Paint()
			local picked = ns.EmoteOpt("emoteVisionLook") == key
			if tile.picked ~= picked then
				tile.picked = picked
				ns.CardBox(tile, picked and { 0.14, 0.125, 0.07 } or C.RAISED, picked and GOLD or C.EDGE, 10)
				name:SetTextColor(picked and 1 or 0.8, picked and 0.82 or 0.8, picked and 0 or 0.8)
			end
		end
		kit.Tooltip(tile, L[E.LOOK_TIPS[key]])
		tile:HookScript("OnEnter", function() Point(nil, key) end)
		tile:HookScript("OnLeave", function() Point(nil, nil) end)
		tile:SetScript("OnClick", function()
			if not P.On() then return end
			DB().emoteVisionLook = key
			P.Touched()
		end)
		return tile
	end
	local drawing, reached = false, 0
	-- The view opened: its cards come up one at a time, as they're drawn (all 14 at once: 66 ms in game).
	function P.RestTiles()
		for _, tile in pairs(tiles) do if tile.card then tile.card:Hide() end end
		reached = 0
	end
	function grid.fit()
		local now = ns.EmoteOpt("emoteVisionLook")
		-- (Classic (old), the first one: only for who has it, till they leave this view.)
		if now == "classic" then P.hadClassic = true end
		local look, n = E.Look(), 0
		local sign = table.concat({ at, tostring(DB()[MOMENT[at].key]), tostring(look.emoteFont), tostring(look.emoteTextSize),
			tostring(look.emoteOutline), tostring(look.emoteShadow), tostring(look.emoteBorder), tostring(ns.VisionTextScale()) }, "|")
		for _, key in ipairs(E.LOOKS) do
			local shown = key == now or (key ~= "classic" and E.LookOk(key)) or (key == "classic" and P.hadClassic)
			if shown then
				tiles[key] = tiles[key] or Tile(key)
				tiles[key]:ClearAllPoints()
				tiles[key]:SetPoint("TOPLEFT", grid, "TOPLEFT", n % 3 * (TILE_W + GAP) - 4, -math.floor(n / 3) * (TILE_H + GAP))
				tiles[key].Paint()
				n = n + 1
			end
			if tiles[key] then tiles[key]:SetShown(shown) end
		end
		grid.sign = sign
		if not drawing then
			drawing, reached = true, 0
			local function Step()
				reached = reached + 1
				local key = E.LOOKS[reached]
				if not (key and InLook()) then drawing = false return end
				if tiles[key] and tiles[key]:IsShown() then tiles[key].Draw(grid.sign) end
				Later(Step)
			end
			Later(Step)
		end
		return math.ceil(n / 3) * (TILE_H + GAP) - GAP + 4
	end
	local function Follows(key) return ns.SharedStyleSource(key) end
	local looks = P.More({ when = InLook })
	looks:Line(L["Size"], { slider = { key = "emoteVisionScale", min = 50, max = 150, step = 5, scale = 100,
		tip = L["The whole card at once."] } })
	looks:Line(L["Their face"], { switch = { key = "emoteVisionPortrait",
		tip = L["Their portrait on the card (their class's icon when they're out of sight)."] } })
	kit.RecordKey(content, "emoteFont")
	looks:Line(L["Font"], { at = true, button = Drop("emoteFont", Fonts, L["The words' font."]) })
	looks:Line(L["Word size"], { slider = { key = "emoteTextSize", min = 70, max = 150, step = 5, scale = 100,
		tip = L["The words' size compared to their normal size."] } })
	looks:Line(L["Outline"], { picks = { key = "emoteOutline", choices = { { -1, L["General"], Follows("emoteOutline") },
		{ 0, L["None"] }, { 1, L["Thin"] }, { 2, L["Thick"] } } } })
	looks:Line(L["Shadow"], { picks = { key = "emoteShadow", choices = { { "general", L["General"], Follows("emoteShadow") },
		{ "game", L["The game's"] }, { "on", L["Shadow"] }, { "none", L["None"] } } } })
	-- (No other look has it.)
	local function Classic() return ns.EmoteOpt("emoteVisionLook") == "classic" end
	local function OwnBorder() return Classic() and DB().emoteBorder == "custom" end
	looks:Line(L["Border"], { when = Classic, picks = { key = "emoteBorder", choices = {
		{ "general", L["General"], Follows("emoteBorder") }, { "game", L["The game's"] }, { "none", L["None"] },
		{ "thin", L["Thin"] }, { "thick", L["Thick"] }, { "custom", L["Custom"] } } } })
	looks:Line(L["Border thickness"], { when = OwnBorder, slider = { key = "emoteBorderSize", min = 1, max = 10, step = 1,
		fmt = "%d px", tip = L["How thick the border is, in pixels."] } })
	looks:Line(L["Border color"], { when = OwnBorder, colors = {
		{ keys = { "emoteBorderR", "emoteBorderG", "emoteBorderB" }, tip = L["The border's color."] } } })

	-- (What a view's settings are found under: the view opened first.)
	for _, each in ipairs({ { more, "home" }, { looks, "look" } }) do
		each[1].frame.openSection = function() Go(each[2], nil, true) end
	end
	for _, each in ipairs({ where, emotes }) do
		each.frame.searchAlways = true
		each.frame.openSection = function() Go("moment", at) end
	end
	for id, keys in pairs({ Buff = { "emoteVisionGroupBuffs" }, CampBenefits = { "emoteVisionCampTimer" },
		Campfire = { "emoteVisionCampfireButton", "campfireReach", "campfireReachGrow", "campfireNames" } }) do
		for _, key in ipairs(keys) do
			P.controls[key]:GetParent().openSection = function() Go("moment", id) end
		end
	end

	-- What a moment turned off, or a look Enable Style holds, keeps from clicks.
	local cover = CreateFrame("Button", nil, content)
	cover:SetFrameLevel(content:GetFrameLevel() + 60)
	cover:SetPoint("TOPLEFT")
	cover:SetPoint("BOTTOMRIGHT")
	cover:Hide()
	cover:SetScript("OnEnter", function(self)
		if not self.why then return end
		GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
		GameTooltip:SetText(self.why, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	cover:SetScript("OnLeave", GameTooltip_Hide)
	function spec.paint(on)
		local held = InLook() and not ns.StyleOn("emoteStyle")
		local rest = not Home() and (not on or held or InMoment() and not DB()[MOMENT[at].on])
		cover.why = on and held and ns.HeldSwitchLine("emoteStyle") or nil
		cover:SetShown(rest and true or false)
		if rest then
			for _, each in ipairs(P.cards) do if each.frame:IsShown() then each.frame:SetAlpha(0.4) end end
		end
		head:SetAlpha(on and 1 or 0.45)
		headSwitch:Refresh()
		laid.id = nil -- (something changed: the card drawn again)
	end

	-- (The tests' reads and clicks.)
	P.Go, P.groups, P.hits, P.chips, P.tiles, P.lookLine, P.search, P.MoveButton, P.Point = Go, groups, hits, chips, tiles, lookLine,
		search, Move, Point
	function P.View() return view, at end
	function P.OwnCard() return own, laid end
	P.headSwitch, P.back, P.cover = headSwitch, back, cover
	P.Done("Emote Vision")
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Emote Vision")
end
end) -- (ns.Module "visions")
