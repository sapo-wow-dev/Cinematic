-- The Controls page's Turning, Sway, Mouse and Wheel tabs (Camera/ControlsPage.lua): every setting on its tab, the
-- lines that open, what each picture shows, the Wheel tab's stops and its picture's zoom.
--   python -I Tools/offline/run.py Tools/offline/controlspage.lua <forever|retail>
-- (Head Sway's reload and the DynamicCam states: headsway.lua. Style left out: mouselooktab.lua.)
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function(stand)
	stand.Methods.GetWidth = function(self) return self._w or 100 end
	stand.Methods.SetWidth = function(self, w) self._w = w end
	stand.Methods.SetSize = function(self, w) self._w = w end
end)
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
local db = ns.db
db.shoulderCamNoticed, db.cameraModes, db.cameraControls = true, true, true
for _, key in ipairs({ ns.TURNING_TAB_KEY, ns.HEAD_SWAY_TAB_KEY, ns.MOUSE_LOOK_TAB_KEY, ns.WHEEL_ZOOM_TAB_KEY }) do db[key] = true end
ns.MakeLazyPages("test", { { canvas = ns.settingsCanvases["Controls"] } })
local page = ns.controlsPage
Check(page ~= nil and page.turning ~= nil, "the page is built")
if not (page and page.turning) then os.exit(1) end
local turning, sway, mouse, wheel = page.turning, ns.headSwayTab, ns.mouseLookTab, ns.wheelZoomTab
for _, text in ipairs(wow.warnings) do
	if text:find("ControlsPage", 1, true) or text:find("CardKit", 1, true) then Check(false, "no Lua error: " .. text) end
end

-- Every setting that was on the old tabs, on its own.
local function Find(frame, key, depth)
	if (depth or 0) > 30 then return nil end
	if frame.settingKey == key then return frame end
	for _, child in ipairs({ frame:GetChildren() }) do
		local hit = Find(child, key, (depth or 0) + 1)
		if hit then return hit end
	end
