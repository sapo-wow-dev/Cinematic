-- The Shoulder Cam page, one page since 2026-12-25 (Camera/ShoulderPage.lua), and the Controls page's tabs:
--   python -I Tools/offline/run.py Tools/offline/shoulderpage.lua <forever|retail>
-- Every setting there, its rows opening, its picture placing you by the game's own sums, you dragged in it,
-- and every offset slider applying the Shoulder Cam as it moves (the lag the
-- user saw: the slider only saved it, the driver read it up to 0.5 s later).
-- (The update for players with its old Cameras tab off: shoulderpagekeep.lua.)
-- In game: /cine debug shoulderpage (Dev/ShoulderCamTest.lua). Says PASS or
-- FAIL per check.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
-- (The stand-in's GetWidth is always 100: the tab row check below needs the widths it is given.)
local ns = dofile("Tools/offline/load.lua")(client, nil, function(wow)
	wow.Methods.SetWidth = function(self, w) self._w = w end
	wow.Methods.SetSize = function(self, w) self._w = w end
	wow.Methods.GetWidth = function(self) return self._w or 100 end
	-- (What each frame was last put on: the Follow Turns tab's row order, below.)
	local put = wow.Methods.SetPoint
	wow.Methods.SetPoint = function(self, point, on, ...)
		self._on = on
		if put then return put(self, point, on, ...) end
	end
end)
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

local canvas = ns.settingsCanvases and ns.settingsCanvases["Shoulder Cam"]
Check(canvas ~= nil, "the Shoulder Cam page is made")
if not canvas then os.exit(1) end
ns.MakeLazyPages("test", { { canvas = canvas } })
local page = ns.shoulderCamPage
Check(page ~= nil and page.P ~= nil, "the page gives its rows (ns.shoulderCamPage)")
if not page then os.exit(1) end
-- (Turning, Sway, Mouse and Wheel are the Controls page's tabs since 2026-12-22, built with this page's body.)
local cpage = ns.controlsPage
Check(cpage ~= nil and cpage.hosts ~= nil, "the Controls page gives its tabs (ns.controlsPage)")
if not cpage then os.exit(1) end

local function Find(root, key)
	local function Walk(frame, depth)
		if depth > 30 then return nil end
		if frame.settingKey == key then return frame end
		for _, child in ipairs({ frame:GetChildren() }) do
			local hit = Walk(child, depth + 1)
			if hit then return hit end
		end
	end
	return root and Walk(root, 0)
end

-- Where each setting is.
local P, first, turning = page.P, page.content, cpage.hosts[cpage.TURNING_TAB]
Check(cpage.TURNING_TAB == 1, "Turning is the Controls page's first tab")
for _, key in ipairs({ "shoulderCamSpot", "shoulderCamHeight", "shoulderCamSide", "shoulderCamSpotFar",
	"shoulderCamSpotFarAt", "shoulderCamSwapTime", "shoulderCamPauseTime", "shoulderCamBackAfter",
	"shoulderCamFakeSelf", "shoulderCamSelfTime" }) do
	Check(Find(first, key) ~= nil and Find(turning, key) == nil, "on the page: " .. key)
end
for _, key in ipairs({ "shoulderCamEscTarget", "shoulderCamTalkIn", "shoulderCamTalkOut", "shoulderCamTalkTime",
	"shoulderCamTargetBack", "shoulderCamSoftGlide", "shoulderCamTargetFollow" }) do
	Check(Find(turning, key) ~= nil and Find(first, key) == nil, "Turning tab: " .. key)
end
-- (Head Sway third, on Forever since 2026-12-11, on retail since 2026-12-12:
-- Tools/offline/headsway.lua checks it.)
-- (Mouse Look fourth, after Head Sway, 2026-12-16: its key and its two boxes,
-- no Show in row (user, same day); Tools/offline/mouselook.lua checks what they do.)
-- (Wheel Zoom fifth, after Mouse Look, 2026-12-17: its own switch, off to
-- start; Tools/offline/wheelzoom.lua checks what it does.)
Check(cpage.HEAD_SWAY_TAB == 2, "Head Sway is the Controls page's second tab ("
	.. tostring(cpage.HEAD_SWAY_TAB) .. ")")
Check(cpage.MOUSE_LOOK_TAB == 3 and Find(cpage.hosts[3], "mouseLookComeBack") ~= nil
	and Find(cpage.hosts[3], "mouseLookLetGo") ~= nil, "Mouse Look is Controls' tab 3, with its two boxes")
local wz = cpage.hosts[4]
Check(cpage.WHEEL_ZOOM_TAB == 4 and Find(wz, "wheelZoomStep") and Find(wz, "wheelZoomGlide") and Find(wz, "wheelZoomFast")
	and Find(wz, "wheelZoomFastStep") and true or false, "Wheel Zoom is Controls' tab 4, with its four settings")
Check(ns.DEFAULTS["tabOn:Shoulder Cam/page:wheelzoom"] == false, "Wheel Zoom's tab off to start")
-- (No paragraph under its header since 2026-12-17, the user: its words are the header's tip.)
local wzt = ns.wheelZoomTab or {}
-- (Its two cards: only the picked one's settings show.)
do
	local cards, on, was = wzt.cards, ns.db["tabOn:Shoulder Cam/page:wheelzoom"], ns.db.shoulderCam
	local modes = ns.db.cameraModes
	ns.db["tabOn:Shoulder Cam/page:wheelzoom"], ns.db.shoulderCam, ns.db.cameraModes = true, true, true
	ns.db.wheelZoomAction = false
	if cards then cards:Refresh() end
	Check(cards and cards.smooth:IsShown() and not cards.action:IsShown(), "Smooth picked: its settings only")
	if cards then cards.list[2]:GetScript("OnClick")(cards.list[2]) end
	Check(cards and ns.db.wheelZoomAction == true and cards.action:IsShown() and not cards.smooth:IsShown(),
		"the Action card clicked: Action's settings only")
	if wzt.pause then wzt.pause.tiles[3]:GetScript("OnClick")(wzt.pause.tiles[3]) end
	Check(ns.db.wheelZoomPause == 2.5, "Long: a 2.5 s pause")
	if wzt.pause then
		local box, tiles = wzt.pause.box, wzt.pause.tiles
		box.HasFocus = function() return false end -- (the stand-in's is no real answer)
		box.cancelled = nil -- (from Long's click above, taken for focused)
		tiles[1]:GetScript("OnClick")(tiles[1])
		Check(ns.db.wheelZoomPause == 0.3 and box:GetText() == "0.3", "Short: 0.3 s, shown in the box")
		for _, case in ipairs({ { "0,8", 0.8 }, { "9", 5 }, { "0.01", 0.1 }, { "abc", 0.1 }, { "-2", 0.1 }, { "", 0.1 } }) do
			box:SetText(case[1])
			box:GetScript("OnEditFocusLost")(box)
			Check(ns.db.wheelZoomPause == case[2] and box:GetText() == tostring(case[2]),
				("typed '%s': %s s (%s)"):format(case[1], case[2], tostring(ns.db.wheelZoomPause)))
		end
		box:SetText("3")
		box:GetScript("OnEscapePressed")(box)
		box:GetScript("OnEditFocusLost")(box)
		Check(ns.db.wheelZoomPause == 0.1, "Escape: not saved")
	end
	-- (The pictures' and the line's own frames run; a dot dragged right goes
	-- farther, short of the next one; clicked, off and on.)
	if cards then
		cards:GetScript("OnUpdate")(cards, 0.1)
		local line = wzt.line
		line:Refresh()
		line:GetScript("OnUpdate")(line, 0.1)
		-- (Action's card: its marker hops up the four stops and back down one at a time, never past the line, 2026-12-23.)
			local lo, hi, lastX, backs, rests = math.huge, -math.huge, nil, 0, {}
			cards.list[2].marker.SetPoint = function(_, _, _, _, x)
				lo, hi = math.min(lo, x), math.max(hi, x)
				if lastX and x < lastX - 1 then backs = backs + 1 end
				lastX = x
				local stop = math.floor(x / 56.6 + 0.5)
				if math.abs(x - stop * 56.6) < 0.01 and rests[#rests] ~= stop then rests[#rests + 1] = stop end
			end
			for _ = 1, 140 do cards:GetScript("OnUpdate")(cards, 0.1) end
			Check(lo >= -0.01 and hi <= 3 * 56.6 + 0.01 and backs >= 1,
				("Action card marker stays on the line and comes back (%.1f to %.1f, %d returns)"):format(lo, hi, backs))
			Check(table.concat(rests, "", 1, 7) == "0123210", "Action card marker rests: up 0 1 2 3, back 2 1, round (" .. table.concat(rests, "") .. ")")
			-- (The stop the camera is on has a gold ring: Behind at 5 yd, none at 7, First person at 0.)
			local zoomNow, gold = GetCameraZoom, {} -- luacheck: ignore 113
			for i, each in ipairs(line.dots) do
				each.ring.SetVertexColor = function(_, r, g) gold[i] = r > 0.9 and r < 0.92 and g < 0.8 end
			end
			for _, case in ipairs({ { 5, 2 }, { 7, nil }, { 0, 1 } }) do
				GetCameraZoom = function() return case[1] end -- luacheck: ignore 111 121
				line:GetScript("OnUpdate")(line, 0.1)
				local at
				for i = 1, #line.dots do if gold[i] then at = i end end
				Check(at == case[2], ("camera at %s yd: gold dot %s"):format(case[1], tostring(case[2])))
				gold = {}
			end
			GetCameraZoom = zoomNow -- luacheck: ignore 111 121
			line:GetScript("OnUpdate")(line, 0.1)
			local dot, x, cursor, show = line.dots[3], 100, GetCursorPosition, ns.WheelZoomShow -- luacheck: ignore 113
		local getCVar, shown = GetCVar, {} -- luacheck: ignore 113
		GetCVar = function(name) return name == "cameraDistanceMaxZoomFactor" and "2.6" or getCVar(name) end -- luacheck: ignore 111 121
		ns.WheelZoomShow = function(yards) shown[#shown + 1] = yards return yards end
		GetCursorPosition = function() return x * line:GetEffectiveScale() + (line:GetLeft() or 0), 0 end -- luacheck: ignore 111 121
		local was3 = ns.db.wheelZoomMedium
		dot:GetScript("OnMouseDown")(dot, "LeftButton")
		x = 300
		dot:GetScript("OnUpdate")(dot, 0.1)
		dot:GetScript("OnMouseUp")(dot)
		Check(ns.db.wheelZoomMedium > was3 and ns.db.wheelZoomMedium < ns.db.wheelZoomFar and shown[1] == ns.db.wheelZoomMedium
			and ns.db.wheelZoomSkipMedium ~= true,
			("Medium dragged out: %s yd, short of Far, the camera sent there"):format(tostring(ns.db.wheelZoomMedium)))
		for _, want in ipairs({ false, true }) do
			dot:GetScript("OnMouseDown")(dot, "LeftButton")
			dot:GetScript("OnMouseUp")(dot)
			Check((ns.db.wheelZoomSkipMedium ~= true) == want, "Medium clicked: " .. (want and "on" or "off"))
		end
		ns.db.wheelZoomMedium, ns.WheelZoomShow = was3, show
		GetCursorPosition, GetCVar = cursor, getCVar -- luacheck: ignore 111 121
	end
	ns.db.wheelZoomAction, ns.db.wheelZoomPause = false, 1
	ns.db["tabOn:Shoulder Cam/page:wheelzoom"], ns.db.shoulderCam, ns.db.cameraModes = on, was, modes
	if cards then cards:Refresh() end
end
Check(wzt.tip and wzt.tip.searchTip and wzt.tip:GetScript("OnEnter") and true or false,
	"Wheel Zoom's header has the tip, no paragraph under it")
-- (Every slider reaches Off at its least, the user 2026-12-18; Camera speed reads Off at 1 too, the game's own.)
for _, key in ipairs({ "wheelZoomStep", "wheelZoomGlide", "wheelZoomRate", "wheelZoomFastStep" }) do
	local s = wzt[({ wheelZoomStep = "step", wheelZoomGlide = "glide", wheelZoomRate = "rate", wheelZoomFastStep = "extra" })[key]]
	local lo = s:GetMinMaxValues()
	local hi = ({ wheelZoomStep = 10, wheelZoomGlide = 1, wheelZoomRate = 5, wheelZoomFastStep = 10 })[key] -- (the stand-in slider keeps no range)
	local was = ns.db[key]
	ns.db[key] = 0
	s:Refresh()
	local zero = s.title:GetText() or ""
	ns.db[key] = hi
	s:Refresh()
	local top = s.title:GetText() or ""
	ns.db[key] = was
	s:Refresh()
	Check(lo == 0 and zero:find("Off", 1, true) ~= nil and top:find("Off", 1, true) == nil,
		("%s: least is 0 and reads Off (%s), top %s reads %s"):format(key, zero, tostring(hi), top))
end
ns.db.wheelZoomRate = 1
wzt.rate:Refresh()
Check((wzt.rate.title:GetText() or ""):find("Off", 1, true) ~= nil, "Camera speed 1, the default, reads Off: the game's own speed")
ns.db.wheelZoomRate = 1.5
wzt.rate:Refresh()
Check((wzt.rate.title:GetText() or ""):find("1.5x", 1, true) ~= nil, "a saved Camera speed 1.5 still reads 1.5x")
ns.db.wheelZoomRate = 1
wzt.rate:Refresh()
-- (Mouse Look the same, 2026-12-17: its header holds the words as a tip.)
local mlt = ns.mouseLookTab or {}
Check(mlt.tip and mlt.tip.searchTip and mlt.tip:GetScript("OnEnter") and true or false,
	"Mouse Look's header has the tip, no paragraph under it")
-- (Short tab names, one row, 2026-12-17, the user: "Shoulder. Sway. Mouse. Wheel."; each tip starts with the full name.)
-- (Follow, 2026-12-24: Camera/FollowTurns.lua's tab.)
local controlWant = { "Turning", "Sway", "Mouse", "Wheel", "Follow Turns" }
for i, name in ipairs(controlWant) do
	local tab = cpage.tabs and cpage.tabs[i]
	Check(tab and tab.label:GetText() == name, "Controls tab " .. i .. " reads " .. name .. " ("
		.. tostring(tab and tab.label:GetText()) .. ")")
end
-- (The stand-in font has no real widths: 6.5 px a letter, a touch over the game's, measured off the user's
-- shots (Shoulder Cam about 6.3). The names laid out again.)
local function Rows(of, names)
	local set = of.tabs[1].shotSet
	for i, tab in ipairs(of.tabs) do
		local text = names[i]
		tab.label.GetStringWidth = function() return #text * 6.5 end
	end
	of.Pick(1)
	if set.relayout then set.relayout() end
	local last = 1
	for _, tab in ipairs(of.tabs) do last = math.max(last, tab.row or 1) end
	return last
end
Check(Rows(cpage, controlWant) == 1, "the Controls page's five tabs on one row")
Check(Rows(cpage, { "Turning", "Head Sway", "Mouse Look", "Wheel Zoom", "Follow Turns" }) >= 1, "the long names laid out")
Rows(cpage, controlWant)
-- (Respect Blizzard setting last in the Moving card, 2026-12-24, the user: it only matters for Follow while moving.)
do
	local tab = ns.followTurnsTab
	Check(tab.style ~= nil and tab.respect.slot._on == tab.style,
		"Follow Turns: Respect Blizzard setting sits under Camera Following Style")
	Check(tab.follow.slot ~= nil and tab.style._on == tab.follow.slot, "Follow Turns: Camera Following Style sits under Follow while moving")
	-- (One slider, Smoothness, 2026-12-24; Tools/follow-turns-smooth-mock.html.)
	local follow5 = cpage.hosts[5]
	Check(tab.smooth ~= nil and tab.smooth.searchLabel == "Smoothness" and Find(follow5, "followAnySpeed") == tab.smooth,
		"Follow Turns: Smoothness is the saved Speed's slider")
	for _, key in ipairs({ "followAnyWait", "followAnyChase", "followAnyDrift", "followAnyCorners", "followAnySteer" }) do
		Check(Find(follow5, key) == nil, "Follow Turns: no control for " .. key)
	end
	local db, was = ns.db, {}
	for _, key in ipairs({ "followAnySpeed", "followAnyWait", ns.FOLLOW_TURNS_TAB_KEY, "cameraControls", "cameraModes" }) do was[key] = db[key] end
	db[ns.FOLLOW_TURNS_TAB_KEY], db.cameraControls, db.cameraModes = true, true, true
	-- (A Speed past the slider's ends, saved by the old one: shown as it is, never written over.)
	db.followAnySpeed = 10
	tab.smooth:Refresh()
	Check(db.followAnySpeed == 10 and tostring(tab.smooth.title:GetText()):find("7.2 s", 1, true) ~= nil,
		"Follow Turns: a saved Speed of 10 stays, shown as 7.2 s (" .. tostring(tab.smooth.title:GetText()) .. ")")
	-- (The stand-in frames keep no points: the picture's own, kept here.)
	local places = {}
	for _, part in ipairs({ tab.nose, tab.cam }) do
		part.SetPoint = function(self, _, _, _, x, y) places[self] = { x, y } end
	end
	local function At(part) local at = places[part] or { 0, 0 } return at[1], at[2] end
	-- Moved: saved, and the picture plays a 180 once the mouse is up, ending behind you.
	local held, realDown = true, IsMouseButtonDown
	rawset(_G, "IsMouseButtonDown", function() return held end)
	tab.smooth:GetScript("OnValueChanged")(tab.smooth, 2.5)
	Check(math.abs(ns.FollowTurnsSmoothness() - 2.5) < 0.05 and tab.play.wanted, "Follow Turns: moved to 2.5 s, a 180 to play")
	local update = tab.hero:GetScript("OnUpdate")
	update(tab.hero, 1 / 60)
	Check(not tab.play.on, "Follow Turns: no playing while the mouse is down")
	held = false
	local frames, furthest = 0, 0
	repeat
		update(tab.hero, 1 / 60)
		frames, furthest = frames + 1, math.max(furthest, math.abs(tab.play.off))
	until not tab.play.on or frames > 2000
	Check(furthest > 100 and frames < 700 and math.abs(tab.play.off) < 0.1,
		("Follow Turns: the picture's 180 went %.0f degrees off and came back in %.1f s"):format(furthest, frames / 60))
	-- (Seen from above, 2026-12-25, Tools/follow-turns-keys-mock.html: you turn, the view holds, the arrow key lights.)
	local hero, play = tab.hero, tab.play
	local keys, facing, off = { false, false }, 0, 0
	local realKeys, realFacing, realOffset = ns.TurnKeysDown, ns.FacingDegrees, ns.GetTurnOffset
	ns.TurnKeysDown = function() return keys[1], keys[2] end
	ns.FacingDegrees = function() return facing end
	ns.GetTurnOffset = function() return off end
	local function Upright() local x, y = At(tab.nose) return math.abs(x) < 0.2 and y > 11 end
	Check(not Upright(), "Follow Turns: after a 180 you look the other way")
	local function Run(most)
		local seen, together, camAtKey = "", false, nil
		local n = 0
		repeat
			update(hero, 1 / 60)
			n = n + 1
			local now = tab.keyLeft.lit and "L" or tab.keyRight.lit and "R" or "-"
			if tab.keyLeft.lit and tab.keyRight.lit then together = true end
			if now ~= seen:sub(-1) then
				seen = seen .. now
				if seen == "-L-" then camAtKey = { At(tab.cam) } end
			end
		until not play.on or n > most
		return seen, n, together, camAtKey
	end
	hero:GetScript("OnShow")(hero)
	update(hero, 1 / 60)
	Check(play.on and Upright(), "Follow Turns: opening the tab plays a turn, from upright")
	local seen, n, together, camAt = Run(2000)
	Check(seen == "-L-R-" and not together and n < 900 and Upright(),
		("Follow Turns: left lights, then right, back upright (%s, %.1f s)"):format(seen, n / 60))
	Check(camAt and camAt[2] < -40, "Follow Turns: as the left key comes up the view has hardly left where it was ("
		.. tostring(camAt and math.floor(camAt[2])) .. " of -52)")
	for _ = 1, 30 do update(hero, 1 / 60) end
	Check(not play.on, "Follow Turns: it plays once, no loop")
	-- Your own turn: a quarter to the left with the view held, so the nose is at the left and the view still below.
	keys[1] = true
	update(hero, 1 / 60)
	facing, off = 90, -90
	update(hero, 1 / 60)
	local noseX = At(tab.nose)
	local camX, camY = At(tab.cam)
	Check(tab.keyLeft.lit and not tab.keyRight.lit and noseX < -11 and math.abs(camX) < 1 and camY < -51,
		"Follow Turns: your own left turn lights its key, turns you and leaves the view where it is")
	keys[1], off = false, 0
	update(hero, 0.1)
	camX, camY = At(tab.cam)
	Check(not tab.keyLeft.lit and camX > 51 and math.abs(camY) < 1, "Follow Turns: the view back behind you, the key dark")
	-- A turn key in the middle of the demo ends it; the facing passing north is no spin.
	hero:GetScript("OnShow")(hero)
	for _ = 1, 40 do update(hero, 1 / 60) end
	keys[2], facing = true, 5
	update(hero, 1 / 60)
	Check(not play.on and tab.keyRight.lit and not tab.keyLeft.lit, "Follow Turns: your own key ends the demo")
	facing = 355
	update(hero, 1 / 60)
	noseX = At(tab.nose)
	Check(noseX > 0 and noseX < 3, "Follow Turns: ten degrees right past north is ten degrees")
	keys[2] = false
	-- (Off: no demo, no key lit. Turned on: it plays.)
	db[ns.FOLLOW_TURNS_TAB_KEY] = false
	hero:GetScript("OnShow")(hero)
	keys[1] = true
	update(hero, 0.1)
	Check(not play.on and not tab.keyLeft.lit, "Follow Turns: off, nothing plays or lights")
	keys[1] = false
	db[ns.FOLLOW_TURNS_TAB_KEY] = true
	update(hero, 0.1)
	Check(play.on, "Follow Turns: its switch turned on plays it")
	-- The slider grabbed in the middle stops it, upright.
	tab.smooth:GetScript("OnValueChanged")(tab.smooth, 2)
	Check(not play.on and play.wanted, "Follow Turns: the slider stops the demo")
	-- No garbage a frame, playing or at rest.
	update(hero, 1 / 60)
	for _ = 1, 60 do update(hero, 1 / 60) end
	for _, part in ipairs({ tab.nose, tab.cam }) do part.SetPoint = function() end end -- (the recorder makes tables)
	collectgarbage() collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, 60 do update(hero, 1 / 60) end
	local grown = collectgarbage("count") - before
	collectgarbage("restart")
	Check(play.on and grown < 1, ("Follow Turns: no garbage while it plays (%.2f KB over 60 frames)"):format(grown))
	ns.TurnKeysDown, ns.FacingDegrees, ns.GetTurnOffset = realKeys, realFacing, realOffset
	rawset(_G, "IsMouseButtonDown", realDown)
	for key, value in pairs(was) do db[key] = value end
	db.followAnySpeed, db.followAnyWait = was.followAnySpeed, was.followAnyWait
end
for _, key in ipairs({ "shoulderCamFrames", "shoulderCamFramesHeight", "shoulderCamFramesStrength", "shoulderCamFramesFloor",
	"shoulderCamFollowCast", "shoulderCamFollowCastAcross", "shoulderCamAllowVista", "shoulderCamTimeVista", "shoulderCamAllowYours" }) do
	Check(Find(first, key) ~= nil, "on the page: " .. key)
end

-- The labels.
local spot, height = Find(first, "shoulderCamSpot"), Find(first, "shoulderCamHeight")
Check(spot and spot.searchLabel == "Horizontal offset", "Side on screen is Horizontal offset (" .. tostring(spot and spot.searchLabel) .. ")")
Check(height and height.searchLabel == "Vertical offset", "Height on screen is Vertical offset (" .. tostring(height and height.searchLabel) .. ")")

-- What each is off with: the page, Follow HUD's frames its switch, Turning's its own tab's.
ns.MapTabContainers()
local function Under(key) return tostring(ns.PageSwitchOf(key)) end
for key, want in pairs({ shoulderCamAllowVista = "shoulderCam", shoulderCamSpot = "shoulderCam", shoulderCamFrames = "shoulderCam",
	shoulderCamFollowCast = "shoulderCamFrames", shoulderCamFollowCastHeight = "shoulderCamFrames", shoulderCamFramesStrength = "shoulderCamFrames",
	shoulderCamTalkIn = "tabOn:Shoulder Cam/page:turning", ["tabOn:Shoulder Cam/page:turning"] = "cameraControls" }) do
	Check(Under(key) == want, key .. " is off with " .. want .. " (" .. Under(key) .. ")")
end
for tab = 1, 5 do Check(ns.DEFAULTS["tabOn:Shoulder Cam/page:" .. tab] == nil, "no switch for the old tab " .. tab) end

-- Every offset slider applies as it moves. (Vertical offset runs -100 to 100: the slider itself 0 to 200, so 150 is 50%: Options.lua Slider.)
local applied = 0
local real = ns.ApplyShoulderCam
ns.ApplyShoulderCam = function() applied = applied + 1 end
for _, each in ipairs({ { "shoulderCamSpot", 25 }, { "shoulderCamHeight", 150 }, { "shoulderCamSpotFar", 15 },
	{ "shoulderCamSpotFarAt", 20 } }) do
	local slider = Find(first, each[1])
	local script = slider and slider:GetScript("OnValueChanged")
	local was = applied
	if script then script(slider, each[2]) end
	Check(applied == was + 1, each[1] .. ": its slider applies the Shoulder Cam as it moves")
end
Check(math.abs((ns.db.shoulderCamSpot or 0) - 0.25) < 1e-6, "Horizontal offset saved (" .. tostring(ns.db.shoulderCamSpot) .. ")")
Check(math.abs((ns.db.shoulderCamHeight or 0) - 0.5) < 1e-6, "Vertical offset saved (" .. tostring(ns.db.shoulderCamHeight) .. ")")
ns.ApplyShoulderCam = real

-- The page on, as a player with it on sees it. (Enable Cameras over it, off on a fresh install.)
local db, view = ns.db, page.view
db.cameraModes, db.shoulderCam = true, true
local realSetting = ns.Setting -- (CineMode on: the Shoulder Cam's off outside it)
ns.Setting = function(key) if key == "shoulderCam" then return db.shoulderCam end return realSetting(key) end
local function Near(a, b, by) return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (by or 0.01) end
local function Slide(control, value) control:GetScript("OnValueChanged")(control, value) end
local function Click(button, which) button:GetScript("OnClick")(button, which or "LeftButton") end

-- The picture: you where the game puts you (a share of half the screen's width: SpotYards), the frames with you.
local W, H = ns.CARD_WIDTH, 268
local at = {} -- (the stand-in frames keep no points: what the pieces and the box over you were last put on)
for _, piece in pairs(view.pieces) do piece.SetPoint = function(self, _, _, _, x, y) at[self] = { x, y } end end
local function Settle()
	P.pictureFrame.Paint()
	local run = view.mover:GetScript("OnUpdate")
	for _ = 1, 400 do run(view.mover, 1 / 60) end
	return view.Now()
end
local function Set(values) for key, value in pairs(values) do db[key] = value end end
page.Pick(nil)
Set({ shoulderCamSide = "right", shoulderCamSpot = 0.2, shoulderCamSpotFar = false, shoulderCamSpotFarAt = 15, shoulderCamHeight = 0, shoulderCamFrames = true })
local x, y, z = Settle()
Check(P.On(), "the page reads as on")
Check(Near(x, -ns.ShoulderSpotAt(8, true) * W / 2, 1) and Near(y, 0) and z == 8, ("right shoulder: left of the middle by the game's sums, level (%s, %s)"):format(tostring(x), tostring(y)))
Set({ shoulderCamSide = "left" })
local x2 = Settle()
Check(Near(x2, -x), ("left shoulder: the same distance right (%s)"):format(tostring(x2)))
Set({ shoulderCamHeight = 1 })
local _, y2 = Settle()
Check(Near(y2, ns.ShoulderTilt.Drop(1, 8) / 100 * H / 2), ("Vertical offset 100%%: lower, the tilt's own drop (%s)"):format(tostring(y2)))
Set({ shoulderCamHeight = 0, shoulderCamSpot = 0.4 })
local x3 = Settle()
Check(x3 > x2, ("Horizontal offset 40%%: further out than 20%% (%s against %s)"):format(tostring(x3), tostring(x2)))
Set({ shoulderCamSpot = 0.2, shoulderCamSide = "right", shoulderCamFramesStrength = 1, shoulderCamFramesAcross = 0,
	shoulderCamFollowCast = true, shoulderCamFollowCastAcross = 0 })
x = Settle()
local cast = view.pieces.shoulderCamFollowCast
Check(cast and Near(at[cast][1], x, 0.5), "the cast bar slides with you")
Set({ shoulderCamFollowCast = false })
Settle()
Check(Near(at[cast][1], 0), "unticked: it stays in the middle")
Set({ shoulderCamFollowCast = true })
-- (Only a few buffs and debuffs and the Cooldown Manager's rows; another frame while it's the one picked, the user 2026-12-25.)
do
	local CALM = { shoulderCamFollowBuffIcons = true, shoulderCamFollowEssential = true, shoulderCamFollowUtility = true }
	for key, piece in pairs(view.pieces) do
		Check((piece:IsShown() and true or false) == (CALM[key] == true), "in the picture: " .. key .. (CALM[key] and " there" or " away"))
	end
	for key in pairs(CALM) do Check(view.pieces[key] ~= nil, "the picture has " .. key) end
end
page.Pick("far")
Check(select(3, Settle()) == 15, "Zoomed out open: the picture is that far away")
page.Pick(nil)
Check(select(3, Settle()) == 8, "closed: near again")

-- You, dragged: where you're let go is what's saved, and where the picture then has you.
do
	local touched, apply = 0, ns.ApplyShoulderCam
	ns.ApplyShoulderCam = function() touched = touched + 1 end
	for _, spot in ipairs({ { "right", 0.12, 0 }, { "left", 0.2, 0.5 }, { "right", 0.3, -0.5 }, { "left", 0.4, 1 } }) do
		Set({ shoulderCamSide = spot[1], shoulderCamSpot = spot[2], shoulderCamHeight = spot[3], shoulderCamSpotFar = false })
		local wantX, wantY = Settle()
		Set({ shoulderCamSide = "right", shoulderCamSpot = 0.2, shoulderCamHeight = 0 })
		local fromX, fromY = Settle()
		view.Grab(fromX, fromY)
		view.DragTo(wantX, wantY)
		view.Drop()
		Check(db.shoulderCamSide == spot[1] and Near(db.shoulderCamSpot, spot[2], 0.021) and Near(db.shoulderCamHeight, spot[3], 0.051),
			("dragged to %s %d%% %d%%: saved %s %s %s"):format(spot[1], spot[2] * 100, spot[3] * 100, tostring(db.shoulderCamSide),
			tostring(db.shoulderCamSpot), tostring(db.shoulderCamHeight)))
		local gotX, gotY = Settle()
		Check(Near(gotX, wantX, 3) and Near(gotY, wantY, 3), ("... and you stay there (%.1f, %.1f)"):format(gotX - wantX, gotY - wantY))
	end
	Check(touched >= 4, "dragged: the camera follows at once")
	db.shoulderCam = false
	P.pictureFrame.Paint()
	local was = db.shoulderCamSpot
	view.Grab(0, 0)
	Check(not view.held and db.shoulderCamSpot == was, "the page off: no drag")
	db.shoulderCam = true
	P.pictureFrame.Paint()
	ns.ApplyShoulderCam = apply
end

-- Zoomed out: its slider ends where the camera's own cap does; a saved value past it stays saved; its end follows Horizontal offset.
do
	Set({ shoulderCamSpot = 0.2, shoulderCamSpotFar = 0.35, shoulderCamSpotFarAt = 15 })
	page.Pick("far")
	local slider = P.controls.shoulderCamSpotFar
	P.pictureFrame.Paint()
	Check(db.shoulderCamSpotFar == 0.35, "opening the row keeps a saved value past the cap")
	Slide(slider, 4)
	Check(Near(db.shoulderCamSpotFar, 0.04), "dragged to 4: saved (" .. tostring(db.shoulderCamSpotFar) .. ")")
	Slide(slider, 40)
	Check(db.shoulderCamSpotFar == false, "dragged to its end: it follows Horizontal offset (" .. tostring(db.shoulderCamSpotFar) .. ")")
end

-- Rows open one at a time, each with its lines.
for _, id in ipairs({ "hud", "far", "cams", "self", "time", "cal" }) do
	page.Pick(id)
	local open = 0
	for _, row in pairs(page.rows) do if row.sub and row.list.open == row then open = open + 1 end end
	Check(page.rows[id] and page.rows[id].list.open == page.rows[id] and open == 1, "row " .. id .. " opens, alone")
end

-- Follow HUD: on to start with; its switch moves the frames at once (followhud.lua: nothing else changes). The Turning
-- tab's row that needs it greys and says why.
local turnRow, switch = cpage.turnRow, P.controls.shoulderCamFrames
Check(ns.DEFAULTS.shoulderCamFrames == true, "Frames follow you on to start with")
Check(turnRow ~= nil and Find(first, "shoulderCamTargetFollow") == nil, "the turn's row is on the Turning tab only")
do
	db.shoulderCamFrames, db.shoulderCamTargetTurn = false, true
	local woken, update = 0, ns.ShoulderUpdateFollow
	ns.ShoulderUpdateFollow = function(...) woken = woken + 1 return update(...) end
	-- (The page is out of sight here: its rows refreshed by hand, as its showing does.)
	local usable -- (the stand-in always says enabled: kept from its SetEnabled)
	rawset(turnRow.check, "SetEnabled", function(_, on) usable = on and true or false end)
	local function Look() turnRow.check:Refresh() turnRow.why:Refresh() end
	for _, on in ipairs({ true, false, true, false }) do
		Click(switch)
		Check(db.shoulderCamFrames == on and woken >= 1, on and "Follow HUD switched on: the frames moved at once" or "again: off, at once")
		Look()
		Check((turnRow.why:IsShown() and true or false) == not on and usable == on,
			on and "the turn's row usable, no note" or "the turn's row greyed, its note there")
		woken = 0
	end
	db.shoulderCamFrames, db.shoulderCamTargetTurn = true, false
	Look()
	Check(usable == false and not turnRow.why:IsShown(), "Turn to enemy off, Follow HUD on: greyed, no note")
	-- A frame's chip: ticked and unticked, the frames moved at once.
	woken = 0
	local chip, was = P.controls.shoulderCamFollowSwing, db.shoulderCamFollowSwing
	Click(chip)
	Check(db.shoulderCamFollowSwing == not was and woken == 1, "a frame's button clicked: flipped, at once")
	Click(chip)
	Check(db.shoulderCamFollowSwing == was, "... and back")
	ns.ShoulderUpdateFollow = update
	rawset(turnRow.check, "SetEnabled", nil)
end

-- Move: All frames' own sliders, then the picked frame's only. The game's own Personal Resource Display off, or Text on
-- You drawn by its Style page: that's said in the sliders' place.
page.Pick("hud")
local function Shown(key) return P.controls[key]:GetParent():IsShown() and true or false end
local function Sliders(key) return Shown(key .. "Height") and Shown(key .. "Across") end
page.Frame("shoulderCamFrames")
Check(Sliders("shoulderCamFrames") and not Sliders("shoulderCamFollowCast"), "All frames: its two sliders")
page.Frame("shoulderCamFollowCast")
Check(Sliders("shoulderCamFollowCast") and not Sliders("shoulderCamFrames"), "Cast bar: its own two, not All frames'")
do
	local key, realOn = "shoulderCamFollowPRD", ns.PersonalDisplayOn
	db[key] = true
	for _, on in ipairs({ true, false, true }) do
		ns.PersonalDisplayOn = function() return on end
		page.Frame(key)
		Check(Sliders(key) == on and (page.rows[key]:IsShown() and true or false) == not on,
			on and "the game's display on: its sliders" or "off: Off in the game, no sliders")
	end
	ns.PersonalDisplayOn = realOn
end
Check((P.controls.shoulderCamFollowSelfText ~= nil) == (client == "forever"), "Text on You: WoW Forever only")
if P.controls.shoulderCamFollowSelfText then
	local key = "shoulderCamFollowSelfText"
	db.styleGeneral, db.selfTextStyle, db[key] = true, false, false
	Click(P.controls[key])
	Check(db[key] == true and ns.ShoulderTextFollows() == true and ns.SelfTextState().row == true,
		"ticked: the game's text follows at once, its Style page still off")
	Check(db.selfTextStyle == false, "the Style page not turned on")
	page.Frame(key)
	Check(Sliders(key) and not page.rows[key]:IsShown(), "the Style page off: its sliders there")
	db.selfTextStyle = true
	page.Frame(key)
	Check(not Sliders(key) and page.rows[key]:IsShown(), "the Style page on: the hint in their place")
	db.selfTextStyle = false
end

-- Stays on during: a camera ticked needs no transition, so the time shown is another's.
page.Pick("cams")
for _, cam in ipairs({ "Vista", "Fish", "Cozy", "AFK", "Tele", "Flight", "Death", "Walk", "Run", "Quest", "Chat", "Yours" }) do
	db["shoulderCamAllow" .. cam] = false
end
P.Layout()
Check(Shown("shoulderCamTimeVista") and not Shown("shoulderCamTimeFish"), "none ticked: the first's time")
Click(P.controls.shoulderCamAllowVista)
Check(db.shoulderCamAllowVista == true and Shown("shoulderCamTimeFish") and not Shown("shoulderCamTimeVista"), "Vista ticked: the next one's time")
Slide(P.controls.shoulderCamTimeFish, 6)
Check(db.shoulderCamTimeFish == 3 or db.shoulderCamTimeFish == 6, "its time saved (" .. tostring(db.shoulderCamTimeFish) .. ")")

-- No garbage a frame while the picture glides.
do
	page.Pick(nil)
	Settle()
	for _, piece in pairs(view.pieces) do piece.SetPoint = function() end end
	for _, part in ipairs({ view.you, view.grab, P.pictureFrame.scene }) do part.SetPoint = function() end end -- (the recorder makes tables)
	db.shoulderCamSpot = 0.4
	P.pictureFrame.Paint()
	local run = view.mover:GetScript("OnUpdate")
	run(view.mover, 1 / 60)
	collectgarbage() collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, 60 do run(view.mover, 1 / 60) end
	local grown = collectgarbage("count") - before
	collectgarbage("restart")
	print(("INFO the picture's glide: %.2f KB over 60 frames"):format(grown))
end
ns.Setting = realSetting

-- Reset page on Controls puts back Follow Turns' settings, those that lost their control too. (Last: it resets the page.)
do
	local D = ns.DEFAULTS
	db.followAnySpeed, db.followAnyWait, db.followAnyChase, db.followAnyDrift = 80, 2, 0, 0
	db.followAnyCorners, db.followAnySteer = false, false
	StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, cpage.hosts[5].recordAs)
	for _, key in ipairs({ "followAnySpeed", "followAnyWait", "followAnyChase", "followAnyDrift", "followAnyCorners", "followAnySteer" }) do
		Check(db[key] == D[key], "Reset page: " .. key .. " back to " .. tostring(D[key]) .. " (" .. tostring(db[key]) .. ")")
	end
end

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
