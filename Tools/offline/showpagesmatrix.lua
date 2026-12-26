-- The Interface pages as built (UI/ShowKit.lua, ShowPages.lua, ShowPagesMore.lua, ShowHeads.lua, ShowMouse.lua), both clients:
--   python -I Tools/offline/run.py Tools/offline/showpagesmatrix.lua [forever|retail]
-- 1. Making a page, opening each of its lines and making all of it for a search write nothing.
-- 2. Each chip and switch clicked, and clicked back: no error, it reads as clicked, and once back every other control on its page
--    reads as before.
-- 3. An old page's name opens its line on the page it's on now.
-- 4. What only some clients or addons have: Nearby Dots, the party frames another addon draws.
-- 5. What a page answers for: Reset page and the profiles.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	InCombatLockdown = function() return false end
end)
local db, fails, checks = ns.db, 0, 0
local function Check(ok, text)
	checks = checks + 1
	if ok then return end
	fails = fails + 1
	if fails <= 60 then print("FAIL " .. text) end
end
local function Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = Copy(v) end
	return out
end
-- The settings that differ, by their paths.
local function Diff(a, b, path, out)
	out, path = out or {}, path or ""
	for k, v in pairs(a) do
		if type(v) == "table" and type(b[k]) == "table" then Diff(v, b[k], path .. tostring(k) .. "|", out)
		elseif v ~= b[k] then out[#out + 1] = path .. tostring(k) end
	end
	for k in pairs(b) do if a[k] == nil then out[#out + 1] = path .. tostring(k) end end
	return out
end
-- (The log and the page last open aren't settings.)
local NOT = { log = true, hubLastTab = true, lastOptionsPage = true, sectionState = true }
local function Settings()
	local out = {}
	for k, v in pairs(db) do if not NOT[k] then out[k] = Copy(v) end end
	return out
end
local function PutBack(was)
	for k in pairs(db) do if not NOT[k] and was[k] == nil then db[k] = nil end end
	for k, v in pairs(was) do db[k] = Copy(v) end
	ns.BumpSettings()
end
for _, switch in ipairs({ "handleFrames", "handleChat", "handleMinimap", "handleQuests", "handleBuffs", "handleTimers", "handleErrors",
	"handleInfoBars", "handleSwing", "personalResources", "handleGroupReveal", "mouseover", "handleTooltips", "cursorHide", "handlePlates",
	"handleNames", "handlePlateIcons", "handleGamepad", "minimapKeepOpen" }) do db[switch] = true end
ns.BumpSettings()

local MINE = { Gamepad = true, Nameplates = true, ["Mouseover groups"] = true, Tooltips = true, ["Cursor Hide"] = true }
local first = Settings()
for _, entry in ipairs(ns.lazySettingsPages) do
	if MINE[entry.name] or entry.name:find("^HUD:") then entry.Make("showpagesmatrix") end
end
local names = {}
for name, P in pairs(ns.showPages or {}) do
	names[#names + 1] = name
	for id in pairs(P.lineOf) do
		local ok, err = pcall(P.OpenLine, id)
		Check(ok, ("%s: %s opens: %s"):format(name, id, tostring(err)))
	end
	local ok, err = pcall(P.MakeAll)
	Check(ok, name .. " made whole: " .. tostring(err))
	P.Paint()
end
table.sort(names)
Check(#names >= 14, "the pages made: " .. #names)
local wrote = Diff(first, Settings())
Check(#wrote == 0, "opening wrote " .. table.concat(wrote, ", ", 1, math.min(8, #wrote)))

-- 2. What a click can go to: every chip and switch of a page, with what it reads.
local function Controls(P)
	local list, seen = {}, {}
	local function Walk(frame, depth)
		if seen[frame] or depth > 30 then return end
		seen[frame] = true
		local how = rawget(frame, "how")
		if type(how) == "table" and how.click and how.on and not how.x then
			list[#list + 1] = { name = how.key or how.rowId or tostring(type(how.text) == "function" and how.text() or how.text), how = how, frame = frame }
		end
		for _, child in ipairs({ frame:GetChildren() }) do Walk(child, depth + 1) end
	end
	Walk(P.content, 0)
	return list
end
local function Reads(list)
	local out = {}
	for i, each in ipairs(list) do out[i] = each.how.on() and true or false end
	return out
end
local clicked = 0
for _, name in ipairs(names) do
	local P = ns.showPages[name]
	local was = Settings()
	local list = Controls(P)
	for i, each in ipairs(list) do
		local dim = each.how.dim and each.how.dim()
		local here = not each.how.need or each.how.need()
		if here and not dim then
			clicked = clicked + 1
			local before = Reads(list)
			local ok, err = pcall(each.how.click, not before[i], each.frame)
			Check(ok, ("%s: %s clicked: %s"):format(name, each.name, tostring(err)))
			-- (A chip's own row: a click on one that's When picks it; one with nothing to go on stays as it is.)
			if ok and each.how.key and not each.how.rowId then
				local now = each.how.on() and true or false
				Check(now ~= before[i], ("%s: %s clicked reads %s"):format(name, each.name, tostring(now)))
				ok, err = pcall(each.how.click, before[i], each.frame)
				Check(ok, ("%s: %s clicked back: %s"):format(name, each.name, tostring(err)))
				local after = Reads(list)
				for j in ipairs(list) do
					Check(after[j] == before[j], ("%s: %s clicked and back moved %s"):format(name, each.name, list[j].name))
				end
			end
			PutBack(was)
		end
	end
end
Check(clicked > 150, "chips clicked: " .. clicked)

-- 3. The old pages' names.
for _, name in ipairs({ "Personal Resources", "PRD Keep Up", "Group Reveal", "HUD:raid", "Minimap", "Quest tracker", "Quest QoL", "Chat",
	"Timers", "Buffs/debuffs", "Info bars", "Error Messages", "Swing timer", "Plate Icons" }) do
	local page = ns.ShowPageOfOld(name)
	Check(page ~= nil, name .. " leads somewhere")
	if ns.showPages[page] then
		local ok, err = pcall(ns.ShowOldPage, name)
		Check(ok and ns.showPages[page].OpenNow() ~= nil, ("%s opens a line of %s: %s"):format(name, page, tostring(err)))
	end
end

-- 4. Only where they are.
local byCursor = not ns.CanSweepMinimap() and ns.CanRevealQuestsOnly() and ns.CanCursorSweepMinimap and ns.CanCursorSweepMinimap() and true or false
Check((ns.showPages["HUD:minimap"].lineOf.dots ~= nil) == byCursor, "Nearby Dots where, and only where, the cursor sweep finds dots")
if client == "retail" then Check(not byCursor and not ns.showPages["Gamepad"], "retail: no Nearby Dots, no Gamepad Frames") end
-- (Service NPCs' kinds: a tick is its own setting, no other.)
for _, prefix in ipairs({ "nameService", "plateService" }) do
	for _, kind in ipairs({ "Vendor", "Repair", "Bank", "Trainer", "ClassOnly", "Profession", "Flight", "Inn", "Stable", "Other" }) do
		local key = prefix .. kind
		local chip = ns.showPages.Nameplates.controls[key]
		Check(chip ~= nil, key .. " has a chip")
		if chip then
			local was = Settings()
			chip.how.click(not db[key])
			local moved = Diff(was, Settings())
			for _, path in ipairs(moved) do Check(path == key or path:find("^rowWas") ~= nil, key .. " clicked wrote " .. path) end
			PutBack(was)
		end
	end
end
-- 5. What a page answers for (Reset page, the profiles' modules): a line's old switch, the minimap's parts even where the game
--    hasn't them up yet, the tooltips' old list. (Missing till the commit's own check found it, 2026-12-26.)
local owned = ns.PageSettings()
local map, tips = owned["HUD:minimap"], owned["Tooltips"]
Check(map and map.keys.handleMinimap ~= nil, "Minimap answers for handleMinimap")
for _, part in ipairs({ "minimapzone", "minimapheader", "minimaptracking", "minimapcalendar", "minimapclock", "minimapdial", "minimapaddons",
	"minimapcompartment", "minimapcoords", "minimapmail" }) do
	for _, list in ipairs({ "cineShow", "combatShow", "instanceShow", "frameRules" }) do
		Check(map and map.rows[list] and map.rows[list][part] ~= nil, ("Minimap answers for %s.%s"):format(list, part))
	end
end
Check(tips and tips.rows.calmShow and tips.rows.calmShow["tooltip:All"] ~= nil, "Tooltips answers for calmShow.tooltip:All")
print(("%s: %d pages, %d chips, %d checks, %d fail"):format(client, #names, clicked, checks, fails))
print(fails == 0 and "PASS" or "FAIL")
os.exit(fails == 0 and 0 or 1)
