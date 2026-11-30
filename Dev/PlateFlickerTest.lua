-- /cine debug plateflicker: one run on your target's nameplate name flickering
-- in a fight (retail, 2026-11-18 video: the name in the bar went bright and dim
-- every frame or two, and smaller, once the fight began). A kit test
-- (Dev/TestKit.lua), two timed steps, each with a screenshot:
--   1 calm: you target a training dummy and don't attack;
--   2 fight: you hit it.
-- All the time it logs, for your target's plate: each call that sets its name's
-- color, font, alpha, text or shown (who made it: the file and line), and each
-- change in what the name reads back (color, alpha, size, font), and each
-- change to anything on the plate, the game's or ours (ScanPlate). Into
-- CinematicDB.plateFlickerLog. It changes no settings. Dev copy only
-- (CinematicDev.toc).
local _, ns = ...

local WAIT = 4 -- seconds: before a step records
local MAX_LINES = 4000 -- per step, so a busy fight can't fill the saved file
local CALLS_KEPT = 4 -- calls logged in full per setter and caller; the rest only counted

local run -- { r, at, step, lines, counts, last, shot, name, seen, labels }: the step recording now

local function Say(text)
	if not run then return end
	run.lines = run.lines + 1
	if run.lines == MAX_LINES then text = "(step's log full: the rest only counted)" end
	if run.lines > MAX_LINES then return end
	run.r:Log(("%.2f %s"):format(GetTime() - run.at, text))
