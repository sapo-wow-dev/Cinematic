-- The menu look (main page's Menu look, ns.MenuSkin): Cinematic's settings
-- pages and windows in HD, flat (dark, a thin edge), or SD, the game's own
-- buttons and windows. Each thing made by these has both looks and shows the
-- one now; ns.ApplyMenuSkin() puts them all in the look again when it
-- changes (the setting, or Forever's Character Models under Auto: checked as
-- a page or window opens). Buttons, windows, checkboxes, sliders, dropdowns
-- and text boxes; HD's accent (a tick, a slider's filled part) is gold.

local _, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("Skin.lua")

local skinned = setmetatable({}, { __mode = "k" }) -- (thing -> its function putting it in a look)
local applied -- (the look they're in)

-- HD's colors, by what each is for. A style theme gives its own
-- (ns.MenuPalette, StyleThemes.lua); these are the ones with none.
local ROLES = { accent = { 1, 0.82, 0 }, edge = { 0.5, 0.5, 0.5 }, field = { 0.06, 0.06, 0.08 },
	window = { 0.04, 0.04, 0.05 }, well = { 0, 0, 0 }, knob = { 0.85, 0.85, 0.85 }, thumb = { 0.7, 0.7, 0.7 } }
local function Role(role)
	local palette = ns.MenuPalette and ns.MenuPalette()
	return palette and palette[role] or ROLES[role]
end
local ROUND = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local function PaintTexture(texture, round, r, g, b, a)
	if round then
		texture:SetTexture(ROUND)
		texture:SetVertexColor(r, g, b, a)
	else
		texture:SetColorTexture(r, g, b, a)
	end
end
-- Things in a role's color, painted again as the theme changes.
local toned = setmetatable({}, { __mode = "k" }) -- (texture -> { role, alpha, round })
local tonedText = setmetatable({}, { __mode = "k" }) -- (gold text -> true)
local function PaintTone(texture, how)
	local color = Role(how[1])
	PaintTexture(texture, how[3], color[1], color[2], color[3], how[2])
end
local function Tone(texture, role, alpha, round)
	local how = { role, alpha, round }
	toned[texture] = how
	PaintTone(texture, how)
end
-- (Text, both ways: on Forever text and vertex color are one.)
local function PaintText(text)
	local color = Role("accent")
	text:SetTextColor(color[1], color[2], color[3])
	if text.SetVertexColor then text:SetVertexColor(color[1], color[2], color[3]) end
end
local paletteKey = "game" -- (the theme the colors are in)
-- A heading in the game's gold: the theme's accent while there is one.
function ns.ToneText(text)
	tonedText[text] = true
	if paletteKey ~= "game" then PaintText(text) end
	return text
end
local function Repaint()
	local key = ns.MenuPaletteKey and ns.MenuPaletteKey() or "game"
	if key == paletteKey then return false end
	paletteKey = key
	for texture, how in pairs(toned) do PaintTone(texture, how) end
	for text in pairs(tonedText) do PaintText(text) end
	return true
end

-- The look things are in now (or will be, made now). Worked out once, not
-- for each thing made; ns.ApplyMenuSkin looks again.
function ns.CurrentMenuSkin()
	applied = applied or ns.MenuSkin()
	return applied
end

-- Puts thing in skin. A look that goes wrong (a client without some method)
-- mustn't stop a page being made: the first error's reported, once.
local reported
local function Apply(thing, apply, skin)
	local ok, err = pcall(apply, thing, skin)
	if not ok and not reported then
		reported = true
		geterrorhandler()(err)
	end
end

-- Every skinned thing in the look, when it's changed (force: all the same).
-- Only what shows now: the rest waits (pending) for its page to open, which calls
-- this again. (Every control on every page at once took 50 ms a theme pick.)
local pending = setmetatable({}, { __mode = "k" })
local function Visible(thing)
	if type(thing) ~= "table" or type(thing.IsVisible) ~= "function" then return true end
	local ok, shown = pcall(thing.IsVisible, thing)
	return not ok or shown ~= false
end
-- A thing left for later put in the look as soon as it shows: a page's other
-- tab or a closed section opened, which doesn't open a page (left as it was,
-- one tab showed HD and the next SD). Hooked once per thing.
local hooked = setmetatable({}, { __mode = "k" })
local function WhenShown(thing)
	if hooked[thing] or type(thing) ~= "table" or type(thing.HookScript) ~= "function" then return end
	hooked[thing] = true
	pcall(thing.HookScript, thing, "OnShow", function(self)
		if pending[self] and skinned[self] then
			pending[self] = nil
			Apply(self, skinned[self], applied)
		end
	end)
end
function ns.ApplyMenuSkin(force)
	local skin = ns.MenuSkin()
	local repainted = Repaint()
	if skin == applied and not force and not repainted then
		-- (Nothing new: just what was left for later and shows now.)
		for thing in pairs(pending) do
			if Visible(thing) then
				pending[thing] = nil
				if skinned[thing] then Apply(thing, skinned[thing], skin) end
			end
		end
		return
	end
	applied = skin
	for thing, apply in pairs(skinned) do
		if Visible(thing) then
			pending[thing] = nil
			Apply(thing, apply, skin)
		else
			pending[thing] = true
			WhenShown(thing)
		end
	end
end

-- A solid backing behind the game's whole settings window (menuBacking, the
-- General page; off by default, the user's ask 2026-12-18), so the world and
-- other frames stop showing through its 80% fill. One texture on the window
-- itself, on its lowest layer and fitted to the edges of the window's own fill, so it
-- shows and hides with the window and sits under all the window's own art.
-- Made the first time it is on; after that only a SetShown. (Pages sit on
-- the window as before; this is not a cover over the page area, which the
-- user removed 2026-12-10.)
do
	local backing
	-- force: on whatever the setting says (the test kit's shots of the settings, Dev/TestKit.lua Run:Shot,
	-- so the world doesn't show through them); called again without it puts the setting's answer back.
	function ns.ApplyMenuBacking(force)
		local on = (force or (ns.db and ns.db.menuBacking)) and true or false
		if not backing then
			local settings = _G.SettingsPanel
			if not on or not settings or not settings.CreateTexture then return end
			backing = settings:CreateTexture(nil, "BACKGROUND", nil, -8)
			-- (Fitted to the window's own fill, not its frame: the frame is 7 px wider on the left, 18 taller
			-- on top and 3 on the right and bottom than the art, so a backing on the whole frame stuck out
			-- past the border, the user's zoom 2026-12-18. The game's template anchors its Bg there:
			-- Blizzard_SettingsPanelTemplates.xml, TOPLEFT 7,-18 and BOTTOMRIGHT -3,3.)
			local fill = settings.Bg
			if fill and fill.GetObjectType then
				backing:SetPoint("TOPLEFT", fill, "TOPLEFT")
				backing:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
			else
				backing:SetPoint("TOPLEFT", settings, "TOPLEFT", 7, -18)
				backing:SetPoint("BOTTOMRIGHT", settings, "BOTTOMRIGHT", -3, 3)
			end
			local color, r, g, b = _G.PANEL_BACKGROUND_COLOR, 0.12, 0.12, 0.13
			if color and color.GetRGB then r, g, b = color:GetRGB() end
			backing:SetColorTexture(r, g, b, 1)
			ns.menuBackingTexture = backing -- (for the checks)
		end
		backing:SetShown(on)
	end
end

local function Register(thing, apply)
	skinned[thing] = apply
	Apply(thing, apply, ns.CurrentMenuSkin())
end

-- Something a page draws its own way in both looks: apply(thing, skin) now,
-- and again each time the look changes.
function ns.OnMenuSkin(thing, apply)
	Register(thing, apply)
end

-- Whether a control's usable (some clients' sliders can't say: then it is).
local function Enabled(control)
	return not control.IsEnabled or control:IsEnabled()
end

-- A flat edge and background on frame, under everything it has: the edge a
-- pixel out all round. Gives edge, bg.
--
-- The edge is one screen pixel, whatever the scale: a fixed 1 is less than
-- a pixel in the settings (their scale is under 1), and rounds away on some
-- rows. Worked out from frame's own scale each time it shows (once its
-- parents, the settings window among them, are set), only moved if it's changed.
-- Off the pixel grid: snapped, a sliver this thin can round to nothing on
-- some rows; off it, it always draws.
local function NoSnap(texture)
	if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
	if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
