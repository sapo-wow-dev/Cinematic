-- With Offhand's two monitors, what places itself on the screen goes by the one the game is on (dev tool, offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/offhandplaces.lua [forever|retail] < /dev/null
--   ... dump   (each one's place with no span, to compare two versions of the code: must be the same)
-- A 4000x2560 window: a tall 1440 monitor on the left, the game's 2560x1440 on the right and low. The rescue is
-- Offhand 2.1.5's (Core/SeamRedirect.lua, every 2 s): a shown frame on UIParent, of one point, its middle on the
-- game's side and its top over the game's screen goes to that screen's middle. One of ours it takes is in the
-- wrong place, and one we place again flashes (B105). Real layout: Tools/style-lab/frames.lua.
-- Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client, dump = arg and arg[1] or "forever", arg and arg[2] == "dump"
local WINDOW_W, WINDOW_H = 4000, 2560
local GAME = { isSpanned = true, left = 1440, bottom = 0, right = 4000, top = 1440, width = 2560, height = 1440 }
local WHOLE = { isSpanned = false, left = 0, bottom = 0, right = WINDOW_W, top = WINDOW_H, width = WINDOW_W, height = WINDOW_H }

local F = dofile("Tools/style-lab/frames.lua")
local callbacks, anchor, rectNow = {}, nil, WHOLE
local made = {} -- (every frame: their scripts lead to the files' locals)
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	F.SetUISize(WINDOW_W, WINDOW_H)
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "Offhand" end)
	local create = CreateFrame
	_G.CreateFrame = function(...)
		local frame = create(...)
		made[#made + 1] = frame
		return frame
	end
	_G.StaticPopup_FindVisible = function() return nil end
	anchor = CreateFrame("Frame", "OffhandMainhandFrame", UIParent)
	anchor:SetAllPoints(UIParent)
	_G.Offhand = { API = {
		GetMainhandFrame = function() return anchor end,
		GetMainhandRect = function() return rectNow end,
		RegisterGeometryCallback = function(owner, fn) callbacks[owner] = fn return true end,
	} }
end)
local db = ns.db
local fails, checks = 0, 0
local function Check(name, ok, detail)
	checks = checks + 1
	if not ok then fails = fails + 1 end
	if not dump then print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or "")) end
end
local function Span(rect)
	rectNow = rect
	anchor:ClearAllPoints()
	anchor:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", rect.left, rect.bottom)
	anchor:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", rect.right, rect.top)
	for _, fn in pairs(callbacks) do fn(rect, "test", 1) end
end

