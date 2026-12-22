-- Cinematic: the Party & Raid page's cards, Party and Raid (one, Party & Raid,
-- while the party follows the raid rows). Which frames draw your group (the
-- game's, raid style or not, or an addon's), which of them are on screen now,
-- the game's own Use Raid-Style Party Frames as a pick, asked before it's
-- changed, and Heal Vision's word about them. The rows themselves are the
-- default Show in rows (Options.lua). Nothing here runs till that page asks:
-- per page layout, roster change and "?" hover, never per frame.
-- (Tools/group-frames-plan.md)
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

local BOX = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }

-- A title and two buttons side by side, the picked one filled. Set(1 or 2,
-- dim) paints it; a click on the other one calls onPick(its number). The
-- words that explain each are its tooltip, not on the page.
local function Picker(parent, Label, title, first, second, tip, onPick)
	local picker = CreateFrame("Frame", nil, parent)
	local name = Label(picker, "GameFontHighlightSmall", title)
	name:SetPoint("LEFT", picker, "LEFT", 0, 0)
	name.searchSkip = true
	local x = math.ceil(name:GetStringWidth() or 80) + 8
	picker.buttons = {}
	for i, word in ipairs({ first, second }) do
		local button = CreateFrame("Button", nil, picker, BackdropTemplateMixin and "BackdropTemplate")
		local text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		text:SetPoint("CENTER")
		text:SetText(word)
		button.text = text
		local wide = math.max(60, math.ceil(text:GetStringWidth() or 40) + 22)
		button:SetSize(wide, 22)
		button:SetPoint("LEFT", picker, "LEFT", x, 0)
		x = x + wide - 1 -- (one shared edge)
		if button.SetBackdrop then button:SetBackdrop(BOX) end
		button.searchSkip, button.noSettingId = true, true
		button:SetScript("OnClick", function()
			if picker.picked ~= i then onPick(i) end
		end)
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(title, 1, 1, 1)
			GameTooltip:AddLine(tip, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		picker.buttons[i] = button
	end
	picker:SetSize(x + 1, 22)
	function picker:Set(picked, dim)
		self.picked = picked
		for i, button in ipairs(self.buttons) do
			local on = i == picked
			if button.SetBackdropColor then
				if on then
					button:SetBackdropColor(0.18, 0.29, 0.42, 1)
					button:SetBackdropBorderColor(0.3, 0.5, 0.75, 1)
				else
					button:SetBackdropColor(0.09, 0.09, 0.09, 1)
					button:SetBackdropBorderColor(0.33, 0.33, 0.33, 1)
				end
			end
			local shade = dim and 0.45 or (on and 1 or 0.65)
			button.text:SetTextColor(shade, shade, shade)
			button:SetEnabled(not dim)
		end
		name:SetAlpha(dim and 0.45 or 1)
	end
	return picker
end

-- The card's head, above a section's rows: the two pickers, and an addon's
-- name where it draws the frames (Tools/party-raid-quiet-mock.html, J). spec:
-- page, kind ("party" / "raid"), width, Label, Tooltip, changed (lay the page
-- out again), go() (to the tab a pick leads to), ownRows(), separate(value),
-- off() (its section switched off). card.heal: Heal Vision's line, placed by
-- the page under the rows (card.healOn says whether it shows).
function ns.GroupCard(parent, spec)
	local card = CreateFrame("Frame", nil, parent)
	card:SetSize(spec.width, 1)
	local Label, Tooltip = spec.Label, spec.Tooltip

	local by = Label(card, "GameFontHighlightSmall", "")
	by:SetJustifyH("LEFT")
	by.searchSkip = true

	local function Changed()
		if spec.changed then spec.changed() end
	end
	local style = Picker(card, Label, L["Party frames"], L["Classic"], L["Raid style"],
		L["The game's own setting for how your party is drawn. Changing it asks first."], function(pick)
			local want = pick == 2
			-- (Said at the click: no warning to accept for a change the game won't take.)
			local cant = Group.CantSet()
			if cant then
				-- (Also on the page, under the picks: a chat line is easy to miss.)
				card.pickWhy = WhyNot(cant)
				ns.Print(card.pickWhy)
				return Changed()
			end
			card.pickWhy = nil
			ns.AskGameSetting(want
				and L["This turns the game's Use Raid-Style Party Frames on, in the game's own Edit Mode, for the layout you are using. You can change it back here or in Edit Mode."]
				or L["This turns the game's Use Raid-Style Party Frames off, in the game's own Edit Mode, for the layout you are using. You can change it back here or in Edit Mode."],
				function()
					local ok, why = Group.SetRaidStyle(want)
					if not ok then
						card.pickWhy = WhyNot(why)
						ns.Print(card.pickWhy)
					end
					-- (Edit Mode puts a layout on a moment later. Still not so then: it
					-- has it saved, and takes it at the next reload.)
					C_Timer.After(1.5, function()
						if ok and Group.RaidStyleNow() ~= want then
							ns.ReloadOrAsk(L["Edit Mode has it saved. It shows after a reload."])
						end
						Changed()
						if ok and spec.go then spec.go() end
					end)
				end)
		end)
	local own = Picker(card, Label, L["Settings"], L["Shared"], L["Separate"],
		L["Shared: your party follows the raid's rows. Separate: your party has rows of its own."], function(pick)
			if spec.separate then spec.separate(pick == 2) end
			if spec.go then spec.go() end
		end)
	card.stylePick, card.ownPick = style, own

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
	card.by = by

	local function Own() return spec.ownRows and spec.ownRows() or false end

	-- Greyed with the section's switch off (a page's controls: ns's Refresh).
	function card:Refresh()
		local dim = spec.off and spec.off() or false
		style:Set(Group.RaidStyleNow() and 2 or 1, dim)
		own:Set(Own() and 2 or 1, dim)
	end

	-- Lays the head out for what's true now.
	function card:Paint()
		-- (The pickers on the party's card, and on the raid's while the two are
		-- one; only while the game draws the party too, as an addon's own frames
		-- don't use the game's setting.)
		local _, gameKept = ns.PartyStandIn()
		local picks = (spec.kind == "party" or Group.Shared())
			and (not ns.PartyStandIn() or gameKept) and Group.HasRaidStyle() and true or false
		-- (The second only with the raid-style frames: the old ones have rows of
		-- their own anyway.)
		local two = picks and Group.PartyPage() == "rsparty"
		local y = -4
		style:SetShown(picks)
		own:SetShown(two)
		if picks then
			style:ClearAllPoints()
			style:SetPoint("TOPLEFT", card, "TOPLEFT", 0, y - 4)
			own:ClearAllPoints()
			own:SetPoint("LEFT", style, "RIGHT", 24, 0)
			y = y - 34
		end
		-- (The game's own frames need no sentence: only an addon's name, or that
		-- none of the frames we know has your group.)
		local addon = Group.Drawer(spec.kind)
		local _, unknown = Group.Now()
		local words
		if addon then
			words = L["%s frames"]:format(addon)
		elseif unknown and (ns.Flag(IsInRaid()) and "raid" or "party") == spec.kind then
			words = L["No known frames show your group"]
		end
		-- (A refused pick says why, in red, till the next pick or page.)
		local refused = picks and card.pickWhy or nil
		if refused then words = refused end
		by:SetShown(words ~= nil)
		if words then
			by:SetWidth(spec.width)
			by:SetText(words)
			if refused then by:SetTextColor(1, 0.4, 0.4) else by:SetTextColor(1, 1, 1) end
			by:ClearAllPoints()
			by:SetPoint("TOPLEFT", card, "TOPLEFT", 0, y - 2)
			y = y - math.max(20, math.ceil(by:GetStringHeight() or 14) + 6)
		end
		card.healOn = ns.HealVisionFramesOn and ns.HealVisionFramesOn() or false
		card:SetHeight(-y)
		card:Refresh()
	end
	return card
end
