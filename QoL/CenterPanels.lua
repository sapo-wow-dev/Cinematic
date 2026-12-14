-- Cinematic: the game's windows (quest log, group finder, character,
-- spellbook...), on the Quality of life page.
--
-- centerPanels: the ones the game opens on the left open in the middle of the
-- screen instead. The game still lines its windows up side by side as it
-- always does; the whole row is then slid across so it sits in the middle, so
-- two open at once still sit next to each other. Anything another addon has
-- moved (anchored any other way) is left alone, and the row with it.
-- Talking to a quest giver is the exception: the middle is where they stand,
-- so a row with a quest window in it sits a little in from the left edge
-- instead (far enough in to show it isn't stuck there: it can be dragged).
-- So does a narrow row (the character, trade, merchant or mail window on its
-- own): in the middle it only covers your character, and to the side it
-- leaves the world in view. A row to the side is centered top to bottom too.
-- Wide rows sit to the right, near the top (WIDE_RIGHT, WIDE_TOP).
-- centerPanelsMiddle: every row dead center instead, both ways (but a talking
-- row with Quest Vision's Opposite clicked); one that would cover a window you
-- dropped there goes beside it (BesideDropped).
--
-- dragPanels: drag a window to move it. It opens where it was last dropped
-- from then on, saved in the profile (panelSpots, window name -> where; the
-- game puts it back in its slot whenever it or another window opens or
-- closes: it's moved back to the drop each time). The Put windows back button
-- forgets them (ns.ForgetPanelSpots). The game's loot rolls drag with Roll
-- Vision on too, whatever dragPanels says (RollsDrag). The game's own layout
-- cache is kept out of it (SetUserPlaced(false)). Windows without a name are remembered only
-- while they stay open. Spots are saved as shares of the screen (ns.SpotShares),
-- so they still fit after a change of resolution, aspect ratio or UI scale.
--
-- Protected windows can't be moved in a fight: those wait for it to end, and
-- can't be dragged then.
local _, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("QoL/CenterPanels.lua")

-- The game's window slots, left to right.
local AREAS = { "left", "center", "right", "doublewide" }

-- Windows for talking to someone, and how far in from the left edge a row
-- with one of them starts (a share of the screen's width).
local TALK = { QuestFrame = true, GossipFrame = true }
local TALK_LEFT = 0.12

-- Windows that share one spot: talking to someone goes from the gossip window
-- to the quest window and back, two windows to the game, one to the player.
local SPOT_NAME = { QuestFrame = "GossipFrame" }

-- Shop windows: with Quest Vision's Opposite clicked they can follow the talk (PlaceShop).
local SHOP = { MerchantFrame = true }

-- Rows narrower than this (UIParent's units) sit there too. Retail's
-- character window with its stats open is 540 wide; the group finder, 563,
-- stays in the middle.
local NARROW = 560
-- ...and start further in than a talking row: nearer the middle, still clear
-- of your character.
local NARROW_LEFT = 0.18
-- Wide rows (quest log, group finder, profession book...): to the right,
-- their right edge this far in from the screen's right edge and their top
-- this far down from its top (shares of the screen's width and height),
-- leaving your character in view on the left. Always kept on the screen
-- (EDGE from its edges, UIParent's units).
local WIDE_RIGHT = 0.17
local WIDE_TOP = 0.115
local EDGE = 8

local function Number(value)
	if issecretvalue and issecretvalue(value) then
		return nil
	end
	return type(value) == "number" and value or nil
end

local function Locked(frame)
	return InCombatLockdown() and frame:IsProtected()
end

-- A saved spot: { left, top, width, height }, all shares of the screen. left
-- and top are how far across the room the window has to move in (0 against
-- the left or top edge, 1 against the right or bottom, 0.5 in the middle), so
-- a window dropped against an edge stays there on a narrower screen; width
-- and height, its size when dropped. Placed by its top left corner: a window
-- that grows later grows right and down, as it always has.

-- The frame's units to UIParent's (1 for nil).
local function ToUI(frame)
	local scale = type(frame) == "table" and frame.GetEffectiveScale and Number(frame:GetEffectiveScale())
	local uiScale = Number(UIParent:GetEffectiveScale())
	return scale and uiScale and scale > 0 and uiScale > 0 and scale / uiScale or 1
end

local function ScreenSize()
	local width, height = Number(UIParent:GetWidth()), Number(UIParent:GetHeight())
	if width and height and width > 0 and height > 0 then
		return width, height
	end
end

local function Share(distance, room)
	if room <= 0 then
		return 0
	end
	return math.max(0, math.min(1, distance / room))
end

-- A spot from a window's top left corner and size, in the frame's own units
-- (nil frame: UIParent's). Nil if they can't be read.
function ns.SpotShares(frame, left, top, width, height)
	local screenWidth, screenHeight = ScreenSize()
	left, top, width, height = Number(left), Number(top), Number(width), Number(height)
	if not screenWidth or not left or not top or not width or not height then
		return nil
	end
	local toUI = ToUI(frame)
	left, top, width, height = left * toUI, top * toUI, width * toUI, height * toUI
	return {
		left = Share(left, screenWidth - width),
		top = Share(screenHeight - top, screenHeight - height),
		width = math.min(1, width / screenWidth),
		height = math.min(1, height / screenHeight),
	}
end

-- ...and back: the top left corner and size on this screen, in the frame's
-- own units. Nil if it isn't one.
function ns.SpotFromShares(frame, spot)
	local screenWidth, screenHeight = ScreenSize()
	if not screenWidth or type(spot) ~= "table" then
		return nil
	end
	local left, top, width, height = spot.left, spot.top, spot.width, spot.height
	if type(left) ~= "number" or type(top) ~= "number" or type(width) ~= "number" or type(height) ~= "number" then
		return nil
	end
	width, height = width * screenWidth, height * screenHeight
	local toUI = ToUI(frame)
	left = left * math.max(0, screenWidth - width)
	top = screenHeight - top * math.max(0, screenHeight - height)
	return left / toUI, top / toUI, width / toUI, height / toUI
end

-- Dragging. Kept in our own tables: fields added to the game's frames taint them.
local hooked = {}  -- frame -> true once it can be dragged
local moving = {}  -- frame -> where the mouse and the window started, while it's being dragged
local dropped = {} -- frame -> { point, relativePoint, x, y } for windows without a name, while they stay open
-- The shop window, following the talk (see PlaceShop): { x, y } while one
-- that follows is open; false: one that doesn't (or was dragged).
local shop

-- Where the window with this name was last dropped, or nil: { point,
-- relativePoint, x, y } in the window's own units, on this screen.
local function NamedSpot(name)
	local spots = ns.db and ns.db.panelSpots
	if type(spots) ~= "table" then
		return nil
	end
	local key = SPOT_NAME[name] or name
	if not spots[key] then
		-- (a spot saved before they were shared is still used, for both)
		for other, shared in pairs(SPOT_NAME) do
			if shared == key and spots[other] then
				key = other
				break
			end
		end
	end
	local spot = spots[key]
	if type(spot) ~= "table" then
		return nil
	end
	local frame = _G[name]
	if spot.left ~= nil then
		local left, top = ns.SpotFromShares(frame, spot)
		return left and { "TOPLEFT", "BOTTOMLEFT", left, top } or nil
	end
	-- (Saved before spots were shares: made one against this screen, once the
	-- window is there to measure. Until then, used as it is.)
	if spot[1] == "TOPLEFT" and spot[2] == "BOTTOMLEFT" and type(frame) == "table" and frame.GetWidth then
		local width = Number(frame:GetWidth())
		local shares = width and width > 0 and ns.SpotShares(frame, spot[3], spot[4], width, frame:GetHeight())
		if shares then
			spots[key] = shares
		end
	end
	return spot
end

-- Saves where the window with this name was dropped (a spot of shares, or
-- one that can't be: { point, relativePoint, x, y }).
local function SaveSpot(name, spot)
	if type(ns.db.panelSpots) ~= "table" then
		ns.db.panelSpots = {}
	end
	local shared = SPOT_NAME[name]
	if shared then
		ns.db.panelSpots[name] = nil
	end
	ns.db.panelSpots[shared or name] = spot
end

-- Whether the game's loot rolls can be dragged, and a spot they were dropped
-- in counts: with Drag windows on, or while Roll Vision places them (with
-- Quality of Life left out too: the user, 2026-12-11; card
-- Tools/audits/2026-12-11-rolls-drag-roll-vision.md).
local ROLLS = "GroupLootContainer"
local function RollsDrag()
	return ns.Setting("dragPanels") or ns.RollsTopLeft and ns.RollsTopLeft() or false
end

-- Whether the window can be dragged: all of them with dragPanels; the loot
-- rolls also while Roll Vision places them (RollsDrag); the talking ones also
-- while Quest Vision's Where they go places them (Custom
-- dialogue frames off: ns.TalkWindowPlace).
local function CanDrag(frame)
	if ns.Setting("dragPanels") then
		return true
	end
	if frame == GroupLootContainer then
		return RollsDrag()
	end
	return TALK[frame:GetName() or ""] and ns.TalkWindowPlace and ns.TalkWindowPlace() ~= nil or false
end

-- Where the window was last dropped, or nil.
local function Spot(frame)
	if not CanDrag(frame) then
		return nil
	end
	local name = frame:GetName()
	if name then
		return NamedSpot(name)
	end
	return dropped[frame]
end

-- Being dragged: by us, or held down under the mouse (the game's own drags,
-- or ours before we heard of it). Moving a window then breaks the drag: the
-- window loses its place under the mouse and sticks to the screen's edge.
local function Held(frame)
	if moving[frame] then
		return true
	end
	return IsMouseButtonDown and IsMouseButtonDown("LeftButton") and ns.Flag(frame:IsMouseOver()) and true or false
end

-- For /cine debug panels: once it has run, each drag of an open window is
-- logged (where it starts and stops, the mouse, and anything else that moves
-- the window or starts moving it meanwhile, with who called), printed next time.
local dragLog, logging, logHooked = {}, false, {}
local following = false -- (our own moves while dragging aren't logged)

local function Where(frame)
	local point, _, relativePoint, x, y = frame:GetPoint(1)
	local cx, cy = GetCursorPosition()
	return ("%s %s %s %s, top %s left %s, mouse %d %d, scale %s"):format(tostring(point), tostring(relativePoint),
		tostring(Number(x)), tostring(Number(y)), tostring(Number(frame:GetTop())), tostring(Number(frame:GetLeft())),
		cx or 0, cy or 0, tostring(Number(frame:GetEffectiveScale())))
end

local function Log(frame, what)
	if not logging then
		return
	end
	if #dragLog >= 40 then
		table.remove(dragLog, 1)
	end
	dragLog[#dragLog + 1] = ("%.2f %s %s: %s"):format(GetTime(), tostring(frame:GetName()), what, Where(frame))
end

local function Caller()
	local stack = (ns.Stack(4, 2, 0):match(".+") or "?"):gsub("\n", " < "):gsub("Interface[/\\]AddOns[/\\]", "")
	return stack
end

local function LogHook(frame)
	if logHooked[frame] then
		return
	end
	logHooked[frame] = true
	for _, method in ipairs({ "SetPoint", "ClearAllPoints", "StartMoving", "StopMovingOrSizing" }) do
		hooksecurefunc(frame, method, function()
			if (Held(frame) or method == "StartMoving") and not following then
				Log(frame, method .. " by " .. Caller())
			end
		end)
	end
end

-- The drag itself is ours: the game's StartMoving anchors the window by
-- offsets that can be far off its real spot (seen on the settings window:
-- 500 above the screen's top), and keeping it on the screen then pins it to
-- the edge until the mouse has gone that far back. Instead the window
-- follows the mouse from where it really is, kept on the screen.
local dragger = CreateFrame("Frame")
dragger:Hide()

local function Follow(frame, drag)
	local scale = Number(frame:GetEffectiveScale())
	local width, height = Number(frame:GetWidth()), Number(frame:GetHeight())
	local uiScale = Number(UIParent:GetEffectiveScale())
	local screenWidth, screenHeight = Number(UIParent:GetWidth()), Number(UIParent:GetHeight())
	if not scale or scale <= 0 or not width or not height or not uiScale or not screenWidth or not screenHeight then
		return
	end
	-- (all in the window's own units)
	screenWidth, screenHeight = screenWidth * uiScale / scale, screenHeight * uiScale / scale
	local cx, cy = GetCursorPosition()
	local x = drag.left + (cx - drag.cx) / scale
	local y = drag.top + (cy - drag.cy) / scale
	x = math.max(0, math.min(x, screenWidth - width))
	y = math.min(screenHeight, math.max(y, height))
	following = true
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
	following = false
end

ns.SetOnUpdate(dragger, function(self)
	local any = false
	for frame, drag in pairs(moving) do
		any = true
		if Locked(frame) then
			moving[frame] = nil
		else
			Follow(frame, drag)
		end
	end
	if not any then
		self:Hide()
	end
end)

local function DragStart(frame)
	Log(frame, "drag start")
	if CanDrag(frame) and not Locked(frame) then
		local left, top = Number(frame:GetLeft()), Number(frame:GetTop())
		if not left or not top then
			return
		end
		local cx, cy = GetCursorPosition()
		moving[frame] = { cx = cx, cy = cy, left = left, top = top }
		dragger:Show()
	end
end

local function DragStop(frame)
	local drag = moving[frame]
	if not drag then
		return
	end
	if not Locked(frame) then
		Follow(frame, drag)
	end
	Log(frame, "drag stop")
	moving[frame] = nil
	if shop and SHOP[frame:GetName() or ""] then
		shop = false -- (dropped somewhere: stays there)
	end
	frame:SetUserPlaced(false)
	local point, _, relativePoint, x, y = frame:GetPoint(1)
	x, y = Number(x), Number(y)
	if not x or not y then
		return
	end
	local spot = { point, relativePoint, x, y }
	local name = frame:GetName()
	if name and ns.db then
		local shares = point == "TOPLEFT" and relativePoint == "BOTTOMLEFT"
			and ns.SpotShares(frame, x, y, frame:GetWidth(), frame:GetHeight())
		SaveSpot(name, shares or spot)
	else
		dropped[frame] = spot
	end
end

local function Closed(frame)
	moving[frame] = nil
	dropped[frame] = nil
end

-- Most windows are covered edge to edge by their contents (lists, insets,
-- the character model), which take the mouse before the window does: a strip
-- of our own along the title bar is grabbed instead. It stops short of the
-- top right corner, where the close and maximize buttons are.
local HANDLE_HEIGHT = 24
local HANDLE_RIGHT = 64

local handles = {} -- frame -> its title bar strip
-- (Whether any strip is up: the windows are looked at once more to take them down,
-- then not at all with the switches off. Audit 2026-11-25: next(handles) kept every
-- window open and close rearranging them for good once one strip was ever made.)
local stripsUp = false

-- Not with a controller: the gamepad cursor stops on every frame that takes the
-- mouse, and the strip is an invisible one along the window's top (in the bags,
-- a stop at their top left before the first slot). The window itself can still
-- be dragged where its contents leave room.
local function StripShown(drag)
	return drag and not (ns.IsGamePadOn and ns.IsGamePadOn()) or false
end

local function MakeDraggable(frame, left)
	if hooked[frame] or Locked(frame) then
		return
	end
	hooked[frame] = true
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:HookScript("OnDragStart", DragStart)
	frame:HookScript("OnDragStop", DragStop)
	-- (letting go ends a drag too: OnDragStop doesn't always come)
	frame:HookScript("OnMouseUp", DragStop)
	frame:HookScript("OnHide", Closed)
	local handle = CreateFrame("Frame", nil, frame)
	handle:SetPoint("TOPLEFT", frame, "TOPLEFT", left or 0, 0)
	handle:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -HANDLE_RIGHT, 0)
	handle:SetHeight(HANDLE_HEIGHT)
	handle:SetFrameLevel(frame:GetFrameLevel() + 10)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function() DragStart(frame) end)
	handle:SetScript("OnDragStop", function() DragStop(frame) end)
	handle:SetScript("OnMouseUp", function() DragStop(frame) end)
	handles[frame] = handle
end

local waitingForCombat = false

-- The game's windows that are open, and which of them sit where the game put
-- them (the row). nil when one is anchored some other way (another addon
-- moved it) or can't be moved now.
local open, row = {}, {}
local function OpenPanels()
	wipe(open)
	wipe(row)
	for _, area in ipairs(AREAS) do
		local ok, frame = pcall(GetUIPanel, area)
		if ok and type(frame) == "table" and frame.GetPoint and ns.Flag(frame:IsShown()) then
			if Locked(frame) then
				waitingForCombat = true
				return nil
			end
			open[#open + 1] = frame
			if not Spot(frame) then
				if ns.NumPoints(frame) ~= 1 then
					return nil
				end
				local point, relativeTo, relativePoint = frame:GetPoint(1)
				if point ~= "TOPLEFT" or relativePoint ~= "TOPLEFT" or relativeTo ~= UIParent then
					return nil
				end
				row[#row + 1] = frame
			end
		end
	end
	return open, row
end

-- The edges of the open windows that aren't in the row (dropped somewhere:
-- Spot), in UIParent's units: { left, right, top, bottom } each.
local function DroppedEdges(uiScale)
	local edges = {}
	for _, frame in ipairs(open) do
		local inRow = false
		for _, each in ipairs(row) do
			inRow = inRow or each == frame
		end
		local left, right = Number(frame:GetLeft()), Number(frame:GetRight())
		local top, bottom, scale = Number(frame:GetTop()), Number(frame:GetBottom()), Number(frame:GetEffectiveScale())
		if not inRow and left and right and top and bottom and scale then
			local toUI = scale / uiScale
			edges[#edges + 1] = { left * toUI, right * toUI, top * toUI, bottom * toUI }
		end
	end
	return edges
end

-- Dead center (centerPanelsMiddle) and a window you dropped there: the row
-- would open on top of it. It goes beside the dropped windows it would cover
-- instead (right of them if it fits, else left, else it stays put).
local function BesideDropped(target, width, top, bottom, screenWidth, dropped)
	local spanLeft, spanRight
	for _, edge in ipairs(dropped or {}) do
		if edge[1] < target + width and edge[2] > target and edge[4] < top and edge[3] > bottom then
			spanLeft = spanLeft and math.min(spanLeft, edge[1]) or edge[1]
			spanRight = spanRight and math.max(spanRight, edge[2]) or edge[2]
		end
	end
	if not spanLeft then
		return target
	end
	if spanRight + EDGE + width <= screenWidth - EDGE then
		return spanRight + EDGE
	elseif spanLeft - EDGE - width >= EDGE then
		return spanLeft - EDGE - width
	end
	return target
end

-- How far to move a row (shift right, rise up), all in UIParent's units: r
-- is the row's edges (left, right, top, bottom) and whether it has a talk
-- window (talk); screen its width and height; dropped the edges of windows
-- dropped elsewhere (DroppedEdges). keepClear, center, middle as CenterRow.
-- Pure, for Tools/offline/panelspots.lua.
function ns.PanelRowMove(r, screenWidth, screenHeight, keepClear, center, middle, dropped)
	local rowLeft, rowRight, rowTop, rowBottom, talk = r.left, r.right, r.top, r.bottom, r.talk
	middle = center and middle and not (talk and keepClear) and true or false
	local side = talk or rowRight - rowLeft < NARROW
	local target = not center and rowLeft or (middle and (screenWidth - (rowRight - rowLeft)) / 2)
		or (talk and screenWidth * TALK_LEFT) or (side and screenWidth * NARROW_LEFT)
		or screenWidth * (1 - WIDE_RIGHT) - (rowRight - rowLeft)
	if talk and keepClear and (target + (rowRight - rowLeft) / 2 > screenWidth / 2) == (keepClear == "right") then
		target = screenWidth - target - (rowRight - rowLeft)
	end
	-- To the side, centered top to bottom (a row taller than the screen keeps
	-- its top on it).
	local rise
	if not center then
		rise = 0
	elseif side or middle then
		rise = math.min((screenHeight + rowTop - rowBottom) / 2, screenHeight) - rowTop
	else
		-- (A row too tall for that keeps its bottom on the screen, and its top.)
		local top = math.min(screenHeight - EDGE, math.max(screenHeight * (1 - WIDE_TOP), rowTop - rowBottom + EDGE))
		rise = top - rowTop
	end
	if middle then
		target = BesideDropped(target, rowRight - rowLeft, rowTop + rise, rowBottom + rise, screenWidth, dropped)
	end
	-- A row wider than the screen keeps its left edge on it.
	return math.max(target - rowLeft, -rowLeft), rise
end

-- keepClear: Quest Vision's Opposite clicked (Custom dialogue frames off),
-- the half of the screen the NPC's on ("left" or "right"): a talking row on
-- it goes to the mirror of its spot on the other half. center: centerPanels
-- (else the row stays where the game put it, but for that). middle:
-- centerPanelsMiddle, every row dead center (a talking row with Opposite
-- clicked still keeps clear of the NPC: that's what Opposite is for).
local function CenterRow(keepClear, center, middle)
	if #row == 0 then
		return
	end
	-- (a window being dragged isn't moved under the mouse)
	for _, frame in ipairs(row) do
		if Held(frame) then
			return
		end
	end
	local uiScale = Number(UIParent:GetEffectiveScale())
	local screenWidth, screenHeight = Number(UIParent:GetWidth()), Number(UIParent:GetHeight())
	if not uiScale or not screenWidth or not screenHeight then
		return
	end
	-- The row's edges, in UIParent's units.
	local rowLeft, rowRight, rowTop, rowBottom, talk
	for _, frame in ipairs(row) do
		talk = talk or TALK[frame:GetName() or ""]
		local left, right, scale = Number(frame:GetLeft()), Number(frame:GetRight()), Number(frame:GetEffectiveScale())
		local top, bottom = Number(frame:GetTop()), Number(frame:GetBottom())
		if not left or not right or not top or not bottom or not scale then
			return
		end
		left, right = left * scale / uiScale, right * scale / uiScale
		top, bottom = top * scale / uiScale, bottom * scale / uiScale
		rowLeft = rowLeft and math.min(rowLeft, left) or left
		rowRight = rowRight and math.max(rowRight, right) or right
		rowTop = rowTop and math.max(rowTop, top) or top
		rowBottom = rowBottom and math.min(rowBottom, bottom) or bottom
	end
	local shift, rise = ns.PanelRowMove({ left = rowLeft, right = rowRight, top = rowTop, bottom = rowBottom,
		talk = talk }, screenWidth, screenHeight, keepClear, center, middle, middle and DroppedEdges(uiScale))
	if math.abs(shift) < 1 and math.abs(rise) < 1 then
		return
	end
	for _, frame in ipairs(row) do
		local _, _, _, x, y = frame:GetPoint(1)
		x, y = Number(x), Number(y)
		if x and y then
			local toFrame = uiScale / frame:GetEffectiveScale()
			frame:ClearAllPoints()
			frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x + shift * toFrame, y + rise * toFrame)
		end
	end
end

-- Every open window can be dragged, wherever it is (CanDrag).
local function HookOpen()
	for _, area in ipairs(AREAS) do
		local ok, frame = pcall(GetUIPanel, area)
		if ok and type(frame) == "table" and frame.GetPoint and ns.Flag(frame:IsShown()) and CanDrag(frame) then
			MakeDraggable(frame)
		end
	end
end

-- Windows that settle their size after the game has placed them (the
-- profession book) are placed again when they do: hooked once each.
local sized = {}
local Placed

-- A talk window dropped (Spot) on the NPC's half (keepClear, see CenterRow)
-- goes to the mirror of that spot on the other half.
local function Mirrored(frame, spot, keepClear)
	local width, scale = Number(frame:GetWidth()), Number(frame:GetEffectiveScale())
	local screenWidth, uiScale = Number(UIParent:GetWidth()), Number(UIParent:GetEffectiveScale())
	if spot[1] ~= "TOPLEFT" or spot[2] ~= "BOTTOMLEFT" or not width or not scale or scale <= 0
		or not screenWidth or not uiScale then
		return spot
	end
	screenWidth = screenWidth * uiScale / scale -- (in the window's own units)
	if (spot[3] + width / 2 > screenWidth / 2) ~= (keepClear == "right") then
		return spot
	end
	return { spot[1], spot[2], screenWidth - spot[3] - width, spot[4] }
end

-- Whether a talk window was open last time (a new conversation starts when
-- one opens with none: its click is read then).
local talking = false

-- Quest Vision's Opposite clicked, "Shop window goes where the talk was"
-- (ns.ShopSpot): the merchant window, opened from the talk, is centered where
-- the talk was; opened with no talk first (a right click straight to the
-- shop), it's left be. Decided as it opens (shop), kept while it's open.

local function PlaceShop(frame)
	if Held(frame) or not shop then
		return
	end
	local screenWidth, screenHeight = ScreenSize()
	local width, height = Number(frame:GetWidth()), Number(frame:GetHeight())
	if not screenWidth or not width or not height then
		return
	end
	local toUI = ToUI(frame)
	width, height = width * toUI, height * toUI
	local left, top = shop.x - width / 2, shop.y + height / 2
	-- (kept on the screen)
	left = math.max(EDGE, math.min(left, screenWidth - width - EDGE))
	top = math.min(screenHeight - EDGE, math.max(top, height + EDGE))
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / toUI, top / toUI)
end

local function Arrange()
	if not ns.db then
		return
	end
	HookOpen()
	local up = false -- (Audit 2026-11-25)
	for frame, handle in pairs(handles) do
		local shown = StripShown(CanDrag(frame))
		handle:SetShown(shown)
		up = up or shown
	end
	stripsUp = up
	if not OpenPanels() then
		return
	end
	local talkOpen = false
	for _, frame in ipairs(open) do
		talkOpen = talkOpen or TALK[frame:GetName() or ""] or false
	end
	local keepClear = talkOpen and ns.TalkWindowSide and ns.TalkWindowSide(not talking) or nil
	talking = talkOpen
	local shopFrame
	for _, frame in ipairs(open) do
		if SHOP[frame:GetName() or ""] then
			shopFrame = frame
		end
	end
	if not shopFrame then
		shop = nil
	elseif shop == nil then
		local x, y
		if ns.ShopSpot then
			x, y = ns.ShopSpot()
		end
		shop = x and y and { x = x, y = y } or false
	end
	for _, frame in ipairs(open) do
		if not sized[frame] then
			sized[frame] = true
			frame:HookScript("OnSizeChanged", function()
				Placed()
			end)
		end
		local spot = Spot(frame)
		if spot and keepClear and TALK[frame:GetName() or ""] then
			spot = Mirrored(frame, spot, keepClear)
		end
		if spot and not Held(frame) then
			frame:ClearAllPoints()
			frame:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
		end
	end
	if shop and shopFrame then
		for i = #row, 1, -1 do
			if row[i] == shopFrame then
				table.remove(row, i)
			end
		end
	end
	if ns.Setting("centerPanels") or keepClear then
		CenterRow(keepClear, ns.Setting("centerPanels"), ns.Setting("centerPanelsMiddle"))
	end
	-- (after the row: it's placed on its own)
	if shop and shopFrame then
		PlaceShop(shopFrame)
	end
	-- Where the game's talk window is (a shop window opening from it goes there).
	for _, frame in ipairs(open) do
		if TALK[frame:GetName() or ""] and ns.NoteTalkSpot and not Held(frame) then
			local left, right, top, bottom = Number(frame:GetLeft()), Number(frame:GetRight()),
				Number(frame:GetTop()), Number(frame:GetBottom())
			if left and right and top and bottom then
				local toUI = ToUI(frame)
				ns.NoteTalkSpot((left + right) / 2 * toUI, (top + bottom) / 2 * toUI)
			end
		end
	end
end

-- The combined backpack (one bag window for all the bags) isn't one of the
-- game's windows: the game stacks the bags up from the bottom right on its
-- own whenever one opens or closes. It's put back where it was dropped after
-- that; the other bags open next to it (the game anchors them to it). Not
-- separate bags: there are too many of them to move one at a time. Its
-- portrait, top left, opens the bag menu: the strip starts after it.
local BAG_LEFT = 48

-- The loot window isn't one of them either: the game puts it in its own spot
-- (or under the mouse, with that option on) each time it opens. It's put back
-- where it was dropped after that. Not with "Open loot window at mouse" on:
-- the game's option wins (a drop once, even by accident, kept it from ever
-- opening at the mouse again). It can still be dragged while it's open.
local function UnderMouse(frame)
	return frame == LootFrame and GetCVarBool and GetCVarBool("lootUnderMouse") and true or false
end

local function PlaceOther(frame, left)
	if not (ns.db and frame and frame.GetPoint) then
		return
	end
	if ns.Setting("dragPanels") then
		MakeDraggable(frame, left)
	end
	if handles[frame] then
		local shown = StripShown(ns.Setting("dragPanels"))
		handles[frame]:SetShown(shown)
		stripsUp = stripsUp or shown -- (Audit 2026-11-25)
	end
	local spot = Spot(frame)
	if spot and not Held(frame) and ns.Flag(frame:IsShown()) and not Locked(frame) and not UnderMouse(frame) then
		frame:ClearAllPoints()
		frame:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
	end
end

-- Loot rolls (need, greed, pass) stack up in GroupLootContainer, which the
-- game lays out with its other frames above the action bars whenever one of
-- them shows or hides. Dragging any roll moves the whole stack, and it's put
-- back where it was dropped each time the game lays it out again. Never
-- dropped, it sits up in the top-left area, a quarter across and an eighth
-- down (ROLLS_X, ROLLS_TOP: its top centre, shares of the screen's width and
-- height): clear of your character, the action bars and the party frames at
-- the left edge, with room right of it for Roll Vision's panels (Popup
-- location Right, the default for new installs). Was 0.26 / 0.32, a third
-- down, where Roll Vision's panels under it reached the middle-bottom
-- (2026-12-11, the user's pick). The dev test reads them (ns.ROLLS_SPOT).
-- Roll Vision on puts them there too, without Drag windows or Quality of
-- Life (PlaceRolls, ns.RollsTopLeft); a dropped spot still wins.
local ROLLS_X = 0.25
local ROLLS_TOP = 0.12
ns.ROLLS_SPOT = { x = ROLLS_X, top = ROLLS_TOP }
local placingRolls = false
-- (The game's own spot for its holder, as its last SetPoint left it, and
-- whether ours lifted it off that since: so bars fading out can put it back
-- there. Card Tools/audits/2026-12-10-bars-fade-replace.md.)
local rollsGameSpot, rollsLifted = {}, false

-- Forever stacks the roll frames above the action bars it counts, and it
-- counts only bars in their Edit Mode default spot: with them moved (any of
-- Cinematic's layouts, or the player's own), it counts none and the rolls come
-- up over the bars (runs q7da5, qd4b7, Tools/tests/roll-spot.md). Then, never
-- dropped anywhere, they go just above the bars: their bottom ROLLS_LIFT over
-- the highest of these, shown, in UIParent's units (the game's own margin).
-- Which bars count (shown, under the rolls, across from them) is the shared
-- rule, ns.BottomBarsTop (AddonSupport.lua; card
-- Tools/audits/2026-12-10-windows-clear-bars.md): one for every window.
local ROLLS_LIFT = ns.BARS_GAP or 15

-- The holder's bottom as the game placed it (UIParent's units), or nil.
local function RollsBottom(box)
	local bottom = Number(box:GetBottom())
	return bottom and bottom * ToUI(box)
end

local HookRolls -- (below)
local function PlaceRolls()
	local box = GroupLootContainer
	if placingRolls or not (ns.db and box and box.GetPoint) then
		return
	end
	-- (Made draggable the first time they're placed with dragging on. Not from
	-- Placed alone: it stops early with the window switches off.)
	if not hooked[box] and CanDrag(box) then
		HookRolls()
	end
	if Held(box) or Locked(box) then
		return
	end
	local spot = Spot(box)
	-- (Cinematic's own spot with Drag windows on, or with Roll Vision on
	-- (ns.RollsTopLeft, RollWindow.lua): then with Quality of Life left out or
	-- Drag windows off too, the user's pick 2026-12-11; this file loads either
	-- way. Run qdbc6: QoL left out, the rolls sat in the game's low-middle spot.)
	if not spot and CanDrag(box) then
		local width, height = Number(UIParent:GetWidth()), Number(UIParent:GetHeight())
		if width and height then
			spot = { "TOP", "TOPLEFT", width * ROLLS_X, -height * ROLLS_TOP }
		end
	end
	if not spot then
		-- (Drag windows off: the game's spot, unless it's over the bars.)
		local toUI = ToUI(box)
		local screenHeight = Number(UIParent:GetHeight())
		if not screenHeight then return end
		local left, right = Number(box.GetLeft and box:GetLeft()), Number(box.GetRight and box:GetRight())
		left, right = left and left * toUI, right and right * toUI
		-- (Roll Vision's panels under them or beside them, any Popup location
		-- that follows the game's frames: they clear the bars too, so the bars
		-- under them count as well. A player's shot: bars unmoved, the game's
		-- frames just above them, ours hanging over the bars. Cards
		-- Tools/audits/2026-12-10-rolls-lift-roll-vision.md and
		-- 2026-12-10-windows-clear-bars.md.)
		local panel, panelLeft, panelRight
		if ns.RollPanelBottom then panel, panelLeft, panelRight = ns.RollPanelBottom() end
		if panel and left and right and panelLeft and panelRight then
			left, right = math.min(left, panelLeft), math.max(right, panelRight)
		end
		-- (No bars under them, the bars at the top or up a side: the screen's
		-- bottom is the floor, no margin, so our panels don't hang off it.)
		local barsTop, bottom = ns.BottomBarsTop(left, right), RollsBottom(box)
		if not bottom then
			return
		end
		local lowest = panel and panel < bottom and panel or bottom
		if lowest >= (barsTop or 0) then
			return
		end
		local target = (barsTop and barsTop + ROLLS_LIFT or 0) + (bottom - lowest)
		-- (Never past the screen's top: then the game's frames alone clear the
		-- bars, else the game's spot.)
		local height = (Number(box:GetHeight()) or 0) * toUI
		if target + height > screenHeight then
			target = barsTop and barsTop + ROLLS_LIFT or 0
			if bottom >= (barsTop or 0) or target + height > screenHeight then
				return
			end
		end
		placingRolls = true
		box:ClearAllPoints()
		box:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, target / toUI)
		placingRolls = false
		rollsLifted = true
		return
	end
	placingRolls = true
	box:ClearAllPoints()
	box:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
	placingRolls = false
end

-- Roll Vision's panels grew or showed (RollWindow.lua's Layout): placed again.
ns.LiftRolls = PlaceRolls

-- Every time the game places the holder: PlaceRolls (with Drag windows off
-- too, for the lift above the bars). Hooked at load.
local pointHooked = false
local function HookRollsPoint()
	local box = GroupLootContainer
	if pointHooked or not (box and box.GetPoint) then
		return
	end
	pointHooked = true
	hooksecurefunc(box, "SetPoint", function()
		-- (The game's own call, not ours: its spot kept, no lift on it yet.)
		if not placingRolls then
			local spot = rollsGameSpot
			spot[1], spot[2], spot[3], spot[4], spot[5] = box:GetPoint(1)
			rollsLifted = false
		end
		PlaceRolls()
	end)
end

-- (The bottom bars faded in or out across the rule's line: the holder placed
-- again while it's up: back to the game's spot if ours lifted it, then lifted
-- clear of the bars seen now. A spot the player dropped: PlaceRolls keeps it.
-- Per fade, never per frame.)
if ns.OnBottomBarsSeen then
	ns.OnBottomBarsSeen(function()
		local box = GroupLootContainer
		if not (box and box.GetPoint and ns.Flag(box:IsShown())) or Held(box) or Locked(box) then
			return
		end
		local spot = rollsGameSpot
		if rollsLifted and spot[1] then
			placingRolls = true
			box:ClearAllPoints()
			box:SetPoint(spot[1], spot[2], spot[3], spot[4] or 0, spot[5] or 0)
			placingRolls = false
			rollsLifted = false
		end
		PlaceRolls()
	end)
end

HookRolls = function()
	local box = GroupLootContainer
	if not (box and box.GetPoint) or hooked[box] or Locked(box) then
		return
	end
	hooked[box] = true
	box:SetMovable(true)
	box:SetClampedToScreen(true)
	HookRollsPoint()
	for i = 1, 10 do
		local roll = _G["GroupLootFrame" .. i]
		if not roll then
			break
		end
		if not roll:IsMouseEnabled() then
			roll:EnableMouse(true)
		end
		roll:RegisterForDrag("LeftButton")
		roll:HookScript("OnDragStart", function() DragStart(box) end)
		roll:HookScript("OnDragStop", function() DragStop(box) end)
		roll:HookScript("OnMouseUp", function() DragStop(box) end)
	end
end

-- The loot roll window (RollWindow.lua) sits where these rolls do: dragging
-- it drags them (true as the drag starts, false as it stops), and it follows.
function ns.DragRolls(starting)
	local box = GroupLootContainer
	if not (box and box.GetPoint and ns.db and CanDrag(box)) then
		return
	end
	if starting then
		HookRolls()
		DragStart(box)
	else
		DragStop(box)
	end
end

local function PlaceBag()
	PlaceOther(ContainerFrameCombinedBags, BAG_LEFT)
	PlaceOther(LootFrame)
	PlaceRolls()
end

-- Again a frame later: some windows settle their width once shown.
local again = false
local function ArrangeAgain()
	again = false
	Arrange()
	PlaceBag()
end

function Placed()
	if not (ns.db and (ns.Setting("centerPanels") or ns.Setting("dragPanels") or stripsUp -- (Audit 2026-11-25)
		or ns.TalkWindowPlace and ns.TalkWindowPlace() or ns.ShopFollowsTalk and ns.ShopFollowsTalk())) then
		return
	end
	Arrange()
	PlaceBag()
	if not again then
		again = true
		C_Timer.After(0, ArrangeAgain)
	end
end

-- For /cine debug panels: each open window, how it's anchored, and whether
-- it can be dragged; then what's under the mouse.
function ns.PrintPanelsDebug()
	local db = ns.db or {}
	ns.Print(("windows: centering %s (dead center %s), dragging %s, screen %s x %s"):format(
		db.centerPanels and "on" or "off", db.centerPanelsMiddle and "on" or "off", db.dragPanels and "on" or "off", tostring(Number(UIParent:GetWidth())), tostring(Number(UIParent:GetHeight()))))
	ns.Print(("talk windows (Quest Vision, custom frames %s): placed %s, keep clear %s, talking %s"):format(
		db.questTalk and "on" or "off", tostring(ns.TalkWindowPlace and ns.TalkWindowPlace()),
		tostring(ns.TalkWindowSide and ns.TalkWindowSide()), tostring(talking)))
	if not GetUIPanel then
		ns.Print("no GetUIPanel on this client")
		return
	end
	local any = false
	for _, area in ipairs(AREAS) do
		local ok, frame = pcall(GetUIPanel, area)
		if ok and type(frame) == "table" and frame.GetPoint then
			any = true
			local point, relativeTo, relativePoint, x, y = frame:GetPoint(1)
			local relativeName = relativeTo and (relativeTo == UIParent and "UIParent"
				or relativeTo.GetName and relativeTo:GetName()) or tostring(relativeTo)
			ns.Print(("%s: %s, shown %s, protected %s, mouse %s, movable %s, hooked %s, strip %s, saved spot %s"):format(
				area, tostring(frame:GetName()), tostring(ns.Flag(frame:IsShown())), tostring(frame:IsProtected()),
				tostring(frame:IsMouseEnabled()), tostring(frame:IsMovable()), tostring(hooked[frame] or false),
				tostring(handles[frame] and ns.Flag(handles[frame]:IsShown()) or false), tostring(Spot(frame) ~= nil)))
			ns.Print(("   %d point(s): %s %s %s %s %s; size %s x %s, scale %s"):format(ns.NumPoints(frame), tostring(point),
				tostring(relativeName), tostring(relativePoint), tostring(Number(x)), tostring(Number(y)),
				tostring(Number(frame:GetWidth())), tostring(Number(frame:GetHeight())), tostring(Number(frame:GetScale()))))
		end
	end
	if not any then
		ns.Print("no game windows open")
	end
	if logging then
		ns.Print(#dragLog > 0 and "drags since last time:" or "no drags logged since last time")
		for _, line in ipairs(dragLog) do ns.Print("   " .. line) end
	else
		ns.Print("drags of the open windows are logged from now on: drag, then run this again")
	end
	wipe(dragLog)
	logging = true
	for _, area in ipairs(AREAS) do
		local ok, frame = pcall(GetUIPanel, area)
		if ok and type(frame) == "table" and frame.GetPoint then
			LogHook(frame)
		end
	end
	local bag = ContainerFrameCombinedBags
	if bag and bag.GetPoint then
		local point, relativeTo, relativePoint, x, y = bag:GetPoint(1)
		local relativeName = relativeTo and (relativeTo == UIParent and "UIParent"
			or relativeTo.GetName and relativeTo:GetName()) or tostring(relativeTo)
		ns.Print(("combined backpack: shown %s, hooked %s, saved spot %s, %s %s %s %s %s"):format(
			tostring(ns.Flag(bag:IsShown())), tostring(hooked[bag] or false), tostring(Spot(bag) ~= nil),
			tostring(point), tostring(relativeName), tostring(relativePoint), tostring(Number(x)), tostring(Number(y))))
	end
	if LootFrame and LootFrame.GetPoint then
		local point, relativeTo, relativePoint, x, y = LootFrame:GetPoint(1)
		local relativeName = relativeTo and (relativeTo == UIParent and "UIParent"
			or relativeTo.GetName and relativeTo:GetName()) or tostring(relativeTo)
		ns.Print(("loot window: shown %s, protected %s, hooked %s, saved spot %s, %s %s %s %s %s"):format(
			tostring(ns.Flag(LootFrame:IsShown())), tostring(LootFrame:IsProtected()), tostring(hooked[LootFrame] or false),
			tostring(Spot(LootFrame) ~= nil), tostring(point), tostring(relativeName), tostring(relativePoint),
			tostring(Number(x)), tostring(Number(y))))
	end
	if GroupLootContainer and GroupLootContainer.GetPoint then
		local box = GroupLootContainer
		local point, relativeTo, relativePoint, x, y = box:GetPoint(1)
		local relativeName = relativeTo and (relativeTo == UIParent and "UIParent"
			or relativeTo.GetName and relativeTo:GetName()) or tostring(relativeTo)
		ns.Print(("loot rolls: shown %s, protected %s, hooked %s, saved spot %s, %d point(s): %s %s %s %s %s"):format(
			tostring(ns.Flag(box:IsShown())), tostring(box:IsProtected()), tostring(hooked[box] or false),
			tostring(Spot(box) ~= nil), ns.NumPoints(box), tostring(point), tostring(relativeName), tostring(relativePoint),
			tostring(Number(x)), tostring(Number(y))))
	end
	local focus = ns.MouseFocus()
	local names = {}
	while focus and #names < 6 do
		if not ns.Reachable(focus) then names[#names + 1] = ns.FrameName(focus) break end
		names[#names + 1] = (focus.GetName and focus:GetName()) or (handles[focus:GetParent()] == focus and -- dont-ok: region-refuses-tainted-code (asked just above)
			"(our drag strip)") or "(unnamed " .. (focus.GetObjectType and focus:GetObjectType() or "?") .. ")"
		focus = focus.GetParent and focus:GetParent() -- dont-ok: region-refuses-tainted-code (asked above)
	end
	ns.Print("under the mouse: " .. (#names > 0 and table.concat(names, " < ") or "nothing"))
end

-- A window of ours that stands in for one of the game's shares its spot (the
-- talent calculator and the talents window: dragging either moves both).
-- { point, relativePoint, x, y }, in that window's own units, or nil.
function ns.PanelSpot(name)
	if not (name == ROLLS and RollsDrag() or ns.Setting("dragPanels")) then
		return nil
	end
	return NamedSpot(name)
end

-- ...and dropped, it saves that spot; the game's window, if open, goes there.
-- width and height: the window's size in the same units (else the game
-- window's).
function ns.SavePanelSpot(name, spot, width, height)
	if not (ns.db and (name == ROLLS and RollsDrag() or ns.Setting("dragPanels"))) then
		return
	end
	local frame = _G[name]
	if type(frame) ~= "table" or not frame.GetWidth then
		frame = nil
	end
	width = width or frame and frame:GetWidth()
	height = height or frame and frame:GetHeight()
	local shares = spot[1] == "TOPLEFT" and spot[2] == "BOTTOMLEFT" and ns.SpotShares(frame, spot[3], spot[4], width, height)
	SaveSpot(name, shares or spot)
	Placed()
	if name == ROLLS then
		PlaceRolls() -- (Placed stops early with the window switches off)
	end
end

-- Put windows back: every window opens in its usual place again (the open
-- ones go back as the next window opens or closes), Quest Vision's dialogue
-- list and bubble too.
function ns.ForgetPanelSpots()
	if ns.db then
		ns.db.panelSpots = nil
		ns.db.rollSpot = nil -- (the roll window's, dragged apart from the game's roll frames)
		ns.db.questTalkSpot = nil -- (QuestTalk.lua's list of replies)
		ns.db.questTalkBubbleSpot = nil -- (and its bubble, while not over an NPC)
	end
	wipe(dropped)
end

-- The Quality of life page's switch (or Drag windows): the strips taken down at once
-- with dragging off, put up again with it on. (Audit 2026-11-25.)
function ns.RefreshPanelStrips()
	if not ns.db then return end
	local up = false
	for frame, handle in pairs(handles) do
		local shown = StripShown(CanDrag(frame))
		handle:SetShown(shown)
		up = up or shown
	end
	stripsUp = up
end

if GetUIPanel then
	for _, name in ipairs({ "ShowUIPanel", "HideUIPanel", "UpdateUIPanelPositions" }) do
		if _G[name] then
			hooksecurefunc(name, Placed)
		end
	end
	if UpdateContainerFrameAnchors then
		hooksecurefunc("UpdateContainerFrameAnchors", Placed)
	end
	if ContainerFrameCombinedBags then
		ns.TimedHookScript("QoL/CenterPanels.lua", ContainerFrameCombinedBags, "OnShow", Placed)
	end
	if LootFrame then
		ns.TimedHookScript("QoL/CenterPanels.lua", LootFrame, "OnShow", Placed)
		-- (the game places it after showing it)
		if LootFrame.Open then
			hooksecurefunc(LootFrame, "Open", Placed)
		end
		if LootFrame_Show then
			hooksecurefunc("LootFrame_Show", Placed)
		end
	end
	if GroupLootContainer then
		ns.TimedHookScript("QoL/CenterPanels.lua", GroupLootContainer, "OnShow", Placed)
		HookRollsPoint()
	end
	local events = CreateFrame("Frame")
	events:RegisterEvent("PLAYER_REGEN_ENABLED")
	events:SetScript("OnEvent", function()
		if waitingForCombat then
			waitingForCombat = false
			Placed()
		end
	end)
end