end
local function SnapEdge(frame, edge, left)
	NoSnap(edge)
	local function Snap()
		local scale = frame:GetEffectiveScale()
		local px = 1
		if PixelUtil and PixelUtil.GetPixelToUIUnitFactor and scale and scale > 0 then
			px = PixelUtil.GetPixelToUIUnitFactor() / scale
		end
		if edge.px ~= px then
			edge.px = px
			edge:ClearAllPoints()
			edge:SetPoint("TOPLEFT", -(left or 0) - px, px)
			edge:SetPoint("BOTTOMRIGHT", px, -px)
		end
	end
	Snap()
	frame:HookScript("OnShow", Snap)
end
local function Flat(frame, role, a, edgeAlpha)
	local edge = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	SnapEdge(frame, edge)
	Tone(edge, "edge", edgeAlpha)
	local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
	bg:SetAllPoints()
	Tone(bg, role, a)
	NoSnap(bg)
	return edge, bg
end

-- frame's textures (made by its template: call before adding ours), but keep's.
local function TexturesOf(frame, keep)
	local art = {}
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:GetObjectType() == "Texture" and not (keep and keep[region]) then art[#art + 1] = region end
	end
	return art
end
local function ShowArt(art, shown)
	for _, piece in ipairs(art) do piece:SetAlpha(shown and 1 or 0) end
end
-- Calls fn after the control's greyed or brought back.
local function OnEnabledChange(control, fn)
	for _, method in ipairs({ "SetEnabled", "Enable", "Disable" }) do
		if control[method] then hooksecurefunc(control, method, fn) end
	end
end

-- The game's art on a button: three pieces on some clients, one texture on
-- others, and its pushed, disabled and highlight ones.
local function ButtonArt(button)
	local art = {}
	for _, piece in ipairs({ button.Left or false, button.Middle or false, button.Right or false,
		button:GetNormalTexture() or false, button:GetPushedTexture() or false,
		button:GetDisabledTexture() or false, button:GetHighlightTexture() or false }) do
		if piece and not art[piece] then
			art[piece] = true
			art[#art + 1] = piece
		end
	end
	return art
end

-- A UIPanelButtonTemplate button in both looks. HD: dark, a thin edge, a
-- lighter hover, dimmed while disabled. SD: as the game draws it. Its own:
-- button:SetSkinEdge(r, g, b, a), the HD edge's colour (a group's, say);
-- button:SetSkinTint(r, g, b), a colour on both looks (nil: none), as for
-- one that's on or wrong.
function ns.SkinButton(button)
	local art = ButtonArt(button)
	local edge, bg = Flat(button, "field", 0.9, 0.5)
	local hover = button:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.08)
	local edgeColor, tint = nil, nil -- (edgeColor: its own, else the theme's)
	local function Paint(self, skin)
		local hd = skin == "HD"
		edge:SetShown(hd)
		bg:SetShown(hd)
		hover:SetShown(hd)
		bg:SetAlpha(Enabled(self) and 1 or 0.5)
		if tint then
			edge:SetColorTexture(tint[1], tint[2], tint[3], 0.8)
		elseif edgeColor then
			edge:SetColorTexture(edgeColor[1], edgeColor[2], edgeColor[3], edgeColor[4])
		else
			PaintTone(edge, toned[edge])
		end
		-- (Alpha, not Hide: the game's button shows its own art again as it's pressed.)
		for _, piece in ipairs(art) do
			piece:SetAlpha(hd and 0 or 1)
			if piece.SetVertexColor then
				piece:SetVertexColor(tint and tint[1] or 1, tint and tint[2] or 1, tint and tint[3] or 1)
			end
		end
	end
	function button:SetSkinEdge(r, g, b, a)
		edgeColor = { r, g, b, a or 0.5 }
		Paint(self, ns.CurrentMenuSkin())
	end
	function button:SetSkinTint(r, g, b)
		tint = r and { r, g, b } or nil
		Paint(self, ns.CurrentMenuSkin())
	end
	-- (Its words: the game's gold, the theme's accent while there is one. The
	-- game puts its gold back each time it's enabled.)
	local label = button.GetFontString and button:GetFontString()
	if label then ns.ToneText(label) end
	-- (Hooked: the game's button has its own, for its art.)
	button:HookScript("OnDisable", function() bg:SetAlpha(0.5) end)
	button:HookScript("OnEnable", function()
		bg:SetAlpha(1)
		if label then ns.ToneText(label) end
	end)
	Register(button, Paint)
	return button
end

-- A panel button is never narrower than its words and a margin: it grows
-- when its words or its width are set (never shrinks below the width it was
-- given). button.keepWidth: its own code sizes it. (Translations ran past
-- the buttons made for the English, "Look kopieren", "Deine behalten",
-- run q97e5: 381 lines.)
local function FitWords(button)
	if button.keepWidth or button.fittingWords then return end
	local text = button:GetFontString()
	local words = text and (tonumber(text:GetUnboundedStringWidth()) or 0) or 0
	local width = tonumber(button:GetWidth()) or 0
	if words > 0 and width > 0 and words + 16 > width then
		button.fittingWords = true
		button:SetWidth(math.ceil(words) + 16)
		button.fittingWords = nil
	end
end

-- A text kept in the room it has: too wide for it, as in some languages, made smaller,
-- down to least of its size (then it's cut, or not, as its own width says). As its words
-- are set, never per frame.
function ns.FitText(text, room, least)
	if not text.SetTextScale then return end
	text:SetTextScale(1)
	local wide = text.GetUnboundedStringWidth and text:GetUnboundedStringWidth() or text:GetStringWidth()
	if type(wide) == "number" and wide > room then text:SetTextScale(math.max(least, room / wide)) end
end

-- A new UIPanelButtonTemplate button on parent, in both looks.
function ns.PanelButton(parent)
	if ns.PageBuildStep then ns.PageBuildStep() end -- (a settings page made ahead: may stop here till the next frame)
	local button = ns.SkinButton(CreateFrame("Button", nil, parent, "UIPanelButtonTemplate"))
	hooksecurefunc(button, "SetText", FitWords)
	hooksecurefunc(button, "SetWidth", FitWords)
	hooksecurefunc(button, "SetSize", FitWords)
	return button
end

-- Every window opened from the settings (DockBeside's, and the others that
-- ask with this) closes as the settings do. (A frame of ours inside the
-- settings window hears it, by its own OnHide: nothing of the game's hooked.)
local closeWithSettings, settingsWatch = {}, nil
function ns.CloseWithSettings(frame)
	closeWithSettings[frame] = true
	local settings = _G.SettingsPanel or _G.InterfaceOptionsFrame
	if settingsWatch or not settings then return end
	settingsWatch = CreateFrame("Frame", nil, settings)
	settingsWatch:SetScript("OnHide", function()
		for each in pairs(closeWithSettings) do each:Hide() end
	end)
end

-- A window opened from the settings sits docked beside them (to their right)
-- as it opens, like the Look panels; its Pop out button lets you drag it
-- anywhere (kept for next time: dockSpots[key]), Dock puts it back. With the
-- settings closed, it opens where it was put to start with. Returns the
-- button (at the top right, left of the X: move it if that's taken).
local function DockSpot(key)
	local spots = ns.db and ns.db.dockSpots
	local spot = type(spots) == "table" and spots[key]
	return type(spot) == "table" and spot.x and spot.y and spot or nil
end
function ns.DockBeside(frame, key)
	local home = { frame:GetPoint(1) }
	-- (A window just made is already shown: its first Show said nothing, so the
	-- Sounds panel, Backups and a camera script's Share opened mid-screen the
	-- first time, over the settings, their Pop out button blank. q2c8c, 2026-12-12.)
	frame:Hide()
	local dock = ns.PanelButton(frame)
	dock:SetSize(70, 20)
	dock:SetPoint("TOPRIGHT", -30, -6)
	local function Place()
		local spot = DockSpot(key)
		local settings = _G.SettingsPanel or _G.InterfaceOptionsFrame
		frame:ClearAllPoints()
		if spot then
			frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", spot.x, spot.y)
		elseif settings and settings:IsShown() then
			-- (No room on their right, the settings moved right of the middle
			-- on a wide screen: on their left, or kept on screen it sat over
			-- them. /cine debug findresults run 2, 2026-11-23.)
			local right, width = settings:GetRight(), frame:GetWidth()
			local left, screen = settings:GetLeft(), UIParent:GetRight()
			local scale = settings:GetEffectiveScale()
			local own, ui = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
			local fitsRight = not (right and width and screen) or right * scale + (width + 4) * own <= screen * ui
			local fitsLeft = left and width and left * scale - (width + 4) * own >= 0
			if not fitsRight and fitsLeft then
				frame:SetPoint("TOPRIGHT", settings, "TOPLEFT", -4, 0)
			else
				frame:SetPoint("TOPLEFT", settings, "TOPRIGHT", 4, 0)
			end
		elseif home[1] then
			frame:SetPoint(unpack(home))
		end
		dock:SetText(ns.L[spot and "Dock" or "Pop out"])
	end
	local function Save(spot)
		if not ns.db then return end
		if type(ns.db.dockSpots) ~= "table" then ns.db.dockSpots = {} end
		ns.db.dockSpots[key] = spot
	end
	dock:SetScript("OnClick", function()
		Save(not DockSpot(key) and { x = frame:GetLeft() + 30, y = frame:GetTop() - 30 } or nil)
		Place()
	end)
	if ns.lowHealthKit then
		ns.lowHealthKit.Tooltip(dock, ns.L["Pop out to move the window anywhere, or dock it back by the settings."])
	end
	-- (Docked, it stays beside the settings: Pop out first to drag it.)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self)
		if DockSpot(key) then self:StartMoving() end
	end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if DockSpot(key) then Save({ x = self:GetLeft(), y = self:GetTop() }) end
		Place()
	end)
	frame:HookScript("OnShow", Place)
	ns.CloseWithSettings(frame)
	return dock
end

-- A UIPanelCloseButton in both looks. HD: a small flat square with an X,
-- in the middle of the game's room for it.
function ns.SkinClose(button)
	local art = ButtonArt(button)
	local square = CreateFrame("Frame", nil, button)
	square:SetSize(18, 18)
	square:SetPoint("CENTER")
	square:SetFrameLevel(button:GetFrameLevel())
	local edge, bg = Flat(square, "field", 0.9, 0.5)
	local hover = button:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints(square)
	hover:SetColorTexture(1, 1, 1, 0.12)
	local x = square:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	x:SetPoint("CENTER", 0, 0)
	x:SetText("X")
	Register(button, function(_, skin)
		local hd = skin == "HD"
		square:SetShown(hd)
		hover:SetShown(hd)
		edge:SetShown(hd)
		bg:SetShown(hd)
		for _, piece in ipairs(art) do piece:SetAlpha(hd and 0 or 1) end
	end)
	return button
end

-- A window (or, inset, a box inside one) made with BackdropTemplate, in
-- both looks: SD the backdrop it has (set it, and its colours, first), HD
-- flat, dark with a thin edge. Checks the look as it opens.
function ns.SkinWindow(frame, inset)
	local info = frame.backdropInfo
	local bgColor = info and { frame:GetBackdropColor() }
	local borderColor = info and { frame:GetBackdropBorderColor() }
	local edge, bg
	if inset then
		edge, bg = Flat(frame, "well", 0.8, 0.5)
	else
		edge, bg = Flat(frame, "window", 0.95, 0.6)
	end
	Register(frame, function(self, skin)
		local hd = skin == "HD" or not info
		edge:SetShown(hd)
		bg:SetShown(hd)
		if not (info and self.SetBackdrop) then return end
		if hd then
			self:SetBackdrop(nil)
		elseif not self.backdropInfo then
			self:SetBackdrop(info)
			if bgColor[1] then self:SetBackdropColor(unpack(bgColor)) end
			if borderColor[1] then self:SetBackdropBorderColor(unpack(borderColor)) end
		end
	end)
	if not inset then frame:HookScript("OnShow", function() ns.ApplyMenuSkin() end) end
	return frame
end

-- A UICheckButtonTemplate checkbox in both looks. HD: a small flat square
-- in the middle of the game's room for it, a gold square in it while ticked,
-- dimmed while greyed. Its label stays as it is. round: a radio button's,
-- a circle with a gold dot.
function ns.SkinCheck(check, round)
	local art = TexturesOf(check)
	local box = CreateFrame("Frame", nil, check)
	box:SetSize(14, 14)
	box:SetPoint("CENTER")
	box:SetFrameLevel(check:GetFrameLevel())
	-- (Its left on a whole screen pixel: a column that lands between two lost
	-- its 1-pixel side edges, the top and bottom still drawn. Across only:
	-- scrolling moves it down and up.)
	box:HookScript("OnShow", function()
		local left = check:GetLeft()
		local scale = box:GetEffectiveScale()
		if not (left and scale and scale > 0 and PixelUtil and PixelUtil.GetPixelToUIUnitFactor) then return end
		local px = PixelUtil.GetPixelToUIUnitFactor() / scale
		local at = (left + (check:GetWidth() - box:GetWidth()) / 2) / px
		box:SetPoint("CENTER", (math.floor(at + 0.5) - at) * px, 0)
	end)
	local edge, bg = Flat(box, "field", 0.9, 0.6)
	if round then
		Tone(edge, "edge", 0.6, true)
		Tone(bg, "field", 0.9, true)
	end
	local tick = box:CreateTexture(nil, "ARTWORK")
	tick:SetSize(8, 8)
	tick:SetPoint("CENTER")
	Tone(tick, "accent", 1, round)
	local hover = check:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints(box)
	PaintTexture(hover, round, 1, 1, 1, 0.12)
	local hd = false
	local function Show()
		tick:SetShown(hd and check:GetChecked() and true or false)
		box:SetAlpha(Enabled(check) and 1 or 0.45)
	end
	hooksecurefunc(check, "SetChecked", Show)
	-- (PostClick, not OnClick: the checkbox makers set OnClick after this,
	-- which would take a hook on it away, leaving the tick as it was.)
	check:HookScript("PostClick", Show)
	OnEnabledChange(check, Show)
	Register(check, function(_, skin)
		hd = skin == "HD"
		box:SetShown(hd)
		hover:SetShown(hd)
		ShowArt(art, not hd)
		Show()
	end)
	return check
end

-- A slider (OptionsSliderTemplate, or the plain one where there's none) in
-- both looks. HD: a thin flat track, gold up to the thumb, and a light
-- flat thumb; dimmed while greyed. The thumb's still the game's, unseen, so
-- dragging is as it was.
function ns.SkinSlider(slider)
	local thumb = slider:GetThumbTexture()
	local art = TexturesOf(slider)
	for _, child in ipairs({ slider:GetChildren() }) do
		for _, piece in ipairs(TexturesOf(child)) do art[#art + 1] = piece end
	end
	local track = CreateFrame("Frame", nil, slider)
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetHeight(4)
	track:SetFrameLevel(slider:GetFrameLevel())
	Flat(track, "field", 0.9, 0.6)
	local fill, knob
	if thumb then
		fill = track:CreateTexture(nil, "ARTWORK")
		fill:SetPoint("LEFT", track, "LEFT")
		fill:SetPoint("RIGHT", thumb, "CENTER")
		fill:SetHeight(4)
		Tone(fill, "accent", 0.75)
		knob = slider:CreateTexture(nil, "OVERLAY")
		knob:SetSize(8, 14)
		knob:SetPoint("CENTER", thumb, "CENTER")
		Tone(knob, "knob", 1)
	end
	slider.skinTrack, slider.skinFill = track, fill -- (gold on its other side: UI/ShowKit.lua's "over")
	local function Dim()
		local alpha = Enabled(slider) and 1 or 0.45
		track:SetAlpha(alpha)
		if knob then knob:SetAlpha(alpha) end
	end
	OnEnabledChange(slider, Dim)
	Register(slider, function(_, skin)
		local hd = skin == "HD"
		track:SetShown(hd)
		if knob then knob:SetShown(hd) end
		ShowArt(art, not hd)
		Dim()
	end)
	return slider
end

-- A - and a + left of a slider of ours, with the gamepad UI on. The game's
-- cursor stands only on what its focus rule takes (a Button, an EditBox, a frame with
-- OnMouseDown / OnMouseUp), and a Slider with only OnValueChanged isn't one: run qf7ec,
-- 334 sliders, rule forever.gamepad.slider-not-focusable. The game's own sliders have step
-- buttons for the same reason. Each click moves the slider one step (its own
-- OnValueChanged then does what a drag does). Built once with the slider, only with the
-- gamepad UI on (turning it on reloads the UI): no buttons, no hooks and no garbage for
-- everyone else. Greyed with the slider.
local STEP_W, STEP_H = 14, 14 -- (inside the slider's own height)
local function PadStep(button)
	local slider = button.slider
	if not Enabled(slider) then return end
	local low, high = slider:GetMinMaxValues()
	local step = slider:GetValueStep()
	if not (step and step > 0) then step = (high - low) / 20 end
	local value = slider:GetValue() + button.direction * step
	-- (Snapped to a whole step from the low end: a float add can land just off one.)
	value = low + math.floor((value - low) / step + 0.5) * step
	slider:SetValue(math.max(low, math.min(high, value)))
end
function ns.PadSliderSteps(slider)
	if slider.padSteps or not (ns.PadMenuOn and ns.PadMenuOn()) then return slider end
	-- (A vertical bar, a list's scroll bar: its two ends give up 16 each to an up and a down button, so
	-- nothing is covered; not made where the bar isn't placed by two ends. Run qcea1: the picker lists'
	-- bars were the 8 sliders left.)
	local vertical = slider.GetOrientation and slider:GetOrientation() == "VERTICAL"
	local top, bottom
	if vertical then
		if not slider.GetNumPoints then return slider end
		for i = 1, ns.NumPoints(slider) do -- (0 when the count is secret or refused)
			local point, rel, relPoint, x, y = slider:GetPoint(i)
			if type(point) == "string" and point:find("TOP") then top = { point, rel, relPoint, x, y }
			elseif type(point) == "string" and point:find("BOTTOM") then bottom = { point, rel, relPoint, x, y } end
		end
		if not (top and bottom) then return slider end
	end
	local plus, minus
	for _, side in ipairs({ { vertical and "v" or "+", 1 }, { vertical and "^" or "-", -1 } }) do
		local button = ns.PanelButton(slider)
		button.keepWidth = true
		button:SetText(side[1])
		button:SetSize(vertical and math.max(14, slider:GetWidth()) or STEP_W, vertical and 14 or STEP_H)
		button:SetFrameLevel(slider:GetFrameLevel() + 2)
		button.slider, button.direction = slider, side[2]
		button:SetScript("OnClick", PadStep)
		if side[2] == 1 then plus = button else minus = button end
	end
	if vertical then
		slider:ClearAllPoints()
		slider:SetPoint(top[1], top[2], top[3], top[4], top[5] - 16)
		slider:SetPoint(bottom[1], bottom[2], bottom[3], bottom[4], bottom[5] + 16)
		minus:SetPoint(top[1], top[2], top[3], top[4], top[5])
		plus:SetPoint(bottom[1], bottom[2], bottom[3], bottom[4], bottom[5])
	end
	local function Grey()
		local on = Enabled(slider)
		plus:SetEnabled(on)
		minus:SetEnabled(on)
	end
	OnEnabledChange(slider, Grey)
	Grey()
	local steps = { plus = plus, minus = minus, vertical = vertical or nil }
	-- A horizontal slider's pair sits on its own two ends, - at the left and + at the right, inside its
	-- height: nothing else on the page can be under them. Above it they covered the slider over and its
	-- value in rows 23 px apart (run q5939); left of it, the name or the page's own layout (the Menu Lab, 21
	-- pages, then 71 findings). The thumb is hidden at the very ends only.
	if not vertical then
		minus:SetPoint("LEFT", slider, "LEFT", 0, 0)
		plus:SetPoint("RIGHT", slider, "RIGHT", 0, 0)
	end
	slider.padSteps = steps
	return slider
end

-- A WowStyle1DropdownTemplate dropdown in both looks. HD: flat, dark, a thin
-- edge, a lighter hover; its arrow and text stay.
function ns.SkinDropdown(dropdown)
	local art = TexturesOf(dropdown, dropdown.Arrow and { [dropdown.Arrow] = true })
	local edge, bg = Flat(dropdown, "field", 0.9, 0.5)
	local hover = dropdown:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.08)
	Register(dropdown, function(_, skin)
		local hd = skin == "HD"
		edge:SetShown(hd)
		bg:SetShown(hd)
		hover:SetShown(hd)
		ShowArt(art, not hd)
	end)
	return dropdown
end

-- A menu's list (and each submenu's) longer than MENU_ROWS entries scrolls,
-- that many tall: else a long one runs off the screen and its last entries
-- can't be reached. (After the menu's made: its entries counted.)
local MENU_ROWS, MENU_ROW_H = 15, 20
function ns.ScrollMenu(description)
	if not description then return end
	local list = description.elementDescriptions
	if type(list) ~= "table" and description.EnumerateElementDescriptions then
		list = {}
		for _, child in description:EnumerateElementDescriptions() do list[#list + 1] = child end
	end
	if type(list) ~= "table" then return end
	if #list > MENU_ROWS and description.SetScrollMode then description:SetScrollMode(MENU_ROWS * MENU_ROW_H) end
	for _, child in ipairs(list) do ns.ScrollMenu(child) end
end

-- A menu title or divider row. Use these, never root:CreateTitle /
-- CreateDivider / CreateSpacer (errors/known.lua menu-row-smartnav-fight).
-- On Forever the game's rows call (whether or not gamepad mode is on: the
-- game's own gamepad code always loads there, and its menus always call it)
-- SmartNavigation_MarkFrameIgnored -> SetSecureValue, blocked in a fight
-- when our code made the row (one "Interface action failed" line each, e.g.
-- Emote Vision's rows on the target menu). Here the same row is built by
-- our own initializer, marked only out of a fight. Other clients (no such
-- call): the game's own rows.
local function QuietRow(root, attach)
	local row = root:CreateFrame()
	row:AddInitializer(function(frame)
		attach(frame)
		local mark = _G.SmartNavigation_MarkFrameIgnored
		if mark and not InCombatLockdown() then mark(frame) end
	end)
	return row
end
function ns.MenuTitle(root, text, color)
	if not root then return end
	if root.padMenu then return root:CreateTitle(text) end -- (our gamepad menu's: below)
	if not (_G.SmartNavigation_MarkFrameIgnored and root.CreateFrame) then
		return root.CreateTitle and root:CreateTitle(text, color)
	end
	local useColor = color or _G.NORMAL_FONT_COLOR
	return QuietRow(root, function(frame)
		local fontString = _G.MenuVariants.CreateFontString(frame)
		frame.fontString = fontString
		fontString:SetTextToFit(text)
		if useColor then fontString:SetTextColor(useColor:GetRGBA()) end
	end)
end
function ns.MenuDivider(root)
	if not root then return end
	if root.padMenu then return root:CreateDivider() end
	if not (_G.SmartNavigation_MarkFrameIgnored and root.CreateFrame) then
		return root.CreateDivider and root:CreateDivider()
	end
	return QuietRow(root, function(frame)
		frame.divider = _G.MenuVariants.CreateDivider(frame)
	end)
end

-- A right-click menu (MenuUtil.CreateContextMenu's), its long lists
-- scrolling.
-- With Forever's gamepad UI on: our own menu window (ns.OpenPadMenu, below).
function ns.ContextMenu(owner, generator)
	if ns.PadMenuOn() then return ns.OpenPadMenu(owner, generator, "context") end
	return MenuUtil.CreateContextMenu(owner, function(menuOwner, root, ...)
		generator(menuOwner, root, ...)
		ns.ScrollMenu(root)
	end)
end

-- A new dropdown on parent in both looks, given as pcall(CreateFrame, ...)
-- gives it: ok and the dropdown (ok false where the client has no
-- DropdownButton or the template). Its long lists scroll (ns.ScrollMenu).
function ns.MenuDropdown(parent)
	local ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	if ok and dropdown and dropdown.SetupMenu then
		ns.SkinDropdown(dropdown)
		ns.PadDropdown(dropdown)
		local setup = dropdown.SetupMenu
		dropdown.SetupMenu = function(self, generator)
			return setup(self, function(owner, root, ...)
				generator(owner, root, ...)
				ns.ScrollMenu(root)
			end)
		end
		-- Rebuilding a scrolling menu while it's open (a pick that refreshes
		-- the page) re-lays its list at the old scroll offset: entries jump
		-- and overlap. So while it's open the rebuild waits until it closes.
		local generate = dropdown.GenerateMenu
		if generate and dropdown.IsMenuOpen then
			local waiting
			local function Later(self)
				if self:IsMenuOpen() then
					C_Timer.After(0.05, function() Later(self) end)
				else
					waiting = nil
					generate(self)
				end
			end
			dropdown.GenerateMenu = function(self, ...)
				if not self:IsMenuOpen() then return generate(self, ...) end
				if waiting then return end
				waiting = true
				C_Timer.After(0, function() Later(self) end)
			end
		end
	end
	return ok, dropdown
end

-- The gamepad menu: WoW Forever's gamepad UI on, our own menu window in
-- place of the game's (MenuUtil). A game menu opened from our code makes the
-- game's gamepad focus code (FrameControlsManager's MenuProxy.OnShow >
-- SmartNavigation) check issecure() and print "Interface action failed
-- because of an AddOn", 3 to 7 times an open (errors/known.lua
-- gamepad-menu-in-settings-line; out in the world it also left the game's
-- bindings blamed on us: gamepad-menu-from-our-click). With the gamepad UI
-- on, ns.ContextMenu and every ns.MenuDropdown / ns.PadDropdown dropdown run
-- their menu's generator on a stand-in description and draw it here: a plain
-- frame of ours, handed to the controller as the Welcome window is
-- (FrameShown, out of fights). Clicks answer as the game's do: a button
-- closes the menu, a checkbox stays open and redraws, a radio closes, an
-- entry with entries opens them in place (a Back row on top); a MenuResponse
-- the callback returns wins. Long lists page with arrow rows and the mouse
-- wheel. Custom row looks (AddInitializer: font samples, swatches) show as
-- their text. Cost: nothing while closed (no events, no OnUpdate); an open
-- runs the generator once (a table per entry, as the game's menus make) and
-- lays out at most 15 pooled rows; while open, an OnUpdate checks the owner
-- is still shown (one call a frame).
do
	local MAX_ROWS, ROW_H = 15, 18
	local RESPONSE = _G.MenuResponse or {}
	local function Number(value, default) return type(value) == "number" and value or default end
	local OPEN, REFRESH, CLOSE = Number(RESPONSE.Open, 1), Number(RESPONSE.Refresh, 2), Number(RESPONSE.Close, 3)
	-- (Methods our menus called that the stand-in doesn't know: Tools/offline/padmenu.lua.)
	local unknown = {}
	ns.padMenuUnknown = unknown

	function ns.PadMenuOn()
		if ns.padMenuForce ~= nil then return ns.padMenuForce end -- (the tests')
		-- (One answer for the gamepad UI everywhere: Frames.lua's, in a pcall and
		-- never on retail. Checkup 2026-12-10.)
		return ns.GamepadUIOn ~= nil and ns.GamepadUIOn() or false
	end

	-- The gamepad UI's cursor lists the settings window's buttons only when a frame is MADE in it (its CreateFrame
	-- hook, SmartNavigation.lua:260), not as a page or tab already made is shown: after one was shown the cursor stood
	-- on nothing, or on a list from the page before (runs q5939, q0218). Asked to look again, out of combat, it listed
	-- 133 buttons where it had 60 and gave no error (run q7081). So a page, tab or icon shown asks (ns.PadRescan);
	-- the look is taken once, a moment after the last ask, and only with the gamepad UI on and the window open.
	local rescanWaiting = false
	local function Rescan()
		rescanWaiting = false
		local nav, panel = rawget(_G, "SmartNavigation"), _G.SettingsPanel
		if InCombatLockdown() or not (type(nav) == "table" and nav.RefreshButtonGroups and panel and panel:IsShown()) then return end
		ns.padRescans = (ns.padRescans or 0) + 1 -- (/cine debug padreach)
		pcall(nav.RefreshButtonGroups, nav)
	end
	function ns.PadRescan()
		if rescanWaiting or not ns.PadMenuOn() then return end
		rescanWaiting = true
		C_Timer.After(0.2, Rescan)
	end

	-- The stand-in description: what the game's menu description offers our
	-- generators (Create*, Set*), kept as plain fields. Any other method
	-- (capitalized, as the game's are) is noted and does nothing
	-- (Create*/Queue*: a row not drawn); an unset field is nil.
	local Desc = {}
	local function Noop() end
	local meta = { __index = function(_, key)
		local method = Desc[key]
		if method ~= nil then return method end
		if type(key) ~= "string" or not key:find("^%u") then return nil end
		unknown[key] = true
		if type(key) == "string" and (key:find("^Create") or key:find("^Queue")) then return Desc.CreateOther end
		return Noop
	end }
	local function New(parent, kind, text)
		local d = setmetatable({ kind = kind, text = text, padMenu = true, elementDescriptions = {} }, meta)
		if parent then
			local list = parent.elementDescriptions
			list[#list + 1] = d
		end
		return d
	end
	function Desc:CreateButton(text, onClick, data)
		local d = New(self, "button", text)
		d.onClick, d.data = onClick, data
		return d
	end
	function Desc:CreateCheckbox(text, isSelected, setSelected, data)
		local d = New(self, "check", text)
		d.isSelected, d.onClick, d.data, d.response = isSelected, setSelected, data, REFRESH
		return d
	end
	function Desc:CreateRadio(text, isSelected, setSelected, data)
		local d = New(self, "radio", text)
		d.isSelected, d.onClick, d.data = isSelected, setSelected, data
		return d
	end
	function Desc:CreateTitle(text) return New(self, "title", text) end
	function Desc:CreateDivider() return New(self, "divider") end
	function Desc:CreateSpacer() return New(self, "spacer") end
	function Desc:CreateOther() return New(self, "other") end
	Desc.QueueTitle, Desc.QueueDivider, Desc.QueueSpacer = Desc.CreateTitle, Desc.CreateDivider, Desc.CreateSpacer
	Desc.CreateFrame, Desc.CreateTemplate = Desc.CreateOther, Desc.CreateOther
	function Desc:SetEnabled(enabled) self.enabled = enabled end
	function Desc:IsEnabled()
		local enabled = self.enabled
		if type(enabled) == "function" then return enabled(self) and true or false end
		return enabled ~= false
	end
	function Desc:SetResponse(response) self.response = response end
	function Desc:SetTooltip(fn) self.tooltip = fn end
	function Desc:SetOnEnter(fn) self.onEnter = fn end
	function Desc:SetOnLeave(fn) self.onLeave = fn end
	function Desc:SetData(data) self.data = data end
	function Desc:GetData() return self.data end
	function Desc:HasElements() return #self.elementDescriptions > 0 end
	function Desc:EnumerateElementDescriptions() return ipairs(self.elementDescriptions) end
	function Desc:IsSelected() return self.isSelected ~= nil and self.isSelected(self.data) and true or false end
	-- (Looks, sounds and the game's own layout: nothing to do here.)
	for _, name in ipairs({ "AddInitializer", "SetFinalInitializer", "SetScrollMode", "SetGridMode",
		"SetMinimumWidth", "SetSoundKit", "SetSelectionIgnored" }) do
		Desc[name] = Noop
	end

	local win, owner, ownerKind, rows
	local stack = {} -- (the lists shown: the menu's, then each opened entry's; each { desc, offset })
	local opens, padIn, padLeave = 0, false, false
	local INPUT = { buttonName = "LeftButton" }

	local function Close() if win and win:IsShown() then win:Hide() end end
	local function Manager() return _G.GamepadMode and _G.GamepadMode.FrameControlsManager end
	-- (The controller: as the Welcome window, rule forever.gamepad.addon-frameshown.)
	local function PadJoin()
		if padIn or InCombatLockdown() then return end
		local m = Manager()
		if not (m and m.FrameShown) then return end
		padIn = pcall(m.FrameShown, m, win)
	end
	local function PadLeave()
		if not padIn then return end
		if InCombatLockdown() then
			padLeave = true
			win:RegisterEvent("PLAYER_REGEN_ENABLED")
			return
		end
		local m = Manager()
		if m and m.FrameHidden then pcall(m.FrameHidden, m, win) end
		padIn, padLeave = false, false
	end

	local Render
	local function Pick(row)
		local what, d = row.what, row.desc
		local top = stack[#stack]
		if what == "back" then
			stack[#stack] = nil
			return Render()
		elseif what == "up" or what == "down" then
			top.offset = top.offset + (what == "up" and -row.step or row.step)
			return Render()
		end
		if not (d and d:IsEnabled()) then return end
		if d:HasElements() then
			stack[#stack + 1] = { desc = d, offset = 0 }
			return Render()
		end
		if not d.onClick then return end
		local was, response = opens, d.response
		local answer = d.onClick(d.data, INPUT, win)
		if answer then response = answer end
		-- (The callback opened another menu, or shut this one: it's done.)
		if opens ~= was or not win:IsShown() then return end
		if response == OPEN then return end
		if response == REFRESH then return Render() end
		if response == CLOSE and #stack > 1 then
			stack[#stack] = nil
			return Render()
		end
		Close()
	end
	local function Enter(row)
		local d = row.desc
		if row.what ~= "item" or not d then return end
		if d.tooltip then
			GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
			d.tooltip(GameTooltip, d)
			GameTooltip:Show()
		end
		if d.onEnter then d.onEnter(row, d) end
	end
	local function Leave(row)
		if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
		local d = row.desc
		if row.what == "item" and d and d.onLeave then d.onLeave(row, d) end
	end

	local function Row()
		local row = CreateFrame("Button", nil, win)
		row:SetHeight(ROW_H)
		local hover = row:CreateTexture(nil, "HIGHLIGHT")
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.1)
		row.box = row:CreateTexture(nil, "ARTWORK")
		row.box:SetSize(16, 16)
		row.box:SetPoint("LEFT", 2, 0)
		row.mark = row:CreateTexture(nil, "OVERLAY")
		row.mark:SetSize(16, 16)
		row.mark:SetPoint("CENTER", row.box)
		row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.text:SetJustifyH("LEFT")
		row.text:SetWordWrap(false)
		row.text:SetPoint("RIGHT", -16, 0)
		row.arrow = row:CreateTexture(nil, "ARTWORK")
		row.arrow:SetSize(12, 12)
		row.arrow:SetPoint("RIGHT", -2, 0)
		row.line = row:CreateTexture(nil, "ARTWORK")
		row.line:SetHeight(1)
		row.line:SetPoint("LEFT", 4, 0)
		row.line:SetPoint("RIGHT", -4, 0)
		row.line:SetColorTexture(1, 1, 1, 0.25)
		row:SetScript("OnClick", Pick)
		row:SetScript("OnEnter", Enter)
		row:SetScript("OnLeave", Leave)
		return row
	end

	-- One row of the list: what it is, how it looks, how wide it wants to be.
	local function Fill(row, what, d, y)
		row.what, row.desc = what, d
		local kind = d and d.kind
		local text, indent, height, clickable = d and d.text or "", 6, ROW_H, true
		local r, g, b = 1, 1, 1
		row.box:Hide()
		row.mark:Hide()
		row.arrow:Hide()
		row.line:Hide()
		if what == "back" then
			text, r, g, b = "< " .. tostring(d.text or ""), 1, 0.82, 0
		elseif what == "up" or what == "down" then
			text = ""
			row.arrow:SetTexture(what == "up" and "Interface\\Buttons\\Arrow-Up-Up" or "Interface\\Buttons\\Arrow-Down-Up")
			row.arrow:ClearAllPoints()
			row.arrow:SetPoint("CENTER")
			row.arrow:Show()
		elseif kind == "title" then
			r, g, b, clickable = 1, 0.82, 0, false
		elseif kind == "divider" or kind == "spacer" then
			text, height, clickable = "", kind == "divider" and 9 or 8, false
			row.line:SetShown(kind == "divider")
		else
			local enabled = d:IsEnabled()
			if not enabled then r, g, b = 0.5, 0.5, 0.5 end
			if kind == "check" or kind == "radio" then
				indent = 22
				local on = d:IsSelected()
				row.box:Show()
				if kind == "check" then
					row.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
					row.box:SetTexCoord(0, 1, 0, 1)
					row.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
					row.mark:SetTexCoord(0, 1, 0, 1)
				else
					row.box:SetTexture("Interface\\Buttons\\UI-RadioButton")
					row.box:SetTexCoord(0, 0.25, 0, 1)
					row.mark:SetTexture("Interface\\Buttons\\UI-RadioButton")
					row.mark:SetTexCoord(0.25, 0.5, 0, 1)
				end
				row.mark:SetShown(on)
			end
			if d:HasElements() then
				row.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
				row.arrow:ClearAllPoints()
				row.arrow:SetPoint("RIGHT", -2, 0)
				row.arrow:Show()
			end
		end
		row.text:SetPoint("LEFT", indent, 0)
		row.text:SetText(text)
		row.text:SetTextColor(r, g, b)
		row:SetEnabled(clickable)
		row:SetHeight(height)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", win, "TOPLEFT", 6, y)
		row:SetPoint("RIGHT", win, "RIGHT", -6, 0)
		row:Show()
		local width = row.text.GetUnboundedStringWidth and row.text:GetUnboundedStringWidth()
			or row.text:GetStringWidth() or 0
		return height, indent + width + 22
	end

	function Render()
		local top = stack[#stack]
		if not (win and top) then return end
		local items = {}
		for _, child in ipairs(top.desc.elementDescriptions) do
			if child.kind ~= "other" then items[#items + 1] = child end
		end
		local back = #stack > 1
		local slots, n = MAX_ROWS - (back and 1 or 0), #items
		local first, last, up, down, step = 1, n, false, false, 1
		if n > slots then
			top.offset = math.max(0, math.min(top.offset, n - slots + 1))
			up = top.offset > 0
			local room = slots - (up and 1 or 0)
			down = top.offset + room < n
			if down then room = room - 1 end
			first, last, step = top.offset + 1, top.offset + room, math.max(1, room - 1)
		else
			top.offset = 0
		end
		local y, width, used = -6, 120, 0
		local function Use(what, d)
			used = used + 1
			local row = rows[used]
			row.step = step
			local height, wants = Fill(row, what, d, y)
			y = y - height
			if wants > width then width = wants end
		end
		if back then Use("back", top.desc) end
		if up then Use("up") end
		for i = first, last do Use("item", items[i]) end
		if down then Use("down") end
		for i = used + 1, #rows do rows[i]:Hide() end
		win:SetSize(math.min(420, width + 12), -y + 6)
	end

	local function Make()
		win = CreateFrame("Frame", "CinematicPadMenu", UIParent, "BackdropTemplate")
		win:SetFrameStrata("FULLSCREEN_DIALOG")
		win:SetToplevel(true)
		win:SetClampedToScreen(true)
		win:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
			insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		win:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
		ns.SkinWindow(win)
		win:EnableMouse(true)
		win:EnableMouseWheel(true)
		win:Hide()
		-- (Every row made now, before the controller looks for the window's buttons.)
		rows = {}
		for i = 1, MAX_ROWS do rows[i] = Row() end
		win.rows = rows -- (the tests')
		win.Close = Close -- (a callback's menu argument: menu:Close())
		-- (The controller's back button: SmartNavigation's AttemptClose asks this first.)
		win.SmartNavigationCloseHandler = function() Close() return true end
		win:SetScript("OnMouseWheel", function(_, delta)
			local top = stack[#stack]
			if not top then return end
			top.offset = top.offset - delta * 3
			Render()
		end)
		win:SetScript("OnEvent", function(self, event)
			if event == "PLAYER_REGEN_ENABLED" then
				self:UnregisterEvent("PLAYER_REGEN_ENABLED")
				if padLeave and not self:IsShown() then PadLeave() end
				return
			end
			-- (GLOBAL_MOUSE_DOWN: a click off it closes it; on a dropdown
			-- that opened it, the dropdown's own click does.)
			if self:IsMouseOver() then return end
			if ownerKind == "dropdown" and owner and owner.IsMouseOver and owner:IsMouseOver() then return end
			Close()
		end)
		win:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
		win:SetScript("OnHide", function(self)
			self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
			for _, row in ipairs(rows) do
				if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
			end
			PadLeave()
			local was = owner
			owner, ownerKind, stack = nil, nil, {}
			-- (A dropdown's shown pick, as the game's close updates it.)
			if was and was.padGenerator and was.GenerateMenu then was:GenerateMenu() end
		end)
		-- (Under the addon's error net and the profiler, as every loop: ns.SetOnUpdate.
		-- Runs only while the window shows. Checkup 2026-12-10, padmenuloopmatrix.)
		ns.SetOnUpdate(win, function()
			if owner and owner.IsVisible and not owner:IsVisible() then Close() end
		end)
		-- Escape closes it; every other key goes on to the game. (Keys out
		-- of fights only: SetPropagateKeyboardInput.)
		win:SetScript("OnKeyDown", function(self, key)
			local escape = key == "ESCAPE"
			if not InCombatLockdown() then self:SetPropagateKeyboardInput(not escape) end
			if escape then Close() end
		end)
	end

	-- Opens generator's menu in our window: at owner's bottom edge for a
	-- dropdown, at the cursor for the rest (as the game's context menus).
	-- Returns the window (ns.ContextMenu's caller keeps it as the menu).
	function ns.OpenPadMenu(menuOwner, generator, kind)
		if not win then Make() end
		Close()
		local root = New(nil, "root")
		generator(menuOwner, root)
		opens = opens + 1
		owner, ownerKind = menuOwner, kind
		stack = { { desc = root, offset = 0 } }
		win.root = root -- (the tests')
		win:ClearAllPoints()
		if kind == "dropdown" and menuOwner then
			win:SetPoint("TOPLEFT", menuOwner, "BOTTOMLEFT", 0, -2)
		else
			local x, y = GetCursorPosition()
			local scale = UIParent:GetEffectiveScale()
			win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (x or 0) / scale, (y or 0) / scale)
		end
		local keys = not InCombatLockdown()
		win:EnableKeyboard(keys)
		if keys then win:SetPropagateKeyboardInput(true) end
		win:Show()
		Render()
		PadJoin()
		return win
	end
	-- (What it's open for, while it is: the tests' and the dropdowns'.)
	function ns.PadMenuOwner() return win and win:IsShown() and owner or nil end
	function ns.PadMenuWindow() return win end
	ns.padDropdowns = setmetatable({}, { __mode = "k" }) -- (the tests': every dropdown routed here)

	-- A dropdown (DropdownButton, WowStyle1DropdownTemplate) of ours: with
	-- the gamepad UI on, its menu opens in our window. Its own click
	-- (OnMouseDown_Intrinsic > SetMenuOpen) and the controller's both go
	-- through OpenMenu / IsMenuOpen / CloseMenu, so those three answer for
	-- our window; its shown pick still comes from the game's description
	-- (SetupMenu, GenerateMenu), untouched. Gamepad UI off: the game's menu.
	function ns.PadDropdown(dropdown)
		if not (dropdown and dropdown.SetupMenu and dropdown.OpenMenu) or ns.padDropdowns[dropdown] then
			return dropdown
		end
		ns.padDropdowns[dropdown] = true
		local setup, open, isOpen, closeMenu = dropdown.SetupMenu, dropdown.OpenMenu, dropdown.IsMenuOpen,
			dropdown.CloseMenu
		dropdown.SetupMenu = function(self, generator)
			self.padGenerator = generator
			return setup(self, generator)
		end
		dropdown.OpenMenu = function(self, ...)
			if not (self.padGenerator and ns.PadMenuOn()) then return open(self, ...) end
			if not self:IsEnabled() or ns.PadMenuOwner() == self then return end
			ns.OpenPadMenu(self, self.padGenerator, "dropdown")
		end
		dropdown.IsMenuOpen = function(self)
			return ns.PadMenuOwner() == self or isOpen(self)
		end
		dropdown.CloseMenu = function(self, ...)
			if ns.PadMenuOwner() == self then Close() end
			return closeMenu(self, ...)
		end
		return dropdown
	end
end

-- An InputBoxTemplate text box in both looks. HD: a flat dark well with a
-- thin edge where the game's art was (it starts 5 left of the box, where
-- the text begins).
function ns.SkinEditBox(box)
	local art = {}
	for _, piece in ipairs({ box.Left or false, box.Middle or false, box.Right or false }) do
		if piece then art[#art + 1] = piece end
	end
	if #art == 0 then art = TexturesOf(box) end
	local edge = box:CreateTexture(nil, "BACKGROUND", nil, -8)
	SnapEdge(box, edge, 5)
	Tone(edge, "edge", 0.5)
	local bg = box:CreateTexture(nil, "BACKGROUND", nil, -7)
	bg:SetPoint("TOPLEFT", -5, 0)
	bg:SetPoint("BOTTOMRIGHT")
	Tone(bg, "well", 0.8)
	NoSnap(bg)
	box.skinEdge, box.skinWell = edge, bg -- (a page with a box of its own hides them: EmotePage.lua)
	Register(box, function(_, skin)
		local hd = skin == "HD"
		edge:SetShown(hd)
		bg:SetShown(hd)
		ShowArt(art, not hd)
	end)
	return box
end

-- How far a scroll frame can scroll, always a number to do math on, or nil.
-- The game's own answer comes back secret (WoW Forever) when something on the
-- page is placed by a hidden number, and any math on it is an error (B243):
-- the page's own height gives it then. Every reader of a range asks this
-- (Tools/offline/scrollsecret.lua looks for one that doesn't).
-- yrange: the range as already told, by OnScrollRangeChanged.
function ns.ScrollRange(scroll, yrange)
	yrange = yrange or scroll:GetVerticalScrollRange()
	if not (issecretvalue and issecretvalue(yrange)) then return yrange or 0 end
	local child = scroll:GetScrollChild()
	local tall, view = child and child:GetHeight(), scroll:GetHeight()
	if not tall or issecretvalue(tall) or issecretvalue(view) then return nil end
	return math.max(0, tall - view)
end

-- A UIPanelScrollFrameTemplate scroll frame's bar in both looks. HD: a thin
-- flat track and a light flat thumb; its up and down buttons still there to
-- click, unseen. Where the bar isn't as expected, it's left as it is.
function ns.SkinScroll(scroll)
	local name = scroll:GetName()
	local bar = scroll.ScrollBar or (name and _G[name .. "ScrollBar"])
	local thumb = bar and bar.GetThumbTexture and bar:GetThumbTexture()
	if not thumb then return scroll end
	local art = TexturesOf(bar)
	for _, child in ipairs({ bar:GetChildren() }) do
		if child.GetNormalTexture then
			for _, piece in ipairs(ButtonArt(child)) do art[#art + 1] = piece end
		else
			for _, piece in ipairs(TexturesOf(child)) do art[#art + 1] = piece end
		end
	end
	local track = CreateFrame("Frame", nil, bar)
	track:SetPoint("TOP", 0, 14)
	track:SetPoint("BOTTOM", 0, -14)
	track:SetWidth(6)
	track:SetFrameLevel(bar:GetFrameLevel())
	Flat(track, "field", 0.6, 0.35)
	local knob = bar:CreateTexture(nil, "OVERLAY")
	knob:SetWidth(6)
	knob:SetPoint("TOP", thumb, "TOP", 0, -2)
	knob:SetPoint("BOTTOM", thumb, "BOTTOM", 0, 2)
	Tone(knob, "thumb", 0.9)
	Register(bar, function(_, skin)
		local hd = skin == "HD"
		track:SetShown(hd)
		knob:SetShown(hd)
		ShowArt(art, not hd)
	end)
	-- The bar only while there's something to scroll to: a page that fits
	-- shows none (after the game's own handler, which shows it either way).
	-- A range come back secret (something on the page placed by a hidden
	-- number) never reaches the bar: it would keep it, and the game's own code
	-- does math on the bar's ends at each scroll (B243). ns.ScrollRange can't
	-- tell either: the bar stays as it was.
	local function FitBar(self, _, yrange)
		yrange = ns.ScrollRange(self, yrange)
		if yrange then bar:SetShown(yrange >= 1) end
	end
	local game = scroll:GetScript("OnScrollRangeChanged")
	if game then
		scroll:SetScript("OnScrollRangeChanged", function(self, _, yrange)
			yrange = ns.ScrollRange(self, yrange)
			if yrange then game(self, 0, yrange) end
		end)
	end
	scroll:HookScript("OnScrollRangeChanged", FitBar)
	scroll:HookScript("OnShow", function(self) FitBar(self) end)
	FitBar(scroll)
	return scroll
end

-- Each of these on a control the page goes on to use: one that goes wrong
-- leaves the control in the game's look (the first error reported, once),
-- never stops the page being made.
for _, name in ipairs({ "SkinButton", "SkinClose", "SkinWindow", "SkinCheck", "SkinSlider", "SkinDropdown",
	"SkinEditBox", "SkinScroll" }) do
	local skin = ns[name]
	ns[name] = function(control, ...)
		-- (A settings page made ahead may stop here till the next frame: out
		-- here, as it can't inside the pcall.)
		if ns.PageBuildStep then ns.PageBuildStep() end
		local ok, err = pcall(skin, control, ...)
		if not ok and not reported then
			reported = true
			geterrorhandler()(err)
		end
		-- (What's asked of a skinned button, there even when it didn't take.)
		if name == "SkinButton" and control then
			control.SetSkinEdge = control.SetSkinEdge or function() end
			control.SetSkinTint = control.SetSkinTint or function() end
		end
		return control
	end
end
