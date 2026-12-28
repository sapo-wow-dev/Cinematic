-- Dragging the game's loot rolls, every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-rolls-drag-roll-vision.md):
--   python -I Tools/offline/run.py Tools/offline/rolldragmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rolldragmatrix.lua forever --base <ref>
-- windows: Quality of Life's Drag windows on or off, or Quality of Life left
-- out. vision: Roll Vision on or off. act:
--   frame    the game's roll frame dragged, then the game lays the rolls out again
--   panel    Roll Vision's own panel dragged (its test drops, Popup location Right), the same
--   first    Roll Vision's panel dragged before the game ever gave its rolls a place, then it does
--   earlier  a spot dropped before: the game lays the rolls out
--   loot     the loot window dragged (not a roll: Drag windows alone decides)
--   demo     Roll Vision's panel dragged while the welcome window's demo holds it
-- The real code on the style lab's real layout; the rule (the user,
-- 2026-12-11): while Roll Vision places the rolls they can be dragged and a
-- dropped spot is kept, with Drag windows off too; other windows follow Drag
-- windows; Drag windows off and Roll Vision off: as the game has them.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local DX, DY = 220, -160
local GAME_Y = 169 -- (the game's spot, clear of any bar)
local cursorX, cursorY = 500, 500

local function Load(qol)
	local F = dofile("Tools/style-lab/frames.lua")
	local t = {}
	t.ns, t.wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(w)
		F.Install(w)
		CinematicDB = { loadQoL = qol }
		InCombatLockdown = function() return false end
		IsMouseButtonDown = function() return false end
		GetUIPanel = function() return nil end
		GetCursorPosition = function() return cursorX, cursorY end
		C_Timer.After = function(_, fn) fn() end
		GroupLootContainer = CreateFrame("Frame", "GroupLootContainer", UIParent)
		t.box = GroupLootContainer
		t.box:SetSize(256, 60)
		t.roll = CreateFrame("Frame", "GroupLootFrame1", t.box)
		t.roll:SetSize(256, 60)
		t.roll:SetPoint("BOTTOM", t.box, "BOTTOM", 0, 0)
		t.roll:Show()
		LootFrame = CreateFrame("Frame", "LootFrame", UIParent)
		t.loot = LootFrame
		t.loot:SetSize(180, 240)
	end)
	return t
end

local loads = {}
local function Env(windows)
	local key = windows == "out" and "out" or "in"
	if not loads[key] then loads[key] = Load(key == "in") end
	local t = loads[key]
	-- (Two loads in one Lua: this one's frames are the game's now.)
	GroupLootContainer, GroupLootFrame1, LootFrame = t.box, t.roll, t.loot
	return t
end

local function Run(frame, script)
	local fn = frame and frame:GetScript(script)
	if fn then fn(frame, "LeftButton") end
end
local function Left(frame) return frame:GetLeft() end
local function GamePlaces(t)
	t.box:Show()
	t.box:ClearAllPoints()
	t.box:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, GAME_Y)
end
-- A drag of frame, and where the holder is once the game lays it out again.
local function Drag(t, frame, what)
	local left, top = what:GetLeft(), what:GetTop()
	cursorX, cursorY = 500, 500
	Run(frame, "OnDragStart")
	cursorX, cursorY = 500 + DX, 500 + DY
	Run(frame, "OnDragStop")
	if what == t.box then GamePlaces(t) end
	local nowLeft, nowTop = what:GetLeft(), what:GetTop()
	if not (left and nowLeft) then return "no place" end
	if math.abs(nowLeft - left - DX) < 1 and math.abs(nowTop - top - DY) < 1 then return "dragged, kept" end
	if math.abs(nowLeft - left) < 1 and math.abs(nowTop - top) < 1 then return "not dragged" end
	return ("moved %d %d"):format(nowLeft - left, nowTop - top)
end
local function Card(t)
	t.ns.TestRollWindow(true)
	local window = _G.CinematicRolls
	local update = window:GetScript("OnUpdate")
	for _ = 1, 3 do update(window, 0.1) end
	for _, child in ipairs({ window:GetChildren() }) do
		if child:GetScript("OnDragStart") and child:IsShown() then return child, window end
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "rolls-drag",
	fixed = { client = client },
	dims = {
		{ "windows", { "on", "off", "out" } },
		{ "vision", { "on", "off" } },
		{ "act", { "frame", "panel", "first", "earlier", "loot", "demo" } },
	},
	cell = function(c)
		local t = Env(c.windows)
		local ns, box = t.ns, t.box
		local db = ns.db
		ns.rollDemoSpot = nil
		ns.CloseRollWindow()
		db.handleQuality = c.windows ~= "out" -- (v2.1.78's page switch, off to start with there: for a diff against that code; nothing reads it now.)
		db.dragPanels, db.centerPanels = c.windows == "on", false
		db.rollWindow, db.rollPlace = c.vision == "on", "right"
		db.panelSpots, db.rollSpot = nil, nil
		box:ClearAllPoints()
		box:Hide()
		t.loot:Hide()
		if c.act == "frame" then
			GamePlaces(t)
			return Drag(t, t.roll, box)
		elseif c.act == "panel" then
			GamePlaces(t)
			local card = Card(t)
			return Drag(t, card, box)
		elseif c.act == "first" then
			t.roll:Hide() -- (nothing of the game's up)
			local card, window = Card(t)
			Run(card, "OnDragStart")
			window:ClearAllPoints()
			window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 900, 700)
			Run(card, "OnDragStop")
			local spot = db.panelSpots and db.panelSpots.GroupLootContainer
			t.roll:Show()
			return spot and "kept" or "not kept"
		elseif c.act == "earlier" then
			db.panelSpots = { GroupLootContainer = { "TOPLEFT", "BOTTOMLEFT", 1000, 500 } }
			GamePlaces(t)
			return math.abs(Left(box) - 1000) < 1 and math.abs(box:GetTop() - 500) < 1 and "the dropped spot" or "another spot"
		elseif c.act == "loot" then
			t.loot:ClearAllPoints()
			t.loot:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -300)
			t.loot:Show()
			Run(t.loot, "OnShow")
			return Drag(t, t.loot, t.loot)
		end
		GamePlaces(t)
		local card = Card(t)
		ns.rollDemoSpot = function() return 700, 800 end
		Drag(t, card, box)
		ns.rollDemoSpot = nil
		return db.panelSpots and db.panelSpots.GroupLootContainer and "a spot saved" or "nothing saved"
	end,
	pins = {
		{ "act=frame", "dragged, kept" },
		{ "act=panel", "dragged, kept" },
		{ "act=first", "kept" },
		{ "act=earlier", "the dropped spot" },
		-- (Neither switch: as the game has them.)
		{ "act=frame vision=off windows=off", "not dragged" },
		{ "act=frame vision=off windows=out", "not dragged" },
		{ "act=panel vision=off windows=off", "not dragged" },
		{ "act=panel vision=off windows=out", "not dragged" },
		{ "act=first vision=off windows=off", "not kept" },
		{ "act=first vision=off windows=out", "not kept" },
		{ "act=earlier vision=off windows=off", "another spot" },
		{ "act=earlier vision=off windows=out", "another spot" },
		-- (Another window: Drag windows alone.)
		{ "act=loot", "not dragged" },
		{ "act=loot windows=on", "dragged, kept" },
		-- (The demo: the player's own spot isn't changed from it.)
		{ "act=demo", "nothing saved" },
	},
})
-- luacheck: pop
os.exit((cells.fails or 0) == 0 and 0 or 1)
