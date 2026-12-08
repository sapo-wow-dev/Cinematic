-- /cine debug welcomewin: WoW Forever's welcome window (Profiles/Welcome.lua,
-- the revamp: Tools/tests/welcome-window.md). Hands off: the test clicks the
-- window's own buttons, with the mouse's gamepad UI off (Dev/WelcomePadTest.lua
-- is the controller's run). Steps:
--   1 page1     the window opened: three cards as tall as each other, no
--               card switches, every row's switch as the settings read, no
--               lines (words in tooltips), nothing over anything, the game
--               settings line over the buttons, each demo button the
--               game's gold eye, the line under the title showing it (a shot)
--   2 page2     Next: the nine Visions in three cards, words in tooltips, a
--               play button on each, then Back (PASS/FAIL, a shot)
--   3 hover     a row's tooltip: its name and words while it's pointed at,
--               gone after (PASS/FAIL, a shot)
--   4 letterbox Auto-hide UI off with the Letterbox on: it ticks Show outside
--               CineMode, the bars come up over the whole UI (a shot); back on
--   5 play      a play button: its demo plays, the Playing notice with Stop,
--               Stop ends it (PASS/FAIL, a shot)
--   5a duel     Duel Vision's pretend duel: its plates on screen, clear of the
--               window, the notice and each other; the Charge, the Polymorph,
--               Won and Lost (a shot each); it ends by itself
--   near        Heal and Damage Vision's demos beside the window, on screen
--               (a shot each)
--   5b demos    each demo shows something, its setting on or off: Layout's
--               outlines, the Letterbox's bars down (in) and up (out, back),
--               the Tint's readout, Auto-hide UI in CineMode (back, faded again)
--   5c fadeall  every eye on both pages (not the cameras') fades the window
--               while its demo plays, Card Vision's too; Stop puts it back
--   5d lengths  the six demos that end by themselves (Shoulder Cam, Damage,
--               Roll, Death, Teleport, Emote) played out: each ends on its
--               own within 1.5 s before its set length (~80 s, hands off)
--   6 vision    a Vision's switch writes the setting on your own profile
--               (never a built-in one), then back
--   groups      Cinematic layout clicked on and off (back as it was): on is
--               Retail group (17 groups, the menus apart, no menus in
--               fights), off is Classic group (the defaults, never an empty
--               list), and the reach the frames' tick builds follows (a shot each)
--   reloadwhy   Cinematic layout clicked off and on (back as it was): what
--               the reload box asks after each, and each frame against the
--               layout; then a scratch copy (bar 1 60 up) saved, switched to
--               and read (does a layout made this session apply without a
--               reload?), switched back and deleted (a shot each)
--   nolayout    the layout Cinematic layout goes to set aside under another
--               name, so the switch makes it fresh through Cinematic's own
--               code: applied without a reload? (a shot); yours named back
--   7 shoulder  the Shoulder Cam waits for its agreement till the window
--               closes (not written at the click), then off again
--   8 close     every Vision off, the X: Visions left out from the next login,
--               no box asked (no reload, no Shoulder Cam box)
-- Your profile, its settings and the Load boxes are put back after; a profile
-- the window made is deleted. The Auto Cams switch isn't clicked (it changes
-- your camera: offline, Tools/offline/welcomeforever.lua); Layout is, in
-- groups, twice, so it ends as it was. Into CinematicDB.welcomeWinTestLog. Dev copy only.
local _, ns = ...

local PARTS = { "visions", "cameras", "atmosphere", "qol" }
-- (Every setting the window writes on the rows this test clicks.)
local SETTINGS = { "enabled", "fadeUI", "handleFrames", "outsideCineTint", "outsideCineLetterbox", "tintPage",
	"letterboxPage", "letterbox", "visualEffects", "cameraModes", "shoulderCam" }

-- A deep copy (the hover groups kept and put back by the groups step).
local function Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = Copy(v) end
	return out
end

local function W() return ns.WelcomeForever end
local function Window() return W() and W().Window() end
local function Row(key) return W() and W().Rows()[key] end

local function Text(fs) return fs and fs.GetText and (fs:GetText() or "") or "" end

-- Every card of a page as tall as the others; each one's height.
local function Heights(page)
	local each, same = {}, true
	for i, card in ipairs(W().Cards(page)) do
		each[i] = math.floor(card:GetHeight() + 0.5)
		if each[i] ~= each[1] then same = false end
	end
	return same, table.concat(each, "/")
end

-- What a control covers in the window, logged; true when nothing.
local function Clear(r, control, label, also)
	local hits = r:Overlaps(control, Window(), also)
	if #hits > 0 then
		r:Log(("  %s covers: %s"):format(label, table.concat(hits, "; ")))
		-- (Overlaps names an unnamed button "Button": run qd7ec. Which row's
		-- part it is, and both places, so the log says what to move.)
		local function Box(f)
			local s = f:GetEffectiveScale()
			return (f:GetLeft() or 0) * s, (f:GetRight() or 0) * s, (f:GetTop() or 0) * s, (f:GetBottom() or 0) * s
		end
		local function Mine(f)
			while f do
				if f == control then return true end
				f = f:GetParent()
			end
		end
		local l1, r1, t1, b1 = Box(control)
		r:Log(("    %s at %.0f..%.0f x %.0f..%.0f"):format(label, l1, r1, b1, t1))
		for key, row in pairs(W().Rows()) do
			for _, part in ipairs({ row.play or false, row.control or false, unpack(row.control and row.control.buttons or {}) }) do
				if part and part:IsVisible() and not Mine(part) then
					local l2, r2, t2, b2 = Box(part)
					if l2 < r1 and r2 > l1 and b2 < t1 and t2 > b1 then
						r:Log(("    over %s's %s at %.0f..%.0f x %.0f..%.0f"):format(key,
							part == row.play and "play button" or "control", l2, r2, b2, t2))
					end
				end
			end
		end
		for i, card in ipairs(W().Cards(W().Page())) do
			local sw = card.switch
			if sw and sw:IsVisible() then
				local l2, r2, t2, b2 = Box(sw)
				if l2 < r1 and r2 > l1 and b2 < t1 and t2 > b1 then r:Log(("    over card %d's switch"):format(i)) end
			end
		end
	end
	return #hits == 0
end

local function Click(r, button, what)
	if not (button and button:IsVisible()) then
		r:Fail("no " .. what .. " to click")
		return false
	end
	button:Click()
	r:Log("clicked " .. what)
	return true
end

-- How many of the frames Cinematic looks after are faded right out (alpha
-- 0), and how many it looks after. (Run qddff: in CineMode some stay up by
-- their rows, the minimap..., so "all faded" never came and the fade demo's
-- back-and-faded-again went unchecked.)
local function Faded()
	local n, all = 0, 0
	for _, entry in ipairs(ns.managed or {}) do
		all = all + 1
		if (entry.alpha or 1) <= 0 then n = n + 1 end
	end
	return n, all
end
-- What the letterbox bars cover now, top + bottom, in UIParent's units (as
-- drawn: Letterbox.lua's ns.letterboxCover). Run qddff: ns.LetterboxUp says
-- wanted, the shots couldn't tell thin bars from none.
local function Cover()
	local c = ns.letterboxCover or {}
	return (c.top or 0) + (c.bottom or 0)
end

-- Up to `seconds` for fn to come true (hands off).
local function Within(r, seconds, fn)
	local waited = 0
	while not fn() and waited < seconds do
		r:Sleep(0.25)
		waited = waited + 0.25
	end
	return fn(), waited
end

-- (The reloadwhy and nolayout steps' Edit Mode reads.)
local function Active()
	local info = C_EditMode.GetLayouts()
	return info, ns.ActiveLayoutName()
end
-- A layout by its SetActiveLayout number (a preset's too).
local function Presets()
	local manager = _G.EditModePresetLayoutManager
	return manager and manager:GetCopyOfPresetLayouts() or {}
end
local function At(info, index)
	local presets = Presets()
	if not index then return nil end
	if index <= #presets then return presets[index] end
	return info.layouts[index - #presets]
end
-- Each system of a layout: what Edit Mode applied to its frame
-- (frame.systemInfo) and where the frame is, against the save.
local function Name(f) return type(f) == "table" and f.GetName and f:GetName() or tostring(f) end
local function Same(a, point, rel, relPoint, x, y)
	return a and a.point == point and a.relativeTo == rel and a.relativePoint == relPoint
		and math.abs((a.offsetX or 0) - (x or 0)) < 1 and math.abs((a.offsetY or 0) - (y or 0)) < 1
end
local function Compare(r, label, layout)
	local manager = _G.EditModeManagerFrame
	if not (manager and manager.GetRegisteredSystemFrame and layout) then
		r:Log(label .. ": can't read (no manager or layout)")
		return
	end
	local total, applied, placed, missing, off = 0, 0, 0, 0, {}
	for _, s in ipairs(layout.systems or {}) do
		local frame = manager:GetRegisteredSystemFrame(s.system, s.systemIndex)
		local a = s.anchorInfo
		if not frame then
			missing = missing + 1
		elseif a then
			total = total + 1
			local sys = frame.systemInfo and frame.systemInfo.anchorInfo
			local gotSys = sys and Same(a, sys.point, sys.relativeTo, sys.relativePoint, sys.offsetX, sys.offsetY)
			if gotSys then applied = applied + 1 end
			local ok, point, rel, relPoint, x, y = pcall(frame.GetPoint, frame, 1)
			local gotPlace = ok and Same(a, point, Name(rel), relPoint, x, y)
			if gotPlace then placed = placed + 1 end
			if (not gotSys or not gotPlace) and #off < 6 then
				off[#off + 1] = ("%s(%s/%s) saved %s %s %s %.0f %.0f, applied %s, at %s"):format(Name(frame),
					tostring(s.system), tostring(s.systemIndex), tostring(a.point), tostring(a.relativeTo),
					tostring(a.relativePoint), a.offsetX or 0, a.offsetY or 0, tostring(gotSys),
					ok and ("%s %s %s %.0f %.0f"):format(tostring(point), Name(rel), tostring(relPoint), x or 0, y or 0)
						or "unreadable")
			end
		end
	end
	local cached = manager.GetActiveLayoutInfo and manager:GetActiveLayoutInfo()
	r:Log(("%s: %d systems, Edit Mode applied %d, frames placed %d, no frame %d; manager's cached layout %s"):format(
		label, total, applied, placed, missing, tostring(cached and cached.layoutName)))
	for _, line in ipairs(off) do r:Log("  differs: " .. line) end
	return total, applied, placed
end
-- After a layout switch: settled, on which, and what the reload box asks.
local function Settle(r, label)
	-- (Offline nothing fades: no wait, the stand-in's 90 s are the lengths step's.)
	local settled, waited = Within(r, ns.noRealLayout and 0 or 5, function() return not ns.layoutFadeUntil end)
	r:Sleep(ns.noRealLayout and 0.1 or 0.5)
	local _, name = Active()
	r:Log(("%s: settled %s after %.2f s, on %s, made this session %s, box %s, reasons: %s"):format(label,
		tostring(settled), waited, tostring(name), tostring(ns.LayoutMadeNow and ns.LayoutMadeNow(name or "")),
		tostring(ns.PopupVisible and ns.PopupVisible(ns.MODULES_RELOAD_POPUP)), tostring(ns.ReloadReasons())))
	return name
end
-- The saved layouts renamed (from -> to) and the active one kept by name,
-- in one save. Returns whether any was renamed.
-- Nothing done without a layout named from (so drop never deletes your copy
-- once it's back under its name).
local function Rename(from, to, drop)
	local info, kept, active = C_EditMode.GetLayouts(), {}, ns.ActiveLayoutName()
	local there = false
	for _, l in ipairs(info.layouts) do if l.layoutName == from then there = true end end
	if not there then return false end
	local renamed = false
	for _, l in ipairs(info.layouts) do
		if drop and l.layoutName == drop then
			-- (left out: deleted)
		else
			if from and l.layoutName == from then l.layoutName, renamed = to, true end
			kept[#kept + 1] = l
		end
	end
	info.layouts = kept
	if active == from then active = to end
	local presets = Presets()
	for i, p in ipairs(presets) do if p.layoutName == active then info.activeLayout = i end end
	for i, l in ipairs(kept) do if l.layoutName == active then info.activeLayout = #presets + i end end
	if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
	C_EditMode.SaveLayouts(info)
	return renamed
end
local KEPT_SUFFIX = " (test kept)"

ns.TestKit.Define({
	name = "welcomewin",
	key = "welcomeWinTest",
	title = "Welcome window (WoW Forever, retail)",
	about = "WoW Forever's welcome window: both pages, the text box, the letterbox over a full UI, a demo, " ..
		"closing with the Visions off; hands off",
	needs = "WoW Forever, out of a fight",
	gamepad = false,
	settings = SETTINGS,
	files = { "Profiles/Welcome.lua", "Profiles/ShowMe.lua", "Profiles/Profiles.lua" },
	context = function()
		local each = {}
		for _, part in ipairs(PARTS) do
			each[#each + 1] = ("%s loaded %s wanted %s"):format(part, tostring(ns.ModuleLoaded(part)),
				tostring(ns.ModuleWanted(part)))
		end
		return ("profile %s, chosen %s, editModeLayout %s, shoulder agreed %s; %s"):format(
			tostring(ns.ActiveProfile and ns.ActiveProfile()), tostring(ns.ProfileChosen and ns.ProfileChosen()),
			tostring(ns.db.editModeLayout), tostring(ns.db.shoulderCamNoticed), table.concat(each, "; "))
	end,
	setup = function(r)
		r:Keep("profile", ns.ActiveProfile())
		local names = {}
		for name in pairs(ns.db.profiles or {}) do names[#names + 1] = name end
		r:Keep("profiles", names)
		for _, part in ipairs(PARTS) do r:Keep("wanted:" .. part, ns.ModuleWanted(part)) end
		r:Keep("shoulderNoticed", ns.db.shoulderCamNoticed or false)
		-- (Each setting's undo saved now, before the window's first write.)
		for _, key in ipairs(SETTINGS) do r:Set(key, ns.db[key]) end
		for _, v in ipairs(ns.WelcomeForever and ns.WelcomeForever.Visions or {}) do r:Set(v.setting, ns.db[v.setting]) end
		-- (Auto-hide UI on again sets Full: every part Fade only turns off back
		-- to its default, 2026-12-07. Each put back as it was.)
		local module = ns.GetModule and ns.GetModule("advanced-pages-off")
		if module and module.apply then
			module.apply(function(key, value) if type(value) ~= "table" then r:Set(key, ns.db[key]) end end, ns.CLIENT)
		end
	end,
	putBack = function(extra)
		local said = {}
		if ns.StopShowMe then pcall(ns.StopShowMe) end
		local w = Window()
		if w and w:IsShown() then w:Hide() end
		for _, which in ipairs({ "CINEMATIC_WELCOME_SHOULDER", ns.MODULES_RELOAD_POPUP }) do
			if which and StaticPopup_Hide then StaticPopup_Hide(which) end
		end
		if InCombatLockdown() then return "in a fight: your profile and Load boxes are put back at the next run" end
		local was = extra.profile
		if type(was) == "string" and ns.ActiveProfile() ~= was and ns.ProfileExists(was) then
			ns.SetProfile(was)
			said[#said + 1] = "profile " .. was
		elseif ns.ActiveProfile() == was then
			ns.SaveProfile() -- (the settings put back, kept in it)
		end
		local before = {}
		for _, name in ipairs(type(extra.profiles) == "table" and extra.profiles or {}) do before[name] = true end
		for name in pairs(ns.db.profiles or {}) do
			if not before[name] and name ~= ns.ActiveProfile() and ns.DeleteProfile(name) then
				said[#said + 1] = "deleted " .. name
			end
		end
		for _, part in ipairs(PARTS) do
			local want = extra["wanted:" .. part]
			if type(want) == "boolean" and ns.ModuleWanted(part) ~= want then
				ns.SetModuleWanted(part, want)
				said[#said + 1] = ("%s %s"):format(part, want and "wanted" or "left out")
			end
		end
		if extra.shoulderNoticed ~= nil then ns.db.shoulderCamNoticed = extra.shoulderNoticed or nil end
		-- (The groups step's: your hover groups and the menus' fight rows. An
		-- empty list, the bug it checks, goes back as the defaults.)
		if extra.hoverGroupsWas ~= nil then
			local was = extra.hoverGroupsWas
			ns.db.hoverGroups = type(was) == "table" and next(was) ~= nil and Copy(was) or nil
			said[#said + 1] = type(was) == "table" and next(was) == nil and "hover groups: the defaults (you had none)"
				or "hover groups"
		end
		if type(extra.menuRowsWas) == "table" then
			for list, rows in pairs({ combat = "combatShow", enemy = "enemyShow" }) do
				local was = extra.menuRowsWas[list]
				if type(was) == "table" and type(ns.db[rows]) == "table" then
					for _, key in ipairs({ "micro", "bags", "xp", "rep" }) do ns.db[rows][key] = was[key] end
				end
			end
		end
		-- (The nolayout step's, if a stop left it: the made one deleted, yours
		-- named back.)
		if type(extra.noLayout) == "table" and extra.noLayout.name and C_EditMode and C_EditMode.GetLayouts then
			local name = extra.noLayout.name
			if Rename(name .. KEPT_SUFFIX, name, name) then
				ns.chardb.layoutPending = nil
				said[#said + 1] = "your " .. name .. " layout named back"
			end
		end
		-- (The reloadwhy step's scratch layout, if a stop left it: deleted, back
		-- on the layout it was copied from.)
		if type(extra.probeLayout) == "table" and C_EditMode and C_EditMode.GetLayouts then
			local info, kept = C_EditMode.GetLayouts(), {}
			for _, l in ipairs(info.layouts) do
				if l.layoutName ~= "Cinematic probe" then kept[#kept + 1] = l end
			end
			if #kept < #info.layouts then
				info.layouts = kept
				info.activeLayout = extra.probeLayout.from or info.activeLayout
				if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
				C_EditMode.SaveLayouts(info)
				C_EditMode.SetActiveLayout(info.activeLayout)
				said[#said + 1] = "the scratch layout deleted"
			end
		end
		if (extra.hoverGroupsWas ~= nil or extra.menuRowsWas ~= nil) and ns.ActiveProfile() == was then
			ns.SaveProfile()
		end
		if ns.SettingsChanged then ns.SettingsChanged() end
		return #said > 0 and table.concat(said, ", ") or "profile and Load boxes as they were"
	end,
	steps = {
		{ key = "page1", title = "page 1: three cards", handsOff = true, run = function(r)
			r:Require(W() ~= nil, "the new welcome window (Forever, retail; Classic Era's demo)")
			r:Require(not InCombatLockdown(), "out of a fight")
			-- (Forever's and retail's default since 2026-12-08: /cine welcome opens it, the
			-- old one never built. Classic Era keeps the old one till its own
			-- release: /cine welcome demo opens this one there, the old closing.)
			if W().Default then
				ns.HandleSlash("welcome")
				r:Sleep(0.5)
				local w = Window()
				r:Verdict(w and w:IsShown() and rawget(_G, "CinematicWelcome") == nil,
					"/cine welcome: the new one, every player's here; the old one never built")
			else
				ns.HandleSlash("welcome")
				r:Sleep(0.5)
				local old = _G.CinematicWelcome
				r:Verdict(old and old:IsShown() and not (Window() and Window():IsShown()),
					"/cine welcome: Classic Era's old window, still its players'")
				ns.HandleSlash("welcome demo")
				r:Sleep(0.5)
				local w = Window()
				r:Verdict(w and w:IsShown() and not (old and old:IsShown()), "/cine welcome demo: the new one, the old one closed")
			end
			local w = Window()
			r:Require(w and w:IsShown(), "the window opened")
			r:Verdict(W().Page() == 1, "on page 1")
			local same, heights = Heights(1)
			r:Verdict(same, "the three cards as tall as each other (" .. heights .. ")")
			-- (Rounded corners since 2026-12-08, the user: the square boxes
			-- looked cheap; then "one size rounder". The window and each card:
			-- the Round panel art shown, its corners 8 px, no square backdrop
			-- under it.)
			local function Rounded(f)
				local s = f and f.themeSlice
				local corner = s and s.fill[1]:GetWidth() or 0
				-- (Offline, no real layout: every width 100; the size checked in game.)
				local shown = s and s.shape == "round" and (ns.noRealLayout or math.abs(corner - 8) < 0.1)
					and s.fill[1]:IsShown() and s.edge[1]:IsShown()
				local square = f and f.GetBackdrop and f:GetBackdrop() ~= nil
				return shown and not square, ("%s, corner %.1f, %s"):format(s and tostring(s.shape) or "no slice",
					corner, square and "square backdrop too" or "no backdrop")
			end
			local ok, how = Rounded(w)
			r:Verdict(ok, "the window's corners rounded (" .. how .. ")")
			for i, card in ipairs(W().Cards(1)) do
				ok, how = Rounded(card)
				r:Verdict(ok, ("card %d's corners rounded (%s)"):format(i, how))
			end
			-- (Next too, the user 2026-12-08, still its gold.)
			local nextButton = W().Buttons()
			ok, how = Rounded(nextButton)
			local fr, fg, fb = 0, 0, 0
			if nextButton and nextButton.themeSlice then fr, fg, fb = nextButton.themeSlice.fill[5]:GetVertexColor() end
			r:Verdict(ok and math.abs(fr - 0.5) < 0.01 and math.abs(fg - 0.38) < 0.01 and math.abs(fb - 0.05) < 0.01,
				("Next's corners rounded, gold (%s; %.2f %.2f %.2f)"):format(how, fr, fg, fb))
			local S = W().State()
			-- (No card switches since 2026-12-07: a part's rows decide it; a part
			-- with every row off has its card's title dimmed.)
			for i, card in ipairs(W().Cards(1)) do
				r:Verdict(card.switch == nil, ("card %d: no switch"):format(i))
				local off = card.part and not S[card.part] or false
				-- (No note under the title, 2026-12-07: it pushed the rows down. A
				-- part off has its title dimmed only.)
				r:Verdict(card.note == nil and card.off == off, ("card %d: no note, title %s"):format(i,
					off and "dimmed" or "lit"))
				if not ns.noRealLayout and card.rows[1] then
					local gap = card.title:GetBottom() - card.rows[1]:GetTop()
					r:Verdict(gap >= 0 and gap < 16, ("card %d's first row right under its title (%.1f px)"):format(i, gap))
				end
			end
			for _, pair in ipairs({ { "fade", S.iface }, { "layout", S.layout == "cine" }, { "shoulder", S.shoulder },
				{ "auto", S.auto }, { "tint", S.tint }, { "letterbox", S.letterbox } }) do
				local row = Row(pair[1])
				if row then
					r:Verdict(row.control.on == (pair[2] and true or false), ("%s's switch reads %s"):format(pair[1],
						tostring(pair[2] and true or false)))
				end
			end
			local layout = Row("layout") ~= nil
			r:Log("Layout row there: " .. tostring(layout) .. " (Edit Mode layouts on this client)")
			for _, key in ipairs({ "fade", "shoulder", "auto", "tint", "letterbox" }) do
				local row = Row(key)
				if not row then
					r:Fail("no " .. key .. " row")
				else
					r:Verdict(row.play ~= nil, key .. " has its play button")
					-- (With its name and play button, its own: Overlaps takes the box
					-- round the control and those. Run qa949's "button Button" over
					-- Auto-hide UI's choices was the row's own.)
					r:Verdict(Clear(r, row.control, key .. "'s control", { row.name, row.line, row.play }),
						key .. "'s control clear")
				end
			end
			r:Verdict(Row("shoulder").control.usable, "Shoulder Cam usable with the gamepad UI off")
			-- (The addon's one switch look, 2026-12-07: green on, ns.MakeSwitchLook's
			-- track, edge and round knob, not the window's old gold pill.)
			for _, key in ipairs({ "fade", "layout", "shoulder", "auto", "tint", "letterbox" }) do
				local row = Row(key)
				if row then
					local c = row.control
					r:Verdict(c.track ~= nil and c.edge ~= nil and c.knob ~= nil, key .. ": a switch, the addon's look")
					-- (A pill since 2026-12-08, the user: the square switch looked
					-- flat. Then "too pixelated", made of half discs and a bar: now
					-- its edge and its track each one whole pill, over the switch.)
					local tw, cw = c.track:GetWidth(), c:GetWidth()
					r:Verdict(c.edge.cineArt == "Pill" and c.track.cineArt == "Track" and c.knob.cineArt == "Knob"
						and c.track:IsShown() and (ns.noRealLayout or math.abs(tw - cw) < 0.1),
						("%s: a pill, each layer one smooth piece (%s/%s/%s, %.1f of %.1f wide)"):format(key,
						tostring(c.edge.cineArt), tostring(c.track.cineArt), tostring(c.knob.cineArt), tw, cw))
					-- (Soft edges, 2026-12-08: the knob's art keeps 1.5 of its 32
					-- pixels clear, so its texture is 32/29 the disc and that much
					-- further out; the disc itself h - 4 across, 2 in, as before.)
					local disc = c:GetHeight() - 4
					local ks = c.knob:GetWidth()
					-- (In game only: the offline stand-in draws every frame 100 wide.)
					r:Verdict(ns.noRealLayout or math.abs(ks - disc * 32 / 29) < 0.05 and c.knobAt
						and math.abs(c.knobAt - (2 - (ks - disc) / 2)) < 0.05,
						("%s: the soft knob %.2f wide for a %.1f disc, %.2f in"):format(key, ks, disc, c.knobAt or -1))
					-- (Its clicks over the row's whole hover band, 2026-12-08, the user:
					-- the pill alone was a small spot. Its hit box top and bottom = the
					-- band's, so a click above or below the pill flips it.)
					if not ns.noRealLayout then
						local _, _, it, ib = c:GetHitRectInsets()
						local dt = (c:GetTop() - it) - row.lit:GetTop()
						local db = (c:GetBottom() + ib) - row.lit:GetBottom()
						r:Verdict(math.abs(dt) < 0.5 and math.abs(db) < 0.5,
							("%s: the switch clicks over its row's band (top %.1f, bottom %.1f off)"):format(key, dt, db))
					end
					-- ("Less is more", 2026-12-07: no line under a row, its words its tooltip.)
					r:Verdict(not row.line:IsShown(), key .. ": no line under it")
					local name, words = row.Tip()
					r:Verdict(name ~= nil and (words or "") ~= "", key .. "'s tooltip has its words")
				end
			end
			local layoutRow = Row("layout")
			if ns.noRealLayout then
				r:Log("where the names sit: in game only (the stand-in places every frame alike)")
			elseif layoutRow then
				-- (Its play button since 2026-12-07, its outlines demo: lined up with
				-- Auto-hide UI's name above.)
				local dx = layoutRow.name:GetLeft() - Row("fade").name:GetLeft()
				r:Verdict(layoutRow.play ~= nil and math.abs(dx) < 1,
					("Layout has its play button, its name lined up with Auto-hide UI's (%.1f)"):format(dx))
			end
			if not ns.noRealLayout then
				local fadeRow = Row("fade")
				local fx = fadeRow.name:GetLeft() - fadeRow:GetLeft()
				-- (The eye since 2026-12-08: 20 wide, the name 7 after it.)
				r:Verdict(math.abs(fx - 27) < 1, ("Auto-hide UI's name after its eye button (%.1f)"):format(fx))
			end
			-- (The eye, 2026-12-08: the bare grey triangle didn't read as a demo
			-- button; the objective tracker's grey eye read as a dot and gold boxes
			-- were too much. The game's green group finder eye, the user's pick,
			-- with its flipbooks: a look round when pointed at, searching while
			-- its demo plays.)
			local info = C_Texture and C_Texture.GetAtlasInfo
			for _, atlas in ipairs({ W().Eye, W().EyeHover, W().EyeLoop }) do
				r:Verdict(info and info(atlas) ~= nil, "the game has the atlas " .. atlas)
			end
			for _, key in ipairs({ "fade", "layout", "shoulder", "auto", "tint", "letterbox" }) do
				local b = Row(key) and Row(key).play
				if b then
					r:Verdict(b.eye and b.icon:GetAtlas() == W().Eye and b.icon:IsVisible() and not b.icon:IsDesaturated()
						and b.icon:GetAlpha() > 0.95, key .. ": its button shows the green eye, full color")
					r:Verdict(b.hoverAnim ~= nil and b.loopAnim ~= nil and not b.loopAnim:IsPlaying(),
						key .. ": its flipbooks made, none playing")
					if not ns.noRealLayout then
						r:Verdict(math.abs(b:GetWidth() - 20) < 1 and math.abs(b:GetHeight() - 20) < 1,
							("%s: the eye 20x20 (%.0fx%.0f)"):format(key, b:GetWidth(), b:GetHeight()))
					end
				end
			end
			local sub = Text(W().Sub())
			r:Verdict(sub == ns.L["Bring Azeroth to life"], "the line under the title is the tagline: " .. sub)
			-- (The bigger "Cinematic" title, the user 2026-12-08: its tagline still
			-- above the cards. Offline has no real layout.)
			if not ns.noRealLayout then
				local title = W().Title()
				local tagline, page = W().Sub(), W().Cards(1)[1]
				r:Verdict(title:GetText() == "Cinematic" and tagline:GetBottom() and page and page:GetTop()
					and tagline:GetBottom() > page:GetTop() + 2,
					("the title Cinematic, its tagline above the cards (%.0f px)"):format(
						(tagline:GetBottom() or 0) - (page and page:GetTop() or 0)))
			end
			-- (Pointed at: it looks round once; then the still eye again. No
			-- tooltip of its own since 2026-12-08, the user: "players should
			-- understand that"; its row's tooltip, the feature's.)
			-- (Since 2026-12-08 the look round starts from anywhere on the row, the
			-- user: "make it happen when you mouseover the row"; once per coming on.)
			local eye = Row("tint") and Row("tint").play
			if eye then
				local tintRow = Row("tint")
				tintRow.lit:Hide()
				tintRow:GetScript("OnEnter")(tintRow)
				local h = eye.hoverAnim
				r:Verdict(h and h:IsPlaying() and h.tex:IsShown() and not eye.icon:IsShown(),
					"pointing at Tint's row (not its eye): the eye looks round (its mouseover flipbook playing)")
				eye:GetScript("OnEnter")(eye)
				r:Verdict(GameTooltip:IsShown() and GameTooltip:IsOwned(tintRow) and not GameTooltip:IsOwned(eye),
					"then at Tint's eye: Tint's row tooltip, none of the eye's own")
				if not ns.noRealLayout and _G.GameTooltipTextLeft1 then
					local tipName = Text(_G.GameTooltipTextLeft1)
					r:Verdict(tipName == Text(tintRow.name), "... its name, Tint's: " .. tipName)
				end
				r:Shot("welcome eye pointed at", { behind = w })
				eye:GetScript("OnLeave")(eye)
				tintRow:GetScript("OnLeave")(tintRow)
				-- (The row keeps its tooltip while the real cursor is on it,
				-- Welcome.lua's RowTipGone. Only the window's own tooltip counts:
				-- q0d52 failed on the game's unit tooltip for a player under the
				-- real cursor in a crowd (its shot), likely q320c's cause too.)
				if Row("tint"):IsMouseOver() then
					r:Log("left: the cursor is on Tint's row, its tooltip stays by design; not checked")
				else
					local owner = GameTooltip:IsShown() and GameTooltip:GetOwner()
					local ours = owner and (owner == tintRow or owner == eye or owner == w
						or (owner.GetParent and owner:GetParent() and owner:GetParent():GetParent() == w))
					if owner and not ours then
						r:Log("left: the game's tooltip is up, not ours (its owner " ..
							tostring(owner.GetName and owner:GetName() or owner) .. ", line 1 " ..
							tostring(_G.GameTooltipTextLeft1 and Text(_G.GameTooltipTextLeft1)) .. ")")
					end
					r:Verdict(not GameTooltip:IsOwned(tintRow) and not GameTooltip:IsOwned(eye) and not ours,
						"left: no tooltip of the window's")
				end
				local done = Within(r, 1.5, function() return not (h and h:IsPlaying()) and eye.icon:IsShown() end)
				r:Verdict(done and not (h and h.tex:IsShown()), "... the still eye again once its look round ends")
			end
			local _, tip = Row("shoulder").Tip()
			r:Verdict((tip:find("agree", 1, true) ~= nil) == not ns.db.shoulderCamNoticed,
				"the Shoulder Cam's words ask to agree only till it's agreed to (agreed " ..
				tostring(ns.db.shoulderCamNoticed) .. ")")
			-- (No line over the buttons since 2026-12-08: the cards sit just over Next.)
			if not ns.noRealLayout then
				local gap = W().Cards(1)[1]:GetBottom() - W().Buttons():GetTop()
				r:Verdict(gap >= 8 and gap <= 24, ("the cards clear of Next, no empty band (%.1f px)"):format(gap))
			end
			-- (No Turn off button since 2026-12-08: the AddOns list does that.)
			local primary, back, off = W().Buttons()
			r:Verdict(primary:IsVisible() and not back:IsVisible() and off == nil, "Next only: no Back, no Turn off")
			r:Shot("welcome page 1", { behind = w })
		end },
		{ key = "page2", title = "page 2: the Visions", handsOff = true, proven = "qd7ec: nine rows, lines, play buttons, all clear, cards 162 tall", run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then return r:Skip("no window (step 1)") end
			local primary, back = W().Buttons()
			Click(r, primary, "Next")
			r:Sleep(0.3)
			r:Verdict(W().Page() == 2, "on page 2")
			local same, heights = Heights(2)
			r:Verdict(same, "the three cards as tall as each other (" .. heights .. ")")
			local visions = ns.ModuleLoaded("visions")
			local n = 0
			for _, v in ipairs(W().Visions) do
				local row = Row(v.key)
				if row then
					n = n + 1
					r:Verdict(not row.line:IsShown() and (select(2, row.Tip()) or "") ~= "",
						v.key .. ": no line, its words in its tooltip")
					if not v.demo then
						r:Verdict(row.play == nil, v.key .. ": no play button (no demo)")
					elseif visions then
						r:Verdict(row.play ~= nil and row.play.eye, v.key .. " has its eye button")
					end
					r:Verdict(Clear(r, row.control, v.key .. "'s switch", { row.name, row.line }), v.key .. "'s switch clear")
				elseif not (v.needsRoll and not ns.hasRollWindow) then
					r:Fail("no " .. v.key .. " row")
				end
			end
			r:Log(("%d Vision rows (Roll window on this client %s, Visions loaded %s)"):format(n,
				tostring(ns.hasRollWindow), tostring(visions)))
			r:Verdict(back:IsVisible(), "Back shown")
			r:Shot("welcome page 2", { behind = w })
			Click(r, back, "Back")
			r:Sleep(0.3)
			r:Verdict(W().Page() == 1, "back on page 1")
		end },
		{ key = "hover", title = "a row's tooltip", handsOff = true, run = function(r)
			-- (Its words in the game's tooltip since 2026-12-07: the text box went.)
			local row = Row("letterbox")
			if not row then return r:Skip("no window (step 1)") end
			row:GetScript("OnEnter")(row)
			r:Verdict(GameTooltip:IsShown() and GameTooltip:IsOwned(row), "pointed at: a tooltip, the Letterbox's")
			-- (Its lines: the game's own tooltip only; the stand-in's don't hold them.)
			if not ns.noRealLayout and _G.GameTooltipTextLeft1 then
				local first, words = Text(_G.GameTooltipTextLeft1), Text(_G.GameTooltipTextLeft2)
				r:Verdict(first == Text(row.name), "its name first (" .. first .. ")")
				-- (No "both off" line, the user 2026-12-08: players don't care.)
				r:Verdict(words:find("Both off", 1, true) == nil,
					"its words have no \"Both off\" line")
			else
				r:Log("tooltip lines: in game only")
			end
			-- (Hovered, the settings list's hover band, the user 2026-12-08: "the
			-- same way we do with our nav panel". Its atlas, the row's width plus
			-- 8 a side, clear of the rows above and below it.)
			local lit = row.lit
			r:Verdict(lit and lit:IsShown() and lit:GetAtlas() == "Options_List_Hover",
				"pointed at: lit with the nav's band (" .. tostring(lit and lit:GetAtlas()) .. ")")
			r:Verdict(C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Options_List_Hover") ~= nil,
				"the game has the atlas Options_List_Hover")
			if lit and not ns.noRealLayout then
				r:Verdict(math.abs(lit:GetWidth() - (row:GetWidth() + 16)) < 1,
					("the band 8 past the row each side (%.0f, row %.0f)"):format(lit:GetWidth(), row:GetWidth()))
				for _, other in pairs(W().Rows()) do
					if other ~= row and other:IsVisible() and other:GetLeft() == row:GetLeft() then
						local clear = lit:GetBottom() >= other:GetTop() or lit:GetTop() <= other:GetBottom()
						if not clear then r:Fail("the band over the " .. other.def.key .. " row") end
					end
				end
			end
			-- (Onto its switch: still lit, the mouse still on the row; left from
			-- there: off. The real mouse decides IsMouseOver, logged.)
			r:Log("real mouse over the row: " .. tostring(row:IsMouseOver()))
			row.control:GetScript("OnEnter")(row.control)
			r:Verdict(lit and lit:IsShown(), "onto its switch: still lit")
			r:Verdict(GameTooltip:IsShown() and GameTooltip:IsOwned(row),
				"onto its switch: still the Letterbox's tooltip, held by the row")
			r:Shot("the Letterbox's tooltip and hover band", { behind = Window() })
			row.control:GetScript("OnLeave")(row.control)
			row:GetScript("OnLeave")(row)
			r:Verdict(not GameTooltip:IsShown(), "left: the tooltip gone")
			r:Verdict(not (lit and lit:IsShown()) or row:IsMouseOver(), "left: the band gone")
			-- (Every other row: dark, none left lit.)
			local stray = {}
			for key, other in pairs(W().Rows()) do
				if other.lit and other.lit:IsShown() and not other:IsMouseOver() then stray[#stray + 1] = key end
			end
			r:Verdict(#stray == 0, "no other row lit (" .. table.concat(stray, ",") .. ")")
		end },
		{ key = "letterbox", title = "Letterbox over a full UI", handsOff = true,
			proven = "q8415: ticked, bars up, the UI back over them, the layout back", run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then return r:Skip("no window (step 1)") end
			r:Require(ns.ModuleLoaded("atmosphere"), "Atmosphere loaded")
			local S = W().State()
			-- (Auto-hide UI off leaves the Edit Mode layout alone since 2026-12-07:
			-- Cinematic layout is its own switch. Checked below. Run qd7ec skipped
			-- this step on a Cinematic layout, and the letterbox went unchecked.)
			local layoutWas = ns.ActiveLayoutName and ns.ActiveLayoutName()
			r:Log("Edit Mode layout before: " .. tostring(layoutWas) .. ", window's layout " .. tostring(S.layout))
			-- (Letterbox on brings Atmosphere on with it: no card switch since 2026-12-07.)
			if not S.letterbox then Click(r, Row("letterbox").control, "Letterbox on") end
			r:Verdict(ns.db.visualEffects ~= false, "Atmosphere on with the Letterbox")
			local wasIface = S.iface
			if wasIface then Click(r, Row("fade").control, "Auto-hide UI off") end
			r:Verdict(ns.db.fadeUI == false, "Auto-hide UI off (fadeUI false)")
			r:Verdict(ns.db.outsideCineLetterbox == true, "Show outside CineMode ticked for the Letterbox")
			if S.tint then r:Verdict(ns.db.outsideCineTint == true, "and for the Tint") end
			local up, took = Within(r, 4, function() return ns.LetterboxUp() end)
			r:Verdict(up, ("the letterbox bars up over the full UI (%.2f s)"):format(took))
			-- (A layout switch fades the whole UI out while its frames move, up
			-- to 2.5 s: run qa949's shot caught it faded, the bars over nothing.
			-- The shot after it, with the UI back.)
			local settled, waited = Within(r, 5, function() return not ns.layoutFadeUntil end)
			r:Log(("layout switch settled %s after %.2f s; Edit Mode layout now %s"):format(tostring(settled), waited,
				tostring(ns.ActiveLayoutName and ns.ActiveLayoutName())))
			r:Sleep(1.5)
			r:Verdict(ns.LetterboxUp(), "the bars still up with the UI back")
			w:SetAlpha(0.35)
			r:Shot("letterbox over the full UI, the window faint")
			w:SetAlpha(1)
			r:Verdict((ns.ActiveLayoutName and ns.ActiveLayoutName()) == layoutWas,
				("Auto-hide UI off: the Edit Mode layout left as it was (%s)"):format(
					tostring(ns.ActiveLayoutName and ns.ActiveLayoutName())))
			if wasIface then
				Click(r, Row("fade").control, "Auto-hide UI on")
				r:Verdict(ns.db.fadeUI ~= false and ns.db.handleTooltips == ns.DEFAULTS.handleTooltips,
				"Auto-hide UI on again, Full (Tooltips as the defaults have it)")
			end
		end },
		{ key = "play", title = "a play button plays its demo", handsOff = true, proven = "qd7ec: Tint played, the notice named it, Stop ended it", run = function(r)
			local row = Row("tint")
			if not (row and row.play) then return r:Skip("no Tint play button") end
			local why = ns.ShowMeBlocked and ns.ShowMeBlocked("tint", true)
			if why then return r:Skip("the Tint demo can't play now: " .. tostring(why)) end
			Click(r, row.play, "Tint's play button")
			local on = Within(r, 2, function() return ns.ShowMeRunning("tint") end)
			r:Verdict(on, "the Tint demo playing")
			-- (Its eye searching while it plays, 2026-12-08: the game's loop.)
			local loop = row.play.loopAnim
			r:Verdict(loop and loop:IsPlaying() and loop.tex:IsShown() and not row.play.icon:IsShown(),
				"Tint's eye searching while its demo plays")
			local notice = W().Notice()
			r:Verdict(notice and notice:IsShown() and Text(notice.title):find(Text(row.name), 1, true) ~= nil,
				"the Playing notice names it")
			-- (The notice in the window's top right, the user 2026-12-08: inside
			-- the window, beside the title and the X, not over them; whole while
			-- the window is faded; its time-left line emptying.)
			local w = Window()
			if notice and w and not ns.noRealLayout then
				local function Box(f)
					local s = f:GetEffectiveScale()
					return f:GetLeft() * s, f:GetRight() * s, f:GetTop() * s, f:GetBottom() * s
				end
				local nl, nr, nt, nb = Box(notice)
				local wl, wr, wt, wb = Box(w)
				r:Log(("notice %.0f..%.0f x %.0f..%.0f, window %.0f..%.0f x %.0f..%.0f"):format(nl, nr, nb, nt,
					wl, wr, wb, wt))
				r:Verdict(nl >= wl and nr <= wr and nt <= wt and nb >= wb, "the notice inside the window")
				r:Verdict(wr - nr < 60 and wt - nt < 30, "the notice in the window's top right")
				local title, x = W().Title()
				local tl = Box(title)
				local textRight = tl + title:GetStringWidth() * title:GetEffectiveScale()
				r:Verdict(textRight <= nl, ("the notice clear of the title (%.0f px apart)"):format(nl - textRight))
				local xl = Box(x)
				r:Verdict(nr <= xl, ("the notice clear of the X (%.0f px apart)"):format(xl - nr))
				r:Verdict(w:GetEffectiveAlpha() < 0.5 and notice:GetEffectiveAlpha() > 0.99,
					("the window faded (%.2f), the notice whole (%.2f)"):format(w:GetEffectiveAlpha(),
					notice:GetEffectiveAlpha()))
				r:Verdict(notice.tint:IsVisible() and notice.tint.text:GetBottom() > nb + 2,
					"the Tint line inside the notice")
				-- (Run q2ec4: a white rounded square. Now a dot in the tint's own color.)
				local t = notice.tint
				-- (The user 2026-12-08, q089c's masked 9 px square "pixelated":
				-- the round art drawn as the texture, unsnapped, 10 px.)
				local art = t.swatch:GetTexture()
				r:Verdict(art ~= nil and math.floor(t.swatch:GetWidth() + 0.5) == 10,
					("the swatch the round art, 10 px (%s, %.1f)"):format(tostring(art), t.swatch:GetWidth()))
				-- (Run q089c: the true color, 0.95 0.84 0.83, still read white.
				-- Saturated now: its spread at least half its brightest channel.)
				local mx = t.sr and math.max(t.sr, t.sg, t.sb) or 0
				local mn = t.sr and math.min(t.sr, t.sg, t.sb) or 0
				local said = ("the swatch saturated (%.2f %.2f %.2f, %s)"):format(t.sr or -1, t.sg or -1, t.sb or -1,
					Text(t.text))
				-- (Day's tint is white: no hue to saturate.)
				if Text(t.text):find("Day ", 1, true) == 1 then r:Log(said .. ": Day, not judged")
				else r:Verdict(t.sr and mx - mn >= 0.5 * mx, said) end
				local first = notice.bar:IsShown() and notice.bar:GetWidth() or 0
				-- (The user 2026-12-08: "keep the box from resizing as it demos".
				-- Its width checked through 4 s of the sweep, its text changing.)
				local w0, text0 = notice:GetWidth(), Text(t.text)
				local sizes, texts = 1, 1
				for _ = 1, 16 do
					r:Sleep(0.25)
					if math.abs(notice:GetWidth() - w0) > 0.5 then sizes = sizes + 1 end
					if Text(t.text) ~= text0 then texts, text0 = texts + 1, Text(t.text) end
				end
				local later = notice.bar:IsShown() and notice.bar:GetWidth() or 0
				r:Verdict(first > 0 and later < first, ("the time-left line empties (%.0f, then %.0f)"):format(first,
					later))
				r:Verdict(sizes == 1 and texts > 1, ("the box one width (%.0f) through %d texts of the Tint line"):format(w0,
					texts))
				r:Verdict(t.text:GetRight() <= notice.stop:GetLeft(), "the Tint line clear of Stop")
			end
			r:Shot("the Tint demo with its notice")
			if notice and notice.stop then Click(r, notice.stop, "Stop") end
			local off = Within(r, 3, function() return not ns.ShowMeRunning("tint") end)
			r:Verdict(off, "Stop ended it")
			r:Verdict(not (notice and notice:IsShown()), "the notice gone")
			r:Verdict(not (loop and (loop:IsPlaying() or loop.tex:IsShown())) and row.play.icon:IsShown(),
				"Tint's eye still again")
		end },
		-- (Duel Vision's pretend duel, 2026-12-08: two plates in Duel Vision's
		-- look under the faded window, clear of it and the Playing notice, on
		-- screen, its moments as drawn: badges, a hit, the Polymorph, Won and
		-- Lost. Offline checks each moment's state; this, where it sits and a shot each.)
		{ key = "duel", title = "Duel Vision's pretend duel", handsOff = true, run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then return r:Skip("no window (step 1)") end
			W().ShowPage(2)
			local row = Row("duel")
			r:Verdict(row and row.play ~= nil, "Duel Vision has its eye button")
			if not (row and row.play) then return end
			local why = ns.ShowMeBlocked and ns.ShowMeBlocked("duel", true)
			if why then return r:Skip("the duel demo can't play now: " .. tostring(why)) end
			Click(r, row.play, "Duel Vision's play button")
			local on = Within(r, 2, function() return ns.ShowMeRunning("duel") end)
			r:Verdict(on, "the duel demo playing")
			local notice = W().Notice()
			r:Verdict(notice and notice:IsShown() and Text(notice.title):find(Text(row.name), 1, true) ~= nil,
				"the Playing notice names Duel Vision")
			local _, frame = ns.DuelDemoState()
			if not frame then return r:Fail("no duel drawn") end
			-- (Each plate's whole box: crowd control on the left, its three
			-- instants on the right, its name above, Won or Lost below.)
			local function Box(plate)
				local l, rr = plate.cc:GetLeft(), plate.slots[#plate.slots]:GetRight()
				local t, b = plate.name:GetTop(), plate.result:GetBottom()
				return l, rr, t, b
			end
			local function Apart(a, b)
				local al, ar, at, ab = unpack(a)
				local bl, br, bt, bb = b:GetLeft(), b:GetRight(), b:GetTop(), b:GetBottom()
				if not (al and bl) then return false end
				return ar <= bl or br <= al or at <= bb or bt <= ab
			end
			-- (Offline: no layout and no OnUpdate in the stand-in. Places not
			-- judged, each moment drawn by asking for it, the demo stopped here.)
			local offline = ns.noRealLayout
			local sw, sh = UIParent:GetRight(), UIParent:GetTop()
			for i, plate in ipairs(offline and {} or frame.plates) do
				local box = { Box(plate) }
				r:Log(("plate %d: left %.0f right %.0f top %.0f bottom %.0f (screen %.0f x %.0f)"):format(i,
					box[1] or -1, box[2] or -1, box[3] or -1, box[4] or -1, sw, sh))
				r:Verdict(box[1] and box[1] >= 0 and box[2] <= sw and box[3] <= sh and box[4] >= 0,
					"plate " .. i .. " on screen")
				r:Verdict(Apart(box, w), "plate " .. i .. " clear of the window")
				r:Verdict(not notice or Apart(box, notice), "plate " .. i .. " clear of the Playing notice")
			end
			if offline then
				r:Log("places: no real layout here (offline), not judged")
			else
				r:Verdict(Apart({ Box(frame.plates[1]) }, frame.plates[2].cc) and Apart({ Box(frame.plates[2]) },
					frame.plates[1].slots[3]), "the two plates clear of each other")
			end
			-- (Its moments, a shot each: about 2 s the Charge, 5 s the Polymorph, 9.5 s Won and Lost.)
			local started = GetTime()
			local function At(t, label)
				local wait = t - (GetTime() - started)
				if wait > 0 then r:Sleep(wait) end
				local s = ns.DuelDemoState(offline and t or nil)
				if not s then return r:Fail("the duel ended before " .. label) end
				r:Log(("%s: Warrior %.2f %s cc %s instants %d, Mage %.2f %s instants %d"):format(label, s[1].health,
					s[1].badge, tostring(s[1].cc), s[1].instants, s[2].health, s[2].badge, s[2].instants))
				r:Shot("duel demo: " .. label)
				return s
			end
			local s = At(2.2, "the Charge")
			if s then r:Verdict(s[1].instants >= 1 and s[1].badge == "class", "the Charge's icon, class badges") end
			s = At(5, "the Polymorph")
			if s then r:Verdict(s[1].cc ~= nil, "the Warrior polymorphed, its time on it") end
			s = At(9.5, "Won and Lost")
			if s then r:Verdict(s[1].badge == "won" and s[2].badge == "lost", "Won and Lost") end
			if offline then ns.StopShowMe() end
			local off = Within(r, 5, function() return not ns.ShowMeRunning("duel") end)
			r:Verdict(off, offline and "stopped" or "it ended by itself")
			r:Verdict(not frame:IsShown(), "the plates gone")
			W().ShowPage(1)
		end },
		-- (The user 2026-12-08: Heal and Damage Vision's demos played by the
		-- screen's left edge and top left, "too far from the menu, hard to see".
		-- Each now beside the window (ShowMe.lua's ns.BesideWindow): within
		-- NEAR px of its left or right edge, its top no lower than the window's
		-- middle, on screen; a shot each.)
		{ key = "near", title = "Heal and Damage Vision's demos beside the window", handsOff = true, run = function(r)
			-- (Opens the window itself: run alone, run q42f8 skipped, "no window".)
			r:Require(W() ~= nil, "the new welcome window (Forever, retail; Classic Era's demo)")
			if not (Window() and Window():IsShown()) then
				ns.HandleSlash("welcome demo")
				r:Sleep(0.5)
			end
			local w = Window()
			r:Require(w and w:IsShown(), "the window opened")
			local NEAR = 40
			local offline = ns.noRealLayout
			W().ShowPage(2)
			local function Box(f)
				local s = f:GetEffectiveScale()
				return f:GetLeft() * s, f:GetRight() * s, f:GetTop() * s, f:GetBottom() * s
			end
			for _, each in ipairs({ { "heal", "Heal Vision", function() return select(3, ns.HealDemoState()) end },
				{ "damage", "Damage Vision", function() return _G.CinematicDamageVision end } }) do
				local key, label, Frame = each[1], each[2], each[3]
				local row = Row(key)
				local why = ns.ShowMeBlocked and ns.ShowMeBlocked(key, true)
				if not (row and row.play) then
					r:Fail(label .. ": no play button")
				elseif why then
					r:Log(label .. ": can't play now: " .. tostring(why))
				else
					Click(r, row.play, label .. "'s play button")
					r:Verdict(Within(r, 2, function() return ns.ShowMeRunning(key) end), label .. ": playing")
					r:Sleep(1) -- (faded in)
					local f = Frame()
					if not (f and f:GetLeft() and w:GetLeft()) then
						r:Fail(label .. ": no frame placed")
					elseif offline then
						r:Log(label .. ": places: no real layout here (offline), not judged")
					else
						local fl, fr, ft, fb = Box(f)
						local wl, wr, wt, wb = Box(w)
						local gap = fr <= wl + 1 and wl - fr or fl >= wr - 1 and fl - wr or nil
						local ul, ur, ut, ub = Box(UIParent)
						r:Log(("%s: frame %.0f..%.0f x %.0f..%.0f, window %.0f..%.0f x %.0f..%.0f, gap %s"):format(label,
							fl, fr, fb, ft, wl, wr, wb, wt, gap and ("%.0f"):format(gap) or "OVER IT"))
						r:Verdict(gap ~= nil and gap <= NEAR, label .. ": beside the window, clear of it")
						r:Verdict(ft <= wt + 1 and ft >= (wt + wb) / 2, label .. ": by the window's top half")
						r:Verdict(fl >= ul - 1 and fr <= ur + 1 and fb >= ub - 1 and ft <= ut + 1,
							label .. ": on screen")
					end
					r:Shot(label .. " demo beside the window")
					ns.StopShowMe()
					r:Verdict(Within(r, 2, function() return not ns.ShowMeRunning(key) end), label .. ": stopped")
				end
			end
			W().ShowPage(1)
		end },
		-- (The user 2026-12-07: "make sure something happens when something is
		-- both on and off". Each demo in both states: Layout's outlines, the
		-- Letterbox with its bars down then up, the Tint's readout, Auto-hide
		-- UI with CineMode's UI hidden already.)
		{ key = "demos", title = "every demo shows something, on or off", handsOff = true, run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then return r:Skip("no window (step 1)") end
			if W().Page() ~= 1 then W().ShowPage(1) end
			local real = not ns.noRealLayout
			local notice = function() return W().Notice() end
			local function Stop(key)
				local n = notice()
				if n and n.stop and n:IsShown() then Click(r, n.stop, "Stop") end
				local off = Within(r, 3, function() return not ns.ShowMeRunning(key) end)
				r:Verdict(off, key .. ": Stop ended it")
			end
			-- Layout: where it puts the bars, menu and bags, outlined.
			local row = Row("layout")
			if not row then
				r:Log("no Layout row (no Edit Mode layouts here)")
			elseif not row.play then
				r:Fail("Layout has no play button")
			else
				Click(r, row.play, "Cinematic layout's play button")
				r:Verdict(ns.ShowMeRunning("layout"), "layout: its demo playing")
				local g = ns.LayoutGhost and ns.LayoutGhost()
				local boxes = g and { g.bar1, g.bar2, g.bar3, g.menu, g.bags } or {}
				local shown = 0
				for _, b in ipairs(boxes) do if b:IsVisible() then shown = shown + 1 end end
				r:Verdict(shown == 5, ("layout: its five outlines shown (%d)"):format(shown))
				if g then
					local t1, t2, t3 = g.bar1.text:GetText(), g.bar2.text:GetText(), g.bar3.text:GetText()
					r:Verdict(t1 == ns.L["Action bar 1"] and t2 == ns.L["Action bar 2"] and t3 == ns.L["Action bar 3"],
						("layout: bars named %s, %s, %s"):format(tostring(t1), tostring(t2), tostring(t3)))
				end
				if real and shown == 5 then
					local mid = (g.bar1:GetLeft() + g.bar3:GetRight()) / 2
					local screen = (g:GetLeft() + g:GetRight()) / 2
					r:Verdict(math.abs(mid - screen) < 2, ("layout: bars 1-3 centered (%.1f off)"):format(mid - screen))
					r:Verdict(math.abs(g.menu:GetRight() - g:GetRight()) < 4 and g.menu:GetBottom() - g:GetBottom() < 4,
						"layout: the menu in the bottom right corner")
					r:Verdict(g.bags:GetBottom() >= g.menu:GetTop(), "layout: the bags over the menu")
					r:Log(("layout: bar 1 %.0f x %.0f, menu %.0f x %.0f, bags %.0f x %.0f"):format(g.bar1:GetWidth(),
						g.bar1:GetHeight(), g.menu:GetWidth(), g.menu:GetHeight(), g.bags:GetWidth(), g.bags:GetHeight()))
				end
				r:Shot("the layout demo's outlines")
				Stop("layout")
				r:Verdict(not (g and g:IsShown()), "layout: the outlines gone")
			end
			-- Letterbox: the bars down (come in), then up already (out and back).
			local lb = Row("letterbox")
			local why = ns.ShowMeBlocked("bars", true)
			if not (lb and lb.play) or why then
				r:Log("letterbox demo: can't play here: " .. tostring(why))
			else
				for _, up in ipairs({ false, true }) do
					local state = up and "bars up" or "bars down"
					r:Set("outsideCineLetterbox", up)
					if up then r:Set("letterbox", true) end
					if ns.RefreshOutsideCine then ns.RefreshOutsideCine(true) end
					ns.letterboxDirty = true
					local was = Within(r, 4, function() return ns.LetterboxUp() == up end)
					r:Log(("%s before: up %s"):format(state, tostring(ns.LetterboxUp())))
					if real and not was then r:Fail(state .. ": the bars didn't get there first") end
					local wasUp = ns.LetterboxUp()
					Click(r, lb.play, "Letterbox's play button (" .. state .. ")")
					local opening = ns.effectsDemo and ns.effectsDemo.letterbox
					r:Verdict(ns.ShowMeRunning("bars") and opening == not wasUp,
						("%s: it starts with the bars %s"):format(state, opening and "in" or "out"))
					if real and was then
						-- (By what's drawn, not wanted: run qddff's shots couldn't tell.)
						local before = Cover()
						r:Log(("%s: the bars cover %.1f now"):format(state, before))
						if up then
							r:Verdict(before >= 2, ("%s: drawn up before it starts (%.1f)"):format(state, before))
							local out, t1 = Within(r, 3, function() return Cover() < 1 end)
							r:Verdict(out, ("%s: they slid out, drawn %.1f (%.2f s)"):format(state, Cover(), t1))
							r:Shot("letterbox demo: out")
							local back, t2 = Within(r, 4, function() return Cover() >= before - 1 end)
							r:Verdict(back, ("%s: and back in, drawn %.1f (%.2f s more)"):format(state, Cover(), t2))
						else
							local came, t1 = Within(r, 3, function() return Cover() >= 2 end)
							r:Verdict(came, ("%s: they came in, drawn %.1f (%.2f s)"):format(state, Cover(), t1))
						end
						-- (The UI faded meanwhile, so the bars show: run qa64c's thin
						-- bars sat behind the action bars. Up to 3 s for its fade: run
						-- q2c89 read it 0.25 s in, the bars quicker than the UI.)
						local all = select(2, Faded())
						local gone, t4 = Within(r, 3, function() return Faded() >= all / 2 end)
						r:Verdict(gone, ("%s: the UI faded meanwhile (%d of %d, %.2f s)"):format(state, Faded(), all, t4))
						r:Shot("letterbox demo: " .. state)
					end
					Stop("bars")
					if real then
						local back, t3 = Within(r, 4, function() return Faded() < select(2, Faded()) / 2 end)
						r:Verdict(back, ("%s: the UI back after (%d faded, %.2f s)"):format(state, Faded(), t3))
					end
				end
				r:Set("outsideCineLetterbox", false)
				if ns.RefreshOutsideCine then ns.RefreshOutsideCine(true) end
			end
			-- Tint: the readout under the notice, its time of day and strength.
			local tint = Row("tint")
			why = ns.ShowMeBlocked("tint", true)
			if not (tint and tint.play) or why then
				r:Log("tint demo: can't play here: " .. tostring(why))
			else
				Click(r, tint.play, "Tint's play button")
				r:Sleep(1)
				local n = notice()
				local box = n and n.tint
				r:Verdict(box and box:IsVisible(), "tint: the readout in the notice")
				local text = box and Text(box.text) or ""
				r:Verdict(text:find("%d%%") ~= nil, "tint: it reads the strength: " .. text)
				r:Verdict(ns.DaySweepStop and ns.DaySweepStop() ~= nil and text:find(":", 1, true) ~= nil,
					"tint: and the time of day")
				local first = text
				r:Sleep(4)
				text = box and Text(box.text) or ""
				r:Verdict(text ~= first or not real, ("tint: it moves with the sweep (%s, then %s)"):format(first, text))
				r:Shot("the tint demo's readout")
				Stop("tint")
				r:Verdict(not (box and box:IsVisible()), "tint: the readout gone with the notice")
			end
			-- Auto-hide UI, CineMode on: its UI hidden already, so it comes back, then fades again.
			local fade = Row("fade")
			why = ns.ShowMeBlocked("fadeUI", true)
			if not (fade and fade.play) or why then
				r:Log("fade demo: can't play here: " .. tostring(why))
			elseif not (ns.ProfileChosen() and ns.AnyFramePageOn and ns.AnyFramePageOn()) then
				r:Log("fade demo: nothing looked after on this profile (the whole UI fades instead)")
			else
				r.def.cineMode = true
				if not ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
				local cine = Within(r, 6, function() return ns.lastCinematic end)
				-- (By how many frames are faded out: some stay up in CineMode by
				-- their rows, so "all faded" never comes, run qddff.)
				r:Sleep(2.5)
				local hidden, all = Faded()
				r:Log(("CineMode %s: %d of %d frames faded out; still up: %s"):format(tostring(cine), hidden, all,
					tostring(ns.NotFadedList and ns.NotFadedList())))
				Click(r, fade.play, "Auto-hide UI's play button (CineMode on)")
				r:Verdict(ns.fadeDemo == (cine and "show" or true), "fade: shown first with CineMode on (fadeDemo "
					.. tostring(ns.fadeDemo) .. ")")
				if real and cine and hidden > 0 then
					local back, t1 = Within(r, 2.5, function() return Faded() <= hidden / 2 end)
					r:Verdict(back, ("fade: the UI came back, %d faded out now (%.2f s)"):format(Faded(), t1))
					r:Shot("fade demo: the UI back in CineMode")
					local again, t2 = Within(r, 6, function() return ns.fadeDemo == nil and Faded() >= hidden end)
					r:Verdict(again, ("fade: and faded away again, %d faded out (%.2f s more)"):format(Faded(), t2))
					r:Shot("fade demo: faded again")
				elseif real then
					r:Fail("fade: CineMode faded nothing to start from")
				end
				Stop("fadeUI")
				r:Verdict(ns.fadeDemo == nil, "fade: fadeDemo cleared")
				if ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
				r.def.cineMode = nil
			end
		end },
		-- (The user 2026-12-08: "why dont all the demos fade the menu?" Every
		-- eye on both pages fades the window while its demo plays, Card
		-- Vision's card too (held a moment), and Stop puts it back.
		-- Not the Shoulder Cam or Auto Cams: they move your camera, and fade
		-- it by their own flag already.)
		{ key = "fadeall", title = "every demo fades the window", handsOff = true, run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then return r:Skip("no window (step 1)") end
			local SKIP = { shoulder = true, auto = true }
			local tried, done = 0, {}
			for _, page in ipairs({ 1, 2 }) do
				W().ShowPage(page)
				r:Sleep(0.2)
				for key, row in pairs(W().Rows()) do
					local demo = row.play and row.play.demo
					-- (done: offline every row reads visible, both pages)
					if demo and not SKIP[key] and not done[key] and row:IsVisible() then
						done[key] = true
						local why = ns.ShowMeBlocked(demo, true)
						if why then
							r:Log(("%s: can't play here: %s"):format(key, tostring(why)))
						else
							tried = tried + 1
							local before = w:GetAlpha()
							Click(r, row.play, key .. "'s eye")
							local on = Within(r, 2, function() return ns.ShowMeRunning(demo) end)
							r:Verdict(on and w:GetAlpha() < 0.5, ("%s: playing, the window faded (alpha %.2f)"):format(key,
								w:GetAlpha()))
							-- (The notice's Stop: the faded window lets the mouse through.)
							local n = W().Notice()
							r:Verdict(n and n:IsShown(), key .. ": the Playing notice up")
							if n and n.stop and n:IsShown() then Click(r, n.stop, "Stop") else ns.StopShowMe() end
							local off = Within(r, 3, function() return not ns.ShowMeRunning(demo) end)
							r:Verdict(off and math.abs(w:GetAlpha() - before) < 0.01,
								("%s: stopped, the window back (alpha %.2f)"):format(key, w:GetAlpha()))
						end
					end
				end
			end
			r:Verdict(tried > 0, ("%d demos tried"):format(tried))
			W().ShowPage(1)
		end },
		-- (The user 2026-12-08: Roll Vision's time-left line ran from a 60 s
		-- cap while its window closed by itself at ~15 s. Each demo that ends
		-- by itself now has its real length: played to its end, hands off,
		-- it must end on its own, not be cut at its time (the length too
		-- short), and no more than 1.5 s early (too long). ~80 s.)
		{ key = "lengths", title = "each Vision demo ends as its time-left line empties", handsOff = true,
			run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then return r:Skip("no window (step 1)") end
			local EACH = { { "shoulder", 1 }, { "damage", 2 }, { "roll", 2 }, { "death", 2 }, { "tele", 2 },
				{ "emote", 2 } }
			local timed = 0
			for _, each in ipairs(EACH) do
				local key, page = each[1], each[2]
				W().ShowPage(page)
				r:Sleep(0.2)
				local row = Row(key)
				local demo = row and row.play and row.play.demo
				local why = demo and ns.ShowMeBlocked(demo, true)
				if not demo then
					r:Log(key .. ": no play button here")
				elseif why then
					r:Log(("%s: can't play here: %s"):format(key, tostring(why)))
				else
					Click(r, row.play, key .. "'s eye")
					local on = Within(r, 2, function() return ns.ShowMeRunning(demo) end)
					local started = GetTime()
					local _, span = ns.ShowMeLeft()
					if not (on and span) then
						r:Fail(key .. ": didn't start")
					elseif ns.noRealLayout then
						-- (Offline: no demo timers run. Its length set, not the 60 s cap.)
						r:Verdict(span > 3 and span < 31, ("%s: its length %.1f s"):format(key, span))
						timed = timed + 1
					else
						ns.showMeEndedBy = nil
						Within(r, span + 2, function() return not ns.ShowMeRunning(demo) end)
						local took = GetTime() - started
						timed = timed + 1
						-- (By ShowMe's own record: run q3cd1 judged by times, which
						-- couldn't tell a demo ending on its own a tick late from one cut.)
						local by = ns.showMeEndedBy
						-- (Run q803b: Emote still playing at 11.9 s of 10.9, no end
						-- recorded, a world transfer just after its click. What
						-- ShowMe still thought it had left, to tell which next time.)
						if ns.ShowMeRunning(demo) then
							local left, length = ns.ShowMeLeft()
							r:Log(("%s: still playing when the wait ended: %.2f of its %.1f s left by ShowMe's clock"):format(
								key, left or -1, length or -1))
						end
						local said = ("%s: ended at %.1f s (%s), its length %.1f s"):format(key, took, tostring(by), span)
						r:Verdict(by == "itself", said .. ": by itself, not cut at its time")
						r:Verdict(took >= span - 1.5, said .. ": not more than 1.5 s early")
					end
					if ns.ShowMeRunning(demo) then ns.StopShowMe() end
				end
			end
			r:Verdict(timed > 0, ("%d demos timed"):format(timed))
			W().ShowPage(1)
		end },
		{ key = "vision", title = "a Vision's switch, on your own profile", handsOff = true, proven = "qa949: written on My setup, saved, back", run = function(r)
			local row = Row("heal")
			if not row then return r:Skip("no Heal row") end
			-- (Page 2's switches: run qd7ec clicked them with page 1 up.)
			if W().Page() ~= 2 then Click(r, (W().Buttons()), "Next") end
			r:Sleep(0.3)
			local was = ns.db.handleHealVision == true
			Click(r, row.control, "Heal Vision's switch")
			r:Verdict((ns.db.handleHealVision == true) == not was, "handleHealVision now " .. tostring(not was))
			local profile = ns.ActiveProfile()
			r:Log("profile now: " .. tostring(profile))
			r:Verdict(not ns.IsBuiltinProfile(profile), "written on your own profile")
			-- (A profile keeps only what differs from its base: Profiles.lua's Snapshot.)
			local saved = ns.db.profiles[profile] and ns.db.profiles[profile].handleHealVision
			if saved == nil and ns.ProfileBase then saved = ns.ProfileBase(profile).handleHealVision end
			r:Verdict((saved == true) == not was, "saved in it (" .. tostring(saved) .. ")")
			Click(r, row.control, "Heal Vision's switch back")
			r:Verdict((ns.db.handleHealVision == true) == was, "back as it was")
			local _, back = W().Buttons()
			Click(r, back, "Back") -- (the Shoulder Cam's step is on page 1)
		end },
		-- (The user 2026-12-08, "this isnt working at all": Cinematic layout off
		-- wrote the hover groups row by row and left an empty list, so no hover
		-- groups at all. Each click checked in the live game: the groups, the
		-- fight rows, and the reach the frames' tick builds from them.)
		{ key = "groups", title = "Cinematic layout's hover groups: Retail group on, Classic off", handsOff = true,
			run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then return r:Skip("no window (step 1)") end
			local row = Row("layout")
			if not row then return r:Skip("no Cinematic layout row (no Edit Mode here)") end
			if W().Page() ~= 1 then W().ShowPage(1) end
			r:Sleep(0.3)
			local MENU_ROWS = { "micro", "bags", "xp", "rep" }
			local function Rows(list)
				local out = {}
				for _, key in ipairs(MENU_ROWS) do out[key] = type(list) == "table" and list[key] end
				return out
			end
			-- (What's put back: your groups and the menus' fight rows as they were.)
			r:Keep("hoverGroupsWas", type(ns.db.hoverGroups) == "table" and Copy(ns.db.hoverGroups) or false)
			r:Keep("menuRowsWas", { combat = Rows(ns.db.combatShow), enemy = Rows(ns.db.enemyShow) })
			local function Groups()
				local list, menus = ns.GetHoverGroups(), false
				for _, g in ipairs(list) do
					local m = g.members or {}
					if #m == 2 and m[1] == "micro" and m[2] == "bags" then menus = true end
				end
				return #list, menus
			end
			local function Say(when)
				local n, menus = Groups()
				local db = ns.db
				r:Log(("%s: switch %s, editModeLayout %s, %d hover group(s) (db.hoverGroups %s), menus a group apart %s, "
					.. "Hover Groups page %s, in fights micro %s bags %s xp %s rep %s, reach mainbar %s micro %s"):format(when,
					tostring(row.control.on), tostring(db.editModeLayout), n,
					type(db.hoverGroups) == "table" and ("a list of " .. #db.hoverGroups) or "nil = the defaults",
					tostring(menus), tostring(ns.PageOn("mouseover")), tostring(db.combatShow.micro),
					tostring(db.combatShow.bags), tostring(db.combatShow.xp), tostring(db.combatShow.rep),
					tostring(ns.hoverReach.mainbar), tostring(ns.hoverReach.micro)))
				return n, menus
			end
			local n = Say("before")
			r:Log(("  (you had %d hover group(s) at the start: 0 is the empty list this step is about)"):format(n))
			local was = row.control.on
			for i = 1, 2 do
				Click(r, row.control, ("Cinematic layout %s"):format(row.control.on and "off" or "on"))
				r:Sleep(0.6) -- (the frames' tick builds the reach again)
				local on = row.control.on
				local count, menus = Say(("after click %d"):format(i))
				local db, def = ns.db, #ns.HOVER_GROUPS_DEFAULT
				local live = next(ns.hoverReach) ~= nil
				if on then
					r:Verdict(count == def + 2 and menus, ("on: Retail group, the menus a group apart (%d of %d)"):format(count, def + 2))
					r:Verdict(db.combatShow.micro == false and db.combatShow.bags == false and db.combatShow.xp == false
						and db.combatShow.rep == false, "on: no micro menu, bags or XP bars in fights")
					r:Verdict(db.combatShow.mainbar ~= false and db.combatShow.bottomleft ~= false
						and db.combatShow.bottomright ~= false, "on: action bars 1-3 still up in fights")
					if live then
						r:Verdict((ns.hoverReach.mainbar or 0) > 0 and not ns.hoverReach.micro,
							"on, live: pointing near the bars reaches them, not the micro menu")
					else
						r:Skip("on: no hover reach built this tick (the frames' tick isn't running), live check left out")
					end
				else
					r:Verdict(db.hoverGroups == nil and count == def and not menus,
						("off: Classic group, the defaults (%d of %d), not an empty list"):format(count, def))
					r:Verdict(db.combatShow.micro ~= false and db.combatShow.bags ~= false and db.combatShow.xp ~= false,
						"off: micro menu, bags and XP bars back in fights")
					if live then
						r:Verdict((ns.hoverReach.mainbar or 0) > 0 and (ns.hoverReach.micro or 0) > 0,
							"off, live: the bars and the micro menu one group again")
					else
						r:Skip("off: no hover reach built this tick (the frames' tick isn't running), live check left out")
					end
				end
				r:Shot(("Cinematic layout %s"):format(on and "on" or "off"), { behind = w })
			end
			r:Verdict(row.control.on == was, "the switch back as it was (" .. tostring(was) .. ")")
		end },
		-- (The user 2026-12-08: "is it necessary to reload when turning on
		-- cinematic layout? ... when i toggle it it seems all is good". Probe:
		-- what the box asks after each click, and whether Edit Mode applies a
		-- layout saved this session without a reload. Rule
		-- forever.editmode.new-layout-needs-reload says no, from the PRD alone
		-- (2026-11-04); here every frame of the layout is read. A scratch copy
		-- of the layout on now, bar 1 moved 60 up, is made, switched to, read,
		-- then switched back and deleted, so yours are untouched.)
		{ key = "reloadwhy", title = "Cinematic layout: what asks for a reload, and does a new layout apply without one", handsOff = true,
			run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then return r:Skip("no window (step 1)") end
			local row = Row("layout")
			if not row then return r:Skip("no Cinematic layout row (no Edit Mode here)") end
			r:Require(not InCombatLockdown(), "out of a fight")
			if W().Page() ~= 1 then W().ShowPage(1) end
			-- (Fires of the game's own layout event while the step runs.)
			local fired, names = 0, {}
			local watch = CreateFrame("Frame")
			watch:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
			watch:SetScript("OnEvent", function(_, _, info)
				fired = fired + 1
				local active = type(info) == "table" and info.layouts and info.activeLayout
				names[#names + 1] = tostring(active)
			end)
			-- 1. The switch as you use it: off, then on (or on, then off), both reads.
			local _, name = Active()
			local info
			r:Log(("start: on %s, switch %s, reasons: %s"):format(tostring(name), tostring(row.control.on),
				tostring(ns.ReloadReasons())))
			local was = row.control.on
			for i = 1, 2 do
				Click(r, row.control, ("Cinematic layout %s"):format(row.control.on and "off" or "on"))
				Settle(r, ("click %d"):format(i))
				local now
				info, now = Active()
				Compare(r, ("click %d, %s"):format(i, tostring(now)), At(info, info.activeLayout))
			end
			r:Verdict(row.control.on == was, "the switch back as it was (" .. tostring(was) .. ")")
			r:Shot("the layout after both clicks")
			-- 2. A layout made this session: a scratch copy, bar 1 60 up.
			if ns.noRealLayout then
				watch:UnregisterAllEvents()
				return r:Skip("offline: no real Edit Mode for a scratch layout")
			end
			local presets = _G.EditModePresetLayoutManager and _G.EditModePresetLayoutManager:GetCopyOfPresetLayouts() or {}
			info = C_EditMode.GetLayouts()
			local fromIndex = info.activeLayout
			local source = At(info, fromIndex)
			local count = 0
			for _, l in ipairs(info.layouts) do
				if l.layoutType == (Enum.EditModeLayoutType and Enum.EditModeLayoutType.Account or 1) then count = count + 1 end
			end
			local consts = _G.Constants and _G.Constants.EditModeConsts
			local max = consts and consts.EditModeMaxLayoutsPerType or 5
			if not source then return r:Skip("no active layout to copy") end
			if count >= max then return r:Skip(("%d account layouts already, the most: no room for a scratch one"):format(count)) end
			local scratch = Copy(source)
			scratch.layoutName = "Cinematic probe"
			scratch.layoutType = Enum.EditModeLayoutType and Enum.EditModeLayoutType.Account or 1
			local moved
			for _, s in ipairs(scratch.systems or {}) do
				if s.system == 0 and s.systemIndex == 1 and s.anchorInfo then
					s.anchorInfo.offsetY = (s.anchorInfo.offsetY or 0) + 60
					s.isInDefaultPosition = false
					moved = s.anchorInfo
				end
			end
			r:Log(("scratch copy of %s, bar 1 %s"):format(tostring(ns.ActiveLayoutName()),
				moved and ("to %s %s %s %.0f %.0f"):format(tostring(moved.point), tostring(moved.relativeTo),
					tostring(moved.relativePoint), moved.offsetX or 0, moved.offsetY or 0) or "not in it"))
			r:Keep("probeLayout", { from = fromIndex })
			local bar = _G.MainActionBar or _G.MainMenuBar
			local barBefore = bar and bar:GetBottom()
			info.layouts[#info.layouts + 1] = scratch
			local firedBefore = fired
			C_EditMode.SaveLayouts(info)
			r:Sleep(0.3)
			r:Log(("SaveLayouts: layout event fired %d time(s)"):format(fired - firedBefore))
			info = C_EditMode.GetLayouts()
			local index
			for i, l in ipairs(info.layouts) do
				if l.layoutName == "Cinematic probe" then index = #presets + i end
			end
			if not index then
				r:Fail("the game didn't keep the scratch layout")
			else
				firedBefore = fired
				if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
				C_EditMode.SetActiveLayout(index)
				r:Sleep(1)
				r:Log(("SetActiveLayout(%d): layout event fired %d time(s), active indexes it gave: %s"):format(index,
					fired - firedBefore, table.concat(names, ",")))
				local total, applied, placed = Compare(r, "scratch layout (made this session)", C_EditMode.GetLayouts().layouts[index - #presets])
				local barAfter = bar and bar:GetBottom()
				r:Log(("bar 1 bottom: %.1f before, %.1f now (60 up = moved)"):format(barBefore or -1, barAfter or -1))
				r:Shot("the scratch layout: bar 1 60 up if it applied")
				r:Log(("ANSWER: a layout saved this session %s without a reload (%s of %s applied, %s placed, bar 1 %s)"):format(
					(total and applied == total) and "APPLIES" or "does NOT apply", tostring(applied), tostring(total),
					tostring(placed), (barBefore and barAfter and barAfter - barBefore > 30) and "moved" or "did not move"))
			end
			-- Back on the layout it was, the scratch one deleted.
			info = C_EditMode.GetLayouts()
			local kept = {}
			for _, l in ipairs(info.layouts) do
				if l.layoutName ~= "Cinematic probe" then kept[#kept + 1] = l end
			end
			info.layouts = kept
			info.activeLayout = fromIndex
			if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
			C_EditMode.SaveLayouts(info)
			C_EditMode.SetActiveLayout(fromIndex)
			r:Sleep(1)
			r:Keep("probeLayout", false)
			local gone = true
			for _, l in ipairs(C_EditMode.GetLayouts().layouts) do
				if l.layoutName == "Cinematic probe" then gone = false end
			end
			r:Verdict(gone, "the scratch layout deleted")
			r:Verdict(C_EditMode.GetLayouts().activeLayout == fromIndex, "back on " .. tostring(ns.ActiveLayoutName()))
			r:Log(("bar 1 bottom back: %.1f (was %.1f)"):format(bar and bar:GetBottom() or -1, barBefore or -1))
			watch:UnregisterAllEvents()
			watch:SetScript("OnEvent", nil)
		end },
		-- (The user 2026-12-08: "turned on shoulder cam and it's not doing
		-- anything": not agreed yet, its switch waited for the close. Now asked
		-- the moment it goes on, and on at once with the yes, camera and all.
		-- Not agreed made so here; teardown puts your answer back.)
		-- (The user 2026-12-08, after reloadwhy: "did you check when we dont
		-- have a layout made?". The real path, through Cinematic's own code:
		-- your copy of the layout the switch goes to set aside under another
		-- name, so the switch makes it fresh (ns.MakeLayout via
		-- ns.ApplyProfileLayout), then every frame read. Yours renamed back
		-- after, the made one deleted.)
		{ key = "nolayout", title = "Cinematic layout with no layout made yet: made, applied without a reload?", handsOff = true,
			run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then return r:Skip("no window (step 1)") end
			local row = Row("layout")
			if not row then return r:Skip("no Cinematic layout row (no Edit Mode here)") end
			if ns.noRealLayout then return r:Skip("offline: no real Edit Mode") end
			r:Require(not InCombatLockdown(), "out of a fight")
			if W().Page() ~= 1 then W().ShowPage(1) end
			local was = row.control.on
			-- 1. The layout the switch goes to (on now, or switched on to find it).
			if not row.control.on then
				Click(r, row.control, "Cinematic layout on (to learn its layout)")
				Settle(r, "on")
			end
			local name = ns.ActiveLayoutName()
			if not (name and ns.EDIT_MODE_LAYOUTS and ns.EDIT_MODE_LAYOUTS[name]) then
				return r:Skip(("on %s: not one Cinematic makes"):format(tostring(name)))
			end
			local count = 0
			for _, l in ipairs(C_EditMode.GetLayouts().layouts) do
				if l.layoutType == (Enum.EditModeLayoutType and Enum.EditModeLayoutType.Account or 1) then count = count + 1 end
			end
			local consts = _G.Constants and _G.Constants.EditModeConsts
			local max = consts and consts.EditModeMaxLayoutsPerType or 5
			if count >= max then return r:Skip(("%d account layouts, the most: no room to make %s again"):format(count, name)) end
			-- 2. Off, then yours set aside: no layout named it left.
			Click(r, row.control, "Cinematic layout off")
			local own = Settle(r, "off")
			r:Keep("noLayout", { name = name })
			Rename(name, name .. KEPT_SUFFIX)
			r:Sleep(0.3)
			r:Verdict(ns.LayoutState(name) == nil, ("no layout named %s now (yours is %s%s)"):format(name, name, KEPT_SUFFIX))
			local bar = _G.MainActionBar or _G.MainMenuBar
			local barBefore = bar and bar:GetLeft()
			-- 3. On: Cinematic makes it and switches to it.
			Click(r, row.control, "Cinematic layout on, no layout made yet")
			local now = Settle(r, "on, made fresh")
			r:Verdict(now == name, ("on %s (want %s)"):format(tostring(now), name))
			r:Log(("made this session %s, layoutPending %s, reload box %s"):format(tostring(ns.LayoutMadeNow(name)),
				tostring(ns.chardb.layoutPending), tostring(ns.PopupVisible and ns.PopupVisible(ns.MODULES_RELOAD_POPUP))))
			local info = C_EditMode.GetLayouts()
			local total, applied, placed = Compare(r, ("%s, made by Cinematic just now"):format(name), At(info, info.activeLayout))
			local barAfter = bar and bar:GetLeft()
			r:Log(("bar 1 left: %.1f on %s, %.1f now"):format(barBefore or -1, tostring(own), barAfter or -1))
			r:Shot("Cinematic layout made fresh, no reload", { behind = w })
			r:Log(("ANSWER: with no layout made, the switch makes %s and it %s without a reload (%s of %s applied, %s placed, bar 1 %s)"):format(
				name, (total and total > 0 and applied == total) and "APPLIES" or "does NOT apply", tostring(applied),
				tostring(total), tostring(placed), (barBefore and barAfter and math.abs(barAfter - barBefore) > 1) and "moved"
					or "did not move"))
			-- 4. Put back: off, the made one deleted, yours named back, on again.
			Click(r, row.control, "Cinematic layout off")
			Settle(r, "off")
			Rename(name .. KEPT_SUFFIX, name, name)
			r:Keep("noLayout", false)
			r:Sleep(0.3)
			r:Verdict(ns.LayoutState(name .. KEPT_SUFFIX) == nil and ns.LayoutState(name) ~= nil,
				("yours is %s again, the made one deleted"):format(name))
			Click(r, row.control, "Cinematic layout on, your copy back")
			Settle(r, "on, yours")
			-- (Yours counts as made this session now: its reload ask dropped, a
			-- reload ends it.)
			ns.chardb.layoutPending = nil
			if ns.DropReloadReason then ns.DropReloadReason("layout") end
			info = C_EditMode.GetLayouts()
			Compare(r, ("%s, yours, named back"):format(name), At(info, info.activeLayout))
			if not was then
				Click(r, row.control, "Cinematic layout off (as it was)")
				Settle(r, "off")
			end
			r:Verdict(row.control.on == was, "the switch back as it was (" .. tostring(was) .. ")")
		end },
		{ key = "shoulder", title = "the Shoulder Cam asks at once and moves the camera on Agree", handsOff = true,
			run = function(r)
			local row = Row("shoulder")
			if not row then return r:Skip("no Shoulder Cam row") end
			if row.control.on then Click(r, row.control, "Shoulder Cam off first") end
			ns.db.shoulderCamNoticed = nil
			local offset0 = GetCVar("test_cameraOverShoulder")
			Click(r, row.control, "Shoulder Cam on")
			local dialog = StaticPopupDialogs.CINEMATIC_WELCOME_SHOULDER
			-- (Offline: no real popups or camera; welcomeforever.lua checks the asking.)
			local real = not ns.noRealLayout
			local box = StaticPopup_Visible and StaticPopup_Visible("CINEMATIC_WELCOME_SHOULDER")
			if real then r:Verdict(box and true or false, "its question shows at once, the window still open") end
			r:Verdict(ns.db.shoulderCam ~= true and not row.control.on, "nothing written, its switch off till the yes")
			if box then r:Shot("the Shoulder Cam's question over the welcome window") end
			-- Cancel: stays off.
			if dialog then dialog.OnCancel() end
			StaticPopup_Hide("CINEMATIC_WELCOME_SHOULDER")
			r:Verdict(ns.db.shoulderCam ~= true and not ns.db.shoulderCamNoticed and not row.control.on,
				"Cancel: off, not agreed")
			-- Agree: on at once.
			Click(r, row.control, "Shoulder Cam on again")
			dialog = StaticPopupDialogs.CINEMATIC_WELCOME_SHOULDER
			if dialog then dialog.OnAccept() end
			StaticPopup_Hide("CINEMATIC_WELCOME_SHOULDER")
			r:Verdict(ns.db.shoulderCam == true and ns.db.shoulderCamNoticed == true and row.control.on,
				"Agree: on and agreed, its switch on, the window still open")
			local live = ns.Setting("shoulderCam")
			local offset
			for _ = 1, real and 15 or 0 do
				offset = tonumber(GetCVar("test_cameraOverShoulder")) or 0
				if offset ~= 0 then break end
				r:Sleep(0.2)
			end
			local why = ns.ShoulderPauseReason and ns.ShoulderPauseReason()
			r:Log(("  offset before %s, after %s; Setting %s, paused %s, indoors %s, gamepad UI %s"):format(
				tostring(offset0), tostring(offset), tostring(live), tostring(why), tostring(IsIndoors and IsIndoors()),
				tostring(W().PadIn())))
			if not real then
				r:Skip("offline: no camera to move")
			elseif live and why then
				-- (q60ed: indoors, its own Show in rule held it at 0. Running,
				-- paused for a named reason: that's it working.)
				r:Verdict(offset == 0, ("running, paused by its own rule here (%s): the offset held at 0"):format(why))
			elseif live then
				r:Verdict(offset ~= 0, "the camera moves over your shoulder within 3 s (offset " .. tostring(offset) .. ")")
				r:Shot("the Shoulder Cam on from the welcome window", { behind = Window() })
			else
				r:Skip("the Shoulder Cam's own rule holds it here (Setting false): the camera check left out")
			end
			Click(r, row.control, "Shoulder Cam off")
			r:Verdict(ns.db.shoulderCam == false and not row.control.on, "off again: written at once")
		end },
		{ key = "close", title = "closed with every Vision off", handsOff = true, proven = "qa949: Visions left out, no box, Cinematic on", run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then return r:Skip("no window (step 1)") end
			if W().Page() ~= 2 then Click(r, (W().Buttons()), "Next") end
			r:Sleep(0.3)
			local wanted = ns.ModuleWanted("visions")
			for _, v in ipairs(W().Visions) do
				local row = Row(v.key)
				if row and row.control.on then Click(r, row.control, v.key .. " off") end
			end
			r:Verdict(ns.ModuleWanted("visions") == wanted, "Visions' Load box untouched while it's open")
			w:Hide()
			r:Sleep(0.5)
			r:Verdict(not w:IsShown(), "closed")
			r:Verdict(ns.ModuleWanted("visions") == false, "Visions left out from the next login")
			local box = false
			for _, which in ipairs({ "CINEMATIC_WELCOME_SHOULDER", ns.MODULES_RELOAD_POPUP }) do
				if which and StaticPopup_Visible and StaticPopup_Visible(which) then box = which end
			end
			r:Verdict(not box, "no box asked" .. (box and (": " .. box) or ""))
			r:Verdict(ns.db.enabled, "Cinematic still on")
		end },
	},
})
