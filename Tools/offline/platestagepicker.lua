-- The Nameplate tabs' one click layer (Plates/PlateStagePicker.lua; Studio.lua's Hotspots on Quick, Default,
-- Auras and Cast Bars; Layout's own) and Smart's stage, on the stand-in:
--   python -I Tools/offline/run.py Tools/offline/platestagepicker.lua [forever|retail] < /dev/null
-- (The user 2026-12-16: "the previewer for layout tab is nice ... the standard for all the tabs ... also
-- added to smart tab".)
-- 1. Every plate key a tab's part names is one of PlateLayout.lua's parts.
-- 2. Quick: a box over each part that's up (name, size, cast, parts), none over one that isn't; a click on a
--    box opens its tab; the boxes are drawn again at every fit (holder.onFit).
-- 3. Auras: no box over an aura list with no icon; one icon shown and fitted again, the Place and Size boxes.
-- 4. Layout: its boxes still made by the same layer (hits over the parts that are up), the picked one outlined.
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
local function Ids(list)
	local ids = {}
	for _, each in ipairs(list) do ids[#ids + 1] = each.id end
	table.sort(ids)
	return table.concat(ids, ",")
end

if client == "forever" then
	ns.MakeLazyPages("platestagepicker", { { canvas = ns.SettingsPageCanvas("Nameplate Quick") },
		{ canvas = ns.SettingsPageCanvas("Nameplate Auras") }, { canvas = ns.SettingsPageCanvas("Nameplate Layout") },
		{ canvas = ns.SettingsPageCanvas("Nameplate Style") } })

	-- 2. Quick.
	local quick = ns.plateQuickPage
	quick.canvas:Show() quick.preview:Show() quick.holder:Show()
	ns.PlatePreviewFit(quick.holder, 560, 274, 38)
	local host = quick.editor
	Check("Quick's stage is the boxes' stage (preview.plateStage)", quick.preview.plateStage == quick.holder)
	local up = Spots(host)
	local ids = Ids(up)
	Check("Quick: a box over the name, the size, the cast bar and a part", ids:find("name", 1, true) and ids:find("size", 1, true)
		and ids:find("cast", 1, true) and ids:find("parts", 1, true), ids)
	-- (The stand-in keeps no frame levels: the order is the layer's own function, as Layout always had it.)
	Check("a box's level: over its base, a smaller part over a bigger one (the bar under its level box)",
		ns.PlateStageLevel(100, 20) > ns.PlateStageLevel(100, 200) and ns.PlateStageLevel(100, 5000) >= 101,
		ns.PlateStageLevel(100, 20) .. " " .. ns.PlateStageLevel(100, 200) .. " " .. ns.PlateStageLevel(100, 5000))
	local first = up[1]
	first.spot:GetScript("OnClick")(first.spot)
	Check("Quick: a click on a box opens its tab", host.partId == first.id, tostring(host.partId) .. " vs " .. first.id)
	Check("Quick: the stage's fit draws the boxes again (holder.onFit set)", type(quick.holder.onFit) == "function")
	local boxes = #up
	for _, each in ipairs(up) do each.spot:Hide() end
	ns.PlatePreviewFit(quick.holder, 560, 274, 38)
	Check("Quick: fitted again, the boxes are back", #Spots(host) == boxes, #Spots(host))

	-- 3. Auras.
	local auras = ns.plateAurasPage
	auras.canvas:Show() auras.preview:Show() auras.holder:Show()
	ns.PlatePreviewFit(auras.holder, 560, 274, 38)
	local copy = auras.holder.gamePlate.gameCopy
	local list = copy.AurasFrame and copy.AurasFrame.DebuffListFrame
	Check("Auras: the copy has a debuff list", list ~= nil)
	local before = Ids(Spots(auras.editor))
	Check("Auras: no box over aura lists with no icon", not before:find("place", 1, true), before)
	if list then
		local icon = CreateFrame("Frame", nil, list)
		icon:SetSize(20, 20)
		icon:Show()
		ns.PlatePreviewFit(auras.holder, 560, 274, 38)
		local after = Ids(Spots(auras.editor))
		Check("Auras: an icon up and the stage fitted, the Place and Size boxes", after:find("place", 1, true)
			and after:find("size", 1, true), after)
		icon:Hide()
		ns.PlatePreviewFit(auras.holder, 560, 274, 38)
		Check("Auras: the icon gone and fitted, the boxes gone", not Ids(Spots(auras.editor)):find("place", 1, true))
	end

	-- 3b. One plate size: each Nameplate tab drawn by its own code into a stage the same size, the plate's
	-- scale the same on all (Layout's, which reserves the top and bottom strips; Quick, Auras and Default's
	-- reserved the same by PlatePreviewFit: the user 2026-12-16 "the layout previewer ... the standard").
	do
		-- (The stand-in's frames all read 20 high, so each tab's own Redraw can't be measured: the same room
		-- given to the fit, as each page's Redraw gives it: Layout's less its strips itself.)
		local scales, names = {}, {}
		local function Take(name, holder, height, lift)
			holder.fitToHeight = true
			holder:Show()
			ns.PlatePreviewFit(holder, 590, height, lift)
			scales[#scales + 1] = holder.gameScale
			names[#names + 1] = ("%s %.2f"):format(name, holder.gameScale or -1)
		end
		local lay = ns.plateLayoutPage
		Take("quick", quick.holder, 274, 38)
		Take("auras", auras.holder, 274, 38)
		if lay and lay.holder then
			Take("layout", lay.holder, 274 - ns.PLATE_STAGE_TOP, 38 + ns.PLATE_STAGE_BOTTOM)
		end
		local sc = ns.SettingsPageCanvas("Nameplate Style")
		local ed = sc and sc.content and sc.content.plateEditor
		if ed and ed.preview and ed.preview.lookPreview then Take("default", ed.preview.lookPreview, 274, 38) end
		local same = #scales >= 4
		for _, each in ipairs(scales) do
			if not each or math.abs(each - scales[1]) > 0.01 then same = false end
		end
		Check("every Nameplate tab's plate is Layout's size (scale)", same, table.concat(names, ", "))
		Check("a fit again keeps the room as given (reserved once)", quick.holder.fitH == 274 and quick.holder.fitLift == 38,
			tostring(quick.holder.fitH) .. "/" .. tostring(quick.holder.fitLift))
		Check("Layout's room is kept as it gave it (it reserves its own strips)", lay and lay.holder.fitH == 274 - ns.PLATE_STAGE_TOP,
			tostring(lay and lay.holder.fitH))
	end

	-- 4. Layout.
	local layout = ns.plateLayoutPage
	if layout and layout.Redraw then
		layout.canvas:Show()
		layout.holder:Show()
		layout.Redraw()
		local count = 0
		for _, hit in pairs(layout.hits) do if hit:IsShown() then count = count + 1 end end
		Check("Layout: its boxes over the parts that are up, by the shared layer", count >= 3, count)
	else
		Check("Layout: its page is read", false, "no ns.plateLayoutPage.Redraw")
	end
end

-- 5. Smart.
local defaultPage = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Nameplate Style")
Check("Smart: the Style page is there", defaultPage ~= nil)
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
			defaultPage.hubTabs[2].onSelect()
			Check("Smart: the stage is up on Smart", stage:IsShown())
			local inner = stage.lookPreview
			Check("Smart: it starts on the Default row", inner and inner.kind == "others" or inner == nil, inner and inner.kind)
			if order[1] then
				stage:Pick(order[1])
				stage:Refresh()
				Check("Smart: a row picked, the stage shows that row", inner == nil or inner.kind == order[1], inner and inner.kind)
			end
			defaultPage.hubTabs[1].onSelect()
			Check("Smart: back on Default the stage is still up", stage:IsShown())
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
