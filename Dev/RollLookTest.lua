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

-- The shown cards and what each wears, in the log.
local function Cards(r, when)
	local shown = {}
	for _, card in ipairs(ns.RollCards()) do
		if card:IsShown() then
			shown[#shown + 1] = card
			local tray, art = card.tray, card.art
			r:Log(("%s card %d: h %s, art %s %s, tray %s top %s, quality %s border %s, cast %s, compact %s"):format(
				when, #shown, Steps.Show(card:GetHeight()), tostring(art and art:IsShown()),
				tostring(art and art.backKind), tostring(tray and tray:IsShown()), tostring(tray and tray.top),
				tostring(card.quality), tostring(card.qborder and card.qborder:IsShown()),
				tostring(card.cast and card.cast.barFill ~= nil), tostring(card.itemSmall:IsShown())))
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

-- The test rolls, shot as they go: picks coming (compact, yours due), all
-- picked (whole, the bar), the numbers out.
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
		r:Verdict(card.art and card.art:IsShown() and card.tray and card.tray:IsShown() and not card.border:IsShown(),
			label .. ": parchment and tray in the plain frame's place")
		r:Verdict(card.cast and card.cast.barFill ~= nil, label .. ": the cast bar")
	else
		r:Verdict(not (card.art and card.art:IsShown()) and card.border:IsShown(), label .. ": the plain frame")
	end
	if classic then
		card = ns.RollCards()[1]
		local under = card.tray and Steps.Gap(card.status:GetBottom(), card.tray:GetTop())
		r:Verdict(under ~= nil and under >= 1, ("%s: the small card's words clear of the tray (gap %s)"):format(label,
			Steps.Show(under)))
	end
	r:Shot(label .. " picks coming", { behind = ns.RollCards()[1]:GetParent() })
	r:Sleep(2.5)
	Cards(r, label .. " whole")
	if classic then
		card = ns.RollCards()[1]
		local bar, name, row = card.cast.bar, card.status, card.rows[1]
		local under = Steps.Gap(name:GetBottom(), bar:GetTop())
		local over = row and Steps.Gap(bar:GetBottom(), row:GetTop())
		r:Verdict(under ~= nil and under >= 0 and over ~= nil and over >= 0,
			("%s: the bar between the words and the rows (gaps %s, %s)"):format(label, Steps.Show(under),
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

-- The first shown tick box under frame worded so (the page's Style: row is
-- made before any other row with these words).
local function Box(frame, words)
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsVisible() then
			local text = child:GetObjectType() == "CheckButton" and (child.Text or child.text)
			if text and text:GetText() == words then return child end
			local found = Box(child, words)
			if found then return found end
		end
	end
end

-- The preview's cards under frame: how many wear Classic, how many Plain.
local function Worn(frame, count)
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsVisible() then
			if child.rows and child.track then
				local classic = child.art and child.art:IsShown()
				count[classic and "classic" or "plain"] = count[classic and "classic" or "plain"] + 1
			else
				Worn(child, count)
			end
		end
	end
	return count
end

ns.TestKit.Define({
	name = "rolllook", key = "rollLookTest", title = "Roll Vision: the Classic card",
	about = "Roll Vision's Classic card with test rolls, the Plain card beside it, the preview and Style tab",
	gamepad = false,
	settings = SETTINGS,
	files = { "Visions/RollWindow.lua", "Style/RollStyle.lua" },
	steps = {
		{ key = "art", title = "the game's art", proven = "rolllook q8a60: all nine atlases there", run = function(r)
			for _, atlas in ipairs(ATLASES) do
				local info = C_Texture.GetAtlasInfo(atlas)
				r:Verdict(info ~= nil, ("atlas %s: %s"):format(atlas,
					info and (info.width .. " x " .. info.height) or "missing"))
			end
		end },
		{ key = "classic", title = "Classic, text 100%", seconds = 14,
			proven = "rolllook q2706: all six checks and three shots", run = function(r)
			if not Ready(r, "classic") then return end
			r:Set("rollTextSize", 1)
			Rolls(r, "classic", true)
		end },
		{ key = "large", title = "Classic, text 140%", seconds = 14,
			proven = "rolllook q2706: all six checks and three shots", run = function(r)
			if not Ready(r, "classic") then return end
			r:Set("rollTextSize", 1.4)
			ns.RefreshRollStyle()
			Rolls(r, "large", true)
		end },
		{ key = "plain", title = "Plain, the control", seconds = 14,
			proven = "rolllook q336e: shots 104643 to 104651, the card as it was", run = function(r)
			if not Ready(r, "plain") then return end
			r:Set("rollTextSize", 1)
			Rolls(r, "plain", false)
		end },
		-- (The player's path: the boxes ticked on the page. The page draws its
		-- preview before the look's own refresh: it threw, 2026-12-21.)
		{ key = "switch", title = "ticking the Style boxes", seconds = 10,
			proven = "rolllook q40c4: three ticks, the preview followed, no errors", run = function(r)
			if not Ready(r, "plain") then return end
			ns.OpenOptions("Roll Style")
			r:Sleep(1.5)
			for _, pick in ipairs({ "classic", "plain", "classic" }) do
				local box = Box(SettingsPanel, ns.L[pick == "classic" and "Classic" or "Plain"])
				if not box then
					r:Fail("no " .. pick .. " box on the Style tab")
					break
				end
				box:Click()
				r:Sleep(1)
				local worn = Worn(SettingsPanel, { classic = 0, plain = 0 })
				r:Verdict(ns.Setting("rollLook") == pick and worn[pick] == 2 and worn.classic + worn.plain == 2,
					("ticked %s: setting %s, preview cards Classic %d, Plain %d"):format(pick,
						tostring(ns.Setting("rollLook")), worn.classic, worn.plain))
			end
			r:Shot("the Style tab, Classic ticked", { behind = SettingsPanel })
			r:Sleep(1.2)
			ns.TestKit.CloseSettings()
		end },
		{ key = "pages", title = "the preview and the Style tab", seconds = 12,
			proven = "rolllook q8a60: shots 104011 and 104015", run = function(r)
			if not Ready(r, "classic") then return end
			ns.OpenOptions("Roll Vision")
			r:Sleep(5.5) -- (the preview's drops all picked)
			r:Shot("the Vision tab's preview")
			r:Sleep(1.2)
			ns.OpenOptions("Roll Style")
			r:Sleep(1.5)
			r:Shot("the Style tab")
			r:Sleep(1.2)
			ns.TestKit.CloseSettings()
		end },
	},
})
