-- The places the "set it there" messages name (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/rowplace.lua forever
--   python -I Tools/offline/run.py Tools/offline/rowplace.lua retail
-- B45 (2026-12-13): the Find frames tab's Load, /cine add and the add mode's hover said "on the HUD
-- page", but no icon in the menu has that name: since 2026-11-16 the HUD page's sections are icons
-- of their own (Chat, Unit Frames, Action Bars...), in the Interface hub. A message names the
-- row's own icon (ns.HUD_ICONS, the table the menu builds its icons from, reached by the row's
-- page: ROW_SECTIONS) and the exact /cine find id. Checks:
--   1 every row key in ns.HOVER_ROWS: its message names a place that is an icon of the menu (or
--     the Gamepad page, an addon row's own hub) and holds no "HUD page"
--   2 the exact id /cine find row:<key> is in each message, and is a real one (ns.SettingIds) where
--     the row has a control on this client
--   3 pinned: the rows a player is sent to most, each to the icon a player sees (a renamed icon
--     fails here until this list is read again)
--   4 no message in the code still says "HUD page" (a string of a file the addon loads)
--   5 the held-row message the Find frames tab prints, and the add mode's hover line
-- PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

Check("helpers there", type(ns.RowMessage) == "function" and type(ns.RowWhere) == "function"
	and type(ns.HUD_ICONS) == "table", true)
if type(ns.RowMessage) ~= "function" or type(ns.HUD_ICONS) ~= "table" then os.exit(1) end

-- The icons the menu draws, by name: the labels of ns.HUD_ICONS (hubTabs take icon.label).
local ICONS = {}
for _, icon in ipairs(ns.HUD_ICONS) do ICONS[icon.label] = true end

-- 1 and 2: every row.
local ids = {}
do
	local with = ns.SettingIds()
	for _, line in ipairs(with) do
		local id = line:match("^(.-) | ")
		if id then ids[id] = true end
	end
end
local rows, bad, noId, noPlace = 0, {}, {}, {}
-- (The rows with a Show in control: ns.COMBAT_SHOW's. Mouseover's two extra rows have none:
-- their message names the page only, no id.)
local showRow = {}
for _, item in ipairs(ns.COMBAT_SHOW) do showRow[item.key] = true end
-- (The pages that aren't icons of ns.HUD_ICONS but icons of the same hub: Gamepad's and the addons' rows'.)
local OTHER_ICONS = { ["Gamepad Frames"] = true, ["Addon Frames"] = true }
for _, row in ipairs(ns.HOVER_ROWS) do
	rows = rows + 1
	local msg = ns.RowMessage("SomeFrame", row.key)
	local where = ns.RowWhere(row.key)
	local why
	if type(msg) ~= "string" or msg == "" then
		why = "no message"
	elseif msg:find("HUD page", 1, true) or msg:find("HUD »", 1, true) then
		why = "says HUD page"
	elseif not showRow[row.key] then
		if where or not msg:find("Interface page", 1, true) then why = "a row with no Show in control got a place" end
		noPlace[#noPlace + 1] = row.key
	elseif not msg:find("/cine find row:" .. row.key, 1, true) then
		why = "no /cine find id"
	elseif where then
		local icon = where:match("^Interface > (.+)$")
		if not (icon and (ICONS[icon] or OTHER_ICONS[icon])) then
			why = "place not in the menu: " .. where
		elseif not msg:find(where, 1, true) then
			why = "message lacks " .. where
		end
	else
		why = "no place"
	end
	if why then bad[#bad + 1] = row.key .. ": " .. why end
	if showRow[row.key] and not ids["row:" .. row.key] then noId[#noId + 1] = row.key end
end
Check("every HOVER_ROWS row (" .. rows .. ") gets a message naming a real place", #bad == 0, table.concat(bad, "; "))
print("INFO rows with no Show in control (message names the Interface page): " .. table.concat(noPlace, " "))
print("INFO Show in rows with no control id on this client (their message still gives it): " .. table.concat(noId, " "))

-- 3: pinned.
local PINNED = {
	chat = "Chat", chatmenu = "Chat", chattabs = "Chat", chatbackground = "Chat",
	player = "Unit Frames", target = "Unit Frames", castbar = "Unit Frames",
	prd = "Personal Resources", party = "Party & Raid", raidplayers = "Party & Raid",
	mainbar = "Action Bars", minimap = "Minimap", quests = "Objective Tracker", buffs = "Buffs & Debuffs",
	cooldowns = "Cooldown Manager", swing = "Swing Timer", meters = "Timers",
	micro = "Menus & Info", bags = "Menus & Info", ["addon:cmcUtility"] = "Addon Frames",
}
if client == "forever" then PINNED.gamepadbars = "Gamepad Frames" end
local pinFails = {}
for key, want in pairs(PINNED) do
	local where = ns.RowWhere(key)
	if where ~= "Interface > " .. want then pinFails[#pinFails + 1] = key .. " " .. tostring(where) end
end
Check("pinned rows name the icon a player sees", #pinFails == 0, table.concat(pinFails, "; "))

-- (The player's report: the Chat menu button row, from a frame holding the game's chat button.)
Check("the Chat menu button row's message", ns.RowMessage("EQOLChatLinkReceiver", "chatmenu")
	== "EQOLChatLinkReceiver holds frames that fade with the Chat menu button row: set it in Interface > Chat, or type /cine find row:chatmenu.",
	ns.RowMessage("EQOLChatLinkReceiver", "chatmenu"))

-- 5: the two callers.
do
	local held = ns.HeldRowMessage("EQOLChatLinkReceiver", { group = "chat", name = "ChatFrameMenuButton" })
	Check("HeldRowMessage names the row the held entry follows", type(held) == "string"
		and held:find("Interface > Chat", 1, true) and held:find("row:chatmenu", 1, true) and not held:find("HUD page", 1, true), held)
	local generic = ns.HeldRowMessage("SomeHolder", true)
	Check("HeldRowMessage without a known row names the Interface page", type(generic) == "string"
		and generic:find("Interface", 1, true) and not generic:find("HUD page", 1, true), generic)
	local line = ns.FollowedRowMessage and ns.FollowedRowMessage({ key = "minimap", label = ns.RowLabel("minimap") })
	Check("the add mode's hover line", type(line) == "string" and line:find("Interface > Minimap", 1, true)
		and line:find("row:minimap", 1, true) and not line:find("HUD page", 1, true), line)
end

-- 4: no string in the code says it any more (comments aren't messages: strings only).
do
	local files = {}
	local toc = io.open("CinematicDev.toc", "r")
	for name in toc:read("*a"):gmatch("[^\r\n]+") do
		if not name:find("^#") and name:find("%.lua$") then files[#files + 1] = (name:gsub("\\", "/")) end
	end
	toc:close()
	local hits = {}
	for _, name in ipairs(files) do
		if not name:find("^Locales/") and not name:find("^Dev/") then
			local f = io.open(name, "r")
			if f then
				local n = 0
				for line in f:lines() do
					n = n + 1
					local code = line:gsub("%-%-.*$", "") -- (a trailing comment cut off; a string with -- is rare here)
					if code:find("HUD page", 1, true) or code:find('HUD"%s*%.%.%s*" »', 1) then
						hits[#hits + 1] = name .. ":" .. n
					end
				end
				f:close()
			end
		end
	end
	Check("no message in the code says HUD page", #hits == 0, table.concat(hits, ", "))
end

-- The wording of the Support files' notes: each names an icon that exists.
do
	local NOTES = {
		{ "Support/CooldownManagerCentered.lua", "Cooldown Manager" },
		{ "Support/EllesmereUI.lua", "Unit Frames" },
		{ "Support/EllesmereUI.lua", "Personal Resources" },
	}
	local bad2 = {}
	for _, each in ipairs(NOTES) do
		local f = io.open(each[1], "r")
		local text = f and f:read("*a") or ""
		if f then f:close() end
		if not ICONS[each[2]] then bad2[#bad2 + 1] = each[2] .. " not an icon" end
		if not text:find("Interface page's " .. each[2], 1, true) and not text:find("Interface > " .. each[2], 1, true) then
			bad2[#bad2 + 1] = each[1] .. " does not name " .. each[2]
		end
	end
	Check("the Support files' notes name an icon of the Interface page", #bad2 == 0, table.concat(bad2, "; "))
end

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
