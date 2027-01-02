-- The simple settings page's pieces (Craft Vision's and Vitals Vision's look, for the pages made after them):
-- a card of lines, each a name with its slider, switch or picks on it, some opening more under them (one at a
-- time a card), a "+ More" card, and a picture that stays put over them while they scroll.
--
--   local P = ns.CardPage(kit, canvas, content, { key = <the page's switch>, changed = fn, paint = fn })
--   P.Picture({ ... })                     the picture (before the cards: they go under it)
--   local card = P.Card()  P.More()        the cards
--   local line = card:Line(label, { ... })  a line: slider, switch, picks, colors, value, opens
--   line.sub:Line(...)  line.sub:ShowIn(...) what it opens
--   P.Done(name)                           once all of it is made
-- One of a page's tabs instead (Camera/ControlsPage.lua): content is the tab's frame (ns.PageTabsBelow's host), spec.tab
-- the page's own content; the picture is at the tab's top and scrolls with it. spec.on: whether it's on at all, when
-- that's more than its switch.
--
-- Always loaded (Style left out or not: Atmosphere's pages need it). Made with a page's body, the first time it
-- opens. Cost: nothing outside an open page; a change lays the lines out again (a few SetPoint calls a line, no
-- garbage) and draws the picture once; a loop only while a picture's eye plays.
local _, ns = ...
local L = ns.L

local WIDTH, ROW_H = 560, 36
local AT, SLIDER_W = 200, 180 -- (where a line's control starts, on every line; a slider's width)
local NAME_X, SUB_X = 12, 28
local GRAY = { 0.565, 0.565, 0.585 }
local GOLD = { 1, 0.82, 0 }
local WELL, PICKED, NO_EDGE = { 0.06, 0.06, 0.07 }, { 0.212, 0.212, 0.231 }, { 0, 0, 0, 0 }
local WELL_EDGE = { 0.29, 0.29, 0.31, 1 }
ns.CARD_WIDTH = WIDTH

-- Look C's colors and its rounded box (Style/StyleThemes.lua), or with Style left out the same colors in a plain
-- box: its one texture is made at the first call.
function ns.CardColors()
	return ns.LOOK_C or { GROUND = { 0.07, 0.07, 0.08 }, RAISED = { 0.11, 0.11, 0.12 }, EDGE = { 0.24, 0.24, 0.26, 0.8 },
		HOVER = { 0.14, 0.14, 0.15 }, HOVER_EDGE = { 0.36, 0.36, 0.38, 0.9 },
		PICK = { 0.24, 0.2, 0.06 }, PICK_EDGE = { 1, 0.82, 0, 0.55 },
		GOLD = { 1, 0.82, 0 }, SOFT = { 0.78, 0.78, 0.78 }, DIM = { 0.5, 0.5, 0.52 } }
end
function ns.CardBox(frame, fill, edge, corner)
	if ns.RoundBox then return ns.RoundBox(frame, fill, edge, corner) end
	local flat = frame.cardFlat
	if not flat then
		flat = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
		flat:SetAllPoints()
		frame.cardFlat = flat
	end
	flat:SetColorTexture(fill[1], fill[2], fill[3], fill[4] or 1)
end

-- The settings pages' chips, soft gray (2026-12-26, the user: gold on each was "too much gold"): on, a gray shape with
-- white words; off, its words alone; one that can't be picked, fainter than off. button: one that does something in
-- place of being on or off ("+ Add"), a dark shape. picked: the one opened under the chips, a light edge.
-- Cost: drawn as a page is laid out, clicked or pointed at, and only when its look changed; no garbage.
local CHIP_ON, CHIP_BUTTON, NOTHING = { 0.173, 0.173, 0.188 }, { 0.06, 0.06, 0.07 }, { 0, 0, 0, 0 }
local BUTTON_EDGE, OVER_EDGE, OPEN_EDGE = { 0.27, 0.27, 0.29, 1 }, { 0.36, 0.36, 0.38, 1 }, { 0.85, 0.7, 0.1, 1 }
local CHIP_OPEN = { 0.2, 0.17, 0.07 } -- (the open one, gold as the sliders: a pale edge alone was missed, the user, 2026-12-29)
ns.CHIP_DIM = 0.5 -- (how much of one that can't be picked shows)
local function DrawChip(chip)
	local on, button, dim, picked = chip.softOn, chip.softButton, chip.softDim, chip.softPicked
	local over = chip.softOver and not dim
	local look = (on and 1 or 0) + (button and 2 or 0) + (picked and 4 or 0) + (over and 8 or 0)
	if chip.softLook == look then return end
	chip.softLook = look
	ns.CardBox(chip, picked and CHIP_OPEN or on and CHIP_ON or button and CHIP_BUTTON or NOTHING,
		picked and OPEN_EDGE or over and OVER_EDGE or button and not on and BUTTON_EDGE or NOTHING, chip.softCorner)
	local c = over and 1 or on and 0.9 or button and 0.74 or 0.467
	chip.words:SetTextColor(c, c, math.min(1, c + 0.02))
end
function ns.PaintSoftChip(chip, on, corner, button, dim, picked)
	chip.softOn, chip.softCorner, chip.softButton, chip.softDim, chip.softPicked = on, corner, button, dim, picked
	DrawChip(chip)
end
-- (After its tooltip is set: that takes OnEnter over.)
function ns.SoftChipHover(chip)
	chip:HookScript("OnEnter", function(self)
		self.softOver = true
		DrawChip(self)
	end)
	chip:HookScript("OnLeave", function(self)
		self.softOver = nil
		DrawChip(self)
	end)
end

-- The places behind the previews: the game's own loading screens, each { file, left, right, top, bottom }: its
-- painting's share of the file, without the frame and the logo. (Every file is shown 16:9, whatever its own size.)
ns.PREVIEW_SCENES = {
	arathi = { "Loadingscreen_ArathiBasin_update_wide", 0.004, 0.996, 0.305, 0.845 },
	monastery = { "LoadScreenScarletMonastery2", 0.004, 0.996, 0.285, 0.815 },
	raid = { "LoadScreenRaid", 0.004, 0.996, 0.25, 0.78 }, -- (between its logo and its frame)
	winter = { "Loadingscreen_ArathiBasinwinter", 0.004, 0.996, 0.305, 0.845 },
	storm = { "LoadscreenThunderkingRaid", 0.004, 0.996, 0.285, 0.815 },
	desert = { "LoadScreenZulFarrak", 0.004, 0.996, 0.285, 0.775 },
	lava = { "LoadScreenMoltenCore", 0.004, 0.996, 0.285, 0.775 },
	chasm = { "LoadScreenRagefireChasm", 0.004, 0.996, 0.285, 0.775 },
	crypt = { "LoadScreenScholomance", 0.004, 0.996, 0.285, 0.775 },
	dungeon = { "LoadScreenDungeon", 0.004, 0.996, 0.285, 0.775 },
	shadowfang = { "LOADSCREENSHADOWFANGKEEP", 0.004, 0.996, 0.305, 0.845 },
	forest = { "LoadScreenEnviroment", 0.004, 0.996, 0.245, 0.795 }, -- (under its logo)
	lordaeron = { "Camelot160\\Main\\LoadScreen_Camelot_RuinsofLordaeron", 0.004, 0.996, 0.17, 0.828 }, -- (Forever's own)
}
-- Place name on texture, cut to a shape (width / height), never stretched: around focus down it and across across it
-- (0 to 1, the middle by default). mirror: left for right. Cost: only as it's called, on a change; the file loads with the first one shown.
function ns.PreviewScene(texture, name, shape, focus, across, mirror)
	local place = ns.PREVIEW_SCENES[name]
	local left, top = place[2], place[4]
	local wide, tall = place[3] - left, place[5] - top
	local own = wide / tall * 16 / 9
	if shape < own then
		local part = wide * shape / own
		left = left + math.max(0, math.min(wide - part, wide * (across or 0.5) - part / 2))
		wide = part
	else
		local part = tall * own / shape
		top = top + math.max(0, math.min(tall - part, tall * (focus or 0.5) - part / 2))
		tall = part
	end
	texture:SetTexture("Interface\\Glues\\LoadingScreens\\" .. place[1])
	local right = left + wide
	if mirror then left, right = right, left end
	texture:SetTexCoord(left, right, top, top + tall)
end

local function Text(parent, font, words, point, x)
	local text = parent:CreateFontString(nil, "OVERLAY", font)
	text:SetPoint(point, parent, point, x or 0, 0)
	text:SetWordWrap(false)
	text:SetText(words or "")
	text.searchSkip = true
	return text
end
-- A name in the room it has: too long, as in some languages, in smaller letters, then cut with "...".
local function Fit(text, room)
	if text:GetStringWidth() <= room then return end
	text:SetFontObject("GameFontHighlightSmall")
	if text:GetStringWidth() > room then text:SetWidth(room) end
end
local function Hair(row, x)
	local line = row:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 1, 1, 0.07)
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", x, 0)
	line:SetPoint("TOPRIGHT", -10, 0)
	if line.SetSnapToPixelGrid then line:SetSnapToPixelGrid(false) end
	if line.SetTexelSnappingBias then line:SetTexelSnappingBias(0) end
	return line
end

-- A picture's frame, for a page (P.Picture below, how: as there) and for a demo over the world (Visions/VisionDemos.lua).
function ns.PictureFrame(parent, how)
	local picture = CreateFrame("Frame", nil, parent)
	picture:SetSize(WIDTH, how.height)
	ns.CardBox(picture, { 0.047, 0.05, 0.06 }, { 1, 1, 1, 0.07 }, 14)
	if picture.SetClipsChildren then picture:SetClipsChildren(true) end
	local fx = CreateFrame("Frame", nil, picture)
	fx:SetAllPoints()
	picture.fx, picture.width, picture.height = fx, WIDTH, how.height
	if how.scene then
		local scene = fx:CreateTexture(nil, "BACKGROUND", nil, -8)
		scene:SetAllPoints()
		ns.PreviewScene(scene, how.scene, WIDTH / how.height)
		picture.scene = scene
	end
	how.made(picture)
	function picture.Round(frame)
		if not frame.CreateMaskTexture then return end
		local shape = frame:CreateMaskTexture()
		shape:SetAllPoints(frame)
		shape:SetTexture(ns.TEXTURES .. "PortalCard", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		local function Cut(each)
			for _, region in ipairs({ each:GetRegions() }) do
				if region:GetObjectType() == "Texture" then region:AddMaskTexture(shape) end
			end
			for _, child in ipairs({ each:GetChildren() }) do Cut(child) end
		end
		Cut(frame)
	end
	picture.Round(how.rounds and how.rounds(picture) or fx)
	return picture
end

function ns.CardPage(kit, canvas, content, spec)
	local LC = ns.CardColors()
	local P = { controls = {}, cards = {} }
	local AT = spec.at or AT -- luacheck: ignore 431 (spec.at: a page with longer names)
	local layingOut, tall = false, nil
	local function DB() return ns.GetDB() end
	local LEFT = spec.tab and 0 or 16
	function P.On()
		if spec.on then return spec.on() end
		return ns.PageSetting(spec.key) and true or false
	end
	function P.Touched()
		if spec.changed then spec.changed() end
		P.Layout()
	end
	local function Keep(control, key)
		if key then P.controls[key] = control end
		return control
	end

	-- A line's parts ------------------------------------------------------------------
	-- how: { key, get, set, tip, label }. (get and set: a switch that's more than its one setting.)
	local function Switch(row, how)
		local sw = CreateFrame("Button", nil, row)
		ns.MakeSwitchLook(sw, 36, 18)
		sw:SetPoint("RIGHT", row, "RIGHT", -36, 0)
		sw:SetFrameLevel(row:GetFrameLevel() + 2)
		sw.settingKey, sw.searchLabel = how.key, how.label or row.label
		sw.searchEdges = row.edges
		function sw.On()
			if how.get then return how.get() and true or false end
			return DB()[how.key] and true or false
		end
		function sw:Refresh() ns.PaintSwitchLook(self, self.On()) end
		sw:SetScript("OnClick", function()
			if not P.On() then return end
			local value = not sw.On()
			if how.set then how.set(value) else DB()[how.key] = value end
			-- (Turned off here, its line closes; by its Show in, under it, it stays open.)
			if not value and row.list.open == row and not row.opensOff then row.list.open = nil end
			P.Touched()
			kit.Refresh()
		end)
		kit.AddControl(sw)
		if how.key then kit.RecordKey(content, how.key) end
		if how.tip then kit.Tooltip(sw, how.tip) end
		return Keep(sw, how.key)
	end
	-- how: { key, get, set, min, max, step, fmt, scale, tip, label, changed(value), own() }. own: the value a small
	-- mark stands at (the game's own). box: its value in a box, to type or to step with the mouse wheel (for fine steps, finer
	-- than a drag of the slider can hit).
	local function Slider(row, how)
		local field = how.key
		if how.get then field = { key = how.key, get = how.get, set = how.set } end
		local box
		local slider = kit.Slider(content, field, "", how.min, how.max, how.step, how.fmt or "%d%%", how.scale,
			function(value)
				if how.changed then how.changed(value) end
				if box then box:Refresh() end
				P.Touched()
			end)
		slider.valueOnly, slider.valueColor = true, "|cffe6e6e8"
		slider.searchLabel = how.label or row.label
		slider.editLabel = row.label -- (what its line says: Undo's name for it)
		slider.searchAlways = true -- (hidden while its line is off: found all the same)
		slider.searchEdges = row.edges
		if how.get and how.key then
			slider.settingKey = how.key
			kit.RecordKey(content, how.key)
		end
		slider:SetParent(row)
		slider:SetWidth(SLIDER_W)
		slider:ClearAllPoints()
		slider:SetPoint("LEFT", row, "LEFT", AT, 0)
		slider:SetFrameLevel(row:GetFrameLevel() + 2)
		slider.title:ClearAllPoints()
		slider.title:SetPoint("LEFT", slider, "RIGHT", 12, 0)
		if how.box then
			slider.title:Hide()
			local line = kit.BoxLine(content)
			line:SetParent(slider)
			line:ClearAllPoints()
			line:SetPoint("LEFT", slider, "RIGHT", 12, 0)
			line:SetFrameLevel(slider:GetFrameLevel() + 1)
			box = line:Box("", { key = how.key, noSettingId = true, get = how.get or function() return DB()[how.key] end,
				set = how.set or function(value) DB()[how.key] = value end }, how.min, how.max, how.step, how.box, how.scale, nil,
				function()
					slider:Refresh()
					if how.changed then how.changed() end
					P.Touched()
				end, 44)
			box.searchSkip = true
			slider.box = box
		end
		if how.own then
			local mark = slider:CreateTexture(nil, "BACKGROUND", nil, 7)
			mark:SetSize(2, 12)
			mark:SetColorTexture(0.6, 0.6, 0.62, 1)
			slider.mark = mark
			local refresh = slider.Refresh
			function slider:Refresh()
				refresh(self)
				local thumb = self:GetThumbTexture()
				local half = (thumb and thumb:GetWidth() or 0) / 2
				local share = math.max(0, math.min(1, (how.own() - how.min) / (how.max - how.min)))
				mark:SetPoint("CENTER", self, "LEFT", half + share * (SLIDER_W - 2 * half), 0)
			end
		end
		if how.tip then kit.Tooltip(slider, how.tip) end
		return Keep(slider, how.key)
	end
	-- A few picks side by side in one rounded bar, the picked one raised. how: { key, get, set, choices = { { value,
	-- text (or fn), tip }... }, tip, label, changed(value) }.
	local function Picks(row, how, at)
		local bar = CreateFrame("Frame", nil, row)
		bar:SetHeight(24)
		bar:SetPoint("LEFT", row, "LEFT", at or AT, 0)
		bar:SetFrameLevel(how.level or row:GetFrameLevel() + 2) -- (before its buttons, which go over it)
		ns.CardBox(bar, WELL, WELL_EDGE, 7)
		local on = CreateFrame("Frame", nil, bar)
		on:SetFrameLevel(bar:GetFrameLevel() + 1)
		ns.CardBox(on, PICKED, NO_EDGE, 6)
		local function Now()
			if how.get then return how.get() end
			return DB()[how.key]
		end
		bar.buttons = {}
		local function Make(font, pad)
			local x = 2
			for i, choice in ipairs(how.choices) do
				local button = bar.buttons[i]
				if not button then
					button = CreateFrame("Button", nil, bar)
					button:SetFrameLevel(bar:GetFrameLevel() + 2)
					button:SetHeight(20)
					button.value = choice[1]
					button.says = type(choice[2]) == "function" and choice[2] or nil
					button.words = Text(button, font, button.says and button.says() or choice[2], "CENTER")
					button:SetScript("OnClick", function(self)
						if how.set then how.set(self.value) else DB()[how.key] = self.value end
						if how.changed then how.changed(self.value) end
						P.Touched()
						kit.Refresh()
					end)
					if choice[3] or how.tip then kit.Tooltip(button, choice[3] or how.tip) end
					button.searchSkip = true
					bar.buttons[i] = button
				end
				button:SetWidth(math.ceil(button.words:GetStringWidth()) + pad)
				button:ClearAllPoints()
				button:SetPoint("LEFT", bar, "LEFT", x, 0)
				x = x + button:GetWidth()
			end
			bar:SetWidth(x + 2)
		end
		Make("GameFontHighlightSmall", 22)
		local pad = bar:GetWidth() > (how.room or 340) and 10 or 22
		if pad == 10 then Make("GameFontHighlightSmall", pad) end
		function bar:Refresh()
			local now, found, moved = Now(), nil, false
			for _, button in ipairs(self.buttons) do
				local words = button.says and button.says()
				if words and words ~= button.words:GetText() then
					button.words:SetText(words)
					moved = true
				end
				local picked = button.value == now
				if picked then found = button end
				button.words:SetTextColor(picked and 1 or 0.74, picked and 1 or 0.74, picked and 1 or 0.76)
			end
			if moved then Make("GameFontHighlightSmall", pad) end
			self.picked = found and found.value or nil
			on:SetShown(found ~= nil)
			if found then
				on:ClearAllPoints()
				on:SetAllPoints(found)
			end
		end
		function bar:SetEnabled(enabled)
			for _, button in ipairs(self.buttons) do button:SetEnabled(enabled) end
			self:SetAlpha(enabled and 1 or 0.5) -- (greyed to the eye too: run qee0c's shot)
		end
		-- (Found by its line's name with no saved key of its own too: the distance unit, B287.)
		bar.searchLabel, bar.searchEdges = how.label or row.label, row.edges
		if how.key then
			bar.settingKey = how.key
			kit.RecordKey(content, how.key)
			Keep(bar, how.key)
		end
		kit.AddControl(bar)
		return bar
	end
	P.Picks = Picks -- (a picture's own: the Weather page's)
	P.Slider = Slider -- (a line's own part, UI/ShowKit.lua: placed again there)
	P.Switch, P.Text, P.Hair, P.Fit = Switch, Text, Hair, Fit -- (a part that draws its own rows: UI/SettingsPage.lua)
	-- A line's dropdown, for its button. list: a function giving { value, text } each. (None on a client with no dropdowns.)
	function P.Drop(key, list, tip)
		return function(row)
			local drop = kit.Dropdown(content, key, list, 230, P.Touched)
			if not drop then
				drop = CreateFrame("Frame", nil, row)
				drop.Wanted = function() return false end
				return drop
			end
			drop:SetParent(row)
			drop:ClearAllPoints()
			drop:SetPoint("LEFT", row, "LEFT", AT, 0)
			drop:SetFrameLevel(row:GetFrameLevel() + 2)
			drop.searchLabel = row.label
			if tip then kit.Tooltip(drop, tip) end
			drop.Wanted = function() return true end
			return Keep(drop, key)
		end
	end
	-- Round color buttons, each with its name if it has one. how: { { keys = { r, g, b }, name, tip, before() }... }.
	-- how.right: one dot that far from the line's right end, beside its slider; gone with its switch off.
	local function Colors(row, list)
		local x = AT
		row.dots = {}
		for _, how in ipairs(list) do
			local button = CreateFrame("Button", nil, row)
			button:SetSize(24, 24)
			if list.right then button:SetPoint("RIGHT", row, "RIGHT", -list.right, 0) else button:SetPoint("LEFT", row, "LEFT", x, 0) end
			row.dots[#row.dots + 1] = button
			button:SetFrameLevel(row:GetFrameLevel() + 2)
			local function Disc(size, layer)
				local disc = button:CreateTexture(nil, layer)
				disc:SetTexture(ns.HELP_DISC)
				disc:SetSize(size, size)
				disc:SetPoint("CENTER")
				if disc.SetSnapToPixelGrid then disc:SetSnapToPixelGrid(false) end
				if disc.SetTexelSnappingBias then disc:SetTexelSnappingBias(0) end
				return disc
			end
			Disc(22, "BACKGROUND"):SetVertexColor(0.5, 0.5, 0.52)
			local color = Disc(18, "ARTWORK")
			button.color = color
			local keys = how.keys
			local function Now()
				if how.get then return how.get() end
				return DB()[keys[1]], DB()[keys[2]], DB()[keys[3]]
			end
			function button:Refresh()
				local r, g, b = Now()
				color:SetVertexColor(r or 1, g or 1, b or 1)
			end
			button:SetScript("OnClick", function()
				local r, g, b = Now()
				if how.before then how.before() end
				kit.OpenColorPicker(r or 1, g or 1, b or 1, function(nr, ng, nb)
					local db = DB()
					db[keys[1]], db[keys[2]], db[keys[3]] = nr, ng, nb
					if how.after then how.after() end
					button:Refresh()
					P.Touched()
				end)
			end)
			button.settingKey, button.searchLabel = keys[1], how.name or row.label
			button.searchEdges = row.edges
			for _, key in ipairs(keys) do kit.RecordKey(content, key) end
			kit.AddControl(button)
			if how.tip then kit.Tooltip(button, how.tip) end
			Keep(button, keys[1])
			x = x + 28
			if how.name then
				local name = Text(row, "GameFontHighlightSmall", how.name, "LEFT", x)
				button:SetHitRectInsets(0, -math.min(90, name:GetStringWidth() + 6), 0, 0)
				x = x + math.ceil(name:GetStringWidth()) + 16
			end
		end
	end

	-- A list of lines: a card's, or what a line opens ---------------------------------------
	local List
	local Methods = {}
	-- o: { slider = {}, switch = {}, picks = {}, colors = {}, value = function() return text, gold end, opens = true,
	-- when = function() shown at all end, opensWhen = function() it has something to open now end, button = function(row) one of its own, with .Wanted() end, at = true: it starts where the others' controls do,
	-- dot = true: room for a dot before its name (row.dot); wide = true: its value may be as long as the room it has, in
	-- its own colors, its switch between it and the arrow; opensOff: it opens with its switch off too (UI/ShowKit.lua).
	-- room: its name's, where its control is placed again; go = function(row) end: a click on it leads elsewhere (a view of the page's); goWhen = function() it does now end }.
	-- A line that opens has .sub, the list under it.
	function Methods.Line(list, label, o)
		if ns.PageBuildStep then ns.PageBuildStep() end -- (a settings page made ahead: may stop here till the next frame)
		o = o or {}
		local row = CreateFrame((o.opens or o.go) and "Button" or "Frame", nil, list.host)
		row:SetSize(WIDTH - 8, ROW_H)
		row.list, row.label, row.when, row.opensWhen = list, label, o.when, o.opensWhen
		-- (Found by search or /cine find: the whole line glows; a line not shown now, the one it's under.)
		local lit = o.when and list.owner or row
		row.edges = { top = lit, bottom = lit, left = lit, right = lit }
		-- (Two deep, a line under a line under a line: a step further in.)
		-- (inner = true: the same, for a line that's there only with the switch over it on.)
		local deep = list.under and (o.inner or list.owner.list.under) and 16 or 0
		row.hair = Hair(row, list.under and SUB_X + deep or 10)
		local x = list.under and SUB_X + deep or NAME_X
		if o.dot then
			row.dot = row:CreateTexture(nil, "ARTWORK")
			row.dot:SetTexture(ns.HELP_DISC)
			row.dot:SetSize(8, 8)
			row.dot:SetPoint("LEFT", x, 0)
			x = x + 16
		end
		row.opensOff = o.opensOff
		row.text = Text(row, "GameFontHighlight", label, "LEFT", x)
		-- (Found by its control's name; with none, its own. Not shown now: found all the same.)
		if not (o.slider or o.switch or o.picks or o.colors) then row.text.searchSkip = nil end
		row.searchAlways = o.when and true or nil
		Fit(row.text, o.room or (o.slider or o.picks or o.colors or o.at) and AT - 10 - x or WIDTH - 110 - x)
		if o.opens or o.go then
			row.opened = row:CreateTexture(nil, "BACKGROUND")
			row.opened:SetAllPoints()
			row.opened:SetColorTexture(1, 0.82, 0, 0.07)
			row.opened:SetShown(false)
			row.over = row:CreateTexture(nil, "BACKGROUND")
			row.over:SetAllPoints()
			row.over:SetColorTexture(1, 1, 1, 0.04)
			row.over:Hide()
			row.chev = Text(row, "GameFontNormal", ">", "RIGHT", -14)
			row:SetScript("OnEnter", function(self) self.over:SetShown(self.chev:IsShown()) end)
			row:SetScript("OnLeave", function(self) self.over:Hide() end)
			row.goWhen = o.goWhen
			row:SetScript("OnClick", function(self)
				if not self.chev:IsShown() then return end
				if o.go then return o.go(self) end
				P.Open(self, list.open ~= self)
			end)
			if o.opens then row.sub = List(CreateFrame("Frame", nil, list.host), row) end
		end
		if o.value then
			row.value = Text(row, "GameFontHighlightSmall", "", "RIGHT", (o.opens or o.go or o.switch) and -36 or -14)
			row.Value = o.value
			if o.wide then
				row.wide = true
				row.value:ClearAllPoints()
				row.value:SetPoint("RIGHT", row, "RIGHT", o.switch and -82 or -36, 0)
				row.value:SetPoint("LEFT", row.text, "RIGHT", 12, 0)
				row.value:SetJustifyH("RIGHT")
			end
		end
		if o.switch then row.switch = Switch(row, o.switch) end
		if o.slider then row.slider = Slider(row, o.slider) end
		if o.picks then row.picks = Picks(row, o.picks) end
		if o.colors then Colors(row, o.colors) end
		if o.button then row.button = o.button(row) end
		list.lines[#list.lines + 1] = row
		return row
	end
	-- Where and when it shows: ns.ShowTable's rows (key, label, alwaysKey, alwaysOn, setAlways, alwaysTip, apply).
	function Methods.ShowIn(list, rows, name)
		rows.opts = rows.opts or { quiet = true, cam = true, anyFight = true }
		rows.underHeader = true
		rows.labelWidth = 146 -- (its columns and its button end inside the card)
		local host = CreateFrame("Frame", nil, list.host)
		host:SetSize(WIDTH - 8, ns.GRID_KIT.headingHeight + #rows * 24 + 20)
		host.recordAs = content -- (its settings the page's: Reset page, the profiles' lists)
		host.list = list
		host.hair = Hair(host, list.under and SUB_X or 10)
		local top = CreateFrame("Frame", nil, host)
		top:SetSize(1, 1)
		top:SetPoint("TOPLEFT", 10, -2)
		ns.ShowTable(host, top, rows, name)
		list.lines[#list.lines + 1] = host
		return host
	end
	-- A part that lays itself out: frame.fit(frame) gives its height.
	function Methods.Part(list, frame)
		frame.list = list
		frame:SetWidth(WIDTH - 8)
		list.lines[#list.lines + 1] = frame
		return frame
	end
	function List(host, owner)
		local list = { host = host, lines = {}, under = owner ~= nil, owner = owner }
		for name, fn in pairs(Methods) do list[name] = fn end
		host:SetSize(WIDTH, ROW_H)
		if owner then
			host:Hide()
			host.searchAlways = true
			host.openSection = function() P.Open(owner, true) end
		end
		return list
	end
	local function LayList(list, y)
		local first = not list.under
		for _, row in ipairs(list.lines) do
			local shown = not row.when or (row.when() and true or false)
			row:SetShown(shown)
			if shown then
				if row.fit then row:SetHeight(row.fit(row)) end
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", list.host, "TOPLEFT", 4, -y)
				if row.hair then row.hair:SetShown(not first) end
				first = false
				y = y + row:GetHeight()
				-- (Off: only its name and its switch.)
				local on = not row.switch or row.switch.On()
				if row.slider then row.slider:SetShown(on) end
				if row.switch and row.dots then for _, dot in ipairs(row.dots) do dot:SetShown(on) end end
				if row.button then row.button:SetShown(row.button.Wanted()) end
				if row.value then
					local words, gold = row.Value()
					row.value:SetText((on or row.opensOff) and words or "")
					local c = gold and GOLD or GRAY
					row.value:SetTextColor(c[1], c[2], c[3])
				end
				if row.goWhen then row.chev:SetShown(row.goWhen() and true or false) end
				if row.sub then
					local can = not row.opensWhen or (row.opensWhen() and true or false)
					if not can and list.open == row then list.open = nil end
					local open = list.open == row
					row.chev:SetShown(can and (on or row.opensOff) or open)
					row.chev:SetText(open and "v" or ">")
					row.opened:SetShown(open)
					local host = row.sub.host
					host:SetShown(open)
					if open then
						host:ClearAllPoints()
						host:SetPoint("TOPLEFT", list.host, "TOPLEFT", 0, -y)
						host:SetHeight(LayList(row.sub, 0) + 6)
						y = y + host:GetHeight()
					end
				end
			elseif row.sub then
				row.sub.host:Hide()
			end
		end
		return y
	end

	-- Parts more than one page draws (Emote Vision's and Card Vision's) ------------------------
	local function Words(parent, font, point, x, text)
		local words = parent:CreateFontString(nil, "OVERLAY", font)
		words:SetPoint(point, parent, point, x or 0, 0)
		words:SetWordWrap(false)
		words:SetText(text or "")
		words.searchSkip = true
		return words
	end
	local function Lit(frame)
		local over = frame:CreateTexture(nil, "HIGHLIGHT")
		over:SetPoint("TOPLEFT", 2, -2)
		over:SetPoint("BOTTOMRIGHT", -2, 2)
		over:SetColorTexture(1, 1, 1, 0.05)
	end
	-- An eye that comes up on the row (or chip) pointed at, one for all of them. Its host watched while it's up: the
	-- mouse on a switch of the row's is still on the row.
	function P.HoverEye(key, size, tip, onClick, onGone)
		local eye = ns.MakeDemoEye(content, key, { size = size })
		local host
		local watch = CreateFrame("Frame", nil, content)
		watch:Hide()
		local function Gone()
			local was = host
			host = nil
			watch:Hide()
			eye:Hide()
			if was and onGone then onGone(was) end
		end
		ns.SetOnUpdate(watch, function()
			if not (host and host:IsVisible() and host:IsMouseOver()) then Gone() end
		end)
		eye:SetScript("OnClick", function() if host then onClick(host) end end)
		kit.Tooltip(eye, tip)
		eye:HookScript("OnEnter", function() eye:LookRound() end)
		eye:Hide()
		watch:SetScript("OnHide", function() if host then Gone() end end)
		-- (withEye: false for one with nothing to play.)
		function eye.On(frame, point, x, withEye)
			if host == frame then return end
			if host then Gone() end
			host = frame
			eye:SetParent(frame)
			eye:SetFrameLevel(frame:GetFrameLevel() + 5)
			eye:ClearAllPoints()
			eye:SetPoint(point, frame, point, x, 0)
			eye:SetShown(withEye ~= false)
			watch:Show()
		end
		return eye
	end
	-- An edit box in the page's rounded box, like Show in's: its own square art (ns.SkinEditBox's) unseen, whatever the
	-- skin. (Seen through, never moved to another frame: an edit box's regions given another parent crashed the game at
	-- the next /reload, 2026-12-25.)
	function P.Rounded(box)
		local art = {}
		for _, name in ipairs({ "Left", "Middle", "Right", "skinEdge", "skinWell" }) do art[#art + 1] = box[name] end
		ns.OnMenuSkin(box, function() for _, piece in ipairs(art) do piece:SetAlpha(0) end end)
		local back = CreateFrame("Frame", nil, box)
		back:SetPoint("TOPLEFT", -8, 1)
		back:SetPoint("BOTTOMRIGHT", 2, -1)
		back:SetFrameLevel(math.max(0, box:GetFrameLevel() - 1))
		ns.CardBox(back, LC.GROUND, LC.EDGE, 7)
	end
	-- A Show in row as one box with its rule in words, a click opens the rule editor. Key, Always: the row's key and its
	-- Always setting's, asked each time (one box for all of a page's cards).
	local LISTS = { "combatShow", "calmShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "bgShow", "worldShow",
		"cityShow", "groupShow", "instanceShow", "frameRules" }
	function P.RowKeys(key, always)
		kit.RecordKey(content, always)
		for _, list in ipairs(LISTS) do
			kit.RecordKey(content, list)
			kit.RecordRow(content, list, key)
		end
	end
	local quiet -- (holds the rows whose ways in and out of the ticks the boxes use)
	function P.RuleBox(Key, Always, name, opts, note)
		return function(line)
			if not quiet then
				quiet = CreateFrame("Frame", nil, content)
				quiet:Hide()
			end
			local function SetAlways(value) DB()[Always()] = value end
			local function AlwaysOn() return DB()[Always()] and true or false end
			local parts = ns.ListRowParts(Key, ns.FRAME_COLUMNS, nil, SetAlways, opts)
			local row = ns.GridRow(setmetatable({ controls = {} }, { __index = ns.GRID_KIT }), quiet, 0, { edit = true }, {
				always = { isOn = AlwaysOn, set = SetAlways }, menus = parts.menus, changed = P.Touched,
				rule = { key = Key, label = name, grid = parts.grid, words = parts.words, apply = parts.apply } })
			row.searchSkip, row.RowId = true, nil
			local box = CreateFrame("Button", nil, line)
			box:SetSize((WIDTH - 8) - AT - 12, 24)
			box:SetPoint("LEFT", line, "LEFT", AT, 0)
			box:SetFrameLevel(line:GetFrameLevel() + 2)
			ns.CardBox(box, LC.GROUND, LC.EDGE, 7)
			Lit(box)
			box.words = Words(box, "GameFontHighlightSmall", "LEFT", 10)
			box.words:SetWidth((WIDTH - 8) - AT - 34)
			box.words:SetJustifyH("LEFT")
			box.RowId, box.searchLabel, box.searchEdges = Key, L["Show in"], line.edges
			local function Rule()
				local rule = DB().frameRules and DB().frameRules[Key()]
				if type(rule) == "string" and rule:find("%S") then return rule end
				if AlwaysOn() then return "always" end -- (not "always or nocombat": the ticks under Always add nothing)
				return ns.GridRule(AlwaysOn(), parts.words(), ns.RuleFightAlone(Key()))
			end
			function box:Refresh()
				local rule = Rule()
				self.words:SetText(ns.ColoredRule(rule))
				self.broken = not ns.CompileRule(rule)
				ns.CardBox(self, LC.GROUND, self.broken and { 0.9, 0.35, 0.35, 0.9 } or LC.EDGE, 7)
			end
			box:SetScript("OnClick", function() if P.On() then ns.OpenRuleEditor(row.RuleTarget()) end end)
			box:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(L["Show in"], 1, 0.82, 0)
				GameTooltip:AddLine(ns.ColoredRule(Rule()), 1, 1, 1, true)
				if note then GameTooltip:AddLine(note, 0.8, 0.8, 0.8, true) end
				GameTooltip:Show()
			end)
			box:SetScript("OnLeave", GameTooltip_Hide)
			box.Wanted = function() return true end
			box.Rule = Rule
			P.controls.showIn = P.controls.showIn or box -- (the tests': home's)
			kit.AddControl(box)
			return box
		end
	end
	P.Words, P.Lit = Words, Lit

	-- The page ------------------------------------------------------------------------
	-- how (nil: a plain card): { when = fn, the card there at all, gap = px over it, bare = true, no box round it }.
	function P.Card(how)
		local frame = CreateFrame("Frame", nil, content)
		frame:SetSize(WIDTH, ROW_H)
		if not (how and how.bare) then ns.CardBox(frame, LC.RAISED, LC.EDGE, 10) end
		local card = List(frame)
		card.frame = frame
		card.when, card.gap = how and how.when, how and how.gap or 0
		P.cards[#P.cards + 1] = card
		return card
	end
	-- A card just opened by a click, below the window's edge: the page down just far enough to show it, its button
	-- still in view (a long page's + More seemed to do nothing: Auto Cams, 2026-12-25). Once a click.
	function P.Reveal(card, button)
		C_Timer.After(0, function() -- (the scroll's range is new the frame after)
			local scroll = canvas.scroll
			if not (scroll and card.frame:IsVisible()) then return end
			local top, bottom = scroll:GetTop(), scroll:GetBottom()
			local first, last = button:GetTop(), card.frame:GetBottom()
			if not (top and bottom and first and last) then return end
			local down = math.min(bottom + 10 - last, top - 4 - first)
			if down <= 0 then return end
			scroll:SetVerticalScroll(math.min(ns.ScrollRange(scroll) or 0, scroll:GetVerticalScroll() + down))
		end)
	end
	function P.More(how)
		local button, card = CreateFrame("Button", nil, content), nil
		button:SetSize(160, 24)
		button.words = Text(button, "GameFontNormal", "", "LEFT", 2)
		local glow = button:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAllPoints()
		glow:SetColorTexture(1, 1, 1, 0.05)
		button:SetScript("OnClick", function()
			P.moreOpen = not P.moreOpen
			P.Layout()
			kit.Refresh()
			if P.moreOpen then P.Reveal(card, button) end
		end)
		card = P.Card(how)
		card.more = button
		card.frame.searchAlways = true
		card.frame.openSection = function()
			P.moreOpen = true
			P.Layout()
		end
		P.moreCard, P.moreButton = card, button
		return card
	end
	function P.Open(row, open)
		row.list.open = open and row or nil
		if open and P.moreCard == row.list then P.moreOpen = true end
		if open and spec.opened then spec.opened(row) end
		P.Layout()
		kit.Refresh()
	end
	function P.Layout()
		if layingOut or not DB() then return end
		layingOut = true
		local on, y = P.On(), P.pictureFrame and 4 or 10
		if spec.tab then y = P.pictureFrame and P.pictureFrame.height + 12 or 0 end
		for _, card in ipairs(P.cards) do
			local here = not card.when or (card.when() and true or false)
			if card.more then card.more:SetShown(here) end
			if here then y = y + card.gap end
			if here and card.more then
				card.more:ClearAllPoints()
				card.more:SetPoint("TOPLEFT", content, "TOPLEFT", LEFT, -(y + 8))
				card.more.words:SetText((P.moreOpen and "- " or "+ ") .. L["More"])
				y = y + 8 + 24 + 4
			end
			local shown = here and (not card.more or P.moreOpen and true or false)
			card.frame:SetShown(shown)
			if shown then
				card.frame:ClearAllPoints()
				card.frame:SetPoint("TOPLEFT", content, "TOPLEFT", LEFT, -y)
				card.frame:SetHeight(LayList(card, 4) + 4)
				card.frame:SetAlpha(on and 1 or 0.45)
				y = y + card.frame:GetHeight()
			end
		end
		if spec.paint then spec.paint(on) end
		if P.pictureFrame then P.pictureFrame.Paint() end
		layingOut = false
		-- (The page's height worked out again only when it changed: a dragged slider changes none.)
		if tall ~= y then
			tall = y
			kit.FitContentHeight(spec.tab or content)
		end
	end

	-- The picture: how: { height, scene (a PREVIEW_SCENES place), key (its eye's demo), name, tip, seconds,
	-- draw(picture, t) }. draw: t is nil for the still picture, else the seconds its eye has played; it may give true
	-- to end it. Its parts go on picture.fx (over the scene, picture.scene) before how.made's end: cut to the card's
	-- rounded corners then.
	function P.Picture(how)
		local picture = ns.PictureFrame(spec.tab and content or canvas, how)
		local fx = picture.fx

		local playedAt
		local player = CreateFrame("Frame", nil, picture) -- (its loop: only while the eye plays)
		player:Hide()
		local function StopPlaying()
			if not playedAt then return end
			playedAt = nil
			player:Hide()
			how.draw(picture, nil)
		end
		ns.SetOnUpdate(player, function()
			if not playedAt then return StopPlaying() end
			local t = GetTime() - playedAt
			if t >= how.seconds() or how.draw(picture, t) then StopPlaying() end
		end, function() -- (failing: turned off, the picture left still)
			playedAt = nil
			player:Hide()
		end)
		function picture.Paint()
			if not playedAt and picture:IsVisible() then how.draw(picture, nil) end
		end
		function picture.Playing() return playedAt ~= nil end
		-- (Played without its eye: a tab opened, a slider let go. picture.Stop: the still picture again.)
		function picture.Play()
			if not picture:IsVisible() then return end
			playedAt = GetTime()
			player:Show()
		end
		picture.Stop = StopPlaying
		ns.DemoNames[how.key] = { how.name, how.tip }
		ns.ShowMeAdd(how.key, { seconds = function() return how.seconds() + 0.2 end,
			start = function()
				playedAt = GetTime()
				player:Show()
			end,
			running = function() return playedAt ~= nil end, stop = StopPlaying })
		local eye = ns.MakeDemoEye and ns.MakeDemoEye(picture, how.key, { size = 22 })
		if eye then
			eye:SetTip(how.name, how.tip)
			eye:SetPoint("TOPRIGHT", picture, "TOPRIGHT", -14, -12)
			eye:SetFrameLevel(fx:GetFrameLevel() + 30)
			ns.ShowMeListen(function() eye:Update() end)
			picture.eye = eye
		end
		content:HookScript("OnHide", function()
			if playedAt then
				if ns.ShowMeRunning(how.key) then ns.StopShowMe() end
				StopPlaying()
			end
		end)
		if spec.tab then picture:SetPoint("TOPLEFT", content, "TOPLEFT") else canvas.PinTop(picture, how.height, 16) end
		P.pictureFrame = picture
		return picture
	end

	-- All of it made: laid out, and again with every Refresh of the page (a setting changed anywhere).
	function P.Done(name)
		local painter = CreateFrame("Frame", nil, content)
		painter.Refresh = P.Layout
		kit.AddControl(painter)
		-- (The tests' reads and clicks.)
		ns.cardPages = ns.cardPages or {}
		ns.cardPages[name] = P
		P.Layout()
		if not spec.tab then canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content)) end
	end
	return P
end

-- An effect's switch as a player means it: on = its setting is on and it's set to show something. Turning it off
-- keeps its strength; on at nothing starts it at start, and a Show in that's off everywhere at Always. (Before,
-- three places had to agree for an effect to show.) fx: its row's name (effect:<fx>); switchKey, strengthKey.
function ns.EffectSwitch(fx, switchKey, strengthKey, start, tip)
	return { key = switchKey, tip = tip,
		get = function()
			local db = ns.GetDB()
			return db[switchKey] and (tonumber(db[strengthKey]) or 0) > 0
		end,
		set = function(on)
			local db = ns.GetDB()
			db[switchKey] = on
			if not on then return end
			if (tonumber(db[strengthKey]) or 0) <= 0 then db[strengthKey] = start end
			if fx and not ns.RowOnAnywhere("effect:" .. fx, db[fx .. "Always"]) then db[fx .. "Always"] = true end
		end }
end
-- An effect's Show in row, for ShowIn above: ticked nowhere, it's off. label: the effect's name (the search's, its
-- popups'); shownAs: what the page says in its place.
function ns.EffectShowRow(fx, label, tip, changed, shownAs)
	local key, always = "effect:" .. fx, fx .. "Always"
	return { key = key, label = label, shownAs = shownAs, alwaysKey = always,
		alwaysOn = function() return ns.GetDB()[always] end,
		setAlways = function(value) ns.GetDB()[always] = value end,
		alwaysTip = tip,
		apply = function()
			local switch = ns.EFFECT_SWITCHES and ns.EFFECT_SWITCHES[fx]
			if switch then ns.GetDB()[switch] = ns.RowOnAnywhere(key, ns.GetDB()[always]) end
			changed()
		end }
end

-- A long list to pick one from, with a search on top (the mock, 2027-01-02): what you type narrows it, Up and Down
-- move the light, Enter or a click picks, Escape or a click off it closes. The pick now is gold with a check.
--   ns.OpenPickList(owner, entries, current, onPick)   owner: the button it opens under (again on it: closes)
--   entries: { { label =, where = <dim words on the right, searched too>, value = }, ... }; the first stays apart from
--   the rest by a line. current: the value picked now (nil: an entry with none).
-- Not with the gamepad UI on: ns.ContextMenu's menu of ours is made for a controller.
-- Cost: one window, made at the first open, with 13 rows used again; nothing while closed (its event and loop only run
-- while it shows). An open folds each entry's words once; a letter typed looks through those (about 90), no new tables.
do
	local ROWS, PICK_H, GAP, PICK_W, TOP = 13, 24, 9, 300, 42
	local win, owner, pickFn
	local all, shown, words = {}, {}, {}
	local query, offset, lit = "", 0, 1
	local stillX, stillY -- (the mouse where it was at the last draw: a row coming up under it isn't pointed at)

	-- Small letters, also Russian's and the accented Latin ones (string.lower leaves those).
	local function Small(text)
		return (text:gsub("[A-Z]", string.lower):gsub("\208([\144-\175])", function(c)
			local b = c:byte()
			return b < 160 and "\208" .. string.char(b + 32) or "\209" .. string.char(b - 32)
		end):gsub("\208\129", "\209\145"):gsub("\195([\128-\158])", function(c) return "\195" .. string.char(c:byte() + 32) end))
	end
	-- (why: kept for the tests, so a list gone says what closed it.)
	local function Close(why)
		if not (win and win:IsShown()) then return end
		win.closedBy = why
		win:Hide()
	end
	local function ByRank(a, b) return a.rank < b.rank end
	local function MaxOffset() return math.max(0, #shown - ROWS) end

	local function Paint()
		stillX, stillY = GetCursorPosition()
		offset = math.max(0, math.min(offset, MaxOffset()))
		local apart = query == "" and offset == 0
		win.line:SetShown(apart and #shown > 1)
		win.none:SetShown(#shown == 0)
		win.hot:Hide()
		for i, row in ipairs(win.rows) do
			local entry = shown[i + offset]
			row.entry = entry
			if entry then
				local picked = entry.value == win.current
				row.words:SetText(entry.label)
				row.words:SetTextColor(1, picked and 0.82 or 1, picked and 0 or 1)
				row.where:SetText(entry.where or "")
				row.check:SetShown(picked)
				row:SetPoint("TOPLEFT", win, "TOPLEFT", 8, -(TOP + (i - 1) * PICK_H + (apart and i > 1 and GAP or 0)))
				if i + offset == lit then
					win.hot:ClearAllPoints()
					win.hot:SetAllPoints(row)
					win.hot:Show()
				end
			end
			row:SetShown(entry ~= nil)
		end
		win.bar:SetShown(MaxOffset() > 0)
		win.bar.quiet = true
		win.bar:SetMinMaxValues(0, MaxOffset())
		win.bar:SetValue(offset)
		win.bar.quiet = nil
	end
	local function Light(index)
		lit = math.max(1, math.min(index, #shown))
		if lit <= offset then offset = lit - 1 elseif lit > offset + ROWS then offset = lit - ROWS end
		Paint()
	end
	-- Each word typed must be in the name or its dim words. First the names that start with it all, then those with a
	-- word that does, then the rest, each in the list's own order.
	local function Typed() return Small((win.box:GetText() or ""):match("^%s*(.-)%s*$")) end
	local function Filter()
		query = Typed()
		win.clear:SetShown(query ~= "")
		win.hint:SetShown((win.box:GetText() or "") == "")
		wipe(shown)
		wipe(words)
		for word in query:gmatch("%S+") do words[#words + 1] = word end
		for i, entry in ipairs(all) do
			local fits = true
			for _, word in ipairs(words) do fits = fits and entry.find:find(word, 1, true) ~= nil end
			if fits then
				local at = query ~= "" and entry.small:find(query, 1, true)
				entry.rank = i + (query == "" and 0 or at == 1 and 0 or entry.small:find(" " .. query, 1, true) and 1000 or at and 2000 or 3000)
				shown[#shown + 1] = entry
			end
		end
		if query ~= "" then table.sort(shown, ByRank) end
		offset, lit = 0, 1
		Paint()
	end
	local function Pick(entry)
		if not entry then return end
		local fn = pickFn
		Close("pick")
		fn(entry.value)
	end

	local function MakeRow()
		local row = CreateFrame("Button", nil, win)
		row:SetSize(PICK_W - 24, PICK_H)
		row:SetFrameLevel(win:GetFrameLevel() + 3)
		row.check = row:CreateTexture(nil, "OVERLAY")
		row.check:SetSize(16, 16)
		row.check:SetPoint("RIGHT", -4, 0)
		row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
		row.where = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.where:SetPoint("RIGHT", -24, 0)
		row.where:SetTextColor(0.55, 0.55, 0.57)
		row.words = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		row.words:SetPoint("LEFT", 8, 0)
		row.words:SetPoint("RIGHT", row.where, "LEFT", -6, 0)
		row.words:SetJustifyH("LEFT")
		row.words:SetWordWrap(false)
		row:SetScript("OnClick", function(self) Pick(self.entry) end)
		row:SetScript("OnEnter", function(self)
			local x, y = GetCursorPosition()
			if x == stillX and y == stillY then return end
			for i, each in ipairs(win.rows) do
				if each == self and each.entry and lit ~= i + offset then
					lit = i + offset
					Paint()
				end
			end
		end)
		return row
	end
	local function Make()
		local C = ns.CardColors()
		win = CreateFrame("Frame", "CinematicPickList", UIParent)
		win:Hide()
		win:SetFrameStrata("FULLSCREEN_DIALOG")
		win:SetSize(PICK_W, TOP + ROWS * PICK_H + GAP + 8)
		win:SetClampedToScreen(true)
		win:EnableMouse(true)
		win:EnableMouseWheel(true)
		ns.CardBox(win, C.GROUND, C.EDGE, 8)

		local field = CreateFrame("Frame", nil, win)
		field:SetPoint("TOPLEFT", 8, -8)
		field:SetPoint("TOPRIGHT", -8, -8)
		field:SetHeight(28)
		ns.CardBox(field, C.RAISED, C.PICK_EDGE, 8)
		local icon = field:CreateTexture(nil, "OVERLAY")
		icon:SetSize(14, 14)
		icon:SetPoint("LEFT", 8, -1)
		icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
		icon:SetVertexColor(0.6, 0.6, 0.62)
		local box = CreateFrame("EditBox", nil, field)
		box:SetPoint("TOPLEFT", 28, 0)
		box:SetPoint("BOTTOMRIGHT", -28, 0)
		box:SetFontObject("GameFontHighlight")
		box:SetAutoFocus(false)
		box:SetMaxLetters(60)
		if box.SetAltArrowKeyMode then box:SetAltArrowKeyMode(false) end -- (Up and Down come to it)
		win.box = box
		win.hint = field:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		win.hint:SetPoint("LEFT", box, "LEFT", 1, 0)
		win.hint:SetTextColor(C.DIM[1], C.DIM[2], C.DIM[3])
		win.hint:SetText(L["Search"])
		local clear = CreateFrame("Button", nil, field)
		clear:SetSize(24, 24)
		clear:SetPoint("RIGHT", -2, 0)
		clear.art = clear:CreateTexture(nil, "OVERLAY")
		clear.art:SetSize(16, 16)
		clear.art:SetPoint("CENTER")
		clear.art:SetTexture("Interface\\FriendsFrame\\ClearBroadcastIcon")
		clear.art:SetAlpha(0.6)
		clear:SetScript("OnEnter", function(self) self.art:SetAlpha(1) end)
		clear:SetScript("OnLeave", function(self) self.art:SetAlpha(0.6) end)
		clear:SetScript("OnClick", function()
			box:SetText("")
			box:SetFocus()
		end)
		win.clear = clear
		-- (The same words: no new look. The game says an open's emptied search a frame late, and the light would go from
		-- the pick back to the top: run q9a24.)
		box:SetScript("OnTextChanged", function()
			if not win:IsShown() then return end
			win.hint:SetShown((box:GetText() or "") == "")
			if Typed() ~= query then Filter() end
		end)
		box:SetScript("OnArrowPressed", function(_, key)
			if key == "UP" then Light(lit - 1) elseif key == "DOWN" then Light(lit + 1) end
		end)
		box:SetScript("OnEnterPressed", function()
			-- (OnTextChanged comes a frame after the letter: the list may still be the one before it.)
			if Typed() ~= query then Filter() end
			Pick(shown[lit])
		end)
		box:SetScript("OnEscapePressed", function() Close("escape") end)

		-- (The light: one box moved about, a rounded one is 18 textures.)
		win.hot = CreateFrame("Frame", nil, win)
		win.hot:SetFrameLevel(win:GetFrameLevel() + 1)
		ns.CardBox(win.hot, C.PICK, { 0, 0, 0, 0 }, 6)
		win.line = win:CreateTexture(nil, "ARTWORK")
		win.line:SetColorTexture(1, 1, 1, 0.1)
		win.line:SetHeight(1)
		win.line:SetPoint("TOPLEFT", 16, -(TOP + PICK_H + 4))
		win.line:SetPoint("TOPRIGHT", -24, -(TOP + PICK_H + 4))
		win.none = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		win.none:SetPoint("TOP", 0, -(TOP + 20))
		win.none:SetTextColor(C.DIM[1], C.DIM[2], C.DIM[3])
		win.none:SetText(L["Nothing found"])
		win.rows = {}
		for i = 1, ROWS do win.rows[i] = MakeRow() end

		local bar = CreateFrame("Slider", nil, win)
		bar:SetOrientation("VERTICAL")
		bar:SetPoint("TOPRIGHT", -5, -TOP)
		bar:SetPoint("BOTTOMRIGHT", -5, 8)
		bar:SetWidth(8)
		bar:SetValueStep(1)
		local thumb = bar:CreateTexture(nil, "ARTWORK")
		thumb:SetColorTexture(0.3, 0.3, 0.32, 1)
		thumb:SetSize(4, 48)
		bar:SetThumbTexture(thumb)
		bar:SetScript("OnValueChanged", function(self, value)
			if self.quiet then return end
			offset = math.floor(value + 0.5)
			Paint()
		end)
		win.bar = bar
		win:SetScript("OnMouseWheel", function(_, delta)
			offset = offset - delta * 3
			Paint()
		end)
		-- (A click off it closes it; on its button, the button's own click does. A fight closes it too: the search
		-- would keep the keys.)
		win:SetScript("OnEvent", function(self, event)
			if event == "GLOBAL_MOUSE_DOWN" and (self:IsMouseOver() or owner and owner:IsMouseOver()) then return end
			Close(event)
		end)
		win:SetScript("OnShow", function(self)
			self:RegisterEvent("GLOBAL_MOUSE_DOWN")
			self:RegisterEvent("PLAYER_REGEN_DISABLED")
		end)
		win:SetScript("OnHide", function(self)
			self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
			self:UnregisterEvent("PLAYER_REGEN_DISABLED")
			box:ClearFocus()
			owner, pickFn = nil, nil
		end)
		ns.SetOnUpdate(win, function() if owner and not owner:IsVisible() then Close("its button is gone") end end)
	end

	function ns.OpenPickList(from, entries, current, onPick)
		if win and win:IsShown() then
			local same = owner == from
			Close("its button")
			if same then return end
		end
		if not win then Make() end
		owner, pickFn, all, win.current = from, onPick, entries, current
		for _, entry in ipairs(entries) do
			entry.small = Small(entry.label)
			entry.find = entry.where and entry.small .. " " .. Small(entry.where) or entry.small
		end
		-- (As big as the page it's opened from, and where its button is now: the page may be laid out again under it.)
		local scale = from:GetEffectiveScale() / UIParent:GetEffectiveScale()
		win:SetScale(scale)
		win:ClearAllPoints()
		local right, bottom, top = from:GetRight() or 0, from:GetBottom() or 0, from:GetTop() or 0
		local high = win:GetHeight() + 4
		if bottom < high and top + high <= UIParent:GetHeight() / scale then
			win:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", right, top + 4)
		else
			win:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right, bottom - 4)
		end
		win.box:SetText("")
		win:Show()
		win:Raise()
		Filter()
		for i, entry in ipairs(shown) do
			if entry.value == current then
				if i > ROWS then offset = i - math.ceil(ROWS / 2) end
				Light(i)
				break
			end
		end
		if not InCombatLockdown() then win.box:SetFocus() end -- (in a fight your keys stay yours: a click on it still types)
	end
	ns.ClosePickList = Close
	-- (The tests': the window while it's up, what it lists, which one is lit.)
	function ns.PickListShown()
		if win and win:IsShown() then return win, shown, lit, offset end
	end
end
