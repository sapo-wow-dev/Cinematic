-- /cine debug pilledge: the edge lines of the small rounded boxes (soft buttons, pills, chips; a corner
-- under 8, Style/StyleThemes.lua SmallBoxLines). A player screenshot (2026-12-18) showed the Now pill
-- on the Time of day page with no top or bottom line, a broken left one and a 2 px right one, and the
-- lit Built-in mood button missing its top, left or right; the Menu Lab draws all four right, so the
-- cause is in the game itself. Nothing for you to do: it opens Time of day, then Zones with the mood
-- tiles open, and for every small box on screen logs each of its four lines: shown, size in units and
-- in physical pixels, its position in pixels and how far off the pixel grid it sits.
-- Verdict per page: every line shown and exactly 1 physical pixel thick. A box with a line that is not
-- is listed with its numbers. Into CinematicDB.pillEdgeTestLog. Dev copy only.
local _, ns = ...

local NAMES = { "top", "bottom", "left", "right" }

-- Physical pixels in one unit of frame: its effective scale against the screen's.
local function PxPerUnit(frame)
	local _, physH = GetPhysicalScreenSize()
	local parent = UIParent
	local high = (parent:GetHeight() or 768) * (parent:GetEffectiveScale() or 1)
	if not physH or high <= 0 then return 1 end
	return (frame:GetEffectiveScale() or 1) * physH / high
end

local function Words(frame)
	if frame.GetText then
		local text = frame:GetText()
		if text and text ~= "" then return text end
	end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region.GetText then
			local text = region:GetText()
			if text and text ~= "" then return text end
		end
	end
	return frame:GetName() or "?"
end

