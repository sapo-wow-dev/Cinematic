-- Plate Layout: where each part of a nameplate sits (Nameplate Style's Layout
-- tab, PlateLayoutPage.lua). Every part can be nudged, sized, hung on another
-- part, and the whole plate shifted so it stays balanced on its unit.
--
-- How: a plate's places can't be read (rules all.plate.position-unreadable,
-- forever.plate.getpoint-restricted), but they can be set (forever.plate.narrow-
-- width). So each part's game anchors are mirrored: hooks on its SetPoint and
-- ClearAllPoints record what the game (or Cinematic's cast style) sets, and
-- the parts the game anchored before we were watching are seeded from our
-- copy of the game's plate (PlateCopy.lua), laid out the same way and readable
-- (rule forever.plate.template-copy-laid-out). The layout then replays those
-- anchors with your offsets after every game layout pass (UpdateAnchors,
-- UpdateControlAnchors, the cast bar's ApplyStyleAndAnchoring) and on any
-- stray re-anchor (a dirty list flushed on the next frame). A part put back
-- to the game's gets the game's own anchors replayed as they were.
-- The game's chain is kept: a part hangs on what the game hangs it on (debuffs
-- on the name, the elite mark on the marker, crowd control on the level box),
-- so moving one moves what hangs on it, unless it's hung elsewhere (to).
-- Read in Forever's Blizzard_NamePlates (2026-11-25): Tools/plate-layout-plan.md.
-- Forever only for now (one-client-fix): retail keeps the game's layout.
-- Costs nothing until a layout changes something: no hooks before that.

local _, ns = ...
local _, hooksecurefunc = ns.TimedFile("Plates/PlateLayout.lua")
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)

