-- The Craft Vision lab: every look drawn by Dev/CraftVision.lua's own code (the same
-- Stamp calls the game makes) onto a recording canvas, 20 frames a second, in three
-- cases: the world (1920 x 1080, a good craft), the world with a cancel at 60%, and
-- the page's picture (555 x 190, scaled 1.7 times as the page does). Writes each
-- frame's pieces and what the checks found as JSON, for build.py --craft. From the
-- repo root:
--
--   python -I Tools/offline/run.py Tools/style-lab/craft_dump.lua <client> <out.json> [only]
--
-- only: a look's id or part of one (cooking, smith): just those.
local client, outPath, only = ...
client, outPath = client or "forever", outPath or "Tools/style-lab/out/craft.json"

local now = 100
local timers = {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
if not ns.CraftVisionDemo then error("Craft Vision did not load") end
_G.GetTime = function() return now end
rawset(_G.C_Timer, "After", function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end)
ns.CoverSize = function() return 1920, 1080 end
ns.noRealLayout = true

-- A canvas that remembers its textures: what Craft Vision's Slot() asks of a frame.
local function Canvas(w, h)
	local cv = {}
	function cv:GetSize() return w, h end
	cv.CreateTexture = function()
		local t = { shown = false, a = 1, rot = 0, w = 0, h = 0, x = 0, y = 0, r = 1, g = 1, b = 1, l = 0, rt = 1, tp = 0, bt = 1 }
		function t:SetBlendMode() end
		function t:SetTexture(f) self.file = f end
		function t:SetTexCoord(l, r, tp, bt) self.l, self.rt, self.tp, self.bt = l, r, tp, bt end
		function t:SetVertexColor(r, g, b) self.r, self.g, self.b = r, g, b end
		function t:SetAlpha(a) self.a = a end
		function t:SetRotation(r) self.rot = r end
		function t:SetSize(a, b) self.w, self.h = a, b end
		function t:ClearAllPoints() end
		function t:SetPoint(_, _, _, x, y) self.x, self.y = x, -y end
		function t:Show() self.shown = true end
		function t:Hide() self.shown = false end
		return t
	end
	return cv
end

local function Step(seconds)
	local stop = now + seconds
	while now < stop - 1e-6 do
		now = now + 0.05
		ns.SyncFeatureLoops()
		local frame = ns.CraftVisionState().frame
		local update = frame:GetScript("OnUpdate")
		if update then update(frame, 0.05) end
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do pcall(due[i].fn) end
	end
end

local function R(v, n) local m = 10 ^ (n or 0) return math.floor(v * m + 0.5) / m end

-- The textures (a file and its piece of the sheet) get a number each; a frame is a
-- list of pieces: { texture, r, g, b (0-255), alpha, rotation, width, height, x, y }.
local TEX, texIndex = {}, {}
local function TexOf(t, icon)
	local key = ("%s|%.4f|%.4f|%.4f|%.4f"):format(tostring(t.file), t.l, t.rt, t.tp, t.bt)
	local i = texIndex[key]
	if not i then
		i = #TEX + 1
		texIndex[key] = i
		TEX[i] = { file = t.file, l = t.l, r = t.rt, t = t.tp, b = t.bt, icon = icon or nil }
	end
	return i - 1
end

local CASES = {
	{ id = "world", title = "World, a good craft", w = 1920, h = 1080, hy = 0.57, scale = 1, ok = true },
	{ id = "cancel", title = "World, cancelled at 60%", w = 1920, h = 1080, hy = 0.57, scale = 1, ok = false },
	{ id = "page", title = "The page's picture", w = 555, h = 190, hy = 0.5, scale = 1.7, ok = true },
}
local LEN = 3.5
local FPS = 20

local function RunLook(look, case)
	local hero = { fx = Canvas(case.w, case.h), slots = {}, hy = case.hy, scale = case.scale }
	local frames, peak, off = {}, 0, 0
	math.randomseed(look:byte(1) * 31 + #look) -- (each craft differs: the same one here every build)
	ns.CraftVisionStop()
	Step(0.1)
	ns.CraftVisionDemo(look, LEN, case.ok, hero)
	local ended
	for step = 1, 400 do
		Step(1 / FPS)
		local pieces = {}
		for _, t in ipairs(hero.slots) do
			if t.shown and t.a > 0.01 then
				pieces[#pieces + 1] = { TexOf(t), R(t.r * 255), R(t.g * 255), R(t.b * 255), R(math.min(1, t.a), 2),
					R(t.rot, 2), R(t.w, 1), R(t.h, 1), R(t.x, 1), R(t.y, 1) }
				if t.a > 0.3 and (t.x < -t.w / 2 or t.x > case.w + t.w / 2 or t.y < -t.h / 2 or t.y > case.h + t.h / 2) then
					off = off + 1
				end
			end
		end
		peak = math.max(peak, #hero.slots)
		-- (The item's icon: drawn plain, over the rest.)
		local ic = hero.fx.craftIcon
		if ic and ic.shown and ic.a > 0.01 and type(ic.file) == "string" then
			pieces[#pieces + 1] = { TexOf(ic, true), 255, 255, 255, R(ic.a, 2), 0, R(ic.w, 1), R(ic.h, 1), R(ic.x, 1), R(ic.y, 1) }
		end
		frames[#frames + 1] = pieces
		if not ns.CraftVisionState().running then ended = step break end
	end
	-- (Nothing may be left drawn once it has stopped.)
	local left = 0
	for _, t in ipairs(hero.slots) do if t.shown then left = left + 1 end end
	return { frames = frames, peak = peak, off = off, left = left, ended = ended }
end

local out = { fps = FPS, len = LEN, pool = 64, cases = CASES, looks = {}, client = client }
for _, look in ipairs(ns.CRAFT_VISION_LOOKS) do
	if not only or look:find(only, 1, true) then
		local entry = { id = look, has = ns.CraftVisionHas(look) and true or false, runs = {}, findings = {} }
		for _, case in ipairs(CASES) do
			local run = RunLook(look, case)
			entry.runs[case.id] = { frames = run.frames, peak = run.peak }
			local f = entry.findings
			if run.peak >= 60 then f[#f + 1] = { case = case.id, kind = "pool near full", detail = run.peak .. " of 64" } end
			if run.off > 0 then f[#f + 1] = { case = case.id, kind = "drawn off the canvas", detail = run.off .. " piece-frames" } end
			if run.left > 0 then f[#f + 1] = { case = case.id, kind = "left drawn after the end", detail = run.left .. " pieces" } end
			if not run.ended then f[#f + 1] = { case = case.id, kind = "never ended", detail = "" } end
		end
		out.looks[#out.looks + 1] = entry
		print(("%s: %d frames (world), pool peak %d"):format(look, #entry.runs.world.frames, entry.runs.world.peak))
	end
end
out.textures = TEX

local Json = dofile("Tools/style-lab/json.lua")
local fh = assert(io.open(outPath, "w"))
fh:write(Json(out))
fh:close()
print("wrote " .. outPath .. ", " .. #TEX .. " textures")
