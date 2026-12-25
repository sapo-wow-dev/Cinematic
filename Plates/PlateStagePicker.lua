-- The Nameplate tabs' click layer: a box over each part of the stage's plate that is up, smaller
-- parts over bigger ones, a name on hover. Layout's (PlateLayoutPage.lua) before; every Nameplate tab's
-- stage now (the user 2026-12-16: "the previewer for layout tab is nice ... i would like this previewer
-- to be the standard for all the tabs").
--   ns.PlateStagePicker(holder, opts) -> picker, the layer Layout uses (its own overlay, its hit boxes,
--     the picked part's outline), picker:Update(visit) drawing it again.
--   ns.PlateStageField / Visible / PartUp / Level: the pieces, for the Studio's spots
--     (Studio.lua's Hotspots) on Quick, Default, Auras and Cast Bars.
-- Cost: Update runs when the stage is drawn again (a state, a layout change, a pick), never per frame:
-- one walk of the plate's frames for the level, one rect read per part; the boxes are made once.

local _, ns = ...
local CreateFrame = ns.TimedFile("Plates/PlateStagePicker.lua")
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)

-- A part's frame on the plate's copy, by its path ("AurasFrame.DebuffListFrame").
local function Field(root, path)
	local value = root
	for name in path:gmatch("[^.]+") do
		if type(value) ~= "table" then return nil end
		value = value[name]
	end
	return value
end
ns.PlateStageField = Field

-- Up and not faded away by its Shown (no box over a hidden part, 2026-11-25).
local function Visible(frame)
	local ok, shown = pcall(frame.IsVisible, frame)
	local okA, alpha = pcall(frame.GetEffectiveAlpha, frame)
	return ok and shown and not (okA and alpha and alpha < 0.05)
end
ns.PlateStageVisible = Visible

-- (An aura list is up the whole time, empty or not: a box over an empty one sat over nothing at the
-- plate's top, run q93c1. Up only with an icon shown.)
local LISTS = { debuffs = true, buffs = true, crowd = true }
local function HasIcon(frame)
	local ok, kids = pcall(function() return { frame:GetChildren() } end)
	for _, kid in ipairs(ok and kids or {}) do
		if Visible(kid) then return true end
	end
	return false
end

-- Whether a part (its plate-part key: PlateLayout.lua's PARTS) has something on screen to click.
-- (The soft target's frame is up with no icon in it: counted only with its icon shown, run q0fbf.)
function ns.PlateStagePartUp(frame, key)
	if not (frame and frame.IsVisible) or not Visible(frame) then return false end
	if LISTS[key] and not HasIcon(frame) then return false end
	if key == "softTarget" and not (frame.Icon and Visible(frame.Icon)) then return false end
	return true
end

-- A box's frame level over the layer's base: smaller parts over bigger ones (the bar under its level box).
function ns.PlateStageLevel(base, width)
	return base + math.max(1, 40 - math.floor((width or 0) / 8))
end

-- The highest frame level on the plate's copy (over every frame of it, so nothing of ours is under one
-- part and over another: the game's cast bar is its own frame, drawn higher than the bar).
local function TopLevel(frame, depth)
	local top = frame:GetFrameLevel()
	if depth < 4 then
		for _, kid in ipairs({ frame:GetChildren() }) do top = math.max(top, TopLevel(kid, depth + 1)) end
	end
	return top
end
function ns.PlateStageTopLevel(copy)
	local ok, top = pcall(TopLevel, copy, 0)
	return ok and top or nil
end

-- opts: parts (the plate parts: key, path, label), overlay (the frame the boxes sit on), copyOf()
-- (the plate's copy), selected() (the picked key), tooltip(hit, text), onDown(key), onUp(key),
-- onEnter(key) (a box pointed at), hideCount(key) (true: left out of visit's span, nil otherwise).
function ns.PlateStagePicker(holder, opts)
	local picker = { hits = {} }
	local overlay, hits = opts.overlay, picker.hits
	local outline = {}
	for i = 1, 4 do
		outline[i] = overlay:CreateTexture(nil, "OVERLAY")
		outline[i]:SetColorTexture(1, 0.85, 0.2, 0.95)
	end
	picker.outline = outline

	-- A frame's rect in the overlay's units (nil when it can't be measured).
	function picker.Rect(frame)
		if not (frame and frame.GetLeft) then return nil end
		local ok, l, r, b, t, eff = pcall(function()
			return frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop(), frame:GetEffectiveScale()
		end)
		if not (ok and type(l) == "number" and type(r) == "number" and type(b) == "number" and type(t) == "number") then
			return nil
		end
		local oe = overlay:GetEffectiveScale()
		local ol, ob = overlay:GetLeft(), overlay:GetBottom()
		if not (ol and ob) then return nil end
		return l * eff / oe - ol, r * eff / oe - ol, b * eff / oe - ob, t * eff / oe - ob
	end

	-- Drawn again: a box over each part that's up (hidden over one that isn't), the picked part's
	-- outline, and visit(part, l, r, b, t) for each box shown (Layout's balance reads them). Returns
	-- the copy's own rect.
	function picker.Update(visit)
		local copy = opts.copyOf()
		overlay:SetShown(copy ~= nil and holder.gamePlate ~= nil and holder.gamePlate:IsShown())
		if not copy then return nil end
		local top = ns.PlateStageTopLevel(copy)
		if top and top >= overlay:GetFrameLevel() then overlay:SetFrameLevel(math.min(top + 5, 9000)) end
		local cl, cr, cb, ct = picker.Rect(copy)
		local selected = opts.selected and opts.selected()
		if not selected then for _, edge in ipairs(outline) do edge:Hide() end end
		for _, part in ipairs(opts.parts) do
			local frame = Field(copy, part.path)
			local hit = hits[part.key]
			local l, r, b, t
			if ns.PlateStagePartUp(frame, part.key) then l, r, b, t = picker.Rect(frame) end
			if l and r - l > 1 then
				if visit then visit(part, l, r, b, t) end
				if not hit then
					hit = CreateFrame("Button", nil, overlay)
					hit.key = part.key
					hit:RegisterForClicks("LeftButtonUp")
					hit:SetScript("OnMouseDown", function(self) if opts.onDown then opts.onDown(self.key) end end)
					hit:SetScript("OnMouseUp", function(self) if opts.onUp then opts.onUp(self.key) end end)
					if opts.tooltip then opts.tooltip(hit, ns.L[part.label] or part.label) end
					hit:HookScript("OnEnter", function(self) if opts.onEnter then opts.onEnter(self.key) end end)
					hits[part.key] = hit
				end
				hit:ClearAllPoints()
				hit:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", l - 2, b - 2)
				hit:SetSize(math.max(6, r - l + 4), math.max(6, t - b + 4))
				hit:SetFrameLevel(ns.PlateStageLevel(overlay:GetFrameLevel(), r - l))
				hit:Show()
				if part.key == selected then
					outline[1]:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", l - 2, t + 1)
					outline[1]:SetSize(r - l + 4, 1)
					outline[2]:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", l - 2, b - 2)
					outline[2]:SetSize(r - l + 4, 1)
					outline[3]:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", l - 2, b - 2)
					outline[3]:SetSize(1, t - b + 4)
					outline[4]:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", r + 1, b - 2)
					outline[4]:SetSize(1, t - b + 4)
				end
			elseif hit then
				hit:Hide()
			end
			if part.key == selected then
				for _, edge in ipairs(outline) do edge:SetShown(l ~= nil and r - l > 1) end
			end
		end
		return cl, cr, cb, ct
	end
	return picker
end

end) -- (ns.Module "style")
