-- Cinematic: the frame census. Finds the frames other addons made, hidden ones
-- too, says whose each is, where it is and what it's anchored to, and (the
-- hover recorder) which ones only show when the mouse is over something. It
-- only reads: no frame is written to, shown or hidden. See
-- Tools/addon-autosupport-plan.md, parts A and C.
--
-- Whose a frame is, without a call stack per frame: at each ADDON_LOADED one
-- small marker frame is made. EnumerateFrames lists frames in the order they
-- were made (checked, not assumed: orderAgree below counts how often that
-- order and the game's own word on a named frame's maker agree), so the
-- frames between marker k-1 and marker k were made while addon k's files ran.
-- A frame made after the last marker (code that runs later) has no owner by
-- order. The first marker is made as this file loads (it's early in the .toc):
-- what's before it is the game's or an earlier addon's.
--
-- Cost: one marker frame per addon loaded, once. The census itself runs only
-- when asked (the Scan frames button, a dev test), in slices of BUDGET_MS a
-- frame, and its tables are dropped by ns.CensusClear. The hover recorder
-- runs only while on. Nothing at idle.
local ADDON_NAME, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("FrameCensus.lua")

local BUDGET_MS = 1.5
local HOVER_POLL = 0.1
local HOVER_LOOK_AFTER = 0.35
local MAX_RECORDS = 4000 -- frames kept at most (a UI with more is cut, said in the result)

local markerOwner = setmetatable({}, { __mode = "k" }) -- marker frame -> addon folder, or false (before us)
local markerCount = 0

local function Plain(value)
	return value ~= nil and not (issecretvalue and issecretvalue(value))
end
local function Flag(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value and true or false
end

-- Markers -------------------------------------------------------------------
local function Mark(owner)
	local marker = CreateFrame("Frame") -- (no parent: not a child of UIParent)
	marker:Hide()
	markerOwner[marker] = owner
	markerCount = markerCount + 1
end
Mark(false)
do
	local events = CreateFrame("Frame")
	events:RegisterEvent("ADDON_LOADED")
	events:SetScript("OnEvent", function(_, _, addon)
		if type(addon) == "string" then Mark(addon) end
	end)
end
function ns.CensusMarkerCount() return markerCount end

-- Reading a frame -----------------------------------------------------------
-- (A secret name can't be compared: skipped, as no name.)
local function Named(name)
	return type(name) == "string" and not (issecretvalue and issecretvalue(name)) and name ~= ""
end
local function NameOf(frame)
	local name = frame.GetName and frame:GetName()
	if Named(name) then return name, true end
	name = frame.GetDebugName and frame:GetDebugName()
	if Named(name) then return name, false end
	return "?", false
end

local SCRIPTS = { "OnShow", "OnHide", "OnEnter", "OnLeave", "OnUpdate", "OnEvent", "OnMouseDown" }
local function Scripts(frame)
	if not frame.HasScript then return "" end
	local out
	for _, script in ipairs(SCRIPTS) do
		local has = frame:HasScript(script) and frame:GetScript(script)
		if has then out = out and (out .. "," .. script) or script end
	end
	return out or ""
end

-- A frame's record: plain values only (a secret one is left out, never read
-- into arithmetic). Every call is as safe as a frame that refuses addon code
-- allows: those are marked and not asked more.
local function Read(frame)
	local name, named = NameOf(frame)
	local rec = { frame = frame, name = name, named = named }
	rec.kind = frame.GetObjectType and frame:GetObjectType() or "?"
	if not ns.Reachable(frame) then
		rec.refuses = true
		return rec
	end
	rec.shown = Flag(frame:IsShown())
	rec.visible = frame.IsVisible and Flag(frame:IsVisible()) or nil
	local alpha = frame:GetAlpha()
	rec.alpha = Plain(alpha) and alpha or nil
	local w, h = frame:GetSize()
	rec.w, rec.h = Plain(w) and w or nil, Plain(h) and h or nil
	rec.strata, rec.level = frame:GetFrameStrata(), frame:GetFrameLevel()
	rec.mouse = frame.IsMouseEnabled and Flag(frame:IsMouseEnabled()) or nil
	rec.ignoresParent = frame.IsIgnoringParentAlpha and Flag(frame:IsIgnoringParentAlpha()) or nil
	rec.scripts = Scripts(frame)
	rec.regions = frame.GetNumRegions and frame:GetNumRegions() or 0
	local parent = frame:GetParent()
	if parent then
		rec.parent = NameOf(parent)
		rec.parentFrame = parent
		-- the chain up to UIParent, names only (depth 6)
		local chain, up, depth = {}, parent, 0
		while up and up ~= UIParent and depth < 6 do
			chain[#chain + 1] = (NameOf(up))
			up = up:GetParent()
			depth = depth + 1
		end
		rec.chain = table.concat(chain, "<")
	end
	local points = ns.NumPoints(frame)
	if points > 0 then
		local point, relative, relPoint, x, y = frame:GetPoint(1)
		rec.point, rec.relPoint = point, relPoint
		rec.x, rec.y = Plain(x) and x or nil, Plain(y) and y or nil
		if type(relative) == "table" and relative ~= UIParent then
			rec.rel = (NameOf(relative))
			rec.relFrame = relative
		end
	end
	-- where it'd show: RowPeek's own test (a hidden frame at its default anchor
	-- has no place yet)
	rec.placed = ns.PeekHasPlace and ns.PeekHasPlace(frame) or nil
	return rec
end
ns.CensusRead = Read

-- A run ---------------------------------------------------------------------
local result -- the last census: see ns.CensusResult
local running

local function IsGameOwner(owner)
	return owner == nil or owner == false or (type(owner) == "string" and owner:find("^Blizzard_") ~= nil)
end

-- opts.addons: { [folder] = true } to read only those (default: every addon
-- loaded but ours and the game's). opts.sync: no slicing (the offline tests).
-- opts.all: the game's too. done(result) once finished.
--
-- Whose a frame is: the game's word first (ns.FrameOwner: who made it, its
-- global's writer, what it's named after), then the nearest ancestor that has
-- an owner. The marker bucket (rec.bucket) is only kept as a note: the first
-- run in game (qe171, 2026-12-18) showed it wrong, 0 of 12 named frames agreeing,
-- since addons make most frames in their own event handlers, after the marker
-- of their load: all of Cinematic's 2,678 landed in the next addon's bucket.
function ns.CensusRun(opts, done)
	opts = opts or {}
	if running then return false end
	if type(EnumerateFrames) ~= "function" then
		if done then done(nil, "no EnumerateFrames") end
		return false
	end
	running = true
	local out = { at = GetTime(), frames = {}, byAddon = {}, byFrame = {}, scanned = 0, orderAgree = 0, orderTotal = 0,
		cut = false, markers = markerCount }
	local ms = 0
	local GAME = ns.FRAME_OWNER_GAME or "game"
	local memo = {} -- frame -> { owner (a folder, or GAME, or false), how, sure }
	local NONE = { false }

	local function Want(owner)
		if opts.all then return owner ~= false end
		if not owner or owner == GAME or IsGameOwner(owner) or owner == ADDON_NAME or owner == "CinematicDev" then return false end
		return not opts.addons or opts.addons[owner] == true
	end

	local function Resolve(frame)
		local known = memo[frame]
		if known then return known end
		local name = frame.GetName and frame:GetName()
		local parent = frame.GetParent and frame:GetParent()
		local result
		if not name and parent and parent ~= UIParent then
			-- unnamed, inside another frame: whose that one is
			local up = Resolve(parent)
			result = up[1] and { up[1], "parent", up[3] } or NONE
		elseif ns.FrameOwner then
			local ok, who, why = pcall(ns.FrameOwner, frame)
			if ok and type(who) == "string" then
				result = { who, name and "name" or "made", why ~= "named after it" }
			end
		end
		result = result or NONE
		memo[frame] = result
		return result
	end

	local function Keep(frame, owner, how, sure, bucket)
		if #out.frames >= MAX_RECORDS then out.cut = true return end
		local rec = Read(frame)
		rec.owner, rec.how, rec.sure, rec.bucket = owner, how, sure, bucket
		if rec.named and bucket and how == "name" then
			out.orderTotal = out.orderTotal + 1
			if bucket == owner then out.orderAgree = out.orderAgree + 1 end
		end
		out.frames[#out.frames + 1] = rec
		out.byFrame[frame] = rec
		local list = out.byAddon[owner]
		if not list then list = {} out.byAddon[owner] = list end
		list[#list + 1] = rec
	end

	local function Body()
		local started = debugprofilestop()
		local bucket, sawStart = false, false
		local frame = EnumerateFrames()
		while frame do
			out.scanned = out.scanned + 1
			local marker = markerOwner[frame]
			if marker ~= nil then
				if marker == false then sawStart = true end
				bucket = marker
			elseif sawStart or opts.all then
				-- (before the first marker: the game's, or an addon loaded before this
				-- file: not looked at unless asked for.)
				local who = Resolve(frame)
				if Want(who[1]) then Keep(frame, who[1], who[2], who[3], bucket) end
			end
			if not opts.sync and debugprofilestop() - started > BUDGET_MS then
				ms = ms + (debugprofilestop() - started)
				coroutine.yield()
				started = debugprofilestop()
			end
			frame = EnumerateFrames(frame)
		end
		ms = ms + (debugprofilestop() - started)
	end

	local function Finish()
		-- how often the order the frames were made in and the game's word agree
		out.orderRate = out.orderTotal > 0 and out.orderAgree / out.orderTotal or nil
		out.orderTrusted = out.orderTotal >= 5 and out.orderRate >= 0.95
		local spots = ns.GuessSpots and ns.GuessSpots() or nil
		for _, rec in ipairs(out.frames) do
			if ns.GuessRowFor and rec.named and not rec.refuses then
				local ok, row, why = pcall(ns.GuessRowFor, rec.frame, rec.name, spots)
				if ok then rec.row, rec.rowWhy = row, why end
			end
		end
		-- who sits on whose frame
		out.dependents = {}
		for _, rec in ipairs(out.frames) do
			if rec.relFrame then
				local list = out.dependents[rec.relFrame]
				if not list then list = {} out.dependents[rec.relFrame] = list end
				list[#list + 1] = rec
			end
		end
		out.ms = ms
		result = out
		running = false
		ns.Log("census", ("Census: %d frames read of %d, %d addons, %.1f ms, order matched the game's word %d of %d%s")
			:format(#out.frames, out.scanned, ns.CensusAddonCount(out), ms, out.orderAgree, out.orderTotal,
			out.cut and ", CUT at " .. MAX_RECORDS or ""))
		if done then done(out) end
	end

	if opts.sync then
		Body()
		Finish()
		return out
	end
	local co = coroutine.create(Body)
	local function Step()
		local ok, err = coroutine.resume(co)
		if not ok then
			running = false
			ns.Log("census", "Census failed: " .. tostring(err))
			if done then done(nil, tostring(err)) end
			return
		end
		if coroutine.status(co) == "dead" then
			Finish()
		else
			C_Timer.After(0, Step)
		end
	end
	Step()
	return true
end

-- The last census as lines for Tools/census/census.py (the dev test saves them in
-- CinematicDB.censusLog): H|version|client|build|bucket agree|total, then one
-- F| line per frame: owner, how, sure, name, named, state, hover, row, rowWhy, rel, chain.
function ns.CensusDump()
	local r = result
	if not r then return nil end
	local _, build = GetBuildInfo()
	local lines = { ("H|1|%s|%s|%d|%d"):format(ns.isRetail and "retail" or "forever", tostring(build), r.orderAgree, r.orderTotal) }
	local function Clean(value) return (tostring(value or ""):gsub("[|\n\r]", " ")) end
	for _, rec in ipairs(r.frames) do
		lines[#lines + 1] = ("F|%s|%s|%d|%s|%d|%s|%s|%s|%s|%s|%s"):format(Clean(rec.owner), Clean(rec.how), rec.sure and 1 or 0,
			Clean(rec.name), rec.named and 1 or 0, rec.refuses and "refuses" or rec.shown == false and "hidden" or "shown",
			Clean(rec.reveal), Clean(rec.row), Clean(rec.rowWhy), Clean(rec.rel), Clean(rec.chain))
	end
	return lines
end

function ns.CensusAddonCount(r)
	local n = 0
	for addon in pairs((r or result or { byAddon = {} }).byAddon) do
		if addon ~= "(no owner)" then n = n + 1 end
	end
	return n
end
function ns.CensusResult() return result end
function ns.CensusRunning() return running end
function ns.CensusClear() result = nil end

-- The frames anchored to this one (another addon's, in the last census).
function ns.CensusDependents(frame)
	local list = result and result.dependents and result.dependents[frame]
	return list or nil
end

-- The record of a frame in the last census, or nil.
function ns.CensusRecord(frame)
	return result and result.byFrame[frame] or nil
end

-- The hover recorder ---------------------------------------------------------
-- While on: every HOVER_POLL the frames under the mouse are read; when they
-- change, HOVER_LOOK_AFTER later each frame of the last census that was not
-- shown and is now shown is marked reveal = "hover", with the frame under the
-- mouse that brought it up (its nearest named one). Not the mouse moving it
-- there: this only reads. Off by default; a Stop or 5 minutes without a change
-- turns it off. No GetMouseFoci (an old client): GetMouseFocus.
local hover = { on = false }
local lastTop
local IDLE_OFF = 300

local function UnderMouse()
	local list
	if type(GetMouseFoci) == "function" then
		list = GetMouseFoci()
	elseif type(GetMouseFocus) == "function" then
		list = { GetMouseFocus() }
	end
	return type(list) == "table" and list or nil
end
ns.CensusUnderMouse = UnderMouse

local function NamedAbove(frame)
	local depth = 0
	while frame and depth < 10 do
		if frame.GetName and frame:GetName() then return frame:GetName() end
		frame = frame.GetParent and frame:GetParent()
		depth = depth + 1
	end
	return nil
end

local function LookForReveals(by)
	if not result then return end
	for _, rec in ipairs(result.frames) do
		if rec.shown == false and not rec.refuses and not rec.reveal then
			local f = rec.frame
			if ns.Reachable(f) and Flag(f:IsShown()) == true then
				rec.reveal, rec.revealBy = "hover", by
				hover.found = (hover.found or 0) + 1
			end
		end
	end
end

local function Poll()
	local list = UnderMouse()
	local top = list and list[1]
	if top ~= lastTop then
		lastTop = top
		hover.changedAt = GetTime()
		if top then
			hover.visited = (hover.visited or 0) + 1
			local by = NamedAbove(top)
			C_Timer.After(HOVER_LOOK_AFTER, function() if hover.on then LookForReveals(by) end end)
			if result then
				local rec = result.byFrame[top]
				if rec and not rec.hovered then
					rec.hovered = true
					hover.spots = (hover.spots or 0) + 1
				end
			end
		end
	elseif GetTime() - (hover.changedAt or GetTime()) > IDLE_OFF then
		ns.CensusHover(false)
	end
end

function ns.CensusHover(on)
	on = on and true or false
	if hover.on == on then return end
	hover.on = on
	if on then
		hover.changedAt, hover.found, hover.visited, hover.spots = GetTime(), 0, 0, 0
		hover.ticker = C_Timer.NewTicker(HOVER_POLL, Poll)
	elseif hover.ticker then
		hover.ticker:Cancel()
		hover.ticker, lastTop = nil, nil
	end
	if ns.CensusHoverChanged then ns.CensusHoverChanged(on) end
end
function ns.CensusHovering() return hover.on end
function ns.CensusHoverStats() return hover end
ns.CensusPoll = Poll -- (the offline test)
