-- Cinematic: the wheels' page, a view under Settings > Quality of Life (UI/QolPage.lua; the mock
-- Tools/qol-one-page-mock.src.html). Every wheel in one list, in the master wheel's order, each with its switch (on the
-- master wheel) and, opened, its own key, its place and, where it takes them, icons of the player's own. The wheel's ring
-- beside the list as it is now: the master wheel's, or the opened one's. Yours are in the same list (CustomWheels.lua).
-- (One page since 2026-12-28; seven in the Quality of Life hub before.)
-- Cost: nothing outside the open page; a change draws the list and one ring again.
local _, ns = ...
local L = ns.L
ns.Module("qol", function() -- (Quality of Life, Modules.lua: left out, none of this runs)
if not ns.SettingsKit then return end

local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask" -- (a round mask every client has)
local RADIUS = 78     -- the ring's: from the middle to each icon's centre; more for many icons
local ICON_SIZE = 34
local ICON_GAP = 12   -- at least this between icons round the ring
local DEAD_ZONE = 44  -- the middle circle's radius
local LEFT_W = 226    -- the ring's side of the card
local ROW_H = 36
local SLOT_H = 74     -- an icon of your own: its two lines
local SUB_X, SUB_AT = 28, 112 -- (where an opened wheel's lines and their controls start)
local BACKDROP = BackdropTemplateMixin and "BackdropTemplate" or nil

-- (The skinned look where Skin.lua has it, else the game's own.)
local function PanelButton(parent)
	if ns.PanelButton then
		return ns.PanelButton(parent)
	end
	return CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
end
local function InputBox(parent)
	local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	return ns.SkinEditBox and ns.SkinEditBox(box) or box
end

-- A secure wheel's slots now, for its ring.
local function SlotsOf(key)
	local wheel = ns.markerWheels and ns.markerWheels[key]
	local list = {}
	for _, entry in ipairs(wheel and wheel.GetSlots() or {}) do
		list[#list + 1] = { label = L[entry.label], icon = entry.icon, trim = entry.trim, color = entry.color }
	end
	return list
end

-- The built-in wheels, by the master wheel's keys: its name, its key binding, and Entries(), its slots now (each: label,
-- and icon with trim and color, or Paint(icon, under)). extras: the player can put icons of their own on it (MarkerWheel.lua).
local MASTER = "CLICK CinematicMasterWheelButton:LeftButton"
local WHEELS = {
	camera = { title = "Camera Wheel", action = "CINEMATIC_CAMWHEEL",
		Entries = function()
			local list = {}
			for _, camera in ipairs(ns.CAMERA_WHEEL_LIST or {}) do
				list[#list + 1] = { label = L[camera.label], icon = ns.CameraWheelIcon(camera), trim = true }
			end
			return list
		end },
	menu = { title = "Menu Wheel", action = "CLICK CinematicMenuWheelButton:LeftButton",
		Entries = function() return ns.MenuWheelPreview and ns.MenuWheelPreview() or {} end },
	marker = { title = "Marker Wheel", action = "CLICK CinematicMarkerWheelButton:LeftButton", extras = true,
		Entries = function() return SlotsOf("marker") end },
	world = { title = "Ground Marker Wheel", action = "CLICK CinematicWorldMarkerWheelButton:LeftButton", extras = true,
		Entries = function() return SlotsOf("world") end },
	vision = { title = "Vision Wheel", action = "CLICK CinematicVisionWheelButton:LeftButton", extras = true,
		Entries = function() return SlotsOf("vision") end },
}
-- Their switches from when each was a page, by those pages' names (the profile parts look them up by them).
local SWITCHES = { { "Master wheel", "wheelMasterOn" }, { "Your wheels", "wheelYoursOn" }, { "Camera wheel", "wheelCameraOn" },
	{ "Marker wheel", "wheelMarkerOn" }, { "Ground marker wheel", "wheelWorldOn" }, { "Vision wheel", "wheelVisionOn" },
	{ "Menu wheel", "wheelMenuOn" } }

-- One of yours, by the master wheel's key ("custom3").
local function CustomOf(key)
	for _, data in ipairs(ns.CustomWheels()) do
		if "custom" .. data.pool == key then return data end
	end
end
local function NameOf(choice)
	local info = WHEELS[choice.key]
	return info and L[info.title] or choice.label
end
local function ActionOf(choice)
	local info = WHEELS[choice.key]
	if info then return info.action end
	local data = CustomOf(choice.key)
	return data and ns.CustomWheelAction(data) or ""
end

-- Whether a wheel's on the master wheel. (Its choice.switch, once its page's own: off, neither its key nor the master
-- wheel opens it. Off only for who had it so before 2026-12-28, till they turn it on here or set its key: Wake.)
local function IsOn(item) return item.on and ns.GetDB()[item.choice.switch] and true or false end
-- (The ones behind the same switch stay off the master wheel, as they were: all of yours have one between them.)
local function Wake(list, switch)
	if ns.GetDB()[switch] then return end
	for _, item in ipairs(list) do
		if item.choice.switch == switch then item.on = false end
	end
	ns.GetDB()[switch] = true
end
local function SetOn(key, on)
	local list = ns.MasterWheelOrder()
	for _, item in ipairs(list) do
		if item.choice.key == key then
			if on then
				Wake(list, item.choice.switch)
				ns.GetDB().wheelMasterOn = true
			end
			item.on = on
		end
	end
	ns.SetMasterWheelOrder(list)
	ns.ApplyWheelSwitches()
end
-- A key just set for a wheel: it opens it.
local function KeySet(action, switch)
	if ns.GetDB()[switch] or not GetBindingKey(action) then return end
	local list = ns.MasterWheelOrder()
	Wake(list, switch)
	ns.SetMasterWheelOrder(list)
	ns.ApplyWheelSwitches()
end
ns.PutOnMasterWheel, ns.WheelKeySet = SetOn, KeySet -- (the checks': Tools/offline/qolpagematrix.lua)

-- (Round, like the wheel's own.)
local function Round(frame, texture)
	if frame.CreateMaskTexture then
		local mask = frame:CreateMaskTexture()
		mask:SetAllPoints(texture)
		mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		texture:AddMaskTexture(mask)
		return mask
	end
end

-- A wheel drawn on the page as it looks in the game: icons round a dark
-- disc, the one the cursor's on named in the middle. ring:SetEntries(list, title)
-- puts its icons on it; title: the middle's text with none pointed at.
local function Ring(parent)
	local frame = CreateFrame("Frame", nil, parent)
	local title = ""
	local disc = frame:CreateTexture(nil, "BACKGROUND")
	disc:SetPoint("CENTER")
	disc:SetColorTexture(0, 0, 0, 0.55)
	Round(frame, disc)
	local hub = frame:CreateTexture(nil, "BORDER")
	hub:SetPoint("CENTER")
	hub:SetSize(DEAD_ZONE * 2, DEAD_ZONE * 2)
	hub:SetColorTexture(0.45, 0.36, 0.12, 0.6)
	Round(frame, hub)
	local centerText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	centerText:SetPoint("CENTER")
	centerText:SetWidth(DEAD_ZONE * 2 - 8)
	centerText.searchSkip = true
	local icons = {}
	frame.icons, frame.centerText = icons, centerText -- (the tests')
	local empty = true

	local function ShowTitle()
		if empty then
			centerText:SetText(L["Nothing on it yet"])
			centerText:SetTextColor(0.6, 0.6, 0.6)
		else
			centerText:SetText(title)
			centerText:SetTextColor(1, 0.82, 0)
		end
	end

	local function MakeIcon()
		local button = CreateFrame("Frame", nil, frame)
		button:SetSize(ICON_SIZE, ICON_SIZE)
		button:EnableMouse(true)
		local under = button:CreateTexture(nil, "ARTWORK", nil, -1) -- (the menu wheel's character slot)
		under:SetAllPoints()
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		button.icon, button.under = icon, under
		if button.CreateMaskTexture then
			button.mask = button:CreateMaskTexture()
			button.mask:SetAllPoints(icon)
			button.mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		end
		button:SetScript("OnEnter", function(self)
			local entry = self.entry
			centerText:SetText(entry.label)
			local color = entry.color or { 1, 0.82, 0.3 }
			centerText:SetTextColor(color[1], color[2], color[3])
		end)
		button:SetScript("OnLeave", ShowTitle)
		return button
	end

	function frame:SetEntries(list, words)
		title = words
		local count = #list
		local radius = math.max(RADIUS, count * (ICON_SIZE + ICON_GAP) / (2 * math.pi))
		local outer = radius + ICON_SIZE * 0.9
		frame:SetSize(outer * 2, outer * 2)
		frame:SetScale(math.min(1, (LEFT_W - 8) / (outer * 2))) -- (many icons: all of it still in its side)
		disc:SetSize(outer * 2, outer * 2)
		for i = 1, math.max(count, #icons) do
			local entry, button = list[i], icons[i]
			if entry and not button then
				button = MakeIcon()
				icons[i] = button
			end
			if entry then
				button.entry = entry
				local angle = math.rad(90 - (i - 1) * 360 / count)
				button:ClearAllPoints()
				button:SetPoint("CENTER", frame, "CENTER", radius * math.cos(angle), radius * math.sin(angle))
				button.under:Hide()
				if entry.Paint then
					entry.Paint(button.icon, button.under)
				else
					button.icon:SetTexture(entry.icon)
					if entry.trim then
						button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
					else
						button.icon:SetTexCoord(0, 1, 0, 1)
					end
				end
				-- (A spell's square icon cut to a circle, as on the wheel.)
				local masked = entry.trim and true or false
				if button.mask and masked ~= (button.masked or false) then
					if masked then
						button.icon:AddMaskTexture(button.mask)
					else
						button.icon:RemoveMaskTexture(button.mask)
					end
					button.masked = masked
				end
				button:Show()
			elseif button then
				button:Hide()
			end
		end
		empty = count == 0
		ShowTitle()
	end
	return frame
end

-- Up and down arrows (the chat frame's).
local function Arrow(parent, dir)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(22, 22)
	local base = "Interface\\ChatFrame\\UI-ChatIcon-Scroll" .. dir
	button:SetNormalTexture(base .. "-Up")
	button:SetPushedTexture(base .. "-Down")
	button:SetDisabledTexture(base .. "-Disabled")
	button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	return button
end

-- A command's box: a few lines' room in a dark well, a click anywhere on it
-- typing there.
local function CommandBox(parent, width)
	local well = CreateFrame("Frame", nil, parent, BACKDROP)
	well:SetSize(width, 38)
	if well.SetBackdrop then
		well:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		well:SetBackdropColor(0, 0, 0, 0.8)
	end
	if ns.SkinWindow then
		ns.SkinWindow(well, true)
	end
	if well.SetClipsChildren then
		well:SetClipsChildren(true) -- (a long command runs on out of sight)
	end
	local box = CreateFrame("EditBox", nil, well)
	box:SetMultiLine(true)
	box:SetAutoFocus(false)
	box:SetFontObject(ChatFontNormal)
	box:SetWidth(width - 12)
	box:SetPoint("TOPLEFT", 6, -5)
	box:SetMaxLetters(1023)
	box:SetScript("OnEscapePressed", box.ClearFocus)
	well:EnableMouse(true)
	well:SetScript("OnMouseDown", function() box:SetFocus() end)
	well.box = box
	return well
end

-- A square icon button.
local function IconTile(parent, size)
	local tile = CreateFrame("Button", nil, parent)
	tile:SetSize(size, size)
	local border = tile:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints()
	border:SetColorTexture(0.29, 0.29, 0.31, 1)
	tile.icon = tile:CreateTexture(nil, "ARTWORK")
	tile.icon:SetPoint("TOPLEFT", 1, -1)
	tile.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	tile.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local hl = tile:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints(tile.icon)
	hl:SetColorTexture(1, 1, 1, 0.15)
	return tile
end

-- The Test buttons' secure side: one button of the game's secure kind (a
-- macro's, like the wheels'), laid over the Test button the cursor's on, out
-- of a fight. It isn't in the settings window, as a secure button in it
-- would make the window's frames protected, and they couldn't move or hide
-- in a fight. It goes as the cursor leaves it (a secure snippet, so in a
-- fight too). Made at the first hover of a Test button out of one.
local tester
local function CoverWith(button, command)
	if InCombatLockdown() then return end
	if not tester then
		tester = CreateFrame("Button", "CinematicWheelTestButton", UIParent,
			"SecureActionButtonTemplate, SecureHandlerEnterLeaveTemplate")
		tester:SetFrameStrata("FULLSCREEN_DIALOG")
		tester:RegisterForClicks("AnyUp")
		tester:SetAttribute("useOnKeyDown", false)
		tester:SetAttribute("type", "macro")
		tester:SetAttribute("_onleave", "self:Hide()")
		tester:Hide()
		tester:HookScript("OnEnter", function(self)
			if self.owner then
				self.owner:LockHighlight()
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(L["Runs its command now, as picking it on the wheel would."], 1, 1, 1, 1, true)
				GameTooltip:Show()
			end
		end)
		tester:HookScript("OnHide", function(self)
			if self.owner then self.owner:UnlockHighlight() end
			GameTooltip:Hide()
		end)
	end
	local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local left, bottom = button:GetLeft(), button:GetBottom()
	if not left then return end
	tester.owner = button
	tester:SetAttribute("macrotext", command or "")
	tester:ClearAllPoints()
	tester:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, bottom * scale)
	tester:SetSize(button:GetWidth() * scale, button:GetHeight() * scale)
	tester:Show()
end
local function HideTester()
	if tester and not InCombatLockdown() then tester:Hide() end
end

-- Icons of the player's own on a wheel, two lines each: icon, name, its place and a delete; then its command and Test.
-- hooks: Slots() (the list, live), Edited() (typed in: saved, not on the wheel yet), Commit() (put on the wheel, the page
-- laid out again), Pick(owner, icon, set) (the icon browser).
local function SlotEditor(kit, parent, hooks)
	local editor = { rows = {} }
	local function Slot(i) return hooks.Slots()[i] end
	local function Move(i, by)
		local slots = hooks.Slots()
		if slots[i] and slots[i + by] then
			slots[i], slots[i + by] = slots[i + by], slots[i]
			hooks.Commit()
		end
	end
	local function Row(i)
		local row = CreateFrame("Frame", nil, parent)
		row:SetSize(parent:GetWidth(), SLOT_H)
		local icon = IconTile(row, 26)
		icon:SetPoint("TOPLEFT", SUB_X, -5)
		kit.Tooltip(icon, L["Click to pick its icon."])
		icon:SetScript("OnClick", function(self)
			local slot = Slot(i)
			if slot then
				hooks.Pick(self, slot.icon, function(file)
					slot.icon = file
					hooks.Commit()
				end)
			end
		end)
		local label = InputBox(row)
		label:SetSize(130, 20)
		label:SetAutoFocus(false)
		label:SetMaxLetters(40)
		label:SetPoint("TOPLEFT", 68, -8)
		kit.Tooltip(label, L["The name shown in the wheel's middle when you point at it."])
		label:SetScript("OnTextChanged", function(self, userInput)
			local slot = Slot(i)
			if userInput and slot then
				slot.label = self:GetText()
				hooks.Edited()
			end
		end)
		label:SetScript("OnEnterPressed", label.ClearFocus)
		label:SetScript("OnEscapePressed", label.ClearFocus)
		label:SetScript("OnEditFocusLost", hooks.Commit)
		row.up, row.down = Arrow(row, "Up"), Arrow(row, "Down")
		row.up:SetPoint("TOPLEFT", 212, -7)
		row.down:SetPoint("LEFT", row.up, "RIGHT", 2, 0)
		row.up:SetScript("OnClick", function() Move(i, -1) end)
		row.down:SetScript("OnClick", function() Move(i, 1) end)
		kit.Tooltip(row.up, L["Earlier around the wheel (the first is at the top)."])
		kit.Tooltip(row.down, L["Later around the wheel."])
		local remove = CreateFrame("Button", nil, row, "UIPanelCloseButton")
		if ns.SkinClose then ns.SkinClose(remove) end
		remove:SetSize(20, 20)
		remove:ClearAllPoints()
		remove:SetPoint("TOPRIGHT", -12, -8)
		kit.Tooltip(remove, L["Takes this icon off the wheel."])
		remove:SetScript("OnClick", function()
			local slots = hooks.Slots()
			if slots[i] then
				table.remove(slots, i)
				hooks.Commit()
			end
		end)
		local command = CommandBox(row, 180)
		command:SetPoint("TOPLEFT", 62, -32)
		kit.Tooltip(command, L["The slash commands this runs, one per line."])
		command.box:SetScript("OnTextChanged", function(self, userInput)
			local slot = Slot(i)
			if userInput and slot then
				slot.command = self:GetText()
				hooks.Edited()
			end
		end)
		command.box:SetScript("OnEditFocusLost", hooks.Commit)
		-- Test: runs its command now, as a pick would (through the tester above).
		local test = PanelButton(row)
		test:SetSize(60, 22)
		test:SetPoint("TOPRIGHT", -12, -40)
		test:SetText(L["Test"])
		test:HookScript("OnEnter", function(self)
			local slot = Slot(i)
			if slot then CoverWith(self, slot.command) end
		end)
		row.icon, row.label, row.command, row.test, row.remove = icon, label, command, test, remove
		return row
	end
	-- Lays the rows out for the list as it is now, from y down: how far down they end.
	function editor.Lay(y)
		local slots, rows = hooks.Slots(), editor.rows
		for i = 1, math.max(#slots, #rows) do
			local slot, row = slots[i], rows[i]
			if slot and not row then
				row = Row(i)
				rows[i] = row
			end
			if slot then
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", 0, -y)
				y = y + SLOT_H
				row.icon.icon:SetTexture(slot.icon or ns.CUSTOM_WHEEL_DEFAULT_ICON)
				if not row.label:HasFocus() then row.label:SetText(slot.label or "") end
				if not row.command.box:HasFocus() then row.command.box:SetText(slot.command or "") end
				row.test:SetEnabled(not InCombatLockdown())
				row.up:SetEnabled(i > 1)
				row.down:SetEnabled(i < #slots)
				row:Show()
			elseif row then
				row:Hide()
			end
		end
		return y
	end
	return editor
end

-- The window for sharing a wheel: Export shows its text to copy; Import
-- takes one pasted, shows its name and every command on it to read, and
-- Add wheel makes it one of yours (onAdded(wheel) after).
local share
local function ShareWindow()
	if share then return share end
	share = CreateFrame("Frame", "CinematicWheelShareWindow", UIParent, BACKDROP)
	share:SetSize(500, 440)
	share:SetPoint("CENTER")
	share:SetFrameStrata("FULLSCREEN_DIALOG")
	share:SetToplevel(true)
	share:EnableMouse(true)
	if share.SetBackdrop then
		share:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 16,
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
	end
	if ns.SkinWindow then ns.SkinWindow(share) end
	tinsert(UISpecialFrames, "CinematicWheelShareWindow") -- (Escape closes it)
	share:Hide()

	share.title = share:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	share.title:SetPoint("TOPLEFT", 16, -14)
	local close = CreateFrame("Button", nil, share, "UIPanelCloseButton")
	if ns.SkinClose then ns.SkinClose(close) end
	close:SetPoint("TOPRIGHT", -2, -2)
	ns.DockBeside(share, "wheelShare")
	share.hint = share:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	share.hint:SetPoint("TOPLEFT", share.title, "BOTTOMLEFT", 0, -8)
	share.hint:SetWidth(468)
	share.hint:SetJustifyH("LEFT")

	-- A dark well with a scroll bar, for the text or the review.
	local function Well(height)
		local holder = CreateFrame("Frame", nil, share, BACKDROP)
		holder:SetPoint("LEFT", 14, 0)
		holder:SetPoint("RIGHT", -14, 0)
		holder:SetHeight(height)
		if holder.SetBackdrop then
			holder:SetBackdrop({
				bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				tile = true, tileSize = 16, edgeSize = 12,
				insets = { left = 3, right = 3, top = 3, bottom = 3 },
			})
			holder:SetBackdropColor(0, 0, 0, 0.6)
		end
		if ns.SkinWindow then ns.SkinWindow(holder, true) end
		local scroll = CreateFrame("ScrollFrame", nil, holder, "UIPanelScrollFrameTemplate")
		if ns.SkinScroll then ns.SkinScroll(scroll) end
		scroll:SetPoint("TOPLEFT", 8, -6)
		scroll:SetPoint("BOTTOMRIGHT", -28, 6)
		holder.scroll = scroll
		return holder
	end

	local textWell = Well(90)
	textWell:SetPoint("TOP", share, "TOP", 0, -76)
	local box = CreateFrame("EditBox", nil, textWell.scroll)
	box:SetMultiLine(true)
	box:SetMaxLetters(0)
	box:SetAutoFocus(false)
	box:SetFontObject(ChatFontNormal)
	box:SetWidth(430)
	textWell.scroll:SetScrollChild(box)
	box:SetScript("OnEscapePressed", function() share:Hide() end)
	share.box = box

	local reviewWell = Well(200)
	reviewWell:SetPoint("TOP", textWell, "BOTTOM", 0, -10)
	local reviewHolder = CreateFrame("Frame", nil, reviewWell.scroll)
	reviewHolder:SetSize(430, 10)
	reviewWell.scroll:SetScrollChild(reviewHolder)
	local review = reviewHolder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	review:SetPoint("TOPLEFT")
	review:SetWidth(430)
	review:SetJustifyH("LEFT")
	review:SetSpacing(3)
	share.reviewWell = reviewWell

	local accept = PanelButton(share)
	accept:SetSize(120, 22)
	accept:SetPoint("BOTTOMRIGHT", -16, 14)
	accept:SetText(L["Add wheel"])
	local selectAll = PanelButton(share)
	selectAll:SetSize(120, 22)
	selectAll:SetPoint("BOTTOMRIGHT", -16, 14)
	selectAll:SetText(L["Select all"])
	selectAll:SetScript("OnClick", function()
		box:SetFocus()
		box:HighlightText()
	end)
	share.accept, share.selectAll = accept, selectAll

	-- What's pasted, read: shown for review, or why it can't be added.
	local WHY = {
		empty = "",
		newer = "This wheel is from a newer Cinematic: update it to add this one.",
		profile = "That's a profile, not a wheel: import it on the Profiles page.",
		broken = "That isn't a whole wheel: copy it again, all of it.",
	}
	local function Safe(text)
		return (tostring(text or ""):gsub("|", "||"))
	end
	local function UpdateImport()
		local info, why = ns.ReadSharedWheel(box:GetText())
		share.info = info
		accept:SetEnabled(info ~= nil)
		if not info then
			review:SetText(why and WHY[why] and L[WHY[why]] or "")
		else
			local lines = {
				"|cffff6659" .. L["Read every command before you add it: each runs as if you'd typed it, " ..
					"and /run ones can do anything an addon can."] .. "|r",
				"",
				"|cffffd100" .. Safe(info.name) .. "|r" .. (info.from and (" (" .. L["from %s"]:format(Safe(info.from)) .. ")") or ""),
			}
			if #info.slots == 0 then
				lines[#lines + 1] = L["Nothing on it yet"]
			end
			for i, slot in ipairs(info.slots) do
				local name = slot.label ~= "" and slot.label or L["(no name)"]
				lines[#lines + 1] = ("|cffffd100%d. %s|r"):format(i, Safe(name))
				for line in ((slot.command ~= "" and slot.command or L["(no command)"]) .. "\n"):gmatch("(.-)\n") do
					lines[#lines + 1] = "    " .. Safe(line)
				end
			end
			review:SetText(table.concat(lines, "\n"))
		end
		reviewHolder:SetHeight(review:GetStringHeight() + 4)
	end
	box:SetScript("OnTextChanged", function(self, userInput)
		if share.mode == "export" then
			-- (Read-only: any typing puts the text back.)
			if userInput then
				self:SetText(share.text)
				self:HighlightText()
			end
		else
			UpdateImport()
		end
	end)
	accept:SetScript("OnClick", function()
		if not share.info then return end
		local data = ns.AddSharedWheel(share.info)
		if not data then
			ns.Print(L["You have %d wheels already: delete one to make another."]:format(ns.CUSTOM_WHEEL_MAX))
			return
		end
		share:Hide()
		if share.onAdded then share.onAdded(data) end
	end)
	return share
end

local function ShowExport(data)
	local window = ShareWindow()
	window.mode = "export"
	window.text = ns.ExportWheel(data)
	window.title:SetText(L["Share %s"]:format(data.name))
	window.hint:SetText(L["Press Ctrl+C to copy this, then paste it wherever your friends will see it. They add " ..
		"it with Import on their Wheels page."])
	window.reviewWell:Hide()
	window.accept:Hide()
	window.selectAll:Show()
	window:Show()
	window.box:SetText(window.text)
	window.box:SetFocus()
	window.box:HighlightText()
end

local function ShowImport(onAdded)
	local window = ShareWindow()
	window.mode = "import"
	window.onAdded = onAdded
	window.title:SetText(L["Import a wheel"])
	window.hint:SetText(L["Paste in a wheel someone shared (Ctrl+V), read what's on it below, and Add wheel. " ..
		"It's added as a new wheel of yours."])
	window.reviewWell:Show()
	window.accept:Show()
	window.selectAll:Hide()
	window:Show()
	window.box:SetText("")
	window.box:SetFocus()
end

-- The view (UI/SettingsPage.lua's: view.body, view.Rec) ---------------------------------------------
function ns.MakeWheelsView(view, page, kit)
	local body, canvas = view.body, view.canvas
	local Link = ns.SettingsKit.Link
	local P = ns.CardPage(kit, canvas, body, { tab = page, on = function() return true end })
	for _, each in ipairs(SWITCHES) do
		view.Rec(each[1])
		kit.RecordKey(body, each[2])
	end
	-- (body's settings from here on: the Menu wheel's, the last above.)

	local card = P.Card()
	local two = CreateFrame("Frame", nil, card.host)
	local width = ns.CARD_WIDTH - 8 - LEFT_W - 4
	local ring = Ring(two)
	local line = two:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 1, 1, 0.07)
	line:SetWidth(1)
	line:SetPoint("TOPLEFT", LEFT_W, 0)
	line:SetPoint("BOTTOMLEFT", LEFT_W, 0)
	local right = CreateFrame("Frame", nil, two)
	right:SetPoint("TOPLEFT", LEFT_W + 4, 0)
	right:SetSize(width, 1)
	local open -- the opened wheel's key
	local rows, dirty = {}, {}
	local picked
	local picker = ns.IconBrowser(canvas, function(_, file)
		if picked then picked(file) end
	end)
	local function Pick(owner, icon, set)
		picked = set
		picker:Open(owner, 1, icon)
	end

	-- A key's button: gray while the wheel's own switch keeps its key from opening it (IsOn above).
	local none = "|cff808080" .. L["Not set"] .. "|r"
	local function KeyButton(parent, Action, switch, label)
		local button = kit.CreateKeybindButton(parent, Action(), 1)
		button:SetSize(ns.SettingsKit.KEY_W, 22)
		button.searchLabel = label
		function button.Words(key)
			if not key then return none end
			return ns.GetDB()[switch] and key or "|cff808080" .. key .. "|r"
		end
		function button.afterBind()
			KeySet(Action(), switch)
			P.Layout()
			kit.RefreshKeybinds()
			kit.Refresh()
		end
		return button
	end
	local masterKey = KeyButton(two, function() return MASTER end, "wheelMasterOn", L["Master Wheel"])

	local function Open(key)
		open = open ~= key and key or nil
		kit.StopListening()
		picker:Hide()
		P.Layout()
		kit.RefreshKeybinds()
		kit.Refresh()
	end
	-- What was typed, put on its wheel.
	local function Apply(key)
		if not dirty[key] then return end
		dirty[key] = nil
		local data = CustomOf(key)
		if data then ns.ApplyCustomWheel(data) elseif WHEELS[key] then ns.ApplyWheelExtras(key) end
	end

	-- What a wheel opens: its lines, made the first time.
	local function MakeSub(row)
		local key, info = row.key, WHEELS[row.key]
		local mine = info == nil
		local sub = CreateFrame("Frame", nil, right)
		sub:SetSize(width, 1)
		sub:Hide()
		sub.searchAlways = true
		sub.openSection = function() if open ~= key then Open(key) end end
		local function Line(label)
			local each = CreateFrame("Frame", nil, sub)
			each:SetSize(width, ROW_H)
			each.hair = P.Hair(each, SUB_X)
			each.label, each.list, each.opensOff = label, { open = nil }, true
			each.edges = { top = each, bottom = each, left = each, right = each }
			each.text = P.Text(each, "GameFontHighlight", label, "LEFT", SUB_X)
			return each
		end
		local function Commit()
			dirty[key] = true
			Apply(key)
			P.Layout()
		end
		local keyLine = Line(L["Own key"])
		P.Fit(keyLine.text, SUB_AT - SUB_X - 6)
		sub.key = KeyButton(keyLine, function() return ActionOf(row.choice) end, row.choice.switch, L["Own key"])
		sub.key:SetPoint("LEFT", SUB_AT, 0)
		local name, pad, foot, editor
		if mine then
			name = Line(L["Name"])
			P.Fit(name.text, SUB_AT - SUB_X - 6)
			local icon = IconTile(name, 22)
			icon:SetPoint("LEFT", SUB_AT, 0)
			kit.Tooltip(icon, L["The wheel's icon; click to pick another."])
			icon:SetScript("OnClick", function(self)
				local data = CustomOf(key)
				if not data then return end
				Pick(self, data.icon, function(file)
					data.icon = file
					Commit()
				end)
			end)
			local box = InputBox(name)
			box:SetSize(width - SUB_AT - 22 - 28, 20)
			box:SetAutoFocus(false)
			box:SetMaxLetters(40)
			box:SetPoint("LEFT", icon, "RIGHT", 12, 0)
			kit.Tooltip(box, L["Shown in the wheel's middle, on the master wheel and in the game's key bindings."])
			box:SetScript("OnTextChanged", function(self, userInput)
				local data, words = CustomOf(key), self:GetText():match("^%s*(.-)%s*$")
				if userInput and data and words ~= "" then
					data.name = words
					dirty[key] = true
				end
			end)
			box:SetScript("OnEnterPressed", box.ClearFocus)
			box:SetScript("OnEscapePressed", box.ClearFocus)
			box:SetScript("OnEditFocusLost", function(self)
				Apply(key)
				local data = CustomOf(key)
				if data then self:SetText(data.name) end
				P.Layout()
			end)
			sub.icon, sub.name = icon, box
		elseif key == "menu" and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("gamepad-radial-menu-wheelbg") then
			-- (The Menu wheel's gamepad look, where the game has its art: Forever.)
			pad = Line(L["Gamepad menu look"])
			P.Fit(pad.text, width - SUB_X - 80)
			pad.switch = P.Switch(pad, { key = "menuWheelPad", tip = L["The gamepad menu's art and pages (mouse wheel)."] })
		end
		local place = Line(L["Place"])
		sub.up, sub.down = Arrow(place, "Up"), Arrow(place, "Down")
		sub.down:SetPoint("RIGHT", -32, 0)
		sub.up:SetPoint("RIGHT", sub.down, "LEFT", -2, 0)
		kit.Tooltip(sub.up, L["Earlier around the wheel (the first is at the top)."])
		kit.Tooltip(sub.down, L["Later around the wheel."])
		local function Move(by)
			local list = ns.MasterWheelOrder()
			for i, item in ipairs(list) do
				if item.choice.key == key and list[i + by] then
					list[i], list[i + by] = list[i + by], list[i]
					break
				end
			end
			ns.SetMasterWheelOrder(list)
			P.Layout()
		end
		sub.up:SetScript("OnClick", function() Move(-1) end)
		sub.down:SetScript("OnClick", function() Move(1) end)
		if mine or info.extras then
			local function Slots()
				if not mine then return ns.WheelExtras(key, true) end
				local data = CustomOf(key)
				return data and data.slots or {}
			end
			local function Room() return mine and ns.CUSTOM_WHEEL_SLOTS or ns.WheelExtrasRoom(key) end
			editor = SlotEditor(kit, sub, { Slots = Slots, Edited = function() dirty[key] = true end, Commit = Commit, Pick = Pick })
			foot = Line("")
			sub.add = Link(kit, foot, "+ " .. L["Add an icon"], L["An icon of your own on this wheel, for a command."], function()
				local slots = Slots()
				if #slots >= Room() then return end
				slots[#slots + 1] = { label = "", icon = ns.CUSTOM_WHEEL_DEFAULT_ICON, command = "" }
				Commit()
			end)
			sub.add:SetPoint("LEFT", SUB_X, 0)
			if mine then
				sub.delete = Link(kit, foot, L["Delete"], L["Deletes this wheel, and takes its keys off."], function()
					local data = CustomOf(key)
					if data then ns.ShowPopup("CINEMATIC_WHEEL_DELETE", data.name, nil, data) end
				end)
				sub.delete:SetPoint("RIGHT", -14, 0)
				sub.share = Link(kit, foot, L["Share"], L["A line of text to copy and paste to friends, who add it with Import."], function()
					Apply(key)
					local data = CustomOf(key)
					if data then ShowExport(data) end
				end)
				sub.share:SetPoint("RIGHT", sub.delete, "LEFT", -14, 0)
			end
			function foot.Full() return #Slots() >= Room() end
			sub.editor = editor
		end
		-- Laid out for the wheel as it is now: its height.
		function sub.Lay(item, i, count)
			local y = 0
			local function Put(each, shown)
				if not each then return end
				each:SetShown(shown)
				if not shown then return end
				each:ClearAllPoints()
				each:SetPoint("TOPLEFT", 0, -y)
				y = y + ROW_H
			end
			sub.key.action = ActionOf(item.choice)
			Put(keyLine, true)
			Put(name, true)
			if name then
				local data = CustomOf(key)
				sub.icon.icon:SetTexture(data and data.icon or ns.CUSTOM_WHEEL_DEFAULT_ICON)
				if data and not sub.name:HasFocus() then sub.name:SetText(data.name) end
			end
			Put(pad, true)
			Put(place, IsOn(item))
			sub.up:SetEnabled(i > 1)
			sub.down:SetEnabled(i < count)
			if editor then
				y = editor.Lay(y)
				sub.add:SetShown(not foot.Full())
				Put(foot, mine or not foot.Full())
			end
			return y + 6
		end
		return sub
	end

	local function MakeRow(key)
		local row = CreateFrame("Button", nil, right)
		row:SetSize(width, ROW_H)
		row.key, row.list, row.opensOff = key, { open = nil }, true
		row.edges = { top = row, bottom = row, left = row, right = row }
		row.hair = P.Hair(row, 10)
		row.opened = row:CreateTexture(nil, "BACKGROUND")
		row.opened:SetAllPoints()
		row.opened:SetColorTexture(1, 0.82, 0, 0.07)
		local over = row:CreateTexture(nil, "HIGHLIGHT")
		over:SetAllPoints()
		over:SetColorTexture(1, 1, 1, 0.04)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(20, 20)
		row.icon:SetPoint("LEFT", 10, 0)
		row.text = P.Text(row, "GameFontHighlight", "", "LEFT", 40)
		row.text:SetJustifyH("LEFT")
		row.chev = P.Text(row, "GameFontNormal", ">", "RIGHT", -14)
		row.switch = P.Switch(row, { tip = L["On the Master Wheel."],
			get = function()
				for _, item in ipairs(ns.MasterWheelOrder()) do
					if item.choice.key == key then return IsOn(item) end
				end
			end,
			set = function(on)
				SetOn(key, on)
				kit.RefreshKeybinds() -- (its key's, gray till now)
			end })
		row.switch.noSettingId = true -- (each wheel's own: no one setting for /cine find)
		row:SetScript("OnClick", function() Open(key) end)
		return row
	end

	-- The foot: a wheel of your own, or one shared with you.
	local foot = CreateFrame("Frame", nil, right)
	foot:SetSize(width, ROW_H)
	P.Hair(foot, 10)
	local function Added(data)
		local key = "custom" .. data.pool
		SetOn(key, true)
		open = nil
		Open(key)
		local sub = rows[key] and rows[key].sub
		if sub then
			sub.name:SetFocus()
			sub.name:HighlightText()
		end
	end
	local new = Link(kit, foot, "+ " .. L["New wheel"], L["A wheel of your own: each icon runs a command."], function()
		local data = ns.NewCustomWheel(ns.CUSTOM_WHEEL_TEMPLATES[1])
		if data then Added(data) end
	end)
	new:SetPoint("LEFT", 12, 0)
	local import = Link(kit, foot, L["Import"], L["Add a wheel someone shared with you."], function() ShowImport(Added) end)
	import:SetPoint("RIGHT", -14, 0)

	StaticPopupDialogs.CINEMATIC_WHEEL_DELETE = {
		text = L["Delete the wheel %s?"],
		button1 = YES, button2 = NO,
		OnAccept = function(_, data)
			dirty["custom" .. data.pool] = nil
			open = nil
			ns.DeleteCustomWheel(data)
			P.Layout()
			kit.Refresh()
		end,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}

	function two.fit()
		local list, y, listed = ns.MasterWheelOrder(), 0, {}
		local shown -- (the opened one's)
		for i, item in ipairs(list) do
			local choice = item.choice
			local key = choice.key
			local row = rows[key] or MakeRow(key)
			rows[key], listed[key], row.choice = row, true, choice
			local name = NameOf(choice)
			row.label, row.switch.searchLabel = name, name
			if row.named ~= name then -- (a long one: smaller letters)
				row.named = name
				row.text:SetFontObject("GameFontHighlight")
				row.text:SetWidth(0)
				row.text:SetText(name)
				P.Fit(row.text, width - 40 - 80)
			end
			row.icon:SetTexture(choice.icon)
			local edge = choice.trim and 0.07 or 0
			row.icon:SetTexCoord(edge, 1 - edge, edge, 1 - edge)
			row.hair:SetShown(i > 1)
			row.opened:SetShown(open == key)
			row.chev:SetText(open == key and "v" or ">")
			row.switch:Refresh()
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 0, -y)
			row:Show()
			y = y + ROW_H
			-- (The Menu wheel's made at once: it has a setting to find.)
			if open == key or key == "menu" then row.sub = row.sub or MakeSub(row) end
			if open == key then
				shown = choice
				row.sub:ClearAllPoints()
				row.sub:SetPoint("TOPLEFT", 0, -y)
				row.sub:Show()
				local tall = row.sub.Lay(item, i, #list)
				row.sub:SetHeight(tall)
				y = y + tall
			elseif row.sub then
				row.sub:Hide()
				Apply(key)
			end
		end
		for key, row in pairs(rows) do -- (one of yours that's been deleted)
			if not listed[key] then
				row:Hide()
				if row.sub then row.sub:Hide() end
			end
		end
		local room = #ns.CustomWheels() < ns.CUSTOM_WHEEL_MAX
		foot:SetShown(room)
		if room then
			foot:ClearAllPoints()
			foot:SetPoint("TOPLEFT", 0, -y)
			y = y + ROW_H
		end
		right:SetHeight(y)

		-- The ring: the opened wheel's, or the master wheel's with its key under it.
		local entries = {}
		if shown then
			local info, data = WHEELS[shown.key], CustomOf(shown.key)
			entries = info and info.Entries() or data and ns.CustomWheelEntries(data) or entries
		else
			for _, item in ipairs(list) do
				if IsOn(item) then
					entries[#entries + 1] = { label = NameOf(item.choice), icon = item.choice.icon, trim = item.choice.trim,
						color = item.choice.color }
				end
			end
		end
		ring:SetEntries(entries, shown and NameOf(shown) or L["Master Wheel"])
		local scale = ring:GetScale()
		ring:ClearAllPoints()
		ring:SetPoint("TOP", two, "TOPLEFT", LEFT_W / 2 / scale, -6 / scale)
		local tall = 6 + ring:GetHeight() * scale + 8
		masterKey:SetShown(shown == nil)
		masterKey:ClearAllPoints()
		masterKey:SetPoint("TOP", two, "TOPLEFT", LEFT_W / 2, -tall)
		if not shown then tall = tall + 22 + 8 end
		return math.max(y, tall)
	end
	card:Part(two)

	-- (A link: that wheel's lines open; to Wheels itself, none.)
	function view.OpenRow(key)
		if open ~= key and (key == nil or rows[key]) then Open(key) end
	end
	view:HookScript("OnHide", function()
		picker:Hide()
		HideTester()
		for key in pairs(rows) do Apply(key) end
	end)
	P.wheels = { rows = rows, ring = ring, key = masterKey, new = new, import = import, Open = Open } -- (the tests')
	P.Done("Wheels")
	ns.SettingsKit.WatchKeys(kit, view, P)
	return P
end
end) -- (ns.Module "qol")
