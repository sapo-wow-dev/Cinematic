-- Hover a row of a frames table in the settings (Unit Frames, Standard Frames,
-- the Gamepad and Chat tables: UI/GridRows.lua's ns.GridTable) and its
-- frames come up on the screen with a gold outline, for as long as the mouse
-- is on the row. A frame with nothing to show (no target, no pet, no focus)
-- gets the outline where it will be, with a short word saying why.
--   * Nothing is saved: no setting, no profile. The row's frames are only
--     kept up by the frames pass (Frames.lua: ns.peekFrames, one more entry
--     in its "tracking" chain), then let go.
--   * Cost: one 0.1 s poll, only while a registered row is on screen (the
--     page is open): an IsMouseOver per row (no garbage). On a change: one
--     table wipe and fill, one frames pass woken, up to 4 outlines moved.
--     Nothing runs with the settings closed.
--   * The outlines are ours and not protected, anchored TO the game's frame
--     (the way that is allowed in a fight; the game's frame hangs on none of ours).
-- Offline: Tools/offline/rowpeek.lua. In game: /cine debug rowpeek.
local _, ns = ...
local L = ns.L

local POLL = 0.1
local MAX_OUTLINES = 4
local GOLD = { 1, 0.82, 0 }
-- The other looks (refs rows, the scan and conflicts pages): a frame found but not
-- turned on yet, and one that sits on a faded frame.
local BLUE = { 0.56, 0.82, 1 }
local DIM = { 0.8, 0.7, 0.3 }
local MAX_REFS = 6
local EDGE, PAD = 2, 3

local rows = {}          -- registered rows, each { row, frames, left }
local shown = {}         -- the registered rows on screen now (OnShow / OnHide)
local nShown = 0
local current            -- the registered row the mouse is on
local outlines = {}      -- pool of outline frames
local poll = CreateFrame("Frame")
ns.peekFrames = nil      -- { [frame name] = true } while a row is hovered, else nil
local peekSet = {}       -- the table behind it, kept and reused

-- A frame's place: left, bottom, width, height as whole pixels, or nil (no anchors
-- yet, a value the game keeps secret, or a frame that refuses to be measured: what
-- hangs on a nameplate errors when asked, "Can't measure restricted regions").
local function Place(frame)
	local ok, left, bottom, width, height = pcall(frame.GetRect, frame)
	if not ok or type(left) ~= "number" or type(bottom) ~= "number" or type(width) ~= "number" or type(height) ~= "number"
		or (issecretvalue and (issecretvalue(left) or issecretvalue(bottom) or issecretvalue(width) or issecretvalue(height))) then
		return nil
	end
	return math.floor(left + 0.5), math.floor(bottom + 0.5), math.floor(width + 0.5), math.floor(height + 0.5)
end
-- A hidden frame the game hasn't placed yet sits at its default anchor, one point
-- on the screen (UIParent) at 0, 0: the corner or the middle, not where it will
-- show (the hidden cast bars, run q1010, 2026-12-17: TOPLEFT 0 0 and CENTER 0 0;
-- the pet's anchored to the player's). A frame hung on another hidden frame is
-- as unplaced as that one. A value it won't tell: not trusted either.
local function Unplaced(frame, depth)
	local ok, point, relative, _, x, y = pcall(frame.GetPoint, frame, 1)
	if not ok or not point then return true end
	if type(x) ~= "number" or type(y) ~= "number" or (issecretvalue and (issecretvalue(x) or issecretvalue(y))) then
		return true
	end
	if relative == nil or relative == UIParent then return x == 0 and y == 0 end
	if relative.IsShown and not ns.Flag(relative:IsShown()) and depth < 3 then
		return Unplaced(relative, depth + 1)
	end
	return false
end
ns.PeekUnplaced = function(frame) return Unplaced(frame, 0) end -- (the test)
-- Whether a hidden frame's ghost would be where it will show.
local function HasPlace(frame) return Place(frame) ~= nil and not Unplaced(frame, 0) end
-- Whether an outline is on this frame's place already (and so is it for this one).
ns.PeekHasPlace = function(frame) return HasPlace(frame) end
local function Placed(frame)
	local left, bottom, width, height = Place(frame)
	if not left then return false end
	for _, out in ipairs(outlines) do
		if out:IsShown() and out.left == left and out.bottom == bottom and out.width == width and out.height == height then
			return true
		end
	end
	return false
end

local function MakeOutline(index)
	local out = CreateFrame("Frame", nil, UIParent)
	out:SetFrameStrata("HIGH")
	out:Hide()
	out.edges = {}
	for i = 1, 4 do
		local edge = out:CreateTexture(nil, "OVERLAY")
		edge:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
		out.edges[i] = edge
	end
	-- (a border of four lines: top, bottom, left, right)
	out.edges[1]:SetPoint("TOPLEFT"); out.edges[1]:SetPoint("TOPRIGHT"); out.edges[1]:SetHeight(EDGE)
	out.edges[2]:SetPoint("BOTTOMLEFT"); out.edges[2]:SetPoint("BOTTOMRIGHT"); out.edges[2]:SetHeight(EDGE)
	out.edges[3]:SetPoint("TOPLEFT"); out.edges[3]:SetPoint("BOTTOMLEFT"); out.edges[3]:SetWidth(EDGE)
	out.edges[4]:SetPoint("TOPRIGHT"); out.edges[4]:SetPoint("BOTTOMRIGHT"); out.edges[4]:SetWidth(EDGE)
	out.label = out:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	out.label:SetPoint("TOPLEFT", out, "BOTTOMLEFT", 0, -3)
	out.label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	-- (the breathing: an animation, no Lua each frame)
	local pulse = out:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local fade = pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.45)
	fade:SetDuration(0.7)
	fade:SetSmoothing("IN_OUT")
	out.pulse = pulse
	outlines[index] = out
	return out
