-- The Controls page's Turning, Sway, Mouse and Wheel tabs (the mock Tools/controls-tabs-mock.src.html): each a picture
-- of what it does, one card of what most players need, and + More. The rows are UI/CardKit.lua's; the page, its tabs
-- and what the settings do are ShoulderCam.lua's, MouseLook.lua's and Core.lua's (the zoom keys). Follow Turns, the
-- fifth tab, is FollowTurns.lua's.
-- The pictures share one place, you, an enemy and someone to talk to; each tab moves the view over it its own way,
-- when it opens, when a slider is let go and at a click on the eye.
-- Cost: nothing outside the open page. A picture is drawn once a change; a loop runs only while it plays (a few
-- seconds, ~10 SetPoint calls a frame, no garbage). The Wheel tab also asks where the camera is ten times a second
-- while it's on screen.
local _, ns = ...
local CreateFrame = ns.TimedFile("Camera/ControlsPage.lua")
ns.Module("cameras", function()
if not ns.CardPage then return end
local L = ns.L
local W, H = ns.CARD_WIDTH, 240
local FOE, FRIEND = 205, -205 -- (where they stand, from the picture's middle)
local HOLD, START, GAP = 0.8, 0.4, 0.4 -- (Turning's demo: how long it stays turned, and the waits round it)
local SCENE_H = H * 1.3 -- (taller than the picture, so the view can move without showing its edge)
local SCENE_W = SCENE_H * 3.2
-- (All the way round you: only its bright middle, the painting's sides are nearly black. Four to a full turn, so each
-- quarter turn ends on its clearing, never on the join.)
local ROUND_W = SCENE_H * 2.1

local function DB() return ns.GetDB() end
local function Clamp(v, least, most) return math.max(least, math.min(most, v)) end
local function Num(key) return tonumber(DB()[key]) or tonumber(ns.DEFAULTS[key]) or 0 end
local function Ease(k)
	k = Clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end
local function Sec(value) return L["%.1f sec"]:format(value) end
local function Percent(value) return ("%d%%"):format(math.floor(value * 100 + 0.5)) end
local function Whole(value) return ("%d"):format(value) end
local function FarYards() return 15 * math.max(1, tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1) end

-- The place in a picture ------------------------------------------------------------------------------
-- view.Put(pan, lift, near): the view turned pan px to the right and raised lift px, the place near (-1 to 1) closer.
-- view.You(x, y, h): you, x and y px from where you stand, h tall. view.Say(words): the chip at the top left.
-- view.Zoom(yards): as seen from that far. round: the place all the way round you (it and its mirror image, one after
-- the other): pan has no end. roomy: room round you to turn in.
local function MakeView(picture, people, round, roomy)
	local fx, view = picture.fx, {}
	local scene = picture.scene
	scene:ClearAllPoints()
	ns.PreviewScene(scene, "forest", SCENE_W / SCENE_H)
	local mirror
	if round then
		mirror = fx:CreateTexture(nil, "BACKGROUND", nil, -8)
		ns.PreviewScene(scene, "forest", ROUND_W / SCENE_H)
		ns.PreviewScene(mirror, "forest", ROUND_W / SCENE_H, nil, nil, true)
		scene:SetSize(ROUND_W, SCENE_H)
		mirror:SetSize(ROUND_W, SCENE_H)
	end
	local level = fx:GetFrameLevel()
	local function Shade()
		local shade = fx:CreateTexture(nil, "BACKGROUND", nil, 1)
		shade:SetTexture(ns.TEXTURES .. "SoftGlow")
		shade:SetVertexColor(0, 0, 0, 0.7)
		return shade
	end
	-- (A model lets go of what it shows as it hides: set again each time it's shown.)
	local function Figure(set, w, h, over)
		local model = CreateFrame("PlayerModel", nil, fx)
		model:SetSize(w, h)
		model:SetFrameLevel(level + over)
		ns.AskForModel(model, set) -- (UI/ShowPicture.lua)
		model:HookScript("OnShow", function(self) ns.AskForModel(self, set) end)
		return model
	end
	local names = CreateFrame("Frame", nil, fx)
	names:SetAllPoints()
	names:SetFrameLevel(level + 6)
	local function Name(words, r, g, b)
		local text = names:CreateFontString(nil, "OVERLAY", "GameFontNormalOutline")
		text:SetText(words)
		text:SetTextColor(r, g, b)
		text.searchSkip = true
		return text
	end
	local foe, friend
	if people then
		-- (A gnoll by its display, as Quest Vision's picture. The innkeeper by who she is: not known to the game yet,
		-- she comes a moment later.)
		foe = { x = FOE, foot = 188, h = 130, shade = Shade(), name = Name(L["Gnoll Brute"], 1, 0.38, 0.33),
			model = Figure(function(model)
				model:SetDisplayInfo(384)
				model:SetFacing(-0.35)
			end, 150, 130, 1) }
		-- (Your own side's: Nameplates & Names' two, UI/ShowHeads.lua.)
		local host = Name("", 0.43, 0.92, 0.47)
		friend = { x = FRIEND, foot = 188, h = 118, shade = Shade(), name = host,
			model = Figure(function(model)
				local horde = ns.HordeHere()
				host:SetText(horde and L[ns.SHOW_HORDE_HOST_NAME] or L["Innkeeper Allison"])
				model:SetCreature(horde and ns.SHOW_HORDE_HOST or 6740)
				model:SetFacing(0.35)
			end, 120, 118, 1) }
	end
	local youShade = Shade()
	-- (A model is cut at its frame's edges, and seen from the side a cat or a bear is longer than you are tall: where you
	-- turn, the frame is twice as big and its camera as much further off, so you're drawn the same size with room round you.)
	local room = (round or roomy) and 2 or 1
	local function Back(model)
		if room ~= 1 then model:SetCamDistanceScale(room) end
	end
	local you = Figure(function(model)
		model:SetUnit("player")
		model:SetFacing(math.pi) -- (your back: the camera's behind you)
		Back(model)
	end, 130, 130, 3)
	if room ~= 1 then you:HookScript("OnModelLoaded", function(self) pcall(Back, self) end) end -- (it can come a moment later)
	view.you, view.foe, view.friend = you, foe, friend

	-- (Where the place, then its mirror, is: the nearer way round.)
	local function Round(texture, x)
		x = (x + ROUND_W) % (2 * ROUND_W) - ROUND_W
		texture:SetPoint("CENTER", fx, "CENTER", x, 0)
	end
	function view.Put(pan, lift, near)
		if round then
			Round(scene, -pan)
			return Round(mirror, ROUND_W - pan)
		end
		local grow = 1 + 0.1 * (near or 0)
		scene:SetSize(SCENE_W * grow, SCENE_H * grow)
		-- (Never past its edge.)
		local mostX, mostY = (SCENE_W * grow - W) / 2, (SCENE_H * grow - H) / 2
		scene:SetPoint("CENTER", fx, "CENTER", Clamp(-pan, -mostX, mostX), Clamp(-lift, -mostY, mostY))
		for i = 1, people and 2 or 0 do
			local who = i == 1 and foe or friend
			local x = W / 2 + who.x - pan
			who.model:SetPoint("BOTTOM", fx, "TOPLEFT", x, -(who.foot + lift))
			who.shade:SetSize(who.h * 0.8, who.h * 0.2)
			who.shade:SetPoint("CENTER", fx, "TOPLEFT", x, -(who.foot + lift - 4))
			who.name:SetPoint("BOTTOM", fx, "TOPLEFT", x, -(who.foot + lift - who.h - 2))
		end
	end
	function view.You(x, y, h)
		you:SetSize(h * room, h * room)
		you:SetPoint("BOTTOM", fx, "TOP", x, -(H - 14 + y) - h * (room - 1) / 2)
		youShade:SetSize(h * 0.62, h * 0.17)
		youShade:SetPoint("CENTER", fx, "TOP", x, -(H - 18 + y))
	end
	function view.Alpha(alpha)
		you:SetAlpha(alpha)
		youShade:SetAlpha(alpha * 0.7)
	end
	function view.Zoom(yards)
		view.Put(0, 0, Clamp((14 - yards) / 14, -1, 1))
		local h = 128 * Clamp(10 / math.max(yards, 0.1), 0.3, 4)
		view.You(0, h > 128 and (h - 128) * 0.55 or (h - 128) * 0.35, h)
		view.Alpha(Clamp((yards - 1.2) / 1.2, 0, 1)) -- (first person: you're not in it)
	end
	return view
end
-- Mouse Look's cursor in the middle of the picture, the game's own art, as high and as big as it's set; none with Clicks
-- on Off. pointer.At(pan): what it's on with the view there ("enemy", "friend" or nil), its picture with it.
local CURSORS = { enemy = "Interface\\Cursor\\Attack", friend = "Interface\\Cursor\\Speak", none = "Interface\\Cursor\\Point" }
local function MakePointer(picture)
	local over = CreateFrame("Frame", nil, picture.fx)
	over:SetAllPoints()
	over:SetFrameLevel(picture.fx:GetFrameLevel() + 8)
	local pointer = over:CreateTexture(nil, "ARTWORK")
	over.art = pointer
	local art, size, up
	function over.At(pan)
		local kind = math.abs(pan - FOE) < 26 and "enemy" or math.abs(pan - FRIEND) < 26 and "friend" or nil
		local shown = ns.MouseLookMode() ~= "off"
		pointer:SetShown(shown)
		if not shown then return nil end
		if art ~= CURSORS[kind or "none"] then
			art = CURSORS[kind or "none"]
			pointer:SetTexture(art)
		end
		local big, high = DB().mouseLookBig and 42 or 28, ns.MouseLookHeight()
		if big ~= size or high ~= up then
			size, up = big, high
			pointer:SetSize(size, size)
			pointer:SetPoint("TOPLEFT", over, "TOP", 0, -H * (1 - up))
		end
		return kind
	end
	return over
end
-- The chip over the picture: a word for what's going on, or for what's in charge; none: no chip.
local function MakeChip(picture)
	local chip = CreateFrame("Frame", nil, picture)
	chip:SetHeight(24)
	chip:SetPoint("TOPLEFT", picture, "TOPLEFT", 12, -12)
	chip:SetFrameLevel(picture.fx:GetFrameLevel() + 30)
	ns.CardBox(chip, { 0, 0, 0, 0.62 }, { 1, 1, 1, 0.12 }, 8)
	chip.words = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	chip.words:SetPoint("CENTER")
	chip.words.searchSkip = true
	chip:Hide()
	function chip.Say(words)
		if words == chip.said then return end
		chip.said = words
		chip:SetShown(words ~= nil)
		if not words then return end
		chip.words:SetText(words)
		chip:SetWidth(math.ceil(chip.words:GetStringWidth()) + 20)
	end
	return chip
end

-- A tab: its card page, its picture. how: { host, key = its switch, id, name, tip = the eye's, people, seconds, on,
-- changed, begin(), draw(view, t, dt) gives the chip's words and true once it's done, still() the words at rest,
-- made(picture, view) }.
local function Tab(kit, page, how)
	local host = how.host
	local T = {}
	local P = ns.CardPage(kit, page.canvas, host, { key = how.key, tab = page.content, on = how.on, changed = how.changed })
	T.P = P
	local last
	P.Picture({ height = H, scene = "forest", key = "controls_" .. how.id, name = how.name, tip = how.tip,
		seconds = how.seconds,
		draw = function(picture, t)
			local on = P.On()
			picture.fx:SetAlpha(on and 1 or 0.45)
			if t and not on then return true end
			if t and (not last or t < last) then
				last = t
				if how.begin then how.begin() end
			end
			local words, done = how.draw(T.view, t, t and math.min(0.05, t - last) or 0)
			last = t
			if not t then
				words = how.still and how.still() or nil
				if not words and not ns.PageSetting(how.key) then words = L["Off"] end
			end
			T.chip.Say(words)
			return done
		end,
		made = function(picture)
			T.view = MakeView(picture, how.people)
			if how.made then how.made(picture, T.view) end
		end })
	local picture = P.pictureFrame
	T.picture, T.chip = picture, MakeChip(picture)

	-- (A slider let go: what it does, played once. One frame asking for the mouse button, only until then.)
	local waiter = CreateFrame("Frame", nil, picture)
	waiter:Hide()
	ns.SetOnUpdate(waiter, function(self)
		if IsMouseButtonDown("LeftButton") then return end
		self:Hide()
		if P.On() then picture.Play() end
	end, function() waiter:Hide() end)
	function T.Ask() waiter:Show() end
	-- A slider's settings, the picture asked for with each change.
	function T.Slider(key, least, most, step, fmt, tip)
		return { key = key, min = least, max = most, step = step, fmt = fmt, tip = tip, changed = T.Ask }
	end
	-- (The tab opened: as its settings are now, then its picture plays. A frame later: the page is laid out by then.)
	host:HookScript("OnShow", function()
		P.Layout()
		C_Timer.After(0, function()
			if P.On() and not picture.Playing() then picture.Play() end
		end)
	end)
	return T
end

-- Turning --------------------------------------------------------------------------------------------
-- When a turn happens, for its line's right.
local function WhenWords(row, always)
	if DB()[always] then return L["Always"] end
	local rules = DB().frameRules
	local rule = rules and rules[row]
	if type(rule) ~= "string" or not rule:find("%S") then rule = ns.RowTicksRule(row) end
	if rule == "not indoors and not combat" then return L["Not indoors, not in combat"] end
	if rule == "always" then return L["Always"] end
	if rule == "never" then return L["Nowhere"] end
	return rule
end
-- (Follow Turns' picture, FollowTurns.lua: the place all round you. ns.ControlsRound: how many px of it go once round.)
function ns.ControlsView(picture) return MakeView(picture, false, true) end
ns.ControlsChip, ns.ControlsHeight, ns.ControlsRound = MakeChip, H, 4 * ROUND_W
-- (The Camera list's demo, CameraDemos.lua: the view, the pointer, and where the two people stand.)
function ns.ControlsScene(picture) return MakeView(picture, true, false, true), MakePointer(picture), FOE, FRIEND end

local function BuildTurning(kit, page, link)
	local T, talk, enemy
	-- One turn after another: { its switch, how far it pans, how long there, how long back, the chip's word }. The open
	-- line's alone, else both.
	local turns = {}
	local function Turns()
		local open = talk and talk.list.open
		local db, n = DB(), 0
		for i = 1, 2 do
			local row, key = i == 1 and talk or enemy, i == 1 and "shoulderCamTalkTurn" or "shoulderCamTargetTurn"
			if db[key] and (not open or open == row) then
				n = n + 1
				turns[n] = i
			end
		end
		return n
	end
	local function Times(i)
		if i == 1 then return Num("shoulderCamTalkIn"), Num("shoulderCamTalkOut"), FRIEND + 95, L["Talking"] end
		return Num("shoulderCamTalkTime"), DB().shoulderCamSoftGlide and Num("shoulderCamTargetBack") or 0.05, FOE - 95, L["Targeted"]
	end
	T = Tab(kit, page, { host = page.hosts[page.TURNING_TAB], key = ns.TURNING_TAB_KEY, id = "turning", people = true,
		name = L["Turning"], tip = L["Plays a turn to who you talk to, then to your enemy."],
		changed = function() ns.ApplyShoulderCam() end,
		seconds = function()
			local all = START + 0.2
			for n = 1, Turns() do
				local there, back = Times(turns[n])
				all = all + there + HOLD + back + GAP
			end
			return all
		end,
		draw = function(view, t)
			local pan, words, at, done = 0, nil, START, true
			for n = 1, t and Turns() or 0 do
				local there, back, to, said = Times(turns[n])
				local u = t - at
				if u > 0 and u < there + HOLD + back then
					pan = to * (u < there and Ease(u / there) or u < there + HOLD and 1 or 1 - Ease((u - there - HOLD) / back))
					if u < there + HOLD then words = said end
				end
				at = at + there + HOLD + back + GAP
				if t < at then done = false end
			end
			view.Put(pan, 0)
			view.You(0, 0, 128)
			return words, done
		end })
	local P = T.P
	-- (No Show in tick of its own: the line's switch is its on or off.)
	local function When(list, row, label, tip, always, alwaysTip, again)
		list:ShowIn({ opts = { anyFight = true }, layout = ns.GRID_PLACE_COMBAT_EDIT_LAYOUT,
			{ key = row, label = label, shownAs = L["Show in"], alwaysKey = always,
				alwaysOn = function() return DB()[always] end,
				setAlways = function(value)
					DB()[always] = value
					again()
				end,
				alwaysTip = alwaysTip, apply = again, tip = tip } }, "Shoulder Cam")
	end
	local card = P.Card()
	talk = card:Line(L["NPCs you talk to"], { opens = true, value = function()
		return WhenWords(ns.SHOULDER_TALK_ROW, "shoulderCamTalkTurnAlways")
	end, switch = { key = "shoulderCamTalkTurn", label = L["Turn to NPCs you talk to"],
		tip = L["The camera turns toward the NPC you talk to while their window is open."] } })
	When(talk.sub, ns.SHOULDER_TALK_ROW, L["Turn to NPCs you talk to"], L["Where the camera turns toward who you talk to."],
		"shoulderCamTalkTurnAlways", L["Turns to who you talk to everywhere, so the other columns don't matter."], link.talkAgain)
	talk.sub:Line(L["Turn"], { slider = T.Slider("shoulderCamTalkIn", 0.5, 4, 0.5, Sec,
		L["How long the turn toward who you talk to takes as the window opens."]) })
	talk.sub:Line(L["Turn back"], { slider = T.Slider("shoulderCamTalkOut", 0.5, 4, 0.5, Sec,
		L["How long the camera takes to glide back over your shoulder after you close the window."]) })
	talk.sub:Line(L["Clear target on Esc"], { switch = { key = "shoulderCamEscTarget",
		tip = L["Escape clears your target and closes an NPC's window in one press."] } })
	if ns.isDev then -- (Dev copy only, a test: MultiQuestFix.lua.)
		talk.sub:Line(L["Multi Quest fix"], { switch = { key = "shoulderCamMultiQuestFix",
			tip = L["Dev test: at a quest giver with more quests, Accept clears your target first."] } })
	end
	enemy = card:Line(L["Enemies you target"], { opens = true, value = function()
		return WhenWords(ns.SHOULDER_TURN_ROW, "shoulderCamTargetTurnAlways")
	end, switch = { key = "shoulderCamTargetTurn", label = L["Turn to enemy"],
		tip = L["The camera turns slowly toward the enemy you target."] } })
	When(enemy.sub, ns.SHOULDER_TURN_ROW, L["Turn to enemy"], L["Where the camera turns toward your target."],
		"shoulderCamTargetTurnAlways", L["Turns to your target everywhere, in fights too."], link.turnAgain)
	enemy.sub:Line(L["Turn"], { slider = T.Slider("shoulderCamTalkTime", 0.5, 4, 0.5, Sec,
		L["How long the turn toward your target takes."]) })
	enemy.sub:Line(L["Turn back"], { slider = T.Slider("shoulderCamTargetBack", 0.5, 4, 0.5, Sec,
		L["How long the camera takes to glide back after you clear your target."]) })
	enemy.sub:Line(L["Glide back when you clear your target"], { switch = { key = "shoulderCamSoftGlide",
		tip = L["Glides back instead of snapping when you clear your target, briefly using soft enemy targeting."] } })
	local follow = enemy.sub:Line(L["Follow HUD moves with the turn"], {
		switch = { key = "shoulderCamTargetFollow",
			tip = L["The frames ticked under Follow HUD slide along as the camera turns to your target."],
			set = function(value)
				DB().shoulderCamTargetFollow = value
				ns.ShoulderUpdateFollow()
			end } })
	-- (Only with Follow HUD on: off, there's nothing to move, and it says so.)
	local why = CreateFrame("Frame", nil, follow)
	why:SetSize(1, 1)
	why:SetPoint("RIGHT", follow.switch, "LEFT", -10, 0)
	why.words = why:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	why.words:SetPoint("RIGHT")
	why.words:SetText(L["Needs Follow HUD on"])
	why.words.searchSkip = true
	function why:Refresh()
		local on = DB().shoulderCamFrames and true or false
		self:SetShown(not on)
		follow.switch:SetAlpha(on and 1 or 0.45)
	end
	kit.AddControl(why)
	for _, row in ipairs({ talk, enemy }) do -- (their words left, clear of the switch and of a long name)
		row.value:ClearAllPoints()
		row.value:SetPoint("LEFT", row, "LEFT", 236, 0)
		row.value:SetWidth(row:GetWidth() - 326)
		row.value:SetJustifyH("LEFT")
		P.Fit(row.text, 212) -- (its name ends before them)
		row.value:SetWordWrap(false)
	end
	kit.GreyUnless(follow.switch, function(db) return db.shoulderCamFrames and db.shoulderCamTargetTurn end)
	P.Done("Turning")
	-- (A line opened: its own turn plays. The shared click opens it first.)
	for _, row in ipairs({ talk, enemy }) do
		row:HookScript("OnClick", function(self) if self.list.open == self then T.Ask() end end)
	end
	T.talk, T.enemy, T.follow, T.Pick = talk, enemy, follow, function(id)
		local row = id == "talk" and talk or id == "enemy" and enemy or nil
		if row then P.Open(row, true) elseif card.open then P.Open(card.open, false) end
	end
	ns.controlsPage.turning = T
	-- (Follow HUD's own test reads these.)
	ns.controlsPage.turnRow = { check = follow.switch, why = why }
end

-- Sway -----------------------------------------------------------------------------------------------
local function BuildSway(kit, page, link)
	local x, y = 0, 0
	local T
	T = Tab(kit, page, { host = page.hosts[page.HEAD_SWAY_TAB], key = ns.HEAD_SWAY_TAB_KEY, id = "sway", people = true,
		name = L["Head Sway"], tip = L["Plays a few steps, then standing still, as you've set it."],
		changed = link.swayChanged,
		seconds = function() return 7 end,
		begin = function() x, y = 0, 0 end,
		-- (Four seconds of steps, three standing: the view goes after your head as far and as softly as the sliders say.)
		draw = function(view, t, dt)
			if not t then
				view.Put(0, 0)
				view.You(0, 0, 128)
				return
			end
			local walk = t < 4
			local headX = walk and 5 * math.sin(t * 6) or 3 * math.sin(t * 1.5)
			local headY = walk and -7 * math.abs(math.sin(t * 6)) or -2.5 * math.sin(t * 2)
			local reach = math.min(1, Num("headSwayRange") / 10) -- (as seen from ten yards)
			local share = Num("headSwayStrength") * Num(walk and "headSwayMoving" or "headSwayStanding") * reach
			local dead = Num("headSwayDeadZone") * 10
			local function Past(v) return math.abs(v) < dead and 0 or v - (v < 0 and -dead or dead) end
			local soft = 1 - math.exp(-dt * Num(walk and "headSwayMovingDamp" or "headSwayStandingDamp"))
			x, y = x + (Past(headX) * share - x) * soft, y + (Past(headY) * share - y) * soft
			view.Put(x, -y)
			view.You(headX - x, headY - y, 128)
			return walk and L["Walking"] or L["Standing still"]
		end,
		-- (On, but not writing anything: who has it, or what it waits for.)
		still = function()
			if not ns.PageSetting(ns.HEAD_SWAY_TAB_KEY) then return nil end
			if not ns.db.shoulderCamNoticed then return L["Waits for the Shoulder Cam's notice"] end
			if ns.HeadSwayWanted() == "dynamiccam" then return L["DynamicCam in charge"] end
		end })
	local P = T.P
	local function Line(list, label, key, least, most, step, fmt, tip)
		list:Line(label, { slider = T.Slider(key, least, most, step, fmt, tip) })
	end
	local card = P.Card()
	Line(card, L["Strength"], "headSwayStrength", 0, 5, 0.1, "%.1f",
		L["How strongly the camera follows your head. The game's own strong setting is 2."])
	Line(card, L["While moving"], "headSwayMoving", 0, 1, 0.05, Percent,
		L["How much of your head's movement the camera follows while you walk or run."])
	Line(card, L["Standing still"], "headSwayStanding", 0, 1, 0.05, Percent, L["How much it follows while you stand still."])
	local more = P.More()
	Line(more, L["Up to"], "headSwayRange", 0, 50, 1, L["%d yards"], L["Zoomed out past this many yards, it follows your head less."])
	Line(more, L["Dead zone"], "headSwayDeadZone", 0, 0.5, 0.005, "%.3f", L["Small head movements inside this are ignored."])
	Line(more, L["Catch up, moving"], "headSwayMovingDamp", 1, 20, 1, Whole,
		L["How quickly the camera catches up with your head while you move. Lower is softer."])
	Line(more, L["Catch up, standing"], "headSwayStandingDamp", 1, 20, 1, Whole,
		L["How quickly it catches up while you stand still. Lower is softer."])
	Line(more, L["Catch up, first person"], "headSwayFirstDamp", 1, 20, 1, Whole,
		L["How quickly it catches up zoomed all the way in. Lower is softer."])

	-- The game takes them at a reload only: while one's owed, a button on the picture and a gold dot on the tab's name.
	local reload = CreateFrame("Button", nil, T.picture, "UIPanelButtonTemplate")
	reload:SetHeight(24)
	reload:SetText(L["Reload to apply"])
	reload:SetWidth(math.max(130, math.ceil(reload:GetTextWidth() or 0) + 30))
	reload:SetPoint("BOTTOMRIGHT", T.picture, "BOTTOMRIGHT", -12, 12)
	reload:SetFrameLevel(T.picture.fx:GetFrameLevel() + 30)
	kit.Tooltip(reload, L["The game takes Head Sway's settings as it loads."])
	-- (Our one box, every reason in it: on Forever only its secure button can reload.)
	reload:SetScript("OnClick", function()
		ns.CheckHeadSwayReload()
		ns.AskModulesReload()
	end)
	reload:Hide()
	local name = page.tabs[page.HEAD_SWAY_TAB]
	local dot = name:CreateTexture(nil, "OVERLAY")
	dot:SetSize(5, 5)
	dot:SetPoint("TOPRIGHT", name, "TOPRIGHT", -3, -3)
	dot:SetColorTexture(1, 0.82, 0, 1)
	dot:Hide()
	link.swayOwed(function(owed)
		reload:SetShown(owed and true or false)
		dot:SetShown(owed and true or false)
		T.picture.Paint() -- (the notice accepted: its word gone)
	end)
	P.Done("Head Sway")
	page.hosts[page.HEAD_SWAY_TAB]:HookScript("OnShow", function() ns.CheckHeadSwayReload() end)
	ns.CheckHeadSwayReload()
	T.button, T.dot = reload, dot
	ns.headSwayTab = T
end

-- Mouse ----------------------------------------------------------------------------------------------
local MOVE, STAY = 1.1, 0.7 -- (the view turning from one to the next, and resting on it)
local function BuildMouse(kit, page)
	local STOPS = { FOE, 0, FRIEND, FOE }
	local pointer, effect
	local T
	-- What a click would do there, for the chip.
	local WORDS = {
		left = { enemy = L["Left click: Attack"], friend = L["Left click: Talk"] },
		pad = { enemy = L["Right click: Attack"], friend = L["Right click: Talk"] },
	}
	local function Says(kind)
		local words = WORDS[ns.MouseLookMode()]
		return words and kind and words[kind] or nil
	end
	T = Tab(kit, page, { host = page.hosts[page.MOUSE_LOOK_TAB], key = ns.MOUSE_LOOK_TAB_KEY, id = "mouse", people = true,
		name = L["Mouse Look"], tip = L["Plays the mouse turning the view, the pointer staying in the middle."],
		changed = function() ns.MouseLookApply() end,
		seconds = function() return 3 * (MOVE + STAY) end,
		made = function(picture)
			pointer = MakePointer(picture)
			local layer = CreateFrame("Frame", nil, picture.fx)
			layer:SetAllPoints()
			layer:SetFrameLevel(picture.fx:GetFrameLevel() + 7) -- (over the place and who's in it, under the cursor)
			effect = ns.MakeLookEffect(layer)
			picture.effect = effect
		end,
		still = function() return ns.PageSetting(ns.MOUSE_LOOK_TAB_KEY) and Says("enemy") or nil end,
		draw = function(view, t)
			local pan = FOE
			if t then
				local i = math.min(3, math.floor(t / (MOVE + STAY)) + 1)
				pan = STOPS[i] + (STOPS[i + 1] - STOPS[i]) * Ease((t - (i - 1) * (MOVE + STAY)) / MOVE)
			end
			view.Put(pan, 0)
			view.You(0, 62, 128)
			local kind = DB().mouseLookEffect
			local strength = ns.MOUSE_LOOK_EFFECTS[kind]
			effect.Draw(kind, strength and Num(strength) or 0, 1, W, H)
			return Says(pointer.At(pan))
		end })
	local P = T.P
	local card = P.Card()
	-- (The same binding as the Keybinds page's row: set in either, both show it.)
	local key = card:Line(L["Key"], { at = true, button = function(row)
		local keys = CreateFrame("Frame", nil, row)
		keys:SetSize(288, 22)
		keys:SetPoint("LEFT", row, "LEFT", 236, 0)
		keys:SetFrameLevel(row:GetFrameLevel() + 2)
		for i = 1, 2 do
			local button = kit.CreateKeybindButton(keys, "CINEMATIC_MOUSELOOK", i)
			button:SetPoint("LEFT", keys, "LEFT", (i - 1) * 148, 0)
			button:SetFrameLevel(keys:GetFrameLevel() + 1)
			keys[i] = button
		end
		keys.Wanted = function() return true end
		return keys
	end })
	key:EnableMouse(true)
	kit.Tooltip(key, L["Turns the camera with the mouse, with no button held. Press the key again to get the cursor back."])
	local function Clicks() return ns.MouseLookMode() ~= "off" end
	local function Pad() return ns.MouseLookMode() == "pad" end
	local clicks = card:Line(L["Clicks"], { picks = { key = "mouseLookClicks", choices = {
		{ "off", L["Off"], L["No cursor, and the left button does nothing while Mouse Look is on."] },
		{ "left", L["Left"], L["A left click talks, loots, uses or attacks what the cursor is on, and with Shift targets it."] },
		{ "pad", L["Gamepad"], L["A right click talks, loots, uses or attacks what the cursor is on. A left click targets it."] } } } })
	local height = card:Line(L["Cursor height"], { when = Clicks, slider = { key = "mouseLookHeight",
		get = function() return ns.MouseLookHeight() end, set = function(value) DB().mouseLookHeight = value end,
		min = 35, max = 75, step = 1, scale = 100, fmt = "%d%%",
		tip = L["How high on the screen the cursor stands while Mouse Look is on."] } })
	local picks = card:Line(L["Screen effect"], { picks = { key = "mouseLookEffect",
		tip = L["On the screen while Mouse Look is on."], choices = {
			{ "none", L["None"] }, { "vignette", L["Vignette"] }, { "bars", L["Letterbox"] }, { "haze", L["Haze"] },
			{ "glow", L["Glow"] } } } })
	local strengths = {}
	for _, each in ipairs({ { "vignette", L["Darkens the edges of the screen."] },
		{ "bars", L["How tall the black bars at the top and bottom are."] },
		{ "haze", L["A light haze around the edges of the screen."] },
		{ "glow", L["A warm firelight glow, brightest low on the screen."] } }) do
		local kind = each[1]
		strengths[kind] = card:Line(L["Strength"], { when = function() return DB().mouseLookEffect == kind end,
			slider = { key = ns.MOUSE_LOOK_EFFECTS[kind], min = 5, max = 100, step = 5, scale = 100, fmt = "%d%%", tip = each[2] } })
	end
	local more = P.More()
	local size = more:Line(L["Cursor size"], { when = Clicks, picks = { key = "mouseLookBig",
		tip = L["The game's cursor while Mouse Look is on."],
		choices = { { false, L["Normal"] }, { true, L["Large"] } } } })
	local aim = more:Line(L["Aim help"], { when = Pad, switch = { key = "mouseLookAim",
		tip = L["With the cursor on nothing or on a nameplate, your clicks go to what's in front of you: someone to talk " ..
		"to, something to loot or use, an enemy. The cursor shows which."] } })
	more:Line(L["Stay on after a right click"], { when = function() return not Pad() end, switch = { key = "mouseLookComeBack",
		tip = L["Mouse Look stays on when you right-click. Off: a right click turns it off and brings the cursor back."] } })
	more:Line(L["Let go for windows, chat and ground spells"], { switch = { key = "mouseLookLetGo",
		tip = L["The cursor comes back while a window, a menu, a popup or your bags are open, you type, or a spell waits " ..
		"for its spot on the ground, and goes again after."] } })
	P.Done("Mouse Look")
	T.first, T.second, T.keyLine, T.pointer = key.button[1], key.button[2], key, pointer
	T.clicks, T.height, T.effect, T.strengths, T.size, T.aim = clicks, height, picks, strengths, size, aim
	ns.mouseLookTab = T
end

-- Wheel ----------------------------------------------------------------------------------------------
-- The picture's own zoom, by the zoom keys' sums (Core.lua's Notch and ActionNotch): zoom, the yards it's at; to and
-- left, where it's headed and the seconds until it's there.
local function MakeZoom()
	local Z = { yards = 10, to = 10, left = 0, at = -1000, out = nil, now = 0 }
	function Z.Stop(i)
		local stop = ns.WHEEL_ZOOM_STOPS[i]
		return stop.at or math.min(tonumber(stop.key and DB()[stop.key]) or FarYards(), FarYards())
	end
	function Z.Notch(out)
		local db, now, quick = DB(), Z.yards, Z.out == out and Z.now - Z.at < 0.25
		if db.wheelZoomAction then
			if Z.out == out and Z.now - Z.at < Num("wheelZoomPause") then return end
			local goal
			for i, stop in ipairs(ns.WHEEL_ZOOM_STOPS) do
				if db[stop.skip] ~= true then
					local d = Z.Stop(i)
					if out and d > now + 0.5 then
						goal = d
						break
					end
					if not out and d < now - 0.5 then goal = d end
				end
			end
			if not goal then return end
			Z.to, Z.left = goal, 0.6 / Clamp(Num("wheelZoomActionSpeed"), 1, 5)
		else
			local add = Num("wheelZoomStep")
			if add <= 0 then add = 1 end
			local from = Z.left > 0 and Z.out == out and Z.to or now
			if quick and db.wheelZoomFast ~= false then add = add + Num("wheelZoomFastStep") end
			local speed = Num("wheelZoomRate")
			if quick and speed > 1 then add = add + from * 0.1 * (math.min(speed, 5) - 1) end
			local glide = Num("wheelZoomGlide")
			Z.to, Z.left = Clamp(from + (out and add or -add), 0, FarYards()), glide > 0 and glide or 0.08
		end
		Z.out, Z.at = out, Z.now
	end
	-- dt seconds on; true: it's there.
	function Z.Step(dt)
		Z.now = Z.now + dt
		if Z.left <= 0 then return true end
		local d = math.min(dt, Z.left)
		Z.yards = Z.yards + (Z.to - Z.yards) * d / Z.left
		Z.left = Z.left - d
		if Z.left < 1e-4 then Z.yards, Z.left = Z.to, 0 end
		return Z.left <= 0
	end
	function Z.Set(yards) Z.yards, Z.to, Z.left = yards, yards, 0 end
	return Z
end
-- Action's stops, a line of dots to drag and click. at(): the yards the ring goes by.
local function MakeStops(list, kit, On, Yards, At, Moved)
	local LEFT, SPAN, ROOM, Y = 48, 448, 62, 28
	local STOP_WORDS = { L["First person"], L["Behind"], L["Medium"], L["Far"], L["Max"] }
	local stops = ns.WHEEL_ZOOM_STOPS
	local line = CreateFrame("Frame", nil, list.host)
	line:SetSize(W - 8, 76)
	line.fit = function() return 76 end
	local function Disc(parent, size, r, g, b, layer)
		local disc = parent:CreateTexture(nil, layer or "ARTWORK")
		disc:SetTexture(ns.HELP_DISC)
		disc:SetSize(size, size)
		disc:SetVertexColor(r, g, b)
		return disc
	end
	local rail = line:CreateTexture(nil, "BACKGROUND", nil, 1)
	rail:SetColorTexture(0.3, 0.3, 0.32)
	rail:SetSize(SPAN, 3)
	rail:SetPoint("LEFT", line, "TOPLEFT", LEFT, -Y)
	local dots, held, lit = {}, nil, nil -- (lit: the stop the camera is on, its ring gold)
	local xs = {}
	local function Lay()
		local far, db = FarYards(), DB()
		for i = 1, #stops do xs[i] = LEFT + math.sqrt(math.max(0, Yards(i)) / far) * SPAN end
		for i = #stops - 1, 2, -1 do xs[i] = math.min(xs[i], xs[i + 1] - ROOM) end -- (never on top of each other)
		for i, dot in ipairs(dots) do
			local on = db[stops[i].skip] ~= true
			dot:ClearAllPoints()
			dot:SetPoint("CENTER", line, "TOPLEFT", xs[i], -Y)
			if i == lit and on then
				dot.ring:SetVertexColor(1, 0.82, 0)
			else
				dot.ring:SetVertexColor(on and 0.9 or 0.36, on and 0.9 or 0.36, on and 0.9 or 0.38)
			end
			dot.hole:SetShown(not on)
			dot.name:SetFontObject(on and "GameFontHighlightSmall" or "GameFontDisableSmall")
			dot.yards:SetText(stops[i].key and L["%d yd"]:format(math.floor(Yards(i) + 0.5)) or "")
		end
	end
	local function Drag(dot)
		local cursor = GetCursorPosition() / line:GetEffectiveScale() - (line:GetLeft() or 0)
		if not held.moved and math.abs(cursor - held.x) < 4 then return end
		held.moved = true
		local i, db = dot.index, DB()
		local key, skip = stops[i].key, stops[i].skip
		if not key then return end
		local share = Clamp((cursor - LEFT) / SPAN, 0, 1)
		local low = math.floor(Yards(i - 1)) + 1
		local high = math.max(low, math.ceil(Yards(i + 1)) - 1)
		local yards = Clamp(math.floor(share * share * FarYards() + 0.5), low, high)
		if yards == db[key] and db[skip] ~= true then return end
		db[key], db[skip] = yards, false
		held.sent = ns.WheelZoomShow(yards, held.sent)
		Moved(yards)
		Lay()
	end
	local function Let(dot)
		if not held then return end
		local moved = held.moved
		held = nil
		dot:SetScript("OnUpdate", nil)
		if not moved and On() then
			local skip = stops[dot.index].skip
			DB()[skip] = DB()[skip] ~= true
		end
		Lay()
	end
	for i = 1, #stops do
		local dot = CreateFrame("Button", nil, line)
		dot:SetSize(28, 28)
		dot.index = i
		dot.ring = Disc(dot, 18, 1, 1, 1)
		dot.ring:SetPoint("CENTER")
		dot.hole = Disc(dot, 12, 0.08, 0.08, 0.1, "OVERLAY")
		dot.hole:SetPoint("CENTER")
		-- (The words on the line, not the little button: on it they were cut.)
		dot.name = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		dot.name:SetPoint("TOP", dot, "CENTER", 0, -13)
		dot.name:SetText(STOP_WORDS[i])
		dot.name.searchSkip = true
		dot.yards = line:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		dot.yards:SetPoint("TOP", dot.name, "BOTTOM", 0, -2)
		dot.yards.searchSkip = true
		dot:SetScript("OnMouseDown", function(self, button)
			if button ~= "LeftButton" or not On() then return end
			held = { x = GetCursorPosition() / line:GetEffectiveScale() - (line:GetLeft() or 0) }
			self:SetScript("OnUpdate", Drag)
		end)
		dot:SetScript("OnMouseUp", Let)
		dot:SetScript("OnHide", function(self)
			held = nil
			self:SetScript("OnUpdate", nil)
		end)
		kit.Tooltip(dot, stops[i].key and L["Drag to set how far this stop is. Click to turn it off or on."]
			or L["Click to turn this stop off or on."])
		dots[i] = dot
	end
	-- (The dot the camera is on turns gold; the dots are redone only when that changes.)
	function line.Look()
		local now
		for i = 1, #stops do
			if math.abs(At() - Yards(i)) < 0.5 then
				now = i
				break
			end
		end
		if now ~= lit then
			lit = now
			Lay()
		end
	end
	line.dots, line.settingKey = dots, stops[2].key
	line.searchLabel, line.searchAlways = L["Stops"], true
	line.searchEdges = { top = line, bottom = line, left = line, right = line }
	for _, stop in ipairs(stops) do
		kit.RecordKey(list.page, stop.skip)
		if stop.key then kit.RecordKey(list.page, stop.key) end
	end
	line.Refresh = Lay
	kit.AddControl(line)
	return line
end
local function BuildWheel(kit, page)
	local host = page.hosts[page.WHEEL_ZOOM_TAB]
	-- (With DynamicCam loaded the wheel goes to its zoom, so nothing here does anything: grey, the chip saying whose it is.)
	local function Aside() return ns.FeatureYieldedTo and ns.FeatureYieldedTo("shoulderCam") or nil end
	local function On() return ns.PageSetting(ns.WHEEL_ZOOM_TAB_KEY) == true and not Aside() end
	local function Action() return DB().wheelZoomAction and true or false end
	local function Smooth() return not Action() end
	local Z = MakeZoom()
	local line, tried -- (tried: the camera's yards as you scrolled over the picture, which keeps yours till the camera moves)
	local seen, script, step = nil, {}, 1 -- (script: seconds in, then the notch: true out)
	local function Words()
		return Z.yards < 0.5 and L["First person"] or L["%.1f yards"]:format(Z.yards)
	end
	local T
	T = Tab(kit, page, { host = host, key = ns.WHEEL_ZOOM_TAB_KEY, id = "wheel", on = On,
		name = L["Wheel Zoom"], tip = L["Plays the wheel as you've set it. Scroll over the picture to try it yourself."],
		seconds = function() return Action() and 1.6 + 6 * (Num("wheelZoomPause") + 0.25) or 4.2 end,
		begin = function()
			wipe(script)
			step, tried = 1, nil
			Z.Set(10)
			Z.out = nil
			if Action() then
				for i = 1, 7 do script[i] = 0.3 + (i - 1) * (Num("wheelZoomPause") + 0.25) end
			else
				for i = 1, 4 do script[i] = 0.3 + (i - 1) * 0.45 end
				for i = 1, 6 do script[4 + i] = 2.4 + (i - 1) * 0.07 end
			end
		end,
		draw = function(view, t, dt)
			if t then
				while script[step] and t >= script[step] do
					Z.Notch(step > (Action() and 2 or 4) and step ~= (Action() and 7 or 0))
					step = step + 1
				end
				Z.Step(dt)
			end
			view.Zoom(Z.yards)
			if line and line:IsShown() then line.Look() end
			return Words(), t and not script[step] and Z.left <= 0 and t > 1
		end,
		still = function()
			local who = Aside()
			if who then return L["%s in charge"]:format(who) end
			if On() then return Words() end
		end })
	local P = T.P
	local card = P.Card()
	card.page = host
	local zoom = card:Line(L["Zoom"], { picks = { key = "wheelZoomAction", choices = {
		{ false, L["Smooth"], L["Every notch of the wheel zooms a little."] },
		{ true, L["Action"], L["A scroll goes to the next stop, and the one after waits."] } },
		changed = function()
			P.moreOpen = nil
			T.Ask()
		end } })
	line = MakeStops(card, kit, On, Z.Stop, function() return Z.yards end, function(yards)
		T.picture.Stop()
		tried = nil
		Z.Set(yards)
		T.picture.Paint()
	end)
	line.when = Action
	card:Part(line)
	local function Row(list, when, label, how) return list:Line(label, { when = when, slider = how }) end
	Row(card, Action, L["Pause"], T.Slider("wheelZoomPause", 0.1, 5, 0.1, Sec,
		L["How long before another scroll the same way moves on again."]))
	-- (Every slider here reaches Off at its least: Each notch the game's own 1 yard, Glide the game's own zoom, Camera
	-- speed the game's own speed, Extra each notch none.)
	local function YardsOff(value) return value <= 0 and L["Off"] or L["%.1f yards"]:format(value) end
	Row(card, Smooth, L["Each notch"], T.Slider("wheelZoomStep", 0, 10, 0.5, YardsOff,
		L["How far one notch of the mouse wheel zooms. At Off, the game's own 1 yard."]))
	Row(card, Smooth, L["Glide"], T.Slider("wheelZoomGlide", 0, 1, 0.05, function(value)
		return value <= 0 and L["Off"] or L["%.2f sec"]:format(value)
	end, L["How long the camera takes to glide to each notch. At Off, the game's own zoom."]))
	local fast = card:Line(L["Faster when you scroll fast"], { when = Smooth, opens = true, switch = { key = "wheelZoomFast",
		tip = L["A notch soon after the last one goes further."] } })
	fast.sub:Line(L["Extra each notch"], { slider = T.Slider("wheelZoomFastStep", 0, 10, 0.5, YardsOff,
		L["How much further each notch goes when you scroll fast. At Off, none."]) })
	local more = P.More()
	Row(more, Smooth, L["Camera speed"], T.Slider("wheelZoomRate", 0, 5, 0.1, function(value)
		return value <= 1 and L["Off"] or L["%.1fx"]:format(value)
	end, L["Higher zooms farther and faster when you scroll quickly. A single scroll stays fine. At Off (1 or less), the game's own."]))
	Row(more, Action, L["Camera speed"], T.Slider("wheelZoomActionSpeed", 1, 5, 0.5, function(value)
		return L["%.1fx"]:format(value)
	end, L["How fast the camera gets to the next stop."]))
	for _, control in pairs(P.controls) do kit.GreyUnless(control, On) end

	-- (Scroll over the picture: the zoom as you've set it, tried there. Off, the page scrolls.)
	local mover = CreateFrame("Frame", nil, T.picture)
	mover:Hide()
	local picture = T.picture
	picture:EnableMouseWheel(true)
	picture:SetScript("OnMouseWheel", function(_, delta)
		if not On() then
			local scroll = page.canvas.scroll
			return scroll:GetScript("OnMouseWheel")(scroll, delta)
		end
		if picture.Playing() then
			if ns.ShowMeRunning("controls_wheel") then ns.StopShowMe() end
			picture.Stop()
		end
		tried = seen or 0
		Z.Notch(delta < 0)
		mover:Show()
	end)
	-- At rest it shows where your camera is, so the gold stop is the one you're at.
	local since = 0
	local watch = CreateFrame("Frame", nil, picture)
	ns.SetOnUpdate(watch, function(_, elapsed)
		since = since + elapsed
		if since < 0.1 then return end
		since = 0
		local yards = GetCameraZoom()
		if type(yards) ~= "number" then return end
		local moved = not seen or math.abs(yards - seen) > 0.05
		if moved then seen = yards end
		if tried and math.abs(yards - tried) > 0.5 then tried = nil end
		if picture.Playing() or tried or mover:IsShown() then return end
		if math.abs(Z.yards - yards) > 0.05 then
			Z.to, Z.left = yards, 0.2
			mover:Show()
		end
	end, function() watch:Hide() end)
	ns.SetOnUpdate(mover, function(self, elapsed)
		if picture.Playing() then return self:Hide() end
		local there = Z.Step(math.min(0.05, elapsed))
		picture.Paint()
		-- (The clock runs on for the time between notches.)
		if there and Z.now - Z.at > 0.3 and (not Action() or Z.now - Z.at > Num("wheelZoomPause")) then self:Hide() end
	end, function() mover:Hide() end)
	host:HookScript("OnShow", function() tried, seen, since = nil, nil, 1 end)
	P.Done("Wheel Zoom")
	local c = P.controls
	T.step, T.glide, T.rate, T.fast, T.extra = c.wheelZoomStep, c.wheelZoomGlide, c.wheelZoomRate, c.wheelZoomFast, c.wheelZoomFastStep
	T.pause, T.speed, T.pick, T.line, T.zoom, T.watch, T.mover, T.zoomLine = c.wheelZoomPause, c.wheelZoomActionSpeed,
		c.wheelZoomAction, line, Z, watch, mover, zoom
	ns.wheelZoomTab = T
end

-- page: ns.controlsPage, with its canvas, content, hosts and tabs. link: what ShoulderCam.lua keeps to itself: { talkAgain,
-- turnAgain = the turns' rules read again, swayChanged = a Head Sway setting changed, swayOwed(fn) = fn(owed) at each check }.
function ns.BuildControlsTabs(kit, page, link)
	BuildTurning(kit, page, link)
	BuildSway(kit, page, link)
	BuildMouse(kit, page)
	BuildWheel(kit, page)
end
end) -- (ns.Module "cameras")
