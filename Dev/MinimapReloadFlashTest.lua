-- /cine debug minimapflash: the minimap's frame flashes at a /reload with
-- FlareUI (player report 2026-12-17: black backing and border up, no map in it).
-- ONE measurement of what the player sees, frame by frame, from the moment this
-- file loads (before the loading screen of a reload drops):
--   * every loading screen start and end, and the world entered, with the time;
--   * every frame's length (a gap is a loading screen or a long frame) and the
--     minimap's EFFECTIVE alpha at that frame (what is drawn), a row only when
--     the alpha changes, the frame is long, or a hundred frames have passed;
--   * every change of alpha, shown and mask on Minimap, MinimapCluster and
--     FlareUI's backing, with the file and line that made it (first 40 s).
-- Verdict: after the LAST loading screen ended, how long the map stayed drawn
-- (effective alpha over 0.01) with CineMode on; passes at 0.12 s or less (a
-- few frames). Run it after a /reload (the queue's own reload counts).
--   1 dump     the record, the verdict, a shot
--   2 putback  FlareUI's alpha write is undone at once (the hook in
--              Support/FlareUI.lua: run q5b34 passed it)
-- Into CinematicDB.minimapFlashTestLog. Dev copy only.
-- (Runs 1-7, 2026-12-17: timers and polls stop in a loading screen, so none of
-- them could tell it from our own lateness; Tools/tests/minimap-reload-flash.md.)
local _, ns = ...

local WINDOW = 40   -- seconds of the login whose alpha/mask changes are recorded
local MAX = 120     -- rows kept per list
local FRAMES = 60 * 12 -- frames watched
local SEEN_MAX = 0.12 -- seconds the map may stay drawn after the screen drops
local t0 = GetTime()
local events, frames, last = {}, {}, {}
local screenUp, lastDropAt, drawnSince, drawnFor = false, nil, nil, nil
local lastFrameAt, frameN, rowAt = nil, 0, 0

local function Plain(value)
	if issecretvalue and issecretvalue(value) then return "secret" end
	return value
end

