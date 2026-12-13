-- /cine debug welcomewin: WoW Forever's welcome window (Profiles/Welcome.lua,
-- the revamp: Tools/tests/welcome-window.md). Hands off: the test clicks the
-- window's own buttons, with the mouse's gamepad UI off (Dev/WelcomePadTest.lua
-- is the controller's run). Steps:
--   agree       page 0, what Cinematic changes in the game: a new player opens
--               on it (Agree clicked: started, page 1); a player who agreed
--               before gets page 1, and page 0 is shown for a look (a shot)
--   1 page1    the window opened: three cards as tall as each other, no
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
--   platetheme  Cinematic layout clicked twice (back as it was): on gives the
--               nameplates Quick Settings' Cinematic theme, not edited; off
--               gives The game's back only from Cinematic as picked (a shot
--               each); every nameplate setting put back after
--   cineframes  Cinematic layout clicked twice (back as it was): on gives
--               Cinema's UI Auto Fade (its Shoulder Cam twin with the Shoulder
--               Cam): no buffs in fights or with an enemy targeted, its
--               tooltips and plates; off gives your buffs back only from
--               Cinema's as picked (a shot each)
--   gryphons    Cinematic layout clicked on, off, on, off (back as it was):
--               4 s watched after each (a line per change: layout, bar 1,
--               each gryphon), then both gryphons alike, each as the game's
--               own check has it, back as they were at the end (a shot each)
--   lbfights    the Letterbox on, Cinematic layout clicked twice (back as it
--               was): on, the letterbox's row Always (up through fights);
--               off, not (fades in fights); the Letterbox back as it was
--   selftext    Cinematic layout and Shoulder Cam clicked: both on leave Text
--               on You off; one an old version's window turned on goes off
--               with either; one you turned on stays
--   reloadwhy   Cinematic layout clicked off and on (back as it was): what
--               the reload box asks after each, and each frame against the
--               layout; then a scratch copy (bar 1 60 up) saved, switched to
--               and read (does a layout made this session apply without a
--               reload?), switched back and deleted (a shot each)
--   nolayout    the layout Cinematic layout goes to set aside under another
--               name, so the switch makes it fresh through Cinematic's own
--               code: applied without a reload? (a shot); yours named back
--   reloaddiff  the same, made fresh: every Edit Mode frame's box and
--               settings and the XP bars' whole tree saved, a shot, then
--               YOUR click on Reload (the one action)
--   reset       YOUR click on Reset addon (wipes your settings, profiles and
--               Cinematic's layouts, not put back), then YOUR click on Reload
--   resetdiff   right after the reset's reload (stops otherwise): the layout
--               and XP bar as the reset and welcome window left them,
--               watched 20 s, then YOUR click on Reload; reloaddiff2 compares
--   reloaddiff2 after the reload: the same layout read again and every box
--               compared (does a new layout need the reload?); then off and
--               on (a plain switch, compared); yours named back (shots)
--   7 shoulder  the Shoulder Cam waits for its agreement till the window
--               closes (not written at the click), then off again
--   portrait    Cinematic layout and the Shoulder Cam switched (agreed): with
--               the Shoulder Cam, fights and an enemy targeted bring up the
--               PRD, not your portrait, which isn't kept up while you
--               recover; without it, your portrait back (switches back after)
--   autocam     Auto Cams' demo: the camera goes 4 yards out (in, near your
--               farthest) by the middle of its turn and back where it began,
--               one way then back, your zoom speed untouched (a shot)
--   8 close     Quest Vision off, Heal on then every Vision off, the X: Visions
--               left out from the next login, no box asked (no reload, no
--               Shoulder Cam box)
-- Your profile, its settings and the Load boxes are put back after; a profile
-- the window made is deleted. The Auto Cams switch isn't clicked (it changes
-- your camera: offline, Tools/offline/welcomeforever.lua); Layout is, in
-- groups, twice, so it ends as it was. Into CinematicDB.welcomeWinTestLog. Dev copy only.
local _, ns = ...

local PARTS = { "visions", "cameras", "atmosphere", "qol" }
-- (Every setting the window writes on the rows this test clicks.)
local SETTINGS = { "enabled", "fadeUI", "handleFrames", "outsideCineTint", "outsideCineLetterbox", "tintPage",
	"letterboxPage", "letterbox", "letterboxAlways", "visualEffects", "cameraModes", "shoulderCam",
	"gameSettingsNoticeSeen" }

-- A deep copy (the hover groups kept and put back by the groups step).
local function Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = Copy(v) end
	return out
end

