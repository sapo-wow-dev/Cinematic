-- Camera > Auto Cams, the one page (offline), on both clients:
--   python -I Tools/offline/run.py Tools/offline/autocamspage.lua [forever|retail] < /dev/null
-- 2026-12-25, the user: "Build it all". The rules: a row a camera, its switch what its triggers and scenes say; a
-- trigger off leaves the others as they were; the teleport and death cameras aren't here (their Vision pages); every
-- setting a movement row changes has a default; what's saved is what the old Scenes page saved.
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
local failed, passed = 0, 0
local function Check(ok, text)
	if ok then passed = passed + 1 else failed = failed + 1 print("FAIL " .. text) end
end
local db = ns.GetDB()
db.cameraModes, db.cameraAuto, db.cameraScenes, db.cameraTriggers, db.cameraScriptsPage = true, true, true, true, true
ns.OpenOptions("Camera/Cameras")
RunTimers()
if not ns.autoCams then ns.MakeLazyPages("autocamspage test") end
RunTimers()
local A = ns.autoCams
if not A then print("FAIL the page wasn't made") os.exit(1) end
local P = A.P
local function Model() return A.Model() end
local function Entry(cam, key)
	for _, each in ipairs(Model()[cam]) do if each.key == key or each.lib and each.lib == key then return each end end
