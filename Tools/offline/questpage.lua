-- Quest Vision's page (Visions/QuestPage.lua, 2026-12-25) in the Menu Lab's window: five rows, every setting the three old
-- tabs had still here, every control changes a setting, a look picked, the two old tabs' names open it, the picture's
-- story from start to end, and nothing runs with it still, off or closed.
--   python -I Tools/offline/many.py --clients questpage
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/questpage-" .. client .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, kit = ns.GetDB(), ns.lowHealthKit
	local warned = #wow.warnings
	db.visionsAll, db.questVision, db.handlePlates = true, true, true
	for _, old in ipairs({ "Quest Talk Style", "Quest Item Style" }) do
		ns.OpenOptions(old)
		Flush(SettingsPanel, 0.6)
		local P = ns.cardPages and ns.cardPages["Quest Vision"]
		Check(P and P.pictureFrame:IsVisible(), old .. ": opens the page")
		Check(ns.SettingsPageCanvas(old) == nil, old .. ": gone")
	end
	local P = ns.cardPages["Quest Vision"]
	if not P then return end

	-- Every setting the three old tabs had, and the new ones.
	local KEYS = { "questMobsMark", "questMobsPlate", "questMobsName", "targetQuestIcon", "plateAlwaysPartQuestIcon",
		"questMarkStyle", "questMarkStyleEnemy", "questMarkFills", "questMarkBurst", "questMarkSize", "questItemButton",
		"questItemFade", "questObjectGlow",
		"questItemSize", "questItemShape", "questItemFrame", "questItemFrameSize", "questItemFrameR", "questItemZoom",
		"questItemGlow", "questItemGlowColor", "questItemGlowR", "questItemCooldown", "questItemNumbers", "questItemKey",
		"questItemFont", "questItemOutline", "questItemOutlineR", "questItemShadow", "questItemTextColor", "questItemTextR",
		"questTalk", "questTalkFade", "questTalkPadGame", "questTalkPlace", "questTalkTopGap", "questTalkStill",
		"questTalkCamMove", "questTalkShopFollow", "questTalkStyle", "questTalkAlpha", "questTalkCardSame", "questTalkPortrait",
		"questTalkScale", "questTalkLines", "questTalkCardSide", "questTalkListY", "questTalkFont", "questTalkTextSize",
		"questTalkNumberAlpha", "questTalkOutline", "questTalkShadow", "questTalkTextColor", "questTalkTextR",
		"questTalkGameButton", "questTalkKeys" }
	if GetCVar("SoftTargetIconGameObject") ~= nil then KEYS[#KEYS + 1] = "hideObjectIcons" end
	if C_TalkingHead then KEYS[#KEYS + 1] = "talkingHeadRepeats" end
	for _, key in ipairs(KEYS) do
		Check(P.controls[key] ~= nil, "on the page: " .. key)
		Check(ns.DEFAULTS[key] ~= nil, "has a default: " .. key)
	end

	-- (Quest Sense, hidden for now.)
	Check(ns.questSenseParked and not P.rows.sense and not P.senseKey, "no Quest Sense row")
	for _, key in ipairs({ "questSense", "questSenseTime", "questSenseDim", "questSenseOnly" }) do
		Check(P.controls[key] == nil, "not on the page: " .. key)
	end

	-- Quest item button and Dialogue: as Quest objects below, only for who has them on.
	for id, key in pairs({ item = "questItemButton", dialogue = "questTalk" }) do
		local row = P.rows[id]
		Check(ns.DEFAULTS[key] == false, id .. ": off to start with")
		db[key] = false
		wipe(ns.questRowsSeen) -- (the lab's own clicks turned each switch on)
		P.Layout()
		Check(not row:IsShown() and not row.searchAlways and not row.sub.host.searchAlways, id .. ": no row, not found by a search")
		db[key] = true
		P.Layout()
		Check(row:IsShown() and row.searchAlways and row.sub.host.searchAlways, id .. ": on already: its row, found with its lines")
		db[key] = false
		P.Layout()
		Check(row:IsShown(), id .. ": turned off: the row still there to turn it on again")
	end
	-- (With both off: the story shows neither, and ends with the farmer's mark, no empty wait after it.)
	do
		wipe(ns.questRowsSeen)
		P.Layout()
		local n, seen, last = 0, false, 0
		for _, row in ipairs(P.cards[1].lines) do if row.label and row:IsShown() then n = n + 1 end end
		Check(n == 1 and P.rows.marks:IsShown(), "a new player: one row, Marks", n)
		local short = P.StorySeconds()
		for t = 0, short, 0.05 do
			P.story.Draw(t, nil, true, t)
			seen = seen or P.story.item:IsShown() or P.story.talk:IsShown()
			if P.story.friendMark:IsShown() and P.story.friendMark:GetAlpha() > 0 then last = t end
		end
		Check(not seen, "no item button or dialogue in its story")
		Check(short > last and short - last < 0.6, "its story ends as the last mark goes", short .. ", " .. last)
		db.questTalk = true
		Check(P.StorySeconds() == 13.2, "Dialogue on: the whole story", P.StorySeconds())
		P.story.Draw(nil, nil, true)
	end

	-- Quest objects: no row, no crate, unless you have it on; turned off there, the row stays till a reload.
	Check(db.questObjectGlow == false, "Quest objects off to start with", db.questObjectGlow)
	wipe(ns.questRowsSeen)
	P.Layout()
	Check(not P.rows.objects:IsShown(), "no Quest objects row to start with")
	Check(not P.rows.objects.searchAlways and not P.rows.objects.sub.host.searchAlways, "nor found by a search")
	P.Layout()
	Check(not P.story.crate:IsShown() and not P.story.light:IsShown(), "no crate in the picture")
	local plain = true
	for t = 0, 13.1, 0.05 do
		P.story.Draw(t, nil, true, t)
		plain = plain and not P.story.crate:IsShown() and not P.story.light:IsShown() and not (t > 6.5 and P.story.burst:IsShown())
	end
	Check(plain, "nor in its story, nor its burst")
	db.questObjectGlow = true
	P.Layout()
	Check(P.rows.objects:IsShown() and P.story.crate:IsShown(), "on already: its row and its crate")
	db.questObjectGlow = false
	P.Layout()
	Check(P.rows.objects:IsShown() and not P.story.crate:IsShown(), "turned off: the row still there to turn it on again")
	db.questObjectGlow, db.questItemButton, db.questTalk = true, true, true
	P.Layout()

	-- Looks: tiles.
	local function Shown()
		local n = 0
		for _, tile in ipairs(P.tiles) do if tile.here then n = n + 1 end end
		return n
	end
	P.Open(P.rows.marks, true)
	Check(Shown() == 9, "six marks and three lights", Shown())
	for _, tile in ipairs(P.tiles) do
		if tile.value ~= "none" then
			local key = tile.mark and "questMarkLook" or "questObjectLook"
			P.Open(tile.mark and P.rows.marks or P.rows.objects, true)
			db[key] = "x"
			tile:Click()
			Check(db[key] == tile.value, "tile picks " .. tile.value, db[key])
			Check(tile.shownPicked == true, tile.value .. ": lit")
			if tile.mark then
				Check((ns.QuestMarkArt(tile.mark) ~= nil and ns.QuestMarkArt(tile.mark):IsShown()) == ns.QuestLookDrawn(tile.value),
					tile.value .. ": drawn its way")
			end
		end
	end
	P.Open(P.rows.dialogue, true)
	Check(P.story.crate:IsShown() == false, "the crate isn't behind the dialogue's words")
	P.Open(P.rows.dialogue, false)
	Check(P.story.crate:IsShown() == true, "...and is there else")
	P.Open(P.rows.marks, true)
	db.questMarkLook = "none"
	kit.Refresh()
	Check(Shown() == 10, "No mark: its tile only while picked", Shown())
	local last = 0
	for _, tile in ipairs(P.tiles) do
		if tile.mark and tile.here then last = math.max(last, (select(4, tile:GetPoint(1))) + tile:GetWidth()) end
	end
	Check(last <= 552, "seven tiles inside the card", last)
	db.questMarkLook = "medal"
	kit.Refresh()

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
	P.moreOpen = true
	for _, card in ipairs(P.cards) do All(card, "", Use) end
	for _, key in ipairs({ "questMobsPlate", "questMobsName", "targetQuestIcon" }) do
		local was = db[key]
		P.controls[key]:Click()
		Check(db[key] == not was, "Also show: " .. key)
		P.controls[key]:Click()
	end
	-- (A line's lines go with what they're for.)
	local function Words(sub)
		local seen = {}
		for _, row in ipairs(sub.lines) do if row.label and row:IsShown() then seen[row.label] = true end end
		return seen
	end
	P.Open(P.rows.marks, true)
	Check(Words(P.rows.marks.sub)["Fills as you progress"] and not Words(P.rows.marks.sub).Friendly, "Medal: fills, no icons to pick")
	db.questMarkLook = "own"
	kit.Refresh()
	Check(Words(P.rows.marks.sub).Friendly and not Words(P.rows.marks.sub)["Fills as you progress"], "Your own: two icons, no fill")
	db.questMarkLook = "medal"

	-- The Nameplates page off (a new install's): Marks says so and has its switch.
	db.handlePlates = false
	P.Open(P.rows.marks, true)
	kit.Refresh()
	Check(Words(P.rows.marks.sub)["Nameplates page"], "Nameplates page off: its switch under Marks")
	P.controls.handlePlates:Click()
	kit.Refresh()
	Check(db.handlePlates == true and not Words(P.rows.marks.sub)["Nameplates page"], "its switch turns it on, and the line goes")
	-- (A row's words end before its switch, and start after its name.)
	for id, row in pairs(P.rows) do
		local _, _, _, x = row.value:GetPoint(1)
		Check(x == 200 and x + row.value:GetWidth() <= row:GetWidth() - 72, id .. ": its words clear of its switch", x)
	end

	-- The picture: still, each row open, and its whole story.
	local S = P.story
	db.questMobsMark, db.questObjectGlow, db.questSense, db.questItemButton, db.questTalk = true, true, true, true, true
	db.questMarkBurst = true
	for id, want in pairs({ marks = "foe", objects = "light", item = "item", dialogue = "talk" }) do
		P.Open(P.rows[id], true)
		Check(S.item:IsShown() == (id == "item") and S.talk:IsShown() == (id == "dialogue")
			and S.light:IsShown() == (id == "objects") and S.foeMark:IsShown() == (id == "marks"),
			"open " .. id .. ": the picture shows its " .. want)
		Check(P.alive:IsShown() == (id == "objects"), "open " .. id .. ": a loop only for what moves")
	end
	Check(S.dark:GetAlpha() == 0, "never dark")
	db.questSenseOnly = true
	P.Open(P.rows.marks, true)
	Check(S.foeMark:IsShown(), "Marks show only then, saved from before: the picture keeps its marks")
	db.questSenseOnly = false
	local seen = {}
	for t = 0, 13.1, 0.05 do
		S.Draw(t, nil, true, t)
		if S.burst:IsShown() then seen.burst = (seen.burst or 0) + 1 end
		if S.item:IsShown() then seen.item = true end
		if S.talk:IsShown() then seen.talk = true end
		if S.foeMark:IsShown() then seen.foe = true end
		if t > 4.7 and S.foeMark:IsShown() then seen.late = true end
	end
	Check(seen.foe and seen.item and seen.talk and not seen.late, "the story: the mark, the item, the talk")
	Check(seen.burst and seen.burst > 40 and seen.burst < 52, "two bursts, 1.2 seconds each", seen.burst)
	db.questMarkBurst = false
	S.Draw(4.8, nil, true, 4.8)
	Check(not S.burst:IsShown(), "Burst off: none")
	db.questMarkBurst = true
	S.Draw(nil, nil, true)

	db.questVision = false
	kit.Refresh()
	for _, card in ipairs(P.cards) do
		All(card, "", function(row, name)
			local was = Snap()
			if row.switch then row.switch:Click() Check(Changed(was) == nil, "page off > " .. name .. ": does nothing", Changed(was)) end
		end)
	end
	Check(not P.alive:IsShown(), "page off: nothing runs")
	Check(S.over:GetAlpha() == 0, "page off: no marks on the picture")
	db.questVision = true
	kit.Refresh()

	local stage = ns.MakeQuestItemPreview(UIParent, 400)
	Check(stage ~= nil and pcall(stage.Refresh, stage), "Studio's item button")
	stage = ns.MakeQuestTalkPreview(UIParent, 400)
	Check(stage ~= nil and pcall(stage.Refresh, stage), "Studio's dialogue")

	P.Open(P.rows.objects, true)
	collectgarbage() collectgarbage("stop")
	local before, clock = collectgarbage("count"), os.clock()
	for i = 1, 600 do S.Draw(nil, "objects", true, i / 60) end
	print(("cost: %.3f ms and %.2f KB a frame with its light moving (offline)"):format((os.clock() - clock) / 0.6,
		(collectgarbage("count") - before) / 600))
	collectgarbage("restart")
	for i = warned + 1, #wow.warnings do Check(false, "a warning", wow.warnings[i]) end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=quest vision")
os.remove(out)
print(fails == 0 and ("PASS questpage: %d checks"):format(tried) or ("FAIL questpage: %d of %d"):format(fails, tried))
if fails > 0 or tried == 0 then os.exit(1) end
