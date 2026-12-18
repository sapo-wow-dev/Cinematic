-- The welcome shelf's groups (Profiles/Welcome.lua SHELF_GROUPS, by their
-- hub) in the settings' left-list order (Options.lua menu.order): the user,
-- 2026-11-22, "the order should reflect what we have in settings". And the
-- Cinematic page's top tabs (Options.lua SECTIONS), 2026-12-07.
-- Run: python -I Tools/offline/run.py Tools/offline/shelforder.lua
local function Read(path)
	local f = assert(io.open(path, "rb"))
	local text = f:read("*a")
	f:close()
	return text
end
local order = {}
local list = Read("Options.lua"):match("local menu = { order = (%b{})")
assert(list, "menu.order not found in Options.lua")
for name in list:gmatch('"([^"]+)"') do order[#order + 1] = name end
local place = {}
for i, name in ipairs(order) do place[name] = i end
-- The left list's order itself, the user's 2026-12-06: Interface, Cameras,
-- Atmosphere, Visions, Profiles, Addons, Help & Community, Dev (Style and
-- Quality of life, lines left out then, in between). Profiles a tab of the
-- Cinematic page's Settings since 2026-12-08, no line. Addons the Interface
-- hub's last band since 2026-12-09 (the user: "make the settings simpler"),
-- no line either.
local WANT = { "UI Manager", "Camera", "Atmosphere", "Visions", "Help", "Dev" }
local listFails = 0
for _, name in ipairs(order) do
	if name == "Profiles" then
		listFails = listFails + 1
		print("FAIL left list: Profiles has a line again (a Settings tab since 2026-12-08)")
	end
	if name == "Addons" then
		listFails = listFails + 1
		print("FAIL left list: Addons has a line again (Interface > Addons since 2026-12-09)")
	end
end
for i = 2, #WANT do
	if not (place[WANT[i - 1]] and place[WANT[i]] and place[WANT[i - 1]] < place[WANT[i]]) then
		listFails = listFails + 1
		print(("FAIL left list: %s not after %s"):format(WANT[i], WANT[i - 1]))
	end
end
print(("left list: %s"):format(table.concat(order, ", ")))
local groups = Read("Profiles/Welcome.lua"):match("local SHELF_GROUPS = (%b{})")
assert(groups, "SHELF_GROUPS not found in Profiles/Welcome.lua")
local hubs = {}
for hub in groups:gmatch('hub = "([^"]+)"') do hubs[#hubs + 1] = hub end
local fails, last = listFails, 0
for _, hub in ipairs(hubs) do
	local at = place[hub]
	if not at then
		fails = fails + 1
		print("FAIL shelf group " .. hub .. ": not in menu.order")
	elseif at < last then
		fails = fails + 1
		print(("FAIL shelf group %s before the one above it in settings (%d < %d)"):format(hub, at, last))
	else
		last = at
	end
end
local _, count = groups:gsub("key = ", "")
if count ~= #hubs then
	fails = fails + 1
	print(("FAIL %d shelf groups, %d with a hub"):format(count, #hubs))
end
print(("shelf order: %s"):format(table.concat(hubs, ", ")))
-- The Cinematic page's top tabs (Options.lua SECTIONS) in the left list's
-- order too: the user, 2026-12-07, "make the order of the top follow the new
-- left nav order".
local sections = Read("Options.lua"):match("local SECTIONS = (%b{})")
assert(sections, "SECTIONS not found in Options.lua")
local tabs, lastTab = {}, 0
for hub in sections:gmatch('{%s*"([^"]+)"') do
	tabs[#tabs + 1] = hub
	local at = place[hub]
	if hub == "Overview" then
		-- The Overview first, 2026-12-17: a tab only, no line of its own in the left list.
		if #tabs ~= 1 then
			fails = fails + 1
			print("FAIL Cinematic tab Overview: wanted first")
		end
	elseif not at then
		fails = fails + 1
		print("FAIL Cinematic tab " .. hub .. ": not in menu.order")
	elseif at < lastTab then
		fails = fails + 1
		print(("FAIL Cinematic tab %s before the one left of it in the left list (%d < %d)"):format(hub, at, lastTab))
	else
		lastTab = at
	end
end
if #tabs < 5 then
	fails = fails + 1
	print(("FAIL Cinematic tabs: %d found, 5 wanted"):format(#tabs))
end
print(("Cinematic tabs: %s"):format(table.concat(tabs, ", ")))
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
