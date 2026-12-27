-- Roll Vision's page (Visions/RollPage.lua, 2026-12-25) in the Menu Lab's window: every setting its two old tabs had
-- still here, every control changes a setting, the old Style tab's name opens it, a line with nothing to open has no
-- arrow, the picture's card follows the window's own rules (each quality's Show, Usable, Best, Max, and the rest), its
-- roll from the drop to its end, and nothing runs with it still, off or closed.
--   python -I Tools/offline/many.py --clients rollpage
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/rollpage-" .. client .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, kit = ns.GetDB(), ns.lowHealthKit
	local warned = #wow.warnings
	if not ns.hasRollWindow then
		Check(ns.SettingsPageCanvas("Roll Vision") == nil, "no loot history: no page")
		return
	end
	db.visionsAll, db.rollWindow, db.styleGeneral, db.rollStyle = true, true, true, true
	ns.OpenOptions("Roll Style")
	Flush(SettingsPanel, 0.6)
	local P = ns.cardPages and ns.cardPages["Roll Vision"]
	Check(P and P.pictureFrame:IsVisible(), "the old Style tab's name opens the page")
	Check(ns.SettingsPageCanvas("Roll Style") == nil, "the old Style tab: gone")
	if not P then return end

	-- Every setting the two old tabs had.
	local KEYS = { "rollStyle", "rollLook", "rollPanel", "rollAlpha", "rollBarTexture", "rollBarColor", "rollBarR",
		"rollBarGround", "rollBarHeight", "rollDensity", "rollPicks", "rollNeedR", "rollGreedR", "rollTransmogR", "rollNumbers",
		"rollWinner", "rollWinnerColor", "rollWinnerR", "rollFont", "rollTextSize", "rollOutline", "rollShadow", "rollPlace",
		"rollMaxPanels", "rollShowSelf", "rollAlwaysNeed", "rollFooterParty", "rollFade",
		"rollTakeOver" }
	for _, group in ipairs({ "Party", "Raid" }) do
		for _, quality in ipairs({ "Uncommon", "Rare", "Epic", "Legendary" }) do
			for _, rule in ipairs({ "Show", "Usable", "Best", "Max" }) do KEYS[#KEYS + 1] = "roll" .. rule .. group .. quality end
		end
	end
	for _, key in ipairs(KEYS) do
		Check(P.controls[key] ~= nil, "on the page: " .. key)
		Check(ns.DEFAULTS[key] ~= nil, "has a default: " .. key)
	end

	-- Every control changes a setting; with the page off, no switch does.
	local function Snap()
		local made = {}
		for key, value in pairs(db) do if type(value) ~= "table" then made[key] = value end end
		return made
	end
	local function Changed(was)
		for key, value in pairs(Snap()) do if was[key] ~= value then return key end end
		return nil
	end
	local function PutBack(was)
		for key in pairs(Snap()) do if was[key] == nil then db[key] = nil end end
		for key, value in pairs(was) do db[key] = value end
		kit.Refresh()
	end
	local function Use(row, name)
		local was = Snap()
		if row.switch then
			row.switch:Click()
			Check(Changed(was) ~= nil, name .. ": its switch changes a setting")
			PutBack(was)
		end
		if row.slider then
			local lo, hi = row.slider:GetMinMaxValues()
			local to = lo
			if math.abs((db[row.slider.settingKey] or 0) * (hi > 20 and 100 or 1) - lo) < 0.01 then to = hi end
			row.slider:SetValue(to)
			row.slider:GetScript("OnValueChanged")(row.slider, to)
			Check(Changed(was) ~= nil, name .. ": its slider changes a setting")
			PutBack(was)
		end
		for _, button in ipairs(row.picks and row.picks.buttons or {}) do
			for _, other in ipairs(row.picks.buttons) do if other ~= button then other:Click() break end end
			local before = Snap()
			button:Click()
			Check(Changed(before) ~= nil, name .. ": picks " .. tostring(button.value))
			PutBack(was)
		end
	end
	local function All(list, under, fn)
		for _, row in ipairs(list.lines) do
			if row.label then fn(row, under .. row.label) end
			if row.sub then All(row.sub, under .. row.label .. " > ", fn) end
		end
	end
	for _, card in ipairs(P.cards) do All(card, "", Use) end

	-- Show who passed: one pick for two settings.
	local passed = P.controls.rollFooterParty
	for value, want in pairs({ off = { false, false }, party = { true, false }, raid = { false, true }, both = { true, true } }) do
		for _, button in ipairs(passed.buttons) do if button.value == value then button:Click() end end
		Check(db.rollFooterParty == want[1] and db.rollFooterRaid == want[2], "Show who passed: " .. value)
	end

	-- What there's nothing to say about isn't there.
	local function Words(sub)
		local seen = {}
		for _, row in ipairs(sub.lines) do if row.label and row:IsShown() then seen[row.label] = true end end
		return seen
	end
	local rare = P.rows.Party[2]
	for value, want in pairs({ off = false, winner = true, all = true }) do
		db.rollShowPartyRare = "all"
		P.Open(rare, true)
		db.rollShowPartyRare = value
		kit.Refresh()
		Check(rare.chev:IsShown() == want and rare.sub.host:IsShown() == want, "Rare on " .. value .. ": opens or not")
		if want then
			local words = Words(rare.sub)
			Check(words["Only items I can use"] and (words["Players listed"] or false) == (value == "all"),
				"Rare on " .. value .. ": its rules")
		end
	end
	P.Open(rare, true)
	P.groupPicks.buttons[2]:Click()
	Check(P.At() == "Raid" and P.rows.Raid[2]:IsShown() and not rare:IsShown() and P.rows.Raid[2].sub.host:IsShown(),
		"Raid: its rows, the open quality still open")
	P.groupPicks.buttons[1]:Click()
	P.Open(rare, false)
	db.rollLook = "classic"
	P.Open(P.look, true)
	Check(not Words(P.look.sub).Background and not Words(P.look.sub)["Time left"] and Words(P.look.sub).Text, "Classic: only what it follows")
	db.rollLook = "plain"
	kit.Refresh()
	Check(Words(P.look.sub).Background and Words(P.look.sub)["Time left"], "Plain: its own")
	local _, _, _, x = P.look.value:GetPoint(1)
	Check(P.look.value:GetText() == "Plain" and x == 200, "Look says which, clear of its switch", x)
	db.styleGeneral = false
	kit.Refresh()
	Check(P.look:IsShown(), "Enable Style off: Look stays, a Vision's own (since 2026-12-25)")
	db.styleOffOld = true
	kit.Refresh()
	Check(not P.look:IsShown(), "off since before that: no Look, as it was for them")
	db.styleOffOld = false
	db.styleGeneral = true
	kit.Refresh()

	-- The picture's card, by the window's rules: who's on it (you: the second of the party's five), and whether there is one.
	local S = P.scene
	local you = UnitName("player")
	local function At(quality, t, set, group)
		for key, value in pairs(set or {}) do db[key] = value end
		local call = S.Draw(group or "Party", quality, t, true)
		local n, mine = 0, false
		for _, row in ipairs(S.card.rows) do
			if row:IsShown() then
				n = n + 1
				if (row.name:GetText() or ""):find(you, 1, true) then mine = true end
			end
		end
		return call, n, mine
	end
	for _, group in ipairs({ "Party", "Raid" }) do
		for _, quality in ipairs({ "Uncommon", "Rare", "Epic", "Legendary" }) do
			db["rollShow" .. group .. quality], db["rollUsable" .. group .. quality] = "all", false
			db["rollBest" .. group .. quality], db["rollMax" .. group .. quality] = false, 5
		end
	end
	local mine
	local call, n = At(2, 5, { rollAlwaysNeed = false, rollShowSelf = false, rollFooterParty = false, rollFooterRaid = false })
	Check(call == "add" and n == 5, "Rare, All rolls: all five", n)
	Check(At(4, 5, { rollShowPartyLegendary = "off" }) == "off", "Legendary on Off: no card")
	Check(At(4, 5, { rollAlwaysNeed = true }) == "add", "...you need it, Always show items I need: a card")
	Check(At(4, 1) == "off", "...not before you pick")
	Check(At(4, 5, { rollAlwaysNeed = false, rollShowPartyLegendary = "winner" }) == "wait", "Legendary on Winner, rolling: none yet")
	call, n = At(4, 7)
	Check(call == "add" and n == 1, "...won: the winner alone", tostring(call) .. " " .. n)
	Check(At(3, 5, { rollUsablePartyEpic = true }) == "unusable", "an Epic you can't use, Only items I can use: none")
	Check(At(3, 5, { rollUsablePartyEpic = false }) == "add", "...off: a card")
	call, n, mine = At(2, 5, { rollBestPartyRare = true })
	Check(call == "add" and n == 1 and not mine, "Rare, Hide Greed: who needs it", n)
	_, n, mine = At(2, 5, { rollShowSelf = true })
	Check(n == 2 and mine, "...and Always show my roll: you too", n)
	_, n, mine = At(2, 5, { rollBestPartyRare = false, rollMaxPartyRare = 2 })
	Check(n == 3 and mine, "Rare, 2 players and you", n)
	Check(not S.card.passed:IsShown(), "Show who passed off: no lines under")
	At(2, 5, { rollFooterParty = true })
	Check(S.card.passed:IsShown(), "...Party: lines under")
	At(2, 5, { rollMaxRaidRare = 3, rollShowSelf = false }, "Raid")
	_, n = At(2, 5, nil, "Raid")
	Check(n == 3 and not S.card.passed:IsShown(), "Raid: its own rules", n)
	Check(At(2, 9.6) == "gone", "3 seconds after the roll: gone")

	-- In place of the game's roll window: your buttons on the picture's card till you pick, on a quality set to Off too.
	local function Buttons() return S.card.pickBar ~= nil and S.card.pickBar:IsShown() end
	At(2, 1)
	Check(not Buttons(), "off: no buttons on the card")
	P.controls.rollTakeOver:Click()
	Check(db.rollTakeOver == true and Buttons() and select(2, P.At()) == 2, "Replace the game's roll window: the picture has the buttons")
	Check(S.card.bar:IsShown(), "...and the time left")
	Check(At(2, 5) == "add" and not Buttons(), "...you've picked: no buttons")
	Check(At(2, 1, { rollShowPartyRare = "off" }) == "add" and Buttons(), "Rare on Off, yours to pick: a card")
	Check(At(2, 5) == "off", "...picked: none")
	db.rollShowPartyRare = "all"
	P.controls.rollTakeOver:Click()
	Check(db.rollTakeOver == false and not Buttons(), "...off again")

	-- Which item, and its place: the quality last touched, faint with no card, inside the picture.
	db.rollShowPartyUncommon, db.rollShowPartyLegendary = "all", "all"
	for q, row in ipairs(P.rows.Party) do
		P.Open(row, true)
		Check(select(2, P.At()) == q and S.drop.quality == q + 1 and S.card.link == S.drop.info.itemHyperlink,
			"open " .. row.label .. ": it's in the picture", S.drop.quality)
		Check(P.board:GetAlpha() == 1, row.label .. ": lit")
		Check(P.board:GetHeight() * P.board:GetScale() <= 196 - 27.9, row.label .. ": inside the picture",
			P.board:GetHeight() * P.board:GetScale())
	end
	P.controls.rollShowPartyRare.buttons[1]:Click()
	Check(select(2, P.At()) == 2 and P.board:GetAlpha() < 0.5, "Rare set to Off: Rare, faint", P.board:GetAlpha())
	P.controls.rollShowPartyRare.buttons[3]:Click()
	Check(P.board:GetAlpha() == 1, "...back on: lit")
	db.rollTextSize, db.rollMaxRaidRare = 1.4, 10
	P.groupPicks.buttons[2]:Click()
	Check(P.board:GetHeight() * P.board:GetScale() <= 168.1, "eight players, text 140%: still inside", P.board:GetHeight() * P.board:GetScale())
	P.groupPicks.buttons[1]:Click()
	db.rollTextSize = 1

	-- The eye: a roll from the drop to its end, filled only as something happens.
	P.Open(P.look, true)
	P.Open(P.bar, true)
	Check(S.card.bar:IsShown(), "Time left open: the bar's in the picture")
	P.Open(P.bar, false)
	Check(not S.card.bar:IsShown(), "...else it's won")
	local filled = 0
	for t = 0, S.SECONDS, 0.05 do
		local _, height = S.Draw("Party", 2, t)
		if height then filled = filled + 1 end
	end
	Check(filled <= 9, "a roll fills the card once a pick", filled)
	P.pictureFrame.eye:GetScript("OnClick")(P.pictureFrame.eye, "LeftButton")
	Check(P.pictureFrame.Playing(), "the eye plays it")
	ns.StopShowMe()
	Check(not P.pictureFrame.Playing() and P.board:GetAlpha() == 1, "stopped: still again")

	db.rollWindow = false
	kit.Refresh()
	for _, card in ipairs(P.cards) do
		All(card, "", function(row, name)
			local was = Snap()
			if row.switch then row.switch:Click() Check(Changed(was) == nil, "page off > " .. name .. ": does nothing", Changed(was)) end
		end)
	end
	Check(P.board:GetAlpha() < 0.5, "page off: the card's faint")
	db.rollWindow = true
	kit.Refresh()

	collectgarbage() collectgarbage("stop")
	local before, clock = collectgarbage("count"), os.clock()
	for i = 1, 600 do S.Draw("Party", 2, i / 60) end
	print(("cost: %.3f ms and %.2f KB a frame while it plays (offline)"):format((os.clock() - clock) / 0.6,
		(collectgarbage("count") - before) / 600))
	collectgarbage("restart")
	for i = warned + 1, #wow.warnings do Check(false, "a warning", wow.warnings[i]) end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=roll vision")
os.remove(out)
print(fails == 0 and ("PASS rollpage: %d checks"):format(tried) or ("FAIL rollpage: %d of %d"):format(fails, tried))
if fails > 0 or tried == 0 then os.exit(1) end