end
local function On(cam)
	local list = {}
	for _, each in ipairs(Model()[cam]) do if A.EntryOn(each) then list[#list + 1] = each.key or each.lib or each.row end end
	table.sort(list)
	return table.concat(list, ",")
end

-- The rows.
local rows = {}
for id, row in pairs(A.Rows) do if not row.when or row.when() then rows[#rows + 1] = id end end
table.sort(rows)
Check(table.concat(rows, ",") == "afk,chat,cozy,fish,flight,indoor,quest,run,u1,vista,walk", "home: ours, and Slow orbit, the one yours starts with cameras: " .. table.concat(rows, ","))
Check(#Model().tele.rows == 0 and #Model().death.rows == 0, "no teleport or death camera")
for cam, list in pairs(A.Moves) do Check(list ~= nil, cam) end

-- Every camera's page shows, and every setting on it has a default.
for _, id in ipairs(rows) do
	local ok, err = pcall(A.Show, "camera", id)
	Check(ok, id .. "'s page opens " .. tostring(err))
	local view, cam = A.State()
	Check(view == "camera" and cam == id, id .. "'s page shows it")
	for _, card in ipairs(P.cards) do
		for _, line in ipairs(card.lines or {}) do
			if line.sub and line:IsShown() then P.Open(line, true) end
		end
	end
	-- (+ More only where it opens something: not on the Indoors camera.)
	-- (Its card asked, up from the button: the stand-in's IsVisible doesn't look at the parents.)
	local host, more = P.camMoreButton:GetParent(), nil
	for _, card in ipairs(P.cards) do if card.host == host then more = card end end
	Check(more and (more.frame:IsShown() and true or false) == (id ~= "indoor"), id .. "'s + More")
	local _, now, total = P.PictureNow()
	Check(type(now) == "number" and type(total) == "number" and total > 0, id .. "'s picture has moves")
end
local seen = 0
for key in pairs(P.controls) do
	if type(key) == "string" and not key:find(" ") then
		seen = seen + 1
		Check(ns.DEFAULTS[key] ~= nil, "a default for " .. key)
	end
end
Check(seen > 40, "settings on the page: " .. seen)

-- A trigger off and on: only that one changes.
for _, cam in ipairs(rows) do
	for _, each in ipairs(Model()[cam]) do
		local key = each.key
		if key and A.EntryOn(each) then
			local before = On(cam)
			A.SetEntry(each, false)
			local after = Entry(cam, key)
			Check(after ~= nil and not A.EntryOn(after), cam .. ": " .. key .. " off")
			local want = {}
			for one in before:gmatch("[^,]+") do if one ~= key then want[#want + 1] = one end end
			Check(On(cam) == table.concat(want, ","), cam .. ": the others kept, without " .. key .. ": " .. On(cam))
			if after then A.SetEntry(after, true) end
			Check(On(cam) == before, cam .. ": " .. key .. " back on: " .. before .. " / " .. On(cam))
		end
	end
	-- (All off one by one, then one on: that one alone.)
	local all = On(cam)
	for one in all:gmatch("[^,]+") do A.SetEntry(Entry(cam, one), false) end
	Check(On(cam) == "" and not A.CamOn(cam), cam .. ": every trigger off, the camera's off")
	local first = all:match("[^,]+")
	if first then
		A.SetEntry(Entry(cam, first), true)
		Check(On(cam) == first, cam .. ": one back on, alone: " .. On(cam))
		for one in all:gmatch("[^,]+") do A.SetEntry(Entry(cam, one), true) end
		Check(On(cam) == all, cam .. ": all back")
	end
	-- Its switch.
	Model()
	A.FlipCam(cam)
	Model()
	Check(not A.CamOn(cam) or all == "", cam .. ": switched off")
	A.FlipCam(cam)
	Check(all == "" or On(cam) == all, cam .. ": switched on again, as it was: " .. On(cam))
	if all == "" then Check(A.CamOn(cam) ~= nil, cam) end
end

-- Where: a tick is what the grids save, Always turned into the rest.
do
	local id = Model().cozy.main
	local key = ns.CameraRowKey(id)
	A.Show("camera", "cozy")
	local where = A.Where
	Check(where:IsShown(), "cozy: a Where row")
	local words = ns.SceneWhereWords(id)
	Check(type(words) == "string" and words ~= "", "Where in words: " .. tostring(words))
	local sub = where.sub.lines[1]
	local city
	for _, chip in ipairs(sub.chips) do if chip.words:GetText() == ns.L["Cities"] then city = chip end end
	Check(city ~= nil, "a Cities chip")
	if city then
		local was = ns.IsPlaceShowOn("cityShow", key) or ns.CameraRowAlways(id)
		city:GetScript("OnClick")(city)
		Check((ns.IsPlaceShowOn("cityShow", key) and true or false) ~= was, "Cities ticked the other way")
		city:GetScript("OnClick")(city)
		Check((ns.IsPlaceShowOn("cityShow", key) and true or false) == was, "and back")
	end
	db.cameraRows[id .. ".always"] = true
	Check(ns.SceneWhereWords(id) == ns.L["Everywhere"], "Always: Everywhere")
	if city then
		city:GetScript("OnClick")(city)
		Check(not ns.CameraRowAlways(id) and not ns.IsPlaceShowOn("cityShow", key) and ns.IsPlaceShowOn("worldShow", key)
			and ns.IsCombatShowOn(key), "Always, Cities off: the rest kept, combat too")
		Check(ns.SceneWhereWords(id):find(ns.L["Cities"], 1, true) ~= nil, "in words: " .. ns.SceneWhereWords(id))
	end
	db.cameraRows[id .. ".always"] = nil
end

-- A trigger of your own: added, on, off, removed with nothing left behind.
for _, kind in ipairs(ns.CUSTOM_TRIGGER_KINDS) do
	local before = On("cozy")
	local lib = A.AddKind(kind.value, "cozy")
	Check(lib ~= nil and Entry("cozy", lib) ~= nil and A.EntryOn(Entry("cozy", lib)), "yours added and on: " .. kind.value)
	if lib then
		A.Show("camera", "cozy")
		A.SetEntry(Entry("cozy", lib), false)
		Check(On("cozy") == before, kind.value .. " off, the rest kept: " .. On("cozy"))
		A.SetEntry(Entry("cozy", lib), true)
		A.Remove(Entry("cozy", lib))
		Check(Entry("cozy", lib) == nil and not ns.IsLibTrigger(lib) and On("cozy") == before, kind.value .. " removed")
	end
end
-- One of ours brought to another camera and sent home.
do
	local before, home = On("vista"), On("cozy")
	A.Bring("Campfire", "vista")
	Check(Entry("vista", "Campfire") ~= nil and A.EntryOn(Entry("vista", "Campfire")) and Entry("cozy", "Campfire") == nil,
		"Campfire brought to the vista camera")
	Check(On("vista") == (before == "" and "Campfire" or On("vista")), "vista's: " .. On("vista"))
	A.SendHome("Campfire")
	Check(Entry("cozy", "Campfire") ~= nil and On("vista") == before and On("cozy") == home, "and back: " .. On("cozy") .. " / " .. home)
end

-- The lists.
A.Show("order")
local list = ns.TriggerOrderItems()
Check(#list > 5 and #A.Order >= #list, "Which goes first: " .. #list)
for _, item in ipairs(list) do Check(item.ours ~= "Hearth" and item.ours ~= "Death", "no " .. item.name .. " in it") end
local a, b = list[2].name, list[3].name
ns.MoveTriggerOrder(3, -1)
list = ns.TriggerOrderItems()
Check(list[2].name == b and list[2].name ~= a, "moved up")
ns.ResetOursOrder()
list = ns.TriggerOrderItems()
Check(list[2].name == a, "ours put back")
A.Show("log")
Check(A.State() == "log", "What started lately opens")
A.Show("home")

-- A camera of yours: a row, its page, gone with it.
local mine = ns.AddCameraScript(nil, "Mine")
A.Show("camera", mine.id)
Check(select(2, A.State()) == mine.id and A.Rows[mine.id] ~= nil, "a new camera's page and row")
local lib = A.AddKind("emote", mine.id)
Check(lib and On(mine.id) == lib, "its first trigger")
ns.DeleteCameraScript(mine.id)
P.manager.Deleted()
Check(A.State() == "home" and Model()[mine.id] == nil, "deleted: back home")

-- + More opened below the window's edge: the page scrolls just far enough, its button never past the top.
do
	local canvas, P = ns.settingsCanvases["Camera/Cameras"], A.P
	local real, now, range = canvas.scroll, 0, 500
	local function At(frame, top, bottom)
		rawset(frame, "GetTop", function() return top + now end)
		rawset(frame, "GetBottom", function() return bottom + now end)
		rawset(frame, "IsVisible", function() return true end)
	end
	canvas.scroll = { GetTop = function() return 600 end, GetBottom = function() return 200 end,
		GetVerticalScrollRange = function() return range end, GetVerticalScroll = function() return now end,
		SetVerticalScroll = function(_, y) now = y end }
	local after = C_Timer.After
	C_Timer.After = function(_, fn) fn() end
	for _, case in ipairs({ { "below the edge", 230, 40, 500, 170 }, { "taller than the view", 230, -400, 500, 366 },
		{ "already in view", 500, 300, 500, 0 }, { "never past the page's end", 230, 40, 90, 90 } }) do
		now, range = 0, case[4]
		At(P.moreButton, case[2], case[2] - 24)
		At(P.moreCard.frame, case[2] - 28, case[3])
		P.moreOpen = false
		P.moreButton:GetScript("OnClick")(P.moreButton, "LeftButton")
		Check(P.moreOpen and now == case[5], ("+ More, %s: scrolled %d of %d"):format(case[1], now, case[5]))
		now = 0
		P.moreButton:GetScript("OnClick")(P.moreButton, "LeftButton")
		Check(not P.moreOpen and now == 0, "+ More closed: no scroll")
	end
	C_Timer.After, canvas.scroll = after, real
end
print(("%s: %d passed, %d failed"):format(client, passed, failed))
if failed > 0 then os.exit(1) end
print("ALL PASS")
