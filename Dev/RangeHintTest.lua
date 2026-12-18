-- /cine debug rangehint: Range Hint (Visions/RangeHint.lua), a mark under your
-- character while your target is out of your spell's range. One real action:
-- pull a mob (target it and start a fight). The test first opens the Range
-- Hint icon's two tabs (Show, Settings: shown, nothing over them, a shot
-- each); then Edit Mode, hands off (the sample mark, a drag saved and the
-- mark moved, right-click back); then, in the fight, reads the game's own range answer for the spell
-- it picked (plain or secret, in a fight: untested on Forever before this),
-- makes the mark show and hide with a stand-in answer, and shoots it.
local ADDON_NAME, ns = ...
if not ns.TestKit then return end

local function Plain(value) return not (issecretvalue and issecretvalue(value)) end

-- Waits for a live enemy out of range, logging Range Hint's answer each time
-- it changes while it waits (q861f 2026-12-05: clickclear and clickbeams sat
-- on this prompt with the player's target 40+ yards out, nothing logged why).
local function WaitOut(r, text)
	local last
	local function Out()
		local st = ns.RangeHint and ns.RangeHint.State and ns.RangeHint.State() or {}
		local whyNot = ns.RangeTargetWhyNot()
		local line = ("waiting: target %s, gate %s, out %s, why %s, spell %s, reaches %s, stand-in %s, watching %s, here %s"):format(
			tostring(UnitExists("target")), tostring(whyNot or "ok"), tostring(st.out), tostring(st.why), tostring(st.spell),
			tostring(st.reaches), tostring(st.fake), tostring(st.watching), tostring(ns.RangeVisionHere and ns.RangeVisionHere()))
		if line ~= last then last = line; r:Log(line) end
		return UnitExists("target") and not whyNot and st.out
	end
	r:WaitFor(text, { handsOff = Out() and true or nil, check = function() return Out() and "out of range" end })
end

local function Page(r, page, label, controls)
	local ok, err = pcall(ns.OpenOptions, page)
	r:Sleep(1)
	r:Verdict(ok, label .. " opened" .. (ok and "" or (": " .. tostring(err))))
	local panel = _G.SettingsPanel or UIParent
	for name, control in pairs(controls or {}) do
		if control and control:IsVisible() then
			local hits = r:Overlaps(control, panel)
			r:Verdict(#hits == 0, ("%s shown, nothing over it%s"):format(name,
				#hits > 0 and (": " .. table.concat(hits, ", ")) or ""))
		else
			r:Verdict(false, name .. " shown")
		end
	end
	r:Shot(label, { behind = panel })
end

local function State(r, label)
	local st = ns.RangeHint and ns.RangeHint.State() or {}
	r:Fields(label, {
		out = function() return st.out end, why = function() return st.why end,
		spell = function() return st.spell end, name = function() return st.name end,
		alpha = function() return st.alpha end, watching = function() return st.watching end,
		visible = function() return _G.CinematicRangeHint and _G.CinematicRangeHint:IsVisible() end,
		inCombat = function() return InCombatLockdown() end,
	})
	return st
end

-- Range Vision's rows since 2026-12-11 (Tools/range-vision-alerts-plan.md): a
-- row per place, each its own spell, When and Show in row. A step starts them
-- as a new player has them, each shown always and while out of range, so the
-- player's own rows (a When of "in", a row left on Melee) don't steer it.
-- spell: each row's spell too (nil: left as the player has it).
-- keep: each row's Show for at least (2026-12-12), 0 unless a step is about a
-- look's time: gone as you cross.
local function RowsAsNew(r, spell, keep)
	for _, place in ipairs(ns.RANGE_PLACES or {}) do
		r:Set("rangePlaceAlways" .. place, true)
		r:Set("rangePlaceWhen" .. place, place == "Click" and "any" or "out")
		if ns.RANGE_KEEP_KEY and ns.RANGE_KEEP_KEY[place] then r:Set(ns.RANGE_KEEP_KEY[place], keep or 0) end
		if spell ~= nil then r:Set(ns.RangeHintSpellKey(place), spell) end
	end
	if ns.RangeHintRefresh then ns.RangeHintRefresh() end
end

-- Each place's row in the Show in table: here now? (Under you's by default.)
local function RowSays(place)
	local ok, here = pcall(ns.RowOnNow, ns.RANGE_PLACE_ROW[place or "You"], nil, true)
	return ok and here and true or false
end

-- The settings page scrolled so frame sits near the view's top (the rows
-- step: Under you's last look buttons sit below the window's bottom, q3dab).
-- nil: back to the page's top, the last page scrolled.
local lastScroll
local function ScrollTo(frame)
	if not frame then
		if lastScroll then lastScroll:SetVerticalScroll(0) end
		return
	end
	local scroll = frame:GetParent()
	while scroll and not scroll.SetVerticalScroll do scroll = scroll:GetParent() end
	if not scroll then return end
	lastScroll = scroll
	-- (Only down as far as needed: the frame's bottom just inside the view.)
	local now = scroll:GetVerticalScroll() or 0
	local viewBottom = scroll:GetBottom()
	local frameBottom = frame:GetBottom()
	local viewTop, frameTop = scroll:GetTop(), frame:GetTop()
	local range = scroll:GetVerticalScrollRange() or 0
	if viewBottom and frameBottom and frameBottom < viewBottom + 30 then
		scroll:SetVerticalScroll(math.max(0, math.min(range, now + (viewBottom + 30 - frameBottom))))
	elseif viewTop and frameTop and frameTop > viewTop - 8 then -- (scrolled past it: the picker's top above the view)
		scroll:SetVerticalScroll(math.max(0, math.min(range, now - (frameTop - (viewTop - 8)))))
	end
end

-- The plateart steps share one body: plateart keeps it here, plateart2 calls
-- it, and it draws PlateArt2's list when its step is plateart2.
local PlateArtRun
local function KeepPlateArt(fn) PlateArtRun = fn return fn end
-- Round 2's candidates (ours first again, to compare). Names from the game
-- code's 3,648 atlases (Blizzard_NamePlates, action bars, frames, gamepad).
local function PlateArt2(ours)
	local function Corners4(base, names)
		local t = {}
		for i, n in ipairs(names) do t[i] = base .. n end
		return t
	end
	return {
		ours,
		{ id = "npselected", kind = "frame", atlas = "UI-HUD-Nameplates-Selected", pad = 3,
			what = "the game's own selected-target nameplate border" },
		{ id = "npdeselected", kind = "frame", atlas = "ui-hud-nameplates-deselected-overlay", pad = 0,
			what = "the game's nameplate deselected overlay" },
		{ id = "npaggro", kind = "frame", atlas = "UI-HUD-Nameplates-Aggro-Flare", pad = 4,
			what = "the game's nameplate aggro flare, round the bar" },
		{ id = "nptargeted", kind = "single", atlas = "ui-hud-nameplates-targetedbyenemy",
			what = "the game's nameplate 'targeted by enemy' mark, over the plate" },
		{ id = "nplevelsel", kind = "single", atlas = "ui-hud-nameplates-levelindicator-rectangle-selected",
			what = "the game's selected level box, over the plate" },
		{ id = "npglowadd", kind = "frame", file = "Interface\\Tooltips\\Nameplate-Glow", blend = "ADD",
			what = "Tooltips\\Nameplate-Glow drawn additive (its black drops out?)" },
		{ id = "petautocast", kind = "frame", atlas = "UI-HUD-ActionBar-PetAutoCast-Corners", pad = 6,
			what = "action bar pet autocast corners, round the bar" },
		{ id = "conduitcorners", kind = "frame", atlas = "ConduitIconFrame-Corners", pad = 6,
			what = "conduit icon frame corners, round the bar" },
		{ id = "bartarget", kind = "frame", atlas = "UI-HUD-ActionBar-Target-Highlight", pad = 4,
			what = "action button target highlight, round the bar" },
		{ id = "pandemic", kind = "frame", atlas = "UI-CooldownManager-PandemicBorder", pad = 4,
			what = "Cooldown Manager pandemic border, round the bar" },
		{ id = "diamondfocus", kind = "frame", atlas = "gamepad-uiframediamondmetal-focus-small", pad = 6,
			what = "gamepad diamond-metal focus frame, round the bar" },
		{ id = "diamondmetal", kind = "corners4", what = "diamond-metal frame corners",
			atlases = Corners4("UI-Frame-DiamondMetal-Corner", { "TopLeft", "TopRight", "BottomLeft", "BottomRight" }) },
		{ id = "forgecorner", kind = "corners", atlas = "ForgeBorder-CornerTopRight", src = "TR", what = "Forge border corner" },
		{ id = "stonecorner", kind = "corners", atlas = "StoneFrameCorner-TopLeft", src = "TL", what = "stone frame corner" },
		{ id = "advcorner", kind = "corners", atlas = "AdventuresFrame-Corner-Small-TopLeft", src = "TL",
			what = "Adventures small frame corner" },
		{ id = "reticleind", kind = "single", atlas = "gamepad-reticletargeting-indicator-x1",
			what = "gamepad reticle targeting indicator, over the plate" },
		{ id = "npearrow", kind = "single", atlas = "NPE_ArrowDown", what = "new player tutorial arrow down, over the plate" },
		{ id = "npearrowglow", kind = "single", atlas = "NPE_ArrowDownGlow", what = "new player tutorial arrow down glow" },
		{ id = "navarrow", kind = "single", atlas = "Navigation-Tracked-Arrow", what = "waypoint tracked arrow, over the plate" },
		{ id = "radialpointer", kind = "single", atlas = "Radial_Wheel_Select_Pointer", what = "radial wheel select pointer" },
		{ id = "crosshairinspect", kind = "single", atlas = "crosshair_inspect_32", what = "inspect crosshair, over the plate" },
		{ id = "questglow", kind = "single", atlas = "UI-QuestPoi-OuterGlow", what = "quest POI outer glow, over the plate" },
	}
end

local zoomMax -- (the keepzoom step's raised farthest zoom, let go if it's stopped midway)
local ownSound -- (the sound step's wrapped player, put back if it's stopped midway)
local farWatch -- (the same step's: each target you pick as you look for one, its plate read)
local farPlates -- (the fartarget step's held plate distance, let go if it's stopped midway)
ns.TestKit.Define({
	name = "rangehint", key = "rangeHintTest", title = "Range Vision",
	about = "A mark under your character while your target is out of your spell's range (Visions/RangeHint.lua)",
	settings = { "handleRangeHint", "visionsAll" },
	needs = "a mob to fight nearby",
	gamepad = false, -- (Shoulder Cam's camera and the Settings close path differ with the gamepad UI)
	-- (The youspot step turns Shoulder Cam off and on: its camera put back
	-- with the settings.)
	putBack = function()
		if farPlates then ns.ApplyCVarSet(farPlates, false) end
		if farWatch then farWatch:UnregisterAllEvents() end
		if zoomMax then ns.ApplyCVarSet(zoomMax, false) end
		if _G.CinematicBeaconTurn then _G.CinematicBeaconTurn:Hide() end -- (beaconturn stopped midway)
		if ns.ApplyShoulderCam then pcall(ns.ApplyShoulderCam) end
		-- (The targetframe step's portrait shapes, once the settings are back.)
		C_Timer.After(0, function() if ns.RefreshUnitStyle then ns.RefreshUnitStyle() end end)
		return "Shoulder Cam applied as your settings have it"
	end,
	-- (Range Vision is a Vision: with Load Visions off none of it loads, and
	-- every step failed on a missing piece, q9257 and q255e. Stopped at once.)
	setup = function(r)
		if not ns.RangeHintLook then
			r:Abort(("Range Vision isn't loaded: Load Visions is off (loadVisions = %s); turn it on and /reload"):format(
				tostring(ns.GetDB and ns.GetDB().loadVisions)))
		end
	end,
	steps = {
		-- Range Vision's page (a Vision since 2026-12-02, the user): off by
		-- default, its Vision tab (switch, Show in, spell, looks) and its Look tab.
		{ key = "page", title = "Range Vision's Vision and Look tabs", proven = "qf8d1 2026-12-02 5/5", run = function(r)
			r:Verdict(ns.DEFAULTS.handleRangeHint == false, "off by default (its one switch)")
			r:Verdict(ns.PageSwitchOf and ns.PageSwitchOf("handleRangeHint") == "visionsAll", "under Enable Visions")
			r:Set("handleRangeHint", true)
			pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			local dropdown
			local panel = _G.SettingsPanel
			if panel then
				local function Find(frame, depth)
					if dropdown or depth > 12 then return end
					for _, child in ipairs({ frame:GetChildren() }) do
						if child.sweepGet and child:IsVisible() then
							local okKey, value = pcall(child.sweepGet)
							if okKey and (value == "auto" or type(value) == "number") then dropdown = child end
						end
						Find(child, depth + 1)
					end
				end
				Find(panel, 0)
			end
			Page(r, "Range Vision", "Range Vision > Vision", { ["Spell dropdown"] = dropdown })
			if ns.CreateRangeHintStylePanel then Page(r, "Range Hint Style", "Range Vision > Look") end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
		end },
		-- Edit Mode, hands off: our own enter and exit (the real Edit Mode opened
		-- from addon code can taint it: rule forever.editmode.updatelayoutinfo-taints),
		-- a drag dropped on screen, then a right-click.
		{ key = "editmode", title = "Edit Mode: sample, drag, right-click reset", proven = "qafa5 2026-11-25 12/12",
			run = function(r)
			local RH = ns.RangeHint
			r:Set("rangeHintX", ns.DEFAULTS.rangeHintX)
			r:Set("rangeHintY", ns.DEFAULTS.rangeHintY)
			-- (Its spot read plain: over your shoulder Frames follow you slid it
			-- 169 across, read as missing its spot, run q26b5. The slide: youspot.)
			r:Set("shoulderCamFollowRangeHint", false)
			r:Set("handleRangeHint", false)
			RH.EditEnter()
			r:Verdict(not (RH.Mover() and RH.Mover():IsShown()), "page off: no Edit Mode box")
			RH.EditExit()
			r:Set("handleRangeHint", true)
			RH.EditEnter()
			r:Sleep(1)
			local mover = RH.Mover()
			local st = State(r, "in Edit Mode")
			r:Verdict(mover and mover:IsVisible(), "its box is shown")
			r:Verdict(st.out and st.why == "edit mode" and st.alpha == 1, "the mark shows as a sample")
			local function Near(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 2 end
			local fx, fy = RH.frame:GetCenter()
			local mx, my = mover:GetCenter()
			r:Verdict(Near(fx, mx) and Near(fy, my), ("the box sits on the mark (%s,%s / %s,%s)"):format(
				tostring(fx), tostring(fy), tostring(mx), tostring(my)))
			-- (Its first spot clear of the bars: at 0.3 it sat on the personal
			-- resource bars, the spell's name hidden, run qeb71.)
			local function Rect(f)
				local l, rt, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
				if not (l and rt and t and b) or not Plain(l) or not Plain(t) then return nil end
				local s = f:GetEffectiveScale()
				return l * s, rt * s, t * s, b * s
			end
			-- (Faded bars count: the swing timer's sits there at alpha 0 till you
			-- attack, then shows over the mark, run qc733.)
			local bars = {}
			local f = EnumerateFrames and EnumerateFrames()
			while f do
				local okKind, isBar = pcall(f.IsObjectType, f, "StatusBar")
				local okShown, shown = pcall(f.IsVisible, f)
				-- (A frame's IsVisible can be secret: compared, a Lua error, run q538d.)
				if okKind and Plain(isBar) and isBar and okShown and Plain(shown) and shown == true then
					local okRect, l, rt, t, b = pcall(Rect, f)
					if okRect and l then
						local okName, name = pcall(f.GetDebugName, f)
						bars[#bars + 1] = { name = okName and tostring(name) or "?", l = l, r = rt, t = t, b = b }
					end
				end
				f = EnumerateFrames(f)
			end
			local function Over()
				local ml, mr, mt, mb = Rect(RH.frame)
				local hits = {}
				for _, bar in ipairs(bars) do
					if ml and bar.l < mr and bar.r > ml and bar.t > mb and bar.b < mt then hits[#hits + 1] = bar end
				end
				return hits, ml ~= nil
			end
			local over, placed = Over()
			for _, bar in ipairs(over) do
				r:Log(("  over the mark: %s, left %d right %d top %d bottom %d (screen px)"):format(bar.name,
					bar.l, bar.r, bar.t, bar.b))
			end
			-- (Its first spot is where you stand since 2026-12-02 (the user), not
			-- clear of the bars under you: what's there is logged, not judged.)
			r:Verdict(placed, "its place can be read")
			r:Log(("%d bar(s) over its first spot (%.2f up)"):format(#over, ns.DEFAULTS.rangeHintY))
			local db = ns.GetDB()
			r:Shot("Range Hint in Edit Mode", { behind = mover })
			-- A drag: the box put down at a quarter across, three quarters up.
			local w, h = UIParent:GetWidth(), UIParent:GetHeight()
			mover:ClearAllPoints()
			mover:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 0.25 * w, 0.75 * h)
			local dx, dy = mover:GetCenter()
			r:Log(("box put down: center %s, %s, size %s x %s"):format(tostring(dx), tostring(dy),
				tostring(mover:GetWidth()), tostring(mover:GetHeight())))
			mover:GetScript("OnDragStop")(mover)
			r:Sleep(0.3)
			r:Verdict(math.abs((db.rangeHintX or 0) - 0.25) < 0.01 and math.abs((db.rangeHintY or 0) - 0.75) < 0.01,
				("the drag saved the spot: %s, %s"):format(tostring(db.rangeHintX), tostring(db.rangeHintY)))
			fx, fy = RH.frame:GetCenter()
			local scale = RH.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
			r:Verdict(Near(fx * scale, 0.25 * w) and Near(fy * scale, 0.75 * h), ("the mark moved there (%s, %s)"):format(
				tostring(fx), tostring(fy)))
			mx, my = mover:GetCenter()
			r:Verdict(Near(fx, mx) and Near(fy, my), "the box snapped back onto the mark")
			r:Shot("Range Hint dragged up and left", { behind = mover })
			-- Right-click: back to its first spot.
			mover.draggedAt = nil
			mover:GetScript("OnClick")(mover, "RightButton")
			r:Sleep(0.3)
			r:Verdict(db.rangeHintX == ns.DEFAULTS.rangeHintX and db.rangeHintY == ns.DEFAULTS.rangeHintY,
				"right-click put it back")
			fx, fy = RH.frame:GetCenter()
			r:Verdict(Near(fx * scale, ns.DEFAULTS.rangeHintX * w) and Near(fy * scale, ns.DEFAULTS.rangeHintY * h),
				"the mark is back at its first spot")
			RH.EditExit()
			r:Sleep(1)
			st = State(r, "after Edit Mode")
			r:Verdict(not mover:IsShown(), "leaving Edit Mode hides the box")
			r:Verdict(st.why ~= "edit mode" and (st.out or st.alpha == 0), "the sample is gone")
		end },
		-- Edit Mode's sample is the mark players see, the spell's icon, whatever
		-- Under you shows (the user, 2026-12-05: Shape and Line gone; it drew a
		-- chevron that never showed in play). Hands off, no target.
		{ key = "editicon", title = "Edit Mode's sample: the spell's icon", handsOff = true, run = function(r)
			local RH = ns.RangeHint
			r:Set("handleRangeHint", true)
			r:Set("shoulderCamFollowRangeHint", false)
			r:Set("rangeLookYou", "trail:chevrons")
			r:Set(("tabOn:%s:%d"):format(ns.RANGE_STYLE_TABS, 1), true)
			RH.EditEnter()
			r:Sleep(1)
			local shape = RH.parts and RH.parts.shape
			local tex = shape and shape:GetTexture()
			r:Log(("Edit Mode, Under you trail:chevrons: shape shown %s, texture %s, rim %s, the mark's shape %s"):format(
				tostring(shape and shape:IsVisible()), tostring(tex), tostring(shape and shape.rim and shape.rim:GetTexture()),
				tostring(ns.RangeMarkShape and ns.RangeMarkShape())))
			r:Verdict(shape and shape:IsVisible() and tex ~= nil and not tostring(tex):find("RangeArt"),
				("the sample is the spell's icon, no chevron art (%s)"):format(tostring(tex)))
			r:Shot("Edit Mode: the Range Vision sample as the spell's icon")
			RH.EditExit()
			r:Sleep(0.5)
		end },
		-- Range Hint Style (Style/RangeHintStyle.lua), hands off: the page in
		-- each state (on, off, each folder tab), its preview playing, then every
		-- look on the real mark (the Test demo: no target needed).
		{ key = "stylepage", title = "Range Hint Style page: each tab, page off, preview",
			-- (Proven qe5d8 2026-11-25; run again: its page-off check reads the icon
			-- since Shape and Line went, 2026-12-05.)
			run = function(r)
			-- (Its page comes with the Style Studio: a build without it skips this.)
			if not ns.CreateRangeHintStylePanel then return r:Skip("no Range Hint Style page in this build") end
			-- (q9257: Load Visions was off, saved loadVisions = false, so none of
			-- Range Vision was there and every check read "no page". Said plainly.)
			if not ns.RangeHintLook then
				return r:Fail(("Range Vision isn't loaded: Load Visions is off (loadVisions = %s); turn it on and /reload"):format(
					tostring(ns.GetDB and ns.GetDB().loadVisions)))
			end
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("handleRangeHint", true)
			-- (This page's own controls only, those in the scrolled view: run
			-- q84e2 walked the whole window, the hub's icons scrolled out of
			-- view too, and named none of what it hit.)
			local function Controls(label)
				local panel = _G.SettingsPanel
				local content = ns.rangeHintStyleContent
				if not (panel and content) then return r:Verdict(false, label .. ": no page") end
				local view = content:GetParent()
				local vt, vb = view and view:GetTop(), view and view:GetBottom()
				local checked, hits = 0, {}
				local function Name(child)
					local ok, words = pcall(function() return child.GetText and child:GetText() end)
					return ok and words and tostring(words) or (child.searchLabel or child:GetDebugName() or "?")
				end
				local function Walk(frame, depth)
					if depth > 14 then return end
					for _, child in ipairs({ frame:GetChildren() }) do
						local ok, kind = pcall(child.GetObjectType, child)
						local top, bottom = child:GetTop(), child:GetBottom()
						local inView = top and bottom and (not vt or (bottom >= vb and top <= vt))
						if ok and (kind == "Button" or kind == "CheckButton" or kind == "Slider")
							and child:IsVisible() and inView then
							checked = checked + 1
							-- (A row's own label isn't another's: the Studio editor's rows
							-- hold their label and control together, and qd70c read each
							-- control as over its own "Enable", "Size"... The shot showed
							-- them clear.)
							local own = {}
							for _, region in ipairs({ frame:GetRegions() }) do
								local okT, words = pcall(function() return region.GetText and region:GetText() end)
								if okT and words then own[('text "' .. tostring(words) .. '"')] = true end
							end
							for _, hit in ipairs(r:Overlaps(child, view or panel)) do
								if not own[hit] then hits[#hits + 1] = Name(child) .. " over " .. hit end
							end
						end
						Walk(child, depth + 1)
					end
				end
				Walk(content, 0)
				r:Verdict(checked > 0 and #hits == 0, ("%s: %d controls, nothing over another%s"):format(label,
					checked, #hits > 0 and (": " .. table.concat(hits, "; ", 1, math.min(#hits, 4))) or ""))
			end
			local ok, err = pcall(ns.OpenOptions, "Range Hint Style")
			r:Sleep(1)
			r:Verdict(ok, "Range Hint Style opened" .. (ok and "" or (": " .. tostring(err))))
			local names = { "Mark", "Text", "Background", "Motion" }
			for i, name in ipairs(names) do
				if ns.RangeStyleOpenTab then ns.RangeStyleOpenTab(i) end
				r:Sleep(1)
				Controls("tab " .. name)
				r:Shot("Range Hint Style, " .. name .. " tab", { behind = _G.SettingsPanel })
			end
			-- The preview plays: the mark comes and goes over its 4 s loop.
			local preview = ns.rangeHintStylePreview
			local lo, hi = 1, 0
			for _ = 1, 25 do
				local a = preview and preview.holder and preview.holder:GetAlpha() or 0
				lo, hi = math.min(lo, a), math.max(hi, a)
				r:Sleep(0.2)
			end
			r:Verdict(preview and preview:IsVisible() and hi > 0.9 and lo < 0.1,
				("the preview's mark comes and goes (alpha %.2f to %.2f)"):format(lo, hi))
			-- Page off: its rows greyed, the mark back to its first look.
			r:Set("rangeHintStyle", false)
			if ns.RangeStyleOpenTab then ns.RangeStyleOpenTab(1) end
			r:Sleep(1)
			-- (The mark is the spell's icon since 2026-12-05: Shape and Line gone.)
			r:Verdict(ns.RangeHintLook.rangeHintText == "none" and ns.RangeMarkShape and ns.RangeMarkShape() == "icon",
				"page off: the first look, the spell's icon alone")
			r:Shot("Range Hint Style, page off", { behind = _G.SettingsPanel })
			r:Set("rangeHintStyle", true)
			-- The Range Hint icon's own Style tab opens the same page.
			ok = pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.5)
			-- (Its two tabs since 2026-12-02, Vision and Look: ShowInTabs("range")
			-- gone then, qd70c stopped here on it.)
			local tabs = ns.RangeVisionTabs and ns.RangeVisionTabs() or {}
			r:Verdict(ok and #tabs == 2 and tabs[2][2] == "Range Hint Style",
				"Range Vision's Look tab opens Range Hint Style (" .. tostring(tabs[2] and tabs[2][2]) .. ")")
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
		end },
		-- (Proven qe5d8 2026-11-25 with the old flat art; the two-layer art,
		-- 2026-12-03, Media/make_range_art.py, needs it again: each shape's gold
		-- rim over its tinted core, and every new file loading on this client.)
		{ key = "looks", title = "every look on the real mark (Test demo)", run = function(r)
			local RH = ns.RangeHint
			-- Every RangeArt file loads here. A/B: a file that isn't there, read
			-- the same way, so the log says what a missing file looks like.
			local probe = UIParent:CreateTexture(nil, "BACKGROUND")
			probe:Hide()
			local base = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\"
			local function Load(path)
				probe:SetTexture(nil)
				local ok, set = pcall(probe.SetTexture, probe, path)
				return ok, set, probe:GetTexture()
			end
			local okM, setM, gotM = Load(base .. "RangeArt_nothing_here")
			r:Log(("a missing file: SetTexture ok %s, gives %s, GetTexture %s"):format(tostring(okM), tostring(setM), tostring(gotM)))
			local pieces = { "pill", "bead", "corner_thin", "corner_normal", "corner_bold" }
			for _, shape in ipairs({ "chevron", "double", "dot", "ring", "bracket", "arrow" }) do
				for _, weight in ipairs({ "thin", "normal", "bold" }) do pieces[#pieces + 1] = shape .. "_" .. weight end
			end
			local bad, count = {}, 0
			for _, piece in ipairs(pieces) do
				for _, layer in ipairs({ "_core", "_rim" }) do
					local ok, set, got = Load(base .. "RangeArt_" .. piece .. layer)
					count = count + 1
					if not ok or set == false or got == nil then bad[#bad + 1] = piece .. layer end
				end
			end
			r:Verdict(#bad == 0, ("every RangeArt file loads (%d, %d not: %s)"):format(count, #bad, table.concat(bad, ", ")))
			probe:SetTexture(nil)
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("handleRangeHint", true)
			-- (At its first spot: run q84e2's shots had it at a spot saved from
			-- an older default, 0.3, behind the personal bars.)
			r:Set("rangeHintX", ns.DEFAULTS.rangeHintX)
			r:Set("rangeHintY", ns.DEFAULTS.rangeHintY)
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			local spell = RH.Chosen()
			r:Log(("spell %s, school in the list: %s"):format(tostring(spell),
				tostring(spell and ns.RANGE_SPELL_SCHOOL[spell])))
			local function Show(label, changes)
				for key, value in pairs(changes) do r:Set(key, value) end
				RH.Demo(3)
				r:Sleep(1)
				local p = RH.parts
				local tex = p.shape:IsShown() and p.shape:GetTexture()
				local w, h = RH.frame:GetSize()
				r:Log(("%s: shape %s, words %q, size %dx%d, alpha %.2f"):format(label, tostring(tex),
					tostring(p.text:GetText()), w or 0, h or 0, RH.mark and RH.mark:GetAlpha() or -1))
				r:Verdict(RH.State().why == "test" and (not p.shape:IsShown() or tex ~= nil),
					label .. ": up, its art loaded")
				-- (Its gold rim: over a drawn shape, shown with it, never tinted;
				-- none over the spell's icon.)
				local rim = p.shape.rim
				local rimTex = rim and rim:IsShown() and rim:GetTexture()
				local rr, rg, rb
				if rim then rr, rg, rb = rim:GetVertexColor() end
				-- (The icon: Under you's Spell icon since 2026-12-03, no longer a Shape.)
				local icon = ns.RangeMarkShape and ns.RangeMarkShape() == "icon"
				r:Log(("  rim %s, alpha %.2f (shape %.2f), color %.2f %.2f %.2f"):format(tostring(rimTex),
					rim and rim:GetAlpha() or -1, p.shape:GetAlpha(), rr or -1, rg or -1, rb or -1))
				if p.shape:IsShown() then
					if icon then
						r:Verdict(not rimTex, label .. ": no rim over the spell's icon")
						r:Verdict(not tostring(tex):find("RangeArt"), label .. ": the spell's icon, not our art (" .. tostring(tex) .. ")")
					else
						r:Verdict(rimTex ~= nil and math.abs(rim:GetAlpha() - p.shape:GetAlpha()) < 0.01
							and rr and rr > 0.99 and rg > 0.99 and rb > 0.99, label .. ": its gold rim on, untinted")
					end
				end
				r:Shot("Range Hint: " .. label, { behind = { RH.frame }, pad = 30, color = { 0.30, 0.36, 0.26, 1 } })
			end
			-- (The one-time update, 2026-12-03: a saved 100% now 150%, the mark 36 px.)
			r:Log(("mark size saved: %s, update done: %s"):format(tostring(ns.db.rangeHintScale),
				tostring(ns.db.rangeMarkScaleV1)))
			r:Verdict(ns.db.rangeMarkScaleV1 == true and tonumber(ns.RangeHintLook.rangeHintScale) ~= 1,
				"the mark size update ran: no saved 100% left (" .. tostring(ns.RangeHintLook.rangeHintScale) .. ")")
			-- (The spell icon split, 2026-12-03: done, and what it left saved.)
			-- (And Shape and Line gone, 2026-12-05: done, neither saved, the Mark
			-- part as that left it.)
			r:Log(("spell icon split done: %s, shape gone done: %s, Under you %s, shape saved %s, line saved %s, Mark part %s"):format(
				tostring(ns.db.rangeSpellIconV1), tostring(ns.db.rangeMarkShapeV1), tostring(ns.db.rangeLookYou),
				tostring(ns.db.rangeHintShape), tostring(ns.db.rangeHintWeight), tostring(ns.RangeStyleTabOn(1))))
			r:Verdict(ns.db.rangeSpellIconV1 == true and ns.db.rangeMarkShapeV1 == true and ns.db.rangeHintShape == nil
				and ns.db.rangeHintWeight == nil,
				"the Shape and Line update ran: neither saved (" .. tostring(ns.db.rangeHintShape) .. ", "
				.. tostring(ns.db.rangeHintWeight) .. ")")
			-- (The mark shows only as Under you's Spell icon since 2026-12-05: the
			-- Mark choice gone, a trail of one chevron its place. Its shapes
			-- (double, dot, ring...) draw only in Edit Mode now, so the real mark's
			-- looks are the spell icon's: colors, round, words, backs.)
			r:Set("rangeLookYou", "spell")
			Show("spell icon (first look)", {})
			Show("spell icon, school color", { rangeHintColorBy = "school" })
			Show("spell icon, class color", { rangeHintColorBy = "class" })
			Show("spell icon, theme color", { rangeHintColorBy = "theme" })
			Show("spell icon, round", { rangeHintIconRound = true, rangeHintColorBy = "custom" })
			-- (Words only: the Mark part's Enable off, as its Style tab does.)
			Show("words only, capitals, outline", { [("tabOn:%s:%d"):format(ns.RANGE_STYLE_TABS, 1)] = false,
				rangeHintText = "words", rangeHintCase = "upper", rangeHintOutline = 1 })
			Show("spell and range on the right, pill", { [("tabOn:%s:%d"):format(ns.RANGE_STYLE_TABS, 1)] = true,
				rangeHintText = "spellrange", rangeHintSide = "right", rangeHintCase = "asis", rangeHintOutline = 0,
				rangeHintBack = "pill" })
			Show("panel with a line, big", { rangeHintSide = "below", rangeHintText = "spell", rangeHintBack = "panel",
				rangeHintBorder = "mark", rangeHintScale = 2, rangeHintTextSize = 1.5 })
			RH.Demo(0)
		end },
		-- The reticle (Under you's Reticle, 2026-12-04, the user: "each row drops
		-- off one at a time", "i dont want it looking cheap"): its art loads, then
		-- the Test walk in three times, a shot each at a moment worth seeing
		-- (its rows up; the bottom row falling; the lock and its glint), every
		-- frame of the walks sampled by a ticker: all rows up while out of range
		-- (the user, 2026-12-04: "it should remove bottom up when you go in range
		-- and show top down when you leave it"), top down as they come, bottom up
		-- as they go, never two on their way at once, the hooks close in, gone
		-- after. Its Fade 0.6, so a shot (1.5 s after it's asked) lands inside a
		-- fall. No target needed: hands off.
		{ key = "reticle", title = "Reticle: rows go bottom up into range, then the lock", handsOff = true, seconds = 30,
			run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RL and RL.frames) then return r:Fail("Visions/RangeLooks.lua not loaded") end
			local probe = UIParent:CreateTexture(nil, "BACKGROUND")
			probe:Hide()
			local base = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\RangeArt_"
			local bad, count = {}, 0
			for _, weight in ipairs({ "thin", "normal", "bold" }) do
				local pieces = { "reticlehook_" .. weight, "reticledot_" .. weight }
				for i = 1, 4 do pieces[#pieces + 1] = "reticlerow" .. i .. "_" .. weight end
				for _, piece in ipairs(pieces) do
					for _, layer in ipairs({ "_core", "_rim" }) do
						probe:SetTexture(nil)
						local ok, set = pcall(probe.SetTexture, probe, base .. piece .. layer)
						count = count + 1
						if not ok or set == false or probe:GetTexture() == nil then bad[#bad + 1] = piece .. layer end
					end
				end
			end
			probe:SetTexture(nil)
			r:Verdict(#bad == 0, ("every reticle art file loads (%d, %d not: %s)"):format(count, #bad, table.concat(bad, ", ")))
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("handleRangeHint", true)
			r:Set("rangeHintX", ns.DEFAULTS.rangeHintX)
			r:Set("rangeHintY", ns.DEFAULTS.rangeHintY)
			r:Set("rangeLookYou", "reticle")
			RowsAsNew(r)
			r:Set("rangeLookReticleFade", 0.6)
			r:Set("rangeLookReticleMost", ns.DEFAULTS.rangeLookReticleMost)
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			ns.RangeLooksRefresh()
			-- (The Mark choice gone 2026-12-05: the mark itself is the Spell icon.)
			r:Verdict(RL.On("rangeLookReticle") and not RL.On("rangeLookSpell"), "Reticle picked: on, the spell icon off")
			RL.SlowOneShots(1)
			local F = RL.frames
			local rows, hooks, dot, glint = F.retRows, F.retHooks, F.retDot, F.retGlint
			local rowCount = math.floor(ns.DEFAULTS.rangeLookReticleMost + 0.5)
			-- The sampler: every 0.03 s while the walks play. came / went: each
			-- row's number as it comes past half, or goes under it.
			local most, midFall, shift, glow, sampled, came, went, was = 0, false, 0, 0, 0, {}, {}, {}
			local sampler = C_Timer.NewTicker(0.03, function()
				sampled = sampled + 1
				local moving = 0
				for i = 1, 4 do
					local a = rows[i]:GetAlpha()
					if a > 0.03 and a < 0.97 then
						moving = moving + 1
						if i >= 2 and rows[i - 1]:GetAlpha() > 0.97 and RL.State().k > 0 then midFall = true end
					end
					local up = a > 0.5
					-- (Only while a walk plays: between walks a target of yours
					-- out of range brings them up as it should, run q2244.)
					if RL.Testing() then
						if up and not was[i] then came[#came + 1] = i end
						if not up and was[i] then went[#went + 1] = i end
						was[i] = up
					else
						was[i] = false
					end
				end
				most = math.max(most, moving)
				local okP, x = pcall(function() local _, _, _, px = hooks[1]:GetPoint(1) return px end)
				if okP and x then shift = math.max(shift, x) end
				glow = math.max(glow, glint:GetAlpha())
			end)
			local upAt -- (the rows lit when the second walk is 3.0 s in: one step out)
			local function Walk(at, label, ground)
				RL.Test(true)
				r:Sleep(at)
				local lit = 0
				for i = 1, 4 do if rows[i]:GetAlpha() > 0.97 then lit = lit + 1 end end
				r:Log(("%s: rows %.2f %.2f %.2f %.2f, top %.2f, dot %.2f, glint %.2f"):format(label, rows[1]:GetAlpha(),
					rows[2]:GetAlpha(), rows[3]:GetAlpha(), rows[4]:GetAlpha(), hooks[1]:GetAlpha(), dot:GetAlpha(),
					glint:GetAlpha()))
				r:Shot("Reticle: " .. label, { behind = { RH.frame }, pad = 90, color = ground })
				r:WaitFor(nil, { handsOff = true, check = function() return not RL.Testing() end })
				r:Sleep(1)
				return lit
			end
			r:Prompt("Hands off: the reticle's walk in, three times", nil, 30, nil, true)
			-- (Captured 1.5 s after asked. The walk: 3, 2, 1 steps out till 4.2 s,
			-- then in range: the bottom row falls 4.2-4.8, the top one 4.8-5.4, the
			-- lock from about 5.2, the glint's peak about 5.3.)
			Walk(0, "out of range, light ground", { 0.86, 0.87, 0.9, 1 })
			upAt = Walk(3.0, "the bottom row falling", { 0.30, 0.36, 0.26, 1 })
			Walk(3.8, "the lock and its glint", { 0.30, 0.36, 0.26, 1 })
			sampler:Cancel()
			local cameText, wentText = table.concat(came, ","), table.concat(went, ",")
			local down, up = {}, {}
			for i = 1, rowCount do down[#down + 1] = i; up[#up + 1] = rowCount + 1 - i end
			local oneCame, oneWent = table.concat(down, ","), table.concat(up, ",")
			r:Log(("sampled %d frames: most rows moving at once %d, hook shift %.1f px, glint %.2f; came %s; went %s")
				:format(sampled, most, shift, glow, cameText, wentText))
			r:Verdict(upAt == rowCount, ("one step out (3.0 s in): all %d rows still up, none gone (%d)"):format(rowCount, upAt))
			r:Verdict(cameText == table.concat({ oneCame, oneCame, oneCame }, ","),
				("each walk: the rows come top down (%s)"):format(cameText))
			r:Verdict(wentText == table.concat({ oneWent, oneWent, oneWent }, ","),
				("each walk into range: the rows go bottom up (%s)"):format(wentText))
			r:Verdict(sampled > 100 and most == 1, ("one row on its way at a time (most at once: %d)"):format(most))
			r:Verdict(midFall, "a row went while the row above it stayed whole (bottom up)")
			r:Verdict(shift > 1, ("into range: the hooks closed in on the dot (%.1f px)"):format(shift))
			r:Verdict(glow > 0.3, ("into range: a glint (%.2f)"):format(glow))
			-- After the walk: back to your real target. (Run q2244: a mob was
			-- targeted two steps out, and the top row and two rows were up, as
			-- they should be; this read "none left" as if there were no target.)
			-- (All its rows while out of range, since 2026-12-04: not the steps.)
			local hint = RH.State()
			local out = hint.foe == true and hint.out == true and hint.why ~= "too close"
			local want = out and rowCount or 0
			local lit = 0
			for i = 1, 4 do if rows[i]:IsVisible() and rows[i]:GetAlpha() > 0.5 then lit = lit + 1 end end
			local topUp = hooks[1]:IsVisible() and hooks[1]:GetAlpha() > 0.5 and dot:GetAlpha() > 0.5
			r:Log(("after the walk: target foe %s, out %s, why %s, steps %s; rows lit %d, top %s, glint %.2f, watching %s")
				:format(tostring(hint.foe), tostring(hint.out), tostring(hint.why), tostring(hint.steps), lit,
				tostring(topUp), glint:GetAlpha(), tostring(RL.State().watching)))
			r:Verdict(lit == want and topUp == out and glint:GetAlpha() < 0.02,
				("after the walk: as your target is (%s): %d row(s), top %s"):format(
				out and "out of range" or "not out of range", lit, tostring(topUp)))
		end },
		-- The reticle with the range answer flipping at the edge (the user,
		-- 2026-12-04: "the animation when you come in range is a bit glitchy";
		-- their log: in, out 0.8 s later, in 0.2 s after). On a real enemy (your
		-- one action: target one, any distance), stand-in answers: one step out,
		-- in, out mid-lock, in again. Every frame sampled: the hooks and the top
		-- row move smoothly (the old lock snapped them back in one frame).
		{ key = "reticleflip", title = "Reticle: in, out, in again at the edge, no jumps", run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RL and RL.frames) then return r:Fail("Visions/RangeLooks.lua not loaded") end
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("handleRangeHint", true)
			r:Set("rangeHintX", ns.DEFAULTS.rangeHintX)
			r:Set("rangeHintY", ns.DEFAULTS.rangeHintY)
			r:Set("rangeLookYou", "reticle")
			RowsAsNew(r)
			r:Set("rangeLookReticleSize", 1)
			r:Set("rangeLookReticleFade", ns.DEFAULTS.rangeLookReticleFade)
			r:Set("rangeLookReticleMost", 2)
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			ns.RangeLooksRefresh()
			RL.SlowOneShots(1)
			if not (ns.RangeTargetOK and ns.RangeTargetOK()) then
				r:WaitFor("Target any enemy (any distance; no need to fight it)", { check = function()
					return ns.RangeTargetOK and ns.RangeTargetOK()
				end })
			end
			r:Prompt("Hands off: the reticle, in and out at the edge", nil, 8, nil, true)
			local F = RL.frames
			local hook, rows = F.retHooks[1], F.retRows
			local function HookX()
				local ok, x = pcall(function() local _, _, _, px = hook:GetPoint(1) return px end)
				return ok and x or 0
			end
			RH.FakeSteps(1, 1)
			RH.Fake(false)
			r:Sleep(1.2)
			local up = hook:IsVisible() and hook:GetAlpha() > 0.9 and rows[1]:GetAlpha() > 0.9 and rows[2]:GetAlpha() > 0.9
			r:Verdict(up, ("out of range: the top row and both rows up (top %.2f, rows %.2f %.2f)"):format(hook:GetAlpha(),
				rows[1]:GetAlpha(), rows[2]:GetAlpha()))
			-- Each frame: how fast the hooks and the top row's fade moved.
			local lastX, lastA, fastX, fastA, widest, frames, slowest = HookX(), hook:GetAlpha(), 0, 0, 0, 0, 0
			local watcher = CreateFrame("Frame")
			watcher:SetScript("OnUpdate", function(_, elapsed)
				if elapsed <= 0 then return end
				local x, a = HookX(), hook:GetAlpha()
				frames, slowest = frames + 1, math.max(slowest, elapsed)
				fastX = math.max(fastX, math.abs(x - lastX) / elapsed)
				fastA = math.max(fastA, math.abs(a - lastA) / elapsed)
				widest = math.max(widest, x)
				lastX, lastA = x, a
			end)
			-- (In: its two rows go, 0.28 s each; the lock from about 0.45 s.)
			RH.Fake(true)
			r:Sleep(0.75)
			local closed = widest
			RH.Fake(false)
			r:Sleep(0.25)
			RH.Fake(true)
			r:Sleep(2)
			watcher:SetScript("OnUpdate", nil)
			RH.Fake(nil)
			RH.FakeSteps(nil)
			r:Log(("%d frames (slowest %.0f ms): hooks fastest %.0f px/s, top row's fade fastest %.1f a second, closed %.1f px")
				:format(frames, slowest * 1000, fastX, fastA, closed))
			r:Verdict(closed > 2, ("in: the hooks were closing when it went out again (%.1f px)"):format(closed))
			-- (Smooth: the spring's fastest is about 40 px/s, the top row's fade
			-- about 4 a second, offline. A one-frame snap of 4 px is 120+ px/s
			-- even at 30 fps; a pop to full, 15+ a second.)
			r:Verdict(fastX < 100, ("the hooks never jump (fastest %.0f px/s)"):format(fastX))
			r:Verdict(fastA < 10, ("the top row never pops (fastest %.1f a second)"):format(fastA))
			r:Verdict(hook:GetAlpha() < 0.02 and rows[1]:GetAlpha() < 0.02, "in range at last: the lock played out, it's gone")
		end },
		-- Self highlight (Under you's tick, 2026-12-10, the user: "maybe we could
		-- have a range vision tab for self highlight?", its own tick). On a real
		-- enemy (your one action if none: target one, any distance), CineMode
		-- on, stand-in answers: out, the game's ring on (the setting read back,
		-- a shot); in, yours back (a shot); out again, the tick off: yours back.
		{ key = "selfhighlight", title = "Self highlight: the game's ring while out of range, yours back in range",
			run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RL and RH.Fake and ns.RangeSelfHighlightHeld) then return r:Fail("Self highlight's tick not loaded") end
			local NAMES = { "findYourselfAnywhere", "findYourselfModeCircle", "findYourselfModeOutline", "findYourselfModeIcon",
				"findYourselfInRaid", "findYourselfInBG" }
			local function Now()
				local out = {}
				for i, name in ipairs(NAMES) do out[i] = name:gsub("findYourself", "") .. "=" .. tostring(GetCVar(name)) end
				return table.concat(out, " ")
			end
			r:Log("yours before: " .. Now() .. "; saved under a set: " .. tostring(ns.db.savedCVars.findYourselfAnywhere))
			local function Holder()
				local set = ns.CVarHolder("findYourselfInRaid")
				return set and set.label or "none"
			end
			local before = {}
			for _, name in ipairs(NAMES) do before[name] = GetCVar(name) end
			r:Set("handleRangeHint", true)
			RowsAsNew(r)
			r:Set("rangeLookYou", "none") -- (the ring alone under you in the shots)
			r:Set("rangeHintStyle", false) -- (its style as it starts: Circle only)
			r:Set("rangeLookSelfHighlight", true)
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			ns.RangeLooksRefresh()
			r.cineAllowed = true
			if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				r:Log("CineMode turned ON by the test")
			end
			r:Verdict(RL.On("rangeLookSelfHighlight"), "the tick on (this client has findYourselfAnywhere: "
				.. tostring(GetCVar("findYourselfAnywhere")) .. ")")
			if not (ns.RangeTargetOK and ns.RangeTargetOK()) then
				r:WaitFor("Target any enemy (any distance; no need to fight it)", { check = function()
					return ns.RangeTargetOK and ns.RangeTargetOK()
				end })
			end
			r:Prompt("Hands off: the ring under you, out of range then in", nil, 8, nil, true)
			RH.FakeSteps(2, 2)
			RH.Fake(false)
			r:Sleep(1)
			r:Log("out of range: " .. Now() .. ", raid one held by: " .. Holder())
			r:Verdict(ns.RangeSelfHighlightHeld() and GetCVar("findYourselfAnywhere") == "1"
				and GetCVar("findYourselfModeCircle") == "1", "out of range: the game's ring on (" .. Now() .. ")")
			r:Shot("out of range: the game's ring under you, its arrow where you face")
			RH.Fake(true)
			r:Sleep(1)
			r:Log("in range: " .. Now() .. ", raid one held by: " .. Holder())
			r:Verdict(not ns.RangeSelfHighlightHeld() and GetCVar("findYourselfModeCircle") == before.findYourselfModeCircle
				and GetCVar("findYourselfModeOutline") == before.findYourselfModeOutline,
				"in range: let go, your circle and outline back (" .. Now() .. ")")
			r:Shot("in range: yours (CineMode's rule as it was)")
			RH.Fake(false)
			r:Sleep(1)
			local again = ns.RangeSelfHighlightHeld()
			r:Set("rangeLookSelfHighlight", false)
			ns.RangeLooksRefresh()
			r:Sleep(0.5)
			r:Verdict(again and not ns.RangeSelfHighlightHeld(), ("out again held (%s), the tick off lets go (%s)"):format(
				tostring(again), Now()))
			RH.Fake(nil)
			RH.FakeSteps(nil)
			r:Sleep(0.5)
			local same = true
			for _, name in ipairs({ "findYourselfModeCircle", "findYourselfModeOutline", "findYourselfModeIcon" }) do
				if GetCVar(name) ~= before[name] then same = false end
			end
			r:Verdict(same and ns.db.savedCVars.findYourselfModeCircle == nil,
				"after: your Self Highlight parts as before, nothing of ours saved (" .. Now() .. ")")
		end },
		-- Self highlight with CineMode's "Self highlight off" holding (q9af0's
		-- gap: it held nothing on the user's character). The HUD Highlight row
		-- set to hide it in CineMode (every column and rule of its row off, as
		-- copies the test puts back); on a real enemy (your one action if none),
		-- stand-in answers: CineMode's off holds first, Range Vision's ring takes
		-- over out of range, CineMode's off holds again in range.
		{ key = "selfhighlightcine", title = "Self highlight: takes over from CineMode's Self highlight off, then gives it back",
			run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RL and RH.Fake and ns.RangeSelfHighlightHeld and ns.selfHighlightCVars) then
				return r:Fail("Self highlight's tick not loaded")
			end
			local function Now()
				return ("Anywhere=%s Circle=%s Outline=%s InRaid=%s InBG=%s"):format(tostring(GetCVar("findYourselfAnywhere")),
					tostring(GetCVar("findYourselfModeCircle")), tostring(GetCVar("findYourselfModeOutline")),
					tostring(GetCVar("findYourselfInRaid")), tostring(GetCVar("findYourselfInBG")))
			end
			local function Holder(cvar)
				local set = ns.CVarHolder(cvar)
				return set and set.label or "none"
			end
			-- (CineMode's settings pass asked now, not up to 2 s later.)
			local function Pass()
				ns.cvarsSeen.at = -math.huge
				r:Sleep(1)
			end
			r:Log("yours before: " .. Now())
			local before = { circle = GetCVar("findYourselfModeCircle"), outline = GetCVar("findYourselfModeOutline"),
				raid = GetCVar("findYourselfInRaid") }
			-- The row off everywhere: copies of each list without it (put back whole).
			for _, list in ipairs({ "cineShow", "enemyShow", "friendlyShow", "quietShow", "camShow", "combatShow",
				"worldShow", "cityShow", "instanceShow", "bgShow", "groupShow" }) do
				local copy = {}
				for k, v in pairs(ns.db[list] or {}) do copy[k] = v end
				copy.selfhighlight = false
				r:Set(list, copy)
			end
			for _, list in ipairs({ "frameRules", "rowFollow" }) do
				if type(ns.db[list]) == "table" and ns.db[list].selfhighlight ~= nil then
					local copy = {}
					for k, v in pairs(ns.db[list]) do copy[k] = v end
					copy.selfhighlight = nil
					r:Set(list, copy)
				end
			end
			r:Set("showInHighlight", true)
			r:Set("handleRangeHint", true)
			RowsAsNew(r)
			r:Set("rangeLookYou", "none")
			r:Set("rangeHintStyle", false)
			r:Set("rangeLookSelfHighlight", true)
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			ns.RangeLooksRefresh()
			r.cineAllowed = true
			if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				r:Log("CineMode turned ON by the test")
			end
			if not (ns.RangeTargetOK and ns.RangeTargetOK()) then
				r:WaitFor("Target any enemy (any distance; no need to fight it)", { check = function()
					return ns.RangeTargetOK and ns.RangeTargetOK()
				end })
			end
			r:Prompt("Hands off: CineMode's Self highlight, then the ring, then back", nil, 8, nil, true)
			RH.FakeSteps(2, 2)
			RH.Fake(true)
			Pass()
			r:Log(("in range, before: %s; row on now %s, page on %s, CineMode %s; held by: %s"):format(Now(),
				tostring(ns.RowOnNow("selfhighlight", nil, true)), tostring(ns.PageOn("showInHighlight")),
				tostring(ns.IsCineModeOn and ns.IsCineModeOn()), Holder("findYourselfInRaid")))
			local cineHeld = Holder("findYourselfInRaid") == ns.selfHighlightCVars.label
			if not cineHeld then
				return r:Skip("CineMode's Self highlight off didn't take hold here (logged above): nothing to take over from")
			end
			r:Verdict(GetCVar("findYourselfAnywhere") == "0" and GetCVar("findYourselfInRaid") == "0",
				"in range: CineMode's off holds (" .. Now() .. ")")
			RH.Fake(false)
			Pass()
			r:Verdict(ns.RangeSelfHighlightHeld() and GetCVar("findYourselfAnywhere") == "1"
				and GetCVar("findYourselfModeCircle") == "1" and Holder("findYourselfInRaid") == "none"
				and GetCVar("findYourselfInRaid") == before.raid,
				("out of range: ours holds, CineMode's let go, your raid one back (%s; raid held by %s)"):format(Now(),
				Holder("findYourselfInRaid")))
			r:Shot("CineMode on, out of range: the game's ring under you")
			RH.Fake(true)
			Pass()
			r:Verdict(not ns.RangeSelfHighlightHeld() and Holder("findYourselfInRaid") == ns.selfHighlightCVars.label
				and GetCVar("findYourselfAnywhere") == "0" and GetCVar("findYourselfInRaid") == "0"
				and GetCVar("findYourselfModeCircle") == before.circle and GetCVar("findYourselfModeOutline") == before.outline,
				("in range again: CineMode's off holds again, your parts back (%s; held by %s)"):format(Now(),
				Holder("findYourselfInRaid")))
			r:Shot("CineMode on, in range: Self Highlight off again")
			RH.Fake(nil)
			RH.FakeSteps(nil)
		end },
		-- The looks trimmed (2026-12-05, the user's notes): Under you None, Spell
		-- icon, Trail of dots, Trail of chevrons, Reticle, Ripple (a trail of one
		-- chevron to start with, the Mark gone); Screen edge None, Vignette,
		-- Letterbox squeeze; Click's Line a list, None, Tracer, Bolt, Lightning.
		-- Then on a live enemy (your one action if none: target one, any
		-- distance), stand-in answers: the ripple pulsing rings while out (each
		-- its Length, a gap of 0.25 s a step, the driver resting between, a timer
		-- waking it), one more as you come in; the vignette lit out, gone in;
		-- the rebuilt lightning's leader, its stroke and its end, slowed to a
		-- Speed of 1.5 s so a paced shot (taken 1.5 s after it's asked) lands on
		-- the stroke. (SlowOneShots doesn't slow the click: oneShotScale is the
		-- ripple's, the flash's and the reticle's only.)
		{ key = "lookstrim", title = "Trimmed looks: ripple pulses, vignette, lightning, the new lists",
			handsOff = true, seconds = 40, run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RL and RL.frames and RH.FakeSteps and ns.RANGE_LOOK_CHOICES and ns.OpenOptions) then
				return r:Fail("Visions/RangeLooks.lua not loaded")
			end
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("handleRangeHint", true)
			r:Set("rangeHintX", ns.DEFAULTS.rangeHintX)
			r:Set("rangeHintY", ns.DEFAULTS.rangeHintY)
			RowsAsNew(r)
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookRippleYouLength", ns.DEFAULTS.rangeLookRippleYouLength)
			r:Set("rangeLookClickSpeed", ns.DEFAULTS.rangeLookClickSpeed)
			RL.SlowOneShots(1)
			ns.RangeLooksRefresh()
			-- (a) The three lists as the Range Vision page has them, and what they start on.
			r:Verdict(ns.DEFAULTS.rangeLookYou == "trail:chevrons" and ns.DEFAULTS.rangeLookTrailMost == 3
				and ns.DEFAULTS.rangeLookEdge == "none" and ns.DEFAULTS.rangeLookClick == "none",
				("to start with: Under you %s (Most %s), Screen edge %s, Line %s"):format(tostring(ns.DEFAULTS.rangeLookYou),
				tostring(ns.DEFAULTS.rangeLookTrailMost), tostring(ns.DEFAULTS.rangeLookEdge), tostring(ns.DEFAULTS.rangeLookClick)))
			local L = ns.L or {}
			-- (Since 2026-12-11 a row per place on one page: each row's Look list.
			-- Under you's goes on with each March and Halo art its own entry.)
			local LISTS = {
				{ "You", { "None", "Spell icon", "Trail of dots", "Trail of chevrons", "Reticle", "Ripple" }, true },
				{ "Edge", { "None", "Vignette", "Letterbox squeeze" } },
				{ "Click", { "None", "Tracer", "Bolt", "Lightning" } },
			}
			pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			local panel = _G.SettingsPanel or UIParent
			for _, each in ipairs(LISTS) do
				local place, words, startsWith = each[1], each[2], each[3]
				local drop = ns.rangePlaceRows and ns.rangePlaceRows[place] and ns.rangePlaceRows[place].look
				local want, got = {}, {}
				for n, word in ipairs(words) do want[n] = L[word] or word end
				for n, item in ipairs(drop and drop.rangeLookItems or {}) do
					if not startsWith or n <= #words then got[n] = tostring(item.text) end
				end
				local hits = drop and r:Overlaps(drop, panel) or {}
				r:Verdict(drop ~= nil and drop:IsVisible() and #hits == 0 and table.concat(got, ", ") == table.concat(want, ", "),
					("%s's Look: its list %s %s (%s; over: %s)"):format(place, startsWith and "starts" or "holds just",
					table.concat(want, ", "), table.concat(got, ", "), table.concat(hits, ", ")))
			end
			r:Shot("Range Vision: the rows' Look lists", { behind = panel })
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
			r:Sleep(0.5)
			if not (ns.RangeTargetOK and ns.RangeTargetOK()) then
				r:WaitFor("Target any enemy (any distance; no need to fight it)", { check = function()
					return ns.RangeTargetOK and ns.RangeTargetOK()
				end })
			end
			r:Prompt("Hands off: the ripple, the vignette and the lightning on your target", nil, 20, nil, true)
			-- (b) The ripple, 2 steps out for 3 s: each ring's start (rippleYou
			-- rising) and whether the driver rested between rings. One watcher frame,
			-- each frame (a test's 3 s: its State() table a frame is fine here).
			r:Set("rangeLookYou", "ripple")
			ns.RangeLooksRefresh()
			-- (A ring started while the answer says out: a pulse; while it says in,
			-- after phase "in": the one as you come in.)
			local starts, restedBetween, phase = {}, 0, "out"
			local last, restedSince, inRings, t0 = 0, false, 0, GetTime()
			local watcher = CreateFrame("Frame")
			watcher:SetScript("OnUpdate", function()
				local st = RL.State()
				local now = st.rippleYou or 0
				if now > last + 0.001 then
					local out = RH.Live().out == true
					if out and phase == "out" then
						starts[#starts + 1] = GetTime() - t0
						if #starts > 1 and restedSince then restedBetween = restedBetween + 1 end
					elseif not out and phase == "in" then
						inRings = inRings + 1
					end
					restedSince = false
				end
				if #starts > 0 and now == 0 and not st.watching then restedSince = true end
				last = now
			end)
			RH.FakeSteps(2, 2)
			RH.Fake(false)
			t0 = GetTime()
			r:Sleep(3)
			phase = "done"
			local gaps, at = {}, {}
			for i, v in ipairs(starts) do
				at[i] = ("%.2f"):format(v)
				if i > 1 then gaps[#gaps + 1] = ("%.2f"):format(v - starts[i - 1]) end
			end
			local st = RL.State()
			r:Log(("ripple 2 steps out, 3 s: %d rings at %s s; gaps %s s (want its Length %.2f + 0.25 x 2 steps); now pulseIn %.2f, pulseAt %s, watching %s"):format(
				#starts, table.concat(at, ", "), table.concat(gaps, ", "),
				tonumber(ns.RangeLookStyle("RippleYou", "Length")) or -1, st.pulseIn or -1,
				tostring(st.pulseAt), tostring(st.watching)))
			r:Verdict(#starts >= 2, ("out of range: the ripple pulses (%d rings in 3 s)"):format(#starts))
			r:Verdict(restedBetween >= 1, ("between rings the driver rested (%d of %d gaps)"):format(restedBetween,
				math.max(0, #starts - 1)))
			-- In range: one more ring, slowed 3 times so the shot (1.5 s after it's
			-- asked) lands mid-ring.
			RL.SlowOneShots(3)
			phase = "in"
			RH.Fake(true)
			r:Shot("Ripple: the ring as you come into range (slowed 3x)", { behind = { RH.frame }, pad = 120,
				color = { 0.30, 0.36, 0.26, 1 } })
			r:Sleep(0.6)
			watcher:SetScript("OnUpdate", nil)
			RL.SlowOneShots(1)
			r:Verdict(inRings == 1, ("into range: one more ring, then no more (%d)"):format(inRings))
			-- (c) The vignette, 3 steps out then in range: its 8 pieces lit out
			-- (their strength in the vertex color's alpha), all hidden in range.
			r:Set("rangeLookYou", "none")
			r:Set("rangeLookEdge", "vignette")
			ns.RangeLooksRefresh()
			local function Pieces()
				local all, lit, most = 0, 0, 0
				for _, t in pairs(RL.frames.vignette) do
					all = all + 1
					local _, _, _, a = t:GetVertexColor()
					if t:IsVisible() and (a or 0) > 0 then
						lit = lit + 1
						most = math.max(most, a)
					end
				end
				return all, lit, most
			end
			RH.FakeSteps(3, 3)
			RH.Fake(false)
			r:Sleep(1)
			local all, lit, most = Pieces()
			r:Log(("vignette 3 steps out: %d of %d pieces lit, darkest %.2f; edge shown %s, kOf %.2f"):format(lit, all, most,
				tostring(RL.State().edgeShown), RL.State().kOf.Vignette or -1))
			r:Verdict(all == 8 and lit == 8 and most > 0, ("out of range: the vignette's %d pieces lit (darkest %.2f)"):format(lit, most))
			r:Shot("Vignette: 3 steps out")
			RH.Fake(true)
			r:Sleep(1)
			all, lit = Pieces()
			r:Verdict(lit == 0, ("in range: the vignette gone (%d of %d pieces lit)"):format(lit, all))
			-- (d) The lightning: one click by the Click tab's Test, slowed to a
			-- Speed of 1.5 s. Cores lit counted at 0.15 s (the leader, partly out),
			-- just after it reaches you (the stroke) and well after (gone).
			r:Set("rangeLookEdge", "none")
			r:Set("rangeLookClick", "lightning")
			r:Set("rangeLookClickSpeed", 1.5)
			ns.RangeLooksRefresh()
			RH.FakeSteps(1, 1)
			RH.Fake(false) -- (the looks show with the mark's frame up: out of range)
			r:Sleep(0.6)
			local speed = tonumber(ns.RangeLookStyle("Click", "Speed")) or 1.5
			local F = RL.frames
			local beams = F.clickBeams
			if not beams then
				r:Skip("no Lines on this client: no lightning")
			else
				-- (Its flight is Speed times its way, click.way in screen heights,
				-- since 2026-12-12: known once it's drawn. The end held for the shot.)
				local MOMENTS = { 0.15, 100, 100 }
				local seen, clickAt = {}, nil
				local flight, hold
				watcher:SetScript("OnUpdate", function()
					if not clickAt then return end
					local t = GetTime() - clickAt
					local now = RL.ClickState()
					if not flight and now and now.way then
						flight = speed * now.way
						MOMENTS[1], MOMENTS[2], MOMENTS[3] = math.min(0.15, flight * 0.4), flight + 0.02, flight + 0.6
					end
					if hold and now and flight then now.age = flight + 0.005 end
					for i, at in ipairs(MOMENTS) do
						if not seen[i] and t >= at then
							local n = 0
							for _, seg in ipairs(beams) do
								if seg.core:IsVisible() and seg.core:GetAlpha() > 0.05 then n = n + 1 end
							end
							local click = RL.ClickState()
							seen[i] = { t = t, lit = n, age = click and click.age }
						end
					end
				end)
				local drew = RL.ClickTest()
				clickAt = GetTime()
				r:Sleep(speed + 0.7)
				local goneAfter = RL.ClickState() == nil
				-- (A second one held at its stroke: the shot is taken 1.5 s after it's asked.)
				hold = true
				RL.ClickTest()
				r:Shot("Lightning: its stroke as it reaches you (held)")
				hold = false
				r:Sleep(0.7)
				watcher:SetScript("OnUpdate", nil)
				local function Say(i)
					local s = seen[i]
					return s and ("%d at %.3f s (its age %s)"):format(s.lit, s.t, s.age and ("%.3f"):format(s.age) or "gone") or "not read"
				end
				r:Log(("lightning, Speed %.2f, %d beam pieces: leader %s; stroke %s; after %s; its flight %.3f s"):format(
					speed, #beams, Say(1), Say(2), Say(3), flight or -1))
				r:Verdict(drew == true, "the Click tab's Test drew a click")
				local a, b, c = seen[1], seen[2], seen[3]
				r:Verdict(a and a.lit >= 1 and b and a.lit < b.lit or false,
					("on its way: the leader partly out (%s)"):format(Say(1)))
				r:Verdict(b and b.lit >= 8 or false, ("at the stroke: its whole path lit (%s; its main path 8 pieces)"):format(Say(2)))
				r:Verdict(c and c.lit == 0 and goneAfter or false, ("after: all of it gone (%s)"):format(Say(3)))
			end
			r:Set("rangeLookClickSpeed", ns.DEFAULTS.rangeLookClickSpeed)
			r:Set("rangeLookClick", "none")
			ns.RangeLooksRefresh()
			RH.Fake(nil)
			RH.FakeSteps(nil)
		end },
		-- Letterbox squeeze, how soon it starts (the user, 2026-12-05: "letterbox
		-- squeeze doesn't start right away"; why isn't known). A probe: measured,
		-- not guessed. Letterbox alone on Screen edge (its style as it starts),
		-- nothing under you, CineMode ON, on a live enemy. Three starts, each
		-- watched every frame for 2.5 s by one watcher frame: the stand-in
		-- answer going out (2 of 2 steps), the Screen edge tab's Test, and your
		-- one action, stepping out of range for real. Per frame: Range Hint's
		-- answer (out, why, steps, foe), the letterbox's eased steps, the top
		-- bar's height, alpha and shown, the edge layer, the mark's frame (the
		-- looks show only with it up), Range Vision's Show in row (here), the
		-- driver running and frames drawn. Verdict: the first frame with a bar
		-- over 0.5 px and alpha over 0 within 0.15 s; what held it back before.
		{ key = "letterboxstart", title = "Letterbox: how soon it starts (probe)", run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RL and RL.frames and RH.FakeSteps and RH.Live and ns.RANGE_LOOK_CHOICES) then
				return r:Fail("Visions/RangeLooks.lua not loaded")
			end
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("handleRangeHint", true)
			RowsAsNew(r)
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookEdge", "letterbox")
			-- (Its style as it starts: every rangeLookLetterbox* key at its default.)
			for key, value in pairs(ns.DEFAULTS) do
				if type(key) == "string" and key:find("^rangeLookLetterbox") then r:Set(key, value) end
			end
			RL.SlowOneShots(1)
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			ns.RangeLooksRefresh()
			if not (ns.RangeTargetOK and ns.RangeTargetOK()) then
				r:WaitFor("Target any enemy (any distance; no need to fight it)", { check = function()
					return ns.RangeTargetOK and ns.RangeTargetOK()
				end })
			end
			r.cineAllowed = true
			local cineByTest = false
			if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				cineByTest = true
				r:Log("CineMode turned ON by the test")
			end
			-- (CineMode's own bars up, as the user plays: Range Vision's squeeze
			-- starts at their inner edge since 2026-12-05.)
			r:Set("letterbox", true)
			ns.letterboxDirty = true
			r:Prompt("Hands off: the letterbox started twice, watched every frame", nil, 12, nil, true)
			r:Sleep(1.5)
			r:Log(("CineMode's bars: shown %s, covering top %.1f, bottom %.1f"):format(
				tostring(ns.letterbox and ns.letterbox:IsShown()), ns.letterboxCover and ns.letterboxCover.top or -1,
				ns.letterboxCover and ns.letterboxCover.bottom or -1))
			r:Verdict(ns.letterbox and ns.letterbox:IsShown() and ns.letterboxCover and ns.letterboxCover.top > 1,
				"CineMode's own bars up for the check")
			-- (In range first: nothing of it up, so each start is from nothing.)
			RH.FakeSteps(2, 2)
			RH.Fake(true)
			r:Sleep(1.5)
			r:Log(("before: CineMode %s, in a fight %s, Screen edge here %s (its row says %s, Always %s), Letterbox Height %s, Fade %s, Alpha %s"):format(
				tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(InCombatLockdown()), tostring(ns.RangeVisionHere("Edge")),
				tostring(RowSays("Edge")), tostring(ns.db.rangePlaceAlwaysEdge),
				tostring(ns.RangeLookStyle("Letterbox", "Height")), tostring(ns.RangeLookStyle("Letterbox", "Fade")),
				tostring(ns.RangeLookStyle("Letterbox", "Alpha"))))
			local F = RL.frames
			local bar, edge, mark = F.barTop, F.edge, _G.CinematicRangeHint
			-- The watcher: each frame from t0 for 2.5 s, into rec. armed: waiting
			-- for the real answer to go out (in range seen first), then t0 is then.
			-- (Way 3, since the user, 2026-12-05: "the letterbox transition took
			-- a sec to start after clicking an enemy": armed, t0 is the frame
			-- the target changes to a new unit, after a frame with none.)
			local rec, t0, armed, sawNone = {}, nil, false, false
			local stats = RH.stats or {}
			local spellAtStart
			-- (How long it watches: 2.5 s; way 3 till the bars show in your
			-- fight, 25 s at most. shownAt: the first frame they showed.)
			local limit, shownAt = 2.5, nil
			local watcher = CreateFrame("Frame")
			watcher:SetScript("OnUpdate", function()
				local now = GetTime()
				if armed then
					local has = UnitExists("target")
					if not has then sawNone = true elseif sawNone then armed, t0 = false, now end
					if armed then return end
				end
				if not t0 or now - t0 > limit then return end
				local s, l = RH.Live(), RL.State()
				-- (The game's own answer each frame, beside ours: which one lags.)
				spellAtStart = spellAtStart or s.spell
				local game = spellAtStart and ns.SpellReachesUnit and ns.SpellReachesUnit(spellAtStart, "target")
				-- (The bar's part you can see: past CineMode's own bar over it, which
				-- hid the squeeze's start, the user 2026-12-05.)
				local cover = ns.letterbox and ns.letterbox:IsShown() and ns.letterboxCover and ns.letterboxCover.top or 0
				local seen = bar:GetHeight() - cover
				rec[#rec + 1] = { t = now - t0, out = s.out, why = s.why, steps = s.steps, max = s.stepsMax, foe = s.foe,
					game = game, checks = stats.checks or 0, events = stats.events or 0, cover = cover,
					k = l.kOf.Letterbox or 0, barH = seen, barA = bar:GetAlpha(), barVis = bar:IsVisible(),
					edgeShown = edge:IsShown(), edgeVis = edge:IsVisible(), markVis = mark and mark:IsVisible() or false,
					markA = mark and mark:GetAlpha() or -1, here = ns.RangeVisionHere(), watching = l.watching,
					drawn = l.drawn, need = l.needSteps, demo = RL.Testing(), fight = InCombatLockdown() }
				if not shownAt and seen > 0.5 and bar:GetAlpha() > 0 and bar:IsVisible() then shownAt = now - t0 end
			end)
			local function B(v) return v and "1" or "0" end
			local function Report(label)
				r:Log(("%s: %d frames watched"):format(label, #rec))
				local first, full, outAt, kAt = nil, nil, nil, nil
				local held, order = {}, {}
				local function Held(why)
					if not held[why] then held[why] = 0 order[#order + 1] = why end
					held[why] = held[why] + 1
				end
				local lastLog = -1
				local drawn0 = rec[1] and rec[1].drawn or 0
				local checks0, events0 = rec[1] and rec[1].checks or 0, rec[1] and rec[1].events or 0
				local gameOutAt
				-- (A line each 0.05 s; on the long watch each 0.5 s, and every
				-- frame where the fight or the row's answer turned, and 0.6 s after.)
				local every = limit > 3 and 0.5 or 0.05
				local prev, turnedAt = nil, -1
				for _, f in ipairs(rec) do
					if prev and (prev.fight ~= f.fight or prev.here ~= f.here) then turnedAt = f.t end
					prev = f
					local shown = f.barH > 0.5 and f.barA > 0 and f.barVis
					if f.out == true and not outAt then outAt = f end
					if f.game == false and not gameOutAt then gameOutAt = f end
					if f.k > 0 and not kAt then kAt = f end
					if shown and not first then first = f end
					if not first then
						if f.out ~= true and not f.demo then Held("Range Hint's answer not out") end
						if f.out ~= true and f.game == false then Held("the game says out, ours not yet") end
						if f.game == nil and f.out ~= true and not f.demo then Held("the game gives no answer yet") end
						if f.foe ~= true and not f.demo then Held("not a foe") end
						if not f.markVis then Held("the mark's frame hidden (the looks' alpha 0)") end
						if not f.here then Held("Range Vision not here (its Show in row)") end
						if not f.watching then Held("the looks' driver resting") end
						if f.k <= 0 then Held("the letterbox's eased steps still 0") end
						if not f.edgeVis then Held("the edge layer not visible") end
						if f.barH > 0.5 and f.barA <= 0 then Held("bar tall enough, its alpha 0") end
					end
					-- (Full: its eased steps at the steps out, the Test's walk 3 to start.)
					local want = f.demo and 3 or (f.steps or 0)
					if first and not full and want > 0 and f.k >= want - 0.01 then full = f end
					if f.t < 0.3 or f.t - lastLog >= every or f == first or (turnedAt >= 0 and f.t - turnedAt <= 0.6) then
						lastLog = f.t
						r:Log(("  %.3f out %s why %s steps %s/%s foe %s game %s checks +%d events +%d | k %.2f bar %.1f px past CineMode's %.1f, a %.2f vis %s | edge %s/%s | mark %s a %.2f | fight %s here %s | driver %s drawn +%d%s"):format(
							f.t, tostring(f.out), tostring(f.why), tostring(f.steps), tostring(f.max), tostring(f.foe),
							tostring(f.game), f.checks - checks0, f.events - events0, f.k, f.barH, f.cover,
							f.barA, B(f.barVis), B(f.edgeShown), B(f.edgeVis), B(f.markVis), f.markA, B(f.fight), B(f.here), B(f.watching),
							f.drawn - drawn0, f == first and "  <- first shown" or ""))
					end
				end
				local heldText = {}
				for _, why in ipairs(order) do heldText[#heldText + 1] = ("%s %d"):format(why, held[why]) end
				r:Log(("%s: the game's own answer out at %s s"):format(label,
					gameOutAt and ("%.3f"):format(gameOutAt.t) or "never (or a stand-in)"))
				r:Log(("%s: needSteps at the first frame %s; the answer out at %s s, eased steps over 0 at %s s, first shown at %s s, full at %s s; before it showed: %s"):format(
					label, rec[1] and tostring(rec[1].need) or "?", outAt and ("%.3f"):format(outAt.t) or "never",
					kAt and ("%.3f"):format(kAt.t) or "never", first and ("%.3f"):format(first.t) or "never",
					full and ("%.3f"):format(full.t) or "never", #heldText > 0 and table.concat(heldText, ", ") or "nothing"))
				-- (From when it may show: the answer out and Range Vision here (In
				-- combat, in CineMode: the fight's start), whichever is later.)
				-- (qf92b: the fight began in range, out and here never at once;
				-- timed from the first frame both are, or nothing to judge.)
				local fightAt, hereAt, bothAt
				for _, f in ipairs(rec) do
					if f.fight and not fightAt then fightAt = f end
					if f.here and not hereAt then hereAt = f end
					if f.here and (f.out == true or f.demo) and not bothAt then bothAt = f end
				end
				r:Log(("%s: the fight started at %s s, Range Vision here at %s s, out of range and here at once from %s s"):format(label,
					fightAt and ("%.3f"):format(fightAt.t) or "never", hereAt and ("%.3f"):format(hereAt.t) or "never",
					bothAt and ("%.3f"):format(bothAt.t) or "never"))
				if not bothAt then
					r:Log(("%s: never out of range while here: nothing to show, nothing judged"):format(label))
					return
				end
				local from = bothAt.t
				r:Verdict(first ~= nil and first.t - from <= 0.15,
					("%s: the bars start within 0.15 s of when they may (first shown %s, %s after)"):format(label,
					first and ("%.3f s"):format(first.t) or ("never in %.1f s"):format(limit),
					first and ("%.3f s"):format(first.t - from) or "-"))
			end
			local function Watch(label, start)
				rec, armed, spellAtStart, shownAt = {}, false, nil, nil
				t0 = GetTime()
				start()
				r:Sleep(2.6)
				Report(label)
			end
			-- Ways 1 and 2: how fast it draws, with Range Vision here (Always on
			-- for them: q2d99's way 1 read "not here" all 2.5 s, CineMode on
			-- outside a fight, and measured nothing).
			-- (Its row Always: RowsAsNew above.)
			r:Sleep(0.3)
			-- Way 1: the stand-in answer goes out, 2 of 2 steps.
			Watch("stand-in out (2 of 2)", function() RH.Fake(false) end)
			RH.Fake(true)
			r:Sleep(1.5)
			-- Way 2: the Screen edge tab's Test (its walk in, 3 steps out first).
			Watch("the Test", function() RL.Test(true) end)
			RL.Test(false)
			RH.Fake(nil)
			RH.FakeSteps(nil)
			r:Sleep(1)
			-- Way 3 (your one action), the user's case as they play: CineMode
			-- on, Range Vision's own Show in row (In combat), an enemy clicked
			-- out of range, then the fight. (q2d99: the click alone kept it
			-- "not here" all 2.5 s, CineMode on outside a fight, by design;
			-- since then a fight's start asks the row at once, RangeHint.lua's
			-- PLAYER_REGEN_DISABLED.)
			-- (Since 2026-12-11 the Screen edge's own row: Always off, In combat
			-- ticked, as the old one row started.)
			r:Set("rangePlaceAlwaysEdge", false)
			do
				local copy = {}
				-- (Never set: the list's defaults, as the menu reads it.)
				for k, v in pairs(ns.db.combatShow or ns.LIST_DEFAULTS.combatShow or {}) do copy[k] = v end
				copy[ns.RANGE_PLACE_ROW.Edge] = true
				r:Set("combatShow", copy)
			end
			-- (qf92b ran it: the fight began in range, nothing to show. The cause
			-- was CineMode's own bars over ours (the user, 2026-12-05), checked by
			-- ways 1 and 2 with them up; a full run still asks for the pull.)
			if r.full then
				r:Log(("way 3: Screen edge's row Always %s, In combat ticked"):format(tostring(ns.db.rangePlaceAlwaysEdge)))
				rec, t0, sawNone, armed, spellAtStart, shownAt, limit = {}, nil, false, true, nil, nil, 25
				r:WaitFor("Clear your target (Esc), click an enemy OUT of your range (40+ yards), then pull it as you would", {
					check = function()
						if not t0 then return end
						local since = GetTime() - t0
						return (shownAt and since > shownAt + 1 or since > 25.1) and "watched"
					end,
				})
				Report("clicked an enemy out of range, then the fight")
				limit = 2.5
			end
			watcher:SetScript("OnUpdate", nil)
			if cineByTest and ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				r:Log("CineMode turned off again by the test")
			end
			r.cineAllowed = nil
		end },
		-- Each part's Enable off on the real mark (the Studio editor's Enable
		-- writes this switch, "tabOn:Range Hint Style/look:<n>"): that part
		-- gone, not back to its default. Run qfbef never switched one off,
		-- and Text off still showed the spell's name (the user, 2026-11-25).
		-- Off by default in every profile, and nothing of it runs while off
		-- (the user, 2026-11-25): no watching on a new target, no Test, no
		-- Edit Mode box, no Shoulder Cam follow; one switch turns it on.
		-- Hands off.
		{ key = "offgate", title = "off by default; nothing runs while it's off", proven = "qf8d1 2026-12-02 9/9", run = function(r)
			local RH = ns.RangeHint
			r:Verdict(ns.DEFAULTS.handleRangeHint == false,
				"off to start with: Range Vision's one switch")
			-- (No built-in profile turns it on: Tools/offline/rangehint.lua reads
			-- every profile's settings, check.lua's profile-settings files.)
			r:Set("handleRangeHint", false)
			r:Verdict(not ns.RangeHintOn(), "its switch off: off")
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			r:Sleep(0.3)
			r:Verdict(not RH.State().watching, "off: not watching (no per-frame work)")
			RH.Demo(3)
			r:Sleep(0.5)
			r:Verdict(not RH.Demoing() and not RH.State().watching and RH.mark:GetAlpha() == 0, "off: the Test shows nothing")
			RH.EditEnter()
			r:Verdict(not (RH.Mover() and RH.Mover():IsShown()), "off: no Edit Mode box")
			RH.EditExit()
			-- (A new target with it off: still nothing watching.)
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			r:Sleep(0.3)
			r:Verdict(not RH.State().watching, "off: a new target starts nothing")
			if ns.db.shoulderCam and ns.db.shoulderCamFrames and math.abs(ns.ShoulderYouShift and ns.ShoulderYouShift() or 0) > 5 then
				r:Sleep(1)
				local x = RH.frame:GetCenter()
				local scale = RH.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
				local home = (tonumber(ns.db.rangeHintX) or ns.DEFAULTS.rangeHintX) * UIParent:GetWidth()
				r:Verdict(x and math.abs(x * scale - home) < 2, "off: Shoulder Cam doesn't slide it")
			end
			r:Set("handleRangeHint", true)
			r:Verdict(ns.RangeHintOn(), "its one switch on: on")
			RH.Demo(2)
			r:Sleep(1)
			r:Verdict(RH.State().watching and RH.Demoing(), "on: the Test runs")
			RH.Demo(0)
		end },
		-- (Proven q5496 2026-11-25 8/8 on the Mark; run again since 2026-12-05:
		-- the mark shows only as Under you's Spell icon now, so its parts are
		-- checked on the icon.)
		{ key = "partsoff", title = "each part's Enable off: that part gone on the real mark", run = function(r)
			local RH = ns.RangeHint
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("handleRangeHint", true)
			r:Set("rangeLookYou", "spell")
			r:Set("rangeHintX", ns.DEFAULTS.rangeHintX)
			r:Set("rangeHintY", ns.DEFAULTS.rangeHintY)
			r:Set("rangeHintText", "spell")
			r:Set("rangeHintBack", "pill")
			local function Part(n) return ("tabOn:%s:%d"):format(ns.RANGE_STYLE_TABS, n) end
			local function Up(label)
				RH.Demo(3)
				r:Sleep(1)
				local p = RH.parts
				local st = {
					shape = p.shape:IsShown(), words = p.text:IsShown() and (p.text:GetText() or "") ~= "",
					back = p.back[1]:IsShown(), text = p.text:GetText(),
				}
				r:Log(("%s: shape %s, words %s (%q), back %s"):format(label, tostring(st.shape), tostring(st.words),
					tostring(st.text), tostring(st.back)))
				return st
			end
			local st = Up("all parts on")
			r:Verdict(st.shape and st.words and st.back, "all on: mark, words and pill")
			r:Set(Part(2), false)
			st = Up("Text off")
			r:Verdict(st.shape and not st.words, "Text off: no words, the mark still up")
			r:Shot("Range Hint with Text off")
			r:Set(Part(2), true)
			r:Set(Part(1), false)
			st = Up("Mark off")
			r:Verdict(not st.shape and st.words, "Mark off: no shape, the words still up")
			r:Shot("Range Hint with Mark off")
			r:Set(Part(1), true)
			r:Set(Part(3), false)
			st = Up("Background off")
			r:Verdict(st.shape and st.words and not st.back, "Background off: nothing behind it")
			r:Set(Part(3), true)
			-- (The page off wins: the first look.)
			r:Set(Part(2), false)
			r:Set("rangeHintStyle", false)
			st = Up("page off, Text off")
			-- (The first look has no words since 798c831f, 2026-12-03:
			-- rangeHintText "none", the mark alone. q861f caught the old wording.)
			r:Verdict(st.shape and not st.words and not st.back, "page off: the first look, the mark alone (no words, no back)")
			r:Set("rangeHintStyle", true)
			r:Set(Part(2), true)
			-- Changed while it's up, with no refresh called (as the Style
			-- Studio editor changes it): drawn within a quarter second.
			RH.Demo(4)
			r:Sleep(1)
			r:Verdict(RH.parts.text:IsShown(), "(up with its words)")
			ns.db[Part(2)] = false
			r:Sleep(0.4)
			r:Verdict(not RH.parts.text:IsShown(), "Text switched off while it's up: the words go at once")
			ns.db[Part(2)] = nil
			r:Sleep(0.4)
			r:Verdict(RH.parts.text:IsShown(), "and come back switched on")
			RH.Demo(0)
		end },
		-- Shoulder Cam: the mark is one of Frames follow you's (the user,
		-- 2026-11-25: "need to add it as part of the shoulder cam"). Hands off,
		-- with the camera over your shoulder: the mark slides over with you.
		{ key = "shoulder", title = "Shoulder Cam: the mark slides over with you",
			proven = "q946a 2026-11-25 3/3 (moved -180, shift -180)", run = function(r)
			local RH = ns.RangeHint
			r:Verdict(ns.DEFAULTS.shoulderCamFollowRangeHint == true,
				"Range hint is one of Shoulder Cam's Frames follow you, ticked to start with")
			local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
			if not (ns.db.shoulderCam and ns.db.shoulderCamFrames and math.abs(shift) > 5) then
				return r:Skip(("Shoulder Cam not over your shoulder now (on %s, frames %s, shift %.0f)"):format(
					tostring(ns.db.shoulderCam), tostring(ns.db.shoulderCamFrames), shift))
			end
			r:Set("handleRangeHint", true)
			r:Set("rangeLookYou", "spell") -- (the mark shows only as the Spell icon since 2026-12-05)
			r:Set("shoulderCamFollowRangeHint", true)
			r:Set("rangeHintX", ns.DEFAULTS.rangeHintX)
			r:Set("rangeHintY", ns.DEFAULTS.rangeHintY)
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			RH.Demo(4)
			r:Sleep(1.5)
			local w = UIParent:GetWidth()
			local x = RH.frame:GetCenter()
			local scale = RH.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
			local moved = x and (x * scale - ns.DEFAULTS.rangeHintX * w)
			shift = ns.ShoulderYouShift()
			r:Log(("mark center %s, home %.0f, moved %s, Shoulder Cam's shift %.0f"):format(tostring(x),
				ns.DEFAULTS.rangeHintX * w, tostring(moved), shift))
			r:Verdict(moved and math.abs(moved - shift) < 12, "the mark slid over with you, as far as the other frames")
			r:Shot("Range Hint following you over the shoulder")
			-- Off: back to its spot.
			r:Set("shoulderCamFollowRangeHint", false)
			r:Sleep(1)
			x = RH.frame:GetCenter()
			r:Verdict(x and math.abs(x * scale - ns.DEFAULTS.rangeHintX * w) < 2, "unticked: back on its spot")
			RH.Demo(0)
		end },
		-- Shoulder Cam's own height per frame: ±300 (±100 before, the user,
		-- 2026-11-25: Range hint at +100 still sat low). Hands off; the lift
		-- itself needs the camera over your shoulder.
		{ key = "shoulderheight", title = "Follow HUD heights reach ±300, and +250 lifts the mark",
			proven = "q3202 2026-11-25 (span 600 read as 0..600; lifted 250)", run = function(r)
			local RH = ns.RangeHint
			r:Set("handleRangeHint", true)
			local ok = pcall(ns.OpenOptions, "Shoulder Cam")
			r:Sleep(1)
			r:Verdict(ok, "Shoulder Cam page opened")
			local slider
			local function Walk(frame, depth)
				if slider or depth > 18 then return end
				for _, child in ipairs({ frame:GetChildren() }) do
					if child.settingKey == "shoulderCamFollowRangeHintHeight" then slider = child return end
					Walk(child, depth + 1)
				end
			end
			if _G.SettingsPanel then Walk(_G.SettingsPanel, 0) end
			local lo, hi
			if slider then lo, hi = slider:GetMinMaxValues() end -- (not "slider and ...": that keeps one value)
			-- (Options.lua's Slider shifts a range below 0 up by its minimum: -300..300 reads 0..600, run q3202.)
			if lo == 0 and hi == 600 then lo, hi = -300, 300 end
			r:Verdict(lo == -300 and hi == 300, ("Range hint's own height goes -300 to +300 (%s to %s)"):format(
				tostring(lo), tostring(hi)))
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
			local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
			if not (ns.db.shoulderCam and ns.db.shoulderCamFrames and math.abs(shift) > 5) then
				return r:Skip("Shoulder Cam not over your shoulder now: the lift isn't measured")
			end
			r:Set("shoulderCamFollowRangeHint", true)
			r:Set("rangeLookYou", "spell") -- (the mark shows only as the Spell icon since 2026-12-05)
			r:Set("shoulderCamFramesHeight", 0)
			r:Set("shoulderCamFollowRangeHintHeight", 0)
			RH.Demo(5)
			r:Sleep(1.5)
			local _, y0 = RH.frame:GetCenter()
			r:Set("shoulderCamFollowRangeHintHeight", 250)
			r:Sleep(1.5)
			local _, y1 = RH.frame:GetCenter()
			local scale = RH.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
			local lifted = y0 and y1 and (y1 - y0) * scale
			r:Log(("mark middle %s -> %s, lifted %s"):format(tostring(y0), tostring(y1), tostring(lifted)))
			r:Verdict(lifted and math.abs(lifted - 250) < 12, "+250 lifts the mark 250 over your shoulder")
			r:Shot("Range Hint lifted +250 over the shoulder")
			RH.Demo(0)
		end },
		-- Under you starts where you stand (the user, 2026-12-02: "the default
		-- location for under you effects should be right where the player is.
		-- both in and out of shoulder cam"). Hands off, CineMode on: its first
		-- spot, the trail playing (the Under you tab's Test), Shoulder
		-- Cam off and then over your shoulder, a shot each to see they're at
		-- your feet. Shoulder Cam put back after.
		{ key = "youspot", title = "Under you at your feet, Shoulder Cam off and on", handsOff = true, seconds = 30,
			run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RL and RL.frames) then return r:Fail("Visions/RangeLooks.lua not loaded") end
			-- (0.40 since the user's shot, 2026-12-02: at 0.33 it sat on the cast bar.)
			r:Verdict(ns.DEFAULTS.rangeHintX == 0.5 and ns.DEFAULTS.rangeHintY == 0.40,
				("its first spot: the middle, 0.40 up (%s, %s)"):format(tostring(ns.DEFAULTS.rangeHintX),
				tostring(ns.DEFAULTS.rangeHintY)))
			r:Verdict(ns.db.rangeHintSpotYouV2 == true and ns.db.rangeHintY ~= 0.33 and ns.db.rangeHintY ~= 0.19,
				("the once-only move of an old first spot has run (saved %s)"):format(tostring(ns.db.rangeHintY)))
			r:Log(("your saved spot: %s, %s; UIParent %.0f x %.0f, its scale %.3f; Layouts' 330 (under your feet) = %.3f up")
				:format(tostring(ns.db.rangeHintX), tostring(ns.db.rangeHintY), UIParent:GetWidth(), UIParent:GetHeight(),
				UIParent:GetEffectiveScale(), 330 / UIParent:GetHeight()))
			r:Set("handleRangeHint", true)
			r:Set("rangeHintX", ns.DEFAULTS.rangeHintX)
			r:Set("rangeHintY", ns.DEFAULTS.rangeHintY)
			-- (The ripple a choice of Under you's list since 2026-12-05, no longer a
			-- tick beside the trail: the trail alone here, the ripple's spot in
			-- the lookstrim step's shot.)
			r:Set("rangeLookYou", "trail:dots")
			r:Set("shoulderCamFollowRangeHint", true)
			r:Set("shoulderCamFramesHeight", 0)
			r:Set("shoulderCamFollowRangeHintHeight", 0)
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			r.cineAllowed = true
			local cineByTest = false
			if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				cineByTest = true
				r:Log("CineMode turned ON by the test")
			end
			local you = RL.frames.you
			-- Where the looks' middle is, as shares of the screen (+ the slide).
			local function Spot()
				local ok, x, y = pcall(you.GetCenter, you)
				if not (ok and Plain(x) and Plain(y)) then return nil end
				local scale = you:GetEffectiveScale() / UIParent:GetEffectiveScale()
				return x * scale / UIParent:GetWidth(), y * scale / UIParent:GetHeight()
			end
			local function Look(label)
				RL.Test(true)
				r:Sleep(1.5)
				local x, y = Spot()
				local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
				local want = 0.5 + shift / UIParent:GetWidth()
				r:Log(("%s: the looks' middle %s, %s; Shoulder Cam's slide %.0f (%.3f across)"):format(label,
					x and ("%.3f"):format(x) or "?", y and ("%.3f"):format(y) or "?", shift, want))
				r:Verdict(x and math.abs(x - want) < 0.01 and math.abs(y - ns.DEFAULTS.rangeHintY) < 0.01,
					label .. ": the looks sit on your spot, across where you are")
				-- Clear of the cast bar (the user's shot, 2026-12-02: at 0.33 the
				-- chevron sat on it): its place read shown or not (it shows only
				-- while you cast), against Range Vision's whole frame.
				local bar = _G.PlayerCastingBarFrame or _G.CastingBarFrame
				local function Edges(f)
					local ok, l, rt, t, b = pcall(function() return f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom() end)
					if not (ok and Plain(l) and Plain(t) and l and t) then return nil end
					local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
					return l * s, rt * s, t * s, b * s
				end
				local bl, br, bt, bb = Edges(bar)
				local ml, mr, mt, mb = Edges(RH.frame)
				r:Log(("%s: cast bar %s (shown %s) left %s right %s top %s bottom %s; Range Vision left %s right %s top %s bottom %s")
					:format(label, bar and (bar:GetName() or "?") or "none", tostring(bar and bar:IsShown()), tostring(bl),
					tostring(br), tostring(bt), tostring(bb), tostring(ml), tostring(mr), tostring(mt), tostring(mb)))
				r:Verdict(bt and mb and (mb >= bt or mr <= bl or ml >= br),
					("%s: clear of the cast bar (its bottom %.0f, the bar's top %.0f)"):format(label, mb or -1, bt or -1))
				r:Shot(label .. ": the trail under you, at your feet?")
				r:Sleep(6)
			end
			-- Out of Shoulder Cam.
			r:Set("shoulderCam", false)
			if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
			local giveUp = GetTime() + 8
			r:WaitFor(nil, { handsOff = true, check = function()
				local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
				return (math.abs(shift) <= 1 or GetTime() > giveUp) or nil
			end })
			r:Sleep(1)
			Look("Shoulder Cam off")
			-- Over your shoulder.
			r:Set("shoulderCam", true)
			r:Set("shoulderCamAlways", true) -- (on wherever you stand: its Show in row can't pause it)
			-- (Always counts only while its row has no rule: yours, "(not indoors
			-- and not mounted) or instance", held it off on a mount, run q6663.
			-- The rule lifted for the step, put back after.)
			if type(ns.db.frameRules) == "table" and ns.db.frameRules["shoulder:cam"] then
				local rules = {}
				for k, v in pairs(ns.db.frameRules) do rules[k] = v end
				r:Log("Shoulder Cam's row rule lifted for the step: " .. tostring(rules["shoulder:cam"]))
				rules["shoulder:cam"] = nil
				r:Set("frameRules", rules)
			end
			r:Set("shoulderCamNoticed", true)
			r:Set("outsideCineCameras", true)
			r:Set("shoulderCamFrames", true)
			if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
			giveUp = GetTime() + 8
			r:WaitFor(nil, { handsOff = true, check = function()
				local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
				return (math.abs(shift) > 5 or GetTime() > giveUp) or nil
			end })
			local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
			if math.abs(shift) <= 5 then
				local okWhy, debug = pcall(ns.GetShoulderCamDebug)
				r:Fail(("the camera didn't go over your shoulder in 8 s (slide %.0f, paused: %s)"):format(shift,
					okWhy and type(debug) == "table" and tostring(debug.paused) or "?"))
			else
				r:Sleep(1.5) -- (the frames ease over in ~0.3 s)
				Look("Shoulder Cam over your shoulder")
			end
			if cineByTest and ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				r:Log("CineMode turned off again by the test")
			end
			r.cineAllowed = nil
		end },
		-- Range Vision's icons: the Visions hub's Combat band, red X (dev copy
		-- only), and its look in the Style hub's Visions band, Combat; nothing
		-- left in the Interface hub. Hands off.
		{ key = "hubs", title = "Range Vision in the Visions hub, its look in the Style hub's Visions band",
			proven = "qf8d1 2026-12-02 7/7", run = function(r)
			r:Verdict(ns.isDev, "(the dev copy)")
			local ok = pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(1)
			r:Verdict(ok, "Range Vision opened")
			local vision
			for _, entry in ipairs(ns.HubOverview and ns.HubOverview("Visions") or {}) do
				if entry.name == "Range Vision" then vision = entry end
			end
			r:Verdict(vision ~= nil and vision.band == "Combat", "in the Visions hub's Combat band: "
				.. tostring(vision and vision.band))
			r:Verdict(vision and vision.dev, "its icon has the red X (dev copy only)")
			r:Shot("Visions hub: Range Vision", { behind = _G.SettingsPanel })
			local inInterface = false
			for _, entry in ipairs(ns.HubOverview and ns.HubOverview("UI Manager") or {}) do
				if tostring(entry.name):find("rangehint") or tostring(entry.name):find("Range") then inInterface = true end
			end
			r:Verdict(not inInterface, "nothing of it left in the Interface hub")
			if ns.CreateRangeHintStylePanel then
				-- (Range Vision's Style tab since 2026-12-11: in the Visions hub, opened from its page.)
				pcall(ns.OpenOptions, "Range Hint Style")
				r:Sleep(1)
				r:Verdict(ns.PageHub("Range Hint Style") == "Visions" and ns.PageOnScreen("Range Hint Style"),
					"its look Range Vision's Style tab, in the Visions hub: " .. tostring(ns.PageHub("Range Hint Style")))
				r:Shot("Range Vision's Style tab", { behind = _G.SettingsPanel })
			end
			r:Verdict(ns.RangeHintCue == nil and ns.DEFAULTS.rangeHintSound == nil, "no sound left in it")
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
		end },
		{ key = "fight", title = "pull a mob (your one action)", proven = "qeb71 2026-11-25 7/7 (Forever: 30/30 plain in a fight)",
			run = function(r)
			r:Set("handleRangeHint", true)
			r:WaitFor("Target a mob and start a fight with it", {
				check = function() return UnitExists("target") and InCombatLockdown() end,
			})
			local spell = ns.RangeHint.Chosen()
			r:Log(("spell asked: %s (%s)"):format(tostring(spell),
				tostring(spell and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell))))
			-- The game's own answer in the fight, ten times a second for 3 s.
			local plain, secret, none, yes, no = 0, 0, 0, 0, 0
			for _ = 1, 30 do
				local raw
				if C_Spell and C_Spell.IsSpellInRange and spell then
					local ok, value = pcall(C_Spell.IsSpellInRange, spell, "target")
					raw = ok and value or "error"
				end
				if raw == nil then none = none + 1
				elseif not Plain(raw) then secret = secret + 1
				else
					plain = plain + 1
					if raw == true then yes = yes + 1 elseif raw == false then no = no + 1 end
				end
				r:Sleep(0.1)
			end
			r:Log(("in a fight %s: %d plain (%d in range, %d out), %d secret, %d no answer"):format(
				tostring(InCombatLockdown()), plain, yes, no, secret, none))
			r:Verdict(secret == 0, "the spell range answer is never secret in a fight")
			r:Verdict(plain > 0, "the game answers in or out of range in a fight")
			State(r, "with the game's answer")
			-- The mark with a stand-in answer: out of range, then in.
			ns.RangeHint.Fake(false)
			r:Sleep(1)
			local st = State(r, "out of range (stand-in)")
			r:Verdict(st.out and st.alpha == 1, "out of range: the mark is up")
			-- (No words unless Shows is picked: the default since 2026-12-03, the
			-- user. Its words: the look step. Under you's default since 2026-12-05:
			-- a trail of one chevron, the mark itself hidden; still proven by
			-- qeb71 for the game's answer, a full run checks the trail too.)
			r:Verdict(ns.GetDB().rangeHintText ~= nil or not (st.name and st.name ~= ""),
				"Shows on its default: no words (" .. tostring(st.name) .. ")")
			r:Verdict(_G.CinematicRangeHint:IsVisible(), "its frame is on screen")
			local pips = 0
			for _, t in ipairs(ns.RangeLooks and ns.RangeLooks.frames.pips or {}) do
				if t:IsVisible() and t:GetAlpha() > 0.3 then pips = pips + 1 end
			end
			r:Verdict(ns.GetDB().rangeLookYou ~= nil or pips >= 1,
				("Under you on its default: the trail of chevrons shows (%d lit)"):format(pips))
			r:Shot("Under you's look under the character, out of range")
			ns.RangeHint.Fake(true)
			r:Sleep(1)
			st = State(r, "in range (stand-in)")
			r:Verdict(not st.out and st.alpha == 0, "in range: the mark is gone")
			ns.RangeHint.Fake(nil)
			r:Sleep(0.3)
			State(r, "the game's answer again")
		end },
		-- Only an enemy (2026-12-02, 8dbb607): a friendly target gets no mark,
		-- no range check, no watch and no per-frame work, even with a spell
		-- that answers for it (a heal). 2026-12-03: the looks drew brackets on
		-- a Southshore Guard (the user's shot: the gate held for the mark, not
		-- the looks). Now a friendly NPC with a plate (yourself has none, so a
		-- plate look could never show there), and every tab's look on with a
		-- stand-in "3 steps out": the master gate (state.foe) must keep them
		-- all off. Your one action: target the friendly NPC next to you.
		{ key = "friend", title = "a friendly NPC: no mark, no look, no plate look, even 3 steps out with a heal picked",
			run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			r:Set("handleRangeHint", true)
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			r:WaitFor("Target the friendly NPC next to you (a guard), not yourself", {
				check = function()
					if not UnitExists("target") or UnitIsUnit("target", "player") then return false end
					local okA, foe = pcall(UnitCanAttack, "player", "target")
					local okF, friend = pcall(UnitIsFriend, "player", "target")
					return ((okA and Plain(foe) and foe == false) or (okF and Plain(friend) and friend == true)) and "friend"
				end,
			})
			-- (Every answer the game gives for it: the 2026-12-03 guard drew
			-- brackets, and which answer let it through isn't known.)
			local function Says(fn, ...)
				local ok, v = pcall(fn, ...)
				if not ok then return "error" end
				return Plain(v) and tostring(v) or "secret"
			end
			r:Log(("friend: %s, nameplate %s, dead %s, can attack %s, is friend %s, is enemy %s, reaction %s"):format(
				tostring(UnitName("target")), tostring(C_NamePlate.GetNamePlateForUnit("target") ~= nil),
				Says(UnitIsDeadOrGhost, "target"), Says(UnitCanAttack, "player", "target"),
				Says(UnitIsFriend, "player", "target"), _G.UnitIsEnemy and Says(_G.UnitIsEnemy, "player", "target") or "none",
				Says(UnitReaction, "player", "target")))
			-- Every row's look on, then a stand-in "out of range, 3 of 3" (the
			-- same stand-ins the looks test draws with on a mob).
			if RL and RH.FakeSteps then
				RowsAsNew(r)
				-- (Since 2026-12-05: the edge's Vignette in place of Warm edge, the
				-- One edge flash gone, and the ripple one of Under you's choices: the
				-- trail first, then the ripple, which pulses while out of range.)
				r:Set("rangeLookYou", "trail:dots")
				r:Set("rangeLookPlate", "brackets")
				r:Set("rangeLookEdge", "vignette")
				ns.RangeLooksRefresh()
				RH.FakeSteps(3, 3)
				RH.Fake(false)
				local kAtStart = RL.State().k or 0
				r:Prompt("Hands off: every look on, a stand-in 3 steps out, on a friend", nil, 4, nil, true)
				r:Sleep(1.5)
				local hint, st = RH.State(), RL.State()
				local lit, edge = 0, 0
				for _, t in ipairs(RL.frames.pips) do if t:IsVisible() and t:GetAlpha() > 0.05 then lit = lit + 1 end end
				for _, t in pairs(RL.frames.vignette) do
					local _, _, _, a = t:GetVertexColor()
					if t:IsVisible() and (a or 0) > 0.01 then edge = edge + 1 end
				end
				r:Log(("looks on a friend: gate foe %s, why %s, out %s, eased %.2f, plate %s, hung %s, flash %.2f, trail lit %d, vignette pieces lit %d"):format(
					tostring(hint.foe), tostring(hint.why), tostring(hint.out), st.k or -1, tostring(st.plateShown),
					tostring(st.hung), st.flash or -1, lit, edge))
				r:Verdict(hint.foe == false and hint.why == "not an enemy", "the master gate: not a foe (" .. tostring(hint.why) .. ")")
				r:Verdict(not st.plateShown and (st.flash or 0) == 0, "no nameplate look (brackets) on the friend")
				-- (q861f 2026-12-05: eased 2.51 here with 0 pieces lit: the steps
				-- the step before left, easing down, nothing drawn. What the player
				-- sees is the pieces; the eased steps must only fall on a friend.)
				r:Verdict(lit == 0, ("no trail under you (%d pieces lit)"):format(lit))
				r:Verdict((st.k or 0) <= kAtStart + 0.01,
					("the eased steps never grow on a friend (%.2f at the start, %.2f after)"):format(kAtStart, st.k or 0))
				r:Verdict(edge == 0, ("no vignette at the screen's edges (%d pieces lit)"):format(edge))
				r:Shot("a friend targeted, every look on, 3 steps out: nothing of Range Vision")
				r:Set("rangeLookYou", "ripple")
				ns.RangeLooksRefresh()
				local rings = 0
				for _ = 1, 15 do
					r:Sleep(0.1)
					local now = RL.State()
					if (now.rippleYou or 0) > 0 or (now.pulseIn or 0) > 0 then rings = rings + 1 end
				end
				r:Verdict(rings == 0, ("no ripple pulsing under you (%d of 15 reads with a ring or its gap)"):format(rings))
				RH.Fake(nil)
				RH.FakeSteps(nil)
			end
			local okA, foe = pcall(UnitCanAttack, "player", "target")
			r:Log(("the game: can attack you %s (plain %s)"):format(tostring(okA and foe), tostring(Plain(foe))))
			local function Quiet(label)
				local before = RH.stats.checks
				r:Prompt("Hands off: " .. label, nil, 3, nil, true)
				r:Sleep(3)
				local st = RH.State()
				r:Log(("%s: why %s, checks on %d, slow watch %s, per frame %s, checks in 3 s %d"):format(label,
					tostring(st.why), st.checksOn or -1, tostring(st.slowWatch), tostring(st.perFrame),
					RH.stats.checks - before))
				r:Verdict(st.why == "not an enemy", label .. ": not an enemy (" .. tostring(st.why) .. ")")
				r:Verdict(not st.out and RH.mark:GetAlpha() == 0, label .. ": no mark")
				r:Verdict((st.checksOn or 0) == 0 and not st.slowWatch and not st.perFrame,
					label .. ": no range check on, no watch, nothing each frame")
				r:Verdict(RH.stats.checks - before == 0, label .. ": not checked again while you stand there")
			end
			r:Log("spell: " .. tostring(RH.Chosen()))
			Quiet("your attack spell")
			-- A heal on your bars that answers for you (the case the check is for).
			local heal
			if C_Spell and C_Spell.IsSpellHelpful and C_Spell.IsSpellInRange then
				for slot = 1, 180 do
					local kind, id = GetActionInfo(slot)
					if kind == "spell" and id then
						local okH, helpful = pcall(C_Spell.IsSpellHelpful, id)
						local okR, answer = pcall(C_Spell.IsSpellInRange, id, "target")
						if okH and helpful == true and okR and Plain(answer) and answer ~= nil then heal = id break end
					end
				end
			end
			if not heal then
				r:Skip("no heal on your bars that answers for you")
			else
				r:Log(("heal: %s (%s), its answer for you %s"):format(heal, tostring(C_Spell.GetSpellName(heal)),
					tostring(C_Spell.IsSpellInRange(heal, "target"))))
				-- (Every row's spell: each its own since 2026-12-11.)
				local was, back = {}, true
				for _, place in ipairs(ns.RANGE_RANGED_PLACES or {}) do
					local key = ns.RangeHintSpellKey(place)
					was[key] = ns.db[key]
					r:Set(key, heal)
				end
				if ns.RangeHintRefresh then ns.RangeHintRefresh() end
				Quiet("a heal picked")
				-- (Put back at once, not at the run's end: q861f and q2d99 left
				-- the heal picked, and the click steps after it waited for an
				-- out of range answer a heal never gives an enemy: "no answer".)
				for key, value in pairs(was) do
					r:Set(key, value)
					if ns.db[key] ~= value then back = false end
				end
				if ns.RangeHintRefresh then ns.RangeHintRefresh() end
				r:Verdict(back, "every row's spell put back")
			end
			r:Shot("Range Vision, a friend targeted")
		end },
		-- Probe (2026-12-02, Discord "Range indicator" ask: a dotted trail
		-- from the target to you). Plate positions can't be READ (rule
		-- all.plate.position-unreadable) but our own regions can be ANCHORED
		-- to plate pieces (forever.plate.name-restricted). Does a Line with
		-- its start anchored to the target's plate and its end under you
		-- draw on screen, follow the plate, and take a dotted texture?
		-- Run 2 tries five ways to place the end (see below). One action:
		-- target a mob.
		-- The looks (Visions/RangeLooks.lua, Tools/range-looks-plan.md): the
		-- Settings tab's four look tabs (each tick clear of the rest, a shot
		-- each), then on a targeted mob (your one action) each group of looks
		-- on with stand-in steps 3 of 3, 1 of 3, then in range (the ripples
		-- and flash), a shot each. The camera group logs the zoom and the
		-- game's focus strengths, and puts them back.
		-- The look tabs' layout. (2026-12-03, the user: each in-range tick under
		-- a Coming into range heading. 2026-12-05, the user's notes: the ripple a
		-- choice of Under you, the edge flash gone, so no headings anywhere; the
		-- Click tab its Line list (None, Tracer, Bolt, Lightning) then the Click
		-- ring tick, its Test plays one click.) No heading on any tab; the five
		-- tab buttons clear of each other; the Click tab's list over its ring
		-- tick, both clear; a shot a tab.
		-- The page since 2026-12-11 (the user: "a person would never look to go
		-- to style and see nameplate > arrow > pointers"): a row per place (its
		-- Look, Range, When), a Show in row each, Always ticked to start with,
		-- and the picked row's looks as buttons, every art its own.
		{ key = "rows", title = "Range Vision's rows: Look, Range and When, Show in, each row's look buttons",
			handsOff = true, run = function(r)
			if not (ns.RANGE_LOOK_TICKS and ns.OpenOptions and ns.RangeLooks and ns.RANGE_PLACES) then
				return r:Fail("Visions/RangeLooks.lua not loaded")
			end
			r:Set("handleRangeHint", true)
			r:Set("rangeLookClick", "tracer")
			r:Set("rangeLookClickRing", true)
			RowsAsNew(r)
			if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
			-- (Each row Always to start with: a new player's, not this one's.)
			local alwaysAll = true
			for _, place in ipairs(ns.RANGE_PLACES) do
				if ns.DEFAULTS["rangePlaceAlways" .. place] ~= true then alwaysAll = false end
			end
			r:Verdict(alwaysAll, "every row's Show in starts on Always")
			-- (Self highlight's row starts as Under you's, Migrations.lua's
			-- RangeSelfRowMove: qe9b1 showed its Combat "-", every other row In combat.)
			do
				local combat = type(ns.db.combatShow) == "table" and ns.db.combatShow or {}
				r:Verdict(combat["range:self"] == combat["range:you"], ("Self highlight's row ticked In combat as Under you's (%s, %s)"):format(
					tostring(combat["range:self"]), tostring(combat["range:you"])))
			end
			-- (Rows, 2026-12-18: a row is on the page once it has a look; this step judges every
			-- place's row, so each is kept there, let go at the end.)
			for _, place in ipairs(ns.RANGE_PLACES) do ns.RangeRowPin(place, true) end
			ns.RangeRowPin("Sound", true)
			pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			if ns.rangePlaceLayout then ns.rangePlaceLayout() end
			local panel = _G.SettingsPanel or UIParent
			local rows = ns.rangePlaceRows or {}
			-- (Since 2026-12-11, Tools/range-vision-row-pickers-plan.md: a row per
			-- place, its Look, Range and When as picker buttons, each opening one
			-- popup of look tiles (arts as swatches), spell icons or When buttons;
			-- one walk Test by the column heads.)
			if ns.rangeVisionPickTab then ns.rangeVisionPickTab(1) end
			if ns.RefreshOptions then ns.RefreshOptions() end -- (RowsAsNew's settings on the pickers)
			r:Sleep(0.3)
			-- Each row: its parts shown and clear, its pickers saying something.
			for _, place in ipairs(ns.RANGE_PLACES) do
				local row = rows[place] or {}
				local parts = { "name", "look", "range", "when" }
				local bad, said = {}, {}
				for _, part in ipairs(parts) do
					local f = row[part]
					if not f then
						bad[#bad + 1] = part .. " missing"
					else
						ScrollTo(f)
						r:Sleep(0.05)
						if not f:IsVisible() then bad[#bad + 1] = part .. " hidden" end
						for _, hit in ipairs(r:Overlaps(f, panel)) do bad[#bad + 1] = part .. " over " .. hit end
						if f.pickerPart then
							local text = f:GetText() or ""
							said[#said + 1] = text
							if text == "" then bad[#bad + 1] = part .. " says nothing" end
						end
					end
				end
				r:Verdict(#bad == 0, ("%s's row: %s shown and clear, its pickers say %s (%s)"):format(place,
					table.concat(parts, ", "), table.concat(said, " / "), #bad > 0 and table.concat(bad, "; ") or "ok"))
			end
			ScrollTo(nil)
			do
				local walk = ns.rangeLookTests and ns.rangeLookTests[1]
				local hits = walk and r:Overlaps(walk, panel) or { "no walk Test" }
				r:Verdict(walk ~= nil and walk:IsVisible() and #hits == 0 and #ns.rangeLookTests == 1,
					("the walk Test by the preview's Pause: shown, clear; %d Tests on the page (over: %s)"):format(
					ns.rangeLookTests and #ns.rangeLookTests or 0, #hits > 0 and table.concat(hits, ", ") or "none"))
				-- (How far it scrolls now: ~1000 px with Under you's editor before.)
				local canvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Range Vision")
				local range = canvas and canvas.scroll and canvas.scroll:GetVerticalScrollRange()
				r:Log(("the Alerts page scrolls %s px at this window size"):format(tostring(range and math.floor(range + 0.5))))
			end
			r:Shot("Range Vision > Alerts: the rows", { behind = panel })
			-- Show in: under each row (the pill opens it), and one for all rows; every one on Always
			-- (a new player's).
			do
				local subs = ns.rangePlaceSubs or {}
				local always = 0
				for _, place in ipairs(ns.RANGE_PLACES) do
					local value = ns.GetDB()["rangePlaceAlways" .. place]
					if value == nil then value = ns.DEFAULTS["rangePlaceAlways" .. place] end
					if value == true then always = always + 1 end
				end
				r:Verdict(subs.You and subs.You.pill:IsVisible() and subs.All and always == #ns.RANGE_PLACES,
					("each row has its Show in picker, %d of %d rows on Always"):format(always, #ns.RANGE_PLACES))
				-- (Show in is the row's fourth column: on the row's own line, clear of When and the x.)
				local rowOf = ns.rangePlaceRows.You
				if subs.You and rowOf and rowOf.when and rowOf.copy then
					local hits = {}
					local pl, pr = subs.You.pill:GetLeft(), subs.You.pill:GetRight()
					for name, other in pairs({ when = rowOf.when, x = rowOf.copy, look = rowOf.look, range = rowOf.range }) do
						local l, rt = other:GetLeft(), other:GetRight()
						if not ns.noRealLayout and pl and pr and l and rt and l < pr - 1 and rt > pl + 1 then hits[#hits + 1] = name end
					end
					local same = ns.noRealLayout or math.abs((subs.You.pill:GetTop() or 0) - (rowOf.when:GetTop() or 0)) < 4
					r:Verdict(#hits == 0 and same, ("Show in on You's own line, clear of Look, Range, When and the x: %d overlaps"):format(#hits))
				end
				if subs.You and subs.All then
					subs.You.pill:Click()
					subs.All.pill:Click()
					r:Sleep(0.4)
					r:Verdict(subs.You.drawer and subs.You.drawer:IsVisible() and subs.All.drawer and subs.All.drawer:IsVisible(),
						"Show in opened under Under you and under All rows")
					ScrollTo(subs.All.pill)
					r:Shot("Range Vision: a row's Show in and All rows' open", { behind = panel })
					subs.You.pill:Click()
					subs.All.pill:Click()
					r:Sleep(0.3)
					ScrollTo(nil)
				end
			end
			-- Each picker opens its popup: shown under (or over) it, inside the
			-- window, its buttons clear of each other, pictures drawn; then closed
			-- each way in turn: its picker again (look), Esc with the window kept
			-- (range), its picker hidden by the Show in tab (when).
			local names = { You = "Under you", Self = "Self highlight", Plate = "Nameplate", Edge = "Screen edge",
				Camera = "Camera", Click = "Click" }
			local function Inside(f, root)
				if ns.noRealLayout then return true end -- (offline: no layout to judge, as r:Overlaps)
				local s, rs = f:GetEffectiveScale(), root:GetEffectiveScale()
				local l, rt, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
				local l2, r2, t2, b2 = root:GetLeft(), root:GetRight(), root:GetTop(), root:GetBottom()
				if not (l and rt and t and b and l2 and r2 and t2 and b2) then return false end
				return l * s >= l2 * rs - 1 and rt * s <= r2 * rs + 1 and t * s <= t2 * rs + 1 and b * s >= b2 * rs - 1
			end
			local function Buttons(pop)
				local list = {}
				local function Collect(f)
					for _, child in ipairs({ f:GetChildren() }) do
						if child:IsVisible() then
							if child:GetObjectType() == "Button" then list[#list + 1] = child else Collect(child) end
						end
					end
				end
				if pop and pop.pane then Collect(pop.pane) end
				return list
			end
			local SHOTS = { ["You:look"] = true, ["You:range"] = true, ["You:when"] = true, ["Self:look"] = true,
				["Click:look"] = true, ["Click:when"] = true }
			for _, place in ipairs(ns.RANGE_PLACES) do
				for _, part in ipairs({ "look", "range", "when" }) do
					local picker = rows[place] and rows[place][part]
					if not picker then
						r:Fail(("%s's %s picker: missing"):format(place, part))
					elseif not picker:IsEnabled() then
						r:Log(("  %s's %s picker greyed (its look None): not opened"):format(place, part))
					else
						ScrollTo(picker)
						r:Sleep(0.1) -- (the page's scroll range follows a layout a frame later: again, now it's long enough)
						ScrollTo(picker)
						r:Sleep(0.05)
						picker:Click()
						r:Sleep(0.3)
						local pop = ns.rangePlacePopup
						local open = pop ~= nil and pop:IsVisible() and pop.anchor == picker
						local buttons, hits, blank, spill = Buttons(pop), {}, {}, {}
						for _, b in ipairs(open and buttons or {}) do
							for _, hit in ipairs(r:Overlaps(b, pop)) do hits[#hits + 1] = tostring(b:GetText()) .. " over " .. hit end
							if b.scene and b.lookValue ~= "none" and not b.scene.drew then blank[#blank + 1] = tostring(b:GetText()) end
							if b.pic and b.pic:IsShown() and not b.pic:GetTexture() then blank[#blank + 1] = tostring(b:GetText()) end
							-- (The Auto and Melee words inside their icon: "Melee" ran onto the
							-- next icon at 32 px, run q449a's shots; 38 px since.)
							local tag = b.tag
							local text = tag and tag:GetText() or ""
							if text ~= "" and (tag:GetStringWidth() or 0) > (b:GetWidth() or 0) - 2 then spill[#spill + 1] = text end
							-- (The When buttons' words placed: in Menu Lab's first drawing they
							-- had none, never anchored.)
							if b.whenValue and not (b.words and b.words:GetLeft() and (b.words:GetText() or "") ~= "") then
								blank[#blank + 1] = "When " .. b.whenValue .. " no words"
							end
						end
						local want = part == "when" and (place == "Click" and 3 or 6) or part == "look" and #(picker.tileItems or {}) or 2
						-- (Above the page's scroll view's bottom: Click's popup sat over
						-- the window's Close button, q825a's shot.)
						local view = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Range Vision")
						view = view and view.scroll
						local pb, vb = pop and pop:GetBottom(), view and view:GetBottom()
						local clearBottom = ns.noRealLayout or not open or not (pb and vb)
							or pb * pop:GetEffectiveScale() >= vb * view:GetEffectiveScale() - 1
						r:Verdict(clearBottom, ("%s's %s popup: above the page's bottom, clear of the window's buttons (%s, %s)")
							:format(place, part, tostring(pb and math.floor(pb)), tostring(vb and math.floor(vb))))
						r:Verdict(open and Inside(pop, panel) and #buttons >= want and #hits == 0 and #spill == 0,
							("%s's %s popup: open %s, inside the window %s, %d buttons (%d at least), clear (over: %s; words past: %s; picker %s..%s in view %s..%s, scrolled %s of %s)")
							:format(place, part, tostring(open), tostring(open and Inside(pop, panel)), #buttons, want,
							#hits > 0 and table.concat(hits, ", ") or "none", #spill > 0 and table.concat(spill, ", ") or "none",
							tostring(picker:GetTop() and math.floor(picker:GetTop())), tostring(picker:GetBottom() and math.floor(picker:GetBottom())),
							tostring(view and view:GetTop() and math.floor(view:GetTop())), tostring(view and view:GetBottom() and math.floor(view:GetBottom())),
							tostring(view and view.GetVerticalScroll and math.floor(view:GetVerticalScroll())), tostring(view and view.GetVerticalScrollRange and math.floor(view:GetVerticalScrollRange()))))
						r:Verdict(#blank == 0, ("%s's %s popup: pictures drawn and words placed (blank: %s)"):format(place, part,
							#blank > 0 and table.concat(blank, ", ") or "none"))
						if SHOTS[place .. ":" .. part] then r:Shot(("Range Vision > %s's %s popup"):format(names[place], part)) end
						-- Closed: look by its picker again, range by Esc (the window stays),
						-- when by its tab hidden.
						local windowWas = panel:IsShown()
						if part == "look" then
							picker:Click()
						elseif part == "range" then
							local key = pop and pop:GetScript("OnKeyDown")
							if key then key(pop, "ESCAPE") end
						else
							picker:Click()
						end
						r:Sleep(0.2)
						local how = part == "range" and "Esc" or "its picker again"
						r:Verdict(not (pop and pop:IsShown()) and panel:IsShown() == windowWas,
							("%s's %s popup closed by %s, the window as it was (shown %s)"):format(place, part, how, tostring(windowWas)))
						ScrollTo(nil)
					end
				end
			end
			-- Open exactly while its picker's in view: scrolled to the bottom, the
			-- Click row's popup open only while that row still shows.
			do
				local picker = rows.Click and rows.Click.look
				local canvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Range Vision")
				if picker and canvas and canvas.scroll then
					-- (Rows, 2026-12-18: Click is far down the page now, a line each and a Show in line
					-- under it: scrolled to its row to open it, then back to the top, where it is out of view.)
					ScrollTo(picker)
					r:Sleep(0.1)
					picker:Click()
					r:Sleep(0.2)
					canvas.scroll:SetVerticalScroll(0)
					r:Sleep(0.2)
					local pop = ns.rangePlacePopup
					local top, bottom = picker:GetTop(), picker:GetBottom()
					local inView = top and bottom and bottom >= canvas.scroll:GetBottom() - 1 and top <= canvas.scroll:GetTop() + 1
					r:Verdict((pop and pop:IsShown() or false) == (inView and true or false),
						("scrolled back to the top: Click's popup open %s, its picker in view %s"):format(
						tostring(pop and pop:IsShown()), tostring(inView)))
					if ns.rangePlaceClose then ns.rangePlaceClose() end
					ScrollTo(nil)
				end
			end
			-- Pointers: the plate's Arrows tile (the popup stays, its swatches
			-- under it), then its Pointers swatch (closed): two clicks, nothing hid
			-- on the Style page now.
			do
				r:Set("rangeLookPlate", "none")
				r:Set("rangeLookArrowsArt", ns.DEFAULTS.rangeLookArrowsArt)
				if ns.RefreshOptions then ns.RefreshOptions() end
				local pop = ns.rangePlaceOpen and ns.rangePlaceOpen("Plate", "look")
				r:Sleep(0.2)
				local arrows
				for _, tile in ipairs(ns.rangePlaceTiles and ns.rangePlaceTiles.Plate or {}) do
					if tile.lookValue == "arrows" then arrows = tile end
				end
				r:Verdict(arrows ~= nil and arrows:IsVisible() and arrows:IsEnabled(), "the plate's Arrows tile: there and clickable")
				if arrows then arrows:Click() end
				r:Sleep(0.2)
				local pointers
				for _, swatch in ipairs(ns.rangePlaceSwatches and ns.rangePlaceSwatches.Plate
					and ns.rangePlaceSwatches.Plate.arrows or {}) do
					if swatch.value == "arrows|pointers" then pointers = swatch end
				end
				r:Verdict(pop ~= nil and pop:IsShown() and pointers ~= nil and pointers:IsVisible(),
					"Arrows picked: the popup still open, its Pointers swatch shown")
				r:Shot("Range Vision > Nameplate: Arrows picked, its arts")
				if pointers then pointers:Click() end
				r:Sleep(0.2)
				local said = rows.Plate and rows.Plate.look and rows.Plate.look:GetText() or "?"
				r:Verdict(ns.db.rangeLookPlate == "arrows" and ns.db.rangeLookArrowsArt == "pointers"
					and not (pop and pop:IsShown()) and said:find("Pointers", 1, true) ~= nil,
					("the Pointers swatch: Arrows on the plate, its art Pointers, closed, its picker says %q (%s, %s)"):format(
					said, tostring(ns.db.rangeLookPlate), tostring(ns.db.rangeLookArrowsArt)))
				-- Its Coming in button and Melee icon, a popup each, the row's
				-- pickers saying so (both put back after: r:Set first).
				local spellKey = ns.RangeHintSpellKey and ns.RangeHintSpellKey("Plate")
				r:Set("rangePlaceWhenPlate", "out")
				if spellKey then r:Set(spellKey, "auto") end
				if ns.RefreshOptions then ns.RefreshOptions() end
				if ns.rangePlaceOpen then ns.rangePlaceOpen("Plate", "when") end
				r:Sleep(0.2)
				for _, pill in ipairs(ns.rangePlaceWhens and ns.rangePlaceWhens.Plate or {}) do
					if pill.whenValue == "arrive" then pill:Click() end
				end
				r:Sleep(0.2)
				if ns.rangePlaceOpen then ns.rangePlaceOpen("Plate", "range") end
				r:Sleep(0.2)
				local strip = ns.rangePlaceSpells and ns.rangePlaceSpells.Plate
				for _, b in ipairs(strip and rawget(strip, "buttons") or {}) do
					if b.entry and b.entry.value == "melee" and b:IsEnabled() then b:Click() break end
				end
				r:Sleep(0.2)
				local when = rows.Plate and rows.Plate.when and rows.Plate.when:GetText() or "?"
				local range = rows.Plate and rows.Plate.range and rows.Plate.range:GetText() or "?"
				local pop2 = ns.rangePlacePopup
				r:Verdict(ns.db.rangePlaceWhenPlate == "arrive" and spellKey ~= nil and ns.db[spellKey] == "melee"
					and not (pop2 and pop2:IsShown()) and range:find("Melee", 1, true) ~= nil and when ~= "-",
					("Nameplate's Coming in and Melee: picked, closed, its pickers say %q and %q (%s, %s)"):format(when, range,
					tostring(ns.db.rangePlaceWhenPlate), tostring(spellKey and ns.db[spellKey])))
				r:Shot("Range Vision > Nameplate: Pointers, Melee, Coming in", { behind = panel })
			end
			-- Search finds "Arrows: Pointers" (in no popup on the page: its stand-in)
			-- and opens the plate's Look popup on it.
			do
				local canvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Range Vision")
				local entries = canvas and ns.BuildSearchIndex and ns.BuildSearchIndex({ { canvas = canvas,
					key = "Range Vision", name = "Range Vision" } }) or {}
				local hit
				for _, entry in ipairs(entries) do if entry.text == "Arrows: Pointers" then hit = entry end end
				if hit and ns.ShowSearchMatch then ns.ShowSearchMatch(hit, true) end
				r:Sleep(1.5)
				local pop = ns.rangePlacePopup
				r:Verdict(hit ~= nil and pop ~= nil and pop:IsShown() and pop.anchor == (rows.Plate and rows.Plate.look),
					("search: \"Arrows: Pointers\" found %s, the plate's Look popup open %s"):format(tostring(hit ~= nil),
					tostring(pop and pop:IsShown() and pop.anchor == (rows.Plate and rows.Plate.look))))
				r:Shot("Range Vision: search found Pointers")
				if ns.rangePlaceClose then ns.rangePlaceClose() end
				ScrollTo(nil)
			end
			-- Click's row like the others since 2026-12-12 (the user: "range vision
			-- Click needs an option for when", "i dont like the click ring being in
			-- the row"): no ring tick, no Test of its own; its Look None greys its
			-- Range and When, Ring (the ring alone) lights them.
			do
				local row = rows.Click or {}
				r:Verdict(row.ring == nil and row.test == nil, "Click's row: no ring tick, no Test of its own")
				for _, look in ipairs({ "none", "ring" }) do
					r:Set("rangeLookClick", look)
					if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
					if ns.RefreshOptions then ns.RefreshOptions() end
					r:Sleep(0.2)
					local lit, says = look ~= "none", {}
					for _, part in ipairs({ "look", "range", "when" }) do says[#says + 1] = row[part] and row[part]:GetText() or "?" end
					r:Verdict(row.range ~= nil and row.when ~= nil and (row.range:IsEnabled() and true or false) == lit
						and (row.when:IsEnabled() and true or false) == lit and (says[3] == "-") == not lit,
						("Click's Look %s: its Range and When %s (%s)"):format(look, lit and "lit" or "greyed", table.concat(says, " / ")))
					ScrollTo(row.look)
					r:Shot("Range Vision > Alerts: Click's Look " .. look, { behind = panel })
				end
			end
			if ns.rangePlaceClose then ns.rangePlaceClose() end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
		end },
		-- (2026-12-12, the user: "some of the under you icons for range vision
		-- look a little cheap", "also this ripple looks a bit cheap". The tiles'
		-- scenes with the game's real art, and the new ripple on the real
		-- character: offline has only stand-ins for the game's art, no sizes.)
		{ key = "pictures", title = "the Look tiles' scenes, the small icons, and the new ripple",
			proven = "qa519 2026-12-12 11/11, 0 errors",
			handsOff = true, seconds = 35, run = function(r)
			local RL = ns.RangeLooks
			if not (RL and RL.frames and ns.MakeRangeLookScene and ns.OpenOptions) then
				return r:Fail(("missing: looks %s, scenes %s, OpenOptions %s"):format(tostring(RL ~= nil),
					tostring(ns.MakeRangeLookScene ~= nil), tostring(ns.OpenOptions ~= nil)))
			end
			r:Set("handleRangeHint", true)
			RowsAsNew(r)
			for _, look in ipairs({ "March", "Halo", "Brackets", "Arrows", "Beacon" }) do
				r:Set("rangeLook" .. look .. "Art", ns.DEFAULTS["rangeLook" .. look .. "Art"])
			end
			for _, field in ipairs({ "Size", "Line", "Length", "Rings", "Alpha" }) do
				r:Set("rangeLookRippleYou" .. field, ns.DEFAULTS["rangeLookRippleYou" .. field])
			end
			-- Each game art's own size (the scenes keep its proportions by it).
			local sizes = {}
			for _, name in ipairs({ "tutorial", "cursor", "waypoint", "pageup", "target", "select", "swirl", "ping", "glow",
				"spinner", "bold", "ornate", "arrows", "pointers", "ring", "diamond", "arrow", "circle" }) do
				local art = ns.RangeLookGameArt(name)
				sizes[#sizes + 1] = art and ("%s %.0fx%.0f"):format(name, art.w, art.h) or (name .. " missing")
			end
			r:Log("game art sizes: " .. table.concat(sizes, ", "))
			-- (a) The tiles: every piece drawn, inside its tile, above its words.
			-- (The pickers exist only once the page is made, as it opens: asked
			-- before, the whole step skipped, run qf45f.)
			local opened, whyNot = pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			if not ns.rangePlaceOpen then
				return r:Fail(("the page opened (%s %s) but has no pickers"):format(tostring(opened), tostring(whyNot)))
			end
			if ns.rangeVisionPickTab then ns.rangeVisionPickTab(1) end
			r:Sleep(0.3)
			local function Judge(place)
				local drawn, bad = 0, {}
				for _, tile in ipairs(ns.rangePlaceTiles and ns.rangePlaceTiles[place] or {}) do
					local scene = tile.scene
					if tile.lookValue ~= "none" then
						if not (scene and scene.drew) then
							bad[#bad + 1] = tile.lookValue .. " nothing drawn"
						else
							drawn = drawn + 1
							local wordsTop = (tile:GetBottom() or 0) + 15 + (tile.words:GetStringHeight() or 0) / 2
							for _, list in ipairs({ scene.ours, scene.game }) do
								-- (Ours: up to 8 px of empty room round the shape.)
								local slack = list == scene.ours and 9 or 1
								for n = 1, list.used do
									local t = list[n]
									if not t:GetTexture() then bad[#bad + 1] = tile.lookValue .. " a blank piece" end
									if t:GetLeft() < tile:GetLeft() or t:GetRight() > tile:GetRight() or t:GetTop() > tile:GetTop() + slack
										or t:GetBottom() < wordsTop - slack then
										bad[#bad + 1] = ("%s piece %d past its room"):format(tile.lookValue, n)
									end
								end
							end
						end
					end
				end
				r:Verdict(drawn > 0 and #bad == 0, ("%s's tiles: %d scenes drawn, each in its room (%s)"):format(place, drawn,
					#bad > 0 and table.concat(bad, ", ") or "ok"))
			end
			for _, case in ipairs({ { "You", "march" }, { "You", "halo" }, { "Plate", "brackets" }, { "Plate", "beacon" } }) do
				local place, look = case[1], case[2]
				r:Set(place == "You" and "rangeLookYou" or "rangeLookPlate", look)
				if ns.RefreshOptions then ns.RefreshOptions() end
				local pop = ns.rangePlaceOpen(place, "look")
				r:Sleep(0.3)
				r:Verdict(pop ~= nil and pop:IsShown(), ("%s's Look popup open, %s picked"):format(place, look))
				Judge(place)
				r:Shot(("%s's Look popup, %s picked: its tiles and its arts"):format(place, look))
				ns.rangePlaceClose()
			end
			-- The closed button's small icon: the two made for it.
			for _, look in ipairs({ "reticle", "ripple" }) do
				r:Set("rangeLookYou", look)
				if ns.RefreshOptions then ns.RefreshOptions() end
				r:Sleep(0.2)
				local button = ns.rangePlaceRows and ns.rangePlaceRows.You and ns.rangePlaceRows.You.look
				r:Verdict(button ~= nil and button.pic:IsVisible() and button.pic:GetTexture() ~= nil,
					("the closed button's %s icon shown (%s)"):format(look, tostring(button and button.pic:GetTexture())))
				r:Shot(("Under you's button, closed: the small %s icon"):format(look))
			end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
			r:Sleep(0.5)
			-- (b) The ripple on your character, the Test held 2 steps out, slowed 4
			-- times so a shot lands with all three rings up. No target needed.
			RL.SlowOneShots(4)
			ns.RangeLooksRefresh()
			RL.Test(true, 2)
			local most, order, blank = 0, true, false
			local watcher = CreateFrame("Frame")
			watcher:SetScript("OnUpdate", function()
				local rings, lit = RL.frames.ringsYou, 0
				for i, t in ipairs(rings) do
					if t:GetAlpha() > 0.02 then
						lit = lit + 1
						if not t:GetTexture() then blank = true end
						if i > 1 and rings[i - 1]:GetAlpha() > 0.02 and t:GetWidth() >= rings[i - 1]:GetWidth() then order = false end
					end
				end
				most = math.max(most, lit)
			end)
			r:Sleep(1.2)
			r:Shot("the new ripple under you, slowed 4x: early to mid")
			r:Sleep(1)
			r:Shot("the new ripple under you, slowed 4x: later")
			r:Sleep(1)
			watcher:SetScript("OnUpdate", nil)
			RL.Test(false)
			RL.SlowOneShots(1)
			r:Verdict(most == 3 and order and not blank,
				("the ripple: three rings up at once (%d), each inside the last %s, its art loaded %s"):format(most,
				tostring(order), tostring(not blank)))
		end },
		-- (2026-12-12, the user: "27 looks really cheap", the trails and the
		-- reticle too: lines of light in place of beveled gold. The art on the
		-- real ground, each held still for its shot: the trails and the reticle
		-- three steps out, the ring where you click, the line's landing.)
		{ key = "lightmarks", title = "the redrawn trails, reticle and click rings, a shot each",
			proven = "q97ab 2026-12-12 7/7, 0 errors", handsOff = true, seconds = 30,
			run = function(r)
			local RL = ns.RangeLooks
			if not (RL and RL.frames and RL.ClickTest) then return r:Fail("Visions/RangeLooks.lua not loaded") end
			r:Set("handleRangeHint", true)
			RowsAsNew(r)
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			for _, key in ipairs({ "rangeLookTrailSize", "rangeLookTrailMost", "rangeLookTrailSpacing", "rangeLookTrailRise",
				"rangeLookTrailAlpha", "rangeLookReticleSize", "rangeLookReticleLine", "rangeLookReticleMost",
				"rangeLookReticleAlpha", "rangeLookClickSize", "rangeLookClickAlpha", "rangeLookClickSpeed",
				"rangeLookClickRing", "rangeLookClickRingSize", "rangeLookClickRingAlpha", "rangeLookClickRingLength" }) do
				r:Set(key, ns.DEFAULTS[key])
			end
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			local F = RL.frames
			local function Up(list)
				local n = 0
				for _, t in ipairs(list) do
					if t:IsVisible() and t:GetAlpha() > 0.3 and t:GetTexture() and t.rim:GetTexture() then n = n + 1 end
				end
				return n
			end
			for _, case in ipairs({ { "trail:dots", "dots", F.pips, 3 }, { "trail:chevrons", "chevrons", F.pips, 3 },
				{ "reticle", "reticle", { F.retHooks[1], F.retHooks[2], F.retDot, F.retRows[1], F.retRows[2] }, 5 } }) do
				r:Set("rangeLookYou", case[1])
				ns.RangeLooksRefresh()
				RL.Test(true, 3)
				r:Sleep(1.2)
				local up = Up(case[3])
				r:Verdict(up == case[4], ("%s: %d of %d pieces up, both layers loaded"):format(case[2], up, case[4]))
				r:Shot("the new " .. case[2] .. ", three steps out")
				RL.Test(false)
			end
			r:Set("rangeLookYou", "none")
			r:Set("rangeLookClick", "tracer")
			ns.RangeLooksRefresh()
			RL.Test(true, 3)
			-- (Each click held at one age: the ring's 0.15 s, of a 0.6 s Length so a slow
			-- frame can't run it out; the landing's 0.12 s in.)
			r:Set("rangeLookClickRingLength", 0.6)
			ns.RangeLooksRefresh()
			local landing = false
			local pin = CreateFrame("Frame")
			pin:SetScript("OnUpdate", function()
				local click = RL.ClickState()
				if click then
					click.age = not landing and 0.15 or click.way and ns.DEFAULTS.rangeLookClickSpeed * click.way + 0.12 or 0
				end
			end)
			local drew = RL.ClickTest(false)
			r:Sleep(0.3)
			r:Verdict(drew and Up({ F.clickRing }) == 1, ("the ring where you click: up, both layers loaded (%.2f, %.0f px)"):format(
				F.clickRing:GetAlpha(), F.clickRing:GetWidth()))
			r:Shot("the new ring where you click (held)")
			for _, shape in ipairs({ "tracer", "bolt" }) do
				r:Set("rangeLookClick", shape)
				ns.RangeLooksRefresh()
				landing = true
				if not RL.ClickState() then RL.ClickTest(false) end
				r:Sleep(0.3)
				local w, h = F.clickHit:GetWidth(), F.clickHit:GetHeight()
				r:Verdict(Up({ F.clickHit }) == 1 and math.abs(h / math.max(1, w) - 0.36) < 0.02,
					("%s's landing ring: up, lying flat (%.0f x %.0f px)"):format(shape, w, h))
				r:Shot(shape .. "'s new landing ring (held)")
			end
			pin:SetScript("OnUpdate", nil)
			RL.Test(false)
			r:Sleep(1.2)
			r:Verdict(RL.ClicksInFlight() == 0 and F.clickHit:GetAlpha() == 0 and F.clickRing:GetAlpha() == 0,
				"let go: both rings gone")
		end },
		{ key = "rangelooks", title = "the looks: menu tabs, then each group on a mob", run = function(r)
			local RL, RH = ns.RangeLooks, ns.RangeHint
			if not (RL and RH and ns.RANGE_LOOK_CHOICES) then return r:Fail("Visions/RangeLooks.lua not loaded") end
			-- (The user, 2026-12-03: "keep the corner option and remove the rest":
			-- the Nameplate list None or Lock-on brackets, no nameplate ripple tick,
			-- no style page for the removed looks.)
			do
				local plateList, left = "?", {}
				for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do
					if c.key == "rangeLookPlate" then plateList = table.concat(c.list, ",") end
				end
				for _, t in ipairs(ns.RANGE_LOOK_TICKS) do if t.tab == 2 then left[#left + 1] = t.key end end
				local GONE = { rangeLookHang = true, rangeLookUnderline = true, rangeLookNameWarm = true, rangeLookDim = true,
					rangeLookRippleMob = true }
				for _, each in ipairs(ns.RANGE_LOOK_ORDER or {}) do if GONE[each[1]] then left[#left + 1] = each[1] end end
				-- (Arrows and Beacon added since (c6362f8b's beacon): None and the
				-- brackets first, none of the removed looks back.)
				r:Verdict(plateList:find("^none,brackets") ~= nil and #left == 0,
					("the Nameplate tab: None and Lock-on brackets first, no removed look back (%s%s)"):format(
					plateList, #left > 0 and ("; still there: " .. table.concat(left, ", ")) or ""))
			end
			-- (One look per tab since 2026-12-02: each tab's list a setting, the
			-- in-range ticks theirs. Use: a look picked (or a tick on), through
			-- r:Set so it's put back; AllOff: every list None, every tick off.)
			-- (Trimmed 2026-12-05, the user's notes: the Mark, Arc of dots, Warm
			-- edge, Focus pull, Top edge and One edge flash gone; Ripple one of
			-- Under you's choices, Vignette new. Home: Under you's default, a
			-- trail of chevrons, the Mark's place.)
			local LIST_OF = {
				rangeLookTrail = { "rangeLookYou", "trail:dots" }, rangeLookRippleYou = { "rangeLookYou", "ripple" },
				rangeLookBrackets = { "rangeLookPlate", "brackets" },
				rangeLookVignette = { "rangeLookEdge", "vignette" }, rangeLookLetterbox = { "rangeLookEdge", "letterbox" },
				rangeLookBreathe = { "rangeLookCamera", "breathe" }, rangeLookLean = { "rangeLookCamera", "lean" },
			}
			local function Use(key, value)
				local list = LIST_OF[key]
				if list then r:Set(list[1], value or list[2]) else r:Set(key, value == nil and true or value) end
			end
			local function AllOff()
				for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
				for _, t in ipairs(ns.RANGE_LOOK_TICKS) do r:Set(t.key, false) end
			end
			local function Home() r:Set("rangeLookYou", ns.DEFAULTS.rangeLookYou) end
			r:Set("handleRangeHint", true)
			AllOff()
			Home()
			-- (Each row on Auto too: the rows step leaves the plate on Melee, and a
			-- character with no melee spell then has no steps: the brackets drew
			-- nothing, k=0, q825a.)
			RowsAsNew(r, "auto")
			-- The menu: each row's looks, its controls clear of everything else.
			-- (Reworked 2026-12-02 after the user's five points: new intro, a Test
			-- button on each tab, Move it in Edit Mode on Under you, the trail's
			-- Shape on its own row, Ripple labels.)
			-- (One list per tab since 2026-12-02. Its section headings: the
			-- sections step, hands off.)
			-- (Proven q6def 2026-12-02: 4 tabs of lists clear, Test buttons, Stop
			-- then Test. Run again since 2026-12-05: Screen edge's list and the
			-- Click tab's Line list are new.)
			do
			pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			local panel = _G.SettingsPanel or UIParent
			local rows = ns.rangePlaceRows
			r:Verdict(rows ~= nil and ns.rangePlaceOpen ~= nil, "the page has its rows")
			-- (Each row's layout: the rows step, since 2026-12-11's pickers.)
			if rows then
				-- The walk Test (by the preview's Pause), clicked as you click it: Stop
				-- while it plays, Test again by itself at its end.
				local test = ns.rangeLookTests and ns.rangeLookTests[1]
				if test then
					Use("rangeLookTrail")
					test:Click()
					r:Sleep(0.3)
					r:Verdict(test:GetText() == "Stop", "Test reads Stop while it plays (" .. tostring(test:GetText()) .. ")")
					r:Shot("Test playing with Settings open: three steps out", { behind = panel })
					r:Sleep(7)
					r:Verdict(test:GetText() == "Test", "Test back by itself at the end (" .. tostring(test:GetText()) .. ")")
					Home()
				end
			end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
			r:Sleep(0.5)
			end

			-- One look under you at a time (the user, 2026-12-02): Under you's list,
			-- set as you set it, two of its looks never both on. (Proven q6def
			-- 2026-12-02 with the Mark and the trail; since 2026-12-05 the Mark is
			-- gone and the ripple one of the list's choices: the trail and the
			-- ripple, run again.)
			do
				pcall(ns.OpenOptions, "Range Vision")
				r:Sleep(0.8)
				local list = ns.rangePlaceRows and ns.rangePlaceRows.You and ns.rangePlaceRows.You.look
				r:Verdict(list ~= nil and list:IsVisible() and list.rangeLookChoice == "rangeLookYou",
					"Under you: one Look picker on its row")
				Use("rangeLookTrail", "trail:chevrons")
				if ns.RefreshOptions then pcall(ns.RefreshOptions) end
				r:Sleep(0.3)
				r:Verdict(RL.On("rangeLookTrail") and not RL.On("rangeLookRippleYou"), "the trail picked: the ripple off")
				r:Shot("Under you: Trail of chevrons picked", { behind = _G.SettingsPanel })
				Use("rangeLookRippleYou")
				r:Verdict(RL.On("rangeLookRippleYou") and not RL.On("rangeLookTrail"), "the ripple picked: the trail off")
				Home()
				if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
				r:Sleep(0.5)
			end

			-- Test with CineMode ON, out of a fight: Range Hint's Show in has it in
			-- fights only to start with, so its row is down; Test must bring it up
			-- while it plays (Frames.lua's fade asks ns.RangeHintTesting) and let
			-- it go after. (The user, 2026-12-02: a Test checked with CineMode off
			-- only is a bad test.)
			-- (Range Vision's own row since 2026-12-02: the mark hidden by ns.RangeVisionHere, not CineMode's fade.)
			-- (The trail under you now replaces the chevron.)
			-- (Proven q43e7 2026-12-02: row down first, 1.00 in Test, 3 marks, 0.00
			-- after. Run again since 2026-12-05: the trail's Most has a start of its own (3 since 2026-12-12), so
			-- its marks are as many as Most says, not 3.)
			do
				r.cineAllowed = true
				Use("rangeLookTrail")
				local most = math.floor((tonumber(ns.RangeLookStyle("Trail", "Most")) or 1) + 0.5)
				if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
					_G.Cinematic_ToggleCineMode()
					r:Log("CineMode turned ON by the test")
				end
				r:Sleep(2.5)
				local you = RL.frames.you
				local function Up()
					return ns.RangeVisionHere() and you:IsVisible() and you:GetEffectiveAlpha() or 0
				end
				local function Pips()
					local n = 0
					for _, t in ipairs(RL.frames.pips) do if t:IsVisible() and t:GetAlpha() > 0.5 then n = n + 1 end end
					return n
				end
				-- (Run q6def: in Stormwind its row already said "here" before the
				-- Test (1.00), so the check proved nothing and passed anyway. Its
				-- row's ticks logged, and every place tick of it taken off for the
				-- check (put back after), so the row is down to start with.)
				-- (Under you's own row since 2026-12-11, Always to start with:
				-- RowsAsNew above, so it's taken down here.)
				local ROW = ns.RANGE_PLACE_ROW.You
				local ticked = {}
				local LISTS = { "worldShow", "cityShow", "instanceShow", "bgShow", "groupShow", "quietShow", "camShow",
					"calmShow", "enemyShow", "friendlyShow" }
				for _, list in ipairs(LISTS) do
					if type(ns.db[list]) == "table" and ns.db[list][ROW] then ticked[#ticked + 1] = list end
				end
				r:Log(("its row before: says here %s, Always %s, ticked in: %s, target %s"):format(tostring(RowSays("You")),
					tostring(ns.db.rangePlaceAlwaysYou), #ticked > 0 and table.concat(ticked, ", ") or "none",
					tostring(UnitExists("target"))))
				if RowSays("You") then
					r:Set("rangePlaceAlwaysYou", false)
					for _, list in ipairs(ticked) do
						local copy = {}
						for k, v in pairs(ns.db[list]) do copy[k] = v end
						copy[ROW] = nil
						r:Set(list, copy)
					end
					r:Sleep(0.6)
					r:Log("its row after taking its place ticks off: says here " .. tostring(RowSays("You")))
				end
				local before = Up()
				r:Log(("CineMode %s, in a fight %s, Range Vision's mark before the Test: %.2f"):format(
					tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(InCombatLockdown()), before))
				r:Verdict(before < 0.1 or InCombatLockdown(), ("before the Test: its row down, nothing under you (%.2f)"):format(before))
				RL.Test(true)
				r:Sleep(1.2)
				local during, pips = Up(), Pips()
				r:Verdict(during > 0.5, ("CineMode on: Test brings the row up (%.2f, was %.2f)"):format(during, before))
				r:Verdict(pips >= math.min(2, most), ("CineMode on: the trail shows under you (%d marks, Most %d)"):format(
					pips, most))
				r:Shot("CineMode on, Test playing: the trail under you")
				r:Sleep(7)
				local after = Up()
				r:Verdict(not RL.Testing() and (InCombatLockdown() or after < 0.1),
					("after the Test: the row back as Show in has it (%.2f)"):format(after))
				if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
					_G.Cinematic_ToggleCineMode()
					r:Log("CineMode turned off again by the test")
				end
				r.cineAllowed = nil
				Home()
			end

			-- (Every look on a mob and the camera: seen right by run qdac2. The
			-- two-layer art, 2026-12-03, put the groups with art back: trail,
			-- ripples, brackets, hanging dots, underline, and the click ring.)
			r:WaitFor("Target a mob in front of you (don't attack). Enemy nameplates on.", {
				check = function()
					return UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target") ~= nil and "ok"
				end,
			})
			local groups = {
				-- (proven: seen right in that run's shots; a plain run leaves it out, full runs it.)
				-- (One look per tab since 2026-12-02: each group one per tab, plus its in-range tick.)
				-- (Proven qa927 2026-12-03: trail, ripple, three chevrons, rims. Run
				-- again since 2026-12-05: the ripple a choice of its own that pulses
				-- while out, the trail's Most 3 to start with (2026-12-12; the dots group sets 3
				-- to see a trail; the chevrons group as a player gets it), the arc gone.)
				{ "under you: trail of dots", { "rangeLookTrail" }, function()
					r:Set("styleGeneral", true)
					r:Set("rangeHintStyle", true)
					r:Set("rangeLookTrailMost", 3)
					Use("rangeLookTrail", "trail:dots")
				end },
				{ "under you: trail of chevrons (as it starts)", { "rangeLookTrail" }, function()
					r:Set("rangeLookTrailMost", ns.DEFAULTS.rangeLookTrailMost)
					Use("rangeLookTrail", "trail:chevrons")
				end },
				{ "under you: ripple", { "rangeLookRippleYou" } },
				-- (The nameplate: Lock-on brackets only since 2026-12-03, the user: "keep the
				-- corner option and remove the rest". Its dots, underline, name, dim and ripple: gone.)
				-- (Proven qf9a3 2026-12-03: only the 8 corner pieces. Run again since
				-- 2026-12-04: the brackets round the level box too.)
				{ "nameplate: brackets", { "rangeLookBrackets" } },
				-- (Screen edge since 2026-12-05: Vignette and Letterbox squeeze only;
				-- Warm edge, Focus pull, Top edge and One edge flash gone. The
				-- letterbox, proven q8eba 2026-12-02 (bars 162 / 54 px), run again:
				-- its edge drawing was rewritten and it takes the mark's color now.)
				{ "edge: vignette", { "rangeLookVignette" } },
				{ "edge: letterbox", { "rangeLookLetterbox" } },
			}
			-- (Run qa5fa: orange screen edges showed in shots where no edge
			-- look was on, and the letterbox bars never showed: each shot now
			-- logs what our layers really are, and CineMode's state.)
			local F = RL.frames
			local function Layers(label)
				local function A(t) return t and t:IsVisible() and ("%.2f"):format(t:GetAlpha()) or "hidden" end
				-- (The vignette's strength is in its vertex color's alpha, not GetAlpha.)
				local function V(t)
					if not (t and t:IsVisible()) then return "hidden" end
					local _, _, _, a = t:GetVertexColor()
					return ("%.2f"):format(a or -1)
				end
				r:Fields(label .. " layers", {
					edgeVisible = function() return F.edge:IsVisible() end,
					edgeAlpha = function() return F.edge:GetEffectiveAlpha() end,
					vignetteCorner = function() return V(F.vignette.topLeft) end,
					vignetteTop = function() return V(F.vignette.top) end,
					barTop = function() return A(F.barTop) end,
					barHeight = function() return F.barTop:GetHeight() end,
					hintAlpha = function() return _G.CinematicRangeHint:GetEffectiveAlpha() end,
					cineMode = function() return ns.IsCineModeOn() end,
				})
			end
			-- (The two-layer pieces on screen: each gold rim shown with its core,
			-- the same alpha, never tinted. Logs how many were lit.)
			local function Rims(label)
				local lit, wrong = 0, {}
				local function Check(name, t)
					if not (t and t.rim and t:IsVisible() and t:GetAlpha() > 0.02) then return end
					lit = lit + 1
					local rim = t.rim
					local cr, cg, cb = rim:GetVertexColor()
					if not rim:IsVisible() or not rim:GetTexture() or math.abs(rim:GetAlpha() - t:GetAlpha()) > 0.01
						or cr < 0.99 or cg < 0.99 or cb < 0.99 then
						wrong[#wrong + 1] = ("%s (rim %s a=%.2f core a=%.2f)"):format(name, tostring(rim:GetTexture()),
							rim:GetAlpha(), t:GetAlpha())
					end
				end
				for _, list in ipairs({ { "pip", F.pips }, { "ringYou", F.ringsYou }, { "corner", F.corners } }) do
					for i, t in ipairs(list[2]) do Check(list[1] .. i, t) end
				end
				Check("clickRing", F.clickRing)
				r:Verdict(#wrong == 0, ("%s: %d piece(s) lit, each with its gold rim%s"):format(label, lit,
					#wrong > 0 and (": wrong " .. table.concat(wrong, "; ")) or ""))
			end
			RL.SlowOneShots(5) -- (a paced shot waits 1.5 s: the ripples and flash last 4-4.5 s here)
			for _, group in ipairs(groups) do
				if not (group.proven and r:Proven(group.proven)) then
				AllOff()
				if group[3] then group[3]() end
				for _, key in ipairs(group[2]) do
					-- (A trail's shape set by the group's own first step: kept.)
					if not (key == "rangeLookTrail" and group[3]) then Use(key) end
				end
				ns.RangeLooksRefresh()
				r:Prompt("Hands off: " .. group[1], nil, 8, nil, true)
				RH.FakeSteps(3, 3)
				RH.Fake(false)
				r:Sleep(1)
				local st = RL.State()
				r:Fields(group[1] .. ", 3 of 3", {
					k = function() return st.k end, hung = function() return st.hung end,
					plate = function() return st.plateShown end, edge = function() return st.edgeShown end,
					placeError = function() return st.placeError end,
				})
				Layers(group[1] .. ", 3 of 3")
				local pipLine = {}
				for i, t in ipairs(F.pips) do
					local okP, x, y = pcall(function() local _, _, _, px, py = t:GetPoint(1) return px, py end)
					pipLine[#pipLine + 1] = ("%d: %s a=%.2f size=%.0fx%.0f at %s,%s"):format(i, t:IsVisible() and "shown" or "hidden",
						t:GetAlpha(), t:GetWidth(), t:GetHeight(), okP and tostring(x and math.floor(x)) or "?",
						okP and tostring(y and math.floor(y)) or "?")
				end
				r:Log("  pips: " .. table.concat(pipLine, "; "))
				Rims(group[1] .. ", 3 of 3")
				-- (The nameplate's other looks removed 2026-12-03: on the real
				-- plate, only the four corners (and their rims) are drawn.)
				if group[2][1] == "rangeLookBrackets" then
					local lit, other = 0, 0
					for _, region in ipairs({ F.plate:GetRegions() }) do
						if region:IsVisible() and region:GetAlpha() > 0.02 then
							local corner = false
							for _, c in ipairs(F.corners) do if region == c or region == c.rim then corner = true end end
							if corner then lit = lit + 1 else other = other + 1 end
						end
					end
					r:Verdict(st.plateShown and lit == 8 and other == 0,
						("the plate: only the brackets (%d corner pieces lit, %d other)"):format(lit, other))
					-- (The user's screenshot 2026-12-04: Goretusk's level box "14"
					-- sat outside the brackets. Now they reach round it: the right
					-- side hung on it, the top lifted by half its extra height. Positions
					-- can't be read on a plate (run qca93: "?"), so what it hangs on is
					-- checked, and the shot shows it.)
					local tp = C_NamePlate.GetNamePlateForUnit("target")
					local box = tp and tp.UnitFrame and tp.UnitFrame.PlayerLevelDiffFrame
					if box and box:IsVisible() and box:GetAlpha() > 0.05 then
						local lst = RL.State()
						r:Verdict(lst.plateRight == box and type(lst.plateLift) == "number" and lst.plateLift > 0,
							("the brackets round the level box: right side on %s, top up %s (error %s)"):format(
							lst.plateRight == box and "the box" or "the bar", tostring(lst.plateLift), tostring(lst.placeError)))
					else
						r:Log("  no level box shown on the target's plate: the brackets' reach round it not checked")
					end
				end
				r:Shot(group[1] .. ": 3 steps out")
				RH.FakeSteps(1, 3)
				r:Sleep(0.8)
				Layers(group[1] .. ", 1 of 3")
				r:Shot(group[1] .. ": 1 step out")
				RH.Fake(true)
				r:Sleep(0.25)
				Layers(group[1] .. ", coming into range")
				Rims(group[1] .. ", coming into range")
				r:Shot(group[1] .. ": coming into range")
				r:Sleep(3)
				RH.Fake(nil)
				RH.FakeSteps(nil)
				end
			end
			RL.SlowOneShots(1)
			-- The click ring's new art: the Click tab's own Test (a pretend click
			-- up and right of you, never at the plate), slowed so a shot catches it.
			AllOff()
			r:Set("rangeLookClick", "ring")
			r:Set("rangeLookClickRingLength", 1) -- (its own style since 2026-12-03: was the line's Speed 2)
			ns.RangeLooksRefresh()
			r:Sleep(1.6) -- (past the last shot's pacing, so the next one is taken at once)
			r:Verdict(RL.ClickTest() == true, "click ring: the Click tab's Test drew")
			r:Sleep(0.2)
			Rims("click ring")
			r:Shot("click ring: just after the click")
			-- (The camera: proven by run qdac2; a full run checks it again.)
			if r:Proven("qdac2 2026-12-02: the camera breathes and leans") then
				AllOff()
				Home()
				ns.RangeLooksRefresh()
				return
			end
			-- The camera: breathes and leans, logged and put back.
			AllOff()
			Use("rangeLookBreathe")
			ns.RangeLooksRefresh()
			local function Cam(label)
				r:Fields(label, {
					zoom = function() return GetCameraZoom and GetCameraZoom() end,
					focus = function() return GetCVar("test_cameraTargetFocusEnemyEnable") end,
					yaw = function() return GetCVar("test_cameraTargetFocusEnemyStrengthYaw") end,
					pitch = function() return GetCVar("test_cameraTargetFocusEnemyStrengthPitch") end,
					inCombat = function() return InCombatLockdown() end,
				})
			end
			-- (Run q8eba: you were at the most zoom, 15, so breathing out had
			-- nowhere to go. In 4 first, so the step out and back shows; your
			-- zoom put back at the end.)
			local startZoom = GetCameraZoom and GetCameraZoom()
			if startZoom and startZoom > 9 and CameraZoomIn then
				CameraZoomIn(4)
				r:Sleep(1.5)
			end
			Cam("camera before")
			local zBefore = GetCameraZoom and GetCameraZoom()
			r:Prompt("Hands off: the camera breathes and leans", nil, 10, nil, true)
			RH.FakeSteps(2, 2)
			RH.Fake(false)
			r:Sleep(2)
			Cam("camera out of range")
			local zOut = GetCameraZoom and GetCameraZoom()
			r:Shot("camera: out of range (eased back, turned)")
			RH.Fake(true)
			r:Sleep(2)
			Cam("camera in range")
			local zIn = GetCameraZoom and GetCameraZoom()
			r:Shot("camera: in range")
			RH.Fake(nil)
			RH.FakeSteps(nil)
			AllOff()
			Home()
			ns.RangeLooksRefresh()
			r:Sleep(1)
			Cam("camera after (your settings back)")
			local after = RL.State()
			r:Verdict(not after.breathedOut and after.leanShare == 0, "the camera's back: no zoom step held, no lean")
			if zBefore and zOut and zIn then
				r:Verdict(zOut > zBefore + 1, ("breathes: eased back out of range (%.1f to %.1f)"):format(zBefore, zOut))
				r:Verdict(math.abs(zIn - zBefore) < 0.3, ("breathes: back to the same zoom in range (%.1f, was %.1f)"):format(zIn, zBefore))
			end
			-- (Your zoom as it was before the test's step in.)
			local nowZoom = GetCameraZoom and GetCameraZoom()
			if startZoom and nowZoom and startZoom > nowZoom + 0.1 and CameraZoomOut then
				CameraZoomOut(startZoom - nowZoom)
			end
		end },
		-- Range Look Style (Tools/range-looks-style-plan.md, the user 2026-12-02):
		-- every look's own style page. Each palette on Range Vision's tabs opens
		-- it on the right look; the picker, the preview and the editor clear of
		-- everything; each look's page with a shot of its preview; a setting
		-- changed shows on the real screen; the page off puts every look back.
		-- Hands off.
		{ key = "lookstyles", title = "Range Look Style: each look's own page", run = function(r)
			local RL = ns.RangeLooks
			if not (RL and ns.OpenRangeLookStyle and ns.RANGE_LOOK_ORDER) then
				return r:Skip("no Range Look Style (Style or Visions left out)")
			end
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("handleRangeHint", true)
			-- Every row as a new player's (put back after). (Runs q80dc, q9310,
			-- qda23: the player's old tabs were off, only Nameplate's palette
			-- worked; the tabs' switches gone since 2026-12-11.)
			RowsAsNew(r)
			-- (A look picked as the menu picks it: its list's Changed and Refresh,
			-- Options.lua.)
			local function SetLook(key, value)
				r:Set(key, value)
				if ns.RangeHintRefresh then ns.RangeHintRefresh() end
				if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
				if ns.RefreshOptions then ns.RefreshOptions() end
			end
			-- (No palettes beside the looks since 2026-12-16: nothing to click to open a look's style.)
			-- Each look's page: its preview drawing its look and nothing else, the
			-- editor under it, a shot. (Fast since 2026-12-02, the user: "this
			-- test takes a while". Two moments of the walk in jumped to, 3 steps
			-- out and just in range, not 7 s watched; each look proven once by a
			-- clean run, left out after: PROVEN_LOOKS, a full run checks all.)
			-- (Run again since 2026-12-05: the trail (Most 1 to start with), the
			-- ripple (pulses), the letterbox (its edge drawing rewritten), the Line
			-- (a list, beams only) and the new Vignette. The rest still proven.)
			local PROVEN_LOOKS = { -- (q3a92 2026-12-02: 91/91, each look drawn alone, clear, in place picked again)
				rangeLookBrackets = "q3a92 2026-12-02: rangeLookBrackets",
				rangeLookBreathe = "q3a92 2026-12-02: rangeLookBreathe",
				rangeLookLean = "q3a92 2026-12-02: rangeLookLean",
			}
			-- (The Line's preview draws the shape the Click tab's list has: with
			-- None it draws no line, so Tracer for the check.)
			r:Set("rangeLookClick", "tracer")
			local checked = {}
			for _, each in ipairs(ns.RANGE_LOOK_ORDER) do
				if not (PROVEN_LOOKS[each[1]] and r:Proven(PROVEN_LOOKS[each[1]])) then
				ns.OpenRangeLookStyle(each[1])
				r:Sleep(0.6)
				-- (The first one builds the page: run q4ea4 read the Range Vision page, the Trail's page not up yet.)
				local function Up()
					local m = ns.rangeLookMade and ns.rangeLookMade(each[1])
					return m and m.stage:IsVisible() and m.editor.holder:IsVisible() and true or false
				end
				for _ = 1, 10 do -- (at most 5 s more: then the verdict below says it)
					if Up() then break end
					r:Sleep(0.5)
				end
				local made = ns.rangeLookMade and ns.rangeLookMade(each[1])
				if not Up() then
					r:Log(("%s's page not up: made %s, Range Hint Style on screen %s, picked %s"):format(each[1], tostring(made ~= nil),
						tostring(ns.PageOnScreen and ns.PageOnScreen("Range Hint Style")), tostring(ns.rangeLookPicked)))
				end
				local ok = made and made.stage:IsVisible() and made.editor.holder:IsVisible()
				r:Verdict(ok, each[2] .. ": its preview and settings shown")
				if made and made.stage.rig and made.stage.Seek then
					checked[#checked + 1] = { each, made }
					local rig = made.stage.rig
					-- (The line's beam pieces are made the first time one is drawn:
					-- their cores gathered after each Seek, into cores.)
					local cores = {}
					local OWN = {
						rangeLookTrail = { rig.pips }, rangeLookRippleYou = { rig.ringYou }, rangeLookBrackets = { rig.corners },
						-- (Its pieces shown only with some darkness: SetShown, the strength
						-- in their vertex color.)
						rangeLookVignette = { rig.vignette }, rangeLookLetterbox = { { rig.barTop, rig.barBottom } },
						-- (Not a camera look: run qa509 only checked it was shown.)
						-- (Its line and its ring, one page since 2026-12-12.)
						rangeLookClick = { cores, { rig.clickRing } },
					}
					local function Lit(list)
						for _, t in pairs(list) do
							if t:IsShown() and t:GetAlpha() > 0.05 and (t.IsVisible == nil or t:IsVisible()) then return true end
						end
					end
					local own, other = false, {}
					-- (3 steps out, then 0.3 s after coming into range: the out-of-range
					-- looks show at the first, the ripples and flash at the second.)
					-- (And just after the preview's click, for the click line's quick streak.)
					for _, moment in ipairs({ (made.stage.clickAt or 0.3) + 0.15, 1.0, made.stage.walkIn + 0.3 }) do
						made.stage:Seek(moment)
						wipe(cores)
						for _, seg in ipairs(rig.clickBeams or {}) do cores[#cores + 1] = seg.core end
						for name, sets in pairs(OWN) do
							for _, set in ipairs(sets) do
								if Lit(set) then
									if name == each[1] then own = true else other[name] = true end
								end
							end
						end
					end
					local others = {}
					for name in pairs(other) do others[#others + 1] = name end
					if OWN[each[1]] then
						r:Verdict(own, each[2] .. ": its preview draws it during the walk in")
						r:Verdict(#others == 0, each[2] .. ": its preview draws nothing else"
							.. (#others > 0 and (": " .. table.concat(others, ", ")) or ""))
					else
						r:Log(each[2] .. ": a camera look, its preview says to use Test (lit others: "
							.. (#others > 0 and table.concat(others, ", ") or "none") .. ")")
					end
					local hits = r:Overlaps(made.stage, _G.SettingsPanel or UIParent)
					r:Verdict(#hits == 0, each[2] .. ": its preview clear" .. (#hits > 0 and (": " .. table.concat(hits, ", ")) or ""))
				end
				r:Shot("Range Look Style: " .. each[2], { behind = _G.SettingsPanel })
				-- (Click's second part, its ring, its Show on top.)
				if each[1] == "rangeLookClick" and made and made.editor.Pick then
					made.editor:Pick("ring")
					r:Sleep(0.3)
					r:Shot("Range Look Style: Click, its Ring part", { behind = _G.SettingsPanel })
					made.editor:Pick("line")
				end
				end
			end
			-- (Still in place a while after: run qa675's flash page was shown,
			-- then lost its place and went empty. Each checked look picked again
			-- after every other one's page has been opened.)
			for _, pair in ipairs(checked) do
				local each, made = pair[1], pair[2]
				ns.OpenRangeLookStyle(each[1])
				r:Sleep(0.2)
				local left = made.stage:GetLeft()
				r:Verdict(made.stage:IsVisible() and left ~= nil and made.editor.holder:IsVisible(),
					each[2] .. ": still shown and in place, picked again later (left " .. tostring(left) .. ")")
			end
			-- (The Mark gone 2026-12-05: "chevron", asked for by older code, opens
			-- the Spell icon's page, the mark's own editor.)
			ns.OpenRangeLookStyle("chevron")
			r:Sleep(0.8)
			r:Verdict(ns.rangeLookPicked == "spell" and ns.rangeHintStylePreview and ns.rangeHintStylePreview:IsVisible(),
				"\"chevron\" asked for: the Spell icon's page (picked " .. tostring(ns.rangeLookPicked) .. ")")
			-- The Look picker's menu (the user 2026-12-03: "no indicator for what
			-- category these are"): each look under its tab's name, a heading;
			-- Click one page. Opened, a shot. (Since
			-- 2026-12-05: no Mark, the Spell icon first; Vignette in, the gone
			-- edge looks out.)
			local drop = ns.rangeLookPicker
			local list = ns.RangeLookPickList and ns.RangeLookPickList() or {}
			local heads, click, apart, values = {}, false, false, {}
			local GONE_LOOKS = { chevron = true, rangeLookEdgeWarm = true, rangeLookEdgeHaze = true, rangeLookEdgeTop = true,
				rangeLookEdgeFlash = true }
			local gone = {}
			for _, entry in ipairs(list) do
				if entry.title then heads[#heads + 1] = entry.title end
				if entry.value then
					values[#values + 1] = entry.value
					if GONE_LOOKS[entry.value] then gone[#gone + 1] = entry.value end
				end
				if entry.value == "rangeLookClick" then click = entry.text == ns.L["Click"] end
				if entry.value == "rangeLookClickRing" or entry.value == "rangeLookClickLine" then apart = true end
			end
			r:Log("picker: " .. table.concat(values, ", "))
			r:Verdict(#heads == #ns.RANGE_PLACES, "picker: a heading per place (" .. table.concat(heads, ", ") .. ")")
			r:Verdict(click and not apart, "picker: Click, one look (its line and ring on one page)")
			r:Verdict(values[1] == "spell" and #gone == 0, ("picker: the Spell icon first, no gone look (first %s%s)"):format(
				tostring(values[1]), #gone > 0 and ("; still there: " .. table.concat(gone, ", ")) or ""))
			local hasVignette = false
			for _, v in ipairs(values) do if v == "rangeLookVignette" then hasVignette = true end end
			r:Verdict(hasVignette, "picker: Vignette has its page")
			if drop and drop.OpenMenu then
				pcall(drop.OpenMenu, drop)
				r:Sleep(0.3)
				r:Verdict(drop.IsMenuOpen and drop:IsMenuOpen() or false, "the Look picker opens")
				r:Shot("the Look picker open: looks under their tabs' names", { behind = _G.SettingsPanel })
				if drop.CloseMenu then pcall(drop.CloseMenu, drop) end
				r:Sleep(0.2)
			else
				r:Skip("no Look picker to open")
			end
			-- Spell icon (its own choice since 2026-12-03; the Mark's page gone
			-- 2026-12-05): the preview drawing the spell's icon, the Icon rows, no
			-- Shape or Line, as shown on the page.
			local host = ns.rangeHintStyleHost
			local function Rows()
				local out = {}
				for prop, row in pairs(host and host.body and host.body.rows or {}) do
					if row:IsVisible() and prop.key then out[prop.key] = true end
				end
				return out
			end
			if ns.RangeStyleOpenTab then ns.RangeStyleOpenTab(1) end
			r:Sleep(0.3)
			-- (Run q8343: the preview's shape read nil both times, and Mark's rows
			-- failed with no word of which. The state logged in full: the rows
			-- seen, the preview drawn or not (cineShown), the shape and its holder.)
			local preview = ns.rangeHintStylePreview
			local previewShape = preview and preview.parts and preview.parts.shape
			local function State(label)
				local rows = Rows()
				local keys = {}
				for key in pairs(rows) do keys[#keys + 1] = key end
				table.sort(keys)
				local all = 0
				for _ in pairs(host and host.body and host.body.rows or {}) do all = all + 1 end
				local tex = previewShape and previewShape:GetTexture()
				r:Log(("%s: picked %s, rows %d made, shown: %s; preview shown %s, drawn %s, shape shown %s, texture %s, holder alpha %.2f, host part %s"):format(
					label, tostring(ns.rangeLookPicked), all, table.concat(keys, " "), tostring(preview and preview:IsVisible()),
					tostring(preview and preview.cineShown), tostring(previewShape and previewShape:IsShown()), tostring(tex),
					preview and preview.holder and preview.holder:GetAlpha() or -1, tostring(host and host.partId)))
				return rows, tex
			end
			ns.OpenRangeLookStyle("spell")
			r:Sleep(0.8)
			local spellRows, spellTex = State("Spell icon")
			r:Verdict(ns.rangeLookPicked == "spell" and preview:IsVisible() and not spellRows.rangeHintShape
				and not spellRows.rangeHintWeight and spellRows.rangeHintIconTint and spellRows.rangeHintIconRound,
				"Spell icon: its page, the Icon rows, no Shape or Line")
			r:Verdict(spellTex ~= nil and not tostring(spellTex):find("RangeArt"),
				("Spell icon: the preview draws the spell's icon (%s)"):format(tostring(spellTex)))
			r:Shot("Range Look Style on Spell icon")
			ns.OpenRangeLookStyle("spell")
			r:Sleep(0.5)
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
			r:Sleep(0.5)
			-- A setting changed shows on the real screen: the trail in its own color.
			r:Set("rangeLookYou", "trail:dots")
			r:Set("rangeLookTrailOwn", true)
			r:Set("rangeLookTrailR", 0.2)
			r:Set("rangeLookTrailG", 0.6)
			SetLook("rangeLookTrailB", 1)
			RL.Test(true)
			r:Sleep(1.2)
			local pip = RL.frames.pips[1]
			local pr, pg, pb = pip:GetVertexColor()
			-- (q80dc: alpha 0 here; passed in q861f. What the looks' alpha reads:
			-- the mark's frame shown, Range Vision here, the Test on.)
			local markF = _G.CinematicRangeHint
			local lst = RL.State()
			r:Log(("trail on screen: pip shown %s alpha %.2f; mark frame visible %s alpha %.2f; here %s; Testing %s; eased %.2f; drawn %s; driver %s; CineMode %s"):format(
				tostring(pip:IsVisible()), pip:GetAlpha(), tostring(markF and markF:IsVisible()), markF and markF:GetAlpha() or -1,
				tostring(ns.RangeVisionHere()), tostring(RL.Testing()), lst.k or -1, tostring(lst.drawn), tostring(lst.watching),
				tostring(ns.IsCineModeOn and ns.IsCineModeOn())))
			r:Verdict(pip:IsVisible() and pip:GetAlpha() > 0.3, ("the trail's first mark showing (alpha %.2f)"):format(pip:GetAlpha()))
			r:Verdict(math.abs((pr or 0) - 0.2) < 0.02 and math.abs((pb or 0) - 1) < 0.02,
				("the trail in its own color on the screen (%.2f, %.2f, %.2f)"):format(pr or -1, pg or -1, pb or -1))
			r:Shot("the trail in its own blue, on the screen")
			RL.Test(false)
			r:Sleep(0.5)
			-- Letterbox's Feather on the real screen: a soft edge inside each bar.
			r:Set("rangeLookEdge", "letterbox")
			SetLook("rangeLookLetterboxFeather", 30)
			RL.Test(true)
			r:Sleep(1.2)
			r:Verdict(RL.frames.featherTop:IsVisible() and RL.frames.featherBottom:IsVisible(),
				"Letterbox with Feather 30: a soft edge inside each bar on the screen")
			r:Shot("the letterbox bars with a 30 px feather")
			RL.Test(false)
			SetLook("rangeLookEdge", "none")
			-- Camera breathes' Speed: the game's zoom speed held while it moves
			-- (it needs a target: the camera only breathes at one).
			if UnitExists("target") then
				r:Set("rangeLookCamera", "breathe")
				SetLook("rangeLookBreatheSpeed", 4)
				local yours = GetCVar("cameraZoomSpeed")
				RL.Test(true)
				r:Sleep(0.6)
				r:Log(("zoom speed while it breathes: %s (yours %s)"):format(tostring(GetCVar("cameraZoomSpeed")), tostring(yours)))
				r:Verdict(tonumber(GetCVar("cameraZoomSpeed")) == 4, "Camera breathes at Speed 4: the zoom speed 4 while it moves")
				r:Sleep(7)
				r:Verdict(GetCVar("cameraZoomSpeed") == yours, "after: your zoom speed back (" .. tostring(GetCVar("cameraZoomSpeed")) .. ")")
				SetLook("rangeLookCamera", "none")
			else
				r:Log("Camera breathes' Speed: no target, so the camera doesn't breathe; checked offline only")
			end
			-- The page off: every look as it starts.
			r:Set("rangeHintStyle", false)
			r:Verdict(ns.RangeLookStyle("Trail", "Own") == false, "Range Look Style off: the trail's own color not used")
			-- (On the screen too: the trail back in the mark's color.)
			SetLook("rangeLookYou", "trail:dots")
			RL.Test(true)
			r:Sleep(1.2)
			-- (Three values: an and/or would keep only the first, lua-multireturn-traps.)
			local mr, mg, mb = 1, 0.82, 0
			if ns.RangeHintMarkColor then mr, mg, mb = ns.RangeHintMarkColor() end
			local qr, qg, qb = RL.frames.pips[1]:GetVertexColor()
			r:Verdict(math.abs((qr or 0) - mr) < 0.02 and math.abs((qb or 0) - mb) < 0.02,
				("page off: the trail in the mark's color on the screen (%.2f, %.2f, %.2f; mark %.2f, %.2f, %.2f)"):format(
					qr or -1, qg or -1, qb or -1, mr, mg, mb))
			RL.Test(false)
		end },
		-- Click line (the user 2026-12-02): click a nameplate, a line from the click
		-- to you for a moment. Not known on Forever: whether GLOBAL_MOUSE_DOWN
		-- comes just before a click's target change, and whether "mouseover is
		-- the target" reads true then (on retail it read false, rule
		-- retail.target.tab-no-hook). Your one action: click a mob's nameplate.
		{ key = "clickline", title = "Click line: click a nameplate, a line from the click to you",
			proven = "qa509 2026-12-02: press 0.064 s before the change, drawn, 7 sprites, gone; facing readable", run = function(r)
			local RL = ns.RangeLooks
			if not (RL and RL.ClickState) then return r:Skip("no click line (Visions left out)") end
			r:Set("handleRangeHint", true)
			-- (The line a list since 2026-12-05, the Streak gone: Tracer. Still
			-- proven by qa509 for the press before the change; a full run checks
			-- the beam's pieces.)
			r:Set("rangeLookClick", "tracer")
			-- (Slowed to 2 s for the test, through its style page: a paced shot waits
			-- 1.5 s first and would miss the 0.35 s it starts with.)
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("rangeLookClickSpeed", 2)
			if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
			local before = ns.rangeClickProbe
			r:WaitFor("Click the nameplate of a mob 15-30 yards away (left click) to target it", {
				check = function()
					return ns.rangeClickProbe ~= before and UnitExists("target") and "targeted"
				end,
			})
			local probe = ns.rangeClickProbe or {}
			r:Log(("at the target change: last mouse press %s s before (%s), mouseover is the target %s, line drawn %s"):format(
				tostring(probe.downAge), tostring(probe.button), tostring(probe.mouseover), tostring(probe.drawn)))
			r:Verdict(probe.drawn == true, "a click on a nameplate draws the line")
			r:Sleep(0.3)
			local lit = 0
			for _, seg in ipairs(RL.frames.clickBeams or {}) do
				if seg.core:IsVisible() and seg.core:GetAlpha() > 0.3 then lit = lit + 1 end
			end
			r:Verdict(lit >= 1, ("its Tracer on its way (%d pieces lit)"):format(lit))
			local click = RL.ClickState()
			r:Log(("your facing readable at the click: %s (it follows your turning only then)"):format(
				tostring(click and click.facing ~= nil)))
			r:Shot("the click line's Tracer on its way to you (slowed to 2 s)")
			r:Sleep(1.6)
			r:Verdict(RL.ClickState() == nil, "gone once its tail reaches you")
		end },
		-- Click line on a dead mob (the user 2026-12-03: "click line is working on
		-- dead targets ... it should only be alive and attackable"): clicking a
		-- corpse draws no line, as the mark shows nothing for it. Your one action:
		-- click a dead mob (its body) to target it.
		-- Click line on the enemy you already have (the user 2026-12-04: "each time
		-- you click an enemy, not just the first time"): no target change, so the
		-- press asks "is the mouse on my target", the button up draws it. Not
		-- known on Forever: whether UnitIsUnit("mouseover", "target") reads true
		-- at GLOBAL_MOUSE_DOWN on a plate (at the target change it read false,
		-- rule forever.target.click-mouse-down). Your one action: click your
		-- target's nameplate again.
		{ key = "clickagain", title = "Click line: clicking the enemy you already have draws it again", run = function(r)
			local RL = ns.RangeLooks
			if not (RL and RL.ClickState and ns.RangeTargetWhyNot) then return r:Skip("no click line (Visions left out)") end
			r:Set("handleRangeHint", true)
			r:Set("rangeLookClick", "tracer") -- (a list since 2026-12-05, the Streak gone)
			RowsAsNew(r)
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("rangeLookClickSpeed", 2)
			if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
			r:WaitFor("Target a live enemy 15-30 yards away (click it)", {
				handsOff = UnitExists("target") and not ns.RangeTargetWhyNot() or nil,
				check = function() return UnitExists("target") and not ns.RangeTargetWhyNot() and "targeted" end,
			})
			r:Sleep(2.5) -- (the first click's line gone)
			local probe = ns.rangeReclickProbe
			probe.drawn, probe.upAge = nil, nil
			local since = GetTime()
			r:WaitFor("Click the same enemy's nameplate again (left click, don't hold)", {
				check = function()
					if probe.upAge ~= nil then return "clicked" end
					-- (A press not seen on the target: ends too, so the log says why.)
					local p = ns.rangeLastPress
					return p and p.t and p.t > since and GetTime() - p.t > 0.8 and "pressed, not on the target"
				end,
			})
			local press = ns.rangeLastPress or {}
			r:Log(("at the press: mouse on the target %s (%s); button up %.3f s later, moved %s px, whyNot %s, drawn %s"):format(
				tostring(press.onTarget), tostring(press.button), probe.upAge or -1, tostring(probe.moved),
				tostring(probe.whyNot), tostring(probe.drawn)))
			r:Verdict(probe.drawn == true, "clicking the enemy you already have draws the line")
			r:Sleep(0.3)
			local lit = 0
			for _, seg in ipairs(RL.frames.clickBeams or {}) do
				if seg.core:IsVisible() and seg.core:GetAlpha() > 0.3 then lit = lit + 1 end
			end
			r:Verdict(lit >= 1, ("its Tracer on its way (%d pieces lit)"):format(lit))
			local count = probe.count or 0
			local clickAt = GetTime()
			r:Shot("the click line again, same target (slowed to 2 s)")
			r:Sleep(1.6)
			-- (q59f5 2026-12-04: still there 5 s on. Its age and any later lines say
			-- whether it stopped aging or a new click drew another.)
			local left = RL.ClickState()
			r:Log(("at the check, %.1f s on: line %s, its age %s; lines drawn by clicking again since: %d"):format(
				GetTime() - clickAt, left and "still up" or "gone", tostring(left and left.age),
				(probe.count or 0) - count))
			r:Verdict(left == nil or (probe.count or 0) > count, "gone once its tail reaches you (or a later click drew another)")
		end },
		-- Click, then the target cleared (the user 2026-12-04: "if i click and
		-- untarget the unit the ring color goes from the out of range color to the
		-- in range color"): with no target, "0 steps out" read as in range. Now the
		-- ring and line keep their last colors. Your one action: click your target
		-- (out of range), then Esc at once.
		{ key = "clickclear", title = "Click ring: clicked out of range, then the target cleared, keeps its color", run = function(r)
			local RL = ns.RangeLooks
			if not (RL and RL.ClickState and ns.RangeTargetWhyNot) then return r:Skip("no click ring (Visions left out)") end
			r:Set("handleRangeHint", true)
			r:Set("rangeLookClickRing", true)
			r:Set("rangeLookClick", "tracer") -- (a list since 2026-12-05)
			r:Set("rangeLookYou", "trail:chevrons") -- (WaitOut reads Under you's answer)
			RowsAsNew(r)
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("rangeLookClickSpeed", 2)
			r:Set("rangeLookClickRingLength", 2)
			if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
			WaitOut(r, "Target a live enemy OUT of your range (40+ yards)")
			r:Sleep(2.5) -- (an earlier line gone)
			-- (The ring's color read off each frame: at the click, and after the clear.)
			local seen = { atClick = nil, afterClear = nil, cleared = false }
			local ring = RL.frames.clickRing
			local watch = CreateFrame("Frame")
			watch:SetScript("OnUpdate", function()
				if not RL.ClickState() or ring:GetAlpha() <= 0.05 then return end
				local cr, cg, cb = ring:GetVertexColor()
				local c = ("%.2f,%.2f,%.2f"):format(cr, cg, cb)
				if UnitExists("target") then
					seen.atClick = seen.atClick or c
				elseif seen.atClick then
					seen.cleared = true
					seen.afterClear = c
				end
			end)
			r:WaitFor("Click that enemy's nameplate again, then press Esc right away", {
				check = function()
					if UnitExists("target") or not seen.atClick then return false end
					return seen.cleared and "cleared" or "cleared (after the ring had gone)"
				end,
			})
			r:Sleep(0.3)
			watch:SetScript("OnUpdate", nil)
			r:Log(("ring color: at the click %s, after the clear %s"):format(tostring(seen.atClick), tostring(seen.afterClear)))
			r:Verdict(seen.atClick ~= nil and seen.afterClear == seen.atClick,
				"the target cleared: the ring keeps its out of range color")
		end },
		-- The beam shapes (the user 2026-12-04: the streak "looks really dinky",
		-- "build all 3"): Tracer, Bolt and Lightning, each drawn by the Click
		-- tab's Test and held at two moments for the shots (its age pinned each
		-- frame): on its way, and (the bolt, the lightning) landing under you.
		-- Not known before this run: how Lines with our Beam art look on the
		-- screen (offline only so far). Your one action: target an enemy out
		-- of range (none if you have one).
		{ key = "clickbeams", title = "Click line shapes: Tracer, Bolt and Lightning on the screen", run = function(r)
			local RL = ns.RangeLooks
			if not (RL and RL.ClickTest and RL.frames.clickBeams) then
				return r:Skip("no beam shapes (Visions left out, or no Lines on this client)")
			end
			r:Set("handleRangeHint", true)
			r:Set("rangeLookClick", "tracer") -- (the Line list since 2026-12-05; each shape set below)
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookYou", "trail:chevrons") -- (WaitOut reads Under you's answer)
			RowsAsNew(r)
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("rangeLookClickSpeed", 0.35)
			if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
			-- (The looks show only with the mark up: a live enemy out of range.)
			WaitOut(r, "Target a live enemy OUT of your range (40+ yards), then stand still")
			local F = RL.frames
			-- (pinAt: a share of its flight, plus pinPast seconds after it lands. Its
			-- flight goes by its way since 2026-12-12, click.way in screen heights.)
			local pinAt
			local pinPast = 0
			local pin = CreateFrame("Frame")
			pin:SetScript("OnUpdate", function()
				local click = pinAt and RL.ClickState()
				if click then click.age = click.way and 0.35 * click.way * pinAt + pinPast or 0 end
			end)
			local function Lit(least)
				local n = 0
				for _, seg in ipairs(F.clickBeams) do
					if seg.core:IsVisible() and seg.core:GetAlpha() > (least or 0.3) then n = n + 1 end
				end
				return n
			end
			local function Left()
				local n = 0
				for _, seg in ipairs(F.clickBeams) do
					if seg.glow:GetAlpha() > 0 or seg.core:GetAlpha() > 0 then n = n + 1 end
				end
				for _, t in ipairs({ F.clickHead, F.clickRays[1], F.clickRays[2], F.clickFlash, F.clickHit }) do
					if t:GetAlpha() > 0 then n = n + 1 end
				end
				return n
			end
			for _, shape in ipairs({ "tracer", "bolt", "lightning" }) do
				r:Set("rangeLookClick", shape)
				if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
				pinAt, pinPast = 0.57, 0 -- (0.2 of the 0.35 s it was)
				local drew = RL.ClickTest()
				r:Sleep(0.15)
				local core = F.clickBeams[3].core
				local okT, thick = pcall(core.GetThickness, core)
				local okP, _, _, sx, sy = pcall(core.GetStartPoint, core)
				r:Log(("%s at 0.57 of its way: %d beam pieces lit, head %.2f, rays %.2f; piece 3: thickness %s, starts at %s, %s"):format(
					shape, Lit(), F.clickHead:GetAlpha(), F.clickRays[1]:GetAlpha(), okT and tostring(thick) or "?",
					okP and tostring(sx) or "?", okP and tostring(sy) or "?"))
				-- (Its thickest piece, by its head: a 4.5 px core read thin in q4eec.)
				local most = 0
				for _, seg in ipairs(F.clickBeams) do
					if seg.core:GetAlpha() > 0.3 then
						local ok, t = pcall(seg.core.GetThickness, seg.core)
						if ok and type(t) == "number" then most = math.max(most, t) end
					end
				end
				if shape == "lightning" then
					-- (Rebuilt 2026-12-05: before it reaches you only its leader, faint
					-- (about a third), thin and flickering, no head: the strokes after.
					-- Its stroke: the lookstrim step.)
					r:Verdict(drew == true and Lit(0.08) >= 1 and Lit(0.5) == 0,
						("%s: the Test draws its faint leader on its way (%d pieces lit faintly, %d bright)"):format(shape,
						Lit(0.08), Lit(0.5)))
				else
					r:Verdict(drew == true and Lit() >= 1 and F.clickHead:GetAlpha() > 0.3 and most >= 5,
						("%s: the Test draws a beam on its way (%d pieces lit, its core up to %.1f px)"):format(shape, Lit(), most))
				end
				r:Shot("Click line, " .. shape .. ": on its way to you (held at 0.57 of its way)")
				-- (Every shape lands since 2026-12-11, the tracer too at 0.6 the
				-- size: its head went out at once, the user "some dont have a good
				-- landing".)
				pinAt, pinPast = 1, 0.12
				r:Sleep(0.15)
				local hit, flash = F.clickHit:GetAlpha(), F.clickFlash:GetAlpha()
				-- (Run q4eec: alpha alone passed while the ring was ~40 px and the
				-- flash lost on bright ground: its size checked too, UI pixels.)
				local hitW, flashW = F.clickHit:GetWidth(), F.clickFlash:GetWidth()
				local small = shape == "tracer" and 0.6 or 1
				r:Verdict(hit > 0.3 and flash > 0.2 and hitW >= 70 * small and flashW >= 120 * small,
					("%s: lands under you, a ring and a flash big enough to see (ring %.2f at %.0f px, flash %.2f at %.0f px)")
					:format(shape, hit, hitW, flash, flashW))
				r:Shot("Click line, " .. shape .. ": landing under you (held)")
				pinAt = nil
				r:Sleep(1.2)
				r:Verdict(RL.ClickState() == nil and Left() == 0, ("%s: all of it gone after (%d parts left on)"):format(
					shape, Left()))
			end
			pin:SetScript("OnUpdate", nil)
			-- Each click its own line (the user 2026-12-11: "multiple clicks
			-- restart the animation", "Own line each click"): three Tests 0.12 s
			-- apart, three lines at once on the screen, the first flying on.
			r:Set("rangeLookClick", "tracer")
			if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
			RL.ClickTest()
			r:Sleep(0.12)
			local first = RL.ClickState()
			local firstAge = first and first.age or -1
			RL.ClickTest()
			r:Sleep(0.12)
			RL.ClickTest()
			r:Sleep(0.05)
			local more = RL.Rig().clickMore
			local otherLit = 0
			for _, slot in ipairs(more or {}) do
				for _, seg in ipairs(slot.clickBeams or {}) do
					if seg.core:IsVisible() and seg.core:GetAlpha() > 0.3 then otherLit = otherLit + 1 break end
				end
			end
			r:Verdict(RL.ClicksInFlight() == 3 and RL.ClickState() == first and first and first.age > firstAge and otherLit == 2,
				("three quick clicks: three lines on the screen, the first flying on (%d in flight, %d other lines lit, first age %.2f from %.2f)")
				:format(RL.ClicksInFlight(), otherLit, first and first.age or -1, firstAge))
			r:Shot("Click line, tracer: three quick clicks, three lines")
			r:Sleep(1.4)
			r:Verdict(RL.ClicksInFlight() == 0, ("three lines: all gone after (%d in flight)"):format(RL.ClicksInFlight()))
		end },
		-- Click's When (the user, 2026-12-12: "range vision Click needs an option
		-- for when"): your target's range as you click, of Click's own spell. Not
		-- known: whether C_Spell.IsSpellInRange answers at the very target change
		-- (probe.asks 1: at once; more: asked again 0.05 s apart). Under you's When
		-- on While in: the state that turned the click's colors over before. Your
		-- one action: click an enemy's nameplate, any distance. Then the Test's
		-- walk, hands off: a click out of range, one in.
		-- First, hands off: its row and When popup, its style page's two parts.
		{ key = "clickwhen", title = "Click's When: its row and style, one click on an enemy, then the Test's two clicks",
			needs = "an enemy with a nameplate, any distance",
			proven = "q4fea 2026-12-12: 9/9, out of range answered at the target change itself, the row, popup and style page in place",
			run = function(r)
			local RL = ns.RangeLooks
			if not (RL and RL.ClickState and ns.RangeClickAnswer) then return r:Skip("no click looks (Visions left out)") end
			r:Set("handleRangeHint", true)
			RowsAsNew(r, "auto")
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookYou", "trail:chevrons")
			r:Set("rangePlaceWhenYou", "in")
			r:Set("rangeLookClick", "tracer")
			r:Set("rangeLookClickRing", true)
			r:Set("rangePlaceWhenClick", "out")
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("rangeLookClickSpeed", 2)
			r:Set("rangeLookClickRingLength", 1.5)
			for _, id in ipairs({ "rangeLookClick", "rangeLookClickRing" }) do
				r:Set(id .. "Own", false)
				for _, part in ipairs({ "InR", "InG", "InB" }) do r:Set(id .. part, ns.DEFAULTS[id .. part]) end
			end
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
			r:Verdict(RL.On("rangeLookClickLine") and RL.On("rangeLookClickRing"), "a line picked: its ring on with it")
			-- Its row: Look, Range and When, clear, nothing else in it; its When's three buttons.
			pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			local panel = _G.SettingsPanel or UIParent
			if ns.rangeVisionPickTab then ns.rangeVisionPickTab(1) end
			if ns.RefreshOptions then ns.RefreshOptions() end
			r:Sleep(0.3)
			local row = ns.rangePlaceRows and ns.rangePlaceRows.Click or {}
			ScrollTo(row.when)
			r:Sleep(0.1)
			local bad, says = {}, {}
			for _, part in ipairs({ "look", "range", "when" }) do
				local f = row[part]
				if not (f and f:IsVisible() and f:IsEnabled()) then bad[#bad + 1] = part .. " not shown or greyed" end
				for _, hit in ipairs(f and r:Overlaps(f, panel) or {}) do bad[#bad + 1] = part .. " over " .. hit end
				says[#says + 1] = f and f:GetText() or "?"
			end
			r:Verdict(#bad == 0 and row.ring == nil and row.test == nil, ("Click's row: %s (%s)"):format(table.concat(says, " / "),
				#bad > 0 and table.concat(bad, "; ") or "clear, no ring tick, no Test"))
			local pop = ns.rangePlaceOpen and ns.rangePlaceOpen("Click", "when")
			r:Sleep(0.3)
			local hits, names = {}, {}
			for _, pill in ipairs(ns.rangePlaceWhens and ns.rangePlaceWhens.Click or {}) do
				names[#names + 1] = pill:GetText()
				for _, hit in ipairs(pop and r:Overlaps(pill, pop) or {}) do hits[#hits + 1] = hit end
			end
			r:Verdict(pop ~= nil and pop:IsShown() and #names == 3 and #hits == 0, ("Click's When popup: %s (over: %s)"):format(
				table.concat(names, ", "), #hits > 0 and table.concat(hits, ", ") or "none"))
			r:Shot("Range Vision > Alerts: Click's row, its When open", { behind = panel })
			if ns.rangePlaceClose then ns.rangePlaceClose() end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
			r:Sleep(0.3)
			local _, spell = ns.RangeClickAnswer()
			if not spell then -- (no ranged attack on the bars: a warrior before Charge)
				r:Set(ns.RangeHintSpellKey("Click"), "melee")
				_, spell = ns.RangeClickAnswer()
			end
			if not spell then return r:Skip("no attack with a range on your bars") end
			r:Log(("Click's spell: %s (%s)"):format(tostring(C_Spell.GetSpellName(spell)), tostring(spell)))
			local before = ns.rangeClickProbe
			local function Clicked()
				local p = ns.rangeClickProbe
				return p ~= before and p.when ~= nil and "clicked"
			end
			r:WaitFor(UnitExists("target") and "Click the nameplate of an enemy that isn't your target yet"
				or "Click an enemy's nameplate, any distance", { check = Clicked })
			r:Sleep(0.4) -- (past the last ask, 0.25 s)
			local p = ns.rangeClickProbe
			local now = ns.RangeClickAnswer()
			r:Log(("at the click: press %s s before, spell %s, answer %s after %s ask(s), When %s, drawn %s; 0.4 s later the answer is %s"):format(
				tostring(p.downAge), tostring(p.spell), tostring(p.reaches), tostring(p.asks), tostring(p.when), tostring(p.drawn),
				tostring(now)))
			r:Verdict(p.reaches ~= nil, ("the game answered for a new target (%s, ask %s)"):format(tostring(p.reaches), tostring(p.asks)))
			r:Verdict(p.drawn == (p.reaches == false), ("While out: %s, so %s (drawn %s)"):format(
				p.reaches == false and "out of range" or p.reaches and "in range" or "no answer",
				p.reaches == false and "it plays" or "nothing", tostring(p.drawn)))
			r:Verdict(p.reaches == nil or now == p.reaches, "the same answer 0.4 s later (you and it standing still)")
			r:Sleep(2.6)
			-- The Test: every click, out (the mark's color) then in (green).
			r:Set("rangePlaceWhenClick", "any")
			if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
			r:Sleep(0.3)
			local ring = RL.frames.clickRing
			local start = GetTime()
			RL.Test(true)
			local function Look(at)
				while GetTime() - start < at do r:Sleep(0.05) end
				local click = RL.ClickState()
				local red, green, blue = ring:GetVertexColor()
				return click, ring:GetAlpha(), red or 0, green or 0, blue or 0
			end
			local click, a, red, green = Look(0.6)
			r:Verdict(click ~= nil and click.reaches == false and a > 0.2 and red > green,
				("the Test: a click out of range, its ring in the mark's color (ring %.2f; %.2f, %.2f)"):format(a, red, green))
			r:Shot("the Test: a click out of range")
			click, a, red, green = Look(5.0)
			r:Verdict(click ~= nil and click.reaches == true and a > 0.2 and green > red,
				("the Test: a click in range, its ring in the in range color (ring %.2f; %.2f, %.2f)"):format(a, red, green))
			r:Shot("the Test: a click in range")
			r:Sleep(2)
			RL.Test(false)
		end },
		-- The other half of clickwhen: run q4fea's enemy was out of range, so "in
		-- range" at the target change itself was never seen (a first answer of
		-- "out" for everything would look the same there). When on While in; a
		-- click out of reach is only logged, the step waits for one in reach. The
		-- ring kept up 4 s, so the shot has it (q4fea's shots came after it).
		{ key = "clickin", title = "Click's While in: one click on an enemy in your range",
			needs = "an enemy within about 20 yards, not your target yet",
			proven = "q8f62 2026-12-12: 2/2, in range answered at the target change itself, drawn; a click out of range drew nothing",
			run = function(r)
			local RL = ns.RangeLooks
			if not (RL and RL.ClickState and ns.RangeClickAnswer) then return r:Skip("no click looks (Visions left out)") end
			r:Set("handleRangeHint", true)
			RowsAsNew(r, "auto")
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClick", "tracer")
			r:Set("rangeLookClickRing", true)
			r:Set("rangePlaceWhenClick", "in")
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("rangeLookClickSpeed", 4)
			r:Set("rangeLookClickRingLength", 4)
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
			local _, spell = ns.RangeClickAnswer()
			if not spell then return r:Skip("no attack with a range on your bars") end
			r:Log(("Click's spell: %s (%s)"):format(tostring(C_Spell.GetSpellName(spell)), tostring(spell)))
			local seen, seenAt, later = ns.rangeClickProbe, nil, nil
			r:WaitFor("Click the nameplate of an enemy close by (within 20 yards), not your target yet", { check = function()
				local p = ns.rangeClickProbe
				if p ~= seen then seen, seenAt = p, GetTime() end
				if not seenAt or GetTime() - seenAt < 0.4 then return end
				seenAt, later = nil, ns.RangeClickAnswer()
				r:Log(("a click: answer %s after %s ask(s), drawn %s; 0.4 s later %s"):format(tostring(p.reaches),
					tostring(p.asks), tostring(p.drawn), tostring(later)))
				return later == true and "clicked in range"
			end })
			local p = ns.rangeClickProbe
			r:Verdict(p.reaches == true, ("in range: answered so for the click itself (%s, ask %s)"):format(tostring(p.reaches),
				tostring(p.asks)))
			local click = RL.ClickState()
			local ring = RL.frames.clickRing
			local red, green = ring:GetVertexColor()
			r:Verdict(p.drawn == true and click ~= nil and click.reaches == true and ring:GetAlpha() > 0.2 and (green or 0) > (red or 0),
				("While in: it plays, its ring in the in range color (drawn %s, ring %.2f; %.2f, %.2f)"):format(tostring(p.drawn),
				ring:GetAlpha(), red or 0, green or 0))
			r:Shot("a click in range: its ring and line")
			r:Sleep(2)
		end },
		-- Press out and Press in (the user, 2026-12-12: "a press of that spell"):
		-- its two popups on the real page, then one action, an attack pressed too
		-- far away and kept pressed running up till it goes off. Logged: each
		-- press's event, its range answer, the time from the key, in a fight or
		-- not. Offline: Tools/offline/rangepress.lua.
		-- Then the same two in a fight (2026-12-12, q590a: it passed on retail with
		-- no press in one, as it never asked for any). There the game may hide the
		-- pressed spell, so each has to be seen in a fight, hidden or not. The
		-- popups and the presses out of a fight: only in a full run, proven.
		{ key = "press", title = "Too far and Goes off: pressed in a fight",
			needs = "a training dummy, or an enemy that survives your hits, and an attack with its key on your bars",
			proven = "q01b3 2026-12-12 (retail): both in a fight, the spell named, each look up within 0.1 s; out of a fight q41fd (Forever), q590a (retail)",
			run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RH.PressHeard and RL and ns.RANGE_PRESS_WHEN and ns.OpenOptions) then
				return r:Skip("Too far not loaded (Visions left out)")
			end
			local _, class = UnitClass("player")
			r:Set("handleRangeHint", true)
			RowsAsNew(r, "auto")
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookSelfHighlight", false)
			r:Set("rangeLookPlate", "brackets")
			r:Set("rangeLookYou", "march")
			for _, place in ipairs({ "Plate", "You" }) do r:Set("rangePlacePress" .. place .. class, "any") end
			ns.RangeLooksRefresh()
			ns.RangeHintRefresh()
			r:Verdict(not RH.PressHeard(), "no row on a press: the cast events aren't heard")
			local calm = not r:Proven("the popups and both presses out of a fight (q41fd Forever, q590a retail)")
			if not calm then r:Set("rangePlaceWhenPlate", "pressout") end
			if calm then
			-- The page: Nameplate's When picked by its button, its attack list.
			pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			local panel = _G.SettingsPanel or UIParent
			if ns.rangeVisionPickTab then ns.rangeVisionPickTab(1) end
			if ns.RefreshOptions then ns.RefreshOptions() end
			r:Sleep(0.3)
			local row = ns.rangePlaceRows and ns.rangePlaceRows.Plate
			if not (row and row.when and row.range) then return r:Fail("Nameplate's row: missing") end
			local function Look(part, list)
				local pop, hits, spill = ns.rangePlacePopup, {}, {}
				for _, b in ipairs(list) do
					if b:IsVisible() then
						for _, hit in ipairs(r:Overlaps(b, pop)) do hits[#hits + 1] = tostring(b:GetText()) .. " over " .. hit end
						local tag = b.tag
						if tag and (tag:GetText() or "") ~= "" and (tag:GetStringWidth() or 0) > b:GetWidth() - 2 then
							spill[#spill + 1] = tag:GetText()
						end
						if not ns.noRealLayout and b:GetRight() and pop:GetRight() and b:GetRight() > pop:GetRight() - 4 then spill[#spill + 1] = "past the right edge" end
					end
				end
				r:Verdict(pop ~= nil and pop:IsShown() and #list > 0 and #hits == 0 and #spill == 0,
					("%s popup: %d buttons, clear (over: %s; past: %s)"):format(part, #list, #hits > 0 and table.concat(hits, ", ") or "none",
					#spill > 0 and table.concat(spill, ", ") or "none"))
				r:Shot("Nameplate's " .. part .. " popup", { behind = panel })
			end
			ScrollTo(row.when)
			row.when:Click()
			r:Sleep(0.3)
			local pills = ns.rangePlaceWhens.Plate or {}
			Look("When", pills)
			for _, pill in ipairs(pills) do if pill.whenValue == "pressout" then pill:Click() end end
			r:Sleep(0.3)
			r:Verdict(ns.db.rangePlaceWhenPlate == "pressout" and not ns.rangePlacePopup:IsShown() and RH.PressHeard(),
				("Too far clicked: picked (%s), closed, the cast events heard (%s)"):format(tostring(ns.db.rangePlaceWhenPlate),
				tostring(RH.PressHeard())))
			row.range:Click()
			r:Sleep(0.3)
			local press = ns.rangePlacePresses and ns.rangePlacePresses.Plate
			local list, said = {}, {}
			for _, b in ipairs(press and press.buttons or {}) do
				if b:IsShown() then
					list[#list + 1] = b
					said[#said + 1] = ("%s [%s]"):format(b.entry.name, b.tag:GetText() or "")
				end
			end
			r:Log("attacks listed, with their keys: " .. table.concat(said, ", "))
			for _, b in ipairs(press and press.groups or {}) do list[#list + 1] = b end
			Look("Range", list)
			ns.rangePlaceClose()
			ScrollTo(nil)
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
			end
			r:Set("rangePlaceWhenYou", "pressin")
			ns.RangeHintRefresh()
			r:Sleep(0.3)
			-- The presses: each event as it comes, beside what the rows did.
			local out, went, pressedAt, lines = nil, nil, nil, 0
			local fought = { out = nil, went = nil } -- (the same two in a fight; hidden = true: the game hid the spell)
			local watcher = CreateFrame("Frame")
			if not InCombatLockdown() then -- (propagation can't be set in a fight: no key times then)
				watcher:EnableKeyboard(true)
				watcher:SetPropagateKeyboardInput(true) -- (every key still goes to the game)
				watcher:SetScript("OnKeyDown", function() pressedAt = debugprofilestop() end)
			end
			watcher:RegisterEvent("GLOBAL_MOUSE_DOWN")
			watcher:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
			watcher:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
			watcher:SetScript("OnEvent", function(_, event, _, _, b, c)
				if event == "GLOBAL_MOUSE_DOWN" then pressedAt = debugprofilestop() return end
				local sent = event == "UNIT_SPELLCAST_SENT"
				local id = b
				if sent then id = c end
				local took = pressedAt and debugprofilestop() - pressedAt
				local fight = InCombatLockdown()
				if issecretvalue and issecretvalue(id) then
					if lines < 40 then lines = lines + 1 r:Log(event .. ": a secret spell, in a fight " .. tostring(fight)) end
					if fight then
						local which = sent and "went" or "out"
						fought[which] = fought[which] or { hidden = true }
					end
					return
				end
				local reach = C_Spell.IsSpellInRange(id, "target")
				if issecretvalue and issecretvalue(reach) then reach = "secret" end
				local counts = ns.RangePressCounts("Plate", id)
				-- (A tenth of a second later: our own frame may hear it after this
				-- one, and just after a setting changed it answers on its next frame.)
				C_Timer.After(0.1, function()
					local places = RH.Places()
					if lines < 40 then
						lines = lines + 1
						r:Log(("%s %s (%s): in range %s, an attack %s, %s ms after the key, in a fight %s; Nameplate %s, Under you %s"):format(
							event, tostring(C_Spell.GetSpellName(id)), tostring(id), tostring(reach), tostring(counts),
							took and ("%.0f"):format(took) or "?", tostring(fight), tostring(places.Plate.show), tostring(places.You.show)))
					end
					if not sent and reach == false and counts then out = out or { id = id, show = places.Plate.show, took = took } end
					if sent and reach == true and counts then went = went or { id = id, show = places.You.show, took = took } end
					if fight and counts then
						if not sent and reach == false then fought.out = fought.out or { id = id, show = places.Plate.show } end
						if sent and reach == true then fought.went = fought.went or { id = id, show = places.You.show } end
					end
				end)
			end)
			if calm then
			local ask = "Target an enemy too far away and press an attack, then keep pressing it as you run up, until it goes off"
			r:WaitFor(ask, { check = function() return out or went end })
			if out then
				r:Shot("an attack pressed too far away: the brackets on its nameplate", { before = 0.3 })
			end
			if not (out and went) then r:WaitFor(ask, { check = function() return went end }) end
			r:Shot("an attack that went off: the march under you", { before = 0.3 })
			r:Verdict(out ~= nil and out.show == true, ("too far: the game told of the press, Nameplate's look up within 0.1 s of it (%s, heard %s ms after the key)")
				:format(out and tostring(C_Spell.GetSpellName(out.id)) or "no such press heard", out and out.took and ("%.0f"):format(out.took) or "?"))
			r:Verdict(went ~= nil and went.show == true, ("going off: Under you's look up within 0.1 s of it (%s, heard %s ms after the key)")
				:format(went and tostring(C_Spell.GetSpellName(went.id)) or "none", went and went.took and ("%.0f"):format(went.took) or "?"))
			end
			-- In a fight, one ask each (never one already answered: the wait would
			-- want it to change).
			if not fought.went then
				r:WaitFor("Attack a training dummy, or an enemy that survives your hits. Keep pressing the attack.",
					{ check = function() return fought.went end })
			end
			if not fought.out then
				r:WaitFor("Keep the fight going: step out of the attack's range and press it again.",
					{ check = function() return fought.out end })
				r:Shot("in a fight, an attack pressed too far away: the brackets on its nameplate", { before = 0.3 })
			end
			watcher:UnregisterAllEvents()
			watcher:SetScript("OnEvent", nil)
			watcher:Hide()
			for _, case in ipairs({ { "out", "too far", "Nameplate" }, { "went", "going off", "Under you" } }) do
				local got = fought[case[1]]
				local said = not got and "no such press in a fight" or got.hidden and "the game hid the spell, so this When can't work there"
					or ("%s, %s's look up within 0.1 s: %s"):format(tostring(C_Spell.GetSpellName(got.id)), case[3], tostring(got.show))
				r:Verdict(got ~= nil and got.show == true, ("%s in a fight: %s"):format(case[2], said))
			end
			r:Sleep(RH.ARRIVE_HOLD + 0.5)
			r:Log(("range questions for presses: %s"):format(tostring(RH.stats.presses)))
		end },
		-- The attack list in every form (qdd10: the game gives a macro button's
		-- spell in the form you're in only): the button's macro found by its name,
		-- all its attacks listed. And the plate setup put back, CineMode on before.
		{ key = "pressmacros", title = "Too far's list: a macro's attacks for every form",
			proven = "q11e9 2026-12-12: 2/2, a druid's 17 macro buttons, 22 attacks listed in 1.9 ms, none missing; plate setup back exactly",
			handsOff = true, run = function(r)
			if not ns.RangePressChoices then return r:Skip("Too far not loaded (Visions left out)") end
			r:PlateSetup("crowd")
			local said, listed = {}, {}
			local before = debugprofilestop()
			local list = ns.RangePressChoices("Plate")
			local took = debugprofilestop() - before
			for _, entry in ipairs(list) do
				listed[entry.name] = true
				said[#said + 1] = entry.name
			end
			r:Log(("%d attacks listed in %.1f ms: %s"):format(#list, took, table.concat(said, ", ")))
			-- (Each attack named in the macro on a button, read here on its own.)
			local missed, macros = {}, 0
			for slot = 1, 180 do
				local kind, id, sub = GetActionInfo(slot)
				if kind == "macro" then
					local label = GetActionText(slot)
					local shown = sub == "spell" and C_Spell.GetSpellName(id)
					for i = 1, 138 do
						local name, _, body = GetMacroInfo(i)
						if body and (shown and name == label and body:find(shown, 1, true) or not shown and i == id) then
							macros = macros + 1
							r:Log(("slot %d (%s): macro %d, %s"):format(slot, tostring(shown or id), i, (body:gsub("[\r\n]+", " | "))))
							for line in body:gmatch("[^\r\n]+") do
								for part in (line:match("^/cast%s+(.+)$") or ""):gsub("%b[]", ""):gmatch("[^;]+") do
									local word = part:gsub("^%s*!?", ""):gsub("%s+$", "")
									local info = C_Spell.GetSpellInfo(word)
									if info and C_Spell.IsSpellHarmful(info.spellID) and not listed[info.name] then missed[#missed + 1] = info.name end
								end
							end
						end
					end
				end
			end
			r:Verdict(macros > 0 and #missed == 0, ("%d macro buttons: every attack in them listed (missing: %s)"):format(macros,
				#missed > 0 and table.concat(missed, ", ") or "none"))
			r:PlateSetupEnd()
		end },
		-- What q41fd's shots showed: Nameplate's When popup past the window's
		-- right edge, a druid's macro attacks (Claw, Rake) not listed, and no
		-- nameplate up for the brackets (its setting was off).
		{ key = "pressfix", title = "Too far: popups inside the window, macros' attacks, the brackets on a nameplate",
			needs = "an enemy you can attack, in sight but too far for one of your attacks (20 to 40 yards)",
			proven = "qdd10 2026-12-12: popups 4 px inside the window, Claw [1] and Rake [2] listed, the brackets on a Murloc's nameplate (its one fail the kit's plate snapshot, taken before CineMode let go)",
			run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RH.PressHeard and RL and ns.RANGE_PRESS_WHEN and ns.OpenOptions) then
				return r:Skip("Too far not loaded (Visions left out)")
			end
			local _, class = UnitClass("player")
			r:PlateSetup("crowd") -- (enemy nameplates on, put back after)
			r:Set("handleRangeHint", true)
			RowsAsNew(r, "auto")
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookSelfHighlight", false)
			r:Set("rangeLookPlate", "brackets")
			r:Set("rangePlaceWhenPlate", "pressout")
			r:Set("rangePlacePressPlate" .. class, "any")
			ns.RangeLooksRefresh()
			ns.RangeHintRefresh()
			-- (What the game answers for each macro button, for the list.)
			local macros = 0
			for slot = 1, 180 do
				local kind, id, sub = GetActionInfo(slot)
				if kind == "macro" and macros < 12 then
					macros = macros + 1
					r:Log(("macro in slot %d: GetActionInfo %s, %s; GetMacroSpell %s"):format(slot, tostring(id), tostring(sub),
						tostring(GetMacroSpell and GetMacroSpell(id))))
				end
			end
			pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			local panel = _G.SettingsPanel or UIParent
			if ns.rangeVisionPickTab then ns.rangeVisionPickTab(1) end
			if ns.RefreshOptions then ns.RefreshOptions() end
			r:Sleep(0.3)
			local row = ns.rangePlaceRows and ns.rangePlaceRows.Plate
			if not (row and row.when and row.range) then return r:Fail("Nameplate's row: missing") end
			ScrollTo(row.when)
			for _, part in ipairs({ "when", "range" }) do
				row[part]:Click()
				r:Sleep(0.3)
				local pop = ns.rangePlacePopup
				local edge, window = pop:GetRight(), panel:GetRight()
				edge, window = edge and edge * pop:GetEffectiveScale(), window and window * panel:GetEffectiveScale()
				r:Verdict(pop:IsShown() and (ns.noRealLayout or (edge and window and edge <= window)),
					("Nameplate's %s popup: inside the window's right edge (%s, the window's %s, the screen's %s)"):format(part,
					tostring(edge), tostring(window), tostring(UIParent:GetRight() and UIParent:GetRight() * UIParent:GetEffectiveScale())))
				r:Shot("Nameplate's " .. part .. " popup", { behind = panel })
			end
			local press, said = ns.rangePlacePresses and ns.rangePlacePresses.Plate, {}
			local listed = {}
			for _, b in ipairs(press and press.buttons or {}) do
				if b:IsShown() then
					listed[b.entry.name] = true
					said[#said + 1] = ("%s [%s]"):format(b.entry.name, b.tag:GetText() or "")
				end
			end
			r:Log("attacks listed, with their keys: " .. table.concat(said, ", "))
			ns.rangePlaceClose()
			ScrollTo(nil)
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
			r:Sleep(0.3)
			local pressed
			local watcher = CreateFrame("Frame")
			watcher:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
			watcher:SetScript("OnEvent", function(_, _, _, _, id)
				if pressed or issecretvalue and issecretvalue(id) then return end
				local name, plate = C_Spell.GetSpellName(id), C_NamePlate.GetNamePlateForUnit("target")
				local reach = C_Spell.IsSpellInRange(id, "target")
				r:Log(("pressed %s (%s): in range %s, its nameplate up %s"):format(tostring(name), tostring(id), tostring(reach),
					tostring(plate ~= nil)))
				if reach == false and plate and ns.RangePressCounts("Plate", id) then pressed = name end
			end)
			r:WaitFor("Target an enemy whose nameplate you see, too far for one of your attacks, and press that attack", {
				check = function() return pressed end })
			r:Sleep(0.1)
			local shown, seen = RL.State().plateShown, RL.frames.corners[1]:IsVisible()
			r:Shot("the brackets on its nameplate", { before = 0.2 })
			watcher:UnregisterAllEvents()
			r:Verdict(shown and seen and true or false, ("%s too far: the brackets on its nameplate (%s, visible %s)"):format(
				tostring(pressed), tostring(shown), tostring(seen)))
			r:Verdict(listed[pressed] == true, ("%s, the attack you pressed, is in the list"):format(tostring(pressed)))
			if InCombatLockdown() then
				r:WaitFor("Hands off: waiting for the fight to end", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			r:PlateSetupEnd()
		end },
		-- Show for at least (the user, 2026-12-12): the range crossed 0.3 s after
		-- you target an enemy, its answer stood in: the camera and the letterbox
		-- stay 1.5 s, then go once. Every frame's zoom and letterbox kept, so a
		-- jolt between two looks at it can't hide. First its slider, in Camera's
		-- When popup. Offline, every rule: Tools/offline/rangekeep.lua.
		{ key = "keep", title = "Show for at least: crossing right after you target an enemy",
			needs = "an enemy you can target, any distance",
			proven = "qb6b0 2026-12-12: both up 1.53 s, crossed at 0.30 s; the slider whole in its popup (the camera's way out and back: keepzoom)",
			run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RL and ns.RANGE_KEEP_KEY and ns.OpenOptions) then
				return r:Skip("Show for at least not loaded (Visions left out)")
			end
			local KEEP = 1.5
			r:Set("handleRangeHint", true)
			RowsAsNew(r, "auto", KEEP)
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookSelfHighlight", false)
			r:Set("rangeLookCamera", "breathe")
			r:Set("rangeLookEdge", "letterbox")
			RH.Fake(false)
			ns.RangeLooksRefresh()
			pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			local panel = _G.SettingsPanel or UIParent
			if ns.rangeVisionPickTab then ns.rangeVisionPickTab(1) end
			if ns.RefreshOptions then ns.RefreshOptions() end
			r:Sleep(0.3)
			local row = ns.rangePlaceRows and ns.rangePlaceRows.Camera
			if row and row.when then
				ScrollTo(row.when)
				ns.rangePlaceOpen("Camera", "when")
				r:Sleep(0.3)
				local pop, keep = ns.rangePlacePopup, ns.rangePlaceKeeps and ns.rangePlaceKeeps.Camera
				local inside = keep and pop and (ns.noRealLayout or (keep:GetRight() <= pop:GetRight() and keep:GetBottom() >= pop:GetBottom()
					and keep.title:GetRight() <= keep:GetLeft()))
				r:Verdict(keep ~= nil and keep:IsVisible() and inside and true or false,
					("Camera's When popup: its slider in it, its words clear of its bar (%s)"):format(tostring(keep and keep.title:GetText())))
				r:Shot("Camera's When popup, Show for at least under the buttons", { behind = panel })
				ns.rangePlaceClose()
				ScrollTo(nil)
			else
				r:Fail("Camera's row: missing")
			end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
			r:Sleep(0.3)
			local places = RH.Places()
			-- (Every frame: when each was up, and the zoom's turns.)
			local upAt, goneAt, crossAt, turns, lastZoom = {}, {}, nil, 0, nil
			local watcher = CreateFrame("Frame")
			watcher:SetScript("OnUpdate", function()
				local now, zoom = GetTime(), GetCameraZoom()
				for _, place in ipairs({ "Camera", "Edge" }) do
					if places[place].show then upAt[place] = upAt[place] or now
					elseif upAt[place] and not goneAt[place] then goneAt[place] = now end
				end
				if lastZoom and math.abs(zoom - lastZoom) > 0.5 then
					turns = turns + 1
					r:Log(("zoom asked %.2f to %.2f, %.2f s after it came up"):format(lastZoom, zoom, now - (upAt.Camera or now)))
				end
				lastZoom = zoom
				if upAt.Camera and not crossAt and now - upAt.Camera >= 0.3 then
					crossAt = now
					RH.Fake(true)
				end
			end)
			-- (An enemy targeted already: the page off and on again, so its looks
			-- come up fresh, hands off.)
			local has = UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target")
			if has then
				watcher:Hide()
				r:Set("handleRangeHint", false)
				ns.RangeHintRefresh()
				r:Sleep(1)
				watcher:Show()
				r:Set("handleRangeHint", true)
				ns.RangeHintRefresh()
			end
			r:Log("an enemy targeted before the wait: " .. tostring(has and true or false))
			r:WaitFor("Target any enemy, then hands off", { handsOff = has and true or nil, check = function()
				return upAt.Camera ~= nil
			end })
			r:Sleep(0.6)
			r:Shot("the range crossed, the letterbox still up", { before = 0 })
			r:Sleep(2.5)
			watcher:SetScript("OnUpdate", nil)
			RH.Fake(nil)
			for _, place in ipairs({ "Camera", "Edge" }) do
				local up = goneAt[place] and goneAt[place] - upAt[place]
				r:Verdict(up ~= nil and up >= KEEP - 0.05 and up <= KEEP + 0.25 and crossAt ~= nil,
					("%s: up %s s, the range crossed at %s s"):format(place, up and ("%.2f"):format(up) or "never gone",
					crossAt and ("%.2f"):format(crossAt - upAt.Camera) or "never"))
			end
			r:Log(("zoom moves asked: %d (their way and the zoom's return: keepzoom)"):format(turns))
		end },
		-- Camera breathes' moves with Show for at least: from 10 yards, once out
		-- and once back to where it was; from past your farthest zoom, none (run
		-- qb6b0: from 18.43 the game snapped it in to 15 and it stayed there; the
		-- keep step only counted moves and passed it). Offline: rangekeep.lua.
		{ key = "keepzoom", title = "Camera breathes: once out, once back, never in",
			proven = "q451a 2026-12-12: 9.99 to 11.49 and back; from 18.39, past the farthest, no move",
			needs = "an enemy you can target, any distance", run = function(r)
			local RH = ns.RangeHint
			if not (RH and ns.RANGE_KEEP_KEY and GetCameraZoom) then return r:Skip("Range Vision not loaded") end
			r:Set("handleRangeHint", true)
			RowsAsNew(r, "auto", 1.5)
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookSelfHighlight", false)
			RH.Fake(false)
			local function Foe() return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target") end
			r:WaitFor("Target any enemy, then hands off (no scrolling)", { handsOff = Foe() or nil, check = Foe })
			local yours = GetCameraZoom()
			local function ZoomTo(to)
				local by = to - GetCameraZoom()
				if by > 0 then CameraZoomOut(by) elseif by < 0 then CameraZoomIn(-by) end
				r:Sleep(1.5)
				return GetCameraZoom()
			end
			local low, high
			local watcher = CreateFrame("Frame")
			watcher:SetScript("OnUpdate", function()
				local zoom = GetCameraZoom()
				low, high = math.min(low or zoom, zoom), math.max(high or zoom, zoom)
			end)
			-- The look on, crossed 0.3 s after, then over: where the zoom went.
			local function Play(from)
				low, high = from, from
				RH.Fake(false)
				r:Set("rangeLookCamera", "breathe")
				ns.RangeLooksRefresh()
				ns.RangeHintRefresh()
				r:Sleep(0.3)
				RH.Fake(true)
				r:Sleep(0.7)
				local held = GetCameraZoom()
				r:Sleep(2)
				local after = GetCameraZoom()
				r:Set("rangeLookCamera", "none")
				ns.RangeLooksRefresh()
				r:Log(("from %.2f (farthest %s x 15): lowest %.2f, highest %.2f, 1 s in %.2f, after %.2f"):format(from,
					tostring(GetCVar("cameraDistanceMaxZoomFactor")), low, high, held, after))
				return held, after
			end
			local from = ZoomTo(10)
			local held, after = Play(from)
			r:Verdict(held > from + 1 and math.abs(after - from) < 0.1 and low > from - 0.1,
				("from %.2f: out to %.2f and still there after crossing, then back at %.2f"):format(from, held, after))
			-- Past the farthest: raised, zoomed out, given back.
			zoomMax = zoomMax or ns.CVarSet("Test: farthest zoom raised", "zoomed past your farthest",
				{ values = { cameraDistanceMaxZoomFactor = "2.6" } })
			ns.ApplyCVarSet(zoomMax, true)
			ZoomTo(18.4)
			ns.ApplyCVarSet(zoomMax, false)
			r:Sleep(1)
			from = GetCameraZoom()
			if from > 15 * (tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1) + 0.1 then
				after = select(2, Play(from))
				r:Verdict(math.abs(low - from) < 0.1 and math.abs(after - from) < 0.1,
					("from %.2f, past the farthest: the camera doesn't move (lowest %.2f, after %.2f)"):format(from, low, after))
			else
				r:Log(("past the farthest not made: %.2f once the limit was given back"):format(from))
			end
			watcher:SetScript("OnUpdate", nil)
			RH.Fake(nil)
			r:Verdict(Foe() and true or false, "the target kept to the end")
			ZoomTo(math.min(yours, 15 * (tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1)))
		end },
		-- The Target frame row (the user, 2026-12-12: "maybe we could add some
		-- stuff to the target frame itself too"): its row and looks in the menu,
		-- then both looks on the game's own target frame, its range stood in:
		-- gray and back to exactly what the game had; the ring thirds full, then
		-- closing with its glint, then gone; on a Style shape; in CineMode, gone
		-- or here with the frame. Every state rule: Tools/offline/rangeframe.lua.
		{ key = "targetframe", title = "Target frame: Faded portrait and Portrait ring on the real frame",
			proven = "q58b2 2026-12-12: the ring full by thirds, its glint, gone; inside a round and a hex portrait, under the dragon and level; in CineMode; the menu (its fade never asked the range, the step's fault: targetfade)",
			needs = "an enemy you can target, any distance (an elite shows the dragon over the ring too)", run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			-- (Both, as the menu does: with only the drawing refreshed, a row just
			-- switched on is never asked its range, q58b2's one fail.)
			local function Refresh()
				ns.RangeHintRefresh()
				ns.RangeLooksRefresh()
			end
			local frame = _G.TargetFrame
			local box = frame and frame.TargetFrameContainer
			local portrait = box and box.Portrait
			if not (RH and RL and RL.Frame and portrait and ns.OpenOptions) then
				return r:Skip("Range Vision or the game's target frame not here")
			end
			r:Set("handleRangeHint", true)
			RowsAsNew(r, "auto")
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookSelfHighlight", false)
			r:Set("rangeHintStyle", false) -- (the looks as they start)
			Refresh()
			-- The page: its row and its three looks, the preview's target frame.
			pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			local panel = _G.SettingsPanel or UIParent
			if ns.rangeVisionPickTab then ns.rangeVisionPickTab(1) end
			if ns.RefreshOptions then ns.RefreshOptions() end
			r:Sleep(0.3)
			local row = ns.rangePlaceRows and ns.rangePlaceRows.Frame
			if row and row.look then
				ScrollTo(row.look)
				ns.rangePlaceOpen("Frame", "look")
				r:Sleep(0.3)
				local words = {}
				for _, tile in ipairs(ns.rangePlaceTiles and ns.rangePlaceTiles.Frame or {}) do
					if tile:IsVisible() and tile.lookItem then words[#words + 1] = tile.lookItem.text end
				end
				r:Verdict(#words == 3 or (ns.noRealLayout and #words > 0), "Target frame's Look popup: " .. table.concat(words, ", "))
				r:Shot("Target frame's Look popup", { behind = panel })
				ns.rangePlaceClose()
				r:Set("rangeLookFrame", "fade")
				if ns.RefreshOptions then ns.RefreshOptions() end
				ScrollTo(nil)
				r:Sleep(1.5)
				r:Shot("the page, Faded portrait picked: its preview's target frame", { behind = panel })
			else
				r:Fail("Target frame's row: missing")
			end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
			r:Set("rangeLookFrame", "none")
			Refresh()
			r:Sleep(0.3)

			local function Enemy()
				return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target") and true or false
			end
			r:WaitFor("Target any enemy, then hands off", { handsOff = Enemy() or nil, check = Enemy })
			if InCombatLockdown() then
				r:WaitFor("Hands off: waiting for the fight to end", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			r:Prompt("Hands off: the looks on your target's frame", nil, 40, nil, true)
			-- (What the game has on the portrait, plain numbers or not.)
			local function Read()
				local pr, pg, pb = portrait:GetVertexColor()
				local gray = portrait.GetDesaturation and portrait:GetDesaturation()
				local a = portrait:GetAlpha()
				if not (Plain(pr) and Plain(pg) and Plain(pb) and Plain(gray) and Plain(a)) then return nil end
				return { pr or 1, pg or 1, pb or 1, gray or 0, a or 1 }
			end
			local function Say(s)
				return s and ("color %.2f %.2f %.2f, gray %.2f, alpha %.2f"):format(s[1], s[2], s[3], s[4], s[5]) or "secret"
			end
			local function Same(a, b)
				if not (a and b) then return false end
				for i = 1, 5 do if math.abs(a[i] - b[i]) > 0.01 then return false end end
				return true
			end
			local rank = box.BossPortraitFrameTexture
			r:Log(("target: %s, dragon shown %s, its frame shown %s at %s,%s to %s,%s (scale %s), left alone %s"):format(
				tostring(UnitClassification("target")), tostring(rank and rank:IsVisible()), tostring(frame:IsVisible()),
				tostring(frame:GetLeft()), tostring(frame:GetBottom()), tostring(frame:GetRight()), tostring(frame:GetTop()),
				tostring(frame:GetEffectiveScale()), tostring(ns.IsLeftAlone and ns.IsLeftAlone("TargetFrame"))))
			local own = Read()
			r:Log("the portrait as the game has it: " .. Say(own))

			-- Faded portrait.
			RH.FakeSteps(3, 3)
			RH.Fake(false)
			r:Set("rangeLookFrame", "fade")
			Refresh()
			r:Sleep(1.2)
			local far = Read()
			r:Verdict(far ~= nil and far[4] > 0.95 and own ~= nil and math.abs(far[1] - own[1] * 0.55) < 0.02 and math.abs(far[5] - own[5]) < 0.01,
				"out of range: gray and darker (" .. Say(far) .. ")")
			r:Shot("Faded portrait, out of range")
			RH.Fake(true)
			r:Sleep(1.2)
			local near = Read()
			r:Verdict(Same(near, own), "in range: exactly as the game had it (" .. Say(near) .. ")")
			r:Shot("Faded portrait, in range")

			-- Portrait ring, three attacks: none reach, two do, then all.
			local fr
			local function Ring()
				fr = RL.Frame()
				if not (fr and fr.track) then return nil end
				local arcs = 0
				for _, t in ipairs(fr.arcs) do arcs = arcs + t:GetAlpha() end
				return { arcs = arcs, track = fr.track:GetAlpha(), glint = fr.glint:GetAlpha(), whole = fr.whole:GetAlpha() }
			end
			local function Seen(s)
				return s and ("%.1f of 16 lit, track %.2f, glint %.2f, whole %.2f, %s"):format(s.arcs, s.track, s.glint, s.whole, tostring(fr.mode))
					or "no ring made"
			end
			RH.Fake(false)
			r:Set("rangeLookFrame", "portraitring")
			Refresh()
			r:Sleep(1.2)
			local ring = Ring()
			local after = Read()
			r:Verdict(ring ~= nil and ring.track > 0.2 and ring.arcs < 8, "the ring, three steps out: mostly empty (" .. Seen(ring) .. ")")
			r:Verdict(Same(after, own), "the ring leaves the portrait as the game had it (" .. Say(after) .. ")")
			r:Shot("Portrait ring, three steps out")
			RH.FakeSteps(1, 3)
			r:Sleep(1)
			local closer = Ring()
			r:Verdict(closer ~= nil and ring ~= nil and closer.arcs > ring.arcs + 2, "one step out: fuller (" .. Seen(closer) .. ")")
			r:Shot("Portrait ring, one step out")
			local most, glint = 0, 0
			local watcher = CreateFrame("Frame")
			watcher:SetScript("OnUpdate", function()
				local now = Ring()
				if now then most, glint = math.max(most, now.arcs), math.max(glint, now.glint) end
			end)
			RH.Fake(true)
			r:Sleep(2.5)
			watcher:SetScript("OnUpdate", nil)
			local gone = Ring()
			r:Verdict(most > 15 and glint > 0.3, ("in range: it closes (%.1f of 16) with a glint (%.2f)"):format(most, glint))
			r:Verdict(gone ~= nil and gone.arcs == 0 and gone.track == 0 and gone.glint == 0, "then gone (" .. Seen(gone) .. ")")

			-- On a Style shape: that shape's own ring, drawn inside it.
			RH.FakeSteps(1, 3)
			RH.Fake(false)
			for _, shape in ipairs({ "circle", "hex" }) do
				r:Set("styleGeneral", true)
				r:Set("ufStyle", true)
				r:Set("ufShape", shape)
				ns.RefreshUnitStyle()
				r:Sleep(0.5)
				Refresh()
				r:Sleep(1)
				local now = Ring()
				r:Verdict(now ~= nil and fr.shape == shape and (now.arcs > 0 or now.whole > 0), shape .. " portrait: the ring in it (" .. Seen(now) .. ")")
				r:Shot("Portrait ring on a " .. shape .. " portrait")
			end
			r:Set("ufStyle", false)
			r:Set("ufShape", "game")
			ns.RefreshUnitStyle()
			r:Sleep(0.5)
			Refresh()
			r:Sleep(0.8)
			local back = Ring()
			r:Verdict(back ~= nil and fr.mode == "round" and fr.shape == "game" and back.track > 0.2, "Style off again: the game's round one (" .. Seen(back) .. ")")

			-- In CineMode: with the frame, shown or hidden.
			if ns.IsCineModeOn and _G.Cinematic_ToggleCineMode then
				r:Keep("rangeFrameCine", true)
				r.cineAllowed = true
				if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
				r:Sleep(4)
				local cine = Ring()
				r:Log(("CineMode on %s: the target frame's alpha %s, %s"):format(tostring(ns.IsCineModeOn()), tostring(frame:GetEffectiveAlpha()), Seen(cine)))
				r:Verdict(fr ~= nil and not fr.parent:IsIgnoringParentAlpha() and not (fr.holder and fr.holder:IsIgnoringParentAlpha()),
					"CineMode: the ring fades with the target frame")
				r:Shot("CineMode: the target frame and its ring together", { before = 0.3 })
				if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
				r.cineAllowed = nil
				r:Sleep(2)
			end
			-- Off: nothing left on it.
			r:Set("rangeLookFrame", "none")
			Refresh()
			r:Sleep(0.5)
			local off, last = Ring(), Read()
			r:Verdict(off ~= nil and off.arcs == 0 and off.track == 0 and Same(last, own), "None picked: the frame as the game has it (" .. Say(last) .. ")")
			RH.Fake(nil)
			RH.FakeSteps(nil)
		end },
		-- q58b2's two left: Faded portrait on the real portrait, picked as the menu
		-- picks it, and the Portrait ring button's picture (its ring was drawn 58 px
		-- wide on a 30 px portrait).
		{ key = "targetfade", title = "Target frame: Faded portrait, and the ring's picture in the menu",
			proven = "q8353 2026-12-12: gray 1 and 0.55 dark out of range, exactly back in range; the button's ring inside its portrait",
			needs = "an enemy you can target, any distance, out of a fight", run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			local box = _G.TargetFrame and _G.TargetFrame.TargetFrameContainer
			local portrait = box and box.Portrait
			if not (RH and RL and RL.Frame and portrait and ns.OpenOptions) then
				return r:Skip("Range Vision or the game's target frame not here")
			end
			local function Refresh()
				ns.RangeHintRefresh()
				ns.RangeLooksRefresh()
			end
			r:Set("handleRangeHint", true)
			RowsAsNew(r, "auto")
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookSelfHighlight", false)
			r:Set("rangeHintStyle", false)
			Refresh()
			pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			if ns.rangeVisionPickTab then ns.rangeVisionPickTab(1) end
			local row = ns.rangePlaceRows and ns.rangePlaceRows.Frame
			if row and row.look then
				ScrollTo(row.look)
				ns.rangePlaceOpen("Frame", "look")
				r:Sleep(0.3)
				r:Shot("Target frame's Look popup: the ring inside its portrait", { behind = _G.SettingsPanel or UIParent })
				ns.rangePlaceClose()
				ScrollTo(nil)
			else
				r:Fail("Target frame's row: missing")
			end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
			local function Enemy()
				return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target") and true or false
			end
			r:WaitFor("Target any enemy, then hands off", { handsOff = Enemy() or nil, check = Enemy })
			local function Read()
				local pr, pg, pb = portrait:GetVertexColor()
				local gray = portrait.GetDesaturation and portrait:GetDesaturation()
				local a = portrait:GetAlpha()
				if not (Plain(pr) and Plain(pg) and Plain(pb) and Plain(gray) and Plain(a)) then return nil end
				return { pr or 1, pg or 1, pb or 1, gray or 0, a or 1 }
			end
			local function Say(s)
				return s and ("color %.2f %.2f %.2f, gray %.2f, alpha %.2f"):format(s[1], s[2], s[3], s[4], s[5]) or "secret"
			end
			local own = Read()
			r:Log("the portrait as the game has it: " .. Say(own))
			RH.FakeSteps(3, 3)
			RH.Fake(false)
			r:Set("rangeLookFrame", "fade")
			Refresh()
			r:Sleep(1.2)
			local far = Read()
			r:Log("the row: shown " .. tostring(RH.Places().Frame.show) .. ", " .. tostring(RH.Places().Frame.why))
			r:Verdict(far ~= nil and own ~= nil and far[4] > 0.95 and math.abs(far[1] - own[1] * 0.55) < 0.02 and math.abs(far[5] - own[5]) < 0.01,
				"out of range: gray and darker (" .. Say(far) .. ")")
			r:Shot("Faded portrait, out of range")
			RH.Fake(true)
			r:Sleep(1.2)
			local near = Read()
			local same = near ~= nil and own ~= nil
			for i = 1, 5 do if same and math.abs(near[i] - own[i]) > 0.01 then same = false end end
			r:Verdict(same, "in range: exactly as the game had it (" .. Say(near) .. ")")
			r:Shot("Faded portrait, in range")
			RH.Fake(nil)
			RH.FakeSteps(nil)
		end },
		-- The portrait ring's animations (2026-12-12, the user: "looks bad just
		-- static", then "could we make those all options?"): the popup's moving
		-- pictures, its Style tab's rows, then each on the real frame, two shots
		-- half a second apart. What only the game can say: whether a piece's alpha
		-- follows its animation's as the ring fades (read every frame), whether
		-- the loops run on at rest, and after the frame's hidden and shown.
		{ key = "ringanims", title = "Target frame: the Portrait ring's animations",
			proven = "q45b2 2026-12-12: all six loop at rest and after the frame's hidden and shown, the popup's pictures move, a hex portrait breathes (GetAlpha doesn't say an animated alpha)",
			needs = "an enemy you can target, any distance, out of a fight", run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			local frame = _G.TargetFrame
			if not (RH and RL and RL.Frame and frame and ns.OpenOptions and ns.RangeRingAnims) then
				return r:Skip("Range Vision or the game's target frame not here")
			end
			local function Refresh()
				ns.RangeHintRefresh()
				ns.RangeLooksRefresh()
			end
			local function Anim(value) r:Set("rangeLookFrameRingAnim", value) end
			r:Set("handleRangeHint", true)
			RowsAsNew(r, "auto")
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookSelfHighlight", false)
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("rangeLookFrameRingSpeed", 1)
			r:Set("rangeLookFrame", "portraitring")
			Anim("sweep")
			Refresh()
			local panel = _G.SettingsPanel or UIParent
			pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			if ns.rangeVisionPickTab then ns.rangeVisionPickTab(1) end
			local row = ns.rangePlaceRows and ns.rangePlaceRows.Frame
			if row and row.look then
				ScrollTo(row.look)
				ns.rangePlaceOpen("Frame", "look")
				r:Sleep(0.5)
				local list = ns.rangePlaceSwatches and ns.rangePlaceSwatches.Frame and ns.rangePlaceSwatches.Frame.portraitring or {}
				local moving = 0
				for _, swatch in ipairs(list) do
					local rig = swatch.scene and swatch.scene.unit and swatch.scene.unit.rig
					if rig and rig.moving and rig.moving.groups[1]:IsPlaying() then moving = moving + 1 end
				end
				r:Verdict(#list == 7 and (moving == 6 or ns.noRealLayout), ("the popup: %d animations, %d of them moving (Still isn't)"):format(#list, moving))
				r:Shot("the Look popup's animations", { behind = panel })
				r:Shot("the same, a second on", { behind = panel })
				if list[6] then list[6]:Click() end
				r:Sleep(0.2)
				r:Verdict(ns.db.rangeLookFrameRingAnim == "chase" and not (ns.rangePlacePopup and ns.rangePlacePopup:IsShown()),
					"Chase clicked: picked, the popup closed (" .. tostring(ns.db.rangeLookFrameRingAnim) .. ")")
				ScrollTo(nil)
			else
				r:Fail("Target frame's row: missing")
			end
			if ns.OpenRangeLookStyle then
				ns.rangeLookWanted = "rangeLookFrameRing"
				pcall(ns.OpenRangeLookStyle, "rangeLookFrameRing")
				r:Sleep(1)
				r:Shot("the ring's Style tab: Animation and Speed", { behind = panel })
			end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end

			local function Enemy()
				return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target") and true or false
			end
			r:WaitFor("Target any enemy, then hands off", { handsOff = Enemy() or nil, check = Enemy })
			if InCombatLockdown() then
				r:WaitFor("Hands off: waiting for the fight to end", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			r:Prompt("Hands off: each animation on your target's frame", nil, 40, nil, true)
			RH.FakeSteps(2, 3)
			RH.Fake(false)
			local fr
			-- (Its loops playing, and the first piece's alpha as the game has it.)
			local function Now()
				fr = RL.Frame()
				local m = fr and fr.moving
				local on = 0
				for _, group in ipairs(m and m.groups or {}) do if group:IsPlaying() then on = on + 1 end end
				return m and m.kind or "still", on, m and m.pieces[1]:GetAlpha() or 0
			end
			for _, each in ipairs(ns.RangeRingAnims()) do
				Anim(each[1])
				Refresh()
				r:Sleep(0.9)
				local kind, on = Now()
				r:Verdict(kind == each[1] and (on > 0) == (each[1] ~= "still") and not RL.State().watching,
					("%s: %s, %d loops on, our own frames at rest %s"):format(each[2], kind, on, tostring(not RL.State().watching)))
				r:Shot(each[2] .. " on the target frame")
			end
			-- Coming into range and out: the piece's alpha read every frame, no jump
			-- over 0.35 (Live tips: 0.2 to 1 and back by itself).
			Anim("tips")
			Refresh()
			r:Sleep(1)
			local last, jump, low, high, line = nil, 0, 1, 0, {}
			local watcher = CreateFrame("Frame")
			watcher:SetScript("OnUpdate", function()
				local _, on, a = Now()
				if not Plain(a) then return end
				if on > 0 then low, high = math.min(low, a), math.max(high, a) end
				if last then jump = math.max(jump, math.abs(a - last)) end
				last = a
				if #line < 160 then line[#line + 1] = ("%.2f"):format(a) end
			end)
			r:Sleep(1.2)
			local rest, restLow = high, low
			RH.Fake(true)
			r:Sleep(1.6)
			local _, left = Now()
			r:Log("Live tips' alpha, each frame: " .. table.concat(line, " "))
			r:Log(("at rest %.2f to %.2f, the biggest change in a frame %.2f"):format(restLow, rest, jump))
			r:Verdict(left == 0 and last == 0, "in range: closed, its loops stopped")
			-- (The same alpha all through a pulse: the game doesn't say the animated
			-- one, so nothing to judge by; the shots then.)
			if rest - restLow < 0.1 then
				r:Log("GetAlpha doesn't follow the animation here: the jump not judged")
			else
				r:Verdict(jump < 0.35, ("no jump as it goes (%.2f in a frame)"):format(jump))
			end
			RH.Fake(false)
			r:Sleep(1)
			watcher:SetScript("OnUpdate", nil)
			-- The frame hidden and shown (the target let go and back does this): still moving.
			local parent = fr and fr.moving and fr.moving.pieces[1]:GetParent()
			if parent and not InCombatLockdown() then
				frame:Hide()
				r:Sleep(0.3)
				local _, hidden = Now()
				frame:Show()
				r:Sleep(0.3)
				local _, again = Now()
				r:Verdict(again == 2, ("the frame hidden and shown: %d loops on while hidden, %d after"):format(hidden, again))
			end
			-- A Style shape with no way round: it breathes instead.
			Anim("sweep")
			r:Set("ufStyle", true)
			r:Set("ufShape", "hex")
			ns.RefreshUnitStyle()
			r:Sleep(0.5)
			Refresh()
			r:Sleep(0.8)
			local kind = Now()
			r:Verdict(kind == "breathe", "a hex portrait, Sweep picked: it breathes (" .. kind .. ")")
			r:Shot("a hex portrait breathing")
			r:Set("ufStyle", false)
			r:Set("ufShape", "game")
			ns.RefreshUnitStyle()
			r:Set("rangeLookFrame", "none")
			Refresh()
			r:Sleep(0.4)
			local _, off = Now()
			r:Verdict(off == 0, "None picked: nothing left moving")
			RH.Fake(nil)
			RH.FakeSteps(nil)
		end },
		-- A really far enemy as your target shows only its name (the user,
		-- 2026-12-12: "by default if i target a really far enemy the nameplate
		-- shows up but with range vision i only see the name"). Range Vision has
		-- no code that hides a plate, so each state is looked at on the real
		-- target: has it a plate, does the bar on it show. All in CineMode: Range
		-- Vision on, off, on, then plates out to 100 yards. Your one action: target the enemy.
		-- (Don't queue it to hunt for one: Your target's row keeps its nameplate
		-- on, so there's none to find at will, the user in q2644. The watch at the
		-- end of this file catches one as it happens.)
		{ key = "fartarget", title = "A really far target: its nameplate with Range Vision on and off",
			needs = "OUTSIDE a dungeon, an enemy really far away that shows only its name when you target it, out of a fight", run = function(r)
			-- (qeef9 ran in The Hall of Thanes, where CineMode kept no enemy plates on then: skipped.)
			if ns.PlateSuffix() == "Instances" then
				r:WaitFor("GO OUTSIDE the dungeon, somewhere you can see a long way.",
					{ check = function() return ns.PlateSuffix() ~= "Instances" and not InCombatLockdown() end })
			end
			if InCombatLockdown() then return r:Skip("in a fight: plate settings can't change") end
			r.cineAllowed = true
			local function Cine(on)
				if ns.IsCineModeOn and _G.Cinematic_ToggleCineMode and (ns.IsCineModeOn() and true or false) ~= on then
					_G.Cinematic_ToggleCineMode()
				end
			end
			local function Vision(on)
				r:Set("handleRangeHint", on)
				if ns.RangeHintRefresh then ns.RangeHintRefresh() end
				if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
			end
			-- (A frame's alpha through its parents, up to the plate; a secret or an error said.)
			local function Seen(frame)
				if not frame then return "none" end
				local ok, visible, alpha = pcall(function()
					-- (Text has no GetEffectiveAlpha: its own alpha. qeb3d read "error".)
					local parent = not frame.GetEffectiveAlpha and frame:GetParent()
					-- (A text's times its frame's: qdf52 said 1.00 for a name on a plate at 0.04.)
					return frame:IsVisible(), frame.GetEffectiveAlpha and frame:GetEffectiveAlpha()
						or frame:GetAlpha() * (parent and parent:GetEffectiveAlpha() or 1)
				end)
				if not ok then return "error" end
				if not (Plain(visible) and Plain(alpha)) then return "secret" end
				return ("%s %.2f"):format(visible and "up" or "hidden", alpha), visible and alpha > 0.05
			end
			local function Look(label)
				local plate = C_NamePlate.GetNamePlateForUnit("target")
				local uf = plate and plate.UnitFrame
				local bar, barUp = Seen(uf and (uf.healthBar or uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar))
				local st = ns.RangeHint and ns.RangeHint.State and ns.RangeHint.State() or {}
				r:Log(("%s: target's plate %s, frame %s, bar %s, name %s | CineMode %s, Range Vision %s (%s, reaches %s), brackets %s"):format(
					label, plate and "yes" or "NONE", (Seen(uf)), bar, (Seen(uf and uf.name)), tostring(ns.IsCineModeOn()),
					tostring(ns.RangeHintOn()), tostring(st.why), tostring(st.reaches), tostring(ns.db.rangeLookPlate)))
				r:Log(("  ShowEnemies %s, ShowAll %s, MaxDistance %s, CheckDistanceForTarget %s, HostleNPC name %s, NPC name %s, unit visible %s"):format(
					tostring(GetCVar("nameplateShowEnemies")), tostring(GetCVar("nameplateShowAll")), tostring(GetCVar("nameplateMaxDistance")),
					tostring(GetCVar("nameplateCheckDistanceForTarget")), tostring(GetCVar("UnitNameHostleNPC")),
					tostring(GetCVar("UnitNameNPC")), tostring(UnitIsVisible("target"))))
				-- (A plate the game locks is only in the second list. How far: the game's own checks.)
				local okLocked, locked = pcall(C_NamePlate.GetNamePlateForUnit, "target", true)
				local far = {}
				for i = 1, 4 do
					local okFar, near = true, "fight" -- (blocked in one)
					if not InCombatLockdown() then okFar, near = pcall(CheckInteractDistance, "target", i) end
					far[i] = okFar and tostring(near) or "error"
				end
				r:Log(("  locked plate %s, plates %d, level %s, names kept on plates %s, interact distances %s, place %s"):format(
					tostring(okLocked and locked ~= nil), #(C_NamePlate.GetNamePlates() or {}), tostring(ns.plates.level),
					tostring(ns.plates.NamesOnPlates("HostileNPCs", false)), table.concat(far, " "), tostring(ns.PlateSuffix() or "open world")))
				return (plate and "plate" or "no plate") .. (barUp and ", bar up" or ", no bar")
			end
			-- (The user always plays in CineMode: the whole step runs in it.)
			Cine(true)
			Vision(true)
			r:Sleep(1.5)
			local function Foe() return UnitExists("target") and not ns.RangeTargetWhyNot() end
			-- (Every target you pick meanwhile, read as it's picked, its plate's fade
			-- done, and later: what a click shows, not only what it settles at.)
			local picks = 0
			farWatch = farWatch or CreateFrame("Frame")
			farWatch:RegisterEvent("PLAYER_TARGET_CHANGED")
			farWatch:SetScript("OnEvent", function()
				picks = picks + 1
				local pick = picks
				if pick > 12 or not Foe() then return end
				for _, after in ipairs({ 0.1, 0.6, 2 }) do
					C_Timer.After(after, function()
						if pick == picks and Foe() then Look(("pick %d, %.1f s on"):format(pick, after)) end
					end)
				end
			end)
			if Foe() then picks = 1 end -- (one targeted already)
			-- (Only a target without its nameplate goes on: qeb3d ran on one with it.
			-- Read here, not asked: the user on qdf52's box, three buttons and four
			-- things to do in it, 2026-12-12: "this is so confusing".)
			local function NameOnly()
				local plate = C_NamePlate.GetNamePlateForUnit("target")
				local uf = plate and plate.UnitFrame
				local _, up = Seen(uf and (uf.healthBar or uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar))
				return not up
			end
			local since, pickOf, found = 0, 0, false
			local ask = "Target the farthest enemy you can see."
			repeat
				local why, button = r:WaitFor(ask, { buttons = { "Can't find one" }, check = function()
					if picks ~= pickOf then pickOf, since = picks, GetTime() end
					-- (2 s on the same target: its nameplate's fade is done.)
					return picks > 0 and Foe() and GetTime() - since >= 2 and true or false
				end })
				if why == "button" and button == "Can't find one" then break end
				found = Foe() and NameOnly()
				if not found then
					ask = "That one has its nameplate. Target one farther away."
					local had = picks
					why = r:WaitFor(ask, { buttons = { "Can't find one" }, check = function() return picks ~= had end })
					if why == "button" then break end
				end
			until found
			farWatch:UnregisterAllEvents()
			r:Log(("targets picked while looking: %d"):format(picks))
			if not found then
				r.cineAllowed = nil
				return r:Skip("no target showed only its name: each one picked is logged above")
			end
			Look("found one without its nameplate")
			r:Shot("the far target, only its name, Range Vision on")
			r:Prompt("Hands off: stand still, keep your target", nil, 25, nil, true)
			-- (What /cine why says of the plates here.)
			local okWhy, items = pcall(ns.PlateItemsWhy)
			for i, item in ipairs(okWhy and type(items) == "table" and items or {}) do
				if i > 6 then break end
				local why = {}
				for _, reason in ipairs(item.reasons or {}) do why[#why + 1] = tostring(reason.text) end
				r:Log(("  why: %s, %s: %s"):format(tostring(item.title), tostring(item.status), table.concat(why, "; ")))
			end
			-- (Past nameplateMaxDistance, 60 here? The same target at 100.)
			farPlates = farPlates or ns.CVarSet("Test: plates at 100 yards", "a far target's plate at the longest distance",
				{ secure = true, playerWins = true, values = { nameplateMaxDistance = "100" } })
			local got = {}
			for _, stage in ipairs({ { "on", true }, { "off", false }, { "on again", true }, { "on, plates at 100 yards", true, true } }) do
				if stage[3] then ns.ApplyCVarSet(farPlates, true) end
				Vision(stage[2])
				r:Sleep(2)
				got[stage[1]] = Look("Range Vision " .. stage[1])
				r:Shot("far target: Range Vision " .. stage[1])
			end
			ns.ApplyCVarSet(farPlates, false)
			if not Foe() then r:Fail("the target was lost before the end: the last looks don't count") end
			r:Verdict(got.on == got.off and got["on again"] == got.off, ("the same with Range Vision on (%s), off (%s), on again (%s)"):format(
				got.on, got.off, got["on again"]))
			r:Log(("plates at 100 yards: %s"):format(got["on, plates at 100 yards"]))
			r.cineAllowed = nil
		end },
		-- The line at one speed, near or far (the user, 2026-12-12: "faster if they
		-- are far away and slow if they are close ... should be one constant fast
		-- rate"): stand-in clicks straight above you, 0.08, 0.25 and 0.45 of the
		-- screen away, each shape. Measured on each frame: the head where its age
		-- at Speed puts it, and the landing on the first frame past its way. Then
		-- near and far clicks in turn while one question asks how it looks.
		-- Offline: Tools/offline/rangelooks.lua ("from N px").
		{ key = "clickspeed", title = "Click line: one speed, near or far",
			needs = "a live enemy as your target, any distance",
			proven = "q0d03 2026-12-12: the user's answer Right; 8 of 9 flights landed within a frame of their own click's way at Speed (its 8 fails: other clicks read as its own, fixed; Lightning from near not measured)",
			run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RH.FakeSteps and RL and RL.Click and RL.frames.clickBeams) then
				return r:Skip("no click line (Visions left out, or no Lines on this client)")
			end
			r:Set("handleRangeHint", true)
			r:Set("rangeHintX", ns.DEFAULTS.rangeHintX)
			r:Set("rangeHintY", ns.DEFAULTS.rangeHintY)
			RowsAsNew(r)
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("styleGeneral", true)
			r:Set("rangeHintStyle", true)
			r:Set("rangeLookClickSpeed", ns.DEFAULTS.rangeLookClickSpeed)
			r:Set("rangeLookClick", "tracer")
			ns.RangeLooksRefresh()
			if not (ns.RangeTargetOK and ns.RangeTargetOK()) then
				r:WaitFor("Target any live enemy (any distance; no need to fight it)", { check = function()
					return ns.RangeTargetOK and ns.RangeTargetOK()
				end })
			end
			RH.FakeSteps(1, 1)
			RH.Fake(false) -- (the looks show with the mark's frame up)
			r:Sleep(0.6)
			local F, speed = RL.frames, ns.DEFAULTS.rangeLookClickSpeed
			local tall = F.clickLayer:GetHeight()
			local function ClickAt(share)
				local x, y = RL.Landing()
				RL.Click(x, y + share * tall * F.clickLayer:GetEffectiveScale(), false)
			end
			-- (One flight's frames: from is the click's age its watch started at.)
			local flight
			local watcher = CreateFrame("Frame")
			watcher:SetScript("OnUpdate", function()
				local click = flight and RL.ClickState()
				-- (Its own click only: run q0d03 read other clicks on enemies,
				-- landing at their own distance's time, as this one's.)
				if not click or click ~= flight.own or not click.way or click.age == flight.age then return end
				if F.clickHit:GetAlpha() > 0 then
					if not flight.landed then flight.landed, flight.before = click.age, flight.age end
				elseif not flight.landed and F.clickHead:GetAlpha() > 0 then
					local _, _, _, _, y = F.clickHead:GetPoint(1)
					flight.top = flight.top or y + click.age / speed * tall -- (where it started, by its speed)
					flight.off = math.max(flight.off or 0, math.abs(flight.top - y - click.age / speed * tall))
				end
				flight.age, flight.way = click.age, click.way
				flight.frames = flight.frames + 1
			end)
			for _, shape in ipairs({ "tracer", "bolt", "lightning" }) do
				r:Set("rangeLookClick", shape)
				ns.RangeLooksRefresh()
				for _, share in ipairs({ 0.08, 0.25, 0.45 }) do
					-- (The first line free, whose pieces are read: this click takes it.)
					local since = GetTime()
					while RL.ClickState() and GetTime() - since < 5 do r:Sleep(0.05) end
					ClickAt(share)
					flight = { age = 0, frames = 0, own = RL.ClickState() }
					r:Sleep(1)
					local f = flight
					flight = nil
					local due = share * speed
					r:Log(("%s, %.2f of the screen away: way %s, %d frames, landed at %s s (the frame before %s), due %.3f s, head at most %s px off"):format(
						shape, share, tostring(f.way), f.frames, tostring(f.landed), tostring(f.before), due, tostring(f.off)))
					r:Verdict(f.way and math.abs(f.way - share) < 0.01 and f.landed and f.landed >= due - 0.005 and f.before <= due + 0.005
						and (f.off or 0) < 2 or false, ("%s, %.2f of the screen away: there at its speed"):format(shape, share))
				end
			end
			watcher:SetScript("OnUpdate", nil)
			r:Set("rangeLookClick", "tracer")
			ns.RangeLooksRefresh()
			local turn = 0
			local ticker = C_Timer.NewTicker(1, function()
				if not ns.TestKit.Running() then return end
				turn = turn + 1
				ClickAt(turn % 2 == 1 and 0.12 or 0.45)
			end, 120)
			local _, answer = r:WaitFor("Watch the line: a near click, then a far one, in turn. How's its speed?",
				{ buttons = { "Right", "Too fast", "Too slow" } })
			ticker:Cancel()
			r:Log(("answer: %s (Speed %.2f s a screen height)"):format(tostring(answer), speed))
			r:Verdict(answer == "Right", "its speed looks right, near and far (" .. tostring(answer) .. ")")
			RH.Fake(nil)
			RH.FakeSteps(nil)
		end },
		{ key = "clickdead", title = "Click line: clicking a dead mob draws no line", run = function(r)
			local RL = ns.RangeLooks
			if not (RL and RL.ClickState and ns.RangeTargetWhyNot) then return r:Skip("no click line (Visions left out)") end
			r:Set("handleRangeHint", true)
			r:Set("rangeLookClick", "tracer") -- (a list since 2026-12-05)
			RowsAsNew(r)
			-- (And a nameplate look, 2026-12-03: the master gate keeps it off a corpse too.)
			r:Set("rangeLookPlate", "brackets")
			if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
			local before = ns.rangeClickProbe
			r:WaitFor("Click a dead mob (its body) to target it", {
				check = function()
					return ns.rangeClickProbe ~= before and UnitExists("target") and UnitIsDeadOrGhost("target") and "targeted"
				end,
			})
			local probe = ns.rangeClickProbe or {}
			r:Log(("at the target change: last mouse press %s s before, whyNot %s, line drawn %s"):format(
				tostring(probe.downAge), tostring(probe.whyNot), tostring(probe.drawn)))
			r:Verdict(probe.whyNot == "target dead", "the dead mob is turned away: " .. tostring(probe.whyNot))
			r:Verdict(probe.drawn == false and RL.ClickState() == nil, "no click line for a dead mob")
			r:Sleep(0.3) -- (the mark's own check, ten times a second)
			local st = ns.RangeHint and ns.RangeHint.State and ns.RangeHint.State() or {}
			r:Verdict(not st.out and st.why == "target dead", "and no mark: " .. tostring(st.why))
			local looks = RL.State()
			r:Verdict(st.foe == false and not looks.plateShown, ("the master gate: no brackets on the corpse (foe %s, plate %s)"):format(
				tostring(st.foe), tostring(looks.plateShown)))
			r:Shot("a dead mob clicked: no click line, no mark, no brackets")
		end },
		-- Melee range (the user 2026-12-02): the spell list's Melee range asks your
		-- first melee attack on your bars (not Auto Attack: it answers nothing,
		-- rule retail.spellrange.plain-in-combat). Not known on Forever: whether
		-- a melee attack answers in range or not, out of a fight and in one, and
		-- in a form that isn't its own (a druid's Claw out of Cat Form). Your one
		-- action: walk up to a mob and attack it.
		{ key = "melee", title = "Melee range: your melee attack's answer, walking in and in a fight",
			proven = "qa509 2026-12-02: Bash in Cat Form, 45 out / 2 in walking, 31 in in the fight, 0 secret", run = function(r)
			local RH = ns.RangeHint
			local _, _, melee = RH.Spells()
			if not (melee and melee[1]) then
				return r:Skip("no melee attack on your bars (a druid: put Claw on Cat Form's bar)")
			end
			local names = {}
			for _, id in ipairs(melee) do
				-- (Each with the range the game gives it: run qa509 had Growl among them.)
				local info = C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
				names[#names + 1] = ("%s (%d, range %s)"):format(C_Spell.GetSpellName and C_Spell.GetSpellName(id) or "?", id,
					tostring(info and info.maxRange))
			end
			r:Log("melee attacks on your bars, first asked: " .. table.concat(names, ", "))
			r:Set("handleRangeHint", true)
			r:Set(ns.RangeHintSpellKey(), "melee")
			if ns.RangeHintRefresh then ns.RangeHintRefresh() end
			r:Verdict(RH.Chosen() == melee[1], "Melee range picked: it asks " .. names[1])
			local spell = melee[1]
			-- Every answer, counted by when it came: walking in (no fight) and in a fight.
			local tally = { calm = { yes = 0, no = 0, none = 0, secret = 0 }, fight = { yes = 0, no = 0, none = 0, secret = 0 } }
			local function Sample()
				if not UnitExists("target") then return end
				local ok, v = pcall(C_Spell.IsSpellInRange, spell, "target")
				local t = InCombatLockdown() and tally.fight or tally.calm
				if not ok or v == nil then t.none = t.none + 1
				elseif issecretvalue and issecretvalue(v) then t.secret = t.secret + 1
				elseif v then t.yes = t.yes + 1 else t.no = t.no + 1 end
			end
			-- (After the click line's step: that mob's your target. Far, then in melee.)
			r:WaitFor(UnitExists("target") and "Walk up to your target and attack it"
				or "Target a mob, walk up to it and attack it", {
				check = function()
					Sample()
					return InCombatLockdown() and UnitExists("target") and "fight"
				end,
			})
			for _ = 1, 30 do
				Sample()
				r:Sleep(0.1)
			end
			local shape = GetShapeshiftFormID and GetShapeshiftFormID()
			for when, t in pairs(tally) do
				r:Log(("%s: in range %d, out %d, no answer %d, secret %d (form %s)"):format(when, t.yes, t.no, t.none, t.secret,
					tostring(shape)))
			end
			r:Verdict(tally.calm.no > 0, "walking in: it answered out of range while you were far")
			r:Verdict(tally.fight.yes + tally.calm.yes > 0, "in melee: it answered in range")
			r:Verdict(tally.fight.secret == 0 and tally.fight.yes + tally.fight.no > 0,
				"in a fight: plain answers, never secret")
			local st = RH.State()
			r:Log(("Range Vision now: out %s, why %s, spell %s"):format(tostring(st.out), tostring(st.why), tostring(st.spell)))
			r:Shot("in melee with Melee range picked")
		end },
		-- Two rows, two spells (the user, 2026-12-11: "maybe you want one for
		-- frost shock and lighting bolt and melle range"): Under you on Melee,
		-- the plate on your longest attack, each by its own answer (stand-ins,
		-- per spell: no walking); then the Whens: While in range on the plate,
		-- Coming into range under you (for ARRIVE_HOLD, then gone).
		-- The Sound row (the user, 2026-12-12; Tools/range-vision-sound-plan.md):
		-- its page, its popup beside the Sounds panel, each crossing's sound with
		-- a stand-in range answer, and how long each of our eight runs (their
		-- lengths in CombatSounds.lua were a guess). Your one action: an enemy targeted.
		{ key = "sound", title = "The Sound row: its page, the Sounds panel, a sound in and one out",
			needs = "an enemy you can target, any distance; the game's sound on",
			proven = "q53ac 2026-12-12: 10/10, each crossing's sound once, the Sounds panel beside the settings on its first open",
			run = function(r)
			local RH = ns.RangeHint
			if not (RH and RH.Sound and ns.OpenSoundPicker) then return r:Fail("the Sound row's code not loaded") end
			r:Log(("sound: all %s, effects %s at %s, master %s"):format(tostring(GetCVar("Sound_EnableAllSound")),
				tostring(GetCVar("Sound_EnableSFX")), tostring(GetCVar("Sound_SFXVolume")), tostring(GetCVar("Sound_MasterVolume"))))
			if GetCVar("Sound_EnableAllSound") ~= "1" or GetCVar("Sound_EnableSFX") == "0" then
				return r:Skip("the game's sound or its effects are off: nothing would play")
			end
			r:Set("handleRangeHint", true)
			RowsAsNew(r, "auto")
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookSelfHighlight", false)
			r:Set("rangePlaceAlwaysSound", true)
			r:Set(ns.RangeHintSpellKey("Sound"), "auto")
			r:Set("rangeSoundIn", 206593)
			r:Set("rangeSoundOut", 206823)
			ns.RangeHintRefresh()
			r:WaitFor("Target an enemy (any distance)", { handsOff = (UnitExists("target") and not ns.RangeTargetWhyNot()) or nil,
				check = function() return UnitExists("target") and not ns.RangeTargetWhyNot() and "an enemy" end })
			r:Prompt("Hands off: a few short sounds, then the page", nil, 60, nil, true)
			-- The crossings, the game's range stood in, and the game's own ambience left alone.
			local s, ambience = RH.Sound(), GetCVar("Sound_AmbienceVolume")
			local real = ns.PlayOwnSound
			ownSound = real
			local took = {}
			-- (In CineMode, as the user always plays: its Show in row on Always.)
			r.cineAllowed = true
			local function Cine(on)
				if ns.IsCineModeOn and _G.Cinematic_ToggleCineMode and (ns.IsCineModeOn() and true or false) ~= on then
					_G.Cinematic_ToggleCineMode()
				end
			end
			Cine(true)
			ns.PlayOwnSound = function(id) local ok = real(id) took[#took + 1] = { id, ok, GetTime() } return ok end
			local function Took(from)
				local words = {}
				for i = from, #took do words[#words + 1] = ("%d %s"):format(took[i][1], took[i][2] and "played" or "REFUSED") end
				return #words > 0 and table.concat(words, ", ") or "none"
			end
			RH.Fake(false)
			r:Sleep(1.2)
			local n = #took
			RH.Fake(true)
			r:Sleep(1.5)
			local into = Took(n + 1)
			r:Verdict(#took == n + 1 and took[n + 1][1] == 206593 and took[n + 1][2], "into range: " .. into)
			RH.Fake(false)
			r:Sleep(1.5)
			r:Verdict(#took == n + 2 and took[n + 2][1] == 206823 and took[n + 2][2], "out of range: " .. Took(n + 2))
			n = #took
			for i = 1, 5 do RH.Fake(i % 2 == 1) r:Sleep(0.12) end
			r:Sleep(1.5)
			r:Verdict(#took == n + 1, "five crossings in 0.6 s: one sound (" .. Took(n + 1) .. ")")
			r:Verdict(GetCVar("Sound_AmbienceVolume") == ambience, "your Ambience volume as it was: " .. tostring(ambience))
			r:Log("CineMode during the crossings: " .. tostring(ns.IsCineModeOn and ns.IsCineModeOn()))
			Cine(false)
			r.cineAllowed = nil
			ns.PlayOwnSound, ownSound = real, nil
			RH.Fake(nil)
			r:Log(("the real answer now: %s, spell %s, reaches %s"):format(tostring(s.why), tostring(s.spell), tostring(s.reaches)))
			-- Each of ours: taken by the game, and how long it runs.
			local ended = {}
			local ear = CreateFrame("Frame")
			pcall(ear.RegisterEvent, ear, "SOUNDKIT_FINISHED")
			ear:SetScript("OnEvent", function(_, _, handle) ended[handle] = GetTime() end)
			local refused = {}
			for _, id in ipairs({ 206593, 206823, 856, 857, 5274, 5275, 218229, 218517 }) do
				local from = GetTime()
				local ok, will, handle = pcall(PlaySound, id, "SFX", false, true)
				if ok and will and handle then
					while not ended[handle] and GetTime() - from < 6 do r:Sleep(0.05) end
					r:Log(("length: %d %s: %s (listed %.1f s)"):format(id, ns.CombatSoundName(id),
						ended[handle] and ("%.2f s"):format(ended[handle] - from) or "no end in 6 s", ns.COMBAT_SOUND[id][4]))
					if not ended[handle] then pcall(StopSound, handle, 100) end
				else
					refused[#refused + 1] = tostring(id)
					r:Log(("length: %d %s: refused (%s)"):format(id, ns.CombatSoundName(id), tostring(will)))
				end
				r:Sleep(0.3)
			end
			ear:UnregisterAllEvents()
			r:Verdict(#refused == 0, "the game plays all eight (refused: " .. (#refused > 0 and table.concat(refused, ", ") or "none") .. ")")
			-- The page: the row, its popup, the Sounds panel beside it.
			pcall(ns.OpenOptions, "Range Vision")
			r:Sleep(0.8)
			local panel = _G.SettingsPanel or UIParent
			if ns.rangeVisionPickTab then ns.rangeVisionPickTab(1) end
			if ns.RefreshOptions then ns.RefreshOptions() end
			r:Sleep(0.3)
			local row = ns.rangePlaceRows and ns.rangePlaceRows.Sound or {}
			if row.look then ScrollTo(row.look) end
			r:Sleep(0.3)
			local bad = {}
			for _, part in ipairs({ "name", "look", "range", "when", "hear" }) do
				local f = row[part]
				if not (f and f:IsVisible()) then
					bad[#bad + 1] = part .. " not shown"
				else
					for _, hit in ipairs(r:Overlaps(f, panel)) do bad[#bad + 1] = part .. " over " .. hit end
				end
			end
			r:Verdict(#bad == 0, ("the row shown and clear, says %s / %s / %s (%s)"):format(tostring(row.look and row.look:GetText()),
				tostring(row.range and row.range:GetText()), tostring(row.when and row.when.words:GetText()),
				#bad > 0 and table.concat(bad, "; ") or "ok"))
			r:Shot("Alerts: the Sound row", { behind = panel })
			local pop = ns.rangePlaceOpen and ns.rangePlaceOpen("Sound", "look")
			local lines = ns.rangeSoundLines
			if not (pop and lines) then return r:Fail("its popup didn't open") end
			r:Sleep(0.3)
			r:Shot("the popup: Coming in, Going out", { behind = panel })
			lines[1].change:Click()
			r:Sleep(0.5)
			local picker = _G.CinematicCombatSoundPicker
			local apart = picker and picker:IsVisible() and (picker:GetLeft() * picker:GetEffectiveScale() >= pop:GetRight() * pop:GetEffectiveScale()
				or picker:GetRight() * picker:GetEffectiveScale() <= pop:GetLeft() * pop:GetEffectiveScale())
			r:Verdict(picker and picker:IsVisible() and pop:IsShown(), "Change: the Sounds panel up, the popup still there")
			r:Verdict(apart, "the panel beside the popup, not over it")
			r:Shot("the Sounds panel from Coming in", { behind = { panel, picker } })
			if picker then
				picker.rows[3].pick:Click()
				r:Sleep(0.6)
				local now, out = ns.RangeSounds()
				r:Verdict(now == picker.list[3][1] and out == 206823 and lines[1].said:GetText() == ns.CombatSoundName(now),
					("a pick takes the last one's place, its line says so: %s"):format(tostring(lines[1].said:GetText())))
			end
			lines[1].none:Click()
			r:Sleep(0.3)
			r:Verdict(ns.RangeSounds() == 0 and row.when.words:GetText() == ns.L["Going out"] and not (picker and picker:IsShown()),
				"None: coming in off, When says " .. tostring(row.when.words:GetText()) .. ", the panel closed")
			ns.rangePlaceClose()
			do
				local sub = ns.rangePlaceSubs and ns.rangePlaceSubs.Sound
				if sub then
					sub.pill:Click()
					r:Sleep(0.4)
					r:Shot("Show in: the Sound row", { behind = panel })
					sub.pill:Click()
				end
			end
			for _, slot in ipairs(ns.RANGE_ALL_PLACES) do ns.RangeRowPin(slot, nil) end
			ScrollTo(nil)
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
		end },
		-- Row copies (the user, 2026-12-18; Tools/range-copies-plan.md): three rows on the
		-- nameplate, a look each (brackets, arrows, beacon), the short spell on the first
		-- and the long one on the other two; then the page's Duplicate row and Remove.
		{ key = "copies", title = "row copies: three nameplate rows, a look each, and the page's Duplicate row and Remove",
			handsOff = true, needs = "an enemy you can target, any distance", run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RL and RH.Places and ns.RANGE_SLOTS) then
				return r:Fail("Range Vision's row copies not loaded")
			end
			local bar, yards, melee = RH.Spells()
			local hit, far = melee and melee[1], nil
			for _, id in ipairs(bar or {}) do if id ~= hit then far = id break end end
			if not hit and bar and #bar >= 2 and yards[bar[#bar]] < yards[bar[1]] then hit, far = bar[#bar], bar[1] end
			if not (hit and far) then
				return r:Skip(("needs two attacks of different reach on your bars (short %s, long %s)"):format(
					tostring(hit), tostring(far)))
			end
			r:Log(("the first row: %s (%s yd), the copies: %s (%s yd)"):format(tostring(C_Spell.GetSpellName(hit)),
				tostring(yards[hit]), tostring(C_Spell.GetSpellName(far)), tostring(yards[far])))
			for _, slot in ipairs(ns.RANGE_ALL_PLACES) do ns.RangeRowPin(slot, nil) end -- (no row kept from another step)
			r:Set("handleRangeHint", true)
			RowsAsNew(r)
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookSelfHighlight", false)
			for _, slot in ipairs(ns.RANGE_SLOTS_OF.Sound) do r:Set(ns.RANGE_SOUND_KEYS.into[slot] or "rangeSoundIn", 0) r:Set(ns.RANGE_SOUND_KEYS.out[slot] or "rangeSoundOut", 0) end
			for _, slot in ipairs({ "Plate2", "Plate3" }) do
				r:Set("rangeCopy" .. slot, true)
				r:Set("rangePlaceAlways" .. slot, true)
				r:Set("rangePlaceWhen" .. slot, "out")
				r:Set(ns.RANGE_KEEP_KEY[slot], 0) -- (RowsAsNew zeroes the base places only: a copy held 1.5 s, qb8e3)
			end
			r:Set("rangeLookPlate", "brackets")
			r:Set("rangeLookPlate2", "arrows")
			r:Set("rangeLookPlate3", "beacon")
			r:Set(ns.RangeHintSpellKey("Plate"), hit)
			r:Set(ns.RangeHintSpellKey("Plate2"), far)
			r:Set(ns.RangeHintSpellKey("Plate3"), far)
			ns.RangeHintRefresh()
			ns.RangeLooksRefresh()
			-- (Its nameplate up: the looks are drawn on it, q0fce had a far buzzard with none and judged no picture.)
			local function Near()
				return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target")
					and C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target") ~= nil
			end
			r:WaitFor("Target an enemy close enough to show its nameplate", { handsOff = Near() or nil, check = function()
				return Near() and "an enemy with its plate"
			end })
			local places = RH.Places()
			-- (The game's answer is asked by the spell each row resolved: a bar's id can be another, 8955 for Soothe Animal.)
			hit, far = places.Plate.spell or hit, places.Plate2.spell or far
			local plateUp = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target") ~= nil
			r:Log(("the target's nameplate is %s; the pictures are %s"):format(plateUp and "up" or "not up", plateUp and "judged" or "not judged (no plate to draw on: target one near enough)"))
			local function Pic(ok, text)
				if plateUp then r:Verdict(ok, text) else r:Log("not judged, no plate: " .. text) end
			end
			local function Alphas()
				local F = RL.frames
				local b, a = 0, 0
				for _, t in ipairs(F.corners) do b = math.max(b, t:GetAlpha() or 0) end
				for _, t in ipairs(F.ends) do a = math.max(a, t:GetAlpha() or 0) end
				return b, a, F.beacon:GetAlpha() or 0
			end
			local function Say(label)
				local b, a, c = Alphas()
				r:Log(("%s: Plate %s/%s, Plate2 %s/%s, Plate3 %s/%s (spell/shows) | brackets %.2f arrows %.2f beacon %.2f"):format(label,
					tostring(places.Plate.spell), tostring(places.Plate.show), tostring(places.Plate2.spell), tostring(places.Plate2.show),
					tostring(places.Plate3.spell), tostring(places.Plate3.show), b, a, c))
				return b, a, c
			end
			-- Out of the short spell's reach, in the long one's: the brackets only.
			RH.Fake({ [hit] = false, [far] = true })
			r:Sleep(1.2)
			local b, a, c = Say("short out, long in")
			r:Verdict(places.Plate.spell == hit and places.Plate2.spell == far and places.Plate3.spell == far,
				"each row asks its own spell")
			r:Verdict(places.Plate.show and not places.Plate2.show and not places.Plate3.show, "out of the short spell's reach only: Nameplate shows, 2 and 3 do not")
			Pic(b > 0.3 and a < 0.05 and c < 0.05,
				("pictures drawn: the brackets, no arrows, no beacon (%.2f %.2f %.2f)"):format(b, a, c))
			r:Shot("the nameplate: brackets only (short out, long in)")
			-- Out of both: all three looks, one on each row.
			RH.Fake({ [hit] = false, [far] = false })
			r:Sleep(1.2)
			b, a, c = Say("both out")
			r:Verdict(places.Plate.show and places.Plate2.show and places.Plate3.show, "out of both: all three rows show")
			Pic(b > 0.3 and a > 0.3 and c > 0.3,
				("pictures drawn: brackets, arrows and beacon all up (%.2f %.2f %.2f)"):format(b, a, c))
			r:Shot("the nameplate: brackets, arrows and beacon together")
			-- Plate 2's When on While in range: its arrows go with the long spell out.
			r:Set("rangePlaceWhenPlate2", "in")
			ns.RangeHintRefresh()
			r:Sleep(1)
			b, a, c = Say("Plate 2 on While in range, both out")
			r:Verdict(not places.Plate2.show and places.Plate.show and places.Plate3.show, "Nameplate 2 on While in range: it does not show while out, the others do")
			Pic(a < 0.05 and b > 0.3 and c > 0.3,
				("pictures drawn: no arrows while out (%.2f), the others stay (%.2f %.2f)"):format(a, b, c))
			r:Set("rangePlaceWhenPlate2", "out")
			ns.RangeHintRefresh()
			-- The page: the rows, Duplicate and Remove.
			local ok = pcall(ns.OpenOptions, "Range Vision")
			if ns.RefreshOptions then pcall(ns.RefreshOptions) end
			r:Sleep(1)
			local rows = ns.rangePlaceRows or {}
			r:Verdict(ok, "Range Vision's page opened")
			r:Verdict(rows.Plate2 and rows.Plate2.name:IsVisible() and rows.Plate3 and rows.Plate3.name:IsVisible()
				and rows.Plate2.copy and rows.Plate2.copy:IsVisible(), "the page shows Nameplate 2 and 3 with their x buttons")
			ScrollTo(rows.Plate3 and rows.Plate3.name)
			local panel = _G.SettingsPanel or UIParent
			local hits = rows.Plate2 and rows.Plate2.copy and r:Overlaps(rows.Plate2.copy, panel) or {}
			r:Verdict(#hits == 0, "Nameplate 2's x button: nothing over it" .. (#hits > 0 and (": " .. table.concat(hits, ", ")) or ""))
			r:Shot("Range Vision's rows with Nameplate 2 and 3", { behind = panel })
			-- x on Nameplate 2: its look let go, its row gone.
			if rows.Plate2 and rows.Plate2.copy then rows.Plate2.copy:Click() end
			r:Sleep(0.6)
			r:Verdict(ns.db.rangeCopyPlate2 == nil and ns.db.rangeLookPlate2 == nil and not rows.Plate2.name:IsVisible(),
				"x: Nameplate 2 gone, its settings back")
			b, a, c = Say("Plate 2 removed, both out")
			r:Verdict(not places.Plate2.show and places.Plate.show and places.Plate3.show, "x: Nameplate 2 shows nothing, the others as they were")
			Pic(a < 0.05 and b > 0.3 and c > 0.3, ("pictures drawn: no arrows, the brackets and beacon stay (%.2f %.2f %.2f)"):format(b, a, c))
			-- Add row, through its real button and menu: a row of each type.
			local function AddRow(type)
				local before = #ns.RangeRowList()
				if ns.rangeAddRow then ns.rangeAddRow:Click() end
				r:Sleep(0.2)
				local item = ns.rangeAddItems and ns.rangeAddItems[type]
				if item and item:IsEnabled() then item:Click() end
				r:Sleep(0.3)
				local ok = #ns.RangeRowList() == before + 1
				if not ok then
					r:Log(("Add row %s did nothing: the menu %s, its item %s and %s, %d rows listed"):format(type,
						ns.rangeAddMenu and ns.rangeAddMenu:IsShown() and "open" or "shut", item and "there" or "missing",
						item and item:IsEnabled() and "enabled" or "greyed", before) .. ": " .. table.concat(ns.RangeRowList(), ","))
				end
				return ok
			end
			r:Verdict(AddRow("Plate") and ns.db.rangeCopyPlate2 == true and rows.Plate2.name:IsVisible(),
				"Add row, Nameplate: Nameplate 2 is back, on a look no row holds")
			local made = {}
			for _, type in ipairs({ "You", "Frame", "Edge", "Camera", "Click", "Sound" }) do made[type] = AddRow(type) end
			r:Verdict(made.You and made.Frame and made.Edge and made.Camera and made.Click and made.Sound,
				("Add row for every type: You %s, Frame %s, Edge %s, Camera %s, Click %s, Sound %s"):format(tostring(made.You),
				tostring(made.Frame), tostring(made.Edge), tostring(made.Camera), tostring(made.Click), tostring(made.Sound)))
			ScrollTo(ns.rangeAddRow)
			r:Shot("Range Vision: a row of each type added", { behind = panel })
			-- Two rows on one look: the second greyed with its reason.
			r:Set("rangeLookPlate2", ns.db.rangeLookPlate)
			ns.RangeHintRefresh()
			ns.RangeLooksRefresh()
			if ns.rangePlaceLayout then ns.rangePlaceLayout() end
			r:Sleep(0.4)
			local subs = ns.rangePlaceSubs or {}
			local why = subs.Plate2 and subs.Plate2.why
			r:Verdict(why and why:IsVisible() and (why:GetText() or ""):find("Not running") ~= nil
				and (ns.noRealLayout or rows.Plate2.name:GetAlpha() < 1)
				and not subs.Plate.why:IsVisible(), "two rows on one look: the second says Not running and is greyed (" .. tostring(why and why:GetText()) .. ")")
			ScrollTo(rows.Plate2.name)
			r:Shot("Range Vision: Nameplate 2 not running, greyed", { behind = panel })
			ScrollTo(nil)
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
			RH.Fake(nil)
			for _, slot in ipairs(ns.RangeRowList()) do ns.RangeRowRemove(slot) end
			ns.RangeRowRemove("Plate2")
			ns.RangeRowRemove("Plate3")
			for _, slot in ipairs({ "You2", "Frame", "Edge", "Camera", "Click", "Sound" }) do ns.RangeRowRemove(slot) end
		end },
		{ key = "tworows", title = "two rows, two spells: melee under you, a ranged spell on the plate, and the Whens",
			handsOff = true, needs = "an enemy you can target, any distance", run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RL and RH.Places and ns.RANGE_PLACES) then return r:Fail("Range Vision's rows not loaded") end
			local bar, yards, melee = RH.Spells()
			local hit, far = melee and melee[1], nil
			local hitPick = "melee"
			for _, id in ipairs(bar or {}) do if id ~= hit then far = id break end end
			-- (q23a9: a level 6 mage, no melee attack: skipped. Two ranged spells of
			-- different reach prove the same, the shortest under you.)
			if not hit and bar and #bar >= 2 and yards[bar[#bar]] < yards[bar[1]] then
				hit, far, hitPick = bar[#bar], bar[1], bar[#bar]
			end
			if not (hit and far) then
				return r:Skip(("needs two attacks of different reach on your bars (short %s, long %s)"):format(
					tostring(hit), tostring(far)))
			end
			r:Log(("under you: %s (%s yd), the plate: %s (%s yd)"):format(tostring(C_Spell.GetSpellName(hit)),
				tostring(yards[hit]), tostring(C_Spell.GetSpellName(far)), tostring(yards[far])))
			r:Set("handleRangeHint", true)
			RowsAsNew(r)
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookYou", "trail:dots")
			r:Set(ns.RangeHintSpellKey("You"), hitPick)
			r:Set("rangeLookPlate", "brackets")
			r:Set(ns.RangeHintSpellKey("Plate"), far)
			-- (Self highlight its own row since 2026-12-11, the user: "why isnt self
			-- highlight its own row?": the game's ring on the long spell, apart from
			-- Under you's short one. Circle: the ring, whatever parts you keep.)
			local selfOn = ns.rangePlaceRows == nil or GetCVar("findYourselfAnywhere") ~= nil
			r:Set("rangeLookSelfHighlight", selfOn)
			if selfOn then
				r:Set("rangeLookSelfHighlightCircle", true)
				r:Set(ns.RangeHintSpellKey("Self"), far)
			end
			ns.RangeHintRefresh()
			ns.RangeLooksRefresh()
			r:WaitFor("Target an enemy (any distance)", { handsOff = (UnitExists("target") and UnitCanAttack("player", "target")
				and not UnitIsDeadOrGhost("target")) or nil, check = function()
				return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target") and "an enemy"
			end })
			local places = RH.Places()
			local function Say(label)
				local you, plate = places.You or {}, places.Plate or {}
				local st = RL.State()
				r:Log(("%s: You spell %s reaches %s show %s | Plate spell %s reaches %s show %s | looks You %s Plate %s | checks on %s"):format(
					label, tostring(you.spell), tostring(you.reaches), tostring(you.show), tostring(plate.spell),
					tostring(plate.reaches), tostring(plate.show), tostring(st.targetOf and st.targetOf.You),
					tostring(st.targetOf and st.targetOf.Plate), tostring(RH.State().checksOn)))
				return you, plate
			end
			-- Out of melee, in the ranged spell's reach.
			RH.Fake({ [hit] = false, [far] = true })
			r:Sleep(1)
			local you, plate = Say("short out, long in")
			r:Verdict(you.spell == hit and plate.spell == far, ("each row asks its own spell (You %s, Plate %s)"):format(
				tostring(you.spell), tostring(plate.spell)))
			r:Verdict(you.show and not plate.show, "out of the short spell's reach, in the long one's: the trail, no brackets")
			r:Shot("two rows: the trail under you (out of melee), no brackets (in range)")
			-- Self highlight's row on the long spell: no ring while in its reach,
			-- the ring once out of it too; then back in for the Whens below.
			if selfOn then
				local held = ns.RangeSelfHighlightHeld and ns.RangeSelfHighlightHeld()
				r:Verdict(places.Self and places.Self.spell == far and not places.Self.show and not held,
					("Self highlight's row asks the long spell (%s), in its reach: no ring (held %s)"):format(
					tostring(places.Self and places.Self.spell), tostring(held)))
				RH.Fake({ [hit] = false, [far] = false })
				r:Sleep(1)
				held = ns.RangeSelfHighlightHeld and ns.RangeSelfHighlightHeld()
				local st = RL.State()
				r:Log(("both out: Self show %s want %s, its look %s, here %s, on %s, held %s, findYourselfAnywhere %s"):format(
					tostring(places.Self.show), tostring(st.targetOf and st.targetOf.Self), tostring(places.Self.want),
					tostring(ns.RangeVisionHere and ns.RangeVisionHere("Self")), tostring(RL.On("rangeLookSelfHighlight")),
					tostring(held), tostring(GetCVar("findYourselfAnywhere"))))
				r:Verdict(places.Self.show and held and GetCVar("findYourselfAnywhere") == "1",
					"out of the long spell's reach too: Self highlight's row shows the game's ring")
				r:Shot("both out: the trail and the game's ring under you")
				RH.Fake({ [hit] = false, [far] = true })
				r:Sleep(1)
				held = ns.RangeSelfHighlightHeld and ns.RangeSelfHighlightHeld()
				r:Verdict(not held, "back in the long spell's reach: the ring let go (held " .. tostring(held) .. ")")
			else
				r:Log("this client has no Self Highlight (findYourselfAnywhere): its row not checked")
			end
			-- The plate on While in range: its brackets now.
			r:Set("rangePlaceWhenPlate", "in")
			ns.RangeHintRefresh()
			r:Sleep(1)
			you, plate = Say("plate While in range")
			r:Verdict(you.show and plate.show, "the plate's When on While in range: its brackets show, the trail still")
			r:Shot("the plate on While in range: brackets, and the trail")
			-- Under you on Coming into range: melee reached, shown for the hold, then gone.
			r:Set("rangePlaceWhenYou", "arrive")
			ns.RangeHintRefresh()
			r:Sleep(0.5)
			you = Say("You Coming into range, still out")
			r:Verdict(not you.show, "Coming into range: nothing while out of the short spell's reach")
			RH.Fake({ [hit] = true, [far] = true })
			r:Sleep(0.4)
			you = Say("short reached")
			r:Verdict(you.show, "the short spell's reach reached: under you shows as you come in")
			r:Sleep((RH.ARRIVE_HOLD or 1.5) + 0.6)
			you = Say("after the hold")
			r:Verdict(not you.show, ("gone after %.1f s"):format(RH.ARRIVE_HOLD or 1.5))
			RH.Fake(nil)
		end },
		-- (Probe, the user 2026-12-04: what Auto would pick on each class. The
		-- console exports no spell data, so ask the game for every class's
		-- attacks by id from this one character. Unknown: does it give a
		-- range for a spell you don't know?)
		{ key = "autoclasses", title = "Auto's pick on each class (probe, nothing to do)", handsOff = true, seconds = 5,
			proven = "q4408 2026-12-04 Forever warlock: 66 other-class spells answered, 62 with a range",
			run = function(r)
			local RH = ns.RangeHint
			local notAuto = ns.RANGE_NOT_AUTO or {}
			local CLASSES = {
				{ "MAGE", { 116, 133, 2136, 5143, 30451, 2948, 11366, 30455, 44614, 44425, 44457, 118, 2139, 11113, 5019 } },
				{ "WARLOCK", { 686, 348, 172, 980, 702, 689, 1120, 5782, 5676, 29722, 6353, 30108, 48181, 50796, 17962,
					17877, 1490, 603, 6789, 27243, 1714, 18223, 5019 } },
				{ "PRIEST", { 585, 589, 8092, 15407, 14914, 34914, 2944, 32379, 73510, 8122, 5019 } },
				{ "SHAMAN", { 403, 421, 8042, 8050, 8056, 51505, 370, 57994 } },
				{ "DRUID", { 5176, 5178, 8921, 2912, 5570, 339, 1062, 770, 2637, 78674, 93402, 33786, 2908, 8955, 9901, 26995 } },
				{ "HUNTER", { 75, 3044, 56641, 1978, 5116, 19434, 2643, 53351, 53301, 53209, 77767, 19503, 20736, 2973,
					1130, 14323, 14324, 14325, 53338, 257284 } },
				{ "PALADIN", { 20271, 879, 24275, 31935, 20473, 62124, 853 } },
				{ "WARRIOR", { 100, 57755, 2764, 3018, 355 } },
				{ "ROGUE", { 2764, 26679, 3018 } },
				{ "DEATHKNIGHT", { 47541, 45477, 49576, 77575, 49184 } },
			}
			local unknownWithRange, unknownAsked = 0, 0
			for _, entry in ipairs(CLASSES) do
				local class, ids = entry[1], entry[2]
				local rows = {}
				for _, id in ipairs(ids) do
					local okInfo, info = pcall(C_Spell.GetSpellInfo, id)
					info = okInfo and type(info) == "table" and info or nil
					local maxRange, minRange = info and info.maxRange, info and info.minRange
					if type(minRange) == "number" and Plain(minRange) and type(maxRange) == "number" and Plain(maxRange)
						and minRange > maxRange then maxRange = minRange end -- (as Scan does)
					local okH, harmful = pcall(C_Spell.IsSpellHarmful, id)
					local known = IsPlayerSpell and IsPlayerSpell(id) or false
					if info and not known then
						unknownAsked = unknownAsked + 1
						if type(maxRange) == "number" and Plain(maxRange) and maxRange > 0 then
							unknownWithRange = unknownWithRange + 1
						end
					end
					if info then
						rows[#rows + 1] = { id = id, name = info.name or "?", range = type(maxRange) == "number" and Plain(maxRange)
							and maxRange or -1, harmful = okH and harmful == true, known = known }
					end
				end
				table.sort(rows, function(a, b)
					if a.range ~= b.range then return a.range > b.range end
					return a.id < b.id
				end)
				local pick, pickAny
				local parts = {}
				for _, row in ipairs(rows) do
					if row.range > 5 and not notAuto[row.id] then
						if row.harmful and not pick then pick = row end
						if not pickAny then pickAny = row end
					end
					parts[#parts + 1] = ("%s %d %s%s%s%s"):format(row.name, row.id, row.range >= 0 and (row.range .. "yd") or "no range",
						row.harmful and "" or " not-harmful", row.known and " known" or "", notAuto[row.id] and " skipped" or "")
				end
				r:Log(("%s: Auto %s (ignoring harmful: %s)"):format(class,
					pick and ("%s %d, %dyd"):format(pick.name, pick.id, pick.range) or "none",
					pickAny and ("%s %d, %dyd"):format(pickAny.name, pickAny.id, pickAny.range) or "none"))
				r:Log("  " .. (#parts > 0 and table.concat(parts, "; ") or "no spell info at all"))
			end
			r:Log(("spells you don't know: %d answered, %d with a range"):format(unknownAsked, unknownWithRange))
			r:Verdict(unknownAsked > 0, "the game answers GetSpellInfo for another class's spells")
			-- This character, for real: its bars as Auto sees them.
			local bar = RH and RH.Spells()
			local mine = {}
			for _, id in ipairs(bar or {}) do
				mine[#mine + 1] = ("%s %d%s"):format(C_Spell.GetSpellName and C_Spell.GetSpellName(id) or "?", id,
					notAuto[id] and " skipped" or "")
			end
			local _, myClass = UnitClass("player")
			r:Log(("you (%s): asks %s (Spell setting %s); your bars' attacks, longest first: %s"):format(tostring(myClass),
				tostring(RH and RH.Chosen()), tostring(ns.db[ns.RangeHintSpellKey()]),
				#mine > 0 and table.concat(mine, ", ") or "none"))
		end },
		-- (The user, 2026-12-09: "for range vision nameplate, is there any in
		-- game art asset we can use?" Offline, the art export showed some
		-- candidates but couldn't open the atlases' sheets (BLP encoding 3) or say
		-- where each atlas sits on its sheet. So each candidate is drawn as
		-- brackets on the target's real plate, one shot each, with
		-- GetAtlasInfo's size and sheet logged. Our own corners go first to
		-- compare against. Same holder as the live look: a UIParent frame
		-- anchored only to the plate's bar, rule forever.plate.line-end-not-ours.
		-- No shot background: a panel on UIParent covers the plate, run q4dc8.)
		-- (Run qabdc, by eye at Forever's plate size: clear = ThinBorder2-Corner
		-- (bold white, tints), gamepad-targeting-overlay (gold reticle ring),
		-- the gold diamond, Adventures-Target-Indicator (red arrow). Poor:
		-- GlowBorder-Corner and Nameplate-Glow have black fills (no alpha); the
		-- RAF corners are dark studs, too small to read; the realm corner and
		-- slot-frame-select need slicing, stretched whole they're bars.)
		{ key = "plateart", title = "the game's own art as nameplate brackets (probe, one shot each)",
			proven = "qafab 2026-12-09 15/15 drawn, ours live, same target, 0 errors", run = KeepPlateArt(function(r)
			local function Ready()
				local plate = C_NamePlate.GetNamePlateForUnit("target")
				-- (Not one someone else fights: run qa6af's gorilla was killed by
				-- another player halfway, the last 8 shots a corpse's name.)
				return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
					and not (UnitIsTapDenied and UnitIsTapDenied("target"))
					and plate ~= nil and (not ns.Reachable or ns.Reachable(plate)) and "ok"
			end
			r:WaitFor("Target a living enemy nobody else is fighting (don't attack), with its nameplate on screen. About a minute of shots follows, nothing more to do.",
				{ handsOff = Ready() and true or nil, check = Ready })
			local plate = C_NamePlate.GetNamePlateForUnit("target")
			local uf = plate and plate.UnitFrame
			local bar = uf and (uf.healthBar or (uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar) or uf.name or uf)
			if not bar then return r:Fail("no bar on the target's plate") end
			local guid = UnitGUID("target")
			local holder = _G.CinematicPlateArtProbe or CreateFrame("Frame", "CinematicPlateArtProbe", UIParent)
			holder:SetFrameStrata("LOW")
			holder:ClearAllPoints()
			local okHang, hangErr = pcall(function()
				holder:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
				holder:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
			end)
			if not okHang then return r:Fail("can't hang on the plate: " .. tostring(hangErr)) end
			holder:Show()
			holder.tex = holder.tex or {}
			for i = 1, 8 do holder.tex[i] = holder.tex[i] or holder:CreateTexture(nil, "ARTWORK", nil, i > 4 and 1 or 0) end
			-- (Range Vision's own brackets out of the shots while this runs; put back below and in finish.)
			local live = _G.CinematicRangePlateLooks
			if live then live:SetAlpha(0) end
			-- (The candidates drawn as the look would: its color, its corner size,
			-- its spacing, read off the live brackets in ours' shot below.)
			local shape = { x = 6, y = 4, size = 12 }

			local MAX_SINGLE, PAD = 40, 8 -- (px: a single mark's longest side; a frame's reach)
			-- src: which corner (or side) the art itself shows, so it's flipped onto the other three.
			local CANDIDATES = {
				-- (Ours: the live look itself, its Test walk, not a copy. Run qe248's
				-- copy was untinted, the normal art not the thin, and closed in: the
				-- user, 2026-12-09, "how come ours doesnt look right".)
				{ id = "ours", kind = "live", what = "Range Vision's own brackets, live (its Test walk, out of range)" },
				{ id = "thinborder", kind = "corners", file = "Interface\\COMMON\\ThinBorder2-Corner", src = "TL",
					what = "COMMON\\ThinBorder2-Corner (8 px)" },
				{ id = "glowborder", kind = "corners", file = "Interface\\COMMON\\GlowBorder-Corner", src = "TL",
					what = "COMMON\\GlowBorder-Corner (16 px)" },
				{ id = "realmcorner", kind = "corners", atlas = "gamepad-glues-realmselect-uprightcorner", src = "TR",
					what = "gamepad realm list's upper right corner" },
				{ id = "rafsplash", kind = "corners4", what = "Recruit a Friend splash corner brackets", atlases = {
					"RecruitAFriend_Splash_CornerBracket_LeftTop", "RecruitAFriend_Splash_CornerBracket_RightTop",
					"RecruitAFriend_Splash_CornerBracket_LeftBottom", "RecruitAFriend_Splash_CornerBracket_RightBottom" } },
				{ id = "rafclaim", kind = "corners4", what = "Recruit a Friend claim pane corner brackets", atlases = {
					"RecruitAFriend_ClaimPane_CornerBracket_LeftTop", "RecruitAFriend_ClaimPane_CornerBracket_RightTop",
					"RecruitAFriend_ClaimPane_CornerBracket_LeftBottom", "RecruitAFriend_ClaimPane_CornerBracket_RightBottom" } },
				{ id = "rafreward", kind = "corners4", what = "Recruit a Friend reward pane corner brackets", atlases = {
					"RecruitAFriend_RewardPane_CornerBracket_LeftTop", "RecruitAFriend_RewardPane_CornerBracket_RightTop",
					"RecruitAFriend_RewardPane_CornerBracket_LeftBottom", "RecruitAFriend_RewardPane_CornerBracket_RightBottom" } },
				{ id = "profbracket", kind = "sides", atlas = "Professions-Results-Bracket", src = "L",
					what = "Professions results bracket, each side (which side the art is: by eye)" },
				{ id = "slotselect", kind = "frame", atlas = "gamepad-actionbar-slot-frame-select",
					what = "gamepad action slot's selected frame, round the bar" },
				{ id = "nameplateglow", kind = "frame", file = "Interface\\Tooltips\\Nameplate-Glow",
					what = "Tooltips\\Nameplate-Glow, round the bar" },
				{ id = "adventures", kind = "single", atlas = "Adventures-Target-Indicator", what = "Adventures target indicator, over the plate" },
				{ id = "padhostile", kind = "single", atlas = "gamepad-targeting-hostile", what = "gamepad targeting: hostile, over the plate" },
				{ id = "padoverlay", kind = "single", atlas = "gamepad-targeting-overlay", what = "gamepad targeting overlay, over the plate" },
				{ id = "largecursor", kind = "single", atlas = "gamepad-largecursor", what = "gamepad large cursor, over the plate" },
				{ id = "diamondgold", kind = "single", atlas = "gamepad-mapquestlog-cursor-diamond-gold",
					what = "gamepad map cursor diamond (gold), over the plate" },
			}
			if r.step and r.step.key == "plateart2" then CANDIDATES = PlateArt2(CANDIDATES[1]) end
			-- (platearrows, the user 2026-12-09: gamepad-largecursor "on each left
			-- and right end", one flipped: > bar <. The art points right, so it's
			-- the left end's as it is; three ways to judge by eye.)
			if r.step and r.step.key == "platearrows" then
				CANDIDATES = { CANDIDATES[1],
					{ id = "arrowstight", kind = "sides", atlas = "gamepad-largecursor", src = "L",
						what = "large cursor arrows at both ends, pointing in, tight, its own gold" },
					{ id = "arrowswide", kind = "sides", atlas = "gamepad-largecursor", src = "L", out = "look",
						what = "large cursor arrows at both ends, at the brackets' spacing, its own gold" },
					{ id = "arrowstint", kind = "sides", atlas = "gamepad-largecursor", src = "L", tint = true,
						what = "large cursor arrows at both ends, tight, tinted the range color" },
				}
			end
			-- (platepointers, the user 2026-12-09: Radial_Wheel_Select_Pointer "at
			-- both ends" too. Its sliver is a small part of its 84 x 84 square,
			-- so drawn at the arrows' height and at twice it.)
			if r.step and r.step.key == "platepointers" then
				CANDIDATES = { CANDIDATES[1],
					{ id = "pointerstight", kind = "sides", atlas = "Radial_Wheel_Select_Pointer", src = "L",
						what = "radial pointers at both ends, pointing in, tight, as tall as the arrows" },
					{ id = "pointersbig", kind = "sides", atlas = "Radial_Wheel_Select_Pointer", src = "L", scale = 2,
						what = "radial pointers at both ends, tight, twice as tall" },
					{ id = "pointerswide", kind = "sides", atlas = "Radial_Wheel_Select_Pointer", src = "L", scale = 2, out = "look",
						what = "radial pointers at both ends, twice as tall, at the brackets' spacing" },
				}
			end
			-- Each texture's sheet and coords: an atlas's from GetAtlasInfo (so it
			-- can be flipped), a file's the whole of it.
			local function Source(atlas, file)
				if not atlas then return { file = file, l = 0, r = 1, t = 0, b = 1, w = 0, h = 0 } end
				local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
				if not info then return nil end
				return { file = info.file or info.filename, l = info.leftTexCoord, r = info.rightTexCoord,
					t = info.topTexCoord, b = info.bottomTexCoord, w = info.width or 0, h = info.height or 0,
					fileName = info.filename }
			end
			local function Fit(w, h, most)
				if not w or w <= 0 or not h or h <= 0 then return most, most end
				local s = most / math.max(w, h)
				return w * s, h * s
			end
			local SPOTS = { { "TOPLEFT", -1, 1 }, { "TOPRIGHT", 1, 1 }, { "BOTTOMLEFT", -1, -1 }, { "BOTTOMRIGHT", 1, -1 } }
			local function Clear()
				for _, t in ipairs(holder.tex) do
					t:Hide()
					t:ClearAllPoints()
					t:SetTexCoord(0, 1, 0, 1)
					t:SetVertexColor(1, 1, 1, 1)
					t:SetAlpha(1)
					t:SetBlendMode("BLEND")
				end
			end
			-- One corner (or side) of the art onto spot (point, sx, sy), flipped from src.
			local function Corner(t, src, srcCorner, spot, w, h)
				local l, rr, tt, b = src.l, src.r, src.t, src.b
				if (spot[2] > 0) ~= (srcCorner:find("R") ~= nil) then l, rr = rr, l end
				if (spot[3] < 0) ~= (srcCorner:find("B") ~= nil) then tt, b = b, tt end
				t:SetTexture(src.file)
				t:SetTexCoord(l, rr, tt, b)
				t:SetSize(w, h)
				t:SetPoint(spot[1], holder, spot[1], spot[2] * shape.x, spot[3] * shape.y)
				t:Show()
			end
			local drew = {}
			local RL = ns.RangeLooks
			local function Ours(c)
				-- (Range Vision on and Brackets picked for the run; the kit puts both back.)
				local was = ns.db.handleRangeHint
				r:Set("handleRangeHint", true)
				r:Set("rangeLookPlate", "brackets")
				if live then live:SetAlpha(1) end
				RL.Test(true)
				r:Sleep(1.0) -- (the walk's first 1.6 s: 3 steps out, brackets wide, eased open by now)
				local t = RL.frames.corners and RL.frames.corners[1]
				local lit = t and t:IsVisible() and t:GetAlpha() > 0.05
				r:Log(("  live brackets: look on %s, lit %s"):format(tostring(RL.On("rangeLookBrackets")), tostring(lit)))
				if lit then
					-- (Worked out as PlaceCorners does, not measured: a corner hangs
					-- on the plate, so GetPoint and GetWidth error, run q0fb7, rule
					-- all.plate.position-unreadable. Its color is only set, so read.)
					local function V(key)
						local look = ns.RangeHintLook
						local v = look and look[key]
						if v == nil then v = ns.DEFAULTS[key] end
						return tonumber(v) or 0
					end
					local st = RL.State()
					local gap = (st.kOf and st.kOf.Brackets or 0) * V("rangeLookBracketsGap")
					local okC, cr, cg, cb = pcall(t.GetVertexColor, t)
					if not okC then cr, cg, cb = nil, nil, nil end
					shape = { x = 6 + gap, y = 4 + gap * 0.6, size = V("rangeLookBracketsCorner"), r = cr, g = cg, b = cb }
					r:Log(("  gap %.2f (k %.2f), color read %s"):format(gap, st.kOf and st.kOf.Brackets or 0, tostring(okC)))
					cr, cg, cb = cr or 1, cg or 1, cb or 1
					r:Log(("  live corner: %s, %.1f px, out %.1f / %.1f, color %.2f %.2f %.2f, plate lift %s"):format(
						tostring(t:GetTexture()), shape.size, shape.x, shape.y, cr, cg, cb, tostring(st.plateLift)))
					drew[#drew + 1] = c.id
					r:Shot(("plate art %s: %s"):format(c.id, c.what))
				else
					r:Log("ours: the live brackets didn't show, so no shot; candidates drawn untinted at 6 / 4 px")
				end
				RL.Test(false)
				-- (Range Vision back as it was for the rest: its mark sat on the
				-- plate in qa6af's later shots. The kit's undo still has the first.)
				r:Set("handleRangeHint", was or false)
				r:Sleep(0.3)
				if live then live:SetAlpha(0) end
			end
			-- (Tinted as the look tints its core, only art drawn white or grey:
			-- colored art multiplied went dark, qa6af's cyan conduit corners vanished.)
			local TINT = { thinborder = true, glowborder = true, nameplateglow = true, profbracket = true,
				realmcorner = true, npselected = true, npdeselected = true, npglowadd = true, nptargeted = true,
				reticleind = true, diamondmetal = true, stonecorner = true, diamondfocus = true }
			local lost
			for _, c in ipairs(CANDIDATES) do
				Clear()
				if not Ready() or UnitGUID("target") ~= guid then
					lost = c.id
					r:Log(("target lost before %s (dead, fought by someone else, plate gone or changed): stopped"):format(c.id))
					break
				end
				if c.kind == "live" then Ours(c) else
				local ok, why = pcall(function()
					if c.kind == "corners4" then
						for i, atlas in ipairs(c.atlases) do
							local src = Source(atlas)
							if not src then error("no atlas " .. atlas) end
							r:Log(("  %s: %d x %d, sheet %s, coords %.3f-%.3f, %.3f-%.3f"):format(atlas, src.w, src.h,
								tostring(src.fileName or src.file), src.l, src.r, src.t, src.b))
							local w, h = Fit(src.w, src.h, shape.size)
							local t = holder.tex[i]
							t:SetAtlas(atlas, false)
							t:SetSize(w, h)
							t:SetPoint(SPOTS[i][1], holder, SPOTS[i][1], SPOTS[i][2] * shape.x, SPOTS[i][3] * shape.y)
							t:Show()
						end
						return
					end
					local src = Source(c.atlas, c.file)
					if not src then error("no atlas " .. c.atlas) end
					r:Log(("  %s: %d x %d, sheet %s, coords %.3f-%.3f, %.3f-%.3f"):format(c.atlas or c.file, src.w, src.h,
						tostring(src.fileName or src.file), src.l, src.r, src.t, src.b))
					if c.kind == "corners" then
						local w, h = Fit(src.w, src.h, shape.size)
						for i, spot in ipairs(SPOTS) do
							Corner(holder.tex[i], src, c.src, spot, w, h)
							if c.rim then
								Corner(holder.tex[i + 4], { file = c.rim, l = 0, r = 1, t = 0, b = 1 }, c.src, spot, w, h)
							end
						end
					elseif c.kind == "sides" then
						local h = (bar:GetHeight() + 2 * PAD) * (c.scale or 1)
						local w = (src.w > 0 and src.h > 0) and h * src.w / src.h or h * 0.4
						local out = c.out == "look" and shape.x or 2
						for i, side in ipairs({ { "RIGHT", "LEFT", -out, "L" }, { "LEFT", "RIGHT", out, "R" } }) do
							local t = holder.tex[i]
							local l, rr = src.l, src.r
							if side[4] ~= c.src then l, rr = rr, l end
							t:SetTexture(src.file)
							t:SetTexCoord(l, rr, src.t, src.b)
							t:SetSize(w, h)
							t:SetPoint(side[1], holder, side[2], side[3], 0)
							t:Show()
						end
					elseif c.kind == "frame" then
						local t = holder.tex[1]
						if c.atlas then t:SetAtlas(c.atlas, false) else t:SetTexture(src.file) end
						local pad = c.pad or PAD
						t:SetPoint("TOPLEFT", holder, "TOPLEFT", -pad, pad)
						t:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", pad, -pad)
						t:Show()
					else -- single
						local w, h = Fit(src.w, src.h, MAX_SINGLE)
						local t = holder.tex[1]
						t:SetAtlas(c.atlas, false)
						t:SetSize(w, h)
						t:SetPoint("BOTTOM", holder, "TOP", 0, 6)
						t:Show()
					end
					if c.blend then
						for _, t in ipairs(holder.tex) do t:SetBlendMode(c.blend) end
					end
					if shape.r and (TINT[c.id] or c.tint) then
						for _, t in ipairs(holder.tex) do t:SetVertexColor(shape.r, shape.g, shape.b) end
					end
				end)
				local shown = holder.tex[1]:IsVisible()
				r:Log(("%s (%s): drawn %s%s, first texture %s / atlas %s"):format(c.id, c.what, tostring(ok),
					ok and "" or (": " .. tostring(why)), tostring(holder.tex[1]:GetTexture()),
					tostring(holder.tex[1].GetAtlas and holder.tex[1]:GetAtlas())))
				if ok and shown then
					drew[#drew + 1] = c.id
					r:Sleep(0.6)
					r:Shot(("plate art %s: %s"):format(c.id, c.what))
				end
				end
			end
			Clear()
			holder:Hide()
			if live then live:SetAlpha(1) end
			r:Log("drawn and shot: " .. table.concat(drew, ", "))
			r:Verdict(not lost, lost and ("the same target to the end: lost before " .. lost) or "the same living, untapped target to the end")
			r:Verdict(#drew > 1, ("game art drawn on the plate: %d of %d candidates (ours included)"):format(#drew, #CANDIDATES))
			r:Log("by eye: which shots read as brackets round the target, at nameplate size")
		end) },
		-- (Round 2, the user 2026-12-09: "theres nothing else?" Round 1 only
		-- searched names for corner/bracket/target; the game code names 3,648
		-- atlases. This one: the game's own nameplate set, frame corners, glows,
		-- arrows, and Nameplate-Glow drawn additive. Same drawing as plateart.)
		-- (Run qe248, by eye: clear = UI-HUD-Nameplates-Selected (white rounded
		-- frame hugging the bar, the game's own), ConduitIconFrame-Corners (cyan
		-- corner arcs, stretched wide), reticle indicator (white diamond above),
		-- NPE_ArrowDown (gold chevron above). The user found ThinBorder2-Corner
		-- "looks bad" next to ours. Poor: aggro flare is spiky red-white;
		-- deselected overlay just darkens the bar; bartarget and pandemic fill
		-- the bar; petautocast stretches to lenses; Nameplate-Glow additive
		-- keeps only a faint line; diamondfocus and nptargeted barely show; the
		-- diamond-metal, Forge, stone and Adventures corners are dark and tiny;
		-- Navigation arrow points up; radial pointer, quest glow tiny.)
		-- (Run qafab, ours live and white art tinted the range color at our
		-- spacing: closest to ours = diamond-metal corners (thin, fainter);
		-- marks above = reticle diamond, gamepad overlay ring, gold diamond,
		-- NPE arrow; Nameplates-Selected tinted is a second outline inside
		-- the plate's own. Page: artifact "Nameplate bracket art".)
		{ key = "plateart2", title = "more game art on the plate: the game's nameplate set, frames, arrows (probe, one shot each)",
			proven = "qafab 2026-12-09 23/23 drawn, ours live, same target, 0 errors",
			run = function(r) return PlateArtRun(r) end },
		-- (Run qe762, by eye: > bar < reads clean in all three; the flip by
		-- SetTexCoord (left/right swapped) works on the atlas's own coords.)
		{ key = "platearrows", title = "gamepad large cursor arrows at both ends of the plate, pointing in (probe, one shot each)",
			proven = "qe762 2026-12-09 4/4 drawn, ours live, same target, 0 errors",
			run = function(r) return PlateArtRun(r) end },
		-- (Run qe663, by eye: all three read; at twice the arrows' height the
		-- gold curve wraps each end like a parenthesis, arrowhead on the bar.)
		{ key = "platepointers", title = "radial wheel pointers at both ends of the plate, pointing in (probe, one shot each)",
			proven = "qe663 2026-12-09 4/4 drawn, ours live, same target, 0 errors",
			run = function(r) return PlateArtRun(r) end },
		-- (The user, 2026-12-09: the game's own art for Under you, picked as the
		-- nameplate's were. Names from the exported UI code's atlases and the
		-- art export's files (Minimap pings and arrows, Cooldown star4 / ping4,
		-- looked at offline: Selection_SelectionA is a sheet, left out). Each
		-- drawn where Under you draws, on RL.frames.you (the live look's own
		-- parent): ours first (each Under you choice, its Test walk), then a
		-- single mark at the trail's Rise, a trail of 3 going up as the steps
		-- show it, or a ring flattened at your feet where the ripple sits.
		-- White art also tinted the range color. One shot each.)
		-- (Run qb958, by eye: clear = NPE_ArrowUp (and its trail), the gamepad
		-- cursor turned up (gold or white tinted), Navigation-Tracked-Arrow and
		-- its trail, the page-up arrows' trail, housing-floor-arrow-up,
		-- gamepad-targeting-overlay (up and flat), gamepad-targeting-up,
		-- charactercreate-ring-select, the power swirl ring, the minimap ping
		-- ring, ping4 (ADD) flat, the ping's 4 pointers, the gold diamond,
		-- levelup-dot-gold. Poor: glowring is a bar, motion-sickness-reticle
		-- near invisible at 40 px, waitdot is a person icon, talent arrow
		-- heads point down, travel arrow curves, the minimap arrows tiny or
		-- muddy tinted, ping unit and prey icons dark. Ours' ripple: nothing
		-- showed at its shot's moment. Page: artifact "Under you game art".)
		{ key = "youart", title = "the game's own art under you (probe, one shot each)",
			proven = "qb958 2026-12-09 48/48 drawn, ours live, same target, 0 errors", run = function(r)
			local function Ready()
				-- (Not one someone else fights: run qa6af's target was killed halfway.)
				return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
					and not (UnitIsTapDenied and UnitIsTapDenied("target")) and "ok"
			end
			r:WaitFor("Target a living enemy nobody else is fighting (don't attack). About a minute of shots under your character follows, nothing more to do.",
				{ handsOff = Ready() and true or nil, check = Ready })
			local RL = ns.RangeLooks
			local you = RL and RL.frames and RL.frames.you
			if not you then return r:Fail("Visions/RangeLooks.lua's Under you frame isn't there") end
			local guid = UnitGUID("target")
			r:Set("handleRangeHint", true)
			local parent = you:GetParent()
			local okA, alpha = pcall(parent.GetEffectiveAlpha, parent)
			r:Log(("Under you's frame on %s: shown %s, alpha %s"):format(tostring(parent:GetName()),
				tostring(parent:IsVisible()), okA and tostring(alpha) or "?"))
			local function Style(id, field)
				return tonumber(ns.RangeLookStyle and ns.RangeLookStyle(id, field))
			end
			local rise, spacing = Style("Trail", "Rise") or 30, Style("Trail", "Spacing") or 18
			r:Log(("Trail: Size %s, Spacing %s, Most %s, Rise %s"):format(tostring(Style("Trail", "Size")),
				tostring(spacing), tostring(Style("Trail", "Most")), tostring(rise)))
			local color = { 1, 0.82, 0 }
			-- Ours: your pick first, then the others, each by its Test walk
			-- (1 s in: 3 steps out).
			local saved = ns.db.rangeLookYou or ns.DEFAULTS.rangeLookYou
			local order = { saved }
			for _, pick in ipairs({ "trail:chevrons", "trail:dots", "reticle", "ripple", "spell" }) do
				if pick ~= saved then order[#order + 1] = pick end
			end
			local drew, ours = {}, 0
			for _, pick in ipairs(order) do
				if pick and pick ~= "none" then
					r:Set("rangeLookYou", pick)
					if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
					RL.Test(true)
					r:Sleep(1.0)
					local pip = RL.frames.pips and RL.frames.pips[1]
					if pick == "trail:chevrons" and pip then
						local ok, cr, cg, cb = pcall(pip.GetVertexColor, pip)
						if ok and Plain(cr) and cr then color = { cr, cg, cb } end
						r:Log(("  chevron: lit %s, color %.2f %.2f %.2f"):format(tostring(pip:GetAlpha() > 0.05),
							color[1], color[2], color[3]))
					end
					drew[#drew + 1] = "ours:" .. pick
					ours = ours + 1
					r:Shot(("under you art ours %s: Range Vision's own%s"):format(pick, pick == saved and ", your pick" or ""))
					RL.Test(false)
					r:Sleep(0.5)
				end
			end
			r:Set("rangeLookYou", "none") -- (the live look out of the candidates' shots; the kit puts it back)
			if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end

			local holder = _G.CinematicUnderArtProbe or CreateFrame("Frame", "CinematicUnderArtProbe", you)
			holder:SetParent(you)
			holder:ClearAllPoints()
			holder:SetPoint("CENTER", you, "CENTER", 0, 0)
			holder:SetSize(1, 1)
			holder:Show()
			holder.tex = holder.tex or {}
			for i = 1, 3 do holder.tex[i] = holder.tex[i] or holder:CreateTexture(nil, "ARTWORK") end
			local MM = "Interface\\Minimap\\"
			-- kind: single (one mark at the trail's Rise, size = its longest side),
			-- trail (3 going up), ground (a ring flattened at your feet, size =
			-- its width). up: the art points right, turned to point up. tint:
			-- the range color. blend: ADD for art with a black ground.
			local CANDIDATES = {
				-- Rings and reticles.
				{ id = "pingexpand", kind = "ground", file = MM .. "UI-Minimap-Ping-Expand", what = "minimap ping ring (yellow), flat at your feet" },
				{ id = "pingrotate", kind = "single", file = MM .. "UI-Minimap-Ping-Rotate", size = 56, what = "minimap ping's 4 pointers (yellow), a reticle" },
				{ id = "pingrotateground", kind = "ground", file = MM .. "UI-Minimap-Ping-Rotate", what = "minimap ping's 4 pointers, flat at your feet" },
				{ id = "questblob", kind = "ground", file = MM .. "UI-QuestBlob-MinimapRing", tint = true, what = "minimap quest area ring, tinted, flat at your feet" },
				{ id = "ping4", kind = "ground", file = "Interface\\Cooldown\\ping4", blend = "ADD", what = "Cooldown ping4 ring (additive), flat at your feet" },
				{ id = "ping4tint", kind = "ground", file = "Interface\\Cooldown\\ping4", blend = "ADD", tint = true, what = "Cooldown ping4 ring, tinted, flat at your feet" },
				{ id = "padoverlay", kind = "single", atlas = "gamepad-targeting-overlay", size = 56, what = "gamepad targeting overlay (gold ring)" },
				{ id = "padoverlayground", kind = "ground", atlas = "gamepad-targeting-overlay", what = "gamepad targeting overlay, flat at your feet" },
				{ id = "ringselect", kind = "ground", atlas = "charactercreate-ring-select", what = "character create selected ring, flat at your feet" },
				{ id = "spinner", kind = "ground", atlas = "Spinner_Ring", tint = true, what = "loading spinner ring, tinted, flat at your feet" },
				{ id = "yellowring", kind = "ground", atlas = "PowerSwirlAnimation-YellowRing", what = "power swirl yellow ring, flat at your feet" },
				{ id = "glowring", kind = "ground", atlas = "bonusobjectives-bar-glow-ring", what = "bonus objective glow ring, flat at your feet" },
				{ id = "motionreticle", kind = "single", atlas = "motion-sickness-reticle", tint = true, what = "motion sickness reticle, tinted" },
				{ id = "reticleind", kind = "single", atlas = "gamepad-reticletargeting-indicator-x1", tint = true, what = "gamepad reticle indicator (diamond), tinted" },
				{ id = "adventures", kind = "single", atlas = "Adventures-Target-Indicator", what = "Adventures target indicator (red)" },
				{ id = "preytarget", kind = "single", atlas = "ui-prey-targeticon-regular", what = "prey target icon" },
				{ id = "pingunit", kind = "single", atlas = "Ping_UnitMarker_BG", what = "ping unit marker" },
				{ id = "diamondgold", kind = "single", atlas = "gamepad-mapquestlog-cursor-diamond-gold", what = "gamepad map cursor diamond (gold)" },
				{ id = "star4", kind = "single", file = "Interface\\Cooldown\\star4", blend = "ADD", tint = true, size = 48, what = "Cooldown star4 glint (additive), tinted" },
				{ id = "procalt", kind = "single", atlas = "UI-HUD-RotationHelper-ProcAltGlow", size = 56, what = "rotation helper proc glow" },
				{ id = "starburst", kind = "ground", atlas = "OBJFX_StarBurst", blend = "ADD", tint = true, what = "objective star burst, tinted, flat at your feet" },
				-- Arrows and chevrons pointing up (ahead), single and a trail of 3.
				{ id = "npeup", kind = "single", atlas = "NPE_ArrowUp", what = "tutorial arrow up (gold)" },
				{ id = "npeuptrail", kind = "trail", atlas = "NPE_ArrowUp", what = "tutorial arrow up, a trail of 3" },
				{ id = "npeupglow", kind = "single", atlas = "NPE_ArrowUpGlow", what = "tutorial arrow up's glow" },
				{ id = "padup", kind = "single", atlas = "gamepad-targeting-up", what = "gamepad targeting up" },
				{ id = "paduptrail", kind = "trail", atlas = "gamepad-targeting-up", what = "gamepad targeting up, a trail of 3" },
				{ id = "cursortrail", kind = "trail", atlas = "gamepad-largecursor", up = true, what = "gamepad large cursor turned up (gold), a trail of 3" },
				{ id = "cursorwhitetrail", kind = "trail", atlas = "gamepad-largecursor-white", up = true, tint = true,
					what = "gamepad large cursor (white) turned up, tinted, a trail of 3" },
				{ id = "minimaparrow", kind = "single", file = MM .. "MinimapArrow", tint = true, what = "minimap player arrow (silver), tinted" },
				{ id = "minimaparrowtrail", kind = "trail", file = MM .. "MinimapArrow", tint = true, what = "minimap player arrow, tinted, a trail of 3" },
				{ id = "guidearrow", kind = "single", file = MM .. "ROTATING-MINIMAPGUIDEARROW", what = "minimap guide arrow (gold)" },
				{ id = "guidearrowtrail", kind = "trail", file = MM .. "ROTATING-MINIMAPGUIDEARROW", what = "minimap guide arrow, a trail of 3" },
				{ id = "questarrow", kind = "single", file = MM .. "MiniMap-QuestArrow", what = "minimap quest arrow (gold, chunky)" },
				{ id = "supertracker", kind = "single", file = MM .. "SuperTrackerArrow", what = "super tracker arrow (gold, a dot)" },
				{ id = "navarrow", kind = "single", atlas = "Navigation-Tracked-Arrow", what = "waypoint tracked arrow" },
				{ id = "navarrowtrail", kind = "trail", atlas = "Navigation-Tracked-Arrow", what = "waypoint tracked arrow, a trail of 3" },
				{ id = "traveldir", kind = "single", atlas = "poi-traveldirections-arrow", what = "map travel directions arrow" },
				{ id = "floorup", kind = "single", atlas = "housing-floor-arrow-up", what = "housing floor arrow up" },
				{ id = "pageuptrail", kind = "trail", atlas = "ui-hud-actionbar-pageuparrow-up", what = "action bar page-up arrow, a trail of 3" },
				{ id = "talentarrowtrail", kind = "trail", atlas = "talents-arrow-head-yellow", what = "talent tree arrow head (yellow), a trail of 3" },
				{ id = "diamondarrows", kind = "single", atlas = "Soulbinds_Tree_ActivateFX_DiamondArrows", what = "soulbinds diamond arrows" },
				-- Dots.
				{ id = "golddots", kind = "trail", atlas = "levelup-dot-gold", size = 16, what = "level-up gold dot, a trail of 3" },
				{ id = "waitdots", kind = "trail", atlas = "groupfinder-waitdot", size = 16, tint = true, what = "group finder wait dot, tinted, a trail of 3" },
			}
			-- Which atlases this client has (C_Texture.GetAtlasInfo), all in one line.
			local missing = {}
			for _, c in ipairs(CANDIDATES) do
				if c.atlas and not (C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(c.atlas)) then
					c.missing = true
					missing[#missing + 1] = c.atlas
				end
			end
			r:Log(("atlases not on this client: %s"):format(#missing > 0 and table.concat(missing, ", ") or "none"))
			local function Clear()
				for _, t in ipairs(holder.tex) do
					t:Hide()
					t:ClearAllPoints()
					t:SetTexCoord(0, 1, 0, 1)
					t:SetVertexColor(1, 1, 1, 1)
					t:SetAlpha(1)
					t:SetBlendMode("BLEND")
				end
			end
			-- Art onto t, w x h as shown: an atlas's coords from GetAtlasInfo (so
			-- it can be turned: up = a quarter turn left, the 8-number SetTexCoord),
			-- a file's the whole of it.
			local function Paint(t, c, info, w, h)
				if c.atlas then
					t:SetTexture(info.file or info.filename)
				else
					t:SetTexture(c.file)
				end
				local l, rr, tt, b = 0, 1, 0, 1
				if info then l, rr, tt, b = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord end
				if c.up then
					t:SetTexCoord(rr, tt, l, tt, rr, b, l, b)
				else
					t:SetTexCoord(l, rr, tt, b)
				end
				t:SetSize(w, h)
				t:SetBlendMode(c.blend or "BLEND")
				if c.tint then t:SetVertexColor(color[1], color[2], color[3]) end
				t:Show()
			end
			local lost
			for _, c in ipairs(CANDIDATES) do
				Clear()
				if not Ready() or UnitGUID("target") ~= guid then
					lost = c.id
					r:Log(("target lost before %s (dead, fought by someone else, or changed): stopped"):format(c.id))
					break
				end
				if c.missing then
					r:Log(("%s (%s): no atlas %s on this client, skipped"):format(c.id, c.what, c.atlas))
				else
					local ok, why = pcall(function()
						local info = c.atlas and C_Texture.GetAtlasInfo(c.atlas)
						local sw, sh = info and info.width or 32, info and info.height or 32
						if c.up then sw, sh = sh, sw end
						if c.kind == "ground" then
							local w = c.size or 110
							Paint(holder.tex[1], c, info, w, w * 0.4)
							holder.tex[1]:SetPoint("CENTER", holder, "CENTER", 0, -6)
						else
							local most = c.size or (c.kind == "trail" and 30 or 40)
							local s = most / math.max(sw, sh, 1)
							local w, h = sw * s, sh * s
							local n = c.kind == "trail" and 3 or 1
							local gap = math.max(spacing, h * 0.8)
							for i = 1, n do
								local t = holder.tex[i]
								Paint(t, c, info, w, h)
								t:SetPoint("CENTER", holder, "CENTER", 0, rise + (i - 1) * gap)
								t:SetAlpha(1 - (i - 1) * 0.2) -- (the far ones fainter, as the trail's pips)
							end
						end
						r:Log(("  %s: %s x %s%s"):format(c.atlas or c.file, tostring(info and info.width or "file"),
							tostring(info and info.height or ""), info and (", sheet " .. tostring(info.filename or info.file)) or ""))
					end)
					local shown = holder.tex[1]:IsVisible()
					r:Log(("%s (%s): drawn %s%s, shown %s"):format(c.id, c.what, tostring(ok),
						ok and "" or (": " .. tostring(why)), tostring(shown)))
					if ok and shown then
						drew[#drew + 1] = c.id
						r:Sleep(0.6)
						r:Shot(("under you art %s: %s"):format(c.id, c.what))
					end
				end
			end
			Clear()
			holder:Hide()
			r:Log("drawn and shot: " .. table.concat(drew, ", "))
			r:Verdict(not lost, lost and ("the same target to the end: lost before " .. lost) or "the same living, untapped target to the end")
			r:Verdict(#drew > ours, ("game art drawn under you: %d shots (%d of ours), %d candidates, %d atlases missing"):format(
				#drew, ours, #CANDIDATES, #missing))
			r:Log("by eye: which shots read clearly under your character")
		end },
		-- (The looks built from the picks above, 2026-12-10, the user: "with
		-- some animation groups they could look cool". March (5 arts, the
		-- cursor tinted too) and Halo (5 arts, the glow tinted too), each
		-- drawn live by its Test walk, 3 steps out: lit, its art the game's,
		-- its motion playing, a shot; the first of each watched till it's gone
		-- in range. Then CineMode on (rule: faded features tested with it on),
		-- then each one's Range Look Style page (preview, editor, a shot) and
		-- its preview's cost. No target needed: the walk stands in.
		-- Offline: Tools/offline/rangelooks.lua.)
		{ key = "youlooks", title = "March and Halo under you: each art live, in CineMode, and on their style pages",
			handsOff = true, seconds = 70, run = function(r)
			local RL = ns.RangeLooks
			if not (RL and RL.frames and ns.RangeLookGameArt) then return r:Skip("Range Vision not loaded (Visions left out)") end
			r:Set("handleRangeHint", true)
			local F = RL.frames
			local missing = {}
			for _, name in ipairs({ "tutorial", "cursor", "cursorwhite", "waypoint", "pageup", "target",
				"select", "swirl", "ping", "glow", "spinner" }) do
				if not ns.RangeLookGameArt(name) then missing[#missing + 1] = name end
			end
			r:Verdict(#missing == 0, "every art found on this client" .. (#missing > 0 and (" (missing: " .. table.concat(missing, ", ") .. ")") or ""))
			-- What's lit and moving now: March's nearest arrow and its wave; Halo's
			-- frame, and its pulse or its echo as its art has.
			local function Read(id, art)
				if id == "March" then
					local t = F.march[1]
					return t:IsVisible() and t:GetAlpha() > 0.05, t.march ~= nil and t.march:IsPlaying(), t:GetAlpha(), t
				end
				local kind = ns.RangeLookGameArt(art) and ns.RangeLookGameArt(art).motion
				local t = kind == "echo" and F.haloEcho or F.haloRing
				local group = t.motions and t.motions[kind]
				-- (Spin: the ring turns by its own frame's OnUpdate, in place of its pulse.)
				local turning = F.haloSpin and F.haloSpin:GetScript("OnUpdate") ~= nil
				return F.haloRing:IsVisible() and F.halo:GetAlpha() > 0.05, (group ~= nil and group:IsPlaying()) or turning,
					F.halo:GetAlpha(), F.haloRing
			end
			-- (spin: Halo's Spin, nil as it starts (on); false: off.)
			local CASES = {
				{ "march", "March", "tutorial", nil, true }, { "march", "March", "cursor" }, { "march", "March", "cursor", true },
				{ "march", "March", "waypoint" }, { "march", "March", "pageup" }, { "march", "March", "target" },
				{ "halo", "Halo", "select", nil, true }, { "halo", "Halo", "swirl" }, { "halo", "Halo", "ping" },
				{ "halo", "Halo", "glow" }, { "halo", "Halo", "glow", true }, { "halo", "Halo", "spinner", nil, true },
				{ "halo", "Halo", "spinner", nil, nil, false },
			}
			for _, case in ipairs(CASES) do
				local value, id, art, tint, watch, spin = case[1], case[2], case[3], case[4], case[5], case[6]
				r:Set("rangeLook" .. id .. "Art", art)
				r:Set("rangeLook" .. id .. "Tint", tint or false)
				if id == "Halo" then r:Set("rangeLookHaloSpin", spin) end
				r:Set("rangeLookYou", value)
				ns.RangeLooksRefresh()
				-- (Held at 3 steps out for its checks and shot: q300f and q29e4's shots
				-- came 1-2 s after they were asked, the walk down to 2 steps, then 1.)
				RL.Test(true, 3)
				r:Sleep(1.0)
				local lit, moving, a, t = Read(id, art)
				local label = ("%s, Art %s%s%s"):format(id, art, tint and ", tinted" or "", spin == false and ", Spin off" or "")
				local spinArt = id == "Halo" and ns.RangeLookGameArt(art).spins
				if spinArt then
					-- (Spin, as it starts: its OnUpdate turning the coords, the box still
					-- flat, no pulse; off, the pulse and the art square again.)
					local turning = F.haloSpin:GetScript("OnUpdate") ~= nil
					local u1 = F.haloRing:GetTexCoord()
					r:Sleep(0.3)
					local u2 = F.haloRing:GetTexCoord()
					local w, h = F.haloRing:GetSize()
					local pulse = F.haloRing.motions and F.haloRing.motions.pulse
					if spin == false then
						r:Verdict(not turning and u1 == u2 and (art ~= "spinner" or (pulse and pulse:IsPlaying())),
							("%s: no turn (turning %s, coords %.3f then %.3f), pulsing %s"):format(label, tostring(turning), u1, u2,
							tostring(pulse and pulse:IsPlaying())))
					else
						r:Verdict(turning and u1 ~= u2 and not (pulse and pulse:IsPlaying()) and math.abs(h / w - 0.4) < 0.02,
							("%s: turns flat in place (turning %s, coords %.3f then %.3f, box %.0f x %.0f), no pulse %s"):format(
							label, tostring(turning), u1, u2, w, h, tostring(not (pulse and pulse:IsPlaying()))))
					end
				end
				-- (q29e4: the spell icon on the spot in every shot, none in q300f's.
				-- RL.Test runs Range Hint's own demo too: what the mark shows, logged.)
				local mark = ns.RangeHint and ns.RangeHint.mark
				r:Log(("  %s: Range Hint's mark (the spell icon's) shown %s, alpha %.2f, Range Hint demoing %s"):format(label,
					tostring(mark and mark:IsVisible()), mark and mark:GetEffectiveAlpha() or -1,
					tostring(ns.RangeHint and ns.RangeHint.Demoing and ns.RangeHint.Demoing())))
				r:Verdict(lit and moving, ("%s: lit under you (alpha %.2f, texture %s), motion playing %s"):format(
					label, a, tostring(t:GetTexture()), tostring(moving)))
				-- (q300f: 2 arrows in the shots at 3 steps out, Most 3; the third's
				-- alpha unlogged. The walk's steps, March's eased k and each arrow.)
				local live = ns.RangeHint and ns.RangeHint.Live and ns.RangeHint.Live()
				if id == "March" then
					local each = {}
					for i, arrow in ipairs(F.march) do each[i] = ("%.2f"):format(arrow:GetAlpha()) end
					r:Log(("  %s: steps %s, Most %s, arrows' alpha %s"):format(label, tostring(live and live.target),
						tostring(ns.db and ns.db.rangeLookMarchMost) .. " (default " .. tostring(ns.DEFAULTS.rangeLookMarchMost) .. ")",
						table.concat(each, " ")))
				end
				r:Shot(("under you look %s %s%s%s, held 3 steps out"):format(id, art, tint and " tinted" or "",
					spin == false and " spin off" or ""))
				if watch then
					-- (In range from 4.2 s: gone, its motion stopped, before the walk's
					-- end at 6.8 s. Polled, as platelooks; the walk let go from its start.)
					RL.Test(true)
					local started = GetTime()
					local goneAt
					while GetTime() - started < 6.6 do
						local nowLit, nowMoving = Read(id, art)
						if not nowLit and not nowMoving then goneAt = GetTime() - started break end
						r:Sleep(0.1)
					end
					r:Verdict(goneAt ~= nil, ("%s: gone in range, its motion stopped (at %s s into the walk, in range from 4.2)"):format(
						label, goneAt and ("%.1f"):format(goneAt) or "never"))
				end
				RL.Test(false)
				r:Sleep(0.3)
			end
			-- CineMode on: the looks still drawn (they fade with Range Vision's
			-- mark as CineMode fades the HUD: what shows is logged and shot).
			r.cineAllowed = true
			local cineByTest = false
			if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				cineByTest = true
			end
			r:Sleep(1.0)
			for _, case in ipairs({ { "march", "March", "tutorial" }, { "halo", "Halo", "select" } }) do
				r:Set("rangeLookYou", case[1])
				r:Set("rangeLook" .. case[2] .. "Art", case[3])
				r:Set("rangeLook" .. case[2] .. "Tint", false)
				ns.RangeLooksRefresh()
				RL.Test(true, 3)
				r:Sleep(1.0)
				local lit, moving, a = Read(case[2], case[3])
				local mark = _G.CinematicRangeHint
				r:Verdict(lit and moving, ("CineMode %s, %s: lit (alpha %.2f, Range Vision's frame shown %s, alpha %.2f), motion playing %s"):format(
					tostring(ns.IsCineModeOn and ns.IsCineModeOn()), case[2], a, tostring(mark and mark:IsVisible()),
					mark and mark:GetEffectiveAlpha() or -1, tostring(moving)))
				r:Shot(("under you look %s in CineMode, 3 steps out"):format(case[2]))
				RL.Test(false)
				r:Sleep(0.3)
			end
			if cineByTest and ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
			end
			r.cineAllowed = nil
			-- Their Range Look Style pages: the preview drawing the look, the
			-- editor, nothing over either; a shot; the preview's draw timed.
			-- (q300f: checked ns.rangeLookMade before the page was ever opened; it's
			-- set as the page is made, so the pages were skipped. Opened first now.)
			if not ns.OpenRangeLookStyle then
				return r:Log("no Range Look Style (Style left out): pages not checked")
			end
			for _, case in ipairs({ { "march", "rangeLookMarch", "March" }, { "halo", "rangeLookHalo", "Halo" } }) do
				r:Set("rangeLookYou", case[1])
				ns.RangeLooksRefresh()
				pcall(ns.OpenRangeLookStyle, case[2])
				r:Sleep(0.8)
				local made = ns.rangeLookMade and ns.rangeLookMade(case[2])
				r:Verdict(ns.rangeLookMade ~= nil, case[3] .. ": Range Look Style's page made")
				-- (q7811: March's, the first opened, made but not shown 0.8 s on,
				-- just after the test turned CineMode off; Halo's fine. Waited for
				-- up to 3 s now, and what was shown logged.)
				local shown, waited = false, 0
				while waited < 3 do
					made = ns.rangeLookMade and ns.rangeLookMade(case[2])
					shown = made and made.stage:IsVisible() and made.editor.holder:IsVisible() or false
					if shown then break end
					r:Sleep(0.2)
					waited = waited + 0.2
				end
				local panel0 = _G.SettingsPanel
				r:Verdict(shown, ("%s: its page shows its preview and settings (after %.1f s more; Settings shown %s, page shown %s, picked %s, stage %s, editor %s)"):format(
					case[3], waited, tostring(panel0 and panel0:IsShown()),
					tostring(ns.rangeHintStyleContent and ns.rangeHintStyleContent:IsVisible()), tostring(ns.rangeLookPicked),
					tostring(made and made.stage:IsVisible()), tostring(made and made.editor.holder:IsVisible())))
				if shown then
					local panel = _G.SettingsPanel or UIParent
					-- (q29e4: r:Overlaps said "past the edge of SettingsPanel by 150 px":
					-- the editor's rest, down a page that scrolls (its shots). Its top,
					-- left and right inside the panel now; the rows' layout is the Menu
					-- Lab's.)
					local h, p = made.editor.holder, panel
					local inside = h:GetTop() and p:GetTop() and h:GetTop() <= p:GetTop() + 1
						and h:GetLeft() >= p:GetLeft() - 1 and h:GetRight() <= p:GetRight() + 1
					r:Verdict(inside, ("%s: its settings start inside the panel (top %.0f of %.0f, left %.0f of %.0f, right %.0f of %.0f)"):format(
						case[3], h:GetTop() or -1, p:GetTop() or -1, h:GetLeft() or -1, p:GetLeft() or -1,
						h:GetRight() or -1, p:GetRight() or -1))
					local stage, rig = made.stage, made.stage.rig
					if stage.Seek and rig then
						stage:Seek(1.0)
						local t = case[3] == "March" and rig.march[1] or rig.haloRing
						local a = case[3] == "March" and t:GetAlpha() or rig.halo:GetAlpha()
						r:Verdict(t:IsVisible() and a > 0.05, ("%s: its preview draws it, 3 steps out (alpha %.2f)"):format(case[3], a))
						if stage.Step then
							local t0 = debugprofilestop()
							for _ = 1, 200 do stage.Step(0.001) end
							r:Log(("  preview %s: %.4f ms a frame (200 frames)"):format(case[3], (debugprofilestop() - t0) / 200))
							stage:Seek(1.0)
						end
					end
					r:Sleep(0.6)
					r:Shot(case[3] .. "'s Range Look Style page", { behind = panel })
				end
			end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
		end },
		-- (The looks built from the picks above, 2026-12-09: Brackets' Art
		-- (ours, bold, ornate), Arrows (arrows, pointers) and Beacon (ring,
		-- diamond, arrow, circle), each drawn live by its Test walk, 3 steps
		-- out: lit, its art the game's, its motion playing; then its preview;
		-- a shot each. Offline: Tools/offline/rangelooks.lua.)
		{ key = "platelooks", title = "Brackets' Art, Arrows and Beacon on the target's plate, live and in their previews",
			proven = "q6897 2026-12-09 20/20, every look gone in range at 5.0-5.1 s, previews 0.10-0.13 ms a frame, 0 errors",
			run = function(r)
			local RL = ns.RangeLooks
			if not (RL and ns.RangeLookPreview and ns.RangeLookGameArt) then return r:Skip("Range Vision not loaded (Visions left out)") end
			local function Ready()
				local plate = C_NamePlate.GetNamePlateForUnit("target")
				-- (A mob, not fighting: run q430a took a PvP player mid-fight with
				-- a viper, lost at the 3rd look of 9.)
				return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
					and not UnitIsPlayer("target") and not UnitAffectingCombat("target")
					and not (UnitIsTapDenied and UnitIsTapDenied("target"))
					and plate ~= nil and (not ns.Reachable or ns.Reachable(plate)) and "ok"
			end
			r:WaitFor("Target a living enemy MOB (not a player) nobody is fighting (don't attack), with its nameplate on screen. About a minute of shots follows, nothing more to do.",
				{ handsOff = Ready() and true or nil, check = Ready })
			local guid = UnitGUID("target")
			r:Set("handleRangeHint", true)
			-- Each art's atlas found on this client.
			local missing = {}
			for _, name in ipairs({ "bold", "ornate", "arrows", "pointers", "ring", "diamond", "arrow", "circle" }) do
				if not ns.RangeLookGameArt(name) then missing[#missing + 1] = name end
			end
			r:Verdict(#missing == 0, "every art found on this client" .. (#missing > 0 and (" (missing: " .. table.concat(missing, ", ") .. ")") or ""))
			local CASES = {
				{ "brackets", "Brackets", "ours" }, { "brackets", "Brackets", "bold" }, { "brackets", "Brackets", "ornate" },
				{ "arrows", "Arrows", "arrows" }, { "arrows", "Arrows", "pointers" },
				{ "beacon", "Beacon", "ring" }, { "beacon", "Beacon", "diamond" }, { "beacon", "Beacon", "arrow" },
				{ "beacon", "Beacon", "circle" },
			}
			local F, lost = RL.frames, nil
			for _, case in ipairs(CASES) do
				if not Ready() or UnitGUID("target") ~= guid then lost = case[3]; break end
				local plateValue, id, art = case[1], case[2], case[3]
				r:Set("rangeLookPlate", plateValue)
				r:Set("rangeLook" .. id .. "Art", art)
				ns.RangeLooksRefresh()
				RL.Test(true)
				local started = GetTime()
				r:Sleep(1.0) -- (the walk's first 1.6 s: 3 steps out)
				local tex = id == "Brackets" and F.corners[1] or id == "Arrows" and F.ends[1] or F.beacon
				local lit = tex:IsVisible() and tex:GetAlpha() > 0.05
				local moving = "n/a"
				if id == "Arrows" then
					local n = F.ends[1].nudge
					moving = tostring(n ~= nil and n:IsPlaying())
				elseif id == "Beacon" then
					local kind = ns.RangeLookGameArt(art) and ns.RangeLookGameArt(art).motion
					local g = kind and F.beacon.motions and F.beacon.motions[kind]
					moving = tostring(g ~= nil and g:IsPlaying())
				end
				r:Verdict(lit and moving ~= "false", ("%s, Art %s: lit on the plate (alpha %.2f, texture %s), motion playing %s"):format(
					id, art, tex:GetAlpha(), tostring(tex:GetTexture()), moving))
				if id == "Beacon" and art == "ring" then
					-- (Over the plate's name since 2026-12-11: the name's height + 3,
					-- read in Hang; 0 = the name not read, sitting on the bar's top.
					-- The user: "the beacon ring overlaps the nameplate a bit".)
					local lift = RL.Rig() and RL.Rig().beaconLift or -1
					r:Verdict(lift > 3, ("Beacon: lifted over the plate's name (%s px; 0 = the name not read)"):format(tostring(lift)))
				end
				r:Shot(("plate look %s %s, 3 steps out"):format(id, art))
				-- (Into range: the walk's last stop, 4.2 s to 6.8 s. Shut (the
				-- flash), landed, faded: gone before the walk ends. Run qc4e3
				-- looked once at 4.6 s, mid-flash, ours too: polled now.)
				-- (Run q78c7: a shot takes about 2 s, so a fixed sleep after it
				-- ran past the walk's end (6.8 s) and the looks showed the real
				-- target, out of range: lit. Polled from here, its start logged.)
				r:Log(("    after the shot: %.1f s into the walk"):format(GetTime() - started))
				-- (Run q4b88: alpha read 0.95-1.00 through 6.6 s for every look, ours
				-- too, offline gone at 5.0 s. Gone = alpha under 0.05 or not
				-- visible (a hidden holder keeps its textures' alpha); the walk's
				-- state logged each 0.5 s to say which. No shot in range: one takes
				-- about 2 s, past the walk's end.)
				local goneAt, nextLog = nil, 4.4
				while GetTime() - started < 6.6 do
					local at = GetTime() - started
					local vis, a = tex:IsVisible(), tex:GetAlpha()
					if at >= nextLog then
						nextLog = nextLog + 0.5
						local st = RL.State()
						r:Log(("    %.1f s: visible %s, alpha %.2f, testing %s, plate shown %s, hung %s, k %.2f, flash %.2f, driver %s"):format(
							at, tostring(vis), a, tostring(RL.Testing()), tostring(RL.frames.plate and RL.frames.plate:IsShown()),
							tostring(st.hung), st.kOf and st.kOf[id] or -1, st.flash or -1, tostring(RL.driver:IsShown())))
					end
					if a < 0.05 or not vis then goneAt = at break end
					r:Sleep(0.1)
				end
				r:Verdict(goneAt ~= nil, ("%s, Art %s: gone in range (at %s s into the walk, in range from 4.2; visible %s, alpha now %.2f)"):format(
					id, art, goneAt and ("%.1f"):format(goneAt) or "never", tostring(tex:IsVisible()), tex:GetAlpha()))
				RL.Test(false)
				r:Sleep(0.3)
			end
			-- The previews (the Style page's stage), one each, the art last picked
			-- per look; and each one's draw timed (a frame of the preview's draw).
			local holder = _G.CinematicPlateLooksPreview or CreateFrame("Frame", "CinematicPlateLooksPreview", UIParent)
			holder:SetSize(480, 170)
			holder:ClearAllPoints()
			holder:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
			holder:SetFrameStrata("DIALOG")
			holder:Show()
			holder.bg = holder.bg or holder:CreateTexture(nil, "BACKGROUND")
			holder.bg:SetAllPoints()
			holder.bg:SetColorTexture(0.05, 0.05, 0.07, 0.9)
			local stage = ns.RangeLookPreview(holder, 480, "rangeLookBrackets")
			stage:SetPoint("TOPLEFT", holder, "TOPLEFT")
			for _, look in ipairs({ "rangeLookBrackets", "rangeLookArrows", "rangeLookBeacon" }) do
				stage:SetLook(look)
				stage:Seek(1.0)
				local t0 = debugprofilestop()
				for _ = 1, 200 do stage.Step(0.001) end
				local ms = (debugprofilestop() - t0) / 200
				r:Log(("  preview %s: %.4f ms a frame (200 frames)"):format(look, ms))
				stage:Seek(1.0)
				r:Sleep(1.0)
				r:Shot("preview " .. look)
			end
			stage:Hide()
			holder:Hide()
			r:Verdict(not lost, lost and ("the target was lost or changed at " .. lost) or "every look drawn on one target")
		end },
		-- (The user, 2026-12-12: "range vision nameplate icons aren't centered
		-- over the unit. we need to consider with and without the level box".
		-- A plate's places can't be read, so a thin line is drawn up the middle
		-- of the unit's own plate frame: the ring's middle must sit on it, with
		-- the level box, without it, and with Layout's Balanced bar. Offline:
		-- rangelooks.lua, platelayout.lua.)
		{ key = "beaconcenter", title = "The beacon centered over the unit: level box shown, hidden, and Layout's Balanced",
			needs = "a living enemy mob you can target, its nameplate on screen, out of a fight",
			proven = "q76d3 2026-12-12: 10/10, the ring on the unit's middle in all three shots",
			run = function(r)
			local RL = ns.RangeLooks
			if not (RL and RL.Rig and ns.PlateLayoutBarShift and ns.PlateLayoutChanged) then return r:Fail("Range Vision or the plate layout's code not loaded") end
			-- (The nameplates turned on by the step: the kit's CineMode off left
			-- nameplateShowEnemies at 0, so no target ever had one and the box
			-- waited on for good, qb2f0 "stuck".)
			if InCombatLockdown() then
				r:WaitFor("Hands off: waiting for the fight to end.", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			if not r:PlateSetup("crowd") then return r:Fail("enemy nameplates didn't turn on (the line above says which setting)") end
			local function WhyNot()
				local why = InCombatLockdown() and "you're in a fight" or ns.RangeTargetWhyNot()
				if why then return why end
				if UnitIsPlayer("target") then return "that's a player, not a mob" end
				local plate = C_NamePlate.GetNamePlateForUnit("target")
				if not plate then return "that mob has no nameplate up: get closer or face it" end
				if not ns.Reachable(plate) then return "that nameplate is locked by the game: try another mob" end
			end
			local function Ready() return not WhyNot() and "ok" end
			-- (What's still missing, logged as it changes and said in the box once each.)
			local ASK = "Target a living enemy MOB (don't attack), its nameplate on screen. Three shots follow, nothing more to do."
			local said, last = {}, nil
			r:WaitFor(ASK, { handsOff = Ready() and true or nil, check = function()
				local why = WhyNot()
				if why ~= last then
					last = why
					r:Log("  waiting on: " .. tostring(why or "nothing"))
					if why and why ~= "no target" and not said[why] then
						said[why] = true
						r:Prompt(ASK, "Not yet: " .. why .. ".")
					end
				end
				return not why and "ok"
			end })
			if InCombatLockdown() then return r:Skip("in a fight: plate settings can't change") end
			local guid = UnitGUID("target")
			r:Set("handleRangeHint", true)
			RowsAsNew(r)
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookPlate", "beacon")
			r:Set("rangeLookBeaconArt", "ring")
			r:Set("styleGeneral", true)
			r:Set("handlePlateStyle", true)
			local guide = _G.CinematicBeaconGuide or CreateFrame("Frame", "CinematicBeaconGuide", UIParent)
			guide.line = guide.line or guide:CreateTexture(nil, "OVERLAY")
			guide.line:SetAllPoints()
			guide.line:SetColorTexture(0, 1, 1, 1)
			for _, case in ipairs({
				{ "level box shown", "show", false, true }, { "level box hidden", "hide", false, false },
				{ "level box shown, Layout's Balanced", "show", true, true },
			}) do
				r:Set("styleOver_platePartLevel", case[2])
				r:Set("plateLayout", case[3])
				r:Set("plateLayoutData", case[3] and { all = { center = "balanced", parts = {} } } or {})
				ns.PlateLayoutChanged()
				ns.RangeLooksRefresh()
				RL.Test(true, 3) -- (held 3 steps out)
				r:Sleep(1.5)
				local plate = C_NamePlate.GetNamePlateForUnit("target")
				if not (plate and plate.UnitFrame) or UnitGUID("target") ~= guid then
					RL.Test(false)
					guide:Hide()
					r:PlateSetupEnd()
					return r:Skip("the target or its nameplate went away at: " .. case[1])
				end
				local uf = plate.UnitFrame
				guide:ClearAllPoints()
				guide:SetSize(1, 110)
				local okG, err = pcall(guide.SetPoint, guide, "BOTTOM", uf, "BOTTOM", 0, 0)
				guide:SetShown(okG)
				local rig, st = RL.Rig(), RL.State()
				local shift = ns.PlateLayoutBarShift(plate)
				r:Log(("  %s: mark on %s, x %s, the bar's shift %s, holder's right on %s, lift %s, guide %s, error %s"):format(case[1],
					rig.mid == uf.HealthBarsContainer and "the bar's container" or "something else", tostring(rig.midX), tostring(shift),
					st.plateRight == uf.PlayerLevelDiffFrame and "the level box" or "the bar", tostring(rig.beaconLift),
					tostring(okG or err), tostring(st.placeError)))
				r:Verdict(st.hung and rig.beacon:IsVisible() and rig.beacon:GetAlpha() > 0.5, case[1] .. ": the ring is lit on the plate")
				r:Verdict((st.plateRight == uf.PlayerLevelDiffFrame) == case[4], case[1] .. ": the level box is as this case says")
				r:Verdict(rig.mid == uf.HealthBarsContainer and (shift ~= 0) == case[3] and (shift == 0) == (rig.midX == 0),
					case[1] .. ": the ring over the unit, the bar's shift undone")
				r:Shot(case[1] .. ": the ring's middle on the light blue line (the unit's middle)")
				RL.Test(false)
				guide:Hide()
				r:Sleep(0.3)
			end
			r:PlateSetupEnd()
		end },
		-- Before Range Vision's release (Tools/range-vision-release-plan.md):
		-- /cine prerelease's own check of it, run here first. Every look shown
		-- once by its Test, no target needed, then off and all back.
		{ key = "everylook", title = "Range Vision's check for /cine prerelease: on, every look, off, all back",
			proven = "q7ccf 2026-12-12: 20 looks shown, all back, game settings too",
			handsOff = true, seconds = 25, run = function(r)
			local smoke
			for _, each in ipairs(ns.PrereleaseSmoke or {}) do
				if each.name:find("^range vision") then smoke = each end
			end
			if not smoke then return r:Fail("the check isn't in /cine prerelease") end
			if InCombatLockdown() then
				r:WaitFor("Hands off: waiting for the fight to end.", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			-- (In the undo first, so a /reload halfway puts them back too.)
			r:Set("visionsAll", true)
			r:Set("handleRangeHint", ns.db.handleRangeHint)
			r:Set("rangeLookSelfHighlight", ns.db.rangeLookSelfHighlight)
			for _, choice in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(choice.key, ns.db[choice.key]) end
			local status, detail
			local function Done(s, d) status, detail = s, d end
			local now, why = smoke.fn(Done)
			if now then Done(now, why) end
			r:Sleep(4)
			r:Shot("several looks at once")
			r:WaitFor("Hands off: every Range Vision look, one after another.", { handsOff = true, check = function() return status ~= nil end })
			if status == "skip" then return r:Skip(tostring(detail)) end
			r:Verdict(status == "pass", ("the check says %s: %s"):format(tostring(status), tostring(detail)))
		end },
		-- The click line's landing with Shoulder Cam on and Frames follow you off
		-- (the user's video, 2026-12-12; offline: clicklanding.lua). A line is
		-- drawn where the click's line lands: on you, as high as Under you's looks.
		{ key = "landing", title = "Click line lands on you, Shoulder Cam on and Frames follow you off",
			proven = "q5877 2026-12-12: on you sideways, at Under you's height (hips at zoom 9)",
			handsOff = true, seconds = 15, needs = "stand still on open ground, off your mount", run = function(r)
			local RL = ns.RangeLooks
			if not (ns.ApplyShoulderCam and ns.ShoulderYouFromSpot and RL and RL.Landing) then return r:Skip("Shoulder Cam isn't loaded") end
			r:Set("handleRangeHint", true)
			r:Set("rangeLookClick", "tracer")
			r:Set("shoulderCam", true)
			r:Set("shoulderCamFrames", false)
			ns.ApplyShoulderCam()
			ns.RangeLooksRefresh()
			r:Sleep(4)
			local across, up = ns.ShoulderYouFromSpot()
			local x, y = RL.Landing()
			local scale = UIParent:GetEffectiveScale()
			r:Log(("  lands at %s, %s (screen pixels), the camera has you %s across, %s up from the usual spot, zoom %.1f"):format(
				tostring(x), tostring(y), tostring(across), tostring(up), GetCameraZoom()))
			if not x then return r:Fail("no landing spot") end
			if math.abs(tonumber(across) or 0) < 5 then
				return r:Skip("the camera isn't over your shoulder now (mounted, indoors or zoomed right in?)")
			end
			local guide = _G.CinematicBeaconGuide or CreateFrame("Frame", "CinematicBeaconGuide", UIParent)
			guide.line = guide.line or guide:CreateTexture(nil, "OVERLAY")
			guide.line:SetAllPoints()
			guide.line:SetColorTexture(0, 1, 1, 1)
			guide:SetSize(60, 2)
			guide:ClearAllPoints()
			guide:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
			guide:Show()
			r:Shot("the light blue line: where the click's line lands, on you, as high as Under you's looks")
			guide:Hide()
			r:Pass("landing read and shot (the shot says if it's on you)")
		end },
		-- (The user, 2026-12-12, of Beacon: Circle: "glitches out a bit as it
		-- gets to the largest size". Row A moves as it did, on the game's
		-- BOUNCE looping; row B by the looks' own motions now. First each
		-- circle's progress every frame for 4 s, then one question. Offline:
		-- Tools/offline/rangelooks.lua.)
		{ key = "beaconturn", title = "Beacon's motions at their turn: as they were (row A) and now (row B)",
			proven = "q9ed5 2026-12-12 2/2: row A glitched, row B clean (rule forever.animation.bounce-jumps-at-turn)",
			run = function(r)
			if not (ns.RangeLookMotion and ns.RangeLookGameArt) then return r:Skip("Range Vision not loaded (Visions left out)") end
			local holder = _G.CinematicBeaconTurn or CreateFrame("Frame", "CinematicBeaconTurn", UIParent)
			holder:SetSize(560, 360)
			holder:ClearAllPoints()
			holder:SetPoint("CENTER", UIParent, "CENTER", 0, -60)
			holder:SetFrameStrata("DIALOG")
			holder:Show()
			if not rawget(holder, "rows") then -- (rawget: the offline stand-in's frames answer any name)
				local bg = holder:CreateTexture(nil, "BACKGROUND")
				bg:SetAllPoints()
				bg:SetColorTexture(0.05, 0.05, 0.07, 1)
				holder.rows = { A = {}, B = {} }
				for i, name in ipairs({ "A", "B" }) do
					local label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
					label:SetPoint("LEFT", holder, "TOPLEFT", 20, -100 - (i - 1) * 170)
					label:SetText("Row " .. name)
					for j, case in ipairs({ { "circle", "pulse" }, { "diamond", "spin" }, { "arrow", "bob" } }) do
						local art = ns.RangeLookGameArt(case[1])
						if art then
							local tex = holder:CreateTexture(nil, "OVERLAY")
							tex:SetTexture(art.sheet)
							tex:SetTexCoord(art.l, art.r, art.t, art.b)
							local s = 90 / math.max(art.w, art.h)
							tex:SetSize(art.w * s, art.h * s)
							tex:SetPoint("BOTTOM", holder, "TOPLEFT", 40 + j * 140, -150 - (i - 1) * 170)
							local group
							if name == "B" then
								group = ns.RangeLookMotion(tex, case[2])
							else
								group = tex:CreateAnimationGroup()
								group:SetLooping("BOUNCE")
								local move = group:CreateAnimation(case[2] == "bob" and "Translation" or "Scale")
								if case[2] == "bob" then
									move:SetOffset(0, 5)
								else
									local x, y = case[2] == "spin" and 0.04 or 1.25, case[2] == "spin" and 1 or 1.25
									if move.SetScaleTo then move:SetScaleTo(x, y) else move:SetScale(x, y) end
									move:SetOrigin(case[2] == "spin" and "CENTER" or "BOTTOM", 0, 0)
								end
								move:SetDuration(case[2] == "spin" and 0.55 or case[2] == "bob" and 0.45 or 0.5)
								move:SetSmoothing(case[2] == "spin" and "IN" or "IN_OUT")
							end
							holder.rows[name][case[1]] = { tex = tex, group = group }
						end
					end
				end
			end
			local A, B = holder.rows.A.circle, holder.rows.B.circle
			if not (A and B) then
				holder:Hide()
				return r:Fail("the circle's art isn't on this client")
			end
			for _, row in pairs(holder.rows) do
				for _, piece in pairs(row) do piece.group:Stop(); piece.group:Play() end
			end
			-- Each frame: the moves' smoothed progress and the drawn height, if
			-- the game says them (a plain number only).
			local function Plain(object, method)
				local ok, value = pcall(function() return object[method](object) end)
				return ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
			end
			local function Watch(piece)
				local anims = { piece.group:GetAnimations() }
				return { piece = piece, anims = anims, lines = {}, high = 0, low = math.huge }
			end
			local watches = { A = Watch(A), B = Watch(B) }
			local started = GetTime()
			while GetTime() - started < 4 do
				for _, w in pairs(watches) do
					local parts = {}
					for i, anim in ipairs(w.anims) do
						local p = Plain(anim, "GetSmoothProgress")
						parts[i] = p and ("%.3f"):format(p) or "?"
						if p then w.high, w.low = math.max(w.high, p), math.min(w.low, p) end
					end
					w.lines[#w.lines + 1] = ("%.3f:%s/%s"):format(GetTime() - started, table.concat(parts, "+"),
						tostring(Plain(w.piece.tex, "GetHeight")))
				end
				r:Sleep(0)
			end
			for _, name in ipairs({ "A", "B" }) do
				local w = watches[name]
				r:Log(("row %s circle: %d frames, smoothed progress %.3f to %.3f (time:progress/height)"):format(name, #w.lines, w.low, w.high))
				for i = 1, math.min(#w.lines, 200), 10 do
					r:Log("    " .. table.concat(w.lines, " ", i, math.min(i + 9, #w.lines)))
				end
			end
			r:Verdict(A.group:IsPlaying() and B.group:IsPlaying(), "both circles still looping after 4 s")
			r:Shot("Beacon's motions, row A as it was, row B now")
			local _, answer = r:WaitFor("Watch both rows a few seconds, the circle above all. Which one glitches as it turns (at its largest)?",
				{ buttons = { "Row A", "Row B", "Both", "Neither" } })
			r:Log("answer: " .. tostring(answer) .. " (A = as it was, B = now)")
			r:Verdict(answer == "Row A" or answer == "Neither", "row B, the looks' motions now: no glitch seen (" .. tostring(answer) .. ")")
			if answer == "Neither" then r:Log("  row A didn't show the glitch either: BOUNCE not proven as its cause here") end
			for _, row in pairs(holder.rows) do
				for _, piece in pairs(row) do piece.group:Stop() end
			end
			holder:Hide()
		end },
		{ key = "plateline", title = "a line from the target's nameplate to under you (probe)",
			proven = "q5456 2026-12-02 (answered NO: only W5, both ends on the plate, joins; rule forever.plate.line-end-not-ours)",
			run = function(r)
			r:WaitFor("Target a mob 15-30 yards in front of you (don't attack). Enemy nameplates on.", {
				check = function()
					return UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target") ~= nil and "ok"
				end,
			})
			local plate = C_NamePlate.GetNamePlateForUnit("target")
			local uf = plate and plate.UnitFrame
			r:Fields("target plate", {
				shown = function() return plate:IsShown() end,
				visible = function() return plate:IsVisible() end,
				forbidden = function() return plate.IsForbidden and plate:IsForbidden() end,
				unitFrame = function() return uf ~= nil end,
				anchoringRestricted = function() return plate.IsAnchoringRestricted and plate:IsAnchoringRestricted() end,
				inCombat = function() return InCombatLockdown() end,
			})
			local holder = _G.CinematicPlateLineHolder or CreateFrame("Frame", "CinematicPlateLineHolder", UIParent)
			holder:SetAllPoints(UIParent)
			holder:SetFrameStrata("BACKGROUND")
			holder:Show()
			local feet = _G.CinematicPlateLineFeet or CreateFrame("Frame", "CinematicPlateLineFeet", UIParent)
			feet:SetSize(1, 1)
			feet:ClearAllPoints()
			feet:SetPoint("CENTER", UIParent, "CENTER", 0, -UIParent:GetHeight() * 0.12)
			feet:Show()
			if not holder.CreateLine then return r:Fail("no CreateLine on this client") end

			-- Run 1 (qb780): a start on the plate works, but then an end on our
			-- own frame errors "Not allowed to depend on" (rule
			-- forever.plate.line-end-not-ours). Run 2: every other end we could
			-- use, each its own line and color, A/B in one go.
			local DOT = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\RangeArt_dot_normal_core"
			local low = -UIParent:GetHeight() * 0.12
			local me = C_NamePlate.GetNamePlateForUnit("player")
			r:Fields("your own plate (personal bars)", {
				exists = function() return me ~= nil end,
				forbidden = function() return me and me.IsForbidden and me:IsForbidden() end,
				shown = function() return me and me:IsShown() end,
				nameplateShowSelf = function() return GetCVar("nameplateShowSelf") end,
				prdOn = function() return ns.db.prdOn end,
			})
			local ways = {
				{ id = "W1", what = "end on UIParent", color = { 0.94, 0.54, 0.31 }, dotted = true,
					end_ = function(l) l:SetEndPoint("CENTER", UIParent, 0, low) end },
				{ id = "W2", what = "end on WorldFrame", color = { 0.35, 0.6, 1 },
					end_ = function(l) l:SetEndPoint("CENTER", WorldFrame, 30, low) end },
				{ id = "W3", what = "end on your own plate (personal bars)", color = { 0.4, 1, 0.4 }, dotted = true,
					end_ = function(l)
						if not me then error("no plate for player") end
						l:SetEndPoint("TOP", me, 0, 0)
					end },
				{ id = "W4", what = "end on our frame FIRST, then start on the plate", color = { 1, 0.3, 0.8 }, endFirst = true,
					end_ = function(l) l:SetEndPoint("CENTER", feet, -30, 0) end },
				{ id = "W5", what = "both ends on the target plate (a short line under it: lines draw at all?)",
					color = { 1, 1, 1 },
					end_ = function(l) l:SetEndPoint("BOTTOMRIGHT", plate, 0, -20) end },
			}
			local lines, worked = {}, {}
			for _, w in ipairs(ways) do
				local l = holder:CreateLine(nil, "ARTWORK")
				l:SetThickness(w.dotted and 10 or 3)
				if w.dotted then
					r:Probe(w.id .. " SetTexture(dot, REPEAT)", function() return l:SetTexture(DOT, "REPEAT", "REPEAT") end)
					l:SetTexCoord(0, 12, 0, 1)
					l:SetVertexColor(w.color[1], w.color[2], w.color[3], 0.95)
				else
					l:SetColorTexture(w.color[1], w.color[2], w.color[3], 0.9)
				end
				local okS, okE
				if w.endFirst then
					okE = r:Probe(w.id .. " end: " .. w.what, w.end_, l)
					okS = r:Probe(w.id .. " start on plate.UnitFrame", function() l:SetStartPoint("BOTTOM", uf or plate, 0, 0) end)
				else
					okS = r:Probe(w.id .. " start on plate.UnitFrame", function() l:SetStartPoint("BOTTOM", uf or plate, 0, 0) end)
					okE = r:Probe(w.id .. " end: " .. w.what, w.end_, l)
				end
				lines[w.id] = l
				if okS and okE then worked[#worked + 1] = w.id end
				r:Log(("%s (%s): start %s, end %s"):format(w.id, w.what, tostring(okS), tostring(okE)))
			end
			r:Sleep(0.5)
			for _, w in ipairs(ways) do
				local l = lines[w.id]
				r:Fields(w.id .. " reads", {
					visible = function() return l:IsVisible() end,
					width = function() return l:GetWidth() end,
					left = function() return l:GetLeft() end,
					restricted = function() return l.IsAnchoringRestricted and l:IsAnchoringRestricted() end,
				})
			end
			r:Log("ways with both ends set: " .. (#worked > 0 and table.concat(worked, ", ") or "none"))
			r:Verdict(#worked > 0, "some way joins the plate to a point under you: " .. table.concat(worked, ", "))
			r:Prompt("Hands off: the lines are up (orange dotted W1, blue W2, green dotted W3, pink W4, white W5)",
				nil, 6, nil, true)
			r:Shot("the lines: orange dotted W1, blue W2, green dotted W3, pink W4, white W5")
			r:Sleep(4)
			r:Shot("4 s later: do they still meet the plate?")
			r:Log("by eye: which lines show, and do they run from the plate to under you")
			holder:Hide()
			feet:Hide()
		end },
		-- Run q60d2 (2026-12-12): a level 6 mage's only spell nobody asked about
		-- was Fireball, so the release step couldn't tell. Now its own step, Range
		-- Vision off for it, so your own attacks can be the three. Your one
		-- action: target an enemy.
		{ key = "sharedcheck", title = "Two users of one spell's range check: one turns it off (probe)",
			needs = "an enemy you can target, any distance", run = function(r)
			if not (C_Spell.EnableSpellRangeCheck and C_SpellBook) then return r:Skip("no range events on this client") end
			r:Set("handleRangeHint", false)
			ns.RangeHintRefresh()
			r:Sleep(0.3)
			local function Name(id) return ("%s (%s)"):format(tostring(C_Spell.GetSpellName(id)), tostring(id)) end
			-- Three of your spells: one turned on, one on twice and off once, one
			-- on and off. Which are told of as you target?
			local taken, free = {}, {}
			for _, name in ipairs({ "EssentialCooldownViewer", "UtilityCooldownViewer" }) do
				local viewer = _G[name]
				for _, child in ipairs(viewer and { viewer:GetChildren() } or {}) do
					if child.rangeCheckSpellID then taken[child.rangeCheckSpellID] = true end
				end
			end
			local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
			for tab = 1, C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetNumSpellBookSkillLines() or 0 do
				local line = C_SpellBook.GetSpellBookSkillLineInfo(tab)
				for i = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
					local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
					local id = item and item.spellID
					if id and #free < 3 and not taken[id] and not item.isPassive and not item.isOffSpec and C_Spell.SpellHasRange(id)
						and C_Spell.IsSpellHarmful(id) then
						taken[id] = true
						free[#free + 1] = id
					end
				end
			end
			local told = {}
			local ear = CreateFrame("Frame")
			ear:RegisterEvent("SPELL_RANGE_CHECK_UPDATE")
			ear:SetScript("OnEvent", function(_, _, id) if Plain(id) then told[id] = (told[id] or 0) + 1 end end)
			for i, id in ipairs(free) do
				C_Spell.EnableSpellRangeCheck(id, true)
				if i == 2 then C_Spell.EnableSpellRangeCheck(id, true) end
				if i >= 2 then C_Spell.EnableSpellRangeCheck(id, false) end
			end
			local function Enemy()
				return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target") and true or false
			end
			local had = UnitExists("target") and UnitGUID("target") or nil
			r:WaitFor(had and "Target another enemy, then hands off (no scrolling)" or "Target an enemy, then hands off (no scrolling)", {
				check = function()
					if not Enemy() then return false end
					local now = UnitGUID("target")
					return not Plain(now) or not Plain(had) or now ~= had
				end })
			r:Sleep(0.6)
			for i, what in ipairs({ "on", "on twice, off once", "on, then off" }) do
				r:Log(("range check %s, %s: told %s"):format(what, free[i] and Name(free[i]) or "no spell for it",
					tostring(free[i] and told[free[i]] or 0)))
			end
			if free[1] and free[2] and told[free[1]] then
				r:Log("ANSWER: one user turning a spell's range check off " .. (told[free[2]] and "leaves it on for another"
					or "SILENCES it for another"))
			else
				r:Log("ANSWER: not told for the plain one either (or too few spells): not settled")
			end
			for i, id in ipairs(free) do if i == 1 or i == 2 then C_Spell.EnableSpellRangeCheck(id, false) end end
			ear:UnregisterAllEvents()
			r:Verdict(#free >= 3 and told[free[1]] ~= nil and not told[free[3]], ("the probe could tell: %d spells, the one left on told, the one turned off not"):format(#free))
			r:Set("handleRangeHint", true)
			ns.RangeHintRefresh()
		end },
		-- The release audit's fixes on the real game (2026-12-12; offline:
		-- rangespellmatrix, rangecameramatrix). Not known before it: what the game answers for a spell with a least range, whether the
		-- experimental camera warning stays away, and Click's three pictures
		-- (new files: the game restarted once). Your one action: target an enemy.
		{ key = "release", title = "Release audit: the spells read, the camera looks, a click line cut off",
			needs = "an enemy you can target, any distance", run = function(r)
			local RH, RL = ns.RangeHint, ns.RangeLooks
			if not (RH and RL and RL.ClickTest and ns.RangeLeanOff and C_Spell.EnableSpellRangeCheck) then
				return r:Skip("Range Vision not loaded")
			end
			local function Refresh()
				ns.RangeHintRefresh()
				ns.RangeLooksRefresh()
			end
			r:Set("handleRangeHint", true)
			RowsAsNew(r, "auto")
			for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
			r:Set("rangeLookClickRing", false)
			r:Set("rangeLookSelfHighlight", false)
			Refresh()
			local warned = ns.cameraWarningQuiet
			r:Set("rangeLookYou", "march") -- (a row in use: its own answer logged below)
			Refresh()
			local function Name(id) return ("%s (%s)"):format(tostring(C_Spell.GetSpellName(id)), tostring(id)) end

			-- The spells: what Auto reads, the macros' among them.
			local ranged, _, melee = RH.Spells()
			local function Names(list)
				local t = {}
				for i, id in ipairs(list or {}) do
					local info = C_Spell.GetSpellInfo(id)
					t[i] = ("%s %s-%s yd"):format(Name(id), tostring(info and info.minRange), tostring(info and info.maxRange))
				end
				return #t > 0 and table.concat(t, ", ") or "none"
			end
			r:Log("attacks read, ranged: " .. Names(ranged))
			r:Log("attacks read, melee: " .. Names(melee))
			r:Verdict(RH.Chosen() ~= nil, "Auto has an attack to go by: " .. (RH.Chosen() and Name(RH.Chosen()) or "none"))

			local function Enemy()
				return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target") and true or false
			end
			r:WaitFor("Target an enemy, then hands off (no scrolling)", { handsOff = Enemy() or nil, check = Enemy })
			r:Sleep(0.6)

			-- A spell with a least range: the game's own answers, here.
			for _, id in ipairs(ranged or {}) do
				local info = C_Spell.GetSpellInfo(id)
				if info and (info.minRange or 0) > 0 then
					r:Probe("in range of the target: " .. Name(id), C_Spell.IsSpellInRange, id, "target")
				end
			end
			if not InCombatLockdown() then
				r:Probe("within trade distance (2)", CheckInteractDistance, "target", 2)
				r:Probe("within duel distance (3)", CheckInteractDistance, "target", 3)
			end
			State(r, "Range Vision's own answer")
			r:Set("rangeLookYou", "none")
			Refresh()

			-- Camera breathes: out, crossed, back; then your own zoom meanwhile.
			local yours = GetCameraZoom()
			local function ZoomTo(to)
				local by = to - GetCameraZoom()
				if by > 0 then CameraZoomOut(by) elseif by < 0 then CameraZoomIn(-by) end
				r:Sleep(2) -- (and past the moment after your zoom when none of ours moves)
				return GetCameraZoom()
			end
			local function Breathes(zoomIn)
				RH.Fake(true)
				r:Set("rangeLookCamera", "breathe")
				Refresh()
				r:Sleep(0.3)
				local from = GetCameraZoom()
				RH.Fake(false)
				r:Sleep(1.2)
				local out = GetCameraZoom()
				if zoomIn then
					CameraZoomIn(zoomIn)
					r:Sleep(1.2)
				end
				local before = GetCameraZoom()
				RH.Fake(true)
				r:Sleep(1.8)
				local after = GetCameraZoom()
				r:Set("rangeLookCamera", "none")
				Refresh()
				return from, out, before, after
			end
			ZoomTo(9)
			local from, out, _, after = Breathes()
			r:Verdict(out > from + 1 and math.abs(after - from) < 0.15,
				("Camera breathes: %.2f, out to %.2f, back to %.2f"):format(from, out, after))
			r:Sleep(1)
			local before
			from, out, before, after = Breathes(4)
			r:Verdict(out > from + 1 and before < from - 1 and math.abs(after - before) < 0.15,
				("zoomed in yourself while it was out: %.2f, out to %.2f, yours %.2f, left at %.2f"):format(from, out, before, after))

			-- Camera leans: nothing while in range, then eased up; no warning.
			local ENABLE, YAW = "test_cameraTargetFocusEnemyEnable", "test_cameraTargetFocusEnemyStrengthYaw"
			local function Warning() return StaticPopup_Visible and StaticPopup_Visible("EXPERIMENTAL_CVAR_WARNING") and true or false end
			r:Log(("the warning already kept quiet before this step (Shoulder Cam on): %s"):format(tostring(warned)))
			r:Set("shoulderCamTargetTurn", false)
			if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
			r:Sleep(1.5)
			local own = { GetCVar(ENABLE), GetCVar(YAW) }
			r:Set("rangeLookCamera", "lean")
			Refresh()
			r:Sleep(0.5)
			local inYaw = tonumber(GetCVar(YAW)) or 0
			RH.Fake(false)
			r:Sleep(2)
			local outYaw, popup = tonumber(GetCVar(YAW)) or 0, Warning()
			r:Verdict((GetCVar(ENABLE) ~= "1" or inYaw == 0) and outYaw > 0 and GetCVar(ENABLE) == "1" and not popup,
				("Camera leans: strength %.2f in range, %.2f out of range, the game's warning up %s"):format(inYaw, outYaw, tostring(popup)))
			r:Set("rangeLookCamera", "none")
			Refresh()
			r:Sleep(2)
			r:Verdict(GetCVar(ENABLE) == own[1] and math.abs((tonumber(GetCVar(YAW)) or 0) - (tonumber(own[2]) or 0)) < 0.001,
				("your own camera settings back: %s %s, they were %s %s"):format(tostring(GetCVar(ENABLE)), tostring(GetCVar(YAW)),
					tostring(own[1]), tostring(own[2])))
			ZoomTo(yours)

			-- A click line: its pictures, then Range Vision off mid flight.
			r:Set("rangeLookClick", "tracer")
			Refresh()
			local held = true
			local pin = CreateFrame("Frame")
			pin:SetScript("OnUpdate", function()
				local click = held and RL.ClickState()
				if click and click.way then click.age = 0.35 * click.way * 0.57 end
			end)
			local drew = RL.ClickTest()
			r:Sleep(0.2)
			local F = RL.frames
			local function Lit()
				local n = 0
				for _, seg in ipairs(F.clickBeams) do
					if seg.core:IsVisible() and seg.core:GetAlpha() > 0.05 then n = n + 1 end
				end
				return F.clickHead:IsVisible() and F.clickHead:GetAlpha() > 0.05 and n + 1 or n
			end
			local lit = Lit()
			r:Shot("Click's line held on its way to you: its three new pictures (a green or black box: not loaded)")
			r:Set("handleRangeHint", false)
			Refresh()
			held = false
			pin:SetScript("OnUpdate", nil)
			r:Sleep(0.3)
			r:Verdict(drew == true and lit > 0 and Lit() == 0, ("Range Vision off mid flight: %d parts lit, then %d"):format(lit, Lit()))
			r:Shot("just after: nothing of the line left")
			r:Set("handleRangeHint", true)
			RH.Fake(nil)
			Refresh()
		end },
	},
	finish = function()
		if ownSound then ns.PlayOwnSound, ownSound = ownSound, nil end
		if ns.RangeHint then
			ns.RangeHint.Fake(nil)
			if ns.RangeHint.FakeSteps then ns.RangeHint.FakeSteps(nil) end
			if ns.RangeLooks then ns.RangeLooks.SlowOneShots(1) end
			if ns.RangeLooksRefresh then C_Timer.After(0.1, ns.RangeLooksRefresh) end
			if ns.RangeHint.Mover() and ns.RangeHint.Mover():IsShown() then ns.RangeHint.EditExit() end
		end
		-- (the plateline probe's frames, if a stop cut it short)
		for _, name in ipairs({ "CinematicPlateLineHolder", "CinematicPlateLineFeet", "CinematicPlateArtProbe", "CinematicPlateLooksPreview",
			"CinematicUnderArtProbe", "CinematicBeaconGuide" }) do
			if _G[name] then _G[name]:Hide() end
		end
		-- (the plateart probe hides Range Vision's own plate looks while it runs)
		if _G.CinematicRangePlateLooks then _G.CinematicRangePlateLooks:SetAlpha(1) end
	end,
})

-- Dying with an enemy targeted (ledger range-vision-rows.md, D1): everything
-- of Range Vision's gone while you're dead, and back once you're alive. Read
-- as it happens in play, no test asks you to die: a "rangedead" line each time.
-- Cost, dev copy only: a few events at a death, nothing else.
do
	local watch = CreateFrame("Frame")
	watch:RegisterEvent("PLAYER_DEAD")
	watch:RegisterEvent("PLAYER_ALIVE")
	watch:RegisterEvent("PLAYER_UNGHOST")
	watch:SetScript("OnEvent", function(_, event)
		if not (ns.RangeHintOn and ns.RangeHintOn() and ns.RangeHint and ns.RangeLooks) then return end
		C_Timer.After(2.5, function()
			local hint, looks = ns.RangeHint.State(), ns.RangeLooks.State()
			local dead = UnitIsDeadOrGhost("player")
			local up = (looks.k or 0) > 0 or (hint.alpha or 0) > 0.01
			ns.Log("rangedead", ("%s, 2.5 s on: dead %s, target %s, gate %s, steps %s, spell icon %s: %s"):format(event, tostring(dead),
				tostring(UnitExists("target")), tostring(ns.RangeTargetWhyNot() or "ok"), tostring(looks.k), tostring(hint.alpha),
				dead and (up and "FAIL, something up" or "ok, nothing up") or "alive"))
		end)
	end)
end

-- An enemy you target with only its name up (the user, 2026-12-12: "with range
-- vision i only see the name"; four runs met none, as Your target's row keeps
-- its nameplate on): caught as you play, no test. 2.5 s after each target, and
-- after your target's plate goes, its plate is read once; none up is a line
-- in the log ("nameonly"), and the first one picked that way a login a chat line.
-- A plate that went may only be off screen: logged as that, no chat line.
-- Cost, dev copy only: a timer a target, one compare a plate that goes, 20
-- lines a login at most.
do
	local DELAY, MOST = 2.5, 20
	local pick, good, lines, told = 0, 0, 0, false
	local platedUnit -- (the token your target's plate had when last read)
	local function Flag(v) return not (issecretvalue and issecretvalue(v)) and v and true or false end
	local function Read(mine, why)
		if mine ~= pick or ns.TestKit.Running() or not (ns.IsCineModeOn and ns.IsCineModeOn()) then return end
		if not Flag(UnitExists("target")) or ns.IsEnemyUnit("target") ~= true or Flag(UnitIsDeadOrGhost("target")) then return end
		local plate = C_NamePlate.GetNamePlateForUnit("target")
		local uf = plate and plate.UnitFrame
		local bar = uf and (uf.healthBar or uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar)
		local alpha = bar and bar:IsVisible() and bar:GetEffectiveAlpha() or 0
		if issecretvalue and issecretvalue(alpha) then return end
		platedUnit = plate and (plate.namePlateUnitToken or uf and uf.unit) or nil
		if alpha >= 0.5 then good = good + 1 return end
		if lines >= MOST then return end
		lines = lines + 1
		local okLocked, locked = pcall(C_NamePlate.GetNamePlateForUnit, "target", true)
		local state = {}
		for _, cvar in ipairs({ "nameplateShowAll", "nameplateShowEnemies", "nameplateMaxDistance", "nameplateCheckDistanceForTarget",
			"UnitNameNPC", "UnitNameHostleNPC" }) do
			state[#state + 1] = ("%s %s%s"):format(cvar, tostring(GetCVar(cvar)),
				ns.db.savedCVars and ns.db.savedCVars[cvar] ~= nil and " held" or "")
		end
		ns.Log("nameonly", ("%s: plate %s, locked plate %s, bar %.2f | Your target's row %s | Range Vision %s, its nameplate look %s | %s | place %s, in a fight %s | %d plates up, %d targets fine before"):format(
			why, plate and "yes" or "NONE", tostring(okLocked and locked ~= nil), alpha, tostring(ns.db.plateAlwaysYourTarget),
			tostring(ns.RangeHintOn and ns.RangeHintOn()), tostring(ns.db.rangeLookPlate), table.concat(state, ", "),
			tostring(ns.PlateSuffix() or "open world"), tostring(InCombatLockdown()), #(C_NamePlate.GetNamePlates() or {}), good))
		if why == "targeted" and not told then
			told = true
			ns.Print("Dev: caught an enemy you targeted with no nameplate. /reload saves what it read.")
		end
	end
	local watch = CreateFrame("Frame")
	watch:RegisterEvent("PLAYER_TARGET_CHANGED")
	watch:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
	watch:SetScript("OnEvent", function(_, event, unit)
		if event == "PLAYER_TARGET_CHANGED" then
			pick, platedUnit = pick + 1, nil
			if not Flag(UnitExists("target")) then return end
		elseif unit ~= platedUnit or not unit then
			return
		else
			platedUnit = nil
		end
		local mine, why = pick, event == "PLAYER_TARGET_CHANGED" and "targeted" or "its plate went (off screen, or too far)"
		C_Timer.After(DELAY, function() Read(mine, why) end)
	end)
end