end

local function HideOutlines()
	for _, out in ipairs(outlines) do
		if out:IsShown() then
			out.pulse:Stop()
			out:Hide()
			out:ClearAllPoints()
		end
	end
end

-- The outline on one frame: ghost (dimmer, with a word) when the game has it
-- hidden, as a frame with no unit is. A frame whose place isn't known yet
-- (no anchors) gets none.
local function Colour(out, c)
	for i = 1, 4 do out.edges[i]:SetColorTexture(c[1], c[2], c[3], 1) end
	out.label:SetTextColor(c[1], c[2], c[3])
end

local function Outline(index, frame, look, word)
	local out = outlines[index] or MakeOutline(index)
	Colour(out, look == "off" and BLUE or look == "dep" and DIM or GOLD)
	out:ClearAllPoints()
	-- (A frame that refuses an anchor to it: "Anchoring disallowed as dependent object would
	-- inherit forbidden aspects", run q11ef 2026-12-18, a game frame under the Scan frames
	-- page: no outline on it, and not an error.)
	if not ns.Reachable(frame) or not pcall(function()
		out:SetPoint("TOPLEFT", frame, "TOPLEFT", -PAD, PAD)
		out:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", PAD, -PAD)
	end) then
		out:ClearAllPoints()
		out:Hide()
		return
	end
	local ghost = not ns.Flag(frame:IsShown())
	out.left, out.bottom, out.width, out.height = Place(frame) -- (for the next frame of the row: Placed)
	out.label:SetText(word or (ghost and L["Nothing to show now"] or ""))
	out:SetAlpha(look == "dep" and 0.55 or ghost and 0.6 or 1)
	out:Show()
	if not out.pulse:IsPlaying() then out.pulse:Play() end
end

