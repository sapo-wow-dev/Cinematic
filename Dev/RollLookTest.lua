-- /cine debug rolllook: Roll Vision's Classic card (Visions/RollWindow.lua,
-- rollLook) in game: the art and atlases it rests on, the test rolls as they
-- go (compact, whole, won) at text 100% and 140%, the Plain card as the
-- control, and the settings page (step page). Hands off. Offline:
-- Tools/offline/rolllooks.lua, rollpage.lua. Ledger Tools/tests/roll-look.md. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
if not (ns.TestKit and Steps) then return end

local SETTINGS = { "rollWindow", "rollStyle", "styleGeneral", "rollLook", "rollPlace", "rollTextSize",
	"rollMaxPanels", "rollShowPartyUncommon", "rollShowPartyRare", "rollShowPartyEpic", "rollShowPartyLegendary",
	"rollShowRaidUncommon", "rollShowRaidRare", "rollShowRaidEpic", "rollShowRaidLegendary", "outsideCineRoll", "rollTakeOver" }

local ATLASES = { "lootroll-icon-need", "lootroll-icon-greed", "lootroll-icon-transmog", "lootroll-icon-pass",
	"lootroll-icon-checkmark", "lootroll-pendingdot", "loottoast-itemborder-green", "loottoast-itemborder-blue",
	"loottoast-itemborder-purple" }

local function Ready(r, look)
	if not (ns.hasRollWindow and ns.RollCards) then
		r:Skip("no Roll Vision on this client")
		return false
	end
	r:Set("rollWindow", true)
	r:Set("outsideCineRoll", true) -- (the kit runs with CineMode off: run q8a60, no card came up)
	r:Set("styleGeneral", true)
	r:Set("rollStyle", true)
	r:Set("rollLook", look)
	r:Set("rollPlace", "right")
	r:Set("rollMaxPanels", 3)
	for _, row in ipairs({ "Uncommon", "Rare", "Epic" }) do r:Set("rollShowParty" .. row, "all") end
	ns.RefreshRollStyle()
	if not ns.Setting("rollWindow") then
		r:Fail("Roll Vision is not armed (a switch above it is off): no test roll can show")
		return false
	end
	return true
end

-- Whether a card wears the popup's art, and its box round the rows.
local function Art(card)
	return card.loot and card.loot[1]:IsShown() and true or false
end
local function Boxed(card)
	return card.listBox and card.listBox.pieces[5]:IsShown() and true or false
end

