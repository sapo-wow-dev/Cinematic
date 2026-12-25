-- The quest item button's preview, drawn by the same code as the real one (QuestItemButton.lua, by ns.QuestItemLook):
-- ready, and cooling down. Style Studio's. Its settings: Quest Vision's page (Visions/QuestPage.lua).

local _, ns = ...
local CreateFrame = ns.TimedFile("Style/QuestItemStyle.lua")
ns.Module("visions", function() -- (a Vision's look: with Visions loaded, Style or not. Fix card Tools/audits/2026-12-06-vision-looks-without-style.md)
local L = ns.L

local SAMPLE_ICON = "Interface\\Icons\\INV_Misc_Bag_07"
local SAMPLE_COOLDOWN = 8 -- seconds the cooling sample counts down, over and over

-- The preview: the button ready, and cooling down (again and again), over
-- the Style pages' scene, with your item's icon if a quest has one.
function ns.MakeQuestItemPreview(parent, width)
	local preview = CreateFrame("Frame", nil, parent)
	preview:SetSize(width, 170)
	ns.StyleScene(preview, 0.6) -- (StylePages.lua)
	local caption = preview:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	caption:SetText(L["Preview"])
	caption:SetPoint("TOPLEFT", 6, -5)
	caption.searchSkip = true
	local samples, names = {}, {}
	for i, label in ipairs({ L["Ready"], L["Cooling down"] }) do
		local frame = CreateFrame("Frame", nil, preview)
		frame.parts = ns.MakeQuestItemParts(frame)
		frame.parts.count:SetText("3")
		local name = preview:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		name:SetText(label)
		name.searchSkip = true
		samples[i], names[i] = frame, name
	end
	-- (A third of the way in from each side, however wide the page makes it.)
	local function Place(_, w)
		for i, frame in ipairs(samples) do
			local x = w * (i == 1 and 0.32 or 0.68)
			frame:ClearAllPoints()
			frame:SetPoint("CENTER", preview, "LEFT", x, 8)
			names[i]:ClearAllPoints()
			names[i]:SetPoint("BOTTOM", preview, "BOTTOMLEFT", x, 10)
		end
	end
	Place(nil, width)
	preview:HookScript("OnSizeChanged", Place)
	local cooling = samples[2]
	local function Icon()
		local items = ns.QuestLogItems and ns.QuestLogItems() or {}
		local first = items[1]
		return first and (first.icon or (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(first.itemID)))
			or SAMPLE_ICON
	end
	function preview:Refresh()
		local look = ns.QuestItemLook()
		local key = GetBindingKey("CLICK CinematicQuestItemButton:LeftButton")
		local keyText = key and GetBindingText and GetBindingText(key, true) or key or "E"
		local icon = Icon()
		for _, frame in ipairs(samples) do
			frame:SetSize(look.questItemSize, look.questItemSize)
			frame.parts.icon:SetTexture(icon)
			frame.parts.hotkey:SetText(keyText)
			ns.StyleQuestItem(frame.parts, look, look.questItemSize)
		end
		if not cooling.parts.start then
			ns.QuestItemCooldown(cooling.parts, GetTime(), SAMPLE_COOLDOWN)
		end
	end
	-- (The cooling one starts again a moment after it's done.)
	local readyAt
	ns.SetOnUpdate(preview, function()
		if cooling.parts.start then
			readyAt = nil
		elseif not readyAt then
			readyAt = GetTime()
		elseif GetTime() - readyAt > 1.5 then
			ns.QuestItemCooldown(cooling.parts, GetTime(), SAMPLE_COOLDOWN)
		end
	end)
	return preview
end
end) -- (ns.Module "visions")
