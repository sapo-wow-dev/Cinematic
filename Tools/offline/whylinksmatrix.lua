-- Where the links of /cine why land (the Inspect card and the Why window), every state (audit kit, B203):
--   python -I Tools/offline/run.py Tools/offline/whylinksmatrix.lua forever|retail < /dev/null
-- A player told to tick Always clicked Open settings on the card and got Interface > General: the card
-- opened "Standard Frames" for every row, a page with no rows on it since they moved to their own.
--   whylinks-rows: every row of the game's frames, by the card's button, in a fight or not.
--   whylinks: a row of each section, by the card's and the window's button and "nothing ticked" line.
-- Outcome: the page shown, and the control it's opened at ("HUD:units @row:target"; in a fight the page
-- alone). What's right is read from the settings themselves: where the row's own line is.
local client = arg and arg[1] or "forever"
local Matrix = dofile("Tools/offline/matrix.lua")
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
local fighting = false
InCombatLockdown = function() return fighting end
-- luacheck: pop
ns.db.handleFrames, ns.db.handleAddonFrames = true, true
ns.EditModeActive = function() return false end
ns.lastCinematic = true
local _, keyed = ns.BuildSearchIndex()
local function PageOf(entry) return entry and (entry.page.key or entry.page.name) end

local function Upvalue(fn, name)
	for i = 1, 200 do
		local each, value = debug.getupvalue(fn, i)
		if not each then return end
		if each == name then return value end
	end
end

-- Where a click lands.
local at
local realByKey = ns.OpenSettingByKey
ns.OpenSettingByKey = function(key, page)
	local found, name = realByKey(key, page)
	if found then at = key end
	return found, name
end
local function Land(click)
	ns.OpenOptions("Letterbox") -- (from another page: the stand-in client doesn't show an open one again)
	at = nil
	click()
	local shown = tostring((ns.ShownOptionsPage()))
	return shown .. (at and " @" .. at or "")
end

-- A stand-in frame for each row, hidden with nothing ticked.
local GRIDS = { "cineShow", "combatShow", "enemyShow", "friendlyShow", "worldShow", "cityShow", "bgShow",
	"instanceShow", "groupShow" }
local items, entries = {}, {}
for _, item in ipairs(ns.COMBAT_SHOW) do
	items[item.key] = item
	for _, grid in ipairs(GRIDS) do
		if type(ns.db[grid]) == "table" then ns.db[grid][item.key] = false end
	end
end
local function EntryFor(key)
	if entries[key] then return entries[key] end
	local item = items[key]
	local frame = CreateFrame("Frame", nil, UIParent)
	frame.SetAlpha, frame.GetAlpha = function() end, function() return 1 end
	local entry = { frame = frame, name = item and item.frames and item.frames[1] or "WhyLinks_" .. key,
		group = item and item.groups and item.groups[1] or key }
	entries[key] = entry
	table.insert(ns.managed, 1, entry)
	return entry
end
local function Note(entry, key)
	ns.WhyNote(entry, 0, key, true, {}, {}, nil, nil, nil, nil, nil, false, nil, false, nil, {}, nil, nil, nil, {}, nil, {})
end

-- The card up on a frame, as a click on it does.
local function Card(entry)
	if not ns.whyPicking then ns.ToggleInspect() end
	local overlay = _G.CinematicInspect
	local pick = Upvalue(overlay:GetScript("OnMouseUp"), "Pick")
	pick(entry)
	return Upvalue(pick, "card")
end
local function HiddenLine(lines)
	for _, line in ipairs(lines) do
		if line:IsShown() and tostring(line.text:GetText()):find("nothing ticked on its row", 1, true) then return line end
	end
end

local function Cell(c)
	local entry = EntryFor(c.row)
	fighting = false
	Note(entry, c.row)
	local target
	if (c.from or "cardbutton"):find("^card") then
		local card = Card(entry)
		target = c.from == "cardline" and HiddenLine(card.lines) or c.from ~= "cardline" and card.open
	else
		if ns.whyPicking then ns.ToggleInspect() end
		ns.WhyWindowTab("interface")
		Note(entry, c.row)
		local parent
		for _, item in ipairs(ns.WhyGather("interface")) do
			if item.key == c.row then parent = item.parentKey ~= c.row and item.parentKey or nil end
		end
		ns.WhyWindowTab("interface", c.row, "all", parent)
		local detail = Upvalue(ns.WhyWindowTab, "windowView").detail
		if not (detail:IsShown() and detail.item and detail.item.key == c.row) then return "row not open" end
		target = c.from == "windowline" and HiddenLine(detail.lines) or c.from ~= "windowline" and detail.open
	end
	if not target then return "no such line" end
	fighting = c.fight == "yes"
	local where = Land(function() target:GetScript("OnClick")(target, "LeftButton") end)
	fighting = false
	return where
end

local function Right(c)
	local entry = keyed["row:" .. c.row]
	local page = PageOf(entry) or c.row:find("^extra:") and "Advanced Frames"
	if not page then return end
	return page .. (entry and c.fight == "no" and " @row:" .. c.row or "")
end

local all, sections, first, missing = {}, {}, {}, {}
local addons = 0 -- (hundreds of them, one page: two stand for all)
for _, item in ipairs(ns.COMBAT_SHOW) do
	local addon = item.key:find("^addon:")
	if addon then addons = addons + 1 end
	-- (gamepadOnly: the XP and rep bars' rows in gamepad mode, which this isn't.)
	if addon and addons > 2 or item.gamepadOnly then -- luacheck: ignore 542
	elseif keyed["row:" .. item.key] then
		all[#all + 1] = item.key
		local section = item.page or "none"
		if not first[section] and not item.key:find("^addon:") then
			first[section] = true
			sections[#sections + 1] = item.key
		end
	else
		missing[#missing + 1] = item.key
	end
end
sections[#sections + 1] = "extra:WhyLinksBar"
print("rows with no line on this client: " .. table.concat(missing, ", "))
local fails = 0
fails = fails + (Matrix.Run({ name = "whylinks-rows", fixed = { client = client },
	dims = { { "row", all }, { "fight", { "no", "yes" } } }, cell = Cell, expect = Right }).fails or 0)
fails = fails + (Matrix.Run({ name = "whylinks", fixed = { client = client },
	dims = { { "row", sections }, { "from", { "cardbutton", "cardline", "windowbutton", "windowline" } },
		{ "fight", { "no", "yes" } } }, cell = Cell, expect = Right }).fails or 0)
os.exit(fails == 0 and 0 or 1)
