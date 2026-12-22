-- /cine debug rolllook: Roll Vision's Classic card (Visions/RollWindow.lua,
-- rollLook) in game: the art and atlases it rests on, the test rolls as they
-- go (compact, whole, won) at text 100% and 140%, the Plain card as the
-- control, the Vision page's preview and the Style tab. Hands off. Offline:
-- Tools/offline/rolllooks.lua. Ledger Tools/tests/roll-look.md. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
if not (ns.TestKit and Steps) then return end

local SETTINGS = { "rollWindow", "rollStyle", "styleGeneral", "rollLook", "rollPlace", "rollTextSize",
	"rollMaxPanels", "rollShowPartyUncommon", "rollShowPartyRare", "rollShowPartyEpic", "outsideCineRoll" }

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
-- end on the Vision page's preview (paused there; a test roll is over before).
local Timer
do
	local function Timed()
		for _, card in ipairs(ns.RollCards()) do
			if card:IsVisible() and card.bar:IsShown() then return card end
		end
	end
	Timer = function(r, Search)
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
		local preview = Search(SettingsPanel, function(f) return f.SetTime ~= nil and f.Pause ~= nil end)
		if not preview then
			r:Fail("no preview on the Vision page")
		else
			preview:Pause(true)
			preview:SetTime(6)
			r:Sleep(0.5)
			local low = Search(preview, function(f) return f.castOn and f.bar:IsShown() end)
			r:Verdict(low ~= nil and low.castFill == "red", "near the end the bar is red ("
				.. tostring(low and low.castFill) .. ")")
			r:Shot("the timer nearly out, in the preview", { behind = SettingsPanel })
			preview:Pause(false)
		end
		ns.TestKit.CloseSettings()
	end
end

-- The first shown frame under frame that passes test.
local function Find(frame, test)
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsVisible() then
			if test(child) then return child end
			local found = Find(child, test)
			if found then return found end
		end
	end
end
local Lower, Top
-- A settings page's segment (its setting's key), a button by its words.
local function Segment(key)
	return Find(SettingsPanel, function(f) return f.settingKey == key and f.buttons ~= nil end)
end
local function Button(words)
	return Find(SettingsPanel, function(f)
		return f:GetObjectType() == "Button" and f.GetText ~= nil and f:GetText() == words
	end)
