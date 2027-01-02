-- The Style hub's Action Bars page: how the game's action buttons look. Their
-- outline (the game's, none, a dark line, the class color or a color of your
-- own), their shape (the game's or one of ACTION_SHAPES) and the background of
-- empty slots. The page itself: Style/ActionBarPage.lua. Bars 1 to 8, pet and stance buttons, and the gamepad bar on WoW
-- Forever. Other addons' bars are left alone, and so are the game's while
-- Dominos (it reuses them) or Masque (it skins them) is on.
--
-- Only the buttons' textures change, so nothing here touches what they do, but
-- the frames we add to them are made out of a fight. The game's art is hidden
-- by alpha, not removed: it comes back as soon as the page says so.

local ADDON_NAME, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("Style/ActionBarStyle.lua")
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L

local DEFAULTS = ns.DEFAULTS
DEFAULTS.abStyle = false   -- the page's switch (off: these defaults, whatever it's set to; off to start, the game's look: StylePages.lua's STYLE_GAME_OFF)
DEFAULTS.abEdge = "game"   -- the outline: "game", "none", "thin", "thick", "colored" (the class's) or "custom"
DEFAULTS.abEdgeSize = 2    -- ...Custom's thickness
DEFAULTS.abEdgeR, DEFAULTS.abEdgeG, DEFAULTS.abEdgeB = 0.1, 0.1, 0.1
DEFAULTS.abShape = "game"  -- the shape: "game", "sharp" (Square), "square" (Cut square, called Square till 2026-12-26), "rounded", "round" or "hex"
DEFAULTS.abSlots = true    -- the game's background on empty slots
DEFAULTS.abAlpha = 1       -- the buttons' opacity (a player on an HDR monitor found them too bright, 2026-11-18)

local RING = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\ActionRing" -- (1 to 10: Media/make_action_rings.py)
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask" -- (a round mask every client has)
local SQUARE_SWIPE = "Interface\\Buttons\\WHITE8X8"
local MAX_RING = 10
-- Retail's Square: its square's corners cut as the game's are (Media/make_action_bevel.py).
local BEVEL_MASK = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\ActionBevelMask"
local BEVEL_RING = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\ActionBevelRing" -- (1 to 10)
local ROUND_MASK = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\ActionRoundMask" -- (make_action_rings.py)
local ROUND_GLOW = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\ActionRoundGlow" -- (make_action_rings.py)
local ROUND_PROC = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\ActionRoundProc" -- (make_action_rings.py)
local ROUND_SPARKS = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\ActionRoundSparks" -- (make_action_rings.py)
-- The shapes with art of their own (the new two's: Media/make_action_shapes.py): the icon's mask, the line round it
-- (1 to 10), the glow, a proc's band, what runs round it (sparks: turned as it is; band: SPARKS turned under it) and the
-- cooldown's sweep. loose: too unlike a square for what bar 1 has round its buttons (band, dividers, gryphons, page
-- arrows). whole: fills its button where the game's art does.
local SPARKS = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\ActionSparks"
local function ShapeArt(name, loose)
	local file = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\Action" .. name
	return { mask = file .. "Mask", ring = file .. "Ring", glow = file .. "Glow", proc = file .. "Proc", band = file .. "Band",
		swipe = file .. "Mask", loose = loose }
end
local SHAPE_ART = {
	round = { mask = ROUND_MASK, ring = RING, glow = ROUND_GLOW, proc = ROUND_PROC, sparks = ROUND_SPARKS, swipe = CIRCLE, loose = true, whole = true },
	rounded = ShapeArt("Rounded"), hex = ShapeArt("Hex", true),
}
-- Every shape there is to pick: { its value, its name }. (Classic Era's Cut square has plain corners: Square there.)
function ns.ActionShapes()
	local list = { { "game", L["The game's"] }, { "sharp", L["Square"] }, { "square", L["Cut square"] }, { "rounded", L["Rounded"] },
		{ "round", L["Round"] }, { "hex", L["Hexagon"] } }
	if ns.isClassicEra then
		table.remove(list, 3)
		list[2][1] = "square"
	end
	return list
end
local PROC_SCALE = (20.5 + 9) / 20.5 -- (its art's half-size over its edge's radius: EDGE_R + SPREAD, over EDGE_R)
local GAME_GRAY = 0.4 -- (the outline with the game's color on a shape of ours)
local CLASS_THICKNESS = 2

local BARS = {
	{ "ActionButton", 12 }, { "MultiBarBottomLeftButton", 12 }, { "MultiBarBottomRightButton", 12 },
	{ "MultiBarRightButton", 12 }, { "MultiBarLeftButton", 12 }, { "MultiBar5Button", 12 },
	{ "MultiBar6Button", 12 }, { "MultiBar7Button", 12 }, { "BonusActionButton", 12 },
	{ "PetActionButton", 10 }, { "StanceButton", 10 }, { "ShapeshiftButton", 10 },
	-- (The shaman's totem bar on the classic clients: its slots' buttons, then its two
	-- ends, Call of the Elements and Totemic Recall, one each.)
	{ "MultiCastActionButton", 12 }, { "MultiCastSummonSpellButton" }, { "MultiCastRecallSpellButton" },
}

local function Look()
	return ns.StyleLook("abStyle")
end

-- Whether Masque skins any of the game's buttons now: its own note on each button it was given, on while that
-- button's group is. (Loaded for other addons' buttons only: the bars are ours to dress. Until 2026-12-26 its being
-- loaded was enough. A look at each button, on a refresh or the page's draw, with Masque loaded only.)
local function MasqueSkinsThem()
	for _, bar in ipairs(BARS) do
		for i = 1, bar[2] or 1 do
			local button = _G[bar[2] and bar[1] .. i or bar[1]]
			local note = type(button) == "table" and button._MSQ_CFG
			if type(note) == "table" and note.Enabled then return true end
		end
	end
	return false
end
-- Addons that do the game's buttons' look themselves. (FlareUI's: an Addon Conflicts row, Support/FlareUI.lua.)
function ns.ActionBarsSkinnedBy()
	local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	if not IsLoaded then return nil end
	return IsLoaded("Dominos") and "Dominos" or IsLoaded("Masque") and MasqueSkinsThem() and "Masque" or nil
end
local function OthersSkinThem() return ns.ActionBarsSkinnedBy() ~= nil end

-- What the page says, worked out once for all the buttons. own: our art, not
-- the game's. Any outline of ours needs a clean square under it, so the game's
-- shape only stays with the game's outline; the game's outline on a shape of
-- ours is a thin gray line, as its art doesn't fit.
-- (round: its shape has art of its own (art, SHAPE_ART), so glows of ours too.)
local function Plan(look)
	look = look or Look()
	local kind, size, r, g, b = ns.StyleBorder(look, "abEdge")
	if kind == "colored" then
		local _, class = UnitClass("player")
		local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
		kind, size = "line", CLASS_THICKNESS
		r, g, b = color and color.r or 1, color and color.g or 1, color and color.b or 1
	end
	local art = SHAPE_ART[look.abShape]
	local sharp = look.abShape == "sharp"
	local own = art ~= nil or sharp or look.abShape == "square" or kind ~= "game"
	if own and kind == "game" then
		kind, size, r, g, b = "line", 1, GAME_GRAY, GAME_GRAY, GAME_GRAY
	end
	local alpha = tonumber(look.abAlpha) or 1
	return { own = own, round = art ~= nil, art = art, loose = art ~= nil and art.loose or false,
		sharp = sharp and not ns.isClassicEra, line = kind == "line", size = size,
		r = r, g = g, b = b, slots = look.abSlots ~= false, alpha = math.max(0.2, math.min(1, alpha)) }
end

-- The art we've hidden stays hidden: the game sets alpha on it, and on classic
-- clients the alpha in SetVertexColor too (empty slots at half).
local hidden = setmetatable({}, { __mode = "k" })
local hooked = setmetatable({}, { __mode = "k" })
local hiding = false
-- (/cine debug buttonframe: the hidden art shown faintly over ours, to line
-- ours up with the game's.)
local ghost = false
local function HideAgain(texture)
	if hiding or not hidden[texture] then return end
	hiding = true
	texture:SetAlpha(ghost and 0.5 or 0)
	hiding = false
end
function ns.ToggleButtonFrameGhost()
	ghost = not ghost
	for texture in pairs(hidden) do HideAgain(texture) end
	ns.Print(ghost and "The game's button art shows faintly over ours (again to hide it)." or
		"The game's button art hidden again.")
end
local function SetHidden(texture, hide)
	if not texture then return end
	if hide and not hooked[texture] then
		hooked[texture] = true
		hooksecurefunc(texture, "SetAlpha", HideAgain)
		hooksecurefunc(texture, "SetVertexColor", HideAgain)
	end
	if hide == (hidden[texture] or false) then return end
	hidden[texture] = hide or nil
	texture:SetAlpha(hide and (ghost and 0.5 or 0) or 1)
end

-- A button's parts, found once. (A table of ours, not fields on the button:
-- the game's buttons are secure, and writing on them taints.)
local parts = setmetatable({}, { __mode = "k" })
-- Retail's button art (UI-HUD-ActionBar-IconFrame, 46x45 over a 45 button) draws
-- its square a little inside the button, with see-through room round it: our
-- square, filling the whole button, showed past the game's (retail 12.0). Ours
-- is cut to the game's square there: the mask, the dark ground and the outline
-- in by this much each side. (Classic art fills its button: none there.)
local RETAIL_INSET = 2
local FOREVER_INSET = 1
local function Inset(region, button, inset)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
	region:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset)
end
-- The same, on the icon: where it fills its button (the game's own layouts)
-- the very spot Inset gives; where a layout draws it smaller than its button,
-- on the icon, so a round cut stays a circle. (On the button there, the circle
-- was bigger than the icon: only its corners went, a rounded square with the
-- icon's dark edge showing along its sides, a player's Evocation, Forever.)
-- (Anchored, not sized: sizes read at login can be 0, the layout not run yet.)
local function OnIcon(region, button, part, inset)
	local icon = part.icon
	if not (icon and icon.GetPoint and ns.NumPoints(icon) > 0) then
		Inset(region, button, inset)
		return
	end
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", icon, "TOPLEFT", inset, -inset)
	region:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -inset, inset)
end
local function Parts(button)
	local part = parts[button]
	if part then return part end
	local name = button:GetName()
	local icon = button.icon or (name and _G[name .. "Icon"])
	if not icon then return end
	part = {
		icon = icon, gameMask = button.IconMask, gameMaskOn = button.IconMask ~= nil,
		cooldown = button.cooldown or (name and _G[name .. "Cooldown"]),
		backs = {}, roundOn = {},
	}
	-- (Retail's art only: its square sits in from the button. Set per look in Dress.)
	part.retail = ns.isRetail and part.gameMask ~= nil
	part.inset = 0
	part.floating = name and _G[name .. "FloatingBG"] or nil
	for _, back in ipairs({ button.SlotBackground or false, button.SlotArt or false, part.floating or false }) do
		if back then part.backs[#part.backs + 1] = back end
	end
	parts[button] = part
	return part
end

-- The art that shows over a round button and needs its corners cut too.
local function RoundArt(button, part)
	local list = { part.icon, part.ground or false }
	for _, texture in ipairs({
		button.GetPushedTexture and button:GetPushedTexture() or false,
		button.GetHighlightTexture and button:GetHighlightTexture() or false,
		button.GetCheckedTexture and button:GetCheckedTexture() or false,
		button.Flash or false, button.Border or false, button.NewActionTexture or false,
		button.SpellHighlightTexture or false, button.SlotBackground or false,
		-- (The slot's own frame art, behind the icon: uncut, its square showed dark in
		-- a round button's corners on bar 1.)
		button.SlotArt or false, part.floating or false,
	}) do
		if texture and texture.AddMaskTexture then list[#list + 1] = texture end
	end
	for i = #list, 1, -1 do
		if not list[i] then table.remove(list, i) end
	end
	return list
end

-- (own: a square of ours has a mask too, a plain one. Bar 1's icons went missing
-- behind the slot art with no mask on them at all, and only those: with one, as
-- the game's own look and round both have, they draw.)
-- The game's casting effects are square frames of their own over the button, which no
-- mask of ours reaches: on a round button they show past its edge, so they go.
-- (A proc's glow too: retail's SpellActivationAlert, the older clients' overlay.)
local CAST_FX = { "SpellCastAnimFrame", "TargetReticleAnimFrame", "InterruptDisplay", "CooldownFlash",
	"SpellActivationAlert", "overlay" }
local fxHidden, fxHooked = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local function KeepFxHidden(frame)
	if fxHidden[frame] and not hiding then
		hiding = true
		frame:SetAlpha(0)
		hiding = false
	end
end
local function SetCastFx(button, hide)
	for _, key in ipairs(CAST_FX) do
		local frame = button[key]
		if frame and frame.SetAlpha then
			if hide and not fxHooked[frame] then
				fxHooked[frame] = true
				hooksecurefunc(frame, "SetAlpha", KeepFxHidden)
			end
			if hide ~= (fxHidden[frame] or false) then
				fxHidden[frame] = hide or nil
				frame:SetAlpha(hide and 0 or 1)
			end
		end
	end
end

-- A round button's own glows, in place of the game's square ones: a gold glow
-- round its inside edge while you cast from it (the game's cast effect, hidden
-- above, or its checked frame, the gold square it shows while the spell's
-- current) and a faint white one on mouseover. The game's checked and mouseover
-- frames are squares along the edge: cut round, only the middle of each side
-- showed, so they're hidden on round buttons.
-- A proc (the game's square proc glow, hidden above, or its spell highlight, a
-- square cut round): one pulsing gold glow of ours, brighter than the cast's.
local function Shown(region)
	if not region then return false end
	local ok, shown = pcall(region.IsShown, region)
	return ok and shown == true
end
-- (A cancelled cast leaves the game's cast effect up, fading: the glow stayed. So
-- it needs a cast or channel of yours under way too, looked at again as one ends.)
local function Casting()
	for _, info in ipairs({ UnitCastingInfo, UnitChannelInfo }) do
		local ok, name = pcall(info, "player")
		if ok and name ~= nil then return true end
	end
	return false
end
-- The cast's progress (0 to 1) for a round button's fill: a cast fills up, a
-- channel runs down. nil: none, or its times can't be read.
local function Progress()
	for i, info in ipairs({ UnitCastingInfo, UnitChannelInfo }) do
		local ok, name, _, _, start, finish = pcall(info, "player")
		if ok and name ~= nil then
			if not (type(start) == "number" and type(finish) == "number")
				or (issecretvalue and (issecretvalue(start) or issecretvalue(finish))) or finish <= start then
				return nil
			end
			local done = math.min(1, math.max(0, (GetTime() * 1000 - start) / (finish - start)))
			return i == 1 and done or 1 - done
		end
	end
	return nil
end
-- A round button's cast fill, as the game's square buttons have: gold over the
-- icon from the left as the cast goes on, a bright line at its edge, cut round
-- by the button's mask (the game's, part of its cast effect, is hidden here).
local function FillTick(button, part)
	local progress = Progress()
	if not progress then
		part.fill:Hide()
		part.fillEdge:Hide()
		return
	end
	local wide = button:GetWidth() - part.inset * 2
	part.fill:SetWidth(math.max(0.01, wide * progress))
	part.fill:Show()
	part.fillEdge:SetShown(progress > 0 and progress < 1)
end
local function SyncFill(button, part, on)
	if on and part.mask and not part.fillMasked then
		part.fillMasked = true
		part.fill:AddMaskTexture(part.mask)
		part.fillEdge:AddMaskTexture(part.mask)
	end
	if on and not part.filling then
		part.filling = true
		part.fill:ClearAllPoints()
		part.fill:SetPoint("TOPLEFT", button, "TOPLEFT", part.inset, -part.inset)
		part.fill:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", part.inset, part.inset)
		ns.SetOnUpdate(part.fillTicker, function() FillTick(button, part) end)
		FillTick(button, part)
	elseif not on and part.filling then
		part.filling = nil
		ns.SetOnUpdate(part.fillTicker, nil)
		part.fill:Hide()
		part.fillEdge:Hide()
	end
end
local function SyncGlow(button, part)
	local okChecked, checked = pcall(button.GetChecked, button)
	local castFx = Shown(button.SpellCastAnimFrame) and Casting()
	SyncFill(button, part, part.glowOn and castFx and true or false)
	local casting = castFx or (okChecked and checked == true)
	local proc = Shown(button.SpellActivationAlert) or Shown(button.overlay) or Shown(button.SpellHighlightTexture)
	local glow = part.glowOn and casting and not proc and true or false
	-- (Each change logged, with what the game said: a queued swing's glow, Heroic
	-- Strike's, stayed on past the swing on Forever, 2026-11-18.)
	if glow ~= (part.glowWas or false) then
		part.glowWas = glow
		local okName, name = pcall(button.GetName, button)
		ns.Log("buttons", ("round glow %s %s: checked %s, cast effect %s, casting %s, proc %s"):format(
			glow and "on" or "off", okName and tostring(name) or "?", okChecked and tostring(checked) or "error",
			tostring(Shown(button.SpellCastAnimFrame)), tostring(Casting()), tostring(proc)))
	end
	part.glow:SetShown(glow)
	part.proc:SetShown(part.glowOn and proc and true or false)
	-- (Held down, by key or mouse: the game's pressed frame, a square, is hidden on
	-- round buttons; a dark round edge of ours instead.)
	local okState, state = pcall(button.GetButtonState, button)
	part.press:SetShown(part.glowOn and okState and state == "PUSHED" and true or false)
	part.sparks:SetShown(part.proc:IsShown())
	if part.proc:IsShown() then
		if not part.pulse:IsPlaying() then part.pulse:Play() end
		if not part.spin:IsPlaying() then part.spin:Play() end
	else
		part.pulse:Stop()
		part.spin:Stop()
	end
end
local castWatch = CreateFrame("Frame")
local function SyncAllGlows()
	for button, part in pairs(parts) do
		if part.glow then SyncGlow(button, part) end
	end
end
-- (Your casts, and the game's own word that buttons' states changed: a queued
-- swing, Heroic Strike, unchecks as it goes off without every client calling
-- the button's SetChecked, which is all the glow watched.) Only while a round
-- glow is on a button (on: one just turned on; else asked): RoundGlow.
-- (Audit 2026-11-25: every cast was watched with no round buttons, the page off.)
local castWatching = false
local function WatchCasts(on)
	local want = on or false
	if not want then
		for _, part in pairs(parts) do
			if part.glowOn then want = true break end
		end
	end
	if want == castWatching then return end
	castWatching = want
	for _, event in ipairs({ "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
		"UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" }) do
		if want then pcall(castWatch.RegisterUnitEvent, castWatch, event, "player") else castWatch:UnregisterEvent(event) end
	end
	for _, event in ipairs({ "ACTIONBAR_UPDATE_STATE", "PLAYER_ENTER_COMBAT", "PLAYER_LEAVE_COMBAT",
		"PLAYER_REGEN_ENABLED" }) do
		if want then pcall(castWatch.RegisterEvent, castWatch, event) else castWatch:UnregisterEvent(event) end
	end
end
castWatch:SetScript("OnEvent", function()
	SyncAllGlows()
	C_Timer.After(0, SyncAllGlows) -- (the cast's info can still be there as it ends)
end)

-- The game shows and hides a proc's glow by these (retail's, then the older clients').
local procHooked = false
local function HookProcs()
	if procHooked then return end
	procHooked = true
	local function Again(button)
		local part = button and parts[button]
		if not part then return end
		-- (Over our outline, as over the game's frame: under it, a square button's
		-- glow had our line through it and its inner half covered.)
		local alert = button.SpellActivationAlert or button.overlay
		if alert and alert.SetFrameLevel and part.edges and part.edges:IsShown() then
			alert:SetFrameLevel(part.edges:GetFrameLevel() + 1)
		end
		if not part.glow then return end
		SetCastFx(button, part.glowOn) -- (the alert's made the first time it shows)
		if alert and alert.HookScript and not part.alertHooked then
			part.alertHooked = true
			ns.TimedHookScript("Style/ActionBarStyle.lua", alert, "OnShow", function() SyncGlow(button, part) end)
			ns.TimedHookScript("Style/ActionBarStyle.lua", alert, "OnHide", function() SyncGlow(button, part) end)
		end
		SyncGlow(button, part)
	end
	local manager = _G.ActionButtonSpellAlertManager
	if manager and manager.ShowAlert then
		hooksecurefunc(manager, "ShowAlert", function(_, button) Again(button) end)
		hooksecurefunc(manager, "HideAlert", function(_, button) Again(button) end)
	end
	for _, name in ipairs({ "ActionButton_ShowOverlayGlow", "ActionButton_HideOverlayGlow" }) do
		if type(_G[name]) == "function" then hooksecurefunc(name, Again) end
	end
end
-- (A shape's own art on them, changed only as the shape does.)
local function GlowArt(part, art)
	if part.glowArt == art then return end
	part.glowArt = art
	for _, texture in ipairs({ part.glow, part.hover, part.press }) do texture:SetTexture(art.glow) end
	part.proc:SetTexture(art.proc)
	part.sparks:SetTexture(art.sparks or SPARKS)
	if art.band and not part.band then
		part.band = part.procFrame:CreateMaskTexture()
		part.band:SetAllPoints(part.proc)
	end
	if art.band then part.band:SetTexture(art.band, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") end
	if part.band and part.banded ~= (art.band ~= nil) then
		part.banded = art.band ~= nil
		if part.banded then part.sparks:AddMaskTexture(part.band) else part.sparks:RemoveMaskTexture(part.band) end
	end
end
local function RoundGlow(button, part, art)
	local round = art ~= nil
	if round and not part.glow then
		part.glow = button:CreateTexture(nil, "OVERLAY", nil, 6)
		part.glow:SetBlendMode("ADD")
		part.glow:SetVertexColor(1, 0.78, 0.3, 0.9)
		part.glow:Hide()
		part.hover = button:CreateTexture(nil, "HIGHLIGHT", nil, 7)
		part.hover:SetBlendMode("ADD")
		part.hover:SetVertexColor(1, 1, 1, 0.45)
		-- (A proc's band on the edge, over our ring: a frame of its own above the outline's.)
		part.procFrame = CreateFrame("Frame", nil, button)
		part.procFrame:SetAllPoints()
		part.procFrame:SetFrameLevel(button:GetFrameLevel() + 4)
		part.proc = part.procFrame:CreateTexture(nil, "OVERLAY", nil, 6)
		part.proc:SetBlendMode("ADD")
		part.proc:SetVertexColor(1, 0.66, 0.08, 1) -- (deeper gold: added up, a paler one read cream)
		part.proc:Hide()
		-- (And sparks running round it, as round the game's square one.)
		part.sparks = part.procFrame:CreateTexture(nil, "OVERLAY", nil, 7)
		part.sparks:SetBlendMode("ADD")
		part.sparks:SetVertexColor(1, 0.9, 0.55, 1)
		part.sparks:SetAllPoints(part.proc)
		part.sparks:Hide()
		part.spin = part.sparks:CreateAnimationGroup()
		part.spin:SetLooping("REPEAT")
		local turn = part.spin:CreateAnimation("Rotation")
		turn:SetDegrees(-360)
		turn:SetDuration(2.4)
		part.press = button:CreateTexture(nil, "OVERLAY", nil, 5)
		part.press:SetVertexColor(0, 0, 0, 0.8)
		part.press:Hide()
		part.fill = button:CreateTexture(nil, "OVERLAY", nil, 3)
		part.fill:SetColorTexture(1, 0.72, 0.25, 0.5)
		part.fill:SetBlendMode("ADD")
		part.fill:Hide()
		part.fillEdge = button:CreateTexture(nil, "OVERLAY", nil, 4)
		part.fillEdge:SetColorTexture(1, 0.95, 0.75, 0.95)
		part.fillEdge:SetBlendMode("ADD")
		part.fillEdge:SetWidth(2)
		part.fillEdge:SetPoint("TOPRIGHT", part.fill, "TOPRIGHT")
		part.fillEdge:SetPoint("BOTTOMRIGHT", part.fill, "BOTTOMRIGHT")
		part.fillEdge:Hide()
		part.fillTicker = CreateFrame("Frame", nil, button)
		part.pulse = part.proc:CreateAnimationGroup()
		part.pulse:SetLooping("BOUNCE")
		local fade = part.pulse:CreateAnimation("Alpha")
		fade:SetFromAlpha(1)
		fade:SetToAlpha(0.55)
		fade:SetDuration(0.5)
		local function Sync() SyncGlow(button, part) end
		local highlight = button.SpellHighlightTexture
		if highlight then
			for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
				if highlight[method] then hooksecurefunc(highlight, method, Sync) end
			end
		end
		HookProcs()
		local cast = button.SpellCastAnimFrame
		if cast and cast.HookScript then
			ns.TimedHookScript("Style/ActionBarStyle.lua", cast, "OnShow", Sync)
			ns.TimedHookScript("Style/ActionBarStyle.lua", cast, "OnHide", Sync)
		end
		if button.SetChecked then hooksecurefunc(button, "SetChecked", Sync) end
		if button.SetButtonState then hooksecurefunc(button, "SetButtonState", Sync) end
		button:HookScript("OnMouseDown", Sync)
		button:HookScript("OnMouseUp", Sync)
	end
	if not part.glow then return end
	if art then GlowArt(part, art) end
	part.glowOn = round
	if round then WatchCasts(true) elseif castWatching then WatchCasts() end -- (Audit 2026-11-25)
	OnIcon(part.glow, button, part, part.inset)
	OnIcon(part.hover, button, part, part.inset)
	-- (Its art reaches PROC_SPREAD past the round edge, outside the button: sized so
	-- its edge sits on the button's, Media/make_action_rings.py's EDGE_R and SPREAD.)
	local wide = button:GetWidth()
	local edge = ((type(wide) == "number" and wide > 0 and wide or 45) / 2 - part.inset)
	part.proc:ClearAllPoints()
	part.proc:SetPoint("CENTER", button, "CENTER")
	part.proc:SetSize(edge * PROC_SCALE * 2, edge * PROC_SCALE * 2)
	OnIcon(part.press, button, part, part.inset)
	SetHidden(button.GetPushedTexture and button:GetPushedTexture(), round)
	part.hover:SetShown(round)
	SetHidden(button.SpellHighlightTexture, round)
	SetHidden(button.GetCheckedTexture and button:GetCheckedTexture(), round)
	SetHidden(button.GetHighlightTexture and button:GetHighlightTexture(), round)
	SyncGlow(button, part)
end

-- (noGlow: a sample on a page, which nothing's cast from.)
local function SetRound(button, part, shape, own)
	if not button.noGlow then
		SetCastFx(button, shape ~= nil)
		RoundGlow(button, part, shape)
	end
	if own and not part.mask and button.CreateMaskTexture then
		part.mask = button:CreateMaskTexture()
	end
	if part.mask then OnIcon(part.mask, button, part, part.inset) end
	if part.mask then
		-- (A cut-corner square (part.bevel): BEVEL_MASK. Round: ours, just
		-- inside the ring; the game's circle let the icon's pale edge show past it.)
		local art = shape and shape.mask or part.bevel and BEVEL_MASK or SQUARE_SWIPE
		if own and part.maskArt ~= art then
			part.maskArt = art
			part.mask:SetTexture(art, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		end
		if own then
			for _, texture in ipairs(RoundArt(button, part)) do
				if not part.roundOn[texture] then
					part.roundOn[texture] = true
					texture:AddMaskTexture(part.mask)
				end
			end
		else
			for texture in pairs(part.roundOn) do
				texture:RemoveMaskTexture(part.mask)
				part.roundOn[texture] = nil
			end
		end
	end
	if part.cooldown and part.cooldown.SetSwipeTexture and (shape or part.roundSwipe) then
		part.cooldown:SetSwipeTexture(shape and shape.swipe or SQUARE_SWIPE)
		part.roundSwipe = shape and true or nil
	end
end

local SHADE = 0.55 -- (the dark line inside the outline: how dark)
local function SetOutline(button, part, plan)
	if not part.edges and plan.line then
		part.edges = ns.MakeStyleEdges(button)
		part.ring = part.edges:CreateTexture(nil, "OVERLAY")
		part.ring:SetAllPoints()
		-- The game's frame has a faint dark line just inside it, between it and the
		-- icon: ours too, inside our outline, on retail's cut-corner square.
		part.shade = part.edges:CreateTexture(nil, "OVERLAY", nil, -1)
	end
	if not part.edges then return end
	OnIcon(part.edges, button, part, part.inset)
	-- (A shape with art of its own, or the cut-corner square: a ring of art. A plain square: lines.)
	local bevel = plan.line and part.bevel
	local round = plan.line and (plan.round or bevel)
	local square = plan.line and not round
	if square then ns.DressStyleEdges(part.edges, plan.size, plan.r, plan.g, plan.b) end
	for _, line in ipairs(part.edges.lines) do line:SetShown(square) end
	if round then
		part.ring:SetTexture((bevel and BEVEL_RING or plan.art.ring) .. math.min(MAX_RING, plan.size))
		part.ring:SetVertexColor(plan.r, plan.g, plan.b, 1)
	end
	part.ring:SetShown(round)
	local inner = plan.line and plan.size or 0
	-- (Only on the cut-corner square, retail's own look copied (Forever's square
	-- takes it too): round buttons and Classic Era's squares go without.)
	OnIcon(part.shade, button, part, part.inset + inner)
	if bevel then
		part.shade:SetTexture(BEVEL_RING .. 1)
		part.shade:SetVertexColor(0, 0, 0, SHADE)
	end
	part.shade:SetShown(bevel)
end

local function Dress(button, plan)
	local part = Parts(button)
	if not part then return end
	-- (Nothing's touched on a button until the page asks for something.)
	if not part.dressed and not plan.own and plan.slots then return end
	part.dressed = true
	-- (Retail's square sits in from the button, as the game's does, and round
	-- the same: filling the button, its icons came out bigger than square's.)
	-- (Square with cut corners, as retail's own: there and on WoW Forever. Classic
	-- Era keeps plain corners.)
	part.bevel = plan.own and not plan.round and not plan.sharp and (part.retail or not ns.isClassicEra) or false
	-- (Forever's cut-corner square: set in a little too, inside where the game's
	-- border sits; filling its button, the icon came out bigger than the game's.)
	-- (Square, Rounded and Hexagon as it.)
	local new = plan.sharp or plan.round and not plan.art.whole
	part.inset = part.retail and plan.own and RETAIL_INSET or (part.bevel or new) and FOREVER_INSET or 0
	HookProcs() -- (a square button's proc glow is lifted over our outline too)

	local normal = button.GetNormalTexture and button:GetNormalTexture()
	SetHidden(normal, plan.own)
	-- (Put back under another addon's own frame: hidden, as that addon had it.)
	if normal and not plan.own and ns.ButtonFrameTheirs and ns.ButtonFrameTheirs(button) then normal:SetAlpha(0) end
	-- (A dark ground for empty slots: on the classic clients the game's slot art is
	-- the normal texture just hidden, which leaves them see-through.)
	if plan.own and not part.ground then
		part.ground = button:CreateTexture(nil, "BACKGROUND", nil, -8)
		part.ground:SetColorTexture(0, 0, 0, 0.5)
	end
	if part.ground and part.groundInset ~= part.inset then
		part.groundInset = part.inset
		Inset(part.ground, button, part.inset)
	end
	if part.ground then part.ground:SetShown(plan.own and plan.slots) end
	for _, back in ipairs(part.backs) do SetHidden(back, not plan.slots) end

	-- The game's mask (rounded corners on retail art) goes with its shape.
	if part.gameMask and part.gameMaskOn == plan.own then
		if plan.own then
			part.icon:RemoveMaskTexture(part.gameMask)
		else
			part.icon:AddMaskTexture(part.gameMask)
		end
		part.gameMaskOn = not plan.own
	end
	if plan.own then
		-- (Trims the icon's own edge. Where the mask is in from the button's edge
		-- it cuts that much off already: about the same trim, the whole icon given.)
		local trim = not new and (part.inset > 0 or part.bevel) and 0 or 0.07
		part.icon:SetTexCoord(trim, 1 - trim, trim, 1 - trim)
	else
		part.icon:SetTexCoord(0, 1, 0, 1)
	end
	-- (And above the slot art for certain: they can share a draw layer.)
	if not part.iconLayer then part.iconLayer, part.iconSub = part.icon:GetDrawLayer() end
	part.icon:SetDrawLayer(part.iconLayer, math.min(7, (part.iconSub or 0) + (plan.own and 1 or 0)))
	SetRound(button, part, plan.art, plan.own)
	SetOutline(button, part, plan)
end

-- Retail's bar 1 has a divider between its buttons: small frames of the bar's own
-- (from a pool, no names), each with a TopEdge and a BottomEdge. Hidden only by the
-- Overrides tab's Button dividers row (by alpha, kept so as the game sets it again).
local DIVIDER_BARS = { "MainActionBar", "MainMenuBar" }
local dividerHidden, dividerHooked = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local function KeepDividerHidden(frame)
	if hiding or not dividerHidden[frame] then return end
	hiding = true
	frame:SetAlpha(0)
	hiding = false
end
local dividerBarsHooked = false
-- (Round or hexagon buttons: bar 1's dividers and gryphons go too, made for square ones,
-- unless the Overrides tab says Show. InterfaceRecolor.lua's bar art reads it.)
local roundNow = false
function ns.ActionBarsRound() return roundNow end
-- Bar 1's page arrows (the up/down and its number): gone with round buttons too,
-- by alpha (the game sets it again: kept so), and not clickable while gone (out
-- of fights only: the bar may be protected).
local arrowsHidden, arrowsHooked = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local function KeepArrowsHidden(frame)
	if hiding or not arrowsHidden[frame] then return end
	hiding = true
	frame:SetAlpha(0)
	hiding = false
end
local function SetPageArrows()
	for _, name in ipairs(DIVIDER_BARS) do
		local bar = _G[name]
		local arrows = type(bar) == "table" and bar.ActionBarPageNumber
		if arrows and arrows.SetAlpha and ns.Reachable(arrows) then
			if roundNow and not arrowsHooked[arrows] then
				arrowsHooked[arrows] = true
				hooksecurefunc(arrows, "SetAlpha", KeepArrowsHidden)
			end
			if roundNow ~= (arrowsHidden[arrows] or false) then
				arrowsHidden[arrows] = roundNow or nil
				arrows:SetAlpha(roundNow and 0 or 1)
			end
			if not InCombatLockdown() then
				for _, key in ipairs({ "UpButton", "DownButton" }) do
					local button = arrows[key]
					if button and button.EnableMouse then button:EnableMouse(not roundNow) end
				end
			end
		end
	end
end
-- (Nothing to hide and none hidden: no walk, no hook. Hooked only once it
-- hides them; after that, the game's layout passes cost a look while none
-- is hidden. 2026-12-03: hooked at the first refresh, page off too.)
local SetDividers
local dividersOn = false
local function DividersAgain()
	if dividersOn then C_Timer.After(0, SetDividers) end
end
function SetDividers()
	local over = ns.StyleOverride and ns.StyleOverride("barDividers")
	local hide = over == "hide" or (over ~= "show" and roundNow) or false
	if not hide and not dividersOn and next(dividerHidden) == nil then return end
	dividersOn = hide
	for _, name in ipairs(DIVIDER_BARS) do
		local bar = _G[name]
		if type(bar) == "table" and bar.GetChildren then
			for _, kid in ipairs({ bar:GetChildren() }) do
				if kid.TopEdge and kid.BottomEdge and ns.Reachable(kid) then
					if hide and not dividerHooked[kid] then
						dividerHooked[kid] = true
						hooksecurefunc(kid, "SetAlpha", KeepDividerHidden)
					end
					if hide then
						dividerHidden[kid] = true
						KeepDividerHidden(kid)
					elseif dividerHidden[kid] then
						dividerHidden[kid] = nil
						kid:SetAlpha(1)
					end
				end
			end
		end
	end
	-- (The game lays them out again as the bar changes: hidden again after it.)
	if dividerBarsHooked or not hide then return end
	dividerBarsHooked = true
	for _, name in ipairs(DIVIDER_BARS) do
		local bar = _G[name]
		if type(bar) == "table" and type(bar.UpdateDividers) == "function" then
			hooksecurefunc(bar, "UpdateDividers", DividersAgain)
		end
	end
end

local function EachButton(apply)
	for _, bar in ipairs(BARS) do
		if not bar[2] then
			local button = _G[bar[1]]
			if button then apply(button) end
		end
		for i = 1, bar[2] or 0 do
			local button = _G[bar[1] .. i]
			if button then apply(button) end
		end
	end
	local pad = _G.GamepadMainActionBarFrame
	if pad and type(pad.actionButtons) == "table" then
		for _, button in ipairs(pad.actionButtons) do apply(button) end
	end
end

-- The game's Cooldown Manager (retail): its icons round with round buttons, so
-- the two read as one set. Each icon's art cut by a circle, its cooldown sweep
-- round, and the outline's ring round it as the buttons have. Its icons come and
-- go (a spec, a talent): dressed again as its viewers lay them out.
local CDM_VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer" }
local cdmParts = setmetatable({}, { __mode = "k" })
local function EachCdmIcon(visit)
	local function Look(frame, depth)
		local okKids, kids = pcall(function() return { frame:GetChildren() } end)
		for _, kid in ipairs(okKids and kids or {}) do
			local icon = kid.Icon
			if type(icon) == "table" and icon.GetObjectType and icon:GetObjectType() == "Texture" then
				visit(kid, icon)
			elseif depth < 2 then
				Look(kid, depth + 1)
			end
		end
	end
	for _, name in ipairs(CDM_VIEWERS) do
		local viewer = _G[name]
		if type(viewer) == "table" and viewer.GetChildren then Look(viewer, 0) end
	end
end
-- Round, an icon's picture is cropped in as the round buttons' are: uncropped,
-- art with its own frame drawn in (Evocation's) showed that frame inside the
-- circle. Square again, the game's own crop comes back. The game setting its
-- crop again (an icon refreshed) is cropped in again.
local CDM_TRIM = 0.07
local cdmCrop = setmetatable({}, { __mode = "k" }) -- (icon -> { on, game's 8 corners })
local cropping = false
local function ApplyCdmCrop(icon)
	local crop = cdmCrop[icon]
	if not crop or cropping then return end
	cropping = true
	if crop.on then
		icon:SetTexCoord(CDM_TRIM, 1 - CDM_TRIM, CDM_TRIM, 1 - CDM_TRIM)
	elseif crop.game then
		icon:SetTexCoord(unpack(crop.game))
	end
	cropping = false
end
local function CropCdmIcon(icon, round)
	local crop = cdmCrop[icon]
	if not crop then
		if not round then return end
		crop = { game = { icon:GetTexCoord() } }
		if #crop.game ~= 8 then crop.game = nil end
		cdmCrop[icon] = crop
		hooksecurefunc(icon, "SetTexCoord", function(self)
			if cropping then return end
			local mine = cdmCrop[self]
			if not mine then return end
			if mine.on then
				-- (The game's new crop, kept for going square, then ours again.)
				local corners = { self:GetTexCoord() }
				if #corners == 8 then mine.game = corners end
				ApplyCdmCrop(self)
			end
		end)
	end
	if crop.on == round then return end
	crop.on = round
	ApplyCdmCrop(icon)
end
-- The game's pandemic border (a buff or DoT in its last stretch, when
-- refreshing it is best: CooldownPandemicFXTemplate, a square border and a
-- square sweep 6px out from the icon, a pooled frame the game parents to the
-- icon as it starts). On a round icon: the square art hidden and a round glow
-- of ours instead, the round buttons' proc ring in the game's border red,
-- pulsing. Square or the game's shape: the game's border, untouched.
-- (Its red read off the game's border on Forever, the cdmround run, 2026-11-23.)
local PANDEMIC_R, PANDEMIC_G, PANDEMIC_B = 1, 0.14, 0.08
local pandemicRings = setmetatable({}, { __mode = "k" }) -- (the game's pooled frame -> our glow)
local function DressPandemic(item, art)
	local round = art ~= nil
	local fx = item.PandemicIcon
	if type(fx) ~= "table" or not fx.CreateTexture then return end
	local border = type(fx.Border) == "table" and fx.Border.Border or nil
	SetHidden(border, round)
	if type(fx.FX) == "table" and fx.FX.SetAlpha then fx.FX:SetAlpha(round and 0 or 1) end
	local ring = pandemicRings[fx]
	if round and not ring then
		ring = fx:CreateTexture(nil, "OVERLAY", nil, 6)
		ring:SetBlendMode("ADD")
		ring:SetVertexColor(PANDEMIC_R, PANDEMIC_G, PANDEMIC_B, 1)
		ring.pulse = ring:CreateAnimationGroup()
		ring.pulse:SetLooping("BOUNCE")
		local fade = ring.pulse:CreateAnimation("Alpha")
		fade:SetFromAlpha(1)
		fade:SetToAlpha(0.45)
		fade:SetDuration(0.6)
		pandemicRings[fx] = ring
	end
	if not ring then return end
	if round then
		ring:SetTexture(art.proc)
		-- (On this icon's edge: the frame is pooled, so placed each time it's shown.
		-- Sized as the round buttons' proc: its art reaches PROC_SCALE past the edge.)
		local icon = type(item.Icon) == "table" and item.Icon or item
		local ok, wide = pcall(icon.GetWidth, icon)
		if not ok or type(wide) ~= "number" or (issecretvalue and issecretvalue(wide)) or wide <= 0 then wide = 40 end
		ring:ClearAllPoints()
		ring:SetPoint("CENTER", icon, "CENTER")
		ring:SetSize(wide * PROC_SCALE, wide * PROC_SCALE)
		ring:Show()
		ring.pulse:Play()
	else
		ring.pulse:Stop()
		ring:Hide()
	end
end
-- (For /cine debug cdmround: our glow on a border frame. In game a texture
-- reads back as a file ID, not the path, so it can't be found by its file.)
function ns.CdmPandemicRing(fx) return pandemicRings[fx] end
local cdmArt -- (the icons' shape's art now, SHAPE_ART's; nil: the game's square)
local function DressCdmIcon(item, icon, plan)
	local part = cdmParts[item]
	if not part then
		if not plan.round then return end
		part = { on = {} }
		part.mask = item:CreateMaskTexture()
		part.mask:SetAllPoints(icon)
		cdmParts[item] = part
	end
	part.kids = part.kids or {}
	-- (Ours, as the buttons': a soft edge just inside the ring. The game's
	-- circle has a hard one, a stair step at icon size.)
	if plan.art and part.art ~= plan.art then
		part.art = plan.art
		part.mask:SetTexture(plan.art.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		for _, mask in pairs(part.kids) do mask:SetTexture(plan.art.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") end
	end
	-- (Every texture of the icon's: its picture and any square border or overlay.
	-- Its child frames' too, each cut by a mask of its own on the icon's spot:
	-- uncut, a tracked buff's square backdrop showed round the ring, Forever.)
	local function Cut(holder, mask)
		for _, region in ipairs({ holder:GetRegions() }) do
			if region:GetObjectType() == "Texture" and region.AddMaskTexture then
				if plan.round and not part.on[region] then
					part.on[region] = mask
					region:AddMaskTexture(mask)
				elseif not plan.round and part.on[region] then
					region:RemoveMaskTexture(part.on[region])
					part.on[region] = nil
				end
			end
		end
	end
	Cut(item, part.mask)
	CropCdmIcon(icon, plan.round)
	for _, kid in ipairs({ item:GetChildren() }) do
		-- (Not its sweep (round by its own swipe) nor the Flash when ready, which
		-- cuts its own: Frames.lua.)
		if kid:GetObjectType() ~= "Cooldown" and not kid.edges and kid.CreateMaskTexture then
			local mask = part.kids[kid]
			if not mask and plan.round then
				mask = kid:CreateMaskTexture()
				mask:SetAllPoints(icon)
				mask:SetTexture(plan.art.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
				part.kids[kid] = mask
			end
			if mask then Cut(kid, mask) end
		end
	end
	local cooldown = item.Cooldown
	if cooldown and cooldown.SetSwipeTexture and (plan.round or part.swipe) then
		cooldown:SetSwipeTexture(plan.art and plan.art.swipe or SQUARE_SWIPE)
		part.swipe = plan.round or nil
	end
	-- (The pandemic border: dressed when the game shows it, and now if it's up.)
	if not part.pandemicHooked and type(item.ShowPandemicStateFrame) == "function" then
		part.pandemicHooked = true
		hooksecurefunc(item, "ShowPandemicStateFrame", function(self)
			pcall(DressPandemic, self, cdmArt)
		end)
	end
	DressPandemic(item, plan.art)
	local ring = plan.round and plan.line
	if ring and not part.ring then
		part.ring = item:CreateTexture(nil, "OVERLAY", nil, 7)
		part.ring:SetAllPoints(icon)
	end
	if part.ring then
		part.ring:SetShown(ring and true or false)
		if ring then
			part.ring:SetTexture(plan.art.ring .. math.min(MAX_RING, plan.size))
			part.ring:SetVertexColor(plan.r, plan.g, plan.b, 1)
		end
	end
end
local cdmHooked = false
-- The Cooldown Manager's icons round: its Flash when ready (Frames.lua) goes
-- round with them, else it pulsed a square over a round icon. Gives the mask
-- to cut it with and the ring for its border (thick: px), or nil while square.
function ns.CooldownRoundArt(thick)
	if not cdmArt then return nil end
	return cdmArt.mask, cdmArt.ring .. math.max(1, math.min(MAX_RING, thick or 1))
end
-- The swipe texture for a sweep of our own on a Cooldown Manager icon
-- (CooldownStacks.lua's Arcane Blast timer): round with the icons, else nil
-- (the template's square). The icon's own sweep is set in DressCdmIcon.
function ns.CooldownSwipeTexture()
	return cdmArt and cdmArt.swipe or nil
end
ns.SQUARE_SWIPE = SQUARE_SWIPE
ns.CDM_TRIM = CDM_TRIM
local dressError -- (the last icon that failed to dress, and why: /cine debug cdmround)
-- (For /cine debug cdmround: whether a Cooldown Manager icon has its round
-- look: made, its picture masked, its crop on; and the last failure.)
function ns.CdmIconState(item)
	local part = cdmParts[item]
	local icon = item and item.Icon
	local crop = icon and cdmCrop[icon]
	return part ~= nil, (part and icon and part.on[icon] ~= nil) or false, (crop and crop.on) or false, dressError
end
-- The icons' shape: Cooldown Manager Style's Icons folder tab (cdmIconShape) picks
-- Square or Round for them alone; "bars" (and its page off) follows this page,
-- the buttons' shape. Their ring stays this page's outline either way.
local function CdmPlan()
	local plan = Plan()
	-- (Its Icons folder tab right-clicked off: Same as action bars.)
	local pick = ns.StyleLook("cdmStyle", not ns.CdmStyleTabOn(ns.CDM_STYLE_ICONS_TAB)).cdmIconShape
	if pick == "round" or pick == "square" then
		local own = {}
		for key, value in pairs(plan) do own[key] = value end
		own.round = pick == "round"
		own.art = own.round and SHAPE_ART.round or nil
		return own
	end
	return plan
end
-- A shape's mask, ring and swipe (bars, square or round), as the icons would have it: for pictures of it. Nil: the game's square.
function ns.CooldownShapeArt(pick)
	local art = pick == "round" and SHAPE_ART.round or nil
	if pick ~= "round" and pick ~= "square" then art = Plan().art end
	if art then return art.mask, art.ring .. 2, art.swipe end
end
function ns.RefreshCooldownShape()
	local plan = CdmPlan()
	local was = cdmArt
	cdmArt = plan.art
	-- (Not round now nor just before: nothing to cut or put back, and the
	-- viewers not hooked till one is. Audit 2026-11-25: hooked, and every
	-- icon walked on each of their layouts, with the pages off.)
	if not (cdmArt or was) then return end
	EachCdmIcon(function(item, icon)
		local ok, err = pcall(DressCdmIcon, item, icon, plan)
		if not ok then
			dressError = tostring(err)
			ns.Log("style", "cooldown icon failed: " .. tostring(err))
		end
	end)
	if cdmHooked then return end
	cdmHooked = true
	for _, name in ipairs(CDM_VIEWERS) do
		local viewer = _G[name]
		if type(viewer) == "table" then
			local function Again() C_Timer.After(0, ns.RefreshCooldownShape) end
			if type(viewer.RefreshLayout) == "function" then hooksecurefunc(viewer, "RefreshLayout", Again) end
			if viewer.HookScript then ns.TimedHookScript("Style/ActionBarStyle.lua", viewer, "OnShow", Again) end
		end
	end
end

-- Opacity: each button's own alpha, times the page's. On the buttons, not their
-- bars, so it stacks with CineMode's fade of the bars (Frames.lua) rather than
-- fighting it. What the game sets on a button is kept as its own and ours put
-- over it, so a button it hides by alpha stays hidden.
local opacityNow = 1
local gameAlpha = setmetatable({}, { __mode = "k" })
local settingOpacity = false
-- (Not FadeDetached.lua's writes, on a button another addon detached from its
-- bar: kept as the game's, each glow put the Opacity on once more, B360. What
-- it was given, not read back: that fade may have written since.)
local function KeepOpacity(button, alpha)
	if settingOpacity or ns.DetachedWriting() then return end
	if issecretvalue and issecretvalue(alpha) or type(alpha) ~= "number" then return end
	gameAlpha[button] = alpha
	if opacityNow < 1 then
		settingOpacity = true
		button:SetAlpha(alpha * opacityNow)
		settingOpacity = false
	end
end
-- What FadeDetached.lua has to put on an alpha a button was just given.
function ns.ButtonOpacityOver(button)
	return not settingOpacity and gameAlpha[button] ~= nil and opacityNow or 1
end
local function SetOpacity(button)
	if gameAlpha[button] == nil then
		if opacityNow >= 1 then return end -- (nothing's touched until the page asks)
		local alpha = ns.OwnAlpha(button)
		if issecretvalue and issecretvalue(alpha) then return end
		gameAlpha[button] = alpha
		hooksecurefunc(button, "SetAlpha", KeepOpacity)
	end
	settingOpacity = true
	button:SetAlpha(gameAlpha[button] * opacityNow)
	settingOpacity = false
end

local waiting = false -- (a change made in a fight: done as it ends)
local styled = false -- (the last pass put a look of ours on: another addon taking the buttons over, it comes off)
function ns.RefreshActionBarStyle()
	if InCombatLockdown() then
		waiting = true
		return
	end
	waiting = false
	local others = OthersSkinThem()
	if others and not styled then return end
	local plan = Plan(others and ns.StyleLook("abStyle", true) or nil)
	styled = plan.own or not plan.slots or plan.alpha < 1
	roundNow = plan.loose
	opacityNow = plan.alpha
	local failed
	EachButton(function(button)
		if ns.Reachable(button) then
			local ok, err = pcall(Dress, button, plan)
			if not ok then failed = err end
			ok, err = pcall(SetOpacity, button)
			if not ok then failed = err end
		end
	end)
	if failed then ns.Log("style", "action buttons failed: " .. tostring(failed)) end
	ns.RefreshCooldownShape()
	SetDividers()
	SetPageArrows()
	if ns.ApplyBarArtOverride then ns.ApplyBarArtOverride() end
	-- (The square band bar 1 sits on: round or hexagon buttons on it look out of place.)
	if ns.SetBarBorderOff then ns.SetBarBorderOff(plan.loose) end
end

-- For another addon's frames on the same buttons (Support/FlareUI.lua): whether our look draws a frame of its own, and
-- each button's part by that name. (Asked twice a second while its Addon Conflicts row is on Ours: one list, reused.)
function ns.ActionBarsOwnFrame() return Plan().own end
local theirFrames = {}
function ns.ActionBarsFrames(key)
	wipe(theirFrames)
	EachButton(function(button)
		if button[key] then theirFrames[#theirFrames + 1] = button[key] end
	end)
	return theirFrames
end

-- For the shots' log: what the page means to do and what's come of it.
function ns.ActionBarState()
	local plan, dressed, counted = Plan(), 0, 0
	EachButton(function(button)
		counted = counted + 1
		if parts[button] and parts[button].dressed then dressed = dressed + 1 end
	end)
	local button = _G.ActionButton1
	local normal = button and button.GetNormalTexture and button:GetNormalTexture()
	return ("bars: own %s line %s round %s opacity %s others %s dressed %d/%d normal alpha %s button alpha %s"):format(
		tostring(plan.own), tostring(plan.line), tostring(plan.round), tostring(plan.alpha), tostring(OthersSkinThem()),
		dressed, counted, tostring(normal and normal:GetAlpha()), tostring(button and button:GetAlpha()))
end

-- For the theme shots' log: whether bar 1's first icon can draw.
function ns.ButtonLayers()
	local button = _G.ActionButton1
	if not (button and button.icon) then return "no ActionButton1" end
	local function Of(texture)
		if not texture then return "none" end
		local layer, sub = texture:GetDrawLayer()
		return ("%s %s shown %s alpha %s masks %s"):format(tostring(layer), tostring(sub), tostring(texture:IsShown()),
			tostring(texture:GetAlpha()), tostring(texture.GetNumMaskTextures and texture:GetNumMaskTextures()))
	end
	return ("icon %s; slot back %s; slot art %s"):format(Of(button.icon), Of(button.SlotBackground), Of(button.SlotArt))
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_ENABLED" then
		if waiting then ns.RefreshActionBarStyle() end
		return
	end
	ns.RefreshActionBarStyle()
	C_Timer.After(1, ns.RefreshActionBarStyle) -- (bars some clients build a moment later)
end)

-- For /cine debug buttons: what a client's buttons are made of, and our state.
function ns.ReportActionBarStyle()
	local plan = Plan()
	print(("Cinematic: Action Bars: page %s, others skin them %s, in combat %s, game %s"):format(
		tostring(ns.StyleOn("abStyle")), tostring(OthersSkinThem()), tostring(InCombatLockdown() and true or false),
		tostring(select(4, GetBuildInfo()))))
	print(("own %s, round %s, line %s, size %s, slots %s"):format(tostring(plan.own), tostring(plan.round),
		tostring(plan.line), tostring(plan.size), tostring(plan.slots)))
	local counted, dressed = 0, 0
	EachButton(function(button)
		counted = counted + 1
		if parts[button] and parts[button].dressed then dressed = dressed + 1 end
	end)
	print(("buttons %d, dressed %d"):format(counted, dressed))
	local button = _G.ActionButton1
	if not button then return print("no ActionButton1") end
	local name = button:GetName()
	for _, field in ipairs({ "icon", "IconMask", "NormalTexture", "SlotBackground", "SlotArt", "Border", "Flash",
		"cooldown", "NewActionTexture", "SpellHighlightTexture" }) do
		print(("  %s: %s"):format(field, button[field] and "yes" or "no"))
	end
	print(("  FloatingBG: %s, normal texture: %s, mask maker: %s"):format(
		_G[name .. "FloatingBG"] and "yes" or "no", button:GetNormalTexture() and "yes" or "no",
		button.CreateMaskTexture and "yes" or "no"))
	-- Where each piece sits against the button (to line our square up with the
	-- game's): its size, its offsets from the button's edges, its atlas and
	-- that atlas's own size. To the log too.
	local function Where(label, region)
		if not region then return end
		local okAtlas, atlas = pcall(function() return region.GetAtlas and region:GetAtlas() end)
		atlas = okAtlas and atlas or nil
		local info = atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
		local left, right, top, bottom = region:GetLeft(), region:GetRight(), region:GetTop(), region:GetBottom()
		local bl, br, bt, bb = button:GetLeft(), button:GetRight(), button:GetTop(), button:GetBottom()
		local line = ("  %s: %.1fx%.1f, in by left %.1f right %.1f top %.1f bottom %.1f, atlas %s (%s), coords %s"):format(
			label, region:GetWidth(), region:GetHeight(), (left or 0) - (bl or 0), (br or 0) - (right or 0),
			(bt or 0) - (top or 0), (bottom or 0) - (bb or 0), tostring(atlas),
			info and ("%dx%d"):format(info.width or 0, info.height or 0) or "-",
			region.GetTexCoord and table.concat({ region:GetTexCoord() }, ",", 1, 8) or "-")
		print(line)
		ns.Log("style", "buttons:" .. line)
	end
	Where("button", button)
	Where("icon", button.icon)
	Where("IconMask", button.IconMask)
	Where("normal", button:GetNormalTexture())
	Where("SlotBackground", button.SlotBackground)
	Where("SlotArt", button.SlotArt)
	Where("pushed", button.GetPushedTexture and button:GetPushedTexture())
	Where("highlight", button.GetHighlightTexture and button:GetHighlightTexture())
	local part = parts[button]
	Where("cooldown", button.cooldown)
	if part and part.mask then Where("our mask", part.mask) end
	ns.Log("style", ("buttons: client %s, scale %.3f, own %s round %s"):format(tostring(select(4, GetBuildInfo())),
		button:GetEffectiveScale(), tostring(plan.own), tostring(plan.round)))
end

-- The preview: three icons and an empty slot, dressed by the same code.
local ICONS = { "Interface\\Icons\\Spell_Holy_FlashHeal", "Interface\\Icons\\Ability_Warrior_Rampage",
	"Interface\\Icons\\Spell_Nature_Lightning" }
local PREVIEW_SIZE, PREVIEW_GAP = 45, 8

local function GameArt(texture, atlas, file)
	if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
		texture:SetAtlas(atlas)
	else
		texture:SetTexture(file)
	end
end

-- A button as the game builds bar 1's, to dress as one (icon: nil, an empty slot).
local function MakeButton(parent, size, icon)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(size, size)
	button.noGlow = true
	button.SlotBackground = button:CreateTexture(nil, "BACKGROUND", nil, -1)
	button.SlotBackground:SetAllPoints()
	GameArt(button.SlotBackground, "UI-HUD-ActionBar-IconFrame-Slot", "Interface\\Buttons\\UI-EmptySlot-Disabled")
	button.icon = button:CreateTexture(nil, "BACKGROUND")
	button.icon:SetAllPoints()
	button.icon:SetTexture(icon or "")
	button.icon:SetShown(icon ~= nil)
	button:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
	local normal = button:GetNormalTexture()
	if normal then GameArt(normal, "UI-HUD-ActionBar-IconFrame", "Interface\\Buttons\\UI-Quickslot2") end
	return button
end
-- For the page (Style/ActionBarPage.lua). Dress(button, plan); Plan(look): a look's plan, what's saved when nil.
-- Of(button): what's been made on it (the in-game test's).
ns.ActionBarParts = { Dress = Dress, Of = Parts, Plan = Plan, Look = Look, MakeButton = MakeButton, GameArt = GameArt }

local function MakePreview(content)
	local holder = CreateFrame("Frame", nil, content)
	holder:SetSize(480, 90)
	ns.StyleScene(holder)
	local buttons = {}
	local count = #ICONS + 1
	local left = -(count * PREVIEW_SIZE + (count - 1) * PREVIEW_GAP) / 2
	for i = 1, count do
		local button = MakeButton(holder, PREVIEW_SIZE, ICONS[i])
		button:SetPoint("LEFT", holder, "CENTER", left + (i - 1) * (PREVIEW_SIZE + PREVIEW_GAP), 0)
		button:EnableMouse(false)
		buttons[i] = button
	end
	function holder:Refresh()
		local plan = Plan()
		for _, button in ipairs(buttons) do
			pcall(Dress, button, plan)
			button:SetAlpha(plan.alpha)
		end
	end
	holder:SetScript("OnShow", holder.Refresh)
	return holder
end

ns.MakeActionBarPreview = MakePreview

end) -- (ns.Module "style")
