-- The Shoulder Cam's page (the mock Tools/shoulder-cam-one-page-mock.src.html): your screen on top, with you on it to
-- drag where you want to sit, then where, the frames that come with you, zoomed out and the cameras it stays on
-- through, and + More. The rows are UI/CardKit.lua's. (One page since 2026-12-25; four tabs in ShoulderCam.lua before.)
-- The picture goes by the camera's own sums: ns.ShoulderSpotAt and its cap, ns.ShoulderTilt.Drop.
-- Cost: nothing outside the open page. The picture is placed once a change; a loop runs only while it glides to its new
-- place (under a second, a swap's own time), while you're dragged, or while its eye plays: ~20 SetPoint calls a frame.
local _, ns = ...
local CreateFrame = ns.TimedFile("Camera/ShoulderPage.lua")
ns.Module("cameras", function()
if not ns.CardPage then return end
local L = ns.L
local W, H = ns.CARD_WIDTH, 268
local AT = 200 -- (where a line's control starts, as the kit's)
local NEAR = 8 -- (yards away in the picture; Zoomed out's own while that row is open)
local HOLD = ns.SHOULDER_SPOT_HOLD
local ALL = "shoulderCamFrames"

local function DB() return ns.GetDB() end
local function Clamp(v, least, most) return math.max(least, math.min(most, v)) end
local function Num(key) return tonumber(DB()[key]) or tonumber(ns.DEFAULTS[key]) or 0 end
local function Sec(value) return L["%.1f sec"]:format(value) end
local function Yards(value) return L["%d yards"]:format(value) end

-- { setting, its name, its short name, more of its tip } (Made with the page: in your language by then.)
local function Cameras() return {
	{ "Vista", L["Vista camera"], L["Vista"] },
	{ "Fish", L["Fish camera"], L["Fish"] },
	{ "Cozy", L["Cozy camera"], L["Cozy"] },
	{ "AFK", L["AFK camera"], L["AFK"] },
	{ "Tele", L["Tele camera"], L["Tele"], L["Your Hearthstone and teleports."] },
	{ "Flight", L["Flight camera"], L["Flight"], L["Flight paths and their fly-bys."] },
	{ "Death", L["Death camera"], L["Death"], L["While you're dead, until you release."] },
	{ "Walk", L["Walk camera"], L["Walk"] },
	{ "Run", L["Auto-run camera"], L["Auto-run"] },
	{ "Quest", L["Quest camera"], L["Quest"], L["While you talk to a quest giver."] },
	{ "Chat", L["Chat camera"], L["Chat"] },
	{ "Yours", L["Your own cameras"], L["Yours"], L["Your scripts and shots, and cameras started from the camera wheel or a key."] },
} end
local function FrameNames() return {
	shoulderCamFollowCast = L["Cast bar"],
	shoulderCamFollowPRD = L["Personal Resource Display"],
	shoulderCamFollowSwing = L["Swing timers"],
	shoulderCamFollowRangeHint = L["Range Vision"],
	shoulderCamFollowEssential = L["Cooldowns: essential"],
	shoulderCamFollowUtility = L["Cooldowns: utility"],
	shoulderCamFollowBuffIcons = L["Tracked buffs: icons"],
	shoulderCamFollowBuffBars = L["Tracked buffs: bars"],
	shoulderCamFollowSpellAlerts = L["Spell alerts"],
	shoulderCamFollowLossOfControl = L["Loss of control"],
	shoulderCamFollowCombatText = L["Floating combat text"],
	shoulderCamFollowSelfText = L["Text on You"],
	shoulderCamFollowCraftVision = L["Craft Vision"],
} end

-- The picture's sums -------------------------------------------------------------------------------
-- How far off the middle you sit with the camera z yards away: a share of half the screen's width (SpotYards').
local function ShareAt(z)
	return math.min(ns.ShoulderSpotAt(z, true), Num("shoulderCamSpot") * HOLD / (z * ns.ShoulderViewWidth()))
end
-- How far under the middle at a Vertical offset: a share of half the screen's height. (0: the game's own place.)
local function LowerAt(height, z)
	return height == 0 and 0 or ns.ShoulderTilt.Drop(height, z) / 100
end
-- The most Zoomed out's offset can be, in percent: past it the camera's cap holds you, so more does nothing.
local function MostFar()
	local cap = Num("shoulderCamSpot") * HOLD / (Num("shoulderCamSpotFarAt") * ns.ShoulderViewWidth())
	return Clamp(math.floor(cap * 100 + 0.5), 1, 40)
end
local function Far()
	return math.min(tonumber(DB().shoulderCamSpotFar) or Num("shoulderCamSpot"), MostFar() / 100)
end
-- The settings that put you x, y from the middle of the picture (the camera NEAR away): the drag's.
local function SettingsAt(x, y)
	local share, far = math.abs(x) / (W / 2), tonumber(DB().shoulderCamSpotFar)
	local spot = share * NEAR * ns.ShoulderViewWidth() / HOLD
	if far then -- (on the way to the zoomed out spot already, at NEAR)
		local k = Clamp((NEAR - 5) / (math.max(6, Num("shoulderCamSpotFarAt")) - 5), 0, 1)
		k = k * k * (3 - 2 * k)
		if k < 0.95 then spot = math.max(spot, (share - far * k) / (1 - k)) end
	else
		spot = math.max(spot, share)
	end
	local height, best = 0, nil
	for value = -100, 100, 5 do
		local off = math.abs(LowerAt(value / 100, NEAR) - y / (H / 2))
		if not best or off < best then height, best = value, off end
	end
	return x > 0 and "left" or "right", Clamp(math.floor(spot * 100 + 0.5), 5, 40) / 100, height / 100
end

-- The picture's parts --------------------------------------------------------------------------------
local ICONS = { "Spell_Holy_FlashHeal", "Spell_Fire_FlameBolt", "Spell_Nature_Lightning", "Spell_Frost_FrostBolt02",
	"Spell_Holy_PowerWordShield", "Spell_Shadow_ShadowWordPain", "Spell_Nature_Rejuvenation", "Spell_Holy_SealOfMight" }
local function Bar(parent, y, width, height, share, r, g, b, x)
	local back = parent:CreateTexture(nil, "ARTWORK")
	back:SetColorTexture(0, 0, 0, 0.75)
	back:SetSize(width + 2, height + 2)
	back:SetPoint("TOP", parent, "TOP", x or 0, 1 - y)
	local fill = parent:CreateTexture(nil, "ARTWORK", nil, 1)
	fill:SetColorTexture(r, g, b)
	fill:SetSize(width * share, height)
	fill:SetPoint("TOPLEFT", back, "TOPLEFT", 1, -1)
end
local function Icons(parent, count, size, from)
	for i = 0, count - 1 do
		local edge = parent:CreateTexture(nil, "ARTWORK")
		edge:SetColorTexture(0, 0, 0)
		edge:SetSize(size + 2, size + 2)
		edge:SetPoint("TOP", parent, "TOP", (i - (count - 1) / 2) * (size + 2), 1)
		local icon = parent:CreateTexture(nil, "ARTWORK", nil, 1)
		icon:SetTexture("Interface\\Icons\\" .. ICONS[(i + from) % #ICONS + 1])
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		icon:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1)
		icon:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -1, 1)
	end
end
local function Art(parent, file, r, g, b, ...)
	local art = parent:CreateTexture(nil, "ARTWORK")
	art:SetTexture(ns.TEXTURES .. file)
	art:SetVertexColor(r, g, b)
	if select("#", ...) > 0 then art:SetTexCoord(...) end
	return art
end
local function Number(words, r, g, b)
	return function(piece)
		local text = piece:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		text:SetPoint("CENTER")
		text:SetText(words)
		text:SetTextColor(r, g, b)
		text.searchSkip = true
	end
end
-- Each frame: its top under the middle of the screen, its size, its drawing, how far off the middle; only: shown
-- while it's the one pointed at or picked. (Always there: a few buffs and debuffs and the Cooldown Manager, the user 2026-12-25.)
local PIECES = {
	shoulderCamFollowPRD = { 44, 84, 9, function(piece)
		Bar(piece, 0, 84, 4, 0.86, 0.25, 0.68, 0.29)
		Bar(piece, 5, 84, 3, 0.6, 0.24, 0.47, 0.85)
	end, 0, true },
	shoulderCamFollowSwing = { 56, 84, 3, function(piece) Bar(piece, 0, 84, 2.5, 0.4, 0.91, 0.89, 0.82) end, 0, true },
	shoulderCamFollowCast = { 62, 92, 6, function(piece) Bar(piece, 0, 92, 6, 0.55, 0.91, 0.69, 0.13) end, 0, true },
	shoulderCamFollowEssential = { 73, 78, 14, function(piece) Icons(piece, 5, 14, 0) end },
	shoulderCamFollowUtility = { 90, 53, 9, function(piece) Icons(piece, 5, 9, 3) end },
	shoulderCamFollowBuffIcons = { -92, 40, 12, function(piece) Icons(piece, 3, 12, 5) end },
	shoulderCamFollowBuffBars = { -36, 44, 18, function(piece)
		for i, share in ipairs({ 0.8, 0.5, 0.3 }) do Bar(piece, (i - 1) * 7, 44, 4, share, 0.73, 0.56, 0.88) end
	end, 66, true },
	shoulderCamFollowSelfText = { -52, 44, 14, Number("+214", 0.44, 0.86, 0.44), -58, true },
	shoulderCamFollowCombatText = { -52, 44, 14, Number("-26", 1, 0.25, 0.2), -58, true },
	shoulderCamFollowSpellAlerts = { -58, 116, 84, function(piece)
		for side = 0, 1 do
			local arc = Art(piece, "CraftRing", 1, 0.6, 0.24, side * 0.78, 0.22 + side * 0.78, 0.15, 0.85)
			arc:SetSize(24, 80)
			arc:SetPoint(side == 0 and "LEFT" or "RIGHT")
		end
	end, 0, true },
	shoulderCamFollowRangeHint = { -112, 18, 12, function(piece)
		Art(piece, "TargetArrow", 1, 0.82, 0):SetAllPoints()
	end, 0, true },
	shoulderCamFollowLossOfControl = { -26, 26, 26, function(piece) Icons(piece, 1, 24, 2) end, 0, true },
	shoulderCamFollowCraftVision = { -40, 76, 76, function(piece)
		Art(piece, "CraftRing", 1, 0.82, 0.28):SetAllPoints()
	end, 0, true },
}

-- See: what the page has open and points at: { far, hud, hot, cross }. Sat(side, spot, height): you, dragged there.
local function MakeView(picture, See, Sat)
	local fx, view = picture.fx, { pieces = {} }
	picture.scene:ClearAllPoints()
	local shade = Art(fx, "SoftGlow", 0, 0, 0)
	shade:SetDrawLayer("BACKGROUND", 1)
	shade:SetAlpha(0.7)
	local you = CreateFrame("PlayerModel", nil, fx)
	you:SetFrameLevel(fx:GetFrameLevel() + 1)
	local modeled = pcall(function()
		you:SetUnit("player")
		you:SetFacing(math.pi) -- (your back: the camera's behind you)
	end)
	you:HookScript("OnShow", function(self)
		pcall(function()
			self:SetUnit("player")
			self:SetFacing(math.pi)
		end)
	end)
	local level = fx:GetFrameLevel() + 8
	for _, group in ipairs(ns.shoulderParts.groups) do
		local key = group.key
		local how = PIECES[key]
		if how and ns.ShoulderFollowRowShown(key) then
			local piece = CreateFrame("Frame", nil, fx)
			piece:SetSize(how[2], how[3])
			piece:SetFrameLevel(level)
			how[4](piece)
			local ring = CreateFrame("Frame", nil, piece)
			ring:SetPoint("TOPLEFT", -6, 6)
			ring:SetPoint("BOTTOMRIGHT", 6, -6)
			ring:SetFrameLevel(level - 1)
			ns.CardBox(ring, { 1, 0.82, 0, 0.12 }, { 1, 0.82, 0, 0.9 }, 6)
			piece.ring, piece.how, piece.group = ring, how, group
			view.pieces[key] = piece
		end
	end
	local cross = CreateFrame("Frame", nil, fx)
	cross:SetAllPoints()
	cross:SetFrameLevel(level + 4)
	for _, size in ipairs({ { 1, H }, { W, 1 } }) do
		local line = cross:CreateTexture(nil, "OVERLAY")
		line:SetColorTexture(1, 1, 1, 0.33)
		line:SetSize(size[1], size[2])
		line:SetPoint("CENTER")
	end

	-- Where it's going: t, the eye's seconds (out to Zoomed out's distance and back, then over to the other shoulder and back).
	local swapTime = function() return math.max(0.3, Num("shoulderCamSwapTime")) end
	function view.Seconds() return 5.2 + 2 * swapTime() end
	local function Goal(t)
		local z, side = See.far and Num("shoulderCamSpotFarAt") or NEAR, DB().shoulderCamSide == "left" and 1 or -1
		if t then
			z = t > 0.4 and t < 2.4 and Num("shoulderCamSpotFarAt") or NEAR
			if t > 3.8 and t < 4.5 + swapTime() then side = -side end
		end
		if not See.on then return z, 0, 0 end
		return z, side * ShareAt(z) * W / 2, LowerAt(Num("shoulderCamHeight"), z) * H / 2
	end

	local now, swap
	local function Place()
		local db, on = DB(), See.on
		local grow = 1.12 + 0.16 * NEAR / now.z
		picture.scene:SetSize(W * grow, H * grow)
		picture.scene:SetPoint("CENTER", fx, "CENTER", now.x * 0.06, -now.y * 0.5)
		local tall = 150 * NEAR / now.z
		you:SetSize(tall, tall)
		you:SetPoint("CENTER", fx, "CENTER", now.x, 10 * NEAR / now.z - now.y)
		shade:SetSize(tall * 0.62, tall * 0.17)
		shade:SetPoint("CENTER", you, "CENTER", 0, -tall * 0.44)
		view.grab:SetSize(math.max(34, tall * 0.44), math.max(50, tall * 0.9))
		view.grab:SetPoint("CENTER", you, "CENTER")
		cross:SetShown(on and (view.held or See.cross) and true or false)
		-- (A followed frame: with you by Follow strength, moved by All frames and its own, no lower than Lowest point.)
		local unit, side = H / math.max(1, UIParent:GetHeight()), now.x > 0 and 1 or -1
		local strength, floor = Num("shoulderCamFramesStrength"), H - 25 - Num("shoulderCamFramesFloor") * unit
		local keys = ns.shoulderParts
		for key, piece in pairs(view.pieces) do
			local how, picked = piece.how, See.hud and See.hot == key
			piece:SetShown(not how[6] or picked and true or false)
			local with = on and db.shoulderCamFrames and db[key] and (not piece.group.free or piece.group.free())
			local x, y = how[5] or 0, 0
			if with then
				x = x + now.x * strength - side * (Num("shoulderCamFramesAcross") + Num(keys.across[key])) * unit
				y = now.y * strength - (Num("shoulderCamFramesHeight") + Num(keys.height[key])) * unit
				if y > 0 then y = math.min(y, math.max(0, floor - (H / 2 + 99))) end
			end
			piece:SetPoint("TOP", fx, "CENTER", x, -(how[1] + y))
			piece:SetAlpha(See.hud and not with and 0.4 or 1)
			piece.ring:SetShown(picked and true or false)
		end
	end

	-- One step of dt seconds toward the goal; true: there.
	local function Step(dt, t)
		local z, x, y = Goal(t)
		if view.held or not now then
			now, swap = now or {}, nil
			now.x, now.y, now.z = x, y, z
			Place()
			return true
		end
		if not swap and x * now.x < 0 then swap = { from = now.x, t = 0 } end
		local k = 1 - math.exp(-dt * 7)
		if swap then
			swap.t = swap.t + dt / swapTime()
			local s = math.min(1, swap.t)
			now.x = swap.from + (x - swap.from) * s * s * (3 - 2 * s)
			if s >= 1 then swap = nil end
		else
			now.x = now.x + (x - now.x) * k
		end
		now.y, now.z = now.y + (y - now.y) * k, now.z + (z - now.z) * k
		local there = not swap and math.abs(x - now.x) < 0.3 and math.abs(y - now.y) < 0.3 and math.abs(z - now.z) < 0.03
		if there then now.x, now.y, now.z = x, y, z end
		Place()
		return there
	end

	-- You, dragged with the mouse.
	local grab = CreateFrame("Frame", nil, fx)
	view.grab = grab
	grab:SetFrameLevel(level + 6)
	grab:EnableMouse(true)
	local function Cursor()
		local scale = fx:GetEffectiveScale()
		local cx, cy = GetCursorPosition()
		local mx, my = fx:GetCenter()
		return cx / scale - (mx or 0), (my or 0) - cy / scale
	end
	local mover = CreateFrame("Frame", nil, picture)
	mover:Hide()
	local lastX, lastY
	-- (x, y from the picture's middle, y down.)
	function view.DragTo(x, y)
		if x == lastX and y == lastY then return end
		lastX, lastY = x, y
		Sat(SettingsAt(x, y))
	end
	function view.Drop()
		view.held = nil
		mover:Show()
	end
	ns.SetOnUpdate(mover, function(_, elapsed)
		if view.held then
			if not IsMouseButtonDown("LeftButton") then return view.Drop() end
			local x, y = Cursor()
			return view.DragTo(x - view.held[1], y - view.held[2])
		end
		if Step(math.min(0.25, elapsed)) then mover:Hide() end
	end, function() mover:Hide() end)
	function view.Grab(x, y)
		if not See.on or picture.Playing() then return end
		See.Near()
		Step(0)
		view.held = { x - now.x, y - now.y }
		lastX, lastY = x - view.held[1], y - view.held[2]
		mover:Show()
		Step(0)
	end
	grab:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then view.Grab(Cursor()) end
	end)
	grab:SetScript("OnMouseUp", function() if view.held then view.Drop() end end)
	picture:HookScript("OnHide", function() view.held, now, swap = nil, nil, nil end)

	-- (Models draw through a faded page: gone while it's one.)
	local function Faded()
		local frame = picture
		while frame do
			local alpha = frame:GetAlpha()
			if type(alpha) == "number" and alpha <= 0.01 then return true end
			frame = frame:GetParent()
		end
		return false
	end
	local played
	function view.Draw(t)
		fx:SetAlpha(See.on and 1 or 0.45)
		you:SetShown(modeled and not Faded())
		you:SetAlpha(See.on and 1 or 0.45)
		if t then
			Step(math.min(0.25, math.max(0, t - (played or 0))), t)
			played = t
			return
		end
		played = nil
		if not Step(0) then mover:Show() end
	end
	function view.Now() return now and now.x, now and now.y, now and now.z end
	view.you, view.mover, view.cross = you, mover, cross
	return view
end

-- The page ---------------------------------------------------------------------------------------------
function ns.BuildShoulderCamPage(kit, canvas, content)
	local parts, CAMERAS, FRAMES = ns.shoulderParts, Cameras(), FrameNames()
	local frame, cam = ALL, nil -- (the frame Move has, the camera Transition has)
	local See = { hot = nil }
	local spec = { key = "shoulderCam", changed = function() ns.ApplyShoulderCam() end }
	local P = ns.CardPage(kit, canvas, content, spec)
	local rows, view, second = {}, nil, nil
	local function Here(key) return second and second.open == rows[key] end

	P.Picture({ height = H, scene = "raid", key = "shoulder_picture", name = L["Shoulder Cam"],
		tip = L["Plays zooming out and back, then a swap to your other shoulder."],
		seconds = function() return view.Seconds() end,
		draw = function(_, t)
			See.on, See.far, See.hud = P.On(), Here("far"), Here("hud")
			view.Draw(t)
		end,
		made = function(picture)
			view = MakeView(picture, See, function(side, spot, height)
				local db = DB()
				if db.shoulderCamSide == side and db.shoulderCamSpot == spot and db.shoulderCamHeight == height then return end
				db.shoulderCamSide, db.shoulderCamSpot, db.shoulderCamHeight = side, spot, height
				for _, key in ipairs({ "shoulderCamSpot", "shoulderCamHeight", "shoulderCamSide" }) do P.controls[key]:Refresh() end
				P.Touched()
			end)
			kit.Tooltip(view.grab, L["Drag yourself to where you want to sit."])
		end })
	function See.Near() -- (a drag sets where you sit up close: Zoomed out's row closes)
		if Here("far") then P.Open(rows.far, false) end
		See.far = false
	end

	-- A line that opens: its words where the controls start, clear of its switch.
	local function Row(card, id, label, o)
		o.opens, o.at = true, true
		local row = card:Line(label, o)
		row.value:ClearAllPoints()
		row.value:SetPoint("LEFT", row, "LEFT", AT, 0)
		row.value:SetWidth(row:GetWidth() - AT - 90)
		row.value:SetJustifyH("LEFT")
		row.value:SetWordWrap(false)
		row.id, rows[id] = id, row
		return row.sub
	end
	-- Small switches side by side, on as many rows as they take. each: { key, text, tip, name = what search finds it by }.
	local function Chips(list, options, changed, hot)
		local host = CreateFrame("Frame", nil, list.host)
		local buttons = {}
		for i, each in ipairs(options) do
			local key = each[1]
			local button = CreateFrame("Button", nil, host)
			button.words = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			button.words:SetPoint("CENTER")
			button.words:SetText(each[2])
			button.words.searchSkip = true
			button:SetSize(math.ceil(button.words:GetStringWidth()) + 20, 24)
			function button:Refresh()
				local on = DB()[key] and true or false
				ns.CardBox(self, on and { 0.24, 0.2, 0.06 } or { 0.06, 0.06, 0.07 },
					on and { 1, 0.82, 0, 0.55 } or { 0.29, 0.29, 0.31, 1 }, 7)
				self.words:SetTextColor(on and 1 or 0.74, on and 0.82 or 0.74, on and 0 or 0.76)
			end
			button:SetScript("OnClick", function()
				if not P.On() then return end
				DB()[key] = not DB()[key]
				changed()
				P.Touched()
				kit.Refresh()
			end)
			button.settingKey, button.searchLabel, button.searchEdges = key, each.name or each[2], { top = button, bottom = button, left = button, right = button }
			kit.RecordKey(content, key)
			kit.AddControl(button)
			kit.Tooltip(button, each[3])
			if hot then
				button:HookScript("OnEnter", function() hot(key) end)
				button:HookScript("OnLeave", function() hot(nil) end)
			end
			P.controls[key], buttons[i] = button, button
		end
		function host.fit()
			local x, y, most = 12, 8, W - 8 - 12
			for _, button in ipairs(buttons) do
				local wide = button:GetWidth()
				if x > 12 and x + wide > most then x, y = 12, y + 30 end
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", host, "TOPLEFT", x, -y)
				x = x + wide + 6
			end
			return y + 32
		end
		list:Part(host)
		return host
	end
	-- A pick that isn't a setting: which of a row's own lines show.
	local function Which(get, set, choices)
		return P.Drop({ get = get, set = set }, choices)
	end

	-- Where you sit ------------------------------------------------------------------------------------
	local top = P.Card()
	top:ShowIn({ { key = parts.rowKey, label = L["Shoulder Cam"], shownAs = L["Show in"], alwaysKey = "shoulderCamAlways",
		alwaysOn = function() return DB().shoulderCamAlways end,
		setAlways = function(value)
			DB().shoulderCamAlways = value
			ns.ApplyShoulderCam()
		end,
		alwaysTip = L["Over your shoulder everywhere, so the other columns don't matter."],
		apply = ns.ApplyShoulderCam } }, L["Shoulder Cam"])
	top:Line(L["Horizontal offset"], { slider = { key = "shoulderCamSpot", min = 5, max = 40, step = 1, scale = 100,
		tip = L["How far from the middle of the screen you sit."] } })
	top:Line(L["Vertical offset"], { slider = { key = "shoulderCamHeight", min = -100, max = 100, step = 5, scale = 100,
		tip = L["Over 0 you sit lower on the screen and see more of the sky ahead, most when zoomed out. Under 0 you sit higher than the game puts you."] } })
	for _, key in ipairs({ "shoulderCamSpot", "shoulderCamHeight" }) do -- (the middle of the screen, to see how far off it)
		local function Cross(on)
			return function()
				See.cross = on
				P.pictureFrame.Paint()
			end
		end
		P.controls[key]:HookScript("OnEnter", Cross(true))
		P.controls[key]:HookScript("OnLeave", Cross(nil))
	end
	local side = top:Line(L["Shoulder"], { picks = { key = "shoulderCamSide", choices = {
		{ "left", L["Left"], L["The camera sits over your left shoulder."] },
		{ "right", L["Right"], L["The camera sits over your right shoulder."] } } } })
	local swapKey = kit.CreateKeybindButton(side, parts.swapAction, 1)
	swapKey:SetPoint("RIGHT", side, "RIGHT", -12, 0)
	swapKey:SetFrameLevel(side:GetFrameLevel() + 2)
	function swapKey.Words(key) return key and L["Swap: %s"]:format(key) or L["Swap key"] end
	kit.Tooltip(swapKey, L["The key that swaps shoulders. Click, then press a key; right-click to clear."])

	-- The frames that come with you -----------------------------------------------------------------------
	second = P.Card({ gap = 12 })
	local options = {}
	for _, group in ipairs(parts.groups) do
		local key = group.key
		if ns.ShoulderFollowRowShown(key) then
			options[#options + 1] = { key, FRAMES[key], key == "shoulderCamFollowSelfText"
				and L["The game's combat text about you slides with you, looking the same."] or L["Slides with you."], group }
		end
	end
	local function Ticked()
		local count = 0
		for _, each in ipairs(options) do if DB()[each[1]] then count = count + 1 end end
		return count
	end
	local hud = Row(second, "hud", L["Follow HUD"], {
		value = function() return L["%d of %d frames"]:format(Ticked(), #options) end,
		switch = { key = ALL, tip = L["Your HUD's frames slide with you while the camera is over your shoulder."],
			set = function(value)
				DB()[ALL] = value
				ns.ShoulderUpdateFollow()
			end } })
	local function Picked() return frame == ALL or DB()[frame] end
	local pointed
	Chips(hud, options, function()
		if not Picked() then frame = ALL end
		ns.ShoulderUpdateFollow()
	end, function(key)
		pointed = key
		P.pictureFrame.Paint()
	end)
	setmetatable(See, { __index = function(_, key) -- (pointed at, else the one Move has)
		if key == "hot" then return pointed or frame ~= ALL and frame or nil end
	end })
	hud:Line(L["Move"], { at = true, button = Which(function() return frame end, function(value) frame = value end, function()
		local list = { { value = ALL, text = L["All frames"] } }
		for _, each in ipairs(options) do
			if DB()[each[1]] then list[#list + 1] = { value = each[1], text = each[2] } end
		end
		return list
	end) })
	local function Mover(key, name, height, across, most, tips, why)
		local function Shown() return frame == key and not (why and why()) end
		for i, setting in ipairs({ height, across }) do
			local label = i == 1 and L["Up/down"] or L["Left/right"]
			local line = hud:Line(label, { when = Shown, slider = { key = setting, min = -most, max = most, step = 5, scale = 1,
				fmt = "%+d", changed = ns.ShoulderFollowWake, label = name .. ": " .. label, tip = tips[i] } })
			line.openSection = function() -- (a search match on it: picked in Move first)
				frame = key
				P.Layout()
				kit.Refresh()
			end
		end
		if why then
			rows[key] = hud:Line(name, { at = true, when = function() return frame == key and why() ~= nil end, value = why })
		end
	end
	Mover(ALL, L["All frames"], "shoulderCamFramesHeight", "shoulderCamFramesAcross", 200, {
		L["Raises or lowers all the ticked frames while the camera is over your shoulder."],
		L["Moves all the ticked frames left or right while the camera is over your shoulder. It flips when you swap shoulders."] })
	for _, each in ipairs(options) do
		local key, group, why = each[1], each[4], nil
		if key == "shoulderCamFollowPRD" then
			why = function() return not ns.PersonalDisplayOn() and L["Off in the game"] or nil end
		elseif group.free then -- (its own page has its place)
			why = function() return not group.free() and L["Set on Style's Text on You page"] or nil end
		end
		Mover(key, each[2], parts.height[key], parts.across[key], 300, {
			L["This frame's own height, added to All frames."],
			L["This frame's own place left or right, added to All frames. It flips when you swap shoulders."] }, why)
	end
	local hudMore = hud:Line(L["More"], { opens = true }).sub
	hudMore:Line(L["Follow strength"], { slider = { key = "shoulderCamFramesStrength", min = 0, max = 200, step = 5, scale = 100,
		changed = ns.ShoulderFollowWake, tip = L["How far the frames slide; adjust it if they land short of you or past you."] } })
	hudMore:Line(L["Lowest point"], { slider = { key = "shoulderCamFramesFloor", min = -100, max = 400, step = 5, scale = 1, fmt = "%+d",
		changed = ns.ShoulderFollowWake,
		tip = L["How low the frames that follow you can go as Vertical offset sits you lower: this far above the top of your action bars."] } })

	-- Zoomed out -----------------------------------------------------------------------------------------
	local far = Row(second, "far", L["Zoomed out"], { value = function()
		return L["%d%% at %d yards"]:format(math.floor(Far() * 100 + 0.5), Num("shoulderCamSpotFarAt"))
	end })
	-- (Its end is the most the camera's cap lets through (MostFar). There, with nothing nearer the middle asked for, it's
	-- unset: it follows Horizontal offset.)
	far:Line(L["Offset"], { slider = { key = "shoulderCamSpotFar", min = 0, max = 40, step = 1, scale = 100,
		label = L["Horizontal offset zoomed out"], get = Far,
		set = function(value)
			local most = MostFar() / 100
			DB().shoulderCamSpotFar = not (value >= most - 0.001 and most <= Num("shoulderCamSpot")) and value or false
		end,
		tip = L["How far from the middle you sit when zoomed out. Set it lower than Horizontal offset to keep the camera from catching on walls, which only happens zoomed out."] } })
	far:Line(L["From"], { slider = { key = "shoulderCamSpotFarAt", min = 8, max = 30, step = 1, scale = 1, fmt = Yards,
		label = L["Zoomed out at"],
		tip = L["The camera distance where you reach Horizontal offset zoomed out. Between 5 yards and this distance, you slide from Horizontal offset to Horizontal offset zoomed out."] } })
	local farSlider, farMost = P.controls.shoulderCamSpotFar, 40
	function spec.paint()
		local most = MostFar()
		if most ~= farMost then
			farMost = most
			farSlider.refreshing = true
			farSlider:SetMinMaxValues(0, most)
			farSlider.refreshing = false
			farSlider:Refresh()
		end
	end

	-- The cameras it stays on through ----------------------------------------------------------------------
	local function Allow(id) return "shoulderCamAllow" .. id end
	local function FirstOff()
		if cam and not DB()[Allow(cam)] then return cam end
		for _, each in ipairs(CAMERAS) do
			if not DB()[Allow(each[1])] then return each[1] end
		end
	end
	local chips = {}
	for i, each in ipairs(CAMERAS) do
		local tip = L["Keeps the camera over your shoulder while this camera plays."]
		chips[i] = { Allow(each[1]), each[3], each[4] and tip .. " " .. each[4] or tip, name = each[2] }
	end
	local cams = Row(second, "cams", L["Stays on during"], { value = function()
		local names = {}
		for _, each in ipairs(CAMERAS) do
			if DB()[Allow(each[1])] then names[#names + 1] = each[3] end
		end
		if #names == 0 then return L["None"] end
		return #names < 4 and table.concat(names, ", ") or L["%d of %d cameras"]:format(#names, #CAMERAS)
	end })
	Chips(cams, chips, function() cam = FirstOff() end)
	cams:Line(L["Transition"], { at = true, when = FirstOff, button = Which(FirstOff, function(value) cam = value end, function()
		local list = {}
		for _, each in ipairs(CAMERAS) do
			if not DB()[Allow(each[1])] then list[#list + 1] = { value = each[1], text = each[2] } end
		end
		return list
	end) })
	for _, each in ipairs(CAMERAS) do
		local id = each[1]
		local key = "shoulderCamTime" .. id
		local line = cams:Line(L["Takes"], { when = function() return FirstOff() == id end,
			slider = { key = key, min = 0, max = 30, step = 0.5, scale = 1, fmt = Sec, label = each[2] .. ": " .. L["Transition"],
				get = function() return tonumber(DB()[key]) or parts.blendTime end, set = function(value) DB()[key] = value end,
				tip = L["How long the camera takes to move behind you as this camera starts, and back as it ends."] } })
		line.openSection = function()
			cam = id
			P.Layout()
			kit.Refresh()
		end
	end

	-- More -------------------------------------------------------------------------------------------------
	local more = P.More()
	more:Line(L["On / off key"], { at = true, button = function(row)
		local button = kit.CreateKeybindButton(row, parts.toggleAction, 1)
		button:SetPoint("LEFT", row, "LEFT", AT, 0)
		button:SetFrameLevel(row:GetFrameLevel() + 2)
		button.searchLabel = L["Toggle Shoulder Cam"]
		button.Wanted = function() return true end
		P.toggleKey = button
		return button
	end })
	local yourself = Row(more, "self", L["Selecting yourself"], { value = function()
		return DB().shoulderCamFakeSelf and L["Keeps the shoulder"] or L["Steps back"]
	end })
	local keep = yourself:Line(L["Keep the shoulder"], { switch = { key = "shoulderCamFakeSelf", label = L["Keep the shoulder when selecting yourself"],
		tip = L["Selecting yourself clears your target instead, so the camera stays over your shoulder. Heals and buffs still land on you."] } })
	-- (A red "!" after its name, what it can't do in its tip: the target frame of you it shows is our own copy. The user, 2026-11-20.)
	local warn = CreateFrame("Frame", nil, keep)
	warn:SetSize(16, 18)
	warn:SetPoint("LEFT", keep.text, "LEFT", math.min(keep.text:GetStringWidth(), AT - 40) + 4, 0)
	local bang = warn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	bang:SetPoint("CENTER")
	bang:SetText("!")
	bang:SetTextColor(1, 0.3, 0.25)
	warn:EnableMouse(true)
	kit.Tooltip(warn, L["Shows our own copy of your target frame, so it matches only the game's look or a Cinematic theme."])
	local function Time(list, label, key, most, step, tip)
		list:Line(label, { slider = { key = key, min = 0, max = most, step = step, scale = 1, fmt = Sec, tip = tip } })
	end
	Time(yourself, L["Back over takes"], "shoulderCamSelfTime", 3, 0.1,
		L["How long the camera takes to go back over your shoulder after you stop targeting yourself."])
	local timing = Row(more, "time", L["Timing"], { value = function() return Sec(Num("shoulderCamSwapTime")) end })
	Time(timing, L["Swap takes"], "shoulderCamSwapTime", 3, 0.1, L["How long the camera takes to swap to your other shoulder."])
	Time(timing, L["Pause takes"], "shoulderCamPauseTime", 3, 0.1,
		L["How long the camera takes to move behind you when the Shoulder Cam pauses, and back."])
	Time(timing, L["Back after"], "shoulderCamBackAfter", 10, 0.5,
		L["How long the Shoulder Cam waits to come back over your shoulder after you step outside or get off your mount. Going back in or mounting again during the wait starts it over."])
	if ns.BuildShoulderCalibrate then
		local calibrate = Row(more, "cal", L["Calibrate"], { value = function() return (ns.ShoulderKeyName(ns.ShoulderModelKey())) end })
		ns.BuildShoulderCalibrate(calibrate, kit, P)
	end

	-- (A key picked here or in the game's own list: its words.)
	local keys = CreateFrame("Frame", nil, content)
	keys:SetScript("OnShow", function(self)
		self:RegisterEvent("UPDATE_BINDINGS")
		kit.RefreshKeybinds()
	end)
	keys:SetScript("OnHide", function(self)
		self:UnregisterEvent("UPDATE_BINDINGS")
		kit.StopListening()
	end)
	keys:SetScript("OnEvent", function() kit.RefreshKeybinds() end)

	-- (The tests': Pick(id) opens a row, nil closes them all.)
	P.rows, P.view, P.see, P.swapKey = rows, view, See, swapKey
	ns.shoulderCamPage = { P = P, canvas = canvas, content = content, rows = rows, view = view,
		Frame = function(key) frame = key P.Layout() kit.Refresh() end,
		Pick = function(id)
			second.open, more.open = nil, nil
			if id then P.Open(rows[id], true) else P.Layout() end
		end }
	P.Done("Shoulder Cam")
	kit.RefreshKeybinds()
end
end) -- (ns.Module "cameras")
