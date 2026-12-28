-- Camera > Auto Cams, one page (the mock Tools/auto-cams-one-page-mock.src.html): every camera that plays by itself,
-- a row each, under a picture of the one picked; a camera's own page with what starts it, where, and how it moves.
-- It stands over the same saved settings as before: a trigger here is a member of a scene (CameraRows.lua), a source
-- of one (CustomTriggers.lua) or a copy. The step editor (Camera Scripts) and a trigger's Only if and timing (Trigger
-- Settings) are still their own pages, opened from here.
-- (The teleport and death cameras are Teleport Vision's and Death Vision's. Here only when something else plays them.)
-- Cost: nothing outside the open page. What's on each camera is read once a Refresh (~30 rows, a small table each),
-- not while a slider's dragged; the picture works out its camera's moves once a change, then places one camera, two
-- lines and a dot of its trail a frame while the page is in view.
local _, ns = ...
local CreateFrame = ns.TimedFile("Camera/AutoCamsPage.lua")
ns.Module("cameras", function()
if not ns.CardPage then return end
local L = ns.L

local W, HIGH, HEAD, ROW_H = ns.CARD_WIDTH, 130, 38, 36
local EMPTY = {}
local GRAY = { 0.565, 0.565, 0.585 }
local function DB() return ns.GetDB() end

local function Words(parent, font, words, point, x)
	local text = parent:CreateFontString(nil, "OVERLAY", font)
	if point then text:SetPoint(point, parent, point, x or 0, 0) end
	text:SetWordWrap(false)
	text:SetText(words or "")
	text.searchSkip = true
	return text
end

-- Where a scene plays ------------------------------------------------------------------------------------------
local PLACES = { { "worldShow", "Open world" }, { "cityShow", "Cities" }, { "instanceShow", "Instances" },
	{ "bgShow", "BGs & arenas" }, { "groupShow", "Grouped" } }
local function Omits(id, list)
	local trigger = ns.CameraRowTrigger(id)
	local never = trigger and trigger.cameras and ns.CAMERA_OFF_NEVER[ns.CameraValueMode(trigger.cameras[1])]
	return never and (list == "bgShow" and never.BGs or list == "instanceShow" and never.Instances) and true or false
end
local function RuleOf(id)
	local rules = DB().frameRules
	local rule = rules and rules[ns.CameraRowKey(id)]
	return type(rule) == "string" and rule:find("%S") and rule or nil
end
local function LeaderOf(id)
	local follow = DB().rowFollow
	return follow and follow[ns.CameraRowKey(id)] or nil
end
-- (As the scene goes by it: its own, else its camera's.)
local function PlaceOn(id, list)
	ns.CameraRowFollow(id)
	if Omits(id, list) then return false end
	return ns.CameraRowAlways(id) or ns.IsPlaceShowOn(list, ns.CameraRowKey(id)) and true or false
end
local function CombatOn(id)
	ns.CameraRowFollow(id)
	return ns.CameraRowAlways(id) or ns.IsCombatShowOn(ns.CameraRowKey(id)) and true or false
end
local function RowName(id)
	local own = DB().cameraRows[id .. ".name"]
	if type(own) == "string" and own:find("%S") then return own end
	return ns.SceneRowLabel and ns.SceneRowLabel(id) or id
end
local function Parts(id)
	local omit = { enemyShow = true, friendlyShow = true, combatShow = ns.CameraRowTrigger(id).key == "Death" or nil }
	for _, place in ipairs(PLACES) do omit[place[1]] = Omits(id, place[1]) or nil end
	local function Key() return ns.CameraRowKey(id) end
	local function SetAlways(value) DB().cameraRows[id .. ".always"] = value end
	return ns.ListRowParts(Key, ns.FRAME_COLUMNS, nil, SetAlways, { anyFight = true, omit = omit }), Key, SetAlways
end
local IS_ON = { combatShow = function(key) return ns.IsCombatShowOn(key) end }
for _, place in ipairs(PLACES) do
	local list = place[1]
	IS_ON[list] = function(key) return ns.IsPlaceShowOn(list, key) end
end
-- One tick. On Always, every other one is ticked first, so only this one changes.
local function SetTick(id, list, on)
	ns.EditScene(id, function()
		local parts, Key, SetAlways = Parts(id)
		ns.CameraRowFollow(id)
		if ns.CameraRowAlways(id) then
			parts.apply(false, { world = true, city = true, instance = true, bg = true, group = true, combat = true })
			SetAlways(false)
		end
		parts.keepFollowers(list, IS_ON[list])
		if type(DB()[list]) ~= "table" then DB()[list] = {} end
		DB()[list][Key()] = on
	end)
end
-- In words, for a line's right.
function ns.SceneWhereWords(id)
	local rule, leader = RuleOf(id), LeaderOf(id)
	if leader then
		local of = tostring(leader):match("^trig:(.+)$")
		return (L["Follows %s"]):format(of and ns.CameraRowTrigger(of) and RowName(of) or tostring(leader))
	end
	if rule then return rule end
	local names, missing, all = {}, nil, 0
	for i = 1, 4 do
		local place = PLACES[i]
		if not Omits(id, place[1]) then
			all = all + 1
			if PlaceOn(id, place[1]) then names[#names + 1] = L[place[2]] else missing = L[place[2]] end
		end
	end
	if #names == all then return L["Everywhere"] end
	if #names == all - 1 and all > 2 then return (L["Not in %s"]):format(missing) end
	if PlaceOn(id, "groupShow") then names[#names + 1] = L["Grouped"] end
	if #names == 0 then
		return ns.CameraRowTrigger(id).key ~= "Death" and CombatOn(id) and L["In combat"] or L["Nowhere"]
	end
	return table.concat(names, ", ")
end
-- The rule editor for a scene, as the grids' Edit button opens it (its row made the first time).
local ruleRows = {}
local function OpenRule(kit, holder, id, choices, changed)
	local made = ruleRows[id]
	if not made then
		local parts, Key, SetAlways = Parts(id)
		local quiet = setmetatable({ controls = {}, Refresh = kit.Refresh }, { __index = ns.GRID_KIT })
		made = ns.GridRow(quiet, holder, 0, { groups = { ns.GRID_COMBAT, ns.GRID_LOCATION }, edit = true }, {
			always = { isOn = function() return ns.CameraRowAlways(id) end, set = SetAlways }, menus = parts.menus,
			follow = { key = Key, choices = choices },
			rule = { key = Key, label = function() return RowName(id) end, grid = parts.grid, words = parts.words,
				apply = parts.apply, changed = changed },
			changed = changed })
		made.searchSkip = true
		made:Hide()
		ruleRows[id] = made
	end
	ns.CameraRowFollow(id)
	ns.OpenRuleEditor(made.RuleTarget())
end
local function RowChoices()
	local list = {}
	for _, id in ipairs(ns.CameraRowOrder()) do list[#list + 1] = { ns.CameraRowKey(id), RowName(id) } end
	return list
end

-- A chip, in the settings pages' one look (ns.PaintSoftChip, UI/CardKit.lua). button: it does something, it isn't on or off.
local function Chip(parent, words, button)
	local chip = CreateFrame("Button", nil, parent)
	chip:SetHeight(24)
	chip:SetFrameLevel(parent:GetFrameLevel() + 2)
	chip.words = Words(chip, "GameFontHighlightSmall", words, "CENTER")
	chip:SetWidth(math.ceil(chip.words:GetStringWidth()) + 20)
	function chip:Paint(on, dim)
		ns.PaintSoftChip(self, on, 11, button, dim)
		self:SetAlpha(dim and ns.CHIP_DIM or 1)
	end
	return chip
end
-- Chips one after another, in as many lines as they take; gives the height.
local function Flow(chips, frame, x0, room)
	local x, y = x0, 6
	for _, chip in ipairs(chips) do
		if chip:IsShown() then
			if x > x0 and x + chip:GetWidth() > room then x, y = x0, y + 30 end
			chip:ClearAllPoints()
			chip:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
			x = x + chip:GetWidth() + 6
		end
	end
	return y + 24 + 6
end
-- Where a scene plays, as chips: the places, then Rule (its editor), lit while one decides in their place. how: { id =
-- function giving the scene's row (nil: none), changed, combat = true (In combat and Calm Timer too), x = its left edge }.
-- frame.fit() lays it out and gives its height.
function ns.SceneWhereChips(parent, kit, how)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(W - 8, ROW_H)
	local chips = {}
	local function Held(id) return RuleOf(id) ~= nil or LeaderOf(id) ~= nil end
	local function Add(words, isOn, flip, shown, tip, button)
		local chip = Chip(frame, words, button)
		chip.isOn, chip.shown = isOn, shown
		chip:SetScript("OnClick", function()
			local id = how.id()
			if not id or how.off and how.off() then return end
			if Held(id) and chip ~= frame.rule then return end
			flip(id)
			how.changed()
			kit.Refresh()
		end)
		if tip then kit.Tooltip(chip, tip) end
		if not button then ns.SoftChipHover(chip) end
		chips[#chips + 1] = chip
		return chip
	end
	for _, place in ipairs(PLACES) do
		local list = place[1]
		Add(L[place[2]], function(id) return PlaceOn(id, list) end, function(id) SetTick(id, list, not PlaceOn(id, list)) end,
			function(id) return not Omits(id, list) end)
	end
	if how.combat then
		Add(L["In combat"], CombatOn, function(id) SetTick(id, "combatShow", not CombatOn(id)) end)
		Add(L["Calm Timer"], ns.CameraRowCalm, function(id)
			ns.EditScene(id, function() DB().cameraRows[id .. ".calm"] = not ns.CameraRowCalm(id) end)
		end, nil, L["Waits until the Calm Timer has run out after a fight."])
	end
	frame.rule = Add(L["Rule"], Held, function(id)
		OpenRule(kit, frame, id, RowChoices, function() ns.SyncAllSceneGroups() how.changed() end)
	end, nil, nil, true)
	frame.rule:SetScript("OnEnter", function(self)
		local id = how.id()
		if not id then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["Rule"], 1, 0.82, 0)
		if Held(id) then GameTooltip:AddLine(ns.SceneWhereWords(id), 1, 1, 1, true) end
		GameTooltip:AddLine(L["Click to open the editor."], 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	frame.rule:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ns.SoftChipHover(frame.rule)
	frame.chips = chips
	function frame.fit()
		local id = how.id()
		if not id then return ROW_H end
		local held = Held(id)
		for _, chip in ipairs(chips) do
			chip:SetShown(not chip.shown or chip.shown(id))
			chip:Paint(chip.isOn(id) and true or false, held and chip ~= frame.rule)
		end
		return Flow(chips, frame, how.x or 28, W - 20)
	end
	return frame
end

-- What's on each camera -------------------------------------------------------------------------------------------
-- (Built-in ids, in the page's order; the last two only while something else plays them.)
local CAMERAS = { "afk", "cozy", "vista", "fish", "flight", "walk", "run", "indoor", "quest", "chat", "tele", "death" }
local ELSEWHERE = { tele = true, death = true }
-- A setting's row: { key, name, least, most, step, how it reads }, or { key, name } for a switch.
local function Sec(value) return L["%.1f sec"]:format(value) end
-- (Functions: the language isn't known yet as this file runs.)
local function SECS(value) return L["%d sec"]:format(value) end
local function YARDS(value) return L["%d yards"]:format(value) end
local function YARD1(value) return L["%.1f yards"]:format(value) end
local DEG = "%d°"
local function Sway(o) return { o .. "OrbitBackArc", "Sway either side", 0, 90, 5, DEG } end
local function Takes(o) return { o .. "OrbitMoveTime", "Each move takes", 1, 20, 0.5, Sec } end
local function Rest(o) return { o .. "OrbitPause", "Pause between moves", 0, 60, 0.5, Sec } end
local function Out(cam) return { cam .. "ZoomDistance", "Zoom out up to", 1, 40, 1, YARDS } end
local MOVES = {
	afk = { { "idleOrbitStep", "Turn per sweep", 10, 90, 5, DEG }, { "idleOrbitSpeed", "Turn speed", 1, 45, 1, "%d°/sec" },
		Rest("idle"), Out("idle") },
	cozy = { { "cozyZoomClose", "Zoom in to about", 2, 20, 0.5, YARD1 }, Sway("cozy"), Takes("cozy"), Rest("cozy") },
	vista = { Out("vista"), Sway("vista"), Takes("vista"), Rest("vista") },
	fish = { Out("fish"), Sway("fish"), Takes("fish"), Rest("fish") },
	flight = { Sway("taxi"), Takes("taxi"), { "taxiFlyBy", "Random fly-bys" },
		{ "taxiFlyByEvery", "About one every", 30, 300, 10, SECS, on = "taxiFlyBy" },
		{ "taxiSettle", "Turn back before landing" } },
	-- (Following your turns: Follow Turns on the Controls page, for these two as well; the user, 2026-12-25.)
	walk = { Sway("walk"), Takes("walk"), Rest("walk") },
	run = { Out("run"), Sway("run"), Takes("run") },
	indoor = { { "indoorCamDistance", "Zoom in to about", 1.5, 15, 0.5, YARD1 },
		{ "indoorCamTime", "Each move takes", 0.5, 10, 0.5, Sec } },
	quest = { { "questCamDistance", "Zoom in to about", 1.5, 10, 0.5, YARD1 },
		{ "questCamAngle", "Come round to the side", 0, 90, 5, DEG }, { "questCamLower", "Lower the camera", 0, 45, 5, DEG },
		{ "questCamDrift", "Drift", 0, 10, 1, DEG } },
	chat = { { "chatCamDistance", "Zoom in to about", 1.5, 10, 0.5, YARD1 },
		{ "chatCamFrame", "Leave the speaker off center", 0, 20, 1, DEG },
		{ "chatCamSwingSpeed", "Swing speed", 5, 40, 1, "%d°/sec" },
		{ "chatCamQuiet", "Over after no one talks for", 3, 30, 1, SECS } },
}
-- What a trigger of ours needs besides: a wait { key, name, least, most, step, reads, tip }, or a list { key, name, tip }.
local WAITS = {
	Still = { "idleOrbitDelay", "After standing still for", 5, 300, 5, SECS },
	Quest = { "questCamDelay", "Wait before starting", 0, 10, 0.5, Sec },
	QuestGossip = { "questCamGossipDelay", "Wait before starting", 0, 10, 0.5, Sec },
	Walk = { "walkCameraDelay", "After auto-walking for", 0, 60, 1, SECS },
	Run = { "runCameraDelay", "After auto-running for", 0, 60, 1, SECS },
	ChatNearby = { "chatNearbyDelay", "After standing still for", 0, 60, 1, SECS },
	Indoors = { "indoorCamWait", "Wait before starting", 0, 10, 0.5, Sec },
}
local LISTS = {
	Campfire = { "cozyBuffs", "Buffs", "Buff names or spell IDs, separated by commas." },
	Chair = { "cozyChairWords", "Seats", "Words in an object's name that mark it as a seat, separated by commas." },
}
local INSTANT = { flight = "taxiInstant", walk = "walkInstant", run = "runInstant" }
local KIND_START = { emote = "cheer", spell = "", aura = "", place = "", moment = "levelup", state = "mounted",
	interact = "mail", key = "1" }
-- The demo that plays each on your character (Profiles/ShowMe.lua's; the rest are made here).
local DEMO = { afk = "afk", cozy = "cozy", vista = "vista", fish = "fish", flight = "flight", walk = "walk", run = "run",
	quest = "questCam", death = "deathCam" }

local function ValueOf(id) -- a camera's value as a scene keeps it
	return ELSEWHERE[id] and id or MOVES[id] and id or "script:" .. id
end
-- The camera one of our triggers starts with.
local function HomeOf(trigger)
	local value = trigger.camera and ns.DEFAULTS[trigger.camera]
	return MOVES[value] and value or trigger.key == "Still" and "afk" or "cozy"
end
local names -- each of our triggers' name (kept: a deleted one isn't in the list)
local function BuiltInName(key)
	names = names or {}
	if not names[key] then
		for _, each in ipairs(ns.BuiltInTriggers()) do names[each.key] = each.name end
		for _, event in ipairs(ns.EVENTS) do names[event.key] = names[event.key] or event.label end
	end
	return names[key] or key
end
ns.OnLanguage(function() names = nil end)

-- model[camera] = { entry... , rows = its scenes, main = the first that plays it }. An entry: { cam, row (its scene),
-- key (one of ours), at (its place among a scene's own triggers), lib, copy, name, deleted, none (its scene has no camera) }.
local model = {}
local function Read()
	wipe(model)
	for _, id in ipairs(CAMERAS) do model[id] = { rows = {} } end
	for _, script in ipairs(ns.OwnCameraScripts()) do model[script.id] = { rows = {}, script = script } end
	local function Put(cam, entry)
		entry.cam = cam
		local list = model[cam]
		list[#list + 1] = entry
	end
	for _, row in ipairs(ns.CameraRowOrder()) do
		local trigger, copy = ns.CameraRowTrigger(row)
		local value = ns.CameraRowValue(row, "camera")
		local none = value == nil or value == trigger.off
		local cam = not none and ns.CameraOfValue(value) or nil
		local page = trigger.key == "Hearth" or trigger.key == "Teleport" or trigger.key == "Death"
		if not (page and (none or trigger.key == "Death" and cam == "death")) then
			if not (cam and model[cam]) then cam, none = HomeOf(trigger), true end
			local here = model[cam]
			if not none then
				here.rows[#here.rows + 1] = row
				here.main = here.main or row
			end
			if copy then
				Put(cam, { row = row, copy = true, none = none, name = RowName(row) })
			else
				if not trigger.custom then
					for _, key in ipairs(ns.SceneGroupMembers(trigger.key)) do
						Put(cam, { row = row, key = key, none = none, name = BuiltInName(key) })
					end
				end
				for at, source in ipairs(ns.SceneTakesTriggers(trigger.key) and ns.SceneTriggers(trigger.key) or EMPTY) do
					Put(cam, { row = row, at = at, source = source, lib = source:match("^t:(Trig%a+)$"), none = none,
						custom = trigger.custom, name = ns.DescribeTriggerSource(source) })
				end
			end
		end
	end
	for _, lead in ipairs(ns.DeletedTriggers()) do
		local trigger = ns.CAMERA_TRIGGER[lead]
		if lead ~= "Death" and lead ~= "Hearth" and lead ~= "Teleport" then
			for _, key in ipairs(ns.SceneGroupMembers(lead)) do
				Put(HomeOf(trigger), { row = lead, key = key, deleted = true, name = BuiltInName(key) })
			end
		end
	end
	return model
end
local function StartsKey(lib) return "tabOn:Trigger:" .. lib .. ":starts" end
-- Whether an entry itself is on, its scene aside; and whether it starts its camera.
local function Own(entry)
	if entry.key then return not ns.TriggerDropped(entry.key) end
	if entry.lib then return DB()[StartsKey(entry.lib)] ~= false end
	return true
end
local function SetOwn(entry, on)
	if entry.key then
		if ns.TriggerDropped(entry.key) == on then ns.SetTriggerDropped(entry.key, not on) end
	elseif entry.lib then
		if on then DB()[StartsKey(entry.lib)] = nil else DB()[StartsKey(entry.lib)] = false end
		ns.CustomTriggersChanged()
	end
end
local function EntryOn(entry)
	return not entry.deleted and not entry.none and ns.CameraRowOn(entry.row) and Own(entry)
end
-- One trigger on or off, the others as they show now. The last one off ticks its scene off (it keeps its own).
local function SetEntry(entry, on)
	local mates, was = {}, {}
	for _, other in ipairs(model[entry.cam]) do
		-- (By what it is, not the table: the model may have been read again since.)
		local same = other.key == entry.key and other.at == entry.at and other.copy == entry.copy
		if not same and other.row == entry.row then
			mates[#mates + 1] = other
			was[other] = EntryOn(other)
		end
	end
	if on then
		if entry.deleted then ns.SetSceneDeleted(entry.row, false) end
		local cam = entry.cam
		ns.EditScene(entry.row, function()
			if entry.none or entry.deleted then ns.SetCameraRowValue(entry.row, "camera", ValueOf(cam)) end
			ns.SetCameraRowOn(entry.row, true)
		end)
		SetOwn(entry, true)
		for _, other in ipairs(mates) do if not was[other] and Own(other) then SetOwn(other, false) end end
	else
		local left = false
		for _, other in ipairs(mates) do left = left or was[other] end
		if left and not entry.copy then
			SetOwn(entry, false)
		else
			ns.EditScene(entry.row, function() ns.SetCameraRowOn(entry.row, false) end)
		end
	end
end
local function CamOn(cam)
	for _, entry in ipairs(model[cam] or EMPTY) do
		if EntryOn(entry) then return true end
	end
	return false
end
-- A camera's switch: every scene that plays it, the ones that were on kept (CameraManager.lua). None yet: its first trigger.
local function FlipCam(cam)
	local here = model[cam]
	if #here.rows > 0 then
		ns.FlipAutoCamera(cam)
		Read()
		if not CamOn(cam) and #model[cam] > 0 and ns.CameraRowOn(here.rows[1]) then SetEntry(model[cam][1], true) end
	elseif here[1] then
		SetEntry(here[1], true)
	end
end
local function StartsWords(cam, short) -- (short: one name)
	local first, second, more = nil, nil, 0
	for _, entry in ipairs(model[cam] or EMPTY) do
		if EntryOn(entry) then
			if not first then first = entry.name elseif not (second or short) then second = entry.name else more = more + 1 end
		end
	end
	if not first then return L["Nothing"] end
	return (second and first .. ", " .. second or first) .. (more > 0 and " +" .. more or "")
end

-- Adding and taking off -------------------------------------------------------------------------------------------
local function CanPlay(trigger, value)
	for _, each in ipairs(trigger.cameras or EMPTY) do if each == value then return true end end
	return false
end
local function TakesYours(cam) return CanPlay({ cameras = ns.CUSTOM_TRIGGER_CAMERAS }, ValueOf(cam)) end
-- One of ours brought to a camera: into the scene it has of the same kind, else a scene of its own.
local function Bring(key, cam)
	local main, to = model[cam].main, nil
	for _, lead in ipairs(main and ns.SceneMoveTargets(key) or EMPTY) do if lead == main then to = lead end end
	if ns.TriggerDeleted(key) then ns.SetTriggerDeleted(key, false) end
	ns.MoveTriggerToScene(key, to or "")
	if not to then
		ns.EditScene(key, function()
			ns.SetCameraRowValue(key, "camera", ValueOf(cam))
			ns.SetCameraRowOn(key, true)
		end)
	end
	Read()
	for _, entry in ipairs(model[cam]) do
		if entry.key == key then return SetEntry(entry, true) end
	end
end
-- Back to the scene and camera it came with.
local function SendHome(key)
	for _, group in ipairs(ns.SCENE_GROUPS) do
		for _, member in ipairs(group.members) do
			if member == key then
				for _, lead in ipairs(group.members) do
					if lead ~= key and ns.CAMERA_TRIGGER[lead] and DB().cameraRows["scene:" .. lead] == nil then
						ns.MoveTriggerToScene(key, lead)
						return
					end
				end
			end
		end
	end
	local trigger = ns.CAMERA_TRIGGER[key]
	ns.MoveTriggerToScene(key, "")
	ns.EditScene(key, function() ns.SetCameraRowValue(key, "camera", ns.DEFAULTS[trigger.camera]) end)
end
-- A new trigger of yours on a camera. Gives its library id.
local function AddKind(kind, cam)
	local lib = ns.AddLibTrigger(kind .. ":" .. KIND_START[kind])
	if not lib then return nil end
	local main = model[cam].main
	local trigger, copy
	if main then trigger, copy = ns.CameraRowTrigger(main) end
	local source = "t:" .. lib
	local row
	if trigger and not copy and ns.SceneTakesTriggers(trigger.key) and #ns.SceneTriggers(trigger.key) < ns.SCENE_TRIGGER_MAX then
		local list = {}
		for i, each in ipairs(ns.SceneTriggers(trigger.key)) do list[i] = each end
		list[#list + 1] = source
		ns.SetSceneTriggers(trigger.key, list)
		row = trigger.key
	else
		row = ns.AddCustomTrigger(source, nil, ValueOf(cam))
	end
	if not row then
		ns.RemoveLibTrigger(lib)
		return nil
	end
	Read()
	for _, entry in ipairs(model[cam]) do
		if entry.row == row and entry.lib == lib then
			if not EntryOn(entry) then SetEntry(entry, true) end
			break
		end
	end
	return lib
end
local function Remove(entry)
	if entry.copy then
		ns.RemoveCameraRow(entry.row)
		ns.CameraRowsChanged()
		return
	end
	local list = {}
	for i, each in ipairs(ns.SceneTriggers(entry.row)) do if i ~= entry.at then list[#list + 1] = each end end
	if entry.custom and #list == 0 then
		ns.RemoveCustomTrigger(entry.row)
	else
		ns.SetSceneTriggers(entry.row, list)
	end
	if entry.lib and ns.IsLibTrigger(entry.lib) and #ns.TriggerUsers(entry.lib) == 0 then ns.RemoveLibTrigger(entry.lib) end
end

-- The page ----------------------------------------------------------------------------------------------------------
function ns.CreateAutoCamsPage(kit, canvas, content, key)
	local view, cam, picked = "home", "cozy", "cozy"
	local P, top, Replan
	local function Changed() ns.CameraRowsChanged() end
	P = ns.CardPage(kit, canvas, content, { key = key, at = 270, changed = function()
		Changed()
		if Replan then Replan() end
	end, paint = function(on) if top then top.Dim(on) end end })
	local C = ns.CardColors()
	local function Home() return view == "home" end
	local function OnCam() return view == "camera" end
	local function Here() return model[cam] or EMPTY end
	local function Main() return OnCam() and Here().main or nil end
	-- (First of the page's controls: what's on each camera is read and laid out before any switch paints itself.)
	local reader = CreateFrame("Frame", nil, content)
	kit.AddControl(reader)
	local function Redraw()
		kit.Refresh()
		Replan()
	end
	-- (The Indoors camera is no script: one made to show what it does, for the picture and the eye.)
	local function Script(id)
		if id == "indoor" then return ns.IndoorCamScript and ns.IndoorCamScript() end
		return ns.FindCameraScript(id)
	end
	local function HasScript() return cam ~= "indoor" end
	local function NameOf(id) return model[id] and model[id].script and model[id].script.name or ns.CAMERA_NAMES[id] or id end
	local function IconOf(id) return ns.CameraIcon(model[id] and model[id].script or { id = id }) end
	local function Mine() return Here().script ~= nil end

	-- A switch that isn't one setting's. get, set(on).
	local function Switch(parent, get, set, name, right)
		local sw = CreateFrame("Button", nil, parent)
		ns.MakeSwitchLook(sw, 36, 18)
		if right then sw:SetPoint("RIGHT", parent, "RIGHT", right, 0) end
		sw:SetFrameLevel(parent:GetFrameLevel() + 2)
		sw.searchLabel = name
		function sw.On() return get() and true or false end
		function sw:Refresh() ns.PaintSwitchLook(self, self.On()) end
		sw:SetScript("OnClick", function()
			if not P.On() then return end
			set(not sw.On())
			Redraw()
		end)
		function sw.Wanted() return true end
		kit.AddControl(sw)
		return sw
	end
	local function CamSwitch(parent, which, right)
		return Switch(parent, function() return CamOn(which()) end, function() FlipCam(which()) end, nil, right)
	end
	-- Plays a camera on your character.
	local eyes = {}
	local function Eye(parent, id)
		local demo = DEMO[id]
		if not demo then
			demo = "autocam:" .. id
			local name = NameOf(id)
			ns.DemoNames[demo] = { name, "" }
			ns.ShowMeAdd(demo, id == "chat" and { seconds = 30, switches = { "cameraModes" },
				start = function() if not ns.CameraTestStart("Chat Cam") then error("refused: Chat Cam", 0) end end,
				running = function() return ns.CameraTestLeft("Chat Cam") ~= nil end,
				stop = function() if ns.CameraTestLeft("Chat Cam") then ns.CameraTestStop() end end }
				or { seconds = 30, switches = { "cameraModes" },
				start = function()
					local played, why = ns.PlayCameraScript(Script(id))
					if not played then error("refused: " .. tostring(why), 0) end
				end,
				running = function()
					local state = ns.CameraScriptState()
					return state ~= nil and state.script.id == id
				end,
				stop = function()
					local state = ns.CameraScriptState()
					if state and state.script.id == id then ns.StopCameraScript() end
				end })
		end
		if not (ns.MakeDemoEye and ns.ShowMeAvailable(demo)) then return nil end
		local eye = ns.MakeDemoEye(parent, demo, { size = 22 })
		eye:SetTip(NameOf(id), L["Plays the camera on your character."])
		eyes[#eyes + 1] = eye
		return eye
	end

	-- The picture: the camera from above and from the side, going through its own moves ---------------------------------
	top = CreateFrame("Frame", nil, canvas)
	top:SetSize(W, HIGH)
	local head = CreateFrame("Frame", nil, top)
	head:SetSize(W, HEAD - 6)
	head:SetPoint("TOPLEFT")
	head:Hide()
	local pic = CreateFrame("Frame", nil, top)
	pic:SetSize(W, HIGH)
	pic:SetPoint("BOTTOMLEFT")
	ns.CardBox(pic, { 0.078, 0.09, 0.102 }, { 1, 1, 1, 0.07 }, 14)
	if pic.SetClipsChildren then pic:SetClipsChildren(true) end
	function top.Dim(on) pic:SetAlpha(on and (not OnCam() or CamOn(cam)) and 1 or 0.45) end
	do
		local YARD, CX, CY, GX, GY = 4, 180 - W / 2, 0, 338 - W / 2, 32 - HIGH / 2
		local SPEED = 3 -- (faster than the camera itself: a sweep takes it 10 seconds and more)
		local function Line(r, g, b, a, thick)
			local line = pic.CreateLine and pic:CreateLine(nil, "ARTWORK")
			if not line then return nil end
			line:SetThickness(thick or 1)
			line:SetColorTexture(r, g, b, a)
			return line
		end
		local function Set(line, x1, y1, x2, y2)
			if not line then return end
			line:SetStartPoint("CENTER", pic, x1, y1)
			line:SetEndPoint("CENTER", pic, x2, y2)
		end
		local function Disc(size, r, g, b, a)
			local dot = pic:CreateTexture(nil, "OVERLAY")
			dot:SetTexture(ns.HELP_DISC)
			dot:SetSize(size, size)
			dot:SetVertexColor(r, g, b, a or 1)
			return dot
		end
		for _, yards in ipairs({ 5, 10, 15 }) do
			local r = yards * YARD
			for i = 1, 40 do
				local a, b = (i - 1) / 40 * 2 * math.pi, i / 40 * 2 * math.pi
				Set(Line(0.5, 0.5, 0.55, 0.35), CX + math.cos(a) * r, CY + math.sin(a) * r, CX + math.cos(b) * r, CY + math.sin(b) * r)
			end
		end
		Set(Line(1, 1, 1, 0.9, 2), CX, CY, CX, CY + 12)
		Disc(8, 1, 1, 1):SetPoint("CENTER", CX, CY)
		Set(Line(0.5, 0.5, 0.55, 0.6, 2), GX - 14, GY, GX + 170, GY)
		local body = pic:CreateTexture(nil, "ARTWORK")
		body:SetColorTexture(1, 1, 1, 0.9)
		body:SetSize(6, 24)
		body:SetPoint("BOTTOM", pic, "CENTER", GX, GY)
		local sight, side = Line(1, 0.82, 0, 0.8), Line(1, 0.82, 0, 0.8)
		local cone = { Line(1, 0.82, 0, 0.35), Line(1, 0.82, 0, 0.35) }
		local trail = {}
		for i = 1, 20 do
			trail[i] = Disc(3, 1, 0.82, 0)
			trail[i]:Hide()
		end
		local camera, sideCamera = Disc(10, 1, 0.82, 0), Disc(9, 1, 0.82, 0)
		local plan, start, now, trailAt, trailNext = nil, { yaw = 0, pitch = 0, zoom = 9 }, 0, 0, 1
		local function Draw()
			if not plan then return end
			local yaw, pitch, zoom = ns.SampleCameraPlan(plan, now, start)
			local height = math.rad(math.max(-10, math.min(85, 20 - pitch)))
			local flat = math.min(15, zoom * math.cos(height)) * YARD
			local x, y = CX + math.sin(math.rad(yaw)) * flat, CY - math.cos(math.rad(yaw)) * flat
			camera:SetPoint("CENTER", pic, "CENTER", x, y)
			Set(sight, x, y, CX, CY)
			local toward = math.atan2(CY - y, CX - x)
			Set(cone[1], x, y, x + math.cos(toward - 0.45) * 40, y + math.sin(toward - 0.45) * 40)
			Set(cone[2], x, y, x + math.cos(toward + 0.45) * 40, y + math.sin(toward + 0.45) * 40)
			local far = math.min(zoom, 17) * 9
			local sx, sy = GX + math.cos(height) * far, math.min(HIGH / 2 - 8, GY + 20 + math.sin(height) * far)
			sideCamera:SetPoint("CENTER", pic, "CENTER", sx, sy)
			Set(side, sx, sy, GX, GY + 20)
			return x, y
		end
		local planned -- (the camera the plan is of)
		function Replan()
			if view == "order" or view == "log" or not pic:IsVisible() then return end
			local id = Home() and picked or cam
			local script = Script(id)
			plan = script and ns.PlanCameraScript(script, start) or nil
			if planned ~= id then
				planned, now, trailAt = id, 0, 0
				for _, dot in ipairs(trail) do dot:Hide() end
			end
			Draw()
		end
		local player = CreateFrame("Frame", nil, pic)
		ns.SetOnUpdate(player, function(_, elapsed)
			if not plan then return end
			now = now + math.min(0.1, elapsed) * SPEED
			if now >= math.min(plan.total, 90) then now = 0 end
			local x, y = Draw()
			trailAt = trailAt + elapsed
			if trailAt < 0.12 then return end
			trailAt = 0
			local dot = trail[trailNext]
			dot:SetPoint("CENTER", pic, "CENTER", x, y)
			dot:Show()
			for i = 0, #trail - 1 do trail[(trailNext - 1 - i) % #trail + 1]:SetAlpha(0.4 * (1 - i / #trail)) end
			trailNext = trailNext % #trail + 1
		end)
		pic:HookScript("OnShow", function() Replan() end)
		P.PictureNow = function() return planned, now, plan and plan.total end -- (the checks')
	end
	P.pictureFrame = { Paint = function() end } -- (it draws itself, each frame)

	-- A view's name over the picture: back, its icon, its switch.
	local back = CreateFrame("Button", nil, head)
	back:SetSize(30, 26)
	back:SetPoint("LEFT")
	ns.CardBox(back, C.RAISED, C.EDGE, 7)
	Words(back, "GameFontNormal", "<", "CENTER")
	local glow = back:CreateTexture(nil, "HIGHLIGHT")
	glow:SetPoint("TOPLEFT", 2, -2)
	glow:SetPoint("BOTTOMRIGHT", -2, 2)
	glow:SetColorTexture(1, 1, 1, 0.05)
	kit.Tooltip(back, L["Back"])
	local headIcon = head:CreateTexture(nil, "ARTWORK")
	headIcon:SetSize(24, 24)
	headIcon:SetPoint("LEFT", 42, 0)
	headIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local headName = Words(head, "GameFontNormalLarge", "")
	headName:SetJustifyH("LEFT")
	headName:SetWidth(W - 42 - 34 - 70)
	local headSwitch = CamSwitch(head, function() return cam end, -14)
	local camEyes, shownEye = {}, nil

	-- The top as the view has it: a camera's name over its picture, a list's name alone.
	local function Place()
		local tall = view == "order" or view == "log"
		top:SetHeight(tall and HEAD - 6 or Home() and HIGH or HEAD + HIGH)
		canvas.PinTop(top, top:GetHeight(), 16)
		pic:SetShown(not tall)
		head:SetShown(not Home())
		headIcon:SetShown(OnCam())
		headSwitch:SetShown(OnCam())
		headName:ClearAllPoints()
		headName:SetPoint("LEFT", OnCam() and 74 or 42, 0)
		headName:SetText(OnCam() and NameOf(cam) or view == "order" and L["Which goes first"] or L["What started lately"])
		if OnCam() then headIcon:SetTexture(IconOf(cam)) end
		if shownEye then shownEye:Hide() end
		shownEye = nil
		if OnCam() then
			if camEyes[cam] == nil then
				local eye = Eye(pic, cam)
				camEyes[cam] = eye or false
				if eye then
					eye:SetPoint("TOPRIGHT", pic, "TOPRIGHT", -14, -12)
					eye:SetFrameLevel(pic:GetFrameLevel() + 10)
				end
			end
			shownEye = camEyes[cam] or nil
			if shownEye then shownEye:Show() end
		end
	end
	local function Show(where, id)
		view = where
		if id then cam, picked = id, id end
		Read()
		if OnCam() and not model[cam] then view = "home" end
		P.moreOpen = false
		Place()
		canvas.scroll:SetVerticalScroll(0)
		Redraw()
	end
	back:SetScript("OnClick", function() Show("home") end)

	-- Home: a row a camera ---------------------------------------------------------------------------------------------
	local home = P.Card({ when = Home })
	-- (A page of the old three turned off by itself: said here, or its cameras would just never play.)
	for _, each in ipairs({ { "cameraScenes", "Scenes" }, { "cameraTriggers", "Triggers" }, { "cameraScriptsPage", "Scripts" } }) do
		local name, shown = each[1], false
		home:Line(L[each[2]], { switch = { key = name, set = function(on)
			DB()[name] = on
			ns.CustomTriggersChanged()
		end }, when = function()
			shown = shown or DB()[name] == false -- (here till you leave: turned on, it can be turned back)
			return shown
		end })
	end
	local camRows = {}
	local function CamRow(id, when)
		local row = home:Part(CreateFrame("Button", nil, home.host))
		row:SetHeight(ROW_H)
		row.when = when
		row.hair = row:CreateTexture(nil, "ARTWORK")
		row.hair:SetColorTexture(1, 1, 1, 0.07)
		row.hair:SetHeight(1)
		row.hair:SetPoint("TOPLEFT", 10, 0)
		row.hair:SetPoint("TOPRIGHT", -10, 0)
		row.opened = row:CreateTexture(nil, "BACKGROUND")
		row.opened:SetAllPoints()
		row.opened:SetColorTexture(1, 0.82, 0, 0.07)
		local over = row:CreateTexture(nil, "BACKGROUND")
		over:SetAllPoints()
		over:SetColorTexture(1, 1, 1, 0.04)
		over:Hide()
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(24, 24)
		row.icon:SetPoint("LEFT", 12, 0)
		row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		row.name = Words(row, "GameFontHighlight", "", "LEFT", 48)
		row.name.searchSkip = nil
		row.name:SetJustifyH("LEFT")
		row.go = CreateFrame("Button", nil, row)
		row.go:SetSize(34, ROW_H)
		row.go:SetPoint("RIGHT")
		row.go:SetFrameLevel(row:GetFrameLevel() + 2)
		Words(row.go, "GameFontNormal", ">", "RIGHT", -14)
		row.flip = CamSwitch(row, function() return id end, -36)
		row.eye = Eye(row, id)
		if row.eye then row.eye:SetPoint("RIGHT", row, "RIGHT", -82, 0) end
		-- (Its own names for these: the kit lays out a line's value and switch itself.)
		row.starts = Words(row, "GameFontHighlightSmall", "")
		row.starts:SetPoint("LEFT", row.name, "RIGHT", 14, 0)
		row.starts:SetPoint("RIGHT", row, "RIGHT", -112, 0)
		row.starts:SetJustifyH("RIGHT")
		row.starts:SetTextColor(GRAY[1], GRAY[2], GRAY[3])
		local function Hover()
			local on = row:IsMouseOver()
			over:SetShown(on)
			if row.eye then row.eye:SetAlpha((on or row.eye.running) and 1 or 0) end
		end
		row.Hover = Hover
		for _, frame in ipairs({ row, row.go, row.flip, row.eye }) do
			frame:HookScript("OnEnter", Hover)
			frame:HookScript("OnLeave", Hover)
		end
		row:SetScript("OnClick", function()
			picked = id
			P.Layout()
			Replan()
		end)
		row.go:SetScript("OnClick", function() Show("camera", id) end)
		function row.fit()
			local on = CamOn(id)
			row.name:SetText(NameOf(id))
			row.icon:SetTexture(IconOf(id))
			row.icon:SetAlpha(on and 1 or 0.45)
			row.name:SetAlpha(on and 1 or 0.45)
			row.starts:SetText(StartsWords(id))
			if row.starts:GetUnboundedStringWidth() > row.starts:GetWidth() then row.starts:SetText(StartsWords(id, true)) end
			row.opened:SetShown(picked == id)
			Hover()
			return ROW_H
		end
		camRows[id] = row
		return row
	end
	for _, id in ipairs(CAMERAS) do
		CamRow(id, ELSEWHERE[id] and function() return #model[id].rows > 0 end or nil)
	end
	local homeMore = P.More({ when = Home })
	local function Full() ns.Print(L["You have 30 camera scripts already: delete one to add another."]) end
	homeMore:Line(L["New camera"], { go = function()
		local script = ns.AddCameraScript(nil, L["My camera %d"]:format(#ns.OwnCameraScripts() + 1))
		if script then Show("camera", script.id) else Full() end
	end })
	homeMore:Line(L["Add a shared camera"], { go = function()
		ns.ImportCameraScript(function(id) Show("camera", id) end)
	end })
	homeMore:Line(L["Add a shared scene"], { go = function() ns.ShowCameraImport(function() Redraw() end) end })
	homeMore:Line(L["Pause while a window is open"], { switch = { key = "pauseCamsInWindows",
		tip = L["Cameras pause while a window like the map or spellbook is open."] } })
	homeMore:Line(L["Which goes first"], { go = function() Show("order") end })
	homeMore:Line(L["What started lately"], { go = function() Show("log") end })

	-- A camera's page -----------------------------------------------------------------------------------------------------
	local card = P.Card({ when = OnCam })
	card.frame.searchAlways = true
	local starts = card:Line(L["Starts when"], { opens = true, value = function() return StartsWords(cam) end })
	local lines = {} -- (by trigger of ours)
	local own = {} -- (the rest, one after another: { line, entry })
	local open -- (a new one's, to open)
	local function Fix(host, before)
		local parent = host.openSection
		host.openSection = function()
			before()
			if parent then parent() end
		end
	end
	-- What a trigger's line opens has at its end: where it plays by itself (not its camera's first scene), and its page.
	local function Rest2(line, entry, page)
		local chips = ns.SceneWhereChips(line.sub.host, kit, { id = function() return entry() and entry().row end,
			changed = Changed, combat = true, x = 44, off = function() return not P.On() end })
		chips.when = function()
			local now = entry()
			return now and not now.none and not now.deleted and Here().main ~= now.row
		end
		line.sub:Part(chips)
		line.sub:Line(L["Only if, timing and more"], { go = function() ns.OpenTriggerPage(page()) end,
			when = function() return page() ~= nil end })
	end
	-- (In their groups' order, as the line over them names them, then the rest.)
	local ours, taken = {}, { Hearth = true, Teleport = true }
	local function Take(which)
		local trigger = ns.CAMERA_TRIGGER[which]
		if trigger and not trigger.custom and not taken[which] then
			taken[which] = true
			ours[#ours + 1] = trigger
		end
	end
	for _, group in ipairs(ns.SCENE_GROUPS) do for _, key in ipairs(group.members) do Take(key) end end
	for _, trigger in ipairs(ns.CAMERA_TRIGGERS) do Take(trigger.key) end
	for _, each in ipairs(ours) do
		local trigger = each.key
		do
			local entry -- (this camera's)
			local wait, list = WAITS[trigger], LISTS[trigger]
			local function Entry() return entry end
			local line = starts.sub:Line(BuiltInName(trigger), { opens = true, when = function()
				entry = nil
				if OnCam() then
					for _, one in ipairs(Here()) do if one.key == trigger then entry = one end end
				end
				return entry ~= nil
			end, value = function()
				local waits = wait and tonumber(DB()[wait[1]]) or 0
				return waits > 0 and (type(wait[6]) == "function" and wait[6](waits) or wait[6]:format(waits)) or ""
			end, button = function(row)
				return Switch(row, function() return entry ~= nil and EntryOn(entry) end,
					function(on) if entry then SetEntry(entry, on) end end, BuiltInName(trigger), -36)
			end })
			line.value:ClearAllPoints()
			line.value:SetPoint("RIGHT", line, "RIGHT", -82, 0)
			lines[trigger] = line
			if wait then
				line.sub:Line(L[wait[2]], { slider = { key = wait[1], min = wait[3], max = wait[4], step = wait[5], fmt = wait[6] } })
			elseif list then
				local part = CreateFrame("Frame", nil, line.sub.host)
				part:SetHeight(ROW_H)
				Words(part, "GameFontHighlight", L[list[2]], "LEFT", 44)
				local box = kit.ListBox(content, list[1], 270, L[list[3]],
					list[1] == "cozyBuffs" and function() if ns.CheckIdleBuffs then ns.CheckIdleBuffs() end end or nil)
				box:SetParent(part)
				box:ClearAllPoints()
				box:SetPoint("LEFT", part, "LEFT", 270, 0)
				box:SetFrameLevel(part:GetFrameLevel() + 2)
				box.searchLabel, box.settingKey, box.searchAlways = L[list[2]], list[1], true
				line.sub:Part(part)
			end
			Rest2(line, Entry, function() return "b:" .. trigger end)
			line.sub:Line(L["Remove"], { go = function()
				SendHome(trigger)
				starts.sub.open = nil
				Redraw()
			end, when = function() return entry ~= nil and not entry.none and not entry.deleted and HomeOf(each) ~= cam end })
			Fix(line.sub.host, function()
				for id, here in pairs(model) do
					for _, one in ipairs(here) do if one.key == trigger then Show("camera", id) P.Open(starts, true) return end end
				end
			end)
		end
	end
	-- Yours: made as a camera has more of them.
	if not StaticPopupDialogs.CINEMATIC_AUTOCAM_REMOVE then
		StaticPopupDialogs.CINEMATIC_AUTOCAM_REMOVE = {
			text = L["Remove the trigger %s and its settings?"],
			button1 = L["Remove"], button2 = CANCEL or L["Cancel"],
			OnAccept = function(_, data) data() end, timeout = 0, whileDead = true, hideOnEscape = true,
		}
	end
	local FIXED = { moment = ns.CUSTOM_TRIGGER_MOMENTS, state = ns.CUSTOM_TRIGGER_STATES,
		interact = ns.CUSTOM_TRIGGER_INTERACTIONS, key = ns.CUSTOM_TRIGGER_KEYS }
	local function OwnLine(n)
		local slot = { entry = nil }
		local function Entry() return slot.entry end
		local function Lib() return slot.entry and slot.entry.lib and ns.IsLibTrigger(slot.entry.lib) and slot.entry.lib or nil end
		local function Kind()
			local kind, what = tostring(Lib() and ns.TriggerField(Lib(), "src") or ""):match("^(%a+):(.*)$")
			return kind, what
		end
		local function KindName()
			local kind = Kind()
			for _, each in ipairs(ns.CUSTOM_TRIGGER_KINDS) do if each.value == kind then return each.text end end
			return ""
		end
		local line = starts.sub:Line("", { opens = true, when = function()
			slot.entry = nil
			local at = 0
			for _, one in ipairs(OnCam() and Here() or EMPTY) do
				if not one.key then
					at = at + 1
					if at == n then slot.entry = one end
				end
			end
			if slot.entry then slot.line.text:SetText(slot.entry.name) end
			return slot.entry ~= nil
		end, value = KindName, button = function(row)
			return Switch(row, function() return slot.entry ~= nil and EntryOn(slot.entry) end,
				function(on) if slot.entry then SetEntry(slot.entry, on) end end, nil, -36)
		end })
		slot.line = line
		line.text:SetWidth(250)
		line.text:SetJustifyH("LEFT")
		line.value:ClearAllPoints()
		line.value:SetPoint("RIGHT", line, "RIGHT", -82, 0)
		-- (What it watches for: words you type, or one of a few.)
		local typed = CreateFrame("Frame", nil, line.sub.host)
		typed:SetHeight(ROW_H)
		typed.when = function() local kind = Kind() return kind ~= nil and FIXED[kind] == nil and KIND_START[kind] ~= nil end
		local label = Words(typed, "GameFontHighlight", "", "LEFT", 44)
		local box = ns.SkinEditBox(CreateFrame("EditBox", nil, typed, "InputBoxTemplate"))
		box:SetSize(240, 20)
		box:SetPoint("LEFT", 204, 0)
		box:SetFrameLevel(typed:GetFrameLevel() + 2)
		box:SetAutoFocus(false)
		box:SetMaxLetters(60)
		box.searchSkip = true
		-- (typing: the trigger it was typed for. The line can be another's, or no one's, by the time the box is let go of:
		-- a camera picked, its trigger moved.)
		local typing
		local function Save(self)
			local lib = typing or Lib()
			typing = nil
			if not lib or not ns.IsLibTrigger(lib) then return end
			local kind, what = tostring(ns.TriggerField(lib, "src") or ""):match("^(%a+):(.*)$")
			local text = self:GetText():gsub("|", ""):match("^%s*(.-)%s*$")
			if not kind or FIXED[kind] or text == what then return end
			ns.SetTriggerField(lib, "src", kind .. ":" .. (kind == "emote" and text:gsub("^/", "") or text))
			Redraw()
		end
		box:SetScript("OnEditFocusGained", function() typing = Lib() end)
		box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		box:SetScript("OnEditFocusLost", Save)
		box:SetScript("OnEscapePressed", function(self)
			typing = nil
			self:SetText(select(2, Kind()) or "")
			self:ClearFocus()
		end)
		function typed.fit()
			label:SetText(KindName())
			if not box:HasFocus() then box:SetText(select(2, Kind()) or "") end
			return ROW_H
		end
		line.sub:Part(typed)
		line.sub:Line(L["Which"], { at = true, when = function() return FIXED[Kind() or ""] ~= nil end, button = function(row)
			local drop = kit.Dropdown(content, { get = function() return select(2, Kind()) end, set = function(value)
				if Lib() then ns.SetTriggerField(Lib(), "src", Kind() .. ":" .. value) end
			end }, function() return FIXED[Kind() or ""] or EMPTY end, 230, Redraw)
			if not drop then
				drop = CreateFrame("Frame", nil, row)
				drop.Wanted = function() return false end
				return drop
			end
			drop:SetParent(row)
			drop:ClearAllPoints()
			drop:SetPoint("LEFT", row, "LEFT", 270, 0)
			drop:SetFrameLevel(row:GetFrameLevel() + 2)
			drop.searchSkip = true
			drop.Wanted = function() return true end
			return drop
		end })
		line.sub:Line(L["Wait before starting"], { when = function() return Lib() ~= nil end, slider = {
			get = function() return tonumber(Lib() and ns.TriggerField(Lib(), "delay")) or 0 end,
			set = function(value) if Lib() then ns.SetTriggerField(Lib(), "delay", value > 0 and value or nil) end end,
			min = 0, max = 60, step = 0.5, fmt = Sec } })
		Rest2(line, Entry, Lib)
		line.sub:Line(L["Remove"], { go = function()
			local entry = slot.entry
			ns.ShowPopup("CINEMATIC_AUTOCAM_REMOVE", (tostring(entry.name):gsub("|", "")), nil, function()
				Remove(entry)
				starts.sub.open = nil
				Redraw()
			end)
		end })
		line.searchSkip, line.text.searchSkip = true, true
		own[n] = slot
		return slot
	end
	-- + Add a trigger: ours that aren't on this camera and could be, then a kind of your own.
	local adding = false
	local addLine, addPanel = CreateFrame("Button", nil, starts.sub.host), CreateFrame("Frame", nil, starts.sub.host)
	local chips, kinds = {}, {}
	local function CanAdd()
		if not OnCam() then return false end
		return TakesYours(cam)
	end
	addLine:SetHeight(ROW_H)
	local addWords = Words(addLine, "GameFontNormal", "", "LEFT", 28)
	addLine.when = CanAdd
	function addLine.fit()
		addWords:SetText((adding and "- " or "+ ") .. L["Add a trigger"])
		return ROW_H
	end
	addLine:SetScript("OnClick", function()
		adding = not adding
		P.Layout()
	end)
	addPanel.when = function() return adding and CanAdd() end
	function addPanel.fit()
		for name, chip in pairs(chips) do
			local on = CanPlay(ns.CAMERA_TRIGGER[name], ValueOf(cam))
			for _, one in ipairs(Here()) do if one.key == name then on = false end end
			chip:SetShown(on)
			chip:Paint(false)
		end
		for _, chip in ipairs(kinds) do chip:Paint(false) end
		return Flow(addPanel.order, addPanel, 28, W - 20)
	end
	addPanel.order = {}
	local function AddChip(words, tip, click)
		local chip = Chip(addPanel, words, true)
		chip:SetScript("OnClick", function()
			if not P.On() then return end
			adding = false
			click()
		end)
		if tip then kit.Tooltip(chip, tip) end
		ns.SoftChipHover(chip)
		addPanel.order[#addPanel.order + 1] = chip
		return chip
	end
	for _, each in ipairs(ns.CUSTOM_TRIGGER_KINDS) do
		kinds[#kinds + 1] = AddChip(each.text, nil, function()
			open = AddKind(each.value, cam)
			if not open then ns.Print(L["You have as many triggers as fit: remove one to add another."]) end
			Redraw()
		end)
	end
	for _, each in ipairs(ns.BuiltInTriggers()) do
		if lines[each.key] and each.key ~= "Death" then
			chips[each.key] = AddChip(each.name, each.starts, function()
				Bring(each.key, cam)
				Redraw()
			end)
		end
	end
	local function EndWithAdd() -- (its lines last, under every trigger)
		local list = starts.sub.lines
		for i = #list, 1, -1 do if list[i] == addLine or list[i] == addPanel then table.remove(list, i) end end
		starts.sub:Part(addLine)
		starts.sub:Part(addPanel)
	end
	EndWithAdd()

	local where = card:Line(L["Where"], { opens = true, when = function() return Main() ~= nil end,
		value = function() return ns.SceneWhereWords(Main()) end })
	where.sub:Part(ns.SceneWhereChips(where.sub.host, kit, { id = Main, changed = Changed, off = function() return not P.On() end }))
	local function NotDeath() return Main() ~= nil and ns.CameraRowTrigger(Main()).key ~= "Death" end
	where.sub:Line(L["In combat"], { when = NotDeath, button = function(row)
		return Switch(row, function() return Main() and CombatOn(Main()) end, function(on) SetTick(Main(), "combatShow", on) end,
			L["In combat"], -36)
	end })
	where.sub:Line(L["Wait for the Calm Timer"], { when = NotDeath, button = function(row)
		local sw = Switch(row, function() return Main() and ns.CameraRowCalm(Main()) end, function(on)
			local id = Main()
			ns.EditScene(id, function() DB().cameraRows[id .. ".calm"] = on end)
		end, L["Wait for the Calm Timer"], -36)
		kit.Tooltip(sw, L["Waits until the Calm Timer has run out after a fight."])
		return sw
	end })
	-- How it moves: its script's settings. (A script changed by hand goes by its steps alone: those, under + More.)
	local edited = {}
	local moves = {}
	for id, list in pairs(MOVES) do
		local move = card:Line(L["Movement"], { opens = true, when = function() return OnCam() and cam == id and not edited[id] end })
		moves[id] = move
		for _, each in ipairs(list) do
			local when = each.on and function() return DB()[each.on] and true or false end or nil
			if each[3] then
				move.sub:Line(L[each[2]], { when = when, slider = { key = each[1], min = each[3], max = each[4], step = each[5],
					fmt = each[6] } })
			else
				move.sub:Line(L[each[2]], { switch = { key = each[1] } })
			end
		end
		Fix(move.sub.host, function() Show("camera", id) end)
	end

	-- (Not on the Indoors camera: nothing under it is for it.)
	local more = P.Card({ when = function() return OnCam() and HasScript() and P.camMore end })
	do -- (its own + More: the kit's is the home view's)
		local button = CreateFrame("Button", nil, content)
		button:SetSize(160, 24)
		button.words = Words(button, "GameFontNormal", "", "LEFT", -2)
		local over = button:CreateTexture(nil, "HIGHLIGHT")
		over:SetAllPoints()
		over:SetColorTexture(1, 1, 1, 0.05)
		button:SetScript("OnClick", function()
			P.camMore = not P.camMore
			P.Layout()
			kit.Refresh()
			if P.camMore then P.Reveal(more, button) end
		end)
		local holder = P.Card({ when = function() return OnCam() and HasScript() end, bare = true, gap = 4 })
		button:SetParent(holder.host)
		holder:Part(button)
		button:SetWidth(160)
		function button.fit()
			button:SetWidth(160)
			button.words:SetText((P.camMore and "- " or "+ ") .. L["More"])
			return 24
		end
		-- (Under its button.)
		local list = P.cards
		list[#list - 1], list[#list] = list[#list], list[#list - 1]
		P.camMoreButton = button
	end
	more.frame.searchAlways = true
	more.frame.openSection = function() P.camMore = true P.Layout() end
	local function Has(field)
		local id = Main()
		local trigger = id and ns.CameraRowTrigger(id)
		return trigger and trigger[field] and true or false
	end
	local function Field(field, name, tip, when)
		more:Line(name, { when = when, button = function(row)
			local sw = Switch(row, function() return Main() and ns.CameraRowValue(Main(), field) end, function(on)
				for _, id in ipairs(Here().rows) do
					if ns.CameraRowTrigger(id)[field] then ns.EditScene(id, function() ns.SetCameraRowValue(id, field, on) end) end
				end
			end, name, -36)
			kit.Tooltip(sw, tip)
			return sw
		end })
	end
	Field("music", L["Music"], L["Starts music as this camera starts; needs the Audio page on."], function() return Has("music") end)
	-- (Only with Start in CineMode off: ns.PlaceCineRow's rule, the same on the Vision pages.)
	Field("cine", "CineMode", L["Brings CineMode on while this camera runs, when Start in CineMode is off."],
		function() return DB().fadeUI == false and Has("cine") end)
	for _, id in ipairs({ "flight", "walk", "run" }) do
		more:Line(L["Fade at once"], { when = function() return cam == id end, switch = { key = INSTANT[id],
			tip = L["Skips the wait before fading, so the UI fades and the camera starts moving straight away."] } })
	end
	more:Line(L["Steps"], { when = HasScript, go = function() ns.ShowCameraScript(cam) end })
	more:Line(L["Fly-by steps"], { go = function() ns.ShowCameraScript("flyby") end, when = function() return cam == "flight" end })
	more:Line(L["Rename"], { when = Mine, go = function()
		ns.UseCameraPage(P.manager)
		ns.CameraPopups() -- (made once; General's page may never have been opened)
		ns.ShowPopup("CINEMATIC_CAMERA_RENAME", nil, nil, cam)
	end })
	more:Line(L["Change icon"], { when = Mine, go = function(row)
		P.picker = P.picker or ns.IconBrowser(canvas, function(id, file)
			local mine = ns.MyCameraScript(id)
			if mine then
				mine.icon = file
				P.manager.Changed()
			end
		end)
		P.picker:Open(row, cam, IconOf(cam))
	end })
	more:Line(L["Make a copy"], { when = HasScript, go = function()
		local from = Script(cam)
		local icon = IconOf(cam)
		local script = from and ns.AddCameraScript(from)
		if not script then return Full() end
		script.icon = script.icon or icon
		Show("camera", script.id)
	end })
	more:Line(L["Share"], { when = HasScript, go = function() ns.ShareCameraScript(Script(cam)) end })
	more:Line(L["Delete"], { when = Mine, go = function()
		ns.UseCameraPage(P.manager)
		ns.CameraPopups()
		ns.ShowPopup("CINEMATIC_CAMERA_DELETE", NameOf(cam), nil, cam)
	end })
	P.manager = { Changed = function()
		ns.CameraScriptChanged()
		if canvas:IsVisible() then Show(view, OnCam() and cam or nil) end
	end, Deleted = function()
		picked = "cozy"
		if canvas:IsVisible() then Show("home") end
	end }

	-- Which goes first ------------------------------------------------------------------------------------------------------
	local order = P.Card({ when = function() return view == "order" end })
	local orderRows, orderList = {}, {}
	local function OrderRow(n)
		local row = CreateFrame("Frame", nil, order.host)
		row:SetHeight(32)
		row.when = function() return orderList[n] ~= nil end
		row.num = Words(row, "GameFontNormal", tostring(n), "LEFT", 12)
		row.name = Words(row, "GameFontHighlight", "", "LEFT", 42)
		local function Arrow(step, x)
			local arrow = CreateFrame("Button", nil, row)
			arrow:SetSize(22, 22)
			arrow:SetPoint("RIGHT", x, 0)
			local art = "Interface\\ChatFrame\\UI-ChatIcon-Scroll" .. (step < 0 and "Up" or "Down")
			arrow:SetNormalTexture(art .. "-Up")
			arrow:SetPushedTexture(art .. "-Down")
			arrow:SetDisabledTexture(art .. "-Disabled")
			arrow:SetScript("OnClick", function()
				ns.MoveTriggerOrder(n, step)
				Redraw()
			end)
			return arrow
		end
		row.up, row.down = Arrow(-1, -36), Arrow(1, -10)
		function row.fit()
			row.name:SetText(orderList[n].name)
			row.up:SetEnabled(n > 1)
			row.down:SetEnabled(n < #orderList)
			return 32
		end
		orderRows[n] = order:Part(row)
	end
	local resetOrder = P.Card({ when = function() return view == "order" end, gap = 8 })
	resetOrder:Line(L["Put ours back"], { go = function() ns.ResetOursOrder() Redraw() end })

	-- What started lately -----------------------------------------------------------------------------------------------------
	local log = P.Card({ when = function() return view == "log" end })
	local logRows, seen = {}, -1
	local WHAT = { fired = "Started", skipped = "Held back", lost = "Lost", ended = "Ended" }
	local function LogRow(n)
		local row = CreateFrame("Frame", nil, log.host)
		local function At() local all = ns.triggerLog return all[#all - n + 1] end
		row.when = function() return At() ~= nil end
		row.clock = Words(row, "GameFontNormalSmall", "", "TOPLEFT", 12)
		row.clock:SetPoint("TOPLEFT", 12, -10)
		row.name = Words(row, "GameFontHighlightSmall", "")
		row.name:SetPoint("TOPLEFT", 76, -10)
		row.name:SetWidth(170)
		row.name:SetJustifyH("LEFT")
		row.why = Words(row, "GameFontHighlightSmall", "")
		row.why:SetPoint("TOPLEFT", 256, -10)
		row.why:SetWidth(W - 280)
		row.why:SetJustifyH("LEFT")
		row.why:SetWordWrap(true)
		row.why:SetTextColor(GRAY[1], GRAY[2], GRAY[3])
		function row.fit()
			local entry = At()
			row.clock:SetText(entry.clock)
			row.name:SetText(entry.name)
			row.why:SetText(L[WHAT[entry.what] or entry.what] .. ((entry.why or "") ~= "" and ": " .. entry.why or ""))
			local tall = row.why:GetStringHeight()
			return math.max(32, (type(tall) == "number" and tall or 12) + 20)
		end
		logRows[n] = log:Part(row)
	end
	log:Line(L["Nothing yet"], { when = function() return #ns.triggerLog == 0 end })
	local clearLog = P.Card({ when = function() return view == "log" and #ns.triggerLog > 0 end, gap = 8 })
	clearLog:Line(L["Clear"], { go = function() ns.ClearTriggerLog() Redraw() end })
	local watch, waited = CreateFrame("Frame", nil, log.frame), 0 -- (one number read twice a second, while the log shows)
	ns.SetOnUpdate(watch, function(_, elapsed)
		waited = waited + elapsed
		if waited < 0.5 then return end
		waited = 0
		if ns.triggerLog.version ~= seen then Redraw() end
	end)

	-- Kept up with every Refresh: what's on each camera read again, rows made for new ones, before the lines are laid out.
	function reader.Refresh()
		Read()
		if OnCam() and not model[cam] then
			view = "home"
			Place()
		end
		if not model[picked] then picked = "cozy" end
		for _, script in ipairs(ns.OwnCameraScripts()) do
			local id = script.id
			if not camRows[id] then CamRow(id, function() return model[id] ~= nil end) end
		end
		local count = 0
		for _, entry in ipairs(OnCam() and Here() or EMPTY) do if not entry.key then count = count + 1 end end
		if #own < count then
			for n = #own + 1, count do OwnLine(n) end
			EndWithAdd()
		end
		if open then
			local at = 0
			for _, entry in ipairs(Here()) do
				if not entry.key then
					at = at + 1
					if entry.lib == open then card.open, starts.sub.open = starts, own[at].line end
				end
			end
			open = nil
		end
		if OnCam() and MOVES[cam] then edited[cam] = Script(cam).edited and true or nil end
		if view == "order" then
			orderList = ns.TriggerOrderItems()
			for n = #orderRows + 1, #orderList do OrderRow(n) end
		elseif view == "log" then
			seen = ns.triggerLog.version
			for n = #logRows + 1, #ns.triggerLog do LogRow(n) end
		end
		P.Layout()
	end
	ns.ShowMeListen(function()
		for _, eye in ipairs(eyes) do eye:Update() end
		for _, row in pairs(camRows) do row.Hover() end
	end)
	-- What Reset page puts back besides the lines above: every built-in scene's camera, places and rule, as the Scenes
	-- page's Reset does (yours and their copies stay).
	kit.RecordKey(content, "cameraRows")
	for _, trigger in ipairs(ns.CAMERA_TRIGGERS) do
		if trigger.key ~= "Hearth" and trigger.key ~= "Teleport" and trigger.key ~= "Death" and not trigger.custom then
			for _, field in ipairs({ "camera", "music", "cine", "sceneOff" }) do
				if type(trigger[field]) == "string" then kit.RecordKey(content, trigger[field]) end
			end
			for _, lists in ipairs({ ns.CAMERA_ROW_LISTS, { "frameRules", "rowFollow" } }) do
				for _, list in ipairs(lists) do
					kit.RecordKey(content, list)
					kit.RecordRow(content, list, ns.CameraRowKey(trigger.key))
				end
			end
		end
	end
	reader.Refresh()
	canvas.PinTop(top, HIGH, 16)
	P.Done("Auto Cams")
	-- (For links from other pages, and the checks.)
	ns.autoCams = { P = P, Show = Show, Model = Read, Lines = lines, Own = own, Moves = moves, Starts = starts, Where = where,
		Rows = camRows, SetEntry = SetEntry, EntryOn = EntryOn, CamOn = CamOn, FlipCam = FlipCam, Bring = Bring,
		Add = function(on) adding = on P.Layout() end, SendHome = SendHome, AddKind = AddKind, Remove = Remove, More = more, Order = orderRows, Log = logRows,
		State = function() return view, cam, picked end }
	return P
end

-- A camera's page, from anywhere.
function ns.ShowAutoCam(id)
	ns.OpenOptions("Camera/Cameras")
	local canvas = ns.settingsCanvases and ns.settingsCanvases["Camera/Cameras"]
	if not ns.autoCams and canvas and ns.MakeLazyPages then
		ns.MakeLazyPages("a camera shown", { { canvas = canvas } })
	end
	if ns.autoCams then ns.autoCams.Show("camera", id) end
end
end) -- (ns.Module "cameras")