-- Every UI Auto Fade setting (the frames slot's: a key of its own, or a list with a row of it), kept whole
-- before a Cinematic layout click writes Cinema's frames over yours (putBack's framesWas; r:Keep keeps the
-- first, so the earliest step's). Cost: one walk of the settings, once per step that clicks.
local function KeepFrames(r)
	if not (ns.SlotChoices and ns.GetModule and ns.ModuleEffect) then return end
	-- (Every key any UI Auto Fade choice's modules write: a click writes one of them. A key not saved
	-- yet (nil) goes back to nil.)
	-- (The hover groups' too: retail's switch gives Cinema's Cooldown Manager bars.)
	local kept, choices = {}, {}
	for _, slot in ipairs({ "frames", "bars" }) do
		for _, choice in ipairs(ns.SlotChoices(slot) or {}) do choices[#choices + 1] = choice end
	end
	for _, choice in ipairs(choices) do
		local resolved = {}
		for _, m in ipairs(choice.modules or {}) do
			local key = type(m) == "table" and m[ns.CLIENT] or m
			local module = key and ns.GetModule(key)
			if module then resolved[#resolved + 1] = { key = key, module = module } end
		end
		for _, change in ipairs(ns.ModuleEffect(resolved, ns.CLIENT)) do
			local key = change[1]
			if kept[key] == nil then kept[key] = { value = Copy(ns.db[key]) } end
		end
	end
	r:Keep("framesWas", kept)
end

local function W() return ns.WelcomeForever end
local function Window() return W() and W().Window() end
-- The window, opened if it isn't (/cine welcome demo): a step queued on its
-- own has no step 1 before it (q42f8 and q9a70 skipped, "no window"). Nil,
-- with a Skip, where it won't open.
local function OpenWindow(r)
	if not (Window() and Window():IsShown()) and W() then
		ns.HandleSlash("welcome demo")
		r:Sleep(0.5)
	end
	local w = Window()
	if not (w and w:IsShown()) then
		r:Skip("no window (/cine welcome demo didn't open it)")
		return nil
	end
	return w
end
local function Row(key) return W() and W().Rows()[key] end
-- What the pair's layout writes, kept before a click and put back whole (putBack's layoutKept puts Edit
-- Mode on it): flipping back doesn't bring the Shoulder Cam's layout back to a player whose PRD our
-- profile turned on (2026-12-13).
local function KeepLayout(r)
	for _, key in ipairs({ "editModeLayout", "prdOn", "shoulderCamFrames" }) do r:Set(key, ns.db[key]) end
	r:Keep("layoutKept", true)
end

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
			if (not gotSys or not gotPlace) and #off < 20 then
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
	for _, l in ipairs(info.layouts) do if ns.LayoutKey(l) == from then there = true end end
	if not there then return false end
	local renamed = false
	for _, l in ipairs(info.layouts) do
		if drop and ns.LayoutKey(l) == drop then
			-- (left out: deleted)
		else
			if from and ns.LayoutKey(l) == from then l.layoutName, renamed = to, true end
			kept[#kept + 1] = l
		end
	end
	info.layouts = kept
	if active == from then active = to end
	local presets = Presets()
	for i, p in ipairs(presets) do if p.layoutName == active then info.activeLayout = i end end
	for i, l in ipairs(kept) do if ns.LayoutKey(l) == active then info.activeLayout = #presets + i end end
	if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
	C_EditMode.SaveLayouts(info)
	return renamed
end
local KEPT_SUFFIX = " (test kept)"

-- Every Edit Mode frame's box (screen pixels: left, bottom, width, height),
-- shown or not, its size settings as applied, and the XP bars' whole tree
-- (frames and textures): what a reload could change. Saved across the
-- reload in CinematicDB, so plain numbers and strings only.
local function Rect(f)
	local ok, l, b, w, h = pcall(f.GetRect, f)
	if not (ok and l) then return nil end
	-- (A texture's scale is its frame's: asked of its parent if it has none.)
	local okScale, s = pcall(function() return (f.GetEffectiveScale and f or f:GetParent()):GetEffectiveScale() end)
	if not okScale then s = 1 end
	local okShown, shown = pcall(f.IsVisible, f)
	return ("%.1f %.1f %.1f %.1f %s"):format(l * s, b * s, w * s, h * s, tostring(okShown and shown))
end
local function Snapshot()
	local out = {}
	local manager = _G.EditModeManagerFrame
	for _, frame in ipairs(manager and manager.registeredSystemFrames or {}) do
		-- (An unnamed one by its system alone: a table address changes every
		-- reload, qfc09's 4 false differences.)
		local key = ("%s(%s/%s)"):format(frame.GetName and frame:GetName() or "unnamed", tostring(frame.system),
			tostring(frame.systemIndex))
		local settings = {}
		for _, s in ipairs(frame.systemInfo and frame.systemInfo.settings or {}) do
			settings[#settings + 1] = s.setting .. "=" .. s.value
		end
		out[key] = (Rect(frame) or "no box") .. " | " .. table.concat(settings, ",")
	end
	local function Walk(f, path, depth)
		out[path] = Rect(f) or "no box"
		for i, region in ipairs({ f:GetRegions() }) do
			out[path .. ".r" .. i .. (region.GetName and region:GetName() and ("=" .. region:GetName()) or "")] = Rect(region) or "no box"
		end
		if depth < 4 then
			-- (The tick marks: unnamed, childless, pooled, so their order
			-- changes; q809b listed ~120 as different. One sorted list.)
			local ticks = {}
			for i, child in ipairs({ f:GetChildren() }) do
				if not child:GetName() and child:GetNumChildren() == 0 and depth >= 1 and path:find("StatusTrackingBarContainer") then
					local box = Rect(child)
					if box then ticks[#ticks + 1] = box end
				else
					Walk(child, path .. "." .. (child:GetName() or ("c" .. i)), depth + 1)
				end
			end
			if #ticks > 0 then
				table.sort(ticks, function(x, y) return (tonumber(x:match("^%S+")) or 0) < (tonumber(y:match("^%S+")) or 0) end)
				out[path .. ".ticks(" .. #ticks .. ")"] = table.concat(ticks, " ")
			end
		end
	end
	for _, name in ipairs({ "StatusTrackingBarManager", "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }) do
		if _G[name] then Walk(_G[name], name, 1) end
	end
	return out
end
-- The XP bar watch (reloaddiff): who resizes or moves the XP bars, when, and
-- from where (the user 2026-12-08: "after a while it fixes itself ... with
-- no reload"). Hooks put on once, quiet unless a run is watching.
local xpWatch = { run = nil, began = 0, lines = 0 }
local function XpSay(text)
	local r = xpWatch.run
	if not r or xpWatch.lines >= 250 then return end
	xpWatch.lines = xpWatch.lines + 1
	r:Log(("  [+%.1f s] %s"):format(GetTime() - xpWatch.began, text))
end
local function Caller()
	local stack = debugstack and debugstack(3, 3, 0) or ""
	local out = {}
	for line in stack:gmatch("[^\n]+") do
		out[#out + 1] = (line:match("([^\\/%[]+%.lua\"?%]?:%d+)") or line):sub(1, 70)
	end
	return table.concat(out, " < ")
end
-- The centre stack (q23d2, q86d2: after the switch UtilityCooldownViewer is
-- 37x19, after a reload 0.6x0.6, and the four stacked on its top, Essential,
-- the PRD, the cast bar and the buff icons, sit 18.6 higher, its height's
-- difference). Read only: fields and children, never the viewer's own
-- methods (they cache into Blizzard's tables: taint).
local STACK = { "SwingTimerMainHandFrame", "UtilityCooldownViewer", "EssentialCooldownViewer",
	"PersonalResourceDisplayFrame", "PlayerCastingBarFrame", "BuffIconCooldownViewer" }
local function UtilLine()
	local v = _G.UtilityCooldownViewer
	if not v then return "no UtilityCooldownViewer" end
	local items, shown, withID, editData = 0, 0, 0, 0
	for _, child in ipairs({ v:GetChildren() }) do
		if child.layoutIndex then
			items = items + 1
			if child:IsShown() then shown = shown + 1 end
			if type(child.cooldownID) == "number" then withID = withID + 1 end
			if child.editModeIndex then editData = editData + 1 end
		end
	end
	local old = v.oldGridSettings
	return ("box %s, items %d (shown %d, with a cooldown %d, edit-mode data %d), editing %s, hideWhenInactive %s, "
		.. "visible setting %s, last layout's children %s, cooldownViewerEnabled %s"):format(Rect(v) or "none", items, shown,
		withID, editData, tostring(v.isEditing), tostring(v.hideWhenInactive), tostring(v.visibleSetting),
		tostring(old and old.layoutChildren and #old.layoutChildren), tostring(GetCVar("cooldownViewerEnabled")))
end
-- The five's boxes in one line (UtilityCooldownViewer's anchor too).
local function StackLine()
	local parts = {}
	for _, name in ipairs(STACK) do
		local f = _G[name]
		parts[#parts + 1] = name .. " " .. (f and Rect(f) or "none")
	end
	return table.concat(parts, "; ")
end
local function XpHook()
	if xpWatch.hooked then return end
	xpWatch.hooked = true
	local function Each(f, path, depth)
		for _, method in ipairs({ "SetSize", "SetWidth", "SetHeight", "SetPoint", "ClearAllPoints", "SetScale" }) do
			if f[method] then
				hooksecurefunc(f, method, function(_, ...)
					if not xpWatch.run then return end
					local args = {}
					for i = 1, math.min(select("#", ...), 5) do
						local v = select(i, ...)
						args[i] = type(v) == "table" and Name(v) or tostring(v)
					end
					XpSay(("%s:%s(%s) from %s"):format(path, method, table.concat(args, ","), Caller()))
				end)
			end
		end
		if depth < 3 then
			for i, child in ipairs({ f:GetChildren() }) do Each(child, path .. "." .. (child:GetName() or ("c" .. i)), depth + 1) end
		end
	end
	for _, name in ipairs({ "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }) do
		if _G[name] then Each(_G[name], name, 1) end
	end
	-- The centre stack: each frame itself (depth 3: not its children).
	for _, name in ipairs(STACK) do
		if _G[name] then Each(_G[name], name, 3) end
	end
	-- Each relayout of the Utility viewer, with its state after it.
	local util = _G.UtilityCooldownViewer
	for _, method in ipairs({ "RefreshLayout", "Layout", "SetIsEditing", "UpdateShownState", "OnCooldownDataChanged",
		"RefreshData", "OnShow", "OnHide" }) do
		if util and type(util[method]) == "function" then
			hooksecurefunc(util, method, function(_, a)
				if not xpWatch.run then return end
				XpSay(("UtilityCooldownViewer:%s(%s) -> %s; from %s"):format(method, type(a) == "table" and ("list of " .. #a)
					or tostring(a), UtilLine(), Caller()))
			end)
		end
	end
	local manager = _G.StatusTrackingBarManager
	for _, method in ipairs({ "UpdateBarVisuals", "CheckForLayoutChange", "UpdateBarsShown", "UpdateBarTicks" }) do
		if manager and manager[method] then
			hooksecurefunc(manager, method, function() XpSay("StatusTrackingBarManager:" .. method .. " from " .. Caller()) end)
		end
	end
	local events = CreateFrame("Frame")
	for _, event in ipairs({ "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_UPDATE_RESTING", "UPDATE_FACTION",
		"EDIT_MODE_LAYOUTS_UPDATED", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_LEVEL_UP" }) do
		pcall(events.RegisterEvent, events, event)
	end
	events:SetScript("OnEvent", function(_, event) XpSay("event " .. event) end)
end

-- The XP bar in one line: its container, each shown child (the ticks left
-- out: pooled), and bar 1 to measure it against.
local function XpLine()
	local bar = _G.MainStatusTrackingBarContainer
	local parts = { "container " .. (bar and Rect(bar) or "none") }
	for i, child in ipairs(bar and { bar:GetChildren() } or {}) do
		if child:IsShown() and (child:GetName() or child:GetNumChildren() > 0) then
			parts[#parts + 1] = (child:GetName() or ("c" .. i)) .. " " .. (Rect(child) or "no box")
		end
	end
	local main = _G.MainActionBar or _G.MainMenuBar
	parts[#parts + 1] = "bar 1 " .. (main and Rect(main) or "none")
	return table.concat(parts, "; ")
end
-- Watched for seconds: each change of the XP bar line logged.
local function XpWatchFor(r, seconds)
	local last = XpLine()
	for _ = 1, seconds * 2 do
		r:Sleep(0.5)
		local line = XpLine()
		if line ~= last then
			XpSay("XP bar changed: " .. line)
			last = line
		end
	end
	XpSay("watch over; XP bar: " .. last)
end

-- CineMode on or off for a step (the kit keeps it off unless r.cineAllowed).
local function CineMode(r, on)
	r.cineAllowed = on or nil
	if ns.IsCineModeOn and ns.IsCineModeOn() ~= on and _G.Cinematic_ToggleCineMode then
		_G.Cinematic_ToggleCineMode()
	end
	r:Sleep(on and 2 or 0.2)
	r:Log(("CineMode %s (asked %s)"):format(tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(on)))
end

-- Each box that differs by more than a pixel (or shown/hidden, or settings).
local function Differ(a, b)
	if a == b then return false end
	local n1, n2 = {}, {}
	for v in tostring(a):gmatch("%S+") do n1[#n1 + 1] = v end
	for v in tostring(b):gmatch("%S+") do n2[#n2 + 1] = v end
	if #n1 ~= #n2 then return true end
	for i = 1, #n1 do
		local x, y = tonumber(n1[i]), tonumber(n2[i])
		if x and y then
			if math.abs(x - y) > 1 then return true end
		elseif n1[i] ~= n2[i] then
			return true
		end
	end
	return false
end
local function Diff(r, labelA, a, labelB, b)
	local keys, n = {}, 0
	for key in pairs(a) do keys[#keys + 1] = key end
	for key in pairs(b) do if a[key] == nil then keys[#keys + 1] = key end end
	table.sort(keys)
	for _, key in ipairs(keys) do
		if Differ(a[key], b[key]) then
			n = n + 1
			if n <= 60 then r:Log(("  %s: %s %s, %s %s"):format(key, labelA, tostring(a[key]), labelB, tostring(b[key]))) end
		end
	end
	r:Log(("%d of %d boxes differ (%s against %s; box = left bottom width height shown | settings)"):format(n, #keys,
		labelA, labelB))
	return n
end

-- Whether every box that differs is the empty Utility cooldown row's height
-- and the frames stacked on its top moving by just that (q6a8b: Blizzard's
-- Layout counts the row's 2 hidden placeholder slots, 58x30 once their rect
-- exists, 1x1 at login before it does: ResizeLayoutMixin.Layout and
-- GetUnscaledFrameRect's 1,1,1,1 default). Pinned as the engine rule
-- forever.editmode.new-layout-needs-reload says.
local ON_UTILITY = { "EssentialCooldownViewer(20/1)", "PersonalResourceDisplayFrame(21/nil)",
	"PlayerCastingBarFrame(1/nil)", "BuffIconCooldownViewer(20/3)" }
local function OnlyUtilityRow(r, label, a, b)
	local function Box(s)
		local l, bottom, w, h = tostring(s):match("^(%S+) (%S+) (%S+) (%S+)")
		return tonumber(l), tonumber(bottom), tonumber(w), tonumber(h)
	end
	local key = "UtilityCooldownViewer(20/2)"
	local _, ub1, _, uh1 = Box(a[key])
	local _, ub2, _, uh2 = Box(b[key])
	local allowed, bad = { [key] = true }, {}
	for _, k in ipairs(ON_UTILITY) do allowed[k] = true end
	local shift = uh1 and uh2 and (uh1 - uh2)
	if not (shift and ub1 and math.abs(ub1 - ub2) <= 1) then bad[#bad + 1] = "Utility row's bottom moved or no box" end
	for k in pairs(a) do
		if Differ(a[k], b[k]) then
			if not allowed[k] then
				bad[#bad + 1] = k
			elseif k ~= key and shift then
				local _, b1 = Box(a[k])
				local _, b2 = Box(b[k])
				if not (b1 and b2 and math.abs((b1 - b2) - shift) <= 1) then bad[#bad + 1] = k .. " (not by the row's height)" end
			end
		end
	end
	r:Verdict(#bad == 0, ("%s: every difference is the empty Utility row's height (%.1f) and the frames on its top "
		.. "moving by it%s"):format(label, shift or 0, #bad > 0 and (" (also: " .. table.concat(bad, ", ") .. ")") or ""))
end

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
		-- (Your UI Auto Fade and hover group settings, before any step: Auto-hide UI off and on (letterbox)
		-- resets some, a Cinematic layout click writes Cinema's. Kept at a step instead, the letterbox
		-- step's reset was what went back.)
		KeepFrames(r)
	end,
	putBack = function(extra)
		local said = {}
		if ns.StopShowMe then pcall(ns.StopShowMe) end
		local w = Window()
		if w and w:IsShown() then w:Hide() end
		for _, which in ipairs({ "CINEMATIC_WELCOME_SHOULDER", ns.MODULES_RELOAD_POPUP }) do
			if which and StaticPopup_Hide then StaticPopup_Hide(which) end
		end
		-- (After the reset step: the reset's state is yours now, nothing of
		-- before it to put back.)
		if extra.afterReset then return "after Reset addon: nothing put back (the reset's state stays)" end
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
		xpWatch.run = nil -- (reloaddiff's XP bar watch, if a stop left it on)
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
		-- (The cineframes and portrait steps': every UI Auto Fade setting as it was before the first of them,
		-- whole: a Cinematic layout click writes Cinema's frames over yours. Run q8650 left them written.)
		if type(extra.framesWas) == "table" then
			for key, kept in pairs(extra.framesWas) do
				ns.db[key] = type(kept.value) == "table" and Copy(kept.value) or kept.value
			end
			said[#said + 1] = "your UI Auto Fade settings"
		end
		-- (The portrait step's: your portrait's fight and enemy rows. Not over framesWas, kept earlier and
		-- whole: these were kept after an earlier step's clicks.)
		if type(extra.portraitWas) == "table" and type(extra.framesWas) ~= "table" then
			if type(ns.db.combatShow) == "table" then ns.db.combatShow.player = extra.portraitWas.combat end
			if type(ns.db.enemyShow) == "table" then ns.db.enemyShow.player = extra.portraitWas.enemy end
		end
		-- (The platetheme step's: Layout's parts on every plate as they were; the plates drawn again.)
		if extra.plateLayoutWas ~= nil then
			local pdb = ns.GetDB()
			pdb.plateLayoutData = type(extra.plateLayoutWas) == "table" and Copy(extra.plateLayoutWas) or nil
			local f = ns.Studio and ns.Studio.frames and ns.Studio.frames.platequick
			if f and f.refresh then pcall(f.refresh) end
			said[#said + 1] = "your nameplates"
		end
		if (extra.hoverGroupsWas ~= nil or extra.menuRowsWas ~= nil or extra.portraitWas ~= nil or extra.plateLayoutWas ~= nil
			or extra.framesWas ~= nil) and ns.ActiveProfile() == was then
			ns.SaveProfile()
		end
		if extra.layoutKept and ns.ProfileChosen and ns.ProfileChosen() then
			ns.ApplyProfileLayout() -- (the layout setting's already back)
			said[#said + 1] = "your layout " .. tostring(ns.db.editModeLayout)
		end
		if ns.SettingsChanged then ns.SettingsChanged() end
		return #said > 0 and table.concat(said, ", ") or "profile and Load boxes as they were"
	end,
	steps = {
		-- Page 0 (2026-12-08): what Cinematic changes in the game, agreed
		-- before anything is. A new player opens on it and the test clicks
		-- Agree; a player who agreed before gets page 1, and the test shows
		-- page 0 for a look only (no Agree: you have your profile).
		{ key = "agree", title = "page 0: the agree page, a new player's first", handsOff = true,
			proven = "q9c37: opened on page 0 with nothing picked, three cards inside and as tall, Agree started My setup",
			run = function(r)
			r:Require(W() ~= nil, "the new welcome window (Forever, retail; Classic Era's demo)")
			r:Require(not InCombatLockdown(), "out of a fight")
			local fresh = not ns.ProfileChosen() and not ns.db.gameSettingsNoticeSeen
			local profile = ns.ActiveProfile()
			W().Show()
			r:Sleep(0.5)
			local w = Window()
			r:Require(w and w:IsShown(), "the window opened")
			if fresh then
				r:Verdict(W().Page() == 0, "a new player: it opens on the agree page")
				r:Verdict(not ns.ProfileChosen() and ns.ActiveProfile() == profile, "nothing picked or switched yet")
			else
				r:Verdict(W().Page() == 1, "agreed before: straight to page 1")
				W().ShowPage(0)
				r:Log("(page 0 shown for a look: you agreed before)")
			end
			local page, cards, later = W().Agree()
			local primary, back = W().Buttons()
			r:Verdict(page:IsShown() and not W().Cards(1)[1]:GetParent():IsShown()
				and not W().Cards(2)[1]:GetParent():IsShown(), "only the agree page shows")
			r:Verdict(#cards == 3, "three cards (" .. #cards .. ")")
			for i, card in ipairs(cards) do
				-- (The game's file id for the icon; the stand-in keeps none.)
				local tex = card.icon:GetTexture()
				r:Verdict(Text(card.title) ~= "" and Text(card.text) ~= "" and (tex ~= nil or ns.noRealLayout),
					("card %d: %s, its words and icon (%s)"):format(i, Text(card.title), tostring(tex)))
				-- (Short words, the details in its tooltip: the user 2026-12-08.)
				local _, tip = card.Tip()
				r:Verdict((card:IsMouseEnabled() or ns.noRealLayout) and #(tip or "") > #Text(card.text) and #Text(card.text) <= 100,
					("card %d: short words (%d characters), its details as you point at it"):format(i, #Text(card.text)))
			end
			r:Verdict(Text(W().Title()) == "Cinematic", "the title is Cinematic")
			r:Verdict(Text(W().Sub()):find("what Cinematic changes", 1, true) ~= nil, "the line under it: " .. Text(W().Sub()))
			if not ns.noRealLayout then
				-- (The line under the title as big as the cards' headings on every
				-- page, the user 2026-12-08; this page's, the longest, still inside
				-- the window and above its cards.)
				local s, sub = W().Sub(), select(2, W().Sub():GetFont()) or 0
				local head = cards[1] and cards[1].title and select(2, cards[1].title:GetFont()) or 0
				r:Verdict(math.abs(sub - head) < 0.5 and sub > 0,
					("the line under it as big as the card headings (%.1f vs %.1f)"):format(sub, head))
				r:Verdict(s:GetRight() and s:GetRight() < w:GetRight() - 20 and cards[1] and cards[1]:GetTop()
					and s:GetBottom() > cards[1]:GetTop() + 2,
					("the line under it inside the window (%.0f px spare) and above the cards (%.0f px)"):format(
						(w:GetRight() or 0) - (s:GetRight() or 0), (s:GetBottom() or 0) - (cards[1] and cards[1]:GetTop() or 0)))
			end
			r:Verdict(Text(primary.text) == "Agree" and later:IsVisible() and not back:IsVisible(),
				("the buttons: %s, Not now %s, Back %s"):format(Text(primary.text), tostring(later:IsVisible()),
					tostring(back:IsVisible())))
			if not ns.noRealLayout then
				local h = cards[1]:GetHeight()
				local same = true
				for _, card in ipairs(cards) do
					if math.abs(card:GetHeight() - h) > 0.5 then same = false end
					-- (Its words inside it, 8 px clear of its foot; its title on one line.)
					local room = card.text:GetBottom() - card:GetBottom()
					r:Verdict(room >= 8, ("%s: its words inside, %.1f px above its foot"):format(Text(card.title), room))
					r:Verdict(card.title:GetStringWidth() <= card.title:GetWidth() + 0.5,
						("%s: its title whole (%.0f of %.0f)"):format(Text(card.title), card.title:GetStringWidth(),
							card.title:GetWidth()))
				end
				r:Verdict(same, "the three cards as tall as each other")
				local gap = cards[1]:GetBottom() - primary:GetTop()
				r:Verdict(gap >= 8, ("the buttons under the cards, %.1f px apart"):format(gap))
				r:Verdict(w:GetBottom() >= 0 and w:GetTop() <= UIParent:GetTop(), "the window on screen")
			end
			r:Verdict(Clear(r, primary, "Agree"), "Agree clear")
			r:Verdict(Clear(r, later, "Not now"), "Not now clear")
			r:Shot("welcome agree page", { behind = w })
			if fresh then
				Click(r, primary, "Agree")
				r:Sleep(0.5)
				r:Verdict(W().Page() == 1 and w:IsShown(), "Agree: on to page 1, the window open")
				r:Verdict(ns.ProfileChosen() and ns.db.gameSettingsNoticeSeen == true,
					"Agree: started (" .. tostring(ns.ActiveProfile()) .. "), never asked again")
				r:Verdict(ns.db.shoulderCamNoticed == true, "Agree: the Shoulder Cam agreed to too, its switch asks nothing")
			else
				W().ShowPage(1)
				r:Verdict(W().Page() == 1 and ns.ActiveProfile() == profile, "back on page 1, your profile as it was")
			end
		end },
		-- (Closed on the agree page, what waited for the window still runs a
		-- moment after: the Addon Conflicts login window was lost for that
		-- login. Fix card Tools/audits/2026-12-09-welcome-after-close.md;
		-- ledger Tools/tests/welcome-window.md Q16.)
		{ key = "agreeclose", title = "page 0: Not now, then what waited for the window runs", handsOff = true,
			proven = "qe190: Not now closed it, what waited ran 0.20 s after",
			run = function(r)
			r:Require(W() ~= nil and ns.AfterWelcome ~= nil, "the new welcome window")
			r:Require(not InCombatLockdown(), "out of a fight")
			W().Show()
			r:Sleep(0.5)
			local w = Window()
			r:Require(w and w:IsShown(), "the window opened")
			if W().Page() ~= 0 then W().ShowPage(0) r:Sleep(0.3) end
			local ranAt
			local queued = ns.AfterWelcome(function() ranAt = GetTime() end)
			r:Verdict(queued, "a stand-in for the Addon Conflicts window waits for the window")
			local _, _, later = W().Agree()
			local clickedAt = GetTime()
			Click(r, later, "Not now on the agree page")
			local t = GetTime()
			r:WaitFor(nil, { handsOff = true, check = function() return ranAt or GetTime() - t > 2 end })
			r:Log(("closed %s; what waited ran %s"):format(tostring(not w:IsShown()),
				ranAt and ("%.2f s after the click"):format(ranAt - clickedAt) or "never (in 2 s)"))
			r:Verdict(not w:IsShown(), "Not now closed the window")
			r:Verdict(ranAt ~= nil and ranAt - clickedAt < 1, "what waited for the window ran a moment after")
		end },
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
				-- (As big as the cards' headings, as on every page: the user 2026-12-08.)
				local subSize = select(2, tagline:GetFont()) or 0
				local headSize = page and page.title and select(2, page.title:GetFont()) or 0
				r:Verdict(math.abs(subSize - headSize) < 0.5 and subSize > 0,
					("the tagline as big as the card headings (%.1f vs %.1f)"):format(subSize, headSize))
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
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			local primary, back = W().Buttons()
			Click(r, primary, "Next")
			r:Sleep(0.3)
			r:Verdict(W().Page() == 2, "on page 2")
			-- (The big "Cinematic" title on every page; page 2's line "Visions: See
			-- things differently", Visions in the trailer's gradient: the user
			-- 2026-12-08.)
			local sub = W().Sub():GetText() or ""
			local plain = sub:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			r:Verdict(W().Title():GetText() == "Cinematic", "page 2's title: Cinematic")
			r:Verdict(plain == ns.L["Visions"] .. ": " .. ns.L["See things differently"] and sub:find("^|cffff5ac8") ~= nil,
				"page 2's line: Visions (in the gradient): See things differently: " .. plain)
			if not ns.noRealLayout then
				local page = W().Cards(2)[1]
				r:Verdict(W().Sub():GetBottom() and page and page:GetTop() and W().Sub():GetBottom() > page:GetTop() + 2,
					("page 2's Visions line above the cards (%.0f px)"):format(
						(W().Sub():GetBottom() or 0) - (page and page:GetTop() or 0)))
				-- (As big as the cards' headings, the user 2026-12-08: "header level".)
				local subSize = select(2, W().Sub():GetFont()) or 0
				local headSize = page and page.title and select(2, page.title:GetFont()) or 0
				r:Verdict(math.abs(subSize - headSize) < 0.5 and subSize > 0,
					("page 2's Visions line as big as the card headings (%.1f vs %.1f)"):format(subSize, headSize))
			end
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
			if not OpenWindow(r) then return end
			local row = Row("letterbox")
			if not row then return r:Skip("no Letterbox row") end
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
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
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
			-- (Cinema's frames, the Cinematic layout's, as picked: Auto-hide UI on
			-- writes them again, its Tooltips page on, 2026-12-09.)
			local cineFrames = ns.SlotPartMatches("frames", "cinelayout") or ns.SlotPartMatches("frames", "cinelayoutprd")
				or ns.SlotPartMatches("frames", "pure") or ns.SlotPartMatches("frames", "prd")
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
				local tooltips = cineFrames and true or ns.DEFAULTS.handleTooltips
				r:Verdict(ns.db.fadeUI ~= false and ns.db.handleTooltips == tooltips,
					("Auto-hide UI on again, Full (Tooltips %s)"):format(cineFrames
						and "on: Cinema's frames, the Cinematic layout's, kept" or "as the defaults have it"))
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
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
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
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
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
			elseif ns.isRetail then
				-- (Retail's row since 2026-12-09: Cinema's frames, no layout of ours to outline.)
				r:Verdict(row.play == nil, "retail: Cinematic layout has no play button (no layout of ours)")
			elseif not row.play then
				r:Fail("Layout has no play button")
			else
				Click(r, row.play, "Cinematic layout's play button")
				r:Verdict(ns.ShowMeRunning("layout"), "layout: its demo playing")
				local g = ns.LayoutGhost and ns.LayoutGhost()
				local boxes = g and { g.bar1, g.bar2, g.bar3, g.menu, g.bags, g.prd, g.cast } or {}
				local shown = 0
				for _, b in pairs(boxes) do if b:IsVisible() then shown = shown + 1 end end
				-- (The PRD and the cast bar on it too, where the client has a PRD,
				-- the user 2026-12-08: the layout puts it in the middle.)
				local want = _G.PersonalResourceDisplayFrame and 7 or 5
				r:Verdict(shown == want, ("layout: its %d outlines shown (%d)"):format(want, shown))
				if g and want == 7 then
					r:Verdict(g.prd.text:GetText() == ns.L["Personal Resource Display"]
						and g.cast.text:GetText() == ns.L["Cast bar"], ("layout: middle named %s, %s"):format(
						tostring(g.prd.text:GetText()), tostring(g.cast.text:GetText())))
				end
				if g then
					local t1, t2, t3 = g.bar1.text:GetText(), g.bar2.text:GetText(), g.bar3.text:GetText()
					r:Verdict(t1 == ns.L["Action bar 1"] and t2 == ns.L["Action bar 2"] and t3 == ns.L["Action bar 3"],
						("layout: bars named %s, %s, %s"):format(tostring(t1), tostring(t2), tostring(t3)))
				end
				if real and shown == want then
					local mid = (g.bar1:GetLeft() + g.bar3:GetRight()) / 2
					local screen = (g:GetLeft() + g:GetRight()) / 2
					r:Verdict(math.abs(mid - screen) < 2, ("layout: bars 1-3 centered (%.1f off)"):format(mid - screen))
					r:Verdict(math.abs(g.menu:GetRight() - g:GetRight()) < 4 and g.menu:GetBottom() - g:GetBottom() < 4,
						"layout: the menu in the bottom right corner")
					r:Verdict(g.bags:GetBottom() >= g.menu:GetTop(), "layout: the bags over the menu")
					r:Log(("layout: bar 1 %.0f x %.0f, menu %.0f x %.0f, bags %.0f x %.0f"):format(g.bar1:GetWidth(),
						g.bar1:GetHeight(), g.menu:GetWidth(), g.menu:GetHeight(), g.bags:GetWidth(), g.bags:GetHeight()))
					if want == 7 then
						local pmid = (g.prd:GetLeft() + g.prd:GetRight()) / 2
						r:Verdict(math.abs(pmid - screen) < 2, ("layout: the PRD centered (%.1f off)"):format(pmid - screen))
						r:Verdict(g.prd:GetBottom() > g.bar2:GetTop() and g.cast:GetBottom() > g.prd:GetTop()
							and g.cast:GetTop() < g:GetTop() / 2, ("layout: bar 2, PRD, cast bar bottom up, under the "
							.. "middle (bar 2 top %.0f, PRD %.0f-%.0f, cast %.0f-%.0f, screen %.0f)"):format(g.bar2:GetTop(),
							g.prd:GetBottom(), g.prd:GetTop(), g.cast:GetBottom(), g.cast:GetTop(), g:GetTop()))
						-- (Every name inside its outline: the cast bar's ran over its
						-- 11-high box, run q1a8f's shot.)
						local over = {}
						for _, box in ipairs({ g.bar1, g.bar2, g.bar3, g.menu, g.bags, g.prd, g.cast }) do
							if box.text:GetStringHeight() > box:GetHeight() or box.text:GetStringWidth() > box:GetWidth() then
								over[#over + 1] = ("%s (%.0f x %.0f in %.0f x %.0f)"):format(box.text:GetText(),
									box.text:GetStringWidth(), box.text:GetStringHeight(), box:GetWidth(), box:GetHeight())
							end
						end
						r:Verdict(#over == 0, "layout: every name fits its outline" .. (#over > 0
							and (": " .. table.concat(over, ", ")) or ""))
						-- (The outline against the real PRD, in screen pixels: the same
						-- spot only with Cinematic's layout on and the PRD showing.)
						local prd = _G.PersonalResourceDisplayFrame
						local okB, bottom = pcall(function() return prd:GetBottom() * prd:GetEffectiveScale() end)
						local ghostBottom = g.prd:GetBottom() * g:GetEffectiveScale()
						local active = ns.ActiveLayoutName and ns.ActiveLayoutName()
						r:Log(("layout: real PRD shown %s, bottom %s px, outline %.0f px; nameplateShowSelf %s; layout %s")
							:format(tostring(prd:IsShown()), okB and bottom and ("%.0f"):format(bottom) or "?", ghostBottom,
							tostring(GetCVar("nameplateShowSelf")), tostring(active)))
						if active == ns.LAYOUT_NAME and prd:IsShown() and okB and bottom then
							r:Verdict(math.abs(bottom - ghostBottom) < 6, ("layout: the PRD outline on the real PRD "
								.. "(%.0f px off)"):format(ghostBottom - bottom))
						end
					end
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
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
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
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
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
		{ key = "vision", title = "a Vision's switch, on your own profile", handsOff = true, run = function(r)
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
			-- (The user 2026-12-08: a switch here faded the minimap out and back.
			-- Every settings change snapped each frame to hidden, as a profile
			-- switch does. With CineMode on and the minimap held up (Always),
			-- the lowest alpha it reaches each frame over a second: first after
			-- a profile's full refresh, which still snaps (the watch sees a dip),
			-- then after each click, which must not.)
			r.cineAllowed = true
			r:Set("alwaysShowMinimap", true)
			if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				r:Log("CineMode turned ON by the test")
			end
			r:Sleep(2)
			local up = Minimap:GetEffectiveAlpha()
			r:Log(("CineMode %s, the minimap's alpha %.2f before the watch"):format(
				tostring(ns.lastCinematic), up))
			local function Lowest(what, fn)
				local low, frames = 1, 0
				local watch = CreateFrame("Frame")
				watch:SetScript("OnUpdate", function()
					frames = frames + 1
					local a = Minimap:GetEffectiveAlpha()
					if a < low then low = a end
				end)
				fn()
				r:Sleep(1)
				watch:SetScript("OnUpdate", nil)
				r:Log(("%s: the minimap's lowest alpha %.2f over %d frames"):format(what, low, frames))
				r:Sleep(1.5) -- (back up before the next)
				return low
			end
			-- (Offline, ns.noRealLayout: no frame fades and no OnUpdate runs, nothing to watch.)
			if ns.noRealLayout then
				r:Skip("the minimap's fade can't be watched on the stand-in (no real layout)")
			elseif not (ns.lastCinematic and up >= 0.9) then
				r:Verdict(false, "CineMode on with the minimap up (Always) to watch it")
			else
				local control = Lowest("a profile's full refresh (snaps)", function() ns.SettingsChanged() end)
				r:Verdict(control < 0.5, ("the watch sees the profile snap's dip (%.2f)"):format(control))
				local on = Lowest("Heal Vision's switch", function() Click(r, row.control, "Heal Vision's switch") end)
				r:Verdict(on >= 0.9, ("a Vision's switch: the minimap stays up (lowest %.2f)"):format(on))
				local off = Lowest("Heal Vision's switch back", function() Click(r, row.control, "Heal Vision's switch back") end)
				r:Verdict(off >= 0.9, ("switched back: the minimap stays up (lowest %.2f)"):format(off))
				r:Verdict((ns.db.handleHealVision == true) == was, "back as it was")
			end
			if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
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
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			local row = Row("layout")
			if not row then return r:Skip("no Cinematic layout row (no Edit Mode here)") end
			-- (Retail's row gives Cinema's Cooldown Manager bars, not Retail group:
			-- welcomeforever.lua's retail layout case checks it.)
			if ns.isRetail then return r:Skip("retail: Cinema's bars here, not Retail and Classic group") end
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
					-- (The Profiles tab's Bars card: Classic group isn't gold with Retail
					-- group's hover groups in use, and edited groups match no choice
					-- (Custom). Fix card Tools/audits/2026-12-09-bars-match-groups.md;
					-- ledger Tools/tests/profile-parts.md.)
					local okC, classic = pcall(ns.SlotPartMatches, "bars", "grouped")
					-- (Its own name: as "live" it hid the reach check's below, adda070a.)
					local picked = ns.LiveChoice and ns.LiveChoice("bars")
					r:Log(("bars card: Classic group matches %s, picked now %s"):format(tostring(okC and classic or classic),
						tostring(picked and (picked.part or picked.label or picked.name))))
					r:Verdict(okC and not classic, "bars card: Classic group not picked with Retail group's hover groups")
					local groups = Copy(ns.GetHoverGroups())
					local members = groups[1] and groups[1].members
					if members and #members > 0 then
						local mine = db.hoverGroups
						table.remove(members)
						db.hoverGroups = groups
						local edited = ns.LiveChoice and ns.LiveChoice("bars")
						r:Log(("bars card, a group edited: picked %s"):format(tostring(edited and (edited.part or edited.label))))
						r:Verdict(edited == nil, "bars card: hover groups edited, no choice picked (Custom)")
						db.hoverGroups = mine
					else
						r:Skip("bars card: no hover group with members to edit")
					end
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
		-- (The user 2026-12-09: Cinematic layout picks Quick Settings' Cinematic theme for the nameplates;
		-- off, The game's, only while they're still Cinematic's as picked. Worked out from the game's own
		-- plate numbers, no Quick tab needed: Plates/PlateQuickPage.lua's GameDebuffsHang. Clicked twice,
		-- ending as it was; every nameplate setting a theme writes put back after.)
		-- (The user 2026-12-09, "yes, add it": Cinematic layout picks your cast bar's Quick Cinematic theme,
		-- the spell's name in the bar; off, The game's, only while it's still Cinematic's as picked. Both
		-- clients. Clicked twice, ending as it was; the Quick rows put back after.)
		{ key = "casttheme", title = "Cinematic layout puts your spell's name in your cast bar, off gives the game's back",
			handsOff = true, run = function(r)
			if not (ns.CastQuickThemeNow and ns.CastQuickPickTheme) then
				return r:Skip("Style isn't loaded: no cast bar themes")
			end
			local w = Window()
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			local row = Row("layout")
			if not row then return r:Skip("no Cinematic layout row (no Edit Mode here)") end
			r:Require(not InCombatLockdown(), "out of a fight")
			if W().Page() ~= 1 then W().ShowPage(1) end
			r:Sleep(0.3)
			local db = ns.GetDB()
			for _, key in ipairs({ "playerCastQuickTheme", "playerCastName", "playerCastNameAlign", "playerCastTimer" }) do
				r:Set(key, db[key])
			end
			local function Say(when)
				local key, edited = ns.CastQuickThemeNow()
				r:Log(("%s: switch %s, theme %s, edited %s, Spell name %s, Name in bar %s, Seconds left %s"):format(when,
					tostring(row.control.on), tostring(key), tostring(edited), tostring(db.playerCastName),
					tostring(db.playerCastNameAlign), tostring(db.playerCastTimer)))
				return key, edited
			end
			Say("before")
			local was = row.control.on
			for i = 1, 2 do
				local before = { ns.CastQuickThemeNow() }
				local wasOn = row.control.on == true
				Click(r, row.control, ("Cinematic layout %s"):format(row.control.on and "off" or "on"))
				r:Sleep(0.6)
				local key, edited = Say(("after click %d"):format(i))
				if row.control.on then
					r:Verdict(key == "cinematic" and not edited and db.playerCastName == "inbar",
						("on: your cast bar's Cinematic theme, the spell name in the bar (%s, edited %s, %s)")
						:format(tostring(key), tostring(edited), tostring(db.playerCastName)))
				elseif wasOn and before[1] == "cinematic" and not before[2] then
					r:Verdict(key == "game" and not edited and db.playerCastName == "game",
						("off from Cinematic as picked: The game's again (%s, edited %s)"):format(tostring(key), tostring(edited)))
				else
					r:Verdict(key == before[1] and edited == before[2], ("off from your own rows: left as they were (%s, edited %s)")
						:format(tostring(key), tostring(edited)))
				end
			end
			r:Verdict(row.control.on == was, "the switch back as it was (" .. tostring(was) .. ")")
		end },
		{ key = "platetheme", title = "Cinematic layout gives the nameplates the Cinematic theme, off gives the game's back",
			handsOff = true, run = function(r)
			if not (ns.PlateQuickThemeNow and ns.PlateQuickThemeWrites) then
				return r:Skip("Style isn't loaded: no nameplate themes")
			end
			local w = Window()
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			local row = Row("layout")
			if not row then return r:Skip("no Cinematic layout row (no Edit Mode here)") end
			if ns.isRetail then return r:Skip("retail: no Quick tab theme rows, the switch leaves the plates' look") end
			r:Require(not InCombatLockdown(), "out of a fight")
			if W().Page() ~= 1 then W().ShowPage(1) end
			r:Sleep(0.3)
			-- (What's put back: every setting either theme writes, and Layout's parts whole.)
			local db = ns.GetDB()
			r:Keep("plateLayoutWas", type(db.plateLayoutData) == "table" and Copy(db.plateLayoutData) or false)
			r:Set("plateQuickTheme", db.plateQuickTheme)
			r:Set("plateLayout", db.plateLayout)
			for _, key in ipairs({ "cinematic", "game" }) do
				for _, wr in ipairs(ns.PlateQuickThemeWrites(key)) do
					if type(wr[1]) == "string" then r:Set(wr[1], db[wr[1]]) end
				end
			end
			local function States()
				local out = {}
				for _, id in ipairs({ "nameIn", "nameWidth", "nameSize", "spellIcon", "spellName", "castHeight", "castTarget",
					"castTimer", "castShield", "debuffSide", "crowd", "levelBox" }) do
					out[#out + 1] = id .. "=" .. tostring(ns.PlateQuickState(id))
				end
				return table.concat(out, " ")
			end
			local function Say(when)
				local key, edited, off = ns.PlateQuickThemeNow()
				r:Log(("%s: switch %s, theme %s, edited %s%s, saved pick %s, Quick tab built %s"):format(when,
					tostring(row.control.on), tostring(key), tostring(edited), edited and (" (by " .. tostring(off) .. ")") or "",
					tostring(db.plateQuickTheme), tostring(ns.plateQuickPage ~= nil)))
				r:Log("  " .. States())
				return key, edited
			end
			local startKey, startEdited = Say("before")
			local was = row.control.on
			for i = 1, 2 do
				local wasCinematic = row.control.on == true or nil
				local before = { ns.PlateQuickThemeNow() }
				Click(r, row.control, ("Cinematic layout %s"):format(row.control.on and "off" or "on"))
				r:Sleep(0.6)
				local key, edited = Say(("after click %d"):format(i))
				if row.control.on then
					r:Verdict(key == "cinematic" and not edited, ("on: the nameplates' Cinematic theme, not edited (%s, edited %s)")
						:format(tostring(key), tostring(edited)))
					r:Verdict(ns.PlateQuickState("nameIn") == "on" and ns.PlateQuickState("spellIcon") == "inbar",
						"on: Name in bar and the spell icon in the bar written")
					local to, over = ns.PlateQuickGameDebuffsHang()
					r:Log(("  the debuffs, worked out from the game's numbers: on %s, %s over"):format(tostring(to), tostring(over)))
				elseif wasCinematic and before[1] == "cinematic" and not before[2] then
					r:Verdict(key == "game" and not edited, ("off from Cinematic as picked: The game's again (%s, edited %s)")
						:format(tostring(key), tostring(edited)))
				else
					r:Verdict(key == before[1] and edited == before[2], ("off from your own plates: left as they were (%s, edited %s)")
						:format(tostring(key), tostring(edited)))
				end
				r:Shot(("Cinematic layout %s: the nameplates (a mob in view shows it)"):format(row.control.on and "on" or "off"),
					{ behind = w })
			end
			r:Verdict(row.control.on == was, "the switch back as it was (" .. tostring(was) .. ")")
			r:Log(("  (your plates at the start: theme %s, edited %s; put back after the run)"):format(tostring(startKey),
				tostring(startEdited)))
		end },
		-- (The user 2026-12-09: "make cinematic layout have a lot of these cinema profile settings, like
		-- buffs". On: Cinema's UI Auto Fade (Almost always; with the Shoulder Cam its twin), so no buffs in
		-- fights or with an enemy targeted, its tooltips and nameplates. Off: Between fights, only while
		-- they're still Cinema's as picked. Clicked twice, ending as it was; a shot each, your buffs in view.)
		{ key = "cineframes", title = "Cinematic layout gives Cinema's frames: no buffs in fights, its plates and tooltips",
			handsOff = true, run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			local row = Row("layout")
			if not row then return r:Skip("no Cinematic layout row on this client") end
			r:Require(not InCombatLockdown(), "out of a fight")
			if W().Page() ~= 1 then W().ShowPage(1) end
			r:Sleep(0.3)
			-- (The switch writes cinelayout or cinelayoutprd: Almost always without
			-- Ultra responsive nameplates, Smart Style as a new install has it,
			-- the user 2026-12-09. Cinema's own, picked before, stays.)
			KeepLayout(r)
			local CINE = { cinelayout = true, cinelayoutprd = true, pure = true, prd = true }
			local PRD = { cinelayoutprd = true, prd = true }
			-- (The twin only for a PRD of your own, the user 2026-12-13.)
			local ownPrd = ns.OwnPrdOn()
			-- Smart Style's rows ticked (Default's aside), by id.
			local function SmartOn()
				local on = {}
				for id in (ns.db.markOrder or ""):gmatch("[^,]+") do
					if ns.TargetMarkSetting("Show", id) then on[#on + 1] = id end
				end
				return table.concat(on, ",")
			end
			local function Part()
				if ns.SlotPartMatches("frames", "cinelayout") then return "cinelayout" end
				if ns.SlotPartMatches("frames", "cinelayoutprd") then return "cinelayoutprd" end
				if ns.SlotPartMatches("frames", "pure") then return "pure" end
				if ns.SlotPartMatches("frames", "prd") then return "prd" end
				if ns.SlotPartMatches("frames", "standard") then return "standard" end
				return "other"
			end
			local function Say(when)
				local db = ns.db
				r:Log(("%s: switch %s, UI Auto Fade %s, buffs in fights %s with an enemy %s, party/raid buffs in "
					.. "CineMode %s, Tooltips page %s, enemy plates in fights %s, target arrow %s, Shoulder Cam %s"):format(when,
					tostring(row.control.on), Part(), tostring(ns.IsCombatShowOn("buffs")), tostring(ns.IsEnemyShowOn("buffs")),
					tostring(ns.IsCineShowOn("raidbuffs")), tostring(db.handleTooltips), tostring(db.plateCombatEnemies),
					tostring(db.targetArrowAlways), tostring(db.shoulderCam)))
			end
			Say("before")
			local was = row.control.on
			for i = 1, 2 do
				local before = Part()
				Click(r, row.control, ("Cinematic layout %s"):format(row.control.on and "off" or "on"))
				r:Sleep(0.6)
				Say(("after click %d"):format(i))
				if row.control.on then
					local prd = ns.db.shoulderCam == true and ns.db.shoulderCamNoticed == true and ownPrd
					local part = Part()
					r:Verdict(CINE[part] and (PRD[part] == true) == prd, ("on: Cinema's UI Auto Fade (%s, want %s)")
						:format(part, prd and "cinelayoutprd" or "cinelayout"))
					if part == "cinelayout" or part == "cinelayoutprd" then
						r:Verdict(SmartOn() == "" and ns.db.markOrder == ns.DEFAULTS.markOrder,
							("on: Smart Style as a new install, every row unticked but Default (ticked: %s)"):format(SmartOn()))
					end
					r:Verdict(ns.IsCombatShowOn("buffs") == false and ns.IsEnemyShowOn("buffs") == false,
						"on: no buffs in fights or with an enemy targeted")
					r:Verdict(ns.db.handleTooltips == true and ns.db.plateCombatEnemies == true,
						"on: Cinema's tooltips and nameplates")
				elseif CINE[before] then
					r:Verdict(ns.IsCombatShowOn("buffs") == true, ("off from Cinema's as picked: your buffs back in fights (%s)")
						:format(Part()))
				else
					r:Verdict(Part() == before, ("off from frames of your own: left as they were (%s)"):format(Part()))
				end
				r:Shot(("Cinematic layout %s: your buffs at the top right"):format(row.control.on and "on" or "off"),
					{ behind = w })
			end
			r:Verdict(row.control.on == was, "the switch back as it was (" .. tostring(was) .. ")")
		end },
		-- (The user 2026-12-09: "turning cinematic layout on then off hides the left actionbar eagle". Each
		-- gryphon is an Edit Mode system of its own on Forever, hidden by the game when it wouldn't fit beside
		-- bar 1 (Camelot/MainMenuBarEndCaps.lua's DoesFitOnScreen), asked only at a setting change, Edit Mode or
		-- a resize. Layouts.lua's RecheckEndCaps asks it again a frame after each switch and logs when that
		-- brings one back (the cause, seen). Clicked twice, ending as it was; a shot each, bar 1 in view.)
		{ key = "gryphons", title = "Cinematic layout on then off: the gryphons as the game would have them", handsOff = true,
			run = function(r)
			local caps = _G.MainActionBar and _G.MainActionBar.EndCaps
			local left, right = caps and caps.LeftEndCap, caps and caps.RightEndCap
			if not (left and right and left.UpdateVisibility and left.DoesFitOnScreen) then
				return r:Skip("no Edit Mode gryphons on this client (Forever's MainMenuBarEndCapMixin)")
			end
			local w = Window()
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			local row = Row("layout")
			if not row then return r:Skip("no Cinematic layout row (no Edit Mode here)") end
			r:Require(not InCombatLockdown(), "out of a fight")
			if W().Page() ~= 1 then W().ShowPage(1) end
			r:Sleep(0.3)
			-- Each gryphon: shown, the game's own answer (its Hidden setting and whether it fits), and bar 1.
			local function Say(when)
				r:Log(("%s: switch %s, layout %s, EndCaps shown %s, bar 1 %s"):format(when, tostring(row.control.on),
					tostring(ns.db.editModeLayout), tostring(caps:IsShown()), tostring(Rect(_G.MainActionBar))))
				for name, cap in pairs({ left = left, right = right }) do
					local fits = cap:DoesFitOnScreen()
					r:Log(("  %s: shown %s, setting visible %s, fits %s, default spot %s, box %s"):format(name,
						tostring(cap:IsShown()), tostring(cap.isVisible), tostring(fits), tostring(cap:IsInDefaultPosition()),
						tostring(Rect(cap))))
				end
			end
			-- (One line whenever any of it changes: the active layout's name, bar 1's box, each gryphon's
			-- shown, Hidden setting and fit. Run q8982 read once at 0.6 s and saw the layout before's look.)
			local function Line()
				local parts = { "layout " .. tostring(ns.ActiveLayoutName and ns.ActiveLayoutName()),
					"bar1 " .. tostring(Rect(_G.MainActionBar)) }
				for _, pair in ipairs({ { "L", left }, { "R", right } }) do
					local cap = pair[2]
					parts[#parts + 1] = ("%s shown %s set %s fits %s"):format(pair[1], tostring(cap:IsShown()),
						tostring(cap.isVisible), tostring(cap:DoesFitOnScreen()))
				end
				return table.concat(parts, " | ")
			end
			local function Watch(seconds)
				local last, t0 = nil, GetTime()
				while GetTime() - t0 < seconds do
					local line = Line()
					if line ~= last then r:Log(("  +%.1fs %s"):format(GetTime() - t0, line)) last = line end
					r:Sleep(0.1)
				end
			end
			local startLeft, startRight = left:IsShown(), right:IsShown()
			Say("before")
			local was = row.control.on
			-- (On, off, on, off: the user's on then off, twice; ends as it was.)
			for i = 1, 4 do
				local rechecks = #ns.endCapRechecks
				Click(r, row.control, ("Cinematic layout %s"):format(row.control.on and "off" or "on"))
				Watch(4)
				Say(("after click %d, settled"):format(i))
				local changed = {}
				for n = rechecks + 1, #ns.endCapRechecks do changed[#changed + 1] = ns.endCapRechecks[n] end
				-- (Run q8cb5: each switch back to yours had the second look bring the left gryphon back:
				-- the bug, caught by Layouts.lua's RecheckEndCaps.)
				r:Log(("  the second look changed: %s"):format(#changed > 0 and table.concat(changed, ", ") or "nothing"))
				r:Verdict(left:IsShown() == right:IsShown(), ("both gryphons alike (left %s, right %s)")
					:format(tostring(left:IsShown()), tostring(right:IsShown())))
				for name, cap in pairs({ left = left, right = right }) do
					local want = _G.EditModeManagerFrame:IsEditModeActive() or (cap.isVisible and cap:DoesFitOnScreen())
					r:Verdict(cap:IsShown() == (want and true or false), ("%s gryphon as the game would have it now (shown %s, want %s)")
						:format(name, tostring(cap:IsShown()), tostring(want)))
				end
				r:Shot(("Cinematic layout %s: bar 1's gryphons"):format(row.control.on and "on" or "off"))
			end
			r:Verdict(row.control.on == was, "the switch back as it was (" .. tostring(was) .. ")")
			r:Verdict(left:IsShown() == startLeft and right:IsShown() == startRight,
				("the gryphons back as they were (left %s, right %s)"):format(tostring(left:IsShown()), tostring(right:IsShown())))
		end },
		-- (The user 2026-12-08: "is it necessary to reload when turning on
		-- cinematic layout? ... when i toggle it it seems all is good". Probe:
		-- what the box asks after each click, and whether Edit Mode applies a
		-- layout saved this session without a reload. Rule
		-- forever.editmode.new-layout-needs-reload says no, from the PRD alone
		-- (2026-11-04); here every frame of the layout is read. A scratch copy
		-- of the layout on now, bar 1 moved 60 up, is made, switched to, read,
		-- then switched back and deleted, so yours are untouched.)
		-- (The user 2026-12-09: "no cinematic layout > letterbox fades in combat, cinematic layout > letterbox
		-- stays up always". With the Letterbox on, the layout switch writes its Show in row Always: on with
		-- it, the default Out of fights without. Clicked twice, ending as it was; the Letterbox too.)
		{ key = "lbfights", title = "Cinematic layout: the letterbox up through fights with it, fading in fights without",
			handsOff = true, run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			local row, lb = Row("layout"), Row("letterbox")
			if not (row and lb) then return r:Skip("no Cinematic layout or Letterbox row on this client") end
			r:Require(not InCombatLockdown(), "out of a fight")
			if W().Page() ~= 1 then W().ShowPage(1) end
			r:Sleep(0.3)
			local lbWas = lb.control.on
			-- (Already on: Always as you had it, maybe 2026-12-08's for everyone, so only logged.)
			local say = ("(layout %s, Always %s)"):format(tostring(row.control.on), tostring(ns.db.letterboxAlways))
			if lbWas then
				r:Log("Letterbox on already " .. say)
			else
				Click(r, lb.control, "Letterbox on")
				r:Verdict(ns.db.letterboxAlways == (row.control.on == true), ("Letterbox on: Always as the layout has it "
					.. "(layout %s, Always %s)"):format(tostring(row.control.on), tostring(ns.db.letterboxAlways)))
			end
			local was = row.control.on
			for i = 1, 2 do
				Click(r, row.control, ("Cinematic layout %s"):format(row.control.on and "off" or "on"))
				r:Sleep(0.6)
				local on = row.control.on == true
				r:Verdict(ns.db.letterboxAlways == on, ("click %d, layout %s: %s (Always %s)"):format(i, tostring(on),
					on and "the letterbox up through fights" or "the letterbox fades in fights",
					tostring(ns.db.letterboxAlways)))
			end
			r:Verdict(row.control.on == was, "the switch back as it was (" .. tostring(was) .. ")")
			if not lbWas then Click(r, lb.control, "Letterbox off again") end
		end },
		-- (The window doesn't turn Text on You on, the user 2026-12-13; v2.1.49 to v2.1.55 did with both on.)
		{ key = "selftext", title = "Cinematic layout + Shoulder Cam leave Text on You off; an old version's goes with them, yours stays",
			handsOff = true, run = function(r)
			if ns.isRetail then return r:Skip("retail: no Text on You") end
			local w = Window()
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			local row, sh = Row("layout"), Row("shoulder")
			if not (row and sh) then return r:Skip("no Cinematic layout or Shoulder Cam row") end
			r:Require(not InCombatLockdown(), "out of a fight")
			r:Require(ns.db.shoulderCamNoticed == true, "the Shoulder Cam agreed to (its switch asks otherwise)")
			if W().Page() ~= 1 then W().ShowPage(1) end
			r:Sleep(0.3)
			local was, shWas, textWas, markWas = row.control.on, sh.control.on, ns.db.selfTextStyle, ns.db.welcomeSelfTextOn
			local whereWas = ns.db.welcomeSelfTextProfile
			local function Say(what)
				return ("%s (layout %s, Shoulder Cam %s, Text on You %s, the window's mark %s)"):format(what,
					tostring(row.control.on), tostring(sh.control.on), tostring(ns.db.selfTextStyle),
					tostring(ns.db.welcomeSelfTextOn))
			end
			local function Set(control, on, what)
				if (control.on == true) ~= on then Click(r, control, what) r:Sleep(0.6) end
			end
			-- Start from both off, Text on You off and not marked.
			Set(row.control, false, "Cinematic layout off")
			Set(sh.control, false, "Shoulder Cam off")
			ns.db.selfTextStyle, ns.db.welcomeSelfTextOn = false, nil
			ns.RefreshSelfTextStyle()
			Set(row.control, true, "Cinematic layout on")
			r:Verdict(ns.db.selfTextStyle == false, Say("layout alone: Text on You stays off"))
			Set(sh.control, true, "Shoulder Cam on")
			r:Verdict(ns.db.selfTextStyle == false and ns.db.welcomeSelfTextOn == nil, Say("both on: Text on You stays off"))
			-- On and marked, as an old version's window saved it: off with either switch.
			ns.db.selfTextStyle, ns.db.welcomeSelfTextOn, ns.db.welcomeSelfTextProfile = true, true, ns.ActiveProfile()
			ns.RefreshSelfTextStyle()
			Set(sh.control, false, "Shoulder Cam off")
			r:Verdict(ns.db.selfTextStyle == false and ns.db.welcomeSelfTextOn == nil,
				Say("Shoulder Cam off: an old version's Text on You off"))
			Set(sh.control, true, "Shoulder Cam on")
			r:Verdict(ns.db.selfTextStyle == false, Say("both on again: it stays off"))
			Set(row.control, false, "Cinematic layout off")
			-- Yours: turned on with the pair off, the pair's on and off leave it on.
			ns.db.selfTextStyle = true
			ns.RefreshSelfTextStyle()
			Set(row.control, true, "Cinematic layout on")
			r:Verdict(ns.db.welcomeSelfTextOn == nil, Say("yours: the pair on marks nothing"))
			Set(row.control, false, "Cinematic layout off")
			r:Verdict(ns.db.selfTextStyle == true, Say("yours: the pair off leaves it on"))
			-- Back as it was.
			Set(row.control, was == true, "Cinematic layout back")
			Set(sh.control, shWas == true, "Shoulder Cam back")
			ns.db.selfTextStyle, ns.db.welcomeSelfTextOn, ns.db.welcomeSelfTextProfile = textWas, markWas, whereWas
			ns.RefreshSelfTextStyle()
			r:Verdict(row.control.on == was and sh.control.on == shWas, Say("both switches back as they were"))
		end },
		{ key = "reloadwhy", title = "Cinematic layout: what asks for a reload, and does a new layout apply without one", handsOff = true,
			run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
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
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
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
		-- (The user 2026-12-08, after nolayout said "applies": "i think there
		-- is still a reason to reload. look at xp bar". nolayout compared
		-- anchors only (the XP bar's width is a setting) and logged 6 of 11
		-- differences. Here every Edit Mode frame's box, its settings and the
		-- XP bars' whole tree, made fresh with no reload, then the same
		-- layout after a real reload: what the reload changes.)
		{ key = "reloaddiff", title = "Cinematic layout made fresh: every frame and the XP bar, then Reload", run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			local row = Row("layout")
			if not row then return r:Skip("no Cinematic layout row (no Edit Mode here)") end
			if ns.noRealLayout then return r:Skip("offline: no real Edit Mode") end
			r:Require(not InCombatLockdown(), "out of a fight")
			if W().Page() ~= 1 then W().ShowPage(1) end
			local was = row.control.on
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
			if count >= (consts and consts.EditModeMaxLayoutsPerType or 5) then
				return r:Skip(("%d account layouts, the most: no room to make %s again"):format(count, name))
			end
			-- Yours set aside, so the switch makes it fresh (as for a new player).
			Click(r, row.control, "Cinematic layout off")
			Settle(r, "off")
			r:Keep("noLayout", { name = name })
			Rename(name, name .. KEPT_SUFFIX)
			r:Sleep(0.3)
			r:Verdict(ns.LayoutState(name) == nil, ("no layout named %s now"):format(name))
			-- (With CineMode ON, as you play: q809b ran it off and the XP bar
			-- came out right; Auto-hide UI shrinks the faded bars then.)
			CineMode(r, true)
			-- (The XP bar watched from the click: every resize or move, who did it.)
			XpHook()
			xpWatch.run, xpWatch.began, xpWatch.lines = r, GetTime(), 0
			Click(r, row.control, "Cinematic layout on, no layout made yet")
			local now = Settle(r, "on, made fresh")
			r:Verdict(now == name and ns.LayoutMadeNow(name), ("on %s, made this session (want %s)"):format(tostring(now), name))
			r:Sleep(1)
			local made = Snapshot()
			r:Log("XP bar now: " .. XpLine())
			r:Shot("made fresh, no reload: the XP bar")
			-- (It fixed itself "after a while" for the user: 30 s watched, each change logged.)
			XpWatchFor(r, 30)
			local later = Snapshot()
			Diff(r, "made, at once", made, "30 s later", later)
			r:Shot("made fresh, 30 s later: the XP bar")
			-- CineMode off: the UI back as you'd see it, compared after the reload.
			CineMode(r, false)
			r:Sleep(3)
			xpWatch.run = nil
			local back = Snapshot()
			r:Log("XP bar, CineMode off again: " .. XpLine())
			r:Shot("made fresh, CineMode off again: the XP bar")
			CinematicDB.welcomeWinReloadSnap = { made = made, later = later, back = back, name = name, was = was }
			-- (Your layout stays aside over the reload; the next step names it back.)
			r:WaitFor("Click Reload: the same layout is read again after a reload, then compared",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		-- (The user 2026-12-08, after q809b and q3754 found the XP bar right:
		-- "i think you need to reset everything to see this happen". You do
		-- Reset addon yourself (the test never wipes your settings); this
		-- clicks nothing: it reads the layout and the XP bar as the reset and
		-- the welcome window left them, watches 20 s, then your Reload click,
		-- and reloaddiff2 compares. Queue: resetdiff reloaddiff2.)
		-- (The user 2026-12-08: "make the test reset everything it keeps
		-- breaking". q3a0b stopped: the queue's own /reload after the hand
		-- reset ended the reset's session. Here the test does Reset addon on
		-- your click (as Dev/ResetCvarsTest.lua: its reload held back, this
		-- run's log carried over), then the Reload button; resetdiff picks up
		-- in the reset's own session. Your settings are NOT put back after.)
		{ key = "reset", title = "Reset addon (wipes your settings, profiles and Cinematic's layouts), then Reload",
			run = function(r)
			if ns.noRealLayout then return r:Skip("offline: no real reset") end
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first.", { events = { "PLAYER_REGEN_ENABLED" } })
			end
			r:WaitFor("Reset addon wipes ALL your Cinematic settings, profiles and its Edit Mode layouts (not put back "
				.. "after). Click Reset addon to go on, or Stop.", { buttons = { "Reset addon" } })
			local old = CinematicDB
			local Reload = ns.Reload
			ns.Reload = function() end -- (the kit's Reload button below does it)
			local ok, err = pcall(ns.ResetAddon)
			ns.Reload = Reload
			if CinematicDB == old then return r:Abort("the reset didn't run: " .. tostring(err)) end
			if type(CinematicDB) ~= "table" then CinematicDB = { resetKept = true } end
			-- (This run's log over the reset, so the picked-up run keeps it.)
			for _, suffix in ipairs({ "Log", "PrevLog" }) do CinematicDB["welcomeWinTest" .. suffix] = old["welcomeWinTest" .. suffix] end
			-- (An undo record too: the kit picks a run up after a reload only
			-- with one (TestKit.lua's login), qb3ed was cut off without it.
			-- Empty, marked afterReset: nothing of before the reset put back.)
			CinematicDB.welcomeWinTestUndo = { extra = { afterReset = true } }
			r:Verdict(ok, "Reset addon ran: " .. tostring(err or "no error"))
			local left = {}
			for _, l in ipairs(C_EditMode.GetLayouts().layouts) do left[#left + 1] = tostring(l.layoutName) end
			r:Log("Edit Mode layouts left: " .. (#left > 0 and table.concat(left, ", ") or "none") .. "; on "
				.. tostring(ns.ActiveLayoutName()))
			r:WaitFor("Click Reload. Then leave the welcome window as it comes up: the test reads it.",
				{ buttons = { { kind = "reload" } } })
		end },
		{ key = "resetdiff", title = "after your Reset addon: the XP bar as it is, then Cinematic layout on, then Reload", run = function(r)
			if ns.noRealLayout then return r:Skip("offline: no real Edit Mode") end
			-- (Only right after your reset: qfc09 measured a normal session,
			-- the queue's note not seen. ns.newInstall: Reset addon's this
			-- session, Core.lua.)
			if not ns.newInstall then
				return r:Abort("no Reset addon this session: queue it with the reset step first (reset resetdiff reloaddiff2)")
			end
			local name = ns.ActiveLayoutName()
			local w = Window()
			r:Log(("as it is: on %s, made this session %s, layoutPending %s, editModeLayout %s, profile %s, chosen %s, "
				.. "welcome window shown %s, CineMode %s, reasons: %s"):format(tostring(name),
				tostring(ns.LayoutMadeNow(name or "")), tostring(ns.chardb.layoutPending), tostring(ns.db.editModeLayout),
				tostring(ns.ActiveProfile and ns.ActiveProfile()), tostring(ns.ProfileChosen and ns.ProfileChosen()),
				tostring(w and w:IsShown()), tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(ns.ReloadReasons())))
			local layouts = {}
			for _, l in ipairs(C_EditMode.GetLayouts().layouts) do layouts[#layouts + 1] = tostring(l.layoutName) end
			r:Log("saved layouts: " .. table.concat(layouts, ", "))
			r:Log("XP bar now: " .. XpLine())
			r:Log("Utility viewer now: " .. UtilLine())
			r:Log("centre stack now: " .. StackLine())
			XpHook()
			xpWatch.run, xpWatch.began, xpWatch.lines = r, GetTime(), 0
			local asis = Snapshot()
			r:Shot("after your reset, as it is: the XP bar")
			XpWatchFor(r, 20)
			xpWatch.run = nil
			local later = Snapshot()
			Diff(r, "as it is", asis, "20 s later", later)
			r:Shot("after your reset, 20 s later: the XP bar")
			-- (q7e9f: the window didn't come up after the reset, so Cinematic
			-- layout was never switched on and the XP bar stayed right. Here
			-- the test opens it and switches the layout on, as a new player.)
			local made, madeLater, toggled
			if not (w and w:IsShown()) then
				ns.WelcomeForever.Show()
				r:Sleep(0.5)
				w = Window()
			end
			local row = Row("layout")
			if not (w and w:IsShown() and row) then
				r:Fail(("no welcome window or Cinematic layout row (window %s, row %s)"):format(
					tostring(w and w:IsShown()), tostring(row ~= nil)))
			else
				if W().Page() ~= 1 then W().ShowPage(1) end
				r:Log(("Cinematic layout row: on %s"):format(tostring(row.control.on)))
				if row.control.on then
					Click(r, row.control, "Cinematic layout off first")
					Settle(r, "off")
				end
				xpWatch.run, xpWatch.began, xpWatch.lines = r, GetTime(), 0
				Click(r, row.control, "Cinematic layout on, right after the reset")
				r:Log("Utility viewer at the click: " .. UtilLine())
				local now = Settle(r, "on after the reset")
				r:Sleep(1)
				made = Snapshot()
				r:Log("Utility viewer 1 s after: " .. UtilLine())
				r:Log("centre stack 1 s after: " .. StackLine())
				-- (q86d2: the rested fill kept the old 761 width, past the bar's
				-- end; Layouts.lua's ResizeContainerBars hook redraws it.)
				for _, key in ipairs({ "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }) do
					local c = _G[key]
					for _, bar in pairs(c and c.bars or {}) do
						local fill = bar.ExhaustionLevelFillBar
						if fill and bar.ExhaustionTick then
							local fw, bw = fill:GetWidth() or 0, bar:GetWidth() or 0
							r:Verdict(fw <= bw + 1, ("%s XP bar: rested fill %.1f wide, bar %.1f (shown %s)"):format(key, fw, bw,
								tostring(fill:IsShown())))
						end
					end
				end
				r:Log(("on %s, made this session %s; XP bar now: %s"):format(tostring(now),
					tostring(ns.LayoutMadeNow(now or "")), XpLine()))
				r:Shot("after your reset, Cinematic layout on: the XP bar")
				XpWatchFor(r, 30)
				xpWatch.run = nil
				madeLater = Snapshot()
				Diff(r, "layout on, at once", made, "30 s later", madeLater)
				r:Shot("after your reset, Cinematic layout on, 30 s later: the XP bar")
				name = now
				-- A candidate fix, measured against the reload: the Cooldown
				-- Manager's own setting off and on. Its change comes back as the
				-- CVAR_UPDATE event (CvarUtil.lua), so the viewers hide and show
				-- from the game's own handler, and OnShow lays them out again
				-- (CooldownViewer.lua), not from Cinematic's code.
				if GetCVar("cooldownViewerEnabled") == "1" then
					xpWatch.run, xpWatch.began, xpWatch.lines = r, GetTime(), 0
					SetCVar("cooldownViewerEnabled", "0")
					r:Log("cooldownViewerEnabled 0: " .. UtilLine())
					SetCVar("cooldownViewerEnabled", "1")
					r:Log("cooldownViewerEnabled 1 again: " .. UtilLine())
					r:Sleep(1)
					xpWatch.run = nil
					r:Log("1 s after: " .. UtilLine())
					r:Log("centre stack after the toggle: " .. StackLine())
					local v = _G.UtilityCooldownViewer
					local said = {}
					for _, key in ipairs({ "oldGridSettings", "isEditing", "itemFramePool", "RefreshLayout", "alwaysUpdateLayout" }) do
						local ok, secure, by = pcall(issecurevariable, v, key)
						said[#said + 1] = ("%s %s%s"):format(key, ok and tostring(secure) or "?", by and (" by " .. tostring(by)) or "")
					end
					r:Log("UtilityCooldownViewer fields secure after the toggle: " .. table.concat(said, ", "))
					toggled = Snapshot()
					Diff(r, "layout on, 30 s later", madeLater, "cooldown setting off and on", toggled)
					r:Shot("after your reset, Cinematic layout on, the Cooldown Manager's setting off and on")
				else
					r:Log("cooldownViewerEnabled is " .. tostring(GetCVar("cooldownViewerEnabled")) .. ": the toggle left out")
				end
			end
			CinematicDB.welcomeWinReloadSnap = { asis = later, made = made, madeLater = madeLater, toggled = toggled,
				name = name, afterReset = true, windowOpen = (Window() and Window():IsShown()) and true or false }
			r:WaitFor("Click Reload: the same layout is read again after a reload, then compared",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "reloaddiff2", title = "after the Reload: what changed, then a plain switch, yours back", handsOff = true,
			run = function(r)
			local snap = CinematicDB.welcomeWinReloadSnap
			if ns.noRealLayout then return r:Skip("offline: no real Edit Mode") end
			-- (After resetdiff: the state your reset left, against after the reload.)
			if type(snap) == "table" and type(snap.asis) == "table" then
				r:Sleep(2) -- (Cinematic's own layout pass after login)
				r:Log(("after the reload: on %s (was %s), layoutPending %s"):format(tostring(ns.ActiveLayoutName()),
					tostring(snap.name), tostring(ns.chardb.layoutPending)))
				r:Log("XP bar now: " .. XpLine())
				-- (The user 2026-12-08: open at the reload, the welcome window
				-- comes back after it. q5047: it didn't, not even built;
				-- Welcome.lua now marks it at ReloadUI. The watcher shows it 1 s
				-- after login, the 2 s above.)
				-- (qff16: built but not shown: the kit closes every window as the
				-- step starts, Escape's list, after the watcher showed it. So
				-- when it was shown, read from the window itself.)
				local back, at = Window(), W().ShownAt and W().ShownAt()
				r:Verdict(snap.windowOpen == false or at ~= nil,
					("the welcome window, open at the reload (%s), is back after it: shown %s (now shown %s, "
					.. "the kit closes windows as a step starts)"):format(tostring(snap.windowOpen),
					at and ("%.1f s ago"):format(GetTime() - at) or "never since the reload", tostring(back and back:IsShown())))
				r:Log("Utility viewer after the reload: " .. UtilLine())
				r:Log("centre stack after the reload: " .. StackLine())
				r:Shot("after the reload: the XP bar")
				local reloaded = Snapshot()
				if type(snap.toggled) == "table" then
					-- (q6a8b: the toggle lays the viewers out again from the game's
					-- own handler, fields secure, and gets the same 58x30: not a
					-- stale layout, so no fix. Logged, not a verdict.)
					local t = Diff(r, "layout on, cooldown setting off and on", snap.toggled, "after reload", reloaded)
					r:Log(("the Cooldown Manager's setting off and on after the switch: %d box(es) differ from after a reload"):format(t))
				end
				if type(snap.made) == "table" then
					OnlyUtilityRow(r, "layout on after the reset, against after the reload", snap.made, reloaded)
				end
				if type(snap.made) == "table" then
					local n = Diff(r, "layout on after the reset", snap.made, "after reload", reloaded)
					r:Log(("ANSWER (layout on after a reset, at once): %s"):format(n == 0 and "the same as after a reload"
						or (n .. " box(es) differ: the reload changes them")))
					local m = Diff(r, "layout on after the reset, 30 s later", snap.madeLater, "after reload", reloaded)
					r:Log(("ANSWER (layout on after a reset, 30 s later): %s"):format(m == 0 and "the same as after a reload"
						or (m .. " box(es) differ: the reload changes them")))
				else
					local n = Diff(r, "after your reset", snap.asis, "after reload", reloaded)
					r:Log(("ANSWER (after a reset, layout not switched): %s"):format(n == 0 and "the same as after a reload"
						or (n .. " box(es) differ: the reload changes them")))
				end
				CinematicDB.welcomeWinReloadSnap = nil
				return
			end
			if type(snap) ~= "table" or type(snap.made) ~= "table" then return r:Skip("no snapshot (reloaddiff didn't run)") end
			r:Require(not InCombatLockdown(), "out of a fight")
			local name = snap.name
			r:Sleep(2) -- (Cinematic's own layout pass after login)
			r:Log(("after the reload: on %s (want %s), made this session %s, layoutPending %s"):format(
				tostring(ns.ActiveLayoutName()), name, tostring(ns.LayoutMadeNow(name)), tostring(ns.chardb.layoutPending)))
			local bar = _G.MainStatusTrackingBarContainer
			r:Log(("XP bar container: %s"):format(bar and Rect(bar) or "none"))
			local reloaded = Snapshot()
			r:Shot("after the reload: the XP bar")
			local n = Diff(r, "made, at once", snap.made, "after reload", reloaded)
			r:Log(("ANSWER (new layout, at once): %s"):format(n == 0 and "the same as after a reload"
				or (n .. " box(es) differ from after a reload")))
			if type(snap.back) == "table" then
				local m = Diff(r, "made in CineMode, then CineMode off", snap.back, "after reload", reloaded)
				r:Log(("ANSWER (new layout made in CineMode, UI back): %s"):format(m == 0 and "the same as after a reload"
					or (m .. " box(es) differ from after a reload")))
			end
			-- A plain switch: off and on again, the layout loaded at login.
			if not (Window() and Window():IsShown()) then
				ns.HandleSlash("welcome demo")
				r:Sleep(0.5)
			end
			local row = Row("layout")
			if not row then return r:Fail("no Cinematic layout row after the reload") end
			if W().Page() ~= 1 then W().ShowPage(1) end
			if row.control.on then
				Click(r, row.control, "Cinematic layout off")
				Settle(r, "off")
				CineMode(r, true)
				XpHook()
				xpWatch.run, xpWatch.began, xpWatch.lines = r, GetTime(), 0
				Click(r, row.control, "Cinematic layout on")
				Settle(r, "on again")
				r:Sleep(1)
				CineMode(r, false)
				r:Sleep(3)
				xpWatch.run = nil
				local m = Diff(r, "after reload", reloaded, "switched off and on", Snapshot())
				r:Log(("ANSWER (plain switch): %s"):format(m == 0 and "the same: no reload needed"
					or (m .. " box(es) differ: a plain switch needs one too")))
				r:Shot("switched off and on: the XP bar")
				-- Yours back: off, the made one deleted, yours named back, on.
				Click(r, row.control, "Cinematic layout off")
				Settle(r, "off")
			end
			if Rename(name .. KEPT_SUFFIX, name, name) then
				r:Keep("noLayout", false)
				r:Log("yours named back, the made one deleted")
			end
			r:Sleep(0.3)
			r:Verdict(ns.LayoutState(name .. KEPT_SUFFIX) == nil and ns.LayoutState(name) ~= nil,
				("yours is %s again"):format(name))
			if snap.was and not row.control.on then
				Click(r, row.control, "Cinematic layout on, yours")
				Settle(r, "on, yours")
			end
			CinematicDB.welcomeWinReloadSnap = nil
			r:Verdict(row.control.on == (snap.was and true or false), "the switch back as it was")
			r:Log("(yours counts as made this session now: Reload once after the queue)")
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
		-- (The layout saved in Edit Mode before 2026-12-13 has the centre stack level with the pet bar: made
		-- again from the code, as its Regenerate does, then one Reload. Already there: no reload. For the
		-- portrait step after it. It undoes Edit Mode changes to that layout: the user's yes, 2026-12-13.)
		{ key = "remake", title = "your Cinematic layout made again, its centre stack over the pet bar", run = function(r)
			if ns.noRealLayout then return r:Skip("offline: no Edit Mode") end
			if not (C_EditMode and C_EditMode.GetLayouts and ns.LayoutKey) or ns.isRetail then
				return r:Skip("no Cinematic layout on this client")
			end
			r:Require(not InCombatLockdown(), "out of a fight")
			local function Up()
				for _, layout in ipairs(C_EditMode.GetLayouts().layouts) do
					if ns.LayoutKey(layout) == ns.LAYOUT_NAME then
						for _, system in ipairs(layout.systems or {}) do
							local a = system.anchorInfo
							if a and a.relativeTo == "MultiBarBottomLeft" and math.abs((a.offsetX or 0) - 141) < 1 then
								return a.offsetY, layout.layoutName
							end
						end
						return nil, layout.layoutName
					end
				end
			end
			local up, name = Up()
			r:Log(("the saved layout: %s, its centre stack %s over bar 2 (the code's %s)"):format(tostring(name), tostring(up),
				tostring(ns.LAYOUT_STACK_UP)))
			if up and math.abs(up - ns.LAYOUT_STACK_UP) < 1 then return r:Verdict(true, "made with the new height already") end
			r:Keep("layoutRemade", true) -- (an undo record: the kit picks a run up after a reload only with one)
			if not ns.RegenerateLayout(ns.LAYOUT_NAME) then return r:Abort("the layout couldn't be made again") end
			up, name = Up()
			r:Verdict(up and math.abs(up - ns.LAYOUT_STACK_UP) < 1, ("made again as %s: its centre stack %s over bar 2"):format(
				tostring(name), tostring(up)))
			if ns.MODULES_RELOAD_POPUP then ns.HidePopup(ns.MODULES_RELOAD_POPUP) end
			r:WaitFor("Reload, so Edit Mode takes the layout's new places", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		-- (The user's shot 2026-12-09: Cinematic layout with the Shoulder Cam
		-- brought the PRD up in fights next to your portrait. The Shoulder Cam's
		-- layouts now put your portrait down in fights and with an enemy
		-- targeted (not kept up while recovering); without it, back. Without
		-- the Cinematic layout, no PRD at all (the user's shot, later that
		-- day). Read through the frames' own rules, no fight needed.
		-- Since 2026-12-13 only with a PRD of your own (ns.OwnPrdOn): without
		-- one, the Cinematic layout's own and your portrait. The step checks
		-- whichever this character has; welcomeprdmatrix.lua has every state.)
		{ key = "portrait", title = "Cinematic layout + Shoulder Cam: your own PRD, else your portrait, in fights", handsOff = true,
			run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			if W().Page() ~= 1 then W().ShowPage(1) end
			r:Sleep(0.3)
			local layout, shoulder = Row("layout"), Row("shoulder")
			if not shoulder then return r:Skip("no Shoulder Cam row") end
			-- (Each written row's undo: putBack's portraitWas and r:Set.)
			r:Keep("portraitWas", { combat = ns.db.combatShow.player, enemy = ns.db.enemyShow.player })
			for _, key in ipairs({ "prHealthPlayer", "prPowerPlayer" }) do
				for _, s in ipairs({ "", "Calm", "Always", "LinkCalm", "LinkAlways" }) do r:Set(key .. s, ns.db[key .. s]) end
			end
			KeepLayout(r)
			ns.db.shoulderCamNoticed = true -- (agreed: no question; putBack puts yours back)
			local layoutWas, shoulderWas = layout and layout.control.on, shoulder.control.on
			local function Say(when)
				local db = ns.db
				r:Log(("%s: layout %s, shoulder %s, editModeLayout %s; in fights portrait %s PRD %s; enemy targeted "
					.. "portrait %s; kept up %s/%s"):format(when, tostring(layout and layout.control.on),
					tostring(shoulder.control.on), tostring(db.editModeLayout), tostring(ns.IsCombatShowOn("player")),
					tostring(ns.IsCombatShowOn("prd")), tostring(ns.IsEnemyShowOn("player")),
					tostring(db.prHealthPlayer), tostring(db.prPowerPlayer)))
			end
			local function Down(what)
				r:Verdict(ns.IsCombatShowOn("prd") and not ns.IsCombatShowOn("player"),
					what .. ": fights bring up the PRD, not your portrait")
				r:Verdict(not ns.IsEnemyShowOn("player"), what .. ": an enemy targeted doesn't bring up your portrait")
				r:Verdict(ns.db.prHealthPlayer == 0 and ns.db.prPowerPlayer == 0,
					what .. ": your portrait not kept up while you recover")
			end
			local function Up(what)
				r:Verdict(ns.IsCombatShowOn("player"), what .. ": fights bring up your portrait")
				r:Verdict(ns.db.prHealthPlayer == 1 and ns.db.prPowerPlayer == 1,
					what .. ": your portrait kept up while you recover")
			end
			Say("before")
			if shoulder.control.on then Click(r, shoulder.control, "Shoulder Cam off first") end
			local ownPrd = ns.OwnPrdOn() -- (after the pair's off: one our profile turned on is off again)
			r:Log(("the PRD your own: %s (nameplateShowSelf %s)"):format(tostring(ownPrd), tostring(GetCVar("nameplateShowSelf"))))
			if layout and not layout.control.on then Click(r, layout.control, "Cinematic layout on") end
			r:Sleep(0.3)
			Say("layout alone")
			if layout then Up("Cinematic layout alone") end
			Click(r, shoulder.control, "Shoulder Cam on")
			r:Sleep(0.3)
			Say("with the Shoulder Cam")
			r:Verdict(shoulder.control.on and ns.db.shoulderCam == true, "the Shoulder Cam on, no question (agreed)")
			-- (No Cinematic layout, no PRD: your portrait, Shoulder Cam or not.
			-- The user's shot 2026-12-09: "with no cinematic layout we should not turn on PRD".)
			local function NoPrd(what)
				-- (Its fight row is on by default: nothing to show with the PRD off.)
				r:Verdict(ns.db.prdOn ~= true, what .. ": the PRD not turned on (prdOn " .. tostring(ns.db.prdOn) .. ")")
				r:Verdict(ns.db.shoulderCamFrames == false, what .. ": Frames follow you off")
				Up(what)
			end
			if not layout then
				NoPrd("Shoulder Cam (your own layout)")
			elseif ownPrd then
				Down("Cinematic layout + Shoulder Cam, your own PRD")
			else
				local what = "Cinematic layout + Shoulder Cam, no PRD of yours"
				Up(what)
				r:Verdict(ns.db.prdOn ~= true and GetCVar("nameplateShowSelf") ~= "1", what .. ": the PRD not turned on")
				r:Verdict(ns.db.editModeLayout ~= "Shoulder Cam", what .. ": not the Shoulder Cam's Edit Mode layout ("
					.. tostring(ns.db.editModeLayout) .. ")")
				r:Verdict(ns.db.shoulderCamFrames == true, what .. ": Frames follow you on")
				-- (How it looks: the window closed, the Edit Mode switch settled, where the sliding frames
				-- sit in Retail Inspired's spots, on the screen and off each other.)
				w:Hide()
				r:Sleep(5)
				-- (The frames slid over with you, or there's nothing to judge: q75bc ran in Ironforge, the
				-- Shoulder Cam not over there, every frame at its own place.)
				if not ns.noRealLayout and ns.ShoulderFollowDebug then
					r:NeedsOn("the Shoulder Cam", function()
						local _, shift = ns.ShoulderFollowDebug()
						return math.abs(shift or 0) > 20, "the frames haven't slid over"
					end)
					r:Sleep(1)
				end
				local boxes = {}
				for _, name in ipairs({ "PlayerCastingBarFrame", "EssentialCooldownViewer", "UtilityCooldownViewer",
					"SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame", "MultiBarBottomLeft",
					"PetActionBar", "StanceBar", "PlayerFrame", "PersonalResourceDisplayFrame" }) do
					local f = _G[name]
					local ok, l, b, wide, tall = pcall(function() return f:GetRect() end)
					if ok and l then
						local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
						local box = { l * s, b * s, (l + wide) * s, (b + tall) * s }
						r:Log(("%s: shown %s, %.0f-%.0f across, %.0f-%.0f up"):format(name, tostring(f:IsShown()),
							box[1], box[3], box[2], box[4]))
						if f:IsShown() then boxes[#boxes + 1] = { name, box } end
					else
						r:Log(name .. ": no place read")
					end
				end
				-- (The sliding frames come down no further than the pet or stance bar's top, run q19e3:
				-- they came to bar 2's, under it.)
				local slides = { PlayerCastingBarFrame = true, EssentialCooldownViewer = true, UtilityCooldownViewer = true,
					SwingTimerMainHandFrame = true, SwingTimerOffHandFrame = true, SwingTimerRangedFrame = true }
				local small = false
				for _, bar in ipairs(boxes) do
					if bar[1] == "PetActionBar" or bar[1] == "StanceBar" then
						small = true
						local under = {}
						for _, f in ipairs(boxes) do
							if slides[f[1]] and f[2][2] < bar[2][4] - 1 then under[#under + 1] = f[1] end
						end
						r:Verdict(#under == 0, ("%s: every sliding frame above %s's top (%.0f)%s"):format(what, bar[1],
							bar[2][4], #under > 0 and (": not " .. table.concat(under, ", ")) or ""))
					end
				end
				if not small then r:Log("no pet or stance bar shown: nothing to check the sliding frames against") end
				local wide, tall = UIParent:GetWidth(), UIParent:GetHeight()
				for i, a in ipairs(boxes) do
					local p = a[2]
					r:Verdict(p[1] >= -1 and p[2] >= -1 and p[3] <= wide + 1 and p[4] <= tall + 1, what .. ": " .. a[1]
						.. " on the screen")
					for j = i + 1, #boxes do
						local q = boxes[j][2]
						if p[1] < q[3] - 1 and q[1] < p[3] - 1 and p[2] < q[4] - 1 and q[2] < p[4] - 1 then
							r:Log(("over each other: %s and %s"):format(a[1], boxes[j][1]))
						end
					end
				end
				if ns.ShoulderFollowDebug then
					local lines, shift, mirror = ns.ShoulderFollowDebug()
					r:Log(("follower: shift %.1f mirror %.2f, %d followed"):format(shift or 0, mirror or 0, #lines))
					for _, line in ipairs(lines) do r:Log("  " .. line) end
				end
				r:Shot(what .. ": your screen")
				w = OpenWindow(r)
				if not w then return end
				if W().Page() ~= 1 then W().ShowPage(1) end
				r:Sleep(0.3)
				layout, shoulder = Row("layout"), Row("shoulder")
			end
			if layout then
				Click(r, layout.control, "Cinematic layout off")
				r:Sleep(0.3)
				Say("your own + Shoulder Cam")
				NoPrd("your own layout + Shoulder Cam")
				Click(r, layout.control, "Cinematic layout on again")
				r:Sleep(0.3)
			end
			Click(r, shoulder.control, "Shoulder Cam off")
			r:Sleep(0.3)
			Say("Shoulder Cam off")
			Up("Shoulder Cam off again")
			-- (Back as you had them.)
			if layout and layout.control.on ~= layoutWas then Click(r, layout.control, "Cinematic layout back") end
			if shoulder.control.on ~= shoulderWas then Click(r, shoulder.control, "Shoulder Cam back") end
			r:Sleep(0.3)
			Say("after")
			r:Verdict((not layout or layout.control.on == layoutWas) and shoulder.control.on == shoulderWas,
				"both switches back as they were")
		end },
		-- Retail, the user 2026-12-10: Cinematic layout on with the Shoulder Cam put the PRD at
		-- the screen's left edge, back under you after a cast. Where the PRD and the cast bar
		-- are, and how Frames follow you keeps them, every 0.5 s for 3 s after the click, then
		-- after one cast. Window closed for the cast (the user cast with it closed).
		{ key = "prdplace", title = "Cinematic layout + Shoulder Cam: where the PRD goes, before and after a cast",
			run = function(r)
			-- (Retail only: elsewhere the PRD lines up under the cast bar from the start, as
			-- before 78df936d, the user 2026-12-10 (checkup). Offline: no cast to wait for, the
			-- step never ended; shoulderfollowmatrix's prd-cast-gate covers it there.)
			if ns.noRealLayout then return r:Skip("offline: no spell to cast") end
			if not ns.isRetail then return r:Skip("retail only: the cast bar placed late is retail's") end
			if not ns.OwnPrdOn() then return r:Skip("no PRD of your own: the pair leaves it off") end
			local w = Window()
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			if W().Page() ~= 1 then W().ShowPage(1) end
			r:Sleep(0.3)
			local layout, shoulder = Row("layout"), Row("shoulder")
			if not (layout and shoulder) then return r:Skip("no Cinematic layout or Shoulder Cam row") end
			KeepFrames(r)
			for _, key in ipairs({ "prdOn", "shoulderCamFrames", "prHealthPlayer", "prPowerPlayer" }) do r:Set(key, ns.db[key]) end
			r:Keep("portraitWas", { combat = ns.db.combatShow.player, enemy = ns.db.enemyShow.player })
			ns.db.shoulderCamNoticed = true
			local layoutWas, shoulderWas = layout.control.on, shoulder.control.on
			local function Frame(name)
				local f = _G[name]
				if type(f) ~= "table" or not f.GetCenter then return name .. " none" end
				local x, y = f:GetCenter()
				local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
				local p, to, rp, px, py = f:GetPoint(1)
				return ("%s shown %s at %s,%s (from middle %s) point %s %s %s %s %s"):format(name, tostring(f:IsShown()),
					x and ("%.0f"):format(x * s) or "nil", y and ("%.0f"):format(y * s) or "nil",
					x and ("%.0f"):format(x * s - UIParent:GetWidth() / 2) or "nil", tostring(p),
					tostring(to and to.GetName and to:GetName()), tostring(rp), tostring(px), tostring(py))
			end
			local function Say(when)
				r:Log(("%s: layout %s shoulder %s prdOn %s nameplateShowSelf %s Frames follow %s FollowPRD %s FollowCast %s"):format(
					when, tostring(layout.control.on), tostring(shoulder.control.on), tostring(ns.db.prdOn),
					tostring(GetCVar("nameplateShowSelf")), tostring(ns.db.shoulderCamFrames),
					tostring(ns.db.shoulderCamFollowPRD), tostring(ns.db.shoulderCamFollowCast)))
				r:Log(when .. ": " .. Frame("PersonalResourceDisplayFrame"))
				r:Log(when .. ": " .. Frame("PlayerCastingBarFrame"))
				if ns.ShoulderFollowDebug then
					local lines, shift, mirror = ns.ShoulderFollowDebug()
					r:Log(("%s: follower shift %.1f mirror %.2f, %d followed"):format(when, shift or 0, mirror or 0, #lines))
					for _, line in ipairs(lines) do r:Log(when .. ":   " .. line) end
				end
			end
			Say("before")
			if layout.control.on then Click(r, layout.control, "Cinematic layout off first") end
			if not shoulder.control.on then Click(r, shoulder.control, "Shoulder Cam on") end
			r:Sleep(1)
			Say("Shoulder Cam, own layout")
			local prd = _G.PersonalResourceDisplayFrame
			local homeX = prd and select(1, prd:GetCenter())
			-- (q5797: the switch wasn't visible here, the window's state not logged. Said now, and
			-- the window opened again on page 1 if it went.)
			local function Where(when)
				local win = Window()
				local row = Row("layout")
				r:Log(("%s: window %s shown %s alpha %s page %s; layout row %s visible %s"):format(when,
					tostring(win ~= nil), tostring(win and win:IsShown()), tostring(win and win:GetAlpha()),
					tostring(W().Page()), tostring(row ~= nil), tostring(row and row.control:IsVisible())))
			end
			Where("before the layout click")
			if not (Window() and Window():IsShown()) then OpenWindow(r) end
			if W().Page() ~= 1 then W().ShowPage(1) r:Sleep(0.3) end
			layout = Row("layout")
			if not (layout and layout.control:IsVisible()) then
				Where("still no switch")
				return r:Fail("the Cinematic layout switch not visible with the window open on page 1")
			end
			Click(r, layout.control, "Cinematic layout on")
			for i = 1, 6 do
				r:Sleep(0.5)
				Say(("layout on +%.1fs"):format(i * 0.5))
			end
			Window():Hide()
			r:Sleep(1)
			Say("window closed")
			local before = prd and select(1, prd:GetCenter())
			r:WaitFor("Cast any spell once (window closed).", { events = { "UNIT_SPELLCAST_SUCCEEDED" },
				filter = function(_, unit) return unit == "player" end })
			r:Sleep(1)
			Say("after a cast")
			local after = prd and select(1, prd:GetCenter())
			r:Log(("PRD center x: own layout %s, window closed %s, after a cast %s"):format(tostring(homeX),
				tostring(before), tostring(after)))
			-- (Before a cast: its own place plus the slide, not under a cast bar the game hasn't
			-- placed (qe142: 1093 left, the screen's edge). After: under the cast bar.)
			local slide
			if ns.ShoulderFollowDebug then _, slide = ns.ShoulderFollowDebug() end
			local bar = _G.PlayerCastingBarFrame
			local barX = bar and select(1, bar:GetCenter())
			r:Verdict(homeX ~= nil and before ~= nil and slide ~= nil and math.abs(before - (homeX + slide)) < 20,
				("before a cast: the PRD at its own place slid with you (%s, want %s)"):format(tostring(before),
				tostring(homeX and slide and homeX + slide)))
			-- (After: still its own place, not under the bar: the user 2026-12-11, each frame
			-- from its own place. Till then it lined up under the bar.)
			r:Verdict(after ~= nil and before ~= nil and math.abs(after - before) < 20,
				("after a cast: the PRD still on its own place (%s, before %s; the bar %s)"):format(tostring(after),
				tostring(before), tostring(barX)))
			-- (Back as you had them.)
			w = OpenWindow(r)
			if w then
				if W().Page() ~= 1 then W().ShowPage(1) end
				r:Sleep(0.3)
				layout, shoulder = Row("layout"), Row("shoulder")
				if layout and layout.control.on ~= layoutWas then Click(r, layout.control, "Cinematic layout back") end
				if shoulder and shoulder.control.on ~= shoulderWas then Click(r, shoulder.control, "Shoulder Cam back") end
			end
		end },
		-- (ShowMe.lua's StartOrbit zoom: Auto Cams' demo goes out and back in
		-- as it turns, the user 2026-12-09. The distance read every 0.1 s.)
		{ key = "autocam", title = "Auto Cams' demo zooms out and back in as it turns", handsOff = true, run = function(r)
			if ns.noRealLayout then return r:Skip("offline: no camera to move") end
			local w = Window()
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			if W().Page() ~= 1 then
				local _, back = W().Buttons()
				Click(r, back, "Back")
				r:Sleep(0.3)
			end
			local row = Row("auto")
			local demo = row and row.play and row.play.demo
			if not demo then return r:Skip("no Auto Cams eye here") end
			local why = ns.ShowMeBlocked(demo, true)
			if why then return r:Skip("Auto Cams' demo can't play here: " .. tostring(why)) end
			local from = GetCameraZoom()
			local farthest = 15 * (tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1)
			local outward = from + 4 <= farthest
			local zoomSpeed = GetCVar("cameraZoomSpeed")
			Click(r, row.play, "Auto Cams' eye")
			if not Within(r, 2, function() return ns.ShowMeRunning(demo) end) then return r:Fail("didn't start") end
			local started = GetTime()
			local most, mostAt, turns, last, dir, shot = from, 0, 0, from, 0, false
			local trace = {}
			while ns.ShowMeRunning(demo) and GetTime() - started < 8 do
				local z = GetCameraZoom()
				local t = GetTime() - started
				trace[#trace + 1] = ("%.1f:%.2f"):format(t, z)
				if (outward and z > most) or (not outward and z < most) then most, mostAt = z, t end
				-- (A turn of direction: back the other way past 0.1 yd.)
				local step = z - last
				if math.abs(step) > 0.1 then
					local d = step > 0 and 1 or -1
					if dir ~= 0 and d ~= dir then turns = turns + 1 end
					dir, last = d, z
				end
				if not shot and t > 2.8 then
					shot = true
					r:Shot("Auto Cams' demo at its farthest", { behind = Window() })
				end
				r:Sleep(0.1)
			end
			r:Sleep(0.5)
			local back = GetCameraZoom()
			r:Log(("  from %.2f, farthest %.2f at %.1f s, back to %.2f; max %.1f, %s; turns %d; zoom speed %s -> %s, ended by %s"):format(
				from, most, mostAt, back, farthest, outward and "out" or "in", turns, tostring(zoomSpeed),
				tostring(GetCVar("cameraZoomSpeed")), tostring(ns.showMeEndedBy)))
			r:Log("  " .. table.concat(trace, " "))
			local reach = math.abs(most - from)
			r:Verdict(reach >= 3 and reach <= 5, ("it goes %s %.2f yards (4 asked)"):format(outward and "out" or "in", reach))
			r:Verdict(mostAt >= 2 and mostAt <= 4.5, ("its farthest near the middle (%.1f s of 6)"):format(mostAt))
			r:Verdict(math.abs(back - from) <= 0.3, ("back where it began (%.2f, began %.2f)"):format(back, from))
			r:Verdict(turns <= 1, ("one way, then back: %d turn(s) of direction"):format(turns))
			r:Verdict(GetCVar("cameraZoomSpeed") == zoomSpeed, "your zoom speed untouched")
		end },
		{ key = "close", title = "closed with every Vision off", handsOff = true, proven = "qa949: Visions left out, no box, Cinematic on", run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then w = OpenWindow(r) if not w then return end end
			if W().Page() ~= 2 then Click(r, (W().Buttons()), "Next") end
			r:Sleep(0.3)
			local wanted = ns.ModuleWanted("visions")
			-- (Quest Vision has no row and keeps the part: off for this step. A
			-- Vision switched here first, since the close decides Visions only
			-- then: the welcome audit 2026-12-09.)
			r:Set("questVision", false)
			local heal = Row("heal")
			if heal and not heal.control.on then Click(r, heal.control, "heal on (so a Vision is switched here)") end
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
