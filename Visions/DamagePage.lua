-- Damage Vision's page (2026-12-26): a picture that plays a made-up fight, its eight types as live tiles, a card of
-- lines, + More. As Tools/damage-vision-menu-mock.src.html draws it; the lines are UI/CardKit.lua's. The picture and
-- the tiles are the display's own code (ns.NewDamageDisplay, DamageVision.lua), so what's shown is what you get.
-- Cost: nothing outside the open page. On it one made-up read a second draws the picture and eight tiles; between
-- them only the ladder's marker moves. Paused (the picture's eye), or with the page off, nothing runs.
local _, ns = ...
ns.Module("visions", function()
local L = ns.L
local D = ns.DamageVisionParts
local W, HEIGHT = ns.CARD_WIDTH, 164
local AT = 200 -- (where a line's control starts, as the kit's)

local TYPES = {
	{ "gap", L["Gap bar"], L["One bar: full is the player ahead, filled is the one behind."] },
	{ "race", L["Race track"], L["Everyone's face on one track, yours above it."] },
	{ "duel", L["Duel"], L["You from the left, your rival from the right."] },
	{ "medal", L["Medal"], L["Gold, silver or bronze by your place, with the gap under it."] },
	{ "orb", L["Orb"], L["Fills as you catch up with #1, and stays full while you lead."] },
	{ "podium", L["Podium"], L["The top three. Further down, you take the third spot with your place."] },
	{ "call", L["Place call"], L["Nothing until your place changes, then a banner for a few seconds."] },
	{ "ladder", L["Rank ladder"], L["The top players as rows, your row lit."] },
}
ns.DAMAGE_TYPE_NAMES = TYPES

local function DB() return ns.GetDB() end
local function Style() return DB().damageVisionStyle end
local function Is(...)
	local list = { ... }
	return function()
		local style = Style()
		for _, each in ipairs(list) do if each == style then return true end end
		return false
	end
end

-- The made-up fight: four others at a steady share of the top, you going up and down through them (seconds, your
-- share), a read a second. The rows kept, their order made again: no garbage.
local PATH = { { 0, 0.62 }, { 5, 0.8 }, { 10, 0.93 }, { 15, 1.12 }, { 22, 1.2 }, { 27, 0.95 }, { 32, 0.8 }, { 36, 0.62 } }
local START = 8 -- (the picture as the page opens: close behind the one ahead)
local function ByTotal(a, b) return a.totalAmount > b.totalAmount end
local function NewFight()
	local _, class = UnitClass("player")
	local you = { name = UnitName("player") or "You", isLocalPlayer = true, classFilename = class }
	local fight = { t = START, you = you, rows = { you,
		{ name = "Mage", isLocalPlayer = false, classFilename = "MAGE", totalAmount = 1000000 },
		{ name = "Rogue", isLocalPlayer = false, classFilename = "ROGUE", totalAmount = 880000 },
		{ name = "Hunter", isLocalPlayer = false, classFilename = "HUNTER", totalAmount = 740000 },
		{ name = "Priest", isLocalPlayer = false, classFilename = "PRIEST", totalAmount = 520000 } } }
	function fight.At(t)
		fight.t = t % PATH[#PATH][1]
		local i = 2
		while PATH[i][1] < fight.t do i = i + 1 end
		local from, to = PATH[i - 1], PATH[i]
		local k = (fight.t - from[1]) / (to[1] - from[1])
		you.totalAmount = math.floor((from[2] + (to[2] - from[2]) * k * k * (3 - 2 * k)) * 1000000)
		table.sort(fight.rows, ByTotal)
	end
	fight.At(START)
	return fight
end

-- How much room a drawn display takes past its own frame: over it (your place, the crown), under it (a name), aside.
local function Room(copy, style)
	local db, look = DB(), D.Look()
	local info = ns.DamageTypes.TYPES[ns.DamageTypes.For(style) or ""]
	local up, down, side = 4, 4, 0
	if copy.place:IsShown() and not copy.place.line then up = copy.place.up + 14 * (look.damageVisionTextSize or 1) + 2 end
	if info and info.crownUp then up = math.max(up, info.crownUp + 12) end
	if look.damageVisionRivalName and (style == "duel" or style == "medal") then down = style == "medal" and 18 or 12 end
	if style == "gap" and db.damageVisionFrame ~= "none" then side, down = 16, 12 end
	if style == "ladder" then side = db.damageVisionLadderMedals and 34 or 10 end
	return up, down, side
end
-- A copy put in the middle of host, as big as most lets it be (its own size, or smaller to fit).
local function Fit(copy, host, style, wide, tall, most)
	local width, height = copy:GetSize()
	local up, down, side = Room(copy, style)
	local scale = math.max(0.1, math.min(most, wide / (width + 2 * side), tall / (height + up + down)))
	local y = (down - up) / 2
	if copy.fitScale == scale and copy.fitY == y then return end
	copy.fitScale, copy.fitY = scale, y
	copy:SetScale(scale)
	copy:ClearAllPoints()
	copy:SetPoint("CENTER", host, "CENTER", 0, y)
end

local function PictureStyle(copy, still)
	copy.still = still
	for _, part in pairs(copy.types or {}) do part.still = still end
end

-- The display alone on a stage, playing: Studio's (Style/Studio/Frames/Visions.lua).
function ns.MakeDamageVisionPreview(parent, width)
	local stage = CreateFrame("Frame", nil, parent)
	stage:SetSize(math.min(width or W, W), HEIGHT)
	local copy = ns.NewDamageDisplay(stage, {})
	if not copy then return nil end
	local fight, since = NewFight(), 0
	stage.rows, stage.place = { copy.gap }, copy.place
	copy.lastRank = 3
	local function Paint()
		copy:Redraw(fight.rows)
		copy:SetAlpha(D.Look().damageVisionOpacity or 1)
		Fit(copy, stage, Style(), stage:GetWidth() - 20, HEIGHT - 16, 1)
	end
	function stage:Refresh()
		copy:Redress()
		Paint()
	end
	ns.SetOnUpdate(stage, function(_, elapsed)
		since = since + elapsed
		copy:Slide(elapsed)
		if since < 1 then return end
		since = 0
		fight.At(fight.t + 1)
		Paint()
	end)
	stage:Refresh()
	return stage
end

-- A font's list, General's first by the font it gives.
local function Fonts()
	local general, list, first = ns.GeneralStyleValue("damageVisionFont"), {}, nil
	if general ~= nil then
		first = { value = "general", text = ns.SharedStyleSource("damageVisionFont") .. " (" .. ns.StyleFontName(general) .. ")" }
		list[1] = first
	end
	for _, choice in ipairs(ns.StyleFontChoices()) do
		if first and choice.value == general then first.font = choice.font end
		list[#list + 1] = choice
	end
	return list
end

function ns.CreateDamageVisionPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Damage Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = spot, title
	kit.PageSwitch(content, "damageVision", L["Enable Page"], L["Turns Damage Vision on or off."], title,
		ns.RefreshDamageVision)

	ns.LazyPageBody(canvas, "Damage Vision", function()
	local spec = { key = "damageVision", changed = ns.RefreshDamageVision }
	local P = ns.CardPage(kit, canvas, content, spec)
	local fight, paused = NewFight(), false
	local stage, tiles = nil, {}

	-- The picture. Its eye pauses the fight.
	local picture = P.Picture({ height = HEIGHT, key = "damage_picture", name = L["Damage Vision"],
		tip = L["Plays the fight again."], seconds = function() return 0 end, draw = function() end,
		made = function(made)
			local glow = made.fx:CreateTexture(nil, "BACKGROUND", nil, 2)
			glow:SetTexture(ns.TEXTURES .. "SoftGlow")
			glow:SetPoint("TOPLEFT", 90, -4)
			glow:SetPoint("BOTTOMRIGHT", -90, 4)
			glow:SetVertexColor(0.45, 0.58, 0.66, 0.32)
			stage = CreateFrame("Frame", nil, made)
			stage:SetAllPoints()
		end })
	local copy = ns.NewDamageDisplay(stage, {})
	copy.lastRank = 3 -- (the place call: shown from the start)
	local function Paint()
		copy:Redraw(fight.rows)
		copy:SetAlpha(D.Look().damageVisionOpacity or 1)
		Fit(copy, stage, Style(), W - 60, HEIGHT - 16, DB().damageVisionSize or 1)
	end
	local loop, since = CreateFrame("Frame", nil, picture), 0
	ns.SetOnUpdate(loop, function(_, elapsed)
		since = since + elapsed
		copy:Slide(elapsed)
		if since < 1 then return end
		since = 0
		fight.At(fight.t + 1)
		Paint()
		for _, tile in ipairs(tiles) do tile.Draw() end
	end)
	local function Loop()
		loop:SetShown(P.On() and not paused)
	end
	local eye = picture.eye
	if eye then
		function eye:Update()
			local running = not paused and P.On()
			self.running, self.blocked = running, false
			local looping = self.loopAnim
			if running and looping then
				if self.hoverAnim then self.hoverAnim:Stop() self.hoverAnim.tex:Hide() end
				self.icon:Hide()
				looping.tex:Show()
				if not looping:IsPlaying() then looping:Play() end
			else
				if looping then looping:Stop() looping.tex:Hide() end
				self.icon:Show()
				self.icon:SetAlpha(running and 1 or 0.6)
			end
		end
		eye.RowEnter = function() -- (called with nothing: UI/DemoEye.lua)
			GameTooltip:SetOwner(eye, "ANCHOR_RIGHT")
			GameTooltip:SetText(L["Damage Vision"], 1, 0.82, 0)
			GameTooltip:AddLine(paused and L["Click to play it."] or L["Click to stop it."], 1, 1, 1, true)
			GameTooltip:Show()
		end
		eye:SetScript("OnClick", function(self)
			if not P.On() then return end
			paused = not paused
			PictureStyle(copy, paused)
			Paint()
			Loop()
			self:Update()
			self.RowEnter()
		end)
	end

	-- The eight types, each drawn small by the same code, at a size of its own.
	local TILE_W, TILE_H, GAP = 134, 78, 8
	local grid = CreateFrame("Frame", nil, content)
	function grid.fit() return 2 * TILE_H + GAP + 4 end
	local types = P.Card({ bare = true, gap = 4 })
	for i, info in ipairs(TYPES) do
		local tile = CreateFrame("Button", nil, grid)
		tile:SetSize(TILE_W, TILE_H)
		tile:SetPoint("TOPLEFT", grid, "TOPLEFT", (i - 1) % 4 * (TILE_W + GAP) - 4, -math.floor((i - 1) / 4) * (TILE_H + GAP))
		tile.value = info[1]
		local over = tile:CreateTexture(nil, "BACKGROUND", nil, 1)
		over:SetPoint("TOPLEFT", 4, -4)
		over:SetPoint("BOTTOMRIGHT", -4, 4)
		over:SetColorTexture(1, 1, 1, 0.04)
		over:Hide()
		local area = CreateFrame("Frame", nil, tile)
		area:SetPoint("TOPLEFT", 4, -4)
		area:SetPoint("BOTTOMRIGHT", -4, 20)
		local small = ns.NewDamageDisplay(area, { style = info[1], still = true, ladderRows = 3,
			look = { damageVisionWidth = 190, damageVisionBarHeight = 14, damageVisionTextSize = 1, damageVisionPanel = 0 } })
		tile.copy = small
		local name = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		name:SetPoint("BOTTOM", 0, 6)
		name:SetWidth(TILE_W - 8)
		name:SetWordWrap(false)
		name:SetText(info[2])
		function tile.Draw()
			if not small then return end
			small:Redraw(fight.rows)
			Fit(small, area, info[1], TILE_W - 12, TILE_H - 26, 0.75)
		end
		function tile:Refresh()
			local picked = Style() == info[1]
			if self.shownPicked ~= picked then
				self.shownPicked = picked
				ns.RoundBox(self, picked and { 0.14, 0.125, 0.07 } or { 0.07, 0.08, 0.09 },
					picked and { 1, 0.82, 0, 0.9 } or { 1, 1, 1, 0.09 }, 8)
				name:SetTextColor(picked and 1 or 0.8, picked and 0.82 or 0.8, picked and 0 or 0.8)
			end
		end
		tile:SetScript("OnEnter", function() over:Show() end)
		tile:SetScript("OnLeave", function() over:Hide() end)
		kit.Tooltip(tile, info[3])
		tile:SetScript("OnClick", function()
			if not P.On() or Style() == info[1] then return end
			DB().damageVisionStyle = info[1]
			copy.lastRank = 5 -- (a place call just picked: seen at once)
			P.Touched()
			kit.Refresh()
		end)
		kit.AddControl(tile)
		tiles[i] = tile
	end
	kit.RecordKey(content, "damageVisionStyle")
	types:Part(grid)
	P.tiles, P.copy, P.fight = tiles, copy, fight -- (the tests')

	-- A line's dropdown. list: a function giving { value, text } each.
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
	-- Buttons side by side on a line: { text, tip, click, running } each (running: its words Stop while it does).
	local function Buttons(list)
		return function(row)
			local holder, x = CreateFrame("Frame", nil, row), 0
			holder:SetSize(10, 22)
			holder:SetPoint("LEFT", row, "LEFT", AT, 0)
			holder:SetFrameLevel(row:GetFrameLevel() + 2)
			holder.Wanted = function() return true end
			holder.buttons = {}
			for i, info in ipairs(list) do
				local button = ns.PanelButton(holder)
				button:SetSize(110, 22)
				button:SetPoint("LEFT", x, 0)
				button:SetText(info[1])
				kit.Tooltip(button, info[2])
				button:SetScript("OnClick", info[3])
				if info[4] then
					local shown = false
					ns.SetOnUpdate(button, function(self)
						local running = info[4]() and true or false
						if running == shown then return end
						shown = running
						self:SetText(running and L["Stop"] or info[1])
					end)
				end
				holder.buttons[i] = button
				x = x + 118
			end
			return holder
		end
	end
	local function Sec(value) return L["%d sec"]:format(value) end
	local function Px(value) return ("%d px"):format(value) end

	-- The game's own Damage Meter it reads (nil where it isn't needed: not on Forever).
	local gameBox = ns.GameOptionFrame(content, "Damage Vision", 360)
	if gameBox then
		local box = P.Card({ bare = true, gap = 8 })
		local tall = gameBox:GetHeight()
		function gameBox.fit(self) self:SetWidth(360) return tall end
		box:Part(gameBox)
		gameBox:SetParent(box.frame)
	end

	local card = P.Card({ gap = 8 })
	local own = card:Line(L["Type"], { opens = true })
	local Placed, Named, Framed = Is("gap", "race", "duel", "ladder"), Is("gap", "duel", "medal"), Is("gap", "duel")
	own.sub:Line(L["Frame"], { when = Framed, picks = { key = "damageVisionFrame", tip = L["The game's own frame round the bar."],
		choices = { { "none", L["None"] }, { "gold", L["Gold"] }, { "bronze", L["Bronze"] }, { "steel", L["Steel"] },
			{ "stone", L["Stone"] } } } })
	own.sub:Line(L["Runners"], { when = Is("race"), picks = { key = "damageVisionRunners", choices = {
		{ "group", L["Whole group"], L["The top five, or four and you."] },
		{ "pair", L["You and your rival"], L["Only you and the one you race."] } } } })
	own.sub:Line(L["Dots"], { when = Is("race"), picks = { key = "damageVisionDots", choices = {
		{ "circle", L["Circles"], L["Plain discs: you in your color, them in their class's."] },
		{ "portrait", L["Your portrait"], L["Your face on your dot, their class icon on theirs."] },
		{ "class", L["Class icons"], L["Each dot its player's class icon."] } } } })
	own.sub:Line(L["Rows"], { when = Is("ladder"), slider = { key = "damageVisionLadderRows", min = 2, max = D.LADDER_ROWS,
		step = 1, fmt = "%d", tip = L["The most rows to show."] } })
	own.sub:Line(L["Names"], { when = Is("ladder"), switch = { key = "damageVisionLadderNames",
		tip = L["Shows each player's name on their row."] } })
	own.sub:Line(L["Names"], { when = Is("podium"), switch = { key = "damageVisionPodiumNames",
		tip = L["Shows each player's name under their spot."] } })
	own.sub:Line(L["Medals"], { when = Is("ladder"), switch = { key = "damageVisionLadderMedals",
		tip = L["A medal by each row: gold, silver, bronze, then copper with the place."] } })
	own.sub:Line(L["Stays"], { when = Is("call"), slider = { key = "damageVisionCallHold", min = 1, max = 8, step = 1, fmt = Sec,
		tip = L["How long it stays after your place changes."] } })
	own.sub:Line(L["Their name"], { when = Named, switch = { key = "damageVisionRivalName",
		tip = L["Shows the name of the one you race, in their class's color."] } })
	own.sub:Line(L["Your total"], { when = Is("gap"), switch = { key = "damageVisionTotal",
		tip = L["Shows your damage (or healing) so far."] } })
	own.sub:Line(L["Your place"], { when = Placed, switch = { key = "damageVisionPlace", tip = L["Shows your place over it (#2)."] } })
	own.sub:Line(L["Out of how many"], { when = function() return Placed() and DB().damageVisionPlace end,
		switch = { key = "damageVisionPlaceOf", tip = L["On, \"#2 of 5\". Off, just \"#2\"."] } })
	own.sub:Line(L["Crown"], { when = Is("gap", "race", "duel", "ladder", "medal", "orb"), switch = { key = "damageVisionCrown",
		tip = L["A crown pops in as you take #1."] } })

	local DURING = { { "all", L["Every fight"] }, { "boss", L["Boss fights only"] } }
	local COUNT = { { "role", L["By role"], L["Healing for healers, damage for everyone else."] }, { "damage", L["Damage"] },
		{ "healing", L["Healing"] } }
	local FROM = { { "boss", L["This boss only"], L["From 0 in a boss fight, the whole run otherwise."] },
		{ "run", L["The whole run"] }, { "fight", L["Each fight"] } }
	local function NameOf(list, value)
		for _, each in ipairs(list) do if each[1] == value then return each[2] end end
		return ""
	end
	local when = card:Line(L["When"], { opens = true, value = function() return NameOf(DURING, DB().damageVisionDuring) end })
	when.sub:ShowIn({ opts = { anyFight = true }, { key = D.ROW_KEY, label = L["Damage Vision"], shownAs = L["Show in"],
		alwaysKey = "damageVisionAlways",
		alwaysOn = function() return DB().damageVisionAlways end,
		setAlways = function(value) DB().damageVisionAlways = value end,
		alwaysTip = L["Shows in every fight, wherever you are, so the other columns don't matter."],
		apply = P.Touched } }, L["Damage Vision"])
	when.sub:Line(L["Show during"], { picks = { key = "damageVisionDuring", choices = DURING } })
	when.sub:Line(L["Stays after a fight"], { slider = { key = "damageVisionHold", min = 0, max = 30, step = 1, fmt = Sec,
		tip = L["How long it stays up once a fight is over."] } })
	when.sub:Line(L["Only while the damage meter is faded out"], { switch = { key = "damageVisionMeterHidden",
		tip = L["Shows it only while the game's damage meter is faded out."] } })
	local counts = card:Line(L["Counts"], { opens = true, value = function()
		return NameOf(COUNT, DB().damageVisionCount) .. ", " .. NameOf(FROM, DB().damageVisionFrom)
	end })
	counts.sub:Line(L["Count"], { picks = { key = "damageVisionCount", choices = COUNT } })
	counts.sub:Line(L["Count from"], { picks = { key = "damageVisionFrom", choices = FROM,
		tip = L["Picks when everyone's damage starts back at 0."] } })
	local recap = card:Line(L["Recap"], { opens = true, value = function()
		local boss, run = DB().damageVisionRecapBoss, DB().damageVisionRecapRun
		return boss and run and L["A boss"] .. ", " .. L["A dungeon"] or boss and L["A boss"] or run and L["A dungeon"] or L["Off"]
	end })
	recap.sub:Line(L["After a boss"], { switch = { key = "damageVisionRecapBoss",
		tip = L["Shows how you did on that boss as it dies."] } })
	recap.sub:Line(L["After a dungeon"], { switch = { key = "damageVisionRecapRun",
		tip = L["Shows how you did on the whole run once it's done."] } })
	recap.sub:Line(L["Try it"], { at = true, button = Buttons({
		{ L["Test recap"], L["Shows the recap card with the meter's whole run if you have one, or a made-up one if not (Stop hides it)."],
			function() if ns.DamageRecapShowing() then ns.StopDamageRecap() else ns.TestDamageRecap() end end, ns.DamageRecapShowing } }) })
	-- (A line of its own: beside the other, German ran them together.)
	recap.sub:Line("", { button = Buttons({
		{ L["Full report"], L["Shows your full damage report for the run."], function() ns.ToggleDamageReport("test") end } }) })

	-- More: how it looks (the old Style page's; its switch off, only the switch), and where it sits.
	local more = P.More()
	local function Looks() return ns.StyleOn("damageVisionLook") end
	more:Line(L["Its own look"], { when = function() return DB().damageVisionLook == false end,
		switch = { key = "damageVisionLook", tip = L["Off, it has the plain look and the settings under it rest."] } })
	local bar = more:Line(L["Bar"], { opens = true, when = Looks })
	bar.sub:Line(L["Texture"], { at = true, button = Drop("damageVisionTexture", function()
		return ns.StyleTextureChoices(L["Cinematic's"], "damageVisionTexture")
	end, L["The bars' fill."]) })
	bar.sub:Line(L["Colors"], { picks = { key = "damageVisionColors", choices = {
		{ "status", L["Behind and ahead"], L["Amber while you're behind, teal once you lead."] },
		{ "class", L["Your class"], L["Your class's color, whether you lead or chase."] },
		{ "custom", L["Your own"], L["Two colors you pick."] } } } })
	bar.sub:Line(L["Your colors"], { when = function() return DB().damageVisionColors == "custom" end, colors = {
		{ keys = { "damageVisionChaseR", "damageVisionChaseG", "damageVisionChaseB" }, name = L["Behind"],
			tip = L["The bar's color while you're behind."] },
		{ keys = { "damageVisionLeadR", "damageVisionLeadG", "damageVisionLeadB" }, name = L["Ahead"],
			tip = L["The bar's color once you lead."] } } })
	bar.sub:Line(L["Border"], { picks = { key = "damageVisionBorder", tip = L["The line around the bars."],
		choices = { { "none", L["None"] }, { "thin", L["Thin"] }, { "thick", L["Thick"] } } } })
	bar.sub:Line(L["Border color"], { when = function() return DB().damageVisionBorder ~= "none" end, colors = {
		{ keys = { "damageVisionBorderR", "damageVisionBorderG", "damageVisionBorderB" }, tip = L["The border's color."] } } })
	bar.sub:Line(L["Height"], { slider = { key = "damageVisionBarHeight", min = 4, max = 32, step = 1, fmt = Px,
		tip = L["How tall the bar is."] } })
	bar.sub:Line(L["Width"], { slider = { key = "damageVisionWidth", min = 120, max = 500, step = 10, fmt = Px,
		tip = L["How wide it is."] } })
	bar.sub:Line(L["Smooth"], { switch = { key = "damageVisionSmooth",
		tip = L["The bars glide to each new value instead of jumping."] } })
	bar.sub:Line(L["Spark"], { switch = { key = "damageVisionSpark",
		tip = L["Adds a bright spark at the edge of the filled part."] } })
	local words = more:Line(L["Words"], { opens = true, when = Looks })
	words.sub:Line(L["Font"], { at = true, button = Drop("damageVisionFont", Fonts, L["The words' font."]) })
	words.sub:Line(L["Size"], { slider = { key = "damageVisionTextSize", min = 70, max = 160, step = 5, scale = 100,
		tip = L["The words' size compared to their normal size."] } })
	words.sub:Line(L["Outline"], { picks = { key = "damageVisionOutline", choices = {
		{ -1, L["General"], ns.SharedStyleSource("damageVisionOutline") }, { 0, L["None"] }, { 1, L["Thin"] }, { 2, L["Thick"] } } } })
	words.sub:Line(L["Shadow"], { picks = { key = "damageVisionShadow", choices = {
		{ "general", L["General"], ns.SharedStyleSource("damageVisionShadow") }, { "game", L["The game's"] }, { "on", L["Shadow"] },
		{ "none", L["None"] } } } })
	words.sub:Line(L["Color"], { picks = { key = "damageVisionTextColor", tip = L["The color of your place."],
		choices = { { "gold", L["Gold"] }, { "white", L["White"] }, { "custom", L["Your own"] } } } })
	words.sub:Line(L["Your color"], { when = function() return DB().damageVisionTextColor == "custom" end, colors = {
		{ keys = { "damageVisionTextR", "damageVisionTextG", "damageVisionTextB" }, tip = L["The color of your place."] } } })
	local see = more:Line(L["See-through"], { opens = true, when = Looks })
	see.sub:Line(L["Opacity"], { slider = { key = "damageVisionOpacity", min = 20, max = 100, step = 5, scale = 100,
		tip = L["How see-through the whole of it is."] } })
	see.sub:Line(L["Behind the bar"], { slider = { key = "damageVisionTrack", min = 0, max = 100, step = 5, scale = 100,
		tip = L["How dark the empty part of the bar is."] } })
	see.sub:Line(L["Panel"], { slider = { key = "damageVisionPanel", min = 0, max = 100, step = 5, scale = 100,
		tip = L["How dark the panel behind it is. Set to 0 for no panel."] } })
	local SITS = { { "meter", L["Over the damage meter"], L["Sits over the game's damage meter window."] },
		{ "own", L["Where you put it"], L["Drag it with Move, or type its place."] } }
	local function OwnSpot() return DB().damageVisionSpot ~= "meter" end
	local position = more:Line(L["Position"], { opens = true, value = function()
		return NameOf(SITS, OwnSpot() and "own" or "meter")
	end })
	position.sub:Line(L["Sits"], { picks = { key = "damageVisionSpot", choices = SITS } })
	position.sub:Line(L["Place"], { at = true, when = OwnSpot, button = function(row)
		local tip = L["How far right and up from the screen's middle it sits."]
		local line = kit.BoxLine(content)
		line:SetParent(row)
		line:ClearAllPoints()
		line:SetPoint("LEFT", row, "LEFT", AT, 0)
		line:SetFrameLevel(row:GetFrameLevel() + 2)
		line:Box("X", "damageVisionX", -2000, 2000, 1, "%d", 1, tip, P.Touched, 52)
		line:Box("Y", "damageVisionY", -1200, 1200, 1, "%d", 1, tip, P.Touched, 52)
		local move = ns.PanelButton(line)
		move:SetSize(100, 22)
		move:SetPoint("LEFT", line, "RIGHT", 0, 0)
		move:SetText(L["Move"])
		kit.Tooltip(move, L["Drag the box to move it; right-click to reset."])
		move:SetScript("OnClick", function() ns.MoveDamageVision("display") end)
		line.Wanted = function() return true end
		return line
	end })
	position.sub:Line(L["Scale"], { slider = { key = "damageVisionSize", min = 50, max = 200, step = 10, scale = 100,
		tip = L["Everything at once, bars and words."] } })
	position.sub:Line(L["Try it"], { at = true, button = Buttons({ { L["Test"],
		L["Plays a made-up 25-second fight; close the settings to see it."], function()
			if ns.DamageVisionTesting() then ns.StopDamageVisionTest() else ns.TestDamageVision() end
		end, ns.DamageVisionTesting } }) })

	-- (After each change, here or anywhere: the picture and the tiles as the settings say now.)
	function spec.paint(on)
		local style = Style()
		own.text:SetText(NameOf(TYPES, style))
		if not OwnSpot() then ns.HideDamageMovers() end
		stage:SetAlpha(on and 1 or 0.35)
		PictureStyle(copy, paused or not on)
		copy:Redress()
		Paint()
		for _, tile in ipairs(tiles) do
			if tile.copy then tile.copy:Redress() end
			tile.Draw()
			tile:Refresh()
		end
		Loop()
		if eye then eye:Update() end
	end
	P.Loop, P.Own = loop, own -- (the tests')
	function P.Pause(on) paused = on P.Layout() end
	P.Done("Damage Vision")
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Damage Vision")
end
end) -- (ns.Module "visions")
