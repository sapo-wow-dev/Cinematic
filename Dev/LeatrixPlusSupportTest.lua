-- Leatrix Plus's ready recipe (Tools/addon-kit/addons/Leatrix_Plus.md) and
-- /cine debug leatrix (dev copy only; ledger Tools/tests/leatrix-plus.md): a
-- player's report (2026-12-13) that with its Enhance XP bar on nothing fades
-- the XP bar, and that the minimap buttons it makes for other addons don't
-- hide well. Steps:
--   solo      Leatrix Plus alone for the run, with one addon whose minimap
--             button it copies (Journey Tracker) and one it doesn't (BugSack)
--   setup     its settings for the run, if solo couldn't set them
--   xp        its XP bar: found, hidden by the Experience bar row, CineMode
--   header    its square minimap header, hidden by its row
--   buttons   each minimap button: who fades it, hidden by the Addon buttons
--             row, and beside the map in CineMode with Leatrix Plus's Hide
--             addon buttons off
--   hover     the same with it on, over one real pass of the mouse
--   bagsetup  its button bag and Glass header on (a Reload click)
--   bag       the bag opened by you in CineMode: its own fade beside ours
--   back      your addons and its settings back (a Reload click)
-- Yours: the Reload clicks, the mouse over the minimap once, one right-click.
-- Into CinematicDB.leatrixSupportTestLog.
local _, ns = ...
local Kit = ns.TestKit
local ADDON = "Leatrix_Plus"
-- Its settings for each half ("On" / "Off", the header theme's number: 2
-- Black, 8 Glass, which has no backdrop of the kind our support looks for).
local FIRST = { EnhanceXPBar = "On", XPBarShowBar = "On", MinimapModder = "On", SquareMinimap = "On",
	HideMiniAddonButtons = "On", MinimapButtonBag = "Off", MiniHeaderTheme = 2, MiniHeaderOnHover = "On",
	ShowPlayerChain = "On", ClassColFrames = "On" }
local SECOND = { MinimapButtonBag = "On", MiniHeaderTheme = 8, MiniHeaderOnHover = "Off" }

local function Settings()
	local db = rawget(_G, "LeaPlusDB")
	return type(db) == "table" and db or nil
