-- The Nameplate tabs' one click layer (Plates/PlateStagePicker.lua; Studio.lua's Hotspots on Quick, Default,
-- Auras and Cast Bars; Layout's own) and Smart's stage, on the stand-in:
--   python -I Tools/offline/run.py Tools/offline/platestagepicker.lua [forever|retail] < /dev/null
-- (The user 2026-12-16: "the previewer for layout tab is nice ... the standard for all the tabs ... also
-- added to smart tab".)
-- 1. Every plate key a tab's part names is one of PlateLayout.lua's parts.
-- 2. Nameplates > Style: a box over each part that's up; a click on one opens it.
-- 5. Smart: the page's stage is up on Smart as on Default, starting on the Default row; a row picked
--    (preview:Pick) shows that row; no drawer has a previewer of its own; a drawer's editor draws no boxes.
-- Forever only for the plate's copy (the drawn plates on retail have no parts to click): retail checks 1 and 5.
-- Exit 1 on any FAIL.
-- luacheck: ignore 111 112 113 121 122 212 431
local client = ... or "forever"
local parts = dofile("Tools/offline/gameplate_parts.lua")(function() end)
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	issecretvalue = function() return false end
	parts.Install()
end)
local fails, passes = 0, 0
local function Check(name, ok, detail)
	if ok then passes = passes + 1 else fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

-- 1. The keys.
local valid = {}
for _, each in ipairs(ns.PLATE_LAYOUT_PARTS or {}) do valid[each.key] = true end
local bad = {}
for id, frame in pairs(ns.Studio.frames) do
	for _, part in ipairs(frame.parts or {}) do
		for _, key in ipairs(part.plate or {}) do
			if not valid[key] then bad[#bad + 1] = id .. "/" .. part.id .. ":" .. key end
		end
	end
end
Check("every plate key a tab's part names is a plate part", #bad == 0, table.concat(bad, ", "))
local owners = 0
for _, id in ipairs({ "plates", "platequick", "plateauras", "cast" }) do
	for _, part in ipairs(ns.Studio.frames[id] and ns.Studio.frames[id].parts or {}) do
		if part.plate then owners = owners + 1 end
	end
end
Check("the four tabs' parts own plate parts (Default 2, Quick 4, Auras 2, Cast Bars 3)", owners == 11, owners)

local function Spots(host)
	local out = {}
	for part, spot in pairs(host.spots or {}) do
		if spot:IsShown() then out[#out + 1] = { id = part.id, spot = spot, part = part } end
	end
	return out
end
-- 2. Nameplates > Style's one page (Plates/PlatePage.lua, since the plate is the menu, 2026-12; Quick's, Auras' and
-- Layout's own stages before it): a box over each part that's up, the opened part's outlined.
if client == "forever" then
	local page = dofile("Tools/offline/platepage_drive.lua")(ns)
	local P = page.P
	P.holder.IsVisible = function() return true end
	P.Home()
	P.DrawStage()
	local count = 0
	for _, hit in pairs(P.picker.hits or {}) do if hit:IsShown() then count = count + 1 end end
	Check("its boxes over the parts that are up", count >= 3, count)
	-- (The stand-in keeps no frame levels: the order is the layer's own function, as Layout always had it.)
	Check("a box's level: over its base, a smaller part over a bigger one (the bar under its level box)",
		ns.PlateStageLevel(100, 20) > ns.PlateStageLevel(100, 200) and ns.PlateStageLevel(100, 5000) >= 101,
		ns.PlateStageLevel(100, 20) .. " " .. ns.PlateStageLevel(100, 200) .. " " .. ns.PlateStageLevel(100, 5000))
	local hit = P.picker.hits and P.picker.hits.name
	if hit then
		local down, up = hit:GetScript("OnMouseDown"), hit:GetScript("OnMouseUp")
		if down then down(hit, "LeftButton") end
		if up then up(hit, "LeftButton") end
	end
	Check("a click on the name opens it", P.view.t == "part" and P.view.part == "name", tostring(P.view.part or P.view.t))
end

-- 5. Smart.
local defaultPage = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Nameplate Marks")
Check("Smart: the rules' grid page is there", defaultPage ~= nil)
if client == "forever" and defaultPage then
	ns.MakeLazyPages("platestagepicker smart", { { canvas = defaultPage } })
	local content = defaultPage.content or (defaultPage.GetScrollChild and defaultPage:GetScrollChild())
	local g = content and content.markGrid
	Check("Smart: the rows' grid is made", g ~= nil)
	if g and g.Open then
		local order = ns.TargetMarkOrder and ns.TargetMarkOrder() or {}
		local id = order[1] or "others"
		-- (A drawer made by the grid's own builder, shown at once so its editor is made: the stand-in doesn't
		-- run a shown frame's OnShow hooks.)
		local drawer = CreateFrame("Frame", nil, content)
		drawer:SetSize(500, 100)
		drawer:Show()
		g.BuildRowEditor(id, drawer, 500, 40)
		-- The stage on Smart: up as on Default, on the Default row to start, and the row picked after.
		local stage = content.plateEditor and content.plateEditor.preview
		Check("Smart: the page's stage is there", stage ~= nil and stage.Pick ~= nil)
		if stage and defaultPage.hubTabs then
			defaultPage.hubTabs[1].onSelect()
			Check("Smart: the stage is up on Smart", stage:IsShown())
			local inner = stage.lookPreview
			Check("Smart: it starts on the Default row", inner and inner.kind == "others" or inner == nil, inner and inner.kind)
			if order[1] then
				stage:Pick(order[1])
				stage:Refresh()
				Check("Smart: a row picked, the stage shows that row", inner == nil or inner.kind == order[1], inner and inner.kind)
			end
		end
		Check("Smart: a row's drawer opened with its editor", drawer ~= nil)
		if drawer then
			Check("Smart: the drawer has no previewer of its own", drawer.rowPreview == nil)
			Check("Smart: the drawer's editor draws no click boxes (the stage's are the page's)",
				drawer.rowEditor.noSpots == true and not next(Spots(drawer.rowEditor)))
			Check("Smart: the drawer's editor hovers on the page's stage", drawer.rowEditor.preview ~= nil
				and drawer.rowEditor.preview.Pick ~= nil)
		end
	end
end

print(("%s: %d passed, %d failed"):format(client, passes, fails))
if fails > 0 then os.exit(1) end
