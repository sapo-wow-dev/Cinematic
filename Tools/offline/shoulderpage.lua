-- The Shoulder Cam page as rebuilt on 2026-12-09 (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/shoulderpage.lua <forever|retail>
-- Offsets first (Horizontal offset, Vertical offset), Turning its own tab,
-- each tab's switch keeping the name it had by its old place (switchId), and
-- every offset slider applying the Shoulder Cam as it moves (the lag the
-- user saw: the slider only saved it, the driver read it up to 0.5 s later).
-- In game: /cine debug shoulderpage (Dev/ShoulderCamTest.lua). Says PASS or
-- FAIL per check.
-- luacheck: push ignore 111 112 113
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)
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
Check(page ~= nil and page.hosts ~= nil, "the page gives its tabs (ns.shoulderCamPage)")
if not page then os.exit(1) end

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
local first, turning = page.hosts[1], page.hosts[page.TURNING_TAB]
Check(page.TURNING_TAB == 2, "Turning is the second tab")
for _, key in ipairs({ "shoulderCamSpot", "shoulderCamHeight", "shoulderCamSide", "shoulderCamSpotFar",
	"shoulderCamSpotFarAt", "shoulderCamSwapTime", "shoulderCamPauseTime", "shoulderCamBackAfter",
	"shoulderCamFakeSelf", "shoulderCamSelfTime" }) do
	Check(Find(first, key) ~= nil and Find(turning, key) == nil, "first tab: " .. key)
end
for _, key in ipairs({ "shoulderCamEscTarget", "shoulderCamTalkIn", "shoulderCamTalkOut", "shoulderCamTalkTime",
	"shoulderCamTargetBack", "shoulderCamSoftGlide" }) do
	Check(Find(turning, key) ~= nil and Find(first, key) == nil, "Turning tab: " .. key)
end
-- (Head sway third on Forever since 2026-12-11, no tab on retail yet:
-- Tools/offline/headsway.lua checks it.)
local follow = page.HEAD_SWAY_TAB and 4 or 3
Check(page.HEAD_SWAY_TAB == (client ~= "retail" and 3 or nil), "Head sway is the third tab on Forever, none on retail ("
	.. tostring(page.HEAD_SWAY_TAB) .. ")")
Check(Find(page.hosts[follow], "shoulderCamFrames") ~= nil, "Follow HUD is tab " .. follow)
Check(Find(page.hosts[follow + 1], "shoulderCamAllowVista") ~= nil, "Cameras is tab " .. (follow + 1))

-- The labels.
local spot, height = Find(first, "shoulderCamSpot"), Find(first, "shoulderCamHeight")
Check(spot and spot.searchLabel == "Horizontal offset", "Side on screen is Horizontal offset (" .. tostring(spot and spot.searchLabel) .. ")")
Check(height and height.searchLabel == "Vertical offset", "Height on screen is Vertical offset (" .. tostring(height and height.searchLabel) .. ")")

-- Each tab's switch: its old name kept, Turning its own.
ns.MapTabContainers()
local function Under(key) return tostring(ns.PageSwitchOf(key)) end
Check(Under("shoulderCamAllowVista") == "tabOn:Shoulder Cam/page:3", "Cameras' switch still page:3 (" .. Under("shoulderCamAllowVista") .. ")")
Check(Under("shoulderCamSpot") == "tabOn:Shoulder Cam/page:1", "the first tab's switch still page:1 (" .. Under("shoulderCamSpot") .. ")")
Check(Under("shoulderCamTalkIn") == "tabOn:Shoulder Cam/page:turning", "Turning's own switch (" .. Under("shoulderCamTalkIn") .. ")")
Check(Under("tabOn:Shoulder Cam/page:turning") == "shoulderCam", "Turning's switch under the page's (" .. Under("tabOn:Shoulder Cam/page:turning") .. ")")

-- Every offset slider applies as it moves.
local applied = 0
local real = ns.ApplyShoulderCam
ns.ApplyShoulderCam = function() applied = applied + 1 end
for _, each in ipairs({ { "shoulderCamSpot", 25 }, { "shoulderCamHeight", 50 }, { "shoulderCamSpotFar", 15 },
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

-- The little screen: you left of the middle over the right shoulder, right over the left, lower with the tilt.
local preview = page.preview
Check(preview ~= nil and preview.you ~= nil, "the little screen is made")
if preview then
	-- (The stand-in frames keep no points: the portrait's last SetPoint kept here.)
	local point = {}
	preview.you.SetPoint = function(_, ...) point = { ... } end
	local function Spot() return tonumber(point[4]) or 0, tonumber(point[5]) or 0 end
	ns.db.shoulderCamSide, ns.db.shoulderCamSpot, ns.db.shoulderCamSpotFar, ns.db.shoulderCamHeight = "right", 0.2, false, 0
	preview.Paint()
	local x, y = Spot()
	Check(x < 0 and math.abs(y) < 1e-6, ("right shoulder, no tilt: left of the middle, level (%.1f, %.1f)"):format(x, y))
	ns.db.shoulderCamSide = "left"
	preview.Paint()
	local x2 = Spot()
	Check(math.abs(x2 + x) < 1e-6, ("left shoulder: the same distance right (%.1f)"):format(x2))
	ns.db.shoulderCamHeight = 1
	preview.Paint()
	local _, y2 = Spot()
	Check(y2 < 0, ("Vertical offset 100%%: lower (%.1f)"):format(y2))
	ns.db.shoulderCamSpot = 0.4
	preview.Paint()
	local x3 = Spot()
	Check(x3 > x2, ("Horizontal offset 40%%: further out than 20%% (%.1f against %.1f)"):format(x3, x2))
end

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