-- A file's own local, found through the closures that use it.
local function Local(file, name)
	local seen, queue = {}, {}
	local function Add(value)
		if type(value) == "function" and not seen[value] then
			seen[value] = true
			queue[#queue + 1] = value
		end
	end
	for _, value in pairs(ns) do if type(value) == "function" then Add(value) end end
	for _, frame in ipairs(made) do
		for _, fn in pairs(type(rawget(frame, "_scripts")) == "table" and frame._scripts or {}) do Add(fn) end
	end
	for i = 1, 1e6 do
		local at = queue[i]
		if not at then return nil end
		if type(at) == "function" then
			local info = debug.getinfo(at, "S")
			if info.what ~= "C" then
				local here = info.source:gsub("\\", "/"):find(file, 1, true)
				for n = 1, 255 do
					local key, value = debug.getupvalue(at, n)
					if not key then break end
					if here and key == name and value ~= nil then return value end
					if type(value) == "function" then Add(value) end
				end
			end
		end
	end
end

-- Where a frame is, UIParent's units: its left, right, bottom, top.
local function Rect(frame)
	local l, r, b, t = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
	if not (l and r and b and t) then return end
	local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return l * k, r * k, b * k, t * k
end

local function None() return nil end
local THINGS = {}
local function Thing(name, make) THINGS[#THINGS + 1] = { name = name, make = make } end

Thing("flight line", function()
	return ns.FlightLineFrame, Local("Visions/FlightLine.lua", "Place")
end)
Thing("flight line, bottom", function()
	local place = Local("Visions/FlightLine.lua", "Place")
	return ns.FlightLineFrame, function()
		db.cardDepartureLinePlace = "bottom"
		place()
		db.cardDepartureLinePlace = "top"
	end
end)
Thing("Chat Cam subtitles", function()
	ns.ShowSubtitle("CHAT_MSG_SAY", "Someone", "A line said")
	return Local("Camera/ChatCamSubtitles.lua", "holder"), function()
		ns.ShowSubtitle("CHAT_MSG_SAY", "Someone", "A line said")
	end
end)
Thing("Range Vision's mark", function()
	return _G.CinematicRangeHint, Local("Visions/RangeHint.lua", "Place")
end)
Thing("gains card", function()
	Local("Visions/GainsCard.lua", "Make")()
	return _G.CinematicGainsCard, Local("Visions/GainsCard.lua", "Place")
end)
Thing("Emote Vision's own spot", function()
	C_Texture.GetAtlasInfo = None -- (the stand-in has no numbers for one)
	ns.TestEmoteVision()
	db.emoteVisionSpot = "own"
	return ns.EmoteVisionCard(), Local("Visions/EmoteVision.lua", "Place")
end)
Thing("Damage Vision", function()
	ns.TestDamageVision(true)
	db.damageVisionSpot = "own"
	return _G.CinematicDamageVision, Local("Visions/DamageVision.lua", "Place")
end)
Thing("Quest Talk's bubble, Opposite", function()
	if not rawget(_G, "CinematicQuestTalkBubble") then Local("Visions/QuestTalk.lua", "CreateBubble")() end
	local place = Local("Visions/QuestTalk.lua", "Place")
	return _G.CinematicQuestTalkBubble, function()
		db.questTalkPlace = "opposite"
		place()
	end
end)
Thing("Quest Talk's bubble, Fixed", function()
	local place = Local("Visions/QuestTalk.lua", "Place")
	return _G.CinematicQuestTalkBubble, function()
		db.questTalkPlace = "fixed"
		place()
	end
end)
Thing("Quest Talk's list", function()
	if not rawget(_G, "CinematicQuestTalkPanel") then Local("Visions/QuestTalk.lua", "CreatePanel")() end
	local place = Local("Visions/QuestTalk.lua", "PlacePanel")
	return _G.CinematicQuestTalkPanel, function()
		local bubble = _G.CinematicQuestTalkBubble
		if bubble then bubble.follow = false end
		place()
	end
end)
Thing("Quest item button", function()
	return _G.CinematicQuestItemButton, Local("Visions/QuestItemButton.lua", "Place")
end)
Thing("rolls, no spot of the game's", function()
	if not rawget(_G, "CinematicRolls") then Local("Visions/RollWindow.lua", "CreateWindow")() end
	return _G.CinematicRolls, Local("Visions/RollWindow.lua", "Place")
end)
Thing("time of day at login", function()
	-- (The game's zone name, where Offhand puts it: high on the game's screen.)
	local zone = CreateFrame("Frame", nil, UIParent)
	zone:SetAllPoints(UIParent)
	local name = zone:CreateFontString(nil, "OVERLAY", "ZoneTextFont")
	name:SetPoint("TOP", UIParent, "BOTTOM", 0, 1300)
	name:SetText("Darkshore")
	_G.ZoneTextFrame, _G.ZoneTextString, _G.SubZoneTextString = zone, name, name
	_G.GetGameTime = function() return 9, 30 end
	ns.ShowTimeOfDayTitle(true)
	return Local("Visions/TimeOfDay.lua", "timeTitle").text, Local("Visions/TimeOfDay.lua", "PlaceTimeTitle")
end)
Thing("Exit camera box", function()
	local box = ns.ExitCameraBox("Exit", None)
	return box, function() box.anchor = false box:Place() end
end)

Span(WHOLE)
local placed = {}
for _, thing in ipairs(THINGS) do
	local ok, frame, place = pcall(thing.make)
	if ok and frame and place then
		placed[#placed + 1] = { name = thing.name, frame = frame, place = place }
	else
		print(("not made here: %s (%s)"):format(thing.name, ok and (frame and "no Place" or "no frame") or tostring(frame)))
	end
end

local function Where(at)
	local l, r, b, t = Rect(at.frame)
	return l and ("%.1f %.1f %.1f %.1f"):format(l, r, b, t) or "nowhere"
end
local function PlaceIt(at)
	local ok, err = pcall(at.place)
	if not ok then return "ERROR " .. tostring(err) end
	return Where(at)
end

local before = {}
for i, at in ipairs(placed) do
	before[i] = PlaceIt(at)
	if dump then print(at.name .. ": " .. before[i]) end
end
if dump then os.exit(0) end
Check("all of them made", #placed == #THINGS, #placed)

Span(GAME)
for _, at in ipairs(placed) do
	local where = PlaceIt(at)
	local l, r, b, t = Rect(at.frame)
	Check(at.name .. ": on the game's screen", l and l >= GAME.left - 1 and r <= GAME.right + 1 and b >= GAME.bottom - 1
		and t <= GAME.top + 1, where)
end

-- Where a player dragged something stays theirs, spanned or not.
local range, damage = _G.CinematicRangeHint, _G.CinematicDamageVision
for _, at in ipairs(placed) do
	if at.frame == range or at.frame == damage then
		local x, y = at.frame == range and "rangeHintX" or "damageVisionX", at.frame == range and "rangeHintY" or "damageVisionY"
		local wasX, wasY = db[x], db[y]
		db[x], db[y] = at.frame == range and 0.2 or -900, at.frame == range and 0.7 or 300
		Span(WHOLE)
		local whole = PlaceIt(at)
		Span(GAME)
		Check(at.name .. ": dragged, it stays there", PlaceIt(at) == whole, whole)
		db[x], db[y] = wasX, wasY
	end
end

for _, at in ipairs(placed) do
	if at.name == "time of day at login" then
		local l, r = Rect(at.frame)
		Check("the time of day: in the game's screen's middle", l and math.abs((l + r) / 2 - 2720) < 1, l and (l + r) / 2)
	end
end

-- Your own combat text's middle, and which half you clicked an NPC on.
local board = Local("Style/SelfTextStyle.lua", "screen")
Check("your combat text: from the game's screen's middle", board and board.anchor == anchor)
local Share = Local("Camera/QuestCam.lua", "CursorShare")
local cursor = _G.GetCursorPosition
local k = UIParent:GetEffectiveScale()
_G.GetCursorPosition = function() return (1440 + 640) * k, 100 end
Check("a click a quarter across the game's screen", Share and math.abs(Share() - 0.25) < 0.001, Share and Share())
_G.GetCursorPosition = cursor

Span(WHOLE)
for i, at in ipairs(placed) do
	local after = PlaceIt(at)
	Check(at.name .. ": the span ended, as before", after == before[i] and not after:find("^ERROR") and after ~= "nowhere", before[i] == after and after or (before[i] .. " -> " .. after))
end
Check("your combat text: the span ended", board and board.anchor == UIParent)

print(fails == 0 and ("ALL PASS " .. checks) or (fails .. " FAILED of " .. checks))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