local function Who()
	local stack = debugstack and debugstack(2, 14, 0) or ""
	local out = {}
	for line in stack:gmatch("[^\n]+") do
		if not line:find("MinimapReloadFlashTest", 1, true) and not line:find("^%[C%]") then
			out[#out + 1] = (line:gsub("^%[string \"", ""):gsub("Interface\\AddOns\\", ""):sub(1, 70))
			if #out >= 3 then break end
		end
	end
	return #out > 0 and table.concat(out, " < ") or "no addon line (C only)"
end

local function Note(name, kind, value)
	if GetTime() - t0 > WINDOW or #events >= MAX then return end
	value = Plain(value)
	local id = name .. "." .. kind
	if last[id] == value then return end
	last[id] = value
	events[#events + 1] = ("%5.2fs %s %s = %s  <- %s"):format(GetTime() - t0, name, kind, tostring(value), Who())
end

local hooked = {}
local function Watch(frame, name)
	if type(frame) ~= "table" or hooked[frame] or not frame.GetAlpha then return end
	hooked[frame] = true
	Note(name, "alpha(start)", frame:GetAlpha())
	hooksecurefunc(frame, "SetAlpha", function(_, a) Note(name, "alpha", a) end)
	hooksecurefunc(frame, "Show", function() Note(name, "shown", true) end)
	hooksecurefunc(frame, "Hide", function() Note(name, "shown", false) end)
	if frame.SetMaskTexture then
		hooksecurefunc(frame, "SetMaskTexture", function(_, m) Note(name, "mask", m) end)
	end
end
Watch(_G.Minimap, "Minimap")
Watch(_G.MinimapCluster, "MinimapCluster")

local function Mark(text)
	events[#events + 1] = ("%5.2fs -- %s"):format(GetTime() - t0, text)
end

-- Per frame: its length, and what the map's alpha is as drawn. Seen: the frames after the last loading screen
-- ended in which the map is drawn at all (CineMode on), summed as time.
local watcher = CreateFrame("Frame")
local function Effective()
	local ok, alpha = pcall(function() return _G.Minimap:GetEffectiveAlpha() end)
	return ok and Plain(alpha) or nil
end
watcher:SetScript("OnUpdate", function()
	frameN = frameN + 1
	local now = GetTime()
	local dt = lastFrameAt and (now - lastFrameAt) or 0
	lastFrameAt = now
	local alpha = Effective()
	local cine = ns.IsCineModeOn and ns.IsCineModeOn()
	local drawn = type(alpha) == "number" and alpha > 0.01
	-- the drawn time after the screen dropped: from the first frame after it to the first frame it is not drawn
	if lastDropAt and not screenUp and cine and drawnFor == nil then
		if drawn then drawnSince = drawnSince or now else drawnFor = drawnSince and (now - drawnSince) or 0 end
	end
	local runs = ns.idleTick and ns.idleTick.runs
	local row = ("alpha %s, tick runs %s"):format(tostring(alpha), tostring(runs))
	if (row ~= last.row or dt > 0.25 or frameN - rowAt >= 100) and #frames < MAX then
		last.row, rowAt = row, frameN
		frames[#frames + 1] = ("%5.2fs frame %d (%.3f s long): %s%s"):format(now - t0, frameN, dt, row,
			screenUp and " [loading screen up]" or "")
	end
	if frameN >= FRAMES then watcher:SetScript("OnUpdate", nil) end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
pcall(ev.RegisterEvent, ev, "LOADING_SCREEN_ENABLED")
pcall(ev.RegisterEvent, ev, "LOADING_SCREEN_DISABLED")
ev:SetScript("OnEvent", function(_, event)
	if event == "LOADING_SCREEN_ENABLED" then screenUp = true
	elseif event == "LOADING_SCREEN_DISABLED" then screenUp, lastDropAt, drawnSince, drawnFor = false, GetTime(), nil, nil end
	Mark(event)
	if event == "PLAYER_ENTERING_WORLD" then
		-- FlareUI's backing exists by now, if its minimap is up.
		local flare = _G.FlareUI
		local mm = type(flare) == "table" and flare.Minimap
		if type(mm) == "table" then Watch(mm.Back, "FlareBack") end
	end
end)

ns.TestKit.Define({
	name = "minimapflash",
	key = "minimapFlashTest",
	title = "Minimap flash at a reload",
	about = "how long the minimap is drawn, empty, after a reload's loading screen drops (FlareUI), frame by frame",
	settings = {},
	files = { "Support/FlareUI.lua" },
	cineMode = true,
	gamepad = false,
	addons = { "FlareUI" },
	needs = "WoW Forever, FlareUI's Minimap module on, CineMode on, a /reload just before (the queue's counts)",
	putBack = function() return "nothing was changed" end,
	steps = {
		{ key = "dump", title = "the reload's minimap, frame by frame", run = function(r)
			local flare = _G.FlareUI
			local mm = type(flare) == "table" and flare.Minimap
			r:Log(("now: Minimap alpha %s shown %s, MinimapCluster alpha %s, effective %s; FlareUI mapFaded %s, back %s; CineMode %s"):format(
				tostring(Plain(Minimap:GetAlpha())), tostring(Plain(Minimap:IsShown())),
				tostring(Plain(_G.MinimapCluster:GetAlpha())), tostring(Effective()),
				tostring(type(mm) == "table" and mm.mapFaded), tostring(type(mm) == "table" and mm.Back ~= nil),
				tostring(ns.IsCineModeOn())))
			r:Log(("%d changes of alpha, shown, mask (cap %d):"):format(#events, MAX))
			for _, line in ipairs(events) do r:Log(line) end
			r:Log(("%d frame rows (a row when the drawn alpha changes, a frame is over 0.25 s long, or 100 frames passed):"):format(#frames))
			for _, line in ipairs(frames) do r:Log(line) end
			r:Shot("minimap now", { before = 0.2 })
			r:Verdict(#frames > 0, "the recorder saw the login's frames")
			if not lastDropAt then
				return r:Log("not judged: no loading screen ended after this file loaded (a /reload makes one)")
			end
			if not ns.IsCineModeOn() then return r:Log("not judged: CineMode is off") end
			if drawnFor == nil then
				return r:Log("not judged: the map was still drawn when the recording ended")
			end
			r:Verdict(drawnFor <= SEEN_MAX, ("after the loading screen dropped the map was drawn %.3f s (a few frames at most: %.2f s)"):format(drawnFor, SEEN_MAX))
		end },
		-- (The fix of qb87a: FlareUI's fade group wrote alpha 1 on the cluster and ours came back 2-3 s later, with
		-- the pass. A write like its own now: ours must be back before the call returns. Passed q5b34.)
		{ key = "putback", title = "FlareUI's alpha write is undone at once", run = function(r)
			if not ns.IsCineModeOn() then return r:Abort("CineMode is off: the map isn't faded, nothing to put back") end
			local cluster, map = _G.MinimapCluster, _G.Minimap
			local before = Plain(cluster:GetAlpha())
			if type(before) ~= "number" or before > 0.05 then
				return r:Abort(("the map isn't faded now (cluster alpha %s): its Show in rules keep it up; nothing to put back"):format(tostring(before)))
			end
			cluster:SetAlpha(1)
			map:SetAlpha(1)
			local now, nowMap = Plain(cluster:GetAlpha()), Plain(map:GetAlpha())
			r:Log(("right after the writes: cluster %s, map %s"):format(tostring(now), tostring(nowMap)))
			r:Verdict(type(now) == "number" and now <= 0.05, "the cluster is faded again in the same call")
			r:Verdict(type(nowMap) == "number" and nowMap <= 0.05, "the map is faded again in the same call")
		end },
	},
})