-- The shown cards and what each wears, in the log.
local function Cards(r, when)
	local shown = {}
	for _, card in ipairs(ns.RollCards()) do
		if card:IsShown() then
			shown[#shown + 1] = card
			r:Log(("%s card %d: %s x %s, popup art %s, list box %s, quality %s border %s, small %s, icon %s"):format(
				when, #shown, Steps.Show(card:GetWidth()), Steps.Show(card:GetHeight()), tostring(Art(card)),
				tostring(Boxed(card)), tostring(card.quality), tostring(card.qborder and card.qborder:IsShown()),
				tostring(card.itemSmall:IsShown()), tostring(card.icon:IsShown())))
			for i, row in ipairs(card.rows) do
				if row:IsShown() then
					r:Log(("  row %d: icon %s %s x %s, check %s, number %s"):format(i,
						tostring(row.icon.GetAtlas and row.icon:GetAtlas()), Steps.Show(row.icon:GetWidth()),
						Steps.Show(row.icon:GetHeight()), tostring(row.crown:IsShown()),
						Steps.Show(row.roll:GetText())))
				end
			end
		end
	end
	return shown
end

-- The test rolls, shot as they go: picks coming (yours due: Classic whole,
-- Plain small), all picked (the bar), the numbers out.
local function Rolls(r, label, classic)
	ns.TestRollWindow(true)
	r:Sleep(1)
	local cards = Cards(r, label .. " early")
	r:Verdict(#cards == 3, label .. ": three cards up (" .. #cards .. ")")
	local card = cards[1]
	if not card then
		ns.CloseRollWindow()
		return
	end
	if classic then
		r:Verdict(Art(card) and Boxed(card) and not card.border:IsShown(),
			label .. ": the popup's art and list box in the plain frame's place")
		r:Verdict(card.icon:IsShown() and card.qborder:IsShown() and card.item:IsShown(),
			label .. ": the icon and name while you choose")
		local under = Steps.Gap(card.status:GetBottom(), card.listBox:GetTop())
		r:Verdict(under ~= nil and under >= 0, ("%s: the words clear of the list box while you choose (gap %s)"):format(
			label, Steps.Show(under)))
	else
		r:Verdict(not Art(card) and card.border:IsShown(), label .. ": the plain frame")
	end
	r:Shot(label .. " picks coming", { behind = ns.RollCards()[1]:GetParent() })
	r:Sleep(2.5)
	Cards(r, label .. " whole")
	if classic then
		card = ns.RollCards()[1]
		local under = Steps.Gap(card.status:GetBottom(), card.listBox:GetTop())
		local over = Steps.Gap(card.listBox:GetBottom(), card.track:GetTop())
		r:Verdict(under ~= nil and under >= 0 and (not card.track:IsShown() or (over ~= nil and over >= 0)),
			("%s: the words, the list box, then the bar (gaps %s, %s)"):format(label, Steps.Show(under),
				Steps.Show(over)))
	end
	r:Shot(label .. " all picked", { behind = ns.RollCards()[1]:GetParent() })
	r:Sleep(2.5)
	Cards(r, label .. " won")
	if classic then
		card = ns.RollCards()[1]
		-- (only now: your test pick is the last one, q336e asked before it)
		r:Verdict(card.qborder and card.qborder:IsShown(), label .. ": the quality border on the whole card")
	end
	r:Shot(label .. " won", { behind = ns.RollCards()[1]:GetParent() })
	ns.CloseRollWindow()
	r:Sleep(1.5)
end

-- Classic's timer: the game's cast bar on a live test roll, then red near the
-- end in the page's picture (drawn there; a test roll is over before).
local Timer
do
	local function Timed()
		for _, card in ipairs(ns.RollCards()) do
			if card:IsVisible() and card.bar:IsShown() then return card end
		end
	end
	Timer = function(r)
		if not Ready(r, "classic") then return end
		r:Set("rollTextSize", 1)
		ns.RefreshRollStyle()
		ns.TestRollWindow(true)
		r:WaitFor("Waiting for a timer bar", { handsOff = true, check = function() return Timed() ~= nil end })
		local card = Timed()
		r:Verdict(card.castOn and card.castFrame:IsShown() and card.castPip:IsShown() and card.bar:GetTexture() ~= nil
			and card.track:GetTexture() ~= nil, "the cast bar: background, fill, frame and spark")
		local gap = Steps.Gap(card.listBox:GetBottom(), card.track:GetTop())
		r:Verdict(gap ~= nil and gap >= 0, "the bar clear under the list box (gap " .. Steps.Show(gap) .. ")")
		r:Shot("the cast bar timer", { behind = card:GetParent() })
		ns.CloseRollWindow()
		ns.OpenOptions("Roll Vision")
		r:Sleep(1.5)
		local P = ns.cardPages and ns.cardPages["Roll Vision"]
		if not P then
			r:Fail("no Roll Vision page")
		else
			P.scene.Draw("Party", 3, 6, true)
			r:Verdict(P.scene.card.bar:IsVisible() and P.scene.card.castFill == "red", "near the end the bar is red ("
				.. tostring(P.scene.card.castFill) .. ")")
			r:Shot("the timer nearly out, in the page's picture", { behind = SettingsPanel })
			P.Layout()
		end
		ns.TestKit.CloseSettings()
	end
end

-- What's wrong on the page now: a name cut, or running into its control, of the lines shown.
local function Wrong(P)
	local list = {}
	if ns.noRealLayout then return list end -- (offline: nothing to measure)
	local function Look(lines)
		for _, row in ipairs(lines) do
			if row.label and row:IsVisible() then
				if row.text:IsTruncated() then list[#list + 1] = row.label .. " cut" end
				local control = row.picks or row.slider or row.button or row.switch
				local left = control and control:IsVisible() and Steps.Num(control:GetLeft())
				local ends = Steps.Num(row.text:GetLeft()) and Steps.Num(row.text:GetLeft()) + (Steps.Num(row.text:GetStringWidth()) or 0)
				if left and ends and ends > left then list[#list + 1] = row.label .. " into its control" end
				local right = control and control:IsVisible() and Steps.Num(control:GetRight())
				if right and right > (Steps.Num(row:GetRight()) or right) then list[#list + 1] = row.label .. "'s control past the card" end
			end
			if row.sub and row.sub.host:IsVisible() then Look(row.sub.lines) end
		end
	end
	for _, card in ipairs(P.cards) do Look(card.lines) end
	return list
end

-- The one page (Visions/RollPage.lua, 2026-12-25; its settings and rules: Tools/offline/rollpage.lua): here what only the
-- game shows. Real letters and art, the card in the picture at every quality and in both looks, its roll played, what
-- it costs, and Move from the page.
local function Page(r)
	if not Ready(r, "classic") then return end
	for _, group in ipairs({ "Party", "Raid" }) do
		for _, quality in ipairs({ "Uncommon", "Rare", "Epic", "Legendary" }) do r:Set("rollShow" .. group .. quality, "all") end
	end
	r:Set("rollTextSize", 1)
	ns.OpenOptions("Roll Style") -- (the old tab's name: it opens the page)
	local P
	r:WaitStable(function()
		P = ns.cardPages and ns.cardPages["Roll Vision"]
		return P ~= nil and P.pictureFrame:IsVisible()
	end, 0.3, 6, 0.1)
	if not r:Verdict(P ~= nil and P.pictureFrame:IsVisible(), "the page is up, by the old Style tab's name") then return end
	local card = P.scene.card
	local function At(name)
		r:Sleep(0.4)
		local wrong = Wrong(P)
		r:Verdict(#wrong == 0, name .. ": words and controls clear" .. (#wrong > 0 and " (" .. table.concat(wrong, ", ") .. ")" or ""))
		local top, over = Steps.Num(P.board:GetTop()), Steps.Num(P.pictureFrame:GetTop())
		local foot, under = Steps.Num(P.board:GetBottom()), Steps.Num(P.pictureFrame:GetBottom())
		local k = P.board:GetEffectiveScale() / P.pictureFrame:GetEffectiveScale()
		r:Verdict(ns.noRealLayout or top and over and foot and under and top * k <= over and foot * k >= under,
			name .. ": the card whole inside the picture (scale " .. Steps.Show(P.board:GetScale()) .. ")")
		r:Shot(name, { behind = SettingsPanel })
		r:Sleep(1.2)
	end
	for q, row in ipairs(P.rows.Party) do
		P.Open(row, true)
		r:Verdict(card.quality == q + 1 and Art(card), row.label .. ": its Classic card (quality " .. tostring(card.quality) .. ")")
		if q == 3 or q == 2 then At(row.label .. " open") end
		P.Open(row, false)
	end
	P.groupPicks.buttons[2]:Click()
	At("Raid, eight players")
	P.groupPicks.buttons[1]:Click()
	P.Open(P.look, true)
	At("Look, Classic")
	r:Set("rollLook", "plain")
	for _, line in ipairs(P.look.sub.lines) do
		if line.sub then
			P.Open(line, true)
			r:Verdict(not Art(card), "Plain: the picture's card is plain")
			At("Look, Plain > " .. line.label)
			P.Open(line, false)
		end
	end
	P.Open(P.look, false)
	r:Set("rollLook", "classic")
	P.moreOpen = true
	P.Layout()
	At("More")
	P.moreOpen = false
	P.Layout()
	-- The eye: a whole roll.
	P.pictureFrame.eye:Click()
	r:Verdict(P.pictureFrame.Playing(), "the eye plays a roll")
	r:Sleep(3)
	r:Verdict(card.bar:IsVisible() and card.castOn, "3 s in: the time bar running")
	r:Shot("the roll playing", { behind = SettingsPanel })
	r:Sleep(P.scene.SECONDS - 1.5)
	r:Verdict(not P.pictureFrame.Playing() and P.board:GetAlpha() == 1, "over: still again, won")
	-- What a frame of it costs, a pick among them (a frame is 16.7 ms at 60).
	local clock = debugprofilestop()
	for i = 1, 200 do P.scene.Draw("Party", 2, i / 20) end
	local ms = (debugprofilestop() - clock) / 200
	r:Verdict(ms < 0.2, ("the picture playing: %.3f ms a frame"):format(ms))
	P.Layout()
	-- Move, from the page.
	local move = P.controls.rollPlace
	move:Click()
	r:Sleep(1)
	local window = ns.RollCards()[1] and ns.RollCards()[1]:GetParent()
	r:Verdict(ns.RollHeld() == "move" and window and window:IsShown() and move:GetText() == ns.L["Stop"],
		"Move: sample cards up, the button says " .. tostring(move:GetText()))
	r:Shot("Move over the settings")
	r:Sleep(1.2)
	move:Click()
	r:Verdict(ns.RollHeld() == nil and move:GetText() == ns.L["Move"], "pressed again: gone")
	ns.CloseRollWindow()
	ns.TestKit.CloseSettings()
end

-- Move: each side by its button, then one real drag of the player's.
local function Move(r)
	if not Ready(r, "classic") then return end
	r:Keep("rollSpot", ns.db.rollSpot or false)
	r:Keep("rollDockPlace", ns.db.rollDockPlace or false)
	ns.RollMove()
	r:Sleep(1)
	local bar = _G.CinematicRollsMove
	local card = ns.RollCards()[1]
	local window = card and card:GetParent()
	if not (bar and bar:IsShown() and window) then
		r:Fail("Move: no cards or no bar")
		return
	end
	local at = {}
	for _, side in ipairs(bar.sides) do
		side:Click()
		r:Sleep(0.6)
		at[side.value] = { Steps.Num(window:GetLeft()), Steps.Num(window:GetTop()) }
		r:Verdict(ns.Setting("rollPlace") == side.value, ("%s: saved %s, cards at %s, %s"):format(side.value,
			tostring(ns.Setting("rollPlace")), Steps.Show(at[side.value][1]), Steps.Show(at[side.value][2])))
	end
	r:Verdict(at.left[1] and at.right[1] and at.right[1] - at.left[1] > 100, "Right is right of Left")
	r:Shot("Move: the bar and the outlined cards")
	r:Sleep(1.2)
	local was = { Steps.Num(window:GetLeft()), Steps.Num(window:GetTop()) }
	r:WaitFor("Drag the sample cards somewhere else, then press Done in the bar.", { check = function()
		return ns.RollHeld() == nil
	end })
	local spot = ns.db.rollSpot
	ns.RollMove()
	r:Sleep(1)
	local now = { Steps.Num(window:GetLeft()), Steps.Num(window:GetTop()) }
	local moved = was[1] and now[1] and (math.abs(now[1] - was[1]) > 20 or math.abs(now[2] - was[2]) > 20)
	r:Verdict(spot ~= nil and moved, ("dragged and kept: from %s, %s to %s, %s"):format(Steps.Show(was[1]),
		Steps.Show(was[2]), Steps.Show(now[1]), Steps.Show(now[2])))
	ns.CloseRollWindow()
end

-- The move pill's segments as drawn (2026-12-21: in Edit Mode the active one showed gold lines, no fill):
-- each frame's layer and alpha, and every fill piece's shown state and color.
local function PillProbe(r, label)
	local bar = _G.CinematicRollsMove
	if not bar then return r:Log(label .. ": no pill") end
	local function Pieces(frame)
		local slice = frame.themeSlice
		if not slice then return "no slice" end
		local out = {}
		for i, piece in ipairs(slice.fill) do
			local cr, cg, cb, ca = piece:GetVertexColor()
			out[#out + 1] = ("%d:%s %.2f/%.2f/%.2f/%.2f a%.2f"):format(i, piece:IsShown() and "on" or "off",
				cr or -1, cg or -1, cb or -1, ca or -1, piece:GetAlpha() or -1)
		end
		return table.concat(out, ", ") .. (slice.lines and " | lines " .. tostring(slice.lines[1]:IsShown()) or "")
	end
	local function Frame(frame)
		return ("%s level %s alpha %.2f eff %.2f shown %s"):format(tostring(frame:GetFrameStrata()),
			tostring(frame:GetFrameLevel()), frame:GetAlpha() or -1, frame:GetEffectiveAlpha() or -1, tostring(frame:IsShown()))
	end
	r:Log(("%s: pill %s; place %s"):format(label, Frame(bar), tostring(ns.Setting("rollPlace"))))
	r:Log(("%s: pill back %s"):format(label, Pieces(bar)))
	for _, side in ipairs(bar.sides) do
		r:Log(("%s: %s %s; words %s,%s,%s; fill %s"):format(label, tostring(side.value), Frame(side),
			Steps.Show((side.words:GetTextColor())), Steps.Show(select(2, side.words:GetTextColor())),
			Steps.Show(select(3, side.words:GetTextColor())), Pieces(side)))
	end
end

local function EditMode(r)
	if not Ready(r, "classic") then return end
	if not (_G.EditModeManagerFrame and ns.OnEditMode) then return r:Skip("no Edit Mode on this client") end
	r:WaitFor("Open Edit Mode with the button below.", { buttons = { { kind = "editmode" } }, check = function()
		return ns.EditModeActive()
	end })
	r:Sleep(1.5)
	local bar = _G.CinematicRollsMove
	r:Verdict(ns.RollHeld() == "move" and bar and bar:IsShown() and not bar.done:IsShown(),
		"Edit Mode: the sample cards and the bar, no Done")
	PillProbe(r, "editmode")
	r:Shot("Roll Vision in Edit Mode")
	r:WaitFor("Close Edit Mode.", { check = function() return not ns.EditModeActive() end })
	r:Sleep(0.5)
	r:Verdict(ns.RollHeld() == nil and not (bar and bar:IsShown()), "Edit Mode closed: gone")
	-- (the pill in a plain Move after, to set beside Edit Mode's: Edit Mode first, as run q10e6's bad shot had it)
	ns.RollMove()
	r:Sleep(1)
	PillProbe(r, "move")
	r:Shot("The pill in plain Move, after Edit Mode")
	ns.RollMove()
	r:Sleep(0.5)
end

-- A stand-in for the game's drop popup (size and art: GroupLootFrame.xml; the
-- edge's tint and icon: its .lua's SetupItemDisplay, read both;
-- the game's own won't show without a real roll), so the card can hang under it.
local popup
local function StandIn()
	if popup then return popup end
	popup = CreateFrame("Frame", nil, UIParent)
	popup:SetFrameStrata("HIGH")
	popup:SetSize(277, 67)
	popup:SetPoint("TOP", UIParent, "CENTER", 0, 120)
	local function Piece(layer, l, t, r, b)
		local texture = popup:CreateTexture(nil, layer)
		texture:SetTexture("Interface\\LootFrame\\LootToast")
		texture:SetTexCoord(l / 1024, r / 1024, t / 256, b / 256)
		return texture
	end
	Piece("BACKGROUND", 289, 79, 566, 146):SetAllPoints()
	local border = Piece("BORDER", 1, 112, 287, 188)
	border:SetSize(286, 76)
	border:SetPoint("CENTER")
	popup.border = border
	popup.icon = popup:CreateTexture(nil, "ARTWORK")
	popup.icon:SetSize(34, 34)
	popup.icon:SetPoint("TOPLEFT", 9, -10)
	popup.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local ring = popup:CreateTexture(nil, "OVERLAY")
	ring:SetAtlas("loottoast-itemborder-purple")
	ring:SetSize(42, 42)
	ring:SetPoint("CENTER", popup.icon, "CENTER", 0, -2)
	popup.name = popup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	popup.name:SetPoint("LEFT", 62, 4)
	popup.name:SetWidth(132)
	popup.name:SetJustifyH("LEFT")
	popup.name:SetWordWrap(false)
	local under = popup:CreateTexture(nil, "ARTWORK")
	under:SetColorTexture(0, 0, 0, 1)
	under:SetPoint("BOTTOMLEFT", 3, 2)
	under:SetSize(190, 8)
	local bar = popup:CreateTexture(nil, "OVERLAY")
	bar:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
	bar:SetVertexColor(1, 1, 0)
	bar:SetPoint("LEFT", under, "LEFT")
	bar:SetSize(128, 8)
	for _, pick in ipairs({ { "need", 202, -7 }, { "pass", 240, -5 }, { "greed", 202, -34 } }) do
		local button = popup:CreateTexture(nil, "ARTWORK")
		button:SetAtlas("lootroll-toast-icon-" .. pick[1] .. "-up")
		button:SetSize(32, 32)
		button:SetPoint("TOPLEFT", pick[2], pick[3])
	end
	return popup
end

local function Under(r)
	if not Ready(r, "classic") then return end
	r:Set("rollPlace", "down")
	r:Set("rollMaxPanels", 1)
	r:Set("rollTextSize", 1)
	ns.RefreshRollStyle()
	local frame = StandIn()
	frame:Show()
	ns.rollFramesStandIn = frame
	ns.TestRollWindow(true)
	r:Sleep(1)
	local card = Cards(r, "under the popup")[1]
	if card then
		frame.icon:SetTexture(card.icon:GetTexture())
		frame.name:SetText(card.item:GetText())
		local r1, g1, b1 = card.loot[2]:GetVertexColor()
		frame.border:SetVertexColor(r1, g1, b1)
		r:Log(("edge color %s %s %s, quality %s"):format(Steps.Show(r1), Steps.Show(g1), Steps.Show(b1),
			tostring(card.quality)))
		local red, green = Steps.Num(r1), Steps.Num(g1)
		r:Verdict(card.quality == 4 and red ~= nil and green ~= nil and red - green > 0.2,
			"the edge tinted the epic's purple, as the popup's")
		local gap = Steps.Gap(frame:GetBottom(), card:GetTop())
		r:Verdict(card.icon:IsShown() and card.item:IsShown(), "under the popup: the icon and name while you choose")
		r:Verdict(gap ~= nil and gap >= 0 and gap <= 6, "the card hangs right under the popup (gap "
			.. Steps.Show(gap) .. ")")
		-- (against the world, as in play: the two looks side by side)
		r:Shot("the card under the popup, choosing")
		r:Sleep(4)
		Cards(r, "under the popup, later")
		r:Shot("the card under the popup, won")
	else
		r:Fail("no card up")
	end
	ns.rollFramesStandIn = nil
	frame:Hide()
	ns.CloseRollWindow()
end

-- The solid iron inside, the boxes thinned over it; shot against the world, so
-- anything showing through would be seen.
local function Iron(r)
	if not Ready(r, "classic") then return end
	r:Set("rollTextSize", 1)
	ns.RefreshRollStyle()
	ns.TestRollWindow(true)
	r:Sleep(3.5)
	local card = Cards(r, "iron")[1]
	if card then
		local body, box = card.loot[1], card.listBox.pieces[5]
		local shade = Steps.Num((body:GetVertexColor()))
		r:Log(("iron texture %s, horiz %s, shade %s, box alpha %s"):format(tostring(body:GetTexture()),
			tostring(body:GetHorizTile()), Steps.Show(shade), Steps.Show(box:GetAlpha())))
		r:Verdict(body:GetTexture() ~= nil and body:GetHorizTile() and shade ~= nil and math.abs(shade - 0.6) < 0.02,
			"the iron is tiled inside the card, darkened")
		local alpha = Steps.Num(box:GetAlpha())
		r:Verdict(alpha ~= nil and alpha < 0.8 and card.nameBox.pieces[5]:GetAlpha() < 0.8,
			"both boxes thinned, the iron through them")
		r:Shot("iron cards against the world")
	else
		r:Fail("no card up")
	end
	ns.CloseRollWindow()
	r:Sleep(1.2)
end

-- In place of the game's roll window (rollTakeOver, Visions/RollButtons.lua; its rules: Tools/offline/rolltakeover.lua):
-- here what only the game shows. The buttons' art, the name clear of them, both looks, a press on the sample, where the
-- cards come up, and the page's row and picture. No real roll: ledger Tools/tests/roll-takeover.md, Q7.
local function TakeOver(r)
	for _, look in ipairs({ "classic", "plain" }) do
		if not Ready(r, look) then return end
		r:Set("rollTextSize", 1)
		r:Set("rollTakeOver", true)
		ns.RefreshRollWindow()
		ns.RefreshRollStyle()
		if not r:Verdict(ns.RollPick.on, look .. ": the rolls are ours (setting on, no other addon has them)") then return end
		ns.TestRollWindow(true)
		-- (a long name on the first: it takes two lines there)
		local first = ns.RollPick.shown[1]
		if first then first.info.itemHyperlink = "|cnIQ4:|Hitem:0|h[Magister's Ceremonial Bracers of the Archmage]|h|r" end
		r:Sleep(1)
		local shown = Cards(r, look .. ", buttons")
		local card = shown[1]
		if not card then return r:Fail(look .. ": no card up") end
		for i, each in ipairs(shown) do
			local bar = each.pickBar
			if r:Verdict(bar ~= nil and bar:IsVisible(), ("%s card %d has the buttons"):format(look, i)) then
				local name, first = Steps.Num(each.item:GetRight()), Steps.Num(bar[1]:GetLeft())
				local last, edge = Steps.Num(bar[3]:GetRight()), Steps.Num(each:GetRight())
				r:Verdict(ns.noRealLayout or name and first and name <= first and last and edge and last <= edge,
					("%s card %d: the name ends at %s, the buttons %s to %s, the card at %s"):format(look, i, Steps.Show(name),
						Steps.Show(first), Steps.Show(last), Steps.Show(edge)))
				r:Log(("  art %s | %s | %s; name cut %s, lines %s"):format(tostring(bar[1].art.up:GetAtlas()),
					tostring(bar[2].art.up:GetAtlas()), tostring(bar[3].art.up:GetAtlas()), tostring(each.item:IsTruncated()),
					tostring(each.item.GetNumLines and each.item:GetNumLines())))
				if i == 1 then
					-- (GetNumLines counts the lines cut off too, run q2ac8: the letters' height says what's drawn.)
					local tall, high = Steps.Num(each.item:GetStringHeight()), Steps.Num(each.item:GetHeight())
					local size = Steps.Num((select(2, each.item:GetFont())))
					r:Verdict(ns.noRealLayout or tall and high and size and tall > size * 1.5 and tall <= high + 0.5,
						("%s: a long name on two lines, inside its spot (%s of %s, letters %s)"):format(look, Steps.Show(tall),
							Steps.Show(high), Steps.Show(size)))
				end
				if look == "classic" then
					local box = Steps.Num(each.nameBox:GetRight())
					r:Verdict(ns.noRealLayout or box and first and box <= first,
						("classic card %d: the name's box ends at %s, before the buttons"):format(i, Steps.Show(box)))
				end
				r:Verdict(not each.close:IsVisible() and each.icon:IsVisible(), ("%s card %d: its icon, no x"):format(look, i))
			end
		end
		r:Shot(look .. ": Need, Greed and Pass on the cards", { behind = card:GetParent(), pad = 12 })
		r:Sleep(1.2)
		local height = Steps.Num(card:GetHeight())
		card.pickBar[1]:Click()
		r:Sleep(0.3)
		r:Verdict(card.pickRoll == nil and not card.pickBar:IsVisible() and card.close:IsVisible(),
			look .. ": Need pressed: the buttons gone, the x back")
		r:Log(("height %s, after the pick %s"):format(Steps.Show(height), Steps.Show(card:GetHeight())))
		r:Shot(look .. ": Need picked on the first card", { behind = card:GetParent(), pad = 12 })
		ns.CloseRollWindow()
		r:Sleep(1)
	end
	r:Set("rollTakeOver", false)
	ns.OpenOptions("Roll Vision")
	local P
	r:WaitStable(function()
		P = ns.cardPages and ns.cardPages["Roll Vision"]
		return P ~= nil and P.pictureFrame:IsVisible()
	end, 0.3, 6, 0.1)
	if not r:Verdict(P ~= nil and P.pictureFrame:IsVisible(), "the page is up") then return end
	P.controls.rollTakeOver:Click()
	r:Sleep(0.4)
	local wrong = Wrong(P)
	r:Verdict(#wrong == 0, "the page: words and controls clear " .. table.concat(wrong, ", "))
	local bar = P.scene.card.pickBar
	r:Verdict(ns.db.rollTakeOver == true and bar ~= nil and bar:IsVisible(), "turned on: the picture's card has the buttons")
	r:Shot("the page, Replace the game's roll window on", { behind = SettingsPanel })
	r:Sleep(1.2)
	ns.TestKit.CloseSettings()
end

ns.TestKit.Define({
	name = "rolllook", key = "rollLookTest", title = "Roll Vision: the Classic card",
	about = "Roll Vision's Classic card with test rolls, the Plain card beside it, and the settings page",
	gamepad = false,
	settings = SETTINGS,
	files = { "Visions/RollWindow.lua", "Visions/RollButtons.lua", "Visions/RollPage.lua", "UI/CardKit.lua" },
	putBack = function(extra)
		for _, key in ipairs({ "rollSpot", "rollDockPlace" }) do
			if extra[key] ~= nil then ns.db[key] = extra[key] or nil end
		end
		return "the roll window's spot put back"
	end,
	steps = {
		{ key = "art", title = "the game's art", proven = "rolllook q8a60: all nine atlases there", run = function(r)
			for _, atlas in ipairs(ATLASES) do
				local info = C_Texture.GetAtlasInfo(atlas)
				r:Verdict(info ~= nil, ("atlas %s: %s"):format(atlas,
					info and (info.width .. " x " .. info.height) or "missing"))
			end
		end },
		{ key = "iron", title = "the iron inside", proven = "rolllook q20ea: 2 pass, shot solid", seconds = 6, run = Iron },
		{ key = "under", title = "under the drop popup", proven = "rolllook qeb7f: 3 pass, shots right", seconds = 10, run = Under },
		{ key = "classic", title = "Classic, text 100%", proven = "rolllook q89c2: 14 pass", seconds = 14, run = function(r)
			if not Ready(r, "classic") then return end
			r:Set("rollTextSize", 1)
			Rolls(r, "classic", true)
		end },
		{ key = "large", title = "Classic, text 140%", proven = "rolllook q89c2: 14 pass", seconds = 14, run = function(r)
			if not Ready(r, "classic") then return end
			r:Set("rollTextSize", 1.4)
			ns.RefreshRollStyle()
			Rolls(r, "large", true)
		end },
		{ key = "plain", title = "Plain, the control", proven = "rolllook qb2b4: 18 pass, shots right", seconds = 14, run = function(r)
			if not Ready(r, "plain") then return end
			r:Set("rollTextSize", 1)
			Rolls(r, "plain", false)
		end },
		{ key = "page", title = "the settings page", seconds = 45, handsOff = true, run = Page },
		{ key = "timer", title = "the cast bar timer", proven = "rolllook qb510: 3 pass, shots right",
			seconds = 15, run = Timer },
		{ key = "move", title = "Move: the sides and one drag", proven = "rolllook qaebf: 6 pass", run = Move },
		{ key = "editmode", title = "Move in Edit Mode", proven = "rolllook qaebf: 2 pass, shot right", run = EditMode },
		{ key = "takeover", title = "in place of the game's roll window", seconds = 14, handsOff = true, run = TakeOver },
	},
})
