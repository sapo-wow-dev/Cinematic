-- /cine debug padreach: can the gamepad's cursor reach everything on our settings
-- pages? (Forever's gamepad UI on; the user, 2026-12-18: "navigating our menu is a
-- bit rough".) The game's SmartNavigation moves the cursor between the buttons it
-- found in the Settings window, by position (nearest in the pushed direction, within
-- 45 degrees), and reads the buttons by rule (Utility.lua SmartNavigation_CanFocusFrame:
-- a Button or EditBox, or a frame with OnMouseDown / OnMouseUp, or one marked
-- focusable; and not marked ignored). Nothing on our pages was ever checked against
-- that rule. Steps:
--   1 static   hands off: every page's frames, made or not shown: each control that
--              acts (a click, a drag, a value, a typed text) read against the game's
--              own focus rule. Listed per page with its kind, script, label and path.
--              Nothing is clicked or moved.
--   2 sliders  hands off: the - and + on the slider pages, clear of the page.
--   3 stale    hands off (no walking by the user): pages shown by our open call, some
--              a second time. Each page shown is read after a second: the controls the game's cursor has found
--              (against the controls on screen that act), the ones it never listed
--              (a list that was not looked at again after the page changed), the ones
--              out of its view (a scroll frame's below-the-fold), and the cursor's own
--              map (the nearest button up / down / left / right of each, as the game
--              picks it): dead ends and buttons no path from the cursor's first spot
--              reaches. A shot per page: red on controls the cursor can't reach or
--              never listed, orange on dead ends and unreached ones.
-- Reads only: no press is made for you (the game's Navigate is secure; ours would be
-- blocked), no setting changed. Into CinematicDB.padReachTestLog. Dev copy only.
local _, ns = ...

-- (The scripts that make a frame do something when clicked or changed.)
local ACT = { "OnClick", "OnMouseDown", "OnMouseUp", "OnValueChanged", "OnTextChanged", "OnEnterPressed", "OnDragStart" }
local MAX_LIST = 14 -- (lines per page; the counts are whole)
local MAX_MARKS = 80
local BUFFER = math.rad(45) -- (SmartNavigation.lua DEFAULT_DIRECTION_BUFFER; no grid, no diagonals)
local DIRS = { { 0, 1, "up" }, { 0, -1, "down" }, { 1, 0, "right" }, { -1, 0, "left" } }

local function PadUI()
	return _G.InputUtil and _G.InputUtil.IsGamepadUIEnabled and _G.InputUtil.IsGamepadUIEnabled() == true or false
end
local function Nav() return _G.SmartNavigation end

-- What a frame does for a click or a change, or nil (a frame the mouse passes through, or one that only shows a tooltip).
local function Acts(frame)
	if not (frame.IsMouseEnabled and frame:IsMouseEnabled()) then return nil end
	if frame:IsObjectType("Slider") then return "Slider" end
	if frame:IsObjectType("EditBox") then return "EditBox" end
	if frame:IsObjectType("Button") then return "Button" end
	for _, script in ipairs(ACT) do
		if frame:HasScript(script) and frame:GetScript(script) then return script end
	end
	return nil
end

-- The game's rule for one frame: true, or false and why.
local function Focusable(frame)
	local okI, ignored = pcall(_G.SmartNavigation_IsFrameIgnored, frame)
	if okI and ignored then return false, "marked ignored" end
	local okF, can = pcall(_G.SmartNavigation_CanFocusFrame, frame)
	if not okF then return false, "rule errored: " .. tostring(can) end
	if not can then return false, "not a button, no OnMouseDown / OnMouseUp, not marked" end
	return true
end

local function DebugName(frame)
	local ok, name = pcall(frame.GetDebugName or frame.GetName, frame)
	name = ok and tostring(name) or "?"
	if #name > 70 then name = "..." .. name:sub(-67) end
	return name
end

-- The words next to a control: its own text, else the nearest line of text above it in its parents.
local function Words(frame)
	-- (Our own slider: its setting's label, not the template's "Low".)
	if type(frame.searchLabel) == "string" and frame.searchLabel ~= "" then return frame.searchLabel:sub(1, 40) end
	local function Text(f)
		if f.GetText then
			local ok, t = pcall(f.GetText, f)
			if ok and type(t) == "string" and t ~= "" then return t end
		end
		for _, key in ipairs({ "label", "Label", "text", "Text", "title" }) do
			local v = f[key]
			if type(v) == "table" and v.GetText then
				local ok, t = pcall(v.GetText, v)
				if ok and type(t) == "string" and t ~= "" then return t end
			end
		end
	end
	local up, depth = frame, 0
	while up and depth < 4 do
		local t = Text(up)
		if t then return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):sub(1, 40)) end
		for _, region in ipairs({ up:GetRegions() }) do
			if region:IsObjectType("FontString") then
				local ok, t2 = pcall(region.GetText, region)
				if ok and type(t2) == "string" and t2 ~= "" then return (t2:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):sub(1, 40)) end
			end
		end
		up = up:GetParent()
		depth = depth + 1
	end
	return "?"