-- The parts: key, the field on the plate's unit frame, its name, a tooltip;
-- scale: can be sized; hang: can be hung on another part; frame: a frame
-- (shows and hides with OnShow/OnHide), not a texture or text.
local PARTS = {
	{ key = "health", path = "HealthBarsContainer", label = "Health bar", frame = true,
		tip = "The bar and what hangs on it: the name, level box, marker and debuffs move with it." },
	{ key = "name", path = "name", label = "Name", tip = "The unit's name. Debuffs hang on it." },
	{ key = "level", path = "PlayerLevelDiffFrame", label = "Level box", scale = true, hang = true, frame = true,
		tip = "The level box at the bar's end. Crowd control hangs on it." },
	{ key = "marker", path = "RaidTargetFrame", label = "Raid marker", scale = true, hang = true, frame = true,
		tip = "A raid marker left of the bar. The elite mark hangs on it." },
	{ key = "elite", path = "ClassificationFrame", label = "Elite mark", scale = true, hang = true, frame = true,
		tip = "The elite, rare or boss mark." },
	{ key = "debuffs", path = "AurasFrame.DebuffListFrame", label = "Debuffs", scale = true, hang = true, frame = true,
		tip = "Your debuffs over the name." },
	{ key = "buffs", path = "AurasFrame.BuffListFrame", label = "Buffs", scale = true, hang = true, frame = true,
		tip = "The unit's buffs, left of the elite mark." },
	{ key = "crowd", path = "AurasFrame.CrowdControlListFrame", label = "Crowd control", scale = true, hang = true,
		frame = true, tip = "Roots, stuns and the like, right of the level box." },
	{ key = "cast", path = "CastBarsContainer.castBar", label = "Cast bar", frame = true,
		tip = "The cast bar under the health bar." },
	{ key = "castIcon", path = "CastBarsContainer.castBar.Icon", label = "Spell icon", scale = true, hang = true,
		tip = "The cast's spell icon. In most plate styles the cast bar and spell name hang on it." },
	{ key = "castText", path = "CastBarsContainer.castBar.Text", label = "Spell name", hang = true,
		tip = "The name of the spell being cast." },
	{ key = "castShield", path = "CastBarsContainer.castBar.BorderShield", label = "Can't interrupt", scale = true,
		hang = true, tip = "The shield shown for a cast you can't interrupt." },
	{ key = "softTarget", path = "SoftTargetFrame", label = "Soft target icon", scale = true, hang = true, frame = true,
		tip = "The interact or quest icon over your soft target." },
	-- (Cinematic's own, not the game's (PlateParts.lua's class icon, its field on the unit
	-- frame): own, placed straight (OwnSpot below), no anchors mirrored. The role icon goes
	-- with it: beside it, or in its place when it's not up. noTarget: nothing hangs on it,
	-- as only players have one.)
	{ key = "classIcon", path = "cinematicClassIcon", label = "Class icon", scale = true, hang = true, frame = true,
		own = true, noTarget = true,
		tip = "Cinematic's class icon on players' plates (the Icons page), and the role icon beside it." },
}
ns.PLATE_LAYOUT_PARTS = PARTS
local PART_BY_KEY = {}
for _, part in ipairs(PARTS) do PART_BY_KEY[part.key] = part end
-- (The center shift moves the root of the plate's chain: everything hangs on
-- the cast bars' container but the soft target icon, which hangs on the plate.)
local ROOTS = { "CastBarsContainer", "SoftTargetFrame" }

-- Sides for a part hung on another: its point, the other's, and which way
-- Gap pushes it.
local SIDES = {
	right = { "LEFT", "RIGHT", 1, 0, "Right of" }, left = { "RIGHT", "LEFT", -1, 0, "Left of" },
	above = { "BOTTOM", "TOP", 0, 1, "Above" }, below = { "TOP", "BOTTOM", 0, -1, "Below" },
	inleft = { "LEFT", "LEFT", 1, 0, "Inside left" }, inright = { "RIGHT", "RIGHT", -1, 0, "Inside right" },
	center = { "CENTER", "CENTER", 0, 0, "On its center" },
	-- (Above, its left ends lined up: Nameplate Quick's Name in bar hangs the debuffs so, as the game
	-- lines them up. Not in the page's list of sides below.)
	aboveleft = { "BOTTOMLEFT", "TOPLEFT", 0, 1, "Above, left ends lined up" },
	aboveright = { "BOTTOMRIGHT", "TOPRIGHT", 0, 1, "Above, right ends lined up" },
}
ns.PLATE_LAYOUT_SIDES = { "right", "left", "above", "below", "inleft", "inright", "center" }
ns.PLATE_LAYOUT_SIDE_INFO = SIDES

-- The kinds with a layout of their own (Layout for), and which of the
-- Nameplates page's kinds (ns.PlateKindOf) go with each.
ns.PLATE_LAYOUT_KINDS = { "hostile", "neutral", "friendly", "player" }
local KIND_OF = {
	Enemies = "player", Friends = "player", FriendlyNPCs = "friendly", FriendlyMinions = "friendly",
	NeutralNPCs = "neutral", NeutralMinor = "neutral",
}
function ns.PlateLayoutKindOf(unit)
	local kind = unit and ns.PlateKindOf and ns.PlateKindOf(unit)
	return KIND_OF[kind] or "hostile"
end

-- The saved layouts: CinematicDB.plateLayoutData = { all = layout, hostile =
-- layout (own = true: used), ... }; a layout = { center = "bar" | "balanced" |
-- "custom", cx, cy (custom's shift), parts = { [key] = { x, y, scale, to,
-- side, gap, count = "shown" | "never" (nil: always) } } }.
function ns.PlateLayoutData(create)
	local db = ns.db
	if not db then return nil end
	if create and type(db.plateLayoutData) ~= "table" then db.plateLayoutData = {} end
	return type(db.plateLayoutData) == "table" and db.plateLayoutData or nil
end
-- One layout (key "all" or a kind), made if asked.
function ns.PlateLayoutGet(key, create)
	local data = ns.PlateLayoutData(create)
	if not data then return nil end
	local layout = data[key]
	if type(layout) ~= "table" then
		if not create then return nil end
		layout = { parts = {} }
		data[key] = layout
	end
	if type(layout.parts) ~= "table" then layout.parts = {} end
	return layout
end
-- The part's settings in a layout, made if asked.
function ns.PlateLayoutPart(layout, key, create)
	if not layout then return nil end
	if type(layout.parts) ~= "table" then
		if not create then return nil end
		layout.parts = {}
	end
	local part = layout.parts[key]
	if type(part) ~= "table" and create then
		part = {}
		layout.parts[key] = part
	end
	return type(part) == "table" and part or nil
end

local function Num(value, default)
	return type(value) == "number" and value == value and value or default
end
-- How far a part (or the whole plate) moves, every way (the boxes, dragging,
-- the arrow keys, a saved or shared layout): the user, 2026-11-25. Audit 2026-11-25.
ns.PLATE_LAYOUT_RANGE = { x = 250, y = 150 }
local function Clamp(value, range) return math.max(-range, math.min(range, value)) end
ns.PlateLayoutClamp = Clamp

-- Snapping a dragged part (the Layout tab; the user's mockup, audit 2026-11-25):
-- move, how far it's dragged (screen units); left / right, the part's edges
-- before it; barLeft / barRight, the bar's. Its left, middle or right meeting
-- the bar's left, middle or right within reach: moved there exactly. Gives
-- the move, and the x it lined up on (nil: none).
function ns.PlateLayoutSnap(move, left, right, barLeft, barRight, reach)
	reach = reach or 4
	local barMid = (barLeft + barRight) / 2
	local best, line
	for _, edge in ipairs({ left, (left + right) / 2, right }) do
		for _, target in ipairs({ barLeft, barMid, barRight }) do
			local need = target - (edge + move)
			if math.abs(need) <= reach and (not best or math.abs(need) < math.abs(best)) then
				best, line = need, target
			end
		end
	end
	if best then return move + best, line end
	return move, nil
end
-- Whether a part's settings move it at all.
local function PartMoves(p)
	return p and (Num(p.x, 0) ~= 0 or Num(p.y, 0) ~= 0 or Num(p.scale, 1) ~= 1 or (p.to and SIDES[p.side or "right"]))
		and true or false
end
ns.PlateLayoutPartMoves = PartMoves
-- The name's alignment (its part's align: Nameplate Quick's Name alignment), nil the game's.
local NAME_ALIGN = { left = "LEFT", center = "CENTER", right = "RIGHT" }
-- The debuffs' row lined up with the bar's left end (the game's), its middle or its right end (their
-- part's align: Nameplate Quick's Debuffs list): the side they hang by, over what they hang on.
local DEBUFF_SIDES = { left = "aboveleft", center = "above", right = "aboveright" }
local function DebuffAlign(key, p)
	return key == "debuffs" and type(p) == "table" and p.align ~= nil and p.align ~= "left" and DEBUFF_SIDES[p.align] or nil
end
-- Whether a layout changes anything.
local function LayoutMoves(layout)
	if type(layout) ~= "table" then return false end
	if layout.center == "balanced" then return true end
	if layout.center == "custom" and (Num(layout.cx, 0) ~= 0 or Num(layout.cy, 0) ~= 0) then return true end
	for key, p in pairs(type(layout.parts) == "table" and layout.parts or {}) do
		if PartMoves(p) then return true end
		if key == "name" and type(p) == "table" and NAME_ALIGN[p.align] then return true end
		if DebuffAlign(key, p) then return true end
		if key == "name" and type(p) == "table" and p.inbar then return true end
		if key == "name" and type(p) == "table" and tonumber(p.width) and p.width < 1 then return true end
		-- (Crowd control in the middle of the debuffs: its icons re-placed, AuraLook below.)
		if key == "crowd" and type(p) == "table" and p.center == true then return true end
	end
	return false
end
ns.PlateLayoutMoves = LayoutMoves

-- The layout a kind's plates take: its own when it has one, else All plates'.
function ns.PlateLayoutFor(kind)
	local data = ns.PlateLayoutData()
	if not data then return nil end
	local own = kind and data[kind]
	if type(own) == "table" and own.own then return own end
	return type(data.all) == "table" and data.all or nil
end

-- On: the page's switch (and every switch over it), Forever, and a layout
-- that changes something (asked again on ns.PlateLayoutChanged).
local active
-- (Whether any layout in use centers crowd control, worked out with active: the aura hook's early way out
-- asked each plate's kind, five game reads, on every aura refresh, ~1.5 a frame turning in a crowd.)
local anyCrowdCenter = false
local function CrowdCenterIn(layout)
	local p = type(layout) == "table" and type(layout.parts) == "table" and layout.parts.crowd
	return type(p) == "table" and p.center == true
end
local function SwitchOn()
	return not ns.isRetail and ns.StyleOnKept("plateLayout") and true or false
end
local function Active()
	if active ~= nil then return active end
	active, anyCrowdCenter = false, false
	if not SwitchOn() then return false end
	local data = ns.PlateLayoutData()
	if not data then return false end
	if LayoutMoves(data.all) then active = true end
	for _, kind in ipairs(ns.PLATE_LAYOUT_KINDS) do
		local own = data[kind]
		if type(own) == "table" and own.own and LayoutMoves(own) then active = true end
	end
	anyCrowdCenter = CrowdCenterIn(data.all)
	for _, kind in ipairs(ns.PLATE_LAYOUT_KINDS) do
		local own = data[kind]
		if type(own) == "table" and own.own and CrowdCenterIn(own) then anyCrowdCenter = true end
	end
	return active
end
ns.PlateLayoutActive = Active

-- (Each path's steps split once: a gmatch iterator per call made ~70 B, ~14 calls a plate laid out, and
-- turning in Stormwind lays out ~16 plates a second. 2026-12-03, the turning bench.)
local pathSteps = {}
local function Field(root, path)
	local steps = pathSteps[path]
	if not steps then
		steps = {}
		for name in path:gmatch("[^.]+") do steps[#steps + 1] = name end
		pathSteps[path] = steps
	end
	local value = root
	for i = 1, #steps do
		if type(value) ~= "table" then return nil end
		value = value[steps[i]]
	end
	return value
end

-- ---------------------------------------------------------------------------
-- The game's anchors, mirrored. track[frame] = { anchors = { { point, rel,
-- relPoint, x, y } ... }, scale (the game's), applied (what we put on, as a
-- key), plate }.
local track = setmetatable({}, { __mode = "k" })
local busy = false -- (our own SetPoint calls: not the game's)
local dirty, driver = {}, CreateFrame("Frame")
-- (FlushDirty's other list, swapped with dirty each flush: a new table a flush was garbage.)
local dirtySpare = {}
-- [plate] = GetTime() of its last apply: the plate added event skips a plate the game's own layout pass
-- (the UpdateAnchors hook) already did this frame. 2026-12-03, the turning bench: each plate coming into view
-- was laid out three times (that hook, the added event, and the flush the hook's SetPoints marked).
local appliedAt = setmetatable({}, { __mode = "k" })
-- [plate] = true while Cinematic hides its level box (PlateParts' Level part at
-- 0: the Plate parts grid, a Nameplate Style row's Look). The box is only
-- see-through there, so the game keeps crowd control beside it: moved in here.
local levelHidden = setmetatable({}, { __mode = "k" })
-- [plate] = true while Cinematic shows it as its name alone (PlateParts.lua's ApplyPlate: the bar faded
-- out, the game's name or our own text hung on it showing). Name in bar, Name alignment and Name width
-- leave its name as the game's, as on a plate the game shows name only: the user 2026-12-02, two shots
-- of a friendly NPC's name gone low with Name in bar on, "this should only apply to our nameplates".
local nameOnlyPlates = setmetatable({}, { __mode = "k" })
local function AskShowOnlyName(unitFrame) return unitFrame.IsShowOnlyName and unitFrame:IsShowOnlyName() end
local function ShowsOnlyName(plate, unitFrame)
	if plate and nameOnlyPlates[plate] then return true end
	local ok, only = pcall(AskShowOnlyName, unitFrame) -- (no closure a call: ~3 a plate laid out)
	return ok and only == true
end
ns.PlateLayoutShowsOnlyName = ShowsOnlyName
-- Whether a plate is ours to look after now: the layout on, its level box hidden by
-- Cinematic, or a preview's copy. Else the game's re-layouts cost nothing here (the
-- gating audit, 2026-11-25: the layout's loop ran with every switch off).
local function Wanted(plate)
	-- (A hidden level box is Style's to handle: with Style off, nothing of it. Gating run 2,
	-- 2026-11-25: a box marked hidden before Style went off still woke the flush.)
	return plate and (plate.gameCopy or (levelHidden[plate] and ns.StyleOnKept()) or Active())
		and true or false
end

local function Readable(value)
	return not (issecretvalue and issecretvalue(value))
end

-- A SetPoint's arguments as { point, rel, relPoint, x, y } (rel nil: the parent); into: a table to fill
-- instead of a new one.
local function Anchor(frame, point, into, a, b, c, d)
	if type(point) ~= "string" then return nil end
	local rel, relPoint, x, y
	if type(a) == "number" then
		rel, relPoint, x, y = nil, point, a, b
	elseif a == nil and b == nil then
		rel, relPoint, x, y = nil, point, 0, 0
	else
		rel, relPoint, x, y = a, b or point, c, d
		if type(rel) == "string" then rel = _G[rel] end
	end
	if rel == nil and frame.GetParent then rel = frame:GetParent() end
	if into then
		into[1], into[2], into[3], into[4], into[5] = point, rel, relPoint, Num(x, 0), Num(y, 0)
		return into
	end
	return { point, rel, relPoint, Num(x, 0), Num(y, 0) }
end

local ApplyPlate -- (below)
local function Dirty(plate)
	if plate and not dirty[plate] and Wanted(plate) then
		dirty[plate] = true
		if ns.WakeFeatureLoop then ns.WakeFeatureLoop(driver) end
	end
end

-- A real plate's name won't say where it is ("Can't measure restricted regions"), so where it hangs now is
-- kept as it's set, by the game or by us: t.now = { { point, relative, relativePoint, x, y }, ... }, whole
-- (t.nowWhole) once its points were cleared under our watch. t.moved: set since SpanName (below) last put it.
-- Its tables are filled again, not made anew (as own.spare, Watch). Name width did nothing on real plates
-- without it, only on the preview's copy, which reads (the user 2026-12-28, 80% drawn at the whole bar).
local spanning = false
local function NoteCleared(t)
	local now, spare = t.now, t.nowSpare
	for i = #now, 1, -1 do
		spare[#spare + 1] = now[i]
		now[i] = nil
	end
	t.nowWhole = true
	if not spanning then t.moved = true end
end
local function NotePoint(t, frame, point, ...)
	local now, at = t.now, nil
	for i = 1, #now do
		if now[i][1] == point then at = i end
	end
	local anchor = Anchor(frame, point, at and now[at] or table.remove(t.nowSpare) or {}, ...)
	if not anchor then t.nowWhole = false elseif not at then now[#now + 1] = anchor end
	if not spanning then t.moved = true end
end

-- Watches a part's frame: its anchors and scale as the game sets them.
local function Watch(frame, plate)
	local t = track[frame]
	if t then
		t.plate = plate
		return t
	end
	t = { anchors = nil, plate = plate }
	track[frame] = t
	-- (The game lays a plate out again each time it gives it a unit, ClearAllPoints and SetPoint on every
	-- part: the anchors' tables are kept and filled again (own.spare) rather than made each time. Turning
	-- in Stormwind, plates coming and going 35-72 a second, the layout loop made 180 KB a second, run qfb78.)
	hooksecurefunc(frame, "ClearAllPoints", function(self)
		local own = track[self]
		if own.now then NoteCleared(own) end
		if busy then return end
		local list = own.anchors
		if list then
			own.spare = own.spare or {}
			for i = #list, 1, -1 do
				own.spare[#own.spare + 1] = list[i]
				list[i] = nil
			end
		else
			own.anchors = {}
		end
		own.applied = nil
		Dirty(own.plate)
	end)
	hooksecurefunc(frame, "SetPoint", function(self, point, ...)
		local own = track[self]
		if own.now then NotePoint(own, self, point, ...) end
		if busy then return end
		own.anchors = own.anchors or {}
		local list = own.anchors
		local at
		for i, each in ipairs(list) do
			if each[1] == point then at = i end
		end
		local into = at and list[at] or (own.spare and table.remove(own.spare))
		local anchor = Anchor(self, point, into, ...)
		if not anchor then
			if into and not at then own.spare[#own.spare + 1] = into end
			return
		end
		if not at then list[#list + 1] = anchor end
		own.applied = nil
		Dirty(own.plate)
	end)
	if frame.SetScale then
		hooksecurefunc(frame, "SetScale", function(self, scale)
			if busy then return end
			local own = track[self]
			own.scale, own.applied, own.appliedScale = Num(scale, 1), nil, 1 -- (the game's scale on now, not ours)
			Dirty(own.plate)
		end)
	end
	return t
end

-- The game's anchors on a frame Layout has moved, as { point, relative, relativePoint, x, y }
-- (nil: not moved, so the anchors on it are the game's). Cast Bars sizes the cast bar from
-- these: read off the bar they'd hold Layout's move, and Layout, hearing Cast Bars set them,
-- would take them as the game's and move them again, each pass (run q4c8f: Icon in bar's
-- -7 became -70, -140, -210 as Size changed the cast bar's height).
function ns.PlateLayoutHeldAnchors(frame)
	local t = frame and track[frame]
	if not (t and t.held and t.anchors and #t.anchors > 0) then return nil end
	local out = {}
	for i, a in ipairs(t.anchors) do out[i] = { a[1], a[2], a[3], a[4], a[5] } end
	return out
end

-- ---------------------------------------------------------------------------
-- The recipe: each part's anchors on our copy of the game's plate (laid out
-- as the game lays out yours), as paths, to seed a live plate's parts the
-- game anchored before we watched them. Made once per plate style and size.
local KNOWN_PATHS = {
	"HealthBarsContainer", "HealthBarsContainer.healthBar", "HealthBarsContainer.healthBar.Text",
	"HealthBarsContainer.healthBar.LeftText", "HealthBarsContainer.healthBar.RightText",
	"HealthBarsContainer.healthBar.barTexture", "HealthBarsContainer.healthBar.bgTexture", "name",
	"CastBarsContainer", "CastBarsContainer.castBar", "CastBarsContainer.castBar.Icon",
	"CastBarsContainer.castBar.Text", "CastBarsContainer.castBar.BorderShield", "CastBarsContainer.castBar.Border",
	"RaidTargetFrame", "ClassificationFrame", "PlayerLevelDiffFrame", "LevelFrame", "AurasFrame",
	"AurasFrame.DebuffListFrame", "AurasFrame.BuffListFrame", "AurasFrame.CrowdControlListFrame", "SoftTargetFrame",
	"WidgetContainer",
}
local recipe, measurePlate, measureWaiting
local function ReadAnchors(frame, pathOf)
	local okN, count = pcall(frame.GetNumPoints, frame)
	if not (okN and type(count) == "number" and Readable(count)) then return nil end
	local list = {}
	for i = 1, count do
		local ok, point, rel, relPoint, x, y = pcall(frame.GetPoint, frame, i)
		if not (ok and Readable(point) and Readable(rel) and Readable(x) and Readable(y)) then return nil end
		local relKey = rel
		if pathOf then
			relKey = pathOf[rel]
			if relKey == nil then return nil end
		end
		list[i] = { point, relKey, relPoint, Num(x, 0), Num(y, 0) }
	end
	return list
end
local function MeasurePlate()
	if measurePlate then return measurePlate.gameCopy and measurePlate or nil end
	if ns.isRetail or not ns.MakeGamePlate then return nil end -- (no Layout on retail: nothing to measure)
	-- (One plate, kept: asked again while the game's options aren't filled yet,
	-- given up on once its build failed (plate.failed, for good as
	-- GamePlateReady says). A new one each call piled up: 6601 in 41 s on the
	-- replay bench, which had no options.)
	local plate = measureWaiting or ns.MakeGamePlate(UIParent)
	if not plate then return nil end
	if not ns.GamePlateReady(plate) then
		if plate.failed then
			measurePlate, measureWaiting = plate, nil
		else
			measureWaiting = plate
		end
		return nil
	end
	measureWaiting = nil
	measurePlate = plate
	plate:SetPoint("CENTER", UIParent, "BOTTOMLEFT", -2000, -2000) -- (off the screen: measured, never seen)
	plate:SetAlpha(0)
	plate.measuring = true
	return plate
end
local function Recipe()
	-- (Plate CVars unheard: changed since the recipe was read, read again. ns.plateLayoutWatch.Fresh.)
	local watch = ns.plateLayoutWatch
	if watch and not watch.on and watch.Fresh then watch.Fresh() end
	if recipe then return recipe end
	local plate = MeasurePlate()
	if not plate then return nil end
	local copy = plate.gameCopy
	local pathOf = { [copy] = "", [plate] = "^" }
	for _, path in ipairs(KNOWN_PATHS) do
		local frame = Field(copy, path)
		if frame then pathOf[frame] = path end
	end
	local made = {}
	for _, path in ipairs(KNOWN_PATHS) do
		local frame = Field(copy, path)
		if frame and frame.GetNumPoints then
			made[path] = ReadAnchors(frame, pathOf)
			local okS, scale = pcall(function() return frame.GetScale and frame:GetScale() end)
			if made[path] then made[path].scale = okS and Num(scale, 1) or 1 end
		end
	end
	recipe = made
	return made
end
ns.PlateLayoutRecipe = Recipe

-- [name text] = the place it had before AlignName (below) stretched or narrowed it.
local spanned = setmetatable({}, { __mode = "k" })
-- (What it set last, to tell its own anchors from the game's: the next pass spans again from the game's,
-- not from its own, a width's cut not taken twice.)
local spanSet = setmetatable({}, { __mode = "k" })
local function SamePoints(a, b)
	if not (a and b) or #a ~= #b then return false end
	for i, p in ipairs(a) do
		local q = b[i]
		if p[1] ~= q[1] or p[2] ~= q[2] or p[3] ~= q[3] or math.abs(p[4] - q[4]) > 0.01 or math.abs(p[5] - q[5]) > 0.01 then
			return false
		end
	end
	return true
end
-- A watched frame's anchors, seeded when we have none yet: read off the frame
-- where it reads (our copies), else the recipe's.
local function Seed(frame, path, unitFrame, t)
	if t.anchors and #t.anchors > 0 then return true end
	local own = ReadAnchors(frame)
	if own and #own > 0 then
		-- (Narrowed by its width since: its place before that. Kept as the game's, it was put back there for good
		-- once in the bar and out again, working Cinematic's theme out. 2026-12-24.)
		if spanned[frame] and SamePoints(own, spanSet[frame]) then own = spanned[frame] end
		t.anchors = own
		if t.scale == nil then
			local ok, scale = pcall(frame.GetScale, frame)
			t.scale = ok and Readable(scale) and Num(scale, 1) or 1
		end
		return true
	end
	local book = Recipe()
	local list = book and book[path]
	if not list then return false end
	local anchors = {}
	for i, each in ipairs(list) do
		local rel = each[2] == "" and unitFrame or each[2] == "^" and unitFrame:GetParent() or Field(unitFrame, each[2])
		if not rel then return false end
		anchors[i] = { each[1], rel, each[3], each[4], each[5] }
	end
	t.anchors = anchors
	if t.scale == nil then t.scale = list.scale or 1 end
	return true
end

-- ---------------------------------------------------------------------------
-- Balance: each part's left and right off the unit's middle, measured on the
-- copy with the layout on (center shift none), in the plate's units.
local extentsCache = setmetatable({}, { __mode = "k" })
local version = 0

local function Shown(frame)
	local ok, shown = pcall(frame.IsShown, frame)
	return ok and Readable(shown) and shown and true or false
end

-- How each part counts for Balanced when its Balance isn't set: the parts that
-- only sometimes show (a marker, the elite mark, buffs, crowd control) only
-- while they're up, the rest always (the user, 2026-11-25: "Count while shown").
local DEFAULT_COUNT = { marker = "shown", elite = "shown", buffs = "shown", crowd = "shown", classIcon = "shown" }
ns.PLATE_LAYOUT_DEFAULT_COUNT = DEFAULT_COUNT
function ns.PlateLayoutCountOf(layout, key)
	local p = type(layout) == "table" and type(layout.parts) == "table" and layout.parts[key]
	local count = type(p) == "table" and p.count or nil
	return count or DEFAULT_COUNT[key] or "always"
end
-- What the game never draws on a kind's plates (Blizzard_NamePlateAuras: no buff
-- row or crowd control on a friendly NPC's, no crowd control on a player's):
-- never counted there. (Balanced was measured as a hostile mob's for all. Audit 2026-11-25.)
local NEVER_ON = { friendly = { crowd = true, buffs = true }, player = { crowd = true } }

-- The center shift for a layout: dx, dy (shown: [part key] = whether it's up
-- on that plate, for parts counted only while shown; nil: as measured).
local Extents -- (below: needs the apply)
function ns.PlateLayoutShift(layout, shown)
	if type(layout) ~= "table" then return 0, 0 end
	if layout.center == "custom" then
		return Clamp(Num(layout.cx, 0), ns.PLATE_LAYOUT_RANGE.x), Clamp(Num(layout.cy, 0), ns.PLATE_LAYOUT_RANGE.y)
	end
	if layout.center ~= "balanced" then return 0, 0 end
	-- (Measured as the plate looks: with its level box hidden by Cinematic, without it
	-- and crowd control moved in beside the bar. Audit 2026-11-25.)
	local ext = Extents(layout, shown and shown.noLevel)
	if not ext then return 0, 0 end
	local left, right
	local never = shown and shown.kind and NEVER_ON[shown.kind]
	for key, e in pairs(ext.parts) do
		local count = ns.PlateLayoutCountOf(layout, key)
		local counts = key == "health" or count == "always"
			or (count == "shown" and (shown == nil or shown[key]))
		-- (A level box hidden by Cinematic never counts. Audit 2026-11-25.)
		if key == "level" and shown and shown.noLevel then counts = false end
		-- (Nor what the game never draws on this kind's plates. Audit 2026-11-25.)
		if never and never[key] then counts = false end
		if counts then
			left = left and math.min(left, e[1]) or e[1]
			right = right and math.max(right, e[2]) or e[2]
		end
	end
	if not left then return 0, 0 end
	return -(left + right) / 2, 0
end

-- ---------------------------------------------------------------------------
-- Putting a layout on a plate (a real one, or a preview's stand-in).
local loggedFail = {}
local function Fail(what, err)
	local key = what .. tostring(err)
	if loggedFail[key] then return end
	loggedFail[key] = true
	if ns.Log then ns.Log("plates", "plate layout: " .. what .. ": " .. tostring(err)) end
end

-- Puts one frame where it goes: the game's anchors moved by dx, dy (or one
-- anchor of ours, onto another part), at the game's scale times scale.
-- (What's on now kept as numbers, t.applied = true with t.aDx, aDy, aScale, aH1-aH5: a key string made with
-- string.format on every apply, changed or not, was garbage on each plate the game laid out. 2026-12-03.)
local function SamePlace(t, dx, dy, scale, hang)
	if t.applied ~= true or t.aDx ~= dx or t.aDy ~= dy or t.aScale ~= scale then return false end
	if not hang then return t.aH1 == nil end
	return t.aH1 == hang[1] and t.aH2 == hang[2] and t.aH3 == hang[3] and t.aH4 == hang[4] and t.aH5 == hang[5]
end
local function PlaceNow(frame, t, dx, dy, scale, hang)
	busy = true
	if frame.SetScale and scale ~= (t.appliedScale or 1) then frame:SetScale((t.scale or 1) * scale) end
	frame:ClearAllPoints()
	if hang then
		frame:SetPoint(hang[1], hang[2], hang[3], (hang[4] + dx) / scale, (hang[5] + dy) / scale)
	else
		-- (Sized: one anchor only, so a frame held by two keeps its own size
		-- and grows from that point.)
		for i, each in ipairs(t.anchors) do
			if i == 1 or scale == 1 then
				frame:SetPoint(each[1], each[2], each[3], each[4] / scale + dx / scale, each[5] / scale + dy / scale)
			end
		end
	end
end
local function Place(frame, t, dx, dy, scale, hang)
	if SamePlace(t, dx, dy, scale, hang) then return end
	if not hang and not (t.anchors and #t.anchors > 0) then return end -- (nothing of the game's to move yet)
	-- (Held from here till put back: ns.PlateLayoutHeldAnchors. Before the first SetPoint, and kept
	-- through another's ClearAllPoints, which clears applied: run q7279, Cast Bars sizing the bar
	-- in that gap read Layout's move as the game's, the gap under the bar 1.8 off.)
	t.held = true
	local ok, err = pcall(PlaceNow, frame, t, dx, dy, scale, hang) -- (no closure a call)
	busy = false
	if not ok then
		Fail("placing a part", err)
		return
	end
	t.appliedScale = scale
	if dx == 0 and dy == 0 and scale == 1 and not hang then
		t.applied = nil
	else
		t.applied, t.aDx, t.aDy, t.aScale = true, dx, dy, scale
		if hang then
			t.aH1, t.aH2, t.aH3, t.aH4, t.aH5 = hang[1], hang[2], hang[3], hang[4], hang[5]
		else
			t.aH1, t.aH2, t.aH3, t.aH4, t.aH5 = nil, nil, nil, nil, nil
		end
	end
end

-- How far right of its place over the unit the health bar sits now, by our
-- layout (the center shift and the Health bar's own x), in the unit frame's
-- units: Range Vision's mark over the unit. Table reads only.
function ns.PlateLayoutBarShift(plate)
	local unitFrame = plate and plate.UnitFrame
	if not unitFrame then return 0 end
	local dx = 0
	local root, bar = track[unitFrame.CastBarsContainer or false], track[unitFrame.HealthBarsContainer or false]
	if root and root.applied == true then dx = dx + root.aDx end
	if bar and bar.applied == true then dx = dx + bar.aDx end
	return dx
end

-- The name inside the bar (Name in bar), its ends 4 in from the bar's.
local function PlaceInBar(frame, inBar, x, y)
	frame:ClearAllPoints()
	frame:SetPoint("LEFT", inBar, "LEFT", 4 + x, y)
	frame:SetPoint("RIGHT", inBar, "RIGHT", -4 + x, y)
end

-- Back as the game had it.
local function PutBackNow(frame, t)
	busy = true
	if frame.SetScale and (t.appliedScale or 1) ~= 1 then frame:SetScale(t.scale or 1) end
	frame:ClearAllPoints()
	local anchors = t.anchors
	if anchors then
		for _, each in ipairs(anchors) do frame:SetPoint(each[1], each[2], each[3], each[4], each[5]) end
	end
end
local function PutBack(frame, t)
	if not t.applied and (t.appliedScale or 1) == 1 then return end
	local ok, err = pcall(PutBackNow, frame, t) -- (no closure a call)
	busy = false
	if not ok then Fail("putting a part back", err) end
	t.applied, t.appliedScale, t.held = nil, 1, nil
end

-- The frame a part is hung on: another part's, or the unit frame ("plate").
local function HangTarget(unitFrame, to)
	if to == "plate" then return unitFrame end
	-- (The bar you see, not a part of the page's own: Classic draws it inside a wider container, and
	-- Nameplate Quick's debuffs hung on that lined up past its ends, run q3fd5.)
	if to == "healthBar" then
		local container = unitFrame.HealthBarsContainer
		return container and (container.healthBar or container) or nil
	end
	local part = PART_BY_KEY[to]
	return part and not part.noTarget and Field(unitFrame, part.path) or nil
end

-- ---------------------------------------------------------------------------
-- Our own parts (the class icon): where one goes, by its part's settings p (nil:
-- its own spot, just left of the bar, PlateParts.lua's), as { point, rel,
-- relPoint, x, y }, and its size, times its own. (One table, filled again each call: the caller reads it
-- at once (PlacePlateIcons, CopyClassIcon); a new one each plate laid out was garbage, 2026-12-03.)
local spotOut = {}
local function Spot(point, rel, relPoint, x, y)
	spotOut[1], spotOut[2], spotOut[3], spotOut[4], spotOut[5] = point, rel, relPoint, x, y
	return spotOut
end
local function OwnSpot(unitFrame, p)
	local R = ns.PLATE_LAYOUT_RANGE
	local x, y = Clamp(Num(p and p.x, 0), R.x), Clamp(Num(p and p.y, 0), R.y)
	local scale = math.max(0.25, Num(p and p.scale, 1))
	if p and p.to then
		local side = SIDES[p.side or "right"] or SIDES.right
		local target = HangTarget(unitFrame, p.to)
		if target then
			local gap = Num(p.gap, 0)
			return Spot(side[1], target, side[2], side[3] * gap + x, side[4] * gap + y), scale
		end
	end
	local bar = unitFrame.HealthBarsContainer or unitFrame.healthBar or unitFrame
	return Spot("RIGHT", bar, "LEFT", -3 + x, y), scale
end
-- Where a plate's class icon goes now (PlateParts.lua asks on each refresh): the
-- layout its unit's kind takes while the layout's on, a copy's own (its page's).
function ns.PlateLayoutIconSpot(plate)
	local unitFrame = plate and plate.UnitFrame
	if not unitFrame then return nil end
	local layout
	if plate.gameCopy then
		layout = plate.layoutNow
	elseif Active() then
		layout = ns.PlateLayoutFor(ns.PlateLayoutKindOf(unitFrame.unit))
	end
	return OwnSpot(unitFrame, layout and ns.PlateLayoutPart(layout, "classIcon") or nil)
end
-- A stand-in class icon on our copy of the game's plate (the previews), for a player
-- sample (its class, ns.SetGamePlateUnit's plate.unitClass): the Layout tab places it.
local function CopyClassIcon(plate, unitFrame, p)
	local icon = unitFrame.cinematicClassIcon
	local class = not plate.measuring and plate.unitClass
	-- (On the Quick tab's preview (its holder's iconRows), only where the Icons page's rows show it, as
	-- in CineMode here: Quick's Class icon row Hidden, or Enemies on a friend, hides it. Layout's keeps
	-- it, to place it.)
	local owner = class and plate:GetParent()
	if owner and owner.iconRows and ns.PlateIconWanted
		and not ns.PlateIconWanted(plate.kind == "friendly player" and "ClassFriendly" or "ClassEnemy", true) then
		class = nil
	end
	local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
	if not coords then
		if icon then icon:Hide() end
		return
	end
	if not icon then
		icon = CreateFrame("Frame", nil, unitFrame)
		local bar = unitFrame.HealthBarsContainer or unitFrame
		icon:SetFrameLevel((bar.GetFrameLevel and bar:GetFrameLevel() or 0) + 5)
		icon.texture = icon:CreateTexture(nil, "OVERLAY")
		icon.texture:SetAllPoints()
		icon.texture:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
		unitFrame.cinematicClassIcon = icon
	end
	icon.texture:SetTexCoord(unpack(coords))
	local spot, scale = OwnSpot(unitFrame, p)
	local size = 22 * (ns.db and ns.db.plateIconSize or 1) * scale -- (as PlateParts sizes the real one)
	icon:SetSize(size, size)
	icon:ClearAllPoints()
	icon:SetPoint(unpack(spot))
	icon:Show()
end
-- A frame's anchors as far as they can be known: watched, read off it (our
-- copies), or the recipe's (by its path on the unit frame).
-- (The recipe's, kept: [frame] = the list built, and the recipe, unit frame and plate it was built under (a unit
-- frame moves between plates, "^" is its plate). Built again on each of the game's layout passes, the paths
-- searched and new tables made for the bar and the cast bars' frame: run q464a, walking in a city, the
-- UpdateAnchors hook 39 KB a second, all of it here on the layoutpass bench (0.74 KB a pass). 2026-12-05.)
local keptAnchors, keptBook, keptUnit, keptParent = setmetatable({}, { __mode = "k" }),
	setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local function AnchorsOf(frame, unitFrame)
	local t = track[frame]
	if t and t.anchors and #t.anchors > 0 then return t.anchors end
	local own = ReadAnchors(frame)
	if own then return own end
	local book = Recipe()
	if not (book and unitFrame) then return nil end
	local parent = unitFrame:GetParent()
	if keptBook[frame] == book and keptUnit[frame] == unitFrame and keptParent[frame] == parent
		and not (ns.perfOld and ns.perfOld.layoutAnchors) then
		return keptAnchors[frame] or nil
	end
	local anchors = false
	for _, path in ipairs(KNOWN_PATHS) do
		if Field(unitFrame, path) == frame then
			local list = book[path]
			if list then
				anchors = {}
				for i, each in ipairs(list) do
					anchors[i] = { each[1], each[2] == "" and unitFrame or each[2] == "^" and parent
						or Field(unitFrame, each[2]), each[3], each[4], each[5] }
				end
			end
			break
		end
	end
	keptAnchors[frame], keptBook[frame], keptUnit[frame], keptParent[frame] = anchors, book, unitFrame, parent
	return anchors or nil
end
-- Whether hanging frame on target would loop (target already hangs on frame,
-- through any chain).
-- (seenNow: the frames looked through, one table emptied for each check, not a new one a check.)
local seenNow, NO_ANCHORS = {}, {}
-- Where a part hangs this apply, as { point, rel, relPoint, x, y }: one table filled again, read at once by Place
-- (kept as numbers there, SamePlace's note). A new one each of the game's layout passes was the rest of the
-- debuffs' garbage on the layoutpass bench (0.15 KB a pass, 2026-12-05).
local hangNow = {}
local function Hang(point, rel, relPoint, x, y)
	if ns.perfOld and ns.perfOld.layoutAnchors then return { point, rel, relPoint, x, y } end
	hangNow[1], hangNow[2], hangNow[3], hangNow[4], hangNow[5] = point, rel, relPoint, x, y
	return hangNow
end
local function Loops(frame, target, unitFrame, depth, seen)
	if target == frame then return true end
	-- (The plate's own frame and what holds it can't hang on a part of it: a loop comes back to
	-- the part before that. Run qf62a: on the previews the chain past it (holder, page, Settings)
	-- ran past the depth below and every hang read as a loop, the marker on the cast bar too.
	-- seen: each frame looked through once, so two that point at each other end too.)
	if target == unitFrame or (unitFrame and target == unitFrame:GetParent()) then return false end
	if not seen then
		seen = seenNow
		for k in pairs(seen) do seen[k] = nil end
	end
	if seen[target] then return false end
	seen[target] = true
	if (depth or 0) > 12 then return true end
	for _, each in ipairs(AnchorsOf(target, unitFrame) or NO_ANCHORS) do
		if type(each[2]) == "table" and each[2] ~= target and Loops(frame, each[2], unitFrame, (depth or 0) + 1, seen) then
			return true
		end
	end
	return false
end

-- The name aligned as its part says (nil: the game's, put back). The game sets its own in
-- each layout pass (UpdateAnchors: Blizzard_NamePlateUnitFrame.lua), so this runs after each.
-- A plate showing its name alone keeps it centered over itself (PlateParts' CentreName, and
-- the game's own then). [name text] = the game's alignment.
local aligned = setmetatable({}, { __mode = "k" })
-- A name hung by one middle point (the game's Classic style: its BOTTOM on the bar's TOP) is a
-- box as wide as its text, so its alignment moves nothing: stretched across what it hangs on,
-- the same side points left and right, while it's aligned; put back after. (The user 2026-12-01,
-- twice: "name alignment not working". The test's style hung it by both sides; Classic doesn't.)
-- cutL, cutR: how far in from the bar's left and right ends (a name width under the whole bar, by its
-- alignment: NameCut, below); with neither, a name hung by both sides is left as it is.
-- Where a name hangs now: read off it (a copy's), else as kept (a real plate's: NoteCleared, NotePoint), else,
-- the game not heard placing it yet, as the recipe has it. Kept ones are filled again later: copy them.
local function NameAnchors(name, unitFrame)
	local t = track[name]
	if not (t and t.unreadable) then
		local now = ReadAnchors(name)
		if now or not (t and t.now) then return now end
		t.unreadable = true
	end
	if t.nowWhole then return t.now end
	return Seed(name, "name", unitFrame, t) and t.anchors or nil
end
-- (Kept anchors copied into a list of ours, made once.)
local function Filled(into, from)
	into = into or {}
	for i = #into, #from + 1, -1 do into[i] = nil end
	for i = 1, #from do
		local a, b = into[i] or {}, from[i]
		a[1], a[2], a[3], a[4], a[5] = b[1], b[2], b[3], b[4], b[5]
		into[i] = a
	end
	return into
end
local function Upright(at) return (at:gsub("LEFT", ""):gsub("RIGHT", "")) end
local function Side(at, side) return (at == "" or at == "CENTER") and side or at .. side end
local function HangAcross(name, v, rel, rv, left, right, y)
	name:ClearAllPoints()
	name:SetPoint(Side(v, "LEFT"), rel, Side(rv, "LEFT"), left, y)
	name:SetPoint(Side(v, "RIGHT"), rel, Side(rv, "RIGHT"), right, y)
end
local function HangBack(name, points)
	name:ClearAllPoints()
	for _, p in ipairs(points) do name:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
end
local function SpanName(name, on, cutL, cutR, unitFrame)
	if on then
		local t = track[name]
		local kept = t and t.unreadable
		-- (Still where this put it, for the same cut: nothing to do.)
		if kept and not t.moved and spanned[name] and t.cutL == cutL and t.cutR == cutR then return end
		local now = NameAnchors(name, unitFrame)
		if not now then return end
		kept = t and t.unreadable
		local wantL, wantR = cutL, cutR
		local points = now
		if spanSet[name] and spanned[name] and SamePoints(now, spanSet[name]) then points = spanned[name] end
		local cut = (cutL or 0) > 0 or (cutR or 0) > 0
		if #points ~= 1 and not cut then
			-- (Hung by both sides, no width now: the game's back if it was cut before.)
			if spanned[name] and points == spanned[name] then return SpanName(name, false, nil, nil, unitFrame) end
			return
		end
		local p = points[1]
		if not p then return end -- (no points at all, but cut: nothing to hang it by)
		local point, rel, relPoint = p[1], p[2], p[3]
		if type(point) ~= "string" or type(relPoint) ~= "string" then return end
		-- (Across the bar you see: Classic's container is wider than its bar, run qde5d.)
		if type(rel) == "table" and rel.healthBar then rel = rel.healthBar end
		-- (Its height from its first point; its sides' own insets kept where they're on that bar (Name in bar's
		-- 4 in), else none.)
		local v, rv = Upright(point), Upright(relPoint)
		if #points == 1 and (point:find("LEFT") or point:find("RIGHT")) and not cut then return end
		local baseL, baseR = 0, 0
		for _, each in ipairs(points) do
			local eachRel = each[2]
			if type(eachRel) == "table" and eachRel.healthBar then eachRel = eachRel.healthBar end
			if eachRel == rel and each[1]:find("LEFT") then baseL = each[4] end
			if eachRel == rel and each[1]:find("RIGHT") then baseR = each[4] end
		end
		-- (The insets it has already count toward the cut: the width is a share of the whole bar. Run q213b: Name in
		-- bar's 4 each side on top of the cut, 90% came out 86%.)
		local total = (cutL or 0) + (cutR or 0)
		if total > 0 then
			local keep = math.max(0, total - (baseL - baseR)) / total
			cutL, cutR = (cutL or 0) * keep, (cutR or 0) * keep
		end
		local y = p[5]
		if points == now then spanned[name] = kept and Filled(spanned[name], now) or now end
		busy, spanning = true, true
		pcall(HangAcross, name, v, rel, rv, baseL + (cutL or 0), baseR - (cutR or 0), y)
		busy, spanning = false, false
		if kept then
			spanSet[name] = Filled(spanSet[name], t.now)
			t.moved, t.cutL, t.cutR = false, wantL, wantR
		else
			spanSet[name] = ReadAnchors(name)
		end
	elseif spanned[name] then
		local set, points = spanSet[name], spanned[name]
		spanSet[name], spanned[name] = nil, nil
		-- (Only while it's still where this put it. Placed since, by the layout (into the bar or back out of it)
		-- or the game, that's its place now: the kept one put Name in bar's back after Cinematic's theme was
		-- left, and took a name just put in the bar out of it. 2026-12-24.)
		local now = set and NameAnchors(name, unitFrame)
		if now and not SamePoints(now, set) then return end
		busy = true
		pcall(HangBack, name, points)
		busy = false
	end
end
-- The bar you see, its width in the plate's own units, from the game's numbers (a real plate's can't be
-- measured: "Can't measure restricted regions", run qb323): the plate's size, its cast bars' inset each
-- side, Classic's frame round its bar; times Cinematic's Width on that plate (PlateParts.lua).
local function SeenBarWidth(plate)
	local ok, w = pcall(C_NamePlate.GetNamePlateSize)
	local so = _G.NamePlateSetupOptions
	if not (ok and type(w) == "number" and w > 0 and so) then return nil end
	local bar = (w - 2 * (tonumber(so.insetWidth) or 0)) * (ns.PlateWidthNow and ns.PlateWidthNow(plate) or 1)
	if so.useClassicHealthBar then bar = bar - (3.5 + 20.75) * (tonumber(so.horizontalScale) or 1) end
	return bar > 0 and bar or nil
end
ns.PlateSeenBarWidth = SeenBarWidth -- (the tests check it against the preview's)
-- A name width (a share of the bar, the Quick tab's Name width) as how far in from each end: all off
-- the right for Left, off the left for Right, half each for Center or the game's.
local function NameCut(plate, align, width)
	width = tonumber(width)
	if not (width and width > 0 and width < 1) then return 0, 0 end
	local bar = SeenBarWidth(plate)
	if not bar then return 0, 0 end
	local cut = bar * (1 - width)
	if align == "left" then return 0, cut elseif align == "right" then return cut, 0 end
	return cut / 2, cut / 2
end
local function AlignName(unitFrame, align, spanToo, width, plate)
	local name = unitFrame.name
	if not (name and name.SetJustifyH and name.GetJustifyH) then return end
	local want = NAME_ALIGN[align]
	local cutL, cutR = NameCut(plate, align, width)
	-- (A plate that shows only the name: none of it, nor stretched for the debuffs, which it doesn't show.)
	if ShowsOnlyName(plate, unitFrame) then want, cutL, cutR, spanToo = nil, 0, 0, false end
	if (want or cutL > 0 or cutR > 0) and ns.PlateNameCentred and ns.PlateNameCentred(name) then want, cutL, cutR = nil, 0, 0 end
	SpanName(name, want ~= nil or spanToo == true or cutL > 0 or cutR > 0, cutL, cutR, unitFrame)
	if want then
		local now = name:GetJustifyH()
		if aligned[name] == nil then aligned[name] = now or "CENTER" end
		if now ~= want then pcall(name.SetJustifyH, name, want) end
	elseif aligned[name] ~= nil then
		if not (ns.PlateNameCentred and ns.PlateNameCentred(name)) then pcall(name.SetJustifyH, name, aligned[name]) end
		aligned[name] = nil
	end
end

local layoutHooked = setmetatable({}, { __mode = "k" })
-- (A switch over the page turned off elsewhere (Style, Nameplate Style) puts the
-- plates back within a second: asked in the feature loops' own once-a-second look,
-- below, not a ticker of its own. The gating audit, 2026-11-25.)
-- (Whose plate a unit frame is on now. The game's unit frames come from a pool of
-- their own and move from plate to plate (Forever's NamePlateDriverMixin:AcquireUnitFrame):
-- the plate it was first hooked on, kept in track, laid out a plate it had left, the
-- one it's on fixed a frame late, 2026-12-06. Its plate as the game set it before
-- the layout pass (namePlateFrame, SetNamePlateFrame in AcquireUnitFrame), else
-- the one its last apply or arrival kept. ns.perfOld.layoutOwner: as before.)
local function HookLayout(plate, unitFrame)
	if layoutHooked[unitFrame] then
		if track[unitFrame] and not (ns.perfOld and ns.perfOld.layoutOwner) then track[unitFrame].plate = plate end
		return
	end
	layoutHooked[unitFrame] = true
	-- (After each of the game's layout passes: ours on at once, no frame of the game's.)
	if type(unitFrame.UpdateAnchors) == "function" then
		hooksecurefunc(unitFrame, "UpdateAnchors", function(self)
			local owner = track[self] and track[self].plate or plate
			local on = self.namePlateFrame
			if type(on) == "table" and on.UnitFrame == self and not (ns.perfOld and ns.perfOld.layoutOwner) then
				owner = on
				if track[self] then track[self].plate = on end
			end
			-- (Only while it's ours: with the layout off, the game's passes cost nothing here.)
			if owner and ApplyPlate and Wanted(owner) then ApplyPlate(owner) end
		end)
	end
	-- (UpdateControlAnchors: the game calls it only from inside UpdateAnchors (Forever's
	-- Blizzard_NamePlateUnitFrame.lua), whose hook above lays the plate out right after, so a
	-- real plate is only marked here: that apply clears the mark. Both applied at once, every
	-- pass laid a plate out twice, ~1.2 KB and 0.1-0.2 ms each: walking among plates in
	-- Stormwind, 0.19 ms a frame and 140 KB a second of garbage (run q3275, 2026-12-04). A
	-- preview's copy, whose level box calls it alone (PlateCopy.lua), still at once.)
	if type(unitFrame.UpdateControlAnchors) == "function" then
		hooksecurefunc(unitFrame, "UpdateControlAnchors", function(self)
			local owner = track[self] and track[self].plate or plate
			if not (owner and ApplyPlate and Wanted(owner)) then return end
			if owner.gameCopy or (ns.perfOld and ns.perfOld.controlAnchors) then
				ApplyPlate(owner)
			else
				Dirty(owner)
			end
		end)
	end
	local castBar = unitFrame.CastBarsContainer and unitFrame.CastBarsContainer.castBar
	if castBar and type(castBar.ApplyStyleAndAnchoring) == "function" then
		hooksecurefunc(castBar, "ApplyStyleAndAnchoring", function()
			Dirty(not (ns.perfOld and ns.perfOld.layoutOwner) and track[unitFrame] and track[unitFrame].plate or plate)
		end)
	end
	track[unitFrame] = track[unitFrame] or { plate = plate }
end

-- Parts counted only while shown: [key] = up on this plate, and a watch on
-- their showing (frames only), so the shift follows.
local showHooked = setmetatable({}, { __mode = "k" })
local LIST_PARTS = { debuffs = true, buffs = true, crowd = true }
local function ShownParts(plate, unitFrame, layout)
	-- (Every part counted while shown, by its own Balance or the default; and the
	-- plate's kind, for what the game never draws on it. Audit 2026-11-25.)
	local shown = { kind = plate.gameCopy and plate.kind or ns.PlateLayoutKindOf(unitFrame.unit) }
	for _, part in ipairs(PARTS) do
		local key = part.key
		if ns.PlateLayoutCountOf(layout, key) == "shown" then
			local frame = Field(unitFrame, part.path)
			local up = frame and Shown(frame) or false
			-- (An aura row is up whether or not it holds an icon: up only with one.)
			if up and LIST_PARTS[key] then
				up = false
				local ok, kids = pcall(function() return { frame:GetChildren() } end)
				for _, kid in ipairs(ok and kids or {}) do if Shown(kid) then up = true break end end
			end
			shown[key] = up
			if frame and part.frame and not showHooked[frame] and frame.HookScript then
				showHooked[frame] = true
				ns.TimedHookScript("Plates/PlateLayout.lua", frame, "OnShow", function() Dirty(plate) end)
				ns.TimedHookScript("Plates/PlateLayout.lua", frame, "OnHide", function() Dirty(plate) end)
			end
		end
	end
	-- (Icons come and go in an aura row without it showing or hiding: the game's own
	-- refresh of its rows tells.)
	local auras = unitFrame.AurasFrame
	if auras and not showHooked[auras] and type(auras.RefreshList) == "function" then
		showHooked[auras] = true
		hooksecurefunc(auras, "RefreshList", function() Dirty(plate) end)
	end
	return shown
end

-- (levelHidden: up top, by Dirty.)

-- Puts layout (nil: the plate's own, by its unit's kind) on a plate whose
-- UnitFrame is the game's (or our copy's). rootOff: no center shift (the
-- balance measure).
local function ApplyPlateLayout(plate, layout, rootOff)
	local unitFrame = plate and plate.UnitFrame
	if not unitFrame then return end
	if not (plate.gameCopy or ns.Reachable(plate)) then return end
	-- (Done now: the marks the game's SetPoints left are served by this apply; one after it marks it again.)
	if not plate.gameCopy then
		dirty[plate] = nil
		appliedAt[plate] = GetTime()
	end
	if plate.gameCopy then
		-- (A copy keeps the layout its page (or the measure) last put on it, for
		-- the game's own layout passes run on it after.)
		if layout == nil then
			layout, rootOff = plate.layoutNow or false, plate.layoutRootOff
		else
			plate.layoutNow, plate.layoutRootOff = layout, rootOff
		end
	elseif layout == nil then
		layout = Active() and ns.PlateLayoutFor(ns.PlateLayoutKindOf(unitFrame.unit)) or false
	end
	-- (Never touched: the game's as it is. A level box hidden by Cinematic still
	-- moves crowd control in, with no layout too: see ns.PlateLayoutLevelHidden.)
	local noLevel = levelHidden[plate] and (plate.gameCopy or ns.StyleOnKept()) and true or nil
	-- (A copy's stand-in class icon, with or without a layout: the previews show it on a player.)
	if plate.gameCopy then
		CopyClassIcon(plate, unitFrame, layout and type(layout.parts) == "table" and layout.parts.classIcon or nil)
	end
	-- (A preview's layout taken off: the game lays its copy out itself, whatever was put on it before, not our
	-- notes of it. Run q2b46, 2026-12-24: the Theme view's plate kept its name in the bar. Once per change.)
	if plate.gameCopy and not plate.measuring then
		if layout then
			plate.layoutHad = true
		elseif plate.layoutHad then
			plate.layoutHad = nil
			if type(unitFrame.UpdateAnchors) == "function" then
				if unitFrame.name then spanned[unitFrame.name], spanSet[unitFrame.name] = nil, nil end
				local ok, err = pcall(unitFrame.UpdateAnchors, unitFrame)
				if not ok then Fail("laying a preview out again", err) end
			end
		end
	end
	-- (The aura icons' looks: every plate and copy, layout or not. Below: HookAuras.)
	if ns.PlateHookAuras then ns.PlateHookAuras(plate, unitFrame) end
	if not layout and not layoutHooked[unitFrame] and not noLevel then return end
	HookLayout(plate, unitFrame)
	local parts = layout and type(layout.parts) == "table" and layout.parts or {}
	local rootX, rootY = 0, 0
	if layout and not rootOff then
		-- (What's shown counts only for Balanced (ns.PlateLayoutShift): worked out, and its showing
		-- watched, only then; a table and the aura rows' children read on every apply before.)
		local shown
		if layout.center == "balanced" then
			shown = ShownParts(plate, unitFrame, layout)
			if noLevel then
				shown = shown or {}
				shown.noLevel = true
			end
		end
		rootX, rootY = ns.PlateLayoutShift(layout, shown)
	end
	-- (Roots first: the chain hangs on them.)
	for _, path in ipairs(ROOTS) do
		local frame = Field(unitFrame, path)
		if frame and frame.ClearAllPoints then
			local t = Watch(frame, plate)
			local p = path == "SoftTargetFrame" and parts.softTarget or nil
			local R = ns.PLATE_LAYOUT_RANGE
			local dx, dy = rootX + Clamp(Num(p and p.x, 0), R.x), rootY + Clamp(Num(p and p.y, 0), R.y)
			local scale = math.max(0.25, Num(p and p.scale, 1))
			if dx == 0 and dy == 0 and scale == 1 then
				PutBack(frame, t)
			elseif Seed(frame, path, unitFrame, t) then
				Place(frame, t, dx, dy, scale)
			end
		end
	end
	for _, part in ipairs(PARTS) do
		if part.own then
			-- (Ours: placed straight, by PlateParts, which asks ns.PlateLayoutIconSpot; a
			-- copy's stand-in above.)
			if not plate.gameCopy and ns.PlacePlateIcons then
				ns.PlacePlateIcons(plate)
			end
		elseif part.key ~= "softTarget" then
			local frame = Field(unitFrame, part.path)
			if frame and frame.ClearAllPoints then
				local t = Watch(frame, plate)
				-- (A real plate's name: where it hangs kept from here on, NoteCleared.)
				if part.key == "name" and not t.now and not plate.gameCopy then t.now, t.nowSpare = {}, {} end
				local p = parts[part.key]
				-- (Crowd control with the level box hidden by Cinematic: where the game puts
				-- it with no level box, right of the bar (UpdateControlAnchors), not beside
				-- a box that's only see-through. Audit 2026-11-25.)
				local besideBar = noLevel and part.key == "crowd" and not (p and p.to)
				local debuffSide = layout and DebuffAlign(part.key, p)
				-- (The name inside the bar as the game puts it in its own styles that have it there (Modern,
				-- Block: Blizzard_NamePlateUnitFrame.lua), its left and right on the bar's, 4 in: centered top
				-- to bottom by the game on every plate. The user 2026-12-01: moved down by an amount measured
				-- on the preview, it sat low on a real plate, drawn at another size.)
				-- (The bar you see, healthBar: Classic draws it inside its container, the frame around it; on the
				-- container's ends the name ran past the bar into the level box, the user's shot 2026-12-01.)
				local container = unitFrame.HealthBarsContainer
				-- (Not on a plate that shows only the name, the game's for friendly players (no bar to be in): the
				-- user 2026-12-02, "name in bar should only affect nameplates not names". The name left the game's,
				-- as Name alignment and width leave it (AlignName).)
				-- (And Cinematic's own name-only plates, see nameOnlyPlates.)
				local nameOnly = part.key == "name" and ShowsOnlyName(plate, unitFrame)
				local inBar = layout and part.key == "name" and p and p.inbar and not nameOnly and container
					and (container.healthBar or container)
				-- (Nor the health bar's move: the game hangs the name on the bar's top, so a bar moved down took
				-- a name-only plate's name, and our text on it, down with it, the bar itself faded out. The user
				-- 2026-12-02, Master Mathias Shaw's name low over his head, Health bar's y -12.5.)
				local barOfNameOnly = part.key == "health" and ShowsOnlyName(plate, unitFrame)
				if barOfNameOnly or (nameOnly and p and p.inbar) then
					PutBack(frame, t)
				elseif inBar and Seed(frame, part.path, unitFrame, t) then
					local x, y = Num(p.x, 0), Num(p.y, 0)
					-- (Kept as numbers, no key string an apply: SamePlace's note.)
					if not (t.applied == "inbar" and t.aDx == x and t.aDy == y and t.aH2 == inBar) then
						t.held = true
						busy = true
						pcall(PlaceInBar, frame, inBar, x, y)
						busy = false
						t.applied, t.aDx, t.aDy, t.aH2 = "inbar", x, y, inBar
					end
				elseif not ((layout and (PartMoves(p) or debuffSide)) or besideBar) then
					PutBack(frame, t)
				elseif Seed(frame, part.path, unitFrame, t) then
					local scale = part.scale and math.max(0.25, Num(p and p.scale, 1)) or 1
					local hang
					if besideBar and unitFrame.HealthBarsContainer then
						hang = Hang("LEFT", unitFrame.HealthBarsContainer, "RIGHT", 5, 0)
					elseif part.hang and p.to then
						local sideKey = p.side or "right"
						-- (Hung over something, Name in bar's: lined up as the Debuffs list says.)
						if debuffSide and (sideKey == "aboveleft" or sideKey == "above" or sideKey == "aboveright") then
							sideKey = debuffSide
						end
						local side = SIDES[sideKey] or SIDES.right
						local target = HangTarget(unitFrame, p.to)
						if target and not Loops(frame, target, unitFrame) then
							local gap = Num(p.gap, 0)
							hang = Hang(side[1], target, side[2], side[3] * gap, side[4] * gap)
						end
					elseif debuffSide then
						-- (Where the game puts them, only lined up otherwise: by the game's own bottom anchor, on the
						-- name's top or (the name in the bar, Modern and Block) the bar's, its height kept; one point.)
						for _, each in ipairs(t.anchors or {}) do
							if each[1] == "BOTTOM" and type(each[2]) == "table" then
								local side = SIDES[debuffSide]
								hang = Hang(side[1], each[2], side[2], 0, Num(each[5], 0))
							end
						end
					end
					local R = ns.PLATE_LAYOUT_RANGE
					Place(frame, t, Clamp(Num(p and p.x, 0), R.x), Clamp(Num(p and p.y, 0), R.y), scale, hang)
				end
			end
		end
	end
	-- (The name stretched across the bar for the debuffs too when they line up by it otherwise than
	-- left: Classic's is as wide as its text, so they'd line up with that.)
	AlignName(unitFrame, layout and parts.name and parts.name.align or nil, layout and DebuffAlign("debuffs", parts.debuffs) and true,
		layout and parts.name and parts.name.width or nil, plate)
end
ApplyPlate = function(plate) ns.Guard(ApplyPlateLayout, plate) end
-- Whether Cinematic hides a plate's level box (PlateParts.lua's ApplyPlate,
-- each pass: nothing done unless it changed). Audit 2026-11-25: crowd control
-- kept a gap the box's width beside a hidden box, and Balanced counted it.
function ns.PlateLayoutLevelHidden(plate, hidden)
	hidden = hidden and true or nil
	if not plate or levelHidden[plate] == hidden then return end
	if ns.isRetail then return end -- (Forever only, as the rest of the layout)
	levelHidden[plate] = hidden
	ApplyPlate(plate)
end
-- Whether Cinematic shows a plate as its name alone (PlateParts.lua's ApplyPlate, each pass: nothing done
-- unless it changed). See nameOnlyPlates.
function ns.PlateLayoutNameOnly(plate, on)
	on = on and true or nil
	if not plate or nameOnlyPlates[plate] == on then return end
	if ns.isRetail then return end -- (Forever only, as the rest of the layout)
	nameOnlyPlates[plate] = on
	ApplyPlate(plate)
end
-- (For the page's preview and the tests: a layout on a stand-in plate.)
function ns.PlateLayoutApply(plate, layout, rootOff)
	local ok, err = pcall(ApplyPlateLayout, plate, layout or false, rootOff)
	if not ok then Fail("preview", err) end
end

-- ---------------------------------------------------------------------------
-- The aura icons' looks, after each time the game lays its lists out (RefreshList), on every plate and
-- the previews' copies: Nameplate Quick's Debuff numbers (the user 2026-12-02, "an option to hide
-- debuff/cc numbers": each icon's countdown and stack count) and its Crowd control Center ("make it bigger
-- and push the other debuffs to the side ... like xxXxx where the capital x is the crowd control": the
-- debuffs and crowd control one row, centered where the debuff row is, half the debuffs, crowd control at
-- 140%, the rest). Anchors only: a real plate can't be measured.
if ns.DEFAULTS then ns.DEFAULTS.plateAuraNumbers = true end -- (none in some offline harnesses: nil reads as shown)
local CROWD_CENTER_SCALE, AURA_GAP = 1.4, 2
-- (plate: its kind's own first, PlateTypes.lua. auraNumbers: a theme's picture keeps the theme's, whatever yours are,
-- PlatePageMore.lua's Dress.)
local function AuraNumbersShown(plate)
	if plate and plate.auraNumbers ~= nil then return plate.auraNumbers end
	local db = ns.db
	if not (db and ns.StyleOnKept("handlePlateStyle")) then return true end
	local own = plate and ns.PlateTypeValue and ns.PlateTypeValue(plate, "plateAuraNumbers")
	if own ~= nil then return own ~= false end
	return db.plateAuraNumbers ~= false
end
ns.PlateAuraNumbersShown = AuraNumbersShown
-- (Crowd control Center: Layout's crowd part's center, so with Layout on (Forever).)
local function CrowdCentered(plate, unitFrame)
	local layout
	if plate and plate.gameCopy then
		layout = plate.layoutNow
	elseif Active() and anyCrowdCenter and ns.PlateLayoutFor then
		layout = ns.PlateLayoutFor(ns.PlateLayoutKindOf(unitFrame.unit))
	end
	local p = type(layout) == "table" and type(layout.parts) == "table" and layout.parts.crowd
	return type(p) == "table" and p.center == true
end
-- The icons of a list shown, into out (reused, emptied first), by the game's order only when asked (the
-- crowd control row's half split): ShownIcons(out, list). Nothing made a call: the children taken as
-- pcall's returns (a tail call back in), not a { list:GetChildren() } closure; no comparator. The aura hook
-- made 1.4 KB a refresh, 44% of Cinematic's garbage turning in Stormwind, run 7c0d2c09 2026-12-03.
local function ShownIcons(out, list, ok, ...)
	if list then
		for i = #out, 1, -1 do out[i] = nil end
		if not list.GetChildren then return out end
		return ShownIcons(out, nil, pcall(list.GetChildren, list))
	end
	if not ok then return out end
	for i = 1, select("#", ...) do
		local kid = select(i, ...)
		local okS, shown = pcall(kid.IsShown, kid)
		if okS and shown == true and kid.Icon then out[#out + 1] = kid end
	end
	return out
end
local centered = setmetatable({}, { __mode = "k" }) -- [auras] = its icons re-placed by us
-- (Bigger, the icon's insides only: its picture, mask, border, swipe and count drawn out past the icon's
-- own frame, which keeps the game's size and scale. The game's lists measure those frames (LayoutFrame's
-- GetExtents) when they lay out on showing, and run q213b's fight, with the icons' SetScale ours, logged
-- "Can't measure restricted regions" from that layout, tainted by us: a frame's scale isn't ours to set.)
local grown = setmetatable({}, { __mode = "k" }) -- [icon] = how far its insides reach past it
local function Inside(kid, fn)
	pcall(fn, kid.Icon)
	pcall(fn, kid.Cooldown)
	pcall(fn, kid.CountFrame)
	local okR, regions = pcall(function() return { kid:GetRegions() } end)
	for _, region in ipairs(okR and regions or {}) do
		if region ~= kid.Icon then pcall(fn, region) end
	end
end
local function Grow(kid, by)
	if (grown[kid] or 0) == by then return end
	grown[kid] = by > 0 and by or nil
	Inside(kid, function(region)
		if not region then return end
		-- (The border the game draws 6 x 5 round the icon: UI-HUD-CoolDownManager-IconOverlay, the
		-- template's one texture with anchors of its own.)
		local okA, atlas = pcall(region.GetAtlas, region)
		local overlay = okA and atlas == "UI-HUD-CoolDownManager-IconOverlay"
		local x, y = overlay and 6 or 0, overlay and 5 or 0
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", kid, "TOPLEFT", -x - by, y + by)
		region:SetPoint("BOTTOMRIGHT", kid, "BOTTOMRIGHT", x + by, -y - by)
	end)
end
-- (AuraLook's lists, reused every call: on ns, this chunk is at Lua's 200-local cap.)
ns.plateAuraWork = { debuffs = {}, crowd = {}, buffs = {}, crowdNow = {},
	-- The numbers Debuff numbers hides, and what the game last had them at, so turning it back on puts
	-- them back at once, not at the icon's next SetAura (qb72e 2026-12-22: still hidden at 1.5 s, back at 6.5 s).
	hidden = setmetatable({}, { __mode = "k" }), -- [cooldown] = its stack count text (or false): hidden by us
	gameHide = setmetatable({}, { __mode = "k" }), -- [cooldown] = what the game last set (true: hidden, over 60 s)
	gameCount = setmetatable({}, { __mode = "k" }), -- [count text] = whether the game last had it shown
	hooked = setmetatable({}, { __mode = "k" }), applying = false }
-- An icon's countdown and stack count hidden (the game's own values kept first, once per icon).
function ns.plateAuraWork.Hide(cooldown, count)
	local work = ns.plateAuraWork
	if cooldown and not work.hooked[cooldown] then
		work.hooked[cooldown] = true
		local okH, hide = pcall(cooldown.GetHideCountdownNumbers, cooldown)
		if okH and type(hide) == "boolean" and not (issecretvalue and issecretvalue(hide)) then work.gameHide[cooldown] = hide end
		ns.TimedHook("Plates/PlateLayout.lua", cooldown, "SetHideCountdownNumbers", function(_, hidden)
			if not work.applying then work.gameHide[cooldown] = hidden end
		end)
		if count then
			local okS, shown = pcall(count.IsShown, count)
			if okS and type(shown) == "boolean" and not (issecretvalue and issecretvalue(shown)) then work.gameCount[count] = shown end
			ns.TimedHook("Plates/PlateLayout.lua", count, "Show", function() if not work.applying then work.gameCount[count] = true end end)
			ns.TimedHook("Plates/PlateLayout.lua", count, "Hide", function() if not work.applying then work.gameCount[count] = false end end)
		end
	end
	work.applying = true
	if cooldown then pcall(cooldown.SetHideCountdownNumbers, cooldown, true) end
	if count then pcall(count.Hide, count) end
	work.applying = false
	if cooldown then work.hidden[cooldown] = count or false end
end
-- Every icon we hid, as the game last had it (a stack count shown only if the game showed it; a countdown
-- hidden only if the game hid it, an aura over 60 s; unknown in a fight: shown, the game's next SetAura sets it).
function ns.plateAuraWork.Restore()
	local work = ns.plateAuraWork
	if next(work.hidden) == nil then return end
	work.applying = true
	for cooldown, count in pairs(work.hidden) do
		work.hidden[cooldown] = nil
		pcall(cooldown.SetHideCountdownNumbers, cooldown, work.gameHide[cooldown] == true)
		if count and work.gameCount[count] then pcall(count.Show, count) end
	end
	work.applying = false
end
ns.plateLayoutWatch = { on = false } -- (below, with the events: Rewatch, Fresh)
local function AuraLook(plate, unitFrame)
	local auras = unitFrame and unitFrame.AurasFrame
	if not auras then return end
	-- (Nothing to do: the numbers shown, crowd control not centered here, and nothing of ours left on any icon or
	-- row. Before anything is made: the icon lists below were made on every plate laid out and every aura
	-- refresh, Debuff numbers and Crowd control Center at their defaults too; turning in Stormwind the layout
	-- loop made 180 KB a second, run qfb78 2026-12-02.)
	local numbersShown, crowdCentered = AuraNumbersShown(plate), CrowdCentered(plate, unitFrame)
	if numbersShown and not centered[auras] and next(grown) == nil and not crowdCentered then
		return
	end
	local work = ns.plateAuraWork
	local debuffs, crowd = auras.DebuffListFrame, auras.CrowdControlListFrame
	local debuffIcons, crowdIcons = ShownIcons(work.debuffs, debuffs), ShownIcons(work.crowd, crowd)
	-- (The game's pool hands an icon to any list: one grown as crowd control back to its size elsewhere.)
	if next(grown) ~= nil then
		local crowdNow = work.crowdNow
		for kid in pairs(crowdNow) do crowdNow[kid] = nil end
		for i = 1, #crowdIcons do crowdNow[crowdIcons[i]] = true end
		for i = 1, #debuffIcons do
			local kid = debuffIcons[i]
			if grown[kid] and not crowdNow[kid] then Grow(kid, 0) end
		end
		local buffIcons = ShownIcons(work.buffs, auras.BuffListFrame)
		for i = 1, #buffIcons do
			local kid = buffIcons[i]
			if grown[kid] and not crowdNow[kid] then Grow(kid, 0) end
		end
		for kid in pairs(crowdNow) do crowdNow[kid] = nil end
	end
	-- The numbers: hidden on each icon shown; the game's own SetAura puts them back at its next refresh (so
	-- every refresh, not only an icon's aura changing: C calls, nothing made).
	if not numbersShown then
		for i = 1, #debuffIcons + #crowdIcons do
			local kid = debuffIcons[i] or crowdIcons[i - #debuffIcons]
			local cooldown = kid.Cooldown
			work.Hide(cooldown and cooldown.SetHideCountdownNumbers and cooldown or nil, kid.CountFrame and kid.CountFrame.Count)
		end
	end
	-- Crowd control in the middle of the debuffs, bigger.
	local okD, debuffsUp = false, nil
	if crowdCentered and #crowdIcons > 0 and debuffs and debuffs.IsShown then okD, debuffsUp = pcall(debuffs.IsShown, debuffs) end
	if okD and debuffsUp == true then
		-- (In the game's order, layoutIndex: both lists sorted in place, by insertion, no comparator made.)
		for pass = 1, 2 do
			local list = pass == 1 and debuffIcons or crowdIcons
			for i = 2, #list do
				local kid = list[i]
				local at, j = kid.layoutIndex or 0, i - 1
				while j > 0 and (list[j].layoutIndex or 0) > at do
					list[j + 1] = list[j]
					j = j - 1
				end
				list[j + 1] = kid
			end
		end
		local base = tonumber(auras.auraItemScale) or 1
		local item = 25 -- (the game's icon, NamePlateConstants.AURA_ITEM_HEIGHT, in the icon's units)
		local by = item * (CROWD_CENTER_SCALE - 1) / 2 -- (each side, the icon's units)
		local nD, nC = #debuffIcons, #crowdIcons
		local half = math.floor(nD / 2)
		-- (One row, half the debuffs, the crowd control grown by by, the rest. In the icons' units (the game's
		-- scale, base, on every one): each as wide as it's drawn, a gap between.)
		local gap = AURA_GAP / base
		local x = -((nD + nC) * (item + gap) - gap + nC * 2 * by) / 2
		for i = 1, nD + nC do
			local kid, out
			if i <= half then
				kid, out = debuffIcons[i], 0
			elseif i <= half + nC then
				kid, out = crowdIcons[i - half], by
			else
				kid, out = debuffIcons[i - nC], 0
			end
			Grow(kid, out)
			-- (The frame in from what's drawn by its grown edge; bottoms level with the debuffs'.)
			if pcall(kid.ClearAllPoints, kid) then
				pcall(kid.SetPoint, kid, "BOTTOMLEFT", debuffs, "BOTTOM", x + out, out)
			end
			x = x + item + 2 * out + gap
		end
		local fresh = not centered[auras]
		centered[auras] = true
		if fresh and ns.RangePlateCrowd then ns.RangePlateCrowd(auras) end
	else
		for i = 1, #crowdIcons do
			local kid = crowdIcons[i]
			if grown[kid] then Grow(kid, 0) end
		end
		if centered[auras] then
			-- (Back to the game's places: its own next refresh on a plate (laying a real plate's list out from
			-- here would measure it tainted, as above); the previews' copies at once.)
			centered[auras] = nil
			if ns.RangePlateCrowd then ns.RangePlateCrowd(auras) end
			if plate and plate.gameCopy then
				if debuffs and debuffs.Layout then pcall(debuffs.Layout, debuffs) end
				if crowd and crowd.Layout then pcall(crowd.Layout, crowd) end
			end
		end
	end
end
-- How high crowd control stands in the debuffs' row while it's centered there, in the row's units; nil: none there
-- (Range Vision's marks go over it, Visions/RangeMarks.lua).
function ns.PlateCrowdHeight(auras)
	return centered[auras] and 25 * CROWD_CENTER_SCALE * (tonumber(auras.auraItemScale) or 1) or nil
end
-- (On but unchanged costs nothing, the user 2026-12-03; Core.lua's ns.SettingsGate: a plate's list
-- refreshes hooked only while Debuff numbers is off or a layout in use centers crowd control, the
-- previews' copies always. Before: every plate's, with Style off too. Kept on ns.plateAuraWork: this
-- chunk is at Lua's 200-local cap.)
-- (No Core.lua: some offline tests load this file alone. Then asked each time.)
ns.plateAuraWork.numbersOff, ns.plateAuraWork.numbersAgain = (ns.SettingsGate or function(compute)
	return compute, function() end
end)(function() return not AuraNumbersShown() or (ns.PlateTypeAny ~= nil and ns.PlateTypeAny("plateAuraNumbers")) end)
function ns.plateAuraWork.Wanted()
	return ns.plateAuraWork.numbersOff() or (Active() and anyCrowdCenter) or false
end
-- [auras] = { plate, unitFrame }: its list refreshes hooked once, the plate it's on now.
local auraHooked = setmetatable({}, { __mode = "k" })
local function HookAuras(plate, unitFrame)
	local auras = unitFrame and unitFrame.AurasFrame
	if not (auras and type(auras.RefreshList) == "function") then return end
	local known = auraHooked[auras]
	if known then
		known.plate, known.unitFrame = plate, unitFrame
		return
	end
	if not (plate and plate.gameCopy) and not ns.plateAuraWork.Wanted() then return end
	known = { plate = plate, unitFrame = unitFrame }
	auraHooked[auras] = known
	-- (Timed: the game refreshes a plate's auras outside our tick. 2026-12-03 /perf.)
	hooksecurefunc(auras, "RefreshList", ns.Profiled("Plate auras refreshed (hook)",
		function() ns.Guard(AuraLook, known.plate, known.unitFrame) end))
end
ns.PlateHookAuras = function(plate, unitFrame)
	HookAuras(plate, unitFrame)
	-- (Neither hooked nor wanted: nothing of ours on its icons, nothing to do.)
	local auras = unitFrame and unitFrame.AurasFrame
	if auras and not auraHooked[auras] and not centered[auras] and next(grown) == nil and not (plate and plate.gameCopy)
		and not ns.plateAuraWork.Wanted() then return end
	ns.Guard(AuraLook, plate, unitFrame)
end
-- (Every plate's auras again: a setting changed. Nameplate Quick's page refresh, and a profile loaded,
-- a theme picked or the settings closed. Wanted now: the plates up hooked first.)
function ns.RefreshPlateAuraLooks()
	ns.FrameKeptDrop()
	ns.plateAuraWork.numbersAgain()
	-- (Some kinds' shown and some hidden: all back, then each plate's own below.)
	if AuraNumbersShown() or ns.plateAuraWork.pictures or (ns.PlateTypeAny and ns.PlateTypeAny("plateAuraNumbers")) then
		ns.plateAuraWork.Restore()
	end
	if ns.plateAuraWork.Wanted() and C_NamePlate and C_NamePlate.GetNamePlates then
		local ok, plates = pcall(C_NamePlate.GetNamePlates)
		for _, plate in ipairs(ok and type(plates) == "table" and plates or {}) do
			if plate.UnitFrame then HookAuras(plate, plate.UnitFrame) end
		end
	end
	for _, known in pairs(auraHooked) do ns.Guard(AuraLook, known.plate, known.unitFrame) end
	if ns.plateLayoutWatch.Rewatch then ns.plateLayoutWatch.Rewatch() end
end
if ns.Listen then ns.Listen("SETTINGS_CHANGED", function() ns.RefreshPlateAuraLooks() end) end
ns.PlateAuraLook = AuraLook

-- What a part hangs on, as the game (or the layout) has it: a part's key,
-- "plate", or nil when it can't be told.
function ns.PlateLayoutHangsOn(plate, key)
	local unitFrame = plate and plate.UnitFrame
	local part = PART_BY_KEY[key]
	if not (unitFrame and part) then return nil end
	local frame = Field(unitFrame, part.path)
	local t = frame and track[frame]
	local anchors = t and t.anchors or (frame and ReadAnchors(frame))
	local rel = anchors and anchors[1] and anchors[1][2]
	if not rel then return nil end
	if rel == unitFrame or rel == unitFrame:GetParent() then return "plate" end
	for _, other in ipairs(PARTS) do
		if Field(unitFrame, other.path) == rel then return other.key end
	end
	-- (On a piece of another part: the health bar's own bar, the cast bar's container.)
	for _, other in ipairs(PARTS) do
		local owner = Field(unitFrame, other.path)
		local walk, steps = rel, 0
		while type(walk) == "table" and walk.GetParent and steps < 4 do
			if walk == owner then return other.key end
			walk, steps = walk:GetParent(), steps + 1
		end
	end
	return nil
end

-- Whether hanging part on target would loop (for the page's list).
function ns.PlateLayoutWouldLoop(plate, key, to)
	local unitFrame = plate and plate.UnitFrame
	local part = PART_BY_KEY[key]
	if not (unitFrame and part) or to == "plate" then return false end
	local frame, target = Field(unitFrame, part.path), HangTarget(unitFrame, to)
	if not (frame and target) then return true end
	return Loops(frame, target, unitFrame)
end

-- Each part's extents off the unit's middle on the measuring copy, with the
-- layout on and no center shift: { parts = { [key] = { left, right } } }.
-- (Cached per layout until it changes.)
Extents = function(layout, noLevel)
	if not ns.plateLayoutWatch.on then ns.plateLayoutWatch.Fresh() end -- (plate CVars unheard: see Recipe)
	local byLevel = extentsCache[layout]
	local cached = byLevel and byLevel[noLevel and "noLevel" or "level"]
	if cached and cached.version == version then return cached end
	local plate = MeasurePlate()
	if not plate then return nil end
	Recipe() -- (read before the layout touches the copy)
	local copy = plate.gameCopy
	plate:Show()
	ns.SetGamePlateUnit(plate, "hostile", "Defias Bandit")
	ns.SetGamePlateLevel(plate, not noLevel)
	ns.SetGamePlateStates(plate, { casting = true, marker = true, debuffs = true, buffs = true, crowd = true, quest = true })
	ApplyPlateLayout(plate, layout, true)
	local scaleOf = copy:GetEffectiveScale()
	local okC, center = pcall(copy.GetCenter, copy)
	if not (okC and type(center) == "number") then
		plate:Hide()
		return nil
	end
	center = center * scaleOf
	local made = { version = version, parts = {} }
	for _, part in ipairs(PARTS) do
		local frame = Field(copy, part.path)
		-- (Only what the game draws with every state on: the elite mark hidden
		-- under a marker isn't counted. In-game run qb095, 2026-11-25: counted,
		-- it pushed a plain plate 23 right.)
		local okV, visible = pcall(function() return frame and frame.IsVisible and frame:IsVisible() end)
		if frame and frame.GetLeft and okV and visible then
			local ok, left, right, eff = pcall(function()
				return frame:GetLeft(), frame:GetRight(), frame:GetEffectiveScale()
			end)
			if ok and type(left) == "number" and type(right) == "number" and right > left then
				made.parts[part.key] = { (left * eff - center) / scaleOf, (right * eff - center) / scaleOf }
			end
		end
	end
	plate:Hide()
	byLevel = extentsCache[layout] or {}
	byLevel[noLevel and "noLevel" or "level"] = made
	extentsCache[layout] = byLevel
	return made
end
ns.PlateLayoutExtents = function(layout) return layout and Extents(layout) or nil end

-- ---------------------------------------------------------------------------
-- Live plates: put on as they come, again after the game lays one out, and
-- all of them when the layout changes.
local function AllPlates(fn)
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	if not ok or type(plates) ~= "table" then return end
	for _, plate in ipairs(plates) do fn(plate) end
end

-- The plates the game laid out again since the last frame, put right: a feature
-- loop (Diagnostics.lua) wanted only while one waits, so with none it has no
-- OnUpdate at all. Its wanted() also asks, once a second with every feature
-- loop's, whether a switch over the page changed elsewhere (Style, Nameplate
-- Style): the plates put back or laid out again then. (The gating audit,
-- 2026-11-25: an OnUpdate of its own and a ticker ran with every switch off.)
local function FlushDirty()
	local list = dirty
	dirty, dirtySpare = dirtySpare, list
	for plate in pairs(list) do
		ApplyPlate(plate)
		-- (A preview's copy: its page draws its guides again.)
		if plate.onLayoutDirty then plate.onLayoutDirty() end
	end
	for plate in pairs(list) do list[plate] = nil end
	if ns.WakeFeatureLoop then ns.WakeFeatureLoop(driver) end -- (nothing waiting: off at once)
end
local switchWas
ns.FeatureLoop(driver, FlushDirty, function()
	-- (The page's switches, and Style's own: a hidden level box's crowd control put back
	-- with Style off too. Gating run 2, 2026-11-25.)
	-- (Audit 2026-11-25: asked with no plate hooked too. Only while one was, a layout saved
	-- with a switch off at the first plate stayed off once the switch came on, till a
	-- loading screen or a change on the page. Two switch reads a second: nothing per frame.)
	local on = (SwitchOn() and "layout" or "") .. (ns.StyleOnKept() and "+style" or "")
	if switchWas ~= nil and on ~= switchWas and ns.PlateLayoutChanged then
		switchWas = on
		ns.PlateLayoutChanged()
	end
	switchWas = on
	return next(dirty) ~= nil
end)

-- After any change on the page (or a profile loaded): every plate again.
-- A kind's own layout, since the one page (2026-12-24): still a whole layout of its own (own = true, read
-- as before), with mine = { ["part.field"] = true } saying which of its fields are its own; the rest
-- follow All plates' as they change. One from before has none: worked out at its first edit, from what
-- differs from All plates', so the picture stays.
do
	local function Copy(value)
		if type(value) ~= "table" then return value end
		local made = {}
		for key, each in pairs(value) do made[key] = Copy(each) end
		return made
	end
	local function Field(layout, id, value, set)
		local key, field = id:match("^(.-)%.(.+)$")
		local at = layout
		if key ~= "" then at = ns.PlateLayoutPart(layout, key, set and value ~= nil) end
		if set then
			if at then at[field] = value end
			return
		end
		return at and at[field]
	end
	local OWN = { own = true, started = true, mine = true, parts = true }
	-- Its own fields' list, made if it has none yet.
	function ns.PlateLayoutMine(layout)
		if type(layout.mine) == "table" then return layout.mine end
		local all, mine = ns.PlateLayoutGet("all") or { parts = {} }, {}
		for _, pair in ipairs({ { layout, all }, { all, layout } }) do
			for field, value in pairs(pair[1]) do
				if not OWN[field] and pair[2][field] ~= value then mine["." .. field] = true end
			end
			for key, part in pairs(type(pair[1].parts) == "table" and pair[1].parts or {}) do
				local other = ns.PlateLayoutPart(pair[2], key)
				for field, value in pairs(type(part) == "table" and part or {}) do
					if (other and other[field]) ~= value then mine[key .. "." .. field] = true end
				end
			end
		end
		layout.mine = mine
		return mine
	end
	-- A kind's field, "part.field" (".center" its own): set, its own while it differs from All plates'.
	-- Nothing left of its own: no layout of its own.
	function ns.PlateLayoutSetOwn(kind, id, value)
		local data = ns.PlateLayoutData(true)
		local layout = ns.PlateLayoutGet(kind, true)
		if not layout.own then
			layout = Copy(ns.PlateLayoutGet("all")) or {}
			layout.parts = type(layout.parts) == "table" and layout.parts or {}
			layout.own, layout.started, layout.mine = true, true, {}
			data[kind] = layout
		end
		local mine = ns.PlateLayoutMine(layout)
		Field(layout, id, value, true)
		local all = ns.PlateLayoutGet("all")
		mine[id] = (all and Field(all, id)) ~= value and true or nil
		if next(mine) == nil then data[kind] = nil end
	end
	function ns.PlateLayoutIsOwn(kind, id)
		local layout = ns.PlateLayoutGet(kind)
		return layout and layout.own and ns.PlateLayoutMine(layout)[id] or false
	end
	-- All plates' changed: the kinds' other fields after it.
	function ns.PlateLayoutFollow()
		local data = ns.PlateLayoutData()
		if not data then return end
		for _, kind in ipairs(ns.PLATE_LAYOUT_KINDS) do
			local layout = data[kind]
			if type(layout) == "table" and layout.own and type(layout.mine) == "table" then
				local made = Copy(data.all) or {}
				made.parts = type(made.parts) == "table" and made.parts or {}
				for id in pairs(layout.mine) do Field(made, id, Field(layout, id), true) end
				made.own, made.started, made.mine = true, true, layout.mine
				data[kind] = made
			end
		end
	end
end

function ns.PlateLayoutChanged()
	ns.FrameKeptDrop()
	ns.PlateLayoutFollow()
	active = nil
	version = version + 1
	AllPlates(function(plate)
		if Active() or layoutHooked[plate.UnitFrame or false] then ApplyPlate(plate) end
		-- (The class icon, ours: placed again whatever the layout, its spot back with it off.)
		if ns.PlacePlateIcons then ns.PlacePlateIcons(plate) end
	end)
	ns.plateLayoutWatch.Rewatch()
	if ns.RangePlateMoved then ns.RangePlateMoved() end
end

-- (On but unchanged costs nothing, the user 2026-12-03: plates added, plate CVars and loading screens
-- heard only while a layout moves something (Active) or the aura icons' look is wanted; asked again
-- as the layout changes (ns.PlateLayoutChanged), the aura settings refresh and settings bumps. While
-- not heard, a plate style or size changed is caught as the previews next read the recipe (Fresh).
-- On ns: this chunk is at Lua's 200-local cap.)
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
local WATCHED = { "NAME_PLATE_UNIT_ADDED", "CVAR_UPDATE", "PLAYER_ENTERING_WORLD" }
-- (The plate CVars the recipe was read under, while unheard: changed, the recipe and measures go.)
function ns.plateLayoutWatch.Fresh()
	local watch = ns.plateLayoutWatch
	if watch.on then return end
	local okS, style = pcall(GetCVar, "nameplateStyle")
	local okZ, size = pcall(GetCVar, "nameplateSize")
	local okP, padding = pcall(GetCVar, "nameplateDebuffPadding")
	style, size, padding = okS and style or nil, okZ and size or nil, okP and padding or nil
	if style == watch.style and size == watch.size and padding == watch.padding then return end
	watch.style, watch.size, watch.padding = style, size, padding
	if recipe or measurePlate then
		recipe, measurePlate = nil, nil
		version = version + 1
	end
end
function ns.plateLayoutWatch.Rewatch()
	local watch = ns.plateLayoutWatch
	local want = (Active() or ns.plateAuraWork.Wanted()) and true or false
	if want == watch.on then return end
	if want then watch.Fresh() end -- (what was missed while unheard)
	watch.on = want
	for _, event in ipairs(WATCHED) do
		pcall(want and events.RegisterEvent or events.UnregisterEvent, events, event)
	end
end
events:SetScript("OnEvent", function(self, event, name)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent(event)
		active = nil
		ns.plateLayoutWatch.Rewatch()
		return
	end
	if event == "NAME_PLATE_UNIT_ADDED" then
		if issecretvalue and issecretvalue(name) then return ns.NoteSecretSkip("Plate layout plate events") end
		local plate = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(name)
		-- (Its aura icons' looks with the layout off too: Debuff numbers is Nameplate Style's.)
		if plate and plate.UnitFrame then HookAuras(plate, plate.UnitFrame) end
		if not Active() then return end
		if not plate then return end
		-- (A plate seen before is laid out by its UpdateAnchors hook as the game gives it the unit: done
		-- already this frame, nothing; else marked, the hook or next frame's flush doing it once. A new
		-- plate at once: that apply hooks it.)
		if layoutHooked[plate.UnitFrame or false] then
			-- (Its unit frame's plate is this one now: see HookLayout.)
			local t = track[plate.UnitFrame]
			if t and not (ns.perfOld and ns.perfOld.layoutOwner) then t.plate = plate end
			if appliedAt[plate] ~= GetTime() then Dirty(plate) end
		else
			ApplyPlate(plate)
		end
	elseif event == "CVAR_UPDATE" then
		-- (The plate style, size or debuff padding: the game lays plates out anew; the recipe and
		-- the measures go with it. Padding: the debuff row's anchor, its UpdateAnchors, 2026-12-11.)
		local low = type(name) == "string" and name:lower()
		if low == "nameplatestyle" or low == "nameplatesize" or low == "nameplatedebuffpadding" then
			recipe, measurePlate = nil, nil
			version = version + 1
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		active = nil
	end
end)

-- /cine debug and the tests: what the layout is doing on the real plates (our
-- copies, the page's preview and the balance measure, left out).
function ns.PlateLayoutReport()
	local watched, moved = 0, 0
	-- (Which, by part and how: run q0e69's layoutlive left 3 moved with the switch off, none named.)
	local which = {}
	for frame, t in pairs(track) do
		if t.plate and not t.plate.gameCopy and t.anchors then
			watched = watched + 1
			if t.applied or (t.appliedScale or 1) ~= 1 then
				moved = moved + 1
				local name = "?"
				local unitFrame = t.plate.UnitFrame
				for _, part in ipairs(PARTS) do
					if unitFrame and Field(unitFrame, part.path) == frame then name = part.key end
				end
				which[#which + 1] = name .. "=" .. tostring(t.applied)
			end
		end
	end
	local book = recipe
	local seeded = 0
	for _ in pairs(book or {}) do seeded = seeded + 1 end
	return ("layout %s, %d parts watched, %d moved, recipe %s (%d parts), version %d%s"):format(
		Active() and "on" or "off", watched, moved, book and "read" or "not read", seeded, version,
		#which > 0 and (" (" .. table.concat(which, "; ") .. ")") or "")
end
-- (For Tools/offline/platelayout.lua.)
ns.plateLayoutInner = { spanned = spanned, track = track, Anchor = Anchor, Place = Place, PutBack = PutBack, Seed = Seed,
	Watch = Watch, Flush = FlushDirty, Driver = driver, Waiting = function() return next(dirty) ~= nil end }
end) -- (ns.Module "style")
