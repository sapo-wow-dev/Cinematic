-- Edit Mode layouts: Cinematic's own (EDIT_MODE_LAYOUTS: one, on WoW Forever,
-- since 2026-12-13; the older ones only known), made only
-- once a profile that uses it is picked (never just for installing: a
-- player's report 2026-11-17 found three new layouts they never asked for),
-- and switching to a profile's (ns.ApplyProfileLayout). A built-in profile whose
-- layout module names one (db.editModeLayout) switches Edit Mode to it when
-- it's picked, making it first if it isn't there; a profile without one
-- puts back the layout the player was on before. The dev build's Dev page
-- has a button per layout to make it or bring it up to date.
--
-- Each is the game's own: an account layout listed in Edit Mode beside the
-- player's, which they can change there like any other. Making one never
-- touches their layouts, and one with a design is made on a copy of theirs
-- (OwnBase), so only our frames move. Edit Mode only takes one made or brought up to date
-- this session after a reload (and saving there before then would put its
-- old copy back), so switching to one offers a reload (madeNow).

local _, ns = ...
local CreateFrame = ns.TimedFile("Profiles/Layouts.lua")
local L = ns.L

-- (What the code, profiles and share codes call it. Edit Mode and our menus
-- say "Cinematic" since 2026-12-13, the user: ns.LAYOUT_SHOWN, below.)
ns.LAYOUT_NAME = "Retail Inspired"

-- Cinematic's own layouts' old names, and what they're called now: one
-- still under its old name counts as the new one, and is renamed in Edit
-- Mode on logging in (RenameOld; Edit Mode shows the old name till the
-- next reload) and in saved profiles (Core.lua).
ns.LAYOUT_RENAMED = {
	CINE_FOREVER_RETAIL_LAYOUT = "Retail Inspired",
	CINE_PURE_CINEMA_LAYOUT = "Personal Resource Centered",
}

-- The name one of ours has in Edit Mode, when it isn't the code's. A layout
-- of the player's own can have that name already: theirs is never taken for
-- ours (Reset deletes ours, Regenerate writes over it), and ours keeps the
-- code's name in Edit Mode beside it. Ours is known by db.cinematicLayoutV1
-- (set as we write the name); without it (the layouts are the account's, the
-- settings this PC's: a reinstall, a second PC) by what's in it (LooksOurs).
ns.LAYOUT_SHOWN = not ns.isRetail and { [ns.LAYOUT_NAME] = "Cinematic" } or {}
local SHOWN_NAME = ns.LAYOUT_SHOWN[ns.LAYOUT_NAME]
local LooksOurs -- (below the designs)
local notOurs   -- (true: looked at this session, the player's own)
-- Cost: a compare per layout; the look inside once a session at most, and
-- only for a layout with that name and no mark.
local function ShownIsOurs(layout)
	if not ns.db then return false end
	if ns.db.cinematicLayoutV1 then return true end
	if notOurs then return false end
	if LooksOurs(layout) then
		ns.db.cinematicLayoutV1 = true
		return true
	end
	notOurs = true
	return false
end

-- A saved layout's name as the code has it: ours by the code's name, whatever
-- Edit Mode says; the player's own as it is.
local function Named(layout)
	local name = layout.layoutName
	if name == SHOWN_NAME and name ~= nil and ShownIsOurs(layout) then return ns.LAYOUT_NAME end
	return ns.LAYOUT_RENAMED[name] or name
end
ns.LayoutKey = Named -- (the dev tests)

-- The name to save one of ours under (name: the code's): the shown one,
-- unless another layout (not the one at index) has it.
local function SaveName(info, name, index)
	local shown = ns.LAYOUT_SHOWN[name]
	if not shown then return name end
	for i, layout in ipairs(info.layouts) do
		if i ~= index and layout.layoutName == shown then return name end
	end
	return shown
end

local function AccountType()
	return Enum.EditModeLayoutType and Enum.EditModeLayoutType.Account or 1
end

local function Presets()
	local manager = _G.EditModePresetLayoutManager
	return manager and manager:GetCopyOfPresetLayouts() or {}
end

-- The saved layouts (not the presets), and a layout's place among them (nil: none).
local function FindLayout(name)
	local info = C_EditMode.GetLayouts()
	for i, layout in ipairs(info.layouts) do
		if Named(layout) == name then return info, i end
	end
	return info, nil
end

-- A whole-UI addon keeping Edit Mode on a layout of its own (ns.layoutKeeper,
-- set by its support file: fn() -> its name while it does). Profiles' layouts
-- are left to it then: it puts its own back on every login, so the two
-- would take turns, each asking for a reload.
local function KeptBy()
	local keeper = ns.layoutKeeper
	return keeper and keeper() or nil
end
local keptSaid = false
local function LeftToKeeper()
	local keeper = KeptBy()
	if keeper and not keptSaid then
		keptSaid = true
		ns.Log("state", "edit mode layout left to " .. keeper)
	end
	return keeper ~= nil
end

-- A layout's number for SetActiveLayout by name (a preset's too); nil if gone.
local function IndexOf(info, name)
	local presets = Presets()
	for i, preset in ipairs(presets) do
		if preset.layoutName == name then return i end
	end
	for i, layout in ipairs(info.layouts) do
		if Named(layout) == name then return #presets + i end
	end
end

-- A layout's name by its SetActiveLayout number (a preset's too).
local function NameAt(info, index)
	if not index then return nil end
	local presets = Presets()
	if index <= #presets then return presets[index].layoutName end
	local layout = info.layouts[index - #presets]
	return layout and Named(layout)
end

-- Whether a layout's a gamepad-style one (the game's Gamepad preset, WoW Forever): not one to go back
-- to, nor make ours on, with a mouse.
local function PadStyled(info, name)
	local pad = Enum.InputDeviceInterfaceType and Enum.InputDeviceInterfaceType.Gamepad
	if not (pad and name) then return false end
	for _, preset in ipairs(Presets()) do
		if preset.layoutName == name then return preset.interfaceStyle == pad end
	end
	for _, layout in ipairs(info.layouts) do
		if Named(layout) == name then return layout.interfaceStyle == pad end
	end
	return false
end

-- The active layout's name.
local function ActiveName(info)
	return NameAt(info, info.activeLayout)
end

-- The active layout's name (nil: no Edit Mode here).
function ns.ActiveLayoutName()
	if not (C_EditMode and C_EditMode.GetLayouts) then return nil end
	return ActiveName(C_EditMode.GetLayouts())
end

-- A profile's layout (db.editModeLayout) as the name to go to. A preset
-- (ns.LAYOUT_PRESET): the one the player is on now, or was on before a
-- profile switched it, else the first (Modern); nil: the game has none.
local function Target(info, name)
	if name ~= ns.LAYOUT_PRESET then return ns.LAYOUT_RENAMED[name] or name end
	local presets = Presets()
	local active = info.activeLayout
	if active and presets[active] then return presets[active].layoutName end
	for _, preset in ipairs(presets) do
		if preset.layoutName == ns.chardb.layoutOwn then return preset.layoutName end
	end
	return presets[1] and presets[1].layoutName
end

-- Shows or hides the extra action bars to match the game's toggles (bar 2 =
-- toggles[1]) without a reload. Not MultiActionBar_Update: called from here it
-- taints the bars' buttons, and their cooldowns then error on secret values.
-- A visibility state driver set and cleared at once instead: the game's
-- SecureStateDriverManager shows or hides the bar from its own secure code.
-- False when it can't (in a fight, a vehicle or override bar up, a bar
-- missing): the game shows them as toggled on the next reload.
local TOGGLE_BARS = { "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
	"MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7" }
local function ShowToggledBars(toggles)
	if InCombatLockdown() or not (RegisterStateDriver and UnregisterStateDriver) then return false end
	local main = _G.MainActionBar or _G.MainMenuBar
	if not (main and main:IsShown()) then return false end
	local ok = true
	for i, name in ipairs(TOGGLE_BARS) do
		local bar = _G[name]
		local want = toggles[i] and true or false
		if toggles[i] ~= nil and not bar then
			ok = false
		elseif bar and bar:IsShown() ~= want then
			RegisterStateDriver(bar, "visibility", want and "show" or "hide")
			UnregisterStateDriver(bar, "visibility")
			if bar:IsShown() ~= want then ok = false end
		end
	end
	return ok
end

-- The action bars one of ours lays out (def.bars: 2 = MultiBarBottomLeft, 3 =
-- MultiBarBottomRight...), switched on when it's switched to: they're the
-- game's Action Bars options, not part of a layout. The ones Cinematic
-- switched on (chardb.layoutBarsOn) go back off on any other layout.
local function SyncBars(name)
	if not (GetActionBarToggles and SetActionBarToggles) or not ns.chardb then return end
	local def = name and ns.EDIT_MODE_LAYOUTS[name]
	local bars = def and def.bars
	if type(bars) == "function" then bars = bars() end
	local toggles = { GetActionBarToggles() }
	local on = ns.chardb.layoutBarsOn or {}
	local changed = false
	if bars then
		for _, bar in ipairs(bars) do
			if toggles[bar - 1] == false then
				toggles[bar - 1], on[bar] = true, true
				changed = true
			end
		end
	else
		for bar in pairs(on) do
			if toggles[bar - 1] then
				toggles[bar - 1] = false
				changed = true
			end
		end
		on = {}
	end
	ns.chardb.layoutBarsOn = next(on) and on or nil
	if not changed then return end
	SetActionBarToggles(unpack(toggles))
	local shown = ShowToggledBars(toggles)
	if not shown then
		ns.AskReload("bars", L["show this layout's action bars"], StaticPopupDialogs.CINEMATIC_BARS_RELOAD.text)
	end
	ns.Log("state", "edit mode layout action bars: " .. (def and "on" or "back off")
		.. (shown and " (shown now)" or " (after a reload)"))
