-- Nameplate layouts' presets, mirroring, and which parts your game's settings hide (PlateLayout.lua places the
-- parts). The page they were on, Nameplate Style's Layout tab, is part of PlatePage.lua since 2026-12-24.

local _, ns = ...
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
-- Whether your game's settings hide a part on an enemy NPC's plate: the part's
-- name for the editor's note, or nil. (Out of the page's body, 2026-12-03: the
-- Style editor's note reads it with the page not made yet.)
local function Bit(cvarKey, enumName, which)
	local registry, constants = _G.CVarCallbackRegistry, _G.NamePlateConstants
	local values = Enum and Enum[enumName]
	if not (registry and constants and values and constants[cvarKey] and values[which] ~= nil) then return nil end
	local ok, on = pcall(registry.GetCVarBitfieldIndex, registry, constants[cvarKey], values[which])
	return ok and on and true or false
end
-- (What your game's settings say for a part on an enemy NPC's plate: false = hidden.)
local SETTING_OF = {
	debuffs = { "ENEMY_NPC_AURA_DISPLAY_CVAR", "NamePlateEnemyNpcAuraDisplay", "Debuffs", "debuffs" },
	buffs = { "ENEMY_NPC_AURA_DISPLAY_CVAR", "NamePlateEnemyNpcAuraDisplay", "Buffs", "buffs" },
	crowd = { "ENEMY_NPC_AURA_DISPLAY_CVAR", "NamePlateEnemyNpcAuraDisplay", "CrowdControl", "crowd control" },
	castIcon = { "CAST_BAR_DISPLAY_CVAR", "NamePlateCastBarDisplay", "SpellIcon", "the spell icon" },
	castText = { "CAST_BAR_DISPLAY_CVAR", "NamePlateCastBarDisplay", "SpellName", "the spell name" },
	elite = { "INFO_DISPLAY_CVAR", "NamePlateInfoDisplay", "RarityIcon", "the elite mark" },
}
local function HiddenBySettings(key)
	local each = SETTING_OF[key]
	if each then
		local on = Bit(each[1], each[2], each[3])
		if on == false then return each[4] end
		return nil
	end
	if key == "softTarget" then
		-- (As the preview's own check (PlateCopy's quest state): a size over 0 and the icon
		-- on friendly units. Run qd5a8: the friendly icon off, no icon and no note.)
		local registry, constants = _G.CVarCallbackRegistry, _G.NamePlateConstants
		local ok, size, friend = pcall(function()
			return registry:GetCVarNumberOrDefault(constants.SOFT_TARGET_NAMEPLATE_SIZE_CVAR),
				registry:GetCVarValueBool(constants.SOFT_TARGET_ICON_FRIEND_CVAR)
		end)
		if ok and ((type(size) == "number" and size <= 0) or not friend) then return "the soft target icon" end
	end
	return nil
end
-- (the tests read it too; no Layout page on retail)
if not ns.isRetail then ns.PlateLayoutHiddenBySettings = HiddenBySettings end