local function Set(entry)
	if entry == current then return end
	-- (a row may paint itself while the mouse is on it: entry.hover(true / false))
	if current and current.hover then current.hover(false) end
	current = entry
	if entry and entry.hover then entry.hover(true) end
	wipe(peekSet)
	HideOutlines()
	if not entry then
		ns.peekFrames = nil
	elseif entry.refs then
		-- (A row of the scan or conflicts page: frames by reference, each with its
		-- look. Only a frame we manage is kept up (item.keep); another addon's is
		-- outlined and never shown by us. At most MAX_REFS outlines.)
		local n = 0
		for _, item in ipairs(entry.refs()) do
			local frame = item.frame
			if type(frame) == "table" and frame.IsShown and n < MAX_REFS
				and (ns.Flag(frame:IsShown()) or HasPlace(frame)) then
				n = n + 1
				Outline(n, frame, item.look, item.word)
				local name = item.keep and frame.GetName and frame:GetName()
				if name then peekSet[name] = true end
			end
		end
		ns.peekFrames = next(peekSet) and peekSet or nil
	else
		-- (A row can list one thing's variants, the Cast bar's five: an outline
		-- for each place the row's frames are showing in, one only; none showing,
		-- one ghost, on the first with a place. Not a box on each variant.)
		local n, ghost = 0, nil
		for _, name in ipairs(entry.frames) do
			peekSet[name] = true
			local frame = _G[name]
			if frame and frame.IsShown and n < MAX_OUTLINES then
				if ns.Flag(frame:IsShown()) then
					if not Placed(frame) then
						n = n + 1
						Outline(n, frame)
					end
				elseif not ghost and HasPlace(frame) then
					ghost = frame
				end
			end
		end
		if n == 0 and ghost then Outline(1, ghost) end
		ns.peekFrames = peekSet
	end
	-- (The frames pass at once, as a key's, Frames.lua RefreshFrameForce, and
	-- over every frame: a hover is in nothing it rechecks by, so without this
	-- the outline came and the frame stayed faded till the next whole walk.)
	ns.peekStamp = (ns.peekStamp or 0) + 1
	ns.framesWake = "row peek"
	if ns.WakeTick then ns.WakeTick("row peek") end
end
ns.PeekSet = Set -- (the test)

local function Poll()
	local found
	for row in pairs(shown) do
		local entry = rows[row]
		if entry and (entry.refs or entry.frames) and row:IsMouseOver(0, 0, -entry.left, 0) then
			found = entry
			break
		end
	end
	Set(found)
end

ns.PeekPoll = Poll -- (the test: one poll, without waiting for the clock)
-- (the test: an outline's frame and its word, or nil)
function ns.PeekOutline(index)
	local out = outlines[index]
	return out, out and out.label:GetText()
end

local function Run(on)
	if on then
		if not poll:GetScript("OnUpdate") then
			local since = 0
			ns.SetOnUpdate(poll, function(_, elapsed)
				since = since + elapsed
				if since < POLL then return end
				since = 0
				Poll()
			end)
		end
	else
		ns.SetOnUpdate(poll, nil)
		Set(nil)
	end
end

-- A row of a frames table: its entry (the COMBAT_SHOW item: item.frames,
-- the game's frame names) and how far its name reaches left of it.
local function Attach(row)
	local function On()
		if not shown[row] then
			shown[row] = true
			nShown = nShown + 1
			if nShown == 1 then Run(true) end
		end
	end
	local function Off()
		if shown[row] then
			shown[row] = nil
			nShown = nShown - 1
			if nShown == 0 then Run(false) end
		end
	end
	row:HookScript("OnShow", On)
	row:HookScript("OnHide", Off)
	if row:IsVisible() then On() end
end

function ns.PeekRegister(row, item, labelWidth)
	if not item.frames or #item.frames == 0 or rows[row] then return end
	rows[row] = { frames = item.frames, left = labelWidth or 0, key = item.key }
	Attach(row)
end

-- A row whose frames are found when the mouse comes (the scan and conflicts
-- pages): refs() gives { {frame =, look = "on" | "off" | "ghost" | "dep", word =, keep =}, ... }.
-- A pooled row bound again just gets its new refs (and is looked at again if the
-- mouse is on it).
function ns.PeekRegisterRefs(row, refs, key, onHover)
	local entry = rows[row]
	if entry then
		entry.refs, entry.key, entry.hover = refs, key, onHover
		if current == entry then current = nil Set(entry) end
		return
	end
	rows[row] = { refs = refs, left = 0, key = key, hover = onHover }
	Attach(row)
end
function ns.PeekEntryOf(row) return rows[row] end -- (the test)
function ns.PeekForget(row)
	local entry = rows[row]
	if entry and current == entry then Set(nil) end
	if entry then entry.refs, entry.frames = nil, nil end
end

-- (the offline check and the in-game test: what is going on)
function ns.PeekState()
	return current and current.key, nShown
end
