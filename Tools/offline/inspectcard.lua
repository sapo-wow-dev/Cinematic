-- Inspect's card (UI/Why.lua's MakeCard and Refresh; mock Tools/inspect-card-mock.src.html): what it says and where a
-- click goes, for each kind of answer, and its Always show switch:
--   python -I Tools/offline/many.py --clients inspectcard
-- luacheck: ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
ns.db.handleFrames = true
ns.EditModeActive = function() return false end
ns.lastCinematic = true
local fails, checks = 0, 0
local function Check(name, ok, got)
	checks = checks + 1
	if not ok then fails = fails + 1 print("FAIL " .. client .. " " .. name .. ": " .. tostring(got)) end
end
local opened, page, setting
ns.OpenOptionsAt = function(p, _, s) opened, page, setting = true, p, s end
ns.OpenOptions = function(p) opened, page, setting = true, p, nil end
local function Click(button) opened, page, setting = nil, nil, nil button:GetScript("OnClick")(button, "LeftButton") end

-- What the card shows: its state, the big reason, the lines in the box.
local function Read(card)
	local out = { state = card.status:GetText(), lead = card.lines[1]:IsShown() and card.lines[1].text:GetText() or nil, box = {} }
	for i = 2, #card.lines do
		if card.lines[i]:IsShown() then out.box[#out.box + 1] = card.lines[i].text:GetText() end
	end
	out.said = table.concat(out.box, " | ")
	return out
end
-- (A unit with no plate says just what it's given: any answer can be tried.)
local function Fake(status, reasons)
	return ns.WhyCardForTest({ unit = true, title = "Test", status = status, reasons = reasons })
end
local function On(text, p, s) return { state = "on", text = text, page = p, setting = s } end
local function Off(text, p, s) return { state = "off", text = text, page = p, setting = s } end
local function Word(state, word, at, text) return { state = state, text = text or word .. " is ticked", word = word, at = at, page = "HUD:units", setting = "row:player" } end

local card = Fake("shown", { Word("on", "Always", 0) })
local r = Read(card)
Check("Always: said as ticked", r.state == "Showing" and r.lead == "Always is ticked" and #r.box == 0 and not card.box:IsShown(), r.lead)

r = Read(Fake("hidden", { Word("off", "Enemy targeted", 2), Word("off", "Mouse over it", 9), Word("off", "In combat", 1) }))
Check("hidden, ticks waiting", r.state == "Hidden" and r.lead == "Until one of these" and r.said == "In combat | Enemy targeted | Mouse over it",
	tostring(r.lead) .. ": " .. r.said)
Click(card.lines[1])
Check("Until one of these opens nothing", not opened, page)
Click(card.lines[2])
Check("a line opens its own setting", page == "HUD:units" and setting == "row:player", page)

r = Read(Fake("shown", { Word("off", "In combat", 1), Word("on", "Enemy targeted", 2), Word("off", "Mouse over it", 9) }))
Check("shown by one tick", r.lead == "Enemy targeted" and r.said == "In combat | Mouse over it", tostring(r.lead) .. ": " .. r.said)
Check("the big reason links too", card.lines[1].page == "HUD:units", card.lines[1].page)
r = Read(Fake("shown", { Word("off", "In combat", 1) }))
Check("shown, nothing doing it: no made-up reason", r.lead == nil and r.said == "In combat", r.lead)

r = Read(Fake("hidden", { { state = "block", text = "It goes with the Target row, which is hidden", page = "HUD:units" }, Word("off", "In combat", 1) }))
Check("kept hidden: that first", r.lead == "It goes with the Target row, which is hidden" and r.said == "In combat", r.lead)
r = Read(Fake("shown", { { state = "block", text = "A stop" }, On("A cause") }))
Check("shown: what shows it, before a stop", r.lead == "A cause" and r.said == "A stop", r.lead)
r = Read(Fake("partly", { On("As far as your health says") }))
Check("partly", r.state == "Partly shown" and r.lead == "As far as your health says", r.state)
r = Read(Fake("game", { On("The game sets it") }))
Check("by the game", r.state == "Set by the game", r.state)
r = Read(Fake("unknown", { Off("Checking...") }))
Check("unknown: its one line", r.state == "Unknown" and r.lead == "Checking..." and #r.box == 0, r.lead)
r = Read(Fake("hidden", {}))
Check("no reasons at all: nothing promised", r.lead == nil and #r.box == 0, r.lead)

local many = { On("Up now"), Off("One"), Off("Two"), Off("Three"), Off("Four") }
r = Read(Fake("shown", many))
Check("a long rest waits", r.said == "4 more", r.said)
Click(card.lines[2])
r = Read(card)
Check("N more: all of them", r.said == "One | Two | Three | Four" and not opened, r.said)
card:GetScript("OnUpdate")(card, 1)
Check("still open as it fills again", Read(card).said == "One | Two | Three | Four", Read(card).said)
r = Read(Fake("shown", many))
Check("another frame: put away again", r.said == "4 more", r.said)
Check("a unit: no switch, no Log", not card.switch:IsShown() and not card.changes:IsShown(), "shown")

-- The "..." list.
Click(card.dots)
Check("... opens", card.menu:IsShown(), "shut")
local printed = 0
local realPrint = ns.Print
ns.Print = function() printed = printed + 1 end
local realWrite = print
print = function() end
Click(card.print)
print = realWrite
ns.Print = realPrint
Check("Print to chat prints and shuts it", printed == 1 and not card.menu:IsShown(), printed)
Click(card.dots)
Fake("shown", many)
Check("another frame shuts it", not card.menu:IsShown(), "open")

-- Another addon's frame.
local other = CreateFrame("Frame")
r = Read(ns.WhyCardForTest({ frame = other, name = "LootHelperFrame", unmanaged = "LootHelper" }))
Check("not ours", r.state == "Not faded" and card.row:GetText():find("LootHelper", 1, true) and not card.switch:IsShown()
	and not card.changes:IsShown(), r.state)
Click(card.open)
Check("not ours: its link", page == "Advanced Frames", page)

-- Every row of frames: the switch where the Why window has it, on and off again.
local GRIDS = { "cineShow", "combatShow", "enemyShow", "friendlyShow", "worldShow", "cityShow", "bgShow", "instanceShow", "groupShow" }
local rows, switched, parts = 0, 0, 0
for _, item in ipairs(ns.COMBAT_SHOW) do
	local key = item.key
	for _, grid in ipairs(GRIDS) do if type(ns.db[grid]) == "table" then ns.db[grid][key] = false end end
	local frame = CreateFrame("Frame", nil, UIParent)
	local entry = { frame = frame, name = item.frames and item.frames[1] or "InspectCard_" .. key, group = item.groups and item.groups[1] or key }
	local function Note()
		ns.WhyNote(entry, 0, key, true, {}, {}, nil, nil, nil, nil, nil, false, nil, false, nil, {}, nil, nil, nil, {}, nil, {})
	end
	Note()
	ns.WhyCardForTest(entry)
	rows = rows + 1
	if card.alwaysKey == key then
		switched = switched + 1
		local before = ns.db.cineShow[key]
		Check(key .. " off at first", not card.switch.on and not ns.IsCineShowOn(key), "on")
		Click(card.switch)
		Check(key .. " switched on", ns.IsCineShowOn(key) and card.switch:IsShown() and card.switch.on, "off")
		Click(card.switch)
		Check(key .. " as it was", ns.db.cineShow[key] == before and not card.switch.on, ns.db.cineShow[key])
	elseif ns.WhyRowParent(key) then
		parts = parts + 1
		Check(key .. " a part: no switch", not card.switch:IsShown(), "shown")
	end
	if not Read(card).lead then Check(key .. " has a main reason", false, card.status:GetText()) end
end
Check("some rows have the switch", switched > 5, switched)

-- The line under the title takes room only when it says something. (The game's GetText gives nil for an empty text, the
-- stand-in "": game run q557d, 2026-12-27, every card kept the gap.)
local realText = card.row.GetText
card.row.GetText = function(self) local text = realText(self) if text ~= "" then return text end end
local function StateAt(entry)
	ns.WhyCardForTest(entry)
	local at
	local realPoint = card.dot.SetPoint
	card.dot.SetPoint = function(self, point, x, y) at = y return realPoint(self, point, x, y) end
	card:GetScript("OnUpdate")(card, 1)
	card.dot.SetPoint = realPoint
	return at
end
local with = StateAt({ frame = other, name = "LootHelperFrame", unmanaged = "LootHelper" })
local without = StateAt({ frame = CreateFrame("Frame"), name = "PlayerFrame", group = "player" })
Check("no line under the title: no gap for it", with and without and without - with == 16, tostring(with) .. " " .. tostring(without))
card.row.GetText = realText

-- Closing.
Click(card.close)
Check("x stops Inspect", not ns.whyPicking and not card:IsShown(), "still on")
print(("%s inspectcard %s: %d checks, %d failed (%d rows, %d with the switch, %d parts)"):format(fails == 0 and "PASS" or "FAIL",
	client, checks, fails, rows, switched, parts))
if fails > 0 then os.exit(1) end