end
local WANT = {
	{ "shoulderCamTalkTurn", "shoulderCamTalkIn", "shoulderCamTalkOut", "shoulderCamEscTarget", "shoulderCamTargetTurn",
		"shoulderCamTalkTime", "shoulderCamTargetBack", "shoulderCamSoftGlide", "shoulderCamTargetFollow" },
	{ "headSwayStrength", "headSwayMoving", "headSwayStanding", "headSwayRange", "headSwayDeadZone", "headSwayMovingDamp",
		"headSwayStandingDamp", "headSwayFirstDamp" },
	{ "mouseLookClicks", "mouseLookHeight", "mouseLookBig", "mouseLookAim", "mouseLookEffect", "mouseLookVignette", "mouseLookBars",
		"mouseLookHaze", "mouseLookGlow", "mouseLookComeBack", "mouseLookLetGo" },
	{ "wheelZoomAction", "wheelZoomStep", "wheelZoomGlide", "wheelZoomRate", "wheelZoomFast", "wheelZoomFastStep",
		"wheelZoomPause", "wheelZoomActionSpeed", "wheelZoomBehind" },
}
for i, keys in ipairs(WANT) do
	local missing = {}
	for _, key in ipairs(keys) do if not Find(page.hosts[i], key) then missing[#missing + 1] = key end end
	Check(#missing == 0, ("tab %d has its %d settings %s"):format(i, #keys, table.concat(missing, ", ")))
end
-- (Reset page puts back every one of them, the stops' and both Always too.)
local recorded = ns.PageKeysOf and ns.PageKeysOf(page.content)
if recorded then
	for _, key in ipairs({ "wheelZoomMedium", "wheelZoomFar", "wheelZoomSkipFirst", "wheelZoomSkipMax", "shoulderCamTalkTurnAlways",
		"shoulderCamTargetTurnAlways", "wheelZoomPause", "headSwayFirstDamp", "mouseLookLetGo" }) do
		Check(recorded[key] ~= nil, "Reset page has " .. key)
	end
end

local clock, down = 100, false
GetTime = function() return clock end
IsMouseButtonDown = function() return down end
local FAR = 39
GetCVar = (function(was) return function(name)
	return name == "cameraDistanceMaxZoomFactor" and "2.6" or was(name)
end end)(GetCVar)
-- What a tab's picture is at, seconds in: its own draw, by the clock.
local function Play(T, seconds, each)
	T.picture.IsVisible = function() return true end
	T.picture.Play()
	Check(T.picture.Playing(), "the picture plays")
	local player
	for _, child in ipairs({ T.picture:GetChildren() }) do
		if not player and child:GetScript("OnUpdate") and child ~= T.watch and child ~= T.mover then player = child end
	end
	local n = 0
	while T.picture.Playing() and n < seconds * 60 do
		n, clock = n + 1, clock + 1 / 60
		player:GetScript("OnUpdate")(player, 1 / 60)
		if each then each(n / 60) end
	end
	return n / 60
end

-- Turning ---------------------------------------------------------------------------------------------
do
	local pans, words = {}, {}
	local put = turning.view.Put
	turning.view.Put = function(pan, ...) pans[#pans + 1] = pan return put(pan, ...) end
	local function Watch()
		local said = turning.chip.said
		if said and words[#words] ~= said then words[#words + 1] = said end
	end
	local function Ends()
		local lo, hi = 0, 0
		for _, pan in ipairs(pans) do lo, hi = math.min(lo, pan), math.max(hi, pan) end
		return lo, hi
	end
	db.shoulderCamTalkIn, db.shoulderCamTalkOut, db.shoulderCamTalkTime, db.shoulderCamTargetBack = 1, 1, 2, 2
	db.shoulderCamTalkTurn, db.shoulderCamTargetTurn, db.shoulderCamSoftGlide = true, true, true
	local took = Play(turning, 30, Watch)
	local lo, hi = Ends()
	Check(lo < -100 and hi > 100 and table.concat(words, ",") == "Talking,Targeted",
		("both lines closed: to the innkeeper, then the enemy (%.0f to %.0f, %s)"):format(lo, hi, table.concat(words, ",")))
	Check(took > 7.5 and took < 10, ("as long as the sliders say (%.1f s)"):format(took))
	pans, words = {}, {}
	turning.Pick("enemy")
	took = Play(turning, 30, Watch)
	lo, hi = Ends()
	Check(lo == 0 and hi > 100 and table.concat(words, ",") == "Targeted", "its line open: the enemy's turn only")
	db.shoulderCamSoftGlide = false
	local quick = Play(turning, 30)
	Check(quick < took - 1.5, ("Glide back off: it snaps (%.1f s, not %.1f)"):format(quick, took))
	db.shoulderCamSoftGlide = true
	Check(turning.enemy.sub.host:IsShown() and not turning.talk.sub.host:IsShown(), "one line open")
	turning.Pick("talk")
	Check(turning.talk.sub.host:IsShown() and not turning.enemy.sub.host:IsShown(), "...the other one, opened")
	turning.Pick(nil)
	Check(not turning.talk.sub.host:IsShown(), "...and closed")
	-- (The line's words, by its rule.)
	db.shoulderCamTalkTurnAlways = false
	turning.P.Layout()
	Check(turning.talk.value:GetText() == "Not indoors, not in combat", "as it starts: " .. tostring(turning.talk.value:GetText()))
	db.frameRules[ns.SHOULDER_TALK_ROW] = "city"
	turning.P.Layout()
	Check(turning.talk.value:GetText() == "city", "its own rule, as written: " .. tostring(turning.talk.value:GetText()))
	db.shoulderCamTalkTurnAlways = true
	turning.P.Layout()
	Check(turning.talk.value:GetText() == "Always", "Always: " .. tostring(turning.talk.value:GetText()))
	db.shoulderCamTalkTurnAlways, db.frameRules[ns.SHOULDER_TALK_ROW] = false, "not indoors and not combat"
	local why = page.turnRow.why
	for _, on in ipairs({ true, false }) do
		db.shoulderCamFrames = on
		why:Refresh()
		page.turnRow.check:Refresh()
		Check(why:IsShown() == not on, "Follow HUD " .. (on and "on: nothing to say" or "off: the turn's line says it needs it"))
	end
	db[ns.TURNING_TAB_KEY] = false
	turning.picture.Paint()
	Check(turning.chip.said == "Off", "the tab off: the picture says Off")
	db[ns.TURNING_TAB_KEY] = true
	turning.picture.Paint()
	Check(turning.chip.said == nil, "...on: no chip at rest")
end

-- A slider let go plays its picture, never while the button is down.
do
	local slider = turning.P.controls.shoulderCamTalkIn
	down = true
	slider:GetScript("OnValueChanged")(slider, 2)
	Check(db.shoulderCamTalkIn == 2, "Turn saves (" .. tostring(db.shoulderCamTalkIn) .. ")")
	local waiter
	for _, child in ipairs({ turning.picture:GetChildren() }) do
		if child:GetScript("OnUpdate") and child:IsShown() then waiter = child end
	end
	Check(waiter ~= nil, "...and asks for the picture")
	if waiter then
		waiter:GetScript("OnUpdate")(waiter, 0.02)
		Check(not turning.picture.Playing(), "...not while it's dragged")
		down = false
		waiter:GetScript("OnUpdate")(waiter, 0.02)
		Check(turning.picture.Playing() and not waiter:IsShown(), "...let go: it plays")
		turning.picture.Stop()
	end
end

-- Sway ------------------------------------------------------------------------------------------------
do
	local most = 0
	local put = sway.view.Put
	sway.view.Put = function(pan, lift, ...) most = math.max(most, math.abs(pan), math.abs(lift)) return put(pan, lift, ...) end
	local function Most(strength, range)
		db.headSwayStrength, db.headSwayMoving, db.headSwayRange, most = strength, 1, range, 0
		Play(sway, 10)
		return most
	end
	local none, some, lots, near = Most(0, 20), Most(2, 20), Most(5, 20), Most(5, 2)
	Check(none < 0.01 and some > 3 and lots > some * 2, ("Strength: %.1f, %.1f, %.1f px"):format(none, some, lots))
	Check(near < lots / 3, ("Up to 2 yards: hardly any at ten (%.1f px)"):format(near))
end

-- Mouse -----------------------------------------------------------------------------------------------
do
	local art, seen, says = mouse.pointer.art, nil, nil
	art.SetTexture = function(_, file) if seen then seen[file:match("[^\\]+$")] = true end end
	local Say = mouse.chip.Say
	mouse.chip.Say = function(words) if words and says then says[words] = true end return Say(words) end
	local function Rows(clicks, effect)
		db.mouseLookClicks, db.mouseLookEffect = clicks, effect or "none"
		mouse.P.Layout()
		local on = {}
		for _, name in ipairs({ "height", "size", "aim" }) do on[#on + 1] = mouse[name]:IsShown() and name or nil end
		for kind, line in pairs(mouse.strengths) do if line:IsShown() then on[#on + 1] = "strength of " .. kind end end
		return table.concat(on, " ")
	end
	mouse.P.moreOpen = true
	for _, each in ipairs({ { "off", nil, "" }, { "left", nil, "height size" }, { "pad", "haze", "height size aim strength of haze" } }) do
		local now = Rows(each[1], each[2])
		Check(now == each[3], ("Clicks %s: its rows only (%s)"):format(each[1], now))
	end
	seen, says = {}, {}
	Play(mouse, 10)
	Check(seen.Attack and seen.Speak and seen.Point, "the cursor: a sword on the enemy, a bubble on the innkeeper, a hand between")
	Check(says["Right click: Attack"] and says["Right click: Talk"], "the chip says what a right click does")
	Rows("off")
	seen, says = {}, {}
	Play(mouse, 10)
	Check(next(seen) == nil and not art:IsShown() and next(says) == nil, "Clicks off: no cursor, nothing said")
	Check(mouse.first.action == "CINEMATIC_MOUSELOOK" and mouse.first.slot == 1 and mouse.second.slot == 2, "its two keys")
end

-- Wheel -----------------------------------------------------------------------------------------------
do
	local Z, P, line = wheel.zoom, wheel.P, wheel.line
	local function Shown(row) return row:IsShown() end
	db.wheelZoomAction = false
	P.Layout()
	Check(Shown(wheel.step:GetParent()) and not Shown(line) and not Shown(wheel.pause:GetParent()), "Smooth: its settings only")
	wheel.pick.buttons[2]:GetScript("OnClick")(wheel.pick.buttons[2])
	Check(db.wheelZoomAction == true and Shown(line) and Shown(wheel.pause:GetParent()) and not Shown(wheel.step:GetParent()),
		"Action picked: its settings only")
	-- (Every slider reaches Off at its least, the user 2026-12-18; Camera speed reads Off at 1 too, the game's own.)
	for _, each in ipairs({ { "step", "wheelZoomStep", 10 }, { "glide", "wheelZoomGlide", 1 }, { "rate", "wheelZoomRate", 5 },
		{ "extra", "wheelZoomFastStep", 10 } }) do
		local slider, key, was = wheel[each[1]], each[2], db[each[2]]
		local function Reads(value)
			db[key] = value
			slider:Refresh()
			return slider.title:GetText() or ""
		end
		local zero, top = Reads(0), Reads(each[3])
		Check(zero:find("Off", 1, true) and not top:find("Off", 1, true), ("%s: 0 reads %s, the top %s"):format(key, zero, top))
		if key == "wheelZoomRate" then
			Check(Reads(1):find("Off", 1, true) and Reads(1.5):find("1.5x", 1, true) and true or false, "Camera speed: 1 is Off, 1.5 is 1.5x")
		end
		db[key] = was
		slider:Refresh()
	end
	-- (A finer pause saved by the old box stays until the slider's moved.)
	db.wheelZoomPause = 0.85
	wheel.pause:Refresh()
	Check(db.wheelZoomPause == 0.85, "a saved pause of 0.85 stays")
	db.wheelZoomPause = 1

	-- The picture zooms by the zoom keys' sums.
	db.wheelZoomAction, db.wheelZoomStep, db.wheelZoomGlide, db.wheelZoomRate = false, 1, 0.15, 1
	db.wheelZoomFast, db.wheelZoomFastStep = true, 2
	local function Settle(seconds) for _ = 1, seconds * 60 do Z.Step(1 / 60) end end
	Z.Set(10) Settle(1) Z.Notch(true) Settle(1)
	Check(math.abs(Z.yards - 11) < 0.01, ("one notch out: 1 yard (%.2f)"):format(Z.yards))
	Z.Set(10) Settle(1) Z.Notch(true) Z.Step(0.05) Z.Notch(true) Z.Step(0.05) Z.Notch(true) Settle(1)
	Check(math.abs(Z.yards - 17) < 0.01, ("three fast ones: 1 + 3 + 3 yards (%.2f)"):format(Z.yards))
	db.wheelZoomAction, db.wheelZoomBehind, db.wheelZoomMedium, db.wheelZoomFar = true, 5, 10, 15
	for _, skip in ipairs({ "First", "Behind", "Medium", "Far", "Max" }) do db["wheelZoomSkip" .. skip] = false end
	Z.Set(5) Settle(2) Z.Notch(true) Settle(0.3) Z.Notch(true) Settle(0.3)
	Check(math.abs(Z.yards - 10) < 0.01, ("Action: a second scroll in the pause waits (%.2f)"):format(Z.yards))
	Settle(1) Z.Notch(true) Settle(1)
	Check(math.abs(Z.yards - 15) < 0.01, ("...after it, on to Far (%.2f)"):format(Z.yards))
	db.wheelZoomSkipMedium = true
	Z.Notch(false) Settle(1)
	Check(math.abs(Z.yards - 5) < 0.01, ("Medium off: Far back to Behind (%.2f)"):format(Z.yards))
	db.wheelZoomSkipMedium = false
	for _, action in ipairs({ false, true }) do
		db.wheelZoomAction = action
		local lo, hi = 99, 0
		Play(wheel, 30, function() lo, hi = math.min(lo, Z.yards), math.max(hi, Z.yards) end)
		Check(lo < 6.1 and hi > 15, ("%s's picture: in, then far out (%.1f to %.1f yd)"):format(action and "Action" or "Smooth", lo, hi))
	end

	-- At rest: your camera's own yards, its stop's ring gold; after a scroll over the picture, the picture's.
	db.wheelZoomAction = true
	local camera, gold = 5, {}
	GetCameraZoom = function() return camera end
	for i, dot in ipairs(line.dots) do
		dot.ring.SetVertexColor = function(_, r, g, b) gold[i] = r == 1 and g == 0.82 and b == 0 end
	end
	local function Rest(seconds)
		for _ = 1, (seconds or 1) * 20 do
			clock = clock + 0.05
			wheel.watch:GetScript("OnUpdate")(wheel.watch, 0.05)
			if wheel.mover:IsShown() then wheel.mover:GetScript("OnUpdate")(wheel.mover, 0.05) end
		end
	end
	local function Gold()
		local at
		for i = 1, 5 do if gold[i] then at = i end end
		return at
	end
	for _, case in ipairs({ { 5, 2 }, { 7, nil }, { 0, 1 }, { FAR, 5 } }) do
		camera = case[1]
		Rest(3)
		Check(math.abs(Z.yards - case[1]) < 0.06 and Gold() == case[2], ("camera at %s yd: the picture there (%.1f), gold dot %s"):format(
			case[1], Z.yards, tostring(Gold())))
	end
	camera = 5
	Rest(3)
	local roll = wheel.picture:GetScript("OnMouseWheel")
	roll(wheel.picture, -1)
	Rest(0.5)
	Check(math.abs(Z.yards - 10) < 0.01 and Gold() == 3 and camera == 5, ("a scroll over the picture: on to Medium in it (%.1f), and it stays"):format(Z.yards))
	Rest(3)
	Check(math.abs(Z.yards - 10) < 0.01, "...still there later")
	camera = 12
	Rest(2)
	Check(math.abs(Z.yards - 12) < 0.06, "...till your camera moves")

	-- The stops: dragged and clicked.
	local shown, x = {}, 0
	ns.WheelZoomShow = function(yards) shown[#shown + 1] = yards return yards end
	GetCursorPosition = function() return x * line:GetEffectiveScale() + (line:GetLeft() or 0), 0 end
	local dot = line.dots[3]
	x = 270
	dot:GetScript("OnMouseDown")(dot, "LeftButton")
	x = 300
	dot:GetScript("OnUpdate")(dot, 0.1)
	dot:GetScript("OnMouseUp")(dot)
	Check(db.wheelZoomMedium > 10 and db.wheelZoomMedium < db.wheelZoomFar and shown[1] == db.wheelZoomMedium
		and db.wheelZoomSkipMedium == false, ("Medium dragged out: %s yd, short of Far, the camera sent there"):format(tostring(db.wheelZoomMedium)))
	for _, want in ipairs({ false, true }) do
		dot:GetScript("OnMouseDown")(dot, "LeftButton")
		dot:GetScript("OnMouseUp")(dot)
		Check((db.wheelZoomSkipMedium ~= true) == want, "Medium clicked: " .. (want and "on" or "off"))
	end
	-- (DynamicCam has the camera: the chip says so, nothing plays, a click changes nothing.)
	ns.FeatureYieldedTo = function(feature) return feature == "shoulderCam" and "DynamicCam" or nil end
	wheel.picture.Paint()
	Check(wheel.chip.said == "DynamicCam in charge", "DynamicCam loaded: " .. tostring(wheel.chip.said))
	dot:GetScript("OnMouseDown")(dot, "LeftButton")
	dot:GetScript("OnMouseUp")(dot)
	Check(db.wheelZoomSkipMedium ~= true, "...a stop's click does nothing")
end
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
-- luacheck: pop
