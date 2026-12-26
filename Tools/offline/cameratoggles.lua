-- The on/off switches under the cameras' icons on Camera > General (offline):
--   python -I Tools/offline/run.py Tools/offline/cameratoggles.lua [forever|retail] < /dev/null
-- 2026-12-12, the user: "could we add a control on this page to turn cams off
-- easily ... under each icon a simple toggle". CameraManager.lua's TileSwitch
-- and FlipCamera. The rule: off ticks off every scene that plays the camera,
-- each keeping its camera; on brings back just the ones that were on, or all
-- of them with none kept; other cameras' scenes untouched; no switch on a
-- camera no scene plays or on + New camera; held (greyed, a click does
-- nothing) with the Camera page or the Scenes page off; a Special Cam's flips
-- its page's switch; a click on the tile still opens the camera's tab.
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
-- (2026-12-18, the user: General is the Special Cams only, the cameras are Camera > Auto
-- Cams' page, id "Camera/Cameras": two canvases, `general` and `canvas`.)
ns.OpenOptions("Cameras")
RunTimers()
local db = ns.GetDB()
db.cameraModes, db.cameraScenes = true, true
local general = ns.settingsCanvases.Cameras
general.cameraGrid.Refresh()
local canvas = general -- (the cameras' rows are General's alone since 2026-12-25; Auto Cams' page: autocamspage.lua)

local function TileOf(id)
	for _, tile in ipairs(canvas.cameraTiles) do
		if tile:IsShown() and tile.script and tile.script.id == id then return tile end
	end
end
local function SpecialOf(page)
	for _, tile in ipairs(general.specialTiles) do
		if tile:IsShown() and tile.page == page then return tile end
	end
end
local function Click(tile, button)
	tile.switch:GetScript("OnClick")(tile.switch, button or "LeftButton")
	RunTimers()
end
local function Redraw() canvas.cameraGrid.Refresh() end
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

-- Every camera tile: a switch that says on or off, or none.
local cameras, several = {}, nil
for _, tile in ipairs(canvas.cameraTiles) do
	if tile:IsShown() then
		local id = tile.script and tile.script.id
		local shown = tile.switch ~= nil and tile.switch:IsShown()
		if not id then
			Check(not shown, "+ New camera: no switch")
		elseif tile.count:GetText() == ns.L["Not used"] then
			Check(not shown, id .. ": in no scene, no switch")
		else
			Check(shown and (tile.count:GetText() or "") == "", id .. ": a switch in place of its On or Off word")
			cameras[#cameras + 1] = id
		end
	end
end
Check(#cameras >= 8, ("%d cameras with a switch: %s"):format(#cameras, table.concat(cameras, ", ")))

-- Off and on again: every camera in turn, the scenes as they were.
for _, id in ipairs(cameras) do
	local before, was = Scenes(), TileOf(id).switch.on
	if not was then Click(TileOf(id)) end -- (the chat camera starts off: on first)
	local on = Scenes()
	Check(TileOf(id).switch.on == true, id .. ": on")
	Click(TileOf(id))
	local off = Scenes()
	Check(TileOf(id).switch.on == false and off ~= on, id .. ": a click turns it off")
	Check(off:gsub("[+-]", "") == on:gsub("[+-]", ""), id .. ": off, its scenes keep their cameras")
	Click(TileOf(id))
	Check(Scenes() == on and TileOf(id).switch.on == true, id .. ": on again, the scenes as they were")
	if not was then
		Click(TileOf(id))
		Check(Scenes() == before, id .. ": off again, as it started")
	end
end

-- A camera several scenes play, one of them off by hand: that one stays off.
for _, camera in ipairs({ "cozy", "vista", "afk", "chat", "quest", "tele" }) do
	if not several and #Rows(camera) > 1 and TileOf(camera) then several = camera end
end
Check(several ~= nil, "a camera several scenes play: " .. tostring(several))
if several then
	local rows = Rows(several)
	for _, row in ipairs(rows) do ns.EditScene(row, function() ns.SetCameraRowOn(row, true) end) end
	ns.EditScene(rows[1], function() ns.SetCameraRowOn(rows[1], false) end)
	Redraw()
	local want = Scenes()
	Check(TileOf(several).switch.on == true, several .. ": one of its scenes off, still on")
	local others = Scenes():gsub("%S+=" .. several .. "[+-]", "")
	Click(TileOf(several))
	Check(OnCount(rows) == 0, ("%s: off, all its %d scenes off"):format(several, #rows))
	Check(Scenes():gsub("%S+=" .. several .. "[+-]", "") == others, several .. ": other cameras' scenes untouched")
	Click(TileOf(several))
	Check(Scenes() == want and not ns.CameraRowOn(rows[1]), several .. ": on again, the one off by hand still off")
	-- None kept (all ticked off on the Scenes page): on turns them all on.
	for _, row in ipairs(rows) do ns.EditScene(row, function() ns.SetCameraRowOn(row, false) end) end
	db.groupKept = nil
	Redraw()
	Click(TileOf(several))
	Check(OnCount(rows) == #rows, ("%s: none kept, on turns on all %d"):format(several, #rows))
	-- Kept scenes that play another camera now: all of its own on, not none.
	for _, row in ipairs(rows) do ns.EditScene(row, function() ns.SetCameraRowOn(row, false) end) end
	db.groupKept = { ["camera:" .. several] = { Gone = true } }
	Redraw()
	Click(TileOf(several))
	Check(OnCount(rows) == #rows, several .. ": kept scenes gone, on turns on all of its own")
end

-- The grid ends with its last row: the gap under it counted too gave the page
-- a scroll bar for nothing (qf031's shots, 2026-12-12).
do
	local grid, low, height = canvas.cameraGrid, 0, nil
	grid.SetHeight = function(_, h) height = h end
	for _, tile in ipairs(canvas.cameraTiles) do
		tile.SetPoint = function(_, _, _, _, _, y) low = math.max(low, -y) end
	end
	for _, tile in ipairs(canvas.cameraTailTiles) do -- (Quick Cams' and Controls' rows, General's last)
		tile.SetPoint = function(_, _, _, _, _, y) low = math.max(low, -y) end
	end
	Redraw()
	grid.SetHeight = nil
	for _, tile in ipairs(canvas.cameraTiles) do tile.SetPoint = nil end
	for _, tile in ipairs(canvas.cameraTailTiles) do tile.SetPoint = nil end
	Check(low > 0 and height == low + 24, ("the grid %s tall, its last row from %s (24 tall)"):format(tostring(height), low))
end

-- The rows (2026-12-18, the user: "more in line with our other menu"): gold headings in order
-- Special Cams, Automatic cameras, Your cams (last); built-in cameras under Automatic, a
-- camera of yours under Your cams, + New camera the very last row; flat 24 high rows, two
-- columns, none on another.
do
	local made = ns.AddCameraScript and ns.AddCameraScript(nil, "My test camera")
	Check(made ~= nil, "a camera of yours is made")
	Redraw()
	-- (The offline frames keep no points: each SetPoint's place is noted as the grid is laid out.)
	local at = {}
	local function Note(frame)
		frame.SetPoint = function(self, _, _, _, x, y) at[self] = { x or 0, -(y or 0) } end
	end
	for _, tile in ipairs(canvas.cameraTiles) do Note(tile) end
	for _, head in ipairs(canvas.cameraGroupHeads) do Note(head) end
	Redraw()
	local function Top(frame) return at[frame][1], at[frame][2] end
	local heads, names = {}, {}
	for _, head in ipairs(canvas.cameraGroupHeads) do
		if head:IsShown() then heads[#heads + 1] = { text = head.text:GetText(), y = at[head][2] } end
	end
	table.sort(heads, function(a, b) return a.y < b.y end)
	for _, head in ipairs(heads) do names[#names + 1] = head.text end
	local want = "Special Cams, Automatic cameras, Your cams, Quick Cams, Controls"
	Check(table.concat(names, ", ") == want, "headings in order: " .. table.concat(names, ", "))
	local mineY, builtinMax, newY = nil, 0, nil
	for _, tile in ipairs(canvas.cameraTiles) do
		if tile:IsShown() then
			local _, y = Top(tile)
						if not tile.script then newY = y
			elseif not tile.script.builtin then mineY = math.min(mineY or y, y)
			else builtinMax = math.max(builtinMax, y) end
		end
	end
	-- (196: the Special Cams' heading and row, the heading's 26, then 4 rows' 26 each: nine cameras, the teleport and
	-- death ones on their Visions' pages.)
	Check(builtinMax == 196,"built-ins in rows 26 apart (24 high, 2 between), the last row at " .. builtinMax)
	Check(mineY and mineY > builtinMax and newY and newY >= mineY, ("Your cams last: built-ins to y %s, yours at %s, + New camera at %s"):format(
		tostring(builtinMax), tostring(mineY), tostring(newY)))
	local columns = {}
	for _, tile in ipairs(canvas.cameraTiles) do
		if tile:IsShown() then columns[select(1, Top(tile))] = true end
	end
	local n = 0
	for _ in pairs(columns) do n = n + 1 end
	Check(n == 2, n .. " columns of rows")
	-- General (2026-12-18, the user: "auto cams rows were removed from this page"): the same rows
	-- under the Special Cams, in order (222 = Special Cams' heading and row, then the rows), no cards under.
	do
		local gat = {}
		local function Note(frame) frame.SetPoint = function(self, _, _, _, _, y) gat[self] = -(y or 0) end end
		for _, head in ipairs(general.cameraGroupHeads) do Note(head) end
		for _, tile in ipairs(general.cameraTiles) do Note(tile) end
		general.cameraGrid.Refresh()
		local gheads, gnames, gmax = {}, {}, 0
		for _, head in ipairs(general.cameraGroupHeads) do
			if head:IsShown() then gheads[#gheads + 1] = { text = head.text:GetText(), y = gat[head] or 0 } end
		end
		table.sort(gheads, function(a, b) return a.y < b.y end)
		for _, head in ipairs(gheads) do gnames[#gnames + 1] = head.text end
		for _, tile in ipairs(general.cameraTiles) do
			if tile:IsShown() and tile.script and tile.script.builtin then gmax = math.max(gmax, gat[tile] or 0) end
		end
		-- (Quick Cams' band and Controls' last, 2026-12-22, the user: General lists the Camera folder in its left list's order.)
		Check(table.concat(gnames, ", ") == "Special Cams, Automatic cameras, Your cams, Quick Cams, Controls",
			"General: headings in order: " .. table.concat(gnames, ", "))
		Check(gmax == 196, "General: built-ins in rows 26 apart under the Special Cams, the last row at " .. gmax)
		for _, head in ipairs(general.cameraGroupHeads) do head.SetPoint = nil end
		for _, tile in ipairs(general.cameraTiles) do tile.SetPoint = nil end
	end
	for _, tile in ipairs(canvas.cameraTiles) do tile.SetPoint = nil end
	for _, head in ipairs(canvas.cameraGroupHeads) do head.SetPoint = nil end
	ns.DeleteCameraScript(made.id)
	Redraw()
end

-- Held: the Camera page off, the Scenes page off.
for _, key in ipairs({ "cameraModes", "cameraScenes" }) do
	db[key] = false
	Redraw()
	local before, tile = Scenes(), TileOf("flight")
	Check(tile.switch.why ~= nil and tile.switch.on == false, key .. " off: the switches greyed: " .. tostring(tile.switch.why))
	Click(tile)
	Check(Scenes() == before, key .. " off: a click changes nothing")
	db[key] = true
	Redraw()
	Check(TileOf("flight").switch.why == nil and TileOf("flight").switch.on, key .. " on again: as it was")
end

-- The Special Cams: their page's switch (General is the page shown for it: its tiles repaint
-- only while it shows).
ns.OpenOptions("Cameras")
RunTimers()
for _, page in ipairs(client == "retail" and { "Shoulder Cam", "Skyriding Cam" } or { "Shoulder Cam" }) do
	local tile = SpecialOf(page)
	local key = ns.PageSwitchKey(page)
	Check(tile ~= nil and key ~= nil and tile.switch ~= nil and tile.switch:IsShown(), page .. ": a switch (" .. tostring(key) .. ")")
	if tile and tile.switch then
		local was = db[key]
		Click(tile)
		Check((db[key] and true or false) ~= (was and true or false) and tile.switch.on == (db[key] and true or false),
			page .. ": a click flips its page, the switch drawn so")
		Click(tile)
		Check((db[key] and true or false) == (was and true or false), page .. ": back")
	end
end

-- The rest of the tile opens the camera's page on Auto Cams.
TileOf("fish"):GetScript("OnClick")(TileOf("fish"), "LeftButton")
RunTimers()
local view, cam = ns.autoCams.State()
Check(view == "camera" and cam == "fish", "a click on the tile itself opens the camera's page: " .. tostring(view) .. " " .. tostring(cam))
Check(TileOf("tele") == nil and TileOf("death") == nil, "no teleport or death camera")

print(failed == 0 and "cameratoggles: all passed" or ("cameratoggles: %d FAILED"):format(failed))
if failed > 0 then os.exit(1) end
