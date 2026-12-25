-- The Addons page as a player has it (UI/AddonsPage.lua, Cinematic.toc: no Support Lab), drawn and clicked:
--   python -I Tools/offline/run.py Tools/offline/addonspage.lua [forever|retail] < /dev/null
-- More under the list unfolds a row for every older part, each opening it with "< Addons" back; a frame the
-- player added shows on its addon's page whatever added it (an addon we have no support for, a supported one,
-- one that is off), its X takes just that one off; Find frames has the Look in the background tick.
-- PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local AP, db = ns.AddonsPage, ns.db
Check("no Support Lab in the player copy", ns.SupportLab == nil)

-- Three addons installed: one we have no support for, one we have, one that is off.
local supported = ns.ADDON_FRAMES[1].addon
local installed = { "Mystery", supported, "Sleeper" }
local loadedWas = ns.AddOnLoaded
ns.AddOnLoaded = function(name)
	if name == "Mystery" or name == supported then return true end
	if name == "Sleeper" then return false end
	return loadedWas(name)
end
C_AddOns = C_AddOns or {}
C_AddOns.GetNumAddOns = function() return #installed end
C_AddOns.GetAddOnInfo = function(i) return installed[i] end
C_AddOns.GetAddOnDependencies = function() end
local function AddFrame(name, addon)
	db.foundFrames[name], db.extraFrames[name] = { addon = addon }, true
	_G[name] = CreateFrame("Frame", name, UIParent)
end
AddFrame("MysteryBar", "Mystery")
AddFrame("MysteryMap", "Mystery")
AddFrame("AddedToSupported", supported)
AddFrame("SleeperBar", "Sleeper")
Check("no frame map for them (added by name, not by a scan)", next(db.frameMaps or {}) == nil)

ns.MakeLazyPages("addonspage")
do
	local canvas = ns.PageCanvas("Advanced Frames")
	canvas:Show()
	local onShow = canvas:GetScript("OnShow")
	if onShow then onShow(canvas) end
end
ns.ShowHubPage("Advanced Frames")
AP.Redraw()
local home, detail, find = AP.homeView, AP.detailView, AP.findView
Check("the page is up", AP.Panel() ~= nil and AP.Panel():IsVisible() and home:IsShown())
local function Click(b) b:GetScript("OnClick")(b, "LeftButton") end

-- The list: each said as it is.
local subs = {}
for _, row in ipairs(home.rows) do if row:IsShown() then subs[row.addon] = row.sub:GetText() end end
Check("an unsupported addon with two added frames says so", subs.Mystery == "2 rows · added by you", subs.Mystery)
Check("Loaded doesn't list the one that is off", subs.Sleeper == nil)
Click(home.whereBtns.all)
local shown = 0
for _, row in ipairs(home.rows) do if row:IsShown() then shown = shown + 1 end end
Check("All lists the three", shown == 3, shown)

-- More.
Check("More starts folded, its rows not made", home.moreBtn:IsShown() and home.moreCard == nil
	and home.moreBtn.text:GetText() == "More")
