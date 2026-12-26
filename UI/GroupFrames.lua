-- Cinematic: the party and raid frames, for the Party & Raid Frames page's lines (UI/ShowPagesMore.lua). Which frames
-- draw your group (the game's, raid style or not, or an addon's), which of them are on screen now, and the game's own
-- Use Raid-Style Party Frames, asked before it's changed. Nothing here runs till that page asks, never per frame.
-- (Tools/group-frames-plan.md, Tools/show-one-page-plan.md)
local _, ns = ...
local L = ns.L

local Group = {}
ns.GroupFrames = Group

-- The addon drawing your party or raid ("party" / "raid"), or nil: the game.
-- Second, for a party: the game's frames are drawn too.
function Group.Drawer(kind)
	if kind == "raid" then return ns.RaidStandIn() end
	return ns.PartyStandIn()
end

-- The section whose rows decide in a party.
function Group.PartyPage()
	if not ns.PartyStandIn() and ns.RaidStyleParty and ns.RaidStyleParty() then
		return "rsparty"
	end
	return "party"
end

-- Whether the party follows the raid rows: raid-style party frames with no
-- rows of their own. The page then has one "Party & Raid" tab. (Read as the
-- page's tabs are shown and laid out.)
function Group.Shared()
	local db = ns.GetDB and ns.GetDB()
	return db ~= nil and db.raidStylePartySame ~= false and Group.PartyPage() == "rsparty"
end

local function Secret(value)
	return issecretvalue and issecretvalue(value) or false
end

-- Whether a frame is on screen with a member in it (a holder with nobody in it
-- doesn't count; faded to alpha 0 still does).
local function HasMember(frame, depth)
	if type(frame) ~= "table" or not ns.Reachable(frame) or not frame.IsVisible
		or not ns.Flag(frame:IsVisible()) then
		return false
	end
	local unit = frame.unit
	if not Secret(unit) and type(unit) == "string" then return true end
	if depth < 3 and frame.GetChildren then
		for _, child in ipairs({ frame:GetChildren() }) do
			if HasMember(child, depth + 1) then return true end
		end
	end
	return false
end

local function InPage(entry, page)
	if page == "party" then return entry.group == "party" end
	if page == "rsparty" then return entry.rsParty and entry.group == "raidplayers" or false end
	return entry.group == "raidplayers" and not entry.rsParty
end

-- The first frame of a section's rows with a member on screen.
function Group.Entry(page)
	for _, entry in ipairs(ns.managed) do
		if InPage(entry, page) and HasMember(entry.frame, 0) then return entry end
	end
	return nil
end

-- Which card's frames are on screen now: "party", "raid" or nil (solo, or
-- none of the frames we know has your group: then the second value is true).
function Group.Now()
	if not (IsInGroup and ns.Flag(IsInGroup())) then return nil end
	if Group.Entry("party") or Group.Entry("rsparty") then return "party" end
	if Group.Entry("raid") then return "raid" end
	return nil, true
end

-- Why a section's frames show now, in the Why window's words: done(text or
-- nil) half a second on, as the frames pass notes only what's watched
-- (ns.WhyLater). False, and no done: nothing to ask about. Asked when the
-- page's "?" is hovered, not on a layout.
function Group.Why(page, done)
	if ns.IsCineModeOn and not ns.IsCineModeOn() then return false end
	local entry = Group.Entry(page)
	if not (entry and ns.WhyLater) then return false end
	ns.WhyLater(entry, function(ok, status, reasons)
		if ok and status ~= "hidden" then
			for _, reason in ipairs(reasons) do
				if reason.state == "on" then return done(reason.text) end
			end
		end
		done(nil)
	end)
	return true
end

-- The game's Use Raid-Style Party Frames. On a client with Edit Mode it's a
-- setting of the active layout (EditModeManagerFrame:UseRaidStylePartyFrames,
-- which says yes whenever the gamepad interface is on); the classic clients
-- have a CVar. Retail's CVar is nil (q-logs 2026-11: useCompactPartyFrames=nil).
local CVAR = "useCompactPartyFrames"

local function EditModeHas()
	local manager = _G.EditModeManagerFrame
	return manager and manager.UseRaidStylePartyFrames and C_EditMode and C_EditMode.GetLayouts
		and Enum and Enum.EditModeUnitFrameSetting and Enum.EditModeUnitFrameSetting.UseRaidStylePartyFrames
		and Enum.EditModeSystem and Enum.EditModeSystem.UnitFrame and true or false
end

local function HasCVar()
	local ok, value = pcall(GetCVar, CVAR)
	return ok and value ~= nil
end

-- Whether this client has the setting to say at all.
function Group.HasRaidStyle()
	return EditModeHas() or HasCVar()
end

function Group.RaidStyleNow()
	return ns.RaidStyleParty and ns.RaidStyleParty() or false
end

-- The gamepad interface keeps it on: the game's own answer, no way to change.
function Group.PadKeepsRaidStyle()
	local input = _G.InputUtil
	return input and input.IsGamepadUIEnabled and input.IsGamepadUIEnabled() == true or false
end

-- Writes it. Returns true, or false and why: "fight" (the game won't), "pad",
-- "open" (Edit Mode is up), "preset" (the active layout is one of the game's
-- own, which can't be changed: Edit Mode asks for a copy first), "missing" (its
-- setting isn't in the layout), "none" (this client has none).
-- Edit Mode takes it the way the dev tests' scratch layouts do: the layout
-- saved with C_EditMode.SaveLayouts, then put on again with SetActiveLayout
-- (UpdateLayoutInfo from addon code taints it: rule
-- forever.editmode.updatelayoutinfo-taints). Run once per click.
-- What stands in the way of writing it, as one of SetRaidStyle's words; or nil
-- and, with Edit Mode, the layouts and the setting in the active one. Run once
-- per click.
local function Find()
	if InCombatLockdown() then return "fight" end
	if not EditModeHas() then
		if HasCVar() then return nil end
		return "none"
	end
	if Group.PadKeepsRaidStyle() then return "pad" end
	if _G.EditModeManagerFrame:IsShown() then return "open" end
	local info = C_EditMode.GetLayouts()
	local presets = _G.EditModePresetLayoutManager
	presets = presets and presets:GetCopyOfPresetLayouts() or {}
	local layout = info and info.activeLayout and info.layouts[info.activeLayout - #presets]
	if not layout then return "preset" end
	for _, system in ipairs(layout.systems) do
		if system.system == Enum.EditModeSystem.UnitFrame
			and system.systemIndex == Enum.EditModeUnitFrameSystemIndices.Party then
			for _, setting in ipairs(system.settings) do
				if setting.setting == Enum.EditModeUnitFrameSetting.UseRaidStylePartyFrames then
					return nil, info, setting
				end
			end
		end
	end
	return "missing"
end

-- Why it can't be written now, or nil: asked before the warning.
function Group.CantSet()
	return (Find())
end

function Group.SetRaidStyle(on)
	local why, info, setting = Find()
	if why then return false, why end
	if setting then
		setting.value = on and 1 or 0
		if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
		C_EditMode.SaveLayouts(info)
		C_EditMode.SetActiveLayout(info.activeLayout)
		return true
	end
	return (pcall(SetCVar, CVAR, on and "1" or "0")), nil
end

-- (Said when a write didn't happen; the words made when asked, as the locale
-- may load after this file.)
local function WhyNot(word)
	if word == "fight" then return L["the game won't change this setting in a fight: try again once it's over"] end
	if word == "pad" then return L["The game keeps raid-style party frames on while its gamepad interface is on."] end
	if word == "open" then return L["Close Edit Mode first, then change it here."] end
	if word == "preset" then
		return L["Your Edit Mode layout is one of the game's own, which can't be changed. Make your own layout in Edit Mode first."]
	end
	if word == "missing" then return L["Your Edit Mode layout has no such setting."] end
	if word == "none" then return L["This client has no such setting."] end
	return L["The game didn't take it."]
end
Group.WhyNot = WhyNot
