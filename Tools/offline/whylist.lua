-- The /cine why window's list (UI/WhyList.lua): its groups, an open line, Always show and its undo in every order,
-- the search, the red box, the two lists, and that filling it again makes nothing new.
--   python -I Tools/offline/run.py Tools/offline/whylist.lua forever|retail < /dev/null
local client = arg and arg[1] or "forever"
local now, fighting = 1000, false
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	rawset(_G, "CinematicDB", { resetKept = true })
end)
InCombatLockdown = function() return fighting end
GetTime = function() return now end
-- luacheck: pop
local db, L = ns.db, ns.L
db.handleFrames, db.handleAddonFrames = true, true
ns.EditModeActive = function() return false end
ns.lastCinematic = true
local fails = 0
local function Check(name, ok, got)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (got ~= nil and " (" .. tostring(got) .. ")" or ""))
end

-- A stand-in frame for each row, side by side across the screen (1920 x 1080 at the scale the stand-ins have).
local entries, byKey, rows = {}, {}, 0
for _, item in ipairs(ns.COMBAT_SHOW) do
	if not item.key:find("^addon:") then
		local frame = CreateFrame("Frame", nil, UIParent)
		frame.SetAlpha, frame.GetAlpha = function() end, function() return 1 end
		local x, y = (rows % 10) * 80 + 10, math.floor(rows / 10) * 60 + 10
		frame.GetRect = function() return x, y, 60, 40 end
		frame.GetEffectiveScale = function() return 1 end
		frame.IsVisible, frame.IsShown = function() return true end, function() return true end
		rows = rows + 1
		local entry = { frame = frame, name = item.frames and item.frames[1] or "WhyList_" .. item.key,
			group = item.groups and item.groups[1] or item.key }
		entries[#entries + 1] = entry
		byKey[item.key] = byKey[item.key] or entry
		table.insert(ns.managed, 1, entry)
	end
end
-- luacheck: push ignore 122
UIParent.GetWidth, UIParent.GetHeight = function() return 1000 end, function() return 700 end
UIParent.GetEffectiveScale = function() return 1 end
-- luacheck: pop
local function Note(target)
	for _, entry in ipairs(entries) do
		ns.WhyNote(entry, target or 0, ns.why.RowKey(entry), ns.lastCinematic, {}, {}, nil, nil, nil, nil, nil, false, nil, false, nil, {},
			nil, nil, nil, {}, nil, {})
	end
end

Note()
ns.WhyWindowTab("interface")
Note()
local view = ns.WhyWindowView()
if not view then Check("the window has its list", false) os.exit(1) end
local function Refill()
	Note()
	ns.WhyFill(view, true)
end
Refill()
local function Lines()
	local out = {}
	for _, line in ipairs(view.lines) do if line:IsShown() then out[#out + 1] = line end end
	return out
end
local function LineOf(what)
	for _, line in ipairs(Lines()) do if line.key == what or line.group == what then return line end end
end
local function Click(line) line:GetScript("OnClick")(line, "LeftButton") end

-- 1. Shut: a line a group, few enough to see at once; every row is in one.
Check("shut: a dozen or two lines, not a hundred", #Lines() >= 12 and #Lines() <= 26, #Lines())
local function Titles()
	local out = {}
	for _, heading in ipairs(view.headings) do if heading:IsShown() then out[#out + 1] = heading:GetText() end end
	return table.concat(out, "|")
end
local lost = {}
for _, item in ipairs((ns.WhyGather("interface"))) do
	if not item.parent and item.entry and ns.WhyGroupOf(item) == "other" then lost[#lost + 1] = item.key end
end
Check("every frame's row has a group of its own page", #lost == 0, table.concat(lost, " "))
Check("bars: hidden, with what brings them back", LineOf("HUD:bars") and LineOf("HUD:bars").side == "down"
	and LineOf("HUD:bars").value:GetText() ~= "", LineOf("HUD:bars") and LineOf("HUD:bars").value:GetText())
Check("no red box with no fight", #view.fightList == 0)

-- 2. A group opens to its frames, a frame to its reasons; one of each at a time.
Click(LineOf("HUD:units"))
Check("a group opens to its frames", LineOf("player") ~= nil and LineOf("target") ~= nil)
Click(LineOf("player"))
Check("a frame opens", view.detail:IsShown() and view.detail.item.key == "player")
Click(LineOf("target"))
Check("another opened shuts it", view.detail.item.key == "target" and view.openKey == "target")
db.combatShow.target, db.enemyShow.target, db.friendlyShow.target, db.cineShow.target = true, true, false, false
Refill()
local words = {}
for _, line in ipairs(view.detail.lines) do if line:IsShown() then words[#words + 1] = line.text:GetText() end end
local said = table.concat(words, "|")
Check("its reasons are the Interface pages' words, in their order", said:find(ns.ShowRow.WORD_NAMES.combat .. "|" .. ns.ShowRow.WORD_NAMES.enemy, 1, true) ~= nil, said)
Check("nothing says a tick is missing beside them", not said:find("nothing ticked", 1, true))
Click(LineOf("target"))
Check("clicked again it shuts, its answer beside its name", not view.detail:IsShown() and LineOf("target").value:GetText()
	== ns.ShowRow.WORD_NAMES.combat .. ns.ShowRow.DOT .. ns.ShowRow.WORD_NAMES.enemy, LineOf("target").value:GetText())
Click(LineOf("HUD:units"))
Check("the group shuts", LineOf("player") == nil)

-- 2b. More reasons than two that aren't words wait behind "N more"; the switch stays near the name.
do
	local item = { key = "swing", title = "x", status = "hidden", reasons = {} }
	for i = 1, 5 do item.reasons[i] = { state = "off", text = "long " .. i } end
	item.reasons[6] = { state = "off", text = "In combat", word = "In combat", at = 1 }
	local real = ns.whyRows.InterfaceTops
	ns.whyRows.InterfaceTops = function(...)
		local tops = real(...)
		for _, each in ipairs(tops) do if each.key == "swing" then each.reasons, each.main = item.reasons, item.reasons[6] end end
		return tops
	end
	ns.WhyWindowTab("interface", "swing")
	Refill()
	local function Count() local n, last = 0, nil for _, line in ipairs(view.detail.lines) do if line:IsShown() then n, last = n + 1, line end end return n, last end
	local n, last = Count()
	Check("five long reasons: one line for them", n == 2 and last.more, last.text:GetText())
	last:GetScript("OnClick")(last)
	Check("clicked: all of them", Count() == 6, (Count()))
	ns.whyRows.InterfaceTops = real
	ns.WhyWindowTab("interface")
end

-- 3. Opened from elsewhere: a part under its frame, its group with it.
ns.WhyWindowTab("interface", "minimapclock", nil, "minimap")
Refill()
Check("opened at a part: it's open under its frame", view.detail:IsShown() and view.detail.item.key == "minimapclock" and LineOf("minimap") ~= nil)
Click(LineOf("minimapclock"))
Check("a part shut leaves its frame open", view.detail:IsShown() and view.detail.item.key == "minimap")

-- 4. Always show: what one ticks its undo puts back, whatever the order (each row alone, then each pair that follows one another).
local function Kept()
	local out = {}
	for key, on in pairs(db.cineShow) do out[#out + 1] = key .. "=" .. tostring(on) end
	table.sort(out)
	return table.concat(out, " ")
end
local can = {}
for _, item in ipairs(ns.COMBAT_SHOW) do
	if not item.key:find("^addon:") and ns.CanShowRowAlways(item.key) then can[#can + 1] = item.key end
end
local wrong, tried = {}, 0
local start = Kept()
for _, a in ipairs(can) do
	for _, b in ipairs(can) do
		if a ~= b then
			for order = 1, 2 do
				ns.WhySetAlways(a)
				if ns.CanShowRowAlways(b) then
					tried = tried + 1
					ns.WhySetAlways(b)
					if not (ns.IsCineShowOn(a) and ns.IsCineShowOn(b)) then wrong[#wrong + 1] = a .. "+" .. b .. " not both on" end
					ns.WhySetAlways(order == 1 and a or b)
					if not ns.IsCineShowOn(order == 1 and b or a) then wrong[#wrong + 1] = a .. "+" .. b .. ": one off took the other" end
					ns.WhySetAlways(order == 1 and b or a)
				else
					ns.WhySetAlways(a)
				end
				if Kept() ~= start then
					wrong[#wrong + 1] = a .. "+" .. b .. " order " .. order .. " left something"
					for key in pairs(db.cineShow) do db.cineShow[key] = nil end
					for key, on in start:gmatch("(%S+)=(%S+)") do db.cineShow[key] = on == "true" end
				end
			end
		end
	end
end
Check("Always show: on and off in every order leaves the ticks as they were", #wrong == 0 and tried > 100,
	("%d pairs, %d wrong: %s"):format(tried, #wrong, table.concat(wrong, "; ", 1, math.min(4, #wrong))))

-- 5. The search: by name, by what players call it, a part too; nothing found says so.
local function Search(text)
	view.box:SetText(text)
	view.box:GetScript("OnTextChanged")(view.box)
	view.search = text
	Refill()
end
Search("health bar")
Check("search: what players call it finds the player frame", LineOf("player") ~= nil, #Lines())
Search("clock")
Check("search: a part by its name", LineOf("minimapclock") ~= nil)
Search("qqzzxx")
Check("search: nothing found says so", #Lines() == 0 and view.empty:IsShown())
Search("")
Check("search cleared: the groups are back", LineOf("HUD:bars") ~= nil and not view.empty:IsShown())

-- 6. The red box: a frame fought over is the first line.
ns.WhyWindowTab("interface")
ns.NoteFight(byKey.player.name, byKey.player, "SomeUI")
Refill()
local top = Lines()[1]
Check("a fight: its frame first, with who", top.key == "player" and tostring(top.value:GetText()):find("SomeUI", 1, true) ~= nil, top.value:GetText())
Click(top)
Check("its line opens in the red box", view.detail:IsShown() and view.detail.item.key == "player")
Click(LineOf("player"))
now = now + 700
Refill()
Check("ten minutes later it's gone", #view.fightList == 0 and Lines()[1].key ~= "player")

-- 7. The two lists: every frame in one of them and only one, as many as the count says; an open one stays where it was.
do
	local up = { player = true, mainbar = true, minimap = true }
	local function NoteUp()
		for _, entry in ipairs(entries) do
			local key = ns.why.RowKey(entry)
			ns.WhyNote(entry, up[key] and 1 or 0, key, ns.lastCinematic, {}, {}, nil, nil, nil, nil, nil, false, nil, false, nil, {},
				nil, nil, nil, {}, nil, {})
		end
		ns.WhyFill(view, true)
	end
	ns.WhyWindowTab("interface")
	NoteUp()
	Check("some of each: Showing, Hidden, then the rest", Titles() == table.concat({ L["Showing"], L["Hidden"], L["More"] }, "|"), Titles())
	Check("the count is the frames'", view.upCount == 3 and tostring(view.sayBig:GetText()):find("^3 ") ~= nil, view.sayBig:GetText())
	local seen, twice, wrongSide, listed = {}, {}, {}, 0
	local function Walk(side)
		for _, line in ipairs(Lines()) do
			local item = line.key and view.byKey[line.key]
			if item and item.entry and not line.parentKey and line.inSide == side then
				if seen[line.key] then twice[#twice + 1] = line.key end
				seen[line.key] = true
				listed = listed + 1
				if (up[line.key] and "up" or "down") ~= side then wrongSide[#wrongSide + 1] = line.key end
			end
		end
	end
	-- (Its own lines, then each page's opened in turn, in each list.)
	local groups = {}
	for _, line in ipairs(Lines()) do if line.side then groups[#groups + 1] = { line.group, line.side } end end
	Walk("up") Walk("down")
	for _, group in ipairs(groups) do
		view.group, view.side = group[1], group[2]
		NoteUp()
		local before = {}
		for key in pairs(seen) do before[key] = true end
		for _, line in ipairs(Lines()) do if line.key and before[line.key] and #groups > 0 then seen[line.key] = nil listed = listed - 1 end end
		Walk("up") Walk("down")
	end
	Check("every frame in one list, the right one", #twice == 0 and #wrongSide == 0 and listed == view.upCount + view.downCount,
		("%d of %d, twice: %s, wrong: %s"):format(listed, view.upCount + view.downCount, table.concat(twice, " "), table.concat(wrongSide, " ")))
	ns.WhyWindowTab("interface", "target")
	NoteUp()
	Check("a hidden frame opens under Hidden", view.side == "down" or LineOf("target").inSide == "down")
	up.target = true
	NoteUp()
	Check("showing now, it stays there while it's open", view.detail.item.key == "target" and LineOf("target").inSide == "down")
	Click(LineOf("target"))
	Check("shut, it's under Showing", LineOf("target") == nil or LineOf("target").inSide == "up")
end
ns.lastCinematic = false
ns.WhyWindowTab("interface")
Refill()
Check("CineMode off: said", view.sayBig:GetText() == L["CineMode is off"], view.saySmall:GetText())
Check("CineMode off: nothing's called hidden", not Titles():find(L["Hidden"], 1, true), Titles())
ns.lastCinematic = true

-- 8. The others: each opens to its own; recent too.
for _, other in ipairs(view.others) do
	ns.WhyWindowTab(other.id)
	Refill()
	Check(other.id .. " opens to its lines", LineOf(other.id) ~= nil and view.group == other.id and (#other.items == 0 or LineOf(other.items[1].key) ~= nil), #other.items)
end

-- 9. Filled again: nothing new made (every line, box and dot kept).
ns.WhyWindowTab("interface", "player")
Refill()
local made, real = 0, CreateFrame
-- luacheck: push ignore 111 112 113 121 122
CreateFrame = function(...) made = made + 1 return real(...) end
local count = #view.lines + #view.boxes + #view.details + #view.headings
for _ = 1, 20 do Refill() end
CreateFrame = real
-- luacheck: pop
Check("filled 20 times more: nothing made", made == 0 and count == #view.lines + #view.boxes + #view.details + #view.headings, made)

-- How long a fill takes (the garbage of one too): the number for the change's Performance line.
local function Cost(what, fill)
	collectgarbage() collectgarbage("stop")
	local kb, at = collectgarbage("count"), os.clock()
	for _ = 1, 40 do fill() end
	print(("cost, %s: %.2f ms, %.0f KB a fill"):format(what, (os.clock() - at) * 1000 / 40, (collectgarbage("count") - kb) / 40))
	collectgarbage("restart")
end
ns.WhyWindowTab("interface")
Cost("shut", function() ns.WhyFill(view) end)
ns.WhyWindowTab("interface", "player")
Cost("a frame open", function() ns.WhyFill(view) end)
print(fails == 0 and "all checks passed" or fails .. " check(s) failed")
os.exit(fails == 0 and 0 or 1)