end
-- A control shown, with nothing over it.
local function Clear(r, control, what)
	if not control then
		r:Fail("no " .. what .. " on the page")
		return false
	end
	local hits = r:Overlaps(control, SettingsPanel)
	r:Verdict(#hits == 0, what .. ": nothing over it" .. (#hits > 0 and (" (" .. table.concat(hits, ", ") .. ")") or ""))
	return true
end

-- The settings page's scroll frame, to its foot and back.
local function Scroller()
	return Find(SettingsPanel, function(f)
		return f:GetObjectType() == "ScrollFrame" and f:GetScrollChild() ~= nil and (f:GetVerticalScrollRange() or 0) > 1
	end)
end
local scrolled
function Lower(r)
	scrolled = Scroller()
	-- (A page that fits in the window has nothing to scroll: fine.)
	if scrolled then
		scrolled:SetVerticalScroll(scrolled:GetVerticalScrollRange())
		r:Sleep(0.5)
	end
end
function Top()
	if scrolled then scrolled:SetVerticalScroll(0) end
end

local function Vision(r)
	if not Ready(r, "classic") then return end
	r:Set("rollShowPartyRare", "all")
	ns.OpenOptions("Roll Vision")
	r:Sleep(2)
	local show = Segment("rollShowPartyRare")
	if not Clear(r, show, "Rare's Off / Winner / All Rolls") then return end
	show.buttons[2]:Click()
	r:Verdict(ns.Setting("rollShowPartyRare") == "winner", "clicked Winner: " .. tostring(ns.Setting("rollShowPartyRare")))
	show.buttons[3]:Click()
	r:Verdict(ns.Setting("rollShowPartyRare") == "all", "clicked All Rolls: " .. tostring(ns.Setting("rollShowPartyRare")))
	local row = show:GetParent()
	local below = Segment("rollShowPartyLegendary")
	local was = below and Steps.Num(below:GetTop())
	local function Rule()
		return Find(SettingsPanel, function(f) return f.settingKey == "rollUsablePartyRare" end)
	end
	if Clear(r, row and row.more, "Rare's ... button") then
		row.more:Click()
		r:Sleep(0.5)
		local now = below and Steps.Num(below:GetTop())
		r:Verdict(Rule() ~= nil and was and now and was - now > 60,
			("... opens Rare's rules, the rows under it move down (%s to %s)"):format(Steps.Show(was), Steps.Show(now)))
		r:Shot("Vision tab, Rare's rules open", { behind = SettingsPanel })
		r:Sleep(1.2)
		row.more:Click()
		r:Verdict(Rule() == nil, "... again shuts them")
	end
	local try, move = Button(ns.L["Try it"]), Button(ns.L["Move"])
	if not (Clear(r, try, "Try it") and Clear(r, move, "Move")) then return end
	-- (The preview at the top, Settings | Style under it, left to right, 2026-12-21.)
	local settings, style = Button(ns.L["Settings"]), Button(ns.L["Style"])
	local tryTop, tabTop = Steps.Num(try:GetTop()), Steps.Num(settings and settings:GetTop())
	r:Verdict(settings ~= nil and style ~= nil and tryTop ~= nil and tabTop ~= nil and tryTop > tabTop,
		("the preview stands above the Settings and Style tabs (Try it %s, tab %s)"):format(Steps.Show(tryTop), Steps.Show(tabTop)))
	r:Shot("Settings tab", { behind = SettingsPanel })
	r:Sleep(1.2)
	-- (One panel, three tabs: Party, Raid, Cards. No switch, no "Show a card for".)
	local party, raid, cards = Button(ns.L["Party"]), Button(ns.L["Raid"]), Button(ns.L["Cards"])
	r:Verdict(party ~= nil and raid ~= nil and cards ~= nil, "the panel's tabs: Party, Raid, Cards")
	if raid then
		raid:Click()
		r:Sleep(0.6)
		r:Verdict(Segment("rollShowRaidRare") ~= nil and Segment("rollShowPartyRare") == nil, "Raid tab: the Raid rows")
		r:Shot("Vision tab, Raid", { behind = SettingsPanel })
		r:Sleep(1.2)
	end
	if cards then
		cards:Click()
		r:Sleep(0.6)
		Clear(r, Find(SettingsPanel, function(f) return f.settingKey == "rollMaxPanels" end), "Cards at once")
		Clear(r, Find(SettingsPanel, function(f) return f.settingKey == "rollFade" end), "Step aside")
		r:Shot("Vision tab, Cards", { behind = SettingsPanel })
		r:Sleep(1.2)
	end
	if party then
		party:Click()
		r:Sleep(0.6)
	end
	Lower(r)
	r:Shot("Vision tab, scrolled down", { behind = SettingsPanel })
	r:Sleep(1.2)
	Top()
	try:Click()
	r:Sleep(2)
	local window = ns.RollCards()[1] and ns.RollCards()[1]:GetParent()
	r:Verdict(ns.RollHeld() == "try" and window and window:IsShown() and window:GetFrameStrata() == "FULLSCREEN_DIALOG",
		"Try it: sample cards up, over the settings")
	r:Verdict(try:GetText() == ns.L["Stop"], "the button says " .. tostring(try:GetText()))
	r:Shot("Try it over the settings")
	r:Sleep(12) -- (a roll through, the winner, and round again)
	local card = ns.RollCards()[1]
	r:Verdict(ns.RollHeld() == "try" and card and card:IsShown(), "still up after a whole roll (again, till Stop)")
	try:Click()
	r:Sleep(0.5)
	r:Verdict(ns.RollHeld() == nil and not (window and window:IsShown()), "pressed again: gone")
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

-- The preview's cards under frame: how many wear Classic, how many Plain.
local function Worn(frame, count)
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsVisible() then
			if child.rows and child.track then
				local classic = Art(child)
				count[classic and "classic" or "plain"] = count[classic and "classic" or "plain"] + 1
			else
				Worn(child, count)
			end
		end
	end
	return count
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

ns.TestKit.Define({
	name = "rolllook", key = "rollLookTest", title = "Roll Vision: the Classic card",
	about = "Roll Vision's Classic card with test rolls, the Plain card beside it, the preview and Style tab",
	gamepad = false,
	settings = SETTINGS,
	files = { "Visions/RollWindow.lua", "Style/RollStyle.lua", "Options.lua" },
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
		-- (The player's path: the boxes ticked on the page. The page draws its
		-- preview before the look's own refresh: it threw, 2026-12-21.)
		-- (The player's path: a picture clicked. The preview's two cards follow
		-- it; the two pictures keep their own look.)
		{ key = "tiles", title = "the Style tab's two pictures", seconds = 22, run = function(r)
			if not Ready(r, "plain") then return end
			ns.OpenOptions("Roll Style")
			r:Sleep(1.5)
			for _, pick in ipairs({ "classic", "plain", "classic" }) do
				local tile = Find(SettingsPanel, function(f) return f.kind == pick and f.Draw ~= nil end)
				if not tile then
					r:Fail("no " .. pick .. " picture on the Style tab")
					break
				end
				tile:Click()
				r:Sleep(1)
				local worn = Worn(SettingsPanel, { classic = 0, plain = 0 })
				r:Verdict(ns.Setting("rollLook") == pick and worn[pick] == 2 and worn.classic + worn.plain == 3, -- (the preview's one card, and the two tiles)
					("clicked %s: setting %s, cards Classic %d, Plain %d"):format(pick,
						tostring(ns.Setting("rollLook")), worn.classic, worn.plain))
				r:Shot("the Style tab, " .. pick .. " picked", { behind = SettingsPanel })
				r:Sleep(1.2)
			end
			Clear(r, Button(ns.L["Try it"]), "Try it on the Style tab")
			Clear(r, Button(ns.L["Move"]), "Move on the Style tab")
			-- (One panel, three tabs: Card, Rows, Text.)
			local rows, text = Button(ns.L["Rows"]), Button(ns.L["Text"])
			r:Verdict(Button(ns.L["Card"]) ~= nil and rows ~= nil and text ~= nil, "the panel's tabs: Card, Rows, Text")
			if rows then
				rows:Click()
				r:Sleep(0.6)
				Clear(r, Find(SettingsPanel, function(f) return f.settingKey == "rollNumbers" end), "Roll numbers")
				r:Shot("the Style tab, Rows", { behind = SettingsPanel })
				r:Sleep(1.2)
			end
			if text then
				text:Click()
				r:Sleep(0.6)
				Clear(r, Find(SettingsPanel, function(f) return f.settingKey == "rollFont" end), "the Font list")
				Clear(r, Find(SettingsPanel, function(f) return f.settingKey == "rollShadow" end), "Shadow")
				r:Shot("the Style tab, Text", { behind = SettingsPanel })
				r:Sleep(1.2)
			end
			Top()
			ns.TestKit.CloseSettings()
		end },
		{ key = "vision", title = "the Vision tab and Try it", seconds = 40, run = Vision },
		{ key = "timer", title = "the cast bar timer", proven = "rolllook qb510: 3 pass, shots right",
			seconds = 15, run = function(r) Timer(r, Find) end },
		{ key = "move", title = "Move: the sides and one drag", proven = "rolllook qaebf: 6 pass", run = Move },
		{ key = "editmode", title = "Move in Edit Mode", proven = "rolllook qaebf: 2 pass, shot right", run = EditMode },
	},
})
