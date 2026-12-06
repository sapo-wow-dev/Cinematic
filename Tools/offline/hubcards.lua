-- Every hub's General page: its other pages as cards (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/hubcards.lua <forever|retail>
-- 2026-12-06, the user: "a lot of pages dont have a general one like this"
-- (the Interface hub's cards). Options.lua's ns.HubCards on the first page of
-- Camera, Atmosphere, Style, Visions, Quality of Life, Addons (a General page
-- of its own) and Help & Community. Checks each hub's cards: one per page
-- this client made (its own and dev pages not), each opening a made page, its
-- chips too (an event's own pages, forget, not); a dot flipped with its
-- switch on Refresh. Says PASS or FAIL per check; exit 1 on any FAIL.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
if ns.MakeLazyPages then ns.MakeLazyPages("hubcards test") end

-- { hub, its General page (left out of the cards) }
local HUBS = {
	{ "Camera", "Cameras" }, { "Atmosphere", "Effects" }, { "Style", "Style General" },
	{ "Visions", "Visions General" }, { "Quality of life", "General" }, { "Addons", "Addons General" },
	{ "Help", "Help" },
}
local made = ns.hubCardsMade or {}
-- A hub's card holders: its one, or each band's alone ("<hub>:<band>", the
-- Camera hub's split over General and Advanced, 2026-12-06).
local function Holders(hub)
	if made[hub] then return { made[hub] } end
	local list = {}
	for key, holder in pairs(made) do
		if key:sub(1, #hub + 1) == hub .. ":" then list[#list + 1] = holder end
	end
	return list
end
for _, each in ipairs(HUBS) do
	local hub, own = each[1], each[2]
	local holders = Holders(hub)
	Check(#holders > 0, hub .. ": its cards made")
	if #holders > 0 then
		local groups = {}
		for _, holder in ipairs(holders) do
			for _, group in ipairs(holder.groups) do groups[#groups + 1] = group end
		end
		local carded, count = {}, 0
		for _, group in ipairs(groups) do
			for _, entry in ipairs(group[2]) do
				carded[entry.open] = entry
				count = count + 1
				Check(ns.settingsCanvases[entry.open] ~= nil, ("%s: card %s opens a made page"):format(hub, entry.open))
				for _, chip in ipairs(entry.tabs or {}) do
					-- (A page's own icon opened by its name (Find frames) has no
					-- canvas of its own: a hub page by that name, ns.IsHubPage.)
					Check((ns.settingsCanvases[chip[2]] ~= nil or ns.IsHubPage(chip[2])) and chip[2] ~= "Trigger Settings"
						and chip[2] ~= "Card Settings", ("%s: %s's chip %s opens a made tab"):format(hub, entry.open, chip[2]))
				end
			end
		end
		local want = 0
		for _, page in ipairs(ns.HubPageStates(hub) or {}) do
			if page.name ~= own and not page.dev then
				want = want + 1
				Check(carded[page.name] ~= nil, ("%s: %s has a card"):format(hub, page.name))
				-- (Not "a and false or nil": that gives nil for off.)
				local wantState
				if page.hasSwitch then wantState = page.on and not page.held end
				Check((carded[page.name] or {}).state == wantState,
					("%s: %s's dot as its switch (%s)"):format(hub, page.name, tostring(wantState)))
			end
		end
		Check(count == want and count > 0, ("%s: %d cards, %d pages"):format(hub, count, want))
		Check(not carded[own], hub .. ": no card for its own page")
	end
end

-- The Camera page split (2026-12-06, the user: "When a player sees this page
-- they see all this scripts scenes triggers etc and get confused"): General
-- has the Special Cams' cards, Advanced the pages that make cameras.
local function Opens(holder)
	local list = {}
	for _, group in ipairs(holder and holder.groups or {}) do
		for _, entry in ipairs(group[2]) do list[#list + 1] = entry.open end
	end
	table.sort(list)
	return table.concat(list, ",")
end
local special, making = made["Camera:Special Cams"], made["Camera:Cameras"]
local wantSpecial = client == "retail" and "Shoulder Cam,Skyriding Cam" or "Shoulder Cam"
Check(Opens(special) == wantSpecial, "Camera General: Special Cams' cards " .. Opens(special))
-- (My Shots: no page made on either client, so no card.)
Check(Opens(making) == "Camera Scripts,Scenes,Triggers", "Camera Advanced: its cards " .. Opens(making))
Check(making and making.groups[1] and making.groups[1][1] == "", "Camera Advanced: no heading over its cards")
local cameraCanvas = ns.settingsCanvases.Cameras
local PickTab = cameraCanvas and cameraCanvas.PickCameraTab
Check(PickTab ~= nil, "Camera: its tabs can be picked")
if PickTab and special and making then
	-- (Its title, intro and switch as General had them, after a trip to
	-- Advanced: the hidden switch shown again sat over the tabs, qbcbf.)
	local heads = cameraCanvas.cameraHeads or {}
	local before = {}
	for i, frame in ipairs(heads) do before[i] = frame:IsShown() end
	Check(#heads == 3 and before[3] == false, "Camera: its own switch hidden (the header's shown)")
	PickTab(2)
	Check(making:IsShown() and not special:IsShown(), "Camera: Advanced shows its cards, not the Special Cams'")
	PickTab(1)
	Check(special:IsShown() and not making:IsShown(), "Camera: General shows the Special Cams', not Advanced's")
	local same = true
	for i, frame in ipairs(heads) do same = same and frame:IsShown() == before[i] end
	Check(same, "Camera: back on General, its title, intro and switch as they were")
end

-- Every hub folds open in the left list (2026-12-06, the user: "the
-- cascading options for pages like atmoshere"), Style not (one short line, the
-- user's pick 2026-12-05): each page past the first has a line, under its
-- band's, or under the hub's when its band has only it ("Audio > Audio" not).
for _, hub in ipairs({ "UI Manager", "Visions", "Help", "Camera", "Atmosphere", "Quality of life", "Addons" }) do
	local icons, inBand = ns.HubIcons(hub), {}
	for _, icon in ipairs(icons) do
		if icon.band ~= "" then inBand[icon.band] = (inBand[icon.band] or 0) + 1 end
	end
	for i, icon in ipairs(icons) do
		local line = ns.TestLineOf(hub, icon.name)
		if i > 1 or icon.band ~= "" then
			Check(line ~= nil, ("%s: %s has a line in the left list (%s)"):format(hub, icon.name, tostring(line)))
			if line and icon.band ~= "" and hub ~= "UI Manager" then
				local banded = line:find("/", #hub + 2, true) ~= nil
				Check(banded == (inBand[icon.band] > 1), ("%s: %s under its band %s only with others there (%s)"):format(
					hub, icon.name, icon.band, line))
			end
		end
	end
end
local styleLines = 0
for _, icon in ipairs(ns.HubIcons("Style")) do
	if ns.TestLineOf("Style", icon.name) then styleLines = styleLines + 1 end
end
Check(styleLines == 0, ("Style: one short line, no line a look (%d)"):format(styleLines))

-- Addons' Loaded card: its page's other icons as chips, as the left list has
-- them (2026-12-06, the user: "Yes, add them"), each opening its own part.
local loadedChips = {}
for _, group in ipairs(made.Addons and made.Addons.groups or {}) do
	for _, entry in ipairs(group[2]) do
		if entry.open == "Advanced Frames" then
			for _, chip in ipairs(entry.tabs or {}) do loadedChips[#loadedChips + 1] = chip[2] end
		end
	end
end
Check(table.concat(loadedChips, ",") == "Addon Find Frames,Addon Not Running,Addon Support Files",
	"Addons: the Loaded card's chips Find frames, Not running, Support files: " .. table.concat(loadedChips, ","))
-- (Camera Settings' sections, icons not opened by name: no chips, checked
-- with every chip above opening a page.)

-- The Addons hub opens on its General page now.
local icons = ns.HubIcons("Addons")
Check(icons[1] and icons[1].name == "Addons General", "Addons: General is its first page: " .. tostring(icons[1] and icons[1].name))
Check((icons[1] or {}).label == "General", "Addons: labeled General")

-- A dot follows its switch on Refresh (made once, not made again).
local visions = made.Visions
local flipped
for _, page in ipairs(ns.HubPageStates("Visions") or {}) do
	if not flipped and page.hasSwitch and not page.held and visions and visions.dots[page.name] then
		flipped = page
	end
end
Check(flipped ~= nil, "Visions: a card with a dot to flip: " .. tostring(flipped and flipped.name))
if flipped then
	local dot = visions.dots[flipped.name]
	-- (The stand-in's textures keep no file: kept here as it's painted.)
	local painted
	dot.SetTexture = function(_, file) painted = file end
	dot.GetTexture = function() return painted end
	painted = ns.HUB_DOTS[flipped.on]
	local before = dot:GetTexture()
	ns.FlipPageSwitch(flipped.name)
	visions.Refresh()
	local after = dot:GetTexture()
	Check(before ~= after and after == ns.HUB_DOTS[not flipped.on],
		("Visions: %s's dot %s -> %s"):format(flipped.name, tostring(before), tostring(after)))
	ns.FlipPageSwitch(flipped.name)
	visions.Refresh()
	Check(dot:GetTexture() == before, "Visions: back as it was")
	Check(made.Visions == visions, "Visions: the same cards, not made again")
end

print(("hubcards %s: %d fail"):format(client, failed))
print(failed == 0 and "ALL PASS" or "FAILED")
if failed > 0 then os.exit(1) end
-- luacheck: pop