end
local function Plain(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	if type(value) == "table" then
		local ok, name = pcall(function() return value.GetName and value:GetName() end)
		return ok and name and tostring(name) or "table"
	end
	return tostring(value)
end

-- Who called: the first file and line on the stack that isn't this file.
local function Caller()
	local stack = debugstack(3, 6, 0) or ""
	for line in stack:gmatch("[^\n]+") do
		if not line:find("PlateFlickerTest", 1, true) and not line:find("^%[C%]") then
			local file, number = line:match("([^/\\]+%.lua)\"?%]?:(%d+)")
			if file then return file .. ":" .. number end
			return (line:gsub("^%s+", "")):sub(1, 80)
		end
	end
	return "?"
end

-- The name's hooks: every setter that can change how it looks, hooked once.
local SETTERS = { "SetTextColor", "SetVertexColor", "SetFont", "SetFontObject", "SetAlpha", "SetText", "Show",
	"Hide", "SetShown", "SetScale", "SetShadowColor", "SetShadowOffset", "SetTextHeight", "SetAlphaGradient",
	"SetDrawLayer", "SetIgnoreParentAlpha" }
local hooked = setmetatable({}, { __mode = "k" })
local function Hook(name)
	if hooked[name] then return end
	hooked[name] = true
	for _, setter in ipairs(SETTERS) do
		if name[setter] then
			pcall(hooksecurefunc, name, setter, function(self, ...)
				if not run or run.name ~= self then return end
				local caller = Caller()
				local key = setter .. " " .. caller
				local counts = run.counts
				counts[key] = (counts[key] or 0) + 1
				if counts[key] <= CALLS_KEPT then
					local args = {}
					for i = 1, math.min(select("#", ...), 4) do args[i] = Plain((select(i, ...))) end
					Say(("  call %s(%s) from %s%s"):format(setter, table.concat(args, ", "), caller,
						InCombatLockdown() and " [fight]" or ""))
				end
			end)
		end
	end
end

-- What the name reads back now, as one line (logged when it changes).
local function Reading(plate, name)
	local r, g, b, a = name:GetTextColor()
	local file, size = name:GetFont()
	local object = name.GetFontObject and name:GetFontObject()
	local unitFrame = plate.UnitFrame
	return ("color %s %s %s %s, alpha %s, shown %s, size %s, font %s (%s), scale %s | unit frame alpha %s, plate alpha %s"):format(
		Plain(r), Plain(g), Plain(b), Plain(a), Plain(name:GetAlpha()), Plain(name:IsShown()), Plain(size),
		Plain(file and tostring(file):match("[^\\/]+$")), Plain(object), Plain(name.GetScale and name:GetScale()),
		Plain(unitFrame and unitFrame:GetAlpha()), Plain(plate:GetAlpha()))
end

-- Everything on the plate (the game's and ours): each frame's alpha, shown,
-- scale and level, each texture's and text's shown, alpha, color and layer,
-- as one line each, by a name for it. Its art, once, when first seen (ours
-- has Cinematic's paths). A line logged each time it changes.
local function Label(region, path)
	local ok, debugName = pcall(region.GetDebugName, region)
	-- (Secret in a fight: the path it was found by.)
	if ok and type(debugName) == "string" and not (issecretvalue and issecretvalue(debugName)) and debugName ~= "" then
		return (debugName:gsub("^NamePlate%d+%.", ""))
	end
	return path
end
local function RegionLine(region)
	local kind = region:GetObjectType()
	local parts = { kind, "shown " .. Plain(region:IsShown()), "alpha " .. Plain(region:GetAlpha()) }
	if kind == "Texture" or kind == "FontString" then
		local layer, sub = region:GetDrawLayer()
		parts[#parts + 1] = ("layer %s %s"):format(Plain(layer), Plain(sub))
		local r, g, b, a = region:GetVertexColor()
		parts[#parts + 1] = ("vertex %s %s %s %s"):format(Plain(r), Plain(g), Plain(b), Plain(a))
		if kind == "FontString" then
			local tr, tg, tb, ta = region:GetTextColor()
			local _, size = region:GetFont()
			parts[#parts + 1] = ("text color %s %s %s %s, size %s, words %s"):format(Plain(tr), Plain(tg), Plain(tb),
				Plain(ta), Plain(size), Plain(region:GetText()))
		end
	elseif region.GetFrameLevel then
		parts[#parts + 1] = ("scale %s, level %s"):format(Plain(region:GetScale()), Plain(region:GetFrameLevel()))
	end
	return table.concat(parts, ", ")
end
local function Art(region)
	if region:GetObjectType() ~= "Texture" then return nil end
	local atlas, file = region:GetAtlas(), region:GetTexture()
	return ("art %s / %s"):format(Plain(atlas), Plain(file))
end
local function EachRegion(frame, path, depth, fn)
	fn(frame, path)
	for i, region in ipairs({ frame:GetRegions() }) do fn(region, path .. ".r" .. i) end
	if depth <= 0 then return end
	for i, child in ipairs({ frame:GetChildren() }) do
		if not (child.IsForbidden and child:IsForbidden()) then EachRegion(child, path .. ".c" .. i, depth - 1, fn) end
	end
end
local function ScanPlate(plate)
	local seen = run.seen
	local fresh = {}
	EachRegion(plate.UnitFrame, "UnitFrame", 4, function(region, path)
		local ok, line = pcall(RegionLine, region)
		line = ok and line or ("read failed: " .. tostring(line))
		fresh[region] = true
		local before = seen[region]
		if before ~= line then
			local label = run.labels[region]
			if not label then
				label = Label(region, path)
				run.labels[region] = label
				local okArt, art = pcall(Art, region)
				Say(("  new %s: %s%s"):format(label, line, okArt and art and (", " .. art) or ""))
			else
				Say(("  %s: %s%s"):format(label, line, InCombatLockdown() and " [fight]" or ""))
			end
			seen[region] = line
		end
	end)
	for region in pairs(seen) do
		if not fresh[region] then
			Say(("  gone %s"):format(run.labels[region] or "?"))
			seen[region] = nil
		end
	end
end

local watcher = CreateFrame("Frame")
watcher:Hide()

-- The step's totals: each setter and caller's calls.
local function Totals()
	for key, count in pairs(run.counts) do Say(("  total %s: %d"):format(key, count)) end
end

-- Each frame while a step records: the target's plate and name.
ns.SetOnUpdate(watcher, function()
	if not (run and run.recording) then return end
	-- (The box moved off the plate's way? It's at the top: the plate is mid-screen.)
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
	local name = plate and plate.UnitFrame and plate.UnitFrame.name
	if not name then
		if run.last ~= "none" then
			run.last = "none"
			Say("  no target plate")
		end
		return
	end
	if run.name ~= name then
		run.name = name
		run.seen, run.labels = {}, {}
		Hook(name)
		Say(("  target plate: %s (%s), name's parent %s"):format(Plain(UnitName("target")), Plain(plate:GetName()),
			Label(name:GetParent(), "?")))
	end
	local scanned, why = pcall(ScanPlate, plate)
	if not scanned and not run.scanFailed then
		run.scanFailed = true
		Say("  plate scan failed: " .. tostring(why))
	end
	local ok, line = pcall(Reading, plate, name)
	line = ok and line or ("read failed: " .. tostring(line))
	if line ~= run.last then
		run.last = line
		Say(("  reads %s%s"):format(line, InCombatLockdown() and " [fight]" or ""))
	end
end)

-- A timed step (its say on the box): get ready, then recorded, a shot 60%
-- in, its totals at the end.
local function Step(key, seconds)
	return function(r)
		run = { r = r, at = GetTime(), counts = {}, lines = 0 }
		Say(("--- step %s (in fight %s, CineMode %s, retail %s, style %s) ---"):format(key,
			tostring(InCombatLockdown()), tostring(ns.lastCinematic and true or false), tostring(ns.isRetail),
			tostring(ns.db and ns.db.styleTheme)))
		r:Sleep(WAIT)
		run.recording = true
		watcher:Show()
		r:Sleep(seconds * 0.6 - WAIT)
		r:Shot("step " .. key .. ": your target's plate")
		Say("  (the shot above: its file named by the second)")
		r:Sleep(math.max(0, seconds * 0.4 - 2.7)) -- (the shot's own pauses counted)
		watcher:Hide()
		Totals()
		r:Log(("recorded: %d lines for this step%s"):format(run.lines, run.lines >= MAX_LINES and " (log full: the rest counted)" or ""))
		run = nil
	end
end

ns.TestKit.Define({
	name = "plateflicker",
	key = "plateFlicker",
	title = "Plate name flicker",
	about = "what sets your target plate's name (color, font, alpha) out of a fight and in one",
	needs = "Near a training dummy, out of a fight",
	files = { "Plates/PlateParts.lua" },
	-- (Stopped mid-step: the watch ends.)
	finish = function()
		watcher:Hide()
		run = nil
	end,
	steps = {
		{ key = "calm", title = "calm: target the dummy, don't attack", seconds = 14,
			say = "TARGET the training dummy. Do NOT attack it. Just watch its plate (recording after 4 s).",
			run = Step("calm", 14) },
		{ key = "fight", title = "fight: hit the dummy", seconds = 26,
			say = "ATTACK the dummy now and KEEP HITTING it until the step's done (recording after 4 s).",
			run = Step("fight", 26) },
	},
})
