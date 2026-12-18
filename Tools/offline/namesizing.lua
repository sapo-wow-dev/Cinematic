-- Name Sizing dev page and its trace hook, offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/namesizing.lua forever          (check)
--   python -I Tools/offline/run.py Tools/offline/namesizing.lua forever record   (golden values, from the code as it is)
-- Plates/PlateParts.lua's UpdateLook (ns.PlateNameUpdateLook) over a matrix of inputs: zoom, Size by, UI scale,
-- past 28 yd or not, Far step, Min/Max px, the measured px per size, the held pixel height, the plate scale ratio,
-- smooth or 4% steps. The golden file (Tools/offline/namesizing-golden.txt) was recorded BEFORE the trace hook
-- was added: the hook must change nothing. Then ns.PlateNameSolve's trace, and the page's own numbers
-- (Dev/NameSizingPage.lua's ns.NameSizingRows), must equal what UpdateLook wrote. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local mode = arg and arg[2] or "check"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

local Update, Solve = ns.PlateNameUpdateLook, ns.PlateNameSolve
Check(Update ~= nil and ns.PlateNameZoom ~= nil, "ns.PlateNameUpdateLook and ns.PlateNameZoom found")
if not (Update and ns.PlateNameZoom) then return print("1 FAILED") end

local ZOOMS = { 0, 1, 2, 4, 8, 12, 18, 20, 30, 39 }
local UIS = { 0.5, 0.64, 0.8, 1.0 }
local STEPS = { 1, 0.9, 0.8, 0.65 }
local MINMAX = { { 8, 24 }, { 0, 0 }, { 20, 12 } }
local PXPER = { false, 7.5, 18.75, 40 }
local HELD = { false, 14 }
local RATIO = { false, 0.6 }
local plate = {}

-- Every case: calls f(case, index). A case is the inputs; setting them up is Apply's.
local function Each(f)
	local n = 0
	for _, by in ipairs({ "fixed", "zoom" }) do
		for _, zoom in ipairs(ZOOMS) do
			for _, ui in ipairs(UIS) do
				for _, out in ipairs({ false, true }) do
					for _, step in ipairs(STEPS) do
						for _, mm in ipairs(MINMAX) do
							for _, per in ipairs(PXPER) do
								for _, held in ipairs(HELD) do
									for _, ratio in ipairs(RATIO) do
										for _, smooth in ipairs({ true, false }) do
											n = n + 1
											f({ by = by, zoom = zoom, ui = ui, out = out, step = step, min = mm[1], max = mm[2],
												per = per, held = held, ratio = ratio, smooth = smooth }, n)
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end
	return n
end

local function Apply(c)
	ns.db.plateNameSizeBy = c.by
	ns.db.plateNameFarStep = c.step
	ns.PlateNameZoom(c.zoom)
	UIParent.GetEffectiveScale = function() return c.ui end -- luacheck: ignore 122
	ns.plateNameNoUiFix = nil
	ns.plateNameSteps = not c.smooth or nil
	ns.plateSightNear.out[plate] = c.out
end
local function NewText(c)
	return { plate = plate, pxPer = c.per or nil, px = c.held or nil, scaleRatio = c.ratio or nil, minPx = c.min, maxPx = c.max }
end
local function Line(c, t)
	return ("%s %s %s %s %s %s-%s %s %s %s %s: %s %s %s"):format(c.by, c.zoom, c.ui, tostring(c.out), c.step, c.min, c.max,
		tostring(c.per), tostring(c.held), tostring(c.ratio), tostring(c.smooth), tostring(t.size), tostring(t.y), tostring(t.px))
end

local GOLDEN = client == "retail" and "Tools/offline/namesizing-golden-retail.txt" or "Tools/offline/namesizing-golden.txt" -- (retail's recorded from v2.1.62's code, before Flat)
local lines, drift, solveBad = {}, 0, 0
local count = Each(function(c)
	Apply(c)
	local t = NewText(c)
	Update(t)
	lines[#lines + 1] = Line(c, t)
	if Solve then
		local trace = {}
		local size, y, px = Solve(NewText(c), c.smooth, trace)
		local u = NewText(c)
		Update(u)
		-- (Solve writes nothing: a text it was given stays as it was.)
		if size ~= u.size or y ~= u.y or px ~= u.px or trace.finalSize ~= size or trace.finalY ~= y or trace.px ~= px then
			solveBad = solveBad + 1
			if solveBad <= 5 then print("  solve differs: " .. Line(c, u) .. " vs " .. tostring(size) .. " " .. tostring(y) .. " " .. tostring(px)) end
		end
	end
end)
print(("%d cases"):format(count))

-- (A checksum of every line, and every 100th line itself to show what differs: the whole list is 4 MB.)
local function Sum()
	local a, b = 1, 0
	for _, line in ipairs(lines) do
		for i = 1, #line do
			a = (a + line:byte(i)) % 65521
			b = (b + a) % 65521
		end
		a = (a + 10) % 65521
		b = (b + a) % 65521
	end
	return ("%d %d %d"):format(#lines, a, b)
end
if mode == "record" then
	local f = assert(io.open(GOLDEN, "w"))
	f:write(Sum(), "\n")
	for i = 1, #lines, 100 do f:write(i, "|", lines[i], "\n") end
	f:close()
	print("recorded " .. Sum() .. " to " .. GOLDEN)
	return
end

local f = io.open(GOLDEN, "r")
Check(f ~= nil, "golden file found")
if f then
	local want = f:read("*l")
	for row in f:lines() do
		local i, text = row:match("^(%d+)|(.*)$")
		if text ~= lines[tonumber(i)] then
			drift = drift + 1
			if drift <= 5 then print("  golden: " .. row .. "\n  now:    " .. tostring(lines[tonumber(i)])) end
		end
	end
	f:close()
	Check(want == Sum(), ("UpdateLook gives the golden values over %d cases (recorded before the trace hook): %s vs %s")
		:format(#lines, Sum(), tostring(want)))
	Check(drift == 0, ("the sampled golden lines match (%d differ)"):format(drift))
end

-- (Retail: the golden above is its whole check. The trace hook and the Dev page are Forever's, Flat is Forever only.)
if client ~= "forever" then
	print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
	return
end
Check(Solve ~= nil, "ns.PlateNameSolve found")
Check(solveBad == 0, ("Solve's size, Raise and pixels equal UpdateLook's in every case (%d differ)"):format(solveBad))

-- The page's numbers: ns.NameSizingRows (Dev/NameSizingPage.lua) equals what UpdateLook wrote, a case in 7; and
-- the what-if inputs (zoom, Size by, UI scale, Far) through the same code give the same as setting them for real.
Check(ns.NameSizingRows ~= nil, "ns.NameSizingRows (the page's rows) found")
if ns.NameSizingRows then
	local pageBad, whatBad, rowsBad, tried = 0, 0, 0, 0
	Each(function(c, n)
		if n % 7 ~= 0 then return end
		tried = tried + 1
		Apply(c)
		local u = NewText(c)
		Update(u)
		local rows = ns.NameSizingRows(NewText(c), c.smooth, nil, nil)
		if rows.size ~= u.size or rows.y ~= u.y or rows.px ~= u.px then pageBad = pageBad + 1 end
		if rows.n ~= 13 then rowsBad = rowsBad + 1 end
		-- (The what-if: the live state set to something else, the inputs given instead.)
		Apply({ by = "zoom", zoom = 5, ui = 0.7, out = false, step = 0.9, smooth = c.smooth })
		local w = ns.NameSizingRows(NewText(c), c.smooth, { zoom = c.zoom, sizeBy = c.by, ui = c.ui, out = c.out, farStep = c.step })
		if w.size ~= u.size or w.y ~= u.y or w.px ~= u.px then
			whatBad = whatBad + 1
			if whatBad <= 3 then print(("  what-if: %s vs %s %s %s"):format(Line(c, u), tostring(w.size), tostring(w.y), tostring(w.px))) end
		end
	end)
	Check(pageBad == 0, ("the page's size, raise and pixels equal the plate's in %d cases (%d differ)"):format(tried, pageBad))
	Check(rowsBad == 0, ("the page has its 13 stage rows in every case (%d differ)"):format(rowsBad))
	Check(whatBad == 0, ("what-if inputs give what setting them for real gives (%d differ)"):format(whatBad))
end

-- (q471e: a page that printed 20 px as "2": the zeros after the point only.)
if ns.NameSizingRows then
	Apply({ by = "fixed", zoom = 4, ui = 0.64, out = false, step = 0.8, smooth = true })
	local rows = ns.NameSizingRows({ pxPer = 21, minPx = 8, maxPx = 24 }, true, nil, nil)
	Check(rows.px == 20 and rows[12].out:find("^20 px"), "the page prints 20 px as 20: " .. tostring(rows[12].out))
end

-- Exact pixels (Size by "flat", 2026-12-18 the Size tab rework): a name is its row's Size in pixels (rowMul x 20),
-- whatever Min and Max say (they are greyed there, and never hold it), at any zoom, UI scale or distance; no Far
-- step; Fixed's Raise; no pixel measure yet: Fixed's size. (Was plateNameFlatPx x row Size, inside Min and Max:
-- Letter height is gone, MigrateNameExactPx moves it into the Size rows. Tools/offline/nameexactpx.lua.)
do
	local bad, tried, moved, noMeasure = 0, 0, 0, 0
	local seen = {}
	for _, flat in ipairs({ 16, 40 }) do -- (plateNameFlatPx is no longer read: both must give the same)
		for _, mul in ipairs({ 0.8, 1, 1.5 }) do
			for _, mm in ipairs({ { 8, 24 }, { 0, 0 }, { 20, 12 } }) do
				for _, zoom in ipairs({ 0, 4, 12, 39 }) do
					for _, ui in ipairs({ 0.5, 0.64, 1.0 }) do
						for _, out in ipairs({ false, true }) do
							for _, per in ipairs({ 18.75, 21, 40 }) do
								ns.db.plateNameFlatPx = flat
								Apply({ by = "flat", zoom = zoom, ui = ui, out = out, step = 0.65, smooth = true })
								local t = { plate = plate, pxPer = per, minPx = mm[1], maxPx = mm[2], rowMul = mul }
								Update(t)
								tried = tried + 1
								local want = math.floor(20 * mul + 0.5)
								if t.px ~= want then
									bad = bad + 1
									if bad <= 4 then print(("  flat %s x %s min %s max %s zoom %s ui %s out %s per %s: px %s want %s"):format(flat, mul,
										mm[1], mm[2], zoom, ui, tostring(out), per, tostring(t.px), want)) end
								end
								local key = flat .. "/" .. mul .. "/" .. mm[1] .. "/" .. mm[2] .. "/" .. per
								seen[key] = seen[key] or t.px
								if seen[key] ~= t.px then moved = moved + 1 end
							end
						end
					end
				end
			end
		end
	end
	Check(bad == 0, ("Exact pixels: letters are the row's Size in px, Min and Max never hold them, in %d cases (%d differ)"):format(tried, bad))
	Check(moved == 0, ("Exact pixels: zoom, UI scale and the Far step never change the height (%d did)"):format(moved))
	-- (No measure yet: Fixed's size and Raise; and Raise is Fixed's with a measure too.)
	for _, ui in ipairs({ 0.5, 0.64, 1.0 }) do
		Apply({ by = "fixed", zoom = 12, ui = ui, out = false, step = 1, smooth = true })
		local fixed = { plate = plate }
		Update(fixed)
		Apply({ by = "flat", zoom = 12, ui = ui, out = false, step = 1, smooth = true })
		local flat = { plate = plate }
		Update(flat)
		local withPer = { plate = plate, pxPer = 21, minPx = 8, maxPx = 24 }
		Update(withPer)
		if flat.size ~= fixed.size or flat.y ~= fixed.y or withPer.y ~= fixed.y then noMeasure = noMeasure + 1 end
	end
	Check(noMeasure == 0, "Flat with no measure yet is Fixed's size; its Raise is always Fixed's")
	-- Off: Flat never changes Fixed and Zoom (the golden above), and a save without the key reads Flat as 16.
	Check(ns.DEFAULTS.plateNameFlatPx == 16 and ns.DEFAULTS.plateNameSizeBy == "fixed", "defaults: Size by stays Fixed, Flat pixels starts at 16")
end

-- The Size tab's line (ns.NameSizeNow / NameSizeLine, 2026-12-18): near and far through the plates' own Solve,
-- Max holding it with what it would be, Exact pixels without a plate.
do
	Apply({ by = "fixed", zoom = 4, ui = 0.64, out = false, step = 0.8, smooth = true })
	ns.db.plateNameMaxPx, ns.db.plateNameMinPx, ns.db.plateNameFarStep, ns.db.plateNameSizePx = 80, 6, 0.8, 20
	local now = ns.NameSizeNow and ns.NameSizeNow({ pxPer = 21, scaleRatio = 1 })
	Check(now ~= nil and now.near and now.far and now.near > 0 and now.far < now.near and now.held == nil,
		("the line measures near %s and far %s (smaller by the step), nothing holding"):format(tostring(now and now.near), tostring(now and now.far)))
	local cap = math.max(12, math.floor((now and now.near or 24) / 2))
	ns.db.plateNameMaxPx = cap
	local held = ns.NameSizeNow({ pxPer = 21, scaleRatio = 1 })
	Check(held and held.held == "max" and held.near == cap and held.raw >= (now and now.near or 0) - 1,
		("Max %s holds it: near %s, would be %s"):format(cap, tostring(held and held.near), tostring(held and held.raw)))
	local words = ns.NameSizeLine and ns.NameSizeLine({ pxPer = 21, scaleRatio = 1 })
	Check(words and words:find("Max size holds them (they would be 20 px)", 1, true) ~= nil, "the line says Max holds them: " .. tostring(words))
	ns.db.plateNameSizeBy = "flat"
	local exact = ns.NameSizeNow()
	Check(exact and exact.exact == 20 and ns.NameSizeLine():find("20 px", 1, true) ~= nil, "Exact pixels: the line says Default's 20 px with no plate")
	ns.db.plateNameMaxPx, ns.db.plateNameMinPx, ns.db.plateNameFarStep, ns.db.plateNameSizePx, ns.db.plateNameSizeBy = nil, nil, nil, nil, nil
end

-- No copy of a sizing constant in the page: it reads ns.PLATE_NAME_REACH and the code's own functions.
do
	local f = io.open("Dev/NameSizingPage.lua", "r")
	local src = f and f:read("*a") or ""
	if f then f:close() end
	local copies = {}
	for _, pattern in ipairs({ "0%.64", "3%.4", "FLOOR *=", "1%.3[^%d]", "0%.27", "FIXED_ZOOM *=", "SIZE_CLOSE *=", "REF_SCALE *=" }) do
		if src:find(pattern) then copies[#copies + 1] = pattern end
	end
	Check(#src > 0 and #copies == 0, "the page copies no sizing constant (" .. table.concat(copies, ", ") .. ")")
	local function Has(file, text)
		local g = io.open(file, "r")
		local body = g and g:read("*a") or ""
		if g then g:close() end
		return body:find(text, 1, true) ~= nil
	end
	Check(Has("CinematicDev.toc", "Dev\\NameSizingPage.lua") and not Has("Cinematic.toc", "NameSizingPage"),
		"the page is in CinematicDev.toc only")
	Check(Has("Options.lua", '"Name Sizing", "Interface\\\\Icons\\\\INV_Misc_Spyglass_02", dev = true'), "the Dev hub lists it with dev = true")
end

-- The page builds on the stand-in, ticks on a name, shows its rows and survives a freeze, a log and a sweep.
do
	local made
	local oldLazy = ns.LazyPageBody
	ns.LazyPageBody = function(_, _, build) made = build end
	local canvas = CreateFrame("Frame")
	local content = CreateFrame("Frame")
	local fake = { CreateScrollPage = function() return canvas, content end,
		Label = function() return content:CreateFontString() end, PageIntro = function() return content:CreateFontString() end,
		PageShown = function(f) return f end, RegisterSubpage = function() end, FitContentHeight = function() end }
	local okMake, errMake = pcall(ns.CreateNameSizingPage, fake)
	ns.LazyPageBody = oldLazy
	Check(okMake and made ~= nil, "the page registers its body" .. (okMake and "" or (": " .. tostring(errMake))))
	if made then
		local okBody, errBody = pcall(made)
		Check(okBody, "the page body builds" .. (okBody and "" or (": " .. tostring(errBody))))
	end
end

-- (The 2026-12-17 error: tonumber(ns.NameLookValue(...)) took its second return, the row, as a base.)
do
	local bad = {}
	for _, file in ipairs({ "Options.lua", "Dev/NameSizingPage.lua", "Dev/NameSizingPageTest.lua", "Plates/PlateParts.lua" }) do
		local f = io.open(file, "r")
		local src = f and f:read("*a") or ""
		if f then f:close() end
		if src:find("tonumber%(ns%.NameLookValue%(") then bad[#bad + 1] = file end
	end
	Check(#bad == 0, "no tonumber(ns.NameLookValue(...)) without parentheses (" .. table.concat(bad, ", ") .. ")")
end

-- The hook costs nothing in the game: UpdateLook for 40 names over 200 zoom changes makes no garbage.
do
	local texts = {}
	for i = 1, 40 do texts[i] = { plate = plate, pxPer = 12 + i * 0.1, minPx = 8, maxPx = 24 } end
	Apply({ by = "zoom", zoom = 4, ui = 0.64, out = false, step = 0.8, smooth = true })
	for _, t in ipairs(texts) do Update(t) end
	collectgarbage() collectgarbage("stop")
	local before = collectgarbage("count")
	for z = 1, 200 do
		ns.PlateNameZoom(z % 40)
		for _, t in ipairs(texts) do Update(t) end
	end
	local made = collectgarbage("count") - before
	collectgarbage("restart")
	Check(made < 1, ("UpdateLook, 40 names x 200 zoom changes: %.2f KB of garbage"):format(made))
end

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
