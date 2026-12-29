-- Range Vision's icons and distance where they stand and how they look (Visions/RangeMarks.lua; card
-- Tools/audits/2026-12-28-range-icons.md), offline:
--   python -I Tools/offline/run.py Tools/offline/rangeyouiconsmatrix.lua [forever|retail]
-- Under you: the first icon with a second, the distance or both; far, just come in (the first still fading), settled, and the
-- first hidden by its Show in. On the nameplate: three icons as the first goes. The ready flash and the red by When. Below by
-- the size of the game's nameplates.
-- luacheck: ignore 111 112 113 121 122
RANGE_ENV_RECORD = true
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, wow, Run, db = env.ns, env.wow, env.Run, env.ns.db
env.EventMode()
local cine = false
ns.IsCineModeOn = function() return cine end
ns.RowOnNow = function(key) return key ~= ns.RANGE_PLACE_ROW.You end
db.handleRangeHint = true
C_Spell.GetSpellTexture = function(id) return "tex" .. id end
ns.RangeYards.Bracket = function() return 35, 40, true end
local at, size, plainPoint, plainSize = {}, {}, wow.Methods.SetPoint, wow.Methods.SetSize
wow.Methods.SetPoint = function(self, point, on, to, x, y, ...)
	at[self] = { point = point, on = on, to = to, x = x or 0, y = y or 0 }
	return plainPoint(self, point, on, to, x, y, ...)
end
wow.Methods.SetSize = function(self, w, h) size[self] = { w, h } return plainSize(self, w, h) end
local function Refresh() ns.RangeHintRefresh() ns.RangeLooksRefresh() end
local function Clean()
	cine = false
	env.Target(false)
	Run(2)
	env.Only()
	for key in pairs(db) do
		if type(key) == "string" and (key:find("^rangeCopy") or key:find("^rangeLookYou%d") or key:find("^rangeLookPlate%d") or key:find("^rangePlaceWhen")
			or key:find("^rangePlaceSpell") or key == "rangeSpotPlate") then db[key] = nil end
	end
	for _, key in pairs(ns.RANGE_KEEP_KEY) do db[key] = 0 end
	Refresh()
	-- (Fresh boxes: nothing left over from the cell before.)
	ns.rangeMarkBoxes.You, ns.rangeMarkBoxes.Plate = nil, nil
end
local function Rows(family, list)
	for i, each in ipairs(list) do
		local slot = i == 1 and family or family .. i
		if i > 1 then db["rangeCopy" .. slot] = true end
		db["rangeLook" .. slot], db["rangePlaceWhen" .. slot] = each[1] == "yards" and "yards" or "spell", each[2]
		db["rangePlaceSpell" .. slot .. "MAGE"] = each[1] == "yards" and 116 or each[1]
	end
	Refresh()
end
local function All(value) for _, id in ipairs({ 116, 133, 2136 }) do env.Answer(id, value) end end
-- (The stand-in's animations never end: an icon's fade ended here, as the game ends it.)
local function EndFades(box)
	for _, icon in pairs(box and box.icons or {}) do
		if not icon.on and icon:IsShown() then
			local fn = icon.down:GetScript("OnFinished")
			if fn then fn(icon.down) end
		end
	end
end

