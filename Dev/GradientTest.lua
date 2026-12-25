-- /cine debug gradtest [steps]: the bar gradients, By health and the pop-up
-- color palette, in one run (2026-11-19). Each step sets what it needs (the
-- Unit Frames, Raid Frames, Personal Resources and Tooltips pages on, frames
-- following their Default tab) and puts the last step's settings back first.
-- Two screenshots a step, what the bars' fills read back, and By health's
-- counts (curve colors drawn as a gradient or flat: does the game take a
-- curve's color in SetGradient?) go in CinematicDB.gradientTestLog.
--
-- A kit test (Dev/TestKit.lua); every setting put back at the end (the kit's
-- undo; a /reload in the middle puts them back at the next login):
--   1 your      health red to blue, left to right (Unit Frames)
--   2 darker    health and power each to a darker one of their color, top to bottom
--   3 health    By health, flat: green full, yellow half, red empty (take damage)
--   4 healthgr  By health with a gradient to black (take damage; PASS: the
--               game takes a curve's color in a gradient)
--   5 raid      party/raid frames: By health and Darker (in a group only)
--   6 personal  the bars under your character: red to blue, power darker
--   7 tooltip   the tooltip's health bar: Darker, top to bottom (point at
--               someone: it waits for it)
--   8 palettepop   the pop-up palette: on the screen, every name fits, the
--               rings, the recent row, its cost (PASS/FAIL), shots. Hands off
--   9 palettepage  the same box under a Style row's Palette button, the row
--               grown to hold it (PASS/FAIL), shots. Hands off
-- Steps 1, 2, 5, 6 have no verdict: look at their screenshots. No damage seen
-- in 3 or 4: a SKIP (redo: /cine debug gradtest 3). Dev copy only.
local _, ns = ...

local WAIT = 4    -- seconds to read a step
local STEP = 16   -- seconds a step lasts in all

local RED, BLUE, BLACK = { 1, 0.2, 0.2 }, { 0.1, 0.3, 1 }, { 0, 0, 0 }
local GREEN, YELLOW = { 0.2, 0.85, 0.3 }, { 1, 0.85, 0.1 }

-- (Every setting the steps touch: put back at the end, and the last step's
-- before each step.)
local KEYS = { "ufStyle", "rfStyle", "prdStyle", "tooltipStyle",
	"ufHealthColor", "ufHealthR", "ufHealthG", "ufHealthB", "ufHealthMidR", "ufHealthMidG", "ufHealthMidB",
	"ufHealthLowR", "ufHealthLowG", "ufHealthLowB", "ufGradient", "ufGradR", "ufGradG", "ufGradB", "ufGradDir",
	"ufPowerGradient", "ufPowerGradR", "ufPowerGradG", "ufPowerGradB",
	"rfHealthColor", "rfHealthR", "rfHealthG", "rfHealthB", "rfHealthMidR", "rfHealthMidG", "rfHealthMidB",
	"rfHealthLowR", "rfHealthLowG", "rfHealthLowB", "rfGradient", "rfGradDir",
	"prdHealthColor", "prdHealthR", "prdHealthG", "prdHealthB", "prdGradient", "prdGradR", "prdGradG", "prdGradB",
	"prdPowerGradient", "prdGradDir", "prdPowerGradDir",
	"tooltipGradient", "tooltipGradDir" }
for _, id in ipairs({ "PLAYER", "TARGET", "FOCUS", "PET", "TOT", "PARTY" }) do KEYS[#KEYS + 1] = "ufOwn_" .. id end
for _, id in ipairs({ "RAID", "PARTY", "ARENA" }) do KEYS[#KEYS + 1] = "rfOwn_" .. id end

local function Set(db, list)
	for key, value in pairs(list) do db[key] = value end
end
local function Color(db, stem, c) db[stem .. "R"], db[stem .. "G"], db[stem .. "B"] = c[1], c[2], c[3] end

local SPECS = {
	{ key = "your", say = "Your PLAYER FRAME's health bar: RED at the left, BLUE at the right. Just look.",
		begin = function(db)
			Set(db, { ufStyle = true, ufHealthColor = "custom", ufGradient = "on", ufGradDir = "right" })
			Color(db, "ufHealth", RED)
			Color(db, "ufGrad", BLUE)
		end },
	{ key = "darker", say = "Your PLAYER FRAME's health and power bars: their color at the TOP, darker at the bottom. Just look.",
		begin = function(db)
			Set(db, { ufStyle = true, ufHealthColor = "class", ufGradient = "shade", ufPowerGradient = "shade",
				ufGradDir = "down" })
		end },
	{ key = "health", say = "TAKE SOME DAMAGE (jump off something, or hit a training dummy). Your health bar: green when full, yellow at half, red when low.",
		hurt = true,
		begin = function(db)
			Set(db, { ufStyle = true, ufHealthColor = "health", ufGradient = "off" })
			Color(db, "ufHealth", GREEN)
			Color(db, "ufHealthMid", YELLOW)
			Color(db, "ufHealthLow", RED)
		end },
	{ key = "healthgr", say = "TAKE SOME DAMAGE again. Your health bar: as before, darkening toward the bar's RIGHT END (a low bar keeps its color).",
		hurt = true,
		begin = function(db)
			Set(db, { ufStyle = true, ufHealthColor = "health", ufGradient = "on", ufGradDir = "right" })
			Color(db, "ufHealth", GREEN)
			Color(db, "ufHealthMid", YELLOW)
			Color(db, "ufHealthLow", RED)
			Color(db, "ufGrad", BLACK)
		end },
	{ key = "raid", say = "Your PARTY or RAID frames: health by health (green, yellow, red), darker at the right. Only in a group: else just wait.",
		handsOff = true,
		begin = function(db)
			Set(db, { rfStyle = true, rfHealthColor = "health", rfGradient = "shade", rfGradDir = "right" })
			Color(db, "rfHealth", GREEN)
			Color(db, "rfHealthMid", YELLOW)
			Color(db, "rfHealthLow", RED)
			return ("in a group %s, %d members"):format(tostring(IsInGroup()), GetNumGroupMembers())
		end },
	{ key = "personal", say = "The bars UNDER YOUR CHARACTER: health RED to BLUE, power darker at the right. Just look.",
		begin = function(db)
			Set(db, { prdStyle = true, prdHealthColor = "custom", prdGradient = "on", prdPowerGradient = "shade",
				prdGradDir = "right", prdPowerGradDir = "right" })
			Color(db, "prdHealth", RED)
			Color(db, "prdGrad", BLUE)
			local root = _G.PersonalResourceDisplayFrame
			return ("personal bars %s, shown %s"):format(type(root), tostring(root and root:IsShown()))
		end },
	{ key = "tooltip", say = "POINT THE MOUSE AT ANY PLAYER OR NPC. The tooltip's health bar: its color at the top, darker at the bottom.",
		tooltip = true,
		begin = function(db)
			Set(db, { tooltipStyle = true, tooltipGradient = "shade", tooltipGradDir = "down" })
		end },
}

local hurt -- (this step saw your health change)

local function T(v)
	if issecretvalue and issecretvalue(v) then return "secret" end
	if type(v) == "number" then return ("%.2f"):format(v) end
	return tostring(v)
end

local function Refresh(r)
	for _, name in ipairs({ "RefreshUnitStyle", "RefreshRaidStyle", "RefreshPersonalStyle", "RefreshTooltipStyle" }) do
		if ns[name] then
			local ok, err = pcall(ns[name])
			if not ok and r then r:Log(("%s error: %s"):format(name, tostring(err))) end
		end
	end
end

-- The last step's settings put back (as they were before the run).
local function Clean()
	local undo = CinematicDB.gradientTestUndo
	for key, value in pairs(undo and undo.settings or {}) do
		if value == "<nil>" then ns.db[key] = nil else ns.db[key] = value end
	end
	if ns.ColorPalette then ns.ColorPalette.Close() end
end

-- What a bar's fill reads back (a gradient reads as its first color, or white).
local function Fill(name, bar)
	if not (bar and bar.GetStatusBarTexture) then return ("%s: none"):format(name) end
	local fill = bar:GetStatusBarTexture()
	if not fill then return ("%s: no fill"):format(name) end
	local r, g, b = fill:GetVertexColor()
	local okBar, br, bg, bb = pcall(bar.GetStatusBarColor, bar)
	local value, most = bar:GetValue(), select(2, bar:GetMinMaxValues())
	local okLayer, layer = pcall(function() return ns.UnitStyleLayerReport and ns.UnitStyleLayerReport(fill) end)
	return ("%s: fill %s %s %s, bar %s %s %s, value %s of %s, shown %s, desat %s | %s"):format(name, T(r), T(g), T(b),
		okBar and T(br) or "error", T(bg), T(bb), T(value), T(most), T(bar:IsVisible()),
		T(fill.IsDesaturated and fill:IsDesaturated()), okLayer and tostring(layer) or ("layer report error " .. tostring(layer)))
end
local function Bars(r)
	local player = _G.PlayerFrame
	local content = player and player.PlayerFrameContent and player.PlayerFrameContent.PlayerFrameContentMain
	local health = content and content.HealthBarsContainer and content.HealthBarsContainer.HealthBar
		or _G.PlayerFrameHealthBar
	local power = content and content.ManaBarArea and content.ManaBarArea.ManaBar or _G.PlayerFrameManaBar
	r:Log(Fill("player health", health))
	r:Log(Fill("player power", power))
	local member = _G.CompactPartyFrameMember1 or _G.CompactRaidFrame1
	if member then r:Log(Fill("first group frame health", member.healthBar)) end
	local root = _G.PersonalResourceDisplayFrame
	local holder = root and root.HealthBarsContainer
	r:Log(Fill("personal health", holder and holder.healthBar or root and (root.healthbar or root.healthBar)))
	r:Log(Fill("personal power", root and root.PowerBar))
	r:Log(Fill("tooltip health", _G.GameTooltipStatusBar))
	local okHealth, now = pcall(UnitHealth, "player")
	local okMax, most = pcall(UnitHealthMax, "player")
	r:Log(("your health %s of %s, in combat %s"):format(okHealth and T(now) or "error", okMax and T(most) or "error",
		tostring(InCombatLockdown())))
end

local function Stats()
	local s = ns.ByHealthStats
	if not s then return "no By health counts" end
	return ("By health: curve colors %d, as a gradient %d, flat %d, failed %d%s%s"):format(s.curve, s.grad, s.flat,
		s.fail, s.err and (", last error " .. s.err) or "", s.gradErr and (", gradient refused: " .. s.gradErr) or "")
end
local function ResetStats()
	local s = ns.ByHealthStats
	if not s then return end
	s.curve, s.grad, s.flat, s.fail, s.err, s.gradErr = 0, 0, 0, 0, nil, nil
end

local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function(_, _, unit)
	if unit == "player" then hurt = true end
end)

local function ShotWithBars(r, index, spec, label)
	pcall(Bars, r)
	r:Log(Stats())
	r:Shot(("step %d %s %s"):format(index, spec.key, label))
end

local function Verdict(r, index, spec, setup)
	local s = ns.ByHealthStats or {}
	local tail = (" | %s; %s"):format(Stats(), setup or "-")
	if spec.hurt then
		if not ns.CanColorByHealth then
			r:Skip("this client has no color curves" .. tail)
		elseif not hurt then
			r:Skip(("NO DAMAGE SEEN (redo: /cine debug gradtest %d)%s"):format(index, tail))
		elseif (s.curve or 0) == 0 then
			r:Fail("By health never drew (" .. tostring(s.err) .. ")" .. tail)
		elseif spec.key == "healthgr" then
			r:Verdict((s.grad or 0) > 0, ((s.grad or 0) > 0 and "the game takes a curve's color in a gradient"
				or ("NO GRADIENT: drawn flat (" .. tostring(s.gradErr) .. ")")) .. tail)
		else
			r:Pass("By health drew " .. s.curve .. " times (see the screenshots)" .. tail)
		end
	else
		r:Log("ran: see the screenshots" .. tail)
	end
end

local function SpecStep(index, spec)
	return function(r)
		Clean()
		hurt = false
		ResetStats()
		r:Log(("in combat %s"):format(tostring(InCombatLockdown())))
		-- (Frames follow their Default tab, where the steps set things.)
		for _, key in ipairs(KEYS) do
			if key:find("^ufOwn_") or key:find("^rfOwn_") then r:Set(key, false) end
		end
		local db = setmetatable({}, { __index = ns.db, __newindex = function(_, key, value) r:Set(key, value) end })
		local ok, setup = pcall(spec.begin, db)
		setup = ok and (setup or "set") or ("setup error: " .. tostring(setup))
		Refresh(r)
		r:Log(setup)
		if not ok then return r:Fail(setup) end
		if spec.tooltip then
			r:WaitFor(spec.say, { check = function()
				local okTip, _, unit = pcall(GameTooltip.GetUnit, GameTooltip)
				return okTip and unit and GameTooltip:IsShown()
			end })
			r:Sleep(0.3)
			ShotWithBars(r, index, spec, "tooltip")
			return Verdict(r, index, spec, setup)
		end
		watcher:RegisterUnitEvent("UNIT_HEALTH", "player")
		r:Prompt(spec.say, ("Get ready, then %d s recorded."):format(STEP - WAIT), STEP, nil, spec.handsOff)
		r:Sleep(WAIT + 2)
		-- (Two screenshots: 2 s in, and near the end, with what the bars read back.)
		ShotWithBars(r, index, spec, 1)
		r:Sleep(math.max(0.5, STEP - 2 - (WAIT + 2) - 2.7))
		ShotWithBars(r, index, spec, 2)
		watcher:UnregisterAllEvents()
		Verdict(r, index, spec, setup)
	end
end

local steps = {}
for index, spec in ipairs(SPECS) do
	steps[index] = { key = spec.key, title = spec.say:match("^[^:.]+"), seconds = not spec.tooltip and STEP or nil,
		run = SpecStep(index, spec) }
end

-- The palette's box, checked the same way in both places.
local function Inside(a, b)
	local l, r1, t, bt = a:GetLeft(), a:GetRight(), a:GetTop(), a:GetBottom()
	return l and b:GetLeft() and l >= b:GetLeft() - 0.5 and r1 <= b:GetRight() + 0.5 and t <= b:GetTop() + 0.5
		and bt >= b:GetBottom() - 0.5
end
local function CheckBox(r, box, now)
	local palette = ns.ColorPalette
	local cut, shown, outside, blank = {}, 0, 0, 0
	for _, family in ipairs(palette.families) do
		for _, color in ipairs(family.shades) do
			local dot = box.cells[color]
			if dot:IsVisible() then shown = shown + 1 end
			if not Inside(dot, box) then outside = outside + 1 end
			if not dot.swatch:GetTexture() then blank = blank + 1 end
			box:ShowName(color)
			if box.nameLine:IsTruncated() then cut[#cut + 1] = ns.L[color.name] end
		end
	end
	box:ShowName({ 0.123, 0.456, 0.789 })
	if box.nameLine:IsTruncated() then cut[#cut + 1] = box.nameLine:GetText() end
	box:ShowName(nil)
	r:Verdict(shown == 55 and outside == 0 and blank == 0,
		("%d of 55 dots shown, %d past the box, %d with no art"):format(shown, outside, blank))
	r:Verdict(#cut == 0, "every name fits" .. (#cut > 0 and ", but: " .. table.concat(cut, ", ") or ""))
	local alpha = box:GetEffectiveAlpha()
	r:Verdict(alpha > 0.9, ("the box is solid (alpha %.2f)"):format(alpha))
	local red = palette.byName.Phoenix
	box.cells[red]:Click()
	local nr, ng, nb = now()
	r:Verdict(palette.Near(red, nr, ng, nb), "a click on Phoenix sets it")
	r:Verdict(box.shadeRing.dot == box.cells[red] and box.shadeRing.gold:IsShown(), "the gold ring is on it")
	r:Verdict(box.recent[1]:IsShown() and box.recentRing.dot == box.recent[1], "it's first in the recent row")
end
-- (The widened dot a pointed-at one gets, for the shot.)
local function PointAt(box, name)
	local dot = box.cells[ns.ColorPalette.byName[name]]
	dot:GetScript("OnEnter")(dot)
	return function() dot:GetScript("OnLeave")(dot) end
end

steps[#steps + 1] = { key = "palettepop", title = "the pop-up color palette",
	proven = "gradtest qada1, both clients: every check and both shots", handsOff = true, run = function(r)
	r:Set("colorRecent", {})
	local color = { 1, 1, 1 }
	local function Open() ns.OpenColorPicker(color[1], color[2], color[3], function(a, b, c) color = { a, b, c } end) end
	local start = debugprofilestop()
	Open()
	local first = debugprofilestop() - start
	local pop = _G.CinematicColorPalette
	if not r:Verdict(pop and pop:IsShown(), "it opened") then return end
	start = debugprofilestop()
	for _ = 1, 100 do pop.box:Refresh() end
	r:Log(("cost: first open %.2f ms (built then, unless opened before), a refresh %.3f ms"):format(first,
		(debugprofilestop() - start) / 100))
	r:Sleep(0.3)
	r:Verdict(Inside(pop, UIParent), "all of it on the screen")
	r:Shot("pop-up, Elune", { behind = pop })
	CheckBox(r, pop.box, function() return color[1], color[2], color[3] end)
	local leave = PointAt(pop.box, "Twisting Nether")
	r:Shot("pop-up, Phoenix picked, Twisting Nether pointed at", { behind = pop })
	leave()
	ns.ColorPalette.Close()
	r:Verdict(not pop:IsShown(), "it closes")
end }

steps[#steps + 1] = { key = "palettepage", title = "the palette on a Style page",
	proven = "gradtest q7597, both clients: every check and the shot", handsOff = true, run = function(r)
	for _, key in ipairs({ "styleGeneral", "bubblesStyle" }) do r:Set(key, true) end
	r:Set("bubblesBack", "custom")
	r:Set("colorRecent", {})
	for _, key in ipairs({ "bubblesBackR", "bubblesBackG", "bubblesBackB" }) do r:Set(key, 1) end
	ns.OpenOptions("Bubble Style")
	r:Sleep(0.5)
	local look
	for _, each in ipairs(ns.LOOK_PANELS or {}) do
		if each.inline and each.title == ns.L["Chat bubbles"] then look = each end
	end
	if not look then return r:Fail("no Chat bubbles look on the page") end
	-- (Its Background tab: the one whose page has the color row.)
	local tabs, holder = {}, nil
	local function Walk(frame)
		if frame.isChips and frame.more then holder = holder or frame end
		if frame.dot and frame.line and frame.name and frame.Click then tabs[#tabs + 1] = frame end
		for _, child in ipairs({ frame:GetChildren() }) do Walk(child) end
	end
	Walk(look.pop)
	if not holder then return r:Fail("no color row on the page") end
	for _, tab in ipairs(tabs) do
		if not holder:IsVisible() then tab:Click() end
	end
	if not r:Verdict(holder:IsVisible() and holder.more:IsEnabled(), "its color row is up") then return end
	-- (The quick row: the box's dots, one ringed, clear of the Palette button.)
	local quick, ring, up = holder.quick, holder.ring, 0
	for _, dot in ipairs(quick) do if dot:IsVisible() and dot.swatch:GetTexture() then up = up + 1 end end
	r:Verdict(up == 10 and quick[10]:GetRight() <= holder.more:GetLeft(), ("%d of 10 quick dots, clear of Palette"):format(up))
	r:Verdict(ring.dot == quick[10] and ring.gold:IsVisible(), "white (Elune) ringed in the quick row")
	quick[4]:Click()
	r:Verdict(ns.ColorPalette.Near(quick[4].color, ns.db.bubblesBackR, ns.db.bubblesBackG, ns.db.bubblesBackB)
		and ring.dot == quick[4], "a click on a quick dot sets it and moves the ring")
	local was = holder:GetHeight()
	holder.more:Click()
	r:Sleep(0.5)
	local box = holder.box
	if not r:Verdict(box and box:IsVisible(), "Palette opens the box") then return end
	r:Verdict(holder:GetHeight() >= was + box:GetHeight() and box:GetRight() <= holder:GetRight() + 0.5,
		("the row grew to hold it (%.0f to %.0f, the box %.0f)"):format(was, holder:GetHeight(), box:GetHeight()))
	CheckBox(r, box, function() return ns.db.bubblesBackR, ns.db.bubblesBackG, ns.db.bubblesBackB end)
	r:Verdict(ring.dot == quick[1], "picked in the box, ringed in the quick row too")
	box.cells[ns.ColorPalette.byName.Tanaris]:Click()
	r:Verdict(ring.dot == nil and not ring.gold:IsShown(), "a color the quick row hasn't: no ring there")
	quick[1]:Click()
	-- (The shot shows it whole: every scroller round it, the panel's own and the
	-- page's, moved to it. qada1 stopped at the first, and the shot missed it.)
	local outer
	local scroll = holder:GetParent()
	while scroll and scroll ~= UIParent do
		if scroll:IsObjectType("ScrollFrame") then
			outer = scroll
			local below = scroll:GetBottom() - box:GetBottom() + 12
			r:Log(("scroller %.0f to %.0f, at %.0f of %.0f: the box ends %.0f under it"):format(scroll:GetTop(), scroll:GetBottom(),
				scroll:GetVerticalScroll(), scroll:GetVerticalScrollRange(), below - 12))
			if below > 0 and scroll:GetVerticalScrollRange() > 0 then
				scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange(), scroll:GetVerticalScroll() + below))
				r:Sleep(0.3)
			end
		end
		scroll = scroll:GetParent()
	end
	r:Verdict(outer and box:GetTop() <= outer:GetTop() + 1 and box:GetBottom() >= outer:GetBottom() - 1,
		("the whole box in sight (%.0f to %.0f, the page %.0f to %.0f)"):format(box:GetTop(), box:GetBottom(),
			outer and outer:GetTop() or 0, outer and outer:GetBottom() or 0))
	r:Shot("Bubble Style, Palette open")
	holder.more:Click()
	r:Sleep(0.3)
	r:Verdict(not box:IsShown() and math.abs(holder:GetHeight() - was) < 1, "Palette closes it, the row its size again")
	if outer then
		r:Verdict(outer:GetVerticalScroll() <= outer:GetVerticalScrollRange() + 1, ("the page isn't left past its end (%.0f of %.0f)"):format(
			outer:GetVerticalScroll(), outer:GetVerticalScrollRange()))
	end
end }

ns.TestKit.Define({
	name = "gradtest",
	key = "gradientTest",
	title = "Gradient test",
	about = "the bar gradients, By health and the pop-up palette, a step each (numbers: just those)",
	needs = "Out of a fight, a way to take damage (a fall, a dummy); a group for step 5",
	gamepad = false,
	settings = KEYS,
	files = { "Style/UnitStyle.lua", "Style/RaidStyle.lua", "Style/PersonalStyle.lua", "Style/TooltipStyle.lua",
		"Style/ColorPalette.lua" },
	context = function()
		return ("color curves %s"):format(tostring(ns.CanColorByHealth))
	end,
	putBack = function()
		watcher:UnregisterAllEvents()
		if ns.ColorPalette then ns.ColorPalette.Close() end
		Refresh()
		return "the palette closed, the styles refreshed"
	end,
	steps = steps,
})
