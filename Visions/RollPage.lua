-- Roll Vision's page: one roll on top, drawn by the window's own code (RollWindow.lua), Party or Raid, a row per item
-- quality with its rules under it, then the look, the place and how many cards. The rest under + More. The rows are
-- UI/CardKit.lua's. (One page since 2026-12-25; a Settings and a Style tab before, Style/RollStyle.lua.)
-- Cost: nothing outside the open page. The card is filled once a change; a loop runs only while the picture's eye
-- plays, filling it again as each pick comes in (about one a second), else setting the time bar's width.
local _, ns = ...
ns.Module("visions", function()
if not ns.CardPage then return end
local L = ns.L
local HEIGHT, MARGIN = 196, 14
local GROUPS = { { "Party", L["Party"], 5, L["The rules while you're in a party: in a dungeon, a delve or out in the world."] },
	{ "Raid", L["Raid"], 10, L["The rules while you're in a raid group."] } }
local QUALITIES = { { "Uncommon", 2 }, { "Rare", 3 }, { "Epic", 4 }, { "Legendary", 5 } }

local function DB() return ns.GetDB() end
local function Is(key, value) return function() return DB()[key] == value end end
local function Whole(value) return ("%d"):format(value) end
local function Px(value) return ("%d px"):format(value) end

local function Changed()
	ns.RefreshRollWindow()
	ns.RefreshRollStyle()
end

-- The font's list, Visions Style's first where the page follows it.
local function Fonts()
	local general, list = ns.GeneralStyleValue("rollFont"), {}
	if general ~= nil then
		list[1] = { value = "general", text = ns.SharedStyleSource("rollFont") .. " (" .. ns.StyleFontName(general) .. ")" }
	end
	for _, choice in ipairs(ns.StyleFontChoices()) do list[#list + 1] = choice end
	return list
end
local function Shared(key, value, list)
	if ns.GeneralStyleValue(key) ~= nil then table.insert(list, 1, { value, L["General"], ns.SharedStyleSource(key) }) end
	return list
end

function ns.CreateRollVisionPanel(kit)
	if not ns.hasRollWindow then return end -- (no loot history on this client)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Roll Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = spot, title
	kit.PageSwitch(content, "rollWindow", L["Enable Page"], L["Turns Roll Vision on or off."], title, Changed)

	ns.LazyPageBody(canvas, "Roll Vision", function()
	local group = IsInRaid and IsInRaid() and "Raid" or "Party" -- (the one you're in, to start)
	local at = 3 -- (the quality in the picture: the last one touched, Epic to start)
	local rows = { Party = {}, Raid = {} }
	local spec = { key = "rollWindow", changed = Changed }
	local P = ns.CardPage(kit, canvas, content, spec)
	local card, look, bar

	-- The picture: one item's roll. Still, it's won; with the time bar's lines open, it's still being rolled on. An item
	-- that gets no card with these settings is faint.
	-- Just told to take the game's window's place: still to be picked on, its buttons there.
	local scene, board, stale, choosing
	local function Draw(t)
		local still = not t and (choosing and scene.CHOOSE or look and look.list.open == look and look.sub.open == bar and scene.TIMED or scene.WON)
		local call, height = scene.Draw(group, at, t or still, stale or not t)
		stale = false
		if not height then return end -- (nothing new since the last)
		local on = P.On() and call == "add"
		board:SetAlpha(on and 1 or t and 0 or 0.3)
		board:SetHeight(height)
		board:SetScale(math.min(1, (HEIGHT - 2 * MARGIN) / height))
	end
	P.Picture({ height = HEIGHT, scene = "dungeon", key = "roll_picture", name = L["Roll Vision"],
		tip = L["Plays a roll, from the drop to its winner."], seconds = function() return scene.SECONDS end,
		draw = function(_, t) Draw(t) end,
		made = function(picture)
			board = CreateFrame("Frame", nil, picture) -- (not on fx: its pieces keep their own shape)
			board:SetPoint("CENTER")
			scene = ns.MakeRollScene(board)
			board:SetSize(scene.WIDTH, 100)
		end })

	-- Party or Raid: the rows under it, and who rolls in the picture. An open quality stays open.
	local function SetGroup(to)
		if group == to then return end
		for i, row in ipairs(rows[group]) do
			if card.open == row then card.open = rows[to][i] end
		end
		group = to
	end
	local top = P.Card({ bare = true })
	local holder = CreateFrame("Frame", nil, top.frame)
	holder.fit = function() return 32 end
	top:Part(holder)
	local groupPicks = P.Picks(holder, { get = function() return group end, set = SetGroup,
		choices = { { "Party", GROUPS[1][2], GROUPS[1][4] }, { "Raid", GROUPS[2][2], GROUPS[2][4] } } })
	groupPicks:ClearAllPoints()
	groupPicks:SetPoint("CENTER")

	-- The qualities -------------------------------------------------------------------------------
	card = P.Card()
	for _, each in ipairs(GROUPS) do
		local id, groupName, most = each[1], each[2], each[3]
		local function Here() return group == id end
		for q, quality in ipairs(QUALITIES) do
			local name = L[quality[1]]
			local function Key(rule) return "roll" .. rule .. id .. quality[1] end
			local function Search(words) return groupName .. " " .. name .. " " .. words end
			local function Now() at, choosing = q, nil end
			local function All() return DB()[Key("Show")] == "all" end
			local row = card:Line(name, { opens = true, when = Here,
				opensWhen = function() return DB()[Key("Show")] ~= "off" end,
				picks = { key = Key("Show"), label = Search(L["Show"]), changed = Now, choices = {
					{ "off", L["Off"], L["No panel; rolls show only in chat."] },
					{ "winner", L["Winner"], L["Shows a panel with the winner once the item's won."] },
					{ "all", L["All rolls"], L["Shows a panel as soon as the item drops, with everyone's picks and rolls as they come in, then " ..
						"the winner."] } } } })
			local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality[2]]
			if color then row.text:SetTextColor(color.r, color.g, color.b) end
			row.quality = q
			row.openSection = function() -- (a search match on it: its group first)
				SetGroup(id)
				at = q
				P.Layout()
				kit.Refresh()
			end
			row.sub.host.openSection = function()
				SetGroup(id)
				P.Open(row, true)
			end
			row.sub:Line(L["Only items I can use"], { switch = { key = Key("Usable"), label = Search(L["Only items I can use"]) } })
			row.sub:Line(L["Hide Greed once someone needs"], { when = All, switch = { key = Key("Best"),
				label = Search(L["Hide Greed once someone needs"]) } })
			row.sub:Line(L["Players listed"], { when = All, slider = { key = Key("Max"), min = 1, max = most, step = 1, scale = 1,
				fmt = Whole, label = Search(L["Players listed"]),
				tip = L["Each item lists at most this many players' rolls; click its panel to see everyone."] } })
			rows[id][q] = row
		end
	end
	spec.opened = function(row)
		choosing = nil
		if row.quality then at = row.quality end
	end

	-- The look ------------------------------------------------------------------------------------
	-- (Its switch is under Style's Enable, as it was: with that off there's no look to set, so no row.)
	local second = P.Card({ gap = 10 })
	local function Plain() return not ns.RollClassic() end
	look = second:Line(L["Look"], { opens = true, when = function() return not ns.MasterOff("rollStyle") end,
		value = function() return ns.RollClassic() and L["Classic"] or L["Plain"] end,
		switch = { key = "rollStyle", tip = L["Off: the cards' usual look."] } })
	look.value:ClearAllPoints() -- (where the other lines' controls start, clear of its switch)
	look.value:SetPoint("LEFT", look, "LEFT", 200, 0)
	local own = look.sub
	own:Line(L["Style"], { picks = { key = "rollLook", get = function() return ns.RollClassic() and "classic" or "plain" end,
		set = function(value) DB().rollLook = value end, choices = {
			{ "classic", L["Classic"], L["Looks like part of the game's loot roll window."] },
			{ "plain", L["Plain"], L["A dark card you can change below."] } } } })
	own:Line(L["Background"], { when = Plain, picks = { key = "rollPanel", choices = {
		{ "rounded", L["The game's frame"], L["A dark panel in the rounded edge of the game's roll frames, " ..
			"in the item's quality color."] },
		{ "flat", L["Flat"], L["A dark panel with a thin line around it, in the item's quality color."] },
		{ "none", L["Nothing"], L["Just the text, over the world."] } } } })
	own:Line(L["Opacity"], { when = function() return Plain() and DB().rollPanel ~= "none" end,
		slider = { key = "rollAlpha", min = 20, max = 100, step = 5, scale = 100, tip = L["How see-through the cards are."] } })

	bar = own:Line(L["Time left"], { opens = true, when = Plain })
	bar.sub:Line(L["Bar texture"], { at = true, button = P.Drop("rollBarTexture", function()
		return ns.StyleTextureChoices(L["Flat"], "rollBarTexture")
	end) })
	bar.sub:Line(L["Bar color"], { picks = { key = "rollBarColor", choices = { { "quality", L["The item's quality"] },
		{ "gold", L["Gold"] }, { "custom", L["Your own"] } } } })
	bar.sub:Line(L["Your color"], { when = Is("rollBarColor", "custom"), colors = {
		{ keys = { "rollBarR", "rollBarG", "rollBarB" }, tip = L["Pick the bar's color."] } } })
	bar.sub:Line(L["Dark ground"], { slider = { key = "rollBarGround", min = 0, max = 100, step = 5, scale = 100,
		tip = L["How dark it is behind the bar."] } })
	bar.sub:Line(L["Bar height"], { slider = { key = "rollBarHeight", min = 2, max = 10, step = 1, scale = 1, fmt = Px,
		tip = L["How tall the bar for the time left is."] } })

	local list = own:Line(L["Rows"], { opens = true }).sub
	list:Line(L["Spacing"], { picks = { key = "rollDensity", choices = { { "roomy", L["Roomy"] }, { "compact", L["Compact"] } } } })
	list:Line(L["Picks shown as"], { picks = { key = "rollPicks", choices = {
		{ "icons", L["Icons"], L["The game's dice and coin before each name."] },
		{ "words", L["Words"], L["Need, Greed or Transmog after each name, in their colors."] } } } })
	list:Line(L["Colors"], { when = Is("rollPicks", "words"), colors = {
		{ name = L["Need"], keys = { "rollNeedR", "rollNeedG", "rollNeedB" }, tip = L["Pick Need's color."] },
		{ name = L["Greed"], keys = { "rollGreedR", "rollGreedG", "rollGreedB" }, tip = L["Pick Greed's color."] },
		{ name = L["Transmog"], keys = { "rollTransmogR", "rollTransmogG", "rollTransmogB" }, tip = L["Pick Transmog's color."] } } })
	list:Line(L["Roll numbers"], { switch = { key = "rollNumbers",
		tip = L["Shows each player's roll number once the game reveals the rolls."] } })
	list:Line(L["Winner's row"], { picks = { key = "rollWinner", choices = {
		{ "lit", L["Glow"], L["A glow along the row, a crown and the number in its color."] },
		{ "crown", L["Crown"], L["A crown and the number in its color."] }, { "plain", L["Top only"] } } } })
	local function Marked() return DB().rollWinner ~= "plain" end
	list:Line(L["Winner color"], { when = Marked, picks = { key = "rollWinnerColor",
		choices = { { "gold", L["Gold"] }, { "custom", L["Your own"] } } } })
	list:Line(L["Your color"], { when = function() return Marked() and DB().rollWinnerColor == "custom" end, colors = {
		{ keys = { "rollWinnerR", "rollWinnerG", "rollWinnerB" }, tip = L["Pick the winner's color."] } } })

	local text = own:Line(L["Text"], { opens = true }).sub
	text:Line(L["Font"], { at = true, button = P.Drop("rollFont", Fonts) })
	text:Line(L["Size"], { slider = { key = "rollTextSize", min = 70, max = 140, step = 5, scale = 100,
		tip = L["How big the text is, next to its usual size."] } })
	text:Line(L["Outline"], { picks = { key = "rollOutline", choices = Shared("rollOutline", -1,
		{ { 0, L["None"] }, { 1, L["Thin"] }, { 2, L["Thick"] } }) } })
	text:Line(L["Shadow"], { picks = { key = "rollShadow", choices = Shared("rollShadow", "general",
		{ { "game", L["The game's"] }, { "on", L["On"] }, { "none", L["None"] } }) } })

	-- In place of the game's window (RollButtons.lua). The picture then shows it on Rare, the one you roll on there.
	second:Line(L["Replace the game's roll window"], { switch = { key = "rollTakeOver",
		tip = L["Pick Need, Greed or Pass right on these cards. The game's own roll window stays hidden."],
		get = function() return DB().rollTakeOver end,
		set = function(on)
			DB().rollTakeOver = on
			choosing = on
			if on then at = 2 end
		end } })

	-- Where, and how many ------------------------------------------------------------------------
	-- (Where they come up is picked on the screen: Move's bar has the sides.)
	second:Line(L["Position"], { at = true, button = function(row)
		local move = ns.PanelButton(row)
		move:SetSize(100, 22)
		move:SetPoint("LEFT", row, "LEFT", 200, 0)
		move:SetFrameLevel(row:GetFrameLevel() + 2)
		move.searchLabel, move.searchEdges = L["Popup location"], row.edges
		kit.Tooltip(move, L["Holds sample cards on your screen to drag into place, till you press Done."])
		move:SetScript("OnClick", function() if P.On() then ns.RollMove() end end)
		function move:Refresh() self:SetText(ns.RollHeld() == "move" and L["Stop"] or L["Move"]) end
		move.Wanted = function() return true end
		kit.AddControl(move)
		kit.RecordKey(content, "rollPlace")
		P.controls.rollPlace = move
		return move
	end })
	second:Line(L["Cards at once"], { slider = { key = "rollMaxPanels", min = 1, max = 8, step = 1, scale = 1, fmt = Whole,
		tip = L["How many items the window shows at once; the oldest goes when a new one drops."] } })

	-- More ----------------------------------------------------------------------------------------
	local more = P.More()
	more:Line(L["Always show my roll"], { switch = { key = "rollShowSelf", tip = L["Your own roll always shows on an item's panel."] } })
	more:Line(L["Always show items I need"], { switch = { key = "rollAlwaysNeed",
		tip = L["Items you roll Need on always show everyone's rolls."] } })
	-- (Two settings, one pick.)
	kit.RecordKey(content, "rollFooterRaid")
	more:Line(L["Show who passed"], { picks = { key = "rollFooterParty",
		tip = L["Shows the extra lines under an item's players, like who passed, in a party, raid or both."],
		get = function()
			local party, raid = DB().rollFooterParty, DB().rollFooterRaid
			return party and (raid and "both" or "party") or (raid and "raid" or "off")
		end,
		set = function(value)
			DB().rollFooterParty = value == "party" or value == "both"
			DB().rollFooterRaid = value == "raid" or value == "both"
		end,
		choices = { { "off", L["Off"] }, { "party", L["Party"] }, { "raid", L["Raid"] }, { "both", L["Both"] } } } })
	more:Line(L["Step aside for other loot addons"], { switch = { key = "rollFade",
		tip = L["Stays hidden while another addon handles loot rolls."] } })

	function spec.paint() stale = true end
	P.rows, P.look, P.bar, P.scene, P.board, P.groupPicks = rows, look, bar, scene, board, groupPicks -- (the tests')
	P.At = function() return group, at end
	P.Done("Roll Vision")
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Roll Vision")
end
end) -- (ns.Module "visions")