end

-- The XP bar's rested part redrawn when Edit Mode resizes the bars (q86d2:
-- after a switch from full width to Retail Inspired's 50%, the rested fill
-- stayed 761 wide and its tick past the bar's end until a reload or the
-- next XP or rested event: Blizzard's ExpBar.lua sizes them from the bar's
-- width only on those events, never on a resize). Hooked, so it runs only
-- when the game resizes the bars: a layout switch, Edit Mode, gamepad mode.
for _, key in ipairs({ "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }) do
	local container = _G[key]
	if container and container.ResizeContainerBars and type(container.bars) == "table" then
		hooksecurefunc(container, "ResizeContainerBars", function(self)
			for _, bar in pairs(self.bars) do
				if bar.ExhaustionTick and bar.UpdateTick then bar:UpdateTick() end
			end
		end)
	end
end

-- Forever's gryphons ask again whether they fit on screen a frame after a
-- layout switch (the user 2026-12-09: Cinematic layout on then off left
-- the left gryphon hidden). Each is an Edit Mode system of its own, hidden
-- by the game when it wouldn't fit left (or right) of bar 1
-- (Camelot/MainMenuBarEndCaps.lua's DoesFitOnScreen) or by its Hidden
-- setting, checked only at a setting change, Edit Mode or a resize: at the
-- switch, mid-move, the left one read as not fitting and stayed hidden.
-- Run q8cb5: both switches back from the Shoulder Cam layout to yours had
-- this bring the left gryphon back, the right never needed it. Their own
-- check, as the game runs it after a resize (ns.endCapRechecks: what it
-- changed, for the gryphons test step). Cost: once per switch, two rect
-- reads; nothing on retail (no UpdateVisibility there).
ns.endCapRechecks = {}
local function RecheckEndCaps()
	local caps = _G.MainActionBar and _G.MainActionBar.EndCaps
	if not caps then return end
	for _, key in ipairs({ "LeftEndCap", "RightEndCap" }) do
		local cap = caps[key]
		if cap and cap.UpdateVisibility then
			local was = cap:IsShown()
			cap:UpdateVisibility()
			if cap:IsShown() ~= was then
				-- (The list only in the dev copy, for its test: never emptied. Checkup 2026-12-09.)
				if ns.isDev then
					ns.endCapRechecks[#ns.endCapRechecks + 1] = ("%.1f %s %s"):format(GetTime(), key,
						cap:IsShown() and "shown" or "hidden")
				end
				ns.Log("state", ("edit mode layout: %s %s on a second look"):format(key, cap:IsShown() and "shown" or "hidden"))
			end
		end
	end
end

-- Switches Edit Mode's layout, with the faded frames at full size for it
-- (Frames.lua: shrunk, they'd keep their old size and place).
local function SetActive(index)
	if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
	C_EditMode.SetActiveLayout(index)
	SyncBars(NameAt(C_EditMode.GetLayouts(), index))
	C_Timer.After(0, RecheckEndCaps)
end
ns.RecheckEndCaps = RecheckEndCaps -- (Dev/WelcomeWinTest.lua's gryphons step)

-- Without an export string: the Modern preset with the dev's changes to it
-- (the layout as it was at 17:30 on 2026-10-20, read from the game's own
-- Edit Mode save). Each: Enum.EditModeSystem, its index (nil: none), where
-- it's anchored (none: where Modern has it), and the settings that differ
-- from Modern (setting = value).
local UNIT_FRAME = Enum.EditModeSystem and Enum.EditModeSystem.UnitFrame or 3
local PARTY = Enum.EditModeUnitFrameSystemIndices and Enum.EditModeUnitFrameSystemIndices.Party or 4
local RAID_STYLE_PARTY = Enum.EditModeUnitFrameSetting and Enum.EditModeUnitFrameSetting.UseRaidStylePartyFrames or 4
-- Only the bars and what hangs on them, and the swing timers' width. The cast bar, swing timers, Cooldown Manager rows and personal
-- resource display stay where the player (or the game) has them: the user 2026-12-13, "update plan to not
-- touch these". Till then a centre stack over bar 2 put the cast bar about 416 up. A layout made before
-- keeps its places till it's made again (Regenerate). The game stacks those frames over bars in its own
-- places only, so its whole stack is raised over ours while the layout's on (ns.LayoutStack's block, below).
local DESIGN = {
	-- (Bar 3's two rows beside bars 1 and 2: its bottom row on bar 1's, and at the
	-- same Icon Size its top row level with bar 2.)
	-- (Bars 2 and 3 2 apart, the gap between buttons in a bar (measured on
	-- Forever, 2026-11-10), so the three look like one block.)
	-- (Bar 1 left of centre by half of bar 3 and the gap, so bars 1-3 together are centred.)
	{ 0, 1, "BOTTOM", "UIParent", "BOTTOM", -141, 42, { [6] = 1 } },        -- action bar 1 (no bar art)
	-- (Bar 2 on bar 1 itself. Till 2026-12-20 it hung from bar 3's top, and a bar 3 with small icons (the
	-- base layout's Icon Size is kept) dropped it onto bar 1: run qd3a8, 44 of 45 covered at 50%.)
	{ 0, 2, "BOTTOMRIGHT", "MainActionBar", "TOPRIGHT", 0, 2 },             -- 2
	{ 0, 3, "BOTTOMLEFT", "MainActionBar", "BOTTOMRIGHT", 2, 0, { [1] = 2 } }, -- 3 (2 rows)
	-- (Stance and pet bars in the same spot above bar 2: a class has one or the other.)
	{ 0, 11, "BOTTOMLEFT", "MultiBarBottomLeft", "TOPLEFT", 0, 4 },         -- stance bar
	{ 0, 12, "BOTTOMLEFT", "MultiBarBottomLeft", "TOPLEFT", 0, 4 },         -- pet bar
	{ 0, 13, "BOTTOMLEFT", "MultiBarBottomLeft", "TOPLEFT", 0, 4 },         -- possess bar
	{ 4, nil, "BOTTOMLEFT", "MultiBarBottomRight", "TOPLEFT", 0, 4 },       -- encounter bar
	{ 9, nil, "BOTTOMLEFT", "MultiBarBottomLeft", "TOPLEFT", 0, 4 },        -- vehicle leave button
	{ 13, nil, "BOTTOMRIGHT", "UIParent", "BOTTOMRIGHT", -2, 2 },           -- micro menu
	{ 14, nil, "BOTTOMRIGHT", "MicroMenuContainer", "TOPRIGHT", 0, 4 },     -- bags
	-- (status bars' setting 3: width, 0 = 50%, 10 = 100%)
	{ 15, 1, "BOTTOM", "UIParent", "BOTTOM", 0, 0, { [3] = 0 } },           -- status bar 1
	{ 15, 2, "BOTTOM", "MainStatusTrackingBarContainer", "TOP", 0, 0, { [3] = 0 } }, -- status bar 2
	{ 25, nil, "BOTTOMLEFT", "MultiBarBottomLeft", "TOPLEFT", 0, 4 },
	{ 26, 1, "RIGHT", "MultiBarBottomLeft", "LEFT", 30, 13, { [0] = 1 } },  -- action bar end caps
	{ 26, 2, "LEFT", "MultiBarBottomRight", "RIGHT", -30, 38.2, { [0] = 1 } },
	-- (No anchor: where the base layout has it. presetOnly: only when made on
	-- a game preset; on the player's own layout their party frames stay as
	-- they set them.)
	{ UNIT_FRAME, PARTY, nil, nil, nil, nil, nil, { [RAID_STYLE_PARTY] = 1 }, presetOnly = true }, -- party frames: raid-style
	-- The swing timers (main hand, off hand, ranged) in the game's stack still, half as wide: setting 3, width, 0
	-- the narrowest (213; the game's 426), as the dev set it on 2026-11-05. (It went with their places on
	-- 2026-12-13, not meant: the user the same day. untouched: only one the player hasn't moved or sized.)
	{ 29, 1, nil, nil, nil, nil, nil, { [3] = 0 }, untouched = true },
	{ 29, 2, nil, nil, nil, nil, nil, { [3] = 0 }, untouched = true },
	{ 29, 3, nil, nil, nil, nil, nil, { [3] = 0 }, untouched = true },
}

-- The personal resource display's system number, by name (none on a client without it):
-- /cine debug layout's.
local PRD_SYSTEM = Enum.EditModeSystem and Enum.EditModeSystem.PersonalResourceDisplay
if not PRD_SYSTEM and Enum.EditModeSystem then
	-- (another name on this client: any with "Personal" in it)
	for key, value in pairs(Enum.EditModeSystem) do
		if type(key) == "string" and key:find("Personal") then PRD_SYSTEM = value end
	end
end

-- Action bars 6-8 at the top middle, not in the middle of the screen where
-- Modern has them. Each from the screen's top, not chained to the one above:
-- these bars are often off, and a bar pinned to one that's off goes to the
-- screen's top left. 50 apart, Modern's own spacing.
DESIGN[#DESIGN + 1] = { 0, 6, "TOP", "UIParent", "TOP", 0, -2 }
DESIGN[#DESIGN + 1] = { 0, 7, "TOP", "UIParent", "TOP", 0, -52 }
DESIGN[#DESIGN + 1] = { 0, 8, "TOP", "UIParent", "TOP", 0, -102 }

-- Cinematic's own layouts, by the code's names. Only one is ever made, on the
-- client it names: its design, changes to the player's own layout (OwnBase;
-- Modern if none): only the frames it lists move, the rest stay where the
-- player had them (party and raid frames, unit frames, minimap, chat...).
-- bars: the action bars it lays out, switched on with it (SyncBars).
-- The others (no design) were made till 2026-12-13 (the user: one layout
-- only). Never made again, but a player still has theirs, so they stay known
-- as ours: switched to while in Edit Mode, never taken for a layout of the
-- player's own (OwnBase, layoutOwn), and deleted by Reset.
ns.EDIT_MODE_LAYOUTS = {
	[ns.LAYOUT_NAME] = { design = DESIGN, bars = { 2, 3 }, client = "forever" },
	["Personal Resource Centered"] = {},
	["Shoulder Cam"] = { bars = { 2, 3 } },
	-- (The dev copy's old Follow HUD: its bars are the ones the layout it was made on switches on.)
	["Follow HUD"] = { bars = function()
		local base = ns.EDIT_MODE_LAYOUTS[ns.chardb and ns.chardb.followHudBase or ""]
		local bars = base and base.bars
		return type(bars) == "table" and bars or nil
	end },
}

-- Whether one of ours can be made on this client.
local function Makeable(name)
	local def = name and ns.EDIT_MODE_LAYOUTS[name]
	return def ~= nil and def.design ~= nil and def.client == ns.CLIENT
end
ns.LayoutMakeable = Makeable

-- A profile's layout as it can be had here: one of ours that isn't in Edit
-- Mode and can't be made is the one that can (retail has none: "", the
-- player's own). Looked up as it's used, never written to the profile: the
-- list can be empty for a moment at login.
local function Available(info, name)
	name = ns.LAYOUT_RENAMED[name] or name -- (a share code or a saved profile from before its new name)
	if name == "" or not ns.EDIT_MODE_LAYOUTS[name] or Makeable(name) or IndexOf(info, name) then return name end
	return Makeable(ns.LAYOUT_NAME) and ns.LAYOUT_NAME or ""
end

-- Whether a layout named as ours is shown is ours: a third of the frames our
-- design places are where it puts them, placed there (the game's own places
-- don't count, so a layout of the player's has none or a few), and there's
-- none under the code's name too (that one's ours then). 80% till 2026-12-13:
-- with 4 of the 18 moved by the player ours was taken for theirs, and a
-- second PC switched them to a new one (checkup 2026-12-13).
function LooksOurs(layout)
	for _, other in ipairs(C_EditMode.GetLayouts().layouts) do
		if (ns.LAYOUT_RENAMED[other.layoutName] or other.layoutName) == ns.LAYOUT_NAME then return false end
	end
	local rows, same = 0, 0
	for _, row in ipairs(DESIGN) do
		if row[3] then
			rows = rows + 1
			for _, system in ipairs(layout.systems or {}) do
				if system.system == row[1] and system.systemIndex == row[2] then
					local a = system.anchorInfo or {}
					if system.isInDefaultPosition == false and a.point == row[3] and a.relativeTo == row[4] and a.relativePoint == row[5]
						and math.abs((a.offsetX or 0) - row[6]) < 1 and math.abs((a.offsetY or 0) - row[7]) < 1 then
						same = same + 1
					end
					break
				end
			end
		end
	end
	return rows > 0 and same >= rows / 3
end

local function Copy(source)
	if type(source) ~= "table" then return source end
	local result = {}
	for k, v in pairs(source) do result[k] = Copy(v) end
	return result
end

-- The layout ours with a design are made on (a copy, safe to change): the
-- player's own, the one named (ns.ResetLayouts: the one they go back to),
-- else the one on now, or, on one of ours, the one before a profile
-- switched to it (chardb.layoutOwn). Never one of ours: Modern then.
-- Second: whether it's a game preset (presetOnly rows apply).
local function OwnBase(name)
	local info = C_EditMode.GetLayouts()
	local function Usable(layoutName)
		return layoutName and not PadStyled(info, layoutName) and not ns.EDIT_MODE_LAYOUTS[layoutName]
	end
	local want = name or ActiveName(info)
	if not Usable(want) then want = ns.chardb and ns.chardb.layoutOwn end
	if Usable(want) then
		for _, layout in ipairs(info.layouts) do
			if Named(layout) == want then return Copy(layout), false, want end
		end
		for _, preset in ipairs(Presets()) do
			if preset.layoutName == want then return preset, true, want end
		end
	end
	local modern = Presets()[1]
	return modern, true, modern and modern.layoutName
end

-- Whether a frame is as the game has it: in its default place, the settings a row would change still Modern's.
local function Untouched(system, row, modern)
	if system.isInDefaultPosition == false then return false end
	for _, games in ipairs(modern.systems or {}) do
		if games.system == row[1] and games.systemIndex == row[2] then
			for _, setting in ipairs(games.settings or {}) do
				if row[8][setting.setting] then
					for _, own in ipairs(system.settings or {}) do
						if own.setting == setting.setting and own.value ~= setting.value then return false end
					end
				end
			end
			return true
		end
	end
	return false
end

-- A design's changes made on a layout (OwnBase's). A system it moves that the
-- layout hasn't got (one saved before the game added it) taken from Modern.
local function ApplyDesign(layout, design, onPreset)
	layout.systems = layout.systems or {}
	local modern
	for _, saved in ipairs(design) do
		local there = false
		for _, system in ipairs(layout.systems) do
			if system.system == saved[1] and system.systemIndex == saved[2] then there = true break end
		end
		if not there then
			modern = modern or Presets()[1] or {}
			for _, system in ipairs(modern.systems or {}) do
				if system.system == saved[1] and system.systemIndex == saved[2] then
					layout.systems[#layout.systems + 1] = Copy(system)
					break
				end
			end
		end
	end
	local found = {}
	for _, system in ipairs(layout.systems) do
		for i, saved in ipairs(design) do
			if (onPreset or not saved.presetOnly)
				and system.system == saved[1] and system.systemIndex == saved[2] then
				found[i] = true
				if saved[3] then
					system.isInDefaultPosition = false
					system.anchorInfo = { point = saved[3], relativeTo = saved[4], relativePoint = saved[5],
						offsetX = saved[6], offsetY = saved[7] }
				end
				local settings = saved[8]
				if settings and saved.untouched and not onPreset then
					modern = modern or Presets()[1] or {}
					if not Untouched(system, saved, modern) then settings = nil end
				end
				for _, setting in ipairs(settings and system.settings or {}) do
					local value = settings[setting.setting]
					if value then setting.value = value end
				end
			end
		end
	end
	for i, saved in ipairs(design) do
		if not found[i] and (onPreset or not saved.presetOnly) then
			ns.Log("state", ("edit mode layout: system %s index %s not in the preset"):format(
				tostring(saved[1]), tostring(saved[2])))
		end
	end
end

-- /cine debug layout: what the game says about Edit Mode and where our layout
-- has the personal resource display.
function ns.DescribeLayouts()
	if not (C_EditMode and C_EditMode.GetLayouts) then ns.Print("no Edit Mode here") return end
	local info = C_EditMode.GetLayouts()
	local names = {}
	for _, layout in ipairs(info.layouts) do names[#names + 1] = Named(layout) end
	ns.Print(("client %s, on %s, saved: %s; in combat %s, Edit Mode open %s"):format(ns.CLIENT,
		tostring(ActiveName(info)), table.concat(names, ", "), tostring(InCombatLockdown()),
		tostring(_G.EditModeManagerFrame and _G.EditModeManagerFrame:IsShown())))
	local keys = {}
	for key, value in pairs(Enum.EditModeSystem or {}) do
		if type(key) == "string" and key:find("Personal") then keys[#keys + 1] = key .. "=" .. tostring(value) end
	end
	ns.Print(("PRD system: %s (enum: %s); profile layout: %s"):format(tostring(PRD_SYSTEM),
		#keys > 0 and table.concat(keys, ", ") or "none", tostring(ns.db and ns.db.editModeLayout)))
	local function Describe(label, layout)
		if not layout then ns.Print("  " .. label .. ": not there") return end
		local systems = {}
		for _, system in ipairs(layout.systems or {}) do
			systems[#systems + 1] = tostring(system.system)
			if system.system == PRD_SYSTEM then
				local a = system.anchorInfo or {}
				ns.Print(("  %s: PRD index %s, default spot %s, %s %s %s %s %s"):format(label,
					tostring(system.systemIndex), tostring(system.isInDefaultPosition), tostring(a.point),
					tostring(a.relativeTo), tostring(a.relativePoint), tostring(a.offsetX), tostring(a.offsetY)))
				return
			end
		end
		ns.Print(("  %s: no PRD system; has %s"):format(label, table.concat(systems, " ")))
	end
	Describe("Modern preset", Presets()[1])
	local _, index = FindLayout(ns.LAYOUT_NAME)
	Describe(ns.LAYOUT_NAME, index and info.layouts[index])
	local frame = _G.PersonalResourceDisplayFrame
	if frame then
		local ok, point, relativeTo, relativePoint, x, y = pcall(frame.GetPoint, frame, 1)
		local relName = ok and relativeTo and relativeTo.GetName and relativeTo:GetName()
		ns.Print(("  PersonalResourceDisplayFrame: shown %s, %s"):format(tostring(frame:IsShown()),
			ok and ("%s %s %s %s %s"):format(tostring(point), tostring(relName or relativeTo),
				tostring(relativePoint), tostring(x), tostring(y)) or "point unreadable"))
		ns.Print(("  system %s, nameplateShowSelf %s, scale %s"):format(tostring(frame.system),
			tostring(GetCVar("nameplateShowSelf")), tostring(frame:GetScale())))
		-- (Edit Mode's own copy of its place: whether the game applied the layout to it)
		local sys = frame.systemInfo
		local a = sys and sys.anchorInfo or {}
		ns.Print(("  its systemInfo: %s, default spot %s, %s %s %s %s %s; isInDefaultPosition %s"):format(
			sys and "yes" or "none", tostring(sys and sys.isInDefaultPosition), tostring(a.point),
			tostring(a.relativeTo), tostring(a.relativePoint), tostring(a.offsetX), tostring(a.offsetY),
			tostring(frame.isInDefaultPosition)))
		local manager = _G.EditModeManagerFrame
		local cached = manager and manager.layoutInfo
		ns.Print(("  Edit Mode's cached layout: %s"):format(cached and tostring(ActiveName(cached)) or "none"))
		for _, entry in ipairs(ns.managed or {}) do
			if entry.frame == frame then
				ns.Print(("  faded entry %s: alpha %s, shrunk %s, saved points %s, parked %s"):format(
					tostring(entry.name or entry.group), tostring(entry.alpha), tostring(entry.shrunk),
					entry.savedPoints and #entry.savedPoints or "none", tostring(ns.IsParked and ns.IsParked(entry))))
			end
		end
	else
		ns.Print("  no PersonalResourceDisplayFrame")
	end
end

-- One of ours as a layout to save. base: the player's layout to make it on
-- (OwnBase; nil: the one on now). Nil for one that can't be made here.
local function BuildLayout(name, base)
	if not Makeable(name) then return nil end
	local layout, onPreset, baseName = OwnBase(base)
	if not layout then return nil end
	ApplyDesign(layout, ns.EDIT_MODE_LAYOUTS[name].design, onPreset)
	ns.Log("state", ("edit mode layout %s made on %s"):format(name, tostring(baseName)))
	layout.layoutName, layout.layoutType = name, AccountType()
	return layout
end
ns.BuildLayout = BuildLayout -- (the dev tests: made, not saved)

-- /cine debug layoutbase: checks ours made on the player's layouts, saving
-- nothing. For each of ours with a design (this client) on each layout the
-- player has (saved and presets): every frame the design doesn't list kept
-- exactly as in that layout, every one it lists moved, the party frames'
-- raid-style as theirs (on a preset: on), and the game reading the result
-- back. Then ours in Edit Mode now against one made on the layout they'd be
-- made on now (OwnBase). Lines in db.layoutBaseLog (/reload to write it), a
-- verdict per check in chat.
function ns.LayoutBaseTest()
	if not (C_EditMode and C_EditMode.GetLayouts) then ns.Print("layoutbase: no Edit Mode here") return end
	local out, fails = {}, 0
	local function Line(text) out[#out + 1] = text end
	local function Verdict(ok, text)
		if not ok then fails = fails + 1 end
		Line((ok and "PASS " or "FAIL ") .. text)
	end
	local function Key(system) return tostring(system.system) .. ":" .. tostring(system.systemIndex) end
	local function Systems(layout)
		local map = {}
		for _, system in ipairs(layout and layout.systems or {}) do map[Key(system)] = system end
		return map
	end
	local function Anchor(a)
		a = a or {}
		return ("%s %s %s %s %s"):format(tostring(a.point), tostring(a.relativeTo), tostring(a.relativePoint),
			tostring(a.offsetX), tostring(a.offsetY))
	end
	local function Describe(system)
		if not system then return "missing" end
		local settings = {}
		for _, s in ipairs(system.settings or {}) do settings[#settings + 1] = s.setting .. "=" .. tostring(s.value) end
		table.sort(settings)
		return ("default %s, %s / %s, settings %s"):format(tostring(system.isInDefaultPosition),
			Anchor(system.anchorInfo), Anchor(system.anchorInfo2), table.concat(settings, " "))
	end
	local function Setting(system, which)
		for _, s in ipairs(system and system.settings or {}) do
			if s.setting == which then return s.value end
		end
	end
	local info = C_EditMode.GetLayouts()
	local presets = Presets()
	local accounts = 0
	for _, layout in ipairs(info.layouts) do
		if layout.layoutType == AccountType() then accounts = accounts + 1 end
	end
	Line(("client %s, in combat %s, Edit Mode open %s, on %s, layoutOwn %s, profile layout %s, account layouts %d"):format(
		ns.CLIENT, tostring(InCombatLockdown()), tostring(_G.EditModeManagerFrame and _G.EditModeManagerFrame:IsShown()),
		tostring(ActiveName(info)), tostring(ns.chardb and ns.chardb.layoutOwn),
		tostring(ns.db and ns.db.editModeLayout), accounts))
	-- (every layout the player has, not ours: the saved ones first, then the presets)
	local bases = {}
	for _, layout in ipairs(info.layouts) do
		if not ns.EDIT_MODE_LAYOUTS[Named(layout)] then
			bases[#bases + 1] = { name = Named(layout), preset = false, kind = layout.layoutType }
		end
	end
	for _, preset in ipairs(presets) do bases[#bases + 1] = { name = preset.layoutName, preset = true } end
	local ours = {}
	for name in pairs(ns.EDIT_MODE_LAYOUTS) do
		if Makeable(name) then ours[#ours + 1] = name end
	end
	table.sort(ours)
	if #ours == 0 then Line("none of ours is made on the player's layout on this client") end
	for _, name in ipairs(ours) do
		local design = ns.EDIT_MODE_LAYOUTS[name].design
		local listed = {}
		for _, row in ipairs(design) do listed[tostring(row[1]) .. ":" .. tostring(row[2])] = row end
		for _, base in ipairs(bases) do
			Line(("-- %s on %s (%s)"):format(name, base.name, base.preset and "preset"
				or ("saved, type " .. tostring(base.kind))))
			local baseLayout, onPreset, baseName = OwnBase(base.name)
			local built = BuildLayout(name, base.name)
			Verdict(baseName == base.name and onPreset == base.preset,
				("base picked: %s (preset %s)"):format(tostring(baseName), tostring(onPreset)))
			if built then
				local before, after = Systems(baseLayout), Systems(built)
				local kept, moved, missing = 0, 0, {}
				for key, system in pairs(before) do
					local row = listed[key]
					local partyOnly = row and row.presetOnly and not onPreset and not row[3]
					if not row or partyOnly then
						if Describe(system) == Describe(after[key]) then
							kept = kept + 1
						else
							Verdict(false, ("%s changed but the design doesn't list it: was %s, now %s"):format(key,
								Describe(system), Describe(after[key])))
						end
					end
				end
				for key, row in pairs(listed) do
					local system = after[key]
					if not system then
						missing[#missing + 1] = key
					elseif row[3] then
						local a = system.anchorInfo or {}
						local ok = a.point == row[3] and a.relativeTo == row[4] and a.relativePoint == row[5]
							and a.offsetX == row[6] and a.offsetY == row[7] and system.isInDefaultPosition == false
						if ok then moved = moved + 1 else
							Verdict(false, ("%s not moved: %s"):format(key, Describe(system)))
						end
					end
				end
				Verdict(true, ("%d of the player's frames kept as they were, %d of ours moved"):format(kept, moved))
				for i = 1, 3 do -- (the swing timers: the game's place, narrow, unless the player's)
					local key = "29:" .. i
					local was, now = before[key], after[key]
					if was and now then
						local own = was.isInDefaultPosition == false or Setting(was, 3) ~= Setting(Systems(presets[1])[key], 3)
						Verdict(now.isInDefaultPosition == was.isInDefaultPosition and Setting(now, 3) == (own and Setting(was, 3) or 0),
							("swing timer %d: width %s, theirs %s%s"):format(i, tostring(Setting(now, 3)), tostring(Setting(was, 3)),
								own and " (their own, kept)" or ""))
					end
				end
				if #missing > 0 then
					table.sort(missing)
					Line("note: on neither this layout nor Modern (no such frame on this client): " .. table.concat(missing, ", "))
				end
				local partyKey = tostring(UNIT_FRAME) .. ":" .. tostring(PARTY)
				local had, has = Setting(before[partyKey], RAID_STYLE_PARTY), Setting(after[partyKey], RAID_STYLE_PARTY)
				-- (on a preset, 1 only where the design turns it on)
				local want = had
				if onPreset and listed[partyKey] and listed[partyKey].presetOnly then want = 1 end
				Verdict(has == want, ("party frames raid-style: theirs %s, ours %s (want %s)"):format(
					tostring(had), tostring(has), tostring(want)))
				local ok, text = pcall(C_EditMode.ConvertLayoutInfoToString, built)
				local back = ok and text and C_EditMode.ConvertStringToLayoutInfo(text)
				Verdict(back ~= nil and #(back.systems or {}) == #(built.systems or {}),
					("the game reads it back: %s, %s systems (built %d)"):format(tostring(back ~= nil),
						tostring(back and #(back.systems or {})), #(built.systems or {})))
			else
				Verdict(false, "not built")
			end
		end
		-- (ours in Edit Mode now, against one made on the layout it'd be made on now)
		local _, index = FindLayout(name)
		local _, onPreset, nowBase = OwnBase(nil)
		if not index then
			Line(("%s: not in Edit Mode (would be made on %s)"):format(name, tostring(nowBase)))
		else
			local saved, fresh = Systems(info.layouts[index]), Systems(BuildLayout(name))
			local differ = {}
			for key, system in pairs(fresh) do
				if Describe(system) ~= Describe(saved[key]) then differ[#differ + 1] = key end
			end
			table.sort(differ)
			Line(("%s in Edit Mode: %s one made on %s (preset %s)%s"):format(name,
				#differ == 0 and "same as" or ("%d frames differ from"):format(#differ), tostring(nowBase),
				tostring(onPreset), #differ > 0 and (": " .. table.concat(differ, ", ")
				.. " (made before, or changed in Edit Mode; Regenerate makes it on " .. tostring(nowBase) .. ")") or ""))
		end
	end
	Line(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
	if ns.db then ns.db.layoutBaseLog = out end
	for _, text in ipairs(out) do
		if text:find("^FAIL") or text:find("^ALL PASS") or text:find("FAIL$") or text:find("in Edit Mode") then
			ns.Print("layoutbase: " .. text)
		end
	end
	ns.Print(("layoutbase: %d lines saved, /reload to write them"):format(#out))
end

-- Ours made or remade this session (by name). Edit Mode keeps the list it
-- read at login, so switching to one of these moves nothing until a reload
-- (tested on Forever: the PRD stayed in Modern's spot, centred after the
-- reload). Switching to one offers that reload (OfferReload), after which
-- it's switched to again (layoutPending).
local madeNow = {}

local function OfferReload(name)
	ns.chardb.layoutPending = name
	-- (Into our one Reload box: with a profile's parts, one box, the user 2026-11-22.)
	ns.AskReload("layout", L["switch Edit Mode layouts"], StaticPopupDialogs.CINEMATIC_LAYOUT_RELOAD.text)
end
ns.OfferLayoutReload = OfferReload -- (the profile parts test: a layout switch's own call)
-- Whether one of ours was made or remade this session (the welcome test's reload probe).
function ns.LayoutMadeNow(name) return madeNow[name] == true end

-- Why layouts can't be changed now (nil: they can).
local function Blocked()
	if not (C_EditMode and C_EditMode.GetLayouts) then return L["this game has no Edit Mode"] end
	if InCombatLockdown() then return L["not in combat"] end
	-- (Ours are mouse layouts: the gamepad UI gets the Gamepad page's, PadUILayouts below.)
	if ns.GamepadUIOn() then return L["not with the gamepad UI on"] end
	local manager = _G.EditModeManagerFrame
	if manager and manager:IsShown() then return L["close Edit Mode first"] end
end

-- One of ours made, or brought up to date, and switched to. true: done (a
-- reload applies it everywhere); false, reason: not.
function ns.MakeLayout(name)
	local blocked = Blocked()
	if blocked then return false, blocked end
	local info, index = FindLayout(name)
	local layout = BuildLayout(name)
	if not layout then return false, L["couldn't read the layout"] end
	layout.layoutName = SaveName(info, name, index)
	if layout.layoutName ~= name then ns.db.cinematicLayoutV1 = true end
	if index then
		info.layouts[index] = layout
	else
		local count = 0
		for _, other in ipairs(info.layouts) do
			if other.layoutType == AccountType() then count = count + 1 end
		end
		local max = Constants.EditModeConsts and Constants.EditModeConsts.EditModeMaxLayoutsPerType or 5
		if count >= max then
			return false, L["you already have %d account layouts in Edit Mode; delete one there first"]:format(max)
		end
		info.layouts[#info.layouts + 1] = layout
	end
	C_EditMode.SaveLayouts(info)
	local active = IndexOf(C_EditMode.GetLayouts(), name)
	-- (whether the game took it: it can refuse a layout without saying)
	ns.Log("state", ("edit mode layout %s %s: %s"):format(name, index and "updated" or "made",
		active and "there" or "NOT there"))
	if not active then return false, L["the game didn't keep the layout"] end
	madeNow[name] = true
	SetActive(active)
	return true
end

-- Whether a layout's in Edit Mode: "active" (on now), "made", or nil (not there).
function ns.LayoutState(name)
	if not (C_EditMode and C_EditMode.GetLayouts) then return nil end
	local info, index = FindLayout(name)
	if not index then return nil end
	return ActiveName(info) == name and "active" or "made"
end

-- One of ours made again from the code (the Customize panel's Regenerate, the
-- Dev page's buttons), undoing changes made to it in Edit Mode, and switched
-- to. Offers a reload (Edit Mode shows its old copy, or none, until then),
-- after which it's switched to again.
function ns.RegenerateLayout(name)
	local ok, reason = ns.MakeLayout(name)
	if not ok then
		ns.Print(reason)
	else
		OfferReload(name)
	end
	return ok
end

-- Ours still under an old name (ns.LAYOUT_RENAMED, or the code's where Edit
-- Mode shows another: ns.LAYOUT_SHOWN) renamed in Edit Mode,
-- unless one's under the new name already. In place, so the numbers
-- SetActiveLayout goes by stay. (Not in combat or with Edit Mode open:
-- the next login then.)
local function RenameOld()
	if Blocked() then return end
	local info = C_EditMode.GetLayouts()
	local taken, renamed = {}, false
	for _, layout in ipairs(info.layouts) do taken[layout.layoutName] = true end
	-- (None named so: ours was deleted, so one named so later is the player's.)
	if SHOWN_NAME and not taken[SHOWN_NAME] then ns.db.cinematicLayoutV1 = nil end
	for i, layout in ipairs(info.layouts) do
		local new = SaveName(info, Named(layout), i)
		if new ~= layout.layoutName and not taken[new] then
			if new == SHOWN_NAME then ns.db.cinematicLayoutV1 = true end
			ns.Log("state", ("edit mode layout renamed: %s to %s"):format(layout.layoutName, new))
			layout.layoutName, taken[new], renamed = new, true, true
		end
	end
	if renamed then C_EditMode.SaveLayouts(info) end
end

-- On logging in (or a reload), once Edit Mode has its layouts: ours under
-- old names renamed (none made here), then the layout just remade, switched to again;
-- otherwise the profile's, as on switching to it. Edit Mode keeps a layout per character,
-- so one logged into from a character on another profile can be on the
-- wrong one (Retail's on a character whose profile isn't Retail).
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_ENTERING_WORLD")
login:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	if not (C_EditMode and C_EditMode.GetLayouts) or not ns.chardb then return end
	local name = ns.chardb.layoutPending
	name = name and ns.LAYOUT_RENAMED[name] or name
	-- (In the gamepad UI: the pending one kept for the login after it's off; the gamepad's layout put on
	-- now, PadUILayouts below.)
	if ns.GamepadUIOn() then
		C_Timer.After(1, function()
			if ns.ProfileChosen() then ns.ApplyProfileLayout() end
		end)
		return
	end
	ns.chardb.layoutPending = nil
	-- (The list can be empty for a moment: on one of the saved ones, so not yet
	-- read. Asked again each second, LIST_TRIES times: read as none, ours was
	-- forgotten as ours and a new one made. Cost: logging in only.)
	local LIST_TRIES, tries = 10, 0
	local function Go()
		local list = C_EditMode.GetLayouts()
		if #list.layouts == 0 and #Presets() > 0 and (list.activeLayout or 0) > #Presets() and tries < LIST_TRIES then
			tries = tries + 1
			C_Timer.After(1, Go)
			return
		end
		RenameOld()
		if not name then
			if ns.ProfileChosen() then ns.ApplyProfileLayout() end
			return
		end
		if InCombatLockdown() or LeftToKeeper() then return end
		local info = C_EditMode.GetLayouts()
		local index = IndexOf(info, name)
		if index and info.activeLayout ~= index then
			SetActive(index)
		end
	end
	C_Timer.After(1, Go)
end)

-- The profile's Edit Mode layout (db.editModeLayout, from its layout module,
-- or picked on the Profiles page): on switching profile (Profiles.lua) and
-- logging in, Edit Mode goes to it, after the fight if in one; one of ours
-- is made if it isn't there. "": the player's own, the one they were on
-- before a profile switched it (chardb.layoutOwn), back; on one of ours with
-- none saved, the first preset (Modern).
-- The gamepad UI on (WoW Forever): the game doesn't switch layouts as it goes on (the one on stays: q0832
-- read our Shoulder Cam layout on after the reload into it), but puts Modern on as it goes off
-- (Blizzard_Gamepad Core.lua). The Gamepad Frames page's Settings tab says which layout it gets
-- (db.padEditModeLayout, the user 2026-12-10: "a dropdown to select what edit mode to use, will default
-- to the games"): ns.PAD_LAYOUT_GAME the game's Gamepad preset, "" none (the one on stays), else one of
-- the player's own by name. The profile's own layout is kept for when it's off (ns.OnGamepadUIChecked
-- puts it back after the game's Modern). Gated by the page, as every row on it (its switch and tab).
-- Cost: one call to the game; a switch only when the layout on isn't the one picked.
ns.PAD_LAYOUT_GAME = "*gamepad"
-- The game's Gamepad preset's name (LAYOUT_STYLE_GAMEPAD), nil where there's none.
local function PadPresetName()
	local pad = Enum.InputDeviceInterfaceType and Enum.InputDeviceInterfaceType.Gamepad
	if not pad then return nil end
	for _, preset in ipairs(Presets()) do
		if preset.interfaceStyle == pad then return preset.layoutName end
	end
end
ns.PadPresetName = PadPresetName -- (Options.lua's dropdown, the welcome window's line)
-- The layout the gamepad UI gets now (nil: none, the one on stays).
function ns.PadLayoutWanted()
	local db = ns.db
	if not (db and C_EditMode and C_EditMode.GetLayouts) then return nil end
	if not (ns.PageOn("handleGamepad") and ns.PageOn("tabOn:Gamepad/tab:2")) then return nil end
	local want = db.padEditModeLayout
	if want == nil or want == "" then return nil end
	if want == ns.PAD_LAYOUT_GAME then return PadPresetName() end
	return IndexOf(C_EditMode.GetLayouts(), want) and want or nil
end
-- The player's own layouts (not ours), for the dropdown.
function ns.PadLayoutChoices()
	local names = {}
	if not (C_EditMode and C_EditMode.GetLayouts) then return names end
	for _, layout in ipairs(C_EditMode.GetLayouts().layouts or {}) do
		local name = Named(layout)
		if not ns.EDIT_MODE_LAYOUTS[name] then names[#names + 1] = name end
	end
	return names
end
local padSaid = nil
-- The gamepad UI on: its layout switched to (when one's picked) and true; false with it off.
local function PadUILayouts()
	if not ns.GamepadUIOn() then return false end
	local want = ns.PadLayoutWanted()
	local info = C_EditMode.GetLayouts()
	local index = want and IndexOf(info, want)
	if index and info.activeLayout ~= index then
		SetActive(index)
		ns.Log("state", "edit mode layout for the gamepad UI: " .. want)
	elseif padSaid ~= (want or "") then
		ns.Log("state", "edit mode layout in the gamepad UI: " .. (want and ("on " .. want) or "left as it is"))
	end
	padSaid = want or ""
	return true
end
-- The gamepad UI checked (Frames.lua: at login and as its bar shows or hides): on a change, the settings
-- that differ by input swapped (Profiles.lua ns.PadValuesSync), and on leaving it the profile's layout
-- put back after the game's Modern. Cost: one call to the game and a compare; a change is rare.
local padUIWas
function ns.OnGamepadUIChecked()
	local on = ns.GamepadUIOn()
	if on == padUIWas then return end
	local first = padUIWas == nil
	padUIWas = on
	if ns.db and ns.PadValuesSync then ns.PadValuesSync() end
	if first then return end -- (the login's: its own handler applies the layout, below)
	ns.Log("state", "gamepad UI " .. (on and "on" or "off"))
	padSaid = nil
	-- (A second on: off, after the game's Modern; on, its own layout picked on the Gamepad page.)
	C_Timer.After(1, function()
		if ns.GamepadUIOn() == on and ns.ProfileChosen and ns.ProfileChosen() then ns.ApplyProfileLayout() end
	end)
end

local afterCombat = CreateFrame("Frame")
afterCombat:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	ns.ApplyProfileLayout()
end)
local missingSaid = {}

function ns.ApplyProfileLayout()
	if not (C_EditMode and C_EditMode.GetLayouts) or not ns.db or not ns.chardb then return end
	if InCombatLockdown() then
		afterCombat:RegisterEvent("PLAYER_REGEN_ENABLED")
		return
	end
	local manager = _G.EditModeManagerFrame
	if manager and manager:IsShown() then return end -- (the player's choosing there)
	if LeftToKeeper() then return end
	if PadUILayouts() then return end
	-- (A newer switch: an older one's "go there after the reload" is over.
	-- Shoulder Cam then Balanced, then Reload UI, went back to Shoulder Cam's
	-- layout; found with the welcome audit 2026-11-22. A new one sets it again.)
	ns.chardb.layoutPending = nil
	-- (And its ask in the Reload box: one this switch needs asks again below.)
	if ns.DropReloadReason then ns.DropReloadReason("layout") end
	local info = C_EditMode.GetLayouts()
	local name = Available(info, ns.db.editModeLayout or "")
	if name == "" then
		local own = ns.chardb.layoutOwn
		ns.chardb.layoutOwn = nil -- (back on it: or, gone, nothing to go back to)
		-- (Not the gamepad UI's own, with a mouse: the first preset then.)
		if PadStyled(info, own) then own = nil end
		local index = own and IndexOf(info, own)
		if not index and ns.EDIT_MODE_LAYOUTS[ActiveName(info) or ""] then
			own = Presets()[1] and Presets()[1].layoutName
			index = own and IndexOf(info, own)
		end
		if index and info.activeLayout ~= index then
			SetActive(index)
			ns.Log("state", "edit mode layout back to: " .. own)
		end
		return
	end
	name = Target(info, name)
	if not name then return end
	-- (the one to go back to: what's on now, unless a profile's switched it already)
	local current = ActiveName(info)
	if not ns.chardb.layoutOwn and current ~= name and not PadStyled(info, current) then ns.chardb.layoutOwn = current end
	local index = IndexOf(info, name)
	if not index then
		if ns.EDIT_MODE_LAYOUTS[name] then
			local ok, reason = ns.MakeLayout(name)
			if ok then
				OfferReload(name)
			else
				ns.Print(L["couldn't add this profile's Edit Mode layout: %s"]:format(reason))
			end
		elseif not missingSaid[name] then
			missingSaid[name] = true
			ns.Print(L["this profile's Edit Mode layout, %s, isn't there; your layout stays as it is"]:format(name))
		end
		return
	end
	if info.activeLayout ~= index then
		SetActive(index)
		ns.Log("state", "edit mode layout: " .. name)
		if madeNow[name] then OfferReload(name) end
	else
		SyncBars(name) -- (on it already: its bars may still be off)
	end
end

-- Resetting Cinematic (ns.ResetAddon): back on the player's own layout (the
-- one before a profile switched it; on one of ours with none saved, the
-- first preset), and every one of Cinematic's own layouts deleted, as the
-- reset's popup says: a profile that uses one makes it again when it's
-- picked. (Till 2026-11-17 they were remade, so a reset before removing
-- the addon still left them all.) Not in combat: false then (and done
-- nothing).
function ns.ResetLayouts()
	if not (C_EditMode and C_EditMode.GetLayouts) or not ns.chardb then return true end
	if InCombatLockdown() then return false end
	local info = C_EditMode.GetLayouts()
	local own = ns.chardb.layoutOwn
	local active = ActiveName(info)
	if KeptBy() then
		own = nil -- (its addon's layout stays on)
	end
	if own and IndexOf(info, own) then
		active = own
	elseif active and ns.EDIT_MODE_LAYOUTS[active] then
		active = Presets()[1] and Presets()[1].layoutName
	end
	ns.chardb.layoutOwn = nil
	local kept, removed = {}, 0
	for _, layout in ipairs(info.layouts) do
		if ns.EDIT_MODE_LAYOUTS[Named(layout)] then
			removed = removed + 1
		else
			kept[#kept + 1] = layout
		end
	end
	if removed > 0 then
		info.layouts = kept
		info.activeLayout = (active and IndexOf(info, active)) or 1
		if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
		C_EditMode.SaveLayouts(info)
		ns.Log("state", ("reset: %d edit mode layout(s) deleted, on %s"):format(removed, tostring(active)))
	end
	local index = active and IndexOf(C_EditMode.GetLayouts(), active)
	if index and C_EditMode.GetLayouts().activeLayout ~= index then SetActive(index) end
	SyncBars(active)
	return true
end

-- Whether ns.ApplyProfileLayout would switch Edit Mode's layout now (one of
-- ours not made yet counts: it's made and switched to).
function ns.LayoutWouldChange()
	if not (C_EditMode and C_EditMode.GetLayouts) or not ns.db or not ns.chardb or InCombatLockdown() then
		return false
	end
	local manager = _G.EditModeManagerFrame
	if manager and manager:IsShown() or KeptBy() or ns.GamepadUIOn() then return false end
	local info = C_EditMode.GetLayouts()
	local name = Available(info, ns.db.editModeLayout or "")
	if name == "" then
		name = ns.chardb.layoutOwn
		if not (name and IndexOf(info, name)) and ns.EDIT_MODE_LAYOUTS[ActiveName(info) or ""] then
			name = Presets()[1] and Presets()[1].layoutName
		end
	else
		name = Target(info, name)
	end
	if not name then return false end
	local index = IndexOf(info, name)
	if not index then return Makeable(name) end
	return info.activeLayout ~= index
end

-- On switching profile: a layout change waits for the UI to fade out first
-- (Core.lua: up to LAYOUT_FADE_MAX), so the frames aren't seen moving; then
-- the profile's preview, if it has one (ns.PreviewProfile). Mid-fight, or
-- no change: as it is.
local LAYOUT_FADE_MAX = 2.5
function ns.SwitchProfileLayout()
	if ns.LayoutWouldChange() then
		ns.layoutFadeUntil = GetTime() + LAYOUT_FADE_MAX
	else
		ns.ApplyProfileLayout()
	end
end

-- (Core.lua, each tick while fading for it: once everything's faded, out of
-- time, or a fight starts.)
function ns.FinishLayoutFade()
	ns.layoutFadeUntil = nil
	ns.ApplyProfileLayout()
	local pending = ns.pendingPreview
	ns.pendingPreview = nil
	if pending then ns.PreviewProfile(pending) end
end

-- The hover groups that go with our layout (Retail group: the menus and XP
-- bar apart from the bars, as our layout puts them in the corner) follow a
-- layout picked in Edit Mode, as they follow the welcome window's switch:
-- off ours, Classic group, only while they're still Retail group as picked
-- (groups you've changed stay); back on ours, Retail group again, only where
-- we changed them (db.layoutGroupsBack[profile], not a profile's setting) and
-- they're still Classic group. (The user 2026-12-21: left with our groups on
-- their own layout, the welcome switch already reading off.)
-- Cost: as Edit Mode closes on a layout onto or off ours, two walks of the
-- hover groups' settings at most; nothing else.
local function OursShown(name)
	return name == ns.LAYOUT_NAME or name == "Shoulder Cam"
end
local function HoverGroupsWithLayout(was, active)
	local db = ns.db
	if not ns.ApplyPart then return end
	local profile = ns.ActiveProfile()
	local marks = db.layoutGroupsBack
	local part, label
	if OursShown(was) and not ns.EDIT_MODE_LAYOUTS[active] then
		-- (Classic group already: with Bartender4 or Dominos, "split" reads as it.)
		if ns.SlotPartMatches("bars", "grouped") or not ns.SlotPartMatches("bars", "split") then return end
		marks = marks or {}
		marks[profile], db.layoutGroupsBack = true, marks
		part, label = "grouped", L["Classic group"]
	elseif OursShown(active) and marks and marks[profile] then
		marks[profile] = nil
		if not next(marks) then db.layoutGroupsBack = nil end
		if not ns.SlotPartMatches("bars", "grouped") then return end
		part, label = "split", L["Retail group"]
	else
		return
	end
	ns.ApplyPart("bars", part)
	ns.Print(L["the %s profile's Hover Groups are now %s"]:format(ns.ProfileLabel(profile), label))
	ns.Log("state", "hover groups with the layout: " .. part)
end

-- Leaving Edit Mode on another layout than the profile's: the profile takes
-- it (a profile that leaves the layout alone stays so; one on the game's
-- own stays so while it's a preset), so logging in, or switching back to the
-- profile, puts the player's own pick back.
-- On "Your own" (""): a layout of the player's stays theirs, nothing to save;
-- one of ours picked there is the profile's from then on. (Not taken, the
-- next login saw one of ours with nothing to go back to and switched to
-- Modern: "Edit Mode keeps resetting to Modern", a player's report 2026-11-14.)
local function AdoptLayout()
	if not ns.db or not ns.chardb or not ns.ProfileChosen() or KeptBy() then return end
	-- (In the gamepad UI: one picked there is the gamepad's (the Gamepad page's dropdown), not the profile's.
	-- Not while the page leaves the layout alone: its dropdown can't be seen then.)
	if ns.GamepadUIOn() then
		local active = ActiveName(C_EditMode.GetLayouts())
		if not active or not (ns.PageOn("handleGamepad") and ns.PageOn("tabOn:Gamepad/tab:2")) then return end
		local value = active == PadPresetName() and ns.PAD_LAYOUT_GAME or active
		local was = ns.db.padEditModeLayout
		if was == "" or was == value or ns.EDIT_MODE_LAYOUTS[active] then return end
		ns.db.padEditModeLayout = value
		ns.Print(L["the gamepad UI now uses the Edit Mode layout %s"]:format(active))
		ns.Log("state", "edit mode layout picked in edit mode, gamepad UI: " .. active)
		if ns.RefreshOptions then ns.RefreshOptions() end
		return
	end
	local info = C_EditMode.GetLayouts()
	local want = Available(info, ns.db.editModeLayout or "")
	local active = ActiveName(info)
	if not active then return end
	if want == "" then
		if not ns.EDIT_MODE_LAYOUTS[active] then return end
	elseif active == Target(info, want) then
		return
	end
	if want == ns.LAYOUT_PRESET and info.activeLayout <= #Presets() then return end
	ns.db.editModeLayout = active
	ns.chardb.layoutOwn = nil -- (the player's pick now: nothing to go back to)
	SyncBars(active)
	-- (By the name Edit Mode has it under.)
	local _, at = FindLayout(active)
	ns.Print(L["the %s profile now uses the Edit Mode layout %s"]:format(
		ns.ProfileLabel(ns.ActiveProfile()), at and info.layouts[at].layoutName or active))
	ns.Log("state", "edit mode layout picked in edit mode: " .. active)
	HoverGroupsWithLayout(want, active)
	if ns.RefreshOptions then ns.RefreshOptions() end
end
ns.AdoptLayout = AdoptLayout -- (the dev test: as Edit Mode closing)
if _G.EditModeManagerFrame and C_EditMode and C_EditMode.GetLayouts then
	_G.EditModeManagerFrame:HookScript("OnHide", AdoptLayout)
end

-- The game's own stack above the bottom bars (BottomManagedFrameContainer: the cast bar, Cooldown Manager
-- rows, Tracked Buffs and swing timers left in their default position) raised over our bars while our layout's
-- on. The game starts it over bar 2, but only over a bar 2 in its own place: ours moves it, so the stack came
-- 35 up, behind the bars (engine rule forever.editmode.bottom-stack-over-default-bars-only). Only the stack
-- moves, the user 2026-12-13: what's in it stays the game's to place, and closes up as one goes, and one the
-- player moved in Edit Mode has left it and stays put. Nothing of it is in DESIGN, nor saved.
-- Its bottom goes CLEAR over the highest bar under it: a bar counts by its place, shown, whatever its alpha,
-- so the UI fading in CineMode never moves the stack. The stance, pet, possess and totem bars, beside it at
-- the left, only when they reach under a frame that can sit as low as they do: the cast bar; the Cooldown
-- Manager's bottom row; what's over that row only with the row off. By their settings, never by what's up now,
-- so a cast, a buff or a fight starting never moves it. (Not by the stack's own empty 573: a shaman's totem bar,
-- under nothing, put it 42 up in run qcd00; the user 2026-12-13: "Yes, remove it".) With Frames follow you
-- sliding any of them they go over those bars, so the bars always count then.
-- On the game's own SetPoint of it, after each: every layout switch, Edit Mode change, bar shown or hidden
-- and /reload comes by there (ManageFramePositions). Off our layout, none of those frames in it (ours from
-- before 2026-12-13 places each itself: raised, the extra action button and talking head came up onto them,
-- checkup 2026-12-13), bar 2 in the game's place, or a vehicle's
-- bar up (which the game counts itself): the game's number stands. Locked in a fight (only with a protected
-- frame in it): put right as the fight ends.
-- Cost: nothing between; at each of the game's placings, or a row or swing timer coming or going, a few fields
-- read and, on our layout, one rect per bar shown and a SetPoint if it moves. No garbage. Never on another client.
do
	local stack = ns.CLIENT == "forever" and _G.BottomManagedFrameContainer
	local CLEAR, WIDE = 10, 573
	local BARS = { "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "StanceBar", "PetActionBar",
		"PossessActionBar", "MultiCastActionBarFrame" }
	local SMALL = 4 -- (the first of those beside it)
	local TIMERS = { "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame" }
	local ROWS = { "UtilityCooldownViewer", "EssentialCooldownViewer", "BuffIconCooldownViewer" } -- (bottom up, under the timers)
	local FOLLOWS = { "shoulderCamFollowCast", "shoulderCamFollowSwing", "shoulderCamFollowEssential",
		"shoulderCamFollowUtility", "shoulderCamFollowBuffIcons" }
	local CAST = 104 -- (half the cast bar's 208)
	local OURS = { "PlayerCastingBarFrame", ROWS[1], ROWS[2], ROWS[3], TIMERS[1], TIMERS[2], TIMERS[3] }
	-- (The totem bar's frame is 230 wide whatever it holds: its buttons, left to right.)
	local TOTEMS = { "MultiCastSummonSpellButton", "MultiCastSlotButton1", "MultiCastSlotButton2", "MultiCastSlotButton3",
		"MultiCastSlotButton4", "MultiCastRecallSpellButton" }
	local games, now      -- the game's last height for it, and the one it has (nil: not placed yet, or not as the game does)
	local placing, slides = false, nil
	local late = CreateFrame("Frame")

	-- (Edit Mode's own list, as it last applied it: no copy of every layout made, as GetLayouts' is.)
	local function OnOurs()
		local manager = _G.EditModeManagerFrame
		local info = manager and not manager.overrideLayoutInfo and manager.layoutInfo
		local layout = info and info.layouts and info.layouts[info.activeLayout]
		if not layout then return false end
		return Named(layout) == ns.LAYOUT_NAME or ns.isDev and ns.db ~= nil and ns.db.layoutStackTest == layout.layoutName
	end
	-- Whether one of the frames it's raised for is still in it (the first one, as a rule: the cast bar).
	local function Holds()
		for _, name in ipairs(OURS) do
			local frame = _G[name]
			if frame and frame.IsInDefaultPosition and frame:IsInDefaultPosition() then return true end
		end
		return false
	end
	local function Slides()
		local db = ns.db
		if not (ns.ApplyShoulderCam and db and db.shoulderCam == true and db.shoulderCamFrames == true) then return false end
		for _, key in ipairs(FOLLOWS) do if db[key] then return true end end
		return false
	end
	local function Plain(value)
		return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
	end

	-- Half the width of what can be in the stack lower than top, its bottom at floor.
	local function Reach(floor, top)
		local half = CAST
		if GetCVarBool("cooldownViewerEnabled") then
			local shows = Enum.CooldownViewerVisibleSetting
			for i, name in ipairs(ROWS) do
				local row = _G[name]
				local when = row and row.visibleSetting
				if row and not row.ignoreFramePositionManager and not (shows and when == shows.Hidden) then
					half = math.max(half, (Plain(row:GetWidth()) or 0) * row:GetScale() / 2)
					-- (Always up, so what's over it is always that much higher. Tracked Buffs: not counted on.)
					if i < 3 and (when == nil or shows and when == shows.Always) then
						floor = floor + (Plain(row:GetHeight()) or 0) * row:GetScale() + (stack.spacing or 0)
						if floor >= top then return half end
					end
				end
			end
		end
		if GetCVarBool("showSwingTimer") then
			for _, name in ipairs(TIMERS) do
				local timer = _G[name]
				if timer and not timer.ignoreFramePositionManager then
					half = math.max(half, (Plain(timer:GetWidth()) or 0) * timer:GetScale() / 2)
				end
			end
		end
		return half
	end

	-- The right end of the totem bar's last button shown (its own units; nil: none placed).
	local function LastTotem()
		for i = #TOTEMS, 1, -1 do
			local button = _G[TOTEMS[i]]
			if button and button:IsShown() then
				local left, _, width = button:GetRect()
				left, width = Plain(left), Plain(width)
				return left and width and (left + width) * button:GetEffectiveScale()
			end
		end
	end

	-- The height it should have.
	local function Wanted()
		local two, vehicle = _G.MultiBarBottomLeft, _G.OverrideActionBar
		if not two or not two.IsInDefaultPosition or two:IsInDefaultPosition() or vehicle and vehicle:IsShown()
			or not OnOurs() or not Holds() then return games end
		local screen, up = UIParent:GetEffectiveScale(), UIParent:IsVisible()
		local middle, quarter = UIParent:GetWidth() / 2, UIParent:GetHeight() / 4
		local want = games
		for i, name in ipairs(BARS) do
			local bar = _G[name]
			-- (The whole UI hidden: by the bar's own switch, or the stack would stay down as it comes back.)
			if bar and bar:IsShown() and (not up or bar:IsVisible()) then
				local left, bottom, width, height = bar:GetRect()
				left, bottom, width, height = Plain(left), Plain(bottom), Plain(width), Plain(height)
				if left and bottom and width and height then
					local scale = bar:GetEffectiveScale() / screen
					left, bottom, width, height = left * scale, bottom * scale, width * scale, height * scale
					-- (One the player put further up the screen isn't under it.)
					if width > 1 and height > 1 and bottom < quarter and bottom + height + CLEAR > want then
						local right, half = left + width, WIDE / 2
						if i >= SMALL then
							if i == #BARS then right = (LastTotem() or right * screen) / screen end
							half = not slides and Reach(want, bottom + height) + CLEAR
						end
						if not half or left < middle + half and right > middle - half then want = bottom + height + CLEAR end
					end
				end
			end
		end
		return want
	end

	local function Place()
		if not games then return end
		slides = Slides()
		local want = Wanted()
		if math.abs(want - now) < 0.5 then return end
		if InCombatLockdown() and stack:IsProtected() then
			late:RegisterEvent("PLAYER_REGEN_ENABLED")
			ns.layoutStackHeld = (ns.layoutStackHeld or 0) + 1 -- (the dev test's)
			return
		end
		placing = true
		stack:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, want)
		placing = false
		now = want
	end

	if stack and stack.SetPoint then
		local function Placed(point, relativeTo, relativePoint, y)
			-- (Not as the game places it: another addon's, left alone.)
			if point ~= "BOTTOM" or relativeTo ~= UIParent or relativePoint ~= "BOTTOM" then
				games, now = nil, nil
				return
			end
			games, now = y or 0, y or 0
			Place()
		end
		hooksecurefunc(stack, "SetPoint", function(_, point, relativeTo, relativePoint, _, y)
			if not placing then Placed(point, relativeTo, relativePoint, y) end
		end)
		-- (What can be in it changes: the Cooldown Manager or swing timer switched on or off, a totem learned. The
		-- game lays the stack out again then, but doesn't place it. The same in and out of a fight: no change.)
		local function Again() if games then Place() end end
		for _, name in ipairs({ ROWS[1], TIMERS[1] }) do
			local frame = _G[name]
			if frame and frame.HookScript then
				frame:HookScript("OnShow", Again)
				frame:HookScript("OnHide", Again)
			end
		end
		if _G.MultiCastActionBarFrame_Update then hooksecurefunc("MultiCastActionBarFrame_Update", Again) end
		-- (Logging in: Edit Mode may have placed it before this file, or before our settings were read.)
		late:RegisterEvent("PLAYER_ENTERING_WORLD")
		late:SetScript("OnEvent", function(self, event)
			self:UnregisterEvent(event)
			-- (Frames follow you ticked or not. Called every 0.2 s as the camera eases: two compares. Here, not
			-- as this file loads: the cameras' files run later, or not at all with them left out.)
			if event == "PLAYER_ENTERING_WORLD" and ns.ApplyShoulderCam then
				hooksecurefunc(ns, "ApplyShoulderCam", function()
					if games and Slides() ~= slides then Place() end
				end)
			end
			if games then
				Place()
			elseif ns.NumPoints(stack) == 1 then
				local point, relativeTo, relativePoint, _, y = stack:GetPoint(1)
				Placed(point, relativeTo, relativePoint, y)
			end
		end)
	end
	-- (The dev test: the game's height for it, and the one it has.)
	function ns.LayoutStack() return games, now end
end

-- Bar 1's page arrows (up/down): Classic Era (1.15.9) puts them on its right,
-- WoW Forever on its left. Moved to the left whenever the game puts them on
-- the right. (Not in combat if the bar's protected; pcall: an anchor can be
-- secret on Forever.)
do
	local bar = not ns.isRetail and _G.MainActionBar
	local arrows = bar and bar.ActionBarPageNumber
	if arrows then
		local moving
		local function OnRight()
			local _, relativeTo, relativePoint = arrows:GetPoint()
			return relativeTo == bar and relativePoint == "BOTTOMRIGHT"
		end
		local function ToLeft()
			if moving or (InCombatLockdown() and arrows:IsProtected()) then return end
			local ok, right = pcall(OnRight)
			if not (ok and right) then return end
			local _, _, _, x, y = arrows:GetPoint()
			moving = true
			arrows:ClearAllPoints()
			arrows:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", -(x or 0), y or 0)
			moving = false
		end
		hooksecurefunc(arrows, "SetPoint", ToLeft)
		ToLeft()
	end
end

ns.OnLanguage(function()
	StaticPopupDialogs.CINEMATIC_LAYOUT_RELOAD = {
		text = L["Edit Mode keeps its old list of layouts until you reload, and saving there before then " ..
			"would undo this. Reload now?"],
		button1 = RELOADUI or L["Reload"], button2 = L["Later"],
		OnAccept = function() ns.Reload() end, cineReload = 1,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
	StaticPopupDialogs.CINEMATIC_BARS_RELOAD = {
		text = L["This Edit Mode layout's action bars come on or off after a reload. Reload now?"],
		button1 = RELOADUI or L["Reload"], button2 = L["Later"],
		OnAccept = function() ns.Reload() end, cineReload = 1,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
end)
