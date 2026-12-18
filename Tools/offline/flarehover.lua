-- FlareUI's buffs hover and an addon's cast bar while faded (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/flarehover.lua [forever|retail] < /dev/null
-- Run qd39c (2026-12-10): the mouse on FlareUI's buffs, faded in CineMode, the
-- game saying the world was under it; ns.IsEntryHovered looked for a buff icon
-- taking the mouse, found none, and the Buffs hover group never came up. Its
-- buffs are now hovered by their rect (ns.HOVER_BY_RECT, Support/FlareUI.lua);
-- the game's buffs keep the icon test.
-- Run qb4ff (2026-12-10): FlareUI's cast bar, shown for a cast while its row
-- faded in, was hidden at once as "idle" (it has no casting field), and stayed
-- hidden the whole cast. castBars.HideIfIdle now hides only the game's bars.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local cx, cy = 0, 0
-- (A new time each ask: the frame under the mouse is kept for one frame's time.)
local now = 100
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() now = now + 0.01 return now end
	GetCursorPosition = function() return cx, cy end
	InCombatLockdown = function() return false end
end)
-- luacheck: pop
local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end

-- A frame on a pretend screen: its rect, whether it takes the mouse; the world under the mouse.
local function Make(name, parent, rect, mouse)
	local frame = CreateFrame("Frame", name, parent or UIParent)
	frame:Show()
	frame.GetRect = function() return rect[1], rect[2], rect[3], rect[4] end
	frame.GetEffectiveScale = function() return 1 end
	frame.IsVisible = function() return true end
	frame.IsMouseEnabled = function() return mouse end
	-- (Frames.lua IsIconNear asks motion first since 986808b0: the stand-in answers as the game's icons do.)
	frame.IsMouseMotionEnabled = function() return mouse end
	frame.IsForbidden = function() return false end
	frame.IsMouseOver = function(_, top, bottom, left, right)
		return cx >= rect[1] + (left or 0) and cx <= rect[1] + rect[3] + (right or 0)
			and cy >= rect[2] + (bottom or 0) and cy <= rect[2] + rect[4] + (top or 0)
	end
	return frame
end
rawset(_G, "GetMouseFoci", function() return { WorldFrame } end)
rawset(_G, "GetMouseFocus", function() return WorldFrame end)

-- FlareUI's buffs: a box whose icons never take the mouse (as the game reports them).
local flare = Make("FlareUI_Buffs", UIParent, { 1000, 700, 200, 40 }, false)
Make(nil, flare, { 1000, 700, 32, 32 }, false)
local flareEntry = { frame = flare, name = "FlareUI_Buffs", group = "buffs", alpha = 0 }
-- The game's buffs: one icon that takes the mouse.
local gameBuffs = Make("CineTestBuffFrame", UIParent, { 200, 700, 200, 40 }, false)
local holder = Make(nil, gameBuffs, { 200, 700, 32, 32 }, false)
Make(nil, holder, { 200, 700, 32, 32 }, true)
local gameEntry = { frame = gameBuffs, name = "CineTestBuffFrame", group = "buffs", alpha = 0 }

local was = ns.HOVER_BY_RECT.FlareUI_Buffs
ns.HOVER_BY_RECT.FlareUI_Buffs = nil
cx, cy = 1010, 710
Check(not ns.IsEntryHovered(flareEntry), "before: FlareUI's buffs not hovered by the icon test (run qd39c)")
ns.HOVER_BY_RECT.FlareUI_Buffs = true
Check(ns.IsEntryHovered(flareEntry) == true, "FlareUI's buffs: the mouse in their box counts")
cx, cy = 1250, 710
Check(not ns.IsEntryHovered(flareEntry), "FlareUI's buffs: the mouse outside their box doesn't")
cx, cy = 1010, 710
rawset(_G, "GetMouseFoci", function() return { UIParent } end)
rawset(_G, "GetMouseFocus", function() return UIParent end)
Check(not ns.IsEntryHovered(flareEntry), "FlareUI's buffs: another frame on top with the mouse wins")
rawset(_G, "GetMouseFoci", function() return { WorldFrame } end)
rawset(_G, "GetMouseFocus", function() return WorldFrame end)
cx, cy = 210, 710
Check(ns.IsEntryHovered(gameEntry) == true, "the game's buffs: still the icon test, an icon under the mouse")
cx, cy = 380, 710
Check(not ns.IsEntryHovered(gameEntry), "the game's buffs: no icon under the mouse, not hovered (no rect test)")
ns.HOVER_BY_RECT.FlareUI_Buffs = was

-- The cast bars: faded entries, then shown with no cast going. (Frames on and
-- the cast bar's Show in row on, as for a player who fades it.)
ns.db.handleFrames = true
ns.db.handleAddonFrames = true
local showIn = ns.ShowInSectionOn
ns.ShowInSectionOn = function() return true end
local function Bar(name)
	local bar = CreateFrame("StatusBar", name, UIParent)
	bar:Show()
	ns.AddFoundFrame(bar, "castbar", true, true)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == bar then return bar, entry end
	end
end
local addonBar, addonEntry = Bar("FlareUI_UF_PlayerCastBar")
Check(addonEntry ~= nil, "FlareUI's cast bar is faded by us (castbar group)")
local gameBar, gameBarEntry = Bar("PlayerCastingBarFrame")
Check(gameBarEntry ~= nil, "the game's cast bar is faded by us")
if addonEntry and gameBarEntry then
	addonEntry.alpha, gameBarEntry.alpha = 0.3, 0.3
	ns.ReapplyCastBar(addonBar)
	Check(addonBar:IsShown() == true, "an addon's cast bar shown while its row fades in stays shown (run qb4ff)")
	ns.ReapplyCastBar(gameBar)
	Check(gameBar:IsShown() == false, "the game's idle cast bar, faded, is still hidden (its own fade-out skipped)")
	gameBar:Show()
	gameBar.casting = true
	ns.ReapplyCastBar(gameBar)
	Check(gameBar:IsShown() == true, "the game's cast bar mid-cast stays shown")
end

-- The game's quest tracker (run q799d: our Quests row put it back to alpha 1
-- over FlareUI's). Faded by us first, as at login; then FlareUI loads, its
-- tracker made but not shown yet; then shown: from the next scan the game's
-- is let go and back at 0, never faded by us again.
local game = CreateFrame("Frame", "ObjectiveTrackerFrame", UIParent)
rawset(_G, "ObjectiveTrackerFrame", game)
-- (The stand-in frames don't keep an alpha: this one does.)
game.SetAlpha = function(self, alpha) self.keptAlpha = alpha end
game.GetAlpha = function(self) return self.keptAlpha or 1 end
game:Show()
game:SetAlpha(1)
ns.db.handleQuests = true
local pageOn = ns.PageOn
ns.PageOn = function() return true end
local added = ns.AddFoundFrame(game, "quests")
ns.PageOn = pageOn
print(("  (the game's tracker: added %s, ignored %s, left alone %s, SetAlpha %s)"):format(tostring(added),
	tostring(ns.db.ignoredFrames.ObjectiveTrackerFrame), tostring(ns.IsLeftAlone("ObjectiveTrackerFrame")),
	tostring(game.SetAlpha ~= nil)))
-- (Its quest item buttons: none. The stand-in _G makes up any name asked.)
rawset(_G, "FlareUI_TrackerItem1", false)
-- (FlareUI support's scanner, run alone: the whole scan never ends here.)
local scans = {}
local addScanner = ns.AddScanner
ns.AddScanner = function(fn) scans[#scans + 1] = fn return addScanner(fn) end
local function Scan()
	for _, fn in ipairs(scans) do fn() end
end
Check(ns.IsFaded(game), "the game's tracker faded by us before FlareUI loads")
local ours = CreateFrame("Frame", "FlareUI_ObjectiveTracker", UIParent)
rawset(_G, "FlareUI_ObjectiveTracker", ours)
ours:Hide()
wow.Fire("ADDON_LOADED", "FlareUI")
Check(ns.HOVER_BY_RECT.FlareUI_Buffs == true and ns.HOVER_BY_RECT.FlareUI_Debuffs == true,
	"FlareUI's buffs and debuffs hovered by their rect once it loads")
Check(#scans > 0, "FlareUI support adds its scanner", #scans)
Scan()
Check(ns.IsFaded(game) and not ns.FlareKeptTracker(), "its tracker not shown: the game's still faded by us")
ours:Show()
Scan()
Check(ns.FlareKeptTracker() and ns.IsLeftAlone("ObjectiveTrackerFrame") and not ns.IsFaded(game),
	"its tracker shown: the game's let go")
Check(game:GetAlpha() == 0, "and the game's back at alpha 0", game:GetAlpha())
ns.PageOn = function() return true end
ns.AddFoundFrame(game, "quests")
ns.PageOn = pageOn
Check(not ns.IsFaded(game), "a later scan finding it doesn't fade it again")
ns.ShowInSectionOn = showIn

-- Its own action bars and gryphons (run q76af: bars 1-3 up in CineMode, ours
-- not on them): each in the row of the game's bar it stands for, and hovered
-- as that row; the gryphons with the bar art (hovering them is bar 1's).
local function RowLists(key, name)
	for _, item in ipairs(ns.COMBAT_SHOW) do
		if item.key == key then
			for _, listed in ipairs(item.frames or {}) do
				if listed == name then return true end
			end
		end
	end
	return false
end
local BAR_ROWS = { "mainbar", "bottomleft", "bottomright", "right1", "right2", "bar6", "bar7", "bar8" }
for n, key in ipairs(BAR_ROWS) do
	local name = "FlareUI_ActionBar" .. n
	Check(RowLists(key, name), ("%s listed in the %s row"):format(name, key))
	local row = ns.HoverRowFor({ name = name, group = (n == 4 or n == 5) and "sidebars" or "bars" })
	Check(row == key, ("%s hovers as the %s row"):format(name, key), row)
end
-- (The art row goes by its group, barart, not names: the gryphons join the
-- group, and hovering them is as the group's.)
for _, side in ipairs({ "Left", "Right" }) do
	local name = "FlareUI_Gryphon" .. side
	local row = ns.HoverRowFor({ name = name, group = "barart" })
	Check(row == ns.HoverRowFor({ name = "SomeBarArt", group = "barart" }), name .. " hovers as the bar art does", row)
end

-- Its small bars (stance up in CineMode, the user 2026-12-10): stance, pet
-- and totem bars in the rows of the game's, hovered as them; the possess bar
-- (no row of ours, as the game's) in the bars group.
for _, pair in ipairs({ { "stance", "FlareUI_StanceBar", "bars" }, { "pet", "FlareUI_PetBar", "bars" },
	{ "totems", "FlareUI_TotemBar", "totems" } }) do
	local key, name, group = pair[1], pair[2], pair[3]
	Check(RowLists(key, name), ("%s listed in the %s row"):format(name, key))
	local row = ns.HoverRowFor({ name = name, group = group })
	Check(row == key, ("%s hovers as the %s row"):format(name, key), row)
end
local possessRow = ns.HoverRowFor({ name = "FlareUI_PossessBar", group = "bars" })
Check(possessRow == ns.HoverRowFor({ name = "PossessActionBar", group = "bars" }),
	"FlareUI_PossessBar hovers as the game's possess bar", possessRow)

-- The FlareUI test's sweep of what's still drawn where the bars were
-- (Dev/FlareUISupportTest.lua BandFrames): q1dae stopped on a restricted
-- frame's GetRect, qb74c on a frame with no effective alpha. A list with each,
-- a secret rect, and one plain frame in the band: only that one named, the
-- erroring one counted, nothing stops.
if ns.FlareBandFrames then
	local function Fake(name, rect, alpha, opts)
		opts = opts or {}
		return {
			IsForbidden = function() return false end,
			IsVisible = function() return true end,
			GetEffectiveAlpha = function() return alpha end,
			GetRect = function()
				if opts.restricted then error("Can't measure restricted regions") end
				if rect then return rect[1], rect[2], rect[3], rect[4] end
			end,
			GetEffectiveScale = function() return 1 end,
			GetParent = function() return nil end,
			GetName = function() return name end,
			GetDebugName = function() return name or "?" end,
			GetFrameStrata = function() return "MEDIUM" end,
			IsMouseEnabled = function() return false end,
		}
	end
	rawset(_G, "GetScreenWidth", function() return 1000 end)
	rawset(_G, "GetScreenHeight", function() return 500 end)
	local scale = rawget(UIParent, "GetEffectiveScale")
	rawset(UIParent, "GetEffectiveScale", function() return 1 end)
	local list = {
		Fake("Restricted", { 400, 0, 200, 40 }, 1, { restricted = true }),
		Fake("NoAlpha", { 400, 0, 200, 40 }, nil),
		Fake("NoRect", nil, 1),
		Fake("Secretish", { 400, 0, "x", 40 }, 1),
		Fake("OutOfBand", { 0, 300, 200, 40 }, 1),
		Fake("TheBox", { 400, 5, 200, 40 }, 1),
	}
	rawset(_G, "EnumerateFrames", function(after)
		if not after then return list[1] end
		for i, f in ipairs(list) do
			if f == after then return list[i + 1] end
		end
	end)
	local ok, drawn, refused = pcall(ns.FlareBandFrames)
	rawset(UIParent, "GetEffectiveScale", scale)
	Check(ok, "band sweep: no frame stops it", not ok and drawn or nil)
	Check(ok and #drawn == 1 and drawn[1]:find("^TheBox") ~= nil, "band sweep: only the frame in the band named",
		ok and table.concat(drawn, " | ") or nil)
	Check(ok and refused == 1, "band sweep: the restricted frame counted", refused)
else
	Check(false, "ns.FlareBandFrames there (Dev/FlareUISupportTest.lua loaded by CinematicDev.toc)")
end

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)
