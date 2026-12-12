-- Range Look Style's Look picker: each look under its tab's name, a heading
-- row (the user 2026-12-03: "there no indicator for what category look these
-- are"). Every look listed once, under the tab Range Vision puts it on, tabs
-- in Range Vision's order; the heading rows are menu titles (ns.MenuTitle),
-- not choices; the sweep's choices skip them. (Offline, Lua 5.1:)
--   python -I Tools/offline/run.py Tools/offline/rangelookpick.lua < /dev/null
-- PASS or FAIL per check.
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")

local fails = 0
local function Check(name, ok, got)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (got ~= nil and (" (" .. tostring(got) .. ")") or ""))
end

-- (The Style module's body runs at login in the game: here, if not yet.)
if not ns.RangeLookPickList and ns.FireEvent then pcall(ns.FireEvent, "PLAYER_LOGIN") end
Check("picker list there", type(ns.RangeLookPickList) == "function")
if type(ns.RangeLookPickList) ~= "function" then os.exit(1) end

local L = ns.L
-- (By tab number; Self highlight tab 6 since its own row, 2026-12-11, listed
-- second as its row sits under Under you's.)
local TABS = { L["Under you"], L["Nameplate"], L["Screen edge"], L["Camera"], L["Click"], L["Self highlight"],
	L["Target frame"] } -- (tab 7, 2026-12-12, listed after Nameplate's)
local ORDER = { TABS[1], TABS[6], TABS[2], TABS[7], TABS[3], TABS[4], TABS[5] }
local list = ns.RangeLookPickList()
local heads, tab, seen, order = {}, nil, {}, {}
local LOOK_TAB = { spell = 1 }
for i, entry in ipairs(list) do
	if entry.title then
		heads[#heads + 1] = entry.title
		tab = #heads
		Check("heading " .. entry.title .. " has no value", entry.value == nil)
	else
		Check(tostring(entry.text) .. ": under a heading", tab ~= nil, i)
		local want = LOOK_TAB[entry.value] or ns.RangeLookTab(entry.value)
		Check(tostring(entry.text) .. ": under its tab's name " .. tostring(TABS[want]), heads[#heads] == TABS[want],
			heads[#heads])
		Check(tostring(entry.text) .. ": once", not seen[entry.value])
		seen[entry.value] = true
		order[#order + 1] = entry.value
	end
end
Check("headings: the seven rows, in the page's order", table.concat(heads, "|") == table.concat(ORDER, "|"), table.concat(heads, "|"))
for _, each in ipairs(ns.RANGE_LOOK_ORDER) do Check(each[2] .. " listed", seen[each[1]]) end
-- (The Mark gone from Under you 2026-12-05: the spell icon first.)
Check("Spell icon first", order[1] == "spell", order[1])
Check("no Mark", not seen.chevron)

-- The dropdown: a title entry is a heading row, the rest radios (stand-in menu).
local rows = {}
local root = {}
function root:CreateRadio(text) rows[#rows + 1] = "radio:" .. text return {} end
function root:CreateTitle(text) rows[#rows + 1] = "title:" .. text end
function root:CreateFrame()
	rows[#rows + 1] = "title-frame"
	return { AddInitializer = function() end }
end
local Dropdown = ns.lowHealthKit and ns.lowHealthKit.Dropdown -- (Options.lua's Dropdown, as kit.Dropdown)
Check("options Dropdown there", Dropdown ~= nil)
if Dropdown then
	-- (A stand-in dropdown whose SetupMenu builds the menu at once, into root.)
	local realMenuDropdown = ns.MenuDropdown
	ns.MenuDropdown = function()
		local d = {}
		function d:SetWidth() end
		function d:SetupMenu(gen) gen(self, root) end
		function d:GenerateMenu() end
		return true, d
	end
	local made = Dropdown(UIParent, { get = function() return "spell" end, set = function() end }, list, 260)
	ns.MenuDropdown = realMenuDropdown
	local radios, titles = 0, 0
	for _, row in ipairs(rows) do
		if row:sub(1, 6) == "radio:" then radios = radios + 1 else titles = titles + 1 end
	end
	Check("menu: a radio per look", radios == #list - #heads, radios)
	Check("menu: a heading row per tab", titles == #heads, titles)
	Check("menu: first row a heading, not a radio", rows[1] and rows[1]:sub(1, 6) ~= "radio:", rows[1])
	if made and made.sweepChoices then
		local values = 0
		for _, c in ipairs(made.sweepChoices) do if c.value ~= nil then values = values + 1 end end
		Check("sweep: headings carry no value", values == #list - #heads, values)
	end
end

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
