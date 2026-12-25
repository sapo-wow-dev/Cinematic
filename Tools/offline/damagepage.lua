-- Damage Vision's page (Visions/DamagePage.lua, 2026-12-26) in the Menu Lab's window: its picture and eight tiles, a
-- type picked, every line's control changes a setting, the lines that come with a type, every setting the old two
-- pages had still here, the old Style page's name opens it, and nothing runs with it paused, off or closed.
--   python -I Tools/offline/many.py --clients damagepage
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/damagepage-" .. client .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, kit = ns.GetDB(), ns.lowHealthKit
	local warned = #wow.warnings
	db.visionsAll, db.damageVision, db.damageVisionLook = true, true, true
	ns.OpenOptions("Damage Vision Look") -- (its old Style page's name)
	Flush(SettingsPanel, 0.6)
	local P = ns.cardPages and ns.cardPages["Damage Vision"]
	Check(P ~= nil, "the page is made")
	if not P then return end
	Check(P.pictureFrame:IsVisible(), "the old page's name opens it")
	P.Pause(false) -- (the lab holds it still for its pictures)
	Check(ns.SettingsPageCanvas("Damage Vision Look") == nil, "and that page is gone")

	-- Every setting the two old pages had is on it.
	local KEYS = { "damageVisionPlace", "damageVisionPlaceOf", "damageVisionCrown", "damageVisionRivalName", "damageVisionTotal",
		"damageVisionDots", "damageVisionLadderRows", "damageVisionLadderNames", "damageVisionDuring", "damageVisionHold",
		"damageVisionMeterHidden", "damageVisionCount", "damageVisionFrom", "damageVisionRecapBoss", "damageVisionRecapRun",
		"damageVisionLook", "damageVisionTexture", "damageVisionColors", "damageVisionChaseR", "damageVisionLeadR",
		"damageVisionBorder", "damageVisionBorderR", "damageVisionBarHeight", "damageVisionWidth", "damageVisionSmooth",
		"damageVisionSpark", "damageVisionFont", "damageVisionTextSize", "damageVisionOutline", "damageVisionShadow",
		"damageVisionTextColor", "damageVisionTextR", "damageVisionOpacity", "damageVisionTrack", "damageVisionPanel",
		"damageVisionSpot", "damageVisionSize",
		"damageVisionFrame", "damageVisionRunners", "damageVisionLadderMedals", "damageVisionPodiumNames", "damageVisionCallHold" }
	for _, key in ipairs(KEYS) do Check(P.controls[key] ~= nil, "on the page: " .. key) end

	-- A type picked: the setting, the picture, its line's name and its own lines.
	Check(#P.tiles == 8, "eight tiles", #P.tiles)
	P.Open(P.Own, true)
	local LINES = { gap = "Frame Their name Your total Your place Out of how many Crown",
		race = "Runners Dots Your place Out of how many Crown", duel = "Frame Their name Your place Out of how many Crown",
		medal = "Their name Crown", orb = "Crown", podium = "Names", call = "Stays",
		ladder = "Rows Names Medals Your place Out of how many Crown" }
	db.damageVisionPlace = true
	for i, tile in ipairs(P.tiles) do
		tile:Click()
		Flush(SettingsPanel, 0.05)
		Check(db.damageVisionStyle == tile.value, "tile " .. i .. " picks " .. tile.value, db.damageVisionStyle)
		Check(P.Own.text:GetText() == ns.DAMAGE_TYPE_NAMES[i][2], tile.value .. ": its line has its name", P.Own.text:GetText())
		local words = {}
		for _, row in ipairs(P.Own.sub.lines) do if row:IsShown() then words[#words + 1] = row.label end end
		Check(table.concat(words, " ") == LINES[tile.value], tile.value .. ": its own lines", table.concat(words, " "))
		for _, other in ipairs(P.tiles) do Check(other.shownPicked == (other == tile), tile.value .. ": only it lit") end
		local wide = P.copy:GetWidth() * P.copy:GetScale()
		local tall = P.copy:GetHeight() * P.copy:GetScale()
		Check(wide <= 560 and tall <= 164, tile.value .. ": fits the picture", ("%.0f x %.0f"):format(wide, tall))
		Check(tile.copy:GetWidth() * tile.copy:GetScale() <= 134.5 and tile.copy:GetHeight() * tile.copy:GetScale() <= 78,
			tile.value .. ": fits its tile")
	end

	-- Every control changes a setting; with the page off, none does.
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
			local to = row.slider:GetValue() == lo and hi or lo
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
	P.moreOpen = true
	db.damageVisionColors, db.damageVisionTextColor, db.damageVisionBorder, db.damageVisionSpot = "custom", "custom", "thin", "own"
	local function All(list, under, fn)
		for _, row in ipairs(list.lines) do
			if row.label then fn(row, under .. row.label) end
			if row.sub then All(row.sub, under .. row.label .. " > ", fn) end
		end
	end
	for _, card in ipairs(P.cards) do All(card, "", Use) end
	db.damageVision = false
	kit.Refresh()
	for _, card in ipairs(P.cards) do
		All(card, "", function(row, name)
			local was = Snap()
			if row.switch then row.switch:Click() Check(Changed(was) == nil, "page off > " .. name .. ": does nothing", Changed(was)) end
		end)
	end
	local style = db.damageVisionStyle
	P.tiles[style == "gap" and 2 or 1]:Click()
	Check(db.damageVisionStyle == style, "page off: a tile picks nothing")
	Check(not P.Loop:IsShown(), "page off: nothing runs")
	db.damageVision = true
	kit.Refresh()
	Check(P.Loop:IsShown(), "page on: the fight plays")

	-- The fight moves by itself once a second; paused, it doesn't.
	local update = P.Loop:GetScript("OnUpdate")
	local at = P.fight.t
	while P.fight.t == at do update(P.Loop, 0.05) end -- (from the start of a second)
	at = P.fight.t
	for _ = 1, 5 do update(P.Loop, 0.1) end
	Check(P.fight.t == at, "half a second: not drawn again", P.fight.t - at)
	for _ = 1, 6 do update(P.Loop, 0.1) end
	Check(P.fight.t == at + 1, "a second: one read on", P.fight.t - at)
	local places = {}
	for _ = 1, 40 do
		update(P.Loop, 1.01)
		places[P.copy.state.rank] = true
	end
	Check(places[1] and places[2] and places[3], "you go through the places")
	local eye = P.pictureFrame.eye
	Check(eye ~= nil, "the picture has its eye")
	if eye then
		-- (Hovered as the game does it: the tooltip needs an owner, 2026-12-25.)
		GameTooltip._owner = nil
		eye:GetScript("OnEnter")(eye)
		Check(GameTooltip._owner == eye, "the eye hovered: its tooltip is on it")
		eye:GetScript("OnLeave")(eye)
		eye:Click()
		Check(not P.Loop:IsShown(), "its eye stops the fight")
		eye:Click()
		Check(P.Loop:IsShown(), "and starts it")
	end

	-- The look's own switch off: only that switch, no lines that would do nothing.
	db.damageVisionLook = false
	kit.Refresh()
	local seen = {}
	for _, row in ipairs(P.moreCard.lines) do if row:IsShown() then seen[#seen + 1] = row.label end end
	Check(table.concat(seen, " ") == "Its own look Position", "its look off: only the switch and Position", table.concat(seen, " "))
	db.damageVisionLook = true
	kit.Refresh()

	-- The Studio's stage is made of the same display.
	local stage = ns.MakeDamageVisionPreview(UIParent, 400)
	Check(stage ~= nil and stage.place ~= nil and stage.rows ~= nil and pcall(stage.Refresh, stage), "Studio's stage")

	-- What a second costs: the picture and eight tiles.
	collectgarbage() collectgarbage("stop")
	local before, clock = collectgarbage("count"), os.clock()
	for _ = 1, 100 do update(P.Loop, 1.01) end
	print(("cost: %.2f ms and %.1f KB a second (offline)"):format((os.clock() - clock) * 10, (collectgarbage("count") - before) / 100))
	collectgarbage("restart")
	for i = warned + 1, #wow.warnings do Check(false, "a warning", wow.warnings[i]) end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=damage")
os.remove(out)
print(fails == 0 and ("PASS damagepage: %d checks"):format(tried) or ("FAIL damagepage: %d of %d"):format(fails, tried))
if fails > 0 then os.exit(1) end
