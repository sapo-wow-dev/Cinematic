-- The cameras' on/off switches (offline):
--   python -I Tools/offline/run.py Tools/offline/cameratoggles.lua [forever|retail] < /dev/null
-- 2026-12-12, the user: "could we add a control on this page to turn cams off
-- easily". Since 2026-12-26 on Auto Cams' page alone (its rows and their looks:
-- autocamspage.lua), Camera's page having a row a page. CameraManager.lua's
-- ns.FlipAutoCamera. The rule: off ticks off every scene that plays the camera,
-- each keeping its camera; on brings back just the ones that were on, or all
-- of them with none kept; other cameras' scenes untouched. Camera's rows: a
-- switch each that flips its page's own, held with the Camera page off.
-- Says PASS or FAIL per check; exit 1 on any FAIL.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local timers = {}
local function RunTimers()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
end
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
end)
RunTimers()
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
if ns.MakeLazyPages then ns.MakeLazyPages("cameratoggles test") end
RunTimers()
ns.OpenOptions("Cameras")
RunTimers()
local db = ns.GetDB()
db.cameraModes, db.cameraScenes, db.cameraAuto = true, true, true
local function Flip(id)
	ns.FlipAutoCamera(id)
	RunTimers()
end
-- Each scene's row, its camera and on or off, as text.
local function Scenes(only)
	local list = {}
	for _, row in ipairs(ns.CameraRowOrder()) do
		local camera = tostring(ns.CameraRowValue(row, "camera"))
		if not only or camera == only then
			list[#list + 1] = row .. "=" .. camera .. (ns.CameraRowOn(row) and "+" or "-")
		end
	end
	return table.concat(list, " ")
end
local function Rows(camera)
	local list = {}
	for _, row in ipairs(ns.CameraRowOrder()) do
		if tostring(ns.CameraRowValue(row, "camera")) == camera then list[#list + 1] = row end
	end
	return list
end
local function OnCount(rows)
	local n = 0
	for _, row in ipairs(rows) do if ns.CameraRowOn(row) then n = n + 1 end end
	return n
end

-- Off and on again: every camera some scene plays, in turn, the scenes as they were.
local cameras, several = {}, nil
for _, row in ipairs(ns.CameraRowOrder()) do
	local id = ns.CameraOfValue(ns.CameraRowValue(row, "camera"))
	if id and ns.CameraRowTrigger(row) and not ns.VisionOwnsScene(row) and not cameras[id] then
		cameras[id] = true
		cameras[#cameras + 1] = id
	end
end
Check(#cameras >= 8, ("%d cameras played by a scene: %s"):format(#cameras, table.concat(cameras, ", ")))
for _, id in ipairs(cameras) do
	local before, was = Scenes(), OnCount(Rows(id)) > 0
	if not was then Flip(id) end -- (the chat camera starts off: on first)
	local on = Scenes()
	Check(OnCount(Rows(id)) > 0, id .. ": on")
	Flip(id)
	local off = Scenes()
	Check(OnCount(Rows(id)) == 0 and off ~= on, id .. ": switched off")
	Check(off:gsub("[+-]", "") == on:gsub("[+-]", ""), id .. ": off, its scenes keep their cameras")
	Flip(id)
	Check(Scenes() == on, id .. ": on again, the scenes as they were")
	if not was then
		Flip(id)
		Check(Scenes() == before, id .. ": off again, as it started")
	end
end

-- A camera several scenes play, one of them off by hand: that one stays off.
for _, camera in ipairs({ "cozy", "vista", "afk", "chat", "quest", "tele" }) do
	if not several and #Rows(camera) > 1 and cameras[camera] then several = camera end
end
Check(several ~= nil, "a camera several scenes play: " .. tostring(several))
if several then
	local rows = Rows(several)
	for _, row in ipairs(rows) do ns.EditScene(row, function() ns.SetCameraRowOn(row, true) end) end
	ns.EditScene(rows[1], function() ns.SetCameraRowOn(rows[1], false) end)
	local want = Scenes()
	Check(OnCount(rows) == #rows - 1, several .. ": one of its scenes off by hand")
	local others = Scenes():gsub("%S+=" .. several .. "[+-]", "")
	Flip(several)
	Check(OnCount(rows) == 0, ("%s: off, all its %d scenes off"):format(several, #rows))
	Check(Scenes():gsub("%S+=" .. several .. "[+-]", "") == others, several .. ": other cameras' scenes untouched")
	Flip(several)
	Check(Scenes() == want and not ns.CameraRowOn(rows[1]), several .. ": on again, the one off by hand still off")
	-- None kept (all ticked off on the Scenes page): on turns them all on.
	for _, row in ipairs(rows) do ns.EditScene(row, function() ns.SetCameraRowOn(row, false) end) end
	db.groupKept = nil
	Flip(several)
	Check(OnCount(rows) == #rows, ("%s: none kept, on turns on all %d"):format(several, #rows))
	-- Kept scenes that play another camera now: all of its own on, not none.
	for _, row in ipairs(rows) do ns.EditScene(row, function() ns.SetCameraRowOn(row, false) end) end
	db.groupKept = { ["camera:" .. several] = { Gone = true } }
	Flip(several)
	Check(OnCount(rows) == #rows, several .. ": kept scenes gone, on turns on all of its own")
end

-- Camera's page: each row's switch flips its page's own setting and only that; held with the Camera page off.
do
	local list, rows = ns.hubCardsMade.Camera, 0
	local KEYS = { "cameraModes", "cameraAuto", "cameraScenes", "cameraTriggers", "cameraScriptsPage", "cameraShots", "shoulderCam" }
	local function Saved()
		local text = {}
		for i, key in ipairs(KEYS) do text[i] = key .. "=" .. tostring(db[key] and true or false) end
		return text
	end
	for _, card in ipairs(list and list.cards or {}) do
		local page = card.entry.open
		local switch = list.dots[page]
		rows = rows + 1
		Check(switch ~= nil and switch:IsShown(), page .. ": a switch")
		if switch then
			list.Refresh()
			local was, scenes = Saved(), Scenes()
			local on = switch.on
			switch:GetScript("OnClick")(switch, "LeftButton")
			RunTimers()
			list.Refresh()
			local now, changed = Saved(), {}
			for i in ipairs(KEYS) do if now[i] ~= was[i] then changed[#changed + 1] = KEYS[i] end end
			Check((switch.on and true or false) ~= (on and true or false), page .. ": a click flips it, drawn so")
			Check(#changed <= 1, page .. ": one setting only: " .. table.concat(changed, ","))
			if page == "Camera/Cameras" then
				Check(changed[1] == "cameraAuto" and Scenes() == scenes, "Auto Cams: cameraAuto, no camera's own switch: " .. table.concat(changed, ","))
			end
			switch:GetScript("OnClick")(switch, "LeftButton")
			RunTimers()
			Check(table.concat(Saved()) == table.concat(was), page .. ": back")
			db.cameraModes = false
			list.Refresh()
			local held = table.concat(Saved())
			switch:GetScript("OnClick")(switch, "LeftButton")
			Check(table.concat(Saved()) == held, page .. ": Camera off, a click changes nothing")
			db.cameraModes = true
			list.Refresh()
		end
	end
	Check(rows == (client == "retail" and 5 or 4), rows .. " rows on Camera's page")
end

print(failed == 0 and "cameratoggles: all passed" or ("cameratoggles: %d FAILED"):format(failed))
if failed > 0 then os.exit(1) end
