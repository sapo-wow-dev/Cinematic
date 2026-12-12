-- Cinematic: a stand-in for a Mac's camera notch on a screen without one
-- (dev copy only; the user, 2026-12-12). A box at the top middle of the
-- screen, the notch's share of a MacBook Pro's, and ns.notchFake the same
-- size, so cards keep clear of it and Keep cards clear of the camera notch can
-- be clicked, as on the Mac. The Demo Hub's Recording helpers: a button per
-- screen, again to take it away (a /reload does too). It stands in for the
-- game's Notch Mode "Do nothing", the UI drawn under the notch; not for the
-- modes that move the UI down below it.
-- The offline tests read their notches here too (macnotch.lua, notchgap.lua).
-- Costs nothing until clicked; then one still box, placed again only when the
-- screen or the UI's scale changes.
local _, ns = ...

if not ns.isDev then
	return
end

-- In the screen's own pixels, as the game's calls give them.
-- pro16: a player's /cine log, 2026-12-11 (3456x2234): "left part 0 1542 0 64,
--   right part 1912 3456 0 64". The game's own answer.
-- pro14: not read in the game. 185 x 32 points measured by others (370 x 64
--   pixels, the same size as pro16's), put in the middle.
ns.MAC_NOTCHES = {
	pro14 = { name = "MacBook Pro 14\"", width = 3024, height = 1964, left = 1327, right = 1697, bottom = 64 },
	pro16 = { name = "MacBook Pro 16\"", width = 3456, height = 2234, left = 1542, right = 1912, bottom = 64 },
}

local box, shown -- (the box, made at the first click; the key of the notch up)

local function Fit()
	local mac = shown and ns.MAC_NOTCHES[shown]
	if not mac then return end
	local wide, high = UIParent:GetWidth(), UIParent:GetHeight()
	local left, right = mac.left / mac.width * wide, mac.right / mac.width * wide
	local bottom = mac.bottom / mac.height * high
	ns.notchFake = { left = left, right = right, bottom = bottom }
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", UIParent, "TOPLEFT", left, 0)
	box:SetSize(right - left, bottom)
end

-- Puts up the notch of ns.MAC_NOTCHES[key]; the one already up, or nil: takes
-- it away. Returns the key of the one up now. A card already up stays where it
-- is; the next one keeps clear.
function ns.FakeNotch(key)
	if key == shown or not ns.MAC_NOTCHES[key or ""] then key = nil end
	shown = key
	if not key then
		ns.notchFake = nil
		if box then
			box:UnregisterAllEvents()
			box:Hide()
		end
		return nil
	end
	if not box then
		box = CreateFrame("Frame", "CinematicFakeNotch", UIParent)
		box:SetFrameStrata("TOOLTIP")
		-- (Dark gray, not the real one's black: that can't be seen on
		-- CineMode's black top bar.)
		local fill = box:CreateTexture(nil, "OVERLAY")
		fill:SetAllPoints()
		fill:SetColorTexture(0.2, 0.2, 0.2, 1)
		box:SetScript("OnEvent", function() C_Timer.After(0, Fit) end) -- (UIParent has its new size a frame later)
	end
	box:RegisterEvent("DISPLAY_SIZE_CHANGED")
	box:RegisterEvent("UI_SCALE_CHANGED")
	Fit()
	box:Show()
	return key
end
