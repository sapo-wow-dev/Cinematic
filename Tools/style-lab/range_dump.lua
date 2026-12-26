-- The Range Vision lab: every look (and each of its arts) played by its own
-- preview code (Visions/RangeLooks.lua's ns.RangeLookPreview, the same draws
-- as the live looks) through scenes over time, 60 frames a second, with the
-- animation groups played (frames.lua). Writes the frames (30 a second, for
-- the player page) and what the motion check found, as JSON, for build.py
-- --range. From the repo root:
--
--   python -I Tools/offline/run.py Tools/style-lab/range_dump.lua <client> <out.json> [only]
--
-- only: a look's variant id or a part of one (beacon, click...): just those.

local F = dofile("Tools/style-lab/frames.lua")
F.playAnimations = true
local client, outPath, only = ...
client, outPath = client or "forever", outPath or "Tools/style-lab/out/range.json"

local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	_G.GetTime = function() return F.now or 0 end
	_G.GetBindingKey = function() return nil end
	rawset(_G, "CreateFontFamily", false)
end)

-- ---------------------------------------------------------------------------
-- The looks: each a preview's look and the settings it's drawn with (on
-- Range Look Style's page, ns.RangeHintLook; and the choice lists, ns.db).
-- ---------------------------------------------------------------------------
local VARIANTS = {}
local function Add(id, name, look, set, db)
	VARIANTS[#VARIANTS + 1] = { id = id, name = name, look = look, set = set or {}, db = db or {} }
end
Add("trail-dots", "Trail: dots", "rangeLookTrail", nil, { rangeLookYou = "trail:dots" })
Add("trail-chevrons", "Trail: chevrons", "rangeLookTrail", nil, { rangeLookYou = "trail:chevrons" })
Add("reticle", "Reticle", "rangeLookReticle")
Add("ripple", "Ripple", "rangeLookRippleYou")
for _, art in ipairs({ "tutorial", "cursor", "waypoint", "pageup", "target" }) do
	Add("march-" .. art, "March: " .. art, "rangeLookMarch", { rangeLookMarchArt = art })
end
for _, art in ipairs({ "select", "swirl", "ping", "glow", "spinner" }) do
	Add("halo-" .. art, "Halo: " .. art, "rangeLookHalo", { rangeLookHaloArt = art })
end
for _, art in ipairs({ "ours", "bold", "ornate", "gold" }) do
	Add("brackets-" .. art, "Brackets: " .. art, "rangeLookBrackets", { rangeLookBracketsArt = art })
end
for _, art in ipairs({ "arrows", "pointers" }) do
	Add("arrows-" .. art, "Arrows: " .. art, "rangeLookArrows", { rangeLookArrowsArt = art })
end
for _, art in ipairs({ "ring", "diamond", "arrow", "circle" }) do
	Add("beacon-" .. art, "Beacon: " .. art, "rangeLookBeacon", { rangeLookBeaconArt = art })
end
-- (The live plate's lift, as Hang works it out: the plate name's height + 3
-- (the preview's name here); it was none before 2026-12-11 and the beacon sat
-- on the name.)
for _, art in ipairs({ "ring", "diamond", "arrow", "circle" }) do
	Add("beacon-" .. art .. "-live", "Beacon: " .. art .. " (live plate)", "rangeLookBeacon", { rangeLookBeaconArt = art })
	VARIANTS[#VARIANTS].lift = "name"
end
-- (The target frame's, 2026-12-12: the small target frame on the stage.)
Add("frame-fade", "Target frame: Faded portrait", "rangeLookFrameFade")
-- (Each of the ring's animations, 2026-12-12.)
for _, anim in ipairs(ns.RangeRingAnims()) do
	Add("frame-ring-" .. anim[1], "Portrait ring: " .. anim[2], "rangeLookFrameRing", { rangeLookFrameRingAnim = anim[1] })
end
Add("vignette", "Vignette", "rangeLookVignette")
Add("letterbox", "Letterbox", "rangeLookLetterbox")
for _, shape in ipairs({ "tracer", "bolt", "lightning" }) do
	Add("click-" .. shape, "Click line: " .. shape, "rangeLookClickLine", nil, { rangeLookClick = shape })
end
Add("click-ring", "Click ring", "rangeLookClickRing")

-- ---------------------------------------------------------------------------
-- The scenes: steps out by time (0: in range), clicks on the plate (seconds),
-- how long, marks for the timeline. Click scenes only for the click looks.
-- ---------------------------------------------------------------------------
local function Steps(list)
	-- list: { { steps, seconds }, ... }, the last held.
	return function(t)
		for _, stage in ipairs(list) do
			if t < stage[2] then return stage[1] end
			t = t - stage[2]
		end
		return list[#list][1]
	end
end
local SCENES = {
	{ id = "walk", name = "Walk in", walk = Steps({ { 3, 1.6 }, { 2, 1.3 }, { 1, 1.3 }, { 0, 2.6 } }), len = 6.8,
		marks = { { 1.6, "2 steps" }, { 2.9, "1 step" }, { 4.2, "in range" } }, arrive = 4.2 },
	{ id = "leave", name = "Leave and come back", walk = Steps({ { 0, 1.0 }, { 1, 2.4 }, { 0, 2.6 } }), len = 6.0,
		marks = { { 1.0, "out (1 step)" }, { 3.4, "in range" } }, arrive = 3.4 },
	-- (The user's log 2026-12-04: at the edge the answer flips in and out
	-- within 0.2 s.)
	{ id = "edge", name = "Flicker at the edge", walk = Steps({ { 1, 1.0 }, { 0, 0.15 }, { 1, 0.15 }, { 0, 0.2 },
		{ 1, 1.0 }, { 0, 2.0 } }), len = 4.5,
		marks = { { 1.0, "in" }, { 1.15, "out" }, { 1.3, "in" }, { 1.5, "out" }, { 2.5, "in" } }, arrive = 2.5 },
	{ id = "click", name = "One click", walk = Steps({ { 2, 9 } }), len = 1.6, clicks = { 0.3 }, clickOnly = true,
		marks = { { 0.3, "click" } } },
	{ id = "clicks", name = "Three quick clicks", walk = Steps({ { 2, 9 } }), len = 2.0, clicks = { 0.3, 0.45, 0.62 },
		clickOnly = true, marks = { { 0.3, "click 1" }, { 0.45, "click 2" }, { 0.62, "click 3" } } },
	{ id = "click-in", name = "Click, then in range", walk = Steps({ { 1, 0.5 }, { 0, 9 } }), len = 1.8,
		clicks = { 0.3 }, clickOnly = true, marks = { { 0.3, "click" }, { 0.5, "in range" } } },
}

local DT = 1 / 60
local KEEP_EVERY = 2 -- (the page's frames: 30 a second)

-- ---------------------------------------------------------------------------
-- Settings: the looks' style page (ns.RangeHintLook) with the variant's own
-- on top, and its choice lists on ns.db.
-- ---------------------------------------------------------------------------
local baseLook = ns.RangeHintLook
local over = {}
ns.RangeHintLook = setmetatable({}, { __index = function(_, key)
	local v = over[key]
	if v ~= nil then return v end
	return baseLook and baseLook[key]
end })
local dbKept = {}
local function Use(variant)
	for k in pairs(over) do over[k] = nil end
	for k, v in pairs(variant.set) do over[k] = v end
	for k, v in pairs(dbKept) do ns.db[k] = v[1] end
	dbKept = {}
	for k, v in pairs(variant.db) do
		dbKept[k] = { ns.db[k] }
		ns.db[k] = v
	end
end

-- ---------------------------------------------------------------------------
-- A stage: the preview, its rig's pieces tagged by name (the check's words).
-- ---------------------------------------------------------------------------
local function TagRig(rig)
	local function Tag(t, name)
		if type(t) ~= "table" or not rawget(t, "_kind") then return end
		if rawget(t, "_labTag") then return end
		t._labTag = name
		local rim = rawget(t, "rim")
		if rim then rim._labTag = name .. ".rim" end
	end
	-- (Down the rig's tables: the click beams' { glow, core }, the second and
	-- third clicks' own pieces in clickMore. A click slot's pieces named as
	-- the first's, "#2" after: clickRing#2, clickBeams[3].core#2.)
	local seen = {}
	local function Walk(t, name, slot, depth)
		if type(t) ~= "table" or seen[t] or depth > 4 then return end
		if rawget(t, "_kind") then
			Tag(t, name .. slot)
			return
		end
		seen[t] = true
		for k, v in pairs(t) do
			if type(v) == "table" then
				if name == "clickMore" and type(k) == "number" then
					Walk(v, "", "#" .. (k + 1), depth + 1)
				elseif type(k) == "number" then
					Walk(v, ("%s[%d]"):format(name, k), slot, depth + 1)
				elseif name == "" then
					Walk(v, tostring(k), slot, depth + 1)
				else
					Walk(v, name .. "." .. tostring(k), slot, depth + 1)
				end
			end
		end
	end
	for key, value in pairs(rig) do
		if type(value) == "table" and key ~= "clickLayer" and key ~= "you" and key ~= "plate" and key ~= "edge"
			and key ~= "halo" and key ~= "haloSpin" then
			Walk(value, key, "", 0)
		end
	end
end
-- (The preview's own: its bar's fill and its name, by what they are.)
local function SceneParts(items)
	local bar, name
	for _, item in ipairs(items) do
		if item.k == "tex" and item.color and math.abs(item.color[1] - 0.77) < 0.01 and math.abs(item.color[2] - 0.16) < 0.01 then
			bar = item
		elseif item.k == "text" and item.text and item.text:find("Gnarlpine") then
			name = item
		end
	end
	return bar, name
end

-- Every OnUpdate under frame (the halo's spin is one), once.
local function Tick(frame, dt)
	local fn = frame._scripts and frame._scripts.OnUpdate
	if fn then pcall(fn, frame, dt) end
	for _, child in ipairs(frame._children or {}) do
		if child._scripts or child._children then Tick(child, dt) end
	end
end

-- ---------------------------------------------------------------------------
-- The motion check, per piece (by id) frame to frame at 60 a second.
-- ---------------------------------------------------------------------------
local SEEN = 0.03
local function Center(item)
	if item.k == "line" then return (item.x1 + item.x2) / 2, (item.y1 + item.y2) / 2 end
	return item.x + item.w / 2, item.y + item.h / 2
end
local function Overlap(a, b)
	local w = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
	local h = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
	if w <= 0 or h <= 0 then return 0, 0, 0 end
	return w * h, w, h
end
local PLATE_TAGS = { beacon = true, ["ends[1]"] = true, ["ends[2]"] = true, ["corners[1]"] = true,
	["corners[2]"] = true, ["corners[3]"] = true, ["corners[4]"] = true }
local function PlateTag(tag)
	if not tag then return false end
	return PLATE_TAGS[(tag:gsub("%.rim$", ""))] == true
end

local function Check(scene, frames, findings)
	local function Find(kind, t, tag, text)
		findings[#findings + 1] = { kind = kind, t = t, tag = tag, text = text }
	end
	-- One finding of a kind per part per moment (0.25 s apart): a part's
	-- pieces (the line's segments, clickBeams[3].core) count as one, the
	-- first one's words kept, how many more said.
	local last, bucket = {}, {}
	-- (clickBeams[3].core#2 -> clickBeams#2: a click slot's own part.)
	local function Part(tag) return (tostring(tag):gsub("%[%w+%]", ""):gsub("%.%a+(#?%d*)$", "%1")) end
	local function Once(kind, t, tag, text)
		local key = kind .. "|" .. Part(tag)
		local b = bucket[key]
		if b then
			b.more = b.more + 1
			return
		end
		bucket[key] = { kind = kind, t = t, tag = tag, text = text, more = 0, key = key }
	end
	local function Flush()
		for key, b in pairs(bucket) do
			local at = last[key]
			if not (at and b.t - at < 0.25) then
				last[key] = b.t
				local text = b.text
				if b.more > 0 then text = ("%s (and %d more pieces of %s)"):format(text, b.more, Part(b.tag)) end
				Find(b.kind, b.t, b.tag, text)
			end
			bucket[key] = nil
		end
	end
	local prev, prev2 = {}, {}
	local speeds = {}
	local overlapMost = {}
	local bar, name
	for f, frame in ipairs(frames) do
		local t = frame.t
		local now = {}
		if not bar then bar, name = SceneParts(frame.items) end
		for _, item in ipairs(frame.items) do
			if item.tag then now[item.id] = item end
		end
		-- Pieces that were up and are gone, or came, in one frame.
		local ids = {}
		for id in pairs(now) do ids[id] = true end
		for id in pairs(prev) do ids[id] = true end
		for id in pairs(ids) do
			local a, b = prev[id], now[id]
			local tag = (a or b).tag
			-- (A rim moves with its core, Pair: its core's finding says it.)
			if tag:find("%.rim$") then id = nil end
			-- (How strong it shows: its alpha and its vertex color's, the
			-- vignette's strength is there; a piece under 2 px across can't pop.)
			local function Shows(item)
				if not item then return 0 end
				return item.a * (item.vc and item.vc[4] or 1)
			end
			local function Tiny(item) return item and item.k ~= "line" and (item.w < 2 or item.h < 2) end
			local aa, ba = Shows(a), Shows(b)
			-- (The scene's first frames: the look starts there, nothing came before.)
			if id and f > 3 and not Tiny(a) and not Tiny(b) and math.abs(ba - aa) > 0.3 and math.max(aa, ba) > SEEN then
				Once("pop", t, tag, ("%s %s in one frame: opacity %.2f to %.2f"):format(tag, ba > aa and "pops in" or "cuts out",
					aa, ba))
			end
			if id and a and b and aa > SEEN and ba > SEEN then
				local ax, ay = Center(a)
				local bx, by = Center(b)
				local d = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
				local s = speeds[id] or 0
				if d > 6 and d > 4 * s + 2 then
					Once("jump", t, tag, ("%s jumps %.0f px in one frame (moving %.1f px a frame before)"):format(tag, d, s))
				end
				speeds[id] = s * 0.6 + d * 0.4
				if b.k ~= "line" and a.k ~= "line" then
					local gw, gh = b.w / math.max(0.5, a.w), b.h / math.max(0.5, a.h)
					local grow = math.max(gw, 1 / math.max(0.01, gw), gh, 1 / math.max(0.01, gh))
					if grow > 1.2 and math.max(math.abs(b.w - a.w), math.abs(b.h - a.h)) > 3 then
						Once("size", t, tag, ("%s changes size in one frame: %.0fx%.0f to %.0fx%.0f"):format(tag, a.w, a.h, b.w, b.h))
					end
					local ta, tb = (a.turn or 0) + (a.rot or 0), (b.turn or 0) + (b.rot or 0)
					local dTurn = math.abs(tb - ta) % (2 * math.pi)
					dTurn = math.min(dTurn, 2 * math.pi - dTurn)
					if dTurn > math.rad(25) then
						Once("turn", t, tag, ("%s turns %.0f degrees in one frame"):format(tag, math.deg(dTurn)))
					end
				end
				-- Reversal: a piece that was going one way snaps back the other.
				local p2 = prev2[id]
				if p2 and p2.a > SEEN then
					local px, py = Center(p2)
					local v1x, v1y = ax - px, ay - py
					local v2x, v2y = bx - ax, by - ay
					local m1, m2 = math.sqrt(v1x * v1x + v1y * v1y), math.sqrt(v2x * v2x + v2y * v2y)
					if m1 > 3 and m2 > 8 and (v1x * v2x + v1y * v2y) / (m1 * m2) < -0.5 then
						Once("restart", t, tag, ("%s goes back the way it came: %.0f px a frame, then %.0f px back"):format(tag, m1, m2))
					end
				end
			end
			-- Over the plate's bar or its name.
			if b and PlateTag(tag) and ba > 0.2 and b.k == "tex" then
				for _, part in ipairs({ { bar, "the bar" }, { name, "the name" } }) do
					if part[1] then
						local area, ow, oh = Overlap(b, part[1])
						if area > 4 then
							local key = tag .. "|" .. part[2]
							local most = overlapMost[key]
							if not most or area > most.area then
								overlapMost[key] = { area = area, t = t, w = ow, h = oh, tag = tag, what = part[2], a = ba }
							end
						end
					end
				end
			end
		end
		Flush()
		prev2, prev = prev, now
	end
	for _, most in pairs(overlapMost) do
		Find("overlap", most.t, most.tag, ("%s covers %s: %.0f x %.0f px at most (%.2f s, opacity %.2f)"):format(most.tag,
			most.what, most.w, most.h, most.t, most.a))
	end
	-- (A click after the first, and a piece of the one in flight jumps or
	-- pops right then: the new click started it over.)
	for n, at in ipairs(scene.clicks or {}) do
		if n > 1 then
			for _, finding in ipairs(findings) do
				-- (A new line or ring showing up is the new click's own: only a
				-- piece already up moving back, cut or resized counts.)
				-- (Its signs: going back the way it came, a jump of 20 px or more,
				-- a size change. A piece ending its own way right then (a head
				-- reaching you) isn't one.)
				local far = finding.kind == "jump" and tonumber(finding.text:match("jumps (%d+) px") or 0) >= 20
				local restarted = finding.kind == "restart" or finding.kind == "size" or far
				if finding.t >= at - 1e-6 and finding.t <= at + 3 * DT and restarted then
					finding.kind = "restart"
					finding.text = ("click %d starts the last one over: %s"):format(n, finding.text)
				end
			end
		end
	end
	table.sort(findings, function(a, b) return a.t < b.t end)
end

-- The landing: what each piece does from coming into range on (scene.arrive).
local function Landing(scene, frames)
	if not scene.arrive then return nil end
	local before, by = {}, {}
	for _, frame in ipairs(frames) do
		if frame.t >= scene.arrive - DT * 1.5 and frame.t < scene.arrive then
			for _, item in ipairs(frame.items) do
				if item.tag and item.a > SEEN then before[item.id] = item end
			end
		end
		if frame.t >= scene.arrive then
			for _, item in ipairs(frame.items) do
				if item.tag and before[item.id] then
					local track = by[item.id] or { tag = item.tag, moved = 0, grew = 1, lastSeen = scene.arrive, peak = 0 }
					by[item.id] = track
					local b = before[item.id]
					local bx, bysum = Center(b)
					local cx, cy = Center(item)
					track.moved = math.max(track.moved, math.sqrt((cx - bx) ^ 2 + (cy - bysum) ^ 2))
					if item.k ~= "line" and b.k ~= "line" then
						track.grew = math.max(track.grew, item.w / math.max(0.5, b.w), item.h / math.max(0.5, b.h))
					end
					track.peak = math.max(track.peak, item.a)
					if item.a > SEEN then track.lastSeen = frame.t end
				end
			end
		end
	end
	local lines = {}
	for id, b in pairs(before) do
		local track = by[id]
		local gone = track and (track.lastSeen - scene.arrive) or 0
		local how
		if gone < 2.5 * DT then
			how = "cut at once"
		elseif track.moved < 1 and track.grew < 1.05 then
			how = ("fades in %.2f s, no motion"):format(gone)
		else
			how = ("%.2f s: moves %.0f px, grows x%.2f"):format(gone, track.moved, track.grew)
		end
		if track and track.lastSeen >= frames[#frames].t - DT then how = how .. ", still shown at the end" end
		lines[#lines + 1] = { tag = b.tag, text = how }
	end
	table.sort(lines, function(a, b) return a.tag < b.tag end)
	return lines
end

-- Loops that don't close: a REPEAT group whose motion doesn't end where it
-- began jumps each time round.
local function Seams(stage, findings)
	local seen = {}
	local function Look(o)
		for _, group in ipairs(rawget(o, "_groups") or {}) do
			-- (The game's BOUNCE jumps for a frame as it turns, which the lab's
			-- clock can't show: any move on it is a finding. A fade isn't seen.)
			if not seen[group] and group._loop == "BOUNCE" then
				seen[group] = true
				for _, anim in ipairs(group._anims) do
					if anim._type ~= "Alpha" then
						local tag = rawget(o, "_labTag") or "?"
						findings[#findings + 1] = { kind = "bounce", t = 0, tag = tag,
							text = ("%s moves on BOUNCE looping: it jumps for a frame as it turns (use YouArt.OutAndBack)"):format(tag) }
						break
					end
				end
			end
			if not seen[group] and group._loop == "REPEAT" then
				seen[group] = true
				local dx, dy, sx, sy, deg = 0, 0, 1, 1, 0
				-- (A loop that fades out before it starts over hides its seam.)
				local hidden = false
				for _, anim in ipairs(group._anims) do
					if anim._type == "Alpha" and (anim._toA or 1) <= 0.02 then hidden = true end
				end
				for _, anim in ipairs(hidden and {} or group._anims) do
					if anim._type == "Translation" then
						dx, dy = dx + (anim._dx or 0), dy + (anim._dy or 0)
					elseif anim._type == "Scale" then
						local a, b = anim._fromS or { 1, 1 }, anim._toS or anim._byS or { 1, 1 }
						sx, sy = sx * b[1] / a[1], sy * b[2] / a[2]
					elseif anim._type == "Rotation" then
						deg = deg + (anim._deg or 0)
					end
				end
				local tag = rawget(o, "_labTag") or "?"
				if math.abs(dx) + math.abs(dy) > 0.5 then
					findings[#findings + 1] = { kind = "seam", t = 0, tag = tag,
						text = ("%s's loop ends %.0f, %.0f px from its start: it jumps back each time round"):format(tag, dx, dy) }
				end
				if math.abs(sx - 1) > 0.02 or math.abs(sy - 1) > 0.02 then
					findings[#findings + 1] = { kind = "seam", t = 0, tag = tag,
						text = ("%s's loop ends at %.2f x %.2f its size: it snaps back each time round"):format(tag, sx, sy) }
				end
				if math.abs(deg % 360) > 1 and math.abs(deg % 360 - 360) > 1 then
					findings[#findings + 1] = { kind = "seam", t = 0, tag = tag,
						text = ("%s's loop turns %.0f degrees, not a whole turn: it snaps back each time round"):format(tag, deg) }
				end
			end
		end
	end
	local function Walk(o)
		Look(o)
		for _, r in ipairs(rawget(o, "_regions") or {}) do Look(r) end
		for _, c in ipairs(rawget(o, "_children") or {}) do Walk(c) end
	end
	Walk(stage)
end

-- ---------------------------------------------------------------------------
-- Run each look through its scenes.
-- ---------------------------------------------------------------------------
local function Round(v) return math.floor(v * 10 + 0.5) / 10 end
local function Slim(item)
	-- (The page's copy: fewer places, no clip/z.)
	local out = {}
	for k, v in pairs(item) do
		if k ~= "clip" then
			if type(v) == "number" and k ~= "id" then v = Round(v) end
			out[k] = v
		end
	end
	if item.a then out.a = math.floor(item.a * 1000 + 0.5) / 1000 end
	return out
end

local result = { client = client, dt = DT * KEEP_EVERY, looks = {}, scenes = {}, warnings = nil }
for _, scene in ipairs(SCENES) do
	result.scenes[#result.scenes + 1] = { id = scene.id, name = scene.name, len = scene.len, marks = scene.marks,
		clickOnly = scene.clickOnly }
end

local holder = CreateFrame("Frame", nil, UIParent)
holder:SetSize(480, 170)
holder:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
local total = 0
for _, variant in ipairs(VARIANTS) do
	if not only or variant.id:find(only, 1, true) then
		Use(variant)
		local isClick = variant.look == "rangeLookClickLine" or variant.look == "rangeLookClickRing"
		local entry = { id = variant.id, name = variant.name, look = variant.look, scenes = {} }
		for _, scene in ipairs(SCENES) do
			if (scene.clickOnly or false) == isClick then
				-- (A stage of its own each scene: nothing carried over.)
				F.anims = {}
				F.now = 100
				local stage = ns.RangeLookPreview(holder, 480, variant.look)
				stage:ClearAllPoints()
				stage:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
				TagRig(stage.rig)
				if variant.lift == "name" then
					-- (The stage's name over its bar, measured as Hang measures a plate's.)
					for _, region in ipairs(stage._regions or {}) do
						if region._kind == "FontString" and tostring(region._text):find("Gnarlpine") then
							stage.rig.beaconLift = region:GetStringHeight() + 3
						end
					end
				elseif variant.lift then
					stage.rig.beaconLift = variant.lift
				end
				stage:LabDrive(scene.walk)
				local clicks = {}
				for _, at in ipairs(scene.clicks or {}) do clicks[#clicks + 1] = at end
				local frames, kept = {}, {}
				local n = math.floor(scene.len / DT + 0.5)
				for i = 0, n do
					local t = i * DT
					if i > 0 then
						F.now = F.now + DT
						F.StepAnimations(DT)
						-- (A click lands between frames, as a press does.)
						while clicks[1] and clicks[1] <= t + 1e-6 do
							table.remove(clicks, 1)
							stage:LabClick()
						end
						Tick(stage, DT)
					end
					TagRig(stage.rig) -- (pieces made on first use: the click's beams)
					if stage.small then TagRig(stage.small.rig) end
					local items = F.Dump(stage)
					frames[#frames + 1] = { t = t, items = items }
					if i % KEEP_EVERY == 0 then
						local slim = {}
						for _, item in ipairs(items) do slim[#slim + 1] = Slim(item) end
						kept[#kept + 1] = slim
					end
				end
				local findings = {}
				Check(scene, frames, findings)
				Seams(stage, findings)
				entry.scenes[scene.id] = { frames = kept, findings = findings, landing = Landing(scene, frames) }
				total = total + #findings
				stage:Hide()
				stage:SetScript("OnUpdate", nil)
				stage:SetParent(nil)
			end
		end
		result.looks[#result.looks + 1] = entry
	end
end
Use({ set = {}, db = {} })
result.warnings = wow.warnings

-- JSON, numbers short.
local function Json(value, out)
	local kind = type(value)
	if kind == "nil" then
		out[#out + 1] = "null"
	elseif kind == "boolean" then
		out[#out + 1] = tostring(value)
	elseif kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then value = 0 end
		out[#out + 1] = (("%.3f"):format(value):gsub("0+$", ""):gsub("%.$", ""))
	elseif kind == "string" then
		out[#out + 1] = '"' .. value:gsub('[%z\1-\31\127"\\]', function(c)
			local named = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "\\r" }
			return named[c] or ("\\u%04x"):format(c:byte())
		end) .. '"'
	elseif kind == "table" then
		if value[1] ~= nil or next(value) == nil then
			out[#out + 1] = "["
			for i, each in ipairs(value) do
				if i > 1 then out[#out + 1] = "," end
				Json(each, out)
			end
			out[#out + 1] = "]"
		else
			out[#out + 1] = "{"
			local first = true
			for k, each in pairs(value) do
				if type(k) == "string" and type(each) ~= "function" and not (type(each) == "table" and rawget(each, "_kind")) then
					if not first then out[#out + 1] = "," end
					first = false
					Json(k, out)
					out[#out + 1] = ":"
					Json(each, out)
				end
			end
			out[#out + 1] = "}"
		end
	else
		out[#out + 1] = "null"
	end
end
local out = {}
Json(result, out)
local file = assert(io.open(outPath, "w"))
file:write(table.concat(out))
file:close()
print(("%d looks, %d findings, %d warnings"):format(#result.looks, total, #wow.warnings))
for i = 1, math.min(#wow.warnings, 15) do print(wow.warnings[i]) end