end

-- Every frame under a canvas, depth first, hidden ones too.
local function Walk(root, fn)
	local stack, n = { root }, 0
	while #stack > 0 do
		local frame = table.remove(stack)
		n = n + 1
		fn(frame)
		for _, child in ipairs({ frame:GetChildren() }) do stack[#stack + 1] = child end
	end
	return n
end

local function PageName(canvas)
	for _, page in ipairs(ns.SettingsPages and ns.SettingsPages() or {}) do
		if page.canvas == canvas then return tostring(page.name or page.key) end
	end
	return DebugName(canvas)
end

-- Red / orange boxes over controls, for the shot (one pool, hidden after).
local marks, used = {}, 0
local function Mark(frame, red, green, blue)
	if used >= MAX_MARKS then return end
	used = used + 1
	local m = marks[used]
	if not m then
		m = CreateFrame("Frame", nil, UIParent)
		m:SetFrameStrata("TOOLTIP")
		m.tex = m:CreateTexture(nil, "OVERLAY")
		m.tex:SetAllPoints()
		marks[used] = m
	end
	m:ClearAllPoints()
	m:SetAllPoints(frame)
	m.tex:SetColorTexture(red, green, blue, 0.45)
	m:Show()
end
local function ClearMarks()
	for i = 1, used do marks[i]:Hide() end
	used = 0
end

-- What the pages said across the steps (reset by step 1).
local totals = { pages = 0, bad = 0, byKind = {} }

-- The visible page canvases now, as one text (changes when the page or its tab does).
local function Signature()
	local out = {}
	for _, page in ipairs(ns.SettingsPages and ns.SettingsPages() or {}) do
		local c = page.canvas
		if c and c:IsVisible() then out[#out + 1] = tostring(page.key or page.name) end
	end
	return table.concat(out, "|")
end

-- Is the page asked for the one on screen? (Letters and digits only, either way round; run qb016: the open went back to
-- the Cinematic Overview for "Buffs/Debuffs" and the step counted it, as the page on screen was a new one.)
local function Plain(text) return (tostring(text or ""):lower():gsub("[^%w]", "")) end
local function Shows(asked)
	local want = Plain(asked)
	if want == "" then return false end
	for _, page in ipairs(ns.SettingsPages and ns.SettingsPages() or {}) do
		local c = page.canvas
		if c and c:IsVisible() then
			local name, key = Plain(page.name), Plain(page.key)
			if name == want or key == want or (name ~= "" and name:find(want, 1, true)) then return true end
		end
	end
	return false
end

local function VisibleCanvases()
	local set = {}
	for _, page in ipairs(ns.SettingsPages and ns.SettingsPages() or {}) do
		local c = page.canvas
		if c and c:IsVisible() then set[c] = true end
	end
	return set
end

local function InSet(frame, set)
	while frame do
		if set[frame] then return true end
		frame = frame:GetParent()
	end
	return false
end

-- How many buttons the cursor lists in the Settings window now (the main group, its scroll frames, its subgroups).
local function ListedCount()
	local n = 0
	for _, each in ipairs(Nav() and Nav().activePanels or {}) do
		if each.frame == _G.SettingsPanel then
			local groups = each.buttonGroups or {}
			local main = groups.mainGroup or {}
			n = #(main.buttons or {})
			for _, scroll in ipairs(main.scrollFrames or {}) do n = n + #(scroll.buttons or {}) end
			for _, group in pairs(groups.subGroups or {}) do n = n + #(group.buttons or {}) end
		end
	end
	return n
end

-- Our - and + on the sliders (Skin.lua ns.PadSliderSteps): clear of everything else on the page, bar their own
-- slider (they sit on its two ends). Logs and gives a verdict per page; returns the sliders with them.
local function CheckSteps(r, sig, ours)
	local stepSliders = {}
	for canvas in pairs(ours) do
		Walk(canvas, function(frame)
			if frame.padSteps and frame:IsVisible() then stepSliders[#stepSliders + 1] = frame end
		end)
	end
	local root = next(ours)
	local covered = 0
	for _, s in ipairs(stepSliders) do
		local own = DebugName(s)
		for _, button in ipairs({ s.padSteps.plus, s.padSteps.minus }) do
			local hits = {}
			for _, hit in ipairs(root and r:Overlaps(button, root, nil) or {}) do
				-- (Its own slider, and a row cut by the page's view (scrolled half out: the slider is past that edge too, run q0218), are no cover.)
				if not hit:find(own, 1, true) and not hit:find("^past the edge") then hits[#hits + 1] = hit end
			end
			if #hits > 0 then
				covered = covered + 1
				if covered <= MAX_LIST then
					r:Log(("  STEP BUTTON %q of %q covers: %s"):format(button:GetText() or "?", Words(s), table.concat(hits, "; ")))
				end
				Mark(button, 1, 0.1, 0.1)
			end
		end
	end
	r:Log(("PADREACH page %s: %d sliders here have a - and a +; %d of their buttons cover something"):format(sig, #stepSliders, covered))
	if #stepSliders > 0 then
		r:Verdict(covered == 0, ("page %s: the - and + buttons cover nothing else on the page"):format(sig))
	end
	return stepSliders
end

-- Step 2's read of the page on screen.
local function Analyze(r, sig, again)
	local nav, panel = Nav(), _G.SettingsPanel
	local info
	for _, each in ipairs(nav and nav.activePanels or {}) do
		if each.frame == panel then info = each end
	end
	if not info then
		r:Verdict(false, ("page %s: SettingsPanel is not one of SmartNavigation's panels (%d panels)"):format(
			sig, nav and nav.activePanels and #nav.activePanels or 0))
		return
	end
	local groups = info.buttonGroups or {}
	local main = groups.mainGroup or {}
	local active = nav:GetActiveGroup(info) or main
	local subs = 0
	for _ in pairs(groups.subGroups or {}) do subs = subs + 1 end
	r:Log(("PADREACH page %s: main group %d buttons + %d scroll frames, %d focus subgroups, active group is the %s, grid %s, wrapping %s, focused key %s"):format(
		sig, #(main.buttons or {}), #(main.scrollFrames or {}), subs, active == main and "main one" or "a focused one",
		tostring(info.useGrid), tostring(info.isWrapping), tostring(info.focusedKey)))
	for i, scroll in ipairs(main.scrollFrames or {}) do
		local sf = scroll.scrollFrame
		r:Log(("  scroll frame %d: %s, %s, %d buttons"):format(i, sf and sf:GetObjectType() or "?", sf and DebugName(sf) or "?",
			#(scroll.buttons or {})))
	end

	-- Everything the cursor has been given (any group), as a set.
	local listed = {}
	local function AddGroup(group)
		for _, b in ipairs(group.buttons or {}) do listed[b] = true end
		for _, scroll in ipairs(group.scrollFrames or {}) do
			for _, b in ipairs(scroll.buttons or {}) do listed[b] = true end
		end
	end
	AddGroup(main)
	for _, group in pairs(groups.subGroups or {}) do AddGroup(group) end

	-- Our controls on screen that act, against that list.
	local ours = VisibleCanvases()
	local acting, notListed, notFocusable, stale, excused = 0, {}, 0, 0, 0
	for canvas in pairs(ours) do
		Walk(canvas, function(frame)
			if frame:IsVisible() then
				local what = Acts(frame)
				if what then
					acting = acting + 1
					if not listed[frame] then
						local can, why = Focusable(frame)
						-- (A slider with our - and + is reached by them, a page's scroll bar by the right stick: no finding, run q5939.)
						if not can and (frame.padSteps or DebugName(frame):find("ScrollBar")) then
							excused = excused + 1
						else
							if can then stale = stale + 1 else notFocusable = notFocusable + 1 end
							notListed[#notListed + 1] = { frame = frame, what = what, can = can, why = why }
						end
					end
				end
			end
		end)
	end
	r:Log(("PADREACH page %s: %d controls on screen act; %d the cursor never listed: %d can be focused but the list is out of date (not looked at again after the page changed), %d can't be focused"):format(
		sig, acting, #notListed, stale, notFocusable))
	if excused > 0 then
		r:Log(("PADREACH page %s: %d more are reached another way (a slider by its - and +, a scroll bar by the right stick)"):format(sig, excused))
	end
	-- (Out of date: look once more after a moment, in case the game only refreshes the cursor's list later; both reads stay in the log.)
	if stale > 0 and not again then
		r:Log(("PADREACH page %s: %d of the cursor's list are out of date; reading it again in 2 s"):format(sig, stale))
		r:Sleep(2)
		-- (Still out of date after the wait? The game rescans a window only as a frame is made in it (its CreateFrame hook,
		-- SmartNavigation.lua:260), not as a made page or tab is shown; its own panels call RefreshButtonGroups. Tried here
		-- once, to see whether that mends the list: both reads stay in the log.)
		local nav = Nav()
		if nav and nav.RefreshButtonGroups and not InCombatLockdown() then
			local okR, errR = pcall(nav.RefreshButtonGroups, nav)
			r:Log(("PADREACH page %s: RefreshButtonGroups called: %s"):format(sig, okR and "ok" or tostring(errR)))
			r:Sleep(0.5)
		end
		return Analyze(r, sig, true)
	end
	ClearMarks()
	for i, entry in ipairs(notListed) do
		if i <= MAX_LIST then
			r:Log(("  NOT LISTED %s %q, %s: %s | %s"):format(entry.what, Words(entry.frame),
				entry.can and "focusable, list out of date" or "can't be focused", entry.why or "", DebugName(entry.frame)))
		end
		Mark(entry.frame, 1, 0.1, 0.1)
		totals.byKind[entry.what] = (totals.byKind[entry.what] or 0) + 1
	end
	totals.bad = totals.bad + #notListed

	-- Our - and + on the sliders (Skin.lua ns.PadSliderSteps): clear of everything else on the page, and one
	-- click each way moves the slider a step and back (the first slider with steps, once a run).
	local stepSliders = CheckSteps(r, sig, ours)
	if #stepSliders > 0 and not totals.stepClicked then
		for _, s in ipairs(stepSliders) do
			local key = rawget(s, "settingKey")
			local p = s.padSteps
			if type(key) == "string" and s:IsEnabled() and p and p.plus:IsVisible() then
				totals.stepClicked = true
				local low, high = s:GetMinMaxValues()
				local step = s:GetValueStep()
				local v0 = s:GetValue()
				local first, second, want = p.plus, p.minus, v0 + step
				if v0 + step > high then first, second, want = p.minus, p.plus, v0 - step end
				r:Set(key, ns.GetDB()[key]) -- (the undo, before the first click)
				first:Click()
				r:Sleep(0.2)
				local after1 = s:GetValue()
				second:Click()
				r:Sleep(0.2)
				local after2 = s:GetValue()
				r:Log(("PADREACH step click %q (%s): range %s to %s, step %s, was %s, then %s, then %s"):format(
					Words(s), key, tostring(low), tostring(high), tostring(step), tostring(v0), tostring(after1), tostring(after2)))
				r:Verdict(math.abs(after1 - want) < 1e-6 and math.abs(after2 - v0) < 1e-6,
					("a click on %s moved the slider one step (%s), the other put it back (%s)"):format(Words(s), tostring(after1), tostring(after2)))
				break
			end
		end
	end

	-- Our pages' own scroll frames: do they scroll, and does the cursor's group know them (the right stick scrolls
	-- only the one it knows)?
	for canvas in pairs(ours) do
		Walk(canvas, function(frame)
			if frame:IsObjectType("ScrollFrame") and frame:IsVisible() then
				local okR, range = pcall(frame.GetVerticalScrollRange, frame)
				local known = false
				for _, group in ipairs({ main, active }) do
					for _, scroll in ipairs(group.scrollFrames or {}) do
						if scroll.scrollFrame == frame then known = true end
					end
				end
				for _, group in pairs(groups.subGroups or {}) do
					for _, scroll in ipairs(group.scrollFrames or {}) do
						if scroll.scrollFrame == frame then known = true end
					end
				end
				r:Log(("PADREACH page %s: our scroll frame %s scrolls %s, known to the cursor's groups: %s"):format(
					sig, DebugName(frame), okR and tostring(range) or "?", tostring(known)))
			end
		end)
	end

	-- The cursor's own map: the buttons it can stand on now, and the nearest in each direction.
	local nodes, index = {}, {}
	local function AddNode(b, sf)
		if index[b] then return end
		local ok, valid, x, y = pcall(nav.IsButtonValid, nav, b, sf)
		if ok and valid and x and y then
			nodes[#nodes + 1] = { b = b, x = x, y = y }
			index[b] = #nodes
		end
	end
	for _, b in ipairs(active.buttons or {}) do AddNode(b, nil) end
	local outOfView = 0
	for _, scroll in ipairs(active.scrollFrames or {}) do
		for _, b in ipairs(scroll.buttons or {}) do
			AddNode(b, scroll.scrollFrame)
			if not index[b] and b:IsVisible() and InSet(b, ours) then outOfView = outOfView + 1 end
		end
	end
	local out = {} -- out[i] = { up = j, ... }
	for i, a in ipairs(nodes) do
		local edge = {}
		for _, d in ipairs(DIRS) do
			local bestJ, bestD
			for j, c in ipairs(nodes) do
				if j ~= i then
					local dx, dy = c.x - a.x, c.y - a.y
					local len = math.sqrt(dx * dx + dy * dy)
					if len > 0 then
						local cosine = (dx * d[1] + dy * d[2]) / len
						if cosine > 1 then cosine = 1 end
						if math.acos(cosine) <= BUFFER and (not bestD or len < bestD) then bestJ, bestD = j, len end
					end
				end
			end
			edge[d[3]] = bestJ
		end
		out[i] = edge
	end
	-- Where the cursor starts, then every spot a path of pushes reaches.
	local okS, startButton = pcall(nav.FindTopLeftButton, nav, info)
	local start = okS and startButton and index[startButton] or (#nodes > 0 and 1 or nil)
	local reached, queue = {}, {}
	if start then
		reached[start] = true
		queue[1] = start
		local head = 1
		while head <= #queue do
			local edge = out[queue[head]]
			head = head + 1
			for _, j in pairs(edge) do
				if not reached[j] then
					reached[j] = true
					queue[#queue + 1] = j
				end
			end
		end
	end
	local mine, dead, unreached = 0, {}, {}
	for i, node in ipairs(nodes) do
		if InSet(node.b, ours) then
			mine = mine + 1
			if not (out[i].up or out[i].down or out[i].left or out[i].right) then dead[#dead + 1] = node.b end
			if not reached[i] then unreached[#unreached + 1] = node.b end
		end
	end
	r:Log(("PADREACH page %s: the cursor can stand on %d buttons here (%d of this page), starts at %s; %d of this page's have no neighbor in any direction, %d no path from the start reaches, %d sit below or above the scroll view (right stick scrolls to them)"):format(
		sig, #nodes, mine, start and ("%s %q"):format(DebugName(nodes[start].b), Words(nodes[start].b)) or "nowhere",
		#dead, #unreached, outOfView))
	for i, b in ipairs(dead) do
		if i <= MAX_LIST then r:Log(("  DEAD END %s %q | %s"):format(b:GetObjectType(), Words(b), DebugName(b))) end
		Mark(b, 1, 0.55, 0)
	end
	for i, b in ipairs(unreached) do
		if i <= MAX_LIST then r:Log(("  UNREACHED %s %q | %s"):format(b:GetObjectType(), Words(b), DebugName(b))) end
		Mark(b, 1, 0.55, 0)
	end
	totals.bad = totals.bad + #dead + #unreached
	totals.pages = totals.pages + 1
	-- (qf7ec: with the cursor on the left list the active group is the main one and the page's controls are no
	-- nodes: dead ends and paths mean nothing then. Judged only inside a page; the list check holds either way.)
	if active == main and #notListed == 0 then
		r:Log(("page %s: the cursor is on the left list: its map isn't judged (open a control on the page, then it is)"):format(sig))
	else
		r:Verdict(#notListed == 0 and #dead == 0 and #unreached == 0 and start ~= nil,
			("page %s: every control on screen is listed, has a neighbor, and a path from the start reaches it (not listed %d, dead ends %d, unreached %d)"):format(
				sig, #notListed, #dead, #unreached))
	end
	r:Shot("page " .. sig .. " (red: not reachable or never listed, orange: dead end or unreached)", { behind = panel })
	ClearMarks()
end

ns.TestKit.Define({
	name = "padreach",
	key = "padReachTest",
	title = "Gamepad cursor on our settings pages",
	about = "every control on our pages against the gamepad cursor's focus rule, then the pages you open: listed, a neighbor each way, a path from the start (Forever)",
	needs = "WoW Forever, the gamepad UI on, your controller",
	gamepad = true,
	files = { "Options.lua", "Skin.lua", "Frames.lua" },
	context = function()
		return ("gamepad UI %s, SmartNavigation %s, focus rule %s, pages %d"):format(tostring(PadUI()), tostring(Nav() ~= nil),
			tostring(type(_G.SmartNavigation_CanFocusFrame) == "function"), ns.SettingsPages and #ns.SettingsPages() or 0)
	end,
	putBack = function()
		ClearMarks()
		return "marks hidden (Settings left open: close it with the controller)"
	end,
	steps = {
		{ key = "static", title = "every page: each control that acts against the game's focus rule", handsOff = true, run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			r:Require(type(_G.SmartNavigation_CanFocusFrame) == "function" and type(_G.SmartNavigation_IsFrameIgnored) == "function",
				"the game's focus rule is there")
			r:Require(not InCombatLockdown(), "out of combat")
			totals = { pages = 0, bad = 0, byKind = {} }
			ns.MakeLazyPages("padreach") -- (every page made, the lazy ones too: the rule reads frames, shown or not)
			r:Sleep(0.5)
			local seen, pages, frames, acting, bad, steps, bars = {}, 0, 0, 0, 0, 0, 0
			local kinds = {}
			for _, page in ipairs(ns.SettingsPages()) do
				local canvas = page.canvas
				if canvas and not seen[canvas] then
					seen[canvas] = true
					pages = pages + 1
					local pActing, pBad = 0, {}
					local pFrames = Walk(canvas, function(frame)
						local what = Acts(frame)
						if what then
							pActing = pActing + 1
							local can, why = Focusable(frame)
							-- (A slider with our - and + is reached by them; a page's scroll bar by the right stick: neither counts.)
							local dn = not can and DebugName(frame) or ""
							if not can and frame.padSteps then
								steps = steps + 1
							elseif not can and dn:find("ScrollBar") then
								bars = bars + 1
							elseif not can then
								pBad[#pBad + 1] = { frame = frame, what = what, why = why }
							end
						end
					end)
					frames, acting, bad = frames + pFrames, acting + pActing, bad + #pBad
					if #pBad > 0 then
						r:Log(("PADREACH static %s: %d frames, %d act, %d the cursor can't focus"):format(PageName(canvas), pFrames, pActing, #pBad))
						for i, entry in ipairs(pBad) do
							-- (By what it is: a page's scroll bar, one of our value sliders, or other.)
							local dn = DebugName(entry.frame)
							local kind = entry.what .. (dn:find("ScrollBar") and " (scroll bar)"
								or dn:find("CinematicOptionsSlider") and " (our value slider)" or " (other)")
							kinds[kind] = (kinds[kind] or 0) + 1
							if i <= MAX_LIST then
								local f = entry.frame
								local okO, orient = pcall(function() return f:GetOrientation() end)
								local parent = f:GetParent()
								r:Log(("  CAN'T FOCUS %s %q: %s | %s | %s, %.0fx%.0f, shown %s, parent %s %s"):format(entry.what,
									Words(f), entry.why, DebugName(f), okO and tostring(orient) or "-", f:GetWidth() or 0, f:GetHeight() or 0,
									tostring(f:IsVisible()), parent and parent:GetObjectType() or "none", parent and DebugName(parent) or ""))
							end
						end
					end
					r:Sleep(0.02) -- (a page a step of the frame: no one long freeze)
				end
			end
			local parts = {}
			for what, n in pairs(kinds) do parts[#parts + 1] = ("%s %d"):format(what, n) end
			table.sort(parts)
			r:Log(("PADREACH static total: %d pages, %d frames, %d act, %d the cursor can't focus (%s); %d sliders reached by our - and +, %d page scroll bars left to the right stick"):format(
				pages, frames, acting, bad, #parts > 0 and table.concat(parts, ", ") or "none", steps, bars))
			r:Verdict(pages > 0 and acting > 0, "the pages were read (a page count and controls that act)")
			r:Verdict(bad == 0, ("every control that acts can be focused by the cursor (%d can't)"):format(bad))
		end },
		-- (Hands off, no cursor needed: the - and + are layout, so each slider page is shown by our own open call and
		-- checked. Run q5939 and qe03e: left to the user's walk, no slider page was ever read, and the test passed.)
		{ key = "sliders", title = "the - and + on the slider pages: shown, clear of the page", handsOff = true, run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			r:Require(not InCombatLockdown(), "out of combat")
			local withSteps, checked = 0, 0
			for _, page in ipairs({ "Shoulder Cam", "Camera Settings", "Nameplates", "Letterbox", "Weather", "Audio", "Buffs & Debuffs", "Mouseover" }) do
				local ok, err = pcall(ns.OpenOptions, page)
				if not ok then r:Log(("PADREACH sliders %s: could not open: %s"):format(page, tostring(err))) end
				r:Sleep(1.2)
				local ours = VisibleCanvases()
				-- (The page asked for must be the one shown: under the gamepad UI our open call goes back to the Cinematic
				-- Overview for some pages, runs q0218 and qb016; those are logged with what is on screen, not counted.)
				if not Shows(page) then
					r:Log(("PADREACH sliders %s: not the page on screen (%s); not counted"):format(page, Signature()))
				elseif next(ours) then
					checked = checked + 1
					ClearMarks()
					local list = CheckSteps(r, page, ours)
					if #list > 0 then withSteps = withSteps + 1 end
					r:Shot("sliders page " .. page, { behind = _G.SettingsPanel })
				end
			end
			r:Log(("PADREACH sliders total: %d pages shown, %d with a - and a +"):format(checked, withSteps))
			r:Verdict(withSteps >= 1, ("at least one slider page was shown and checked (%d)"):format(withSteps))
		end },
		-- (Hands off. The user's walk is gone: it was the one step that needed them, and runs 2 and 4 passed having read no
		-- slider page. Pages are shown by our open call and read as the cursor sees them; a second visit is where the cursor's
		-- list went stale before (CineMode, Letterbox). A stale page is read again, with RefreshButtonGroups tried once.)
		{ key = "stale", title = "pages shown again, read as the cursor sees them", handsOff = true, run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			r:Require(Nav() ~= nil, "SmartNavigation is there")
			r:Require(not InCombatLockdown(), "out of combat")
			local read = 0
			for _, page in ipairs({ "Letterbox", "Weather", "Shoulder Cam", "Letterbox", "Weather" }) do
				pcall(ns.OpenOptions, page)
				r:Sleep(1.2)
				if Shows(page) then
					read = read + 1
					Analyze(r, Signature())
				else
					r:Log(("PADREACH stale %s: not the page on screen (%s); not read"):format(page, Signature()))
				end
			end
			-- (One call on the page on screen, whether or not it was stale: how many buttons the cursor lists before and after,
			-- and whether the call gives an error or a blocked line.)
			local nav = Nav()
			local sig = Signature()
			if nav and nav.RefreshButtonGroups and sig ~= "" and not InCombatLockdown() then
				local before = ListedCount()
				local started = debugprofilestop()
				local okR, errR = pcall(nav.RefreshButtonGroups, nav)
				local took = debugprofilestop() - started
				r:Sleep(0.5)
				r:Log(("PADREACH stale %s: RefreshButtonGroups called once: %s in %.1f ms; the cursor lists %d buttons before, %d after"):format(
					sig, okR and "ok" or tostring(errR), took, before, ListedCount()))
			else
				r:Log(("PADREACH stale: no RefreshButtonGroups to call (page %q)"):format(sig))
			end
			r:Verdict(read > 0, ("pages read: %d"):format(read))
			r:Log(("PADREACH stale total: %d pages read, %d findings"):format(read, totals.bad))
		end },
		-- (Tabs of the Cinematic page shown again, hands off. The pages above bounce back to the Overview (the game's cursor
		-- picks the old line again: Tools/tests/style-links-gamepad.md), so no page gets a second visit there; a tab of the
		-- page already open does not change the left list, so it can't bounce. Keybinds, Profiles, Keybinds, Profiles: each
		-- later show is a second visit. Per show: the asks that became calls, and what the cursor lists and misses.)
		{ key = "tabs", title = "a tab shown again: the cursor's list looked at", handsOff = true, run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			r:Require(Nav() ~= nil, "SmartNavigation is there")
			r:Require(not InCombatLockdown(), "out of combat")
			r:Require(type(ns.ShowKeybindsTab) == "function" and type(ns.ShowProfilesTab) == "function", "the tab show calls are there")
			-- (Run q881f: the tab show calls alone left the window shut, nothing on screen to read. ns.OpenOptions opens it at the
			-- Cinematic page and shows the tab; from the Cinematic page already open no other line is picked, so no bounce.)
			local seen, secondCalls, secondShows = {}, 0, 0
			for _, name in ipairs({ "Keybinds", "Profiles", "Keybinds", "Profiles" }) do
				local calls, bad, before = ns.padRescans or 0, totals.bad, ListedCount()
				pcall(ns.OpenOptions, name)
				r:Sleep(1.5)
				if Signature() == "" then r:Log("PADREACH tabs " .. name .. ": no page on screen after the open") end
				local made, after = (ns.padRescans or 0) - calls, ListedCount()
				local again = seen[name] == true
				seen[name] = true
				r:Log(("PADREACH tabs %s (%s): page on screen %s; %d call(s) to the game's rescan; the cursor lists %d buttons before, %d after"):format(
					name, again and "second visit" or "first visit", Signature(), made, before, after))
				Analyze(r, Signature())
				r:Log(("PADREACH tabs %s (%s): %d findings"):format(name, again and "second visit" or "first visit", totals.bad - bad))
				if again then
					secondShows = secondShows + 1
					if made >= 1 then secondCalls = secondCalls + 1 end
				end
			end
			r:Verdict(secondShows == 2, ("both tabs were shown a second time (%d)"):format(secondShows))
			r:Verdict(secondCalls == secondShows, ("each tab shown again asked the game's rescan (%d of %d)"):format(secondCalls, secondShows))
		end },
		-- (The fix, Skin.lua ns.PadRescan: a page shown again asks the game's cursor to look at the window once. The page on
		-- screen has its own show script run as the game runs it, five times in a row; the cursor's list is counted before and
		-- after, and the asks that became calls counted: one, not five. Hands off.)
		{ key = "rescan", title = "a page shown again: the cursor's list looked at once", handsOff = true, run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			r:Require(Nav() ~= nil, "SmartNavigation is there")
			r:Require(not InCombatLockdown(), "out of combat")
			r:Require(type(ns.PadRescan) == "function", "ns.PadRescan is there")
			local shownPage
			for _, page in ipairs(ns.SettingsPages and ns.SettingsPages() or {}) do
				if page.canvas and page.canvas:IsVisible() and page.canvas:GetScript("OnShow") then shownPage = page end
			end
			r:Require(shownPage ~= nil, "a page with a show script is on screen")
			local sig = Signature()
			local before, calls = ListedCount(), ns.padRescans or 0
			local script = shownPage.canvas:GetScript("OnShow")
			for _ = 1, 5 do pcall(script, shownPage.canvas) end
			r:Sleep(0.6)
			local after, made = ListedCount(), (ns.padRescans or 0) - calls
			r:Log(("PADREACH rescan %s: 5 shows, %d call(s) made; the cursor lists %d buttons before, %d after"):format(sig, made, before, after))
			r:Verdict(made == 1, ("five shows in a row make one call to the game's rescan (%d)"):format(made))
			r:Verdict(after >= before, ("the cursor's list did not shrink (%d to %d)"):format(before, after))
			Analyze(r, sig)
		end },
	},
})