-- A preset onto a layout: the game's places, balanced, the level box and
-- marker inside the bar, or the name inside it (measured on plate, the
-- preview's copy, so it fits your plate style).
function ns.PlateLayoutPreset(layout, which, plate)
	if not layout then return end
	local keepOwn, keepStarted = layout.own, layout.started
	for key in pairs(layout) do layout[key] = nil end
	layout.own, layout.started, layout.parts = keepOwn, keepStarted, {}
	if which == "balanced" then
		layout.center = "balanced"
	elseif which == "compact" then
		layout.parts.level = { to = "health", side = "inright", gap = 2, scale = 0.85 }
		layout.parts.marker = { to = "health", side = "inleft", gap = 2, scale = 0.8 }
		layout.center = "balanced"
	elseif which == "namein" then
		local copy = plate and plate.gameCopy
		-- (The game's own way into the bar (Layout's name inbar): its left and right on the bar's, centered
		-- top to bottom by the game on every plate. Was a move down measured on the preview: low on a real
		-- plate, drawn at another size, the user 2026-12-01.)
		layout.parts.name = { inbar = true }
		-- (The debuffs hang on the name's top, so they came down with it, and given its move too they
		-- went down twice, into the bar (the user 2026-12-01 on Nameplate Quick's Name in bar, the same
		-- pair). Hung by one point instead, bottom left on the top left of the name or the bar, whichever
		-- is higher with the name in the bar (Classic's bar is thinner than the name), the game's padding
		-- apart. An offset moved them less than asked: the game anchors the row twice, run qc500.)
		-- (Over the highest of the bar's top, its border (the game's background 3 over it, the target
		-- outline 2 over that, shown or not) and the name's top where its move dy puts it: the user's shot
		-- 2026-12-01, the debuffs on the bar's frame covered its border; run q3b0a's Classic name 0.4 over.)
		local to, over = "health", 0
		if copy then
			local ok, toName, gap = pcall(function()
				-- (The bar you see: Classic's container is wider, run q3fd5.)
				local health = copy.HealthBarsContainer.healthBar
				local bar, name = health or copy.HealthBarsContainer, copy.name
				local be = bar:GetEffectiveScale()
				local barTop = bar:GetTop() * be
				local edge = barTop
				for _, region in ipairs({ health and health.bgTexture, health and health.selectedBorder }) do
					local okT, top = pcall(function() return region:GetTop() * region:GetEffectiveScale() end)
					if okT and type(top) == "number" and top > edge then edge = top end
				end
				local _, barMid = bar:GetCenter()
				local landed = barMid * be + name:GetHeight() * name:GetEffectiveScale() / 2
				local debuffs = copy.AurasFrame and copy.AurasFrame.DebuffListFrame
				local de = debuffs and debuffs:GetEffectiveScale() or copy:GetEffectiveScale()
				return landed >= edge, math.ceil((edge - barTop) / de - 0.001)
			end)
			if ok then
				if toName then to = "name" else to, over = "healthBar", gap or 0 end
			end
		end
		local okP, pad = pcall(function()
			return _G.CVarCallbackRegistry:GetCVarNumberOrDefault(_G.NamePlateConstants.DEBUFF_PADDING_CVAR)
		end)
		layout.parts.debuffs = { to = to, side = "aboveleft", gap = over + (okP and tonumber(pad) or 0) }
	end
end

-- Mirror: a hung part to the other side; else moved across the bar's middle
-- by its own place now (measured on the preview's copy).
-- (A switch now, mirrored or not (p.mirrored), and twice is back exactly where it was: the user
-- 2026-11-26, "no idea when its mirrored or not", "mirror and mirror again ... its not" (0, -253,
-- -6: each time worked out again from the plate as measured). Mirrored, it keeps how far it moved
-- (p.mirrorBy); back, the same amount the other way, any nudge since kept.)
function ns.PlateLayoutMirror(layout, key, plate)
	local p = ns.PlateLayoutPart(layout, key, true)
	local SWAP = { right = "left", left = "right", inleft = "inright", inright = "inleft" }
	if p.to then
		p.side = SWAP[p.side or "right"] or p.side
		p.x = p.x and -p.x or nil
		p.mirrored = not p.mirrored or nil
		return
	end
	if p.mirrored then
		local x = math.floor((p.x or 0) - (p.mirrorBy or 0) + 0.5)
		p.x = x ~= 0 and x or nil
		p.mirrored, p.mirrorBy = nil, nil
		return
	end
	local copy = plate and plate.gameCopy
	local part
	for _, each in ipairs(ns.PLATE_LAYOUT_PARTS) do if each.key == key then part = each end end
	if not (copy and part) then return end
	local frame = copy
	for name in part.path:gmatch("[^.]+") do frame = frame and frame[name] end
	local ok, px, bx = pcall(function()
		local x = frame:GetCenter()
		local b = copy.HealthBarsContainer:GetCenter()
		return x * frame:GetEffectiveScale(), b * copy.HealthBarsContainer:GetEffectiveScale()
	end)
	if not (ok and type(px) == "number" and type(bx) == "number") then return end
	local off = (px - bx) / copy:GetEffectiveScale()
	local by = math.floor(-2 * off + 0.5)
	local x = (p.x or 0) + by
	p.x = x ~= 0 and x or nil
	p.mirrored, p.mirrorBy = true, by
end
end) -- (ns.Module "style")
