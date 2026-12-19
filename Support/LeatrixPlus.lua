-- Cinematic: Leatrix Plus, a large set of game tweaks. Most of them sit beside
-- Cinematic without clashing (its zone text hiding, combat plates and max
-- camera zoom set the same game parts Cinematic's zone card, plate fade and
-- Graphics page do, and both work). What's handled here:
--
-- - Its square minimap (Enhance minimap > Square minimap) rebuilds the
--   minimap's header as a bar of its own, a dark backdrop at its Header
--   opacity, unnamed, on the map. It fades with the Minimap page's Minimap
--   header row, as the game's bar does: hiding that row left it on screen
--   (a player's report, 2026-11-12). Its black border is the map's child, so
--   it goes with the map. The game's header strip it holds at its own
--   opacity is left to it.
-- - Show header on hover (beside it): it keeps the zone's name, tracking,
--   calendar, clock and its header bar at alpha 0 till the mouse is on the
--   map. Their alpha is followed, so CineMode's end doesn't bring them up.
-- - Its XP bar (Enhance XP bar) stands in for the game's, which it holds at
--   alpha 0: its two rows fade with the Experience and Reputation bar rows
--   (StatusBars.lua's SB.ReplaceRows; a player's report, 2026-12-13).
-- - Its minimap button bag (right-click the minimap) fades with the Addon
--   buttons row, as MinimapButtonButton's does, on top of its own fade. The
--   buttons it takes are let go as it opens, and fade with it.
-- - Its flight bar (Show flight times) gets a row of its own on the Addon
--   Frames page.
-- - Its Set edit mode layout puts a layout back on every login, like
--   DaylightUI's: profiles' layouts are left to it then (Layouts.lua).
-- - Its tooltip backgrounds tinted by faction (Enhance tooltip) against the
--   Style hub's Tooltip Style page, and its square minimap against the
--   Minimap Style page: an Addon Conflicts row each.
--
-- Its settings are read from its saved variables (LeaPlusDB: "On" for a
-- ticked box), loaded before its code runs; most take a reload to change.
local _, ns = ...
local L = ns.L
local LABEL = "Leatrix Plus"

local function On(key)
	local db = _G.LeaPlusDB
	return type(db) == "table" and db[key] == "On"
end

local function Usable(frame)
	return type(frame) == "table" and type(frame.GetObjectType) == "function"
		and ns.Reachable(frame)
end

-- Addon Frames row: its flight bar, unnamed on UIParent (made on your first
-- flight), told by its parts.
local function IsFlightBar(frame)
	return type(frame.track) == "table" and type(frame.dest) == "table" and type(frame.time) == "table"
		and type(frame.edges) == "table" and frame.spark ~= nil
end
table.insert(ns.ADDON_FRAMES, {
	key = "leatrixFlightBar", addon = "Leatrix_Plus",
	label = "Leatrix Plus flight bar", short = "Leatrix flight bar",
	about = L["its flight progress bar (Show flight times)"],
	match = IsFlightBar,
})

-- A flight you haven't timed yourself: its flight bar's time left, for the
-- Flight departure card and its line (ns.FlightDuration, Camera.lua; Card
-- Vision > Settings, cardDepartureLeatrix). Only what the bar shows on screen
-- is read, never its table of times, and nothing is saved.
local flightBar, askedFor, theirs
local function FindFlightBar()
	if not flightBar then
		for _, child in ipairs({ UIParent:GetChildren() }) do
			if Usable(child) and not child:GetName() and IsFlightBar(child) then
				flightBar = child
				break
			end
		end
	end
	return flightBar
end

local function BarSecondsLeft(route)
	if not FindFlightBar() then return nil, "no bar found" end
	if not flightBar:IsShown() then return nil, "bar not shown" end
	-- (While its settings are open it may show a made-up flight: a bar naming
	-- another place isn't this one. The name is empty with its Destination off.)
	local name = flightBar.dest:GetText()
	local goal = route and route:match(" > ([^,]+)")
	if name and name ~= "" and goal and name ~= goal then return nil, "bar for " .. name end
	local text = tostring(flightBar.time:GetText() or "")
	local minutes, seconds = text:match("^(%d+):(%d%d)$")
	if not minutes then return nil, "bar says '" .. text .. "'" end
	return minutes * 60 + seconds, "bar says " .. text
end

-- The flight that took off at start, gone seconds ago: how long it takes in all
-- (nil: not known). Looked at once a flight: the answer is kept.
function ns.LeatrixFlightDuration(start, gone)
	if not (ns.db.cardDepartureLeatrix and ns.AddonUp("Leatrix_Plus")) then return nil end
	if start ~= askedFor then
		askedFor = start
		local left, saw = BarSecondsLeft(ns.flight.route)
		ns.leatrixFlightSaw = saw -- (for /cine debug leatrixflight)
		theirs = left and left > 0 and left + gone or nil
	end
	return theirs
end

-- Hide its flight bar (under the setting above, cardDepartureLeatrixHide): its
-- parts at alpha 0, not the bar, whose alpha is its Addon Frames row's. It
-- still runs, so its time left can still be read. Invisible, it takes no mouse
-- (it has it in flight: a drag would move it). Asked as you lose control
-- (CardMoments.lua), as the bar shows, and as either box is clicked.
local hooked, hidden, hadMouse
local function PartsAlpha(alpha)
	for _, part in ipairs({ flightBar:GetRegions() }) do part:SetAlpha(alpha) end
	flightBar.track:SetAlpha(alpha)
end
function ns.RefreshLeatrixBar()
	if not ns.AddonUp("Leatrix_Plus") then return end
	local db = ns.db
	local wanted = db.cardDepartureLeatrixHide and db.cardDepartureLeatrix and ns.Setting("cards")
	if not (wanted or hidden) or not FindFlightBar() then return end
	if not hooked then
		hooked = true
		flightBar:HookScript("OnShow", ns.RefreshLeatrixBar)
	end
	if wanted then
		if not hidden then hidden, hadMouse = true, flightBar:IsMouseEnabled() end
		PartsAlpha(0)
		flightBar:EnableMouse(false)
	else
		hidden = false
		PartsAlpha(1)
		flightBar:EnableMouse(hadMouse)
	end
end

-- Its square minimap's header bar: the map's unnamed child with its backdrop
-- (a plain background in its border's art).
local HEADER_BACK = "chatframebackground$"
local HEADER_EDGE = "ui%-dialogbox%-background%-dark$"
local function IsDarkBar(frame)
	if not Usable(frame) or frame:GetName() or type(frame.GetBackdrop) ~= "function" then return false end
	local ok, back = pcall(frame.GetBackdrop, frame)
	return ok and type(back) == "table" and type(back.bgFile) == "string" and type(back.edgeFile) == "string"
		and back.bgFile:lower():find(HEADER_BACK) ~= nil and back.edgeFile:lower():find(HEADER_EDGE) ~= nil
end
-- In any of its themes (Glass has no background, Blizzard no backdrop): what
-- it anchors the game's tracking button to. Else by the dark bar's backdrop.
local function FindHeaderBar()
	local map = _G.Minimap
	local tracking = type(_G.MinimapCluster) == "table" and _G.MinimapCluster.Tracking
	if Usable(tracking) then
		local _, bar = tracking:GetPoint(1)
		if Usable(bar) and bar ~= map and not bar:GetName() and bar:GetParent() == map then return bar end
	end
	for _, child in ipairs({ map:GetChildren() }) do
		if IsDarkBar(child) then return child end
	end
end

-- Its XP bar's two rows: in an unnamed frame on the screen, told by their
-- parts. nil: not there.
local function IsXpRow(frame)
	return Usable(frame) and type(frame.pct) == "table" and type(frame.segments) == "table"
		and type(frame.skin) == "table" and type(frame.bar) == "table"
end
local function FindXpRows()
	for _, frame in ipairs({ UIParent:GetChildren() }) do
		if Usable(frame) and not frame:GetName() and frame:GetNumChildren() >= 2 then
			local first, second = frame:GetChildren()
			if IsXpRow(first) and IsXpRow(second) then return { first, second } end
		end
	end
end

-- What the addon kit sees differ with it loaded (run q17ae, 2026-12-15).
ns.AddonKitExpect("Leatrix_Plus", "hook.Minimap.SetMaskTexture", "state", "replaced with it loaded: its square map puts its own mask back (Tools/offline/leatrixmask.lua)")
ns.AddonKitExpect("Leatrix_Plus", "hook.SetCVar", "state", "replaced with it loaded (addon kit run q17ae, 2026-12-15)")
ns.AddonKitExpect("Leatrix_Plus", "touch.SetCVar", "sameAsLogin", "replaced with it loaded (addon kit run q17ae, 2026-12-15)")
ns.AddonKitExpect("Leatrix_Plus", "hook.StaticPopup_Show", "state", "replaced with it loaded (addon kit run q17ae, 2026-12-15)")
ns.AddonKitExpect("Leatrix_Plus", "touch.StaticPopup_Show", "sameAsLogin", "replaced with it loaded (addon kit run q17ae, 2026-12-15)")
ns.AddonKitExpect("Leatrix_Plus", "touch.PlayerFrame_ToPlayerArt", "sameAsLogin", "replaced with it loaded (addon kit run q17ae, 2026-12-15)")
ns.AddonKitExpect("Leatrix_Plus", "touch.PlayerFrame_ToVehicleArt", "sameAsLogin", "replaced with it loaded (addon kit run q17ae, 2026-12-15)")
ns.AddonKitExpect("Leatrix_Plus", "touch.AddonCompartmentFrame", "*", "hidden with it loaded (addon kit run q17ae, 2026-12-15)")
ns.AddonKitExpect("Leatrix_Plus", "touch.MinimapCompassTexture", "*", "hidden with it loaded (addon kit run q17ae, 2026-12-15)")
ns.AddonKitExpect("Leatrix_Plus", "touch.GameTimeFrame", "alpha", "0 at rest: its Show header on hover (followed since this pass)")
ns.AddonKitExpect("Leatrix_Plus", "touch.TimeManagerClockButton", "alpha", "0 at rest: its Show header on hover (followed since this pass)")
ns.AddonKitExpect("Leatrix_Plus", "touch.StatusTrackingBarManager", "alpha", "0 for good: its Enhance XP bar hides the game's bars and draws its own (followed since this pass)")

ns.WhenAddonLoads("Leatrix_Plus", function()
	-- The game's header strip: Enhance minimap holds it at its Header opacity
	-- (0 on its square map, under its own bar), so the header fade leaves it
	-- (Frames.lua), or it came back at full over Leatrix Plus's.
	local zone = type(_G.MinimapCluster) == "table" and _G.MinimapCluster.ZoneTextButton
	if On("MinimapModder") and type(zone) == "table" and type(zone.StateTexture) == "table" then
		ns.headerArtLeftAlone = ns.headerArtLeftAlone or {}
		ns.headerArtLeftAlone[zone.StateTexture] = true
	end
	-- (Followed whether Show header on hover is on or not: its box takes
	-- effect with no reload. A hook on four of the game's frames.)
	if On("MinimapModder") then
		local tracking = type(_G.MinimapCluster) == "table" and _G.MinimapCluster.Tracking
		if Usable(zone) then ns.FollowFrameAlpha(zone) end
		if Usable(tracking) then ns.FollowFrameAlpha(tracking) end
		ns.FollowOwnAlpha({ "GameTimeFrame", "TimeManagerClockButton" }, true)
		if On("MiniHeaderOnHover") then
			local rides = ns.headerArtRides or {}
			ns.headerArtRides = rides
			for _, frame in ipairs({ zone or false, tracking or false, _G.GameTimeFrame or false }) do
				if frame then rides[frame] = true end
			end
		end
	end
	local headerBar, bagHooked
	-- (Its XP bar is made as it loads: looked for in the first scans only.)
	local xpLooks = On("EnhanceXPBar") and 10 or 0
	ns.AddScanner(function()
		if xpLooks > 0 then
			xpLooks = xpLooks - 1
			local rows = FindXpRows()
			if rows then
				xpLooks = 0
				ns.StatusBars.ReplaceRows(rows)
			end
		end
		if not On("MinimapModder") then return end
		if On("SquareMinimap") and not headerBar and type(Minimap) == "table" and Minimap.GetChildren then
			headerBar = FindHeaderBar()
		end
		if headerBar and not ns.IsFaded(headerBar) then
			ns.AddFoundFrame(headerBar, "minimapheader", true, true)
		end
		local bag = _G.LeaPlusGlobalMinimapCombinedButtonFrame
		if On("MinimapButtonBag") and Usable(bag) then
			if not ns.IsFaded(bag) then ns.AddFoundFrame(bag, "minimapaddons", true, true) end
			-- (Shown before it takes the buttons, which are hidden till then:
			-- let go there, or they ignored its fade in, at full from its first
			-- moment, till the next scan. Run q0d82.)
			if not bagHooked then
				bagHooked = true
				bag:HookScript("OnShow", function()
					ns.LetGoOf("minimapaddons", function(frame)
						return frame ~= bag and ns.IsAddonMapButton(frame) and not ns.Flag(frame:IsShown())
					end)
				end)
			end
		end
	end)

	-- (Another support file's keeper, DaylightUI's, asked first.)
	local before = ns.layoutKeeper
	ns.layoutKeeper = function()
		local other = before and before()
		if other then return other end
		local db = _G.LeaPlusDB
		local name = type(db) == "table" and db.EditModeLayoutName
		if On("SetEditModeLayout") and type(name) == "string" and name:match("%S") then
			return LABEL
		end
		return nil
	end

	ns.AddConflict({ key = "style:tooltip", addon = LABEL, label = "Tooltip look", group = "style", noBoth = true,
		styleSwitch = "tooltipStyle",
		about = "How tooltips look: the Interface hub's Tooltip Style page, or Leatrix Plus's tooltip backgrounds " ..
			"tinted blue or red by faction (Enhance tooltip)",
		theirs = function() return On("TipModEnable") and On("TipBackSimple") end,
		ours = function() return ns.StyleOn("tooltipStyle") end,
		onPick = function() if ns.RefreshTooltipStyle then ns.RefreshTooltipStyle() end end })

	ns.AddConflict({ key = "style:minimap", addon = LABEL, label = "Minimap look", group = "style", noBoth = true,
		about = "Its square minimap: left as Leatrix Plus draws it, or also colored by the Style hub's Minimap " ..
			"page, which puts its ring and buttons in the theme's color",
		theirs = function() return On("MinimapModder") and On("SquareMinimap") end,
		ours = function() return ns.StyleOn("minimapStyle") end,
		onPick = function() if ns.RefreshMinimapStyle then ns.RefreshMinimapStyle() end end })
end)