-- Every shown frame under root holding small-box lines.
local function Boxes(root, list, depth)
	if not root or depth > 14 then return list end
	for _, child in ipairs({ root:GetChildren() }) do
		if child:IsVisible() then
			local slice = rawget(child, "themeSlice")
			if slice and slice.lines then list[#list + 1] = child end
			Boxes(child, list, depth + 1)
		end
	end
	return list
end

-- Inside the nearest scroll frame above it (a tile scrolled out of sight is not in the screenshot).
local function InView(region)
	local parent = region:GetParent()
	while parent and parent.GetObjectType and parent:GetObjectType() ~= "ScrollFrame" do parent = parent:GetParent() end
	if not parent then return true end
	local l, b, r, t = region:GetLeft(), region:GetBottom(), region:GetRight(), region:GetTop()
	local pl, pb, pr, pt = parent:GetLeft(), parent:GetBottom(), parent:GetRight(), parent:GetTop()
	return l and pl and l >= pl and r <= pr and b >= pb and t <= pt
end

local function Measure(r, page)
	local boxes = Boxes(_G.SettingsPanel or UIParent, {}, 0)
	local bad, shownBoxes = 0, 0
	for _, box in ipairs(boxes) do
		shownBoxes = shownBoxes + 1
		local k = PxPerUnit(box)
		local lines = rawget(box, "themeSlice").lines
		local parts, off = {}, false
		for i, line in ipairs(lines) do
			local w, h = line:GetWidth() or 0, line:GetHeight() or 0
			local left, bottom = line:GetLeft(), line:GetBottom()
			local thin = (i <= 2 and h or w) * k
			local shown = line:IsShown() and w > 0 and h > 0
			local exact = shown and thin >= 0.99 and thin <= 1.6 -- (1 px, off the pixel grid: snapped, 1 px was dropped in game, qb9dc)
			if not exact then off = true end
			local fx = left and (left * k) % 1 or -1
			local fy = bottom and (bottom * k) % 1 or -1
			-- (EDGE| lines: where each line should be in the screenshot, in its pixels from the top left; Tools/edgeshot.py
			-- reads the saved png at these and says whether a row of line colour is there.)
			if shown and left and bottom and Words(box) ~= "?" and InView(line) then -- (a bare colour swatch is brighter inside than its line: no)
				local _, physH = GetPhysicalScreenSize()
				local right, top = line:GetRight(), line:GetTop()
				r:Log(("EDGE|%s|%s|%.1f|%.1f|%.1f|%.1f"):format(Words(box):gsub("|", "/"):gsub("%s+", " "):sub(1, 24), NAMES[i],
					left * k, physH - top * k, right * k, physH - bottom * k))
			end
			parts[#parts + 1] = ("%s %s %.2fx%.2f u, %.2f px thick, grid off x %.2f y %.2f"):format(
				NAMES[i], shown and "shown" or "NOT SHOWN", w, h, thin, fx, fy)
		end
		if off then bad = bad + 1 end
		if off and bad <= 4 then
			r:Log(("%s: %q %.1fx%.1f u (%.2f px per unit), corner %s: %s"):format(
				off and "BAD" or "ok", Words(box), box:GetWidth(), box:GetHeight(), k,
				tostring(box.themeSliceCorner), table.concat(parts, "; ")))
		end
	end
	r:Verdict(shownBoxes > 0 and bad == 0,
		("%s: %d small boxes with edge lines on screen, %d with a line missing or not 1 px"):format(page, shownBoxes, bad))
end

ns.TestKit.Define({
	name = "pilledge",
	key = "pillEdgeTest",
	title = "Small box edge lines",
	about = "the four edge lines of the small rounded boxes: shown, 1 physical pixel thick",
	needs = "Nothing: it opens the pages itself",
	cineMode = false,
	gamepad = false,
	files = { "Style/StyleThemes.lua", "Style/TintStyle.lua" },
	context = function()
		local _, physH = GetPhysicalScreenSize()
		return ("UI scale %.3f, UIParent scale %.3f, screen height %s px, PixelUtil %s"):format(
			tonumber(GetCVar("uiScale")) or 0, UIParent:GetEffectiveScale() or 0, tostring(physH),
			tostring(PixelUtil ~= nil))
	end,
	steps = {
		{ key = "time", title = "Time of day: the Now pill and the phase cards", run = function(r)
			pcall(ns.OpenOptions, "Tint")
			r:Sleep(1.2)
			Measure(r, "Time of day")
			r:Shot("Time of day", { behind = _G.SettingsPanel or UIParent })
		end },
		{ key = "pill", title = "the Now pill's four lines in detail, then a shot", run = function(r)
			pcall(ns.OpenOptions, "Tint")
			r:Sleep(1.2)
			local pill
			for _, box in ipairs(Boxes(_G.SettingsPanel or UIParent, {}, 0)) do
				if (Words(box) or ""):find("^Now ") then pill = box break end
			end
			if not pill then return r:Skip("no Now pill on the page") end
			local slice = rawget(pill, "themeSlice")
			r:Log(("pill %.2fx%.2f u, left %s bottom %s, level %s strata %s, parent %s level %s, effective alpha %s, corner %s"):format(
				pill:GetWidth(), pill:GetHeight(), tostring(pill:GetLeft()), tostring(pill:GetBottom()),
				tostring(pill:GetFrameLevel()), tostring(pill:GetFrameStrata()),
				tostring(pill:GetParent() and pill:GetParent():GetObjectType()), tostring(pill:GetParent() and pill:GetParent():GetFrameLevel()),
				tostring(pill:GetEffectiveAlpha()), tostring(pill.themeSliceCorner)))
			for i, line in ipairs(slice.lines) do
				local layer, sub = line:GetDrawLayer()
				local cr, cg, cb, ca = line:GetVertexColor()
				local points = {}
				for n = 1, line:GetNumPoints() do
					local point, rel, relPoint, x, y = line:GetPoint(n)
					points[#points + 1] = ("%s>%s %s %.2f,%.2f"):format(point, rel == pill and "pill" or tostring(rel and rel:GetObjectType()), relPoint, x or 0, y or 0)
				end
				r:Log(("%s: shown %s visible %s, %.2fx%.2f u, layer %s/%s, alpha %s, rgba %.2f %.2f %.2f %.2f, rect L%s B%s R%s T%s, points %s"):format(
					NAMES[i], tostring(line:IsShown()), tostring(line:IsVisible()), line:GetWidth(), line:GetHeight(), tostring(layer), tostring(sub),
					tostring(line:GetAlpha()), cr or -1, cg or -1, cb or -1, ca or -1,
					tostring(line:GetLeft()), tostring(line:GetBottom()), tostring(line:GetRight()), tostring(line:GetTop()), table.concat(points, " | ")))
			end
			r:Sleep(0.3)
			r:Shot("the Now pill", { behind = _G.SettingsPanel or UIParent })
		end },
		{ key = "zones", title = "Zones with the mood tiles open", run = function(r)
			pcall(ns.OpenOptions, "Tint Zones")
			r:Sleep(1.2)
			local function Pill(root, depth)
				if not root or depth > 14 then return end
				for _, child in ipairs({ root:GetChildren() }) do
					if child:IsVisible() and child.isMoodPill then return child end
					local found = Pill(child, depth + 1)
					if found then return found end
				end
			end
			local pill = Pill(_G.SettingsPanel or UIParent, 0)
			r:Verdict(pill ~= nil, "the Mood pill is on the page")
			if pill and pill:GetScript("OnClick") then pill:GetScript("OnClick")(pill) end
			r:Sleep(0.8)
			Measure(r, "Zones, tiles open")
			r:Shot("Zones, tiles open", { behind = _G.SettingsPanel or UIParent })
			if pill and pill:GetScript("OnClick") then pill:GetScript("OnClick")(pill) end
		end },
	},
})
