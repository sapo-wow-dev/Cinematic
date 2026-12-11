-- Dev copy only (CinematicDev.toc; .pkgmeta leaves it out): /cine debug
-- screenfx plays the game's own full-screen effects (ScreenEffectsData.lua,
-- every one in the game's data) over the screen, animated, one at a time, to
-- pick looks for Vitals Vision and the like. Drawn by ScreenEffects.lua's
-- drawer (how, and the measured units, there); speed and tile multiply its
-- own, to adjust by eye.
--
-- A kit test (Dev/TestKit.lua), into CinematicDB.screenfxTestLog. Steps:
--   1 browse  one effect at a time: Next / Back buttons (or Space /
--             Backspace, not in a fight), Done when you've seen enough;
--             each effect shown is logged
--   2 shots   a screenshot of each, SHOT_WAIT s apart, hands off (the
--             game's "Screen captured" hidden so it isn't in the next one)
-- /cine debug screenfx 1 browses only, /cine debug screenfx 2 shoots only.
-- Words (key=value, since a plain number is a step number to the kit):
--   at=N (list number), id=N (effect id), find=word, speed=N, tile=N,
--   from=N (shots from list number N), ids=N,N (shots of only those ids),
--   try=1 (draw them off retail too, to see whether the client has the files).
--   color=rrggbb (one color in place of the effect's own, every piece).
-- The effects hidden again at the end (the kit's putBack).

local _, ns = ...

-- Hand fixes by effect id, from reviewing the shots: skip (broken or empty),
-- tile / speed (multiplies the knobs), alpha (the scrolling layers), tint
-- (the colour wash), noMask (the shape layer hides everything), swap (use
-- layer 2 as the shape). Not made by the generator: kept across rebuilds.
local FIXES = {
	[133] = { skip = "its overlay is lettering" },
	[263] = { skip = "a plain rectangle (a UI mask)" },
	[264] = { skip = "a plain rectangle (a UI mask)" },
	-- (Second shots review: these flooded the whole screen in their colour.)
	[181] = { alpha = 0.25, tint = 0.05 },
	[212] = { alpha = 0.25, tint = 0.05 },
}
ns.SCREEN_EFFECT_FIXES = FIXES

local scout, effect
local at = 0
local speed, tile = 1, 1
local color -- (color=rrggbb: { r, g, b } in place of the effect's own; nil = its own)
local shooting = false
local SHOT_WAIT = 2.5 -- (seconds on each before its screenshot: past the fade-in, moving)
local Move -- (below: Space / Backspace call it)

-- (ns.SetOnUpdate where the protected one is loaded, else a plain OnUpdate.)
local function SetOnUpdate(frame, fn)
	if ns.SetOnUpdate then ns.SetOnUpdate(frame, fn) else frame:SetScript("OnUpdate", fn) end
end

local function Create()
	scout = CreateFrame("Frame", nil, UIParent)
	scout:SetAllPoints(UIParent)
	scout:SetFrameStrata("BACKGROUND")
	scout:SetFrameLevel(1)
	scout:EnableMouse(false)
	-- (Stays up when the UI fades or hides: the first shots run, 2026-11-04,
	-- faded out with the UI and caught nothing.)
	ns.AddOverlay(scout)
	effect = ns.NewScreenEffect(scout)
	-- (The text on its own frame, over everything, not cut by the mask.)
	local box = CreateFrame("Frame", nil, scout)
	box:SetFrameStrata("FULLSCREEN_DIALOG")
	box:SetPoint("TOPLEFT")
	box:SetPoint("TOPRIGHT")
	box:SetHeight(92)
	local back = box:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0, 0, 0, 0.7)
	scout.lines = {}
	for i, font in ipairs({ "GameFontNormalLarge", "GameFontHighlight", "GameFontHighlight", "GameFontHighlightSmall" }) do
		local line = box:CreateFontString(nil, "OVERLAY", font)
		line:SetPoint("TOP", 0, -8 - (i - 1) * 20)
		line:SetWidth(1400)
		line:SetWordWrap(false)
		scout.lines[i] = line
	end
	SetOnUpdate(scout, function(self, elapsed)
		local fx = self.fx
		if not fx then return end
		self.time = self.time + elapsed
		effect:Place(self:GetSize())
		effect:Step(elapsed)
		-- (Fades in over the effect's own fade-in time.)
		local fadeIn = math.max((fx.fade[1] or 0) / 1000, 0.05)
		effect:SetAlpha(math.min(self.time / fadeIn, 1))
	end)
	scout:EnableKeyboard(true)
	scout:SetPropagateKeyboardInput(true)
	scout:SetScript("OnKeyDown", function(self, key)
		if InCombatLockdown() or shooting then return end
		local step = (key == "SPACE" and 1) or (key == "BACKSPACE" and -1) or nil
		self:SetPropagateKeyboardInput(not step)
		if step and Move then Move(step) end
	end)
	scout:Hide()
end

-- One effect on screen; returns a line for the log.
local function Show(index)
	local list = ns.SCREEN_EFFECTS
	at = (index - 1) % #list + 1
	local fx = list[at]
	local fix = FIXES[fx.id] or {}
	scout.fx, scout.time = fx, 0
	effect:Place(scout:GetSize())
	local _, skip, missing = effect:Set(fx, { tile = tile * (fix.tile or 1), speed = speed * (fix.speed or 1),
		alpha = fix.alpha, tint = fix.tint, noMask = fix.noMask, swap = fix.swap, skip = fix.skip, color = color })
	effect:SetAlpha(0)
	local mul = fx.multiply
	local files = {}
	for i, layer in ipairs(fx.layers) do
		files[#files + 1] = ("%d: %d (x%s y%s, scroll %s %s)"):format(i, layer[1], layer[2], layer[3], layer[4], layer[5])
	end
	local fixed = {}
	for key, value in pairs(fix) do fixed[#fixed + 1] = key .. "=" .. tostring(value) end
	if skip and not fix.skip then fixed[#fixed + 1] = "skip=" .. skip end
	table.sort(fixed)
	missing = missing or {}
	scout.lines[1]:SetText(("%d of %d   |   effect %d   |   %s"):format(at, #list, fx.id, fx.name))
	scout.lines[2]:SetText(("overlay %s   |   layers %s"):format(fx.overlay ~= 0 and fx.overlay or "none",
		#files > 0 and table.concat(files, "   ") or "none"))
	scout.lines[3]:SetText(("multiply %s %s %s x%s   |   add %s %s %s x%s   |   mask offset %s, size %s   |   saturation %s, blur %s")
		:format(mul[1], mul[2], mul[3], mul[4] or 1, fx.add[1], fx.add[2], fx.add[3], fx.add[4], fx.mask[1], fx.mask[2],
			fx.saturation, fx.blur))
	scout.lines[4]:SetText((#missing > 0 and ("|cffff6060not on this client: %s|r   |   "):format(table.concat(missing, ", "))
		or "") .. (#fixed > 0 and ("|cff60ff60fixed: %s|r   |   "):format(table.concat(fixed, " ")) or "")
		.. ("speed %s, tile %s, color %s   |   Space: next, Backspace: back"):format(speed, tile,
			color and ("%.2f %.2f %.2f"):format(color[1], color[2], color[3]) or "its own"))
	scout:Show()
	return ("%d of %d: effect %d %s%s%s"):format(at, #list, fx.id, tostring(fx.name),
		#fixed > 0 and (", fixed " .. table.concat(fixed, " ")) or "",
		#missing > 0 and (", not on this client: " .. table.concat(missing, ", ")) or "")
end

-- The words after the name: at=, id=, find=, speed=, tile=, from=.
local function Words(arg)
	local words = {}
	for key, value in (arg or ""):gmatch("(%a+)=(%S+)") do words[key:lower()] = value end
	return words
end

-- Where to start: the words' list number, effect id or name.
local function StartAt(words)
	local list = ns.SCREEN_EFFECTS
	if tonumber(words.speed) then speed = tonumber(words.speed) end
	if tonumber(words.tile) then tile = tonumber(words.tile) end
	color = nil
	local hex = words.color and words.color:match("^#?(%x%x%x%x%x%x)$")
	if hex then
		color = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
	end
	if tonumber(words.at) then return math.floor(tonumber(words.at)) end
	if tonumber(words.id) then
		for i, fx in ipairs(list) do
			if fx.id == tonumber(words.id) then return i end
		end
	end
	if words.find then
		for i, fx in ipairs(list) do
			if tostring(fx.name):lower():find(words.find:lower(), 1, true) then return i end
		end
	end
	return math.max(at, 1)
end

ns.TestKit.Define({
	name = "screenfx",
	key = "screenfxTest",
	title = "Screen effects",
	about = "the game's full-screen effects one at a time (1: browse, 2: a screenshot of each; at= id= find= speed= tile= from= ids= try= color=)",
	files = { "Atmosphere/ScreenEffects.lua", "Atmosphere/ScreenEffectsData.lua" },
	context = function()
		return ("screen effects in the data: %s"):format(ns.SCREEN_EFFECTS and #ns.SCREEN_EFFECTS or "none")
	end,
	putBack = function()
		Move = nil
		shooting = false
		ns.screenEffectTryClassic = nil
		if scout then scout:Hide() end
		if ActionStatus then ActionStatus:SetAlpha(1) end
		return "the effects hidden"
	end,
	steps = {
		{ key = "browse", title = "the effects one at a time", run = function(r)
			local list = ns.SCREEN_EFFECTS
			if not list then return r:Fail("no screen effects data here (ScreenEffectsData.lua)") end
			if not scout then Create() end
			local words = Words(r.arg)
			if words.try == "1" and not ns.isRetail then
				ns.screenEffectTryClassic = true
				r:Log("try=1: drawn off retail anyway; bright green or nothing = this client hasn't the file")
			end
			r:Log(Show(StartAt(words)))
			local seen = 1
			Move = function(step)
				seen = seen + 1
				r:Log(Show(at + step < 1 and #list or at + step))
			end
			r:WaitFor("Look through the effects: Next / Back (or Space / Backspace), Done when you've seen enough.",
				{ buttons = { { label = "Back", fn = function() Move(-1) end },
					{ label = "Next", fn = function() Move(1) end }, "Done" } })
			Move = nil
			r:Pass(("%d effect(s) shown, the last %d of %d"):format(seen, at, #list))
		end },
		{ key = "shots", title = "a screenshot of each", run = function(r)
			local list = ns.SCREEN_EFFECTS
			if not list then return r:Fail("no screen effects data here (ScreenEffectsData.lua)") end
			if not scout then Create() end
			local words = Words(r.arg)
			local from = math.max(math.floor(tonumber(words.from) or 1), 1)
			StartAt(words) -- (speed and tile)
			-- (try=1: draw them off retail too, where the drawer won't: a missing
			-- file can't be told apart there, it draws bright green in the shot.)
			if words.try == "1" and not ns.isRetail then
				ns.screenEffectTryClassic = true
				r:Log("try=1: drawn off retail anyway; in the shots, bright green or nothing = this client hasn't the file")
			end
			-- (ids=1,2,3: only those effects, by id, in that order.)
			local order = {}
			if words.ids then
				for id in words.ids:gmatch("%d+") do
					for i, fx in ipairs(list) do
						if fx.id == tonumber(id) then order[#order + 1] = i break end
					end
				end
				if #order == 0 then return r:Fail("none of ids=" .. words.ids .. " is in the data") end
			else
				for i = from, #list do order[#order + 1] = i end
			end
			local total = #order * SHOT_WAIT
			r:Prompt(("A screenshot of %d effect(s): hands off, %d:%02d in all."):format(#order,
				math.floor(total / 60), total % 60), nil, total, nil, true)
			shooting = true
			if ActionStatus then ActionStatus:SetAlpha(0) end
			local shots = 0
			for _, i in ipairs(order) do
				local line = Show(i)
				r:Sleep(SHOT_WAIT)
				-- (The screenshot is taken at the end of the frame it's asked in, so
				-- the next effect is shown a frame later: asked and moved on in one
				-- go, every shot caught the next effect at the start of its fade-in,
				-- all but invisible, 2026-11-04.)
				local ok = pcall(Screenshot)
				shots = shots + (ok and 1 or 0)
				r:Log(("screenshot %s: WoWScrnShot_%s"):format(line, date("%m%d%y_%H%M%S")))
				r:Sleep(0.1)
			end
			shooting = false
			if ActionStatus then ActionStatus:SetAlpha(1) end
			r:Verdict(shots == #order, ("%d of %d screenshot(s) taken (Screenshots folder)"):format(shots, #order))
		end },
	},
})
