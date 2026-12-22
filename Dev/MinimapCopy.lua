-- The dev copy's Minimap Copy page (the Dev hub): can we draw our own copy of
-- the minimap from the game's own minimap tile images, so the real one is
-- free to do the node sweep (NodeSweep.lua moves it under the mouse) while
-- the copy is what people see?
--
-- Test tiles: tries to load the tile under you by every path shape it could
-- have, next to two known answers (a file that's there, one that isn't) so
-- each try gets its own verdict. Everything goes to the saved log
-- ("minimapcopy") and the Cinematic chat tab; the tries show as squares on
-- the page too.
-- Show copy: a live copy (north up, outdoors only) to the left of the real
-- minimap, the same size and zoom, with its own player arrow.
-- Dots (the user, 2026-12-21): while CineMode has the real minimap faded, it's
-- scanned over and over (NodeSweep.lua's whole grid) and each dot heard is
-- marked on the copy, at its place in the world so it moves as you do.
-- /cine debug minimapcopy [show|hide|dots]. Only in CinematicDev.toc.
local _, ns = ...

local TILE = 1600 / 3 -- yards across one map square (and its minimap tile)
local GRID = 32 -- the map's middle square (squares 0-63 each way)
-- The folder each world's tiles are in, by the instance ID GetInstanceInfo gives.
local DIRS = { [0] = "Azeroth", [1] = "Kalimdor", [530] = "Expansion01", [571] = "Northrend" }
local KNOWN_THERE = "Interface\\Icons\\INV_Misc_QuestionMark"
local KNOWN_MISSING = "World\\Minimaps\\NoSuchFolder\\map99_99"
local MISSING_ID = 2147480000 -- (far past any file the game has)
local UPDATE = 0 -- seconds between moves of the copy (every frame: at 1/30 it lagged the real one)

local copy -- the live copy's frame
local pattern -- the path shape that worked (a format: dir, column, row), once tested
local results = {} -- the last test's tries, for the page

local GAP = 4      -- seconds between two passes: the real dots show and the pointer is yours
local MERGE = 18   -- minimap units: heard points this close are one dot
local scanning = false
local dots = {}    -- { n, w } yards, from the last whole pass
local heard = {}   -- the same, one per heard point, of the pass running
local probed = {}  -- every point the pass running tried: { n, w, px, py }
local ring = {}    -- the last whole passes' points: { at =, pts = { { n, w, hit } } }, newest last
local passes = { done = 0, cut = 0, points = 0, dots = 0, held = 0 }
local pingState -- (a dev probe, ns.MinimapCopyPings: nodes pinged and the pulses on the copy)
local RING_COLOR = { ore = { 0.15, 0.45, 1 }, herb = { 0.1, 1, 0.2 }, treasure = { 1, 0.65, 0 }, unknown = { 1, 1, 1 } }
local PING_MEMORY, RING_LIFE = 60, 3 -- seconds: a node gone this long is pinged again; a pulse's life

-- The timeline (the user, 2026-12-22: dots and quest areas vanish for a few seconds while the scan runs):
-- a dev recorder, off unless a test turns it on. Every pass start/end/cut, why none starts, each dot
-- that left a whole pass's list while still in view, who draws the dots (ours or the game's), the
-- minimap fading in or out and each C_Minimap.SetTracking call, each with its time. Nothing here is
-- read by the scan; one table write per event, none per frame while off.
local timeline
local function Mark(text)
	local t = timeline
	if not t then return end
	local now = GetTime()
	t.events[#t.events + 1] = { at = now, text = text, wall = date("%H:%M:%S") }
	if #t.events > 3000 then table.remove(t.events, 1) end
	ns.Log("minimapcopy", ("T+%.1f %s"):format(now - t.start, text))
end

-- Which dots of the old list a new whole pass no longer has (matched by place, as Gather merges), and
-- which are new. Dots keep their age in passes. Returns the lost ones still well inside the view.
function ns.MinimapCopyCompare(old, new, reach, north, west, radius)
	local lost, inView, gained = {}, 0, 0
	for _, dot in ipairs(old) do
		local found
		for _, other in ipairs(new) do
			if (dot.n - other.n) ^ 2 + (dot.w - other.w) ^ 2 <= reach ^ 2 then
				found = other
				break
			end
		end
		if found then
			found.age = (dot.age or 1) + 1
		else
			local away = north and math.sqrt((dot.n - north) ^ 2 + (dot.w - west) ^ 2)
			local inside = away and radius and away < radius * 0.8
			if inside then inView = inView + 1 end
			lost[#lost + 1] = ("%s%.0f yd, seen %d pass(es)"):format(inside and "IN VIEW " or "", away or -1, dot.age or 1)
		end
	end
	for _, other in ipairs(new) do
		if not other.age then
			other.age = 1
			gained = gained + 1
		end
	end
	return lost, inView, gained
end

-- Two small squares in the screen's top left corner for a screen recording (the user, 2026-12-22: a
-- recording read frame by frame beats a picture a second): the first red while a pass has the real
-- minimap, the second blue while Track Quest POIs is off. Only while the timeline is on.
local beacon
local function Beacon(which, on)
	if not beacon then return end
	local square = beacon[which]
	if square.on == on then return end
	square.on = on
	if on then
		square:SetColorTexture(which == "pass" and 1 or 0, 0, which == "pass" and 0 or 1, 1)
	else
		square:SetColorTexture(0, 0, 0, 1)
	end
end

function ns.MinimapCopyTimeline(on)
	if on == nil then return timeline end
	timeline = on and { start = GetTime(), events = {}, passes = 0, cut = 0, dropped = 0, worstGap = 0, startedAt = nil,
		idle = nil, show = nil, faded = nil } or nil
	if timeline and ns.minimapCopyBeacon then
		if not beacon then
			beacon = CreateFrame("Frame", nil, UIParent)
			beacon:SetFrameStrata("TOOLTIP")
			beacon:SetSize(24, 12)
			beacon:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
			beacon.pass = beacon:CreateTexture(nil, "OVERLAY")
			beacon.pass:SetSize(12, 12)
			beacon.pass:SetPoint("LEFT")
			beacon.tracking = beacon:CreateTexture(nil, "OVERLAY")
			beacon.tracking:SetSize(12, 12)
			beacon.tracking:SetPoint("RIGHT")
		end
		beacon.pass.on, beacon.tracking.on = nil, nil
		Beacon("pass", false)
		Beacon("tracking", false)
		beacon:Show()
	elseif beacon then
		beacon:Hide()
	end
	return timeline
end

-- The last seconds of events, as lines (for a log).
function ns.MinimapCopyTimelineTail(seconds)
	local t, lines = timeline, {}
	if not t then return lines end
	local from = GetTime() - seconds
	for _, event in ipairs(t.events) do
		if event.at >= from then lines[#lines + 1] = ("T+%.1f [%s] %s"):format(event.at - t.start, event.wall or "?", event.text) end
	end
	return lines
end

if C_Minimap and C_Minimap.SetTracking then
	pcall(hooksecurefunc, C_Minimap, "SetTracking", function(index, on)
		if not timeline then return end
		if index == 24 then Beacon("tracking", on == false) end
		-- (A burst is the game re-applying its list: whose call the first of it is, once, with the stack.)
		local now = GetTime()
		if now - (timeline.lastTrack or -1) > 0.2 then
			Mark(("C_Minimap.SetTracking(%s, %s) first of a burst, from: %s"):format(tostring(index), tostring(on),
				(debugstack(2, 4, 0) or "?"):gsub("\n", " < ")))
		elseif index ~= 24 then
			timeline.burst = (timeline.burst or 0) + 1
			timeline.lastTrack = now
			return
		else
			Mark(("C_Minimap.SetTracking(%s, %s)"):format(tostring(index), tostring(on)))
		end
		timeline.lastTrack = now
	end)
end

local function Say(text)
	ns.Log("minimapcopy", text)
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		local name = GetChatWindowInfo and GetChatWindowInfo(i)
		local frame = _G["ChatFrame" .. i]
		if type(name) == "string" and not (issecretvalue and issecretvalue(name)) and name:lower() == "cinematic"
				and frame then
			frame:AddMessage("|cffe0b050Minimap copy:|r " .. text)
			return
		end
	end
end

-- Where you are on the map's grid: world folder, column and row as decimals
-- (the whole part is the tile, the rest how far across it), or nil and why.
local function Where()
	local north, west, _, instance = UnitPosition("player")
	if not north or (issecretvalue and (issecretvalue(north) or issecretvalue(west))) then
		return nil, "no position here (instance or secret)"
	end
	local mapInstance = select(8, GetInstanceInfo())
	instance = instance or mapInstance
	local dir = DIRS[instance]
	if not dir then return nil, ("no folder known for instance %s"):format(tostring(instance)) end
	return dir, GRID - west / TILE, GRID - north / TILE, north, west, instance
end

-- One try: sets the texture, reads what the game says back.
local function Try(texture, path)
	local ok, set = pcall(texture.SetTexture, texture, path)
	local id = texture.GetTextureFileID and texture:GetTextureFileID()
	local now = texture:GetTexture()
	return { path = path, ok = ok, set = set, id = id, now = now }
end

-- How to name a tile: by path (Forever knows none of these: tested
-- 2026-11-12, kept to see if a client ever does) or by file ID from
-- MinimapTiles.lua (column then row; the swapped one in case it's the
-- other way round).
local SHAPES = {
	{ "file ID", false, id = true },
	{ "file ID, column and row swapped", true, id = true },
	{ "World\\Minimaps\\%s\\map%d_%02d", false },
	{ "World\\Minimaps\\%s\\map%d_%d", false },
}

local function PathFor(shape, dir, col, row)
	if shape[2] then col, row = row, col end
	if shape.id then
		local world = ns.minimapTiles and ns.minimapTiles[dir]
		return world and world[col] and world[col][row]
	end
	return shape[1]:format(dir, col, row)
end

-- How a try reads next to the two known answers: "loaded", "missing" or
-- "can't tell" (when the known file and the missing one read the same).
local function Verdict(try, there, missing, missingID)
	if type(try.path) == "number" then
		-- (A made-up file ID read back as itself: the game echoes IDs, so no telling.)
		if missingID.id == missingID.path then return "can't tell" end
		return type(try.id) == "number" and try.id > 0 and "loaded" or "missing"
	end
	local function Sign(t) return tostring(t.set) .. "/" .. tostring(t.id) end
	if Sign(there) == Sign(missing) then return "can't tell" end
	if Sign(try) == Sign(missing) then return "missing" end
	if type(try.id) == "number" and try.id > 0 then return "loaded" end
	return Sign(try) == Sign(there) and "loaded" or "can't tell"
end

local scratch -- a hidden texture for tries
function ns.MinimapCopyTest()
	scratch = scratch or UIParent:CreateTexture()
	scratch:Hide()
	wipe(results)
	local dir, gx, gy, north, west, instance = Where()
	Say(("test: client %s, instance %s, indoors %s, rotate minimap %s, view radius %s"):format(
		tostring((select(4, GetBuildInfo()))), tostring(instance or select(8, GetInstanceInfo())),
		tostring(IsIndoors and IsIndoors()), tostring(GetCVar("rotateMinimap")),
		tostring(C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius())))
	local there = Try(scratch, KNOWN_THERE)
	local missing = Try(scratch, KNOWN_MISSING)
	local missingID = Try(scratch, MISSING_ID)
	Say(("known file: set %s, file ID %s | missing file: set %s, file ID %s | made-up ID %d: set %s, reads %s"):format(
		tostring(there.set), tostring(there.id), tostring(missing.set), tostring(missing.id), MISSING_ID,
		tostring(missingID.set), tostring(missingID.id)))
	if there.id == missing.id and there.set == missing.set then
		Say("VERDICT: the game answers the same for a file that's there and one that isn't; judge by the squares")
	end
	if not dir then
		Say("VERDICT: can't test here: " .. tostring(gx))
		return results
	end
	local col, row = math.floor(gx), math.floor(gy)
	Say(("you: north %.1f, west %.1f -> folder %s, tile column %d row %d (%.2f, %.2f across)"):format(
		north, west, dir, col, row, gx - col, gy - row))
	if not (ns.minimapTiles and ns.minimapTiles[dir]) then
		Say(("no file ID table for %s yet (MinimapTiles.lua; Tools/minimap-tiles makes one)"):format(dir))
	end
	pattern = nil
	local guess
	for i, shape in ipairs(SHAPES) do
		local path = PathFor(shape, dir, col, row)
		local try = path and Try(scratch, path) or { verdict = "no entry" }
		if path then try.verdict = Verdict(try, there, missing, missingID) end
		try.shape = shape
		results[i] = try
		Say(("%d. %s (%s): set %s, file ID %s -> %s"):format(i, shape.id and shape[1] or tostring(path),
			tostring(path), tostring(try.set), tostring(try.id), try.verdict:upper()))
		if try.verdict == "loaded" and not pattern then pattern = shape end
		-- (Forever reads any file ID back as itself, so an ID try can't be told
		-- apart; the first one with an entry is used: column then row showed the
		-- right art, tested 2026-11-12.)
		if try.verdict == "can't tell" and shape.id and not guess then guess = shape end
	end
	pattern = pattern or guess
	if pattern then
		Say(("VERDICT: using %s%s. Show copy draws from it."):format(pattern[1],
			pattern == guess and " (can't be checked: look at its square)" or ", it loads"))
	else
		Say("VERDICT: no tile loaded. Look at the squares on the page: any map art in one?")
	end
	return results
end

-- The live copy ---------------------------------------------------------------

-- Dots --------------------------------------------------------------------------

local function Heard(px, py)
	local north, west = UnitPosition("player")
	local radius = C_Minimap.GetViewRadius()
	if not (north and radius) or (issecretvalue and (issecretvalue(north) or issecretvalue(west))) then return end
	local perUnit = 2 * radius / Minimap:GetWidth()
	heard[#heard + 1] = { n = north + py * perUnit, w = west - px * perUnit, px = px, py = py }
end

-- Every point the sweep tried, heard or not (NodeSweep.lua's hook): the points not heard say where a dot is not.
local function Probed(px, py)
	local north, west = UnitPosition("player")
	local radius = C_Minimap.GetViewRadius()
	if not (north and radius) or (issecretvalue and (issecretvalue(north) or issecretvalue(west))) then return end
	local perUnit = 2 * radius / Minimap:GetWidth()
	probed[#probed + 1] = { n = north + py * perUnit, w = west - px * perUnit, px = px, py = py }
end

-- The grid's shift for this pass: none, half a step both ways, half a step across, half a step up.
local SHIFTS = { { 0, 0 }, { 1, 1 }, { 1, 0 }, { 0, 1 } }
local shiftAt = 0
local function Shift()
	local half = (ns.NodeGridStep and ns.NodeGridStep() or 16) / 2
	local s = SHIFTS[shiftAt % #SHIFTS + 1]
	shiftAt = shiftAt + 1
	return s[1] * half, s[2] * half
end

-- What the sweep made of the point it just heard (NodeSweep.lua's hook, right after Heard): a plain
-- node dot, or a known spot / quest / area / target / one your filters skip. One point can have several
-- lines; any node line makes it a node.
local function Classed(px, py, isNode, text, result)
	local h = heard[#heard]
	if not (h and h.px == px and h.py == py) then return end
	if isNode then
		h.node, h.result = true, h.result or result
	else
		h.text = h.text or text
	end
end

-- Two nodes that touch are heard as one patch, and the 18 unit merge makes them one dot (the user, 2026-12-22:
-- the ores on screen and the dots drawn differ). A dot is heard only within hearRadius of it, so heard points
-- more than two radii apart cannot belong to one dot: the cluster's two farthest points are the two dots' far
-- edges, each dot sits a radius in from its own. No extra reading: the points the pass already heard. (The
-- real feature's Locate reads a fine grid, one point a frame: seconds a cluster, not for this.)
-- radiusYd: a dot's hearing radius in yards. Returns the dots (the same one when it is one).
local function Split(dot, radiusYd)
	local pts = dot.pts
	if not pts or #pts < 2 or #pts > 24 then return { dot } end
	local a, b, far = nil, nil, 0
	for i = 1, #pts - 1 do
		for j = i + 1, #pts do
			local d = (pts[i].n - pts[j].n) ^ 2 + (pts[i].w - pts[j].w) ^ 2
			if d > far then a, b, far = pts[i], pts[j], d end
		end
	end
	far = far ^ 0.5
	if not a or far <= 2 * radiusYd then return { dot } end
	local un, uw = (b.n - a.n) / far, (b.w - a.w) / far
	local out = {}
	for k, from in ipairs({ a, b }) do
		local sign = k == 1 and 1 or -1
		out[k] = { n = from.n + sign * un * radiusYd, w = from.w + sign * uw * radiusYd, count = math.max(1, math.floor(dot.count / 2)),
			node = dot.node, result = dot.result, text = dot.text, split = true }
	end
	return out
end

-- Whether ONE dot can explain what was heard (2026-12-22, the close-nodes plan): a dot is heard within r of
-- itself, so a spot c explains it when every heard point is within r (+ tol) of c and every point tried and NOT
-- heard is farther than r (- tol). No such c: more than one dot is there, for sure.
-- Offline sim (Tools/sim/minimap-pair-sim.py, grid step 16, radius 12-15): one pass tells a pair 16 apart 28-71%
-- of the time; four passes with the grid shifted half a step each tell 12 apart 94-100% and 9 apart 53-95%, a lone
-- dot never. Two on one spot can't be told apart.
-- heard, quiet: lists of { x =, y = } in one unit; r, tol, cell (the search's spacing) in that unit. The spots
-- tried: a grid around the heard points' middle (about 250 at cell 2, times the points). want: the middle of the
-- spots that fit comes back too (ok, x, y).
local function OneDisc(heard, quiet, r, tol, cell, want)
	if not heard or #heard == 0 then return true end
	cell = cell or 1
	local mx, my = 0, 0
	for _, p in ipairs(heard) do mx, my = mx + p.x, my + p.y end
	mx, my = mx / #heard, my / #heard
	local within, beyond = (r + tol) ^ 2, math.max(0, r - tol) ^ 2
	local sx, sy, n = 0, 0, 0
	local cx = mx - r
	while cx <= mx + r do
		local cy = my - r
		while cy <= my + r do
			local ok = true
			for _, p in ipairs(heard) do
				if (p.x - cx) ^ 2 + (p.y - cy) ^ 2 > within then ok = false break end
			end
			if ok then
				for _, p in ipairs(quiet or {}) do
					if (p.x - cx) ^ 2 + (p.y - cy) ^ 2 < beyond then ok = false break end
				end
			end
			if ok then
				if not want then return true end
				sx, sy, n = sx + cx, sy + cy, n + 1
			end
			cy = cy + cell
		end
		cx = cx + cell
	end
	if n > 0 then return true, sx / n, sy / n end
	return false
end
ns.MinimapCopyOneDisc = OneDisc

local function Middle(list)
	local x, y = 0, 0
	for _, p in ipairs(list) do x, y = x + p.x, y + p.y end
	return x / #list, y / #list
end

-- Where the dots are that explain what was heard: one when one fits, else the fewest discs that cover every heard
-- point and sit clear of every quiet one (greedy: the spot covering the most points still uncovered, up to four),
-- each then moved to the middle of the spots its own points allow. Returns { { x =, y = } ... }.
local MOST_DOTS = 4
local function Centers(heard, quiet, r, tol, cell)
	local ok, cx, cy = OneDisc(heard, quiet, r, tol, cell, true)
	if ok then return { { x = cx, y = cy } } end
	local within, beyond = (r + tol) ^ 2, math.max(0, r - tol) ^ 2
	local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in ipairs(heard) do
		x0, x1, y0, y1 = math.min(x0, p.x), math.max(x1, p.x), math.min(y0, p.y), math.max(y1, p.y)
	end
	local near = {}
	for _, q in ipairs(quiet or {}) do
		if q.x > x0 - 2 * r and q.x < x1 + 2 * r and q.y > y0 - 2 * r and q.y < y1 + 2 * r then near[#near + 1] = q end
	end
	-- Spots clear of the quiet points, each with the heard points it covers.
	local spots = {}
	local sx = x0 - r
	while sx <= x1 + r do
		local sy = y0 - r
		while sy <= y1 + r do
			local clear = true
			for _, q in ipairs(near) do
				if (q.x - sx) ^ 2 + (q.y - sy) ^ 2 < beyond then clear = false break end
			end
			if clear then
				local covers = {}
				for i, p in ipairs(heard) do
					if (p.x - sx) ^ 2 + (p.y - sy) ^ 2 <= within then covers[#covers + 1] = i end
				end
				if #covers > 0 then spots[#spots + 1] = { x = sx, y = sy, covers = covers } end
			end
			sy = sy + cell
		end
		sx = sx + cell
	end
	local left, owner, picked = #heard, {}, {}
	while left > 0 and #picked < MOST_DOTS do
		local best, bestCount = nil, 0
		for _, spot in ipairs(spots) do
			local count = 0
			for _, i in ipairs(spot.covers) do if not owner[i] then count = count + 1 end end
			if count > bestCount then best, bestCount = spot, count end
		end
		if not best then break end
		picked[#picked + 1] = best
		for _, i in ipairs(best.covers) do
			if not owner[i] then owner[i], left = #picked, left - 1 end
		end
	end
	if #picked == 0 then
		local mx, my = Middle(heard)
		return { { x = mx, y = my } }
	end
	-- Every point to its nearest pick, each pick moved to the middle of the spots its own points fit.
	local groups = {}
	for i, p in ipairs(heard) do
		local at, far = 1, math.huge
		for k, spot in ipairs(picked) do
			local d = (p.x - spot.x) ^ 2 + (p.y - spot.y) ^ 2
			if d < far then at, far = k, d end
		end
		groups[at] = groups[at] or {}
		groups[at][#groups[at] + 1] = p
		owner[i] = at
	end
	local out = {}
	for k, spot in ipairs(picked) do
		local group = groups[k]
		if group then
			local fits, fx, fy = OneDisc(group, near, r, tol, cell, true)
			if fits then out[#out + 1] = { x = fx, y = fy } else out[#out + 1] = { x = spot.x, y = spot.y } end
		end
	end
	return out
end
ns.MinimapCopyCenters = Centers

-- The last four whole passes' points, in yards from the map's middle: every point tried, heard as a node or not.
-- The grid moves half a step between passes (Shift), so four of them read a grid half as coarse. Dots stand
-- still in the world, so older points still say where a dot is heard and is not.
local RING_PASSES, RING_SECONDS = 4, 25
local lastFit, lastFitMs = {}, 0
local function PushRing(now)
	local pts = {}
	for _, p in ipairs(probed) do
		local hit = false
		for _, h in ipairs(heard) do
			if h.px == p.px and h.py == p.py then hit = h.node == true break end
		end
		pts[#pts + 1] = { n = p.n, w = p.w, hit = hit }
	end
	ring[#ring + 1] = { at = now, pts = pts }
	while #ring > RING_PASSES or (ring[1] and now - ring[1].at > RING_SECONDS) do table.remove(ring, 1) end
end

-- The dots the ring says there are, in place of the merged ones (see OneDisc): the heard points of all the passes are
-- cut into clusters (points within two radii of each other, one after another), and a cluster that one dot can't
-- explain becomes the fewest dots that can. A merged dot it covers is replaced; the others stay as they were.
-- (A cluster is not read when no point of the pass just now is in it: that dot may be gone. Nor past MOST_HEARD points.)
-- r and the rest in yards. Returns the dots and how many clusters were split.
local MOST_HEARD, MOST_ALL = 40, 240
local function Resolve(found, r, perUnit)
	local all, quiet = {}, {}
	for k, pass in ipairs(ring) do
		for _, p in ipairs(pass.pts) do
			if p.hit then all[#all + 1] = { x = p.n, y = p.w, now = k == #ring }
			else quiet[#quiet + 1] = { x = p.n, y = p.w } end
		end
	end
	if #all < 2 or #all > MOST_ALL then return found, 0 end
	local link = (2 * r + 2 * perUnit) ^ 2
	local owner, clusters = {}, {}
	for i = 1, #all do
		if not owner[i] then
			local list, queue, at = {}, { i }, 1
			clusters[#clusters + 1] = list
			owner[i] = #clusters
			while at <= #queue do
				local a = all[queue[at]]
				at = at + 1
				list[#list + 1] = a
				for j, b in ipairs(all) do
					if not owner[j] and (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 <= link then
						owner[j] = #clusters
						queue[#queue + 1] = j
					end
				end
			end
		end
	end
	local replaced, extra, split = {}, {}, 0
	for _, list in ipairs(clusters) do
		local fresh = false
		for _, p in ipairs(list) do if p.now then fresh = true break end end
		if fresh and #list >= 2 and #list <= MOST_HEARD then
			local centers = Centers(list, quiet, r, 2 * perUnit, 2 * perUnit)
			local text = {}
			for _, p in ipairs(list) do
				if #text < 24 then text[#text + 1] = ("%.0f,%.0f"):format(p.x / perUnit, p.y / perUnit) end
			end
			lastFit[#lastFit + 1] = ("%d heard (units north,west of the map's middle: %s), %d quiet in all, %d dot(s) fit"):format(
				#list, table.concat(text, " "), #quiet, #centers)
			if #centers > 1 then
				split = split + 1
				local node, result, txt, count = nil, nil, nil, 0
				for k, dot in ipairs(found) do
					-- (Only the node dots: a quest dot beside them stays as it was.)
					for _, p in ipairs(dot.node and list or {}) do
						if (p.x - dot.n) ^ 2 + (p.y - dot.w) ^ 2 <= (r + 2 * perUnit) ^ 2 then
							replaced[k] = true
							node, result, txt = node or dot.node, result or dot.result, txt or dot.text
							count = count + dot.count
							break
						end
					end
				end
				for _, c in ipairs(centers) do
					extra[#extra + 1] = { n = c.x, w = c.y, count = math.max(1, math.floor(count / #centers)), node = node,
						result = result, text = txt, split = true }
				end
			end
		end
	end
	local out = {}
	for k, dot in ipairs(found) do
		if not replaced[k] then out[#out + 1] = dot end
	end
	for _, dot in ipairs(extra) do out[#out + 1] = dot end
	return out, split
end

local lastSplit = 0 -- (clusters a whole pass split, for the timeline)
local function Gather()
	local reach = MERGE * 2 * C_Minimap.GetViewRadius() / Minimap:GetWidth()
	local found = {}
	for _, point in ipairs(heard) do
		local near
		for _, dot in ipairs(found) do
			if (dot.n - point.n) ^ 2 + (dot.w - point.w) ^ 2 <= reach ^ 2 then near = dot break end
		end
		if near then
			near.node, near.result, near.text = near.node or point.node, near.result or point.result, near.text or point.text
			near.count = near.count + 1
			near.n = near.n + (point.n - near.n) / near.count
			near.w = near.w + (point.w - near.w) / near.count
			near.pts[#near.pts + 1] = point
		else
			found[#found + 1] = { n = point.n, w = point.w, count = 1, node = point.node, result = point.result, text = point.text,
				pts = { point } }
		end
	end
	-- (A dot's radius in yards: minimap units / units a yard.)
	local perUnit = 2 * C_Minimap.GetViewRadius() / Minimap:GetWidth()
	local radiusYd = (ns.NodeHearRadius and ns.NodeHearRadius() or 15) * perUnit
	local at = debugprofilestop()
	PushRing(GetTime())
	wipe(lastFit)
	local out
	out, lastSplit = Resolve(found, radiusYd, perUnit)
	for _, dot in ipairs(out) do dot.pts = nil end
	lastFitMs = debugprofilestop() - at
	return out
end
ns.MinimapCopySplit = Split
-- (Offline checks: a pass's points in, the dots out, the ring kept between calls.)
function ns.MinimapCopyGatherTest(heardList, probedList, clear)
	if clear then wipe(ring) end
	wipe(heard)
	wipe(probed)
	for _, p in ipairs(heardList) do heard[#heard + 1] = p end
	for _, p in ipairs(probedList) do probed[#probed + 1] = p end
	return Gather(), #ring
end

local function FadedNow()
	return (Minimap:GetEffectiveAlpha() or 1) <= 0.01
end

-- Every dot a whole pass heard is looked at, not only the first (the user, 2026-12-21: the real
-- Nearby Dots stops at the first node, holds the minimap up and scans no more till it fades): one
-- not remembered gets one ping, the game's own (Minimap:PingLocation, as NodeSweep.lua's) and/or
-- a pulse of ours on the copy; one still there is seen again and left alone; one gone for
-- PING_MEMORY seconds is new again. With the filter on, only nodes of a kind you tick get one.
local function PingNew(now)
	local p = pingState
	if not p then return end
	local north, west = UnitPosition("player")
	local radius = C_Minimap.GetViewRadius()
	if not (north and radius) or (issecretvalue and (issecretvalue(north) or issecretvalue(west))) then return end
	local width = Minimap:GetWidth()
	local perYard = width / (2 * radius)
	local reach = MERGE * 2 * radius / width
	local nearest, nearestAway
	for _, dot in ipairs(dots) do
		local rec
		for _, known in ipairs(p.records) do
			if (known.n - dot.n) ^ 2 + (known.w - dot.w) ^ 2 <= reach ^ 2 then rec = known break end
		end
		local fresh = not rec or now - rec.seen >= PING_MEMORY
		if not rec then
			rec = {}
			p.records[#p.records + 1] = rec
		end
		rec.n, rec.w, rec.seen = dot.n, dot.w, now
		if fresh then
			p.decided = p.decided + 1
			-- (The sweep's own verdict, its filters the real feature uses: a quest giver's mark, a quest's area,
			-- a known spot, your target's mark or a dot your filters skip is no node. Then your Ping ticks.)
			local kind, ping = "unknown", true
			if p.filter then
				if not dot.node then
					ping = false
					local why = dot.text or "not heard as a node"
					p.dropped[why] = (p.dropped[why] or 0) + 1
					rec.why = why
				else
					local kinds = ns.DotKinds(ns.CURSOR_DOT_NAMES.dot, dot.result)
					for _, k in ipairs({ "ore", "herb", "treasure", "unknown" }) do
						if kinds[k] then kind = k break end
					end
					if not ns.DotPingWanted(kinds) then
						ping = false
						p.unwanted = p.unwanted + 1
						rec.why = "kind " .. kind .. " not ticked"
					end
				end
			end
			rec.kind = kind
			if ping then
				p.pinged = p.pinged + 1
				p.kinds[kind] = (p.kinds[kind] or 0) + 1
				if p.own then p.rings[#p.rings + 1] = { n = dot.n, w = dot.w, at = now, kind = kind } end
				-- (The game draws ONE ring, so it goes on the nearest new node; ours are on all.)
				local away = (dot.n - north) ^ 2 + (dot.w - west) ^ 2
				if not nearestAway or away < nearestAway then nearest, nearestAway = dot, away end
			end
		end
	end
	if nearest and p.game and Minimap.PingLocation then
		ns.nodePingAt = now -- (not a ping of yours for the Minimap page's Pings)
		if pcall(Minimap.PingLocation, Minimap, (west - nearest.w) * perYard, (nearest.n - north) * perYard) then
			p.calls = p.calls + 1
		end
	end
end

-- (nil: off. game, own: which pings to make; filter: only what the sweep calls a node and your Ping ticks
-- allow; starts with nothing remembered.)
function ns.MinimapCopyPings(game, own, filter)
	if game == nil then
		pingState = nil
		return
	end
	pingState = { game = game, own = own, filter = filter, records = {}, rings = {}, decided = 0, calls = 0,
		pinged = 0, unwanted = 0, dropped = {}, kinds = {} }
	return pingState
end

-- What the pointer is on, or nil. A scan takes the world from under your
-- mouse (the NPC and its cursor, run qa9e5), so none starts meanwhile. The
-- unit is asked straight out too: with tooltips off there's none to read.
local function PointingAt()
	if ns.Flag(UnitExists("mouseover")) and not ns.Flag(UnitPlayerControlled("mouseover")) then return "a unit" end
	return ns.CursorOnWorldThing and ns.CursorOnWorldThing()
end

local HOLD_LOOK = 0.5 -- seconds till it's looked at again (and the quiet after you move off)

-- Whether the pointer is on a window (anything but the world and the minimap's own parts), as the
-- sweep's NotReady judges it: such a pass is cut at once.
local function OnWindow()
	local focus = ns.MouseFocus()
	if not focus or focus == WorldFrame then return false end
	for _ = 1, 8 do
		if focus == Minimap then return false end
		focus = focus.GetParent and focus:GetParent()
		if not focus then return true end
	end
	return true
end
ns.MinimapCopyOnWindow = OnWindow

local scanner = CreateFrame("Frame")
scanner:Hide()
local running, startedAt, nextAt = false, 0, 0
function ns.MinimapCopyScan() -- (each frame while scanning; offline checks call it too)
	local _, busy = ns.MinimapSweepBusy()
	if timeline then Beacon("pass", busy and true or false) end
	if busy then return end
	local now = GetTime()
	if running then
		running, nextAt = false, now + GAP
		local _, _, _, why = ns.MinimapSweepLast()
		if why then
			passes.cut = passes.cut + 1
			passes.why = tostring(why)
			if timeline then
				timeline.cut = timeline.cut + 1
				Mark(("pass cut short after %.1f s: %s (the list of %d dot(s) is kept)"):format(now - startedAt, tostring(why), #dots))
			end
		else
			local old = dots
			dots = Gather()
			if timeline then
				local north, west = UnitPosition("player")
				local radius = C_Minimap.GetViewRadius()
				if not (north and radius) or (issecretvalue and (issecretvalue(north) or issecretvalue(west))) then
					north, west = nil, nil
				end
				local reach = MERGE * 2 * radius / Minimap:GetWidth()
				local lost, inView, gained = ns.MinimapCopyCompare(old, dots, reach, north, west, radius)
				timeline.passes, timeline.dropped = timeline.passes + 1, timeline.dropped + inView
				Mark(("pass whole in %.1f s: %d point(s), %d dot(s)%s (+%d, -%d)%s"):format(now - startedAt, #heard, #dots,
					lastSplit > 0 and (" (%d merged cluster(s) split in two)"):format(lastSplit) or "", gained,
					#lost, #lost > 0 and (": " .. table.concat(lost, "; ")) or ""))
				-- (The probe, 2026-12-22: what KINDS the pass heard, against what the real minimap shows. The user's picture has
				-- red rings, a gold arrow and dark nodes; are those heard? Dots with a node line, with only text, with nothing.)
				local nodes, texts, plain, samples = 0, 0, 0, {}
				for _, dot in ipairs(dots) do
					if dot.node then nodes = nodes + 1
					elseif dot.text then
						texts = texts + 1
						local t = dot.text
						if #samples < 6 and type(t) == "string" and not (issecretvalue and issecretvalue(t)) then samples[#samples + 1] = t:sub(1, 30) end
					else plain = plain + 1 end
				end
				-- (The user, 2026-12-22: the ores on the real minimap and the dots drawn differ: overlap? Heard points closer than
				-- MERGE units are ONE dot (Gather). Per dot: how many points it took and the widest two of them, in minimap units
				-- (a dot's footprint is one; a wide one is two nodes merged).)
				local perUnit = Minimap:GetWidth() / (2 * radius)
				local info = {}
				for i, dot in ipairs(dots) do
					local count, wide = 0, 0
					for _, a in ipairs(heard) do
						if (a.n - dot.n) ^ 2 + (a.w - dot.w) ^ 2 <= reach ^ 2 then
							count = count + 1
							for _, b in ipairs(heard) do
								if (b.n - dot.n) ^ 2 + (b.w - dot.w) ^ 2 <= reach ^ 2 then
									local d = math.sqrt((a.n - b.n) ^ 2 + (a.w - b.w) ^ 2) * perUnit
									if d > wide then wide = d end
								end
							end
						end
					end
					info[#info + 1] = ("#%d %d pts, widest %.0f"):format(i, count, wide)
				end
				Mark("  merged dots (points, widest gap in minimap units; merge reach " .. MERGE .. "): " .. table.concat(info, "; "))
				Mark(("  fit: %d pass(es) in the ring, %.2f ms"):format(#ring, lastFitMs))
				for i, line in ipairs(lastFit) do Mark(("  fit %d: %s"):format(i, line)) end
				local shown, names = 0, {}
				for _, child in ipairs({ Minimap:GetChildren() }) do
					if child:IsShown() and (child:GetAlpha() or 0) > 0 then
						shown = shown + 1
						if #names < 8 then names[#names + 1] = tostring(child:GetName() or child:GetObjectType()) end
					end
				end
				Mark(("  heard by kind: %d node, %d text only, %d nothing%s; real minimap has %d visible child frame(s): %s"):format(
					nodes, texts, plain, #samples > 0 and (" (text: " .. table.concat(samples, " | ") .. ")") or "", shown, table.concat(names, ", ")))
			end
			PingNew(now)
			passes.done, passes.points, passes.dots = passes.done + 1, #heard, #dots
			passes.seconds = now - startedAt
		end
		return
	end
	-- (Not while you're turning the camera or the map is up: the pass would only stop.)
	if now < nextAt then return end
	local faded = FadedNow()
	if not faded or IsMouselooking() or IsMouseButtonDown() then
		if timeline then
			local why = not faded and "the minimap is up" or IsMouselooking() and "the camera is turning" or "a mouse button is down"
			if timeline.idle ~= why then
				timeline.idle = why
				Mark("no pass: " .. why)
			end
		end
		return
	end
	if PointingAt() then
		nextAt, passes.held = now + HOLD_LOOK, passes.held + HOLD_LOOK
		if timeline and timeline.idle ~= "pointing" then
			timeline.idle = "pointing"
			Mark("no pass: the pointer is on a unit or world object")
		end
		return
	end
	-- (2026-12-22: a pass the sweep refuses for a window under the pointer was cut after 0.0-0.7 s, and still
	-- turned Track Quest POIs off and on, the game re-applying its whole tracking list twice, every 4 s: the
	-- quest area blinked all the while, run qc94d. Not started then.)
	if OnWindow() then
		nextAt = now + HOLD_LOOK
		if timeline and timeline.idle ~= "window" then
			timeline.idle = "window"
			Mark("no pass: the pointer is on a window (" .. tostring(ns.FrameName(ns.MouseFocus())) .. ")")
		end
		return
	end
	if timeline then
		timeline.idle = nil
		local gap = timeline.startedAt and now - timeline.startedAt
		if gap and gap > timeline.worstGap then timeline.worstGap = gap end
		timeline.startedAt = now
		Mark(("pass starts, %s after the last start; the list holds %d dot(s)"):format(gap and ("%.1f s"):format(gap) or "first",
			#dots))
	end
	wipe(heard)
	wipe(probed)
	running, startedAt = true, now
	ns.StartCursorSweepForTest(true)
end
ns.SetOnUpdate(scanner, ns.MinimapCopyScan)

-- Nearby Dots' own sweep off meanwhile: it would bring the minimap up.
local canSweep = ns.CanCursorSweepMinimap
ns.CanCursorSweepMinimap = function()
	return not scanning and canSweep()
end

-- Kept full size while scanning, so the fade parks it off the screen instead
-- of shrinking it (the sweep refuses a shrunk one). Not ns.minimapStayFullSize:
-- that leaves it in place, where the fade writes the quest blob setters (B75).
local keepFull = ns.KeepMinimapFullSize
ns.KeepMinimapFullSize = function()
	return scanning or keepFull()
end

-- Between passes the real minimap stays in its place, faded, with the game's own
-- dots, arrows and quest areas drawn: they ignore alpha, so they show over the
-- copy (the user, 2026-12-21: "Try it"). No quest blob setter is written then (B75).
local iconsHidden, blobsHidden = ns.SetMinimapIconsHidden, ns.SetMinimapBlobsHidden
ns.SetMinimapIconsHidden = function(hidden)
	return iconsHidden(hidden and not scanning)
end
ns.SetMinimapBlobsHidden = function(hidden, parked)
	if scanning then return blobsHidden(false) end
	return blobsHidden(hidden, parked)
end

local function Apply()
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == Minimap then ns.SetEntryAlpha(entry, entry.alpha or 1) end
	end
end

function ns.MinimapCopyDots(want)
	if want == nil then want = not scanning end
	if want == scanning then return scanning end
	scanning = want
	ns.minimapStayFullSize = want or nil -- (not parked: the game's dots show in place)
	wipe(dots)
	wipe(heard)
	wipe(probed)
	wipe(ring)
	shiftAt = 0
	passes = { done = 0, cut = 0, points = 0, dots = 0, held = 0 }
	pingState = nil
	if timeline then Mark(want and "scan turned on" or "scan turned off") end
	running, nextAt = false, 0
	ns.devSweepHeard = want and Heard or nil
	ns.devSweepProbed = want and Probed or nil
	ns.devSweepShift = want and Shift or nil
	ns.devSweepClass = want and Classed or nil
	if ns.EndCursorSweep then ns.EndCursorSweep("minimap copy dots") end
	if want then ns.CursorSweepLetGo() end
	Apply()
	scanner:SetShown(want)
	ns.MinimapCopyShow(want)
	-- (The quest area is ours too while the copy scans, under the game's own: the game's is off for each pass
	-- (Track Quest POIs) and fades back for about 1.5 s after, run q92a5's recording; ours never goes.)
	if ns.MinimapCopyArea then ns.MinimapCopyArea(want) end
	return scanning
end

function ns.MinimapCopyIsScanning() return scanning and true or false end

function ns.MinimapCopyDotState()
	return passes, dots, copy
end

local function DrawDots(north, west, perYard, size)
	copy.marks = copy.marks or {}
	local used = 0
	-- (Ours only while a pass has the real minimap away: else the game's show.)
	local show = not scanning or ns.MinimapSweepBusy()
	if timeline and timeline.show ~= show then
		timeline.show = show
		Mark(show and ("the copy draws its own %d dot(s): a pass has the real minimap away"):format(#dots)
			or "the copy's dots hidden: the game's own show now")
	end
	for _, dot in ipairs(show and dots or {}) do
		local x, y = (west - dot.w) * perYard, (dot.n - north) * perYard
		if x * x + y * y <= (size / 2) ^ 2 then
			used = used + 1
			local mark = copy.marks[used]
			if not mark then
				mark = copy:CreateTexture(nil, "OVERLAY", nil, 6)
				-- (The game's own gold dot: the second row's first cell of its icon sheet.)
				mark:SetTexture("Interface\\Minimap\\ObjectIcons")
				mark:SetTexCoord(0, 0.125, 0.125, 0.25)
				mark:SetSize(16, 16)
				copy.marks[used] = mark
			end
			mark:ClearAllPoints()
			mark:SetPoint("CENTER", copy, "CENTER", x, y)
			mark:Show()
		end
	end
	for i = used + 1, #copy.marks do copy.marks[i]:Hide() end
end

-- The pulses of ours (a gold disc growing and fading over RING_LIFE) where a node was just pinged.
local function DrawRings(north, west, perYard, size)
	local p = pingState
	copy.ringTex = copy.ringTex or {}
	local used = 0
	if p then
		local now = GetTime()
		for i = #p.rings, 1, -1 do
			if now - p.rings[i].at > RING_LIFE then table.remove(p.rings, i) end
		end
		for _, ring in ipairs(p.rings) do
			local x, y = (west - ring.w) * perYard, (ring.n - north) * perYard
			if x * x + y * y <= (size / 2) ^ 2 then
				used = used + 1
				local tex = copy.ringTex[used]
				if not tex then
					tex = copy:CreateTexture(nil, "OVERLAY", nil, 5)
					tex:SetColorTexture(1, 0.82, 0.1, 1)
					local mask = copy:CreateMaskTexture()
					mask:SetAllPoints(tex)
					mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
					tex:AddMaskTexture(mask)
					copy.ringTex[used] = tex
				end
				local age = (now - ring.at) / RING_LIFE
				local c = RING_COLOR[ring.kind] or RING_COLOR.unknown
				if tex.kind ~= ring.kind then tex.kind = ring.kind tex:SetColorTexture(c[1], c[2], c[3], 1) end
				tex:SetSize(14 + 44 * age, 14 + 44 * age)
				tex:SetAlpha(1 - 0.6 * age)
				tex:ClearAllPoints()
				tex:SetPoint("CENTER", copy, "CENTER", x, y)
				tex:Show()
			end
		end
	end
	for i = used + 1, #copy.ringTex do copy.ringTex[i]:Hide() end
end

-- The quest area drawn by us (the user, 2026-12-21: "Build and queue", a probe): the game's own
-- world map draws one with a QuestPOIFrame (Blizzard_SharedMapDataProviders/QuestBlobDataProvider
-- .xml), the size of the whole zone map and the blob in map places. Here it is the zone's size in
-- the copy's pixels, hung so the player's map position is the middle, like the tiles, and cut to
-- the copy's square (a frame can't take the round mask: the corners show). Whether it can be made
-- on Forever, where it lands and what it costs is what /cine debug copyplay areamine asks.
local function Num(v)
	return type(v) == "number" and not (issecretvalue and issecretvalue(v)) and v or nil
end

-- Looks for our area, to be matched to the game's own minimap area (a pale lavender rim with a soft
-- glow, no fill, seen in the user's recording 2026-12-22) so it can sit under the game's without a
-- double rim. 1 is the world map's (blue fill, hatched ring: not the minimap's). The minimap's own
-- art is set by the engine, not by any Lua we can read: these are the names it is known by.
local AREA_LOOKS = {
	{ "world map", "Interface\\WorldMap\\UI-QuestBlob-Inside", "Interface\\WorldMap\\UI-QuestBlob-Outside", 128, 192, 1 },
	{ "world map border only", nil, "Interface\\WorldMap\\UI-QuestBlob-Outside", 0, 192, 1 },
	{ "minimap ring", nil, "Interface\\Minimap\\UI-QuestBlob-MinimapRing", 0, 255, 1 },
	{ "minimap outside", nil, "Interface\\Minimap\\UI-QuestBlob-Outside", 0, 255, 1 },
	{ "minimap inside + ring", "Interface\\Minimap\\UI-QuestBlob-Inside", "Interface\\Minimap\\UI-QuestBlob-MinimapRing", 40, 255, 1 },
}
function ns.MinimapCopyAreaLooks() return AREA_LOOKS end

function ns.MinimapCopyAreaLook(index)
	local a = copy and copy.area
	local look = AREA_LOOKS[index]
	if not (a and look) then return false end
	a.look = index
	if look[2] then a.frame:SetFillTexture(look[2]) end
	if look[3] then a.frame:SetBorderTexture(look[3]) end
	a.frame:SetFillAlpha(look[4])
	a.frame:SetBorderAlpha(look[5])
	a.frame:SetBorderScalar(look[6])
	a.drawnLook = false -- (drawn again)
	return true, look[1]
end

function ns.MinimapCopyArea(on)
	if not copy then return false, "no copy yet" end
	local a = copy.area
	if on == nil then return a and a.on or false end
	if not on then
		if a then a.on = false a.box:Hide() end
		return true
	end
	if not a then
		local box = CreateFrame("Frame", nil, copy)
		box:SetAllPoints(copy)
		box:SetFrameLevel(copy:GetFrameLevel() + 3)
		box:SetClipsChildren(true)
		local made, frame = pcall(CreateFrame, "QuestPOIFrame", nil, box)
		if not made or not frame then return false, "CreateFrame: " .. tostring(frame) end
		local missing = {}
		for _, method in ipairs({ "SetMapID", "SetFillTexture", "SetBorderTexture", "SetFillAlpha", "SetBorderAlpha",
				"SetBorderScalar", "DrawBlob", "DrawNone" }) do
			if not frame[method] then missing[#missing + 1] = method end
		end
		if #missing > 0 then return false, "no methods: " .. table.concat(missing, ", ") end
		pcall(frame.EnableMouse, frame, false)
		a = { box = box, frame = frame, ms = 0, n = 0, worst = 0 }
		copy.area = a
		ns.MinimapCopyAreaLook(2) -- (runs q73a7, q99cb: 2 is the game's own white-blue glow outline, no fill; 3 (ring) draws nothing, 4 is a black blob; 1 is the same but filled)
	end
	a.on, a.drawnLook = true, false
	a.box:Show()
	return true, "made"
end

-- What it did: why it is not placed, the quest, the sizes, and its cost per frame.
function ns.MinimapCopyAreaState()
	return copy and copy.area
end

-- The game's own area for the real minimap, hidden or not, past the wrapper above (which holds it
-- back while the copy scans): the blank mask and the blob setters, B75. A dev probe only.
function ns.MinimapCopyHideRealBlobs(hidden)
	return blobsHidden(hidden, false)
end

local function PlaceArea(perYard)
	local a = copy.area
	if not (a and a.on) then return end
	local t0 = debugprofilestop()
	local mapID = C_Map.GetBestMapForUnit("player")
	local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
	local x, y
	if pos and pos.GetXY then x, y = pos:GetXY() end
	local w, h
	if mapID then w, h = C_Map.GetMapWorldSize(mapID) end
	x, y, w, h = Num(x), Num(y), Num(w), Num(h)
	if not (x and y and w and h and w > 0 and h > 0) then
		a.why = "no map position or size here"
		a.box:Hide()
		return
	end
	a.why = nil
	a.box:Show()
	local wpx, hpx = w * perYard, h * perYard
	a.frame:SetSize(wpx, hpx)
	a.frame:ClearAllPoints()
	a.frame:SetPoint("TOPLEFT", a.box, "CENTER", -x * wpx, y * hpx)
	-- (Which quests: the game's minimap area was drawn with NO super tracked quest (run q8ccb), so every watched
	-- quest too. Looked at twice a second, not every frame: a table and a string each time.)
	local now = GetTime()
	local wfloor = math.floor(wpx)
	local changed = a.mapID ~= mapID or a.wfloor ~= wfloor or a.look ~= a.drawnLook
	if changed or now >= (a.checkAt or 0) then
		a.checkAt = now + 0.5
		local top = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and Num(C_SuperTrack.GetSuperTrackedQuestID()) or 0
		local ids, text = a.ids or {}, top > 0 and tostring(top) or ""
		wipe(ids)
		if top > 0 then ids[1] = top end
		if C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetQuestIDForQuestWatchIndex then
			for i = 1, C_QuestLog.GetNumQuestWatches() or 0 do
				local id = Num(C_QuestLog.GetQuestIDForQuestWatchIndex(i))
				if id and id > 0 and id ~= top then
					ids[#ids + 1] = id
					text = text .. "," .. id
				end
			end
		end
		if a.only then wipe(ids) ids[1], text = a.only, tostring(a.only) end -- (a test: one quest's area alone)
		a.ids = ids
		if changed or text ~= a.text then
			a.text, a.mapID, a.wfloor, a.drawnLook = text, mapID, wfloor, a.look
			a.quest, a.map, a.w, a.h = top, mapID, w, h
			a.draws = (a.draws or 0) + 1
			a.frame:SetMapID(mapID)
			a.frame:DrawNone()
			for _, id in ipairs(ids) do a.frame:DrawBlob(id, true) end
			a.redrawAt = now + 0.3 -- (the first DrawBlob on a new frame drew nothing, run q0a4e: again after a moment)
		end
	end
	if a.redrawAt and now >= a.redrawAt then
		a.redrawAt = nil
		a.frame:DrawNone()
		for _, id in ipairs(a.ids) do a.frame:DrawBlob(id, true) end
	end
	a.x, a.y = x, y
	local took = debugprofilestop() - t0
	a.ms, a.n, a.worst = a.ms + took, a.n + 1, math.max(a.worst, took)
end

-- The game's ring round the minimap (as MinimapStyle.lua: Forever's and
-- retail's compass, classic clients' border), mirrored onto the copy every
-- frame: its art, color, grey and place next to the minimap, so a Style
-- theme's recolor comes along too.
local RINGS = { "MinimapCompassTexture", "MinimapBorder" }

-- Where a region sits next to the minimap's top left, in the minimap's units.
local function Offsets(region)
	local left, top, right, bottom = region:GetLeft(), region:GetTop(), region:GetRight(), region:GetBottom()
	local mLeft, mTop = Minimap:GetLeft(), Minimap:GetTop()
	if not (left and top and right and bottom and mLeft and mTop) then return nil end
	local k = region:GetEffectiveScale() / Minimap:GetEffectiveScale()
	return left * k - mLeft, top * k - mTop, right * k - mLeft, bottom * k - mTop
end

-- (Returns how far the rings stick out past the minimap's sides.)
local function MirrorRings()
	copy.rings = copy.rings or {}
	local out = 0
	for i, name in ipairs(RINGS) do
		local game = _G[name]
		local ours = copy.rings[i]
		local left, top, right, bottom
		if game and game.IsVisible and game:IsVisible() then left, top, right, bottom = Offsets(game) end
		if left then
			if not ours then
				ours = copy:CreateTexture(nil, "OVERLAY", nil, 7)
				copy.rings[i] = ours
			end
			local atlas = game.GetAtlas and game:GetAtlas()
			if atlas then
				if ours.atlas ~= atlas then ours:SetAtlas(atlas) end
			else
				local file = game:GetTexture()
				if ours.file ~= file then ours:SetTexture(file) end
				ours:SetTexCoord(game:GetTexCoord())
				ours.file = file
			end
			ours.atlas = atlas
			ours:SetVertexColor(game:GetVertexColor())
			ours:SetDesaturated(game:IsDesaturated())
			ours:SetBlendMode(game:GetBlendMode())
			ours:ClearAllPoints()
			ours:SetPoint("TOPLEFT", copy, "TOPLEFT", left, top)
			ours:SetPoint("BOTTOMRIGHT", copy, "TOPLEFT", right, bottom)
			ours:Show()
			out = math.max(out, -left, right - Minimap:GetWidth())
		elseif ours then
			ours:Hide()
		end
	end
	return out
end

-- What the copy's ring is made of, for the test's log.
local function DescribeRings()
	for _, name in ipairs(RINGS) do
		local game = _G[name]
		if not game then
			Say(("ring %s: not on this client"):format(name))
		else
			local left, top, right, bottom = Offsets(game)
			Say(("ring %s: shown %s, alpha %.2f, atlas %s, file %s, color %s, grey %s, layer %s, at %s"):format(name,
				tostring(game:IsVisible()), game:GetAlpha(), tostring(game.GetAtlas and game:GetAtlas()),
				tostring(game:GetTexture()), table.concat({ game:GetVertexColor() }, "/"),
				tostring(game:IsDesaturated()), tostring(game:GetDrawLayer()), left and
				("%.0f, %.0f to %.0f, %.0f (minimap %.0f x %.0f)"):format(left, top, right, bottom, Minimap:GetWidth(),
				Minimap:GetHeight()) or "?"))
		end
	end
end

local function Build()
	copy = CreateFrame("Frame") -- (not UIParent's: CineMode can't hide it)
	copy:SetFrameStrata("HIGH")
	local back = copy:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0, 0, 0, 1)
	local mask = copy:CreateMaskTexture()
	mask:SetAllPoints()
	mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	back:AddMaskTexture(mask)
	copy.tiles = {}
	for i = 1, 9 do
		local tile = copy:CreateTexture(nil, "ARTWORK")
		tile:AddMaskTexture(mask)
		copy.tiles[i] = tile
	end
	copy.arrow = copy:CreateTexture(nil, "OVERLAY")
	copy.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
	copy.arrow:SetSize(32, 32)
	copy.arrow:SetPoint("CENTER")
	copy.note = copy:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	copy.note:SetPoint("TOP", copy, "BOTTOM", 0, -4)
	copy.note:SetText("Copy")
	copy.status = copy:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	copy.status:SetPoint("CENTER")
	copy.status:SetWidth(120)
	local since = 0
	ns.SetOnUpdate(copy, function(_, elapsed)
		since = since + elapsed
		if since < UPDATE then return end
		since = 0
		ns.MinimapCopyUpdate()
	end)
end

function ns.MinimapCopyUpdate()
	if not (copy and copy:IsShown()) then return end
	copy:SetScale(Minimap:GetEffectiveScale())
	local size = Minimap:GetWidth()
	copy:SetSize(size, Minimap:GetHeight())
	copy:ClearAllPoints()
	-- (scales match, so offsets do; both rings' overhang kept clear)
	if scanning then
		-- (In the minimap's own place, under it, so the game's dots draw over
		-- the copy. A pass moves the real one: its place is read between them.)
		local busy = ns.MinimapSweepBusy()
		local left, bottom
		if not busy then left, bottom = Minimap:GetLeft(), Minimap:GetBottom() end
		if left and bottom then copy.place = { left, bottom } end
		-- (Never left without a place: with none it didn't draw at all, run qc53e.)
		if copy.place then
			copy:SetPoint("BOTTOMLEFT", copy.place[1], copy.place[2])
		else
			copy:SetPoint("TOPRIGHT", -30, -40)
		end
		copy.placedBy = copy.place and "the minimap's place" or "the corner"
		copy:SetFrameStrata("BACKGROUND")
		if not busy then MirrorRings() end
		local faded = FadedNow()
		copy:SetAlpha(faded and 1 or 0)
		if timeline and timeline.faded ~= faded then
			timeline.faded = faded
			Mark(faded and "the real minimap is faded (the copy shows)" or "the real minimap is NOT faded (the copy is hidden)")
		end
	else
		copy:SetFrameStrata("HIGH")
		copy:SetAlpha(1)
		copy:SetPoint("TOPRIGHT", Minimap, "TOPLEFT", -12 - 2 * MirrorRings(), 0)
	end
	local dir, gx, gy, north, west = Where()
	local radius = C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()
	local why = not pattern and "no tile path found yet: Test tiles first"
		or not dir and gx or not radius and "no view radius"
		or IsIndoors and IsIndoors() and "indoors: the game draws building maps here, not tiles"
		or GetCVar("rotateMinimap") == "1" and "Rotate Minimap is on: copy is north-up only"
	copy.status:SetText(why or "")
	for _, tile in ipairs(copy.tiles) do tile:SetShown(not why) end
	local facing = GetPlayerFacing()
	copy.arrow:SetShown(facing ~= nil)
	if facing then copy.arrow:SetRotation(facing) end
	if why then
		if copy.marks then for _, mark in ipairs(copy.marks) do mark:Hide() end end
		if copy.area then copy.area.box:Hide() end
		return
	end
	local perYard = size / (2 * radius)
	PlaceArea(perYard)
	DrawRings(north, west, perYard, size)
	local tilePx = TILE * perYard
	local col, row = math.floor(gx), math.floor(gy)
	local i = 0
	for dr = -1, 1 do
		for dc = -1, 1 do
			i = i + 1
			local tile = copy.tiles[i]
			local path = PathFor(pattern, dir, col + dc, row + dr)
			if tile.path ~= path then
				tile:SetTexture(path) -- (nil past the world's edge: no tile there)
				tile.path = path
			end
			tile:SetShown(path ~= nil)
			tile:SetSize(tilePx, tilePx)
			tile:ClearAllPoints()
			tile:SetPoint("TOPLEFT", copy, "CENTER", (col + dc - gx) * tilePx, -(row + dr - gy) * tilePx)
		end
	end
	DrawDots(north, west, perYard, size)
	copy.note:SetShown(not scanning)
end

function ns.MinimapCopyShow(show)
	if show == nil then show = not (copy and copy:IsShown()) end
	if show then
		if not pattern then ns.MinimapCopyTest() end
		if not copy then Build() end
		copy:Show()
		ns.MinimapCopyUpdate()
		Say(pattern and "copy shown left of the minimap" or "copy shown, but no tile path loaded")
		DescribeRings()
	elseif copy then
		copy:Hide()
	end
	return copy and copy:IsShown() or false
end

-- /cine debug minimapcopy [show|hide]
function ns.MinimapCopyCommand(arg)
	if arg == "dots" then ns.Print("minimap copy dots: " .. (ns.MinimapCopyDots() and "on" or "off"))
	elseif arg == "show" then ns.MinimapCopyShow(true)
	elseif arg == "hide" then ns.MinimapCopyShow(false)
	else ns.MinimapCopyTest() end
end

-- The page ---------------------------------------------------------------------

function ns.CreateMinimapCopyPage(kit)
	local canvas, content = kit.CreateScrollPage(true)
	local title = kit.Label(content, "GameFontNormalLarge", "Minimap Copy")
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title, "Testing a copy of the minimap drawn from the game's own tile " ..
		"images, so the real minimap can do the node sweep out of sight while the copy is what you see. " ..
		"Test tiles tries every path a tile could have and logs a verdict for each (saved log, \"minimapcopy\"). " ..
		"Show copy puts a live copy left of the real minimap. /cine debug minimapcopy [show|hide].")
	-- The rest is made on first open (2026-12-03).
	local function MakeBody()
	local test = ns.PanelButton(content)
	test:SetSize(120, 22)
	test:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -10)
	test:SetText("Test tiles")
	local show = ns.PanelButton(content)
	show:SetSize(120, 22)
	show:SetPoint("LEFT", test, "RIGHT", 8, 0)
	local status = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	status:SetPoint("TOPLEFT", test, "BOTTOMLEFT", 0, -10)
	status:SetWidth(560)
	status:SetJustifyH("LEFT")

	local squares = {}
	local function Square(i)
		if squares[i] then return squares[i] end
		local holder = CreateFrame("Frame", nil, content)
		holder:SetSize(96, 120)
		holder:SetPoint("TOPLEFT", status, "BOTTOMLEFT", (i - 1) * 104, -10)
		local edge = holder:CreateTexture(nil, "BACKGROUND")
		edge:SetPoint("TOPLEFT")
		edge:SetSize(96, 96)
		edge:SetColorTexture(0.3, 0.3, 0.3, 1)
		holder.tex = holder:CreateTexture(nil, "ARTWORK")
		holder.tex:SetPoint("TOPLEFT", 2, -2)
		holder.tex:SetSize(92, 92)
		holder.label = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		holder.label:SetPoint("TOP", edge, "BOTTOM", 0, -4)
		holder.label:SetWidth(96)
		squares[i] = holder
		return holder
	end

	local function Refresh()
		show:SetText(copy and copy:IsShown() and "Hide copy" or "Show copy")
		local dir, gx = Where()
		if #results == 0 then
			status:SetText(dir and "Not tested yet." or ("Can't test here: " .. tostring(gx)))
		else
			status:SetText(pattern and ("|cff40ff40Using:|r " .. pattern[1] .. ". Show copy draws from it.") or
				"|cffff4040No tile loaded.|r Any map art in a square below?")
		end
		for i, try in ipairs(results) do
			local square = Square(i)
			square.tex:SetTexture(try.path)
			local color = try.verdict == "loaded" and "|cff40ff40" or try.verdict == "can't tell" and "|cffffd100"
				or "|cffff4040"
			square.label:SetText(("%d. %s%s|r\n|cff999999%s|r"):format(i, color, try.verdict,
				try.shape.id and (try.shape[2] and "ID, swapped" or "file ID") or "path"))
			square:Show()
		end
		for i = #results + 1, #squares do squares[i]:Hide() end
	end
	test:SetScript("OnClick", function()
		ns.MinimapCopyTest()
		Refresh()
	end)
	show:SetScript("OnClick", function()
		ns.MinimapCopyShow()
		Refresh()
	end)
	canvas:SetScript("OnShow", kit.PageShown(Refresh, content))
	end
	ns.LazyPageBody(canvas, "Minimap Copy", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Minimap Copy", "Minimap Copy")
end