local before = home.Refresh() -- (the height it asks for)
Click(home.moreBtn)
local grew = home.Refresh() - before
Check("More unfolds a card under it, and the page grows by it", home.moreCard and home.moreCard:IsShown()
	and grew >= #home.moreCard.rows * 32, grew)
local opened, showWas = {}, ns.ShowHubPage
ns.ShowHubPage = function(name) opened[#opened + 1] = name return showWas(name) end
local parts = {}
for _, b in ipairs(home.moreCard and home.moreCard.rows or {}) do
	Click(b)
	parts[#parts + 1] = b.name:GetText()
	Check("More > " .. b.name:GetText() .. " opens its part", opened[#opened] == b.part
		and ns.PageCanvas(b.part) ~= nil and AP.partFrom == nil, opened[#opened])
	if b.part == "Addon Loaded" then
		Check("...with \"< Addons\" to come back", AP.backButton and AP.backButton:IsShown()
			and AP.backButton.text:GetText() == "< Addons", AP.backButton and AP.backButton.text:GetText())
		Click(AP.backButton)
		Check("...which comes back", home:IsVisible() and opened[#opened] == "Advanced Frames", opened[#opened])
	end
end
-- (Custom Support and Conflicts only when an addon here has something there: none in the stand-in.)
local want = { "All frames", "Not running", "Scan frames", "Support files" }
if ns.PageCanvas("Addon Support") then want[#want + 1] = "Custom Support" end
want[#want + 1] = "Links"
if ns.PageCanvas("Addon Conflicts") then want[#want + 1] = "Conflicts" end
Check("every older part there is has a row", table.concat(parts, ", ") == table.concat(want, ", "), table.concat(parts, ", "))
ns.ShowHubPage = showWas
ns.ShowHubPage("Advanced Frames")
AP.Redraw()
Click(home.moreBtn)
Check("More again folds it", not home.moreCard:IsShown() and home.moreBtn.text:GetText() == "More")

-- The added frames' rows.
local function Rows()
	local out = {}
	for name, row in pairs(AP.extraRows or {}) do if row.grid:IsShown() and row.remove:IsShown() then out[#out + 1] = name end end
	table.sort(out)
	return table.concat(out, ",")
end
AP.Open("Mystery")
Check("an unsupported addon's page has its added frames", Rows() == "MysteryBar,MysteryMap", Rows())
Check("...named without the addon's name", AP.extraRows.MysteryBar.label:GetText() == "Bar",
	AP.extraRows.MysteryBar.label:GetText())
AP.Open(supported)
Check("a supported addon's page has the one added to it, under its own", Rows() == "AddedToSupported", Rows())
local gridUp = 0
for _, row in pairs(AP.gridRows) do if row.grid:IsShown() then gridUp = gridUp + 1 end end
Check("...beside the supported rows", gridUp == #AP.RowsOf(supported), gridUp)
Check("...in the grid's card", detail.gridCard:IsShown())
AP.Open("Sleeper")
local cards = {}
for _, item in ipairs(detail.pool) do
	if item.frame and item.frame:IsShown() then cards[#cards + 1] = item.name:GetText() .. "/" .. item.sub:GetText() end
end
Check("an addon that is off lists what was added to it", table.concat(cards, ",") == "Bar/Added by you", table.concat(cards, ","))
AP.Open("Mystery")
Click(AP.extraRows.MysteryBar.remove)
Check("X takes just that frame off", Rows() == "MysteryMap" and db.extraFrames.MysteryBar == nil
	and db.extraFrames.MysteryMap == true, Rows())

-- Find frames: the tick at its foot changes the setting.
AP.OpenFind()
local tick = AP.background
Check("Find frames has the Look in the background tick", tick ~= nil and tick:GetParent() == find and tick:IsVisible())
local was = db.smartFindBackground
if tick then
	tick:SetChecked(not was)
	Click(tick)
	Check("...and it changes the setting", db.smartFindBackground == not was, db.smartFindBackground)
	db.smartFindBackground = was
end

-- More addons than the list holds: it says how many it left out (B151).
AP.Home()
Click(home.whereBtns.all)
Check("three addons: nothing left out", not home.rest:IsShown())
for i = 1, 42 do installed[#installed + 1] = "Many" .. i end
AP.Redraw()
Check("45 addons: the list says 5 more", home.rest:IsShown() and home.rest:GetText() == "5 more: type more of its name",
	home.rest:GetText())

-- The page's own words in the player's language (B155: they were read before the language was known).
do
	local de = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function() CinematicDB = { language = "deDE" } end)
	local found
	for i = 1, 60 do
		local name, value = debug.getupvalue(de.AddonsPage.Build or de.AddonsPage.BuildTools, i)
		if name == "MORE" then found = value[1][2] end
	end
	Check("More's rows are German", found ~= nil and found == de.L["All frames"] and found ~= "All frames", found)
end

for _, text in ipairs(wow.warnings) do
	if text:find("AddonsPage", 1, true) then Check("no Lua error", false, text) end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