end
local function Plain(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end
local function Entry(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then return entry end
	end
end

-- It writes its saved settings from its private table as you log out or
-- reload, over anything set before. So ours are written after it, at the same
-- event: this frame registers for it only once asked, after Leatrix Plus has.
local pending
local writer = CreateFrame("Frame")
writer:SetScript("OnEvent", function()
	local db = Settings()
	if not (db and pending) then return end
	for key, value in pairs(pending) do
		if value == "unset" then db[key] = nil else db[key] = value end
	end
end)
local function AtReload(values)
	pending = values
	writer:UnregisterAllEvents()
	if values then writer:RegisterEvent("PLAYER_LOGOUT") end
end
-- (What they were is kept in our saved settings: it outlives the reloads.)
local function Want(values)
	local db = Settings()
	if not db then return false end
	local was = CinematicDB.leatrixSupportWas or {}
	CinematicDB.leatrixSupportWas = was
	for key in pairs(values) do
		if was[key] == nil then was[key] = db[key] == nil and "unset" or db[key] end
	end
	AtReload(values)
	return true
end
local function Missing(values)
	local db = Settings()
	if not db then return "its settings aren't there" end
	for key, value in pairs(values) do
		if db[key] ~= value then return key .. " is " .. tostring(db[key]) end
	end
end

-- Its XP bar: unnamed on UIParent, told by its rows' parts.
local function XpRows(frame)
	local rows = {}
	for _, child in ipairs({ frame:GetChildren() }) do
		if type(rawget(child, "pct")) == "table" and type(rawget(child, "segments")) == "table"
			and type(rawget(child, "skin")) == "table" then
			rows[#rows + 1] = child
		end
	end
	return rows
end
local function XpBar()
	for _, frame in ipairs({ UIParent:GetChildren() }) do
		if not (frame.IsForbidden and frame:IsForbidden()) and not frame:GetName() then
			local rows = XpRows(frame)
			if #rows > 0 then return frame, rows end
		end
	end
end

-- Its header bar: the map's unnamed child with its dark edge, not as tall as
-- the map's border, whatever the theme.
local function HeaderBar()
	for _, child in ipairs({ Minimap:GetChildren() }) do
		if not child:GetName() and type(child.GetBackdrop) == "function" then
			local ok, back = pcall(child.GetBackdrop, child)
			if ok and type(back) == "table" and type(back.edgeFile) == "string"
				and back.edgeFile:lower():find("ui%-dialogbox%-background%-dark") and (Plain(child:GetHeight()) or 999) < 60 then
				return child, back
			end
		end
	end
end

-- What its Show header on hover hides, as shown on this client.
local function HeaderParts()
	local cluster, list = _G.MinimapCluster, {}
	for _, part in ipairs({ { "the zone's name", cluster.ZoneTextButton }, { "the tracking button", cluster.Tracking },
		{ "the calendar", _G.GameTimeFrame }, { "the clock", _G.TimeManagerClockButton }, { "its header bar", (HeaderBar()) } }) do
		if part[2] and ns.Flag(part[2]:IsShown()) then list[#list + 1] = { name = part[1], frame = part[2] } end
	end
	return list
end

local function Icons()
	local stub = _G.LibStub
	return stub and stub("LibDBIcon-1.0", true)
end
-- Every LibDBIcon button, and the buttons an addon made itself on the map.
local function MapButtons()
	local list, seen = {}, {}
	local lib = Icons()
	for _, name in ipairs(lib and lib:GetButtonList() or {}) do
		local button = lib:GetMinimapButton(name)
		list[#list + 1] = { name = name, button = button, lib = true }
		seen[button] = true
	end
	for _, child in ipairs({ Minimap:GetChildren() }) do
		if not seen[child] and ns.IsAddonMapButton(child) then
			list[#list + 1] = { name = child:GetName(), button = child }
		end
	end
	local ours = _G.CinematicMinimapButton
	if ours and not seen[ours] then list[#list + 1] = { name = "CinematicMinimapButton", button = ours } end
	return list
end
local function ParentName(frame)
	local parent = frame:GetParent()
	if parent == Minimap then return "Minimap" end
	if parent and parent == _G.LeaPlusGlobalMinimapCombinedButtonFrame then return "its bag" end
	return parent and (parent:GetName() or "unnamed") or "none"
end
local function LogButtons(r, label)
	for _, each in ipairs(MapButtons()) do
		local button = each.button
		local entry = Entry(button)
		r:Fields(label .. " " .. each.name, {
			shown = function() return button:IsShown() end,
			visible = function() return button:IsVisible() end,
			alpha = function() return button:GetAlpha() end,
			onscreen = function() return button:GetEffectiveAlpha() end,
			hover = function() return button.showOnMouseover and true or false end,
			parent = function() return ParentName(button) end,
			ignores = function() return button:IsIgnoringParentAlpha() end,
			faded = function()
				return entry and ("%s at %.2f, base %s%s"):format(entry.group, entry.alpha, tostring(entry.baseAlpha),
					entry.nested and ", nested" or "") or "no"
			end,
		})
	end
end

local function Force(r, key, state)
	local force = ns.db.frameForce
	if not force then
		force = {}
		ns.db.frameForce = force
	end
	if r then r:Keep("force:" .. key, force[key] == nil and "unset" or force[key]) end
	force[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end
local function Cine(r, on)
	if not (ns.IsCineModeOn and Cinematic_ToggleCineMode) then return false end
	r:Keep("leatrixCine", true)
	r.cineAllowed = on or nil
	if ns.IsCineModeOn() ~= on then Cinematic_ToggleCineMode() end
	return true
end
-- The minimap and all on it off in CineMode for the step, whatever the player
-- keeps up: with the map up, "never outlasts the map" says nothing (q0d82).
local MAP_ROWS = { "minimap", "minimapheader", "minimapzone", "minimaptracking", "minimapcalendar", "minimapclock",
	"minimapaddons" }
local function MapGoes(r)
	local show = {}
	for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
	for _, key in ipairs(MAP_ROWS) do show[key] = false end
	r:Set("cineShow", show)
	r:Set("alwaysShowMinimap", false)
	ns.BumpSettings()
end
-- What's on screen of a frame, against a UI at full.
local function Seen(frame)
	if not frame or not ns.Flag(frame:IsVisible()) then return 0 end
	return (Plain(frame:GetEffectiveAlpha()) or 1) / math.max(Plain(UIParent:GetEffectiveAlpha()) or 1, 0.01)
end

-- Watching, every drawn frame: each button beside the map (above it: the
-- button more on screen than the map it sits on), its own fade's animation
-- running, and the mouse on the map. One line a change worth 0.15, kept short.
local watch = CreateFrame("Frame")
Kit.leatrixWatch = watch -- (Tools/offline/leatrixkit.lua runs its OnUpdate by it)
watch:Hide()
local W
local function MouseNear()
	if Minimap:IsMouseOver() then return true end
	local bag = _G.LeaPlusGlobalMinimapCombinedButtonFrame
	return bag and bag:IsShown() and bag:IsMouseOver() or false
end
watch:SetScript("OnUpdate", function()
	if not W then return end
	local now = GetTime()
	local map = Seen(Minimap)
	W.looks = W.looks + 1
	W.mapLow, W.mapHigh = math.min(W.mapLow, map), math.max(W.mapHigh, map)
	local over = MouseNear()
	if over then W.was = true W.leftAt = nil elseif W.was then W.leftAt = W.leftAt or now end
	if over ~= W.over or math.abs(map - (W.mapSaid or -1)) >= 0.15 then
		W.over, W.mapSaid = over, map
		if #W.lines < 60 then W.lines[#W.lines + 1] = ("%.2f map %.2f%s"):format(now - W.began, map, over and " (mouse on it)" or "") end
	end
	for _, part in ipairs(W.header or {}) do part.high = math.max(part.high or 0, Seen(part.frame)) end
	for _, each in ipairs(W.list) do
		local seen = Seen(each.button)
		local playing = each.button.fadeOut and each.button.fadeOut:IsPlaying() or false
		if playing then each.played = (each.played or 0) + 1 end
		if each.button:GetParent() == Minimap then
			local above = seen - map
			if above > 0.05 then each.aboveFor = (each.aboveFor or 0) + (now - W.last) end
			if above > (each.above or 0) then each.above, each.aboveAt = above, now - W.began end
		end
		each.high = math.max(each.high or 0, seen)
		if math.abs(seen - (each.said or -1)) >= 0.15 or playing ~= (each.playing or false) then
			each.said, each.playing = seen, playing
			if #W.lines < 60 then
				W.lines[#W.lines + 1] = ("%.2f %s %.2f%s"):format(now - W.began, each.name, seen, playing and " (its fade runs)" or "")
			end
		end
		each.last = seen
	end
	local bag = _G.LeaPlusGlobalMinimapCombinedButtonFrame
	if bag and bag:IsShown() then
		local alpha = Plain(bag:GetAlpha()) or 1
		W.bagShown = (W.bagShown or 0) + 1
		-- (A turn: back by more than 0.05 from its furthest, however slowly.
		-- Its fade in and out is one; a fight with ours is many.)
		W.bagFar, W.bagWay = W.bagFar or alpha, W.bagWay or 1
		if (alpha - W.bagFar) * W.bagWay > 0 then
			W.bagFar = alpha
		elseif (W.bagFar - alpha) * W.bagWay > 0.05 then
			W.bagFar, W.bagWay, W.bagTurns = alpha, -W.bagWay, (W.bagTurns or 0) + 1
		end
		if math.abs(alpha - (W.bagSaid or -1)) >= 0.1 then
			W.bagSaid = alpha
			if #W.lines < 60 then W.lines[#W.lines + 1] = ("%.2f bag %.2f, on screen %.2f"):format(now - W.began, alpha, Seen(bag)) end
		end
		for _, each in ipairs(W.list) do
			if each.button:GetParent() == bag and each.button:IsShown() then
				W.bagOver = math.max(W.bagOver or 0, Seen(each.button) - Seen(bag))
			end
		end
	end
	W.last = now
end)
local function WatchStart()
	W = { began = GetTime(), last = GetTime(), looks = 0, mapLow = 9, mapHigh = 0, lines = {}, list = MapButtons() }
	watch:Show()
	return W
end
local function WatchEnd(r, label)
	watch:Hide()
	local w = W
	W = nil
	if not w then return nil end
	r:Log(("%s: %d looks in %.1f s, the map %.2f to %.2f"):format(label, w.looks, GetTime() - w.began, w.mapLow, w.mapHigh))
	for _, line in ipairs(w.lines) do r:Log("  " .. line) end
	for _, each in ipairs(w.list) do
		r:Log(("  %s: at most %.2f, now %.2f; over the map by %.2f at %.2f s, for %.2f s; its fade ran %d looks"):format(each.name,
			each.high or 0, each.last or 0, each.above or 0, each.aboveAt or 0, each.aboveFor or 0, each.played or 0))
	end
	return w
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "its XP bar, square minimap and minimap button options on",
	ready = function()
		if Missing(FIRST) and not (Settings() and Settings().MinimapButtonBag == "On") then return false, Missing(FIRST) end
		if not XpBar() then return false, "its XP bar isn't made" end
		return true
	end,
	-- (A reload is the only way its settings take.)
	make = function(r)
		if not Want(FIRST) then return end
		r:WaitFor("Reload, so Leatrix Plus starts with the options this test needs", { check = function() return false end,
			buttons = { { kind = "reload" } } })
	end,
	putBack = function()
		if not CinematicDB.leatrixSupportWas then return nil end
		AtReload(CinematicDB.leatrixSupportWas)
		CinematicDB.leatrixSupportWas = nil
		return "Leatrix Plus's settings (at your next /reload)"
	end,
	guide = {
		"Type /ltp, open Interface and tick Enhance XP bar and Enhance minimap",
		"Click Reload in its window",
	},
})

local function Ready(r)
	if not ns.AddonUp(ADDON) then r:Skip("Leatrix Plus isn't loaded") return false end
	-- (It makes its copies over the first 16 s.)
	local lib = Icons()
	local copies = 0
	for _ = 1, 40 do
		copies = 0
		for _, name in ipairs(lib and lib:GetButtonList() or {}) do
			if name:find("^LeaPlusCustomIcon_") then copies = copies + 1 end
		end
		if copies > 0 then break end
		r:Sleep(0.5)
	end
	ns.BuildManagedList()
	return true, copies
end

local function Xp(r)
	if not Ready(r) then return end
	local bar, rows = XpBar()
	if not r:Verdict(bar ~= nil, "its XP bar found by its rows' parts") and not bar then return end
	local up = 0
	for _, row in ipairs(rows) do if ns.Flag(row:IsShown()) then up = up + 1 end end
	-- (Each of its rows with the bar it shows: XP always in its first.)
	local SB = ns.StatusBars
	r:Verdict(SB.theirRows ~= nil and SB.theirRows[1] == rows[1] and SB.theirRows[2] == rows[2], "Cinematic found its two rows")
	local function Up()
		local most = 0
		for _, row in ipairs(rows) do most = math.max(most, Seen(row)) end
		return most
	end
	local function State(label)
		r:Log(("%s: its rows on screen %.2f and %.2f (%d of %d up); the game's bars %.2f, our slots %s %.2f, %s %.2f"):format(
			label, Seen(rows[1]), Seen(rows[2]), up, #rows, Plain(_G.StatusTrackingBarManager:GetAlpha()) or -1,
			tostring(ns.StatusBars.slotKind.CinematicStatusSlot1), Plain(_G.CinematicStatusSlot1:GetAlpha()) or -1,
			tostring(ns.StatusBars.slotKind.CinematicStatusSlot2), Plain(_G.CinematicStatusSlot2:GetAlpha()) or -1))
	end
	r:Fields("its XP bar", {
		strata = function() return bar:GetFrameStrata() end, level = function() return bar:GetFrameLevel() end,
		left = function() return bar:GetLeft() end, bottom = function() return bar:GetBottom() end,
		width = function() return bar:GetWidth() end, height = function() return bar:GetHeight() end,
		mouse = function() return rows[1]:IsMouseEnabled() end, protected = function() return (bar:IsProtected()) end,
	})
	State("as it is")
	if up == 0 then return r:Skip("no XP or reputation to show on this character: its bar is empty") end
	r:Shot("its XP bar", { behind = bar })
	Force(r, "xp", "hide")
	Force(r, "rep", "hide")
	r:Sleep(3)
	State("Experience and Reputation bar rows hidden")
	r:Verdict(Up() < 0.02, ("its XP bar hides with the Experience and Reputation bar rows (%.2f)"):format(Up()))
	r:Verdict((Plain(_G.StatusTrackingBarManager:GetAlpha()) or 1) < 0.02, "the game's own bars stay hidden under it")
	r:Shot("the rows hidden: no XP bar", { before = 0.3 })
	Force(r, "xp", "show")
	Force(r, "rep", "show")
	r:Sleep(4)
	State("both rows shown")
	r:Verdict(Up() > 0.9, ("and comes back (%.2f)"):format(Up()))
	r:Verdict((Plain(_G.StatusTrackingBarManager:GetAlpha()) or 1) < 0.02, "the game's own bars don't come back with it")
	Force(r, "xp", nil)
	Force(r, "rep", nil)
	if not Cine(r, true) then return end
	r:Sleep(5)
	r:Verdict(ns.IsCineModeOn(), "CineMode is on")
	State("CineMode, as you have it set")
	local first = SB.slotKind.CinematicStatusSlot2 == "xp" and 2 or 1
	for i, row in ipairs(rows) do
		if ns.Flag(row:IsShown()) then
			local want = SB.alpha[i == 1 and first or 3 - first]
			r:Verdict(math.abs(Seen(row) - want) < 0.05, ("in CineMode its row %d is up only as the game's bar would be (%.2f, the game's %.2f)")
				:format(i, Seen(row), want))
		end
	end
	r:Shot("CineMode, as you have it set", { before = 0.3 })
	Cine(r, false)
	r:Sleep(2)
end

local function Header(r, theme)
	local bar, back = HeaderBar()
	if not bar then return r:Fail(theme .. " header: not found on the map") end
	local entry = Entry(bar)
	r:Log(("%s header: background %s, %s tall, alpha %s, faded by us %s"):format(theme, tostring(back.bgFile),
		Kit.Shown(bar:GetHeight()), Kit.Shown(bar:GetAlpha()), entry and entry.group or "no"))
	Force(r, "minimapheader", "hide")
	r:Sleep(2.5)
	r:Verdict(Seen(bar) < 0.02, ("%s header hides with the Minimap header row (%.2f)"):format(theme, Seen(bar)))
	r:Shot(theme .. " header hidden", { before = 0.3 })
	Force(r, "minimapheader", nil)
	r:Sleep(1.5)
end

local function Buttons(r)
	local ok, copies = Ready(r)
	if not ok then return end
	r:Verdict(copies > 0, ("it made copies of other addons' buttons (%d)"):format(copies))
	local lib = Icons()
	local keep = Settings().MiniKeepButtons
	local kept = {}
	for name in pairs(type(keep) == "table" and keep or {}) do kept[#kept + 1] = tostring(name) end
	r:Log("kept on the map by its own list: " .. (#kept > 0 and table.concat(kept, ", ") or "none"))
	LogButtons(r, "Hide addon buttons on")
	local list = MapButtons()
	for _, each in ipairs(list) do
		if ns.Flag(each.button:IsShown()) and each.button:GetParent() == Minimap then
			local entry = Entry(each.button)
			r:Verdict(entry and entry.group == "minimapaddons", ("%s is on the Addon buttons row (%s)"):format(each.name,
				entry and entry.group or "not faded"))
		end
	end
	-- Its Hide addon buttons off, by the same call its box makes.
	for _, each in ipairs(list) do if each.lib then lib:ShowOnEnter(each.name, false) end end
	r:Sleep(1)
	r:Shot("its Hide addon buttons off", { before = 0.3 })
	Force(r, "minimapaddons", "hide")
	r:Sleep(2.5)
	for _, each in ipairs(list) do
		if each.button:GetParent() == Minimap then
			r:Verdict(Seen(each.button) < 0.02, ("%s hides with the Addon buttons row (%.2f)"):format(each.name, Seen(each.button)))
		end
	end
	-- (Its own alpha set over ours, as a pass of the mouse does.)
	for _, each in ipairs(list) do if each.lib then lib:ShowOnEnter(each.name, false) end end
	r:Sleep(0.1)
	local most = 0
	for _, each in ipairs(list) do
		if each.button:GetParent() == Minimap then most = math.max(most, Seen(each.button)) end
	end
	r:Verdict(most < 0.02, ("they stay hidden when it sets them to full (%.2f)"):format(most))
	r:Shot("Addon buttons row hidden", { before = 0.3 })
	Force(r, "minimapaddons", nil)
	r:Sleep(2)
	-- Into CineMode and out, the mouse away.
	MapGoes(r)
	local w = WatchStart()
	if Cine(r, true) then
		r:Sleep(6)
		LogButtons(r, "CineMode, its Hide addon buttons off")
		r:Shot("CineMode, its Hide addon buttons off", { before = 0.3 })
		Cine(r, false)
		r:Sleep(3)
	end
	WatchEnd(r, "into CineMode and out, its Hide addon buttons off")
	if w.mapLow > 0.02 then return r:Skip(("the map stayed up in CineMode (%.2f): its buttons can't outlast it"):format(w.mapLow)) end
	for _, each in ipairs(w.list) do
		r:Verdict((each.aboveFor or 0) < 0.1, ("%s never outlasts the map (over it by %.2f for %.2f s)"):format(each.name,
			each.above or 0, each.aboveFor or 0))
	end
end

local function Hover(r)
	if not Ready(r) then return end
	local lib = Icons()
	for _, name in ipairs(lib:GetButtonList()) do lib:ShowOnEnter(name, true) end
	MapGoes(r)
	if not Cine(r, true) then return r:Skip("no CineMode here") end
	r:Sleep(4)
	local w = WatchStart()
	w.header = HeaderParts()
	r:WaitFor("Move your mouse over the minimap for about 2 seconds, then well away from it", {
		check = function() return w.leftAt and GetTime() - w.leftAt > 6 end })
	r:Verdict(ns.IsCineModeOn(), "CineMode stayed on")
	LogButtons(r, "after the mouse left")
	WatchEnd(r, "one pass of the mouse in CineMode")
	for _, part in ipairs(w.header) do
		r:Verdict((part.high or 0) > 0.9, ("%s came up with the mouse (%.2f)"):format(part.name, part.high or 0))
		r:Verdict(Seen(part.frame) < 0.02, ("%s is gone after (%.2f)"):format(part.name, Seen(part.frame)))
	end
	local up = 0
	for _, each in ipairs(w.list) do
		if (each.high or 0) > 0.5 then up = up + 1 end
		r:Verdict((each.aboveFor or 0) < 0.1 and ((each.last or 0) < 0.02 or not each.button.showOnMouseover),
			("%s goes with the map and is gone after (over it by %.2f for %.2f s, now %.2f)"):format(each.name, each.above or 0,
				each.aboveFor or 0, each.last or 0))
	end
	r:Log(("%d of %d button(s) came up with the mouse"):format(up, #w.list))
	r:Shot("after the mouse left: no buttons", { before = 0.3 })
	Cine(r, false)
	r:Sleep(3)
	for _, part in ipairs(w.header) do
		r:Verdict(Seen(part.frame) < 0.02, ("after CineMode %s stays hidden till the mouse is on the map (%.2f)"):format(part.name,
			Seen(part.frame)))
	end
	r:Shot("after CineMode: no header", { before = 0.3 })
end

local function Bag(r)
	if not Ready(r) then return end
	local bag = _G.LeaPlusGlobalMinimapCombinedButtonFrame
	if not bag then return r:Fail("its button bag isn't there: " .. tostring(Missing(SECOND))) end
	Header(r, "Glass")
	LogButtons(r, "bag closed")
	if not Cine(r, true) then return r:Skip("no CineMode here") end
	r:Sleep(4)
	local w = WatchStart()
	local shot
	r:WaitFor("Right-click the minimap to open its button bag, wait about 3 seconds, then move your mouse well away", {
		check = function()
			if not shot and (w.bagShown or 0) > 60 then
				shot = true
				pcall(Screenshot)
				r:Log("screenshot bag open: WoWScrnShot_" .. date("%m%d%y_%H%M%S"))
				LogButtons(r, "bag open")
			end
			return (w.bagShown or 0) > 0 and w.leftAt and GetTime() - w.leftAt > 6
		end })
	local entry = Entry(bag)
	r:Log(("the bag: faded by us %s, shown %s"):format(entry and entry.group or "no", tostring(ns.Flag(bag:IsShown()))))
	LogButtons(r, "bag closed again")
	WatchEnd(r, "the bag opened and closed in CineMode")
	r:Verdict((w.bagTurns or 0) <= 1, ("its bag fades in and out once, no flicker (%d turns of its alpha)"):format(w.bagTurns or 0))
	r:Verdict(not ns.Flag(bag:IsShown()), "its bag closed by itself")
	if w.bagOver then
		r:Verdict(w.bagOver < 0.05, ("the buttons in its bag fade with it (over it by %.2f at most)"):format(w.bagOver))
	else
		r:Skip("no button was in its bag while it was open")
	end
	for _, each in ipairs(w.list) do
		r:Verdict((each.last or 0) < 0.02, ("%s is gone after (%.2f, on %s)"):format(each.name, each.last or 0, ParentName(each.button)))
	end
	r:Shot("bag closed: no buttons", { before = 0.3 })
	Cine(r, false)
	r:Sleep(1.5)
end

-- /cine debug leatrixflight: its flight bar's time on the Flight departure card
-- and its line (Card Vision > Settings, Use Leatrix Plus flight times), over one
-- real flight with your own saved times set aside, so the route is a new one.
local function FlightBar()
	for _, child in ipairs({ UIParent:GetChildren() }) do
		if not (child.IsForbidden and child:IsForbidden()) and not child:GetName() and type(child.track) == "table"
			and type(child.time) == "table" and type(child.dest) == "table" and child:IsShown() then
			return child
		end
	end
end
-- What our flight line says at its end (nil: not on screen).
local function LineText()
	local line = ns.FlightLineFrame
	if not (line and line:IsShown() and (Plain(line:GetAlpha()) or 0) > 0.5) then return nil end
	for _, region in ipairs({ line:GetRegions() }) do
		if region:GetObjectType() == "FontString" then return region:GetText() end
	end
end
local function Clock(text)
	local minutes, seconds = tostring(text):match("^(%d+):(%d%d)$")
	return minutes and minutes * 60 + seconds or nil
end
local function FlightCheckbox(key)
	local frame = EnumerateFrames()
	while frame do
		if not frame:IsForbidden() and rawget(frame, "settingKey") == key then return frame end
		frame = EnumerateFrames(frame)
	end
end
-- The most its flight bar's parts show (0: out of sight).
local function PartsShow(bar)
	local most = Plain(bar.track:GetAlpha()) or 0
	for _, region in ipairs({ bar:GetRegions() }) do
		if region:IsShown() then most = math.max(most, Plain(region:GetAlpha()) or 0) end
	end
	return most
end

ns.TestKit.Define({
	name = "leatrixflight",
	key = "leatrixFlightTest",
	title = "Leatrix Plus flight times",
	about = "the Flight departure card and its line use Leatrix Plus's flight bar time on a route you haven't timed",
	needs = "At a flight master, out of fights, with money for one flight (a longer one is better)",
	addons = { ADDON },
	gamepad = false,
	cineMode = true,
	files = { "Support/LeatrixPlus.lua", "Camera/Camera.lua", "Visions/CardsPage.lua", "Dev/LeatrixPlusSupportTest.lua" },
	context = function()
		local db = Settings()
		return ("Leatrix Plus %s, Show flight times %s"):format(tostring(C_AddOns.GetAddOnMetadata(ADDON, "Version")),
			tostring(db and db.ShowFlightTimes))
	end,
	putBack = function()
		ns.TestKit.CloseSettings()
		local was = CinematicDB.leatrixSupportWas
		if not was then return nil end
		CinematicDB.leatrixSupportWas = nil
		AtReload(was)
		return "Leatrix Plus's settings (at your next /reload)"
	end,
	steps = {
		{ key = "setup", title = "its flight times on", run = function(r)
			if not ns.AddonUp(ADDON) then return r:Abort("Leatrix Plus didn't load") end
			if Settings().ShowFlightTimes == "On" then return r:Pass("its Show flight times is on") end
			Want({ ShowFlightTimes = "On" })
			r:WaitFor("Reload, to turn on Leatrix Plus's Show flight times", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "menu", title = "the setting", handsOff = true, run = function(r)
			if Settings().ShowFlightTimes ~= "On" then return r:Abort("Show flight times didn't turn on") end
			r:Set("cards", true)
			r:Set("cardDepartureLeatrix", true)
			r:Set("cardDepartureLeatrixHide", false)
			ns.OpenOptions("Card General")
			r:Sleep(1)
			local box = FlightCheckbox("cardDepartureLeatrix")
			if r:Verdict(box ~= nil and box:IsVisible(), "the setting shows on Card Vision's Settings tab") then
				r:Verdict(box:IsEnabled(), "and isn't greyed with Leatrix Plus loaded")
				local hits = r:Overlaps(box, box:GetParent(), { box.labelText })
				r:Verdict(#hits == 0, "it covers nothing on the page: " .. table.concat(hits, ", "))
				local hide = FlightCheckbox("cardDepartureLeatrixHide")
				if r:Verdict(hide ~= nil and hide:IsVisible(), "Hide Leatrix Plus's flight bar shows under it") then
					r:Verdict(hide:IsEnabled() and not hide:GetChecked(), "not greyed, and off")
					local over = r:Overlaps(hide, hide:GetParent(), { hide.labelText })
					r:Verdict(#over == 0, "it covers nothing on the page: " .. table.concat(over, ", "))
				end
				r:Shot("Card Vision's Settings tab with the two Leatrix Plus boxes", { behind = SettingsPanel })
				-- (Clicked, so the box under it is asked as a player's click asks it.)
				box:Click()
				r:Verdict(hide ~= nil and not hide:IsEnabled(), "greyed with the box above it off")
				box:Click()
				r:Verdict(hide ~= nil and hide:IsEnabled(), "and back with it on")
			end
			ns.TestKit.CloseSettings()
		end },
		{ key = "flight", title = "one flight", run = function(r)
			r:Set("cards", true)
			r:Set("cardDepartureOn", true)
			r:Set("cardDepartureLine", true)
			r:Set("cardDepartureLineEdges", 0)
			r:Set("cardDepartureClock", "clock") -- (the line's time in m:ss, like the bar's)
			r:Set("cardDepartureLeatrix", true)
			r:Set("cardDepartureLeatrixHide", true) -- (its bar out of sight from takeoff)
			r:Set("flightTimes", {}) -- (every route new to you for this run, yours back after)
			if not ns.TestSteps.Cine(r, true) then return end
			r:WaitFor("Take a flight: open the flight master's map and pick a place", {
				check = function() return ns.flight.start and ns.Flag(ns.OnTaxi()) end })
			r:Sleep(2.5)
			local route = ns.flight.route
			local bar = FlightBar()
			local text = bar and bar.time:GetText()
			local left = Clock(text)
			local duration, gone = ns.FlightDuration()
			local lineText = LineText()
			r:Fields("its bar", {
				text = function() return text end,
				place = function() return bar.dest:GetText() end,
				mouse = function() return bar:IsMouseEnabled() end,
			})
			r:Log("our read of its bar: " .. tostring(ns.leatrixFlightSaw))
			r:Log(("route %s, our duration %s after %s s; our line says %s; card: %s"):format(tostring(route),
				tostring(duration), tostring(gone), tostring(lineText), tostring(ns.departureTrace.text)))
			if not left then return r:Skip("Leatrix Plus shows no time for this route: fly another one") end
			r:Verdict(duration ~= nil and math.abs(duration - gone - left) <= 3, "our time left is its bar's")
			r:Verdict(tostring(ns.departureTrace.text):find("route known", 1, true) ~= nil, "the departure card got the time")
			r:Verdict(Clock(lineText) ~= nil and math.abs(Clock(lineText) - left) <= 3,
				("our flight line counts down with it (%s against %s)"):format(tostring(lineText), tostring(text)))
			r:Verdict(ns.db.flightTimes[route or ""] == nil, "nothing saved from its bar")
			r:Fields("its bar, hidden", {
				shows = function() return PartsShow(bar) end,
				shown = function() return bar:IsShown() end,
				mouse = function() return bar:IsMouseEnabled() end,
				rowAlpha = function() return bar:GetAlpha() end,
			})
			r:Verdict(bar:IsShown() and PartsShow(bar) == 0, "Hide its flight bar: out of sight from takeoff, still running")
			r:Verdict(not bar:IsMouseEnabled(), "and it takes no mouse")
			r:Shot("the departure card with the time and our line, no flight bar of its own", { before = 0.3 })
			r:Set("cardDepartureLeatrixHide", false)
			ns.RefreshLeatrixBar() -- (what the box's click does)
			-- (The bar as a whole is its Addon Frames row's: in CineMode it may
			-- still be faded, as in q1ea5.)
			r:Verdict(PartsShow(bar) == 1, ("box off mid-flight: its parts are back (the bar itself at %.2f, its row's)")
				:format(Plain(bar:GetAlpha()) or -1))
			r:Shot("its bar back under our line", { before = 0.3 })
			-- (The setting, both ways, in the same flight.)
			r:Set("cardDepartureLeatrix", false)
			-- (Then a first flight's time from the path lengths, if they have it.)
			local path = ns.flightFromPath[route or ""] and ns.FlightTimeLeft() + (GetTime() - ns.flight.start) or nil
			local without = ns.FlightDuration()
			r:Verdict(duration ~= nil and (path == nil and without == nil or path ~= nil and without ~= nil
				and math.abs(without - path) < 0.1), "setting off: its bar's time is no longer used")
			r:Set("cardDepartureLeatrix", true)
			r:Verdict(duration ~= nil and ns.FlightDuration() == duration, "and back with it on")
			local began, total = ns.flight.start, duration
			r:WaitFor("Hands off until you land", { handsOff = true,
				check = function() return not ns.Flag(ns.OnTaxi()) end })
			local took = GetTime() - began -- (before the pause: it isn't flight time)
			r:Sleep(1.5)
			if total then
				-- (Its own report's allowance: a bigger gap is its table being off.)
				r:Verdict(math.abs(took - total) <= 15, ("landed after %.0f s, its bar said %.0f s"):format(took, total))
			end
			r:Verdict(route ~= nil and ns.db.flightTimes[route] ~= nil, "your own time saved on landing")
		end },
	},
})

ns.TestKit.Define({
	name = "leatrix",
	key = "leatrixSupportTest",
	title = "Leatrix Plus support",
	about = "its XP bar, the minimap buttons it copies, its button bag and header fade with their rows",
	needs = "Out of fights, anywhere quiet",
	gamepad = false,
	settings = { "styleGeneral", "ufStyle" },
	files = { "Support/LeatrixPlus.lua", "Dev/LeatrixPlusSupportTest.lua" },
	context = function()
		return ("Leatrix Plus loaded %s, version %s"):format(tostring(ns.AddonUp(ADDON)),
			tostring(C_AddOns.GetAddOnMetadata(ADDON, "Version")))
	end,
	putBack = function(extra)
		if extra.leatrixCine and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end
		watch:Hide()
		local said = {}
		local force = ns.db.frameForce
		for key, value in pairs(extra) do
			local row = type(key) == "string" and key:match("^force:(.+)")
			if row and force then
				if value == "unset" then force[row] = nil else force[row] = value end
				if ns.db.frameForceAt then ns.db.frameForceAt[row] = nil end
				said[1] = "its rows"
			end
		end
		ns.RefreshFrameForce()
		-- (Stopped half way: its settings go back as you next reload.)
		local was = CinematicDB.leatrixSupportWas
		if was then
			CinematicDB.leatrixSupportWas = nil
			AtReload(was)
			said[#said + 1] = "Leatrix Plus's settings (at your next /reload)"
		end
		return table.concat(said, ", ")
	end,
	steps = {
		{ key = "solo", title = "Leatrix Plus alone", run = function(r)
			if not ns.SoloAddons then return r:Abort("no solo here") end
			if type(CinematicDB.soloAddons) == "table" then
				r:Log("solo already on for " .. table.concat(CinematicDB.soloAddons.keep or {}, ", ") .. ": put back first")
				ns.SoloAddons("off", true)
			end
			ns.SoloAddons(ADDON .. " JourneyTracker BugSack", true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Abort("Leatrix Plus, Journey Tracker or BugSack isn't installed") end
			CinematicDB.leatrixSupportSolo = true
			r:Log("its settings set for the reload: " .. tostring(ns.AddonUp(ADDON) and Want(FIRST)))
			r:WaitFor("Reload, for Leatrix Plus alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "setup", title = "its options on", run = function(r)
			if not ns.AddonUp(ADDON) then return r:Abort("Leatrix Plus didn't load") end
			local missing = Missing(FIRST)
			r:Log("its settings: " .. (missing and ("not yet, " .. missing) or "as wanted"))
			if not missing then return r:Pass("Leatrix Plus has the options this test needs") end
			Want(FIRST)
			r:WaitFor("Reload once more, so Leatrix Plus starts with the options this test needs", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "xp", title = "its XP bar", handsOff = true, seconds = 25, run = Xp },
		{ key = "header", title = "its minimap header and unit frame extras", handsOff = true, run = function(r)
			if not Ready(r) then return end
			local list = HeaderParts()
			r:Verdict(#list >= 4, ("its header is there (%d parts)"):format(#list))
			for _, part in ipairs(list) do
				local entry = Entry(part.frame)
				r:Verdict(entry ~= nil and entry.ownAlpha == true, ("%s is on a row of ours, its own alpha followed"):format(part.name))
				r:Verdict(Seen(part.frame) < 0.02, ("%s is hidden till the mouse is on the map (%.2f)"):format(part.name, Seen(part.frame)))
			end
			r:Shot("its header at rest: none", { before = 0.3 })
			-- (Our blank mask over its square one, the map left up: its ground must
			-- go. In a shot only, the mask can't be read back. Fixed in 92d72260.)
			ns.SetMinimapBlobsHidden(true)
			r:Shot("the map's ground gone, its border left", { before = 0.5 })
			ns.SetMinimapBlobsHidden(false)
			r:Shot("the square map back", { before = 0.5 })
			-- (Our Unit Frames look on, with every switch over it: it's what Q10 asks.)
			local key = "ufStyle"
			while key do
				if not ns.db[key] then r:Set(key, true) end
				key = ns.PageSwitchOf(key)
			end
			r:Sleep(1)
			r:Verdict(ns.StyleOn("ufStyle"), "Unit Frames look on, with its player chain and class colors")
			r:Shot("its player chain and class colors beside our Unit Frames look", { before = 0.5 })
		end },
		{ key = "buttons", title = "its minimap buttons", handsOff = true, seconds = 35, run = Buttons },
		{ key = "hover", title = "its minimap buttons under your mouse", run = Hover },
		{ key = "bagsetup", title = "its button bag on", run = function(r)
			if not ns.AddonUp(ADDON) then return r:Skip("Leatrix Plus isn't loaded") end
			Want(SECOND)
			r:WaitFor("Reload, for Leatrix Plus's minimap button bag", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "bag", title = "its button bag", run = Bag },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.leatrixSupportSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.leatrixSupportSolo = nil
			local was = CinematicDB.leatrixSupportWas
			CinematicDB.leatrixSupportWas = nil
			if was then AtReload(was) end
			ns.SoloAddons("off", true)
			r:WaitFor("Reload, to get your addons and Leatrix Plus's options back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})
