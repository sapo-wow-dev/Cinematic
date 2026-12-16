-- Every settings page where a folder tab's own on/off switch (tab.switchKey, the new picked-tab
-- switch in Options.lua's ns.FolderTabs) has a second, in-page twin for the SAME key, and every
-- style palette link still showing (offline, Lua 5.1 via Tools/offline/run.py, from the repo root):
--   python -I Tools/offline/run.py Tools/offline/tabswitchdupes.lua [forever|retail] [report]
-- Each page is opened (every settings page, every HUD section), then:
--   * a visible in-page header switch (ns.pageSwitches[frame].header) whose key is the key of a
--     shown folder tab's switch: "in-page switch" (the tab's is kept, this one goes);
--   * a visible style palette (ns.allLinkIcons, linkKind "style"): "style link" (none wanted).
-- Prints one line per finding and the tabs with a switch and no twin. "report": exit 0 always
-- (the survey before the fix); otherwise exit 1 on any finding. 2026-12-16.
-- luacheck: ignore 111 112 113 122 212 431
local client = arg and arg[1] or "forever"
local report = arg and (arg[1] == "report" or arg[2] == "report")
if client == "report" then client = "forever" end
local timers = {}
local function RunTimers()
	for _ = 1, 3 do
		local now = timers
		timers = {}
		for _, fn in ipairs(now) do pcall(fn) end
	end
end
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
end)
RunTimers()
if ns.MakeLazyPages then ns.MakeLazyPages("tabswitchdupes") end
RunTimers()

local found, seen, alone, noted = {}, {}, {}, {}
local function Add(list, line)
	if not seen[line] then
		seen[line] = true
		list[#list + 1] = line
	end
end

-- (The stand-in's IsVisible says yes to everything, and the Settings window above a page is not
-- shown: shown = every frame from it up to the page just opened is shown, and it is inside it.)
local current
local function Vis(frame)
	while frame do
		if frame == current then return true end
		if frame.IsShown and not frame:IsShown() then return false end
		frame = frame.GetParent and frame:GetParent() or nil
	end
	return false
end
local function Scan(label)
	-- the tab switches on screen now
	local tabKeys = {}
	for _, row in ipairs(ns.tabRows or {}) do
		local parent = row.parent
		if parent and Vis(parent) then
			for i, tab in ipairs(row.tabs or {}) do
				local key = tab.IsOff and ns.TabSwitchKey(tab) -- (FolderTabs' own, or a page tab's page switch)
				if Vis(tab) and key then
					tabKeys[key] = tabKeys[key] or {}
					table.insert(tabKeys[key], tostring(row.labels and row.labels[i]))
				end
			end
		end
	end
	local twinned = {}
	for _, switch in pairs(ns.pageSwitches or {}) do
		local header = switch.header
		if header and Vis(header) and tabKeys[switch.key] then
			twinned[switch.key] = true
			Add(found, ("%-26s tab %-16s key %-34s in-page switch"):format(label, table.concat(tabKeys[switch.key], "/"), tostring(switch.key)))
		end
	end
	for key, names in pairs(tabKeys) do
		if not twinned[key] then Add(alone, ("%-26s tab %-16s key %s"):format(label, table.concat(names, "/"), tostring(key))) end
	end
	for _, icon in ipairs(ns.allLinkIcons or {}) do
		if icon.linkKind == "style" and Vis(icon) then
			-- (A palette by one setting's tick, opening that look: Range Vision's per-look palettes, whose
			-- page is a function. Not the page's style link: noted, not a finding.)
			if type(icon.linkPage) == "string" then
				Add(found, ("%-26s %-21s to %-34s style link"):format(label, "", icon.linkPage))
			else
				Add(noted, ("%-26s per-look palette (a setting's own, kept)"):format(label))
			end
		end
	end
end

local names = {}
for name in pairs(ns.settingsCanvases or {}) do names[#names + 1] = name end
for _, hud in ipairs({ "HUD:units", "HUD:prd", "HUD:party", "HUD:bars", "HUD:cdm", "HUD:minimap", "HUD:chat", "HUD:hud" }) do
	names[#names + 1] = hud
end
table.sort(names)
local SECTIONS = { "units", "prd", "playercast", "bars", "buffs", "combat", "cdm", "swingtimer", "chat", "interface",
	"minimap", "quests", "party", "raid", "rsparty", "highlight", "other" }
local opened = 0
for _, name in ipairs(names) do
	local ok = pcall(ns.OpenOptions, name)
	if ok then
		if ns.ShowHubPage then pcall(ns.ShowHubPage, name) end
		RunTimers()
		opened = opened + 1
		current = ns.PageCanvas and ns.PageCanvas(name) or nil
		Scan(name)
		if name:find("^HUD:") and ns.OpenFramesSection then
			for _, key in ipairs(SECTIONS) do
				if pcall(ns.OpenFramesSection, key) then
					RunTimers()
					Scan(name .. " > " .. key)
				end
			end
		end
	end
end
print(("pages opened: %d of %d, client %s"):format(opened, #names, client))
print("== tab switch with an in-page twin, or a style link still showing: " .. #found)
for _, line in ipairs(found) do print("DUPE  " .. line) end
print("== tab switch with no in-page twin (those stay): " .. #alone)
for _, line in ipairs(alone) do print("ALONE " .. line) end
print("== kept, by a setting's own tick (not a page link): " .. #noted)
for _, line in ipairs(noted) do print("NOTE  " .. line) end
if #found == 0 then print("ALL PASS: no in-page twin of a tab's switch, no style link") end
if #found > 0 and not report then os.exit(1) end