local function Under(c)
	Clean()
	local list = { { 116, c.first } }
	if c.with ~= "distance" then list[#list + 1] = { 2136, "always" } end
	if c.with ~= "icon" then list[#list + 1] = { "yards", "always" } end
	Rows("You", list)
	cine = c.when == "hidden"
	All(false)
	env.Target(true)
	Run(1.5)
	if c.when == "fading" or c.when == "in" then
		All(true)
		-- (An answer turned to in is taken at once.)
		Run(0.1, 0.02)
		if c.when == "in" then Run(2) end
	end
	local frame, box = env.RH.frame, ns.rangeMarkBoxes.You
	local lit = (rawget(env.RH.mark, "_a") or 0) > 0.05
	local wide = size[frame][1]
	local mid = (at[box].x or 0) + (at[box].to == "RIGHT" and wide / 2 or 0)
	local first = at[env.RH.mark] and at[env.RH.mark].x or 0 -- (its place in the row since 2026-12-29; on the spot before)
	local out = { lit and "first up" or "first gone" }
	local icon = box.icons[2]
	if icon and icon.on then
		local x = mid + at[icon].x
		out[#out + 1] = ("second at %g"):format(x)
		if lit then out[1] = ("first up at %g"):format(first) end
		if lit and x - 18 < first + 18 then out[#out] = out[#out] .. " ON IT" end
	end
	local line = box.words[1]
	if line and line.on then
		local p = at[line.text]
		local x = (p.on == frame and 0 or mid) + p.x
		local top = p.on == frame and (p.to == "BOTTOM" and -size[frame][2] / 2 or 0) + p.y or p.y - 0.5
		out[#out + 1] = ("distance at %d, %s"):format(x, top <= -18 and "under" or "level")
		if top > -18 and (lit and x - 25 < 18) then out[#out] = out[#out] .. " ON IT" end
	end
	return table.concat(out, ", ")
end
Matrix.Run({
	name = "range-you-icons", fixed = { client = client },
	dims = { { "first", { "out", "always" } }, { "with", { "icon", "distance", "both" } }, { "when", { "far", "fading", "in", "hidden" } } },
	cell = Under,
	expect = function(c)
		local up = c.when ~= "hidden" and (c.first == "always" or c.when ~= "in")
		local words = { up and "first up" or "first gone" }
		if c.with ~= "distance" then
			words[2] = "second at " .. (up and 18 or 0) -- (1 apart, the row from a whole pixel: the user, 2026-12-29)
			if up then words[1] = "first up at -19" end
		end
		if c.with ~= "icon" then words[#words + 1] = "distance at 0, " .. ((up or c.with == "both") and "under" or "level") end
		return table.concat(words, ", ")
	end,
})

Matrix.Run({
	name = "range-plate-icons", fixed = { client = client },
	dims = { { "goes", { "first", "middle", "last" } }, { "when", { "up", "fading", "gone" } } },
	cell = function(c)
		Clean()
		local n = c.goes == "first" and 1 or c.goes == "middle" and 2 or 3
		local list = {}
		for i, spell in ipairs({ 116, 133, 2136 }) do list[i] = { spell, i == n and "out" or "always" } end
		Rows("Plate", list)
		All(false)
		env.Target(true)
		Run(1)
		local box = ns.rangeMarkBoxes.Plate
		if c.when ~= "up" then env.Answer(({ 116, 133, 2136 })[n], true) Run(0.4) end
		if c.when == "gone" then EndFades(box) Run(1) end -- (the rest slide together)
		local out, last, over = {}, nil, false
		for i = 1, 3 do
			local icon = box.icons[i]
			if icon:IsShown() then
				local x = at[icon].x
				if last and x - last < 26 then over = true end
				last = x
				out[#out + 1] = ("%s%g"):format(icon.on and "" or "fading ", x)
			end
		end
		return table.concat(out, " ") .. (over and " OVER EACH OTHER" or "")
	end,
	expect = function(c)
		if c.when == "gone" then return "-15 14" end -- (the row from a whole pixel)
		local n = c.goes == "first" and 1 or c.goes == "middle" and 2 or 3
		local out = {}
		for i, x in ipairs({ -29, 0, 29 }) do out[i] = (c.when == "fading" and i == n and "fading " or "") .. x end
		return table.concat(out, " ")
	end,
})

-- Three icons (2026-12-29): the row's middle, its gaps, and what the border and the background are drawn round; Close the gaps off,
-- each in its place. (x: the middles of those on screen; the drawn ones: how many border lines each has.)
Matrix.Run({
	name = "range-you-row", fixed = { client = client },
	dims = { { "close", { "on", "off" } }, { "look", { "plain", "border", "panel" } }, { "up", { "all", "no-first", "no-middle" } } },
	cell = function(c)
		Clean()
		db.rangeIconYouClose = c.close == "on"
		db.rangeHintBorder, db.rangeHintBack = c.look == "border" and "thin" or "none", c.look == "panel" and "panel" or "none"
		Rows("You", { { 116, c.up == "no-first" and "in" or "always" }, { 133, c.up == "no-middle" and "in" or "always" }, { 2136, "always" } })
		All(false)
		env.Target(true)
		Run(1.5)
		local box, out = ns.rangeMarkBoxes.You, {}
		local function Say(parts, x)
			local lines = 0
			for _, t in ipairs(parts and parts.edges or {}) do if t:IsShown() then lines = lines + 1 end end
			local back = parts and parts.back[1]:IsShown() and " back" or ""
			out[#out + 1] = ("%g%s%s"):format(x, lines > 0 and " border" or "", back)
		end
		local mid = (at[box].x or 0) + (at[box].to == "RIGHT" and size[env.RH.frame][1] / 2 or 0)
		if (rawget(env.RH.mark, "_a") or 0) > 0.05 then Say(ns.RangeHintParts, at[env.RH.mark] and at[env.RH.mark].x or 0) end
		for i = 2, 3 do
			local icon = box.icons[i]
			if icon and icon:IsShown() then Say(icon.parts, mid + at[icon].x) end
		end
		db.rangeIconYouClose, db.rangeHintBorder, db.rangeHintBack = nil, nil, nil
		return table.concat(out, ", ")
	end,
	expect = function(c)
		local step = c.look == "panel" and 49 or c.look == "border" and 39 or 37 -- (1 apart, their lines clear of each other)
		local left = math.floor(step / 2) -- (two: from a whole pixel)
		if c.look == "border" then left = 19 end
		local places = c.up == "all" and { -step, 0, step } or c.close == "on" and { left - step, left }
			or c.up == "no-first" and { 0, step } or { -step, step }
		for i, x in ipairs(places) do places[i] = ("%g"):format(x) .. (c.look == "border" and " border" or c.look == "panel" and " back" or "") end
		return table.concat(places, ", ")
	end,
})

-- The gaps in the screen's own pixels, rounded as the game draws (the user's shot, 2026-12-29: 3 units were 3.6 pixels, drawn 4
-- then 3): every gap the setting's, plus the lines that stand out into it, on any screen and scale, whatever the sizes.
do
	local plainScale = wow.Methods.GetEffectiveScale
	local wasScreen = _G.GetPhysicalScreenSize
	Matrix.Run({
		name = "range-gap-pixels", fixed = { client = client },
		dims = { { "screen", { 768, 1080, 1440, 2160 } }, { "scale", { 0.64, 0.71, 1 } }, { "row", { "You", "above", "left" } },
			{ "gap", { 0, 1, 6 } }, { "look", { "plain", "border", "panel" } } },
		cell = function(c)
			Clean()
			_G.GetPhysicalScreenSize = function() return c.screen * 16 / 9, c.screen end
			wow.Methods.GetEffectiveScale = function() return c.scale end
			local family = c.row == "You" and "You" or "Plate"
			local slots = { family, family .. "2", family .. "3" }
			Rows(family, { { 116, "always" }, { 133, "always" }, { 2136, "always" } })
			if family == "Plate" then db.rangeSpotPlate = c.row end
			db["rangeIcon" .. family .. "Gap"] = c.gap
			for i, slot in ipairs(slots) do
				ns.SetRangeIconSetting({ slot }, "scale", ({ 1.05, 1.5, 2.35 })[i], false)
				ns.SetRangeIconSetting({ slot }, "border", c.look == "border" and "mark" or "none", false)
				ns.SetRangeIconSetting({ slot }, "back", c.look == "panel" and "panel" or "none", false)
			end
			Refresh()
			All(false)
			env.Target(true)
			Run(1.5)
			local px, box, edges = c.scale * c.screen / 768, ns.rangeMarkBoxes[family], {}
			local anchor = family == "You" and at[box].to == "RIGHT" and size[env.RH.frame][1] / 2 or 0
			for i = 1, 3 do
				local icon = box.icons[i]
				local parts = icon and icon.parts or family == "You" and i == 1 and ns.RangeHintParts
				local mark = parts == ns.RangeHintParts
				local x = mark and at[env.RH.mark].x or at[icon].x + anchor
				local wide = parts and size[parts.holder][1] or size[icon][1]
				edges[#edges + 1] = { (x - wide / 2) * px, (x + wide / 2) * px }
			end
			for _, slot in ipairs(slots) do db[ns.RANGE_ICON_LOOK_KEY[slot]] = nil end
			db["rangeIcon" .. family .. "Gap"] = nil
			_G.GetPhysicalScreenSize, wow.Methods.GetEffectiveScale = wasScreen, plainScale
			local out, widths = {}, {}
			for _, off in ipairs({ 0.13, 0.4, 0.61, 0.87 }) do -- (wherever the row itself falls on the pixels)
				local function Round(v) return math.floor(v + off + 0.5) end
				local w = {}
				for i, edge in ipairs(edges) do w[i] = Round(edge[2]) - Round(edge[1]) end
				widths[#widths + 1] = table.concat(w, " ") -- (an icon as wide wherever it falls: the shot's were 43, 43 and 44)
				out[#out + 1] = ("%d %d"):format(Round(edges[2][1]) - Round(edges[1][2]), Round(edges[3][1]) - Round(edges[2][2]))
			end
			for i = 2, #out do
				if out[i] ~= out[1] then return "UNEVEN: " .. table.concat(out, ", ") end
				if widths[i] ~= widths[1] then return "ICONS DRAWN UNEVEN: " .. table.concat(widths, ", ") end
			end
			return out[1]
		end,
		expect = function(c)
			local line = c.look == "border" and 2 * math.max(1, math.floor(c.scale * c.screen / 768 + 0.5)) or 0
			return ("%d %d"):format(c.gap + line, c.gap + line)
		end,
	})
end

local function Lit(icon) return icon and icon.burst and icon.burst:IsShown() and true or false end
Matrix.Run({
	name = "range-icon-flash", fixed = { client = client },
	dims = { { "when", { "always", "in", "arrive", "out", "leave" } }, { "time", { "first", "second" } }, { "target", { "same", "new-in-range" } } },
	cell = function(c)
		Clean()
		Rows("Plate", { { 133, c.when } })
		db[ns.RANGE_KEEP_KEY.Plate] = 1.5
		local any = false
		for i = 1, c.time == "second" and 2 or 1 do
			any = false
			env.Answer(133, false)
			env.Target(true)
			Run(1)
			if c.target == "new-in-range" then env.Target(false) env.Answer(133, true) env.Target(true) else env.Answer(133, true) end
			for _ = 1, 12 do
				Run(0.05)
				any = any or Lit(ns.rangeMarkBoxes.Plate and ns.rangeMarkBoxes.Plate.icons[1])
			end
			if i == 1 then env.Target(false) Run(3) end
		end
		return any and "flash" or "no flash"
	end,
	pins = { { "", "flash" }, { "when=leave", "no flash" }, { "when=out", "no flash" }, { "target=new-in-range", "no flash" } },
})

Matrix.Run({
	name = "range-icon-red", fixed = { client = client },
	dims = { { "place", { "You", "Plate" } }, { "when", { "out", "always", "pressout", "pressin" } }, { "red", { "on", "off" } } },
	cell = function(c)
		Clean()
		Rows(c.place, { { 133, c.when } })
		db.rangeHintRed, db.rangeIconPlateRed = c.red == "on", c.red == "on"
		env.Answer(133, c.when == "pressin")
		env.Target(true)
		Run(1)
		if c.when == "pressout" then env.RH.Press("UNIT_SPELLCAST_FAILED", 133) elseif c.when == "pressin" then env.RH.Press("UNIT_SPELLCAST_SENT", 133) end
		Run(0.1)
		local art = c.place == "You" and ns.RangeHintParts.shape or ns.rangeMarkBoxes.Plate.icons[1].art
		local up = c.place == "You" and (rawget(env.RH.mark, "_a") or 0) > 0 or c.place == "Plate" and ns.rangeMarkBoxes.Plate.icons[1].on
		local color = rawget(art, "_color") or "1.000"
		db.rangeHintRed, db.rangeIconPlateRed = nil, nil
		return (up and "up, " or "hidden, ") .. (color:find("^0.900 0.120") and "red" or "own colors")
	end,
	pins = { { "", "up, own colors" }, { "red=on", "up, red" }, { "when=pressin", "up, own colors" } },
})

local SCALE = { Small = 0.8, Medium = 1, Large = 1.25, ExtraLarge = 1.4, Huge = 1.6 }
Matrix.Run({
	name = "range-below-cast", fixed = { client = client },
	dims = { { "size", { "Small", "Medium", "Large", "ExtraLarge", "Huge", "unknown" } }, { "style", { "inside", "outside", "classic" } }, { "drawn", { "1", "1.2" } } },
	cell = function(c)
		Clean()
		local s = SCALE[c.size]
		NamePlateSetupOptions = s and { castBarHeight = (c.style == "inside" and 16 or c.style == "classic" and 10 or 6) * s, castIconHeight = 10 * s,
			castBarToHealthBarSpacing = (c.style == "classic" and 4 or 2) * s, spellNameInsideCastBar = c.style ~= "outside" } or nil
		db.rangeSpotPlate = "below"
		Rows("Plate", { { 133, "always" } })
		env.Target(true)
		local bar = C_NamePlate.GetNamePlateForUnit("target").UnitFrame.healthBar
		rawset(bar, "GetEffectiveScale", function() return tonumber(c.drawn) end)
		env.Target(false)
		env.Target(true)
		Run(0.5)
		local y = -at[ns.rangeMarkBoxes.Plate].y
		rawset(bar, "GetEffectiveScale", nil)
		NamePlateSetupOptions = nil
		local cast = s and (c.style == "classic" and 14 or 18) * s * tonumber(c.drawn) or 0
		return ("%g under, %s"):format(math.floor(y * 100 + 0.5) / 100, y >= cast - 0.01 and "clear" or "ON THE CAST BAR")
	end,
	expect = function(c)
		local s = SCALE[c.size]
		local cast = s and (c.style == "classic" and 14 or 18) * s * tonumber(c.drawn) or 0
		return ("%g under, clear"):format(math.max(18, math.floor(cast * 100 + 0.5) / 100))
	end,
})
