-- Cinematic: the Party & Raid page's two cards, In a party and In a raid.
-- Which frames draw your group (the game's, raid style or not, or an addon's),
-- which of them are on screen now, the game's own Use Raid-Style Party Frames
-- said and changeable after a warning, and Heal Vision's word about them. The
-- rows themselves are the default Show in rows (Options.lua). Nothing here
-- runs till that page asks: per page layout, roster change and "?" hover,
-- never per frame. (Tools/group-frames-plan.md)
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
function Group.SetRaidStyle(on)
	if InCombatLockdown() then return false, "fight" end
	if EditModeHas() then
		if Group.PadKeepsRaidStyle() then return false, "pad" end
		local manager = _G.EditModeManagerFrame
		if manager:IsShown() then return false, "open" end
		local info = C_EditMode.GetLayouts()
		local presets = _G.EditModePresetLayoutManager
		presets = presets and presets:GetCopyOfPresetLayouts() or {}
		local layout = info and info.activeLayout and info.layouts[info.activeLayout - #presets]
		if not layout then return false, "preset" end
		local want = on and 1 or 0
		local done
		for _, system in ipairs(layout.systems) do
			if system.system == Enum.EditModeSystem.UnitFrame
				and system.systemIndex == Enum.EditModeUnitFrameSystemIndices.Party then
				for _, setting in ipairs(system.settings) do
					if setting.setting == Enum.EditModeUnitFrameSetting.UseRaidStylePartyFrames then
						setting.value = want
						done = true
					end
				end
			end
		end
		if not done then return false, "missing" end
		if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
		C_EditMode.SaveLayouts(info)
		C_EditMode.SetActiveLayout(info.activeLayout)
		return true
	end
	if HasCVar() then
		return (pcall(SetCVar, CVAR, on and "1" or "0")), nil
	end
	return false, "none"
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

-- The card's head, above a section's rows. spec: page, kind ("party" /
-- "raid"), width, Label, Tooltip, changed (lay the page out again), off()
-- (its section switched off). card.heal: Heal Vision's line, placed by the
-- page under the rows (card.healOn says whether it shows).
function ns.GroupCard(parent, spec)
	local card = CreateFrame("Frame", nil, parent)
	card:SetSize(spec.width, 1)
	local Label, Tooltip = spec.Label, spec.Tooltip

	local by = Label(card, "GameFontHighlightSmall", "")
	by:SetWidth(spec.width)
	by:SetJustifyH("LEFT")
	by.searchSkip = true

	-- The game's own option, in the faint gold frame the plates' Respect boxes
	-- have (ns.GameOptionFrame): what the game has now, a click asks first.
	local game = CreateFrame("Frame", nil, card, BackdropTemplateMixin and "BackdropTemplate")
	game:SetSize(spec.width, 54)
	if game.SetBackdrop then
		game:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		game:SetBackdropColor(1, 0.82, 0, 0.04)
		game:SetBackdropBorderColor(0.42, 0.35, 0.12, 1)
	end
	local caption = Label(game, "GameFontNormalSmall", L["Your game options"])
	caption:SetPoint("TOPLEFT", game, "TOPLEFT", 10, -6)
	caption.searchSkip = true
	local check = ns.SkinCheck(CreateFrame("CheckButton", nil, game, "UICheckButtonTemplate"))
	check:SetSize(22, 22)
	check:SetPoint("TOPLEFT", game, "TOPLEFT", 12, -27)
	check.searchSkip, check.noSettingId = true, true
	local optionName = L["Use Raid-Style Party Frames"]
	local text = Label(game, "GameFontHighlightSmall", optionName)
	text:SetPoint("LEFT", check, "RIGHT", 4, 0)
	text.searchSkip = true
	local state = Label(game, "GameFontHighlightSmall", "")
	state:SetPoint("LEFT", text, "RIGHT", 10, 0)
	state.searchSkip = true
	check:SetScript("OnClick", function(self)
		local want = not Group.RaidStyleNow()
		self:SetChecked(not want) -- (as it is till Accept)
		if Group.PadKeepsRaidStyle() then return ns.Print(WhyNot("pad")) end
		ns.AskGameSetting(want
			and L["This turns the game's Use Raid-Style Party Frames on, in the game's own Edit Mode, for the layout you are using. You can change it back here or in Edit Mode."]
			or L["This turns the game's Use Raid-Style Party Frames off, in the game's own Edit Mode, for the layout you are using. You can change it back here or in Edit Mode."],
			function()
				local ok, why = Group.SetRaidStyle(want)
				if not ok then ns.Print(WhyNot(why)) end
				-- (Edit Mode puts a layout on a moment later. Still not so then: it
				-- has it saved, and takes it at the next reload.)
				C_Timer.After(1.5, function()
					if ok and Group.RaidStyleNow() ~= want then
						ns.ReloadOrAsk(L["Edit Mode has it saved. It shows after a reload."])
					end
					if spec.changed then spec.changed() end
				end)
			end)
	end)
	check:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(optionName, 1, 1, 1)
		GameTooltip:AddLine(L["Your own setting, as in the game's Edit Mode."], nil, nil, nil, true)
		GameTooltip:Show()
	end)
	check:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- Heal Vision's word about these frames: a link to its page, shown only
	-- when it is set up to dim them (ns.HealVisionFramesOn).
	local heal = CreateFrame("Button", nil, card)
	local healText = heal:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	healText:SetPoint("LEFT")
	healText:SetTextColor(0.45, 0.75, 1)
	healText:SetText(L["Heal Vision also sets these frames' opacity"])
	heal:SetSize((healText:GetStringWidth() or 200) + 4, 16)
	heal.searchSkip = true
	Tooltip(heal, L["Opens Heal Vision."])
	heal:SetScript("OnClick", function() ns.OpenOptions("Heal Vision") end)
	card.heal = heal
	card.healOn = false

	-- (For /cine debug groupcards.)
	Group.cards = Group.cards or {}
	Group.cards[spec.page] = card
	card.by, card.game, card.gameCheck, card.gameState = by, game, check, state

	-- Greyed with the section's switch off (a page's controls: ns's Refresh).
	function card:Refresh()
		check:SetEnabled(not spec.off())
	end

	-- Lays the head out for what's true now.
	function card:Paint()
		local y = 0
		by:ClearAllPoints()
		by:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -4)
		by:Show()
		local addon = Group.Drawer(spec.kind)
		local _, unknown = Group.Now()
		local words
		if unknown and not addon and (ns.Flag(IsInRaid()) and "raid" or "party") == spec.kind then
			words = L["None of the frames Cinematic knows is showing your group."]
		elseif addon then
			words = L["Drawn by %s"]:format(addon)
		elseif spec.page == "rsparty" then
			words = L["Drawn by the game's raid-style party frames"]
		elseif spec.kind == "raid" then
			words = L["Drawn by the game's raid frames"]
		else
			words = L["Drawn by the game's party frames"]
		end
		by:SetText(words)
		y = y - 24

		-- (Only the party's, and only while the game draws it too: an addon's
		-- own frames don't use the game's setting.)
		local _, gameKept = ns.PartyStandIn()
		local showGame = spec.kind == "party" and (not ns.PartyStandIn() or gameKept) and Group.HasRaidStyle()
		game:SetShown(showGame)
		if showGame then
			game:ClearAllPoints()
			game:SetPoint("TOPLEFT", card, "TOPLEFT", 0, y)
			local on = Group.RaidStyleNow()
			check:SetChecked(on)
			state:SetText(on and ("|cff40e040" .. L["On"] .. "|r") or ("|cffff9060" .. L["Off"] .. "|r"))
			y = y - 60
		end
		card.healOn = ns.HealVisionFramesOn and ns.HealVisionFramesOn() or false
		card:SetHeight(-y)
		card:Refresh()
	end
	return card
end
